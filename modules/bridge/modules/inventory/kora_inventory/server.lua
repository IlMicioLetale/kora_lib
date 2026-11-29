-- kora_inventory (and any resource that provides the upstream qb-inventory
-- surface). Signatures follow qb-inventory so existing call sites swap one for
-- one.
local inventory = exports['qb-inventory']

-- This code runs inside kora_lib, so the inventory sees kora_lib as the invoker.
-- The real calling resource goes as a trailing argument after `isInternalMove`;
-- kora_inventory honours it only when the call comes from kora_lib itself, so
-- no other resource can pick the name its audit entries are filed under.
function Kora.bridge.hasItem(src, item, amount)
    return inventory:HasItem(src, item, amount)
end

function Kora.bridge.canAddItem(src, item, amount)
    return inventory:CanAddItem(src, item, amount)
end

function Kora.bridge.addItem(src, item, amount, slot, info, reason)
    return inventory:AddItem(src, item, amount, slot, info, reason, nil, GetInvokingResource())
end

function Kora.bridge.removeItem(src, item, amount, slot, reason)
    return inventory:RemoveItem(src, item, amount, slot, reason, nil, GetInvokingResource())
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
