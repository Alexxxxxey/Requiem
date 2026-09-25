Morrowind Requiem v0.96z80zx — Detect Life Through-Wall Aura Prototype

UNTESTED build (post-"пока не могу тестить" backlog).

Goal
- Prototype a unique-only Detect Life enchantment visual without changing the engine.
- Living actors are revealed through walls/obstacles by a translucent screen-space aura fitted to their world bounding box.
- No line-of-sight check is performed, so walls intentionally do not hide detected actors.

Architecture
- New custom magic effect: requiem_detect_life / "Обнаружение жизни".
- Magnitude is interpreted in Morrowind feet (22.1 world units per foot).
- Effect is NOT available to player Spellmaking or ordinary Enchanting. It is intended for unique/artifact enchantments only.
- The player HUD script reads the active effect magnitude, so a future constant-effect unique ring/amulet can use this system directly.
- The test Ability toggles this SAME custom magic effect through the generic Ability framework; it is not a separate fake test source.
- Separate RequiemDetectLife interface exposes the current radius.

Prototype target policy
- NPCs: detected unless dead.
- Ordinary/Humanoid creature records: detected unless dead.
- Creature.TYPE.Undead: not detected.
- Creature.TYPE.Daedra: not detected.
- Constructs authored as ordinary Creature records may still appear; exact living/nonliving classification is a later catalogue pass.

Test bootstrap
- Adds and selects "Обнаружение жизни [ТЕСТ]" automatically after chargen.
- Press the configured Requiem Ability key to toggle the actual `requiem_detect_life` effect at the test magnitude.
- Test magnitude: 150 feet.
- No Magicka cost, cast animation, or cooldown.
- The generic v0.96z80zw ability test selectors remain present because that framework is still untested too.

Expected visual
- Humanoids use a soft violet human-shaped glow.
- Creatures use a broader creature-shaped glow.
- Aura size scales from the target's bounding box and camera distance.
- Far targets fade but remain readable.
- Off-screen/behind-camera actors are not given edge arrows in this first pass.

Files
- scripts/Requiem/detect_life_content.lua
- scripts/Requiem/detect_life_player.lua
- scripts/Requiem/detect_life_test_starter_player.lua
- textures/Requiem/detect_life_humanoid.png
- textures/Requiem/detect_life_creature.png

Nothing in this build is considered validated until an in-game test is explicitly confirmed.
