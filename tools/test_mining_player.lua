local cfg=require('scripts.Requiem.balance_config').mining
local function v(x,y,z)
    local mt={}
    mt.__add=function(a,b)return v(a.x+b.x,a.y+b.y,a.z+b.z)end
    mt.__sub=function(a,b)return v(a.x-b.x,a.y-b.y,a.z-b.z)end
    mt.__mul=function(a,b)return v(a.x*b,a.y*b,a.z*b)end
    return setmetatable({x=x or 0,y=y or 0,z=z or 0,
        length=function(a)return math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z)end,
        normalize=function(a)return a*(1/a:length())end},mt)
end
local actor={id='p'}
local weapon={recordId="miner's pick",kind='weapon',isValid=function()return true end}
local target={recordId='rock_ebony_03',kind='container',isValid=function()return true end}
local other={recordId='rock_diamond_02',kind='container'}
local self={object=actor,position=v(0),rotation={getYaw=function()return 0 end},
    getBoundingBox=function()return {center=v(0,0,10)}end}
local sent,messages,callbacks={}, {}, {}
local now,paused,stance,dead=1,false,1,false
local content={}
package.loaded['openmw.core']={contentFiles={list=content},
    getSimulationTime=function()return now end,isWorldPaused=function()return paused end,
    sendGlobalEvent=function(n,d)sent[#sent+1]={name=n,data=d}end,
    l10n=function()return function(key)return key end end}
package.loaded['openmw.storage']={playerSection=function()return {get=function()return false end}end}
package.loaded['openmw.self']=self
package.loaded['openmw.types']={Actor={EQUIPMENT_SLOT={CarriedRight=1},STANCE={Weapon=1},
    getEquipment=function()return weapon end,getStance=function()return stance end,isDead=function()return dead end},
    Weapon={objectIsInstance=function(o)return o.kind=='weapon'end},
    Container={objectIsInstance=function(o)return o.kind=='container'end}}
local keyHandler
package.loaded['openmw.interfaces']={AnimationController={addTextKeyHandler=function(_,f)keyHandler=f end}}
package.loaded['openmw.async']={callback=function(_,f)return f end}
package.loaded['openmw.util']={vector2=function()return {}end,vector3=v}
package.loaded['openmw.camera']={getPosition=function()return v(0,0,10)end,
    viewportToWorldVector=function()return v(0,1,0)end,getThirdPersonDistance=function()return 100 end}
local rayCount=0
local aimHit,contactHit,renderHit=true,true,true
local aimed,collided,visible=target,target,target
package.loaded['openmw.nearby']={COLLISION_TYPE={World=1,HeightMap=8},castRay=function()
    rayCount=rayCount+1
    if rayCount%2==1 then return {hit=aimHit,hitObject=aimed,hitPos=v(0,100,10)} end
    return {hit=contactHit,hitObject=collided,hitPos=v(0,100,10)}
end,asyncCastRenderingRay=function(cb)callbacks[#callbacks+1]=cb end}
package.loaded['openmw.ui']={showMessage=function(key)messages[#messages+1]=key end}
local runtime=require('scripts.Requiem.mining_player')
local function key(group,text)now=now+1;rayCount=0;keyHandler(group or 'weapononehand',text or 'chop hit')end
local function finish()callbacks[#callbacks]({hit=renderHit,hitObject=visible})end
key();assert(#callbacks==1 and #sent==0);finish()
assert(#sent==1 and sent[1].name=='RequiemMiningHit' and sent[1].data.weapon==weapon and sent[1].data.target==target)
-- Duplicate animation key at the same timestamp is ignored before raycasts.
keyHandler('weapononehand','chop hit');assert(#callbacks==1)
key(nil,'chop min hit');key('spellcast');assert(#callbacks==1)
weapon.recordId='fake_pickaxe';key();assert(#callbacks==1);weapon.recordId="miner's pick"
paused=true;key();paused=false;stance=0;key();stance=1;dead=true;key();dead=false
assert(#callbacks==1)
aimHit=false;key();aimHit=true
collided=other;key();collided=target
contactHit=false;key();contactHit=true
assert(#callbacks==1 and #sent==1)
key();visible=other;finish();visible=target;assert(#sent==1)
key();renderHit=false;finish();renderHit=true;assert(#sent==1)
key();weapon.recordId='iron_sword';finish();weapon.recordId="miner's pick";assert(#sent==1)
key();runtime.engineHandlers.onLoad();finish();assert(#sent==1,'old callback cannot replay after load')
key();finish();assert(#sent==2 and sent[2].data.sequence==1)
local beforeConflict=#callbacks
content[1]='SimplyMining.omwscripts';key();assert(#callbacks==beforeConflict)
runtime.engineHandlers.onUpdate();assert(messages[#messages]=='MiningSimplyMiningConflict')
local m=#messages;runtime.engineHandlers.onUpdate();assert(#messages==m,'warn only once per load')
content[1]=nil
-- Automatic and manual requests both use the same guarded global fixture event.
package.loaded['openmw.nearby'].castRay=function()return {hit=true,hitPos=v(0,110,0)}end
assert(cfg.testVein.enabled==false,'automatic test ore is disabled in shipped config')
local beforeDisabled=#sent
runtime.engineHandlers.onUpdate();assert(#sent==beforeDisabled)
cfg.testVein.enabled=true -- Exercise the optional developer fixture explicitly.
runtime.engineHandlers.onUpdate();assert(sent[#sent].name=='RequiemMiningTestVein' and not sent[#sent].data.manual)
local n=#sent;runtime.engineHandlers.onUpdate();assert(#sent==n)
runtime.engineHandlers.onConsoleCommand(nil,'lua rqmining')
assert(sent[#sent].name=='RequiemMiningTestVein' and sent[#sent].data.manual)
cfg.testVein.enabled=false
print('mining contact/player: PASS (mocked OpenMW; native gameplay untested)')
