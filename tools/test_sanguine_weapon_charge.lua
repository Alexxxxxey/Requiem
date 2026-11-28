-- Actual charge quotes, GLOBAL owners and UI/observer functions; no native playtest.
local report=print
local f=dofile('tools/test_staff_enchanting.lua')
local balance=require('scripts.Requiem.balance_config')
local types,core,I,actor=f.types,f.core,f.I,f.actor
local costs=require('scripts.Requiem.weapon_charge_cost')
local bows=require('scripts.Requiem.bow_enchantments')
local charge=require('scripts.Requiem.staff_charge')
local effectId=assert(balance.pureBonuses.effects.weaponChargeCostReduction.id)
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local function read(path)local h=assert(io.open(path));local s=h:read('*a');h:close();return s end
actor.effects={[effectId]=20};actor.isActor=true;actor.cell={id='room'}
function actor:isValid()return true end
types.Actor.objectIsInstance=function(a)return a and a.isActor end
types.Actor.isDead=function()return false end
types.Actor.getEquipment=function(a)return a.equipped end
types.Actor.getSelectedEnchantedItem=function(a)return a.selected end
package.loaded['openmw.self']=actor
local perks={fundamentals=false,weaponChargeCostReduction=.4}
I.RequiemPerks={getEnchantingStatus=function()return perks end}
near(costs.reduction(actor),.2);near(costs.cost(10,actor),8)
perks.fundamentals=true;near(costs.reduction(actor),.6);near(costs.cost(10,actor),4)
near(costs.cost(100,actor,.9),5);near(costs.cost(1,actor,.9),1)
near(costs.cost(1,actor,0,0),.8)
I.RequiemPerks={getEnchantingStatus=function()error('not initialized')end}
near(costs.cost(10,actor),8)
I.RequiemPerks={getEnchantingStatus=function()return perks end}
local npc={isActor=true,effects={[effectId]=20}}
near(costs.cost(10,npc,0),8);near(costs.cost(10,nil,0),10)
near(bows.shotCost({cost=10,isAutocalc=false},.4,{free=true},actor),0)

-- Actual bow release debits once, combined ring/perk once, including after load.
core.magic.ENCHANTMENT_TYPE=core.magic.ENCHANTMENT_TYPE or {CastOnUse=1,CastOnStrike=2,ConstantEffect=3}
f.enchants.sanguine_charge_bow={id='sanguine_charge_bow',type=core.magic.ENCHANTMENT_TYPE.CastOnStrike,
 cost=10,charge=100,isAutocalc=false,effects={{id='firedamage',range=1}}}
f.records.charge_bow={id='charge_bow',kind='weapon',type=types.Weapon.TYPE.MarksmanBow,enchant='sanguine_charge_bow'}
local bow=f.object('charge_bow');bow.data.enchantmentCharge=50
local receipt=assert(f.global.interface.releaseBowShot(actor,bow,.4));near(bow.data.enchantmentCharge,46)
local saved=f.global.engineHandlers.onSave();f.global.engineHandlers.onLoad(saved)
assert(f.global.interface.releaseBowShot(actor,bow,.4));near(bow.data.enchantmentCharge,42)
actor.effects[effectId]=0
assert(f.global.interface.releaseBowShot(actor,bow,.4));near(bow.data.enchantmentCharge,36)
actor.effects[effectId]=20

-- Actual confirmed melee contact uses the same combined quote and receipt;
-- replay/current reload cannot debit this successful contact a second time.
local gold=balance.enchantingMvp.weaponOnStrike.goldbrand
f.enchants[gold.enchantmentId]={id=gold.enchantmentId,type=core.magic.ENCHANTMENT_TYPE.CastOnUse,
 cost=gold.cost,charge=gold.charge,isAutocalc=false,effects={{id=gold.effectId}}}
f.records[gold.recordId]={id=gold.recordId,kind='weapon',type=types.Weapon.TYPE.LongBladeOneHand,enchant=gold.enchantmentId}
local blade=f.object(gold.recordId);blade.data.enchantmentCharge=50
local target={id='victim',isActor=true,isValid=function()return true end,sendEvent=function()end}
local contact={actor=actor,target=target,weapon=blade,contactId='sanguine:contact:1',reduction=.4}
f.global.eventHandlers.RequiemMeleeEnchantHit(contact);near(blade.data.enchantmentCharge,50-gold.cost*.4)
local afterContact=f.global.engineHandlers.onSave();f.global.engineHandlers.onLoad(afterContact)
f.global.eventHandlers.RequiemMeleeEnchantHit(contact);near(blade.data.enchantmentCharge,50-gold.cost*.4)

-- Staff packet gating, debit, refund and current-load receipt replay use the
-- same final cost, including a one-charge channel interval reduced to .8.
local cfg=balance.staffTest
for _,profile in ipairs({cfg,cfg.stream,cfg.scourge})do
 f.enchants[profile.enchantmentId]={id=profile.enchantmentId,type=core.magic.ENCHANTMENT_TYPE.CastOnUse,
  cost=profile.chargeCost,charge=profile.maxCharge,isAutocalc=false,effects={}}
end
local staffId='sanguine_charge_staff'
f.records[staffId]={id=staffId,kind='weapon',type=types.Weapon.TYPE.BluntTwoWide,enchant=cfg.enchantmentId}
local staff=f.object(staffId);staff.data.enchantmentCharge=100;actor.equipped=staff
local staffGlobal=dofile('scripts/Requiem/staff_test_global.lua')
staffGlobal.engineHandlers.onLoad({records={fireball=staffId}})
local request={actor=actor,item=staff,recordId=staffId,cellId=actor.cell.id,token='1',perkReduction=.4}
local base=cfg.chargeCost
near(charge.inspect(staff,actor,.4).cost,base*.4)
staffGlobal.eventHandlers.RequiemStaffTestPay(request);near(staff.data.enchantmentCharge,100-base*.4)
staffGlobal.eventHandlers.RequiemStaffTestPay(request);near(staff.data.enchantmentCharge,100-base*.4)
local state=staffGlobal.engineHandlers.onSave()
staffGlobal=dofile('scripts/Requiem/staff_test_global.lua');staffGlobal.engineHandlers.onLoad(state)
staffGlobal.eventHandlers.RequiemStaffTestPay(request);near(staff.data.enchantmentCharge,100-base*.4)
staffGlobal.eventHandlers.RequiemStaffTestCancel(request);near(staff.data.enchantmentCharge,100)
local streamId='sanguine_charge_stream'
f.records[streamId]={id=streamId,kind='weapon',type=types.Weapon.TYPE.BluntTwoWide,enchant=cfg.stream.enchantmentId}
local stream=f.object(streamId);stream.data.enchantmentCharge=cfg.stream.chargeCost*.8
local paid=assert(charge.reserve(stream,actor,0));near(stream.data.enchantmentCharge,0)
charge.rollback(paid);near(stream.data.enchantmentCharge,cfg.stream.chargeCost*.8)
local hybrid=f.object(cfg.scourge.recordId)
f.records[cfg.scourge.recordId]={id=cfg.scourge.recordId,kind='weapon',type=types.Weapon.TYPE.BluntOneHand,
 enchant=cfg.scourge.enchantmentId}
hybrid.data.enchantmentCharge=1000
local reservation=assert(charge.reserve(hybrid,actor,0));near(reservation.refundCost,cfg.scourge.chargeCost*.8)
charge.rollback(reservation);actor.equipped=hybrid
local hybridRequest={actor=actor,item=hybrid,recordId=hybrid.recordId,cellId=actor.cell.id,token='2',perkReduction=.4}
staffGlobal.eventHandlers.RequiemStaffTestPay(hybridRequest)
near(hybrid.data.enchantmentCharge,1000-cfg.scourge.chargeCost*.4)
local contactDebit=balance.enchantingMvp.weaponOnStrike.scourge.cost*.4
hybrid.data.enchantmentCharge=hybrid.data.enchantmentCharge-contactDebit
local hybridSaved=staffGlobal.engineHandlers.onSave();staffGlobal.engineHandlers.onLoad(hybridSaved)
staffGlobal.eventHandlers.RequiemStaffTestCancel(hybridRequest)
near(hybrid.data.enchantmentCharge,1000-contactDebit)
staffGlobal.eventHandlers.RequiemStaffTestCancel(hybridRequest)
near(hybrid.data.enchantmentCharge,1000-contactDebit)

-- Native Use/Strike observer never writes LocalObject ItemData. GLOBAL performs
-- only an exact observed debit refund; clothing/scrolls and owned routes reject.
f.enchants.sanguine_native_use={id='sanguine_native_use',type=core.magic.ENCHANTMENT_TYPE.CastOnUse,
 cost=10,charge=100,isAutocalc=false,effects={{id='firedamage',range=1}}}
f.records.native_charge_weapon={id='native_charge_weapon',kind='weapon',type=types.Weapon.TYPE.LongBladeOneHand,
 enchant='sanguine_native_use'}
local native=f.object('native_charge_weapon');native.data.enchantmentCharge=40;actor.equipped=native;actor.selected=native
local queued={};local beforeSend=core.sendGlobalEvent
core.sendGlobalEvent=function(name,data)queued[#queued+1]={name=name,data=data}end
local source=read('scripts/Requiem/enchanting_player.lua')
local body=assert(source:match('(local function applyWeaponChargeEfficiency%(%)\n.-)\nlocal function onMouseWheel'))
local env=setmetatable({self=actor,Actor=types.Actor,Weapon=types.Weapon,rules=f.rules,core=core,
 objKey=function(item)return item.id end}, {__index=_G})
local fn=assert(loadstring(body..'\nreturn applyWeaponChargeEfficiency'));setfenv(fn,env);local observe=fn()
observe();native.data.enchantmentCharge=30;observe()
assert(#queued==1 and queued[1].name=='RequiemEnchantingWeaponChargeObserved');near(native.data.enchantmentCharge,30)
observe();assert(#queued==1,'repeated frame queued a second refund')
f.global.eventHandlers[queued[1].name](queued[1].data);near(native.data.enchantmentCharge,36)
f.global.eventHandlers[queued[1].name](queued[1].data);near(native.data.enchantmentCharge,36)
observe();assert(#queued==1,'refund mistaken for a new expenditure')
-- An observed charge modification does not confer a discount to non-weapons.
f.records.native_clothing={id='native_clothing',kind='clothing',enchant='sanguine_native_use'}
local clothing=f.object('native_clothing');clothing.data.enchantmentCharge=30;actor.selected=clothing
costs.refundNative({actor=actor,item=clothing,previousCharge=40,currentCharge=30,perkReduction=.4})
near(clothing.data.enchantmentCharge,30)
f.records.native_scroll={id='native_scroll',kind='book',enchant='sanguine_native_use'}
local scroll=f.object('native_scroll');scroll.data.enchantmentCharge=30;actor.selected=scroll
costs.refundNative({actor=actor,item=scroll,previousCharge=40,currentCharge=30,perkReduction=.4})
near(scroll.data.enchantmentCharge,30)
actor.equipped=bow;actor.selected=bow;bow.data.enchantmentCharge=30
costs.refundNative({actor=actor,item=bow,previousCharge=40,currentCharge=30,perkReduction=.4});near(bow.data.enchantmentCharge,30)
core.sendGlobalEvent=beforeSend

-- Read-only inventory/MagicWindow staff quotes use the exact same ring/perk
-- quote as GLOBAL, for contact, activation, per-second channel and native Use.
local tooltipSource=read('scripts/Requiem/staff_test_tooltips.lua')
local quoteBody=assert(tooltipSource:match('(local function strikeCost%(enchantment,profile%).-)\nlocal function castTypeRow'))
local quoteEnv=setmetatable({I=I,core=core,bows=bows,chargeCosts=costs,profiles=f.profiles,rules=f.rules,
 format=function(value)return tostring(value)end,L=function(key,values)return values end}, {__index=_G})
local make=assert(loadstring(quoteBody..'\nreturn strikeCost,activationCost,hybridCost,nativeWeaponInfo'))
setfenv(make,quoteEnv);local strikeCost,activationCost,hybridCost,nativeInfo=make()
near(strikeCost(f.enchants.sanguine_charge_bow),4)
near(activationCost(cfg,false),base*.4)
near(activationCost(cfg.stream,true),cfg.stream.chargePerSecond*.4)
assert(nativeInfo(clothing)==nil)
local generic=assert(nativeInfo(native));near(costs.cost(bows.values(generic.enchantment),actor,nil,0),4)
report('PASS Sanguine charge: actual pure20% + perk once/cap95/minimum, bow GLOBAL, staff/stream/hybrid debit/refund/current-load dedup, native Use GLOBAL refund with no PLAYER writes, exact UI quotes, clothing/owned isolation; native gameplay UNTESTED')
