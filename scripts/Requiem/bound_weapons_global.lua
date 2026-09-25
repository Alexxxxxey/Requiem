-- Morrowind Requiem v0.96z81hm
-- Global authority for runtime-generated temporary Bound Weapon records/items.
-- Weapon records cannot be created in openmw.content on OpenMW 0.51; use
-- Weapon.createRecordDraft + world.createRecord after world initialization.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local world = require('openmw.world')
local types = require('openmw.types')
local Actor = types.Actor
local Weapon = types.Weapon
local Item = types.Item
local balance = require('scripts.Requiem.balance_config')
local L = core.l10n('Requiem', 'en')

local TAG = '[Requiem:BoundWeaponsGlobal]'

local defs = {
    requiem_bound_dagger         = { template='daedric dagger',            nameKey='SpellBoundDaggerName' },
    requiem_bound_shortsword     = { template='daedric shortsword',        nameKey='SpellBoundShortswordName' },
    requiem_bound_longsword      = { template='daedric longsword',         nameKey='SpellBoundLongswordName' },
    requiem_bound_greatsword     = { template='daedric claymore',          nameKey='SpellBoundGreatswordName' },
    requiem_bound_waraxe         = { template='daedric war axe',           nameKey='SpellBoundWarAxeName' },
    requiem_bound_battleaxe      = { template='daedric battle axe',        nameKey='SpellBoundBattleaxeName' },
    requiem_bound_mace           = { template='daedric mace',              nameKey='SpellBoundMaceName' },
    requiem_bound_warhammer      = { template='daedric warhammer',         nameKey='SpellBoundWarhammerName' },
    requiem_bound_staff          = { template='daedric staff',             nameKey='SpellBoundStaffName' },
    requiem_bound_spear          = { template='daedric spear',             nameKey='SpellBoundSpearName' },
    requiem_bound_heavy_bow      = { template='daedric long bow',          nameKey='SpellBoundHeavyBowName' },
    requiem_bound_heavy_crossbow = { template='t_dae_regular_crossbow_01', fallback='crossbow_steel', nameKey='SpellBoundHeavyCrossbowName' },
    requiem_bound_arrow          = { template='daedric arrow',             nameKey='BoundArrowName' },
    requiem_bound_bolt           = { template='t_dae_regular_bolt_01',     fallback='bolt_steel', nameKey='BoundBoltName' },
}

local generated = {} -- variant key -> generated runtime record id
local generatedEnchantments = {} -- trait signature -> enchantment id

local function validActor(actor)
    return actor ~= nil and actor.isValid and actor:isValid()
end

local function getRecord(id)
    if not id or id == '' then return nil end
    return Weapon.records[id]
end

local function traitSignature(traits)
    traits = type(traits) == 'table' and traits or {}
    return string.format('m%d-b%d', traits.mysticMaelstrom == true and 1 or 0, traits.mysticBanishment == true and 1 or 0)
end

local function ensureEnchantment(traits)
    traits = type(traits) == 'table' and traits or {}
    if traits.mysticMaelstrom ~= true and traits.mysticBanishment ~= true then return nil end
    local sig = traitSignature(traits)
    local existing = generatedEnchantments[sig]
    if existing and core.magic.enchantments.records[existing] then return existing end
    local effects = {}
    local conj = ((balance.perks or {}).conjuration or {})
    if traits.mysticMaelstrom == true then
        effects[#effects+1] = { id='soultrap', range=core.magic.RANGE.Touch, area=0, duration=tonumber((conj.mysticMaelstrom or {}).soulTrapDurationSeconds) or 3, magnitudeMin=1, magnitudeMax=1 }
    end
    if traits.mysticBanishment == true then
        local b = conj.mysticBanishment or {}
        effects[#effects+1] = { id='requiem_turn_undead_weapon', range=core.magic.RANGE.Touch, area=0, duration=1, magnitudeMin=tonumber(b.turnUndeadPower) or 30, magnitudeMax=tonumber(b.turnUndeadPower) or 30 }
        effects[#effects+1] = { id='requiem_banish_daedra_weapon', range=core.magic.RANGE.Touch, area=0, duration=1, magnitudeMin=tonumber(b.banishDaedraPower) or 30, magnitudeMax=tonumber(b.banishDaedraPower) or 30 }
    end
    local draft = core.magic.enchantments.createRecordDraft({
        type=core.magic.ENCHANTMENT_TYPE.CastOnStrike,
        -- OpenMW 0.51 still consumes CastOnStrike charge for runtime bound
        -- weapons. Give the temporary weapon an effectively inexhaustible pool
        -- rather than fighting the engine's item-charge state every frame.
        charge=100000, cost=1, isAutocalc=false, effects=effects,
    })
    local ok, rec = pcall(world.createRecord, draft)
    if not ok or not rec then return nil, 'enchant-create-failed:'..tostring(rec) end
    generatedEnchantments[sig] = tostring(rec.id)
    if requiemDebugEnabled() then print(string.format('%s ENCHANT | sig=%s id=%s effects=%d charge=100000 cost=1', TAG, sig, tostring(rec.id), #effects)) end
    return generatedEnchantments[sig]
end

local function ensureRecord(logicalId, traits)
    logicalId = tostring(logicalId or '')
    local def = defs[logicalId]
    if not def then return nil, 'unknown-bound-record:' .. logicalId end
    local isAmmo = logicalId == 'requiem_bound_arrow' or logicalId == 'requiem_bound_bolt'
    local sig = isAmmo and 'ammo' or traitSignature(traits)
    local variantKey = logicalId .. '|' .. sig

    local existingId = generated[variantKey]
    if existingId and getRecord(existingId) then return existingId end

    local template = getRecord(def.template)
    if not template and def.fallback then template = getRecord(def.fallback) end
    if not template then return nil, 'missing-template:' .. tostring(def.template) end

    local enchantId, enchantErr = nil, nil
    if not isAmmo then enchantId, enchantErr = ensureEnchantment(traits) end
    if enchantErr then return nil, enchantErr end
    local draftData = { template=template, name=L(def.nameKey), value=0, isMagical=true }
    if enchantId then draftData.enchant = enchantId end
    local okDraft, draft = pcall(Weapon.createRecordDraft, draftData)
    if not okDraft or not draft then return nil, 'draft-failed:' .. tostring(draft) end

    local okRecord, record = pcall(world.createRecord, draft)
    if not okRecord or not record then return nil, 'create-record-failed:' .. tostring(record) end
    generated[variantKey] = tostring(record.id)
    if requiemDebugEnabled() then print(string.format('%s RECORD | logical=%s variant=%s generated=%s template=%s enchant=%s', TAG, logicalId, sig, tostring(record.id), tostring(template.id), tostring(enchantId or '-'))) end
    return generated[variantKey]
end

local function removeObject(obj)
    if not obj or not obj.isValid or not obj:isValid() then return false end
    return pcall(function() obj:remove(obj.count or 1) end)
end

local function generatedIdSet()
    local r = {}
    for _, id in pairs(generated) do r[tostring(id)] = true end
    return r
end

local function purge(data)
    local actor = type(data) == 'table' and data.actor or nil
    if not validActor(actor) then return end
    local inv = Actor.inventory(actor)
    if not inv then return end
    local known = generatedIdSet()
    local removed = 0
    for _, item in ipairs(inv:getAll()) do
        local id = tostring(item.recordId or '')
        if known[id] then
            local count = tonumber(item.count) or 1
            if pcall(function() item:remove(count) end) then removed = removed + count end
        end
    end
    if data.reply == true then actor:sendEvent('RequiemBoundWeaponPurged', { removed = removed }) end
end

local function create(data)
    if type(data) ~= 'table' then return end
    local actor = data.actor
    local logicalItemId = tostring(data.itemId or '')
    if not validActor(actor) or logicalItemId == '' then return end
    local inv = Actor.inventory(actor)
    if not inv then return end

    local traits = { mysticMaelstrom=data.mysticMaelstrom==true, mysticBanishment=data.mysticBanishment==true, mysticDisruption=data.mysticDisruption==true }
    local actualItemId, recordErr = ensureRecord(logicalItemId, traits)
    if not actualItemId then
        actor:sendEvent('RequiemBoundWeaponCreated', { token=data.token, ok=false, retry=true, reason=recordErr, spellId=data.spellId })
        if requiemDebugEnabled() then print(string.format('%s CREATE DEFERRED/FAILED | logical=%s reason=%s', TAG, logicalItemId, tostring(recordErr))) end
        return
    end

    local okItem, item = pcall(world.createObject, actualItemId, 1)
    if not okItem or not item then
        actor:sendEvent('RequiemBoundWeaponCreated', { token=data.token, ok=false, retry=true, reason='create-item-failed', spellId=data.spellId })
        return
    end
    local okMove = pcall(function() item:moveInto(inv) end)
    if okMove then
        -- Bound Weapon enchantments use a deliberately enormous charge pool.
        -- The item disappears long before this can be meaningfully depleted.
        pcall(function()
            local itemData = Item.itemData(item)
            if itemData then itemData.enchantmentCharge = 100000 end
        end)
    end
    if not okMove then
        pcall(function() item:remove(1) end)
        actor:sendEvent('RequiemBoundWeaponCreated', { token=data.token, ok=false, retry=true, reason='move-item-failed', spellId=data.spellId })
        return
    end

    local ammo = nil
    local logicalAmmoId = tostring(data.ammoId or '')
    local ammoCount = math.max(0, math.floor(tonumber(data.ammoCount) or 0))
    if logicalAmmoId ~= '' and ammoCount > 0 then
        local actualAmmoId, ammoErr = ensureRecord(logicalAmmoId, nil)
        if actualAmmoId then
            local okAmmo, createdAmmo = pcall(world.createObject, actualAmmoId, ammoCount)
            if okAmmo and createdAmmo then
                if pcall(function() createdAmmo:moveInto(inv) end) then ammo = createdAmmo
                else pcall(function() createdAmmo:remove(ammoCount) end) end
            end
        else
            if requiemDebugEnabled() then print(string.format('%s AMMO RECORD FAILED | logical=%s reason=%s', TAG, logicalAmmoId, tostring(ammoErr))) end
        end
    end

    actor:sendEvent('RequiemBoundWeaponCreated', {
        token=data.token, ok=true, spellId=data.spellId, activeSpellId=data.activeSpellId,
        item=item, ammo=ammo,
    })
    if requiemDebugEnabled() then print(string.format('%s CREATE | actor=%s spell=%s item=%s->%s ammo=%s x%d', TAG, tostring(actor.id), tostring(data.spellId), logicalItemId, actualItemId, logicalAmmoId ~= '' and logicalAmmoId or '-', ammoCount)) end
end

local function cleanup(data)
    if type(data) ~= 'table' then return end
    local removedItem = removeObject(data.item)
    local removedAmmo = removeObject(data.ammo)
    if data.actor and validActor(data.actor) then
        data.actor:sendEvent('RequiemBoundWeaponCleaned', { token=data.token, item=removedItem, ammo=removedAmmo })
    end
end

local function onSave()
    return { generated = generated, generatedEnchantments = generatedEnchantments }
end

local function onLoad(data)
    generated = {}
    generatedEnchantments = {}
    if type(data) == 'table' and type(data.generatedEnchantments) == 'table' then
        for sig, recordId in pairs(data.generatedEnchantments) do generatedEnchantments[tostring(sig)] = tostring(recordId) end
    end
    if type(data) == 'table' and type(data.generated) == 'table' then
        for logicalId, recordId in pairs(data.generated) do
            generated[tostring(logicalId)] = tostring(recordId)
        end
    end
end

return {
    engineHandlers = { onSave=onSave, onLoad=onLoad },
    eventHandlers = {
        RequiemBoundWeaponCreate = create,
        RequiemBoundWeaponCleanup = cleanup,
        RequiemBoundWeaponPurge = purge,
    },
}
