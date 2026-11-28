Morrowind Requiem v0.96z81fg

Fix: reflected AoE projectile spells are now allowed.

The z81ff log proved that the vanilla Fire Atronach spell Firebloom was:
- detected as a reflected spell,
- native reflected instance cancelled,
- WardPower consumed (200 -> 187),
but the real return projectile was blocked by:
  SKIP | spell=firebloom | reason=aoe-unsupported

z81fg changes:
- reflectChannel.allowAoE = true
- reflected projectile keeps the source spell's own original area
- no homing: it still flies in the player's current aim direction
- damage/effects are still applied only if the returned SFP projectile actually hits/detonates

All accepted HUD/VFX/WardPower/break behavior remains unchanged.
