Morrowind Requiem v0.96z77 — PICKPOCKET DETECTION & XP

Accepted flow
- Normal Activate NPC: ordinary dialogue.
- Sneak + Activate NPC: Inventory Extender pickpocket Container.
- Requiem remains authoritative for item classes, perk gates, skill requirements, detection and XP.

Detection
- Item success itself has no RNG.
- When an item is clicked, the player-side Requiem Threat system checks the victim's own observer pulse.
- If awarenessDetected=true for that victim, the attempt FAILS before the item is moved.
- Requiem commits a witnessed Theft crime with victimAware=true and closes the pocket window.
- If the victim has not confirmed detection, the theft succeeds deterministically.
- v0.96z77 intentionally checks the victim specifically; third-party witness handling is not added in this pass.

XP
- Base successful Pickpocket XP by tier remains 1.0 / 3.5 / 8.0.
- Target-level penalty now multiplies this XP by +5% per requirement-penalty point (maximum +50% at +10).
- No XP is granted for a caught/failed attempt.

Expected debug lines
- IE_ROW_STEAL_REQUEST|...|victimDetected=false/true|awareness=...|visual=...
- STEAL_OK|...|xp=...
- XP_AWARD|xp=...
- or CAUGHT|...|crimeCommitted=true|crimeSeen=true
