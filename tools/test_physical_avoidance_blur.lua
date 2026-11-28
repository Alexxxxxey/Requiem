-- Exercise the real passive resolver, shared Combat callback and poison
-- observation/authority. Native pre-Lua on-strike effects are outside this model.
local report, random = print, math.random
local Player, NPC, Creature = {}, {}, {}
local cfg = {enabled=true,maxChance=.75,sanctuary={enabled=false},
    blur={enabled=true,effectId='requiem_blur',chancePerMagnitude=.01,
        stackGroup='illusion-blur',stackMode='max'}}
local sources, dodging, roll, rolls = {}, false, .99, 0
local effectsMissing, getterMissing, getterFailure, effectReads = false, false, false, {}
local attacker = {type=NPC,actor=true,isValid=function()return true end}
local target = {type=Player,actor=true,magnitudes={},object={}}
local I = {Combat={ATTACK_SOURCE_TYPES={Melee='melee',Ranged='ranged',Magic='magic',Unspecified='unspecified'},
    addOnHitHandler=function() error('poison must not register an independent callback') end},
    RequiemPerks={physicalAvoidanceSources=function() return sources end},
    RequiemMovement={isDodgeInvulnerable=function() return dodging end}}
local Actor = {EQUIPMENT_SLOT={},objectIsInstance=function(a) return a and a.actor==true end}
Actor.activeEffects=function(a)
    if effectsMissing then return nil end
    local effects={modify=function() error('avoidance must never write native effects') end}
    if not getterMissing then
        effects.getEffect=function(_,id)
            if getterFailure then error('effect unavailable') end
            effectReads[#effectReads+1]=id
            local value=a.magnitudes[id]
            return value~=nil and {magnitude=value} or nil
        end
    end
    return effects
end
Actor.getEquipment=function() error('Blur must not depend on armor') end
local events, payloads, dispatch, globalPoison = {}, {}
local core={magic={EFFECT_TYPE={Sanctuary='sanctuary'}},l10n=function()return function(k)return k end end,
    sendGlobalEvent=function(name,data)
        events[#events+1]={name=name,data=data}
        if dispatch then assert(name=='RequiemPoisonHit');globalPoison(data) end
    end}
package.loaded['openmw.interfaces']=I
package.loaded['openmw.types']={Actor=Actor,Player=Player,NPC=NPC,Creature=Creature}
package.loaded['openmw.core']=core
package.loaded['openmw.self']=target
package.loaded['openmw.storage']={}
package.loaded['openmw.ui']={}
package.loaded['scripts.Requiem.balance_config']={combat={avoidance=cfg}}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
-- This poison/avoidance fixture has no enchanted weapon records. The bow
-- integration model exercises the real source reader and paid delivery.
package.loaded['scripts.Requiem.bow_enchantments']={source=function()return nil end,meleeSource=function()return nil end}
package.loaded['scripts.Requiem.physical_avoidance']=nil
local avoidance=require('scripts.Requiem.physical_avoidance')
local function near(a,b)assert(math.abs(a-b)<1e-9,tostring(a)..' ~= '..tostring(b))end
local function attack(kind,successful)
    return {sourceType=kind or 'melee',successful=successful~=false,attacker=attacker,
        weapon={isValid=function()return true end},ammo='shot',damage={health=30,fatigue=12,magicka=3}}
end
local function fresh(magnitude,evasion)
    cfg.enabled=true;cfg.maxChance=.75;cfg.blur.enabled=true;cfg.sanctuary.enabled=false
    target.type=Player;target.armored=false;target.magnitudes={requiem_blur=magnitude}
    sources=evasion and {{id='evasion',chance=evasion,stackGroup='evasion',stackMode='additive'}} or {}
    dodging=false;roll=.99;rolls=0
    effectsMissing=false;getterMissing=false;getterFailure=false;effectReads={}
    events={};payloads={};dispatch=false
end
math.random=function()rolls=rolls+1;return roll end

fresh(nil)
near(avoidance.getBreakdown(target,attack()).chance,0)
local hit=attack();avoidance.apply(target,hit)
assert(hit.successful and hit.damage.health==30 and rolls==0)
fresh(nil,.1);near(avoidance.getBreakdown(target,attack()).chance,.1)
fresh(20);near(avoidance.getBreakdown(target,attack()).chance,.2)
fresh(40);near(avoidance.getBreakdown(target,attack('ranged')).chance,.4)
fresh(20,.1);near(avoidance.getBreakdown(target,attack()).chance,.28)
fresh(40,.5);near(avoidance.getBreakdown(target,attack()).chance,.7)
fresh(90,.5)
local capped=avoidance.getBreakdown(target,attack())
near(capped.chance,.75);near(capped.uncappedChance,.95)
fresh(20)
sources={{id='same-family',chance=.15,stackGroup='illusion-blur',stackMode='max'}}
local grouped=avoidance.getBreakdown(target,attack())
near(grouped.chance,.2);assert(#grouped.groups['illusion-blur'].sources==2)
report('PASS: no-effect baseline,20/40%,Evasion multiplicative28/70%,75cap and strongest family composition')

for _,kind in ipairs({Player,NPC,Creature})do
    for _,armored in ipairs({false,true})do
        fresh(20);target.type=kind;target.armored=armored
        for _,sourceType in ipairs({'melee','ranged'})do
            near(avoidance.getBreakdown(target,attack(sourceType)).chance,.2)
        end
    end
end
fresh(20);roll=.199999
hit=attack();avoidance.apply(target,hit)
assert(rolls==1 and hit.successful==false)
assert(hit.damage.health==0 and hit.damage.fatigue==0 and hit.damage.magicka==0)
fresh(20);roll=.2
hit=attack('ranged');avoidance.apply(target,hit)
assert(rolls==1 and hit.successful and hit.damage.health==30 and hit.damage.fatigue==12)
fresh(40,.5);roll=.69
hit=attack();avoidance.apply(target,hit);assert(rolls==1 and not hit.successful)
fresh(20);roll=0
hit=attack();hit.weapon=nil;avoidance.apply(target,hit)
assert(rolls==1 and not hit.successful and hit.damage.health==0)
report('PASS: Player/NPC/Creature, armor independence, exact threshold, one combined roll and all resources canceled')

fresh(40)
for _,kind in ipairs({'magic','unspecified'})do
    hit=attack(kind);avoidance.apply(target,hit)
    assert(hit.successful and hit.damage.health==30 and rolls==0)
    near(avoidance.getBreakdown(target,hit).chance,0)
end
hit=attack('melee',false);avoidance.apply(target,hit);assert(rolls==0 and hit.damage.health==30)
fresh(40);effectsMissing=true;near(avoidance.getBreakdown(target,attack()).chance,0)
fresh(40)
local activeEffects=Actor.activeEffects;Actor.activeEffects=nil
near(avoidance.getBreakdown(target,attack()).chance,0);Actor.activeEffects=activeEffects
fresh(40);getterMissing=true;near(avoidance.getBreakdown(target,attack()).chance,0)
fresh(40);getterFailure=true;near(avoidance.getBreakdown(target,attack()).chance,0)
fresh(20)
local perks=I.RequiemPerks;I.RequiemPerks=nil
near(avoidance.getBreakdown(target,attack()).chance,.2);I.RequiemPerks=perks
fresh(40);cfg.blur.enabled=false;near(avoidance.getBreakdown(target,attack()).chance,0)
fresh(40);cfg.enabled=false;hit=attack();avoidance.apply(target,hit);assert(hit.successful and rolls==0)
for _,value in ipairs({-1,0/0,math.huge,-math.huge})do
    fresh(40);target.magnitudes.requiem_blur=value
    near(avoidance.getBreakdown(target,attack()).chance,0)
end
fresh(40)
local savedMagnitude=target.magnitudes.requiem_blur
target.magnitudes.requiem_blur=nil;near(avoidance.getBreakdown(target,attack()).chance,0)
target.magnitudes.requiem_blur=savedMagnitude;near(avoidance.getBreakdown(target,attack()).chance,.4)
assert(target.magnitudes.requiem_blur==40 and rolls==0)
fresh(40,.5);dodging=true;hit=attack();avoidance.apply(target,hit)
assert(not hit.successful and hit.damage.health==0 and rolls==0)
report('PASS: Magic/failed/no-contact exclusions, absent APIs, disabled config, saved aggregate and deterministic Dodge')

-- Run the actual adapter and extract the production callbacks, avoiding the
-- unrelated thousands of lines in Combat's armor/normalization setup.
package.loaded['scripts.Requiem.weapon_poison_rules']=nil
local poisonRules=require('scripts.Requiem.weapon_poison_rules')
local localPoison=dofile('scripts/Requiem/weapon_poison_actor.lua')
assert(localPoison.interfaceName=='RequiemWeaponPoisonHit')
I.RequiemWeaponPoisonHit=assert(localPoison.interface)
local function read(path)local f=assert(io.open(path));local text=f:read('*a');f:close();return text end
local combatSource=read('scripts/Requiem/combat.lua')
local start=assert(combatSource:find("I.Combat.addOnHitHandler(function(attack)\n    if not attack.requiemAvoidanceResolved then",1,true))
local finish=assert(combatSource:find('\nend)',start,true))
local handlerSource=combatSource:sub(start,finish+4)
local captured
local captureI={Combat={addOnHitHandler=function(fn)captured=fn end}}
setmetatable(captureI,{__index=I})
local compiled=assert(loadstring(handlerSource));setfenv(compiled,setmetatable({I=captureI,self=target},{__index=_G}));compiled()
assert(captured)
local authoritySource=assert(read('scripts/Requiem/weapon_poison_global.lua'):match(
    '(local function onHit%(data%).-\nend)\nlocal function onAck'))
local coat={charges=2,procId='melee-poison'}
local shots={}
local authorityEnvironment={rules=poisonRules,valid=function(o)return o~=nil end,
    reservations={},key=function(o)return tostring(o)end,projectiles=shots,
    world={getSimulationTime=function()return 0 end},
    coatFor=function()return coat,'coat' end,
    clearEmpty=function()end,flush=function()end}
local authority=assert(loadstring(authoritySource..'\nreturn onHit'))
setfenv(authority,setmetatable(authorityEnvironment,{__index=_G}));globalPoison=authority()
target.object.sendEvent=function(_,name,data)
    assert(name=='RequiemWeaponPoisonPayload');payloads[#payloads+1]=data
end

fresh(20);dispatch=true;coat.charges=2;roll=0
hit=attack();captured(hit)
assert(not hit.successful and rolls==1 and #events==0 and #payloads==0 and coat.charges==2)
fresh(20);dispatch=true;coat.charges=2;roll=.9
hit=attack();captured(hit)
assert(hit.successful and rolls==1 and #events==1 and #payloads==1 and coat.charges==1)
assert(payloads[1].procId=='melee-poison')
fresh(20);dispatch=true;coat.charges=2;roll=.9
shots.shot={actor=attacker,procId='ranged-poison',expires=1}
captured(attack('ranged'))
assert(rolls==1 and #events==1 and #payloads==1 and coat.charges==2 and shots.shot==nil)
assert(payloads[1].procId=='ranged-poison')
fresh(20);dispatch=true
shots.shot={actor=attacker,procId='ranged-poison',expires=1};roll=0
captured(attack('ranged'))
assert(rolls==1 and #events==0 and #payloads==0 and shots.shot~=nil)
fresh(40);dispatch=true
captured(attack('melee',false));captured(attack('magic'))
assert(rolls==0 and #events==0 and #payloads==0)
I.RequiemWeaponPoisonHit=nil
fresh(20);roll=0;hit=attack();captured(hit)
assert(not hit.successful and rolls==1 and #events==0)
math.random=random;print=report
report('PASS: actual Combat→poison observer→authority order; avoided melee preserves charge, ranged miss delivers no payload, surviving hits send once; missing interface is safe')
