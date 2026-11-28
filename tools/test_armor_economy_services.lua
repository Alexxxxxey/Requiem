-- Existing armor resolver/service consumers with a small engine-record model.
-- Real native type/value/byte coverage belongs to the Python source/build test.
local prefix='scripts.Requiem.'
local balance=require(prefix..'balance_config')
local cfg=balance.economy
local authored=cfg.armorValues
assert(type(authored)=='table' and authored.merisan_cuirass and authored.lords_cuirass_unique
    and authored.lords_cuirass_unique_x and authored.boots_apostle_unique)
local exact={}
for _,id in ipairs({'merisan_cuirass','lords_cuirass_unique','lords_cuirass_unique_x',
    'boots_apostle_unique'})do exact[id]=authored[id]end
-- Isolate four actual authored prices; no synthetic armor-type guesses for the
-- other hundred source identities. Their real types are covered by the adapter.
cfg.armorValues=exact
local Armor={TYPE={Helmet=0,Cuirass=1,LPauldron=2,RPauldron=3,Greaves=4,Boots=5,
    LGauntlet=6,RGauntlet=7,Shield=8,LBracer=9,RBracer=10}}
local Weapon={TYPE={}}
for n,k in ipairs({'ShortBladeOneHand','LongBladeOneHand','LongBladeTwoHand',
    'BluntOneHand','BluntTwoClose','BluntTwoWide','SpearTwoWide','AxeOneHand','AxeTwoHand',
    'MarksmanBow','MarksmanCrossbow','MarksmanThrown','Arrow','Bolt'})do Weapon.TYPE[k]=n-1 end
local records={}
local function armor(id,kind)
    records[id]={id=id,name=id,type=kind,kind='armor',value=99999,weight=99,baseArmor=1}
end
armor('iron_cuirass',1);armor('netch_leather_boiled_cuirass',1)
armor('merisan_cuirass',1);armor('lords_cuirass_unique',1);armor('lords_cuirass_unique_x',1)
armor('boots_apostle_unique',5);armor('generated:tempered',1)
function Armor.record(v)
    local id=type(v)=='string'and v or v and(v.recordId or v.id)
    return id and records[id:lower()]
end
function Armor.objectIsInstance(v)return v and v.kind=='armor'end
function Weapon.record()return nil end
function Weapon.objectIsInstance()return false end
local variants={['generated:tempered']={originalRecordId='lords_cuirass_unique',multiplier=1.25}}
package.loaded['openmw.types']={Armor=Armor,Weapon=Weapon}
package.loaded['openmw.core']={l10n=function()return function(k)return k end end,
    magic={enchantments={records={}}}}
package.loaded['openmw.storage']={globalSection=function(name)return{
    get=function()return{}end,
    getCopy=function(_,key)
        return name=='RequiemSmithingUpgradeCache'and key=='variants'and variants or{}
    end}end}
package.loaded[prefix..'debug_log']={print=function()end,enabled=function()return false end}
local module=prefix..'equipment_armor_economy_balance'
local function build(values)
    cfg.armorValues=values;package.loaded[module]=nil
    return require(module)
end
local baseline=build({})
local baseMerisan=baseline.items.merisan_cuirass
local baseLord=baseline.items.lords_cuirass_unique
local prices=build(exact)
assert(prices.items.merisan_cuirass.requiemValue==exact.merisan_cuirass)
assert(prices.items.netch_leather_boiled_cuirass.requiemValue==baseline.items.netch_leather_boiled_cuirass.requiemValue,
    'variant premium must not mutate its ordinary physical base')
assert(prices.items.merisan_cuirass.weight==baseMerisan.weight)
assert(prices.items.lords_cuirass_unique.weight==baseLord.weight)
assert(prices.items.lords_cuirass_unique_x~=prices.items.lords_cuirass_unique)
assert(prices.items.lords_cuirass_unique_x.requiemValue==exact.lords_cuirass_unique_x)
assert(prices.items.lords_cuirass_unique_x.weight==baseLord.weight)
local stats=require(prefix..'equipment_stats')
local service=require(prefix..'service_pricing')
for id,value in pairs(exact)do
    for _,input in ipairs({id,records[id],{recordId=id,id='instance:'..id,kind='armor'}})do
        assert(stats.getRequiemValue(input)==value,id..' canonical objective price')
        assert(service.recordValue(input)==value,id..' service objective price')
    end
    assert(stats.getArmorStats(id).requiemValue==value)
    assert(service.smithingCraftValue(id,3)==value*3)
    assert(service.smithingTemperValue(id,1.25)==math.floor(value*1.25+0.5))
end
assert(stats.getRequiemValue('generated:tempered')==exact.lords_cuirass_unique,
    'registered temper origin retains canonical base valuation')
assert(stats.getLogicalWeight('generated:tempered')==baseLord.weight)
assert(stats.getArmorStats('merisan_cuirass').baseArmor==stats.getArmorStats('netch_leather_boiled_cuirass').baseArmor,
    'exact price must not alter physical Armor Rating')
local apostle=exact.boots_apostle_unique
local expectedFull=math.max(1,math.floor(apostle*0.05+0.5))
local expectedPart=math.max(1,math.floor(apostle*0.05*0.1+0.5))
assert(service.enchantingRechargeCost({record=records.boots_apostle_unique,maxCharge=1200,rechargeAmount=1200})==expectedFull)
assert(service.enchantingRechargeCost({record=records.boots_apostle_unique,maxCharge=1200,rechargeAmount=120})==expectedPart)
assert(service.enchantingRechargeCost({record=records.boots_apostle_unique,maxCharge=1200,rechargeAmount=0})==0)
-- Deterministic per-item authoring and source guards, including free item values.
assert(build({merisan_cuirass=0}).items.merisan_cuirass.requiemValue==0)
assert(build({merisan_cuirass=2147483647}).items.merisan_cuirass.requiemValue==2147483647)
for _,bad in ipairs({-1,2147483648,0.5,true,'123',math.huge,0/0})do
    assert(not pcall(build,{merisan_cuirass=bad}),'invalid exact armor price accepted')
end
assert(not pcall(build,{foreign_armor=100}),'unmanaged armor price accepted')
assert(not pcall(build,{Merisan_Cuirass=100}),'noncanonical identity accepted')
assert(not pcall(build,{lords_cuirass_unique_xx=100}),'fabricated museum identity accepted')
cfg.armorValues=authored
print('PASS: exact armor price after model inheritance, separate museum copy, unchanged ordinary/weight/AR, actual resolver/service/craft/temper/full/partial recharge consumers and invalid authoring guards')
