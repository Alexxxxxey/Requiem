Morrowind Requiem v0.96z81gm — Test Magicka Modifier Fix

Base: v0.96z81gl DAEDRA POTENT VARIANTS.

Fix:
- Requiem leveling owns and restores the player's base Magicka, so direct changes to magicka.base are intentionally reverted.
- The Conjuration test fixture now uses exactly one non-stackable Requiem Fortify Max Magicka ActiveSpell instead of changing the base stat.
- Before applying it, all legacy requiem_test_conjuration_magicka instances are removed.
- The test spell is removed from the spellbook so only one temporary active effect is visible.
- After the modifier propagates, current Magicka is refilled to the resulting maximum.
- Target magnitude remains +1000 from balance_config.lua.

Expected test result:
- Base Magicka may remain ~90.
- Maximum Magicka should become ~1090 while the developer test effect is active.
- Golden Saint / empowered Golden Saint can be cast without console commands.
- Only ONE developer max-Magicka effect should exist.
