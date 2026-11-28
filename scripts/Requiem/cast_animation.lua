-- Shared visual policy and continuous prepared timeline for player/NPC.
-- Mechanical range is deliberately not consulted. No gameplay effects here.
local animation=require('openmw.animation')
local self=require('openmw.self')
local I=require('openmw.interfaces')
local cfg=require('scripts.Requiem.balance_config').magicCasting.channelAnimation
local M={}
-- Equipment selects the hand; a spell profile selects its gesture family.
local handPolicy=require('scripts.Requiem.casting_hands')
function M.hands(mode,profile) return handPolicy.resolve(self,mode,profile) end

function M.resolve(profile,mode)
    local key=profile.animationProfile or profile.preparationAnimationProfile or 'default'
    if profile.masterRitual then key='masterRitual' end
    if mode=='preparedNormal' and profile.preparedOnlyAnimationProfile then key=profile.preparedOnlyAnimationProfile end
    local p=assert(cfg.profiles[key], 'Unknown casting visual profile: '..tostring(key))
    local hands,grip=M.hands(mode,profile)
    local variant=handPolicy.variant(self,hands,grip)
    local channel=profile.type=='channel' or mode=='channel' or mode=='channelEmpowered'
    return {profile=key,mode=mode,backend='Requiem',hands=hands,isChannel=channel,
        group=p.group..(channel and 'channel' or '')..variant,startKey='start',readyKey='ready',releaseKey='release',stopKey='stop',
        readyLeadSeconds=cfg.preparedReadyLeadSeconds,
        leftArmOnly=hands=='left',rightArmOnly=hands=='right'}
end
local function supportingArm(route)
    if not route or route.hands=='both' then return end
    local types=require('openmw.types')
    local actor=types.Actor
    if not actor or not actor.getEquipment or not actor.getStance then return end
    local stance=actor.getStance(self)
    if stance~=actor.STANCE.Weapon and stance~=actor.STANCE.Spell then return end
    local right=actor.getEquipment(self,actor.EQUIPMENT_SLOT.CarriedRight)
    if route.hands=='left' then
        local armed=stance==actor.STANCE.Weapon and right and types.Weapon.objectIsInstance(right)
        return armed and cfg.weaponAsideGroup or cfg.freeRightAsideGroup,'RightArm'
    end
    local left=actor.getEquipment(self,actor.EQUIPMENT_SLOT.CarriedLeft)
    if stance==actor.STANCE.Spell or not left then return cfg.freeLeftAsideGroup,'LeftArm' end
end

function M.needsSupportingArm(route) return supportingArm(route)~=nil end

-- Borrow a dedicated supporting-arm pose at its first key. Weapon grip and
-- relaxed free hands have separate static groups, with no gameplay text keys.
-- No spell, equipment, sound or casting-state API is invoked here.
local function holdArm(group,bone)
    if not group or type(animation.getSpeed)~='function'
        or not I.AnimationController or type(I.AnimationController.playBlendedAnimation)~='function' then return nil end
    local firstKey,lastKey='start','stop'
    local ok,has=pcall(animation.hasGroup,self,group)
    if not ok or not has then return nil end
    local active,current=pcall(animation.getCurrentTime,self,group)
    if not active or (type(current)=='number' and current>=0) then return nil end
    local keyOK,first=pcall(animation.getTextKeyTime,self,group..': '..firstKey)
    if not keyOK or type(first)~='number' or first<0 then return nil end
    local stopOK,last=pcall(animation.getTextKeyTime,self,group..': '..lastKey)
    if not stopOK or type(last)~='number' or last<=first then return nil end
    local lease={group=group}
    function lease.owns()
        local timeOK,t=pcall(animation.getCurrentTime,self,group)
        local speedOK,v=pcall(animation.getSpeed,self,group)
        return timeOK and speedOK and type(t)=='number' and math.abs(t-first)<0.00001 and v==0
    end
    function lease.cancel()
        if lease.owns() then pcall(animation.cancel,self,group) end
    end
    local options={startKey=firstKey,stopKey=lastKey,speed=0,
        autoDisable=false,loops=0,forceLoop=false,startPoint=0,
        blendMask=animation.BLEND_MASK[bone],
        priority={[animation.BONE_GROUP[bone]]=animation.PRIORITY.Block}}
    local played=I.AnimationController and pcall(I.AnimationController.playBlendedAnimation,group,options)
    if not played or options.skip then return nil end
    if not lease.owns() then pcall(animation.cancel,self,group);return nil end
    return lease
end
function M.holdRightArm(weaponGrip)
    return holdArm(weaponGrip~=false and cfg.weaponAsideGroup or cfg.freeRightAsideGroup,'RightArm')
end
function M.holdSupportingArm(route)
    local group,bone=supportingArm(route)
    if group then return holdArm(group,bone) end
end
-- The rendered arm owner is authoritative during a channel handoff.
function M.activeHands()
    if not animation.BONE_GROUP or type(animation.getActiveGroup)~='function'then return end
    for _,lane in ipairs({'LeftArm','RightArm'})do
        local ok,group=pcall(animation.getActiveGroup,self,animation.BONE_GROUP[lane])
        if ok and type(group)=='string'and group:match('^requiemcast')and not group:match('aside$')then
            if group:match('both$')then return 'both'
            elseif group:match('rightweapon$')or group:match('right$')then return 'right'
            elseif group:match('left[%w]*$')then return 'left'end
        end
    end
end
local fingerOwners={}
function M.holdFingers(route)
    local settings=cfg.fingerIdle
    if not settings or settings.enabled~=true or not route or not route.group
        or not route.group:match('^requiemcast') then return end
    local controller=I.AnimationController
    if not controller or type(controller.playBlendedAnimation)~='function'
        or type(animation.getLoopCount)~='function' or type(animation.getSpeed)~='function'
        or type(animation.getActiveGroup)~='function'
        or not animation.BONE_GROUP.LowerBody or not animation.PRIORITY.WeaponLowerBody then return end
    local group=route.group:gsub('^requiemcast','requiemcast_hold_')
    local ok,has=pcall(animation.hasGroup,self,group)
    if not ok or not has then return end
    local playing,time=pcall(animation.getCurrentTime,self,group)
    if playing and type(time)=='number' and time>=0 then return end
    local a,first=pcall(animation.getTextKeyTime,self,group..': start')
    local b,last=pcall(animation.getTextKeyTime,self,group..': stop')
    if not a or not b or type(first)~='number' or type(last)~='number' or first<0 or last<=first then return end
    local lease={group=group};local loops=settings.loopCount
    function lease.owns()
        if fingerOwners[group]~=lease then return false end
        local tOK,t=pcall(animation.getCurrentTime,self,group)
        local vOK,v=pcall(animation.getSpeed,self,group)
        local nOK,n=pcall(animation.getLoopCount,self,group)
        return tOK and vOK and nOK and type(t)=='number' and t>=first and t<=last+.001
            and v==1 and type(n)=='number' and n>0 and n<=loops
    end
    function lease.cancel()
        if lease.owns() then pcall(animation.cancel,self,group) end
        if fingerOwners[group]==lease then fingerOwners[group]=nil end
    end
    -- Equal complete priority vectors replace one another in OpenMW. This
    -- unmasked tag keeps the frozen cast alive; only arm bits enter the mask.
    -- The _hold_ prefix wins equal arm-priority ties without outranking Knockdown.
    local priority={[animation.BONE_GROUP.LowerBody]=animation.PRIORITY.WeaponLowerBody}
    local mask=0;local lanes={}
    if route.hands=='both' or route.leftArmOnly then
        priority[animation.BONE_GROUP.LeftArm]=animation.PRIORITY.Block
        mask=mask+animation.BLEND_MASK.LeftArm;lanes[#lanes+1]=animation.BONE_GROUP.LeftArm
    end
    if route.hands=='both' or route.rightArmOnly then
        priority[animation.BONE_GROUP.RightArm]=animation.PRIORITY.Block
        mask=mask+animation.BLEND_MASK.RightArm;lanes[#lanes+1]=animation.BONE_GROUP.RightArm
    end
    if mask==0 then return end
    local options={startKey='start',stopKey='stop',speed=1,loops=loops,forceLoop=true,
        autoDisable=false,startPoint=0,blendMask=mask,priority=priority}
    local played=pcall(controller.playBlendedAnimation,group,options)
    if not played or options.skip then return end
    fingerOwners[group]=lease
    if not lease.owns() then lease.cancel();return end
    for _,lane in ipairs(lanes)do
        local active,value=pcall(animation.getActiveGroup,self,lane)
        if not active or value~=group then lease.cancel();return end
    end
    return lease
end
function M.new(log)
    local s
    local function stopFingers()
        if s and s.fingers then s.fingers.cancel();s.fingers=nil end
    end
    local function holdFingers()
        if s and not s.suspended and not s.fingers
            and (s.phase=='hold' or s.phase=='recovery' and s.route.isChannel) then s.fingers=M.holdFingers(s.route) end
    end
    local function cancel(reason)
        stopFingers()
        if s then pcall(animation.cancel,self,s.route.group) end
        s=nil
        if reason then log('CANCEL | reason='..reason) end
    end
    local function time(group,key)
        local ok,t=pcall(animation.getTextKeyTime,self,group..': '..key)
        return ok and type(t)=='number' and t>=0 and t or nil
    end
    local function current()
        local ok,t=pcall(animation.getCurrentTime,self,s.route.group)
        return ok and type(t)=='number' and t>=0 and t or nil
    end
    local function speed(v)
        return pcall(animation.setSpeed,self,s.route.group,v)
    end
    local function options(route,first,speedValue)
        local leftOnly=route.leftArmOnly==true
        local rightOnly=route.rightArmOnly==true
        -- Own clips contain arms only. Claiming Torso would drop the native
        -- Neck/Camera reset and accumulate the FP aiming rotation every frame.
        local both=route.hands=='both'
        return {startKey=first,stopKey=route.stopKey,speed=speedValue,
            autoDisable=false,loops=0,forceLoop=false,startPoint=0,
            blendMask=leftOnly and animation.BLEND_MASK.LeftArm or rightOnly and animation.BLEND_MASK.RightArm
                or both and (animation.BLEND_MASK.LeftArm+animation.BLEND_MASK.RightArm) or animation.BLEND_MASK.UpperBody,
            priority=leftOnly and {[animation.BONE_GROUP.LeftArm]=animation.PRIORITY.Block} or
                rightOnly and {[animation.BONE_GROUP.RightArm]=animation.PRIORITY.Block} or
                both and {[animation.BONE_GROUP.RightArm]=animation.PRIORITY.Block,
                    [animation.BONE_GROUP.LeftArm]=animation.PRIORITY.Block} or
                { [animation.BONE_GROUP.RightArm]=animation.PRIORITY.Block,
                [animation.BONE_GROUP.LeftArm]=animation.PRIORITY.Block,
                [animation.BONE_GROUP.Torso]=animation.PRIORITY.Block }}
    end
    local function start(route,target,spellId)
        cancel()
        local first=time(route.group,route.startKey)
        local release=time(route.group,route.releaseKey)
        local last=time(route.group,route.stopKey)
        if not first or not release or not last or release<=first or last<=release then
            log('UNAVAILABLE | group='..route.group..' | missing/invalid text keys');return false
        end
        local ready
        if route.readyKey then ready=time(route.group,route.readyKey)
        else ready=release-math.min(route.readyLeadSeconds,(release-first)*0.5) end
        if route.clampAtReady and not route.readyKey then ready=nil end
        if not ready or ready<=first or ready>=release then
            log('UNAVAILABLE | group='..route.group..' | invalid READY key');return false
        end
        target=math.max(target,0.001)
        s={route=route,first=first,ready=ready,release=release,last=last,target=target,
            elapsed=0,phase='windup',windupSpeed=(ready-first)/target}
        local opts=options(route,route.startKey,s.windupSpeed)
        -- Only the cosmetic throw opts in. Engine-clamp its windup at READY so
        -- even a long frame cannot play through release while G is held.
        if route.clampAtReady then opts.stopKey=route.readyKey end
        local ok=I.AnimationController and pcall(I.AnimationController.playBlendedAnimation,route.group,opts)
        if not ok or opts.skip or not speed(s.windupSpeed) then cancel('start-failed');return false end
        log(string.format('ROUTE | spell=%s | mode=%s | backend=%s | group=%s',spellId,route.mode,route.backend,route.group))
        log(string.format('WINDUP | target=%.3f | start=%.5f | readyTime=%.5f | release=%.5f | stop=%.5f | speed=%.3f',target,first,ready,release,last,s.windupSpeed))
        return true
    end
    local function update(dt)
        if not s or s.suspended then return end
        local t=current()
        if not t then cancel('animation-lost');return end
        if s.phase=='windup' then
            s.elapsed=s.elapsed+dt
            if s.elapsed+0.00001>=s.target then
                if not speed(0) then cancel('freeze-failed');return end
                s.phase='hold'
                holdFingers()
                log(string.format('READY FREEZE | group=%s | time=%.5f | readyTime=%.5f',s.route.group,t,s.ready))
            else
                -- Reassert against external speed changes, fit remaining motion
                -- to the gameplay deadline. No play/cancel/seek at READY.
                if not speed(math.max(0,(s.ready-t)/(s.target-s.elapsed))) then cancel('speed-failed') end
            end
        elseif s.phase=='hold' then
            if not speed(0) then cancel('hold-lost') end
        elseif s.phase=='release' then
            if not speed(s.route.releaseSpeed or cfg.releaseSpeed) then cancel('resume-lost');return end
            if t+0.00001>=s.release then
                s.phase='recovery' -- one-way latch; controller owns the one effect
                log('RELEASE KEY | group='..s.route.group)
            end
        elseif s.phase=='recovery' then
            if t+0.00001>=s.last then cancel() end
        end
    end
    local function resume()
        if not s or s.phase~='hold' then return false end
        stopFingers()
        local t=current()
        if not t then cancel('resume-failed');return false end
        local releaseSpeed=s.route.releaseSpeed or cfg.releaseSpeed
        if s.route.clampAtReady then
            -- A segment's stop key cannot be changed by setSpeed. Restart only
            -- this opt-in visual group at the identical READY pose, then finish.
            if not pcall(animation.cancel,self,s.route.group) then cancel('resume-failed');return false end
            local opts=options(s.route,s.route.readyKey,releaseSpeed)
            local ok=I.AnimationController and pcall(I.AnimationController.playBlendedAnimation,s.route.group,opts)
            if not ok or opts.skip then cancel('resume-failed');return false end
        end
        if not speed(releaseSpeed) then cancel('resume-failed');return false end
        s.phase='release'
        log(string.format('READY RESUME | group=%s | from=%.5f',s.route.group,t))
        return true
    end
    -- A prepared ritual channel adopts its own final pose after the release
    -- marker, without replaying a windup through the legacy channel owner.
    local function adoptChannelHold()
        if not s or not s.route.isChannel or s.phase~='recovery' then return false end
        if not speed(0) then cancel('channel-hold-failed');return false end
        s.phase='hold'
        holdFingers()
        return true
    end
    -- Only a maintained staff already past its release marker may yield its
    -- pose to external locomotion. Keep logical state without replaying a cast.
    local function suspend()
        if not s or s.phase~='recovery' then return false end
        if s.suspended then return true end
        stopFingers()
        if not current() or not pcall(animation.cancel,self,s.route.group) then return false end
        s.suspended=true
        return true
    end
    local function restoreHold()
        if not s or not s.suspended then return false end
        local opts=options(s.route,s.route.releaseKey,0)
        local ok=I.AnimationController and pcall(I.AnimationController.playBlendedAnimation,s.route.group,opts)
        if not ok or opts.skip or not current() or not speed(0) then cancel('restore-failed');return false end
        s.suspended=false
        if s.route.isChannel then holdFingers() end
        return true
    end
    return {start=start,update=update,resume=resume,cancel=cancel,
        suspend=suspend,restoreHold=restoreHold,holdFingers=holdFingers,stopFingers=stopFingers,adoptChannelHold=adoptChannelHold,
        phase=function()return s and s.phase or 'none' end,
        group=function()return s and s.route.group end}
end
return M
