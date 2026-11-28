---@omw-context local
-- Stateless native pickup observer; only issued mining references have receipts.
local core=require('openmw.core')
local self=require('openmw.self')
local types=require('openmw.types')
local function ready()
    core.sendGlobalEvent('RequiemMiningRewardReady',{itemId=self.id})
end
return {engineHandlers={onInit=ready,onLoad=ready,onActivated=function(actor)
    if not types.Player.objectIsInstance(actor) then return end
    core.sendGlobalEvent('RequiemMiningPickup',{itemId=self.id,actor=actor,
        beforeCount=types.Actor.inventory(actor):countOf(self.recordId)})
end}}
