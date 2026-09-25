Morrowind Requiem v0.96z80zy — Detect Life runtime hotfix / test build

Fixes found in openmw(20260916-175244).log:
1. Potion effect priority no longer calls Actor.activeSpells(nil): player self is imported explicitly.
2. Crafting Framework recipe loader no longer imports the PLAYER-only crafting_tooltips module from GLOBAL context; smithing_upgrade.lua remains the tooltip registration owner.
3. Requiem ability selector spells are excluded from spell-pronunciation noise. Ability activation remains separate, costs 0 Magicka, has no native cast animation, and emits no spell-noise pulse.
4. Detect Life prototype remains unchanged mechanically: 150 ft test selector, through-wall screen aura, Undead/Daedra excluded.

TEST:
- Start/load a test character and confirm the log does not spam potion_effect_priority_player.lua errors.
- Confirm no Crafting Framework "module not found: openmw.ui" error from requiem_vertical_slice.lua.
- Detect Life is auto-granted, selected, and enabled once by the dedicated startup test script. Bind Scripts -> Morrowind Requiem -> Ability if you want to toggle it off/on manually.
- Confirm nearby living NPCs/creatures get an aura even behind walls.
- Press ordinary Cast/Use while the selector is selected: it must not cast, spend Magicka, animate, or create Requiem SpellNoise.
