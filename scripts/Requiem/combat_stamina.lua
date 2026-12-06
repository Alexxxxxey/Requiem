---@omw-context local
-- Morrowind Requiem v0.96z75a
-- Skyrim-style Normal Attack / Power Attack stamina layer.
--
-- PLAYER / native-fallback MELEE:
--   tap/short hold -> NORMAL
--   hold >= configured threshold -> POWER
--
-- Owned NPC melee instead freezes mode/price on animation release and settles
-- the total against the actual native fee at Hit (including misses). Interrupted
-- commits pay once; no controls timer reclassifies or charges these attacks.
--
-- On the remaining input-driven route, at release we refund the
-- engine's continuous melee Fatigue formula, then charge exactly one discrete
-- Requiem cost. This keeps that route's native animation/AI/contact while
-- removing Morrowind's continuous swing-strength stamina economy.
--
-- RANGED keeps the additive draw-cost behavior; bows are intentionally
-- not converted into Skyrim melee power attacks.
--
-- Raw weapon skills do not alter attack Fatigue by themselves. Skill-scaling
-- is unlocked by explicit perks: One-/Two-Handed Mastery reduces NORMAL melee
-- attack Fatigue with skill, while Ranged Combat Training reduces ranged Fatigue.
-- No matching perk = no skill-based cost reduction.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')
local nativeKnockout = require('scripts.Requiem.native_knockout')
local equipmentStats = require('scripts.Requiem.equipment_stats')
local armorWeightModel = require('scripts.Requiem.armor_weight')
local marksmanWeaponClass = require('scripts.Requiem.marksman_weapon_class')
local pure = require('scripts.Requiem.pure_bonuses')

local Actor = types.Actor
local NPC = types.NPC
local Player = types.Player
local Weapon = types.Weapon

local cfg = balance.combat.attackStamina or {}
local modeCfg = balance.combat.attackModes or {}
local DEBUG = cfg.debugLogging ~= false
local EPSILON = 0.0001

local activeAttack = false
local attackElapsed = 0.0
local attackAccumulatedCost = 0.0
local rangedDrawCost = 0.0
local rangedHoldCost = 0.0
local attackStartingFatigue = nil
local attackProfile = nil
local attackFullDrawSeconds = nil

local SKILL_BY_WEAPON_TYPE = {
    [Weapon.TYPE.ShortBladeOneHand] = 'onehanded',
    [Weapon.TYPE.LongBladeOneHand] = 'onehanded',
    [Weapon.TYPE.LongBladeTwoHand] = 'twohanded',
    [Weapon.TYPE.AxeOneHand] = 'onehanded',
    [Weapon.TYPE.AxeTwoHand] = 'twohanded',
    [Weapon.TYPE.BluntOneHand] = 'onehanded',
    [Weapon.TYPE.BluntTwoClose] = 'twohanded',
    [Weapon.TYPE.BluntTwoWide] = 'twohanded',
    [Weapon.TYPE.SpearTwoWide] = 'twohanded',
    [Weapon.TYPE.MarksmanBow] = 'marksman',
    [Weapon.TYPE.MarksmanCrossbow] = 'marksman',
    [Weapon.TYPE.MarksmanThrown] = 'marksman',
}

local WEAPON_NAME = {
    [Weapon.TYPE.ShortBladeOneHand] = 'ShortBlade1H',
    [Weapon.TYPE.LongBladeOneHand] = 'LongBlade1H',
    [Weapon.TYPE.LongBladeTwoHand] = 'LongBlade2H',
    [Weapon.TYPE.AxeOneHand] = 'Axe1H',
    [Weapon.TYPE.AxeTwoHand] = 'Axe2H',
    [Weapon.TYPE.BluntOneHand] = 'Blunt1H',
    [Weapon.TYPE.BluntTwoClose] = 'Blunt2HClose',
    [Weapon.TYPE.BluntTwoWide] = 'Blunt2HWide',
    [Weapon.TYPE.SpearTwoWide] = 'Spear',
    [Weapon.TYPE.MarksmanBow] = 'Bow',
    [Weapon.TYPE.MarksmanCrossbow] = 'Crossbow',
    [Weapon.TYPE.MarksmanThrown] = 'Thrown',
}

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then
        return fallback or 0.0
    end
    return value
end

local function clamp(value, low, high)
    value = number(value, 0.0)
    return math.max(low, math.min(high, value))
end

local function curve(points, x, fallback)
    if type(points) ~= 'table' or #points == 0 then
        return fallback or 1.0
    end
    if #points == 1 then
        return number(points[1][2], fallback or 1.0)
    end
    x = number(x, 0.0)
    if x <= number(points[1][1], 0.0) then
        return number(points[1][2], fallback or 1.0)
    end
    for i = 1, #points - 1 do
        local a = points[i]
        local b = points[i + 1]
        local ax = number(a[1], 0.0)
        local ay = number(a[2], fallback or 1.0)
        local bx = number(b[1], ax)
        local by = number(b[2], ay)
        if x <= bx then
            if math.abs(bx - ax) <= EPSILON then
                return by
            end
            local t = (x - ax) / (bx - ax)
            return ay + (by - ay) * t
        end
    end
    return number(points[#points][2], fallback or 1.0)
end

local function dynamicMaximum(stat)
    if not stat then return 0.0 end
    return math.max(0.0, number(stat.base, 0.0) + number(stat.modifier, 0.0))
end

local function getFatigue()
    return Actor.stats.dynamic.fatigue(self)
end

local function racialStaminaCostMultiplier(profile)
    profile = profile or attackProfile
    -- Martial Endurance applies to weapon attacks only. Hand-to-Hand remains
    -- unchanged; blocking is handled independently in guard.lua.
    if not profile or profile.weapon ~= true then return 1.0 end
    local reduction = math.max(0.0, math.min(100.0, tonumber((pure.get(self, 'staminaCostReductionPercent') or {}).staminaCostReductionPercent) or 0.0))
    return 1.0 - reduction / 100.0
end

local function intoxicationStaminaCostMultiplier()
    local alcohol = I.RequiemAlcohol
    if not alcohol or type(alcohol.getState) ~= 'function' then return 1.0 end
    local ok, state = pcall(alcohol.getState)
    if not ok or type(state) ~= 'table' then return 1.0 end
    return math.max(1.0, number(state.attackBlockStaminaCostMultiplier, 1.0))
end

local function spendFatigue(amount, profile, quoted)
    amount = math.max(0.0, number(amount, 0.0))
        * (quoted and 1 or racialStaminaCostMultiplier(profile) * intoxicationStaminaCostMultiplier())
    if amount <= EPSILON then return 0.0 end
    local fatigue = getFatigue()
    if not fatigue then return 0.0 end
    if nativeKnockout.isActive() then
        if number(fatigue.current, 0.0) < 0.0 then return 0.0 end
        local before = nativeKnockout.virtualCurrent()
        if before == nil then return 0.0 end
        local paid = math.min(math.max(0.0, before), amount)
        if not nativeKnockout.setVirtualCurrent(math.max(0.0, before - amount)) then return 0.0 end
        return paid
    end
    local before = number(fatigue.current, 0.0)
    local paid = math.min(math.max(0.0, before), amount)
    fatigue.current = math.max(0.0, before - amount)
    return paid
end

local function refundFatigue(amount)
    amount = math.max(0.0, number(amount, 0.0))
    if amount <= EPSILON then return 0.0 end
    local fatigue = getFatigue()
    if not fatigue then return 0.0 end
    if nativeKnockout.isActive() then
        local before = nativeKnockout.virtualCurrent()
        if before == nil then return 0.0 end
        local after = math.min(dynamicMaximum(fatigue), before + amount)
        if not nativeKnockout.setVirtualCurrent(after) then return 0.0 end
        return math.max(0.0, after - before)
    end
    local before = number(fatigue.current, 0.0)
    local maximum = dynamicMaximum(fatigue)
    local after = math.min(maximum, before + amount)
    fatigue.current = after
    return math.max(0.0, after - before)
end

local function getSkill(skillId)
    if not skillId then return 100.0 end
    if I.RequiemLeveling and type(I.RequiemLeveling.getSkillBase) == 'function' then
        local okVirtual, value = pcall(I.RequiemLeveling.getSkillBase, skillId)
        if okVirtual and tonumber(value) then return math.max(0.0, tonumber(value)) end
    end
    if not NPC.objectIsInstance(self) then return 100.0 end
    local getter = NPC.stats and NPC.stats.skills and NPC.stats.skills[skillId]
    if not getter then return 100.0 end
    local ok, stat = pcall(getter, self)
    if not ok or not stat then return 100.0 end
    return math.max(0.0, number(stat.modified, number(stat.base, 0.0)))
end

local function getRightHandWeapon()
    local ok, item = pcall(Actor.getEquipment, self, Actor.EQUIPMENT_SLOT.CarriedRight)
    if not ok or not item then return nil, nil end
    local okWeapon, isWeapon = pcall(Weapon.objectIsInstance, item)
    if not okWeapon or not isWeapon then return nil, nil end
    local okRecord, record = pcall(Weapon.record, item)
    if not okRecord then return nil, nil end
    return item, record
end

local function isRangedType(t)
    return t == Weapon.TYPE.MarksmanBow
        or t == Weapon.TYPE.MarksmanCrossbow
        or t == Weapon.TYPE.MarksmanThrown
end

local function makeAttackProfile(source)
    local weaponItem, record
    if source then
        record=Weapon.record(source)
        weaponItem=source
    else weaponItem,record=getRightHandWeapon() end
    if not record then
        local skill = getSkill('handtohand')
        return {
            name = 'HandToHand', skillId = 'handtohand', skill = skill,
            weight = 0.0, ranged = false, fixedDraw = false, weapon = false,
        }
    end

    local skillId = SKILL_BY_WEAPON_TYPE[record.type]
    local fixed = false
    if record.type == Weapon.TYPE.MarksmanCrossbow then
        fixed = cfg.fixedDrawWeaponTypes and cfg.fixedDrawWeaponTypes.crossbow == true
    elseif record.type == Weapon.TYPE.MarksmanThrown then
        fixed = cfg.fixedDrawWeaponTypes and cfg.fixedDrawWeaponTypes.thrown == true
    end

    local rangedClass = nil
    local rangedKind = nil
    if record.type == Weapon.TYPE.MarksmanBow then
        rangedClass = select(1, marksmanWeaponClass.classify(weaponItem or record))
        rangedKind = 'bow'
    elseif record.type == Weapon.TYPE.MarksmanCrossbow then
        rangedClass = select(1, marksmanWeaponClass.classify(weaponItem or record))
        rangedKind = 'crossbow'
    elseif record.type == Weapon.TYPE.MarksmanThrown then
        rangedKind = 'thrown'
    end

    return {
        name = WEAPON_NAME[record.type] or tostring(record.type),
        skillId = skillId or 'unknown',
        skill = getSkill(skillId),
        weight = math.max(0.0, number(equipmentStats.getLogicalWeight(weaponItem or record), record.weight or 0.0)),
        ranged = isRangedType(record.type),
        fixedDraw = fixed,
        weapon = true,
        rangedClass = rangedClass,
        rangedKind = rangedKind,
    }
end

local function normalSkillMultiplier(skill, skillId)
    if self.type ~= Player then return 1.0 end
    local perks = I.RequiemPerks
    if not perks or type(perks.normalAttackSkillFatigueMultiplier) ~= 'function' then
        return 1.0
    end
    local ok, mult = pcall(perks.normalAttackSkillFatigueMultiplier, skillId, skill)
    if not ok then return 1.0 end
    return math.max(0.0, number(mult, 1.0))
end

local function powerSkillMultiplier(_skill)
    return 1.0
end

local function marksmanStatus()
    local actorMarksman = I.RequiemMarksmanActor
    if not actorMarksman or type(actorMarksman.getStatus) ~= 'function' then return nil end
    local ok, status = pcall(actorMarksman.getStatus)
    if not ok or type(status) ~= 'table' then return nil end
    return status
end

local function rangedSkillMultiplier(_skill)
    local status = marksmanStatus()
    if not status or status.rangedCombatTraining ~= true then return 1.0 end
    return math.max(0.0, number(status.rangedFatigueMultiplier, 1.0))
end


local function rangedClassFatigueMultiplier(profile)
    if not profile or not profile.ranged then return 1.0 end
    local handling = (balance.combat or {}).rangedHandling or {}
    local byKind = (handling.fatigueMultiplier or {})[profile.rangedKind or ''] or {}
    local value
    if profile.rangedClass then value = byKind[profile.rangedClass] end
    if value == nil then value = byKind.default end
    return math.max(0.0, number(value, 1.0))
end

local function rangedFullDrawSeconds(profile)
    local baseSeconds = math.max(0.05, number(cfg.rangedFullDrawSeconds, 0.80))
    if not profile or profile.rangedKind ~= 'bow' then return baseSeconds end

    -- Mirror ranged_handling.lua's draw factors against the configured reference
    -- duration. This remains an input timer, not an engine animation clock.
    local handling = (balance.combat or {}).rangedHandling or {}
    if handling.enabled == false then return baseSeconds end
    local byKind = (handling.animationSpeedMultiplier or {})[profile.rangedKind or ''] or {}
    local speed = profile.rangedClass and byKind[profile.rangedClass] or nil
    if speed == nil then speed = byKind.default end
    speed = math.max(0.05, number(speed, 1.0))
    local bonuses = pure.get(self, 'attackSpeedPercent', 'attackSlowMultiplier', 'bowDrawSpeedPercent') or {}
    speed = speed * math.max(0.05, 1.0 + math.max(0.0, number(bonuses.attackSpeedPercent, 0.0)) / 100.0)
    speed = math.max(0.05, speed * (bonuses.attackSlowMultiplier or 1))
    speed = speed * math.max(0.05,1.0+math.max(0.0,number(bonuses.bowDrawSpeedPercent,0))/100.0)

    -- Quick Shot speeds the same start -> max-attack bow phase by 50%.
    local status = marksmanStatus()
    if status and status.quickShot == true then
        local perkCfg = (((balance.perks or {}).marksman or {}).quickShot or {})
        speed = speed * math.max(0.05, number(perkCfg.bowDrawSpeedMultiplier, 1.50))
    end

    return baseSeconds / speed
end

local function rangedInitialCosts(profile)
    local mult=rangedSkillMultiplier(profile.skill)*rangedClassFatigueMultiplier(profile)
    return math.max(0,number(cfg.rangedExtraBaseCost,2))*mult,
        profile.fixedDraw and profile.weight>0
            and profile.weight*math.max(0,number(cfg.rangedWeaponWeightCostAtFullDraw,.35))*mult or 0
end

local function beginAttack()
    attackProfile = makeAttackProfile()
    -- Playback speed is fixed when the draw animation phase starts. Keep this
    -- attack's payment window fixed too when an effect expires during the draw.
    attackFullDrawSeconds = rangedFullDrawSeconds(attackProfile)
    attackElapsed = 0.0
    attackAccumulatedCost = 0.0
    rangedDrawCost = 0.0
    rangedHoldCost = 0.0
    local fatigue = getFatigue()
    attackStartingFatigue = fatigue and number(fatigue.current, 0.0) or nil

    -- Ranged keeps v0.48 additive behavior.
    if attackProfile.ranged then
        local baseCost,weightCost=rangedInitialCosts(attackProfile)
        local paidBase = spendFatigue(baseCost)
        attackAccumulatedCost = attackAccumulatedCost + paidBase
        rangedDrawCost = rangedDrawCost + paidBase
        if weightCost>0 then
            local paidWeight = spendFatigue(weightCost)
            attackAccumulatedCost = attackAccumulatedCost + paidWeight
            rangedDrawCost = rangedDrawCost + paidWeight
        end
    end
end

local function updateRangedDrawCost(dt)
    if not attackProfile or not attackProfile.ranged
        or attackProfile.fixedDraw or attackProfile.weight <= 0.0
    then
        return
    end

    local fullDrawSeconds = attackFullDrawSeconds
    local oldElapsed = math.min(attackElapsed, fullDrawSeconds)
    local newElapsed = math.min(attackElapsed + dt, fullDrawSeconds)
    if newElapsed <= oldElapsed + EPSILON then return end

    local fullWeightCost = attackProfile.weight
        * math.max(0.0, number(cfg.rangedWeaponWeightCostAtFullDraw, 0.35))
        * rangedSkillMultiplier(attackProfile.skill)
        * rangedClassFatigueMultiplier(attackProfile)
    local paid = spendFatigue(fullWeightCost * ((newElapsed - oldElapsed) / fullDrawSeconds))
    attackAccumulatedCost = attackAccumulatedCost + paid
    rangedDrawCost = rangedDrawCost + paid
end

local function updateRangedHoldCost(dt)
    -- A fully drawn bow still requires muscular tension. Crossbows are excluded:
    -- their mechanism holds the string after loading, so waiting does not drain
    -- additional Fatigue. The hold drain starts only after the normal full-draw
    -- window has completed and uses the same Light/Heavy + Marksman efficiency
    -- multipliers as the draw cost.
    if not attackProfile
        or attackProfile.rangedKind ~= 'bow'
        or attackProfile.fixedDraw
    then
        return
    end

    local fullDrawSeconds = attackFullDrawSeconds
    local oldElapsed = attackElapsed
    local newElapsed = attackElapsed + dt
    if newElapsed <= fullDrawSeconds + EPSILON then return end

    local holdSeconds = newElapsed - math.max(oldElapsed, fullDrawSeconds)
    if holdSeconds <= EPSILON then return end

    local mult = rangedSkillMultiplier(attackProfile.skill)
        * rangedClassFatigueMultiplier(attackProfile)
    local perSecond = math.max(0.0, number(cfg.rangedBowHoldFatiguePerSecond, 4.0))
    local paid = spendFatigue(perSecond * mult * holdSeconds)
    attackAccumulatedCost = attackAccumulatedCost + paid
    rangedHoldCost = rangedHoldCost + paid
end

local function getNativeMeleeStrengthEstimate()
    local full = math.max(0.05, number(modeCfg.nativeFullChargeSeconds, 0.80))
    return clamp(attackElapsed / full, 0.0, 1.0)
end

local function calculateNativeMeleeCost(strength, profile)
    profile=profile or attackProfile
    local encumbrance = 0.0
    local capacity = 0.0
    pcall(function() encumbrance = number(Actor.getEncumbrance(self), 0.0) end)
    pcall(function() capacity = number(Actor.getCapacity(self), 0.0) end)
    local normalizedEncumbrance = 0.0
    if capacity > EPSILON then
        normalizedEncumbrance = clamp(encumbrance / capacity, 0.0, 1.0)
    end

    local native = number(core.getGMST('fFatigueAttackBase'), 0.0)
        + normalizedEncumbrance * number(core.getGMST('fFatigueAttackMult'), 0.0)
    if profile and profile.weight > 0.0 then
        native = native
            + profile.weight
            * clamp(strength, 0.0, 1.0)
            * number(core.getGMST('fWeaponFatigueMult'), 0.0)
    end
    return math.max(0.0, native), normalizedEncumbrance
end

local function getMeleeMode()
    -- v0.81a: AttackTempo is authoritative for player melee mode. Auto-release
    -- happens in attack_tempo.lua earlier in the local-script update order; its
    -- timer may already have crossed the effective (speed-scaled) Power
    -- threshold while this script's independent timer is still a frame behind.
    -- Reclassifying here caused real Power Attacks to pay NORMAL stamina cost.
    if self.type == Player then
        local tempo = I.RequiemAttackTempo
        if tempo and type(tempo.getCurrentMeleeMode) == 'function' then
            local ok, mode = pcall(tempo.getCurrentMeleeMode)
            if ok and (mode == 'POWER' or mode == 'NORMAL') then
                return mode
            end
        end
    end

    local threshold = math.max(0.05, number(modeCfg.powerHoldSeconds, 0.35))
    if attackElapsed >= threshold and not ((self.type==NPC or self.type==Player) and Actor.isSwimming(self)) then return 'POWER' end
    return 'NORMAL'
end

local function perkAttackStaminaMultiplier(skillId, mode)
    if self.type ~= Player then return 1.0 end
    local perks = I.RequiemPerks
    if not perks or type(perks.attackStaminaMultiplier) ~= 'function' then
        return 1.0
    end
    local ok, mult = pcall(perks.attackStaminaMultiplier, skillId, mode)
    if not ok then return 1.0 end
    return math.max(0.0, number(mult, 1.0))
end

local function perkWeaponWeightFatigueMultiplier(skillId)
    if self.type ~= Player then return 1.0 end
    local perks = I.RequiemPerks
    if not perks or type(perks.weaponWeightFatigueMultiplier) ~= 'function' then
        return 1.0
    end
    local ok, mult = pcall(perks.weaponWeightFatigueMultiplier, skillId)
    if not ok then return 1.0 end
    return math.max(0.0, number(mult, 1.0))
end

local function armorPowerAttackPenaltyMultiplier(mode)
    if mode ~= 'POWER' or self.type ~= Player then return 1.0, 0.0 end
    local perks = I.RequiemPerks
    if perks and type(perks.isActive) == 'function' then
        local ok, trained = pcall(perks.isActive, 'requiem.armor.combat_training')
        if ok and trained == true then return 1.0, 0.0 end
    end

    local ok, totals = pcall(armorWeightModel.getEquippedClassTotals, self)
    if not ok or type(totals) ~= 'table' then return 1.0, 0.0 end
    local medium = totals.mediumarmor or {}
    local heavy = totals.heavyarmor or {}
    local count = (tonumber(medium.count) or 0) + (tonumber(heavy.count) or 0)
    if count <= 0 then return 1.0, 0.0 end

    local weight = math.max(0.0, tonumber(medium.effectiveWeight) or 0.0)
        + math.max(0.0, tonumber(heavy.effectiveWeight) or 0.0)
    local armorCfg = (((balance.perks or {}).armor or {}).combatTraining or {})
    local reference = math.max(1.0, tonumber(armorCfg.powerAttackPenaltyReferenceMass) or 100.0)
    return 1.0 + weight / reference, weight
end

local function calculateDiscreteMeleeCost(mode, profile)
    profile = profile or attackProfile
    local weight = profile and profile.weight or 0.0
    local skill = profile and profile.skill or 100.0
    local skillId = profile and profile.skillId or 'unknown'
    local skillMult
    local weightMult = perkWeaponWeightFatigueMultiplier(skillId)
    if mode == 'POWER' then
        skillMult = powerSkillMultiplier(skill)
        local baseCost = math.max(0.0, number(cfg.powerBaseCost, 6.0))
        local weightCost = weight
            * math.max(0.0, number(cfg.powerWeaponWeightCost, 0.25))
            * weightMult
        local raw = baseCost + weightCost
        local perkMult = perkAttackStaminaMultiplier(skillId, mode)
        local armorPowerMult = armorPowerAttackPenaltyMultiplier(mode)
        return raw * skillMult * perkMult * armorPowerMult, skillMult, perkMult * armorPowerMult, weightMult
    end
    skillMult = normalSkillMultiplier(skill, skillId)
    local baseCost = math.max(0.0, number(cfg.normalBaseCost, 3.5))
    local weightCost = weight
        * math.max(0.0, number(cfg.normalWeaponWeightCost, 0.02))
        * weightMult
    local raw = baseCost + weightCost
    local perkMult = perkAttackStaminaMultiplier(skillId, mode)
    return raw * skillMult * perkMult, skillMult, perkMult, weightMult
end

-- Read-only quote from the same profile/formula/multipliers used by payment.
-- AttackTempo owns admission and latches the result before native release cost.
local function canAffordPowerAttack()
    local profile = attackProfile or makeAttackProfile()
    if not profile or profile.ranged then return false, 0.0 end
    local cost = calculateDiscreteMeleeCost('POWER', profile)
    cost = math.max(0.0, cost)
        * racialStaminaCostMultiplier(profile) * intoxicationStaminaCostMultiplier()
    local fatigue = getFatigue()
    if not fatigue or nativeKnockout.isActive() then return false, cost end
    return number(fatigue.current, 0.0) >= cost, cost
end

local function clearAttack()
    activeAttack,attackProfile,attackFullDrawSeconds,attackStartingFatigue=false,nil,nil,nil
    attackElapsed,attackAccumulatedCost,rangedDrawCost,rangedHoldCost=0,0,0,0
end

local function finishAttack()
    if not attackProfile then
        activeAttack = false
        return
    end

    if attackProfile.ranged then
        if DEBUG then
            local fatigue = getFatigue()
            local after = fatigue and number(fatigue.current, 0.0) or 0.0
            local maximum = fatigue and dynamicMaximum(fatigue) or 0.0
            local full = attackFullDrawSeconds
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:AttackStamina] RANGED actor=%s | %s | class=%s handling x%.2f | SkillDiag(%s) %.1f training x%.2f | total x%.2f | Draw %.2f | DrawCost %.2f | HoldCost %.2f | Extra %.2f | Fatigue %.2f -> %.2f / %.2f',
                tostring(self), attackProfile.name, tostring(attackProfile.rangedClass or '-'),
                rangedClassFatigueMultiplier(attackProfile),
                attackProfile.skillId, attackProfile.skill,
                rangedSkillMultiplier(attackProfile.skill),
                rangedClassFatigueMultiplier(attackProfile) * rangedSkillMultiplier(attackProfile.skill),
                clamp(attackElapsed / full, 0.0, 1.0), rangedDrawCost, rangedHoldCost, attackAccumulatedCost,
                number(attackStartingFatigue, after), after, maximum
            )) end
        end
    else
        local fatigue = getFatigue()
        local afterNative = fatigue and number(fatigue.current, 0.0) or 0.0
        local strengthEstimate = getNativeMeleeStrengthEstimate()
        local nativeCost, encRatio = calculateNativeMeleeCost(strengthEstimate)
        local refunded = 0.0
        if cfg.refundNativeMeleeCost ~= false then
            refunded = refundFatigue(nativeCost)
        end

        local mode = getMeleeMode()
        local ownCost, skillMult, perkMult, weightMult = calculateDiscreteMeleeCost(mode)
        local paid = spendFatigue(ownCost)
        local finalFatigue = fatigue and number(fatigue.current, 0.0) or 0.0
        local maximum = fatigue and dynamicMaximum(fatigue) or 0.0

        if DEBUG and self.type == Player then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:AttackStamina] %s | %s | Held %.3fs | NativeStrength~%.2f | WeaponWeight %.1f x%.2f | SkillDiag(%s) %.1f base x%.2f | PowerEffect x%.2f | Native %.2f refunded %.2f (enc %.0f%%) | Requiem cost %.2f paid %.2f | Fatigue start %.2f -> native %.2f -> final %.2f / %.2f',
                mode, attackProfile.name, attackElapsed, strengthEstimate,
                attackProfile.weight, weightMult, attackProfile.skillId, attackProfile.skill,
                skillMult, perkMult, nativeCost, refunded, encRatio * 100.0,
                ownCost, paid, number(attackStartingFatigue, afterNative),
                afterNative, finalFatigue, maximum
            )) end
        end
    end

    clearAttack()
end

-- NPC weapon attacks are committed by the actual animation release, never by
-- controls.use's independent elapsed clock. Payment and native reconciliation
-- share a bounded, actor-local receipt; a cancelled/pre-load swing cannot pay
-- or refund a second time.
local npcPayment
local npcLoadedPayment=false
local cancelNpcMelee
local function commitNpcMelee(serial, weapon, requestedMode)
    if npcLoadedPayment then npcLoadedPayment=false;cancelNpcMelee(npcPayment.serial) end
    if not require('scripts.Requiem.bow_enchantments').ownsNpcContact(self,weapon)
        or type(serial)~='number' or serial<1 or serial%1~=0
        or (requestedMode~='POWER' and requestedMode~='NORMAL') then return nil end
    if npcPayment and serial<=npcPayment.serial then
        if serial==npcPayment.serial and weapon==npcPayment.weapon then return npcPayment.mode end
        return nil
    end
    local current=getRightHandWeapon()
    if current~=weapon or Actor.isDead(self) then return nil end
    local profile=makeAttackProfile(weapon)
    local mode=requestedMode
    local cost=calculateDiscreteMeleeCost(mode,profile)
    local finalCost=cost*racialStaminaCostMultiplier(profile)*intoxicationStaminaCostMultiplier()
    if mode=='POWER' and (nativeKnockout.isActive() or not getFatigue()
        or number(getFatigue().current,0)<finalCost) then
        mode='NORMAL';cost=calculateDiscreteMeleeCost(mode,profile)
    end
    finalCost=cost*racialStaminaCostMultiplier(profile)*intoxicationStaminaCostMultiplier()
    npcPayment={serial=serial,weapon=weapon,mode=mode,cost=finalCost}
    if DEBUG and requiemDebugEnabled() then print(string.format(
        '[Requiem:NpcMeleeStamina] RELEASE actor=%s serial=%s requested=%s mode=%s committed=%.4f',
        tostring(self),serial,requestedMode,mode,finalCost)) end
    return mode
end
local function settleNpcMelee(serial,nativeStrength)
    local row=npcPayment
    if not row or row.serial~=serial or row.settled then return end
    row.settled=true
    -- Npc::hit charges even an empty/missed victim. It uses the CURRENT native
    -- WEAP weight, not Requiem's logical construction weight, and the strength
    -- retained by C++ before we restore the released animation's visual pose.
    local _,record=getRightHandWeapon()
    local nativeCost=calculateNativeMeleeCost(nativeStrength,{weight=record and record.weight or 0})
    -- Settle the committed total at Hit. Paying in full at release and then
    -- refunding nativeCost creates free Fatigue at zero: native subtraction
    -- clamps at zero. For cost >= nativeCost this net debit is exact even when
    -- either debit exhausts the actor. Never manufacture a positive refund
    -- from a clamped-zero native balance under unusually large cost discounts.
    local credit=cfg.refundNativeMeleeCost~=false and nativeCost or 0
    local remaining=row.cost-credit
    local adjusted
    if remaining>=0 then adjusted=-spendFatigue(remaining,nil,true)
    elseif number(getFatigue().current,0)>0 then adjusted=refundFatigue(-remaining)
    else adjusted=0 end
    if DEBUG and requiemDebugEnabled() then print(string.format(
        '[Requiem:NpcMeleeStamina] HIT actor=%s serial=%s mode=%s nativeStrength=%.4f native=%.4f total=%.4f correction=%.4f',
        tostring(self),serial,row.mode,nativeStrength,nativeCost,row.cost,adjusted)) end
end
cancelNpcMelee=function(serial)
    if not npcPayment or npcPayment.serial~=serial or npcPayment.settled then return end
    npcPayment.settled=true
    spendFatigue(npcPayment.cost,nil,true)
end

local function shouldTrackAttack()
    if cfg.enabled == false or core.isWorldPaused() then return false end
    if not self.controls then return false end
    if Actor.getStance(self) ~= Actor.STANCE.Weapon then return false end
    if self.controls.use == self.ATTACK_TYPE.NoAttack then return false end
    -- The engine can accept an unequip or a stagger instead of the requested
    -- reverse. Start its stamina clock only when its actual windup begins.
    local tempo = self.type==Player and I.RequiemAttackTempo
    return not (tempo and tempo.isChopAwaitingWindup and tempo.isChopAwaitingWindup())
end

local function onUpdate(dt)
    if npcLoadedPayment then npcLoadedPayment=false;cancelNpcMelee(npcPayment.serial) end
    dt = math.max(0.0, number(dt, 0.0))
    if self.type==Player and Actor.getStance(self)==Actor.STANCE.Weapon
        and require('scripts.Requiem.physical_attack_gate').blocked(Actor,self,I.RequiemMovement) then
        clearAttack()
        return
    end
    local attacking = shouldTrackAttack()
    if not attacking and not activeAttack then return end
    if self.type==NPC and require('scripts.Requiem.bow_enchantments').ownsNpcContact(self,getRightHandWeapon()) then
        activeAttack=false;attackProfile=nil;attackElapsed=0;attackFullDrawSeconds=nil
        return
    end
    if attacking then
        if not activeAttack then
            activeAttack = true
            beginAttack()
        end
        if attackProfile and attackProfile.ranged then
            updateRangedDrawCost(dt)
            updateRangedHoldCost(dt)
        end
        attackElapsed = attackElapsed + dt
    elseif activeAttack then
        finishAttack()
    end
end

-- A custom left throw does not enter native controls.use or the native throw
-- action. Reuse this owner's exact ranged profile/costs without borrowing the
-- weapon in CarriedRight or starting a second native attack.
local offhandShots={byId={},order={}}
function offhandShots.fired(data)
    if self.type~=Player or type(data)~='table' or type(data.shotId)~='string' or data.shotId==''
        or type(data.recordId)~='string' or offhandShots.byId[data.shotId] then return end
    local record=Weapon.record(data.recordId)
    if not record or record.type~=Weapon.TYPE.MarksmanThrown then return end
    local row={shotId=data.shotId,recordId=data.recordId}
    offhandShots.byId[row.shotId]=row;offhandShots.order[#offhandShots.order+1]=row.shotId
    while #offhandShots.order>balance.combat.meleeContact.recentHitLimit do
        offhandShots.byId[table.remove(offhandShots.order,1)]=nil
    end
    if cfg.enabled~=false then
        local profile=makeAttackProfile(data.recordId)
        local baseCost,weightCost=rangedInitialCosts(profile)
        local nativeCost=calculateNativeMeleeCost(1,profile)
        row.fatiguePaid=spendFatigue(nativeCost+baseCost+weightCost,profile)
    end
end
function offhandShots.confirmed(data)
    if self.type~=Player or type(data)~='table' then return end
    local row=offhandShots.byId[data.shotId]
    if not row or row.recordId~=data.recordId or row.xp then return end
    row.xp=true -- consume before asynchronous progression or another callback
    self.object:sendEvent('Requiem_ConvertedContactSkillUse',{
        skillId='marksman',scale=1,outcome='OFFHAND_CONTACT',source='ranged',
    })
    if data.enchantmentApplied==true and I.SkillProgression then
        I.SkillProgression.skillUsed('enchant',{
            useType=I.SkillProgression.SKILL_USE_TYPES.Enchant_CastOnStrike,
        })
    end
end
function offhandShots.save()
    local rows={}
    for _,id in ipairs(offhandShots.order) do rows[#rows+1]=offhandShots.byId[id] end
    return {offhandShots=rows}
end
local function onLoad(data)
    npcPayment=type(data)=='table' and data.npcPayment or nil
    npcLoadedPayment=npcPayment~=nil and not npcPayment.settled
    activeAttack = false
    attackElapsed = 0.0
    attackAccumulatedCost = 0.0
    rangedDrawCost = 0.0
    rangedHoldCost = 0.0
    attackStartingFatigue = nil
    attackProfile = nil
    attackFullDrawSeconds = nil
    offhandShots.byId,offhandShots.order={},{}
    for _,row in ipairs(type(data)=='table' and data.offhandShots or {}) do
        if type(row)=='table' and type(row.shotId)=='string' and type(row.recordId)=='string'
            and not offhandShots.byId[row.shotId] then
            offhandShots.byId[row.shotId]=row;offhandShots.order[#offhandShots.order+1]=row.shotId
        end
    end
    while #offhandShots.order>balance.combat.meleeContact.recentHitLimit do
        offhandShots.byId[table.remove(offhandShots.order,1)]=nil
    end
end

return {
    interfaceName = 'RequiemAttackStamina',
    interface = { version = 2, canAffordPowerAttack = canAffordPowerAttack,
        commitNpcMelee=commitNpcMelee, settleNpcMelee=settleNpcMelee, cancelNpcMelee=cancelNpcMelee },
    engineHandlers = {
        onUpdate = onUpdate,
        onLoad = onLoad,
        onSave = function()
            local data=offhandShots.save()
            if npcPayment then data.npcPayment={serial=npcPayment.serial,mode=npcPayment.mode,
                cost=npcPayment.cost,settled=npcPayment.settled} end
            return data
        end,
    },
    eventHandlers={RequiemOffhandThrownFired=offhandShots.fired,
        RequiemOffhandThrownHitConfirmed=offhandShots.confirmed},
}
