-- Guard beside a distant victim, using the production witness and AI handlers.
local vector = {}
local function vec(x, y, z) return setmetatable({x = x, y = y or 0, z = z or 0}, vector) end
vector.__index = vector
function vector.__add(a, b) return vec(a.x + b.x, a.y + b.y, a.z + b.z) end
function vector.__sub(a, b) return vec(a.x - b.x, a.y - b.y, a.z - b.z) end
function vector:length() return math.sqrt(self.x^2 + self.y^2 + self.z^2) end
local function cell(id, exterior)
    return {id = id, isExterior = exterior, isInSameSpace = function(c, actor)
        return c == actor.cell or (c.isExterior and actor.cell.isExterior)
    end}
end
local west, east, house = cell('west', true), cell('east', true), cell('house', false)
local function actor(id, kind, pos, space)
    local a = {id = id, kind = kind, enabled = true, valid = true, mobile = true,
        active = true, class = 'guard', alarm = 100, cell = space, position = vec(pos)}
    function a:isValid() return self.valid end
    function a:getBoundingBox()
        return {center = self.position + vec(0, 0, 80), halfSize = vec(20, 20, 80)}
    end
    return a
end
local player = actor('p', 'player', 0, west)
local victim = actor('v', 'npc', 5000, east)
local guard = actor('g', 'npc', 3000, west)
local types = {
    Player = {objectIsInstance = function(a) return a.kind == 'player' end,
        getCrimeLevel = function(a) return a.bounty end},
    NPC = {objectIsInstance = function(a) return a.kind == 'npc' or a.kind == 'player' end,
        record = function(a) return {class = a.class} end},
    Actor = {canMove = function(a) return a.mobile end, isDead = function(a) return a.dead end,
        isInActorsProcessingRange = function(a) return a.active end,
        stats = {ai = {alarm = function(a) return {base = a.alarm} end}}},
}
local blocked, ray, response, rangeFactor, controlled, fleeing = false, nil, nil, 1, false, false
local routine = {type = 'Wander'}
local packages = {routine}
local starts = 0
local ai = {
    isFleeing = function() return fleeing end,
    forEachPackage = function(fn) for _, package in ipairs(packages) do fn(package) end end,
    startPackage = function(package)
        assert(package.type == 'Pursue' and package.target == player and package.cancelOther == false)
        starts = starts + 1
        table.insert(packages, 1, package)
    end,
}
package.loaded['openmw.types'] = types
package.loaded['openmw.util'] = {vector3 = vec}
package.loaded['openmw.self'] = {object = guard, id = guard.id}
package.loaded['openmw.interfaces'] = {AI = ai, RequiemStealthObserver = {
    getAwarenessSnapshot = function() return {visualRangeMultiplier = rangeFactor, controlled = controlled} end,
}}
package.loaded['openmw.core'] = {
    getGMST = function(name) assert(name == 'fAlarmRadius') return 2000 end,
    sendGlobalEvent = function(name, data)
        assert(name == 'RequiemRangedCrimeWitness')
        response = data
    end,
}
package.loaded['openmw.nearby'] = {
    COLLISION_TYPE = {World = 1, Door = 2, HeightMap = 4},
    castRay = function(from, point, options)
        assert(options.collisionType == 7)
        ray = {from = from, point = point}
        return {hit = blocked}
    end,
}
local owner = require('scripts.Requiem.ranged_crime_guard')
local hit = vec(4999, 3, 95)
local function candidate() return owner.candidate(guard, player, victim, hit) end
assert(candidate() and ray.point == hit and ray.from.x == guard.position.x)
assert(owner.candidate(guard, player, victim) and ray.point.z == 80, 'missing native point uses victim center')
blocked = true
assert(not candidate(), 'solid geometry blocks witnessing at the victim')
blocked = false
guard.position = vec(2999)
assert(not candidate(), 'guard outside victim radius')
guard.position, victim.position = vec(2000), vec(3500)
assert(not candidate(), 'the native shooter radius includes its exact boundary')
guard.position, victim.position = vec(3000), vec(5000)
for key, value in pairs({mobile = false, active = false, enabled = false, valid = false,
        dead = true, kind = 'creature', class = 'scout', alarm = 99, cell = house, id = victim.id}) do
    local previous = guard[key]
    guard[key] = value
    assert(not candidate(), key)
    guard[key] = previous
end
guard.class = 'Ordinator Guard'
assert(candidate())
player.cell = house
assert(not candidate(), 'player and incident must share space')
player.cell = west

local incident = {sourceId = 'crossbow:1', player = player, victim = victim}
local function witness(expected)
    response = nil
    owner.check(incident)
    assert(response and response.sourceId == incident.sourceId and response.player == player
        and response.victim == victim and response.guard == guard and response.candidate == expected)
end
victim.dead = true -- death can precede the guard's local reply
witness(true)
controlled = true
witness(false)
controlled, fleeing = false, true
witness(false)
fleeing, rangeFactor = false, 0
witness(false)
rangeFactor = 0.2
witness(false)
rangeFactor = 1
for _, package in ipairs({{type = 'Follow', target = player}, {type = 'Follow', target = victim},
        {type = 'Follow'}, {type = 'Combat', target = victim}, {type = 'Pursue', target = victim}}) do
    packages = {package, routine}
    witness(false)
end
packages = {{type = 'Combat', target = player}, routine}
witness(true)
player.bounty = 40
owner.react(incident)
assert(starts == 0)
packages, player.bounty = {routine}, 0
owner.react(incident)
assert(starts == 0, 'a paid/absent bounty cannot start pursuit')
player.bounty, guard.mobile = 40, false
owner.react(incident)
assert(starts == 0, 'incapacitated after giving evidence')
guard.mobile = true
owner.react(incident)
owner.react(incident)
assert(starts == 1 and packages[2] == routine, 'one native Pursue, preserving original AI')
print('PASS: victim-area guard geometry, local witness exclusions and one bounty-gated Pursue')
