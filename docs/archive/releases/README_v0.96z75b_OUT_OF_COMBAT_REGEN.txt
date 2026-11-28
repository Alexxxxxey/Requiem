Morrowind Requiem v0.96z75b — OUT-OF-COMBAT RESOURCE REGENERATION

Player only:
- Magicka regeneration x2 outside combat.
- Fatigue regeneration x2 outside combat.
- SEARCHING and COMBAT are combat => x1.
- WARNING, SUSPICIOUS and UNAWARE are out of combat => x2.
- After the last SEARCHING/COMBAT state, x1 is held for 1.50 seconds before x2 resumes.
- Native/engine combat is an additional safety fallback and also forces x1.
- All live threat observers are checked; one WARNING actor cannot hide another actor in SEARCHING/COMBAT.

The multiplier is applied to the final PERCENTAGE-BASED Requiem regeneration rate after normal Willpower/Endurance and external percentage regeneration bonuses.
Flat Restore Magicka/Fatigue effects (points per second or instant points) are separate and are NOT multiplied by x2.
NPC regeneration is unchanged.

DEBUG TEST BUILD:
- After startup the player's Magicka and Fatigue are reduced to 30% so the rates can be observed immediately.
- Resource-regeneration mode transitions are logged.
- Character Sheet regeneration tooltip displays the current x1/x2 mode.
