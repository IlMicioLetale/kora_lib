Config.discord = {
    roleSyncInterval = 300000,
    cacheMaxAge = 600000,
    databaseTimeout = 60000,
}

-- Kora.guard: how rejected client requests are handled. Violations are always
-- dropped and logged; players are kicked (never banned) when they repeat them.
Config.guard = {
    kickAfter = 10, -- violations inside kickWindow before a kick; 0 disables kicking
    kickWindow = 5, -- minutes
    logFile = 'logs/guard.log', -- relative to this resource; false disables the file log
    discordWebhook = '', -- optional; leave empty to keep violations out of Discord
}
