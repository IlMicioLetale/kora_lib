---Rewrites ox_lib references in other resources' manifests before they start.
---There is no ox_lib resource. kora_lib provides that name.
---Pure helpers are returned for the smoke tests. The runtime starts only inside FXServer.

local Patcher = {}

Patcher.HOST = 'kora_lib'
Patcher.ALIAS = 'ox_lib'
Patcher.COMPAT = 'compat/ox_lib/'
Patcher.MARKER_KEY = 'kora_ox_compat'
Patcher.MARKER = "kora_ox_compat 'yes' -- added by kora_lib; loads the ox_lib consumer from @kora_lib/init.lua"
Patcher.BACKUP_SUFFIX = '.kora-orig'
Patcher.TMP_SUFFIX = '.kora-tmp'
Patcher.MANIFESTS = { 'fxmanifest.lua', '__resource.lua' }

local function newlineOf(text)
    if text:find('\r\n', 1, true) then
        return '\r\n'
    end
    return '\n'
end

---Rewrites one quoted or long-string path. init.lua maps to the consumer loader.
---@param inner string
---@param fileExists fun(relative: string): boolean
---@return string rewritten
---@return string[] warnings
function Patcher.rewritePath(inner, fileExists)
    local warnings = {}
    local rewritten = inner:gsub('@ox_lib/([^\r\n\'"]*)', function(rest)
        if rest == 'init.lua' then
            return '@kora_lib/init.lua'
        end

        local relative = Patcher.COMPAT .. rest
        if fileExists and not fileExists(relative) then
            warnings[#warnings + 1] = ('missing @kora_lib/%s'):format(relative)
        end

        return '@kora_lib/' .. relative
    end)

    return rewritten, warnings
end

local function hasMarker(text)
    local i = 1
    local n = #text
    while i <= n do
        local two = text:sub(i, i + 1)
        if two == '--' then
            local eqs = text:match('^%[(=*)%[', i + 2)
            if eqs then
                local close = ']' .. eqs .. ']'
                local j = text:find(close, i + 2 + #eqs + 2, true)
                i = j and (j + #close) or (n + 1)
            else
                local j = text:find('\n', i, true)
                i = j and (j + 1) or (n + 1)
            end
        elseif text:sub(i, i) == "'" or text:sub(i, i) == '"' then
            local quote = text:sub(i, i)
            i = i + 1
            while i <= n do
                local ch = text:sub(i, i)
                if ch == '\\' then
                    i = i + 2
                elseif ch == quote then
                    i = i + 1
                    break
                else
                    i = i + 1
                end
            end
        else
            if text:sub(i, i + #Patcher.MARKER_KEY - 1) == Patcher.MARKER_KEY then
                return true
            end
            i = i + 1
        end
    end
    return false
end

local function skipSpace(text, pos)
    local _, finish = text:find('^%s*', pos)
    return (finish or (pos - 1)) + 1
end

local function readQuoted(text, pos)
    local quote = text:sub(pos, pos)
    if quote ~= "'" and quote ~= '"' then return nil end
    local cursor = pos + 1
    while cursor <= #text do
        local ch = text:sub(cursor, cursor)
        if ch == '\\' then
            cursor = cursor + 2
        elseif ch == quote then
            return text:sub(pos + 1, cursor - 1), cursor + 1, quote
        else
            cursor = cursor + 1
        end
    end
    return nil
end

local function copyComment(text, pos)
    if text:sub(pos, pos + 1) ~= '--' then return nil end
    local eqs = text:match('^%[(=*)%[', pos + 2)
    if eqs then
        local close = ']' .. eqs .. ']'
        local start = pos + 2 + #eqs + 2
        local found = text:find(close, start, true)
        if not found then return text:sub(pos), #text + 1 end
        local stop = found + #close - 1
        return text:sub(pos, stop), stop + 1
    end
    local newline = text:find('\n', pos, true) or (#text + 1)
    return text:sub(pos, newline), newline + 1
end

---Drops `ox_lib` entries from a manifest table. Other entries keep their text.
local function rewriteNameTable(text, openPos, mode)
    local depth = 1
    local cursor = openPos + 1
    local entries = {}
    local entryStart = cursor
    local changed = false
    local removed = 0

    local function push(limit)
        entries[#entries + 1] = text:sub(entryStart, limit - 1)
        entryStart = limit
    end

    while cursor <= #text and depth > 0 do
        local comment, nextPos = copyComment(text, cursor)
        if comment then
            cursor = nextPos
        else
            local ch = text:sub(cursor, cursor)
            if ch == "'" or ch == '"' then
                local _, after = readQuoted(text, cursor)
                cursor = after or (cursor + 1)
            elseif ch == '{' then
                depth = depth + 1
                cursor = cursor + 1
            elseif ch == '}' and depth == 1 then
                push(cursor)
                cursor = cursor + 1
                depth = 0
            elseif ch == ',' and depth == 1 then
                push(cursor)
                entryStart = cursor + 1
                cursor = cursor + 1
            else
                cursor = cursor + 1
            end
        end
    end

    if depth ~= 0 then return nil end

    local kept = {}
    for index = 1, #entries do
        local code = entries[index]:gsub('%-%-%[(=*)%[.-%]%1%]', ''):gsub('%-%-[^\n]*', '')
        if code:match("^%s*['\"]ox_lib['\"]%s*$") then
            changed = true
            if mode == 'provide' then
                removed = removed + 1
            else
                kept[#kept + 1] = entries[index]:gsub("(['\"])ox_lib%1", '%1kora_lib%1')
            end
        else
            kept[#kept + 1] = entries[index]
        end
    end

    if not changed then return text:sub(openPos, cursor), cursor, false, false end

    if mode == 'provide' and #kept == 0 then
        return '', cursor, true, true
    end

    local body = table.concat(kept, ',')
    return '{' .. body .. '}', cursor, true, #kept == 0
end

---Rewrites resource-name references. Paths have already been rewritten.
---dependency ox_lib becomes kora_lib. provide ox_lib is removed.
---ox_lib / ox_libs preload directives become kora_ox_lib / kora_ox_libs.
function Patcher.rewriteResourceRefs(text)
    local warnings = {}
    local parts = {}
    local changed = false
    local directiveChanged = false
    local i = 1
    local n = #text

    local function emit(value)
        parts[#parts + 1] = value
    end

    while i <= n do
        local comment, nextPos = copyComment(text, i)
        if comment then
            emit(comment)
            i = nextPos
        else
            local word = text:match('^([%a_][%w_]*)', i)
            local before = i > 1 and text:sub(i - 1, i - 1) or ''
            local wordBoundary = word and not before:match('[%w_@]')
            if wordBoundary and (word == 'dependency' or word == 'dependencies' or word == 'provide' or word == 'provides') then
                local after = i + #word
                local pos = skipSpace(text, after)
                local mode = (word == 'provide' or word == 'provides') and 'provide' or 'dependency'
                local open = text:sub(pos, pos)
                if open == '(' then
                    local innerPos = skipSpace(text, pos + 1)
                    local inner, afterString, quote = readQuoted(text, innerPos)
                    if inner == 'ox_lib' then
                        changed = true
                        if mode == 'provide' then
                            warnings[#warnings + 1] = "removed provide 'ox_lib'; kora_lib is the only provider"
                            local closePos = skipSpace(text, afterString)
                            i = text:sub(closePos, closePos) == ')' and (closePos + 1) or closePos
                        else
                            emit(text:sub(i, innerPos - 1))
                            emit(quote .. 'kora_lib' .. quote)
                            i = afterString
                        end
                    else
                        emit(word)
                        i = after
                    end
                elseif open == "'" or open == '"' then
                    local inner, afterString, quote = readQuoted(text, pos)
                    if inner == 'ox_lib' then
                        changed = true
                        if mode == 'provide' then
                            warnings[#warnings + 1] = "removed provide 'ox_lib'; kora_lib is the only provider"
                            i = afterString
                        else
                            emit(text:sub(i, pos - 1))
                            emit(quote .. 'kora_lib' .. quote)
                            i = afterString
                        end
                    else
                        emit(word)
                        i = after
                    end
                elseif open == '{' then
                    local replacement, afterTable, tableChanged, emptied = rewriteNameTable(text, pos, mode)
                    if tableChanged then
                        changed = true
                        if mode == 'provide' then
                            warnings[#warnings + 1] = "removed provide 'ox_lib'; kora_lib is the only provider"
                        end
                        if emptied then
                            i = afterTable
                        else
                            emit(text:sub(i, pos - 1))
                            emit(replacement)
                            i = afterTable
                        end
                    else
                        emit(word)
                        i = after
                    end
                else
                    emit(word)
                    i = after
                end
            elseif wordBoundary and (word == 'ox_lib' or word == 'ox_libs') then
                local after = i + #word
                local look = skipSpace(text, after)
                local nextCh = text:sub(look, look)
                if nextCh == "'" or nextCh == '"' or nextCh == '{' or nextCh == '(' then
                    emit(word == 'ox_libs' and 'kora_ox_libs' or 'kora_ox_lib')
                    changed = true
                    directiveChanged = true
                    i = after
                else
                    emit(text:sub(i, i))
                    i = i + 1
                end
            else
                emit(text:sub(i, i))
                i = i + 1
            end
        end
    end

    return table.concat(parts), changed, warnings, directiveChanged
end

---Rewrites a manifest body. Comments are left alone. Line endings are preserved.
---@param text string
---@param fileExists fun(relative: string): boolean|nil
---@return string rewritten
---@return boolean changed
---@return string[] warnings
function Patcher.rewriteManifest(text, fileExists)
    local warnings = {}
    local parts = {}
    local changed = false
    local pathChanged = false
    local i = 1
    local n = #text

    local function emit(value)
        parts[#parts + 1] = value
    end

    local function takeString(quote)
        local j = i + 1
        local buf = { quote }
        while j <= n do
            local ch = text:sub(j, j)
            buf[#buf + 1] = ch
            if ch == '\\' then
                j = j + 1
                if j <= n then
                    buf[#buf + 1] = text:sub(j, j)
                end
            elseif ch == quote then
                break
            end
            j = j + 1
        end
        local literal = table.concat(buf)
        local inner = literal:sub(2, -2)
        local newInner, found = Patcher.rewritePath(inner, fileExists)
        if newInner ~= inner then
            changed = true
            pathChanged = true
            literal = quote .. newInner .. quote
        end
        for index = 1, #found do
            warnings[#warnings + 1] = found[index]
        end
        emit(literal)
        return j + 1
    end

    while i <= n do
        local two = text:sub(i, i + 1)
        if two == '--' then
            local eqs = text:match('^%[(=*)%[', i + 2)
            if eqs then
                local close = ']' .. eqs .. ']'
                local start = i + 2 + #eqs + 2
                local j = text:find(close, start, true)
                if not j then
                    emit(text:sub(i))
                    i = n + 1
                else
                    local stop = j + #close - 1
                    emit(text:sub(i, stop))
                    i = stop + 1
                end
            else
                local j = text:find('\n', i, true) or (n + 1)
                emit(text:sub(i, j))
                i = j + 1
            end
        elseif text:sub(i, i) == "'" or text:sub(i, i) == '"' then
            i = takeString(text:sub(i, i))
        else
            local eqs = text:match('^%[(=*)%[', i)
            if eqs then
                local close = ']' .. eqs .. ']'
                local start = i + 2 + #eqs
                local j = text:find(close, start, true)
                if not j then
                    emit(text:sub(i))
                    i = n + 1
                else
                    local stop = j + #close - 1
                    local literal = text:sub(i, stop)
                    local inner = text:sub(start, j - 1)
                    local newInner, found = Patcher.rewritePath(inner, fileExists)
                    if newInner ~= inner then
                        changed = true
                        pathChanged = true
                        literal = '[' .. eqs .. '[' .. newInner .. close
                    end
                    for index = 1, #found do
                        warnings[#warnings + 1] = found[index]
                    end
                    emit(literal)
                    i = stop + 1
                end
            else
                emit(text:sub(i, i))
                i = i + 1
            end
        end
    end

    local result = table.concat(parts)
    local named, namesChanged, nameWarnings, directiveChanged = Patcher.rewriteResourceRefs(result)
    if namesChanged then
        result = named
        changed = true
    end
    for index = 1, #nameWarnings do
        warnings[#warnings + 1] = nameWarnings[index]
    end
    if (pathChanged or directiveChanged) and not hasMarker(result) then
        local nl = newlineOf(text)
        if result ~= '' and not result:match('[\r\n]$') then
            result = result .. nl
        end
        result = result .. Patcher.MARKER .. nl
    end

    return result, result ~= text, warnings
end

function Patcher.shouldSkip(name, ignoreCsv)
    if name == Patcher.HOST or name == '' then
        return true
    end
    ignoreCsv = ignoreCsv or ''
    for item in ignoreCsv:gmatch('[^,]+') do
        if item:match('^%s*(.-)%s*$') == name then
            return true
        end
    end
    return false
end

local function defaultFs()
    return {
        read = function(path)
            local handle = io.open(path, 'rb')
            if not handle then
                return nil
            end
            local data = handle:read('a')
            handle:close()
            return data
        end,
        write = function(path, data)
            local handle, err = io.open(path, 'wb')
            if not handle then
                return nil, err
            end
            local ok, writeErr = handle:write(data)
            handle:close()
            if not ok then
                return nil, writeErr
            end
            return true
        end,
        exists = function(path)
            local handle = io.open(path, 'rb')
            if not handle then
                return false
            end
            handle:close()
            return true
        end,
        remove = function(path)
            return os.remove(path)
        end,
        rename = function(from, to)
            return os.rename(from, to)
        end,
    }
end

local function atomicReplace(path, contents, fs)
    local tmp = path .. Patcher.TMP_SUFFIX
    local ok, err = fs.write(tmp, contents)
    if not ok then
        fs.remove(tmp)
        return nil, err or 'could not write temporary manifest'
    end

    local readback = fs.read(tmp)
    if readback ~= contents then
        fs.remove(tmp)
        return nil, 'temporary manifest did not match what was written'
    end

    -- The sandbox may block os.rename. Never delete the original: fall back to
    -- writing it in place. The caller holds a verified backup either way.
    local callOk, renameResult = pcall(fs.rename, tmp, path)
    local renamed = callOk and renameResult
    if not renamed then
        fs.remove(tmp)
        local written, writeErr = fs.write(path, contents)
        if not written then
            return nil, writeErr or 'could not replace the manifest'
        end
    end

    if fs.read(path) ~= contents then
        return nil, 'manifest read-back did not match what was written'
    end

    return true
end

---Patches one manifest path. The backup is written once and never overwritten.
---@return string status unchanged|patched|restored|error
---@return string|nil detail
---@return string[]|nil warnings
function Patcher.applyFile(path, fs, fileExists)
    fs = fs or defaultFs()
    local original = fs.read(path)
    if not original then
        return 'unchanged', nil, {}
    end

    local rewritten, _, warnings = Patcher.rewriteManifest(original, fileExists)
    if rewritten == original then
        return 'unchanged', nil, warnings
    end

    local backup = path .. Patcher.BACKUP_SUFFIX
    if not fs.exists(backup) then
        local backed, backupErr = fs.write(backup, original)
        if not backed then
            return 'error', backupErr or 'could not write the backup', warnings
        end
        if fs.read(backup) ~= original then
            fs.remove(backup)
            return 'error', 'backup read-back failed; the manifest was not changed', warnings
        end
    end

    local replaced, replaceErr = atomicReplace(path, rewritten, fs)
    if replaced then
        return 'patched', nil, warnings
    end

    local saved = fs.read(backup)
    if saved and fs.read(path) ~= original then
        local restored = atomicReplace(path, saved, fs)
        if restored then
            return 'restored', replaceErr, warnings
        end
    end

    return 'error', replaceErr, warnings
end

function Patcher.manifestPaths(resourcePath)
    local paths = {}
    if not resourcePath or resourcePath == '' then
        return paths
    end
    local base = resourcePath:gsub('\\', '/'):gsub('/+$', '')
    for index = 1, #Patcher.MANIFESTS do
        paths[#paths + 1] = base .. '/' .. Patcher.MANIFESTS[index]
    end
    return paths
end

local function log(message)
    print(('[kora_lib:ox_patcher] %s'):format(message))
end

local function enabled()
    local value = GetConvar('kora_ox_patcher', 'true'):lower()
    return value ~= 'false' and value ~= '0' and value ~= 'no' and value ~= 'off'
end

local function ignoreList()
    return GetConvar('kora_ox_patcher_ignore', '')
end

local function compatExists(relative)
    local root = GetResourcePath(Patcher.HOST)
    if not root or root == '' then
        return false
    end
    local path = root:gsub('\\', '/'):gsub('/+$', '') .. '/' .. relative
    local handle = io.open(path, 'rb')
    if not handle then
        return false
    end
    handle:close()
    return true
end

local scanning = false
local rescan = false
local refreshed = false
local restarted = {}
local pendingStart = {}

local function realOxPath()
    local alias = GetResourcePath(Patcher.ALIAS)
    local host = GetResourcePath(Patcher.HOST)
    if not alias or alias == '' then
        return nil
    end
    local function norm(path)
        return path:gsub('\\', '/'):gsub('/+$', '')
    end
    if host and norm(alias) == norm(host) then
        return nil
    end
    return alias
end

local function blockRealOx(reason)
    local path = realOxPath()
    if not path then
        return false
    end
    log(('refusing ox_lib at %s. kora_lib provides ox_lib. Remove that resource. (%s)'):format(path, reason))
    if GetResourceState(Patcher.ALIAS) == 'started' or GetResourceState(Patcher.ALIAS) == 'starting' then
        StopResource(Patcher.ALIAS)
    end
    return true
end

local function patchResource(name)
    if Patcher.shouldSkip(name, ignoreList()) then
        return false
    end
    local resourcePath = GetResourcePath(name)
    if not resourcePath or resourcePath == '' then
        return false
    end

    local changed = false
    local paths = Patcher.manifestPaths(resourcePath)
    for index = 1, #paths do
        local status, detail, warnings = Patcher.applyFile(paths[index], nil, compatExists)
        if warnings then
            for warning = 1, #warnings do
                log(('%s: %s'):format(name, warnings[warning]))
            end
        end
        if status == 'patched' then
            changed = true
            log(('patched %s (%s)'):format(name, paths[index]))
        elseif status == 'restored' or status == 'error' then
            log(('failed to patch %s: %s'):format(name, detail or status))
            return false, detail or status
        end
    end

    return changed
end

local function needsPatch(name)
    if Patcher.shouldSkip(name, ignoreList()) then
        return false
    end
    local resourcePath = GetResourcePath(name)
    if not resourcePath or resourcePath == '' then
        return false
    end
    local fs = defaultFs()
    local paths = Patcher.manifestPaths(resourcePath)
    for index = 1, #paths do
        local original = fs.read(paths[index])
        if original then
            local rewritten = Patcher.rewriteManifest(original, compatExists)
            if rewritten ~= original then
                return true
            end
        end
    end
    return false
end

local function refreshOnce()
    if refreshed then
        return
    end
    refreshed = true
    ExecuteCommand('refresh')
end

local function startLater(name)
    pendingStart[name] = true
    CreateThread(function()
        local tries = 0
        while
            GetResourceState(name) == 'started'
            or GetResourceState(name) == 'starting'
            or GetResourceState(name) == 'stopping'
        do
            Wait(0)
            tries = tries + 1
            if tries > 200 then
                break
            end
        end
        StartResource(name)
    end)
end

local function scan(reason)
    if not enabled() then
        return
    end
    if scanning then
        rescan = true
        return
    end
    scanning = true

    blockRealOx(reason)
    local changed = {}
    local startedBefore = {}
    local count = GetNumResources()
    for index = 0, count - 1 do
        local name = GetResourceByFindIndex(index)
        if name and not Patcher.shouldSkip(name, ignoreList()) then
            if GetResourceState(name) == 'started' then
                startedBefore[name] = true
            end
            local ok, err = patchResource(name)
            if ok then
                changed[#changed + 1] = name
            elseif err then
                log(('left %s stopped: %s'):format(name, err))
            end
        end
    end

    if #changed > 0 then
        refreshOnce()
        for index = 1, #changed do
            local name = changed[index]
            if startedBefore[name] and not restarted[name] then
                restarted[name] = true
                log(
                    ('restarting %s once. It started before kora_lib, so its old manifest was already loaded. Ensure kora_lib above other resources.'):format(
                        name
                    )
                )
                StopResource(name)
                startLater(name)
            end
        end
    end

    scanning = false
    if rescan then
        rescan = false
        scan(reason .. ' follow-up')
    end
end

function Patcher.unpatch(name)
    local resourcePath = GetResourcePath(name)
    if not resourcePath or resourcePath == '' then
        return false, 'resource was not found'
    end

    local fs = defaultFs()
    local restored = 0
    local paths = Patcher.manifestPaths(resourcePath)
    for index = 1, #paths do
        local path = paths[index]
        local backup = path .. Patcher.BACKUP_SUFFIX
        local saved = fs.read(backup)
        if saved then
            local ok, err = atomicReplace(path, saved, fs)
            if not ok then
                return false, err
            end
            restored = restored + 1
            log(('restored %s from %s'):format(path, backup))
        end
    end

    if restored == 0 then
        return false, 'no backup'
    end
    ExecuteCommand('refresh')
    return true
end

function Patcher.start()
    AddEventHandler('onResourceStarting', function(resource)
        if resource == Patcher.ALIAS then
            if realOxPath() then
                CancelEvent()
                blockRealOx('onResourceStarting')
            end
            return
        end

        if pendingStart[resource] then
            pendingStart[resource] = nil
            return
        end

        if not enabled() or Patcher.shouldSkip(resource, ignoreList()) then
            return
        end
        if not needsPatch(resource) then
            return
        end

        CancelEvent()
        local _, err = patchResource(resource)
        if err then
            log(('refusing to start %s: %s'):format(resource, err))
            return
        end

        ExecuteCommand('refresh')
        log(('patched %s before start and will start it on the next tick'):format(resource))
        startLater(resource)
    end)

    AddEventHandler('onResourceListRefresh', function()
        scan('onResourceListRefresh')
    end)

    RegisterCommand('kora_ox_unpatch', function(source, args)
        if source ~= 0 then
            print('kora_ox_unpatch is console-only')
            return
        end

        local target = args[1]
        if not target or target == '' then
            print('usage: kora_ox_unpatch <resource|all>')
            return
        end

        if target == 'all' then
            local count = GetNumResources()
            for index = 0, count - 1 do
                local name = GetResourceByFindIndex(index)
                if name and name ~= Patcher.HOST then
                    Patcher.unpatch(name)
                end
            end
            return
        end

        local ok, err = Patcher.unpatch(target)
        if not ok then
            print(err)
        end
    end, true)

    scan('kora_lib start')
end

if type(GetNumResources) == 'function' and not rawget(_G, 'KORA_OX_PATCHER_EMBEDDED') then
    Patcher.start()
end

return Patcher
