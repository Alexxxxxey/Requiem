# Walking FBX — shared native trial, 2026-11-20

DECIDED / IMPLEMENTED / INSTALLED TRIAL, NOT FINAL. The user's supplied
Walking replaces third-person native forward Walk on the original Robert rig.
The later toe-walking observation is reproduced and corrected. No anatomical
sex variant, new movement controller or rejected female pack is introduced.
Final user appearance acceptance remains UNTESTED.

Current delivery uses this source for women's forward Walk. Men use the
standard Morrowind animation. The `walkforward.kf` here is the reference
before the female arm fit.
[Current bank delivery](../../DESIGN/MOVEMENT.md#standard-male-forward-walk--2026-11-20).
[Foot pitch correction](../walking_swing_20261120/README.md).
Forward shoulders are lowered12°with18°upper-arm clearance;
native backward Walking is installed. [Arm correction](../walking_arm_clearance_20261120/README.md),
[earlier direction/clock evidence](../walking_refinement_20261120/README.md).
The initial foot-only pass below remains the foot-support reference.

## Source and installed outputs

- Read-only `/Users/aleksey/Downloads/Walking.fbx`, SHA256
  `4573f4c749a9cf7186d53cd274487a0ced186b0d1b233f8f242a1b19ec53938d`.
- Existing Mixamo importer, action `Armature|mixamo.com|Layer0`, frames1–30,
  30fps,29/30s loop. Retained `motion.npz`, `skeleton.json` and
  [import receipt](import_receipt.json); this is direct Mixamo transfer,
  not a new Kimodo inference.
- Central art profile: `tools/animation_assets/mixamo_walking_trial.json`.
- Current [KF](walkforward.kf) and [build receipt](walkforward.json).
  Both installed paths contain identical SHA256
  `3d10fc6454177da8cfe493c148f18a8da5adcbb8183171b1c5a86d85363f2d8a`:
  `Animations/xbase_anim/zz_requiem_walk.kf` and
  `Animations/xbase_anim_female/zz_requiem_walk.kf`.

A common-only replacement still played stock female loop9.666667–10.733334
in the initial native probe. Adding the same KF after the female source fixes
that; final male/female third-person keys are0–0.966667. This agrees with
OpenMW0.51's base-then-default-skeleton loading order in
[NpcAnimation](https://raw.githubusercontent.com/OpenMW/openmw/openmw-0.51.0/apps/openmw/mwrender/npcanimation.cpp).
These are two delivery paths for one shared clip. The separately rejected
`zz_requiem_female_locomotion.kf` stays absent. First-person, beast and side
Walk banks are not replaced; backward Walk is now added in its own two paths.

## Heel correction and retained motion

The initial transfer's lowest toe touched the floor while heel sole patches
remained several native units higher. Constant root grounding alone therefore
did not solve toe walking. The [before KF](toe_support_before_walkforward.kf)
is retained as a failing heel-support control, with original
[L](foot_roll_before_L.json)/[R](foot_roll_before_R.json) surface measurements.

`refine_walk_support.py` operates only when the existing builder's optional
`footPlant` profile is enabled. It measures original weighted Robert heel and
forefoot sole patches, including calf weights; derives a periodic support
interval from forward foot velocity; calibrates the Foot→Toe/sole pitch basis;
and levels heel/forefoot in midstance. Smooth entry20%/exit32% of support keep
heel-strike/toe-off roll.8°additional dorsiflexion keeps the swinging toe clear.
The foot fit changes only the two Foot rotation channels; subsequent actual-skin grounding
changes visual root Z at960Hz over the120Hz local pose. No runtime IK.

The source horizontal stride127.1151native units,29/30s cycle, original leg
width, knees/torso, local elbow/wrist/finger curves and native Walk grip remain.
The later12°clavicle and18°UpperArm corrections follow this foot fit.
Existing neutral
Walk130 units/s gives native playback about0.9886 and a0.978s actual cycle.
No balance change was needed. [Eight protected file hashes](preserved_before.json)
pin accepted Run, Sprint, running jump, directional bank, movement/presenter,
balance config and script registration. Custom diagonal Jog remains disabled.

## Bounded verification

[Asset validation](validation.json) / [check log](checks/walking.txt):

- Deterministic installed identity in both banks; finite normalized/closed
  pose tracks, source cadence/root XY, two SoundGen cues and native Walk grip.
- Only Foot pitch/root Z differ from the unplanted transfer. Other source-bone
  direction error stays below0.215°using explicit unrelaxed arm/unplanted Foot
  references rather than weakening the global threshold. The current asset
  test also measures the12°shoulder correction and exact foot-fit preservation.
-241 fixed-length leg/skin poses on each unchanged original Robert body:
  no left/right leg intersections. Full-support heel/forefoot mean-height
  difference below0.0016native units; sole minimum within0.0008 of the floor.
  Rounded heel/ball patches lie about0.54–0.58units above the lowest skin
  vertices. Toe-off heel rise remains. The old toe-only KF fails this check.
- Source FBX/NIF and eight protected runtime/config assets remain exact.
  Shared [shoulder](checks/shoulders.txt), [jump](checks/jump.txt) and
  [furniture](checks/furniture.txt) authoring regressions pass after the opt-in
  foot helper. Earlier same-task [ground](checks/ground.txt) and [V4](checks/v4.txt)
  checks pass. OpenMW `niftest -q` accepts both installed files (exit0,
  [empty successful parser log](checks/native_parser.txt)).

Initial foot-only side before/after and male-front previews were inspected on original
Robert skin, without native head/gear. They are **not OpenMW footage**:

![Before/after side poses](previews/female_side/contact.png)

[Side motion comparison](previews/female_side/preview.gif) ·
[Male front motion](previews/male_front/preview.gif)

Initial foot-only pass, PARTIAL native TESTED: actual `movement.lua` in a private OpenMW0.51
flat-floor profile, one26s PLAYER sequence per original Robert sex. Both pass
Idle→Walk→Run→Walk→Stop, first-person Walk→third-person Walk and final Idle.
Third-person clock rates0.9886–0.9891 match source velocity; first-person keeps
its own stock keys209.066666–210.066666 and advances. Native Walk remains130
(existing float-adapter feedback within0.06), ordinary Run245.5026. World
travel is recorded separately and includes native body scaling; do not equate
its rate to the unscaled API speed.

- [Female log](native/female.log) / [validation](native/female_validation.json).
- [Male log](native/male.log) / [validation](native/male_validation.json).
- [Private fixture](native/fixture/openmw.cfg), its scripts/settings and two
  sex-flag variants are retained. Copy the selected variant under
  `SlowRunProbe.omwaddon`, adapt private paths and supply both reviewed KFs.
  This private copied app uses the unchanged official engine binary and its
  own config/userdata; it does not modify the normal game profile. It autoquits.

These retained initial-pass logs have no engine/Lua errors; the later shoulder/
backward run has separate logs in the current-update link above. Preliminary attempts with a
missing fixture floor, common-only stock female override or omitted expansion
weather resources are excluded from passing evidence. Final resources include
all three original BSAs. Private readiness/input/resource interface shims
isolate playback; this is not full-profile Fatigue/payment/save proof.

No native visual or bone/sole capture was available. Offline geometry and
native advancing clocks do not certify continuous world-space planting or
absence of sliding. Full profile/current save, NPCs, equipment, slopes,
other directions/rigs and subjective user acceptance remain UNTESTED.

## Rebuild, trial and rollback

Commands are in [DEVELOPMENT](../../DEVELOPMENT.md#shared-native-walking-authoring-trial--2026-11-20).
Run `tools/test_walking_animation.py ... --installed` after copying the reviewed
KF into **both** banks; run `tools/test_walking_native_probe.py` against each
retained log for native playback validation. No source modification, runtime
balance/localization/save-schema change or legacy migration. Restart OpenMW
fully to reload animation resources. No commit or archive was created.

Rollback removes only the two `zz_requiem_walk.kf` files above, restoring
native forward Walking. Keep accepted Run/Sprint/jump, no-diagonal policy,
standing cleanup and all source bodies unchanged.
