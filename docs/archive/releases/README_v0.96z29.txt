Morrowind Requiem v0.96z29 — WEAPON DAMAGE + LIGHT/HEAVY RANGED BALANCE PASS

Damage progression
- Steel melee anchors are unchanged: Dagger 30, Sword 48, War Axe 54, Mace 60, Greatsword 102, Battleaxe 108, Warhammer 120.
- Melee material progression is widened from the old narrow curve to Chitin x0.85 ... Steel x1.00 ... Daedric x1.40.
- Bows/crossbows no longer use one launcher base multiplied by the melee material curve.
- Canonical Light/Heavy ranged class now directly selects launcher damage from a dedicated material table.
- Heavy bows are roughly twice the launcher damage of a same-tier Light construction; crossbows are roughly 20-25% stronger per shot than comparable bows.
- Ammo remains a separate damage contribution and retains its stronger role in Armor Penetration.

Handling
- Light Bow: shoot animation x1.10, ranged Fatigue x0.80.
- Heavy Bow: shoot animation x0.80, ranged Fatigue x1.25.
- Light Crossbow: shoot/reload animation x1.00, ranged Fatigue x0.90.
- Heavy Crossbow: shoot/reload animation x0.75, ranged Fatigue x1.35.
- Ranged handling applies to PLAYER and NPCs.
- Ranged Combat Training's Marksman-based Fatigue efficiency is layered after the construction multiplier (x0.60 at Marksman 100).

UI / testing
- Inventory Extender weapon tooltip now shows the canonical ranged class (Light / Heavy).
- Existing Marksman bootstrap continues to grant all 21 supported bows/crossbows plus Steel arrows/bolts.
- WEAPON_DAMAGE_BALANCE_AUDIT_v0.96z29.txt contains the full canonical launcher/shot table and melee reference comparison.

Reference raw damage with Steel ammo, before attributes/tempering/armor/sneak:
- Steel Light Bow: 36.8; with both Marksman damage perks: 52.9.
- Iron Heavy Bow: 51.8; with both: 74.5.
- Dwemer Heavy Bow: 71.8; with both: 103.3.
- Daedric Heavy Bow: 111.8; with both: 160.9.
- Steel Light Crossbow: 44.7; with both: 64.4.
- Dwemer Heavy Crossbow: 85.7; with both: 123.4.
- Daedric Heavy Crossbow: 133.7; with both: 192.6.
- Steel Greatsword: 102 base / 142.8 with Mastery II.
- Daedric Greatsword: 142.8 base / 199.9 with Mastery II.
- Daedric Warhammer: 168 base / 235.2 with Mastery II.
