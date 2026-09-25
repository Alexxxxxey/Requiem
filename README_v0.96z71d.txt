# Morrowind Requiem v0.96z71d — CAMERA-FACING THROTTLED COLLADA LOCK

Test build focused only on the lockpicking 3D renderer.

Changes from z71c:
- lock plate/cylinder/wrench are oriented from the real camera view instead of player self.rotation;
- fixed native pick transform: Teleport rotation no longer contains a duplicate world translation;
- scene anchor is captured once when the minigame starts;
- plate is teleported only once;
- cylinder/wrench update only while the lock angle changes;
- pick updates only on mouse movement / pressure shake;
- world-space scene updates are capped at 15 Hz instead of issuing up to four teleports every render frame;
- lockpicking rules, durability, tool selection and perk gates are unchanged.

Expected log markers:
[Requiem:LockMinigameGlobal] READY | v0.96z71d | CAMERA-FACING THROTTLED COLLADA
[Requiem:LockMinigame] PLAYER READY | v0.96z71d | CAMERA-FACING THROTTLED COLLADA
