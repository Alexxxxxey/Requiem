Morrowind Requiem v0.96z81fr — TD/OAAB CONJURATION CREATURE VISUAL REVIEW

Purpose
-------
This is a visual-only test build.  It does NOT rebalance summon creatures and
adds no new summon spells/perks.

On startup, after the player has been in a valid cell for ~1.75 seconds, a test
fixture scans Creature records from Tamriel Data / OAAB Data (record ids T_* or
AB_*) and places one matching creature for each candidate in rows in front of
the player.

Candidates requested for visual review
--------------------------------------
Daedra:
- Dark Seducer
- Seducer
- Rock Biter Clannfear
- Ogrim
- Spider Daedra
- Herne
- Vermai
- Morphoid Daedra
- Auroran
- Verminoth
- Flame/Frost/Storm Atronach Monarch

Undead / spirits:
- Skeleton Champion
- Draugr
- Bonelord Warder
- Barrowguard
- Minotaur Barrowguard
- Ghost
- Wraith
- Dwarven Spectre
- Welkynd Spirit

Other possible summon families:
- Centurion Spider
- Steam Centurion
- Spriggan
- Ice Wraith

Safety / test behavior
----------------------
- Spawned review actors are temporary (setSaveState(false)).
- They receive a dedicated passive marker: Fight/Alarm/Flee/Hello are forced to
  0 and Combat/Pursue AI packages are continuously removed.
- Ordinary world creatures are NOT modified.
- If a proposed name does not resolve to a T_*/AB_* Creature record in the
  user's installed data, the build logs `NOT FOUND` and continues safely.
- The log prints the exact chosen record id/name for every successful slot.

Previous aimed-teleport and detection startup grant fixtures are disabled only
for this dedicated visual-review build.  Their gameplay systems remain loaded.
