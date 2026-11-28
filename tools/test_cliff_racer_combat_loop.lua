-- Full observer -> finite response -> tactic -> runner -> animation Hit chain.
-- Real FOV, native-shaped pinned windup and independent collision spheres are
-- model boundaries; this does not claim native flight/terrain acceptance.
local report = print
local model = dofile('tools/test_cliff_racer_observer.lua')
local v, rot = model.vector, model.rotation
local function fixture(distance, actorRadius, victimRadius, speed)
    local f = model.fixture(distance)
    f.realFov = true
    f.nativePin = true
    f.flightSpeed = speed or 1135 -- Current native-like flight; no balance write.
    f.actorCollisionRadius = actorRadius or 70
    f.playerCollisionRadius = victimRadius or 20
    f.bodyOffset = 0
    f.animationStartKey = 6.733333588
    f.animationHitKey = 7.533333302
    f.animationStopKey = 8.933333397
    f.playerStance = 0 -- This scenario tests an unarmed, non-attacking target.
    f.npc.position = v(10000, 10000, 0)
    f.playerVelocity = v(0, 0, 0)
    f.profile()
    return f
end
local function upvalue(fn, key)
    for index = 1, 100 do
        local name, value = debug.getupvalue(fn, index)
        if name == key then return value end
        if not name then break end
    end
    error('missing real flight-state evidence: ' .. key)
end
local function copy(p) return v(p.x, p.y, p.z) end
local function angle(p, center) return math.atan2(p.y - center.y, p.x - center.x) end
local function wrapped(value) return (value + math.pi) % (2 * math.pi) - math.pi end
local function radius(p, center) return math.sqrt((p.x - center.x)^2 + (p.y - center.y)^2) end
local function describe(f)
    return string.format('time=%.2f phase=%s mode=%s plays=%d contacts=%d range=%.1f',
        f.now, f.flight.state().phase, f.helper.state().mode, #f.plays, #f.packets,
        (f.actor.position - f.player.position):length())
end
local function step(f, frames)
    for _ = 1, frames or 1 do
        local previousPosition = copy(f.actor.position)
        f.step(1, .02, true)
        local phase = f.flight.state().phase
        if phase == 'clearance' then
            local goal = f.flight.state().goal
            local center = assert(upvalue(f.flight.update, 'clearanceCenter'))
            if not f.clearanceEpisode then
                assert((center - upvalue(f.flight.update, 'point')):length() < 1e-6,
                    'flight arc did not originate from the actually observed copied point')
                f.clearanceEpisode = {position = copy(f.actor.position), center = copy(center), time = f.now,
                    initialRadius = radius(f.actor.position, center), maximumRadius = radius(f.actor.position, center),
                    angularTravel = 0, path = 0, movingFrames = 0, frames = 0, still = 0, maximumStill = 0}
            end
            local episode, rules = f.clearanceEpisode, f.balance.creatures.cliffRacers.flightTactics
            assert((center - episode.center):length() < 1e-6, 'flight arc followed a new target position')
            assert(math.abs(radius(goal, center) - rules.clearanceRadius) < 1e-6
                and math.abs(goal.z - center.z - rules.clearanceHeight) < 1e-6,
                'flight waypoint left the configured ring around its copied center')
            local lead = wrapped(angle(goal, center) - angle(previousPosition, center))
            assert(math.abs(math.abs(lead) - math.rad(rules.clearanceStepDegrees)) < 1e-6,
                'flight waypoint stopped advancing from actual angular travel')
            local moved = (f.actor.position - previousPosition):length()
            episode.path = episode.path + moved
            episode.frames = episode.frames + 1
            episode.movingFrames = episode.movingFrames + (moved > .01 and 1 or 0)
            episode.still = moved > .01 and 0 or episode.still + .02
            episode.maximumStill = math.max(episode.maximumStill, episode.still)
            episode.maximumRadius = math.max(episode.maximumRadius, radius(f.actor.position, center))
            episode.angularTravel = episode.angularTravel + wrapped(angle(f.actor.position, center) - angle(previousPosition, center))
        elseif f.clearanceEpisode then
            local episode = f.clearanceEpisode
            f.clearanceEpisodes = f.clearanceEpisodes or {}
            episode.seconds = f.now - episode.time
            f.clearanceEpisodes[#f.clearanceEpisodes + 1] = episode
            f.clearanceEpisode = nil
        end
        local control = f.actor.controls
        if f.helper.isOwned() then
            assert(control.sideMovement == 0 and control.movement >= 0 and control.movement <= 1
                and control.use == f.actor.ATTACK_TYPE.NoAttack, 'invalid combat controls | ' .. describe(f))
        end
        if f.helper.state().mode == 'combat' then
            assert(phase ~= 'circle' and phase ~= 'align' and phase ~= 'telegraph'
                and phase ~= 'dive' and phase ~= 'pursuit' and phase ~= 'exit',
                'admitted combat returned to pre-combat watch or discarded staging | ' .. describe(f))
        end
        for _, packet in ipairs(f.packets) do
            assert(packet.rayOrigin and packet.hitPos
                and (packet.hitPos - packet.rayOrigin):length() <= f.balance.creatures.cliffRacers.attacks.reach + 1e-6,
                'contact bypassed the strict physical ray')
        end
    end
end
local function untilCondition(f, condition, seconds, explanation)
    for _ = 1, math.ceil(seconds / .02) do
        step(f)
        if condition() then return end
    end
    error(explanation .. ' | ' .. describe(f) .. '\n' .. table.concat(f.logs, '\n'))
end
local function pendingAttack(f)
    local status = f.attacks.status()
    return status.active and not status.hit and (status.secondsToHit or 0) > .2
end
local function assertContactCadence(f, minimum, firstDeadline, gapLimit)
    assert(#f.packets >= minimum, 'combat activity stalled | ' .. describe(f))
    assert(f.packets[1].time <= firstDeadline, 'first physical contact arrived too late | ' .. describe(f))
    for index = 2, #f.packets do
        assert(f.packets[index].time - f.packets[index - 1].time <= gapLimit,
            'contact cadence contains an excessive pause | ' .. describe(f))
        assert(f.packets[index].serial > f.packets[index - 1].serial,
            'the same swing produced repeated contacts')
    end
end
local function assertNativePlayback(f, moving)
    local def = f.balance.creatures.cliffRacers.attacks.swoop
    local clipWindup = f.animationHitKey - f.animationStartKey
    local expected = def.speed
    if moving then
        assert(type(def.movingWindupSeconds) == 'number' and def.movingWindupSeconds > 0)
        expected = math.max(expected, clipWindup / def.movingWindupSeconds)
    else assert(def.speed == 2.2, 'stationary full-clip playback changed') end
    assert(#f.plays > 0)
    for _, play in ipairs(f.plays) do
        local options = play.options
        assert(play.group == 'attack2' and math.abs(options.speed - expected) < 1e-6,
            'attack playback does not match its native-key/config timing | ' .. describe(f))
        assert(options.blendMask == require('openmw.animation').BLEND_MASK.All
            and options.startKey == 'start' and options.stopKey == 'stop',
            'attack left its native full-body/full-clip route')
        assert((options.startPoint == nil or options.startPoint == 0)
            and (options.startpoint == nil or options.startpoint == 0),
            'pursuit timing skipped poses before the native Hit')
    end
end
local function reportCadence(f, label)
    local longest = 0
    for index = 2, #f.packets do
        longest = math.max(longest, f.packets[index].time - f.packets[index - 1].time)
    end
    report(string.format('Cliff Racer combat loop metrics: %s contacts=%d first=%.2fs maxGap=%.2fs plays=%d pinnedFrames=%d',
        label, #f.packets, f.packets[1].time, longest, #f.plays, f.windupPins or 0))
end
local function assertPhysicalClearance(f, label)
    local episodes = f.clearanceEpisodes or {}
    assert(#episodes > 0, 'contact cadence never completed a body-clearance leg')
    local minimumRadius, minimumAngle, minimumPath = math.huge, math.huge, math.huge
    for _, episode in ipairs(episodes) do
        local rules = f.balance.creatures.cliffRacers.flightTactics
        assert(math.abs(episode.seconds - rules.clearanceSeconds) <= .041,
            'flight arc reset its deadline or waited to finish a full circle')
        assert(episode.maximumRadius - episode.initialRadius > 250 and episode.path > 400,
            'wide flight arc collapsed to a small sidestep or in-place turn | ' .. describe(f))
        assert(math.abs(episode.angularTravel) > math.rad(15),
            'flyer expanded radially without flying around its copied center')
        assert(episode.movingFrames / episode.frames > .5 and episode.maximumStill < .7,
            'flight arc contains a long hover instead of continuous movement')
        minimumRadius = math.min(minimumRadius, episode.maximumRadius)
        minimumAngle = math.min(minimumAngle, math.deg(math.abs(episode.angularTravel)))
        minimumPath = math.min(minimumPath, episode.path)
    end
    report(string.format('Cliff Racer physical arc metrics: %s completed=%d minMaxRadius=%.2f minAngle=%.2fdeg minPath=%.2f',
        label, #episodes, minimumRadius, minimumAngle, minimumPath))
end

-- Different independent collision/ray radii must both permit repeated close
-- contacts. No radius is borrowed from Reach or fixed to a combined120 body.
for _, dimensions in ipairs({{70, 20}, {90, 35}}) do
    local f = fixture(650, dimensions[1], dimensions[2])
    step(f, 600) -- Twelve seconds, including initial detection and descent.
    assertContactCadence(f, 3, 6, 5)
    assertNativePlayback(f, false)
    reportCadence(f, 'stationary bodies' .. dimensions[1] .. '+' .. dimensions[2])
    assertPhysicalClearance(f, 'stationary bodies' .. dimensions[1] .. '+' .. dimensions[2])
    assert((f.windupPins or 0) > 0, 'contact test omitted the native-shaped full-body pin')
    assert(f.helper.state().mode == 'combat' and f.helper.isOwned() and not f.actor.aiEnabled)
    assert(#f.paths == 0 and f.groundQueries == 0)
    assert(f.phases.approach and f.phases.attack and f.phases.clearance)

    -- A real turn can put the player behind the flyer's FOV. Retain the finite
    -- combat episode, face only the last seen point and reacquire promptly.
    untilCondition(f, function() return f.flight.state().phase == 'approach' end,
        f.balance.creatures.cliffRacers.flightTactics.clearanceSeconds + 1,
        'the selected arc did not release its approach by the deadline')
    local contacts, rejected = #f.packets, f.rearSightRejects or 0
    local delta = f.player.position - f.actor.position
    f.actor.rotation = rot(math.atan2(delta.x, delta.y) + math.pi, 0)
    untilCondition(f, function() return (f.rearSightRejects or 0) > rejected end, .4,
        'actual observer FOV did not reject the rear-facing target')
    untilCondition(f, function() return #f.packets > contacts end, 4,
        'brief self-caused FOV loss stranded an admitted stationary fight')
end
report('Cliff Racer combat loop: PASS (actual observer FOV, independent body/ray radii, stationary native full-body 2.2 playback, bounded contact cadence and rear-facing reacquisition)')

-- The1135/300 centered-body stress reproduces a pre-existing planning limit:
-- the exact old frozen45/140/160 controller also gives only one Hit at6.56s in
-- 12s. Extending to15.5s still gives one under the new arc. Do not manufacture
-- a second contact by weakening physics, enlarging the leash or changing speed.
local retreat = fixture(250, 70, 20)
retreat.actor.position = v(0, 0, 100)
retreat.playerVelocity = v(0, 300, 0)
step(retreat, 775) -- Player finishes at4900 inside the unchanged5000-unit leash.
assert(#retreat.packets >= 1 and retreat.packets[1].time < 8,
    'native-like stress lost its initial legitimate physical contact')
assertNativePlayback(retreat, true)
reportCadence(retreat, 'KNOWN planning stress retreat300 flyer1135 bodies70+20')
assertPhysicalClearance(retreat, 'KNOWN planning stress retreat300 flyer1135 bodies70+20')
assert(retreat.helper.state().mode == 'combat' and retreat.helper.isOwned())
assert(retreat.player.position:length() < retreat.balance.creatures.cliffRacers.profiles.normal.disengageDistance,
    'retreat test accidentally crossed the finite territorial leash')
assert((retreat.windupPins or 0) > 0 and retreat.phases.approach and retreat.phases.attack)

local slower = fixture(250, 70, 20, 450)
slower.actor.position = v(0, 0, 100)
slower.playerVelocity = v(0, 120, 0)
step(slower, 600)
assertContactCadence(slower, 2, 6, 9)
assertNativePlayback(slower, true)
reportCadence(slower, 'retreat120 flyer450 bodies70+20')
assertPhysicalClearance(slower, 'retreat120 flyer450 bodies70+20')
assert(slower.helper.state().mode == 'combat' and slower.helper.isOwned())

local narrowMargin = fixture(250, 70, 20, 450)
narrowMargin.actor.position = v(0, 0, 100)
narrowMargin.playerVelocity = v(0, 300, 0)
step(narrowMargin, 600)
assert(#narrowMargin.packets >= 1 and narrowMargin.packets[1].time <= 6,
    'small closing margin prevented the initial physical contact')
assertNativePlayback(narrowMargin, true)
assertPhysicalClearance(narrowMargin, 'retreat300 flyer450 stress bodies70+20')
assert(narrowMargin.helper.state().mode == 'combat' and narrowMargin.helper.isOwned()
    and (narrowMargin.actor.position - v(0, 0, 100)):length() > 1000,
    'weak-margin pursuit stopped following its finite authorized episode')
assert(narrowMargin.player.position:length()
    < narrowMargin.balance.creatures.cliffRacers.profiles.normal.disengageDistance,
    'small-margin stress escaped the finite test territory')
reportCadence(narrowMargin, 'retreat300 flyer450 stress bodies70+20')
report('Cliff Racer combat loop: PASS (stationary1135 and retreat450/120 repeat physical contacts; known1135/300 planning and weak450/300 margins are explicit bounded stress cases)')

-- A wide leg may finish around its already authorized center after sight loss.
-- Fresh hidden coordinates cannot move that center, reset the2.30s deadline or
-- authorize another attack; the parent still expires its finite attention.
local hiddenArc = fixture(300, 70, 20)
untilCondition(hiddenArc, function() return hiddenArc.flight.state().phase == 'clearance' end, 6,
    'no authorized wide arc before the hidden-center test')
local authorizedCenter = copy(hiddenArc.clearanceEpisode.center)
local hiddenPlays, hiddenContacts = #hiddenArc.plays, #hiddenArc.packets
hiddenArc.los = false
hiddenArc.player.position = hiddenArc.player.position + v(1800, -600, 0)
hiddenArc.playerVelocity = v(200, 0, 0)
untilCondition(hiddenArc, function() return #(hiddenArc.clearanceEpisodes or {}) == 1 end,
    hiddenArc.balance.creatures.cliffRacers.flightTactics.clearanceSeconds + .1,
    'hidden movement reset the authorized arc deadline')
assert((hiddenArc.clearanceEpisodes[1].center - authorizedCenter):length() < 1e-6)
assertPhysicalClearance(hiddenArc, 'hidden relocation around authorized center')
step(hiddenArc, 35)
local hiddenStop = copy(hiddenArc.actor.position)
step(hiddenArc, 50)
assert(#hiddenArc.plays == hiddenPlays and #hiddenArc.packets == hiddenContacts
    and (hiddenArc.actor.position - hiddenStop):length() < 1e-6,
    'hidden relocation created another attack or unbounded copied movement')
step(hiddenArc, 300)
assert(hiddenArc.helper.state().mode == 'idle' and not hiddenArc.helper.isOwned()
    and hiddenArc.actor.aiEnabled and not hiddenArc.combatTarget(),
    'wide hidden arc escaped the existing finite lost-evidence lease')
report('Cliff Racer combat loop: PASS (hidden relocation cannot retarget the authorized wide arc, extend its deadline, authorize damage or bypass finite attention expiry)')

-- Loss is observed early enough in the windup to revoke its pending contact.
-- A quiet hidden relocation cannot become a new homing destination or attack.
local lost = fixture(300, 70, 20)
untilCondition(lost, function() return pendingAttack(lost) end, 6, 'no pending attack before sight-loss test')
local contacts = #lost.packets
lost.los = false
lost.player.position = lost.player.position + v(1000, 0, 0)
lost.playerVelocity = v(300, 0, 0)
step(lost, 30)
assert(not lost.combatTarget() and not lost.attacks.isActive(), 'lost sight retained native tracking or pending attack')
assert(lost.helper.state().mode == 'combat', 'short sight loss discarded the admitted finite episode')
local plays, stoppedPosition = #lost.plays, lost.actor.position
step(lost, 100)
assert(#lost.packets == contacts and #lost.plays == plays, 'unseen relocation authorized a contact or fresh attack')
assert((lost.actor.position - stoppedPosition):length() <= 1e-6,
    'last-point reacquisition kept travelling after its finite copied leg')
assert(lost.actor.controls.movement == 0 and lost.helper.isOwned(),
    'hidden reacquisition handed control back to native Combat')
report('Cliff Racer combat loop: PASS (early real sight loss cancels pending contact and bounds copied movement before stationary last-point reacquisition)')

-- Loading the current implementation aborts only transient combat work. Old
-- animation keys cannot emit another packet, and fresh sight may start again.
local loaded = fixture(300, 70, 20)
untilCondition(loaded, function() return pendingAttack(loaded) end, 6, 'no pending attack before load test')
contacts = #loaded.packets
local saved, serial = loaded.observer.engineHandlers.onSave(), loaded.attacks.save().serial
loaded.observer.engineHandlers.onLoad(saved)
assert(not loaded.helper.isOwned() and loaded.actor.aiEnabled and not loaded.combatTarget()
    and not loaded.attacks.isActive() and not loaded.playing.attack2,
    'current load resumed old control, target tracking or attack animation')
loaded.key('attack2', 'hit')
step(loaded, 20)
assert(#loaded.packets == contacts, 'an old native Hit key replayed a saved contact')
loaded.profile()
untilCondition(loaded, function() return #loaded.packets > contacts end, 6,
    'fresh current profile could not resume the close combat loop')
assert(loaded.packets[#loaded.packets].serial > serial, 'new contact reused a pre-load attack serial')
report('Cliff Racer combat loop: PASS (current observer save/load aborts transient work, suppresses old keys and resumes only from fresh perception)')
