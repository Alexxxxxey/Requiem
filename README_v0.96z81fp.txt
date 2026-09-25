Morrowind Requiem v0.96z81fp
AIMED TELEPORT - VERY LONG RANGE TEST

Changed:
- Aimed Teleport max ray distance: 2200 -> 20000 world units
- Approximate range: ~30.4 m -> ~276.2 m
- All landing safety rules remain unchanged.
- Failure logs now include maxDistance for easier diagnosis.

Important implementation limits:
1. castRenderingRay has no mod-side 2200-unit hard limit; 2200 was only our config.
2. The ray can only hit geometry that exists in the currently rendered scene.
3. Safe landing still requires a nearby WALK navmesh point.
4. Very distant rendered terrain can therefore be visible to the ray while a usable
   navigation mesh is not yet generated/available there. In that case the spell
   intentionally fails instead of teleporting into unsafe geometry.
5. Teleport itself is not limited to 20000 by this implementation; 20000 is only
   the current balance/test range.

Expected successful log:
  [Requiem:AimedTeleport] REQUEST | ...
  [Requiem:AimedTeleport] EXECUTE | ok=true | ...

Useful failure log:
  [Requiem:AimedTeleport] FAILED | reason=... | maxDistance=20000 | ...
