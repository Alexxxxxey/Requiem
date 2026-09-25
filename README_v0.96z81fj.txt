Morrowind Requiem v0.96z81fj
RANDOM TELEPORT — MYSTICISM PROTOTYPE

New spell:
  Случайный телепорт / Random Teleport
  ID: requiem_random_teleport
  School: Mysticism
  Cost: 45 Magicka (temporary balance value)

Behavior:
- ordinary instant Self spell
- on successful cast, selects a random nearby destination on OpenMW navigation mesh
- normal target range: 1200..2600 world units (~16.5..35.9 m)
- only WALK navmesh is allowed
- water is not deliberately selected
- door traversal links are not used, so this is not intended to bypass locked doors
- no line-of-sight requirement: the spell may move the player around geometry if
  the destination is still on the same reachable walk-space
- destination keeps the player's facing direction
- tight interiors can fall back to a shorter reachable jump instead of failing
- if no usable navigation point exists, the spell fails safely without teleporting

Implementation:
- PLAYER script resolves the destination with findRandomPointAroundCircle
- castNavigationRay is a compatibility fallback
- GLOBAL script performs GameObject:teleport
- the 1-second custom magic effect is only a trigger and is removed immediately

Test setup:
- dedicated Random Teleport startup script grants and selects the spell
- Magicka is restored on setup
- the previous Reflect/Ward startup fixture is now disabled/removed from omwscripts
- no automatic incoming ward-test projectile exists

Expected log:
  [Requiem:RandomTeleport] REQUEST | ...
  [Requiem:RandomTeleport] EXECUTE | ok=true | ...
