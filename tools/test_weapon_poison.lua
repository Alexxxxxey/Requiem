-- Run actual LOAD/global/local adapters against engine-shaped stores/events.
local cfg=require('scripts.Requiem.balance_config').alchemyPoison
local rules=require('scripts.Requiem.weapon_poison_rules')
local catalog=require('scripts.Requiem.alchemy_mvp_effects')
local potionCatalog=require('scripts.Requiem.potion_catalog')
local records={weapons={},potions={},spells={},effects={poison={name='Poison'},paralyze={name='Paralysis'}}}
local storageTables={}
local contexts,queue,serial,clock={}, {},0,0
local current,localContext
local nativeActions={}
local protectedEntries,boundRecords={},{}
local nativeGuard={weaponDrafts=0}
local function sameFields(a,b)
 for k,v in pairs(a) do if b[k]~=v then return false end end
 for k,v in pairs(b) do if a[k]~=v then return false end end
 return true
end
local function equipped(owner,item)
 for _,held in pairs(owner.eq or {}) do if held==item then return true end end
 return false
end
-- Native stacking ignores attached Lua scripts. Unequipping or moving an ordinary
-- coated record can therefore merge it into an earlier uncoated stack.
local function restack(inv)
 for i,a in ipairs(inv.objects) do
  if a:isValid() and a.count>0 and records.weapons[a.recordId] and not equipped(inv.owner,a) then
   for j=i+1,#inv.objects do
    local b=inv.objects[j]
    if b:isValid() and b.count>0 and not equipped(inv.owner,b)
      and a.recordId==b.recordId and sameFields(a.data,b.data) and sameFields(a.owner,b.owner) then
     a.count=a.count+b.count;b.count=0;b.invalid=true
    end
   end
  end
 end
end
local function copy(t) local o={} for k,v in pairs(t) do o[k]=v end return o end
local core={magic={SPELL_TYPE={Spell=0},spells={records=records.spells},effects={records=records.effects}}}
core.isWorldPaused=function()return false end
core.l10n=function() return function(k,_) return k end end
core.sendGlobalEvent=function(name,data) queue[#queue+1]={name=name,data=data} end
core.magic.spells.createRecordDraft=function(t)
 assert(t.type==core.magic.SPELL_TYPE.Spell, 'proc must use the native Spell type')
 t._kind='spells';return t
end
-- core.magic owns the enum; the native spell-record store has no TYPE field.
setmetatable(core.magic.spells, {__index=function(_,key) error('Unknown native spells API: '..key) end})
local types={Actor={EQUIPMENT_SLOT={CarriedRight=0,Ammunition=1}},Weapon={TYPE={ShortBladeOneHand=1,MarksmanBow=9,MarksmanCrossbow=10,Arrow=12,Bolt=13,MarksmanThrown=11}},Potion={},Item={},Player={},NPC={stats={skills={}}},Creature={}}
for index,name in ipairs({'LongBladeOneHand','LongBladeTwoHand','AxeOneHand','AxeTwoHand',
 'BluntOneHand','BluntTwoClose','BluntTwoWide','SpearTwoWide'})do types.Weapon.TYPE[name]=index+1 end
-- Match native read-only enums: absent keys raise, rather than returning nil.
setmetatable(types.Weapon.TYPE, {__index=function(_,key) error('Key not found: '..key) end})
assert(rules.canCoatType(types.Weapon.TYPE.ShortBladeOneHand, types.Weapon.TYPE))
assert(rules.isLauncher(types.Weapon.TYPE.MarksmanBow, types.Weapon.TYPE))
assert(rules.isLauncher(types.Weapon.TYPE.MarksmanCrossbow, types.Weapon.TYPE))
assert(not rules.canCoatType(types.Weapon.TYPE.Arrow, types.Weapon.TYPE))
assert(not rules.canCoatType(types.Weapon.TYPE.Bolt, types.Weapon.TYPE))
assert(not rules.canCoatType(types.Weapon.TYPE.MarksmanThrown, types.Weapon.TYPE))
assert(rules.matchesAmmo(types.Weapon.TYPE.MarksmanBow, types.Weapon.TYPE.Arrow, types.Weapon.TYPE))
assert(rules.matchesAmmo(types.Weapon.TYPE.MarksmanCrossbow, types.Weapon.TYPE.Bolt, types.Weapon.TYPE))
assert(not rules.matchesAmmo(types.Weapon.TYPE.MarksmanBow, types.Weapon.TYPE.Bolt, types.Weapon.TYPE))
for _,kind in ipairs({'Weapon','Potion','Player','NPC','Creature'}) do
 types[kind].objectIsInstance=function(o) return o and o.type==types[kind] end
end
local function actor(o) return o.object or o end
types.Actor.objectIsInstance=function(o) return o and (o.type==types.Player or o.type==types.NPC or o.type==types.Creature) end
types.Actor.getEquipment=function(o) return copy(actor(o).eq) end
types.Actor.setEquipment=function(o,eq)
 local owner,requested=actor(o),copy(eq)
 nativeActions[#nativeActions+1]=function()
  local equipment={}
  for slot,item in pairs(requested) do
   if item:isValid() and item.count>0 and item.parentContainer==owner then equipment[slot]=item end
  end
  owner.eq=equipment
  restack(owner.inv)
 end
end
types.Actor.inventory=function(o) return actor(o).inv end
types.Actor.getSelectedEnchantedItem=function(o) return actor(o).selectedEnchanted end
types.Actor.setSelectedEnchantedItem=function(o,item)
 local owner=actor(o)
 nativeActions[#nativeActions+1]=function() owner.selectedEnchanted=item end
end
types.Actor.getSelectedSpell=function(o) return actor(o).selectedSpell end
types.Actor.stats={dynamic={health=function(o) return actor(o).health end}}
types.NPC.stats.skills.alchemy=function(o) return actor(o).skills.alchemy end
types.Actor.activeSpells=function(o) return actor(o).spells end
types.Actor.activeEffects=function(o) return actor(o).effects end
types.Item.itemData=function(o) return o.data end
types.Weapon.record=function(o) return records.weapons[type(o)=='string' and o or o.recordId] end
types.Weapon.records=records.weapons
types.Potion.record=function(o) return records.potions[type(o)=='string' and o or o.recordId] end
types.Potion.records=records.potions
types.Potion.createRecordDraft=function(t) t._kind='potions';return t end
types.Weapon.createRecordDraft=function(t)
 assert(t.template and records.weapons[t.template.id], 'native Weapon draft requires an existing immutable template')
 assert((t.template.mwscript or '')=='', 'a scripted original must keep its native record')
 nativeGuard.weaponDrafts=nativeGuard.weaponDrafts+1
 local r=copy(t.template);r._kind='weapons';return r
end
local stolenContext={stolenItems={}}
local ieViews,ieChecks,ieContexts={},{},{}
local function ieView(a)
 ieViews[a.id]=ieViews[a.id] or {rows={},updates=0,redraws=0}
 return ieViews[a.id]
end
-- IE caches row membership/metadata, while row.getCount reads the live object.
-- A removed count=0 row still draws an icon without a quantity badge until update.
local function captureIERows(a)
 local view=ieView(a);local rows={}
 local cache=require('scripts.Requiem.weapon_poison_cache')
 for _,o in ipairs(a.inv:getAll()) do
  local poison=cache.entry(o)
  rows[#rows+1]={item=o,id=o.id,recordId=o.recordId,getCount=function() return o.count end,weapon=o.type==types.Weapon,
   equipped=a.eq[0]==o,charges=poison and poison.charges or nil}
 end
 view.rows=rows
end
local I={InventoryExtender={getContext=function()
 if not localContext then return stolenContext end
 ieContexts[localContext.id]=ieContexts[localContext.id] or {stolenItems={}}
 return ieContexts[localContext.id]
end,
 update=function()
  assert(localContext and localContext.type==types.Player, 'IE dataset refresh must run in its player local context')
  if ieChecks[localContext.id] then ieChecks[localContext.id]() end
  captureIERows(localContext)
  ieView(localContext).updates=ieView(localContext).updates+1
 end,
 refresh=function()
  assert(localContext, 'IE redraw must run in local context')
  ieView(localContext).redraws=ieView(localContext).redraws+1 -- redraw reuses stale rows
 end},ItemUsage={addHandlerForType=function(_,handler) Iuse=handler end}}
I.Combat={addOnHitHandler=function() error('poison observation must follow the shared Avoidance owner') end}
I.AnimationController={addTextKeyHandler=function(_,fn) current.text=fn end}
local messages={}
local world={activeActors={}}
world.isWorldPaused=function() return false end
world.getSimulationTime=function() return clock end
world.createRecord=function(draft)
 serial=serial+1;local r=copy(draft);r.id='Generated:'..serial
 records[r._kind][r.id]=r;return r
end
local function newObject(recordId,count,kind)
 serial=serial+1
 local o={id='object:'..serial,recordId=recordId,count=count or 1,type=types[kind],data={},owner={},scripts={}}
 function o:isValid() return not self.invalid end
 function o:remove(n)
  self.count=math.max(0,self.count-(n or self.count))
  if self.count==0 and self.parentContainer and self.parentContainer.eq then
   local owner=self.parentContainer
   nativeActions[#nativeActions+1]=function()
    for slot,obj in pairs(owner.eq) do if obj==self then owner.eq[slot]=nil end end
   end -- native quantity subtraction is immediate; equipped-slot cleanup is queued
  end
 end
 function o:split(n) self.count=self.count-n;local r=newObject(self.recordId,n,kind);r.data=copy(self.data);r.owner=copy(self.owner);return r end
 function o:moveInto(inv)
  local count=self.count
  assert(count>0)
  self.count=0;self.invalid=true -- Native move invalidates the source immediately.
  if self.parentContainer and self.parentContainer.eq then
   for slot,obj in pairs(self.parentContainer.eq) do if obj==self then self.parentContainer.eq[slot]=nil end end
  end
  nativeActions[#nativeActions+1]=function()
   local moved=newObject(self.recordId,count,kind)
   moved.data=copy(self.data);moved.owner={};moved.scripts=copy(self.scripts) -- native moveInto clears ownership
   moved.parentContainer=inv.owner;inv.objects[#inv.objects+1]=moved
   self.destination=moved
   restack(inv)
   if not moved:isValid() then self.destination=assert(inv:find(self.recordId)) end
  end
 end
 function o:hasScript(path) return self.scripts[path]~=nil end
 function o:addScript(path,init) self.scripts[path]=init end
 function o:removeScript(path) self.scripts[path]=nil end
 function o:sendEvent(name,data) queue[#queue+1]={dest=self,name=name,data=data} end
 return o
end
world.createObject=function(id,count)
 return newObject(id,count,records.weapons[id] and 'Weapon' or 'Potion')
end
package.preload['scripts.Requiem.equipment_stats']=function() return {getEntry=function(o)
 return protectedEntries[type(o)=='string' and o or o.recordId]
end} end
package.preload['scripts.Requiem.bound_equipment']=function() return {weaponState=function(o)
 return boundRecords[type(o)=='string' and o or o.recordId]
end} end
package.preload['openmw.core']=function() return core end
package.preload['openmw.world']=function() return world end
package.preload['openmw.types']=function() return types end
package.preload['openmw.interfaces']=function() return I end
package.preload['openmw.storage']=function() return {globalSection=function(name)
 storageTables[name]=storageTables[name] or {}
 return {set=function(_,k,v) storageTables[name][k]=v end,getCopy=function(_,k) return storageTables[name][k] end}
end} end
package.preload['openmw.ui']=function() return {showMessage=function(s) messages[#messages+1]=s end} end
package.preload['scripts.Requiem.debug_log']=function() return {enabled=function() return false end,print=print} end
package.preload['openmw.content']=function() return {magicEffects={records=records.effects},
 spells={records=records.spells,TYPE={Spell=0}},potions={records=records.potions},RANGE={Self=0,Touch=1}} end
dofile('scripts/Requiem/alchemy_poison_content.lua')
dofile('scripts/Requiem/potion_catalog_content.lua').engineHandlers.onContentFilesLoaded()
for _,key in ipairs({'damageHealth','lingeringDamageHealth','paralysis'}) do
 for _,tier in ipairs(potionCatalog.tierOrder) do
  local rec=records.potions[potionCatalog.recordId(key,tier)]
  assert(rec and rules.bottle(rec))
  assert(records.effects[rec.effects[1].id].harmful==false)
 end
end
assert(catalog.isCraftable('paralysis','poison') and not catalog.isCraftable('paralysis','potion'))
assert(catalog.isCraftable('restoreHealth','potion') and not catalog.isCraftable('restoreHealth','poison'))
local function newActor(kind)
 local a=newObject(kind,1,kind);a.object=a;a.eq={};a.health={current=500}
 a.skills={alchemy={base=0,modified=0,modifier=0}}
 a.inv={owner=a,objects={}}
 function a.inv:getAll(kind)
  local out={}
  for _,o in ipairs(self.objects) do if o:isValid() and o.count>0 and (not kind or o.type==kind) then out[#out+1]=o end end
  return out
 end
 function a.inv:find(id) for _,o in ipairs(self.objects) do if o.count>0 and o.recordId==id then return o end end end
 function a.inv:countOf(id) local n=0 for _,o in ipairs(self.objects) do if o.recordId==id then n=n+o.count end end return n end
 a.values={resistpoison=0,weaknesstopoison=0,paralyze=4}
 a.effects={getEffect=function(_,id) return {magnitude=a.values[id] or 0} end,modify=function(_,delta,id)
  assert(id~='paralyze','poison knockout must not write native Paralyze');a.values[id]=(a.values[id] or 0)+delta
 end}
 a.poisonLeases={}
 a.knockout={has=function(key)return a.poisonLeases[key]==true end,
  begin=function(key)a.poisonLeases[key]=true;return true end,
  releaseOthers=function(prefix,keep)
   for key in pairs(a.poisonLeases)do if key:sub(1,#prefix)==prefix and key~=keep then a.poisonLeases[key]=nil end end
   return true
  end}
 a.spells=setmetatable({},{__index={added={}}})
 local spellMethods=getmetatable(a.spells).__index
 function spellMethods:add(opts)
  self.added[#self.added+1]=opts
  assert(opts.stackable==true,'each delivered coating dose must remain independent')
  assert(opts.ignoreResistances==false and opts.ignoreSpellAbsorption and opts.ignoreReflect)
  local record=records.spells[opts.id]
  serial=serial+1
  local receipt={id=opts.id,caster=opts.caster,activeSpellId='native-poison:'..serial,effects={}}
  for _,e in ipairs(record.effects) do
   receipt.effects[#receipt.effects+1]={id=e.id,duration=e.duration,durationLeft=e.duration,
    magnitudeThisFrame=e.magnitudeMin}
   if e.id=='poison' then
    a.health.current=a.health.current-e.magnitudeMin*e.duration*math.max(0,1-(a.values.resistpoison-a.values.weaknesstopoison)/100)
   else a.values[e.id]=1 end
  end
  self[#self+1]=receipt
 end
 function spellMethods:remove(_) end
 current=a;package.loaded['openmw.self']=a
 a.localScript=dofile('scripts/Requiem/weapon_poison_actor.lua')
 assert(a.localScript.interfaceName=='RequiemWeaponPoisonHit' and a.localScript.interface.observeHit)
 a.paralysis=dofile('scripts/Requiem/alchemy_poison_actor.lua')
 function a.poisonUpdate()
  I.Combat.requiemNativeKnockout=a.knockout
  a.paralysis.engineHandlers.onUpdate()
 end
 world.activeActors[#world.activeActors+1]=a
 return a
end
local player,target,npc=newActor('Player'),newActor('NPC'),newActor('NPC')
records.weapons.sword={id='sword',type=1,name='Sword',health=100,value=10,weight=5}
records.weapons.bow={id='bow',type=9,name='Bow',health=100}
records.weapons.crossbow={id='crossbow',type=10,name='Crossbow',health=100}
records.weapons.arrow={id='arrow',type=12,name='Arrow',chopMin=1,chopMax=10,model='arrow.nif',value=5}
records.weapons.bolt={id='bolt',type=13,name='Bolt',chopMin=2,chopMax=14,model='bolt.nif',value=7}
local function advanceNative()
 local actions=nativeActions;nativeActions={}
 for _,action in ipairs(actions) do action() end
end
local function give(a,id,n)
 local o=world.createObject(id,n);o:moveInto(a.inv);advanceNative()
 return assert(o.destination)
end
local function equip(a,id) local o=give(a,id,1);a.eq[0]=o;return o end
local function bottle(a,key) return give(a,potionCatalog.recordId(key or 'damageHealth','bargain'),1) end
local global=dofile('scripts/Requiem/weapon_poison_global.lua')
local function localCall(a,fn,data)
 local before=localContext;localContext=a
 local ok,result=pcall(fn,data);localContext=before
 assert(ok,result);return result
end
local function drain()
 local limit=0
 while #queue>0 do
  limit=limit+1;assert(limit<1000,'event loop')
  local event=table.remove(queue,1)
  local handler=event.dest and event.dest.localScript and event.dest.localScript.eventHandlers[event.name] or not event.dest and global.eventHandlers[event.name]
  if handler then
   if event.dest then localCall(event.dest,handler,event.data) else handler(event.data) end
  end
 end
end
local function tick()
 drain();clock=clock+.05;global.engineHandlers.onUpdate();drain()
 for _,a in ipairs(world.activeActors) do localCall(a,a.localScript.engineHandlers.onUpdate) end
 drain();advanceNative();drain()
end
local function settle() for _=1,5 do tick() end end
local cache=require('scripts.Requiem.weapon_poison_cache')
local function use(a,b) assert(Iuse(b,a)==false);drain();settle() end
local function hit(a,v,w,source,ammo,successful)
 v.localScript.interface.observeHit({attacker=a,weapon=w,sourceType=source or 'melee',ammo=ammo,successful=successful~=false,damage={health=10}});drain()
end
-- A normalization carrier belongs to its quantity transaction. Native soul IDs
-- are case-insensitive; even the valid count=0 last-unit callback must not coat
-- or enqueue the usual quick-key refund, which would create another bottle.
storageTables.RequiemPotionNormalization={markerId='Generated:NormalizationMarker'}
local provisional=bottle(player)
provisional.data.soul='generated:normalizationmarker'
local priorMessages,priorQueue=#messages,#queue
assert(Iuse(provisional,player)==false and provisional.count==1)
assert(#messages==priorMessages and #queue==priorQueue)
provisional:remove(1)
assert(provisional:isValid() and provisional.count==0)
player.localScript.engineHandlers.onConsume(provisional)
assert(#messages==priorMessages and #queue==priorQueue)
storageTables.RequiemPotionNormalization.markerId=nil
-- Invalid use retains the bank, including a quick key which already consumed it.
local b=bottle(player);use(player,b);assert(b.count==1 and #messages==1)
b:remove(1);player.localScript.engineHandlers.onConsume(b);drain();advanceNative();assert(player.inv:countOf(b.recordId)==1)
local sword=equip(player,'sword');b=bottle(player);use(player,b);sword=assert(player.eq[0]);assert(b.count==0 and cache.entry(sword).charges==1)
local second=bottle(player,'paralysis');use(player,second);assert(second.count==1)
hit(player,target,sword,'magic');hit(player,target,sword,'melee',nil,false);assert(cache.entry(sword).charges==1)
local before=target.health.current;target.values.resistpoison=50
hit(player,target,sword);assert(target.health.current==before-2.5 and not cache.entry(sword))
use(player,second);assert(cache.entry(sword).keys[1]=='paralysis')
hit(player,target,sword);target.poisonUpdate();assert(target.values.paralyze==4 and next(target.poisonLeases)==nil)
target.values.resistpoison=49.99;target.poisonUpdate()
local poisonLease=target.paralysis.engineHandlers.onSave().leaseKey
assert(poisonLease and poisonLease:sub(1,17)=='poison-paralysis:' and target.poisonLeases[poisonLease]
 and target.values.paralyze==4)
-- Current save/load: global charges are authoritative over copied item token registrations.
b=bottle(player);use(player,b)
local saved=global.engineHandlers.onSave();global=dofile('scripts/Requiem/weapon_poison_global.lua');global.engineHandlers.onLoad(saved);drain()
assert(cache.entry(sword).charges==1)
local token=saved.items[sword.id]
local originalHandle=sword
sword:moveInto(npc.inv);advanceNative()
local copied=assert(originalHandle.destination);npc.eq[0]=copied
assert(copied.id~=originalHandle.id and cache.entry(copied) and cache.entry(copied).charges==1,
 'generated record fallback must survive a native transfer before its item script registers')
global.eventHandlers.RequiemPoisonItemRegistered({item=copied,token=token})
hit(npc,target,copied);assert(not cache.entry(copied))
sword=equip(player,'sword')
-- Multi-charge configuration captured at coating time; later config changes do not refill it.
cfg.chargesPerApplication=3
assert(global.interface.coatExistingWeapon(copied,potionCatalog.recordId('lingeringDamageHealth','bargain')))
cfg.chargesPerApplication=1
settle();copied=assert(npc.eq[0])
assert(cache.entry(copied).charges==3)
local doseStart=#target.spells
hit(npc,target,copied);assert(cache.entry(copied).charges==2)
hit(npc,target,copied);assert(cache.entry(copied).charges==1)
hit(npc,target,copied);assert(not cache.entry(copied))
assert(#target.spells==doseStart+3,'three hits must deliver three coating doses')
for i=doseStart+1,doseStart+3 do
 local dose=target.spells[i]
 assert(dose.id==target.spells[doseStart+1].id and dose.caster==npc)
 assert(dose.effects[1].durationLeft==5 and dose.effects[1].magnitudeThisFrame==1)
 if i>doseStart+1 then assert(dose.activeSpellId~=target.spells[i-1].activeSpellId)end
end
-- Bow miss: native release plus actual removal consumes exactly one charge.
local bow=equip(player,'bow');give(player,'arrow',10);player.eq[1]=player.inv:find('arrow')
b=bottle(player);use(player,b);bow=assert(player.eq[0]);drain();assert(player.eq[1].recordId~='arrow')
local ammo=player.eq[1];local ammoId=ammo.recordId
assert(types.Weapon.record(ammo).chopMax==10 and types.Weapon.record(ammo).model=='arrow.nif')
player.text('bowandarrow','bowandarrow: shoot release');drain();assert(cache.entry(bow).charges==1) -- no shot yet
ammo:remove(1);tick();assert(not cache.entry(bow));assert(player.inv:countOf('arrow')==9)
-- A normal later arrow does not inherit the missed poisoned arrow's payload.
before=#target.spells.added;hit(player,target,bow,'ranged','arrow');assert(#target.spells.added==before)
-- Recoat while first arrow is in flight. The old projectile remains its own poison.
b=bottle(player,'paralysis');use(player,b);local newAmmo=player.eq[1]
local savedFlight=global.engineHandlers.onSave()
global=dofile('scripts/Requiem/weapon_poison_global.lua');global.engineHandlers.onLoad(savedFlight);drain()
hit(player,target,bow,'ranged',ammoId);assert(#target.spells.added==before+1 and cache.entry(bow).keys[1]=='paralysis')
hit(player,target,bow,'ranged',ammoId);assert(#target.spells.added==before+1)
-- Cancel bow preparation by switching weapons: neither poison nor ammo is spent.
player.eq[0]=sword;tick();assert(cache.entry(bow).charges==1 and newAmmo.count==0)
assert(player.inv:countOf('arrow')==9)
-- A cancellation saved before native movement must still remove the later destination.
local function reservation(a) return global.engineHandlers.onSave().reservations[a.id] end
local function reloadAuthority()
 local state=global.engineHandlers.onSave()
 global=dofile('scripts/Requiem/weapon_poison_global.lua');global.engineHandlers.onLoad(state);drain()
end
local function prepareBow()
 player.eq[0]=bow;player.eq[1]=player.inv:find('arrow')
 global.engineHandlers.onUpdate();drain()
 return assert(reservation(player))
end
local pendingMove=prepareBow();local canceledId=pendingMove.ammoId
assert(not pendingMove.paid and pendingMove.carrier==nil and player.inv:countOf(canceledId)==0)
player.eq[0]=sword;global.engineHandlers.onUpdate();drain()
assert(reservation(player).canceled and player.inv:countOf('arrow')==9)
reloadAuthority();tick();tick()
assert(not reservation(player) and player.inv:countOf(canceledId)==0)
assert(player.inv:countOf('arrow')==9 and cache.entry(bow).charges==1)
-- Save before inventory arrival, then again after native equip but before the global Ack.
local pendingLoad=prepareBow();local loadedId=pendingLoad.ammoId
reloadAuthority()
current=player;package.loaded['openmw.self']=player
player.localScript=dofile('scripts/Requiem/weapon_poison_actor.lua')
reloadAuthority();tick()
assert(player.inv:countOf(loadedId)==1 and player.eq[1].recordId=='arrow')
assert(not reservation(player).paid and player.inv:countOf('arrow')==9)
tick() -- native equipment action completes; payment must wait for local confirmation
assert(player.eq[1].recordId==loadedId and not reservation(player).paid)
assert(player.inv:countOf('arrow')==9, 'source ammo cannot be spent before equipment confirmation')
reloadAuthority();tick()
assert(reservation(player).paid and reservation(player).carrier==player.eq[1])
assert(player.inv:countOf('arrow')==8)
player.eq[0]=sword;tick()
assert(not reservation(player) and player.inv:countOf(loadedId)==0)
assert(player.inv:countOf('arrow')==9 and cache.entry(bow).charges==1)
-- Switching during the queued equipment action cannot leave or equip an orphan carrier.
local pendingEquip=prepareBow();local equipId=pendingEquip.ammoId
advanceNative();player.localScript.engineHandlers.onUpdate();drain()
assert(player.eq[1].recordId=='arrow' and #nativeActions>0)
player.eq[0]=sword;global.engineHandlers.onUpdate();drain()
player.localScript.engineHandlers.onUpdate();drain();advanceNative()
assert(not reservation(player) and player.eq[0]==sword and player.eq[1].recordId=='arrow')
assert(player.inv:countOf(equipId)==0 and player.inv:countOf('arrow')==9)
-- Native equipment refusal times out without consuming a source arrow or coating.
local refused=prepareBow();local refusedId=refused.ammoId
advanceNative();player.localScript.engineHandlers.onUpdate();drain()
nativeActions={} -- simulate the engine refusing the queued ammunition change
clock=clock+cfg.ammoArmTimeoutSeconds+.01;global.engineHandlers.onUpdate();drain()
player.localScript.engineHandlers.onUpdate();drain();advanceNative()
assert(player.inv:countOf(refusedId)==0) -- the held coated bow may start a fresh retry
assert(player.inv:countOf('arrow')==9 and cache.entry(bow).charges==1)
player.eq[0]=sword;tick();tick();assert(not reservation(player))
-- A native first shot before the next local equip Ack still pays and launches once.
local immediate=prepareBow();local immediateId=immediate.ammoId
advanceNative();global.engineHandlers.onUpdate();drain()
player.localScript.engineHandlers.onUpdate();drain();advanceNative()
assert(player.eq[1].recordId==immediateId and not reservation(player).paid)
reloadAuthority() -- current save also preserves an equip-confirmation race
ammo=player.eq[1];ammo:remove(1)
before=#target.spells.added
hit(player,target,bow,'ranged',immediateId) -- target callback can precede attacker release/Ack
player.text('bowandarrow','bowandarrow: shoot release');drain()
assert(not cache.entry(bow) and not reservation(player) and player.inv:countOf('arrow')==8)
hit(player,target,bow,'ranged',immediateId)
assert(#target.spells.added==before+1, 'first-shot contact confirmation must apply only once')
player.localScript.engineHandlers.onUpdate();drain();advanceNative()
-- Release-first also works for an early shot into empty space, followed by a delayed hit.
assert(global.interface.coatExistingWeapon(bow,potionCatalog.recordId('damageHealth','bargain')))
local firstRelease=prepareBow();local firstReleaseId=firstRelease.ammoId
advanceNative();global.engineHandlers.onUpdate();drain()
player.localScript.engineHandlers.onUpdate();drain();advanceNative()
assert(player.eq[1].recordId==firstReleaseId and not reservation(player).paid)
player.eq[1]:remove(1);player.text('bowandarrow','bowandarrow: shoot release');drain()
assert(not cache.entry(bow) and not reservation(player) and player.inv:countOf('arrow')==7)
before=#target.spells.added
hit(player,target,bow,'ranged',firstReleaseId);hit(player,target,bow,'ranged',firstReleaseId)
assert(#target.spells.added==before+1, 'early release must retain one exact delayed payload')
player.localScript.engineHandlers.onUpdate();drain();advanceNative()
player.eq[0]=sword
-- NPC crossbow + multiple coatings: any release spends a charge, hit uses exact bolt.
local crossbow=equip(npc,'crossbow');npc.eq[1]=give(npc,'bolt',3)
assert(global.interface.coatExistingWeapon(crossbow,potionCatalog.recordId('damageHealth','bargain')))
settle();crossbow=assert(npc.eq[0]);ammo=npc.eq[1];ammoId=ammo.recordId;ammo:remove(1)
npc.text('crossbow','crossbow: shoot release');tick();assert(not cache.entry(crossbow))
before=target.health.current;target.values.resistpoison=100
hit(npc,target,crossbow,'ranged',ammoId);assert(target.health.current==before)
-- Recovery ends a shot lease; the recovered carrier record can never reapply its old poison.
local recovered=give(player,ammoId,1)
global.engineHandlers.onItemActive(recovered)
before=#target.spells.added
hit(npc,target,crossbow,'ranged',ammoId)
assert(#target.spells.added==before)
-- Item token script persists identity but never writes/refreshes charges.
local itemScriptPath='scripts/Requiem/weapon_poison_item.lua'
package.loaded['openmw.self']={object=copied}
local itemAdapter=dofile(itemScriptPath)
itemAdapter.engineHandlers.onInit({token=token})
local itemSave=itemAdapter.engineHandlers.onSave()
assert(itemSave.token==token and itemSave.charges==nil)
itemAdapter.engineHandlers.onLoad(itemSave);drain()
assert(not cache.entry(copied))
-- Exercise the actual IE patch with existing normal rows and a reused tooltip.
local handle=assert(io.open('scripts/Requiem/inventory_extender_integration.lua','r'))
local src=handle:read('*a');handle:close()
local body=assert(src:match('(local function patchWeaponPoisonTooltip.-)\nlocal function ensureArmorTooltipIntegration'))
local patch=assert(loadstring(body..'\nreturn patchWeaponPoisonTooltip'))
local env={types=types,require=require,ipairs=ipairs,table=table,ui={content=function(rows) return rows end},
    asLayout=function(row) return row.layout or row end,tooltipInner=function(layout) return layout.content.padding.content.tooltip.content end,
    l10n=function(key,params) if not params then return key end return params.effects..'|'..params.charges end,
    appendTooltipIconLine=function(inner,name,text) inner[#inner+1]={name=name,props={text=text}} end}
setfenv(patch,env);local patchTooltip=patch()
npc.eq[0]=copied
assert(global.interface.coatExistingWeapon(copied,potionCatalog.recordId('paralysis','bargain')))
settle();copied=assert(npc.eq[0])
local damage={name='damage',props={text='unchanged'}}
local speed={layout={name='speed',props={text='Speed'}}}
local capacity={name='enchantCapacity',props={text='Enchantment capacity'}}
local value={name='value',props={text='Value'}}
local layout={content={padding={content={tooltip={content={damage,speed,capacity,value}}}}}}
patchTooltip(copied,layout)
local rows=layout.content.padding.content.tooltip.content
assert(#rows==5 and rows[1]==damage and rows[2]==speed and rows[4]==capacity and rows[5]==value)
assert(rows[3].name=='requiemWeaponPoison' and rows[3].props.text:find('1',1,true))
patchTooltip(copied,layout)
rows=layout.content.padding.content.tooltip.content
assert(#rows==5 and rows[3].name=='requiemWeaponPoison', 'reused tooltip has one poison row at the requested position')
-- IE can hide capacity; a wrapper's speed row remains the insertion anchor.
local noCapacity={content={padding={content={tooltip={content={damage,speed,value}}}}}}
patchTooltip(copied,noCapacity)
assert(noCapacity.content.padding.content.tooltip.content[3].name=='requiemWeaponPoison')
assert(noCapacity.content.padding.content.tooltip.content[4]==value)
local noSpeed={content={padding={content={tooltip={content={damage,capacity,value}}}}}}
patchTooltip(copied,noSpeed)
assert(noSpeed.content.padding.content.tooltip.content[2].name=='requiemWeaponPoison')
assert(noSpeed.content.padding.content.tooltip.content[3]==capacity)
local noAnchors={content={padding={content={tooltip={content={damage,value}}}}}}
patchTooltip(copied,noAnchors)
assert(noAnchors.content.padding.content.tooltip.content[3].name=='requiemWeaponPoison')
hit(npc,target,copied);patchTooltip(copied,layout)
rows=layout.content.padding.content.tooltip.content
assert(#rows==4 and rows[1]==damage and rows[2]==speed and rows[3]==capacity and rows[4]==value)
assert(rows[1].props.text=='unchanged')
-- Mixed ingredient recipes can retain both beneficial and adverse effects.
do
local groups=require('scripts.Requiem.potion_balance_rules').ingredientGroups
local ids={'ingred_kwama_cuttle_01','ingred_roobrush_01'}
local complete=groups(ids,100);assert(#complete>0)
local positive,negative=false,false
for _,g in ipairs(complete) do
    if catalog.isPoison(g.key) then negative=true else positive=true end
end
assert(positive and negative and catalog.resultKind(complete)=='potion')
end
-- Check the native-shaped mock reproduces the reported collision: Lua scripts do
-- not distinguish two otherwise identical inventory weapons during restacking.
local collisionActor=newActor('NPC')
local collisionStack=give(collisionActor,'sword',2);collisionActor.eq[0]=collisionStack
local collisionWeapon=give(collisionActor,'sword',1)
collisionWeapon:addScript(itemScriptPath,{token='collision-proof'})
collisionActor.eq[0]=collisionWeapon
types.Actor.setEquipment(collisionActor,{});advanceNative()
assert(collisionStack.count==3 and not collisionWeapon:isValid(), 'Lua script attachment alone cannot prevent native stacking')
-- The reported case uses pristine, identical copies: their condition and charge
-- must provide no accidental distinction against native stack merging.
local pristinePlayer=newActor('Player')
local pristineStack=give(pristinePlayer,'sword',3);pristineStack.data.condition=100
pristinePlayer.eq[0]=pristineStack
local pristineBottle=bottle(pristinePlayer);use(pristinePlayer,pristineBottle)
local pristine=assert(pristinePlayer.eq[0])
assert(pristine.data.condition==100 and pristineStack.data.condition==100)
assert(pristine.count==1 and pristineStack.count==2 and pristine.recordId~='sword')
types.Actor.setEquipment(pristinePlayer,{});advanceNative();settle()
assert(pristine:isValid() and pristine.count==1 and pristineStack.count==2 and cache.entry(pristine),
    'pristine poisoned copy must survive unequipping beside its two pristine duplicates')
types.Actor.setEquipment(pristinePlayer,{[0]=pristine});advanceNative()
assert(pristinePlayer.eq[0]==pristine and cache.entry(pristine).charges==1)
-- Stack regression uses native restacking, which deliberately ignores Lua identity.
local stackPlayer=newActor('Player')
ieContexts[stackPlayer.id]=stolenContext
local stack=give(stackPlayer,'sword',3);stackPlayer.eq[0]=stack
stack.data.condition=37;stack.data.enchantmentCharge=12.5
stack.owner={recordId='victim',factionId='mages guild',factionRank=2}
stackPlayer.selectedEnchanted=stack
stolenContext.stolenItems.sword={victim=3}
local function weaponCount(a)
 local n=0
 for _,o in ipairs(a.inv:getAll(types.Weapon)) do n=n+o.count end
 return n
end
-- IE may observe the temporary carrier while the original equipped sword is
-- still present. Its cached three-item dataset must become two without closing.
local function displayedWeapons(a)
 local icons,coated,held,liveQuantity=0,0,0,0
 for _,row in ipairs(ieView(a).rows) do
  if row.weapon then
   local count=row.getCount()
   local apparentCount=math.max(1,count) -- count <= 1 has an icon with no badge
   icons=icons+apparentCount;liveQuantity=liveQuantity+count
   if row.charges then coated=coated+apparentCount end
   if row.equipped then held=held+apparentCount end
  end
 end
 return icons,coated,held,liveQuantity
end
local quantityPlayer=newActor('Player')
local quantitySource=equip(quantityPlayer,'sword')
local quantityOther=give(quantityPlayer,'sword',1)
local quantityBottle=bottle(quantityPlayer)
assert(quantitySource~=quantityOther and quantitySource.count==1 and quantityOther.count==1)
captureIERows(quantityPlayer);assert(displayedWeapons(quantityPlayer)==2)
local quantityUpdates=ieView(quantityPlayer).updates
assert(Iuse(quantityBottle,quantityPlayer)==false);drain();advanceNative()
local quantityRequest=assert(global.engineHandlers.onSave().pendingCoatings[quantityPlayer.id])
local quantityCarrier=assert(quantityPlayer.inv:find(quantityRequest.recordId))
assert(weaponCount(quantityPlayer)==3)
captureIERows(quantityPlayer);assert(displayedWeapons(quantityPlayer)==3)
global.engineHandlers.onUpdate();drain()
assert(quantitySource.count==0 and quantityBottle.count==0 and weaponCount(quantityPlayer)==2)
assert(quantityPlayer.eq[0]==quantitySource, 'source quantity changes before queued native equipment cleanup')
local ghostIcons,_,_,liveRowQuantity=displayedWeapons(quantityPlayer)
assert(ghostIcons==3 and liveRowQuantity==2,
 'IE reads live count=0, but keeps the removed source icon until rebuilding row membership')
ieChecks[quantityPlayer.id]=function()
 assert(quantitySource.count==0 and quantityPlayer.eq[0]==quantityCarrier,
  'final IE rebuild must await source removal and confirmed native weapon equipment')
 assert(quantityCarrier.count==1 and cache.entry(quantityCarrier).charges==1)
end
localCall(quantityPlayer,quantityPlayer.localScript.engineHandlers.onUpdate);drain()
assert(ieView(quantityPlayer).updates==quantityUpdates and displayedWeapons(quantityPlayer)==3,
 'IE must not capture the interim unconfirmed equipment state')
assert(quantityPlayer.eq[0]==quantitySource, 'local replacement waits through queued equipment cleanup')
advanceNative()
localCall(quantityPlayer,quantityPlayer.localScript.engineHandlers.onUpdate);drain()
local total,coated,held=displayedWeapons(quantityPlayer)
assert(total==2 and coated==1 and held==1 and weaponCount(quantityPlayer)==2,
 'open IE inventory must show exactly one equipped coated sword plus one uncoated sword')
assert(quantityOther.count==1 and not cache.entry(quantityOther))
assert(ieView(quantityPlayer).updates==quantityUpdates+1)
settle();assert(ieView(quantityPlayer).updates==quantityUpdates+1, 'finished replacement refreshes IE once')
ieChecks[quantityPlayer.id]=nil
-- Cancel an arrived clone after IE cached it. The source and bottle are retained,
-- and the removed temporary row disappears during the following local update.
local canceledUIPlayer=newActor('Player')
local canceledUISource=equip(canceledUIPlayer,'sword')
give(canceledUIPlayer,'sword',1)
local canceledUIBottle=bottle(canceledUIPlayer)
assert(Iuse(canceledUIBottle,canceledUIPlayer)==false);drain();advanceNative()
local canceledUIRecord=assert(global.engineHandlers.onSave().pendingCoatings[canceledUIPlayer.id]).recordId
captureIERows(canceledUIPlayer);assert(displayedWeapons(canceledUIPlayer)==3)
local canceledUIUpdates=ieView(canceledUIPlayer).updates
canceledUIPlayer.eq[0]=nil;global.engineHandlers.onUpdate();drain()
assert(weaponCount(canceledUIPlayer)==2 and canceledUIPlayer.inv:countOf(canceledUIRecord)==0)
assert(displayedWeapons(canceledUIPlayer)==3 and canceledUIBottle.count==1)
local dirtySave=localCall(canceledUIPlayer,canceledUIPlayer.localScript.engineHandlers.onSave)
assert(dirtySave.inventoryDirty==true, 'current local save retains a pending IE dataset rebuild')
current=canceledUIPlayer;package.loaded['openmw.self']=canceledUIPlayer
canceledUIPlayer.localScript=dofile('scripts/Requiem/weapon_poison_actor.lua')
localCall(canceledUIPlayer,canceledUIPlayer.localScript.engineHandlers.onLoad,dirtySave)
canceledUIPlayer:sendEvent('RequiemPoisonInventoryChanged',{})
canceledUIPlayer:sendEvent('RequiemPoisonInventoryChanged',{})
drain() -- repeated notifications coalesce with the saved dirty flag
localCall(canceledUIPlayer,canceledUIPlayer.localScript.engineHandlers.onUpdate);drain()
assert(displayedWeapons(canceledUIPlayer)==2 and canceledUISource.count==1 and canceledUIBottle.count==1,
 'canceled clone row must disappear from open IE without consuming its source or bottle')
assert(ieView(canceledUIPlayer).updates==canceledUIUpdates+1)
settle();assert(ieView(canceledUIPlayer).updates==canceledUIUpdates+1)
-- The same UI correction follows a canceled carrier that arrives after the lock
-- was released. Native removal still leaves stale rows until explicit IE.update.
local lateUIPlayer=newActor('Player');local lateUISource=equip(lateUIPlayer,'sword')
give(lateUIPlayer,'sword',1);local lateUIBottle=bottle(lateUIPlayer)
assert(Iuse(lateUIBottle,lateUIPlayer)==false);drain()
lateUIPlayer.eq[0]=nil;global.engineHandlers.onUpdate();drain()
localCall(lateUIPlayer,lateUIPlayer.localScript.engineHandlers.onUpdate);drain()
advanceNative();captureIERows(lateUIPlayer);assert(displayedWeapons(lateUIPlayer)==3)
local lateUIUpdates=ieView(lateUIPlayer).updates
global.engineHandlers.onUpdate();drain()
assert(weaponCount(lateUIPlayer)==2 and displayedWeapons(lateUIPlayer)==3)
localCall(lateUIPlayer,lateUIPlayer.localScript.engineHandlers.onUpdate);drain()
assert(displayedWeapons(lateUIPlayer)==2 and lateUIPlayer.inv:countOf('sword')==2 and lateUIBottle.count==1)
assert(ieView(lateUIPlayer).updates==lateUIUpdates+1)
settle();assert(ieView(lateUIPlayer).updates==lateUIUpdates+1)
-- A committed replacement still refreshes IE if the player deliberately selects
-- another weapon before its local event is delivered; it never overwrites choice.
local choicePlayer=newActor('Player');local choiceSource=equip(choicePlayer,'sword')
local chosenWeapon=give(choicePlayer,'bow',1);local choiceBottle=bottle(choicePlayer)
assert(Iuse(choiceBottle,choicePlayer)==false);drain();advanceNative()
local choiceRecord=assert(global.engineHandlers.onSave().pendingCoatings[choicePlayer.id]).recordId
local choiceCarrier=assert(choicePlayer.inv:find(choiceRecord))
captureIERows(choicePlayer);assert(displayedWeapons(choicePlayer)==3)
local choiceUpdates=ieView(choicePlayer).updates
global.engineHandlers.onUpdate() -- commit, with replacement event still queued
choicePlayer.eq[0]=chosenWeapon;drain()
localCall(choicePlayer,choicePlayer.localScript.engineHandlers.onUpdate);drain();advanceNative()
assert(choicePlayer.eq[0]==chosenWeapon and choiceSource.count==0 and choiceBottle.count==0)
assert(weaponCount(choicePlayer)==2 and displayedWeapons(choicePlayer)==2)
assert(cache.entry(choiceCarrier).charges==1 and not cache.entry(chosenWeapon))
assert(ieView(choicePlayer).updates==choiceUpdates+1)
settle();assert(choicePlayer.eq[0]==chosenWeapon and ieView(choicePlayer).updates==choiceUpdates+1)
local draftsBefore=nativeGuard.weaponDrafts
cfg.chargesPerApplication=3
local stackBottle=bottle(stackPlayer,'damageHealth');use(stackPlayer,stackBottle)
cfg.chargesPerApplication=1
local first=assert(stackPlayer.eq[0]);local firstRecord=first.recordId
assert(first~=stack and firstRecord~='sword' and first.count==1)
assert(stack.count==2 and stackBottle.count==0 and weaponCount(stackPlayer)==3)
assert(cache.entry(first).charges==3 and not cache.entry(stack))
assert(first.data.condition==37 and first.data.enchantmentCharge==12.5)
assert(first.owner.recordId=='victim' and first.owner.factionId=='mages guild' and first.owner.factionRank==2)
assert(types.Weapon.record(first).health==100 and types.Weapon.record(first).name=='Sword')
assert(stackPlayer.selectedEnchanted==first, 'selected enchantment must follow the actual replacement')
assert(stolenContext.stolenItems.sword.victim==2 and stolenContext.stolenItems[firstRecord].victim==1,
 'IE stolen quantity follows exactly the cloned weapon, without adding another theft')
assert(nativeGuard.weaponDrafts==draftsBefore+1)
types.Actor.setEquipment(stackPlayer,{});advanceNative();settle()
assert(first:isValid() and first.count==1 and stack.count==2 and weaponCount(stackPlayer)==3)
assert(cache.entry(first).charges==3, 'unequipping into several identical uncoated weapons cannot erase poison')
types.Actor.setEquipment(stackPlayer,{[0]=first});advanceNative()
hit(stackPlayer,target,first);assert(cache.entry(first).charges==2)
-- A second identical sword carries a different poison independently.
types.Actor.setEquipment(stackPlayer,{[0]=stack});advanceNative()
local otherBottle=bottle(stackPlayer,'paralysis');use(stackPlayer,otherBottle)
local secondWeapon=assert(stackPlayer.eq[0]);local secondRecord=secondWeapon.recordId
assert(secondRecord~='sword' and secondRecord~=firstRecord and stack.count==1)
assert(weaponCount(stackPlayer)==3 and cache.entry(first).charges==2)
assert(cache.entry(secondWeapon).keys[1]=='paralysis' and cache.entry(secondWeapon).charges==1)
assert(not cache.entry(stack))
types.Actor.setEquipment(stackPlayer,{});advanceNative();settle()
assert(first:isValid() and secondWeapon:isValid() and first.count==1 and secondWeapon.count==1)
-- One transfer and one world-like drop both change object IDs before registration.
local transferActor=newActor('NPC')
local oldFirst=first
first:moveInto(transferActor.inv);advanceNative();first=assert(oldFirst.destination)
assert(first.id~=oldFirst.id and first.recordId==firstRecord and cache.entry(first).charges==2)
transferActor.eq[0]=first
hit(transferActor,target,first);assert(cache.entry(first).charges==1)
local droppedInv={owner={eq={}},objects={}}
function droppedInv:find(id) for _,o in ipairs(self.objects) do if o:isValid() and o.count>0 and o.recordId==id then return o end end end
local transferred=first
first:moveInto(droppedInv);advanceNative();first=assert(transferred.destination)
assert(first.id~=transferred.id and cache.entry(first).charges==1)
-- Current saves retain record fallbacks and reduced charges; they never refill them.
reloadAuthority();assert(cache.entry(first).charges==1 and cache.entry(secondWeapon).keys[1]=='paralysis')
first:moveInto(stackPlayer.inv);advanceNative();first=assert(first.destination or stackPlayer.inv:find(firstRecord))
assert(cache.entry(first).charges==1)
stackPlayer.eq[0]=first
hit(stackPlayer,target,first);assert(not cache.entry(first) and cache.entry(secondWeapon).charges==1)
local recoatDrafts=nativeGuard.weaponDrafts
local recoatBottle=bottle(stackPlayer,'lingeringDamageHealth');use(stackPlayer,recoatBottle)
assert(stackPlayer.eq[0]==first and first.recordId==firstRecord and nativeGuard.weaponDrafts==recoatDrafts,
 'spent generated weapon reuses its persistent record instead of generating another clone')
assert(cache.entry(first).charges==1 and cache.entry(first).keys[1]=='lingeringDamageHealth')
assert(cache.entry(secondWeapon).keys[1]=='paralysis' and weaponCount(stackPlayer)==3)
-- Each pending replacement survives save/load and pays only after inventory arrival.
local pendingPlayer=newActor('Player')
local pendingSource=equip(pendingPlayer,'sword');local pendingBottle=bottle(pendingPlayer)
assert(Iuse(pendingBottle,pendingPlayer)==false);drain()
assert(pendingSource.count==1 and pendingBottle.count==1 and weaponCount(pendingPlayer)==1)
local pendingState=global.engineHandlers.onSave()
assert(pendingState.pendingCoatings[pendingPlayer.id], 'save owns deferred weapon replacement')
local pendingRecordId=pendingState.pendingCoatings[pendingPlayer.id].recordId
I.RequiemTheft={calls=0,beforeReplacement=function(actor,id)
 assert(actor==pendingPlayer and id=='sword');return actor.inv:countOf(id)
end,transfer=function(actor,from,to,n,before)
 assert(actor==pendingPlayer and from=='sword' and to==pendingRecordId and n==1 and before==1)
 assert(actor.inv:countOf(from)==0,'the real isolated source must be paid first')
 I.RequiemTheft.calls=I.RequiemTheft.calls+1
end}
nativeActions={} -- a full native load loses queued inventory move actions
reloadAuthority();settle()
local pendingWeapon=assert(pendingPlayer.eq[0])
assert(pendingWeapon~=pendingSource and pendingWeapon.recordId==pendingRecordId and pendingSource.count==0 and pendingBottle.count==0)
assert(weaponCount(pendingPlayer)==1 and cache.entry(pendingWeapon).charges==1)
reloadAuthority();settle();assert(weaponCount(pendingPlayer)==1 and cache.entry(pendingWeapon).charges==1)
assert(I.RequiemTheft.calls==1,'current-load equipment replay must not duplicate victim claims')
I.RequiemTheft=nil
-- Switching before arrival cancels the clone and keeps the chosen weapon and bottle.
local switchPlayer=newActor('Player')
local switchSource=equip(switchPlayer,'sword');local chosen=give(switchPlayer,'bow',1)
local switchBottle=bottle(switchPlayer)
assert(Iuse(switchBottle,switchPlayer)==false);drain()
switchPlayer.eq[0]=chosen
nativeActions={} -- canceled current save has no queued move to arrive later
reloadAuthority();settle()
assert(switchPlayer.eq[0]==chosen and switchSource.count==1 and switchBottle.count==1)
assert(weaponCount(switchPlayer)==2 and not cache.entry(switchSource))
assert(not global.engineHandlers.onSave().pendingCoatings[switchPlayer.id])
-- Cancellation releases the actor immediately; a late carrier is cleaned while
-- a fresh attempt can complete independently, without a duplicate or a refund.
local retryPlayer=newActor('Player');local retrySource=equip(retryPlayer,'sword')
local retryBottle=bottle(retryPlayer)
assert(Iuse(retryBottle,retryPlayer)==false);drain()
local abandonedId=assert(global.engineHandlers.onSave().pendingCoatings[retryPlayer.id]).recordId
retryPlayer.eq[0]=nil;global.engineHandlers.onUpdate();drain()
assert(not global.engineHandlers.onSave().pendingCoatings[retryPlayer.id])
retryPlayer.eq[0]=retrySource
assert(Iuse(retryBottle,retryPlayer)==false);drain()
local retryId=assert(global.engineHandlers.onSave().pendingCoatings[retryPlayer.id]).recordId
assert(retryId~=abandonedId and retrySource.count==1 and retryBottle.count==1)
advanceNative();settle()
local retryWeapon=assert(retryPlayer.eq[0])
assert(retryWeapon.recordId==retryId and retryPlayer.inv:countOf(abandonedId)==0)
assert(retryBottle.count==0 and retrySource.count==0 and weaponCount(retryPlayer)==1)
assert(cache.entry(retryWeapon).charges==1)
-- If a canceled late carrier leaves its actor inventory before reconciliation,
-- its saved pending item adapter cleans it through a world/container callback.
local latePlayer=newActor('Player');local lateSource=equip(latePlayer,'sword')
local lateBottle=bottle(latePlayer)
assert(Iuse(lateBottle,latePlayer)==false);drain()
local lateId=assert(global.engineHandlers.onSave().pendingCoatings[latePlayer.id]).recordId
latePlayer.eq[0]=nil;global.engineHandlers.onUpdate();drain()
assert(not global.engineHandlers.onSave().pendingCoatings[latePlayer.id])
advanceNative()
local lateCarrier=assert(latePlayer.inv:find(lateId))
lateCarrier:moveInto(droppedInv);advanceNative()
lateCarrier=assert(lateCarrier.destination)
package.loaded['openmw.self']={object=lateCarrier}
local pendingItem=dofile(itemScriptPath)
pendingItem.engineHandlers.onInit({pendingRecordId=lateId})
local pendingItemSave=pendingItem.engineHandlers.onSave()
assert(pendingItemSave.pendingRecordId==lateId and pendingItemSave.token==nil)
reloadAuthority();pendingItem.engineHandlers.onLoad(pendingItemSave);drain()
assert(lateCarrier.count==0 and lateSource.count==1 and lateBottle.count==1)
assert(weaponCount(latePlayer)==1 and not cache.entry(lateCarrier))
-- Losing the source bottle while a native clone is in transit cannot grant a coat.
local lostPlayer=newActor('Player');local lostSource=equip(lostPlayer,'sword')
local lostBottle=bottle(lostPlayer)
assert(Iuse(lostBottle,lostPlayer)==false);drain();lostBottle:remove(1)
settle()
assert(lostSource.count==1 and weaponCount(lostPlayer)==1 and not cache.entry(lostSource))
assert(not global.engineHandlers.onSave().pendingCoatings[lostPlayer.id])
-- A quick key whose bottle was already consumed refunds exactly once on cancellation.
local quickPlayer=newActor('Player');local quickSource=equip(quickPlayer,'sword')
local quickBottle=bottle(quickPlayer);local quickId=quickBottle.recordId
quickBottle:remove(1);quickPlayer.localScript.engineHandlers.onConsume(quickBottle);drain()
quickPlayer.eq[0]=nil
nativeActions={}
reloadAuthority();settle();reloadAuthority();settle()
assert(quickPlayer.inv:countOf(quickId)==1 and quickSource.count==1 and weaponCount(quickPlayer)==1)
assert(not cache.entry(quickSource))
-- Preserve original references exactly as smithing does for artifacts/scripted items.
for _,exception in ipairs({'artifact','preserve','scripted','bound'}) do
 local id='protected_'..exception
 records.weapons[id]={id=id,type=1,name=id,health=100,mwscript=exception=='scripted' and 'QuestWeaponScript' or ''}
 if exception=='artifact' then protectedEntries[id]={artifact=true}
 elseif exception=='preserve' then protectedEntries[id]={preserveRecordId=true}
 elseif exception=='bound' then boundRecords[id]={material='bound'} end
 local protectedPlayer=newActor('Player');local original=equip(protectedPlayer,id)
 local priorDrafts=nativeGuard.weaponDrafts
 local protectedBottle=bottle(protectedPlayer);use(protectedPlayer,protectedBottle)
 assert(protectedPlayer.eq[0]==original and original.recordId==id and original.count==1)
 assert(cache.entry(original).charges==1 and protectedBottle.count==0)
 assert(nativeGuard.weaponDrafts==priorDrafts, 'protected weapon must never generate an alternate record')
 hit(protectedPlayer,target,original);assert(not cache.entry(original))
end
local unrelated=give(player,'sword',1);assert(not cache.entry(unrelated))
local function checkPerkChargeRegression()
-- Poison Practical charges are granted only by its explicit owned-perk status,
-- and use base Alchemy rather than temporary bonuses or poison tier.
local chargePlayer=newActor('Player');local chargeSword=equip(chargePlayer,'sword')
chargePlayer.skills.alchemy={base=100,modified=150,modifier=50}
local chargeBottle=bottle(chargePlayer);use(chargePlayer,chargeBottle);chargeSword=assert(chargePlayer.eq[0])
assert(cache.entry(chargeSword).charges==1, 'high Alchemy without Poison Practical retains one charge')
hit(chargePlayer,target,chargeSword);assert(not cache.entry(chargeSword))
local function practical(a,owned)
 local handler=assert(global.eventHandlers.RequiemAlchemyPerkCapChanged, 'weapon coating receives the existing alchemy perk status')
 handler({actor=a,poisonPractical=owned})
end
practical(npc,true) -- an NPC cannot publish the player's ownership status
chargeBottle=bottle(chargePlayer);use(chargePlayer,chargeBottle)
assert(cache.entry(chargeSword).charges==1, 'non-player perk notification must not grant player charges')
hit(chargePlayer,target,chargeSword)
practical(chargePlayer,true)
local thresholds={{24,1},{25,1},{49,1},{50,2},{74,2},{75,3},{99,3},{100,4}}
for _,threshold in ipairs(thresholds) do
 local skill,expected=threshold[1],threshold[2]
 chargePlayer.skills.alchemy={base=skill,modified=skill+75,modifier=75}
 chargeBottle=bottle(chargePlayer,'lingeringDamageHealth');use(chargePlayer,chargeBottle)
 assert(chargeBottle.count==0 and cache.entry(chargeSword).charges==expected,
  'Poison Practical must grant '..expected..' total charges at base Alchemy '..skill)
 for remaining=expected-1,0,-1 do
  hit(chargePlayer,target,chargeSword)
  if remaining==0 then assert(not cache.entry(chargeSword))
  else assert(cache.entry(chargeSword).charges==remaining) end
 end
end
for _,threshold in ipairs(thresholds) do
 assert(rules.applicationCharges(threshold[1],true,cfg)==threshold[2])
 assert(rules.applicationCharges(threshold[1],false,cfg)==1)
end
-- Current saves retain both the explicit perk flag and already-spent charges.
chargePlayer.skills.alchemy={base=100,modified=100,modifier=0}
chargeBottle=bottle(chargePlayer);use(chargePlayer,chargeBottle)
hit(chargePlayer,target,chargeSword);assert(cache.entry(chargeSword).charges==3)
local chargeSave=global.engineHandlers.onSave()
assert(chargeSave.playerPoisonPractical==true)
reloadAuthority();assert(cache.entry(chargeSword).charges==3)
local savedFlagPlayer=newActor('Player');equip(savedFlagPlayer,'sword')
savedFlagPlayer.skills.alchemy={base=100,modified=100,modifier=0}
local savedFlagBottle=bottle(savedFlagPlayer);use(savedFlagPlayer,savedFlagBottle)
assert(cache.entry(savedFlagPlayer.eq[0]).charges==4,
 'loading the saved perk flag must govern new applications before another perk event')
practical(chargePlayer,false);chargePlayer.skills.alchemy.base=25
assert(cache.entry(chargeSword).charges==3, 'losing a perk or skill cannot alter an existing coat')
local blockedBottle=bottle(chargePlayer,'paralysis');use(chargePlayer,blockedBottle)
assert(blockedBottle.count==1 and cache.entry(chargeSword).charges==3)
for _=1,3 do hit(chargePlayer,target,chargeSword) end
use(chargePlayer,blockedBottle);assert(cache.entry(chargeSword).charges==1)
hit(chargePlayer,target,chargeSword)
-- Capturing at application start prevents later progression/removal from changing
-- an in-transit coating, including after the native queued move is lost on load.
local pendingChargePlayer=newActor('Player');local pendingChargeSource=equip(pendingChargePlayer,'sword')
pendingChargePlayer.skills.alchemy={base=100,modified=100,modifier=0}
practical(pendingChargePlayer,true)
local pendingChargeBottle=bottle(pendingChargePlayer)
assert(Iuse(pendingChargeBottle,pendingChargePlayer)==false);drain()
assert(global.engineHandlers.onSave().pendingCoatings[pendingChargePlayer.id].charges==4)
pendingChargePlayer.skills.alchemy={base=25,modified=125,modifier=100};practical(pendingChargePlayer,false)
nativeActions={};reloadAuthority();settle()
local pendingChargeWeapon=assert(pendingChargePlayer.eq[0])
assert(pendingChargeWeapon~=pendingChargeSource and cache.entry(pendingChargeWeapon).charges==4)
assert(pendingChargeBottle.count==0)
for remaining=3,0,-1 do
 hit(pendingChargePlayer,target,pendingChargeWeapon)
 if remaining>0 then assert(cache.entry(pendingChargeWeapon).charges==remaining)
 else assert(not cache.entry(pendingChargeWeapon)) end
end
local nextChargeBottle=bottle(pendingChargePlayer);use(pendingChargePlayer,nextChargeBottle)
assert(cache.entry(pendingChargeWeapon).charges==1, 'recoating uses current ownership and skill')
-- Quick-key consumption captures exactly the same perk policy and only one bottle.
local quickChargePlayer=newActor('Player');equip(quickChargePlayer,'sword')
quickChargePlayer.skills.alchemy={base=75,modified=150,modifier=75};practical(quickChargePlayer,true)
local quickChargeBottle=bottle(quickChargePlayer);local quickChargeId=quickChargeBottle.recordId
quickChargeBottle:remove(1);quickChargePlayer.localScript.engineHandlers.onConsume(quickChargeBottle);drain()
quickChargePlayer.skills.alchemy.base=100
settle();local quickChargeWeapon=assert(quickChargePlayer.eq[0])
assert(cache.entry(quickChargeWeapon).charges==3 and quickChargePlayer.inv:countOf(quickChargeId)==0)
-- A failed quick-key use refunds its bottle and never grants a coating or charges.
local failedChargePlayer=newActor('Player');failedChargePlayer.skills.alchemy.base=100
local failedChargeBottle=bottle(failedChargePlayer);local failedChargeId=failedChargeBottle.recordId
failedChargeBottle:remove(1);failedChargePlayer.localScript.engineHandlers.onConsume(failedChargeBottle);drain();advanceNative()
assert(failedChargePlayer.inv:countOf(failedChargeId)==1 and weaponCount(failedChargePlayer)==0)
-- Player-authored coating uses the same policy; NPC preparation retains its
-- configured baseline despite high NPC Alchemy and the player's active perk.
local interfacePlayer=newActor('Player');local interfaceSword=equip(interfacePlayer,'sword')
interfacePlayer.skills.alchemy={base=50,modified=150,modifier=100}
assert(global.interface.coatExistingWeapon(interfaceSword,potionCatalog.recordId('paralysis','bargain')))
settle();interfaceSword=assert(interfacePlayer.eq[0])
assert(cache.entry(interfaceSword).charges==2)
local baselineNPC=newActor('NPC');local baselineSword=equip(baselineNPC,'sword')
baselineNPC.skills.alchemy={base=100,modified=150,modifier=50}
assert(global.interface.coatExistingWeapon(baselineSword,potionCatalog.recordId('damageHealth','bargain')))
settle();baselineSword=assert(baselineNPC.eq[0]);assert(cache.entry(baselineSword).charges==1)
-- Four native ranged releases spend four charges, including missed projectiles.
local rangedChargePlayer=newActor('Player');local rangedChargeBow=equip(rangedChargePlayer,'bow')
rangedChargePlayer.skills.alchemy={base=100,modified=100,modifier=0}
give(rangedChargePlayer,'arrow',6);rangedChargePlayer.eq[1]=rangedChargePlayer.inv:find('arrow')
local rangedChargeBottle=bottle(rangedChargePlayer);use(rangedChargePlayer,rangedChargeBottle)
rangedChargeBow=assert(rangedChargePlayer.eq[0]);assert(cache.entry(rangedChargeBow).charges==4)
for remaining=3,0,-1 do
 local arrow=assert(rangedChargePlayer.eq[1]);local shotRecord=arrow.recordId
 assert(shotRecord~='arrow' and arrow.count==1)
 arrow:remove(1);rangedChargePlayer.text('bowandarrow','bowandarrow: shoot release');drain();settle()
 if remaining>0 then assert(cache.entry(rangedChargeBow).charges==remaining)
 else assert(not cache.entry(rangedChargeBow)) end
end
assert(rangedChargePlayer.inv:countOf('arrow')==2 and rangedChargeBottle.count==0)
local rangedRecoat=bottle(rangedChargePlayer,'paralysis');use(rangedChargePlayer,rangedRecoat)
assert(cache.entry(rangedChargeBow).charges==4 and cache.entry(rangedChargeBow).keys[1]=='paralysis')
-- A fresh game drops cached ownership; an unannounced high-skill actor gets only
-- the configured baseline instead of inheriting the preceding save's perk flag.
practical(rangedChargePlayer,true);global.engineHandlers.onNewGame()
local newGamePlayer=newActor('Player');newGamePlayer.skills.alchemy={base=100,modified=150,modifier=50}
equip(newGamePlayer,'sword');local newGameBottle=bottle(newGamePlayer);use(newGamePlayer,newGameBottle)
assert(cache.entry(newGamePlayer.eq[0]).charges==1 and global.engineHandlers.onSave().playerPoisonPractical~=true)
end
checkPerkChargeRegression()
local function checkSerpent()
 local pure=require('scripts.Requiem.balance_config').pureBonuses.effects
 local a=newActor('Player');local victim=newActor('NPC');equip(a,'sword')
 a.values[pure.poisonStrength.id]=25;a.values[pure.poisonCharges.id]=1
 local b=bottle(a);local original=rules.bottle(records.potions[b.recordId])
 use(a,b);local w=assert(a.eq[0]);assert(cache.entry(w).charges==2)
 -- Removing the source must not weaken or refresh a captured coating.
 a.values[pure.poisonStrength.id]=0;a.values[pure.poisonCharges.id]=0
 local before=victim.health.current;hit(a,victim,w)
 local e=original.effects[1]
 assert(before-victim.health.current==math.floor(e.magnitudeMin*1.25+.5)*e.duration)
 assert(cache.entry(w).charges==1)
 local saved=global.engineHandlers.onSave();global.engineHandlers.onLoad(saved);settle()
 assert(cache.entry(w).charges==1);hit(a,victim,w);assert(not cache.entry(w))
 -- Same bottle ID at normal strength must not reuse the enhanced proc.
 b=bottle(a);use(a,b);w=assert(a.eq[0]);before=victim.health.current;hit(a,victim,w)
 assert(before-victim.health.current==e.magnitudeMin*e.duration and not cache.entry(w))
 a.values[pure.poisonStrength.id]=25;a.values[pure.poisonCharges.id]=1
 global.eventHandlers.RequiemAlchemyPerkCapChanged({actor=a,poisonPractical=true})
 a.skills.alchemy.base=100;b=bottle(a,'paralysis');local paralysis=rules.bottle(records.potions[b.recordId])
 use(a,b);w=assert(a.eq[0]);assert(cache.entry(w).charges==5)
 hit(a,victim,w);local opts=victim.spells.added[#victim.spells.added]
 local payload=records.spells[opts.id].effects
 assert(payload[1].duration==math.floor(paralysis.effects[1].duration*1.25+.5))
 assert(payload[1].magnitudeMin==0 and payload[2].duration==payload[1].duration,'witness must follow enhanced paralysis')
 local protected=bottle(a);use(a,protected);assert(protected.count==1 and cache.entry(w).charges==4)
end
checkSerpent()
print('PASS: 15 inert poison bottles; crafting modes; no-weapon/duplicate/refund; player/NPC melee; 1/3 charges; 50%/100% native Poison routing; paralysis threshold; bow miss; exact delayed projectile; cancellation; NPC crossbow; current save/load; deferred movement/equip confirmation; early cancellation/save and refusal timeout; native inventory restacking; independent persistent records; transfer/drop identity; clone properties/selected enchantment/stolen quantity; deferred replacement save/cancel/refund; artifact/script/bound exceptions; IE stale interim carrier quantity/equipment/coating refresh; canceled and late-carrier cached rows; Poison Practical base-skill thresholds/ownership; captured pending and spent charges; inventory/quick-key/player interface; NPC baseline; four melee/ranged charges; perk current save/new-game reset')
print('PASS: Serpent damage25/paralysis-duration25, separate proc cache, charges2/5, source removal, duplicate refusal and spent-charge current save')
