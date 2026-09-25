-- Compatibility shim for "Delayed Restock - No More Instantly Restocking Merchants".
-- When that mod remains enabled before Requiem, Requiem's later VFS path wins and
-- prevents two independent restock authorities from mutating merchant inventory.
print = require('scripts.Requiem.debug_log').print

local logged = false
local function logOnce()
    if not logged then
        logged = true
        print('[Requiem:RestockCompat] Delayed Restock global authority suppressed; RequiemRestock is active.')
    end
end
return {
    interfaceName = 'Restock',
    interface = {
        emergencyReset = function() logOnce() end,
        setDelayDays = function() logOnce() end,
        showStatus = function() logOnce() end,
    },
    engineHandlers = { onInit = logOnce },
}
