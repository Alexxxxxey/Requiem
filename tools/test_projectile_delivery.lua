-- Real Requiem client/global delivery with mocked SFP/OpenMW, NOT a game test.
local report=print
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local V={};V.__index=V
local function vec(x,y,z)return setmetatable({x=x,y=y,z=z},V)end
function V.__add(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
function V.__sub(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
function V.__mul(a,b)return vec(a.x*b,a.y*b,a.z*b)end
function V:dot(b)return self.x*b.x+self.y*b.y+self.z*b.z end
function V:length()return math.sqrt(self:dot(self))end
function V:normalize()return self*(1/self:length())end
local cell={isInSameSpace=function(_,a)return a.sameSpace~=false end}
local actor={id='player',recordId='player',actor=true,player=true,cell=cell,position=vec(0,0,0),isValid=function()return true end}
local target={id='npc',recordId='npc',actor=true,isValid=function()return true end}
local self={object=actor,position=actor.position,getBoundingBox=function()return {halfSize=vec(20,20,70)}end}
local facing=vec(0,1,0)
self.rotation=setmetatable({}, {__mul=function(_,v)
 assert(v.x==0 and v.y==1 and v.z==0);return facing
end})
local cameraForward=vec(0,1,0)
local events,rays,launches,messages,payloads,active,wardRequests={},{},{},{},{},{},{}
local noise,xp,hitVfx=0,0,0
local paused=false
local core={isWorldPaused=function()return paused end,l10n=function()return function(k)return k end end,
 sendGlobalEvent=function(name,data)
  if name=='RequiemTargetedProjectileWardCheck' then wardRequests[#wardRequests+1]=data
  else events[#events+1]=data end
 end,magic={effects={records={}}}}
local Actor={objectIsInstance=function(a)return a.actor==true end,isDead=function(a)return a.dead==true end}
Actor.activeSpells=function(a)
 active[a]=active[a] or {}
 return setmetatable(active[a],{__index={add=function(_,opts)payloads[#payloads+1]={a=a,opts=opts}end,
 remove=function(_,id)active[a][id]=nil end}})
end
local types={Actor=Actor,Player={objectIsInstance=function(a)return a.player==true end},
 Static={record=function()return {model='hit.nif'}end}}
local failLaunch=false
local I={RequiemSpellNoise={emitCast=function()noise=noise+1 end},
 SkillProgression={SKILL_USE_TYPES={Spellcast_Success=1},skillUsed=function(s)assert(s=='alteration');xp=xp+1 end},
 MagExp={launchSpell=function(data)
  if failLaunch then return nil end
  launches[#launches+1]=data;return {id='p'..#launches}
 end}}
package.loaded['openmw.core']=core;package.loaded['openmw.self']=self
package.loaded['openmw.types']=types;package.loaded['openmw.interfaces']=I
package.loaded['openmw.util']={vector2=function()return {}end,vector3=vec}
package.loaded['openmw.camera']={MODE={FirstPerson=1},getMode=function()return 0 end,
 getPosition=function()return vec(0,-150,140)end,viewportToWorldVector=function()return cameraForward end}
package.loaded['openmw.nearby']={asyncCastRenderingRay=function(cb)rays[#rays+1]=cb end}
package.loaded['openmw.async']={callback=function(_,fn)return fn end}
package.loaded['openmw.ui']={showMessage=function(k)messages[#messages+1]=k end}
package.loaded['openmw.world']={vfx={spawn=function()hitVfx=hitVfx+1 end}}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
local client=dofile('scripts/Requiem/targeted_spells_player.lua')
actor.sendEvent=function(_,_,data)client.eventHandlers.RequiemTargetedSpellResult(data)end
local server=dofile('scripts/Requiem/targeted_spells_global.lua')
-- The separate defense model executes the real Ward owner. This transport
-- model verifies the asynchronous boundary and supplies only its PASS reply.
local function collide(event)
 local before=#wardRequests
 local beforePayloads=#payloads
 server.eventHandlers.MagExp_ProjectileCollision(event)
 if #wardRequests>before then
  assert(#payloads==beforePayloads,'the native payload must wait for Ward ownership')
  local request=wardRequests[#wardRequests]
  server.eventHandlers.RequiemTargetedProjectileWardResult({
   projectileId=request.projectileId,target=request.target,attacker=request.attacker,
   spellId=request.spellId,decision='PASS',wardBroke=false})
 end
end
local profiles=require('scripts.Requiem.spell_cast_profiles')
local cfg=require('scripts.Requiem.balance_config').magicCasting.projectiles
local burden='requiem_alt_burden'
assert(profiles.get(burden).animationProfile==profiles.get('requiem_alt_knock_1').animationProfile)
local function launch(emp,hit)
 client.interface.release(burden,emp);assert(#rays==0)
 local data=events[#events];server.eventHandlers.RequiemTargetedSpellCast(data)
 return 'p'..#launches,data
end
local id,data=launch(false,nil)
assert(#payloads==0 and xp==0 and noise==1 and #messages==0)
local bolt=launches[1]
assert(bolt.spellId==burden..'_projectile' and bolt.isFree and bolt.castSound=='' and bolt.muteCastVfx)
assert(bolt.spawnOffset==0 and bolt.area==0 and not bolt.piercing and not bolt.bounceEnabled)
near(bolt.startPos.y,0);near(bolt.startPos.z,105);near(bolt.direction:length(),1)
-- No preselected actor: hit a different/moving target later.
collide({projectileId=id,hitObject=target,hitPos=vec(0,400,98)})
assert(#payloads==1 and payloads[1].opts.id==burden and payloads[1].opts.effects[1]==0 and xp==0)
assert(payloads[1].opts.ignoreReflect==true and not payloads[1].opts.ignoreSpellAbsorption)
server.eventHandlers.MagExp_ProjectileCollision({projectileId=id,hitObject=target});assert(#payloads==1)
active[target][1]={id=burden,activeSpellId=1,effects={{id=burden..'_mobility',magnitudeThisFrame=40,durationLeft=20}}}
server.engineHandlers.onUpdate(.1);assert(xp==1 and hitVfx==0)
-- Actor pitch/yaw survive camera orbit; no crosshair ray is issued.
facing=vec(.6,0,.8)
cameraForward=vec(0,-1,0)
id=launch(true)
near(launches[2].direction.x,.6);near(launches[2].direction.y,0);near(launches[2].direction.z,.8)
facing=vec(0,1,0)
collide({projectileId=id,hitObject=target})
assert(payloads[2].opts.effects[1]==1)
-- Wall/empty hit and expired flight consume no application or XP and show no lock hint.
local before=#payloads
id=launch(false,nil);server.eventHandlers.MagExp_ProjectileCollision({projectileId=id,hitObject={isValid=function()return true end}})
id=launch(false,nil);server.eventHandlers.MagExp_ProjectileExpired({projectileId=id})
assert(#payloads==before and #messages==0)
-- Camera facing the actor cannot turn the bolt backwards.
id=launch(false,{hitPos=vec(0,-70,100)});near(launches[#launches].direction.y,1)
-- Pending ownership timeout, pause, foreign collisions and save-load isolation.
paused=true;server.engineHandlers.onUpdate(100);paused=false
server.eventHandlers.MagExp_ProjectileCollision({projectileId='foreign',hitObject=target});assert(#payloads==before)
server.engineHandlers.onUpdate(cfg.maxLifetime+cfg.completionGrace+.1)
server.eventHandlers.MagExp_ProjectileCollision({projectileId=id,hitObject=target});assert(#payloads==before)
id=launch(false,nil);server.engineHandlers.onLoad()
server.eventHandlers.MagExp_ProjectileCollision({projectileId=id,hitObject=target});assert(#payloads==before)
-- Spell-specific diagnostics and unavailable transport.
client.interface.release(burden,false)
client.eventHandlers.RequiemTargetedSpellResult({token=events[#events].token,result='INVALID_TARGET'})
assert(messages[#messages]=='TargetedSpellActorRequired')
failLaunch=true;launch(false,nil);assert(messages[#messages]=='TargetedSpellProjectileUnavailable')
report('PASS: real client/global Burden bolt delivery; Knock animation profile; no instant payload; normal/empowered impact once; one noise and confirmed XP; no duplicate hit VFX/cast sound/payment; moving target, actor pitch/yaw, camera orbit independence, wall/miss, pause/expiry/load, dependency and target messages')

failLaunch=false
I.SkillProgression.skillUsed=function(s)assert(s=='conjuration');xp=xp+1 end
for _,spell in ipairs({'requiem_conj_banish_daedra','requiem_conj_command_daedra'})do
 local before=#payloads
 client.interface.release(spell,false)
 assert(#payloads==before)
 server.eventHandlers.RequiemTargetedSpellCast(events[#events])
 assert(#payloads==before and launches[#launches].spellId==spell..'_projectile')
 local collision={projectileId='p'..#launches,hitObject=target}
 collide(collision)
 server.eventHandlers.MagExp_ProjectileCollision(collision)
 assert(#payloads==before+1)
 local payload=payloads[#payloads].opts
 assert(payload.id==spell and payload.caster==actor and payload.effects[1]==0)
 local oldXp=xp
 active[target][#active[target]+1]={id=spell,activeSpellId=spell,effects={}}
 server.engineHandlers.onUpdate(.1);assert(xp==oldXp+1)
 server.engineHandlers.onUpdate(.1);assert(xp==oldXp+1)
 assert(not payload.ignoreResistances and payload.ignoreReflect==true and not payload.ignoreSpellAbsorption)
end
report('PASS: Daedra spells launch inert carriers; original native payload delivered once on impact with caster/defenses preserved')
