Morrowind Requiem v0.96z74h
LIVE TENSION-WRENCH TUNER

This is a temporary developer calibration build for the native Wooden Knife.

When the lockpicking minigame opens, a panel appears on the LEFT:
  Натяжитель DEBUG

Live adjustable parameters:
- X: left/right
- Y: toward/away from the lock face
- Z: up/down
- in-plane angle
- depth inclination
- knife roll
- tip seating depth

Position step:
- 0.10 world-local units

Angle steps:
- in-plane/depth: 2 degrees
- roll: 5 degrees

Every +/- click immediately updates the visible knife and prints one exact line:

[Requiem:LockMinigame] WRENCH TUNE | reason=... |
x=... | y=... | z=... | yaw=... | depth=... | roll=... | seat=...

The "В лог" button prints the final state explicitly and shows a confirmation.
"Сброс" restores the current config defaults.

The tuning state stays alive across multiple lock attempts until the game/script
is restarted, so the user can close/reopen a lock while preserving calibration.

The panel consumes its own mouse input and does NOT move or turn the lockpick.

After the user finds a visually correct pose, send the OpenMW log. The LAST
"WRENCH TUNE" line is enough to bake the exact values into balance_config.lua
and remove the debug tuner.

No lockpicking mechanics, trap mechanics, mesh assets, or durability values changed.
