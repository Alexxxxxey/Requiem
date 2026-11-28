Morrowind Requiem v0.96z28 — MARKSMAN INVENTORY DAMAGE REFRESH + FULL RANGED TEST SET

Changes:
- Inventory Extender Damage column now refreshes when the active Marksmanship damage multiplier changes.
- Bow/crossbow split tooltip damage (launcher + current ammo) now includes Ranged Combat Training / Precise Aim damage multipliers, matching actual combat damage.
- Marksman test bootstrap now grants every canonical supported bow/crossbow from equipment_set_manifest.lua.
- Ranged artifact bows with explicit rangedClass metadata are also granted from equipment_database.lua.
- Test ammo remains granted automatically.

Expected perk damage:
- no damage perks: x1.00
- Ranged Combat Training: x1.20
- + Precise Aim: x1.44
