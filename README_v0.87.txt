MORROWIND REQUIEM v0.87 — IMPACT RESISTANCE
=============================================

PURPOSE
-------
Adds a unified physical Impact Resistance layer for stagger and special melee
knockdown. Armor Rating remains damage reduction; Impact Resistance represents
physical stability/poise.

IMPACT RESISTANCE
-----------------
Built from:
- armored body coverage (Light < Medium < Heavy),
- RAW equipped armor mass (perk weight reductions do not weaken stability),
- armor training (player: Evasion for Light, Armor for Medium/Heavy; NPCs use
  native armor skills),
- Juggernaut as a special capstone modifier,
- body size remains a separate physical stability factor.

A full trained heavy set is expected to sit around 60–70% Impact Resistance,
depending on raw mass. Ordinary stagger chance is multiplied by (1 - resistance).
The existing Juggernaut 90% ordinary-stagger resistance is applied after that.

SPECIAL KNOCKDOWN
-----------------
Stunning Charge and Devastating Cleave no longer auto-drop every normal humanoid.
They start from 100% knockdown chance against an unarmored equal-size target, then
Impact Resistance and size reduce that chance. A resisted knockdown always becomes
a guaranteed STAGGER instead of doing nothing.

Targets >2.5x attacker body volume remain too large to knock down and always
receive guaranteed stagger instead.

With a high-end full heavy set at high Armor skill, special melee knockdown should
usually land only around 30–40% of the time. A qualified Juggernaut can push this
down near the configured 10% floor.

UNCHANGED
---------
- Ordinary physical hits never random-knockdown.
- Weapon-family Normal/Power stagger identity from v0.86 is retained.
- 0.35 s ordinary stagger anti-stunlock remains.
- Attacker <=10% Fatigue cannot stagger/knock down.
- Bull Rush keeps its own mass-ratio model.
- v0.85a NPC armor-break hotfix is retained.
- v0.84m Power/Charge/Recovery behavior is retained.

TEST BOOTSTRAP
--------------
The startup Lua script now sets One-Handed, Two-Handed, Armor and Evasion to 100,
grants 48 debug perk points, melee test weapons, a full Iron comparison set and
+10000 Max Health.

Useful logs:
[Requiem:Impact] ... ImpactRes XX% ... stagger XX% ...
[Requiem:MeleePerkImpact] ... ImpactRes XX% | KDRes XX% ... knockdown XX% ...
