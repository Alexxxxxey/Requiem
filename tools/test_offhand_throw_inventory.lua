-- Actual virtual-ammunition selection modules and their GLOBAL host routing.
local cfg=require('scripts.Requiem.balance_config').offhandThrowTest
local common=require('scripts.Requiem.guard_common')
local function copy(t)local r={}for k,v in pairs(t)do r[k]=v end return r end
local function forbidden()error('selection copied/consumed/scanned an inventory item')end
-- Execute the installed dependency's exact equipped-status dispatcher read-only.
-- The independent Self/LObject fixture below always runs, even on another host.
local installedEquipped
do
 local configPath=(os.getenv('HOME') or '')..'/Library/Preferences/openmw/openmw.cfg'
 local config=io.open(configPath,'r')
 local helperSource
 if config then
  for line in config:lines()do
   local directory=line:match('^data%s*=%s*"(.-)"') or line:match('^data%s*=%s*(.-)%s*$')
   if directory then
    local helper=io.open(directory..'/scripts/InventoryExtender/util/helpers.lua','r')
    if helper then helperSource=helper:read('*a');helper:close()end
   end
  end
  config:close()
 end
 if helperSource then
  local first=assert(helperSource:find('Helpers.isItemEquipped = function',1,true))
  local last=assert(helperSource:find('Helpers.getEquipmentSlots = function',first,true))
  installedEquipped=assert(loadstring('local Helpers={}\n'..helperSource:sub(first,last-1)
   ..'\nreturn Helpers.isItemEquipped','installed IE equipped dispatcher'))()
 end
end
local function fixture(options)
 options=options or {}
 local f={mode='Interface',paused=true,equipment={},globalQueue={},playerQueue={},refreshes=0,
  rowHandlers={},equippedHandlers={},useHandlers={},sets={},inventoryScans=0}
 f.actor={id='player',player=true,isValid=function(o)return not o.invalid end}
 -- IE Inventory.target is the Self usertype, while inventory ownership and
 -- serialized event references are LObjects. They are distinct wrappers.
 f.self=setmetatable({object=f.actor},{__index=f.actor})
 f.actor.sendEvent=function(_,name,data)f.playerQueue[#f.playerQueue+1]={name=name,data=data}end
 function f.item(id,kind,count)
  return {id=id..':instance',recordId=id,kind=kind or 11,count=count or 5,parentContainer=f.actor,
   isValid=function(o)return not o.invalid end,remove=forbidden,split=forbidden,moveInto=forbidden}
 end
 f.knife=f.item('steel throwing knife');f.other=f.item('silver throwing star')
 f.right=f.item('right sword',1);f.armor=f.item('body armor',99)
 f.arrow=f.item('iron arrow',12);f.bolt=f.item('iron bolt',13)
 f.equipment={[1]=f.right,[4]=f.armor}
 f.types={Actor={EQUIPMENT_SLOT={CarriedRight=1,CarriedLeft=2,Ammunition=3},
  getEquipment=function(_,slot)if slot then return f.equipment[slot]end return copy(f.equipment)end,
  setEquipment=function(actor,equipment)
   assert(actor==f.self,'changed another actor equipment')
   f.sets[#f.sets+1]=copy(equipment);f.pendingEquipment=copy(equipment)
  end,inventory=forbidden,isDead=function()return false end},
  Player={objectIsInstance=function(o)return o and o.player==true end},
   Weapon={TYPE={MarksmanThrown=11,Arrow=12,Bolt=13},objectIsInstance=function(o)
   return o and o.kind~=99 and not o.nonweapon end,
   record=function(o)return {id=o.recordId,type=o.kind,model='knife.nif'}end}}
 f.actor.type={hasEquipped=function(actor,item)
  assert(actor==f.actor or actor==f.self)
  for _,equipped in pairs(f.equipment)do if equipped==item then return true end end
  return false
 end}
 f.ie={registerRowUseHandler=function(id,fn)f.rowHandlers[id]=fn end,
  registerEquippedOverride=function(id,fn)f.equippedHandlers[id]=fn end,
  update=function()f.refreshes=f.refreshes+1 end}
 f.I={UI={getMode=function()return f.mode end},ItemUsage={addHandlerForType=function(t,fn)
   assert(t==f.types.Weapon);f.useHandlers[#f.useHandlers+1]=fn end}}
 if not options.noIE then f.I.InventoryExtender=f.ie end
 f.core={sendGlobalEvent=function(name,data)f.globalQueue[#f.globalQueue+1]={name=name,data=data}end,
  isWorldPaused=function()return f.paused end}
 package.loaded['openmw.types']=f.types;package.loaded['openmw.self']=f.self
 package.loaded['openmw.interfaces']=f.I;package.loaded['openmw.core']=f.core
 package.loaded['openmw.world']={createObject=forbidden,createRecord=forbidden}
 package.loaded['scripts.Requiem.debug_log']={print=function()end}
 package.loaded['scripts.Requiem.offhand_throw_rules']={canThrow=function()return true end}
 package.loaded['scripts.Requiem.offhand_throw_flight']={rotation=forbidden}
 package.loaded['scripts.Requiem.bow_enchantments_global']={}
 package.loaded['scripts.Requiem.offhand_throw_arrow_stick']={surface=forbidden}
 for _,name in ipairs({'offhand_throw_inventory','offhand_throw_inventory_global'})do
  package.loaded['scripts.Requiem.'..name]=nil
 end
 f.host=dofile('scripts/Requiem/offhand_throw_test_global.lua')
 f.global=require('scripts.Requiem.offhand_throw_inventory_global')
 f.player=require('scripts.Requiem.offhand_throw_inventory')
 if options.playerHost then
  -- Load the actual public PLAYER owner while leaving throw/animation actions idle.
  -- Selection still uses the same real inventory module and GLOBAL authority.
  f.core.l10n=function()return function(key)return key end end
  package.loaded['openmw.input']={KEY={G=34},isKeyPressed=function()return false end,
   getBooleanActionValue=function()return false end}
  package.loaded['openmw.storage']={playerSection=function(name)
   assert(name=='OMWInputBindings');return {get=function()return nil end}
  end}
  package.loaded['openmw.animation']={removeVfx=function()end,cancel=function()end}
  package.loaded['openmw.camera']={}
  package.loaded['openmw.ui']={showMessage=forbidden}
  package.loaded['scripts.Requiem.guard_common']=common
  package.loaded['scripts.Requiem.gameplay_input']=nil
  package.loaded['scripts.Requiem.elemental_projectile_aim']={resolveStaff=forbidden}
  package.loaded['scripts.Requiem.cast_animation']={new=forbidden,holdRightArm=forbidden}
  f.playerHost=dofile('scripts/Requiem/offhand_throw_test_player.lua')
 end
 function f.flush()
  for _=1,20 do
   if #f.globalQueue==0 and #f.playerQueue==0 then return end
   local g=f.globalQueue;f.globalQueue={}
   for _,event in ipairs(g)do
    assert(f.host.eventHandlers[event.name],'host misses '..event.name)(event.data)
   end
   local p=f.playerQueue;f.playerQueue={}
   for _,event in ipairs(p)do
    local handler=(f.playerHost or f.player).eventHandlers[event.name]
    assert(handler,'PLAYER misses '..event.name)(event.data)
   end
  end
  error('selection event loop')
 end
 function f.applyEquipment()
  if f.pendingEquipment then f.equipment=f.pendingEquipment;f.pendingEquipment=nil end
 end
 function f.tick(dt)
  if f.playerHost then f.playerHost.engineHandlers.onFrame(dt or cfg.selectionPollSeconds)
  else f.player.update(dt or cfg.selectionPollSeconds)end
  f.flush()
  f.host.engineHandlers.onUpdate(dt or cfg.selectionPollSeconds);f.flush()
 end
 function f.choose(item)
  local fn=assert(f.rowHandlers.RequiemOffhandThrow)
  assert(fn({item=item or f.knife}, {}, 'Inventory')==false,'own Inventory row was not intercepted')
  f.flush()
 end
 return f
end

-- Public selection getter belongs to the actual PLAYER host and remains a
-- read-only view of the existing inventory owner, including current save/load.
do local f=fixture({playerHost=true})
 local host=assert(f.playerHost)
 assert(host.interfaceName=='RequiemOffhandThrowTest')
 assert(host.interface.getSelected==f.player.getSelected,'public getter duplicated inventory state')
 assert(host.eventHandlers==f.player.eventHandlers,'PLAYER host bypassed selection authority')
 local function selected(expected)
  local refreshes,sets,g,p=f.refreshes,#f.sets,#f.globalQueue,#f.playerQueue
  for _=1,3 do assert(host.interface.getSelected()==expected,'public getter has stale selection')end
  assert(f.refreshes==refreshes and #f.sets==sets and #f.globalQueue==g and #f.playerQueue==p,
   'reading public selection changed UI/equipment or emitted events')
 end
 host.engineHandlers.onInit();selected(nil)
 assert(not host.interface.isBusy())
 f.choose();selected(f.knife)
 f.choose(f.other);selected(f.other)
 f.choose(f.other);selected(nil)
 f.choose();selected(f.knife);f.tick()
 local globalSave=f.host.engineHandlers.onSave()
 local playerSave=host.engineHandlers.onSave()
 assert(globalSave.inventory.selections.player.item==f.knife)
 assert(type(playerSave.serial)=='number' and playerSave.inventory==nil,
  'PLAYER host added a second saved selection ledger')
 host.engineHandlers.onLoad(playerSave);selected(nil)
 f.host.engineHandlers.onLoad(globalSave);f.flush();selected(f.knife)
 assert(f.global.selected(f.actor)==f.knife)
 f.knife.parentContainer={};selected(nil) -- Drop invalidates reads before polling.
 f.tick();selected(nil);assert(f.global.selected(f.actor)==nil)
 host.engineHandlers.onLoad(playerSave)
 f.host.engineHandlers.onLoad(globalSave);f.flush();selected(nil)
 assert(f.global.selected(f.actor)==nil,'load restored a dropped stack')
 f.knife.parentContainer=f.actor;f.choose();selected(f.knife)
 host.engineHandlers.onLoad(playerSave)
 f.host.engineHandlers.onLoad({inventory={}});f.flush();selected(nil)
 assert(f.equipment[1]==f.right and f.equipment[4]==f.armor and #f.sets==0)
 assert(f.knife.count==5 and f.other.count==5 and not host.interface.isBusy())
 print('offhand inventory: actual PLAYER public getter identity, repeated read-only selection, toggle/drop/current-save PASS')
end

-- Real IE selection, display and toggling preserve the original native object.
do local f=fixture()
 assert(f.host.eventHandlers.RequiemOffhandThrowSelect==f.global.select)
 assert(f.host.eventHandlers.RequiemOffhandThrowInventoryContext==f.global.context)
 assert(#f.useHandlers==1)
 f.choose();assert(f.global.selected(f.actor)==f.knife and f.player.getSelected()==f.knife)
 assert(f.equippedHandlers.RequiemOffhandThrow(f.knife,f.actor)==true)
 assert(f.equippedHandlers.RequiemOffhandThrow(f.knife,f.self)==true,
  'IE renderer passes Self, not Self.object')
 assert(f.equippedHandlers.RequiemOffhandThrow(f.other,f.actor)==nil)
 assert(f.equippedHandlers.RequiemOffhandThrow(f.knife,{})==nil)
 assert(#f.sets==0 and f.knife.kind==11 and f.knife.count==5)
 f.choose();assert(f.global.selected(f.actor)==nil and f.player.getSelected()==nil)
 assert(f.equipment[1]==f.right and f.equipment[4]==f.armor)
end

-- IE's own dispatcher is shared by iconRenderer, equipped sorting and comparison.
if installedEquipped then local f=fixture()
 local overrides={{handler=f.equippedHandlers.RequiemOffhandThrow}}
 f.choose()
 assert(installedEquipped(f.knife,f.self,overrides)==true,
  'installed IE icon renderer cannot see selected throwing item')
 assert(installedEquipped(f.other,f.self,overrides)==false)
 assert(installedEquipped(f.right,f.self,overrides)==true,'native equipped status was overridden')
 local otherActor={type={hasEquipped=function()return false end}}
 assert(installedEquipped(f.knife,otherActor,overrides)==false,'foreign actor got player selection')
 f.choose()
 assert(installedEquipped(f.knife,f.self,overrides)==false,'toggle left equipped marker')
 f.choose();f.equipment[3]=f.arrow;f.tick()
 assert(installedEquipped(f.knife,f.self,overrides)==false,'native ammo switch left marker')
 print('offhand inventory: installed IE equipped dispatcher/Self renderer PASS')
end

-- Clear only the actual Ammo snapshot, through a full native equipment map.
do local f=fixture();f.equipment[3]=f.arrow
 f.choose();assert(f.global.selected(f.actor)==nil and f.player.getSelected()==nil)
 assert(#f.sets==1 and f.sets[1][1]==f.right and f.sets[1][4]==f.armor and f.sets[1][3]==nil)
 f.tick();assert(f.global.selected(f.actor)==nil,'queued native equip was treated as complete')
 f.applyEquipment();f.tick()
 assert(f.global.selected(f.actor)==f.knife and f.player.getSelected()==f.knife)
 -- Native arrows replace the virtual choice even while the world is paused.
 f.equipment[3]=f.arrow;f.player.update(cfg.selectionPollSeconds);f.flush()
 f.equipment[3]=nil
 assert(f.global.selected(f.actor)==nil and f.player.getSelected()==nil,
  'paused equip/unequip revived an old throwing selection')
end

-- A delayed clear command may not remove newly equipped ammo or a newer choice.
do local f=fixture();f.equipment[3]=f.arrow
 assert(f.global.select({actor=f.actor,item=f.knife}));local old=f.playerQueue[1].data
 f.playerQueue={};f.equipment[3]=f.bolt
 f.player.eventHandlers.RequiemOffhandThrowSelection(old)
 assert(#f.sets==0,'late selection ack removed a different native ammo')
 f.tick();assert(f.global.selected(f.actor)==nil and f.player.getSelected()==nil)
 f.equipment[3]=nil;f.choose(f.other)
 f.player.eventHandlers.RequiemOffhandThrowSelection(old)
 assert(f.player.getSelected()==f.other,'old selection ack replaced a newer selection')
 assert(not f.global.select({actor=f.actor,item=nil,expectedItem=f.knife,revision=old.revision}))
 assert(f.global.selected(f.actor)==f.other)
end

-- No barter/container/foreign-instance interference, no creation or type flips.
do local f=fixture();local fn=f.rowHandlers.RequiemOffhandThrow
 for _,mode in ipairs({'Barter','Container','Companion', 'Dialogue'})do
  f.mode=mode
  assert(fn({item=f.knife},{},'Inventory')~=false)
 end
 f.mode='Interface'
 for _,window in ipairs({'Trade','Container','Companion'})do assert(fn({item=f.knife},{},window)~=false)end
 assert(fn({item=f.knife,isBartered=true},{},'Inventory')~=false)
 for _,item in ipairs({f.right,f.arrow,f.bolt,f.armor})do
  assert(fn({item=item},{},'Inventory')~=false)
  assert(not f.global.select({actor=f.actor,item=item}))
 end
 local foreign=f.item('foreign knife');foreign.parentContainer={}
 assert(fn({item=foreign},{},'Inventory')~=false)
 assert(not f.global.validate(f.actor,foreign))
 assert(not f.global.validate({id='npc',isValid=function()return true end},f.knife))
 assert(not f.global.select({actor=f.actor,item=nil}))
 assert(#f.globalQueue==0 and #f.sets==0)
end

-- Public native UseItem fallback only in own inventory context, not quickkeys/AI.
do local f=fixture({noIE=true});local use=f.useHandlers[1]
 assert(use(f.knife,f.actor)==nil,'unknown context intercepted native use')
 f.tick();assert(use(f.knife,f.actor)==false);f.flush()
 assert(f.player.getSelected()==f.knife and f.global.selected(f.actor)==f.knife)
 for _,mode in ipairs({'Barter','Container','Companion','Dialogue'})do
  f.mode=mode;f.tick();assert(use(f.other,f.actor)==nil)
 end
 f.mode=nil;f.tick();assert(use(f.other,f.actor)==nil)
 -- IE may become available after the module was initialized; registration is stable.
 f.I.InventoryExtender=f.ie;f.player.update(0);f.player.update(0)
 assert(f.rowHandlers.RequiemOffhandThrow and f.equippedHandlers.RequiemOffhandThrow)
end

-- Count decrement keeps the same stack; last item/drop/trade clears without scans.
for _,mutation in ipairs({'empty','removed','traded'})do local f=fixture();f.choose()
 f.knife.count=4;f.global.update(0)
 assert(f.global.selected(f.actor)==f.knife,'nonempty stack lost selection')
 if mutation=='empty'then f.knife.count=0
 elseif mutation=='removed'then f.knife.invalid=true
 else f.knife.parentContainer={}end
 f.player.update(cfg.selectionPollSeconds);f.flush();f.global.update(0);f.flush()
 assert(f.global.selected(f.actor)==nil and f.player.getSelected()==nil,mutation)
end

-- GLOBAL catches removal without local polling and performs only selected-item checks.
do local f=fixture();f.choose();f.knife.count=0
 f.global.update(0);f.flush();assert(f.player.getSelected()==nil)
end

-- Current implementation save/load retains exact objects, and clears empty loads.
do local f=fixture();f.choose();f.tick()
 local save=f.host.engineHandlers.onSave()
 assert(save.inventory.selections.player.item==f.knife)
 f.player.reset();assert(f.player.getSelected()==nil)
 f.host.engineHandlers.onLoad(save);f.flush()
 assert(f.global.selected(f.actor)==f.knife and f.player.getSelected()==f.knife)
 assert(f.knife.count==5 and #f.sets==0)
 f.player.reset();f.host.engineHandlers.onLoad({inventory={}});f.flush()
 assert(f.global.selected(f.actor)==nil and f.player.getSelected()==nil)
 -- Fresh local owner gets no residual choice when the saved item is unavailable.
 f.choose();save=f.host.engineHandlers.onSave();f.knife.parentContainer={}
 f.player.reset();f.host.engineHandlers.onLoad(save);f.flush()
 assert(f.global.selected(f.actor)==nil and f.player.getSelected()==nil)
end

-- A pending native clear survives current load, but a newer Arrow does not.
do local f=fixture();f.equipment[3]=f.arrow;f.choose()
 local save=f.host.engineHandlers.onSave()
 assert(save.inventory.selections.player.pendingAmmo==f.arrow)
 f.player.reset();f.host.engineHandlers.onLoad(save);f.flush()
 f.applyEquipment();f.tick();assert(f.global.selected(f.actor)==f.knife)
 save=f.host.engineHandlers.onSave();f.equipment[3]=f.bolt
 f.player.reset();f.host.engineHandlers.onLoad(save);f.flush()
 assert(f.global.selected(f.actor)==nil and f.player.getSelected()==nil)
end
print('offhand inventory: actual IE/UseItem/host selection, exact Ammo clear, paused lifecycle, source and current-save PASS')
