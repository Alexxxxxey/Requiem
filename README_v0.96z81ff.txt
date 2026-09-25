Morrowind Requiem v0.96z81ff

Fix for z81fe vanilla reflection path.

The z81fe log showed an exact runtime error:
  attempt to call global 'sourceHasHostileTargetEffect' (a nil value)

That helper was referenced by probeNativeReflections but was accidentally omitted
from the packaged script, so the reflection probe crashed on every candidate spell
before it could launch the return projectile.

z81ff:
- restores sourceHasHostileTargetEffect()
- uses Target-range presence as the robust OpenMW 0.51 classification gate
- leaves WardPower, aim-required real SFP return projectile, HUD, VFX, break,
  stagger, lockout and Mysticism classification unchanged

Expected successful path:
  NEW ACTIVE SPELL ... selfCaster=true | hostileTarget=true
  WARD POWER HIT ...
  VANILLA REAL RETURN ... launched=true
