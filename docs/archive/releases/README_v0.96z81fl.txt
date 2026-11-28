Morrowind Requiem v0.96z81fl
PHYSICS TELEKINESIS PROTOTYPE

New spell:
  Телекинез / Telekinesis
  School: Mysticism
  ID: requiem_telekinesis

Controls:
- select Telekinesis
- aim directly at a portable world item
- HOLD the normal OSSC Quick Cast key
- the item is pulled through Lua Physics toward a point ~2.6 m in front of camera
- keep holding to carry it while moving/looking around
- release Quick Cast to let go; ordinary Lua Physics immediately resumes

Prototype values:
- acquisition range: 1800 world units (~24.9 m)
- break/release distance: 3000 units
- hold distance: 190 units (~2.6 m)
- Magicka upkeep: 10/s
- heavy items intentionally pull more slowly
- no throw action yet
- no NPCs, containers, doors, furniture or statics: portable inventory-item types only

Lua Physics integration:
- Requiem adds an item-local bridge script.
- It reads I.LuaPhysics.physicsObject.velocity and weight.
- It drives physObject:applyImpulse() with a damped spring controller.
- culprit=player is forwarded, preserving Lua Physics ownership/crime attribution.
- collisions remain Lua Physics collisions; items are NOT teleported frame-by-frame.

Testing:
- dedicated startup script grants/selects Telekinesis and restores Magicka.
- Random Teleport remains implemented but its startup fixture is retired.
- Reflect/Ward startup fixture remains retired.

Useful log markers:
  [Requiem:Telekinesis] START
  [Requiem:Telekinesis] RELEASE
  [Requiem:TelekinesisItem] LuaPhysics interface unavailable
