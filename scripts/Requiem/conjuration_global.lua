---@omw-context global
-- Morrowind Requiem v0.96z81gq ACTOR-SYMMETRIC SUMMON OWNER AUTHORITY
-- Global authority for Lua-owned summon creature instances.
-- Native Morrowind summon effects can only own one creature per effect ID, so
-- Requiem creates each summon as a separate world object and follows its caster/owner.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local world = require('openmw.world')
local types = require('openmw.types')
local util = require('openmw.util')

local catalog = require('scripts.Requiem.spell_catalog')
local balance = require('scripts.Requiem.balance_config')
local daedraLoadouts = require('scripts.Requiem.daedra_loadouts')
local creatureBalance = require('scripts.Requiem.creature_balance_rules')
local conjurationStatus = require('scripts.Requiem.conjuration_status')

local Actor = types.Actor
local Creature = types.Creature
local L = core.l10n('Requiem')
local cfg = ((balance.magic or {}).conjuration or {})
local perkCfg = ((balance.perks or {}).conjuration or {})
local DEBUG = cfg.debugLogging ~= false

local summons = {} -- instanceId -> { actor, spellId, creatureId, followPending }
local baseSummonRecordCache = {} -- spellId|sourceRecord -> dedicated generated summon record id
local variantRecordCache = {} -- spellId|sourceRecord|tier -> generated creature record id
local updateAccum = 0.0
local daedraCommands = {} -- targetId -> temporary Command Daedra state
local generatedDaedraProfiles = {} -- generated record id -> central family/tier
local statusRecordCache = {} -- canonical status key -> engine-generated inert timer

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

local function playerObject()
    return world.players and world.players[1] or nil
end

local function validActor(actor)
    if actor == nil then return false end
    local ok, valid = pcall(function() return actor:isValid() end)
    return ok and valid == true
end

local function ownerFromData(data)
    local caster = type(data) == 'table' and data.caster or nil
    if validActor(caster) then return caster end
    local player = playerObject()
    if validActor(player) then return player end
    return nil
end

local function statusForInstance(instanceId, owner)
    local entry=summons[tostring(instanceId or '')]
    -- A UI timer must belong to an existing player-owned summon. A separate
    -- request cannot choose a spell, payload, lifetime or another actor's pet.
    if not entry or not validActor(owner) or owner~=entry.owner or owner~=playerObject()
        or not validActor(entry.actor) then return end
    local remaining=number(entry.statusDuration,0)-number(entry.statusElapsed,0)
    if remaining<=0 or remaining~=remaining or remaining==math.huge then return end
    local meta=catalog.get(entry.spellId)
    if not meta or not meta.markerEffectId or not catalog.hasTag(meta,'summon') then return end
    local seconds=conjurationStatus.durationSeconds(remaining)
    local key=conjurationStatus.recordId(meta.id,seconds)
    local record=core.magic.spells.records[key]
    if not record then
        local cached=statusRecordCache[key]
        record=cached and core.magic.spells.records[cached] or nil
        if not record then
            local source=core.magic.spells.records[meta.id]
            local ok,created=pcall(function()
                return world.createRecord(core.magic.spells.createRecordDraft({
                    name=source and source.name or L(meta.nameKey),
                    type=core.magic.SPELL_TYPE.Spell,cost=0,starterSpellFlag=false,
                    isAutocalc=false,alwaysSucceedFlag=true,
                    effects={{id=meta.markerEffectId,range=core.magic.RANGE.Self,
                        area=0,duration=seconds,magnitudeMin=1,magnitudeMax=1}},
                }))
            end)
            if not ok or not created then return end
            record=created;statusRecordCache[key]=record.id
        end
    end
    owner:sendEvent('RequiemConjurationStatusReady',{instanceId=tostring(instanceId),
        spellId=entry.spellId,recordId=record.id,duration=seconds})
end

local function requestStatus(data)
    if type(data)~='table' then return end
    statusForInstance(data.instanceId,data.caster)
end

local function notifyGone(owner, instanceId, reason)
    if validActor(owner) then
        owner:sendEvent('RequiemConjurationSummonGone', {
            instanceId = tostring(instanceId),
            reason = tostring(reason or 'gone'),
        })
    end
end

local function removeInstance(instanceId, reason, notify)
    instanceId = tostring(instanceId or '')
    local entry = summons[instanceId]
    if not entry then return false end
    summons[instanceId] = nil

    local actor = entry.actor
    local owner = entry.owner
    if validActor(actor) then
        local ok, err = pcall(function() actor:remove() end)
        if ok then daedraLoadouts.forget(actor) end
        if DEBUG then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:ConjurationGlobal] DESPAWN | instance=%s | spell=%s | creature=%s | reason=%s | ok=%s%s',
                instanceId, tostring(entry.spellId), tostring(entry.creatureId), tostring(reason),
                tostring(ok), ok and '' or (' | error=' .. tostring(err))
            )) end
        end
    else
        daedraLoadouts.forget(actor)
        if DEBUG then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:ConjurationGlobal] DESPAWN | instance=%s | spell=%s | creature=%s | reason=%s | actor already gone',
                instanceId, tostring(entry.spellId), tostring(entry.creatureId), tostring(reason)
            )) end
        end
    end

    if notify ~= false then notifyGone(owner, instanceId, reason) end
    return true
end

local function lower(value)
    return string.lower(tostring(value or ''))
end

local function creatureRecordById(id)
    id = tostring(id or '')
    if id == '' then return nil end
    return types.Creature.records[id] or types.Creature.records[lower(id)]
end

local function hasAllowedPrefix(id, prefixes)
    if type(prefixes) ~= 'table' or #prefixes == 0 then return true end
    id = lower(id)
    for _, prefix in ipairs(prefixes) do
        prefix = lower(prefix)
        if prefix ~= '' and id:sub(1, #prefix) == prefix then return true end
    end
    return false
end

local function searchCreatureRecord(spec)
    if type(spec) ~= 'table' then return nil end
    local best, bestScore = nil, nil
    for _, record in ipairs(types.Creature.records) do
        local id = lower(record and record.id)
        local name = lower(record and record.name)
        local haystack = id .. ' ' .. name
        local matched = id ~= '' and not id:find('generated:', 1, true) and hasAllowedPrefix(id, spec.sourcePrefixes)

        if matched then
            for _, group in ipairs(spec.groups or {}) do
                local groupMatch = false
                for _, token in ipairs(group or {}) do
                    token = lower(token)
                    if token ~= '' and haystack:find(token, 1, true) then
                        groupMatch = true
                        break
                    end
                end
                if not groupMatch then
                    matched = false
                    break
                end
            end
        end

        if matched then
            for _, token in ipairs(spec.exclude or {}) do
                token = lower(token)
                if token ~= '' and haystack:find(token, 1, true) then
                    matched = false
                    break
                end
            end
        end

        if matched then
            local score = #id + (#name * 0.15)
            -- Summon-specific copies are preferable for combat allegiance/AI.
            for _, token in ipairs(spec.prefer or {}) do
                token = lower(token)
                if token ~= '' and haystack:find(token, 1, true) then score = score - 80 end
            end
            if best == nil or score < bestScore then
                best, bestScore = record, score
            end
        end
    end
    return best
end

local function summonCreatureRecord(meta)
    if not meta then return nil, 'missing-meta' end

    -- Existing vanilla summons resolve through Bethesda's GMST ids.
    if meta.creatureGmst then
        local ok, value = pcall(core.getGMST, meta.creatureGmst)
        if ok and value ~= nil then
            local id = tostring(value)
            local record = creatureRecordById(id)
            if record then return record.id or id, nil end
        end
    end

    -- New curated summons may resolve a dedicated/summon-specific record from
    -- TD/OAAB or any installed source without hard-coding a fragile record id.
    if meta.creatureSearch then
        local record = searchCreatureRecord(meta.creatureSearch)
        if record then return record.id, nil end
    end

    -- Stable direct id is the final fallback (used by vanilla Ogrim).
    if meta.creatureId then
        local record = creatureRecordById(meta.creatureId)
        if record then return record.id or tostring(meta.creatureId), nil end
        return nil, 'missing-creature-record:' .. tostring(meta.creatureId)
    end

    if meta.creatureGmst then return nil, 'gmst-or-record-unresolved:' .. tostring(meta.creatureGmst) end
    return nil, 'no-creature-resolver'
end

local function baseSummonDisplayName(meta, sourceRecord)
    if meta and meta.id == 'requiem_conj_summon_dremora' then
        return L('ConjurationDremoraKynvalName')
    end
    if meta and meta.id == 'requiem_conj_summon_golden_saint' then
        return L('ConjurationGoldenSaintPelaurigName')
    end
    if meta and meta.id == 'requiem_conj_summon_dark_seducer' then
        return L('ConjurationDarkSeducerGrakedrigName')
    end
    local name = tostring(sourceRecord and sourceRecord.name or '')
    if name ~= '' then return name end
    return tostring(meta and meta.id or 'Requiem Summon')
end

local function daedraProfile(meta,tier)
    local config=(balance.creatures or {}).daedraBalance
    if not config or config.enabled~=true then return end
    local family=config.summonProfiles and config.summonProfiles[meta and meta.id]
    local definition=family and config.families[family]
    tier=tostring(tier or '')
    if tier=='' then tier='base'end
    return definition and definition[tier],family,tier
end

local function rememberDaedraRecord(meta,tier,recordId)
    local profile,family,rank=daedraProfile(meta,tier)
    if profile then
        generatedDaedraProfiles[lower(recordId)]={family=family,tier=rank}
        creatureBalance.publishGenerated(generatedDaedraProfiles)
    end
end

local function getOrCreateBaseSummonRecord(meta, sourceCreatureId)
    local sourceRecord = creatureRecordById(sourceCreatureId)
    if not sourceRecord then return nil, 'missing-source-record' end

    local key = tostring(meta and meta.id or '?') .. '|' .. tostring(sourceRecord.id)
    local cached = baseSummonRecordCache[key]
    if cached and creatureRecordById(cached) then return cached, 'cached' end

    local draftData = {
        template = sourceRecord,
        name = baseSummonDisplayName(meta, sourceRecord),
        isEssential = false,
        isPersistent = false,
        isRespawning = false,
    }
    local okDraft, draft = pcall(Creature.createRecordDraft, draftData)
    if not okDraft or not draft then
        return nil, 'draft-failed:' .. tostring(draft)
    end
    local okCreate, created = pcall(world.createRecord, draft)
    if not okCreate or not created or not created.id then
        return nil, 'record-failed:' .. tostring(created)
    end

    baseSummonRecordCache[key] = created.id
    rememberDaedraRecord(meta,'base',created.id)
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ConjurationGlobal] BASE SUMMON RECORD | spell=%s | source=%s | generated=%s | name=%s',
            tostring(meta and meta.id), tostring(sourceRecord.id), tostring(created.id), tostring(draftData.name)
        )) end
    end
    return created.id, 'generated'
end

local function variantProfile(tier)
    tier = tostring(tier or '')
    if tier == '' then return nil end
    return (((perkCfg.summonVariants or {})[tier]))
end

local function variantSourceRecord(meta, ordinaryRecord, tier)
    local searches = meta and meta.variantSearch
    local spec = type(searches) == 'table' and searches[tier] or nil
    if type(spec) == 'table' then
        local stronger = searchCreatureRecord(spec)
        if stronger then return stronger, true end
    end
    return ordinaryRecord, false
end

local function variantDisplayName(meta, sourceRecord, tier, usedExistingStrongRecord)
    local baseName = tostring(sourceRecord and sourceRecord.name or '')
    if meta and meta.id == 'requiem_conj_summon_dremora' then
        if tier == 'superior' then return L('ConjurationDremoraValkynazName') end
        return L('ConjurationDremoraMarkynazName')
    end
    if meta and meta.id == 'requiem_conj_summon_golden_saint' then
        if tier == 'superior' then return L('ConjurationGoldenSaintAurmazlName') end
        return L('ConjurationGoldenSaintPelaurigName')
    end
    if meta and meta.id == 'requiem_conj_summon_dark_seducer' then
        if tier == 'superior' then return L('ConjurationDarkSeducerAutkendoName') end
        return L('ConjurationDarkSeducerGrakedrigName')
    end
    if meta and meta.id == 'requiem_conj_summon_ogrim' and tier == 'potent' then
        return L('ConjurationVariantOgrimTitanName')
    end
    if usedExistingStrongRecord and baseName ~= '' then return baseName end
    if tier == 'superior' then
        return L('ConjurationVariantSuperiorName', { name = baseName })
    end
    return L('ConjurationVariantPotentName', { name = baseName })
end

local function getOrCreateVariantRecord(meta, ordinaryCreatureId, tier)
    local profile = variantProfile(tier)
    if not profile then return ordinaryCreatureId, nil, 'missing-profile' end

    local ordinaryRecord = creatureRecordById(ordinaryCreatureId)
    if not ordinaryRecord then return ordinaryCreatureId, nil, 'missing-base-record' end
    local sourceRecord, usedExistingStrongRecord = variantSourceRecord(meta, ordinaryRecord, tier)
    if not sourceRecord then sourceRecord = ordinaryRecord end

    local key = tostring(meta and meta.id or '?') .. '|' .. tostring(sourceRecord.id) .. '|' .. tostring(tier)
    local cached = variantRecordCache[key]
    if cached and creatureRecordById(cached) then
        return cached, sourceRecord.id, usedExistingStrongRecord and 'existing-strong-source' or 'generated-base-source'
    end

    local combatBonus = number(profile.combatSkillBonus, 0.0)
    local magicBonus = number(profile.magicSkillBonus, 0.0)
    local draftData = {
        template = sourceRecord,
        name = variantDisplayName(meta, sourceRecord, tier, usedExistingStrongRecord),
        combatSkill = math.min(200, math.max(0, number(sourceRecord.combatSkill, 0.0) + combatBonus)),
        magicSkill = math.min(200, math.max(0, number(sourceRecord.magicSkill, 0.0) + magicBonus)),
        isEssential = false,
        isPersistent = false,
        isRespawning = false,
    }

    local okDraft, draft = pcall(Creature.createRecordDraft, draftData)
    if not okDraft or not draft then
        return ordinaryCreatureId, sourceRecord.id, 'draft-failed:' .. tostring(draft)
    end
    local okCreate, created = pcall(world.createRecord, draft)
    if not okCreate or not created or not created.id then
        return ordinaryCreatureId, sourceRecord.id, 'record-failed:' .. tostring(created)
    end

    variantRecordCache[key] = created.id
    rememberDaedraRecord(meta,tier,created.id)
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ConjurationGlobal] VARIANT RECORD | tier=%s | spell=%s | ordinary=%s | source=%s | generated=%s | sourceKind=%s | combat=%s->%s | magic=%s->%s',
            tostring(tier), tostring(meta and meta.id), tostring(ordinaryCreatureId), tostring(sourceRecord.id), tostring(created.id),
            usedExistingStrongRecord and 'installed-strong' or 'ordinary',
            tostring(sourceRecord.combatSkill), tostring(draftData.combatSkill), tostring(sourceRecord.magicSkill), tostring(draftData.magicSkill)
        )) end
    end
    return created.id, sourceRecord.id, usedExistingStrongRecord and 'existing-strong-source' or 'generated-base-source'
end

local function spawnPosition(owner, instanceId, data)
    local x, y, z = tonumber(data and data.spawnX), tonumber(data and data.spawnY), tonumber(data and data.spawnZ)
    if x and y and z then return util.vector3(x, y, z), true end

    -- Fallback near the caster when the crosshair target has no nearby walkable
    -- navmesh (sky, deep water, unreachable ledge, etc.).
    local hash = 0
    for i = 1, #instanceId do hash = (hash + string.byte(instanceId, i) * i) % 360 end
    local angle = math.rad(hash)
    local radius = math.max(80.0, number(cfg.spawnRadius, 120.0))
    return owner.position + util.vector3(math.cos(angle) * radius, math.sin(angle) * radius, 20.0), false
end

local function addMarkerAbility(actor, abilityId)
    abilityId = tostring(abilityId or '')
    if abilityId == '' then return false, 'empty-id' end
    local okSpells, spells = pcall(Actor.spells, actor)
    if not okSpells or not spells then return false, 'spells-unavailable' end
    local okAdd, err = pcall(spells.add, spells, abilityId)
    return okAdd, okAdd and nil or err
end

local function applyVariantMarker(actor, meta, data, sourceCreatureId, finalCreatureId)
    local tier = tostring(data.variantTier or '')
    if tier == '' then return end
    local profile = variantProfile(tier)
    if not profile then return end

    local abilityId = tostring(profile.markerAbilityId or '')
    local abilityOk, abilityErr = addMarkerAbility(actor, abilityId)

    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ConjurationGlobal] SUMMON VARIANT | actor=%s | spell=%s | tier=%s | source=%s | record=%s | stats=local-init | damage=x%.2f | marker=%s ok=%s%s',
            tostring(actor.id), tostring(meta and meta.id), tier, tostring(sourceCreatureId), tostring(finalCreatureId),
            number(profile.damageMultiplier, 1.0), abilityId, tostring(abilityOk), abilityErr and (' | ' .. tostring(abilityErr)) or ''
        )) end
    end
end

local function applyLegacyUndeadBuff(actor, meta, data)
    if data.darkInfusion ~= true or not catalog.hasTag(meta, 'undead') then return end
    local pcfg = perkCfg.darkInfusion or {}
    local abilityId = pcfg.markerAbilityId or 'requiem_summon_dark_infusion_ability'
    local abilityOk, abilityErr = addMarkerAbility(actor, abilityId)
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ConjurationGlobal] SUMMON BUFF LEGACY | actor=%s | spell=%s | perk=dark-infusion | health=local-init | damage=x%.2f | marker=%s ok=%s%s',
            tostring(actor.id), tostring(data.spellId),
            number(pcfg.damageMultiplier, 1.20), tostring(abilityId), tostring(abilityOk), abilityErr and (' | ' .. tostring(abilityErr)) or ''
        )) end
    end
end

local function forceSummonFriendly(actor, owner, instanceId, initialStats)
    if not actor or not actor:isValid() then return false end

    -- Mark the actor as a Requiem-owned summon in its local scripts before any
    -- ordinary creature AI has a chance to treat its caster as a hostile target.
    -- Both the summon guard and the stealth observer consume this event.
    local okBind, bindErr = pcall(function()
        actor:sendEvent('RequiemConjurationBindOwner', {
            owner = owner,
            instanceId = tostring(instanceId or ''),
            initialStats = initialStats,
        })
    end)

    -- Canonical actor-tag layer: every Requiem-created summon is marked on the
    -- instance rather than inferred from its record id. This survives generated
    -- dedicated summon records and keeps 'summoned' orthogonal to species/type.
    local okTag, tagErr = pcall(function()
        actor:sendEvent('RequiemActorTagsSet', { add = { 'summoned' } })
    end)

    -- Cancel any package inherited/started from an aggressive template before
    -- installing Follow. The built-in StartAIPackage actor event is equivalent
    -- to interfaces.AI.startPackage in the summoned creature's local context.
    pcall(function() actor:sendEvent('RemoveAIPackages', 'Combat') end)
    pcall(function() actor:sendEvent('RemoveAIPackages', 'Pursue') end)
    local okFollow, followErr = pcall(function()
        actor:sendEvent('StartAIPackage', {
            type = 'Follow',
            target = owner,
            isRepeat = true,
            cancelOther = true,
        })
    end)

    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ConjurationGlobal] FRIENDLY BIND | instance=%s | actor=%s | ownerEvent=%s%s | stats=local-init | follow=%s%s',
            tostring(instanceId), tostring(actor.id), tostring(okBind),
            okBind and '' or ('(' .. tostring(bindErr) .. ')'),
            tostring(okFollow),
            okFollow and '' or (' | error=' .. tostring(followErr))
        )) end
    end
    return okFollow
end

local function spawn(data)
    if type(data) ~= 'table' then return end
    local instanceId = tostring(data.instanceId or '')
    local spellId = tostring(data.spellId or '')
    if instanceId == '' or spellId == '' then return end
    local owner = ownerFromData(data)

    -- Idempotent if an event is ever delivered twice.
    if summons[instanceId] then return end

    local meta = catalog.get(spellId)
    if not meta or meta.implemented == false or not catalog.hasTag(meta, 'summon') then
        if DEBUG then
            if requiemDebugEnabled() then print(string.format('[Requiem:ConjurationGlobal] SPAWN FAILED | instance=%s | spell=%s | reason=not-curated-summon', instanceId, spellId)) end
        end
        notifyGone(owner, instanceId, 'spawn-failed')
        return
    end

    local approvedProfile,approvedFamily=daedraProfile(meta,data.variantTier)
    if approvedFamily and not approvedProfile then
        notifyGone(owner,instanceId,'spawn-failed')
        return
    end

    local sourceCreatureId, reason = summonCreatureRecord(meta)
    if not sourceCreatureId then
        if requiemDebugEnabled() then print(string.format('[Requiem:ConjurationGlobal] SPAWN FAILED | instance=%s | spell=%s | reason=%s', instanceId, spellId, tostring(reason))) end
        notifyGone(owner, instanceId, 'spawn-failed')
        return
    end

    -- Every Requiem summon uses its own generated Creature record, even at the
    -- base tier. Installed/vanilla records are templates only and are never
    -- instantiated directly. This keeps summon identity and future balancing
    -- completely separate from world creatures.
    local ordinaryCreatureId, baseRecordKind = getOrCreateBaseSummonRecord(meta, sourceCreatureId)
    if not ordinaryCreatureId then
        if requiemDebugEnabled() then print(string.format('[Requiem:ConjurationGlobal] SPAWN FAILED | instance=%s | spell=%s | source=%s | reason=dedicated-record:%s',
            instanceId, spellId, tostring(sourceCreatureId), tostring(baseRecordKind))) end
        notifyGone(owner, instanceId, 'spawn-failed')
        return
    end
    local creatureId = ordinaryCreatureId
    local variantSourceId, variantSourceKind = nil, nil
    if tostring(data.variantTier or '') ~= '' then
        creatureId, variantSourceId, variantSourceKind = getOrCreateVariantRecord(meta, ordinaryCreatureId, tostring(data.variantTier))
    end

    if not validActor(owner) or not owner.cell then
        if requiemDebugEnabled() then print(string.format('[Requiem:ConjurationGlobal] SPAWN FAILED | instance=%s | spell=%s | reason=no-caster-cell', instanceId, spellId)) end
        notifyGone(owner, instanceId, 'spawn-failed')
        return
    end

    local okCreate, actor = pcall(world.createObject, creatureId)
    if not okCreate or not actor then
        if requiemDebugEnabled() then print(string.format('[Requiem:ConjurationGlobal] SPAWN FAILED | instance=%s | spell=%s | creature=%s | error=%s',
            instanceId, spellId, creatureId, tostring(actor))) end
        notifyGone(owner, instanceId, 'spawn-failed')
        return
    end

    -- Replace source random weapon/shield inventories before activation; the
    -- shared exact-source owner also equips ordinary world warriors.
    daedraLoadouts.summon(actor,spellId,data.variantTier,variantSourceId or sourceCreatureId,sourceCreatureId)

    local destination, aimedPlacement = spawnPosition(owner, instanceId, data)
    local okTeleport, teleportErr = pcall(function()
        actor:teleport(owner.cell, destination, { onGround = true })
    end)
    if not okTeleport then
        local actorId=tostring(actor.id)
        local removed=pcall(function() actor:remove() end)
        if removed then daedraLoadouts.forget(actorId) end
        if requiemDebugEnabled() then print(string.format('[Requiem:ConjurationGlobal] SPAWN FAILED | instance=%s | spell=%s | creature=%s | teleport=%s',
            instanceId, spellId, creatureId, tostring(teleportErr))) end
        notifyGone(owner, instanceId, 'spawn-failed')
        return
    end

    local entry = {
        actor = actor,
        owner = owner,
        spellId = spellId,
        creatureId = creatureId,
        sourceCreatureId = sourceCreatureId,
        ordinaryCreatureId = ordinaryCreatureId,
        variantTier = data.variantTier,
        followPending = true,
        followDelay = 0.08,
        initialStats={spellId=spellId,variantTier=data.variantTier,darkInfusion=data.darkInfusion==true},
        -- Read-only UI snapshot of the actor owner's committed lifetime. It
        -- never despawns or resets a summon; the existing local timer owns that.
        statusDuration=data.needsDynamicStatus==true and tonumber(data.statusDuration) or nil,
        statusElapsed=0,
    }
    summons[instanceId]=entry
    -- Actor stat setters are permitted only in the creature's local self
    -- context. This first bind initializes them once before local Follow.
    forceSummonFriendly(actor, owner, instanceId, entry.initialStats)
    applyVariantMarker(actor, meta, data, variantSourceId or ordinaryCreatureId, creatureId)
    applyLegacyUndeadBuff(actor, meta, data)
    if data.needsDynamicStatus==true then statusForInstance(instanceId,owner) end

    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ConjurationGlobal] SPAWN | instance=%s | owner=%s | spell=%s | creature=%s | base=%s | source=%s | baseRecord=%s | variant=%s | variantSource=%s | object=%s | placement=%s | x=%.1f y=%.1f z=%.1f | range=%.0f extended=%s',
            instanceId, tostring(owner.id), spellId, creatureId, ordinaryCreatureId, sourceCreatureId, tostring(baseRecordKind or '?'), tostring(data.variantTier or 'base'), tostring(variantSourceKind or 'ordinary'),
            tostring(actor.id), aimedPlacement and 'aimed' or 'fallback', destination.x, destination.y, destination.z,
            number(data.spawnRange, 0.0), tostring(data.extendedBinding == true)
        )) end
    end
end

local function statsFailed(data)
    if type(data)~='table' then return end
    local id=tostring(data.instanceId or '')
    local entry=summons[id]
    if not entry or not validActor(data.actor) or not validActor(entry.actor)
        or entry.actor.id~=data.actor.id then return end
    removeInstance(id,'spawn-failed',true)
end

local function despawn(data)
    if type(data) ~= 'table' then return end
    removeInstance(data.instanceId, data.reason or 'requested', false)
end

local function banishSummonedActor(data)
    if type(data) ~= 'table' or not validActor(data.actor) then return end
    local target = data.actor
    local includeWorld=data.allowWorldDaedra==true
    if includeWorld then
        -- The victim's canonical tag owner admits Daedra (including runtime
        -- tags). GLOBAL has no equivalent foreign-actor tag interface; only
        -- recheck the native level and central spell ceiling here.
        local power=math.min(number(data.power,0),number((perkCfg.daedraControl or {}).banishPower,0))
        local ok,level=pcall(Actor.stats.level,target)
        if not ok or not level or number(level.current,math.huge)>power then return end
    end
    local actorId=tostring(target.id)
    for instanceId, entry in pairs(summons) do
        if entry and validActor(entry.actor) and entry.actor.id == target.id then
            removeInstance(instanceId, 'banished', true)
            if includeWorld then daedraCommands[actorId]=nil end
            if DEBUG then
                if requiemDebugEnabled() then print(string.format('[Requiem:ConjurationGlobal] BANISHED | instance=%s | actor=%s | power=%.1f', tostring(instanceId), tostring(target.id), number(data.power,0))) end
            end
            return
        end
    end
    -- Existing weapon requests omit this flag and retain summon-only rules.
    -- World/unregistered Daedra disappear with their inventory, without a
    -- synthetic death or summon-owner notification.
    if not includeWorld then return end
    local ok,err=pcall(function()target:remove()end)
    if ok then
        daedraCommands[actorId]=nil
        daedraLoadouts.forget(actorId)
    end
    if DEBUG and requiemDebugEnabled() then print(string.format(
        '[Requiem:ConjurationGlobal] BANISHED WORLD | actor=%s | power=%.1f | ok=%s%s',
        actorId,number(data.power,0),tostring(ok),ok and '' or ' error='..tostring(err)))end
end

local function snapshotAi(actor)
    local out = {}
    for _, key in ipairs({'fight','alarm','flee','hello'}) do
        local fn = Actor.stats and Actor.stats.ai and Actor.stats.ai[key]
        if type(fn)=='function' then
            local ok,st=pcall(fn,actor)
            if ok and st then out[key]={base=number(st.base,0),modifier=number(st.modifier,0)} end
        end
    end
    return out
end

local function restoreAi(actor, snapshot)
    if not validActor(actor) then return end
    for key,data in pairs(snapshot or {}) do
        local fn=Actor.stats and Actor.stats.ai and Actor.stats.ai[key]
        if type(fn)=='function' then pcall(function() local st=fn(actor); if st then st.base=data.base; st.modifier=data.modifier end end) end
    end
end

local function findSummonEntry(target)
    if not validActor(target) then return nil,nil end
    for instanceId,entry in pairs(summons) do
        if entry and validActor(entry.actor) and entry.actor.id==target.id then return instanceId,entry end
    end
    return nil,nil
end

local function commandDaedra(data)
    if type(data)~='table' or not validActor(data.actor) or not validActor(data.owner) then return end
    local actor,owner=data.actor,data.owner
    local key=tostring(actor.id)
    local previous=daedraCommands[key]
    local instanceId,entry=findSummonEntry(actor)
    local state=previous or { actor=actor, ai=snapshotAi(actor), instanceId=instanceId, summonEntry=entry }
    if previous and validActor(previous.originalOwner) then state.originalOwner=previous.originalOwner
    elseif entry and validActor(entry.owner) then state.originalOwner=entry.owner end
    state.owner=owner
    state.remaining=math.max(0.1,number(data.duration,60))
    state.power=number(data.power,30)
    state.instanceId=instanceId or state.instanceId
    state.summonEntry=entry or state.summonEntry
    daedraCommands[key]=state
    if entry then entry.owner=owner end
    forceSummonFriendly(actor,owner,state.instanceId or ('command:'..key))
    pcall(function() actor:sendEvent('RequiemActorTagsSet',{add={'commanded'}}) end)
    if DEBUG then if requiemDebugEnabled() then print(string.format('[Requiem:ConjurationGlobal] COMMAND DAEDRA | actor=%s | owner=%s | summoned=%s | duration=%.1f',key,tostring(owner.id),tostring(entry~=nil),state.remaining)) end end
end

local function releaseCommand(key,state,reason)
    daedraCommands[key]=nil
    if not state or not validActor(state.actor) then return end
    local actor=state.actor
    pcall(function() actor:sendEvent('RequiemActorTagsSet',{remove={'commanded'}}) end)
    local _,entry=findSummonEntry(actor)
    if entry and validActor(state.originalOwner) then
        entry.owner=state.originalOwner
        forceSummonFriendly(actor,state.originalOwner,state.instanceId or ('restore:'..key))
    else
        pcall(function() actor:sendEvent('RemoveAIPackages','Follow') end)
        restoreAi(actor,state.ai)
    end
    if DEBUG then if requiemDebugEnabled() then print(string.format('[Requiem:ConjurationGlobal] COMMAND END | actor=%s | reason=%s | restoreOwner=%s',key,tostring(reason),tostring(state.originalOwner and state.originalOwner.id or '-'))) end end
end

local function updateDaedraCommands(dt)
    local keys={}; for key in pairs(daedraCommands) do keys[#keys+1]=key end
    for _,key in ipairs(keys) do
        local state=daedraCommands[key]
        if state then
            if not validActor(state.actor) then daedraCommands[key]=nil
            else
                state.remaining=number(state.remaining,0)-dt
                if state.remaining<=0 then releaseCommand(key,state,'duration-expired') end
            end
        end
    end
end

local function updateEntry(instanceId, entry, dt)
    if entry.statusDuration then entry.statusElapsed=number(entry.statusElapsed,0)+dt end
    local actor = entry.actor
    if not validActor(actor) then
        daedraLoadouts.forget(actor)
        summons[instanceId] = nil
        notifyGone(entry.owner, instanceId, 'invalid')
        return
    end

    if not validActor(entry.owner) then
        removeInstance(instanceId, 'owner-gone', false)
        return
    end

    if entry.rebindPending then
        entry.rebindPending=nil
        -- Recover a save made before the first queued local bind arrived.
        -- Do not clear Combat/Pursue or issue a native Follow reset on load.
        actor:sendEvent('RequiemConjurationBindOwner',{
            owner=entry.owner,instanceId=instanceId,initialStats=entry.initialStats,
        })
    end

    if entry.followPending then
        entry.followDelay = number(entry.followDelay, 0.0) - dt
        if entry.followDelay <= 0 and actor.cell then
            local owner = entry.owner
            if validActor(owner) then
                local ok = forceSummonFriendly(actor, owner, instanceId, entry.initialStats)
                entry.followPending = false
                if DEBUG then
                    if requiemDebugEnabled() then print(string.format(
                        '[Requiem:ConjurationGlobal] FOLLOW REASSERT | instance=%s | creature=%s | ok=%s',
                        instanceId, tostring(entry.creatureId), tostring(ok)
                    )) end
                end
            end
        end
    end

    local health = Actor.stats.dynamic.health(actor)
    if health and number(health.current, 1.0) <= 0.0 then
        removeInstance(instanceId, 'dead', true)
    end
end

local function onUpdate(dt)
    dt = math.max(0.0, number(dt, 0.0))
    updateAccum = updateAccum + dt
    if updateAccum < 0.05 then return end
    local step = updateAccum
    updateAccum = 0.0

    updateDaedraCommands(step)

    local ids = {}
    for instanceId in pairs(summons) do ids[#ids + 1] = instanceId end
    for _, instanceId in ipairs(ids) do
        local entry = summons[instanceId]
        if entry then updateEntry(instanceId, entry, step) end
    end
end

local function onInit()
    summons = {}
    baseSummonRecordCache = {}
    variantRecordCache = {}
    updateAccum = 0.0
    daedraCommands = {}
    daedraLoadouts.reset()
    generatedDaedraProfiles={}
    statusRecordCache={}
    creatureBalance.publishGenerated(generatedDaedraProfiles)
    if DEBUG then
        if requiemDebugEnabled() then print('[Requiem:ConjurationGlobal] v0.96z81gq armed | actor-symmetric owners | dedicated summon records | owner-hostility guard + stealth exclusion | same-species stacking ON') end
    end
end

local function onSave()
    return {
        summons = summons,
        baseSummonRecordCache = baseSummonRecordCache,
        variantRecordCache = variantRecordCache,
        updateAccum = updateAccum,
        daedraCommands = daedraCommands,
        daedraEquipment = daedraLoadouts.save(),
        generatedDaedraProfiles = generatedDaedraProfiles,
        statusRecordCache = statusRecordCache,
    }
end

local function onLoad(data)
    data = type(data) == 'table' and data or {}
    summons = type(data.summons) == 'table' and data.summons or {}
    baseSummonRecordCache = type(data.baseSummonRecordCache) == 'table' and data.baseSummonRecordCache or {}
    variantRecordCache = type(data.variantRecordCache) == 'table' and data.variantRecordCache or {}
    updateAccum = math.max(0.0, number(data.updateAccum, 0.0))
    daedraCommands = type(data.daedraCommands) == 'table' and data.daedraCommands or {}
    daedraLoadouts.load(data.daedraEquipment)
    generatedDaedraProfiles=type(data.generatedDaedraProfiles)=='table' and data.generatedDaedraProfiles or {}
    statusRecordCache=type(data.statusRecordCache)=='table' and data.statusRecordCache or {}
    creatureBalance.publishGenerated(generatedDaedraProfiles)
    for _,entry in pairs(summons)do
        if type(entry.initialStats)=='table' then entry.rebindPending=true end
    end
    -- The engine restores the original objects and generated records. Retain
    -- their references without creating, rebuffing or following them here.
    -- The normal update validates owners/actors before resuming authority;
    -- actor-local saved timers remain responsible for eventual expiration.
end

return {
    engineHandlers = {
        onInit = onInit,
        onUpdate = onUpdate,
        onSave = onSave,
        onLoad = onLoad,
        onObjectActive = daedraLoadouts.world,
    },
    eventHandlers = {
        RequiemConjurationSpawn = spawn,
        RequiemConjurationStatusRequest = requestStatus,
        RequiemConjurationStatsFailed = statsFailed,
        RequiemConjurationDespawn = despawn,
        RequiemBanishSummonedActor = banishSummonedActor,
        RequiemCommandDaedra = commandDaedra,
    },
}
