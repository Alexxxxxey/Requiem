---@omw-context global
-- One watcher/investigator per player, selected from shared visual/audible evidence.
local core=require('openmw.core')
local world=require('openmw.world')
local types=require('openmw.types')
local util=require('openmw.util')
local catalog=require('scripts.Requiem.property_catalog')
local rules=require('scripts.Requiem.property_watch_rules')
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.propertyWatch
local offers,holder,serial,elapsed={ },nil,0,0
local sightings={}
local function valid(obj) return obj and obj:isValid() end
local function eligible(actor,player,cellId)
    if not valid(actor) or not valid(player) or actor.enabled==false or types.Actor.isDead(actor)
        or types.Actor.isDead(player) or not actor.cell or not player.cell
        or actor.cell.id~=cellId or player.cell.id~=cellId or player.cell.isExterior then return false end
    local entry=catalog.lookup(cellId)
    return rules.watchable(entry,cellId,cfg,player.recordId) and rules.witness(entry,actor.recordId,cfg)
end
local function log(text)
    if cfg.debugLogging then print('[Requiem:PropertyWatch] '..text) end
end
local function release(reason)
    if holder then
        if valid(holder.actor) then holder.actor:sendEvent('RequiemPropertyWatchStop',{lease=holder.lease,reason=reason}) end
        log('RELEASE | npc='..tostring(holder.recordId)..' | reason='..reason)
    end
    holder=nil
end
local function sight(data)
    local player=world.players[1]
    if not data or data.player~=player or not eligible(data.actor,player,data.cellId) then return end
    if data.visible~=true then sightings[data.actor.id]=nil;return end
    local expiresAt=tonumber(data.expiresAt)
    if not expiresAt or expiresAt<=core.getSimulationTime() then sightings[data.actor.id]=nil;return end
    sightings[data.actor.id]={actor=data.actor,cellId=data.cellId,
        expiresAt=math.min(expiresAt,core.getSimulationTime()+balance.stealthPrototype.pulseTtlSeconds)}
end
local function seeingWitness(player)
    for id,item in pairs(sightings) do
        if not eligible(item.actor,player,item.cellId) or core.getSimulationTime()>=item.expiresAt then
            sightings[id]=nil
        else return item.actor end
    end
end
local function offer(data)
    local player=world.players[1]
    if not data or not eligible(data.actor,player,data.cellId) then return end
    if holder and holder.actor==data.actor then
        if data.lease~=holder.lease then return end
        holder.ttl=cfg.leaseSeconds
        data.actor:sendEvent('RequiemPropertyWatchGrant',{lease=holder.lease,player=player,cellId=data.cellId})
    elseif data.mode=='lost' and data.observedPoint then
        local point=data.observedPoint
        offers[data.actor.id]={actor=data.actor,cellId=data.cellId,ttl=cfg.offerSeconds,mode='lost',
            point=util.vector3(point.x,point.y,point.z)}
    elseif data.mode=='heard' and rules.restricted(catalog.lookup(data.cellId),data.cellId,cfg,player.recordId)
        and rules.guard(data.actor,types,cfg) and data.heardPoint then
        local point=data.heardPoint
        offers[data.actor.id]={actor=data.actor,cellId=data.cellId,ttl=cfg.offerSeconds,mode='heard',
            point=util.vector3(point.x,point.y,point.z)}
    end
end
local function update(dt)
    if dt<=0 then return end
    local player=world.players[1]
    for id,item in pairs(offers) do
        item.ttl=item.ttl-dt
        if item.ttl<=0 or not eligible(item.actor,player,item.cellId)
            or (item.mode=='heard' and (not rules.guard(item.actor,types,cfg)
                or not rules.restricted(catalog.lookup(item.cellId),item.cellId,cfg,player and player.recordId))) then offers[id]=nil end
    end
    if holder then
        holder.ttl=holder.ttl-dt
        if holder.ttl<=0 or not eligible(holder.actor,player,holder.cellId) then release('context-or-lease-ended') end
    end
    local witness=seeingWitness(player)
    if witness then
        offers={}
        if holder and holder.actor~=witness then release('visitor-visible-elsewhere') end
    end
    elapsed=elapsed+dt
    if elapsed<cfg.pollSeconds then return end
    elapsed=0
    if holder or witness or not valid(player) then return end
    local best,distance
    for _,item in pairs(offers) do
        -- Rank against sampled evidence, never the current hidden player position.
        local d=(item.actor.position-item.point):length()
        local sameMode=best and item.mode==best.mode
        if d<=cfg.pickRange and (not best or (item.mode=='lost' and best.mode~='lost')
            or (sameMode and (d<distance or (d==distance and item.actor.id<best.actor.id)))) then
            best,distance=item,d
        end
    end
    if best then
        serial=serial+1
        holder={actor=best.actor,recordId=best.actor.recordId,cellId=best.cellId,lease=serial,ttl=cfg.leaseSeconds}
        offers={}
        best.actor:sendEvent('RequiemPropertyWatchGrant',{lease=serial,player=player,cellId=best.cellId,mode=best.mode})
        log('SELECT | cell='..best.cellId..' | npc='..best.actor.recordId..' | source='..best.mode)
    end
end
return {engineHandlers={onUpdate=update,
    onSave=function() return {serial=serial} end,
    onLoad=function(data) offers={};sightings={};holder=nil;serial=(data and data.serial or 0)+1;elapsed=0 end},
    eventHandlers={RequiemPropertyWatchOffer=offer,RequiemPropertyWatchSight=sight,
        RequiemPropertyWatchRelease=function(data)
            if not data or not data.actor then return end
            offers[data.actor.id]=nil
            if holder and holder.actor==data.actor and holder.lease==data.lease then release(data.reason or 'actor-stop') end
        end}}
