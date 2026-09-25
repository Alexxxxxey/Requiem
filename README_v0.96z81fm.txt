Morrowind Requiem v0.96z81fm
PHYSICS TELEKINESIS - OpenMW 0.51 compatibility fix

Fixes:
- Removed GameObject:isActive() check. OpenMW 0.51 GameObject references do not
  expose this method; it caused telekinesis onFrame to fail every frame immediately
  after a valid target was acquired.
- A target is now considered in-world while it remains valid and has a non-nil cell.
- Lua Physics mass compensation now reads physicsObject.mass, matching the current
  OpenMWLuaPhysics PhysicsObject implementation.
- Added one-shot local diagnostic:
    [Requiem:TelekinesisItem] PHYSICS READY | record=... | mass=... | ...
  This confirms that the target's LuaPhysics interface has received the pull event.

Expected bread test:
1. Aim at bread.
2. Hold OSSC Quick Cast.
3. Log should show Telekinesis START.
4. Log should then show TelekinesisItem PHYSICS READY.
5. Bread should physically move toward the camera hold point.
