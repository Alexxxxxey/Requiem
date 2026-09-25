Morrowind Requiem v0.96q — repeated WARNING distance test

Test actor: Kunthar, spawned by the dedicated startup Lua bootstrap.

TEST A
1. Stay visible and approach until WARNING.
2. Retreat while staying visible until WARNING is accepted and the actor returns to UNAWARE.
3. Turn around and approach Kunthar again.
4. Expected log: `WARNING REARM | reason=aggressive-reapproach`.
5. The second WARNING should no longer be delayed by the old fixed 1250-unit rearm gate.

TEST B
Repeat several times while keeping clean LoS/front. Compare `dist=` on each `-> WARNING`.
They do not need to be mathematically identical because detectionScore integrates over time/movement, but the systematic first≈1660 / later≈975 split should be gone.

Territorial behavior still uses warningRearmDistance.
