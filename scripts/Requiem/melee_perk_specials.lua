-- Morrowind Requiem v0.86
-- Special melee-perk hit behavior kept outside combat.lua so the main combat
-- chunk stays below Lua 5.1/LuaJIT's local-variable limit.
--
-- Cleave: a successful sideways two-handed Power Attack sends synthetic melee
-- hits through OpenMW's normal Combat.onHit pipeline on up to N nearby actors.
-- The synthetic attack starts from the primary hit's original engine raw damage
-- and raw charge, so Requiem's normal damage normalization, AP, Guard and Armor
-- remain authoritative for every secondary target.
--
-- Stunning Charge / Devastating Cleave: mark qualifying nonlethal health hits
-- for the Requiem special-knockdown layer to resolve after Guard/Armor.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local nearby = require('openmw.nearby')
local types = require('openmw.types')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')
local specializations = require('scripts.Requiem.weapon_specializations')

local Actor = types.Actor
local Player = types.Player
local Weapon = types.Weapon
local cfg = balance.perks or {}
local cleaveCfg = cfg.twoHandedCleave or {}

-- These weak tables are local to each actor's script instance. Synthetic cleave
-- attacks are marked before I.Combat.onHit is called, preventing recursive
-- secondary cleaves while preserving the ordinary Combat pipeline.
local cleaveSecondaryAttack = setmetatable({}, { __mode = 'k' })
local forcedKnockdownAttack = setmetatable({}, { __mode = 'k' })

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

local function clamp(value, low, high)
    return math.max(low, math.min(high, value))
end

local function objectIsValid(object)
    if not object then return false end
    local ok, result = pcall(object.isValid, object)
    return ok and result == true
end

local function perkActive(snapshot, id)
    if type(snapshot) ~= 'table' or type(snapshot.specials) ~= 'table' then return false end
    if id == 'requiem.onehanded.stunning_charge' then return snapshot.specials.stunningCharge == true end
    if id == 'requiem.twohanded.cleave' then return snapshot.specials.cleave == true end
    if id == 'requiem.twohanded.devastating_cleave' then return snapshot.specials.devastatingCleave == true end
    return false
end

local function profileForWeapon(weapon)
    if not weapon or not Weapon.objectIsInstance(weapon) then return nil, nil end
    local ok, record = pcall(Weapon.record, weapon)
    if not ok or not record then return nil, nil end
    return specializations.forWeaponType(record.type), record
end

local function rightHandWeapon(attacker)
    if not attacker or not Actor.objectIsInstance(attacker) then return nil, nil, nil end
    local ok, equipment = pcall(Actor.getEquipment, attacker)
    if not ok or type(equipment) ~= 'table' then return nil, nil, nil end
    local weapon = equipment[Actor.EQUIPMENT_SLOT.CarriedRight]
    local profile, record = profileForWeapon(weapon)
    return weapon, profile, record
end

local function isPower(info)
    return type(info) == 'table' and tostring(info.attackMode or '') == 'POWER'
end

local function isTwoHanded(profile)
    return profile and tostring(profile.skill or '') == 'twohanded'
end

local function isOneHanded(profile)
    return profile and tostring(profile.skill or '') == 'onehanded'
end

local function inCleaveArc(attacker, target)
    local ok, result = pcall(function()
        local relative = attacker.rotation:inverse() * (target.position - attacker.position)
        local planarSq = relative.x * relative.x + relative.y * relative.y
        if planarSq <= 0.000001 then return true end
        if relative.y <= 0.0 then return false end
        local halfArc = math.rad(clamp(number(cleaveCfg.arcDegrees, 150.0), 1.0, 180.0) * 0.5)
        local cosHalf = math.cos(halfArc)
        return relative.y * relative.y >= cosHalf * cosHalf * planarSq
    end)
    return ok and result == true
end

local function lineOfSightClear(attacker, target)
    local eye = util.vector3(0, 0, number(cleaveCfg.eyeHeight, 45.0))
    local ok, result = pcall(nearby.castRay, attacker.position + eye, target.position + eye, { ignore = attacker })
    if not ok or type(result) ~= 'table' then return true end
    if result.hit ~= true then return true end
    return result.hitObject == target
end

local function eligibleSecondary(localSelf, attacker, target)
    if not objectIsValid(target) or target == attacker then return false end
    local localObject = localSelf and (localSelf.object or localSelf) or nil
    if localObject and target == localObject then return false end
    if not Actor.objectIsInstance(target) or Actor.isDead(target) then return false end

    local delta = target.position - attacker.position
    local radius = math.max(1.0, number(cleaveCfg.radius, 170.0))
    local distanceSq = delta.x * delta.x + delta.y * delta.y + delta.z * delta.z
    if distanceSq > radius * radius then return false end
    if not inCleaveArc(attacker, target) then return false end
    if not lineOfSightClear(attacker, target) then return false end
    return true, distanceSq
end

local function sendCleaveSecondaries(localSelf, attack, info, offenseSnapshot)
    if cleaveCfg.enabled == false or cleaveSecondaryAttack[attack] or attack and attack.requiemCleaveSecondary then return end
    if not attack or not attack.attacker or attack.attacker.type ~= Player then return end
    if attack.sourceType ~= I.Combat.ATTACK_SOURCE_TYPES.Melee
        or attack.type ~= I.Combat.ATTACK_TYPES.Slash
        or not isPower(info)
        or not perkActive(offenseSnapshot, 'requiem.twohanded.cleave')
    then
        return
    end

    local profile, record = profileForWeapon(attack.weapon)
    if not isTwoHanded(profile) or not record then return end

    local candidates = {}
    for _, actor in ipairs(nearby.actors) do
        local ok, distanceSq = eligibleSecondary(localSelf, attack.attacker, actor)
        if ok then candidates[#candidates + 1] = { actor = actor, distanceSq = distanceSq } end
    end
    table.sort(candidates, function(a, b) return a.distanceSq < b.distanceSq end)

    local maximum = math.max(0, math.floor(number(cleaveCfg.maximumSecondaryTargets, 3)))
    local sent = 0
    local force = perkActive(offenseSnapshot, 'requiem.twohanded.devastating_cleave')
    for _, candidate in ipairs(candidates) do
        if sent >= maximum then break end
        candidate.actor:sendEvent('RequiemMeleeCleaveSecondary', {
            attacker = attack.attacker,
            weapon = attack.weapon,
            rawCharge = number(info.rawCharge, 1.0),
            originalRaw = math.max(0.0, number(info.originalRaw, 0.0)),
            weaponId = tostring(info.weaponId or ''),
            forceKnockdown = force,
        })
        sent = sent + 1
    end

    if cleaveCfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:MeleeCleave] PRIMARY | weapon=%s | secondaryTargets=%d/%d | radius=%.1f arc=%.0f | devastating=%s',
            tostring(info.weaponName or info.weaponId or '?'), sent, maximum,
            number(cleaveCfg.radius, 170.0), number(cleaveCfg.arcDegrees, 150.0), tostring(force)
        )) end
    end
end

local function onCleaveSecondary(localSelf, data)
    if type(data) ~= 'table' or not data.attacker or data.attacker.type ~= Player then return end
    local weapon = data.weapon
    if not objectIsValid(weapon) then return end
    local profile, record = profileForWeapon(weapon)
    if not isTwoHanded(profile) or not record then return end
    if tostring(data.weaponId or '') ~= '' and tostring(record.id or '') ~= tostring(data.weaponId) then
        -- The exact released instance owns both damage and any paid enchantment;
        -- never substitute a newly equipped copy of the same record.
        return
    end

    local originalRaw = math.max(0.0, number(data.originalRaw, 0.0))
    if originalRaw <= 0.0 then return end

    local synthetic = {
        attacker = data.attacker,
        sourceType = I.Combat.ATTACK_SOURCE_TYPES.Melee,
        weapon = weapon,
        type = I.Combat.ATTACK_TYPES.Slash,
        strength = clamp(number(data.rawCharge, 1.0), 0.0, 1.0),
        damage = { health = originalRaw },
        successful = true,
        hitPos = localSelf.position,
        requiemOwnedMelee = true, requiemMeleeMode = 'POWER',
        requiemCleaveSecondary = true, requiemWeaponSkillNotified = true,
        requiemCleaveKnockdown = data.forceKnockdown == true,
    }
    cleaveSecondaryAttack[synthetic] = true
    if data.forceKnockdown == true then forcedKnockdownAttack[synthetic] = 'DEVASTATING_CLEAVE' end

    local ok, err = pcall(I.Combat.onHit, synthetic)
    if cleaveCfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:MeleeCleave] SECONDARY | attacker=%s target=%s weapon=%s raw=%.2f charge=%.3f | knockdown=%s | hit=%s%s',
            tostring(data.attacker), tostring(localSelf), tostring(record.id or record.name or '?'),
            originalRaw, synthetic.strength, tostring(data.forceKnockdown == true), tostring(ok),
            ok and '' or (' error=' .. tostring(err))
        )) end
    end
end

local function afterMeleeNormalization(localSelf, attack, info, offenseSnapshot)
    if not attack or not attack.successful or type(info) ~= 'table' then return end
    sendCleaveSecondaries(localSelf, attack, info, offenseSnapshot)
end

local function forcedKnockdownReason(attack, info, offenseSnapshot)
    if forcedKnockdownAttack[attack] then return forcedKnockdownAttack[attack] end
    if attack and attack.requiemCleaveKnockdown then return 'DEVASTATING_CLEAVE' end
    if not attack or not attack.attacker or attack.attacker.type ~= Player or not isPower(info) then return nil end
    if attack.sourceType ~= I.Combat.ATTACK_SOURCE_TYPES.Melee then return nil end

    local _, profile = rightHandWeapon(attack.attacker)
    if isOneHanded(profile)
        and attack.type == I.Combat.ATTACK_TYPES.Thrust
        and perkActive(offenseSnapshot, 'requiem.onehanded.stunning_charge')
    then
        return 'STUNNING_CHARGE'
    end
    if isTwoHanded(profile)
        and attack.type == I.Combat.ATTACK_TYPES.Slash
        and perkActive(offenseSnapshot, 'requiem.twohanded.devastating_cleave')
    then
        return 'DEVASTATING_CLEAVE'
    end
    return nil
end

return {
    afterMeleeNormalization = afterMeleeNormalization,
    onCleaveSecondary = onCleaveSecondary,
    forcedKnockdownReason = forcedKnockdownReason,
}
