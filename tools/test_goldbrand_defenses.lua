-- Actual victim owner and Ward/Mirror owner, using native-shaped APIs.
-- This models the engine; it does not establish native gameplay confirmation.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local fixture=assert(read('tools/test_bow_enchantments.lua'):match('^(.-)\nlocal a=attack%(%)'))
fixture=fixture:gsub('{x=x,length=', '{x=x,y=0,z=0,length=',1)
local run=assert(loadstring(fixture..'\n'..[=[
local gold=balance.enchantingMvp.weaponOnStrike.goldbrand
local elton=balance.enchantingMvp.weaponOnStrike.eltonbrand
local health={current=1000}
types.NPC={objectIsInstance=function(a)return a==victim end,record=function()return {class='warrior'}end}
types.Creature={objectIsInstance=function()return false end}
types.Actor.spells=function()return {}end
types.Actor.stats={dynamic={health=function()return health end,
 magicka=function(a)return a.magicka end}}
types.Actor.activeEffects=function(a)return {getEffect=function(_,id)
 return {magnitude=(a.effects or {})[id] or 0}
end}end
victim.object=victim;victim.magicka={current=10,base=100,modifier=0}
shooter.object=shooter
package.loaded['openmw.self']=victim
core.isWorldPaused=function()return false end
core.sound.isSoundPlaying=function()return false end;core.sound.stopSound3d=function()end
local total,contacts=0,0
I.Combat.onHit=function(a)
 assert(a.requiemResolvedElemental and not a.requiemResolvedSun)
 total=total+a.damage.health;contacts=contacts+1
end
local owner=dofile('scripts/Requiem/elemental_stream_actor.lua')
local function apply(id,options,profile)
 profile=profile or gold
 local d={hitId=id,attacker=shooter,damage=profile.damage,resourceDamage=0,
  spellId=profile.hitSpellId,hitPos=victim.position,absorptionMagicka=profile.cost}
 for k,v in pairs(options or {})do d[k]=v end
 owner.eventHandlers.RequiemElementalStreamHit(d);return d
end
local function effect(e)victim.effects=e end
effect({resistfire=50,resistmagicka=100})
local first=apply('gold-fire-half');near(total,15);assert(contacts==2)
owner.eventHandlers.RequiemElementalStreamHit(first);near(total,15)
local saved=owner.engineHandlers.onSave();owner.engineHandlers.onLoad(saved)
owner.eventHandlers.RequiemElementalStreamHit(first);near(total,15)
effect({resistfire=100});apply('gold-fire-immune');near(total,15)
effect({weaknesstofire=50});apply('gold-fire-weak');near(total,60)
effect({spellabsorption=100});apply('gold-absorb');near(total,60);near(victim.magicka.current,20)
-- Absorption returns the authored charge cost, independent of the payer's discount.
apply('gold-absorb-again');near(total,60);near(victim.magicka.current,30)
effect({});apply('gold-fixed');near(total,90)
owner.engineHandlers.onUpdate(2);near(total,90) -- no Destruction Burning/perk payload
apply('gold-unknown',{spellId=gold.hitSpellId..'_bolt'});near(total,90)
-- The same local receiver also accepts ordinary Creatures; no Sun category gate.
types.NPC.objectIsInstance=function()return false end
types.Creature.objectIsInstance=function(a)return a==victim end
apply('gold-creature');near(total,120)
types.NPC.objectIsInstance=function(a)return a==victim end
types.Creature.objectIsInstance=function()return false end

-- Both private weapon definitions retain resistance/absorption, while the
-- player's actual Ward/Mirror never sees their contact packets.
local function expect(id,profile,amount,options)
 local before=total;local d=apply(id,options,profile);near(total,before+amount);return d
end
effect({resistfire=50,resistmagicka=100});local eltonFirst=expect('elton-half',elton,22.5)
owner.eventHandlers.RequiemElementalStreamHit(eltonFirst)
local afterElton=total;local saved=owner.engineHandlers.onSave();owner.engineHandlers.onLoad(saved)
owner.eventHandlers.RequiemElementalStreamHit(eltonFirst);near(total,afterElton)
effect({weaknesstofire=50});expect('elton-weak',elton,67.5)
effect({spellabsorption=100});local beforeMagicka=victim.magicka.current
expect('elton-absorb',elton,0);near(victim.magicka.current,beforeMagicka+10)
-- Untrusted event flags cannot grant Razor's profile-only exceptions.
beforeMagicka=victim.magicka.current
expect('gold-forged-exceptions',gold,0,{ignoreMagicResistance=true,ignoreSpellAbsorption=true})
near(victim.magicka.current,beforeMagicka+10)
effect({});expect('elton-fixed',elton,45)
local fixed=total;owner.engineHandlers.onUpdate(2);near(total,fixed)
expect('elton-unknown',elton,0,{spellId=elton.hitSpellId..'_bolt'})

types.Player.objectIsInstance=function(a)return a==shooter or a==victim end
balance.reflectChannel.visuals.firstPersonAura=false
balance.reflectChannel.testBootstrap.autoIncomingProjectile=false
local ward=dofile('scripts/Requiem/reflect_channel_global.lua')
local function startWard(provider,power)
 ward.eventHandlers.RequiemReflectChannelState({active=false,player=victim})
 ward.eventHandlers.RequiemReflectChannelState({active=true,player=victim,provider=provider,
  snapshot={maxPower=power,refundFraction=0}})
 ward.engineHandlers.onUpdate(10)
end
local function returned()
 for _,e in ipairs(queue)do if e.name=='RequiemElementalStreamHit' then return e end end
end
for _,profile in ipairs({gold,elton})do
 for _,provider in ipairs({'ward','reflect'})do
  queue={};startWard(provider,100)
  expect(profile.hitSpellId..':'..provider,profile,profile.damage)
  for _,e in ipairs(queue)do assert(e.name~='RequiemElementalStreamWardCheck','weapon contact requested Ward')end
  assert(not returned(),'weapon contact was reflected or queued twice')
 end
end
-- GLOBAL also passes a typed private weapon request if it receives one; this
-- never consumes power or redirects it to the caster.
queue={};startWard('reflect',100)
ward.eventHandlers.RequiemElementalStreamWardCheck({target=victim,attacker=shooter,
 hitId='gold-global-contact',spellId=gold.hitSpellId,damage=30,resourceDamage=0,
 hitPos=victim.position,absorptionMagicka=10})
local r=assert(returned());assert(r.target==victim and r.data.wardChecked and not r.data.reflected and not r.data.wardBroke)
local before=total;owner.eventHandlers.RequiemElementalStreamHit(r.data);near(total,before+30)
owner.eventHandlers.RequiemElementalStreamHit(r.data);near(total,before+30)

-- A genuine spell projectile keeps the previous Ward block/break/Mirror path.
local function spellRequest(id)
 owner.eventHandlers.RequiemElementalStreamHit({hitId=id,attacker=shooter,damage=30,resourceDamage=0,
  spellId='requiem_firebolt_bolt',hitPos=victim.position,absorptionMagicka=10,
  fromWeapon=true}) -- A stray flag cannot classify an ordinary Firebolt as a Sun weapon burst.
 local request
 for n=#queue,1,-1 do if queue[n].name=='RequiemElementalStreamWardCheck' then
  request=table.remove(queue,n).data;break end end
 assert(request and request.hitPos==victim.position)
 ward.eventHandlers.RequiemElementalStreamWardCheck(request)
 return request
end
queue={};startWard('ward',100);before=total;spellRequest('real-spell-ward')
near(total,before);assert(not returned())
queue={};startWard('ward',20);spellRequest('real-spell-break')
r=assert(returned());assert(r.target==victim and r.data.wardBroke and r.data.wardChecked)
owner.eventHandlers.RequiemElementalStreamHit(r.data);near(total,before+30)
queue={};startWard('reflect',100);before=total;spellRequest('real-spell-mirror')
r=assert(returned());assert(r.target==shooter and r.data.reflected and r.data.spellId=='requiem_firebolt_bolt')
near(total,before)
assert(#spells==0)
print('PASS owned fire defenses: fixed30/45 resistance/absorption, authoritative exceptions, current-save dedup, contact Ward/Mirror bypass and genuine projectile block/break/Mirror preserved')
]=]))
setfenv(run,setmetatable({read=read},{__index=_G}));run()
