function Kora.bridge.hasItem(item, amount)
    return exports['qb-inventory']:HasItem(item, amount)
end

-- First configured artwork URL for an item name, for other resources' NUIs.
function Kora.bridge.imageUrl(name)
    return exports.kora_inventory:imageUrl(name)
end

exports('bridge_hasItem', Kora.bridge.hasItem)
exports('bridge_imageUrl', Kora.bridge.imageUrl)
