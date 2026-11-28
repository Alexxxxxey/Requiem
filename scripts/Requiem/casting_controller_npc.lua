---@omw-context npc creature
-- Morrowind Requiem v0.96z81gs NPC MAGIC CONTROLLER
--
-- NPCs use the same declarative Requiem spell profiles/cost authority and the
-- same direct gameplay executors as the player.  The only actor-specific part
-- is *who requests the cast*: player input for the player, Combat Brain / NPC
-- AI for an NPC.
--
-- Explicit cast requests use the caller's target. Spell selection belongs to the caller.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local animation = require('openmw.animation')
local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')

local balance = require('scripts.Requiem.balance_config')
local profiles = require('scripts.Requiem.spell_cast_profiles')
local costRules = require('scripts.Requiem.magic_cost_rules')
local catalog = require('scripts.Requiem.spell_catalog')
local castVfx = require('scripts.Requiem.casting_vfx')
local castingStatus = require('scripts.Requiem.casting_status_rules')

local Actor = types.Actor
local cfg = ((balance.magicCasting or {}).npc or {})
local castCfg = balance.magicCasting or {}
local conjCfg = ((balance.magic or {}).conjuration or {})
local conjPerkCfg = ((balance.perks or {}).conjuration or {})
local TAG = '[Requiem:NpcCasting]'

local state = nil
local cooldown = 0.0
local sequence = 0

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0.0 end
    return v
end

local function lower(v) return string.lower(tostring(v or '')) end

local function clamp(v, lo, hi)
    v = number(v, lo)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function valid(obj)
    if not obj then return false end
    local ok, result = pcall(obj.isValid, obj)
    return ok and result == true
end

local function log(message)
    if cfg.debugLogging ~= false then if requiemDebugEnabled() then print(TAG .. ' ' .. tostring(message)) end end
end

local castAnimation=require('scripts.Requiem.cast_animation')
local preparedTimeline=castAnimation.new(function(msg) log('[Requiem:CastingAnimation] '..msg) end)

local function actorPerks()
    return I.RequiemActorPerks or I.RequiemPerks
end

local function perkActive(id)
    id = tostring(id or '')
    if id == '' then return false end
    local perks = actorPerks()
    if not perks or type(perks.isActive) ~= 'function' then return false end
    local ok, result = pcall(perks.isActive, id)
    return ok and result == true
end

local function magickaStat()
    local ok, stat = pcall(Actor.stats.dynamic.magicka, self)
    if not ok then return nil end
    return stat
end

local function currentMagicka()
    local stat = magickaStat()
    return math.max(0.0, number(stat and stat.current, 0.0))
end

local function maxMagicka()
    local stat = magickaStat()
    if not stat then return 0.0 end
    return math.max(0.0, number(stat.base, 0.0) + number(stat.modifier, 0.0))
end

local function setCurrentMagicka(value)
    local stat = magickaStat()
    if not stat then return false end
    local ok = pcall(function() stat.current = math.max(0.0, number(value, 0.0)) end)
    return ok
end

local function reserveMagicka(cost)
    cost = math.max(0.0, number(cost, 0.0))
    local current = currentMagicka()
    if current + 0.0001 < cost then return false, current end
    if not setCurrentMagicka(current - cost) then return false, current end
    return true, current
end

local function refundMagicka(amount)
    amount = math.max(0.0, number(amount, 0.0))
    if amount <= 0.0 then return true end
    local current = currentMagicka()
    local maximum = maxMagicka()
    local target = current + amount
    if maximum > 0.0 then target = math.min(maximum, target) end
    return setCurrentMagicka(target)
end

local function spellSchool(spellId)
    local meta = catalog.get(spellId)
    if meta and meta.school then return lower(meta.school) end
    local spell = core.magic.spells.records[tostring(spellId or '')]
    if not spell or not spell.effects then return '' end
    for _, entry in ipairs(spell.effects) do
        local effectId = entry and (entry.id or entry.effectId)
        local effect = effectId and core.magic.effects.records[effectId] or nil
        if effect and effect.school then
            local school = effect.school
            if type(school) == 'table' and school.id then school = school.id end
            return lower(school)
        end
    end
    return ''
end

local function stopWindupSound(reason)
    if not state or not state.windupSoundId then return false end
    local soundId = state.windupSoundId
    local ok = false
    if core.sound and type(core.sound.stopSound3d) == 'function' then
        ok = pcall(core.sound.stopSound3d, soundId, self)
    end
    log(string.format('PREP SOUND STOP | spell=%s | sound=%s | reason=%s | ok=%s',
        tostring(state.spellId), tostring(soundId), tostring(reason or 'unknown'), tostring(ok)))
    state.windupSoundId = nil
    return ok
end

local function startWindupSound(spellId, source, prepareTime)
    local audio = castCfg.preparedWindupAudio or {}
    if audio.enabled == false or number(prepareTime, 0.0) <= 0.0 then return false end
    if not core.sound or type(core.sound.playSound3d) ~= 'function' then return false end
    local school = spellSchool(spellId)
    local soundId = tostring(((audio.soundBySchool or {})[school]) or audio.fallbackSoundId or '')
    if soundId == '' then return false end
    local ok, err = pcall(core.sound.playSound3d, soundId, self, {
        volume = math.max(0.0, number(audio.volume, 0.55)),
        pitch = math.max(0.01, number(audio.pitch, 1.0)),
        loop = true,
    })
    if ok and state then state.windupSoundId = soundId end
    log(string.format('PREP SOUND START | spell=%s | source=%s | sound=%s | prepare=%.3f | ok=%s%s',
        tostring(spellId), tostring(source), soundId, number(prepareTime, 0.0), tostring(ok),
        ok and '' or (' | error=' .. tostring(err))))
    return ok
end

local function playReleaseSound(spellId)
    castVfx.release(spellId)
    local audio = castCfg.preparedReleaseAudio or {}
    if audio.enabled == false or not core.sound or type(core.sound.playSound3d) ~= 'function' then return false end
    local school = spellSchool(spellId)
    local soundId = tostring(((audio.soundBySchool or {})[school]) or audio.fallbackSoundId or '')
    if soundId == '' then return false end
    local ok, err = pcall(core.sound.playSound3d, soundId, self, {
        volume = math.max(0.0, number(audio.volume, 1.0)),
        pitch = math.max(0.01, number(audio.pitch, 1.0)),
        loop = false,
    })
    log(string.format('RELEASE SOUND | spell=%s | sound=%s | ok=%s%s', tostring(spellId), soundId,
        tostring(ok), ok and '' or (' | error=' .. tostring(err))))
    return ok
end

local function upperBodyPriorities()
    return {
        [animation.BONE_GROUP.RightArm] = animation.PRIORITY.Block,
        [animation.BONE_GROUP.LeftArm] = animation.PRIORITY.Block,
        [animation.BONE_GROUP.Torso] = animation.PRIORITY.Block,
    }
end

local function animationOptions(startKey, stopKey, speed, autoDisable)
    return {
        startKey = startKey,
        stopKey = stopKey,
        startkey = startKey,
        stopkey = stopKey,
        speed = math.max(0.05, number(speed, 1.0)),
        loops = 0,
        forceLoop = false,
        autoDisable = autoDisable == true,
        blendMask = state and state.route and state.route.leftArmOnly and animation.BLEND_MASK.LeftArm
            or state and state.route and state.route.rightArmOnly and animation.BLEND_MASK.RightArm or animation.BLEND_MASK.UpperBody,
        priority = state and state.route and state.route.leftArmOnly and {[animation.BONE_GROUP.LeftArm]=animation.PRIORITY.Block}
            or state and state.route and state.route.rightArmOnly and {[animation.BONE_GROUP.RightArm]=animation.PRIORITY.Block} or upperBodyPriorities(),
    }
end

local function hasAnimationGroup(group)
    local ok, result = pcall(animation.hasGroup, self, group)
    return ok and result == true
end

local function resolveAnimation()
    local route=castAnimation.resolve(state.profile,'quick')
    state.route=route
    if hasAnimationGroup(route.group) then
        return route.group,{start=route.startKey,release=route.readyKey,stop=route.stopKey}
    end
    return nil,nil
end

local function startWindupAnimation(prepareTime)
    if not state then return false end
    local controller = I.AnimationController
    if not controller or type(controller.playBlendedAnimation) ~= 'function' then
        log('ANIMATION UNAVAILABLE | gameplay timer remains authoritative')
        return false
    end
    if state.mode ~= 'quick' then
        state.continuousAnimation = true
        return preparedTimeline.start(castAnimation.resolve(state.profile,
            state.empowered and 'preparedEmpowered' or 'preparedNormal'),prepareTime,state.spellId)
    end
    local group, keys = resolveAnimation()
    if not group then
        log('ANIMATION GROUP MISSING | gameplay timer remains authoritative')
        return false
    end
    local natural = animation.getTextKeyTime(self,group..': '..keys.release)-animation.getTextKeyTime(self,group..': '..keys.start)
    local speed = prepareTime > 0.0 and clamp(natural / prepareTime, 0.05, 3.0) or 1.0
    pcall(animation.cancel, self, group)
    local ok, err = pcall(controller.playBlendedAnimation, group,
        animationOptions(keys.start, keys.release, speed, false))
    if ok then
        state.animationGroup = group
        state.animationKeys = keys
        state.animationWindupSpeed = speed
    end
    log(string.format('ANIMATION START | spell=%s | group=%s | prepare=%.3f | speed=x%.3f | ok=%s%s',
        tostring(state.spellId), tostring(group), number(prepareTime, 0.0), speed, tostring(ok),
        ok and '' or (' | error=' .. tostring(err))))
    return ok
end

local function releaseAnimation()
    if not state or not state.animationGroup or not state.animationKeys then return false end
    local controller = I.AnimationController
    if not controller or type(controller.playBlendedAnimation) ~= 'function' then return false end
    local group, keys = state.animationGroup, state.animationKeys
    pcall(animation.cancel, self, group)
    local speed = 1.0
    local ok, err = pcall(controller.playBlendedAnimation, group,
        animationOptions(keys.release, keys.stop, speed, true))
    log(string.format('ANIMATION RELEASE | spell=%s | group=%s | ok=%s%s', tostring(state.spellId), group,
        tostring(ok), ok and '' or (' | error=' .. tostring(err))))
    return ok
end

local function cancelAnimation()
    preparedTimeline.cancel()
    if state and state.animationGroup then pcall(animation.cancel, self, state.animationGroup) end
end

local function combatTarget()
    local ai = I.AI
    if ai and type(ai.getActiveTarget) == 'function' then
        local ok, target = pcall(ai.getActiveTarget, 'Combat')
        if ok and valid(target) then return target end
    end
    return nil
end

local function resolveTarget(data)
    if type(data) == 'table' and valid(data.target) then return data.target end
    return combatTarget()
end

local function summonPlacement(target)
    local p = self.position
    local distance = math.max(40.0, number(cfg.summonSpawnDistance, 260.0))
    local x, y, z = p.x, p.y, p.z
    if valid(target) and target.position then
        local tp = target.position
        local dx, dy = tp.x - p.x, tp.y - p.y
        local len = math.sqrt(dx * dx + dy * dy)
        if len > 0.001 then
            local step = math.min(distance, math.max(60.0, len * 0.65))
            x = p.x + dx / len * step
            y = p.y + dy / len * step
            z = p.z + (tp.z - p.z) * math.min(1.0, step / math.max(len, 0.001))
        end
    else
        -- Stable fallback.  Precise facing is cosmetic here; global spawn still
        -- snaps to ground and the summon immediately follows its NPC owner.
        y = y + distance
    end

    local baseRange = math.max(1.0, number(((conjCfg.placement or {}).baseRange), 450.0))
    local extended = perkActive('requiem.conjuration.extended_binding')
    local rangeMult = extended and math.max(1.0, number((conjPerkCfg.extendedBinding or {}).summonRangeMultiplier, 5.0)) or 1.0
    return x, y, z, baseRange * rangeMult, extended
end

local function chooseMode(profile, requested)
    requested = lower(requested)
    if requested == '' then requested = 'auto' end
    local empoweredDef = profiles.empoweredDefinition(profile)
    local empoweredAllowed = false
    if empoweredDef then
        local requiredPerk = tostring(empoweredDef.requiredPerk or '')
        empoweredAllowed = requiredPerk == '' or perkActive(requiredPerk)
    end

    if requested == 'empowered' then
        if not empoweredDef then return nil, false, 'spell-has-no-empowered-profile' end
        if not empoweredAllowed then return nil, false, 'missing-empowered-perk' end
        return 'empowered', true
    end
    if requested == 'quick' then
        if not profiles.quickCastEnabled(profile) then return nil, false, 'quick-cast-disabled' end
        return 'quick', false
    end
    if requested == 'ready' then return 'ready', false end
    if requested ~= 'auto' then return nil, false, 'unknown-mode' end

    if empoweredDef and empoweredAllowed then
        -- Actual affordability is checked by requestCast; this branch only
        -- expresses preference.  If empowered later proves too expensive we
        -- fall back there to quick/ready.
        local current, maximum = currentMagicka(), maxMagicka()
        local fraction = maximum > 0.0 and current / maximum or 0.0
        if fraction >= clamp(cfg.empoweredMagickaFraction, 0.0, 1.0) then
            return 'empowered', true
        end
    end
    if profiles.quickCastEnabled(profile) then return 'quick', false end
    return 'ready', false
end

local function executeDirect(spellId, executor, castState)
    if executor=='targeted-direct' then
        local api=I.RequiemTargetedSpells
        local target=castState.target
        if castState.profile.targetSelf or castState.profile.ownedNova then target=self.object end
        return api and api.releaseAt(spellId,target,castState.empowered,castState.reservedCost)==true,'targeted'
    end
    if executor=='self-buff-direct' and castState.profile.releaseInterface=='RequiemElementalCloak' then
        local api=I.RequiemElementalCloak
        return api and api.cast(spellId,castState.empowered),'cloak'
    end
    if executor=='self-buff-direct' and castState.profile.managedSelfBuff then
        local api=I[castState.profile.releaseInterface]
        if not api or type(api.applied)~='function' or type(api.canRelease)~='function' then
            return false,'maintained-interface-unavailable'
        end
        local okCan,can=pcall(api.canRelease,spellId)
        if not okCan or can~=true then return false,'maintained-release-rejected' end
        local ok,applied=pcall(api.applied,spellId,castState.empowered==true,nil)
        return ok and applied==true,ok and 'maintained' or tostring(applied)
    end
    if executor == 'conjuration-direct' then
        local conj = I.RequiemConjuration
        if not conj or type(conj.castDirect) ~= 'function' then return false, 'conjuration-interface-unavailable' end
        if type(conj.canDirectCast) == 'function' then
            local okCan, can = pcall(conj.canDirectCast, spellId)
            if not okCan or can ~= true then return false, 'conjuration-direct-rejected' end
        end
        local x, y, z, range, extended = summonPlacement(castState.target)
        local ok, success, instanceId = pcall(conj.castDirect, spellId, {
            source = 'npc-' .. tostring(castState.mode),
            empowered = castState.empowered == true,
            durationMultiplier = castState.durationMultiplier,
            spawnX = x,
            spawnY = y,
            spawnZ = z,
            spawnRange = range,
            extendedBinding = extended,
        })
        if not ok then return false, tostring(success) end
        if success ~= true then return false, 'executor-returned-false' end
        return true, instanceId
    end
    return false, 'unsupported-release-executor:' .. tostring(executor)
end

local function clearState(reason, refund)
    if not state then return end
    local old = state
    if old.phase=='channeling' and I.RequiemDetectChannel then
        I.RequiemDetectChannel.setExternalActive(false,reason,old.channelProvider)
    end
    stopWindupSound(reason)
    castVfx.stop(reason or 'clear-state')
    cancelAnimation()
    if refund == true and old.reservedCost and old.reservedCost > 0.0 then
        local ok = refundMagicka(old.reservedCost)
        log(string.format('NPC CAST REFUND | spell=%s | amount=%.2f | reason=%s | ok=%s',
            tostring(old.spellId), old.reservedCost, tostring(reason), tostring(ok)))
    end
    state = nil
end

local function releaseCurrent()
    if not state then return false end
    if castingStatus.blocksSpell(self) then clearState('silenced',true);return false end
    local s = state
    if not profiles.hasRequiredHands(s.profile,self) then clearState('hands-occupied',true);return false end
    stopWindupSound('release')
    if not s.continuousAnimation then releaseAnimation() end
    playReleaseSound(s.spellId)

    if s.channelProvider then
        local api=I.RequiemDetectChannel
        if api and api.setExternalActive(true,'actor-cast',s.channelProvider,{target=s.target,empowered=s.empowered}) then
            s.phase='channeling'
            if s.continuousAnimation and s.profile.masterRitual and s.profile.animationHand=='both'
                and not preparedTimeline.adoptChannelHold() then clearState('channel-pose-unavailable',false);return false end
            return true
        end
        clearState('channel-unavailable',false)
        return false
    end
    local dispatched,ok,detail=pcall(executeDirect,s.spellId,s.executor,s)
    if not dispatched then detail,ok=ok,false end
    castVfx.stop(ok and 'release' or 'release-failed')
    if not ok then
        local reserved = s.reservedCost
        local spellId = s.spellId
        state = nil
        if reserved and reserved > 0.0 then refundMagicka(reserved) end
        log(string.format('NPC CAST FAILED | actor=%s | spell=%s | executor=%s | refund=%.2f | reason=%s',
            tostring(self.id), tostring(spellId), tostring(s.executor), number(reserved, 0.0), tostring(detail)))
        cooldown = math.max(0.0, number(cfg.minimumRecastDelaySeconds, 0.25))
        return false
    end

    log(string.format(
        'NPC CAST RELEASE | actor=%s | spell=%s | mode=%s | empowered=%s | prepare=%.3f | readyHold=%.3f | cost=%.2f | executor=%s | result=%s',
        tostring(self.id), tostring(s.spellId), tostring(s.mode), tostring(s.empowered), s.prepareTime,
        s.readyHoldSeconds, s.reservedCost, tostring(s.executor), tostring(detail)
    ))
    state = nil
    cooldown = math.max(0.0, number(cfg.minimumRecastDelaySeconds, 0.25))
    return true
end

local function requestCast(spellId, target, options)
    options = type(options) == 'table' and options or {}
    spellId = tostring(spellId or options.spellId or '')
    if cfg.enabled == false then return false, 'npc-magic-disabled' end
    if castingStatus.blocksSpell(self) then return false,'silenced' end
    local control=I.RequiemIllusionControl
    if control and control.isControlled and control.isControlled() then return false,'illusion-control' end
    local elemental=I.RequiemElementalControl
    if elemental and ((elemental.isFrozen and elemental.isFrozen())
        or (elemental.isShocked and elemental.isShocked())) then
        return false, 'elemental-control'
    end
    if spellId == '' then return false, 'missing-spell' end
    if state then return false, 'busy' end
    if cooldown > 0.0 then return false, 'cooldown' end

    local profile = profiles.get(spellId)
    if not profile then
        return false, 'missing-requiem-cast-profile'
    end
    if not profiles.hasRequiredHands(profile,self) then return false,'hands-occupied' end
    local channel=profile.type=='channel' and profile.channelInterface=='RequiemDetectChannel'
    local executor = channel and 'channel' or profiles.releaseExecutor(profile)
    if not executor then return false, 'missing-release-executor' end

    local mode, empowered, modeErr = chooseMode(profile, options.mode)
    if not mode then
        log(string.format('NPC CAST BLOCKED | actor=%s | spell=%s | requested=%s | reason=%s',
            tostring(self.id), spellId, tostring(options.mode or 'auto'), tostring(modeErr)))
        return false, modeErr
    end

    local empoweredDef = empowered and profiles.empoweredDefinition(profile) or nil
    local magickaMultiplier = empoweredDef and math.max(0.0, number(empoweredDef.magickaMultiplier, 1.0)) or 1.0
    local durationMultiplier = empoweredDef and math.max(0.0, number(empoweredDef.durationMultiplier, 1.0)) or 1.0
    local breakdown = not channel and costRules.getCostBreakdown(spellId)
    if not channel and not breakdown then return false, 'missing-cost-breakdown' end
    local baseCost=breakdown and math.max(0,number(breakdown.finalCost)) or 0
    local finalCost=baseCost*magickaMultiplier

    -- Auto prefers Empowered only when both the configured reserve fraction and
    -- actual affordability permit it.  Otherwise it falls back rather than
    -- failing the cast request outright.
    if lower(options.mode) == 'auto' or tostring(options.mode or '') == '' then
        if empowered and currentMagicka() + 0.0001 < finalCost then
            empowered = false
            empoweredDef = nil
            magickaMultiplier = 1.0
            durationMultiplier = 1.0
            mode = profiles.quickCastEnabled(profile) and 'quick' or 'ready'
            finalCost=baseCost
        end
    end

    local okReserve, before = reserveMagicka(finalCost)
    if not okReserve then
        log(string.format('NPC CAST BLOCKED | actor=%s | spell=%s | mode=%s | cost=%.2f | magicka=%.2f | reason=insufficient-magicka',
            tostring(self.id), spellId, tostring(mode), finalCost, number(before, 0.0)))
        return false, 'insufficient-magicka'
    end

    sequence = sequence + 1
    local prepareTime = math.max(0.0, profiles.prepareTime(profile, empowered))
        * castingStatus.castTimeMultiplier(self)
    local hold = mode ~= 'quick' and math.max(0.0, number(options.readyHoldSeconds or options.holdSeconds, 0.0)) or 0.0
    state = {
        token = sequence,
        spellId = spellId,
        profile = profile,
        executor = executor,
        mode = mode,
        empowered = empowered == true,
        prepareTime = prepareTime,
        readyHoldSeconds = hold,
        durationMultiplier = durationMultiplier,
        magickaMultiplier = magickaMultiplier,
        reservedCost = finalCost,
        elapsed = 0.0,
        phase = 'preparing',
        channelProvider=channel and (profile.channelProvider or spellId),
        target = valid(target) and target or resolveTarget(options),
        source = tostring(options.source or 'npc-ai'),
        windupSoundId = nil,
    }

    if mode ~= 'quick' or channel then
        Actor.setStance(self,Actor.STANCE.Spell)
        if self.controls then self.controls.use=self.ATTACK_TYPE.NoAttack end
    end
    local vfxOk, vfx = castVfx.start(spellId,state.empowered and 'preparedEmpowered' or 'quick',
        {preparing=true,profile=profile})
    log(string.format('CAST VFX START | spell=%s | effect=%s | particle=%s | castStatic=%s | handModel=%s | castModel=%s | left=%s | right=%s | cast=%s | ok=%s',
        spellId, tostring(vfx and vfx.effectId or 'none'), tostring(vfx and vfx.particle or ''),
        tostring(vfx and vfx.castStatic or ''), tostring(vfx and vfx.handModel or ''),
        tostring(vfx and vfx.castModel or ''), tostring(vfx and vfx.left or false),
        tostring(vfx and vfx.right or false), tostring(vfx and vfx.cast or false), tostring(vfxOk)))
    startWindupSound(spellId, state.source, prepareTime)
    if not startWindupAnimation(prepareTime) and state.continuousAnimation then
        if self.type~=types.Creature then
            clearState('animation-unavailable',true);return false,'animation-unavailable'
        end
        preparedTimeline.cancel()
        state.continuousAnimation=false
    end
    log(string.format(
        'NPC CAST START | actor=%s | record=%s | spell=%s | mode=%s | empowered=%s | prepare=%.3f | readyHold=%.3f | cost=%.2f | magickaBefore=%.2f | magickaAfter=%.2f | executor=%s | source=%s',
        tostring(self.id), tostring(self.recordId), spellId, mode, tostring(empowered), prepareTime, hold,
        finalCost, number(before, 0.0), currentMagicka(), tostring(executor), tostring(state.source)
    ))

    if prepareTime <= 0.0001 and hold <= 0.0001 then return releaseCurrent() end
    return true, state.token
end

local function cancelCast(reason)
    if not state then return false end
    clearState(reason or 'cancelled', true)
    cooldown = math.max(0.0, number(cfg.minimumRecastDelaySeconds, 0.25))
    return true
end

local function onUpdate(dt)
    dt = math.max(0.0, number(dt, 0.0))
    cooldown = math.max(0.0, cooldown - dt)
    if core.isWorldPaused() then return end
    if not state then preparedTimeline.update(dt);return end
    if not profiles.hasRequiredHands(state.profile,self) then cancelCast('hands-occupied');return end
    if castingStatus.blocksSpell(self) then
        cancelCast('silenced')
        return
    end
    local control=I.RequiemIllusionControl
    if control and control.isControlled and control.isControlled() then
        if state then cancelCast('illusion-control') end
        return
    end
    preparedTimeline.update(dt)
    if not state then return end
    local health = Actor.stats.dynamic.health(self)
    if health and number(health.current, 1.0) <= 0.0 then
        cancelCast('caster-dead')
        return
    end

    if state.phase=='channeling' then
        local api=I.RequiemDetectChannel
        if not api or not api.isActive() or (state.target and not valid(state.target)) then
            cancelCast('channel-ended')
        elseif state.profile.channel and state.profile.channel.lockMovement then
            self.controls.movement=0;self.controls.sideMovement=0
        end
        return
    end
    if state.profile.ritualLockMovementDuringPreparation then
        self.controls.movement=0;self.controls.sideMovement=0
    end
    if state.continuousAnimation then
        if self.controls then self.controls.use=self.ATTACK_TYPE.NoAttack end
        if preparedTimeline.phase()=='none' then cancelCast('animation-lost');return end
        if state.phase=='releasing' then
            if preparedTimeline.phase()=='recovery' then releaseCurrent() end
            return
        end
    end

    state.elapsed = state.elapsed + dt
    if state.phase == 'preparing' and state.elapsed + 0.0001 >= state.prepareTime
        and (not state.continuousAnimation or preparedTimeline.phase()=='hold') then
        if state.readyHoldSeconds > 0.0001 then
            state.phase = 'ready'
            state.elapsed = 0.0
            stopWindupSound('ready')
            log(string.format('NPC CAST READY | actor=%s | spell=%s | hold=%.3f',
                tostring(self.id), tostring(state.spellId), state.readyHoldSeconds))
        else
            if state.continuousAnimation then
                stopWindupSound('release');preparedTimeline.resume();state.phase='releasing'
            else releaseCurrent() end
        end
    elseif state.phase == 'ready' and state.elapsed + 0.0001 >= state.readyHoldSeconds then
        if state.continuousAnimation then
            preparedTimeline.resume();state.phase='releasing'
        else releaseCurrent() end
    end
end

local function onInit()
    state = nil
    cooldown = 0.0
    sequence = 0
    log(string.format('v0.96z81gq armed | actor=%s | record=%s | sharedProfiles=true | sharedCosts=true',
        tostring(self.id), tostring(self.recordId)))
end

local function onLoad(saved)
    clearState('load',false)
    if saved and saved.reservedCost then refundMagicka(saved.reservedCost) end
    preparedTimeline.cancel()
    -- In-progress preparation is deliberately not serialized in this first
    -- actor-symmetric pass; a save/load simply cancels the transient cast.
    state = nil
    cooldown = 0.0
end

return {
    interfaceName = 'RequiemNpcCasting',
    interface = {
        version = 1,
        requestCast = requestCast,
        cancelCast = cancelCast,
        refundTargetedCost=refundMagicka,
        isCasting = function() return state ~= nil end,
        getState = function()
            if not state then return nil end
            return {
                spellId = state.spellId,
                mode = state.mode,
                empowered = state.empowered,
                phase = state.phase,
                prepareTime = state.prepareTime,
                readyHoldSeconds = state.readyHoldSeconds,
                elapsed = state.elapsed,
                reservedCost = state.reservedCost,
                source = state.source,
            }
        end,
    },
    engineHandlers = {
        onInit = onInit,
        onLoad = onLoad,
        onSave = function() return state and {reservedCost=state.reservedCost} end,
        onInactive = function() clearState('inactive',true);preparedTimeline.cancel() end,
        onUpdate = function(dt) onUpdate(dt);castVfx.update(dt) end,
    },
    eventHandlers = {
        RequiemNpcMagicCastRequest = function(data)
            data = type(data) == 'table' and data or {}
            requestCast(data.spellId, data.target, data)
        end,
        RequiemNpcMagicCastCancel = function(data)
            cancelCast(type(data) == 'table' and data.reason or 'event-cancel')
        end,
    },
}
