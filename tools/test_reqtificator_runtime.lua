-- The real resolvers consume an exact, low-priority generated metadata layer.
-- Deliberately renumber public enums: TES3 raw subtypes are not API values.
local report=print
local prefix='scripts.Requiem.'
local balance=require(prefix..'balance_config')
local Weapon,Armor,Clothing={TYPE={}},{TYPE={}},{TYPE={}}
local names={
    {Weapon,{'ShortBladeOneHand','LongBladeOneHand','LongBladeTwoHand','BluntOneHand',
        'BluntTwoClose','BluntTwoWide','SpearTwoWide','AxeOneHand','AxeTwoHand',
        'MarksmanBow','MarksmanCrossbow','MarksmanThrown','Arrow','Bolt'}},
    {Armor,{'Helmet','Cuirass','LPauldron','RPauldron','Greaves','Boots',
        'LGauntlet','RGauntlet','Shield','LBracer','RBracer'}},
    {Clothing,{'Pants','Shoes','Shirt','Belt','Robe','RGlove','LGlove','Skirt','Ring','Amulet'}},
}
local records={}
for group,definition in ipairs(names) do
    local api=definition[1]
    for i,name in ipairs(definition[2]) do api.TYPE[name]=group*100+i end
    api.record=function(value)
        local id=type(value)=='string' and value or value and (value.recordId or value.id)
        local rec=id and records[id:lower()]
        return rec and rec.owner==api and rec or nil
    end
    api.objectIsInstance=function(value)return value and value.type==api end
end
local function native(id,api,subtype,extra)
    local rec={id=id,owner=api,type=subtype,weight=13,value=77,baseArmor=23,
        speed=7,reach=7,enchantCapacity=37,enchant='',name='Same name',
        model='Winning replacer.nif',icon='Winning replacer.dds'}
    for key,value in pairs(extra or {})do rec[key]=value end
    records[id:lower()]=rec
    return rec
end
local generated={schemaVersion=1,items={
    ['mod sword']={kind='weapon',nativeType=1,sourcePlugin='Selected.esp',
        material='basic',materialState='unknown',damage=9,handlingProfile='straightSword1H',
        enchantCapacity=999,craftable=true,upgradeable=true,supported=true}, -- ignored permission injection
    ['mod glass']={kind='weapon',nativeType=1,sourcePlugin='Selected.esp',
        material='glass',materialState='known',damage=44,enchantCapacity=240},
    ['mod armor']={kind='armor',nativeType=1,sourcePlugin='Selected.esp',
        material='basic',materialState='unknown'},
    ['mod mismatched']={kind='weapon',nativeType=0,material='basic',materialState='unknown',damage=99},
    ['authored fixture']={kind='weapon',nativeType=1,material='daedric',materialState='known',
        damage=999,enchantCapacity=999},
    ['mod shirt']={kind='clothing',nativeType=2,material='basic',materialState='unknown',enchantCapacity=999},
    ['mod dart']={kind='weapon',nativeType=11,material='basic',materialState='unknown',enchantCapacity=999},
}}
local bundle={database={defaultMaterial='basic',items={}},catalog={items={
    ['authored fixture']={kind='weapon',material='steel',sourceGroup='base',damage=12,craftable=true}}}}
for _,key in ipairs({'staticClassification','supportManifest','physicalMaterial','armorBalance',
    'armorEconomyBalance','weaponBladeBalance','weaponProfileBalance','weaponEconomyBalance',
    'weaponUniqueBalance','weaponHandling'}) do bundle[key]={items={}} end
bundle.reqtificator=generated
local requests,privateLoads=0,0
package.loaded['openmw.interfaces']={RequiemStaticData={
    getBalance=function()return balance end,
    getEquipmentMetadata=function()requests=requests+1;return bundle end,
    getEquipmentDatabase=function()return bundle.database end,
}}
package.loaded[prefix..'reqtificator_generated']=nil
package.preload[prefix..'reqtificator_generated']=function()
    privateLoads=privateLoads+1;error('Must reuse shared generated metadata')
end
package.loaded['openmw.types']={Weapon=Weapon,Armor=Armor,Clothing=Clothing}
package.loaded['openmw.core']={l10n=function()return function(key)return key end end}
package.loaded[prefix..'debug_log']={print=function()end,enabled=function()return false end}
package.loaded[prefix..'bound_equipment']={armorState=function()end,weaponState=function()end}
package.loaded[prefix..'daedra_equipment_rules']={originalId=function()end}
local variants,coatings,origins={},{},{}
package.loaded[prefix..'smithing_upgrade_cache']={
    originalRecordId=function(value)
        local id=type(value)=='string' and value or value and (value.recordId or value.id)
        if not id then return end
        id=coatings[id:lower()] or id
        return variants[id:lower()] or id
    end,
}
package.loaded['openmw.storage']={globalSection=function(name)
    assert(name=='RequiemEnchantingOrigins')
    return {get=function(_,key)if key=='origins'then return origins end end}
end}
local sword=native('mod sword',Weapon,Weapon.TYPE.LongBladeOneHand)
local glass=native('mod glass',Weapon,Weapon.TYPE.LongBladeOneHand)
local armor=native('mod armor',Armor,Armor.TYPE.Cuirass)
local mismatch=native('mod mismatched',Weapon,Weapon.TYPE.LongBladeOneHand)
local authored=native('authored fixture',Weapon,Weapon.TYPE.LongBladeOneHand)
native('mod sword_x',Weapon,Weapon.TYPE.LongBladeOneHand)
native('mod shirt',Clothing,Clothing.TYPE.Shirt)
native('mod dart',Weapon,Weapon.TYPE.MarksmanThrown)
local stats=require(prefix..'equipment_stats')
local meta=assert(stats.getWeaponStats(sword))
assert(meta.damage==9 and meta.material=='basic' and meta.known and not meta.explicitMaterial)
assert(meta.handlingProfile=='straightSword1H' and meta.reach<1)
assert(stats.materialState(sword)=='unknown' and stats.smithingPolicy(sword)=='excluded')
assert(not stats.isSupported(sword) and not stats.isCraftable(sword) and not stats.isUpgradeable(sword))
assert(not stats.getEntry(sword).disenchantable,'No automatic learning permission')
assert(stats.getWeaponStats(glass).damage==44 and stats.materialState(glass)=='known')
assert(stats.getWeaponStats(authored).damage==12 and stats.materialKey(authored)=='steel',
    'An authored source must win over the external fallback')
assert(stats.getEntry(mismatch)==nil,'Stale raw subtype must not match a renumbered enum')
assert(stats.getEntry('mod sword_x')==nil,'No suffix-derived provenance for unknown mod IDs')
assert(stats.getArmorStats(armor).baseArmor==23 and stats.getArmorStats(armor).weight==13)
assert(stats.getRequiemValue(armor)==77,'Unknown armor must preserve native numeric fields')
assert(sword.speed==7 and sword.reach==7 and sword.enchantCapacity==37,
    'Runtime metadata must not mutate the winning native record')
assert(sword.model=='Winning replacer.nif' and sword.icon=='Winning replacer.dds')
local capacity=require(prefix..'equipment_enchantment_capacity')
local value,why=capacity.resolve('mod sword','weapon',{type=1})
assert(value==nil and why.excluded and why.reason=='reqtificator-preserve-native-capacity')
assert(capacity.resolve('mod glass','weapon',{type=1})==240)
assert(capacity.resolve('authored fixture','weapon',{type=1})==120)
local _,wrong=capacity.resolve('mod glass','weapon',{type=2})
assert(wrong.reason=='record-kind-or-subtype-mismatch' and capacity.isManaged('mod glass','weapon'))
for _,row in ipairs({{'mod shirt','clothing',2},{'mod dart','weapon',11}})do
    local result,reason=capacity.resolve(row[1],row[2],{type=row[3]})
    assert(result==nil and reason.excluded,'Generated data must preserve recipient exclusions')
end
-- Current ledger, not generated-looking names, authenticates created sources.
local created=native('Generated:created',Weapon,Weapon.TYPE.LongBladeOneHand,{value=900,enchant='owned'})
assert(stats.getEntry(created)==nil)
origins['generated:created']='mod sword'
local current=assert(stats.getEntry(created))
assert(current.damage==9 and current.reqtificatorGenerated and stats.materialState(created)=='unknown')
assert(stats.getRequiemValue(created)==900,'Registered physical origin must not erase crafted final price')
local coated=native('Generated:coated',Weapon,Weapon.TYPE.LongBladeOneHand)
coatings['generated:coated']='Generated:created'
assert(stats.getWeaponStats(coated).damage==9,'Reuse current coating + crafted source chain')
local tempered=native('Generated:tempered',Weapon,Weapon.TYPE.LongBladeOneHand)
variants['generated:tempered']='mod sword'
assert(stats.getWeaponStats(tempered).damage==9,'Reuse current smithing source chain')
local forged=native('Generated:forged',Weapon,Weapon.TYPE.ShortBladeOneHand)
origins['generated:forged']='mod sword'
assert(stats.getEntry(forged)==nil,'Origin source cannot supply metadata across actual subtypes')
local cyclic=native('Generated:cycle',Weapon,Weapon.TYPE.LongBladeOneHand)
origins['generated:cycle']='Generated:cycle'
assert(stats.getEntry(cyclic)==nil,'Malformed current provenance must not gain fallback metadata')
assert(requests==2 and privateLoads==0,'Both consumers must reuse the single static-owner bundle')
local validator=require(prefix..'reqtificator_metadata')
assert(validator.row({schemaVersion=2,items=generated.items},'mod sword')==nil)
assert(validator.row({schemaVersion=1,items={x={kind='weapon',nativeType=99}}},'x')==nil)
-- Exercise the actual public capacity facade with these renumbered API enums.
for _,name in ipairs({'enchantment_catalog','staff_enchanting','active_item_enchanting','staff_profiles'})do
    package.loaded[prefix..name]={}
end
local rules=require(prefix..'enchanting_rules')
assert(rules.capacity(sword,sword,'weapon')==37,'Unknown material must use current native capacity')
assert(rules.capacity(glass,glass,'weapon')==240,'Public API subtype must translate to raw1')
assert(rules.capacity(mismatch,mismatch,'weapon')==0,'Managed subtype mismatch must fail closed')
local createdGlass=native('Generated:glass',Weapon,Weapon.TYPE.LongBladeOneHand,{value=900,enchant='owned'})
origins['generated:glass']='mod glass'
assert(rules.capacity(createdGlass,createdGlass,'weapon')==240,'Public facade must reuse current generated origin')
report('PASS: generated runtime baseline, exact IDs/kinds/renumbered subtypes, authored precedence, no craft/learning grants, native preservation, shared owner and current crafted/tempered/coated origins')
