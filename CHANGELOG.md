# Changelog

All notable changes to this project are documented in this file. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses [Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added
- kora_lib hosts the ox_lib 3.39.0 surface and rewrites `@ox_lib/...` manifest imports at boot.
- The same patcher rewrites `@qb-core/shared/*` and `@qb-core/config.lua` includes (including the `Locale` class) and `@PolyZone/*` includes to kora_lib-hosted copies, so the standalone qb-core and PolyZone wrappers are no longer needed. `dependency 'PolyZone'` is redirected to kora_lib.
- `kora_compat` manifest marker listing the shims a resource uses (`ox`, `qb_locale`, `qb_shared`, `polyzone`). `@kora_lib/init.lua` reads it once and loads only those shims. `kora_ox_compat 'yes'` is still read as `ox`.
- The patcher logs the `add_filesystem_permission kora_lib write <resource>` line when it cannot write a manifest, and warns once per resource and path for `@qb-core/...` or `@PolyZone/...` includes it cannot map.
- `PolyZone:TriggerZoneEvent` server event and `exports.PolyZone:TriggerZoneEvent` are served by kora_lib.

## [1.0.0]

First stable release as part of the Kora 1.0 suite.
