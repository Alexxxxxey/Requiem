-- Runtime container owner must supply the large metadata bundle. Capacity
-- lookups never load private copies of the complete six input catalogs.
local cfg=require('scripts.Requiem.balance_config').enchantingMvp.itemCapacity
local imports={
    'scripts.Requiem.equipment_catalog','scripts.Requiem.equipment_static_classification',
    'scripts.Requiem.equipment_database','scripts.Requiem.equipment_set_manifest',
    'scripts.Requiem.equipment_physical_material','scripts.Requiem.equipment_armor_balance',
}
for _,name in ipairs(imports)do
    package.loaded[name]=nil
    package.preload[name]=function()error('Unexpected private catalog load: '..name)end
end
local requests=0
local bundle={
    catalog={items={['owner_steel_sword']={kind='weapon',material='steel',sourceGroup='base'},
        ['owner_indoril_shield']={kind='armor',material='bonemold',sourceGroup='base'}}},
    staticClassification={items={}},database={items={}},supportManifest={items={}},
    physicalMaterial={items={}},
    armorBalance={items={['owner_indoril_shield']={armorBalanceFamily='indoril'}}},
}
package.loaded['openmw.interfaces']={RequiemStaticData={getEquipmentMetadata=function()
    requests=requests+1;return bundle
end}}
package.loaded['scripts.Requiem.equipment_enchantment_capacity']=nil
local capacity=require('scripts.Requiem.equipment_enchantment_capacity')
assert(capacity.resolve('owner_steel_sword','weapon',{type=1})==cfg.materials.steel)
assert(cfg.materials.indoril==340 and cfg.materials.bonemold==100)
for subtype=0,10 do
    local resolved,meta=capacity.resolve('owner_indoril_shield','armor',{type=subtype})
    assert(resolved==340 and meta.material=='indoril' and meta.source=='armor-family',
        'Shared armor-family identity lost its uniform capacity or used the base Bonemold material')
end
assert(capacity.isManaged('owner_steel_sword','weapon'))
assert(not capacity.isManaged('owner_steel_sword_x','weapon'),'No invented museum identity')
assert(requests==1,'Cache the shared bundle once per consumer')
local value,meta=capacity.resolve('owner_steel_sword','armor',{type=8})
assert(value==nil and meta.reason=='record-kind-mismatch')
assert(capacity.resolve('exquisite_ring_01','clothing',{type=4})==cfg.clothing.robe.exquisite,
    'A winning replacer may change the actual clothing slot; original quality stays')
assert(capacity.resolve('exquisite_ring_01','clothing',{type=3})==cfg.clothing.small.exquisite)
print('PASS: shared metadata owner only, no six private catalogs, exact identities, actual-slot group and kind validation')
