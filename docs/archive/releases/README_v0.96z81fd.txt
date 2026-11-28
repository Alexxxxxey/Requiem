Morrowind Requiem v0.96z81fd
Visible return projectile for OpenMW 0.51 native Reflect

Goal:
When native OpenMW Reflect sends a vanilla spell back to its caster, also show a real
projectile flying from the player back to that caster.

Implementation:
- Keeps native Reflect 100% Ability as the actual vanilla reflection mechanism.
- Baselines nearby actors' active spells when Shalidor's Mirror starts.
- Detects a newly appearing harmful Target spell on its own original caster
  (OpenMW 0.51's observable reflection signature).
- Re-emits that same spell through Spell Framework Plus from the player's camera
  position toward the original caster, so the return flight is visible.
- The SFP return copy is presentation-only:
  forcedEffects={} plus a short per-target SFP veto prevents duplicate damage.
- Area is forced to 0 for the presentation copy to avoid duplicate AoE.
- Existing SFP-native Reflect path remains unchanged.

Expected debug:
  NATIVE REFLECT PROBE PRIMED
  NEW ACTIVE SPELL | target=atronach_flame | spell=firebloom | ... selfCaster=true | hostileTarget=true ...
  VANILLA RETURN PROJECTILE | spell=firebloom | target=atronach_flame | launched=true ...
  NATIVE RETURN VISUAL VETO | target=atronach_flame | remaining=0
