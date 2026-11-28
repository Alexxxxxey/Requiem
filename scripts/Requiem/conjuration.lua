---@omw-context player npc
-- Morrowind Requiem v0.96z81gq ACTOR-SYMMETRIC CONJURATION
-- Curated summon spells now contain a custom marker effect instead of the native
-- Summon* mechanic. Each successful cast is detected by a new activeSpellId and
-- creates an independent Lua-owned creature instance through the global script.
-- Therefore the same spell can create multiple identical creatures up to cap.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')

local balance = require('scripts.Requiem.balance_config')
local catalog = require('scripts.Requiem.spell_catalog')
local conjurationStatus = require('scripts.Requiem.conjuration_status')
local conjurationDuration = require('scripts.Requiem.conjuration_duration')
local scrollRules = require('scripts.Requiem.channel_scroll_rules')

local Actor = types.Actor
local Player = types.Player
local magicCfg = balance.magic or {}
local cfg = magicCfg.conjuration or {}
local perkCfg = ((balance.perks or {}).conjuration or {})
local DEBUG = cfg.debugLogging ~= false
local testCfg = cfg.testBootstrap or {}
local testRefillDelay = nil
local testSetupApplied = false

local scanAccum = 0.0
local sequence = 0
local seenCastIds = {}
local activeSummons = {} -- ordered logical summon instances
local orphanStatusCleanup = {} -- recordId -> pending orphan count
local dynamicStatusRecordIds = {} -- explicit GLOBAL-owned Generated status ids
local bootstrapStatusCleanupFrames = 8

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

local function actorPerks()
    return I.RequiemActorPerks or I.RequiemPerks
end

local function isPlayer()
    return self.type == Player
end

local function actorInstanceKey()
    local raw = tostring(self.id or self.recordId or 'actor')
    raw = string.gsub(raw, '[^%w_%-]', '')
    if raw == '' then raw = 'actor' end
    return raw
end

local function summonLimit()
    local perks = actorPerks()
    if perks and type(perks.getConjurationSummonLimit) == 'function' then
        local ok, value = pcall(perks.getConjurationSummonLimit)
        if ok and tonumber(value) then return math.max(1, math.floor(tonumber(value))) end
    end
    return math.max(1, math.floor(number(cfg.baseSummonLimit, 1)))
end

local function perkActive(perkId)
    local perks = actorPerks()
    if not perks or type(perks.isActive) ~= 'function' then return false end
    local ok, value = pcall(perks.isActive, perkId)
    return ok and value == true
end

local function spellDuration(spellId)
    local spellCfg = (cfg.spells or {})[spellId] or {}
    return math.max(0.1, number(spellCfg.duration, 60.0))
end

local function bindingDurationMultiplier(meta, castSource)
    if not meta then return 1.0 end
    local multiplier = 1.0
    if catalog.hasTag(meta, 'daedra') and perkActive('requiem.conjuration.stabilized_binding') then
        local masteryId = conjurationDuration.masteryPerkId(meta.rank)
        if masteryId and perkActive(masteryId) then
            local baseSkill = scrollRules.skillValue(meta.id, castSource, function()
                local skill = types.NPC.stats.skills.conjuration(self)
                return skill and tonumber(skill.base) or 0
            end)
            multiplier = multiplier * conjurationDuration.stabilizedMultiplier(meta.rank, baseSkill)
        end
    end
    if catalog.hasTag(meta, 'undead') then
        if perkActive('requiem.conjuration.ritualism') then
            multiplier = multiplier * math.max(0.0, number((perkCfg.ritualism or {}).undeadDurationMultiplier, 1.50))
        elseif perkActive('requiem.conjuration.necromancy') then
            multiplier = multiplier * math.max(0.0, number((perkCfg.necromancy or {}).undeadDurationMultiplier, 1.25))
        end
    end
    local pureBonuses = require('scripts.Requiem.pure_bonuses')
    local bonus = conjurationDuration.summonBonusPercent(meta, function(key)
        return pureBonuses.effectMagnitude(self, key)
    end)
    return multiplier * conjurationDuration.summonMultiplier(bonus)
end

local function summonVariantTier(meta)
    if not meta or not catalog.hasTag(meta, 'daedra') then return nil end

    -- Highest tier always wins. Dominion upgrades every Daedric summon,
    -- including Golden Saints, Dark Seducers and Atronachs.
    if perkActive('requiem.conjuration.oblivion_dominion') then
        return tostring((perkCfg.oblivionDominion or {}).variantTier or 'superior')
    end

    -- Aureal and Mazken are already elite Master-tier summons. Their
    -- Requiem progression deliberately has only TWO ranks: a high base rank
    -- and the highest lore rank unlocked by Dominion over Oblivion. Knowledge
    -- of Oblivion therefore does not create an artificial middle tier for them.
    if catalog.hasTag(meta, 'twoRankElite') then
        return nil
    end

    -- Knowledge of Oblivion upgrades the remaining non-elemental Daedra line.
    if perkActive('requiem.conjuration.oblivion_knowledge') then
        return tostring((perkCfg.oblivionKnowledge or {}).variantTier or 'potent')
    end

    -- Elemental Binding is deliberately qualitative: Atronach spells summon
    -- a separate potent creature version instead of buffing the normal actor.
    if catalog.hasTag(meta, 'atronach') and perkActive('requiem.conjuration.elemental_binding') then
        return tostring((perkCfg.elementalBinding or {}).variantTier or 'potent')
    end

    return nil
end

local function summonAugmentFlags(meta)
    return {
        variantTier = summonVariantTier(meta),
        -- Necromancy branch is still on the previous debug implementation and
        -- will be converted to dedicated undead variants in the next pass.
        darkInfusion = meta ~= nil and catalog.hasTag(meta, 'undead')
            and perkActive('requiem.conjuration.dark_infusion') or false,
    }
end

local function durationPreview(spellId, castSource)
    local meta = catalog.get(spellId)
    if not meta or meta.implemented == false or not catalog.hasTag(meta, 'summon') then return nil end
    local base = spellDuration(meta.id)
    local bindingMultiplier = bindingDurationMultiplier(meta, castSource)
    local normalDuration = base * bindingMultiplier

    local profile = (((balance.magicCasting or {}).spells or {})[meta.id] or {})
    local empowered = require('scripts.Requiem.spell_cast_profiles').empoweredDefinition(profile)
    local empoweredDuration = nil
    local empoweredAvailable = false
    if castSource == nil and empowered and empowered.enabled == true then
        local requiredPerk = tostring(empowered.requiredPerk or '')
        empoweredAvailable = requiredPerk == '' or perkActive(requiredPerk)
        if empoweredAvailable then
            empoweredDuration = normalDuration * math.max(0.0, number(empowered.durationMultiplier, 1.0))
        end
    end

    return {
        baseDuration = base,
        bindingMultiplier = bindingMultiplier,
        normalDuration = normalDuration,
        empoweredAvailable = empoweredAvailable,
        empoweredDuration = empoweredDuration,
    }
end

local function isSummonStatusSpellId(id)
    id=tostring(id or '')
    return string.sub(id, 1, 22) == 'requiem_summon_status_'
        or dynamicStatusRecordIds[id]==true
end

local function removeActiveSpellById(active, activeId)
    activeId = tostring(activeId or '')
    if activeId == '' then return false end
    local ok, result = pcall(active.remove, active, activeId)
    return ok and result ~= false
end

local function queueOrphanStatusCleanup(recordId)
    recordId = tostring(recordId or '')
    if recordId == '' then return end
    orphanStatusCleanup[recordId] = (orphanStatusCleanup[recordId] or 0) + 1
end

local function addSummonStatus(entry, suppliedRecordId)
    if not entry then return false end
    if not isPlayer() then return true end
    local recordId = suppliedRecordId or conjurationStatus.recordId(entry.spellId, entry.duration)
    local record = core.magic.spells.records[recordId]
    if not record then
        -- Arbitrary crafted duration bonuses need no combinatorial LOAD
        -- expansion. The successful GLOBAL spawn supplies this missing timer.
        entry.needsDynamicStatus=true
        entry.statusRecordRequested=false
        entry.statusRecordWait=0
        return false
    end

    local active = Actor.activeSpells(self)
    local sourceRecord = core.magic.spells.records[entry.spellId]
    local displayName = sourceRecord and sourceRecord.name or record.name
    local ok, err = pcall(function()
        active:add({ id = recordId, effects = { 0 }, stackable = true, name = displayName })
    end)
    if not ok then
        if DEBUG then
            if requiemDebugEnabled() then print(string.format('[Requiem:Conjuration] SUMMON STATUS ADD FAILED | instance=%s | record=%s | error=%s', tostring(entry.instanceId), recordId, tostring(err))) end
        end
        return false
    end

    -- OpenMW 0.51 can expose a freshly added ActiveSpell only on a later
    -- update.  Do not try to discover activeSpellId in this callback.
    entry.statusSpellId = recordId
    entry.statusActiveSpellId = nil
    entry.statusPendingFrames = 8
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:Conjuration] SUMMON STATUS QUEUED | instance=%s | spell=%s | record=%s | duration=%.1f',
            tostring(entry.instanceId), tostring(entry.spellId), recordId, number(entry.duration, 0.0)
        )) end
    end
    return true
end

local function onStatusReady(data)
    if not isPlayer() or type(data)~='table' then return end
    for _,entry in ipairs(activeSummons)do
        if entry.instanceId==data.instanceId and entry.spellId==data.spellId
            and entry.needsDynamicStatus and not entry.statusSpellId then
            local remaining=number(entry.duration,0)-number(entry.elapsed,0)
            local seconds=tonumber(data.duration)
            if remaining<=0 or not seconds
                or math.abs(seconds-conjurationStatus.durationSeconds(remaining))>1 then return end
            local meta=catalog.get(entry.spellId)
            local record=core.magic.spells.records[tostring(data.recordId or '')]
            local effects=record and record.effects
            local effect=effects and #effects==1 and effects[1]
            if not meta or not effect or effect.id~=meta.markerEffectId
                or effect.range~=core.magic.RANGE.Self or effect.duration~=seconds
                or effect.magnitudeMin~=1 or effect.magnitudeMax~=1
                or (tonumber(effect.area)or 0)~=0 then return end
            dynamicStatusRecordIds[record.id]=true
            -- If the native add transiently fails, retain the same bounded
            -- retry clock rather than sending a new request every frame.
            entry.statusRecordRequested=true
            entry.statusRecordWait=0
            addSummonStatus(entry,record.id)
            return
        end
    end
end

local function removeSummonStatus(entry, reason)
    if not entry then return false end
    if not isPlayer() then return true end
    local active = Actor.activeSpells(self)
    if entry.statusActiveSpellId then
        local activeId = entry.statusActiveSpellId
        entry.statusActiveSpellId = nil
        local ok = removeActiveSpellById(active, activeId)
        if DEBUG then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:Conjuration] SUMMON STATUS REMOVE | instance=%s | spell=%s | activeSpellId=%s | reason=%s | ok=%s',
                tostring(entry.instanceId), tostring(entry.spellId), tostring(activeId), tostring(reason), tostring(ok)
            )) end
        end
        return ok
    end

    -- If the summon disappeared before OpenMW exposed the id, remember one
    -- matching record for deferred cleanup.  This is the important cap=1 race.
    if entry.statusSpellId then
        queueOrphanStatusCleanup(entry.statusSpellId)
        if DEBUG then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:Conjuration] SUMMON STATUS REMOVE DEFERRED | instance=%s | spell=%s | record=%s | reason=%s',
                tostring(entry.instanceId), tostring(entry.spellId), tostring(entry.statusSpellId), tostring(reason)
            )) end
        end
        return true
    end
    return false
end

local function reconcileSummonStatuses(dt)
    if not isPlayer() then return end
    local active = Actor.activeSpells(self)
    if not active then return end
    for _,entry in ipairs(activeSummons)do
        if entry.needsDynamicStatus and not entry.statusSpellId then
            entry.statusRecordWait=number(entry.statusRecordWait,0)+math.max(0,number(dt,0))
            -- A delayed reply may no longer match the remaining lifetime, or
            -- GLOBAL's public record API may have failed transiently. Neither
            -- case may latch the UI off until the next save/load.
            if not entry.statusRecordRequested or entry.statusRecordWait>=cfg.statusRecordRetrySeconds then
                entry.statusRecordRequested=true
                entry.statusRecordWait=0
                core.sendGlobalEvent('RequiemConjurationStatusRequest',{
                    instanceId=entry.instanceId,caster=self})
            end
        end
    end

    local claimed = {}
    -- Preserve ids already bound to live logical summons, but heal ids which
    -- expired or vanished from the engine.
    local present = {}
    for _, activeSpell in pairs(active) do
        local activeId = tostring(activeSpell.activeSpellId or '')
        if activeId ~= '' then present[activeId] = true end
    end
    for _, entry in ipairs(activeSummons) do
        local activeId = tostring(entry.statusActiveSpellId or '')
        if activeId ~= '' and present[activeId] then
            claimed[activeId] = true
        elseif activeId ~= '' then
            entry.statusActiveSpellId = nil
        end
    end

    -- First consume status entries belonging to summons that were removed
    -- before their activeSpellId became visible (rapid recast/cap overflow).
    for recordId, count in pairs(orphanStatusCleanup) do
        if count > 0 then
            for _, activeSpell in pairs(active) do
                if count <= 0 then break end
                local activeId = tostring(activeSpell.activeSpellId or '')
                if tostring(activeSpell.id or '') == recordId and activeId ~= '' and not claimed[activeId] then
                    if removeActiveSpellById(active, activeId) then
                        count = count - 1
                        if DEBUG then
                            if requiemDebugEnabled() then print(string.format('[Requiem:Conjuration] SUMMON STATUS ORPHAN REMOVE | record=%s | activeSpellId=%s | remaining=%d', recordId, activeId, count)) end
                        end
                    end
                end
            end
            if count <= 0 then orphanStatusCleanup[recordId] = nil else orphanStatusCleanup[recordId] = count end
        else
            orphanStatusCleanup[recordId] = nil
        end
    end

    -- Bind each still-live summon to one previously unclaimed matching status.
    for _, entry in ipairs(activeSummons) do
        if entry.statusSpellId and not entry.statusActiveSpellId then
            local found = nil
            for _, activeSpell in pairs(active) do
                local activeId = tostring(activeSpell.activeSpellId or '')
                if tostring(activeSpell.id or '') == entry.statusSpellId and activeId ~= '' and not claimed[activeId] then
                    found = activeId
                    break
                end
            end
            if found then
                entry.statusActiveSpellId = found
                entry.statusPendingFrames = 0
                claimed[found] = true
                if DEBUG then
                    if requiemDebugEnabled() then print(string.format('[Requiem:Conjuration] SUMMON STATUS BIND | instance=%s | record=%s | activeSpellId=%s', tostring(entry.instanceId), tostring(entry.statusSpellId), found)) end
                end
            else
                entry.statusPendingFrames = math.max(0, number(entry.statusPendingFrames, 0) - 1)
            end
        end
    end

    -- Repair saves made with z81gi/gj: those builds could leave synthetic
    -- timer spells without any logical summon owner.  During the first few
    -- updates remove every unclaimed Requiem summon-status ActiveSpell.
    if bootstrapStatusCleanupFrames > 0 then
        bootstrapStatusCleanupFrames = bootstrapStatusCleanupFrames - 1
        local removed = 0
        for _, activeSpell in pairs(active) do
            local activeId = tostring(activeSpell.activeSpellId or '')
            if isSummonStatusSpellId(activeSpell.id) and activeId ~= '' and not claimed[activeId] then
                if removeActiveSpellById(active, activeId) then removed = removed + 1 end
            end
        end
        if removed > 0 and DEBUG then
            if requiemDebugEnabled() then print(string.format('[Requiem:Conjuration] SUMMON STATUS BOOTSTRAP CLEANUP | removed=%d | framesLeft=%d', removed, bootstrapStatusCleanupFrames)) end
        end
    end
end

local function spawnPayload(entry)
    local data = {
        instanceId = entry.instanceId,
        spellId = entry.spellId,
        caster = self,
        variantTier = entry.variantTier,
        darkInfusion = entry.darkInfusion == true,
        needsDynamicStatus = entry.needsDynamicStatus==true or nil,
        statusDuration = entry.needsDynamicStatus and entry.duration or nil,
    }
    if entry.spawnX ~= nil and entry.spawnY ~= nil and entry.spawnZ ~= nil then
        data.spawnX, data.spawnY, data.spawnZ = entry.spawnX, entry.spawnY, entry.spawnZ
        data.spawnRange = entry.spawnRange
        data.extendedBinding = entry.extendedBinding == true
    end
    if entry.needsDynamicStatus then entry.statusRecordRequested=true;entry.statusRecordWait=0 end
    return data
end

local function despawn(entry, reason)
    if not entry then return end
    removeSummonStatus(entry, reason)
    core.sendGlobalEvent('RequiemConjurationDespawn', {
        instanceId = entry.instanceId,
        reason = tostring(reason or 'requested'),
    })
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:Conjuration] SUMMON REMOVE | instance=%s | spell=%s | reason=%s',
            tostring(entry.instanceId), tostring(entry.spellId), tostring(reason)
        )) end
    end
end

local function removeLogicalByIndex(index, reason)
    local entry = table.remove(activeSummons, index)
    if entry then despawn(entry, reason) end
    return entry
end

local function enforceLimit()
    local limit = summonLimit()
    local extra = math.max(0, math.floor(number(require('scripts.Requiem.pure_bonuses')
        .effectMagnitude(self, 'undeadSummonSlots'), 0)))
    -- Ordinary slots are universal; extra slots can hold only tagged undead.
    -- Preserve oldest-first replacement within the overflowing category.
    local ordinary = 0
    for _, entry in ipairs(activeSummons) do
        if not catalog.hasTag(catalog.get(entry.spellId), 'undead') then ordinary = ordinary + 1 end
    end
    while extra > 0 and ordinary > limit do
        for index, entry in ipairs(activeSummons) do
            if not catalog.hasTag(catalog.get(entry.spellId), 'undead') then
                removeLogicalByIndex(index, 'ordinary-cap-overflow'); ordinary = ordinary - 1; break
            end
        end
    end
    while #activeSummons > limit + extra do
        local oldest = removeLogicalByIndex(1, 'cap-overflow')
        if DEBUG and oldest then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:Conjuration] SUMMON LIMIT | cap=%d | removed oldest instance=%s | spell=%s | remaining=%d',
                limit, tostring(oldest.instanceId), tostring(oldest.spellId), #activeSummons
            )) end
        end
    end
end

local function registerCast(activeSpell)
    local activeId = tostring(activeSpell.activeSpellId or '')
    if activeId == '' or seenCastIds[activeId] then return end

    local meta = catalog.get(activeSpell.id)
    if not meta or meta.implemented == false or not catalog.hasTag(meta, 'summon') then return end

    seenCastIds[activeId] = true
    sequence = sequence + 1
    local instanceId = string.format('rqsum:%s:%d:%s', actorInstanceKey(), sequence, activeId)

    local castContext = nil
    local casting = I.RequiemCastingController
    if casting and type(casting.consumeCastContext) == 'function' then
        local ok, value = pcall(casting.consumeCastContext, meta.id)
        if ok then castContext = value end
    end
    local castDurationMultiplier = math.max(0.0, number(castContext and castContext.durationMultiplier, 1.0))
    local bindingMultiplier = bindingDurationMultiplier(meta)
    local durationMultiplier = castDurationMultiplier * bindingMultiplier
    local duration = spellDuration(meta.id) * durationMultiplier
    local augments = summonAugmentFlags(meta)
    local entry = {
        instanceId = instanceId,
        activeSpellId = activeId,
        spellId = meta.id,
        elapsed = 0.0,
        duration = duration,
        order = sequence,
        source = castContext and castContext.source or 'external',
        empowered = castContext and castContext.empowered == true or false,
        variantTier = augments.variantTier,
        darkInfusion = augments.darkInfusion,
        spawnX = castContext and tonumber(castContext.spawnX) or nil,
        spawnY = castContext and tonumber(castContext.spawnY) or nil,
        spawnZ = castContext and tonumber(castContext.spawnZ) or nil,
        spawnRange = castContext and tonumber(castContext.spawnRange) or nil,
        extendedBinding = castContext and castContext.extendedBinding == true or false,
    }
    activeSummons[#activeSummons + 1] = entry

    -- A non-direct/native marker cast already exists in Actor.activeSpells and
    -- therefore already has a visible timer. Direct Requiem casts need the
    -- synthetic status entry below; do not duplicate the legacy/native one.
    core.sendGlobalEvent('RequiemConjurationSpawn', spawnPayload(entry))

    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:Conjuration] SUMMON CAST | spell=%s | activeSpellId=%s | instance=%s | source=%s | empowered=%s | duration=%.1f x%.2f (cast=x%.2f binding=x%.2f) | variant=%s dark=%s | logicalActive=%d | cap=%d',
            tostring(meta.id), activeId, instanceId, tostring(entry.source), tostring(entry.empowered), duration, durationMultiplier,
            castDurationMultiplier, bindingMultiplier, tostring(entry.variantTier or 'base'), tostring(entry.darkInfusion), #activeSummons, summonLimit()
        )) end
    end

    enforceLimit()
end


local function canDirectCast(spellId)
    local meta = catalog.get(spellId)
    return meta ~= nil and meta.implemented ~= false and catalog.hasTag(meta, 'summon')
end

local function scrollAuthority(spellId, castSource)
    local def = type(castSource) == 'table' and scrollRules.byRecord(castSource.recordId)
    local scrolls = I.RequiemChannelScrolls
    if not isPlayer() or not def or def.recordId ~= castSource.recordId
        or def.spellId ~= spellId or def.castType ~= 'release' or castSource.kind ~= 'scroll'
        or not scrolls or type(scrolls.isActiveSource) ~= 'function'
        or type(scrolls.consumeRelease) ~= 'function' then return nil end
    local ok, active = pcall(scrolls.isActiveSource, castSource)
    if ok and active == true then return scrolls end
end

local function castDirect(spellId, context)
    local meta = catalog.get(spellId)
    if not meta or meta.implemented == false or not catalog.hasTag(meta, 'summon') then
        if DEBUG then if requiemDebugEnabled() then print('[Requiem:Conjuration] DIRECT CAST REJECT | spell=' .. tostring(spellId) .. ' | reason=not-curated-summon') end end
        return false
    end

    context = type(context) == 'table' and context or {}
    local castSource = context.castSource
    local scrolls
    if castSource ~= nil then
        scrolls = scrollAuthority(meta.id, castSource)
        if not scrolls then return false end
    end
    local castDurationMultiplier = castSource and 1.0
        or math.max(0.0, number(context.durationMultiplier, 1.0))
    local bindingMultiplier = bindingDurationMultiplier(meta, castSource)
    local durationMultiplier = castDurationMultiplier * bindingMultiplier
    local duration = spellDuration(meta.id) * durationMultiplier
    local augments = summonAugmentFlags(meta)
    -- Validate and resolve the entire effect before consuming the receipt.
    -- A dispatched summon stays spent even if the later GLOBAL spawn fails.
    if castSource then
        local ok, consumed = pcall(scrolls.consumeRelease, castSource, meta.id)
        if not ok or consumed ~= true then return false end
    end
    sequence = sequence + 1
    local activeId = string.format('direct:%d', sequence)
    local instanceId = string.format('rqsum:%s:%d:%s', actorInstanceKey(), sequence, activeId)
    local entry = {
        instanceId = instanceId,
        activeSpellId = activeId,
        spellId = meta.id,
        elapsed = 0.0,
        duration = duration,
        order = sequence,
        source = tostring(context.source or 'direct'),
        empowered = castSource == nil and context.empowered == true,
        variantTier = augments.variantTier,
        darkInfusion = augments.darkInfusion,
        spawnX = tonumber(context.spawnX),
        spawnY = tonumber(context.spawnY),
        spawnZ = tonumber(context.spawnZ),
        spawnRange = tonumber(context.spawnRange),
        extendedBinding = context.extendedBinding == true,
    }
    activeSummons[#activeSummons + 1] = entry
    addSummonStatus(entry)

    core.sendGlobalEvent('RequiemConjurationSpawn', spawnPayload(entry))

    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:Conjuration] SUMMON CAST | spell=%s | activeSpellId=%s | instance=%s | source=%s | empowered=%s | duration=%.1f x%.2f (cast=x%.2f binding=x%.2f) | variant=%s dark=%s | spawn=%s range=%.0f extended=%s | logicalActive=%d | cap=%d | direct=true',
            tostring(meta.id), activeId, instanceId, tostring(entry.source), tostring(entry.empowered), duration,
            durationMultiplier, castDurationMultiplier, bindingMultiplier, tostring(entry.variantTier or 'base'), tostring(entry.darkInfusion),
            entry.spawnX and 'aimed' or 'fallback', number(entry.spawnRange, 0.0), tostring(entry.extendedBinding), #activeSummons, summonLimit()
        )) end
    end

    enforceLimit()
    return true, instanceId
end

local function scanNewCasts()
    for _, activeSpell in pairs(Actor.activeSpells(self)) do
        registerCast(activeSpell)
    end
end

local function updateDurations(dt)
    local i = #activeSummons
    while i >= 1 do
        local entry = activeSummons[i]
        entry.elapsed = number(entry.elapsed, 0.0) + dt
        if entry.elapsed + 0.0001 >= entry.duration then
            removeLogicalByIndex(i, 'duration-expired')
        end
        i = i - 1
    end
end

local function onSummonGone(data)
    if type(data) ~= 'table' then return end
    local instanceId = tostring(data.instanceId or '')
    if instanceId == '' then return end
    for i = #activeSummons, 1, -1 do
        if activeSummons[i].instanceId == instanceId then
            local entry = table.remove(activeSummons, i)
            removeSummonStatus(entry, data.reason or 'summon-gone')
            if DEBUG then
                if requiemDebugEnabled() then print(string.format(
                    '[Requiem:Conjuration] SUMMON GONE | instance=%s | spell=%s | reason=%s | logicalActive=%d',
                    instanceId, tostring(entry.spellId), tostring(data.reason), #activeSummons
                )) end
            end
            break
        end
    end
end

local function applyTestRefillIfReady(dt)
    if not isPlayer() then return end
    if testRefillDelay == nil then return end
    testRefillDelay = testRefillDelay - dt
    if testRefillDelay > 0 then return end
    testRefillDelay = nil
    local stat = Actor.stats.dynamic.magicka(self)
    if not stat then return end
    local maximum = math.max(0.0, number(stat.base, 0.0) + number(stat.modifier, 0.0))
    stat.current = maximum
    if DEBUG then
        if requiemDebugEnabled() then print(string.format('[Requiem:ConjurationTest] Magicka refilled after test effect | max=%.2f', maximum)) end
    end
end

local function applyTestSetup(_data)
    if not isPlayer() then return end
    if testCfg.enabled ~= true then return end
    if testSetupApplied then
        if DEBUG then if requiemDebugEnabled() then print('[Requiem:ConjurationTest] SETUP SKIP | already-applied=true') end end
        return
    end
    -- Mark first: even if a later optional test action fails, this event must not
    -- duplicate spells/effects on the next frame.
    testSetupApplied = true

    local skillTarget = math.max(0, math.floor(number(testCfg.setConjurationSkill, 100)))
    local skill = types.NPC.stats.skills.conjuration(self)
    if skill then skill.base = skillTarget end

    local spellbook = Actor.spells(self)
    local added = 0
    if testCfg.grantAllImplementedSpells == true then
        for _, meta in ipairs(catalog.forSchool('conjuration', true)) do
            local record = core.magic.spells.records[meta.id]
            if record then
                spellbook:add(record)
                added = added + 1
            end
        end
    end
    -- Daedra control spells are not summon catalog entries, but belong to the same test fixture.
    for _, id in ipairs({'requiem_conj_banish_daedra','requiem_conj_command_daedra'}) do
        local record=core.magic.spells.records[id]
        if record then spellbook:add(record); added=added+1 end
    end

    local selectedId = tostring(testCfg.selectSpellId or '')
    local selected = false
    if selectedId ~= '' then
        local selectedRecord = core.magic.spells.records[selectedId]
        if selectedRecord then
            selected = pcall(Actor.setSelectedSpell, self, selectedRecord)
        end
    end

    -- z81gm: Requiem leveling intentionally owns the BASE Magicka value and
    -- restores it every update.  Therefore direct writes to magicka.base (and
    -- console SetMagicka attempts above the current maximum) cannot be used for
    -- this fixture.  Use one canonical Requiem Fortify Max Magicka ActiveSpell
    -- instead.  Its modifier survives the authoritative base-resource pass.
    --
    -- Always remove every previous test instance first.  This both repairs old
    -- z81gg saves with thousands of duplicates and guarantees that this setup
    -- can never stack the developer effect across loads.
    local testId = tostring(testCfg.maxMagickaTestSpellId or '')
    local removedLegacyEffects = 0
    local testEffectApplied = false
    if testId ~= '' then
        local active = Actor.activeSpells(self)
        local ids = {}
        for _, activeSpell in pairs(active) do
            if tostring(activeSpell.id or '') == testId and activeSpell.activeSpellId then
                ids[#ids + 1] = activeSpell.activeSpellId
            end
        end
        for _, activeId in ipairs(ids) do
            local ok = pcall(function() active:remove(activeId) end)
            if ok then removedLegacyEffects = removedLegacyEffects + 1 end
        end
        -- Keep the developer spell out of the normal spellbook; only its single
        -- timed ActiveSpell instance should exist during the summon test.
        pcall(function() spellbook:remove(testId) end)

        local record = core.magic.spells.records[testId]
        if record and active then
            local ok = pcall(function()
                active:add({
                    id = testId,
                    effects = { 0 },
                    caster = self,
                    stackable = false,
                    ignoreResistances = true,
                    ignoreSpellAbsorption = true,
                    ignoreReflect = true,
                })
            end)
            testEffectApplied = ok == true
        end
    end

    -- The pure-bonus layer applies the +Max Magicka modifier on its update.
    -- Refill a fraction of a second later, after the modifier has propagated.
    testRefillDelay = testEffectApplied and 0.20 or nil

    local magicka = Actor.stats.dynamic.magicka(self)
    local baseNow = magicka and number(magicka.base, 0.0) or 0.0
    local modifierNow = magicka and number(magicka.modifier, 0.0) or 0.0
    if requiemDebugEnabled() then print(string.format(
        '[Requiem:ConjurationTest] READY | oneShot=true | Conjuration=%d | curatedSpellsAdded=%d | selected=%s(%s) | baseMagicka=%.2f | modifierBeforePropagation=%.2f | legacyTestEffectsRemoved=%d | singleMaxMagickaTestEffect=%s',
        skillTarget, added, tostring(selected), selectedId, baseNow, modifierNow, removedLegacyEffects, tostring(testEffectApplied)
    )) end
end

local function onUpdate(dt)
    if magicCfg.enabled == false then return end
    dt = math.max(0.0, number(dt, 0.0))
    applyTestRefillIfReady(dt)
    updateDurations(dt)
    reconcileSummonStatuses(dt)

    scanAccum = scanAccum + dt
    local interval = math.max(0.02, number(magicCfg.summonLimitCheckIntervalSeconds, 0.05))
    if scanAccum >= interval then
        scanAccum = 0.0
        scanNewCasts()
        enforceLimit()
    end
end

local function onInit()
    scanAccum = 0.0
    sequence = 0
    seenCastIds = {}
    activeSummons = {}
    orphanStatusCleanup = {}
    dynamicStatusRecordIds = {}
    bootstrapStatusCleanupFrames = 8
    testRefillDelay = nil
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:Conjuration] v0.96z81gq armed | actor=%s | Lua multi-instance summons | base cap=%d | overflow=remove oldest | identical summons CAN stack',
            tostring(self.id), math.max(1, math.floor(number(cfg.baseSummonLimit, 1)))
        )) end
    end
end

local function activeSnapshot()
    local out = {}
    for i, entry in ipairs(activeSummons) do
        out[i] = {
            instanceId = entry.instanceId,
            spellId = entry.spellId,
            duration = entry.duration,
            remaining = math.max(0.0, entry.duration - entry.elapsed),
            empowered = entry.empowered == true,
            variantTier = entry.variantTier,
            source = entry.source,
            order = entry.order,
            statusActiveSpellId = entry.statusActiveSpellId,
        }
    end
    return out
end

local function onSave()
    return {
        sequence = sequence,
        seenCastIds = seenCastIds,
        activeSummons = activeSummons,
        orphanStatusCleanup = orphanStatusCleanup,
        dynamicStatusRecordIds = dynamicStatusRecordIds,
        testSetupApplied = testSetupApplied,
    }
end

local function onLoad(data)
    data = type(data) == 'table' and data or {}
    sequence = data.sequence or 0
    seenCastIds = data.seenCastIds or {}
    activeSummons = data.activeSummons or {}
    orphanStatusCleanup = data.orphanStatusCleanup or {}
    dynamicStatusRecordIds = type(data.dynamicStatusRecordIds)=='table' and data.dynamicStatusRecordIds or {}
    for _,entry in ipairs(activeSummons)do
        if entry.needsDynamicStatus and not entry.statusSpellId then
            entry.statusRecordRequested=false;entry.statusRecordWait=0
        end
    end
    testSetupApplied = data.testSetupApplied == true
    scanAccum = 0.0
    testRefillDelay = nil
    bootstrapStatusCleanupFrames = 8
    -- The engine restores the native status and GLOBAL restores the same
    -- creature references. Resume their remaining timer; never summon again.
end

return {
    interfaceName = 'RequiemConjuration',
    interface = {
        version = 9,
        getSummonLimit = summonLimit,
        canDirectCast = canDirectCast,
        castDirect = castDirect,
        getActiveSummons = activeSnapshot,
        getDurationPreview = durationPreview,
    },
    engineHandlers = {
        onInit = onInit,
        onUpdate = onUpdate,
        onSave = onSave,
        onLoad = onLoad,
    },
    eventHandlers = {
        RequiemConjurationTestSetup = applyTestSetup,
        RequiemConjurationSummonGone = onSummonGone,
        RequiemConjurationStatusReady = onStatusReady,
    },
}
