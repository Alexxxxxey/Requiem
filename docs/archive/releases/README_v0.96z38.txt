Morrowind Requiem v0.96z38 - MARKSMAN POWER SHOT + STUNNING PRECISION

NEW PERKS
1) Power Shot
   - Marksman 75
   - Requires Marksman's Focus
   - Does NOT require Quick Shot or Rapid Reload
   - Up to 70% bonus ranged stagger chance
   - Impact Resistance and target body size reduce the perk roll
   - Targets above body-size factor 2.0 receive no bonus Power Shot roll

2) Stunning Precision
   - Marksman 100
   - Requires BOTH Power Shot and Penetrating Shot
   - Any successful ranged stagger attempts a ~1.0 second paralysis-like engine knockout
   - Requiem temporarily injects negative Fatigue only to enter the engine-owned state,
     then restores exactly that injected amount

TEST
- Starter sets Marksman 100 and ensures 16 available perk points.
- Buy Ranged Combat Training -> Eagle Eye -> Marksman's Focus -> Power Shot.
- Power Shot can be bought without Quick Shot/Rapid Reload.
- Buy Precise Aim -> Piercing Shot -> Penetrating Shot.
- Stunning Precision should then become available.
- Shoot ordinary humanoids and inspect:
  [Requiem:MarksmanImpact]
  Power Shot | baseBonus=70.0% finalBonus=... totalStagger=... roll=...
- With Stunning Precision, successful stagger lines should show StunningPrecision=true
  and outcome=KNOCKDOWN.

TUNING
balance_config.perks.marksman.powerShot.staggerChancePercent = 70.0
balance_config.perks.marksman.powerShot.maximumTargetBodySizeFactor = 2.0
balance_config.perks.marksman.stunningPrecision.stunDurationSeconds = 1.0
