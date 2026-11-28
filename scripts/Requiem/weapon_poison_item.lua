---@omw-context local
-- Token follows protected originals; isolated records also resolve before callbacks.
-- Charges are global-owned: loading an old item projection cannot refill the poison.
local self = require('openmw.self')
local core = require('openmw.core')
local token,pendingRecordId
local function register()
    if token then core.sendGlobalEvent('RequiemPoisonItemRegistered', {item=self.object, token=token})
    elseif pendingRecordId then core.sendGlobalEvent('RequiemPoisonPendingWeaponRegistered',{item=self.object}) end
end
return {
    engineHandlers = {
        onInit = function(data) token=data and data.token;pendingRecordId=data and data.pendingRecordId;register() end,
        onLoad = function(saved, init) token=saved and saved.token or init and init.token;pendingRecordId=saved and saved.pendingRecordId or init and init.pendingRecordId;register() end,
        onSave = function() return {token=token,pendingRecordId=pendingRecordId} end,
        onActive = register,
    },
}
