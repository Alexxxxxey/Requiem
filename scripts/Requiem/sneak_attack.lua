-- Morrowind Requiem v0.96z1
-- Shared Sneak Attack Authority policy.
-- Damage is applied by combat.lua; this module only decides eligibility,
-- target anatomy, weapon class and the resolved perk-driven multiplier/AP.

local types = require('openmw.types')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')

local Actor = types.Actor
local NPC = types.NPC
local Creature = types.Creature
local Weapon = types.Weapon

local stealthCfg = balance.stealthPrototype or {}
local cfg = stealthCfg.sneakAttackAuthority or {}
local perkCfg = (((balance.perks or {}).sneak) or {})

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0.0 end
    return v
end

local function lower(v)
    return string.lower(tostring(v or ''))
end

local function containsToken(text, tokens)
    text = lower(text)
    for _, token in ipairs(tokens or {}) do
        token = lower(token)
        if token ~= '' and string.find(text, token, 1, true) then
            return true, token
        end
    end
    return false, nil
end

local function creatureRecord(actor)
    local ok, record = pcall(Creature.record, actor)
    if ok then return record end
    return nil
end

local function classifyTarget(actor)
    if not actor or not Actor.objectIsInstance(actor) then
        return { category = 'invalid', immune = true, reason = 'not-actor' }
    end

    if NPC.objectIsInstance(actor) then
        return { category = 'humanoid', immune = false, reason = 'npc' }
    end

    if not Creature.objectIsInstance(actor) then
        return { category = 'other', immune = true, reason = 'unsupported-actor' }
    end

    local record = creatureRecord(actor)
    local recordType = record and record.type or nil
    local id = record and record.id or actor.recordId or ''
    local name = record and record.name or ''
    local text = tostring(id) .. ' ' .. tostring(name)

    if Creature.TYPE and recordType == Creature.TYPE.Undead then
        return { category = 'undead', immune = true, reason = 'creature-type-undead', record = record }
    end

    local tokenHit, token = containsToken(text, cfg.immuneRecordTokens)
    if tokenHit then
        return { category = 'special-immune', immune = true, reason = 'token:' .. tostring(token), record = record }
    end

    if Creature.TYPE and recordType == Creature.TYPE.Humanoid then
        return { category = 'humanoid', immune = false, reason = 'creature-type-humanoid', record = record }
    end

    if Creature.TYPE and recordType == Creature.TYPE.Daedra then
        return { category = 'daedra', immune = false, reason = 'creature-type-daedra', record = record }
    end

    return { category = 'creature', immune = false, reason = 'living-creature', record = record }
end

local function actorRecordId(actor)
    if not actor then return '' end
    if NPC.objectIsInstance(actor) then
        local ok, record = pcall(NPC.record, actor)
        if ok and record then return lower(record.id) end
    elseif Creature.objectIsInstance(actor) then
        local ok, record = pcall(Creature.record, actor)
        if ok and record then return lower(record.id) end
    end
    return lower(actor.recordId or '')
end

local function arenaStageOverride(target)
    local testCfg = stealthCfg.testBootstrap or {}
    if testCfg.sneakAttackArenaEnabled ~= true or testCfg.sneakAttackArenaStageOverrides ~= true then
        return nil
    end
    local targetId = actorRecordId(target)
    if targetId == '' then return nil end
    for _, entry in ipairs(testCfg.sneakAttackArenaTargets or {}) do
        local stage = lower(entry.stage)
        if stage ~= '' then
            for _, id in ipairs(entry.actorIds or {}) do
                if targetId == lower(id) then
                    return stage
                end
            end
        end
    end
    return nil
end

local function resolveWeapon(attack)
    if not attack then
        return { mode = 'none', deftEligible = false, record = nil, reason = 'missing-attack' }
    end

    local source = attack.sourceType
    local record = nil
    if attack.weapon then
        local okIs, isWeapon = pcall(Weapon.objectIsInstance, attack.weapon)
        if okIs and isWeapon then
            local okRec, rec = pcall(Weapon.record, attack.weapon)
            if okRec then record = rec end
        end
    end

    if source == I.Combat.ATTACK_SOURCE_TYPES.Ranged then
        local deft = false
        if record then
            deft = record.type == Weapon.TYPE.MarksmanBow
                or record.type == Weapon.TYPE.MarksmanCrossbow
        end
        return {
            mode = 'ranged',
            deftEligible = deft,
            record = record,
            reason = deft and 'bow-crossbow' or 'ranged-nondeft',
        }
    end

    if source == I.Combat.ATTACK_SOURCE_TYPES.Melee then
        local deft = false
        if record then
            deft = record.type == Weapon.TYPE.ShortBladeOneHand
                or record.type == Weapon.TYPE.LongBladeOneHand
                or record.type == Weapon.TYPE.LongBladeTwoHand
        end
        return {
            mode = 'melee',
            deftEligible = deft,
            record = record,
            reason = deft and 'blade' or 'melee-nondeft',
        }
    end

    return { mode = 'none', deftEligible = false, record = record, reason = 'unsupported-source' }
end

local function awarenessEligible(snapshot)
    if type(snapshot) ~= 'table' then
        return false, 'missing-observer'
    end

    local stateName = tostring(snapshot.state or 'UNAWARE')
    if stateName == 'SEARCHING' or stateName == 'WARNING' or stateName == 'COMBAT' then
        return false, 'state:' .. stateName
    end

    local score = number(snapshot.awarenessScore, 0.0)
    local visual = snapshot.visualContact == true
    if visual and score >= number(cfg.visualBlockScore, number(stealthCfg.suspiciousThreshold, 15.0)) then
        return false, 'visual-confirmation'
    end

    if stateName == 'SUSPICIOUS' and cfg.allowSoundOnlySuspicious == false then
        return false, 'suspicious-disabled'
    end

    return true, stateName == 'SUSPICIOUS' and 'sound-suspicious' or 'unaware'
end

local function resolve(target, attack, snapshot, playerProfile)
    local result = {
        authorityActive = cfg.enabled ~= false,
        eligible = false,
        damageMultiplier = 1.0,
        armorPenetrationPercent = 0.0,
        reason = 'disabled',
    }
    if cfg.enabled == false then return result end

    -- Resolve the physical channel before checking our Sneak eligibility. The
    -- combat authority needs this even for DENIED attacks so it can remove a
    -- vanilla unaware-critical that OpenMW may already have applied.
    local weapon = resolveWeapon(attack)
    result.weaponMode = weapon.mode
    result.deftWeaponEligible = weapon.deftEligible
    result.weaponRecord = weapon.record
    if weapon.mode ~= 'melee' and weapon.mode ~= 'ranged' then
        result.reason = weapon.reason
        return result
    end

    if type(playerProfile) ~= 'table' or playerProfile.sneaking ~= true then
        result.reason = 'player-not-sneaking'
        return result
    end

    local okAware, awareReason = awarenessEligible(snapshot)
    result.awarenessReason = awareReason
    if not okAware then
        result.reason = awareReason
        return result
    end

    local targetInfo = classifyTarget(target)
    result.targetCategory = targetInfo.category
    result.targetImmune = targetInfo.immune == true
    result.targetReason = targetInfo.reason
    local arenaStage = arenaStageOverride(target)
    if arenaStage then result.arenaStage = arenaStage end
    if targetInfo.immune then
        result.reason = 'immune:' .. tostring(targetInfo.reason)
        return result
    end

    local perks = playerProfile.perks or {}
    local advanced = perks.advancedAnatomicalLore == true
    local anatomical = perks.anatomicalLore == true
    local deft = perks.deftStrike == true

    -- Debug arena only: force the assassination rank associated with the target
    -- so a single run validates every stage even if all real perks are owned.
    if arenaStage then
        if arenaStage == 'base' then
            deft, anatomical, advanced = false, false, false
        elseif arenaStage == 'deft' then
            deft, anatomical, advanced = true, false, false
        elseif arenaStage == 'anatomical' then
            deft, anatomical, advanced = true, true, false
        elseif arenaStage == 'advanced' then
            deft, anatomical, advanced = true, true, true
        end
    end

    local baseMult = weapon.mode == 'ranged'
        and number(cfg.baseRangedMultiplier, 1.25)
        or number(cfg.baseMeleeMultiplier, 1.50)
    result.damageMultiplier = math.max(1.0, baseMult)
    result.multiplierSource = 'base'

    if advanced then
        local acfg = perkCfg.advancedAnatomicalLore or {}
        result.damageMultiplier = math.max(1.0, weapon.mode == 'ranged'
            and number(acfg.rangedMultiplier, 2.0)
            or number(acfg.meleeMultiplier, 5.0))
        result.multiplierSource = 'advanced-anatomical-lore'
    elseif anatomical and targetInfo.category == 'humanoid' then
        local acfg = perkCfg.anatomicalLore or {}
        result.damageMultiplier = math.max(1.0, weapon.mode == 'ranged'
            and number(acfg.rangedMultiplier, 2.0)
            or number(acfg.meleeMultiplier, 5.0))
        result.multiplierSource = 'anatomical-lore'
    end

    if deft and weapon.deftEligible then
        local maxDistance = number(cfg.deftStrikeMaxDistance, 512.0)
        local distance = math.huge
        local okDist, value = pcall(function() return (target.position - attack.attacker.position):length() end)
        if okDist then distance = number(value, math.huge) end
        result.distance = distance
        if distance <= maxDistance then
            local dcfg = perkCfg.deftStrike or {}
            result.armorPenetrationPercent = math.max(0.0, number(dcfg.armorPenetrationPercent, 50.0))
        end
    end

    result.eligible = true
    result.reason = awareReason
    return result
end

return {
    classifyTarget = classifyTarget,
    resolveWeapon = resolveWeapon,
    awarenessEligible = awarenessEligible,
    resolve = resolve,
}
