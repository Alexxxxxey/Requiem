Morrowind Requiem v0.96z80zz - Detect Life direct activation + diagnostics

- Detect Life test bootstrap activates test_detect_life directly by ability ID.
- No longer depends on the selected spell becoming active in the same frame.
- Adds Detect Life diagnostics: HUD layer, active magnitude, nearby/living target count, marker creation.
- Keeps z80zy PotionPriority and Crafting Framework runtime fixes.

TEST:
1. Start/load test game.
2. Detect Life should auto-enable at 150 ft.
3. Look at nearby NPCs/creatures, including through walls.
4. If nothing appears, attach the new OpenMW log; DetectLife SCAN/MARKER lines now isolate the failing stage.
