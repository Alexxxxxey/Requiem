---@omw-context local
-- Post-native-action signal only; never activates/transfers items or commits crimes.
local core=require('openmw.core')
local self=require('openmw.self')
local types=require('openmw.types')
return {engineHandlers={onActivated=function(actor)
    if not types.Player.objectIsInstance(actor) then return end
    -- Standard pickup copies into inventory and clears the original count
    -- before this callback. Reading a book alone leaves the original intact.
    if self.count~=0 then return end
    -- The global receiver owns the debug flag; each item stays free of full config.
    core.sendGlobalEvent('RequiemPropertyPickupConfirm',{item=self.object,player=actor})
end}}
