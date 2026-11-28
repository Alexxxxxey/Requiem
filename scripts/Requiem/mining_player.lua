---@omw-context player
-- Prefer Impact Effects public confirmed-object contacts when enabled.
-- Otherwise use our own collision/visible contact at the melee hit key.
local core=require('openmw.core')
local self=require('openmw.self')
local types=require('openmw.types')
local I=require('openmw.interfaces')
local nearby=require('openmw.nearby')
local camera=require('openmw.camera')
local async=require('openmw.async')
local util=require('openmw.util')
local ui=require('openmw.ui')
local storage=require('openmw.storage')
local cfg=require('scripts.Requiem.balance_config').mining
local rules=require('scripts.Requiem.mining_rules')
local L=core.l10n('Requiem')
local serial,lastHit,epoch=0,-math.huge,0
local requested,warned=false,false
local impactSettings=storage.playerSection('Settings_impacteffects')
local registeredImpact,pendingImpact=nil,nil
local function usingImpact()
    local interface=I.impactEffects
    return interface and type(interface.addHitObjectHandler)=='function'
        and impactSettings:get('enable')==true
end
local function enabled() return rules.available(core,cfg) end
local function pick()
    local item=types.Actor.getEquipment(self,types.Actor.EQUIPMENT_SLOT.CarriedRight)
    if item and types.Weapon.objectIsInstance(item) and rules.pickaxe(item.recordId) then return item end
end
local function impactKey(group,key)
    return rules.hitKey(group,tostring(key or ''):gsub(' min hit$',' hit'))
        and tostring(key or ''):match(' min hit$')~=nil
end
local function observeImpact(object,var,res)
    local token=pendingImpact
    pendingImpact=nil -- one public contact callback consumes one eligible swing
    if not token or not usingImpact() or not enabled() or core.isWorldPaused()
        or token.epoch~=epoch or core.getSimulationTime()-token.time>cfg.impactContactWindowSeconds
        or not token.weapon:isValid() or pick()~=token.weapon
        or types.Actor.getStance(self)~=types.Actor.STANCE.Weapon or types.Actor.isDead(self)
        or not object or not object:isValid() or not types.Container.objectIsInstance(object)
        or not rules.material(object.recordId) or not res or not res.hit
        or res.hitObject~=object or not var or not var.hitPos
        or (var.hitPos-self:getBoundingBox().center):length()>cfg.hitReach then return end
    local now=core.getSimulationTime()
    if now-lastHit<cfg.duplicateHitSeconds then return end
    lastHit=now;serial=serial+1
    core.sendGlobalEvent('RequiemMiningHit',{actor=self.object,target=object,
        weapon=token.weapon,position=var.hitPos,sequence=serial})
    -- Pure observer: never return false or change noSound/noVfx/material.
end
local function registerImpact()
    local interface=I.impactEffects
    if interface and type(interface.addHitObjectHandler)=='function' and registeredImpact~=interface then
        interface.addHitObjectHandler(observeImpact)
        registeredImpact=interface
    end
end
registerImpact()
local function onKey(group,key)
    if usingImpact() then
        -- Impact Effects 1.8b traces at min hit. Capture the actual weapon there;
        -- only its later confirmed-object callback can award mining progress.
        if impactKey(group,key) then
            pendingImpact=nil
            if enabled() and not core.isWorldPaused()
                and types.Actor.getStance(self)==types.Actor.STANCE.Weapon and not types.Actor.isDead(self) then
                local weapon=pick()
                if weapon then pendingImpact={weapon=weapon,epoch=epoch,time=core.getSimulationTime()} end
            end
        end
        return -- Never run two contact authorities for the same swing.
    end
    pendingImpact=nil
    if not enabled() or core.isWorldPaused() or not rules.hitKey(group,key)
        or types.Actor.getStance(self)~=types.Actor.STANCE.Weapon
        or types.Actor.isDead(self) then return end
    local weapon=pick()
    if not weapon then return end
    local now=core.getSimulationTime()
    if now-lastHit<cfg.duplicateHitSeconds then return end
    lastHit=now
    local direction=camera.viewportToWorldVector(util.vector2(0.5,0.5))
    local view=camera.getPosition()
    local aim=nearby.castRay(view,view+direction*(cfg.hitReach+camera.getThirdPersonDistance()),{ignore=self})
    if not aim.hit or not aim.hitObject or not rules.material(aim.hitObject.recordId) then return end
    local origin=self:getBoundingBox().center
    local delta=aim.hitPos-origin
    if delta:length()==0 then return end
    local finish=origin+delta:normalize()*cfg.hitReach
    local contact=nearby.castRay(origin,finish,{ignore=self})
    local target=contact.hitObject
    if not contact.hit or target~=aim.hitObject or not types.Container.objectIsInstance(target) then return end
    serial=serial+1
    local sequence,generation=serial,epoch
    -- Rendering rays must be asynchronous outside input/onFrame handlers.
    nearby.asyncCastRenderingRay(async:callback(function(visible)
        if generation~=epoch or usingImpact() or not enabled() or core.isWorldPaused()
            or not target:isValid() or not weapon:isValid() or pick()~=weapon
            or types.Actor.isDead(self) or not visible.hit or visible.hitObject~=target then return end
        core.sendGlobalEvent('RequiemMiningHit',{actor=self.object,target=target,
            weapon=weapon,position=contact.hitPos,sequence=sequence})
    end),origin,finish,{ignore=self})
end
I.AnimationController.addTextKeyHandler('',onKey)
local function requestTest(manual)
    if not enabled() then return end
    local test=cfg.testVein
    local yaw=self.rotation:getYaw()
    local position=self.position+util.vector3(math.sin(yaw),math.cos(yaw),0)*test.forwardDistance
    local ray=nearby.castRay(position+util.vector3(0,0,test.groundProbeHeight),
        position-util.vector3(0,0,test.groundProbeDepth),{ignore=self,
            collisionType=nearby.COLLISION_TYPE.World+nearby.COLLISION_TYPE.HeightMap})
    if not ray.hit then ui.showMessage(L('MiningTestNoGround'));return end
    core.sendGlobalEvent('RequiemMiningTestVein',{actor=self.object,
        position=ray.hitPos+util.vector3(0,0,test.groundOffset),manual=manual==true})
end
local function onUpdate()
    registerImpact() -- Impact Effects may appear later in the content order.
    if cfg.enabled and not enabled() and not warned then
        warned=true;ui.showMessage(L('MiningSimplyMiningConflict'))
    end
    if not requested and enabled() and cfg.testVein.enabled and not core.isWorldPaused() then
        requested=true;requestTest()
    end
end
return {
    engineHandlers={onUpdate=onUpdate,
        onLoad=function() pendingImpact=nil;epoch=epoch+1;serial=0;lastHit=-math.huge;requested=false;warned=false end,
        onConsoleCommand=function(_,command)
            local value=tostring(command or ''):lower():gsub('^%s+',''):gsub('%s+$',''):gsub('^lua%s+','')
            if value=='rqmining' then requestTest(true) end
        end},
    eventHandlers={RequiemMiningNotice=function(data)
        ui.showMessage(L(data.key,data.values or {}))
    end},
}
