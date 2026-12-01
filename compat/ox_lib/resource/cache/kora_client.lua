--[[
    kora_lib replacement for ox_lib 3.39.0 resource/cache/client.lua
    (https://github.com/overextended/ox_lib, LGPL-3.0 or higher, Copyright © 2025 Linden).

    Upstream refreshes ped/vehicle/seat/weapon in its own 100 ms loop. kora_lib already keeps that
    state in Kora.cache (one shared refresh, Config.cache.tickInterval), so this file feeds ox's
    `cache` from Kora.cache.onChange instead of running a second loop. Keys, values and the
    `ox_lib:cache:<key>` events stay the same as upstream, except:
      - updates follow Kora's refresh interval (200 ms by default) rather than 100 ms;
      - `mount` is not provided (kora_lib is GTA V only; upstream sets it on RedM).
    host.lua loads this file instead of upstream's resource/cache/client.lua.
]]

local cache = _ENV.cache
cache.playerId = PlayerId()
cache.serverId = GetPlayerServerId(cache.playerId)

function cache:set(key, value)
    if value ~= self[key] then
        TriggerEvent(('ox_lib:cache:%s'):format(key), value, self[key])
        self[key] = value

        return true
    end
end

local UNARMED = joaat('WEAPON_UNARMED')

-- Upstream skips every check while PlayerPedId() is 0 (ped swap in progress).
local function pedReady()
    local ped = Kora.cache.get('ped')
    return ped ~= nil and ped ~= 0
end

local function syncPed(ped)
    if ped and ped ~= 0 then
        cache:set('ped', ped)
    end
end

local function syncVehicle()
    if not pedReady() then return end

    local vehicle = Kora.cache.get('vehicle')
    if vehicle then
        if vehicle ~= cache.vehicle then
            cache:set('seat', false)
        end

        cache:set('vehicle', vehicle)
        cache:set('seat', Kora.cache.get('seat') or false)
    else
        cache:set('vehicle', false)
        cache:set('seat', false)
    end
end

-- Kora.cache 'weapon' is GetSelectedPedWeapon (the unarmed hash when empty-handed);
-- upstream reports false for no weapon.
local function syncWeapon(weapon)
    if not pedReady() then return end

    cache:set('weapon', (weapon and weapon ~= 0 and weapon ~= UNARMED) and weapon or false)
end

syncPed(Kora.cache.get('ped'))
syncVehicle()
syncWeapon(Kora.cache.get('weapon'))

Kora.cache.onChange('ped', syncPed)
Kora.cache.onChange('vehicle', syncVehicle)
Kora.cache.onChange('seat', syncVehicle)
Kora.cache.onChange('weapon', syncWeapon)

function lib.cache(key)
    return cache[key]
end
