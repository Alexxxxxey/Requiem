-- Execute the actual player perk owner with real Requiem definitions/helpers.
-- Only engine surfaces are modeled: no third-party perk interface is installed.
local rawPrint = print
local function copy(value)
    if type(value) ~= 'table' then return value end
    local result = {}
    for key, item in pairs(value) do result[key] = copy(item) end
    return result
end

local function count(values)
    local result = 0
    for _ in pairs(values) do result = result + 1 end
    return result
end

local function contains(values, expected)
    for _, value in ipairs(values) do if value == expected then return true end end
    return false
end

local function assertEqual(actual, expected, path)
    path = path or 'value'
    assert(type(actual) == type(expected), 'Changed value type: ' .. path)
    if type(expected) ~= 'table' then
        assert(actual == expected, 'Changed value: ' .. path)
        return
    end
    for key, value in pairs(expected) do assertEqual(actual[key], value, path .. '.' .. tostring(key)) end
    for key in pairs(actual) do assert(expected[key] ~= nil, 'Unexpected value: ' .. path .. '.' .. tostring(key)) end
end

local function effectSnapshot(api)
    local result = {}
    for _, name in ipairs({ 'getEvasionStatus', 'getSneakStatus', 'getSecurityStatus',
        'getPickpocketStatus', 'getSpeechcraftStatus', 'getAlchemyStatus', 'getAlchemyMutationBonuses',
        'getEnchantingStatus', 'getArmorPassiveBonuses', 'getMarksmanStatus',
        'getWeaponFocusTier1Status', 'getWeaponFocusTier2Status', 'getWeaponFocusTier3Status',
        'getConjurationSummonLimit' }) do
        result[name] = api[name]()
    end
    for _, skill in ipairs({ 'onehanded', 'twohanded', 'marksman' }) do
        result[skill] = {
            damage = api.attackDamageMultiplier(skill),
            normalFatigue = api.attackStaminaMultiplier(skill, 'NORMAL'),
            powerFatigue = api.attackStaminaMultiplier(skill, 'POWER'),
        }
    end
    for _, school in ipairs({ 'alteration', 'conjuration', 'destruction', 'illusion', 'mysticism', 'restoration' }) do
        result[school] = {}
        for _, rank in ipairs({ 'novice', 'apprentice', 'adept', 'expert', 'master' }) do
            result[school][rank] = api.hasMagicMastery(school, rank)
        end
    end
    return result
end

local function fixture()
    for name in pairs(package.loaded) do
        if name:match('^scripts%.Requiem%.') then package.loaded[name] = nil end
    end
    local state = { skills = {}, recipes = {}, spells = {}, events = {}, messages = {} }
    local slots = {}
    for index, name in ipairs({ 'Helmet', 'Cuirass', 'Greaves', 'Boots', 'LeftPauldron',
        'RightPauldron', 'LeftGauntlet', 'RightGauntlet', 'CarriedLeft', 'CarriedRight' }) do
        slots[name] = index
    end
    local weaponTypes = {}
    for index, name in ipairs({ 'ShortBladeOneHand', 'LongBladeOneHand', 'LongBladeTwoHand',
        'AxeOneHand', 'AxeTwoHand', 'BluntOneHand', 'BluntTwoClose', 'BluntTwoWide',
        'SpearTwoWide', 'MarksmanBow', 'MarksmanCrossbow', 'MarksmanThrown' }) do
        weaponTypes[name] = index
    end
    local spellCollection = {}
    function spellCollection:add(id) state.spells[id] = true end
    function spellCollection:remove(id) state.spells[id] = nil end
    local skillRecords = {}
    for specialization, ids in pairs({
        combat = { 'armorer', 'block', 'heavyarmor', 'mediumarmor', 'longblade', 'axe', 'bluntweapon', 'spear', 'athletics' },
        magic = { 'alteration', 'conjuration', 'destruction', 'enchant', 'illusion', 'mysticism', 'restoration', 'alchemy', 'unarmored' },
        stealth = { 'acrobatics', 'lightarmor', 'marksman', 'mercantile', 'security', 'shortblade', 'sneak', 'speechcraft', 'handtohand' },
    }) do
        for _, id in ipairs(ids) do
            local record = { id = id, name = id, specialization = specialization, attribute = 'intelligence' }
            skillRecords[id] = record
            skillRecords[#skillRecords + 1] = record
        end
    end
    local types = {
        Player = {},
        Actor = { EQUIPMENT_SLOT = slots, getEquipment = function() return {} end,
            spells = function() return spellCollection end },
        NPC = { objectIsInstance = function() return true end, stats = { skills = {} } },
        Armor = { TYPE = { Shield = 1 }, objectIsInstance = function() return false end },
        Weapon = { TYPE = weaponTypes },
    }
    local interfaces = {
        RequiemLeveling = { getSkillBase = function(id)
            return state.skills[id] == nil and 100 or state.skills[id]
        end },
        CraftingFramework = {
            discoverRecipe = function(id) state.recipes[id] = true end,
            forgetRecipe = function(id) state.recipes[id] = false end,
        },
    }
    local self = { type = types.Player }
    local core = {
        stats = { Skill = { records = skillRecords } },
        l10n = function() return function(key, params)
            local values = {}
            for name, value in pairs(params or {}) do
                values[#values + 1] = tostring(name) .. '=' .. tostring(value)
            end
            table.sort(values)
            return key .. (#values > 0 and (' ' .. table.concat(values, ',')) or '')
        end end,
        sendGlobalEvent = function(name, data)
            state.events[#state.events + 1] = { name = name, data = data }
        end,
    }
    package.loaded['openmw.core'] = core
    package.loaded['openmw.types'] = types
    package.loaded['openmw.interfaces'] = interfaces
    package.loaded['openmw.self'] = self
    package.loaded['openmw.ui'] = { showMessage = function(message)
        state.messages[#state.messages + 1] = message
    end }
    local chunk = assert(loadfile('scripts/Requiem/perk_framework_integration.lua'))
    setfenv(chunk, setmetatable({}, { __index = _G }))
    local script = chunk()
    assert(script.interfaceName == 'RequiemPerks')
    state.script, state.api = script, script.interface
    interfaces.RequiemPerks = state.api
    script.engineHandlers.onInit()
    state.balance = require('scripts.Requiem.balance_config')
    return state
end

local state = fixture()
local api = state.api
for _, name in ipairs({ 'getPerkIDs', 'getPerk', 'getPerkTrees', 'getConstellation', 'canAffordPerk',
    'purchasePerk', 'refundPerk', 'respecPerks', 'getPlayerPerks' }) do
    assert(type(api[name]) == 'function', 'Missing public perk API: ' .. name)
end
assert(api.getSpellRewards == nil and api.learnRewardSpell == nil,
    'Perk ownership must not expose a spell-learning route')
assert(api.getPerkPoints() == 0)
assert(#api.getPlayerPerks() == 0)
assert(not api.purchasePerk('requiem.destruction.novice'), 'Zero points must reject purchase')
assert(not api.purchasePerk('missing.perk'), 'Unknown perk must reject purchase')
assert(api.getPerkPoints() == 0 and not api.isActive('requiem.destruction.novice'))

local ids = api.getPerkIDs()
assert(#ids == 199, 'All 199 existing Requiem perks must remain registered')
local function assertPointRequirement(perk, expectedSatisfied)
    local matched = 0
    for _, requirement in ipairs(perk:evaluateRequirements().requirements) do
        if requirement.id == 'requiem.requirement.perk_point.' .. perk:id() then
            matched = matched + 1
            assert(requirement.hidden == true, 'Common point requirement must stay hidden: ' .. perk:id())
            assert(requirement.satisfied == expectedSatisfied, 'Point requirement must retain its live gate: ' .. perk:id())
        end
    end
    assert(matched == 1, 'Every perk must retain exactly one real point requirement: ' .. perk:id())
end
local byId, trees, dependencyCount = {}, {}, 0
for _, id in ipairs(ids) do
    assert(not byId[id], 'Duplicate perk ID: ' .. id)
    local perk = assert(api.getPerk(id), 'Registered perk unavailable: ' .. id)
    byId[id] = perk
    assert(type(perk:name()) == 'string' and perk:name() ~= '')
    assert(type(perk:description()) == 'string' and perk:description() ~= '')
    assert(not perk:description():find('PerkDescriptionWithPoints', 1, true),
        'Description must not repeat the common point header: ' .. id)
    assert(not perk:description():find('PerkRequirementRequiemPoint', 1, true),
        'Description must not repeat the common point requirement: ' .. id)
    assert(not perk:description():find('PerkSpellRewardDescription', 1, true),
        'Perk description must not promise spell rewards: ' .. id)
    assertPointRequirement(perk, false)
    local category = perk:category()
    assert(category.mod == 'Morrowind Requiem')
    assert(type(category.group) == 'string' and category.group ~= '')
    trees[category.group] = trees[category.group] or { ids = {}, category = category }
    trees[category.group].ids[#trees[category.group].ids + 1] = id
end
local expectedTrees = {
    Alchemy = 12, Alteration = 9, Armor = 10, Block = 7, Conjuration = 20,
    Destruction = 15, Enchanting = 4, Evasion = 8, Illusion = 9, Marksman = 12,
    Mysticism = 15, OneHanded = 21, Pickpocket = 3, Restoration = 10,
    Security = 3, Smithing = 9, Sneak = 8, Speechcraft = 4, TwoHanded = 20,
}
assert(count(trees) == count(expectedTrees), 'All nineteen skill trees must be accessible')
for name, expected in pairs(expectedTrees) do
    local key = 'PerkTree' .. name .. 'Name'
    assert(trees[key] and #trees[key].ids == expected, 'Incorrect registered tree: ' .. name)
end
assert(#api.getPerkTrees() == count(expectedTrees), 'Own UI catalogue must expose every tree')
for _, tree in ipairs(api.getPerkTrees()) do
    assert(trees[tree.name], 'UI catalogue exposes unknown tree: ' .. tostring(tree.name))
    for _, id in ipairs(trees[tree.name].ids) do
        assert(byId[id]:treeId() == tree.id, 'UI tree ID must agree with registration: ' .. id)
    end
end
api.grantPerkPoints(#ids + 10, 'owner integration test')
for id, perk in pairs(byId) do
    assertPointRequirement(perk, true)
    local dependencies = perk:dependencies()
    local seen = {}
    for _, parent in ipairs(dependencies) do
        assert(parent ~= id and byId[parent], 'Invalid dependency ' .. parent .. ' -> ' .. id)
        assert(not seen[parent], 'Duplicate dependency ' .. parent .. ' -> ' .. id)
        seen[parent] = true
        dependencyCount = dependencyCount + 1
    end
    if #dependencies > 0 then
        assert(not perk:evaluateRequirements().satisfied,
            'Unowned parent must block child even with sufficient skill/points: ' .. id)
    end
end
assert(dependencyCount == 189, 'All 189 perk-prerequisite graph edges must be retained')
for id, expected in pairs({
    ['requiem.onehanded.stunning_charge'] = {
        'requiem.onehanded.powerful_strike', 'requiem.onehanded.powerful_charge' },
    ['requiem.block.unstoppable_charge'] = {
        'requiem.block.strong_grip', 'requiem.block.defensive_stance' },
    ['requiem.evasion.meteoric_reflexes'] = {
        'requiem.evasion.wind_walker', 'requiem.evasion.vexing_flanker', 'requiem.evasion.dodge' },
}) do
    local dependencies = api.getPerk(id):dependencies()
    assert(#dependencies == #expected, 'Missing extra prerequisite edge: ' .. id)
    for _, parent in ipairs(expected) do assert(contains(dependencies, parent)) end
end

local function assertTreeSnapshots(owner, expectedOwned)
    local model = require('scripts.Requiem.perk_constellation_model')
    local rendered, renderedNodes, renderedEdges = {}, 0, 0
    for _, tree in ipairs(owner.getPerkTrees()) do
        local snapshot = model.snapshot(owner, nil, tree.id)
        assert(not snapshot.unavailable and snapshot.treeId == tree.id and snapshot.treeName == tree.name)
        assert(snapshot.points == owner.getPerkPoints() and #snapshot.trees == 19)
        assert(#snapshot.nodes == #trees[tree.name].ids, 'UI omitted registered tree nodes: ' .. tree.id)
        local edges, nodes = {}, {}
        for _, node in ipairs(snapshot.nodes) do
            assert(not rendered[node.id], 'Perk rendered in more than one tree: ' .. node.id)
            rendered[node.id], nodes[node.id] = true, true
            assert(node.owned == expectedOwned, 'UI ownership differs: ' .. node.id)
            local perk = owner.getPerk(node.id)
            assert(node.available == (not expectedOwned and perk:evaluateRequirements().satisfied
                and owner.canAffordPerk(perk)), 'UI availability differs: ' .. node.id)
            assert(node.x >= 0 and node.x <= 1 and node.y >= 0 and node.y <= 1,
                'Invalid UI position: ' .. node.id)
        end
        for _, edge in ipairs(snapshot.edges) do
            local key = edge.from .. '->' .. edge.to
            assert(nodes[edge.from] and nodes[edge.to] and not edges[key], 'Invalid UI dependency: ' .. key)
            assert(edge.owned == expectedOwned, 'UI edge ownership differs: ' .. key)
            edges[key] = true
        end
        for _, node in ipairs(snapshot.nodes) do
            for _, parent in ipairs(owner.getPerk(node.id):dependencies()) do
                assert(edges[parent .. '->' .. node.id], 'UI omitted prerequisite edge: ' .. parent .. ' -> ' .. node.id)
            end
        end
        renderedNodes, renderedEdges = renderedNodes + #snapshot.nodes, renderedEdges + #snapshot.edges
    end
    assert(renderedNodes == 199 and renderedEdges == 189, 'UI must show all 199 perks and 189 prerequisite edges')
end
assertTreeSnapshots(api, false)

-- Validate the actual graphs used by both the overview miniatures and trees.
-- Shared dependency endpoints are legal; shared line segments are ambiguous.
local layoutEpsilon = 1e-8
local function orientation(a, b, c)
    return (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
end
local function pointOnSegment(a, b, point)
    return math.abs(orientation(a, b, point)) <= layoutEpsilon
        and point.x >= math.min(a.x, b.x) - layoutEpsilon
        and point.x <= math.max(a.x, b.x) + layoutEpsilon
        and point.y >= math.min(a.y, b.y) - layoutEpsilon
        and point.y <= math.max(a.y, b.y) + layoutEpsilon
end
local function oppositeSides(a, b)
    return (a > layoutEpsilon and b < -layoutEpsilon)
        or (a < -layoutEpsilon and b > layoutEpsilon)
end
local function assertTreeLayout(tree)
    local nodes, edges = {}, {}
    for index, node in ipairs(tree.nodes) do
        assert(not nodes[node.id], 'Duplicate layout node: ' .. node.id)
        for _, axis in ipairs({ 'x', 'y' }) do
            local coordinate = node[axis]
            assert(type(coordinate) == 'number' and coordinate == coordinate
                and coordinate >= 0 and coordinate <= 1, 'Invalid layout position: ' .. node.id)
        end
        for otherIndex = 1, index - 1 do
            local other = tree.nodes[otherIndex]
            assert(math.abs(node.x - other.x) > layoutEpsilon
                or math.abs(node.y - other.y) > layoutEpsilon,
                'Coincident layout nodes: ' .. node.id .. ' / ' .. other.id)
        end
        nodes[node.id] = node
    end
    for index, edge in ipairs(tree.edges) do
        local key = edge.from .. ' -> ' .. edge.to
        local a, b = nodes[edge.from], nodes[edge.to]
        assert(a and b and not edges[key], 'Invalid layout edge: ' .. key)
        assert(b.y < a.y - layoutEpsilon, 'Dependency must rise: ' .. key)
        edges[key] = true
        for otherIndex = 1, index - 1 do
            local other = tree.edges[otherIndex]
            local c, d = nodes[other.from], nodes[other.to]
            local ac, ad = orientation(a, b, c), orientation(a, b, d)
            local ca, cb = orientation(c, d, a), orientation(c, d, b)
            assert(not (oppositeSides(ac, ad) and oppositeSides(ca, cb)),
                'Crossing layout edges: ' .. key .. ' / ' .. other.from .. ' -> ' .. other.to)
            if math.abs(ac) <= layoutEpsilon and math.abs(ad) <= layoutEpsilon
                and math.abs(ca) <= layoutEpsilon and math.abs(cb) <= layoutEpsilon then
                local axis = math.abs(b.x - a.x) >= math.abs(b.y - a.y) and 'x' or 'y'
                local overlap = math.min(math.max(a[axis], b[axis]), math.max(c[axis], d[axis]))
                    - math.max(math.min(a[axis], b[axis]), math.min(c[axis], d[axis]))
                assert(overlap <= layoutEpsilon,
                    'Overlapping layout edges: ' .. key .. ' / ' .. other.from .. ' -> ' .. other.to)
            end
            local sharedEndpoint = edge.from == other.from or edge.from == other.to
                or edge.to == other.from or edge.to == other.to
            assert(sharedEndpoint or not (pointOnSegment(a, b, c) or pointOnSegment(a, b, d)
                or pointOnSegment(c, d, a) or pointOnSegment(c, d, b)),
                'Touching unrelated layout edges: ' .. key .. ' / ' .. other.from .. ' -> ' .. other.to)
        end
    end
    for _, edge in ipairs(tree.edges) do
        for _, node in ipairs(tree.nodes) do
            assert(node.id == edge.from or node.id == edge.to
                or not pointOnSegment(nodes[edge.from], nodes[edge.to], node),
                'Node on unrelated layout edge: ' .. node.id .. ' / ' .. edge.from .. ' -> ' .. edge.to)
        end
    end
end

local function layoutFixture(coordinates, edgePairs)
    local tree = { nodes = {}, edges = {} }
    for index, point in ipairs(coordinates) do
        tree.nodes[index] = { id = tostring(index), x = point[1], y = point[2] }
    end
    for index, pair in ipairs(edgePairs) do
        tree.edges[index] = { from = tostring(pair[1]), to = tostring(pair[2]) }
    end
    return tree
end
local function rejectsLayout(coordinates, edgePairs, expectedReason)
    local ok, reason = pcall(assertTreeLayout, layoutFixture(coordinates, edgePairs))
    assert(not ok and tostring(reason):find(expectedReason, 1, true),
        'Layout checker must reject ' .. expectedReason .. ': ' .. tostring(reason))
end
assertTreeLayout(layoutFixture({ { 0.5, 0.9 }, { 0.1, 0.1 }, { 0.9, 0.1 } }, { { 1, 2 }, { 1, 3 } }))
assertTreeLayout(layoutFixture({ { 0.1, 0.9 }, { 0.5, 0.5 }, { 0.9, 0.1 } }, { { 1, 2 }, { 2, 3 } }))
rejectsLayout({ { 0.1, 0.5 }, { 0.9, 0.5 } }, { { 1, 2 } }, 'Dependency must rise')
rejectsLayout({ { 0.1, 0.9 }, { 0.9, 0.1 }, { 0.9, 0.9 }, { 0.1, 0.1 } },
    { { 1, 2 }, { 3, 4 } }, 'Crossing layout edges')
rejectsLayout({ { 0.1, 0.9 }, { 0.5, 0.5 }, { 0.9, 0.1 } },
    { { 1, 2 }, { 1, 3 } }, 'Overlapping layout edges')
rejectsLayout({ { 0.1, 0.9 }, { 0.9, 0.1 }, { 0.5, 0.5 }, { 0.8, 0.15 } },
    { { 1, 2 }, { 3, 4 } }, 'Touching unrelated layout edges')
rejectsLayout({ { 0.1, 0.9 }, { 0.9, 0.1 }, { 0.5, 0.5 } },
    { { 1, 2 } }, 'Node on unrelated layout edge')
rejectsLayout({ { 0.5, 0.5 }, { 0.5, 0.5 } }, {}, 'Coincident layout nodes')
rejectsLayout({ { 1.1, 0.5 } }, {}, 'Invalid layout position')

local layoutOverview = require('scripts.Requiem.perk_constellation_model').overview(api)
assert(not layoutOverview.unavailable and #layoutOverview.trees == 19)
local layoutTrees, layoutNodes, layoutNodeCount, layoutEdgeCount = {}, {}, 0, 0
for _, tree in ipairs(layoutOverview.trees) do
    assert(not layoutTrees[tree.id], 'Duplicate layout tree: ' .. tree.id)
    layoutTrees[tree.id] = true
    assertTreeLayout(tree)
    local edges = {}
    for _, edge in ipairs(tree.edges) do edges[edge.from .. '->' .. edge.to] = true end
    for _, node in ipairs(tree.nodes) do
        assert(not layoutNodes[node.id], 'Node repeated in overview: ' .. node.id)
        layoutNodes[node.id] = true
        local perk = assert(api.getPerk(node.id))
        assert(perk:treeId() == tree.id, 'Overview changed tree membership: ' .. node.id)
        for _, parent in ipairs(perk:dependencies()) do
            assert(edges[parent .. '->' .. node.id],
                'Overview omitted prerequisite edge: ' .. parent .. ' -> ' .. node.id)
        end
    end
    layoutNodeCount, layoutEdgeCount = layoutNodeCount + #tree.nodes, layoutEdgeCount + #tree.edges
end
assert(layoutNodeCount == 199 and layoutEdgeCount == 189,
    'Layout must retain all 199 nodes and 189 dependency edges across 19 trees')

local function assertRemovalRejected(id)
    local saved = state.script.engineHandlers.onSave()
    local effects = effectSnapshot(api)
    local owned = api.getPlayerPerks()
    local spells, recipes, events = copy(state.spells), copy(state.recipes), copy(state.events)
    for _, action in ipairs({
        function() return api.refundPerk(id) end,
        function() return api.refundPerk(id) end,
        function() return api.respecPerks() end,
        function() return api.respecPerks() end,
    }) do
        local ok, reason = action()
        assert(ok == false and reason == 'permanent-perks', 'Public removal must reject permanently learned perks')
        assertEqual(state.script.engineHandlers.onSave(), saved, 'state after rejected removal')
        assertEqual(api.getPlayerPerks(), owned, 'ownership after rejected removal')
        assertEqual(effectSnapshot(api), effects, 'effects after rejected removal')
        assertEqual(state.spells, spells, 'markers after rejected removal')
        assertEqual(state.recipes, recipes, 'recipes after rejected removal')
        assertEqual(state.events, events, 'events after rejected removal')
    end
end
assertRemovalRejected('missing.perk')
assertRemovalRejected('requiem.destruction.novice')

-- Skill gates and point ownership must agree with the gameplay effect flags.
-- Native spellbook ownership is independent of perks, including spells the
-- character already knows when learning an early magic mastery perk.
local knownSpell = 'requiem_firebolt'
state.spells[knownSpell] = true
local earlyMasteries = 0
local function buy(id)
    local points = api.getPerkPoints()
    local earlyMastery = id:match('%.novice$') or id:match('%.apprentice$')
    local spells = earlyMastery and copy(state.spells)
    local ok, reason = api.purchasePerk(id)
    assert(ok, 'Could not purchase ' .. id .. ': ' .. tostring(reason))
    assert(api.getPerkPoints() == points - 1, 'Purchase must charge exactly one point: ' .. id)
    assert(api.getPerk(id):active() and api.isActive(id), 'Owner/effect mismatch after purchase: ' .. id)
    assert(contains(api.getPlayerPerks(), id), 'Missing acquired perk: ' .. id)
    assert(not api.purchasePerk(id), 'Duplicate purchase must reject: ' .. id)
    assert(api.getPerkPoints() == points - 1, 'Duplicate purchase charged currency: ' .. id)
    if earlyMastery then
        earlyMasteries = earlyMasteries + 1
        assertEqual(state.spells, spells, 'spellbook after mastery purchase ' .. id)
    end
end
buy('requiem.destruction.novice')
state.skills.destruction = 24
assert(not api.purchasePerk('requiem.destruction.apprentice'), 'Base skill 24 must not pass 25 gate')
state.skills.destruction = 25
buy('requiem.destruction.apprentice')
state.skills.destruction = 49
assert(not api.purchasePerk('requiem.destruction.adept'), 'Base skill 49 must not pass 50 gate')
state.skills.destruction = 50
buy('requiem.destruction.adept')
state.skills.destruction = 100
buy('requiem.destruction.pyromancy')
buy('requiem.destruction.cremation')
assertRemovalRejected('requiem.destruction.apprentice')
for _, suffix in ipairs({ 'apprentice', 'adept', 'pyromancy', 'cremation' }) do
    local id = 'requiem.destruction.' .. suffix
    assert(api.isActive(id) and api.getPerk(id):active(), 'Rejected refund must preserve dependent effect: ' .. id)
end

-- Acquire every real registration in dependency order. This exercises every
-- existing onAdd callback, rather than only synthetic registry definitions.
local remaining = {}
for _, id in ipairs(ids) do if not api.getPerk(id):active() then remaining[id] = true end end
while next(remaining) do
    local progress = false
    for _, id in ipairs(ids) do
        if remaining[id] and api.getPerk(id):evaluateRequirements().satisfied then
            buy(id)
            remaining[id], progress = nil, true
        end
    end
    if not progress then
        local unresolved = {}
        for id in pairs(remaining) do unresolved[#unresolved + 1] = id end
        table.sort(unresolved)
        error('Unreachable registered perks: ' .. table.concat(unresolved, ', '))
    end
end
assert(#api.getPlayerPerks() == #ids)
assert(earlyMasteries == 12, 'Every novice/apprentice mastery must leave native spells unchanged')
assert(api.getPerkPoints() == 10)
assertTreeSnapshots(api, true)
assert(api.canDodge(), 'Dodge gameplay capability must activate')
assert(api.hasMagicMastery('destruction', 'master'), 'Magic mastery effect must activate')
assert(api.getConjurationSummonLimit() == 3, 'Summon limit effect must activate')
assert(api.getAlchemyStatus().canBrew, 'Alchemy capability must activate')
assert(api.getEnchantingStatus().master, 'Enchanting capability must activate')
local marker = state.balance.perks.conjuration.mysticBanishment.markerAbilityId
assert(state.spells[marker], 'Banishment marker callback must run')

-- Real smithing callbacks keep knowledge and perk capability independent.
local knowledge = require('scripts.Requiem.crafting_knowledge').definitions.basic_smithing
local recipe = assert(knowledge.recipes[1]).id
assert(state.recipes[recipe] == false, 'Perk alone must not discover unknown recipes')
state.script.eventHandlers.RequiemSmithingBookRead({ knowledge = 'basic_smithing' })
assert(state.recipes[recipe] == true, 'Book plus perk must discover recipes')

local saved = state.script.engineHandlers.onSave()
local purchasedEffects = effectSnapshot(api)
assert(type(saved.requiemPerkState) == 'table')
assert(saved.requiemPerkState.spellRewards == nil, 'Current perk saves must not create spell-reward state')
assert(count(saved.requiemPerkState.funding) == #ids)
assert(saved.requiemPerkState.starterPoints == 10)
local savedAgain = state.script.engineHandlers.onSave()
savedAgain.requiemPerkState.funding['requiem.evasion.dodge'] = nil
assert(api.isActive('requiem.evasion.dodge'), 'Save output must not alias owner state')

-- A new script instance restores effects from current Requiem save state only.
state = fixture()
api = state.api
-- OpenMW persists the native spellbook separately from this script's state.
state.spells[knownSpell] = true
state.script.engineHandlers.onLoad(copy(saved))
assert(api.getPerkPoints() == 10 and #api.getPlayerPerks() == #ids)
for _, id in ipairs(ids) do
    assert(api.isActive(id) and api.getPerk(id):active(), 'Load lost ownership/effect: ' .. id)
end
assert(api.canDodge() and api.getConjurationSummonLimit() == 3)
assert(api.getAlchemyStatus().canBrew and api.getEnchantingStatus().master)
assert(state.spells[marker], 'Load must restore Banishment marker')
assert(state.spells[knownSpell], 'Loading current perk state must preserve learned spells')
assert(state.script.engineHandlers.onSave().requiemPerkState.spellRewards == nil)
assert(api.hasSmithingKnowledge('basic_smithing') and state.recipes[recipe] == true)
assertEqual(effectSnapshot(api), purchasedEffects, 'restored gameplay effects')
assert(api.getMarksmanStatus().powerShot and api.getMarksmanStatus().stunningPrecision,
    'Load must restore Marksman gameplay effects as well as ownership')
local emptyReserve = copy(saved)
emptyReserve.requiemPerkState.starterPoints = 0
state.script.engineHandlers.onLoad(emptyReserve)
assert(api.getPerkPoints() == 0 and #api.getPlayerPerks() == #ids)
for _, id in ipairs(ids) do
    assertPointRequirement(api.getPerk(id), true)
    assert(api.getPerk(id):evaluateRequirements().satisfied,
        'Owned perks must retain their point requirement with empty reserve: ' .. id)
end
state.script.engineHandlers.onLoad(copy(saved))
assert(api.getPerkPoints() == 10, 'Load must not spend/refund current ownership a second time')
assertRemovalRejected('requiem.destruction.apprentice')
assert(#api.getPlayerPerks() == #ids and api.getPerkPoints() == 10)
assertTreeSnapshots(api, true)
for _, id in ipairs(ids) do
    assert(api.isActive(id) and api.getPerk(id):active(), 'Rejected respec must preserve effect: ' .. id)
end
assert(api.canDodge() and api.getConjurationSummonLimit() == 3)
assert(api.getAlchemyStatus().canBrew and api.getEnchantingStatus().master)
assert(state.spells[marker], 'Rejected respec must preserve Banishment marker')
assert(api.hasSmithingKnowledge('basic_smithing') and state.recipes[recipe] == true)

-- Current development free-test mode records ownership without paid provenance
-- and cannot remove perks or mint ordinary perk points through removal either.
state = fixture()
api = state.api
state.balance.perks.freeTestPerks = true
local points = api.getPerkPoints()
assert(api.purchasePerk('requiem.destruction.novice'))
assert(api.getPerkPoints() == points)
assert(state.script.engineHandlers.onSave().requiemPerkState.funding['requiem.destruction.novice'] == 'freeTest')
assertRemovalRejected('requiem.destruction.novice')
assert(api.isActive('requiem.destruction.novice'))
assert(api.getPerkPoints() == points)
state.balance.perks.freeTestPerks = false

-- Owning a zero-cost callback result or loading a populated save must not
-- trigger a second starting grant. A new empty character gets exactly one.
state = fixture()
api = state.api
local granted = api.grantStartingPerkPoints()
assert(granted == state.balance.perks.startingPerkPoints)
assert(api.grantStartingPerkPoints() == 0)
assert(api.getPerkPoints() == granted)

-- The native tutorial now grants this same pool when papers enable Inventory.
-- A learned lockpick perk and its spent point survive current load and the
-- later chargen signal; no second grant is made after leaving the building.
state.skills.security = 5
assert(api.purchasePerk('requiem.security.cheap_tricks'))
assert(api.getSecurityStatus().cheapTricks and api.getPerkPoints() == granted - 1)
local tutorialSave = state.script.engineHandlers.onSave()
state.script.engineHandlers.onLoad(copy(tutorialSave))
assert(api.isActive('requiem.security.cheap_tricks') and api.getPerkPoints() == granted - 1)
assert(api.grantStartingPerkPoints() == 0 and api.getPerkPoints() == granted - 1)

rawPrint(string.format('PASS: actual Requiem perk owner; %d perks, %d trees, %d dependency edges; purchases, gates, currency, permanent ownership, effects, no mastery spell rewards and save/load without external perk interface',
    #ids, count(trees), dependencyCount))
