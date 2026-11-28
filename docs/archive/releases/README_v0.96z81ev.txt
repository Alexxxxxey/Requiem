Morrowind Requiem v0.96z81ev
WardPower HUD event-bridge fix.

Fix:
- OpenMW global script interfaces are not visible directly to player/local scripts.
- Reflect global runtime now sends RequiemWardPowerHudState events to the player.
- ward_power_hud.lua consumes those events and displays the semicircle.
- Added HUD READY and STATE diagnostics.

Expected log:
[Requiem:WardPowerHUD] READY | segments=17/17 ...
[Requiem:WardPowerHUD] STATE | active=true | provider=reflect | power=.../200.0
