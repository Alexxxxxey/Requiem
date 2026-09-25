Morrowind Requiem v0.96z80zv — Potion Effect Priority

New gameplay rule for ordinary Requiem potions:
- the same logical potion effect no longer stacks with itself;
- a stronger tier replaces a weaker active tier regardless of remaining time;
- a weaker tier is consumed but does not replace the stronger active effect;
- equal tier refreshes the effect by replacing it with a fresh instance;
- multi-effect potions are resolved per effect, so replacing one effect does not remove unrelated effects from the old potion;
- food, alcohol, skooma, spells and enchantments are intentionally outside this rule and keep separate stacking logic.

Implementation:
- player-side active-spell normalization catches inventory, quickslot and scripted potion use;
- Requiem potion tiers are resolved from canonical potion records, with dynamic crafted multi-effect potions resolved from their tier economics;
- only fully recognized Requiem potion effects are normalized; unknown quest/mod potion effects are left untouched.

Test fixture:
- existing Alchemy bootstrap now gives 2 copies of representative potions;
- includes p_fire_resistance_s and p_fire_resistance_e for an easy 60-second Standard vs Exclusive priority test.
