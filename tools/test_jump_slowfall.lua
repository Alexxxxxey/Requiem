-- LuaJIT from repository root. Mocked OpenMW contracts, NOT a game test.
local report=print
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local function source(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local balance=require('scripts.Requiem.balance_config')
local rules=require('scripts.Requiem.jump_charge_rules')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local catalog=require('scripts.Requiem.spell_catalog')
local id='requiem_alt_jump'
for _,row in ipairs({{0,1.5},{25,1.5},{50,1.5+1/3},{75,1.5+2/3},{100,2.5},{150,2.5}})do
 near(rules.multiplier(row[1],false),row[2]);near(rules.multiplier(row[1],true),1+(row[2]-1)*1.5)
end
assert(catalog.get(id).rank=='apprentice' and profiles.quickCastEnabled(profiles.get(id)))
assert(profiles.empoweredDefinition(profiles.get(id)).requiredPerk=='requiem.alteration.empowered_casting')
local g=balance.fallDamage.gravityUnits
for _,factor in ipairs({.3,.7,1,1.5})do
 for _,height in ipairs({1.5,2.5,3.25})do
  local base=250;local mag=rules.magnitude(height,base,factor)
  local normal=(base*factor+g)/3
  local boosted=((base+64*mag)*factor+g)/3
  near(boosted^2/normal^2,height)
 end
end
local mag={jump=7,slowfall=0,levitate=0}
local grounded,swimming,canMove,paused,dead,controls=true,false,true,false,false,true
local enc=100
local skill={base=100,modified=100}
local fatigue={current=100,base=100,modifier=0}
local health={current=1000}
local self={position={z=0},controls={run=false}}
local effects={getEffect=function(_,id)return {magnitude=mag[id] or 0}end,
 modify=function(_,value,id)mag[id]=(mag[id] or 0)+value end}
local Actor={activeEffects=function()return effects end,canMove=function()return canMove end,
 isDead=function()return dead end,isOnGround=function()return grounded end,isSwimming=function()return swimming end,
 getCapacity=function()return 500 end,getEncumbrance=function()return enc end,
 stats={dynamic={fatigue=function()return fatigue end,health=function()return health end}}}
local Player={CONTROL_SWITCH={Jumping='jump',Controls='controls'},getControlSwitch=function()return controls end}
self.type=Player
local types={Actor=Actor,Player=Player,NPC={stats={skills={alteration=function()return skill end,acrobatics=function()return {modified=20}end}}}}
local gmst={fJumpAcroMultiplier=2,fJumpAcrobaticsBase=128,fJumpEncumbranceBase=1,fJumpEncumbranceMultiplier=0,
 fJumpRunMultiplier=1.25,fFatigueBase=1.25,fFatigueMult=.5}
local core={isWorldPaused=function()return paused end,getGMST=function(k)return assert(gmst[k],k)end,
 magic={EFFECT_TYPE={Jump='jump',SlowFall='slowfall',Levitate='levitate'}}}
local handler,xp,noise=nil,0,0
local I={SkillProgression={SKILL_USE_TYPES={Acrobatics_Jump=0,Spellcast_Success=0},
 addSkillUsedHandler=function(fn)handler=fn end,skillUsed=function(s,p)assert(s=='alteration' and p.useType==0);xp=xp+1 end},
 RequiemSpellNoise={emitCast=function(s)assert(s==id);noise=noise+1 end}}
package.loaded['openmw.core']=core;package.loaded['openmw.self']=self;package.loaded['openmw.types']=types
package.loaded['openmw.interfaces']=I
package.loaded['scripts.Requiem.debug_log']={enabled=function()return true end,print=function()end}
local passiveJumpHeight=0
package.loaded['scripts.Requiem.pure_bonuses']={get=function()return {}end,
 effectMagnitude=function(_,key)assert(key=='jumpHeight');return passiveJumpHeight end}
local jump=dofile('scripts/Requiem/jump_charge_player.lua');local api=jump.interface;I.RequiemJumpCharge=api
assert(api.release(id,false));local boost=mag.jump;assert(boost>7 and xp==1 and noise==1)
jump.engineHandlers.onUpdate(1);near(api.getCharge().remaining,14);near(mag.jump,boost)
paused=true;jump.engineHandlers.onUpdate(100);near(api.getCharge().remaining,14);paused=false
-- Walking off a ledge removes the native modifier but does not spend the charge.
grounded=false;jump.engineHandlers.onUpdate(.1);near(mag.jump,7);assert(api.getCharge())
handler('acrobatics',{useType=1});assert(api.getCharge()) -- fall, not jump
grounded=true;jump.engineHandlers.onUpdate(.1);assert(mag.jump>7)
assert(api.release(id,true));near(api.getCharge().remaining,15);near(api.getCharge().multiplier,3.25)
local spentXp=xp
-- Engine confirmation may arrive after the first airborne update.
grounded=false;jump.engineHandlers.onUpdate(.01);handler('acrobatics',{useType=0})
assert(not api.getCharge());near(mag.jump,7);assert(xp==spentXp)
handler('acrobatics',{useType=0});near(mag.jump,7) -- second jump ordinary
for _,reason in ipairs({'expire','death','inactive','load'})do
 grounded=true;dead=false;api.release(id,false)
 if reason=='expire' then jump.engineHandlers.onUpdate(15)
 elseif reason=='death' then dead=true;jump.engineHandlers.onUpdate(.1)
 elseif reason=='inactive' then jump.engineHandlers.onInactive()
 else jump.engineHandlers.onLoad(jump.engineHandlers.onSave())end
 assert(not api.getCharge());near(mag.jump,7)
end
dead=false
for _,reason in ipairs({'paralysis','overload','controls','swimming','levitation'})do
 api.release(id,false)
 if reason=='paralysis' then canMove=false elseif reason=='overload' then enc=501
 elseif reason=='controls' then controls=false elseif reason=='swimming' then swimming=true else mag.levitate=1 end
 jump.engineHandlers.onUpdate(.1);assert(api.getCharge());near(mag.jump,7)
 canMove=true;enc=100;controls=true;swimming=false;mag.levitate=0;jump.engineHandlers.onInactive()
end
report('PASS: Jump continuous/clamped height scaling, native impulse inversion, one charge/recast/timeout, pause/fall no consumption, native jump consumption once, no extra XP, movement restrictions and source-safe cleanup')

-- Existing fall resolver: unchanged ordinary damage; slowed descent updates
-- effective height, early release builds dangerous distance again.
mag.jump=0
local fall=dofile('scripts/Requiem/fall_damage.lua')
local function resetFall(z)
 health.current=1000;grounded=false;self.position.z=z;fall.engineHandlers.onLoad();fall.engineHandlers.onUpdate(.1)
end
local function step(z,dt,onGround)
 self.position.z=z;grounded=onGround or false;fall.engineHandlers.onUpdate(dt)
end
resetFall(1200);step(800,.1);step(0,.1,true);near(health.current,944)
mag.slowfall=10;resetFall(1200)
for z=1180,600,-20 do step(z,.1)end
step(580,.1,true);near(health.current,1000)
-- A fast descent is still dangerous with the effect active; no immunity flag.
resetFall(1200);step(1000,.1);step(800,.1);step(0,.1,true);assert(health.current<1000)
-- Activation at ground contact cannot erase unmitigated fall history.
mag.slowfall=0;resetFall(1200);step(800,.1);mag.slowfall=10;step(0,.1,true);near(health.current,944)
-- After release at altitude, ordinary dangerous fall distance accumulates.
resetFall(2000);step(1980,.1);step(1960,.1);mag.slowfall=0;step(1000,.5);step(0,.5,true);assert(health.current<950)
-- Jump charge's own magnitude must never provide safe-distance credit, even pending.
grounded=true;api.release(id,true);local owned=api.getOwnedMagnitude();assert(owned>0)
resetFall(1200);step(0,1,true);near(health.current,944);jump.engineHandlers.onInactive()
-- Pair: charge -> engine jump event -> ascent -> Slowfall observed descent -> landing.
grounded=true;api.release(id,false);handler('acrobatics',{useType=0});assert(not api.getCharge() and mag.jump==0)
mag.slowfall=0;resetFall(0);step(600,.5);step(1200,.5)
mag.slowfall=10;step(1180,.1)
for z=1160,20,-20 do step(z,.1)end
step(0,.1,true);near(health.current,1000);mag.slowfall=0
report('PASS: actual fall resolver ordinary damage, no active-effect immunity, no late-contact immunity, early release restores danger, pending Jump no protection, mocked Jump -> Slowfall safe landing')

-- Actual shared jump owner: ordinary + charge + both mobility effects.
local mobilitySpells={}
Actor.activeSpells=function()return mobilitySpells end
local function mobilityEffects(feather,burden)
 mobilitySpells={}
 for kind,m in pairs({feather=feather,burden=burden})do
  if m>0 then local id='requiem_alt_'..kind
   mobilitySpells[#mobilitySpells+1]={id=id,activeSpellId=kind,effects={{id=id..'_mobility',magnitudeThisFrame=m,durationLeft=60}}}
  end
 end
end
local mobilityRules=require('scripts.Requiem.mobility_load')
local base=128+(20/15)^2
local factor=1.25-.5*(1-fatigue.current/(fatigue.base+fatigue.modifier))
local baseline=(base*factor+g)/3
for _,row in ipairs({{0,0},{40,0},{60,0},{0,40},{0,60},{60,60}})do
 for _,mode in ipairs({'ordinary','normal','empowered'})do
  jump.engineHandlers.onInactive();mag.jump=0;grounded=true
  mobilityEffects(row[1],row[2])
  if mode~='ordinary' then api.release(id,mode=='empowered') end
  jump.engineHandlers.onUpdate(.01)
  local height=mobilityRules.get(self).jumpMultiplier*(mode=='ordinary' and 1 or mode=='normal' and 2.5 or 3.25)
  near(((base+mag.jump*64)*factor+g)^2/(3*baseline)^2,height)
  local before=mag.jump;jump.engineHandlers.onUpdate(.01);near(mag.jump,before) -- no feedback accumulation
  if mode~='ordinary' then handler('acrobatics',{useType=0});assert(not api.getCharge()) end
 end
end
jump.engineHandlers.onInactive();mobilityEffects(0,0);jump.engineHandlers.onUpdate(.1);near(mag.jump,0)
-- Sanguine boots are a passive HEIGHT bonus in the existing adapter, not
-- native Jump50, a second charge, a spell dispatch or Acrobatics training.
local priorXp,priorNoise=xp,noise
passiveJumpHeight=50
for _,row in ipairs({{0,0},{40,0},{0,40},{60,60}})do
 for _,mode in ipairs({'ordinary','normal','empowered'})do
  jump.engineHandlers.onInactive();mag.jump=0;grounded=true
  mobilityEffects(row[1],row[2])
  if mode~='ordinary' then api.release(id,mode=='empowered') end
  local castXp,castNoise=xp,noise
  jump.engineHandlers.onUpdate(.01)
  local height=1.5*mobilityRules.get(self).jumpMultiplier*(mode=='ordinary' and 1 or mode=='normal' and 2.5 or 3.25)
  near(((base+mag.jump*64)*factor+g)^2/(3*baseline)^2,height)
  local before=mag.jump;jump.engineHandlers.onUpdate(.01);near(mag.jump,before)
  assert(xp==castXp and noise==castNoise,'passive must not dispatch or train')
  if mode~='ordinary' then
   handler('acrobatics',{useType=0});assert(not api.getCharge())
   jump.engineHandlers.onUpdate(.01)
   local passiveHeight=1.5*mobilityRules.get(self).jumpMultiplier
   near(((base+mag.jump*64)*factor+g)^2/(3*baseline)^2,passiveHeight)
  end
 end
end
assert(xp>priorXp and noise>priorNoise) -- only the ordinary spell releases above
mobilityEffects(0,0);jump.engineHandlers.onInactive();mag.jump=7
jump.engineHandlers.onUpdate(.01);local withPassive=mag.jump;assert(withPassive>7 and not api.getCharge())
local noCastXp,noCastNoise=xp,noise
for _,reason in ipairs({'airborne','paralysis','overload','controls','swimming','levitation'})do
 if reason=='airborne' then grounded=false elseif reason=='paralysis' then canMove=false
 elseif reason=='overload' then enc=501 elseif reason=='controls' then controls=false
 elseif reason=='swimming' then swimming=true else mag.levitate=1 end
 jump.engineHandlers.onUpdate(.01);near(mag.jump,7)
 grounded=true;canMove=true;enc=100;controls=true;swimming=false;mag.levitate=0
 jump.engineHandlers.onUpdate(.01);near(mag.jump,withPassive)
end
assert(xp==noCastXp and noise==noCastNoise and not api.getCharge())
local saved=jump.engineHandlers.onSave()
jump.engineHandlers.onLoad(saved);near(mag.jump,7)
jump.engineHandlers.onUpdate(.01);near(mag.jump,withPassive)
passiveJumpHeight=0;jump.engineHandlers.onUpdate(.01);near(mag.jump,7)
jump.engineHandlers.onUpdate(.01);near(mag.jump,7)
jump.engineHandlers.onInactive();mag.jump=0
report('PASS: passive Jump HEIGHT+50% x ordinary/charged/Feather/Burden, stable updates and post-charge retention, restrictions, no charge/cast/XP, foreign Jump preservation, current-load rebuild and removal')
-- Residual landing damage after Slowfall, not an immunity flag.
for _,row in ipairs({{0,0,1},{40,0,.7},{60,0,.5},{0,60,1},{60,60,.5}})do
 mobilityEffects(row[1],row[2]);mag.slowfall=0
 resetFall(1200);step(0,1,true);near(1000-health.current,56*row[3])
 mag.slowfall=10;resetFall(1200);step(1100,.1);step(1000,.1);step(0,.1,true)
 local expected=math.max(0,math.min(1200,1000+1000^2/(2*g))-400)*.07*row[3]
 near(1000-health.current,expected)
end
mobilityEffects(0,0);mag.slowfall=0
report('PASS: actual ordinary/normal/empowered Jump x Feather/Burden matrix, negative jump adjustment, stable repeated updates, cleanup, Feather residual fall damage, Slowfall pair and Burden no extra fall damage')

-- OpenMW changes its speed getter as soon as Jump starts. Use the sprint
-- approach through that grounded transition and release the owned effect in air.
local approach=340
I.RequiemMovement={getSprintJumpSpeed=function()return approach end}
grounded=true
self.controls.run=true
self.controls.jump=false
jump.engineHandlers.onUpdate(.016)
local sprintFactor=factor*gmst.fJumpRunMultiplier
local launch=.707*((base+mag.jump*64)*sprintFactor+g)/3
local ordinary=.707*(base*sprintFactor+g)/3
local sprintConfig=balance.movement.sprintJump
local target=ordinary+(approach-ordinary)*sprintConfig.extraSpeedShare
assert(math.abs(launch-target)<=.707*32*sprintFactor/3 and mag.jump==math.floor(mag.jump))
assert(mag.jump>0 and launch<approach)
near(rules.sprintMagnitude(ordinary*.9,base,sprintFactor),0)
for _,nativeFactor in ipairs({.5,1,1.5}) do
 local cap=rules.sprintMagnitude(2000,base,nativeFactor)
 local impulse=base*nativeFactor+g
 local cappedHeight=((impulse+cap*64*nativeFactor)/impulse)^2
 assert(cap==math.floor(cap) and cappedHeight<=sprintConfig.maxHeightMultiplier)
 assert(((impulse+(cap+1)*64*nativeFactor)/impulse)^2>sprintConfig.maxHeightMultiplier)
end
local sprintEffect=mag.jump
approach=200;self.controls.jump=true;jump.engineHandlers.onUpdate(.016);near(mag.jump,sprintEffect)
grounded=false;jump.engineHandlers.onUpdate(.016);near(mag.jump,0)
grounded=true;self.controls.jump=false;approach=0;jump.engineHandlers.onUpdate(.016);near(mag.jump,0)
approach=445;mag.jump=7;jump.engineHandlers.onUpdate(.016);near(mag.jump,7)
mag.jump=0;mobilityEffects(0,60);jump.engineHandlers.onUpdate(.016);assert(api.getOwnedMagnitude()<0)
mobilityEffects(0,0);jump.engineHandlers.onInactive()
self.controls.run=false;I.RequiemMovement=nil
report('PASS: partial sprint transfer, integer height cap, grounded takeoff latch, airborne cleanup, existing Jump and Burden')

-- Actual direct release branch owns payment; no native fallback.
local src=source('scripts/Requiem/casting_controller_player.lua')
local chunk=assert(src:match('(local function executeProfiledRelease.-)\nlocal function '))
local paid,committed,refunded,sounds=0,0,0,0
local costOK=true
local env=setmetatable({profiles=profiles,I=I,number=function(x,d)return tonumber(x) or d end,
 commitDirectMagicCost=function(_,mult)paid=paid+1;near(mult,1.5);return costOK end,
 commitReservedMagicCost=function()committed=committed+1;return true end,
 refundReservedMagicCost=function()refunded=refunded+1 end,
 playPreparedReleaseSound=function()sounds=sounds+1 end,setCastMode=function()end},{__index=_G})
local loader=assert(loadstring(chunk..'\nreturn executeProfiledRelease'));setfenv(loader,env);local execute=loader()
grounded=true
assert(execute(id,profiles.get(id),'test',true,profiles.get(id).empowered));assert(paid==1 and sounds==1)
local previous=api.getCharge().remaining;costOK=false
assert(not execute(id,profiles.get(id),'test',true,profiles.get(id).empowered));assert(sounds==1)
assert(api.getCharge().remaining==previous)
assert(execute(id,profiles.get(id),'test',false,nil,'reserved'));assert(committed==1 and sounds==2)
I.RequiemJumpCharge=nil;assert(not execute(id,profiles.get(id),'test',false,nil,'reserved'));assert(refunded==1)
report('PASS: actual generic ability-direct release, shared empowered cost multiplier, rejection and reserved payment, missing executor refunds, no native fallback')
