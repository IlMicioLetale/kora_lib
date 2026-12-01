-- Server relay for PolyZone's `TriggerZoneEvent`. Stock PolyZone registered this in its own
-- resource; kora_lib hosts it now. It is not an import target: a consumer's '@PolyZone/server.lua'
-- is left alone by the patcher because running it in a second VM would duplicate the relay.
local eventPrefix = '__PolyZone__:'

local function triggerZoneEvent(eventName, ...)
    assert(type(eventName) == 'string' and eventName ~= '', 'eventName must be a non-empty string')
    TriggerClientEvent(eventPrefix .. eventName, -1, ...)
end

RegisterNetEvent('PolyZone:TriggerZoneEvent')
AddEventHandler('PolyZone:TriggerZoneEvent', function(eventName, ...)
    if source ~= nil and source ~= 0 then
        return
    end
    triggerZoneEvent(eventName, ...)
end)

Kora.compat.provideExport('PolyZone', 'TriggerZoneEvent', triggerZoneEvent)
