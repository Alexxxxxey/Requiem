# Ordinary bed roll: legs, bearing and arm timing — 2026-11-21

IMPLEMENTED / INSTALLED. The ordinary integrated-pillow prone entry now turns
without the rejected thigh winding/skin collapse. Knees follow the pelvis,
one foot draws back before passing the other ankle, and hip/chest bearing is
fitted together. Hands stay near the abdomen while supine, then move toward
the head **during** the turn, as requested in the user's follow-up.

The existing `bed_sleep_study.py` fitter owns this correction. Art settings are
centralized in `sleep_variants_v1.json.proneRoll`: body turn4.0–6.1s, arm motion
4.15–5.5s, total entry/reverse6.4s. Clearance acts on the final blended skin;
Head is adjusted locally without pulling the chest/arm hierarchy. There is no
new runtime owner, movement mechanic, balance value or save field.

![Final roll, side and top, half speed](female_roll_slow.gif)

[Male slow preview](male_roll_slow.gif) · [Actual OpenMW motion](native_roll.gif)

## Verification

- **TESTED bounded:**97 poses/body at30Hz, side and top;772 packed-KF samples
  across both ordinary Robert sexes/directions at60Hz. All changed poses were
  inspected; the tail after5.5s is identical to the already-reviewed leg fix.
  Every pose is retained in `female_frames/096.webp`–`192.webp` and
  `male_frames/096.webp`–`192.webp`; each file pairs side/top. The16 numbered
  contact sheets show every frame in order.
- [Regression receipt](regression.json): thigh twist≤72.38°, no full winding;
  rolling hip gap0.58–1.59 units, versus the rejected18-unit bridge. Hands
  remain9.65 units on the abdomen side of Chest at the pre-roll checkpoint,
  and move to the head side during the turn. [Timing comparison](arm_timing.json).
- [Triangle contacts](contacts.json): zero tested opposing-leg and forearm
  versus chest/neck/head crossings over97 poses per sex. These are surface
  checks, not force simulation or acceptance of every adjacent skin seam.
- [Bank checks](bank.json), [tiers](tiers.json):1552 groups per rig, neutral
  endpoints, closed rest loops, finite tracks and fine-tier phase consistency.
  Reversed rise agrees within0.000069 translation units. Two native KF parses
  pass. The known-bad pre-fix bank fails the targeted regression.
- [Rendered/packed equivalence](render_equivalence.json): every rendered skin
  position agrees with the final full bank within0.000040 units. The rendered
  authoring preview represents the final packed motion within this tolerance.
- [Native receipt](native.json), [log](native.log): four complete speed1
  entry/loop/rise cycles in OpenMW on ordinary female/male Robert, south/north,
  at placed Morrowind ref0x028371 in Caldera, Shenk's Shovel. South views are
  low side, north views overhead. All four final cases use the corrected
  ordinary group. The pose-only fixture deliberately fixes the family to
  `bed`; it does not certify a route on the wall side. Source fixture scripts
  are in `native_fixture/`. Existing missing-video/race-spell warnings occur;
  no Lua errors. Normal game configuration and saves are untouched.

![Native female, hands during the turn](native_case_1.jpg)

Native frames for entry and reverse are retained in `native_frames/`, with
actual controller timestamps in the receipt. The fixture root settles by1.11
units before the reviewed roll and remains stable, with zero yaw drift.

## Preserved scope and limits

Only194 ordinary prone entry/reverse groups per lowpillow rig change;1358 other
groups remain. Unedited packed knots have zero component difference after
equivalent quaternion signs. All12 rest source loops and10 other prepared
entries remain byte-identical. [Preservation hashes](preserved.json) cover the
47 owned bed/pillow NIFs and both original Robert body references. The main
bed/hammock banks, special mount choreography, random sleep choice, pillow
shape and existing Lua/gameplay/save owners are unchanged. [Installed hashes](installed.json).

UNTESTED: final user acting acceptance, normal PLAYER rest UI/current-save
replay, every placed route/outfit/head/body replacement and native beast
appearance. The beast bank is assembled/parser/tier/endpoint checked with its
existing Robert authoring proxy; that proxy is not beast visual evidence.

The [original rejected audit](../sleep_roll_frame_audit_20261121/README.md)
remains historical evidence. The intermediate early arm lift was superseded
by the requested timing above. No dependency edits, old-save migration, ZIP
or commit were made.

To repeat the installed geometric check:

```sh
python3 tools/test_sleep_roll.py --output /private/tmp/sleep-roll-check
```

Use the project's NumPy/SciPy environment. Optional `--before` checks scope
against a pre-edit animation snapshot; `--rejected-assets` checks known-bad
negative controls. Neither is required for the installed positive check.
