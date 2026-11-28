-- Real GLOBAL creation/current-save owner and real shared physical metadata.
-- Enchanting must retain a launcher's material/class/weight without replacing
-- its generated identity, crafted price or native strike delivery.
local report=print
local f=dofile('tools/test_staff_enchanting.lua')
local W=f.types.Weapon.TYPE
local bases={
    {id='steel longbow',type=W.MarksmanBow,material='steel',class='heavy',weight=5,value=125,damage=48},
    {id='dwarven crossbow',type=W.MarksmanCrossbow,material='dwemer',class='heavy',weight=12,value=500,damage=72},
}
for _,base in ipairs(bases)do
    f.records[base.id]={id=base.id,name=base.id,kind='weapon',type=base.type,
        weight=base.weight,value=base.value,speed=1,reach=1,enchantCapacity=100}
end
local function create(id,effect)
    local item,soul=f.object(id),f.gem(100)
    item.data.condition=42
    f.global.eventHandlers.RequiemEnchantingCreate({actor=f.actor,item=item,soulGem=soul,
        effectKeys={effect or 'fire_damage'},hasFundamentals=true,maxSoulPower=600,
        baseId='daedric long bow',origin='daedric long bow'})
    local reply=assert(f.last('RequiemEnchantingCreateResult'))
    assert(reply.ok,reply.reason)
    assert(item.count==0 and soul.count==0)
    for _,object in ipairs(f.objects)do
        if object.recordId==reply.resultRecordId then return object end
    end
    error('GLOBAL committed no result object')
end
package.loaded['scripts.Requiem.equipment_stats']=nil
-- Match the native type-specific record API for the new apparel boundary
-- check; the shared transaction harness deliberately uses a generic store.
local nativeWeaponRecord=f.types.Weapon.record
f.types.Weapon.record=function(value)
    local record=nativeWeaponRecord(value)
    return record and record.kind=='weapon'and record or nil
end
f.types.Armor.TYPE={}
for index,name in ipairs({'Helmet','Cuirass','LPauldron','RPauldron','LGauntlet','RGauntlet',
    'LBracer','RBracer','Greaves','Boots','Shield'})do f.types.Armor.TYPE[name]=index end
-- The real equipment metadata initializes all exact armor prices. Supply the
-- native subtype inventory present in game, including physical parent records;
-- these records never enter the ranged cases or replace production metadata.
local priceBalance=require('scripts.Requiem.balance_config')
local armorNames={'Helmet','Cuirass','LPauldron','RPauldron','Greaves','Boots',
    'LGauntlet','RGauntlet','Shield','LBracer','RBracer'}
local pricePhysical=require('scripts.Requiem.equipment_physical_material').items
local function supplyPriceRecord(id,subtype,seen)
    seen=seen or {};assert(not seen[id],'cyclic physical base fixture');seen[id]=true
    if not f.records[id]then
        f.records[id]={id=id,name=id,kind='armor',type=subtype,weight=10,value=100,baseArmor=15}
    end
    local parent=pricePhysical[id]and pricePhysical[id].modelMatchBase
    if parent then supplyPriceRecord(parent,subtype,seen)end
end
for _,group in pairs(priceBalance.enchantingMvp)do
    if type(group)=='table'then for _,profile in ipairs(group.profiles or{})do
        if priceBalance.economy.armorValues[profile.recordId]and profile.sourceArmorType then
            supplyPriceRecord(profile.recordId,f.types.Armor.TYPE[armorNames[profile.sourceArmorType+1]])
        end
    end end
end
for _,profile in ipairs(priceBalance.channelItems.profiles)do
    if profile.sourceKind=='armor'then
        supplyPriceRecord(profile.recordId,f.types.Armor.TYPE[armorNames[profile.sourceArmorType+1]])
    end
end
for _,id in ipairs({'tenpaceboots','tenpaceboots_x'})do supplyPriceRecord(id,f.types.Armor.TYPE.Boots)end
for _,id in ipairs({'ebony_shield_auriel','ebony_shield_auriel_x'})do supplyPriceRecord(id,f.types.Armor.TYPE.Shield)end
local stats=require('scripts.Requiem.equipment_stats')
local classify=require('scripts.Requiem.marksman_weapon_class').classify
local strike=require('scripts.Requiem.bow_enchantments')
local combatFile=assert(io.open('scripts/Requiem/combat.lua'))
local combat=combatFile:read('*a');combatFile:close()
local launcherSource=assert(combat:match(
    '(equipmentRuntime.getRangedClass = function.-)\nequipmentRuntime.getTargetWeaponMinRatio'))
local runtime={}
local launcher=assert(loadstring(launcherSource))
setfenv(launcher,setmetatable({equipmentRuntime=runtime,equipmentStats=stats,Weapon=f.types.Weapon,
    balance=require('scripts.Requiem.balance_config')},{__index=_G}))
launcher()
local projection=f.storageSections.RequiemEnchantingOrigins
f.storageSections.RequiemSmithingUpgradeCache.variants={}
f.storageSections.RequiemWeaponPoisonCache.origins={}
local cases={}
local function physical(input,base,canonical)
    local actual=assert(stats.getWeaponStats(input))
    local expected=assert(stats.getWeaponStats(base.id))
    assert(actual.recordId==canonical:lower(),'ranged provenance replaced generated canonical identity')
    assert(actual.material==base.material and actual.damageMaterial==base.material)
    assert(actual.rangedClass==base.class and classify(input)==base.class)
    assert(runtime.getRangedClass(actual.record,input)==base.class
        and runtime.getTargetWeaponMax(actual.record,{key='bow'},input)==base.damage,
        'crafted ranged lost its canonical combat launcher damage')
    assert(actual.weight==expected.weight and stats.getLogicalWeight(input)==expected.weight,
        'crafted ranged lost its logical source weight')
    assert(stats.materialKey(input)==base.material)
    return actual
end
local function unknown(item)
    local actual=assert(stats.getWeaponStats(item))
    assert(actual.material=='basic' and actual.damageMaterial=='basic'
        and not actual.rangedClass and classify(item)=='light',
        'unregistered or mismatched generated ranged borrowed source metadata')
    assert(actual.weight==f.records[item.recordId].weight)
end
for index,base in ipairs(bases)do
    local item=create(base.id)
    local id,record=item.recordId,f.records[item.recordId]
    local entry=f.global.engineHandlers.onSave().crafted[id]
    assert(entry and entry.kind=='weapon' and entry.baseId==base.id and entry.recordId==id)
    assert(entry.enchantmentId==record.enchant and not entry.payloadEnchantmentId)
    assert(projection.origins[id:lower()]==base.id and projection.kinds[id:lower()]=='weapon'
        and projection.enchantments[id:lower()]==record.enchant and not projection.payloads[id:lower()])
    local ench=assert(f.enchants[record.enchant])
    assert(ench.type==f.core.magic.ENCHANTMENT_TYPE.CastOnStrike
        and #ench.effects==1 and ench.effects[1].id=='firedamage'
        and record.speed==1 and not strike.meleeSource(item),
        'ranged physical provenance changed native enchantment delivery or Speed')
    if base.type==W.MarksmanBow then assert(strike.source(item))end
    local origin=projection.origins[id:lower()]
    projection.origins[id:lower()]=nil
    local before=stats.getWeaponStats(item)
    local price=stats.getRequiemValue(item)
    unknown(item)
    projection.origins[id:lower()]=origin
    local after=physical(item,base,id)
    local changed={material=true,damageMaterial=true,rangedClass=true,weight=true,explicitMaterial=true}
    for key,value in pairs(before)do
        if not changed[key]then assert(after[key]==value,'ranged provenance changed '..key)end
    end
    assert(stats.getRequiemValue(item)==price and price==record.value,
        'source metadata replaced the existing crafted price')
    for _,input in ipairs({record,id})do physical(input,base,id)end
    local held=record.enchant
    record.enchant='unregistered-ranged-enchantment'
    f.enchants[record.enchant]={type=f.core.magic.ENCHANTMENT_TYPE.CastOnStrike,
        cost=ench.cost,charge=ench.charge,effects=f.copy(ench.effects)}
    unknown(item)
    record.enchant=held
    local foreign='Generated:foreign-ranged:'..index
    f.records[foreign]=f.copy(record);f.records[foreign].id=foreign
    f.records[foreign].name=base.id
    unknown(f.object(foreign))
    -- Existing transformation caches identify the authored created record.
    -- They do not rewrite its origin to a native unenchanted base.
    local temper,poison='Generated:ranged-temper:'..index,'Generated:ranged-poison:'..index
    f.storageSections.RequiemSmithingUpgradeCache.variants[temper:lower()]={
        originalRecordId=id,multiplier=1.25}
    f.storageSections.RequiemWeaponPoisonCache.origins[poison:lower()]=temper
    for _,derived in ipairs({temper,poison})do
        f.records[derived]=f.copy(record);f.records[derived].id=derived
        local object=f.object(derived)
        physical(object,base,id)
        assert(stats.getRequiemValue(object)==record.value)
        f.records[derived].enchant='unregistered-ranged-enchantment'
        unknown(object)
        f.records[derived].enchant=held
    end
    item.data.enchantmentCharge=17;item.data.condition=23
    cases[#cases+1]={item=item,base=base,poison=poison,price=price,record=record}
end
-- The existing melee route still inherits handling alone. The same crafted
-- ledger now publishes apparel origins for learning/source protections, while
-- physical launcher metadata remains restricted to explicit weapon entries.
f.records['iron dagger']={id='iron dagger',name='Iron Dagger',kind='weapon',
    type=W.ShortBladeOneHand,weight=3,value=137,speed=2.5,reach=.5,enchantCapacity=100}
local melee=create('iron dagger')
assert(stats.getWeaponStats(melee).material=='basic'
    and stats.getWeaponStats(melee).handlingProfile=='dagger1H'
    and stats.getWeaponStats(melee).weight==3,
    'new ranged inheritance changed existing crafted melee metadata')
local apparel=create('ring','shield')
local apparelId=apparel.recordId:lower()
assert(projection.origins[apparelId]=='ring'and projection.kinds[apparelId]=='apparel')
assert(not projection.enchantments[apparelId]and not projection.payloads[apparelId],
    'created apparel entered the weapon strike/payload projection')
assert(stats.getWeaponStats(apparel)==nil,'apparel source leaked into weapon metadata')
local saved=f.copy(f.global.engineHandlers.onSave())
local apparelEntry=assert(saved.crafted[apparel.recordId])
assert(apparelEntry.kind=='apparel'and apparelEntry.baseId=='ring'
    and apparelEntry.sourceKind=='clothing'and apparelEntry.sourceType==f.records.ring.type
    and apparelEntry.enchantmentId==f.records[apparel.recordId].enchant
    and not apparelEntry.payloadEnchantmentId)
local objectCount=#f.objects
f.global.engineHandlers.onNewGame()
assert(next(projection.origins)==nil and next(projection.enchantments)==nil)
for _,case in ipairs(cases)do unknown(case.item)end
f.global.engineHandlers.onLoad(saved)
assert(#f.objects==objectCount,'current load recreated physical items')
assert(projection.origins[apparelId]=='ring'and projection.kinds[apparelId]=='apparel'
    and not projection.enchantments[apparelId]and not projection.payloads[apparelId]
    and stats.getWeaponStats(apparel)==nil,'current load washed apparel into a weapon origin')
for _,case in ipairs(cases)do
    physical(case.item,case.base,case.item.recordId)
    physical(f.object(case.poison),case.base,case.item.recordId)
    assert(case.item.data.enchantmentCharge==17 and case.item.data.condition==23,
        'current load refilled a ranged item')
    assert(stats.getRequiemValue(case.item)==case.price and case.record.speed==1)
    local entry=assert(f.global.engineHandlers.onSave().crafted[case.item.recordId])
    assert(entry.baseId==case.base.id and entry.enchantmentId==case.record.enchant
        and not entry.payloadEnchantmentId)
end
report('PASS: actual crafted Steel bow/Dwemer crossbow native strikes retain authenticated material/class/logical weight; generated IDs/prices/Speed unchanged; poison/temper, false sources and current saves; melee handling preserved, apparel origins remain explicitly apparel with no weapon metadata/payload leakage')
