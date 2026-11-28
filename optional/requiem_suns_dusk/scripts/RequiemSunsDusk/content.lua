---@omw-context load
-- User-authorized record overrides belong to this optional data root only.
local core = require('openmw.core')
local content = require('openmw.content')
local cfg = require('scripts.RequiemSunsDusk.balance_config')
local records = require('scripts.RequiemSunsDusk.records')

local function onContentFilesLoaded()
    if not cfg.enabled or not cfg.suppressPlayerEffects then return end
    assert(core.contentFiles.has('Requiem.omwscripts'), 'RequiemSunsDusk requires Requiem.omwscripts')
    assert(core.contentFiles.has("Sun's Dusk.omwscripts"), "RequiemSunsDusk requires Sun's Dusk.omwscripts")
    -- indexOf reads the current order; list is an early LOAD-context snapshot.
    local own = assert(core.contentFiles.indexOf('RequiemSunsDusk.omwscripts'), 'RequiemSunsDusk registration unavailable')
    assert(own > core.contentFiles.indexOf('Requiem.omwscripts')
        and own > core.contentFiles.indexOf("Sun's Dusk.omwscripts"),
        'Load RequiemSunsDusk.omwscripts after Requiem and Sun\'s Dusk')
    -- Explicit catalogue, never a prefix sweep over other mods' records.
    -- Empty payloads also prevent native potion instant/cure effects, including
    -- generated water/tea/stew records that copy these templates later.
    local changes = {}
    for _, kind in ipairs({'spells', 'potions'}) do
        for _, id in ipairs(records[kind]) do
            local original = content[kind].records[id]
            assert(original, 'RequiemSunsDusk: missing reviewed record ' .. id .. '; check version/load order')
            changes[#changes + 1] = {kind = kind, id = id, original = original}
        end
    end
    for _, row in ipairs(changes) do
        content[row.kind].records[row.id] = {template = row.original, effects = {}}
    end
end

return {engineHandlers = {onContentFilesLoaded = onContentFilesLoaded}}
