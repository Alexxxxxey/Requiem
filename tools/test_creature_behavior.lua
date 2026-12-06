-- Actual shared animation/observer response closures; locomotion has its own model.
local b=require('scripts.Requiem.balance_config')
local report=print
local function near(a,c)assert(math.abs(a-c)<1e-7,tostring(a)..' ~= '..tostring(c))end
local Player,Creature,NPC={},{},{}
local actor={type=Creature,recordId='nix-hound'}
local slow=1
local handler
local I={AnimationController={addPlayBlendedAnimationHandler=function(fn)handler=fn end}}
local types={Player=Player,Creature=Creature,NPC=NPC,
 Actor={EQUIPMENT_SLOT={CarriedRight=1},getEquipment=function()return nil end},Weapon={}}
NPC.objectIsInstance=function(a)return a.type==NPC or a.type==Player end
Creature.objectIsInstance=function(a)return a.type==Creature end
package.loaded['openmw.interfaces']=I
package.loaded['openmw.self']=actor
package.loaded['openmw.types']=types
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
package.loaded['scripts.Requiem.pure_bonuses']={get=function()return {attackSlowMultiplier=slow}end}
package.loaded['scripts.Requiem.marksman_weapon_class']={}
dofile('scripts/Requiem/ranged_handling.lua')
local function playback(group,extra)
 local options={speed=.75,startKey='start',stopKey='stop',loops=1}
 for k,v in pairs(extra or {})do options[k]=v end
 handler(group,options)
 assert(options.loops==1 and options.startKey=='start' and options.stopKey=='stop')
 return options.speed
end
for _,id in ipairs({'nix-hound','nix-hound blighted','NIX-HOUND'})do
 actor.recordId=id
 for _,group in ipairs({'attack1','attack2','attack3','swimattack1'})do
  slow=1;near(playback(group),.75*1.2)
  slow=.85;near(playback(group),.75*1.2*.85)
 end
 for _,group in ipairs({'idle','walkforward','runforward','spellcast','hit1','death1'})do
  near(playback(group),.75)
 end
 near(playback('attack1',{requiemStaffCast=true}),.75)
end
slow=1
for _,id in ipairs({'mudcrab','t_mw_fau_nixhds_01','generated:0x1'})do
 actor.recordId=id;near(playback('attack1'),.75)
end
actor.recordId='nix-hound';actor.type=NPC;near(playback('attack1'),.75)
actor.type=Player;near(playback('attack1'),.75)
actor.type=Creature

-- Load the entire observer, then exercise its real response selection closure.
package.loaded['openmw.core']={}
package.loaded['openmw.nearby']={players={}}
package.loaded['openmw.util']={}
package.loaded['scripts.Requiem.stealth_noise']={}
package.loaded['openmw.animation']={}
local observer=dofile('scripts/Requiem/stealth_observer.lua')
local function upvalue(fn,key)
 for i=1,100 do local name,value=debug.getupvalue(fn,i)
  if not name then break end
  if name==key then return value,i end
 end
 error('missing upvalue '..key)
end
local update=upvalue(observer.engineHandlers.onUpdate,'updateObserver')
local dependencies=upvalue(update,'UPDATE')
local response=dependencies.resolveResponseProfile
for _,id in ipairs({'nix-hound','nix-hound blighted','NIX-HOUND'})do
 actor.recordId=id;assert(response()=='territorial')
end
for _,id in ipairs({'mudcrab','t_mw_fau_nixhds_01','generated:0x1'})do
 actor.recordId=id;assert(response()==b.stealthPrototype.defaultHostileCreatureResponseProfile)
end
actor.recordId='nix-hound'
local _,index=upvalue(response,'responseProfileOverride')
debug.setupvalue(response,index,'warning');assert(response()=='warning','explicit runtime override wins')
debug.setupvalue(response,index,nil)
actor.type=NPC;assert(response()==b.stealthPrototype.defaultHostileNpcResponseProfile)
assert(actor.controls==nil,'no direct movement/use/run control writes')
report('PASS: exact Nix-Hound physical tempo, slow composition and unrelated animation/actor isolation; actual observer response and explicit override priority')
