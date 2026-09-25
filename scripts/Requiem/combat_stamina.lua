---@omw-context local
-- Morrowind Requiem v0.96z75a
-- Skyrim-style Normal Attack / Power Attack stamina layer.
--
-- MELEE:
--   tap/short hold -> NORMAL
--   hold >= configured threshold -> POWER
--
-- OpenMW still performs the native attack internally. At release we refund the
-- engine's continuous melee Fatigue formula, then charge exactly one discrete
-- Requiem cost. This keeps vanilla animations, AI and hit detection intact while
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

local function racialStaminaCostMultiplier()
    -- Martial Endurance applies to weapon attacks only. Hand-to-Hand remains
    -- unchanged; blocking is handled independently in guard.lua.
    if not attackProfile or attackProfile.weapon ~= true then return 1.0 end
    local reduction = math.max(0.0, math.min(100.0, tonumber((pure.get(self) or {}).staminaCostReductionPercent) or 0.0))
    return 1.0 - reduction / 100.0
end

local function intoxicationStaminaCostMultiplier()
    local alcohol = I.RequiemAlcohol
    if not alcohol or type(alcohol.getState) ~= 'function' then return 1.0 end
    local ok, state = pcall(alcohol.getState)
    if not ok or type(state) ~= 'table' then return 1.0 end
    return math.max(1.0, number(state.attackBlockStaminaCostMultiplier, 1.0))
end

local function spendFatigue(amount)
    amount = math.max(0.0, number(amount, 0.0))
        * racialStaminaCostMultiplier()
        * intoxicationStaminaCostMultiplier()
    if amount <= EPSILON then return 0.0 end
    local fatigue = getFatigue()
    if not fatigue then return 0.0 end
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

local function makeAttackProfile()
    local weaponItem, record = getRightHandWeapon()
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

    -- ranged_handling.lua changes SHOOT playback speed. Mirror that multiplier
    -- here so draw cost reaches 100% and hold drain begins at the same visual
    -- point for Light and Heavy bows.
    local handling = (balance.combat or {}).rangedHandling or {}
    local byKind = (handling.animationSpeedMultiplier or {})[profile.rangedKind or ''] or {}
    local speed = profile.rangedClass and byKind[profile.rangedClass] or nil
    if speed == nil then speed = byKind.default end
    speed = math.max(0.05, number(speed, 1.0))
    speed = speed * math.max(0.05, 1.0 + math.max(0.0, number((pure.get(self) or {}).attackSpeedPercent, 0.0)) / 100.0)

    -- Quick Shot speeds the same start -> max-attack bow phase by 50%.
    -- Mirror it here so draw Fatigue still reaches 100% exactly when the bow
    -- becomes visually fully drawn and hold drain starts immediately after.
    local status = marksmanStatus()
    if status and status.quickShot == true then
        local perkCfg = (((balance.perks or {}).marksman or {}).quickShot or {})
        speed = speed * math.max(0.05, number(perkCfg.bowDrawSpeedMultiplier, 1.50))
    end

    return baseSeconds / speed
end

local function beginAttack()
    attackProfile = makeAttackProfile()
    attackElapsed = 0.0
    attackAccumulatedCost = 0.0
    rangedDrawCost = 0.0
    rangedHoldCost = 0.0
    local fatigue = getFatigue()
    attackStartingFatigue = fatigue and number(fatigue.current, 0.0) or nil

    -- Ranged keeps v0.48 additive behavior.
    if attackProfile.ranged then
        local mult = rangedSkillMultiplier(attackProfile.skill)
            * rangedClassFatigueMultiplier(attackProfile)
        local paidBase = spendFatigue(
            math.max(0.0, number(cfg.rangedExtraBaseCost, 2.0)) * mult
        )
        attackAccumulatedCost = attackAccumulatedCost + paidBase
        rangedDrawCost = rangedDrawCost + paidBase
        if attackProfile.fixedDraw and attackProfile.weight > 0.0 then
            local paidWeight = spendFatigue(
                attackProfile.weight
                * math.max(0.0, number(cfg.rangedWeaponWeightCostAtFullDraw, 0.35))
                * mult
            )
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

    local fullDrawSeconds = rangedFullDrawSeconds(attackProfile)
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

    local fullDrawSeconds = rangedFullDrawSeconds(attackProfile)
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

local function calculateNativeMeleeCost(strength)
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
    if attackProfile and attackProfile.weight > 0.0 then
        native = native
            + attackProfile.weight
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
    if attackElapsed >= threshold then return 'POWER' end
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

local function calculateDiscreteMeleeCost(mode)
    local weight = attackProfile and attackProfile.weight or 0.0
    local skill = attackProfile and attackProfile.skill or 100.0
    local skillId = attackProfile and attackProfile.skillId or 'unknown'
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
            local full = rangedFullDrawSeconds(attackProfile)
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

    activeAttack = false
    attackElapsed = 0.0
    attackAccumulatedCost = 0.0
    rangedDrawCost = 0.0
    rangedHoldCost = 0.0
    attackStartingFatigue = nil
    attackProfile = nil
end

local function shouldTrackAttack()
    if cfg.enabled == false or core.isWorldPaused() then return false end
    if not self.controls then return false end
    if Actor.getStance(self) ~= Actor.STANCE.Weapon then return false end
    return self.controls.use ~= self.ATTACK_TYPE.NoAttack
end

local function onUpdate(dt)
    dt = math.max(0.0, number(dt, 0.0))
    local attacking = shouldTrackAttack()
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

local function onLoad()
    activeAttack = false
    attackElapsed = 0.0
    attackAccumulatedCost = 0.0
    rangedDrawCost = 0.0
    rangedHoldCost = 0.0
    attackStartingFatigue = nil
    attackProfile = nil
end

return {
    engineHandlers = {
        onUpdate = onUpdate,
        onLoad = onLoad,
    },
}
