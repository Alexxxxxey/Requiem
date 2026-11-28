---@omw-context local
local self = require('openmw.self')
local core = require('openmw.core')
local function register()
    core.sendGlobalEvent('RequiemNormalizationCarrierRegistered',{item=self.object})
end
return {engineHandlers={onInit=register,onLoad=register,onActive=register}}
