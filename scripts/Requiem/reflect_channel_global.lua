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
local castProfiles = require('scripts.Requiem.spell_cast_profiles')
local wardPowerRules = require('scripts.Requiem.ward_power')
local wardActors = require('scripts.Requiem.ward_actor_rules')

-- One resolver implementation, instantiated for each actual protected actor.
-- Returned SFP identifiers stay shared so another actor cannot reflect them again.
local reflectedSfp = {}
local reflectedSfpOrder = {}
-- Recent incoming identities outlive idle owners, without retaining an actor
-- update closure. Retirement must not turn an already blocked hit into PASS.
local handledOwnedElemental = {}
local handledOwnedElementalOrder = {}
local handledSfp = {}
local handledSfpOrder = {}
local function rememberReturned(id)
    if reflectedSfp[id] then return end
    reflectedSfp[id]=true;reflectedSfpOrder[#reflectedSfpOrder+1]=id
    local limit=math.max(1,math.floor(tonumber(balance.reflectChannel.reflectedProjectileHistoryLimit) or 1))
    if #reflectedSfpOrder>limit then reflectedSfp[table.remove(reflectedSfpOrder,1)]=nil end
end
local function validWardActor(actor)
    if not wardActors.isEligible(actor) then return false end
    local ok,valid=pcall(function()return actor:isValid() and not types.Actor.isDead(actor)end)
    return ok and valid==true
end
local function newOwner(ownerActor)

local Actor = types.Actor
local cfg = balance.reflectChannel or {}
local testCfg = cfg.testBootstrap or {}
local wardCfg = type(cfg.wardPower) == 'table' and cfg.wardPower or {}
local TAG = '[Requiem:ReflectChannel]'
local state = { active=false, player=ownerActor, direction=nil, origin=nil, thirdPerson=false, provider='reflect' }
local testCountdown = nil
local testFiredThisSession = false
local pendingPlayerProtectionChecks = {}
local sfpTargetFilterInstalled = false
local sfpTargetFilter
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
local wardBreakLockout = 0.0
local wardWasFull = false
local sfpVetoTokens = 0
local sfpVetoTokenTtl = 0.0
local wardHudPublishTimer = 0.0
local wardHudLastActive = nil
local wardHudLastCurrent = nil
local publishWardPowerHud
local removeWorldAura

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0 end
    return v
end

local wardProfiles=require('scripts.Requiem.ward_profiles')
local blockingSources=require('scripts.Requiem.blocking_ward_sources')
local function providerName()return wardProfiles.provider(state.provider)end
local function providerProfile()return wardProfiles.definition(providerName())end
local function providerSelectorSpellId()return providerProfile().selectorSpellId end
local function providerWardEffectId()
    local p=providerProfile();return p.wardEffectId or p.reflectEffectId
end
local function wardMaxPower()
    return state.snapshot and state.snapshot.maxPower or wardProfiles.snapshot(providerName(),0,false,false).maxPower
end

local function refreshActorAim()
    if state.player and not types.Player.objectIsInstance(state.player) then
        state.direction=state.player.rotation*util.vector3(0,1,0)
        state.origin=state.player.position+util.vector3(0,0,number(cfg.actorOriginHeight,0))
        state.thirdPerson=true
    end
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
    wardPowerCurrent = state.active and math.min(maxPower, math.max(0, number(wardCfg.initialPower, 0))) or 0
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
    dt = math.max(0, number(dt, 0))
    local delayed = math.min(dt, wardRechargeDelay)
    wardRechargeDelay = math.max(0, wardRechargeDelay - dt)
    dt = dt - delayed
    local maxPower = wardMaxPower()
    local rate = math.max(0, number(providerProfile().chargePerSecond, wardCfg.chargePerSecond))
    wardPowerCurrent = math.min(maxPower, wardPowerCurrent + rate * dt)
    wardWasFull = wardPowerCurrent >= maxPower
    publishWardPowerHud(false)
end

local function armSfpVetoToken()
    sfpVetoTokens = sfpVetoTokens + 1
    sfpVetoTokenTtl = math.max(sfpVetoTokenTtl, math.max(0.01, number(wardCfg.sfpVetoTokenSeconds, 0.20)))
end


local function notifyWardBreak(spellId, data, incoming, before)
    -- Stop global protection immediately so no later projectile in the same burst
    -- can be treated as protected before the PLAYER script processes the break.
    state.active = false
    wardBreakLockout=math.max(number(wardBreakLockout,0),math.max(0,number(wardCfg.breakLockoutSeconds,1.25)))
    if removeWorldAura then removeWorldAura('ward-break') end
    publishWardPowerHud(true)
    sfpVetoTokens = 0
    sfpVetoTokenTtl = 0.0
    if state.player and type(state.player.sendEvent) == 'function' then
        local ok, err = pcall(state.player.sendEvent, state.player, 'RequiemReflectWardBreak', {
            provider=providerName(),
            blockingSource=state.blockingSource,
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
    local enough = incoming <= before
    local parts = (details and type(details.parts) == 'table') and table.concat(details.parts, ',') or ''
    wardWasFull = false
    if enough then
        wardPowerCurrent = math.max(0.0, before - incoming)
        local fraction=state.snapshot and state.snapshot.refundFraction or 0
        if fraction>0 and incoming>0 and state.player then
            state.player:sendEvent('RequiemWardMagickaRefund', {amount=incoming*fraction})
        end
        wardRechargeDelay = math.max(0, number(wardCfg.rechargeDelaySeconds, 0.75))
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format('%s WARD POWER HIT | provider=%s | spell=%s | power=%.1f | before=%.1f | after=%.1f | result=%s | effects=%s',
                TAG, providerName(), tostring(spellId), incoming, before, wardPowerCurrent,
                require('scripts.Requiem.ward_profiles').reflectsProjectiles(providerName()) and 'REFLECT' or 'BLOCK', parts)) end
        end
        publishWardPowerHud(true)
        return true, incoming, before, wardPowerCurrent
    end

    wardPowerCurrent = 0.0
    wardRechargeDelay = 0.0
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
    ..(ownerActor and (':'..tostring(ownerActor.id)) or '')
local worldAuraActive = false
local worldAuraPos = nil
local worldAuraCell = nil
local worldAuraMode = nil

local function reflectVisualCfg()
    return type(cfg.visuals) == 'table' and cfg.visuals or {}
end

removeWorldAura = function(reason)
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

local function sameBlockingSource(a,b)
    return a and b and a.provider==b.provider and a.object==b.object and a.slot==b.slot
        and a.recordId==b.recordId and a.enchantmentId==b.enchantmentId
end

-- The local Guard owns readiness/input. GLOBAL independently authenticates the
-- live native worn source before every update and projectile decision.
local function refreshBlockingSource()
    if not state.active then return end
    local live=cfg.enabled~=false and not core.isWorldPaused() and validWardActor(state.player)
    if live then refreshActorAim() end
    if live and not wardProfiles.isBlockingProvider(state.provider) then return end
    local fresh=live and blockingSources.validate(state.player,state.blockingSource)
    if fresh and sameBlockingSource(fresh,state.blockingSource) then return end
    state.active=false;state.blockingSource=nil
    resetWardPower('block-source-lost');removeWorldAura('block-source-lost')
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

local function isOnHitEnchantment(id)
    local magic=core.magic
    local enums=magic and magic.ENCHANTMENT_TYPE
    local records=magic and magic.enchantments and magic.enchantments.records
    local record=records and records[tostring(id or '')]
    return record and enums and record.type==enums.CastOnStrike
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
        if id then rememberReturned(id) end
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
    local returned=userData.requiemReflected == true or (projectileId and reflectedSfp[projectileId])
    if returned then
        if source == 'collision' then queueDamageCheck({
            actor = target, target = target, spellId = data.spellId, hitPos = data.hitPos,
            projectile = data.projectile, userData = { requiemReflected = true },
        }) end
        -- Keep the recent returned id through duplicate callbacks and other
        -- defender owners; only the bounded shared history evicts it.
    end

    if not state.active or not sameObject(target, state.player) then return end

    local spellId = tostring(data.spellId or '')
    -- Authored and crafted native weapon enchantments are contact powers,
    -- including SFP's magic-hit notification. CastOnUse projectiles retain
    -- the existing spell collision route and its Ward/Mirror decision.
    if isOnHitEnchantment(spellId) then return end
    local carrierSelector=string.lower(spellId):match('^(.-)_projectile$')
    local carrierProfile=carrierSelector and castProfiles.get(carrierSelector)
    if carrierProfile and carrierProfile.delivery=='projectile'
        and castProfiles.projectileWardRoute(carrierProfile) then
        -- Trusted carriers are inert. Their gameplay collision reaches the
        -- existing mental/targeted Ward owner, which consumes power once.
        -- Even zero-power SFP blocking would cancel/veto the gameplay route.
        return
    end
    local selectorId = string.lower(tostring(cfg.selectorSpellId or 'requiem_shalidors_mirror'))
    local wardSelectorId = string.lower(tostring((type(cfg.wardSpell) == 'table' and cfg.wardSpell.selectorSpellId) or 'requiem_arcane_ward_1'))

    -- The maintained selector is a Self spell. SFP emits a magic-hit event for
    -- that application too, but it is not hostile incoming magic and must never
    -- consume/break its own WardPower. The attacker check also protects future
    -- self-targeted channel effects that reuse this framework.
    if string.lower(spellId) == selectorId or string.lower(spellId) == wardSelectorId or string.lower(spellId)==cfg.wardSpell2.selectorSpellId or sameObject(data.attacker, state.player) then
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format('%s SELF MAGIC IGNORE | source=%s | spell=%s | caster=%s',
                TAG, tostring(source), tostring(spellId ~= '' and spellId or '?'), objectLabel(data.attacker))) end
        end
        return
    end

    local key = tostring(target.id)..'\0'..tostring(sfpProjectileKey(data))
    if handledSfp[key] then return end
    handledSfp[key] = true
    handledSfpOrder[#handledSfpOrder+1]=key
    local limit=math.max(1,math.floor(tonumber(cfg.incomingProjectileHistoryLimit) or 1))
    if #handledSfpOrder>limit then handledSfp[table.remove(handledSfpOrder,1)]=nil end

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
    if not returned and require('scripts.Requiem.ward_profiles').reflectsProjectiles(providerName()) then
        emitReflected(spellId, data.attacker, data.hitPos, data)
    elseif cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%s WARD BLOCK | source=SFP | spell=%s | caster=%s | outwardProjectile=false',
            TAG, tostring(spellId), objectLabel(data.attacker))) end
    end
end

-- Requiem-owned elemental/Sun delivery asks the existing Ward owner to decide the
-- player hit before its victim-local resolver can roll Reflect/Absorption.
-- This path does not arm an SFP veto token or add a second native spell.
local function handleOwnedElementalWardCheck(data)
    local probe = balance.destructionStreams and balance.destructionStreams.ownedDelivery or {}
    local hitId=type(data)=='table' and (data.hitId or data.sourceId)
    local targetedProfile=type(data)=='table' and data.projectileId~=nil and castProfiles.get(data.spellId)
    local targetedRequest=targetedProfile and castProfiles.projectileWardRoute(targetedProfile)=='targeted'
    if targetedRequest then
        if type(data.hitId)~='string' or data.projectileId==nil
            or data.hitId~='targeted:'..tostring(data.projectileId)
            or not data.target or not data.target:isValid()
            or not types.Actor.objectIsInstance(data.target) or types.Actor.isDead(data.target)
            or not data.attacker or not data.attacker:isValid()
            or not types.Actor.objectIsInstance(data.attacker) then return end
        local key=tostring(data.target.id)..'\0'..data.hitId
        if handledOwnedElemental[key] then return end
        handledOwnedElemental[key]=true
        handledOwnedElementalOrder[#handledOwnedElementalOrder+1]=key
        if #handledOwnedElementalOrder>(tonumber(probe.recentHitLimit) or 256) then
            handledOwnedElemental[table.remove(handledOwnedElementalOrder,1)]=nil
        end
        local decision,wardBroke='PASS',false
        if state.active and sameObject(data.target,state.player) and not sameObject(data.target,data.attacker) then
            local powerData={attacker=data.attacker,forcedEffects={0}}
            if targetedProfile.targetEffect=='mobility' then
                -- Mobility records are inert baseCost=0 markers. Charge the
                -- one selected gameplay magnitude, not zero or all variants.
                local kind=require('scripts.Requiem.mobility_load').kind(data.spellId)
                local def=kind and balance.mobilityMagic[kind]
                if not def then return end
                local empowered=data.empowered==true and castProfiles.empoweredDefinition(targetedProfile)
                powerData.requiemOwnedMagicPower=def[empowered and 'empowered' or 'normal']
            elseif targetedProfile.targetEffect=='surface-light' then
                powerData.requiemOwnedMagicPower=balance.magic.alteration.spells.requiem_alt_light.magnitude
            end
            if consumeWardPowerForSpell(data.spellId,powerData) then
                decision=require('scripts.Requiem.ward_profiles').reflectsProjectiles(providerName()) and data.reflected~=true and 'REFLECT' or 'BLOCK'
            else wardBroke=true end
        end
        core.sendGlobalEvent('RequiemTargetedProjectileWardResult',{
            projectileId=data.projectileId,spellId=data.spellId,target=data.target,attacker=data.attacker,
            decision=decision,wardBroke=wardBroke,
            origin=decision=='REFLECT' and state.origin or nil,
            direction=decision=='REFLECT' and state.direction or nil,
        })
        return
    end
    local mentalRequest=type(data)=='table'
        and tostring(data.spellId or ''):find('requiem_illusion_',1,true)==1
    if (probe.enabled ~= true and not mentalRequest)
        or type(data) ~= 'table' or type(hitId) ~= 'string'
        or not data.target or not data.target:isValid()
        or (not types.Actor.objectIsInstance(data.target) and not mentalRequest)
        or not data.attacker or not data.attacker:isValid()
        or sameObject(data.target, data.attacker) then return end
    local spellId = tostring(data.spellId or '')
    local knownSpell,elementDef,mentalDef = false,nil,nil
    local weapon=require('scripts.Requiem.bow_enchantments').weaponDefinition(spellId)
    if weapon then knownSpell=true;elementDef=weapon end
    if spellId:find('requiem_illusion_',1,true)==1 then
        mentalDef=require('scripts.Requiem.illusion_control_rules').definition(spellId)
        if mentalDef then
            if type(data.sourceId)~='string' or type(data.power)~='number'
                or type(data.durationSeconds)~='number' or type(data.wardPower)~='number'
                or data.power~=data.power or data.durationSeconds~=data.durationSeconds
                or data.wardPower~=data.wardPower or data.power==math.huge
                or data.durationSeconds==math.huge or data.wardPower==math.huge
                or data.power<=0 or data.durationSeconds<=0 or data.wardPower<0 then return end
            knownSpell=true
            if not types.Player.objectIsInstance(data.target)
                and not types.NPC.objectIsInstance(data.target)
                and not types.Creature.objectIsInstance(data.target) then return end
        end
    end
    for id, def in pairs(balance.destructionStreams.spells) do
        if spellId == id..'_segment' or spellId == id..'_empowered_segment' then
            knownSpell = true
            elementDef = def
            break
        end
    end
    if not knownSpell then
        for id,def in pairs(balance.destructionProjectiles.spells) do
            if spellId==id..'_bolt' or spellId==id..'_empowered_bolt' then
                knownSpell=true;elementDef=def;break
            end
        end
    end
    if not knownSpell then
        for id,def in pairs(balance.destructionAdept.spells) do
            if spellId==id..'_bolt' or spellId==id..'_empowered_bolt' then
                knownSpell=true;elementDef=def;break
            end
        end
    end
    if not knownSpell then
        for id,def in pairs((balance.restorationSun and balance.restorationSun.spells) or {}) do
            if spellId==id..'_bolt' or spellId==id..'_empowered_bolt' then
                knownSpell=true;elementDef=def;break
            end
        end
    end
    if not knownSpell then
        for id,def in pairs(balance.destructionCloaks.spells) do
            if spellId==id..'_cloak' or spellId==id..'_empowered_cloak' then
                knownSpell=true;elementDef=def;break
            end
        end
    end
    if not knownSpell and (spellId=='requiem_firenova_nova'
        or spellId=='requiem_firenova_empowered_nova') then
        knownSpell=true;elementDef=balance.destructionExpert.firenova
    end
    if not knownSpell and spellId=='requiem_fire_storm_nova' then
        knownSpell=true;elementDef=balance.masterDestruction.fireStorm
    end
    if not knownSpell then return end
    local key=tostring(data.target.id)..'\0'..hitId
    if handledOwnedElemental[key] then return end
    handledOwnedElemental[key] = true
    handledOwnedElementalOrder[#handledOwnedElementalOrder + 1] = key
    if #handledOwnedElementalOrder > (tonumber(probe.recentHitLimit) or 256) then
        handledOwnedElemental[table.remove(handledOwnedElementalOrder, 1)] = nil
    end

    if mentalDef then
        local wardBroke=false
        if state.active and sameObject(data.target,state.player) then
            if consumeWardPowerForSpell(spellId,{
                attacker=data.attacker,requiemOwnedMagicPower=data.wardPower,
            }) then
                if require('scripts.Requiem.ward_profiles').reflectsProjectiles(providerName()) and data.reflected~=true then
                    data.attacker:sendEvent('RequiemIllusionControlHit',{
                        attacker=data.target,spellId=spellId,
                        sourceId=data.sourceId..':ward-return',
                        power=data.power,durationSeconds=data.durationSeconds,
                        wardPower=data.wardPower,reflected=true,absorptionMagicka=data.absorptionMagicka,
                    })
                end
                -- A delivered hostile attempt is spent even if the Ward
                -- stopped it. The victim/caster never receives cast XP.
                if data.token~=nil then data.attacker:sendEvent('RequiemTargetedSpellResult',{
                    token=data.token,spellId=spellId,result='SPENT',reason='ward-blocked',
                }) end
                return
            end
            wardBroke=true
        end
        -- A broken Ward passes the complete payload, matching the existing
        -- owned damage route. Absorption and initial MR remain victim-local.
        data.target:sendEvent('RequiemIllusionControlHit',{
            attacker=data.attacker,spellId=spellId,sourceId=data.sourceId,
            power=data.power,durationSeconds=data.durationSeconds,
            wardPower=data.wardPower,token=data.token,
            reflected=data.reflected,wardChecked=true,wardBroke=wardBroke,
            crimeEligible=data.crimeEligible,absorptionMagicka=data.absorptionMagicka,
        })
        return
    end

    local wardBroke = false
    local weaponHit=weapon~=nil or (data.fromWeapon==true and elementDef.damageType=='sun')
    if not weaponHit and state.active and sameObject(data.target, state.player) then
        local direct=math.max(0,tonumber(data.damage) or 0)
        local secondary=elementDef.resourceEffect and
            math.max(0,tonumber(data.resourceDamage) or direct)
            or math.max(0,tonumber(data.resourceDamage) or 0)
        local boltScale=spellId:find('_empowered_cloak$',1)
            and balance.destructionCloaks.empoweredMagnitudeMultiplier
            or spellId:find('_empowered_bolt$',1)
                and balance.destructionProjectiles.empoweredMagnitudeMultiplier
            or spellId:find('_empowered_nova$',1)
                and balance.destructionProjectiles.empoweredMagnitudeMultiplier or 1
        local burn=elementDef.element=='fire' and balance.destructionStreams.burningEnabled
            and math.max(0,tonumber(elementDef.burnDps or balance.destructionStreams.burnDps) or 0)
                *boltScale or 0
        local physical=math.max(0,tonumber(data.physicalDamage) or 0)
        local dot=math.max(0,tonumber(elementDef.dotHealthDps) or 0)
            +math.max(0,tonumber(elementDef.dotMagickaDps) or 0)
        dot=dot*boltScale
        local profile=data.elementalProfile
        if profile and profile.element=='fire' then
            local publicId=spellId
            for _,suffix in ipairs({'_empowered_segment','_segment',
                '_empowered_bolt','_bolt','_empowered_cloak','_cloak',
                '_empowered_nova','_nova'}) do
                if publicId:sub(-#suffix)==suffix then
                    publicId=publicId:sub(1,-#suffix-1)
                    break
                end
            end
            local meta=require('scripts.Requiem.spell_catalog').get(publicId)
            local rules=require('scripts.Requiem.destruction_perk_rules')
            if not (meta and rules.controlUnlocked(profile,meta.rank)) then burn=0
            else burn=burn*rules.healthPowerMultiplier(profile) end
        else burn=0 end
        if profile then dot=dot*require('scripts.Requiem.destruction_perk_rules').powerMultiplier(profile) end
        if consumeWardPowerForSpell(spellId, {
            attacker=data.attacker,magMin=data.damage,magMax=data.damage,
            requiemOwnedMagicPower=elementDef.damageType=='sun'
                and direct+secondary+physical+burn+dot or nil,
            requiemOwnedElementalPower=elementDef.damageType~='sun'
                and direct+secondary+physical+burn+dot or nil,
        }) then
            if require('scripts.Requiem.ward_profiles').reflectsProjectiles(providerName()) and data.reflected~=true then
                data.attacker:sendEvent('RequiemElementalStreamHit', {
                    hitId=data.hitId..':ward-return',attacker=data.target,
                    damage=data.damage,resourceDamage=data.resourceDamage,
                    physicalDamage=data.physicalDamage,hitPos=data.hitPos,
                    spellId=spellId,reflected=true,
                    elementalProfile=data.elementalProfile,streamToken=data.streamToken,absorptionMagicka=data.absorptionMagicka,
                    fromWeapon=data.fromWeapon,
                })
            end
            if cfg.debugLogging == true and requiemDebugEnabled() then
                print(string.format('%s OWNED ELEMENTAL BLOCK | hit=%s | provider=%s | spell=%s',
                    TAG, data.hitId, providerName(), spellId))
            end
            return
        end
        wardBroke = true
    end
    data.target:sendEvent('RequiemElementalStreamHit', {
        hitId=data.hitId,attacker=data.attacker,damage=data.damage,
        resourceDamage=data.resourceDamage,
        physicalDamage=data.physicalDamage,hitPos=data.hitPos,
        spellId=spellId,reflected=data.reflected,wardChecked=true,wardBroke=wardBroke,
        elementalProfile=data.elementalProfile,streamToken=data.streamToken,absorptionMagicka=data.absorptionMagicka,
        fromWeapon=data.fromWeapon,
    })
end

local function handleMagicHit(data)
    if type(data) ~= 'table' then return end
    local userData = type(data.userData) == 'table' and data.userData or {}
    if userData.requiemReflected == true then
        local target = data.actor or data.target
        local damage = type(data.damage) == 'table' and number(data.damage.health, 0) or 0
        if requiemDebugEnabled() then print(string.format('%s REFLECTED HIT EVENT | spell=%s | target=%s | reportedHealthDamage=%.2f | area=%s',
            TAG, tostring(data.spellId or '?'), objectLabel(target), damage, tostring(data.area or 0))) end
    end

    -- Fallback for SFP versions/configurations where the magic-hit event arrives
    -- but the lower-level collision event does not.
    handleSfpCollision(data, 'magic-hit')
end

local function installSfpTargetFilter()
    if cfg.useSfpTargetFilter ~= true or sfpTargetFilterInstalled then return end
    if not I.MagExp or type(I.MagExp.addTargetFilter) ~= 'function' then
        if requiemDebugEnabled() then print(TAG .. ' WARNING | SFP addTargetFilter unavailable; SFP impacts cannot be pre-vetoed') end
        return
    end
    sfpTargetFilter=function(target)
        -- SFP applies the payload through activeSpells:add() after collision.
        -- Native Spell Absorption can act on that payload, but cannot cancel
        -- the already-arrived projectile before this Ward filter. The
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
    end
    sfpTargetFilterInstalled = true
    if requiemDebugEnabled() then print(TAG .. ' SFP TARGET FILTER installed | conditional WardPower veto') end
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
    refreshBlockingSource()
    local actor=data.actor or data.player or state.player
    if data.active==true and (cfg.enabled==false or core.isWorldPaused()
        or wardBreakLockout>0 or not validWardActor(actor)) then return end
    local wasActive = state.active
    local provider=wardProfiles.provider(data.provider or state.provider)
    local blocking=wardProfiles.isBlockingProvider(provider)
    local source
    if data.active==true and blocking then
        if cfg.enabled==false or core.isWorldPaused() or not validWardActor(actor) then return end
        source=blockingSources.validate(actor,data.blockingSource)
        if not source or source.provider~=provider then return end
    elseif data.blockingSource~=nil then return end
    -- A late ordinary channel stop cannot revoke a newer equipped provider.
    if data.active~=true and state.blockingSource and provider~=state.provider then return end
    local changed=wasActive and (provider~=state.provider
        or (blocking and not sameBlockingSource(state.blockingSource,source)))
    state.active = data.active == true
    state.player = actor
    if actor and not types.Player.objectIsInstance(actor) then
        refreshActorAim()
    else
        state.direction = data.direction or state.direction
        state.origin = data.origin or state.origin
        state.thirdPerson = data.thirdPerson == true
    end
    state.provider = provider
    state.blockingSource=state.active and source or nil
    if state.active and (not wasActive or changed) then
        -- Equipped artifacts have fixed configured power, never caller potency.
        state.snapshot=blocking and wardProfiles.snapshot(provider,0,false,false) or data.snapshot
    end
    if state.active and (not wasActive or changed) then
        resetWardPower('channel-start')
        spawnWorldAura('channel-start')
    elseif state.active then
        updateWorldAura()
    elseif wasActive then
        resetWardPower('channel-stop')
        removeWorldAura('channel-stop')
    end
    if state.active and not wasActive and types.Player.objectIsInstance(state.player)
        and testCfg.enabled == true and testCfg.autoIncomingProjectile == true then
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

local function onUpdate(dt)
    refreshBlockingSource()
    dt = math.max(0, number(dt, 0))
    if not core.isWorldPaused() then wardBreakLockout=math.max(0,wardBreakLockout-dt) end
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
    if requiemDebugEnabled() then print(string.format('%s v0.96z81fi GLOBAL armed | sfp=%s | sfpVeto=%s | aoe=%s | autoTest=%s | Mirror=%.0fWP | Ward=%.0fWP/%.0f%%phys | hitVerification=true',
        TAG, tostring(I.MagExp ~= nil), tostring(sfpTargetFilterInstalled), tostring(cfg.allowAoE == true), tostring(testCfg.autoIncomingProjectile == true),
        math.max(0.0, number(wardCfg.maxPower, 200.0)),
        math.max(0.0, number(type(cfg.wardSpell) == 'table' and cfg.wardSpell.maxPower, 20.0)),
        math.max(0.0, number(type(cfg.wardSpell) == 'table' and cfg.wardSpell.physicalDamageReductionPercent, 50.0)))) end
end

local function onLoad()
    -- Every protection source is transient; the local actor must reactivate it.
    state.active=false;state.blockingSource=nil
    wardBreakLockout=0
    removeWorldAura('load')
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
    resetWardPower('load')
end

-- Public item-hit adapter: weapon contacts pass Ward/Mirror. Native resistance
-- and absorption remain with the existing item payload owner.
local function resolveEnchantmentHit(enchantId,attacker,target,indices)
    return 'pass'
end

return {
    actor=function()return state.player end,
    active=function()return state.active end,
    canRetire=function()
        return not state.active and wardBreakLockout<=0 and sfpVetoTokens<=0
            and sfpVetoTokenTtl<=0 and #pendingDamageChecks==0 and #pendingPlayerProtectionChecks==0
            and testCountdown==nil and testLaunchCountdown==nil
            and not isValid(testCaster) and not isValid(testEmitter) and not worldAuraActive
    end,
    ensureFilter=installSfpTargetFilter,
    filterTarget=function(target)return not sfpTargetFilter or sfpTargetFilter(target)end,
    interfaceName='RequiemWard',
    interface={resolveEnchantmentHit=resolveEnchantmentHit},
    engineHandlers = { onInit=onInit, onLoad=onLoad, onUpdate=onUpdate },
    eventHandlers = {
        RequiemReflectChannelState = onState,
        MagExp_ProjectileCollision = function(data) refreshBlockingSource();handleSfpCollision(data, 'collision') end,
        MagExp_OnMagicHit = function(data) refreshBlockingSource();handleMagicHit(data) end,
        RequiemTargetedProjectileWardCheck = function(data) refreshBlockingSource();handleOwnedElementalWardCheck(data) end,
        RequiemElementalStreamWardCheck = function(data) refreshBlockingSource();handleOwnedElementalWardCheck(data) end,
        RequiemIllusionControlWardCheck = function(data) refreshBlockingSource();handleOwnedElementalWardCheck(data) end,
    },
}

end -- newOwner

local defaultOwner=newOwner()
local owners={}
local sfpFilterInstalled=false
local function actorKey(actor)
    if not actor then return nil end
    local ok,key=pcall(function()
        local id=actor.id
        return id~=nil and tostring(id)~='' and tostring(id) or nil
    end)
    return ok and key or nil
end
local function ownerFor(actor)
    if actor and types.Player.objectIsInstance(actor) then return defaultOwner end
    local key=actorKey(actor)
    return key and owners[key] or nil
end
local function installTargetFilter()
    local cfg=balance.reflectChannel
    if sfpFilterInstalled or cfg.useSfpTargetFilter~=true
        or not I.MagExp or type(I.MagExp.addTargetFilter)~='function' then return end
    defaultOwner.ensureFilter()
    for _,owner in pairs(owners)do owner.ensureFilter()end
    I.MagExp.addTargetFilter(function(target)
        local owner=ownerFor(target)
        return not owner or owner.filterTarget(target)
    end)
    sfpFilterInstalled=true
end
local function onState(data)
    if type(data)~='table' then return end
    if data.actor~=nil and data.player~=nil and data.actor~=data.player then return end
    local actor=data.actor or data.player
    local owner=ownerFor(actor)
    if not owner and data.active==true and validWardActor(actor) then
        local key=actorKey(actor)
        if not key then return end
        owner=newOwner(actor);owners[key]=owner
        owner.engineHandlers.onInit()
    end
    if owner then owner.eventHandlers.RequiemReflectChannelState(data)end
end
local function dispatch(name,data)
    if type(data)~='table' then return end
    local target
    if name=='MagExp_ProjectileCollision' or name=='MagExp_OnMagicHit' then
        target=data.actor or data.target or data.hitObject
    else target=data.target end
    local owner=ownerFor(target) or defaultOwner
    owner.eventHandlers[name](data)
end
local function onInit()
    defaultOwner.engineHandlers.onInit();installTargetFilter()
end
local function onLoad()
    defaultOwner.engineHandlers.onLoad()
    for _,owner in pairs(owners)do owner.engineHandlers.onLoad()end
    owners={};reflectedSfp={};reflectedSfpOrder={}
    handledSfp={};handledSfpOrder={};handledOwnedElemental={};handledOwnedElementalOrder={}
end
local function onUpdate(dt)
    installTargetFilter()
    defaultOwner.engineHandlers.onUpdate(dt)
    for key,owner in pairs(owners)do
        owner.engineHandlers.onUpdate(dt)
        -- Retain broken/pending owners until their legitimate work completes,
        -- then release the whole closure. An inactive NPC is not polled forever.
        if owner.canRetire() then owner.engineHandlers.onLoad();owners[key]=nil end
    end
end
return {
    interfaceName='RequiemWard',interface=defaultOwner.interface,
    engineHandlers={onInit=onInit,onLoad=onLoad,onUpdate=onUpdate},
    eventHandlers={
        RequiemReflectChannelState=onState,
        MagExp_ProjectileCollision=function(data)dispatch('MagExp_ProjectileCollision',data)end,
        MagExp_OnMagicHit=function(data)dispatch('MagExp_OnMagicHit',data)end,
        RequiemTargetedProjectileWardCheck=function(data)dispatch('RequiemTargetedProjectileWardCheck',data)end,
        RequiemElementalStreamWardCheck=function(data)dispatch('RequiemElementalStreamWardCheck',data)end,
        RequiemIllusionControlWardCheck=function(data)dispatch('RequiemIllusionControlWardCheck',data)end,
    },
}
