-- Actual armor prices feed actual recharge plans and GLOBAL gold/soul/charge
-- transactions. Native object APIs and equipped-charge aggregation are mocked;
-- the separate native-record suite authenticates AODT/source records. Neither
-- model establishes native gameplay or merchant-UI acceptance.
local report=print
local f=dofile('tools/test_staff_enchanting.lua')
local balance=require('scripts.Requiem.balance_config')
local pricing=require('scripts.Requiem.service_pricing')
local rules=require('scripts.Requiem.enchanting_rules')
local physical=require('scripts.Requiem.equipment_physical_material').items
local expected={
    ['demon helm']={2000,100,600,120},
    ['demon cephalopod']={2000,100,600,120},
    ['demon mole crab']={2000,100,600,120},
    ['devil helm']={3000,150,600,120},
    ['devil cephalopod helm']={3000,150,600,120},
    ['devil mole crab helm']={3000,150,600,120},
    ['fiend helm']={2500,125,600,120},
    ['boots_apostle_unique']={5000,250,1200,5},
    ['boots_apostle_unique_x']={5000,250,1200,5},
    ['dwemer_boots of flying']={1200,60,300,5},
}
-- Supply native type identity for the exact price cohort and its statically
-- audited physical ancestors. Do not guess armor types from names. Native
-- source validation for these identities belongs to the native-record suite.
local function record(id,armorType)
    local old=f.records[id]
    assert(not old or(old.kind=='armor'and old.type==armorType),'conflicting fixture identity: '..id)
    if not old then
        f.records[id]={id=id,name=id,kind='armor',type=armorType,value=7}
        local row=physical[id]
        if row and row.modelMatchBase then record(row.modelMatchBase,armorType)end
        if id:sub(-2)=='_x'and balance.economy.armorValues[id:sub(1,-3)]then
            record(id:sub(1,-3),armorType)
        end
    end
end
for _,family in ipairs({'shieldPassives','bootPassives','greavesPassives',
    'gauntletPassives','helmetPassives','cuirassPassives'})do
    for _,p in ipairs(balance.enchantingMvp[family].profiles)do record(p.recordId,p.sourceArmorType)end
end
record('tenpaceboots',f.types.Armor.TYPE.Boots)
record('tenpaceboots_x',f.types.Armor.TYPE.Boots)
-- Plain Auriel identities participate in price authoring, but have no charged
-- profile and are therefore absent from the enchanted source loops above.
record('ebony_shield_auriel',f.types.Armor.TYPE.Shield)
record('ebony_shield_auriel_x',f.types.Armor.TYPE.Shield)
for _,p in ipairs(balance.channelItems.profiles)do
    if p.sourceKind=='armor'then record(p.recordId,p.sourceArmorType)end
end
for id in pairs(balance.economy.armorValues)do assert(f.records[id],'unrepresented exact price: '..id)end
-- The original transaction fixture intentionally bypasses equipment pricing.
-- Replace that one boundary with the real resolver and keep the existing
-- GLOBAL/pricing references pointing at it through the same shared table.
for name,kind in pairs({Weapon='weapon',Armor='armor',Clothing='clothing',
    Book='book',Miscellaneous='misc'})do
    f.types[name].record=function(value)
        local id=type(value)=='string'and value or value and(value.recordId or value.id)
        local rec=id and f.records[id]
        return rec and rec.kind==kind and rec or nil
    end
end
local oldStats=assert(package.loaded['scripts.Requiem.equipment_stats'])
package.loaded['scripts.Requiem.equipment_stats']=nil
local stats=require('scripts.Requiem.equipment_stats')
oldStats.getRequiemValue=stats.getRequiemValue
assert(balance.npcCraftServices.enchanting.rechargePriceFractionOfItemValue==0.05)
f.records.gold_001={id='gold_001',kind='misc',name='Gold'}
function f.inv:findAll(id)
    local out={};for _,item in ipairs(self.getAll())do
        if item.recordId==id then out[#out+1]=item end
    end;return out
end
function f.inv:countOf(id)
    local n=0;for _,item in ipairs(self:findAll(id))do n=n+item.count end;return n
end
local function clear()
    for _,item in ipairs(f.objects)do item.count=0 end
    f.actor.events={}
end
local function gold()return f.inv:countOf('gold_001')end
local function result()
    for n=#f.actor.events,1,-1 do
        local event=f.actor.events[n]
        if event.name=='RequiemEnchantingRechargeResult'then return event.data end
    end
    error('missing recharge result')
end
local count=0
for _,p in ipairs(balance.channelItems.profiles)do
 if p.sourceKind=='armor'then
    local row=assert(expected[p.recordId],p.recordId)
    assert(balance.economy.armorValues[p.recordId]==row[1])
    assert(p.maxCharge==row[3]and p.chargeCost==row[4],'reserve or payment changed')
    if p.castType=='release'then assert(p.maxCharge/p.chargeCost==5)
    else assert(p.castType=='channel'and p.chargePerSecond==10 and p.chargeInterval==0.5)end
    count=count+1
    f.records[p.recordId].enchant=p.enchantmentId
    f.enchants[p.enchantmentId]={type=f.core.magic.ENCHANTMENT_TYPE.CastOnUse,
        charge=p.maxCharge,cost=p.chargeCost,isAutocalc=false,effects={}}
    assert(stats.getRequiemValue(p.recordId)==row[1])
    assert(stats.getRequiemValue(f.records[p.recordId])==row[1])
    assert(pricing.recordValue(p.recordId)==row[1]and pricing.recordValue(f.records[p.recordId])==row[1],
        'service fell back to the deliberately different native value7')
    for _,case in ipairs({
        {start=0,soul=p.maxCharge,amount=p.maxCharge,fee=row[2]},
        -- One small soul pays for 1/10 restored, even with a wholly empty item.
        {start=0,soul=p.maxCharge/10,amount=p.maxCharge/10,fee=math.max(1,math.floor(row[2]/10+0.5))},
        -- A large soul does not charge for overflow beyond the missing quarter.
        {start=p.maxCharge*0.75,soul=p.maxCharge,amount=p.maxCharge*0.25,
            fee=math.max(1,math.floor(row[2]/4+0.5))},
    })do
        clear()
        local item,soul=f.object(p.recordId),f.gem(case.soul)
        item.data.enchantmentCharge=case.start
        f.object('gold_001',1000)
        local plan=assert(rules.rechargePlan(item,soul))
        assert(plan.kind=='armor'and plan.maxCharge==p.maxCharge and plan.rechargeAmount==case.amount)
        assert(pricing.enchantingRechargeCost(plan)==case.fee)
        f.global.eventHandlers.RequiemEnchantingRecharge({actor=f.actor,item=item,soulGem=soul,
            serviceActor=f.artisan('galbedir'),serviceMode=true,serviceCost=1,maxCharge=1,rechargeAmount=1})
        local paid=result()
        assert(paid.ok and paid.serviceCost==case.fee and gold()==1000-case.fee)
        assert(item.data.enchantmentCharge==case.start+case.amount and soul.count==0)
    end
 end
end
assert(count==10)
-- Passive artifacts remain nonchargeable, including the new social package.
for _,id in ipairs({'daedric_helm_clavicusvile','lords_cuirass_unique','spell_breaker_unique_x'})do
    clear()
    local source
    for _,family in ipairs({'helmetPassives','cuirassPassives','shieldPassives'})do
        for _,p in ipairs(balance.enchantingMvp[family].profiles)do if p.recordId==id then source=p end end
    end
    source=assert(source)
    f.records[id].enchant=source.enchantmentId
    f.enchants[source.enchantmentId]={type=f.core.magic.ENCHANTMENT_TYPE.ConstantEffect,
        charge=0,cost=0,effects={}}
    assert(not rules.rechargeInfo(f.object(id)),id..' gained a paid activation')
end
report('PASS: ten charged armor prices use real equipment economy/resolver, real recharge planning/pricing and GLOBAL gold/soul/charge commits; full, small soul and overfill fees; reserve/cost/five-cast/channel budgets and passive nonchargeability preserved')
