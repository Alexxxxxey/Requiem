---@omw-context global
-- One player-owned save state, one pending continuation of an already paid cast.
local slots=require('scripts.Requiem.mark_slots')
local destination=require('scripts.Requiem.teleport_destination')
local intervention=require('scripts.Requiem.intervention_destinations')
local cfg=require('scripts.Requiem.balance_config').mysticismTeleport
local debug=require('scripts.Requiem.debug_log')
local state=slots.restore(nil)
local pending
local lastTokens={}
local function log(text) if cfg.debugLogging and debug.enabled() then debug.print('[Requiem:Mysticism:Teleport] '..text) end end
local function reply(p,result,extra)
    local data=extra or {};data.token=p.token;data.result=result
    p.actor:sendEvent('RequiemMysticismTeleportResult',data)
end
local function complete(p,index)
    if not destination.allowed(p.actor) then reply(p,'RESTRICTED');return end
    local option=p.options[index]
    if not option then reply(p,'FAILED');return end
    local ok
    if p.action=='mark' then
        local old=state.slots[option.slot]
        ok=slots.set(state,option.slot,p.point,p.empowered)
        if ok then log((old and 'REPLACE' or 'SET')..' | slot='..option.slot..' | location='..p.point.name..' | active='..state.active..' | empowered='..tostring(p.empowered)) end
    else
        ok=destination.toPoint(p.actor,option.point)
        if ok and p.action=='recall' then slots.activate(state,option.slot) end
        if ok then log('TELEPORT | action='..p.action..' | location='..option.point.name..' | active='..tostring(state.active)) end
    end
    reply(p,ok and 'SUCCESS' or 'FAILED')
end
local function cast(data)
    if not data or not destination.allowed(data.actor) then
        if data and data.actor and data.actor:isValid() then reply(data,'RESTRICTED') end
        return
    end
    if lastTokens[data.actor.id]==data.token then return end
    lastTokens[data.actor.id]=data.token
    local def=cfg.spells[data.spellId]
    if not def then return end
    pending=nil
    local p={actor=data.actor,token=data.token,action=def.action,empowered=data.empowered==true,options={}}
    local choices,menu
    if p.action=='mark' or p.action=='recall' then
        choices,menu=(p.action=='mark' and slots.markChoices or slots.recallChoices)(state,p.empowered)
        p.point=destination.capture(p.actor)
        for _,slot in ipairs(choices) do p.options[#p.options+1]={slot=slot,point=state.slots[slot]} end
    else
        local ok,points=pcall(intervention.resolve,p.actor,p.action,p.empowered and 3 or 1)
        if not ok then log('RESOLVER_ERROR | '..tostring(points));reply(p,'FAILED');return end
        for _,point in ipairs(points) do p.options[#p.options+1]={point=point} end
        menu=#p.options>1
        log('CANDIDATES | type='..p.action..' | count='..#p.options)
    end
    if #p.options==0 then reply(p,p.action=='recall' and 'NO_MARK' or 'FAILED');return end
    if menu then
        pending=p
        reply(p,'CHOICE',{options=p.options,action=p.action,empowered=p.empowered})
    else complete(p,1) end
end
local function choose(data)
    local p=pending
    if not p or p.token~=data.token or p.actor~=data.actor then return end
    pending=nil -- consume before side effects; duplicate replies are inert
    if data.index==nil then log('CANCEL | action='..p.action);return end
    complete(p,data.index)
end
return {
    eventHandlers={RequiemMysticismTeleportCast=cast,RequiemMysticismTeleportChoice=choose},
    engineHandlers={onSave=function() return slots.restore(state) end,
        onLoad=function(data) state=slots.restore(data);pending=nil;lastTokens={} end,
        onInit=function() state=slots.restore(nil);pending=nil;lastTokens={} end},
}
