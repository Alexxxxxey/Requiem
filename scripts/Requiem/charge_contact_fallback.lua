-- Morrowind Requiem v0.87b
-- Victim-side synthetic fallback for a Charge contact that OpenMW visually
-- crossed during Strike but failed to deliver as a native Hit.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local I = require('openmw.interfaces')
local types = require('openmw.types')

local Actor = types.Actor
local Player = types.Player
local Weapon = types.Weapon

local syntheticAttacks = setmetatable({}, { __mode = 'k' })

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

local function attackType(value)
    value = tostring(value or ''):lower()
    if value == 'slash' then return I.Combat.ATTACK_TYPES.Slash end
    if value == 'chop' then return I.Combat.ATTACK_TYPES.Chop end
    return I.Combat.ATTACK_TYPES.Thrust
end

local function equippedWeapon(attacker)
    if not attacker or not Actor.objectIsInstance(attacker) then return nil, nil end
    local ok, equipment = pcall(Actor.getEquipment, attacker)
    if not ok or type(equipment) ~= 'table' then return nil, nil end
    local weapon = equipment[Actor.EQUIPMENT_SLOT.CarriedRight]
    if not weapon or not Weapon.objectIsInstance(weapon) then return nil, nil end
    local okRecord, record = pcall(Weapon.record, weapon)
    if not okRecord then return nil, nil end
    return weapon, record
end

local function recordAttackMax(record, kind)
    if kind == I.Combat.ATTACK_TYPES.Chop then return number(record.chopMaxDamage, 0.0) end
    if kind == I.Combat.ATTACK_TYPES.Slash then return number(record.slashMaxDamage, 0.0) end
    return number(record.thrustMaxDamage, 0.0)
end

local function nativeStrengthMultiplier(attacker)
    if not attacker or not Actor.objectIsInstance(attacker) then return 1.0 end
    local getter = Actor.stats.attributes.strength
    local ok, stat = pcall(getter, attacker)
    local strength = ok and stat and number(stat.modified, 30.0) or 30.0
    local base = number(core.getGMST('fDamageStrengthBase'), 0.5)
    local mult = number(core.getGMST('fDamageStrengthMult'), 1.0)
    return math.max(0.0001, base + strength * mult * 0.1)
end

local function onFallback(localSelf, data)
    if type(data) ~= 'table' or not data.attacker or data.attacker.type ~= Player then return end
    if Actor.isDead(localSelf) then return end

    local weapon, record = equippedWeapon(data.attacker)
    if not weapon or not record then return end
    if tostring(data.weaponId or '') ~= '' and tostring(record.id or '') ~= tostring(data.weaponId) then return end

    local kind = attackType(data.attackType)
    local vanillaMax = recordAttackMax(record, kind)
    if vanillaMax <= 0.0 then return end

    local engineRaw = vanillaMax * nativeStrengthMultiplier(data.attacker)
    local synthetic = {
        attacker = data.attacker,
        sourceType = I.Combat.ATTACK_SOURCE_TYPES.Melee,
        weapon = weapon,
        type = kind,
        strength = 1.0,
        damage = { health = engineRaw },
        successful = true,
        hitPos = localSelf.position,
    }
    syntheticAttacks[synthetic] = tonumber(data.serial) or true

    local ok, err = pcall(I.Combat.onHit, synthetic)
    if requiemDebugEnabled() then print(string.format(
        '[Requiem:ChargeContact] SYNTHETIC | serial=%s attacker=%s target=%s weapon=%s attack=%s raw=%.2f | hit=%s%s',
        tostring(data.serial or '-'), tostring(data.attacker), tostring(localSelf),
        tostring(record.id or record.name or '?'), tostring(data.attackType or 'Thrust'),
        engineRaw, tostring(ok), ok and '' or (' error=' .. tostring(err))
    )) end
end

local function notifyNative(localSelf, attack)
    if not attack or syntheticAttacks[attack] then return end
    if not attack.attacker or attack.attacker.type ~= Player then return end
    if attack.sourceType ~= I.Combat.ATTACK_SOURCE_TYPES.Melee then return end

    local recordId = ''
    if attack.weapon and Weapon.objectIsInstance(attack.weapon) then
        local ok, record = pcall(Weapon.record, attack.weapon)
        if ok and record then recordId = tostring(record.id or '') end
    end

    attack.attacker:sendEvent('RequiemChargeNativeHitAck', {
        target = localSelf.object or localSelf,
        weaponId = recordId,
    })
end

return {
    onFallback = onFallback,
    notifyNative = notifyNative,
}
