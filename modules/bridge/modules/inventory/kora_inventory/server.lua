-- kora_inventory (and any resource that provides the upstream qb-inventory
-- surface). Signatures follow qb-inventory so existing call sites swap one for
-- one. The caller's resource name becomes the default `reason`, because the
-- inventory's item-creation audit log would otherwise attribute every add made
-- through this export to kora_lib.
local inventory = exports['qb-inventory']

local function callerReason(reason)
    return reason or GetInvokingResource()
end

function Kora.bridge.hasItem(src, item, amount)
    return inventory:HasItem(src, item, amount)
end

function Kora.bridge.canAddItem(src, item, amount)
    return inventory:CanAddItem(src, item, amount)
end

function Kora.bridge.addItem(src, item, amount, slot, info, reason)
    return inventory:AddItem(src, item, amount, slot, info, callerReason(reason))
end

function Kora.bridge.removeItem(src, item, amount, slot, reason)
    return inventory:RemoveItem(src, item, amount, slot, callerReason(reason))
end

function Kora.bridge.setItemInfo(src, item, info, slot)
    return inventory:SetItemData(src, item, 'info', info, slot)
end

function Kora.bridge.getFreeWeight(src)
    return inventory:GetFreeWeight(src)
end

function Kora.bridge.createInventory(id)
    return inventory:CreateInventory(id)
end

exports('bridge_hasItem', Kora.bridge.hasItem)
exports('bridge_canAddItem', Kora.bridge.canAddItem)
exports('bridge_addItem', Kora.bridge.addItem)
exports('bridge_removeItem', Kora.bridge.removeItem)
exports('bridge_setItemInfo', Kora.bridge.setItemInfo)
exports('bridge_getFreeWeight', Kora.bridge.getFreeWeight)
exports('bridge_createInventory', Kora.bridge.createInventory)
