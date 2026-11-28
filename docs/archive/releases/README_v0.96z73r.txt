Morrowind Requiem v0.96z73r

Lockpicking usability + anti-bruteforce pass.

1. Damaged identical picks first
Automatic selection, exact-record lookup, replacements, and the in-minigame selector now prefer the LOWEST remaining condition among otherwise identical lockpicks. Explicitly equipped picks remain authoritative at session start.

2. In-minigame lockpick selector
A right-side panel lists every currently usable lockpick type with its native game icon, name, current lowest condition, native quality and count. Click a row to switch the physical lockpick. Switching is allowed only when the wrench is released and the cylinder has returned to zero.

3. Improved one-time help
The help is now v2 and will appear once even on saves that acknowledged the old help. It explains tension, visual feedback, durability, Security/quality effects, the selector, damaged-first behavior and Esc.

4. Pick angle is frozen while turning
Mouse movement is completely ignored while the tension button is held. Releasing does not snap the pick to the cursor's held position; only a new mouse move after the cylinder has returned to zero changes the angle. A new tension attempt also waits for that reset.

5. Harder / less brute-forceable locks
Sweet spots: 30 / 22 / 15 / 9 / 5 degrees.
Security bonus at 100: +25%.
At Security 90: ~36.8 / 27.0 / 18.4 / 11.0 / 6.1 degrees.

Every failed mechanical stop causes discrete wear. Base raw wear is 0.8 / 1.2 / 2.0 / 3.2 / 5.0 by tier, multiplied by severity 0.75..1.50 depending on how far the cylinder could turn, then divided by native pick quality. Far-off blind guesses therefore cost more than near-sweet refinements. The existing 0.60s free reaction window remains; holding past it still adds heavy continuous damage.

6. Replacement selection now respects the same Best / Weakest / Equipped-only setting as initial selection.

3D lock visuals, camera behavior, XP, traps and probes are unchanged.
