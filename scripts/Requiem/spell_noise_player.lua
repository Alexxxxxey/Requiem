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
local profiles = require('scripts.Requiem.spell_cast_profiles')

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

local function reveal(id)
    local maintained=I.RequiemMaintainedSelfBuff
    if maintained then maintained.onCast(id) end
end

local function emit(spell, empowered)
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
        empowered = empowered == true,
    }
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:SpellNoise] CAST | id=%s school=%s | silent=%s | pulse=%.2fs x%.2f',
            current.spellId, current.school ~= '' and current.school or '?', tostring(silent), remaining, mult
        )) end
    end
end

local pendingPower, guaranteedRelease

-- Always-success native spells award no school use. For those alone, arm the
-- matching release key with the same pre-payment cost OpenMW checks at start.
local function nativeCost(spell)
    if not spell.isAutocalc then return spell.cost end
    local cost=0
    for _,row in ipairs(spell.effects) do
        local effect=row.effect
        local magnitude=effect.hasMagnitude and (math.max(1,row.magnitudeMin)+math.max(1,row.magnitudeMax))*.5 or 1
        local duration=effect.hasDuration and row.duration or 1
        if not effect.isAppliedOnce then duration=math.max(1,duration) end
        local part=(magnitude*duration*.1+row.area*.05)*effect.baseCost*core.getGMST('fEffectCostMult')
        cost=cost+math.max(0,part)*(row.range==core.magic.RANGE.Target and 1.5 or 1)
    end
    return math.floor(cost+.5)
end

if I.AnimationController and I.AnimationController.addTextKeyHandler then
    I.AnimationController.addTextKeyHandler('spellcast',function(_,key)
        if not guaranteedRelease or type(key)~='string' then return end
        key=key:gsub('^spellcast: ','')
        if key~=guaranteedRelease.key then return end
        local cast=guaranteedRelease
        guaranteedRelease=nil
        if cast.god or not require('scripts.Requiem.casting_status_rules').isSilenced(self) then reveal(cast.id) end
    end)
end
local function onInputAction(action)
    if action ~= input.ACTION.Use then return end
    local spell = selectedSpell()
    if not spell then return end
    -- Requiem ability selector spells are UI/selection records only. Their real
    -- activation is handled by ability_system.lua through the separate Ability
    -- action, with no native cast animation, Magicka cost, or spell-noise pulse.
    if abilityCatalog.getBySpellId(spell.id) then return end
    local profile = profiles.get(spell.id)
    if profiles.releaseExecutor(profile) == 'targeted-direct'
        or profiles.releaseExecutor(profile) == 'ability-direct'
        or (profile and (profile.type == 'channel' or profile.releaseOwnsNoise == true)) then return end
    -- Native InputEvent is queued before the engine's GUI/control checks.
    -- A click in a menu or a blocked Magic control is not an attack attempt.
    -- Accepted direct releases use emitCast and do not pass this input gate.
    if core.isWorldPaused() or Actor.isDead(self)
        or (I.UI and I.UI.getMode and I.UI.getMode()) then return end
    local Player = types.Player
    if Player and Player.getControlSwitch and Player.CONTROL_SWITCH
        and (not Player.getControlSwitch(self, Player.CONTROL_SWITCH.Controls)
            or not Player.getControlSwitch(self, Player.CONTROL_SWITCH.Magic)) then return end
    if not profile and core.magic.SPELL_TYPE then
        if spell.type==core.magic.SPELL_TYPE.Power and Actor.spells(self):canUsePower(spell.id) then
            pendingPower=spell.id
        elseif spell.type==core.magic.SPELL_TYPE.Spell and spell.alwaysSucceedFlag and spell.effects[1] then
            local god=require('openmw.debug').isGodMode()
            if god or Actor.stats.dynamic.magicka(self).current>=nativeCost(spell) then
                local range=spell.effects[1].range
                local prefix=range==core.magic.RANGE.Self and 'self' or range==core.magic.RANGE.Touch and 'touch' or 'target'
                guaranteedRelease={id=spell.id,key=prefix..' release',god=god}
            else
                guaranteedRelease=nil
            end
        end
    end
    emit(spell)
end

-- OpenMW reports ordinary native spell success through the skill-use hook.
-- Restrict this to native casts so synthetic school XP cannot reveal the caster.
local schools={alteration=true,conjuration=true,destruction=true,illusion=true,mysticism=true,restoration=true}
local skill=I.SkillProgression
if skill and skill.addSkillUsedHandler then
    skill.addSkillUsedHandler(function(id,params)
        if not schools[id] or params.useType~=skill.SKILL_USE_TYPES.Spellcast_Success or params.scale==nil then return end
        local spell=selectedSpell()
        if spell and not profiles.get(spell.id) and not abilityCatalog.getBySpellId(spell.id) then reveal(spell.id) end
    end)
end

local function onUpdate(dt)
    if guaranteedRelease then
        local spell=selectedSpell()
        if not spell or spell.id~=guaranteedRelease.id then guaranteedRelease=nil end
    end
    if pendingPower then
        if not Actor.spells(self):canUsePower(pendingPower) then reveal(pendingPower);pendingPower=nil
        else
            local spell=selectedSpell()
            if not spell or spell.id~=pendingPower then pendingPower=nil end
        end
    end
    if remaining <= 0.0 then return end
    remaining = math.max(0.0, remaining - math.max(0.0, number(dt, 0.0)))
    if remaining <= 0.0 then
        current = { multiplier = 0.0, spellId = '', school = '', silent = false }
    end
end

local function reset()
    pendingPower,guaranteedRelease=nil,nil
    remaining = 0.0
    current = { multiplier = 0.0, spellId = '', school = '', silent = false }
end

return {
    interfaceName = 'RequiemSpellNoise',
    interface = {
        version = 2,
        emitCast = function(spellId, empowered)
            reveal(spellId)
            emit(core.magic.spells.records[spellId], empowered)
        end,
        getState = function()
            return {
                multiplier = number(current.multiplier, 0.0),
                spellId = tostring(current.spellId or ''),
                school = tostring(current.school or ''),
                silent = current.silent == true,
                remaining = remaining,
                empowered = current.empowered == true,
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
