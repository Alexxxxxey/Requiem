Morrowind Requiem v0.96z81fc

OpenMW 0.51 native Reflect fallback revision.

Changes:
- The hidden 100% Reflect guard is now a real Ability while Shalidor's Mirror is held.
- The player script adds/removes it through Actor.spells(), rather than repeatedly injecting a short temporary active spell.
- Added explicit native Reflect magnitude diagnostics:
  NATIVE REFLECT ABILITY ADD ...
  NATIVE REFLECT GUARD | magnitude=...
- Nearby actors are inspected for newly active spells while Reflect is held. This no longer assumes OpenMW changes the caster field to the player after reflection.

Expected key line while holding:
  NATIVE REFLECT GUARD | reason=ensure | magnitude=100.0

If an atronach's vanilla spell is actually reflected, a nearby-spell line should appear on the atronach around the impact.

WardPower accounting for native 0.51 projectiles is still not enabled until this engine path is verified.
