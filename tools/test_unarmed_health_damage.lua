-- Actual human H2H normalization/config consumers, followed by the actual
-- shared Sneak observer and installed OpenMW tail. Engine contact selection,
-- collision, sound timing and native armor math are outside this model.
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
local function compile(code, result, env)
    local fn = assert(loadstring(code .. '\nreturn ' .. result))
    setfenv(fn, setmetatable(env, {__index=_G})); return fn()
end
local source = read('scripts/Requiem/combat.lua')
local balance = require('scripts.Requiem.balance_config')
local cfg = balance.combat.handToHand
near(cfg.referenceSkillEquivalent, 100); near(cfg.healthDamageScale, .25)
local Player, NPC, Creature = {}, {}, {}
local Actor = {objectIsInstance=function(a) return a and a.actor == true end}
NPC.objectIsInstance = function(a) return a and (a.type == Player or a.type == NPC) end
NPC.isWerewolf = function(a) return a.werewolf == true end
Creature.objectIsInstance = function(a) return a and a.type == Creature end
Player.objectIsInstance = function(a) return a and a.type == Player end
Actor.getKnockedDown = function(a) return a.fallen end
Actor.activeEffects = function(a)
    return {getEffect=function(_, id) return {magnitude=a.effects[id] or 0} end}
end
Actor.activeSpells = function() return {} end
local Weapon = {TYPE={ShortBladeOneHand=0, LongBladeOneHand=1, LongBladeTwoHand=2,
    MarksmanBow=9, MarksmanCrossbow=10},
    objectIsInstance=function(a) return a and a.weapon == true end,
    record=function(a) return a.record end}
local types = {Actor=Actor, Player=Player, NPC=NPC, Creature=Creature, Weapon=Weapon}
package.loaded['openmw.types'] = types
local pure = require('scripts.Requiem.pure_bonuses')
local derived = require('scripts.Requiem.derived_attributes')
local defs = balance.pureBonuses.effects
local resourceWrites = 0
local function protectedResource(current)
    local values = {base=1000, current=current, modifier=0}
    return setmetatable({}, {__index=values, __newindex=function()
        resourceWrites = resourceWrites + 1; error('normalization must not write actor resources')
    end}), values
end
local function human(kind)
    local a = {actor=true, type=kind, effects={}, strength=30, agility=30, skill=5,
        werewolf=false, fallen=false, recordId='fixture-human', events={}}
    a.health, a.healthValues = protectedResource(1000)
    a.fatigue, a.fatigueValues = protectedResource(1000)
    a.magicka, a.magickaValues = protectedResource(1000)
    a.sendEvent = function(_, name, data) a.events[#a.events+1] = {name=name, data=data} end
    return a
end
local player, npc, creature, victim = human(Player), human(NPC), human(Creature), human(NPC)
Actor.stats = {dynamic={health=function(a) return a.health end,
    fatigue=function(a) return a.fatigue end, magicka=function(a) return a.magicka end},
    attributes={strength=function(a) return {modified=a.strength} end,
        agility=function(a) return {modified=a.agility} end}}
local gmsts = {fMinHandToHandMult=.1, fMaxHandToHandMult=.5,
    fCombatCriticalStrikeMult=4, fCombatKODamageMult=1.5}
local core = {getGMST=function(key) return gmsts[key] end}
local I = {Combat={ATTACK_SOURCE_TYPES={Melee='melee', Ranged='ranged'}, ATTACK_TYPES={Chop=0}}}
local moduleMap = {['openmw.types']=types, ['openmw.core']=core, ['openmw.interfaces']=I,
    ['scripts.Requiem.balance_config']=balance,
    ['scripts.Requiem.debug_log']={print=function() end, enabled=function() return false end}}
local perkMultiplier, referenceReads = 1, 0
moduleMap['scripts.Requiem.explicit_skill_effects'] = {attackDamageMultiplier=function(_, skill)
    assert(skill == 'handtohand'); referenceReads = referenceReads + 1; return perkMultiplier
end}
local function localRequire(name) return moduleMap[name] or require(name) end
local function loadModule(path)
    local fn = assert(loadfile(path)); setfenv(fn, setmetatable({require=localRequire}, {__index=_G})); return fn()
end
moduleMap['scripts.Requiem.sneak_attack'] = loadModule('scripts/Requiem/sneak_attack.lua')
moduleMap['scripts.Requiem.sneak_attack_combat'] = loadModule('scripts/Requiem/sneak_attack_combat.lua')
local env = {Actor=Actor, NPC=NPC, Creature=Creature, Player=Player, Weapon=Weapon,
    core=core, I=I, self=victim, balance=balance, pure=pure, derived=derived, DEBUG_LOGGING=false,
    require=localRequire, rescuedAttacks={}, glancingAttacks={}, damageInfoByAttack={},
    getWeaponSkillValue=function(a) return a.skill end}
env.clamp = compile(between(source, 'local function clamp(value, low, high)',
    '-- v0.49: player/NPC melee charge'), 'clamp', env)
env.classifyMeleeAttack = compile(between(source, 'local attackModeCfg = balance.combat.attackModes',
    'local function getActorAttribute'), 'classifyMeleeAttack', env)
local attributes = compile(between(source, 'local function getActorAttribute',
    'local function getNativeStrengthDamageMultiplier'), '{strength=getStrength,agility=getAgility}', env)
env.getStrength, env.getAgility = attributes.strength, attributes.agility
env.getHandToHandFlatBonus = compile(between(source, 'local function getHandToHandFlatBonus',
    'local function resolveArmorRecord'), 'getHandToHandFlatBonus', env)
local function configConsumers()
    return compile(between(source, 'local UNARMED_FATIGUE_DAMAGE_SCALE', '-- v0.15 Unarmored'),
        '{reference=UNARMED_REFERENCE_SKILL_EQUIVALENT,health=UNARMED_HEALTH_DAMAGE_SCALE}', env)
end
local consumed = configConsumers()
env.UNARMED_REFERENCE_SKILL_EQUIVALENT = consumed.reference
env.UNARMED_HEALTH_DAMAGE_SCALE = consumed.health
near(consumed.reference, cfg.referenceSkillEquivalent); near(consumed.health, cfg.healthDamageScale)
-- Re-evaluating the production declarations with changed central settings must
-- change both consumers. A literal or a disconnected setting fails this check.
local savedReference, savedScale = cfg.referenceSkillEquivalent, cfg.healthDamageScale
cfg.referenceSkillEquivalent, cfg.healthDamageScale = 80, .4
local changed = configConsumers(); near(changed.reference,80); near(changed.health,.4)
cfg.referenceSkillEquivalent, cfg.healthDamageScale = savedReference, savedScale
local normalizerSource = between(source, 'local function normalizeHumanUnarmedDamage',
    'local function convertFailedUnarmedAttack')
assert(not normalizerSource:find('UNARMED_FATIGUE_DAMAGE_SCALE',1,true),
    'current Health-only route depends on disabled legacy fatigue tuning')
local h2h = compile(between(source, 'local function isHumanUnarmedAttack', 'local function logUnarmedContact'),
    '{normalize=normalizeHumanUnarmedDamage,charge=getHandToHandDamageForCharge}', env)
local function effect(a, key, value) a.effects[assert(defs[key]).id] = value end
local function attack(a, charge, damage)
    return {attacker=a or player, sourceType='melee', type=0, successful=true,
        strength=charge or 0, damage=damage or {fatigue=125}, hitPos={x=0,y=0,z=65}}
end
local function normalize(a)
    local resourceCount, reads = resourceWrites, referenceReads
    local damage = a and a.damage
    h2h.normalize(a)
    assert(resourceWrites == resourceCount and (not a or a.damage == damage),
        'normalization replaced resources or the existing damage container')
    return referenceReads - reads
end
local function expected(a, mode)
    return (cfg.referenceSkillEquivalent * gmsts.fMaxHandToHandMult * perkMultiplier
        * (1 + pure.effectMagnitude(a,'allMeleeDamage') / 100) * cfg.healthDamageScale
        + derived.strengthHandToHandFlatBonus(a.strength) + pure.effectMagnitude(a,'handToHandDamage')) * mode
end
local threshold = balance.combat.attackModes.powerHoldSeconds / balance.combat.attackModes.nativeFullChargeSeconds
for _, a in ipairs({player,npc}) do
    for _, strength in ipairs({30,60,80}) do
        a.strength = strength
        for _, percent in ipairs({0,10,50}) do
            effect(a,'allMeleeDamage',percent); effect(a,'handToHandDamage',5)
            for _, charge in ipairs({0,.1,threshold-.00001,threshold,.9,1}) do
                local isPower = charge >= threshold
                local mode = isPower and balance.combat.attackModes.powerDamageMultiplier
                    or balance.combat.attackModes.normalDamageMultiplier
                local synthetic = isPower and balance.combat.attackModes.powerSyntheticStrength
                    or balance.combat.attackModes.normalSyntheticStrength
                for _, payload in ipairs({{fatigue=1},{fatigue=125},{health=1},{health=500},
                    {health=40,fatigue=125},{health=0,fatigue=125},{health=40,fatigue=0}}) do
                    local hit = attack(a,charge,payload)
                    assert(normalize(hit)==1, 'one eligible hit must read its fixed reference once')
                    near(hit.damage.health,expected(a,mode)); near(hit.damage.fatigue,0)
                    near(hit.strength,synthetic); assert(hit.successful)
                    assert(env.damageInfoByAttack[hit]==nil,'H2H invented an armed normalization baseline')
                end
            end
        end
    end
    -- Raw H2H skill and the incoming native magnitude cannot change this
    -- fixed reference. Standing and fallen native resource routes agree.
    a.strength=30; a.effects={}
    for _, skill in ipairs({0,5,100,250}) do
        a.skill=skill
        local standing=attack(a,0,{fatigue=125}); victim.fallen=false; normalize(standing)
        local fallen=attack(a,0,{health=125}); victim.fallen=true; normalize(fallen)
        near(standing.damage.health,12.5); near(fallen.damage.health,12.5)
        near(standing.damage.fatigue,0); near(fallen.damage.fatigue,0)
    end
    victim.fallen=false
end
-- Percent grows only the reference; Strength and flat item bonuses stay flat.
player.strength=80; effect(player,'handToHandDamage',5); effect(player,'allMeleeDamage',50)
local withPercent=attack(player,0); normalize(withPercent)
effect(player,'allMeleeDamage',0)
local withoutPercent=attack(player,0); normalize(withoutPercent)
near(withPercent.damage.health-withoutPercent.damage.health,6.25)
near(withoutPercent.damage.health,12.5+10+5)
perkMultiplier=2
local perkHit=attack(player,0); normalize(perkHit); near(perkHit.damage.health,25+10+5)
perkMultiplier=1
-- A different native minimum/longer continuous charge inside a mode cannot
-- grow the normalized maximum-reference hit.
gmsts.fMinHandToHandMult=.01
local minimum=attack(player,.1); normalize(minimum); near(minimum.damage.health,withoutPercent.damage.health)
gmsts.fMinHandToHandMult=.1

local function unchanged(hit)
    local fields = {}; if hit and hit.damage then for k,v in pairs(hit.damage) do fields[k]=v end end
    local successful, strength = hit and hit.successful, hit and hit.strength
    assert(normalize(hit)==0,'excluded contact consumed a positive reference')
    if not hit then return end
    assert(hit.successful==successful and hit.strength==strength)
    if hit.damage then
        for k,v in pairs(fields) do assert(hit.damage[k]==v,k..' changed on excluded contact') end
        for k,v in pairs(hit.damage) do assert(fields[k]==v,k..' fabricated on excluded contact') end
    end
end
unchanged(nil)
for _, payload in ipairs({{}, {health=0}, {fatigue=0}, {health=0,fatigue=0},
    {health=-10,fatigue=-5}, {health='100',fatigue=false}, {magicka=20}}) do
    unchanged(attack(player,1,payload))
end
for _, field in ipairs({'successful','damage','attacker'}) do
    local hit=attack(player,1)
    if field=='successful' then hit.successful=false else hit[field]=nil end
    unchanged(hit)
end
for _, kind in ipairs({'ranged','spell','enchantment','shield-charge'}) do
    local hit=attack(player,1); hit.sourceType=kind; unchanged(hit)
end
local armed=attack(player,1); armed.weapon={weapon=true,record={type=0}}; unchanged(armed)
unchanged(attack(creature,1))
for _, a in ipairs({player,npc}) do
    a.werewolf=true; unchanged(attack(a,1)); a.werewolf=false
    for _, quality in ipairs({env.rescuedAttacks,env.glancingAttacks}) do
        local hit=attack(a,1); quality[hit]={unarmed=true}; unchanged(hit); quality[hit]=nil
    end
end
report('PASS H2H Health-only: actual config/normalizer, Player/NPC, normal/power charge quantization, standing/fallen equality, STR/flat/percent isolation, native-skill invariance, zero/failed/god-block payload and actor/source/quality gates')

-- Register the actual production H2H callback once and the existing Sneak
-- observer in their actual order, then dispatch to the installed stock tail.
-- Other armor/difficulty owners are deliberately counting/scaling boundaries;
-- the test proves one pass through those boundaries, not native armor balance.
local handlers = {}
I.Combat.addOnHitHandler = function(fn) handlers[#handlers+1]=fn end
local sneakRegistration = between(source,
    'I.Combat.addOnHitHandler(function(attack)\n    local info = damageInfoByAttack[attack]',
    'I.Combat.addOnHitHandler(applyHumanoidCreatureUnarmedItemBonuses)')
compile(sneakRegistration,'true',env)
local registration = 'I.Combat.addOnHitHandler(normalizeHumanUnarmedDamage)'
local _, occurrences = source:gsub('I%.Combat%.addOnHitHandler%(normalizeHumanUnarmedDamage%)','')
assert(occurrences==1,'H2H normalization registered more than once')
env.normalizeHumanUnarmedDamage=h2h.normalize
compile(registration,'true',env); assert(#handlers==2)
local snapshot = {state='UNAWARE',awarenessScore=0,visualContact=false}
local profile = {sneaking=true,perks={deftStrike=true,anatomicalLore=true}}
I.RequiemStealthObserver = {getAwarenessSnapshot=function() return snapshot end,
    getPlayerStealthProfile=function() return profile end}
local sneakOwner = moduleMap['scripts.Requiem.sneak_attack_combat']
local direct=attack(player,0); normalize(direct)
local before=direct.damage.health
local sneak=sneakOwner.apply(victim,direct,I,nil)
assert(sneak.eligible and sneak.nativeCriticalStatus=='no-baseline' and sneak.damageApplied==false)
assert(sneak.deftWeaponEligible==false and sneak.armorPenetrationPercent==0)
near(direct.damage.health,before); assert(#player.events==0,'H2H invented a Sneak damage receipt')

local nativePath = (os.getenv('REQUIEM_OPENMW_RESOURCES') or '/Applications/OpenMW.app/Contents/Resources/resources')
    ..'/vfs-mw/scripts/omw/combat/local.lua'
local nativeSource=read(nativePath)
local armorCalls,difficultyCalls,commits,dispatches,sounds,blood=0,0,0,0,0,0
local armorScale,difficultyScale,inside,engineGodMode=1,1,false,false
I.Combat.applyArmor=function(hit) armorCalls=armorCalls+1; hit.damage.health=(hit.damage.health or 0)*armorScale end
I.Combat.adjustDamageForDifficulty=function(hit)
    difficultyCalls=difficultyCalls+1; hit.damage.health=(hit.damage.health or 0)*difficultyScale
end
core.sound={playSound3d=function(id) if id=='Health Damage' then sounds=sounds+1 end end}
I.Combat.spawnBloodEffect=function() blood=blood+1 end
Actor._onHit=function(_, hit)
    commits=commits+1
    if hit.successful and not engineGodMode then
        victim.healthValues.current=victim.healthValues.current-(hit.damage.health or 0)
        victim.fatigueValues.current=victim.fatigueValues.current-(hit.damage.fatigue or 0)
        victim.magickaValues.current=victim.magickaValues.current-(hit.damage.magicka or 0)
    end
end
local nativeTail=compile(assert(nativeSource:match('(local function onHit%b().-)\nI.Combat.addOnHitHandler')),
    'onHit',{Actor=Actor,Player=Player,I=I,self=victim,core=core,
        godMode=function() return engineGodMode end,
        getDamage=function(hit,key) return hit.damage and hit.damage[key] or 0 end})
I.Combat.onHit=function(hit)
    assert(not inside,'normalization recursively dispatched a second onHit')
    inside=true; dispatches=dispatches+1
    for index=#handlers,1,-1 do handlers[index](hit) end
    nativeTail(hit); inside=false
end
player.strength=30; player.effects={}
local function commit(a,charge,payload,expectedDamage)
    local priorHealth,priorFatigue,priorMagicka=victim.healthValues.current,victim.fatigueValues.current,victim.magickaValues.current
    local priorDispatch,priorCommit,priorArmor,priorDifficulty=dispatches,commits,armorCalls,difficultyCalls
    local hit=attack(a,charge,payload); local damage=hit.damage
    I.Combat.onHit(hit)
    assert(dispatches==priorDispatch+1 and commits==priorCommit+1,'one native contact committed twice')
    assert(armorCalls==priorArmor+1 and difficultyCalls==priorDifficulty+1,'stock physical boundaries did not run once')
    assert(hit.damage==damage and env.damageInfoByAttack[hit]==nil)
    near(priorHealth-victim.healthValues.current,expectedDamage)
    near(victim.fatigueValues.current,priorFatigue); near(victim.magickaValues.current,priorMagicka)
    return hit
end
for _, a in ipairs({player,npc}) do
    a.strength=30; a.effects={}
    victim.fallen=false; commit(a,0,{fatigue=125},12.5)
    victim.fallen=true; commit(a,0,{health=125},12.5)
    victim.fallen=false; commit(a,1,{fatigue=125},18.75)
end
armorScale=.5; difficultyScale=.75
local defended=commit(player,0,{fatigue=125},12.5*.5*.75)
near(defended.damage.health,12.5*.5*.75)
armorScale=0; commit(player,0,{fatigue=125},0) -- downstream full block cannot be revived
armorScale=1; difficultyScale=1
commit(player,1,{health=0,fatigue=0},0) -- already-zero incoming block/god payload
local positiveSounds,positiveBlood=sounds,blood
engineGodMode=true
local healthBefore=victim.healthValues.current
local godHit=attack(player,0,{health=0,fatigue=0}); local priorArmor,priorDifficulty=armorCalls,difficultyCalls
I.Combat.onHit(godHit)
near(victim.healthValues.current,healthBefore); assert(armorCalls==priorArmor and difficultyCalls==priorDifficulty)
engineGodMode=false
local missed=attack(player,0,{health=0,fatigue=0}); missed.successful=false
I.Combat.onHit(missed); near(victim.healthValues.current,healthBefore)
assert(sounds==positiveSounds and blood==positiveBlood,'zero/failed payload fabricated Health presentation')
assert(resourceWrites==0 and sounds==7 and blood==7,
    'normalizer wrote resources or stock positive-Health presentation duplicated')
report('PASS H2H consumers: actual shared Sneak no-baseline/no fabricated Deft AP or damage; single registered callback and installed OpenMW tail, one armor/difficulty/commit, zero Fatigue resource drain, Guard0/god/failed gates and one Health sound/blood per positive hit')
