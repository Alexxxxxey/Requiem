Morrowind Requiem v0.96z39 - RANGED BALLISTICS I

Changes
- First ranged ballistics pass for bows and crossbows.
- fProjectileMinSpeed: 400 (vanilla) -> 960.
- fProjectileMaxSpeed: 3000 (vanilla) -> 7200.
- Faster projectiles naturally produce a much flatter trajectory while retaining OpenMW native collision and gravity.
- Partial bow draws still use the engine speed ramp; fully drawn shots reach the high end.
- Thrown-weapon projectile speed is intentionally unchanged.
- All tuning is centralized in balance_config.lua under combat.rangedBallistics.

OpenMW 0.51 limitation
- Physical arrow/bolt velocity and gravity are not exposed per projectile to Lua.
- OpenMW applies physical-projectile gravity internally, so separate Light/Heavy or ammo-material trajectory curves cannot be implemented safely without engine support.
- This build therefore changes only the global bow/crossbow projectile speed GMSTs.

Test
- Compare a weak bow draw and a full bow draw at medium/long distance.
- Compare full-draw aim compensation against v0.96z38: much less vertical lead should be required.
- Check the log for [Requiem:RangedBallistics] ACTIVE and values 960 / 7200.
