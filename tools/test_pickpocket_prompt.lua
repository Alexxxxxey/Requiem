-- Full shared context controller: engine ray/input scheduling, stale hover and
-- aim changes. No alternate prompt or input owner is introduced.
local report=print
local v={};v.__index=v
local function vec(x,y,z)return setmetatable({x=x,y=y,z=z or 0},v)end
function v.__add(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
function v.__mul(a,b)return vec(a.x*b,a.y*b,a.z*b)end
function v.__sub(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
function v:length()return math.sqrt(self.x*self.x+self.y*self.y+self.z*self.z)end
function v:normalize()return self end
local state={rays={},prompts={},open=0,captured=false,eligible=true,mode=nil,now=0,syncCasts=0,paused=false,
 cameraMode=1,cameraPosition=vec(0,0,0),thirdDistance=0,events={}}
local npc={position=vec(0,100,0),recordId='npc',isValid=function()return true end}
local player={object={},position=vec(0,0,0)}
local I={UI={getMode=function()return state.mode end},Controls={overrideCombatControls=function(yes)state.captured=yes end}}
I.RequiemPickpocket={canOffer=function(o)return o==npc and state.eligible end,open=function(o)
 assert(o==npc and state.eligible);state.open=state.open+1;state.mode='Container';return true end}
local function nonActor()return {objectIsInstance=function()return false end}end
local types={Actor={},Apparatus=nonActor(),Container=nonActor(),Door=nonActor(),Book=nonActor(),Item={},Lockable={},NPC={},Probe={}}
types.Book.objectIsInstance=function(o)return o.kind=='book'end
types.Book.record=function(o)return o.record end
types.Actor.isDead=function(o)return o.dead==true end
types.NPC.isWerewolf=function(o)return o.wolf==true end
types.Item.isCarriable=function(o)return not o.uncarriable end
local input={KEY={F=33},getKeyName=function()return 'F'end,registerTriggerHandler=function(name,fn)
 assert(name=='ToggleWeapon');state.trigger=fn end}
local ui={create=function(layout)
 local p={layout=layout};function p:destroy()self.destroyed=true end
 state.prompts[#state.prompts+1]=p;return p end}
local modules={['openmw.animation']={},['openmw.async']={callback=function(_,fn)return fn end},
 ['openmw.camera']={MODE={FirstPerson=1,ThirdPerson=2},getMode=function()return state.cameraMode end,
  getPosition=function()return state.cameraPosition end,viewportToWorldVector=function()return vec(0,1)end,
  getThirdPersonDistance=function()return state.thirdDistance end},
 ['openmw.core']={l10n=function()return function(k)return k end end,getGMST=function()return 192 end,
  getRealTime=function()return state.now end,isWorldPaused=function()return state.paused end,
  sendGlobalEvent=function(name,data)state.events[#state.events+1]={name=name,data=data}end},
 ['openmw.input']=input,['openmw.interfaces']=I,['openmw.self']=player,
 ['openmw.nearby']={asyncCastRenderingRay=function(cb)state.rays[#state.rays+1]=cb end,
  castRenderingRay=function(_,_,options)
   assert(not state.inUpdate,'synchronous rendering ray ran in onUpdate')
   assert(options.ignore==player.object);state.syncCasts=state.syncCasts+1
   return state.syncHit or {}
  end},
 ['openmw.storage']={playerSection=function()return {get=function()end,getCopy=function()end}end},
 ['openmw.types']=types,['openmw.ui']=ui,['openmw.util']={vector2=vec},
 ['scripts.Requiem.context_ui']={promptLayout=function(key,action)return {key=key,action=action}end},
 ['scripts.Requiem.item_picker_ui']={unregisterKeyboardMenu=function()end,hideTooltip=function()end},
 ['scripts.Requiem.guard_common']={},['scripts.Requiem.security_rules']={},
 ['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}}
for name,value in pairs(modules)do package.loaded[name]=value end
local controller=dofile('scripts/Requiem/context_actions_player.lua')
local update=controller.engineHandlers.onUpdate
controller.engineHandlers.onUpdate=function(dt)
 state.inUpdate=true;update(dt);state.inUpdate=false
end
local function ray(object)
 local cb=assert(table.remove(state.rays,1));cb({hitObject=object})
end
controller.engineHandlers.onInit();controller.engineHandlers.onUpdate(.1);ray(npc)
assert(state.captured and state.prompts[#state.prompts].layout.action=='ContextPickpocketAction')
state.trigger();assert(state.open==0 and #state.rays==1,'F must recheck the aimed object')
ray(npc);assert(state.open==1 and state.captured and state.prompts[#state.prompts].destroyed)
controller.engineHandlers.onUpdate(.1);assert(not state.captured)
-- Cached HUD must not open after the player turns the crosshair away.
state.mode=nil;controller.engineHandlers.onUpdate(.1);ray(npc)
state.trigger();ray(nil);assert(state.open==1 and not state.captured)
controller.engineHandlers.onUpdate(.1);ray(npc)
state.trigger();state.eligible=false;ray(nil);assert(state.open==1 and not state.captured)
-- Unlike static-object hints, pockets have no grace after the ray misses.
state.eligible=true;controller.engineHandlers.onUpdate(.1);ray(npc)
controller.engineHandlers.onUpdate(.05);ray(nil);assert(not state.captured)
-- A UI opened while the input ray was pending must be preserved.
controller.engineHandlers.onUpdate(.1);ray(npc);state.trigger();state.mode='Dialogue';ray(npc)
assert(state.open==1 and state.mode=='Dialogue')
controller.engineHandlers.onLoad();assert(not state.captured)
state.mode=nil;controller.engineHandlers.onUpdate(.1);ray(npc);state.trigger()
controller.engineHandlers.onLoad();ray(npc);assert(state.open==1)
-- The optional card samples the actual existing owner in its render frame,
-- before drawing any rows, without waiting for the periodic HUD scan.
controller.engineHandlers.onLoad();state.mode=nil;state.rays={};state.eligible=true
local api=controller.interface
state.syncHit={hitObject=npc}
api.setWorldCardActive(true)
local standalone=#state.prompts
assert(api.refreshWorldPrompt(npc) and api.getWorldPrompt(npc).action=='ContextPickpocketAction'
 and state.captured and #state.rays==0 and #state.prompts==standalone,
 'same-frame acquisition delayed the action/controls or duplicated its standalone HUD')
state.trigger();assert(#state.rays==1)
api.refreshWorldPrompt(npc);ray(npc)
assert(state.open==2,'frame refresh cancelled the independent F revalidation callback')
-- A queued asynchronous HUD result cannot replace the newer frame receipt.
controller.engineHandlers.onLoad();state.mode=nil;state.rays={}
controller.engineHandlers.onUpdate(.1);assert(#state.rays==1)
api.setWorldCardActive(true);api.refreshWorldPrompt(npc)
ray(nil)
assert(api.getWorldPrompt(npc) and state.captured,'old asynchronous miss replaced the current frame target')
controller.engineHandlers.onUpdate(.01);assert(#state.rays==0,'periodic scan duplicated a fresh frame scan')
controller.engineHandlers.onUpdate(.1);assert(#state.rays==1,'ordinary async scanning did not resume without frame refresh')
ray(npc)
-- Match the frame ray to the native focus; never offer a different ray's action.
local other={position=vec(0,100,0),recordId='other',isValid=function()return true end}
state.syncHit={hitObject=other};api.refreshWorldPrompt(other)
assert(not api.getWorldPrompt(other) and not state.captured,'previous NPC action survived a new native target')
state.syncHit={hitObject=npc};api.refreshWorldPrompt(other)
assert(not api.getWorldPrompt(npc),'mismatched native/ray target acquired a foreign action')
local casts=state.syncCasts
state.mode='Dialogue';assert(not api.refreshWorldPrompt(npc));state.mode=nil
state.paused=true;assert(not api.refreshWorldPrompt(npc));state.paused=false
assert(not api.refreshWorldPrompt(nil))
assert(not api.refreshWorldPrompt({isValid=function()return false end}))
assert(state.syncCasts==casts,'guarded UI/pause/invalid calls cast a rendering ray')
-- Miss grace follows elapsed real time rather than charging a scan interval
-- on every render frame. Keep the normal async owner for native-less contexts.
controller.engineHandlers.onLoad();state.now=10
local anvil={position=vec(0,100,0),recordId='anvil',isValid=function()return true end}
state.syncHit={hitObject=anvil};api.setWorldCardActive(true);api.refreshWorldPrompt(anvil)
assert(api.getWorldPrompt(anvil).action=='ContextSmithingAction')
state.syncHit={}
for n=1,5 do
 state.now=10+n*.01;api.refreshWorldPrompt(anvil)
 assert(api.getWorldPrompt(anvil) and api.getWorldPrompt(anvil).fading,'frame scan shortened miss grace')
end
state.now=10.21;api.refreshWorldPrompt(anvil)
assert(not api.getWorldPrompt(anvil),'frame miss grace did not expire')
api.setWorldCardActive(false);controller.engineHandlers.onLoad();state.rays={}
controller.engineHandlers.onUpdate(.1);ray(npc)
assert(api.getWorldPrompt(npc) and state.captured,'unmodified ordinary async input route failed after release/load')
-- Native focus is authoritative for the focused book's display. A render-phase
-- miss must not remove Read while the engine still identifies that same book.
controller.engineHandlers.onLoad();state.rays={}
local book={kind='book',recordId='world-book',record={},position=vec(0,130,0),enabled=true,count=1,
 isValid=function()return true end}
ui._requiemWorldTooltips={version=1,getTarget=function(owner)assert(owner==player);return state.nativeFocus end}
state.nativeFocus=book;state.syncHit={hitObject=book,hitPos=book.position}
api.setWorldCardActive(true);api.refreshWorldPrompt(book)
assert(api.getWorldPrompt(book).action=='ContextBookReadAction')
state.syncHit={hitObject=other};state.now=state.now+.21;api.refreshWorldPrompt(book)
assert(api.getWorldPrompt(book) and api.getWorldPrompt(book).action=='ContextBookReadAction',
 'auxiliary ray miss removed Read from a still native-focused book')
local reads=#state.events
state.trigger()
assert(#state.rays==1 and #state.events==reads,'display fallback opened a reader without fresh F validation')
ray(other);assert(#state.events==reads,'native display fallback bypassed a fresh input-ray miss')
api.refreshWorldPrompt(book);state.trigger();api.refreshWorldPrompt(book)
ray(book)
assert(#state.events==reads+1 and state.events[#state.events].name=='RequiemBookRead'
 and state.events[#state.events].data.item==book,'book F revalidation was lost across frame display refresh')
state.nativeFocus=other;state.now=state.now+.21;api.refreshWorldPrompt(book)
assert(not api.getWorldPrompt(book),'unconfirmed native book bypassed aim validation')
state.nativeFocus=book;book.record.mwscript='quest';state.now=state.now+.21;api.refreshWorldPrompt(book)
assert(not api.getWorldPrompt(book),'native display fallback bypassed quest-book policy')
book.record.mwscript=nil;book.position=vec(0,250,0);state.now=state.now+.21;api.refreshWorldPrompt(book)
assert(not api.getWorldPrompt(book),'native display fallback allowed remote reading')
book.recordId='anvil';state.now=state.now+.21;api.refreshWorldPrompt(book)
assert(not api.getWorldPrompt(book),'book display fallback admitted a different contextual action')
book.recordId='world-book'
-- The native orbit metric starts at the tracked head, not at the actor's feet.
-- This book is at normal activation depth180, but >192 from the feet and680
-- from a camera500 behind the head.
state.cameraMode=2;state.thirdDistance=500;state.cameraPosition=vec(0,-500,100)
book.position=vec(0,180,100);state.syncHit={hitObject=book,hitPos=book.position}
state.now=state.now+.01;api.refreshWorldPrompt(book)
assert((book.position-player.position):length()>192 and api.getWorldPrompt(book),
 'third-person head-height compensation rejected a native-reachable book')
state.trigger();ray(book)
assert(state.events[#state.events].data.item==book and state.events[#state.events].data.reach>192)
book.position=vec(0,193,100);state.syncHit={hitObject=book,hitPos=book.position}
state.now=state.now+.21;api.refreshWorldPrompt(book)
assert(not api.getWorldPrompt(book),'third-person orbit compensation extended native activation depth')
local far=api.refreshWorldPrompt(book)
assert(far.action=='ContextBookReadAction' and far.disabled and far.outOfRange and not state.captured,
 'out-of-reach Read vanished or retained input authority')
local pending=#state.rays;state.trigger();assert(#state.rays==pending,'disabled preview dispatched F')
-- Native-confirmed render disagreements preserve every supported descriptor,
-- not just books, without granting the preview an actual F target.
state.cameraMode=1;state.thirdDistance=0;state.cameraPosition=vec(0,0,0)
state.nativeFocus=anvil;state.syncHit={hitObject=other};state.now=state.now+.3
local display=api.refreshWorldPrompt(anvil)
assert(display and display.action=='ContextSmithingAction' and not display.disabled and not api.getWorldPrompt(anvil),
 'verified native station did not retain its display-only descriptor')
anvil.position=vec(0,321,0)
display=api.refreshWorldPrompt(anvil)
assert(display.disabled and display.outOfRange and not api.getWorldPrompt(anvil) and not state.captured,
 'station preview bypassed configured reach')
-- A native-less station has the same actual reach as its card and books.
controller.engineHandlers.onLoad();state.rays={};state.nativeFocus=nil
anvil.position=vec(0,250,0);controller.engineHandlers.onUpdate(.1);ray(anvil)
assert(not api.getWorldPrompt(anvil),'station retained its former separate 320-unit reach')
anvil.position=vec(0,180,0);controller.engineHandlers.onUpdate(.1);ray(anvil)
assert(api.getWorldPrompt(anvil).activationInRange==true,'station did not acquire at common reach')
-- All F actions, including smithing, revalidate the common range on input.
local hubs=0;I.RequiemSmithingUpgrade={openHub=function()hubs=hubs+1 end}
state.trigger();assert(#state.rays==1);anvil.position=vec(0,193,0);ray(anvil)
assert(hubs==0 and not state.captured,'stale station card dispatched beyond common reach')
anvil.position=vec(0,192,0);controller.engineHandlers.onUpdate(.1);ray(anvil)
state.trigger();ray(anvil);assert(hubs==1,'common-range station action failed')
report('PASS: same-frame acquisition, native-book display coherence, elapsed miss grace, independent F revalidation, stale async rejection and ordinary fallback/guards')
