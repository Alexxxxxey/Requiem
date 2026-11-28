local registry = require('scripts.Requiem.perk_registry')

local function copy(value)
    if type(value) ~= 'table' then return value end
    local out = {}
    for key, item in pairs(value) do out[key] = copy(item) end
    return out
end

local function fixture(points)
    local state = { points = points or 10, owned = {}, effects = {} }
    local counts, calls = {}, {}
    local api = registry.new({
        isOwned = function(id) return state.owned[id] ~= nil end,
        capture = function() return copy(state) end,
        restore = function(saved) state = copy(saved) end,
    })
    local function add(id, requirements, extra)
        local definition = {
            id = id, requirements = requirements or {}, cost = 0,
            localizedName = function() return 'Name ' .. id end,
            localizedDescription = function() return 'Description ' .. id end,
            category = { mod = 'Requiem', type = 'Skills', group = 'Test' },
            treeId = 'test',
            graph = { x = .2, y = .4 },
            onAdd = function()
                counts[id] = (counts[id] or 0) + 1
                state.points = state.points - 1
                state.owned[id], state.effects[id] = 'requiem', true
                calls[#calls + 1] = 'add:' .. id
            end,
            onRemove = function()
                state.points = state.points + 1
                state.owned[id], state.effects[id] = nil, nil
                calls[#calls + 1] = 'remove:' .. id
            end,
        }
        for key, value in pairs(extra or {}) do definition[key] = value end
        definition.requirements[#definition.requirements + 1] = {
            id = 'points', check = function() return state.owned[id] ~= nil or state.points > 0 end,
        }
        api.registerPerk(definition)
        return definition
    end
    return { api = api, add = add, state = function() return state end, counts = counts, calls = calls }
end

local f = fixture(1)
local definition = f.add('root')
local root = f.api.getPerk('root')
assert(root:id() == 'root' and root:name() == 'Name root' and root:description() == 'Description root')
assert(f.api.isRegistered('root') and not f.api.isRegistered('missing'))
assert(not f.api.isOwned('root') and not f.api.isOwned('missing'))
assert(not root:active() and root:evaluateRequirements().satisfied and f.api.canAffordPerk(root))
definition.graph.x = 9
definition.category.mod = 'Changed'
root:graph().x = 8
root:category().mod = 'Changed again'
root.name = function() return 'Overridden' end
assert(f.api.getPerk('root'):graph().x == .2 and f.api.getPerk('root'):category().mod == 'Requiem')
assert(f.api.getPerk('root'):name() == 'Name root')
assert(root:treeId() == 'test' and #f.api.getPerkTrees() == 1)
local trees = f.api.getPerkTrees()
trees[1].name = 'Modified'
assert(f.api.getPerkTrees()[1].name == 'Test')
assert(f.api.purchasePerk('root'))
assert(f.state().points == 0 and f.api.getPerk('root'):active() and f.counts.root == 1)
assert(f.api.isOwned('root'))
f.state().owned.missing = 'requiem'
assert(not f.api.isOwned('missing') and not f.api.isRegistered('missing'))
f.state().owned.missing = nil
local ok, reason = f.api.purchasePerk('root')
assert(not ok and reason == 'already-owned' and f.counts.root == 1)
f.add('other')
assert(not f.api.purchasePerk('other') and not f.api.canAffordPerk('other'))
assert(f.api.refundPerk('root') and f.state().points == 1 and not f.state().effects.root)
assert(not f.api.isOwned('root'))
assert(not f.api.refundPerk('root'))
assert(not f.api.purchasePerk('missing') and f.api.getPerk('missing') == nil)
assert(not pcall(f.api.registerPerk, definition))
assert(not pcall(f.api.registerPerk, { id = 'bad', requirements = {} }))

local constellation = { mod = 'Requiem', type = 'Skills', group = 'Test',
    positions = { root = { .3, .7 }, other = { x = .6, y = .8 }, invalid = { 0/0, .2 } } }
f.api.registerConstellation(constellation)
constellation.positions.root[1] = 0
local sky = f.api.getConstellation('Requiem', 'Skills', 'Test')
assert(sky.positions.root.x == .3 and sky.positions.root.y == .7 and sky.positions.other.x == .6)
assert(not sky.positions.invalid)
sky.positions.root.x = 9
assert(f.api.getConstellation('Requiem', 'Skills', 'Test').positions.root.x == .3)

-- Normal requirements are all required; hasPerk itself accepts any listed id.
f = fixture()
f.add('a'); f.add('b')
local R = f.api.requirements()
f.add('either', { R.hasPerk('a', 'b') })
f.add('both', { R.hasPerk('a'), R.hasPerk('b') })
f.add('leaf', { R.hasPerk('both') })
local either = f.api.getPerk('either')
assert(#either:dependencies() == 2 and not either:evaluateRequirements().satisfied)
assert(R.hasPerk('a', 'b').localizedName() == 'Name a / Name b')
assert(f.api.purchasePerk('a') and f.api.purchasePerk('either'))
assert(not f.api.purchasePerk('both'))
assert(f.api.purchasePerk('b') and f.api.purchasePerk('both') and f.api.purchasePerk('leaf'))
local _, _, removed = f.api.refundPerk('a')
assert(#removed == 3 and removed[1] == 'leaf' and removed[2] == 'both' and removed[3] == 'a')
assert(f.state().owned.either and f.state().owned.b and not f.state().owned.both)
local _, _, reset = f.api.respecPerks()
assert(#reset == 2 and reset[1] == 'either' and reset[2] == 'b' and f.state().points == 10)

-- Explicit all-mode and nested grouped alternatives also govern cascades.
f = fixture()
f.add('a'); f.add('b')
R = f.api.requirements()
local all = R.hasPerk('a', 'b')
all.graph.mode = 'all'
all.check = function() return f.state().owned.a ~= nil and f.state().owned.b ~= nil end
f.add('all', { all })
local nested = { id = 'choice', check = function() return true end,
    graph = { kind = 'group', mode = 'any', requirements = { R.hasPerk('all'), R.hasPerk('b') } } }
f.add('nested', { nested })
for _, id in ipairs({ 'a', 'b', 'all', 'nested' }) do assert(f.api.purchasePerk(id)) end
assert(#f.api.getPerk('nested'):dependencies() == 2)
assert(f.api.refundPerk('a') and not f.state().owned.all and f.state().owned.nested)
assert(f.api.refundPerk('b') and not f.state().owned.nested)

-- Omitted OR alternatives do not keep an otherwise orphaned child alive.
f = fixture()
f.add('a')
R = f.api.requirements()
f.add('group-child', { { id = 'group', check = function() return true end,
    graph = { kind = 'group', mode = 'any', requirements = {
        R.hasPerk('a'), { omit = true, check = function() return true end },
    } } } })
assert(f.api.purchasePerk('a') and f.api.purchasePerk('group-child'))
assert(f.api.refundPerk('a') and not f.state().owned['group-child'])

-- Omitted requirements cannot block, leak labels or draw dependency links.
f = fixture()
f.add('parent')
local hiddenMet, omitted = false, true
f.add('child', {
    { id = 'secret', hidden = function() return true end, check = function() return hiddenMet end },
    { id = 'omitted', omit = function() return omitted end,
        check = function() return false end, graph = { kind = 'perk', perkIds = { 'parent' } } },
})
local child = f.api.getPerk('child')
local evaluation = child:evaluateRequirements()
assert(not evaluation.satisfied and #evaluation.requirements == 2 and #child:dependencies() == 0)
local found
for _, item in ipairs(evaluation.requirements) do if item.id == 'secret' then found = item end end
assert(found and found.hidden)
hiddenMet = true
evaluation = child:evaluateRequirements()
assert(evaluation.satisfied)
for _, item in ipairs(evaluation.requirements) do assert(not item.hidden) end
omitted = false
assert(not child:evaluateRequirements().satisfied and child:dependencies()[1] == 'parent')

-- Implicit requirements remain real gates, hidden both before and after passing.
f = fixture()
local implicitMet = false
f.add('implicit', { { id = 'implicit-gate', hideInUi = true,
    check = function() return implicitMet end } })
local function implicitGate()
    for _, item in ipairs(f.api.getPerk('implicit'):evaluateRequirements().requirements) do
        if item.id == 'implicit-gate' then return item end
    end
    error('Missing implicit gate')
end
assert(implicitGate().hidden and not implicitGate().satisfied)
assert(not f.api.purchasePerk('implicit') and f.state().points == 10)
implicitMet = true
assert(implicitGate().hidden and implicitGate().satisfied and f.api.purchasePerk('implicit'))

-- Capture/restore rolls back ownership, effects and charged/refunded points.
f = fixture(4)
f.add('throws', nil, { onAdd = function()
    f.state().owned.throws, f.state().effects.throws = 'requiem', true
    f.state().points = 0
    error('failed effect')
end })
ok, reason = f.api.purchasePerk('throws')
assert(not ok and reason:find('callback%-failed') and f.state().points == 4)
assert(not f.state().owned.throws and not f.state().effects.throws)
f.add('bad-owner', nil, { onAdd = function() end })
assert(not f.api.purchasePerk('bad-owner') and f.state().points == 4)
f.add('bad-remove', nil, { onRemove = function()
    f.state().owned['bad-remove'] = nil
    f.state().points = 99
    error('failed removal')
end })
assert(f.api.purchasePerk('bad-remove') and f.state().points == 3)
assert(not f.api.refundPerk('bad-remove') and f.state().owned['bad-remove'] and f.state().points == 3)
f.add('reentry', nil, { onAdd = function()
    local nestedOk, nestedReason = f.api.purchasePerk('bad-owner')
    assert(not nestedOk and nestedReason == 'busy')
    f.state().owned.reentry = 'requiem'
end })
assert(f.api.purchasePerk('reentry'))
f.add('bad-check', { { id = 'broken', check = function() error('broken check') end } })
assert(not f.api.purchasePerk('bad-check'))

-- A failed later callback rolls back an entire multi-perk refund or respec.
local atomic = fixture(5)
atomic.add('a', nil, { onRemove = function() error('parent removal failed') end })
atomic.add('z', { atomic.api.requirements().hasPerk('a') })
assert(atomic.api.purchasePerk('a') and atomic.api.purchasePerk('z'))
assert(not atomic.api.refundPerk('a'))
assert(atomic.state().owned.a and atomic.state().owned.z and atomic.state().points == 3)
assert(atomic.state().effects.a and atomic.state().effects.z)
assert(not atomic.api.respecPerks())
assert(atomic.state().owned.a and atomic.state().owned.z and atomic.state().points == 3)

-- Refunding one branch never repairs an unrelated externally inconsistent
-- branch, nor revokes a perk for a temporary non-perk check failure.
local isolated = fixture()
isolated.add('a'); isolated.add('b')
isolated.add('c', { isolated.api.requirements().hasPerk('b') })
local meetsSkill = true
isolated.add('skill', { { check = function() return meetsSkill end } })
for _, id in ipairs({ 'a', 'b', 'c', 'skill' }) do assert(isolated.api.purchasePerk(id)) end
isolated.state().owned.b = nil
meetsSkill = false
assert(isolated.api.refundPerk('a') and isolated.state().owned.c and isolated.state().owned.skill)

-- Instances do not share declarations, ownership or cached evaluations.
local second = fixture(0)
second.add('reentry')
assert(#second.api.getPerkIDs() == 1 and not second.api.getPerk('reentry'):active())
assert(not second.api.purchasePerk('reentry'))
local ids = f.api.getPerkIDs()
ids[1] = 'changed'
assert(f.api.getPerkIDs()[1] ~= 'changed')
assert(#f.api.getPlayerPerks() == 2 and #second.api.getPlayerPerks() == 0)

print('PASS: owned perk registry transactions, requirements, cascades, rollback and metadata isolation')
