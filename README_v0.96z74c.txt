Morrowind Requiem v0.96z74c

1) Probe-only trap disarm entry
- Disarming is optional.
- Normal activation NEVER launches trap disarming.
- If a real trap is still armed, normal activation is passed through to OpenMW.
- A sufficient Probe both detects the trap and immediately opens the ordinary
  lockpick minigame on that same probe use.
- A trap detected earlier behaves the same way: one probe use starts disarming.
- A weak Probe still gives the false-negative "No trap detected".
- The global authority re-verifies that a matching armed trap really exists
  before opening the minigame.

2) Lockpick rotates with the cylinder
- While torque is applied, the visible lockpick rotates around the lock face
  together with the cylinder and tension wrench.
- On release, it returns with the cylinder.
- Gameplay angle, sweet spots, durability and anti-bruteforce rules are unchanged.
- Blocked-attempt shake keeps its existing authority.

3) Test instruction correction
The temporary test trap is about Adept tier, so buy:
- Cheap Tricks
- Locksmithing Lore

No mesh/DAE assets were changed.
