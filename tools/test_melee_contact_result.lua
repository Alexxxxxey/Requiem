-- Read-only, exact-contact diagnostics around the actual victim adapter and
-- asynchronous enchantment owner. OpenMW damage/scheduling are modeled.
local function loadModule(path, modules)
    local chunk = assert(loadfile(path))
    setfenv(chunk, setmetatable({require = function(name)
        return assert(modules[name], name)
    end}, {__index = _G}))
    return chunk()
end
local function fixture()
    local f = {events = {}, calls = 0, healthReads = 0, errors = {}, mode = 'damage'}
    local Player, NPC = {}, {}
    local actor = {id = 'player', type = Player}
    local victim = {id = 'victim', type = NPC, health = 100}
    actor.object, victim.object = actor, victim
    function actor:isValid() return true end
    function victim:isValid() return true end
    function actor:sendEvent(name, data)
        if f.eventError then error('diagnostic transport unavailable') end
        f.events[#f.events + 1] = {name = name, data = data}
    end
    local cell = {isInSameSpace = function() return true end}
    actor.cell, victim.cell = cell, cell
    local weapon = {id = 'blade', recordId = 'blade', isValid = function() return true end}
    local record = {id = 'blade', chopMinDamage = 10, chopMaxDamage = 10}
    local cfg = {enabled = true, recentHitLimit = 16, preparationTimeoutSeconds = 2,
        effectUpdateFrames = 2, diagnostics = {enabled = true}}
    local Combat = {ATTACK_SOURCE_TYPES = {Melee = 'melee', Ranged = 'ranged'},
        ATTACK_TYPES = {Chop = 0, Slash = 1, Thrust = 2}}
    local types = {Player = Player, Weapon = {record = function() return record end},
        Actor = {objectIsInstance = function(value) return value == actor or value == victim end,
            isDead = function() return false end,
            activeEffects = function() return {getEffect = function() return nil end} end,
            stats = {attributes = {strength = function() return {modified = 30} end},
                dynamic = {health = function(value)
                    f.healthReads = f.healthReads + 1
                    if f.healthError then error('stats unavailable') end
                    return {current = value.health}
                end}}}}
    Player.objectIsInstance = function(value) return value.type == Player end
    local rules = {ownsPhysicalContact = function() return true end,
        source = function() end, meleeSource = function()
            if f.mode == 'enchant' then return record, {}, {generic = true} end
        end}
    local modules = {
        ['openmw.core'] = {isWorldPaused = function() return false end,
            getGMST = function(key)
                return assert(({fDamageStrengthBase = .5, fDamageStrengthMult = 1})[key], key)
            end},
        ['openmw.interfaces'] = {Combat = Combat}, ['openmw.types'] = types,
        ['scripts.Requiem.balance_config'] = {combat = {meleeContact = cfg,
            attackModes = {normalSyntheticStrength = .5, powerSyntheticStrength = 1}}},
        ['scripts.Requiem.bow_enchantments'] = rules,
        -- Automatic logging is off throughout this fixture.
        ['scripts.Requiem.debug_log'] = {enabled = function() return false end,
            print = function() error('automatic diagnostic log escaped master gate') end},
    }
    local adapter = loadModule('scripts/Requiem/charge_contact_fallback.lua', modules)
    modules['scripts.Requiem.charge_contact_fallback'] = adapter
    local bow = loadModule('scripts/Requiem/bow_enchantments_actor.lua', modules)
    function Combat.onHit(attack)
        f.calls = f.calls + 1
        if f.mode == 'error' then error(f.sentinel, 0) end
        if f.mode == 'passthrough' then return 'first', nil, 'third' end
        attack.requiemAvoidanceResolved = true
        if f.mode == 'cancel' then
            attack.successful, attack.damage.health = false, 0
        elseif f.mode == 'enchant' then
            if bow.observeHit(victim, attack) == false then return end
            attack.requiemWeaponSkillNotified = true
            victim.health = victim.health - attack.damage.health
        else
            attack.requiemWeaponSkillNotified = true
            victim.health = victim.health - attack.damage.health
        end
    end
    function f:attack(id)
        return {attacker = actor, weapon = weapon, sourceType = 'melee', successful = true,
            damage = {health = 10}, requiemOwnedMelee = true,
            requiemContactId = id or 'owned-melee:player:1'}
    end
    function f:diagnostics()
        local out = {}
        for _, event in ipairs(self.events) do
            if event.name == 'RequiemMeleeContactDiagnostic' then
                for _, value in pairs(event.data) do
                    assert(type(value) == 'number' or type(value) == 'boolean' or type(value) == 'string',
                        'diagnostic event retained a table or engine reference')
                end
                out[#out + 1] = event.data
            end
        end
        return out
    end
    f.actor, f.victim, f.weapon, f.cfg = actor, victim, weapon, cfg
    f.adapter, f.bow, f.Combat = adapter, bow, Combat
    return f
end

local resolved = fixture()
resolved.adapter.observeCombat(resolved.victim, resolved:attack())
local result = resolved:diagnostics()[1]
assert(resolved.calls == 1 and resolved.victim.health == 90 and resolved.healthReads == 2)
assert(result.stage == 'resolved' and result.contactId == 'owned-melee:player:1'
    and result.successful and result.damageHealth == 10 and result.healthBefore == 100
    and result.healthAfter == 90 and result.avoidanceResolved and result.weaponSkillNotified)

local cancelled = fixture(); cancelled.mode = 'cancel'
cancelled.adapter.observeCombat(cancelled.victim, cancelled:attack())
result = cancelled:diagnostics()[1]
assert(result.stage == 'cancelled' and not result.successful and result.damageHealth == 0
    and cancelled.victim.health == 100 and cancelled.calls == 1)

local async = fixture(); async.mode = 'enchant'
local attack = async:attack()
async.adapter.observeCombat(async.victim, attack)
result = async:diagnostics()[1]
assert(result.stage == 'pending-enchantment' and result.pendingEnchantment
    and async.calls == 1 and async.victim.health == 100)
async.bow.prepared(async.victim, {contactId = attack.requiemContactId,
    actor = async.actor, weapon = async.weapon, paid = false})
async.bow.update(async.victim, .016)
local outcomes = async:diagnostics()
assert(#outcomes == 2 and outcomes[2].stage == 'resolved'
    and outcomes[2].contactId == outcomes[1].contactId
    and not outcomes[2].pendingEnchantment and attack.requiemMeleeCommitted)
assert(async.calls == 2 and async.victim.health == 90,
    'diagnostic continuation duplicated, skipped or reordered physical damage')
async.bow.update(async.victim, .016)
assert(async.calls == 2 and #async:diagnostics() == 2)

local errors = fixture(); errors.mode = 'error'; errors.sentinel = {original = true}
local ok, err = pcall(errors.adapter.observeCombat, errors.victim, errors:attack())
assert(not ok and err == errors.sentinel and errors.calls == 1)
assert(errors:diagnostics()[1].stage == 'combat-error')
errors.eventError = true
ok, err = pcall(errors.adapter.observeCombat, errors.victim, errors:attack())
assert(not ok and err == errors.sentinel and errors.calls == 2,
    'failed report replaced the original Combat exception')

local statsMissing = fixture(); statsMissing.healthError = true
statsMissing.adapter.observeCombat(statsMissing.victim, statsMissing:attack())
result = statsMissing:diagnostics()[1]
assert(result.stage == 'resolved' and result.healthBefore == nil and result.healthAfter == nil
    and statsMissing.calls == 1 and statsMissing.victim.health == 90)

for _, kind in ipairs({'disabled', 'foreign', 'wrong-id', 'creature', 'invalid-actor'}) do
    local f = fixture(); f.mode = 'passthrough'
    local a = f:attack()
    if kind == 'disabled' then f.cfg.diagnostics.enabled = false
    elseif kind == 'foreign' then a.requiemOwnedMelee = nil
    elseif kind == 'wrong-id' then a.requiemContactId = 'owned-melee:other-player:1'
    elseif kind == 'creature' then a.attacker = {type = {}, isValid = function() return true end}
    elseif kind == 'invalid-actor' then f.actor.isValid = function() return false end end
    local first, second, third = f.adapter.observeCombat(f.victim, a)
    assert(first == 'first' and second == nil and third == 'third', kind)
    assert(f.calls == 1 and f.healthReads == 0 and #f.events == 0, kind)
end
local returns = fixture(); returns.mode = 'passthrough'
local first, second, third = returns.adapter.observeCombat(returns.victim, returns:attack())
assert(first == 'first' and second == nil and third == 'third' and returns.calls == 1)

local admission = fixture()
local receipt = {serial = 1, attacker = admission.actor, weapon = admission.weapon,
    weaponId = 'blade', contactId = 'owned-melee:player:1', attackType = 'Chop', mode = 'NORMAL',
    rawCharge = .5, hitPos = {x = 0, y = 0, z = 0}}
assert(admission.adapter.onFallback(admission.victim, receipt))
assert(admission.calls == 1 and #admission:diagnostics() == 1)
assert(not admission.adapter.onFallback(admission.victim, receipt))
assert(admission.calls == 1 and #admission:diagnostics() == 1, 'ACK replayed a receipt')

print('PASS: exact player melee diagnostic ACK with automatic logs off, resolved/cancelled/pending-to-resume/error, optional read-only HP/scalars, isolated report failure, unchanged single Combat calls/returns/errors, foreign-route silence and receipt dedup; native gameplay UNTESTED')
