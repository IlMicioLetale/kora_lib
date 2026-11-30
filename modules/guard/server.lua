-- Kora.guard (server): shared request validation for client-reachable handlers.
-- Every function reports failure through its return values and never raises, so
-- handlers can write `local amount = Kora.guard.amount(v, {...}); if not amount then return end`.

local isFiniteNumber = Kora.util.isFiniteNumber
local isInteger = Kora.util.isInteger

local DEFAULTS = {
    kickAfter = 25, -- violations inside kickWindow before the player is kicked; 0 disables kicking
    kickWindow = 5, -- minutes
    logFile = 'logs/guard.log', -- relative to kora_lib; false disables the file log
    discordWebhook = '', -- opt-in; empty = off
    rateLimits = true, -- false turns every rate limit added by the guard off
}

local function setting(name)
    local cfg = Config and Config.guard
    local value
    if type(cfg) == 'table' then
        value = cfg[name]
    end
    if value == nil then
        return DEFAULTS[name]
    end
    return value
end

local rates = {} -- [src][key] = { startedAt, count }
local busyLocks = {} -- [src][key] = true
local violations = {} -- [src] = { timestamps }
local logQueue = {}
local lastLogged = {} -- [src..code] = ms, so a flood writes one line per few seconds
local flushScheduled = false

local LOG_FLUSH_MS = 5000
local LOG_MAX_QUEUE = 100
local LOG_MAX_BYTES = 256 * 1024
local LOG_DEDUPE_MS = 5000
local BUSY_TTL_MS = 30000

local function validSource(src)
    return isInteger(src) and src >= 1
end

---Fixed-window rate limit per (player, key). Always allows when Config.guard.rateLimits is false.
---@param src integer
---@param key string
---@param max integer calls allowed per window
---@param windowMs integer
---@return boolean ok
---@return string? reason
function Kora.guard.rate(src, key, max, windowMs)
    if setting('rateLimits') == false then
        return true
    end
    if
        not validSource(src)
        or type(key) ~= 'string'
        or not isInteger(max)
        or max < 1
        or not isInteger(windowMs)
        or windowMs < 1
    then
        return false, 'invalid_arguments'
    end
    local bySource = rates[src]
    if not bySource then
        bySource = {}
        rates[src] = bySource
    end

    local now = GetGameTimer()
    local bucket = bySource[key]
    if not bucket or now - bucket.startedAt >= windowMs then
        bySource[key] = { startedAt = now, count = 1 }
        return true
    end
    if bucket.count >= max then
        return false, 'rate_limited'
    end
    bucket.count = bucket.count + 1
    return true
end

---Validates a number. Returns the clean value, or nil plus a reason.
---@param value any
---@param opts? { min?: number, max?: number, integer?: boolean }
---@return number? clean
---@return string? reason
function Kora.guard.amount(value, opts)
    opts = opts or {}
    if type(value) ~= 'number' or not isFiniteNumber(value) then
        return nil, 'not_a_number'
    end
    if opts.integer ~= false and value % 1 ~= 0 then
        return nil, 'not_an_integer'
    end
    if value < (opts.min or 1) then
        return nil, 'too_small'
    end
    if value > (opts.max or 1000000) then
        return nil, 'too_large'
    end
    return value
end

---Validates a string. Control characters are rejected, not stripped.
---@param value any
---@param opts? { min?: integer, max?: integer, pattern?: string }
---@return string? clean
---@return string? reason
function Kora.guard.string(value, opts)
    opts = opts or {}
    if type(value) ~= 'string' then
        return nil, 'not_a_string'
    end
    if #value < (opts.min or 1) then
        return nil, 'too_short'
    end
    if #value > (opts.max or 64) then
        return nil, 'too_long'
    end
    if value:find('%c') then
        return nil, 'control_characters'
    end
    if opts.pattern and not value:find(opts.pattern) then
        return nil, 'pattern_mismatch'
    end
    return value
end

---Non-raising wrapper over Kora.distance.player.
---@param src integer
---@param coords KoraCoords
---@param radius? number
---@return boolean ok
---@return string? reason
function Kora.guard.near(src, coords, radius)
    if not validSource(src) then
        return false, 'invalid_source'
    end
    local ok, within = pcall(Kora.distance.player, src, coords, radius)
    if not ok then
        return false, 'position_unavailable'
    end
    if not within then
        return false, 'too_far'
    end
    return true
end

---Validates a player target: online, not the caller (unless allowSelf), and in range.
---Pass `maxDistance = false` to skip the distance check.
---@param src integer
---@param target any
---@param opts? { maxDistance?: number|false, allowSelf?: boolean }
---@return integer? target
---@return string? reason
function Kora.guard.player(src, target, opts)
    opts = opts or {}
    if not validSource(src) then
        return nil, 'invalid_source'
    end
    if type(target) == 'string' then
        target = tonumber(target)
    end
    if not validSource(target) then
        return nil, 'invalid_target'
    end
    if target == src and not opts.allowSelf then
        return nil, 'self_target'
    end
    if not GetPlayerName(target) then
        return nil, 'offline'
    end
    if opts.maxDistance ~= false and target ~= src then
        local ok, within = pcall(Kora.distance.entity, src, GetPlayerPed(target), opts.maxDistance)
        if not ok then
            return nil, 'position_unavailable'
        end
        if not within then
            return nil, 'too_far'
        end
    end
    return target
end

---Checks the caller's job through kora_core.
---@param src integer
---@param opts { names?: string[], types?: string[], onduty?: boolean, minGrade?: integer }
---@return boolean ok
---@return string? reason
function Kora.guard.job(src, opts)
    if not validSource(src) or type(opts) ~= 'table' then
        return false, 'invalid_arguments'
    end
    local ok, job = pcall(function()
        return exports.kora_core:getJob(src)
    end)
    if not ok or type(job) ~= 'table' then
        return false, 'no_job'
    end

    local function listed(list, value)
        if type(list) ~= 'table' then
            return true
        end
        for index = 1, #list do
            if list[index] == value then
                return true
            end
        end
        return false
    end
    if not listed(opts.names, job.name) or not listed(opts.types, job.type) then
        return false, 'wrong_job'
    end
    if opts.onduty and not job.onduty then
        return false, 'off_duty'
    end
    if opts.minGrade and (tonumber(job.grade and job.grade.level) or 0) < opts.minGrade then
        return false, 'grade_too_low'
    end
    return true
end

---In-flight lock per (player, key). Returns a release function, or nil while the lock is held.
---The lock frees itself when the player drops or after 30 seconds.
---@param src integer
---@param key string
---@return fun()? release
function Kora.guard.busy(src, key)
    if not validSource(src) or type(key) ~= 'string' then
        return nil
    end
    local bySource = busyLocks[src]
    if not bySource then
        bySource = {}
        busyLocks[src] = bySource
    end
    if bySource[key] then
        return nil
    end

    local token = {}
    bySource[key] = token
    local function release()
        local locks = busyLocks[src]
        if locks and locks[key] == token then
            locks[key] = nil
            if next(locks) == nil then
                busyLocks[src] = nil
            end
        end
    end
    SetTimeout(BUSY_TTL_MS, release)
    return release
end

local function flushLog()
    flushScheduled = false
    local path = setting('logFile')
    if not path or #logQueue == 0 then
        logQueue = {}
        return
    end
    local lines = table.concat(logQueue, '\n') .. '\n'
    logQueue = {}

    local resource = GetCurrentResourceName()
    local existing = LoadResourceFile(resource, path) or ''
    if #existing > LOG_MAX_BYTES then
        existing = existing:sub(-(LOG_MAX_BYTES // 2))
    end
    SaveResourceFile(resource, path, existing .. lines, -1)
end

local function writeLog(line)
    if not setting('logFile') or #logQueue >= LOG_MAX_QUEUE then
        return
    end
    logQueue[#logQueue + 1] = line
    if not flushScheduled then
        flushScheduled = true
        SetTimeout(LOG_FLUSH_MS, flushLog)
    end
end

local function sendDiscord(content)
    local url = setting('discordWebhook')
    if type(url) ~= 'string' or url == '' then
        return
    end
    PerformHttpRequest(
        url,
        function() end,
        'POST',
        json.encode({ content = content:sub(1, 1800) }),
        { ['Content-Type'] = 'application/json' }
    )
end

---Single sink for rejected requests. Drops are the caller's job; this records the
---violation and kicks (never bans) a player who repeats it inside the configured window.
---@param src integer
---@param code string short stable identifier, e.g. 'banking.amount'
---@param detail? string
function Kora.guard.violation(src, code, detail)
    if not validSource(src) or type(code) ~= 'string' then
        return
    end
    code = code:sub(1, 64)
    detail = type(detail) == 'string' and detail:gsub('%c', ' '):sub(1, 120) or ''

    local now = GetGameTimer()
    local dedupeKey = src .. ':' .. code
    if not lastLogged[dedupeKey] or now - lastLogged[dedupeKey] >= LOG_DEDUPE_MS then
        lastLogged[dedupeKey] = now
        local name = GetPlayerName(src) or 'unknown'
        local line = ('%s src=%d name=%s code=%s %s'):format(
            os.date('!%Y-%m-%dT%H:%M:%SZ'),
            src,
            name:gsub('%c', ' '),
            code,
            detail
        )
        Kora.logging.warn('lib.guard.violation', 'Rejected request', { source = src, code = code, detail = detail })
        writeLog(line)
        sendDiscord('Rejected request: ' .. line)
    end

    local kickAfter = setting('kickAfter')
    if not kickAfter or kickAfter < 1 then
        return
    end
    local window = (setting('kickWindow') or 5) * 60000
    local history = violations[src]
    if not history then
        history = {}
        violations[src] = history
    end
    history[#history + 1] = now
    while history[1] and now - history[1] > window do
        table.remove(history, 1)
    end
    if #history >= kickAfter then
        violations[src] = nil
        DropPlayer(src, 'Disconnected: too many rejected requests.')
    end
end

AddEventHandler('playerDropped', function()
    local src = source
    rates[src] = nil
    busyLocks[src] = nil
    violations[src] = nil
    local prefix = src .. ':'
    for key in pairs(lastLogged) do
        if key:sub(1, #prefix) == prefix then
            lastLogged[key] = nil
        end
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then
        flushLog()
    end
end)
