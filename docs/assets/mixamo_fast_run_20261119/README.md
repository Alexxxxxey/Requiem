# Mixamo Fast Run for Sprint — 2026-11-19

Current shoulder presentation: [user-approved4°V1 trial](../run_shoulders_20261119/relaxed_v1/README.md).
Its KF changes only clavicle rotations; source cadence/speed and prior runtime
fixes below remain. The210b6526… hash/profile on this historical page identify
the pre-shoulder source-pose baseline.

DECIDED / IMPLEMENTED / INSTALLED TRIAL, TEST / NOT FINAL.
Native selection/speed/clocks TESTED; continuous visual acceptance UNTESTED.

Later2026-11-19: [camera-switch recovery and before/after native evidence](camera_fix/validation.json).
Switching views rebuilt the animation object but did not refresh logical Run;
the old adapter stayed in idle after returning to third person. Re-submit
movement once the body KF is ready, preserve separate view masks and resume
Fast phase. Native three-round-trip regression passes; no source or balance
change. Full-profile equipped visual acceptance remains pending.

Later2026-11-19: [empty-Fatigue recovery fix and native edge checks](empty_fatigue_fix/validation.json).
Discard cached pause/finite-loop parameters when restoring ordinary Run, and
recheck Fatigue after movement payment before selecting Fast. Two negative
model controls and3042 native samples cover zero/near-zero held attempts,
depletion and release. The simple zero-only baseline did not reproduce the
reported full-profile freeze; user-profile confirmation remains pending.

The user selects `Fast Run.fbx` for Sprint and requests a matching gameplay
speed. Preserve source poses/stride and calibrate speed to original cadence,
as with ordinary Slow Run. Both clips use the original unmodified Robert
bind and skin; no Requiem Fit or Mixamo character mesh is installed.

| Neutral unarmored PLAYER | Slow Run | Fast Run Sprint |
| --- | ---: | ---: |
| Source cycle | 22/30=0.733333s | 16/30=0.533333s |
| Native root travel per cycle | 180.035226 | 236.715495 |
| Matching movement speed, units/s | 245.502581 | 443.841554 |
| Measured native mean cycle | 0.733316s | 0.533306s |

Chosen Sprint is1.80789× ordinary Run and5.38% above its previous421.2
units/s baseline. Central `movement.sprintSpeedMultiplier` becomes
1.4225690827822743 relative to the retained neutral Walk130 ×reference2.40.
Speed/equipment/armor modifiers retain their existing rules; the visual
clock scales with native Run speed /443.841554. These values retain source
timing at the neutral baseline, rather than fixing every actor to one cadence.

## Source and resources

Read-only source: `/Users/aleksey/Downloads/Fast Run.fbx`,25,121,456 bytes.
SHA256 `05f5de71fb50b1ed9014c059e958ea8f16571c1c9324a68e257873965aa8073c`.
One action,17 sampled poses/30fps, frames1–17 and3.016942m hip travel.
Native leg-length scale78.462073 produces236.715495 units per cycle.
No extra lean, foot-yaw, stride or recovery refinement is applied.
[Sampler provenance](import_receipt.json), [retarget receipt](fast_run.json).

Installed unique custom group: `requiemsprintforward` in
`Animations/xbase_anim/zz_requiem_sprint.kf`, SHA256
`210b6526f4f33a7cc7930c93e5efd673962b064cb62b7a5085e23dbade59268b`.
Ordinary `zz_requiem_kimodo_run.kf` remains byte-identical SHA8560edd7…a859.
The shared builder supports a group name; this custom KF does not override
ordinary `runforward`. Existing active authoring selection remains Slow Run.
[Installation receipt](installation.json).

## Runtime integration

Existing `movement.lua` remains the sole input/permission/Speed/Fatigue owner.
It calls `sprint_animation.lua`, a presentation adapter without engine
handlers, registration, controls or stat/resource writes. Public
[AnimationController](https://openmw.readthedocs.io/en/stable/reference/lua-scripting/interface_animation.html)
hooks select Fast only for permitted third-person forward land Sprint and
its existing braking tail. Preserve native movement options, priority/mask
and external vetoes. Equal Movement priority replaces the previous loop;
source phase is mapped by−5/96 to align the left footfall. On release,
restore the captured native Run group/options at the corresponding phase.
No repeated per-frame loop restarts or simultaneous Slow/Fast footfall tracks.

Native weapon/guard/hit/casting/death priorities remain above Movement.
First-person, NPC/creature, sideways/backwards, sneak, swim/flight/air,
immobility/knockout, Dodge, Power/Charge and locked ritual/channel contexts
do not acquire the custom Sprint pose. Existing0.30/0.60/0.12s ramps, Fatigue
costs, ordinary Run, Walk, NPC and special-movement speed rules remain.
The shared Sprint speed target changes only as authorized. Current-version
presentation resets on load/inactivity; no save schema/migration. No external
dependency, FBX, game profile or script registration changes; RU/EN share assets.

## Tests and visual evidence

- [Installed KF checks](installed-check.txt), [niftest](installed-niftest.txt).
- [Six Lua movement/presentation suites](movement-tests.txt).
- [Unchanged ordinary Slow Run](slow-regression.txt), [historical v4 regression](v4-regression.txt).
- [Front offline comparison](front_preview.gif), [side offline comparison](side_preview.gif).
- [Front six-phase sheet](front_contact.png), [side six-phase sheet](side_contact.png).

Left: Slow Run; right: Fast Run.90 frames/3s on the same real-time clock and
original Robert geometry. These are offline renders, **not game footage**.
Source direction maximum error0.56792°, native fixed limb lengths and closed
tracks pass.241 full-clip skin poses use195 exact triangle SAT checks where
front projections overlap; no leg-surface intersections found. Fast knee
flexion reaches133.0°/127.41°, thigh drive66.79°/64.33°. No pose changes were
made to force a particular projected-width/yaw statistic.

Native OpenMW0.51: [measurements](native-measurements.json),
[complete clean log](native-engine.log), [fixture scope](native-fixture.json).
Actual existing PLAYER movement/pose owner, private ordinary Robert female
Dunmer,2993 samples, zero Lua errors. Run→Fast Sprint→Run→idle passes; no
simultaneous Slow/Fast loops. Settled native speed mean443.862 units/s,
range443.841553–443.927399; five complete cycles average0.533306s. Ordinary
Run cycles average0.733316s before/after Sprint. Source periods are0.533333
and0.733333s respectively. Native clocks and speed are measured, not inferred
from the offline GIF.

Private input/ready interfaces and a fixed ordinary Fatigue-regeneration
boundary isolate movement; this is not a native Fatigue integration or full
Requiem-profile test. [Fixture scripts](fixture_scripts/player.lua) are evidence
only and never registered in gameplay. The temporary app was closed after
testing. Native UI showed only idle/menu; continuous foot planting, visual
transition quality, first-person/equipment/guard/casting combinations,
other rigs and slopes/stairs still require review. No native Fast screenshot
or continuous game video is claimed.

Fully restart OpenMW, compare ordinary Run with held Sprint, then release
Sprint while moving and stop. Assess the faster pose, its source cadence and
Run/Sprint blends in the normal game. No commit or ZIP was requested.
