# Travel-aware moving Sneak support — 2026-11-22

SUPERSEDED / rejected visually by the user. Current moving Sneak uses the
[ordinary Walk/Run source trial](../borrowed_sources/README.md). Measurements
below remain historical; these bespoke groups are not selected by that trial.

DECIDED / IMPLEMENTED / scoped TESTED. The previous turn held each planted
ankle relative to the actor, so it travelled along the ground with the actor.
The same heading-bin bank now fits backwards ankle travel against the central
slow/fast plant profile. Stances are centered around their travel interval;
swings place the next foot ahead. The existing owner follows observed forward
actor displacement, not just speed magnitude: native smooth movement retains
off-axis momentum after yaw has already changed. Ten degrees of opposite yaw
releases to the live gait and retains the existing quiet-input rearm guard.
No actor teleport, input/camera lock or parallel owner.

- [Slow turn](slow.gif) · [Fast turn](fast.gif)
- [Slow 90° case](slow-quarter.gif) · [Fast 90° case](fast-quarter.gif)
- [Slow contact sheet](slow-contact.png) · [Fast contact sheet](fast-contact.png)
- [Native cases, configuration and hashes](openmw-check.json)
- [KF plus native actor-path reconstruction](world-support-check.json)
- [128 phase/side/heading/body support cases](travel-check.json)
- [Full-clip joins and negative old-bank control](flow-check.json)
- [Source geometry and420 preserved prior groups](geometry-check.json)
- [Runtime checks](runtime-check.txt)
- [Female native log](female.log.gz) · [Male native log](male.log.gz)

TESTED in private OpenMW0.51 with ordinary Robert0.3 female and male bodies,
common shirt/pants and the actual Requiem movement owner. Both sides, full and
90° turns, alternating yaw, sideways interruption, gait toggle, advancing
returns and actual slow/fast inventory pauses pass. One male slow-left return
occurs at the stage boundary; its owned loop advances in the following stage
before the next turn begins. The receipt records that scope explicitly.
Private rests reset the actor between independent gait suites; no mid-suite
recenter occurred. Standard profiles/saves and third-party files are untouched.

Across inspected full-turn support windows, reconstructed world ankle drift
falls from at most15.69 to0.412 units slow, and11.43 to0.738 fast. This uses
actual KF/body FK plus recorded native actor position/yaw. It is not native
bone/sole readback, does not include native crossfades, and compares windows
whose durations differ with travel timing; no controlled percentage gain is
claimed. The128 offline cases give maximum0.184 units modelled world drift
and positive foot/knee skin clearance. Parser and six focused runtime/consumer
models pass, including travel-rate changes, sideways/backwards momentum,
opposite-yaw handoff, pause/recovery and previous Walk/Run/Sprint consumers.

Artist `travelSampleFps=120` refines fitted leg keys while retaining previous
torso/arm keys. Both bodies' actual soles are rechecked after anatomical fitting.
Central `sourceTurn.travelSupport` is `minimumPlayback=.10`,
`maximumPlayback=4`, `reversalDegrees=10`. Nominal source durations remain
1.15/0.80s, but actual playback now follows travel. Existing plants/recovery,
top locomotion speeds, stamina/detection, kneeling idle/turns and420 unrelated
clip poses/timings remain. Save schema, localization and registration are unchanged.

KNOWN ISSUE / UNTESTED: a90° turn still exits the half-turn mid-source; its
support reconstruction retains up to about4 units drift and the source/gait
crossfade gap remains. Reach fitting deepens the hips in some fast phase/
heading variants; the height proposal from the review is still pending.
Arbitrary off-axis steering, slopes/obstacles/collision, footstep audio,
native current-save replay and user visual acceptance are untested. This is
baked support rather than general runtime foot IK.

GIFs pair native F12 stills (male left, female right), approximately10Hz with
measured intervals and a350ms end hold; they are not full-framerate video.
The fixture has sound disabled. Its [retained scripts/configuration](fixture/)
use original private paths and the existing Male/FemaleWalkProbe scene records
from `walking_refinement_20261120/native/fixture`; rebase paths to replay.
Run native OpenMW outside a shell sandbox that denies LaunchServices; failed
startup attempts were not used as accepted test evidence. Restart OpenMW after
changing Lua/KF/YAML. No commit or ZIP was created.
