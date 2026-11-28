Morrowind Requiem v0.84l — VISUAL RECOVERY MOVEMENT RELEASE

Purpose
-------
Keep the visually clean native-speed Power recovery from v0.84k, but remove the excessively long stationary period after a moving Power Attack.

Moving Power
------------
1. Charged hold: captured direction at WALK.
2. Strike: captured direction at WALK.
3. Recovery begins: movement becomes 0.
4. Native visual follow finishes (~0.40 s for the tested 1H sword, ~0.333 s for tested 2H thrust): movement and yaw are released.
5. The original profile mechanical Recovery continues only as an attack-input lock (e.g. 0.90 s 1H / 0.95 s 2H total Recovery target).
6. No second late FINAL_STOP is added in the normal resolved path.

Unchanged
---------
- v0.83 attack timing profiles.
- v0.84k native visual Recovery playback.
- Standing Power remains committed through mechanical Recovery.
- Charge keeps committed sprint through Strike+Recovery and has no final stop.
