Morrowind Requiem v0.96z71p — SEPARATE 3D TENSION WRENCH INSERT + DUAL SHAKE

Changes from z71o/z71n:
- deterministic upright zero pose for the lock/keyway;
- tension wrench is a separate 3D world object;
- initial tension-wrench insertion animation (from below + slightly outward);
- initial pick + wrench insertion runs together before input unlocks;
- wrong-angle pressure shakes both the pick and the tension wrench;
- wrench shake uses smaller amplitude than pick shake;
- first blocked rotor update does not overwrite the wrench shake;
- broken-pick falling cleanup retained;
- native Lockpick visuals retained;
- lockpicking audio retained.

Developer-facing tuning in scripts/Requiem/balance_config.lua:
- wrenchInsertSeconds = 0.32
- wrenchInsertDistance = 2.30
- wrenchInsertOutwardDistance = 0.70
- wrenchStrainShakeDegrees = 1.15
- wrenchStrainShakeDistance = 0.075

Expected log markers:
[Requiem:LockMinigameGlobal] READY | v0.96z71p
[Requiem:LockMinigame] PLAYER READY | v0.96z71p
[Requiem:LockMinigame] TOOLS INSERT END | ... | wrench=separate-3d

Regression checks:
1. Keyway starts in the same upright zero orientation every attempt.
2. Wrench is clearly separate from the cylinder and visible before/while turning.
3. At minigame start wrench visibly enters the lower keyway instead of popping in.
4. Wrong pick angle makes both tools chatter, but cylinder itself remains stable at its mechanical stop.
5. Broken picks fall and disappear; no orphan Lockpick objects remain after closing.
6. Player displacement remains 0.
