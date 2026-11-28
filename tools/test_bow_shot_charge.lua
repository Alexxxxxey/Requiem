-- Real native-ammunition lifecycle and Enchanting interface; native APIs modeled.
-- Reuse the deferred move/equip fixture, not its poison-only scenarios.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local fixture=assert(read('tools/test_weapon_poison.lua'):match('^(.-)\n%-%- A normalization carrier'))
local run=assert(loadstring(fixture..'\n'..[=[
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
core.magic.ENCHANTMENT_TYPE={CastOnStrike=1,CastOnUse=2,ConstantEffect=3}
core.magic.RANGE={Self=0,Touch=1,Target=2}
core.magic.enchantments={records={fire={id='fire',type=1,cost=10,charge=100,
 effects={{id='firedamage',range=1,area=0,duration=1,magnitudeMin=15,magnitudeMax=15}}}}}
types.Weapon.TYPE.BluntTwoWide=6
types.Actor.isDead=function(a)return a.health.current<=0 end
for _,name in ipairs({'Armor','Clothing','Book','Miscellaneous'})do
 types[name]={objectIsInstance=function()return false end}
end
local oldUse=Iuse
local enchanting=dofile('scripts/Requiem/enchanting_global.lua')
Iuse=oldUse;I.RequiemEnchanting=enchanting.interface
local reduction=.4
I.RequiemPerks={getEnchantingStatus=function()
 return {fundamentals=localContext==player,weaponChargeCostReduction=reduction}
end}
-- Keep native application options observable without replacing the charge reader.
local applied={}
local oldSpells=types.Actor.activeSpells
types.Actor.activeSpells=function(a)
 local native=oldSpells(a)
 return {add=function(_,opts)
  if records.weapons[opts.id] then
   assert(opts.ignoreReflect and not opts.ignoreSpellAbsorption and not opts.ignoreResistances)
   applied[#applied+1]={target=a,params=opts}
  else native:add(opts) end
 end}
end
records.weapons.magicbow=copy(records.weapons.bow)
records.weapons.magicbow.id='magicbow';records.weapons.magicbow.enchant='fire'
local bow=equip(player,'magicbow');bow.data.enchantmentCharge=50
player.eq[1]=give(player,'arrow',20)
local function reservation(a)return global.engineHandlers.onSave().reservations[a.id]end
local function ready(a)
 for _=1,20 do
  local r=reservation(a)
  if r and r.paid and a.eq[1] and a.eq[1].recordId==r.ammoId then return end
  tick()
 end
 error('ammunition did not become ready')
end
local function release(a)
 local ammo=assert(a.eq[1]);local id=ammo.recordId
 assert(reservation(a) and reservation(a).ammoId==id)
 ammo:remove(1)
 localCall(a,function()a.text('bowandarrow','bowandarrow: shoot release')end)
 tick();return id
end
local function restoreAuthority()
 local state=global.engineHandlers.onSave()
 global=dofile('scripts/Requiem/weapon_poison_global.lua');global.engineHandlers.onLoad(state);drain()
end
settle();near(bow.data.enchantmentCharge,50)
assert(cache.sourceRecordId(player.eq[1])=='arrow')
-- Text without arrow depletion is not a shot; cancel restores the source ammo.
localCall(player,function()player.text('bowandarrow','bowandarrow: shoot release')end)
tick();near(bow.data.enchantmentCharge,50)
player.eq[0]=nil;settle();near(bow.data.enchantmentCharge,50)
assert(player.inv:countOf('arrow')==20)
player.eq[0]=bow;settle()
local missed=release(player);near(bow.data.enchantmentCharge,44);assert(#applied==0)
settle();local hitId=release(player);near(bow.data.enchantmentCharge,38)
-- Old misses cannot shift payment or source identity to later arrows.
restoreAuthority()
hit(player,target,nil,'ranged',hitId);near(bow.data.enchantmentCharge,38);assert(#applied==1)
hit(player,target,bow,'ranged',hitId);assert(#applied==1)
hit(player,target,bow,'ranged',missed,false);assert(#applied==1)
-- Latest equipment/charge is not the flight's authority. The last paid arrow
-- still delivers with zero remaining charge, including after a weapon move.
settle();bow.data.enchantmentCharge=6;local last=release(player)
near(bow.data.enchantmentCharge,0);player.eq[0]=nil;settle()
bow:moveInto(npc.inv);advanceNative();assert(not bow:isValid())
hit(player,target,nil,'ranged',last);assert(#applied==2 and applied[2].params.item==nil)
bow=assert(bow.destination);player.eq[0]=nil
-- A later recharge cannot empower an arrow fired without enough charge.
npc.eq[0]=bow;npc.eq[1]=give(npc,'arrow',5);bow.data.enchantmentCharge=9
settle();local empty=release(npc);near(bow.data.enchantmentCharge,9)
bow.data.enchantmentCharge=30;hit(npc,target,bow,'ranged',empty);assert(#applied==2)
settle();local npcShot=release(npc);near(bow.data.enchantmentCharge,20)
hit(npc,target,bow,'ranged',npcShot);assert(#applied==3)
npc.eq[0]=nil;settle()
-- Both payloads share one physical arrow and remain independent charges.
local both=equip(player,'magicbow');both.data.enchantmentCharge=30
player.eq[1]=player.inv:find('arrow')
assert(global.interface.coatExistingWeapon(both,potionCatalog.recordId('damageHealth','bargain')))
settle();both=assert(player.eq[0]);ready(player);local coated=release(player)
near(both.data.enchantmentCharge,24);assert(not cache.entry(both))
local poisonBefore=#target.spells.added
hit(player,target,both,'ranged',coated);assert(#applied==4 and #target.spells.added==poisonBefore+1)
hit(player,target,both,'ranged',coated);assert(#applied==4 and #target.spells.added==poisonBefore+1)
-- First native hit can arrive between deferred equip and its local Ack.
player.eq[0]=nil;settle();player.eq[0]=both
global.engineHandlers.onUpdate();drain();advanceNative()
global.engineHandlers.onUpdate();drain()
localCall(player,player.localScript.engineHandlers.onUpdate);drain();advanceNative()
local r=assert(reservation(player));assert(not r.paid and player.eq[1].recordId==r.ammoId)
player.eq[1]:remove(1)
hit(player,target,both,'ranged',r.ammoId);near(both.data.enchantmentCharge,18);assert(#applied==5)
localCall(player,function()player.text('bowandarrow','bowandarrow: shoot release')end)
drain();near(both.data.enchantmentCharge,18)
-- Exact native receipt and the perk snapshot survive a current-version load.
player.eq[0]=nil;settle();player.eq[0]=both;settle();restoreAuthority()
local saved=release(player);near(both.data.enchantmentCharge,12)
restoreAuthority();hit(player,target,both,'ranged',saved);assert(#applied==6)
-- Recovery invalidates a still-unspent impact receipt; it cannot be reused.
settle();local recoveredId=release(player);near(both.data.enchantmentCharge,6)
local recovered=give(player,recoveredId,1);global.engineHandlers.onItemActive(recovered)
hit(player,target,both,'ranged',recoveredId);assert(#applied==6)
-- Self/CastOnUse bows keep their dedicated activation economy.
player.eq[0]=nil;settle();records.weapons.selfbow=copy(records.weapons.bow)
records.weapons.selfbow.id='selfbow';records.weapons.selfbow.enchant='self_en'
core.magic.enchantments.records.self_en={id='self_en',type=2,cost=10,charge=100,effects={}}
local selfBow=equip(player,'selfbow');selfBow.data.enchantmentCharge=30;settle()
assert(not reservation(player));localCall(player,function()player.text('bowandarrow','shoot release')end)
drain();near(selfBow.data.enchantmentCharge,30)
print('PASS bow release: real shared ammo/Enchanting owners, miss/Avoidance, cancel/no depletion, exact delayed paid/empty shots, NPC/perk cost, last charge, invalid moved source, poison coexistence, first-shot Ack race, current saves, recovery, Self exclusion; native gameplay UNTESTED')
]=]))
assert(xpcall(run,debug.traceback))
