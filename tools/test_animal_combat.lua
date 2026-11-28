-- Actual common Combat AP/Impact and post-defense tail, using real trait and
-- Impact owners. Physics/native animation and native HP application are modeled.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local base=assert(read('tools/test_charge_mass.lua'):match('^(.-)\nlocal a=actor%(81%.4'))
local integration=read('tools/test_volendrung_combat.lua')
local first=assert(integration:find('local function between(source,first,last)',1,true))
local last=assert(integration:find('-- Identical force gives the same result',first,true))
local setup=integration:sub(first,last-1)
setup=setup:gsub('local instance=0','local instance=0\nlocal clock=0',1)
setup=setup:gsub('getSimulationTime=function%(%)return 0 end','getSimulationTime=function()return clock end')
local run=assert(loadstring(base..'\n'..setup..'\n'..[=[
local function vec(x,y,z)
 return setmetatable({x=x or 0,y=y or 0,z=z or 0},
  {__sub=function(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end})
end
local room={}
room.isInSameSpace=function(_,a)return a.cell==room end
package.loaded['openmw.util']={vector3=vec}
local anim={BONE_GROUP={LowerBody=1},
 isPlaying=function(a,g)return a.groups and a.groups[g]==true end,
 getActiveGroup=function(a)return a.lowerBody or 'attack1' end,
 getTextKeyTime=function(a,g)return a.keys and a.keys[g] end,
 getCurrentTime=function(a)return a.cursor end,
 getSpeed=function(a)return a.speed end,
 setSpeed=function(a,g,speed)a.speed=speed end}
package.loaded['openmw.animation']=anim
local handlers,playHook={},nil
I.AnimationController={addPlayBlendedAnimationHandler=function(fn)playHook=fn end,addTextKeyHandler=function(group,fn)assert(group=='');handlers[#handlers+1]=fn end}
local procs,nativeMagic={},{}
I.RequiemAlchemyPoison={applyAnimalPoison=function(a,id)
 procs[#procs+1]={attacker=a,id=id};return true
end}
local function extend(s,id)
 s.attacker.recordId=id;s.attacker.type=types.Creature;s.attacker.groups={attack3=true}
 for _,a in ipairs({s.attacker,s.victim})do
  a.cell=room;a.position=vec(0,0,0)
  a.rotation=setmetatable({},{__mul=function()return vec(0,1,0)end})
 end
 s.env.Creature=types.Creature
 s.env.clamp=function(v,a,b)return math.max(a,math.min(b,v))end
 s.env.core.magic={spells={records={req_animal_fire_shalk={id='req_animal_fire_shalk'}}}}
 -- The actual animal helper captures the public local-context modules once.
 local ac=require('scripts.Requiem.animal_combat')
 local nativeCore=package.loaded['openmw.core'];nativeCore.magic=s.env.core.magic
 Actor.activeSpells=function(v)return{add=function(_,p)nativeMagic[#nativeMagic+1]={target=v,params=p}end}end
 s.env.getSourceTypeName=function(v)return v end
 s.env.getAttackTypeName=function(v)return tostring(v)end
 s.env.tryGetLiveWeaponRecord=function()return nil end
 s.env.resolveRangedWeaponRecord=function()return nil end
 s.env.CREATURE_UNARMED_PENETRATION=.10
 s.env.UNARMED_PENETRATION=0
 s.env.UNKNOWN_WEAPON_PENETRATION=0
 s.env.POWER_MELEE_AP_MULTIPLIER=1
 s.env.NORMAL_MELEE_AP_MULTIPLIER=.5
 s.env.MAX_ARMOR_PENETRATION=balance.characterSheet.caps.armorPenetrationPercent/100
 s.env.ARMOR_PENETRATION_ENABLED=true
 s.env.attackModeCfg=balance.combat.attackModes
 s.env.rescuedAttacks={};s.env.glancingAttacks={}
 s.env.getWeaponSkillValue=function()return 0 end;s.env.getAgility=function()return 0 end
 local pen=between(source,'local function getMeleeArmorPenetrationMode(','local function logFailedMeleeAttack_UNUSED(')
 local compile=assert(loadstring(pen..'\nreturn buildPenetrationInfo'))
 setfenv(compile,s.env);s.pen=compile();s.env.buildPenetrationInfo=s.pen
 s.env.currentAttack=nil
 s.env.I.Combat.getArmorRating=function(a)return a.armor or 0 end
 s.env.DAMAGE_REDUCTION_PER_AR=balance.combat.armorRating.damageReductionPerAR
 s.env.MAX_DAMAGE_REDUCTION=balance.characterSheet.caps.physicalDamageReductionPercent/100
 s.env.mageArmorRuntime={specialPhysicalReduction=function()return 0,0,0 end}
 s.env.logArmorHit=function()end
 local armor=between(source,'local function adjustDamageForArmor(','local function applyArmor(')
 compile=assert(loadstring(armor..'\nreturn adjustDamageForArmor'));setfenv(compile,s.env);s.armor=compile()
 s.env.interface={}
 s.env.baseCombat={adjustDamageForDifficulty=function()s.difficultyCalls=(s.difficultyCalls or 0)+1 end}
 local tail=assert(source:match('(interface%.adjustDamageForDifficulty = function%b().-)\nend'))..'\nend'
 compile=assert(loadstring(tail..'\nreturn interface.adjustDamageForDifficulty'))
 setfenv(compile,s.env);s.tail=compile()
 function s.natural(options)
  local a=s.attack('POWER',{damage={health=150}},nil)
  a.weapon=nil;a.type=I.Combat.ATTACK_TYPES.Thrust
  for k,v in pairs(options or {})do a[k]=v end
  s.env.damageInfoByAttack[a]=nil
  return a
 end
 function s.contact(a)
  s.env.equipmentRuntime.animalAttacks.normalizeNatural(a)
  s.api.prepare(a)
  if not a.successful or s.godmode then return end
  s.env.currentAttack=a
  local raw=a.damage.health or 0
  a.damage.health=raw>0 and math.max(s.armor(raw,s.victim),1) or 0
  s.tail(a)
  s.physicalWrites=(s.physicalWrites or 0)+1
  s.victim.health.current=s.victim.health.current-a.damage.health
 end
 return s,ac
end

-- Actual AP dispatcher: explicit species AP has no native random-strength/
-- weapon-charge multiplier. Unlisted animals and hound retain the old5/10%.
local aps={bm_bear_black=25,bm_bear_brown=25,bm_bear_snow_unique=25,bm_bear_spr_unique=25,
 dreugh=15,dreugh_koal=25,durzog_wild=10,durzog_war_trained=15,durzog_war=20}
for id,wanted in pairs(aps)do
 local s=extend(scenario(),id)
 for _,strength in ipairs({0,.2,.5,.8,1})do
  local a=s.natural({strength=strength})
  local pen=s.pen(a)
  near(pen.nominalPen,wanted/100);near(pen.finalPen,wanted/100)
  near(pen.chargeFactor,1);near(pen.expertise,1)
 end
end
for _,id in ipairs({'alit','alit_diseased','alit_blighted','kagouti','kagouti_blighted',
 'kagouti_diseased','kagouti_hrk','kagouti_mating'}) do
 local s=extend(scenario(),id)
 local runtime=s.env.equipmentRuntime.animalAttacks
 local normal=s.natural({type=I.Combat.ATTACK_TYPES.Chop,strength=1})
 s.attacker.groups={attack1=true}
 runtime.normalizeNatural(normal)
 assert(normal.requiemNaturalAttackKind=='normal');near(normal.damage.health,150)
 if id:find('kagouti') then near(s.pen(normal).finalPen,0) end
 local power=s.natural({strength=0})
 s.attacker.groups={attack3=true}
 runtime.normalizeNatural(power);runtime.normalizeNatural(power)
 assert(power.requiemNaturalAttackKind=='power');near(power.damage.health,225)
 if id:find('kagouti') then near(s.pen(power).finalPen,.15) end
end
for _,id in ipairs({'nix-hound','rat','unreviewed_creature'})do
 local s=extend(scenario(),id)
 near(s.pen(s.natural({strength=.5})).finalPen,.05)
 near(s.pen(s.natural({strength=1})).finalPen,.10)
end
-- Even a mistaken oversized configured natural value still passes common80cap.
local saved=balance.actorTraits.speciesPackages.dreugh.attack.armorPenetrationPercent
balance.actorTraits.speciesPackages.dreugh.attack.armorPenetrationPercent=200
package.loaded['scripts.Requiem.animal_combat']=nil
local s=extend(scenario(),'dreugh');near(s.pen(s.natural()).finalPen,.8)
balance.actorTraits.speciesPackages.dreugh.attack.armorPenetrationPercent=saved
package.loaded['scripts.Requiem.animal_combat']=nil

for _,id in ipairs({'bm_bear_black','kagouti'})do
 s=extend(scenario(),id);s.api.prepare(s.natural())
 assert(s.api.pending()=='KNOCKDOWN' and s.ledger.has('combat:knockdown'),id..' designated native group lost permission')
 s=extend(scenario(),id);s.attacker.groups={attack1=true}
 s.api.prepare(s.natural({type=I.Combat.ATTACK_TYPES.Chop,strength=1}))
 assert(s.api.pending()~='KNOCKDOWN','random native strength granted a non-designated knockdown')
 s=extend(scenario(),id);s.attacker.groups={}
 s.api.prepare(s.natural());assert(s.api.pending()~='KNOCKDOWN','missing animation invented a heavy/head strike')
 s=extend(scenario(),id);s.victim.size=6;s.attacker.size=.45
 s.api.prepare(s.natural());assert(not s.ledger.has('combat:knockdown'),'animal bypassed shared body-size gate')
 s=extend(scenario(),id);s.attacker.fatigue.current=1
 s.api.prepare(s.natural());assert(s.api.pending()=='NONE','exhausted animal retained physical control')
 s=extend(scenario(),id);s.api.prepare(s.natural());s.api.prepare(s.natural())
 assert(s.api.save().customKnockdownTimer==1.5,'repeat contact extended the native knockout lease')
end
for _,id in ipairs({'bm_horker','durzog_wild','durzog_war_trained','durzog_war'})do
 s=extend(scenario(),id);s.api.prepare(s.natural())
 assert(s.api.pending()=='STAGGER' and not s.ledger.isActive(),id..' Power stagger created knockdown permission')
 s=extend(scenario(),id);s.attacker.groups={attack1=true}
 s.api.prepare(s.natural({type=I.Combat.ATTACK_TYPES.Chop,strength=1}))
 assert(s.api.pending()=='NONE',id..' ordinary animation inherited heavy stagger')
end

-- Real final tail after Armor/difficulty, not an early onHit observer. Spell
-- records/poison defenses stay in their existing native/local owners.
local poisons={scrib='req_animal_poison_scrib',['kwama warrior']='req_animal_poison_kwama',
 alit_diseased='req_animal_poison_alit',alit_blighted='req_animal_poison_alit',
 netch_bull='req_animal_poison_netch',netch_betty='req_animal_poison_netch',netch_giant_unique='req_animal_poison_netch'}
for _,victimKind in ipairs({types.Player,types.NPC,types.Creature})do
 for id,spellId in pairs(poisons)do
  s=extend(scenario(),id);s.victim.type=victimKind;s.victim.player=victimKind==types.Player;s.victim.armor=100
  local a=s.natural({damage={health=40}});local before=#procs
  s.contact(a)
  assert(#procs==before+1 and procs[#procs].attacker==s.attacker and procs[#procs].id==spellId,
   id..' did not deliver '..spellId..' once to '..tostring(victimKind))
  assert(s.physicalWrites==1 and s.difficultyCalls==1)
  s.tail(a);assert(#procs==before+1,'same final contact applied poison twice')
  near(s.victim.health.current,1000-a.damage.health)
 end
 s=extend(scenario(),'shalk');s.victim.type=victimKind;s.victim.player=victimKind==types.Player
 local before=#nativeMagic;local a=s.natural({damage={health=40}});s.contact(a)
 assert(#nativeMagic==before+1 and s.physicalWrites==1)
 local row=nativeMagic[#nativeMagic];local p=row.params
 assert(row.target==s.victim and p.id=='req_animal_fire_shalk' and p.caster==s.attacker
  and #p.effects==1 and p.effects[1]==0 and p.ignoreReflect==true
  and p.ignoreResistances==false and p.ignoreSpellAbsorption==false and p.stackable==false)
 s.tail(a);assert(#nativeMagic==before+1)
end
for _,id in ipairs({'alit','rat','kwama forager','kwama worker','kwama queen','nix-hound','foreign_alit_diseased'})do
 s=extend(scenario(),id);local before=#procs;s.contact(s.natural({damage={health=20}}))
 assert(#procs==before,id..' gained venom from a name/tag guess')
end
for _,reason in ipairs({'miss','guard','partialguard','zero','dead','lethal','deadAttacker','invalid','weapon','ranged','magic','otherCell','godmode'})do
 for _,id in ipairs({'scrib','shalk'})do
  s=extend(scenario(),id);local a=s.natural({damage={health=20}})
  if reason=='miss'then a.successful=false
  elseif reason=='guard'then s.block=true
  elseif reason=='partialguard'then a.requiemGuardResult={absorption=.5}
  elseif reason=='zero'then a.damage.health=0
  elseif reason=='dead'then s.victim.health.current=0
  elseif reason=='lethal'then a.damage.health=1000
  elseif reason=='deadAttacker'then s.attacker.health.current=0
  elseif reason=='invalid'then s.attacker.isValid=function()return false end
  elseif reason=='weapon'then a.weapon=hammer
  elseif reason=='ranged'then a.sourceType='ranged'
  elseif reason=='magic'then a.sourceType='magic'
  elseif reason=='otherCell'then s.attacker.cell={}
  elseif reason=='godmode'then s.godmode=true end
  local beforeP,beforeF=#procs,#nativeMagic;s.contact(a)
  assert(#procs==beforeP and #nativeMagic==beforeF,reason..' admitted '..id..' contact payload')
 end
end

local function chargeSetup(mode,sendStart,id,group)
 clock=0;handlers={}
 local s,ac=extend(scenario(),id or 'bm_frost_boar')
 s.victim.position=vec(0,150,0);s.attacker.groups={};s.attacker.controls={run=mode~='walk'}
 s.attacker.ATTACK_TYPE={NoAttack=0,Any=1}
 if mode=='wrong-direction' then s.victim.position=vec(0,-150,0) end
 local owner=ac.new(s.attacker,function()error('attacker must not apply victim control')end)
 I.AI={getActivePackage=function()return{type='Combat',target=s.victim}end}
 owner.update(.1)
 for n=1,4 do
  clock=clock+.1
  if mode=='forward' or mode=='walk' or mode=='wrong-direction' then s.attacker.position=vec(0,n*20,0)
  elseif mode=='side'then s.attacker.position=vec(n*20,0,0)
  elseif mode=='back'then s.attacker.position=vec(0,-n*20,0)
  elseif mode=='slow'then s.attacker.position=vec(0,n*5,0)end
  owner.update(.1)
 end
 assert(#handlers==1,'boar registered duplicate text-key observers')
 if id then
  local opts={speed=.8}
  playHook(group,opts)
  assert(not opts.skip)
  near(opts.speed,mode=='forward' and .32 or .8)
 end
 s.attacker.groups={[group or 'attack3']=true}
 handlers[1](group or 'attack3','start')
 local receiver=s.env.equipmentRuntime.animalAttacks
 if sendStart then for _,e in ipairs(s.events)do
  if e.name=='RequiemAnimalAttackWitness'then assert(e.actor==s.victim);receiver.receiveWitness(e.data)end
 end end
 return s,owner,receiver
end
Actor.isOnGround=function()return true end;Actor.isSwimming=function()return false end
-- Ordinary native bites share the cadence/recovery owner without earning
-- charge witnesses or power damage. All installed attack clips use Hit time.
for _,case in ipairs({{'shalk',2,.45},{'shalk_diseased',2,.45},{'shalk_blighted',2,.45},{'shalk_diseased_hram',2,.45}}) do
 local id,interval,windup=unpack(case)
 clock=0;handlers={};playHook=nil
 local c,ac=extend(scenario(),id)
 local a=c.attacker
 a.groups={};a.controls={run=true,use=1};a.ATTACK_TYPE={NoAttack=0,Any=1}
 a.keys={['attack1: start']=10,['attack1: hit']=10.3,['attack1: stop']=11,
  ['attack2: start']=20,['attack2: hit']=20.6,
  ['attack3: start']=30,['attack3: hit']=30.45}
 I.AI={getActivePackage=function()return {type='Combat',target=c.victim}end}
 local owner=ac.new(a,function()error('ordinary bite created running control')end)
 owner.update(.1);assert(playHook and #handlers==1)
 for _,key in ipairs({'equip','unequip'}) do
  local opts={speed=1,startKey=key..' start',stopKey=key..' stop'}
  playHook('attack1',opts);assert(not opts.skip and opts.speed==1)
 end
 I.RequiemStealthObserver={admitNativeAttack=function(_,opts)opts.skip=true;return false end}
 local opts={speed=1};playHook('attack1',opts);assert(opts.skip)
 near(owner.save().swingRemaining,0)
 I.RequiemStealthObserver=nil
 for n=1,3 do
  local group='attack'..n
  opts={speed=1};playHook(group,opts);assert(not opts.skip)
  near((a.keys[group..': hit']-a.keys[group..': start'])/opts.speed,windup)
  a.groups={[group]=true};handlers[1](group,'start')
  assert(owner.save().ownWitness==nil,'ordinary attack manufactured a charge witness')
  clock=clock+windup;a.cursor=a.keys[group..': hit'];a.speed=opts.speed
  handlers[1](group,'hit') -- A miss reserves the same interval as a hit.
  if n==1 then near(a.speed,.7/(interval-windup)) end
  a.controls.use=1;owner.update(.01);assert(a.controls.use==1,'recovery rewrote native pursuit')
  local saved=owner.save();near(saved.swingRemaining,interval-windup)
  owner.load(saved);a.groups={};a.controls.use=1;owner.update(.01)
  assert(a.controls.use==0,'current save lost remaining attack interval')
  opts={speed=1};playHook('attack2',opts);assert(opts.skip)
  clock=clock+interval-windup+.01
 end
 local hit=c.natural({type=I.Combat.ATTACK_TYPES.Thrust})
 c.env.equipmentRuntime.animalAttacks.normalizeNatural(hit)
 assert(hit.requiemNaturalAttackKind==nil and hit.damage.health==150,'ordinary bite became power')
end
-- Kwama phase transitions follow the playing clip; modifiers applied before
-- OR after the Play hook survive once, including Hit delivered after a hitch.
-- Recovery ends before the separate cooldown and misses cost the same interval.
for _,case in ipairs({{'kwama worker',1.6,.30,.15,.35},{'kwama worker entrance',1.6,.30,.15,.35},
 {'kwama worker diseased',1.6,.30,.15,.35},{'kwama worker blighted',1.6,.30,.15,.35},
 {'kwama warrior',1.3,.42,.18,.5},{'kwama warrior blighted',1.3,.42,.18,.5},{'kwama warrior shurdan',1.3,.42,.18,.5}})do
 for _,mult in ipairs({.5,1,1.6})do
  for _,prefix in ipairs({'attack','swimattack'})do
   clock=0;handlers={};playHook=nil
   local id,interval,windup,strike,recovery=unpack(case)
   local c,ac=extend(scenario(),id);local a=c.attacker
   a.groups={};a.controls={use=1};a.ATTACK_TYPE={NoAttack=0}
   I.AI={getActivePackage=function()return {type='Combat',target=c.victim}end}
   local owner=ac.new(a,function()error('ordinary Kwama created charge')end)
   owner.update(.01)
   for n=1,3 do
    local group=prefix..n;local begin=n*10;local hit=begin+n*.25;local stop=hit+.4
    a.keys={[group..': start']=begin,[group..': hit']=hit,[group..': stop']=stop}
    I.RequiemStealthObserver={admitNativeAttack=function(_,opts)opts.skip=true;return false end}
    local denied={speed=1};playHook(group,denied);assert(denied.skip)
    near(owner.save().swingRemaining,0)
    I.RequiemStealthObserver=nil
    local opts={speed=n==1 and mult or 1};playHook(group,opts);assert(not opts.skip)
    a.speed=opts.speed*(n==1 and 1 or mult);a.groups={[group]=true}
    a.cursor=begin;handlers[1](group,'start')
    local split=begin+(hit-begin)*.6
    near((split-begin)/a.speed,windup/mult)
    a.cursor=split-.001;owner.update(.01);near((split-begin)/a.speed,windup/mult)
    local saved=owner.save();owner.load(saved) -- current-save during windup
    a.cursor=split;owner.update(0);near((split-begin)/a.speed,windup/mult)
    if n~=3 then -- Third variant simulates one frame crossing both boundaries.
     owner.update(.01);near((hit-split)/a.speed,strike/mult)
     saved=owner.save();owner.load(saved) -- current-save during strike
    end
    clock=clock+(windup+strike)/mult;a.cursor=hit
    handlers[1](group,'hit');near((stop-hit)/a.speed,recovery/mult)
    handlers[1](group,'hit');near((stop-hit)/a.speed,recovery/mult)
    owner.update(.01);near((stop-hit)/a.speed,recovery/mult)
    saved=owner.save();owner.load(saved) -- loaded recovery does not reapply ratio
    handlers[1](group,'hit');near((stop-hit)/a.speed,recovery/mult)
    assert(owner.save().ownWitness==nil)
    a.groups={};a.controls.use=1;owner.update(.01)
    assert(a.controls.use==0,'ended or interrupted clip bypassed cooldown')
    assert(owner.save().cadencePhase==nil,'interrupted clip retained phase state')
    opts={speed=1};playHook(group,opts);assert(opts.skip)
    clock=clock+math.max(0,interval-(windup+strike)/mult)+.01
   end
   local attack=c.natural();c.env.equipmentRuntime.animalAttacks.normalizeNatural(attack)
   assert(attack.requiemNaturalAttackKind==nil and attack.damage.health==150)
  end
 end
end
-- A replacement without complete phase keys keeps the total pre-contact
-- timing, and a missing Hit never invents a phase or a gameplay contact.
do
 clock=0;handlers={};playHook=nil
 local c,ac=extend(scenario(),'kwama worker');local a=c.attacker
 a.groups={};a.controls={};a.ATTACK_TYPE={NoAttack=0}
 a.keys={['attack1: start']=10,['attack1: hit']=10.9}
 I.AI={getActivePackage=function()return {type='Combat',target=c.victim}end}
 local owner=ac.new(a,function()error('unexpected control')end);owner.update(.01)
 local opts={speed=.5};playHook('attack1',opts)
 near(.9/opts.speed,.45/.5);assert(owner.save().cadencePhase==nil)
 clock=2;a.keys['attack1: hit']=-1
 opts={speed=.8};playHook('attack1',opts);near(opts.speed,.8)
 assert(owner.save().cadencePhase==nil)
end
for _,id in ipairs({'alit','kagouti'}) do
 for _,mode in ipairs({'forward','back','side','standing','slow','walk','wrong-direction'}) do
  local c,owner,receiver=chargeSetup(mode,true,id,'attack1')
  c.attacker.groups={attack1=true}
  local opts={speed=.8}
  playHook('idle',opts);near(opts.speed,.8);assert(not opts.skip)
  for _,key in ipairs({'equip','unequip'}) do
   local stance={startKey=key..' start',stopKey=key..' stop',speed=1}
   playHook('attack1',stance);assert(not stance.skip and stance.speed==1)
  end
  playHook('attack3',opts);assert(opts.skip and opts.speed==.8)
  local sent=#c.events
  handlers[1]('attack3','start');assert(#c.events==sent,'unplayed neighboring clip published a START')
  local a=c.natural({type=I.Combat.ATTACK_TYPES.Chop})
  receiver.normalizeNatural(a)
  local charging=mode=='forward'
  assert(a.requiemNaturalAttackKind==(charging and 'runningPower' or 'normal'),mode)
  near(a.damage.health,charging and 225 or 150)
  if id=='kagouti' then near(c.pen(a).finalPen,charging and .15 or 0) end
  local nextHit=c.natural({type=I.Combat.ATTACK_TYPES.Chop})
  receiver.normalizeNatural(nextHit)
  assert(nextHit.requiemNaturalAttackKind=='normal','same charge receipt used twice')
 end
end
-- Cooldown is start-to-start on simulation time. A different group cannot
-- bypass it, and a load preserves only the unspent portion.
-- Real creature receipts enter the same normal/power/AP owner once.
for _,id in ipairs({'alit','kagouti'}) do
 for _,kind in ipairs({'normal','power','runningPower'}) do
  local c,owner,receiver=chargeSetup(kind=='runningPower' and 'forward' or 'standing',true,id,'attack1')
  local variant='normal1'
  if kind=='power' then
   clock=clock+3
   local opts={};playHook('attack3',opts);assert(not opts.skip)
   c.attacker.groups={attack3=true};handlers[1]('attack3','start')
   variant='normal3'
  end
  local packet={attacker=c.attacker,serial=1,time=clock,variant=variant,
   surfaceGap=id=='alit' and 48 or 64,hitPos=vec(0,60,20),nativeObserved=true}
  local calls=0
  local combat={ATTACK_SOURCE_TYPES=I.Combat.ATTACK_SOURCE_TYPES,onHit=function(a)
   calls=calls+1;assert(a.requiemOwnedCreature)
   c.attacker.groups={} -- Source animation ended between Hit and delivery.
   receiver.normalizeNatural(a);receiver.normalizeNatural(a)
   assert(a.requiemNaturalAttackKind==kind)
   near(a.damage.health,(id=='alit' and 65 or 90)*(kind=='normal' and 1 or 1.5))
   if id=='kagouti' then near(c.pen(a).finalPen,kind=='normal' and 0 or .15) end
  end}
  Actor.spells=function()return {} end
  local native={getSimulationTime=function()return clock end,getGMST=function()return 10 end,
   magic={EFFECT_TYPE={},SPELL_TYPE={}}}
  local contact=require('scripts.Requiem.predator_attack_contact')
  contact.load(c.victim,nil)
  assert(contact.receive(c.victim,packet,{Combat=combat},types,native,balance))
  assert(not contact.receive(c.victim,packet,{Combat=combat},types,native,balance) and calls==1)
 end
end
do
 local c,owner=chargeSetup('forward',false,'kagouti','attack1')
 clock=clock+4;c.attacker.groups={}
 I.RequiemStealthObserver={admitNativeAttack=function(_,opts)opts.skip=true;return false end}
 local opts={speed=1};playHook('attack3',opts)
 assert(opts.skip);near(owner.save().swingRemaining,0)
 I.RequiemStealthObserver=nil
 opts={speed=1};playHook('attack3',opts)
 assert(not opts.skip);near(opts.speed,.4)
end
do
 local c,owner=chargeSetup('standing',true,'alit','attack1')
 local recoveries={}
 I.RequiemStealthObserver={beginNativeRecovery=function(group,target,power,remaining)
  recoveries[#recoveries+1]={group=group,target=target,power=power,remaining=remaining}
 end}
 clock=clock+1
 local animal=c.attacker
 animal.keys={['attack1: stop']=12};animal.cursor=11.5;animal.speed=.8
 handlers[1]('attack2','hit');near(animal.speed,.8)
 handlers[1]('attack1','hit');near(animal.speed,.5/1.4)
 animal.speed=.2
 handlers[1]('attack1','hit');near(animal.speed,.2)
 assert(#recoveries==1 and recoveries[1].group=='attack1' and recoveries[1].target==c.victim
  and recoveries[1].power==false,'normal recovery missing or replayed')
 near(recoveries[1].remaining,1.4)
 animal.controls.use=animal.ATTACK_TYPE.Any
 owner.update(.1)
 assert(animal.controls.use==animal.ATTACK_TYPE.Any,'active recovery rewrote native controls')
 local saved=owner.save();near(saved.swingRemaining,1.4)
 owner.load(saved)
 handlers[1]('attack1','hit');assert(#recoveries==1,'load repeated recovery notification')
 I.RequiemStealthObserver=nil
 local controls,attack=c.attacker.controls,c.attacker.ATTACK_TYPE
 c.attacker.groups={}
 local combatAI=I.AI
 I.AI={getActivePackage=function()return {type='Wander'} end}
 local pose={speed=1};playHook('attack3',pose)
 assert(not pose.skip and pose.speed==1,'noncombat pose consumed combat recovery')
 controls.use=attack.Any;owner.update(.1)
 assert(controls.use==attack.Any,'recovery wrote input outside native combat')
 I.AI=combatAI
 controls.use=attack.Any;owner.update(.1)
 assert(controls.use==attack.NoAttack,'native attack input escaped during recovery after load')
 -- OpenMW marks the entire control snapshot dirty even on a same-value write.
 local writes=0
 local native={use=attack.NoAttack,movement=0,sideMovement=0,yawChange=0,pitchChange=0}
 c.attacker.controls=setmetatable({},{__index=native,__newindex=function(_,k,v)
  writes=writes+1;native[k]=v
 end})
 owner.update(.1);assert(writes==1,'idle interrupted recovery allowed a fresh native swish')
 c.attacker.groups={attack1=true}
 native.yawChange=.1;owner.update(.1)
 native.yawChange=0;native.movement=1;owner.update(.1)
 assert(writes==1,'recovery replayed stale turning or pursuit input')
 c.attacker.groups={}
 c.attacker.controls=controls
 local opts={};playHook('swimattack3',opts);assert(opts.skip)
 clock=clock+1.401
 controls.use=attack.Any;owner.update(.1)
 assert(controls.use==attack.Any,'recovery blocked the next eligible swing')
 opts={speed=.8};playHook('attack3',opts);assert(not opts.skip);near(opts.speed,.32)
 clock=clock+3.19
 controls.use=attack.Any;owner.update(.1)
 assert(controls.use==attack.NoAttack,'power recovery admitted a native swish')
 opts={};playHook('attack2',opts);assert(opts.skip)
 clock=clock+.02
 opts={speed=.8};playHook('attack2',opts);assert(not opts.skip);near(opts.speed,.8)
end
do
 local c,owner=chargeSetup('forward',true,'kagouti','attack1')
 local calls=0
 I.RequiemStealthObserver={beginNativeRecovery=function(group,target,power)
  assert(group=='attack1' and target==c.victim and power==true,'run-up lost heavy recovery')
  calls=calls+1
 end}
 handlers[1]('attack1','hit');handlers[1]('attack1','hit')
 assert(calls==1)
 I.RequiemStealthObserver=nil
end
-- A still-playing attack can yield its legs to native pursuit after contact.
-- Only the actual forward run earns momentum during that recovery tail.
for _,lowerBody in ipairs({'runforward','attack1'}) do
 local c,owner=chargeSetup('standing',true,'kagouti','attack1')
 c.victim.position=vec(0,1000,0)
 c.attacker.lowerBody=lowerBody;c.attacker.controls.run=true
 for n=1,25 do
  clock=clock+.1;c.attacker.position=vec(0,n*20,0)
  owner.update(.1)
 end
 c.attacker.groups={}
 local opts={speed=1};playHook('attack2',opts)
 assert(not opts.skip);near(opts.speed,lowerBody=='runforward' and .4 or 1)
end
-- A current save retains one earned contact, including whether it was spent.
local charger,attackerRuntime,targetRuntime=chargeSetup('forward',true,'kagouti','attack1')
charger.attacker.groups={attack1=true}
attackerRuntime.load(attackerRuntime.save());targetRuntime.load(targetRuntime.save())
local function strike(opts)
 local a=charger.natural(opts or {type=I.Combat.ATTACK_TYPES.Chop})
 targetRuntime.normalizeNatural(a)
 return a
end
assert(strike({type=I.Combat.ATTACK_TYPES.Chop,weapon=hammer}).requiemNaturalAttackKind==nil)
assert(strike({type=I.Combat.ATTACK_TYPES.Chop,successful=false}).requiemNaturalAttackKind==nil)
local charged=strike();assert(charged.requiemNaturalAttackKind=='runningPower')
targetRuntime.load(targetRuntime.save());assert(strike().requiemNaturalAttackKind=='normal')

s=chargeSetup('forward',true);s.contact(s.natural())
assert(s.api.pending()=='KNOCKDOWN' and s.ledger.isActive() and s.physicalWrites==1,
 'measured forward charge did not enter actual common Impact once')
for _,mode in ipairs({'standing','slow','side','back'})do
 local b,owner,receiver=chargeSetup(mode,true);b.contact(b.natural())
 assert(b.api.pending()~='KNOCKDOWN' and not b.ledger.isActive() and b.physicalWrites==1,
  mode..' boar manufactured running momentum')
 for _,e in ipairs(b.events)do if e.name=='RequiemAnimalAttackQuery'then owner.query(e.data)end end
 for _,e in ipairs(b.events)do if e.name=='RequiemAnimalAttackReply'then receiver.reply(e.data)end end
 assert(not b.ledger.isActive())
end
-- Lost early witness: one post-hit proof can add control only. It never
-- replays HP loss, and cannot upgrade a reaction already made immune.
local b,owner,receiver=chargeSetup('forward',false);b.contact(b.natural())
assert(not b.ledger.isActive() and b.physicalWrites==1)
local query
for _,e in ipairs(b.events)do if e.name=='RequiemAnimalAttackQuery'then query=e.data end end
assert(query);owner.query(query)
local reply
for _,e in ipairs(b.events)do if e.name=='RequiemAnimalAttackReply'then reply=e.data end end
assert(reply)
local health=b.victim.health.current
-- Pending exact claims and the attacker's witness survive current save/load.
local rs,os=receiver.save(),owner.save();receiver.load(rs);owner.load(os)
receiver.reply(reply);assert(b.ledger.isActive());near(b.victim.health.current,health)
receiver.reply(reply);assert(b.physicalWrites==1);near(b.victim.health.current,health)
-- A newer nonrunning native START supersedes an older running proof, including
-- a reply already sent for an earlier successful contact but delivered late.
b,owner,receiver=chargeSetup('forward',false);b.contact(b.natural())
for _,e in ipairs(b.events)do if e.name=='RequiemAnimalAttackQuery'then query=e.data end end
owner.query(query)
local oldReply
for _,e in ipairs(b.events)do if e.name=='RequiemAnimalAttackReply'then oldReply=e.data end end
assert(oldReply)
clock=clock+balance.actorTraits.combat.running.maxSampleGap+.01
owner.update(.1);handlers[1]('attack3','start')
local newerStart
for _,e in ipairs(b.events)do if e.name=='RequiemAnimalAttackWitness'then newerStart=e.data end end
assert(newerStart and newerStart.running==false and newerStart.serial>oldReply.serial)
receiver.receiveWitness(newerStart)
health=b.victim.health.current
receiver.reply(oldReply);receiver.reply(oldReply)
assert(not b.ledger.isActive() and b.physicalWrites==1)
near(b.victim.health.current,health)
local retained=receiver.save().observed[tostring(b.attacker.id)]
assert(retained and retained.serial==newerStart.serial and retained.running==false,
 'late reply overwrote a newer nonrunning animation receipt')
for _,reason in ipairs({'immune','expired','wrongattacker','wrongtarget','dead','inactive'})do
 b,owner,receiver=chargeSetup('forward',false);b.contact(b.natural())
 for _,e in ipairs(b.events)do if e.name=='RequiemAnimalAttackQuery'then query=e.data end end
 owner.query(query)
 for _,e in ipairs(b.events)do if e.name=='RequiemAnimalAttackReply'then reply=e.data end end
 if reason=='immune'then b.api.hit=1;b.api.backfire({target=b.attacker})
 elseif reason=='expired'then clock=clock+balance.actorTraits.combat.running.witnessTtl+.01
 elseif reason=='wrongattacker'then reply.attacker={}
 elseif reason=='wrongtarget'then reply.victim=b.attacker
 elseif reason=='dead'then b.victim.health.current=0
 elseif reason=='inactive'then receiver.reset()end
 local previous=b.api.save().customKnockdownTimer
 receiver.reply(reply)
 near(b.api.save().customKnockdownTimer,previous)
end
assert(source:find('RequiemAnimalAttackWitness=equipmentRuntime.animalAttacks.receiveWitness',1,true))
assert(source:find('RequiemAnimalAttackQuery=equipmentRuntime.animalAttacks.query',1,true))
assert(source:find('RequiemAnimalAttackReply=equipmentRuntime.animalAttacks.reply',1,true))
assert(source:find('equipmentRuntime.animalAttacks.update(dt)',1,true))
assert(source:find('interface.isRequiemCreatureAttackReady = equipmentRuntime.animalAttacks.isNativeAttackReady',1,true))
assert(not read('scripts/Requiem/animal_combat.lua'):find('nearby',1,true),'animal contacts acquired a world scan')
-- One stop frame before the native wind-up retains only the configured short
-- momentum witness. A later standing attack supersedes that unused receipt.
b,owner,receiver=chargeSetup('forward',false)
clock=clock+.1;owner.update(.1);handlers[1]('attack3','start')
local latest
for _,e in ipairs(b.events)do if e.name=='RequiemAnimalAttackWitness'then latest=e.data end end
assert(latest and latest.running==true,'one attack-start stop frame erased qualified momentum')
receiver.receiveWitness(latest)
clock=clock+balance.actorTraits.combat.running.maxSampleGap+.01
owner.update(.1);handlers[1]('attack3','start')
for _,e in ipairs(b.events)do if e.name=='RequiemAnimalAttackWitness'then latest=e.data end end
assert(latest.running==false,'standing extended the running window')
receiver.receiveWitness(latest);b.contact(b.natural())
assert(not b.ledger.isActive(),'a new standing attack borrowed an earlier running receipt')
-- All other actor idle updates are a constant-time cached identity return.
s=extend(scenario(),'rat')
local reads=0;local oldActor,oldDead=Actor.objectIsInstance,Actor.isDead
Actor.objectIsInstance=function(...)reads=reads+1;return oldActor(...)end
Actor.isDead=function(...)reads=reads+1;return oldDead(...)end
for _=1,120 do s.env.equipmentRuntime.animalAttacks.update(.016)end
Actor.objectIsInstance,Actor.isDead=oldActor,oldDead
assert(reads==0,'ordinary actor idle frames repeatedly read native actor state')
report('PASS actual animal Combat: fixed natural AP/cap and unchanged hound fallback, native-group Power/head permissions and shared Impact gates, successful post-Armor single poison/fire contact for Player/NPC/Creature, source exclusions; boar measured forward motion+START witness/post-hit proof, one physical write, replay/expiry/target/control/current-save gates. Native gameplay UNTESTED.')
]=],'@tools/test_animal_combat.lua'))
setfenv(run,setmetatable({read=read},{__index=_G}));run()
