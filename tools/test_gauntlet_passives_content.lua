-- All22 reviewed armored hand sources through actual LOAD, learning and
-- Combat helpers. Native equip/learning/save gameplay remains UNTESTED.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function copy(value)
    if type(value)~='table'then return value end
    local out={};for key,item in pairs(value)do out[key]=copy(item)end;return out
end
local function equal(a,b)
    if type(a)~=type(b)then return false end;if type(a)~='table'then return a==b end
    for key,value in pairs(a)do if not equal(value,b[key])then return false end end
    for key in pairs(b)do if a[key]==nil then return false end end;return true
end
local function compile(body,env)
    local fn=assert(loadstring(body));setfenv(fn,setmetatable(env,{__index=_G}));return fn()
end
local function between(text,first,last)
    local start=assert(text:find(first,1,true),first)
    return text:sub(start,assert(text:find(last,start+#first,true),last)-1)
end
local function near(actual,wanted)
    assert(type(actual)=='number'and math.abs(actual-wanted)<1e-7,
        debug.traceback(tostring(actual)..' ~= '..tostring(wanted)))
end
local balance=require('scripts.Requiem.balance_config')
local allGauntlets=assert(balance.enchantingMvp.gauntletPassives)
local defs=balance.pureBonuses.effects
local expected={
    {'left cloth horny fist bracer',9,'dynamic horny fist_en','requiem_horn_cloth_l_en',2},
    {'right cloth horny fist bracer',10,'dynamic horny fist_en','requiem_horn_cloth_r_en',2},
    {'left_horny_fist_gauntlet',6,'dynamic horny fist_en','requiem_horn_netch_l_en',2},
    {'right horny fist gauntlet',7,'dynamic horny fist_enu','requiem_horn_netch_r_en',2},
    {'lbonemold brace of horny fist',9,'dynamic horny fist_en','requiem_horn_bone_l_en',2},
    {'rbonemold bracer of horny fist',10,'dynamic horny fist_en','requiem_horn_bone_r_en',2},
    {'gauntlet _horny_fist_l',6,'masterful horny fist_en','requiem_horn_netch_hi_l_en',3},
    {'gauntlet_horny_fist_r',7,'masterful horny fist_en','requiem_horn_netch_hi_r_en',3},
    {'left gauntlet of the horny fist',6,'masterful horny fist_en','requiem_horn_chitin_l_en',3},
    {'right gauntlet of horny fist',7,'masterful horny fist_en','requiem_horn_chitin_r_en',3},
}
local group={profiles={}}
local hornyIds={};for _,row in ipairs(expected)do hornyIds[row[1]]=true end
for _,p in ipairs(allGauntlets.profiles)do if hornyIds[p.recordId]then group.profiles[#group.profiles+1]=p end end
assert(#allGauntlets.profiles==22 and#group.profiles==10 and defs.handToHandDamage.unit=='flat'
    and defs.handToHandDamage.id=='requiem_fortify_hand_to_hand_damage')
local profiles,targets={},{}
for _,p in ipairs(group.profiles)do
    assert(not profiles[p.recordId]and not targets[p.enchantmentId])
    profiles[p.recordId],targets[p.enchantmentId]=p,true
end
for _,row in ipairs(expected)do
    local p=assert(profiles[row[1]])
    assert(p.sourceFile=='Morrowind.esm'and p.sourceArmorType==row[2]and not p.sourceClothingType)
    assert(p.sourceEnchantmentId==row[3]and p.enchantmentId==row[4]and#row[4]<=31)
    assert(p.disenchantable==true and p.reason=='reviewed-ordinary-passive'
        and p.trigger=='constant'and p.teaches=='hand_to_hand_damage')
    assert(equal(p.effects,{{key='handToHandDamage',magnitude=row[5]}}))
end
for _,family in ipairs({'glovePassives','sanguineArtifacts','unenchantedArmor'})do
    for _,p in ipairs(balance.enchantingMvp[family].profiles)do assert(not profiles[p.recordId])end
end
assert(not profiles.wraithguard and not profiles.wraithguard_jury_rig
    and not profiles.indoril_almalexia_gauntlet_l and not profiles.indoril_almalexia_gauntlet_r)

local source=read('scripts/Requiem/content.lua')
local pureBody=between(source,'local function registerPureEffect','local function registerBlindPenaltyEffect')
local wornBody=between(source,'local function registerWornItemPassives','local function registerTestSpell')
local localization=compile('return '..assert(source:match('local effectLocalization = (%b{})')), {})
local loadBody=assert(source:match('local function onContentFilesLoaded%b()(.*)'))
assert(assert(loadBody:find('registerPureEffect(key, def)',1,true))
    <assert(loadBody:find('registerGauntletPassives()',1,true)))
assert(assert(loadBody:find('registerGreavesPassives()',1,true))
    <assert(loadBody:find('registerGauntletPassives()',1,true)))
local function native(magnitude)
    return{id='fortifyskill',affectedSkill='handtohand',range=0,area=0,duration=30,
        magnitudeMin=magnitude,magnitudeMax=magnitude}
end
local visible,magic
for _,language in ipairs({'ru','en'})do
    local strings={}
    for key,value in ('\n'..read('l10n/Requiem/'..language..'.yaml')):gmatch('\n([%w_]+): "([^\n]*)"')do
        assert(not strings[key]);strings[key]=value
    end
    local templates={fortifyattack={id='fortifyattack'},fortifymagicka={id='fortifymagicka'}}
    local originals={
        ['dynamic horny fist_en']={id='dynamic horny fist_en',type=2,cost=11,charge=55,isAutocalc=true,effects={native(7)}},
        ['dynamic horny fist_enu']={id='dynamic horny fist_enu',type=2,cost=11,charge=55,isAutocalc=true,effects={native(7)}},
        ['masterful horny fist_en']={id='masterful horny fist_en',type=2,cost=14,charge=70,isAutocalc=true,effects={native(9)}},
        ['dynamic horny fist_enuse']={id='dynamic horny fist_enuse',type=2,cost=11,charge=55,isAutocalc=true,effects={native(7)}},
        foreign_en={id='foreign_en',type=2,effects={{id='restorehealth',range=0,magnitudeMin=7,magnitudeMax=7}}},
        unreviewed_hand_en={id='unreviewed_hand_en',type=3,effects={{id='resistfire',range=0,magnitudeMin=10,magnitudeMax=10}}},
    }
    local enchants={};for id,record in pairs(originals)do enchants[id]=record end
    local before=copy(originals)
    local content={magicEffects={records=templates},enchantments={records=enchants,TYPE={ConstantEffect=3}},
        spells={records={}},potions={records={}},ingredients={records={}},RANGE={Self=0}}
    local fixtureBalance=setmetatable({enchantingMvp={gauntletPassives=group}},{__index=balance})
    local env={balance=fixtureBalance,content=content,pureEffects=defs,effectLocalization=localization,
        L=function(key)return assert(strings[key],key)end,LPreferred=function(key)return assert(strings[key],key)end,
        requiemDebugEnabled=function()return false end}
    assert(compile(pureBody..'\nreturn registerPureEffect',env)('handToHandDamage',defs.handToHandDamage))
    local effect=assert(templates[defs.handToHandDamage.id]);local loc=assert(localization.handToHandDamage)
    assert(effect.name==strings[loc.name]and effect.description==strings[loc.description])
    assert(effect.hasMagnitude and effect.hasDuration and not effect.harmful
        and not effect.hasAttribute and not effect.hasSkill)
    assert(compile(wornBody..'\nreturn registerGauntletPassives',env)()==10)
    local installed={}
    for _,row in ipairs(expected)do
        local record=assert(enchants[row[4]]);installed[row[4]]=record
        assert(record.template==originals[row[3]]and record.type==3 and not record.isAutocalc
            and record.cost==0 and record.charge==0 and#record.effects==1)
        local actual=record.effects[1]
        assert(actual.id==defs.handToHandDamage.id and actual.range==0 and actual.area==0 and actual.duration==0)
        assert(actual.magnitudeMin==row[5]and actual.magnitudeMax==row[5])
        assert(not actual.affectedAttribute and not actual.affectedSkill
            and actual.id~='reflect'and actual.id~='fortifyskill')
    end
    for id,record in pairs(originals)do assert(enchants[id]==record and equal(record,before[id]),id)end
    package.loaded['openmw.content']=content
    package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
    dofile('scripts/Requiem/pure_bonus_migration.lua').engineHandlers.onContentFilesLoaded()
    for id,record in pairs(installed)do assert(enchants[id]==record,'Later pure migration changed Horny Fist source')end
    for id,record in pairs(originals)do assert(enchants[id]==record and equal(record,before[id]),id)end
    visible,magic=enchants,templates
end
report('PASS: actual LOAD/RUEN registers10 distinct constant Self sources, weak2/strong3, zero charge/use/native skill; native7/9 source rows, unused ENCH/unreviewed hand/foreign records and later migration preserved')

local records,sections={},{}
package.loaded['openmw.storage']={globalSection=function(name)
    sections[name]=sections[name]or{};return{get=function(_,key)return sections[name][key]end,
        getCopy=function(_,key)return copy(sections[name][key])end}
end}
local function typeApi(kind)return{objectIsInstance=function(item)
    return item and records[item.recordId]and records[item.recordId].kind==kind end,
    record=function(item)return records[item.recordId]end,TYPE={}}end
local types={Weapon=typeApi('weapon'),Armor=typeApi('armor'),Clothing=typeApi('clothing'),
    Book=typeApi('book'),Miscellaneous=typeApi('misc'),Creature={},Item={}}
types.Weapon.TYPE={MarksmanBow=9,MarksmanThrown=11,Arrow=12,Bolt=13}
types.Armor.TYPE={LGauntlet=6,RGauntlet=7,LBracer=9,RBracer=10,Greaves=4,Boots=5,Shield=8,LPauldron=2,RPauldron=3}
types.Clothing.TYPE={Shoes=1,Robe=4,Ring=8,Amulet=9,LGlove=6,RGlove=5}
package.loaded['openmw.types']=types;package.loaded['openmw.interfaces']={}
package.loaded['openmw.core']={magic={enchantments={records=visible},effects={records=magic},
    ENCHANTMENT_TYPE={ConstantEffect=3,CastOnUse=2},RANGE={Self=0,Touch=1,Target=2}}}
local rules=require('scripts.Requiem.enchanting_rules')
local excluded=dofile('tools/fixtures/enchantment_transfer_exclusions.lua').excluded
local function plan(id,p,mutate)
    local rec={id=id,kind='armor',type=p.sourceArmorType,enchant=p.enchantmentId,mwscript='',enchantCapacity=20}
    if mutate then mutate(rec)end;records[id]=rec
    return assert(rules.disenchantPlan({recordId=id,count=1,isValid=function()return true end}))
end
for _,row in ipairs(expected)do
    local p=profiles[row[1]];local result=plan(row[1],p)
    assert(result.allowed and#result.teaches==1 and result.teaches[1]=='hand_to_hand_damage')
    local derived='Generated:horn:'..row[1];local cache=sections.RequiemSmithingUpgradeCache
    cache.variants=cache.variants or{};cache.variants[derived:lower()]={originalRecordId=row[1],multiplier=1.05}
    assert(plan(derived,p).allowed)
    assert(plan('foreign:'..row[1],p).reason=='item-blocked')
    assert(not plan(row[1],p,function(rec)rec.type=4 end).allowed)
    assert(not plan(row[1],p,function(rec)rec.kind='clothing'end).allowed)
    assert(plan(row[1],p,function(rec)rec.mwscript='foreign-script'end).reason=='script-sensitive')
    local original=visible[p.enchantmentId]
    visible[p.enchantmentId]=copy(original);visible[p.enchantmentId].effects[1].magnitudeMax=row[5]+1
    assert(not plan(row[1],p).allowed)
    visible[p.enchantmentId]=copy(original);visible[p.enchantmentId].type=2
    assert(not plan(row[1],p).allowed)
    visible[p.enchantmentId]=original;assert(plan(row[1],p).allowed)
end
report('PASS: actual shared learning admits10 exact ordinary armor sources/registered temper; denies wrong armor subtype/CLOT, copied private ENCH, script-sensitive source, malformed magnitude and active trigger')

-- Reuse the established actual Human H2H/weapon-normalization engine fixture;
-- retain native charge and Health/Fatigue choice for biped Creature contacts.
package.loaded['scripts.Requiem.pure_bonuses']=nil
package.loaded['scripts.Requiem.ward_actor_rules']=nil
local fixtureSource=read('tools/test_all_melee_damage.lua')
local fixture=assert(loadstring(assert(fixtureSource:match('^(.-)\nlocal function weaponAttack'))..[[
return{actor=actor,other=other,pure=pure,env=env,attributes=attributes,normalize=normalize,h2h=h2h,
    Actor=Actor,Player=Player,NPC=NPC,Creature=Creature}
]]))()
fixture.Creature.objectIsInstance=function(a)return a.type==fixture.Creature end
fixture.Creature.record=function(a)return a.record end
fixture.Player.objectIsInstance=function(a)return a.type==fixture.Player end
local combat=read('scripts/Requiem/combat.lua')
local expectedUnarmedConstants={
    UNARMED_REFERENCE_SKILL_EQUIVALENT=assert(tonumber(balance.combat.handToHand.referenceSkillEquivalent)),
    UNARMED_HEALTH_DAMAGE_SCALE=assert(tonumber(balance.combat.handToHand.healthDamageScale)),
    UNARMED_FATIGUE_DAMAGE_SCALE=assert(tonumber(combat:match('local UNARMED_FATIGUE_DAMAGE_SCALE = ([%d%.]+)'))),
}
for constant,value in pairs(expectedUnarmedConstants)do near(fixture.env[constant],value)end
local biped=compile(between(combat,'local function applyHumanoidCreatureUnarmedItemBonuses',
    'local function normalizeHumanUnarmedDamage')..'\nreturn applyHumanoidCreatureUnarmedItemBonuses',fixture.env)
assert(assert(combat:find('I.Combat.addOnHitHandler(applyHumanoidCreatureUnarmedItemBonuses)',1,true))
    <assert(combat:find('I.Combat.addOnHitHandler(normalizeHumanUnarmedDamage)',1,true)))
local function wear(actor,ids)
    actor.effects={}
    for _,id in ipairs(ids or{})do
        for _,effect in ipairs(visible[profiles[id].enchantmentId].effects)do
            actor.effects[effect.id]=(actor.effects[effect.id]or 0)+effect.magnitudeMin
        end
    end
end
local cases={}
for _,row in ipairs(expected)do cases[#cases+1]={ids={row[1]},bonus=row[5]}end
for _,row in ipairs({
    {{'left cloth horny fist bracer','right cloth horny fist bracer'},4},
    {{'left_horny_fist_gauntlet','right horny fist gauntlet'},4},
    {{'lbonemold brace of horny fist','rbonemold bracer of horny fist'},4},
    {{'gauntlet _horny_fist_l','gauntlet_horny_fist_r'},6},
    {{'left gauntlet of the horny fist','right gauntlet of horny fist'},6},
    {{'left_horny_fist_gauntlet','gauntlet_horny_fist_r'},5},
    {{'gauntlet _horny_fist_l','right horny fist gauntlet'},5},
})do cases[#cases+1]={ids=row[1],bonus=row[2]}end
local function fist(actor,charge,damage)
    return{attacker=actor,sourceType='melee',successful=true,strength=charge,
        damage=damage or{health=30,fatigue=17,magicka=9}}
end
for _,actor in ipairs({fixture.actor,fixture.other})do
    for _,case in ipairs(cases)do for _,charge in ipairs({.2,.8})do
        wear(actor);local baseline=fist(actor,charge);fixture.h2h.normalize(baseline)
        wear(actor,case.ids);near(fixture.pure.get(actor).handToHandDamage,case.bonus)
        local attack=fist(actor,charge);biped(attack);fixture.h2h.normalize(attack)
        local _,modeMultiplier=fixture.env.classifyMeleeAttack(charge)
        near(attack.damage.health,baseline.damage.health+case.bonus*modeMultiplier)
        near(baseline.damage.fatigue,0);near(attack.damage.fatigue,0)
        near(attack.damage.magicka,9)
        for _,resource in ipairs({'health','fatigue'})do
            attack=fist(actor,charge,{[resource]=17});fixture.h2h.normalize(attack)
            near(attack.damage.health,baseline.damage.health+case.bonus*modeMultiplier)
            near(attack.damage.fatigue,0)
        end
        -- Real weapon normalization must not receive the flat unarmed bonus.
        for kind=0,8 do
            local function weaponAttack()
                return{attacker=actor,sourceType='melee',successful=true,strength=charge,type=0,
                    weapon={weapon=true,record={id='controlled-weapon',type=kind}},damage={health=100}}
            end
            wear(actor);local ordinary=weaponAttack();fixture.normalize(ordinary)
            wear(actor,case.ids);local armed=weaponAttack();biped(armed)
            fixture.h2h.normalize(armed);fixture.normalize(armed)
            near(armed.damage.health,ordinary.damage.health)
        end
    end end
    wear(actor);near(fixture.pure.get(actor).handToHandDamage,0)
end
local creature={actor=true,type=fixture.Creature,record={isBiped=true},effects={},strength=30,agility=30}
for _,case in ipairs(cases)do for _,charge in ipairs({.2,.8})do
    wear(creature,case.ids);near(fixture.pure.get(creature).handToHandDamage,case.bonus)
    local attack=fist(creature,charge);biped(attack);fixture.h2h.normalize(attack)
    near(attack.damage.health,30+case.bonus);near(attack.damage.fatigue,17+case.bonus)
    near(attack.damage.magicka,9);near(attack.strength,charge)
    attack=fist(creature,charge);attack.weapon={id='native-weapon'};biped(attack);fixture.h2h.normalize(attack)
    near(attack.damage.health,30);near(attack.damage.fatigue,17)
end end
wear(creature);local removed=fist(creature,.2);biped(removed);near(removed.damage.health,30)
wear(creature,cases[1].ids);creature.record.isBiped=false
local animal=fist(creature,.2);biped(animal);near(animal.damage.health,30);near(animal.damage.fatigue,17)
print=report
report('PASS: actual pure/Human H2H/biped consumers apply each2/3, pairs4/6/mixed5 live; Human NORMAL/POWER uses existing flat mode scaling, biped preserves native charge/routes; all9 melee weapon types unaffected, removal/nonbiped boundaries preserved')

local second={
    {id='boneweave gauntlet',kind=6,original='boneweave_en',target='requiem_gauntlet_boneweave_en',
        effects={{id='shield',magnitude=10}},teaches='shield'},
    {id='bonedancer gauntlet',kind=7,original='bonedancer_en',target='requiem_gauntlet_bonedancer_en',
        effects={{key='attackSpeed',magnitude=5}},teaches='attack_speed'},
    {id='gauntlet_of_glory_left',kind=6,original='glory_left_en',target='requiem_gauntlet_glory_l_en',
        effects={{id='shield',magnitude=15}}},
    {id='gauntlet_of_glory_right',kind=7,original='glory_right_en',target='requiem_gauntlet_glory_r_en',
        effects={{key='handToHandDamage',magnitude=5}}},
    {id='indoril_almalexia_gauntlet_l',kind=6,original='her left gauntlet_en',target='requiem_gauntlet_hand_l_en',
        effects={{key='allMeleeDamage',magnitude=5}},teaches='all_melee_damage',master='Tribunal.esm'},
    {id='indoril_almalexia_gauntlet_r',kind=7,original='her right gauntlet_en',target='requiem_gauntlet_hand_r_en',
        effects={{key='attackSpeed',magnitude=5}},teaches='attack_speed',master='Tribunal.esm'},
    {id='gauntlet_fists_l_unique',kind=6,original="randagulf's agility",target='requiem_gauntlet_randagulf_l_en',
        effects={{key='attackSpeed',magnitude=10}}},
    {id='gauntlet_fists_r_unique',kind=7,original="randagulf's strength",target='requiem_gauntlet_randagulf_r_en',
        effects={{key='allMeleeDamage',magnitude=15}}},
}
local wraithEffects={{id='shield',magnitude=10},{id='resistmagicka',magnitude=20},
    {id='resistblightdisease',magnitude=50},{id='resistfire',magnitude=10},
    {id='resistfrost',magnitude=10},{id='resistshock',magnitude=10},{id='resistpoison',magnitude=10}}
for _,row in ipairs({{'wraithguard',7,'wraithguardScript'}, {'wraithguard_jury_rig',6,'ouch_wraithguard'}})do
    second[#second+1]={id=row[1],kind=row[2],script=row[3],original='wraithguard_en',
        target='requiem_gauntlet_wraithguard_en',effects=wraithEffects}
end
for _,row in ipairs({{'slave_bracer_left',9,'requiem_gauntlet_slave_l_en'},
    {'slave_bracer_right',10,'requiem_gauntlet_slave_r_en'}})do
    second[#second+1]={id=row[1],kind=row[2],original='slave_bracer_en',target=row[3],
        effects={{id='silence',magnitude=1}},reason='item-blocked'}
end
local reviewed={};local uniqueEnchants={}
for _,p in ipairs(allGauntlets.profiles)do reviewed[p.recordId]=p;uniqueEnchants[p.enchantmentId]=true end
local distinct=0;for _ in pairs(uniqueEnchants)do distinct=distinct+1 end;assert(distinct==21)
for _,row in ipairs(second)do
    local p=assert(reviewed[row.id])
    assert(p.sourceFile==(row.master or'Morrowind.esm')and p.sourceArmorType==row.kind and not p.sourceClothingType)
    assert(p.sourceEnchantmentId==row.original and p.enchantmentId==row.target and#row.target<=31)
    assert(p.trigger=='constant'and p.disenchantable==(row.teaches~=nil)and p.teaches==row.teaches)
    if row.reason then assert(p.reason==row.reason)end
    assert(equal(p.effects,row.effects),row.id..' approved payload')
end
local function n(id,magnitude,duration,attribute,skill)
    return{id=id,magnitudeMin=magnitude,magnitudeMax=magnitude,range=0,area=0,duration=duration or 0,
        affectedAttribute=attribute,affectedSkill=skill}
end
for _,language in ipairs({'ru','en'})do
    local strings={}
    for key,value in ('\n'..read('l10n/Requiem/'..language..'.yaml')):gmatch('\n([%w_]+): "([^\n]*)"')do strings[key]=value end
    local originals={
        ['dynamic horny fist_en']={id='dynamic horny fist_en',type=2,cost=11,charge=55,effects={native(7)}},
        ['dynamic horny fist_enu']={id='dynamic horny fist_enu',type=2,cost=11,charge=55,effects={native(7)}},
        ['masterful horny fist_en']={id='masterful horny fist_en',type=2,cost=14,charge=70,effects={native(9)}},
        boneweave_en={id='boneweave_en',type=3,effects={n('shield',10,1)}},
        bonedancer_en={id='bonedancer_en',type=3,effects={n('fortifyattribute',5,1,'agility')}},
        glory_left_en={id='glory_left_en',type=2,cost=60,charge=300,effects={n('fortifyskill',10,120,nil,'unarmored')}},
        glory_right_en={id='glory_right_en',type=2,cost=60,charge=300,effects={n('fortifyskill',10,120,nil,'handtohand')}},
        ['her left gauntlet_en']={id='her left gauntlet_en',type=3,effects={n('fortifyattribute',5,1,'strength')}},
        ['her right gauntlet_en']={id='her right gauntlet_en',type=3,effects={n('fortifyattack',5,1)}},
        ["randagulf's agility"]={id="randagulf's agility",type=3,effects={n('fortifyattribute',20,1,'agility')}},
        ["randagulf's strength"]={id="randagulf's strength",type=3,effects={n('fortifyattribute',20,1,'strength')}},
        -- Read-only source model only; no native Reflect is assigned to our
        -- private enchantment or applied by any runtime consumer.
        wraithguard_en={id='wraithguard_en',type=3,effects={n('shield',10),n('reflect',20),
            n('resistblightdisease',50),n('resistshock',10),n('resistfire',10),n('resistfrost',10),
            n('resistmagicka',10),n('resistpoison',10)}},
        slave_bracer_en={id='slave_bracer_en',type=3,effects={n('drainmagicka',3)}},
    }
    local before=copy(originals);local enchants={};for id,record in pairs(originals)do enchants[id]=record end
    local templates={fortifyattack={id='fortifyattack'},fortifymagicka={id='fortifymagicka'}}
    local nativeSilence={id='silence',harmful=true,hasMagnitude=false,hasDuration=true,
        name='native-silence-'..language}
    local nativeSilenceBefore=copy(nativeSilence);templates.silence=nativeSilence
    for _,effect in ipairs(wraithEffects)do templates[effect.id]={id=effect.id}end
    local content={magicEffects={records=templates},enchantments={records=enchants,TYPE={ConstantEffect=3}},
        spells={records={}},potions={records={}},ingredients={records={}},RANGE={Self=0}}
    local env={balance=balance,content=content,pureEffects=defs,effectLocalization=localization,
        L=function(key)return assert(strings[key],key)end,LPreferred=function(key)return assert(strings[key],key)end,
        requiemDebugEnabled=function()return false end}
    local registerPure=compile(pureBody..'\nreturn registerPureEffect',env)
    for _,key in ipairs({'handToHandDamage','attackSpeed','allMeleeDamage'})do
        assert(registerPure(key,defs[key]));local effect=templates[defs[key].id];local loc=localization[key]
        assert(effect.name==strings[loc.name]and effect.description==strings[loc.description]and not effect.harmful)
    end
    local register=compile(wornBody..'\nreturn registerGauntletPassives',env)
    assert(register()==21,'Wraithguard aliases must author one shared private payload')
    for _,row in ipairs(second)do
        local record=assert(enchants[row.target])
        assert(record.template==originals[row.original]and record.type==3 and record.cost==0 and record.charge==0)
        assert(not record.isAutocalc and#record.effects==#row.effects)
        for index,wanted in ipairs(row.effects)do
            local effect=record.effects[index]
            assert(effect.id==(wanted.id or defs[wanted.key].id)and effect.magnitudeMin==wanted.magnitude
                and effect.magnitudeMax==wanted.magnitude and effect.range==0 and effect.area==0 and effect.duration==0)
            assert(not effect.affectedAttribute and not effect.affectedSkill and effect.id~='reflect'
                and effect.id~='resistnormalweapons'and effect.id~='fortifyskill')
        end
    end
    for id,record in pairs(originals)do assert(enchants[id]==record and equal(record,before[id]),id)end
    assert(templates.silence==nativeSilence and equal(nativeSilence,nativeSilenceBefore),
        'Worn Silence must not rewrite the native effect used by other sources')
    local previous={};for id in pairs(uniqueEnchants)do previous[id]=enchants[id]end
    package.loaded['openmw.content']=content
    dofile('scripts/Requiem/pure_bonus_migration.lua').engineHandlers.onContentFilesLoaded()
    for id,record in pairs(previous)do assert(enchants[id]==record,'Pure migration replaced a reviewed gauntlet')end
    for id,record in pairs(originals)do assert(enchants[id]==record and equal(record,before[id]),id)end
    local conflict=copy(allGauntlets)
    for _,p in ipairs(conflict.profiles)do
        if p.recordId=='wraithguard_jury_rig'then p.effects[1].magnitude=11 end
    end
    assert(not pcall(compile(wornBody..'\nreturn registerWornItemPassives',env),conflict))
    visible,magic=enchants,templates
end
report('PASS:22items/21private constant ENCH through actual RUEN LOAD; prior20 payloads retained, Slave bracers contain only Silence1, original DrainMagicka3/native Silence and other source records preserved; Wraithguard alias conflicts rejected')

-- The previously initialized authority retains the real source-policy map.
-- Restore its engine type view while authenticating the second reviewed batch.
local consumerTypes=package.loaded['openmw.types'];package.loaded['openmw.types']=types
package.loaded['openmw.core'].magic.enchantments.records=visible
package.loaded['openmw.core'].magic.effects.records=magic
for _,row in ipairs(second)do
    local p=reviewed[row.id]
    local result=plan(row.id,p,function(rec)rec.mwscript=row.script or''end)
    local transferable=row.teaches~=nil and not excluded[row.teaches]
    assert(result.allowed==transferable,row.id..' learning '..tostring(result.reason))
    if transferable then assert(#result.teaches==1 and result.teaches[1]==row.teaches)end
    local derivedId='Generated:second-hand:'..row.id;local cache=sections.RequiemSmithingUpgradeCache
    cache.variants[derivedId:lower()]={originalRecordId=row.id,multiplier=1.05}
    assert(plan(derivedId,p,function(rec)rec.mwscript=row.script or''end).allowed==transferable)
    assert(not plan('foreign:second-hand:'..row.id,p).allowed)
    if transferable then
        assert(not plan(row.id,p,function(rec)rec.type=4 end).allowed)
        local original=visible[p.enchantmentId];visible[p.enchantmentId]=copy(original)
        visible[p.enchantmentId].effects[1].magnitudeMax=p.effects[1].magnitude+1
        assert(not plan(row.id,p).allowed);visible[p.enchantmentId]=original
    end
end
for _,row in ipairs(expected)do assert(plan(row[1],profiles[row[1]]).allowed)end
local catalog=require('scripts.Requiem.enchantment_catalog')
assert(not catalog.isLearnable('silence'))
for _,id in ipairs({'slave_bracer_left','slave_bracer_right'})do
    local result=plan(id,reviewed[id])
    assert(not result.allowed and result.reason=='item-blocked'and#result.teaches==0)
    assert(not plan('foreign-slave:'..id,reviewed[id]).allowed)
end
package.loaded['openmw.types']=consumerTypes
report('PASS:14 previous ordinary learners retained; Glory/Randagulf/Wraithguard protected and Slave bracers explicitly blocked without teaching Silence; current temper/copy/subtype/payload protections preserved')

local function wearReviewed(actor,id)
    actor.effects={}
    if id then for _,effect in ipairs(visible[reviewed[id].enchantmentId].effects)do
        actor.effects[effect.id]=(actor.effects[effect.id]or 0)+effect.magnitudeMin
    end end
end
for _,actor in ipairs({fixture.actor,fixture.other,creature})do
    creature.record.isBiped=true
    for _,row in ipairs({{'indoril_almalexia_gauntlet_l',5},{'gauntlet_fists_r_unique',15}})do
        wearReviewed(actor,row[1]);near(fixture.pure.effectMagnitude(actor,'allMeleeDamage'),row[2])
        for kind=0,8 do
            near(fixture.attributes.melee(actor,kind),1+row[2]/100)
            if actor.type~=fixture.Creature then
                local attack={attacker=actor,sourceType='melee',successful=true,strength=.2,type=0,
                    weapon={weapon=true,record={id='controlled-weapon',type=kind}},damage={health=100}}
                fixture.normalize(attack);near(attack.damage.health,100*(1+row[2]/100))
            end
        end
        wearReviewed(actor);local baseline=fist(actor,.2)
        if actor.type==fixture.Creature then biped(baseline)else fixture.h2h.normalize(baseline)end
        wearReviewed(actor,row[1]);local boosted=fist(actor,.2)
        if actor.type==fixture.Creature then biped(boosted)else fixture.h2h.normalize(boosted)end
        near(boosted.damage.health,baseline.damage.health*(1+row[2]/100))
        if actor.type==fixture.Creature then near(boosted.damage.fatigue,baseline.damage.fatigue*(1+row[2]/100))
        else near(baseline.damage.fatigue,0);near(boosted.damage.fatigue,0)end
    end
    wearReviewed(actor,'gauntlet_of_glory_right');near(fixture.pure.get(actor).handToHandDamage,5)
    for _,charge in ipairs({.2,.8})do
        wearReviewed(actor);local baseline=fist(actor,charge)
        if actor.type==fixture.Creature then biped(baseline)else fixture.h2h.normalize(baseline)end
        wearReviewed(actor,'gauntlet_of_glory_right');local boosted=fist(actor,charge)
        if actor.type==fixture.Creature then biped(boosted)else fixture.h2h.normalize(boosted)end
        local _,multiplier=fixture.env.classifyMeleeAttack(charge)
        if actor.type==fixture.Creature then multiplier=1 end
        near(boosted.damage.health,baseline.damage.health+5*multiplier)
        if actor.type==fixture.Creature then near(boosted.damage.fatigue,baseline.damage.fatigue+5*multiplier)
        else near(baseline.damage.fatigue,0);near(boosted.damage.fatigue,0)end
    end
    wearReviewed(actor);near(fixture.pure.get(actor).handToHandDamage,0)
    near(fixture.pure.effectMagnitude(actor,'allMeleeDamage'),0)
end

local speedBody=between(read('scripts/Requiem/attack_tempo.lua'),
    'local function weaponPerkSpeedMultiplier','local function baseThresholdSeconds')
for _,actor in ipairs({fixture.actor,fixture.other,creature})do
    local record={type=1};local speed=compile(speedBody..'\nreturn weaponPerkSpeedMultiplier',{
        I={},self=actor,pure=fixture.pure,number=function(value,fallback)return tonumber(value)or fallback or 0 end,
        getWeaponRecord=function()return record end})
    actor.equipment={};fixture.Actor.EQUIPMENT_SLOT={CarriedRight=1}
    fixture.Actor.getEquipment=function(a,slot)return slot and a.equipment[slot]or a.equipment end
    local hook;package.loaded['openmw.self']=actor
    package.loaded['openmw.interfaces']={AnimationController={addPlayBlendedAnimationHandler=function(fn)hook=fn end}}
    dofile('scripts/Requiem/ranged_handling.lua');assert(hook)
    for _,row in ipairs({{'bonedancer gauntlet',5},{'indoril_almalexia_gauntlet_r',5},{'gauntlet_fists_l_unique',10}})do
        wearReviewed(actor,row[1]);near(fixture.pure.get(actor).attackSpeedPercent,row[2])
        near(fixture.pure.get(actor).movementSpeedPercent,0,'Bonedancer must not grant movement speed')
        near(speed('longblade_1h'),1+row[2]/100)
        actor.equipment[1]={weapon=true,record={type=1}}
        local options={speed=1,startKey='chop start',stopKey='chop hit'};hook('weapononehand',options)
        near(options.speed,actor.type==fixture.Player and 1 or 1+row[2]/100)
        record=nil;near(speed('unarmed'),1);record={type=1}
        actor.equipment[1]=nil;options={speed=1,startKey='attack start',stopKey='attack hit'}
        hook('handtohand',options);near(options.speed,1)
        wearReviewed(actor);near(speed('longblade_1h'),1)
    end
end
report('PASS: actual all-melee5/15 affects existing weapon/HumanH2H/biped references; Glory flat5 follows normal mode rules; actual weapon speed owners5/10 apply Player/NPC/biped, preserve unarmed cadence and grant no movement speed')

local armorEnv={Actor=fixture.Actor,NPC=fixture.NPC,Creature=fixture.Creature,Armor=types.Armor,self=fixture.actor,
    pure=fixture.pure,core={magic={EFFECT_TYPE={Shield='shield'}}},
    baseCombat={getArmorRating=function(actor)return actor.effects.shield or 0 end},
    ARMOR_RATING_SLOTS={},I={Combat={}},DEBUG_LOGGING=false,mageArmorRuntime={getRating=function()return 0 end},
    require=function(name)
        if name=='scripts.Requiem.mage_armor_state'then return{armored=function()return false end}end
        return require(name)
    end}
local armor=compile(between(combat,'local function getArmorRating(actor','local function getRequiemDefenseDisplayStats')
    ..'\nreturn getArmorRating',armorEnv)
for _,actor in ipairs({fixture.actor,fixture.other,creature})do
    actor.equipment={}
    for _,row in ipairs({{'boneweave gauntlet',10},{'gauntlet_of_glory_left',15},{'wraithguard',10},{'wraithguard_jury_rig',10}})do
        wearReviewed(actor,row[1]);near(armor(actor),row[2])
        wearReviewed(actor);near(armor(actor),0)
    end
end
for _,row in ipairs({{'wraithguardBlock','wraithguard',7},{'wraithguardJuryBlock','wraithguard_jury_rig',6}})do
    local profile=assert(balance.blockingWards.profiles[row[1]])
    assert(profile.recordId==row[2]and profile.sourceType=='gauntlet'and profile.sourceArmorType==row[3])
    assert(profile.enchantmentId=='requiem_gauntlet_wraithguard_en'and profile.ward.maxPower==100
        and profile.ward.chargePerSecond==100 and profile.ward.magickaPerSecond==0
        and profile.ward.physicalDamageReductionPercent==0 and profile.ward.reflectsProjectiles)
end
print=report
report('PASS: Boneweave10/Glory15/Wraith10 through real ordinary AR consumer for Player/NPC/biped; Wraith alias resistance payload and separate configured Mirror100 providers preserve physical-armor separation')
