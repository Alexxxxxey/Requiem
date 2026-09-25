Morrowind Requiem v0.96z80f — Alchemy Fixed-Size UI (RU DEBUG)

UI-only follow-up to v0.96z80d.

Fixes:
- Alchemy window now has a fixed outer size and fixed internal columns/panels.
- Selecting two ingredients / common effects no longer changes the window size.
- Apparatus section changed from four cramped columns to a 2×2 grid.
- Apparatus names/roles are constrained to their cards and no longer draw over neighbouring blocks.
- Mixture/common-effects area has a reserved fixed height, so Result and buttons do not jump.
- Shortened subtitle/hint text in RU/EN.

Mechanics are unchanged from v0.96z80d:
FinalTier = min(IngredientCap, ApparatusCap, PerkCap).
