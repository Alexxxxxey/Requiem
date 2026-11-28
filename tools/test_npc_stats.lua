-- Drive the global activation path and actor-local owner across engine stat flushes.
local npc, player, creature = {}, {}, {}
local actor = {type = npc, recordId = 'tanisie verethi'}
local attached, savedInit
function actor:hasScript(path) return path == attached end
function actor:addScript(path, data)
    assert(not attached, 'duplicate script')
    attached, savedInit = path, data
end
local stats = {attributes = {}, dynamic = {}}
local attributes = {}
for _, id in ipairs({'strength','intelligence','willpower','agility','speed','endurance','personality','luck'}) do
    attributes[id] = {base = 40, modified = 39, damage = 3, modifier = 2}
    stats.attributes[id] = function() return attributes[id] end
end
local resources = {
    health = {base = 30, modifier = 10, current = 20},
    magicka = {base = 60, modifier = 0, current = 15},
    fatigue = {base = 120, modifier = 0, current = -12},
}
for id, stat in pairs(resources) do stats.dynamic[id] = function() return stat end end
local relevant, borrowed, bonusMagnitude = true, false, 0
package.loaded['openmw.core'] = {getGMST = function(id) assert(id=='fNPCbaseMagickaMult'); return 2 end}
package.loaded['openmw.self'] = actor
package.loaded['openmw.types'] = {NPC = npc, Player = player, Creature = creature, Actor = {
    stats = stats, isInActorsProcessingRange = function() return relevant end,
    isDead = function() return resources.health.current <= 0 end,
    activeEffects = function() return {getEffect = function(_, id)
        assert(id == 'fortifymaximummagicka')
        return {magnitude = bonusMagnitude}
    end} end,
}}
local offset = 200
package.loaded['scripts.Requiem.native_knockout'] = {
    isActive = function() return borrowed end,
    snapshot = function() return {offset=offset} end,
    setVirtualCurrent = function(current) resources.fatigue.current = current - offset; return true end,
}
local activate = dofile('scripts/Requiem/npc_stats_global.lua').engineHandlers.onObjectActive
local models = require('scripts.Requiem.npcs')
assert(not package.loaded['scripts.Requiem.npc_stat_sheets'])
for _, kind in ipairs({player, creature}) do actor.type = kind; activate(actor); assert(not attached) end
assert(not package.loaded['scripts.Requiem.npc_stat_sheets'])
actor.type = npc
for _, id in ipairs({'player','almalexia','sirollus saccus','generated:0x34','new mod actor'}) do
    actor.recordId = id
    activate(actor)
    assert(not attached)
end
actor.recordId = 'TANISIE VERETHI'
activate(actor)
activate(actor)
assert(savedInit == models.getStatBases('tanisie verethi'))
local sheets = require('scripts.Requiem.npc_stat_sheets')
local unique = {}
local count = 0
for _, row in pairs(sheets) do
    if not unique[row] then unique[row] = true; count = count + 1 end
end
assert(count == 2667 and sheets['divayth fyr'].health == 210)
assert(models.getStatBases('yatúr gro-shak') == models.getStatBases('yatъr gro-shak'))
assert(models.getStatBases('atúlg gro-largúm') == models.getStatBases('atъlg gro-largъm'))
local interface
local function owner()
    local new = dofile(attached)
    interface = new.interface
    return new.engineHandlers
end
local script = owner()
script.onInit(savedInit)
script.onUpdate(0)
relevant = false
script.onUpdate(1)
relevant, borrowed = true, true
script.onUpdate(1)
assert(attributes.strength.base == 40)
borrowed = false
script.onUpdate(1)
for id, stat in pairs(attributes) do
    assert(stat.base == savedInit[id] and stat.modifier == 2 and stat.damage == 3)
end
-- Attribute writes change native bases at the frame boundary. A wound between
-- the two frames belongs to combat. Saving while pending must keep both.
resources.magicka.base, resources.magicka.current = 80, 20
resources.health.current = 10
local saved = script.onSave()
script = owner()
script.onLoad(saved)
script.onUpdate(1)
assert(resources.health.base == 92.5 and resources.health.current == 102.5 / 4)
assert(resources.magicka.base == 90 and resources.magicka.current == 22.5)
assert(resources.fatigue.base == 88.75 and resources.fatigue.current == -8.875)
resources.health.current = 2
attributes.strength.base = 70
saved = script.onSave()
script = owner()
script.onLoad(saved)
activate(actor)
script.onUpdate(1)
assert(resources.health.current == 2 and attributes.strength.base == 70)
-- Native recalculations scale current/base. Preserve full/partial depletion,
-- the native magical multiplier effect, and independent script base edits.
local values = {intelligence=35, strength=30, endurance=25, agility=35, willpower=30}
resources.magicka.base, resources.magicka.current = 70, 17.5
resources.fatigue.base, resources.fatigue.current = 120, -12
interface.reconcileResources(values)
assert(resources.magicka.base == 90 and resources.magicka.current == 22.5)
assert(resources.fatigue.base == 88.75 and resources.fatigue.current == -8.875)
bonusMagnitude = 10
resources.magicka.base, resources.magicka.current = 105, 26.25
interface.reconcileResources(values)
assert(resources.magicka.base == 125 and resources.magicka.current == 31.25)
bonusMagnitude = 0
resources.magicka.base, resources.magicka.current = 70, 17.5
interface.reconcileResources(values)
assert(resources.magicka.base == 90 and resources.magicka.current == 22.5)
resources.fatigue.base, resources.fatigue.current = 180, 90
interface.reconcileResources(values)
resources.fatigue.base, resources.fatigue.current = 120, 60
interface.reconcileResources(values)
assert(resources.fatigue.base == 180 and resources.fatigue.current == 90)
-- Native recalculation also scales the raw negative knockout value. At
-- 180 base with 90 real points, 200 borrowed means -110 raw before recalculation.
borrowed = true
resources.fatigue.base, resources.fatigue.current = 120, -110 * 120 / 180
interface.reconcileResources(values)
assert(resources.fatigue.base == 180 and math.abs(resources.fatigue.current + offset - 90) < 0.0001)
borrowed = false
-- A fresh, dead instance remains dead, even when its original maximum was zero.
resources.health.base, resources.health.current, resources.health.modifier = 0, 0, 0
script = owner()
script.onInit(savedInit)
script.onUpdate(1)
script.onUpdate(1)
assert(resources.health.base == 92.5 and resources.health.current == 0)
print('NPC sheets: global attachment, native inter-frame recalculation, wounded/dead, negative fatigue, modifiers and save/load PASS')
