Morrowind Requiem v0.96z81bc — FOOD EFFECTS + CATEGORY REPLACEMENT

Changes from v0.96z81bb:
- Food effects are active for the approved base-game/Tribunal foods and the new cooked variants.
- Nutrient categories are exclusive with themselves: the newest source of the same category removes/replaces the previous source and starts its own duration from full.
- Different nutrient categories may coexist.

Current categories:
- Meat: +15 Carry Weight.
- Insect Products: Restore Magicka +1 point/second.
- Flour: Restore Fatigue +1 point/second.
- Vegan: +40% Resist Common Disease.

Durations:
- raw/simple: 300 seconds;
- cooked: 600 seconds;
- complex dish infrastructure: 1200 seconds.

Mapped first-pass foods:
- Insect: Small/Large Kwama Egg, Scrib Jelly, Scrib Jerky, Scuttle, and all Requiem cooked insect variants.
- Flour: Bread, Bread unique variant, Pancake.
- Vegan: Ash Yam.
- Meat: Crab, Durzog, Hound, Rat, and all Requiem cooked meat variants.

Human Flesh and Corprus Meat intentionally remain outside ordinary nutrient effects.
OAAB/TD food expansion remains curated separately and is not bulk-enabled by this pass.

Implementation:
- LOAD registers canonical temporary spell records per nutrient category and duration tier.
- PLAYER onConsume applies category effects.
- One managed ActiveSpell is allowed per food category; replacement is explicit and deterministic.
- Food records remain INGR and retain the existing compatibility-safe food classification/effect suppression architecture.

The cooking-only startup fixture remains focused on current testing and additionally grants Bread and Ash Yam so all four nutrient categories can be tested.
