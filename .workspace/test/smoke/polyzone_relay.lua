local scriptDir = debug.getinfo(1, 'S').source:match('@?(.*/)') or './'
local root = scriptDir .. '../../../'
package.path = scriptDir .. '../?.lua;' .. package.path

local harness = require('harness')
local mocks = require('mocks')
local net = mocks.install()

local exportHandlers = {}
local baseAddEventHandler = _G.AddEventHandler
_G.AddEventHandler = function(name, handler)
    if name:find('^__cfx_export_') then
        exportHandlers[name] = handler
        return
    end
    return baseAddEventHandler(name, handler)
end

dofile(root .. 'config.lua')
dofile(root .. 'build/initiate.lua')
Kora.compat.isCallable = function(value)
    return type(value) == 'function'
end
dofile(root .. 'modules/bridge/compat/shared/provide_export.lua')
dofile(root .. 'compat/PolyZone/relay.lua')

local function exported()
    local fn
    exportHandlers['__cfx_export_PolyZone_TriggerZoneEvent'](function(value)
        fn = value
    end)
    return fn
end

harness.test('clients cannot relay arbitrary PolyZone events', function()
    _G.source = 42
    net.fire('PolyZone:TriggerZoneEvent', 'legacy:event', 'payload')
    _G.source = nil
    harness.assertEqual(#net.triggeredClientEvents, 0)
end)

harness.test('server event and export relay valid legacy messages', function()
    _G.source = 0
    net.fire('PolyZone:TriggerZoneEvent', 'legacy:event', 'from-server')
    _G.source = nil
    exported()('legacy:export', 'from-export')

    harness.assertEqual(#net.triggeredClientEvents, 2)
    harness.assertEqual(net.triggeredClientEvents[1].name, '__PolyZone__:legacy:event')
    harness.assertEqual(net.triggeredClientEvents[1].target, -1)
    harness.assertEqual(net.triggeredClientEvents[2].name, '__PolyZone__:legacy:export')
end)

harness.test('the relay rejects an empty event name', function()
    harness.assertThrows(function()
        exported()('')
    end)
end)

harness.report('polyzone relay')
