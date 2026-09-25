Morrowind Requiem v0.96z71i — PLAYER-SAFE REMOTE-COLLISION LOCK SCENE

Changes from z71h:
- The selected native lockpick/Skeleton Key NIF is no longer instantiated as a world Activator. Native item meshes can carry collision close to the player camera/capsule.
- Added Requiem-owned `meshes/Requiem/security/lockpick_visual.dae` for the temporary 3D pick visual. Inventory record/quality/condition are still authoritative for mechanics.
- Plate, rotor and pick now use explicit tiny collision proxies translated far away from the visible lock scene, so no collision body should overlap or push the player.
- Retains Activator records to avoid Static exterior-navmesh behavior.
- Retains the 0.08 s Interface settle, event-driven pick/rotor updates, and 0.45 s Skyrim-style success hold.
- Added PLAYER SESSION DRIFT diagnostics while the minigame is open. This is diagnostic only: Requiem never moves/restores the player.

Expected debug markers:
- VISUAL RECORDS ... pick=Generated:...
- PICK VISUAL SPAWN ... safeModel=meshes/Requiem/security/lockpick_visual.dae ... collision=REMOTE_PROXY
- PLAYER SESSION DRIFT ... only if the actor actually moves during the minigame
- PLAYER PRE-CLOSE / PLAYER POST-CLOSE
