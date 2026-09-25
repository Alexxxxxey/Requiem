-- Morrowind Requiem v0.96z22
-- Victim-local Sneak Attack damage authority glue.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')
local policy = require('scripts.Requiem.sneak_attack')

local Player = types.Player
local Actor = types.Actor
local cfg = ((balance.stealthPrototype or {}).sneakAttackAuthority or {})
local debug = (balance.stealthPrototype or {}).debugLogging == true

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0.0 end
    return v
end

local function normalizedBaseline(info)
    if type(info) ~= 'table' then return nil end
    local targetBase = number(info.targetBase, 0.0)
    local attribute = number(info.attributeMultiplier, 1.0)
    local temper = number(info.conditionMultiplier, 1.0)
    local effect = number(info.effectDamageMultiplier, 1.0)
    if targetBase <= 0.0 then return nil end

    if info.ranged == true then
        return targetBase * attribute * temper * effect
    end

    return targetBase
        * attribute
        * temper
        * effect
        * number(info.powerAttackEffectMultiplier, 1.0)
        * number(info.runningMeleeEffectMultiplier, 1.0)
end

local function nativeCriticalMultiplier(mode)
    if mode == 'melee' then
        return math.max(1.0, number(core.getGMST('fCombatCriticalStrikeMult'), 4.0))
    end
    if mode == 'ranged' then
        return math.max(1.0, number(core.getGMST('fCombatKODamageMult'), 1.5))
    end
    return 1.0
end

local function ratioNear(value, expected)
    if expected <= 0.0 then return false end
    local tolerance = math.max(0.0, number(cfg.nativeCriticalRatioTolerance, 0.18))
    return math.abs(value - expected) / expected <= tolerance
end

local function knockedDown(victim)
    if not victim then return false end
    local ok, value = pcall(Actor.getKnockedDown, victim)
    return ok and value == true
end

local function isPlayerObject(object)
    if not object then return false end
    if object.type == Player then return true end
    local ok, value = pcall(Player.objectIsInstance, object)
    return ok and value == true
end

local function normalizeNativeCritical(victim, attack, info, resolved)
    local health = attack and attack.damage and number(attack.damage.health, 0.0) or 0.0
    if health <= 0.0 then return health, 'none', 1.0 end

    local baseline = normalizedBaseline(info)
    if not baseline or baseline < math.max(0.0, number(cfg.nativeCriticalBaselineFloor, 0.50)) then
        return health, 'no-baseline', 1.0
    end

    local ratio = health / baseline
    local native = nativeCriticalMultiplier(resolved.weaponMode)
    local isKO = knockedDown(victim)

    -- Melee OpenMW applies fCombatCriticalStrikeMult for an unaware player hit,
    -- then independently applies fCombatKODamageMult when the victim is down.
    -- Strip only the unaware factor and preserve legitimate KO damage.
    if resolved.weaponMode == 'melee' and native > 1.0 then
        local ko = isKO and math.max(1.0, number(core.getGMST('fCombatKODamageMult'), 1.5)) or 1.0
        if ratioNear(ratio, native * ko) then
            return health / native, isKO and 'stripped-preserve-ko' or 'stripped', native
        end
        if isKO and ratioNear(ratio, ko) then
            return health, 'ko-only', ko
        end
        if ratioNear(ratio, native) then
            return health / native, 'stripped', native
        end
    end

    -- Ranged OpenMW uses the same fCombatKODamageMult branch for either an
    -- unaware victim or a knocked-down victim. If the target is knocked down we
    -- cannot distinguish the causes, so preserve the engine multiplier.
    if resolved.weaponMode == 'ranged' and native > 1.0 then
        if isKO and ratioNear(ratio, native) then
            return health, 'ko-or-unaware-preserved', native
        end
        if not isKO and ratioNear(ratio, native) then
            return health / native, 'stripped', native
        end
    end

    if ratioNear(ratio, 1.0) then
        return health, 'absent', 1.0
    end

    -- Unknown native modifiers (normal-weapon resistance, werewolf silver
    -- multiplier, etc.) are preserved. We deliberately do not multiply damage
    -- on top of an ambiguous baseline, avoiding accidental double criticals.
    return health, 'uncertain', ratio
end

local function observerSnapshot(I)
    local observer = I and I.RequiemStealthObserver or nil
    if not observer then return nil, nil end
    local snapshot, profile = nil, nil
    if type(observer.getAwarenessSnapshot) == 'function' then
        local ok, value = pcall(observer.getAwarenessSnapshot)
        if ok then snapshot = value end
    end
    if type(observer.getPlayerStealthProfile) == 'function' then
        local ok, value = pcall(observer.getPlayerStealthProfile)
        if ok then profile = value end
    end
    return snapshot, profile
end

local function sendMessage(attacker, resolved)
    if cfg.showMessage == false or not attacker then return end
    pcall(attacker.sendEvent, attacker, 'RequiemSneakAttackMessage', {
        multiplier = resolved.damageMultiplier,
        armorPenetrationPercent = resolved.armorPenetrationPercent,
        targetCategory = resolved.targetCategory,
        multiplierSource = resolved.multiplierSource,
    })
end

local function apply(victim, attack, I, damageInfo)
    if cfg.enabled == false
        or not attack
        or attack.successful ~= true
        or not attack.attacker
        or not isPlayerObject(attack.attacker)
        or not attack.damage
        or number(attack.damage.health, 0.0) <= 0.0
    then
        return nil
    end

    local snapshot, profile = observerSnapshot(I)
    local resolved = policy.resolve(victim, attack, snapshot, profile)

    if debug and cfg.tracePlayerHits == true then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:SneakAttack] HIT-PROBE | target=%s | sneaking=%s | state=%s score=%.1f visual=%s | source=%s | raw=%.2f',
            tostring(victim.recordId or victim), tostring(profile and profile.sneaking == true),
            tostring(snapshot and snapshot.state or '?'), number(snapshot and snapshot.awarenessScore, 0.0),
            tostring(snapshot and snapshot.visualContact == true), tostring(resolved.weaponMode or '?'),
            number(attack.damage.health, 0.0)
        )) end
    end

    -- OpenMW has already performed its own unaware-critical check before Lua
    -- receives AttackInfo. Normalize that engine bonus even when Requiem DENIES
    -- a sneak attack; otherwise SEARCHING/immune/not-sneaking targets could
    -- still keep the vanilla x4/x1.5 critical behind our authority.
    local normalized, nativeStatus, nativeValue
    local requiemBaseline = normalizedBaseline(damageInfo)
    if cfg.preferRequiemNormalizedBaseline ~= false and requiemBaseline
        and requiemBaseline >= math.max(0.0, number(cfg.nativeCriticalBaselineFloor, 0.50))
    then
        normalized = requiemBaseline
        nativeStatus = 'requiem-baseline'
        nativeValue = number(attack.damage.health, 0.0) / math.max(requiemBaseline, 0.001)
    else
        normalized, nativeStatus, nativeValue = normalizeNativeCritical(victim, attack, damageInfo, resolved)
    end
    resolved.nativeCriticalStatus = nativeStatus
    resolved.nativeCriticalValue = nativeValue
    resolved.beforeAuthorityDamage = number(attack.damage.health, 0.0)

    local baselineOwned = nativeStatus == 'requiem-baseline'
    local nativeWasStripped = nativeStatus == 'stripped' or nativeStatus == 'stripped-preserve-ko'
    if baselineOwned or nativeWasStripped then
        attack.damage.health = normalized
        resolved.nativeCriticalRemoved = nativeWasStripped
    end

    if not resolved.eligible then
        resolved.damageApplied = false
        resolved.afterAuthorityDamage = number(attack.damage.health, 0.0)
        if debug and (resolved.reason ~= 'player-not-sneaking' or nativeWasStripped) then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:SneakAttack] DENIED | target=%s | reason=%s | state=%s score=%.1f visual=%s | arenaStage=%s | native=%s(%.3f) | raw %.2f->%.2f',
                tostring(victim.recordId or victim), tostring(resolved.reason),
                tostring(snapshot and snapshot.state or '?'),
                number(snapshot and snapshot.awarenessScore, 0.0),
                tostring(snapshot and snapshot.visualContact == true),
                tostring(resolved.arenaStage or '-'),
                tostring(nativeStatus), number(nativeValue, 1.0),
                number(resolved.beforeAuthorityDamage, 0.0), number(resolved.afterAuthorityDamage, 0.0)
            )) end
        end
        return resolved
    end

    local canOwnDamage = baselineOwned or nativeWasStripped or nativeStatus == 'absent'
    if canOwnDamage then
        attack.damage.health = normalized * math.max(1.0, number(resolved.damageMultiplier, 1.0))
        resolved.damageApplied = true
    else
        -- Keep AP eligible, but never risk stacking an unknown engine critical
        -- with our multiplier. For a knocked-down ranged target the native KO
        -- multiplier is intentionally preserved and our extra sneak multiplier
        -- waits for a future unambiguous engine hook.
        attack.damage.health = normalized
        resolved.damageApplied = false
    end
    resolved.afterAuthorityDamage = number(attack.damage.health, 0.0)

    if debug then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:SneakAttack] %s | target=%s category=%s | awareness=%s | mode=%s | x%.2f source=%s | DeftAP=%.1f%% | arenaStage=%s | native=%s(%.3f) | raw %.2f->%.2f',
            resolved.damageApplied and 'APPLY' or 'AP-ONLY/UNCERTAIN-NATIVE',
            tostring(victim.recordId or victim), tostring(resolved.targetCategory or '?'),
            tostring(resolved.awarenessReason or '?'), tostring(resolved.weaponMode or '?'),
            number(resolved.damageMultiplier, 1.0), tostring(resolved.multiplierSource or 'base'),
            number(resolved.armorPenetrationPercent, 0.0), tostring(resolved.arenaStage or '-'),
            tostring(nativeStatus), number(nativeValue, 1.0),
            number(resolved.beforeAuthorityDamage, 0.0), number(resolved.afterAuthorityDamage, 0.0)
        )) end
    end

    if resolved.damageApplied or number(resolved.armorPenetrationPercent, 0.0) > 0.0 then
        sendMessage(attack.attacker, resolved)
    end
    return resolved
end

return {
    apply = apply,
}
