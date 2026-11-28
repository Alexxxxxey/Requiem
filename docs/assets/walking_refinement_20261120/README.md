# Lower Walking shoulders and backward Walk — 2026-11-20

DECIDED / IMPLEMENTED / INSTALLED TRIAL, NOT FINAL. Forward Walking now has
lower shoulders; supplied Walking Backward provides native backward Walk.
Both clips use the unchanged original Robert rig and identical male/female
delivery. No production Lua, gameplay speed/cost/input or save schema changes.

Current forward art is superseded by the arm/body-clearance fix after the
user reports clipping. [Latest arm comparisons, hashes and absolute skin checks](../walking_arm_clearance_20261120/README.md).
Backward Walking below is unchanged. Earlier narrow chest-only skin checks
do not certify the subsequently reported pelvis/thigh/upper-arm intersections.

## Shoulder-only trial assets (forward superseded)

| Native group | Source | Profile | Installed filename | SHA256 |
|---|---|---|---|---|
| walkforward | Walking.fbx | mixamo_walking_trial.json | zz_requiem_walk.kf | `26269239cceb43e8c633c073ae7eee6d23645c196a4dace7a2ec889901f069b3` |
| walkback | Walking Backward.fbx | mixamo_walking_backward_trial.json | zz_requiem_walkback.kf | `0809d8abb143c485fdb4d91783dc56ac357f844aba1b10a2f4d913643bddea4a` |

Each filename is installed identically in `Animations/xbase_anim/` and
`Animations/xbase_anim_female/`. The latter prevents stock female clips from
overriding the common source. These are the same shared clips, not the rejected
separate female pack. Native first-person, side Walk and beast banks remain.
Profiles live in `tools/animation_assets/`; output pins are in [receipt](receipt.json).

Forward import/source is retained in
[the original Walking folder](../mixamo_walking_20261120/import_receipt.json).
Backward read-only source `/Users/aleksey/Downloads/Walking Backward.fbx`:
SHA256 `d9f3630d235e9155216a2519419fab90c6b2ae7d6618749ea6ac55c6a3fe0627`.
Existing importer produces38 source frames at30fps,37/30s cycle and
−1.4742586m forward-axis travel. [Import](../mixamo_walking_backward_20261120/import_receipt.json),
[KF](../mixamo_walking_backward_20261120/walkback.kf) and
[build receipt](../mixamo_walking_backward_20261120/walkback.json).
Source FBXs and Robert NIFs remain unchanged.

## Shoulder and foot decisions

Forward shoulders were visibly raised and measured near−5.74°/−4.32° mean
clavicle elevation relative to torso horizontal. Reuse the existing
`clavicleDepressionDegrees=12` post-fit correction, giving−17.74°/−16.32°.
Only the two clavicle rotation tracks change. All root/leg/foot-fit tracks,
relative arm swing, native cues and29/30s cycle are byte-identical to
[the previous installed KF](before_forward.kf), SHA256
`2e3f5fe56425b542aeb18dd5a592b7f0269c3e68bf6bcd9e46ac2505028181aa`.
Its profile/receipt/validation are retained alongside that reference.

Backward source shoulders are already relaxed at−19.22°/−15.61°. Keep
`clavicleDepressionDegrees=0`: blindly adding12°caused sampled arm/chest
contacts and was rejected before installation. Forward/backward therefore
have similar shoulder posture through different source-specific art settings.
This does not add sex-specific motion.

Both use the existing sole-plane/midstance/swing-clearance fit. Its support
detector now compares foot velocity in the signed direction of travel;
otherwise negative-Y backward Walk labels swing as support. Forward feet
reproduce the exact previous KF when shoulder depression is disabled.
No runtime IK, direction presenter or movement owner is added.

Gameplay Walk remains130, Run/Sprint/jump and disabled diagonal Jog policy
retain [their eight protected hashes](preserved_before.json). Native forward
clip velocity131.4984 gives0.9886 playback; backward93.7892 gives about1.3861.
Authored backward cycle is1.2333s; actual neutral cycle is roughly0.890s.
Native playback scales source cadence to existing speed; exact source cadence
at every speed is not promised. No speed reduction or stride stretching.

## Verification and limits

[Forward asset checks](../mixamo_walking_20261120/validation.json) /
[backward checks](../mixamo_walking_backward_20261120/validation.json):

- Deterministic four-file installed identity, native groups/cues/grip,
  finite normalized/closed tracks, signed travel and source direction fidelity.
- Measured forward12°depression, only two clavicle tracks changed, exact
  foot/root/leg/cue reference and preserved relative arm motion. Source checks
  use explicit unrelaxed arm/unplanted Foot references without loosening the
  global1°limit; remaining errors below0.215°forward/0.072°backward.
-241 fixed-length leg/sole poses per original sex/direction, no left/right
  leg intersections; grounded sole and level midstance patches. Backward
  lower-sole interpolation residual below0.011native units; heel/forefoot
  midstance difference below0.0013. Natural foot roll remains.
-12 sampled arm/chest poses per sex/direction; no new contacts in final
  clips. Accepted Run/Sprint [shoulder regressions](checks/run_shoulders.txt),
  four native parser inputs (exit0), Python and private probe Lua syntax pass.
  [Forward log](checks/forward.txt), [backward log](checks/backward.txt).

Offline original-Robert front before/after and backward side were inspected.
These skinned previews have no native head/gear and are **not gameplay footage**.

![Forward shoulders before/after](previews/forward_front/contact.png)

[Forward comparison motion](previews/forward_front/preview.gif) ·
[Backward motion](previews/backward_side/preview.gif) ·
[Backward poses](previews/backward_side/contact.png)

PARTIAL native TESTED: private unmodified OpenMW0.51 engine, actual current
movement owner, original Robert PLAYER of each sex,27s sequence. Forward
Walk→backward Walk→Run→forward/backward Walk→Stop→backward first-person→
third-person→Idle all pass. Correct native groups, advancing clocks and signed
physics travel; first-person retains native backward keys210.400009–211.400009.
No engine/Lua errors in final [female](native/female.log) /
[male](native/male.log) logs; [female validation](native/female_validation.json) /
[male validation](native/male_validation.json). Recorded backward clock rate
is1.3861–1.3869, forward0.9886–0.9889. API Walk remains130 within existing
float-adapter feedback; world travel also includes native scaling/modifiers.

The [private fixture](native/fixture/openmw.cfg) retains both sex variants,
scripts, floor and settings. Select one variant as `SlowRunProbe.omwaddon`,
adapt private paths and supply both reviewed KFs in common/female banks.
Private readiness/input/resource boundaries isolate playback; no ordinary
game profile is modified. This is not full-profile payment/save proof.

Native shoulder/sole visual capture was unavailable. Clocks and offline
geometry do not certify continuous world-space planting/sliding. Full profile,
current save, NPCs, outfits, terrain, beast rigs and final user appearance
acceptance remain UNTESTED. Restart OpenMW fully for the installed trial.

## Rebuild and rollback

Use [DEVELOPMENT](../../DEVELOPMENT.md#shared-native-walking-authoring-trial--2026-11-20):
existing builder plus `test_walking_animation.py --installed` and
`--installed --backward`; native validator's `--backward` selects this27s
matrix. Original26s logs remain readable without that flag.

To undo this task only: restore `before_forward.kf` to both
`zz_requiem_walk.kf` paths and set forward profile depression back to0;
remove both `zz_requiem_walkback.kf` files. Keep the accepted initial forward
sole fit, Run/Sprint/jump and runtime/config unchanged. No migration, commit
or ZIP was created.
