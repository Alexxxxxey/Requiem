-- Real shared LOAD helpers and consumers. Native equipping and screen rendering
-- remain UNTESTED; this model proves one aggregate and owned source lifetimes.
local report=print
local function read(path)
    local file=assert(io.open(path));local value=file:read('*a');file:close();return value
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
        debug.traceback(tostring(actual)..' ~= '..tostring(wanted)))
end
local function compile(body,env)
    local fn=assert(loadstring(body));setfenv(fn,setmetatable(env,{__index=_G}));return fn()
end
local function between(text,first,last)
    local start=assert(text:find(first,1,true));local finish=assert(text:find(last,start+#first,true))
    return text:sub(start,finish-1)
end
local balance=require('scripts.Requiem.balance_config')
local allBoots=assert(balance.enchantingMvp.bootPassives)
local blind=assert(balance.illusion.blindPenalty)
local expected={['boots of blinding speed[unique]']='Morrowind.esm',
    ['boots of blinding speed_x']='Tribunal.esm'}
local group={profiles={}}
for _,profile in ipairs(allBoots.profiles)do
    if expected[profile.recordId]then group.profiles[#group.profiles+1]=profile end
end
assert(#group.profiles==2 and blind.effectId=='requiem_illusion_blind_penalty')
local profiles={}
for _,profile in ipairs(group.profiles)do
    assert(not profiles[profile.recordId]and expected[profile.recordId]==profile.sourceFile)
    profiles[profile.recordId]=profile
    assert(profile.sourceArmorType==5 and profile.sourceEnchantmentId=='blinding speed')
    assert(profile.enchantmentId=='requiem_boots_blinding_en'and#profile.enchantmentId<=31)
    assert(profile.trigger=='constant'and profile.disenchantable==false and profile.teaches==nil)
    assert(equal(profile.effects,{{id=blind.effectId,magnitude=100},
        {key='movementSpeed',magnitude=100}}),
        'Movement100 replaces raw Speed200; keep shared Blind100')
end

local source=read('scripts/Requiem/content.lua')
local aggregateBody=between(source,'local function registerBlindPenaltyEffect','local function registerWornItemPassives')
local wornBody=between(source,'local function registerWornItemPassives','local function registerTestSpell')
local loadBody=assert(source:match('local function onContentFilesLoaded%b()(.*)'))
assert(assert(loadBody:find('registerBlindPenaltyEffect()',1,true))
    <assert(loadBody:find('registerBootPassives()',1,true)),
    'The shared custom effect must exist before ENCH assignment validation')
for _,language in ipairs({'ru','en'})do
    local strings={}
    for key,value in ('\n'..read('l10n/Requiem/'..language..'.yaml')):gmatch('\n([%w_]+): "([^\n]*)"')do
        strings[key]=value:gsub('\\n','\n'):gsub('\\"','"')
    end
    local nativeBlind={id='blind',harmful=true,baseCost=3,speed=1.3}
    local nativeSpeed={id='fortifyattribute',hasAttribute=true}
    local original={id='blinding speed',type=3,cost=0,charge=0,isAutocalc=false,
        effects={{id='blind',range=0,area=0,duration=0,magnitudeMin=100,magnitudeMax=100},
            {id='fortifyattribute',affectedAttribute='speed',range=0,area=0,duration=0,
                magnitudeMin=200,magnitudeMax=200}}}
    local originalBefore=copy(original)
    local foreign={id='foreign_en',type=2,effects={{id='blind',magnitudeMin=7,magnitudeMax=7}}}
    local content={magicEffects={records={blind=nativeBlind,fortifyattribute=nativeSpeed,
        reflect={id='reflect'},[balance.pureBonuses.effects.movementSpeed.id]={id=balance.pureBonuses.effects.movementSpeed.id}}},enchantments={records={['blinding speed']=original,
        foreign_en=foreign},TYPE={ConstantEffect=3}},RANGE={Self=0}}
    local fixtureBalance=setmetatable({enchantingMvp={bootPassives=group}},{__index=balance})
    local env={balance=fixtureBalance,content=content,pureEffects=balance.pureBonuses.effects,
        LPreferred=function(key)return assert(strings[key],language..' missing '..tostring(key))end}
    local helper=compile(aggregateBody..'\nreturn registerBlindPenaltyEffect',env)
    local register=compile(wornBody..'\nreturn registerBootPassives',env)
    local oldEnabled=balance.illusion.enabled;balance.illusion.enabled=false
    assert(helper(),'Equipment aggregate must not depend on spell subsystem enablement')
    balance.illusion.enabled=oldEnabled
    local aggregate=assert(content.magicEffects.records[blind.effectId])
    assert(aggregate.template==nativeBlind and aggregate.name==strings[blind.nameKey]
        and aggregate.description==strings[blind.descriptionKey])
    assert(aggregate.school=='illusion'and aggregate.baseCost==0 and not aggregate.harmful)
    assert(aggregate.hasMagnitude and aggregate.hasDuration and not aggregate.hasAttribute
        and not aggregate.hasSkill and not aggregate.isAppliedOnce)
    assert(aggregate.onSelf and aggregate.onTouch and aggregate.onTarget and aggregate.unreflectable)
    assert(not aggregate.casterLinked and not aggregate.nonRecastable
        and not aggregate.allowsSpellmaking and not aggregate.allowsEnchanting)
    assert(helper()and content.magicEffects.records[blind.effectId]==aggregate,
        'Spell and boots must reuse the same registered aggregate')
    assert(register()==1,'Original and museum aliases must share exactly one private ENCH')
    local result=assert(content.enchantments.records.requiem_boots_blinding_en)
    assert(result.template==original and result.type==3 and not result.isAutocalc
        and result.cost==0 and result.charge==0 and#result.effects==2)
    for i,effect in ipairs(result.effects)do
        local wanted=group.profiles[1].effects[i]
        assert(effect.id==(wanted.id or balance.pureBonuses.effects[wanted.key].id) and effect.magnitudeMin==wanted.magnitude
            and effect.magnitudeMax==wanted.magnitude and effect.range==0
            and effect.area==0 and effect.duration==0 and effect.affectedSkill==nil)
        assert(effect.affectedAttribute==wanted.affectedAttribute)
        assert(effect.id~='blind'and effect.id~='reflect'and effect.id~='fortifyattribute')
    end
    assert(result.effects[2].id==balance.pureBonuses.effects.movementSpeed.id and result.effects[2].affectedAttribute==nil)
    assert(equal(original,originalBefore)and content.enchantments.records.foreign_en==foreign)
    assert(content.magicEffects.records.blind==nativeBlind and nativeBlind.harmful
        and nativeBlind.baseCost==3 and nativeBlind.speed==1.3 and not nativeBlind.template)
    -- Aliases with different bonuses must not silently overwrite each other.
    local conflict=copy(group);conflict.profiles[2].effects[2].magnitude=99
    local worn=compile(wornBody..'\nreturn registerWornItemPassives',env)
    assert(not pcall(worn,conflict),'Duplicate private payload must authenticate payload identity')
    content.magicEffects.records[blind.effectId]=nil;content.magicEffects.records.blind=nil
    assert(not helper()and not content.magicEffects.records[blind.effectId])
    content.magicEffects.records.blind=nativeBlind;balance.illusion.blindPenalty=nil
    assert(not helper()and not content.magicEffects.records[blind.effectId])
    balance.illusion.blindPenalty=blind
end
report('PASS: original/museum boots share custom Blind100 and movement speed100 without a raw attribute boost; LOAD order, RU/EN, inactive spell subsystem, private alias authentication and source preservation')

-- Source policy is the same authoritative table used for learning and
-- registered smithing/enchanting origins; private payload borrowing is denied.
package.loaded['scripts.Requiem.enchanting_item_overrides']=nil
local policies=require('scripts.Requiem.enchanting_item_overrides')
package.loaded['scripts.Requiem.smithing_upgrade_cache']={originalRecordId=function(item)return item.origin end}
package.loaded['scripts.Requiem.bound_weapon_records']={get=function()end}
for id,profile in pairs(profiles)do
    assert(policies.get(id)==profile)
    local item={recordId=id};local rec={id=id,enchant=profile.enchantmentId}
    assert(policies.resolvePolicy(item,rec).disenchantable==false)
    item={recordId='Generated:tempered-boots',origin=id}
    assert(policies.resolvePolicy(item,rec).disenchantable==false)
end
local borrowed=policies.resolvePolicy({recordId='foreign-boots'},
    {id='foreign-boots',enchant='requiem_boots_blinding_en'})
assert(borrowed.disenchantable==false and borrowed.reason=='item-blocked')

-- Reuse the actual blind owner's existing asynchronous native fixture. A worn
-- contribution is independent of the spell's own20-point additive delta.
local blindSource=read('tools/test_illusion_blind.lua')
local fixture=assert(loadstring(assert(blindSource:match('^(.-)\nassert%(def.kind=='))..'\nreturn fixture'))()
local function state(f)return f.owner.engineHandlers.onSave().blind end
for _,kind in ipairs({'npc','creature'})do
    local f=fixture({kind=kind,foreign=100})
    f.cast(20,1);f.step(.1);near(f.victim.effects[blind.effectId],120)
    f.reload();near(f.victim.effects[blind.effectId],120)
    f.sources:remove(state(f).activeSpellId);f.flush();f.owner.engineHandlers.onUpdate(.1)
    near(f.victim.effects[blind.effectId],100)
    assert(not state(f)and#f.deltaWrites==2)
    f.close()
    f=fixture({kind=kind,foreign=100})
    f.cast(20,2);f.step(.1);near(f.victim.effects[blind.effectId],120)
    -- Unequipping removes only the native item contribution, not spell debt.
    f.victim.effects[blind.effectId]=f.victim.effects[blind.effectId]-100
    near(f.victim.effects[blind.effectId],20)
    f.owner.engineHandlers.onInactive();f.flush();near(f.victim.effects[blind.effectId],0)
    f.close()
end
report('PASS: protected original/museum/derived boots and borrowed private payload; timed Blind save/load and exact cleanup preserve worn100; unequip preserves spell20')

-- Real shared physical Avoidance; item and spell magnitudes use the same
-- attacker aggregate for Player/NPC/Creature, one existing75% cap, no Magic.
local kinds={player={},npc={},creature={}}
local function actor(kind,power)
    local a={type=kinds[kind],kind=kind,effects={[blind.effectId]=power or 0}}
    a.isValid=function()return true end;return a
end
local Actor={objectIsInstance=function(a)return a and a.kind~=nil end,
    isDead=function()return false end,activeEffects=function(a)return{getEffect=function(_,id)
        assert(id~='blind','Native Blind cannot supply another miss formula')
        return{magnitude=a.effects[id]or 0}
    end}end}
local I={Combat={ATTACK_SOURCE_TYPES={Melee='melee',Ranged='ranged',Magic='magic'}}}
package.loaded['openmw.types']={Actor=Actor,Player=kinds.player,NPC=kinds.npc,Creature=kinds.creature}
package.loaded['openmw.interfaces']=I;package.loaded['openmw.core']={magic={}}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
local avoidance=dofile('scripts/Requiem/physical_avoidance.lua')
for _,kind in ipairs({'player','npc','creature'})do
    local attacker,victim=actor(kind,100),actor('npc',0)
    for _,route in ipairs({'melee','ranged'})do
        local contact={attacker=attacker,sourceType=route}
        near(avoidance.getBreakdown(victim,contact).chance,.75)
        attacker.effects[blind.effectId]=120
        near(avoidance.getBreakdown(victim,contact).chance,.75)
        attacker.effects[blind.effectId]=20
        near(avoidance.getBreakdown(victim,contact).chance,.2)
        attacker.effects[blind.effectId]=0
        near(avoidance.getBreakdown(victim,contact).chance,0)
        attacker.effects[blind.effectId]=100
    end
    near(avoidance.getBreakdown(victim,{attacker=attacker,sourceType='magic'}).chance,0)
end
local observer=actor('npc',100)
local vision=compile(between(read('scripts/Requiem/stealth_observer.lua'),
    'local function observerVisualRangeFactor','local function visualAutoConfirmReason')
    ..'\nreturn observerVisualRangeFactor',
    {balance=balance,Actor=Actor,self=observer,clamp=function(value,minimum,maximum)
        return math.max(minimum,math.min(maximum,value))end})
for _,row in ipairs({{120,0,100},{100,0,100},{20,.8,20},{0,1,0}})do
    observer.effects[blind.effectId]=row[1]
    local factor,power=vision();near(factor,row[2]);near(power,row[3])
end
print=report
report('PASS: actual common Avoidance reads worn/spell aggregate for all actor types, applies existing75% cap and excludes Magic; actual shared observer vision clamps/restores the same aggregate')
