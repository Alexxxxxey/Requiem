-- Execute the actual Combat normalization -> Impact boundary. Never manufacture
-- weaponSubtype metadata: this is the boundary omitted by earlier math models.
local function read(path)
    local f=assert(io.open(path));local text=f:read('*a');f:close();return text
end
local function between(source,first,last)
    local a=assert(source:find(first,1,true),first)
    local b=assert(source:find(last,a+#first,true),last)
    return source:sub(a,b-1)
end
local function near(actual,expected)
    assert(math.abs(actual-expected)<1e-8,tostring(actual)..' ~= '..tostring(expected))
end
local balance=require('scripts.Requiem.balance_config')
local slot={}
for index,key in ipairs({'Helmet','Cuirass','Greaves','Boots','LeftPauldron','RightPauldron',
    'LeftGauntlet','RightGauntlet','CarriedLeft'})do slot[key]=index end
local weaponTypes={}
for index,key in ipairs({'ShortBladeOneHand','LongBladeOneHand','LongBladeTwoHand','BluntOneHand',
    'BluntTwoClose','BluntTwoWide','SpearTwoWide','AxeOneHand','AxeTwoHand',
    'MarksmanBow','MarksmanCrossbow','MarksmanThrown','Arrow','Bolt'})do weaponTypes[key]=index-1 end
local records={}
local Player={objectIsInstance=function(a)return a and a.player==true end}
local NPC={objectIsInstance=function(a)return a and not a.creature end,stats={skills={}}}
local Creature={objectIsInstance=function(a)return a and a.creature==true end}
local Actor={EQUIPMENT_SLOT=slot,getEquipment=function(a)return a.equipment end,
    isSwimming=function()return false end,
    getPathfindingAgentBounds=function()return {halfExtents={x=1,y=1,z=55454}}end,
    activeEffects=function()return {getEffect=function()return {magnitude=0}end}end,
    stats={dynamic={fatigue=function()return {base=100,current=100,modifier=0}end}}}
local Weapon={TYPE=weaponTypes,objectIsInstance=function(item)return item and item.weapon==true end,
    record=function(item)return records[type(item)=='string' and item or item.recordId]end}
local types={Actor=Actor,Player=Player,NPC=NPC,Creature=Creature,Weapon=Weapon,
    Armor={TYPE={Shield='shield'},objectIsInstance=function(item)return item and item.armor end,
        record=function(item)return item end}}
local I={Combat={ATTACK_SOURCE_TYPES={Melee='melee',Ranged='ranged',Magic='magic'},
    ATTACK_TYPES={Chop=0,Slash=1,Thrust=2}},RequiemPerks={isActive=function()return false end}}
package.loaded['openmw.types']=types
package.loaded['openmw.interfaces']=I
package.loaded['scripts.Requiem.armor_class']={getSkillId=function()return 'heavyarmor' end}
package.loaded['scripts.Requiem.equipment_stats']={getLogicalWeight=function(item)return item.weight end}
package.loaded['scripts.Requiem.skill_model']={canonical=function(id)return id end}
local origins={['$poisoned_volendrung']='$tempered_volendrung'}
local sections={RequiemWeaponPoisonCache={origins=origins,items={},coats={},recordTokens={}},
    RequiemSmithingUpgradeCache={entries={},variants={['$tempered_volendrung']={
        originalRecordId='dwarven_hammer_volendrung',multiplier=1.2}}}}
package.loaded['openmw.storage']={globalSection=function(name)
    return {getCopy=function(_,key)return assert(sections[name],name)[key]end}
end}
-- Damage-scaling public collaborators are neutral fixtures. Classification,
-- both real profile tables, attack modes, record range and Impact are production.
package.loaded['scripts.Requiem.directional_melee']={multiplier=function()return 1 end}
package.loaded['scripts.Requiem.explicit_skill_effects']={
    attackDamageMultiplier=function()return 1 end,
    powerAttackDamageMultiplier=function()return 1 end,
    runningMeleeDamageMultiplier=function()return 1 end}
local impact=require('scripts.Requiem.impact_model')
local smithing=require('scripts.Requiem.smithing_upgrade_cache')
local victim={equipment={},type=NPC}
local source=read('scripts/Requiem/combat.lua')
local env=setmetatable({Actor=Actor,types=types,Weapon=Weapon,I=I,balance=balance,Player=Player,self=victim,
    rescuedAttacks={},glancingAttacks={},damageInfoByAttack={},playerMeleeOffenseSnapshot={},
    clamp=function(value,low,high)return math.max(low,math.min(high,value))end,
    equipmentRuntime={detectWeaponMaterial=function()return 'test',1 end,
        getTargetWeaponMax=function()return 100 end},
    getNativeStrengthDamageMultiplier=function()return 1 end,
    getMeleeAttributeDamageData=function()return 1,0,'Strength',30 end,
    getSmithingTemperingMultiplier=smithing.multiplier,
    getAttackTypeName=function(attackType)return tostring(attackType)end,
    logDamageNormalization=function()end}, {__index=_G})
local body=between(source,'local WEAPON_PROFILES = {}','-- Weapon material lookup is centralized')
    ..between(source,'local attackModeCfg = balance.combat.attackModes or {}','local function getActorAttribute(')
    ..between(source,'local function getRecordAttackRange(','equipmentRuntime.detectWeaponMaterial = function(')
    ..between(source,'local function normalizeMeleeDamage(','\ngetWeaponConditionMultiplier = function(')
    ..'\nreturn normalizeMeleeDamage'
local load=assert(loadstring(body,'@actual Combat normalization for Impact regression'))
setfenv(load,env)
local normalize=load()
local function item(id,weaponType)
    records[id]={id=id,type=weaponType,name='Same localized name',model='same-model.nif',
        chopMinDamage=100,chopMaxDamage=100,slashMinDamage=100,slashMaxDamage=100,
        thrustMinDamage=100,thrustMaxDamage=100}
    return {id='object:'..id,recordId=id,weapon=true,isValid=function()return true end}
end
local function attack(weapon,mode,player)
    local attacker={equipment={},player=player,type=player and Player or NPC}
    return {successful=true,sourceType='melee',attacker=attacker,weapon=weapon,
        type=I.Combat.ATTACK_TYPES.Chop,strength=mode=='POWER' and 1 or 0,damage={health=10}}
end
local function normalizedResult(weapon,mode,player)
    local a=attack(weapon,mode,player)
    normalize(a)
    local info=assert(env.damageInfoByAttack[a],'normalization did not produce metadata')
    assert(info.attackMode==mode)
    -- Use the actual normalized damage as the input and keep health impact at
    -- 10%, isolating the family rating from unrelated damage balance.
    local result=impact.calculateOrdinaryStagger(victim,a,info,a.damage.health,a.damage.health*10)
    return result,a,info
end
local families={
    {'ShortBladeOneHand','shortblade_1h',.55}, {'LongBladeOneHand','sword_1h',.80},
    {'LongBladeTwoHand','greatsword_2h',1.10}, {'BluntOneHand','mace_1h',1.05},
    {'BluntTwoClose','warhammer_2h',1.40}, {'BluntTwoWide','staff_2h',.95},
    {'SpearTwoWide','spear_2h',1.00}, {'AxeOneHand','waraxe_1h',.95},
    {'AxeTwoHand','battleaxe_2h',1.25},
}
math.random=function()error('physical classification used randomness')end
for _,family in ipairs(families)do
    local weapon=item('test_'..family[2],weaponTypes[family[1]])
    for _,player in ipairs({false,true})do
        for _,mode in ipairs({'NORMAL','POWER'})do
            local result,a,info=normalizedResult(weapon,mode,player)
            assert(info.weaponSubtype==family[2],family[1]..' lost subtype in actual normalizer')
            assert(result.weaponKey==family[2],family[1]..' became '..result.weaponKey)
            near(result.weaponRating,family[3])
            near(result.force,family[3]*(mode=='POWER' and 1.35 or .65))
            -- Native record fallback must also classify externally reconstructed
            -- attacks lacking normalization metadata, without class-name guesses.
            for _,fallbackInfo in ipairs({false,{attackMode=mode},
                {weaponClass='Unrecognized localized family',attackMode=mode}})do
                local fallback=impact.calculateOrdinaryStagger(victim,a,fallbackInfo or nil,10,100)
                assert(fallback.weaponKey==family[2],family[1]..' native fallback failed')
                near(fallback.weaponRating,family[3])
            end
        end
    end
end
local hammer=item('dwarven_hammer_volendrung',weaponTypes.BluntTwoClose)
local tempered=item('$tempered_volendrung',weaponTypes.BluntTwoClose)
local poisoned=item('$poisoned_volendrung',weaponTypes.BluntTwoClose)
local foreign=item('foreign_volendrung',weaponTypes.BluntTwoClose)
for _,weapon in ipairs({hammer,tempered,poisoned})do
    for _,player in ipairs({false,true})do
        local ordinary,_,info=normalizedResult(weapon,'NORMAL',player)
        assert(info.weaponSubtype=='warhammer_2h' and ordinary.weaponKey=='warhammer_2h')
        near(ordinary.weaponRating,1.4);near(ordinary.artifactStaggerMultiplier,1.5)
        near(ordinary.force,1.365)
        local power,a,powerInfo=normalizedResult(weapon,'POWER',player)
        near(power.force,2.835)
        local knockdown=assert(impact.calculateArtifactKnockdown(victim,a,powerInfo,power.rawForce))
        near(knockdown.sourceForceMultiplier,1.5);near(knockdown.force,4.2525)
        assert(not impact.calculateArtifactKnockdown(victim,a,info,ordinary.rawForce))
        if weapon~=hammer then near(info.conditionMultiplier,1.2)end
    end
end
local foreignResult=normalizedResult(foreign,'NORMAL',true)
assert(foreignResult.weaponKey=='warhammer_2h' and not foreignResult.artifactWeaponKey)
near(foreignResult.force,.91)
local function rawResult(a,info)
    return impact.calculateOrdinaryStagger(victim,a,info,10,100)
end
local unarmed=attack(nil,'NORMAL',true)
normalize(unarmed);assert(not env.damageInfoByAttack[unarmed])
assert(rawResult(unarmed).weaponKey=='unarmed');near(rawResult(unarmed).weaponRating,.5)
local creature=attack(nil,'NORMAL',false);creature.attacker.creature=true
assert(rawResult(creature).weaponKey=='creature');near(rawResult(creature).weaponRating,1)
for _,ranged in ipairs({{'MarksmanBow','bow',.45},{'MarksmanCrossbow','crossbow',.85},
    {'MarksmanThrown','thrown',balance.combat.impact.staggerWeaponRatings.thrown}})do
    local a=attack(item('ranged_'..ranged[2],weaponTypes[ranged[1]]),'POWER',true)
    a.sourceType='ranged';normalize(a);assert(not env.damageInfoByAttack[a])
    local result=rawResult(a)
    assert(result.weaponKey==ranged[2] and result.mode=='RANGED')
    near(result.weaponRating,ranged[3]);near(result.modeMultiplier,1)
end
local unknown=attack(item('unsupported_native_type',999),'NORMAL',false)
normalize(unknown);assert(not env.damageInfoByAttack[unknown])
assert(rawResult(unknown).weaponKey=='unknown');near(rawResult(unknown).weaponRating,1)
unknown.weapon={weapon=false}
assert(rawResult(unknown).weaponKey=='unknown')
print('PASS: actual normalization -> Impact classifies all 9 melee families for NPC/player; Volendrung 1.4 and artifact multipliers once; poison/temper/native fallback; unarmed/creature/ranged/unknown preserved')
