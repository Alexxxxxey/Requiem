-- Exercise the production classifier for every owned context family. A display
-- preview ignores reach alone; it never becomes the actual context target.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local source=read('scripts/Requiem/context_actions_player.lua')
local mt={};local function v(x)return setmetatable({x=x},mt)end
mt.__sub=function(a,b)return v(a.x-b.x)end
mt.__add=function(a,b)return v(a.x+b.x)end
mt.__mul=function(a,n)return v(a.x*n)end
mt.__index={length=function(a)return math.abs(a.x)end,normalize=function()return v(1)end}
local cameraAt,orbit=v(0),0
local camera={MODE={FirstPerson=1},getMode=function()return orbit==0 and 1 or 2 end,
 getThirdPersonDistance=function()return orbit end,getPosition=function()return cameraAt end,
 viewportToWorldVector=function()return v(1)end}
local self={position=v(0)}
local I={UI={getMode=function()end,isHudVisible=function()return true end}}
package.loaded['openmw.camera']=camera;package.loaded['openmw.self']=self
package.loaded['openmw.interfaces']=I;package.loaded['openmw.ui']={};package.loaded['openmw.nearby']={}
package.loaded['openmw.util']={vector2=function()return {}end}
local commonLimit=192
package.loaded['openmw.core']={getGMST=function()return commonLimit end}
local focus=require('scripts.Requiem.world_focus')
local perk,probe,setting=true,true,true
local env=setmetatable({self=self,I=I,core={getGMST=function()return 192 end},contextCfg={},smithCfg={forgeDistance=320},
 CHOICE_TARGET_MAX_EXTRA=48,number=function(x,y)return tonumber(x)or y end,
 validObject=function(o)return o and not o.invalid end,lower=function(s)return s end,
 bookReadRules={canReadWorld=function(o)return o.kind=='book' and not o.scripted end},
 Container={objectIsInstance=function(o)return o.kind=='container'end},Door={objectIsInstance=function(o)return o.kind=='door'end},
 Apparatus={objectIsInstance=function(o)return o.kind=='alchemy'end},
 takingWouldBeOwnershipCrime=function(o)return o.stolen end,
 smithingStation=function(o)if o.kind=='smithing'then return {kind=o.kind,object=o}end end,
 configuredContextTarget=function(o,kind)if o.kind==kind then return {kind=kind,object=o}end end,
 lockDetail=function(o)return o.locked and 'Novice' or nil end,detectedTrap=function(o)return o.detected end,
 knownSafeLockable=function(o)return o.safe end,suppressDoorInspectionInSettlement=function()return false end,
 canOfferTrapInspection=function()return setting and perk and probe end,
 trapDisarmContextActionEnabled=function()return setting end,hasSecurityRootPerk=function()return perk end,
 hasUsableProbeInInventory=function()return probe end}, {__index=_G})
local function install(name,nextName)
 local body=assert(source:match('(local function '..name..'%b().-)\nlocal function '..nextName))
 local fn=assert(loadstring(body..'\nreturn '..name));setfenv(fn,env);return fn()
end
env.withinContextUseDistance=install('withinContextUseDistance','settingEnabled')
env.withinBookReadDistance=install('withinBookReadDistance','targetFromRayResult')
local classify=install('targetFromRayResult','rayEndpoints')
local endpoints=install('rayEndpoints','targetSame')
for _,cameraOrbit in ipairs({0,500})do
 orbit=cameraOrbit;cameraAt=v(-orbit)
 local from,to=endpoints();assert(from.x==-orbit and to.x==commonLimit,'shared search clipped from third person')
 for _,kind in ipairs({'book','container','door','alchemy','smithing','cooking','enchanting'})do
  local reach=commonLimit
  local object={kind=kind,recordId=kind,position=v(reach)}
  local result={hitObject=object,hitPos=object.position}
  assert(classify(result) and not classify(result,true).disabled,'in-range context refused: '..kind)
  assert(classify(result).activationInRange==true,'ordinary card reach was not reported: '..kind)
  object.position=v(reach+.01);result.hitPos=object.position
  assert(not classify(result),'actual reach extended: '..kind)
  local display=classify(result,true)
  assert(display and display.disabled and display.outOfRange and display.rangeLimited,'range removed a row: '..kind)
 end
end
orbit=0;cameraAt=v(0)
local chest={kind='container',recordId='chest',position=v(400),detected=true}
local hit={hitObject=chest,hitPos=chest.position}
assert(classify(hit,true).kind=='trap-disarm')
for _,gate in ipairs({'perk','probe','setting'})do
 perk,probe,setting=gate~='perk',gate~='probe',gate~='setting'
 assert(not classify(hit,true),'range preview bypassed trap '..gate)
end
perk,probe,setting=true,true,true
local apparatus={kind='alchemy',recordId='tool',position=v(400),stolen=true}
assert(not classify({hitObject=apparatus,hitPos=apparatus.position},true),'preview bypassed ownership')
I.RequiemSmithingUpgrade={isPortableMode=function()return true end}
assert(not classify({hitObject={kind='smithing',recordId='forge',position=v(400)}},true),'preview bypassed portable mode')
-- Furniture keeps its own body-centre distance and non-distance clearance rule.
-- Execute the actual describe closures, not the classifier's mock admission.
local chairSource=read('scripts/Requiem/chair_actor.lua')
local chair={position=v(193)}
local blocked=false
local furnitureEnv=setmetatable({player=true,self={getBoundingBox=function()return {center=v(0)}end},
 focus=focus,core={getGMST=function()return 192 end},types={Player={CONTROL_SWITCH={Controls=1},getControlSwitch=function()return true end}},
 motion={profile=function(o)return o==chair and {titleKey='Chair'}end,seat=function()return not blocked and {} or nil end},
 L=function(k)return k end},{__index=_G})
local describe=assert(chairSource:match('(local function describe%b().-)\nreturn {interfaceName'))
local fn=assert(loadstring(describe..'\nreturn describe'));setfenv(fn,furnitureEnv);describe=fn()
assert(not describe(chair,chair.position),'actual chair reach extended')
local title,allowed,tooFar=describe(chair,chair.position,true)
assert(title=='Chair' and allowed and tooFar)
blocked=true;title,allowed,tooFar=describe(chair,chair.position,true)
assert(title and not allowed and tooFar,'preview bypassed seat clearance')
-- Smithing's own scanner/input uses that same compensated distance and limit.
local stationSource=read('scripts/Requiem/smithing_upgrade.lua')
local station={recordId='forge',position=v(192),isValid=function()return true end}
local stationEnv=setmetatable({cfg={forgeDistance=320,forgeRecordIdPatterns={'forge'}},
 matchPatternList=function(id,patterns)for _,p in ipairs(patterns)do if id:find(p,1,true)then return p end end end}, {__index=_G})
local body=assert(stationSource:match('(local function stationFromRayResult%b().-)\n%-%- Synchronous rendering rays'))
fn=assert(loadstring(body..'\nreturn stationFromRayResult,stationRayEndpoints'));setfenv(fn,stationEnv)
local stationFrom,stationRay=fn()
orbit=500;cameraAt=v(-500)
assert(stationFrom({hitObject=station,hitPos=station.position}))
station.position=v(193);assert(not stationFrom({hitObject=station,hitPos=station.position}))
local from,to=stationRay();assert(from.x==-500 and to.x==commonLimit)
-- The actual trap-event owner rechecks the same surface after chooser/equip
-- delay, not a separate radius around the large object's reference origin.
orbit=0;cameraAt=v(0)
local trapSource=read('scripts/Requiem/security_hidden_traps_player.lua')
local checked=0
local target={position=v(400),isValid=function()return true end}
local root,busy=true,false
local trapEnv=setmetatable({cfg={enabled=true,debugLogging=false},self=self,
 inspectionView={busy=function()return busy end},
 util={vector3=function()return v(0)end},LOCKABLE={objectIsInstance=function()return true end},
 require=function(name)
  if name=='scripts.Requiem.security_tools' then return {carried=function(_,p,kind)return p=='probe' and kind=='probe'end}end
  return require(name)
 end,hasSecurityRootPerk=function()return root end,
 show=function()end,requestHideIfNativeUnknown=function()end,objectId=function()return 'test'end,
 getTrap=function()return ''end,trapId=function()return ''end,
 inspect=function(o)assert(o==target);checked=checked+1 end}, {__index=_G})
local body=assert(trapSource:match('(local function contextInspect%b().-)\nlocal function contextDisarm'))
local chunk=assert(loadstring(body..'\nreturn contextInspect'));setfenv(chunk,trapEnv)
local inspect=chunk()
inspect({object=target,probe='probe',hitOffset=v(-220)});assert(checked==1,'trap event rejected a reachable surface with a distant origin')
busy=true;inspect({object=target,probe='probe',hitOffset=v(-220)})
assert(checked==1,'a busy probe gesture admitted another inspection');busy=false
target.position=v(413);inspect({object=target,probe='probe',hitOffset=v(-220)});assert(checked==1,'delayed trap event exceeded common reach')
target.position=v(400);root=false;inspect({object=target,probe='probe',hitOffset=v(-220)});assert(checked==1,'common reach bypassed trap training')
-- Aimed alchemy apparatus retains the same admitted surface when the laboratory
-- lists tools. The unrelated nearby-tool discovery radius remains separate.
local alchemySource=read('scripts/Requiem/alchemy_mvp_player.lua')
local apparatus={position=v(400),recordId='tool'}
local alchemyEnv=setmetatable({self=self,worldContextActivator=apparatus,worldContextHitOffset=v(-220),
 validObject=function()return true end,Apparatus={objectIsInstance=function()return true end},
 lower=function(id)return id end,apparatusRecord=function()return {name='Mortar',quality=1}end,
 texture=function()end,cfg={worldLaboratoryRadius=240}}, {__index=_G})
body=assert(alchemySource:match('(local function worldApparatusInfo%b().-)\nlocal function sanitizeWorldApparatus'))
chunk=assert(loadstring(body..'\nreturn worldApparatusInfo'));setfenv(chunk,alchemyEnv)
local apparatusInfo=chunk()
assert(apparatusInfo(apparatus),'laboratory discarded a reachable aimed tool because of its origin')
apparatus.position=v(413);assert(not apparatusInfo(apparatus),'laboratory exceeded common aimed-tool reach')
commonLimit=256
I.RequiemSmithingUpgrade=nil
assert(focus.withinReach(v(256)) and not focus.withinReach(v(257)))
for _,kind in ipairs({'book','container','door','alchemy','smithing','cooking','enchanting'})do
 local o={kind=kind,recordId=kind,position=v(256)}
 assert(classify({hitObject=o,hitPos=o.position}),'GMST change missed '..kind)
 o.position=v(257);assert(not classify({hitObject=o,hitPos=o.position}),'extra distance survived for '..kind)
end
print('PASS: all owned range previews, one live GMST limit in FP/TP, trap gates, ownership, portable smithing, real seat clearance and smithing input metric')
