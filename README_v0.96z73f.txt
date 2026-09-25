Morrowind Requiem v0.96z73f

Lockpicking UI refinement.

Changes:
- The persistent lock UI is now a single compact panel centered at the top using relativePosition/anchor, so it is centered in Lua UI coordinates at any resolution/UI scale.
- The persistent panel shows only the qualitative lock tier (for example: Lock — Master). The numeric lock level is no longer shown.
- The controls tutorial is now a large centered modal-style window shown only until the player presses OK.
- The tutorial acknowledgement is saved with the player script state, so it is not shown again after pressing OK, including after save/load.
- Lockpick input is gated while the tutorial is open.
- Stealth debug HUD remains disabled.
- Lock visuals remain unchanged from the accepted z72h baseline.
