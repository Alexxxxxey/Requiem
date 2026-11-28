---@omw-context player
-- Hold native Rest closed until GLOBAL has checked live rental/quest globals.
-- Both furniture and regeneration consult this same admission owner.
local self=require('openmw.self')
local core=require('openmw.core')
local I=require('openmw.interfaces')
local ui=require('openmw.ui')
local types=require('openmw.types')
local cfg=require('scripts.Requiem.balance_config').propertyRest
local catalog=require('scripts.Requiem.property_catalog')
local L=core.l10n('Requiem')
local serial,pending,approved=0,nil,nil
local Rest=I.UI.MODE.Rest
local function invalidate()serial=serial+1;pending,approved=nil,nil end
local function cancel()
    invalidate()
    if I.RequiemBed then I.RequiemBed.finishAdmission() end
end
local function check(target)
    if not cfg.enabled then return true end
    if not target and (not self.cell or self.cell.isExterior
        or catalog.lookup(self.cell.id).restPolicy~='RESTRICTED') then return true end
    if approved and approved.target==target and approved.cell==self.cell then return true end
    if pending and pending.target==target and pending.cell==self.cell then
        I.UI.removeMode(Rest)
        return false
    end
    serial=serial+1
    pending={token=serial,target=target,cell=self.cell}
    approved=nil
    -- Queue removal before restoring the bed owner's native widget mask.
    I.UI.removeMode(Rest)
    core.sendGlobalEvent('RequiemPropertyRestCheck',{
        token=serial,player=self.object,target=target,cellId=self.cell and self.cell.id})
    return false
end
return {interfaceName='RequiemPropertyRest',interface={check=check,cancel=cancel},
    engineHandlers={onLoad=invalidate,onInactive=invalidate},
    eventHandlers={UiModeChanged=function(data)
        if data.newMode==Rest then
            if I.UI.getMode()==Rest then check(data.arg) end
        elseif data.newMode then invalidate()
        elseif data.oldMode==Rest and not pending then approved=nil end
    end,RequiemPropertyRestResult=function(data)
        local request=pending
        if not request or data.token~=request.token then return end
        pending=nil
        if I.RequiemBed then I.RequiemBed.finishAdmission() end
        if request.cell~=self.cell or I.UI.getMode() or types.Actor.isDead(self) then return end
        local target=request.target
        if target and (not target:isValid() or target.cell~=self.cell or target.enabled==false) then return end
        if not types.Player.getControlSwitch(self,types.Player.CONTROL_SWITCH.Controls)
            and not (I.RequiemBed and I.RequiemBed.isUsingBed())
            and not (I.RequiemChair and I.RequiemChair.isSeated()) then return end
        if not data.allowed then ui.showMessage(L(data.reason));return end
        approved=request
        -- The bed owner masks only first entry, where it consumes Rest for
        -- furniture movement; its already-lying/native routes need the chooser.
        if request.target and I.RequiemBed then I.RequiemBed.prepareAdmission(request.target) end
        I.UI.addMode(Rest,{target=request.target})
    end}}
