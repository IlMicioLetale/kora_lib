> [!WARNING]
> **Kora Framework is in alpha and actively being developed.**
>
> This resource is a work in progress. Features may be incomplete or unstable,
> and APIs, configuration, and behavior may change. It is not ready for production use.
>
> **Help shape Kora:** try it out, share feedback, report bugs through this
> repository’s Issues, and contribute improvements through pull requests.

# kora_lib

The shared client/server library of the Kora framework. One `Kora.<module>.<function>` API for interface components, callbacks, events, configuration, permissions, world queries, entities, zones, streaming, logging and other utilities used by every Kora resource.

## Features

- Single typed `Kora.<module>.<function>` namespace, with LuaLS declarations in `types.lua`.
- Themed NUI components (notify, text UI, progress bar, menus, input dialogs, minigames) built on `kora_theme`.
- Callbacks, events, state bags, permissions, config loading (`Kora.config`, `config.local.lua`) and structured logging (`Kora.logging`).
- Zones, entities, streaming, raycast, camera, blips, keybinds, screenshot, sound, skills and more.

## Requirements

- `kora_theme` (the only manifest dependency).
- A current FiveM server build with OneSync.

## Installation

The normal path is the Kora installer / txAdmin recipe, which installs and orders everything for you. Manually, start `kora_theme` first:

```cfg
ensure kora_theme
ensure kora_lib
```

Load the proxy from each consumer resource:

```lua
dependency 'kora_lib'
shared_script '@kora_lib/init.lua'
```

## Documentation

The documentation source lives in `.workspace/docs/` (start at `.workspace/docs/index.md`):

- [Installation](.workspace/docs/installation.md)
- [Using the API](.workspace/docs/using-the-api.md)
- [API reference](.workspace/docs/reference.md)
- [Performance and lifecycle](.workspace/docs/performance.md)
- [Legacy compatibility](.workspace/docs/legacy-compat.md)
- [ox_lib migration](.workspace/docs/migration/ox-lib.md)

Module guides live beside their implementations and are checked against the public API by the test suite.

## Logging

Use [Kora.logging](modules/logging/docs.md) for server/client diagnostics, optional targeted client capture, JavaScript/NUI adapters and structured console export.

## Compatibility

kora_lib `provide`s `qb-menu`, `qb-input`, `progressbar`, `qb-radialmenu`, `qb-minigames`, `screenshot-basic` and `ox_lib`, and registers their public exports, so scripts written for those resources run unchanged. When kora_lib starts, it rewrites manifest imports of `@ox_lib/...`, `@qb-core/shared/...` (locale, main, items, jobs, gangs, vehicles, weapons, locations) and `@PolyZone/...` to kora_lib-hosted copies, and records them in a `kora_compat` marker. Do not also start a resource named `ox_lib`, or the standalone PolyZone and qb-core wrappers. See [Legacy compatibility](.workspace/docs/legacy-compat.md).

## Development

```sh
.workspace/test/run.sh
```

## Licence

GPL-3.0, see [LICENSE](LICENSE).
