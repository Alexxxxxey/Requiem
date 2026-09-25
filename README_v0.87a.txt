MORROWIND REQUIEM v0.87a — CHARGE CONTACT + IMPACT HOTFIX

Purpose
-------
Hotfix for the sprint Power Attack / Charge playtest from v0.87.

1. Charge native-contact brake
   OpenMW resolves melee reach at the animation Hit key. During a fast Charge the
   player could visually pass through an NPC before that exact check. v0.87a
   exposes the exact Charge STRIKE window and adds a player-side contact helper.

   The helper DOES NOT create damage and DOES NOT extend weapon reach. It only
   detects an actor already inside 95% of the weapon's native OpenMW melee reach
   and stops forward/side movement for the remainder of that Charge. The ordinary
   OpenMW native Hit remains authoritative, so there is no duplicate/synthetic hit.

   Debug marker:
     [Requiem:ChargeContact] BRAKE | ... native Hit remains authoritative

2. Impact runtime hotfix
   v0.87 called a removed/global getAttackerExhaustion helper from combat.lua.
   This caused eventHandler[Hit] Lua errors on real melee contacts. Exhaustion is
   now owned by impact_model.lua and combat.lua calls it explicitly.

Testing
-------
The startup Lua test remains automatic and sets 1H/2H/Armor/Evasion to 100,
grants 48 perk points, equips a Steel Longsword, and provides the v0.87 equipment.

Primary test:
- buy Powerful Charge (and Stunning Charge if desired);
- repeatedly sprint directly into the same guard while holding a Power Attack;
- when you enter native reach during Strike, expect ChargeContact BRAKE;
- a native [Requiem:Damage] line should follow if the target remains valid/in arc;
- there must be NO getAttackerExhaustion eventHandler[Hit] Lua error.

Regression:
- zero Fatigue must still deny Charge;
- ordinary moving Power Attack behavior is unchanged;
- v0.87 Impact Resistance / stagger / special knockdown remain unchanged;
- v0.85a NPC armor-break fix remains unchanged.
