# Run To Dive: confirmed cliff jump into deep water — 2026-11-20

This is the retained initial256-unit trial evidence. The user subsequently
confirmed that Dive triggers in game. The current128-unit threshold, surface
bridge and native no-air-steering policy are documented in the
[follow-up evidence](../dive_surface_air_control_20261120/README.md); historical
receipts/logs below retain their original meaning and hashes.

DECIDED / IMPLEMENTED / INSTALLED TRIAL, NOT FINAL. The supplied clip can
replace the airborne PLAYER pose after an intentional forward jump from
height toward verified deep water. Existing native physics, Jump witness,
costs/XP and fall damage remain authoritative. No new script registration,
content addon, external dependency or persistent save state.

## Source and asset

Read-only `/Users/aleksey/Downloads/Run To Dive.fbx`, SHA256
`b150c4e687a857b97eb06b6f71a56cd827814d9c09d430c15552b77ea9fe3e99`.
Existing importer samples37 frames at30fps (FBX1–37); profile uses zero-based
indices12–36, a0.8s non-cyclic pose. [Import](import_receipt.json), motion and
skeleton remain in this folder. Authoring profile:
`tools/animation_assets/mixamo_dive_trial.json`.

Use the existing jump branch with `rootVerticalMode=fixedTakeoff` and
`groundReference=takeoffFootSkin`: constant authored root XYZ, once-aligned
takeoff sole, source joint directions and native `swimwalkforward` finger
curves. Native flight owns all actual travel. Runtime plays start→land
(0–23/30s) once, holds the head-first endpoint, then releases to native Swim.
The final1/30s source tail is retained in the full preview but not used as a
ground landing. No cyclic closure, scripted displacement or camera movement.

Installed `Animations/xbase_anim/zz_requiem_dive.kf`, unique group
`requiemdive`, SHA256
`e934f74f63f0ff7136a075c0e38a9564d64264364a03834f6b93042ff451e4f3`.
Both original Robert sexes share it through the common bank; no stock female
group can overwrite this unique name. First-person/beast banks are not added.
[Build](dive.json), [asset validation](asset_validation.json), [receipt](receipt.json).

## Runtime selection and ownership

Extend `running_jump_animation.lua` under the existing PLAYER movement owner.
Observe native Acrobatics_Jump without consuming/modifying it. Forward
Walk/Run/Sprint takeoff with unarmed stance may arm Dive; ledge falls and
Acrobatics_Fall cannot. Keep native Jump alive at its own priority; the body
pose uses Movement5. Higher action lanes retain authority.

`water_dive_target.lua` only reads actual velocity/cell water and calls native
[physics ray queries](https://raw.githubusercontent.com/OpenMW/openmw/openmw-0.51.0/files/lua_api/openmw/nearby.lua).
Check the projected water surface/solid depth at five footprint points and
an eight-segment ballistic arc using the existing fall-damage gravity.
Cell water flags alone cannot distinguish open water from submerged ground.
Failed/unloaded queries fail closed to ordinary presentation.

Central settings: `balance_config.lua`, `movement.runningJumpAnimation.dive`:

| Setting | Trial value |
|---|---:|
| Minimum takeoff drop above water |256native units |
| Minimum water depth |192native units |
| Minimum remaining air time to start |0.80s |
| Prediction horizon |4s |
| Confirmed-flight activation window |30s |
| Minimum observed horizontal speed to start |30units/s |
| Motion sample interval |0.02–0.25s |
| Maximum observed sample speed |10000units/s |
| Recheck interval |0.05s |
| Water footprint radius |20units |

Other query offsets/segment count are in the same block. A very high cliff
can retain the confirmed flight and select Dive later when water enters the
four-second prediction horizon; model coverage includes a10000-unit takeoff.
The short0.25s witness window still protects initial jump confirmation.
Slowfall, Levitate, Water Walking, drawn combat/cast stance and existing locks
exclude the pose. No controls, position, velocity, gravity, Speed, jump height,
Fatigue, damage, XP or immunity are written by this feature.

Recheck the target while diving. Native Swim/ground/hit/death, lost eligibility,
cell/load/inactive reset cancel the owned clip. Native running-jump landing
behavior remains. First-person keeps its own arms/camera, tracks a latent
body phase and resumes elapsed progress on TP return. This trial follows the
existing cell-change cleanup; cross-cell continuous Dive is not implemented.
Current-version load resets transient pose like the existing running jump;
no save migration or restored midair custom pose is introduced.

## Bounded verification

- [Asset checks](checks/asset.txt): deterministic installed non-cyclic KF,
  finite/normalized tracks, source directions, head-first pose, constant root,
  121 original-Robert leg poses per sex with no intersections. Source NIF/FBX,
  [existing locomotion/registration/fall owner pins](preserved_before.json) exact.
- [Runtime models](checks/runtime.txt) and [six consumers](checks/consumers.txt):
  actual owner/predictor, real geometric plane/obstacle mock boundaries,
  deep/low/shallow/dry/failed-query/accidental-fall cases; very-high late Dive;
  camera/pause/stance/ground/cell/missing/veto/reset;30/60/144/1000FPS sampling.
  Existing Jump/Sprint/directions/ramps/backward/ordinary Run, power burst,
  Levitate/Slowfall/alcohol consumers pass. Four Lua syntax checks pass.
- Existing [running-jump asset](checks/running_jump_asset.txt) and
  [Run/Sprint authoring](checks/run_shoulders.txt) regressions pass.
  Native parser accepts the installed Dive (exit0).
- Original Robert offline side preview inspected; no native head/gear or
  world trajectory is rendered. **This is not gameplay footage.**

![Original Robert source-pose sequence](previews/female_side/contact.png)

[Full source-pose preview](previews/female_side/preview.gif).

PARTIAL native TESTED in private unmodified OpenMW0.51 with actual current
movement owner and original Robert PLAYER of both sexes. Five cases per sex:
high/deep Jump→Dive→Swim, shallow/dry exclusions, fall without Jump witness,
and FP→TP return during Dive. Correct advancing/held clocks and no Dive left
in Swim. Final logs have no engine/Lua errors:
[female](native/female.log)/[validation](native/female_validation.json),
[male](native/male.log)/[validation](native/male_validation.json).
Private [fixture](native/fixture/openmw.cfg) retains scripts, both sex variants,
water cells/platform/floor and settings. Adapt paths and select one variant as
`SlowRunProbe.omwaddon`; provide this repository's current code/assets.

Initial native attempts exposed two fixture/implementation problems: a
scale-dependent oversized collision floor prevented falling (excluded from
passing evidence); then replacing velocity samples on every high-FPS update
prevented any valid sample window. A separately authored small platform fixed
the fixture, and accumulated0.02s motion sampling fixed selection. Retain
the [high-FPS failure control](native/sampling_failure_control.log), not as a
passing Dive test. Native proof uses the corrected actual platform geometry.

Private input/readiness/resource boundaries isolate presentation and native
flight. They do not certify full-profile costs/damage/current-save replay.
Native art, natural terrain/equipment, very-high native cliffs, cell-boundary
continuity and final user acceptance remain UNTESTED or outside this trial.

## Rebuild and trial

Commands: [DEVELOPMENT](../../DEVELOPMENT.md#cliff-dive-through-the-existing-jump-owner--2026-11-20).
Restart OpenMW fully, face forward and jump from a high bank toward deep water.
No new game, migration, commit or ZIP. Rollback restores the three retained
`before_*` runtime files, removes the Dive KF and disables its optional
authoring fields; do not revert unrelated later work when using those references.
