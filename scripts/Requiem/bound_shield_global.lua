---@omw-context global
-- Morrowind Requiem v0.96z81hp4
-- Global authority for the separate runtime-generated Bound Shield.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local world = require('openmw.world')
local types = require('openmw.types')
local Actor = types.Actor
local Armor = types.Armor
local balance = require('scripts.Requiem.balance_config')
local L = core.l10n('Requiem', 'en')

local TAG = '[Requiem:BoundShieldGlobal]'
local cfg = (((balance.perks or {}).conjuration or {}).boundShield or {})

local generated = {} -- tier/trait signature -> generated record id
local generatedEnchantments = {} -- perk signature -> enchantment id

local function validActor(actor)
    return actor ~= nil and actor.isValid and actor:isValid()
end

local function armorRecord(id)
    if not id or id == '' then return nil end
    local ok, rec = pcall(Armor.record, id)
    return ok and rec or nil
end

local function enchantId(record)
    if not record then return '' end
    local ok, value = pcall(function() return record.enchant end)
    if not ok or value == nil then return '' end
    return tostring(value)
end

local function traitSignature(traits)
    traits = type(traits) == 'table' and traits or {}
    return string.format('b%d-d%d', traits.mysticBanishment == true and 1 or 0, traits.mysticDisruption == true and 1 or 0)
end

local function ensureEnchantment(traits)
    traits = type(traits) == 'table' and traits or {}
    if traits.mysticBanishment ~= true and traits.mysticDisruption ~= true then return nil end
    local sig = traitSignature(traits)
    local existing = generatedEnchantments[sig]
    if existing and core.magic.enchantments.records[existing] then return existing end

    local effects = {}
    if traits.mysticBanishment == true then
        local amount = math.max(0.0, tonumber(cfg.banishmentElementalResistancePercent) or 10.0)
        for _, id in ipairs({'resistfire','resistfrost','resistshock'}) do
            effects[#effects+1] = { id=id, range=core.magic.RANGE.Self, area=0, duration=0, magnitudeMin=amount, magnitudeMax=amount }
        end
    end
    if traits.mysticDisruption == true then
        local amount = math.max(0.0, tonumber(cfg.disruptionMagicResistancePercent) or 5.0)
        effects[#effects+1] = { id='resistmagicka', range=core.magic.RANGE.Self, area=0, duration=0, magnitudeMin=amount, magnitudeMax=amount }
    end
    if #effects == 0 then return nil end

    local draft = core.magic.enchantments.createRecordDraft({
        type=core.magic.ENCHANTMENT_TYPE.ConstantEffect,
        charge=0, cost=0, isAutocalc=false, effects=effects,
    })
    local ok, rec = pcall(world.createRecord, draft)
    if not ok or not rec then return nil, 'enchant-create-failed:' .. tostring(rec) end
    generatedEnchantments[sig] = tostring(rec.id)
    if requiemDebugEnabled() then print(string.format('%s ENCHANT | sig=%s id=%s effects=%d', TAG, sig, tostring(rec.id), #effects)) end
    return generatedEnchantments[sig]
end

local function baseArmor(upgraded)
    if upgraded then return math.max(1.0, tonumber(cfg.maelstromArmorPerPiece) or 132.0) end
    return math.max(1.0, tonumber(cfg.baseArmorPerPiece) or 59.0)
end

local function ensureRecord(upgraded, traits)
    local tier = upgraded and 'maelstrom' or 'base'
    local sig = traitSignature(traits)
    local key = tier .. '|' .. sig
    local enchant, enchantErr = ensureEnchantment(traits)
    if enchantErr then return nil, enchantErr end

    local existing = generated[key]
    if existing then
        local rec = armorRecord(existing)
        if rec and enchantId(rec) == tostring(enchant or '') then return existing end
    end

    local template = armorRecord('bound_shield') or armorRecord('orcish_towershield') or armorRecord('daedric_shield')
    if not template then return nil, 'missing-template:bound_shield' end

    local okDraft, draft = pcall(Armor.createRecordDraft, {
        template=template,
        name=L('BoundShieldName'),
        baseArmor=baseArmor(upgraded),
        weight=math.max(0.01, tonumber(cfg.weight) or 1.0),
        value=0,
        -- Never inherit vanilla Bound Shield's own enchantment.
        enchant=enchant or '',
    })
    if not okDraft or not draft then return nil, 'draft-failed:' .. tostring(draft) end

    local okRecord, record = pcall(world.createRecord, draft)
    if not okRecord or not record then return nil, 'create-record-failed:' .. tostring(record) end
    generated[key] = tostring(record.id)
    if requiemDebugEnabled() then print(string.format('%s RECORD | tier=%s sig=%s generated=%s template=%s templateEnchant=%s enchant=%s AR=%.1f weight=%.2f',
        TAG, tier, sig, tostring(record.id), tostring(template.id),
        enchantId(template) ~= '' and enchantId(template) or '-',
        enchantId(record) ~= '' and enchantId(record) or '-',
        baseArmor(upgraded), math.max(0.01, tonumber(cfg.weight) or 1.0))) end
    return generated[key]
end

local function removeObject(obj)
    if not obj or not obj.isValid or not obj:isValid() then return false end
    local count = tonumber(obj.count) or 1
    return pcall(function() obj:remove(count) end)
end

local function generatedIdSet()
    local set = {}
    for _, id in pairs(generated) do set[tostring(id)] = true end
    return set
end

local function purge(data)
    local actor = type(data) == 'table' and data.actor or nil
    if not validActor(actor) then return end
    local inv = Actor.inventory(actor)
    if not inv then return end
    local known = generatedIdSet()
    local removed = 0
    for _, item in ipairs(inv:getAll(Armor)) do
        if known[tostring(item.recordId or '')] then
            local count = tonumber(item.count) or 1
            if pcall(function() item:remove(count) end) then removed = removed + count end
        end
    end
    if data.reply == true then actor:sendEvent('RequiemBoundShieldPurged', { removed=removed }) end
    if removed > 0 then if requiemDebugEnabled() then print(string.format('%s PURGE | actor=%s removed=%d', TAG, tostring(actor.id), removed)) end end
end

local function create(data)
    if type(data) ~= 'table' or not validActor(data.actor) then return end
    local actor = data.actor
    local inv = Actor.inventory(actor)
    if not inv then return end
    local token = tostring(data.token or '')
    local upgraded = data.mysticMaelstrom == true
    local traits = {
        mysticBanishment = data.mysticBanishment == true,
        mysticDisruption = data.mysticDisruption == true,
    }

    local recordId, err = ensureRecord(upgraded, traits)
    if not recordId then
        actor:sendEvent('RequiemBoundShieldCreated', { token=token, ok=false, reason=err })
        if requiemDebugEnabled() then print(string.format('%s CREATE FAILED | token=%s reason=%s', TAG, token, tostring(err))) end
        return
    end

    local okObj, obj = pcall(world.createObject, recordId, 1)
    if not okObj or not obj then
        actor:sendEvent('RequiemBoundShieldCreated', { token=token, ok=false, reason='object-create-failed' })
        return
    end
    local okMove = pcall(function() obj:moveInto(inv) end)
    if not okMove then
        pcall(obj.remove, obj, 1)
        actor:sendEvent('RequiemBoundShieldCreated', { token=token, ok=false, reason='move-into-failed' })
        return
    end

    actor:sendEvent('RequiemBoundShieldCreated', {
        token=token, ok=true, item=obj,
        mysticMaelstrom=upgraded,
        mysticBanishment=traits.mysticBanishment,
        mysticDisruption=traits.mysticDisruption,
    })
    if requiemDebugEnabled() then print(string.format('%s CREATE | token=%s actor=%s tier=%s banishment=%s disruption=%s',
        TAG, token, tostring(actor.id), upgraded and 'maelstrom' or 'base', tostring(traits.mysticBanishment), tostring(traits.mysticDisruption))) end
end

local function cleanup(data)
    if type(data) ~= 'table' then return end
    local removed = removeObject(data.item)
    if data.actor and validActor(data.actor) then
        data.actor:sendEvent('RequiemBoundShieldCleaned', { token=data.token, removed=removed })
    end
end

local function onSave()
    return { generated=generated, generatedEnchantments=generatedEnchantments }
end

local function onLoad(data)
    generated = {}
    generatedEnchantments = {}
    if type(data) == 'table' and type(data.generatedEnchantments) == 'table' then
        for key, id in pairs(data.generatedEnchantments) do generatedEnchantments[tostring(key)] = tostring(id) end
    end
    if type(data) == 'table' and type(data.generated) == 'table' then
        for key, id in pairs(data.generated) do generated[tostring(key)] = tostring(id) end
    end
end

return {
    engineHandlers = { onSave=onSave, onLoad=onLoad },
    eventHandlers = {
        RequiemBoundShieldCreate=create,
        RequiemBoundShieldCleanup=cleanup,
        RequiemBoundShieldPurge=purge,
    },
}
