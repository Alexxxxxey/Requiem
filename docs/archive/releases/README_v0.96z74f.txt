Morrowind Requiem v0.96z74f
NATIVE KNIFE WRENCH DEPTH-ANGLE FIX

Problem in z74e
---------------
The Wooden Knife visually lay almost parallel to the lock face.

Cause
-----
The native knife's long/working axis is local +X.
The previous transform only applied Y and X rotations.
Rotating around X does not change the +X axis at all, and the small Y rotation
only moved it within the lock-face plane. The knife therefore had essentially
no inward face-normal component.

Fix
---
The wrench now gets a Z-axis depth tilt computed from the SAME geometry that
defines the lockpick's insertion angle:

    depth angle = atan2(pick plane depth, pick orbit radius)

With the current values:
- pick plane depth = 20 - 16 = 4
- pick orbit radius = 2.65
- inclination ~= 56.5 degrees into the lock

The knife root is also moved in front of the plate (local Y = +2.35), so the
model visibly crosses the keyhole plane rather than starting behind it.

This should make the knife read as an inserted tool at roughly the same angle
as the lockpick.

No mechanics, trap logic, sweet spots, durability or mesh assets changed.
