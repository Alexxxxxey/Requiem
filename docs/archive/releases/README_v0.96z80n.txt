Morrowind Requiem v0.96z80n — ALL APPARATUS QUALITY CAPS

Alchemy change:
- Mortar, Retort, Alembic and Calcinator now all act as independent potion-quality ceilings.
- FinalTier = min(IngredientCap, PerkCap, MortarCap, RetortCap, AlembicCap, CalcinatorCap).
- Missing Retort/Alembic/Calcinator contributes Bargain. Mortar remains required to open/use the laboratory.
- Secondary apparatus are chosen automatically as the best owned item of each type.
- Apparatus cards now show their individual tier cap; the weakest apparatus card(s) receive the existing invariant gold selection frame.
- Result panel shows every cap explicitly.
- No potion magnitude/duration/purification special roles remain.

Test bootstrap intentionally grants Apprentice Retort/Alembic/Calcinator plus four Mortars.
This makes Cheap the apparatus bottleneck even if the laboratory is opened with a Grandmaster Mortar.

The shared Standard / Interface Reimagined UI style switch from z80m is retained unchanged.
