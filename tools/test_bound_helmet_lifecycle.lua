-- Exercise the real local/global Bound Armor owners with the existing native
-- event/equipment/current-save fixture, rather than reproducing their logic.
local report = print
local file = assert(io.open('tools/test_bound_scroll_save.lua', 'r'))
local fixture = file:read('*a'); file:close()
fixture = assert(fixture:match('^(.-)\nfor _, kind in ipairs'), 'shared Bound gear fixture boundary changed')
local harness = assert(loadstring(fixture .. '\nreturn harness'))()
local balance = require('scripts.Requiem.balance_config')
local rules = require('scripts.Requiem.bound_armor_item_rules')
local cfg = balance.channelItems.boundArmor
local perkCfg = balance.perks.conjuration.boundArmor
local absorptionId = balance.pureBonuses.effects.spellAbsorption.id

local function cast(h, key, serial)
    local profile = {spellId=cfg.spellId, boundArmorBonus=key}
    local id = assert(rules.markerId(profile, 25, h.perks))
    local marker = h.marker(id, serial or ('item-' .. key))
    h.tick(.25)
    local pending = assert(h.localApi.engineHandlers.onSave().current)
    assert(pending.pending and pending.bonusKey == key and pending.markerSpellId == id)
    h.batch(); h.batch(); h.tick(.4)
    local current = assert(h.localApi.engineHandlers.onSave().current)
    assert(not current.pending and current.bonusKey == key)
    return current, marker
end

local function effects(h, current)
    local cuirass = h.records[current.items.cuirass.recordId]
    local result = {}
    if cuirass.enchant ~= '' then
        local enchant = assert(h.records[cuirass.enchant])
        assert(enchant.type == 2 and enchant.charge == 0 and enchant.cost == 0 and enchant.isAutocalc == false)
        for _, effect in ipairs(enchant.effects) do
            assert(effect.id ~= 'reflect' and effect.id ~= 'spellabsorption', 'native defense entered generated gear')
            assert(not result[effect.id], 'overlapping traits created duplicate CE components')
            assert(effect.magnitudeMin == effect.magnitudeMax and effect.duration == 0)
            result[effect.id] = effect.magnitudeMin
        end
    end
    for piece, item in pairs(current.items) do
        local record = h.records[item.recordId]
        assert(record.value == 0)
        assert(record.baseArmor == (h.perks and perkCfg.maelstromArmorPerPiece or perkCfg.baseArmorPerPiece))
        if piece ~= 'cuirass' then assert(record.enchant == '', 'bonus escaped the owned cuirass') end
    end
    assert(h.equipment[h.slot.CarriedLeft] == h.oldEquipment[h.slot.CarriedLeft], 'full set changed shield')
    return result
end

-- Every configured marker and every registered scaled variant round-trips;
-- malformed/foreign aliases and profiles cannot manufacture item traits.
for key, bonus in pairs(cfg.bonuses) do
    local profile = {spellId=cfg.spellId, boundArmorBonus=key}
    assert(rules.markerId(profile, 25, false) == bonus.markerSpellId)
    for skill=0,100 do
        local id = rules.markerId(profile, skill, true)
        local info = assert(rules.markerInfo(id))
        assert(info.spellId == cfg.spellId and info.bonusKey == key and info.skill == skill)
    end
    for _, suffix in ipairs({'-1','101','25.0','025','25_extra',''}) do
        assert(not rules.markerInfo(bonus.markerSpellId .. '_mystic_maelstrom_' .. suffix))
    end
end
assert(not rules.markerId({spellId='foreign',boundArmorBonus='magic'}, 25, false))
assert(not rules.markerId({spellId=cfg.spellId,boundArmorBonus='foreign'}, 25, false))
assert(not rules.markerInfo(cfg.spellId) and not rules.markerInfo('foreign'))

for _, perks in ipairs({false,true}) do
    for key, bonus in pairs(cfg.bonuses) do
        local h = harness('armor'); h.perks=perks; h.initialize()
        local current, marker = cast(h, key)
        local payload = effects(h, current)
        local elemental = perks and perkCfg.banishmentElementalResistancePercent or 0
        local mr = perks and perkCfg.disruptionMagicResistancePercent or 0
        assert((payload.resistmagicka or 0) == mr + (bonus.magicResistance or 0))
        assert((payload.resistshock or 0) == elemental + (bonus.shockResistance or 0))
        assert((payload.resistfire or 0) == elemental and (payload.resistfrost or 0) == elemental)
        assert((payload[absorptionId] or 0) == (bonus.spellAbsorption or 0))
        local records = h.recordSerial
        local created = h.created
        marker.remainingTime=19
        h.reload(); h.tick(.3)
        assert(h.created == created and h.recordSerial == records and marker.remainingTime == 19)
        assert(h.localApi.engineHandlers.onSave().current.bonusKey == key)
        local nextSet = cast(h, key, 'recast-' .. key)
        assert(h.recordSerial == records, 'same authenticated traits did not reuse cache after current load')
        for piece, item in pairs(current.items) do
            assert(not item:isValid() and nextSet.items[piece].recordId == item.recordId)
        end
        h.active={}; h.tick(.3); h.assertCleanup(nextSet)
        for keyPiece, old in pairs(h.oldEquipment) do
            assert(h.equipment[keyPiece] == old, 'recast lost original equipment')
        end
    end
end

-- A cache populated by one source must never lend its traits to another.
local h = harness('armor'); h.perks=false; h.initialize()
local prior, ids = nil, {}
for _, key in ipairs({'magic','absorption','shock','plain','magic'}) do
    local current = cast(h, key, 'switch-' .. tostring(h.created))
    local payload = effects(h, current)
    if prior then for _, item in pairs(prior.items) do assert(not item:isValid()) end end
    if ids[key] then assert(ids[key] == current.items.cuirass.recordId) end
    ids[key] = current.items.cuirass.recordId
    assert((payload.resistmagicka or 0) == (cfg.bonuses[key].magicResistance or 0))
    assert((payload[absorptionId] or 0) == (cfg.bonuses[key].spellAbsorption or 0))
    assert((payload.resistshock or 0) == (cfg.bonuses[key].shockResistance or 0))
    prior=current
end
assert(ids.magic ~= ids.absorption and ids.magic ~= ids.shock and ids.plain ~= ids.magic)
local chosen = h.object('chosen-boots')
h.equipment[h.slot.Boots]=chosen
h.tick(.3);h.assertCleanup(prior)
assert(h.equipment[h.slot.Boots] == chosen)

-- Expiry at either pending event boundary cannot retain the bonus or objects.
for _, beforeCreated in ipairs({false,true}) do
    h=harness('armor');h.perks=false;h.initialize()
    h.marker(cfg.bonuses.absorption.markerSpellId,'pending')
    h.tick(.25)
    if beforeCreated then h.batch() end
    h.reload();h.active={};h.tick(.3);h.batch();h.batch();h.batch()
    assert(not h.localApi.engineHandlers.onSave().current)
    for _, object in ipairs(h.objects) do assert(not object:isValid()) end
end

-- A valid ordinary spell plus forged client bonus data remains ordinary;
-- missing/foreign/mismatched native marker identity cannot create a set.
h=harness('armor');h.perks=false;h.initialize()
local marker=h.marker(cfg.spellId,'ordinary-proof')
local create=h.globalApi.eventHandlers.RequiemBoundArmorCreate
create({actor=package.loaded['openmw.self'],token='forged',spellId=cfg.spellId,
    activeSpellId=marker.activeSpellId,markerSpellId=marker.id,bonusKey='absorption',spellAbsorption=100})
assert(h.created == 8)
local reply=h.events[#h.events].data
assert(reply.ok and reply.bonusKey == nil and h.records[reply.items.cuirass.recordId].enchant == '')
local created=h.created
create({actor=package.loaded['openmw.self'],token='missing',spellId=cfg.spellId,
    activeSpellId='missing',markerSpellId=cfg.bonuses.magic.markerSpellId})
assert(h.created == created and h.events[#h.events].data.reason == 'missing-active-marker')
marker.id='foreign'
create({actor=package.loaded['openmw.self'],token='foreign',spellId=cfg.spellId,
    activeSpellId=marker.activeSpellId,markerSpellId='foreign'})
assert(h.created == created and h.events[#h.events].data.reason == 'marker-spell-mismatch')

-- Death cannot leave the set or its aura on an inactive actor.
h=harness('armor');h.perks=false;h.initialize()
local current=cast(h,'absorption')
package.loaded['openmw.types'].Actor.isDead=function()return true end
h.tick(.3);h.assertCleanup(current)
assert(h.markerRemovals == 1)
report('PASS: item Bound Armor aliases; exact live-marker traits; normal/perk CE composition; no native defenses; cache isolation; current-save, recast, expiry, replacement, late replies and death cleanup')
