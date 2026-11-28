Morrowind Requiem v0.96z71l — PICK ANIMATIONS + TENSION WRENCH

Base: v0.96z71k (real native Lockpick items + safe DAE lock).

Changes:
- Restored visible lockpick shake while the cylinder is blocked at a wrong pick angle.
- Lockpick now slides into the keyway at minigame start instead of appearing directly at the final pose.
- When a pick breaks and a replacement exists, the broken native pick falls downward/spins briefly, is removed, then the replacement native pick slides into the keyway.
- Restored a separate tension wrench visual. It rotates with the cylinder while the pick remains independently positioned.
- DAE lock body is retained. Cylinder and wrench use the z71i-style remote tiny collision proxy; no camera mutation/player teleport workaround is used.
- All pick visuals remain the actual Lockpick inventory objects, preserving native models/textures/replacers.

Developer-facing timing/tuning constants are in scripts/Requiem/balance_config.lua:
  pickInsertSeconds = 0.34
  pickInsertDistance = 2.20
  breakDropSeconds = 0.30
  breakDropDistance = 3.25
  breakDropSideDistance = 0.45
  breakDropSpinDegrees = 75
  replacementGapSeconds = 0.08
  strainShakeDistance = 0.22
  strainShakeDegrees = 1.8
  strainShakeHz = 18

Test focus:
1. Minigame entry: pick should visibly slide into the lock.
2. Wrong angle + held turn: pick should visibly rattle while pressure/durability logic continues.
3. Pick break with spare picks: broken pick should fall, then the new native pick should slide in.
4. Tension wrench should be visible below/in the keyway and turn with the cylinder.
5. Confirm player displacement remains 0 and no exterior slowdown returns.
