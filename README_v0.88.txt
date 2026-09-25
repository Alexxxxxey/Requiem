MORROWIND REQUIEM v0.88 — BLOCK OVERHAUL

Install as the next full test build over the existing Requiem setup.
The startup bootstrap prepares Block 100, a Steel Longsword + Iron Shield, 64 perk points, +1000 carry capacity, +500 maximum Fatigue and +10000 maximum Health.

Primary tests:
1. Open perk UI: every perk should show its skill requirement; parent-perk names should not be repeated in the tooltip.
2. No Defensive Stance: hold Guard while moving -> WALK.
3. Defensive Stance: hold Guard -> RUN allowed, SPRINT denied.
4. Unstoppable Charge + shield: hold Guard + sprint forward -> SPRINT allowed; collision should stagger or attempt special knockdown through Impact Resistance.
5. Ordinary shield absorption progression: base 35%; Improved ~43.75%; +Strong Grip ~61.25%; +Experienced reaches 90% cap at ideal Fatigue/weight conditions.
6. Weapon ordinary absorption: base 15%; Improved 18.75%; +Experienced 28.125% before Fatigue/weight factors.
7. Perfect timing: without Masterful Parry ~75% absorption; with it 100%.
8. Strong Grip: equipped shield should display/use 75% less Effective Shield Weight (stacking with other explicit armor-weight perk multipliers).
9. Experienced Blocking: Guard cost reduced and successful ordinary blocks refund 25% of paid contact cost.

Elemental Protection is visible in the tree but its directional magic-projectile application is intentionally deferred on OpenMW 0.51. It does NOT fall back to caster direction and does NOT grant blanket/AoE protection.
