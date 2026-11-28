---@omw-context player
-- Morrowind Requiem v0.96z81ga PREPARATION MAGICKA RESERVATION
--
-- Curated spells use an MBSP-style pre-adjustment because OpenMW 0.51 has no
-- public spell-cost override. v0.70 made this queue-safe for rapid repeated
-- casting; v0.73a restores the universal Mass Effect alongside modern tier penalties.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local input = require('openmw.input')
local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')

local balance = require('scripts.Requiem.balance_config')
local rules = require('scripts.Requiem.magic_cost_rules')
local catalog = require('scripts.Requiem.spell_catalog')
local castProfiles = require('scripts.Requiem.spell_cast_profiles')

local Actor = types.Actor
local cfg = balance.magic or {}
local DEBUG = cfg.debugLogging ~= false

local pending = {}
local directReservations = {}
local seenActiveSpellIds = {}
local sequence = 0

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

local function selectedSpell()
    if Actor.getStance(self) ~= Actor.STANCE.Spell then return nil end
    return Actor.getSelectedSpell(self)
end


local function maxMagicka(stat)
    if not stat then return nil end
    return math.max(0.0, number(stat.base, 0.0) + number(stat.modifier, 0.0))
end

local function finalDirectCost(spellOrId, externalMultiplier)
    local spell = spellOrId
    if spell == nil then spell = selectedSpell() end
    if spell == nil then return nil, nil, 'no-spell' end

    local b = rules.getCostBreakdown(spell)
    if not b then
        local record = type(spell)=='string' and core.magic.spells.records[spell] or spell
        local profile = record and require('scripts.Requiem.spell_cast_profiles').get(record.id)
        if not profile or profile.directBaseCost ~= true then return nil,nil,'non-curated' end
        b={id=record.id,baseCost=record.cost,finalCost=record.cost}
    end

    local costMultiplier = math.max(0.0, number(externalMultiplier, 1.0))
    local finalCost = math.max(0.0, number(b.finalCost, number(b.baseCost, 0.0)) * costMultiplier)
    if cfg.roundFinalCostUp == true and finalCost > 0.0 then
        finalCost = math.ceil(finalCost - 0.000001)
    end
    return b, finalCost, nil
end

local function reserveDirectCast(spellOrId, externalMultiplier, source)
    if cfg.enabled == false then return false, 'disabled' end

    local b, finalCost, reason = finalDirectCost(spellOrId, externalMultiplier)
    if not b then return false, reason or 'cost-unavailable' end

    local magicka = Actor.stats.dynamic.magicka(self)
    if not magicka then return false, 'no-magicka-stat' end

    local before = math.max(0.0, number(magicka.current, 0.0))
    if before + 0.0001 < finalCost then
        if DEBUG then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:MagicCost] RESERVE REJECT | id=%s | source=%s | required=%.2f | available=%.2f',
                tostring(b.id), tostring(source or 'prepared-reserve'), finalCost, before
            )) end
        end
        return false, 'insufficient-magicka', finalCost
    end

    magicka.current = math.max(0.0, before - finalCost)
    sequence = sequence + 1
    local token = 'rqmc:' .. tostring(sequence)
    directReservations[token] = {
        token = token,
        seq = sequence,
        id = tostring(b.id),
        finalCost = finalCost,
        multiplier = math.max(0.0, number(externalMultiplier, 1.0)),
        source = tostring(source or 'prepared-reserve'),
    }

    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:MagicCost] RESERVE | token=%s | id=%s | source=%s | FINAL=%.2f | Magicka %.2f->%.2f',
            token, tostring(b.id), tostring(source or 'prepared-reserve'), finalCost, before, number(magicka.current, 0.0)
        )) end
    end
    return true, token, finalCost
end

local function commitDirectReservation(token, spellOrId, source)
    token = tostring(token or '')
    local r = directReservations[token]
    if not r then return false, 'missing-reservation' end

    local expectedId = spellOrId and tostring(spellOrId) or r.id
    if expectedId ~= '' and string.lower(expectedId) ~= string.lower(r.id) then
        return false, 'spell-mismatch'
    end

    directReservations[token] = nil
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:MagicCost] RESERVE COMMIT | token=%s | id=%s | source=%s | FINAL=%.2f',
            token, tostring(r.id), tostring(source or r.source), number(r.finalCost, 0.0)
        )) end
    end
    return true, r.finalCost
end

local function refundDirectReservation(token, reason)
    token = tostring(token or '')
    local r = directReservations[token]
    if not r then return false, 'missing-reservation' end
    directReservations[token] = nil

    local magicka = Actor.stats.dynamic.magicka(self)
    if not magicka then return false, 'no-magicka-stat' end

    local before = math.max(0.0, number(magicka.current, 0.0))
    local restored = before + math.max(0.0, number(r.finalCost, 0.0))
    local maximum = maxMagicka(magicka)
    if maximum ~= nil and maximum > 0.0 then restored = math.min(restored, maximum) end
    magicka.current = restored

    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:MagicCost] RESERVE REFUND | token=%s | id=%s | reason=%s | FINAL=%.2f | Magicka %.2f->%.2f',
            token, tostring(r.id), tostring(reason or 'cancelled'), number(r.finalCost, 0.0), before, number(magicka.current, 0.0)
        )) end
    end
    return true, r.finalCost
end

local function refreshSeenActiveSpellIds()
    for _, activeSpell in pairs(Actor.activeSpells(self)) do
        local activeId = tostring(activeSpell.activeSpellId or '')
        if activeId ~= '' then seenActiveSpellIds[activeId] = true end
    end
end

local function rollbackAt(index, reason)
    local p = table.remove(pending, index)
    if not p then return end

    local magicka = Actor.stats.dynamic.magicka(self)
    if not magicka then return end

    local before = math.max(0.0, number(magicka.current, 0.0))
    local restored = math.max(0.0, before - number(p.appliedAdjustment, 0.0))
    magicka.current = restored

    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:MagicCost] ROLLBACK | seq=%d | id=%s | reason=%s | adjustment=%+.2f | Magicka %.2f->%.2f | queue=%d',
            p.seq, tostring(p.id), tostring(reason or 'unknown'), number(p.appliedAdjustment, 0.0),
            before, restored, #pending
        )) end
    end
end

local function prepareCast(spellOrId, externalMultiplier, source)
    if cfg.enabled == false then return false end

    local spell = spellOrId
    if spell == nil then spell = selectedSpell() end
    if spell == nil then return false end

    local b = rules.getCostBreakdown(spell)
    if not b then return false end -- non-curated spell keeps native behavior

    local magicka = Actor.stats.dynamic.magicka(self)
    if not magicka then return false end

    local before = math.max(0.0, number(magicka.current, 0.0))
    local baseCost = math.max(0.0, number(b.baseCost, 0.0))
    local costMultiplier = math.max(0.0, number(externalMultiplier, 1.0))
    local finalCost = math.max(0.0, number(b.finalCost, baseCost) * costMultiplier)
    if cfg.roundFinalCostUp == true and finalCost > 0.0 then
        finalCost = math.ceil(finalCost - 0.000001)
    end

    -- adjusted = before + base - final. The unchanged native spell check then
    -- accepts iff the actor could afford our final cost and deducts base cost.
    local desiredDelta = baseCost - finalCost
    local adjusted = math.max(0.0, before + desiredDelta)
    local appliedDelta = adjusted - before
    magicka.current = adjusted

    sequence = sequence + 1
    local p = {
        seq = sequence, id = b.id, baseCost = baseCost, finalCost = finalCost,
        costMultiplier = costMultiplier, source = tostring(source or 'native-input'),
        desiredAdjustment = desiredDelta, appliedAdjustment = appliedDelta,
        before = before, adjusted = adjusted, elapsed = 0.0,
        masteryActive = b.masteryActive, masteryMultiplier = b.masteryMultiplier,
        intelligence = b.intelligence, intelligenceReductionPercent = b.intelligenceReductionPercent,
        intelligenceMultiplier = b.intelligenceMultiplier, armorMultiplier = b.armorMultiplier,
        armorPenaltyPercent = b.armorPenaltyPercent, armorEffectiveWeight = b.armorEffectiveWeight,
        armorMassPenaltyPercent = b.armorMassPenaltyPercent, armorMassMultiplier = b.armorMassMultiplier,
        armorTierPenaltyPercent = b.armorTierPenaltyPercent, armorTierMultiplier = b.armorTierMultiplier,
        lightArmorEffectiveWeight = b.lightArmorEffectiveWeight, mediumArmorEffectiveWeight = b.mediumArmorEffectiveWeight,
        heavyArmorEffectiveWeight = b.heavyArmorEffectiveWeight, lightArmorPenaltyMultiplier = b.lightArmorPenaltyMultiplier,
        armoredPenaltyMultiplier = b.armoredPenaltyMultiplier, battleMageMultiplier = b.battleMageMultiplier,
        battleMagePerkActive = b.battleMagePerkActive, battleMageSetQualified = b.battleMageSetQualified,
        armoredBodyPieces = b.armoredBodyPieces, armoredBodyTotalSlots = b.armoredBodyTotalSlots,
        battleMageRequiredPieces = b.battleMageRequiredPieces, otherMultiplier = b.otherMultiplier,
    }
    pending[#pending + 1] = p

    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:MagicCost] PREPARE | seq=%d | id=%s | source=%s | rank=%s | base=%.2f | mastery=%s x%.3f | INT=%.1f -%.2f%% x%.3f | armor=x%.3f [mass +%.1f%% x%.3f from EW %.1f=L%.1f/M%.1f/H%.1f; untrained tier +%.1f%% x%.3f; trained Lx%.2f/Ax%.2f] | battleMage=x%.3f active=%s qualified=%s body=%d/%d req=%d | other=x%.3f | cast=x%.3f | FINAL=%.2f | adjustment=%+.2f | Magicka %.2f->%.2f | queue=%d',
            p.seq, tostring(b.id), p.source, tostring(b.rank), baseCost,
            tostring(b.masteryActive), number(b.masteryMultiplier, 1.0),
            number(b.intelligence, 0.0), number(b.intelligenceReductionPercent, 0.0), number(b.intelligenceMultiplier, 1.0),
            number(b.armorMultiplier, 1.0), number(b.armorMassPenaltyPercent, 0.0), number(b.armorMassMultiplier, 1.0),
            number(b.armorEffectiveWeight, 0.0), number(b.lightArmorEffectiveWeight, 0.0), number(b.mediumArmorEffectiveWeight, 0.0), number(b.heavyArmorEffectiveWeight, 0.0),
            number(b.armorTierPenaltyPercent, 0.0), number(b.armorTierMultiplier, 1.0),
            number(b.lightArmorPenaltyMultiplier, 1.0), number(b.armoredPenaltyMultiplier, 1.0),
            number(b.battleMageMultiplier, 1.0), tostring(b.battleMagePerkActive), tostring(b.battleMageSetQualified),
            math.floor(number(b.armoredBodyPieces, 0.0) + 0.5), math.floor(number(b.armoredBodyTotalSlots, 8.0) + 0.5), math.floor(number(b.battleMageRequiredPieces, 7.0) + 0.5),
            number(b.otherMultiplier, 1.0), costMultiplier, finalCost, appliedDelta, before, adjusted, #pending
        )) end
    end
    return true, p.seq, finalCost
end


local function commitDirectCast(spellOrId, externalMultiplier, source)
    if cfg.enabled == false then return false, 'disabled' end

    local b, finalCost, costReason = finalDirectCost(spellOrId, externalMultiplier)
    if not b then return false, costReason or 'cost-unavailable' end

    local magicka = Actor.stats.dynamic.magicka(self)
    if not magicka then return false, 'no-magicka-stat' end

    local before = math.max(0.0, number(magicka.current, 0.0))
    local costMultiplier = math.max(0.0, number(externalMultiplier, 1.0))

    if before + 0.0001 < finalCost then
        if DEBUG then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:MagicCost] DIRECT REJECT | id=%s | source=%s | required=%.2f | available=%.2f',
                tostring(b.id), tostring(source or 'direct'), finalCost, before
            )) end
        end
        return false, 'insufficient-magicka', finalCost
    end

    magicka.current = math.max(0.0, before - finalCost)
    sequence = sequence + 1
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:MagicCost] DIRECT COMMIT | seq=%d | id=%s | source=%s | base=%.2f | cast=x%.3f | FINAL=%.2f | Magicka %.2f->%.2f',
            sequence, tostring(b.id), tostring(source or 'direct'), number(b.baseCost, 0.0), costMultiplier,
            finalCost, before, number(magicka.current, 0.0)
        )) end
    end
    return true, finalCost
end

local function findPendingIndex(spellId)
    for i = #pending, 1, -1 do
        local p = pending[i]
        if p.id == spellId then return i end
    end
    return nil
end

local function commitAt(index, activeSpell, activeId)
    local p = table.remove(pending, index)
    if not p then return end
    seenActiveSpellIds[activeId] = true

    local magicka = Actor.stats.dynamic.magicka(self)
    local current = magicka and number(magicka.current, 0.0) or -1.0
    local observedNet = p.before - current

    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:MagicCost] COMMIT | seq=%d | id=%s | activeSpellId=%s | base=%.2f | FINAL=%.2f | expectedNet=%.2f | observedNet=%.2f | MagickaNow=%.2f | queue=%d',
            p.seq, tostring(p.id), tostring(activeId), p.baseCost, p.finalCost,
            p.finalCost, observedNet, current, #pending
        )) end
    end
end

local function scanSuccessfulCasts()
    for _, activeSpell in pairs(Actor.activeSpells(self)) do
        local activeId = tostring(activeSpell.activeSpellId or '')
        if activeId ~= '' and not seenActiveSpellIds[activeId] then
            local index = findPendingIndex(activeSpell.id)
            if index then
                commitAt(index, activeSpell, activeId)
            else
                seenActiveSpellIds[activeId] = true
            end
        end
    end
end

local function updatePending(dt)
    scanSuccessfulCasts()

    local timeout = math.max(0.5, number(cfg.castAdjustmentTimeoutSeconds, 2.0))
    dt = math.max(0.0, number(dt, 0.0))
    for i = #pending, 1, -1 do
        pending[i].elapsed = number(pending[i].elapsed, 0.0) + dt
        if pending[i].elapsed >= timeout then
            rollbackAt(i, 'no successful spell marker')
        end
    end

    refreshSeenActiveSpellIds()
end

local function applyArmorCastingTestSetup(_data)
    local testCfg = (((cfg.conjuration or {}).testBootstrap) or {})
    if testCfg.enabled ~= true then return end
    local leveling = I.RequiemLeveling
    local evasionTarget = math.max(0, math.floor(number(testCfg.setEvasionSkill, 100)))
    local armorTarget = math.max(0, math.floor(number(testCfg.setArmorSkill, 100)))
    local evasionOk, evasionResult = false, 'RequiemLeveling unavailable'
    local armorOk, armorResult = false, 'RequiemLeveling unavailable'
    if leveling and type(leveling.debugSetSkillBase) == 'function' then
        local callOk, ok, result = pcall(leveling.debugSetSkillBase, 'evasion', evasionTarget)
        evasionOk = callOk and ok == true
        evasionResult = callOk and result or ok
        callOk, ok, result = pcall(leveling.debugSetSkillBase, 'armor', armorTarget)
        armorOk = callOk and ok == true
        armorResult = callOk and result or ok
    end
    local evasionActual = leveling and type(leveling.getSkillBase) == 'function' and number(leveling.getSkillBase('evasion'), -1) or -1
    local armorActual = leveling and type(leveling.getSkillBase) == 'function' and number(leveling.getSkillBase('armor'), -1) or -1
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ArmorCastingTest] READY | Evasion target=%d actual=%.0f ok=%s result=%s | Armor target=%d actual=%.0f ok=%s result=%s | EXPECT mass +1%% per Effective Armor Weight PLUS untrained tier Light 10/20/30/40/50 or Medium/Heavy 20/40/60/80/100; casting perks remove tier only; compare Iron vs Daedric',
            evasionTarget, evasionActual, tostring(evasionOk), tostring(evasionResult),
            armorTarget, armorActual, tostring(armorOk), tostring(armorResult)
        )) end
    end
end

local function onInputAction(action)
    if action ~= input.ACTION.Use then return end
    local ok, spell = pcall(Actor.getSelectedSpell, self)
    local profile = ok and spell and castProfiles.get(spell.id) or nil
    if profile and (profile.type == 'channel' or tostring(profile.type or 'release') == 'release') then
        -- Profiled release spells are owned by the casting controller. Direct
        -- executors reserve/pay Magicka when preparation begins; this native
        -- input hook must never create a second cost transaction.
        if DEBUG then if requiemDebugEnabled() then print('[Requiem:MagicCost] INPUT SKIP | controller-owned release spell=' .. tostring(spell.id)) end end
        return
    end
    prepareCast(nil, 1.0, 'native-input')
end

local function onInit()
    pending = {}
    directReservations = {}
    seenActiveSpellIds = {}
    sequence = 0
    refreshSeenActiveSpellIds()
    local ac = cfg.armorCasting or {}
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:MagicCost] v0.96z81ga armed | PREPARATION RESERVATION + controller-aware QUEUED PRECAST authority | curated=%d | armored casting ON=%s | Mass Effect +1%% per Effective Armor Weight + modern tier penalties Light 10/20/30/40/50%%, Armor 20/40/60/80/100%%',
            #catalog.implemented(), tostring(ac.enabled ~= false)
        )) end
    end
end

return {
    interfaceName = 'RequiemMagicCostTransaction',
    interface = {
        version = 3,
        prepareCast = prepareCast,
        commitDirectCast = commitDirectCast,
        reserveDirectCast = reserveDirectCast,
        commitDirectReservation = commitDirectReservation,
        refundDirectReservation = refundDirectReservation,
    },
    engineHandlers = {
        onInit = onInit,
        onUpdate = updatePending,
        onInputAction = onInputAction,
    },
    eventHandlers = {
        RequiemArmorCastingTestSetup = applyArmorCastingTestSetup,
    },
}
