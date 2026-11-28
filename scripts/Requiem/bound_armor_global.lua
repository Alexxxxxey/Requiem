-- Morrowind Requiem v0.96z81hp4
-- Global authority for runtime-generated Bound Armor records/items.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local world = require('openmw.world')
local types = require('openmw.types')
local Actor = types.Actor
local Armor = types.Armor
local balance = require('scripts.Requiem.balance_config')
local itemRules = require('scripts.Requiem.bound_armor_item_rules')
local catalog = require('scripts.Requiem.spell_catalog')
local L = core.l10n('Requiem', 'en')

local TAG = '[Requiem:BoundArmorGlobal]'
local cfg = (((balance.perks or {}).conjuration or {}).boundArmor or {})

local defs = {
    helm = { template='bound_helm', fallback='daedric_helm', nameKey='BoundArmorHelmName', weightKey='helm' },
    cuirass = { template='bound_cuirass', fallback='daedric_cuirass', nameKey='BoundArmorCuirassName', weightKey='cuirass' },
    greaves = { template='t_com_bound_greaves_01', fallback='daedric_greaves', nameKey='BoundArmorGreavesName', weightKey='greaves' },
    boots = { template='bound_boots', fallback='daedric_boots', nameKey='BoundArmorBootsName', weightKey='boots' },
    leftPauldron = { template='t_com_bound_pauldronl_01', fallback='daedric_pauldron_left', nameKey='BoundArmorLeftPauldronName', weightKey='leftPauldron' },
    rightPauldron = { template='t_com_bound_pauldronr_01', fallback='daedric_pauldron_right', nameKey='BoundArmorRightPauldronName', weightKey='rightPauldron' },
    leftGauntlet = { template='bound_gauntlet_left', fallback='daedric_gauntlet_left', nameKey='BoundArmorLeftGauntletName', weightKey='leftGauntlet' },
    rightGauntlet = { template='bound_gauntlet_right', fallback='daedric_gauntlet_right', nameKey='BoundArmorRightGauntletName', weightKey='rightGauntlet' },
}

local generated = {} -- piece/tier/trait signature -> generated record id
local generatedEnchantments = {} -- cuirass perk signature -> enchantment id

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

local function pieceWeight(def)
    local weights = cfg.pieceWeights or {}
    return math.max(0.01, tonumber(weights[def.weightKey]) or 1.0)
end

local function pieceBaseArmor(upgraded)
    if upgraded then return math.max(1.0, tonumber(cfg.maelstromArmorPerPiece) or 132.0) end
    return math.max(1.0, tonumber(cfg.baseArmorPerPiece) or 59.0)
end

local function traitSignature(traits)
    traits = type(traits) == 'table' and traits or {}
    return string.format('b%d-d%d-i%s', traits.mysticBanishment == true and 1 or 0,
        traits.mysticDisruption == true and 1 or 0, tostring(traits.bonusKey or 'spell'))
end

local function ensureCuirassEnchantment(traits)
    traits = type(traits) == 'table' and traits or {}
    local bonus = itemRules.bonus(traits.bonusKey)
    if traits.mysticBanishment ~= true and traits.mysticDisruption ~= true and not bonus then return nil end
    local sig = traitSignature(traits)
    local existing = generatedEnchantments[sig]
    if existing and core.magic.enchantments.records[existing] then return existing end

    local effects = {}
    if traits.mysticBanishment == true then
        local amount = math.max(0.0, tonumber(cfg.banishmentElementalResistancePercent) or 15.0)
        for _, id in ipairs({'resistfire','resistfrost','resistshock'}) do
            effects[#effects+1] = { id=id, range=core.magic.RANGE.Self, area=0, duration=0, magnitudeMin=amount, magnitudeMax=amount }
        end
    end
    if traits.mysticDisruption == true then
        local amount = math.max(0.0, tonumber(cfg.disruptionMagicResistancePercent) or 10.0)
        effects[#effects+1] = { id='resistmagicka', range=core.magic.RANGE.Self, area=0, duration=0, magnitudeMin=amount, magnitudeMax=amount }
    end
    -- Combine overlapping perk/item resistances into one fixed CE component.
    -- Absorption uses the existing neutral Requiem effect and pooled owner.
    local function addBonus(id, amount)
        amount = math.max(0, tonumber(amount) or 0)
        if amount <= 0 then return end
        for _, effect in ipairs(effects) do
            if effect.id == id then
                effect.magnitudeMin = effect.magnitudeMin + amount
                effect.magnitudeMax = effect.magnitudeMax + amount
                return
            end
        end
        effects[#effects+1] = {id=id, range=core.magic.RANGE.Self, area=0,
            duration=0, magnitudeMin=amount, magnitudeMax=amount}
    end
    if bonus then
        addBonus('resistmagicka', bonus.magicResistance)
        addBonus('resistshock', bonus.shockResistance)
        if tonumber(bonus.spellAbsorption) and bonus.spellAbsorption > 0 then
            local effect = (((balance.pureBonuses or {}).effects or {}).spellAbsorption or {}).id
            if not effect or effect == '' then return nil, 'missing-owned-absorption-effect' end
            addBonus(effect, bonus.spellAbsorption)
        end
    end
    if #effects == 0 then return nil end

    local draft = core.magic.enchantments.createRecordDraft({
        type=core.magic.ENCHANTMENT_TYPE.ConstantEffect,
        charge=0, cost=0, isAutocalc=false, effects=effects,
    })
    local ok, rec = pcall(world.createRecord, draft)
    if not ok or not rec then return nil, 'enchant-create-failed:' .. tostring(rec) end
    generatedEnchantments[sig] = tostring(rec.id)
    if requiemDebugEnabled() then print(string.format('%s ENCHANT | piece=cuirass sig=%s id=%s effects=%d', TAG, sig, tostring(rec.id), #effects)) end
    return generatedEnchantments[sig]
end

local function ensureRecord(pieceKey, upgraded, traits)
    local def = defs[pieceKey]
    if not def then return nil, 'unknown-piece:' .. tostring(pieceKey) end
    local tier = upgraded and 'maelstrom' or 'base'
    local sig = pieceKey == 'cuirass' and traitSignature(traits) or 'plain'
    local key = pieceKey .. '|' .. tier .. '|' .. sig
    local expectedEnchant, enchantErr = nil, nil
    if pieceKey == 'cuirass' then expectedEnchant, enchantErr = ensureCuirassEnchantment(traits) end
    if enchantErr then return nil, enchantErr end

    local existing = generated[key]
    if existing then
        local existingRecord = armorRecord(existing)
        if existingRecord and enchantId(existingRecord) == tostring(expectedEnchant or '') then return existing end
    end

    local template = armorRecord(def.template) or armorRecord(def.fallback)
    if not template then return nil, 'missing-template:' .. tostring(def.template) .. '/' .. tostring(def.fallback) end

    local okDraft, draft = pcall(Armor.createRecordDraft, {
        template = template,
        name = L(def.nameKey),
        baseArmor = pieceBaseArmor(upgraded),
        weight = pieceWeight(def),
        value = 0,
        -- Never inherit vanilla Bound Armor enchantments. Only the cuirass
        -- receives Requiem's perk-driven Constant Effect enchantment.
        enchant = expectedEnchant or '',
    })
    if not okDraft or not draft then return nil, 'draft-failed:' .. tostring(draft) end

    local okRecord, record = pcall(world.createRecord, draft)
    if not okRecord or not record then return nil, 'create-record-failed:' .. tostring(record) end
    generated[key] = tostring(record.id)
    if requiemDebugEnabled() then print(string.format('%s RECORD | piece=%s tier=%s generated=%s template=%s templateEnchant=%s enchant=%s AR=%.1f weight=%.2f',
        TAG, pieceKey, tier .. '/' .. sig, tostring(record.id), tostring(template.id),
        enchantId(template) ~= '' and enchantId(template) or '-',
        enchantId(record) ~= '' and enchantId(record) or '-',
        pieceBaseArmor(upgraded), pieceWeight(def))) end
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
    if data.reply == true then actor:sendEvent('RequiemBoundArmorPurged', { removed=removed }) end
    if removed > 0 then if requiemDebugEnabled() then print(string.format('%s PURGE | actor=%s removed=%d', TAG, tostring(actor.id), removed)) end end
end

local function createSet(data)
    if type(data) ~= 'table' or not validActor(data.actor) then return end
    local actor = data.actor
    local inv = Actor.inventory(actor)
    if not inv then return end
    local token = tostring(data.token or '')
    -- Authenticate the item trait against the live native lifetime marker.
    -- Never accept arbitrary bonus magnitudes, a source key, or an expired
    -- marker supplied in the local request as authority for a generated item.
    local marker = nil
    for _, active in pairs(Actor.activeSpells(actor)) do
        if tostring(active.activeSpellId or '') == tostring(data.activeSpellId or '')
            and tostring(active.id or '') == tostring(data.markerSpellId or '') then
            marker = active
            break
        end
    end
    if not marker then
        actor:sendEvent('RequiemBoundArmorCreated', {token=token, ok=false, reason='missing-active-marker'})
        return
    end
    local itemInfo = itemRules.markerInfo(marker.id)
    local baseSpell = itemInfo and itemInfo.spellId or tostring(marker.id or ''):gsub('_mystic_maelstrom_%d+$', '')
    local meta = catalog.get(baseSpell)
    if not meta or meta.implemented == false or not catalog.hasTag(meta, 'boundArmor')
        or tostring(baseSpell) ~= tostring(data.spellId or '') then
        actor:sendEvent('RequiemBoundArmorCreated', {token=token, ok=false, reason='marker-spell-mismatch'})
        return
    end
    local upgraded = data.mysticMaelstrom == true
    local traits = {
        mysticBanishment = data.mysticBanishment == true,
        mysticDisruption = data.mysticDisruption == true,
        bonusKey = itemInfo and itemInfo.bonusKey or nil,
    }
    local created = {}

    for pieceKey in pairs(defs) do
        local recordId, err = ensureRecord(pieceKey, upgraded, traits)
        if not recordId then
            for _, obj in pairs(created) do removeObject(obj) end
            actor:sendEvent('RequiemBoundArmorCreated', { token=token, ok=false, reason=err })
            if requiemDebugEnabled() then print(string.format('%s CREATE FAILED | token=%s piece=%s reason=%s', TAG, token, pieceKey, tostring(err))) end
            return
        end
        local okObj, obj = pcall(world.createObject, recordId, 1)
        if not okObj or not obj then
            for _, old in pairs(created) do removeObject(old) end
            actor:sendEvent('RequiemBoundArmorCreated', { token=token, ok=false, reason='object-create-failed:'..pieceKey })
            return
        end
        local okMove = pcall(function() obj:moveInto(inv) end)
        if not okMove then
            pcall(obj.remove, obj, 1)
            for _, old in pairs(created) do removeObject(old) end
            actor:sendEvent('RequiemBoundArmorCreated', { token=token, ok=false, reason='move-into-failed:'..pieceKey })
            return
        end
        created[pieceKey] = obj
    end

    actor:sendEvent('RequiemBoundArmorCreated', {
        token=token, ok=true, items=created, mysticMaelstrom=upgraded,
        mysticBanishment=traits.mysticBanishment, mysticDisruption=traits.mysticDisruption,
        bonusKey=traits.bonusKey,
    })
    if requiemDebugEnabled() then print(string.format('%s CREATE | token=%s actor=%s tier=%s pieces=8 banishment=%s disruption=%s', TAG, token, tostring(actor.id), upgraded and 'maelstrom' or 'base', tostring(traits.mysticBanishment), tostring(traits.mysticDisruption))) end
end

local function cleanup(data)
    if type(data) ~= 'table' then return end
    local removed = 0
    for _, obj in pairs(data.items or {}) do
        if removeObject(obj) then removed = removed + 1 end
    end
    if data.actor and validActor(data.actor) then
        data.actor:sendEvent('RequiemBoundArmorCleaned', { token=data.token, removed=removed })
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
        RequiemBoundArmorCreate = createSet,
        RequiemBoundArmorCleanup = cleanup,
        RequiemBoundArmorPurge = purge,
    },
}
