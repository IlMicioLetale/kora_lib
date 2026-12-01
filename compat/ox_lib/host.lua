---Runs the vendored ox_lib resource scripts inside a sandbox.
---lib, cache and require stay in that sandbox. kora_lib's own globals are not touched.
---Chunk names stay @@ox_lib/... so upstream's @ox_lib/resource check still passes.

local OX = 'ox_lib'
local ROOT = 'compat/ox_lib/'

local sandbox = {}
local env = setmetatable(sandbox, { __index = _G })

local function hostedState(name)
    if name == OX then
        return GetResourceState('kora_lib')
    end

    return GetResourceState(name)
end

local function hostedFile(resource, path)
    if resource == OX then
        return LoadResourceFile('kora_lib', ROOT .. path)
    end

    return LoadResourceFile(resource, path)
end

local koraProxy = {}
setmetatable(koraProxy, {
    __index = function(_, key)
        local method = type(key) == 'string' and key:match('^ox_(.+)$')
        if method then
            return function(self, ...)
                local fn = Kora.ox[method]
                if type(fn) ~= 'function' then
                    error(('Kora.ox.%s is not available'):format(method), 2)
                end
                if self == koraProxy then
                    return fn(...)
                end
                return fn(self, ...)
            end
        end

        return exports.kora_lib[key]
    end,
})

local exportsProxy = setmetatable({}, {
    __call = function(_, key, fn)
        Kora.compat.provideExport(OX, key, fn)
    end,
    __index = function(_, resource)
        if resource == 'kora_lib' then
            return koraProxy
        end
        return exports[resource]
    end,
})

local function relayStop(name, fn)
    return AddEventHandler(name, function(resourceName, ...)
        fn(resourceName, ...)
        if resourceName == 'kora_lib' then
            fn(OX, ...)
        end
    end)
end

env.GetCurrentResourceName = function()
    return OX
end

-- Upstream lazy imports call load(chunk, name) with no environment. Default them
-- to the sandbox so `lib` and `cache` resolve there, not in kora_lib's globals.
env.load = function(chunk, chunkName, mode, chunkEnv)
    if chunkEnv == nil then
        chunkEnv = env
    end

    return load(chunk, chunkName, mode, chunkEnv)
end

env.GetResourceState = hostedState
env.LoadResourceFile = hostedFile
env.exports = exportsProxy

env.AddEventHandler = function(name, fn)
    if name == 'onResourceStop' or name == 'onClientResourceStop' then
        return relayStop(name, fn)
    end

    return AddEventHandler(name, fn)
end

local shared = {
    'resource/init.lua',
    'resource/callbacks/shared.lua',
    'resource/version/shared.lua',
}

local client = {
    'resource/client.lua',
    -- Not upstream's resource/cache/client.lua: that runs its own 100 ms loop. This one is fed by
    -- Kora.cache, which already refreshes the same state.
    'resource/cache/kora_client.lua',
    'resource/locale/client.lua',
    'resource/vehicleProperties/client.lua',
    'resource/progressProps/client.lua',
    'resource/interface/client.lua',
    'resource/zoneCreator/client.lua',
    'resource/lifecycle/client.lua',
}

local server = {
    'imports/callback/server.lua',
    'imports/hook/shared.lua',
    'imports/registerHook/shared.lua',
    'imports/getFilesInDirectory/server.lua',
    'resource/acl/server.lua',
    'resource/server.lua',
    'resource/locale/server.lua',
    'resource/state/server.lua',
    'resource/vehicleProperties/server.lua',
    'resource/version/server.lua',
    'resource/interface/server/progress.lua',
    'resource/interface/server/txadmin.lua',
    'resource/zoneCreator/server.lua',
    'resource/lifecycle/server.lua',
}

local function loadOx(relative)
    local source = LoadResourceFile('kora_lib', ROOT .. relative)
    if not source then
        error(('ox_lib host missing @kora_lib/%s%s'):format(ROOT, relative), 0)
    end

    local chunk, compileError = load(source, ('@@ox_lib/%s'):format(relative), 't', env)
    if not chunk then
        error(compileError, 0)
    end

    local ok, runError = xpcall(chunk, debug.traceback)
    if not ok then
        error(('ox_lib host failed @ox_lib/%s\n%s'):format(relative, runError), 0)
    end
end

local function loadList(list)
    for index = 1, #list do
        loadOx(list[index])
    end
end

loadList(shared)
if IsDuplicityVersion() then
    loadList(server)
else
    loadList(client)
end
