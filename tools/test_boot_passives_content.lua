-- Reviewed passive armor boots: actual LOAD/learning/pure owners. Native equip,
-- UI and quest recognition remain UNTESTED by this controlled engine model.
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
local function number(value,fallback)return tonumber(value)or fallback or 0 end
local function clamp(value,minimum,maximum)return math.max(minimum,math.min(maximum,value))end
local balance=require('scripts.Requiem.balance_config')
local cfg=assert(balance.enchantingMvp.bootPassives)
local defs=balance.pureBonuses.effects
local expected={
    {id='conoon_chodala_boots_unique',master='Morrowind.esm',original='wideranging_en',
        target='requiem_boots_conoon_en',effects={{key='movementSpeed',magnitude=10},{key='maxFatigue',magnitude=50}}},
    {id='indoril_almalexia_boots',master='Tribunal.esm',original='her boot_en',
        target='requiem_boots_hand_en',effects={{key='impactResistance',magnitude=20}},teaches='impact_resistance'},
    {id='wolfwalkers',master='Bloodmoon.esm',original='wolfwalking_en',
        target='requiem_boots_wolfwalkers_en',effects={{key='movementSpeed',magnitude=10},{key='fatigueRegeneration',magnitude=50}}},
}
assert(#cfg.profiles==5 and defs.fatigueRegeneration.id=='requiem_fortify_fatigue_regeneration')
local profiles={};local pureKeys={}
for _,profile in ipairs(cfg.profiles)do
    assert(not profiles[profile.recordId]);profiles[profile.recordId]=profile
end
for _,row in ipairs(expected)do
    local profile=assert(profiles[row.id])
    assert(profile.sourceFile==row.master and profile.sourceArmorType==5 and not profile.sourceClothingType)
    assert(profile.sourceEnchantmentId==row.original and profile.enchantmentId==row.target and#row.target<=31)
    assert(profile.trigger=='constant'and profile.disenchantable==(row.teaches~=nil))
    assert(profile.teaches==row.teaches and equal(profile.effects,row.effects))
    for _,effect in ipairs(row.effects)do pureKeys[effect.key]=true end
end
-- The completed Blinding pair retains exactly its approved Blind100/movement100.
for _,id in ipairs({'boots of blinding speed[unique]','boots of blinding speed_x'})do
    local profile=assert(profiles[id])
    assert(profile.enchantmentId=='requiem_boots_blinding_en'and not profile.disenchantable)
    assert(equal(profile.effects,{{id='requiem_illusion_blind_penalty',magnitude=100},
        {key='movementSpeed',magnitude=100}}))
end
local source=read('scripts/Requiem/content.lua')
local pureBody=between(source,'local function registerPureEffect','local function registerBlindPenaltyEffect')
local blindBody=between(source,'local function registerBlindPenaltyEffect','local function registerWornItemPassives')
local wornBody=between(source,'local function registerWornItemPassives','local function registerTestSpell')
local localization=compile('return '..assert(source:match('local effectLocalization = (%b{})')), {})
local loadBody=assert(source:match('local function onContentFilesLoaded%b()(.*)'))
assert(assert(loadBody:find('registerPureEffect(key, def)',1,true))
    <assert(loadBody:find('registerBootPassives()',1,true)))
local function native(id,magnitude,duration,attribute,skill)
    return{id=id,range=0,area=0,duration=duration,magnitudeMin=magnitude,magnitudeMax=magnitude,
        affectedAttribute=attribute,affectedSkill=skill}
end
local visible,magic
for _,language in ipairs({'ru','en'})do
    local strings={}
    for key,value in ('\n'..read('l10n/Requiem/'..language..'.yaml')):gmatch('\n([%w_]+): "([^\n]*)"')do
        assert(not strings[key]);strings[key]=value
    end
    local templates={blind={id='blind'},fortifyattribute={id='fortifyattribute'},
        fortifymagicka={id='fortifymagicka'}}
    for key in pairs(pureKeys)do
        local template=defs[key].template or'fortifymagicka';templates[template]=templates[template]or{id=template}
    end
    local originals={
        ['blinding speed']={id='blinding speed',type=3,cost=0,charge=0,
            effects={native('blind',100,0),native('fortifyattribute',200,0,'speed')}},
        wideranging_en={id='wideranging_en',type=2,cost=30,charge=150,isAutocalc=true,
            effects={native('fortifyattribute',10,30,'endurance'),native('fortifyattribute',10,30,'speed')}},
        her_boot_foreign={id='her_boot_foreign',type=2,effects={native('restorehealth',7,1)}},
        ['her boot_en']={id='her boot_en',type=3,cost=0,charge=0,isAutocalc=false,
            effects={native('fortifyattribute',5,1,'agility')}},
        wolfwalking_en={id='wolfwalking_en',type=3,cost=0,charge=0,isAutocalc=false,
            effects={native('fortifyskill',10,1,nil,'athletics'),native('fortifyattribute',10,1,'speed')}},
        tenpaceboots_en={id='tenpaceboots_en',type=3,effects={native('requiem_muffle',100,0)}},
    }
    local enchants={};for id,record in pairs(originals)do enchants[id]=record end
    local before=copy(originals)
    local content={magicEffects={records=templates},enchantments={records=enchants,TYPE={ConstantEffect=3}},
        spells={records={}},potions={records={}},ingredients={records={}},RANGE={Self=0}}
    local env={balance=balance,content=content,pureEffects=defs,effectLocalization=localization,
        L=function(key)return assert(strings[key],key)end,LPreferred=function(key)return assert(strings[key],key)end,
        requiemDebugEnabled=function()return false end}
    local registerPure=compile(pureBody..'\nreturn registerPureEffect',env)
    for key in pairs(pureKeys)do
        assert(registerPure(key,defs[key]))
        local effect=assert(templates[defs[key].id]);local loc=assert(localization[key])
        assert(effect.name==strings[loc.name]and effect.description==strings[loc.description])
        assert(effect.hasMagnitude and effect.hasDuration and not effect.harmful
            and not effect.hasAttribute and not effect.hasSkill)
    end
    assert(compile(blindBody..'\nreturn registerBlindPenaltyEffect',env)())
    assert(compile(wornBody..'\nreturn registerBootPassives',env)()==4)
    local installed={}
    for _,row in ipairs(expected)do
        local record=assert(enchants[row.target]);installed[row.target]=record
        assert(record.template==originals[row.original]and record.type==3
            and record.cost==0 and record.charge==0 and record.isAutocalc==false)
        assert(#record.effects==#row.effects)
        for i,effect in ipairs(record.effects)do
            local wanted=row.effects[i]
            assert(effect.id==defs[wanted.key].id and effect.range==0 and effect.area==0 and effect.duration==0)
            assert(effect.magnitudeMin==wanted.magnitude and effect.magnitudeMax==wanted.magnitude)
            assert(not effect.affectedAttribute and not effect.affectedSkill)
            for _,forbidden in ipairs({'reflect','blind','fortifyattribute','fortifyskill','fortifyfatigue','restorefatigue'})do
                assert(effect.id~=forbidden,'New passive leaked native gameplay '..forbidden)
            end
        end
    end
    for id,original in pairs(originals)do assert(enchants[id]==original and equal(original,before[id]),id)end
    package.loaded['openmw.content']=content
    package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
    dofile('scripts/Requiem/pure_bonus_migration.lua').engineHandlers.onContentFilesLoaded()
    for id,record in pairs(installed)do assert(enchants[id]==record,'Later pure migration changed private boots')end
    for id,original in pairs(originals)do assert(enchants[id]==original and equal(original,before[id]),id)end
    local muffle=compile(between(source,'local function registerMuffleSpellAndTenPaceEnchant',
        'local function registerSmithingRecipeBooks')..'\nreturn registerMuffleSpellAndTenPaceEnchant',env)
    local spellRegistered,bootsRegistered=muffle()
    assert(not spellRegistered and bootsRegistered and not profiles.tenpaceboots)
    local tenPace=enchants.tenpaceboots_en
    assert(tenPace.template==originals.tenpaceboots_en and#tenPace.effects==1)
    assert(tenPace.effects[1].id==defs.muffle.id and tenPace.effects[1].magnitudeMin==100
        and tenPace.effects[1].magnitudeMax==100 and tenPace.effects[1].range==0)
    visible,magic=enchants,templates
end
report('PASS: exact5 profiles/4 private ENCH; new Conoon Speed10/Fatigue50, HandImpact20 and WolfSpeed10/Regen50 through real LOAD/RUEN; original source fields, completed Blind pair, TenPace and later migration preserved')

-- Source learning uses the actual shared analysis/policies and registered
-- temper origins. Only ordinary Hand boots teach their authenticated effect.
local records,sections={},{}
package.loaded['openmw.storage']={globalSection=function(name)
    sections[name]=sections[name]or{};return{get=function(_,key)return sections[name][key]end,
        getCopy=function(_,key)return copy(sections[name][key])end}
end}
local function typeApi(kind)return{objectIsInstance=function(item)
    return item and records[item.recordId]and records[item.recordId].kind==kind end,
    record=function(item)return records[item.recordId]end,TYPE={}}end
local Player,NPC,Creature={},{},{}
local actor={effects={},equipment={},type=Player,kind='player',biped=true}
Player.objectIsInstance=function(a)return a.type==Player end
NPC.objectIsInstance=function(a)return a.type==NPC or a.type==Player end
Creature.objectIsInstance=function(a)return a.type==Creature end
Creature.record=function(a)return{isBiped=a.biped}end
local Actor={objectIsInstance=function(a)return a==actor end,EQUIPMENT_SLOT={},getEquipment=function(a)return a.equipment end,
    activeEffects=function(a)return{getEffect=function(_,id)return{magnitude=a.effects[id]or 0}end}end,
    activeSpells=function()return{}end}
local types={Actor=Actor,Player=Player,NPC=NPC,Creature=Creature,Weapon=typeApi('weapon'),Armor=typeApi('armor'),
    Clothing=typeApi('clothing'),Book=typeApi('book'),Miscellaneous=typeApi('misc'),Item={}}
types.Weapon.TYPE={MarksmanBow=9,MarksmanThrown=11,Arrow=12,Bolt=13}
types.Armor.TYPE={Boots=5,LPauldron=2,RPauldron=3}
types.Clothing.TYPE={Shoes=1,Robe=4,Ring=8,Amulet=9,LGlove=6,RGlove=7}
package.loaded['openmw.types']=types;package.loaded['openmw.self']=actor
package.loaded['openmw.interfaces']={}
package.loaded['openmw.core']={magic={enchantments={records=visible},effects={records=magic},
    ENCHANTMENT_TYPE={ConstantEffect=3,CastOnUse=2},RANGE={Self=0,Touch=1,Target=2}}}
local rules=require('scripts.Requiem.enchanting_rules')
local excluded=dofile('tools/fixtures/enchantment_transfer_exclusions.lua').excluded
local function plan(id,profile,mutate)
    local rec={id=id,kind='armor',type=5,enchant=profile.enchantmentId,mwscript='',enchantCapacity=20}
    if mutate then mutate(rec)end;records[id]=rec
    local item={recordId=id,count=1,isValid=function()return true end}
    return assert(rules.disenchantPlan(item))
end
for _,row in ipairs(expected)do
    local profile=profiles[row.id];local result=plan(row.id,profile)
    local transferable=row.teaches~=nil and not excluded[row.teaches]
    assert(result.allowed==transferable,row.id..': '..tostring(result.reason))
    if transferable then assert(#result.teaches==1 and result.teaches[1]==row.teaches)end
    local derived='Generated:boots:'..row.id
    local cache=sections.RequiemSmithingUpgradeCache
    cache.variants=cache.variants or{};cache.variants[derived:lower()]={originalRecordId=row.id,multiplier=1.05}
    assert(plan(derived,profile).allowed==transferable)
    assert(plan('foreign:'..row.id,profile).reason=='item-blocked')
end
local hand=profiles.indoril_almalexia_boots
assert(not plan('indoril_almalexia_boots',hand,function(rec)rec.type=1 end).allowed)
local old=visible[hand.enchantmentId];visible[hand.enchantmentId]=copy(old)
visible[hand.enchantmentId].effects[1].magnitudeMax=21
assert(not plan('indoril_almalexia_boots',hand).allowed,'Tampered Hand source became learnable')
visible[hand.enchantmentId]=old
report('PASS: actual learning denies Hand Impact on the source and its registered temper, denies named uniques/private borrowing/wrong armor subtype/tampered payload')

-- Apply the installed rows to the actual shared pure reader and existing
-- movement, maximum-resource, fatigue and impact consumers for all actor kinds.
local pure=require('scripts.Requiem.pure_bonuses')
local derived=require('scripts.Requiem.derived_attributes')
local actorRules=require('scripts.Requiem.ward_actor_rules')
local function wear(id)
    actor.effects={}
    if id then for _,effect in ipairs(visible[profiles[id].enchantmentId].effects)do
        actor.effects[effect.id]=(actor.effects[effect.id]or 0)+effect.magnitudeMin
    end end
end
local attrSource=read('scripts/Requiem/attribute_effects.lua')
local resources={health={base=100,modifier=7,current=60},magicka={base=100,modifier=5,current=40},
    fatigue={base=100,modifier=9,current=60}}
Actor.stats={dynamic={}}
for key,stat in pairs(resources)do Actor.stats.dynamic[key]=function()return stat end end
local knockout={isActive=function()return false end,snapshot=function()return{offset=0}end}
local maximum=compile(between(attrSource,'local function applyMaximumResourceBonus','local function applyCarryReplacement')
    ..'\nreturn applyPureMaximumResources',{Actor=Actor,self=actor,ownedResourceModifier={},ownedMagickaFortifyBonus=0,
        EPSILON=1e-7,number=number,nativeKnockout=knockout})
local interfaces={RequiemResourceRegen={getMultiplier=function()return 2 end}}
local fatigue=compile(between(attrSource,'local function getFatigueRegenCap','local function printSpellCostCapabilityStatus')
    ..'\nreturn{snapshot=fatigueRegenSnapshot,apply=applyFatigueRegenCorrection}',{
    Actor=Actor,self=actor,Player=Player,I=interfaces,balance=balance,derived=derived,number=number,
    EPSILON=1e-7,nativeKnockout=knockout,core={getGMST=function(id)return id=='fFatigueReturnBase'and 2.5 or .02 end}})
local movement=compile(between(read('scripts/Requiem/movement.lua'),'local function calculateMovementTarget','local function npcExternalSpeedComponents')
    ..'\nreturn calculateMovementTarget',{balance=balance,Actor=Actor,self=actor,Player=Player,types=types,pure=pure,derived=derived,
    actorRules=actorRules,mobility={eaw=0},cfg=balance.movement,speedCfg=balance.derivedAttributes.speed,
    number=number,clamp=clamp,EPSILON=1e-7,core={getGMST=function(id)return id:find('Min',1,true)and 100 or 200 end},
    armorSpeedMultiplier=function()return 1 end,evasionMovementSpeedBonusPercent=function()return 0 end,
    intoxicationMovementMultipliers=function()return 1,1 end})
for index,key in ipairs({'Helmet','Cuirass','Greaves','Boots','LeftPauldron','RightPauldron','LeftGauntlet','RightGauntlet'})do
    Actor.EQUIPMENT_SLOT[key]=index
end
local impact=compile('local M={}\n'..between(read('scripts/Requiem/impact_model.lua'),'local IMPACT_BODY_SLOTS','local function targetSizeMultiplier')
    ..'\nreturn M.calculateImpactResistance',{Actor=Actor,Armor=types.Armor,Player=Player,NPC=NPC,I={},cfg=balance.combat.impact,
    number=number,clamp=clamp,armorWeightModel={getItemBreakdown=function()error('No armor in controlled consumer fixture')end}})
for _,role in ipairs({Player,NPC,Creature})do
    actor.type=role;wear();maximum(pure.get(actor))
    resources.fatigue.current=60;local baseline=select(5,movement(30,0,false,false))
    for _,id in ipairs({'boots of blinding speed[unique]','boots of blinding speed_x'})do
        wear(id);near(pure.get(actor,'movementSpeedPercent').movementSpeedPercent,100)
        near(select(5,movement(30,0,false,false)),baseline*2)
        wear();near(select(5,movement(30,0,false,false)),baseline)
    end
    wear('conoon_chodala_boots_unique')
    local bonuses=pure.get(actor);near(bonuses.movementSpeedPercent,10);near(bonuses.maxFatigue,50)
    near(select(5,movement(30,0,false,false)),baseline*1.1)
    near(maximum(bonuses).fatigue,159);near(resources.fatigue.current,110)
    maximum(bonuses);near(resources.fatigue.current,110)
    wear();maximum(pure.get(actor));near(resources.fatigue.modifier,9);near(resources.fatigue.current,60)
    near(select(5,movement(30,0,false,false)),baseline)
    local nativeBaseline=role==Creature
    local baseRegen=fatigue.snapshot(30,pure.get(actor),nativeBaseline)
    wear('wolfwalkers');near(pure.get(actor).movementSpeedPercent,10)
    local boosted=fatigue.snapshot(30,pure.get(actor),nativeBaseline)
    near(boosted.bonusPercent,baseRegen.bonusPercent+50)
    near(boosted.resourceMultiplier,role==Player and 2 or 1)
    near(boosted.pointsPerSecond,baseRegen.pointsPerSecond*1.5)
    actor.effects.restorefatigue=7
    local nativeRate=2.5+.02*30;resources.fatigue.current=40+nativeRate+7
    local ordinary,target=fatigue.apply(30,pure.get(actor),1,nativeBaseline)
    near(ordinary,nativeRate);near(target,boosted.pointsPerSecond)
    near(resources.fatigue.current,40+7+target)
    wear();near(fatigue.snapshot(30,pure.get(actor),nativeBaseline).pointsPerSecond,baseRegen.pointsPerSecond)
    wear('indoril_almalexia_boots')
    near(pure.effectMagnitude(actor,'impactResistance'),20)
    local resistance=impact(actor);near(resistance.externalResistance,.2);near(resistance.forceMultiplier,.8)
    actor.effects[defs.impactResistance.id]=100;near(impact(actor).resistance,.75)
    wear();near(impact(actor).resistance,0)
end
print=report
report('PASS: actual Player/NPC/biped movement+10%/Blinding100%, Conoon max/current Fatigue+50 once/removal, Wolf natural regen+50% with correct rest/native-biped/independent Restore Fatigue, Hand Impact20/shared75% cap/removal')
