-- Compatibility shim for Delayed Restock's player/settings script.
print = require('scripts.Requiem.debug_log').print

return { engineHandlers = { onInit = function()
    print('[Requiem:RestockCompat] Delayed Restock player script suppressed; settings are owned by Requiem balance_config.lua.')
end } }
