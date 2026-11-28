---@omw-context global
-- Reuse SFP flight/collision/presentation. This module owns only the association
-- between one launched visual carrier and one deferred Requiem release.
local core=require('openmw.core')
local types=require('openmw.types')
local I=require('openmw.interfaces')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.magicCasting.projectiles
local areaTargets=require('scripts.Requiem.area_targets')
local debug=require('scripts.Requiem.debug_log')
local pending={}
local M={}
local function reply(data,result)
    if data.reflected~=true and data.actor and data.actor:isValid() then
        data.actor:sendEvent('RequiemTargetedSpellResult',{token=data.token,result=result})
    end
end
local function key(data)
    return data.projectileId or (data.projectile and data.projectile.id)
end
function M.launch(data)
    local sfp=I.MagExp
    if not sfp or type(sfp.launchSpell)~='function' or not data.origin or not data.direction then
        reply(data,'PROJECTILE_UNAVAILABLE');return
    end
    local profile=profiles.get(data.spellId)
    if not profiles.projectileWardRoute(profile) then
        reply(data,'PROJECTILE_UNAVAILABLE');return
    end
    local area
    if profile and profile.impactArea==true then
        local def=balance.illusion.controls[data.spellId]
        local radius=def and tonumber(def.radiusFeet)
        if profile.delivery~='projectile' or profile.targetEffect~='mental-control'
            or not def or def.impactArea~=true or def.delivery~='projectile'
            or not radius or radius~=radius or radius<=0 or radius==math.huge
            or not data.actor.cell or not areaTargets.finitePoint(data.direction) then
            reply(data,'PROJECTILE_UNAVAILABLE');return
        end
        area={radius=radius*balance.detectLife.unitsPerFoot,cell=data.actor.cell}
    end
    local ok,projectile=pcall(sfp.launchSpell,{
        attacker=data.actor,spellId=data.spellId..'_projectile',
        startPos=data.origin,direction=data.direction,
        spawnOffset=data.reflected and balance.reflectChannel.reflectedSpawnOffset or cfg.spawnOffset,
        speed=data.reflected and balance.reflectChannel.reflectedProjectileSpeed or nil,
        maxLifetime=cfg.maxLifetime,area=0,
        isFree=true, -- controller already paid; no SFP cost/XP/animation
        castSound='',muteCastVfx=true,continuousVfx=false,
        unreflectable=true, -- inert carrier; the gameplay owner decides Ward/Mirror once
        bounceEnabled=false,piercing=false,
        userData={requiemTargetedSpell=data.spellId,requiemTargetedToken=data.token,
            requiemTargetedReturn=data.reflected==true},
    })
    if not ok or not projectile then
        debug.print('[Requiem:Projectile] LAUNCH_FAILED | '..tostring(projectile))
        reply(data,'PROJECTILE_UNAVAILABLE');return
    end
    pending[projectile.id]={data=data,remaining=cfg.maxLifetime+cfg.completionGrace,area=area}
    if profile and profile.delivery=='projectile' and profile.projectileCommitOnLaunch==true then
        -- A successfully queued carrier spends this cast even on a later miss.
        -- The client keeps the request only for the eventual victim feedback.
        reply(data,'PROJECTILE_LAUNCHED')
    end
    if debug.enabled() then debug.print(string.format('[Requiem:Projectile] LAUNCH | spell=%s | empowered=%s | projectile=%s | reflected=%s',
        data.spellId,tostring(data.empowered),tostring(projectile.id),tostring(data.reflected==true))) end
end
function M.collision(event,apply)
    local id=key(event)
    local state=id and pending[id]
    if not state or state.query==true or state.ward==true then return end
    local data=state.data
    local target=event.hitObject
    if not data.actor:isValid() or not data.actor.cell then pending[id]=nil;return end
    if state.area then
        -- Terrain, scenery and dead actors are valid explosion surfaces. The
        -- collision owns the centre; a local reply never supplies new geometry.
        if not state.area.cell:isInSameSpace(data.actor) or not areaTargets.finitePoint(event.hitPos) then
            pending[id]=nil;reply(data,'MISS');return
        end
        local ok,center=pcall(function()
            local direction=event.velocity
            if not areaTargets.finitePoint(direction) or direction:length()<=0 then direction=data.direction end
            return event.hitPos-direction:normalize()*balance.destructionAdept.surfaceOffset
        end)
        if not ok or not areaTargets.finitePoint(center) then pending[id]=nil;reply(data,'MISS');return end
        state.query=true;state.remaining=cfg.completionGrace
        state.area.center=center
        data.actor:sendEvent('RequiemTargetedAreaQuery',{queryId=id,token=data.token,
            spellId=data.spellId,center=center,radius=state.area.radius})
        return
    end
    if not target or not target:isValid() or not types.Actor.objectIsInstance(target)
        or types.Actor.isDead(target) or not data.actor.cell:isInSameSpace(target) then
        pending[id]=nil
        if debug.enabled() then debug.print('[Requiem:Projectile] MISS | spell='..data.spellId) end
        reply(data,'MISS');return
    end
    data.target=target;data.hitPosition=event.hitPos
    if profiles.projectileWardRoute(profiles.get(data.spellId))=='targeted' then
        state.ward=true;state.remaining=cfg.completionGrace
        core.sendGlobalEvent('RequiemTargetedProjectileWardCheck',{
            hitId='targeted:'..tostring(id),projectileId=id,target=target,attacker=data.actor,
            spellId=data.spellId,empowered=data.empowered,stability=data.stability,
            reflected=data.reflected==true,
        })
        return
    end
    pending[id]=nil -- mental payload owns its existing victim-local Ward handshake
    apply(data,true)
end

function M.wardResult(result,apply)
    if type(result)~='table' then return end
    local id=result.projectileId
    local state=id and pending[id]
    if not state or state.ward~=true or result.target~=state.data.target
        or result.attacker~=state.data.actor or result.spellId~=state.data.spellId then return end
    local decision=result.decision
    if decision~='PASS' and decision~='BLOCK' and decision~='REFLECT' then return end
    pending[id]=nil -- consume before dispatch or launching a return, including failures
    local data=state.data
    if debug.enabled() then debug.print(string.format(
        '[Requiem:Projectile] WARD | spell=%s | projectile=%s | target=%s | decision=%s | reflected=%s',
        data.spellId,tostring(id),tostring(data.target.recordId),decision,tostring(data.reflected==true))) end
    if decision=='PASS' then
        data.projectileWardChecked=true
        apply(data,true)
        return
    end
    reply(data,'SPENT') -- original payer is done; a reflected copy gives no cast XP
    if decision~='REFLECT' or data.reflected==true or not result.target:isValid()
        or types.Actor.isDead(result.target) then return end
    local origin,direction=result.origin,result.direction
    if not areaTargets.finitePoint(origin) or not areaTargets.finitePoint(direction)
        or direction:length()<=0 then return end
    M.launch({actor=result.target,spellId=data.spellId,empowered=data.empowered,
        stability=data.stability,origin=origin,direction=direction:normalize(),
        reflected=true,staffKey=data.staffKey,fromScroll=data.fromScroll})
end

function M.areaResponse(response,applyArea)
    if type(response)~='table' then return end
    local id=response.queryId
    local state=id and pending[id]
    if not state or state.query~=true or response.actor~=state.data.actor
        or response.spellId~=state.data.spellId then return end
    pending[id]=nil -- consume before fanout, including partial failures
    local data,area=state.data,state.area
    if not data.actor:isValid() or not data.actor.cell or not area.cell:isInSameSpace(data.actor)
        or response.failed==true or type(response.targets)~='table' then
        reply(data,'SPENT');return
    end
    local targets,seen={},{}
    for _,row in ipairs(response.targets) do
        local actor=type(row)=='table' and row.target
        local ok,allowed=pcall(function()
            if not actor or not actor:isValid() or actor.enabled==false or not types.Actor.objectIsInstance(actor)
                or types.Actor.isDead(actor) or actor==data.actor
                or tostring(actor.id)==tostring(data.actor.id) or seen[tostring(actor.id)]
                or not area.cell:isInSameSpace(actor) or not areaTargets.finitePoint(row.point)
                or (row.point-area.center):length()>area.radius
                or not areaTargets.withinRadius(area.center,actor,area.radius) then return false end
            -- Bind the claimed endpoint to this recipient's bounds. Exact
            -- sample equality would reject ordinary movement across the relay.
            return areaTargets.pointBelongsToActor(row.point,actor,balance.destructionAdept.occlusionEndTolerance)
        end)
        if ok and allowed then
            seen[tostring(actor.id)]=true;targets[#targets+1]=row
        end
    end
    local ok,count=pcall(applyArea,data,targets)
    if not ok then debug.print('[Requiem:Projectile] AREA_FAILED | '..tostring(count)) end
    reply(data,ok and count>0 and 'APPLIED' or 'SPENT')
end
function M.expired(event)
    local id=key(event)
    local state=id and pending[id]
    if state and state.query~=true and state.ward~=true then pending[id]=nil;reply(state.data,'MISS') end
end
function M.update(dt)
    if core.isWorldPaused() then return end
    for id,state in pairs(pending) do
        state.remaining=state.remaining-dt
        if state.remaining<=0 then pending[id]=nil;reply(state.data,'MISS') end
    end
end
function M.reset()
    -- In-flight casts are transient across loads. Any restored carrier remains
    -- inert and cannot apply a payload without its local ownership entry.
    pending={}
end
return M
