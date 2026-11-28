-- Actual rules, both pocket panes, PLAYER and GLOBAL handlers under queued
-- engine delivery. Exercise outcomes, including body turns between both sides.
local stdout=print
local balance=require('scripts.Requiem.balance_config')
local v={};v.__index=v
local function vec(x,y,z)return setmetatable({x=x,y=y,z=z or 0},v)end
function v.__add(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
function v.__sub(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
function v:length()return math.sqrt(self.x*self.x+self.y*self.y+self.z*self.z)end
local types={Actor={},Player={},NPC={},Item={},Miscellaneous={},Lockpick={},Probe={},Potion={},Ingredient={},Book={},Clothing={TYPE={Ring=1,Amulet=2}},Weapon={TYPE={Arrow=1,Bolt=2}},Armor={}}
for _,kind in pairs(types)do
 kind.objectIsInstance=function(o)return o and o.type==kind end
 kind.record=function(o)return o.record or {}end
end
local cell={};function cell:isInSameSpace(o)return o.cell==self end
local function actor(id,kind,x,y)
 local a={id=id,recordId=id,type=kind,position=vec(x,y),cell=cell,level=1,enabled=true,owner={},items={},yaw=0}
 function a:isValid()return not self.invalid end
 a.object=a;a.rotation={getYaw=function()return a.yaw end}
 a.inventory={getAll=function()return a.items end,findAll=function(_,id)
  local out={};for _,i in ipairs(a.items)do if i.recordId==id then out[#out+1]=i end end;return out end}
 return a
end
local player=actor('player',types.Player,0,-100)
local target=actor('victim',types.NPC,0,0)
local other=actor('other',types.NPC,0,0)
target.record={name='Tanisie Verethi',race='dunmer'}
other.record=target.record
types.NPC.races={records={dunmer={name='Dunmer'}}}
local queue,replyQueue={},{}
local moved,crimeCalls,xp=0,0,0
local function item(id,kind,tierRecord)
 local i={id=id,recordId=id,type=kind,parentContainer=target,count=1,owner={},record=tierRecord or {weight=.1,value=5}}
 function i:isValid()return not self.invalid end
 function i:moveInto(inventory)
  assert(inventory==player.inventory);moved=moved+1;self.parentContainer=player
  for n,obj in ipairs(target.items)do if obj==self then table.remove(target.items,n);break end end
  player.items[#player.items+1]=self
 end
 function i:split(n)
  assert(n>0 and n<self.count)
  self.count=self.count-n
  local part=item(self.id..'-split',self.type,self.record)
  part.recordId,part.count=self.recordId,n
  return part
 end
 target.items[#target.items+1]=i;return i
end
local gold=item('gold_001',types.Miscellaneous)
gold.count=17
local potion=item('potion',types.Potion)
local ring=item('ring',types.Clothing,{type=1})
local armor=item('armor',types.Armor)
local restock=item('restock',types.Miscellaneous);restock.restocking=true
local large=item('large',types.Miscellaneous,{weight=3})
local function carried(id,kind)
 local obj=item(id,kind);table.remove(target.items)
 obj.parentContainer=player;player.items[#player.items+1]=obj
 return obj
end
local coat=carried('coat',types.Armor)
local robe=carried('werewolfrobe',types.Clothing)
local normalizing=carried('mixture',types.Potion)
local equipped={ring=true}
types.NPC.inventory=function(a)return a.inventory end
types.NPC.hasEquipped=function(_,i)return equipped[i.id]==true end
types.Item.isRestocking=function(i)return i.restocking==true end
types.Item.isCarriable=function()return true end
types.Actor.isDead=function(a)return a.dead==true end
types.Actor.inventory=function(a)return a.inventory end
types.Actor.getEquipment=function()return {ring}end
types.Actor.stats={level=function(a)return {current=a.level}end}
local perk={nimbleFingers=true,skilledPickpocket=false,masterPickpocket=false}
local skill,expertise,combat=5,0,false
local virtualTier=0
local mode,modeArg,controller,global,activation=nil,nil,nil,nil,nil
local messages,refreshes={},0
local spec
local recorded={}
local I={RequiemTheft={record=function(p,id,victim,count)
 assert(p==player and victim=='victim');recorded[id]=(recorded[id] or 0)+count
end},RequiemThreat={isInCombat=function()return combat end,
 getObserverState=function()error('Detection must not be queried')end,
 isDetectedBy=function()error('Witnesses must not be queried')end},
 RequiemPerks={getPickpocketStatus=function()return perk end},
 RequiemLeveling={getSkillBase=function()return skill end,addSkillUseXp=function(_,amount)xp=xp+amount end},
 Crimes={commitCrime=function()crimeCalls=crimeCalls+1;error('No crime on denial or facing')end},
 Activation={addHandlerForType=function(kind,f)assert(kind==types.NPC);activation=f end},UI={}}
I.RequiemPotionNormalization={isPendingItem=function(obj)return obj==normalizing end}
local function changeMode(new,arg)
 local old=mode;mode,modeArg=new,arg
 if controller then controller.eventHandlers.UiModeChanged({oldMode=old,newMode=new,arg=arg})end
end
I.UI.getMode=function()return mode end
I.UI.addMode=function(new,options)assert(new=='Interface' and options.windows and #options.windows==0);changeMode(new)end
I.UI.getWindowsForMode=function()return {Inventory='Inventory'}end
I.UI.isWindowVisible=function()return false end
I.UI.removeMode=function(which)if mode==which then changeMode(nil)end end
function player:sendEvent(name,data)replyQueue[#replyQueue+1]={name,data}end
package.loaded['openmw.types']=types
package.loaded['openmw.self']=player
package.loaded['openmw.interfaces']=I
package.loaded['openmw.ui']={showMessage=function(m)messages[#messages+1]=m end}
package.loaded['openmw.core']={getGMST=function()return 192 end,l10n=function()return function(key)return key end end,
 sendGlobalEvent=function(name,data)queue[#queue+1]={name,data}end}
package.loaded['openmw.camera']={MODE={FirstPerson=1},getMode=function()return 1 end,
 getPosition=function()return player.position end}
package.loaded['openmw.nearby']={}
package.loaded['openmw.util']={}
package.loaded['openmw.world']={activeActors={target}}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
package.loaded['scripts.Requiem.ingredient_database']={category=function()end}
package.loaded['scripts.Requiem.pure_bonuses']={effectMagnitude=function(_,key)
 return key=='pickpocketPerkBonus' and virtualTier or key=='pickpocketExpertise' and expertise or 0
end}
local focus=true
package.loaded['scripts.Requiem.item_picker_ui']={registerKeyboardMenu=function()end,unregisterKeyboardMenu=function()end,keyboardAllowed=function()return focus end}
package.loaded['scripts.Requiem.inventory_catalog']={detail=function(obj)return 'Item '..obj.recordId end}
package.loaded['scripts.Requiem.loadout_window_view']={new=function(s)
 spec=s;local noop=function()end
 return {setActiveCheck=noop,show=noop,hide=noop,refresh=function()refreshes=refreshes+1 end,onFrame=noop,isOpen=function()return true end}
end}
local rules=require('scripts.Requiem.pickpocket_rules')
local identity=dofile('scripts/Requiem/actor_identity_player.lua')
I.RequiemActorIdentity=identity.interface
controller=dofile('scripts/Requiem/pickpocket_player.lua')
global=dofile('scripts/Requiem/pickpocket_global.lua')
local api=controller.interface
local function drainRequests()
 local q=queue;queue={};for _,e in ipairs(q)do global.eventHandlers[e[1]](e[2])end
end
local function drainReplies()
 local q=replyQueue;replyQueue={};for _,e in ipairs(q)do
  if controller.eventHandlers[e[1]]then controller.eventHandlers[e[1]](e[2])end
 end
end
local function find(pane,item)
 for _,entry in ipairs(spec.rows(pane)) do
  if entry.item==item then return entry end
 end
end
local function row(item,count)
 local entry=assert(find('pockets',item),'Missing pickpocket row '..item.id)
 local action=spec.actions(entry,'pockets')[1]
 assert(entry.theftRisk and (entry.disabled or action.quantity==entry.count))
 action.run(count or 1)
end
-- Inclusive reach; rear sector excludes flank and exact cone boundary.
assert(api.canOffer(target))
for _,yaw in ipairs({0,math.pi/2,-math.pi/2,math.pi}) do
 target.yaw=yaw
 for _,offset in ipairs({-61,-59,0,59,61}) do
  local direction=yaw+math.pi+math.rad(offset)
  player.position=vec(100*math.sin(direction),100*math.cos(direction))
  assert(api.canOffer(target)==(math.abs(offset)<60),'rotated rear-sector boundary')
 end
end
target.yaw=0
player.position=vec(0,-192);assert(api.canOffer(target))
player.position=vec(0,-192.01);assert(not api.canOffer(target))
assert(api.canPreview(target) and not api.open(target),'range preview granted pocket access')
player.position=vec(100,0);assert(not api.canOffer(target) and not api.canPreview(target))
player.position=vec(0,100);assert(not api.canOffer(target))
player.position=vec(0,-100);target.yaw=math.pi;assert(not api.canOffer(target))
target.yaw=0;target.cell={};assert(not api.canOffer(target));target.cell=cell
target.dead=true;assert(not api.canOffer(target));target.dead=false
target.enabled=false;assert(not api.canOffer(target));target.enabled=true
perk.nimbleFingers=false;assert(not api.canOffer(target) and not api.canPreview(target) and not api.open(target));perk.nimbleFingers=true
combat=true;assert(not api.canOffer(target) and not api.canPreview(target));combat=false
-- Visibility retains locked categories, hides prohibited/restocking items.
assert(api.open(target) and mode=='Interface')
assert(spec.initialPane=='pockets' and spec.panes[1].id=='player' and spec.panes[2].id=='pockets')
assert(spec.panes[1].label=='PlayerInventory' and spec.panes[2].label=='Dunmer',
 'unknown NPC pockets must use the same race caption as the world card')
assert(not next(identity.engineHandlers.onSave()),'opening pockets introduced the NPC')
local left=assert(find('player',coat))
assert(left.item==coat and #spec.actions(left,'player')==0)
assert(#spec.actions(left,'pockets')==0 and not find('player',gold))
assert(not find('player',robe) and not find('player',normalizing))
local visible={};for _,entry in ipairs(spec.rows('pockets'))do visible[entry.id]=true end
assert(visible.gold_001 and visible.potion and visible.ring and not visible.armor and not visible.large and not visible.restock)
local difficult=find('pockets',potion)
assert(difficult.disabled and difficult.subtitle=='PickpocketStatusRequiresPerk')
assert(difficult.detail()=='PickpocketStatusRequiresPerk\nItem potion')
assert(not find('pockets',gold).disabled and find('pockets',gold).detail()=='PickpocketStatusAvailable\nItem gold_001')
local cachedAction=spec.actions(find('pockets',gold),'pockets')[1]
focus=false;cachedAction.run();assert(#queue==0,'inactive pocket window took an item');focus=true
controller.eventHandlers.UiModeChanged({oldMode='Interface',newMode=nil})
assert(mode=='Interface','obsolete close transition must not close a new session')
row(potion);assert(#queue==0 and messages[#messages]=='PickpocketStatusRequiresPerk')
target.level=31;row(gold);assert(#queue==0 and messages[#messages]=='PickpocketStatusRequiresSkill')
expertise=10;row(gold,17);assert(#queue==1);drainRequests();drainReplies()
assert(moved==1 and xp>0 and gold.owner.recordId=='victim' and refreshes==1)
local acquired=assert(find('player',gold))
assert(acquired.count==17 and not find('pockets',gold) and recorded.gold_001==17 and #spec.actions(acquired,'player')==0)
controller.eventHandlers.UiModeChanged({oldMode='Interface',newMode='Interface'})
assert(mode=='Interface' and find('player',gold),'targetless stack refresh detached the live pocket window')
-- Equipment/skill gates still apply when entry succeeded.
skill=100;perk.skilledPickpocket=true;perk.masterPickpocket=true
row(ring);drainRequests();drainReplies();assert(moved==2 and recorded.ring==1)
-- A body turn closes quietly and pending transfer is rejected by GLOBAL too.
row(potion);assert(#queue==1);target.yaw=math.pi
controller.engineHandlers.onFrame();assert(mode==nil)
drainRequests();drainReplies();assert(moved==2 and crimeCalls==0)
target.yaw=0;assert(api.open(target));player.position=vec(0,-193)
cachedAction.run();assert(#queue==0 and mode=='Interface','old action touched new session')
controller.engineHandlers.onFrame();assert(mode==nil);player.position=vec(0,-100)
assert(api.open(target));combat=true;controller.engineHandlers.onFrame();assert(mode==nil);combat=false
-- No legacy/native entry even if its detection/stance data arrive late.
global.eventHandlers.RequiemPlayerStealthProfileUpdate({sneaking=true})
assert(activation(target,player)==false);drainReplies();assert(mode==nil)
global.eventHandlers.RequiemPlayerStealthProfileUpdate({sneaking=false})
assert(activation(target,player)==nil)
changeMode('Container',target);assert(mode==nil)
-- Late successful reply cannot clear a newer pending request or refresh its UI.
assert(api.open(target));row(potion);drainRequests();assert(moved==3)
changeMode(nil);assert(api.open(target));local nextItem=item('key',types.Miscellaneous,{isKey=true})
row(nextItem);assert(#queue==1)
local priorRefresh=refreshes;drainReplies();assert(refreshes==priorRefresh)
row(nextItem);assert(#queue==1,'old reply released a newer pending request')
drainRequests();drainReplies();assert(moved==4)
-- Save/load tears down only our window, while a different container survives.
controller.engineHandlers.onLoad();assert(mode==nil)
assert(api.open(target));local chest={isValid=function()return true end}
changeMode('Container',chest);controller.engineHandlers.onFrame();assert(mode=='Container')
changeMode(nil);assert(api.open(target));target.invalid=true
controller.engineHandlers.onFrame();assert(mode==nil);target.invalid=false
-- Perk and skill rejection also hold at the transfer authority.
local denied=item('denied',types.Potion);assert(api.open(target));row(denied)
queue[1][2].perkTier=1;drainRequests();drainReplies();assert(moved==4)
row(denied);queue[1][2].skill=0;drainRequests();drainReplies();assert(moved==4)
local vanished=item('duplicate',types.Potion)
local twin=item('other-instance',types.Potion);twin.recordId=vanished.recordId
row(vanished);vanished.invalid=true;drainRequests();drainReplies()
assert(moved==4 and twin.parentContainer==target and messages[#messages]=='PickpocketItemUnavailable')
assert(crimeCalls==0)
-- Thief opens simple pockets with no ownership and advances actual category
-- gates once at PLAYER and GLOBAL. Base skill still gates higher categories.
controller.engineHandlers.onLoad();perk={};skill=5;expertise=10;virtualTier=0
assert(not api.canOffer(target))
virtualTier=1;assert(api.canOffer(target));assert(api.open(target))
local simple=item('thief-simple',types.Miscellaneous);row(simple)
assert(#queue==1 and queue[1][2].perkTier==0)
local before=moved;drainRequests();drainReplies();assert(moved==before+1)
local harder=item('thief-potion',types.Potion);row(harder);assert(#queue==0)
harder.count=3
perk.nimbleFingers=true;row(harder);assert(#queue==0,'virtual rank must not bypass base skill')
skill=45;row(harder);assert(#queue==1 and queue[1][2].perkTier==1)
before=moved;drainRequests();drainReplies();assert(moved==before+1)
assert(find('pockets',harder).count==2 and recorded['thief-potion']==1)
local split=assert(find('player',player.items[#player.items]))
assert(split.item.recordId==harder.recordId and split.count==1 and #spec.actions(split,'player')==0)
local stale=item('thief-stale',types.Potion);row(stale);assert(#queue==1)
virtualTier=0;before=moved;drainRequests();drainReplies();assert(moved==before,'GLOBAL must re-read current bonus')
virtualTier=1
local stack=item('pocket-stack',types.Potion);stack.count=12
row(stack,5);drainRequests();drainReplies()
assert(stack.count==7 and recorded[stack.recordId]==5)
local previousXp=xp
for _,bad in ipairs({0,-1,1.5,8}) do
 row(stack,bad);drainRequests();drainReplies()
 assert(stack.count==7 and recorded[stack.recordId]==5 and xp==previousXp)
end
row(stack,4);stack.count=6;drainRequests();drainReplies()
assert(stack.count==6 and recorded[stack.recordId]==5 and xp==previousXp,'stale stack was taken')
controller.engineHandlers.onLoad();perk={};virtualTier=1
assert(api.canOffer(target),'current load preserves source-based access without granting perks')
assert(not next(identity.engineHandlers.onSave()),'stealing or loading pockets introduced the NPC')
types.NPC.races.records.dunmer.name='Тёмный эльф'
assert(api.open(target) and spec.panes[2].label=='Тёмный эльф','pocket title bypassed the localized race')
controller.engineHandlers.onLoad()
target.record.name='Ординатор'
assert(api.open(target) and spec.panes[2].label=='Ординатор','generic role title was concealed')
controller.engineHandlers.onLoad();target.record.name='Tanisie Verethi'
changeMode('Dialogue',target)
identity.eventHandlers.UiModeChanged{newMode='Dialogue',arg=target}
local introductions=identity.engineHandlers.onSave()
changeMode(nil);identity.engineHandlers.onLoad(introductions)
assert(api.open(target) and spec.panes[2].label=='Tanisie Verethi','introduced NPC lost its known pocket title')
controller.engineHandlers.onLoad()
assert(api.open(other) and spec.panes[2].label=='Тёмный эльф','one introduction revealed another reference')
controller.engineHandlers.onLoad();identity.engineHandlers.onLoad(nil)
assert(api.open(target) and spec.panes[2].label=='Тёмный эльф','new identity state retained a previous character\'s name')
-- Surface reach is shared with native cards, even when the actor's origin is
-- farther away. The queued GLOBAL transfer consumes that fresh admitted reach.
controller.engineHandlers.onLoad();player.position=vec(0,-220);target.yaw=0
local surface=vec(0,-40)
assert(api.canOffer(target,surface) and not api.canOffer(target),'pockets retained a separate origin-distance gate')
assert(api.open(target,surface))
local surfaceItem=item('surface-reach-item',types.Miscellaneous)
local movedBefore=moved
row(surfaceItem);assert(#queue==1 and queue[1][2].reach==220)
drainRequests();drainReplies();assert(moved==movedBefore+1,'GLOBAL rejected a native-reachable NPC surface')
player.position=vec(0,-233);controller.engineHandlers.onFrame(.01)
assert(mode==nil and not api.canOffer(target,surface),'pocket session exceeded the common 192-unit surface reach')
stdout('PASS: two pocket panes, shared NPC identity, read-only player belongings, quantities, perks/skill, focus, rear/reach, ownership/XP and load cleanup')
