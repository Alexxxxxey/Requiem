Morrowind Requiem v0.96z81f - Detect Key + Detect Enchantment
============================================================
Base: v0.96z81e (confirmed working Detect Life head-point marker).

New unique-only custom effects:
- requiem_detect_key
- requiem_detect_enchantment

Both use the same direct-tracking fixed-size through-wall HUD point approach as
Detect Life. Magnitude is radius in Morrowind feet (22.1 world units / foot).

Detect Key (gold):
- loose key in world -> point above key
- key inside nearby container -> ONE point above container
- key in nearby actor inventory -> ONE point above actor
- player's own inventory ignored

Detect Enchantment (cyan):
- loose enchanted Weapon / Armor / Clothing / Book/Scroll -> point above item
- enchanted item inside nearby container -> ONE point above container
- enchanted item in nearby actor inventory/equipment -> ONE point above actor
- player's own inventory ignored

If the same host contains both a key and enchanted item, the gold/cyan points are
slightly split left/right so they remain readable. Detect Life remains centered.

TEST BOOTSTRAP
- Detect Life remains auto-active at 150 ft.
- Detect Key auto-activates at 150 ft.
- Detect Enchantment auto-activates at 150 ft.
- Ability selectors are granted by the generic Ability test bootstrap.

DEBUG
[Requiem:DetectObjects] SCAN reports world/container/actor counts separately.
Unresolved inventories are reported but are NOT force-resolved, avoiding mutation
of levelled-list contents merely because the player owns a detection effect.
