-- Actual shared victim/delivery/Ward owners. A successful Razor proc is a
-- fixed health hit, not forced death or a second native spell/defense roll.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local fixture=assert(read('tools/test_bow_enchantments.lua'):match('^(.-)\nlocal a=attack%(%)'))
fixture=fixture:gsub('{x=x,length=', '{x=x,y=0,z=0,length=',1)
local run=assert(loadstring(fixture..'\n'..[=[
local profiles=balance.enchantingMvp.weaponOnStrike
local razor=assert(profiles.razor)
assert(razor.damage==500 and razor.damageType=='magic'
 and razor.ignoreMagicResistance==true and razor.ignoreSpellAbsorption==true)
local health={current=700}
types.NPC={objectIsInstance=function(a)return a==victim end,record=function()return {class='warrior'}end}
types.Creature={objectIsInstance=function()return false end}
types.Player.objectIsInstance=function(a)return a==shooter or a==victim end
types.Actor.spells=function()return {}end
types.Actor.stats={dynamic={health=function()return health end,magicka=function(a)return a.magicka end}}
local effectReads={}
types.Actor.activeEffects=function(a)return {getEffect=function(_,id)
 effectReads[id]=(effectReads[id] or 0)+1
 return {magnitude=(a.effects or {})[id] or 0}
end}end
victim.object=victim;victim.magicka={current=10,base=100,modifier=0};victim.essential=true
shooter.object=shooter
package.loaded['openmw.self']=victim
core.isWorldPaused=function()return false end
core.sound.isSoundPlaying=function()return false end;core.sound.stopSound3d=function()end
local attacks={}
I.Combat.onHit=function(a)
 assert(a.sourceType==I.Combat.ATTACK_SOURCE_TYPES.Magic and a.requiemResolvedElemental)
 attacks[#attacks+1]=a
 health.current=math.max(0,health.current-a.damage.health)
 if health.current<=0 then victim.dead=true end
end
local owner=dofile('scripts/Requiem/elemental_stream_actor.lua')
balance.reflectChannel.visuals.firstPersonAura=false
balance.reflectChannel.testBootstrap.autoIncomingProjectile=false
local ward=dofile('scripts/Requiem/reflect_channel_global.lua')
local function startWard(provider)
 queue={}
 ward.eventHandlers.RequiemReflectChannelState({active=false,player=victim})
 ward.eventHandlers.RequiemReflectChannelState({active=true,player=victim,provider=provider,
  snapshot={maxPower=100,refundFraction=0}})
 ward.engineHandlers.onUpdate(10)
end
local function packet(id,profile,extra)
 profile=profile or razor
 local d={hitId=id,attacker=shooter,spellId=profile.hitSpellId,damage=profile.damage,
  resourceDamage=0,hitPos=victim.position,absorptionMagicka=profile.cost,
  ignoreMagicResistance=false,ignoreSpellAbsorption=false}
 for k,v in pairs(extra or {})do d[k]=v end
 owner.eventHandlers.RequiemElementalStreamHit(d)
 return d
end
local function noWard()
 local power
 for _,e in ipairs(queue)do
  assert(e.name~='RequiemElementalStreamWardCheck','Razor requested Ward/Mirror')
  if e.name=='RequiemWardPowerHudState' and e.data.active then power=e.data.current end
 end
 near(assert(power),100)
end
local originalRandom=math.random
math.random=function()error('Razor defense must not roll absorption or another proc')end
victim.effects={resistmagicka=1000,weaknesstomagicka=300,spellabsorption=100,
 resistfire=100,resistfrost=100,resistshock=100}
startWard('ward')
local first=packet('razor-survives-500')
near(health.current,200);near(victim.magicka.current,10);noWard()
assert(not victim.dead and #attacks==2,'500 was turned into instant death')
assert(attacks[1].attacker==shooter and attacks[1].damage.health==0
 and attacks[2].attacker==nil and attacks[2].damage.health==500,
 'nonlethal damage lost the common aggression/native damage tail')
assert(not effectReads.spellabsorption,'ignored absorption was still scanned')
owner.eventHandlers.RequiemElementalStreamHit(first);near(health.current,200)
local saved=owner.engineHandlers.onSave();owner.engineHandlers.onLoad(saved)
owner.eventHandlers.RequiemElementalStreamHit(first);near(health.current,200)
assert(#attacks==2,'current-load receipt replayed damage')
startWard('reflect');packet('razor-lethal-500');noWard()
near(health.current,0);near(victim.magicka.current,10)
assert(#attacks==3 and attacks[3].attacker==shooter and attacks[3].damage.health==500,
 'lethal damage did not retain native kill attribution')
assert(victim.essential,'receiver altered native essential/quest metadata')
packet('razor-already-dead');assert(#attacks==3)
-- Weakness cannot amplify the requested fixed proc either.
victim.dead=false;health.current=1000;victim.effects={weaknesstomagicka=300,spellabsorption=100}
owner.engineHandlers.onLoad(nil);startWard('reflect');packet('razor-weakness');noWard()
near(health.current,500);near(victim.magicka.current,10)
-- Unknown suffixes never acquire an exception or the private damage profile.
local before=#attacks
packet('razor-unknown',razor,{spellId=razor.hitSpellId..'_bolt'});assert(#attacks==before)

-- Goldbrand/Eltonbrand retain native resistance and absorption. Event flags
-- cannot borrow Razor's author-defined exceptions.
math.random=function()return 0 end
for _,profile in ipairs({profiles.goldbrand,profiles.eltonbrand})do
 health.current=1000;victim.dead=false;victim.effects={spellabsorption=100}
 local magicka=victim.magicka.current;before=#attacks
 packet(profile.hitSpellId..':forged',profile,{ignoreMagicResistance=true,ignoreSpellAbsorption=true})
 near(health.current,1000);near(victim.magicka.current,magicka+10);assert(#attacks==before)
 victim.effects={resistfire=100}
 packet(profile.hitSpellId..':fire-resist',profile,{ignoreMagicResistance=true,ignoreSpellAbsorption=true})
 near(health.current,1000)
end
-- A genuine projectile also ignores forged bypass fields and requests Ward.
queue={};victim.effects={};startWard('ward')
packet('ordinary-spell',razor,{spellId='requiem_firebolt_bolt',damage=30,fromWeapon=true,
 ignoreMagicResistance=true,ignoreSpellAbsorption=true})
local request
for _,e in ipairs(queue)do if e.name=='RequiemElementalStreamWardCheck' then request=e.data end end
assert(request,'ordinary spell projectile bypassed Ward')
ward.eventHandlers.RequiemElementalStreamWardCheck(request)
for _,e in ipairs(queue)do assert(e.name~='RequiemElementalStreamHit','charged Ward failed to block genuine projectile')end
math.random=originalRandom
assert(#spells==0,'Razor introduced a native damage spell')
print('PASS Razor defenses: profile-only fixed500 ignores MR/weakness/absorption and Ward/Mirror; shared nonlethal/lethal attribution, essential metadata, current-save dedup; fire weapons and real projectile defenses preserved')
]=]))
setfenv(run,setmetatable({read=read},{__index=_G}));run()
