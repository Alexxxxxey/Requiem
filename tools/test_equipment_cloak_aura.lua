-- Actual common Cloak owner and exact equipped provider. Victim damage/healing
-- is covered separately; this fixture queues outgoing native-shaped events.
local report = print
local balance = require('scripts.Requiem.balance_config')
local cfg = balance.destructionCloaks
local equipmentCfg = balance.equipmentAuras
local profile = assert(equipmentCfg.profiles.vampiric)
local poisonProfile = assert(equipmentCfg.profiles.ebonyMail)
assert(profile.wearerVisual == false, 'Vampiric wearer particles must be disabled by default')
local radius = cfg.radiusFeet * balance.detectLife.unitsPerFoot
local function near(a, b)
    assert(type(a) == 'number' and math.abs(a - b) < 1e-7,
        tostring(a) .. ' ~= ' .. tostring(b))
end
local function copy(value)
    local result = {}
    for key, entry in pairs(value) do result[key] = entry end
    return result
end

local vector = {}
vector.__sub = function(a, b)
    return setmetatable({x = a.x - b.x, y = a.y - b.y, z = a.z - b.z}, vector)
end
vector.__index = {length = function(a)
    return math.sqrt(a.x * a.x + a.y * a.y + a.z * a.z)
end}
local function point(x, y, z)
    return setmetatable({x = x or 0, y = y or 0, z = z or 0}, vector)
end

local function fixture(role)
    local Player, NPC, Creature = {}, {}, {}
    local types = {Player = Player, NPC = NPC, Creature = Creature}
    local counters = {scans = 0, equipment = 0, threat = 0, ai = 0}
    local paused, activeSerial = false, 0
    local records, enchantments, observations = {}, {}, {}
    local targets, actors, added, removed = {}, {}, {}, {}
    local function actor(id, x, kind)
        local value = {id = id, recordId = id, type = kind or NPC,
            actor = true, position = point(x), space = 'exterior',
            valid = true, dead = false, equipment = {}, events = {},
            health = {base = 100, modifier = 0, current = 50}}
        function value:isValid() return self.valid end
        function value:sendEvent(name, data)
            self.events[#self.events + 1] = {name = name, data = data}
        end
        return value
    end
    local kind = role == 'player' and Player or role == 'npc' and NPC or Creature
    local owner = actor('owner-' .. role, 0, kind)
    owner.object = owner
    owner.cell = {isInSameSpace = function(_, target)
        return target.space == owner.space
    end}
    owner.nativeRecord = {isBiped = role == 'biped'}
    local function isType(expected, value)
        return value ~= nil and value.type == expected
    end
    Player.objectIsInstance = function(value) return isType(Player, value) end
    NPC.objectIsInstance = function(value)
        return isType(Player, value) or isType(NPC, value)
    end
    Creature.objectIsInstance = function(value) return isType(Creature, value) end
    Creature.record = function(value) return value.nativeRecord end
    NPC.stats = {skills = {destruction = function()
        assert(role ~= 'animal', 'Animal entered caster stats')
        return {base = 0}
    end}}
    local active = setmetatable({}, {__index = {
        add = function(list, entry)
            activeSerial = activeSerial + 1
            entry.activeSpellId = activeSerial
            list[#list + 1] = entry
        end,
        remove = function(list, id)
            for index = #list, 1, -1 do
                if list[index].activeSpellId == id then table.remove(list, index) end
            end
        end,
    }})
    local slots = {LeftRing = 16, RightRing = 17, Amulet = 18, Cuirass = 1, Helmet = 0}
    types.Actor = {
        EQUIPMENT_SLOT = slots,
        objectIsInstance = function(value) return value and value.actor == true end,
        isDead = function(value) return value.dead end,
        getEquipment = function(value)
            counters.equipment = counters.equipment + 1
            return value.equipment
        end,
        activeSpells = function() return active end,
        activeEffects = function() return {getEffect = function() return {magnitude = 0} end} end,
        stats = {dynamic = {health = function(value) return value.health end}},
    }
    types.Clothing = {
        TYPE = {Ring = 8, Amulet = 9},
        objectIsInstance = function(item) return item.clothing == true end,
        record = function(item) return records[item.recordId] end,
    }
    types.Armor = {
        TYPE = {Cuirass = 1, Helmet = 0},
        objectIsInstance = function(item) return item.armor == true end,
        record = function(item) return records[item.recordId] end,
    }
    types.Static = {record = function(id)
        assert(id, 'Missing native hitStatic')
        return {model = id .. '.nif'}
    end}
    local interfaces = {
        RequiemThreat = {getObserverState = function(value)
            assert(role == 'player', 'NPC aura queried player-specific Threat')
            counters.threat = counters.threat + 1
            return observations[value.id]
        end},
        AI = {getTargets = function(packageType)
            assert(role ~= 'player', 'Player aura used NPC Combat targets')
            assert(packageType == 'Combat')
            counters.ai = counters.ai + 1
            return targets
        end},
        RequiemActorPerks = {isActive = function() return false end},
    }
    local core = {
        isWorldPaused = function() return paused end,
        magic = {ENCHANTMENT_TYPE = {ConstantEffect = 3}, RANGE = {Self = 0},
            enchantments = {records = enchantments},
            effects = {records = {
                fireshield = {hitStatic = 'VFX_FireShield', particle = 'fire'},
                frostshield = {hitStatic = 'VFX_FrostShield', particle = 'frost'},
                lightningshield = {hitStatic = 'VFX_LightningShield', particle = 'shock'},
                absorbhealth = {hitStatic = 'VFX_AbsorbHealth', particle = 'absorb'},
                poison = {hitStatic = 'VFX_Poison', particle = 'poison'},
            }}},
    }
    local function enchantment(aura)
        return {type = 3, effects = {{id = aura.markerEffectId, range = 0,
            area = 0, duration = 0, magnitudeMin = aura.healthDps, magnitudeMax = aura.healthDps}}}
    end
    for _, aura in pairs(equipmentCfg.profiles) do
        for _, recordId in ipairs(aura.recordIds) do
            records[recordId] = {type = aura.sourceType, enchant = aura.enchantmentId}
        end
        enchantments[aura.enchantmentId] = enchantment(aura)
    end
    local nearby = setmetatable({}, {__index = function(_, key)
        if key == 'actors' then
            counters.scans = counters.scans + 1
            return actors
        end
        if key == 'castRay' then error('Cloak unexpectedly added LOS checks') end
    end})
    local animation = {
        addVfx = function(value, model, options)
            assert(value == owner)
            added[#added + 1] = {model = model, options = options}
        end,
        removeVfx = function(value, id)
            assert(value == owner)
            removed[#removed + 1] = id
        end,
    }
    for _, name in ipairs({'ward_actor_rules', 'equipment_aura_sources',
        'elemental_hostility', 'elemental_caster_profile', 'pure_bonuses'}) do
        package.loaded['scripts.Requiem.' .. name] = nil
    end
    package.loaded['openmw.self'] = owner
    package.loaded['openmw.types'] = types
    package.loaded['openmw.core'] = core
    if role == 'animal' then
        package.loaded['openmw.interfaces'] = nil
        package.loaded['openmw.nearby'] = nil
        package.loaded['openmw.animation'] = nil
    else
        package.loaded['openmw.interfaces'] = interfaces
        package.loaded['openmw.nearby'] = nearby
        package.loaded['openmw.animation'] = animation
    end
    local function forbiddenPlayerApi() error('Shared aura loaded a Player-only API') end
    package.loaded['openmw.input'], package.loaded['openmw.ui'], package.loaded['openmw.storage'] = nil, nil, nil
    package.preload['openmw.input'] = forbiddenPlayerApi
    package.preload['openmw.ui'] = forbiddenPlayerApi
    package.preload['openmw.storage'] = forbiddenPlayerApi
    local cloak = dofile('scripts/Requiem/elemental_cloak_player.lua')
    local sources = role ~= 'animal' and require('scripts.Requiem.equipment_aura_sources') or nil
    local function ring(id)
        local item = {id = id or 'ring-copy', recordId = profile.recordId,
            count = 1, valid = true, clothing = true, parentContainer = owner.object}
        function item:isValid() return self.valid end
        return item
    end
    local function cuirass(id, recordId)
        local item = {id = id or 'ebony-copy', recordId = recordId or poisonProfile.recordId,
            count = 1, valid = true, armor = true, parentContainer = owner.object}
        function item:isValid() return self.valid end
        return item
    end
    return {
        cloak = cloak, sources = sources, owner = owner, actor = actor,
        types = types, slots = slots, counters = counters, records = records,
        enchantments = enchantments, observations = observations, targets = targets,
        actors = actors, added = added, removed = removed, active = active,
        ring = ring, cuirass = cuirass, enchantment = enchantment, interfaces = interfaces,
        update = function(dt) cloak.engineHandlers.onUpdate(dt) end,
        pause = function(value) paused = value end,
        accept = function(hit, changes)
            local data = {hitId = hit.hitId, victim = hit.victim,
                spellId = hit.spellId, amount = hit.damage}
            for key, value in pairs(changes or {}) do data[key] = value end
            return cloak.interface.acceptHealthTransfer(data)
        end,
    }
end

local function equipmentHits(actor)
    local result = {}
    for _, event in ipairs(actor.events) do
        assert(event.name == 'RequiemElementalStreamHit')
        if event.data.spellId == profile.hitSpellId then
            local hit = copy(event.data)
            hit.victim = actor
            result[#result + 1] = hit
        end
    end
    return result
end
local function enemy(f, id, distance, kind)
    local target = f.actor(id, distance or 100, kind)
    f.observations[id] = {state = 'COMBAT'}
    f.targets[#f.targets + 1] = target
    f.actors[#f.actors + 1] = target
    return target
end
local function equip(f, slot)
    local item = f.ring()
    f.owner.equipment[slot or f.slots.LeftRing] = item
    return item
end

-- Registration includes creatures, so ordinary animals must stop before any
-- local scenery, animation, targeting, equipment or caster imports/handlers.
do
    local previous = {}
    for _, name in ipairs({'openmw.nearby', 'openmw.animation', 'openmw.interfaces',
        'scripts.Requiem.elemental_hostility', 'scripts.Requiem.elemental_caster_profile',
        'scripts.Requiem.equipment_aura_sources'}) do
        previous[name] = package.preload[name]
        package.loaded[name] = nil
        package.preload[name] = function() error('Animal loaded full aura owner: ' .. name) end
    end
    local f = fixture('animal')
    assert(next(f.cloak) == nil)
    assert(f.counters.scans == 0 and f.counters.equipment == 0)
    for name, value in pairs(previous) do package.preload[name] = value end
    for _, name in ipairs({'openmw.nearby', 'openmw.animation', 'openmw.interfaces',
        'scripts.Requiem.elemental_hostility', 'scripts.Requiem.elemental_caster_profile',
        'scripts.Requiem.equipment_aura_sources'}) do package.preload[name] = nil end
end

-- Native slot/type/private ENCH/instance/ownership authentication has no stance
-- requirement. A marker elsewhere or a museum clone cannot grant the source.
for _, role in ipairs({'player', 'npc', 'biped'}) do
    local f = fixture(role)
    for _, slot in ipairs({f.slots.LeftRing, f.slots.RightRing}) do
        local item = equip(f, slot)
        local source, resolved = f.sources.find(f.owner)
        assert(source.item == item and source.slot == slot and source.key == 'vampiric')
        assert(resolved == profile and f.sources.validate(f.owner, source))
        f.owner.equipment = {}
        assert(not f.sources.validate(f.owner, source))
    end
    local item = equip(f)
    local source = assert(f.sources.find(f.owner))
    f.owner.equipment[f.slots.LeftRing] = f.ring('replacement-instance')
    assert(not f.sources.validate(f.owner, source), 'Same record replaced exact source instance')
    f.owner.equipment[f.slots.LeftRing] = item
    local originalRecord = copy(f.records[profile.recordId])
    local cases = {
        function() item.valid = false end,
        function() item.count = 0 end,
        function() item.clothing = false end,
        function() item.parentContainer = {} end,
        function() item.recordId = 'ring_vampiric_unique_x' end,
        function() f.records[profile.recordId].type = f.types.Clothing.TYPE.Amulet end,
        function() f.records[profile.recordId].enchant = 'foreign_enchantment' end,
        function() f.enchantments[profile.enchantmentId].type = 2 end,
        function() f.enchantments[profile.enchantmentId] = nil end,
        function() f.owner.equipment = {[f.slots.Amulet] = item} end,
    }
    for _, change in ipairs(cases) do
        item.valid, item.count, item.clothing = true, 1, true
        item.recordId, item.parentContainer = profile.recordId, f.owner.object
        f.records[profile.recordId] = copy(originalRecord)
        f.enchantments[profile.enchantmentId] = f.enchantment(profile)
        f.owner.equipment = {[f.slots.LeftRing] = item}
        change()
        assert(not f.sources.find(f.owner), role .. ' accepted invalid equipped source')
        assert(not f.sources.validate(f.owner, source))
    end
end
report('PASS: actual equipped aura provider authenticates Player/NPC/biped Left/Right native Ring 8, private CE, count/validity/ownership/exact instance; wrong type, old/foreign enchant, amulet slot and museum clone rejected; animals are inert')

-- Enemy selection is actor-relative: Player uses existing Threat states, NPC
-- and biped use only their own Combat list, never player enemies or proximity.
for _, role in ipairs({'player', 'npc', 'biped'}) do
    local f = fixture(role)
    equip(f)
    local combat = enemy(f, 'combat', 50)
    local searching = f.actor('searching', 60)
    local nativeCombat = f.actor('native-combat', 70)
    local warning = f.actor('warning', 80)
    local neutral = f.actor('neutral', 90)
    local playerEnemy = f.actor('player-enemy-only', 100)
    local boundary = enemy(f, 'boundary', radius)
    local actualPlayerTarget = role ~= 'player' and enemy(f, 'actual-player-target', 100, f.types.Player)
    local outside = enemy(f, 'outside', radius + .001)
    local differentCell = enemy(f, 'other-cell', 100)
    local dead = enemy(f, 'dead', 100)
    local invalid = enemy(f, 'invalid', 100)
    differentCell.space, dead.dead, invalid.valid = 'interior', true, false
    for _, value in ipairs({searching, nativeCombat, warning, neutral, playerEnemy, f.owner, combat}) do
        f.actors[#f.actors + 1] = value
    end
    f.observations.searching = {state = 'SEARCHING'}
    f.observations['native-combat'] = {state = 'UNAWARE', engineCombat = true}
    f.observations.warning = {state = 'WARNING'}
    f.observations.neutral = {state = 'SUSPICIOUS'}
    f.observations['player-enemy-only'] = {state = 'COMBAT'}
    f.observations[f.owner.id] = {state = 'COMBAT'}
    f.update(.25)
    assert(#equipmentHits(combat) == 1 and #equipmentHits(boundary) == 1)
    if actualPlayerTarget then assert(#equipmentHits(actualPlayerTarget) == 1) end
    for _, value in ipairs({outside, differentCell, dead, invalid, warning, neutral, f.owner}) do
        assert(#value.events == 0, role .. ' selected forbidden target ' .. value.id)
    end
    for _, value in ipairs({searching, nativeCombat, playerEnemy}) do
        assert(#equipmentHits(value) == (role == 'player' and 1 or 0))
    end
    assert(f.counters.scans == 1)
    assert(f.counters.ai == (role == 'player' and 0 or 1))
    if role ~= 'player' then
        assert(f.counters.threat == 0)
        for index = #f.targets, 1, -1 do table.remove(f.targets, index) end
        f.update(.25)
        assert(#equipmentHits(combat) == 1, 'Stale NPC Combat list retained a target')
        f.interfaces.AI = nil
        f.update(.25)
        assert(#equipmentHits(combat) == 1, 'Missing NPC AI allowed an enemy')
        f.interfaces.AI = {getTargets = function() error('Native AI unavailable') end}
        f.update(.25)
        assert(#equipmentHits(combat) == 1, 'Failed NPC AI query allowed an enemy')
    end
end
report('PASS: shared Cloak radius includes exact boundary, excludes self/dead/invalid/other-cell/outside, deduplicates actors and adds no LOS; Player SEARCHING/COMBAT/native Combat only, NPC/biped own current Combat only, no allies/neutrals/warnings or missing-AI fallback')

for _, fps in ipairs({30, 60, 144}) do
    for _, role in ipairs({'player', 'npc', 'biped'}) do
        local f = fixture(role)
        local target = enemy(f, 'enemy', 100)
        equip(f, f.slots.LeftRing)
        equip(f, f.slots.RightRing)
        for _ = 1, fps do f.update(1 / fps) end
        local hits, total = equipmentHits(target), 0
        assert(#hits == 4 and f.counters.scans == 4)
        local seen = {}
        for _, hit in ipairs(hits) do
            assert(not seen[hit.hitId] and hit.attacker == f.owner.object)
            seen[hit.hitId] = true
            assert(hit.resourceDamage == 0 and hit.absorptionMagicka == 0)
            assert(not hit.elementalProfile and not hit.fromWeapon)
            near(hit.damage, 1.25)
            total = total + hit.damage
        end
        near(total, 5)
        assert(#f.added == 0, 'Vampiric aura added disabled wearer particles for ' .. role)
    end
end
do
    local f = fixture('npc')
    enemy(f, 'enemy', 100)
    for _ = 1, 144 do f.update(1 / 144) end
    assert(f.counters.scans == 0 and f.counters.ai == 0 and f.counters.threat == 0)
    assert(f.counters.equipment == 4, 'Idle owner polled equipment more than four times/s')
    assert(#f.added == 0)
end
do
    local f = fixture('npc')
    local target = enemy(f, 'enemy', 100)
    equip(f)
    f.update(100)
    assert(#equipmentHits(target) == equipmentCfg.maxCatchupTicks)
    assert(f.counters.scans == equipmentCfg.maxCatchupTicks)
    local before = #equipmentHits(target)
    f.update(0)
    assert(#equipmentHits(target) == before, 'Long-frame catch-up retained unbounded debt')
end
report('PASS: one aura with two rings, fixed 5 HP/s in four unique queued packets at 30/60/144 FPS for all three actor classes, no wearer particles and no damage/power scaling; idle equipment checks 4 Hz with no actor/AI scans; long-frame catch-up bounded')

-- An explicitly enabled wearer loop must be removed when the profile switches
-- off. Presentation changes preserve the current source, ticks and receipts.
for _, role in ipairs({'player', 'npc', 'biped'}) do
    profile.wearerVisual = true
    local f = fixture(role)
    local target = enemy(f, 'enemy', 100)
    equip(f)
    f.update(.25)
    local first = equipmentHits(target)[1]
    assert(#f.added == 1 and f.added[1].model == 'VFX_AbsorbHealth.nif')
    assert(f.added[1].options.vfxId == 'requiem_equipment_cloak_visual_vampiric')
    profile.wearerVisual = false
    f.update(.25)
    assert(#f.added == 1 and #f.removed == 1)
    assert(f.removed[1] == 'requiem_equipment_cloak_visual_vampiric')
    assert(#equipmentHits(target) == 2 and f.accept(first))
    f.update(.25)
    assert(#f.added == 1 and #f.removed == 1 and #equipmentHits(target) == 3)
end
report('PASS: opt-in wearer VFX is removed once when disabled for Player/NPC/biped; damage cadence, source ownership and pending receipts are unchanged')

-- Receipt owner authorizes only a current exact outgoing victim/spell/source;
-- it never writes HP itself or treats a reflected/forged packet as a credit.
for _, role in ipairs({'player', 'npc', 'biped'}) do
    local f = fixture(role)
    local target = enemy(f, 'enemy', 100)
    equip(f)
    f.update(.25)
    local hit = equipmentHits(target)[1]
    local foreign = f.actor('foreign-victim', 100)
    assert(not f.accept(hit, {hitId = 'forged'}))
    assert(not f.accept(hit, {victim = foreign}))
    assert(not f.accept(hit, {spellId = 'requiem_fire_cloak_cloak'}))
    assert(not f.accept(hit, {reflected = true}))
    assert(f.accept(hit) == true and not f.accept(hit))
    near(f.owner.health.current, 50)
    assert(#f.owner.events == 0)
    f.update(.25)
    local pausedHit = equipmentHits(target)[2]
    f.pause(true)
    f.update(equipmentCfg.receiptTtl + 10)
    assert(#equipmentHits(target) == 2 and f.accept(pausedHit))
    f.pause(false)
end
do
    local f = fixture('npc')
    local target = enemy(f, 'lethal-victim', 100)
    equip(f); f.update(.25)
    local hit = equipmentHits(target)[1]
    target.dead = true
    assert(f.accept(hit), 'A legitimate lethal tick lost its matching receipt')
    f.update(.25)
    assert(#equipmentHits(target) == 1, 'Dead victim received another aura tick')
end

for _, transition in ipairs({'remove', 'replace', 'move-slot', 'left-to-right-copy',
    'death', 'inactive', 'load', 'other-cell', 'invalid-victim'}) do
  for _, role in ipairs({'player', 'npc', 'biped'}) do
    local f = fixture(role)
    local target = enemy(f, 'enemy', 100)
    local original = equip(f)
    f.update(.25)
    local hit = equipmentHits(target)[1]
    local saved = f.cloak.engineHandlers.onSave()
    if transition == 'remove' then f.owner.equipment = {}
    elseif transition == 'replace' then equip(f)
    elseif transition == 'move-slot' then
        f.owner.equipment = {[f.slots.RightRing] = original}
    elseif transition == 'left-to-right-copy' then
        f.owner.equipment = {}; equip(f, f.slots.RightRing)
    elseif transition == 'death' then f.owner.dead = true
    elseif transition == 'inactive' then f.cloak.engineHandlers.onInactive()
    elseif transition == 'load' then f.cloak.engineHandlers.onLoad(saved)
    elseif transition == 'other-cell' then target.space = 'interior'
    elseif transition == 'invalid-victim' then target.valid = false end
    assert(not f.accept(hit), 'Old receipt survived ' .. transition)
    f.update(0)
    assert(not f.accept(hit), 'Old receipt revived after ' .. transition)
    if transition == 'replace' or transition == 'move-slot' or transition == 'left-to-right-copy'
        or transition == 'inactive' or transition == 'load' then
        f.update(.25)
        local fresh = equipmentHits(target)[2]
        assert(fresh and fresh.hitId ~= hit.hitId and f.accept(fresh))
    end
  end
end
do
    local f = fixture('npc')
    local target = enemy(f, 'enemy', 100)
    equip(f); f.update(.25)
    local hit = equipmentHits(target)[1]
    f.actors[1] = nil
    f.update(equipmentCfg.receiptTtl + .001)
    assert(not f.accept(hit), 'Expired receipt was accepted')
    local previousLimit = equipmentCfg.recentReceiptLimit
    equipmentCfg.recentReceiptLimit = 3
    f.actors[1] = target
    for _ = 1, 4 do f.update(.25) end
    local hits = equipmentHits(target)
    assert(not f.accept(hits[2]), 'Receipt count exceeded configured bound')
    assert(f.accept(hits[3]) and f.accept(hits[4]) and f.accept(hits[5]))
    equipmentCfg.recentReceiptLimit = previousLimit
end
report('PASS: exact source/victim/spell one-use receipts reject forged/reflected/duplicate tokens, source removal/replacement/slot/copy changes, death/inactive/current-load/cell/invalid-target; fresh epochs, pause clock, configured TTL/count bound; authorization never heals')

-- The equipped family is independent of the original one-slot timed spell
-- family: its ordinary visual and both ticks continue independently.
do
    local f = fixture('player')
    local target = enemy(f, 'enemy', 100)
    equip(f)
    f.active:add({id = 'requiem_fire_cloak'})
    assert(f.cloak.interface.applied('requiem_fire_cloak', false))
    f.update(.25)
    assert(#target.events == 2 and #equipmentHits(target) == 1)
    assert(target.events[2].data.spellId == 'requiem_fire_cloak_cloak')
    near(target.events[2].data.damage, 2)
    local visuals = {}
    for _, value in ipairs(f.added) do visuals[value.options.vfxId] = value.model end
    assert(visuals.requiem_elemental_cloak_visual == 'VFX_FireShield.nif')
    assert(visuals.requiem_equipment_cloak_visual == nil)
    f.owner.equipment = {}
    f.update(.25)
    assert(#equipmentHits(target) == 1 and #target.events == 3)
    assert(f.cloak.engineHandlers.onSave().state.spellId == 'requiem_fire_cloak')
    equip(f); f.update(.25)
    assert(#equipmentHits(target) == 2 and #target.events == 5)
    local hit = equipmentHits(target)[2]
    local saved = f.cloak.engineHandlers.onSave()
    f.cloak.engineHandlers.onLoad(saved)
    assert(not f.accept(hit))
    assert(f.cloak.engineHandlers.onSave().state.remaining == saved.state.remaining)
    f.update(.25)
    assert(#equipmentHits(target) == 3 and #target.events == 7)
    f.active:remove(f.active[1].activeSpellId)
    f.update(.25)
    assert(not f.cloak.engineHandlers.onSave().state)
    assert(#equipmentHits(target) == 4 and #target.events == 8)
end
report('PASS: invisible equipped Health aura coexists with unchanged visible timed Fire Cloak; independent source removal/Dispel and current-load restore preserve the remaining family; no Player-only imports')

local function spellHits(actor, spellId)
    local result = {}
    for _, event in ipairs(actor.events) do
        if event.name == 'RequiemElementalStreamHit' and event.data.spellId == spellId then
            local hit = copy(event.data)
            hit.victim = actor
            result[#result + 1] = hit
        end
    end
    return result
end
local function equipEbony(f, recordId)
    local item = f.cuirass(nil, recordId)
    f.owner.equipment[f.slots.Cuirass] = item
    return item
end

-- Armor aliases share one provider, but its exact native body slot/type,
-- private CE and unique inert marker remain mandatory. A forged payload or
-- marker elsewhere cannot enable poison offense.
for _, role in ipairs({'player', 'npc', 'biped'}) do
    for _, recordId in ipairs(poisonProfile.recordIds) do
        local f = fixture(role)
        local item = equipEbony(f, recordId)
        local sources = f.sources.list(f.owner)
        assert(#sources == 1 and sources[1].source.item == item)
        assert(sources[1].source.key == 'ebonyMail' and sources[1].profile == poisonProfile)
        assert(f.sources.validate(f.owner, sources[1].source))
        f.enchantments[poisonProfile.enchantmentId].effects[2] = {
            id = 'resistfire', range = 0, area = 0, duration = 0,
            magnitudeMin = 50, magnitudeMax = 50}
        assert(#f.sources.list(f.owner) == 1, 'Ordinary coexisting CE prevented aura')
    end
    local changes = {
        function(f, item) item.armor = false; item.clothing = true end,
        function(f, item) item.parentContainer = {} end,
        function(f, item) item.recordId = 'foreign_ebony_copy' end,
        function(f, item) item.count = 0 end,
        function(f, item) item.valid = false end,
        function(f) f.owner.equipment[f.slots.Helmet] = f.owner.equipment[f.slots.Cuirass]
            f.owner.equipment[f.slots.Cuirass] = nil end,
        function(f) f.records[poisonProfile.recordId].type = f.types.Armor.TYPE.Helmet end,
        function(f) f.records[poisonProfile.recordId].enchant = 'foreign_ce' end,
        function(f) f.enchantments[poisonProfile.enchantmentId].type = 2 end,
        function(f) f.enchantments[poisonProfile.enchantmentId].effects = {} end,
        function(f) f.enchantments[poisonProfile.enchantmentId].effects[1].id = profile.markerEffectId end,
        function(f) f.enchantments[poisonProfile.enchantmentId].effects[1].range = 1 end,
        function(f) f.enchantments[poisonProfile.enchantmentId].effects[1].area = 1 end,
        function(f) f.enchantments[poisonProfile.enchantmentId].effects[1].duration = 1 end,
        function(f) f.enchantments[poisonProfile.enchantmentId].effects[1].magnitudeMin = 4 end,
        function(f) f.enchantments[poisonProfile.enchantmentId].effects[1].magnitudeMax = 6 end,
        function(f) local effects = f.enchantments[poisonProfile.enchantmentId].effects
            effects[2] = copy(effects[1]) end,
    }
    for _, change in ipairs(changes) do
        local f = fixture(role)
        local item = equipEbony(f)
        local source = f.sources.list(f.owner)[1].source
        change(f, item)
        assert(#f.sources.list(f.owner) == 0, role .. ' accepted forged poison provider')
        assert(not f.sources.validate(f.owner, source))
    end
end
report('PASS: Ebony main/museum Armor1 Cuirass aliases authenticate independently; foreign ownership, item/type/slot/CE and missing/duplicate/modified poison markers fail closed; ordinary extra passives coexist')

-- Every equipped profile survives discovery regardless of table insertion or
-- native equipment order. Two rings still mean one Health aura, and each
-- equipped family has its own epoch/tick while sharing one area/hostility scan.
for _, role in ipairs({'player', 'npc', 'biped'}) do
    for _, fps in ipairs({30, 60, 144}) do
        local f = fixture(role)
        local target = enemy(f, 'combined-enemy', 100)
        equip(f, f.slots.LeftRing); equip(f, f.slots.RightRing); equipEbony(f)
        local sources = f.sources.list(f.owner)
        assert(#sources == 2 and sources[1].source.key == 'ebonyMail'
            and sources[2].source.key == 'vampiric', 'Provider order is not deterministic')
        assert(f.sources.validate(f.owner, sources[1].source)
            and f.sources.validate(f.owner, sources[2].source))
        for _ = 1, fps do f.update(1 / fps) end
        local poison = spellHits(target, poisonProfile.hitSpellId)
        local health = spellHits(target, profile.hitSpellId)
        assert(#poison == 4 and #health == 4 and #target.events == 8)
        local poisonTotal, healthTotal, ids = 0, 0, {}
        for _, hits in ipairs({poison, health}) do
            for _, hit in ipairs(hits) do
                assert(not ids[hit.hitId], 'Independent providers collided on hit ID')
                ids[hit.hitId] = true
                assert(hit.attacker == f.owner.object and hit.resourceDamage == 0
                    and hit.absorptionMagicka == 0 and not hit.elementalProfile)
                near(hit.damage, 1.25)
            end
        end
        for _, hit in ipairs(poison) do poisonTotal = poisonTotal + hit.damage
            assert(not f.accept(hit), 'Poison tick created a Health transfer receipt') end
        for _, hit in ipairs(health) do healthTotal = healthTotal + hit.damage
            assert(f.accept(hit), 'Second independent provider lost its Health receipt') end
        near(poisonTotal, 5); near(healthTotal, 5)
        assert(f.counters.scans == 4 and #f.added == 0)
        near(f.owner.health.current, 50)
    end
end
report('PASS: simultaneous Ebony+Vampiric providers at 30/60/144FPS, one scan per quarter-second, independent 5HP/s and unique epochs, two rings deduplicated, no scaling or particles; poison never authorizes healing')

for _, role in ipairs({'player', 'npc', 'biped'}) do
    local f = fixture(role)
    local target = enemy(f, 'independent-enemy', 100)
    equip(f); local ebony = equipEbony(f)
    f.update(.25)
    local health = spellHits(target, profile.hitSpellId)[1]
    f.owner.equipment[f.slots.Cuirass] = nil
    f.update(.25)
    assert(f.accept(health), 'Removing poison invalidated unrelated Health receipt')
    assert(#spellHits(target, poisonProfile.hitSpellId) == 1
        and #spellHits(target, profile.hitSpellId) == 2)
    f.owner.equipment[f.slots.Cuirass] = ebony
    f.update(.25)
    local beforePoison = spellHits(target, poisonProfile.hitSpellId)
    local outstanding = spellHits(target, profile.hitSpellId)[3]
    f.owner.equipment[f.slots.LeftRing] = nil
    f.update(.25)
    assert(not f.accept(outstanding), 'Removed Health provider retained a receipt')
    local afterPoison = spellHits(target, poisonProfile.hitSpellId)
    assert(#afterPoison == 3 and #beforePoison == 2)
    local oldEpoch = afterPoison[2].hitId:match('equip%-cloak:[^:]+:(%d+):')
    local newEpoch = afterPoison[3].hitId:match('equip%-cloak:[^:]+:(%d+):')
    assert(oldEpoch == newEpoch, 'Removing Health restarted unrelated poison provider')
    assert(not f.accept(afterPoison[3]))
end
report('PASS: removing/re-equipping either equipment source only changes its own aura epoch/receipts; remaining poison and Health provider continue independently')

for _, role in ipairs({'player', 'npc', 'biped'}) do
    local f = fixture(role)
    local target = enemy(f, 'three-family-enemy', 100)
    equip(f); equipEbony(f, poisonProfile.recordIds[2])
    f.active:add({id = 'requiem_fire_cloak'})
    assert(f.cloak.interface.applied('requiem_fire_cloak', false))
    f.update(.25)
    assert(#target.events == 3 and #spellHits(target, poisonProfile.hitSpellId) == 1)
    local health = spellHits(target, profile.hitSpellId)[1]
    local saved = f.cloak.engineHandlers.onSave()
    f.cloak.engineHandlers.onLoad(saved)
    assert(not f.accept(health))
    assert(f.cloak.engineHandlers.onSave().state.remaining == saved.state.remaining)
    f.update(.25)
    assert(#target.events == 6 and #spellHits(target, poisonProfile.hitSpellId) == 2)
    f.active:remove(f.active[1].activeSpellId)
    f.update(.25)
    assert(not f.cloak.engineHandlers.onSave().state)
    assert(#target.events == 8 and #spellHits(target, poisonProfile.hitSpellId) == 3
        and #spellHits(target, profile.hitSpellId) == 3)
    local fresh = spellHits(target, profile.hitSpellId)[3]
    f.owner.cell = {isInSameSpace = function() return true end}
    f.update(0)
    assert(not f.accept(fresh), 'Cell transition retained old provider receipt')
    f.update(.25)
    assert(#target.events == 10 and f.accept(spellHits(target, profile.hitSpellId)[4]))
    f.owner.dead = true
    f.update(1)
    assert(#target.events == 10)
    f.owner.dead = false
    f.update(.25)
    assert(#target.events == 12)
    f.cloak.engineHandlers.onInactive()
    f.update(.25)
    assert(#target.events == 14)
    f.pause(true); f.update(100)
    assert(#target.events == 14)
    f.pause(false); f.update(100)
    assert(#target.events == 14 + 2 * equipmentCfg.maxCatchupTicks)
    f.update(0)
    assert(#target.events == 14 + 2 * equipmentCfg.maxCatchupTicks)
end
report('PASS: poison+Health+timed Cloak coexist for Player/NPC/biped; current-load keeps spell lifetime and rebuilds equipped epochs, Dispel only ends spell, cell/death/inactive cleanup and pause/catch-up limits remain independent')

-- The default remains particle-free, while an explicitly enabled future
-- provider has a separate owned VFX ID and cannot remove a different aura.
do
    local f = fixture('player')
    local target = enemy(f, 'independent-visuals', 100)
    profile.wearerVisual, poisonProfile.wearerVisual = true, true
    equip(f); equipEbony(f)
    f.update(.25)
    assert(#f.added == 2 and f.added[1].options.vfxId ~= f.added[2].options.vfxId)
    local health = spellHits(target, profile.hitSpellId)[1]
    f.owner.equipment[f.slots.Cuirass] = nil
    f.update(.25)
    assert(#f.removed == 1 and f.removed[1] == 'requiem_equipment_cloak_visual_ebonyMail')
    assert(f.accept(health), 'Separate visual cleanup invalidated surviving source')
    f.owner.equipment[f.slots.LeftRing] = nil
    f.update(.25)
    assert(#f.removed == 2 and f.removed[2] == 'requiem_equipment_cloak_visual_vampiric')
    profile.wearerVisual, poisonProfile.wearerVisual = false, false
end
report('PASS: optional per-provider visuals use independent owned IDs and remove only the departed equipment source; both authored defaults remain particle-free')
