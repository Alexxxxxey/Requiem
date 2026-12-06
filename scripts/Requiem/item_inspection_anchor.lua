---@omw-context local
-- The socket rotates and scales the model without adding its world collision,
-- item scripts or ownership to the scene.
local animation=require('openmw.animation')
local self=require('openmw.self')
local pending
local function attach()
    if not pending or not self.cell then return end
    local ok,err=pcall(animation.addVfx,self,pending.model,{boneName='InspectionSocket',
        vfxId='RequiemItemInspection',loop=true,useAmbientLight=true})
    if not ok then
        print('[Requiem:ItemInspection] '..tostring(err))
        pending.player:sendEvent('RequiemInspectionFailed',pending.serial)
    end
    pending=nil
end
return {engineHandlers={
    onInit=function(data)
        pending=data
        if animation.hasAnimation(self) then attach() end
    end,
    onActive=attach,
}}
