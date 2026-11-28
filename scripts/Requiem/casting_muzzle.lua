---@omw-context player npc creature
-- Sample authored KF palm frames at the gameplay emission stage. OpenMW's
-- public animation API exposes the clock, but no live bone-position getter.
local self=require('openmw.self')
local types=require('openmw.types')
local animation=require('openmw.animation')
local util=require('openmw.util')
local cast=require('scripts.Requiem.cast_animation')
local rigs=require('scripts.Requiem.casting_emitters')
local parents=require('scripts.Requiem.casting_parent_pose')
local codec=require('scripts.Requiem.casting_curve_codec')
local cfg=require('scripts.Requiem.balance_config').magicCasting.projectiles.muzzle
local M={}
local function vec(v) return util.vector3(v[1],v[2],v[3]) end
local function info(firstPerson)
    local vertical,horizontal=self.scale or 1,self.scale or 1
    local race,record
    if types.NPC and types.NPC.record then
        local ok,value=pcall(types.NPC.record,self)
        if ok then record=value end
        local records=types.NPC.races and types.NPC.races.records
        race=record and records and records[record.race]
    end
    if self.type and types.Creature and self.type==types.Creature then return nil end
    if race then
        local sex=record.isMale and 'male' or 'female'
        vertical=vertical*race.height[sex];horizontal=horizontal*race.weight[sex]
    end
    if firstPerson then horizontal=vertical end -- OpenMW applies race height uniformly to FP meshes.
    local rig=firstPerson and (race and race.isBeast and 'xbase_animkna.1st' or 'xbase_anim.1st')
        or race and race.isBeast and 'xbase_animkna'
        or record and not record.isMale and 'xbase_anim_female' or 'xbase_anim'
    return rigs[rig],horizontal,vertical,race and race.isBeast,record and not record.isMale
end
local function phase(group,data)
    if type(animation.getCurrentTime)~='function' or type(animation.getTextKeyTime)~='function' then return 1 end
    local ok,now=pcall(animation.getCurrentTime,self,group)
    local valid,start=pcall(animation.getTextKeyTime,self,group..': start')
    if not ok or not valid or type(now)~='number' or type(start)~='number' or now<start then return 1 end
    return math.max(0,math.min(1,(now-start-data.readyTime)/(data.releaseTime-data.readyTime)))
end
function M.localPoint(firstPerson,profile,empowered)
    local rig,horizontal,vertical,beast,female=info(firstPerson)
    if not rig then return nil end -- custom creature skeletons retain actor-centred emission.
    profile=profile or {animationProfile='boundWeapon'}
    local mode=profile.type=='channel' and (empowered and 'channelEmpowered' or 'channel')
        or empowered and 'preparedEmpowered' or 'preparedNormal'
    local route=cast.resolve(profile,mode)
    local group=route.group
    local heldGroup
    -- Prefer the lane actually being played, including a frozen channel hand.
    -- A supporting-aside pose and a different gesture family cannot claim it.
    local base=group:gsub('channel','')
    local family=base:gsub('rightweapon$',''):gsub('right$',''):gsub('left[%w]*$',''):gsub('both$','')
    if type(animation.getActiveGroup)=='function' and animation.BONE_GROUP then
        for _,lane in ipairs({'LeftArm','RightArm'}) do
            local ok,active=pcall(animation.getActiveGroup,self,animation.BONE_GROUP[lane])
            local semantic=ok and type(active)=='string' and active:gsub('^requiemcast_hold_','requiemcast')
            local candidate=semantic and semantic:gsub('channel','')
            if candidate and candidate:sub(1,#family)==family and rig.groups[candidate] then
                group,base=semantic,candidate
                heldGroup=active~=semantic and active or nil
                break
            end
        end
    end
    local data=rig.groups[base]
    if not data then return nil end
    local t=phase(group,data)
    local hold=heldGroup and rig.holds[heldGroup]
    local heldTime
    if hold then
        local ok,now=pcall(animation.getCurrentTime,self,heldGroup)
        local valid,start=pcall(animation.getTextKeyTime,self,heldGroup..': start')
        if ok and valid and type(now)=='number' and type(start)=='number' and now>=start then heldTime=now-start end
    end
    local function point(frame)
        return vec(frame[1])+vec(frame[2])*cfg.palmForward+vec(frame[3])*cfg.palmNormal
    end
    local function palm(side)
        -- Only the socket follows the cosmetic clock; release/input/effects
        -- still use the existing frozen gameplay timeline.
        local packed=hold and heldTime and hold[side]
        if packed then
            local series=codec.palmFrames(packed)
            local frame=math.max(0,math.min(#series-1,heldTime/hold.step))
            local index=math.min(#series-1,math.floor(frame))+1
            local a,b=series[index],series[math.min(#series,index+1)]
            local weight=frame-(index-1)
            return point(a)*(1-weight)+point(b)*weight
        end
        local a,b=data['ready'..side],data['release'..side]
        if not a or not b then return nil end
        return point(a)*(1-t)+point(b)*t
    end
    local left,right=palm('Left'),palm('Right')
    local point=left and right and (left+right)*.5 or left or right
    if not point then return nil end
    local referencePosition,referenceRotation=vec(rig.referenceNeck[1]),rig.referenceNeck[2]
    local localPoint=parents.turn(parents.inverse(referenceRotation),point-referencePosition)
    local anchor,rotation,eye=parents.resolve(rig,firstPerson,beast,female)
    if firstPerson then
        local forward=self.rotation*util.vector3(0,1,0)
        local pitch=math.atan2(forward.z,math.sqrt(forward.x*forward.x+forward.y*forward.y))*cfg.firstPersonPitchFactor
        rotation=parents.mul({math.cos(pitch/2),math.sin(pitch/2),0,0},rotation)
    end
    local delta=parents.turn(rotation,localPoint)
    if firstPerson then
        local cameraOffset=parents.turn(rotation,eye)
        delta=delta-cameraOffset;anchor=anchor+cameraOffset
    end
    local correction=firstPerson and cfg.firstPersonCorrection or cfg.thirdPersonCorrection
    delta=util.vector3(delta.x*horizontal+correction.right,delta.y*horizontal+correction.forward,
        delta.z*vertical+correction.up)
    return delta,anchor,horizontal,vertical,base
end
return M
