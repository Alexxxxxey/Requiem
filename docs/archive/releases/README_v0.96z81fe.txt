Morrowind Requiem v0.96z81fe
REAL reflected projectile for OpenMW 0.51

Corrected design:
- Native Reflect 100% is NOT the damage source. It is only a low-level interception/detection workaround for OpenMW 0.51, which exposes no vanilla magic projectile hit hook to Lua.
- When OpenMW reflects a hostile vanilla Target spell back onto its caster, Requiem immediately removes that reflected ActiveSpell and rolls back any immediate health damage observed in the same probe interval.
- WardPower is then consumed by the original spell power.
- If WardPower is sufficient, Requiem launches the original spell as a REAL SFP projectile from the player, in the player's current crosshair direction.
- The return projectile is not homing. The player can miss. Only a collision by this projectile applies the reflected spell payload.
- If WardPower is insufficient, the ward breaks and the original spell is applied to the player through SFP as an unreflectable pass-through.

Expected successful debug flow:
  NATIVE REFLECT PROBE PRIMED
  NEW ACTIVE SPELL ... selfCaster=true ...
  NATIVE REFLECT INSTANCE CANCEL ... removed=true
  [optional] NATIVE REFLECT HEALTH ROLLBACK ...
  WARD POWER HIT ... result=REFLECT
  REFLECT | spell=... launch=true ...
  VANILLA REAL RETURN | ... launched=true | aimControlled=true

No per-target veto is used for the return projectile anymore: it is the actual gameplay projectile.
