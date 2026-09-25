---@omw-context player
-- Morrowind Requiem v0.96z81fi startup fixture for Reflect Channel only.
-- Grants only the two maintained-spell test records; no equipment, gold, perks, or skills.
print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')
local cfg = balance.reflectChannel or {}
local test = cfg.testBootstrap or {}
local Actor = types.Actor

local function setup()
    if cfg.enabled == false or test.enabled ~= true or test.grantAndSelectSpell ~= true then return end
    local mirrorId = tostring(cfg.selectorSpellId or 'requiem_shalidors_mirror')
    local wardCfg = type(cfg.wardSpell) == 'table' and cfg.wardSpell or {}
    local wardId = tostring(wardCfg.selectorSpellId or 'requiem_arcane_ward_1')
    local spells = Actor.spells(self)
    if not spells[mirrorId] then pcall(spells.add, spells, mirrorId) end
    if wardCfg.enabled ~= false and not spells[wardId] then pcall(spells.add, spells, wardId) end

    local selectedId = (test.selectWardForTest == true and wardCfg.enabled ~= false) and wardId or mirrorId
    local spell = core.magic.spells.records[selectedId]
    if spell then pcall(Actor.setSelectedSpell, self, spell) end

    if test.restoreMagickaOnSetup == true then
        local stat = Actor.stats.dynamic.magicka(self)
        if stat then
            local maximum = math.max(0, (tonumber(stat.base) or 0) + (tonumber(stat.modifier) or 0))
            if maximum > 0 then stat.current = maximum end
        end
    end

    if requiemDebugEnabled() then print('[Requiem:ReflectChannelStarter] READY | v0.96z81fi | selected=' .. selectedId .. ' | grantedMirror=' .. mirrorId .. ' | grantedWard=' .. wardId .. ' | autoIncoming=false | hold OSSC Quick Cast') end
end

return { engineHandlers = { onInit=setup, onLoad=setup } }
