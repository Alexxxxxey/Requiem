-- Exercise the real player adapter against the installed public callback contract.
local cfg=require('scripts.Requiem.balance_config').mining
local previousFixture=cfg.testVein.enabled;cfg.testVein.enabled=false
local function vector(x)
    return setmetatable({x=x or 0,length=function(o)return math.abs(o.x)end},
        {__sub=function(a,b)return vector(a.x-b.x)end})
end
local now,enabled,paused,dead=1,true,false,false
local messages,sent={},{}
local weapon={recordId="miner's pick",kind='weapon',isValid=function()return true end}
local target={recordId='rock_ebony_03',kind='container',isValid=function()return true end}
local actor={id='player'}
local I={}
local keyHandler
I.AnimationController={addTextKeyHandler=function(_,fn)keyHandler=fn end}
package.loaded['openmw.interfaces']=I
package.loaded['openmw.core']={contentFiles={list={'Impact Effects.omwscripts'}},
    getSimulationTime=function()return now end,isWorldPaused=function()return paused end,
    sendGlobalEvent=function(name,data)sent[#sent+1]={name=name,data=data}end,
    l10n=function()return function(key)return key end end}
package.loaded['openmw.self']={object=actor,getBoundingBox=function()return {center=vector(0)}end}
package.loaded['openmw.storage']={playerSection=function(name)
    assert(name=='Settings_impacteffects');return {get=function(_,key)assert(key=='enable');return enabled end}end}
package.loaded['openmw.types']={Actor={EQUIPMENT_SLOT={CarriedRight=1},STANCE={Weapon=1},
    getEquipment=function()return weapon end,getStance=function()return 1 end,isDead=function()return dead end},
    Weapon={objectIsInstance=function(o)return o.kind=='weapon'end},
    Container={objectIsInstance=function(o)return o.kind=='container'end}}
package.loaded['openmw.nearby']={castRay=function()error('active Impact route must not do a second raycast')end,
    asyncCastRenderingRay=function()error('active Impact route must not duplicate rendering ray')end}
local camera={}
package.loaded['openmw.camera']=camera
package.loaded['openmw.async']={}
package.loaded['openmw.util']={}
package.loaded['openmw.ui']={showMessage=function(key)messages[#messages+1]=key end}
local runtime=require('scripts.Requiem.mining_player')
local callback,registrations
registrations=0
-- Optional provider appears after Requiem in the real content order.
I.impactEffects={version=107,addHitObjectHandler=function(fn)registrations=registrations+1;callback=fn end}
runtime.engineHandlers.onUpdate();runtime.engineHandlers.onUpdate();assert(registrations==1)
local var={material='Stone',hitPos=vector(90),noSound=false,noVfx=false}
local res={hit=true,hitObject=target,hitPos=var.hitPos}
local function arm()now=now+1;keyHandler('weapononehand','chop min hit')end
assert(callback(target,var,res)==nil and #sent==0,'no eligible pick swing')
arm();assert(#sent==0,'min key is capture, not a payout')
assert(callback(target,var,res)==nil and #sent==1)
assert(sent[1].name=='RequiemMiningHit' and sent[1].data.target==target and sent[1].data.position==var.hitPos)
assert(var.material=='Stone' and var.noSound==false and var.noVfx==false and res.hitObject==target,
    'observer must preserve sound, VFX, material and result')
callback(target,var,res);keyHandler('weapononehand','chop hit');assert(#sent==1,'no second authority or duplicate contact')
arm();weapon.recordId='iron_sword';callback(target,var,res);weapon.recordId="miner's pick";assert(#sent==1)
weapon.recordId='iron_sword';arm();weapon.recordId="miner's pick";callback(target,var,res);assert(#sent==1,'cannot retrofit pick to sword swing')
arm();now=now+cfg.impactContactWindowSeconds+0.01;callback(target,var,res);assert(#sent==1,'expired miss token')
arm();runtime.engineHandlers.onLoad();callback(target,var,res);runtime.engineHandlers.onUpdate()
assert(#sent==1 and registrations==1,'load clears token without registering twice')
arm();paused=true;callback(target,var,res);paused=false;assert(#sent==1)
arm();dead=true;callback(target,var,res);dead=false;assert(#sent==1)
arm();local far={material='Stone',hitPos=vector(cfg.hitReach+1)};callback(target,far,res);assert(#sent==1,'preserve mining reach gate')
arm();local box={recordId='random_box',kind='container',isValid=function()return true end}
callback(box,var,{hit=true,hitObject=box});assert(#sent==1)
arm();callback(target,var,{hit=false,hitObject=target});assert(#sent==1)
arm();keyHandler('weapononehand','slash min hit');callback(target,var,res);assert(#sent==2)
-- Disabled Impact Effects releases authority back to the existing standalone path.
enabled=false
package.loaded['openmw.nearby'].castRay=function()return {hit=false}end
camera.viewportToWorldVector=function()return setmetatable({}, {__mul=function()return vector(0)end})end
camera.getPosition=function()return setmetatable({}, {__add=function()return vector(0)end})end
camera.getThirdPersonDistance=function()return 0 end
package.loaded['openmw.util'].vector2=function()return {}end
now=now+1;keyHandler('weapononehand','chop hit')
assert(#sent==2)
cfg.testVein.enabled=previousFixture
print('mining Impact Effects public bridge: PASS (mocked APIs; native sound/contact untested)')
