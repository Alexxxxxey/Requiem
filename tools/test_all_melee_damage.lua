-- Execute the real pure reader and shared Combat owners. The new worn percent
-- adds to weapon normalized base; H2H keeps its existing flat bonuses separate.
local report = print
local function read(path)
    local file = assert(io.open(path)); local value = file:read('*a'); file:close(); return value
end
local function between(source, first, last)
    local a = assert(source:find(first, 1, true), first)
    return source:sub(a, assert(source:find(last, a + #first, true), last) - 1)
end
local function near(actual, expected)
    assert(type(actual) == 'number' and math.abs(actual - expected) < 1e-7,
        tostring(actual) .. ' ~= ' .. tostring(expected))
end
local source = read('scripts/Requiem/combat.lua')
local balance = require('scripts.Requiem.balance_config')
local defs = balance.pureBonuses.effects
assert(defs.allMeleeDamage.id == 'requiem_fortify_all_melee_damage')
local W = {ShortBladeOneHand=0, LongBladeOneHand=1, LongBladeTwoHand=2,
    BluntOneHand=3, BluntTwoClose=4, BluntTwoWide=5, SpearTwoWide=6,
    AxeOneHand=7, AxeTwoHand=8, MarksmanBow=9, MarksmanCrossbow=10,
    MarksmanThrown=11, Arrow=12, Bolt=13}
local Player, NPC, Creature = {}, {}, {}
local Weapon = {TYPE=W, objectIsInstance=function(item) return item and item.weapon == true end,
    record=function(item) return item.record end}
local Actor = {objectIsInstance=function(actor) return actor and actor.actor == true end,
    isSwimming=function(actor) return actor.swimming == true end,
    activeEffects=function(actor)
        return {getEffect=function(_, id) return {magnitude=actor.effects[id] or 0} end}
    end, activeSpells=function() return {} end}
NPC.objectIsInstance = function(actor) return actor.type == Player or actor.type == NPC end
NPC.isWerewolf = function(actor) return actor.werewolf == true end
local actor = {actor=true, type=Player, effects={}, strength=30, agility=30}
local other = {actor=true, type=NPC, effects={}, strength=30, agility=30}
package.loaded['openmw.types'] = {Actor=Actor, Weapon=Weapon, Player=Player, NPC=NPC, Creature=Creature}
local pure = require('scripts.Requiem.pure_bonuses')
local function effect(target, key, value) target.effects[assert(defs[key], key).id] = value end
local explicit = {attackDamageMultiplier=function() return 1 end,
    powerAttackDamageMultiplier=function() return 1 end, runningMeleeDamageMultiplier=function() return 1 end}
local directions = {multiplier=function() return 1 end,
    multipliers=function() return {chop=1, slash=1, thrust=1} end}
local gmsts = {fMinHandToHandMult=.1, fMaxHandToHandMult=.5}
local env = setmetatable({Actor=Actor, Weapon=Weapon, Player=Player, NPC=NPC, Creature=Creature,
    types=package.loaded['openmw.types'],
    self=actor, pure=pure, balance=balance, derived=require('scripts.Requiem.derived_attributes'),
    I={Combat={ATTACK_SOURCE_TYPES={Melee='melee', Ranged='ranged'}, ATTACK_TYPES={Chop=0}}},
    core={getGMST=function(key) return gmsts[key] end}, DEBUG_LOGGING=false,
    getStrength=function(a) return a.strength end, getAgility=function(a) return a.agility end,
    getWeaponSkillValue=function() return 100 end, getAttackTypeName=function() return 'Chop' end,
    getNativeStrengthDamageMultiplier=function() return 1 end,
    getSmithingTemperingMultiplier=function() return 1 end, getWeaponConditionMultiplier=function() return 1 end,
    getRecordAttackRange=function() return 100,100 end, logDamageNormalization=function() end,
    clamp=function(value, low, high) return math.max(low, math.min(high, value)) end,
    attackModeCfg=balance.combat.attackModes, rescuedAttacks={}, glancingAttacks={}, damageInfoByAttack={},
    MELEE_DAMAGE_PROFILES={}, WEAPON_PROFILES={}, RANGED_DAMAGE_PROFILES={},
    RESCUED_ATTACK_STRENGTH=.5, GLANCING_DAMAGE_FACTOR=.2,
    equipmentRuntime={detectWeaponMaterial=function() return 'Steel',1 end,
        getTargetWeaponMax=function() return 100 end, getTargetWeaponMinRatio=function() return 1 end},
    getMeleeTooltipDamageRange=function(record) if record.type <= 8 then return 100,100 end end,
    getEquippedAmmoRecordForTooltip=function() end, getAmmoTooltipDamageRange=function() end,
    getRangedTooltipDamageRange=function(record) return 100,100,{thrown=record.type==11},nil end,
    require=function(name)
        if name == 'scripts.Requiem.explicit_skill_effects' then return explicit end
        if name == 'scripts.Requiem.directional_melee' then return directions end
        return require(name)
    end}, {__index=_G})
for kind=0,8 do
    env.MELEE_DAMAGE_PROFILES[kind] = {name='fixture'}
    env.WEAPON_PROFILES[kind] = {skill='onehanded', subtype='fixture'}
end
for kind=9,11 do env.RANGED_DAMAGE_PROFILES[kind] = {thrown=kind==11} end
local function compile(code, result)
    local fn = assert(loadstring(code .. '\nreturn ' .. result)); setfenv(fn, env); return fn()
end
env.classifyMeleeAttack = compile(between(source, 'local function getPowerAttackStrengthThreshold()',
    'local function getActorAttribute('), 'classifyMeleeAttack')
-- Exercise the actual config consumers, rather than injecting old literal
-- constants that would hide a disconnected developer-facing setting.
local handToHand = compile(between(source, 'local UNARMED_FATIGUE_DAMAGE_SCALE',
    '-- v0.15 Unarmored'), '{reference=UNARMED_REFERENCE_SKILL_EQUIVALENT,'
        ..'health=UNARMED_HEALTH_DAMAGE_SCALE,fatigue=UNARMED_FATIGUE_DAMAGE_SCALE}')
near(handToHand.reference,balance.combat.handToHand.referenceSkillEquivalent)
near(handToHand.health,balance.combat.handToHand.healthDamageScale)
env.UNARMED_REFERENCE_SKILL_EQUIVALENT=handToHand.reference
env.UNARMED_HEALTH_DAMAGE_SCALE=handToHand.health
env.UNARMED_FATIGUE_DAMAGE_SCALE=handToHand.fatigue
local attributes = compile(between(source, 'local function getMeleeAttributeDamageData',
    'local function resolveArmorRecord'),
    '{melee=getMeleeAttributeDamageData,ranged=getRangedAttributeDamageData,flat=getHandToHandFlatBonus}')
env.getMeleeAttributeDamageData = attributes.melee
env.getRangedAttributeDamageData = attributes.ranged
env.getHandToHandFlatBonus = attributes.flat
local normalize = compile(between(source, 'local function normalizeMeleeDamage',
    'getWeaponConditionMultiplier = function'), 'normalizeMeleeDamage')
local failed = compile(between(source, 'local function buildFailedMeleeContactInfo',
    'local function sendConvertedContactSkillUse'), 'buildFailedMeleeContactInfo')
env.getCurrentRequiemWeaponDamageRange = compile(between(source,
    'local function getCurrentRequiemWeaponDamageRange', 'local function getCurrentRequiemMeleeAttackDamageValues'),
    'getCurrentRequiemWeaponDamageRange')
local display = compile(between(source, 'local function getCurrentRequiemMeleeAttackDamageValues',
    'local function modifyInventoryExtenderDamageCell'), 'getCurrentRequiemMeleeAttackDamageValues')
local h2h = compile(between(source, 'local function isHumanUnarmedAttack', 'local function logUnarmedContact'),
    '{normalize=normalizeHumanUnarmedDamage,charge=getHandToHandDamageForCharge,failed=convertFailedUnarmedAttack}')
local function weaponAttack(attacker, kind, charge)
    return {attacker=attacker, sourceType='melee', weapon={weapon=true,record={id='fixture',type=kind}},
        type=0, strength=charge or 0, successful=true, damage={health=100}}
end
local function fistAttack(attacker, charge, damage)
    return {attacker=attacker, sourceType='melee', type=0, strength=charge or 0,
        successful=true, damage=damage or {health=100,fatigue=100}}
end
for _, target in ipairs({actor, other}) do
    env.self = target -- Inventory and crafting values follow the current player.
    target.effects = {}
    effect(target, 'allMeleeDamage', 10)
    effect(target, 'meleeDamage', 20)
    effect(target, 'shortBladeDamage', 8)
    effect(target, 'axeDamage', 15)
    for kind=0,8 do
        local expected = kind==0 and 1.18 or (kind>=7 and 1.45 or 1.30)
        near(attributes.melee(target,kind), expected)
        local attack = weaponAttack(target,kind,0)
        normalize(attack); near(attack.damage.health,100*expected)
        local power = weaponAttack(target,kind,1)
        normalize(power); near(power.damage.health,150*expected)
        local normalDisplay,powerDisplay = display(attack.weapon,attack.weapon.record)
        near(normalDisplay,100*expected); near(powerDisplay,150*expected)
        attack.successful=false
        near(failed(attack).fullNormalizedRaw,100*expected)
        near(failed(attack).glancingRaw,20*expected)
    end
    -- Equip/remove must be live; it cannot leak between actor identities.
    effect(target,'allMeleeDamage',0); near(attributes.melee(target,0),1.08)
    effect(target,'allMeleeDamage',10); near(attributes.melee(target,0),1.18)
    -- Existing ranged and legacy melee-only sources keep their semantics.
    near(attributes.ranged(target),1)
    for kind=9,11 do
        local low,high = env.getCurrentRequiemWeaponDamageRange(nil,{type=kind})
        near(low,100); near(high,100)
        local excluded=weaponAttack(target,kind,0); normalize(excluded); near(excluded.damage.health,100)
    end
    for _, sourceType in ipairs({'ranged','spell','enchantment','shield-charge'}) do
        local excluded=weaponAttack(target,1,0); excluded.sourceType=sourceType
        normalize(excluded); near(excluded.damage.health,100)
        local excludedFist=fistAttack(target,0); excludedFist.sourceType=sourceType
        h2h.normalize(excludedFist); near(excludedFist.damage.health,100); near(excludedFist.damage.fatigue,100)
    end
    -- Fixed H2H reference: +10% of Health base; neither flat source grows.
    -- Native standing/Fatigue and fallen/Health routes become the same Health
    -- payload on the same attack. No successful current human hit drains F.
    target.strength=60
    effect(target,'handToHandDamage',5)
    local flat = attributes.flat(target)
    assert(flat > 5)
    near(h2h.charge(target,1),55)
    local dryAxe=weaponAttack(target,W.AxeOneHand,0)
    normalize(dryAxe)
    target.swimming=true
    local wetAxe=weaponAttack(target,W.AxeOneHand,1)
    normalize(wetAxe); near(wetAxe.damage.health,dryAxe.damage.health)
    local wetFist=fistAttack(target,1)
    h2h.normalize(wetFist); near(wetFist.damage.health,13.75+flat); near(wetFist.damage.fatigue,0)
    target.swimming=false
    for _, charge in ipairs({0,1}) do
        local mode = charge==0 and 1 or 1.5
        local attack=fistAttack(target,charge)
        h2h.normalize(attack)
        near(attack.damage.health,(13.75+flat)*mode)
        near(attack.damage.fatigue,0)
        local healthOnly=fistAttack(target,charge,{health=100})
        h2h.normalize(healthOnly); near(healthOnly.damage.health,(13.75+flat)*mode)
        near(healthOnly.damage.fatigue,0)
        local fatigueOnly=fistAttack(target,charge,{fatigue=100})
        h2h.normalize(fatigueOnly); near(fatigueOnly.damage.health,(13.75+flat)*mode)
        near(fatigueOnly.damage.fatigue,0)
    end
    effect(target,'allMeleeDamage',0)
    local old=fistAttack(target,0); h2h.normalize(old)
    near(old.damage.health,12.5+flat); near(old.damage.fatigue,0)
    effect(target,'allMeleeDamage',10)
    -- Legacy failed-contact conversion remains disabled in production.
    local missed=fistAttack(target,0); missed.successful=false
    h2h.failed(missed); assert(missed.successful==false)
    env.FAILED_UNARMED_RESCUE_ENABLED=true; env.FAILED_UNARMED_RESCUE_CHANCE=1
    env.UNARMED_RESCUED_ATTACK_STRENGTH=.5; env.UNARMED_GLANCING_DAMAGE_FACTOR=.2
    env.UNARMED_GLANCING_ATTACK_STRENGTH=0
    local rescued=fistAttack(target,0); rescued.successful=false
    h2h.failed(rescued); assert(rescued.successful); assert(rescued.damage.health==nil)
    near(rescued.damage.fatigue,100*.3*1.1*.2+flat*.5)
    env.FAILED_UNARMED_RESCUE_CHANCE=0
    local glance=fistAttack(target,0); glance.successful=false
    h2h.failed(glance); near(glance.damage.fatigue,(11+flat)*.2)
    env.FAILED_UNARMED_RESCUE_ENABLED=false
    local werewolf=fistAttack(target,0); target.werewolf=true
    h2h.normalize(werewolf); near(werewolf.damage.health,100)
    target.werewolf=false; target.strength=30; target.effects={}
end
effect(actor,'allMeleeDamage',10)
near(attributes.melee(actor,0),1.1); near(attributes.melee(other,0),1)
report('PASS all-melee damage: actual pure/Combat owners, 9 weapon types, normal/power/preview/failed contact, PLAYER/NPC H2H Health-only base with zero Fatigue, live removal and ranged/nonphysical isolation')
