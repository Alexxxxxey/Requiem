-- Actual contextual target/label/control/layout branches, mocked engine surface.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local src=read('scripts/Requiem/context_actions_player.lua')
local settings,perk,probe,detected,safe,locked=true,true,true,false,false,true
local object={recordId='door',id='door'}
local captured=0
local env=setmetatable({contextCfg={},smithCfg={},CHOICE_TARGET_MAX_EXTRA=0,
 bookReadRules={canReadWorld=function()return false end},
 validObject=function()return true end,lower=function(v)return v end,pcall=pcall,
 lockDetail=function()return locked and 'Lock: Novice' or nil end,
 withinContextUseDistance=function()return true end,
 smithingStation=function()end,configuredContextTarget=function()end,
 I={},Container={objectIsInstance=function()return false end},Door={objectIsInstance=function()return true end},
 Apparatus={objectIsInstance=function()return false end},
 detectedTrap=function()return detected end,knownSafeLockable=function()return safe end,
 trapDisarmContextActionEnabled=function()return settings end,hasSecurityRootPerk=function()return perk end,
 hasUsableProbeInInventory=function()return probe end,
 canOfferTrapInspection=function()return settings and perk and probe end,
 suppressDoorInspectionInSettlement=function()return false end,
 captureControls=function()captured=captured+1 end,releaseControls=function()captured=0 end,
 localized=function(_,_,fallback)return fallback end},{__index=_G})
local function install(name,nextName)
 local chunk=assert(src:match('(local function '..name..'%b().-)\nlocal function '..nextName))
 local f=assert(loadstring(chunk..'\nreturn '..name));setfenv(f,env);return f()
end
local target=install('targetFromRayResult','rayEndpoints')
local refresh=install('refreshControls','playerRecordId')
local labels=install('promptLabels','showPrompt')
for _,s in ipairs({false,true})do for _,p in ipairs({false,true})do for _,q in ipairs({false,true})do
 settings,perk,probe=s,p,q
 for _,d in ipairs({false,true})do
  detected=d;locked=true;safe=false
  local t=target({hitObject=object});assert(t and t.detail=='Lock: Novice')
  local action=s and p and q
  assert(t.kind==(action and (d and 'trap-disarm' or 'container') or 'lock-info'))
  env.target=t;captured=0;refresh();assert((captured>0)==action)
  local verb,detail=labels(t);assert((verb~=nil)==action and detail==t.detail)
  locked=false;t=target({hitObject=object});assert((t~=nil)==action)
 end
end end end
locked=true;safe=true;detected=false
assert(target({hitObject=object}).kind=='lock-info')
env.contextCfg.enabled=false;assert(target({hitObject=object}).kind=='lock-info')
locked=false;assert(target({hitObject=object})==nil)
local uiSrc=read('scripts/Requiem/context_ui.lua')
local layoutSource=assert(uiSrc:match('(function M.promptLayout.-)\nlocal function choiceRow'))
local uenv=setmetatable({M={keycap=function()return {key=true}end},
 promptStyle=require('scripts.Requiem.balance_config').uiPresentation.contextPrompt,
 textLayout=function(text)return {text=text}end,
 ui={TYPE={Flex=1},ALIGNMENT={Center=1},content=function(x)return x end},util={vector2=function(x,y)return {x,y}end}},{__index=_G})
local f=assert(loadstring(layoutSource));setfenv(f,uenv);f()
assert(#uenv.M.promptLayout('F',nil,'Lock: Novice').content==1)
assert(#uenv.M.promptLayout('F','Inspect','Lock: Novice').content==2)
print('PASS: locked detail across all setting/perk/probe combinations; gated inspect/disarm; known-safe and disabled actions; unlocked cleanup; passive HUD has no key/action or combat capture')
-- Execute the actual delegation interface/onFrame against the existing labels.
local iface=assert(src:match('interface=(%b{})'))
local frame=assert(src:match('(local function onFrame%b().-)\nlocal function reset'))
local shown,hidden,now=0,0,100
local current={kind='container',object=object,detail='Lock: Novice'}
local e=setmetatable({target=current,missTime=0,validObject=function(o)return o==object end,
 worldPrompt=function(t,fading)
 local action,detail=labels(t);return {object=t.object,action=action,detail=detail,fading=fading==true}
 end,promptLabels=labels,number=function(v,f)return tonumber(v) or f end,contextCfg={presentationLeaseSeconds=.2},
 core={getRealTime=function()return now end,isWorldPaused=function()return false end},
 I={UI={getMode=function()return nil end}},input={},
 destroyPrompt=function()hidden=hidden+1 end,showPrompt=function()shown=shown+1 end,
 takingWouldBeOwnershipCrime=function()return false end},{__index=_G})
local survival=assert(src:match('(local function survivalOwnsPrimary%b().-)\nlocal function showPrompt'))
local fn=assert(loadstring('local worldCardUntil,promptDelegated=0,false\nlocal survivalPromptHidden=false\n'..survival..'\n'..frame..'\nreturn '..iface..',onFrame'))
setfenv(fn,e);local api,onFrame=fn()
api.setWorldCardActive(true);assert(api.isWorldCardActive() and hidden==1)
assert(api.getWorldPrompt(object).detail=='Lock: Novice' and api.getWorldPrompt({})==nil)
assert(api.getWorldPrompt(nil).object==object,'context reach fallback lost the real target')
assert(api.getWorldPrompt(nil).fading==false,'fresh context was marked as fading')
e.missTime=.05
assert(api.getWorldPrompt(nil).object==object and api.getWorldPrompt(nil).fading==true,
 'context miss grace did not distinguish its retained target from fresh presence')
e.missTime=0
onFrame();assert(shown==0,'leased prompt duplicated the world card')
now=now+.21;onFrame();assert(shown==1 and not api.isWorldCardActive(),'failed/removed renderer did not restore the context prompt')
api.setWorldCardActive(true);e.choice={};assert(api.getWorldPrompt(object)==nil)
e.choice=nil;api.setWorldCardActive(false);onFrame();assert(shown==2)
e.I.RequiemSunsDuskCompat={hasWorldPrimaryAction=function()return true end}
assert(api.getWorldPrompt(object)==nil,'two different F prompts advertised on one object')
onFrame();assert(hidden>=2)
local run=assert(src:match('(local function runContextAction%b().-)\ninput.registerTriggerHandler'))
local rf=assert(loadstring(survival..'\n'..run..'\nreturn runContextAction'));setfenv(rf,e)
local opened=0;e.I.RequiemCooking={open=function()opened=opened+1 end}
e.target={kind='cooking',object=object};rf()();assert(opened==0,'one F press dispatched both mod owners')
e.I.RequiemSunsDuskCompat=nil
e.self={object=object}
local callback
e.rayEndpoints=function()return 0,1 end
e.nearby={asyncCastRenderingRay=function(fn)callback=fn end}
e.async={callback=function(_,fn)return fn end}
e.targetFromRayResult=function()return {kind='cooking',object=object}end
rf()();assert(callback and opened==0,'cooking skipped fresh input validation');callback({hitObject=object})
assert(opened==1,'ordinary Requiem cooking stopped working')
print('PASS actual context presentation lease, exact-object matching, farther-context fallback, chooser suppression and automatic prompt recovery')
