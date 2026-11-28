-- Exercise the victim-local contact and final difficulty hooks with native-shaped
-- ranged payloads. HitAction is deferred, so the snapshot must see the old bounty.
local file = assert(io.open('scripts/Requiem/combat.lua'))
local source = file:read('*a')
file:close()
local contact = assert(source:match("(I%.Combat%.addOnHitHandler%(function%(attack%)\n    if self%.type == NPC and attack%.successful.-\nend%))"))
local difficulty = assert(source:match('(interface%.adjustDamageForDifficulty = function%(attack, defendant%).-\nend)'))
local install = assert(loadstring('return function(I, self, NPC, interface, baseCombat, equipmentRuntime)\n'
    .. contact .. '\n' .. difficulty .. '\nend'))()

local vmt = {}
local function point(x, y, z)
    return setmetatable({x=x, y=y, z=z}, vmt)
end
vmt.__sub = function(a,b) return point(a.x-b.x, a.y-b.y, a.z-b.z) end
vmt.__index = {length=function(p) return math.sqrt(p.x^2+p.y^2+p.z^2) end}
local player = {id='p', position=point(0,0,0), bounty=150, isValid=function() return true end}
local victim = {id='v', position=point(3200,0,0), hp=40, fight=30, disposition=50}
local guard = {id='g', position=point(3220,5,0)}
local NPC = {objectIsInstance=function(actor) return actor and actor.npc end,
    getDisposition=function(actor,p) assert(p==player); return actor.disposition end,
    isWerewolf=function(actor) return actor.wolf == true end}
victim.object, victim.type, victim.npc = victim, NPC, true
victim.cell = {isInSameSpace=function(_,p) return p == player and not player.away end}
local types = {
    NPC=NPC, Player={objectIsInstance=function(p) return p==player end,
        getCrimeLevel=function(p) return p.bounty end},
    Weapon={TYPE={MarksmanBow='bow', MarksmanCrossbow='crossbow', Arrow='arrow', Bolt='bolt'},
        objectIsInstance=function(w) return w.weapon == true end,
        record=function(w) return type(w)=='string' and {type=w} or w end},
    Actor={isDead=function(a) return a.dead == true end, stats={
        dynamic={health=function(a) return {current=a.hp} end},
        ai={fight=function(a) return {modified=a.fight} end}},
        activeEffects=function(a) return {getEffect=function(_,id) return {magnitude=a[id] or 0} end} end},
}
local time, events, logs = 0, {}, {}
local gmsts = {iFightDistanceBase=20,fFightDistanceMultiplier=.005,fFightDispMult=1}
local core = {getSimulationTime=function() return time end, getGMST=function(k) return gmsts[k] end,
    magic={EFFECT_TYPE={Vampirism='vampire', Invisibility='invisible'}},
    sendGlobalEvent=function(name,data) events[#events+1]={name=name,data=data} end}
local ready, sneaking, unseen = true, false, false
local contactHandler
local packages = {Combat={}, Pursue={}}
local I = {Combat={ATTACK_SOURCE_TYPES={Ranged='ranged', Melee='melee', Magic='magic'},
        addOnHitHandler=function(fn) contactHandler=fn end},
    AI={getTargets=function(k) return packages[k] end, getActiveTarget=function(k) return packages[k][1] end},
    RequiemStealthObserver={getAwarenessSnapshot=function()
        return {playerProfileReady=ready,playerProfile={sneaking=sneaking},invisibilityActive=unseen}
    end}}
package.loaded['openmw.core'] = core
package.loaded['openmw.types'] = types
package.loaded['openmw.self'] = victim
package.loaded['openmw.interfaces'] = I
package.loaded['openmw.nearby'] = {actors={player,guard,victim}}
package.loaded['scripts.Requiem.debug_log'] = {print=function(line) logs[#logs+1]=line end}
local hitPoint = point(3199,5,12)
local guardVisible, nativeAssault, nativeMurder = true, false, false
package.loaded['scripts.Requiem.ranged_crime_guard'] = {candidate=function(g,p,v,impact)
    assert(p==player and v==victim and impact==hitPoint)
    return guardVisible and g==guard
end}
package.loaded['scripts.Requiem.ranged_crime_reporters'] = {assess=function(actors,p,v)
    assert(#actors==3 and p==player and v==victim)
    return nativeAssault,nativeMurder
end}
local bridge = require('scripts.Requiem.ranged_crime_hit')
local interface = {}
local runtime = {}
local scale = 1
install(I, victim, NPC, interface, {adjustDamageForDifficulty=function(hit)
    if hit.damage then hit.damage.health = (hit.damage.health or 0)*scale end
end}, runtime)
local function shot(launcher, ammo)
    return {successful=true, sourceType='ranged', type=0, strength=1, attacker=player,
        weapon={weapon=true,type=launcher or 'crossbow'}, ammo=ammo or 'bolt',
        hitPos=hitPoint, damage={health=42}}
end
local function hit(data)
    contactHandler(data)
    interface.adjustDamageForDifficulty(data)
end
local function silent(data)
    local before = #events
    hit(data)
    assert(#events==before, 'unexpected ' .. tostring((events[#events] or {}).name) .. ' at ' .. tostring(time)
        .. ' from line ' .. debug.getinfo(2).currentline)
end

scale = .5
local first = shot()
interface.adjustDamageForDifficulty(first)
assert(#events==0, 'standalone damage calculation cannot report a crime')
first.damage.health=42
hit(first)
assert(#events==1 and events[1].name=='RequiemRangedCrimeImpact')
local e = events[1].data
assert(e.eligible and not e.fightingPlayer and e.bountyBefore==150 and e.healthBefore==40
    and e.damage==21 and e.serial==1 and e.guards[1]==guard and #e.guards==1)
assert(e.playerPosition==player.position and e.victimPosition==victim.position and not e.ambiguousDeath)
player.bounty=190
interface.adjustDamageForDifficulty(first)
assert(#events==1 and e.bountyBefore==150, 'same table is consumed once')
scale=1
time=1
guardVisible=false
nativeAssault=true
hit(shot('bow','arrow'))
assert(#events==2 and #events[2].data.guards==0 and events[2].data.eligible
    and events[2].data.nativeReporterPossible and not events[2].data.nativeMurderReporterPossible)
local saved=bridge.save()
assert(saved.serial==2 and saved.tracking.player==player and not saved.tracking.engaged)
assert(bridge.load(saved) and bridge.update(.016), 'pre-HitAction quiet opening survives current load')
time=2
guardVisible=true
packages.Combat={player}
hit(shot())
assert(#events==3 and events[3].data.serial==saved.serial+1 and events[3].data.fightingPlayer
    and not events[3].data.eligible and events[3].data.damage==42)
assert(runtime.rangedCrime==bridge and bridge.update(.016) and bridge.save().tracking.engaged)
assert(bridge.load(bridge.save()), 'already retaliating victim can continue after current load')

time=3
packages.Combat={guard}
assert(not bridge.update(.016), 'actual Combat(player) loss ends the original incident')
assert(events[#events].name=='RequiemRangedCrimeEnded' and events[#events].data.serial==3)
packages.Combat={player}; silent(shot()) -- new defensive fight lacks an innocent opening
packages.Combat={guard}; silent(shot()); packages.Combat={}
packages.Pursue={player}; silent(shot()); packages.Pursue={}
victim.dead=true; silent(shot()); victim.dead=false
victim.vampire=1; silent(shot()); victim.vampire=nil
victim.wolf=true; silent(shot()); victim.wolf=nil
player.wolf=true; silent(shot()); player.wolf=nil
player.away=true; silent(shot()); player.away=nil
ready=false; silent(shot()); ready=true
sneaking=true; silent(shot()); sneaking=false
unseen=true; silent(shot()); unseen=false
player.invisible=1; silent(shot()); player.invisible=nil
victim.fight=100; silent(shot()); victim.fight=30
victim.fight,victim.disposition=60,0; silent(shot()); victim.fight,victim.disposition=30,50
silent(shot('bow','bolt')); silent(shot('thrown','arrow'))
local zero=shot(); zero.damage.health=0; silent(zero)
local miss=shot(); miss.successful=false; silent(miss)
local melee=shot(); melee.sourceType='melee'; silent(melee)
local spell=shot(); spell.sourceType='magic'; silent(spell)
local other=shot(); other.attacker=guard; silent(other)

time=4
hit(shot())
hit(other)
assert(events[#events].name=='RequiemRangedCrimeConflict' and events[#events].data.victim==victim
    and events[#events].data.at==4, 'later competing damage cancels this batch for murder attribution')
local n=#events
hit(other)
assert(#events==n, 'one ambiguity notice per victim batch')
time=5
silent(other)
hit(shot())
assert(events[#events].data.ambiguousDeath, 'earlier competing damage also disqualifies the batch')
time=6
hit(shot())
assert(not events[#events].data.ambiguousDeath, 'independent later shots regain normal attribution')
assert(bridge.update(.016), 'unretaliated opening is initially valid')
time=time+require('scripts.Requiem.balance_config').combat.rangedCrime.encounterQuietSeconds
assert(not bridge.update(.016) and events[#events].name=='RequiemRangedCrimeEnded', 'quiet non-retaliating NPC expires')
time=time+1
hit(shot())
assert(runtime.rangedCrime==bridge)
bridge.close() -- existing onInactive hook
assert(not bridge.save().tracking and not bridge.update(.016))
time=time+1
packages.Combat={player}; silent(shot()); packages.Combat={}
time=time+1
hit(shot())
packages.Combat={player}; assert(bridge.update(.016))
packages.Combat={}
local before=#events
hit(shot())
assert(#events==before+2 and events[before+1].name=='RequiemRangedCrimeEnded'
    and events[before+2].name=='RequiemRangedCrimeImpact', 'new peaceful hit sees prior combat loss before next poll')
time=time+.016
assert(bridge.update(.016) and bridge.save().tracking.settledPeaceful)
packages.Combat={player}
before=#events
hit(shot())
assert(#events==before+1 and events[#events].name=='RequiemRangedCrimeEnded',
    'new independent combat after native non-retaliation cannot inherit the prior opening')
assert(#logs==0, logs[1])
print('PASS: actual contact/final-damage integration, native-shaped crossbow and bow, prior bounty, guard evidence, lawful exemptions, current save serial and competing-death batches')
