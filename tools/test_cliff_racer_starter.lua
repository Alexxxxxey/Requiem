-- Exercise real fixture lifecycle with deferred native teleport semantics.
local shipped=require('scripts.Requiem.balance_config')
local shippedCfg=assert(shipped.creatures.cliffRacers).testBootstrap
assert(shippedCfg.enabled==false and shippedCfg.recordId=='cliff racer')
assert(shippedCfg.spawnForward==1800 and shippedCfg.spawnHeight==300 and shippedCfg.facePlayer)
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local function fixture()
 local f={actors={},queued={},paused=false,chargen=false,logs={},helpers={}}
 local V={};V.__index=V
 local function vec(x,y,z)return setmetatable({x=x,y=y,z=z},V)end
 V.__add=function(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
 local function rotate(yaw)
  return setmetatable({yaw=yaw},{__mul=function(r,v)
   return vec(math.cos(r.yaw)*v.x-math.sin(r.yaw)*v.y,
    math.sin(r.yaw)*v.x+math.cos(r.yaw)*v.y,v.z)
  end})
 end
 local p={cell={isExterior=false},position=vec(10,20,30),rotation={getYaw=function()return math.pi/2 end}}
 function p:isValid()return true end
 function p:sendEvent(name)assert(name=='RequiemAlterationMageArmorTestSetup')end
 f.player=p;f.cfg={}
 for key,value in pairs(shippedCfg)do f.cfg[key]=value end
 f.cfg.enabled=true -- Exercise the dormant airborne fixture independently.
 package.loaded['scripts.Requiem.balance_config']={
  creatures={testBootstrap={enabled=false},smallAnimals={testBootstrap={enabled=false}},
   cliffRacers={testBootstrap=f.cfg}},
  magic={alteration={testBootstrap={enabled=true,grantPerkPoints=0,chargeTest={enabled=false}}}},
  enchantingMvp={sanguineArtifacts={testGrantCount=0,profiles={}},glovePassives={testGrantCount=0,profiles={}}},
  reflectChannel={enemyTest={enabled=false}},destructionStreams={ownedDelivery={enabled=false}},
  restorationPoisonCure={testFixture={enabled=false}},
 }
 package.loaded['openmw.core']={isWorldPaused=function()return f.paused end}
 package.loaded['openmw.types']={Player={isCharGenFinished=function()return f.chargen end}}
 package.loaded['openmw.util']={vector3=vec,transform={rotateZ=rotate}}
 package.loaded['openmw.world']={players={p},createObject=function(id,count)
  assert(id=='cliff racer' and count==1)
  local a={id='fixture:'..(#f.actors+1),valid=true,position=vec(0,0,0),teleports={}}
  function a:isValid()return self.valid end
  function a:teleport(cell,pos,options)
   assert(cell==p.cell and cell.isExterior)
   if f.failAirborne and options.onGround==false then error('injected airborne placement failure')end
   self.teleports[#self.teleports+1]={position=pos,onGround=options.onGround,yaw=options.rotation.yaw}
   f.queued[#f.queued+1]=function()
    self.cell=cell;self.position=vec(pos.x,pos.y,options.onGround and 77 or pos.z)
   end
  end
  function a:remove()
   if self.failRemove then self.failRemove=false;error('injected cleanup failure')end
   self.valid=false;self.removed=true
  end
  function a:sendEvent()error('fixture must not force combat')end
  function a:addScript()error('fixture uses ordinary actor scripts')end
  f.actors[#f.actors+1]=a;return a
 end}
 local function noop()end
 for _,module in ipairs({'weapon_poison_test_setup','channel_scroll_test_setup',
  'potion_catalog_test_setup','npc_magic_test_starter_global'})do
  local helper={setup=noop,update=noop,load=noop,newGame=noop,ready=noop,
   save=function()return{}end}
  f.helpers[module]=helper
  package.loaded['scripts.Requiem.'..module]=helper
 end
 function f.load(saved)
  local chunk=assert(loadfile('scripts/Requiem/alteration_test_starter_global.lua'))
  setfenv(chunk,setmetatable({print=function(message)f.logs[#f.logs+1]=message end},{__index=_G}))
  local api=chunk();f.handlers=api.engineHandlers
  f.grant=function()api.eventHandlers.RequiemDeveloperTestGrant({actor=f.player})end
  if saved then f.handlers.onLoad(saved)end
 end
 function f.step(dt)
  local ok,err=pcall(f.handlers.onUpdate,dt or 1)
  -- The engine still applies queued native actions after a handler reports an error.
  local actions=f.queued;f.queued={}
  for _,action in ipairs(actions)do action()end
  if not ok then error(err,0)end
 end
 f.load();return f
end

local f=fixture();f.grant()
f.paused=true;f.step(10);assert(#f.actors==0)
f.paused=false;f.step(10);assert(#f.actors==0,'wait for chargen')
f.chargen=true;f.step();assert(#f.actors==0,'wait for exterior')
local queued=f.handlers.onSave();assert(queued.cliffRacerTest.player==f.player)
f.load(queued);f.player.cell.isExterior=true;f.step()
assert(#f.actors==1)
local a=f.actors[1]
assert(#a.teleports==1 and a.teleports[1].onGround==true)
near(a.position.x,10-shippedCfg.spawnForward);near(a.position.y,20);near(a.position.z,77)
local pending=f.handlers.onSave();assert(#pending.cliffRacerTest.pendingLifts==1)
f.load(pending);f.paused=true;f.step();assert(#a.teleports==1)
f.paused=false;f.step()
assert(#a.teleports==2 and a.teleports[2].onGround==false)
near(a.position.z,77+shippedCfg.spawnHeight)
near(a.teleports[2].yaw,math.pi/2+math.pi)
assert(f.handlers.onSave().cliffRacerTest.pendingLifts==nil)
local saved=f.handlers.onSave();f.load(saved);f.grant();f.step(10)
assert(#f.actors==1 and #a.teleports==2,'saved fixture is never repositioned')
a.failRemove=true;f.cfg.enabled=false;f.step()
assert(not a.removed and f.handlers.onSave().cliffRacerTest.actor==a,'failed cleanup remains saveable')
f.load(f.handlers.onSave());f.step();assert(a.removed and f.handlers.onSave().cliffRacerTest.actor==nil)

-- Turning the fixture off between the ground and air frames cancels its pending lift.
f=fixture();f.chargen=true;f.player.cell.isExterior=true
f.grant();f.step();a=f.actors[1];assert(#a.teleports==1)
f.cfg.enabled=false;f.step();assert(a.removed and #a.teleports==1)
assert(f.handlers.onSave().cliffRacerTest.pendingLifts==nil)

f=fixture();f.chargen=true;f.player.cell.isExterior=true;f.failAirborne=true
f.grant();f.step();f.step();f.step()
assert(#f.actors==1 and f.actors[1].removed,'failed airborne placement cleans up once')

-- Reproduce the native failure: a later inventory grant throws before its record exists.
-- The original error still escapes, while the already queued ground action resolves.
f=fixture();f.chargen=true;f.player.cell.isExterior=true
f.helpers.channel_scroll_test_setup.setup=function()error('injected scroll grant unknown ID')end
f.grant()
local ok,err=pcall(f.step,1)
assert(not ok and tostring(err):find('injected scroll grant unknown ID',1,true),'grant error remains visible')
assert(#f.actors==1,'unrelated grant failure must not suppress creature creation')
a=f.actors[1]
assert(#a.teleports==1 and a.teleports[1].onGround==true)
near(a.position.z,77)
local interrupted=f.handlers.onSave()
assert(interrupted.cliffRacerTest.done and #interrupted.cliffRacerTest.pendingLifts==1)
f.load(interrupted);f.step()
assert(#a.teleports==2 and a.teleports[2].onGround==false)
near(a.position.z,77+shippedCfg.spawnHeight)
f.step();assert(#f.actors==1 and #a.teleports==2,'failed grant cannot retry creature placement')
f.load(f.handlers.onSave());f.grant()
ok,err=pcall(f.step,1)
assert(not ok and tostring(err):find('injected scroll grant unknown ID',1,true))
assert(#f.actors==1 and #a.teleports==2,'current load keeps the existing fixture despite failed grant')
f.step();assert(#f.actors==1 and #a.teleports==2)

-- An unrelated per-frame helper can fail without stranding an already queued lift.
f=fixture();f.chargen=true;f.player.cell.isExterior=true
f.grant();f.step();a=f.actors[1]
f.helpers.weapon_poison_test_setup.update=function()error('injected poison helper update failure')end
ok,err=pcall(f.step,1)
assert(not ok and tostring(err):find('injected poison helper update failure',1,true))
assert(#a.teleports==2 and a.teleports[2].onGround==false)
near(a.position.z,77+shippedCfg.spawnHeight)
ok=pcall(f.step,1)
assert(not ok and #f.actors==1 and #a.teleports==2,'failed helper must not repeat the lift')
print('PASS: Cliff Racer fixture gates, deferred/saveable lift, unrelated grant/update error isolation, no duplicate/reposition, cleanup and failure paths')
