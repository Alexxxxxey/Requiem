Morrowind Requiem v0.96z80zl

1) Tempering preview is now independent from ingredient availability.
   - Missing materials disable the Improve action only.
   - The projected upgraded item/name/stats remain visible.

2) Requiem-native Smithing/Smelting UI (first pass).
   - Crafting Framework is no longer used to open or execute Requiem Smithing/Smelting.
   - Requiem uses its own declarative recipe catalogue (crafting_recipe_data.lua + crafting_recipe_catalog.lua).
   - Crafting Framework integration remains as an optional compatibility adapter for now.
   - Recipe list uses the shared item-picker style.
   - Selected recipe shows ingredient rows with icons and have/need counts.
   - Result is always visible with icon, quantity and hover stats.
   - Missing ingredients or Smithing skill disable Craft but do not hide the recipe/result.
   - Craft transaction and Smithing XP are handled by Requiem.

3) Existing tempering/alchemy hover behavior and z80zk layout are retained.
