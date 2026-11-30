-- ox_inventory adapter. Same signatures as the kora_inventory provider; `reason`
-- has no ox equivalent and is ignored. Item `info` maps to ox metadata.
local inventory = exports.ox_inventory

function Kora.bridge.hasItem(src, item, amount)
    return (inventory:Search(src, 'count', item) or 0) >= (amount or 1)
end

function Kora.bridge.canAddItem(src, item, amount)
    return inventory:CanCarryItem(src, item, amount) and true or false
end

function Kora.bridge.addItem(src, item, amount, slot, info)
    return inventory:AddItem(src, item, amount, info, slot) and true or false
end

function Kora.bridge.removeItem(src, item, amount, slot)
    return inventory:RemoveItem(src, item, amount, nil, slot) and true or false
end

function Kora.bridge.setItemInfo(src, _, info, slot)
    inventory:SetMetadata(src, slot, info)
    return true
end

function Kora.bridge.getFreeWeight(src)
    local owned = inventory:GetInventory(src)
    return owned and (owned.maxWeight - owned.weight) or 0
end

function Kora.bridge.createInventory(id)
    inventory:RegisterStash(id, id, 50, 100000)
    return true
end

exports('bridge_hasItem', Kora.bridge.hasItem)
exports('bridge_canAddItem', Kora.bridge.canAddItem)
exports('bridge_addItem', Kora.bridge.addItem)
exports('bridge_removeItem', Kora.bridge.removeItem)
exports('bridge_setItemInfo', Kora.bridge.setItemInfo)
exports('bridge_getFreeWeight', Kora.bridge.getFreeWeight)
exports('bridge_createInventory', Kora.bridge.createInventory)
