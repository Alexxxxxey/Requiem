Morrowind Requiem v0.96z81gn — Dedicated Summon Records + Friendly AI

Changes:
- Every Lua-owned Requiem summon now instantiates a dedicated generated Creature record.
  Vanilla/Morrowind, Tribunal/Bloodmoon, Tamriel Data and OAAB records are templates only.
- Base summon records are generated once per summon spell/source and reused for that spell.
- Potent/superior versions remain separate generated Creature records.
- Summoned actors are made friendly immediately after placement:
  Fight/Alarm/Flee/Hello = 0, Combat/Pursue AI packages removed, Follow started immediately.
  The same friendly bind is reasserted shortly after actor initialization.
- Dremora progression now uses three Oblivion-style ranks:
  base Summon Dremora -> Dremora Kynval
  Knowledge of Oblivion -> Dremora Markynaz
  Dominion over Oblivion -> Dremora Valkynaz
- Installed Markynaz/Valkynaz creature records are preferred as templates if present;
  otherwise Requiem generates the corresponding rank from its dedicated summon template.
- Existing summon cap/status/duration UI and test-Magicka fixes are retained.

Debug lines to check:
- BASE SUMMON RECORD
- FRIENDLY BIND
- FOLLOW REASSERT
- VARIANT RECORD
- SUMMON VARIANT
- SPAWN
