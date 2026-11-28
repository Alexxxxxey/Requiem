Morrowind Requiem v0.85 — COMPLETE MELEE TREES
================================================

This build completes the weapon-combat perk trees before work moves to Block.
It keeps the accepted v0.84m Power Attack / Charge / Recovery behavior intact.

TOTAL MELEE TREE
----------------
17 general One-Handed / Two-Handed progression perks
24 weapon Focus perks (8 weapon families x 3 ranks)
41 melee perk nodes total

ONE-HANDED GENERAL BRANCH
-------------------------
- One-Handed Mastery I: +20% damage, -50% weapon-weight Fatigue contribution.
- One-Handed Mastery II: total +40% damage, same -50% weapon-weight contribution.
- Penetrating Strikes: -50% Power Attack Fatigue cost, +5 AP.
- Flurry I: +10% One-Handed attack speed.
- Flurry II: total +25% One-Handed attack speed.
- Powerful Strike: +20% Power Attack damage.
- Powerful Charge: enables sprint Power Attacks and reduces remaining weapon-weight penalty by another 25%.
- Storm of Steel: Morrowind adaptation; +25% One-Handed Power Attack damage when the left hand is empty.
- Stunning Charge: forward One-Handed Power Attacks can knock down surviving targets when they deal health damage and the attacker is not exhausted.

TWO-HANDED GENERAL BRANCH
-------------------------
- Great Weapon Mastery I: +20% damage, -50% weapon-weight Fatigue contribution.
- Great Weapon Mastery II: total +40% damage, same -50% weapon-weight contribution.
- Barbaric Might: -50% Power Attack Fatigue cost, +5 AP.
- Devastating Strike: +20% Power Attack damage (retains the already accepted Morrowind Requiem balance value).
- Devastating Charge: enables sprint Power Attacks and reduces remaining weapon-weight penalty by another 25%.
- Cleave: sideways Two-Handed Power Attacks hit up to 3 additional targets in a 150-degree / 170-unit front sweep.
- Devastating Cleave: qualifying sideways Power hits knock down surviving primary and Cleave secondary targets when the attacker is not exhausted.
- Mighty Strike: +25% all Two-Handed damage and +20 explicit Armor Penetration.

CLEAVE PIPELINE
---------------
Player offensive perk values are bridged cross-object through events because OpenMW local interfaces are object-local.

Secondary Cleave contacts are not raw scripted damage. They are sent back through Requiem's normal Combat.onHit pipeline using the same weapon and Power Attack state, so normal damage normalization, weapon perks, Armor Penetration, Guard, Armor and Impact remain authoritative.

WEAPON FOCUS
------------
Existing Focus I/II/III values are retained for Dagger, Sword, War Axe, Mace, Greatsword, Battleaxe, Warhammer and Spear. Staff remains without a dedicated Focus branch by design.

Dagger sneak-attack amplification remains deferred to the later Sneak overhaul. OpenMW's current hit data does not expose a reliable Requiem-ready sneak-hit state, so implementing it here would require guessing across another gameplay system. All non-Sneak weapon-combat nodes are implemented in this build.

TEST BOOTSTRAP
--------------
The dedicated startup Lua test setup now prepares:
- One-Handed 100
- Two-Handed 100
- 48 debug perk points
- all 8 Steel melee test weapon families
- Steel Longsword auto-equipped
- +10000 Max Health test protection

Important debug lines:
[Requiem:MeleePerks] STATE
[Requiem:MeleeCleave] PRIMARY
[Requiem:MeleeCleave] SECONDARY
[Requiem:MeleePerkImpact]

Power Attack behavior from v0.84m is unchanged, including zero-Fatigue Charge gating, native visual Recovery, short movement Recovery and the longer independent attack-input Recovery.
