Morrowind Requiem v0.96z81fs — Conjuration summon rank pass

Accepted visual policy from z81fr:
- Keep the normal Morrowind/Tribunal/Bloodmoon summon roster.
- From TD/OAAB add only Dark Seducer for now.
- Ogrim is added as a summon using the existing Morrowind creature/model.
- All other z81fr visual-lineup candidates are excluded from the planned summon roster for now.

Curated summon ranks (no creature rebalance in this build):
NOVICE: Ancestral Ghost, Skeletal Minion, Scamp
APPRENTICE: Bonewalker, Clannfear, Flame Atronach
ADEPT: Greater Bonewalker, Dremora, Frost Atronach
EXPERT: Hunger, Daedroth, Winged Twilight, Storm Atronach, Ogrim
MASTER: Bonelord, Golden Saint, Dark Seducer
RESERVED MASTER: Dremora Lord (still unimplemented)

New spells:
- requiem_conj_summon_ogrim — Expert. Provisional cost 170, duration 60s.
- requiem_conj_summon_dark_seducer — Master. Provisional cost 320, duration 60s.

Implementation notes:
- Ogrim and Dark Seducer are still Lua-owned summons and obey the existing shared summon cap.
- The global summon resolver now supports vanilla GMST ids, direct creature ids and token-based creature record lookup.
- Dark Seducer is resolved from T_/AB_ creature records and prefers a summon-specific record.
- Ogrim prefers a summon-specific record when available, then falls back to vanilla creature id `ogrim`.
- Existing spell costs and creature stats were not rebalanced. New costs are placeholders only.

TEST STARTUP:
- The old 26-creature visual lineup is disabled.
- Dedicated z81fs startup sends RequiemConjurationTestSetup after chargen.
- Conjuration is set to 100, all implemented curated summon spells are granted, and the existing +1000 Max Magicka test effect is applied.
- Dark Seducer is selected automatically.

Expected logs:
[Requiem:ConjurationRankStarter] DISPATCH ...
[Requiem:ConjurationTest] READY ... curatedSpellsAdded=17 ... selected=true(requiem_conj_summon_dark_seducer) ...
[Requiem:ConjurationGlobal] SPAWN ... spell=requiem_conj_summon_dark_seducer ...
[Requiem:ConjurationGlobal] SPAWN ... spell=requiem_conj_summon_ogrim ...
