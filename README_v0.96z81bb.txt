Morrowind Requiem v0.96z81bb — COOKING RAW -> COOKED

Built on v0.96z81ba.

Implemented:
- Functional Cooking menu opened through the configurable Cooking hotkey.
- Existing contextual Cooking activator support is preserved; target ID/pattern lists remain intentionally empty.
- Eight first-pass 1:1 recipes:
  * Small Kwama Egg -> Cooked Small Kwama Egg
  * Large Kwama Egg -> Cooked Large Kwama Egg
  * Crab Meat -> Cooked Crab Meat
  * Durzog Meat -> Cooked Durzog Meat
  * Hound Meat -> Cooked Hound Meat
  * Rat Meat -> Cooked Rat Meat
  * Scrib Jelly -> Cooked Scrib Jelly
  * Scuttle -> Baked Scuttle
- Cooked items are new stable Requiem INGR records and remain classified as Food.
- Cooked records currently reuse raw model/icon. Visual texture darkening can be added later without changing IDs.
- GLOBAL transaction validates inventory, consumes 1 raw item and creates 1 cooked item.
- Cooking-only startup fixture grants 3 of every current raw recipe ingredient.
- Alcohol startup fixture is disabled in this build to keep test setup clean.

Balance decisions recorded for next food-effects pass:
- Raw/simple food duration: 300 s.
- Cooked food duration: 600 s.
- Complex dish duration: 1200 s.
- Animal Meat: +15 Carry Weight.
- Insect Products: +1 Magicka/s (requires a dedicated flat-regeneration implementation; existing Requiem Magicka regeneration effect is percentage-based and is NOT reused incorrectly).
- Raw-food poisoning and actual food buffs are NOT activated in v0.96z81bb; this build tests records/recipes/UI/transactions first.
- Human Flesh and Corprus Meat remain excluded from ordinary cooking pending separate rules.
