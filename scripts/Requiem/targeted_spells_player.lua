---@omw-context player npc creature
-- Shared aimed direct-release executor. Capture aim at release, not preparation.
local core = require('openmw.core')
local self = require('openmw.self')
local _, camera = pcall(require,'openmw.camera')
local nearby = require('openmw.nearby')
local async = require('openmw.async')
local util = require('openmw.util')
local hasUI, ui = pcall(require,'openmw.ui')
local I = require('openmw.interfaces')
local profiles = require('scripts.Requiem.spell_cast_profiles')
local catalog = require('scripts.Requiem.spell_catalog')
local castingConfig = require('scripts.Requiem.balance_config').magicCasting
local cfg = castingConfig.targeted
local l10n = core.l10n('Requiem')
local pending, sequence, generation = {}, 0, 0
local ownedDelivery = require('scripts.Requiem.elemental_stream_player')
local elementalAim = require('scripts.Requiem.elemental_projectile_aim')
local restorationPerks=require('scripts.Requiem.restoration_perks')
local scrollRules=require('scripts.Requiem.channel_scroll_rules')
local knock=require('scripts.Requiem.knock')
local areaTargets=require('scripts.Requiem.area_targets')
local balance=require('scripts.Requiem.balance_config')
local messages = {
    TOO_STRONG = 'KnockTooStrong', KEY_ONLY = 'KnockKeyOnly',
    INVALID_TARGET = 'TargetedSpellInvalidTarget', UNLOCKED = 'KnockUnlocked', ERROR = 'TargetedSpellFailed',
    INVALID_CATEGORY='RestorationCureLivingOnly', OUT_OF_RANGE='RestorationCureOutOfRange',
    STRONGER_ACTIVE='RestorationHealingAuraStrongerActive',
}
local function finish(token, outcome)
    local request=pending[token]
    if not request then return end
    pending[token]=nil
    if request.actorPayment and outcome~='APPLIED' and outcome~='OPEN' and outcome~='SPENT' then
        I.RequiemNpcCasting.refundTargetedCost(request.actorPayment)
    end
    if request.costToken then
        local cost=I.RequiemMagicCostTransaction
        if cost then
            if outcome=='APPLIED' or outcome=='OPEN' or outcome=='SPENT' then
                if cost.commitDirectReservation then
                    cost.commitDirectReservation(request.costToken,request.spellId,'targeted-applied')
                end
            elseif cost.refundDirectReservation then
                cost.refundDirectReservation(request.costToken,'targeted-'..tostring(outcome or 'cancelled'))
            end
        end
    end
end

local function release(spellId, empowered, costToken, castSource, staffProfile, actorTarget, actorPayment)
    local profile = profiles.get(spellId)
    if profiles.releaseExecutor(profile) ~= 'targeted-direct' then
        if castSource ~= nil then return false end
        return
    end
    local visualProfile=profile
    if staffProfile and staffProfile.animation then
        visualProfile={type=profile.type,animationProfile=staffProfile.animation.profile,
            animationHand=staffProfile.animationHand}
    end
    local scrollSource, scrollOrigin, scrollDirection, scrollRay, ownedScroll, illusionControlPower
    if castSource ~= nil then
        local itemSource=type(castSource)=='table' and castSource.kind=='enchantedItem'
        local def = type(castSource)=='table' and (itemSource
            and require('scripts.Requiem.channel_item_profiles').byRecord(castSource.recordId)
            or castSource.kind=='scroll' and scrollRules.byRecord(castSource.recordId))
        local scrolls = I.RequiemChannelScrolls
        local illusionScroll = not itemSource and profile.targetEffect=='mental-control'
            and type(scrollRules.illusionDefinition)=='function'
            and scrollRules.illusionDefinition(spellId,castSource,
                profile.delivery=='projectile' and 'target' or 'touch')
        local daedraScroll=scrollRules.daedraDefinition(spellId,castSource)
            and profile.targetEffect=='native' and profile.delivery=='projectile'
        local projectileScroll = (spellId == 'requiem_alt_burden' or illusionScroll or daedraScroll)
            and profile.delivery == 'projectile'
        ownedScroll = def and def.school=='destruction' and def.destructionKind=='projectile'
            and profile.ownedProjectile==true
        local knockScroll = profile.targetEffect == 'knock' and profile.delivery ~= 'projectile'
            and knock.maxTier(spellId,false,castSource) ~= nil
        local restorationScroll = scrollRules.restorationDefinition(spellId,castSource,'touch')
            and profile.delivery == 'touch'
            and (profile.targetEffect == 'native-cure' or profile.targetEffect == 'healing-aura')
        if itemSource and (not knockScroll or not def or def.knockMaxTier==nil) then return false end
        if not (projectileScroll or knockScroll or ownedScroll or restorationScroll or illusionScroll) or not def or def.castType ~= 'release'
            or def.recordId ~= castSource.recordId or def.spellId ~= spellId
            or (castSource.kind ~= 'scroll' and not itemSource) or costToken ~= nil or not scrolls
            or type(scrolls.isActiveSource) ~= 'function'
            or type(scrolls.consumeRelease) ~= 'function'
            or type(core.sendGlobalEvent) ~= 'function'
            or not scrolls.isActiveSource(castSource) then return false end
        if illusionScroll then
            illusionControlPower=require('scripts.Requiem.illusion_control_rules').preview(
                self,spellId,false,function(id)
                    local perks=I.RequiemActorPerks or I.RequiemPerks
                    return perks and perks.isActive and perks.isActive(id)==true
                end,castSource)
            if not illusionControlPower then return false end
        end
        -- Capture the existing transport's aim before committing the copy.
        -- Direct Knock also waits for accepted ray scheduling before consuming;
        -- missing or throwing rendering APIs remain refundable preparation.
        if projectileScroll or ownedScroll then
            if ownedScroll and type(ownedDelivery.emitBolt)~='function' then return false end
            local ok, origin, direction = pcall(elementalAim.resolveBolt,false,visualProfile,false)
            if not ok or not origin or not direction then return false end
            scrollOrigin, scrollDirection = origin, direction
            -- Owned elemental transport commits its receipt only when the
            -- preflighted fixed-skill projectile is actually queued.
            if not ownedScroll and not scrolls.consumeRelease(castSource,spellId) then return false end
        else
            if type(nearby.asyncCastRenderingRay) ~= 'function'
                or type(async.callback) ~= 'function' then return false end
            local ok, from, to = pcall(function()
                local origin = camera.getPosition()
                local direction = camera.viewportToWorldVector(util.vector2(0.5,0.5)):normalize()
                return origin, origin + direction * cfg.range
            end)
            if not ok or not from or not to then return false end
            scrollRay = {from=from,to=to}
        end
        scrollSource = {kind=itemSource and'enchantedItem'or'scroll',token=castSource.token,recordId=def.recordId}
        empowered = false
    end
    empowered = empowered == true and profiles.empoweredDefinition(profile) ~= nil
    local function released()
        if I.RequiemSpellNoise then I.RequiemSpellNoise.emitCast(spellId,empowered) end
    end
    sequence = sequence + 1
    local token, epoch = sequence, generation
    pending[token] = {spellId=spellId,costToken=costToken,elapsed=0,
        fromScroll=scrollSource~=nil and scrollSource.kind=='scroll',
        fromItem=scrollSource~=nil and scrollSource.kind=='enchantedItem',fromStaff=staffProfile~=nil,actorCast=actorTarget~=nil}
    local restorationPower
    if restorationPerks.healingSpell(spellId) then
        restorationPower=restorationPerks.snapshot(self,function(id)
            local perks=I.RequiemActorPerks or I.RequiemPerks
            return perks and perks.isActive and perks.isActive(id)==true
        end,spellId,scrollSource)
        restorationPower.healingMultiplier=restorationPower.healingMultiplier
            *restorationPerks.empoweredMultiplier(empowered)
    end
    if profile.targetEffect=='mental-control' and not illusionControlPower then
        illusionControlPower=require('scripts.Requiem.illusion_control_rules').preview(self,spellId,empowered,function(id)
            local perks=I.RequiemActorPerks or I.RequiemPerks
            return perks and perks.isActive and perks.isActive(id)==true
        end,scrollSource)
        if not illusionControlPower then finish(token,'power-unavailable'); return end
    end
    if profile.impactArea==true then
        local def=balance.illusion.controls[spellId]
        local collision=nearby.COLLISION_TYPE or {}
        if profile.delivery~='projectile' or profile.targetEffect~='mental-control'
            or not def or def.impactArea~=true or not nearby.actors
            or type(nearby.castRay)~='function' or type(collision.World)~='number'
            or type(collision.Door)~='number' or type(collision.HeightMap)~='number' then
            finish(token,'area-unavailable');return
        end
    end
    local function dispatch(target, hitPosition, origin, direction)
        if generation ~= epoch or not pending[token] then return end
        local request=pending[token]
        if request.costToken or profile.projectileCommitOnLaunch then
            request.awaitingRelease=true
            request.empowered=empowered
        else
            released()
        end
        if actorTarget and profile.deferTargetCost then request.actorPayment=actorPayment end
        core.sendGlobalEvent('RequiemTargetedSpellCast', {
            actor = self.object, target = target, hitPosition = hitPosition, spellId = spellId, empowered = empowered, token = token,
            origin=origin, direction=direction,
            stability=(I.RequiemActorPerks or I.RequiemPerks) and (I.RequiemActorPerks or I.RequiemPerks).isActive and (I.RequiemActorPerks or I.RequiemPerks).isActive('requiem.alteration.stability') == true,
            restorationPower=restorationPower,
            illusionControlPower=illusionControlPower,
            castSource=scrollSource,staffKey=staffProfile and staffProfile.key,
        })
    end
    if profile.targetSelf then dispatch(self.object, self.position); return (actorTarget or staffProfile) and true end
    if profile.ownedNova then
        local launched=ownedDelivery.emitNova(spellId,token,empowered)
        if launched then released() else finish(token,'launch-failed') end
        return launched
    end
    if profile.ownedProjectile then
        -- The shared hand muzzle converges with the reticle/actor aim point.
        -- No second SFP or native damage spell follows.
        local origin,direction=scrollOrigin,scrollDirection
        if actorTarget then origin,direction=elementalAim.atTarget(actorTarget,visualProfile,empowered)
        elseif not ownedScroll then origin,direction=elementalAim.resolveBolt(false,visualProfile,empowered) end
        if not origin then finish(token,'launch-failed'); return end
        local launched=ownedDelivery.emitBolt(
            spellId,origin,direction,token,empowered,castSource,staffProfile and staffProfile.damageMultiplier,staffProfile)
        if launched then released() else finish(token,'launch-failed') end
        if actorTarget or ownedScroll or staffProfile then return launched==true end
        return
    end
    if profile.delivery=='projectile' then
        -- Every flying Target release shares the hand muzzle and reticle aim.
        -- Touch and Self retain their separate delivery/selection routes.
        local origin,direction=scrollOrigin,scrollDirection
        if actorTarget then
            origin,direction=elementalAim.atTarget(actorTarget,visualProfile,empowered)
            if not origin then finish(token,'aim-failed');return false end
        elseif not scrollSource then
            -- Missing view APIs or an obstructed launch remain a pre-dispatch
            -- failure, including legacy utilities, rather than a second cast.
            local ok
            ok,origin,direction=pcall(elementalAim.resolveBolt,profile.targetEffect=='surface-light',visualProfile,empowered)
            if not ok or not origin or not direction then
                finish(token,'aim-failed');return staffProfile and false
            end
        end
        dispatch(nil,nil,origin,direction)
        if actorTarget or scrollSource or staffProfile then return true end
        return
    end
    if actorTarget then
        local origin,_,point=elementalAim.atTarget(actorTarget)
        if not origin or (actorTarget.position-self.position):length()>castingConfig.touchRange then
            finish(token,'out-of-range');return false
        end
        local ray=nearby.castRay(origin,point,{ignore=self.object})
        if ray.hit and ray.hitObject~=actorTarget then finish(token,'obstructed');return false end
        dispatch(actorTarget,point)
        return true
    end
    if scrollRay then
        -- Normally the rendering callback is asynchronous. Buffer an immediate
        -- callback until the exact source has been consumed, too.
        local armed, immediateHit = false, nil
        local ok = pcall(function()
            nearby.asyncCastRenderingRay(async:callback(function(hit)
                if not armed then immediateHit={hit=hit}; return end
                dispatch(hit and hit.hitObject,hit and hit.hitPos)
            end),scrollRay.from,scrollRay.to,{ignore=self.object})
        end)
        if not ok then finish(token,'aim-failed'); return false end
        local scrolls = I.RequiemChannelScrolls
        local consumed,proof
        if scrolls then consumed,proof=scrolls.consumeRelease(castSource,spellId) end
        if not consumed then
            finish(token,'source-lost'); return false
        end
        if scrollSource.kind=='enchantedItem' then
            if type(proof)~='table' or proof.kind~='enchantedItem'
                or proof.token~=castSource.token or proof.recordId~=castSource.recordId then
                finish(token,'proof-unavailable');return false
            end
            scrollSource=proof
        end
        armed=true
        if immediateHit then
            local hit=immediateHit.hit
            dispatch(hit and hit.hitObject,hit and hit.hitPos)
        end
        return true
    end
    -- Async rendering ray is valid both from input callbacks and onUpdate release.
    local ok = pcall(function()
        local from = camera.getPosition()
        local direction = camera.viewportToWorldVector(util.vector2(0.5, 0.5)):normalize()
        nearby.asyncCastRenderingRay(async:callback(function(hit)
            dispatch(hit and hit.hitObject, hit and hit.hitPos)
        end), from, from + direction * cfg.range, { ignore = self.object })
    end)
    if not ok then
        if staffProfile then finish(token,'aim-failed');return false end
        dispatch(nil)
    end
    if staffProfile then return true end
end

-- Called only after staff_test_player receives GLOBAL charge payment. Reuse the
-- projectile owner/sequence; inventory ItemData is read-only in PLAYER context.
local function releaseStaffTest(weapon, recordId)
    local test=balance.staffTest
    local types=require('openmw.types')
    if not test.enabled or not weapon or not weapon:isValid() or weapon.recordId~=recordId
        or types.Actor.getEquipment(self,types.Actor.EQUIPMENT_SLOT.CarriedRight)~=weapon
        or types.Actor.getStance(self)~=types.Actor.STANCE.Weapon then return false end
    local staff=require('scripts.Requiem.staff_profiles').forItem(weapon)
    if not staff or staff.kind~='release' then return false end
    local spells={staff.spellId}
    for _,id in ipairs(staff.extraSpellIds or {}) do spells[#spells+1]=id end
    -- One charge receipt owns the combined activation. A queued component is
    -- spent even if a later component fails; never refund a launched payload.
    local launched=false
    for _,id in ipairs(spells) do
        local ok,accepted=pcall(release,id,false,nil,nil,staff)
        launched=launched or (ok and accepted==true)
    end
    return launched
end

local function areaQuery(data)
    if type(data)~='table' then return end
    local request=pending[data.token]
    local profile=request and profiles.get(request.spellId)
    local def=request and balance.illusion.controls[request.spellId]
    if not request or request.spellId~=data.spellId or request.fromScroll or request.fromItem
        or not profile or profile.delivery~='projectile' or profile.impactArea~=true
        or profile.targetEffect~='mental-control' or not def or def.impactArea~=true
        or data.queryId==nil or request.areaQueryId~=nil then return end
    request.areaQueryId=data.queryId
    local radius=def.radiusFeet*balance.detectLife.unitsPerFoot
    local ok,targets=pcall(function()
        assert(areaTargets.finitePoint(data.center) and data.radius==radius,'Invalid impact query')
        local collision=nearby.COLLISION_TYPE
        return areaTargets.collect({caster=self.object,center=data.center,radius=radius,
            actors=nearby.actors,castRay=nearby.castRay,
            collisionType=collision.World+collision.Door+collision.HeightMap,
            endpointTolerance=balance.destructionAdept.occlusionEndTolerance,
            eligible=function(actor)
                return require('scripts.Requiem.illusion_control_rules').eligible(actor,self.object,def)
            end})
    end)
    core.sendGlobalEvent('RequiemTargetedAreaTargets',{queryId=data.queryId,actor=self.object,
        spellId=request.spellId,targets=ok and targets or {},failed=not ok})
end

local function result(data)
    local request = pending[data.token]
    if not request then return end
    local spellId=request.spellId
    local profile=profiles.get(spellId)
    if request.awaitingRelease and (data.result=='PROJECTILE_LAUNCHED' or data.result=='APPLIED'
        or data.result=='OPEN' or data.result=='SPENT') then
        request.awaitingRelease=nil
        if I.RequiemSpellNoise then I.RequiemSpellNoise.emitCast(spellId,request.empowered) end
    end
    if data.result=='PROJECTILE_LAUNCHED' then
        if not profile or profile.delivery~='projectile' or profile.projectileCommitOnLaunch~=true
            or request.launched then return end
        if request.costToken then
            local cost=I.RequiemMagicCostTransaction
            if cost and cost.commitDirectReservation then
                cost.commitDirectReservation(request.costToken,spellId,'targeted-projectile-launched')
            end
            request.costToken=nil
        end
        request.actorPayment=nil -- a flying mental spell stays paid on miss
        request.launched=true;request.elapsed=0
        return -- Keep spell and paid-scroll feedback alive for the full flight.
    end
    finish(data.token,data.result) -- duplicate replies must never grant extra XP
    if request.actorCast then return end
    local message = messages[data.result]
    if data.result=='INVALID_TARGET' and profile and profile.invalidTargetMessage then message=profile.invalidTargetMessage end
    if data.result=='INVALID_CATEGORY' and profile and profile.invalidCategoryMessage then message=profile.invalidCategoryMessage end
    if data.result=='OUT_OF_RANGE' and profile and profile.outOfRangeMessage then message=profile.outOfRangeMessage end
    if data.result=='SPENT' and profile and profile.resultReasonMessages then
        message=profile.resultReasonMessages[data.reason]
    end
    if data.result=='PROJECTILE_UNAVAILABLE' then message='TargetedSpellProjectileUnavailable' end
    if hasUI and message then ui.showMessage(l10n(message)) end
    if not request.fromScroll and not request.fromItem and not request.fromStaff and not (profile and profile.effectTimeXp)
        and (data.result == 'OPEN' or data.result == 'APPLIED') and I.SkillProgression then
        local spell = catalog.get(spellId)
        I.SkillProgression.skillUsed(spell.school, {
            useType = I.SkillProgression.SKILL_USE_TYPES.Spellcast_Success,
        })
    end
end

local function reset()
    for token in pairs(pending) do finish(token,'reset') end
    pending = {}
    generation = generation + 1
    ownedDelivery.reset()
    -- Keep sequence monotonic across loads so an old reply cannot match a new cast.
end
local function update(dt)
    ownedDelivery.update(dt)
    if core.isWorldPaused and core.isWorldPaused() then return end
    for token,request in pairs(pending) do
        if request.actorCast or request.costToken or request.fromScroll or request.fromItem or request.fromStaff or request.launched then
            request.elapsed=request.elapsed+math.max(0,tonumber(dt) or 0)
            local timeout=cfg.resultTimeout
            if request.launched then
                local flight=castingConfig.projectiles
                timeout=math.max(timeout,flight.maxLifetime+flight.completionGrace+cfg.nativeApplicationTimeout)
            end
            if request.elapsed>=timeout then finish(token,'timeout') end
        end
    end
end
return {
    interfaceName = 'RequiemTargetedSpells', interface = { release = release, releaseAt=function(spellId,target,empowered,paidCost)
        if not target or not target:isValid() then return false end
        return release(spellId,empowered,nil,nil,nil,target,paidCost)==true
    end, releaseStaffTest = releaseStaffTest },
    eventHandlers = { RequiemTargetedSpellResult = result,RequiemTargetedAreaQuery=areaQuery },
    engineHandlers = { onLoad = function(saved)
        if I.RequiemNpcCasting then pending={} end -- restored stats belong to the loaded game
        reset()
        if saved and saved.actorRefund and I.RequiemNpcCasting then I.RequiemNpcCasting.refundTargetedCost(saved.actorRefund) end
        sequence=math.max(sequence,tonumber(saved and saved.sequence) or 0)
    end,onSave=function()
        local refund=0
        for _,request in pairs(pending) do refund=refund+(request.actorPayment or 0) end
        return {sequence=sequence,actorRefund=refund>0 and refund or nil}
    end,onInactive=I.RequiemNpcCasting and reset or nil,onInit = reset, onUpdate=update },
}
