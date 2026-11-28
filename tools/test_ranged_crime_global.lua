-- Native-shaped actor/bounty snapshots at the registered Marksman GLOBAL entry.
-- Guard replies are queued like real actor events, after the native hit batch.
local vector = {}
local function vec(x, y, z) return setmetatable({x = x, y = y or 0, z = z or 0}, vector) end
vector.__index = vector
function vector.__sub(a, b) return vec(a.x-b.x, a.y-b.y, a.z-b.z) end
function vector:length() return math.sqrt(self.x^2 + self.y^2 + self.z^2) end
local function fixture()
    local f = {actors = {}, writes = {}, requests = {}, reactions = {}, now = 1, knownWolf = 0}
    local cell = {isInSameSpace = function() return true end}
    function f:add(id, pos, alarm)
        local actor = {id = id, recordId = id, position = pos, cell = cell, enabled = true,
            alarm = alarm or 0, health = 83, maxHealth = 83, dead = false}
        function actor:isValid() return self.valid ~= false end
        function actor:sendEvent(event, data)
            local queue = event == 'RequiemRangedCrimeGuardCheck' and f.requests
                or event == 'RequiemRangedCrimeGuardReact' and f.reactions
            assert(queue, 'unexpected event ' .. event)
            queue[#queue + 1] = {guard = self, data = data}
        end
        self.actors[#self.actors + 1] = actor
        return actor
    end
    f.player = f:add('player', vec(0), 0)
    f.player.health, f.player.bounty = 90, 0
    f.victim = f:add('dralas', vec(3200), 0)
    f.guards = {f:add('guardA', vec(3150), 100), f:add('guardB', vec(3350), 100)}
    local types = {
        Player = {
            objectIsInstance = function(a) return a == f.player end,
            getCrimeLevel = function(a) assert(a == f.player) return a.bounty end,
            setCrimeLevel = function(a, v)
                assert(a == f.player)
                f.writes[#f.writes + 1] = v
                a.bounty = v
                if f.setterThrows then error('simulated partial write') end
            end,
        },
        NPC = {objectIsInstance = function(a) return a and not a.creature end},
        Actor = {isDead = function(a) return a.dead end,
            isInActorsProcessingRange = function(a) return a.active ~= false end,
            stats = {ai = {alarm = function(a)
                if a.alarm == nil then error('native alarm unavailable') end
                return {base = a.alarm}
            end}, dynamic = {health = function(a) return {current = a.health} end}}},
    }
    package.loaded['openmw.types'] = types
    local gmst = {fAlarmRadius = 2000, iCrimeAttack = 40, iCrimeKilling = 1000}
    package.loaded['openmw.core'] = {getGMST = function(k) return assert(gmst[k]) end,
        getSimulationTime = function() return f.now end, isWorldPaused = function() return f.paused end}
    package.loaded['openmw.world'] = {players = {f.player}, activeActors = f.actors,
        mwscript = {getGlobalVariables = function(p)
            assert(p == f.player)
            return {pcknownwerewolf = f.knownWolf}
        end}}
    for _, name in ipairs({'ranged_crime_global', 'ranged_crime_reporters', 'marksman_perk_bridge_global', 'crime_consequences'}) do
        package.loaded['scripts.Requiem.' .. name] = nil
    end
    f.host = require('scripts.Requiem.marksman_perk_bridge_global')
    function f:hit(victim, serial, overrides, nativeHealthAfterBatch)
        victim = victim or self.victim
        local d = {victim = victim, player = self.player, serial = serial, at = self.now,
            playerPosition = self.player.position, victimPosition = victim.position,
            eligible = serial == 1, fightingPlayer = serial > 1,
            bountyBefore = self.player.bounty, healthBefore = victim.health, damage = 30,
            nativeReporterPossible = false, nativeMurderReporterPossible = false, guards = self.guards}
        for k, v in pairs(overrides or {}) do d[k] = v end
        -- Only the modeled native action changes health. The crime supplement
        -- observes its final state and must never change either actor's health.
        victim.health = nativeHealthAfterBatch or math.max(0, d.healthBefore - d.damage)
        victim.dead = victim.health < 1
        self.host.eventHandlers.RequiemRangedCrimeImpact(d)
        return d
    end
    function f:reply(row, candidate, alternateGuard)
        local d = row.data
        self.host.eventHandlers.RequiemRangedCrimeWitness({sourceId = d.sourceId,
            guard = alternateGuard or row.guard, victim = d.victim, player = self.player,
            candidate = candidate})
    end
    function f:settle()
        for _, row in ipairs(self.requests) do self:reply(row, true) end
        self.requests = {}
        self.host.engineHandlers.onUpdate(0.01)
        self.now = self.now + 1
    end
    function f:load()
        local s = self.host.engineHandlers.onSave()
        self.host.engineHandlers.onNewGame()
        self.host.engineHandlers.onLoad(s)
    end
    function f:expect(bounty, writes)
        assert(self.player.bounty == bounty, 'expected bounty ' .. bounty .. ', got ' .. self.player.bounty)
        assert(#self.writes == writes, 'unexpected bounty write count ' .. #self.writes)
        assert(self.player.health == 90, 'crime reporting must not simulate damage')
    end
    return f
end

local f = fixture()
f:hit(nil, 1)
assert(#f.requests == 2)
local repeated = f.requests[1]
f:reply(repeated, true)
f:settle()
f:expect(40, 1)
assert(#f.reactions == 2, 'all guards at the victim respond to one reported assault')
f:hit(nil, 2)
f:settle()
f:expect(40, 1)
local fatal = f:hit(nil, 3)
f:load() -- pending lethal incident, before guard responses
f:settle()
f:expect(1040, 2)
assert(f.victim.health == 0)
f:reply(repeated, true)
f.host.eventHandlers.RequiemRangedCrimeImpact(fatal)
f:load()
f:settle()
f:expect(1040, 2)

f = fixture()
f:hit(nil, 1, {damage = 83})
f:settle()
f:expect(1040, 1)
f = fixture()
f.victim.alarm = 100 -- the distant victim alone may already have reported assault
f:hit(nil, 1, {damage = 83, nativeReporterPossible = true})
f:settle()
f:expect(1000, 1)
f = fixture()
f.victim.alarm = 100
f.player.bounty = 40
f:hit(nil, 1, {damage = 83, nativeReporterPossible = true, bountyBefore = 0})
f:settle()
f:expect(1040, 1) -- dying far guard supplied the native +40, solely add missing murder

f = fixture()
-- Both local hits saw the same native HP before HitActions. GLOBAL sees death.
f:hit(nil, 1, {healthBefore = 83, damage = 44}, 0)
f:hit(nil, 2, {healthBefore = 83, damage = 44, eligible = true, fightingPlayer = false}, 0)
f:settle()
assert(f.player.bounty == 1040 and f.player.health == 90 and #f.writes <= 2)

f = fixture()
-- An NPC which never retaliates may remain legally peaceful after every bolt.
f:hit(nil, 1, {damage = 1})
f:settle()
f:hit(nil, 2, {damage = 1, eligible = true, fightingPlayer = false})
f:settle()
f:expect(40, 1)
f.now = f.now + require('scripts.Requiem.balance_config').combat.rangedCrime.encounterQuietSeconds
f:hit(nil, 3, {damage = 1, eligible = true, fightingPlayer = false})
f:settle()
f:expect(80, 2)

for _, condition in ipairs({'existing-combat', 'concealed-no-candidates', 'known-werewolf',
        'negative-reply', 'timeout', 'missing-native-data'}) do
    f = fixture()
    if condition == 'known-werewolf' then f.knownWolf = 1 end
    if condition == 'missing-native-data' then f:add('unknown', vec(10), 100).alarm = nil end
    local data = {}
    if condition == 'existing-combat' then data.eligible, data.fightingPlayer = false, true end
    if condition == 'concealed-no-candidates' then data.guards = {} end
    f:hit(nil, 1, data)
    for _, row in ipairs(f.requests) do
        if condition ~= 'timeout' then f:reply(row, condition ~= 'negative-reply') end
    end
    f.host.engineHandlers.onUpdate(2)
    f:expect(0, 0)
    assert(#f.reactions == 0, condition)
end

f = fixture()
f.player.bounty = 40 -- native already reported this assault between local capture and GLOBAL
f:hit(nil, 1, {bountyBefore = 0})
f:settle()
f:expect(40, 0)
assert(#f.reactions == 2)
f:hit(nil, 2)
f:settle()
f:expect(40, 0)

f = fixture()
f:add('possible-native-witness', vec(0, 1200, 1600), 100) -- exact 3-D radius boundary
f:hit(nil, 1, {damage = 90})
f:settle()
f:expect(0, 0) -- ambiguous native eligibility counts even if bounty stayed constant

f = fixture()
f.player.bounty = 80
f:hit(nil, 1, {damage = 83})
f.player.bounty = 0 -- intervening payment must not be undone by later replies
f:settle()
f:expect(0, 0)
assert(#f.reactions == 0)

f = fixture()
f:hit(nil, 1)
f.player.bounty = 40 -- a change after impact but before testimony
f:settle()
f:expect(40, 0)
assert(#f.reactions == 2)
f:hit(nil, 2)
f:settle()
f:expect(40, 0) -- a later bolt must not retry uncertainty and charge a second assault

f = fixture()
f:hit(nil, 1)
f:reply(f.requests[1], true)
f:load()
f.host.engineHandlers.onUpdate(2)
f:expect(40, 1)
assert(#f.reactions == 1 and f.reactions[1].guard == f.guards[1])
f:reply(f.requests[2], true)
f.host.engineHandlers.onUpdate(2)
f:expect(40, 1)

f = fixture()
local other = f:add('kunthar', vec(3262), 0)
f:hit(nil, 1, {damage = 100})
f:hit(other, 1, {damage = 100})
f:settle()
f:expect(2080, 2)

f = fixture()
f:hit(nil, 1)
f:reply(f.requests[1], false)
f:reply(f.requests[1], true) -- one guard cannot upgrade an already final decision
f:reply(f.requests[2], true, f:add('late-arrival', vec(3100), 100))
f.paused = true
f.host.engineHandlers.onUpdate(3)
f.paused = false
f.host.engineHandlers.onUpdate(2)
f:expect(0, 0)

f = fixture()
f.setterThrows = true
local injury = f:hit(nil, 1)
f:settle()
f.host.eventHandlers.RequiemRangedCrimeImpact(injury)
f:load()
f:settle()
f:expect(40, 1)

for _, order in ipairs({'before', 'after'}) do
    f = fixture()
    f:hit(nil, 1, {damage = 90, ambiguousDeath = order == 'before'})
    if order == 'after' then
        f.host.eventHandlers.RequiemRangedCrimeConflict({victim = f.victim, at = f.now})
    end
    f:settle()
    f:expect(40, 1)
end

f = fixture()
f:hit(nil, 1, {damage = 1})
f.host.eventHandlers.RequiemRangedCrimeEnded({victim = f.victim, serial = 1})
f:settle()
f:expect(40, 1) -- a captured witness can still report that completed encounter
f:hit(nil, 2, {damage = 100, eligible = false, fightingPlayer = true})
assert(#f.requests == 0, 'later unrelated combat has no legal opening')
f:settle()
f:expect(40, 1)

f = fixture()
f:hit(nil, 1, {damage = 1})
f:settle()
f.host.eventHandlers.RequiemRangedCrimeEnded({victim = f.victim, serial = 1})
f:hit(nil, 2, {damage = 1, eligible = true, fightingPlayer = false})
f.host.eventHandlers.RequiemRangedCrimeEnded({victim = f.victim, serial = 1})
f:settle()
f:expect(80, 2)
f:hit(nil, 3, {damage = 100})
f:settle()
f:expect(1080, 3) -- stale end did not close the second episode
print('PASS: registered ranged crime owner, native bounds, two guards/victims, assault/murder, save/load and conflicting damage')
