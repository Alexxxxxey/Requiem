-- Declared charged armor uses the existing selected-item runtime. Public engine
-- records are mocked; native selection, animation and flight remain UNTESTED.
local report=print
local balance=require('scripts.Requiem.balance_config')
local profiles=require('scripts.Requiem.channel_item_profiles')
local active=require('scripts.Requiem.active_item_enchanting')
local definitions={
    {'boots_apostle_unique','Morrowind.esm','weight of the apostle','requiem_boots_apostle_en','requiem_boots_apostle_marker',1200,120},
    {'boots_apostle_unique_x','Tribunal.esm','weight of the apostle','requiem_boots_apostle_en','requiem_boots_apostle_marker',1200,120},
    {'dwemer_boots of flying','Morrowind.esm','wild levitate_en','requiem_boots_dwemer_en','requiem_boots_dwemer_marker',300,30},
}
local records,enchantments,crafted={},{},{}
local function near(actual,expected)assert(math.abs(actual-expected)<1e-8,tostring(actual)..' ~= '..tostring(expected))end
local Armor={TYPE={Boots=5},objectIsInstance=function(item)return item.kind=='armor'end,
    record=function(item)return records[item.recordId]end}
local Clothing={objectIsInstance=function(item)return item.kind=='clothing'end,
    record=function(item)return records[item.recordId]end}
local core={magic={RANGE={Self=0,Target=2},ENCHANTMENT_TYPE={CastOnUse=2,ConstantEffect=3},
    enchantments={records=enchantments}}}
package.loaded['openmw.core']=core
package.loaded['openmw.types']={Armor=Armor,Clothing=Clothing,Item={itemData=function(item)return item.data end}}
package.loaded['openmw.interfaces']={RequiemEnchanting={getCraftedItemProfile=function(id)return crafted[id]end}}
local function payload(profile)
    return{type=2,cost=profile.chargeCost,charge=profile.maxCharge,isAutocalc=false,
        effects={{id=profile.markerEffectId,range=0,area=0,duration=0,magnitudeMin=0,magnitudeMax=0}}}
end
local function object(id,kind)
    return{recordId=id,kind=kind or'armor',count=1,data={},isValid=function(self)return not self.invalid end}
end
for _,row in ipairs(definitions)do
    local p=assert(profiles.byRecord(row[1]))
    assert(p.sourceKind=='armor'and p.sourceType==5 and p.sourceArmorType==5 and p.sourceClothingType==nil)
    assert(p.sourceFile==row[2]and p.sourceEnchantmentId==row[3]and p.enchantmentId==row[4]and p.markerEffectId==row[5])
    assert(p.nativeEffectId=='levitate'and p.spellId=='requiem_alt_levitation'and p.castType=='channel')
    assert(p.maxCharge==row[6]and p.chargePerSecond==10 and p.chargeCost==5 and p.chargeInterval==.5)
    assert(p.effectiveSkill==25 and p.disenchantable==false and p.reason=='channel-item'and p.teaches==nil)
    records[p.recordId]={id=p.recordId,type=5,enchant=p.enchantmentId}
    enchantments[p.enchantmentId]=payload(p)
end
for _,row in ipairs(definitions)do
    local p=assert(profiles.byRecord(row[1]))
    local item=object(p.recordId)
    assert(profiles.forItem(item)==p and profiles.byRecord(row[1]:upper())==p)
    near(profiles.descriptionParams(p,item).seconds,row[7])
    for _,charge in ipairs({0,4,5,6,10,p.maxCharge-1,p.maxCharge,p.maxCharge+500,-10})do
        item.data.enchantmentCharge=charge
        local bounded=math.max(0,math.min(p.maxCharge,charge))
        near(profiles.descriptionParams(p,item).seconds,math.floor(bounded/5)*.5)
    end
    item.data.enchantmentCharge=0/0;assert(not profiles.descriptionParams(p,item));item.data.enchantmentCharge=nil
    assert(not profiles.forItem(object(p.recordId,'clothing')))
    item.count=0;assert(not profiles.forItem(item));item.count=1
    item.invalid=true;assert(not profiles.forItem(item));item.invalid=false
    local record=records[p.recordId]
    record.type=0;assert(not profiles.forItem(item));record.type=5
    record.enchant=p.sourceEnchantmentId;assert(not profiles.forItem(item));record.enchant=p.enchantmentId
    Armor.TYPE.Boots=50;assert(not profiles.forItem(item),'must check the actual public Boots enum');Armor.TYPE.Boots=5
    local enum=Armor.TYPE;Armor.TYPE=nil;assert(not profiles.forItem(item));Armor.TYPE=enum
    for _,mutation in ipairs({
        function(e)e.type=3 end,
        function(e)e.cost=e.cost+1 end,
        function(e)e.charge=e.charge+1 end,
        function(e)e.effects[1].id='levitate'end,
        function(e)e.effects[1].id='reflect'end,
        function(e)e.effects[2]={id='reflect',range=0,duration=1,magnitudeMin=100,magnitudeMax=100}end,
        function(e)e.effects[1].range=2 end,
        function(e)e.effects[1].area=1 end,
        function(e)e.effects[1].duration=1 end,
        function(e)e.effects[1].magnitudeMin=1 end,
        function(e)e.effects[1].magnitudeMax=1 end,
    })do
        local changed=payload(p);mutation(changed);enchantments[p.enchantmentId]=changed
        assert(not profiles.forItem(item),'only exact marker-only charge payload is authenticated')
        enchantments[p.enchantmentId]=payload(p)
    end
    local foreign='foreign-'..p.recordId;records[foreign]={id=foreign,type=5,enchant=p.enchantmentId}
    assert(not profiles.forItem(object(foreign)),'borrowing a private ENCH cannot authorize an unknown item')
    balance.channelItems.enabled=false
    assert(not profiles.forItem(item)and profiles.forItem(item,true)==p)
    record.enchant=p.sourceEnchantmentId;assert(not profiles.forItem(item,true));record.enchant=p.enchantmentId
    balance.channelItems.enabled=true
end

-- Aliases preserve different original IDs/source masters/scripts while sharing
-- one exact mechanical marker/ENCH. Divergent aliases must fail before LOAD.
local alias=assert(profiles.byRecord('boots_apostle_unique_x'))
local fields={'markerEffectId','nativeEffectId','spellId','castType','maxCharge','chargeCost',
    'chargePerSecond','chargeInterval','effectiveSkill','effectNameKey','descriptionKey','school'}
for _,field in ipairs(fields)do
    local saved={};for key,value in pairs(alias)do saved[key]=value end
    if field=='markerEffectId'then alias.markerEffectId='requiem_boots_other_marker'
    elseif field=='castType'then alias.castType='release';alias.chargePerSecond=nil;alias.chargeInterval=nil
    elseif field=='chargeCost'then alias.chargeCost=6;alias.chargePerSecond=12
    elseif field=='chargePerSecond'then alias.chargePerSecond=12;alias.chargeCost=6
    elseif field=='chargeInterval'then alias.chargeInterval=1;alias.chargeCost=10
    elseif type(alias[field])=='number'then alias[field]=alias[field]+1
    else alias[field]=tostring(alias[field]or'')..'_different'end
    local ok,err=pcall(dofile,'scripts/Requiem/channel_item_profiles.lua')
    for key in pairs(alias)do alias[key]=nil end
    for key,value in pairs(saved)do alias[key]=value end
    assert(not ok and tostring(err):find('conflicting selected-item enchantment alias',1,true),field)
end
assert(dofile('scripts/Requiem/channel_item_profiles.lua').byRecord(alias.recordId)==alias)

-- The declared Boots restriction must not narrow authenticated crafted armor
-- forms. Their existing creation rules independently decide allowed recipients.
for _,armorType in ipairs({0,1,5,8})do
    local id='Generated:boot-policy-regression-'..armorType
    local p=assert(active.profile({recordId=id,enchantmentId=id..'-en',baseId='plain-armor',
        sourceKind='armor',sourceType=armorType,effectKey='item_levitation',charge=600}))
    crafted[id]=p;records[id]={id=id,type=armorType,enchant=p.enchantmentId};enchantments[p.enchantmentId]=payload(p)
    assert(profiles.forItem(object(id))==p,'declared Boots policy must preserve crafted armor support')
end
report('PASS: three exact official ArmorBoots profiles,120/30-second packet descriptions, actual Boots enum, durable/copy/type/private-payload/disabled authentication, shared Apostle alias equality and existing crafted armor support')

-- Reuse the common runtime integration instead of introducing a second mocked
-- payment/provider implementation. It now includes all three actual boot IDs.
dofile('tools/test_channel_item_integration.lua')
