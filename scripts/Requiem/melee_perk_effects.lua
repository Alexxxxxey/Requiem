---@omw-context player
-- Morrowind Requiem v0.87 stagger + special knockdown rework + complete melee-tree test setup.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')
local weaponSpecializations = require('scripts.Requiem.weapon_specializations')

local Actor = types.Actor
local Player = types.Player
local Weapon = types.Weapon

local elapsed = 0.0
local bridgeElapsed = 0.0
local lastState = nil
local lastOffenseSignature = nil
local testFatigueRefillRemaining = 0.0

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

local function equippedProfile()
    local ok, item = pcall(Actor.getEquipment, self, Actor.EQUIPMENT_SLOT.CarriedRight)
    if not ok or not item or not Weapon.objectIsInstance(item) then return nil, nil end
    local okRecord, record = pcall(Weapon.record, item)
    if not okRecord or not record then return nil, nil end
    return weaponSpecializations.forWeaponType(record.type), record
end

-- v0.85 cross-object bridge. OpenMW custom local interfaces are only visible to
-- scripts attached to the same object, while Combat.onHit handlers run on the
-- victim. Publish the player's already-resolved offensive values as plain event
-- data so NPC/creature combat scripts never need to reach into I.RequiemPerks.
local OFFENSE_PROFILES = {
    { subtype = 'shortblade_1h', skill = 'onehanded' },
    { subtype = 'sword_1h', skill = 'onehanded' },
    { subtype = 'waraxe_1h', skill = 'onehanded' },
    { subtype = 'mace_1h', skill = 'onehanded' },
    { subtype = 'greatsword_2h', skill = 'twohanded' },
    { subtype = 'battleaxe_2h', skill = 'twohanded' },
    { subtype = 'warhammer_2h', skill = 'twohanded' },
    { subtype = 'spear_2h', skill = 'twohanded' },
}

local function buildOffenseSnapshot()
    local perks = I.RequiemPerks
    if not perks then return nil, nil end

    local attackDamage = {}
    local powerDamage = {}
    local armorPenetration = {}
    local signature = {}
    for _, def in ipairs(OFFENSE_PROFILES) do
        local attack = type(perks.attackDamageMultiplier) == 'function'
            and number(perks.attackDamageMultiplier(def.skill, def.subtype), 1.0) or 1.0
        local power = type(perks.powerAttackDamageMultiplier) == 'function'
            and number(perks.powerAttackDamageMultiplier(def.subtype), 1.0) or 1.0
        local ap = type(perks.armorPenetrationPercent) == 'function'
            and number(perks.armorPenetrationPercent(def.subtype, def.skill), 0.0) or 0.0
        attackDamage[def.subtype] = attack
        powerDamage[def.subtype] = power
        armorPenetration[def.subtype] = ap
        signature[#signature + 1] = string.format('%s:%.5f:%.5f:%.3f', def.subtype, attack, power, ap)
    end

    local running = 1.0
    local movement = I.RequiemMovement
    if movement and type(movement.isRunning) == 'function' then
        local okRunning, isRunning = pcall(movement.isRunning)
        if okRunning and isRunning == true and type(perks.runningMeleeDamageMultiplier) == 'function' then
            local okMult, value = pcall(perks.runningMeleeDamageMultiplier)
            if okMult then running = math.max(0.0, number(value, 1.0)) end
        end
    end

    local function owned(id)
        if type(perks.isActive) ~= 'function' then return false end
        local ok, value = pcall(perks.isActive, id)
        return ok and value == true
    end
    local specials = {
        stunningCharge = owned('requiem.onehanded.stunning_charge'),
        cleave = owned('requiem.twohanded.cleave'),
        devastatingCleave = owned('requiem.twohanded.devastating_cleave'),
    }
    signature[#signature + 1] = string.format('run:%.5f:sc:%s:cl:%s:dcl:%s', running, tostring(specials.stunningCharge), tostring(specials.cleave), tostring(specials.devastatingCleave))

    return {
        version = 1,
        attackDamage = attackDamage,
        powerDamage = powerDamage,
        armorPenetration = armorPenetration,
        runningMeleeDamageMultiplier = running,
        specials = specials,
    }, table.concat(signature, '|')
end

local function publishOffenseSnapshot(force)
    local snapshot, signature = buildOffenseSnapshot()
    if not snapshot then return end
    if force ~= true and signature == lastOffenseSignature then return end
    lastOffenseSignature = signature
    core.sendGlobalEvent('RequiemPlayerMeleeOffenseUpdate', snapshot)
    if requiemDebugEnabled() then print('[Requiem:MeleePerkBridge] PUBLISH | ' .. signature) end
end

local function statusLine()
    local perks = I.RequiemPerks
    if not perks then return nil end
    local function owned(id)
        return type(perks.isActive) == 'function' and perks.isActive(id) == true
    end
    local focus = type(perks.getWeaponFocusTier1Status) == 'function' and perks.getWeaponFocusTier1Status() or {}
    local focus2 = type(perks.getWeaponFocusTier2Status) == 'function' and perks.getWeaponFocusTier2Status() or {}
    local focus3 = type(perks.getWeaponFocusTier3Status) == 'function' and perks.getWeaponFocusTier3Status() or {}
    local profile, record = equippedProfile()
    local subtype = profile and profile.id or '-'
    local skill = profile and profile.skill or '-'
    local damage = type(perks.attackDamageMultiplier) == 'function' and number(perks.attackDamageMultiplier(skill, subtype), 1.0) or 1.0
    local power = type(perks.powerAttackDamageMultiplier) == 'function' and number(perks.powerAttackDamageMultiplier(subtype), 1.0) or 1.0
    local ap = type(perks.armorPenetrationPercent) == 'function' and number(perks.armorPenetrationPercent(subtype, skill), 0.0) or 0.0
    local speed = type(perks.weaponAttackSpeedMultiplier) == 'function' and number(perks.weaponAttackSpeedMultiplier(subtype), 1.0) or 1.0
    local weight = type(perks.weaponWeightFatigueMultiplier) == 'function' and number(perks.weaponWeightFatigueMultiplier(skill), 1.0) or 1.0
    return string.format(
        '1H[M1=%s M2=%s Pen=%s F1=%s F2=%s SoS=%s PS=%s PC=%s SC=%s] | 2H[M1=%s M2=%s Barb=%s DS=%s DC=%s Cl=%s DCl=%s MS=%s] | R1 Dg=%s Sw=%s Ax=%s Ma=%s GS=%s BA=%s WH=%s Sp=%s | R2 Dg=%s Sw=%s Ax=%s Ma=%s GS=%s BA=%s WH=%s Sp=%s | R3 Dg=%s Sw=%s Ax=%s Ma=%s GS=%s BA=%s WH=%s Sp=%s | equipped=%s (%s) | Damage x%.3f Power x%.3f AP +%.1f Speed x%.3f WeightFatigue x%.3f',
        tostring(owned('requiem.longblade.measured_technique')), tostring(owned('requiem.onehanded.mastery_2')),
        tostring(owned('requiem.onehanded.penetrating_strikes')), tostring(owned('requiem.onehanded.flurry_1')),
        tostring(owned('requiem.onehanded.flurry_2')), tostring(owned('requiem.onehanded.storm_of_steel')),
        tostring(owned('requiem.onehanded.powerful_strike')), tostring(owned('requiem.onehanded.powerful_charge')),
        tostring(owned('requiem.onehanded.stunning_charge')),
        tostring(owned('requiem.axe.crushing_swing')), tostring(owned('requiem.twohanded.mastery_2')),
        tostring(owned('requiem.twohanded.barbaric_might')), tostring(owned('requiem.twohanded.devastating_strike')),
        tostring(owned('requiem.twohanded.devastating_charge')), tostring(owned('requiem.twohanded.cleave')),
        tostring(owned('requiem.twohanded.devastating_cleave')), tostring(owned('requiem.twohanded.mighty_strike')),
        tostring(focus.dagger == true), tostring(focus.sword == true), tostring(focus.warAxe == true), tostring(focus.mace == true),
        tostring(focus.greatsword == true), tostring(focus.battleaxe == true), tostring(focus.warhammer == true), tostring(focus.spear == true),
        tostring(focus2.dagger == true), tostring(focus2.sword == true), tostring(focus2.warAxe == true), tostring(focus2.mace == true),
        tostring(focus2.greatsword == true), tostring(focus2.battleaxe == true), tostring(focus2.warhammer == true), tostring(focus2.spear == true),
        tostring(focus3.dagger == true), tostring(focus3.sword == true), tostring(focus3.warAxe == true), tostring(focus3.mace == true),
        tostring(focus3.greatsword == true), tostring(focus3.battleaxe == true), tostring(focus3.warhammer == true), tostring(focus3.spear == true),
        tostring(record and (record.id or record.name) or '-'), tostring(subtype), damage, power, ap, speed, weight
    )
end

local function onUpdate(dt)
    if self.type ~= Player then return end
    local delta = math.max(0.0, number(dt, 0.0))
    elapsed = elapsed + delta
    bridgeElapsed = bridgeElapsed + delta
    if testFatigueRefillRemaining > 0.0 then
        testFatigueRefillRemaining = math.max(0.0, testFatigueRefillRemaining - delta)
        local fatigue = Actor.stats.dynamic.fatigue(self)
        if fatigue then fatigue.current = number(fatigue.modified or fatigue.base, fatigue.current) end
    end

    -- Detect perk/equipment/running-state changes quickly, but only emit an
    -- event when the resolved offensive signature actually changed.
    if bridgeElapsed >= 0.10 then
        bridgeElapsed = 0.0
        publishOffenseSnapshot(false)
    end

    if elapsed < 0.75 then return end
    elapsed = 0.0
    local line = statusLine()
    if line and line ~= lastState then
        lastState = line
        if requiemDebugEnabled() then print('[Requiem:MeleePerks] STATE | ' .. line) end
    end
end

local function setSkill(leveling, id, target)
    if not leveling or type(leveling.debugSetSkillBase) ~= 'function' then return false, 'RequiemLeveling unavailable', -1 end
    local callOk, ok, result = pcall(leveling.debugSetSkillBase, id, target)
    local actual = type(leveling.getSkillBase) == 'function' and number(leveling.getSkillBase(id), -1) or -1
    return callOk and ok == true, callOk and result or ok, actual
end

local function equipConfiguredTestWeapon(cfg)
    local wanted = string.lower(tostring(cfg.autoEquipTestWeaponId or ''))
    if wanted == '' then return false, 'disabled' end
    local inv = Actor.inventory(self)
    if not inv then return false, 'no-inventory' end
    local found = nil
    for _, item in ipairs(inv:getAll()) do
        local okWeapon, isWeapon = pcall(Weapon.objectIsInstance, item)
        if okWeapon and isWeapon then
            local okRecord, record = pcall(Weapon.record, item)
            if okRecord and record and string.lower(tostring(record.id or '')) == wanted then
                found = item
                break
            end
        end
    end
    if not found then return false, 'not-found:' .. wanted end
    local okEquipment, equipment = pcall(Actor.getEquipment, self)
    if not okEquipment or type(equipment) ~= 'table' then return false, 'get-equipment-failed' end
    equipment[Actor.EQUIPMENT_SLOT.CarriedRight] = found
    local okSet, err = pcall(Actor.setEquipment, self, equipment)
    return okSet, okSet and wanted or tostring(err)
end

local function equipConfiguredTestShield(cfg)
    local wanted = string.lower(tostring(cfg.autoEquipTestShieldId or ''))
    if wanted == '' then return false, 'disabled' end
    local inventory = Actor.inventory(self)
    if not inventory then return false, 'no-inventory' end
    local found = nil
    for _, item in ipairs(inventory:getAll()) do
        local okArmor, isArmor = pcall(types.Armor.objectIsInstance, item)
        if okArmor and isArmor then
            local ok, record = pcall(types.Armor.record, item)
            if ok and record and string.lower(tostring(record.id or '')) == wanted then found = item; break end
        end
    end
    if not found then return false, 'not-found:' .. wanted end
    local okEquipment, equipment = pcall(Actor.getEquipment, self)
    if not okEquipment or type(equipment) ~= 'table' then return false, 'get-equipment-failed' end
    equipment[Actor.EQUIPMENT_SLOT.CarriedLeft] = found
    local okSet, err = pcall(Actor.setEquipment, self, equipment)
    return okSet, okSet and wanted or tostring(err)
end

local function applyTestSetup()
    local cfg = ((balance.perks or {}).weaponFocusTestBootstrap or {})
    if cfg.enabled ~= true then return end

    local leveling = I.RequiemLeveling
    local oneTarget = math.max(0, math.floor(number(cfg.setOneHandedSkill, 100)))
    local twoTarget = math.max(0, math.floor(number(cfg.setTwoHandedSkill, 100)))
    local armorTarget = math.max(0, math.floor(number(cfg.setArmorSkill, 100)))
    local evasionTarget = math.max(0, math.floor(number(cfg.setEvasionSkill, 100)))
    local blockTarget = math.max(0, math.floor(number(cfg.setBlockSkill, 100)))
    local marksmanTarget = math.max(0, math.floor(number(cfg.setMarksmanSkill, 100)))
    local smithingTarget = math.max(0, math.floor(number(cfg.setSmithingSkill, 100)))
    local oneOk, oneDetail, oneActual = setSkill(leveling, 'onehanded', oneTarget)
    local twoOk, twoDetail, twoActual = setSkill(leveling, 'twohanded', twoTarget)
    local armorOk, armorDetail, armorActual = setSkill(leveling, 'armor', armorTarget)
    local evasionOk, evasionDetail, evasionActual = setSkill(leveling, 'evasion', evasionTarget)
    local blockOk, blockDetail, blockActual = setSkill(leveling, 'block', blockTarget)
    local marksmanOk, marksmanDetail, marksmanActual = setSkill(leveling, 'marksman', marksmanTarget)
    local smithingOk, smithingDetail, smithingActual = setSkill(leveling, 'armorer', smithingTarget)
    if requiemDebugEnabled() then print(string.format(
        '[Requiem:EquipmentAudit] Smithing test skill target=%d actual=%.0f ok=%s result=%s',
        smithingTarget, smithingActual, tostring(smithingOk), tostring(smithingDetail)
    )) end

    local fatigue = Actor.stats.dynamic.fatigue(self)
    if fatigue then fatigue.current = number(fatigue.base or fatigue.modified, fatigue.current) end

    local weaponEquipped, weaponEquipDetail = equipConfiguredTestWeapon(cfg)
    local shieldEquipped, shieldEquipDetail = equipConfiguredTestShield(cfg)

    local function applyTestSpell(enabled, id)
        if enabled ~= true then return false, false end
        local testId=tostring(id or ''); local record=testId~='' and core.magic.spells.records[testId] or nil
        if not record then return false,false end
        local added=false; local spellbook=Actor.spells(self); if spellbook then pcall(function() spellbook:add(record) end); added=true end
        local active=pcall(function() Actor.activeSpells(self):add({id=testId,effects={0}}) end)
        return added,active
    end
    local healthSpellAdded, healthEffectApplied = applyTestSpell(cfg.grantMaxHealthTestSpell, cfg.maxHealthTestSpellId)
    local carrySpellAdded, carryEffectApplied = applyTestSpell(cfg.grantCarryWeightTestSpell, cfg.carryWeightTestSpellId)
    local fatigueSpellAdded, fatigueEffectApplied = applyTestSpell(cfg.grantMaxFatigueTestSpell, cfg.maxFatigueTestSpellId)
    local fatigueNow=Actor.stats.dynamic.fatigue(self); if fatigueNow then fatigueNow.current = number(fatigueNow.modified or fatigueNow.base, fatigueNow.current) end
    testFatigueRefillRemaining = 0.75

    if requiemDebugEnabled() then print(string.format(
        '[Requiem:MeleePerks] TEST READY | v0.87 IMPACT RESISTANCE | One-Handed target=%d actual=%.0f ok=%s result=%s | Two-Handed target=%d actual=%.0f ok=%s result=%s | Armor target=%d actual=%.0f ok=%s result=%s | Evasion target=%d actual=%.0f ok=%s result=%s | Block target=%d actual=%.0f ok=%s result=%s | Marksman target=%d actual=%.0f ok=%s result=%s | weapon equipped=%s (%s) | shield equipped=%s (%s) | HP test added=%s active=%s | carry test=%s/%s maxFatigue test=%s/%s | compare unarmored vs full Iron Impact Resistance; ordinary stagger + Stunning Charge/Devastating Cleave resistance; all v0.86 stagger identity + v0.85a armor-break + v0.84m Power/Charge/Recovery retained',
        oneTarget, oneActual, tostring(oneOk), tostring(oneDetail),
        twoTarget, twoActual, tostring(twoOk), tostring(twoDetail),
        armorTarget, armorActual, tostring(armorOk), tostring(armorDetail),
        evasionTarget, evasionActual, tostring(evasionOk), tostring(evasionDetail),
        blockTarget, blockActual, tostring(blockOk), tostring(blockDetail),
        marksmanTarget, marksmanActual, tostring(marksmanOk), tostring(marksmanDetail),
        tostring(weaponEquipped), tostring(weaponEquipDetail),
        tostring(shieldEquipped), tostring(shieldEquipDetail),
        tostring(healthSpellAdded), tostring(healthEffectApplied),
        tostring(carrySpellAdded), tostring(carryEffectApplied), tostring(fatigueSpellAdded), tostring(fatigueEffectApplied)
    )) end
    publishOffenseSnapshot(true)
end

return {
    engineHandlers = { onUpdate = onUpdate },
    eventHandlers = { RequiemMeleeTestSetup = applyTestSetup },
}
