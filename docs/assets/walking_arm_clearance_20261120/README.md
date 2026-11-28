# Forward Walking arm/body clearance — 2026-11-20

The hash and comparisons here describe the arm-only stage. The later
[forward swing correction](../walking_swing_20261120/README.md) preserves
those arm tracks and supplies the current forward KF.

DECIDED / IMPLEMENTED / INSTALLED TRIAL. Fix arms passing through the body
during forward Walk. Keep lowered shoulders and accepted foot fit; change
only two UpperArm rotation tracks through the existing native KF builder.
No production Lua, balance, save schema, source body/FBX or dependency changes.

The [previous KF](before.kf), SHA256
`26269239cceb43e8c633c073ae7eee6d23645c196a4dace7a2ec889901f069b3`,
keeps12°clavicle depression but rotates the arms inward. The former12-pose
distal-arm/Chest check missed pelvis/thigh and upper-arm contacts; its
[validation](before_validation.json) and [profile](before_profile.json) are
retained as an explicitly failing expanded negative control.

Set central `upperArmOutwardDegrees=18` in
`tools/animation_assets/mixamo_walking_trial.json`. The post-clavicle fit
rotates upper arms outward in the moving torso frame without raising the
shoulder girdle. Earlier10°/16°candidates retained skin contacts. Final18°
clears both original bodies in bounded tests. Preserve bone lengths, bind,
mesh/weights,12°clavicles, local elbow/wrist/finger curves, root/feet/legs,
timing and cues exactly. No runtime owner is added.

Current KF SHA256:
`3d10fc6454177da8cfe493c148f18a8da5adcbb8183171b1c5a86d85363f2d8a`.
Identical bytes replace `Animations/xbase_anim/zz_requiem_walk.kf` and
`Animations/xbase_anim_female/zz_requiem_walk.kf`.
[Receipt](receipt.json) / [build](../mixamo_walking_20261120/walkforward.json).
Backward Walk and all other movement retain [task-entry pins](preserved_before.json).
The balance snapshot includes an unrelated authorized sleep change already
present at entry; no balance file was edited in this task.

[Expanded skin validation](validation.json) independently skins the written
KF on original male/female Robert. Upper arms, forearms, wrists and hands
are checked against chest/neck/pelvis and thighs/knees. Exclude only the
proximal25%upper-arm attachment seam, which joins the torso by construction.
Require absolute zero sampled contacts, not just absence of newly bad frames.

-61 loop poses per sex: old clip contacts61/61; final0/61. Prior peak pairs
  607female/536male; final0.
-121 clock samples verify18°rotation; exactly two UpperArm tracks differ.
  All other channels and text/controller data remain exact.
-241 forward/backward leg/sole poses per original sex; deterministic both-bank
  identity, source/foot/cadence, unchanged backward/runtime, accepted Run/Sprint
  regression, Python syntax and OpenMW parser (exit0) pass.
  [Arm log](checks/arm_skin.txt), [forward](checks/forward_contract.txt),
  [backward](checks/backward_regression.txt), [Run/Sprint](checks/run_regression.txt).

Offline original-body front comparisons were inspected. They lack native
head/gear and are **not gameplay footage**.

![Female before/after](previews/female_front/contact.png)

[Female motion](previews/female_front/preview.gif) ·
[male motion](previews/male_front/preview.gif) ·
[male poses](previews/male_front/contact.png).

No new native run: clocks/root/cues are exact. [Earlier native evidence](../walking_refinement_20261120/README.md)
does not certify this final arm appearance. Surface samples do not establish
continuous collision freedom, containment, gear clearance or every rig.
Native/full-profile appearance and final user acceptance remain UNTESTED.
Restart OpenMW fully for manual forward-Walk review.

Rebuild/check commands: [DEVELOPMENT](../../DEVELOPMENT.md#shared-native-walking-authoring-trial--2026-11-20).
Use `test_walking_arm_clearance.py` and pass this task's `--preserved` snapshot
to the general Walking suite. Rollback restores `before.kf` to both forward
paths and sets upper-arm outward angle to0, retaining lowered clavicles,
sole fit and backward Walk. No migration, commit or ZIP was created.
