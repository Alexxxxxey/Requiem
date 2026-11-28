Morrowind Requiem v0.90 — Directional Melee Damage

This iteration makes Morrowind's attack direction mechanically meaningful inside Requiem.
The first number in every melee pair is NORMAL attack damage/AP; the second is POWER:

    54 / 81
    10% / 20%

The slash is never a random range. Actual charge/draw ranges continue to use an en dash.

Recommended comparison set is automatically granted by the dedicated v0.90 startup script:
Steel Dagger, Longsword, Claymore, War Axe, Battle Axe, Mace, Warhammer, Staff, Spear, Halberd.

Balance constants:
scripts/Requiem/balance_config.lua -> combat.meleeDamage.directional.profiles
