-- Exercise actual observer FOV, shared visual calculation, confirmation and
-- action-time witness closures. No duplicate species detector or AI model.
local report=print
local balance=require('scripts.Requiem.balance_config')
local vector={};vector.__index=vector
local function v(x,y,z)return setmetatable({x=x,y=y,z=z or 0},vector)end
function vector.__sub(a,b)return v(a.x-b.x,a.y-b.y,a.z-b.z)end
function vector:length()return math.sqrt(self.x*self.x+self.y*self.y+self.z*self.z)end
local rotation={};rotation.__index=rotation
local function rot(yaw,pitch)return setmetatable({yaw=yaw or 0,pitch=pitch or 0},rotation)end
function rotation:getYaw()return self.yaw end
function rotation:inverse()return rot(-self.yaw,-self.pitch)end
function rotation.__mul(a,b)
 local sy,cy,sp,cp=math.sin(a.yaw),math.cos(a.yaw),math.sin(a.pitch),math.cos(a.pitch)
 return v(cy*b.x+sy*cp*b.y+sy*sp*b.z,-sy*b.x+cy*cp*b.y+cy*sp*b.z,-sp*b.y+cp*b.z)
end
local function upvalue(fn,wanted)
 for index=1,100 do local key,value=debug.getupvalue(fn,index)
  if not key then break end;if key==wanted then return value end
 end;error('missing actual observer closure '..wanted)
end
local f={light=1,los=true,blind=0,dead=false,inRange=true,updates=0}
local ty={Actor={},NPC={},Creature={},Player={}}
local cell={id='flight-vision',isExterior=true}
function cell:isInSameSpace(a)return a.cell==self end
local self={id='racer',recordId='cliff racer',kind='Creature',type=ty.Creature,
 position=v(0,0,600),rotation=rot(0,math.rad(80)),cell=cell,enabled=true}
local player={id='player',recordId='player',kind='Player',type=ty.Player,position=v(0,2500,0),cell=cell}
self.object=self;player.object=player
function self:isValid()return true end
function player:isValid()return true end
function player:sendEvent()end
for _,kind in ipairs({'NPC','Creature','Player'})do
 ty[kind].objectIsInstance=function(a)return a and a.kind==kind end
 ty[kind].record=function(a)return {name=a.recordId}end
end
ty.Actor.isDead=function()return f.dead end
ty.Actor.isInActorsProcessingRange=function()return f.inRange end
ty.Actor.activeEffects=function()return {getEffect=function(_,id)
 if id==balance.illusion.blindPenalty.effectId then return {magnitude=f.blind}end
end}end
ty.Actor.stats={ai={fight=function()return {base=0,modified=0}end}}
local helper={state=function()return {mode=f.mode or 'idle'}end,release=function()end,
 isOwned=function()return false end,update=function()end,observe=function()return {mode='idle'}end}
package.loaded['scripts.Requiem.small_animal_behavior']={new=function()return helper end}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
package.loaded['scripts.Requiem.stealth_noise']={}
package.loaded['openmw.core']={getSimulationTime=function()return 0 end,sendGlobalEvent=function()end,
 isWorldPaused=function()return false end}
package.loaded['openmw.self']=self
package.loaded['openmw.types']=ty
package.loaded['openmw.nearby']={players={player},actors={self,player}}
package.loaded['openmw.util']={vector3=v}
package.loaded['openmw.interfaces']={}
local observer=dofile('scripts/Requiem/stealth_observer.lua')
local update=upvalue(observer.engineHandlers.onUpdate,'updateObserver')
local deps=upvalue(update,'UPDATE')
deps.hasLineOfSight=function()return f.los end
deps.playerLightingVisibilityFactor=function()return f.light end
deps.movementNoiseProfile=function()return {visualMove=0}end
local function profile(sneaking,mastery,invisible)
 observer.eventHandlers.RequiemPlayerStealthProfileSnapshot({version=1,sneaking=sneaking==true,
  sneakMastery=mastery,invisibilityActive=invisible==true,
  visualDetectionMultiplier=sneaking and .2 or 1})
end
local function sample()
 return assert(observer.interface.getWitnessVisualEvidence(player),'actual witness evidence unavailable')
end
local function pose(distance,angle,z)
 local a=math.rad(angle or 0)
 player.position=v(math.sin(a)*distance,math.cos(a)*distance,z or self.position.z)
end
profile(false,true,false)
-- Directly below is visible even when body pitch would place that point in
-- the old local rear half; yaw-relative side vision keeps a genuine blind rear.
player.position=v(0,0,0)
local e=sample();assert(e.inFront and e.awarenessVisualContact and e.visualAutoConfirmReason=='exposed')
for _,angle in ipairs({0,80,100,119})do
 pose(2500,angle,0);e=sample();assert(e.inFront and e.awarenessVisualContact,'wide horizontal eye cone '..angle)
end
for _,angle in ipairs({121,150,180,-121})do
 pose(2500,angle,0);e=sample();assert(not e.inFront and not e.awarenessVisualContact,'rear blind sector '..angle)
end
self.rotation=rot(math.rad(90),math.rad(-65));pose(2500,90,0)
assert(sample().inFront,'species cone follows real yaw, independent of flight pitch')
self.rotation=rot(0,math.rad(80));pose(3000,0)
e=sample();assert(e.visualAutoConfirmReason=='exposed' and e.visualRate>0,'inclusive3000 exposed range')
pose(3001,0);e=sample();assert(e.awarenessVisualContact and not e.visualAutoConfirmReason)
pose(4100,0);assert(sample().awarenessVisualContact,'racer range must exceed ordinary2500')
pose(4201,0);assert(not sample().awarenessVisualContact,'outside4200 is unavailable')
pose(2500,0);e=sample()
local expected=balance.stealthPrototype.visualGainPerSecond*(1-2500/4200)
 *balance.stealthPrototype.stationaryVisualMultiplier*balance.stealthPrototype.visualCenterMultiplier*1.6
assert(math.abs(e.visualRate-expected)<1e-8,'species visual gain must compose once')
f.light=.34;e=sample();assert(e.awarenessVisualContact and not e.visualAutoConfirmReason,'dim light must not auto-confirm')
f.light=.35;assert(sample().visualAutoConfirmReason=='exposed','inclusive exposed lighting threshold')
f.light=0;assert(not sample().awarenessVisualContact,'darkness erased by wide eyes')
f.light=1;f.los=false;assert(not sample().awarenessVisualContact,'roof/rock must block overhead sight')
f.los=true;profile(false,true,true)
assert(not sample().awarenessVisualContact,'invisibility erased by species vision')
profile(true,true,false);e=sample()
assert(e.awarenessVisualContact and not e.visualAutoConfirmReason,'trained Sneak must retain gradual detection')
assert(math.abs(e.visualRate-expected*.2)<1e-8,'Sneak multiplier must still compose')
profile(true,false,false);assert(sample().visualAutoConfirmReason=='untrained-sneak')
profile(true,nil,false);assert(not sample().visualAutoConfirmReason,'missing mastery cannot count as untrained')
profile(false,true,false);f.blind=50
pose(2200,0);assert(not sample().awarenessVisualContact,'partial Blind must reduce species range')
pose(1400,0);assert(sample().visualAutoConfirmReason=='exposed','partial Blind scales auto-confirm equally')
f.blind=100;pose(0,0,0);assert(not sample().awarenessVisualContact,'full Blind must block direct-overhead vision')
f.blind=0
-- The same closure serves ordinary polling and the action witness. No new
-- detector can silently bypass the narrow species configuration.
pose(2500,0,0)
local distance=(player.position-self.position):length()
local _,_,rate,_,_,contact,maxDistance=deps.visualPerception(deps,player,distance,1,0,1,false)
e=sample();assert(contact==e.awarenessVisualContact and math.abs(rate-e.visualRate)<1e-8 and maxDistance==4200)
for _,id in ipairs({'cliff racer_diseased','cliff racer_blighted'})do
 self.recordId=id;pose(4100,0);assert(sample().awarenessVisualContact,id..' lost shared species vision')
end
for _,id in ipairs({'scrib','nix-hound','t_mod_cliff racer','cliff racer_quest'})do
 self.recordId=id;pose(3000,0);assert(not sample().awarenessVisualContact,id..' inherited racer range')
 pose(1000,100);assert(not sample().inFront,id..' inherited broadside eyes')
end
self.recordId='cliff racer';self.kind='NPC';self.type=ty.NPC
pose(3000,0);assert(not sample().awarenessVisualContact,'NPC with same ID inherited species vision')
self.kind='Creature';self.type=ty.Creature
local enabled=balance.creatures.cliffRacers.enabled
balance.creatures.cliffRacers.enabled=false
pose(3000,0);assert(not sample().awarenessVisualContact,'disabled racer profile retained vision')
balance.creatures.cliffRacers.enabled=enabled
-- Faster reaction sampling is limited to an admitted racer combat episode;
-- idle/watching and unrelated actors retain the established polling cadence.
deps.findPlayer=function()f.updates=f.updates+1;return nil end
f.mode='combat'
observer.engineHandlers.onUpdate(.05);assert(f.updates==0)
observer.engineHandlers.onUpdate(.05);assert(f.updates==1,'combat racer did not use .10 polling')
f.mode='aware'
for _=1,3 do observer.engineHandlers.onUpdate(.05)end
assert(f.updates==1,'watching racer sped up ordinary polling')
observer.engineHandlers.onUpdate(.05);assert(f.updates==2)
self.recordId='scrib';f.mode='combat'
for _=1,3 do observer.engineHandlers.onUpdate(.05)end
assert(f.updates==2,'unrelated creature inherited combat polling')
observer.engineHandlers.onUpdate(.05);assert(f.updates==3)
report('Cliff Racer vision: PASS actual shared FOV/rate/confirmation/witness closures; overhead/pitch/yaw,4200 range/240 cone/1.6 gain, lighting, walls, trained/untrained Sneak, invisibility/Blind, exact scope and ordinary/NPC exclusions; gameplay UNTESTED')
