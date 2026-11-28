Historical total-lean-only trial. Its lumbar curvature is superseded by the
[current spine-shape correction](../walk_lumbar/README.md). The evidence below
still describes the earlier bank; it did not verify inter-segment curvature.

# Sneak Walk turn torso bend — 2026-11-22

DECIDED / IMPLEMENTED / scoped TESTED. The user accepts the borrowed ordinary
Run turn for fast Sneak and requests a slow-turn torso bend like current
Sneak Walk. Measure `requiemcrouchforward` (mean34.995°, about32.6–37.1° through
its cycle) and fit the ordinary Walk turn to that mean. The result is about
34.89–35.00°, compared with the original Walk turn's roughly4° backward lean.
Retain its1.00s choreography, heading bins, arm gesture and speed1.

- [Slow turn, both ordinary Robert bodies](slow.gif)
- [Slow90° case](slow-quarter.gif) · [Contact sheet](slow-contact.png)
- [Accepted fast Run control](fast.gif)
- [Build measurements](build.json)
- [16 body/side/heading geometry cases](geometry-check.json)
- [Native cases, source hashes and Run preservation](openmw-check.json)
- [Runtime checks](runtime-check.txt)
- [Female native log](female.log.gz) · [Male native log](male.log.gz)

The same owner selects `sneakWalkingBent` / `requiemlowwalkturn*`; fast Sneak
keeps `running` / `requiemjogturn*`. The common torso-tilt fitter retains foot
targets with anatomical leg IK and preserves the original head gaze. Both
Robert soles are rechecked after fitting. Overall source foot XY error is
below0.15 units, planted-window XY error below0.007, vertical error below0.104
and gaze error below0.00043 radians. No leg reach was clamped. These are actual
KF/body FK and skin checks, not native bone telemetry.

A separate additional KF preserves all accepted shared-bank bytes, including
ordinary Walk/Run/Sprint and the user-accepted fast turn. Existing ordinary
Walk/Run metadata and the fast-Sneak config line remain unchanged. Main return
blending adds the new prefix with the existing0.18s duration; the new bank
uses the same0.08s entry and zero blend between heading bins. Recipient Sneak
phase recovery, free input/camera and all common gates keep their existing
owner. No gameplay speed/cost, save schema/migration, localization, dependency
or omwscripts registration changes. The package manifest includes Animations.

TESTED: deterministic standalone derivative rebuild, KF parser, three Lua
syntax files, six focused runtime/consumer suites and16 Robert geometry cases.
Both ordinary Robert0.3 bodies pass private OpenMW0.51 left/right/full/90°
turns, alternating input, side/gait changes, advancing recipient loops and two
actual inventory pauses each. Slow turns use the bent family and fast turns
keep ordinary Run at speed1. The full shared bank was preserved by SHA256.

UNTESTED: user visual acceptance of the new slow torso/remaining hip-height
and entry-exit fit, terrain/slopes, footstep audio and native save replay.
The generated build receipt records authoring; test status is separate.
No commit or ZIP. Standard profiles/saves and third-party files are untouched.

Build through `tools/build_sneak_walk_turn.py`. Artist source/reference/sampling
are in `full_turns.json/sneakWalkingBent`; its target is measured from the
accepted gait. It updates the same central `source_turn_data.lua` and existing
build metadata. Full crouch builds regenerate this derivative last.

GIFs pair native F12 stills, male left/female right, approximately10Hz with
measured timing and a350ms end hold; not full-framerate video. Fixture sound
is disabled. [Retained scripts/configuration](fixture/) use original private
paths and existing Male/FemaleWalkProbe records from
`walking_refinement_20261120/native/fixture`; rebase paths to replay. Restart
OpenMW for the new KF/YAML/Lua.
