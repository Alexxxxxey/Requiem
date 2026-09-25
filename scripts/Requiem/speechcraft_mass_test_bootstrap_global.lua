-- Morrowind Requiem v0.91 MASS SPEECHCRAFT
-- Dedicated startup bootstrap for playthrough testing. It deliberately changes
-- no quests, actors, skills, attributes, disposition, inventory, or topics.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local balance = require('scripts.Requiem.balance_config')
local cfg = (balance.speechcraft or {}).mass or {}
local TAG = '[Requiem:SpeechcraftMassTest]'

local function onPlayerAdded(_player)
    if cfg.enabled ~= true or cfg.startupTest ~= true then
        if requiemDebugEnabled() then print(TAG .. ' disabled') end
        return
    end
    local addon = tostring(cfg.languageAddon or 'Requiem_RU.omwaddon')
    if core.contentFiles and type(core.contentFiles.has) == 'function' and not core.contentFiles.has(addon) then
        if requiemDebugEnabled() then print(TAG .. ' INACTIVE | mass dialogue patch is RU-only in v0.91; vanilla persuasion left untouched') end
        return
    end
    if requiemDebugEnabled() then print(string.format(
        '%s READY | v0.91 | generatedBarriers=%d | excludedRelationshipInfos=%d knownOverrides=%d topics=%d | NORMAL PLAYTHROUGH MODE | no NPC/quest/stat setup',
        TAG,
        tonumber(cfg.generatedBarriers) or 0,
        tonumber(cfg.excludedRelationshipTierInfos) or 0,
        tonumber(cfg.disabledByKnownOverrides) or 0,
        tonumber(cfg.excludedRelationshipTopics) or 0
    )) end
end

return { engineHandlers = { onPlayerAdded = onPlayerAdded } }
