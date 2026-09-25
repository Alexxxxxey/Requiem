Morrowind Requiem v0.96z44 — HIDDEN TRAPS + PROBE INSPECTION

Scope of this build:
- Native "Trapped" status is hidden from door/container tooltips via sTrapped GMST.
- Actual trap spells remain untouched; opening a trapped object normally still triggers its real native trap.
- Desktop OpenMW probe input is handled through the normal Use/attack control (not object activation).
- Equip a Probe and aim at a Door/Container within the normal iMaxActivateDist range:
  1) First probe use is inspection only; the native probe attack is suppressed and 1 Probe use is consumed.
  2) If trapped: message says the trap is detected and that exact trap is remembered.
  3) If safe: message says no trap was detected; the inspection still consumes 1 use.
  4) On a detected trap, later Probe uses are passed through untouched to vanilla OpenMW disarm logic.
- Detection itself is guaranteed in this first pass. Security chance is NOT used for detection yet.
- Vanilla disarm chance, Security XP, trap strength, lockpicking and probe-quality formulas are unchanged.
- Detected trap state is saved/restored. If the trap spell changes, the object must be inspected again.
- Because OpenMW 0.51 has no per-object native tooltip override, a detected trap is confirmed by the message rather than restoring the native "Trapped" line for only that object.
- Dedicated test bootstrap grants 5 of the best available Probe record.
- Previous Marksman test bootstrap is disabled for this test build.

Debug tags:
[Requiem:HiddenTraps]
[Requiem:HiddenTrapsTest]
