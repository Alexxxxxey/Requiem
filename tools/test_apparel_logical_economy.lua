-- Existing equipment value owner and its real consumer fragments. Records keep
-- deliberately different native values, so copying a baked price cannot pass.
local report=print
local prefix='scripts.Requiem.'
local balance=require(prefix..'balance_config')
local prices=balance.economy.apparelValues
local records={}
local function add(id,kind,slot,value,weight)
    local rec={id=id,kind=kind,type=slot,value=value,weight=weight,name='Same replacer name',
        model='meshes/replacer.nif',icon='icons/replacer.dds'}
    records[id:lower()]=rec
    return rec
end
local function nativeId(value)
    if type(value)=='string'then return value end
    return value and(value.recordId or value.id)
end
local function api(kind)
    return {TYPE={},record=function(value)
        local id=nativeId(value)
        local rec=id and records[id:lower()]
        return rec and rec.kind==kind and rec or nil
    end,objectIsInstance=function(value)
        return value and value.kind==kind
    end}
end
local types={Weapon=api('weapon'),Armor=api('armor'),Clothing=api('clothing')}
for n,key in ipairs({'ShortBladeOneHand','LongBladeOneHand','LongBladeTwoHand',
    'BluntOneHand','BluntTwoClose','BluntTwoWide','SpearTwoWide','AxeOneHand','AxeTwoHand',
    'MarksmanBow','MarksmanCrossbow','MarksmanThrown','Arrow','Bolt'})do
    types.Weapon.TYPE[key]=n
end
local storageSections={RequiemSmithingUpgradeCache={variants={}},
    RequiemWeaponPoisonCache={},RequiemEnchantingOrigins={origins={}}}
package.loaded['openmw.types']=types
package.loaded['openmw.storage']={globalSection=function(name)
    local data=storageSections[name]or{};storageSections[name]=data
    return {get=function(_,key)return data[key]end,getCopy=function(_,key)return data[key]end}
end}
local bundle={}
for _,key in ipairs({'database','catalog','staticClassification','supportManifest',
    'physicalMaterial','armorBalance','armorEconomyBalance','weaponBladeBalance',
    'weaponProfileBalance','weaponEconomyBalance','weaponUniqueBalance','weaponHandling'})do
    bundle[key]={items={}}
end
package.loaded['openmw.interfaces']={RequiemStaticData={getEquipmentMetadata=function()return bundle end}}
package.loaded[prefix..'debug_log']={print=function()end,enabled=function()return false end}
package.loaded[prefix..'bound_equipment']={armorState=function()end,weaponState=function()end}
package.loaded[prefix..'daedra_equipment_rules']={originalId=function()end}
package.loaded[prefix..'equipment_stats']=nil
local stats=require(prefix..'equipment_stats')
local service=require(prefix..'service_pricing')
local function item(id,count)
    local rec=assert(records[id:lower()])
    return {id='instance:'..id,recordId=id,kind=rec.kind,count=count or 1,type=types[rec.kind=='clothing'and'Clothing'or rec.kind=='armor'and'Armor'or'Weapon']}
end

local count=0
for id,value in pairs(prices)do
    local rec=add(id,'clothing',9,99999,3.5)
    local obj=item(id)
    for _,input in ipairs({id,rec,obj})do
        assert(stats.getRequiemValue(input)==value,id..' exact logical price')
        assert(service.recordValue(input)==value,id..' service must use same price')
        assert(stats.getLogicalWeight(input)==3.5,id..' winning native weight')
    end
    assert(rec.value==99999 and rec.weight==3.5,'resolver changed the winning record')
    count=count+1
end
assert(count==324)
local base='amulet of recall'
assert(prices[base]==1200)
local foreign=add('external:amulet','clothing',9,456,9)
assert(stats.getRequiemValue(foreign)==456 and stats.getLogicalWeight(foreign)==9,
    'same model/name does not enroll a third-party item')
local crafted=add('Generated:created','clothing',9,9876,19)
storageSections.RequiemEnchantingOrigins.origins['generated:created']=base
assert(stats.getRequiemValue(crafted)==9876,'physical origin must not erase created enchantment value')
assert(stats.getLogicalWeight(crafted)==3.5,'current GLOBAL crafted origin supplies physical weight')
local tempered=add('Generated:tempered','clothing',9,1,19)
storageSections.RequiemSmithingUpgradeCache.variants['generated:tempered']={originalRecordId=base}
assert(stats.getRequiemValue(tempered)==prices[base]and stats.getLogicalWeight(tempered)==3.5,
    'existing registered temper source must remain canonical; this adds no temper permission')
local forged=add('Generated:forged','clothing',9,777,17)
assert(stats.getRequiemValue(forged)==777 and stats.getLogicalWeight(forged)==17,
    'a generated-looking ID alone is not an origin')
local wrongSlot=add('Generated:wrong-slot','clothing',8,444,14)
storageSections.RequiemEnchantingOrigins.origins['generated:wrong-slot']=base
assert(stats.getLogicalWeight(wrongSlot)==14,'registered source cannot change a different clothing slot')
local cycle=add('Generated:cycle','clothing',9,333,13)
storageSections.RequiemEnchantingOrigins.origins['generated:cycle']='Generated:cycle'
assert(stats.getLogicalWeight(cycle)==13,'invalid origin must retain the winning current weight')
assert(stats.getRequiemValue(add('external:weapon','weapon',1,45,4))==45)
assert(stats.getRequiemValue(add('external:armor','armor',1,46,6))==46)

-- Evaluate actual private consumers in small explicit environments. This also
-- covers unsupported/non-equipment fallbacks without loading engine UI code.
local function read(path)
    local f=assert(io.open(path));local text=f:read('*a');f:close();return text
end
local function fragment(path,first,last)
    local text=read(path)
    local start=assert(text:find(first,1,true))
    local finish=assert(text:find(last,start+#first,true))
    return text:sub(start,finish-1)
end
local function number(value,fallback)return tonumber(value)or fallback or 0 end
local env=setmetatable({types=types,Weapon=types.Weapon,Armor=types.Armor,Clothing=types.Clothing,
    equipmentStats=stats,number=number},{__index=_G})
local function compile(code,expression)
    local chunk=assert(loadstring(code..'\nreturn '..expression))
    setfenv(chunk,env);return chunk()
end
local barter=compile(fragment('scripts/Requiem/economy_barter_probe.lua',
    'local function baseValue(', 'local function priceFor('),'baseValue')
assert(barter(item(base,2),2)==2400 and barter(item('external:amulet'),2)==912)
assert(barter(item('Generated:created'),1)==9876,'merchant quote must retain calculated crafted premium')
env.cfg={tierOverrides={}};env.configMapValue=function(map,id)return map and map[id]end
env.isArtifactRecord=function()return false end;env.uniqueIdSafetyMatch=function()return false end
env.recordEnchantmentId=function(record)return record.enchant or''end
env.delayForTier=function()return 1 end;env.Weapon=types.Weapon
local classify=compile(fragment('scripts/Requiem/economy_restock_global.lua',
    'local function classifyRecord(', 'local function ') ,'classifyRecord')
local _,_,restockValue,kind=classify(base,records[base],'clothing')
assert(restockValue==1200 and kind=='clothing','restock threshold must use exact apparel value')

env.round2=function(value)return math.floor(value*100+.5)/100 end
env.rowCount=function(row)return row.item.count end
env.isInventoryExtenderEquipped=function()return false end
env.armorWeightModel={isEquipped=function()return false end}
local rowWeight,rowValue=compile(fragment('scripts/Requiem/inventory_extender_integration.lua',
    'local function resolvedRowWeight(', 'local function patchInventoryData('),
    'resolvedRowWeight,resolvedRowValue')
assert(rowWeight({item=item(base,2)},true)==7)
assert(rowValue({item=item(base,2)},true)==2400)
assert(rowValue({item=item('external:amulet')},false)==456)
local tooltipWeight=compile(fragment('scripts/Requiem/inventory_extender_integration.lua',
    'local function resolvedTooltipWeight(', 'local function patchEquipmentTooltipWeight('),
    'resolvedTooltipWeight')
local tooltipValue=compile(fragment('scripts/Requiem/inventory_extender_integration.lua',
    'local function resolvedTooltipValue(', 'local function patchEquipmentTooltipValue('),
    'resolvedTooltipValue')
assert(tooltipWeight(item('Generated:created'))==3.5 and tooltipValue(item(base))==1200)
assert(tooltipValue(item('external:amulet'))==456)

env.M={};env.I={};env.Item={itemData=function()return{}end}
env.metadataIcons=function()return{}end;env.fmt=tostring;env.L=function(key)return key end
env.recordFor=function(value)return types.Clothing.record(value)end
env.recordById=function(id)return types.Clothing.record(id),'clothing'end
compile(fragment('scripts/Requiem/item_picker_ui.lua','function M.itemTooltipSpec(',
    'local function recordById('),'M')
compile(fragment('scripts/Requiem/item_picker_ui.lua','function M.recordTooltipSpec(',
    'function M.texture('),'M')
local function pickerPrice(spec)
    for _,row in ipairs(spec.rows)do
        if row.label=='ItemPickerValue'then return tonumber(row.value)end
    end
end
assert(pickerPrice(env.M.itemTooltipSpec(item(base)))==1200)
assert(pickerPrice(env.M.recordTooltipSpec(base))==1200)
assert(pickerPrice(env.M.itemTooltipSpec(item('external:amulet')))==456)
assert(pickerPrice(env.M.recordTooltipSpec('Generated:created'))==9876)
report('PASS: 324 real apparel values, services, registered/forged origins, native fallback, barter/restock, IE and item-picker consumers')
