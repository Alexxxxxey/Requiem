# Morrowind Requiem v0.96z1 — Sneak Attack Authority

This debug build turns the v0.96y assassination branch into live combat mechanics.

Core rule: a sneak attack is decided from the struck target's own Requiem Awareness. UNAWARE and sound-only SUSPICIOUS may qualify while sneaking; SEARCHING, WARNING, COMBAT, or confirmed visual awareness do not.

Perk effects:
- Deft Strike: +50% AP for qualifying blades/bows/crossbows within 512 units.
- Anatomical Lore: x5 melee / x2 ranged versus humanoids.
- Advanced Anatomical Lore: x5 melee / x2 ranged versus most non-immune living targets.

The authority also attempts to remove OpenMW's already-applied native unaware critical before applying Requiem damage. If the engine multiplier is ambiguous, it refuses to stack another damage multiplier rather than risk double damage.

This build is statically validated but awaits gameplay testing together with v0.96x hearing memory and v0.96y lighting calibration.

See `CHANGELOG_v0.96z1.txt` and `V0.96Z1_VALIDATION.txt`.
