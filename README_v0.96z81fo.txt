Morrowind Requiem v0.96z81fo
AIMED TELEPORT / НАПРАВЛЕННЫЙ ТЕЛЕПОРТ

New Mysticism spell:
  Направленный телепорт
  ID: requiem_aimed_teleport
  Cost: 55 Magicka (temporary prototype value)
  Maximum aim distance: 2200 world units (~30.4 m)

Behavior:
- cast normally; this is NOT a maintained/channel spell
- when the cast resolves, a camera-center ray is fired
- the first visible surface under the crosshair becomes the target
- target is backed off 70 units toward the caster
- destination is snapped to the nearest WALK navmesh point using player agent bounds
- snap is limited to 240 units so the spell does not jump to a remote floor/navmesh
- candidate may not lie materially behind the surface that was actually hit
- facing direction is preserved
- same-cell teleport only
- looking into empty sky / no valid surface => safe failure, no teleport
- no deliberate Swim/OpenDoor navmesh areas

Intent:
- point-and-cast mobility / escape spell
- can reach a visible ledge if valid WALK navmesh exists there
- line of sight is required by the initial visual ray
- should not be a through-wall / locked-door bypass

Testing:
- dedicated startup script grants and selects Aimed Teleport
- Telekinesis remains implemented, but its startup fixture is retired

Expected logs:
  [Requiem:AimedTeleport] REQUEST | ...
  [Requiem:AimedTeleport] EXECUTE | ok=true | ...
or:
  [Requiem:AimedTeleport] FAILED | reason=...
