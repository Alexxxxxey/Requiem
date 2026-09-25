Morrowind Requiem v0.96z74k
FINAL KNIFE POSITION + NEW LOCK CYLINDER MODEL

Based on v0.96z74j.

Knife / tension-wrench transform frozen from the final live-tuner values
confirmed in openmw(20260913-170320).log:
  x = 1.60
  y = 2.15
  z = -0.82
  yaw = -22.0 deg
  depth = 0.0 deg
  roll = -105.0 deg
  seat = -0.05

Changes:
- copied the final knife transform into developer balance_config constants;
- disabled the live wrench position tuner;
- removed tuner UI creation and tuner startup/overlay logging from normal runtime;
- replaced meshes/Requiem/security/lock_cylinder_safe.dae with the user-provided final DAE model.

Lock/trap gameplay mechanics are unchanged.
