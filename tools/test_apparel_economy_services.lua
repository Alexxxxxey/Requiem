-- Actual clothing recharge plans and GLOBAL payments with mocked engine APIs.
-- Source CTDT values deliberately differ: the shared Lua price must reach both
-- preview and authoritative GLOBAL payment. Native records remain untouched.
local report=print
local f=dofile('tools/test_staff_enchanting.lua')
local balance=require('scripts.Requiem.balance_config')
local pricing=require('scripts.Requiem.service_pricing')
local rules=require('scripts.Requiem.enchanting_rules')
local values=balance.economy.apparelValues
-- The general enchanting fixture isolates equipment economics. Reconnect its
-- already-captured price table to the real resolver for this integration model.
local pricingBridge=require('scripts.Requiem.equipment_stats')
package.loaded['scripts.Requiem.equipment_stats']=nil
pricingBridge.getRequiemValue=require('scripts.Requiem.equipment_stats').getRequiemValue
local expected={
    ['amulet of almsivi intervention']={500,25},
    ['amulet of divine intervention']={500,25},
    ['amulet of ashamanu (unique)']={1500,75},
    ['amulet of levitating']={1500,75},
    ['amulet of water walking']={600,30},
    ['amulet of mark']={1000,50},
    ['amulet of recall']={1200,60},
    ["adusamsi's_ring"]={500,25},
    ['detect_enchantment_ring']={800,40},
    ['hawkshaw ring']={300,15},
    ["ondusi's key"]={600,30},
    ['mark_ring']={1000,50},
    ['recall_ring']={1200,60},
    ['ring of telekinesis_unique']={1200,60},
}
f.records.gold_001={id='gold_001',kind='misc',name='Gold'}
function f.inv:findAll(id)
    local out={}
    for _,item in ipairs(self.getAll())do
        if item.recordId==id then out[#out+1]=item end
    end
    return out
end
function f.inv:countOf(id)
    local n=0
    for _,item in ipairs(self:findAll(id))do n=n+item.count end
    return n
end
local function clear()
    for _,item in ipairs(f.objects)do item.count=0 end
    f.actor.events={}
end
local function gold()
    local n=0
    for _,item in ipairs(f.inv.getAll())do
        if item.recordId=='gold_001'then n=n+item.count end
    end
    return n
end
local function result()
    for n=#f.actor.events,1,-1 do
        local event=f.actor.events[n]
        if event.name=='RequiemEnchantingRechargeResult'then return event.data end
    end
    error('missing recharge result')
end
local count=0
for _,p in ipairs(balance.channelItems.profiles)do
 if p.sourceKind~='armor'then
    local row=assert(expected[p.recordId],p.recordId)
    assert(values[p.recordId]==row[1],p.recordId..' authored base price')
    count=count+1
    f.records[p.recordId]={id=p.recordId,name=p.recordId,kind='clothing',
        value=99999,type=p.sourceClothingType,enchant=p.enchantmentId}
    f.core.magic.enchantments.records[p.enchantmentId]={
        type=f.core.magic.ENCHANTMENT_TYPE.CastOnUse,charge=p.maxCharge,
        cost=p.chargeCost,isAutocalc=false,effects={},
    }
    clear()
    local item,soul=f.object(p.recordId),f.gem(p.maxCharge)
    item.data.enchantmentCharge=0
    f.object('gold_001',1000)
    assert(pricing.recordValue(item.recordId)==row[1])
    local plan=assert(rules.rechargePlan(item,soul))
    assert(plan.kind=='clothing'and plan.rechargeAmount==p.maxCharge)
    assert(pricing.enchantingRechargeCost(plan)==row[2],p.recordId..' full reserve quote')
    f.global.eventHandlers.RequiemEnchantingRecharge({actor=f.actor,item=item,
        soulGem=soul,serviceActor=f.artisan('galbedir'),serviceMode=true,serviceCost=1,maxCharge=1,rechargeAmount=1})
    local paid=result()
    assert(paid.ok and paid.serviceCost==row[2]and item.data.enchantmentCharge==p.maxCharge)
    assert(gold()==1000-row[2]and soul.count==0,'server uses logical apparel price and live reserve')
    assert(f.records[p.recordId].value==99999,'service changed the source record value')

    -- A soul restoring one tenth pays for that fraction, not the whole deficit.
    clear()
    item,soul=f.object(p.recordId),f.gem(p.maxCharge/10)
    item.data.enchantmentCharge=0
    f.object('gold_001',1000)
    local partial=math.max(1,math.floor(row[2]/10+0.5))
    plan=assert(rules.rechargePlan(item,soul))
    assert(pricing.enchantingRechargeCost(plan)==partial)
    f.global.eventHandlers.RequiemEnchantingRecharge({actor=f.actor,item=item,
        soulGem=soul,serviceActor=f.artisan('galbedir'),serviceMode=true})
    paid=result()
    assert(paid.ok and paid.serviceCost==partial and gold()==1000-partial)
    assert(item.data.enchantmentCharge==p.maxCharge/10 and soul.count==0)
 end
end
assert(count==14)
-- The price-only scripted ring stays unenchanted; worn passives stay nonchargeable.
clear()
for _,case in ipairs({{'mazed_band_end',nil},{"helseth's ring",'requiem_ring_helseth_en'}})do
    local id,enchant=case[1],case[2]
    f.records[id]={id=id,name=id,kind='clothing',type=8,value=values[id],enchant=enchant}
    if enchant then f.core.magic.enchantments.records[enchant]={
        type=f.core.magic.ENCHANTMENT_TYPE.ConstantEffect,charge=0,cost=0,effects={}}end
    assert(not rules.rechargeInfo(f.object(id)),id..' must not gain a paid activation')
end
report('PASS: fourteen authored apparel prices reach real record lookup, full/partial quotes and GLOBAL gold/soul/charge transactions; passive and scripted-only items remain nonchargeable')
