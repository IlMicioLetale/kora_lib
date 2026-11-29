Config.discord = {
    roleSyncInterval = 300000,
    cacheMaxAge = 600000,
    databaseTimeout = 60000,
}

-- Kora.guard: how rejected client requests are handled. Violations are always
-- dropped and logged; players are kicked (never banned) when they repeat them.
Config.guard = {
    rateLimits = true, -- false disables every guard rate limit: Kora.guard.rate and the default registration limit
    kickAfter = 25, -- violations inside kickWindow before a kick; 0 disables kicking
    kickWindow = 5, -- minutes
    logFile = 'logs/guard.log', -- relative to this resource; false disables the file log
    discordWebhook = '', -- optional; leave empty to keep violations out of Discord
    -- Applied to every Kora.events/callback.register call without its own `rateLimit`.
    -- `rateLimit = false` on a registration opts that one out; `defaultRateLimit = false` disables this server-wide.
    defaultRateLimit = {
        max = 120,
        window = 10000, -- ms
        exempt = {}, -- exact event/callback names that keep no default limit
        exemptPrefixes = { 'kora_phone:' }, -- phone routes already carry their own per-route limits
    },
}
