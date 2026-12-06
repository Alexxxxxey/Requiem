-- Actual Hit owner + diagnostic recorder + input polling, against independent
-- modeled physical boxes. No new collision/attack owner is installed by marking.
local report = print
local model = dofile('tools/test_owned_melee_contact.lua')
local vector = model.vector
local balance = require('scripts.Requiem.balance_config')
local common = require('scripts.Requiem.guard_common')
local cfg = balance.combat.meleeContact
assert(cfg.diagnostics.enabled and cfg.diagnostics.probeRejectedSurfaces)

local function fixture()
    local f = model.fixture()
    f:contactFrame() -- A held key at initialization/load is never a new press.
    return f
end
local function count(f, kind)
    local total = 0
    for _, line in ipairs(f.manualLogs) do
        if line:find('[Requiem:MeleeMark] ' .. kind .. ' ', 1, true) == 1 then total = total + 1 end
    end
    return total
end
local function contains(f, text)
    for _, line in ipairs(f.manualLogs) do
        if line:find(text, 1, true) then return true end
    end
    return false
end
local function press(f, seconds)
    f.markHeld = false; f.customMarkHeld = false; f:contactFrame()
    f.now = f.now + (seconds or .4)
    f.markHeld = true; f:contactFrame()
end
local function miss(f, id, x, y, z)
    local target = f:target(id, x, y, z)
    f:strike('NORMAL'); f:key(); f:flush()
    assert(#f.queue == 0 and #f.hits == 0)
    return target
end

-- The swing was first seen with the target at 80, but contacts only once it has
-- approached 70 at the Hit key (physical gap=50, configured Reach=.5*100).
-- Moving both actors and changing the body afterwards cannot rewrite that pose.
local f = fixture()
local target = f:target('late-approach', 0, 80)
f:strike('NORMAL'); f:contactFrame()
target.position = vector(0, 70, 0)
f:key(); f:flush()
assert(#f.hits == 1 and #f.manualLogs == 0)
target.position = vector(0, 900, 400)
target.body.halfSize = vector(200, 200, 200)
f.actor.position = vector(5, 6, 7)
local previousRays, contactSerial = f.rayQueries, f.assist.engineHandlers.onSave().contactSerial
local controls = {}
for key, value in pairs(f.actor.controls) do controls[key] = value end
local equipped = f.equipped
press(f)
assert(count(f, 'MARK') == 1 and count(f, 'SWING') == 1 and count(f, 'CANDIDATE') == 1)
assert(contains(f, '"outcome":"CONTACT"') and contains(f, '"gap":50.000000') and contains(f, '"reach":50.000000'))
assert(contains(f, '"position":{"x":0.000000,"y":80.000000,"z":0.000000}'))
assert(contains(f, '"position":{"x":0.000000,"y":70.000000,"z":0.000000}'))
assert(contains(f, '"position":{"x":5.000000,"y":6.000000,"z":7.000000}'))
assert(not contains(f, '900.000000') and not contains(f, '400.000000'))
assert(contains(f, '"casts":[') and contains(f, '"lineOfSight":{') and contains(f, '"sourceBounds":{'))
assert(f.rayQueries == previousRays and f.assist.engineHandlers.onSave().contactSerial == contactSerial)
assert(f.equipped == equipped and #f.hits == 1 and #f.queue == 0)
for key, value in pairs(controls) do assert(f.actor.controls[key] == value, 'marking changed control ' .. key) end
f:key(); f:flush(); assert(#f.hits == 1, 'a user mark allowed a consumed swing to hit twice')
report('PASS: actual Hit-time range/rays and first observation remain immutable after movement; marking makes no physics queries, controls, equipment or duplicate contact changes')

-- A rejected candidate can have a valid in-range physics witness. The extra
-- diagnostic probe explains this distinction but must never authorize damage.
f = fixture()
miss(f, 'outside-front-arc', 60, 20)
previousRays = f.rayQueries
assert(previousRays > 0, 'early rejection did not collect configured diagnostic-only surfaces')
press(f)
assert(contains(f, '"outcome":"MISS"') and contains(f, '"reason":"front-arc"'))
assert(contains(f, '"diagnosticOnlySamples":[') and contains(f, '"accepted":false'))
assert(contains(f, '"gap":42.163702'), 'independent opposed surfaces no longer demonstrate a physically in-range rejected candidate')
assert(#f.hits == 0 and #f.queue == 0 and f.rayQueries == previousRays)

f = fixture()
miss(f, 'outside-range', 0, 80)
press(f)
assert(contains(f, '"reason":"reach"') and contains(f, '"gap":60.000000') and contains(f, '"limit":50.000000'))
assert(#f.hits == 0)

f = fixture()
miss(f, 'outside-render-and-physics-range', 0, 300)
press(f)
assert(contains(f, '"reason":"reach"') and contains(f, '"samples":[')
    and contains(f, '"gap":280.000000') and contains(f, '"broadGap":222.000000'))
assert(#f.hits == 0)
report('PASS: real range/front-arc rejects and diagnostic-only broad bounds are reported with physical evidence; diagnostic-only probes never convert a miss into a contact')

-- Dense scenes retain only the nearest configured number of diagnostic actors,
-- independently of nearby enumeration order. The gameplay selection still runs
-- its existing path for every actor; the recorder's cap changes no admission.
f = fixture()
local boundsReads, poseReads = 0, 0
for _, distance in ipairs({900, 300, 100, 500, 200, 400, 1500}) do
    local item = f:target('candidate-' .. distance, 0, -distance)
    item.recordId = 'candidate-' .. distance
    local bounds = item.getBoundingBox
    item.getBoundingBox = function(actor) boundsReads = boundsReads + 1; return bounds(actor) end
    item.rotation = {getYaw = function() poseReads = poseReads + 1; return 0 end, getPitch = function() return 0 end}
end
f:strike('NORMAL'); f:key(); f:flush(); press(f)
assert(count(f, 'CANDIDATE') == cfg.diagnostics.candidateLimit)
assert(boundsReads == cfg.diagnostics.candidateLimit and poseReads == cfg.diagnostics.candidateLimit * 2)
for _, distance in ipairs({100, 200, 300, 400}) do assert(contains(f, 'candidate-' .. distance .. '"')) end
for _, distance in ipairs({500, 900, 1500}) do assert(not contains(f, 'candidate-' .. distance .. '"')) end
assert(#f.hits == 0 and #f.queue == 0)
report('PASS: actual Hit snapshots retain only bounded nearest candidates inside the diagnostic radius, independently of enumeration order')

-- Explicit reports bypass the automatic debug gate without causing the ordinary
-- per-swing log to resume. The module environment models that live master gate.
f = fixture()
getfenv(f.assist.engineHandlers.onFrame).requiemDebugEnabled = function() return false end
f.logs = {}
miss(f, 'logging-disabled', 0, 80)
assert(#f.logs == 0 and #f.manualLogs == 0)
press(f)
assert(#f.logs == 0 and count(f, 'MARK') == 1 and count(f, 'SWING') == 1)
assert(f.messages[#f.messages].key == 'MeleeContactMarkSaved')
report('PASS: manually requested evidence remains available with automatic debug logging disabled')

-- Holding, menu and paused presses are consumed immediately, never deferred to
-- returning gameplay. Another released/pressed edge is required for a report.
f = fixture(); miss(f, 'menu-input', 0, 80)
f.uiMode = 'Inventory'; f.markHeld = true; f:contactFrame()
f.uiMode = nil; f:contactFrame()
assert(#f.manualLogs == 0)
f.markHeld = false; f:contactFrame()
f.paused = true; f.markHeld = true; f:contactFrame()
f.paused = false; f:contactFrame()
assert(#f.manualLogs == 0)
press(f)
assert(count(f, 'MARK') == 1)
f.now = f.now + 1; f:contactFrame(); f:contactFrame()
assert(count(f, 'MARK') == 1, 'held F8 repeated the diagnostic mark')
press(f)
assert(count(f, 'MARK') == 2 and f.messages[#f.messages].params.id == 2)

f = model.fixture(); f.markHeld = true; f:contactFrame()
assert(#f.manualLogs == 0, 'initially held key generated an unsolicited mark')
f = fixture(); miss(f, 'custom-binding', 0, 80)
f.bindings[common.meleeContactMarkBindingSettingKey] = {key = 'custom-key'}
f.markHeld = true; f:contactFrame()
assert(#f.manualLogs == 0, 'fallback F8 stayed active after the action was rebound')
f.customMarkHeld = true; f:contactFrame()
assert(count(f, 'MARK') == 1 and f.messages[#f.messages].key == 'MeleeContactMarkSaved')
report('PASS: edge-triggered F8/custom binding suppresses initial held keys, repeat holds, menus and paused presses without deferred marks')

-- Marking during the visible travelling swing requests its later exact Hit
-- report, without replaying or advancing the animation/contact state.
f = fixture(); target = f:target('pending-hit', 0, 80)
local active = f:strike('NORMAL')
press(f)
assert(count(f, 'MARK') == 1 and count(f, 'SWING') == 0 and #f.hits == 0)
assert(f.messages[#f.messages].key == 'MeleeContactMarkPending')
assert(contains(f, '"pendingSerial":' .. string.format('%.6f', active.serial)))
f.now = f.now + .3; f:key(); f:flush()
assert(count(f, 'SWING') == 1 and contains(f, '"afterMark":true') and contains(f, '"reason":"reach"'))
assert(#f.hits == 0)
f:key(); assert(count(f, 'SWING') == 1)
report('PASS: a mark before Hit follows the active serial once and retains its actual later rejection without forcing an attack')

-- Current save/load keeps mark numbering but never restores transient poses or
-- an unfinished follow-up. The attack owner also loads its current empty state.
local saved = f.assist.engineHandlers.onSave()
assert(saved.diagnosticMarkSerial == 1)
f:reset(); f.assist.engineHandlers.onLoad(saved)
f.manualLogs, f.messages = {}, {}
f:contactFrame() -- Still-held key after load is consumed.
assert(#f.manualLogs == 0)
press(f)
assert(#f.manualLogs == 0 and f.messages[#f.messages].key == 'MeleeContactMarkEmpty')
f.markHeld = false; f:contactFrame()
f:strike('NORMAL'); f:key(); f:flush()
press(f)
assert(count(f, 'MARK') == 1 and f.messages[#f.messages].params.id == 2)
report('PASS: current save/load preserves mark IDs and clears history/held-input follow-ups without replaying old attacks')

-- These synthetic Combat callbacks model final acceptance/damage, not native HP
-- application. They exercise the real victim wrapper and player event delivery.
local function healthModel(f, target)
    target.health = 100
    f.modules['openmw.types'].Actor.stats.dynamic.health = function(actor)
        return {current = actor.health}
    end
end
f = fixture(); target = f:target('combat-cancelled', 0, 40); healthModel(f, target)
local baseCombat = f.modules['openmw.interfaces'].Combat.onHit
f.modules['openmw.interfaces'].Combat.onHit = function(attack)
    attack.successful = false; attack.damage.health = 0; attack.requiemAvoidanceResolved = true
    return baseCombat(attack)
end
f:strike('NORMAL'); f:key()
press(f) -- User marks before the queued victim dispatch has answered.
assert(contains(f, '"outcome":"CONTACT"') and count(f, 'RESULT') == 0)
f:flush()
assert(count(f, 'RESULT') == 1 and contains(f, '"stage":"cancelled"'))
assert(contains(f, '"successful":false') and contains(f, '"damageHealth":0.000000'))
assert(contains(f, '"healthBefore":100.000000') and contains(f, '"healthAfter":100.000000'))
assert(contains(f, '"avoidanceResolved":true') and #f.hits == 1 and target.health == 100)
report('PASS: marked geometric contact receives a read-only final cancelled/zero-damage outcome through the real victim wrapper and player event')

f = fixture(); target = f:target('combat-zero-damage', 0, 40); healthModel(f, target)
baseCombat = f.modules['openmw.interfaces'].Combat.onHit
f.modules['openmw.interfaces'].Combat.onHit = function(attack)
    attack.damage.health = 0
    return baseCombat(attack)
end
f:strike('NORMAL'); f:key(); f:flush()
assert(#f.manualLogs == 0, 'an unmarked resolved contact printed a result automatically')
press(f)
assert(contains(f, '"outcome":"CONTACT"') and contains(f, '"stage":"resolved"'))
assert(contains(f, '"successful":true') and contains(f, '"damageHealth":0.000000'))
assert(contains(f, '"healthAfter":100.000000') and count(f, 'RESULT') == 0)
report('PASS: a final successful zero-damage Combat result stays distinct from both geometric miss and cancelled contact')

f = fixture(); target = f:target('deferred-enchantment', 0, 40); healthModel(f, target)
baseCombat = f.modules['openmw.interfaces'].Combat.onHit
f.modules['openmw.interfaces'].Combat.onHit = function(attack)
    if attack.requiemMeleeCommitted then
        attack.requiemMeleePending = nil; attack.successful = true
        attack.damage.health = 30; target.health = target.health - attack.damage.health
    else attack.requiemMeleePending = true; attack.successful = false end
    return baseCombat(attack)
end
f:strike('NORMAL'); f:key(); f:flush()
assert(#f.manualLogs == 0 and #f.hits == 1 and target.health == 100)
press(f)
assert(contains(f, '"stage":"pending-enchantment"') and contains(f, '"pendingEnchantment":true'))
assert(count(f, 'RESULT') == 0)
local resumed = f.hits[1].attack
resumed.requiemMeleeCommitted = true
target.adapter.observeCombat(target, resumed)
assert(count(f, 'RESULT') == 1 and contains(f, '"stage":"resolved"'))
assert(contains(f, '"committed":true') and contains(f, '"damageHealth":30.000000'))
assert(contains(f, '"healthBefore":100.000000') and contains(f, '"healthAfter":70.000000'))
assert(target.health == 70 and #f.hits == 2 and #f.queue == 0)
report('PASS: a marked deferred enchanted contact follows through the shared Combat wrapper to its final committed result without an extra physical contact')

f = fixture(); target = f:target('combat-error', 0, 40); healthModel(f, target)
f.combatError = true
f:strike('NORMAL'); f:key(); f:flush(); press(f)
assert(contains(f, '"stage":"combat-error"') and contains(f, 'later Combat rejection'))
assert(target.health == 100 and #f.hits == 1 and #f.queue == 0)
report('PASS: Combat exceptions remain consumed gameplay errors and are preserved as diagnostic results instead of geometric misses')
