-- Execute the cumulative starter; mock unrelated supplies and native placement.
local shipped=require('scripts.Requiem.balance_config')
local cfg=shipped.creatures.testBootstrap
assert(cfg.enabled==false and cfg.recordId=='nix-hound','old hound fixture is retired')
local smallCfg=shipped.creatures.smallAnimals.testBootstrap
assert(smallCfg.enabled and #smallCfg.entries==2 and smallCfg.entries[1].recordId=='kwama worker'
 and smallCfg.entries[2].recordId=='kwama warrior','ship worker and warrior Kwamas')
assert(cfg.spawnForward>shipped.creatures.predatorTactics.exposedAutoConfirmDistance
    and cfg.spawnForward>shipped.creatures.predatorTactics.warningAttackDistance
    and cfg.spawnForward>shipped.stealthPrototype.maxNoiseDistance)
local function near(a,b)assert(math.abs(a-b)<1e-7)end
local function fixture()
 local f={paused=false,chargen=false,actors={},messages={}}
 local V={};V.__index=V
 local function vec(x,y,z)return setmetatable({x=x,y=y,z=z},V)end
 V.__add=function(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
 local function rotate(yaw)
  return setmetatable({yaw=yaw},{__mul=function(r,v)
   return vec(math.cos(r.yaw)*v.x-math.sin(r.yaw)*v.y,
    math.sin(r.yaw)*v.x+math.cos(r.yaw)*v.y,v.z)
  end})
 end
 local p={cell={isExterior=false},position=vec(10,20,30),
  rotation=setmetatable({getYaw=function()return math.pi/2 end},
   {__mul=function()error('placement must discard player pitch')end})}
 function p:isValid()return true end
 function p:sendEvent(name)assert(name=='RequiemAlterationMageArmorTestSetup')end
 f.player=p
 -- Explicit opt-in keeps the dormant single-creature path covered.
 f.cfg={enabled=true,recordId=cfg.recordId,spawnForward=cfg.spawnForward,facePlayer=cfg.facePlayer}
 f.smallCfg={enabled=false}
 local balance={creatures={testBootstrap=f.cfg,smallAnimals={testBootstrap=f.smallCfg}},magic={alteration={testBootstrap={
  enabled=true,grantPerkPoints=0,chargeTest={enabled=false}}}},
  -- The cumulative starter now reads these unrelated grant catalogs directly.
  -- Keep unrelated grants disabled so createObject only sees fixture records.
  enchantingMvp={sanguineArtifacts={testGrantCount=0,profiles={}},
   glovePassives={testGrantCount=0,profiles={}}},
  reflectChannel={enemyTest={enabled=false}},destructionStreams={ownedDelivery={enabled=false}},
  restorationPoisonCure={testFixture={enabled=false}}}
 package.loaded['scripts.Requiem.balance_config']=balance
 package.loaded['openmw.core']={isWorldPaused=function()return f.paused end}
 package.loaded['openmw.types']={Player={isCharGenFinished=function()return f.chargen end}}
 package.loaded['openmw.util']={vector3=vec,transform={rotateZ=rotate}}
 package.loaded['openmw.world']={players={p},createObject=function(id,count)
  local allowed={['nix-hound']=true,['kwama worker']=true,['kwama warrior']=true}
  assert(allowed[id] and count==1)
  local a={id='fixture:'..(#f.actors+1),recordId=id,valid=true}
  function a:isValid()return self.valid end
  function a:teleport(cell,pos,options)
   assert(cell==p.cell and cell.isExterior and options.onGround)
   if f.failTeleport then error('injected placement failure')end
   self.cell=cell;self.position=pos;self.yaw=options.rotation.yaw
  end
  function a:remove()self.valid=false;self.removed=true end
  function a:sendEvent()error('fixture must not force Combat or alter actor behavior')end
  function a:addScript()error('fixture uses the ordinary creature scripts')end
  f.actors[#f.actors+1]=a;return a
 end}
 local function noop()end
 for _,module in ipairs({'weapon_poison_test_setup','channel_scroll_test_setup',
  'potion_catalog_test_setup','npc_magic_test_starter_global'})do
  package.loaded['scripts.Requiem.'..module]={setup=noop,update=noop,load=noop,
   newGame=noop,ready=noop,save=function()return{}end}
 end
 function f.load(saved)
  local chunk=assert(loadfile('scripts/Requiem/alteration_test_starter_global.lua'))
  setfenv(chunk,setmetatable({print=function(s)f.messages[#f.messages+1]=s end},{__index=_G}))
  f.global=chunk()
  if saved then f.global.engineHandlers.onLoad(saved)end
 end
 function f.step(dt)f.global.engineHandlers.onUpdate(dt or 1)end
 f.load();return f
end

local f=fixture();local p=f.player
f.global.eventHandlers.RequiemDeveloperTestGrant({actor=p})
f.paused=true;f.step(10);assert(#f.actors==0)
f.paused=false;f.step(10);assert(#f.actors==0,'chargen must complete first')
f.chargen=true;f.step(1);assert(#f.actors==0,'defer indoor start until outdoors')
local queued=f.global.engineHandlers.onSave();assert(queued.nixHoundTest.player==p)
f.load(queued);p.cell.isExterior=true
f.paused=true;f.step();assert(#f.actors==0)
f.paused=false;f.step();assert(#f.actors==1)
local a=f.actors[1]
near(a.position.x,10-cfg.spawnForward);near(a.position.y,20);near(a.position.z,30)
assert(cfg.facePlayer==true)
near(a.yaw,math.pi/2+math.pi)
assert(f.messages[#f.messages]:find('[Requiem:NixHoundTest] SPAWN',1,true))
local saved=f.global.engineHandlers.onSave();assert(saved.nixHoundTest.actor==a and saved.nixHoundTest.done)
f.load(saved);f.global.eventHandlers.RequiemDeveloperTestGrant({actor=p});f.step(10)
assert(#f.actors==1 and a.position.x==10-cfg.spawnForward,'adopt saved instance, never reposition')
f.cfg.enabled=false;f.step();assert(a.removed,'disabled fixture removes its owned actor only')

f=fixture();f.chargen=true;f.player.cell.isExterior=true;f.failTeleport=true
f.global.eventHandlers.RequiemDeveloperTestGrant({actor=f.player});f.step();f.step()
assert(#f.actors==1 and f.actors[1].removed,'failed placement cleans up and does not retry every frame')
assert(f.messages[#f.messages]:find('SPAWN_FAILED',1,true))
f=fixture();f.cfg.enabled=false;f.chargen=true;f.player.cell.isExterior=true
f.global.eventHandlers.RequiemDeveloperTestGrant({actor=f.player});f.step();assert(#f.actors==0)

-- The shipped lineup reuses the same gated placement without forcing Combat.
f=fixture();f.cfg.enabled=false
for key,value in pairs(smallCfg)do f.smallCfg[key]=value end
f.global.eventHandlers.RequiemDeveloperTestGrant({actor=f.player});f.step()
assert(#f.actors==0,'wait for completed chargen')
f.chargen=true;f.step();assert(#f.actors==0,'wait for exterior')
f.player.cell.isExterior=true;f.paused=true;f.step();assert(#f.actors==0,'wait for unpause')
f.paused=false;f.step();assert(#f.actors==2)
for index,entry in ipairs(smallCfg.entries)do
 local a=f.actors[index]
 assert(a.recordId==entry.recordId)
 near(a.position.x,10-smallCfg.spawnForward)
 near(a.position.y,20+entry.side)
 near(a.position.z,30)
 near(a.yaw,math.pi/2+math.pi)
 local distance=math.sqrt(smallCfg.spawnForward^2+entry.side^2)
 assert(distance>shipped.stealthPrototype.exposedAutoConfirmDistance)
end
assert(smallCfg.entries[1].side<0 and smallCfg.entries[2].side>0)
assert(math.abs(f.actors[1].position.y-f.actors[2].position.y)
 >shipped.stealthPrototype.exposedAutoConfirmDistance,'approach each specimen separately')
assert(shipped.mining.testVein.enabled==false,'automatic ebony fixture is retired')
print('PASS: cumulative first-exterior starter places a worker and a warrior Kwama beyond the exposed auto-confirm distance; pause, chargen, yaw-only ground placement and dormant hound path')
