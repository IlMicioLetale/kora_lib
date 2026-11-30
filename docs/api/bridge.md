---
title: Bridge
sidebar_position: 52
---

# Bridge

`Kora.bridge` contains the functions provided by the configured bridge modules. See the [module guide](../../modules/bridge/docs.md) for provider layout and adapter guidance.

Namespace: `Kora.bridge` · Source: `modules/bridge/bridge_init.lua`

## Provider configuration

`Config.Bridge` maps each bridge area to a provider folder. `bridge_init.lua` uses the area key and provider value to load that provider's optional `shared.lua` and current realm file from `modules/bridge/modules/<area>/<provider>/`.

```lua
Config.Bridge = {
    banking = 'kora_banking',
    bossmenu = 'kora_bossmenu',
    clothing = 'illenium-appearance',
    dispatch = 'kora_dispatch',
    doorlock = 'kora_doorlock',
    fuel = 'kora_fuel',
    helptext = 'kora_lib',
    inventory = 'kora_inventory',
    notify = 'kora_lib',
    vehiclekeys = 'kora_vehiclekeys',
}
```

The provider folder defines the public functions directly with `function Kora.bridge.<method>(...)`. Each function is registered as an export named `bridge_<method>` from the same provider file.

## Functions

The loaded provider defines the available functions for its area and realm. Current Kora providers include:

- Banking, server: `addSocietyMoney`, `removeSocietyMoney`, `getSocietyAccountBalance`, `executeSocietyTransaction`, `createSocietyBankStatement`
- Boss menu, client/server: menu and business account functions
- Clothing, client/server: wardrobe, appearance, and admin session functions
- Dispatch, server: call and alert functions
- Doorlock, client/server: door lookup and state functions
- Fuel, client: fuel and electric vehicle functions
- Help text, client: `showHelpText`, `updateHelpText`, `hideHelpText`
- Inventory, server: `hasItem(src, item, amount?)`, `canAddItem(src, item, amount)`, `addItem(src, item, amount, slot?, info?, reason?)`, `removeItem(src, item, amount, slot?, reason?)`, `setItemInfo(src, item, info, slot)`, `getFreeWeight(src)`, `createInventory(id)`; client: `hasItem(item, amount?)`, `imageUrl(name)`. Signatures follow qb-inventory so call sites swap one for one. The `kora_inventory` provider (default) calls the `qb-inventory` exports that kora_inventory provides and works with any resource exposing them; it also passes the calling resource's name as a trailing argument, which kora_inventory accepts only from kora_lib, so its audit log, hooks and per-resource anomaly counter still name the real caller. `ox_inventory` is the ox adapter (`reason` is ignored, `info` maps to metadata). Other inventories (for example qs-inventory) have no provider; add one under `modules/bridge/modules/inventory/<name>/` after checking that inventory's exports.
- Notify, client: `sendNotify(payload)`; server: `sendNotify(source, payload)`
- Vehicle keys, server: `giveKeys`, `removeKeys`, `hasKeys`

For clothing, choose `kora_clothing` or `illenium-appearance` with `Config.Bridge.clothing`. The iLLenium adapter maps wardrobe and service menus to its client events and uses its appearance exports for applying appearance data. Its `applyAppearanceToPed` input must use iLLenium's appearance format.

The provider functions' return values and errors pass through directly. If a provider file is absent for the current realm, its functions are not available in that realm.
