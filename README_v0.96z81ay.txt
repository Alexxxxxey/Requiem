Morrowind Requiem v0.96z81ay — Alcohol + Intoxication

- Replaces native alcohol Fortify/Drain Attribute effects with focused Requiem bonuses.
- Adds persistent Alcohol Level (0..100), decaying at 0.10/s.
- Negative effects come only from intoxication stage; individual drinks have no unique negative effects.
- Light: no gameplay penalty.
- Drunk: +5% spell cost, +10% movement noise, mild bow/crossbow sway.
- Strong: +15% spell cost, +10% attack/block Stamina cost, +25% noise, -5% movement, stronger ranged sway.
- Severe: +30% spell cost, +25% attack/block Stamina cost, +50% noise, -10% movement, -15% Sprint multiplier, strong ranged sway, occasional movement stumble.
- Ancient Dagoth Brandy immediately sets Alcohol Level to maximum and has no positive effect.
- Positive drink identities: Shein stamina efficiency; Mazte/Greef/Sujamma melee; Flin melee+magicka regen; Cyrodiilic Brandy stamina efficiency+magicka regen; Nord Mead/Vintage Brandy melee+impact resistance.
- Dedicated startup test script grants 3 of every base alcohol record.
- All balance values are in scripts/Requiem/balance_config.lua -> alcohol.
