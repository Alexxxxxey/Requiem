# Turn → Sprint recovery and posture — 2026-11-21

IMPLEMENTED / scoped TESTED. Fix the reported loss of movement animation when
Sprint is requested during a turn, and the later heel/body-posture feedback.

The finite turn released its group, but native logical Run did not change and
no new Run animation event was guaranteed. The Sprint presenter waited for a
missing movement group. The private baseline reproduced `idle` throughout
right/left Run→Sprint requests. The existing Sprint presenter now adopts an
already authorized Sprint from idle/empty/native-turn movement lanes and uses
an explicitly infinite loop, even when captured native options were finite.
No new input/policy owner. First person, higher actions and Walk/Sprint
permission/resource gates remain authoritative.

![Native turn to Sprint](handoff.gif)

The existing Robert sole regions now calibrate the non-cyclic Walk-turn sole
basis, with a soft **12° supporting heel-pitch cap**. Swing/toe-off remains.
Maximum support pitch falls **57.79°→12.06°** on the female reference; both
original bodies pass a14° interpolation bound and actual foot-surface checks.

Run turns retain **16° forward lean**, matching accepted Slow Run mean16.39°.
The previous turn averaged4.09° backward. Anatomical hip-axis tilt, fixed-length
leg fitting and retained foot targets keep the body centered; head orientation
is restored so gaze stays forward. Artist values are `full_turns.json` /
`walking.soleFit` and `running.forwardLeanDegrees`. Timing, plant settings and
gameplay balance are unchanged.

![Walk supporting heel](walking.gif)

![Run forward lean](running.gif)

Actual private OpenMW0.51 recordings: original Robert0.3 male left/female right,
common clothes, flat floor, fixed review camera. GIF delays follow native
simulation time; recording rate is lower than game playback. Standard game
profile/saves were not loaded or changed.

[Native baseline/fixed checks and exact hashes](openmw-check.json)
· [Geometry and preservation](geometry-check.json).
The baseline and final logs are compressed alongside the recordings. Both
bodies pass right/left and early/late handoffs, standing→Sprint,
Walk→Run→Sprint, Walk rejection, FP switch/return, actual inventory pause/resume
and final gait recovery. Every post-handoff Sprint stage has an advancing
`requiemsprintforward` loop. Both updated posture clips were visually reviewed.

TESTED: integrated actual source/Sprint presenters with no native Run refresh
(pre-fix test fails), pause/FP/higher-action gates and existing consumer models;
KF/niftest, sole/floor/lean/heading checks,126 preserved unrelated groups.
Geometry is shipped-KF FK and original weighted skin, not native bone readback.
`--expect-old-posture` enforces the old heel/lean defects when using a pre-fix
bank as the comparison. No new localization, registration, save schema,
migration, external edits, ZIP or commit. Normal terrain, current-save replay
and subjective feel remain UNTESTED. Restart OpenMW for Lua/KF changes.
