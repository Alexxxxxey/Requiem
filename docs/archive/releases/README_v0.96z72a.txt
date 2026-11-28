Morrowind Requiem v0.96z72a

True keyhole aperture pass.

The previous lock face only painted a dark keyhole shape on top of a solid rotor, so tools could never visually look inserted: they were always rendered in front of an unbroken cylinder face.

Changes:
- Rebuilt lock_cylinder_safe.dae and lock_rotor.dae with a genuine open center.
- Added a real upper circular chamber and a continuous lower slot.
- Added a recessed dark cavity behind the opening.
- Pick orbit target moved to the center of the new upper circular chamber.
- Normal pick and Skeleton Key planes moved closer to the lock so the shafts actually pass through the aperture.
- Tension wrench is placed behind the rotor face and in front of the cavity, so the face geometry can occlude it and sell insertion into the lower slot.
- Non-inverted controls preserved.

No gameplay/balance rules changed.
