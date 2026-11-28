# Morrowind Requiem — Enchantment Catalog v2

This is the initial MVP snapshot. Later decisions updated the allowed effects, including Paralysis and resource damage/absorption. [Current transfer audit](docs/audits/ENCHANTMENT_TRANSFER.md).

## Learnable archetypes in the first catalog

- Fire Damage — weapon
- Frost Damage — weapon
- Shock Damage — weapon
- Shield — armor / clothing / jewelry
- Fortify Health — armor / clothing / jewelry
- Fortify Magicka — armor / clothing / jewelry
- Fortify Stamina — armor / clothing / jewelry
- Magicka Regeneration — armor / clothing / jewelry
- Movement Speed — armor / clothing / jewelry
- Soul Trap — retained, weapon
- Paralysis — retained, weapon

Learning stores only the archetype identity. The source item's magnitude, duration,
charge, cost and enchantment type are never copied into player knowledge.

## Unique / artifact-only (never learned)

- Detect Life
- Detect Key
- Detect Enchantment
- Absorb Health
- Absorb Magicka
- Absorb Stamina
- Fortify Barter
- Fortify Speech
- Poison Damage (reserved custom effect ID; gameplay effect to be authored later)

## Explicitly excluded from player enchanting

Reflect, Night Eye, Sanctuary, Chameleon, Invisibility, Resist Normal Weapons,
raw Damage Health/Magicka/Fatigue, Weakness effects, raw attribute/skill
fortification and damage/drain/absorb variants, Silence, Dispel, Blind, Burden,
Command, Calm, Frenzy and Demoralize.

## Disenchant item safety policy (MVP)

1. Item must contain a recognized enchantment.
2. MWScript-bearing items are blocked by default.
3. record IDs containing `_unique`, `[unique]`, or `artifact` are blocked by default.
4. Unique-effect enchantments are blocked regardless of source item.
5. A generic item with exactly one learnable archetype can be destroyed to learn it.
6. Multi-effect items are blocked until `enchanting_item_overrides.lua` explicitly
   defines the archetype(s) they teach.
7. Per-record overrides are authoritative and are intended to become the curated
   artifact / quest / special-item audit layer.
