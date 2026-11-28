-- Morrowind Requiem v0.96z75b
-- Requiem-like Magicka regeneration for Player/NPC/biped actors.
--
-- External regeneration bonuses are represented by a real custom OpenMW 0.51
-- magic effect. The effect magnitude is interpreted directly as an additive
-- percentage bonus to the base regeneration rate.
-- v0.96z75b: the out-of-combat multiplier is applied only to this percentage-
-- based regeneration pipeline. Flat Restore Magicka effects (points/second or
-- one-shot restores) are owned by their own mechanics and are never doubled.
-- Natural percentage regeneration pauses during accepted preparation/READY/
-- release and active channels. Flat restoration remains with its source owner.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')
local derived = require('scripts.Requiem.derived_attributes')
local restorationPerks=require('scripts.Requiem.restoration_perks')
local actorRules = require('scripts.Requiem.ward_actor_rules')
if not actorRules.isEligible(self) then return {} end

local Actor = types.Actor
local cfg = balance.magickaRegen

local UPDATE_INTERVAL = cfg.updateIntervalSeconds
local BASE_REGEN_PERCENT = cfg.basePercentMaxMagickaPerSecond
local EXTERNAL_EFFECT_ID = cfg.externalEffectId
local DEBUG_SPELL = cfg.debugSpell
local GRANT_DEBUG_SPELL = balance.debug and balance.debug.grantArcaneFlow == true

local accumulatedDt = 0.0
local debugSpellGranted = false
local lastDebugExternalBonus = nil
local DEBUG_BONUS_EPSILON = 0.001

local function willpowerDerivedBonusPercent(willpower)
    return derived.willpowerMagickaRegenBonusPercent(willpower)
end

local function externalRegenBonusPercent()
    local activeEffects = Actor.activeEffects(self)
    if not activeEffects then
        return 0.0
    end

    local effect = activeEffects:getEffect(EXTERNAL_EFFECT_ID)
    if not effect then
        return 0.0
    end

    return math.max(0.0, tonumber(effect.magnitude) or 0.0)
end

local function resourceRegenMultiplier()
    if self.type ~= types.Player then return 1.0 end
    local resourceRegen = I.RequiemResourceRegen
    if resourceRegen and type(resourceRegen.getMultiplier) == 'function' then
        local ok, value = pcall(resourceRegen.getMultiplier)
        if ok then return math.max(1.0, tonumber(value) or 1.0) end
    end
    return 1.0
end

local function castingSuppressed()
    local owner,key
    if self.type==types.Player then owner,key=I.RequiemCastingController,'blocksMagickaRegeneration'
    else owner,key=I.RequiemNpcCasting,'isCasting' end
    local query=owner and owner[key]
    if type(query)~='function' then return false end
    local ok,blocked=pcall(query)
    return ok and blocked==true
end

local function getBreakdown(expired, modeMultiplier, context)
    local effects = Actor.activeEffects(self)
    local stuntedEffect = effects and effects:getEffect('stuntedmagicka')
    local stuntedMagnitude = stuntedEffect and tonumber(stuntedEffect.magnitude) or 0
    local stunted = stuntedMagnitude > (expired and expired.stuntedmagicka or 0)
    local willpower = tonumber(
        Actor.stats.attributes.willpower(self).modified
    ) or 0.0

    local externalBonus = externalRegenBonusPercent()
    if expired then
        willpower = math.max(0, willpower - (expired.willpower or 0))
        externalBonus = math.max(0, externalBonus - (expired.magickaRegeneration or 0))
    end
    local willpowerBonus = willpowerDerivedBonusPercent(willpower)
    local totalBonus = willpowerBonus + externalBonus
    local combatRate = BASE_REGEN_PERCENT * (1.0 + totalBonus / 100.0)
    local resourceMultiplier = modeMultiplier or resourceRegenMultiplier()
    local perkApi=I.RequiemActorPerks or I.RequiemPerks
    local focusedMultiplier=restorationPerks.focusedMindMultiplier(function(id)
        return perkApi and perkApi.isActive and perkApi.isActive(id)==true
    end)
    -- Order is deliberate: first resolve every percentage bonus, then apply
    -- the out-of-combat multiplier to that final percentage rate. Flat-point
    -- restoration is not part of this pipeline and therefore stays separate.
    local finalRate = combatRate * resourceMultiplier * focusedMultiplier
    local drugPenalty=types.Player and self.type==types.Player
        and require('scripts.Requiem.skooma_rules').resourcePenalty(I.RequiemPotionPriority,context) or 0
    finalRate=finalRate*math.max(0,1-drugPenalty/100)
    -- Rest snapshots can precede the PLAYER frame that cancels the cast.
    -- Skipped rest time has no active preparation/channel, even in that order.
    local casting=not(context and context.resting) and castingSuppressed()
    if stunted or casting then finalRate = 0 end

    return {
        basePercentPerSecond = BASE_REGEN_PERCENT,
        combatPercentPerSecond = combatRate,
        resourceMultiplier = resourceMultiplier,
        focusedMindMultiplier = focusedMultiplier,
        willpower = willpower,
        willpowerBonusPercent = willpowerBonus,
        externalBonusPercent = externalBonus,
        totalBonusPercent = totalBonus,
        skoomaPenaltyPercent=drugPenalty,
        finalPercentPerSecond = finalRate,
        stuntedMagicka = stunted,
        castingSuppressed = casting,
        externalEffectId = EXTERNAL_EFFECT_ID,
    }
end

local function debugExternalBonusChange()
    if self.type ~= types.Player then
        return
    end

    local breakdown = getBreakdown()
    local externalBonus = breakdown.externalBonusPercent

    -- Establish the baseline silently. We only want a log when something
    -- actually changes (for example 0 -> 100 when Arcane Flow starts).
    if lastDebugExternalBonus == nil then
        lastDebugExternalBonus = externalBonus
        return
    end

    if math.abs(externalBonus - lastDebugExternalBonus) < DEBUG_BONUS_EPSILON then
        return
    end

    if requiemDebugEnabled() then print(string.format(
        '[Requiem:MagickaRegen] External bonus changed: %.1f%% -> %.1f%% | Willpower %.1f | Willpower bonus +%.1f%% | Total bonus +%.1f%% | Regen %.3f%% Max Magicka/s | mode x%.2f',
        lastDebugExternalBonus,
        externalBonus,
        breakdown.willpower,
        breakdown.willpowerBonusPercent,
        breakdown.totalBonusPercent,
        breakdown.finalPercentPerSecond,
        breakdown.resourceMultiplier
    )) end

    lastDebugExternalBonus = externalBonus
end

local function ensureDebugSpell()
    if debugSpellGranted
        or self.type ~= types.Player
        or not DEBUG_SPELL
        or not GRANT_DEBUG_SPELL
    then
        return
    end

    local spells = Actor.spells(self)
    if spells and not spells[DEBUG_SPELL.id] then
        spells:add(DEBUG_SPELL.id)
        if requiemDebugEnabled() then print('[Requiem:MagickaRegen] DEBUG spell granted: ' .. DEBUG_SPELL.id) end
    end
    debugSpellGranted = true
end

local function regenerate(dt)
    if dt <= 0.0 then
        return
    end

    -- NPC local scripts may remain loaded while the actor itself is outside
    -- normal actor processing. There is no reason to spend time regenerating
    -- such an NPC; when it becomes relevant again, normal regeneration resumes.
    if self.type ~= types.Player
        and not Actor.isInActorsProcessingRange(self)
    then
        return
    end

    local health = Actor.stats.dynamic.health(self)
    if (tonumber(health.current) or 0.0) <= 0.0 then
        return
    end

    local magicka = Actor.stats.dynamic.magicka(self)
    local maxMagicka = math.max(
        0.0,
        (tonumber(magicka.base) or 0.0)
            + (tonumber(magicka.modifier) or 0.0)
    )
    if maxMagicka <= 0.0 then
        return
    end

    local current = tonumber(magicka.current) or 0.0
    if current >= maxMagicka then
        return
    end

    local breakdown = getBreakdown()
    local restored = maxMagicka
        * (breakdown.finalPercentPerSecond / 100.0)
        * dt

    if restored > 0.0 then
        magicka.current = math.min(maxMagicka, current + restored)
    end
end

local function onUpdate(dt)
    ensureDebugSpell()

    -- Sample every simulation update, before batching the ordinary regen tick.
    -- Cast time must never be accumulated and paid back after release/cancel.
    if castingSuppressed() then accumulatedDt=0;return end
    accumulatedDt = accumulatedDt + math.max(0.0, tonumber(dt) or 0.0)
    if accumulatedDt < UPDATE_INTERVAL then
        return
    end

    local elapsed = accumulatedDt
    accumulatedDt = 0.0
    debugExternalBonusChange()
    regenerate(elapsed)
end

return {
    interfaceName = 'RequiemMagickaRegen',
    interface = {
        getBreakdown = getBreakdown,
        getExternalBonusPercent = externalRegenBonusPercent,
        getWillpowerDerivedBonusPercent = willpowerDerivedBonusPercent,
        externalEffectId = EXTERNAL_EFFECT_ID,
        debugSpellId = DEBUG_SPELL and DEBUG_SPELL.id or nil,
    },
    engineHandlers = {
        onUpdate = onUpdate,
    },
}
