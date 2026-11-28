---@omw-context local
-- Victim-local application for the shared Healing Touch concentration owner.
-- Only the targeted actor writes its own Health and owns its healing particles.
local self=require('openmw.self')
local core=require('openmw.core')
local types=require('openmw.types')
local animation=require('openmw.animation')
local healing=require('scripts.Requiem.restoration_healing')
local auraFamily=require('scripts.Requiem.restoration_aura_state')

local VFX_ID='requiem_restoration_healing_touch_particles'
local AURA_VFX_ID='requiem_restoration_healing_actor_particles'
local activeToken,activeCaster,visual,elapsed,reported
local stoppedToken,stoppedCaster
local auraState=auraFamily.new(self)
local auraVisual=false
local function playerActor()
    return types.Player and types.Player.objectIsInstance
        and types.Player.objectIsInstance(self)==true
end
local function removeAuraVisual()
    if auraVisual then pcall(animation.removeVfx,self,AURA_VFX_ID) end
    auraVisual=false
end
local function showAuraVisual()
    if playerActor() or not auraState.active() or not healing.canReceiveHealing(self) then
        removeAuraVisual();return
    end
    if auraVisual then return end
    local effect=core.magic.effects.records.restorehealth
    local ok,record=pcall(types.Static.record,effect and effect.hitStatic or '')
    if ok and record and record.model and record.model~='' then
        auraVisual=pcall(animation.addVfx,self,record.model,{
            loop=true,vfxId=AURA_VFX_ID,
            particleTextureOverride=tostring(effect.particle or ''),
        })
    end
end
local function clear()
    if visual then pcall(animation.removeVfx,self,VFX_ID) end
    activeToken=nil;activeCaster=nil;visual=false;elapsed=0;reported=false
end
local function showVisual()
    if visual then return end
    local effect=core.magic.effects.records.restorehealth
    local static=effect and effect.hitStatic
    local ok,record=pcall(types.Static.record,static or '')
    if ok and record and record.model and record.model~='' then
        visual=pcall(animation.addVfx,self,record.model,{
            loop=true,vfxId=VFX_ID,
            particleTextureOverride=tostring(effect.particle or ''),
        })
    end
end
local function tick(data)
    if not data or not data.caster or not data.token or
        (stoppedCaster==data.caster and stoppedToken and tonumber(data.token) and data.token<=stoppedToken)
        or not healing.canReceiveHealing(self) then
        clear();return
    end
    if activeToken~=data.token or activeCaster~=data.caster then clear() end
    activeToken=data.token;activeCaster=data.caster;elapsed=0
    local restored,stamina=healing.apply(self,data.amount,data.respiteEnabled==true)
    showVisual()
    if (restored>0 or stamina>0) and not reported then
        local ok=pcall(function() data.caster:sendEvent('RequiemRestorationTouchApplied',
            {token=data.token,target=self.object}) end)
        if ok then reported=true end
    end
end
local function stop(data)
    if data and data.token==activeToken and data.caster==activeCaster then
        stoppedToken,stoppedCaster=data.token,data.caster
        clear()
    end
end
local function update(dt)
    if not playerActor() then auraState.update(dt);showAuraVisual() end
    if not activeToken or (core.isWorldPaused and core.isWorldPaused()) then return end
    if not healing.canReceiveHealing(self) then clear();return end
    elapsed=elapsed+math.max(0,tonumber(dt) or 0)
    if elapsed>.35 then clear() end -- lost caster/interrupt safety net
end
return {
    eventHandlers={RequiemRestorationTouchTick=tick,RequiemRestorationTouchStop=stop,
        RequiemHealingAuraApplied=function(data)
            if not playerActor() and data and auraFamily.definition(data.spellId) then
                auraState.applied(data.spellId,data.power);showAuraVisual()
            end
        end},
    engineHandlers={onInit=function()clear();stoppedToken,stoppedCaster=nil,nil;auraState.load(nil);removeAuraVisual() end,
        onSave=function()return {state=playerActor() and nil or auraState.save()} end,
        onLoad=function(saved)clear();stoppedToken,stoppedCaster=nil,nil;removeAuraVisual();
            auraState.load(saved and saved.state) end,
        onInactive=function()clear();stoppedToken,stoppedCaster=nil,nil;removeAuraVisual() end,onUpdate=update},
}
