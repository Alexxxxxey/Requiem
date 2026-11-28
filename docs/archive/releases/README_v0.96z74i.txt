Morrowind Requiem v0.96z74i
LIVE WRENCH TUNER CONFIG-PATH FIX

Why z74h showed no panel
------------------------
The debug flag was accidentally placed here:

    minigame.visuals.wrenchLiveTuning = true

but the player script checks:

    minigame.wrenchLiveTuning

So the tuner was cleanly treated as disabled: no panel, no WRENCH TUNE log lines,
and no live movement.

Fix
---
The flag now lives directly under minigame:

    minigame.wrenchLiveTuning = true

Additional debug lines:
- WRENCH TUNER CONFIG | enabled=true
- WRENCH TUNER BUILD | enabled=true
- WRENCH TUNE | ...

Expected UI:
A left-side panel named "Натяжитель DEBUG" with +/- controls for X/Y/Z, in-plane
angle, depth tilt, roll and seating depth.

No gameplay or 3D asset changes in this build.
