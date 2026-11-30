local scriptDir = debug.getinfo(1, 'S').source:match('@?(.*/)') or './'
local testDir = scriptDir .. '../'
local repoRoot = testDir .. '../../'
package.path = testDir .. '?.lua;' .. package.path

local harness = require('harness')

_G.KORA_OX_PATCHER_EMBEDDED = true
local patcher = dofile(repoRoot .. 'server/ox_patcher.lua')

local function existsAlways()
    return true
end

local function memoryFs(seed)
    local files = {}
    for key, value in pairs(seed or {}) do
        files[key] = value
    end
    return {
        files = files,
        read = function(path)
            if files.corrupt == path then
                files.corrupt = nil
                return 'CORRUPT'
            end
            return files[path]
        end,
        write = function(path, data)
            if files.failWrite == path then
                return nil, 'disk full'
            end
            files[path] = data
            return true
        end,
        exists = function(path)
            return files[path] ~= nil
        end,
        remove = function(path)
            files[path] = nil
            return true
        end,
        rename = function(from, to)
            if files.blockRename then
                return nil, 'Permission denied'
            end
            if not files[from] then
                return nil, 'missing source'
            end
            files[to] = files[from]
            files[from] = nil
            if files.corruptOnRename == to then
                files.corrupt = to
                files.corruptOnRename = nil
            end
            return true
        end,
    }
end

harness.test('rewrites single quotes, double quotes and the table form', function()
    local text = [[
shared_script '@ox_lib/init.lua'
shared_script "@ox_lib/init.lua"
shared_scripts {
    '@ox_lib/init.lua',
    "@ox_lib/imports/locale/shared.lua",
}
]]
    local out, changed = patcher.rewriteManifest(text, existsAlways)
    harness.assertTrue(changed, 'changed')
    harness.assertTrue(out:find("'@kora_lib/init.lua'") ~= nil, 'single')
    harness.assertTrue(out:find('"@kora_lib/init.lua"') ~= nil, 'double')
    harness.assertTrue(out:find('"@kora_lib/compat/ox_lib/imports/locale/shared.lua"') ~= nil, 'other path')
    harness.assertTrue(out:find('@ox_lib/') == nil, 'no ox import left')
    harness.assertTrue(out:find("kora_ox_compat 'yes'") ~= nil, 'marker')
end)

harness.test('keeps CRLF and does not rewrite comments', function()
    local text =
        "shared_script '@ox_lib/init.lua'\r\n-- shared_script '@ox_lib/init.lua'\r\n--[[\r\nshared_script '@ox_lib/init.lua'\r\n]]\r\n"
    local out = patcher.rewriteManifest(text, existsAlways)
    harness.assertTrue(out:find('\r\n') ~= nil, 'crlf kept')
    harness.assertEqual(select(2, out:gsub('@ox_lib/init.lua', '')), 2, 'comment copies stay')
    harness.assertTrue(out:find("'@kora_lib/init.lua'") ~= nil, 'code copy rewritten')
end)

harness.test('rewrites every ox_lib resource reference and is idempotent', function()
    local text = [[
dependency 'ox_lib'
dependency "ox_lib"
dependency('ox_lib')
dependencies { 'ox_lib', 'oxmysql' }
provide 'ox_lib'
provides { 'ox_lib', 'qb-menu' }
ox_lib 'locale'
ox_libs { 'table', 'math' }
shared_script '@ox_lib/init.lua'
shared_script '@kora_lib/init.lua'
-- dependency 'ox_lib'
]]
    local once, _, warnings = patcher.rewriteManifest(text, existsAlways)
    local twice, changed = patcher.rewriteManifest(once, existsAlways)
    harness.assertTrue(once:find("dependency 'kora_lib'") ~= nil, 'single dependency')
    harness.assertTrue(once:find('dependency "kora_lib"') ~= nil, 'double dependency')
    harness.assertTrue(once:find("dependency%('kora_lib'") ~= nil, 'call dependency')
    harness.assertTrue(once:find("'kora_lib', 'oxmysql'") ~= nil, 'dependency table')
    harness.assertTrue(once:find('qb%-menu') ~= nil, 'other provide stays')
    harness.assertTrue(once:find("kora_ox_lib 'locale'") ~= nil, 'preload directive')
    harness.assertTrue(once:find("kora_ox_libs { 'table', 'math' }") ~= nil, 'preload list')
    harness.assertTrue(once:find("\ndependency 'ox_lib'") == nil, 'no dependency ox_lib')
    harness.assertTrue(once:find("\nprovide 'ox_lib'") == nil, 'no provide ox_lib')
    harness.assertTrue(once:find('}}') == nil, 'tables are not doubled')
    harness.assertTrue(once:find("%-%- dependency 'ox_lib'") ~= nil, 'comment stays')
    harness.assertTrue(#warnings >= 1, 'provide removal is warned')
    harness.assertEqual(once, twice, 'second pass')
    harness.assertFalse(changed, 'second pass reports no change')
end)

harness.test('warns when the mapped file is missing', function()
    local text = "files { '@ox_lib/does-not-exist.lua' }\n"
    local _, _, warnings = patcher.rewriteManifest(text, function()
        return false
    end)
    harness.assertEqual(#warnings, 1, 'one warning')
    harness.assertTrue(warnings[1]:find('does%-not%-exist%.lua') ~= nil, warnings[1])
end)

harness.test('patches __resource.lua once and never overwrites the backup', function()
    local path = '/res/__resource.lua'
    local fs = memoryFs({ [path] = "shared_script '@ox_lib/init.lua'\n" })
    local status = patcher.applyFile(path, fs, existsAlways)
    harness.assertEqual(status, 'patched', 'first')
    local backup = fs.files[path .. '.kora-orig']
    harness.assertEqual(backup, "shared_script '@ox_lib/init.lua'\n", 'backup')
    fs.files[path] = "shared_script '@ox_lib/init.lua'\n-- edited after backup\n"
    patcher.applyFile(path, fs, existsAlways)
    harness.assertEqual(fs.files[path .. '.kora-orig'], backup, 'backup not overwritten')
end)

harness.test('a write failure restores the backup', function()
    local path = '/res/fxmanifest.lua'
    local original = "shared_script '@ox_lib/init.lua'\n"
    local fs = memoryFs({
        [path] = original,
        corruptOnRename = path,
    })
    local status, detail = patcher.applyFile(path, fs, existsAlways)
    harness.assertEqual(status, 'restored', detail or status)
    harness.assertEqual(fs.files[path], original, 'original restored')
    harness.assertEqual(fs.files[path .. '.kora-orig'], original, 'backup kept')
end)

harness.test('a blocked rename never deletes the manifest', function()
    local path = '/res/fxmanifest.lua'
    local fs = memoryFs({ [path] = "shared_script '@ox_lib/init.lua'\n", blockRename = true })
    local status = patcher.applyFile(path, fs, existsAlways)
    harness.assertEqual(status, 'patched', 'patched in place')
    harness.assertTrue(fs.files[path] ~= nil and fs.files[path]:find('@kora_lib/init.lua') ~= nil, 'manifest present')
    harness.assertTrue(fs.files[path .. '.kora-tmp'] == nil, 'temp removed')
end)

harness.test('a failed temporary write leaves the manifest untouched', function()
    local path = '/res/fxmanifest.lua'
    local original = "shared_script '@ox_lib/init.lua'\n"
    local fs = memoryFs({
        [path] = original,
        failWrite = path .. '.kora-tmp',
    })
    local status = patcher.applyFile(path, fs, existsAlways)
    harness.assertEqual(status, 'error', 'status')
    harness.assertEqual(fs.files[path], original, 'untouched')
end)

harness.test('always skips kora_lib and honours the ignore list', function()
    harness.assertTrue(patcher.shouldSkip('kora_lib', ''), 'self')
    harness.assertTrue(patcher.shouldSkip('ox_inventory', ' ox_inventory , other '), 'ignore')
    harness.assertFalse(patcher.shouldSkip('ox_inventory', 'other'), 'not ignored')
end)

harness.report('ox patcher')
