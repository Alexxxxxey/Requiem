-- Real shared picker/IE summary and actual temper preview; only engine inputs
-- are modeled. Native font/rendering acceptance remains separate.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local locale='ru'
local translations={ru=read('l10n/Requiem/ru.yaml'),en=read('l10n/Requiem/en.yaml')}
local function L(key)return assert(translations[locale]:match('\n'..key..': "([^\n]*)"'),key)end
local Weapon={TYPE={LongBladeOneHand=1,MarksmanBow=2,MarksmanCrossbow=3,MarksmanThrown=4,Arrow=5,Bolt=6}}
local Armor={}
function Armor.objectIsInstance(value)return type(value)=='table' and value.type==Armor end
function Armor.record(value)if Armor.objectIsInstance(value) then return {name='Armor',health=500} end end
local records={}
for id,kind in pairs({sword=1,bow=2,crossbow=3,thrown=4,arrow=5,bolt=6})do
    records[id]={id=id,name=id,type=kind,value=100,weight=.125,health=500,icon='item.dds'}
end
function Weapon.record(value)return records[type(value)=='string' and value or value.recordId]end
function Weapon.objectIsInstance(value)return type(value)=='table' and value.type==Weapon end
local current=1
local function displayStats(value)
    local rec=Weapon.record(value)
    local mult=type(value)=='table' and current or 1
    if rec.type==1 then return {kind='weapon',mode='melee',logicalReach=1.5,
        directionalDamage={chop={normal=20.1*mult,power=90},slash={normal=30.49*mult,power=200},thrust={normal=15*mult,power=50}}} end
    return {kind='weapon',mode=rec.type<=3 and 'ranged' or rec.type==4 and 'thrown' or 'ammo',minDamage=100,maxDamage=212.4*mult}
end
local interfaces={Combat={getRequiemWeaponDisplayStats=displayStats},MWUI={templates={textNormal={},textHeader={}}}}
local ui={TYPE={Text='Text',Image='Image',Container='Container'},ALIGNMENT={Start='Start',Center='Center'},
    texture=function(spec)return spec end,content=function(value)return value end,screenSize=function()return {x=800,y=600}end}
local function vector2(x,y)return {x=x,y=y}end
local modules={
    ['openmw.core']={l10n=function()return L end,getGMST=function(key)
        return ({sSkilllongblade='Long Blade',sOneHanded='One Handed'})[key]
    end},
    ['openmw.interfaces']=interfaces,['openmw.self']={},['openmw.ui']=ui,
    ['openmw.types']={Weapon=Weapon,Armor=Armor,Item={itemData=function()return {condition=400}end}},
    ['openmw.async']={callback=function(_,fn)return fn end},
    ['openmw.util']={vector2=vector2,color={rgb=function()return {}end}},
    ['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end},
    ['scripts.Requiem.gameplay_input']={},['scripts.Requiem.ui_style']={flatPanelTemplate=function(opts)return opts end},
    ['scripts.Requiem.equipment_stats']={
        getRequiemValue=function(value)return (Weapon.record(value) or value).value end,
        getLogicalWeight=function(value)return Weapon.record(value).weight end},
    ['scripts.Requiem.marksman_weapon_class']={classify=function()return 'light'end},
}
for name,value in pairs(modules)do package.loaded[name]=value end
local picker=require('scripts.Requiem.item_picker_ui')
local function check(spec,damage,value,weight)
    assert(spec.subtitle and spec.subtitle:find(L('InventoryWeaponTypeLabel'),1,true))
    assert(#spec.rows==3,'Compact weapon summary gained condition/reach/AP/power or lost metadata')
    assert(spec.rows[1].label==L('requiemDamage') and spec.rows[1].value==damage)
    assert(spec.rows[2].label==L('ItemPickerValue') and spec.rows[2].value==value)
    assert(spec.rows[3].label==L('requiemWeight') and spec.rows[3].value==weight)
end
for _,lang in ipairs({'ru','en'})do
    locale=lang
    for id,rec in pairs(records)do
        local item={recordId=id,type=Weapon}
        local expected=id=='sword' and '30' or '212'
        local fromRecord=picker.recordTooltipSpec(id,{weaponSummary=true})
        local fromItem=picker.itemTooltipSpec(item,{weaponSummary=true})
        check(fromRecord,expected,'100','0.13');check(fromItem,expected,'100','0.13')
        assert(fromRecord.subtitle==fromItem.subtitle)
        rec.weight=.05;check(picker.itemTooltipSpec(item,{weaponSummary=true}),expected,'100','0.05');rec.weight=.125
    end
end
locale='ru'
local item={recordId='sword',type=Weapon}
assert(#picker.itemTooltipSpec(item).rows>3,'Opt-in summary replaced other consumers detailed tooltips')
local function conditionRow(item)
    for _,row in ipairs(picker.itemTooltipSpec(item).rows) do
        if row.label==L('ItemPickerCondition') then return row.value end
    end
end
local cuirass={recordId='cuirass',type=Armor}
records.cuirass=Armor.record(cuirass)
assert(not conditionRow(item) and not conditionRow(cuirass))
local tool={type={record=function() return {uses=500} end}}
assert(conditionRow(tool)=='400 / 500','Tool usage must remain visible')
for _,failure in ipairs({function()error('API unavailable')end,function()return nil end,function()return false end})do
    interfaces.Combat.getRequiemWeaponDisplayStats=failure
    local spec=picker.itemTooltipSpec(item,{weaponSummary=true})
    assert(#spec.rows==2 and spec.rows[1].label==L('ItemPickerValue'),'Unavailable damage fabricated a value or lost metadata')
end
interfaces.Combat.getRequiemWeaponDisplayStats=displayStats

local source=read('scripts/Requiem/smithing_upgrade.lua')
local previewSource=assert(source:match('(local function futureTemperPreview.-)\nlocal function improve'))
local targetMult=1.1
local env=setmetatable({self={},cfg={tiers={{multiplier=1.1}}},serviceMode=false,
    rules={improvementMultiplier=function()return targetMult end},currentEntry=function()return {multiplier=current}end,
    Weapon=Weapon,Armor=Armor,I=interfaces,l10n=L,itemPicker=picker,
    servicePricing=require('scripts.Requiem.service_pricing')},{__index=_G})
local chunk=assert(loadstring(previewSource..'\nreturn futureTemperPreview'));setfenv(chunk,env)
local preview=chunk()
local rule={record=records.sword}
check(preview(item,rule,1).tooltip,'34','110','0.13') -- round after scaling, not before
current=1.1;targetMult=1.2
check(picker.itemTooltipSpec(item,{weaponSummary=true}),'34','100','0.13')
check(preview(item,rule,1).tooltip,'37','120','0.13') -- future/current, never double temper
rule.preserveRecordId=true
check(preview(item,rule,1).tooltip,'37','100','0.13') -- original-ID items keep IE's native price
rule.preserveRecordId=false
item={recordId='bow',type=Weapon};rule.record=records.bow
check(preview(item,rule,1).tooltip,'255','120','0.13') -- one total shot, including ammo

local spec=picker.recordTooltipSpec('sword',{weaponSummary=true,title='Long visible weapon name'})
for _,width in ipairs({410,662})do
    local updates=0
    local card=picker.resultCard(spec,{width=width,height=80,available=true,update=function()updates=updates+1 end})
    assert(card.content[1].name=='detailIcon' and card.content[2].props.text==spec.title)
    local document=card.content[3].content[1]
    assert(document.props.text:find(spec.subtitle,1,true) and document.props.wordWrap and document.props.multiline)
    assert(document.props.text:find(L('requiemDamage')..': 30',1,true))
    assert(card.content[3].content[2].name=='detailScrollbar','Long results must scroll below the title')
    card.content[3].content[2].content[3].events.mouseClick()
    assert(updates==1 and document.props.anchor.y>0)
    for _,child in ipairs(card.content) do
        local p=child.props
        if p.position then assert(p.position.y+p.size.y<=80 and p.position.x+p.size.x<=width)end
    end
end
report('PASS: real RU/EN smithing summaries match IE type/ordinary damage/value/precise weight; exact-item and recipe parity, safe unavailable API, rounded future/current tempering, protected/generated prices and visible compact cards')
