-- Real Requiem IE metadata/diagnostic fragments; no dependency files are loaded.
local function read(path)
    local file=assert(io.open(path));local text=file:read('*a');file:close();return text
end
local source=read('scripts/Requiem/inventory_extender_integration.lua')
local function fragment(first,last)
    local start=assert(source:find(first,1,true),'missing '..first)
    local finish=assert(source:find(last,start+#first,true),'missing '..last)
    return source:sub(start,finish-1)
end
local actual=require('scripts.Requiem.balance_config').developerEquipmentTooltip
assert(actual and actual.enabled==false,'ordinary equipment tooltips must hide diagnostics by default')
assert(actual.showPerkIds==false,'developer perk IDs must be opt-in')
local cfg={enabled=actual.enabled,showPerkIds=actual.showPerkIds}
local actor={}
local armorCalls,smithingCalls=0,0
local rating=137.64
local function content(rows)
    return setmetatable(rows,{__index={add=function(self,row)self[#self+1]=row end}})
end
local env=setmetatable({
    equipmentDebugCfg=cfg,
    self=actor,
    ui={content=content},
    types={
        Weapon={objectIsInstance=function(item)return item and item.kind=='weapon'end},
        Armor={objectIsInstance=function(item)return item and item.kind=='armor'end},
    },
    I={InventoryExtender={Templates={BASE={textNormal='normal'}}},Combat={
        getArmorSkill=function()return 'heavyarmor'end,
        getRequiemArmorDisplayStats=function(item,owner)
            assert(item.kind=='armor' and owner==actor)
            armorCalls=armorCalls+1;return {armorRating=rating}
        end,
    }},
    equipmentCompatibility={
        robeReplacesArmor=function()return true end,
        isRobe=function(item)return item and item.kind=='robe'end,
    },
    equipmentStats={
        recordId=function(item)return item.recordId end,
        getWeaponStats=function(item)return item.stats end,
        getArmorStats=function(item)return item.stats end,
    },
    lower=function(value)return tostring(value or ''):lower()end,
    craftRecipeByResult={fixture={perkKey='steel'}},
    smithingCommon={byKey={steel={perkId='requiem.smithing.steel'}},
        byPerkId={['requiem.smithing.steel']={nameKey='SteelPerk'}}},
    smithingUpgradeRules={resolve=function()
        smithingCalls=smithingCalls+1
        return {upgradeable=true,requiredPerks={'requiem.smithing.steel'}}
    end},
    l10n=function(key)return key end,
},{__index=_G})
package.loaded['openmw.types'] = env.types
local code=table.concat({
    fragment('local function number(', 'local function getRawPhysicalInventoryWeight('),
    fragment('local function asLayout(', 'local function patchEncumbranceLayout('),
    fragment('local function formatCellWeight(', 'local function patchTemperedTooltipName('),
    fragment('local MATERIAL_KEYS =', 'local function appendTooltipIconLine('),
    fragment('local function tooltipInner(', 'local function resolvedTooltipWeight('),
    fragment('local function smithingPerkDisplayName(', 'local function makeTooltipIconLine('),
    'return patchEquipmentTooltipMetadata,patchEquipmentSmithingDebug,findNamed',
},'\n')
local chunk=assert(loadstring(code,'@real_inventory_equipment_metadata'))
setfenv(chunk,env)
local patch,debugPatch,find=chunk()
local function rows(layout)return layout.content.padding.content.tooltip.content end
local function makeLayout(list)
    return {content={padding={content={tooltip={content=content(list)}}}}}
end
local diagnostics={
    'requiemEquipmentMaterial','requiemEquipmentSource','requiemEquipmentRangedClass',
    'requiemEquipmentClass','requiemEquipmentFallback','requiemEquipmentDebugCraftable',
    'requiemEquipmentDebugCraftPerk','requiemEquipmentDebugUpgradeable',
    'requiemEquipmentDebugUpgradePerk','requiemEquipmentDebugFutureField',
}
local function wrap(row,wrapped)return wrapped and {layout=row} or row end
local function fixture(wrapped)
    local native={
        {name='foreign',props={text='Other modifier gameplay'}},
        {name='type',props={text='Type: Heavy Armor'}},
        {name='weight',template='weight-style',props={text='Weight: 12 (Heavy)'}},
        {name='armorRating',props={text='Armor Rating: 12'}},
    }
    local list={}
    for _,row in ipairs(native)do list[#list+1]=wrap(row,wrapped)end
    for _,name in ipairs(diagnostics)do list[#list+1]=wrap({name=name,props={text='stale debug'}},wrapped)end
    return makeLayout(list),native
end
local function clean(layout)
    for _,name in ipairs(diagnostics)do assert(not find(rows(layout),name),'stale diagnostic: '..name)end
end
local function item(kind)
    return {kind=kind,recordId='fixture',stats={recordId='fixture',material='steel',
        source='Fixture.esm',rangedClass='heavy',known=false}}
end

for _,wrapped in ipairs({false,true})do
    local layout,native=fixture(wrapped)
    assert(patch(item('armor'),layout)==layout)
    debugPatch(item('armor'),layout)
    clean(layout)
    assert(#rows(layout)==4,'clean default added metadata')
    for _,row in ipairs(native)do assert(find(rows(layout),row.name)==row,'native/foreign row replaced')end
    assert(native[2].props.text=='Type: Heavy Armor')
    assert(native[3].props.text=='Weight: 12 (Heavy)')
    assert(native[4].props.text=='Armor Rating: 137.6','Requiem AR update was lost')
    rating=91.12;patch(item('armor'),layout)
    assert(native[4].props.text=='Armor Rating: 91.1','reused native AR did not refresh')
    rating=137.64

    local weapon=fixture(wrapped)
    patch(item('weapon'),weapon);debugPatch(item('weapon'),weapon);clean(weapon)
    assert(#rows(weapon)==4,'weapon metadata leaked')

    local robe=fixture(wrapped)
    patch(item('robe'),robe);patch(item('robe'),robe);clean(robe)
    assert(#rows(robe)==5,'robe gameplay note duplicated or disappeared')
    assert(find(rows(robe),'requiemRobeArmorSlots').props.text=='RobeReplacesBodyArmor')
end
assert(armorCalls==4,'armor display must be recalculated on each call')
assert(smithingCalls==0,'clean default evaluated developer smithing details')

cfg.enabled=true
for _,kind in ipairs({'weapon','armor'})do
    local layout=makeLayout({{name='type',props={text='Native type'}},
        {name='weight',props={text='Weight: 12'}}})
    patch(item(kind),layout);debugPatch(item(kind),layout)
    for _,name in ipairs({'requiemEquipmentMaterial','requiemEquipmentSource','requiemEquipmentFallback',
        'requiemEquipmentDebugCraftable','requiemEquipmentDebugCraftPerk',
        'requiemEquipmentDebugUpgradeable','requiemEquipmentDebugUpgradePerk'})do
        assert(find(rows(layout),name),'opt-in diagnostic missing: '..name)
    end
    local className=kind=='weapon' and 'requiemEquipmentRangedClass' or 'requiemEquipmentClass'
    assert(find(rows(layout),className),'opt-in class diagnostic missing')
    if kind=='armor'then
        assert(find(rows(layout),'requiemEquipmentArmorRating').props.text=='EquipmentArmorRatingLabel: 137.6',
            'missing native AR row must still receive Requiem rating')
    end
    local count=#rows(layout)
    patch(item(kind),layout);debugPatch(item(kind),layout)
    assert(#rows(layout)==count,'reused developer layout duplicated diagnostics')
    cfg.enabled=false;patch(item(kind),layout);clean(layout)
    assert(find(rows(layout),'type').props.text=='Native type','cleanup removed native type')
    cfg.enabled=true
end
assert(smithingCalls==4,'opt-in did not run actual smithing diagnostic path')
print('PASS: real IE clean/default metadata, wrapped reuse cleanup, native type/weight/AR, robe note and opt-in diagnostics')
