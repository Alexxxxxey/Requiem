---@omw-context player
-- Morrowind Requiem v0.96z81cb
-- Permanent Alchemy mutation runtime.
--
-- Passive body alterations are read from the Requiem perk interface rather
-- than represented as long-lived ActiveSpells. This keeps mutation perks out of
-- the ordinary temporary-magic list and avoids save/load double application.
-- Night Vision is the one active mutation: its zero-cost selector is granted
-- only while the perk is owned. Fortified Muscles and Alchemical Intellect now
-- alter the actual Strength and Intelligence characteristics through the shared
-- derived-attribute runtime.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')

local Actor = types.Actor
local cfg = ((((balance.perks or {}).alchemy or {}).mutations) or {})
local TAG = '[Requiem:AlchemyMutations]'
local UPDATE_INTERVAL = math.max(0.05, tonumber(cfg.updateIntervalSeconds) or 0.25)
local NIGHT_VISION_PERK = 'requiem.alchemy.night_vision'
local NIGHT_VISION_ABILITY = 'alchemy_night_vision'
local NIGHT_VISION_SELECTOR = 'requiem_alchemy_night_vision'
local DEBUG = cfg.debugLogging == true

local elapsed = 999.0
local lastSignature = nil

local function bonuses()
    local perks = I.RequiemPerks
    if not perks or type(perks.getAlchemyMutationBonuses) ~= 'function' then return nil end
    local ok, result = pcall(perks.getAlchemyMutationBonuses)
    if not ok or type(result) ~= 'table' then return nil end
    return result
end

local function perkOwned(id)
    local perks = I.RequiemPerks
    if not perks or type(perks.isActive) ~= 'function' then return false end
    local ok, result = pcall(perks.isActive, id)
    return ok and result == true
end

local function addSpell(spellbook, id)
    if not spellbook or spellbook[id] ~= nil then return false end
    local record = core.magic.spells.records[id]
    if not record then return false end
    return pcall(function() spellbook:add(record) end)
end

local function removeSpell(spellbook, id)
    if not spellbook or spellbook[id] == nil then return false end
    return pcall(function() spellbook:remove(id) end)
end

local function reconcileNightVision()
    local spellbook = Actor.spells(self)
    if not spellbook then return end
    local owned = cfg.enabled ~= false and perkOwned(NIGHT_VISION_PERK)
    if owned then
        addSpell(spellbook, NIGHT_VISION_SELECTOR)
    else
        if I.RequiemAbilities and type(I.RequiemAbilities.deactivateById) == 'function' then
            pcall(I.RequiemAbilities.deactivateById, NIGHT_VISION_ABILITY, true)
        end
        removeSpell(spellbook, NIGHT_VISION_SELECTOR)
    end
end

local function debugState(state)
    if not DEBUG or not state then return end
    local signature = string.format('%s/%s/%s/%s/%s',
        tostring(state.nightVision == true), tostring(state.regeneration == true),
        tostring(state.immunization == true), tostring(state.fortifiedMuscles == true),
        tostring(state.alchemicalIntellect == true))
    if signature == lastSignature then return end
    lastSignature = signature
    if requiemDebugEnabled() then print(string.format(
        '%s STATE | nightVision=%s | regeneration=%s (Health +%.3f%% Max/s, Fatigue regen +%.1f%%) | immunization=%s (Disease +%.1f%%, Blight +%.1f%%, Poison +%.1f%%) | muscles=%s (STR +%.1f) | intellect=%s (INT +%.1f)',
        TAG,
        tostring(state.nightVision == true),
        tostring(state.regeneration == true), tonumber(state.healthPercentMaxPerSecond) or 0.0, tonumber(state.fatigueRegenerationPercent) or 0.0,
        tostring(state.immunization == true), tonumber(state.commonDiseaseResistancePercent) or 0.0, tonumber(state.blightDiseaseResistancePercent) or 0.0, tonumber(state.poisonResistancePercent) or 0.0,
        tostring(state.fortifiedMuscles == true), tonumber(state.strength) or 0.0,
        tostring(state.alchemicalIntellect == true), tonumber(state.intelligence) or 0.0
    )) end
end

local function onUpdate(dt)
    if cfg.enabled == false or core.isWorldPaused() then return end
    elapsed = elapsed + math.max(0.0, tonumber(dt) or 0.0)
    if elapsed < UPDATE_INTERVAL then return end
    elapsed = 0.0

    reconcileNightVision()
    local state = bonuses()
    debugState(state)
end

local function onInit()
    elapsed = 999.0
    lastSignature = nil
    if DEBUG then
        if requiemDebugEnabled() then print(string.format('%s v0.96z81cb PLAYER armed | hidden passive mutations=true | nightVision selector=%s | update=%.2fs',
            TAG, NIGHT_VISION_SELECTOR, UPDATE_INTERVAL)) end
    end
end

local function onLoad()
    elapsed = 999.0
    lastSignature = nil
end

return {
    interfaceName = 'RequiemAlchemyMutations',
    interface = {
        version = 1,
        getBonuses = bonuses,
        hasNightVision = function() return perkOwned(NIGHT_VISION_PERK) end,
    },
    engineHandlers = {
        onInit = onInit,
        onLoad = onLoad,
        onUpdate = onUpdate,
    },
}
