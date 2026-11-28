-- Morrowind Requiem v0.96z75b
-- Runtime application of non-damage derived attribute effects.
-- PLAYER + NPC derived effects; CREATURE shares independent Magic/Element layers,
-- defense caps and pooled Spell Absorption. Bipeds also consume explicit pure
-- bonuses while retaining their native base stats and regeneration.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')
local derived = require('scripts.Requiem.derived_attributes')
local pure = require('scripts.Requiem.pure_bonuses')
local nativeKnockout = require('scripts.Requiem.native_knockout')
local actorRules = require('scripts.Requiem.ward_actor_rules')

local Actor = types.Actor
local Player = types.Player
local cfg = balance.derivedAttributes
local capCfg = (balance.characterSheet and balance.characterSheet.caps) or {}
local EFFECT = core.magic.EFFECT_TYPE

local UPDATE_INTERVAL = cfg.updateIntervalSeconds or 0.10
local EPSILON = 0.0001

local accumulatedDt = 0.0
local applied = {
    mysticismMR=0,mysticismCost=0,mysticismAbsorption=0,
    destructionFireResistance=0,destructionFrostResistance=0,destructionShockResistance=0,
    chrysamereFireResistance=0,
    equippedWeaponMagicResistance=0,
    equippedWeaponSilence=0,
    equippedArmorSilence=0,
    feather = 0.0,
    burden = 0.0,
    diseaseCommon = 0.0,
    diseaseBlight = 0.0,
    poison = 0.0,
    magic = 0.0,
    magicFire = 0.0,
    magicFrost = 0.0,
    magicShock = 0.0,
    capDiseaseCommon = 0.0,
    capDiseaseBlight = 0.0,
    capPoison = 0.0,
    capMagic = 0.0,
    capFire = 0.0,
    capFrost = 0.0,
    capShock = 0.0,
    postMagic = 0.0,
    postFire = 0.0,
    postFrost = 0.0,
    postShock = 0.0,
    postPoison = 0.0,
    spellAbsorptionOwned = 0.0,
    nativeReflectSuppression = 0.0,
    nativeNormalWeaponSuppression = 0.0,
    personalityDisposition = 0.0,
    bugMuskDisposition = 0.0,
}

local ownedResourceModifier = {
    health = 0.0,
    magicka = 0.0,
    fatigue = 0.0,
}

-- A maximum-Magicka drawback changes capacity only. Keep the positive Fortify
-- contribution separate from its signed net modifier so removing a penalty
-- cannot refill Magicka or grant an already-worn Fortify bonus a second time.
local ownedMagickaFortifyBonus = 0.0

-- Permanent Alchemy mutation perks alter the real character attributes rather
-- than emulating their downstream effects. Track only the modifier portion
-- owned by Requiem so external Fortify/Damage Attribute sources remain intact.
local ownedAttributeModifier = {
    strength = 0.0,
    intelligence = 0.0,
}

local lastAttributeSignature = nil
local spellCostWarningPrinted = false
local artifactRecordId,artifactEnchantment,artifactResistance=nil,nil,nil
local equippedResistances={}
local chrysamere=balance.staffTest and balance.staffTest.chrysamere
if chrysamere then
    equippedResistances[chrysamere.enchantmentId]={recordId=chrysamere.recordId,
        fire=chrysamere.passiveFireResistance}
end
for _,profile in ipairs((((balance.enchantingMvp or {}).reviewedUniqueMelee or {}).profiles) or {})do
    if profile.passive and profile.passive.effectId=='resistmagicka' then
        equippedResistances[profile.enchantmentId]={recordId=profile.recordId,
            magic=profile.passive.magnitude}
    elseif profile.passive and profile.passive.effectId=='silence' then
        equippedResistances[profile.enchantmentId]={recordId=profile.recordId,
            silence=profile.passive.magnitude}
    end
end

local equippedBracerSilence={}
local armorTypes=types.Armor and types.Armor.TYPE
local armorSlots=Actor.EQUIPMENT_SLOT or {}
if armorTypes then
    local expected={
        slave_bracer_left={armorType=armorTypes.LBracer,slot=armorSlots.LeftGauntlet},
        slave_bracer_right={armorType=armorTypes.RBracer,slot=armorSlots.RightGauntlet},
    }
    for _,profile in ipairs((((balance.enchantingMvp or {}).gauntletPassives or {}).profiles) or {})do
        local source=expected[profile.recordId]
        local effect=profile.effects and profile.effects[1]
        local magnitude=effect and tonumber(effect.magnitude)
        if source and source.armorType~=nil and source.slot~=nil
            and profile.sourceArmorType==source.armorType and profile.trigger=='constant'
            and type(profile.enchantmentId)=='string' and profile.enchantmentId~=''
            and type(profile.effects)=='table' and #profile.effects==1 and effect.id=='silence'
            and magnitude and magnitude>0 and magnitude<math.huge then
            equippedBracerSilence[#equippedBracerSilence+1]={recordId=profile.recordId,
                enchantmentId=profile.enchantmentId,armorType=source.armorType,
                slot=source.slot,magnitude=magnitude}
        end
    end
end

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then
        return fallback or 0.0
    end
    return value
end

local function clamp(value, minValue, maxValue)
    return math.max(minValue, math.min(maxValue, value))
end

local function getAttribute(id)
    -- v0.39 movement temporarily uses its own Speed.modifier to replace the
    -- engine's native linear Speed scaling. Ask that layer for the true source
    -- Speed so derived UI/logging never reads Requiem's hidden engine adapter.
    if id == 'speed' then
        local movement = I.RequiemMovement
        if movement and movement.getSourceSpeed then
            local ok, value = pcall(movement.getSourceSpeed)
            if ok then
                return number(value, 0.0)
            end
        end
    end

    local getter = Actor.stats.attributes[id]
    if not getter then
        return 0.0
    end
    local stat = getter(self)
    return number(stat and stat.modified, 0.0)
end

local function getAttributes()
    return {
        strength = getAttribute('strength'),
        endurance = getAttribute('endurance'),
        agility = getAttribute('agility'),
        speed = getAttribute('speed'),
        intelligence = getAttribute('intelligence'),
        willpower = getAttribute('willpower'),
        personality = getAttribute('personality'),
    }
end

local function mutationAttributeBonuses()
    if self.type ~= Player then
        return { strength=0.0, intelligence=0.0 }
    end
    local perks = I.RequiemPerks
    if not perks or type(perks.getAlchemyMutationBonuses) ~= 'function' then
        return { strength=0.0, intelligence=0.0 }
    end
    local ok, mutation = pcall(perks.getAlchemyMutationBonuses)
    if not ok or type(mutation) ~= 'table' then
        return { strength=0.0, intelligence=0.0 }
    end
    return {
        strength = math.max(0.0, number(mutation.strength, 0.0)),
        intelligence = math.max(0.0, number(mutation.intelligence, 0.0)),
    }
end

local function applyOwnedAttributeBonus(attributeId, desiredBonus)
    desiredBonus = math.max(0.0, number(desiredBonus, 0.0))
    local getter = Actor.stats.attributes[attributeId]
    if not getter then return end
    local stat = getter(self)
    if not stat then return end

    local oldOwned = number(ownedAttributeModifier[attributeId], 0.0)
    local externalModifier = number(stat.modifier, 0.0) - oldOwned
    local desiredModifier = externalModifier + desiredBonus
    if math.abs(number(stat.modifier, 0.0) - desiredModifier) > EPSILON then
        stat.modifier = desiredModifier
    end
    ownedAttributeModifier[attributeId] = desiredBonus
end

local function applyAlchemyMutationAttributes()
    if self.type ~= Player then return end
    local mutation = mutationAttributeBonuses()
    applyOwnedAttributeBonus('strength', mutation.strength)
    applyOwnedAttributeBonus('intelligence', mutation.intelligence)
end

local function actorRelevant()
    if self.type == Player then
        return true
    end
    return Actor.isInActorsProcessingRange(self)
end

local function modifyEffectTo(key, effectId, desired, wholePoints)
    desired = number(desired, 0.0)
    local old = number(applied[key], 0.0)
    local delta = desired - old
    if wholePoints then
        -- Resistance corrections use activeEffects.modify's integer delta.
        -- Never subtract its discarded fraction from racial/item sources.
        local nearest = math.floor(delta + 0.5)
        delta = math.abs(delta - nearest) <= EPSILON and nearest or math.modf(delta)
    end
    if math.abs(delta) <= EPSILON then
        return
    end

    local effects = Actor.activeEffects(self)
    if not effects then
        return
    end

    local ok, err = pcall(function()
        effects:modify(delta, effectId)
    end)
    if not ok then
        if self.type == Player then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:Derived:ERROR] activeEffects.modify failed | %s | delta %.3f | %s',
                tostring(effectId), delta, tostring(err)
            )) end
        end
        return
    end

    applied[key] = old + delta
end

-- Perks contribute owned sources to the same aggregate effects as items/potions.
local function applyMysticismSources()
    if self.type ~= Player then return end
    local perks=I.RequiemPerks
    local function bonus(key)
        if perks and perks.isActive('requiem.mysticism.'..key) then
            return balance.perks.mysticism[key].bonusPercent
        end
        return 0
    end
    modifyEffectTo('mysticismMR',EFFECT.ResistMagicka,
        bonus('magic_resistance_1')+bonus('magic_resistance_2')+bonus('magic_resistance_3'),true)
    modifyEffectTo('mysticismCost',balance.pureBonuses.effects.spellCostReduction.id,bonus('metamagical_thesis'))
    modifyEffectTo('mysticismAbsorption',balance.pureBonuses.effects.spellAbsorption.id,bonus('magical_absorption'))
end

local function applyEquippedArtifactResistances()
    local record,item
    if Actor.getEquipment and Actor.EQUIPMENT_SLOT and types.Weapon then
        item=Actor.getEquipment(self,Actor.EQUIPMENT_SLOT.CarriedRight)
        if item and item:isValid() and types.Weapon.objectIsInstance(item) then
            record=types.Weapon.record(item)
        end
    end
    local id=record and record.id
    local enchant=record and record.enchant
    if id~=artifactRecordId or enchant~=artifactEnchantment then
        artifactRecordId,artifactEnchantment,artifactResistance=id,enchant,nil
        local profile=enchant and equippedResistances[enchant]
        if profile and id then
            local original=id==profile.recordId and id
                or require('scripts.Requiem.smithing_upgrade_cache').originalRecordId(item)
            if original and string.lower(original)==string.lower(profile.recordId) then
                artifactResistance=profile
            end
        end
    end
    -- The equipped source joins the existing saved ledger and ordinary cap.
    -- Only a matching private ENCH ever loads derivative-origin metadata, once
    -- per held record change; inventory, spells and foreign equipment are not scanned.
    modifyEffectTo('chrysamereFireResistance',EFFECT.ResistFire,
        artifactResistance and artifactResistance.fire or 0,true)
    modifyEffectTo('equippedWeaponMagicResistance',EFFECT.ResistMagicka,
        artifactResistance and artifactResistance.magic or 0,true)
    -- This is a native aggregate modifier, so all existing ordinary-spell
    -- Silence consumers see it. It never removes another Silence source and
    -- cannot be resisted like the harmful native equipment CE may be.
    modifyEffectTo('equippedWeaponSilence',EFFECT.Silence,
        artifactResistance and artifactResistance.silence or 0)
    -- Slave bracers use the same native aggregate ledger. One or both worn
    -- sources impose a binary obligation independent of resistible native CE;
    -- removing them never clears another item's or spell's Silence delta.
    local bracerSilence=0
    local ok,dead=pcall(function()return Actor.isDead and Actor.isDead(self) or false end)
    if ok and not dead and actorRules.isEligible(self) then
        for _,source in ipairs(equippedBracerSilence)do
            local matches,qualified=pcall(function()
                local worn=Actor.getEquipment(self,source.slot)
                if not worn or not worn:isValid() or (tonumber(worn.count) or 0)<1
                    or worn.recordId~=source.recordId or not types.Armor.objectIsInstance(worn)
                    or worn.parentContainer~=(self.object or self) then return false end
                local armor=types.Armor.record(worn)
                if not armor or armor.id~=source.recordId or armor.type~=source.armorType
                    or armor.enchant~=source.enchantmentId then return false end
                local native=core.magic.enchantments.records[armor.enchant]
                return native and native.type==core.magic.ENCHANTMENT_TYPE.ConstantEffect
            end)
            if matches and qualified then bracerSilence=math.max(bracerSilence,source.magnitude)end
        end
    end
    modifyEffectTo('equippedArmorSilence',EFFECT.Silence,bracerSilence)
end

local function applyDestructionResistanceSources()
    local perks=I.RequiemActorPerks or I.RequiemPerks
    local active=perks and perks.isActive
    local bonus=balance.destructionPerks.mastery.resistanceBonusPercent
    for _,def in ipairs({
        {'fire_mastery','destructionFireResistance',EFFECT.ResistFire},
        {'frost_mastery','destructionFrostResistance',EFFECT.ResistFrost},
        {'lightning_mastery','destructionShockResistance',EFFECT.ResistShock},
    }) do
        modifyEffectTo(def[2],def[3],active
            and active('requiem.destruction.'..def[1]) and bonus or 0,true)
    end
end

local function effectMagnitude(effectId)
    local effects = Actor.activeEffects(self)
    if not effects then return 0.0 end
    local ok, effect = pcall(effects.getEffect, effects, effectId)
    if not ok or not effect then return 0.0 end
    return number(effect.magnitude, 0.0)
end

local function positiveEffectMagnitude(effectId)
    return math.max(0.0, effectMagnitude(effectId))
end

-- Return source magnitude before the explicitly listed owned corrections.
local function rawPositiveEffectMagnitude(effectId, ...)
    local value = effectMagnitude(effectId)
    for i = 1, select('#', ...) do
        local key = select(i, ...)
        if key then value = value - number(applied[key], 0.0) end
    end
    return math.max(0.0, value)
end

local elementalDefs={
    {'fire',EFFECT.ResistFire,'magicFire'},
    {'frost',EFFECT.ResistFrost,'magicFrost'},
    {'shock',EFFECT.ResistShock,'magicShock'},
}
local function magicElementalSnapshot(magic,defense)
    -- Each ordinary resistance has already passed its OWN weakness and cap.
    -- Less non-elemental Magic Damage is intentionally absent from this layer.
    local mr=number(magic.ordinaryEffective,magic.effective or 0)
    local elemental=number(defense.elementalProtectionPercent,defense.finalProtectionPercent or defense.effective or 0)
    defense.elementalProtectionPercent=elemental
    defense.magicResistancePercent=mr
    defense.magicLayerCorrection=(100-elemental)*mr/100
    defense.finalProtectionPercent=elemental+defense.magicLayerCorrection
    return defense
end
local function applyMagicElementalResistance(magic,defenses)
    for _,definition in ipairs(elementalDefs)do
        local defense=magicElementalSnapshot(magic,defenses[definition[1]])
        -- Stock Morrowind does not apply MR to elemental damage. Mirror the
        -- product into its native effect total, without turning MR into an
        -- elemental source or spending the elemental cap. Owned hit receivers
        -- consume this final native magnitude once, just like native spells.
        modifyEffectTo(definition[3],definition[2],defense.magicLayerCorrection,true)
    end
    return magic.raw
end

local function resistanceSnapshot(effectId, weaknessEffectId, capKey, postKey, capPercent)
    local layerKey
    for _,definition in ipairs(elementalDefs)do
        if definition[2]==effectId then layerKey=definition[3];break end
    end
    local raw = rawPositiveEffectMagnitude(effectId, capKey, postKey,layerKey)
    local weakness = weaknessEffectId and positiveEffectMagnitude(weaknessEffectId) or 0.0
    local rawNet = raw - weakness
    local cap = math.max(0.0, number(capPercent, 100.0))
    local effective = math.min(rawNet, cap)
    return {
        raw = raw,
        weakness = weakness,
        rawNet = rawNet,
        cap = cap,
        effective = effective,
        ordinaryEffective = effective,
        overcap = math.max(0.0, rawNet - cap),
        capCorrection = effective - rawNet,
        postCapCorrection = postKey and number(applied[postKey], 0.0) or 0.0,
        specialReductionPercent = 0.0,
        finalProtectionPercent = effective,
        nativeProtectionPercent = effectMagnitude(effectId) - weakness,
    }
end

local function getOrdinaryElementalResistance(element)
    local defs={
        fire={EFFECT.ResistFire,EFFECT.WeaknessToFire,'capFire','postFire'},
        frost={EFFECT.ResistFrost,EFFECT.WeaknessToFrost,'capFrost','postFrost'},
        shock={EFFECT.ResistShock,EFFECT.WeaknessToShock,'capShock','postShock'},
    }
    local def=defs[element]
    if not def then return nil end
    return resistanceSnapshot(def[1],def[2],def[3],def[4],
        capCfg.elementalResistancePercent or 90.0)
end

local function capResistance(effectId, weaknessEffectId, capKey, postKey, capPercent)
    local result = resistanceSnapshot(effectId, weaknessEffectId, capKey, postKey, capPercent)
    modifyEffectTo(capKey, effectId, result.capCorrection,true)
    return result
end

local function postCapReductionSnapshot(defense, reductionPercent)
    defense = defense or {}
    local ordinary = number(defense.ordinaryEffective, defense.effective or 0.0)
    local reduction = clamp(number(reductionPercent, 0.0), 0.0, 100.0)
    -- Separate multiplicative layer:
    -- final damage = damage * (1 - ordinaryResistance) * (1 - reduction)
    local final = 100.0 - (100.0 - ordinary) * (1.0 - reduction / 100.0)
    final = math.min(100.0, final)
    defense.specialReductionPercent = reduction
    defense.finalProtectionPercent = final
    defense.postCapCorrection = final - ordinary
    return defense
end

local function applyPostCapReduction(defense, effectId, postKey, reductionPercent)
    defense = postCapReductionSnapshot(defense, reductionPercent)
    -- Represent the separate layer as an equivalent native resistance. The
    -- ledger tracks whole-point writes; snapshots also expose the actual
    -- native total when it differs from the ideal fractional calculation.
    modifyEffectTo(postKey, effectId, defense.postCapCorrection,true)
    return defense
end

-- Native mirrors and corrections have no independent source in the effects list.
local function getPresentationOffsets()
    return {
        [EFFECT.Charm] = applied.personalityDisposition + applied.bugMuskDisposition,
        [EFFECT.Feather] = applied.feather,
        [EFFECT.Burden] = applied.burden,
        [EFFECT.SpellAbsorption] = applied.spellAbsorptionOwned,
        [EFFECT.ResistFire] = applied.magicFire + applied.capFire + applied.postFire,
        [EFFECT.ResistFrost] = applied.magicFrost + applied.capFrost + applied.postFrost,
        [EFFECT.ResistShock] = applied.magicShock + applied.capShock + applied.postShock,
        [EFFECT.ResistMagicka] = applied.capMagic + applied.postMagic,
        [EFFECT.ResistPoison] = applied.capPoison + applied.postPoison,
        [EFFECT.ResistCommonDisease] = applied.capDiseaseCommon,
        [EFFECT.ResistBlightDisease] = applied.capDiseaseBlight,
    }
end

local function spellAbsorptionSnapshot()
    local raw = math.max(0.0, pure.effectMagnitude(self, 'spellAbsorption'))
    local cap = math.max(0.0, number(capCfg.spellAbsorptionPercent, 80.0))
    local effective = math.min(raw, cap)
    return {
        raw = raw,
        weakness = 0.0,
        rawNet = raw,
        cap = cap,
        effective = effective,
        ordinaryEffective = effective,
        overcap = math.max(0.0, raw - cap),
        capCorrection = 0.0,
        specialReductionPercent = 0.0,
        finalProtectionPercent = effective,
    }
end

local function applyPooledSpellAbsorption()
    local result = spellAbsorptionSnapshot()
    -- All content-record sources were migrated to requiem_spell_absorption.
    -- This is the sole native Spell Absorption source Requiem owns, producing
    -- exactly one engine roll at the pooled/capped chance.
    modifyEffectTo('spellAbsorptionOwned', EFFECT.SpellAbsorption, result.effective)
    return result
end

local function combineReductionPercent(first, second)
    first = clamp(number(first, 0.0), 0.0, 100.0)
    second = clamp(number(second, 0.0), 0.0, 100.0)
    return 100.0 - (100.0 - first) * (1.0 - second / 100.0)
end

local function buildDamageTakenSnapshot()
    local result = pure.getDamageTakenReductions(self)
    result.sources = result.sources or {}
    result.effective = result.effective or {}

    -- v0.88a temporary 0.51 implementation of Elemental Protection: the Guard
    -- interface contributes another true multiplicative reduction source while
    -- a shield is fully raised. With no projectile-hit API in 0.51 this is
    -- deliberately non-directional and therefore also protects against AoE.
    local guardMultiplier = 1.0
    local guard = I.RequiemGuard
    if guard and type(guard.elementalProtectionDamageTakenMultiplier) == 'function' then
        local ok, value = pcall(guard.elementalProtectionDamageTakenMultiplier)
        if ok then guardMultiplier = clamp(number(value, 1.0), 0.0, 1.0) end
    end
    local guardReduction = (1.0 - guardMultiplier) * 100.0
    result.sources.guardElementalProtection = {
        remainingMultiplier = guardMultiplier,
        reductionPercent = guardReduction,
    }
    if guardReduction > 0.0 then
        result.effective.fire = combineReductionPercent(result.effective.fire, guardReduction)
        result.effective.frost = combineReductionPercent(result.effective.frost, guardReduction)
        result.effective.shock = combineReductionPercent(result.effective.shock, guardReduction)
    end
    return result
end

local function applyMaximumResourceBonus(resourceId, desiredBonus, desiredPenalty)
    desiredBonus = math.max(0.0, number(desiredBonus, 0.0))
    local getter = Actor.stats.dynamic[resourceId]
    if not getter then return 0.0 end
    local stat = getter(self)
    if not stat then return 0.0 end

    local oldOwned = number(ownedResourceModifier[resourceId], 0.0)
    local externalModifier = number(stat.modifier, 0.0) - oldOwned
    local ownedDelta = desiredBonus - oldOwned
    if resourceId == 'magicka' then
        local fortifyBonus = desiredBonus
        -- The existing zero resource floor also bounds our owned penalty;
        -- unrelated native modifier sources remain outside this ledger.
        local externalMaximum = math.max(0.0, number(stat.base, 0.0) + externalModifier)
        desiredBonus = math.max(-externalMaximum,
            fortifyBonus - math.max(0.0, number(desiredPenalty, 0.0)))
        ownedDelta = fortifyBonus - number(ownedMagickaFortifyBonus, 0.0)
        ownedMagickaFortifyBonus = fortifyBonus
    end
    local desiredModifier = externalModifier + desiredBonus
    local virtualFatigue = resourceId == 'fatigue' and nativeKnockout.isActive()

    if math.abs(number(stat.modifier, 0.0) - desiredModifier) > EPSILON then
        stat.modifier = desiredModifier
    end

    -- Skyrim-like semantics: Fortify Health/Magicka/Stamina adds the same flat
    -- amount to current and maximum resource. When the Requiem-owned bonus is
    -- removed, the same amount is removed from current resource again. Magicka
    -- penalties only lower capacity/clamp current; removing them never grants
    -- resource. Health is protected from dropping below 1 solely because a
    -- fortify buff expired.
    if math.abs(ownedDelta) > EPSILON then
        local oldCurrent = virtualFatigue and nativeKnockout.virtualCurrent() or number(stat.current, 0.0)
        if oldCurrent == nil then oldCurrent = number(stat.current, 0.0) end
        local current = oldCurrent + ownedDelta
        if resourceId == 'health' then
            -- Never resurrect a dead actor by adding/removing a fortify layer.
            if oldCurrent <= 0.0 then
                current = 0.0
            else
                current = math.max(1.0, current)
            end
        elseif not virtualFatigue or oldCurrent >= 0.0 then
            current = math.max(0.0, current)
        end
        if virtualFatigue then nativeKnockout.setVirtualCurrent(current)
        else stat.current = current end
    end

    ownedResourceModifier[resourceId] = desiredBonus

    local maximum = math.max(0.0, number(stat.base, 0.0) + desiredModifier)
    local current = virtualFatigue and nativeKnockout.virtualCurrent() or number(stat.current, 0.0)
    -- Borrowed Fatigue can include the engine's not-yet-corrected natural gain.
    -- The immediately following regen correction owns its upper cap, otherwise
    -- clipping here and subtracting the native baseline there would drain a
    -- genuine full pool. Non-borrowed maximum resources retain their usual cap.
    local deferredFatigueCap = virtualFatigue and nativeKnockout.snapshot().offset > 0.0
    if not deferredFatigueCap and current ~= nil and current > maximum then
        if virtualFatigue then nativeKnockout.setVirtualCurrent(maximum)
        else stat.current = maximum end
    end
    return maximum
end

local function applyPureMaximumResources(bonuses)
    return {
        health = applyMaximumResourceBonus('health', bonuses.maxHealth),
        magicka = applyMaximumResourceBonus('magicka', bonuses.maxMagicka, bonuses.maxMagickaPenalty),
        fatigue = applyMaximumResourceBonus('fatigue', bonuses.maxFatigue),
    }
end

local function applyCarryReplacement(strength, bonuses)
    local encumbrancePerStrength = number(core.getGMST('fEncumbranceStrMult'), 5.0)
    local nativeCapacity = strength * encumbrancePerStrength

    -- v0.38c: do not rebalance NPC encumbrance with Burden/Feather.
    -- NPC inventories/loadouts are authored against vanilla carrying capacity;
    -- lowering it can over-encumber scripted actors and freeze AI packages
    -- (including the chargen guard on the prison ship). Carry is a player
    -- progression/economy stat, so the replacement is intentionally PLAYER-only.
    -- An explicit pure item/spell bonus remains effective on eligible actors:
    -- add only that bonus to their existing native capacity, without replacing
    -- Strength scaling or changing any unbuffed NPC/creature loadout.
    if self.type ~= Player then
        local bonus=actorRules.isEligible(self)
            and math.max(0.0,number(bonuses and bonuses.carryWeight,0.0)) or 0.0
        modifyEffectTo('feather', EFFECT.Feather, bonus)
        modifyEffectTo('burden', EFFECT.Burden, 0.0)
        return nativeCapacity+bonus, bonus, 0.0
    end

    local targetCapacity = derived.strengthCarryCapacity(strength) + math.max(0.0, number(bonuses and bonuses.carryWeight, 0.0))
    -- NPC/creature contexts never need the player's armor inventory metadata.
    local armorTotals = require('scripts.Requiem.armor_weight').getInventoryTotals(self)
    local armorWeightCorrection = number(armorTotals.totalCorrection, 0.0)

    -- The Strength replacement changes the threshold. Separately, Requiem may
    -- own a logical armor weight without replacing the ARMOR record (v0.96z81cq
    -- Dreugh Light conversion), and equipped armor perks may reduce that logical
    -- weight further. Represent both differences as the same net Feather/Burden
    -- correction so native over-encumbrance agrees with the Requiem weight model.
    local correction = targetCapacity - nativeCapacity + armorWeightCorrection

    -- Positive correction is Feather, negative correction is Burden. Keeping
    -- the two effects separate lets normal spell/enchantment Feather/Burden
    -- continue to stack without being overwritten by Requiem.
    local feather = math.max(0.0, correction)
    local burden = math.max(0.0, -correction)

    modifyEffectTo('feather', EFFECT.Feather, feather)
    modifyEffectTo('burden', EFFECT.Burden, burden)

    return targetCapacity, correction, armorWeightCorrection
end

local function applyResistances(endurance, willpower, bonuses)
    bonuses = bonuses or {}
    local attributeDisease = derived.enduranceDiseaseResistancePercent(endurance)
    local disease = attributeDisease + math.max(0.0, number(bonuses.mutationCommonDiseaseResistancePercent, 0.0))
    local blightDisease = (cfg.endurance.affectBlightDisease and attributeDisease or 0.0)
        + math.max(0.0, number(bonuses.mutationBlightDiseaseResistancePercent, 0.0))
    local poison = derived.endurancePoisonResistancePercent(endurance)
        + math.max(0.0, number(bonuses.mutationPoisonResistancePercent, 0.0))
    local magic = derived.willpowerMagicResistancePercent(willpower)

    modifyEffectTo('diseaseCommon', EFFECT.ResistCommonDisease, disease,true)
    modifyEffectTo('diseaseBlight', EFFECT.ResistBlightDisease, blightDisease,true)
    modifyEffectTo('poison', EFFECT.ResistPoison, poison,true)
    modifyEffectTo('magic', EFFECT.ResistMagicka, magic,true)

    local damageTaken = buildDamageTakenSnapshot()
    local reductions = damageTaken.effective or {}

    local defenses = {
        magic = capResistance(EFFECT.ResistMagicka, EFFECT.WeaknessToMagicka, 'capMagic', 'postMagic', capCfg.magicResistancePercent or 90.0),
        fire = capResistance(EFFECT.ResistFire, EFFECT.WeaknessToFire, 'capFire', 'postFire', capCfg.elementalResistancePercent or 90.0),
        frost = capResistance(EFFECT.ResistFrost, EFFECT.WeaknessToFrost, 'capFrost', 'postFrost', capCfg.elementalResistancePercent or 90.0),
        shock = capResistance(EFFECT.ResistShock, EFFECT.WeaknessToShock, 'capShock', 'postShock', capCfg.elementalResistancePercent or 90.0),
        poison = capResistance(EFFECT.ResistPoison, EFFECT.WeaknessToPoison, 'capPoison', 'postPoison', capCfg.poisonResistancePercent or 100.0),
        diseaseCommon = capResistance(EFFECT.ResistCommonDisease, EFFECT.WeaknessToCommonDisease, 'capDiseaseCommon', nil, capCfg.diseaseResistancePercent or 100.0),
        diseaseBlight = capResistance(EFFECT.ResistBlightDisease, EFFECT.WeaknessToBlightDisease, 'capDiseaseBlight', nil, capCfg.diseaseResistancePercent or 100.0),
        spellAbsorption = applyPooledSpellAbsorption(),
    }

    applyPostCapReduction(defenses.magic, EFFECT.ResistMagicka, 'postMagic', reductions.magic)
    applyPostCapReduction(defenses.fire, EFFECT.ResistFire, 'postFire', reductions.fire)
    applyPostCapReduction(defenses.frost, EFFECT.ResistFrost, 'postFrost', reductions.frost)
    applyPostCapReduction(defenses.shock, EFFECT.ResistShock, 'postShock', reductions.shock)
    applyPostCapReduction(defenses.poison, EFFECT.ResistPoison, 'postPoison', reductions.poison)

    local rawMagicSource=applyMagicElementalResistance(defenses.magic,defenses)

    return disease, poison, magic, rawMagicSource, defenses, damageTaken
end

local function suppressNativeReflect()
    -- Requiem Mirror is the only supported reflection owner. Neutralize any
    -- vanilla/third-party Reflect source on actors without changing its record.
    -- The correction is tracked separately so it follows sources that expire.
    local raw = rawPositiveEffectMagnitude(EFFECT.Reflect, 'nativeReflectSuppression')
    modifyEffectTo('nativeReflectSuppression', EFFECT.Reflect, -raw)
end

local function suppressDaedraNormalWeaponResistance()
    local creatureCfg=(balance.creatures or {}).daedraBalance or {}
    local tags=I.RequiemActorTags
    local daedra=tags and type(tags.has)=='function' and tags.has('daedra')
    local active=creatureCfg.enabled==true and creatureCfg.removeNormalWeaponImmunity==true and daedra
    -- Reuse the saved owned correction, so expiring/new sources and current
    -- saves do not stack offsets. Includes unique Daedra outside stat profiles.
    local raw=active and rawPositiveEffectMagnitude(EFFECT.ResistNormalWeapons,'nativeNormalWeaponSuppression') or 0
    modifyEffectTo('nativeNormalWeaponSuppression',EFFECT.ResistNormalWeapons,-raw)
end

local function getFatigueRegenCap(fatigue)
    -- v0.62 maximum-only Fortify Fatigue is a real maximum increase, so natural
    -- regeneration must be able to refill the enlarged pool.
    return math.max(0.0, number(fatigue.base, 0.0) + number(fatigue.modifier, 0.0))
end

local function baseFatigueRegenPercent()
    local regenCfg = balance.fatigueRegen or {}
    if self.type == Player and I.RequiemLeveling and I.RequiemLeveling.getResourceBreakdown then
        local ok, resources = pcall(I.RequiemLeveling.getResourceBreakdown)
        local startingFatigue = ok and resources and resources.fatigue and tonumber(resources.fatigue.startingBase) or nil
        if startingFatigue ~= nil then
            return math.max(0.0,
                number(regenCfg.basePercentConstant, 0.70)
                + startingFatigue * number(regenCfg.percentPerStartingFatigue, 0.001)
            )
        end
    end
    return math.max(0.0, number(regenCfg.npcFallbackPercentMaxFatiguePerSecond, 0.80))
end

local function resourceRegenMultiplier()
    if self.type ~= Player then return 1.0 end
    local resourceRegen = I.RequiemResourceRegen
    if resourceRegen and type(resourceRegen.getMultiplier) == 'function' then
        local ok, value = pcall(resourceRegen.getMultiplier)
        if ok then return math.max(1.0, number(value, 1.0)) end
    end
    return 1.0
end

local function fatigueRegenSnapshot(endurance, bonuses, nativeBaseline, modeMultiplier, context)
    local fatigue = Actor.stats.dynamic.fatigue(self)
    local maximum = getFatigueRegenCap(fatigue)
    local basePercent
    if nativeBaseline then
        local nativeRate=number(core.getGMST('fFatigueReturnBase'),2.5)
            + number(core.getGMST('fFatigueReturnMult'),0.02)*endurance
        basePercent=maximum>0 and nativeRate*100/maximum or 0
    else
        basePercent=baseFatigueRegenPercent()
    end
    local bonusPercent = (nativeBaseline and 0 or derived.enduranceFatigueRegenBonusPercent(endurance))
        + math.max(0.0, number(bonuses and bonuses.fatigueRegenerationPercent, 0.0))
    local run = { active = false }
    if self.type == Player and not (context and context.resting) then
        local movement = I.RequiemMovement
        run = context and context.ordinaryRun or
            (movement and movement.getOrdinaryRunState and movement.getOrdinaryRunState()) or run
    end
    local runPenalty = run.active and number(run.regenPenaltyPercent, 0.0) or 0.0
    local combatPercent = basePercent * math.max(0.0, 1.0 + (bonusPercent - runPenalty) / 100.0)
    local resourceMultiplier = modeMultiplier or resourceRegenMultiplier()
    local penaltyPercent = math.max(0.0, number(bonuses and bonuses.fatigueRegenerationPenaltyPercent, 0.0))
    local drugPenalty=self.type==Player
        and require('scripts.Requiem.skooma_rules').resourcePenalty(I.RequiemPotionPriority,context) or 0
    penaltyPercent=penaltyPercent+drugPenalty
    local penaltyMultiplier = math.max(0.0, 1.0 - penaltyPercent / 100.0)
    -- Order is deliberate: first resolve every percentage-based Fatigue regen
    -- bonus, then apply the out-of-combat multiplier. Flat-point restores from
    -- spells/perks/potions are separate additions and are never multiplied here.
    -- Penalties scale the final percentage rate, after every bonus and rest
    -- multiplier. Independent flat Restore Fatigue effects remain separate.
    local finalPercent = combatPercent * resourceMultiplier * penaltyMultiplier
    return {
        maximum = maximum,
        basePercentPerSecond = basePercent,
        bonusPercent = bonusPercent,
        combatPercentPerSecond = combatPercent,
        resourceMultiplier = resourceMultiplier,
        penaltyPercent = penaltyPercent,
        skoomaPenaltyPercent=drugPenalty,
        penaltyMultiplier = penaltyMultiplier,
        finalPercentPerSecond = finalPercent,
        pointsPerSecond = maximum * finalPercent / 100.0,
        running = run.active,
        runRegenPenaltyPercent = runPenalty,
        runExhaustionPerSecond = run.active and finalPercent <= 0.0
            and number(run.exhaustionPerSecond, 0.0) or 0.0,
    }
end

local function applyFatigueRegenCorrection(endurance, bonuses, dt, nativeBaseline)
    local snapshot = fatigueRegenSnapshot(endurance, bonuses, nativeBaseline)
    if dt <= 0.0 then
        return 0.0, snapshot.pointsPerSecond, 0.0, snapshot
    end

    local health = Actor.stats.dynamic.health(self)
    if number(health.current, 0.0) <= 0.0 then
        return 0.0, snapshot.pointsPerSecond, 0.0, snapshot
    end

    local fatigue = Actor.stats.dynamic.fatigue(self)
    local regenCap = snapshot.maximum
    local owned = nativeKnockout.isActive()
    local borrowed = owned and nativeKnockout.snapshot().offset > 0.0
    local current = owned and nativeKnockout.virtualCurrent() or number(fatigue.current, 0.0)
    if current == nil then return 0.0, snapshot.pointsPerSecond, 0.0, snapshot end
    if not borrowed and (regenCap <= 0.0 or current >= regenCap) then
        return 0.0, snapshot.pointsPerSecond, 0.0, snapshot
    end

    -- OpenMW still performs native Morrowind *natural* flat-point Fatigue
    -- regeneration. Requiem corrects only that natural baseline to its owned
    -- percentage rate. Independent Restore Fatigue effects remain additive and
    -- are intentionally not folded into (or multiplied by) the x2 pipeline.
    -- Requiem owns the final rate by correcting that native result to a
    -- percentage-of-maximum rate each update.
    local baseReturn = number(core.getGMST('fFatigueReturnBase'), 2.5)
    local enduranceReturn = number(core.getGMST('fFatigueReturnMult'), 0.02)
    local nativeRate = baseReturn + enduranceReturn * endurance
    local targetRate = snapshot.pointsPerSecond
    -- A borrowed negative raw resource still receives native regeneration even
    -- if the genuine resource is full. Correct the baseline before clamping
    -- against its virtual cap, including an interval which first reaches full.
    local correctionRate = targetRate - nativeRate

    if math.abs(correctionRate) > EPSILON or borrowed then
        local corrected = current + correctionRate * dt
        -- Genuine exhaustion remains negative. Only a nonnegative resource
        -- uses the ordinary floor; the KO borrow is excluded from that test.
        if not owned or current >= 0.0 then corrected = math.max(0.0, corrected) end
        corrected = math.min(regenCap, corrected)
        if owned then nativeKnockout.setVirtualCurrent(corrected)
        else fatigue.current = corrected end
    end

    return nativeRate, targetRate, correctionRate, snapshot
end

local function printSpellCostCapabilityStatus(intelligence)
    if spellCostWarningPrinted or self.type ~= Player then return end
    spellCostWarningPrinted = true

    local reduction = derived.intelligenceSpellCostReductionPercent(intelligence)
    local active = I.RequiemMagicCost ~= nil
    if requiemDebugEnabled() then print(string.format(
        '[Requiem:Derived:INT] INT %.1f => Spell Cost -%.1f%% | RequiemMagicCost=%s | applied to curated Requiem spells',
        intelligence, reduction, tostring(active)
    )) end
end

local function logBreakdownIfChanged(values, runtime)
    if self.type ~= Player then
        return
    end

    local signature = string.format(
        '%.2f/%.2f/%.2f/%.2f/%.2f/%.2f',
        values.strength,
        values.endurance,
        values.agility,
        values.speed,
        values.intelligence,
        values.willpower
    )
    if signature == lastAttributeSignature then
        return
    end
    lastAttributeSignature = signature

    local b = derived.getBreakdown(values)
    if requiemDebugEnabled() then print(string.format(
        '[Requiem:Derived] STR %.1f: melee +%.1f%% carry +%.1f => capacity %.1f (native %.1f, correction %+.1f) H2H +%.1f | END %.1f: disease +%.1f%% poison +%.1f%% fatigue regen +%.1f%% | AGI %.1f: short +%.1f%% ranged +%.1f%% | SPD %.1f: move +%.1f%% (active) | WIL %.1f: magicka regen +%.1f%% MR +%.1f%% | INT %.1f: spell cost -%.1f%% (active)',
        values.strength,
        b.strength.meleeDamagePercent,
        b.strength.carryBonus,
        runtime.targetCapacity,
        values.strength * number(core.getGMST('fEncumbranceStrMult'), 5.0),
        runtime.carryCorrection,
        b.strength.handToHandFlatBonus,
        values.endurance,
        b.endurance.diseaseResistancePercent,
        b.endurance.poisonResistancePercent,
        b.endurance.fatigueRegenPercent,
        values.agility,
        b.agility.shortBladeDamagePercent,
        b.agility.rangedDamagePercent,
        values.speed,
        b.speed.movementPercent,
        values.willpower,
        b.willpower.magickaRegenPercent,
        b.willpower.magicResistancePercent,
        values.intelligence,
        b.intelligence.spellCostReductionPercent
    )) end
end

local function collectBonuses()
    local bonuses = pure.get(self)
    if self.type == Player then
        -- DEBUG ONLY: the cumulative starter and equipment/crafting test bootstraps
        -- deliberately put a huge catalogue into the player's inventory. Apply a
        -- direct carry bonus after explicit console activation instead of
        -- depending on a temporary ActiveSpell, so over-encumbrance cannot disable
        -- movement or Guard during unrelated tests.
        local testCfg = (balance.perks and balance.perks.weaponFocusTestBootstrap) or {}
        local marksmanTestCfg = (((balance.perks or {}).marksman or {}).testBootstrap or {})
        local starterTestCfg = (((balance.magic or {}).alteration or {}).testBootstrap or {})
        local debugCarryWeight = 0.0
        local developer=I.RequiemDeveloperTests
        local testsActive=developer and developer.isActive and developer.isActive()==true
        if testsActive and starterTestCfg.enabled == true then
            debugCarryWeight = debugCarryWeight
                + math.max(0.0, number(starterTestCfg.debugCarryWeightBonus, 0.0))
        end
        if testsActive and testCfg.enabled == true then
            debugCarryWeight = debugCarryWeight
                + math.max(0.0, number(testCfg.debugCarryWeightBonus, 0.0))
        end
        if testsActive and marksmanTestCfg.enabled == true then
            debugCarryWeight = debugCarryWeight
                + math.max(0.0, number(marksmanTestCfg.debugCarryWeightBonus, 0.0))
        end
        if debugCarryWeight > 0.0 then
            bonuses.carryWeight = math.max(0.0, number(bonuses.carryWeight, 0.0)) + debugCarryWeight
            bonuses.debugCarryWeight = debugCarryWeight
        end

        local perks = I.RequiemPerks
        if perks and type(perks.getArmorPassiveBonuses) == 'function' then
            local ok, perkBonuses = pcall(perks.getArmorPassiveBonuses)
            if ok and type(perkBonuses) == 'table' then
                bonuses.maxFatigue = math.max(0.0, number(bonuses.maxFatigue, 0.0))
                    + math.max(0.0, number(perkBonuses.maxFatigue, 0.0))
                bonuses.carryWeight = math.max(0.0, number(bonuses.carryWeight, 0.0))
                    + math.max(0.0, number(perkBonuses.carryWeight, 0.0))
                bonuses.armorPerkMaxFatigue = math.max(0.0, number(perkBonuses.maxFatigue, 0.0))
                bonuses.armorPerkCarryWeight = math.max(0.0, number(perkBonuses.carryWeight, 0.0))
            end
        end

        -- Alchemy mutation attributes are applied directly to STR/INT before
        -- this function runs. Only the mutation effects that are genuinely
        -- separate from attributes belong in the bonus pipeline here.
        if perks and type(perks.getAlchemyMutationBonuses) == 'function' then
            local ok, mutation = pcall(perks.getAlchemyMutationBonuses)
            if ok and type(mutation) == 'table' then
                bonuses.fatigueRegenerationPercent = math.max(0.0, number(bonuses.fatigueRegenerationPercent, 0.0))
                    + math.max(0.0, number(mutation.fatigueRegenerationPercent, 0.0))
                bonuses.mutationCommonDiseaseResistancePercent = math.max(0.0, number(mutation.commonDiseaseResistancePercent, 0.0))
                bonuses.mutationBlightDiseaseResistancePercent = math.max(0.0, number(mutation.blightDiseaseResistancePercent, 0.0))
                bonuses.mutationPoisonResistancePercent = math.max(0.0, number(mutation.poisonResistancePercent, 0.0))
                bonuses.mutationFatigueRegenerationPercent = math.max(0.0, number(mutation.fatigueRegenerationPercent, 0.0))
                bonuses.mutationStrength = math.max(0.0, number(mutation.strength, 0.0))
                bonuses.mutationIntelligence = math.max(0.0, number(mutation.intelligence, 0.0))
            end
        end
    end
    return bonuses
end

local function getCurrentBreakdown()
    local values = getAttributes()
    local b = derived.getBreakdown(values)
    -- A later GMST override must not advertise a root bonus that cannot replace
    -- the native formula. The global bridge removes our contribution in this case.
    if core.getGMST('fDispPersonalityMult') ~= cfg.personality.nativeDispositionMultiplier then
        b.personality.dispositionBonus = nil
    end
    local bonuses = collectBonuses()
    local encumbrancePerStrength = number(core.getGMST('fEncumbranceStrMult'), 5.0)
    local nativeCapacity = values.strength * encumbrancePerStrength
    local attributeCarry = b.strength.carryBonus
    local targetCapacity = b.strength.carryBaseCapacity + attributeCarry + bonuses.carryWeight
    local armorReduction = 0.0
    if self.type == Player then
        armorReduction = number(require('scripts.Requiem.armor_weight').getInventoryTotals(self).totalCorrection, 0.0)
    end

    -- Expose TOTAL effective bonuses to the Character Sheet. Attribute-only and
    -- pure-magic components are retained alongside them for tooltips/debugging.
    b.strength.attributeMeleeDamagePercent = b.strength.meleeDamagePercent
    b.strength.pureMeleeDamagePercent = bonuses.meleeDamagePercent
    b.strength.meleeDamagePercent = b.strength.meleeDamagePercent + bonuses.meleeDamagePercent
    b.strength.attributeCarryBonus = attributeCarry
    b.strength.pureCarryBonus = bonuses.carryWeight - math.max(0.0, number(bonuses.armorPerkCarryWeight, 0.0))
    b.strength.perkCarryBonus = math.max(0.0, number(bonuses.armorPerkCarryWeight, 0.0))
    b.strength.carryBonus = attributeCarry + bonuses.carryWeight
    b.strength.carryCapacity = targetCapacity
    b.strength.attributeHandToHandFlatBonus = b.strength.handToHandFlatBonus
    b.strength.pureHandToHandFlatBonus = bonuses.handToHandDamage
    b.strength.handToHandFlatBonus = b.strength.handToHandFlatBonus + bonuses.handToHandDamage
    b.strength.nativeCapacity = nativeCapacity
    b.strength.armorWeightReduction = armorReduction
    b.strength.carryCorrection = targetCapacity - nativeCapacity + armorReduction
    b.strength.carryMechanicsImplemented = self.type == Player

    -- Read-only Character Sheet snapshots: getters must never mutate gameplay.
    local damageTaken = buildDamageTakenSnapshot()
    local reductions = damageTaken.effective or {}
    local defenses = {
        magic = resistanceSnapshot(EFFECT.ResistMagicka, EFFECT.WeaknessToMagicka, 'capMagic', 'postMagic', capCfg.magicResistancePercent or 90.0),
        fire = resistanceSnapshot(EFFECT.ResistFire, EFFECT.WeaknessToFire, 'capFire', 'postFire', capCfg.elementalResistancePercent or 90.0),
        frost = resistanceSnapshot(EFFECT.ResistFrost, EFFECT.WeaknessToFrost, 'capFrost', 'postFrost', capCfg.elementalResistancePercent or 90.0),
        shock = resistanceSnapshot(EFFECT.ResistShock, EFFECT.WeaknessToShock, 'capShock', 'postShock', capCfg.elementalResistancePercent or 90.0),
        poison = resistanceSnapshot(EFFECT.ResistPoison, EFFECT.WeaknessToPoison, 'capPoison', 'postPoison', capCfg.poisonResistancePercent or 100.0),
        diseaseCommon = resistanceSnapshot(EFFECT.ResistCommonDisease, EFFECT.WeaknessToCommonDisease, 'capDiseaseCommon', nil, capCfg.diseaseResistancePercent or 100.0),
        diseaseBlight = resistanceSnapshot(EFFECT.ResistBlightDisease, EFFECT.WeaknessToBlightDisease, 'capDiseaseBlight', nil, capCfg.diseaseResistancePercent or 100.0),
        spellAbsorption = spellAbsorptionSnapshot(),
    }
    postCapReductionSnapshot(defenses.magic, reductions.magic)
    postCapReductionSnapshot(defenses.fire, reductions.fire)
    postCapReductionSnapshot(defenses.frost, reductions.frost)
    postCapReductionSnapshot(defenses.shock, reductions.shock)
    postCapReductionSnapshot(defenses.poison, reductions.poison)
    for _,definition in ipairs(elementalDefs)do magicElementalSnapshot(defenses.magic,defenses[definition[1]])end

    if self.type == Player and I.RequiemAlcohol then
        b.endurance.severeIntoxicationThreshold = I.RequiemAlcohol.getSevereThreshold()
    end
    b.endurance.attributeDiseaseResistancePercent = b.endurance.diseaseResistancePercent
    b.endurance.attributePoisonResistancePercent = b.endurance.poisonResistancePercent
    b.endurance.attributeFatigueRegenPercent = b.endurance.fatigueRegenPercent
    b.endurance.pureFatigueRegenPercent = bonuses.fatigueRegenerationPercent
    b.endurance.mutationDiseaseResistancePercent = math.max(0.0, number(bonuses.mutationCommonDiseaseResistancePercent, 0.0))
    b.endurance.mutationBlightDiseaseResistancePercent = math.max(0.0, number(bonuses.mutationBlightDiseaseResistancePercent, 0.0))
    b.endurance.mutationPoisonResistancePercent = math.max(0.0, number(bonuses.mutationPoisonResistancePercent, 0.0))
    b.endurance.mutationFatigueRegenPercent = math.max(0.0, number(bonuses.mutationFatigueRegenerationPercent, 0.0))
    b.endurance.diseaseResistancePercent = defenses.diseaseCommon.effective
    b.endurance.blightDiseaseResistancePercent = defenses.diseaseBlight.effective
    b.endurance.poisonResistancePercent = defenses.poison.effective
    b.endurance.fatigueRegenPercent = b.endurance.fatigueRegenPercent + bonuses.fatigueRegenerationPercent

    b.agility.attributeShortBladeDamagePercent = b.agility.shortBladeDamagePercent
    b.agility.pureShortBladeDamagePercent = bonuses.shortBladeDamagePercent
    b.agility.shortBladeDamagePercent = b.agility.shortBladeDamagePercent + bonuses.shortBladeDamagePercent
    b.agility.attributeRangedDamagePercent = b.agility.rangedDamagePercent
    b.agility.pureRangedDamagePercent = bonuses.rangedDamagePercent
    b.agility.rangedDamagePercent = b.agility.rangedDamagePercent + bonuses.rangedDamagePercent

    local movement = I.RequiemMovement and I.RequiemMovement.getBreakdown and I.RequiemMovement.getBreakdown() or nil
    b.speed.attributeMovementPercent = b.speed.movementPercent
    b.speed.pureMovementPercent = bonuses.movementSpeedPercent
    b.speed.movementPercent = movement and number(movement.speedBonusPercent, b.speed.movementPercent + bonuses.movementSpeedPercent)
        or (b.speed.movementPercent + bonuses.movementSpeedPercent)
    b.speed.implemented = I.RequiemMovement ~= nil

    b.willpower.attributeMagickaRegenPercent = b.willpower.magickaRegenPercent
    b.willpower.pureMagickaRegenPercent = bonuses.magickaRegenerationPercent
    b.willpower.magickaRegenPercent = b.willpower.magickaRegenPercent + bonuses.magickaRegenerationPercent
    b.willpower.attributeMagicResistancePercent = b.willpower.magicResistancePercent
    b.willpower.magicResistancePercent = defenses.magic.effective

    -- Explain the actual ordinary source pool separately from cap corrections,
    -- special reductions and the native equivalent of the separate MR layer.
    local sourceRows={
        magic={{'AttributeWillpower',applied.magic},{'StatsPerksSource',applied.mysticismMR},
            {'StatsEquipmentSource',applied.equippedWeaponMagicResistance}},
        fire={{'StatsPerksSource',applied.destructionFireResistance},{'StatsEquipmentSource',applied.chrysamereFireResistance}},
        frost={{'StatsPerksSource',applied.destructionFrostResistance}},
        shock={{'StatsPerksSource',applied.destructionShockResistance}},
        poison={{'AttributeEndurance',b.endurance.attributePoisonResistancePercent},
            {'StatsMutationSource',b.endurance.mutationPoisonResistancePercent}},
        diseaseCommon={{'AttributeEndurance',b.endurance.attributeDiseaseResistancePercent},
            {'StatsMutationSource',b.endurance.mutationDiseaseResistancePercent}},
        diseaseBlight={{'AttributeEndurance',cfg.endurance.affectBlightDisease and b.endurance.attributeDiseaseResistancePercent or 0},
            {'StatsMutationSource',b.endurance.mutationBlightDiseaseResistancePercent}},
        spellAbsorption={{'StatsPerksSource',applied.mysticismAbsorption}},
    }
    for id,entries in pairs(sourceRows)do
        local sum=0
        for _,entry in ipairs(entries)do sum=sum+number(entry[2],0)end
        entries[#entries+1]={'StatsOtherResistanceSources',defenses[id].raw-sum}
        defenses[id].sourceContributions=entries
    end

    b.intelligence.implemented = I.RequiemMagicCost ~= nil
    local fatigueBonusPercent = b.endurance.fatigueRegenPercent
    local fatigueSnapshot = fatigueRegenSnapshot(values.endurance, bonuses)

    b.runtime = {
        movement = movement,
        defenses = defenses,
        damageTaken = damageTaken,
        regeneration = {
            fatigueBonusPercent = fatigueBonusPercent,
            fatigueBasePercentPerSecond = fatigueSnapshot.basePercentPerSecond,
            fatigueCombatPercentPerSecond = fatigueSnapshot.combatPercentPerSecond,
            resourceMultiplier = fatigueSnapshot.resourceMultiplier,
            fatiguePenaltyPercent = fatigueSnapshot.penaltyPercent,
            fatiguePenaltyMultiplier = fatigueSnapshot.penaltyMultiplier,
            skoomaPenaltyPercent = fatigueSnapshot.skoomaPenaltyPercent,
            fatiguePercentPerSecond = fatigueSnapshot.finalPercentPerSecond,
            fatiguePointsPerSecond = fatigueSnapshot.pointsPerSecond,
            fatigueMaximum = fatigueSnapshot.maximum,
            fatigueRunRegenPenaltyPercent = fatigueSnapshot.runRegenPenaltyPercent,
            fatigueRunExhaustionPerSecond = fatigueSnapshot.runExhaustionPerSecond,
        },
        pureBonuses = bonuses,
        maxResources = {
            health = math.max(0.0, number(Actor.stats.dynamic.health(self).base, 0.0) + number(Actor.stats.dynamic.health(self).modifier, 0.0)),
            magicka = math.max(0.0, number(Actor.stats.dynamic.magicka(self).base, 0.0) + number(Actor.stats.dynamic.magicka(self).modifier, 0.0)),
            fatigue = math.max(0.0, number(Actor.stats.dynamic.fatigue(self).base, 0.0) + number(Actor.stats.dynamic.fatigue(self).modifier, 0.0)),
        },
        appliedEffects = {
            feather = applied.feather,
            burden = applied.burden,
            diseaseCommon = applied.diseaseCommon,
            diseaseBlight = applied.diseaseBlight,
            poison = applied.poison,
            magic = applied.magic,
            magicFire = applied.magicFire,
            magicFrost = applied.magicFrost,
            magicShock = applied.magicShock,
            capDiseaseCommon = applied.capDiseaseCommon,
            capDiseaseBlight = applied.capDiseaseBlight,
            capPoison = applied.capPoison,
            capMagic = applied.capMagic,
            capFire = applied.capFire,
            capFrost = applied.capFrost,
            capShock = applied.capShock,
            postMagic = applied.postMagic,
            postFire = applied.postFire,
            postFrost = applied.postFrost,
            postShock = applied.postShock,
            postPoison = applied.postPoison,
            spellAbsorptionOwned = applied.spellAbsorptionOwned,
            personalityDisposition = applied.personalityDisposition,
            bugMuskDisposition = applied.bugMuskDisposition,
        },
        ownedResourceModifier = {
            health = ownedResourceModifier.health,
            magicka = ownedResourceModifier.magicka,
            fatigue = ownedResourceModifier.fatigue,
        },
        ownedMagickaFortifyBonus = ownedMagickaFortifyBonus,
        ownedAttributeModifier = {
            strength = ownedAttributeModifier.strength,
            intelligence = ownedAttributeModifier.intelligence,
        },
        intelligenceSpellCostImplemented = I.RequiemMagicCost ~= nil,
    }
    b.runtime.resourceMaximums={}
    for _,id in ipairs({'health','magicka','fatigue'})do
        local stat=Actor.stats.dynamic[id](self)
        local owned=number(ownedResourceModifier[id],0)
        local fortify=id=='magicka'and ownedMagickaFortifyBonus or owned
        b.runtime.resourceMaximums[id]={base=number(stat.base,0),fortify=fortify,
            penalty=fortify-owned,other=number(stat.modifier,0)-owned,
            total=b.runtime.maxResources[id]}
    end
    return b
end

local function getFatigueRegeneration(expired, modeMultiplier, context)
    local endurance = getAttribute('endurance')
    local bonuses = collectBonuses()
    if expired then
        endurance = math.max(0, endurance - (expired.endurance or 0))
        bonuses.fatigueRegenerationPercent = math.max(0,
            bonuses.fatigueRegenerationPercent - (expired.fatigueRegeneration or 0))
        bonuses.fatigueRegenerationPenaltyPercent = math.max(0,
            bonuses.fatigueRegenerationPenaltyPercent - (expired.fatigueRegenerationPenalty or 0))
    end
    return fatigueRegenSnapshot(endurance, bonuses, self.type == types.Creature, modeMultiplier, context)
end

local function updateDerived(elapsed)
    if not actorRelevant() then
        return
    end
    suppressNativeReflect()
    suppressDaedraNormalWeaponResistance()
    applyEquippedArtifactResistances()
    if self.type == types.Creature then
        -- Share independently capped Magic/Element layers with PLAYER/NPC,
        -- without assigning humanoid derived attributes, resources, perks or
        -- cost modifiers to creatures.
        local magic=capResistance(EFFECT.ResistMagicka, EFFECT.WeaknessToMagicka,
            'capMagic', 'postMagic', capCfg.magicResistancePercent or 90.0)
        local defenses={fire=capResistance(EFFECT.ResistFire, EFFECT.WeaknessToFire,
            'capFire', 'postFire', capCfg.elementalResistancePercent or 90.0),
        frost=capResistance(EFFECT.ResistFrost, EFFECT.WeaknessToFrost,
            'capFrost', 'postFrost', capCfg.elementalResistancePercent or 90.0),
        shock=capResistance(EFFECT.ResistShock, EFFECT.WeaknessToShock,
            'capShock', 'postShock', capCfg.elementalResistancePercent or 90.0)}
        applyMagicElementalResistance(magic,defenses)
        applyPooledSpellAbsorption()
        if actorRules.isEligible(self) then
            -- Bipeds may wear ordinary/crafted equipment. Reuse the same owned
            -- pure-resource modifiers, but retain their native base attributes,
            -- carrying formula and Fatigue regeneration when no bonus exists.
            local bonuses=pure.get(self)
            applyPureMaximumResources(bonuses)
            applyCarryReplacement(getAttribute('strength'),bonuses)
            applyFatigueRegenCorrection(getAttribute('endurance'),bonuses,elapsed,true)
        end
        return
    end
    applyMysticismSources()
    applyDestructionResistanceSources()

    applyAlchemyMutationAttributes()
    local values = getAttributes()
    local npcStats = I.RequiemNpcStats
    if npcStats then npcStats.reconcileResources(values) end
    local bonuses = collectBonuses()
    local maxResources = applyPureMaximumResources(bonuses)
    local targetCapacity, carryCorrection, armorWeightReduction = applyCarryReplacement(values.strength, bonuses)
    local disease, poison, magic, rawMagic, defenses, damageTaken = applyResistances(values.endurance, values.willpower, bonuses)
    local nativeFatigueRate, targetFatigueRate, fatigueCorrection =
        applyFatigueRegenCorrection(values.endurance, bonuses, elapsed)

    printSpellCostCapabilityStatus(values.intelligence)
    logBreakdownIfChanged(values, {
        targetCapacity = targetCapacity,
        carryCorrection = carryCorrection,
        armorWeightReduction = armorWeightReduction,
        disease = disease,
        poison = poison,
        magic = magic,
        totalMagic = rawMagic,
        defenses = defenses,
        damageTaken = damageTaken,
        maxResources = maxResources,
        nativeFatigueRate = nativeFatigueRate,
        targetFatigueRate = targetFatigueRate,
        fatigueCorrection = fatigueCorrection,
    })
end

local function onUpdate(dt)
    dt = math.max(0.0, number(dt, 0.0))

    accumulatedDt = accumulatedDt + dt
    if accumulatedDt < UPDATE_INTERVAL then
        return
    end

    local elapsed = accumulatedDt
    accumulatedDt = 0.0
    updateDerived(elapsed)
end

local function onSave()
    return {
        applied = applied,
        ownedResourceModifier = ownedResourceModifier,
        ownedMagickaFortifyBonus = ownedMagickaFortifyBonus,
        ownedAttributeModifier = ownedAttributeModifier,
    }
end

local function onLoad(data)
    artifactRecordId,artifactEnchantment,artifactResistance=nil,nil,nil
    if type(data) == 'table' then
        ownedMagickaFortifyBonus = number(data.ownedMagickaFortifyBonus, 0.0)
    end
    if type(data) == 'table' and type(data.applied) == 'table' then
        for key, value in pairs(applied) do
            if data.applied[key] ~= nil then
                applied[key] = number(data.applied[key], value)
            end
        end
    end
    if type(data) == 'table' and type(data.ownedResourceModifier) == 'table' then
        for key, value in pairs(ownedResourceModifier) do
            if data.ownedResourceModifier[key] ~= nil then
                ownedResourceModifier[key] = number(data.ownedResourceModifier[key], value)
            end
        end
    end
    if type(data) == 'table' and type(data.ownedAttributeModifier) == 'table' then
        for key, value in pairs(ownedAttributeModifier) do
            if data.ownedAttributeModifier[key] ~= nil then
                ownedAttributeModifier[key] = number(data.ownedAttributeModifier[key], value)
            end
        end
    end
end

return {
    interfaceName = 'RequiemDerivedAttributes',
    interface = {
        version = 4,
        getPresentationOffsets = getPresentationOffsets,
        getBreakdown = getCurrentBreakdown,
        getFatigueRegeneration = getFatigueRegeneration,
        getOrdinaryElementalResistance = getOrdinaryElementalResistance,
        getMovementControlScale = function() return 1.0 end, -- legacy interface shim
        intelligenceSpellCostImplemented = true,
    },
    engineHandlers = {
        onUpdate = onUpdate,
        onSave = onSave,
        onLoad = onLoad,
    },
    eventHandlers = {
        RequiemPlayerDispositionSnapshot = function(data)
            if self.type ~= types.NPC or type(data) ~= 'table' or data.version ~= 2 then return end
            local bonus = tonumber(data.bonus)
            local muskBonus = tonumber(data.bugMuskBonus)
            if not bonus or bonus ~= bonus or bonus < 0 or bonus == math.huge
                or bonus ~= math.floor(bonus) then return end
            if not muskBonus or muskBonus ~= muskBonus or muskBonus < 0 or muskBonus == math.huge
                or muskBonus ~= math.floor(muskBonus) then return end
            -- This is an additive native aggregate term, not a spell or a
            -- base-disposition edit. Quest changes and real Charm stay independent.
            modifyEffectTo('personalityDisposition', EFFECT.Charm, bonus, true)
            modifyEffectTo('bugMuskDisposition', EFFECT.Charm, muskBonus, true)
        end,
    },
}
