-- Real Light objects for the targeted release, from launch through expiry.
local core=require('openmw.core')
local world=require('openmw.world')
local Actor=require('openmw.types').Actor
local util=require('openmw.util')
local balance=require('scripts.Requiem.balance_config')
local geometry=require('scripts.Requiem.area_targets')
local alteration=require('scripts.Requiem.alteration_perks')
local spells=balance.magic.alteration.spells
local lamps={}
local refreshPlayer=false
local function targetChanged(target)
    if world.players[1]==target then refreshPlayer=true end
end
local M={}
local spellId='requiem_alt_light_target'

local function launch(actor,origin,direction,duration,reflected)
    if not actor.cell or not geometry.finitePoint(origin) or not geometry.finitePoint(direction)
        or direction:length()==0 then return false end
    local lamp=world.createObject(spells.requiem_alt_light.orb.recordId)
    local ok,err=pcall(function()
        lamp:addScript('scripts/Requiem/surface_light_flight.lua',
            {position=origin,direction=direction:normalize(),caster=actor,
                speed=reflected and balance.reflectChannel.reflectedProjectileSpeed or nil})
        lamp:teleport(actor.cell,origin)
    end)
    if not ok then lamp:remove(); error(err) end
    lamps[lamp.id]={lamp=lamp,duration=duration,caster=actor,reflected=reflected,
        expires=core.getSimulationTime()+balance.magicCasting.projectiles.maxLifetime}
    return true
end

function M.launch(data)
    local cfg=spells[spellId]
    local duration=cfg.duration*(data.empowered and cfg.empoweredDurationMultiplier or 1)
    duration=alteration.duration(spellId,duration,function() return data.stability==true end)
    return launch(data.actor,data.origin,data.direction,duration,false)
end

function M.position(data)
    local state=data.lamp and lamps[data.lamp.id]
    if not state or state.lamp~=data.lamp then return end
    if state.landed then
        if not state.target then return end
        if state.target~=data.target or data.landed then return end
    elseif data.landed then
        state.landed=true
        state.expires=core.getSimulationTime()+state.duration
        if data.target then
            state.pendingTarget=data.target
            state.wardDeadline=core.getSimulationTime()+balance.magicCasting.projectiles.completionGrace
            core.sendGlobalEvent('RequiemTargetedProjectileWardCheck',{hitId='targeted:'..tostring(state.lamp.id),
                projectileId=state.lamp.id,target=data.target,attacker=state.caster,spellId=spellId,reflected=state.reflected})
        end
    end
    state.position,state.cellId,state.offset=data.position,data.cellId,data.offset
end

function M.wardResult(result)
    local state=lamps[result.projectileId]
    if not state or not state.pendingTarget or result.spellId~=spellId or result.target~=state.pendingTarget
        or result.attacker~=state.caster then return end
    local target=state.pendingTarget
    state.pendingTarget,state.wardDeadline=nil,nil
    if result.decision=='PASS' then
        if target:isValid() and target.cell and not Actor.isDead(target) then
            state.target=target
            targetChanged(target)
            state.lamp:sendEvent('RequiemSurfaceLightFollow',target)
        end
    else
        state.expires=0
        if result.decision=='REFLECT' and not state.reflected and target:isValid() and target.cell
            and geometry.finitePoint(result.origin) and geometry.finitePoint(result.direction)
            and result.direction:length()>0 then
            local direction=result.direction:normalize()
            launch(target,result.origin+direction*balance.reflectChannel.reflectedSpawnOffset,direction,state.duration,true)
        end
    end
end

function M.update(dt)
    if dt<=0 or (not next(lamps) and not refreshPlayer) then return end
    local now=core.getSimulationTime()
    for id,state in pairs(lamps) do
        local lamp=state.lamp
        if not lamp:isValid() then
            if state.target then targetChanged(state.target) end
            lamps[id]=nil
        elseif now>=state.expires or (state.wardDeadline and now>=state.wardDeadline) then
            if state.target then targetChanged(state.target) end
            lamp:remove()
            lamps[id]=nil
        elseif lamp.cell then
            local target=state.target
            if target and (not target:isValid() or not target.cell or Actor.isDead(target)) then
                if target:isValid() and target.cell then
                    lamp:teleport(target.cell,target.position+util.vector3(0,0,spells.requiem_alt_light.orb.aboveHead))
                end
                targetChanged(target)
                state.target=nil
                state.position=nil
            elseif target and not lamp.cell:isInSameSpace(target) then
                lamp:teleport(target.cell,target.position+state.offset)
                state.position=nil
            elseif state.position then
                local cell=target and target.cell or lamp.cell
                if not target or state.cellId==cell.id then lamp:teleport(cell,state.position) end
                state.position=nil
            end
        end
    end
    if refreshPlayer and world.players[1] then
        local marks={}
        for id,state in pairs(lamps) do
            if state.target==world.players[1] then
                marks[#marks+1]={key='light:'..id,expires=state.expires,duration=state.duration}
            end
        end
        world.players[1]:sendEvent('RequiemActiveLightMarks',marks)
        refreshPlayer=false
    end
end

function M.save() return lamps end
function M.load(saved) lamps=saved or {};refreshPlayer=true end
return M
