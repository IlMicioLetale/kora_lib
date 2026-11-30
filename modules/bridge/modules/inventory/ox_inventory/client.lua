function Kora.bridge.hasItem(item, amount)
    return (exports.ox_inventory:Search('count', item) or 0) >= (amount or 1)
end

function Kora.bridge.imageUrl(name)
    return ('nui://ox_inventory/web/images/%s.webp'):format(name)
end

exports('bridge_hasItem', Kora.bridge.hasItem)
exports('bridge_imageUrl', Kora.bridge.imageUrl)
