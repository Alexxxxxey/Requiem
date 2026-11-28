---@omw-context global
local types = require('openmw.types')
local sheets = require('scripts.Requiem.npcs')
local scriptPath = 'scripts/Requiem/npc_stats.lua'

local function onObjectActive(actor)
    if actor.type ~= types.NPC or actor:hasScript(scriptPath) then return end
    local bases = sheets.getStatBases(actor.recordId:lower())
    if bases then actor:addScript(scriptPath, bases) end
end

return {engineHandlers = {onObjectActive = onObjectActive}}
