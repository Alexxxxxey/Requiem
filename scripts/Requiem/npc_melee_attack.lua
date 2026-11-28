-- State owned by ranged_handling's existing actor animation adapter. No input
-- timer, AI package replacement, separate animation script or damage delivery.
local self=require('openmw.self')
local types=require('openmw.types')
local I=require('openmw.interfaces')
local animation=require('openmw.animation')
local balance=require('scripts.Requiem.balance_config')
local rules=require('scripts.Requiem.bow_enchantments')
local modes=balance.combat.attackModes
local releaseStart=balance.combat.attackTempo.npc.releaseStartFraction
local Actor=types.Actor
local M={}
local serial,state=0,nil
local function clamp(value) return math.max(0,math.min(1,tonumber(value) or 0)) end
local function keyTime(group,key)
    local ok,value=pcall(animation.getTextKeyTime,self,group..': '..key)
    return ok and type(value)=='number' and value>=0 and value or nil
end
local function option(options,key,alias,value)
    if value==nil then return options[key]~=nil and options[key] or options[alias] end
    options[key]=value;if options[alias]~=nil then options[alias]=value end
end
local function equipped()
    return Actor.getEquipment(self,Actor.EQUIPMENT_SLOT.CarriedRight)
end
local function validState()
    return state and not state.cancelled and state.weapon:isValid()
        and equipped()==state.weapon and not Actor.isDead(self)
end
local function cancel()
    if state then
        if I.RequiemAttackStamina and I.RequiemAttackStamina.cancelNpcMelee then
            I.RequiemAttackStamina.cancelNpcMelee(state.serial)
        end
        state.active=false;state.cancelled=true;state.pending=nil
    end
end
local function release(options)
    if not validState() then options.skip=true;cancel();return end
    local stamina=I.RequiemAttackStamina
    if not stamina or not stamina.commitNpcMelee then options.skip=true;cancel();return end
    local threshold=math.max(.05,math.min(.95,
        math.max(0,tonumber(modes.powerHoldSeconds) or .35)
        /math.max(.05,tonumber(modes.nativeFullChargeSeconds) or .8)))
    local requested=not state.swimming and modes.enabled~=false and state.windupStrength>=threshold and 'POWER' or 'NORMAL'
    state.mode=stamina.commitNpcMelee(state.serial,state.weapon,requested)
    if not state.mode then options.skip=true;cancel();return end
    state.rawCharge=clamp(state.mode=='POWER' and modes.powerSyntheticStrength or modes.normalSyntheticStrength)
    state.active=true;state.phase='strike'
    -- Both discrete modes traverse the complete authored Strike. Their common
    -- profile provides different durations; no replay/cancel can invalidate
    -- the engine's pending hit or duplicate animation keys.
    option(options,'startPoint','startpoint',releaseStart)
end

-- Park the original release at its start until the queued Windup-ended event
-- supplies the exact time. Skipping it would make native AI enter Follow and
-- clear its pending Hit before Lua receives that ended event.
function M.play(group,options,item,record,first,last,nativeFirst,waterAttack)
    if options.skip then cancel();return false end
    group=group:lower()
    local direction=first:match('^(chop) ') or first:match('^(slash) ') or first:match('^(thrust) ')
    if not rules.ownsNpcContact(self,item) then cancel();return false end
    if direction and first==direction..' start' and last==direction..' max attack' then
        cancel();serial=serial+1
        state={serial=serial,weapon=item,weaponId=tostring(record.id or item.recordId),group=group,
            direction=direction,attackType=waterAttack and 'Thrust' or direction:sub(1,1):upper()..direction:sub(2),phase='windup'}
        if I.RequiemCombatAccuracy and I.RequiemCombatAccuracy.refresh then I.RequiemCombatAccuracy.refresh() end
    elseif direction and first==direction..' max attack' and last==direction..' hit' then
        if not validState() or state.group~=group
            or (options.requiemNpcRelease~=state.serial and nativeFirst~=state.direction..' max attack') then
            -- Never turn an orphaned/pre-load native release into a fresh hit.
            options.skip=true;cancel();return true
        end
        if options.requiemNpcRelease==state.serial then release(options);return false end
        if state.phase~='windup' then options.skip=true;return true end
        state.swimming=waterAttack
        state.attackType=direction:sub(1,1):upper()..direction:sub(2)
        local maximum,minimum,hit=keyTime(group,nativeFirst),keyTime(group,state.direction..' min hit'),keyTime(group,state.direction..' hit')
        state.ratio=1
        if maximum and minimum and hit and maximum<=minimum and minimum<hit then
            state.ratio=(minimum-maximum)/(hit-maximum)
        end
        -- The native offset encodes the *actual* C++ strength (zero after a
        -- forced miss; nonzero if evaluateHit found no target). Do not refund
        -- an elapsed-time estimate or the synthetic damage strength instead.
        local offset=clamp(option(options,'startPoint','startpoint') or 0)
        state.nativeStrength=state.ratio>0 and clamp(1-offset/state.ratio) or 0
        if state.windupStrength~=nil then release(options);return false end
        state.pending={}
        for key,value in pairs(options) do state.pending[key]=value end
        state.pending.requiemNpcRelease=state.serial
        option(state.pending,'startPoint','startpoint',releaseStart)
        options.speed=0
        option(options,'startPoint','startpoint',releaseStart)
        return true
    elseif direction and first:find(' follow start',1,true) and validState() and state.mode
        and state.group==group and state.attackType:lower()==direction then
        local size=state.mode=='POWER' and 'large' or 'medium'
        local newFirst,newLast=direction..' '..size..' follow start',direction..' '..size..' follow stop'
        local a,b=keyTime(group,newFirst),keyTime(group,newLast)
        if a and b and b>a then
            option(options,'startKey','startkey',newFirst);option(options,'stopKey','stopkey',newLast)
            option(options,'startPoint','startpoint',0)
        end
    elseif group:match('^swimhit') or group:match('^hit') or group:find('knock',1,true)
        or group:find('death',1,true) or group:find('spellcast',1,true)
        or (state and group==state.group and (first:find('equip',1,true) or first=='start')) then
        cancel()
    end
    return false
end

function M.ended(group,info)
    if not state or state.cancelled or group:lower()~=state.group then return end
    local first=tostring(info.startKey or info.startkey or ''):lower()
    local last=tostring(info.stopKey or info.stopkey or ''):lower()
    local direction=state.direction
    if first==direction..' start' and last==direction..' max attack' and state.phase=='windup' then
        local minimum,maximum=keyTime(state.group,direction..' min attack'),keyTime(state.group,last)
        -- Broken/nonstandard charge keys can only yield an ordinary attack.
        state.windupStrength=minimum and maximum and maximum>minimum
            and clamp(((tonumber(info.time) or minimum)-minimum)/(maximum-minimum)) or 0
        if state.pending then
            local pending=state.pending;state.pending=nil
            M.resume(state.group,pending)
            if not pending.skip then animation.setSpeed(self,state.group,pending.speed) end
        end
    elseif first==state.attackType:lower()..' max attack' and last==state.attackType:lower()..' hit' then
        state.active=false
        if (tonumber(info.completion) or 0)<1 then cancel() end
    end
end
function M.hit(group,key)
    if not validState() or not state.active or state.hit or group:lower()~=state.group
        or tostring(key):lower():gsub('^.-:%s*','')~=state.attackType:lower()..' hit' then return end
    state.hit=true
    I.RequiemAttackStamina.settleNpcMelee(state.serial,state.nativeStrength)
end
function M.getMeleeStrikeState()
    if not validState() then return nil end
    local result={}
    for _,key in ipairs({'active','cancelled','serial','weapon','weaponId','group','attackType','mode','rawCharge'}) do
        result[key]=state[key]
    end
    return result
end
function M.update()
    if state and (not validState() or not rules.ownsNpcContact(self,state.weapon)) then cancel() end
end
M.cancel=cancel
function M.save() return {serial=serial} end
function M.load(data) state=nil;serial=math.max(0,math.floor(tonumber(data and data.serial) or 0)) end
return M
