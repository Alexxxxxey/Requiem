local contactCfg=require('scripts.Requiem.balance_config').combat.meleeContact.npc
local contactEnabled=contactCfg.enabled;contactCfg.enabled=false
-- Execute existing movement integration plus the actual attack consumers.
-- Native animation progression and ActiveSpells lifecycle remain engine tests.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local run=assert(loadstring(read('tools/test_mobility_magic.lua')..'\n'..[=[
local pure=package.loaded['scripts.Requiem.pure_bonuses']
local movementSlow,attackSlow,attackBonus=1,1,0
pure.get=function()return {movementSpeedPercent=0,movementSlowMultiplier=movementSlow,
 attackSlowMultiplier=attackSlow,attackSpeedPercent=attackBonus}end
-- Full creature adapter: onset/expiry before the ordinary slow poll, repeated
-- updates without accumulating Speed damage, current save/load and cleanup.
creature.engineHandlers.onActive();creature.engineHandlers.onUpdate(1)
near(speed.modified,100)
movementSlow=.8;creature.engineHandlers.onUpdate(.25);near(speed.modified,80)
for _=1,10 do creature.engineHandlers.onUpdate(.25)end
near(speed.modified,80);assert(target.controls.movement==1 and target.controls.run)
local saved=creature.engineHandlers.onSave()
creature=dofile('scripts/Requiem/movement.lua')
creature.engineHandlers.onLoad(saved);creature.engineHandlers.onActive();creature.engineHandlers.onUpdate(.25)
near(speed.modified,80)
movementSlow=1;creature.engineHandlers.onUpdate(.25);near(speed.modified,100)
creature.engineHandlers.onInactive();near(speed.damage,0)
-- Full NPC adapter preserves unrelated Speed damage and the ordinary baseline.
target.type='npc';speed.damage=5
local npc=dofile('scripts/Requiem/movement.lua')
npc.engineHandlers.onActive();npc.engineHandlers.onUpdate(1)
local normal=speed.modified
movementSlow=.8;npc.engineHandlers.onUpdate(.25);near(speed.modified,normal*.8)
movementSlow=1;npc.engineHandlers.onUpdate(.25);near(speed.modified,normal)
npc.engineHandlers.onInactive();near(speed.damage,5)
-- The same real target calculation is used by the player (control adapter).
local movementSource=read('scripts/Requiem/movement.lua')
local block=assert(movementSource:match('(local function calculateMovementTarget.-)\nlocal function npcExternalSpeedComponents'))
local calc=assert(loadstring(block..'\nreturn calculateMovementTarget'))
local ty=package.loaded['openmw.types']
setfenv(calc,setmetatable({self={type=ty.Player},types=ty,core=package.loaded['openmw.core'],
 cfg=b.movement,speedCfg=b.derivedAttributes.speed,pure=pure,number=number,clamp=clamp,EPSILON=.0001,
 derived={speedMovementBonusPercent=function()return 0 end},evasionMovementSpeedBonusPercent=function()return 0 end,
 armorSpeedMultiplier=function()return .9 end,intoxicationMovementMultipliers=function()return 1,1 end}, {__index=_G}))
calc=calc();local _,_,_,_,normalWalk=calc(100,0,false,false)
movementSlow=.8;local _,_,_,_,slowWalk=calc(100,0,false,false);near(slowWalk,normalWalk*.8)
-- Actual shared animation hook: NPC melee/unarmed, creature attack/swimattack,
-- all ranged phases, and neutral locomotion/spell/hit/death/cosmetic staff cast.
local handler
local interfaces={AnimationController={addPlayBlendedAnimationHandler=function(fn)handler=fn end}}
package.loaded['openmw.interfaces']=interfaces
local Weapon={TYPE={MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11},
 objectIsInstance=function(o)return o.weapon==true end,record=function(o)return o.record end}
ty.Weapon=Weapon
local weapon
Actor.getEquipment=function()return weapon end
Actor.EQUIPMENT_SLOT.CarriedRight=99
package.loaded['scripts.Requiem.marksman_weapon_class']={classify=function()return 'heavy'end}
dofile('scripts/Requiem/ranged_handling.lua')
local function playback(group,first,last,extra)
 local opts={speed=1,startKey=first or 'start',stopKey=last or 'stop'}
 for k,v in pairs(extra or {})do opts[k]=v end
 handler(group,opts);return opts.speed
end
attackSlow=.85
target.type=Creature
near(playback('attack1'),.85);near(playback('swimattack3'),.85)
for _,g in ipairs({'walkforward','swimforward','spellcast','hit1','death1','idle'})do near(playback(g),1)end
target.type='npc';near(playback('handtohand','chop start','chop max attack'),.85)
weapon={weapon=true,record={type=1}}
attackBonus=5;near(playback('weapononehand','chop start','chop max attack'),1.05*.85)
near(playback('weapononehand','chop start','chop max attack',{requiemStaffCast=true}),1)
target.type=ty.Player;near(playback('weapononehand','chop start','chop max attack'),1) -- no double melee scaling
for _,row in ipairs({{9,'bow'},{10,'crossbow'},{11,'thrown'}})do
 weapon.record.type=row[1]
 local class=row[2]=='thrown' and 'thrown' or 'heavy'
 local c=b.combat.rangedHandling.animationSpeedMultiplier[row[2]] or {}
 near(playback('weaponbow','shoot start','shoot max attack'),(c[class] or c.default or 1)*1.05*.85)
end
-- Actual player tempo multiplier: armed racial/perk modifiers compose once;
-- unarmed receives the slow without acquiring weapon-only racial haste.
interfaces.RequiemPerks={weaponAttackSpeedMultiplier=function()return 1.2 end}
local tempo=read('scripts/Requiem/attack_tempo.lua')
block=assert(tempo:match('(local function weaponPerkSpeedMultiplier.-)\nlocal function baseThresholdSeconds'))
local get=assert(loadstring(block..'\nreturn weaponPerkSpeedMultiplier'))
setfenv(get,setmetatable({self=target,I=interfaces,pure=pure,number=number,getWeaponRecord=function()return weapon and weapon.record end},{__index=_G}))
get=get();near(get('sword'),1.2*1.05*.85);weapon=nil;near(get(nil),1.2*.85)
-- Actual Fatigue draw timing follows the same reduced playback multiplier.
local stamina=read('scripts/Requiem/combat_stamina.lua')
block=assert(stamina:match('(local function rangedFullDrawSeconds.-)\nend'))..'\nend'
local duration=assert(loadstring(block..'\nreturn rangedFullDrawSeconds'))
setfenv(duration,setmetatable({self=target,pure=pure,number=number,balance=b,cfg=b.combat.attackStamina,
 marksmanStatus=function()return {quickShot=true}end},{__index=_G}))
duration=duration();attackSlow=1
local baseDuration=duration({rangedKind='bow',rangedClass='heavy'})
attackSlow=.85;near(duration({rangedKind='bow',rangedClass='heavy'}),baseDuration/.85)
]=]))
setfenv(run,setmetatable({read=read},{__index=_G}));run()
report('PASS: actual player/NPC/creature movement, save/expiry/external Speed ownership; physical-only melee/unarmed/creature/ranged playback, perk/racial composition and matched draw Fatigue timing')

contactCfg.enabled=contactEnabled
