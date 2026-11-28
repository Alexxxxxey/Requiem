-- Actual controller branches with a delayed payment authority; not gameplay.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local src=read('scripts/Requiem/casting_controller_player.lua')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local id='requiem_alt_levitation'
local item={recordId='requiem_scroll_levitation',count=3}
function item:isValid() return self.count > 0 end
local selectedItem=item
local selectedSpell=nil
local stance=true
local alive=true
local animated=true
local effect=false
local phase='none'
local context=nil
local serial=0
local requests,paid,confirmed,native=0,0,0,0
local callback=nil
local handlers={}
local I={}
local env
local function matches(source)return context and source and source.token==context.source.token end
local api={}
function api.selected()
 if selectedItem==item and item.count>0 then return {item=item,recordId=item.recordId,spellId=id} end
end
function api.begin(_,held)
 assert(not context)
 assert(held()==true, 'PLAYER begin validates the physical hold before returning its source')
 serial=serial+1
 local source={kind='scroll',token=serial,recordId=item.recordId}
 context={source=source,held=held};phase='preparing'
 return source
end
function api.isCurrentSource(source)
 return matches(source) and context.held() and (selectedItem==item or
  ((phase=='paid' or phase=='active') and selectedItem==nil and selectedSpell==nil)) or false
end
function api.isActiveSource(source)return api.isCurrentSource(source) and (phase=='paid' or phase=='active')end
function api.isPendingSource(source)return matches(source) and phase=='waiting'end
function api.requestActivation(source,cb)
 assert(api.isCurrentSource(source) and phase=='preparing')
 requests=requests+1;phase='waiting';callback=cb;return true
end
function api.confirmActivated(source)assert(api.isActiveSource(source));confirmed=confirmed+1;phase='active';return true end
function api.finish(source)
 if matches(source) then context=nil;phase='none' end
end
api.cancel=api.finish
local function pay()
 assert(callback and context and phase=='waiting')
 item.count=item.count-1;paid=paid+1;phase='paid'
 if item.count==0 then selectedItem=nil;stance=false end
 local cb=callback;callback=nil;cb(true)
end
I.RequiemChannelScrolls=api
I.RequiemDetectChannel={
 canStart=function()return true end,cancelPreparation=function()end,
 setExternalActive=function(active,reason,provider,options)
  assert(provider==id)
  if active then assert(options and api.isActiveSource(options.castSource));effect=true;return true end
  effect=false
  if I.RequiemCastingController.channelStopped then I.RequiemCastingController.channelStopped(provider,reason) end
  return true
 end,isActive=function()return effect end,
}
I.RequiemChannelAnimation={isActive=function()return animated end,getPhase=function()return animated and 'hold' or 'none' end}
env=setmetatable({castVfx={release=function()end},profiles=profiles,I=I,Actor={canMove=function()return alive end,
 STANCE={Nothing=0,Spell=1},getStance=function()return stance and 1 or 0 end,
 getSelectedEnchantedItem=function()return selectedItem end},self={},cfg={},
 castingStatus={blocksMagic=function()return false end,magicAttempt=function()return true end,blocksSpell=function()return false end,castTimeMultiplier=function()return 1 end},
 lower=function(v)return tostring(v or ''):lower()end,number=function(v,d)return tonumber(v) or d end,
 selectedSpellId=function()return selectedSpell end,spellStance=function()return stance end,
 selectedStaffEnchantment=function()return false end,
 empoweredForReady=function()return false end,requiemDebugEnabled=function()return false end,
 setCastMode=function(mode)env.currentCastMode=mode end,
 startCastingVfx=function()end,stopCastingVfx=function()end,
 startPreparationAnimation=function()return animated end,preparationAnimationReady=function()return animated end,
 stopPreparationAnimation=function()return true end,startPreparedWindupSound=function()end,stopPreparedAudio=function()end,
 setRitualMovementLocked=function()end,osscApiReady=function()return true end,
 triggerOssc=function()native=native+1;error('scroll entered OSSC native cast')end,
 ui={showMessage=function()end},L=function(k)return k end,reflectCfg={},telekinesisCfg={},detectLifeCfg={},detectObjectsCfg={},
 async={callback=function(_,fn)return fn end},input={bindAction=function(key,fn)handlers[key]=fn end},
},{__index=_G})
env.READY_USE_INPUT='RequiemPreparedUse'
env.gameplayInput=dofile('tools/gameplay_input_test_fixture.lua')(env.I,env.core,env.input)
env.gameplayInput.registerPhysical(env.READY_USE_INPUT,function()return env.rawResolvedUse end)
local function install(first,last)
 local code=assert(src:match('(local function '..first..'%b().-)\nlocal function '..last))
 local fn=assert(loadstring(code..'\nreturn '..first));setfenv(fn,env);env[first]=fn()
end
for _,pair in ipairs({{'channelSpellProvider','channelInterface'},{'channelInterface','setChannel'},
 {'setChannel','startPreparationAnimation'},{'beginChannelPreparation','updateChannelPreparation'},
 {'updateChannelPreparation','resetPressState'},{'resetPressState','beginPress'},{'beginPress','updateHeld'},
 {'updateHeld','endPress'},{'endPress','resetReadyState'},{'resetReadyState','beginReadyPress'},
 {'beginReadyPress','updateReadyHeld'},{'updateReadyHeld','endReadyPress'},{'endReadyPress','applyNativePulse'},
 {'bindReadyAction','setCastMode'}})do install(pair[1],pair[2])end
I.RequiemCastingController={interrupt=function()env.endReadyPress();env.endPress()end}
local stopped=assert(src:match('channelStopped = (function%b().-)%,\n        getMode'))
local loader=assert(loadstring('return '..stopped));setfenv(loader,env);I.RequiemCastingController.channelStopped=loader()
assert(env.bindReadyAction())
local function begin(quick)
 if quick then env.rawQuickCast=true;env.beginPress()
 else assert(handlers.Use(nil,true)==false);env.beginReadyPress() end
end
local function update(quick,dt)if quick then env.updateHeld(dt)else env.updateReadyHeld(dt)end end
local function finish(quick)
 if quick then env.rawQuickCast=false;env.endPress()
 else assert(handlers.Use(nil,false)==false);env.endReadyPress()end
 assert(not effect and context==nil)
end

-- A normal scroll stays under native Use; only this mapped scroll is intercepted.
selectedItem=nil;assert(handlers.Use(nil,true)==true);assert(not env.rawReadyCast)
selectedItem=item
for _,quick in ipairs({false,true})do
 local before=item.count
 begin(quick);update(quick,.1);finish(quick);assert(item.count==before and requests==0)
 begin(quick);animated=false;update(quick,.1);assert(context==nil and not effect and item.count==before)
 animated=true;env.endReadyPress();env.endPress();env.rawReadyCast=false;env.rawQuickCast=false
end

-- Delay GLOBAL confirmation over several held frames. No effect/debit retry.
for index,quick in ipairs({false,true,false})do
 selectedItem=item;selectedSpell=nil;item.count=4-index
 begin(quick);update(quick,.5)
 assert(phase=='waiting' and not effect and requests==index and item.count==4-index)
 update(quick,2);assert(not effect and requests==index)
 pay();assert(effect and phase=='active' and item.count==3-index and confirmed==index)
 for _=1,20 do update(quick,.2)end
 assert(effect and requests==index and paid==index and confirmed==index)
 if index==3 then assert(selectedItem==nil and item.count==0)end
 finish(quick);assert(item.count==3-index)
end
assert(native==0)

-- Releasing while waiting discards the controller owner. A late old receipt
-- must not restart flight or interrupt a subsequent preparation.
item.count=2;selectedItem=item;stance=true;begin(false);update(false,.5)
local late=callback;callback=nil;finish(false)
begin(false);late(true);assert(not effect and context and phase=='preparing')
finish(false)
-- Selection/stance/incapacitation interrupt before payment without native cast.
for _,reason in ipairs({'selection','stance','death'})do
 selectedItem=item;stance=true;alive=true;begin(false);update(false,.1)
 if reason=='selection'then selectedItem={recordId='another_scroll'}
 elseif reason=='stance'then stance=false else alive=false end
 update(false,.1);assert(not effect and context==nil and item.count==2)
 stance=true;alive=true;env.rawReadyCast=false
end
assert(native==0)
print('PASS: actual controller Use/Quick scroll routing, preparation cancellation, async receipt, one debit, last-item hold, release/interruption, no native/OSSC cast, stale callback isolation')
