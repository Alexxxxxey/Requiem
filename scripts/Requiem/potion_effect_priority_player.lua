---@omw-context player
-- Morrowind Requiem v0.96z80zy
-- Requiem-style potion effect priority.
--
-- Ordinary Requiem potions do not stack the same logical effect with themselves.
-- For each effect key, the strongest active potion tier wins regardless of the
-- weaker effect's remaining duration. A stronger potion replaces the weaker one;
-- a weaker potion is consumed but does not replace the stronger effect; equal
-- strength refreshes that effect. Food, alcohol, skooma, spells and enchantments
-- are deliberately outside this layer and keep their own stacking rules.
--
-- Multi-effect potions are split into one managed active spell per effect so a
-- conflict in one effect never removes unrelated effects from the same potion.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local types = require('openmw.types')
local self = require('openmw.self')
local balance = require('scripts.Requiem.balance_config')
local potionCatalog = require('scripts.Requiem.potion_catalog')
local effectCatalog = require('scripts.Requiem.alchemy_mvp_effects')
local quality = require('scripts.Requiem.alchemy_quality')
local consumables = require('scripts.Requiem.consumable_database')

local Actor = types.Actor
local Potion = types.Potion
local cfg = ((balance.alchemyMvp or {}).potionEffectPriority or {})
local alchemyCfg = balance.alchemyMvp or {}
local TAG = '[Requiem:PotionPriority] '

local scanAccumulator = 0.0
local managed = {}          -- effectKey -> { activeSpellId, tierKey, recordId }
local managedIds = {}       -- activeSpellId -> effectKey

local staticTierByRecordId = {}
local effectKeyByMagicId = {}

local function lower(v)
    return string.lower(tostring(v or ''))
end

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback end
    return v
end

for effectKey, line in pairs(potionCatalog.lines or {}) do
    for tierKey, recordId in pairs((line and line.records) or {}) do
        if recordId and recordId ~= '' then
            staticTierByRecordId[lower(recordId)] = lower(tierKey)
        end
    end
end

for effectKey, def in pairs(effectCatalog.effects or {}) do
    if def and def.supported == true and def.magicEffectId then
        effectKeyByMagicId[lower(def.magicEffectId)] = effectKey
    end
end

local function potionRecord(id)
    id = tostring(id or '')
    if id == '' then return nil end
    local ok, rec = pcall(function() return Potion.records[id] end)
    if ok and rec then return rec end
    local lid = lower(id)
    ok, rec = pcall(function() return Potion.records[lid] end)
    if ok then return rec end
    return nil
end

local function tierFromEconomics(record)
    if not record then return nil end
    local weight = number(record.weight, -9999)
    local value = number(record.value, -9999)
    for _, tierKey in ipairs(quality.tiers or {}) do
        local expectedWeight = number((alchemyCfg.tierWeights or {})[tierKey], nil)
        local expectedValue = number((alchemyCfg.tierValues or {})[tierKey], nil)
        if expectedWeight ~= nil and expectedValue ~= nil
            and math.abs(weight - expectedWeight) < 0.0001
            and math.abs(value - expectedValue) < 0.0001 then
            return tierKey
        end
    end
    return nil
end

local function potionTier(record)
    if not record then return nil end
    local id = lower(record.id)
    return staticTierByRecordId[id] or tierFromEconomics(record)
end

local function snapshotActiveSpells(activeSpells)
    local rows = {}
    for _, spell in pairs(activeSpells) do
        rows[#rows + 1] = spell
    end
    return rows
end

local function findManagedByRecord(activeSpells, effectKey, recordId, claimed)
    local wantedMagicId = lower(((effectCatalog.get(effectKey) or {}).magicEffectId))
    for _, spell in pairs(activeSpells) do
        local activeId = tostring(spell and spell.activeSpellId or '')
        if activeId ~= '' and not claimed[activeId] and lower(spell.id) == lower(recordId) then
            for _, effect in pairs((spell and spell.effects) or {}) do
                if lower(effect.id) == wantedMagicId then return spell end
            end
        end
    end
    return nil
end

local function reconcileManaged(activeSpells)
    local freshIds = {}
    for effectKey, state in pairs(managed) do
        local active = nil
        if state.activeSpellId and state.activeSpellId ~= '' then
            local ok, found = pcall(activeSpells.getByActiveSpellId, activeSpells, state.activeSpellId)
            if ok then active = found end
        end
        -- Active-spell IDs are normally stable across saves, but rebind by the
        -- canonical per-effect record if an engine/save transition changed one.
        -- This avoids accidentally refreshing potion duration on load.
        if not active and state.recordId and state.recordId ~= '' then
            active = findManagedByRecord(activeSpells, effectKey, state.recordId, freshIds)
            if active then state.activeSpellId = tostring(active.activeSpellId or '') end
        end
        if active and state.activeSpellId ~= '' then
            freshIds[state.activeSpellId] = effectKey
        else
            managed[effectKey] = nil
        end
    end
    managedIds = freshIds
end

local function activeIds(activeSpells)
    local ids = {}
    for _, spell in pairs(activeSpells) do
        local id = tostring(spell and spell.activeSpellId or '')
        if id ~= '' then ids[id] = true end
    end
    return ids
end

local function findNewActiveSpell(activeSpells, before, recordId, effectKey)
    local wantedMagicId = lower(((effectCatalog.get(effectKey) or {}).magicEffectId))
    local best = nil
    for _, spell in pairs(activeSpells) do
        local activeId = tostring(spell and spell.activeSpellId or '')
        if activeId ~= '' and not before[activeId] and lower(spell.id) == lower(recordId) then
            for _, effect in pairs((spell and spell.effects) or {}) do
                if lower(effect.id) == wantedMagicId then
                    best = spell
                    break
                end
            end
        end
        if best then break end
    end
    return best
end

local function removeManagedEffect(activeSpells, effectKey)
    local state = managed[effectKey]
    if not state then return end
    if state.activeSpellId and state.activeSpellId ~= '' then
        pcall(activeSpells.remove, activeSpells, state.activeSpellId)
        managedIds[state.activeSpellId] = nil
    end
    managed[effectKey] = nil
end

local function applyCanonicalEffect(activeSpells, effectKey, tierKey, displayName)
    local recordId = potionCatalog.recordId(effectKey, tierKey)
    local record = recordId and potionRecord(recordId) or nil
    local effect = record and record.effects and record.effects[1] or nil
    if not record or not effect then return false, 'canonical_record_missing' end

    local before = activeIds(activeSpells)
    local options = {
        id = recordId,
        effects = { 0 },
        stackable = true,
        -- The original potion effect has already passed native application.
        -- Do not roll resistance/absorption/reflection a second time when we
        -- rebuild the accepted effect under priority control.
        ignoreResistances = true,
        ignoreSpellAbsorption = true,
        ignoreReflect = true,
    }
    -- Preserve the consumed potion's visible name for multi-effect mixtures when
    -- possible. The effect itself still comes from the canonical tier record.
    if displayName and displayName ~= '' then options.name = displayName end

    local ok, err = pcall(activeSpells.add, activeSpells, options)
    if not ok then return false, tostring(err) end

    -- Instant effects (for example Cure Disease) can execute and disappear in
    -- the same frame. They need no persistent priority state.
    local duration = number(effect.duration, 0)
    if duration <= 0 then return true, 'instant' end

    local added = findNewActiveSpell(activeSpells, before, recordId, effectKey)
    if not added then return false, 'active_spell_not_found_after_add' end

    local activeId = tostring(added.activeSpellId or '')
    managed[effectKey] = {
        activeSpellId = activeId,
        tierKey = tierKey,
        recordId = recordId,
    }
    if activeId ~= '' then managedIds[activeId] = effectKey end
    return true, 'managed'
end

local function analyzePotionSpell(spell)
    if not spell or spell.temporary ~= true then return nil end
    local spellId = tostring(spell.id or '')
    if spellId == '' then return nil end

    local record = potionRecord(spellId)
    if not record then return nil end
    if consumables.isBeverage(spellId) or consumables.isSkooma(spellId) then return nil end

    local tierKey = potionTier(record)
    if not tierKey then return nil end

    local parts = {}
    for _, effect in pairs(spell.effects or {}) do
        local effectKey = effectKeyByMagicId[lower(effect.id)]
        if not effectKey then
            -- Never dismantle a potion containing an effect this layer does not
            -- own; that could erase quest/mod effects unrelated to Requiem.
            return nil
        end
        local canonicalId = potionCatalog.recordId(effectKey, tierKey)
        local canonical = canonicalId and potionRecord(canonicalId) or nil
        if not canonical or not canonical.effects or not canonical.effects[1] then
            return nil
        end
        parts[#parts + 1] = effectKey
    end
    if #parts == 0 then return nil end

    return {
        tierKey = tierKey,
        tierIndex = quality.index(tierKey),
        parts = parts,
        name = tostring(spell.name or record.name or ''),
    }
end

local function resolveCandidate(activeSpells, effectKey, tierKey, displayName)
    local incoming = quality.index(tierKey)
    local current = managed[effectKey]
    if current then
        local currentIndex = quality.index(current.tierKey)
        if incoming < currentIndex then
            if cfg.debugLogging ~= false then
                if requiemDebugEnabled() then print(string.format('%sIGNORE WEAKER | effect=%s | incoming=%s | active=%s',
                    TAG, tostring(effectKey), tostring(tierKey), tostring(current.tierKey))) end
            end
            return true
        end
        -- Stronger replaces weaker. Equal strength refreshes duration by
        -- replacing the currently managed source with a fresh copy.
        removeManagedEffect(activeSpells, effectKey)
    end

    local ok, reason = applyCanonicalEffect(activeSpells, effectKey, tierKey, displayName)
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%s%s | effect=%s | tier=%s | reason=%s',
            TAG, ok and 'APPLY' or 'APPLY FAILED', tostring(effectKey), tostring(tierKey), tostring(reason))) end
    end
    return ok
end

local function normalizeNewPotionEffects()
    if cfg.enabled == false then return end
    local activeSpells = Actor.activeSpells(self)
    if not activeSpells then return end

    reconcileManaged(activeSpells)
    local rows = snapshotActiveSpells(activeSpells)

    for _, spell in ipairs(rows) do
        local activeId = tostring(spell and spell.activeSpellId or '')
        if activeId ~= '' and not managedIds[activeId] then
            local info = analyzePotionSpell(spell)
            if info then
                -- The inventory item has already been consumed by the engine.
                -- Remove only its temporary active-spell instance, then rebuild
                -- each effect independently under Requiem priority control.
                local removed = pcall(activeSpells.remove, activeSpells, activeId)
                if removed then
                    for _, effectKey in ipairs(info.parts) do
                        resolveCandidate(activeSpells, effectKey, info.tierKey, info.name)
                    end
                    if cfg.debugLogging ~= false then
                        if requiemDebugEnabled() then print(string.format('%sNORMALIZED | potion=%s | tier=%s | effects=%d',
                            TAG, tostring(spell.id), tostring(info.tierKey), #info.parts)) end
                    end
                elseif cfg.debugLogging ~= false then
                    if requiemDebugEnabled() then print(string.format('%sNORMALIZE FAILED | potion=%s | reason=remove_failed', TAG, tostring(spell.id))) end
                end
            end
        end
    end
end

local function onUpdate(dt)
    if cfg.enabled == false then return end
    local interval = math.max(0.0, number(cfg.scanIntervalSeconds, 0.0))
    if interval <= 0.0 then
        normalizeNewPotionEffects()
        return
    end
    scanAccumulator = scanAccumulator + math.max(0.0, number(dt, 0.0))
    if scanAccumulator < interval then return end
    scanAccumulator = 0.0
    normalizeNewPotionEffects()
end

local function onSave()
    local rows = {}
    for effectKey, state in pairs(managed) do
        rows[effectKey] = {
            activeSpellId = tostring(state.activeSpellId or ''),
            tierKey = tostring(state.tierKey or ''),
            recordId = tostring(state.recordId or ''),
        }
    end
    return { schema = 1, managed = rows }
end

local function onLoad(data)
    managed = {}
    managedIds = {}
    scanAccumulator = 0.0
    if type(data) ~= 'table' or tonumber(data.schema) ~= 1 or type(data.managed) ~= 'table' then return end
    for effectKey, state in pairs(data.managed) do
        if effectCatalog.isSupported(effectKey) and type(state) == 'table' then
            local activeId = tostring(state.activeSpellId or '')
            local tierKey = lower(state.tierKey)
            local validTier = false
            for _, key in ipairs(quality.tiers or {}) do
                if key == tierKey then validTier = true break end
            end
            if activeId ~= '' and validTier then
                managed[effectKey] = {
                    activeSpellId = activeId,
                    tierKey = tierKey,
                    recordId = tostring(state.recordId or ''),
                }
                managedIds[activeId] = effectKey
            end
        end
    end
end

if cfg.debugLogging ~= false then
    if requiemDebugEnabled() then print(TAG .. 'READY | strongest potion effect wins | weaker ignored | equal refreshes | food/alcohol/magic excluded') end
end

return {
    engineHandlers = {
        onUpdate = onUpdate,
        onSave = onSave,
        onLoad = onLoad,
    },
}
