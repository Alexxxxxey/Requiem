---@omw-context global
-- Morrowind Requiem v0.96z81bi — native food consumption mode.
--
-- Food INGR records now receive an inert requiem_food_marker at LOAD time.
-- OpenMW therefore consumes them normally and fires player onConsume. The
-- player-local Requiem food system applies nutrient effects/poisoning there.
-- No ItemUsage handler is installed here: this deliberately lets other mods
-- (notably Sun's Dusk) observe the same native consumption event.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

if requiemDebugEnabled() then print('[Requiem:FoodUsage] NATIVE onConsume MODE READY | no manual remove | cross-mod consumption visible') end
return {}
