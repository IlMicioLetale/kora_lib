-- The single `provideExport` implementation. Loaded as a shared script in kora_lib and, through init.lua,
-- into each consumer so the alias handler belongs to (and stops with) the resource that registers it.
-- `provide` in a manifest only satisfies dependency resolution; this handler makes
-- `exports[providedResource]:name()` resolve to `func`. The environment supplies `Kora.compat.isCallable`.
local compat = Kora.compat

---@param providedResource string
---@param exportName string
---@param func function|table Callable function or FiveM funcref.
function compat.provideExport(providedResource, exportName, func)
    assert(
        type(providedResource) == 'string' and providedResource ~= '',
        'Kora.compat.provideExport requires a resource name.'
    )
    assert(type(exportName) == 'string' and exportName ~= '', 'Kora.compat.provideExport requires an export name.')
    assert(compat.isCallable(func), 'Kora.compat.provideExport requires a callable value.')

    AddEventHandler(('__cfx_export_%s_%s'):format(providedResource, exportName), function(setCallback)
        setCallback(func)
    end)
end
