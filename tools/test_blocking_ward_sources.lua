-- Execute the shared native-source authentication, including future shields.
local equipmentReads = 0
local Actor = {EQUIPMENT_SLOT={LeftRing=1,RightRing=2,CarriedLeft=3,CarriedRight=4},STANCE={Weapon=1,Spell=2}}
function Actor.objectIsInstance(o) return o and o.actor == true end
function Actor.isDead(o) return o.dead == true end
function Actor.getStance(o) return o.stance end
function Actor.getEquipment(o) equipmentReads=equipmentReads+1; return o.equipment end
local types = {Actor=Actor,Clothing={TYPE={Ring=8}},Armor={TYPE={Shield=8}},
    Player={objectIsInstance=function(o)return o.kind=='player' end},
    NPC={objectIsInstance=function(o)return o.kind=='npc' end},
    Creature={objectIsInstance=function(o)return o.kind=='creature' end,record=function(o)return o.creatureRecord end}}
function types.Clothing.objectIsInstance(o) return o.kind=='clothing' end
function types.Clothing.record(o) return o.record end
function types.Armor.objectIsInstance(o) return o.kind=='armor' end
function types.Armor.record(o) return o.record end
local native = {magic={ENCHANTMENT_TYPE={ConstantEffect=3},enchantments={records={ring_en={type=3},shield_en={type=3}}}}}
local balance={blockingWards={enabled=true,profiles={
    warlockBlock={recordId='ring_warlock_unique',enchantmentId='ring_en',sourceType='ring',ward={maxPower=100}},
}}}
package.loaded['openmw.types']=types
package.loaded['openmw.core']=native
package.loaded['scripts.Requiem.balance_config']=balance
local sources=require('scripts.Requiem.blocking_ward_sources')
local function object(data)
    data.isValid=function(o) return o.valid~=false end
    return data
end
local actor=object({actor=true,kind='npc',stance=1,equipment={}})
local function ring(id)
    return object({id=id,kind='clothing',recordId='ring_warlock_unique',count=1,parentContainer=actor,
        record={type=8,enchant='ring_en'}})
end
local a,b=ring('a'),ring('b')
assert(sources.profile('warlockBlock')==balance.blockingWards.profiles.warlockBlock)
assert(sources.profile('reflect')==nil)
assert(sources.forItem(a)=='warlockBlock' and sources.find(actor)==nil)
actor.equipment[2]=a
local token=assert(sources.find(actor))
assert(token.provider=='warlockBlock' and token.object==a and token.slot==2
    and token.recordId==a.recordId and token.enchantmentId=='ring_en')
assert(sources.validate(actor,token).object==a)
-- Same record and enchantment never authenticate a different physical instance.
actor.equipment[2]=b
assert(sources.validate(actor,token)==nil)
actor.equipment[1]=a
assert(sources.find(actor).object==a and sources.find(actor).slot==1)
assert(sources.validate(actor,token)==nil) -- moving the original also changes authority
token=sources.find(actor)
local function reject(field,value)
    local copy={};for key,item in pairs(token) do copy[key]=item end
    copy[field]=value
    assert(sources.validate(actor,copy)==nil,field)
end
reject('provider','reflect');reject('object',b);reject('slot',3)
reject('recordId','forged');reject('enchantmentId','forged')
actor.equipment[1],actor.equipment[2]=nil,nil
actor.equipment[3]=a
assert(sources.find(actor)==nil) -- inventory or another slot cannot act as a ring
actor.equipment[3]=nil;actor.equipment[1]=a
for _,change in ipairs({
    {'count',0},{'valid',false},{'parentContainer',b},{'recordId','ring_warlock_unique_x'},{'kind','armor'},
}) do
    local key,value=change[1],change[2];local old=a[key];a[key]=value
    assert(sources.find(actor)==nil,key);a[key]=old
end
local oldRecord=a.record
for _,record in ipairs({{type=9,enchant='ring_en'},{type=8,enchant='original_en'}}) do
    a.record=record;assert(sources.find(actor)==nil and sources.forItem(a)==nil)
end
a.record=oldRecord
native.magic.enchantments.records.ring_en.type=2
assert(sources.find(actor)==nil and sources.forItem(a)==nil)
native.magic.enchantments.records.ring_en.type=3
actor.dead=true;assert(sources.find(actor)==nil and sources.forItem(a)=='warlockBlock');actor.dead=false
actor.stance=2;assert(sources.find(actor)==nil);actor.stance=1
actor.valid=false;assert(sources.find(actor)==nil);actor.valid=true
actor.actor=false;assert(sources.find(actor)==nil);actor.actor=true
actor.kind='creature';actor.creatureRecord={id='dremora',isBiped=true}
assert(sources.find(actor).object==a and sources.validate(actor,sources.find(actor)))
actor.creatureRecord={id='golden saint',isBiped=true};assert(sources.find(actor).object==a)
actor.creatureRecord={id='nix-hound',isBiped=false};assert(sources.find(actor)==nil)
actor.kind='npc';actor.creatureRecord=nil
local originalGet=Actor.getEquipment
Actor.getEquipment=function() error('native failure') end
assert(sources.find(actor)==nil)
local reads=equipmentReads
assert(sources.find(actor,actor.equipment).object==a and equipmentReads==reads)
Actor.getEquipment=originalGet
-- Provider order is lexical, not table iteration order; two rings do not pool.
balance.blockingWards.profiles.aFirst=balance.blockingWards.profiles.warlockBlock
assert(sources.find(actor).provider=='aFirst' and sources.forItem(a)=='aFirst')
actor.equipment[2]=b
local visits={}
local fallback=assert(sources.find(actor,nil,function(source)
    visits[#visits+1]=source
    return source.provider=='warlockBlock' and source.object==b
end))
assert(#visits==4 and visits[1].provider=='aFirst' and visits[1].object==a
    and visits[2].provider=='aFirst' and visits[2].object==b)
assert(fallback.provider=='warlockBlock' and fallback.slot==2 and fallback.object==b
    and sources.validate(actor,fallback).object==b)
assert(sources.find(actor,nil,function()return false end)==nil)
assert(sources.find(actor,nil,function()return 'truthy-but-not-ready' end)==nil)
actor.equipment[2]=nil
balance.blockingWards.profiles.aFirst=nil
-- A future shield profile uses this same exact-item transport.
balance.blockingWards.profiles.shieldBlock={recordId='ward_shield',enchantmentId='shield_en',sourceType='shield',ward={maxPower=10}}
balance.blockingWards.profiles.shieldBlock.recordIds={'ward_shield','ward_shield_x'}
local shield=object({id='shield',kind='armor',recordId='ward_shield',count=1,parentContainer=actor,
    record={type=8,enchant='shield_en'}})
actor.equipment[1]=nil;actor.equipment[3]=shield
local shieldToken=assert(sources.find(actor))
assert(shieldToken.provider=='shieldBlock' and shieldToken.slot==3 and sources.validate(actor,shieldToken))
assert(sources.forItem(shield)=='shieldBlock')
actor.equipment[3]=nil;actor.equipment[1]=shield;assert(sources.find(actor)==nil)
actor.equipment[1]=nil;actor.equipment[3]=shield
shield.record.type=1;assert(sources.find(actor)==nil);shield.record.type=8
-- Use the real read-only smithing projection. A native generated shield keeps
-- its private ENCH, but only the GLOBAL-owned registered origin grants powers.
local cacheSections={RequiemSmithingUpgradeCache={variants={}},RequiemWeaponPoisonCache={}}
local cacheReads=0
package.loaded['openmw.storage']={globalSection=function(name)
    local section=assert(cacheSections[name],name)
    return{getCopy=function(_,key)cacheReads=cacheReads+1;return section[key]end}
end}
package.loaded['scripts.Requiem.smithing_upgrade_cache']=nil
package.loaded['scripts.Requiem.weapon_poison_cache']=nil
local generated=object({id='tempered-shield',kind='armor',recordId='Generated:tempered-shield',
    count=1,parentContainer=actor,record={type=8,enchant='shield_en'}})
actor.equipment[3]=generated
assert(sources.find(actor)==nil and sources.forItem(generated)==nil,'unregistered borrowed ENCH')
local variants=cacheSections.RequiemSmithingUpgradeCache.variants
variants[generated.recordId:lower()]={originalRecordId='other_shield',multiplier=1.1}
assert(sources.find(actor)==nil and sources.forItem(generated)==nil,'wrong registered origin')
variants[generated.recordId:lower()].originalRecordId='ward_shield'
local temperedToken=assert(sources.find(actor))
assert(temperedToken.object==generated and temperedToken.recordId=='ward_shield'
    and sources.forItem(generated)=='shieldBlock'
    and sources.validate(actor,temperedToken).object==generated)
-- Explicit museum aliases share the canonical provider, not its instance/slot
-- authority. A borrowed ENCH and an arbitrary similarly named copy still fail.
local museum=object({id='museum-shield',kind='armor',recordId='ward_shield_x',count=1,parentContainer=actor,
    record={type=8,enchant='shield_en'}})
for _,kind in ipairs({'player','npc','creature'})do
    actor.kind=kind;actor.creatureRecord=kind=='creature' and {isBiped=true} or nil
    actor.equipment[3]=museum
    local directReads=cacheReads
    local token=assert(sources.find(actor))
    assert(token.object==museum and token.recordId=='ward_shield' and token.slot==3
        and sources.forItem(museum)=='shieldBlock' and sources.validate(actor,token))
    assert(cacheReads==directReads,'direct museum alias must not read origin ledger')
    actor.equipment[3]=shield
    assert(sources.validate(actor,token)==nil,'original source reused museum instance authority')
    actor.equipment[3]=museum;museum.recordId='ward_shield_x_forged'
    assert(sources.find(actor)==nil and sources.validate(actor,token)==nil)
    museum.recordId='ward_shield_x';museum.record.enchant='original_en'
    assert(sources.find(actor)==nil and sources.validate(actor,token)==nil)
    museum.record.enchant='shield_en'
end
actor.kind='npc';actor.creatureRecord=nil;actor.equipment[3]=generated
variants[generated.recordId:lower()].originalRecordId='ward_shield_x'
local aliasTemperToken=assert(sources.find(actor))
assert(aliasTemperToken.recordId=='ward_shield' and aliasTemperToken.object==generated
    and sources.validate(actor,aliasTemperToken),'registered museum temper origin lost')
variants[generated.recordId:lower()].originalRecordId='ward_shield'
generated.record.enchant='original_en'
assert(sources.find(actor)==nil and sources.validate(actor,temperedToken)==nil,'wrong private ENCH')
generated.record.enchant='shield_en'
generated.record.type=1;assert(sources.find(actor)==nil);generated.record.type=8
generated.parentContainer=b;assert(sources.find(actor)==nil);generated.parentContainer=actor
actor.equipment[3]=shield
assert(sources.validate(actor,temperedToken)==nil,'another physical source cannot reuse token')
actor.equipment[3]=nil;actor.equipment[1]=a
local directReads=cacheReads
assert(sources.find(actor).object==a and cacheReads==directReads,'direct ring must not read origin ledger')
local ringId=a.recordId
a.recordId='Generated:ring'
variants[a.recordId:lower()]={originalRecordId=ringId,multiplier=1.1}
assert(sources.find(actor)==nil and sources.forItem(a)==nil and cacheReads==directReads,
    'ring identity remains exact even with an origin entry')
a.recordId=ringId;actor.equipment[1]=nil;actor.equipment[3]=shield
balance.blockingWards.enabled=false
assert(sources.profile('warlockBlock')==nil and sources.find(actor)==nil
    and sources.validate(actor,shieldToken)==nil and sources.forItem(shield)==nil)
balance.blockingWards.enabled=true
-- Loading the pure configuration access remains safe for ordinary Ward callers
-- whose fixture has no equipment/type enumerations at all.
package.loaded['scripts.Requiem.blocking_ward_sources']=nil
types.Actor={};types.Clothing=nil;types.Armor=nil
local sparse=require('scripts.Requiem.blocking_ward_sources')
assert(sparse.profile('warlockBlock'))
print('blocking Ward exact equipped original/museum sources, authenticated tempered shields, strict rings, private native ENCH, slots and deterministic selection passed')
