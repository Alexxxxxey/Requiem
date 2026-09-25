Morrowind Requiem v0.96z74g
NATIVE KNIFE TIP DIRECTION FIX

z74f problem
------------
The knife had the right kind of depth inclination, but its pointed blade tip
faced the camera.

Cause
-----
The vanilla Wooden Knife's pointed end is on local -X.
z74f treated local +X as the tip and aimed +X into the lock.

Fix
---
- flip the knife's long axis by 180 degrees around the same insertion plane;
- local -X (the actual blade tip) now points INTO the keyway;
- insertion/seat translation is also changed from +X to -X.

The inclination magnitude is unchanged, so it should still sit at roughly the
same depth angle as the lockpick; only the knife's forward/back direction is
corrected.

No gameplay mechanics or mesh assets changed.
