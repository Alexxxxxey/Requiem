---@omw-context local
-- Shared victim-local poison receiver. Native active spells own poison damage,
-- resistance, Cure Poison and durations; Combat owns the shared knockout debt.
local self = require('openmw.self')
local types = require('openmw.types')
local Actor = types.Actor
local markerId = 'requiem_poison_paralysis'
local cfg, animalProcs, core, debugLog, knockout, interfaces
local prefix = 'poison-paralysis:'
local leaseKey, releasePending, adoptionPending
local cleanupNeeded = false
local failureReason
local protectionRemaining = 0
local episode, episodeApplied = nil, false
local retired = {}
local empty = {}

local function engine()
    core = core or require('openmw.core')
    return core
end
local function config()
    cfg = cfg or require('scripts.Requiem.balance_config').alchemyPoison
    return cfg
end
local function magnitude(effects, id)
    local effect = effects:getEffect(id)
    return effect and tonumber(effect.magnitude) or 0
end
local function label(value)
    local ok, text = pcall(tostring, value)
    return ok and text or '<unprintable>'
end
-- Called only for contact/results and actual state transitions. Untouched
-- actors neither import the logger nor format/check debug output each frame.
local function logEvent(event, reason, source, procId, resistance, activeId, ok, detail, receipt)
    debugLog = debugLog or require('scripts.Requiem.debug_log')
    if not debugLog.enabled() then return end
    if resistance == nil then
        local effects = Actor.activeEffects(self)
        resistance = magnitude(effects, 'resistpoison') - magnitude(effects, 'weaknesstopoison')
    end
    local payload = ''
    if receipt then
        local rows = {}
        for _, effect in pairs(receipt.effects or {}) do
            rows[#rows + 1] = string.format('%s[%s left=%s duration=%s magnitude=%s]',
                label(effect.id), label(effect.index), label(effect.durationLeft),
                label(effect.duration), label(effect.magnitudeThisFrame))
        end
        payload = ' | effects=' .. table.concat(rows, ',')
    end
    debugLog.print(string.format(
        '[Requiem:AnimalPoison] event=%s ok=%s reason=%s | target=%s source=%s proc=%s active=%s | poisonRes=%.2f protection=%.2f knockoutLease=%s releasePending=%s episode=%s%s%s',
        event, label(ok), reason, label(self), label(source), label(procId), label(activeId),
        resistance, protectionRemaining, label(leaseKey), label(releasePending == true), label(episode),
        detail ~= nil and (' | detail=' .. label(detail)) or '', payload))
end
local function retire(id, reason, receipt, resistance)
    if retired[id] then return end
    retired[id] = true
    logEvent('source-retired', reason, receipt and receipt.caster,
        receipt and receipt.id, resistance, id, false, nil, receipt)
end
local function ownerReady()
    interfaces = interfaces or require('openmw.interfaces')
    local owner = interfaces.Combat and interfaces.Combat.requiemNativeKnockout
    return owner and type(owner.has) == 'function' and type(owner.begin) == 'function'
        and type(owner.releaseOthers) == 'function'
end
local function nativeKnockout()
    knockout = knockout or require('scripts.Requiem.native_knockout')
    return knockout
end
local function noteFailure(reason, resistance, id, receipt)
    if failureReason == reason then return end
    failureReason = reason
    logEvent('knockout-unavailable', reason, receipt and receipt.caster,
        receipt and receipt.id, resistance, id, false)
end
local function reconcileKnockout(wanted, reason, resistance, activeId, receipt)
    if not wanted and not leaseKey and not cleanupNeeded then return false end
    if not ownerReady() then
        noteFailure('combat-owner-unavailable', resistance, activeId, receipt)
        return false
    end
    local native = nativeKnockout()
    if wanted and adoptionPending and leaseKey == wanted then
        if not native.has(wanted) then
            -- Wait for the current Combat ledger; a missing saved lease is
            -- never permission to inject another borrow into restored Fatigue.
            noteFailure('saved-lease-missing', resistance, activeId, receipt)
            return false
        end
        adoptionPending = nil
        logEvent('knockout-adopted', 'current-save', receipt and receipt.caster,
            receipt and receipt.id, resistance, activeId, true)
    end
    -- Reconcile only our namespace. A failed final resource write retains the
    -- Combat ledger's lease/debt and is retried; Sleep/Impact are never released.
    local keep = wanted and not releasePending and wanted or nil
    local released = native.releaseOthers(prefix, keep)
    cleanupNeeded = not released
    if leaseKey and (leaseKey ~= keep or not native.has(leaseKey)) then
        if native.has(leaseKey) then
            releasePending = true
            noteFailure('lease-release-pending', resistance, activeId, receipt)
            return false
        end
        local previous = leaseKey
        leaseKey, releasePending, adoptionPending = nil, nil, nil
        logEvent('knockout-released', reason, receipt and receipt.caster,
            receipt and receipt.id, resistance, activeId, true, previous)
    end
    if not released then
        noteFailure('namespace-release-pending', resistance, activeId, receipt)
        return false
    end
    if not wanted then failureReason = nil; return false end
    if leaseKey == wanted and native.has(wanted) then failureReason = nil; return true end
    if not native.begin(wanted) then
        noteFailure('lease-begin-failed', resistance, activeId, receipt)
        return false
    end
    leaseKey = wanted
    cleanupNeeded, failureReason = true, nil
    logEvent('knockout-acquired', reason, receipt and receipt.caster,
        receipt and receipt.id, resistance, activeId, true)
    return true
end
local function sourceId(spell)
    local id = spell.activeSpellId
    return id ~= nil and tostring(id) or nil
end
local function collectSources(spells, resistance)
    local live, order, present
    -- ActorActiveSpells exposes __pairs over its native list, in list order.
    -- It has no numeric __index/__ipairs; pairs preserves the first receipt.
    for _, spell in pairs(spells) do
        local id = sourceId(spell)
        if id then
            local duration
            for _, effect in pairs(spell.effects or {}) do
                if effect.id == markerId then
                    local cutoff = 0
                    if spell.id == 'requiem_taste_paralysis' then
                        local scale = require('scripts.Requiem.balance_config').alchemyMvp.ingredientTasteMultiplier
                        local seconds = config().profiles.paralysis.durations[1] * scale
                        cutoff = math.ceil(seconds) - seconds
                    end
                    if (tonumber(effect.durationLeft) or 0) > cutoff then
                        duration = math.max(duration or 0, tonumber(effect.duration) or 0)
                    end
                end
            end
            if duration then
                if not present then live, order, present = {}, {}, {} end
                present[id] = true
                local witness = false
                for _, effect in pairs(spell.effects or {}) do
                    if effect.id == 'poison' and effect.duration == duration
                        and (tonumber(effect.durationLeft) or 0) > 0
                        and tonumber(effect.magnitudeThisFrame) == 0 then witness = true; break end
                end
                if witness then live[id] = spell; order[#order + 1] = id
                else retire(id, 'poison-witness-missing', spell, resistance) end
            end
        end
    end
    for id in pairs(retired) do if not present or not present[id] then retired[id] = nil end end
    return live or empty, order or empty
end
local function finishEpisode(reason, resistance)
    if episode then retired[episode] = true end
    if episodeApplied then
        protectionRemaining = math.max(0, tonumber(config().paralysisRepeatProtectionSeconds) or 0)
    end
    logEvent('episode-ended', reason, nil, nil, resistance, episode, false)
    episode, episodeApplied = nil, false
end
local function update(dt)
    local effects = Actor.activeEffects(self)
    local resistance = magnitude(effects, 'resistpoison') - magnitude(effects, 'weaknesstopoison')
    local live, order = collectSources(Actor.activeSpells(self), resistance)
    local health = Actor.stats.dynamic.health(self)
    local alive = health.current > 0
    -- Native durations freeze while paused. Load core only for a live source
    -- or retained episode/protection, never for untouched actor contexts.
    if (episode or leaseKey or cleanupNeeded or protectionRemaining > 0 or alive and #order > 0)
        and engine().isWorldPaused() then return end
    -- Retire new receipts seen during protection before advancing its timer.
    -- They cannot become delayed paralysis when the protection later expires.
    if protectionRemaining > 0 then
        for _, id in ipairs(order) do retire(id, 'repeat-protection', live[id], resistance) end
    end
    protectionRemaining = math.max(0, protectionRemaining - math.max(0, tonumber(dt) or 0))
    local previousEpisode = episode
    local endedReason
    if episode and (not alive or not live[episode] or retired[episode]) then
        endedReason = not alive and 'dead-target' or retired[episode] and 'poison-witness-missing' or 'source-ended'
        finishEpisode(endedReason, resistance)
    end
    if alive and not episode and protectionRemaining <= 0 then
        for _, id in ipairs(order) do
            if not retired[id] then
                episode = id
                logEvent('episode-started', 'source-admitted', live[id].caster,
                    live[id].id, resistance, id, true, nil, live[id])
                break
            end
        end
    end
    for _, id in ipairs(order) do
        if id ~= episode or not alive then
            retire(id, not alive and 'dead-target' or 'another-episode-active', live[id], resistance)
        end
    end
    local desired
    if alive and episode and resistance < config().paralysisResistanceThresholdPercent then
        desired = prefix .. episode
    end
    local reason = desired and 'resistance-below-threshold'
        or endedReason or episode and 'resistance-threshold' or 'no-live-source'
    local applied = reconcileKnockout(desired, reason, resistance, episode or previousEpisode, live[episode])
    if applied then episodeApplied=true end
end
local function allowedAnimalProc(id)
    if not animalProcs then
        animalProcs = {}
        local traits = require('scripts.Requiem.balance_config').actorTraits
        if traits and traits.enabled == true then
            for _, definition in pairs(traits.onHitProcs) do
                if definition.effectId == 'poison' or definition.effectId == markerId then
                    animalProcs[definition.spellId] = definition
                end
            end
        end
    end
    return animalProcs[id]
end
local function applyAnimalPoison(attacker, procId)
    local function result(ok, reason, detail)
        logEvent('apply', reason, attacker, procId, nil, nil, ok, detail)
        return ok, reason
    end
    if type(procId) ~= 'string' or not allowedAnimalProc(procId) then return result(false, 'unsupported-proc') end
    if not attacker or not Actor.objectIsInstance(attacker) then return result(false, 'not-actor') end
    local valid, exists = pcall(function() return attacker:isValid() end)
    if not valid or not exists then return result(false, 'invalid-attacker') end
    if Actor.stats.dynamic.health(self).current <= 0 then return result(false, 'dead-target') end
    if engine().isWorldPaused() then return result(false, 'paused') end
    local definition = animalProcs[procId]
    if definition.effectId == markerId then
        update(0)
        if episode or protectionRemaining > 0 then return result(false, 'paralysis-protected') end
    end
    -- Keep core cold in untouched actor contexts, as with the threshold config.
    local record = engine().magic.spells.records[procId]
    if not record then return result(false, 'missing-proc') end
    local indices = {}
    for index, effect in ipairs(record.effects) do
        if effect.id ~= 'poison' and effect.id ~= markerId then
            return result(false, 'invalid-proc-effects', effect.id)
        end
        indices[#indices + 1] = index - 1
    end
    if #indices == 0 then return result(false, 'empty-proc') end
    -- Every damaging bite adds an independent native dose, even from the same
    -- animal in one frame. Native Poison owns each lifetime and attribution.
    -- The Scrib marker keeps its single-episode/repeat-protection policy.
    local ok, err = pcall(function()
        Actor.activeSpells(self):add({id=procId,effects=indices,caster=attacker,
            stackable=definition.effectId=='poison',ignoreResistances=false,
            ignoreSpellAbsorption=true,ignoreReflect=true})
    end)
    return result(ok, ok and 'queued' or 'apply-failed', not ok and err or nil)
end

return {
    interfaceName = 'RequiemAlchemyPoison',
    interface = {version=1,applyAnimalPoison=applyAnimalPoison},
    engineHandlers = {
        onUpdate = update,
        onSave = function()
            local suppressed = {}
            for id in pairs(retired) do suppressed[id] = true end
            return {episode=episode,episodeApplied=episodeApplied,leaseKey=leaseKey,
                releasePending=releasePending == true,
                protectionRemaining=protectionRemaining,retired=suppressed}
        end,
        onLoad = function(data)
            data = type(data) == 'table' and data or {}
            -- Combat restores its ledger separately. Do not release or acquire
            -- resource debt in onLoad; the next live update adopts its exact key.
            leaseKey = type(data.leaseKey) == 'string' and data.leaseKey:sub(1,#prefix) == prefix
                and data.leaseKey or nil
            releasePending = leaseKey and data.releasePending == true or nil
            adoptionPending = leaseKey ~= nil and not releasePending
            cleanupNeeded = leaseKey ~= nil
            failureReason = nil
            episode = type(data.episode) == 'string' and data.episode or nil
            episodeApplied = data.episodeApplied == true
            protectionRemaining = math.max(0, tonumber(data.protectionRemaining) or 0)
            retired = {}
            for id, value in pairs(type(data.retired) == 'table' and data.retired or {}) do
                if type(id) == 'string' and value == true then retired[id] = true end
            end
        end,
        onInactive = function()
            -- Inactivity releases only the technical resource lease. Its live
            -- native source/episode resumes later and does not start immunity.
            reconcileKnockout(nil, 'inactive')
        end,
    },
}
