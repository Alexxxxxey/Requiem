-- Actual charge controllers and physical mass; mocked movement/scene APIs.
-- The victim Combat owner, not either controller, chooses the control outcome.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local setup=assert(read('tools/test_charge_mass.lua'):match('^(.-)\nlocal a=actor%(81%.4'))
local run=assert(loadstring(setup..'\n'..[=[
local vectorMeta={}
local function vector(x,y,z)return setmetatable({x=x,y=y,z=z},vectorMeta)end
vectorMeta.__add=function(a,b)return vector(a.x+b.x,a.y+b.y,a.z+b.z)end
vectorMeta.__sub=function(a,b)return vector(a.x-b.x,a.y-b.y,a.z-b.z)end
local rotation=setmetatable({},{__mul=function(_,v)return v end})
rotation.inverse=function()return rotation end
Actor.objectIsInstance=function(a)return a and a.isActor end
Actor.isDead=function(a)return a.dead==true end
Actor.canMove=function(a)return a.canMove~=false end
Actor.isSwimming=function(a)return a.swimming==true end
Actor.isOnGround=function(a)return a.onGround~=false end
Player.isCharGenFinished=function(a)return a.chargen~=false end
local function fresh(kind)
 local s={kind=kind,events={},selfEvents={},perk=true,sprint=true,bodyArmor=true,
  guardState=kind=='armorRush' and 'IDLE' or 'READY',tool='shield',paused=false,blocked=false}
 s.self=actor(81.4,15);s.self.object=s.self;s.self.isActor=true
 s.self.position=vector(0,0,0);s.self.rotation=rotation
 s.self.controls={movement=1,sideMovement=0,use=0};s.self.ATTACK_TYPE={NoAttack=0}
 s.self.fatigue={current=100,base=100,modifier=0}
 s.self.sendEvent=function(_,name,data)s.selfEvents[#s.selfEvents+1]={name=name,data=data}end
 local function target(y)
  local a=actor(114);a.object=a;a.isActor=true;a.position=vector(0,y or 60,0)
  a.isValid=function()return a.valid~=false end
  a.sendEvent=function(_,name,data)s.events[#s.events+1]={target=a,name=name,data=data}end
  return a
 end
 s.target=target();s.nearby={actors={s.target},castRay=function()
  return s.blocked and {hit=true,hitObject={}} or {hit=false}
 end}
 s.addTarget=target
 local expectedPerk=kind=='armorRush' and 'requiem.armor.relentless_onslaught' or 'requiem.block.unstoppable_charge'
 local interfaces={RequiemPerks={isActive=function(id)assert(id==expectedPerk);return s.perk end},
  RequiemLeveling={isGameplayReady=function()return s.self.chargen~=false or s.paperReady==true end},
  RequiemMovement={isSprinting=function()return s.sprint end},
  RequiemGuard={getState=function()return s.guardState end,
   isReady=function()return s.guardState=='READY' end,getToolKind=function()return s.tool end}}
 local modules={['openmw.core']={isWorldPaused=function()return s.paused end},
  ['openmw.self']=s.self,['openmw.nearby']=s.nearby,['openmw.types']=types,
  ['openmw.util']={vector3=vector},['openmw.interfaces']=interfaces,
  ['scripts.Requiem.balance_config']=balance,
  ['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end},
  ['scripts.Requiem.defense_training']={getProfile=function()return {hasMediumHeavyBodyArmor=s.bodyArmor}end},
  ['scripts.Requiem.impact_model']={chargeMass=impact.chargeMass,
   calculateChargeKnockdown=function()error('controller resolved a victim outcome')end}}
 local path='scripts/Requiem/'..(kind=='armorRush' and 'armor_bull_rush' or 'block_shield_charge')..'.lua'
 local env=setmetatable({require=function(name)return assert(modules[name],'unexpected controller dependency '..name)end,
  math=setmetatable({random=function()error('charge controller used RNG')end},{__index=math})},{__index=_G})
 local progress=assert(loadfile('scripts/Requiem/chargen_progress.lua'));setfenv(progress,env)
 modules['scripts.Requiem.chargen_progress']=progress()
 local chunk=assert(loadstring(read(path),'@'..path));setfenv(chunk,env);s.api=chunk()
 s.step=function(dt)s.api.engineHandlers.onUpdate(dt)end
 return s
end
for _,kind in ipairs({'armorRush','shieldCharge'})do
 local s=fresh(kind)
 s.step(.34);assert(#s.events==0)
 s.step(.011);assert(#s.events==1)
 local event=s.events[1];local packet=event.data
 assert(event.name==(kind=='armorRush' and 'RequiemBullRushImpact' or 'RequiemShieldChargeImpact'))
 assert(packet.attacker==s.self and packet.sourceType==kind)
 local count=0;for key in pairs(packet)do
  assert(key=='attacker' or key=='sourceType' or key=='fatigueDamage','controller preselected '..key);count=count+1
 end
 assert(count==3 and #s.selfEvents==0,'controller emitted a second/backfire reaction')
 near(packet.fatigueDamage,kind=='armorRush' and 23.64 or 12)
 near(s.self.fatigue.current,kind=='armorRush' and 100 or 85)
 near(s.self.position.x,0);near(s.self.position.y,0);near(s.target.position.y,60)
 s.step(.35);s.step(.64);assert(#s.events==1,'same-target contact cooldown was shortened')
 s.step(.02);assert(#s.events==2)
 -- A different target still waits for the existing momentum/impact lockout.
 s=fresh(kind);s.step(.351)
 local second=s.addTarget(40);s.nearby.actors={second}
 s.step(.29);assert(#s.events==1);s.step(.061)
 assert(#s.events==2 and s.events[2].target==second)
 -- Interrupted sprint loses its momentum, rather than queuing a delayed hit.
 s=fresh(kind);s.step(.2);s.sprint=false;s.step(1);s.sprint=true
 s.step(.34);assert(#s.events==0);s.step(.011);assert(#s.events==1)
 for _,gate in ipairs({'perk','sprint','paused','swimming','airborne','movement','side','cannotMove','chargen','guard'})do
  s=fresh(kind)
  if gate=='perk' then s.perk=false elseif gate=='sprint' then s.sprint=false
  elseif gate=='paused' then s.paused=true elseif gate=='swimming' then s.self.swimming=true
  elseif gate=='airborne' then s.self.onGround=false elseif gate=='movement' then s.self.controls.movement=.59
  elseif gate=='side' then s.self.controls.sideMovement=.86 elseif gate=='cannotMove' then s.self.canMove=false
  elseif gate=='chargen' then s.self.chargen=false
  elseif gate=='guard' then s.guardState=kind=='armorRush' and 'READY' or 'IDLE' end
  s.step(1);assert(#s.events==0,kind..' ignored '..gate);near(s.self.fatigue.current,100)
 end
 s=fresh(kind);s.self.chargen=false;s.step(1);assert(#s.events==0)
 s.paperReady=true;s.step(.351);assert(#s.events==1,kind..' remained blocked after papers')
 for _,gate in ipairs({'dead','invalid','distance','behind','los'})do
  s=fresh(kind)
  if gate=='dead' then s.target.dead=true elseif gate=='invalid' then s.target.valid=false
  elseif gate=='distance' then s.target.position=vector(0,97,0)
  elseif gate=='behind' then s.target.position=vector(0,-40,0) elseif gate=='los' then s.blocked=true end
  s.step(1);assert(#s.events==0,kind..' contacted '..gate..' target')
 end
 s=fresh(kind)
 if kind=='armorRush' then s.bodyArmor=false else s.self.equipment[slots.CarriedLeft]=nil end
 s.step(1);assert(#s.events==0,'missing required armor/shield')
 s=fresh(kind);s.step(.351);s.api.engineHandlers.onInactive();s.step(.351)
 assert(#s.events==2,'inactive controller retained old contact/momentum state')
end
local s=fresh('armorRush');s.self.controls.use=1;s.step(1);assert(#s.events==0)
s=fresh('shieldCharge');s.tool='weapon';s.step(1);assert(#s.events==0)
s=fresh('shieldCharge');s.self.fatigue.current=14;s.step(1)
assert(#s.events==0);near(s.self.fatigue.current,14)
s=fresh('shieldCharge');s.self.fatigue.current=15;s.step(1)
assert(#s.events==1);near(s.self.fatigue.current,0)
s=fresh('shieldCharge');s.step(.351);s.api.engineHandlers.onLoad();s.step(.351)
assert(#s.events==2,'current load failed to reset transient controller state')
report('PASS: both actual charge controllers retain activation/momentum/contact/target cooldowns/resources/current reset; send only victim-owned contact requests, with no RNG/outcome/backfire/coordinate writes')
]=]))
run()
