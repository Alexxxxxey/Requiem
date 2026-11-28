-- OpenMW 0.51 sets HitRecovery for every damaging onHit with an attacker.
-- A 10 Hz stream would therefore freeze locomotion even if its hit animation
-- were skipped. Signal aggression with an attributed zero-damage contact,
-- then deliver nonlethal resolved damage without an attacker. A lethal hit is
-- attributed so OpenMW can run its ordinary actorKilled bookkeeping.
local M = {}
local soundDiagnostics = 0
local dispatches=setmetatable({},{__mode='k'})
-- Native NPC/Creature onHit ignores smaller components (OpenMW 0.51).
local NATIVE_DAMAGE_THRESHOLD = (require('scripts.Requiem.balance_config').equipmentAuras or {}).nativeMinimumDamage or 0.001

local function positiveFinite(value)
    value=tonumber(value)
    return value and value==value and value<math.huge and value>0 and value or 0
end

-- This is the final Lua handler-chain result, not a native HitAction receipt.
-- The engine queues that action, so synchronous Health reads cannot prove loss.
function M.admittedHealth(attack)
    if type(attack)~='table' or attack.successful~=true then return 0 end
    local amount=positiveFinite(attack.damage and attack.damage.health)
    return amount>=NATIVE_DAMAGE_THRESHOLD and amount or 0
end

-- Only the existing local successful-hit tail can mark the exact main table
-- while this module is dispatching it. An event flag cannot forge admission.
function M.markCommitted(attack)
    local ticket=dispatches[attack]
    if not ticket or not ticket.dispatching then return false end
    ticket.committed=true
    return true
end

function M.committedHealth(attack)
    local ticket=dispatches[attack]
    return ticket and ticket.committed and M.admittedHealth(attack) or 0
end

function M.resolvedHealthTransfer(attack, resolvedHealth, projectedHealth)
    return math.min(M.committedHealth(attack),positiveFinite(resolvedHealth),positiveFinite(projectedHealth))
end

function M.isResolvedElemental(attack, combat)
    return type(attack) == 'table' and (attack.requiemResolvedElemental == true
        or attack.requiemResolvedSun == true)
        and combat and attack.sourceType == combat.ATTACK_SOURCE_TYPES.Magic
end

function M.apply(combat, attacker, health, fatigue, magicka, victim, lethal, damageType, beforeDispatch, afterDispatch)
    assert(combat and type(combat.onHit) == 'function', 'Combat.onHit unavailable')
    local damage = {
        health = math.max(0, tonumber(health) or 0),
        fatigue = math.max(0, tonumber(fatigue) or 0),
        magicka = math.max(0, tonumber(magicka) or 0),
    }
    if attacker and not lethal and (damage.health > 0 or damage.fatigue > 0 or damage.magicka > 0) then
        combat.onHit({
            attacker = attacker,
            successful = true,
            sourceType = combat.ATTACK_SOURCE_TYPES.Magic,
            requiemResolvedElemental = damageType~='sun',
            requiemResolvedSun = damageType=='sun',
            damage = {health = 0, fatigue = 0, magicka = 0},
        })
    end
    local attack = {
        attacker = lethal and attacker or nil,
        successful = true,
        sourceType = combat.ATTACK_SOURCE_TYPES.Magic,
        requiemResolvedElemental = damageType~='sun',
        requiemResolvedSun = damageType=='sun',
        damage = damage,
    }
    -- Deliberately omit hitPos: the stock physical handler would spawn blood.
    -- A trusted local owner can bind this exact table before the synchronous
    -- successful-hit tail. No serializable event flag grants that authority.
    if beforeDispatch then beforeDispatch(attack) end
    local ticket={dispatching=true,committed=false}
    dispatches[attack]=ticket
    local ok,err=pcall(combat.onHit,attack)
    ticket.dispatching=false
    if not ok then error(err,0) end
    if afterDispatch then afterDispatch(attack) end
    -- OpenMW's bundled Combat handler plays "Health Damage" for every tagged
    -- onHit, independently of our projectile/impact sounds. Keep the native
    -- damage/hostility/kill-credit tail, but stop this one hit sound on the
    -- victim after the handler runs. Other actors' sounds are untouched.
    if victim and attack.damage.health > 0 then
        local sound = require('openmw.core').sound
        local before
        if soundDiagnostics < 2 then
            local ok, playing = pcall(sound.isSoundPlaying, 'Health Damage', victim)
            before = ok and playing or nil
        end
        sound.stopSound3d('Health Damage', victim)
        if soundDiagnostics < 2 then
            soundDiagnostics = soundDiagnostics + 1
            local ok, playing = pcall(sound.isSoundPlaying, 'Health Damage', victim)
            require('scripts.Requiem.debug_log').print(string.format(
                '[Requiem:ElementalStream] NATIVE_HIT_SOUND | before=%s | after=%s | stop=Health Damage',
                tostring(before), tostring(ok and playing or nil)))
        end
    end
    return attack
end

return M
