-- Real recharge plans, NPC transactions and PLAYER previews with mocked engine
-- records/inventory. Reuse the existing enchanting fixture and actual modules.
local printResult=print
local f=dofile('tools/test_staff_enchanting.lua')
local balance=require('scripts.Requiem.balance_config')
local pricing=require('scripts.Requiem.service_pricing')
local rules=require('scripts.Requiem.enchanting_rules')
local I,core,actor=f.I,f.core,f.actor
local enchants=core.magic.enchantments.records
local auriel=balance.enchantingMvp.bowOnStrike.auriel
local sanguine=balance.combat.rangedHandling.sanguineBow
assert(balance.npcCraftServices.enchanting.rechargePriceFractionOfItemValue==0.05)
assert(balance.npcCraftServices.enchanting.priceFractionOfResultValue==0.50)
f.types.Weapon.TYPE.MarksmanBow=9
f.types.Weapon.TYPE.Arrow=12
f.types.Weapon.TYPE.Bolt=13
f.records[auriel.recordId]={id=auriel.recordId,name='Auriel',kind='weapon',type=9,
    value=30000,enchant=auriel.enchantmentId}
enchants[auriel.enchantmentId]={type=core.magic.ENCHANTMENT_TYPE.CastOnStrike,
    charge=1500,cost=25,isAutocalc=false,effects={}}
f.records[sanguine.recordId]={id=sanguine.recordId,name='Sanguine',kind='weapon',type=9,
    value=2500,enchant=sanguine.enchantmentId}
enchants[sanguine.enchantmentId]={type=core.magic.ENCHANTMENT_TYPE.ConstantEffect,
    charge=0,cost=0,isAutocalc=false,effects={}}
f.records.gold_001={id='gold_001',kind='misc',name='Gold'}
-- Pricing must use the objective equipment value, not the old native 30,000.
require('scripts.Requiem.equipment_stats').getRequiemValue=function(record)
    if record and record.id==auriel.recordId then return 12000 end
end
function f.inv:countOf(id)
    local n=0;for _,item in ipairs(self.getAll())do if item.recordId==id then n=n+item.count end end;return n
end
function f.inv:findAll(id)
    local out={};for _,item in ipairs(self.getAll())do if item.recordId==id then out[#out+1]=item end end;return out
end
local function clear()
    for _,item in ipairs(f.objects)do item.count=0 end
    actor.events={}
end
local function fresh(current,power,gold)
    clear()
    local bow,soul=f.object(auriel.recordId),f.gem(power)
    bow.data.enchantmentCharge=current
    if gold and gold>0 then f.object('gold_001',gold) end
    return bow,soul
end
local function last()
    for i=#actor.events,1,-1 do
        local event=actor.events[i]
        if event.name=='RequiemEnchantingRechargeResult' then return event.data end
    end
    error('missing recharge result')
end
local function send(bow,soul,extra)
    local data={actor=actor,item=bow,soulGem=soul,token=1,serviceActor=f.artisan('galbedir'),serviceMode=true}
    for key,value in pairs(extra or {})do data[key]=value end
    f.global.eventHandlers.RequiemEnchantingRecharge(data)
    return last()
end

local bow,soul=fresh(0,100,1000)
local plan=assert(rules.rechargePlan(bow,soul))
assert(plan.missingCharge==1500 and plan.rechargeAmount==100)
assert(pricing.enchantingRechargeCost(plan)==40)
local result=send(bow,soul,{rechargeAmount=1500,maxCharge=1,serviceCost=1})
assert(result.ok and result.serviceCost==40 and bow.data.enchantmentCharge==100)
assert(f.inv:countOf('gold_001')==960 and soul.count==0,'GLOBAL derives the amount and fee from live records')

bow,soul=fresh(1480,400,1000)
plan=assert(rules.rechargePlan(bow,soul))
assert(plan.rechargeAmount==20 and pricing.enchantingRechargeCost(plan)==8)
result=send(bow,soul)
assert(result.ok and result.serviceCost==8 and result.newCharge==1500 and f.inv:countOf('gold_001')==992)
-- Oversized fixture soul exercises the full-capacity boundary, not content data.
bow,soul=fresh(0,2000,1000)
plan=assert(rules.rechargePlan(bow,soul))
assert(plan.rechargeAmount==1500 and pricing.enchantingRechargeCost(plan)==600)
result=send(bow,soul)
assert(result.ok and result.serviceCost==600 and f.inv:countOf('gold_001')==400)

assert(pricing.serviceCost(12000,'enchanting')==6000,'creation retains its 50% fee')
assert(pricing.serviceCost(1000,'smithing')==500)
local record={id='rounding fixture',value=100}
assert(pricing.enchantingRechargeCost({record=record,maxCharge=100,rechargeAmount=29})==1)
assert(pricing.enchantingRechargeCost({record=record,maxCharge=100,rechargeAmount=30})==2,
    'retain nearest-integer half-up rounding')
assert(pricing.enchantingRechargeCost({record=record,maxCharge=100,rechargeAmount=0.001})==1)
for _,invalid in ipairs({{}, {record=record,maxCharge=100,missingCharge=100},
    {record=record,maxCharge=100,rechargeAmount=0}, {record=record,maxCharge=0,rechargeAmount=1},
    {record=record,maxCharge=100,rechargeAmount=-1},
    {record=record,maxCharge=100,rechargeAmount=0/0},
    {record=record,maxCharge=math.huge,rechargeAmount=1},
    {record=record,maxCharge=100,rechargeAmount=math.huge}})do
    assert(pricing.enchantingRechargeCost(invalid)==0,'invalid/zero restoration has no fee')
end

for _,case in ipairs({{1500,100,'already-full'},{0,0,'invalid-soul-gem'}})do
    bow,soul=fresh(case[1],case[2],1000)
    result=send(bow,soul)
    assert(not result.ok and result.reason==case[3])
    assert(f.inv:countOf('gold_001')==1000 and soul.count==1 and bow.data.enchantmentCharge==case[1])
end
clear()
local constant=f.object(sanguine.recordId)
soul=f.gem(100);f.object('gold_001',1000)
assert(not rules.rechargeInfo(constant) and not rules.rechargePlan(constant,soul))
result=send(constant,soul)
assert(not result.ok and f.inv:countOf('gold_001')==1000 and soul.count==1,'constant Sanguine cannot be recharged')

bow,soul=fresh(0,100,39)
result=send(bow,soul)
assert(not result.ok and result.reason=='not-enough-gold' and bow.data.enchantmentCharge==0)
assert(soul.count==1 and f.inv:countOf('gold_001')==39)
bow,soul=fresh(0,100,1000);soul.failRemove=true
result=send(bow,soul)
assert(not result.ok and result.reason=='soul-remove-failed' and bow.data.enchantmentCharge==0)
assert(soul.count==1 and f.inv:countOf('gold_001')==1000,'failed consumption refunds the actual fee')
bow,soul=fresh(0,100,1000)
result=send(bow,soul,{serviceMode=false,hasFundamentals=true})
assert(result.ok and result.serviceCost==0 and bow.data.enchantmentCharge==100)
assert(f.inv:countOf('gold_001')==1000,'self recharge still has no NPC fee')

-- Actual menu selection -> displayed plan price -> request -> server replan.
local client,element
local queue={}
core.sendGlobalEvent=function(name,data) queue[#queue+1]={global=true,name=name,data=data} end
function actor:sendEvent(name,data)
    self.events[#self.events+1]={name=name,data=data}
    queue[#queue+1]={name=name,data=data}
end
local function flush()
    while #queue>0 do
        local event=table.remove(queue,1)
        if event.global then f.global.eventHandlers[event.name](event.data)
        elseif client.eventHandlers[event.name] then client.eventHandlers[event.name](event.data) end
    end
end
package.loaded['openmw.self']=actor
package.loaded['openmw.async']={callback=function(_,fn)return fn end}
package.loaded['openmw.input']={getBooleanActionValue=function()return false end}
package.loaded['openmw.util']={vector2=function(x,y)return {x=x,y=y} end,color={rgb=function(r,g,b)return {r=r,g=g,b=b}end}}
package.loaded['openmw.ui']={TYPE={Text=1,Flex=2,Container=3,Image=4},ALIGNMENT={Start=1,Center=2,End=3},
    content=function(value)return value end,texture=function(spec)return spec end,showMessage=function()end,
    create=function(layout)element={layout=layout,update=function()end,destroy=function()end};return element end}
package.loaded['scripts.Requiem.ui_style']={flatPanelTemplate=function(opts)return opts end}
local function container(content)return {content=content}end
package.loaded['scripts.Requiem.item_picker_ui']={hideTooltip=function()end,fixedWindow=dofile('tools/fixtures/floating_window_ui.lua'),area=container,
    registerKeyboardMenu=function()end,unregisterKeyboardMenu=function()end,keyboardAllowed=function()return true end,
    itemRow=function(row)return row end,verticalScrollbar=function(row)return row end}
package.loaded['scripts.Requiem.guard_common']={enchantingActionKey='enchanting'}
I.MWUI={templates={textHeader={},textNormal={}}}
package.loaded['scripts.Requiem.item_picker_ui'].sectionTabs=dofile('scripts/Requiem/item_picker_ui.lua').sectionTabs
I.RequiemPerks={getEnchantingStatus=function()return {canRecharge=true,fundamentals=true}end}
local function find(predicate,node)
    node=node or element.layout
    if predicate(node)then return node end
    for _,child in ipairs(node.content or {})do local found=find(predicate,child);if found then return found end end
end
local function click(label)
    local button=assert(find(function(node)return node.props and node.props.text==label and node.events end),label)
    button.events.mouseClick()
end
local function choose(item)
    assert(find(function(node)return node.item==item and node.onClick end),'missing candidate').onClick()
end
local function feeRow()
    return find(function(node)return node.props and node.props.text and node.props.text:find('NpcServiceCost cost=',1,true)end)
end
local function openService(current,power)
    bow,soul=fresh(current,power,1000);queue={}
    client=dofile('scripts/Requiem/enchanting_player.lua');I.RequiemEnchanting=client.interface
    assert(client.interface.openService({serviceActor=f.artisan('galbedir')}))
    click('EnchantingActionRecharge');choose(bow)
    assert(find(function(node)return node.name=='enchantingSections.item'end)
        and find(function(node)return node.name=='enchantingSections.soul'end),'both recharge sections must be visible')
    assert(not feeRow(),'no incomplete quote before selecting a soul')
    assert(find(function(node)return node.name=='enchantingSections.soul'end)).events.mouseClick({button=1});choose(soul)
end
openService(0,100)
assert(feeRow().props.text:find('NpcServiceCost cost=40',1,true))
client.engineHandlers.onKeyPress({code=require('openmw.input').KEY.E})
assert(#queue==1 and queue[1].global and queue[1].data.serviceCost==nil
    and queue[1].data.rechargeAmount==nil,'client sends the selection, not a trusted invoice')
flush()
assert(last().serviceCost==40 and f.inv:countOf('gold_001')==960 and bow.data.enchantmentCharge==100)
openService(1480,400)
assert(feeRow().props.text:find('NpcServiceCost cost=8',1,true))
client.engineHandlers.onKeyPress({code=require('openmw.input').KEY.E});flush()
assert(last().serviceCost==8 and f.inv:countOf('gold_001')==992 and bow.data.enchantmentCharge==1500)
openService(0,100)
client.engineHandlers.onKeyPress({code=require('openmw.input').KEY.E})
bow.data.enchantmentCharge=1480 -- State can change while the request is queued.
flush()
assert(last().serviceCost==8 and bow.data.enchantmentCharge==1500 and f.inv:countOf('gold_001')==992,
    'server charges the live capped amount, not the earlier UI quote')
printResult('PASS: recharge actual-amount 5% fee, objective value, rounding, full/tiny/capped/invalid souls, CE exclusion, self recharge, rollback, UI quotes and authoritative execution')
