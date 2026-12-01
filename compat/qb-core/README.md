# qb-core shared forwarders

Forwarders for `@qb-core/shared/*.lua` and `@qb-core/config.lua`, ported from the standalone KoraFiveM/qb-core
wrapper (GPL-3.0, see `LICENSE`). `server/ox_patcher.lua` rewrites a consumer's includes to these files.
`locale.lua` runs kora_core's `shared/locale.lua` in the consumer's VM. The data files read kora_core
through the `qb-core` export identity at load time. `shared/_forward.lua` holds the shared pull helpers.
Tests: `.workspace/test/smoke/qb_core_shared.lua`.
