---@omw-context player
-- Morrowind Requiem v0.96z80zy SPELL PRONUNCIATION NOISE
-- A spell-cast attempt emits a short hearing pulse independent of footsteps.
-- Movement Muffle never suppresses this channel. A future Illusion perk may
-- silence Illusion spells through the already-reserved perk id in balance_config.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local input = require('openmw.input')
local self = require('openmw.self')
local types = require('openmw.types')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')
local abilityCatalog = require('scripts.Requiem.ability_catalog')

local Actor = types.Actor
local cfg = (((balance.stealthPrototype or {}).spellCastingNoise) or {})
local DEBUG = ((balance.stealthPrototype or {}).debugLogging == true)

local remaining = 0.0
local current = { multiplier = 0.0, spellId = '', school = '', silent = false }

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0.0 end
    return v
end

local function selectedSpell()
    if Actor.getStance(self) ~= Actor.STANCE.Spell then return nil end
    local ok, spell = pcall(Actor.getSelectedSpell, self)
    if ok then return spell end
    return nil
end

local function spellSchool(spell)
    if not spell or not spell.effects then return '' end
    for _, entry in ipairs(spell.effects) do
        local effectId = entry and (entry.id or entry.effectId)
        local effect = effectId and core.magic.effects.records[effectId] or nil
        if effect and effect.school then
            local school = effect.school
            if type(school) == 'table' and school.id then school = school.id end
            return string.lower(tostring(school))
        end
    end
    return ''
end

local function perkActive(id)
    if not id or id == '' then return false end
    local perks = I.RequiemPerks
    if not perks or type(perks.isActive) ~= 'function' then return false end
    local ok, value = pcall(perks.isActive, id)
    return ok and value == true
end

local function castIsSilent(spell, school)
    local perkId = tostring(cfg.quietIllusionPerkId or '')
    if not perkActive(perkId) then return false end
    if cfg.quietIllusionOnly == false then return true end
    return school == 'illusion'
end

local function emit(spell)
    if cfg.enabled == false or not spell then return end
    local school = spellSchool(spell)
    local silent = castIsSilent(spell, school)
    local mult = silent and 0.0 or math.max(0.0, number(cfg.loudnessMultiplier, 1.50))
    remaining = math.max(0.05, number(cfg.pulseSeconds, 0.80))
    current = {
        multiplier = mult,
        spellId = tostring(spell.id or ''),
        school = school,
        silent = silent,
    }
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:SpellNoise] CAST | id=%s school=%s | silent=%s | pulse=%.2fs x%.2f',
            current.spellId, current.school ~= '' and current.school or '?', tostring(silent), remaining, mult
        )) end
    end
end

local function onInputAction(action)
    if action ~= input.ACTION.Use then return end
    local spell = selectedSpell()
    if not spell then return end
    -- Requiem ability selector spells are UI/selection records only. Their real
    -- activation is handled by ability_system.lua through the separate Ability
    -- action, with no native cast animation, Magicka cost, or spell-noise pulse.
    if abilityCatalog.getBySpellId(spell.id) then return end
    emit(spell)
end

local function onUpdate(dt)
    if remaining <= 0.0 then return end
    remaining = math.max(0.0, remaining - math.max(0.0, number(dt, 0.0)))
    if remaining <= 0.0 then
        current = { multiplier = 0.0, spellId = '', school = '', silent = false }
    end
end

local function reset()
    remaining = 0.0
    current = { multiplier = 0.0, spellId = '', school = '', silent = false }
end

return {
    interfaceName = 'RequiemSpellNoise',
    interface = {
        version = 1,
        getState = function()
            return {
                multiplier = number(current.multiplier, 0.0),
                spellId = tostring(current.spellId or ''),
                school = tostring(current.school or ''),
                silent = current.silent == true,
                remaining = remaining,
            }
        end,
    },
    engineHandlers = {
        onInit = reset,
        onLoad = reset,
        onInputAction = onInputAction,
        onUpdate = onUpdate,
    },
}
