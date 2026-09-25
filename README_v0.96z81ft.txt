Morrowind Requiem v0.96z81ft — Conjuration Lich rank pass

Requested rank change:
- Bonelord moves from Master to Expert.
- Generic Tribunal Lich is added as a Master summon.
- No creature-stat rebalance in this build.

Curated summon ranks:
NOVICE: Ancestral Ghost, Skeletal Minion, Scamp
APPRENTICE: Bonewalker, Clannfear, Flame Atronach
ADEPT: Greater Bonewalker, Dremora, Frost Atronach
EXPERT: Hunger, Daedroth, Winged Twilight, Storm Atronach, Ogrim, Bonelord
MASTER: Lich, Golden Saint, Dark Seducer
RESERVED MASTER: Dremora Lord (still unimplemented)

New spell:
- requiem_conj_summon_lich — Master. Provisional cost 320, duration 60s.
- Uses the generic creature record `lich` from Tribunal.
- Bonelord native summon effect is only the visual/template marker; the Lich creature is Lua-spawned and obeys the shared summon cap.

Existing Bonelord:
- requiem_conj_summon_bonelord is now tagged Expert.
- Its provisional numeric cost remains 260 intentionally; creature/spell balancing is deferred.

TEST STARTUP:
- Conjuration is set to 100.
- All implemented curated summon spells are granted.
- Existing +1000 Max Magicka test effect is applied.
- Summon Lich is selected automatically.

Expected logs:
[Requiem:ConjurationRankStarter] DISPATCH ...
[Requiem:ConjurationTest] READY ... curatedSpellsAdded=18 ... selected=true(requiem_conj_summon_lich) ...
[Requiem:ConjurationGlobal] SPAWN ... spell=requiem_conj_summon_lich ... creature=lich ...
