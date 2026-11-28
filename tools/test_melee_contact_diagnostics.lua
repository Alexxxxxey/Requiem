-- The recorder is deliberately isolated from OpenMW: marking a perceived miss
-- must preserve the original Hit-time evidence without retaining live actors.
local diagnostics = require('scripts.Requiem.melee_contact_diagnostics')

local function fixture(overrides)
    local f = {time = 0, lines = {}, cfg = {enabled = true, historySeconds = 8,
        historyLimit = 8, markCooldownSeconds = .35, followupSeconds = 1}}
    for key, value in pairs(overrides or {}) do f.cfg[key] = value end
    f.api = diagnostics.new(f.cfg, function() return f.time end,
        function(line) f.lines[#f.lines + 1] = line end)
    function f.clear() f.lines = {} end
    function f.contains(fragment)
        for _, line in ipairs(f.lines) do
            if line:find(fragment, 1, true) then return true end
        end
        return false
    end
    function f.count(kind)
        local total = 0
        for _, line in ipairs(f.lines) do
            if line:find('[Requiem:MeleeMark] ' .. kind .. ' ', 1, true) == 1 then total = total + 1 end
        end
        return total
    end
    return f
end
local function swing(serial, gap)
    return {serial = serial, weapon = 'steel spear', outcome = 'MISS',
        candidates = {{object = 'actor:@0x2', position = {x = 4, y = 120, z = 16},
            reason = 'reach', gap = gap or 117.04,
            samples = {{from = {x = 0, y = 0, z = 65}, casts = {{object = 'actor:@0x2'}}}}}}}
end

-- No print setting or global print function participates in this explicitly
-- requested report. Records themselves are silent, including nested evidence.
local f = fixture()
local snapshot = swing(41)
f.api.record(snapshot)
assert(#f.lines == 0, 'recording a swing printed an unsolicited report')
snapshot.serial = 999
snapshot.candidates[1].gap = 999
snapshot.candidates[1].position.y = 999
snapshot.candidates[1].samples[1].from.z = 999
snapshot.candidates[1].samples[1].casts[1].object = 'changed live actor'
snapshot.candidates[2] = {object = 'new live actor'}
f.time = .5
local originalPrint = print
_G.print = function() error('diagnostic report depends on global print instead of its injected emitter') end
local marked = f.api.mark({activeSerial = 41, paused = false, player = {x = 10, y = 20, z = 30}})
_G.print = originalPrint
assert(marked.id == 1 and marked.count == 1 and marked.pendingSerial == nil)
assert(f.count('MARK') == 1 and f.count('SWING') == 1 and f.count('CANDIDATE') == 1)
assert(f.contains('"serial":41.000000') and f.contains('"gap":117.040000'))
assert(f.contains('"position":{"x":4.000000,"y":120.000000,"z":16.000000}'))
assert(f.contains('"from":{"x":0.000000,"y":0.000000,"z":65.000000}'))
assert(not f.contains('999.000000') and not f.contains('changed live actor') and not f.contains('new live actor'))
assert(f.contains('"age":0.500000') and f.contains('"afterMark":false'))
assert(f.contains('"activeSerial":41.000000') and f.contains('"paused":false'))
print('PASS: silent recording deeply snapshots Hit-time evidence; explicit marking uses only its injected emitter and includes current context')

-- Repeated presses do not flood the log or consume IDs. A subsequent report can
-- still refer to exactly the same swing, using its own stable mark ID.
local previousLines = #f.lines
local denied, why = f.api.mark({activeSerial = 41})
assert(not denied and why == 'cooldown' and #f.lines == previousLines and f.api.save() == 1)
f.time = 1
marked = f.api.mark({activeSerial = 41})
assert(marked.id == 2 and marked.count == 1 and not marked.pendingSerial)
assert(f.contains('"mark":2.000000'))
print('PASS: marking cooldown suppresses duplicate reports without consuming stable IDs')

f = fixture()
for serial = 1, 10 do
    f.time = serial * .1
    f.api.record(swing(serial))
end
assert(#f.lines == 0)
marked = f.api.mark({})
assert(marked.count == 8 and f.count('SWING') == 8 and f.count('CANDIDATE') == 8)
assert(not f.contains('"serial":1.000000') and not f.contains('"serial":2.000000'))
assert(f.contains('"serial":3.000000') and f.contains('"serial":10.000000'))
f.clear()
f.time = 10
denied, why = f.api.mark({})
assert(not denied and why == 'empty' and #f.lines == 0 and f.api.save() == 1)

f = fixture()
f.api.record(swing(1))
f.time = 8
assert(f.api.mark({}).count == 1, 'history should retain evidence exactly at the configured boundary')
f.time = 8.36
denied, why = f.api.mark({})
assert(not denied and why == 'empty')
f = fixture()
f.time = 4; f.api.record(swing(1)); f.time = 3
denied, why = f.api.mark({})
assert(not denied and why == 'empty', 'clock reversal kept future evidence in the current history')
print('PASS: ring capacity, age boundary, stale history and backwards time bound retained evidence')

-- The key may be pressed while the visible swing is still travelling. Only its
-- exact serial may add one requested follow-up, and only inside the time window.
f = fixture()
marked = f.api.mark({activeSerial = 77, weapon = 'spear'})
assert(marked.id == 1 and marked.count == 0 and marked.pendingSerial == 77)
assert(f.count('MARK') == 1 and f.count('SWING') == 0)
f.time = .3; f.api.record(swing(76))
assert(f.count('SWING') == 0, 'another swing was attached to the pending mark')
f.time = .6; f.api.record(swing(77))
assert(f.count('SWING') == 1 and f.count('CANDIDATE') == 1)
assert(f.contains('"afterMark":true') and f.contains('"mark":1.000000') and f.contains('"serial":77.000000'))
f.time = .8; f.api.record(swing(77))
assert(f.count('SWING') == 1, 'pending serial emitted more than once')

f = fixture()
f.api.mark({activeSerial = 80})
f.time = 1; f.api.record(swing(80))
assert(f.count('SWING') == 1, 'follow-up at the exact configured boundary was lost')
f = fixture()
f.api.mark({activeSerial = 81})
f.time = 1.01; f.api.record(swing(81))
assert(f.count('SWING') == 0, 'late Hit was attached to an expired user mark')
assert(f.api.mark({activeSerial = 81}).pendingSerial == nil,
    'a swing already in history was incorrectly scheduled for a second follow-up')
print('PASS: a pre-contact mark follows only its exact active serial once and expires at the configured deadline')

-- Loading a current save retains report numbering, never an old pose/history or
-- an unfinished report. This is state persistence, not a legacy-save migration.
f = fixture()
f.api.record(swing(1))
f.api.mark({activeSerial = 2})
local saved = f.api.save()
assert(type(saved) == 'number' and saved == 1)
f.api.load(saved)
f.clear()
f.time = .1; f.api.record(swing(2))
assert(#f.lines == 0, 'loading retained a pending follow-up')
marked = f.api.mark({})
assert(marked.id == 2 and marked.count == 1, 'load retained history/cooldown or reset the saved mark ID')
f.api.load(9)
f.clear()
denied, why = f.api.mark({})
assert(not denied and why == 'empty' and #f.lines == 0)
f.api.record(swing(20)); assert(f.api.mark({}).id == 10)
print('PASS: save/load preserves only mark numbering and clears all transient evidence, pending reports and cooldown')

f = fixture({enabled = false})
f.api.record(swing(1))
denied, why = f.api.mark({activeSerial = 1})
assert(not denied and why == 'disabled' and #f.lines == 0 and f.api.save() == 0)
f.cfg.enabled = true
denied, why = f.api.mark({})
assert(not denied and why == 'empty', 'disabled recording retained evidence')
print('PASS: the diagnostics switch disables history and user reports without touching numbering')

-- Reports are single-line JSON even for localized/debug strings containing
-- control characters. Invalid numbers have explicit JSON null representations.
f = fixture()
snapshot = swing(1)
snapshot.weapon = 'меч "Жадность"\\model\nline\r\t' .. string.char(0, 1, 31)
snapshot.finite = 1.25
snapshot.nan, snapshot.positiveInfinity, snapshot.negativeInfinity = 0 / 0, math.huge, -math.huge
f.api.record(snapshot)
f.api.mark({label = 'кнопка\n"F8"'})
assert(f.contains('меч \\"Жадность\\"\\\\model\\u000aline\\u000d\\u0009\\u0000\\u0001\\u001f'))
assert(f.contains('"nan":null') and f.contains('"positiveInfinity":null') and f.contains('"negativeInfinity":null'))
assert(f.contains('"finite":1.250000') and f.contains('кнопка\\u000a\\"F8\\"'))
for _, line in ipairs(f.lines) do
    assert(not line:find('[%z\1-\31]'), 'JSON report contains an unescaped line break/control character')
end
print('PASS: localized quotes, backslashes and control characters stay escaped on one line; non-finite numeric evidence encodes as null')

-- Geometric contact is distinct from the victim's final Combat outcome. An ACK
-- received before the user marks a swing is retained silently and copied deeply.
f = fixture()
snapshot = swing(12); snapshot.contactId = 'owned-melee:player:12'; snapshot.outcome = 'CONTACT'
f.api.record(snapshot)
local outcome = {contactId = snapshot.contactId, stage = 'resolved', successful = false,
    damage = {health = 0, fatigue = 4, magicka = 0}, healthBefore = 100, healthAfter = 100}
f.api.resolve(outcome)
assert(#f.lines == 0, 'an unmarked victim outcome printed automatically')
outcome.damage.health, outcome.healthAfter = 999, -999
f.api.mark({})
assert(f.contains('"outcome":"CONTACT"') and f.contains('"stage":"resolved"'))
assert(f.contains('"successful":false') and f.contains('"healthAfter":100.000000'))
assert(f.contains('"damage":{"fatigue":4.000000,"health":0.000000,"magicka":0.000000}'))
assert(not f.contains('999.000000') and f.count('RESULT') == 0)
print('PASS: geometric contact retains a silent immutable final Combat outcome, including rejected/zero-HP damage')

-- Marking a contact whose enchanted effect is still pending allows only that
-- explicitly requested contact to report its eventual result. Later user marks
-- own the report ID, and a terminal result stops automatic follow-up output.
f = fixture()
snapshot = swing(21); snapshot.contactId = 'owned-melee:player:21'
f.api.record(snapshot); f.api.mark({})
f.api.resolve({contactId = 'another-contact', stage = 'resolved', successful = true})
f.api.resolve({contactId = snapshot.contactId, stage = 'pending-enchantment',
    successful = true, damage = {health = 30}})
assert(f.count('RESULT') == 1 and f.contains('"stage":"pending-enchantment"'))
f.time = .4; f.api.mark({})
f.clear()
f.api.resolve({contactId = snapshot.contactId, stage = 'resolved', successful = true,
    damage = {health = 30}, healthBefore = 100, healthAfter = 70})
assert(f.count('RESULT') == 1 and f.contains('"mark":2.000000') and not f.contains('"mark":1.000000'))
f.api.resolve({contactId = snapshot.contactId, stage = 'resolved', successful = true,
    damage = {health = 30}, healthBefore = 100, healthAfter = 70})
assert(f.count('RESULT') == 1, 'a terminal ACK repeated the requested result report')
for _, invalid in ipairs({false, 'invalid', {}, {contactId = 21}}) do f.api.resolve(invalid) end
assert(f.count('RESULT') == 1)
print('PASS: pending enchanted contacts follow exact contact IDs under the latest user mark; terminal/unknown/malformed ACKs cannot repeat result output')

f = fixture()
f.api.mark({activeSerial = 31})
snapshot = swing(31); snapshot.contactId = 'owned-melee:player:31'
f.time = .2; f.api.record(snapshot)
f.api.resolve({contactId = snapshot.contactId, stage = 'combat-error', combatError = 'handler error',
    successful = false})
assert(f.count('SWING') == 1 and f.count('RESULT') == 1 and f.contains('"stage":"combat-error"'))
assert(f.contains('"mark":1.000000') and f.contains('"serial":31.000000'))

f = fixture({historyLimit = 1})
snapshot = swing(40); snapshot.contactId = 'owned-melee:player:40'
f.api.record(snapshot); f.api.mark({}); f.clear()
f.api.record(swing(41))
f.api.resolve({contactId = snapshot.contactId, stage = 'resolved'})
assert(#f.lines == 0, 'an evicted contact retained a pending result subscription')
snapshot = swing(42); snapshot.contactId = 'owned-melee:player:42'
f.time = .4; f.api.record(snapshot); f.api.mark({}); f.clear()
f.time = 9
f.api.resolve({contactId = snapshot.contactId, stage = 'resolved'})
assert(#f.lines == 0, 'an aged contact retained a pending result subscription')
snapshot = swing(43); snapshot.contactId = 'owned-melee:player:43'
f.api.record(snapshot); f.api.mark({}); f.clear(); f.api.load(f.api.save())
f.api.resolve({contactId = snapshot.contactId, stage = 'resolved'})
assert(#f.lines == 0, 'load retained a pending victim-result subscription')

f = fixture()
snapshot = swing(44); snapshot.contactId = 'owned-melee:player:44'
f.api.record(snapshot); f.api.mark({}); f.clear(); f.cfg.enabled = false
f.api.resolve({contactId = snapshot.contactId, stage = 'resolved'})
assert(#f.lines == 0)
print('PASS: pre-Hit marks include Combat failures; capacity/age/load/config boundaries also bound outstanding result follow-ups')
