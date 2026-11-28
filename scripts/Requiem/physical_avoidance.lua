-- Morrowind Requiem v0.76
-- Explicit physical Avoidance scaffold.
--
-- CONTACT and AVOIDANCE are deliberately separate concepts:
--   1) OpenMW reach/projectile collision decides whether physical contact exists.
--   2) combat_accuracy.lua makes that contact enter the native successful-hit route.
--   3) This module may cancel the contact only from explicit Requiem sources.
--
-- v0.76: Dodge supplies 10% passive physical Avoidance and Meteoric Reflexes upgrades
-- that Evasion-family source to 50% total. Active Dodge remains deterministic i-frames
-- outside the passive Avoidance cap. Raw skills are never read here.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local I = require('openmw.interfaces')
local core = require('openmw.core')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')

local Actor = types.Actor
local Player = types.Player
local cfg = (balance.combat and balance.combat.avoidance) or {}
local DEBUG_LOGGING = true

local M = {}

local function clamp(value, minValue, maxValue)
    return math.max(minValue, math.min(maxValue, value))
end

local function getEffectMagnitude(actor, effectId)
    if not actor or not Actor.objectIsInstance(actor) then
        return 0.0
    end

    local ok, value = pcall(function()
        local effects = Actor.activeEffects(actor)
        local effect = effects and effects:getEffect(effectId)
        return effect and tonumber(effect.magnitude)
    end)
    if not ok or not value or value ~= value or value == math.huge or value == -math.huge then return 0.0 end
    return math.max(0.0, value)
end

local function isLiveAttacker(actor)
    local ok, valid = pcall(function()
        return actor and actor:isValid() and Actor.objectIsInstance(actor)
            and not Actor.isDead(actor)
    end)
    return ok and valid == true
end

local function sourceAppliesToAttack(source, attack)
    if type(source) ~= 'table' then
        return false
    end
    if not attack then
        return true
    end

    if attack.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Melee then
        return source.melee ~= false
    end
    if attack.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged then
        return source.ranged ~= false
    end
    return false
end

local function normalizeSource(source, fallbackId)
    if type(source) ~= 'table' then
        return nil
    end

    local chance = tonumber(source.chance)
    if chance == nil and source.percent ~= nil then
        chance = (tonumber(source.percent) or 0.0) / 100.0
    end
    chance = clamp(chance or 0.0, 0.0, 1.0)
    if chance <= 0.0 then
        return nil
    end

    local id = tostring(source.id or fallbackId or 'requiem.avoidance')
    local mode = tostring(source.stackMode or 'additive'):lower()
    if mode ~= 'max' then
        mode = 'additive'
    end

    return {
        id = id,
        chance = chance,
        stackGroup = tostring(source.stackGroup or id),
        stackMode = mode,
        label = source.label,
        melee = source.melee,
        ranged = source.ranged,
    }
end

local function collectSources(actor, attack)
    local result = {}
    if cfg.enabled == false or not actor or not Actor.objectIsInstance(actor) then
        return result
    end

    -- Perks/equipment/custom systems expose explicit sources through one API.
    if actor.type == Player then
        local perks = I.RequiemPerks
        if perks and type(perks.physicalAvoidanceSources) == 'function' then
            local ok, sources = pcall(perks.physicalAvoidanceSources, actor)
            if ok and type(sources) == 'table' then
                for index, source in ipairs(sources) do
                    if sourceAppliesToAttack(source, attack) then
                        local normalized = normalizeSource(
                            source,
                            'requiem.perk_avoidance.' .. tostring(index)
                        )
                        if normalized then
                            result[#result + 1] = normalized
                        end
                    end
                end
            end
        end
    end

    -- Blur contributes to the same single passive Avoidance roll on every
    -- actor. Its pure custom effect never re-enters the native hit formula.
    local blurCfg = cfg.blur or {}
    if blurCfg.enabled == true and type(blurCfg.effectId) == 'string' then
        local source = {
            id = 'requiem.magic.blur', label = 'Blur',
            chance = getEffectMagnitude(actor, blurCfg.effectId)
                * math.max(0.0, tonumber(blurCfg.chancePerMagnitude) or 0.0),
            stackGroup = blurCfg.stackGroup or 'illusion-blur',
            stackMode = blurCfg.stackMode or 'max',
            melee = true, ranged = true,
        }
        if sourceAppliesToAttack(source, attack) then
            local normalized = normalizeSource(source, 'requiem.magic.blur')
            if normalized then result[#result + 1] = normalized end
        end
    end

    -- Blindness belongs to the attacker: its weapon contact grants the victim
    -- another source in this same roll. A metadata query without an attack
    -- must never display the victim's own blindness as defensive Avoidance.
    local blindCfg = cfg.blind or {}
    if blindCfg.enabled == true and type(blindCfg.effectId) == 'string'
        and attack and isLiveAttacker(attack.attacker) then
        local source = {
            id = 'requiem.magic.blind', label = 'Blind',
            stackGroup = blindCfg.stackGroup or 'illusion-blind',
            stackMode = blindCfg.stackMode or 'max',
            melee = true, ranged = true,
        }
        if sourceAppliesToAttack(source, attack) then
            source.chance = getEffectMagnitude(attack.attacker, blindCfg.effectId)
                * math.max(0.0, tonumber(blindCfg.chancePerMagnitude) or 0.0)
            local normalized = normalizeSource(source, 'requiem.magic.blind')
            if normalized then result[#result + 1] = normalized end
        end
    end

    -- Future Sanctuary/"Светоч" bridge. Deliberately disabled in v0.63g.
    local sanctuaryCfg = cfg.sanctuary or {}
    if sanctuaryCfg.enabled == true then
        local source = {
            id = 'requiem.magic.sanctuary',
            label = 'Sanctuary',
            chance = getEffectMagnitude(actor, core.magic.EFFECT_TYPE.Sanctuary)
                * math.max(0.0, tonumber(sanctuaryCfg.chancePerMagnitude) or 0.01),
            stackGroup = sanctuaryCfg.stackGroup or 'sanctuary',
            stackMode = sanctuaryCfg.stackMode or 'additive',
        }
        if sourceAppliesToAttack(source, attack) then
            local normalized = normalizeSource(source, 'requiem.magic.sanctuary')
            if normalized then
                result[#result + 1] = normalized
            end
        end
    end

    return result
end

local function composeSources(sources)
    local groups = {}

    for _, source in ipairs(sources or {}) do
        local groupId = tostring(source.stackGroup or source.id or 'requiem.avoidance')
        local group = groups[groupId]
        if not group then
            group = { id = groupId, additive = 0.0, maximum = 0.0, sources = {} }
            groups[groupId] = group
        end

        local chance = clamp(tonumber(source.chance) or 0.0, 0.0, 1.0)
        if source.stackMode == 'max' then
            group.maximum = math.max(group.maximum, chance)
        else
            group.additive = group.additive + chance
        end
        group.sources[#group.sources + 1] = source
    end

    local remaining = 1.0
    for _, group in pairs(groups) do
        group.chance = clamp(group.additive + group.maximum, 0.0, 1.0)
        remaining = remaining * (1.0 - group.chance)
    end

    local uncapped = clamp(1.0 - remaining, 0.0, 1.0)
    local cap = clamp(tonumber(cfg.maxChance) or 0.75, 0.0, 1.0)
    return math.min(uncapped, cap), groups, uncapped, cap
end

function M.getBreakdown(actor, attack)
    local sources = collectSources(actor, attack)
    local chance, groups, uncapped, cap = composeSources(sources)
    return {
        chance = chance,
        percent = chance * 100.0,
        uncappedChance = uncapped,
        uncappedPercent = uncapped * 100.0,
        cap = cap,
        capPercent = cap * 100.0,
        sources = sources,
        groups = groups,
    }
end

local function cancelPhysicalContact(attack)
    attack.damage = attack.damage or {}
    if type(attack.damage.health) == 'number' then attack.damage.health = 0.0 end
    if type(attack.damage.fatigue) == 'number' then attack.damage.fatigue = 0.0 end
    if type(attack.damage.magicka) == 'number' then attack.damage.magicka = 0.0 end
    attack.successful = false
end

local function activeDodgeInvulnerability()
    local movement = I.RequiemMovement
    if not movement or type(movement.isDodgeInvulnerable) ~= 'function' then
        return false
    end
    local ok, result = pcall(movement.isDodgeInvulnerable)
    return ok and result == true
end

function M.apply(actor, attack)
    if cfg.enabled == false
        or not attack
        or not attack.successful
        or (attack.sourceType ~= I.Combat.ATTACK_SOURCE_TYPES.Melee
            and attack.sourceType ~= I.Combat.ATTACK_SOURCE_TYPES.Ranged)
    then
        return
    end

    -- Deterministic active Dodge is not a passive percentage source and is not
    -- subject to the global Avoidance cap. combat_accuracy.lua also applies an
    -- early native Sanctuary override during this window so on-strike effects
    -- normally never reach this fallback path at all.
    if activeDodgeInvulnerability() then
        cancelPhysicalContact(attack)
        if DEBUG_LOGGING then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:Dodge] IFRAME FALLBACK | cancelled successful %s contact before Requiem damage normalization',
                tostring(attack.sourceType)
            )) end
        end
        return
    end

    local breakdown = M.getBreakdown(actor, attack)
    if breakdown.chance <= 0.0 then
        return
    end

    local roll = math.random()
    if roll >= breakdown.chance then
        return
    end

    -- NOTE: OpenMW 0.51 may already have performed native successful-hit side effects
    -- before victim Lua onHit. v0.74 makes passive Dodge authoritative for physical
    -- damage here; a future early-resolution adapter can also suppress every native
    -- on-strike side effect before it starts.
    cancelPhysicalContact(attack)

    if DEBUG_LOGGING then
        local groupCount = 0
        for _ in pairs(breakdown.groups) do groupCount = groupCount + 1 end
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:Avoidance] AVOIDED physical contact | Source: %s | Chance %.1f%% | Roll %.3f | Groups %d | Cap %.1f%%',
            tostring(attack.sourceType),
            breakdown.percent,
            roll,
            groupCount,
            breakdown.capPercent
        )) end
    end
end

return M
