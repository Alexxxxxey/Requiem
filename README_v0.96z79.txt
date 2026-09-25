Morrowind Requiem v0.96z79 - Health Regeneration

Focused implementation pass for Fortify Health Regeneration.

Formula:
  finalPercentMaxHealthPerSecond = 0.20 * (FortifyHealthRegenerationMagnitude / 100)

Examples:
  no effect: 0%/s
  +50%: 0.10% Max Health/s
  +100%: 0.20% Max Health/s
  +200%: 0.40% Max Health/s

Health regeneration does NOT receive the current out-of-combat x2 multiplier.
Restore Health remains a separate flat restoration mechanic.

Test bootstrap:
  after ~3 seconds current Health is set to 50%;
  cast "Alchemy Test: Health Regeneration" (+50%, 60 s).
Expected at 100 Max Health: +0.10 HP/s.
