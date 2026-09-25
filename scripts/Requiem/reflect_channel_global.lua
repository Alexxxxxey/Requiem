---@omw-context global
-- Morrowind Requiem v0.96z81fi REFLECT + OPENMW 0.51 REAL RETURN PROJECTILE
print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local I = require('openmw.interfaces')
local util = require('openmw.util')
local world = require('openmw.world')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')
local wardPowerRules = require('scripts.Requiem.ward_power')

local Actor = types.Actor
local cfg = balance.reflectChannel or {}
local testCfg = cfg.testBootstrap or {}
local wardCfg = type(cfg.wardPower) == 'table' and cfg.wardPower or {}
local TAG = '[Requiem:ReflectChannel]'
local state = { active=false, player=nil, direction=nil, origin=nil, thirdPerson=false, provider='reflect' }
local testCountdown = nil
local testFiredThisSession = false
local handledSfp = {}
local reflectedSfp = {}
local pendingPlayerProtectionChecks = {}
local sfpTargetFilterInstalled = false
local fieldDumped = false
local testCaster = nil
local testEmitter = nil
local pendingDamageChecks = {}
local testCasterLifetime = 0.0
local testLaunchCountdown = nil
local testLaunchAttempts = 0
local testBurstRemaining = 0

-- Shared WardPower runtime state.  Normal wards will reuse the same rules later.
local wardPowerCurrent = 0.0
local wardRechargeDelay = 0.0
local wardWasFull = false
local sfpVetoTokens = 0
local sfpVetoTokenTtl = 0.0
local wardHudPublishTimer = 0.0
local wardHudLastActive = nil
local wardHudLastCurrent = nil
local publishWardPowerHud

-- OpenMW 0.51 fallback probe.  Native Reflect can bounce engine projectiles,
-- but 0.51 exposes no projectile-hit callback to Lua.  We inspect active
-- actors for newly reflected temporary spells whose caster became the player.
-- This build only LOGS the observed source/power; it does not yet charge the
-- WardPower pool from this inferred path until the metadata is verified.
local nativeReflectProbeTimer = 0.0
local nativeReflectedSeen = {}
local nativeReflectProbePrimed = false
local nativeActorHealth = {}

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0 end
    return v
end

local function providerName()
    return state.provider == 'ward' and 'ward' or 'reflect'
end

local function providerProfile()
    if providerName() == 'ward' then
        return type(cfg.wardSpell) == 'table' and cfg.wardSpell or {}
    end
    return cfg
end

local function providerSelectorSpellId()
    local p = providerProfile()
    if providerName() == 'ward' then
        return tostring(p.selectorSpellId or 'requiem_arcane_ward_1')
    end
    return tostring(cfg.selectorSpellId or 'requiem_shalidors_mirror')
end

local function providerWardEffectId()
    local p = providerProfile()
    if providerName() == 'ward' then
        return tostring(p.wardEffectId or 'requiem_arcane_ward_power')
    end
    return tostring(cfg.reflectEffectId or 'requiem_reflect_ward_power')
end

local function wardMaxPower()
    local p = providerProfile()
    local fallback
    if providerName() == 'ward' then
        fallback = math.max(0.0, number(p.maxPower, 20.0))
    else
        fallback = math.max(0.0, number(wardCfg.maxPower, 200.0))
    end
    local configuredSpellId = providerSelectorSpellId()
    local spellId = string.lower(configuredSpellId)
    local effectId = string.lower(providerWardEffectId())
    local spell = core.magic.spells.records[spellId] or core.magic.spells.records[configuredSpellId]
    if spell and spell.effects then
        for _, effect in pairs(spell.effects) do
            if string.lower(tostring(effect.id or '')) == effectId then
                local magnitude = math.max(number(effect.magnitudeMin, 0.0), number(effect.magnitudeMax, 0.0))
                if magnitude > 0.0 then return magnitude end
            end
        end
    end
    return fallback
end

local function wardChargePerSecond(maxPower)
    if providerName() == 'ward' then
        local p = providerProfile()
        return math.max(0.0, number(p.chargePerSecond, maxPower))
    end
    return math.max(0.0, number(wardCfg.chargePerSecond, maxPower))
end

publishWardPowerHud = function(force)
    if not state.player or type(state.player.sendEvent) ~= 'function' then return end
    local maxPower = wardMaxPower()
    local current = math.max(0.0, math.min(maxPower, number(wardPowerCurrent, 0.0)))
    local active = state.active == true
    if not force and wardHudLastActive == active and wardHudLastCurrent ~= nil
        and math.abs(wardHudLastCurrent - current) < 0.5 then
        return
    end
    local ok, err = pcall(state.player.sendEvent, state.player, 'RequiemWardPowerHudState', {
        active = active,
        provider = providerName(),
        current = current,
        maxPower = maxPower,
        normalized = maxPower > 0.0 and (current / maxPower) or 0.0,
        rechargeDelay = math.max(0.0, number(wardRechargeDelay, 0.0)),
    })
    if ok then
        wardHudLastActive = active
        wardHudLastCurrent = current
    elseif cfg.debugLogging == true then
        if requiemDebugEnabled() then print(TAG .. ' WARD HUD SEND FAILED | error=' .. tostring(err)) end
    end
end

local function resetWardPower(reason)
    local maxPower = wardMaxPower()
    wardPowerCurrent = math.max(0.0, math.min(maxPower, number(wardCfg.initialPower, 0.0)))
    wardRechargeDelay = 0.0
    wardWasFull = wardPowerCurrent >= maxPower - 0.001
    sfpVetoTokens = 0
    sfpVetoTokenTtl = 0.0
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%s WARD POWER RESET | reason=%s | current=%.1f | max=%.1f',
            TAG, tostring(reason or 'reset'), wardPowerCurrent, maxPower)) end
    end
    if publishWardPowerHud then publishWardPowerHud(true) end
end

local function updateWardPower(dt)
    if not state.active then return end
    local maxPower = wardMaxPower()
    if maxPower <= 0 then return end
    if wardRechargeDelay > 0 then
        wardRechargeDelay = math.max(0.0, wardRechargeDelay - dt)
        return
    end
    if wardPowerCurrent >= maxPower - 0.001 then
        wardPowerCurrent = maxPower
        if not wardWasFull and cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format('%s WARD POWER FULL | current=%.1f | max=%.1f', TAG, wardPowerCurrent, maxPower)) end
        end
        wardWasFull = true
        return
    end
    local rate = wardChargePerSecond(maxPower)
    wardPowerCurrent = math.min(maxPower, wardPowerCurrent + rate * dt)
    if wardPowerCurrent >= maxPower - 0.001 then
        wardPowerCurrent = maxPower
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format('%s WARD POWER FULL | current=%.1f | max=%.1f', TAG, wardPowerCurrent, maxPower)) end
        end
        wardWasFull = true
    end
end

local function armSfpVetoToken()
    sfpVetoTokens = sfpVetoTokens + 1
    sfpVetoTokenTtl = math.max(sfpVetoTokenTtl, math.max(0.01, number(wardCfg.sfpVetoTokenSeconds, 0.20)))
end


local function notifyWardBreak(spellId, data, incoming, before)
    -- Stop global protection immediately so no later projectile in the same burst
    -- can be treated as protected before the PLAYER script processes the break.
    state.active = false
    publishWardPowerHud(true)
    sfpVetoTokens = 0
    sfpVetoTokenTtl = 0.0
    if state.player and type(state.player.sendEvent) == 'function' then
        local ok, err = pcall(state.player.sendEvent, state.player, 'RequiemReflectWardBreak', {
            spellId = tostring(spellId or ''),
            attacker = type(data) == 'table' and data.attacker or nil,
            incomingPower = number(incoming, 0.0),
            previousPower = number(before, 0.0),
            lockoutSeconds = math.max(0.0, number(wardCfg.breakLockoutSeconds, 1.25)),
        })
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format('%s WARD BREAK EVENT | sent=%s | lockout=%.2f | error=%s',
                TAG, tostring(ok), math.max(0.0, number(wardCfg.breakLockoutSeconds, 1.25)), ok and '' or tostring(err))) end
        end
    end
end

local function consumeWardPowerForSpell(spellId, data)
    local incoming, details = wardPowerRules.sourcePower(spellId, data, wardCfg)
    local before = wardPowerCurrent
    local enough = incoming <= before + 0.001
    local parts = (details and type(details.parts) == 'table') and table.concat(details.parts, ',') or ''
    wardWasFull = false
    if enough then
        wardPowerCurrent = math.max(0.0, before - incoming)
        wardRechargeDelay = math.max(0.0, number(wardCfg.rechargeDelaySeconds, 0.75))
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format('%s WARD POWER HIT | provider=%s | spell=%s | power=%.1f | before=%.1f | after=%.1f | result=%s | effects=%s',
                TAG, providerName(), tostring(spellId), incoming, before, wardPowerCurrent,
                providerName() == 'ward' and 'BLOCK' or 'REFLECT', parts)) end
        end
        publishWardPowerHud(true)
        return true, incoming, before, wardPowerCurrent
    end

    wardPowerCurrent = 0.0
    wardRechargeDelay = math.max(0.0, number(wardCfg.breakRechargeDelaySeconds, 1.0))
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%s WARD POWER BREAK | spell=%s | power=%.1f | before=%.1f | deficit=%.1f | result=PASS | effects=%s',
            TAG, tostring(spellId), incoming, before, math.max(0.0, incoming - before), parts)) end
    end
    notifyWardBreak(spellId, data, incoming, before)
    return false, incoming, before, 0.0
end

-- OpenMW 0.51 does not support animation.addVfx(..., { transform = ... }).
-- Keep the large third-person sustain as a looped world VFX so its position can
-- be controlled exactly.  We re-anchor only after meaningful player movement;
-- stationary channeling stays perfectly continuous and movement does not cause
-- per-frame VFX restarts.
local WORLD_AURA_VFX_ID = 'requiem_reflect_world_aura_051'
local worldAuraActive = false
local worldAuraPos = nil
local worldAuraCell = nil
local worldAuraMode = nil

local function reflectVisualCfg()
    return type(cfg.visuals) == 'table' and cfg.visuals or {}
end

local function removeWorldAura(reason)
    if worldAuraActive then
        pcall(world.vfx.remove, WORLD_AURA_VFX_ID)
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(TAG .. ' WORLD AURA REMOVE | reason=' .. tostring(reason or 'stop')) end
        end
    else
        -- Also clean a stale effect after reload/script reset.
        pcall(world.vfx.remove, WORLD_AURA_VFX_ID)
    end
    worldAuraActive = false
    worldAuraPos = nil
    worldAuraCell = nil
    worldAuraMode = nil
end

local function resolveWorldAuraVisual()
    local vcfg = reflectVisualCfg()
    local ids = { vcfg.effectId or 'reflect' }
    if type(vcfg.fallbackEffectIds) == 'table' then
        for _, id in ipairs(vcfg.fallbackEffectIds) do ids[#ids + 1] = id end
    end
    for _, effectId in ipairs(ids) do
        local effect = core.magic.effects.records[string.lower(tostring(effectId or ''))]
        if effect then
            local staticId = effect.hitStatic
            if not staticId or tostring(staticId) == '' then staticId = effect.castStatic end
            if staticId and tostring(staticId) ~= '' then
                local ok, rec = pcall(types.Static.record, tostring(staticId))
                if ok and rec and rec.model and tostring(rec.model) ~= '' then
                    return tostring(rec.model), tostring(effect.particle or ''), tostring(effectId), tostring(staticId)
                end
            end
        end
    end
    return nil, '', 'none', ''
end

local function wantsWorldAura()
    if not state.active or not state.player then return false, nil end
    local vcfg = reflectVisualCfg()
    if state.thirdPerson == true then
        return vcfg.sustainAura ~= false, 'third'
    end
    return vcfg.firstPersonAura == true, 'first'
end

local function desiredWorldAuraPos(mode)
    if not state.player then return nil end
    local vcfg = reflectVisualCfg()
    mode = mode or (state.thirdPerson == true and 'third' or 'first')

    -- v0.96z81eq: first person now uses the SAME overhead world aura as third
    -- person. The separate front-of-camera shield was readable, but the user
    -- prefers one shared location above the actor in both camera modes.
    local ox = number(vcfg.sustainAuraWorldOffsetX, 0.0)
    local oy = number(vcfg.sustainAuraWorldOffsetY, 0.0)
    local oz = number(vcfg.sustainAuraWorldOffsetZ, 35.0)
    -- X/Y are actor-local developer offsets; Z is world-up so tuning height is
    -- independent of the skeleton/bone orientation.
    local localFlat = state.player.rotation * util.vector3(ox, oy, 0)
    return state.player.position + util.vector3(localFlat.x, localFlat.y, oz)
end

local function spawnWorldAura(reason)
    local vcfg = reflectVisualCfg()
    local wanted, mode = wantsWorldAura()
    if not wanted then
        removeWorldAura(reason or 'not-wanted')
        return false
    end
    local pos = desiredWorldAuraPos(mode)
    if not pos then return false end
    local model, particle, effectId, staticId = resolveWorldAuraVisual()
    if not model then
        if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' WORLD AURA SPAWN FAILED | no model') end end
        return false
    end
    pcall(world.vfx.remove, WORLD_AURA_VFX_ID)
    local scale = math.max(0.10, number(vcfg.sustainAuraScale, 0.85))
    local options = {
        loop = true,
        vfxId = WORLD_AURA_VFX_ID,
        scale = scale,
        useAmbientLight = true,
    }
    if particle ~= '' then options.particleTextureOverride = particle end
    local ok, err = pcall(world.vfx.spawn, model, pos, options)
    worldAuraActive = ok == true
    worldAuraPos = worldAuraActive and pos or nil
    worldAuraCell = worldAuraActive and state.player.cell or nil
    worldAuraMode = worldAuraActive and mode or nil
    if cfg.debugLogging == true then
        local refZ = mode == 'first' and ((state.origin and state.origin.z) or state.player.position.z) or state.player.position.z
        if requiemDebugEnabled() then print(string.format('%s WORLD AURA SPAWN | ok=%s | mode=%s | reason=%s | pos=(%.1f,%.1f,%.1f) | refZ=%.1f | dz=%.1f | scale=%.2f | effect=%s | static=%s | model=%s | err=%s',
            TAG, tostring(worldAuraActive), tostring(mode), tostring(reason or 'start'), pos.x, pos.y, pos.z,
            refZ, pos.z - refZ, options.scale,
            tostring(effectId), tostring(staticId), tostring(model), ok and '' or tostring(err))) end
    end
    return worldAuraActive
end

local function updateWorldAura()
    local vcfg = reflectVisualCfg()
    local wanted, mode = wantsWorldAura()
    if not wanted then
        if worldAuraActive then removeWorldAura('state/camera') end
        return
    end
    local desired = desiredWorldAuraPos(mode)
    if not desired then return end
    if not worldAuraActive or worldAuraMode ~= mode then
        spawnWorldAura(worldAuraMode ~= mode and 'camera-mode' or 'activate')
        return
    end
    local sameCell = worldAuraCell == state.player.cell
    local dx = desired.x - worldAuraPos.x
    local dy = desired.y - worldAuraPos.y
    local dz = desired.z - worldAuraPos.z
    local dist = math.sqrt(dx*dx + dy*dy + dz*dz)
    -- Shared overhead aura only needs to follow actor movement / cell changes.
    local threshold = math.max(8.0, number(vcfg.sustainAuraReanchorDistance, 32.0))
    if not sameCell or dist >= threshold then
        spawnWorldAura(not sameCell and 'cell-change' or 'follow')
    end
end

local function sameObject(a, b)
    if not a or not b then return false end
    if a == b then return true end
    return a.id and b.id and a.id == b.id
end

local function isValid(obj)
    if not obj then return false end
    local ok, valid = pcall(obj.isValid, obj)
    return ok and valid == true
end

local function objectLabel(obj)
    if not obj then return '?' end
    return tostring(obj.recordId or obj.id or '?')
end

local function recordId(value)
    if value == nil then return nil end
    if type(value) == 'string' then return value end
    local ok, id = pcall(function() return value.id end)
    if ok and id and tostring(id) ~= '' then return tostring(id) end
    return nil
end

local function healthCurrent(actor)
    if not actor then return nil end
    local ok, stat = pcall(Actor.stats.dynamic.health, actor)
    if not ok or not stat then return nil end
    return tonumber(stat.current)
end

local function sourceHasAoE(id)
    id = tostring(id or '')
    if id == '' then return false end
    local rec = core.magic.spells.records[id] or core.magic.enchantments.records[id]
    if not rec or not rec.effects then return false end
    for _, e in ipairs(rec.effects) do
        if number(e.area, 0) > 0 then return true end
    end
    return false
end

local function canReflect(spellId, data)
    if not state.active or not state.player then return false, 'inactive' end
    if not spellId or spellId == '' then return false, 'unknown-spell' end
    if data and data.unreflectable == true then return false, 'unreflectable' end
    if data and type(data.userData) == 'table' and data.userData.requiemReflected == true then return false, 'already-reflected' end
    if cfg.allowAoE ~= true and ((data and (data.isAoE == true or number(data.area, 0) > 0)) or sourceHasAoE(spellId)) then
        return false, 'aoe-unsupported'
    end
    if not I.MagExp or type(I.MagExp.launchSpell) ~= 'function' then return false, 'sfp-missing' end
    return true, 'ok'
end

local function emitReflected(spellId, sourceAttacker, hitPos, data)
    local ok, reason = canReflect(spellId, data)
    if not ok then
        if cfg.debugLogging == true and reason ~= 'inactive' and reason ~= 'already-reflected' then
            if requiemDebugEnabled() then print(string.format('%s SKIP | spell=%s | reason=%s', TAG, tostring(spellId), tostring(reason))) end
        end
        return false
    end

    local dir = state.direction and state.direction:normalize() or util.vector3(0, 1, 0)
    local origin = state.origin or state.player.position
    local launchData = {
        attacker = state.player,
        spellId = tostring(spellId),
        startPos = origin,
        direction = dir,
        speed = math.max(100, number(cfg.reflectedProjectileSpeed, 2200)),
        spawnOffset = math.max(0, number(cfg.reflectedSpawnOffset, 70)),
        maxLifetime = 10,
        isFree = true,
        unreflectable = true,
        casterLinked = true,
        userData = {
            requiemReflected = true,
            originalAttackerId = sourceAttacker and tostring(sourceAttacker.id or '') or '',
            sourceWasTest = data and type(data.userData) == 'table' and data.userData.requiemReflectTestIncoming == true or false,
        },
    }

    -- Debug-only forgiveness: the production mechanic keeps the source spell's
    -- exact area. Only our dedicated test bolt gets a wider explosion so it is
    -- easy to verify reflected damage on the spawned target even if aim is off.
    if string.lower(tostring(spellId)) == string.lower(tostring(cfg.testBoltSpellId or 'requiem_reflect_channel_test_bolt')) then
        local testArea = math.max(0, number(testCfg.reflectedTestAreaFeet, 0))
        if testArea > 0 then launchData.area = testArea end
    end

    local success, proj = pcall(I.MagExp.launchSpell, launchData)
    local launched = success and proj ~= nil
    if launched then
        local id = recordId(proj)
        if id then reflectedSfp[id] = true end
    end
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%s REFLECT | spell=%s | launch=%s | originalCaster=%s | testArea=%.1f | dir=(%.3f,%.3f,%.3f)',
            TAG, tostring(spellId), tostring(launched), objectLabel(sourceAttacker), number(launchData.area, 0), dir.x, dir.y, dir.z)) end
    end
    return launched
end

local function sfpProjectileKey(data)
    local p = data and data.projectile
    local id = p and recordId(p)
    if id then return id end
    local pos = data and data.hitPos
    return string.format('%s|%s|%.0f|%.0f|%.0f', tostring(data and data.spellId or '?'), tostring(data and data.attacker and data.attacker.id or '?'), pos and pos.x or 0, pos and pos.y or 0, pos and pos.z or 0)
end

local function queueDamageCheck(data)
    local target = data and (data.actor or data.target)
    if not target or sameObject(target, state.player) then return end
    local before = healthCurrent(target)
    if before == nil then return end
    pendingDamageChecks[#pendingDamageChecks + 1] = {
        target = target,
        before = before,
        delay = math.max(0.05, number(testCfg.damageCheckDelaySeconds, 1.20)),
        spellId = tostring(data.spellId or '?'),
    }
    if requiemDebugEnabled() then print(string.format('%s REFLECTED COLLISION | spell=%s | target=%s | healthBefore=%.2f',
        TAG, tostring(data.spellId or '?'), objectLabel(target), before)) end
end

local function queuePlayerProtectionCheck(data)
    if not state.player then return end
    local before = healthCurrent(state.player)
    if before == nil then return end
    pendingPlayerProtectionChecks[#pendingPlayerProtectionChecks + 1] = {
        before = before,
        delay = math.max(0.05, number(testCfg.playerProtectionCheckDelaySeconds, 0.35)),
        spellId = tostring(data and data.spellId or '?'),
    }
end

local function handleSfpCollision(data, source)
    if type(data) ~= 'table' then return end
    local userData = type(data.userData) == 'table' and data.userData or {}
    -- Raw MagExp_ProjectileCollision uses hitObject; MagExp_OnMagicHit uses target/actor.
    local target = data.actor or data.target or data.hitObject
    local projectileId = recordId(data.projectile)

    -- Collision data itself does not necessarily carry userData. Track the
    -- projectile returned by our reflected launch as a second authoritative tag.
    if userData.requiemReflected == true or (projectileId and reflectedSfp[projectileId]) then
        if source == 'collision' then queueDamageCheck({
            actor = target, target = target, spellId = data.spellId, hitPos = data.hitPos,
            projectile = data.projectile, userData = { requiemReflected = true },
        }) end
        if projectileId then reflectedSfp[projectileId] = nil end
        return
    end

    if not state.active or not sameObject(target, state.player) then return end

    local spellId = tostring(data.spellId or '')
    local selectorId = string.lower(tostring(cfg.selectorSpellId or 'requiem_shalidors_mirror'))
    local wardSelectorId = string.lower(tostring((type(cfg.wardSpell) == 'table' and cfg.wardSpell.selectorSpellId) or 'requiem_arcane_ward_1'))

    -- The maintained selector is a Self spell. SFP emits a magic-hit event for
    -- that application too, but it is not hostile incoming magic and must never
    -- consume/break its own WardPower. The attacker check also protects future
    -- self-targeted channel effects that reuse this framework.
    if string.lower(spellId) == selectorId or string.lower(spellId) == wardSelectorId or sameObject(data.attacker, state.player) then
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format('%s SELF MAGIC IGNORE | source=%s | spell=%s | caster=%s',
                TAG, tostring(source), tostring(spellId ~= '' and spellId or '?'), objectLabel(data.attacker))) end
        end
        return
    end

    local key = sfpProjectileKey(data)
    if handledSfp[key] then return end
    handledSfp[key] = true

    local isTest = userData.requiemReflectTestIncoming == true
        or string.lower(spellId) == string.lower(tostring(cfg.testBoltSpellId or 'requiem_reflect_channel_test_bolt'))
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%s INCOMING HIT | source=%s | spell=%s | caster=%s | test=%s | sfpVeto=%s | ward=%.1f/%.1f',
            TAG, tostring(source), tostring(spellId ~= '' and spellId or '?'), objectLabel(data.attacker), tostring(isTest),
            tostring(cfg.useSfpTargetFilter == true), wardPowerCurrent, wardMaxPower())) end
    end

    -- Decide WardPower BEFORE the SFP target filter runs. Only a spell that the
    -- current pool can actually absorb receives a one-shot veto token. If the
    -- incoming power exceeds the remaining pool, the projectile is left alone
    -- and SFP applies it normally to the player.
    local reflected = consumeWardPowerForSpell(spellId, data)
    if not reflected then
        return
    end

    armSfpVetoToken()

    -- Successful Reflect: cancel the incoming projectile before its normal
    -- detonation/impact presentation, then launch an unreflectable copy outward.
    if source == 'collision' and projectileId and I.MagExp and type(I.MagExp.cancelSpell) == 'function' then
        local cancelOk, cancelResult = pcall(I.MagExp.cancelSpell, projectileId)
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format('%s INCOMING CANCEL | projectile=%s | pcall=%s | result=%s',
                TAG, tostring(projectileId), tostring(cancelOk), tostring(cancelResult))) end
        end
    end

    queuePlayerProtectionCheck(data)
    if providerName() == 'reflect' then
        emitReflected(spellId, data.attacker, data.hitPos, data)
    elseif cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%s WARD BLOCK | source=SFP | spell=%s | caster=%s | outwardProjectile=false',
            TAG, tostring(spellId), objectLabel(data.attacker))) end
    end
end

local function handleMagicHit(data)
    if type(data) ~= 'table' then return end
    local userData = type(data.userData) == 'table' and data.userData or {}
    if userData.requiemReflected == true then
        local target = data.actor or data.target
        local damage = type(data.damage) == 'table' and number(data.damage.health, 0) or 0
        if requiemDebugEnabled() then print(string.format('%s REFLECTED HIT EVENT | spell=%s | target=%s | reportedHealthDamage=%.2f | area=%s',
            TAG, tostring(data.spellId or '?'), objectLabel(target), damage, tostring(data.area or 0))) end
        return
    end

    -- Fallback for SFP versions/configurations where the magic-hit event arrives
    -- but the lower-level collision event does not.
    handleSfpCollision(data, 'magic-hit')
end

local function extractVanillaInfo(info)
    if type(info) ~= 'table' then return nil, nil end
    local caster = info.caster or info.attacker
    local candidates = {
        info.spellId, info.sourceId, info.id,
        recordId(info.spell), recordId(info.source), recordId(info.item), recordId(info.enchantment),
    }
    for _, id in ipairs(candidates) do
        if id and tostring(id) ~= '' then return tostring(id), caster end
    end
    if cfg.debugLogging == true and not fieldDumped then
        fieldDumped = true
        local fields = {}
        for k, v in pairs(info) do fields[#fields + 1] = tostring(k) .. '=' .. tostring(v) end
        table.sort(fields)
        if requiemDebugEnabled() then print(TAG .. ' VANILLA SpellCastInfo UNKNOWN | ' .. table.concat(fields, ' | ')) end
    end
    return nil, caster
end

local function installSfpTargetFilter()
    if cfg.useSfpTargetFilter ~= true or sfpTargetFilterInstalled then return end
    if not I.MagExp or type(I.MagExp.addTargetFilter) ~= 'function' then
        if requiemDebugEnabled() then print(TAG .. ' WARNING | SFP addTargetFilter unavailable; SFP impacts cannot be pre-vetoed') end
        return
    end
    I.MagExp.addTargetFilter(function(target)
        -- SFP applies spells directly through activeSpells:add(), so native
        -- Spell Absorption never gets a chance to stop an SFP projectile. The
        -- collision handler arms exactly one short-lived veto token only after
        -- WardPower has accepted that hit. A broken ward therefore lets the
        -- spell pass through normally.
        if state.player and sameObject(target, state.player)
            and sfpVetoTokens > 0 and sfpVetoTokenTtl > 0 then
            sfpVetoTokens = sfpVetoTokens - 1
            if sfpVetoTokens <= 0 then sfpVetoTokenTtl = 0 end
            if cfg.debugLogging == true then
                if requiemDebugEnabled() then print(string.format('%s SFP TARGET VETO | remainingTokens=%d | ward=%.1f/%.1f',
                    TAG, sfpVetoTokens, wardPowerCurrent, wardMaxPower())) end
            end
            return false
        end
        return true
    end)
    sfpTargetFilterInstalled = true
    if requiemDebugEnabled() then print(TAG .. ' SFP TARGET FILTER installed | conditional WardPower veto') end
end

local function installVanillaProjectileHook()
    local P = I.Projectiles
    if not P or type(P.addOnProjectileHitHandler) ~= 'function' then
        if requiemDebugEnabled() then print(TAG .. ' OpenMW 0.51 | Projectiles interface unavailable; native Reflect interception + REAL SFP return projectile enabled for vanilla projectiles') end
        return
    end
    P.addOnProjectileHitHandler(P.TYPES.Magic, function(projectile, hitResult)
        if not state.active or not hitResult or not sameObject(hitResult.hitObject, state.player) then return end
        local spellId, caster = extractVanillaInfo(projectile and projectile.userData)
        if spellId then emitReflected(spellId, caster, hitResult.hitPos, nil) end
        -- false would only stop other Lua handlers; it does NOT cancel the engine
        -- impact, so native reflection is handled by the 100% native Reflect guard on the player.
    end)
    if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' VANILLA PROJECTILE HOOK installed') end end
end

local function removeTestCaster()
    if isValid(testCaster) then pcall(testCaster.remove, testCaster) end
    if isValid(testEmitter) then pcall(testEmitter.remove, testEmitter) end
    testCaster = nil
    testEmitter = nil
end

local function spawnTestCaster()
    if not state.player or not state.player.cell then return nil end
    removeTestCaster()

    local actor = nil
    local usedId = nil
    for _, id in ipairs(testCfg.testCasterActorIds or { 'mudcrab', 'rat', 'scrib' }) do
        local ok, obj = pcall(world.createObject, tostring(id), 1)
        if ok and obj then
            actor, usedId = obj, tostring(id)
            break
        end
    end
    if not actor then
        if requiemDebugEnabled() then print(TAG .. ' TEST CASTER SPAWN FAILED') end
        return nil
    end

    pcall(actor.setSaveState, actor, false)
    local dir = state.direction and state.direction:normalize() or (state.player.rotation * util.vector3(0, 1, 0))
    local flat = util.vector3(dir.x, dir.y, 0)
    local flatLen = math.sqrt(flat.x * flat.x + flat.y * flat.y + flat.z * flat.z)
    if flatLen < 0.01 then flat = state.player.rotation * util.vector3(0, 1, 0) end
    flat = flat:normalize()
    local distance = math.max(250, number(testCfg.testCasterDistance, number(testCfg.incomingDistance, 850)))
    local pos = state.player.position + flat * distance
    local okTp = pcall(actor.teleport, actor, state.player.cell, pos, state.player.rotation)
    if not okTp then
        pcall(actor.remove, actor)
        if requiemDebugEnabled() then print(TAG .. ' TEST CASTER TELEPORT FAILED | id=' .. tostring(usedId)) end
        return nil
    end

    testCaster = actor
    testCasterLifetime = math.max(1.0, number(testCfg.testCasterLifetimeSeconds, 8.0))
    if requiemDebugEnabled() then print(string.format('%s TEST CASTER SPAWN | id=%s | distance=%.0f | health=%.2f',
        TAG, tostring(usedId), distance, number(healthCurrent(actor), -1))) end
    return actor
end

local function onState(data)
    if type(data) ~= 'table' then return end
    local wasActive = state.active
    state.active = data.active == true
    state.player = data.player or state.player
    state.direction = data.direction or state.direction
    state.origin = data.origin or state.origin
    state.thirdPerson = data.thirdPerson == true
    state.provider = tostring(data.provider or state.provider or 'reflect') == 'ward' and 'ward' or 'reflect'
    if state.active and not wasActive then
        resetWardPower('channel-start')
        spawnWorldAura('channel-start')
    elseif state.active then
        updateWorldAura()
    elseif wasActive then
        resetWardPower('channel-stop')
        removeWorldAura('channel-stop')
    end
    if state.active and not wasActive and testCfg.enabled == true and testCfg.autoIncomingProjectile == true then
        if not (testCfg.oncePerSession == true and testFiredThisSession) then
            testCountdown = math.max(0.05, number(testCfg.incomingDelaySeconds, 1.0))
        end
    elseif not state.active then
        testCountdown = nil
        testLaunchCountdown = nil
    end
end

local function stableFallbackAttacker()
    for _, actor in ipairs(world.activeActors or {}) do
        if actor and not sameObject(actor, state.player) and isValid(actor) and not sameObject(actor, testCaster) then
            return actor
        end
    end
    return nil
end

local function ensureTestEmitter()
    if isValid(testEmitter) then return testEmitter end
    if not isValid(testCaster) or not state.player or not state.player.cell then return nil end
    for _, id in ipairs(testCfg.testEmitterObjectIds or { 'misc_com_bottle_01', 'misc_com_bottle_02', 'misc_de_bowl_01' }) do
        local ok, obj = pcall(world.createObject, tostring(id), 1)
        if ok and obj then
            pcall(obj.setSaveState, obj, false)
            local pos = testCaster.position + util.vector3(0, 0, -120)
            local okTp = pcall(obj.teleport, obj, state.player.cell, pos, state.player.rotation)
            if okTp then
                testEmitter = obj
                if cfg.debugLogging == true then
                    if requiemDebugEnabled() then print(string.format('%s TEST EMITTER READY | id=%s', TAG, tostring(id))) end
                end
                return obj
            end
            pcall(obj.remove, obj)
        end
    end
    return nil
end

local function tryLaunchTestBolt()
    if not state.active or not state.player or not I.MagExp or not isValid(testCaster) then
        return false
    end

    testLaunchAttempts = testLaunchAttempts + 1
    local visualCaster = testCaster
    local attacker = visualCaster

    -- A freshly teleported creature is not always immediately accepted by SFP
    -- as a casting Actor. Give it two attempts after activation, then use any
    -- already-active non-player actor only for attribution while keeping the
    -- visible projectile origin on the spawned test creature.
    if testLaunchAttempts >= 3 then
        attacker = stableFallbackAttacker() or visualCaster
    end

    local height = number(testCfg.testCasterHeightOffset, 65.0)
    local start = visualCaster.position + util.vector3(0, 0, height)
    local target = state.player.position + util.vector3(0, 0, height)
    local towardPlayer = target - start
    local towardLen = math.sqrt(towardPlayer.x * towardPlayer.x + towardPlayer.y * towardPlayer.y + towardPlayer.z * towardPlayer.z)
    if towardLen < 1 then return false end

    local spellId = tostring(cfg.testBoltSpellId or 'requiem_reflect_channel_test_bolt')
    local spellExists = core.magic.spells.records[spellId] ~= nil
    local casterCell = visualCaster.cell and tostring(visualCaster.cell.name or visualCaster.cell.id or '?') or '<nil>'
    local attackerCell = attacker and attacker.cell and tostring(attacker.cell.name or attacker.cell.id or '?') or '<nil>'

    local launchArgs = {
        attacker = attacker,
        spellId = spellId,
        startPos = start,
        direction = towardPlayer:normalize(),
        speed = math.max(100, number(testCfg.incomingSpeed, 1200)),
        spawnOffset = 0,
        maxLifetime = 5,
        isFree = true,
        unreflectable = false,
        casterLinked = false,
        -- SFP dispatches its direct-hit hitStatic from fireMagicHitEvent only
        -- when muteAudio is false. For the automated debug bolt we silence that
        -- presentation before collision instead of deleting actor VFX afterward.
        -- This also mutes the debug bolt's SFP sounds; the spell payload remains.
        muteAudio = testCfg.muteIncomingImpact == true,
        -- Keep the area fallback tiny as a second debug-only guard.
        areaVfxRecId = tostring(testCfg.incomingImpactVfxRecId or 'VFX_Hands'),
        areaVfxScale = math.max(0.001, number(testCfg.incomingImpactVfxScale, 0.01)),
        userData = {
            requiemReflectTestIncoming = true,
            testCasterRecordId = objectLabel(visualCaster),
            launchAttempt = testLaunchAttempts,
        },
    }

    local mode = 'actor'
    local ok, projOrErr = pcall(I.MagExp.launchSpell, launchArgs)
    local launched = ok and projOrErr ~= nil

    -- If SFP still refuses a freshly spawned Actor, use its dedicated
    -- non-actor emitter API. This only affects the automated debug projectile;
    -- the actual Reflect mechanic continues to operate on real incoming spells.
    if not launched and testLaunchAttempts >= 2 and type(I.MagExp.emitProjectileFromObject) == 'function' then
        local emitter = ensureTestEmitter()
        if emitter then
            mode = 'object-emitter'
            local emitterArgs = {
                source = emitter,
                spellId = spellId,
                startPos = start,
                direction = towardPlayer:normalize(),
                speed = math.max(100, number(testCfg.incomingSpeed, 1200)),
                spawnOffset = 0,
                maxLifetime = 5,
                isFree = true,
                unreflectable = false,
                casterLinked = false,
                muteAudio = testCfg.muteIncomingImpact == true,
                areaVfxRecId = tostring(testCfg.incomingImpactVfxRecId or 'VFX_Hands'),
                areaVfxScale = math.max(0.001, number(testCfg.incomingImpactVfxScale, 0.01)),
                userData = {
                    requiemReflectTestIncoming = true,
                    testCasterRecordId = objectLabel(visualCaster),
                    launchAttempt = testLaunchAttempts,
                    emittedFromObject = true,
                },
            }
            local stable = stableFallbackAttacker()
            if stable then emitterArgs.attacker = stable end
            ok, projOrErr = pcall(I.MagExp.emitProjectileFromObject, emitterArgs)
            launched = ok and projOrErr ~= nil
        end
    end

    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format(
            '%s AUTO TEST BOLT | attempt=%d | mode=%s | launched=%s | pcall=%s | spellExists=%s | impactMuted=%s | visualCaster=%s | visualCell=%s | attacker=%s | attackerCell=%s | return=%s',
            TAG, testLaunchAttempts, mode, tostring(launched), tostring(ok), tostring(spellExists), tostring(testCfg.muteIncomingImpact == true),
            objectLabel(visualCaster), casterCell, objectLabel(attacker), attackerCell,
            tostring(projOrErr)
        )) end
    end

    if launched then
        testFiredThisSession = true
        testBurstRemaining = math.max(0, testBurstRemaining - 1)
        if testBurstRemaining > 0 and state.active and isValid(testCaster) then
            testLaunchCountdown = math.max(0.05, number(testCfg.incomingBurstIntervalSeconds, 0.30))
            if cfg.debugLogging == true then
                if requiemDebugEnabled() then print(string.format('%s AUTO TEST BURST | remaining=%d | nextIn=%.2f',
                    TAG, testBurstRemaining, testLaunchCountdown)) end
            end
        else
            testLaunchCountdown = nil
        end
        return true
    end

    local maxAttempts = math.max(1, math.floor(number(testCfg.launchRetryCount, 6)))
    if testLaunchAttempts < maxAttempts then
        testLaunchCountdown = math.max(0.05, number(testCfg.launchRetryDelaySeconds, 0.30))
    else
        testLaunchCountdown = nil
        if requiemDebugEnabled() then print(string.format('%s AUTO TEST BOLT FAILED | attempts=%d | spell=%s | keep holding Reflect and send this log',
            TAG, testLaunchAttempts, spellId)) end
    end
    return false
end

local function launchAutoTest()
    if not state.active or not state.player or not I.MagExp then return end
    local caster = spawnTestCaster()
    if not caster then return end

    testLaunchAttempts = 0
    testBurstRemaining = math.max(1, math.floor(number(testCfg.incomingBurstCount, 1)))
    testLaunchCountdown = math.max(0.05, number(testCfg.casterActivationDelaySeconds, 0.40))
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%s TEST CASTER ARMED | caster=%s | launchDelay=%.2f | burst=%d | interval=%.2f',
            TAG, objectLabel(caster), testLaunchCountdown, testBurstRemaining,
            math.max(0.05, number(testCfg.incomingBurstIntervalSeconds, 0.30)))) end
    end
end

local function updateDamageChecks(dt)
    for i = #pendingDamageChecks, 1, -1 do
        local row = pendingDamageChecks[i]
        row.delay = row.delay - dt
        if row.delay <= 0 then
            local after = healthCurrent(row.target)
            if after ~= nil then
                if requiemDebugEnabled() then print(string.format('%s DAMAGE CHECK | spell=%s | target=%s | before=%.2f | after=%.2f | delta=%.2f | result=%s',
                    TAG, row.spellId, objectLabel(row.target), row.before, after, row.before - after,
                    (after < row.before - 0.01) and 'DAMAGE_CONFIRMED' or 'NO_DAMAGE_DETECTED')) end
            else
                if requiemDebugEnabled() then print(string.format('%s DAMAGE CHECK | spell=%s | target=%s | result=TARGET_UNAVAILABLE',
                    TAG, row.spellId, objectLabel(row.target))) end
            end
            table.remove(pendingDamageChecks, i)
        end
    end
end

local function updatePlayerProtectionChecks(dt)
    for i = #pendingPlayerProtectionChecks, 1, -1 do
        local row = pendingPlayerProtectionChecks[i]
        row.delay = row.delay - dt
        if row.delay <= 0 then
            local after = healthCurrent(state.player)
            local active = false
            if state.player then
                local spells = Actor.activeSpells(state.player)
                if spells and type(spells.isSpellActive) == 'function' then
                    local ok, v = pcall(spells.isSpellActive, spells, row.spellId)
                    active = ok and v == true
                end
            end
            if after ~= nil then
                if requiemDebugEnabled() then print(string.format('%s PLAYER PROTECTION CHECK | spell=%s | before=%.2f | after=%.2f | delta=%.2f | incomingActive=%s | result=%s',
                    TAG, row.spellId, row.before, after, row.before - after, tostring(active),
                    (after >= row.before - 0.01 and not active) and 'BLOCKED' or 'LEAKED')) end
            end
            table.remove(pendingPlayerProtectionChecks, i)
        end
    end
end

local function actorKey(actor)
    return tostring(actor)
end

local function setHealthCurrent(actor, value)
    if not actor then return false end
    local ok, stat = pcall(Actor.stats.dynamic.health, actor)
    if not ok or not stat then return false end
    local maxHealth = math.max(0.0, number(stat.base, 0.0) + number(stat.modifier, 0.0))
    local target = math.max(0.0, math.min(maxHealth, number(value, number(stat.current, 0.0))))
    local setOk = pcall(function() stat.current = target end)
    return setOk
end

local function removeNativeReflectedInstance(actor, spell)
    if not actor or not spell or not spell.activeSpellId then return false end
    local ok, spells = pcall(Actor.activeSpells, actor)
    if not ok or not spells then return false end
    local removed = pcall(spells.remove, spells, spell.activeSpellId)
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%s NATIVE REFLECT INSTANCE CANCEL | target=%s | spell=%s | activeId=%s | removed=%s',
            TAG, objectLabel(actor), tostring(spell.id or '?'), tostring(spell.activeSpellId), tostring(removed))) end
    end
    return removed
end

local function rollbackImmediateNativeHealthDamage(actor, beforeHealth, spellId, power)
    local now = healthCurrent(actor)
    if now == nil or beforeHealth == nil then return 0.0 end
    local lost = math.max(0.0, beforeHealth - now)
    if lost <= 0.001 then return 0.0 end

    -- OpenMW may apply a zero-duration damage effect before Lua observes the
    -- reflected ActiveSpell. Undo only up to this spell's computed power so an
    -- unrelated hit in the same 30 ms window is not fully erased.
    local undo = math.min(lost, math.max(0.0, number(power, 0.0)))
    if undo <= 0.001 then return 0.0 end
    local restored = setHealthCurrent(actor, now + undo)
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%s NATIVE REFLECT HEALTH ROLLBACK | target=%s | spell=%s | lost=%.2f | undo=%.2f | restored=%s',
            TAG, objectLabel(actor), tostring(spellId), lost, undo, tostring(restored))) end
    end
    return restored and undo or 0.0
end

local function applyBrokenVanillaSpellToPlayer(spellId, originalCaster)
    if not state.player or not I.MagExp or type(I.MagExp.applySpellToActor) ~= 'function' then
        return false
    end
    local hitPos = state.player.position + util.vector3(0, 0, 90)
    local ok, result = pcall(I.MagExp.applySpellToActor,
        tostring(spellId), originalCaster, state.player, hitPos,
        false, nil, nil, true, true,
        { requiemWardBrokenPassThrough = true, requiemOriginalVanillaSpell = true },
        false, false, false)
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%s VANILLA BREAK PASS | spell=%s | caster=%s | applied=%s | result=%s',
            TAG, tostring(spellId), objectLabel(originalCaster), tostring(ok), tostring(result))) end
    end
    return ok
end

local function sourceHasHostileTargetEffect(id)
    id = tostring(id or '')
    if id == '' then return false end

    local rec = core.magic.spells.records[id] or core.magic.enchantments.records[id]
    if not rec or not rec.effects then return false end

    -- Native Reflect only gives us the reflected ActiveSpell after the engine
    -- has processed the incoming vanilla projectile.  For this 0.51 fallback,
    -- a reflected source must contain at least one Target-range effect.
    -- Do not require the MagicEffect record's `harmful` flag here: some
    -- vanilla/modded effect records do not expose it consistently through Lua.
    for _, effect in pairs(rec.effects) do
        if effect.range == core.magic.RANGE.Target then
            return true
        end
    end
    return false
end

local function emitNativeReturnProjectile(spellId, originalCaster)
    -- This is the REAL reflected spell. It flies in the player's current aim
    -- direction and carries the original spell payload. There is deliberately
    -- no homing and no target veto: the player has to aim and can miss.
    local launched = emitReflected(spellId, originalCaster, nil, {
        attacker = originalCaster,
        spellId = tostring(spellId),
        unreflectable = false,
        userData = { requiemOriginalVanillaSpell = true },
    })
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%s VANILLA REAL RETURN | spell=%s | originalCaster=%s | launched=%s | aimControlled=true',
            TAG, tostring(spellId), objectLabel(originalCaster), tostring(launched))) end
    end
    return launched
end

local function reflectedSpellProbeKey(actor, spell)
    return tostring(actor) .. '|' .. tostring(spell and spell.activeSpellId or spell and spell.id or '?')
end

local function effectListForLog(spell)
    local parts = {}
    if spell and spell.effects then
        for _, effect in pairs(spell.effects) do
            local mag = number(effect.magnitudeThisFrame,
                number(effect.maxMagnitude, number(effect.minMagnitude, 0.0)))
            parts[#parts + 1] = string.format('%s=%.1f',
                tostring(effect.id or '?'), math.max(0.0, mag))
        end
    end
    return table.concat(parts, ',')
end

local function probeNativeReflections(dt)
    if not state.active or not state.player then
        nativeReflectedSeen = {}
        nativeActorHealth = {}
        nativeReflectProbeTimer = 0.0
        nativeReflectProbePrimed = false
        return
    end

    nativeReflectProbeTimer = nativeReflectProbeTimer - dt
    if nativeReflectProbeTimer > 0.0 then return end
    nativeReflectProbeTimer = 0.03

    if not nativeReflectProbePrimed then
        for _, actor in pairs(world.activeActors) do
            if isValid(actor) and not sameObject(actor, state.player) then
                local ok, spells = pcall(Actor.activeSpells, actor)
                if ok and spells then
                    for _, spell in pairs(spells) do
                        nativeReflectedSeen[reflectedSpellProbeKey(actor, spell)] = true
                    end
                end
                nativeActorHealth[actorKey(actor)] = healthCurrent(actor)
            end
        end
        nativeReflectProbePrimed = true
        if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' NATIVE REFLECT PROBE PRIMED') end end
        return
    end

    for _, actor in pairs(world.activeActors) do
        if isValid(actor) and not sameObject(actor, state.player) then
            local keyActor = actorKey(actor)
            local previousHealth = nativeActorHealth[keyActor]
            local dx = actor.position.x - state.player.position.x
            local dy = actor.position.y - state.player.position.y
            local dz = actor.position.z - state.player.position.z
            local dist2 = dx*dx + dy*dy + dz*dz

            if dist2 <= (2500.0 * 2500.0) then
                local ok, spells = pcall(Actor.activeSpells, actor)
                if ok and spells then
                    for _, spell in pairs(spells) do
                        local caster = spell and spell.caster or nil
                        local id = string.lower(tostring(spell and spell.id or ''))
                        local key = reflectedSpellProbeKey(actor, spell)
                        if not nativeReflectedSeen[key] then
                            nativeReflectedSeen[key] = true

                            if id ~= ''
                                and id ~= string.lower(tostring(cfg.guardSpellId or 'requiem_reflect_channel_guard'))
                                and id ~= string.lower(tostring(cfg.selectorSpellId or 'requiem_shalidors_mirror'))
                                and id ~= string.lower(tostring((type(cfg.wardSpell) == 'table' and cfg.wardSpell.selectorSpellId) or 'requiem_arcane_ward_1')) then

                                local power, details = wardPowerRules.sourcePower(id, nil, wardCfg)
                                local powerParts = details and details.parts and table.concat(details.parts, ',') or ''
                                local hostileTarget = sourceHasHostileTargetEffect(id)
                                local selfCaster = caster and sameObject(caster, actor) or false

                                if cfg.debugLogging == true then
                                    if requiemDebugEnabled() then print(string.format(
                                        '%s NEW ACTIVE SPELL | target=%s | spell=%s | caster=%s | selfCaster=%s | hostileTarget=%s | power=%.1f | recordEffects=%s | activeEffects=%s',
                                        TAG, objectLabel(actor), tostring(id), objectLabel(caster),
                                        tostring(selfCaster), tostring(hostileTarget),
                                        number(power, 0.0), tostring(powerParts), effectListForLog(spell)
                                    )) end
                                end

                                if selfCaster and hostileTarget and number(power, 0.0) > 0.0 then
                                    -- Native Reflect is ONLY our OpenMW 0.51 interception hook.
                                    -- Remove/undo its gameplay result before doing anything else.
                                    removeNativeReflectedInstance(actor, spell)
                                    rollbackImmediateNativeHealthDamage(actor, previousHealth, id, power)

                                    -- Now Requiem owns the outcome. WardPower decides whether
                                    -- the spell becomes a real player-fired projectile or passes
                                    -- through after breaking the ward.
                                    local reflected = consumeWardPowerForSpell(id, { attacker = actor })
                                    if reflected then
                                        if providerName() == 'reflect' then
                                            emitNativeReturnProjectile(id, actor)
                                        elseif cfg.debugLogging == true then
                                            if requiemDebugEnabled() then print(string.format('%s WARD BLOCK | source=vanilla | spell=%s | caster=%s | outwardProjectile=false',
                                                TAG, tostring(id), objectLabel(actor))) end
                                        end
                                    else
                                        applyBrokenVanillaSpellToPlayer(id, actor)
                                    end
                                end
                            end
                        end
                    end
                end
            end

            nativeActorHealth[keyActor] = healthCurrent(actor)
        end
    end
end

local function onUpdate(dt)
    dt = math.max(0, number(dt, 0))
    if sfpVetoTokenTtl > 0 then
        sfpVetoTokenTtl = math.max(0.0, sfpVetoTokenTtl - dt)
        if sfpVetoTokenTtl <= 0 then sfpVetoTokens = 0 end
    end
    updateWardPower(dt)
    wardHudPublishTimer = wardHudPublishTimer - dt
    if wardHudPublishTimer <= 0.0 then
        wardHudPublishTimer = 0.05
        publishWardPowerHud(false)
    end
    updateDamageChecks(dt)
    updatePlayerProtectionChecks(dt)
    probeNativeReflections(dt)
    updateWorldAura()
    if isValid(testCaster) then
        testCasterLifetime = testCasterLifetime - dt
        if testCasterLifetime <= 0 then
            if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' TEST CASTER CLEANUP | reason=timeout') end end
            removeTestCaster()
        end
    end
    if testCountdown then
        testCountdown = testCountdown - dt
        if testCountdown <= 0 then
            testCountdown = nil
            launchAutoTest()
        end
    end
    if testLaunchCountdown then
        testLaunchCountdown = testLaunchCountdown - dt
        if testLaunchCountdown <= 0 then
            testLaunchCountdown = nil
            tryLaunchTestBolt()
        end
    end
end

local function onInit()
    removeWorldAura('init')
    resetWardPower('init')
    installSfpTargetFilter()
    installVanillaProjectileHook()
    if requiemDebugEnabled() then print(string.format('%s v0.96z81fi GLOBAL armed | sfp=%s | sfpVeto=%s | aoe=%s | autoTest=%s | Mirror=%.0fWP | Ward=%.0fWP/%.0f%%phys | hitVerification=true',
        TAG, tostring(I.MagExp ~= nil), tostring(sfpTargetFilterInstalled), tostring(cfg.allowAoE == true), tostring(testCfg.autoIncomingProjectile == true),
        math.max(0.0, number(wardCfg.maxPower, 200.0)),
        math.max(0.0, number(type(cfg.wardSpell) == 'table' and cfg.wardSpell.maxPower, 20.0)),
        math.max(0.0, number(type(cfg.wardSpell) == 'table' and cfg.wardSpell.physicalDamageReductionPercent, 50.0)))) end
end

local function onLoad()
    removeWorldAura('load')
    handledSfp = {}
    reflectedSfp = {}
    pendingDamageChecks = {}
    pendingPlayerProtectionChecks = {}
    testCountdown = nil
    testCaster = nil
    testEmitter = nil
    testCasterLifetime = 0.0
    testLaunchCountdown = nil
    testLaunchAttempts = 0
    testBurstRemaining = 0
    wardHudPublishTimer = 0.0
    wardHudLastActive = nil
    wardHudLastCurrent = nil
    nativeReflectProbeTimer = 0.0
    nativeReflectedSeen = {}
    nativeReflectProbePrimed = false
    nativeActorHealth = {}
    resetWardPower('load')
end

return {
    engineHandlers = { onInit=onInit, onLoad=onLoad, onUpdate=onUpdate },
    eventHandlers = {
        RequiemReflectChannelState = onState,
        MagExp_ProjectileCollision = function(data) handleSfpCollision(data, 'collision') end,
        MagExp_OnMagicHit = handleMagicHit,
    },
}
