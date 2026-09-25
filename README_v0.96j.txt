Morrowind Requiem v0.96j — SEMANTIC SEARCHING STATE MACHINE

Purpose
-------
This build fixes the meaning of SEARCHING before implementing actual search movement.
Detection score is now confidence, while the AI state depends on whether the player is
currently visually confirmed.

Expected open-field test
------------------------
The automatic test spawns Kunthar at ~1800 units, facing the player.
With unobstructed LoS, expected sequence:

    UNAWARE -> SUSPICIOUS -> WARNING

There should be NO SEARCHING transition while direct visual contact stays valid.

Expected lost-sight test
------------------------
After reaching WARNING, break line of sight behind a solid building/wall.
Expected:

    WARNING -> SEARCHING

WARNING local facing/control should be released. SEARCHING movement toward last-known
position is intentionally not implemented in this build; that will be the next AI pass.

Expected retreat test
---------------------
If the NPC still sees the player and the player visibly retreats far enough from WARNING:

    WARNING -> SUSPICIOUS

It should NOT say SEARCHING, because the NPC has not lost the player.
