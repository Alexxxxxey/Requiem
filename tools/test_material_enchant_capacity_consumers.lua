-- Approved Lua capacities through the existing rules and actual GLOBAL self/NPC
-- creation. Winning native records/replacer assets remain unchanged. Engine
-- record APIs are modeled; live gameplay and inventory rendering are UNTESTED.
local f=dofile('tools/test_staff_enchanting.lua')
local balance=require('scripts.Requiem.balance_config')
local capacity=require('scripts.Requiem.equipment_enchantment_capacity')
local catalog=require('scripts.Requiem.enchantment_catalog')
local active=require('scripts.Requiem.active_item_enchanting')
local rules,types=f.rules,f.types
local options={maxSoulPower=600,allowDual=true}
f.I.RequiemEnchanting=f.global.interface
local originalCreatureRecord=types.Creature.record
types.Creature.record=function(id)
    if id=='golden saint'then return {id=id,name=id,soulValue=400}end
    return originalCreatureRecord(id)
end
local function soulGem(power)
    local soul=f.gem(power)
    if power==400 then soul.data.soul='golden saint'end
    return soul
end

-- These flags model the public supported effect records, not effect balance.
for key,def in pairs(catalog.entries)do
    if def.policy=='learnable'then
        if active.get(key)then
            local id=active.markerEffect(key)
            f.effects[id]={id=id,hasMagnitude=false,hasDuration=false}
        else
            for _,id in ipairs(def.aliases or{})do
                f.effects[id]={id=id,hasMagnitude=not f.staffs.get(key)and key~='soul_trap',
                    hasDuration=not f.staffs.get(key)}
            end
        end
    end
end

local originalRecords={}
local function equal(a,b)
    assert(type(a)==type(b),'record field type changed')
    if type(a)~='table'then assert(a==b,'native field changed');return end
    for key,value in pairs(a)do assert(b[key]~=nil,'native field removed');equal(value,b[key])end
    for key in pairs(b)do assert(a[key]~=nil,'native field inserted')end
end
local function seed(id,kind,subtype,expected,originalCapacity)
    local rec={id=id,name=id,kind=kind,type=subtype,enchant='',mwscript='',
        enchantCapacity=assert(originalCapacity),value=50,weight=5,speed=1.2,reach=.75,health=300,
        model='meshes/replacer/'..id..'.nif',icon='icons/replacer/'..id..'.dds'}
    -- The pure owner accepts TES3 subtype values. This fixture deliberately
    -- renumbers the public Clothing API; runtime must convert named API enums.
    local native=f.copy(rec)
    if kind=='clothing'then
        local subtypeNames={Ring=8,Amulet=9,Robe=4,LGlove=6,RGlove=5,Shoes=1,Belt=3}
        for name,value in pairs(subtypeNames)do
            if subtype==types.Clothing.TYPE[name]then native.type=value end
        end
    end
    local cap=capacity.resolve(id,kind,native)
    assert(cap==expected,id..' approved capacity '..tostring(cap)..' ~= '..expected)
    f.records[id]=rec;originalRecords[id]=f.copy(rec)
    local item=f.object(id)
    assert(rules.capacity(item)==expected,id..' Lua capacity was not consumed')
    assert(rec.enchantCapacity==originalCapacity and rec.enchantCapacity~=expected,
        'logical capacity was written into the winning native source')
    return item
end
local function plan(id,power,keys,opts)
    return rules.creationPlan(f.object(id),soulGem(power),keys or{'fire_damage'},opts or options)
end

local expectedWeapons={
    {'iron dagger',80,8,2},{'steel dagger',120,12,2},{'glass dagger',300,30,1.2},
    {'daedric dagger',600,40,6},{'bm ice dagger',800,40,6.5},
}
for _,case in ipairs(expectedWeapons)do
    seed(case[1],'weapon',types.Weapon.TYPE.ShortBladeOneHand,case[2],case[4])
    local low=assert(plan(case[1],60,nil,{maxSoulPower=60}))
    local high=assert(plan(case[1],400)) -- real Golden Saint soul, not a fictitious 600 soul
    assert(low.magnitude==5 and low.capacity==case[2])
    assert(high.magnitude==rules.weaponMagnitude('fire_damage',case[3])
        and high.capacity==case[2]and high.charge==400)
    assert(high.normalPowerValue==case[3]and high.cost==case[3],
        'capacity adjustment changed charge/power conversion')
end
-- The ordinary native Saint400 limits both high-capacity materials naturally.
-- An admitted600 soul is a separate gate-boundary model, not a new soul source.
for _,id in ipairs({'daedric dagger','bm ice dagger'})do
    local ordinary=assert(plan(id,400))
    local stronger=assert(plan(id,600))
    assert(ordinary.soul.soulId=='golden saint' and ordinary.soulPower==400
        and ordinary.budget==400 and ordinary.normalPowerValue==40)
    assert(stronger.soulPower==600 and stronger.budget==600
        and stronger.normalPowerValue==60 and stronger.charge==600 and stronger.cost==60
        and stronger.magnitude==rules.weaponMagnitude('fire_damage',60)
        and stronger.magnitude>ordinary.magnitude,
        id..' failed min(material capacity, admitted soul) without strength ceilings')
end
local dual=assert(plan('bm ice dagger',400,{'fire_damage','frost_damage'}))
assert(dual.dualEffect and dual.effects[1].magnitude==21 and dual.effects[2].magnitude==21
    and dual.charge==400 and dual.cost==48,'converted single then dual60% changed raw payment')
local _,why=plan('bm ice dagger',400,nil,{maxSoulPower=60})
assert(why=='soul-too-strong','higher capacity bypassed the first-perk soul limit')

-- Uniform family capacity includes all pieces; policy still rejects pauldrons.
for _,case in ipairs({
    {'daedric_boots',types.Armor.TYPE.Boots,26.3},
    {'daedric_shield',types.Armor.TYPE.Shield,150},
    {'daedric_towershield',types.Armor.TYPE.Shield,225},
    {'daedric_cuirass',types.Armor.TYPE.Cuirass,60},
    {'daedric_pauldron_left',types.Armor.TYPE.LPauldron,6},
})do seed(case[1],'armor',case[2],600,case[3])end
local pauldron=f.object('daedric_pauldron_left')
local allowed,reason=rules.canEnchantItem(pauldron)
assert(not allowed and reason=='pauldron-enchanting-forbidden')
assert(not rules.effectCompatible('fortify_health','armor',f.records[pauldron.recordId]))
seed('bm_ice_cuirass','armor',types.Armor.TYPE.Cuirass,800,18)
assert(plan('bm_ice_cuirass',400,{'fortify_health'}).magnitude==60)
assert(plan('daedric_cuirass',400,{'fortify_health'}).magnitude==60)
for _,id in ipairs({'daedric_cuirass','bm_ice_cuirass'})do
    local stronger=assert(plan(id,600,{'fortify_health'}))
    assert(stronger.budget==600 and stronger.normalPowerValue==60
        and stronger.magnitude==rules.passiveMagnitude('fortify_health',60)
        and stronger.charge==0 and stronger.cost==0)
end

seed('exquisite_ring_01','clothing',types.Clothing.TYPE.Ring,300,120)
seed('exquisite_robe_01','clothing',types.Clothing.TYPE.Robe,340,40)
assert(plan('exquisite_ring_01',400,{'fortify_health'}).magnitude==45)
assert(plan('exquisite_robe_01',400,{'fortify_health'}).magnitude==51)
for _,case in ipairs({{'common_shirt_01',types.Clothing.TYPE.Shirt},
    {'common_pants_01',types.Clothing.TYPE.Pants},{'common_skirt_01',types.Clothing.TYPE.Skirt}})do
    f.records[case[1]]={id=case[1],name=case[1],kind='clothing',type=case[2],enchantCapacity=400}
    local permitted,blocked=rules.canEnchantItem(f.object(case[1]))
    assert(not permitted and blocked=='unsupported-clothing-type',
        'high native capacity enabled an expressly forbidden clothing slot')
end

-- A high-capacity base never makes a source-less activation transferable.
seed('steel_boots','armor',types.Armor.TYPE.Boots,120,8.8)
assert(not plan('steel_boots',400,{'item_waterwalking'}))
assert(not plan('steel_boots',400,{'item_levitation'}))
assert(plan('steel_boots',400,{'movement_speed'}))
for id,base in pairs(f.staffs.bases)do
    local rec={id=id,kind='weapon',type=types.Weapon.TYPE.BluntTwoWide,enchant=''}
    assert(capacity.resolve(id,'weapon',rec)==base.capacity,
        'dedicated staff gate and shared Lua material owner disagree for '..id)
end
assert(plan('steel staff',90,{'staff_requiem_fireball'}),
    'Steel120 no longer reaches unchanged Adept80 capacity threshold')
local _,blocked=plan('wooden staff',400,{'staff_requiem_fireball'})
assert(blocked=='staff-capacity-too-low')
local staffBlank='Generated:capacity-tempered-staff'
f.records[staffBlank]=f.copy(f.records['silver staff']);f.records[staffBlank].id=staffBlank
f.storageSections.RequiemSmithingUpgradeCache.variants={
    [staffBlank:lower()]={originalRecordId='silver staff',multiplier=1.25}}
assert(rules.capacity(f.object(staffBlank))==0,
    'registered temper origin widened the exact eight eligible blank-staff IDs')
local eligible,staffReason=rules.canEnchantItem(f.object(staffBlank))
assert(not eligible and staffReason=='no-enchant-capacity')
for id,entry in pairs(f.global.engineHandlers.onSave().crafted)do
    if entry.effectKey and f.staffs.bases[entry.baseId]then
        assert(rules.capacity(f.object(id))==f.staffs.bases[entry.baseId].capacity,
            'authenticated current casting staff lost its displayed logical capacity')
    end
end

-- Capacity never authorizes an artifact or scrubs an existing enchantment.
seed('claymore_chrysamere_unique','weapon',types.Weapon.TYPE.LongBladeTwoHand,120,50)
allowed,reason=rules.canEnchantItem(f.object('claymore_chrysamere_unique'))
assert(not allowed and reason=='unique-or-quest-id')
local enchanted=f.records['glass dagger'];enchanted.enchant='existing_payload'
allowed,reason=rules.canEnchantItem(f.object('glass dagger'))
assert(not allowed and reason=='already-enchanted');enchanted.enchant=''

-- Other mods' records keep their own capacity. Names and matching replacer
-- meshes never authenticate another record as an original Requiem material.
local unknown='othermod_stalhrim_copy'
f.records[unknown]=f.copy(f.records['bm ice dagger'])
f.records[unknown].id=unknown;f.records[unknown].name='bm ice dagger'
f.records[unknown].enchantCapacity=37
assert(rules.capacity(f.object(unknown))==37 and plan(unknown,400).magnitude==3,
    'unlisted third-party record lost its native capacity fallback')
local forged='Generated:capacity-name-only'
f.records[forged]=f.copy(f.records[unknown]);f.records[forged].id=forged
assert(rules.capacity(f.object(forged))==37,
    'generated name/model alone borrowed the official material capacity')

-- Both self creation and the paid NPC service call the same authoritative plan.
f.records.gold_001={id='gold_001',name='Gold',kind='misc'};f.object('gold_001',1000000)
function f.inv:countOf(id)local n=0;for _,o in ipairs(self.getAll())do
    if o.recordId==id then n=n+o.count end end;return n end
function f.inv:findAll(id)local out={};for _,o in ipairs(self.getAll())do
    if o.recordId==id then out[#out+1]=o end end;return out end
local made={}
local function create(id,keys,service,power)
    local item,soul=f.object(id),soulGem(power or 400);item.data.condition=27
    local preview=assert(rules.creationPlan(item,soul,keys,options))
    local winning=f.copy(preview.record)
    local gold=f.inv:countOf('gold_001')
    f.global.eventHandlers.RequiemEnchantingCreate({actor=f.actor,item=item,soulGem=soul,
        effectKeys=keys,hasFundamentals=true,maxSoulPower=600,allowDual=true,
        serviceActor=f.artisan('elbert nermarc'),serviceMode=service,token=876})
    local result=assert(f.last('RequiemEnchantingCreateResult'))
    assert(result.ok,result.reason)
    assert(item.count==0 and soul.count==0)
    local rec=assert(f.records[result.resultRecordId])
    assert(rec.enchantCapacity==winning.enchantCapacity and rec.enchantCapacity~=preview.capacity
        and rec.weight==winning.weight and rec.speed==winning.speed and rec.reach==winning.reach
        and rec.health==winning.health and rec.model==winning.model and rec.icon==winning.icon,
        'generated template changed winning native capacity/replacer assets/physical fields')
    equal(preview.record,winning)
    local created
    for _,o in ipairs(f.objects)do if o.recordId==rec.id then created=o end end
    assert(created and created.data.condition==27)
    assert(rules.capacity(created)==preview.capacity,
        'created item lost its Lua capacity through the authenticated current origin')
    local entry=assert(f.global.engineHandlers.onSave().crafted[rec.id])
    local payload=assert(f.enchants[entry.payloadEnchantmentId or rec.enchant])
    assert(payload.effects[1].magnitudeMin==preview.effects[1].magnitude
        and payload.effects[1].magnitudeMax==preview.effects[1].magnitude,
        'GLOBAL commit disagrees with preview strength')
    assert(service and f.inv:countOf('gold_001')<gold or not service and f.inv:countOf('gold_001')==gold)
    made[#made+1]={item=created,record=rec,entry=entry,capacity=preview.capacity,
        nativeCapacity=winning.enchantCapacity,model=winning.model,icon=winning.icon,
        magnitude=payload.effects[1].magnitudeMin}
    return rec
end
local selfMade=create('bm ice dagger',{'fire_damage'},false)
local npcMade=create('bm ice dagger',{'fire_damage'},true)
assert(selfMade.enchantCapacity==npcMade.enchantCapacity)
create('daedric dagger',{'fire_damage'},false,600)
create('bm ice dagger',{'fire_damage'},true,600)
create('bm_ice_cuirass',{'fortify_health'},false)
create('exquisite_ring_01',{'fortify_health'},true)
-- Exact authored cursed identities reuse their existing ordinary material
-- identity for capacity, preserving both the curse and winning native record.
local cursed='rq_cursed_daedric_longsword'
f.records[cursed]=f.copy(f.records['daedric dagger'])
f.records[cursed].id=cursed;f.records[cursed].name=cursed
f.records[cursed].type=types.Weapon.TYPE.LongBladeOneHand
f.records[cursed].enchantCapacity=18
originalRecords[cursed]=f.copy(f.records[cursed])
local curses=require('scripts.Requiem.daedra_equipment_rules')
assert(rules.capacity(f.object(cursed))==600 and plan(cursed,400).magnitude==35
    and curses.isCursed(cursed),'authored cursed Daedric source lost capacity or curse')
local enchantedCursed=create(cursed,{'fire_damage'},false)
assert(curses.isCursed(enchantedCursed.id),'capacity-aware creation stripped the existing curse')

-- Existing registered temper/coating origins carry logical capacity while all
-- winning template fields retain their original small native values.
local tempered='Generated:capacity-temper'
f.records[tempered]=f.copy(f.records['bm ice dagger']);f.records[tempered].id=tempered
f.storageSections.RequiemSmithingUpgradeCache.variants={
    [tempered:lower()]={originalRecordId='bm ice dagger',multiplier=1.25}}
assert(plan(tempered,400).magnitude==35)
create(tempered,{'fire_damage'},false)
local coated='Generated:capacity-coated'
f.records[coated]=f.copy(f.records[tempered]);f.records[coated].id=coated
f.storageSections.RequiemWeaponPoisonCache.origins={[coated:lower()]=tempered}
assert(rules.capacity(f.object(coated))==800 and plan(coated,400).magnitude==35,
    'registered coating then temper chain lost logical material capacity')
create(coated,{'fire_damage'},true)
-- A forged circular current-origin projection must not grant either material
-- values or a native fallback that conceals the invalid chain.
local origins=f.storageSections.RequiemEnchantingOrigins.origins
for _,id in ipairs({'Generated:capacity-cycle-a','Generated:capacity-cycle-b'})do
    f.records[id]=f.copy(f.records[unknown]);f.records[id].id=id
end
origins['generated:capacity-cycle-a']='Generated:capacity-cycle-b'
origins['generated:capacity-cycle-b']='Generated:capacity-cycle-a'
assert(rules.capacity(f.object('Generated:capacity-cycle-a'))==0,
    'cyclic origin used a material/native fallback')
origins['generated:capacity-cycle-a']=nil;origins['generated:capacity-cycle-b']=nil
local malformed='Generated:capacity-malformed-origin'
f.records[malformed]=f.copy(f.records[unknown]);f.records[malformed].id=malformed
for _,value in ipairs({{},17,''})do
    origins[malformed:lower()]=value
    assert(rules.capacity(f.object(malformed))==0,
        'malformed registered origin retained a native fallback')
end
origins[malformed:lower()]=nil
local saved=f.copy(f.global.engineHandlers.onSave())
for _,row in ipairs(made)do row.item.data.enchantmentCharge=17 end
f.global.engineHandlers.onNewGame();f.global.engineHandlers.onLoad(saved)
for _,row in ipairs(made)do
    local entry=assert(f.global.engineHandlers.onSave().crafted[row.record.id])
    assert(entry.baseId==row.entry.baseId and row.record.enchantCapacity==row.nativeCapacity
        and rules.capacity(row.item)==row.capacity and row.record.model==row.model
        and row.record.icon==row.icon and row.item.data.enchantmentCharge==17,
        'current-save load changed logical/native capacity, assets, ownership or charge')
    local payload=f.enchants[entry.payloadEnchantmentId or row.record.enchant]
    assert(payload.effects[1].magnitudeMin==row.magnitude,'current save recomputed effect strength')
end
for id,original in pairs(originalRecords)do equal(f.records[id],original)end
print('PASS Lua material capacities: actual creationPlan with real400 soul, soul gates/linear single then dual conversion, uniform armor and retained bans/protections, both boot utilities, staff gates, unchanged winning native records and replacer assets; own/NPC GLOBAL templates, authenticated temper/coating/current-save origins, unknown-native fallback and cycle rejection; shared effect scales retained')
