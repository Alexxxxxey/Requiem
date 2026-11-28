Morrowind Requiem v0.96z81ah

Changes
- Birthsign detail panel now reserves fixed vertical space for abilities/powers/spells.
  Switching between signs with different effect counts no longer moves the footer or neighboring UI.
- Birthsign status/error slot is also fixed-height.
- Requiem class slot counts remain sourced from balance_config.chargen.class.
- Current configured class layout is now 3 Major + 1 Minor + 2 Favored Attributes.
- Both normal post-chargen editor and legacy/debug Character Profile use the same configured counts.
- Stale 3+3 comments/help source text were cleaned up to avoid future hardcoded UI assumptions.

Current class category mechanics
- Major: +20 starting skill; learning x1.40.
- Minor: +10 starting skill; learning x1.20.
- Other: learning x1.00.
- Matching class specialization additionally gives +5 starting skill and +0.15 learning multiplier.
