---@omw-context load
local content = require('openmw.content')
local L = require('openmw.core').l10n('Requiem')
local materials = require('scripts.Requiem.crafting_records').materials

return {engineHandlers = {onContentFilesLoaded = function()
    local ore = content.ingredients.records
    local ingots = content.miscs.records
    ore[materials.copperOre] = {template = ore[materials.copperOre], name = L('SmithingMaterialCopperOre')}
    ingots[materials.copperIngot] = {template = ingots[materials.copperIngot], name = L('SmithingMaterialCopperIngot')}
end}}
