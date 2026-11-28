Morrowind Requiem v0.96z81al — RACIAL EFFECTS (RU DEBUG)

Base: v0.96z81ak.

Implements the agreed first pass of racial abilities:
Altmer spell-cost reduction + magic weakness; Breton MR/absorption/Battlemage;
Dunmer fire resistance + movement; Imperial stamina regen + Fortify Barter;
Nord frost resistance; Orc true magic/elemental damage reduction + impact resistance;
Redguard poison resistance + lower weapon/block stamina costs; Bosmer movement + weapon attack speed;
Argonian poison/disease/water-breathing/swim package; Khajiit fall/noise/claws + toggle Night Eye.

A dedicated racial_effects_test_starter_player.lua verifies the current race after chargen.
All new tunable racial numbers are in scripts/Requiem/balance_config.lua -> racialTraits.

Requiem_RU.omwaddon and Requiem_EN.omwaddon RACE records were also updated: vanilla racial spell lists are replaced with the new Requiem racial records, and race descriptions include a compact Requiem trait summary.
