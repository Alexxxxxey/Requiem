# Morrowind Requiem v0.96z42 - Full-Draw Arrow UI

Based on the accepted v0.96z41 canonical ammunition pass and v0.96z40 ballistics.

## Change

Arrow/bow inventory and crafting UI no longer displays partial-draw damage or partial-draw armor penetration.

- Arrow damage: full-draw value only.
- Arrow armor penetration: full-draw value only.
- Bow armor penetration with equipped arrows: full-draw value only.
- Bow/current-ammo damage was already full-draw-only and remains so.
- Crossbows remain fixed/full-shot as before.
- Thrown weapons are unchanged.

This is a display-only cleanup. The combat pipeline still scales actual bow/arrow damage and penetration downward for incomplete draws.

The canonical ammunition balance itself is unchanged from v0.96z41. See `AMMUNITION_AUDIT_v0.96z41.txt` for the full ammo table.
