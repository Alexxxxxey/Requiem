Requiem v0.96t test

Primary new check:
1. Open Stats Window.
2. Under Current Bonuses find "Шум движения" / "Movement Noise".
3. With no armor it should show 100%.
4. Equip heavier armor and verify the percentage rises.
5. Hover the row: tooltip should show armor weight and creep/walk/run/sprint noise percentages.

Hearing test from v0.96r remains active and should use the same armor/movement multipliers.


v0.96t combat-state semantics
-----------------------------
RequiemThreat.isInCombat() is now TRUE only in SEARCHING and COMBAT.
SUSPICIOUS and WARNING are not combat.
RequiemThreat.isThreatened() remains TRUE from SUSPICIOUS upward.
RequiemThreat.isDetected() remains TRUE from WARNING upward.
RequiemThreat.isEngineCombat() remains native/actual Combat only.
