-- Staff-specific filtering travels through the actual area-query and victim relay.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local source=assert(read('tools/test_illusion_calm_mass_delivery.lua'):match('^(.-)\n%-%- Loading the shared bounds'))
local fixture=assert(loadstring(source..'\nreturn transport'))()
local f=fixture()
local staffs=require('scripts.Requiem.staff_profiles')
local staff=staffs.byKey('herder')
local weapon={recordId=staff.recordId,enchant=staff.enchantmentId,isValid=function()return true end}
local types=package.loaded['openmw.types']
types.Actor.EQUIPMENT_SLOT={CarriedRight=1};types.Actor.STANCE={Weapon=1}
types.Actor.getEquipment=function()return weapon end;types.Actor.getStance=function()return 1 end
types.Weapon={objectIsInstance=function()return true end,record=function(o)return {enchant=o.enchant}end}
types.Creature.TYPE={Creatures=0,Daedra=1,Undead=2,Humanoid=3}
types.Creature.record=function(o)return {type=o.creatureType or 0}end
local animal=f.actor('rat','creature','living',900)
local npc=f.actor('npc','npc','living',900)
local humanoid=f.actor('ogre','creature','living',900);humanoid.creatureType=3
local undead=f.actor('undead','creature','undead',900);undead.creatureType=2
local daedra=f.actor('daedra','creature','daedra',900);daedra.creatureType=1
f.nearby.actors={animal,npc,humanoid,undead,daedra}
local oldRay=f.nearby.castRay
f.nearby.castRay=function(from,to,options)
 if not options.collisionType then return oldRay(from,to,options)end
 return {hit=false}
end
local before=f.snapshot()
assert(f.client.interface.releaseStaffTest(weapon,weapon.recordId))
local event=f.events[#f.events];assert(event.name=='RequiemTargetedSpellCast')
f.server.eventHandlers.RequiemTargetedSpellCast(event.data)
local query=f.impact('projectile:'..#f.launches,f.vec(0,850,0))
local response=assert(f.query(query));f.replyArea(response)
assert(#animal.events==1 and animal.events[1].data.fromStaff and animal.events[1].data.token==nil)
assert(animal.events[1].data.absorptionMagicka==staff.chargeCost)
for _,a in ipairs({npc,humanoid,undead,daedra})do assert(#a.events==0,a.id)end
assert(f.snapshot().magicka==before.magicka and f.snapshot().xp==before.xp)
-- Victim effect-time XP stays suppressed for staff, including persisted owners.
local body=assert(read('scripts/Requiem/illusion_control_actor.lua'):match('(local function emitXp%b().-)\nlocal function additiveEffectId'))
local xp=0
local caster={sendEvent=function()xp=xp+1 end}
local env=setmetatable({self={object=animal},types=types,valid=function()return true end},{__index=_G})
types.Player.objectIsInstance=function()return true end
local chunk=assert(loadstring(body..'\nreturn emitXp'));setfenv(chunk,env);local emit=chunk()
emit({attacker=caster,elapsed=10,fromStaff=true});assert(xp==0)
emit({attacker=caster,elapsed=10});assert(xp==1,'ordinary spell XP preserved')
print('PASS: Herder actual area relay affects animal only; staff identity survives area fanout; no staff effect-time XP')
