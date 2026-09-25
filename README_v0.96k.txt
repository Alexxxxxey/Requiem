Morrowind Requiem v0.96k — REAL SEARCHING / LAST-KNOWN POSITION PROTOTYPE

Automatic test:
1. A debug-hostile duplicate of Kunthar spawns ~1800 units in front of the player.
2. Keep clean visual contact until SUSPICIOUS -> WARNING.
3. After WARNING, move behind a real wall/building so LoS becomes false.
4. Expected: WARNING -> SEARCHING.
5. Kunthar should walk to the last position where he still had visual contact with the player.
6. On arrival he should stop and sweep his view left/right for several seconds.
7. If he sees the player again, SEARCHING ends and normal visual detection resumes toward WARNING.
8. If he finds nobody, SEARCHING ends -> SUSPICIOUS, then normal decay -> UNAWARE.

Important:
- Search movement is deliberately enabled only for the spawned debug actor in v0.96k.
- Travel uses OpenMW AI Travel and cancelOther=true only on that disposable test actor.
- Normal world actors retain semantic SEARCHING but do not have their AI package stacks replaced yet.
- Hearing/noise is not rebalanced in this build.

Debug HUD adds SEARCH phase, elapsed search time and last-known-position distance.
