# Lower Dive, surface transition and native inertial flight — 2026-11-20

DECIDED / IMPLEMENTED / INSTALLED TRIAL. The user confirms the prior Dive
works, requests half the height, a smoother underwater transition to swimming
and no ability to change movement direction during a jump. This supersedes
the original256-unit threshold and instant Swim handoff statements in the initial
[Dive trial](../run_to_dive_20261120/README.md), whose receipts remain historical.

## Current behavior

Central `movement.runningJumpAnimation.dive`: takeoff drop128 (was256),
minimum remaining air0.60s (was0.80), depth still192, surface transition0.45s.
The remaining-time change lets the lower cliff really qualify. A late short
entry can play the airborne clip faster to reach its head-first endpoint in
time. Existing geometry/path/witness/stance/effect gates remain.

The existing PLAYER jump presenter selects an authored bridge when native
Swim begins. Eleven unique groups in
`Animations/xbase_anim/zz_requiem_diveswim.kf` interpolate from the held Dive
endpoint into actual original native Swim tracks. The bridge ends on native
cycle phase0.45s; the presenter resumes that exact phase. Idle Swim uses its
start/stop fallback. The bridge's clock is intrinsic0.45s; the central setting
may retime it without changing its end pose. Source Dive is byte-identical.
No stock Swim group/assets or external animation bank is replaced.

Keep the brief physics-Swimming→animation-event wait; the flag can precede
the event by one update. Keep moving Swim's companion idle beneath the
bridge and do not treat the native airborne Jump stop at water as a ground
landing. New native swim direction, stance, hit, ground/cell, first-person,
load/inactive cleanup can release the overlay. Current load clears all owned
bridge names, including serialized transient playback. Underwater movement
and physics remain immediately native; there is no .45s gameplay lock.

`movement.nativeAirControl` compiles `fJumpMoveBase=0` and
`fJumpMoveMult=0` into the main `Requiem.omwaddon` through the narrow
`tools/build_movement_gmsts.py`. The multiplier was already0; the base
override is new. RU/EN contain no conflicting copies and remain exact.
OpenMW's [grounded takeoff and airborne control branch](https://raw.githubusercontent.com/OpenMW/openmw/openmw-0.51.0/apps/openmw/mwmechanics/character.cpp)
and [world-space launch inertia/gravity/collision](https://raw.githubusercontent.com/OpenMW/openmw/openmw-0.51.0/apps/openmw/mwphysics/movementsolver.cpp)
remain authoritative. New airborne input contributes no extra velocity;
turning the view/actor does not rotate the already-launched inertia.
The policy includes native airborne ground actors/falls/NPCs; ground,
swimming and flying/Levitate branches retain normal control. Horizontal jump
range loses the old air-control contribution. No Lua input/position/velocity
controller, jump-height/cost change, save schema, migration or legacy fallback.

## Evidence and limits

- [Runtime models](checks/runtime.txt):3 Lua syntax checks and5 focused models;
  real presenter/predictor,128/127 boundary, physics-water-before-Swim and Jump
  stop/companion-idle regressions, moving/idle phase handoff, direction/hit/
  first-person/lock/load interruption, high-FPS and existing Jump/Sprint/ramp.
- [Six consumers](checks/consumers.txt): backward/ordinary Run, power burst,
  Levitate, Jump/Slowfall and alcohol fall models pass.
- `test_dive_swim_transition.py`: deterministic installed KF,11 real track
  sets with exact held Dive entry and native phase endpoints, finite normalized
  120Hz rotations and fixed planar root; central native GMST build/idempotence,
  task-entry unrelated records/RU/EN/original Dive preserved. Native parser
  accepts the new KF. These are bounded track checks, not continuous skin/gear QA.
- PARTIAL native TESTED in unmodified OpenMW0.51, both original Robert sexes:
  eight cases each. Standing jump with new forward/strafe input stays at the
  same XY until landing; moving jump with reverse/strafe and actual yaw change
  keeps its original straight world trajectory. Low takeoff129 above water
  selects Dive. High/low/idle/moving/turn/FP→TP cases have advancing .45s
  surface bridges and subsequent native Swim; shallow water rejects Dive.
  [Female log](native/female.log)/[validation](native/female_validation.json),
  [male log](native/male.log)/[validation](native/male_validation.json).
  No engine/Lua errors in the passing logs.
- Additional native male Robert stop-during-bridge check passes:
  [log](native/stop.log)/[validation](native/stop_validation.json). Releasing
  movement switches to actual idle swimming and does not restore the stale
  forward cycle. Keep a companion idle only while movement is still requested.
- Private fixture isolates input/readiness/resources and includes production
  fall GMSTs. A preliminary platform-center takeoff landed on the platform
  again after air control was removed; final takeoff is at its actual edge.
  Initial native checks also exposed the water-event ordering and idle-entry
  cancellation fixed in the retained implementation. Those initial attempts
  are excluded from passing native evidence.

The user confirms the **previous** Dive worked. New bridge visual acceptance,
natural terrain, full profile/current-save replay/equipment, beast/NPC flight
remain UNTESTED. Existing cross-cell Dive cleanup is unchanged. No ZIP/commit.
Current native flight persistence remains engine-owned; presentation is
transient and reset on current-version load.

Offline original Robert side preview inspected: it shows the authored
head-first→horizontal movement. **This is not game footage**, and contains no
head/gear/water or real world trajectory.

![Offline original Robert surface transition](preview/contact.png)

[Offline animated preview](preview/preview.gif).

## Reproduction

Build/check commands: [DEVELOPMENT](../../DEVELOPMENT.md#dive-surface-bridge-and-native-no-air-control--2026-11-20).
Current runtime/asset/source hashes and settings: [receipt](receipt.json).
Use the retained [private fixture](native/fixture/openmw.cfg); remap its
private paths and data directory, select one `female_study.omwaddon` or
`male_study.omwaddon` as `SlowRunProbe.omwaddon`, provide unmodified vanilla
and original Robert resources plus this repository. Do not install fixture
scripts/addons in the normal profile. It automatically runs the eight cases
and exits; production saves are not loaded or written.

Fully restart OpenMW before the user's review. Try the previously successful
point, a lower bank over deep water, release forward at entry, and turn/press
opposite movement during a normal jump. Review feel and surface motion before
any further tuning.
