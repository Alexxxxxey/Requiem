Morrowind Requiem v0.96z81ba — Enchanting/Cooking unified access scaffold

Interaction changes
- Enchanting keeps its existing configurable OpenMW action/keybind and can now also be opened by the shared Requiem world-context action.
- Cooking gains a configurable OpenMW action/keybind plus the same world-context opening contract.
- Context target lists are deliberately empty in balance_config:
  contextActions.enchantingTargetRecordIds / enchantingTargetRecordIdPatterns
  contextActions.cookingTargetRecordIds / cookingTargetRecordIdPatterns
- No world object is guessed automatically. Adding curated IDs later will enable the existing F/Ready Weapon prompt without changing runtime code.
- Cooking UI is a recipe-empty scaffold in this pass; recipe/item implementation follows separately.

Planned first raw -> cooked item set (official base first)
- food_kwama_egg_01 -> rq_food_kwama_egg_small_cooked (Жареное маленькое яйцо квама) [Insect]
- food_kwama_egg_02 -> rq_food_kwama_egg_large_cooked (Жареное большое яйцо квама) [Insect]
- ingred_crab_meat_01 -> rq_food_crab_meat_cooked (Жареное крабовое мясо) [Animal Meat]
- ingred_durzog_meat_01 -> rq_food_durzog_meat_cooked (Жареное мясо дурзога) [Animal Meat]
- ingred_hound_meat_01 -> rq_food_hound_meat_cooked (Жареное мясо гончей) [Animal Meat]
- ingred_rat_meat_01 -> rq_food_rat_meat_cooked (Жареное крысиное мясо) [Animal Meat]
- ingred_scrib_jelly_01 -> rq_food_scrib_jelly_cooked (Приготовленное желе скриба) [Insect]
- ingred_scuttle_01 -> rq_food_scuttle_cooked (Запечённый скаттл) [Insect]

Not duplicated:
- ingred_scrib_jerky_01 is already prepared/preserved food.
Deferred special cases:
- ingred_human_meat_01
- ingred_6th_corprusmeat_01..07

Planned food-state rule
- raw: 300 s + food-poisoning risk where applicable
- cooked: 600 s, no raw-food poisoning
- category/effect identity remains the same (Animal Meat or Insect Product)
