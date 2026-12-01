-- Runs each compat/qb-core file the way a consumer VM would: fresh globals, mocked
-- LoadResourceFile and exports. kora_core is mocked; its real Locale file is loaded when present.
local scriptDir = debug.getinfo(1, 'S').source:match('@?(.*/)') or './'
local root = scriptDir .. '../../../'
package.path = scriptDir .. '../?.lua;' .. package.path

local harness = require('harness')

local function readFile(path)
    local handle = io.open(path, 'rb')
    if not handle then
        return nil
    end
    local data = handle:read('a')
    handle:close()
    return data
end

local LOCALE_STUB = 'Locale = {}\nLocale.__index = Locale\nfunction Locale:new() return setmetatable({}, Locale) end\n'

local function run(file, opts)
    opts = opts or {}
    _G.QBShared, _G.QBConfig, _G.Locale = opts.keep and _G.QBShared or nil, nil, nil
    _G.Citizen = { Trace = function() end }
    _G.GetConvarInt = function(_, default)
        return default
    end
    local loaded = {}
    _G.LoadResourceFile = function(resource, path)
        loaded[#loaded + 1] = resource .. ':' .. path
        if resource == 'kora_lib' then
            return readFile(root .. path)
        end
        if resource == 'kora_core' and path == 'shared/locale.lua' and not opts.noCore then
            return LOCALE_STUB
        end
    end
    local shared = {
        Items = { bread = { name = 'bread' } },
        Jobs = { police = { grades = { ['0'] = {} } } },
        Gangs = { ballas = {} },
        Vehicles = { adder = {} },
        VehicleHashes = { [1] = 'adder' },
        Weapons = { w = {} },
        Locations = { a = {} },
        StarterItems = { phone = { amount = 1, item = 'phone' } },
        MaleNoGloves = { [0] = true },
        FemaleNoGloves = { [0] = true },
    }
    _G.exports = setmetatable({}, {
        __index = function(_, resource)
            assert(resource == 'qb-core', 'forwarders must call the qb-core export identity')
            return setmetatable({}, {
                __index = function(_, fn)
                    return function(_, arg)
                        if opts.down then
                            error('No such export ' .. fn)
                        end
                        if fn == 'GetShared' and not opts.noGetShared then
                            return shared[arg]
                        end
                        if fn == 'GetCoreObject' then
                            return { Shared = shared, Config = { MaxPlayers = 12 } }
                        end
                        error('No such export ' .. fn)
                    end
                end,
            })
        end,
    })
    assert(loadfile(root .. 'compat/qb-core/' .. file))()
    return _G, loaded
end

harness.test('locale.lua defines the Locale class from kora_core in the consumer VM', function()
    local env, loaded = run('shared/locale.lua')
    harness.assertEqual(type(env.Locale), 'table')
    harness.assertEqual(type(env.Locale.new), 'function')
    harness.assertEqual(loaded[1], 'kora_core:shared/locale.lua')
end)

harness.test('locale.lua fails with a clear message when kora_core is absent', function()
    local ok, err = pcall(run, 'shared/locale.lua', { noCore = true })
    harness.assertFalse(ok)
    harness.assertTrue(tostring(err):find('kora_core', 1, true) ~= nil, tostring(err))
end)

harness.test('data forwarders read kora_core through the qb-core export', function()
    harness.assertEqual(run('shared/items.lua').QBShared.Items.bread.name, 'bread')
    harness.assertTrue(run('shared/jobs.lua').QBShared.Jobs.police ~= nil)
    harness.assertTrue(run('shared/gangs.lua').QBShared.Gangs.ballas ~= nil)
    local vehicles = run('shared/vehicles.lua').QBShared
    harness.assertTrue(vehicles.Vehicles.adder ~= nil and vehicles.VehicleHashes[1] == 'adder')
    harness.assertTrue(run('shared/weapons.lua').QBShared.Weapons.w ~= nil)
    harness.assertTrue(run('shared/locations.lua').QBShared.Locations.a ~= nil)
    harness.assertEqual(run('config.lua').QBConfig.MaxPlayers, 12)
end)

harness.test('forwarders fall back to GetCoreObject and survive kora_core being down', function()
    harness.assertTrue(run('shared/items.lua', { noGetShared = true }).QBShared.Items.bread ~= nil)
    local items = run('shared/items.lua', { down = true }).QBShared.Items
    harness.assertTrue(type(items) == 'table' and next(items) == nil)
    harness.assertTrue(run('config.lua', { down = true }).QBConfig.Money ~= nil)
end)

harness.test('main.lua defines the stock QBShared helpers', function()
    local shared = run('shared/main.lua').QBShared
    harness.assertEqual(#shared.RandomStr(8), 8)
    harness.assertTrue(shared.RandomInt(5):match('^%d+$') ~= nil)
    harness.assertEqual(#shared.SplitStr('a,b,c', ','), 3)
    harness.assertEqual(shared.Trim('  x '), 'x')
    harness.assertEqual(shared.FirstToUpper('abc'), 'Abc')
    harness.assertTrue(shared.Round(1.2345, 2) == 1.23 and shared.Round(1.5) == 2)
    harness.assertTrue(shared.IsFunction(print) and not shared.IsFunction({}))
    harness.assertTrue(shared.StarterItems.phone.item == 'phone' and shared.MaleNoGloves[0] == true)
end)

harness.test('items.lua keeps helpers that main.lua already defined', function()
    run('shared/main.lua')
    local shared = run('shared/items.lua', { keep = true }).QBShared
    harness.assertTrue(shared.Trim ~= nil and shared.Items ~= nil)
end)

harness.report('qb-core shared forwarders')
