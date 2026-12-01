---
title: "Guard"
sidebar_position: 25
---


# Kora.guard

Server-side helpers for validating what a client sends. Every function reports
failure through its return values and never raises, so a handler can reject a
request without producing a script error.

```lua
Kora.events.register('shop:buy', function(src, item, count)
    if not Kora.guard.rate(src, 'shop:buy', 10, 10000) then return end
    local amount = Kora.guard.amount(count, { min = 1, max = 50 })
    if not amount then
        Kora.guard.violation(src, 'shop.amount')
        return
    end
    -- ...
end)
```

## Functions

| Function | Returns | Purpose |
| --- | --- | --- |
| `Kora.guard.rate(src, key, max, windowMs)` | `ok, reason?` | Allows `max` calls per fixed window for a player and key; always allows when `Config.guard.rateLimits = false`. |
| `Kora.guard.amount(value, opts?)` | `number?, reason?` | Finite number within `min` (default 1) and `max` (default 1000000); integers only unless `integer = false`. |
| `Kora.guard.string(value, opts?)` | `string?, reason?` | String within `min` (default 1) and `max` (default 64) bytes, without control characters, optionally matching `pattern`. |
| `Kora.guard.player(src, target, opts?)` | `target?, reason?` | Target is online, is not the caller unless `allowSelf`, and is within `maxDistance` (default 5.0; `false` skips the check). |
| `Kora.guard.near(src, coords, radius?)` | `ok, reason?` | Non-raising form of `Kora.distance.player`. |
| `Kora.guard.job(src, opts)` | `ok, reason?` | Checks job `names`, job `types`, `onduty` and `minGrade` through kora_core. |
| `Kora.guard.busy(src, key)` | `release?` | In-flight lock per player and key. Returns `nil` while it is held. Frees itself when the player leaves or after 30 seconds. |
| `Kora.guard.violation(src, code, detail?)` | nothing | Records a rejected request and applies the violation policy. |

## Violation policy

A rejected request is dropped and logged. A player who repeats violations is
kicked, never banned. Configure it in `server/config.lua`:

```lua
Config.guard = {
    kickAfter = 25,    -- violations inside kickWindow before a kick; 0 disables kicking
    kickWindow = 5,    -- minutes
    logFile = 'logs/guard.log', -- relative to kora_lib; false disables the file log
    discordWebhook = '', -- optional; empty keeps violations out of Discord
    rateLimits = true, -- false turns every guard rate limit off (see below)
}
```

Violations are written to the console log and to `logs/guard.log` in kora_lib.
Discord reporting is opt-in through `discordWebhook`.

## Default rate limit

`Kora.events.register` and `Kora.callback.register` limit every registration
that does not pass its own `rateLimit` to 120 requests per 10 seconds per
player. Excess requests are dropped and counted as violations.

```lua
Config.guard.defaultRateLimit = {
    max = 120,
    window = 10000,
    exempt = {},                       -- exact names that stay unlimited
    exemptPrefixes = { 'kora_phone:' }, -- name prefixes that stay unlimited
}
```

Pass `rateLimit = false` when registering to opt a single handler out, or set
`Config.guard.defaultRateLimit = false` to turn the default off server-wide.

`Config.guard.rateLimits = false` is a single switch that turns off every guard
rate limit: the default registration limit and every `Kora.guard.rate` call
(which then always allows). Resources that rate-limit through `Kora.guard.rate`
follow it. `Kora.guard.rate` is a fixed window.
