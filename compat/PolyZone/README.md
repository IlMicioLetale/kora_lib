# PolyZone shim

PolyZone 2.6.2 API over `Kora.zones`, ported from the standalone KoraFiveM/PolyZone wrapper
(MIT, see `LICENSE`). `server/ox_patcher.lua` rewrites a consumer's `@PolyZone/client.lua`,
`BoxZone.lua`, `CircleZone.lua`, `ComboZone.lua` and `EntityZone.lua` includes to these files, and they run
in the consumer's VM. `relay.lua` runs once in kora_lib and serves `TriggerZoneEvent`.
Tests: `.workspace/test/smoke/polyzone_shim.lua` and `polyzone_relay.lua`.
