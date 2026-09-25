Morrowind Requiem v0.96z80y — lockpicking FP animation / selector swap / restore debug pass

Changes from z80x:
- First-person PickProbe loop is enabled again at 0.32x, using an arms-only blend mask.
- In first person the entire 3D lock scene is re-anchored to the current camera every player update; the keyway pick clone is teleported immediately in camera-relative mode. This is intended to remove lock jumps caused by first-person equip/animation motion.
- Every manual lockpick selector change now performs a deterministic actor transition: stop PickProbe -> put old pick away -> equip/draw the new pick -> restart slow PickProbe. The keyway clone inserts only after this transition completes.
- Camera-mode switches while the minigame is open rebuild scene anchor/scale correctly.
- Pre-minigame CarriedRight + stance restore is now deferred and idempotently verified at immediate / 0.06 / 0.18 / 0.65 s. This specifically preserves a weapon that was equipped but sheathed before lockpicking.
- Stale legacy ReEquipPick events are ignored after the session starts closing.
- Security lockpicking debug logging enabled for this test build.

Priority tests:
1. First person: open lock, confirm lockpick is visible in the player's hand and slow PickProbe motion runs continuously.
2. First person: change lockpick several times; lock/cylinder must stay screen-stable while the old pick is put away and the new one is drawn.
3. Third person: change lockpick several times; the put-away/draw transition should occur on EVERY change, not only the first.
4. Equip a weapon, leave it sheathed, start lockpicking, close/cancel; the same weapon must remain equipped and sheathed, with no lockpick and no combat stance afterward.
5. Repeat #4 with the weapon drawn before lockpicking; it should return drawn.
