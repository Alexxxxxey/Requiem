-- Real victim-local Avoidance and its Combat callback. Blind is attacker-owned;
-- native pre-Lua on-strike side effects are outside this model.
local report, random = print, math.random
local balance = require('scripts.Requiem.balance_config')
local cfg = balance.combat.avoidance
assert(cfg.blind.enabled and cfg.blind.effectId == balance.illusion.blindPenalty.effectId)
local Player, NPC, Creature = {}, {}, {}
local function actor(kind)
    return {type=kind,actor=true,valid=true,dead=false,magnitudes={},
        isValid=function(self)return self.valid end}
end
local attacker, victim = actor(NPC), actor(Player)
local sources, dodging, roll, rolls, reads, observed = {}, false, .99, 0, {}, {}
local I = {Combat={ATTACK_SOURCE_TYPES={Melee='melee',Ranged='ranged',Magic='magic',Unspecified='unspecified'}},
    RequiemPerks={physicalAvoidanceSources=function()return sources end},
    RequiemMovement={isDodgeInvulnerable=function()return dodging end},
    RequiemWeaponPoisonHit={observeHit=function(hit)
        observed[#observed+1]={successful=hit.successful,health=hit.damage.health}
    end}}
local Actor = {objectIsInstance=function(a)return a.actor==true end,
    isDead=function(a)return a.dead==true end,
    activeEffects=function(a)
        if a.effectFailure then error('unavailable active effects') end
        if a.effectsMissing then return nil end
        return {getEffect=function(_,id)
            reads[#reads+1]={actor=a,id=id}
            assert(id~='blind','native Blind must not enter the weapon miss formula')
            return a.magnitudes[id]~=nil and {magnitude=a.magnitudes[id]} or nil
        end,modify=function()error('read-only resolver')end}
    end}
package.loaded['openmw.interfaces']=I
package.loaded['openmw.types']={Actor=Actor,Player=Player,NPC=NPC,Creature=Creature}
package.loaded['openmw.core']={magic={EFFECT_TYPE={Sanctuary='sanctuary'}},sound={
    isSoundPlaying=function()return false end,stopSound3d=function()end}}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
package.loaded['scripts.Requiem.physical_avoidance']=nil
-- This unenchanted admission fixture has no weapon records. Paid/deferred
-- contact behavior is exercised by test_owned_melee_enchant_transaction.
package.loaded['scripts.Requiem.bow_enchantments_actor']={observeHit=function()end}
local avoidance=require('scripts.Requiem.physical_avoidance')
local function near(a,b)assert(math.abs(a-b)<1e-9,tostring(a)..' ~= '..tostring(b))end
local function hit(kind)
    return {sourceType=kind or 'melee',successful=true,attacker=attacker,
        damage={health=30,fatigue=12,magicka=3}}
end
local function reset(power,blur,evasion)
    attacker=actor(NPC);victim=actor(Player)
    attacker.magnitudes[cfg.blind.effectId]=power
    victim.magnitudes[cfg.blur.effectId]=blur
    sources=evasion and {{id='evasion',chance=evasion,stackGroup='evasion',stackMode='max'}} or {}
    dodging=false;roll=.99;rolls=0;reads={};observed={}
end
math.random=function()rolls=rolls+1;return roll end

reset(20);near(avoidance.getBreakdown(victim,hit()).chance,.2)
reset(40);near(avoidance.getBreakdown(victim,hit('ranged')).chance,.4)
reset(20,20,.5)
local combined=avoidance.getBreakdown(victim,hit())
near(combined.chance,.68);assert(#combined.sources==3)
reset(40,40,.5);near(avoidance.getBreakdown(victim,hit()).chance,.75)
near(avoidance.getBreakdown(victim,hit()).uncappedChance,.82)
reset(20)
sources={{id='same-group',chance=.1,stackGroup='illusion-blind',stackMode='max'}}
near(avoidance.getBreakdown(victim,hit()).chance,.2)
for _,targetKind in ipairs({Player,NPC,Creature})do
    for _,attackerKind in ipairs({Player,NPC,Creature})do
        reset(20);victim.type=targetKind;attacker.type=attackerKind
        for _,kind in ipairs({'melee','ranged'})do near(avoidance.getBreakdown(victim,hit(kind)).chance,.2)end
    end
end
reset(nil);victim.magnitudes[cfg.blind.effectId]=40
near(avoidance.getBreakdown(victim,hit()).chance,0)
near(avoidance.getBreakdown(victim,nil).chance,0)
reset(40,20);near(avoidance.getBreakdown(victim,nil).chance,.2)
for _,read in ipairs(reads)do assert(read.id~=cfg.blind.effectId,'UI metadata must not read victim Blind')end
report('PASS: attacker20/40, Blur/perks share multiplicative68%/75cap, strongest group, all actor types and victim/UI isolation')

-- Invalid/dead/missing attackers and nonfinite aggregate magnitudes cannot
-- grant Avoidance or consume RNG. The real resolver never mutates the effect.
for _,bad in ipairs({'invalid','dead','not-actor','faulty','missing-effects'})do
    reset(40)
    if bad=='invalid' then attacker.valid=false
    elseif bad=='dead' then attacker.dead=true
    elseif bad=='not-actor' then attacker.actor=false
    elseif bad=='faulty' then attacker.effectFailure=true
    else attacker.effectsMissing=true end
    near(avoidance.getBreakdown(victim,hit()).chance,0)
end
reset(40);local h=hit();h.attacker=nil;near(avoidance.getBreakdown(victim,h).chance,0)
h.attacker={};near(avoidance.getBreakdown(victim,h).chance,0)
for _,power in ipairs({-1,0/0,math.huge,-math.huge})do
    reset(power);h=hit();avoidance.apply(victim,h);assert(h.successful and rolls==0)
end
reset(40);cfg.blind.enabled=false;near(avoidance.getBreakdown(victim,hit()).chance,0);cfg.blind.enabled=true
reset(20);roll=.199999;h=hit();avoidance.apply(victim,h)
assert(rolls==1 and not h.successful and h.damage.health==0 and h.damage.fatigue==0 and h.damage.magicka==0)
reset(20);roll=.2;h=hit('ranged');avoidance.apply(victim,h);assert(rolls==1 and h.successful and h.damage.health==30)
reset(40);dodging=true;h=hit();avoidance.apply(victim,h);assert(rolls==0 and not h.successful)
assert(attacker.magnitudes[cfg.blind.effectId]==40)
report('PASS: invalid/dead/absent/nonfinite attacker guards, exact threshold, one RNG, read-only aggregate and deterministic Dodge')

-- Invoke the existing production Combat callback: poison sees the result of
-- that same single roll. No independently registered miss or poison pipeline.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local source=read('scripts/Requiem/combat.lua')
local first=assert(source:find("I.Combat.addOnHitHandler(function(attack)\n    if not attack.requiemAvoidanceResolved then",1,true))
local last=assert(source:find('\nend)',first,true))
local callback
I.Combat.addOnHitHandler=function(fn)callback=fn end
local function bind()
    local chunk=assert(loadstring(source:sub(first,last+4)))
    setfenv(chunk,setmetatable({I=I,self=victim},{__index=_G}));chunk();assert(callback)
end
reset(20,20,.5);bind();roll=.67;h=hit();callback(h)
assert(rolls==1 and not h.successful and #observed==1 and not observed[1].successful and observed[1].health==0)
reset(20,20,.5);bind();roll=.68;h=hit('ranged');callback(h)
assert(rolls==1 and h.successful and #observed==1 and observed[1].health==30)
reset(40);bind();h=hit('magic');callback(h)
assert(rolls==0 and h.successful and h.damage.health==30)
near(avoidance.getBreakdown(victim,h).chance,0)
h=hit('unspecified');callback(h);assert(rolls==0 and h.successful)
h=hit();h.successful=false;callback(h);assert(rolls==0)
-- The actual elemental transport dispatches only Magic, including its
-- attributed hostility contact and lethal hit; Blind never cancels either.
local transport=require('scripts.Requiem.elemental_hit_delivery')
I.Combat.onHit=callback
local delivered=transport.apply(I.Combat,attacker,25,4,3,victim,false,'fire')
assert(rolls==0 and delivered.successful and delivered.damage.health==25)
delivered=transport.apply(I.Combat,attacker,25,0,0,victim,true,'sun')
assert(rolls==0 and delivered.successful and delivered.attacker==attacker and delivered.damage.health==25)
math.random=random;print=report
report('PASS: actual Combat callback observes one shared miss before poison; Magic/elemental/sun/failed contacts remain untouched')
