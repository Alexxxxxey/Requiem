-- Runs once the stock successful-hit handler has finished armor and difficulty.
-- Actor._onHit queues its native damage/crime action immediately after this hook.
local core = require('openmw.core')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local types = require('openmw.types')
local cfg = require('scripts.Requiem.balance_config').combat.rangedCrime
local M = {}
local serial = 0
local tracking
local lastShotAt, otherDamageAt
local contacts = setmetatable({}, {__mode = 'k'})

local function isPlayerProjectile(hit)
    if hit.sourceType ~= I.Combat.ATTACK_SOURCE_TYPES.Ranged or not hit.attacker
        or not types.Player.objectIsInstance(hit.attacker) or not hit.weapon
        or type(hit.ammo) ~= 'string' or not types.Weapon.objectIsInstance(hit.weapon) then
        return false
    end
    local weapon = types.Weapon
    local launcher, ammo = weapon.record(hit.weapon), weapon.record(hit.ammo)
    return launcher and ammo and
        ((launcher.type == weapon.TYPE.MarksmanBow and ammo.type == weapon.TYPE.Arrow)
        or (launcher.type == weapon.TYPE.MarksmanCrossbow and ammo.type == weapon.TYPE.Bolt))
end

local function exposed(player)
    local observer = I.RequiemStealthObserver
    local evidence = observer and observer.getAwarenessSnapshot()
    return evidence and evidence.playerProfileReady == true and evidence.playerProfile
        and evidence.playerProfile.sneaking == false and evidence.invisibilityActive == false
        and types.Actor.activeEffects(player):getEffect(core.magic.EFFECT_TYPE.Invisibility).magnitude <= 0
end

local function peaceful(player)
    if not require('scripts.Requiem.illusion_crime_actor').eligibleVictim(player)
        or types.NPC.isWerewolf(player)
        or types.Actor.activeEffects(self):getEffect(core.magic.EFFECT_TYPE.Vampirism).magnitude > 0 then
        return false
    end
    -- OpenMW isAggressive may use 2D or 3D distance according to the victim's
    -- movement mode. Take the more aggressive bound to protect lawful attacks.
    local offset = self.position - player.position
    local multiplier = core.getGMST('fFightDistanceMultiplier')
    local distance = multiplier >= 0 and math.sqrt(offset.x^2 + offset.y^2) or offset:length()
    local disposition = types.NPC.getDisposition(self, player)
    local bias = core.getGMST('iFightDistanceBase') - multiplier * distance
        + (50 - disposition) * core.getGMST('fFightDispMult')
    local nativeFight = types.Actor.stats.ai.fight(self).modified + math.modf(bias)
    return nativeFight < 100
end

local function fightingPlayer(player)
    if I.AI.getActiveTarget('Combat') == player then return true end
    for _, target in ipairs(I.AI.getTargets('Combat')) do
        if target == player then return true end
    end
    return false
end

function M.close()
    if tracking then
        tracking = nil
        core.sendGlobalEvent('RequiemRangedCrimeEnded', {victim = self.object, serial = serial})
    end
end

local function refreshTracking(engaged, at)
    if not tracking then return end
    if (tracking.engaged and not engaged) or (tracking.settledPeaceful and engaged)
        or (not tracking.engaged and at - tracking.lastAt >= cfg.encounterQuietSeconds) then
        -- A lost retaliation or fresh Combat after a settled peaceful hit is a
        -- different encounter. A non-retaliating actor also expires in quiet.
        M.close()
    elseif engaged then
        tracking.engaged = true
    elseif at > tracking.lastAt then
        tracking.settledPeaceful = true
    end
end

local function emitImpact(hit, at, damage)
    if not isPlayerProjectile(hit) then return false end
    local player, victim = hit.attacker, self.object
    if not self.cell or not self.cell:isInSameSpace(player) or not exposed(player) then return false end
    local eligible, engaged = peaceful(player), fightingPlayer(player)
    refreshTracking(engaged, at)
    if not eligible and not (tracking and tracking.player == player and engaged) then return false end

    local nearby = require('openmw.nearby')
    local witness = require('scripts.Requiem.ranged_crime_guard')
    local guards = {}
    for _, actor in ipairs(nearby.actors) do
        if witness.candidate(actor, player, victim, hit.hitPos) then
            guards[#guards + 1] = actor
        end
    end
    local possibleAssault, possibleMurder =
        require('scripts.Requiem.ranged_crime_reporters').assess(nearby.actors, player, victim)
    local nextSerial = serial + 1
    core.sendGlobalEvent('RequiemRangedCrimeImpact', {
        player = player, victim = victim, guards = guards,
        playerPosition = player.position, victimPosition = victim.position, at = at, serial = nextSerial,
        eligible = eligible, fightingPlayer = engaged,
        nativeReporterPossible = possibleAssault, nativeMurderReporterPossible = possibleMurder,
        bountyBefore = types.Player.getCrimeLevel(player),
        healthBefore = types.Actor.stats.dynamic.health(self).current, damage = damage,
        ambiguousDeath = otherDamageAt == at,
    })
    serial, lastShotAt = nextSerial, at
    tracking = tracking or {player = player}
    tracking.lastAt = at
    tracking.engaged = engaged
    tracking.settledPeaceful = false
    return true
end

local function observe(hit)
    local damage = require('scripts.Requiem.elemental_hit_delivery').admittedHealth(hit)
    if damage <= 0 or types.Actor.isDead(self) then return end
    local at = core.getSimulationTime()
    if emitImpact(hit, at, damage) or otherDamageAt == at then return end
    -- Another damaging source in this victim's native action batch makes
    -- attribution of its death uncertain, including an uncredited magic hit.
    otherDamageAt = at
    if lastShotAt == at then
        core.sendGlobalEvent('RequiemRangedCrimeConflict', {victim = self.object, at = at})
    end
end

function M.contact(hit)
    contacts[hit] = true
end

function M.observe(hit)
    -- Difficulty also has a public calculation API. Only its matching hit-chain
    -- table may submit evidence. A repeated calculation consumes no new serial.
    if not contacts[hit] then return tracking ~= nil end
    contacts[hit] = nil
    -- A failed evidence read must still let the stock handler finish its hit.
    local ok, err = pcall(observe, hit)
    if not ok then
        require('scripts.Requiem.debug_log').print('[Requiem:RangedCrime] IMPACT unavailable | ' .. tostring(err))
    end
    return tracking ~= nil
end

local function updateTracking()
    if types.Actor.isDead(self) or not tracking.player:isValid() or not self.cell
        or not self.cell:isInSameSpace(tracking.player) then
        M.close()
    else
        refreshTracking(fightingPlayer(tracking.player), core.getSimulationTime())
    end
end

function M.update(dt)
    -- The host calls this only on NPCs with an open incident. A fresh opener
    -- may still be waiting for its deferred native HitAction to start Combat.
    if tracking and dt > 0 then
        local ok = pcall(updateTracking)
        if not ok then M.close() end
    end
    return tracking ~= nil
end

function M.save()
    if serial > 0 then return {serial = serial, tracking = tracking} end
end

function M.load(saved)
    serial = saved and saved.serial or 0
    tracking = saved and saved.tracking or nil
    lastShotAt, otherDamageAt = nil, nil
    contacts = setmetatable({}, {__mode = 'k'})
    return tracking ~= nil
end

return M
