---@omw-context player
-- Morrowind Requiem v0.65
-- Legacy RequiemCrafting player-script path retained ONLY so existing saves can
-- migrate the old knownKnowledge table after the standalone package is removed.

print = require('scripts.Requiem.debug_log').print

local self = require('openmw.self')
local common = require('scripts.Requiem.smithing_perk_common')

local knownKnowledge = {}
local migrated = false

local function migrate()
    if migrated then return end
    local any = false
    for knowledgeId, learned in pairs(knownKnowledge or {}) do
        if learned == true and common.byKey[knowledgeId] then
            self:sendEvent('RequiemSmithingBookRead', {
                knowledge = knowledgeId,
                recordId = '<legacy RequiemCrafting save>',
                source = 'v0.65-consolidation-migration',
            })
            any = true
        end
    end
    migrated = true
    if any then
        print('[Requiem:CraftingMigration] standalone RequiemCrafting knowledge migrated into Requiem core')
    end
end

return {
    engineHandlers = {
        onInit = function()
            knownKnowledge = {}
            migrated = true
        end,
        onLoad = function(data)
            data = data or {}
            knownKnowledge = data.knownKnowledge or {}
            migrated = data.migratedToCore == true
        end,
        onSave = function()
            return {
                knownKnowledge = knownKnowledge,
                migratedToCore = migrated,
            }
        end,
        onFrame = function()
            migrate()
        end,
    },
}
