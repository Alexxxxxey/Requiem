local permitted=dofile('tools/fixtures/enchantment_transfer_exclusions.lua').permitted
-- Reviewed shield payloads through the real LOAD helper, source authentication
-- and Guard absorption reader. Native equipping/rendering remains UNTESTED.
local function read(path)
    local file=assert(io.open(path));local text=file:read('*a');file:close();return text
end
local function copy(value)
    if type(value)~='table'then return value end
    local out={};for key,item in pairs(value)do out[key]=copy(item)end;return out
end
local function equal(a,b)
    if type(a)~=type(b)then return false end
    if type(a)~='table'then return a==b end
    for key,value in pairs(a)do if not equal(value,b[key])then return false end end
    for key in pairs(b)do if a[key]==nil then return false end end;return true
end
local function near(actual,wanted)
    assert(type(actual)=='number'and math.abs(actual-wanted)<1e-8,
        tostring(actual)..' ~= '..tostring(wanted))
end
local function compile(text,env)
    local fn=assert(loadstring(text));setfenv(fn,setmetatable(env,{__index=_G}));return fn()
end
local function between(text,first,last)
    local start=assert(text:find(first,1,true),first)
    local finish=assert(text:find(last,start+#first,true),last)
    return text:sub(start,finish-1)
end
local balance=require('scripts.Requiem.balance_config')
local cfg=assert(balance.enchantingMvp.shieldPassives)
local defs=balance.pureBonuses.effects
-- Independent approved source set. The source healing ENCH is also used by
-- unrelated equipment and must never acquire a shield's constant payload.
local function approved(id,original,enchantment,effects,teaches)
    return{id=id,original=original,enchantment=enchantment,effects=effects,teaches=teaches}
end
local block5={{key='block',magnitude=5}}
local health25block5={{key='maxHealth',magnitude=25},{key='block',magnitude=5}}
local expected={
    approved('feather_shield','feather_en','requiem_shield_feather_en',block5,{'block'}),
    approved('holy_shield',"veloth's benison_en",'requiem_shield_holy_en',block5,{'block'}),
    approved('holy_tower_shield',"veloth's benison_en",'requiem_shield_holy_tower_en',block5,{'block'}),
    approved('velothis_shield',"veloth's benison_en",'requiem_shield_velothi_en',block5,{'block'}),
    approved('veloths_tower_shield',"veloth's benison_en",'requiem_shield_veloth_tower_en',block5,{'block'}),
    approved('velothian shield',"veloth's benison_en",'requiem_shield_velothian_en',block5,{'block'}),
    approved('veloths_shield',"veloth's benison_en",'requiem_shield_veloth_en',block5,{'block'}),
    approved('blessed_shield',"veloth's benison_en",'requiem_shield_blessed_en',health25block5,{'fortify_health','block'}),
    approved('blessed_tower_shield',"veloth's benison_en",'requiem_shield_blessed_tower_en',health25block5,{'fortify_health','block'}),
    approved('succour of indoril',"veloth's benison_en",'requiem_shield_indoril_en',health25block5,{'fortify_health','block'}),
    approved('shield_of_light','light_en','requiem_shield_light_en',
        {{key='block',magnitude=5},{id='light',magnitude=20}},{'block'}),
    approved('shield of wounds','wound_enu','requiem_shield_wounds_en',block5,{'block'}),
    approved('spirit of indoril','summon ancestral ghost_en','requiem_shield_spirit_en',block5,{'block'}),
    approved("saint's shield","saint's shield_en",'requiem_shield_saint_en',
        {{key='block',magnitude=10},{key='maxHealth',magnitude=50}},{'block','fortify_health'}),
    approved("azura's servant","azura's servant_en",'requiem_shield_azura_en',
        {{key='block',magnitude=10},{id='resistmagicka',magnitude=15},{id='resistfrost',magnitude=25}},
        {'block','resistmagicka','resistfrost'}),
    approved('shadow_shield','shadow_shield_en','requiem_shield_shadow_en',
        {{key='block',magnitude=5},{id='resistmagicka',magnitude=15}}),
    approved('shield of the undaunted','stamina_en','requiem_shield_undaunted_en',
        {{key='block',magnitude=5},{key='maxFatigue',magnitude=25},{key='impactResistance',magnitude=15}}),
    approved('blood_feast_shield','blood feast_en','requiem_shield_bloodfeast_en',
        {{key='block',magnitude=5},{key='guardHealthAbsorb',magnitude=5}}),
    approved('spell_breaker_unique','spell breaker','requiem_shield_spellbreaker_en',
        {{key='block',magnitude=10},{id='resistmagicka',magnitude=20}}),
    approved('towershield_eleidon_unique',"eleidon's grace",'requiem_shield_eleidon_en',
        {{key='block',magnitude=10},{key='maxHealth',magnitude=100},{key='guardHealing',magnitude=5}}),
    approved('darksun_shield_unique','darksun_en','requiem_shield_darksun_en',
        {{key='block',magnitude=10},{key='guardFatigueRestore',magnitude=5},{key='maxMagickaPenalty',magnitude=100}}),
    approved('indoril_almalexia_shield','her shield_en','requiem_shield_hand_en',
        {{key='block',magnitude=10},{key='impactResistance',magnitude=20}},{'block','impact_resistance'}),
    approved('goblin_shield_durgok_uni',"durgok's shield",'requiem_shield_goblin_en',
        {{key='block',magnitude=5},{key='guardHealing',magnitude=1},{key='movementSpeedPenalty',magnitude=10}}),
    approved('spell_breaker_unique_x','spell breaker','requiem_shield_spellbreaker_en',
        {{key='block',magnitude=10},{id='resistmagicka',magnitude=20}}),
    approved('towershield_eleidon_unique_x',"eleidon's grace",'requiem_shield_eleidon_en',
        {{key='block',magnitude=10},{key='maxHealth',magnitude=100},{key='guardHealing',magnitude=5}}),
}
local museum={
    spell_breaker_unique_x={original='spell_breaker_unique',script='MuseumSpellBreaker'},
    towershield_eleidon_unique_x={original='towershield_eleidon_unique',script='MuseumEleidonsward'},
}
assert(#cfg.profiles==25)
local profiles={}
for _,profile in ipairs(cfg.profiles)do
    assert(not profiles[profile.recordId]);profiles[profile.recordId]=profile
end
for _,row in ipairs(expected)do
    local profile=assert(profiles[row.id],row.id)
    assert(profile.sourceArmorType==8 and profile.sourceClothingType==nil)
    assert(profile.sourceEnchantmentId==row.original)
    assert(profile.enchantmentId==row.enchantment and#profile.enchantmentId<=31)
    assert(profile.disenchantable==(row.teaches~=nil)and profile.trigger=='constant')
    assert(equal(profile.effects,row.effects),row.id..' approved payload')
    if row.teaches then
        local teaches=type(profile.teaches)=='table'and profile.teaches or{profile.teaches}
        assert(equal(teaches,row.teaches),row.id..' teachings')
    else assert(profile.teaches==nil,row.id..' unique source must not teach')end
    if museum[row.id]then
        local main=assert(profiles[museum[row.id].original])
        assert(profile.sourceFile=='Tribunal.esm'and profile.reason=='script-sensitive')
        assert(profile.enchantmentId==main.enchantmentId and equal(profile.effects,main.effects),
            row.id..' must use the main shield payload')
    end
end
local pureKeys={}
local nativeIds={}
for _,row in ipairs(expected)do
    for _,effect in ipairs(row.effects)do
        if effect.key then pureKeys[effect.key]=true else nativeIds[effect.id]=true end
    end
end

local source=read('scripts/Requiem/content.lua')
local pureBody=between(source,'local function registerPureEffect','local function registerWornItemPassives')
local wornBody=between(source,'local function registerWornItemPassives','local function registerTestSpell')
local localization=compile('return '..assert(source:match('local effectLocalization = (%b{})')), {})
local loadBody=assert(source:match('local function onContentFilesLoaded%b()(.*)'))
assert(assert(loadBody:find('registerPureEffect(key, def)',1,true))
    <assert(loadBody:find('registerShieldPassives()',1,true)))
assert(assert(loadBody:find('registerRingPassives()',1,true))
    <assert(loadBody:find('registerShieldPassives()',1,true)))
local enchants,magic
for _,locale in ipairs({'ru','en'})do
    local strings={}
    for key,value in ('\n'..read('l10n/Requiem/'..locale..'.yaml')):gmatch('\n([%w_]+): "([^\n]*)"')do
        strings[key]=value
    end
    local templates={fortifymagicka={id='fortifymagicka'},fortifyskill={id='fortifyskill'},drainmagicka={id='drainmagicka'}}
    for key in pairs(pureKeys)do
        local def=assert(defs[key]);local template=def.template or'fortifymagicka'
        templates[template]=templates[template]or{id=template}
    end
    local originals={
        ["veloth's benison_en"]={id="veloth's benison_en",type=2,cost=3,charge=15,
            effects={{id='restorehealth',range=0,area=0,duration=1,magnitudeMin=10,magnitudeMax=10}}},
        feather_en={id='feather_en',type=2,cost=10,charge=50,
            effects={{id='feather',range=0,area=0,duration=10,magnitudeMin=20,magnitudeMax=20}}},
    }
    -- Native-record tests authenticate original master data separately. These
    -- distinct sentinel templates prove LOAD never rewrites shared originals.
    for _,row in ipairs(expected)do
        if not originals[row.original]then
            originals[row.original]={id=row.original,type=2,cost=7,charge=35,
                effects={{id='restorehealth',range=0,area=0,duration=1,magnitudeMin=3,magnitudeMax=3}}}
        end
    end
    for id in pairs(nativeIds)do templates[id]={id=id}end
    local before=copy(originals)
    local records={};for id,record in pairs(originals)do records[id]=record end
    local foreign={id='foreign_en',type=2,effects={{id='restorehealth',magnitudeMin=2,magnitudeMax=2}}}
    records.foreign_en=foreign
    local content={magicEffects={records=templates},enchantments={records=records,TYPE={ConstantEffect=3}},RANGE={Self=0}}
    local env={balance=balance,content=content,pureEffects=defs,effectLocalization=localization,
        L=function(key)return assert(strings[key],key)end,LPreferred=function(key)return assert(strings[key],key)end,
        requiemDebugEnabled=function()return false end}
    local registerPure=compile(pureBody..'\nreturn registerPureEffect',env)
    for key in pairs(pureKeys)do
        assert(registerPure(key,defs[key]),key..' registration')
        local effect=assert(templates[defs[key].id]);local loc=assert(localization[key])
        assert(effect.template==templates[defs[key].template or'fortifymagicka'],key..' requested template')
        assert(effect.name==strings[loc.name]and effect.description==strings[loc.description])
        assert(effect.hasMagnitude and not effect.hasSkill and not effect.hasAttribute)
        assert(effect.harmful==false,key..' worn marker must ignore hostile magic defenses')
    end
    local register=compile(wornBody..'\nreturn registerShieldPassives',env)
    assert(register()==23)
    local privateCount=0
    for id in pairs(records)do if not originals[id]and id~='foreign_en'then privateCount=privateCount+1 end end
    assert(privateCount==23,'Museum aliases must not duplicate private ENCH records')
    for _,row in ipairs(expected)do
        local profile=profiles[row.id];local enchant=assert(records[profile.enchantmentId])
        assert(enchant.template==originals[profile.sourceEnchantmentId])
        assert(enchant.type==3 and enchant.cost==0 and enchant.charge==0 and enchant.isAutocalc==false)
        assert(#enchant.effects==#row.effects)
        for index,effect in ipairs(enchant.effects)do
            local wanted=profile.effects[index]
            assert(effect.id==(wanted.id or defs[wanted.key].id))
            assert(effect.magnitudeMin==wanted.magnitude and effect.magnitudeMax==wanted.magnitude)
            assert(effect.range==0 and effect.duration==0 and effect.area==0
                and effect.affectedSkill==nil and effect.affectedAttribute==nil)
            assert(effect.id~='reflect'and effect.id~='fortifyskill'and effect.id~='sanctuary'
                and effect.id~='drainmagicka'and effect.id~='restorefatigue'and effect.id~='nighteye')
        end
    end
    for id,original in pairs(originals)do
        assert(records[id]==original and equal(original,before[id]),'mutated shared source '..id)
    end
    assert(records.foreign_en==foreign)
    enchants,magic=records,templates
end
print('PASS: twenty-five exact shield identities share twenty-three private constant Self payloads; museum parity, zero charge, RU/EN pure descriptions and shared original enchantments preserved')

local records={}
local playerType={}
local actor={type=playerType,effects={}}
local function typeApi(kind)
    return{objectIsInstance=function(item)return item and records[item.recordId]and records[item.recordId].kind==kind end,
        record=function(item)return records[type(item)=='string'and item or item.recordId]end}
end
local types={Weapon=typeApi('weapon'),Armor=typeApi('armor'),Clothing=typeApi('clothing'),Book=typeApi('book'),
    Miscellaneous=typeApi('misc'),Creature=typeApi('creature'),Item={},Player=playerType,
    Actor={objectIsInstance=function(value)return value==actor end,
        activeEffects=function(value)return{getEffect=function(_,id)return{magnitude=value.effects[id]or 0}end}end}}
types.Weapon.TYPE={BluntTwoWide=5,Arrow=12,Bolt=13,MarksmanThrown=11}
types.Armor.TYPE={Shield=8,Boots=3}
types.Clothing.TYPE={Ring=8,Amulet=9,Robe=4,LGlove=6,RGlove=7,Shoes=2}
local core={magic={effects={records=magic},enchantments={records=enchants},RANGE={Self=0,Touch=1,Target=2},
    ENCHANTMENT_TYPE={CastOnUse=2,CastOnStrike=1,ConstantEffect=3}}}
package.loaded['openmw.types']=types
package.loaded['openmw.core']=core
package.loaded['openmw.interfaces']={}
local sections={}
package.loaded['openmw.storage']={globalSection=function(name)
    sections[name]=sections[name]or{}
    return{get=function(_,key)return sections[name][key]end,
        getCopy=function(_,key)return copy(sections[name][key])end}
end}
local pure=require('scripts.Requiem.pure_bonuses')
local guardSource=read('scripts/Requiem/guard.lua')
local guard=compile(between(guardSource,'local function baseAbsorption','local function perkGuardFatigueMultiplier')
    ..'\nreturn{absorb=plannedAbsorption,perfect=perfectWindowSeconds}',
    {cfg=balance.combat.guard,self=actor,Player=playerType,I={},pure=pure,
        guardWeightFactor=function()return 1 end,
        clamp=function(value,minimum,maximum)return math.max(minimum,math.min(maximum,value))end})
local tool={kind='shield'}
for _,skill in ipairs({0,25,100})do
    for _,fatigue in ipairs({0,0.5,1})do
        actor.effects={}
        local base=guard.absorb(tool,skill,fatigue)
        local perfect=guard.perfect(tool,skill,fatigue)
        near(base,guard.absorb(tool,0,fatigue))
        near(perfect,guard.perfect(tool,0,fatigue))
        actor.effects[defs.block.id]=5
        near(pure.effectMagnitude(actor,'block'),5)
        near(guard.absorb(tool,skill,fatigue),base+0.05)
        near(guard.perfect(tool,skill,fatigue),perfect)
        actor.effects[defs.block.id]=100
        near(guard.absorb(tool,skill,fatigue),balance.combat.guard.absorption.shield.cap)
        actor.effects={};near(guard.absorb(tool,skill,fatigue),base)
    end
end
-- The same reader and Guard branch consume an NPC/biped actor's direct bonus.
actor.type={};actor.effects={}
local base=guard.absorb(tool,25,1)
actor.effects[defs.block.id]=5;near(guard.absorb(tool,25,1),base+0.05)
actor.type=playerType
print('PASS: actual Guard consumes +5 additive percentage points at all fatigue levels; cap, unequip, NPC branch, raw-skill independence and unchanged Perfect Parry window')
-- Native effect aggregation is the mocked engine boundary. Execute the actual
-- Guard reader on each registered source payload for Player, NPC and biped
-- local contexts; the block-power fixture separately owns healing/Mirror.
for _,kind in ipairs({playerType,{}, {}})do
    actor.type=kind
    for id in pairs(museum)do
        local effect=enchants[profiles[id].enchantmentId].effects[1]
        actor.effects={};local baseline=guard.absorb(tool,25,1)
        actor.effects[effect.id]=effect.magnitudeMin
        near(guard.absorb(tool,25,1),baseline+0.1)
        actor.effects={};near(guard.absorb(tool,25,1),baseline)
    end
end
actor.type=playerType
print('PASS: both museum sources and main payloads give the same +10 Guard percentage points in Player/NPC/biped contexts, with immediate removal')

local rules=require('scripts.Requiem.enchanting_rules')
local overrides=require('scripts.Requiem.enchanting_item_overrides')
local function item(id,profile)
    records[id]={id=id,kind='armor',type=8,enchant=profile.enchantmentId,
        mwscript=museum[id]and museum[id].script or nil}
    return{recordId=id,count=1,isValid=function()return true end}
end
for _,row in ipairs(expected)do
    local profile=profiles[row.id];local sourceItem=item(row.id,profile)
    assert(overrides.get(row.id)==profile)
    local plan=assert(rules.disenchantPlan(sourceItem))
    local wanted=permitted(row.teaches)
    if row.teaches and #wanted==0 then
        assert(not plan.allowed and plan.reason=='nontransferable-effect')
    elseif not row.teaches then
        assert(not plan.allowed,row.id..' unique shield protection')
        if museum[row.id]then
            assert(plan.reason=='script-sensitive')
            local before=copy(records[row.id])
            -- A registered Smithing origin preserves artifact protection even
            -- when the generated physical record has no museum script.
            local derived='Generated:shield:'..row.id
            local cache=sections.RequiemSmithingUpgradeCache
            cache.variants=cache.variants or{}
            cache.variants[derived:lower()]={originalRecordId=row.id,multiplier=1.05}
            local tempered=item(derived,profile)
            local temperPlan=rules.disenchantPlan(tempered)
            assert(not temperPlan.allowed and temperPlan.reason=='script-sensitive',
                'Museum temper lost its exact protected origin')
            assert(not rules.disenchantPlan(item('foreign:'..row.id,profile)).allowed,
                'Borrowed museum ENCH taught a recipe')
            assert(not rules.disenchantPlan(item('Generated:unregistered:'..row.id,profile)).allowed,
                'Unregistered museum copy taught a recipe')
            assert(equal(records[row.id],before)and records[row.id].mwscript==museum[row.id].script,
                'Source authentication mutated modeled museum script/identity')
        end
    else
        assert(plan.allowed,sourceItem.recordId..': '..plan.reason)
        assert(equal(plan.teaches,wanted),row.id..' separate allowed components')
        records[row.id].type=0
        assert(not rules.disenchantPlan(sourceItem).allowed,row.id..' wrong armor type')
        records[row.id].type=8;records[row.id].kind='clothing'
        assert(not rules.disenchantPlan(sourceItem).allowed,row.id..' foreign clothing type8')
        records[row.id].kind='armor'
        local known={};for _,key in ipairs(wanted)do known[key]=true end
        assert(rules.disenchantPlan(sourceItem,known).reason=='already-known')
        if#wanted>1 then known[wanted[#wanted]]=nil;assert(rules.disenchantPlan(sourceItem,known).allowed)end
        local enchant=enchants[profile.enchantmentId]
        local original=copy(enchant)
        -- Every component is authenticated, including excluded Light. It must
        -- neither teach illumination nor allow altered multi-effect payloads.
        for index,effect in ipairs(enchant.effects)do
            for _,field in ipairs({'range','duration','area','magnitudeMin','magnitudeMax'})do
                effect[field]=effect[field]+1
                assert(not rules.disenchantPlan(sourceItem).allowed,row.id..' altered '..index..' '..field)
                effect[field]=original.effects[index][field]
            end
        end
        enchant.type=core.magic.ENCHANTMENT_TYPE.CastOnUse
        assert(not rules.disenchantPlan(sourceItem).allowed,row.id..' altered trigger')
        enchant.type=original.type
        records[row.id].mwscript='foreign_script'
        assert(not rules.disenchantPlan(sourceItem).allowed,row.id..' script protection')
        records[row.id].mwscript=nil
        enchants.foreign_copy=copy(enchant);records[row.id].enchant='foreign_copy'
        assert(not rules.disenchantPlan(sourceItem).allowed,row.id..' altered ENCH identity')
        records[row.id].enchant=profile.enchantmentId
        local copied=item('foreign_'..row.id,profile)
        assert(not rules.disenchantPlan(copied).allowed,row.id..' borrowed private ENCH')
        assert(rules.disenchantPlan(sourceItem).allowed)
    end
end
print('PASS: sixteen ordinary shields authenticate complete fixed payloads and teach allowed components separately; Light stays excluded; nine protected sources include both museum scripts, registered tempers and counterfeit guards')
