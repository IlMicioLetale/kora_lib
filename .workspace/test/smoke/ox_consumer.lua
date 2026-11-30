local scriptDir = debug.getinfo(1, 'S').source:match('@?(.*/)') or './'
local testDir = scriptDir .. '../'
local repoRoot = testDir .. '../../'
package.path = testDir .. '?.lua;' .. package.path

local harness = require('harness')

local function runInit(marker)
    local loaded = {}
    _G.OX_LOADER_RAN = false
    _G.exports = { kora_lib = {} }
    _G.IsDuplicityVersion = function()
        return true
    end
    _G.AddEventHandler = function() end
    _G.GetCurrentResourceName = function()
        return 'consumer'
    end
    _G.GetResourceMetadata = function(_, key)
        if key == 'kora_ox_compat' then
            return marker
        end
    end
    _G.LoadResourceFile = function(_, path)
        loaded[#loaded + 1] = path
        if path == 'compat/ox_lib/init.lua' then
            return 'OX_LOADER_RAN = true\n'
        end
        error('unexpected LoadResourceFile ' .. tostring(path))
    end

    dofile(repoRoot .. 'init.lua')
    return loaded, _G.OX_LOADER_RAN == true
end

harness.test('the ox loader stays unloaded without the marker', function()
    local loaded, ran = runInit(nil)
    harness.assertEqual(#loaded, 0, 'no file loaded')
    harness.assertFalse(ran, 'loader did not run')
end)

harness.test('the ox loader stays unloaded when the marker is not yes', function()
    local loaded, ran = runInit('no')
    harness.assertEqual(#loaded, 0, 'no file loaded')
    harness.assertFalse(ran, 'loader did not run')
end)

harness.test('the ox loader runs only when the marker is yes', function()
    local loaded, ran = runInit('yes')
    harness.assertEqual(loaded[1], 'compat/ox_lib/init.lua', 'loader path')
    harness.assertEqual(#loaded, 1, 'only the loader')
    harness.assertTrue(ran, 'loader ran')
end)

harness.report('ox consumer')
