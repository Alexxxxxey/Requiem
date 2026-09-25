Morrowind Requiem v0.96p — Threat WARNING semantics test

This build removes the experimental pursuit that v0.96o started after a player obeyed a warning.

TEST A — obey the warning visibly
1. Let the spawned Kunthar reach WARNING.
2. Stay in his sight and move away until you have increased the distance by the warning release margin.
3. Expected:
   - log: WARNING RETREAT ACCEPTED -> UNAWARE
   - HUD: UNAWARE
   - Kunthar does NOT chase you
   - weapon is sheathed after the short post-warning hold

TEST B — disappear before the warning is satisfied
1. Trigger WARNING again (approach back inside the rearm radius if TEST A was done first).
2. Before retreat is accepted, break visual contact behind a real wall/building/large obstacle.
3. Expected:
   - SEARCH LATCH
   - SEARCH TRAVEL -> lastKnown=(...)
   - State: SEARCHING / SEARCH: travel
   - after arrival: SEARCH -> INSPECT
4. If Kunthar sees you during search, expected: SEARCHING -> WARNING, not Pursue.

Noise/hearing is still the old prototype in this build and is not the focus of the test.
