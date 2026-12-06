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
-- Telvanni Bug Musk and Skooma each have one refreshing special-bottle slot.
--
-- Multi-effect potions are split into one managed active spell per effect so a
-- conflict in one effect never removes unrelated effects from the same potion.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local types = require('openmw.types')
local core = require('openmw.core')
local self = require('openmw.self')
local balance = require('scripts.Requiem.balance_config')
local potionCatalog = require('scripts.Requiem.potion_catalog')
local potionRules = require('scripts.Requiem.potion_balance_rules')
local replacements = require('scripts.Requiem.potion_replacements')
local effectCatalog = require('scripts.Requiem.alchemy_mvp_effects')
local quality = require('scripts.Requiem.alchemy_quality')
local consumables = require('scripts.Requiem.consumable_database')

local Actor = types.Actor
local Potion = types.Potion
local cfg = ((balance.alchemyMvp or {}).potionEffectPriority or {})
local alchemyCfg = balance.alchemyMvp or {}
local musk = alchemyCfg.telvanniBugMusk
local MUSK_KEY = 'telvanniBugMusk'
local drug=alchemyCfg.skooma
local DRUG_KEY='skooma'
local drugRules=require('scripts.Requiem.skooma_rules')
local drugState
local TAG = '[Requiem:PotionPriority] '

local scanAccumulator = 0.0
local managed = {}          -- effectKey -> { activeSpellId, tierKey, recordId }
local managedIds = {}       -- activeSpellId -> effectKey
local retiredIds = {}       -- queued removals must never become incoming potions again
local deferredCandidates = {} -- a new bottle waits for an unbound canceled add
local pendingAdverse = {} -- consumed mixed source -> still-unsubmitted adverse payloads

local staticTierByRecordId = {}
local effectKeyByMagicId = {}
local adverseKeyBySelector = {}

local function lower(v)
    return string.lower(tostring(v or ''))
end

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback end
    return v
end

-- Explicit special bottles join the existing slot/save/refresh owner.
-- It never enters the ingredient catalogue or ordinary potion recipes.
local function effectDefinition(key)
    if key == MUSK_KEY then return {magicEffectId=musk.effectId} end
    if key == DRUG_KEY then return {magicEffectId=drug.effectId} end
    return effectCatalog.get(key)
end
local function canonicalRecordId(key, tier)
    if tier == 'ingredient' then return potionCatalog.tasteSpellId(key) end
    if key == MUSK_KEY then return musk.recordId end
    if key == DRUG_KEY then return drug.recordId end
    return potionCatalog.recordId(key, tier)
end
local function priorityRank(tier)
    if tier == 'ingredient' then return 0 end
    return quality.index(tier)
end
local function supportedEffect(key)
    return key == MUSK_KEY or key == DRUG_KEY or effectCatalog.isSupported(key)
end

for effectKey, line in pairs(potionCatalog.lines or {}) do
    for tierKey, recordId in pairs((line and line.records) or {}) do
        if recordId and recordId ~= '' and not effectCatalog.isPoison(effectKey) then
            staticTierByRecordId[lower(recordId)] = lower(tierKey)
        end
    end
end

-- An alias can be used before the inventory scan. Its tier is authored, rather
-- than inferred from price/model, and only its converted ordinary payload counts.
if (alchemyCfg.normalization or {}).enabled == true then
    for sourceId, row in pairs(replacements.aliases) do
        local record = Potion.records[sourceId]
        local def = effectCatalog.get(row.effectKey)
        if record and (not record.mwscript or record.mwscript == '') and def
            and not effectCatalog.isPoison(row.effectKey) and record.effects and #record.effects == 1
            and lower(record.effects[1].id) == lower(def.magicEffectId) then
            staticTierByRecordId[sourceId] = row.tierKey
        end
    end
end

for effectKey, def in pairs(effectCatalog.effects or {}) do
    if def and def.supported == true and not effectCatalog.isPoison(effectKey) and def.magicEffectId then
        effectKeyByMagicId[lower(def.magicEffectId)] = effectKey
    elseif def and def.bottleEffectId then
        adverseKeyBySelector[lower(def.bottleEffectId)] = effectKey
    end
end
staticTierByRecordId[musk.recordId] = 'standard'
effectKeyByMagicId[musk.effectId] = MUSK_KEY
staticTierByRecordId[drug.recordId]='standard'
effectKeyByMagicId[drug.effectId]=DRUG_KEY

local function projectedDrug()
    if not drugState then return end
    return drugRules.project(drugState,core.getGameTime(),core.getSimulationTime(),core.getGameTimeScale())
end
local function khajiit()
    if not types.NPC or not types.NPC.record then return false end
    local ok,record=pcall(types.NPC.record,self)
    return ok and record and lower(record.race)=='khajiit' or false
end
local function drugSnapshot()
    local state=projectedDrug()
    if not state then return {phase='none',penaltyPercent=0} end
    state.penaltyPercent=drugRules.penalty(state,khajiit())
    state.lethargyPenaltyPercent=khajiit() and drug.khajiitPenaltyPercent or drug.lethargyPenaltyPercent
    state.duration=state.phase=='euphoria' and drug.euphoriaSeconds or drug.lethargySeconds
    return state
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

local function potionTier(record)
    if not record then return nil end
    local id = lower(record.id)
    return staticTierByRecordId[id] or potionRules.tierForRecord(record, Potion.records)
end

local function snapshotActiveSpells(activeSpells)
    local rows = {}
    for _, spell in pairs(activeSpells) do
        rows[#rows + 1] = spell
    end
    return rows
end

local function findActiveById(activeSpells, wanted)
    wanted = tostring(wanted or '')
    if wanted == '' or not activeSpells then return nil end
    -- The installed public API exposes iteration and activeSpellId, but no
    -- getByActiveSpellId method. Always validate the exact live identity.
    for _, source in pairs(activeSpells) do
        if tostring(source.activeSpellId or '') == wanted then return source end
    end
    return nil
end

local function findManagedByRecord(activeSpells, effectKey, recordId, claimed, excluded)
    local wantedMagicId = lower(((effectDefinition(effectKey) or {}).magicEffectId))
    for _, spell in pairs(activeSpells) do
        local activeId = tostring(spell and spell.activeSpellId or '')
        if activeId ~= '' and not claimed[activeId] and not (excluded and excluded[activeId])
            and lower(spell.id) == lower(recordId) and spell.caster == nil and spell.item == nil then
            for _, effect in pairs((spell and spell.effects) or {}) do
                if lower(effect.id) == wantedMagicId then return spell end
            end
        end
    end
    return nil
end

local function reconcileManaged(activeSpells)
    local freshIds = {}
    for id in pairs(retiredIds) do
        local ok, found = pcall(findActiveById, activeSpells, id)
        if ok and not found then retiredIds[id] = nil end
    end
    for effectKey, state in pairs(managed) do
        local active = nil
        if state.activeSpellId and state.activeSpellId ~= '' then
            local ok, found = pcall(findActiveById, activeSpells, state.activeSpellId)
            if ok then active = found end
        end
        -- Active-spell IDs are normally stable across saves, but rebind by the
        -- canonical per-effect record if an engine/save transition changed one.
        -- This avoids accidentally refreshing potion duration on load.
        if not active and state.recordId and state.recordId ~= '' then
            active = findManagedByRecord(activeSpells, effectKey, state.recordId, freshIds, state.beforeIds)
            if active then state.activeSpellId = tostring(active.activeSpellId or '') end
        end
        if active and state.activeSpellId ~= '' and state.retiring then
            local ok = pcall(activeSpells.remove, activeSpells, state.activeSpellId)
            if ok then
                retiredIds[state.activeSpellId] = true
                managed[effectKey] = nil
            else freshIds[state.activeSpellId] = effectKey end
        elseif active and state.activeSpellId ~= '' then
            state.pending = nil
            state.beforeIds = nil
            freshIds[state.activeSpellId] = effectKey
        elseif state.beforeIds then
            -- Native 0.51 add returns nil and keeps its source in mQueue until
            -- a mechanics update. Repeated input interrupts can scan that same
            -- frame; never retire an accepted add merely for being unbound.
            state.pending = true
        elseif state.pending then
            -- add() queues the native instance. Keep its identity for the next
            -- scan instead of rebuilding it while that queue is being applied.
            state.pending = nil
            if state.activeSpellId ~= '' then freshIds[state.activeSpellId] = effectKey end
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
    local wantedMagicId = lower(((effectDefinition(effectKey) or {}).magicEffectId))
    local best = nil
    for _, spell in pairs(activeSpells) do
        local activeId = tostring(spell and spell.activeSpellId or '')
        if activeId ~= '' and not before[activeId] and lower(spell.id) == lower(recordId)
            and spell.caster == nil and spell.item == nil then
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
    if not state then return true end
    state.retiring = true
    if state.activeSpellId and state.activeSpellId ~= '' then
        local ok = pcall(activeSpells.remove, activeSpells, state.activeSpellId)
        if not ok then return false end
        retiredIds[state.activeSpellId] = true
        managedIds[state.activeSpellId] = nil
        managed[effectKey] = nil
    elseif state.beforeIds then
        state.pending = true
    elseif not state.pending then
        managed[effectKey] = nil
    end
    -- A nil-return add is still queued. Retain only cancellation ownership until
    -- reconciliation binds and removes that exact new per-effect instance.
    return true
end

local function applyCanonicalEffect(activeSpells, effectKey, tierKey, displayName)
    local recordId = canonicalRecordId(effectKey, tierKey)
    local record
    if tierKey == 'ingredient' then record = core.magic.spells.records[recordId]
    else record = recordId and potionRecord(recordId) end
    local effect = record and record.effects and record.effects[1] or nil
    if not record or not effect then return false, 'canonical_record_missing' end

    -- This scanner only sees effects that have already passed native
    -- application. Instant cures have therefore already executed, including
    -- cures inside a mixed potion. Native NoDuration sources can remain in the
    -- active list for a frame/second; rebuilding them would feed this scanner
    -- its own Cure Poison potion indefinitely.
    if number(effect.duration, 0) <= 0 then return true, 'already_applied' end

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

    local ok, addedId = pcall(activeSpells.add, activeSpells, options)
    if not ok then return false, tostring(addedId) end

    -- OpenMW 0.51 returns nil; activeSpellId is assigned when its queued source
    -- becomes live. Bind the canonical source with nil caster/item (our add),
    -- excluding pre-existing IDs and fresh native drinks whose caster is self.
    -- Also accept an ID when supplied by a newer compatible API.
    local activeId = addedId and tostring(addedId) or ''
    if activeId == '' then
        local added = findNewActiveSpell(activeSpells, before, recordId, effectKey)
        activeId = added and tostring(added.activeSpellId or '') or ''
    end
    managed[effectKey] = {
        activeSpellId = activeId,
        tierKey = tierKey,
        recordId = recordId,
        pending = true,
        beforeIds = before,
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
    if consumables.isBeverage(spellId) or consumables.isSkooma(spellId) and lower(spellId)~=drug.recordId then return nil end

    local tierKey = potionTier(record)
    if not tierKey then return nil end

    local parts, adverse = {}, {}
    for _, effect in pairs(spell.effects or {}) do
        local effectKey = effectKeyByMagicId[lower(effect.id)]
        local adverseKey = adverseKeyBySelector[lower(effect.id)]
        if adverseKey then
            local payload = potionRecord(potionCatalog.drinkPayloadRecordId(adverseKey, tierKey))
            if not payload or not payload.effects or #payload.effects == 0 then return nil end
            adverse[#adverse + 1] = adverseKey
        elseif not effectKey then
            -- Never dismantle a potion containing an effect this layer does not
            -- own; that could erase quest/mod effects unrelated to Requiem.
            return nil
        else
            local canonicalId = canonicalRecordId(effectKey, tierKey)
            local canonical = canonicalId and potionRecord(canonicalId) or nil
            if not canonical or not canonical.effects or not canonical.effects[1] then
                return nil
            end
            parts[#parts + 1] = effectKey
        end
    end
    if #parts == 0 and #adverse == 0 then return nil end

    return {
        tierKey = tierKey,
        tierIndex = quality.index(tierKey),
        parts = parts,
        adverse = adverse,
        special = lower(spellId) == musk.recordId or lower(spellId)==drug.recordId,
        skooma = lower(spellId)==drug.recordId,
        name = tostring(spell.name or record.name or ''),
    }
end

local function applyPendingAdverse(activeSpells)
    for sourceId, request in pairs(pendingAdverse) do
        for index = #request.keys, 1, -1 do
            local recordId = potionCatalog.drinkPayloadRecordId(request.keys[index], request.tierKey)
            local record = potionRecord(recordId)
            if record and record.effects then
                local indices = {}
                for i = 1, #record.effects do indices[#indices + 1] = i - 1 end
                -- These selectors have not applied any damage yet. Resolve
                -- native Poison resistance once, keeping contact-poison rules
                -- for absorption/reflect and the shared paralysis/Cure witness.
                local accepted = pcall(activeSpells.add, activeSpells, {
                    id=recordId, effects=indices, name=request.name, stackable=true,
                    ignoreResistances=false, ignoreSpellAbsorption=true, ignoreReflect=true,
                })
                if accepted then table.remove(request.keys, index) end
            end
        end
        if #request.keys == 0 then pendingAdverse[sourceId] = nil end
    end
end

local function resolveCandidate(activeSpells, effectKey, tierKey, displayName)
    local incoming = priorityRank(tierKey)
    local current = managed[effectKey]
    if current then
        if current.retiring then
            local previous = deferredCandidates[effectKey]
            if not previous or incoming >= priorityRank(previous.tierKey) then
                deferredCandidates[effectKey] = {tierKey=tierKey, name=displayName}
            end
            return true
        end
        local currentIndex = priorityRank(current.tierKey)
        if incoming < currentIndex then
            if cfg.debugLogging ~= false then
                if requiemDebugEnabled() then print(string.format('%sIGNORE WEAKER | effect=%s | incoming=%s | active=%s',
                    TAG, tostring(effectKey), tostring(tierKey), tostring(current.tierKey))) end
            end
            return true
        end
        -- Stronger replaces weaker. Equal strength refreshes duration by
        -- replacing the currently managed source with a fresh copy.
        if not removeManagedEffect(activeSpells, effectKey) then return false end
        if managed[effectKey] then
            deferredCandidates[effectKey] = {tierKey=tierKey, name=displayName}
            return true
        end
    end

    local ok, reason = applyCanonicalEffect(activeSpells, effectKey, tierKey, displayName)
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%s%s | effect=%s | tier=%s | reason=%s',
            TAG, ok and 'APPLY' or 'APPLY FAILED', tostring(effectKey), tostring(tierKey), tostring(reason))) end
    end
    return ok
end

local function normalizeNewPotionEffects()
    local activeSpells = Actor.activeSpells(self)
    if not activeSpells then return end

    reconcileManaged(activeSpells)
    local rows = snapshotActiveSpells(activeSpells)
    local candidates = deferredCandidates
    deferredCandidates = {}

    for _, spell in ipairs(rows) do
        local activeId = tostring(spell and spell.activeSpellId or '')
        if activeId ~= '' and not managedIds[activeId] and not retiredIds[activeId] then
            local info = analyzePotionSpell(spell)
            if info and (info.special or cfg.enabled ~= false or #info.adverse > 0) then
                -- The inventory item has already been consumed by the engine.
                -- Remove only its temporary active-spell instance, then rebuild
                -- each effect independently under Requiem priority control.
                local removed = not info.special and cfg.enabled == false
                    or pcall(activeSpells.remove, activeSpells, activeId)
                if removed then
                    retiredIds[activeId] = true
                    if info.skooma then
                        drugState=drugRules.start(core.getGameTime(),core.getSimulationTime())
                    end
                    if #info.adverse > 0 then
                        pendingAdverse[activeId] = {keys=info.adverse, tierKey=info.tierKey, name=info.name}
                    end
                    if info.special or cfg.enabled ~= false then
                        for _, effectKey in ipairs(info.parts) do
                            local previous = candidates[effectKey]
                            if not previous or quality.index(info.tierKey) >= priorityRank(previous.tierKey) then
                                candidates[effectKey] = { tierKey = info.tierKey, name = info.name }
                            end
                        end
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
    -- One native add per logical effect per scan. Multiple consumed potion
    -- rows can arrive together while their removals/additions are still queued.
    for effectKey, candidate in pairs(candidates) do
        resolveCandidate(activeSpells, effectKey, candidate.tierKey, candidate.name)
    end
    applyPendingAdverse(activeSpells)
end

local function onIngredientTasted(event)
    local row = require('scripts.Requiem.alchemy_mvp_data').get(event.recordId)
    local key = row and row.effects[1] and row.effects[1].key
    if not key then return end
    local id = potionCatalog.tasteSpellId(key)
    local record = core.magic.spells.records[id]
    local name = types.Ingredient.record(event.recordId).name
    local active = Actor.activeSpells(self)
    if cfg.enabled ~= false and not effectCatalog.isPoison(key) and record.effects[1].duration > 0 then
        normalizeNewPotionEffects()
        resolveCandidate(active, key, 'ingredient', name)
    else
        local indices = {}
        for i = 1, #record.effects do indices[i] = i - 1 end
        active:add({id=id, effects=indices, name=name, stackable=false,
            ignoreResistances=not effectCatalog.isPoison(key), ignoreSpellAbsorption=true, ignoreReflect=true})
    end
end

local function reconcileDrug()
    local state=managed[DRUG_KEY]
    if drugState and drugState.phase=='euphoria' and not (state and state.pending) then
        local effect=Actor.activeEffects(self):getEffect(drug.effectId)
        if not effect or effect.magnitude<=0 then
            drugState=drugRules.withdraw(core.getGameTime(),core.getSimulationTime())
        end
    end
end

local function onUpdate(dt)
    drugState=projectedDrug()
    local interval = math.max(0.0, number(cfg.scanIntervalSeconds, 0.0))
    if interval <= 0.0 then
        normalizeNewPotionEffects()
        reconcileDrug()
        return
    end
    scanAccumulator = scanAccumulator + math.max(0.0, number(dt, 0.0))
    if scanAccumulator < interval then return end
    scanAccumulator = 0.0
    normalizeNewPotionEffects()
    reconcileDrug()
end

local function onSave()
    local rows = {}
    for effectKey, state in pairs(managed) do
        rows[effectKey] = {
            activeSpellId = tostring(state.activeSpellId or ''),
            tierKey = tostring(state.tierKey or ''),
            recordId = tostring(state.recordId or ''),
            retiring = state.retiring == true,
            pending = state.pending == true,
            beforeIds = state.beforeIds,
        }
    end
    return { schema = 1, managed = rows, retiredIds = retiredIds,
        deferredCandidates = deferredCandidates, pendingAdverse = pendingAdverse, skooma=projectedDrug() }
end

local function onLoad(data)
    drugState=nil
    managed = {}
    managedIds = {}
    retiredIds = {}
    deferredCandidates = {}
    pendingAdverse = {}
    scanAccumulator = 0.0
    if type(data) ~= 'table' or tonumber(data.schema) ~= 1 or type(data.managed) ~= 'table' then return end
    if type(data.skooma)=='table' and (data.skooma.phase=='euphoria' or data.skooma.phase=='lethargy')
        and type(data.skooma.remaining)=='number' and data.skooma.remaining>0 then
        drugState={phase=data.skooma.phase,remaining=data.skooma.remaining,
            game=core.getGameTime(),sim=core.getSimulationTime()}
    end
    if type(data.retiredIds) == 'table' then
        for id, retired in pairs(data.retiredIds) do
            if type(id) == 'string' and retired == true then retiredIds[id] = true end
        end
    end
    for sourceId, request in pairs(type(data.pendingAdverse) == 'table' and data.pendingAdverse or {}) do
        if type(sourceId) == 'string' and type(request) == 'table' and type(request.keys) == 'table' then
            local keys = {}
            for _, key in ipairs(request.keys) do
                if potionCatalog.drinkPayloadRecordId(key, request.tierKey) then keys[#keys + 1] = key end
            end
            if #keys > 0 then pendingAdverse[sourceId] = {keys=keys, tierKey=request.tierKey, name=tostring(request.name or '')} end
        end
    end
    if type(data.deferredCandidates) == 'table' then
        for key, candidate in pairs(data.deferredCandidates) do
            if supportedEffect(key) and type(candidate) == 'table'
                and (candidate.tierKey == 'ingredient' or staticTierByRecordId[lower(canonicalRecordId(key, candidate.tierKey))]) then
                deferredCandidates[key] = {tierKey=candidate.tierKey, name=tostring(candidate.name or '')}
            end
        end
    end
    for effectKey, state in pairs(data.managed) do
        if supportedEffect(effectKey) and type(state) == 'table' then
            local activeId = tostring(state.activeSpellId or '')
            local tierKey = lower(state.tierKey)
            local validTier = tierKey == 'ingredient'
            for _, key in ipairs(quality.tiers or {}) do
                if key == tierKey then validTier = true break end
            end
            if (activeId ~= '' or state.pending == true) and validTier then
                managed[effectKey] = {
                    activeSpellId = activeId,
                    tierKey = tierKey,
                    recordId = tostring(state.recordId or ''),
                    retiring = state.retiring == true,
                    pending = state.pending == true or nil,
                    beforeIds = type(state.beforeIds) == 'table' and state.beforeIds or nil,
                }
                if activeId ~= '' then managedIds[activeId] = effectKey end
            end
        end
    end
end

if cfg.debugLogging ~= false then
    if requiemDebugEnabled() then print(TAG .. 'READY | strongest potion effect wins | weaker ignored | equal refreshes | food/alcohol/magic excluded') end
end

return {
    interfaceName = 'RequiemPotionPriority',
    interface = {
        getSkoomaState=drugSnapshot,
        getActiveStatuses=function()
            local state=drugSnapshot()
            local sourceName=(potionRecord(drug.recordId) or {}).name
            if state.phase=='euphoria' then
                local result={}
                for _,row in ipairs(drugRules.bonusEffects)do
                    local id=balance.pureBonuses.effects[row.key].id
                    result[#result+1]={kind=id,key='skooma:'..row.key,nameKey=row.nameKey,
                        effectId=id,hiddenEffectId=drug.effectId,sourceKey='Potion',sourceName=sourceName,
                        remaining=state.remaining,duration=state.duration,power=drug.bonuses[row.key],iconId=id}
                end
                return result
            end
            if state.phase~='lethargy' then return {} end
            return {{kind='skoomaLethargy',key='skoomaLethargy',nameKey='SkoomaLethargyName',
                sourceKey='Potion',sourceName=sourceName,hiddenEffectId=drug.effectId,
                remaining=state.remaining,duration=state.duration,power=state.penaltyPercent,
                iconId=balance.pureBonuses.effects.fatigueRegenerationPenalty.id}}
        end,
        isEffectActive = function(effectKey)
            local state = managed[effectKey]
            if (cfg.enabled == false and effectKey ~= MUSK_KEY and effectKey ~= DRUG_KEY) or not state
                or state.retiring or state.activeSpellId == '' then return false end
            local active = Actor.activeSpells(self)
            if not active then return false end
            local ok, source = pcall(findActiveById, active, state.activeSpellId)
            if not ok or not source or lower(source.id) ~= lower(state.recordId)
                or source.caster ~= nil or source.item ~= nil then return false end
            local wanted = lower((effectDefinition(effectKey) or {}).magicEffectId)
            for _, effect in pairs(source.effects or {}) do
                if lower(effect.id) == wanted and number(effect.durationLeft, 0) > 0 then return true end
            end
            return false
        end,
        removeEffect = function(effectKey)
            -- This public bridge owns only the shared invisibility interrupt.
            -- Split a just-consumed mixture before removing its concealment,
            -- leaving all of its unrelated effects under ordinary priority.
            if effectKey ~= 'invisibility' then return false end
            normalizeNewPotionEffects()
            deferredCandidates[effectKey] = nil
            return removeManagedEffect(Actor.activeSpells(self), effectKey)
        end,
    },
    eventHandlers = {RequiemAlchemyIngredientTasted=onIngredientTasted},
    engineHandlers = {
        onUpdate = onUpdate,
        onSave = onSave,
        onLoad = onLoad,
    },
}
