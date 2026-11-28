-- Execute the actual movement owner and physical animation callback. Native
-- root-motion and AiCombat readiness still require gameplay verification.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local suite=assert(loadstring(read('tools/test_mobility_magic.lua')..'\n'..[=[
local small=b.creatures.smallAnimals
local gmst={fMinWalkSpeed=100,fMaxWalkSpeed=200,fMinWalkSpeedCreature=5,
 fMaxWalkSpeedCreature=300,fBaseRunMultiplier=1.6}
package.loaded['openmw.core'].getGMST=function(id)return gmst[id]end
local slow=1
package.loaded['scripts.Requiem.pure_bonuses'].get=function()
 return {movementSpeedPercent=0,movementSlowMultiplier=slow,attackSlowMultiplier=1}
end
Actor.getWalkSpeed=function()return gmst.fMinWalkSpeedCreature
 +speed.modified*(gmst.fMaxWalkSpeedCreature-gmst.fMinWalkSpeedCreature)/100 end
Actor.getRunSpeed=Actor.getWalkSpeed
local neutralRun=(gmst.fMinWalkSpeed+b.derivedAttributes.speed.neutralSpeed
 *(gmst.fMaxWalkSpeed-gmst.fMinWalkSpeed)/100)*b.movement.playerRunSpeedMultiplier
local function nominal(recordId)
 return small.profiles[assert(small.profilesByRecordId[recordId])]
end
target.type=Creature;target.controls={movement=1,sideMovement=0,run=true}
spells[target]={};swimming=false
local nativeSpeed={mudcrab=6,['mudcrab-diseased']=6,mudcrab_hrmudcrabnest=6,
 scrib=13,['scrib diseased']=13,['scrib blighted']=13,guar=50,guar_feral=50,guar_pack=50}
local function checkCalibratedRun(recordId,profileName)
 local profile=small.profiles[profileName]
 target.recordId=recordId;speed.base=profile.referenceSpeedAttribute
 speed.damage=0;speed.modifier=0;slow=1
 local owner=dofile('scripts/Requiem/movement.lua')
 owner.engineHandlers.onLoad();owner.engineHandlers.onActive();owner.engineHandlers.onUpdate(1)
 local function realRun()return Actor.getRunSpeed(target)*profile.nativeRunVelocityRatio end
 local expected=neutralRun*profile.runSpeedRatio
 near(realRun(),expected)
 assert(target.controls.movement==1 and target.controls.run and target.controls.sideMovement==0,
  'species speed adapter wrote AI movement controls')
 -- Repeated updates, native reads and current save/load cannot accumulate.
 for _=1,12 do owner.engineHandlers.onUpdate(.25);near(realRun(),expected)end
 local saved=owner.engineHandlers.onSave()
 owner=dofile('scripts/Requiem/movement.lua');owner.engineHandlers.onLoad(saved)
 owner.engineHandlers.onActive();owner.engineHandlers.onUpdate(1);near(realRun(),expected)
 slow=.8;owner.engineHandlers.onUpdate(.25);near(realRun(),expected*.8)
 slow=1;owner.engineHandlers.onUpdate(.25);near(realRun(),expected)
 -- External Speed damage/fortification changes the species input, rather
 -- than being overwritten by the calibrated baseline or another stat owner.
 speed.damage=speed.damage+2;owner.engineHandlers.onUpdate(1)
 local referenceWalk=5+profile.referenceSpeedAttribute*2.95
 near(realRun(),expected*(referenceWalk-2*2.95)/referenceWalk)
 speed.modifier=speed.modifier+3;owner.engineHandlers.onUpdate(1)
 near(realRun(),expected*(referenceWalk+2.95)/referenceWalk)
 owner.engineHandlers.onInactive();near(speed.damage,2);near(speed.modifier,3)
end
for recordId,profileName in pairs(small.profilesByRecordId)do
 if small.profiles[profileName].runSpeedRatio then checkCalibratedRun(recordId,profileName) end
end
for recordId,baseSpeed in pairs(nativeSpeed)do
 target.recordId=recordId;speed.base=baseSpeed;speed.damage=0;speed.modifier=0;slow=1
 local owner=dofile('scripts/Requiem/movement.lua')
 owner.engineHandlers.onLoad();owner.engineHandlers.onActive();owner.engineHandlers.onUpdate(1)
 local multiplier=nominal(recordId).landSpeedMultiplier
 near(Actor.getWalkSpeed(target),(5+baseSpeed*2.95)*multiplier)
 owner.engineHandlers.onUpdate(1);near(Actor.getWalkSpeed(target),(5+baseSpeed*2.95)*multiplier)
 swimming=true;owner.engineHandlers.onUpdate(1);near(speed.modified,baseSpeed);swimming=false
 owner.engineHandlers.onInactive()
end
-- Followers, quest rats and unrelated creatures retain the ordinary owner.
for _,recordId in ipairs({'rat_rerlas','rat_pack_rerlas','rat_telvanni_unique',
 'rat_telvanni_unique_2','guar_white_unique','guar_rollie_unique','guar_llovyn_unique','guar_pack_tarvyn_unique','nix-hound','mudcrab_unique','scrib_rerlas','t_mod_rat','generated:0x1',
 'alit','alit_blighted','kagouti','kagouti_hrk','shalk','shalk_blighted','shalk_diseased_hram'})do
 target.recordId=recordId;speed.base=8;speed.damage=0;speed.modifier=0
 local owner=dofile('scripts/Requiem/movement.lua')
 owner.engineHandlers.onLoad();owner.engineHandlers.onActive();owner.engineHandlers.onUpdate(1)
 near(speed.modified,8);owner.engineHandlers.onInactive()
end
-- Swimming keeps its original native baseline; no current Player state is
-- consulted by the fixed benchmark, even if an opponent has arbitrary stats.
target.recordId='rat';speed.base=8;speed.damage=0;speed.modifier=0;swimming=true
local owner=dofile('scripts/Requiem/movement.lua')
owner.engineHandlers.onLoad();owner.engineHandlers.onActive();owner.engineHandlers.onUpdate(1)
near(speed.modified,8);swimming=false;owner.engineHandlers.onUpdate(1)
near(Actor.getRunSpeed(target)*nominal('rat').nativeRunVelocityRatio,neutralRun*.95)
owner.engineHandlers.onInactive()

-- The real shared callback calibrates each native group's own start/stop
-- duration, preserving actual native contacts, options and slow composition.
local ty=package.loaded['openmw.types']
ty.Weapon={TYPE={},objectIsInstance=function()return false end}
Actor.getEquipment=function()return nil end;Actor.EQUIPMENT_SLOT.CarriedRight=99
local keys={attack1={2,3.6},attack2={5,5.8},attack3={8,10.4},swimattack1={12,13.2}}
local queries,ready,attackSlow,hook=0,true,1
package.loaded['openmw.animation']={getTextKeyTime=function(actor,key)
 assert(actor==target);queries=queries+1
 if not ready then return -1 end
 local group,kind=key:match('^(.-): (.*)$')
 local values=keys[group];if not values then return -1 end
 return values[kind=='start' and 1 or 2]
end}
package.loaded['scripts.Requiem.pure_bonuses'].get=function()return{attackSlowMultiplier=attackSlow}end
package.loaded['openmw.interfaces']={AnimationController={addPlayBlendedAnimationHandler=function(fn)hook=fn end}}
local function options(group)
 local value={speed=.75,startKey='start',stopKey='stop',loops=0,startPoint=.2,priority={3,4}}
 local priority=value.priority
 hook(group,value)
 assert(value.startKey=='start' and value.stopKey=='stop' and value.loops==0
  and value.startPoint==.2 and value.priority==priority and value.skip==nil,
  'tempo changed native keys, contact transport or animation options')
 return value.speed
end
target.type=Creature
for recordId,profileName in pairs(small.profilesByRecordId)do
 target.recordId=recordId;dofile('scripts/Requiem/ranged_handling.lua')
 local p=small.profiles[profileName]
 for _,group in ipairs({'attack1','attack2','attack3','swimattack1'})do
  local k=keys[group];local mult=p.attackIntervalSeconds and (k[2]-k[1])/p.attackIntervalSeconds or 1
  attackSlow=1;near(options(group),.75*mult)
  attackSlow=.8;near(options(group),.75*mult*.8)
 end
 for _,group in ipairs({'runforward','walkforward','idle','hit1','knockout','death1','spellcast'})do
  near(options(group),.75)
 end
end
target.recordId='rat_diseased';dofile('scripts/Requiem/ranged_handling.lua')
ready=false;attackSlow=.8;near(options('attack1'),.75*.8)
ready=true;near(options('attack1'),.75*1.6/1.1*.8)
local count=queries;near(options('attack1'),.75*1.6/1.1*.8)
assert(queries==count,'same actor/group re-read initialized native text keys')
for _,recordId in ipairs({'rat_rerlas','rat_pack_rerlas','rat_telvanni_unique','t_mod_rat'})do
 target.recordId=recordId;dofile('scripts/Requiem/ranged_handling.lua')
 near(options('attack1'),.75*.8)
end
target.type='npc';target.recordId='rat_diseased'
dofile('scripts/Requiem/ranged_handling.lua');near(options('attack1'),.75*.8)
target.type=ty.Player;dofile('scripts/Requiem/ranged_handling.lua');near(options('attack1'),.75)
report('PASS actual small-animal movement owner + native animation callback: all exact IDs/fixed neutral run and root-motion ratios, existing single Speed ownership, external Speed/slow, current save/load/inactive/swim, pet/quest/unrelated exclusion; per-group replacer keys and lazy readiness/slow once; real contacts/cadence UNTESTED')
]=]))
suite()
