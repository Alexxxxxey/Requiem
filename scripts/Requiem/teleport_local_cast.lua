-- Shared continuation for existing same-cell teleport spells. No input/animation owner.
local core=require('openmw.core')
local self=require('openmw.self')
local types=require('openmw.types')
local I=require('openmw.interfaces')
local ui=require('openmw.ui')
local debug=require('scripts.Requiem.debug_log')
local L=core.l10n('Requiem')
return function(cfg,interfaceName,eventName,resolver,capture)
    local pending,waiting
    local sequence=0
    local lock
    local function finishLock(success)
        if lock and I.RequiemSpatialTeleport then I.RequiemSpatialTeleport.complete(lock,success) end
        lock=nil
    end
    local function canRelease()
        local gate=I.RequiemSpatialTeleport
        if gate and gate.canUse() then return true end
        ui.showMessage(L('SpatialTeleportCooldownMessage'))
        return false
    end
    local function release(id,empowered)
        if id~=cfg.spellId or cfg.enabled==false then return end
        local gate=I.RequiemSpatialTeleport
        if not gate then return end
        local acquired=gate.acquire()
        if not acquired then return end
        lock=acquired
        sequence=sequence+1
        pending={token=sequence,empowered=empowered==true,origin=self.position,cellId=self.cell.id,aim=capture and capture()}
        waiting=nil
        if I.RequiemSpellNoise then I.RequiemSpellNoise.emitCast(id,empowered==true) end
    end
    local function onFrame()
        if not pending or core.isWorldPaused() then return end
        local cast=pending;pending=nil
        if types.Actor.isDead(self) or not self.cell or cast.cellId~=self.cell.id
            or (self.position-cast.origin):length()>require('scripts.Requiem.balance_config').spatialTeleport.originTolerance then finishLock(false);return end
        local ok,point,reason,details=pcall(resolver,cast.empowered,cast.aim)
        if not ok then reason=tostring(point);point=nil end
        if cfg.debugLogging and debug.enabled() then
            debug.print(string.format('[Requiem:Mysticism:%s] RESOLVE | empowered=%s | safe=%s | method=%s | distance=%s | thickness=%s | pathStatus=%s | pathPoints=%s | pathEndGap=%s | blockedSegment=%s',
                interfaceName,tostring(cast.empowered),tostring(point~=nil),tostring(reason),
                tostring(details and details.distance),tostring(details and details.thickness),tostring(details and details.pathStatus),
                tostring(details and details.pathPoints),tostring(details and details.pathEndGap),tostring(details and details.blockedSegment)))
        end
        if not point then finishLock(false);ui.showMessage(L('TeleportFailed'));return end
        waiting=cast.token
        core.sendGlobalEvent(eventName,{player=self.object,destination=point,origin=cast.origin,cellId=cast.cellId,
            token=cast.token,method=reason,empowered=cast.empowered})
    end
    local function result(data)
        if data.token~=waiting then return end
        waiting=nil
        finishLock(data.success==true)
        if data.success then
            if I.SkillProgression then I.SkillProgression.skillUsed('mysticism',{useType=I.SkillProgression.SKILL_USE_TYPES.Spellcast_Success}) end
        else ui.showMessage(L('TeleportFailed')) end
    end
    local function reset() pending=nil;waiting=nil;finishLock(false) end
    return {interfaceName=interfaceName,interface={release=release,canRelease=canRelease},engineHandlers={onFrame=onFrame,onLoad=reset,onInit=reset},
        eventHandlers={[eventName..'Result']=result}}
end
