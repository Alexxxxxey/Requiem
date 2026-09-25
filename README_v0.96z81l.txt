Morrowind Requiem v0.96z81l

Fixes:
- Enchanting hotkey no longer destroys its own UI in the same frame while Interface mode is still being applied.
- Shared fixedWindow and area containers now explicitly use autoSize=false at every outer layout level.
- Inner fixedWindow Flex has an explicit size, so dynamic result rows cannot enlarge the outer window.
- Ingredient knowledge is separated from current potion-crafting support. Inventory Extender always receives all four canonical Requiem ingredient slots.
- Tasting can visibly reveal slot 1 even when it is a future poison effect (Damage Health/Magicka/Fatigue, Paralysis, etc.).
- Potion brewing still excludes poison-only effects until the poison gameplay pass.

Regression examples:
- ingred_black_anther_01: 4 slots; slot 1 Damage Stamina reveals on tasting.
- ingred_scamp_skin_01: 4 slots; slot 1 Damage Magicka reveals on tasting.
