-- Real greaves LOAD/source-learning/carry/physical-armor owners. Native equip,
-- quest recognition and engine save files remain UNTESTED by this model.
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
local balance=require('scripts.Requiem.balance_config')
local group=assert(balance.enchantingMvp.greavesPassives)
local defs=balance.pureBonuses.effects
local expected={
    {id='daedric_greaves_htab',master='Morrowind.esm',original='theranafeather_en_uniq',
        target='requiem_greaves_therana_en',effects={{key='carryWeight',magnitude=50}}},
    {id='indoril_almalexia_greaves',master='Tribunal.esm',original='her greaves_en',
        target='requiem_greaves_hand_en',effects={{id='shield',magnitude=10}},teaches='shield'},
}
assert(#group.profiles==2 and defs.carryWeight.unit=='flat'
    and defs.carryWeight.id=='requiem_fortify_carry_weight')
local profiles={}
for _,profile in ipairs(group.profiles)do
    assert(not profiles[profile.recordId]);profiles[profile.recordId]=profile
end
for _,row in ipairs(expected)do
    local p=assert(profiles[row.id])
    assert(p.sourceFile==row.master and p.sourceArmorType==4 and not p.sourceClothingType)
    assert(p.sourceEnchantmentId==row.original and p.enchantmentId==row.target and#row.target<=31)
    assert(p.trigger=='constant'and p.disenchantable==(row.teaches~=nil)
        and p.teaches==row.teaches and equal(p.effects,row.effects))
end
local source=read('scripts/Requiem/content.lua')
local pureBody=between(source,'local function registerPureEffect','local function registerBlindPenaltyEffect')
local wornBody=between(source,'local function registerWornItemPassives','local function registerTestSpell')
local localization=compile('return '..assert(source:match('local effectLocalization = (%b{})')), {})
local loadBody=assert(source:match('local function onContentFilesLoaded%b()(.*)'))
assert(assert(loadBody:find('registerPureEffect(key, def)',1,true))
    <assert(loadBody:find('registerGreavesPassives()',1,true)))
assert(assert(loadBody:find('registerBootPassives()',1,true))
    <assert(loadBody:find('registerGreavesPassives()',1,true)))
local function native(id,magnitude,skill)
    return{id=id,range=0,area=0,duration=skill and 1 or 0,
        magnitudeMin=magnitude,magnitudeMax=magnitude,affectedSkill=skill}
end
local visible,magic
for _,language in ipairs({'ru','en'})do
    local strings={}
    for key,value in ('\n'..read('l10n/Requiem/'..language..'.yaml')):gmatch('\n([%w_]+): "([^\n]*)"')do
        assert(not strings[key]);strings[key]=value
    end
    local templates={feather={id='feather'},shield={id='shield'},fortifymagicka={id='fortifymagicka'}}
    local originals={
        theranafeather_en_uniq={id='theranafeather_en_uniq',type=3,cost=0,charge=0,isAutocalc=false,
            effects={native('feather',50)}},
        ['her greaves_en']={id='her greaves_en',type=3,cost=0,charge=0,isAutocalc=false,
            effects={native('fortifyskill',5,'mediumarmor')}},
        foreign_en={id='foreign_en',type=2,cost=7,charge=35,effects={native('restorehealth',7)}},
    }
    -- Therana's cuirass retains its shared link; greaves alone receive a
    -- private ENCH. A later ordinary pure migration still converts its Feather.
    local cuirass={id='daedric_cuirass_htab',enchant='theranafeather_en_uniq',type=1}
    local cuirassBefore=copy(cuirass);local before=copy(originals)
    local enchants={};for id,record in pairs(originals)do enchants[id]=record end
    local content={magicEffects={records=templates},enchantments={records=enchants,TYPE={ConstantEffect=3}},
        spells={records={}},potions={records={}},ingredients={records={}},RANGE={Self=0}}
    local env={balance=balance,content=content,pureEffects=defs,effectLocalization=localization,
        L=function(key)return assert(strings[key],key)end,LPreferred=function(key)return assert(strings[key],key)end,
        requiemDebugEnabled=function()return false end}
    assert(compile(pureBody..'\nreturn registerPureEffect',env)('carryWeight',defs.carryWeight))
    local effect=assert(templates[defs.carryWeight.id]);local loc=assert(localization.carryWeight)
    assert(effect.name==strings[loc.name]and effect.description==strings[loc.description])
    assert(effect.hasMagnitude and effect.hasDuration and not effect.harmful
        and not effect.hasAttribute and not effect.hasSkill)
    assert(compile(wornBody..'\nreturn registerGreavesPassives',env)()==2)
    local installed={}
    for _,row in ipairs(expected)do
        local p=profiles[row.id];local record=assert(enchants[row.target]);installed[row.target]=record
        assert(record.template==originals[row.original]and record.type==3 and not record.isAutocalc
            and record.cost==0 and record.charge==0 and#record.effects==1)
        local actual,wanted=record.effects[1],p.effects[1]
        assert(actual.id==(wanted.id or defs[wanted.key].id)and actual.range==0
            and actual.area==0 and actual.duration==0 and not actual.affectedSkill and not actual.affectedAttribute)
        assert(actual.magnitudeMin==wanted.magnitude and actual.magnitudeMax==wanted.magnitude)
        assert(actual.id~='reflect'and actual.id~='feather'and actual.id~='fortifyskill')
    end
    for id,record in pairs(originals)do assert(enchants[id]==record and equal(record,before[id]),id)end
    assert(equal(cuirass,cuirassBefore)and enchants[cuirass.enchant]==originals.theranafeather_en_uniq)
    package.loaded['openmw.content']=content
    package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
    dofile('scripts/Requiem/pure_bonus_migration.lua').engineHandlers.onContentFilesLoaded()
    for id,record in pairs(installed)do assert(enchants[id]==record,'Later pure migration replaced private greaves')end
    local shared=enchants[cuirass.enchant]
    assert(equal(cuirass,cuirassBefore)and shared.template==originals.theranafeather_en_uniq)
    assert(#shared.effects==1 and shared.effects[1].id==defs.carryWeight.id
        and shared.effects[1].magnitudeMin==50 and shared.effects[1].magnitudeMax==50)
    assert(enchants['her greaves_en']==originals['her greaves_en']
        and equal(enchants['her greaves_en'],before['her greaves_en']))
    assert(enchants.foreign_en==originals.foreign_en and equal(enchants.foreign_en,before.foreign_en))
    visible,magic=enchants,templates
end
report('PASS: exact2 greaves through actual LOAD/RUEN; private Carry50/Shield10 constants, native/shared ENCH untouched by greaves helper, Therana cuirass retains ordinary existing pure migration, foreign records/private payloads preserved')

local records,sections={},{}
package.loaded['openmw.storage']={globalSection=function(name)
    sections[name]=sections[name]or{};return{get=function(_,key)return sections[name][key]end,
        getCopy=function(_,key)return copy(sections[name][key])end}
end}
local function typeApi(kind)return{objectIsInstance=function(item)
    return item and records[item.recordId]and records[item.recordId].kind==kind end,
    record=function(item)return records[item.recordId]end,TYPE={}}end
local Player,NPC,Creature={},{},{}
local actor={effects={},equipment={},type=Player,recordId='controlled_biped',record={isBiped=true},
    isValid=function()return true end}
Player.objectIsInstance=function(a)return a.type==Player end
NPC.objectIsInstance=function(a)return a.type==NPC or a.type==Player end
Creature.objectIsInstance=function(a)return a.type==Creature end
Creature.record=function(a)return a.record end
local writes={}
local Actor={objectIsInstance=function(a)return a==actor end,getEquipment=function(a)return a.equipment end,
    activeEffects=function(a)return{getEffect=function(_,id)return{magnitude=a.effects[id]or 0}end,
        modify=function(_,delta,id)
            writes[#writes+1]={id=id,delta=delta};a.effects[id]=(a.effects[id]or 0)+delta
        end}end,activeSpells=function()return{}end}
local types={Actor=Actor,Player=Player,NPC=NPC,Creature=Creature,Weapon=typeApi('weapon'),Armor=typeApi('armor'),
    Clothing=typeApi('clothing'),Book=typeApi('book'),Miscellaneous=typeApi('misc'),Item={}}
types.Weapon.TYPE={MarksmanBow=9,MarksmanThrown=11,Arrow=12,Bolt=13}
types.Armor.TYPE={Greaves=4,Boots=5,Shield=8,LPauldron=2,RPauldron=3}
types.Clothing.TYPE={Shoes=1,Robe=4,Ring=8,Amulet=9,LGlove=6,RGlove=7}
Actor.EQUIPMENT_SLOT={LeftRing=1,RightRing=2,CarriedLeft=3}
package.loaded['openmw.types']=types;package.loaded['openmw.self']=actor
package.loaded['openmw.interfaces']={}
package.loaded['openmw.core']={magic={enchantments={records=visible},effects={records=magic},
    ENCHANTMENT_TYPE={ConstantEffect=3,CastOnUse=2},RANGE={Self=0,Touch=1,Target=2}}}
local rules=require('scripts.Requiem.enchanting_rules')
local function item(id,profile,mutate)
    local rec={id=id,kind='armor',type=4,enchant=profile.enchantmentId,mwscript='',enchantCapacity=20}
    if mutate then mutate(rec)end;records[id]=rec
    return{recordId=id,count=1,isValid=function()return true end}
end
local sources={}
for _,row in ipairs(expected)do
    local p=profiles[row.id];local sourceItem=item(row.id,p);sources[row.id]=sourceItem
    local result=assert(rules.disenchantPlan(sourceItem))
    assert(result.allowed==(row.teaches~=nil),row.id..': '..tostring(result.reason))
    if row.teaches then assert(#result.teaches==1 and result.teaches[1]=='shield')end
    local derived='Generated:greaves:'..row.id;local cache=sections.RequiemSmithingUpgradeCache
    cache.variants=cache.variants or{};cache.variants[derived:lower()]={originalRecordId=row.id,multiplier=1.05}
    assert(rules.disenchantPlan(item(derived,p)).allowed==(row.teaches~=nil))
    assert(rules.disenchantPlan(item('foreign:'..row.id,p)).reason=='item-blocked')
end
local hand=profiles.indoril_almalexia_greaves
assert(not rules.disenchantPlan(item(hand.recordId,hand,function(rec)rec.type=1 end)).allowed)
local old=visible[hand.enchantmentId];visible[hand.enchantmentId]=copy(old)
visible[hand.enchantmentId].effects[1].magnitudeMax=11
assert(not rules.disenchantPlan(item(hand.recordId,hand)).allowed)
visible[hand.enchantmentId]=old;sources[hand.recordId]=item(hand.recordId,hand)
local wards=require('scripts.Requiem.blocking_ward_sources')
for _,sourceItem in pairs(sources)do assert(wards.forItem(sourceItem)==nil,'Passive greaves became a Ward provider')end
report('PASS: actual shared learning approves only exact Hand Shield10/registered temper; Therana/private borrowing/wrong subtype/tampered payload denied; existing Ward source resolver rejects both greaves')

-- The carry adapter writes only its saved Feather/Burden delta. Foreign
-- offsets, native NPC/biped Strength scaling and PLAYER armor-weight correction
-- remain distinct; reloading current state cannot re-add the item bonus.
local pure=require('scripts.Requiem.pure_bonuses')
local derived=require('scripts.Requiem.derived_attributes')
local actorRules=require('scripts.Requiem.ward_actor_rules')
local attrSource=read('scripts/Requiem/attribute_effects.lua')
local modifierBody=between(attrSource,'local function modifyEffectTo','local function applyMysticismSources')
local carryBody=between(attrSource,'local function applyCarryReplacement','local function applyResistances')
local saveBody=between(attrSource,'local function onSave()',"return {\n    interfaceName = 'RequiemDerivedAttributes'")
local armorCorrection=12
local function carryOwner()
    local env={Actor=Actor,self=actor,Player=Player,actorRules=actorRules,derived=derived,number=number,
        EPSILON=1e-7,EFFECT={Feather='feather',Burden='burden'},core={getGMST=function(id)
            assert(id=='fEncumbranceStrMult');return 5 end},requiemDebugEnabled=function()return false end,
        require=function(name)
            assert(name=='scripts.Requiem.armor_weight'and actor.type==Player,'NPC carry consulted PLAYER armor inventory')
            return{getInventoryTotals=function()return{totalCorrection=armorCorrection}end}
        end}
    return compile('local applied={feather=0,burden=0}\n'
        ..'local ownedResourceModifier,ownedAttributeModifier={},{}\nlocal ownedMagickaFortifyBonus=0\n'
        ..'local artifactRecordId,artifactEnchantment,artifactResistance\n'
        ..modifierBody..'\n'..carryBody..'\n'..saveBody
        ..'\nreturn{apply=applyCarryReplacement,onSave=onSave,onLoad=onLoad}',env)
end
for _,role in ipairs({Player,NPC,Creature})do for _,strength in ipairs({30,60})do
    actor.type=role;actor.record.isBiped=true;actor.effects={feather=7,burden=3};writes={}
    local owner=carryOwner();local baseline=owner.apply(strength,pure.get(actor))
    local baselineFeather,baselineBurden=actor.effects.feather,actor.effects.burden
    near(baseline,role==Player and derived.strengthCarryCapacity(strength)or strength*5)
    actor.effects[defs.carryWeight.id]=50
    near(pure.get(actor).carryWeight,50)
    local boosted=owner.apply(strength,pure.get(actor));near(boosted,baseline+50)
    local count=#writes;owner.apply(strength,pure.get(actor));assert(#writes==count)
    local physical=role==Player and armorCorrection or 0
    near(strength*5+actor.effects.feather-actor.effects.burden-physical,boosted+7-3)
    local saved=copy(owner.onSave());owner=carryOwner();owner.onLoad(saved)
    owner.apply(strength,pure.get(actor));assert(#writes==count,'Current load doubled an owned carry correction')
    actor.effects[defs.carryWeight.id]=nil
    near(owner.apply(strength,pure.get(actor)),baseline)
    near(actor.effects.feather,baselineFeather);near(actor.effects.burden,baselineBurden)
    count=#writes;owner.apply(strength,pure.get(actor));assert(#writes==count)
end end
actor.type=Creature;actor.record.isBiped=false;actor.effects={[defs.carryWeight.id]=50,feather=7,burden=3}
near(carryOwner().apply(30,pure.get(actor)),150);near(actor.effects.feather,7);near(actor.effects.burden,3)
actor.record.isBiped=true
report('PASS: real Carry50 flat capacity on Player/NPC/biped at Strength30/60, original NPC Strength formula, foreign Feather7/Burden3, PLAYER armor correction, actual saved-ledger reload/no double write, removal and nonbiped exclusion')

-- Hand's native Shield is physical AR. The real Combat reader uses it directly
-- on NPC/PLAYER and preserves the engine Shield contribution for creatures.
local combat=read('scripts/Requiem/combat.lua')
local armorEnv={Actor=Actor,NPC=NPC,Creature=Creature,Armor=types.Armor,self=actor,pure=pure,
    core={magic={EFFECT_TYPE={Shield='shield'}}},baseCombat={getArmorRating=function(a)return a.effects.shield or 0 end},
    ARMOR_RATING_SLOTS={},I={Combat={}},DEBUG_LOGGING=false,mageArmorRuntime={getRating=function()return 0 end},
    require=function(name)
        if name=='scripts.Requiem.mage_armor_state'then return{armored=function()return false end}end
        return require(name)
    end,DAMAGE_REDUCTION_PER_AR=balance.combat.armorRating.damageReductionPerAR,
    MAX_DAMAGE_REDUCTION=balance.characterSheet.caps.physicalDamageReductionPercent/100,
    MAX_ARMOR_PENETRATION=balance.characterSheet.caps.armorPenetrationPercent/100}
local armor=compile(between(combat,'local function getArmorRating(actor','local function getRequiemDefenseDisplayStats')
    ..'\nreturn getArmorRating',armorEnv)
armorEnv.getArmorRating=armor
local defense=compile(between(combat,'local function getRequiemDefenseDisplayStats','local function getAttackTypeName')
    ..'\nreturn getRequiemDefenseDisplayStats',armorEnv)
for _,role in ipairs({Player,NPC,Creature})do
    actor.type=role;actor.effects={};near(armor(actor),0)
    local payload=visible[hand.enchantmentId].effects[1]
    actor.effects[payload.id]=payload.magnitudeMin;near(armor(actor),10)
    near(defense(actor).damageReductionPercent,10*balance.combat.armorRating.damageReductionPerAR*100)
    actor.effects.shield=1000;near(defense(actor).damageReductionPercent,80)
    actor.effects.shield=nil;near(armor(actor),0)
end
print=report
report('PASS: real Hand Shield10 adds ordinary physical AR for Player/NPC/biped, uses common physical80% cap, removes immediately and never registers magical Ward/Mirror ownership')
