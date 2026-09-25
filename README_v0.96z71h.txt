Morrowind Requiem v0.96z71h — ACTIVATOR EXTERIOR-SAFE LOCK SCENE

Changes from z71g:
- Lock plate, rotor and selected native-model pick are generated as Activator records, matching Skyrim-Inspired Lockpicking (its sl_lock/sl_lock_case are ACTI), rather than Static records. This avoids treating the temporary lock scene as static exterior navmesh geometry.
- Interface/camera settle delay: 0.08 s before the scene anchor is captured/spawned, removing the first-mouse stale-anchor jump.
- Successful turn now visibly reaches exact 90 degrees and holds for 0.45 s before unlock/removal.
- Requiem still never owns/restores the camera or teleports the player.
- Existing Security perks, tool selection and pressure durability are unchanged.

Debug markers:
- SCENE READY ... settle=0.080s
- SUCCESS HOLD BEGIN ... hold=0.450s
- SUCCESS HOLD END
- VISUAL RECORDS / SCENE SPAWN / PICK VISUAL SPAWN
