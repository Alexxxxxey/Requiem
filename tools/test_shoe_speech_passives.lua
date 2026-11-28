-- Actual shoe LOAD, learning policy and dialogue-bonus consumer.
-- Native equipping, quest recognition and displayed inventory remain UNTESTED.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function copy(v)if type(v)~='table'then return v end;local out={};for k,x in pairs(v)do out[k]=copy(x)end;return out end
local function equal(a,b)
    if type(a)~=type(b)then return false end;if type(a)~='table'then return a==b end
    for k,v in pairs(a)do if not equal(v,b[k])then return false end end
    for k in pairs(b)do if a[k]==nil then return false end end;return true
end
local function compile(body,env)local fn=assert(loadstring(body));setfenv(fn,setmetatable(env,{__index=_G}));return fn()end
local balance=require('scripts.Requiem.balance_config')
local cfg=assert(balance.enchantingMvp.shoePassives)
local defs=balance.pureBonuses.effects
local expected={
    {'shoes of st. rilms','shoesstrilms_en','requiem_shoes_st_rilms_en',15},
    {'shoes_of_conviction','zenithar_gospel_en','requiem_shoes_conviction_en',10},
    {'common_shoes_02_surefeet','surefeet_en_unique','requiem_shoes_surefeet_en',15,'impactResistance'},
}
assert(#cfg.profiles==3)
local byRecord={}
for _,p in ipairs(cfg.profiles)do assert(not byRecord[p.recordId]);byRecord[p.recordId]=p end
for _,row in ipairs(expected)do
    local p=assert(byRecord[row[1]])
    assert(p.sourceClothingType==1 and p.sourceEnchantmentId==row[2] and p.enchantmentId==row[3])
    assert(p.disenchantable==false and p.reason=='shoe-passive')
    assert(#p.effects==1 and p.effects[1].key==(row[5]or'speechChecks')and p.effects[1].magnitude==row[4])
    for _,removed in ipairs(balance.enchantingMvp.unenchantedApparel.profiles)do assert(removed.recordId~=row[1])end
end
local source=read('scripts/Requiem/content.lua')
local pureBody=assert(source:match('(local function registerPureEffect%b().-)\nlocal function registerWornItemPassives'))
local wornBody=assert(source:match('(local function registerWornItemPassives%b().-)\nlocal function registerSanguineArtifacts'))
local wrappers=assert(source:match('(local function registerSanguineArtifacts%b().-)\nlocal function registerTestSpell'))
local loadBody=assert(source:match('local function onContentFilesLoaded%b()(.*)'))
assert(assert(loadBody:find('registerPureEffect(key, def)',1,true))<assert(loadBody:find('registerShoePassives()',1,true)))
local localization=compile('return '..assert(source:match('local effectLocalization = (%b{})')), {})
local function strings(lang)
    local out={};for key,value in ('\n'..read('l10n/Requiem/'..lang..'.yaml')):gmatch('\n([%w_]+): "([^\n]*)"')do
        assert(not out[key],lang..' duplicate '..key);out[key]=value
    end;return out
end
local english=strings('en')
local visible,magic
for _,lang in ipairs({'ru','en'})do
    local text=strings(lang)
    local templates={fortifyskill={id='fortifyskill',name='Native skill',icon='native-skill-icon'}}
    local enchants,originals={},{}
    for _,row in ipairs(expected)do
        local sourceMagnitude=row[1]=='shoes of st. rilms'and 5 or row[4]
        local original={id=row[2],type=2,cost=23,charge=115,isAutocalc=true,
            effects={{id='fortifyattribute',affectedAttribute='personality',range=0,area=0,duration=30,
                magnitudeMin=sourceMagnitude,magnitudeMax=sourceMagnitude}}}
        if row[5]then
            original={id=row[2],type=3,cost=0,charge=0,isAutocalc=true,effects={}}
            for index=1,2 do original.effects[index]={id='fortifyskill',affectedSkill='acrobatics',range=0,area=0,duration=1,magnitudeMin=3,magnitudeMax=3}end
        end
        originals[row[2]]=original;enchants[row[2]]=original
    end
    local foreign={id='foreign_source',effects={{id='restorefatigue',range=0,duration=30,magnitudeMin=7,magnitudeMax=7}}}
    enchants.foreign_source=foreign
    local before=copy(originals)
    local templateBefore=copy(templates.fortifyskill)
    local content={magicEffects={records=templates},enchantments={records=enchants,TYPE={ConstantEffect=3}},
        spells={records={}},potions={records={}},ingredients={records={}},RANGE={Self=0}}
    local env={content=content,balance=balance,pureEffects=defs,effectLocalization=localization,
        L=function(key)return assert(english[key])end,LPreferred=function(key)return assert(text[key])end,
        requiemDebugEnabled=function()return false end}
    local registerPure=compile(pureBody..'\nreturn registerPureEffect',env)
    assert(registerPure('speechChecks',defs.speechChecks));assert(registerPure('impactResistance',defs.impactResistance))
    local effectRecord=assert(templates[defs.speechChecks.id])
    assert(not effectRecord.hasSkill and not effectRecord.hasAttribute)
    assert(english[localization.speechChecks.name] and text[localization.speechChecks.description])
    local register=compile(wornBody..'\n'..wrappers..'\nreturn registerShoePassives',env)
    assert(register()==3)
    local installed={}
    for _,row in ipairs(expected)do
        local p=byRecord[row[1]];local record=assert(enchants[p.enchantmentId])
        installed[p.enchantmentId]=record
        assert(record.template==originals[p.sourceEnchantmentId])
        assert(record.type==3 and record.cost==0 and record.charge==0 and not record.isAutocalc)
        assert(#record.effects==1)
        local e=record.effects[1]
        assert(e.id==defs[row[5]or'speechChecks'].id and e.magnitudeMin==row[4] and e.magnitudeMax==row[4])
        assert(e.range==0 and e.area==0 and e.duration==0 and not e.affectedSkill and not e.affectedAttribute)
        assert(e.id~='fortifyskill' and e.id~='fortifyattribute' and e.id~='reflect')
        assert(enchants[row[2]]==originals[row[2]] and equal(originals[row[2]],before[row[2]]),
            'native shared source must remain owned by foreign users')
    end
    assert(enchants.foreign_source==foreign and equal(templates.fortifyskill,templateBefore))
    package.loaded['openmw.content']=content
    package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
    dofile('scripts/Requiem/pure_bonus_migration.lua').engineHandlers.onContentFilesLoaded()
    for id,record in pairs(installed)do assert(enchants[id]==record,'later pure migration replaced shoe')end
    for id,original in pairs(originals)do assert(enchants[id]==original and equal(original,before[id]))end
    visible,magic=enchants,templates
end
report('PASS: actual shoe LOAD gives private CE Speech15/10 and SurefeetImpact15, preserves authentic duplicate Acrobatics3 source rows/shared templates/RUEN, no native skill/attribute mutation, later migration stable')

local nativeRecords,sections={},{}
package.loaded['openmw.storage']={globalSection=function(name)
    sections[name]=sections[name] or {};return {get=function(_,key)return sections[name][key]end,
        getCopy=function(_,key)return copy(sections[name][key])end}
end}
local function typeApi(kind)return {objectIsInstance=function(item)return nativeRecords[item.recordId] and nativeRecords[item.recordId].kind==kind end,
    record=function(item)return nativeRecords[item.recordId]end,TYPE={}}end
local actor={effects={}}
local Actor={objectIsInstance=function(a)return a==actor end,activeEffects=function(a)
    return {getEffect=function(_,id)return {magnitude=a.effects[id] or 0}end}
end,activeSpells=function()return {}end}
package.loaded['openmw.types']={Actor=Actor,Weapon=typeApi('weapon'),Armor=typeApi('armor'),Clothing=typeApi('clothing'),
    Book=typeApi('book'),Miscellaneous=typeApi('misc'),Creature={},Item={}}
package.loaded['openmw.types'].Weapon.TYPE={MarksmanBow=9,MarksmanThrown=11,Arrow=12,Bolt=13}
package.loaded['openmw.core']={magic={enchantments={records=visible},effects={records=magic},
    ENCHANTMENT_TYPE={ConstantEffect=3},RANGE={Self=0,Touch=1,Target=2}}}
local catalog=require('scripts.Requiem.enchantment_catalog')
local beforeKeys=table.concat(catalog.learnableKeys(),'|')
package.loaded['openmw.interfaces']={}
local rules=require('scripts.Requiem.enchanting_rules')
local function denied(id,record)
    nativeRecords[id]=record
    local plan=assert(rules.disenchantPlan({recordId=id,isValid=function()return true end}))
    assert(not plan.allowed,id..' became learnable');return plan.reason
end
-- Surefeet's removed Acrobatics archetype was already unavailable both before
-- and after the ordinary pure migration; its new passive loses no teaching.
local policy=require('scripts.Requiem.enchanting_item_overrides')
local surefeetId='common_shoes_02_surefeet'
local surefeetPolicy=policy.overrides[surefeetId]
policy.overrides[surefeetId]=nil
local baseline={surefeet_en_unique=copy(visible.surefeet_en_unique)}
package.loaded['openmw.core'].magic.enchantments.records=baseline
local oldSurefeet={id=surefeetId,kind='clothing',type=1,enchant='surefeet_en_unique',mwscript='',enchantCapacity=60}
assert(denied(surefeetId,oldSurefeet)=='removed-effect')
package.loaded['openmw.content']={enchantments={records=baseline},magicEffects={records={}},
    spells={records={}},potions={records={}},ingredients={records={}},RANGE={Self=0}}
dofile('scripts/Requiem/pure_bonus_migration.lua').engineHandlers.onContentFilesLoaded()
assert(denied(surefeetId,oldSurefeet)=='removed-effect')
assert(equal(baseline.surefeet_en_unique,visible.surefeet_en_unique))
policy.overrides[surefeetId]=surefeetPolicy
package.loaded['openmw.core'].magic.enchantments.records=visible
for _,row in ipairs(expected)do
    local record={id=row[1],kind='clothing',type=1,enchant=row[3],mwscript='',enchantCapacity=60}
    assert(denied(row[1],record)=='shoe-passive')
    local derived='Generated:shoe:'..row[1];local inherited=copy(record);inherited.id=derived
    sections.RequiemSmithingUpgradeCache.variants=sections.RequiemSmithingUpgradeCache.variants or {}
    sections.RequiemSmithingUpgradeCache.variants[derived:lower()]={originalRecordId=row[1],multiplier=1.05}
    assert(denied(derived,inherited)=='shoe-passive')
    local clone='foreign:'..row[1];local copied=copy(record);copied.id=clone
    assert(denied(clone,copied)=='item-blocked')
end
assert(table.concat(catalog.learnableKeys(),'|')==beforeKeys)

-- The common pure reader feeds the actual deterministic dialogue formula.
-- Item bonuses do not mutate the raw skill or unlock its perk-gated scaling.
local pure=require('scripts.Requiem.pure_bonuses')
local speechSource=read('scripts/Requiem/speechcraft.lua')
local effectiveBody=assert(speechSource:match('(local function effectiveDialogueSpeech%b().-)\nlocal function playerCombatThreat'))
local hasSilver=false
local base=30
local effective=compile(effectiveBody..'\nreturn effectiveDialogueSpeech',{
    balance=balance,cfg=balance.speechcraft,self=actor,pureBonuses=pure,
    playerSkill=function(id)assert(id=='speechcraft');return base end,
    speechcraftPerks=function()return {silverTongue=hasSilver}end,
    number=function(value,fallback)return tonumber(value) or fallback or 0 end,
    clamp=function(value,low,high)return math.max(low,math.min(high,value))end})
for _,value in ipairs({0,10,15,25,30,0})do
    actor.effects[defs.speechChecks.id]=value
    for _,silver in ipairs({false,true})do
        hasSilver=silver
        local total,raw,skill,perk,magicBonus=effective()
        local silverBonus=silver and balance.perks.speechcraft.silverTongue.dialogueCheckBonus or 0
        assert(raw==base and skill==(silver and base or 0) and perk==silverBonus and magicBonus==value)
        assert(total==skill+perk+value)
        assert(pure.get(actor,'speechCheckBonus').speechCheckBonus==value)
        assert(pure.get(actor,'barterPercent').barterPercent==0)
    end
end
report('PASS: actual learning policy blocks all3 shoes, registered origins and same-private-ENCH copies; Surefeet raw/pure teaching already denied; catalogue unchanged; dialogue consumes15/10, additive sources/removal, raw skill and Silver Tongue gate preserved')

-- The third shoe uses the existing common force-reduction owner, including its
-- ordinary cap; it grants no Speech, Acrobatics, raw skill or fall protection.
local function between(s,a,b)local first=assert(s:find(a,1,true));local last=assert(s:find(b,first+#a,true));return s:sub(first,last-1)end
Actor.EQUIPMENT_SLOT={Helmet=1,Cuirass=2,Greaves=3,Boots=4,LeftPauldron=5,RightPauldron=6,LeftGauntlet=7,RightGauntlet=8}
Actor.getEquipment=function()return{}end
local impact=compile('local M={}\n'..between(read('scripts/Requiem/impact_model.lua'),'local IMPACT_BODY_SLOTS','local function targetSizeMultiplier')
    ..'\nreturn M.calculateImpactResistance',{Actor=Actor,Armor={objectIsInstance=function()return false end},
    Player={objectIsInstance=function()return false end},NPC={objectIsInstance=function()return false end},I={},
    cfg=balance.combat.impact,number=function(v,d)return tonumber(v)or d or 0 end,
    clamp=function(v,a,b)return math.max(a,math.min(b,v))end,armorWeightModel={getItemBreakdown=function()error('no armor')end}})
actor.effects={}
for _,external in ipairs({0,15,45,80})do
    actor.effects[defs.impactResistance.id]=external+visible.requiem_shoes_surefeet_en.effects[1].magnitudeMin
    local result=impact(actor);assert(math.abs(result.resistance-math.min(.75,(15+external)/100))<1e-8)
    assert(math.abs(result.forceMultiplier-(1-result.resistance))<1e-8)
    assert(pure.get(actor).speechCheckBonus==0)
end
actor.effects={};assert(impact(actor).resistance==0)
report('PASS: Surefeet actual Impact15 composes with external sources under75% cap, reduces force and removes cleanly without Speech/Acrobatics side effects')
