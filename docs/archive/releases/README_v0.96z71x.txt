Morrowind Requiem v0.96z71x

Corrective alignment pass after z71w:
- Removed the experimental model-tip offset math that made the wrench orbit far behind the lock and displaced Skeleton Key.
- Re-centred the circular keyhole chamber on the stable lock/pick axis used by the accepted native-pick renderer.
- Rebuilt native pick placement in lock-local coordinates for deterministic orientation instead of world-axis roll.
- Added a special Skeleton Key presentation scale (0.22) and pick plane distance (14.40) because its native mesh is much larger than ordinary picks.
- Broad face of native flat pick/key models is rolled toward the camera deterministically to avoid the side-on presentation.
- Calibrated the vanilla Wooden Knife wrench around its half-length: object centre X=-3.50, lower-slot Z=-0.98, no extra yaw. Its tip should stay near the lower slot while the rotor turns.
- Coalesced repeated native-pick teleports through global onUpdate to avoid OpenMW's "already in the process of teleporting" flood.
- Mechanics unchanged.
