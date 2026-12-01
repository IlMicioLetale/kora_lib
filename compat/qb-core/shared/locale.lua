-- Runs kora_core's shared/locale.lua in the consumer's VM, which defines the Locale class.
-- Loading it with load() here keeps `Locale` in the including resource, not in kora_lib.
local chunk = LoadResourceFile('kora_core', 'shared/locale.lua')
assert(chunk, '[kora_lib:qb-core] could not read kora_core/shared/locale.lua -- is kora_core present?')
local fn = assert(load(chunk, '@kora_core/shared/locale.lua'))
fn()
