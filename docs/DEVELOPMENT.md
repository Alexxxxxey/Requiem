## Left-hand bow assets

The bow builder reads the three retail KF banks in the source meshes directory
and the built Requiem shield banks for each rig. Extract the retail
`meshes/w/w_longbow_steel.nif` into the same source directory as the KFs.
Its internal controllers supply the arrow trajectory during transfer. Rebuild the bow after changing
the shield ground, strafe, front, jump, crouch or first-person action poses.
The female body uses the shared crouch bank. Its first-person NIF uses
`Animations/base_anim_female.1st/requiem_bow_socket.nif` with the common
`xbase_anim.1st` KF. Verify that the arrow is below the left wrist in the
first-person scene graph. The engine resolves skeleton extensions from the
actual model path. [OpenMW skeleton extensions](https://openmw.readthedocs.io/en/openmw-0.51.0/reference/modding/extended.html#skeleton-extensions).

The shot takes and FBX digests
are in `docs/assets/bow_20261201/Standing_{Draw_Arrow,Aim_Idle_01,Aim_Recoil}`.
To resample a shot, run Blender with
`--python tools/import_mixamo_motion.py -- --motion-kind archery --source <FBX> --output <take-directory>`.

The full-body equip source, bow-bone tracks and receipt are in
`docs/assets/bow_20261202/Standing_Equip_Bow`. Resample with the same importer
using `--motion-kind locomotion-set` to include the prop and full skeleton.
The non-cyclic retarget retains both endpoints and grounds the human foot skin.

Omit `--check` to regenerate the five bow banks, left-wrist sockets and the
three third-person holster sockets. Checks cover the equip donor, holstered
grip, quiver angle and moving feather contact.
The asset test compares world-space shield foot and hand paths, the native
shot clock and string contact, the blended upper/lower-body aim, short-frame
rotation changes and bow clearance near the legs in crouch. For backward and
sideways jumps it compares both feet and the phase markers with each shield
donor and checks steel longbow clearance against the raised legs. Diagonal jump
checks compare takeoff timing, tuck and landing with both donors. Diagonal run
checks sample the torso correction on the forward, backward and Jog clocks.

```sh
python3 tools/build_bow_animation.py "$SWIM_SOURCE_DIR" --check
python3 tools/test_bow_animation.py "$SWIM_SOURCE_DIR"
python3 tools/check_project.py --syntax scripts/Requiem/crouch_walk_animation.lua scripts/Requiem/sprint_animation.lua --test tools/test_crouch_idle_turn.lua tools/test_directional_run_animation.lua tools/test_sprint_animation.lua tools/test_running_jump_animation.lua tools/test_bow_shot_charge.lua
```

## Standing Dodge assets

The four `Standing Dodge <direction>.fbx` files were sampled with Blender and
`tools/import_mixamo_motion.py --motion-kind locomotion-set` into the matching
lowercase subdirectories of `docs/assets/standing_dodge_20261130/`. Each
subdirectory contains the sampled motion, skeleton and source digest.

Pass the directory containing stock `xbase_anim.kf`, `xbase_animkna.kf` and
`xbase_anim.1st.kf` to the builder. It writes the common and beast body and
first-person KFs, the third-person lateral transitions and the normalized
30 Hz hip curves used by movement Lua. The forward and backward poses use
the shared source mirror. A fixed-length leg solve adjusts airborne foot
spacing when the rear toes would overtake the leading foot. Rebuild after changing
`movement.dodge.distance` or the armed side-run pose banks. Each lateral
fit reads the outgoing run at 64 phases and eight entry intervals. Walk
markers reuse these takes at the matching footfall phase. If a
future weapon gait changes, feed its actual lower-body group and clock to
the same fitter. The asset test checks root travel, the four source clocks,
sole clearance, right-foot and right-hand lead, first-person arm placement,
Walk/Run marker equivalence and lateral leg headings through landing. It also checks
`movement.dodge.runResumeFrame` against the first grounded sole sample after the
apex in each packed common-body clip. Pass the stock KFs to include the native armed gait.

```sh
python3 tools/build_standing_dodge.py --check "$SWIM_SOURCE_DIR"
python3 tools/test_standing_dodge.py "$SWIM_SOURCE_DIR"
python3 tools/build_standing_dodge.py --shield --check "$SWIM_SOURCE_DIR"
python3 tools/build_standing_dodge.py --bow --check "$SWIM_SOURCE_DIR"
python3 tools/test_standing_dodge.py --bow
python3 tools/test_standing_dodge.py --shield
python3 tools/check_project.py --test tools/test_standing_dodge_strafe.lua tools/test_mystic_dodge.lua
```

The shield bake reads the same forward/backward sources before mirroring,
plus each rig’s built shield ground and front idle banks. After changing
those inputs, run the shield builder without `--check` to regenerate the
three third-person banks. Its asset test measures the left foot, toes and
knee, chest and shoulder heading, root travel and the humanoid contact clock.

## Armed Sneak assets

Build the shared carry after the current Sneak KF and its forward dress
variant. The stock common KF supplies the one-handed finger pose and weapon
attachment. The asset test compares footfall cues, gait transforms, the
wrist path, weapon pitch and the distance between the hands.

```sh
python3 tools/build_armed_crouch.py --check "$SWIM_SOURCE_DIR"
python3 tools/test_armed_crouch.py "$SWIM_SOURCE_DIR"
python3 tools/check_project.py --test tools/test_crouch_idle_turn.lua
```

## One-handed ground gait assets

For shield strafing, sample each supplied FBX with
`tools/import_mixamo_motion.py --motion-kind locomotion-set`. The four
sample directories in `docs/assets/shield_strafe_20261130/` share one
skeleton. After building the physical Dodge, run
`python3 tools/build_shield_strafe.py "$SWIM_SOURCE_DIR"` to build the
three gait banks and their common/beast Dodge transitions. Rebuild these
when the shield strides, their configured distances or the base Dodge change.
Check with the same command plus `--check`, then run
`python3 tools/test_shield_strafe.py`.

Build the one-handed ground carry before the shield facing and bow banks.
The five straight shield groups share the one-handed KF's keyframes and
plant markers. The shield stance and lowered arm use the shield builder
with `--straight`. Run `tools/test_shield_strafe.py --straight` to check all five aliases, the idle and the three arm-only carry loops.
After rebuilding the shield facing, rebuild the bow to carry those legs
under its fitted stance.

After changing the shield gaits, lowered carry, one-handed ground carry or Guard pose, build the matching upper-body
clips with `python3 tools/build_shield_strafe.py "$SWIM_SOURCE_DIR" --guard-facing`.
Use the same command with `--check` to verify the shipped banks. Run
`python3 tools/test_shield_strafe.py --guard-facing "$SWIM_SOURCE_DIR"`
with the three official `base_anim*.nif` skeletons in that directory. The
test checks the standing chest and shoulder angles, head direction, shoulder
pivot, neck/head anchors and actual shield socket through the supported gait
entrances and loops. It also compares the sword grip and arm swing relative
to the chest against the unshielded donor on the same footfall and checks the
right arm against both bare human body meshes. Pass the extracted retail steel
longsword with `--sword /path/to/w_broadsword_leafblade.nif` to check the
blade and crossguard as well. Add `--shield /path/to/shield_iron.nif` to
check clearance against the raised and lowered shield on all three rigs.
The builder writes both the gait posture and its left-arm
Guard samples. Each arm clip follows the gait clock for one point of the
raise, bash or recoil. Release traverses the raise samples in reverse. The
17 samples per gesture match the visual index in `guard.lua`.

Build the sword-and-shield action and crouch poses with
`python3 tools/build_shield_actions.py "$SWIM_SOURCE_DIR"`. The same command
with `--check` compares the installed KF files. Run
`python3 tools/test_shield_actions.py "$SWIM_SOURCE_DIR"` to check the neck,
spinal twist, planted feet, sword orientation and action markers on all three
rigs. If the extracted view skeletons and their KF bank are available,
add `--view-skeletons /path/to/meshes` to verify the forearm passes through
the shield fitting on both first-person rigs during carry, cuts and Guard.
For visual review use an uncovered torso and compare the same gait
phase, equipment and camera angle on both versions.

Build the one-handed sprint carry after the lowered shield arm and the
shield action bank with `python3 tools/build_armed_sprint.py "$SWIM_SOURCE_DIR"`.
Add `--check` to compare all three exported banks. Both sprint outfits share
the same upper-body source and footfall times.

The pure lateral Run reads the Blender sampler output in
`docs/assets/sword_strafe_20261130/source/`. To resample a replacement FBX,
use `tools/import_mixamo_motion.py` with `--motion-kind locomotion-set`.
`tools/sword_strafe.py` fits the captured feet and hips separately for each
direction. The ground carry builder bakes both camera variants of each fit.
The asset test checks the camera variants across all bones, each support interval,
both source foot-lift curves and the right foot's lead on all three rigs.
It checks the left fit against the mirrored FBX and the right fit for a
shorter reach, earlier transfer onto the right foot, shoulder counterturn
and weapon-hand recovery. The knee bend plane and planted toe
headings are checked against the 15° turn. The neck and head are tested against
upright references, the free arm against each rig's ordinary Run. Both arm
surfaces are checked against the bare male and female torso, pelvis and
thighs through entry and both playback directions.

Build against the extracted stock common and beast KFs after the Requiem
walking and running banks. The ordinary female forward walk has its own
source. The standing stance takes its footprint and bend from the rightward
Run before touchdown. The fixed-length knee solve plants both feet with the
front knee pointing ahead. Build the carry banks before the ground chops,
which read this standing pose for their entry and return. Build the base shield strafe bank before the ground carry. The sword-only
walk mirrors the opposite shield walk, including its stride and plants.
Run reads `movement.crossoverRunLeftDistance` and `crossoverRunRightDistance`.
Rebuild all three carry banks when tuning these strides. The ground carry test measures both views of the stance,
foot plants and exact leg-mesh intersections during the crossover.

The longitudinal one-handed Run samples the shoulder rhythm of the archived
Kimodo take in `docs/assets/mixamo_slow_run_20261119/comparison_reference_v4.kf`.
Sample both backward clocks when editing the chest or weapon arm. The carry
test checks the shoulder lead, the wrist's lateral travel, the blade's pitch
range and arm clearance against the bare humanoid meshes.

```sh
python3 tools/build_ground_carry.py --check "$SWIM_SOURCE_DIR"
python3 tools/test_ground_carry.py "$SWIM_SOURCE_DIR"
# Rebuild both draw banks after changing the standing pose or ground gait curves.
# Supply the blade mesh to include skin clearance in the grip and wrist checks.
python3 tools/build_ground_carry.py --draw --check "$SWIM_SOURCE_DIR"
python3 tools/test_ground_carry.py --draw "$SWIM_SOURCE_DIR" --sword "$SWIM_SOURCE_DIR/w_broadsword_leafblade.nif"
python3 tools/check_project.py --test tools/test_ground_turn.lua
python3 tools/build_armed_jump.py --check "$SWIM_SOURCE_DIR"
python3 tools/build_armed_jump.py --shield --check "$SWIM_SOURCE_DIR"
python3 tools/test_armed_jump.py
python3 tools/check_project.py --test tools/test_running_jump_animation.lua tools/test_sprint_animation.lua
python3 tools/build_ground_chops.py --check "$SWIM_SOURCE_DIR"
python3 tools/test_ground_chops.py "$SWIM_SOURCE_DIR"
python3 tools/check_project.py --test tools/test_ground_chop_animation.lua
```

Build the shield gait posture before the ground cuts. The cut builder writes
`requiem_ground_chops.kf` and `requiem_shield_chops.kf` for both views.
Pass the same `--sword` and `--shield` meshes to `test_ground_chops.py`
to check the blade against the shield rim throughout both cuts.

The first-person cut builder also reads the stock `xbase_anim.1st.kf`.
Both first-person skeletons use its armed stance. The builder transfers
each body rig's torso motion into the first-person clavicle, copies the arm
rotation curves and keeps the first-person finger and hilt placement.
Both views use the same cut and follow samples. The asset test compares
the exported wrists, blade orientation and tip against the matching body
bank in actor space.

The third-person ground Chop source is `One Hand Sword Combo.fbx`. To sample it again:

```sh
blender -b --factory-startup --python-exit-code 1 --python tools/import_mixamo_motion.py -- \
  --source "$HOME/Downloads/One Hand Sword Combo.fbx" --motion-kind melee \
  --output docs/assets/mixamo_sword_combo_20261129
```

The [import receipt](assets/mixamo_sword_combo_20261129/import_receipt.json)
records the FBX digest and frame rate. The builder uses zero-based source
samples 25–35 and 55–63 for the two cuts and 35–55 for their continuous link.
It closes the other link through the opening backswing, fits the elbow plane
on each native rig and maps the palm to the native closed grip. The melee
capture also retains the hips, knees, ankles and toe pads. Both views retain
the recorded pelvis motion. The third-person builder fits fixed-length legs
to the standing stance and right-foot arc on each rig. The runtime and the
extracted Bip01 forward track share `combat.standingAttackStepDistance`.
The ground-cut owner requests native forward walking for a stationary opener
and uses the actor's measured horizontal displacement to brake. The extracted
track supplies the stride with animation-driven movement enabled.
Rebuild both third-person KFs after tuning it. The rear foot compensates for
the advancing body until contact, then steps up to the new stance. During the first cut
the foot stays forward through `carry`. The subsequent `home` segment
returns it after a single cut. During a reverse cut the foot returns between
`reach` and `poised`. A fresh opener can retrace a partial single-cut return.
The `foot plant` marker identifies banks with lower-body tracks. Markers are
written in chronological order so each controller extends through the final
key. The asset tests sample the planted ankle and toe at 60 Hz and check the
foot arc, contact, continuity into early and late reverses, and the idle pose.

Passing `--source kimodo` to the same builder reproduces the previous pair.
To regenerate the motion,
run `tools/kimodo_motion_study.py` against the official SOMA-RP-v1.2 model
with `--constraints-only --device cpu --duration 2.167 --steps 70 --seed 71`
and the [saved constraints](assets/ground_chops_20261129/constraints.json).
The Kimodo build input contains the named upper-body joint positions and global
rotations from the generated take. [Generation settings and source digest](assets/ground_chops_20261129/kimodo.json).

## Surface swimming animation assets — 2026-11-25

Extract the original `xbase_anim.kf`, `xbase_anim.nif`, `xbase_animkna.kf`
and `xbase_animkna.nif` into one local directory. With Python and NumPy, pass
that directory as the final positional argument. Omit `--check` on the build
command to regenerate the surface, deep and weapon-carry KFs on both rigs.
On the beast skeleton, `requiem_surface_fast_swim.kf` contains the fast
forward surface stroke at its original timestamps. The asset test checks
both body and arm markers across the surface banks and compares hip height
and torso inclination at leg extension and recovery for both speeds.
The carry test checks that the KF only owns the right arm, retains the stock
closed grip and keeps the weapon pointing forward through both forward cycles.
The asset test also checks lip height, planar root motion and original timing
across all eight strokes per rig. It checks both sets of
body/arm markers, elbow and wrist depth in each direction, and forward stroke
width, reach, catch depth, chest height and ankle excursion on both speeds.
For the forward pull it also measures wrist height at extended and gathered
positions, wrist bend, and finger-joint clearance over the cycle. When the feet
extend and close, both elbows must extend together with the wrists close to the
centerline. Both knees must be nearly straight while the ankles are close, the
toes point back and the soles have consistent roll. The test measures the
continuous portion of the loop spent in this pose for each speed and verifies
the return to a bent-knee recovery. The elbows must bend again during the pull. The deep bank contains
the two forward speeds. Its test compares the direction of each upper arm,
forearm, thigh and calf with the original capture and checks the native head
chain, root and clock. Both forward banks are also checked for shoulder height
along the torso relative to the base of the neck. The forward surface test also
limits the outer shoulders' displacement perpendicular to the upper back.
The sampled inputs and FBX import receipt are in
`docs/assets/mixamo_swimming_20261125/`. They can be regenerated from
`Swimming.fbx` with Blender and `tools/import_mixamo_motion.py` using
`--motion-kind locomotion-set`.

For the forward-swimming thrust, rebuild the arm banks after the swimming
cycles. The builder fits the selected Kimodo take to each rig and samples the
moving shoulder frame for the release. Its source positions, four full-body
constraints and generation settings are in `docs/assets/swim_thrust_20261128/`.
The saved positions suffice to rebuild both KFs with NumPy. To regenerate the
take with the official model, pass the saved constraints to
`tools/kimodo_motion_study.py` with `--constraints-only --device cpu --duration
1.5 --steps 70 --seed 71`. The asset test checks the weapon and fist axes,
wrist travel and return to carry on both rigs and at both speeds. It also
checks signed elbow flexion against a native loaded spear pose, out-of-plane
bending, progressive extension during release, wrist bend and axial roll, the clearance of the shaft
outside the right shoulder, and the deformed width of the wrist seam on the
recorded male Robert body through gather, impact and recovery.

```sh
python3 tools/build_surface_swim.py --check "$SWIM_SOURCE_DIR"
python3 tools/build_swim_thrust.py --check "$SWIM_SOURCE_DIR"
python3 tools/test_surface_swim_assets.py "$SWIM_SOURCE_DIR"
python3 tools/check_project.py --syntax scripts/Requiem/movement.lua scripts/Requiem/surface_swim_animation.lua scripts/Requiem/balance_config.lua --test tools/test_surface_swim.lua tools/test_water_dive.lua tools/test_movement_ramp.lua
```

## Full source turns and Run-only Sprint — 2026-11-21

Current source-turn selection lives in the per-recipient-mode central policy:
`sourceTurn.sneakWalking.enabled=false` disables slow moving-Sneak turns;
`running.intentAngleDegrees=150` and `sneakRunning.intentAngleDegrees=150` keep
both running modes' near-half-turns in the common0.30s window. Ordinary Walk
and stationary modes retain the20° default. The accepted fast Sneak borrows
ordinary Run poses; its current threshold is explicitly configured separately.
No KF rebuild is needed for the policy change.

Current idle/gait smoothing keeps the outgoing owned pose until successful
incoming playback and directly settles the moving loop into the one-knee idle.
Native veto/missing assets recover the captured gait. `test_crouch_idle_turn.lua`
checks pose availability, separate speed-scaled Walk/Run, direct settle,
non-restarting idle and veto recovery. `test_source_turn.lua` covers rejected
partial/gradual running modes and retained full turns/handoffs.

Artist transition timing lives in
`tools/animation_assets/crouch_kneeling_trial.json`: `locomotionBlendSeconds=.40`,
`settleBlendSeconds=.45`. `build_crouch_walk.blending_rules()` returns scoped
YAML and the unchanged existing turn rules; write it to `OUTPUT.with_suffix('.yaml')`
for an isolated rule rebuild. The main builder calls the same helper. Do not
rebuild accepted KF merely to edit blending. Smooth animation transitions are
already enabled in the user's profile. Both ordinary Robert bodies pass
private native routing/transitions/quarter- and half-turn/pause cases.
[Current evidence](assets/sneak_transitions_20261123/README.md).

The following posture derivative is retained but not selected while slow
Sneak turns are disabled. Its dormant `sourceTurn.sneakWalking.sourceMode='sneakWalkingBent'`
selects the ordinary-Walk derivative with both sagittal spine curvature and total lean
measured from `requiemcrouchforward`. Fast Sneak keeps the user-accepted
`sourceMode='running'`. Rebuild with `tools/build_sneak_walk_turn.py`: it reads
the shared KF, writes a separate additional KF/YAML and updates the same
source metadata. `full_turns.json/sneakWalkingBent.spineShape` selects the
reference-mean shape; its angles are measured, not balance constants.
The common `fit_forward_lean(..., source_worlds=...)` preserves the original
feet/knee poles/gaze after shaping the spine; its default ordinary Run path is
unchanged. The full crouch builder invokes the derivative last.

`test_sneak_walk_turn_bend.py --before-hashes PATH --rejected-bank PATH --report PATH`
checks both Robert bodies' spine curvature/lean, stock Walk foot/arm/gaze
paths, skin and shared-bank preservation. Optional rejected-bank input must
fail the spine-shape criterion, exposing the previous total-lean-only defect.
The same source owner and `test_source_turn.lua` retain source tempo,
recipient-clock recovery and handoffs. Entry/return blending remains0.08/0.18s.
[Historical lumbar/native evidence](assets/movement_transitions_20261122/walk_lumbar/README.md).

### Retained bank authoring and earlier trials

The separate Sneak geometry/travel tests below describe retained resources
from the rejected bespoke trial, not the current borrowed-source routing.

Current2026-11-22 extension also restores captured gait when a finite turn
naturally expires during alternating yaw; the observer retains its rearm
guard. Models cover both that failure and Sprint's existing expiry recovery.
`sneakWalking/sneakRunning` use the common planted-turn authoring and source
owner, fitted forward-loop exit phases and explicit per-family blend rules.
Central turn plants live under `movement.crouchWalkAnimation.sourceTurn`.
Artist stance/step/timing settings live in `full_turns.json`.
Current moving-Sneak refinement uses four `entryPhases`, the live accepted
gait and three support steps. Preserve exact carried phase on recovery and
submit the incoming loop before cancelling the outgoing pose. The source
metadata carries `loopPeriod`, `entryPhase`, final contact-fitted `phaseOffset`
and entry `variants`. Only the entry/exit bridges preserve native gait flight;
the fitted middle stance retains sole support. Runtime speed entry ramps are
separate central `entrySeconds`; pose-bridge timing remains artist-facing.
`test_sneak_moving_turns.py --before PATH --report PATH` checks all 16 phase
variants on both Robert bodies, including exact in-place gait joins, live arm
motion, heading and fully planted windows. Shared `animation_test_support.py`
keeps adjacent interpolation keys and normalizes native root XY accumulation.
`test_source_turn.lua` checks phase selection, carried recovery, outgoing-pose
availability and pause recovery in addition to existing gates.
The newer travel-support fit also exports `travelSpeed/travelDistance` from
the central plant profile through `turn_travel_support.py`. Runtime projects
observed actor displacement onto current heading to handle native smooth
movement; speed magnitude alone is insufficient. Moving-Sneak heading bins
now change leg fitting as well as root yaw. Torso/arm keys remain unchanged.
`travelSampleFps=120` refines legs without doubling the other tracks.
`test_turn_travel_support.py` checks world travel and actual foot/knee skin on
128 body/phase/side/heading cases. Runtime regressions cover slow/fast travel,
side/back momentum, opposite-yaw handoff and live recovery. Native receipts
separate reconstructed support from unavailable live bone telemetry.
[Current native evidence](assets/movement_transitions_20261122/ground_support/README.md).

`test_source_turn.py --before PATH` checks all prior groups by default;
repeat `--changed-prefix PREFIX` only for an intentionally changed family.
It windows interpolation data with adjacent keys and bounds variant rotation
error by float32 timestamp ULPs and actual bone speed, avoiding a fixed
tolerance that was too tight for short clips late in a large composed bank.

Direction-only cancellation now restores the captured Walk/Run loop without
waiting for native refresh. `test_source_turn.lua` deliberately omits that
event across56 side/diagonal/back exits, and checks newer-native/higher-action
authority. Kneeling body yaw is a single minimum-jerk curve configured by
`full_turns.json/kneeling.headingMotion`; feet retain their separate step plans.
`test_kneeling_source_turn.py` additionally rejects middle-body rotation pauses.
[Current native directions and smooth-torso recording](assets/movement_transitions_20261121/direction_handoff_smooth_kneeling/README.md).

Current Run source is `full_turns.json/running.source=sprintPivot` with0.78
reach/lift/arm variation and retained16° lean. Stationary Sneak now uses
`full_turns.json/kneeling` choreography through the same source-turn owner,
clock and heading bins as standing. `test_source_turn.lua` covers the fourth
mode plus its movement/view/pause and Sprint handoff; `test_kneeling_source_turn.py`
checks original knee/sole skin, unloading, actual planted ankle/sole drift and
accepted idle endpoints. Rebuild KF, YAML and generated metadata together.
[Current paired native recordings](assets/movement_transitions_20261121/run_kneeling_refinement/README.md).

The current Sprint owner can adopt an authorized request after a turn releases
without native Run refresh; `test_source_turn.lua` executes both actual owners
in parent update order. Walk turn soles use `full_turns.json/walking.soleFit`;
Run body lean is `running.forwardLeanDegrees`. `test_source_turn.py` checks
real support heel pitch and agreement with installed Slow Run lean. Add
`--expect-old-posture` with a pre-fix `--before` bank to enforce the negative
control. [Current handoff/posture evidence](assets/movement_transitions_20261121/sprint_handoff_posture/README.md).

Current trial centers Walk/Run hips and adds ordinary Run heading variants;
the broad `requiemrunpivot*` is Sprint-only. The movement owner passes its
common Sprint query to the same source presenter. Runtime plant values are
in `sourceTurn.walking/running`; source shape/retiming is in `full_turns.json`.
`test_source_turn.py --before PATH --report PATH` also checks unaffected groups
against a task-entry bank and retains geometry measurements.

Rebuild through the existing crouch bank. The builder reads heading-bin
resolution from `movement.crouchWalkAnimation.sourceTurn`, writes the KF/YAML
and generates `scripts/Requiem/source_turn_data.lua`; ship all three together.
Sources are retained in the documented read-only import carrier. Runtime and
asset-only checks are separate; restart OpenMW after changing Lua or KF.

```sh
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/build_crouch_walk.py --vanilla /private/tmp/requiem-run-width-20261119/source/xbase_anim.kf
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/test_source_turn.py
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/test_crouch_kneeling.py
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/test_kneeling_source_turn.py
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/test_sneak_moving_turns.py
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/test_turn_travel_support.py
python3 tools/check_project.py --syntax scripts/Requiem/crouch_walk_animation.lua scripts/Requiem/source_turn_data.lua scripts/Requiem/movement.lua scripts/Requiem/sprint_animation.lua scripts/Requiem/balance_config.lua --test tools/test_source_turn.lua tools/test_crouch_idle_turn.lua tools/test_backward_run.lua tools/test_chargen_gameplay_progress.lua tools/test_sprint_animation.lua tools/test_directional_run_animation.lua tools/test_running_jump_animation.lua tools/test_movement_ramp.lua
```

Per-bank rules affect transitions into that bank; native blending owns the
return to another bank. Moving-Sneak recovery returns to the same owned bank
through explicit exit rules. The shared Sprint request gate requires Run mode for
both bindings. [Current native recordings and pending manual checks](assets/movement_transitions_20261121/turn_refinement/README.md).

## Dive surface bridge and native no-air-control — 2026-11-20

Compile only the owned native air-control GMSTs from
`movement.nativeAirControl`; RU/EN layers contain no duplicate overrides.
The existing Dive KF remains exact. Build unique matching Swim bridges from
its held land key and the original native Swim tracks. Runtime transition
length is `movement.runningJumpAnimation.dive.swimTransitionSeconds`.

```sh
python3 tools/build_movement_gmsts.py --check
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/build_dive_swim_transition.py --vanilla /private/tmp/requiem-run-width-20261119/source/xbase_anim.kf
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/test_dive_swim_transition.py --vanilla /private/tmp/requiem-run-width-20261119/source/xbase_anim.kf
python3 tools/check_project.py --syntax scripts/Requiem/movement.lua scripts/Requiem/running_jump_animation.lua scripts/Requiem/balance_config.lua --test tools/test_water_dive.lua tools/test_running_jump_animation.lua tools/test_sprint_animation.lua tools/test_directional_run_animation.lua tools/test_movement_ramp.lua
python3 tools/check_project.py --test tools/test_backward_run.lua tools/test_ordinary_run.lua tools/test_running_power_burst.lua tools/test_levitation.lua tools/test_jump_slowfall.lua tools/test_alcohol_falls.lua
/Applications/OpenMW.app/Contents/MacOS/niftest -q Animations/xbase_anim/zz_requiem_diveswim.kf
python3 tools/test_dive_surface_native_probe.py docs/assets/dive_surface_air_control_20261120/native/female.log --output /tmp/dive-surface-female.json
python3 tools/test_dive_surface_native_probe.py docs/assets/dive_surface_air_control_20261120/native/male.log --male --output /tmp/dive-surface-male.json
```

Drop `--check` only when rebuilding the main addon is intended. Asset checks
accept `--before PATH` for task-entry unrelated-record/localization/Dive
preservation. Native evidence is a private original-Robert fixture; native
physics' water flag can precede the Swim event by one update. Do not count
the retained short entry wait as a stale Dive; require the timed bridge and
subsequent real Swim. [Evidence and limits](assets/dive_surface_air_control_20261120/README.md).

## Cliff Dive through the existing jump owner — 2026-11-20

Central runtime config: `movement.runningJumpAnimation.dive`; authoring:
`tools/animation_assets/mixamo_dive_trial.json`. Existing importer/jump builder
trim source12–36, freeze authored root travel with `rootVerticalMode=fixedTakeoff`
and ground the first sole through `groundReference=takeoffFootSkin`. Defaults
retain the prior running-jump asset exactly. Unique custom group needs only
the common body bank. No new registration or physics/payment owner.

```sh
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/build_kimodo_run_animation.py --vanilla /private/tmp/requiem-run-width-20261119/source/xbase_anim.kf --trial docs/assets/run_to_dive_20261120 --profile tools/animation_assets/mixamo_dive_trial.json --output docs/assets/run_to_dive_20261120/dive.kf
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/test_dive_animation.py /private/tmp/requiem-run-width-20261119/source/xbase_anim.kf --installed
python3 tools/check_project.py --syntax scripts/Requiem/movement.lua scripts/Requiem/running_jump_animation.lua scripts/Requiem/water_dive_target.lua scripts/Requiem/balance_config.lua --test tools/test_water_dive.lua tools/test_running_jump_animation.lua tools/test_sprint_animation.lua tools/test_directional_run_animation.lua tools/test_movement_ramp.lua
python3 tools/check_project.py --test tools/test_backward_run.lua tools/test_ordinary_run.lua tools/test_running_power_burst.lua tools/test_levitation.lua tools/test_jump_slowfall.lua tools/test_alcohol_falls.lua
/Applications/OpenMW.app/Contents/MacOS/niftest -q Animations/xbase_anim/zz_requiem_dive.kf
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/test_dive_native_probe.py docs/assets/run_to_dive_20261120/native/female.log --output /tmp/dive-female-validation.json
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/test_dive_native_probe.py docs/assets/run_to_dive_20261120/native/male.log --male --output /tmp/dive-male-validation.json
```

Copy the reviewed KF to `Animations/xbase_anim/zz_requiem_dive.kf`. Motion
samples must accumulate until the minimum interval even at high FPS; replacing
the sample every frame silently disables water prediction. Unit geometry uses
realistic water/floor/obstacle ray boundaries and the actual presenter. Native
private controls use a physically small platform, not scale-dependent shared
collision geometry. [Reproduction, controls and limits](assets/run_to_dive_20261120/README.md).

## Shared native Walking authoring trial — 2026-11-20

To build the current forward Walk, run
`tools/build_walking_pair.py --vanilla /path/to/xbase_anim.kf --output Animations`
with the same Python environment as the other KF authoring tools. This installs
the fitted female clip and clears the previous Requiem override in the common
bank so men use the stock animation. The forward `--installed` check verifies
the female KF and the absence of a common forward override. For a fresh
native male playback log, pass `--male --backward --stock-forward` to
`test_walking_native_probe.py` when using the forward/backward fixture.
[Current forward delivery](DESIGN/MOVEMENT.md#standard-male-forward-walk--2026-11-20).

Forward Walking enables `footPlant.useFootLateralAxis` for steep toe-off.
For current forward verification use `test_walking_animation.py` with
`--installed --preserved docs/assets/walking_swing_20261120/preserved_before.json`.
It also compares the previous KF as a failing control for a backward-pointing
forefoot. [Current asset and native playback checks](assets/walking_swing_20261120/README.md).

Current forward arm fit adds `upperArmOutwardDegrees=18` after12°clavicle
lowering. Only the two UpperArm rotation tracks change; root/feet/clavicles
and local elbow/wrist/finger tracks remain exact. `test_walking_arm_clearance.py`
checks actual upper/distal arm skin against trunk/pelvis and thighs/knees,
with a retained clipping negative control. Proximal25%upper-arm attachment
is outside this check; no continuous/native/equipment claim follows.

```sh
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/test_walking_arm_clearance.py --output /tmp/walk-arm-current.json
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/test_walking_animation.py /private/tmp/requiem-run-width-20261119/source/xbase_anim.kf --installed --preserved docs/assets/walking_swing_20261120/preserved_before.json
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/test_walking_animation.py /private/tmp/requiem-run-width-20261119/source/xbase_anim.kf --installed --backward --preserved docs/assets/walking_swing_20261120/preserved_before.json
```

Use an explicit task-entry preservation snapshot for current checks; historical
whole-file pins can differ after authorized changes to unrelated balance
sections. Do not alter current balance to satisfy an old snapshot. Source
direction checks use arm-art-free references; separate scope/amplitude and
actual-skin checks verify the intended arm correction. Clavicle-only evidence
describes that authoring stage, before the arm-clearance stage.

The existing Mixamo importer and native KF builder use the forward/backward
profiles `mixamo_walking_trial.json` / `mixamo_walking_backward_trial.json`
under `tools/animation_assets/`. Inputs are the unchanged supplied FBX,
retained imports and original Robert bind/weights. Native third-person
`walkforward`/`walkback` need no Lua playback owner. Matching
`fingerReferenceGroup` selects native grip. Forward clavicle depression12°
uses the existing post-fit helper; backward keeps its relaxed source0°.
Optional
`footPlant` calibrates actual sole pitch, adds swing dorsiflexion and levels
heel/forefoot in midstance; `groundSupport=footSkinPerFrame` adjusts only
visual root Z from the written120Hz pose using960Hz support samples. Defaults
for other profiles preserve their previous asset bytes. Art tuning is central
in this JSON, distinct from gameplay balance in `balance_config.lua`.

```sh
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/build_kimodo_run_animation.py --vanilla /private/tmp/requiem-run-width-20261119/source/xbase_anim.kf --trial docs/assets/mixamo_walking_20261120 --profile tools/animation_assets/mixamo_walking_trial.json --output docs/assets/mixamo_walking_20261120/walkforward.kf
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/test_walking_animation.py /private/tmp/requiem-run-width-20261119/source/xbase_anim.kf --installed
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/build_kimodo_run_animation.py --vanilla /private/tmp/requiem-run-width-20261119/source/xbase_anim.kf --trial docs/assets/mixamo_walking_backward_20261120 --profile tools/animation_assets/mixamo_walking_backward_trial.json --output docs/assets/mixamo_walking_backward_20261120/walkback.kf
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/test_walking_animation.py /private/tmp/requiem-run-width-20261119/source/xbase_anim.kf --installed --backward
/Applications/OpenMW.app/Contents/MacOS/niftest -q Animations/xbase_anim_female/zz_requiem_walk.kf Animations/xbase_anim/zz_requiem_walkback.kf Animations/xbase_anim_female/zz_requiem_walkback.kf
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/test_walking_native_probe.py docs/assets/mixamo_walking_20261120/native/female.log --output /tmp/walking-female-validation.json
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/test_walking_native_probe.py docs/assets/mixamo_walking_20261120/native/male.log --male --output /tmp/walking-male-validation.json
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/test_walking_native_probe.py docs/assets/walking_refinement_20261120/native/female.log --backward --output /tmp/walking-rear-female-validation.json
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/test_walking_native_probe.py docs/assets/walking_refinement_20261120/native/male.log --backward --male --output /tmp/walking-rear-male-validation.json
```

Install backward Walk identically in both banks as `zz_requiem_walkback.kf`.
Forward delivery uses the pair builder above. Stock female Walking overrides
a common-only replacement. The test checks both banks in their installed modes.
Support detection follows signed forward/backward travel. Shoulder FK and
sampled arm skin are checked against an explicit unrelaxed reference;
forward feet/root retain the previous installed bytes. Both modes check
unaffected local channels/root XY, original source directions
(unplanted Foot reference), actual skinned soles and the retained toe-walking
negative control. Do not weaken global source checks to conceal intended
Foot edits. Shared builder changes also require shoulders/jump/furniture
regressions below. Native log validation is read-only and does not certify
native visual planting. [Inputs, private fixture and limits](assets/mixamo_walking_20261120/README.md).

## Directional Jog authoring and trial — 2026-11-20

Current user-accepted presentation keeps `movement.directionalRunAnimation.diagonalsEnabled=false`:
all four separate diagonal Jog groups are bypassed. Sheathed straight backward
and rear-diagonal Run share Jog Backward. Only straight forward Sprint uses Fast.
No asset rebuild is needed to toggle it.
`test_directional_run_animation.lua` checks this installed config, then runs the
retained enabled regressions using only a copied test config. User prefers the
disabled appearance; broader native coverage and the inventory issue remain
separate. [Scoped check log](assets/directional_jog_20261120/checks/no_diagonal_comparison.txt).

The later lifecycle fix keeps KF/source/config bytes unchanged. Its negative
test reproduces diagonal/native alternation on repeated physics positions;
live selection is now latched. Standing/pause cleanup runs under the existing
PLAYER frame owner. Backward Sprint admission, final speed/Fatigue/training
and braking tail now follow the user prohibition; run the same ten model
suites below. Retain the initial failure and partial native evidence separately:

```sh
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/test_directional_native_probe.py docs/assets/directional_jog_20261120/lifecycle_fix/native.log --lifecycle --output docs/assets/directional_jog_20261120/lifecycle_fix/native_validation.json
```

This checks native held rear-Sprint denial/zero momentum and stable diagonal
play counts in addition to the original directional playback contract. Native
inventory-after-stop/full-profile visual confirmation is still pending; see
[exact coverage](assets/directional_jog_20261120/lifecycle_fix/README.md).

Use the existing Mixamo importer/shared native KF builder and
`tools/animation_assets/directional_run_trial.json`. The new authoring wrapper
mirrors sources, keeps signed native-axis root travel and counteracts steady
unarmed OpenMW0.51 Root/Spine1/Head yaw. It writes staged assets, not runtime.
After review copy `docs/assets/directional_jog_20261120/directional_run.kf` to
the profile's runtime output. Do not enable the rejected female locomotion bank
or change native turn-to-movement globally. Original Robert only for this trial.

```sh
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/build_directional_run.py --vanilla /private/tmp/requiem-run-width-20261119/source/xbase_anim.kf
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/test_directional_run.py /private/tmp/requiem-run-width-20261119/source/xbase_anim.kf
python3 tools/check_project.py --syntax scripts/Requiem/movement.lua scripts/Requiem/sprint_animation.lua scripts/Requiem/balance_config.lua --test tools/test_directional_run_animation.lua tools/test_sprint_animation.lua tools/test_running_jump_animation.lua tools/test_movement_ramp.lua tools/test_backward_run.lua tools/test_ordinary_run.lua
python3 tools/check_project.py --test tools/test_running_power_burst.lua tools/test_levitation.lua tools/test_jump_slowfall.lua tools/test_alcohol_falls.lua
/Applications/OpenMW.app/Contents/MacOS/niftest -q Animations/xbase_anim/zz_requiem_directional_run.kf
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/test_directional_native_probe.py docs/assets/directional_jog_20261120/native_validation/probe.log
```

The asset suite checks runtime config velocities/group names, installed identity,
independent native-yaw FK/negative control, both raw Robert leg surfaces and
unchanged accepted banks/source inputs. Shared authoring edits also require
the existing shoulders/ground/V4/jump/furniture source regressions below.
Native-log validation is read-only; it does not launch/control a game. The
private fixture's input/resource shims isolate playback, not full-profile payment.
Saved native screenshots and offline source-pose previews are explicitly
separate. [Reproduction/evidence/limits](assets/directional_jog_20261120/README.md).

## Requiem Visuals ordinary-body delivery — 2026-11-20

The current optional component replaces ordinary female bodies, not a test
race. Source package files remain read-only. The frozen minimal frame JSON
and shape profile are pinned in `tools/body_assets/robert_frame_delivery_v1.json`;
do not rebuild body geometry, consume the separate neck-shortened Seducer body
or enable the retired test addons. The production addon is language-neutral.

The V18 delivery shapes the rear drape around the body and retains the V17 front overlap.
It uses the V9 underwear and the fitted common-skirt binding on the hip panels.
The standard `build_requiem_visuals.py` command below builds all eight
third-person NIFs and checks each finished file against its approved SHA-256.
It reads the weights of the original `common_skirt_01` from `Morrowind.bsa`
beside the supplied master using OpenMW's `bsatool`. Alternatively pass
`--skirt-nif` pointing at the extracted worn mesh. The resulting meshes
contain their weights at runtime. [Rear profile and fitting checks](assets/bodies/female_fit_v1/robert_rear_wrap_v18/README.md).

The underwear-only follow-up is enabled by `underwearProfile` in that same
delivery profile. Generate its cloth with the existing owner before updating
the delivery `underwearGarmentsSha256` to the resulting file hash:

```sh
python3 tools/body_study_wraps.py --body docs/assets/bodies/female_fit_v1/robert_frame_study_v1/body.json --profile tools/body_assets/robert_compact_linen_v7.json --output docs/assets/bodies/female_fit_v1/robert_compact_linen_v7/garments.json
```

The V7 base uses one broad-sided, thin paired pelvic linen surface, derived from
credited Groin0 skin rather than string-like Groin1 underwear. Its optional
`nativeGarmentLayout` retains the same two native slots; historical profiles
without that field still require their original ten pieces. Optional
`rearBridge`, `wrapUV`, `wrapRelief` and conforming `refine` settings add a
taut rear panel, continuous cloth UVs and real raised diagonal folds. V7 uses
parallel broad laps, `wrapUV.windingDirection`, posterior-only
`openingEdgeRoll` and edge0.35/three refinement levels. Refine
only aboveZ77/absX≤10.5 and fade relief over absX9–10.5 to preserve the proven
extreme leg seam. Keep thin paired faces/weights exact; no offset inner sheet
or independent intersecting overlap strip. Preserve all native records outside
both clothing slots. V7 explicitly sets `modifiedNativeSlots` to allow the
posterior upper refit through optional `chestBinding.posteriorArmRetention`.
Re-fit the neutral-A rest cut with the original2.4 solve bracket; retain
anterior geometry/normals/full weights and shared overlay binding. The new
upper gate uses66 fixed V6 source-skin witnesses/18 actual-bed views and144
inner-core samples in six bed+A/raised poses, with old V6 as a failing control.
Old profiles without that mutation scope retain their whole-upper freeze.
V6/V4 and earlier outputs remain exactly reproducible; do not overwrite history.
The reviewer accepts `--before-body-json` and `--before-cloth-texture` to retain
a correct previous comparison after updating the installed linen DDS. Its
saved Blender scene opens on the current A-pose, with packed textures and
the previous assembly isolated/hidden.

Then run the usual Visuals build below. The existing native writer copies
unchanged skin record bytes while substituting only the two cloth slots.
The underwear test pins pre-task skin native records, shared cloth properties,
all DDS/FP/addon, broad lower coverage, exact native front/back pairing and bounded actual-KF
bed poses. Closed-shell/orientation and ROI coverage are distinct from contact
diagnostics. Upper cloth still has closed thickness; lower face pairs deliberately
have zero separation while their surface carries fold relief. Keep source body-part seam overlaps and cloth edge contacts
explicit; no global collision PASS is implied. Parse all eight changed TP
NIFs. This does not replace native animation/art review.

Render matched standing/bed comparisons with
`review_robert_textures_blender.py --underwear --bed-poses --rear-bed-views`, the same source/
component/output and `--before-body-json` arguments. If Blender lacks SciPy,
pass `--bed-pose-python /path/to/asset-python`; the helper uses existing
`test_sleep_variants.sampler`, `rig_fk` and `pose_points`, not a second KF
interpolator. The saved scene contains the current A-pose plus two hidden
bed-loop snapshots. `--rear-bed-views` expands the set to61 images; optional
`--pelvis-preview` produces eight closer art images. Test historical stages
with `test_robert_underwear.py --delivery-profile /path/to/profile.json`;
the default is the active delivery profile. V7 art comparisons use V6,
while automated original coverage/rear negative controls retain the V4
fixture with explicit labels. Standing previews now use native culling as well
as bed previews. [Exact audit scope and commands](assets/bodies/female_fit_v1/robert_compact_linen_v7/README.md).

```sh
python3 tools/build_requiem_visuals.py --robert-data "/path/to/Robert/Data Files" --master "/path/to/Morrowind.esm"
python3 tools/test_requiem_visuals.py --robert-data "/path/to/Robert/Data Files"
python3 tools/test_robert_texture_detail.py --robert-data "/path/to/Robert/Data Files"
python3 tools/test_robert_fp_textures.py
python3 tools/test_robert_underwear.py
python3 tools/test_requiem_frame_study.py
```

Use a NumPy/Pillow Python environment. All16 generated NIFs also require
`niftest -q` when changed. Current source geometry is unchanged by the local
hand/foot texture pass. Its art settings/source-guide pins are in
`tools/body_assets/robert_hands_feet_v1.json`; the existing build includes it.
The DDS checker independently verifies region containment/full mips/source
and cloth preservation/shared first-person use, including a corruption control.
Disabling the delivery profile's `textureDetailProfile` and rebuilding returns
the source DDS for the body. `firstPersonTextureProfile` separately enables the dedicated4K FP hands/nails
with unchanged geometry/UV. Its config is `robert_fp_hands_v2.json`; the new
FP test checks actual separate nail components/distal direction, retained V1
body/cloth, full mip chains and texture consumers. Changed FP NIF links require
native-parser checks. Native study may add `--first-person-textures`; its
readied freeze still needs validation. The existing reviewer accepts
`--body-replacer optional/requiem_visuals/RequiemVisuals.omwaddon` together with the same
`--native-data-root` and source/master/engine/output arguments. Only the private
fixture then supplies a female ordinary Dark Elf PLAYER; production contains
BODY records only. Its `body_review.txt` accepts `playerfront/playerback/
playerside idle 0.0` for bounded native player views through the same camera
owner. Game saves and active player records are not modified by that review.

Retired body9/test-race authoring commands below are historical. Their resources
were removed from the installed component by explicit request. Historical
frame receipts remain unchanged; live removed-runtime pin checks are only
performed with an explicitly supplied `--installed-baseline`.

## Installed Run/Sprint shoulder relaxation V1 — 2026-11-19

Current profiles: `mixamo_slow_run_relaxed_shoulders.json` and
`mixamo_fast_run_relaxed_shoulders.json`, both4°clavicle depression. Existing
`active_run_trial.json` selects ordinary Run and records the Sprint pair;
`selected_trial()` remains ordinary Run, `selected_trial('sprint')` reads that
pair. No runtime selector/controller is added. The shared writer changes only
clavicle rotations after its full ground/timing pass, with native endpoint fades.

```sh
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/test_run_shoulders.py /private/tmp/requiem-run-width-20261119/source/xbase_anim.kf
```

The general Run checker tests the unrelaxed reference against source directions
when this explicit art profile is selected; never loosen the global source
threshold to hide shoulder edits. The posture test proves the intended4°,
unrelated-channel/text/controller identity and relative arm/foot preservation.
Old profiles remain historical source/ground baselines. Current receipts,
preview limits and exact rollback: [V1](assets/run_shoulders_20261119/relaxed_v1/README.md).

## Read-only Run/Sprint shoulder audit — 2026-11-19

```sh
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/audit_run_shoulders.py --vanilla /private/tmp/requiem-run-width-20261119/source/xbase_anim.kf
```

Reads installed Run/Sprint, imported source joints, native Idle/Run and the
original Robert bind. Measures clavicle elevation in a Spine2→Neck torso frame;
does not infer anatomical neck length from different source/head pivots or
judge running by Idle alone. Writes only its audit; verifies runtime/body
hash preservation. [Current bounded result](assets/run_shoulders_20261119/README.md).

## Shared Run foot support / original male-female audit — 2026-11-19

The installed trial selector now uses `mixamo_slow_run_ground_contact.json`.
Its `groundReference=footSkinMinimum` grounds the actual weighted Robert feet;
only visual root Z changes. Original source poses/timing/gameplay remain.
The default legacy profile remains reproducible byte-for-byte. Transition
sampling240fps and clearance0.25 native units are authoring values in that
profile, not runtime balance. Native transition penetrations are preserved,
not repaired by this trial.

```sh
RUN_AUTHORING=/private/tmp/requiem-run-v4-20261119/venv/bin/python
"$RUN_AUTHORING" tools/test_run_foot_contact.py /private/tmp/requiem-run-width-20261119/source/xbase_anim.kf
"$RUN_AUTHORING" tools/audit_run_robert_bodies.py --asset docs/assets/run_foot_contact_20261119/before_run.kf
```

The audit reads original male/female NIFs without editing them. Female export
keeps the strict17-mesh default; male opts into16. The native KF renderer's
`--body-reference` chooses this raw male JSON or the existing raw female JSON;
its default female reference is unchanged. Use the retained `review_scene.json`
for a visible support-plane top at Z0. Do not interpret loop previews, exact
leg-triangle tests or parser success as native gameplay/foot planting approval.
[Evidence and reproduction](assets/run_foot_contact_20261119/README.md).

## Female locomotion pack — 2026-11-19

REVERTED BY USER / OFFLINE ONLY. Current runtime uses the pre-pack set.
The retained builder/profile output `docs/assets/female_locomotion_pack_20261119/female_locomotion.kf`,
not an Animations bank. Do not reinstall the rejected female set without a
new user instruction. Commands below only reproduce the offline candidate.

The shared FBX importer accepts `--motion-kind locomotion-set` for idle,
lateral and turn files. `build_female_locomotion_pack.py` consumes centralized
`female_locomotion_pack.json`, calls the existing retargeter for each selected
source and composes a single female-bank KF. No source/mesh or shared male/
first-person override. Use in-place `(2)` turns; the other versions rotate90°.
The shared fixed-length solver has an optional anatomical knee-pole bias;
its default preserves previous deterministic builds.

```sh
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/build_female_locomotion_pack.py --vanilla /private/tmp/requiem-run-width-20261119/source/xbase_anim.kf
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/test_female_locomotion_pack.py /private/tmp/requiem-run-width-20261119/source/xbase_anim.kf
python3 tools/check_project.py --syntax scripts/Requiem/movement.lua scripts/Requiem/sprint_animation.lua scripts/Requiem/running_jump_animation.lua --test tools/test_sprint_animation.lua tools/test_running_jump_animation.lua tools/test_movement_ramp.lua tools/test_backward_run.lua tools/test_ordinary_run.lua tools/test_running_power_burst.lua tools/test_levitation.lua tools/test_jump_slowfall.lua tools/test_alcohol_falls.lua
```

Shared-builder changes also check current Slow/Fast/historical Kimodo,
running-jump and furniture deterministic consumers. Native source selection,
private fixture isolation and pending visual checks are recorded in
[the pack evidence](assets/female_locomotion_pack_20261119/README.md).

## Chair final alignment trial — 2026-11-20

The existing stride builder defaults to centralized chair_approach_v1.json for
three human chair banks; other families/beast assets use the prior gait.
Use --rig/--family to scope a build, --output-root to stage it and --baseline
only for an intentional private negative/reference export. Current checks:

```sh
python tools/build_bed_stride.py /path/to/extracted/meshes --rig xbase_anim --family chairfront --family chairleft --family chairright --check
python tools/test_bed_stride.py
python tools/test_furniture_footplants.py --family chairleft --report /private/tmp/chair-plants.json
python tools/check_project.py --test tools/test_furniture_bridge.lua
```

Native-sampled contact replay and source preview reproduction are documented
in the [trial evidence](assets/chair_approach_20261120/README.md).
Full restart required for both Lua and KF changes.

## Human side-seating V3 contact trial — 2026-11-20

Only human left/right tier35 entries are installed as a trial; other tiers and
beast assets remain prior versions. Extend the existing builder with the
explicit central profile. `--output-root` stages the complete ordinary bank
and unchanged transfer slabs. Do not run the baseline builder without the
trial profile over the installed human bank unless rolling this trial back.
The baseline command remains valid for the unchanged beast bank.

```sh
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/build_chair_animation.py /path/to/extracted/meshes --rig xbase_anim --side-study tools/animation_assets/furniture_study/side_table_v3_runtime_trial.json --check
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/test_chair_side_study.py --base /path/to/baseline/requiem_chair.kf --trial Animations/xbase_anim/requiem_chair.kf --profile tools/animation_assets/furniture_study/side_table_v3_runtime_trial.json --output /private/tmp/chair-side-validation
python3 tools/test_chair_pose.py
python3 tools/test_furniture_curves.py --report /private/tmp/chair-side-curves.json
```

`chair_side_study` fits the approved source to the existing root/marker contract,
keeps the seated loop; V3 fits explicit pelvis/ankles after mirroring and
reverses the cleared entry for rise. Individual groups are flattened only
for review.
Source/regeneration, native demo controls and bounded checks:
[current V3 contacts and reproduction](assets/furniture_motion_sources_20261119/kimodo_side_table_v3/README.md).
No production script registration. Full restart is required after replacing KFs.

## Furniture source studies / constrained Kimodo — 2026-11-19

The initial studies are offline; the later human tier35 trial is described above. Source recipes
and exact limits: [furniture study](assets/furniture_motion_sources_20261119/README.md).
The old2026-11-18 temporary inference root was removed; the restored setup is
`/private/tmp/requiem-kimodo-mac-20261119`. Pinned1.13GB motion weights and
Python3.11/Torch2.15 support MPS constraints-only inference without the large
text model. New wrapper flags: `--constraints`, `--constraints-only`, optional
`--post-process` (not enabled/tested in this study). Resolve SOMA77→30 on CPU
before MPS float32 conversion; never patch upstream skeleton code.

Prepare6/10 key poses with `prepare_furniture_motion_study.py --kimodo-root ...
--vanilla ... --profile tools/animation_assets/furniture_study/side.json
--output ...`; invoke `kimodo_motion_study.py` with CHECKPOINT_DIR pointing at
the restored checkpoints, `--device mps --constraints-only --constraints ...`
and4s/5s,100steps,seed42. `review_furniture_motion_study.py --study ... --vanilla
...` retargets through the shared builder and optionally applies the owned
contact bake. New renderer `--scene` is an offline box fixture; `--full-clip`
keeps non-cyclic timing. No script registration or installed resource edits.
`import_mixamo_motion.py --motion-kind furniture` permits stationary sources,
retaining the default forward-travel guard for locomotion. Source/geometry
checks: `test_furniture_motion_sources.py`; retain Slow/Fast/historical V4 and
running-jump regressions for shared-builder changes.

## Mixamo forward running jump trial — 2026-11-19

Use the existing importer and builder with `mixamo_running_jump_trial.json`
or `mixamo_standing_jump_trial.json`. The standing source is sampled with
`import_mixamo_motion.py --motion-kind locomotion-set`. Rebuild it with
`--trial docs/assets/mixamo_standing_jump_20261121` and the standing profile.
The backward jump uses the same importer, `--trial docs/assets/mixamo_backward_jump_20261124`
and `mixamo_backward_jump_trial.json`. Its optional foot-support fit applies
to the exported root height at departure and recovery. The asset test below
checks all three installed Mixamo jump KFs.
Its `motionKind=jump` branch resamples source frames without periodic closure,
removes authored horizontal/airborne root motion, and writes start/apex/land/
stop keys for the existing movement owner's visual helper. Do not replace
native Jump or create a new input/physics owner. The offline renderer accepts
`--full-clip`; it shows pose progression without engine flight translation.

```sh
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/build_kimodo_run_animation.py --vanilla /private/tmp/requiem-run-width-20261119/source/xbase_anim.kf --trial docs/assets/mixamo_running_jump_20261119 --profile tools/animation_assets/mixamo_running_jump_trial.json --output /private/tmp/requiem-running-jump-rebuild.kf
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/test_running_jump_animation.py /private/tmp/requiem-run-width-20261119/source/xbase_anim.kf
python3 tools/check_project.py --syntax scripts/Requiem/movement.lua scripts/Requiem/running_jump_animation.lua --test tools/test_running_jump_animation.lua tools/test_sprint_animation.lua tools/test_movement_ramp.lua tools/test_backward_run.lua tools/test_ordinary_run.lua tools/test_running_power_burst.lua tools/test_levitation.lua tools/test_jump_slowfall.lua tools/test_alcohol_falls.lua
```

Shared-builder edits also require current Slow, named Fast and historical
Kimodo V4 asset regressions. Full native setup and explicit isolation limits:
[trial evidence](assets/mixamo_running_jump_20261119/README.md).

## Mixamo Fast Run Sprint trial — 2026-11-19

The shared sampler/builder/checker retain `mixamo_fast_run_trial.json` as the
source-pose baseline; installed V1 uses `mixamo_fast_run_relaxed_shoulders.json`:
17 poses/30fps, source16/30s, `animationGroup=requiemsprintforward` and
`movementMode=sprint`. Named group changes only KF markers; Slow Run defaults
and the active ordinary-run selector stay unchanged. Installed Sprint path
is `Animations/xbase_anim/zz_requiem_sprint.kf`, a distinct custom group rather
than a second override of `runforward`. The existing movement owner calls
`sprint_animation.lua`; do not register a second input/Speed/animation engine
script. Public AnimationController hooks retain the normal priority/mask and
external-veto chain. Configured source velocity and Sprint multiplier are
checked together against neutral Walk130 ×reference2.40.

```sh
/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup --python tools/import_mixamo_motion.py -- --source '/Users/aleksey/Downloads/Fast Run.fbx' --output /private/tmp/requiem-mixamo-fast-run-20261119/import
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/build_kimodo_run_animation.py --vanilla /private/tmp/requiem-run-width-20261119/source/xbase_anim.kf --trial docs/assets/mixamo_fast_run_20261119 --profile tools/animation_assets/mixamo_fast_run_relaxed_shoulders.json --output /private/tmp/requiem-mixamo-fast-run-20261119/rebuild.kf
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/test_kimodo_run_animation.py /private/tmp/requiem-run-width-20261119/source/xbase_anim.kf --asset Animations/xbase_anim/zz_requiem_sprint.kf --trial docs/assets/mixamo_fast_run_20261119 --profile tools/animation_assets/mixamo_fast_run_relaxed_shoulders.json
python3 tools/check_project.py --syntax scripts/Requiem/movement.lua scripts/Requiem/sprint_animation.lua scripts/Requiem/balance_config.lua --test tools/test_sprint_animation.lua tools/test_movement_ramp.lua tools/test_backward_run.lua tools/test_levitation.lua tools/test_running_power_burst.lua tools/test_ordinary_run.lua
```

The preview renderer infers the unique loop group from KF markers, preserving
the same real-time clock for Slow/Fast comparisons. Native source-clock and
Run/Sprint switching have bounded confirmation in the private original-Robert
PLAYER fixture, with explicit input/regeneration isolation limits.
[Reproduction/evidence and remaining visual checks](assets/mixamo_fast_run_20261119/README.md).

## Mixamo source motion trial — 2026-11-19

Current installed revision preserves source cadence: art `timingMode=source`
uses source22/30s and the unchanged retargeted root travel, yielding native
root245.502581 units/s. Central ordinary PLAYER Run multiplier
1.888481390891914 matches neutral Walk130 to that velocity. Do not widen the
source pose or only stretch key times: OpenMW scales playback by movement
speed/root velocity. The existing `nativeVelocity` default retains historical
Kimodo builds byte-for-byte. The checker verifies source-time/config agreement
and `--compare docs/assets/mixamo_slow_run_20261119/slow_run.kf` checks all
pose/root key values unchanged at matched phase. Follow the five scoped Lua
movement tests below when changing this paired calibration.
[Current evidence/native limitations](assets/mixamo_slow_run_20261119/source_timing/README.md).

`import_mixamo_motion.py` runs in Blender background mode and reads one
Mixamo FBX without editing it. It emits source rotation deltas/positions and
an explicit native retarget map, **not** a SOMA/Kimodo-compatible motion.
`build_kimodo_run_animation.py` accepts `--profile`; its existing writer,
native root-motion contract and Robert rig stay shared. Archived Kimodo v4
uses `poseRefinementsEnabled=true`; installed Slow Run sets it false and uses
zero extra lean/yaw. `tools/animation_assets/active_run_trial.json` selects
the source motion directory and art profile for default CLI build/check.
This is authoring metadata; no runtime toggle or second animation owner.

The explicit user request installs the previewed Slow Run in the existing
`Animations/xbase_anim/zz_requiem_kimodo_run.kf` path (historic filename).
Default checker verifies this installed asset using the active selection.
The OpenMW profile already loads the repository; restart is required.
For rollback, restore `comparison_reference_v4.kf` from the Slow Run evidence
and select `docs/assets/kimodo_running_trial_20261118` plus
`tools/animation_assets/kimodo_run_trial.json` in the same authoring selector.
Do not add a second runtime KF to override the first.

```sh
/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup --python tools/import_mixamo_motion.py -- --source '/Users/aleksey/Downloads/Slow Run.fbx' --output /private/tmp/requiem-mixamo-slow-run-20261119/import
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/build_kimodo_run_animation.py --vanilla /private/tmp/requiem-run-width-20261119/source/xbase_anim.kf --trial /private/tmp/requiem-mixamo-slow-run-20261119/import --profile tools/animation_assets/mixamo_slow_run_trial.json --output /private/tmp/requiem-mixamo-slow-run-20261119/slow_run.kf
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/test_kimodo_run_animation.py /private/tmp/requiem-run-width-20261119/source/xbase_anim.kf --asset /private/tmp/requiem-mixamo-slow-run-20261119/slow_run.kf --trial /private/tmp/requiem-mixamo-slow-run-20261119/import --profile tools/animation_assets/mixamo_slow_run_trial.json
```

The same checker retains all current v4 style bounds for its enabled profile.
Unrefined imports instead verify authored joint directions; geometry/root/
limb/loop checks remain common. If actual left/right skin projections overlap,
triangle SAT (including coplanar axes) verifies3D surface intersections after
spatial broad phase, rather than treating projection overlap as a collision.

Preview with the shared renderer's `--native-kf`, `--compare-kf`,
`--reference-label`, `--candidate-label`, `--native-view front|side|back` and
`--comparison-seconds 3`. A positive comparison duration samples both clips
at the same real-time clock; the default0 compares normalized loop phases.
GIF timestamps respect10ms granularity. Preview output stays authoring-only;
[Slow Run evidence](assets/mixamo_slow_run_20261119/README.md).

## Kimodo local motion study — 2026-11-18

The raw SOMA output is offline material; its native trials are archived and
the current installed source is selected as described above. The tested
M4 Pro setup uses a separate Python3.11 environment, official Kimodo source
and SOMA-RP-v1.2 weights, plus kimodo.cpp's public `kmd-encode` utility with
Q4_K_M LLM2Vec weights. Source checkouts remain unmodified. Exact revisions,
weight hashes, package versions and observed timings are preserved in the
[trial receipt](assets/kimodo_running_trial_20261118/receipt.json) and
[environment](assets/kimodo_running_trial_20261118/environment.txt).

On Apple Silicon, run `tools/Install-Kimodo.command` in macOS Terminal to
restore the environment under `~/Code/kimodo-runtime`. The installer logs to
`install.log` there and runs two generation checks: a constrained stance
transition (`boxing-test`) and a text-conditioned motion (`low-health-test`).
The original temporary environment was removed. Its historical command was:

```sh
KIMODO_TRIAL=/private/tmp/requiem-kimodo-mac-20261118
env CHECKPOINT_DIR="$KIMODO_TRIAL/checkpoints" HF_HOME="$KIMODO_TRIAL/huggingface" HF_HUB_OFFLINE=1 PYTORCH_ENABLE_MPS_FALLBACK=1 "$KIMODO_TRIAL/venv/bin/python" tools/kimodo_motion_study.py --kimodo-root "$KIMODO_TRIAL/kimodo" --output "$KIMODO_TRIAL/another-running" --device mps --encoder "$KIMODO_TRIAL/cpp-build/kmd-encode" --text-weights "$KIMODO_TRIAL/native-text/Llama-3-Kimodo-Q4_K_M.gguf" --duration 4 --steps 100 --seed 42 --prompt "A person runs forward at a steady pace."
"$KIMODO_TRIAL/venv/bin/python" tools/render_kimodo_study.py --kimodo-root "$KIMODO_TRIAL/kimodo" --output "$KIMODO_TRIAL/another-running"
```

MPS requires a native Mac process with GPU access. The wrapper loads the
official model on CPU, uses public PyTorch float32/device conversion and the
public `load_model(text_encoder=...)` hook; no monkey-patching or dependency
source edits. The native text-encoder process exits before motion generation.
`--embedding` accepts a precomputed4096-float LLM2Vec file instead. CPU/CUDA
options exist but full samples on those devices are UNTESTED here.

To recreate after temporary-folder cleanup, use the pinned upstream sources
and Python packages from the receipt/environment. Build `kmd-encode` with
Vulkan/Metal/OpenMP disabled (CPU/Accelerate); keep the binary/build tree
together for dynamic-library resolution. Download the specified public SOMA
checkpoint and native Q4_K_M text weights plus adjacent `tokenizer.gguf` from
their recorded Hugging Face repositories. The checkpoint-directory symlink
is named `Kimodo-SOMA-RP-v1.2`. Model weights/SDKs stay outside the repository.
The SOMA preview uses upstream `kimodo-viser` and Blender4.5.

Native forward-run build/check (NumPy/SciPy; no inference SDK needed): extract
the original `meshes/xbase_anim.kf` read-only with bsatool. Its hash is checked
against the existing native animation source manifest. Then run:

```sh
"$KIMODO_TRIAL/venv/bin/python" tools/build_kimodo_run_animation.py --vanilla /private/tmp/requiem-kimodo-game-20261118/source/xbase_anim.kf --output Animations/xbase_anim/zz_requiem_kimodo_run.kf
"$KIMODO_TRIAL/venv/bin/python" tools/test_kimodo_run_animation.py /private/tmp/requiem-kimodo-game-20261118/source/xbase_anim.kf
/Applications/OpenMW.app/Contents/MacOS/niftest Animations/xbase_anim/zz_requiem_kimodo_run.kf
```

Art tuning lives in `tools/animation_assets/kimodo_run_trial.json`. Keep builder
receipts outside `Animations`; only the KF is a runtime animation resource.
It is language-neutral. All body review must use ordinary Robert Body. Native
[fixture, screenshots and scope](assets/kimodo_running_trial_20261118/native_robert/README.md).

Archived pose v4 retains v3 swing-only thigh drive24° and early knee fold38°,
with peaks0.65/0.38. It adds ankle-lane mean outward offset0.8 native units
and lateral-excursion scale0.75. Root/cadence and the v2 ramp are unchanged.
The existing fixed-length leg solve is shared by stride and width refinement.
The checker accepts `--asset PATH` for a staged KF and `--compare PATH` for
archived v3 root/upper-body/hip/foot-heading and forward/vertical ankle checks.
It also checks original Robert leg surfaces over241 full-clip samples.

V4's separate authoring environment is `/private/tmp/requiem-run-v4-20261119/venv`
(Python3.14, NumPy2.5.5, SciPy1.18.1, Pillow13.0.0). No inference SDK/weights
are needed for native KF build, tests or the new offline native-KF preview.

```sh
RUN_AUTHORING=/private/tmp/requiem-run-v4-20261119/venv/bin/python
"$RUN_AUTHORING" tools/test_kimodo_run_animation.py /private/tmp/requiem-run-width-20261119/source/xbase_anim.kf --asset docs/assets/mixamo_slow_run_20261119/comparison_reference_v4.kf --trial docs/assets/kimodo_running_trial_20261118 --profile tools/animation_assets/kimodo_run_trial.json --compare docs/assets/kimodo_running_trial_20261118/native_robert/run_v4/previous_run.kf
"$RUN_AUTHORING" tools/render_kimodo_study.py --native-kf Animations/xbase_anim/zz_requiem_kimodo_run.kf --compare-kf docs/assets/kimodo_running_trial_20261118/native_robert/run_v4/previous_run.kf --output /private/tmp/kimodo-v4-preview
python3 tools/audit_kimodo_run_width.py --vanilla /private/tmp/requiem-run-width-20261119/source/xbase_anim.kf --label v4 --output /private/tmp/kimodo-v4-width.json
```

The renderer's native mode skins the raw Robert reference with written KF
matrices/weights, producing a labelled offline GIF and contact sheet. Positive
sampled leg-skin separation and this preview do not establish native terrain,
contact or gameplay quality. Native v4 remains UNTESTED.
[v4 receipt and scope](assets/kimodo_running_trial_20261118/native_robert/run_v4/README.md).

The separate PLAYER acceleration trial uses existing `movement.lua` and pure
`movement_ramp.lua`, with `balance_config.movement.motionRamp`. No new
omwscripts registration or UI strings. Scoped checks:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/movement.lua scripts/Requiem/movement_ramp.lua scripts/Requiem/balance_config.lua --test tools/test_movement_ramp.lua tools/test_backward_run.lua tools/test_levitation.lua tools/test_running_power_burst.lua tools/test_ordinary_run.lua
```

Restart OpenMW to load the changes. To undo only the acceleration trial, set
`movement.motionRamp.enabled=false`; removing the own KF restores the animation
separately. Native current-save probe uses an isolated copied save and public
interfaces/input actions, never the original save. Sprint did not activate in
that fixture; it remains native UNTESTED. The native Run minimum speed floor
is retained. [v2 evidence](assets/kimodo_running_trial_20261118/native_robert/run_v2/README.md).

## Dark Seducer V20 — curvature direction — 2026-11-21

[Current model and evidence](assets/dark_seducer/frame_fit_v20/README.md).
The renderer defaults to `tools/body_assets/dark_seducer_frame_fit_v20.json`.
Lower cut/chart and rear return controls0/1 change against V19; normalize that one default
path and the renderer is byte-exact V19. Whole-cut ends and teeth, surfaces,
walls, materials, rims/upper inlay and cloth settings remain protected. The
internal rear neck is relocated to remove the returning hook. The only lower
inlay exception follows that new throat; other motifs and every finish setting
remain exact. Both notches have G1 direction continuity, not equal C1 speed. V17 remains the numeric baseline;
matched images use the actual previous V19 scene as visual baseline.

Use [the shared workflow](assets/dark_seducer/frame_fit_v20/reproduce_checks/README.md)
and final build arguments. Existing V19 QA helpers now accept `--revision20`
(as separate `--revision 20` CLI tokens), pinned prior profile/runtime witnesses,
and `--visual-baseline-revision 19` where applicable. Default19 semantics and
historical models/receipts remain unchanged. For this candidate also pass
`--prior-allow-lower-inlay-curves`, authorized only for rear curve6 controls0/1;
the actual delta is recorded. All11 validators and original
limits/negative fixtures are reused; no copied QA system or new runtime owner.

The artifact-specific warm-start reproduction calls the existing untangle and
quality functions. Never replace a pinned chart during a QA process. The
projection diagnostic is not rendered-pixel conformity: it includes hidden
roots and checks signed bows, G1, a monotone S and clothward screen-X
monotonicity through the rear tooth in both back cameras. The rejected hook
must fail the same predicate. The new three-line close-up
sheet must also be actually inspected, alongside direct/oblique saved renders.
V19's prior backing/overlap-only art verdict missed this requirement.

All11 focused receipts PASS; full moving garment remains FAIL. Native/game and
user art acceptance remain UNTESTED. See the final manifest and current README
for exact measured counts and explicitly inspected image hashes.

## Dark Seducer V19 — local plate junctions — 2026-11-21

[Current model and evidence](assets/dark_seducer/frame_fit_v19/README.md).
At that revision the renderer defaulted to `tools/body_assets/dark_seducer_frame_fit_v19.json`.
Numeric/source baseline is V17; V18 remains rejected. Explicit historical
profiles are required when reproducing earlier revisions.

The existing plate owner loads a SHA-pinned unfolded lower cut through
`tools/dark_seducer_plate_chart.py`. The offline baker
`tools/bake_dark_seducer_plate_chart.py` uses SciPy; Blender consumes only the
fixed JSON. The chart records the exact contour/progress digest and requires
finite coordinates, exact boundaries and every triangle positive. Recutting
requires a new bake/hash; do not silently regenerate the selected chart.
The lower grid is101×81, upper/global57×49. All paired-shell readers resolve
actual tier dimensions through `get_plate_grid_shape`; old fixtures and
acceptance limits remain unchanged.

Physical lower trim/inlay uses the actual outer-core BVH as a face locator;
independent float64 triangle distance verifies membership without accepting
float32 BVH distance error. Wall tests require exact analytical0.40 construction
before the canonical Pelvis rest-bake and exact saved coordinates afterwards.
The full upper leaf/finish and complete protected body/Belt/rig data have
independent exact five-pose guards. Authored physical steel returns are allowed
only by exact declared side/tier/curve/layer/material; unrelated leaks fail.

Use [the executed build arguments](assets/dark_seducer/frame_fit_v19/reproduce_checks/build_arguments.json)
and [the final QA instructions](assets/dark_seducer/frame_fit_v19/reproduce_checks/README.md).
The four groups require profile/renderer/chart-helper/chart-baker SHA arguments,
`--cloth-scope refit --allow-tier-offsets`; suspension progress is unchanged.
All11 positives pass. T/A/cast zero-contact, all5 stacks, stride seats/axis gates
and actual Belt witnesses pass; canonical full motion remains FAIL.

Read-only matched rendering produces5 V17 and5 V19 actual T views including
rear oblique. The existing sheet owner creates7 V19 sheets, including correct
front and large-right-rear concept crops. V17/V18 layouts remain unchanged.
Nine actual final images are explicitly inspected; generated counts are not
inspection evidence. Optional global overlap graphs were not rerun. Native
delivery and user artistic acceptance remain UNTESTED.

## Dark Seducer V18 — unresolved root trial — 2026-11-21

[Saved study and comparison](assets/dark_seducer/frame_fit_v18/README.md) is
not selected. The renderer defaulted to V17 at that trial; explicit `--armor-profile
 tools/body_assets/dark_seducer_frame_fit_v18.json` reproduces the trial.
Its saved build hash records the source before the V19 algorithm extension.
Actual source/profile/image hashes are retained in the matched-render receipt.
The sheet owner handles V17/V18 through the same layout and adds a local
front/rear concept/baseline/current comparison for V18. Cropping and uniform
resizing only; no painted model changes.

V18 scope PASS does not imply construction or concept acceptance. Canonical
construction FAIL; primary/plates/finite suites NOT RUN, no final positive
manifest. Do not reuse V17 positives for V18. Future corrected candidates
must rerun their actual SOURCE, protected geometry and shell/stack checks.

## Dark Seducer V17 — concept contours and overlap — 2026-11-21

At this revision the renderer defaulted to `tools/body_assets/dark_seducer_frame_fit_v17.json`.
Only the default path changes in renderer code; the scope audit normalizes
that single change and requires byte equality with V16. The profile changes
cut boundaries, hidden-root trimming and metadata. V16 fair body surface,
layer normal offsets, walls, curl, materials and all textile/contact settings
remain identical. New contour coverage requires owned cloth refit through the
existing owner, so the exact guard uses `--change-scope fit --before-dir` V16
and the existing full SOURCE suite is required. Do not claim all non-Hip cloth
coordinates frozen or reuse historical V16 receipts as new V17 tests.

The focused QA runner lives in the [model reproduction folder](assets/dark_seducer/frame_fit_v17/README.md).
Run its `primary`, `plates`, `construction` and `finite` groups with explicit
current profile/renderer SHA arguments and `--cloth-scope refit`. Nine positive
receipts PASS for this scope; canonical full motion and all-Belt/pose
witnesses remain separate. Do not repeat unrelated BODY-input/shader negative
suites merely to keep a historical receipt count. Current actual source,
complete weights/maps, zero-area geometry, paired walls, original V12/V14
rejected fixtures and full pose construction remain required.

`render_matched_contours.py` produces eight actual V16/V17 T-scene images with
identical cameras/light and actual suspension. `actual_contour_measurements.py`
and `plot_contour_measurements.py` extract/plot real outlines and common-grid
overlap. `tools/body_review_sheets.py --armor-study-dir` V17 uses the existing
layout owner for five focused comparison/pose sheets. Record only individually
inspected image hashes, then write the manifest after all QA processes close.
Drawings are not calibrated hidden-geometry measurements; no exact C1 overlap
percentage or artistic PASS threshold may be inferred from them.

Final V17:9 focused positives PASS, exact protected-coordinate error0.0 in
all5 poses, current SOURCE controls and all actual wall/stack/finite witnesses.
T/A/cast/all5 stacks/4 stride attachments/all20 axes/all-Belt T/stride pass;
full motion remains FAIL with current V17/V16 counts retained in the manifest.
The minimum rivet-axis dot.940710646 is above unchanged.85 but below V16;
record the reduced seat quality. Sixteen named images inspected;36 top-level
PNG/7BLEND plus4 baseline images. Exact selected build arguments are retained
in `frame_fit_v17/reproduce_checks/build_arguments.json`. Native/user art
acceptance remains UNTESTED.

## Dark Seducer V16 — fair body-following plates — 2026-11-20

IMPLEMENTED authoring route; current evidence is retained with the
[V16 model](assets/dark_seducer/frame_fit_v16/README.md). The renderer defaults
to V16 at this revision; current default is V20. Pass historical profiles
explicitly, including `tools/body_assets/dark_seducer_frame_fit_v16.json`. Shared cubic-height convex ovals replace compound local
radial forms. A recut upper margin fits below the frozen belt, and only the
highest root has a short outward turn. Owned cloth may refit beneath the
new steel through the same SOURCE owner; BODY/head/rig/Belt/other armor stay
exact. Both fold caps reserve wall/layer depth along the actual face normal,
consistently with the soft base. Art parameters are centralized in the profile;
contact thresholds and rejected fixtures are unchanged.

```sh
blender --background --factory-startup --python-exit-code 1 --python tools/blender_dark_seducer_blockout.py -- --body-json docs/assets/bodies/female_fit_v1/robert_neck_study_v1/body.json --output docs/assets/dark_seducer/frame_fit_v16 --armor-study --armor-profile tools/body_assets/dark_seducer_frame_fit_v16.json --form-poses t,a,cast,stride,sit --form-passes views,poses,details
blender --background --factory-startup --python-exit-code 1 --python tools/check_dark_seducer_boot_revision.py -- --study-dir docs/assets/dark_seducer/frame_fit_v16 --profile tools/body_assets/dark_seducer_frame_fit_v16.json --change-scope fit --before-dir docs/assets/dark_seducer/frame_fit_v15
blender --background --factory-startup --python-exit-code 1 --python tools/check_dark_seducer_construction.py -- --study-dir docs/assets/dark_seducer/frame_fit_v16 --profile tools/body_assets/dark_seducer_frame_fit_v16.json --groups skirt --before-dir docs/assets/dark_seducer/frame_fit_v15
blender --background --factory-startup --python-exit-code 1 --python docs/assets/dark_seducer/frame_fit_v16/reproduce_checks/actual_body_fit_sections.py -- --study-dir docs/assets/dark_seducer/frame_fit_v16 --profile tools/body_assets/dark_seducer_frame_fit_v16.json
python3 docs/assets/dark_seducer/frame_fit_v16/reproduce_checks/plot_body_fit_sections.py docs/assets/dark_seducer/frame_fit_v16/plate_body_fit_sections.json
python3 tools/body_review_sheets.py --armor-study-dir docs/assets/dark_seducer/frame_fit_v16
```

The durable `reproduce_checks/final_authoring_qa.py` runs primary, regression
and construction groups with explicit frozen source/profile SHA arguments.
Its construction group also records all actual Belt objects in T/stride.
Use `finite_mesh_scan.py` and the existing BODY-input controls, then regenerate
the physical plots, review sheets and enumerated visual receipt before
`write_qa_manifest.py`. Keep V14's rejected closed-core and V12's rejected
acute-corner fixtures. The fit guard excludes only Hip/Skirt coordinate
changes and explicitly requires zero error for BODY/head/Belt/other armor,
exact rig and complete actual SOURCE cloth bindings. Preserve all protected
pose/attachment/axis witnesses separately from the canonical full-motion
status. Ray gaps and output image counts are not artistic acceptance gates.
Do not delete `review_baseline/` or `reproduce_checks/` when rebuilding.

Final V16:16 positive receipts pass; exact protected-coordinate error0.0
across5 poses, SOURCE binding suite, actual paired0.40-native walls and finite
readback pass. Neutral T/A/cast, all5 plate stacks, stride BODY/arms0,
4 stride attachments/all20 rivet axes and all-Belt T/stride0 are completed
witnesses. Canonical full motion remains FAIL with actual V16 counts retained
in the model README/manifest; do not mask new contact counts as unchanged
inherited failures. Thirty named visual files were individually inspected;
80 generated images do not imply80 inspections or user artistic acceptance.

## Dark Seducer V15 — smooth rear overlap — 2026-11-20

Historical bounded correction is IMPLEMENTED / TESTED; source profile is
`tools/body_assets/dark_seducer_frame_fit_v15.json` (explicit historical profile). Both walls stay
0.40 native. `smoothRestNesting` selects broad analytic rest forms and a
strictly monotone hidden-root recut; this route bypasses both historical local
nesting caps and iterative per-corner fitting. V14 remains reproducible only
through its explicit profile. All non-Hip geometry and accepted V13 cloth/belt
support remain frozen. Current profile values are centralized art parameters,
not changed fit acceptance values or gameplay balance.

The fixed rear-tip camera pair is also rendered from immutable V14 A for a
same-camera comparison. A separate actual T-grid section script measures the
reported point; it adds no arbitrary smoothness PASS threshold. Look at the
whole lower face in neutral clay/normal views with upper leaf hidden, plus
the lit complete assembly. Contact PASS cannot establish absence of a dent.

```sh
blender --background --factory-startup --python-exit-code 1 --python tools/blender_dark_seducer_blockout.py -- --body-json docs/assets/bodies/female_fit_v1/robert_neck_study_v1/body.json --output docs/assets/dark_seducer/frame_fit_v15 --armor-study --armor-profile tools/body_assets/dark_seducer_frame_fit_v15.json --form-poses t,a,cast,stride,sit --form-passes views,poses,details
blender --background --factory-startup --python-exit-code 1 --python tools/check_dark_seducer_boot_revision.py -- --study-dir docs/assets/dark_seducer/frame_fit_v15 --profile tools/body_assets/dark_seducer_frame_fit_v15.json --change-scope plate --before-dir docs/assets/dark_seducer/frame_fit_v14
blender --background --factory-startup --python-exit-code 1 --python tools/check_dark_seducer_construction.py -- --study-dir docs/assets/dark_seducer/frame_fit_v15 --profile tools/body_assets/dark_seducer_frame_fit_v15.json --groups skirt --before-dir docs/assets/dark_seducer/frame_fit_v14
blender --background --factory-startup --python-exit-code 1 --python docs/assets/dark_seducer/frame_fit_v15/reproduce_checks/render_v14_rear_tip_baseline.py
blender --background --factory-startup --python-exit-code 1 --python docs/assets/dark_seducer/frame_fit_v15/reproduce_checks/plate_rear_tip_sections.py -- --study-dir docs/assets/dark_seducer/frame_fit_v15 --profile tools/body_assets/dark_seducer_frame_fit_v15.json
python3 docs/assets/dark_seducer/frame_fit_v15/reproduce_checks/plate_rear_tip_sections.py --plot-only --study-dir docs/assets/dark_seducer/frame_fit_v15
python3 tools/body_review_sheets.py --armor-study-dir docs/assets/dark_seducer/frame_fit_v15
```

The existing V14 validation commands also accept explicit V15 paths. Retain
V14's rejected closed-core nesting fixture and V12's rejected acute-corner
shell fixture; do not regenerate those controls with the corrected source.
Final protected gates include neutral T/A/cast, actual plate-stack separation
in every stored pose, stride BODY/arm zero, all four stride attachment pairs
PASS, and all four actual rivet-axis checks PASS in each of the five poses.
Inspect these explicit outcomes so the known fabric FAIL cannot hide a new
moving fastener defect. Keep the canonical overall status unchanged. Full
moving cloth/waist/seated fit remains a separate known FAIL until repaired. Native delivery
and user art acceptance are UNTESTED. Do not remove `review_baseline/` or
`reproduce_checks/` when rebuilding the V15 output.
Final:16 positive receipts pass; preserved non-Hip coordinate error0.0 in five
poses, lower point turn1.74°, all5 stacks/stride4 attachments/all20 rivet axes
pass. Full motion remains canonical FAIL for the explicitly documented fabric,
waist and seated-fit limitations. Exact batch reproduction and input pins are
retained with the model, including strengthened completion witnesses.
[Historical V15 correction and receipts](assets/dark_seducer/frame_fit_v15/README.md).

## Dark Seducer V14 — 5 mm plates with closed-shell nesting — 2026-11-20

Historical V14 uses `tools/body_assets/dark_seducer_frame_fit_v14.json`.
The renderer defaulted to V14 at this revision; current default is V20.
Always pass historical profiles explicitly.
The0.40-native wall is about5mm, approximately67% thicker than V13. Actual
closed upper shells, cut boundaries, lower face interiors and the lower inward
shell/trim are fitted through the existing construction owner. Keep0.18-native
stack reserve,0.13 closed-boundary reserve, lower free support extra0.34 and
the upper0.16 flare confined to front/rear margins. Its lateral wrist zone
retains its original exterior seat. These are construction values, not weaker
contact or shell acceptance limits.

`clothPlateSupportReference` pins the immutable V13 profile at
`b75d074e92e0e58d06b1814f1e7b65ce9ad8555a2b72d6d8a2b79a9490b6f4d4`.
It preserves the V13 cloth/belt support rather than refitting the skirt when
metal thickness changes. The strict `--change-scope plate` guard uses V13 as
baseline and protects BODY6bf1/head/39-bone rig and every non-HIP surface,
including actual cloth/belt geometry, UVs, complete weights and visibility.
All existing fit/construction acceptance values remain unchanged.

Final authoring build is TESTED: scene/rest/selected-pose/material/thickness,
eight regressions, eleven BODY-input negatives and explicit finite-coordinate
readback pass (16 positive receipts). The five-pose plate-only guard preserves
all non-Hip geometry/UV/full weights/rig at coordinate error0.0. T/A/cast full
construction and all five core/trim stacks pass; protected stride BODY/arms
remain zero. Full stride/sit cloth/waist/seated-fit construction remains FAIL.
Actual render review is bounded; native and user art acceptance are UNTESTED.

```sh
python3 tools/test_dark_seducer_body_input.py --profile tools/body_assets/dark_seducer_frame_fit_v14.json
blender --background --factory-startup --python-exit-code 1 --python tools/blender_dark_seducer_blockout.py -- --body-json docs/assets/bodies/female_fit_v1/robert_neck_study_v1/body.json --output docs/assets/dark_seducer/frame_fit_v14 --armor-study --armor-profile tools/body_assets/dark_seducer_frame_fit_v14.json --form-poses t,a,cast,stride,sit --form-passes views,poses,details
blender --background --factory-startup --python-exit-code 1 --python tools/verify_requiem_body_scene.py -- --armor-study-dir docs/assets/dark_seducer/frame_fit_v14 --armor-profile tools/body_assets/dark_seducer_frame_fit_v14.json
blender --background --factory-startup --python-exit-code 1 --python tools/check_dark_seducer_fit.py -- --study-dir docs/assets/dark_seducer/frame_fit_v14 --profile tools/body_assets/dark_seducer_frame_fit_v14.json
blender --background --factory-startup --python-exit-code 1 --python tools/check_dark_seducer_fit.py -- --study-dir docs/assets/dark_seducer/frame_fit_v14 --profile tools/body_assets/dark_seducer_frame_fit_v14.json --pose-only
blender --background --factory-startup --python-exit-code 1 --python tools/check_dark_seducer_construction.py -- --study-dir docs/assets/dark_seducer/frame_fit_v14 --profile tools/body_assets/dark_seducer_frame_fit_v14.json --groups skirt --before-dir docs/assets/dark_seducer/frame_fit_v13
blender --background --factory-startup --python-exit-code 1 --python tools/check_dark_seducer_boot_revision.py -- --study-dir docs/assets/dark_seducer/frame_fit_v14 --profile tools/body_assets/dark_seducer_frame_fit_v14.json --change-scope plate --before-dir docs/assets/dark_seducer/frame_fit_v13
blender --background --factory-startup --python-exit-code 1 --python tools/check_dark_seducer_material_graph.py -- --reference-scene docs/assets/dark_seducer/frame_fit_v13/armor_a_pose.blend --reference-profile tools/body_assets/dark_seducer_frame_fit_v13.json --scene docs/assets/dark_seducer/frame_fit_v14/armor_a_pose.blend --profile tools/body_assets/dark_seducer_frame_fit_v14.json --output docs/assets/dark_seducer/frame_fit_v14/material_graph_review.json
blender --background --factory-startup --python-exit-code 1 --python tools/test_dark_seducer_plate_nesting.py -- --scene docs/assets/dark_seducer/frame_fit_v14/armor_t_pose.blend --profile tools/body_assets/dark_seducer_frame_fit_v14.json --output docs/assets/dark_seducer/frame_fit_v14/plate_nesting_regression.json
blender --background --factory-startup --python-exit-code 1 --python tools/test_dark_seducer_plate_finishes.py -- --scene docs/assets/dark_seducer/frame_fit_v14/armor_t_pose.blend --profile tools/body_assets/dark_seducer_frame_fit_v14.json --output docs/assets/dark_seducer/frame_fit_v14/plate_finish_regression.json
blender --background --factory-startup --python-exit-code 1 --python tools/test_dark_seducer_panel_laps.py -- --scene docs/assets/dark_seducer/frame_fit_v14/armor_t_pose.blend --profile tools/body_assets/dark_seducer_frame_fit_v14.json --output docs/assets/dark_seducer/frame_fit_v14/panel_lap_regression.json
python3 tools/body_review_sheets.py --armor-study-dir docs/assets/dark_seducer/frame_fit_v14
```

The nesting regression uses the durable actual four-core fixture in
`frame_fit_v14/reproduce_checks/rejected_vertex_only_nesting.*`. The final
positive full core/trim stack must pass the same canonical gate that rejects
this closed but crossed negative case. Do not regenerate the rejected fixture
from the corrected owner. Existing source/waist/ray/hem/shell controls accept
explicit V14 study/profile arguments; retain V12's acute-corner fixture for the
separate shell-offset regression. The finish regression deliberately retains
its historical V12 single-material reference, while unchanged active shader
graphs and plate-only geometry compare against V13.

After full construction, preserve the positive checks below independently of
the known stride/sit cloth/waist result. An overall motion FAIL must not hide
a new metal, BODY, wrist or neighbouring-panel regression.

```sh
python3 - <<'PY'
import json
from pathlib import Path
folder = Path('docs/assets/dark_seducer/frame_fit_v14')
review = json.loads((folder / 'skirt_construction_review.json').read_text())
for pose in ('t', 'a', 'cast'):
    assert review['poses'][pose]['skirtConstruction']['status'].startswith('PASS'), pose
stride = review['poses']['stride']['skirtConstruction']
assert stride['actualPlateStack']['status'].startswith('PASS')
for group in ('body', 'armArmor'):
    assert stride['sideHipKnownContacts'][group]['crossingTrianglePairs'] == 0, group
for group in ('newGarmentToVisibleBody', 'newAttachmentToContinuousCloth', 'newGarmentToArmArmor'):
    assert stride[group]['crossingTrianglePairs'] == 0, group
assert stride['actualOuterPanelLaps']['crossingTrianglePairs'] == 0
frozen = json.loads((folder / 'plate_revision_review.json').read_text())
assert frozen['status'].startswith('PASS')
print('PASS protected plate and frozen-garment checks; full motion remains a separate result')
PY
```

Frozen build inputs: profile
`1a3a2a8150b3aa98bfefe7f1ef12a739ffd13ba35639d37b60f41c01e555917d`, renderer
`4d5ad69d259a74739d846af8e69137b74df6d9d6ae3f662ee3a215cd195cf586`.
No game installation follows from these commands. Native NIF/KF/material/DQ
parity and final user art acceptance remain UNTESTED. The V13 and older recipes
below remain historical references and must keep their own profiles/receipts.
[Current V14 model and verification](assets/dark_seducer/frame_fit_v14/README.md).

## Dark Seducer V13 — thicker hip shells and separate sewn panels — 2026-11-20

Historical V13 uses `tools/body_assets/dark_seducer_frame_fit_v13.json`,
with frozen V12 BODY/head/rig/non-skirt equipment as the comparison baseline.
The renderer defaults to V13; pass historical profiles explicitly.
Six broad source-mapped outer pieces retain exact lining corners, explicit
diagonals and complete weights; only cut/lap/normal stand-off and cloth UV
direction change. The real0.24-native hip walls retain the exterior seat with
0.44-native underlap room and use the existing silver on actual closed cut faces.
All existing fit/construction limits remain fixed. The source owner now also
checks every actual outer-panel pair. The scene verifier checks actual steel
front/inner polygons and silver mixed-side wall polygons, with historical
single-finish behavior preserved and real-assignment negative controls.
Full stored-motion FAIL and native UNTESTED are separate from neutral fit.

```sh
python3 tools/test_dark_seducer_body_input.py --profile tools/body_assets/dark_seducer_frame_fit_v13.json
blender --background --factory-startup --python-exit-code 1 --python tools/blender_dark_seducer_blockout.py -- --body-json docs/assets/bodies/female_fit_v1/robert_neck_study_v1/body.json --output docs/assets/dark_seducer/frame_fit_v13 --armor-study --armor-profile tools/body_assets/dark_seducer_frame_fit_v13.json --form-poses t,a,cast,stride,sit --form-passes views,poses,details
blender --background --factory-startup --python-exit-code 1 --python tools/verify_requiem_body_scene.py -- --armor-study-dir docs/assets/dark_seducer/frame_fit_v13 --armor-profile tools/body_assets/dark_seducer_frame_fit_v13.json
blender --background --factory-startup --python-exit-code 1 --python tools/check_dark_seducer_fit.py -- --study-dir docs/assets/dark_seducer/frame_fit_v13 --profile tools/body_assets/dark_seducer_frame_fit_v13.json
blender --background --factory-startup --python-exit-code 1 --python tools/check_dark_seducer_fit.py -- --study-dir docs/assets/dark_seducer/frame_fit_v13 --profile tools/body_assets/dark_seducer_frame_fit_v13.json --pose-only
blender --background --factory-startup --python-exit-code 1 --python tools/check_dark_seducer_construction.py -- --study-dir docs/assets/dark_seducer/frame_fit_v13 --profile tools/body_assets/dark_seducer_frame_fit_v13.json --groups skirt --before-dir docs/assets/dark_seducer/frame_fit_v12
blender --background --factory-startup --python-exit-code 1 --python tools/check_dark_seducer_boot_revision.py -- --study-dir docs/assets/dark_seducer/frame_fit_v13 --profile tools/body_assets/dark_seducer_frame_fit_v13.json --change-scope skirt --before-dir docs/assets/dark_seducer/frame_fit_v12
blender --background --factory-startup --python-exit-code 1 --python tools/test_dark_seducer_plate_finishes.py -- --scene docs/assets/dark_seducer/frame_fit_v13/armor_t_pose.blend --profile tools/body_assets/dark_seducer_frame_fit_v13.json --output docs/assets/dark_seducer/frame_fit_v13/plate_finish_regression.json
blender --background --factory-startup --python-exit-code 1 --python tools/test_dark_seducer_panel_laps.py -- --scene docs/assets/dark_seducer/frame_fit_v13/armor_t_pose.blend --profile tools/body_assets/dark_seducer_frame_fit_v13.json --output docs/assets/dark_seducer/frame_fit_v13/panel_lap_regression.json
python3 tools/body_review_sheets.py --armor-study-dir docs/assets/dark_seducer/frame_fit_v13
```

Material/source/waist/thickness/ray/hem/shell regressions below accept explicit
V13 study/profile arguments; use V12 for unchanged upper/boot graph comparison.
After the full construction command, retain the positive protected-pose checks
below even while the overall stride/sit textile result is the documented FAIL.
The known motion failure must not mask a new wrist or BODY intersection.

```sh
python3 - <<'PY'
import json
from pathlib import Path
review = json.loads(Path('docs/assets/dark_seducer/frame_fit_v13/skirt_construction_review.json').read_text())
for pose in ('t', 'a', 'cast'):
    assert review['poses'][pose]['skirtConstruction']['status'].startswith('PASS'), pose
stride = review['poses']['stride']['skirtConstruction']
for group in ('body', 'armArmor'):
    assert stride['sideHipKnownContacts'][group]['crossingTrianglePairs'] == 0, group
for group in ('newGarmentToVisibleBody', 'newGarmentToArmArmor'):
    assert stride[group]['crossingTrianglePairs'] == 0, group
print('PASS protected neutral and stride BODY/arm clearance; full motion remains a separate result')
PY
```

Preserve historical profiles and receipts. Actual overlap/plate close-ups and
V12/V13 sheets are rendered evidence, not native-animation or art acceptance.
[Current evidence](assets/dark_seducer/frame_fit_v13/README.md).

## Historical V12 — Dark Seducer concept fit and head on minimal Robert — 2026-11-20

Current authoring consumer is V12: shared angular cloth cuts, broad V tabards, worked belt hardware and swept inlaid leaves on frozen V11 BODY/head/rig/upper/boots. The approved
V5 Neck/Chest0 exception still produces BODY6bf1 through the shared morph
owner. Keep the6158 parent and historical V1–V11 unchanged. Central art settings:
`tools/body_assets/dark_seducer_frame_fit_v12.json`. Always pass historical
profiles explicitly; no game installation follows from these commands.

```sh
python3 tools/test_dark_seducer_body_input.py --profile tools/body_assets/dark_seducer_frame_fit_v12.json
blender --background --factory-startup --python-exit-code 1 --python tools/blender_dark_seducer_blockout.py -- --body-json docs/assets/bodies/female_fit_v1/robert_neck_study_v1/body.json --output docs/assets/dark_seducer/frame_fit_v12 --armor-study --armor-profile tools/body_assets/dark_seducer_frame_fit_v12.json --form-poses t,a,cast,stride,sit --form-passes views,poses,details
blender --background --factory-startup --python-exit-code 1 --python tools/verify_requiem_body_scene.py -- --armor-study-dir docs/assets/dark_seducer/frame_fit_v12 --armor-profile tools/body_assets/dark_seducer_frame_fit_v12.json
blender --background --factory-startup --python-exit-code 1 --python tools/check_dark_seducer_fit.py -- --study-dir docs/assets/dark_seducer/frame_fit_v12 --profile tools/body_assets/dark_seducer_frame_fit_v12.json
blender --background --factory-startup --python-exit-code 1 --python tools/check_dark_seducer_fit.py -- --study-dir docs/assets/dark_seducer/frame_fit_v12 --profile tools/body_assets/dark_seducer_frame_fit_v12.json --pose-only
blender --background --factory-startup --python-exit-code 1 --python tools/check_dark_seducer_construction.py -- --study-dir docs/assets/dark_seducer/frame_fit_v12 --profile tools/body_assets/dark_seducer_frame_fit_v12.json --groups skirt --output docs/assets/dark_seducer/frame_fit_v12/skirt_construction_review.json
blender --background --factory-startup --python-exit-code 1 --python tools/check_dark_seducer_boot_revision.py -- --study-dir docs/assets/dark_seducer/frame_fit_v12 --profile tools/body_assets/dark_seducer_frame_fit_v12.json --change-scope skirt --before-dir docs/assets/dark_seducer/frame_fit_v11
blender --background --factory-startup --python-exit-code 1 --python tools/check_dark_seducer_material_graph.py -- --reference-scene docs/assets/dark_seducer/frame_fit_v11/armor_a_pose.blend --reference-profile tools/body_assets/dark_seducer_frame_fit_v11.json --scene docs/assets/dark_seducer/frame_fit_v12/armor_a_pose.blend --profile tools/body_assets/dark_seducer_frame_fit_v12.json --output docs/assets/dark_seducer/frame_fit_v12/material_graph_review.json
blender --background --factory-startup --python-exit-code 1 --python tools/test_dark_seducer_strict_rays.py -- --study-dir docs/assets/dark_seducer/frame_fit_v12 --profile tools/body_assets/dark_seducer_frame_fit_v12.json --output docs/assets/dark_seducer/frame_fit_v12/strict_ray_regression.json
blender --background --factory-startup --python-exit-code 1 --python tools/test_dark_seducer_hem_scope.py -- --study-dir docs/assets/dark_seducer/frame_fit_v12 --profile tools/body_assets/dark_seducer_frame_fit_v12.json --output docs/assets/dark_seducer/frame_fit_v12/hem_scope_regression.json
blender --background --factory-startup --python-exit-code 1 --python tools/test_dark_seducer_shell_offsets.py -- --scene docs/assets/dark_seducer/frame_fit_v12/armor_t_pose.blend --profile tools/body_assets/dark_seducer_frame_fit_v12.json --rejected-scene docs/assets/dark_seducer/frame_fit_v12/reproduce_checks/rejected_plate_miter.blend --rejected-profile docs/assets/dark_seducer/frame_fit_v12/reproduce_checks/rejected_plate_miter_profile.json --maximum-offset-factor 1.1 --output docs/assets/dark_seducer/frame_fit_v12/shell_offset_regression.json
python3 tools/body_review_sheets.py --armor-study-dir docs/assets/dark_seducer/frame_fit_v12
```

V12 extends the existing skirt/cloth/belt/leaf owner. Shared actual source
cut/facing rows define angular hems; broad V tabards have continuous mitered
facing columns and real inner-shell support against textile/belt surfaces.
Belt hardware and fine-grain leather have scoped materials. Swept leaves use
broader borders and branching inlay. Upper armor/boot materials remain frozen. Use actual skin sections
for the firm belt and lower convex/hanging cloth support; retain C1 contours
and grey/green palette. The original covered underwear is hidden/excluded from
fit, but no skin/thigh part is hidden and all source geometry/weights remain
pinned. Panels copy actual lining vertices, full weights and frozen explicit
triangles. Facings are genuine material faces; textile uses its own physical
UV weave. Formed leaves/trim/rivets use constant shared per-side DQ palettes.
Native equivalence is UNTESTED.

The V12 skirt frozen guard compares against V11 and allows only declared
covered-underwear visibility changes. All39 source bones, BODY/head data and
all non-skirt armor still compare exactly in five poses. Construction checks
actual material faces, complete source fields, raw AND posed triangle
correspondence, skin/belt/cloth layer ordering, attachments, rigidity and
whole posed contacts. Negative controls and thickness reproduction are in
`docs/assets/dark_seducer/frame_fit_v10/reproduce_checks/`.
Pass V12 study/profile arguments explicitly; do not overwrite historical receipts.
Material QA compares actual unchanged candidate Metal/Edge/Leather graphs
against V11, checks all used current models and rejects altered active graphs.
Unused declared materials absent from a saved scene are reported separately;
they are not claimed tested. The V12 default is activated before its final
build; that saved build pins the current renderer and explicit profile.

Only skirt coverage opts into strict float64 triangle recovery after a BVH
miss. Actual source triangles/AABB slabs and nonexpanded barycentric bounds
remain decisive; real holes remain holes. The archived integrated witness
reproduces the actual BVH miss. Directional coverage also reads the actual
lower raw boundary loop: below-cut thigh samples are out of scope, while
above-cut samples and interior holes retain coverage demands. This extends
the existing measured upper-waist policy to the actual angular hem; original
ROI values/epsilons and all fit/construction acceptance values remain fixed.

V12 disables core Solidify even-offset corner amplification. The canonical
construction checker additionally measures every front/inner vertex pair,
including boundary wall topology, in all stored poses. Central
`constructionChecks.maxPlateShellVertexOffsetFactor=1.1` is an added stricter
gate, not a change to the old checks. The durable rejected actual-core fixture
reproduces the near7-native spike missed by interior-only thickness rays;
the new regression also rejects an actual modified inner corner while keeping
wall topology intact. Opposite-face thickness rays and paired offsets measure
different properties and must be reported separately.

Do not label a real rest crossing as allowed because motion was already open.
Full stored-pose and native acceptance are separate from neutral fit and
selected lining ROI checks; preserve an overall FAIL while any enforced pose
fails. DQ rigidity in Blender is not proof of native NIF/KF parity. The composer
labels2D references and actual renders; the V12 sheet also includes waist,
hem, buckle and plate close-ups. Historical V11 remains reproducible with its pinned
profile and original receipts.

The owned-JSON morph route does not write NIF/textures or install resources.
`dark_seducer_body_input_checks.py` independently checks the declared delta
from6158: approved parts/ROI, downward Z only, unchanged UV/full weights/binds/
rest bones/provenance, common-Z monotonicity, existing seams and cap shift.
The renderer and three QA consumers use the same read-only input validator.
Its eleven regression cases mutate JSON copies only. Historical frozen inputs
retain their original mode; this is authoring provenance, not save migration.

Use `--no-render` for initial smoke and `--form-view-filter` for bounded trials.
Final receipts must read the final saved BLENDs. The six rest-geometry groups
include footwear from six directions; `--pose-only` preserves the established
stride upper-front-hip/seated posterior-pelvis source ROIs and tolerances.
These do not certify complete motion contact or all equipment clearance.

The neck checker reads actual evaluated sections/proportions and compares the
actual39-bone authoring rig and protected head translation against pinned V4.
The protected face/skull excludes the union of the declared V4/V5 own-neck
fit supports6.30/6.35; its coordinate tolerance is unchanged. Neck tangent
bounds remain20 degrees. V5's additional posterior fitting excess is measured
against an independently affine-placed unfitted CC0 source. Raw eye-height
chord includes skull shape and is advisory; historical V3 retains its original
absolute guard. Head counts/clavicle proxies are not artistic/clinical approval.

Head nod±15 and turn±30 reuse the existing bone/Head-delta owner. Inspect all
eight actual PNGs, including the collar at nod-down. The cap remains rigidly
Head-weighted; unsigned collar node distances do not certify collision-free
motion. The four hair/crown helpers in
`docs/assets/dark_seducer/frame_fit_v5/reproduce_checks/` accept the study/profile;
keep the declared short buried root cap/two strips separate from exposed hair
errors. Do not claim zero hair/skin intersections everywhere.

The head remains the separate CC0 MakeHuman/MPFB graphical-data derivative,
with V4 scale8.5 retained. Current re-cut/provenance is in
`tools/body_assets/seducer_head_v2/`; original license/source pins remain in V1.
Westly Master Headpack is a read-only style reference; its assets are neither
modified nor bundled. To reproduce the head input from supplied pinned files:

```sh
python3 tools/extract_cc0_seducer_head.py --source-dir /path/to/read-only-mpfb-source --output-dir /private/tmp/requiem-head-extraction --neck-cut-y 5.720271444177964
```

Required inputs: `base.obj`, `caucasian-female-young.target.gz`, `LICENSE.md`.
Only explicitly CC0 graphical data is consumed; no addon program logic or
runtime dependency. No full anatomy, final face/UV/baked maps, native motion,
production binding or user art acceptance follows from these authoring checks.
[Current model and exact evidence](assets/dark_seducer/frame_fit_v12/README.md).

## Minimal Robert frame trial — 2026-11-18

Current authoring direction: a small shoulder/pelvis-width trial from raw
Robert, separate from broad Body3 studies and installed native9. The existing
`requiem_body` morph owner bypasses all stages except the common frame field
when `frameOnly=true`. Art/neutral comparison/camera settings are centralized
in `tools/body_assets/robert_frame_study_v1.json`. Source files remain read-only.

```sh
python3 tools/build_requiem_frame_study.py --body "/path/to/Robert/Data Files/Meshes/bbr/de_f.nif"
python3 tools/test_requiem_frame_study.py --study-dir docs/assets/bodies/female_fit_v1/robert_frame_study_v1
niftest -q docs/assets/bodies/female_fit_v1/robert_frame_study_v1/native/meshes/Requiem/bodies/robert_frame_study_v1.nif
blender --background --factory-startup --python tools/blender_dark_seducer_blockout.py -- --body-json docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json --output docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source --form-study --form-poses t,a,raised,stride,sit --form-passes views,poses --form-view-filter form_a_front,form_a_back,form_a_profile_right,form_t_front,pose_raised_front,pose_stride_front,pose_sit_oblique_right
blender --background --factory-startup --python tools/blender_dark_seducer_blockout.py -- --body-json docs/assets/bodies/female_fit_v1/robert_frame_study_v1/body.json --output docs/assets/bodies/female_fit_v1/robert_frame_study_v1/candidate --form-study --form-poses t,a,raised,stride,sit --form-passes views,poses --form-view-filter form_a_front,form_a_back,form_a_profile_right,form_t_front,pose_raised_front,pose_stride_front,pose_sit_oblique_right
blender --background --factory-startup --python tools/verify_requiem_body_scene.py -- --frame-study-dir docs/assets/bodies/female_fit_v1/robert_frame_study_v1
python3 tools/body_review_sheets.py --frame-study-dir docs/assets/bodies/female_fit_v1/robert_frame_study_v1
```

Python requires NumPy/Pillow; Blender4.5 LTS supplies its own Python. The two
inputs retain original source underwear and use identical neutral materials,
fixed per-pose cameras and actual weighted bones. Neither old shape-key normal
deformation nor new linen/materials participate. Pair composition rejects
different cameras/scales; saved-scene readback checks both actual inputs.
Keep all output under the separate study directory. Do not install its NIF
over optional Visuals without the intended later game-view step.

## Dark Seducer Б4 offline blockout — 2026-11-18

Current selected build3/shared-body workflow is below; the archived original-body
blockout remains a separate historical reference.

```sh
python3 tools/requiem_body.py --body "/path/to/Robert/Data Files/Meshes/bbr/de_f.nif" --output docs/assets/bodies/female_fit_v1 --native-root optional/requiem_visuals
python3 tools/test_requiem_body.py --source "/path/to/Robert/Data Files/Meshes/bbr/de_f.nif" --niftest /path/to/niftest
blender --background --factory-startup --python tools/blender_dark_seducer_blockout.py -- --body-json docs/assets/bodies/female_fit_v1/body.json --output docs/assets/bodies/female_fit_v1/review --body-only --pose together --stem female_fit_v1
blender --background --factory-startup --python tools/verify_requiem_body_scene.py -- --body-dir docs/assets/bodies/female_fit_v1
python3 -m py_compile tools/requiem_body.py tools/build_dark_seducer_blockout.py tools/blender_dark_seducer_blockout.py tools/test_requiem_body.py tools/verify_requiem_body_scene.py
```

Current game preview: frozen form7 plus surface8, native revision9. Do not run
the historical `requiem_body.py` morph command above over this delivered model.
The dedicated delivery CLI extends the same native writer and reads reviewed
JSON/maps without rebuilding them. NumPy/Pillow are required.

```sh
python3 tools/build_requiem_surface_native.py --source-nif "/path/to/Robert/Data Files/Meshes/bbr/de_f.nif" --output optional/requiem_visuals
python3 tools/test_requiem_surface_native.py --model optional/requiem_visuals/meshes/Requiem/bodies/female_fit_v1.nif --manifest optional/requiem_visuals/metadata/female_fit_v1.json
niftest -q optional/requiem_visuals/meshes/Requiem/bodies/female_fit_v1.nif
python3 tools/build_requiem_visuals_test.py --master "/path/to/Morrowind.esm"
python3 tools/test_requiem_visuals_test.py --master "/path/to/Morrowind.esm"
```

Delivery settings/hash pins: `tools/body_assets/body3_native_v1.json`. The
writer keeps all bone influences and exact source bind bytes, updates both
NiSkinData and NiSkinInstance, and retains17 native shape names. Ten owned
cloth pieces concatenate into two native BODY slots with recorded ranges;
15 skin meshes retain exact topology/UVs. OpenMW expects top-origin texture
pixels; derived PNGs flip vertically, retaining exact authoring UVs. The current
native preview uses basecolor, not Blender PBR material conversion.

For isolated OpenMW review, use `tools/review_requiem_body.py` with the existing
master/source/engine arguments plus `--native-data-root optional/requiem_visuals`
and `--test-race-addon optional/requiem_visuals/Requiem_Visuals_Test_RU.omwaddon`.
It copies only owned resources into a private fixture; its source comparison
and floor retain separate flat materials. Full-restart the ordinary game after
updating the component. The existing unplaced NPC is `req_visual_fit_npc`.

Surface study8 authoring (frozen form7; own linen wraps and material maps).
The Python authoring environment needs NumPy/Pillow; rendering and saved-scene
readback use Blender4.5 LTS and its bundled Python.

```sh
python3 tools/body_study_wraps.py
python3 tools/review_requiem_linen_wraps.py
python3 tools/body_skin_texture_audit.py --profile tools/body_assets/body3_surface_v1.json
python3 tools/body_skin_texture_audit.py --profile tools/body_assets/body3_surface_v1.json --readback-only
blender --background --factory-startup --python tools/blender_dark_seducer_blockout.py -- --body-json docs/assets/bodies/female_fit_v1/form_study_v7/body.json --output docs/assets/bodies/female_fit_v1/surface_study_v8/review --surface-study --surface-viewer-output docs/assets/bodies/female_fit_v1/surface_study_v8/surface_full_body_view.blend --form-poses t,a,down,raised,closefeet,stride,sit,squat
blender --background --factory-startup --python tools/verify_requiem_body_scene.py -- --surface-study-dir docs/assets/bodies/female_fit_v1/surface_study_v8
python3 tools/body_review_sheets.py --surface-study-dir docs/assets/bodies/female_fit_v1/surface_study_v8
```

The existing renderer's `--surface-study` uses actual separate garment meshes
on the unchanged body7 skeleton. Numerical art values live in
`body3_linen_wraps_v1.json` and `body3_surface_v1.json`; no gameplay values are
introduced. The garment builder writes its static geometry/UV/transfer receipt.
Read-only pose diagnostics use actual matrices from the existing authoring rig;
sampled joint/union diagnostics do not prove complete visible clearance.
Check interpolated triangle interiors and edges as well as mesh vertices;
zero contained vertices can coexist with visible penetration between them.
Open source BODY parts are not closed volumes: do not accept a signed-winding
inside predicate for them without verifying its actual visible-surface result.
For a dark cloth artifact, use temporary object-ID, geometric-normal and
shadow-isolation passes to identify the actual first-visible mesh/face. A view
under the short hem can show inner cloth rather than bare skin. Check the order
of overlapping layers under deformation; independent bone-weight fits can
cross even when each layer is outside skin. Final cloth shadows stay enabled;
the saved-scene verifier rejects the temporary no-shadow diagnostic state.
Inspect rendered standing, stride, seated and squat front/profile/back/oblique
views. A view beneath an open short hem is distinct from skin intersecting a
cloth triangle. The internal linen strip retains pelvic coverage.
The production binding is analytic and shared by overlapping cloth layers;
there is no per-vertex pose projection. Chest sides follow local skin influence
while its front/back centers stay on the thorax. Keep underarm T/A/raised
closeups and the higher Sit context views in the 82-view review; the feet camera
must be below the torso so it does not photograph the head instead of the toes.

The texture tool audits the unchanged source UV atlas, bakes own body-space
material tiles into it, and reads actual PNG seam/nail samples back. It never
loads third-party skin textures. Footprint-aware mip sampling avoids pore
aliasing at differing UV densities. The full renderer requires and reloads
all configured maps, packs them into each saved BLEND, and opens in material
preview. `--surface-clay-trial` is an explicit fit diagnostic, never a final
textured-model substitute. Saved-scene verification checks actual active
shader links/packed-image hashes, UVs, weights and existing skeleton, with no
body reshaping or pose-only cloth geometry correction. Native delivery uses
the frozen inputs through the explicit revision9 command above; it does not
rebuild or modify this authoring study.

Complete form study7 (same builder and joint owner; head deferred, no native output):

```sh
python3 tools/build_requiem_ribcage_study.py --source "/path/to/Robert/Data Files/Meshes/bbr/de_f.nif" --profile tools/body_assets/female_fit_form_study_v7.json --output docs/assets/bodies/female_fit_v1/form_study_v7
python3 tools/test_requiem_form_study.py --before docs/assets/bodies/female_fit_v1/pelvis_study_v6/body.json --after docs/assets/bodies/female_fit_v1/form_study_v7/body.json --report docs/assets/bodies/female_fit_v1/form_study_v7/form_review.json
python3 tools/test_requiem_elbow_visibility.py --report docs/assets/bodies/female_fit_v1/form_study_v7/elbow_visibility_review.json
blender --background --factory-startup --python tools/blender_dark_seducer_blockout.py -- --body-json docs/assets/bodies/female_fit_v1/form_study_v7/body.json --output docs/assets/bodies/female_fit_v1/form_study_v7/full_body --anatomy-study
blender --background --factory-startup --python tools/blender_dark_seducer_blockout.py -- --body-json docs/assets/bodies/female_fit_v1/form_study_v7/body.json --output docs/assets/bodies/female_fit_v1/form_study_v7/form_review --form-study --form-poses t,a,down,raised,closefeet,stride,sit,squat
blender --background --factory-startup --python tools/blender_dark_seducer_blockout.py -- --body-json docs/assets/bodies/female_fit_v1/form_study_v7/body.json --output docs/assets/bodies/female_fit_v1/form_study_v7/deep_elbow_review --form-study --form-poses deep_elbow --form-passes details --form-view-filter detail_deep_elbow_front,detail_deep_elbow_oblique
blender --background --factory-startup --python tools/verify_requiem_body_scene.py -- --direct-study-dir docs/assets/bodies/female_fit_v1/form_study_v7
blender --background --factory-startup --python tools/blender_body_concept_projection.py -- --scenes docs/assets/bodies/female_fit_v1/form_study_v7/full_body --body-json docs/assets/bodies/female_fit_v1/form_study_v7/body.json --output docs/assets/bodies/female_fit_v1/form_study_v7/concept_comparison/model_projections.json
python3 tools/body_review_sheets.py --form-study-dir docs/assets/bodies/female_fit_v1/form_study_v7
python3 tools/body_review_sheets.py --concept-overlay-only --concept-overlay-dir docs/assets/bodies/female_fit_v1/form_study_v7/concept_comparison
```

`breastFit` adds bounded anterior volumes and blends actual target-triangle
normals on the affected Chest0 skin. `kneeFit` changes anterior X only;
`legJointFit` repairs deep knee binding without changing its rest shape.
Independent stage diagnostics use the same profile with repeatable
`--disable-stage kneeFit --disable-stage legJointFit` (pre-knee field) and
`--disable-stage legJointFit` (pre-knee weights). Run
`test_requiem_knee_fit.py` with the latter as `--after`, the former as
`--field-baseline`, and frozen study6 as `--before`. Run
`test_requiem_knee_joint_fit.py` with matching pre-weight and final bodies.
Retain all other enabled stages so diagnostic differences belong to the
tested stage alone. Elbow review keeps source Forearm/Wrist/Hand weights;
the owned shoulder-spread fade ends near the elbow instead of the wrist.
Use `test_requiem_elbow_visibility.py` for the source-weight/section contract
and actual posed exterior visibility, not an all-triangle no-fold constraint.

The pose renderer uses actual hierarchy/LBS and native Forearm hinge axes,
independently confirmed by read-only vanilla KF quaternion tracks. The previous
world-X elbow bend is not a valid substitute. Independent distance-based
coincident-lane checks protect UV-split joints missed by decimal rounding.
Source elbow skin overlaps and compresses in the inner fold. Seven interior
barycentric samples per rest-relative negative triangle check that actual
outward-facing skin covers those points in65/90/110-degree probes. This is a
bounded visibility check, not a global manifold/contact proof; do not pull
hidden skin outward merely to make every internal triangle pass an area gate.
Source frames/binds and hand/foot attachments remain fixed. Native owned-weight
export is not implemented: the old native copier must continue to refuse this
study. Drawings use unchanged uniform registration, with no per-region warps;
scene readback and image receipts must identify the same final body hash.

Pelvic study6 (same builder/profileFit/renderer; no native output):

```sh
python3 tools/build_requiem_ribcage_study.py --source "/path/to/Robert/Data Files/Meshes/bbr/de_f.nif" --profile tools/body_assets/female_fit_pelvis_study_v6.json --output docs/assets/bodies/female_fit_v1/pelvis_study_v6
python3 tools/test_requiem_pelvis_study.py --before docs/assets/bodies/female_fit_v1/profile_study_v5/body.json --after docs/assets/bodies/female_fit_v1/pelvis_study_v6/body.json --report docs/assets/bodies/female_fit_v1/pelvis_study_v6/pelvic_section_review.json
python3 tools/check_requiem_shoulder_surface.py --before docs/assets/bodies/female_fit_v1/profile_study_v5/body.json --after docs/assets/bodies/female_fit_v1/pelvis_study_v6/body.json --profile tools/body_assets/female_fit_pelvis_study_v6.json --output docs/assets/bodies/female_fit_v1/pelvis_study_v6/pose_surface_review.json
blender --background --factory-startup --python tools/blender_dark_seducer_blockout.py -- --body-json docs/assets/bodies/female_fit_v1/pelvis_study_v6/body.json --output docs/assets/bodies/female_fit_v1/pelvis_study_v6/full_body --anatomy-study
blender --background --factory-startup --python tools/blender_body_concept_projection.py -- --scenes docs/assets/bodies/female_fit_v1/pelvis_study_v6/full_body --body-json docs/assets/bodies/female_fit_v1/pelvis_study_v6/body.json --output docs/assets/bodies/female_fit_v1/pelvis_study_v6/concept_comparison/model_projections.json
python3 tools/body_review_sheets.py --concept-overlay-only --concept-overlay-dir docs/assets/bodies/female_fit_v1/pelvis_study_v6/concept_comparison
```

The optional monotone `interiorRadiusFade` protects anterior inner points;
`interiorProtectionSideFade` bypasses the posterior skin smoothly. Both exterior
pelvic poles retain the centered gain. Use actual section, local posterior-ray/
normal and local pose-area checks, not just extrema or a global minimum.
Seven suites retain inherited
facing issues in the report and compare every affected face without exclusions.
Retain study5's drawing registration unchanged in the new concept_comparison
directory; do not fit new contours by image warping. Rebuild projections/
comparisons/viewer receipts from the final body hash.

Profile study5 (same builder/renderer; breast construction deferred):

```sh
python3 tools/build_requiem_ribcage_study.py --source "/path/to/Robert/Data Files/Meshes/bbr/de_f.nif" --profile tools/body_assets/female_fit_profile_study_v5.json --output docs/assets/bodies/female_fit_v1/profile_study_v5
python3 tools/test_requiem_profile_study.py --before docs/assets/bodies/female_fit_v1/proportion_study_v4/body.json --after docs/assets/bodies/female_fit_v1/profile_study_v5/body.json
python3 tools/check_requiem_profile_reference.py --before docs/assets/bodies/female_fit_v1/proportion_study_v4/body.json --after docs/assets/bodies/female_fit_v1/profile_study_v5/body.json --output docs/assets/bodies/female_fit_v1/profile_study_v5/reference_profile_audit.json
python3 tools/check_requiem_shoulder_surface.py --before docs/assets/bodies/female_fit_v1/proportion_study_v4/body.json --after docs/assets/bodies/female_fit_v1/profile_study_v5/body.json --profile tools/body_assets/female_fit_profile_study_v5.json --output docs/assets/bodies/female_fit_v1/profile_study_v5/pose_surface_review.json
blender --background --factory-startup --python tools/blender_dark_seducer_blockout.py -- --body-json docs/assets/bodies/female_fit_v1/profile_study_v5/body.json --output docs/assets/bodies/female_fit_v1/profile_study_v5/full_body --anatomy-study
python3 tools/body_review_sheets.py --concept-overlay-only --concept-overlay-dir docs/assets/bodies/female_fit_v1/profile_study_v5/concept_comparison
```

The optional `profileFit` reuses `fit_proportions` with the common sagittal
coordinate callback after waist refinement. Only centered Y depth changes;
front X width and rest Z/rig/weights remain exact. Independent tests also probe
actual leg LBS (hip15°, knee−45° and combined), not only arm positions. The
read-only reference audit records explicit bare-skin bands and cloth/arm
exclusions; a screen-registration offset is never applied to the mesh. Use
`body_concept_overlay.profile_registration_diagnostic` for the three-placement
plot. All visual evidence must be rebuilt after changing the art gain profile.

Proportion study4 (same builder/renderer; source skeleton and arm span retained):

```sh
python3 tools/build_requiem_ribcage_study.py --source "/path/to/Robert/Data Files/Meshes/bbr/de_f.nif" --profile tools/body_assets/female_fit_proportion_study_v4.json --output docs/assets/bodies/female_fit_v1/proportion_study_v4
python3 tools/test_requiem_proportion_study.py --before docs/assets/bodies/female_fit_v1/shoulder_study_v3/body.json --after docs/assets/bodies/female_fit_v1/proportion_study_v4/body.json
python3 tools/check_requiem_shoulder_surface.py --before docs/assets/bodies/female_fit_v1/shoulder_study_v3/body.json --after docs/assets/bodies/female_fit_v1/proportion_study_v4/body.json --profile tools/body_assets/female_fit_proportion_study_v4.json --output docs/assets/bodies/female_fit_v1/proportion_study_v4/pose_surface_review.json
blender --background --factory-startup --python tools/blender_dark_seducer_blockout.py -- --body-json docs/assets/bodies/female_fit_v1/proportion_study_v4/body.json --output docs/assets/bodies/female_fit_v1/proportion_study_v4/full_body --anatomy-study
python3 tools/body_review_sheets.py --concept-overlay-only --concept-overlay-dir docs/assets/bodies/female_fit_v1/proportion_study_v4/concept_comparison
```

`proportionFit` is optional and runs after existing reconstruction/joint checks;
old surface metrics retain their explicit pre-field scope. The final bounded
field has its own Jacobian, facing, exact untouched-region/weight/rig/UV tests
and normal transport. Only X changes. Do not use the quantized five-row minimum
as a unique anatomical waist-height landmark on a broad near-flat section.
Projection/registration reuse the preceding audit setup; no per-part warp.
No source rest-rig alteration or new native NIF follows this authoring stage.

Shoulder study3 (same builder; owns derived root weights, JSON/BLEND only):

```sh
python3 tools/build_requiem_ribcage_study.py --source "/path/to/Robert/Data Files/Meshes/bbr/de_f.nif" --profile tools/body_assets/female_fit_shoulder_study_v3.json --output docs/assets/bodies/female_fit_v1/shoulder_study_v3
python3 tools/test_requiem_shoulder_study.py --before docs/assets/bodies/female_fit_v1/anatomy_study_v2/body.json --after docs/assets/bodies/female_fit_v1/shoulder_study_v3/body.json
python3 tools/check_requiem_shoulder_surface.py --before docs/assets/bodies/female_fit_v1/anatomy_study_v2/body.json --after docs/assets/bodies/female_fit_v1/shoulder_study_v3/body.json --profile tools/body_assets/female_fit_shoulder_study_v3.json --output docs/assets/bodies/female_fit_v1/shoulder_study_v3/pose_surface_review.json
blender --background --factory-startup --python tools/blender_dark_seducer_blockout.py -- --body-json docs/assets/bodies/female_fit_v1/shoulder_study_v3/body.json --output docs/assets/bodies/female_fit_v1/shoulder_study_v3/after --shoulder-study --shoulder-poses t,mid,a,raised
blender --background --factory-startup --python tools/blender_dark_seducer_blockout.py -- --body-json docs/assets/bodies/female_fit_v1/shoulder_study_v3/body.json --output docs/assets/bodies/female_fit_v1/shoulder_study_v3/full_body --anatomy-study
python3 tools/shoulder_review_sheets.py --before docs/assets/bodies/female_fit_v1/shoulder_study_v3/before --after docs/assets/bodies/female_fit_v1/shoulder_study_v3/after --output docs/assets/bodies/female_fit_v1/shoulder_study_v3
```

Baseline closeups use study2 JSON with the identical shoulder command/pose list;
`--diagnostic-parts` is available for color-only ID passes with actual culling.
`fit_shoulder_joints` runs after the common surface/normal steps. It verifies
source/topology fingerprints, identifies internal closed fans through welded
edge components, fits outer geometry then bounded source-rigid-aware weights.
Original weights are retained per affected row in `sourceWeights`; only owned
study data changes. The native copier MUST reject such rows while its weight
writer is unimplemented. Passing original-body `niftest` does not validate the
new skinning or imply an exported study3 NIF exists. Re-run source-body14 and
prior study2 three suites when changing this shared export guard/builder.

Surface checker scope: all chosen outer triangles, strict non-coplanar segment/
triangle hits only, shared-node pairs and identified internal fans excluded.
No faces are removed; contacts/coplanar overlaps/global manifoldness are not
certified. Independent pose tests use actual stored source pivots, preserve
shared points, protect rigid/distant weights and check lowered-arm compression.

Whole-body study2 (same builder, no native output):

```sh
python3 tools/build_requiem_ribcage_study.py --source "/path/to/Robert/Data Files/Meshes/bbr/de_f.nif" --profile tools/body_assets/female_fit_anatomy_study_v2.json --output docs/assets/bodies/female_fit_v1/anatomy_study_v2
python3 tools/test_requiem_anatomy_study.py --source "/path/to/Robert/Data Files/Meshes/bbr/de_f.nif"
blender --background --factory-startup --python tools/blender_dark_seducer_blockout.py -- --body-json docs/assets/bodies/female_fit_v1/ribcage_study/body.json --output docs/assets/bodies/female_fit_v1/anatomy_study_v2/before --anatomy-study
blender --background --factory-startup --python tools/blender_dark_seducer_blockout.py -- --body-json docs/assets/bodies/female_fit_v1/anatomy_study_v2/body.json --output docs/assets/bodies/female_fit_v1/anatomy_study_v2/after --anatomy-study
python3 tools/anatomy_review_sheets.py --before docs/assets/bodies/female_fit_v1/anatomy_study_v2/before --after docs/assets/bodies/female_fit_v1/anatomy_study_v2/after --output docs/assets/bodies/female_fit_v1/anatomy_study_v2
```

Use NumPy from the configured Python environment as below. `wholeBody` applies
shared coordinate helpers to every BODY part before the regional surface
projections, transporting normals through the sampled field Jacobian. The
posterior surface has its own X/Z chart/overlap/normal checks and no invertible
volume claim. Its fixed exterior-envelope provenance comes from the versioned
first_pass_reference body/config. Final numeric art settings live only in the
central study2 profile, with no gameplay values. Source/body-study1 stays intact.

`--anatomy-study` uses direct target rest meshes. For A-pose it temporarily adds
weighted armature deformation; without that, posing the reference rig would
not move direct meshes. Reports assert actual hand descent and exact rest
restoration after modifier removal. T-profile alone hides the nearest arm to
expose the torso; both variants use identical visibility. The saved convenient
viewer is T-pose with helper overlays hidden. Source joint wedges/cap/weight
fit remain known limits; static checks do not certify final anatomy or native
animation. No NIF is generated in this study route.

Ribcage reset study (2026-11-18; supersedes old-breast fairing as the working
direction, with no native installation):

```sh
python3 tools/build_requiem_ribcage_study.py --source "/path/to/Robert/Data Files/Meshes/bbr/de_f.nif" --output docs/assets/bodies/female_fit_v1/ribcage_study
blender --background --factory-startup --python tools/blender_dark_seducer_blockout.py -- --body-json docs/assets/bodies/female_fit_v1/ribcage_study/body.json --output docs/assets/bodies/female_fit_v1/ribcage_study --ribcage-study
python3 tools/body_review_sheets.py --ribcage-study-only
```

The separate central `female_fit_ribcage_study_v1.json` config disables the old
chest contour/RBF before reconstructing prescribed anterior elliptic sections.
The study builder reuses the common non-chest morph, preserves UV/weights/rig,
checks chart orientation/overlaps/seams/symmetry and recomputes affected surface
normals. It rejects delivered/resource output paths and writes no native NIF.
An invertible 3D Jacobian is deliberately not claimed for surface projection.
`--ribcage-study` renders target vertices/normals directly, without Basis shape
keys or armature deformation, in four ortho clay views. Upper underwear is
hidden; only the nearest arm is hidden in profile, exposing its source closure
cap. The report names per-part normal-readback exceptions. This does not test
the older production shape-key normals or native animation. Do not conflate
revision8 parser/pose checks with acceptance of its rejected breast shape.

Python needs NumPy/Pillow. Source is hash-guarded/read-only; outputs are owned.
The shared profile is `tools/body_assets/female_fit_v1.json`; palette-only armor
edits use `tools/body_assets/dark_seducer_b4_palette.json` and separate skirt
cloth/leather materials. Both are authoring constants, not balance. The native
body retains UV/topology/weights/bind transforms and uses own flat preview DDSs;
no `bbr` references remain. Copy the shared notice when moving standalone native
assets; the optional README/notice are authored source, not generated by the tool.

Tests cover14 source/morph/native asset cases plus `niftest`; Blender verifies
the current body/source/Fit/UV/weights, native sidedness and static GLB/bounds.
The earlier Б4 consumer is STALE after body revision2; omit `--seducer-dir`
until it is deliberately refitted. Revision3 adds joint-spanning knee/calf
volume and an elbow bridge; regenerate both comparison sheets and native
evidence for the new NIF hash. The previous native receipts are kept under
`native_review_revision2`/`native_review_revision3`/`native_review_revision4`/`native_review_revision5`/`native_review_revision6`/`native_review_revision7`, not relabelled as current.
Revision4 adds compact anterior/posterior geometric landmarks through `anatomy`,
with `anatomyProtection` for the fixed neck. Width/height is unchanged. The body
builder renders seven anatomical `detail_*.png` views plus neutral clay chest
front/oblique/profile studies.
Revision5 `upperTransition` refines lower neck/trapezius/deltoid geometry;
only the upper head ring, not the entire Neck part, stays locked. A new check
also verifies coincident Chest/Neck points. The sheet helper compares revision4
and current shoulder renders with identical cameras/light. Revision6 adds
`upperTransition.frontArmFold` and anterior `chestContour`; the torso sheet
compares actual revision5/current front and profile views. New checks cover
coincident Chest/UpperArm seams and lowered/less-projected chest geometry.
Revision7 `surfaceNormals` angle-weights geometry normals in the shoulder
region, joins only compatible coincident shading lanes, preserves complete-link
hard splits and leaves coordinates unchanged in that revision. Its historical
`revision7_reference/surface_review.json` verifies normal-only byte changes;
later coordinate changes require new native evidence.
Revision8 fully reverts the rejected sin² root lift. `chestRounding` reads the
hash-guarded `tools/body_assets/female_fit_chest_rounding_v1.json` guide, derived
from archived revision7 Chest0. The compact mirrored field is applied after the
revision7 chest base to skin/underwear together; normals use the full Jacobian.
Do not repeatedly fair the current output mesh. Guide/profile values are art
parameters, not gameplay balance. Refresh the profile guide SHA when changing
the guide, then rebuild NIF/BLEND/GLB and native review. Tests include local
curvature/volume/root locks. Jacobian minima are sampled native/surface-band
measurements, not a global guarantee or proof of every animation.
Offline review uses native one-sided skin,
Cycles backface transparency with64 bounces and no body shadow rays, matching
the no-shadow native fixture. Remove the old horizontal source-height Z-band:
it crossed the lower pole and falsely suggested a flat cut. Current overview
renders show the existing native underwear with owned flat materials. The
`detail_chest_clay_front/oblique/profile.png` studies temporarily hide upper
underwear and use continuous matte clay, then restore visibility/materials.
Source UVs and underwear cut remain intact; both layers follow the body field.
These views establish neither final shape acceptance nor PBR quality.

Opt-in native body fixture (no normal manifest/profile/dependency edits):

```sh
python3 tools/review_requiem_body.py --body "/path/to/Robert/Data Files/Meshes/bbr/de_f.nif" --robert-addon "/path/to/Robert/Data Files/Robert's Bodies.ESP" --master "/path/to/Data Files/Morrowind.esm" --engine /Applications/OpenMW.app/Contents/MacOS/openmw --output /private/tmp/requiem-body-study --mac-review-app
"/private/tmp/requiem-body-study/Requiem Body Study.app/Contents/MacOS/requiem-body-study" --config /private/tmp/requiem-body-study --user-data /private/tmp/requiem-body-study/user --skip-menu --new-game --no-grab --no-sound --start "Requiem Body Study"
python3 tools/body_review_sheets.py
python3 tools/check_project.py --syntax tools/body_study_global.lua tools/body_study_actor.lua tools/body_study_player.lua
```

The optional private macOS bundle has its own UI identity and an identical
engine binary, linked read-only libraries/resources. Rebuilding atomically
replaces that private executable to avoid stale macOS signature pages. Use
window mode2 (windowed), and select **Requiem Body Study**, not the user's shared
OpenMW application. F12 saves under the private user-data directory. Other
platforms run the supplied engine directly without `--mac-review-app`.
`data/body_review.txt` is polled: `front idle 0.0`, `back idle 0.0`,
`fitside idle 0.0`, `fitfront walkforward 0.25`, `fitfront runforward 0.35`,
`fitside sneakforward 0.25`; anatomical close-ups are `fitknee_front idle 0.0`,
`fitknee_side idle 0.0`, `fitcalf_back idle 0.0`; collar views use
`fitshoulder_front idle 0.0`, `fitshoulder_back idle 0.0` and `fitshoulder_side idle 0.0`.
`fitshoulder_front spellcast_self 0.55` holds the native Self-cast interval;
the alias retains `self start`/`self stop` during both playback and freeze.
Optional speed1 enables bounded2s live playback,
then freeze/recenter. Fit cameras follow the actor's actual position. Cancel
the live loop before installing the speed0 pose; replay alone can leave root
motion active. Inspect the frozen result and `BODY_STUDY_FROZEN_POSITION`, not
only `BODY_STUDY_LIVE_END`. Sending events only to the explicitly enabled actors
avoids the deferred-enabled-state race. Stop only this test process.
[Captures and limits](assets/bodies/female_fit_v1/native_review/README.md).
[Current status](DESIGN/CHARACTER_VISUALS.md).

### Optional playable body-test addon

```sh
python3 tools/build_requiem_visuals_test.py --master "/path/to/Data Files/Morrowind.esm"
python3 tools/test_requiem_visuals_test.py --master "/path/to/Data Files/Morrowind.esm"
python3 tools/check_project.py --test tools/test_race_presentation.lua
python3 -m py_compile tools/build_requiem_visuals_test.py tools/test_requiem_visuals_test.py tools/review_requiem_body.py
```

Rebuild after the shared body when refreshing the test receipt. Outputs are
RU/EN new-record-only native addons in `optional/requiem_visuals`; enable only
one, with that data root. No core/omwscripts registration or Robert ESP needed.
For native inspection append `--test-race-addon optional/requiem_visuals/Requiem_Visuals_Test_RU.omwaddon`
to the existing review command. It uses the delivered race/BODY registration,
cloning only the NPC ID for the fixture. New-game race selection or bare
`PlaceAtPC "req_visual_fit_npc" 1 120 0` provides ordinary-game inspection.
[Setup](../optional/requiem_visuals/README.md), [evidence](assets/bodies/female_fit_v1/test_race_review/README.md).

### Archived initial-body workflow

Requires Python/NumPy, Blender4.5 LTS and the read-only Robert0.3 female body.
Neither helper installs content, writes to dependencies nor exports a native
game skeleton/NIF. Geometry and placeholder material constants are authoring
parameters, not gameplay balance. Use the existing NIF surface/Reader helpers:

```sh
python3 tools/build_dark_seducer_blockout.py --body "/path/to/Robert/Data Files/Meshes/bbr/de_f.nif" --output /private/tmp/robert-female.json
blender --background --factory-startup --python tools/blender_dark_seducer_blockout.py -- --body-json /private/tmp/robert-female.json --output /private/tmp/seducer-review
python3 -m py_compile tools/build_dark_seducer_blockout.py tools/blender_dark_seducer_blockout.py
```

`--body-only` renders an unarmored diagnostic; `--no-render` skips PNG output.
Do not mistake overlapping source BODY-part seams in diagnostic assembly for
an in-game defect. `.blend` preserves exact source geometry/UVs/normals/weights;
its authoring rig is not a production game rig. `.glb` freezes the visible
A-pose for static review and omits one native reversed duplicate pelvis face.
The builder checks finite geometry, zero-area triangles and rest-pose skirt/
shin/wrist bounds. Inspect all four views; full collision/motion clearance and
OpenMW acceptance remain separate. [Current bounded verification](assets/dark_seducer/blockout_v1/verification.json).

## Netch native scale and close contact — 2026-11-17

Rebuild all three addons for the six selected CREA scales; no new registration.
Keep native Fight/Flee/scripts/stats byte-identical. Flight profiles without a
`behavior` continue through the existing native-only observer/contact path.

```sh
python3 tools/build_creature_balance.py
python3 tools/build_creature_balance.py --check
python3 tools/test_creature_balance.py
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/creature_attack_profiles.lua scripts/Requiem/predator_attacks.lua scripts/Requiem/stealth_observer.lua tools/test_small_animal_attacks.lua tools/test_creature_bite_gate.lua --test tools/test_small_animal_attacks.lua tools/test_creature_bite_gate.lua tools/test_creature_attack_contact.lua tools/test_cliff_racer_attacks.lua tools/test_predator_attacks.lua tools/test_property_watch_flight.lua tools/test_animal_combat.lua tools/test_small_animal_observer.lua tools/test_small_animal_movement_tempo.lua tools/test_animal_poison.lua tools/test_actor_traits.lua tools/test_fork_challenge.lua
```

Native testing must distinguish reference `self.scale` from CREA XSCL, body-root
separation from tentacle-ray reach, and suppressed native callbacks from
`owned=true` hits. Inspect all three native groups, preserve physical obstructions
before the forward anchor, and restart for code/native record changes.
[Receipt and pending acceptance](data/animal_balance/20261117_netch_close.json).

## Kwama independent attack phases — 2026-11-17

Lua-only extension of `animal_combat`/`nativeCadence`; no registration or addon
change. All balance values, including the unmarked strike boundary, live in the
existing species packages. Keep the actual Hit receiver as contact authority.

```sh
python3 tools/check_project.py --syntax scripts/Requiem/animal_combat.lua scripts/Requiem/balance_config.lua tools/test_animal_combat.lua tools/test_creature_bite_gate.lua tools/test_cliff_racer_attacks.lua --test tools/test_animal_combat.lua tools/test_actor_traits.lua tools/test_small_animal_attacks.lua tools/test_creature_attack_contact.lua tools/test_creature_bite_gate.lua tools/test_small_animal_movement_tempo.lua tools/test_predator_attacks.lua tools/test_cliff_racer_attacks.lua tools/test_small_animal_behavior.lua tools/test_small_animal_observer.lua tools/test_animal_poison.lua
```

Native verification samples actual START/Hit/STOP and speed changes for all7
fighters. Ignore neighboring shared-key notifications when their group is not
playing; worker attack1/3 share clip keys. Count only `owned=true` contacts, not
native suppressed-hit callbacks. Start a fixture after initial placement settles.
[Receipt and acceptance limits](data/animal_balance/20261117_kwama_phases.json).

## NPC Hit-time contact / discrete cost checks — 2026-11-16

```sh
python3 tools/check_project.py --syntax scripts/Requiem/npc_melee_attack.lua scripts/Requiem/ranged_handling.lua scripts/Requiem/charge_contact_assist.lua scripts/Requiem/charge_contact_fallback.lua scripts/Requiem/combat_stamina.lua scripts/Requiem/combat_accuracy.lua scripts/Requiem/bow_enchantments.lua scripts/Requiem/bow_enchantments_actor.lua scripts/Requiem/balance_config.lua --test tools/test_npc_melee_contact.lua tools/test_owned_melee_contact.lua tools/test_owned_melee_native_gate.lua tools/test_owned_melee_shield_retaliation.lua tools/test_power_stamina_gate.lua tools/test_npc_melee_tempo.lua tools/test_physical_slow.lua tools/test_actor_metadata_loading.lua tools/test_ranged_handling_tempo.lua tools/test_sanguine_bow_handling.lua tools/test_small_animal_movement_tempo.lua tools/test_owned_melee_payload_content.lua tools/test_weapon_poison.lua tools/test_creature_attack_contact.lua tools/test_owned_melee_enchant_transaction.lua tools/test_bow_enchantments.lua tools/test_offhand_thrown_combat.lua --registrations
```

The new integrated model loads the real NPC animation, cost and contact owners;
exercise native Play-before-Ended and full-Ended-before-Play, native zero-clamping,
logical vs native weight, all modes/directions, old controls timer exclusion,
exact price admission, source change/interruption, low creatures and FP victims,
late geometry and monotonic current-save identity. The older phase-only suite
explicitly disables the contact extension to isolate its original native route.
[Native evidence and remaining checks](data/npc_parity/20261116_contact.json).
Do not count failed native prefilter notifications as gameplay contacts or
infer isolated stamina cost from samples that also contain movement/regen.

## NPC weapon phase checks — 2026-11-16

Use the existing ranged_handling hook, no new script registration/addon build.
The shared profile helper must retain player phase scaling. New tests model
actual native options/text keys; in-game duration/animation checks are separate.

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/melee_handling_rules.lua scripts/Requiem/attack_tempo.lua scripts/Requiem/ranged_handling.lua tools/test_npc_melee_tempo.lua --test tools/test_npc_melee_tempo.lua tools/test_melee_handling_tempo.lua tools/test_physical_slow.lua tools/test_ranged_handling_tempo.lua tools/test_power_stamina_gate.lua tools/test_running_power_burst.lua tools/test_sanguine_bow_handling.lua tools/test_sanguine_combat_bonuses.lua tools/test_small_animal_movement_tempo.lua tools/test_creature_behavior.lua tools/test_predator_attacks.lua tools/test_actor_metadata_loading.lua
```

Test all19 managed subtypes,9 family fallbacks, Chop/Slash/Thrust, native partial
offsets, three Follow sizes, independent phase controls, disabled/missing-key
fallback, typed/general haste/slow and unaffected player/ranged/creature paths.
Record native Hit and Follow timing separately from windup/AI cooldown.
See [receipt](data/npc_parity/20261116_tempo.json) and
[wider-suite exceptions](KNOWN_ISSUES.md#npc-weapon-tempo-and-mechanic-parity--2026-11-16).

## Kwama behaviour checks — 2026-11-16

Use the exact4 Worker/3 Warrior/20 Queen sources in central `smallAnimals`.
Infected Worker profiles resolve live Disease/Blight state through the same
helper; preserve source queen-cure scripts and normalize only owned native Fight
base, never mental-control modifiers. No new script registration. Rebuild all3
addons after native damage/Fight/Flee changes. Source dependencies are read-only.

```sh
python3 tools/build_creature_balance.py
python3 tools/build_creature_balance.py --check
python3 tools/test_creature_balance.py
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/small_animal_behavior.lua scripts/Requiem/creature_attack_profiles.lua scripts/Requiem/predator_attack_contact.lua scripts/Requiem/property_watch_run.lua --test tools/test_small_animal_behavior.lua tools/test_small_animal_observer.lua tools/test_small_animal_attacks.lua tools/test_creature_bite_gate.lua tools/test_creature_attack_contact.lua tools/test_animal_balance_profiles.lua tools/test_animal_combat.lua tools/test_actor_traits.lua tools/test_nix_hound_starter.lua tools/test_small_animal_movement_tempo.lua tools/test_property_watch.lua tools/test_property_watch_partial_run.lua tools/test_property_watch_flight.lua tools/test_predator_attacks.lua tools/test_predator_tactics.lua tools/test_predator_evasion.lua tools/test_cliff_racer_attacks.lua tools/test_cliff_racer_tactics.lua tools/test_cliff_racer_evasion.lua tools/test_illusion_control_actor.lua tools/test_illusion_fear_target.lua tools/test_pack_guar.lua
```

Native smoke must distinguish ordinary/entrance from infected workers, then
remove/re-add disease on the same actor with a visible target; a target behind
the returning worker is not valid fresh sight. Cover native delayed Combat return
capture, cure without erasing real provocation, all fighter Hit contacts, warrior
pursuit beyond its old anchor, and queen position/yaw/attack invariance after hit.
Actual mine routes, complete quest cure and native save/load are separate checks.

## Independent poison dose checks — 2026-11-16

Animal damaging procs and weapon coatings use native stackable active sources.
Keep Scrib marker ownership/protection unchanged. No generated-addon rebuild.

```sh
python3 tools/check_project.py --syntax scripts/Requiem/alchemy_poison_actor.lua scripts/Requiem/weapon_poison_actor.lua tools/test_animal_poison.lua tools/test_weapon_poison.lua --test tools/test_animal_poison.lua tools/test_weapon_poison.lua tools/test_animal_combat.lua tools/test_alchemy_poison.lua tools/test_poison_knockout.lua tools/test_poison_property_loading.lua
```

The animal fixture models native queue stacking and timed damage/expiry; the
weapon fixture checks actual coating consumption/delivery and distinct receipts.
Native verification is separate: repeated identical procs from one caster must
coexist, their older doses must expire first, and Cure Poison must clear all.
Current-save engine persistence and actual combat balance remain separate checks.
[Seven native receiver scenarios](data/animal_balance/20261116_poison_stacking.json)
confirm stacking/independent expiry and PR50/100; Cure remains model-only here.

## Peaceful Guar checks — 2026-11-16

Tune existing `creatures.smallAnimals` timidGuar/domesticGuar profiles and
`animalBalance.families.guar`; rebuild all3 addons for native damage/AI edits.
The first-exterior fixture is now feral left/pack right. External mods remain
read-only. Native probe uses a disposable profile and fresh actors.

```sh
python3 tools/build_creature_balance.py --check
python3 tools/test_creature_balance.py
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/small_animal_behavior.lua scripts/Requiem/property_watch_run.lua scripts/Requiem/stealth_observer.lua --test tools/test_small_animal_behavior.lua tools/test_small_animal_observer.lua tools/test_small_animal_movement_tempo.lua tools/test_small_animal_attacks.lua tools/test_property_watch.lua tools/test_property_watch_partial_run.lua tools/test_property_watch_flight.lua tools/test_predator_attacks.lua tools/test_predator_tactics.lua tools/test_predator_evasion.lua tools/test_cliff_racer_tactics.lua tools/test_cliff_racer_attacks.lua tools/test_cliff_racer_evasion.lua tools/test_illusion_control_actor.lua tools/test_illusion_fear_target.lua tools/test_pack_guar.lua tools/test_animal_balance_profiles.lua tools/test_animal_combat.lua tools/test_nix_hound_starter.lua
```

[Native receipt](data/animal_balance/20261116_guar_peaceful.json) records scoped
slow/rush/hit behaviour, run calibration and exact addon changes. Manual strike,
quest follow, native saves and tight routes remain separate acceptance checks.

## Alit and Kagouti native scale — 2026-11-16

`creatures.smallAnimals.profiles.alit/kagouti.nativeScale` owns absolute native
base scale0.85/0.75. The existing animal builder transports this optional field
to XSCL for3/5 exact sources. Rebuild all3 addons, check idempotence and preserve
every non-XSCL field. Do not multiply already patched records on rebuild.

```sh
python3 tools/build_creature_balance.py
python3 tools/build_creature_balance.py --check
python3 tools/test_creature_balance.py
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua tools/test_small_animal_attacks.lua --test tools/test_small_animal_attacks.lua tools/test_creature_attack_contact.lua tools/test_animal_combat.lua tools/test_animal_balance_profiles.lua
```

The [native receipt](data/animal_balance/20261116_alit_kagouti_scale.json)
records fresh ordinary actors, stationary hits and forced retreat after START.
Actual Hit must use the new collider surfaces; do not substitute visual bounds
or the navigator's common minimum bounds for physical reach. Source XSCL and
placed-reference scale are separate. Full restart/fresh actors are the baseline;
no legacy save migration. Source mods are read-only.

## Alit and Kagouti recovery behaviour — 2026-11-16

Tune `creatures.smallAnimals.profiles.alit/kagouti.recoveryTactic`.
The existing native contact executor owns movement, the observer supplies
copied player sight, and `animal_combat` publishes admitted power/cooldown at
Hit. No builder or registration changes. The first-exterior fixture supplies
Alit left/Kagouti right in a fresh game.

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/creature_attack_profiles.lua scripts/Requiem/animal_combat.lua scripts/Requiem/predator_attacks.lua scripts/Requiem/stealth_observer.lua tools/test_small_animal_attacks.lua tools/test_small_animal_observer.lua tools/test_animal_combat.lua --test tools/test_small_animal_attacks.lua tools/test_small_animal_observer.lua tools/test_animal_combat.lua tools/test_creature_attack_contact.lua tools/test_predator_attacks.lua tools/test_predator_tactics.lua tools/test_predator_evasion.lua tools/test_cliff_racer_attacks.lua tools/test_cliff_racer_tactics.lua tools/test_small_animal_behavior.lua tools/test_property_watch.lua tools/test_illusion_control_actor.lua tools/test_illusion_fear_target.lua tools/test_nix_hound_starter.lua
```

The [native receipt](data/animal_balance/20261116_alit_kagouti_recovery.json)
records a finite disposable-profile run. It confirms actual movement, hits,
power-only holds and renewed pursuit, not visual smoothness. Native checks
still needed: narrow routes, walls/crowding, side/rear target movement during
windup, variants, replacement animations, current-save load and Calm mid-leg.
Preserve the ordinary2.4s/power3.2s minimum start intervals and Hit-time reach.

## Council Club current source-based replacement — 2026-11-15

`tools/requiem_cities_council_club.py` restores original master refs for the
entrance floor, main D–F/1–3 and E1 staircase. D1 replaces the original junction
with the D0 stock hall-end, reusing the D2 doorway. No deep-cellar study refs
remain. The upper table/chairs/tableware and equipment chest are removed. Nov16 stock
uses five floor containers in D1: quest brandy, ordinary drinks crate, drink
barrel and bread/jerky sacks. Personal special loot is behind the counter;
cash stays on its source shelf. Seven source container refs remain, seven are
removed. Three owned CONT records carry RU/EN names and reuse native meshes
and native quantities: drinks copy `barrel_01_drinks` stock; each food bag
retains its old count with an existing prepared-food ID. No new balance config.
The common geometry Scene now resolves owned CONT definitions too; run the
Eight Plates placement consumer when changing it. The old
`requiem_cities_council_layout.py` is historical study input only.

The approved office/wash update adds16 refs0x3200..0x320f in the same adapter.
`FURNISHINGS`, `SUPPORTS`, `FURNISHING_SCALES` and `SOURCE_OFFSETS` own geometry;
only the ledger uses.85 scale. Desk/props use actual surface contact, not a flat
AABB tabletop assumption. The three source offsets keep planter/grass together
and move the lower rug off the wash stand. Native book/cupboard are generated
by `furnishing_records` in both languages. Keep the work chair's demonstrated
entry space. Tests cover16 fixtures,15 approach targets, source preservation
and custom BOOK/CONT resolution; native ordinary/beast sit/rise passed2/2.
Current office/wash views are in the
[furnishing receipt](assets/requiem_cities/balmora_council_club_furnishings.json).
Full ordinary player stair/door routes and all rigs/traffic remain separate
pending checks. Native photos use a disposable review profile; no review Lua
is added to a shipped manifest or normal saves/settings.

Nov16 dining/water supplement:0x3210..0x3213 are compact chairs;0x3214 reuses
Eight Plates `furn_de_kegstand` directly. `MAIN_TABLE_GROUP/SOURCE/TARGET/LIFT`
rigidly transform the source table/clutter, while rug0xdf26 turns beneath them.
The four chairs use rug support in `SUPPORTS`; two bench refs and both planter
parts are deleted. No new source record, script or hard dependency for water.
The shared fixed-chair detector uses central `chairs.chairTableReach` and the
existing lateral support/admission/animation pipeline. Preserve both rig checks:
8 actual sit/rise cycles and32 approach cases passed in the isolated profile.
[Current supplement](assets/requiem_cities/balmora_council_club_seating_water.json).

Nov19 writing desks use that same work-surface detector through `desk` tokens
in record IDs/meshes. `test_seat_clearance.lua` covers side preference, blocked
flanks and reused desk meshes; cabinet/distant-surface negatives remain. The
Galbedir check used8 admissions and2 actual sit/rise cycles on standard/beast
rigs. A disposable audit that adds the own chair/actor scripts dynamically must
register them as CUSTOM in its private manifest, with the existing
`night_rest_global.lua` reservation/placement owner. An NPC-only declaration
does not permit dynamic addScript. Do not change the gameplay manifest for a
fixture. [Current placement and native evidence](assets/mages_workshop_20261119/receipt.json).

```sh
python3 tools/build_requiem_cities.py
python3 tools/test_requiem_cities.py --config "$HOME/Library/Preferences/openmw/openmw.cfg"
python3 tools/test_cities_interior_refit.py --config "$HOME/Library/Preferences/openmw/openmw.cfg"
python3 tools/render_fighters_guild_plan.py
python3 tools/render_fighters_guild_plan.py --proposal
python3 tools/test_council_club.py --geometry
python3 tools/test_requiem_cities_placements.py
python3 tools/check_project.py --syntax optional/requiem_cities/scripts/requiem_cities/schedules.lua --test tools/test_requiem_cities.lua tools/test_tavern_seats.lua
```

The Eight Plates store/closed stair-mouth regression is
`python3 tools/test_eight_plates_store.py --plugin PATH --cache /tmp/cities-geometry`.
It reads both native render and collision, including facing normals; retain the
north wall when adding the kitchen-side entry. Compose complete native entry
and side-wall parts rather than joining incompatible curved-corner cuts.
After architectural changes repeat the full physical two-flight chain and
inspect its complete assembly. Counter ends are native04 with inward sockets,
not an added overlapping cap. Council's front passage is checked independently
of chair admission by `test_council_club.py --geometry`.
[Current bounded evidence](assets/tavern_counters_store_20261117/receipt.json).

The guild/Lucky Lockup furniture pass is authored in
`tools/data/requiem_cities_interiors.json` and applied by
`requiem_cities_interior_refit.refine` inside the existing cell builders.
Keep every reference's expected base and source metadata; move a table's loose
settings with the table. Explicit `omissions` require an own reference, expected
base and reason; never omit inherited native stock/quest refs. Hidden Ajira
reports must retain parent-local offsets inside their basket/wardrobe disguises.
`test_cities_interior_refit.py --receipt <path>` checks source preservation,
visible furniture meshes, floor/prop supports and native door swings. It needs
the read-only installed masters and NumPy. The census includes all CONT records, not only furniture-name tokens. Tabletop/shelf containers need an explicit measured support. The four duplicate Lucky cheap-food containers A4BF/A4C0/A4C2/A4C3 are removed by its existing builder with dedicated source-stock guards; they are not shared-helper omissions.

The same refit check runs `test_mages_open_stairs.inspect` for the Mages chain:
actual visible/explicit collision roof coverage, full-width tread support,
both entry/exit joins, headroom and exterior-envelope comparisons. Negative
controls omit the cap/lower deck. Existing TD L01 stairs need separate native
lower floors and upper ceilings; their shared footprint alone is insufficient.
The two explicitly omitted public panels0x55D/0x560 are bounded exceptions to
the architecture-preservation guard. Native review remains separate: all
served levels, both directions with ordinary collisions, and side/above/below
join views. [Nov19 fixtures, final walk log and limits](assets/mages_open_stairs_20261119/receipt.json).

Nov20 Ajira reports deliberately supersede the source-parent offset invariant:
flowers under the common wardrobe, mushrooms behind dining-rack linen. The refit
check now verifies support, concealment and exposed normal-reach static rays;
native quest pickup/hand-in remains separate. `guild_report_dialogue` in the
existing Mages builder copies the two native clues and six successful social
branches from the project's built `Requiem_RU.omwaddon`, paired through canonical
`speechcraft_source_ru.json`. Only INFO NAME text changes. Rebuild the own RU
speechcraft addon before Cities if its generated records change. Base clue
language follows the native topic; explicit EN/RU text is tested and Cities RU
forces Russian. Keep Cities after Requiem/RU, then its optional RU translation.

The later screenshot correction selects TD M01 instead of L01 and adds native
room rail0x3596. `test_mages_open_stairs` now checks above-edge side clearance,
outward-facing render triangles on both sloping sides and both rail faces,
rail/deck contact and a tall-L01 negative control. Two-sided ray intersections
alone do not detect a disappearing backface. Keep these directional checks
alongside ordinary collision/assembly and native review; the M02 bare flight
does not close this assembly's upper-floor rim.
[Corrected native views and receipt](assets/mages_stair_sides_20261119/receipt.json).

The Mages shelf-stock aliases live in `requiem_cities_mages_furnishings.STOCK_JARS`
and are emitted by the existing Cities builder in EN and RU. Preserve all source
CONT fields except NAME/FNAM/MODL and every placed owner/lock. The refit proof
compares stock payloads to each source base, including signed restocking entries.
The opt-in walking exporter includes floor APPA footprints (not table-mounted
apparatus). For interiors, detailed walking is now a final step AFTER the user's
manual visual review; do not run an exhaustive route campaign for every layout
iteration. [Current large-workbench revision](assets/mages_lab_large_20261118/receipt.json).

The laboratory worktop and its supported descendants are also checked against
all architectural faces (including stair undersides), and against distinct
props. Wall-mounted additions use `wall:true` and a unit `wallNormal`; the printed
face needs backing and the rear fixing must meet it. A floor-only test cannot
certify a hanging poster. [Nov18 native placement/walk limits](assets/mages_lab_refit_20261118/receipt.json).

Lucky's visible inherited loose props also require `support` (one ref or a list
for adjoining counter pieces), or `ceiling:true` checked at the hanger tip.
Only the four mattress pillows and intentional fire emitter are exempt.
`perforatedSupport:true` allows rays through grate holes while requiring at
least three real contacts. Never exempt the complete kettle from contact checks.
`clearClutter:true` additionally rejects a supported container intersecting loose
props. After rebuilding Lucky's owned hall/exterior meshes, run
`test_lucky_flue.py --plugin PATH --cache /tmp/cities-geometry` to retain the
user-selected rear-wall chase and roof location. Timber overlap is explicitly
accepted for this layout; the check must not demand or silently implement the
rejected central-chimney relocation. Eight Plates retains its separate passage
check and geometry.
Its paired window layout is shared by the exterior mesh and CELL builder;
regenerate the exterior mesh when changing `window_layout`, and check both
orientations in OpenMW, as mesh and CELL yaw conventions differ.

The shared furniture census also includes wash basins and keg stands. For the
Lucky water fixtures, retain measured table supports and both bed approach/
lie-rise checks. Its optional Sun's Dusk registration is a public, reference-only
`SD_statics/Requiem_Cities.txt` inside the Cities data root. Validate it with the
installed read-only parser/provider; never edit the dependency or infer active
support from commented base-ID lists. Full-profile washing/refill is separate
from geometry and provider-model acceptance. [Bounded evidence](assets/lucky_water_20261117/receipt.json).

The Lucky3×1 guest-room regression is
`python3 tools/test_lucky_guest_room.py --plugin PATH --cache /tmp/cities-geometry`.
It checks21 room/stair sightlines, both reference-level rental flags and the
preserved original personal chest. Connected walking and full PLAYER lying/
rising are separate acceptance checks; a failed navigator query must never
be relabelled as a successful physical walk. Record any explicit waypoint
trace and its normal collision, door/rental setup and actor bounds.

Endpoint admission, connected PLAYER walking and complete animated furniture use
are separate checks. The earlier local sit/rise receipt did not certify routes
from the cell entrance. For the repeatable opt-in circulation review, export a
disposable data directory (never register it in the normal gameplay profile):

```sh
python3 tools/build_cities_access_audit.py --output /tmp/cities-access-review --split-floors
python3 tools/build_cities_access_audit.py --output /tmp/fighters-access-review --split-floors --only fighters
```

Add its generated data root and `CitiesAccessAudit.omwscripts` only to a private
profile with Cities and its installed masters. The player walks between all
fixtures, through the existing flights and back to the entry using ordinary
collision. With `--split-floors`, each fixture walk starts at its recorded physical stair landing (the street-entry floor starts at the street entrance); a separate case rewalks the complete stair chain in both directions. These are explicit isolated case entries, never intermediate teleports during a route. Without the flag, the exporter retains the combined whole-building walk. `cities_access_audit_routes.lua` is an opt-in review-only sampler of
supported standing points and clear short connections. Stock Hlaalu hall/room decks, joists and thresholds differ in height: require architectural/rug support within the existing common `nightRest.walkStepHeight` (32 units), never accept low furniture as floor. Use the actual actor half-extents, diagonal container candidates and the same collision checks for native fallback corners; do not shrink an actor to make a route pass. Floor-standing furniture hulls also reject apparent paths through gaps between shelf boards; native path fallbacks receive the same support/obstacle check. The sampler is used instead of treating
a missing native navmesh link or a pathgrid across furniture as proof of access.
It never teleports a character or enters gameplay. Physical floor ingress points
let the review return from a furnished room before taking the next native flight. Each bed berth uses the common bed fitting/long-side approach.
The November21 Fighters replan removes the hidden cellar, both hatches and its
separate review case. Door leaves are placed at the native fully-open +90-degree pose with collisions retained, only in the unsaved review world; this isolates circulation from rental/ownership activation and does not certify normal door activation. Stationary
bystanders are kept on another floor of the same loaded cell for the
furniture-only pass, preserving interior navigation agents. Never remove every
NPC and treat resulting native path-query failures as furniture failures.
The review-only `tools/data/requiem_cities_access_paths.json` retains measured
physical stair traces and parking points; regenerate and rewalk both directions
after architecture changes. Normal NPC traffic is not certified. `Scene.origins` retains each native
or addon source so generated form IDs do not turn inherited native refs into
Cities-owned objects. Record `ACCESS_RESULT`, cell totals, errors, layout/addon
hashes and scope; do not aggregate a failed layout into a later success without
retaining the failure. The audit scripts never enter shipped manifests.
[Current visual index](assets/cities_circulation_20261116/views.json),
[historical local sit/rise receipt](assets/cities_interiors_20261116/receipt.json).

For Fighters, `test_cities_interior_refit.py` now also samples actual rendered
and collision floors/ceilings in every occupied room bay and runs the existing
5400 front-facing stair sightlines. This complements, rather than replaces,
the physical three-flight replay. `render_fighters_guild_plan.py` draws current
mesh footprints and native door hinges; `--proposal` is the archived paper plan.
[Current placement, failed/final native logs and limits](assets/fighters_replan_20261121/receipt.json).

November21 Fighters cleanup extends this same audit: cover every visible loose
prop, all rugs/practice mats and their complete supported outlines, supported
prop intersections and both rope roof fixings. The shared integrated-pillow
plan is applied to provenance and its explicit removed pillows are excluded
from loose-prop support probes. The existing access exporter includes stacked
and tabletop CONT references, not only floor containers. Fighters cases set
`nativeDoors=true`: open the real unlocked leaves with `activateBy`, wait and
record native open states. Other interiors retain their previous door-pose
isolation. The opt-in sampler adds four units of route clearance at jambs;
never shrink an actor or change its collision to make a path pass. Actual
walking remains the authority. [Current correction evidence](assets/fighters_cleanup_20261121/receipt.json).



The November22 Fighters screenshot review adds a deliberate Master lock to the
store. `reviewUnlockDoors` logs its real lock level before unlocking it only in
the unsaved audit world, then activates the native leaf. It does not certify
lockpicking or change the shipped door. The upper-flight review trace passes
through the centre of the new residential doorway. Existing end posts are
reused; added door/jamb IDs must remain globally unique across all cells.
The refit accepts explicit instance-scale overrides in the authored placement
plan; provenance permits XSCL changes only for those declared rows. Both
private Fighters beds use0.9; actor collision and gameplay fit constants stay
unchanged.
[November 22 four-floor review](assets/fighters_review_20261122/receipt.json).

The November 25 route turns on the landing to cross the side entrance to the
bunks. For mixed-axis placements, apply TES3 rotations to local vertices in
Z, Y, X order. Validate a displayed sword with the two upper-rail contacts
and the native direction of its blade, then inspect the rendered stance.
[Current four-floor review](assets/fighters_review_20261125/README.md).

Geometry needs NumPy. Focused checks cover exact surviving source refs/full
stair pose, RU/EN identities/services/key, seven retained references, removed equipment/ordinary
stock, owned container contents/localisation, no rental, native portals, unstacked floor-supported stock,
visible wall/object intersections,52-unit standing access,14 floor samples
and31 positive stock-door sweep poses. Parse both addons with `esmtool -q -C dump`.
A mesh sweep does not confirm actual door direction, activation or passage.

Native acceptance remains pending: complete ordinary up/down walk, views of
both approaches/landings/side walls/ceiling/beam joints, door activation and
crossing both ways, plus access to every retained container. The isolated
review loaded the rebuilt CELL/refs and showed upper approach views; it was
interrupted by a test-window change. Normal saves/settings and dependencies
remain untouched. NPC routes/schedules stay deferred; no old-save migration.
[Current receipt](assets/requiem_cities/balmora_council_club_source_rebuild.json).

Historical study planners (`--stairs`, `--large-cellar`) and their geometry
receipts below are superseded and are not production acceptance evidence.

## Council Club isolated volume study — 2026-11-15

Requires NumPy/Pillow, the installed profile and OpenMW tools. Reuses native
asset/placement/table/penetration helpers; does not enable content or replace
the live club. The stage contains one new debug cell with empty stock and no
NPCs/quests/scripts. The three generated meshes and addon stay in the temporary
stage; calculated cutaways and evidence go to `docs/assets/requiem_cities`.

```sh
python3 tools/study_balmora_council_club.py --native-check --stage /private/tmp/requiem-council-study-20261115
python3 -m py_compile tools/study_balmora_council_club.py
```

The current footprint is a3 ×2 cellar core plus one front-middle B0 stockroom,
seven bays total. Its floor is−512 with two native flights and an intermediate
landing; the upper architecture/exit/first flight stay unchanged. The bar and
two shelves/six drinks are now downstairs. All nine armless chairs use the
spacing revised after native admission testing. The generator rejects
a full third row and checks900 extra-bay LAND probes and900 lower-flight roof
probes under the same provisional shell registration.

Checks28 furniture/display objects,91 door/furniture poses,22 horizontal
actor targets and221 stair collision point supports. `--native-check` uses
OpenMW's NIF and CELL readers, not a running game. The tight actor L-turn,
floor/ceiling seams, seating and simultaneous traffic are separate native
acceptance checks. Roof/reveal registration remains REVIEW. The original2D
sheet predates the native-post correction; the study's JSON owns its current
coordinates. [Status and limitations](DESIGN/REQUIEM_CITIES.md#isolated-volume-study--2026-11-15).

`python3 tools/inspect_council_club.py` prepares a disposable native profile at
`/private/tmp/requiem-council-native-20261115` and prints its launch arguments.
It retains TES3 records/assets, excludes gameplay manifests and adds the study
plus a temporary variant of the existing Cities seating audit. It exercises
all nine chairs with standard/beast rigs:18 admissions from four directions
and18 actual sit/rise cycles. The player observer records movement/support;
manual review separately walks both full flights in both directions and opens/
crosses the stockroom door. Use `PositionCell`, not `Position`, for initial
interior camera placement; the latter moves the player to an exterior cell.
No teleport/noclip belongs to a claimed walking segment. Native F12 screenshots
go to the isolated user directory. Keep the receipt bound to the addon SHA256;
a new generated artifact is not automatically native-tested. Normal config,
settings and content hashes must remain unchanged after review.

## World interior/exterior audit — 2026-11-15

Requires the same NumPy/OpenMW assets as the Balmora pass. Report images also
require Pillow and macOS Arial. Only the selected output directory and explicit
repository report paths are written; game assets and dependencies remain read-only.

```sh
python3 -m unittest tools/test_building_fit.py tools/test_settlement_building_fit.py
python3 tools/audit_settlement_building_fit.py --config "$HOME/Library/Preferences/openmw/openmw.cfg" --output /private/tmp/world-building-fit
python3 tools/audit_settlement_building_fit.py --config "$HOME/Library/Preferences/openmw/openmw.cfg" --output /private/tmp/world-building-fit-dense --spacing 32 --towns "skaal village" "suran" "caldera" "tel aruhn" "ahemmusa camp" "fort frostmoth"
python3 tools/report_settlement_building_fit.py --source /private/tmp/world-building-fit --dense-source /private/tmp/world-building-fit-dense
```

The existing `Audit.measure` is shared. The world pass uses walkable structural
surfaces,32-unit floor-height bands and4096 minimum projected band area to include
narrow canal walkways; the specialized Balmora mode retains its8192 default and
texture-based floors. The sampler's XY culling preserves exact ray results.
All native exterior grids share one coordinate space for reciprocal door matching;
Mournhold's five pseudo-exteriors remain separate. Internal transforms compose
without reflection. Composite shells, niche depth and chained/horizontal anchors
remain provisional. Quest-dependent placed records are included statically.

Check that all nondeleted interior cells appear once in the inventory, every
selected address appears once in results, all47 known settlement groups exist,
and no unresolved/incomplete row becomes a pass. Keep12 content/mesh hashes
consistent across normal/dense runs. `geometry.json` stays temporary; publish
compact JSON,76 reports, CSV registers and44 plan sheets. Confirm44/76 only for
the recorded profile; reruns may legitimately change counts. The published
Balmora43 metrics must remain unchanged by shared-sampler changes.
[Results and remaining checks](audits/MORROWIND_BUILDING_FIT.md).

## Balmora interior/exterior audit — 2026-11-15

The28 November Mages fit uses `build_requiem_cities_side_room.py DIRECTORY
--mages-only`; `--check` verifies deterministic bytes, the existing interior bay,
the exposed original ellipse/cornice and the integrated Mages gate. Generate the
addon before a scoped staged mesh: `build_requiem_cities.py --output DIRECTORY`
copies installed meshes into its output. `test_mages_exterior_fit.py --receipt
PATH` checks the requested artifact, all niche/stair/floor/ceiling vertices,
entry render/collision, street nodes and links, neighbours, the complete open
stair assembly and the Fighters/shared-lane regression. The seven unchanged
Mages tapestry signals are a separate baseline issue, not a whole-suite pass.
Mages native walk cases use actual TD deck/tread centres, with endpoints beyond
both ports and clear of the library desk/workshop stool; do not reuse the old
enclosed-hall trace. Keep failed fixture logs separate from completed passes.

The28 November Fighters fit uses the existing facade generator's scoped mode:
`python3 tools/build_requiem_cities_side_room.py NATIVE_NIF_DIRECTORY --fighters-only`,
then `python3 tools/build_requiem_cities.py`. The donor directory needs the native
Hlaalu window/pole, room doorway corner and room post NIFs; the builder reads its
existing owned prototype. `--fighters-only --check` verifies deterministic mesh
bytes and runs the integrated exterior/entry/lane gate against the built addon.
`python3 tools/test_fighters_exterior_fit.py --receipt PATH` emits its source-bound
geometry receipt. Run `test_cities_interior_refit.py --only fighters` for the
affected furniture, supports, visible/collision assembly and three full flights.
These checks do not replace native door transitions, the ordinary up/down walk
and photographs from above/below/the sides. Extend the disposable walk fixture's
architecture classifier when adding an owned structural tile; do not waive its
floor/capsule tests. Re-export routes after the finished addon, since stale
furniture targets/obstacles can invalidate a native run. Focused cases may set
`settleSeconds` to allow native navigation to initialize before the first query;
this changes only the disposable review fixture, not movement or collision.
Require the common standing-height lane envelope as well as individual slices.

Read-only active-profile analysis; requires NumPy, installed meshes and OpenMW
`bsatool`. Optional `--figures` requires Pillow and the macOS Arial font. All
extracted BSA meshes and outputs go under `--output`, never dependency folders.

```sh
python3 tools/test_building_fit.py
python3 tools/audit_balmora_building_fit.py --config "$HOME/Library/Preferences/openmw/openmw.cfg" --output /private/tmp/balmora-fit --figures
python3 tools/audit_balmora_building_fit.py --config "$HOME/Library/Preferences/openmw/openmw.cfg" --output /private/tmp/balmora-fit-dense --spacing 32 --cells "balmora, nerano manor" "balmora, hlaalo manor" "balmora, morag tong guild" "balmora, tyravel manor"
```

`fit.json` retains sampled geometry for figures; `summary.json` keeps metrics,
door pairs, asset/content hashes and limits; `summary.csv` lists every address.
Only the compact summaries and plans are published in the existing audit.
Compare source hashes before reusing a result. REVIEW is a diagnostic warning,
SAMPLED FIT only absence of supported sample warnings; neither certifies native
appearance, all windows, common-shell overlap or walking. Floor levels can
include landings. Mixed horizontal-hatch/vertical-door minimum Z values do not
certify equal walking thresholds. The27 November comparison repeats all
addresses at both64 and32 spacing, because a sparse SAMPLED FIT can gain
edge/height signals on the denser grid. [Current results](audits/BALMORA_BUILDINGS.md#повторная-сверка-оригинала-и-наших-переделок--2026-11-27).

## Eight Plates placement checks — 2026-11-15

The hall generator's `--check` also verifies the plaster chimney passage: no timber inside its local volume, a closed/oppositely wound collar, matching render/collision underside coverage and an open vertical shaft. The placement audit expects the actual opening; a solid ceiling across the flue is a failure. The pre-passage mesh must fail `verify_flue_passage` with a timber intersection.

Requires NumPy and the installed OpenMW assets. Reads active meshes, extracts vanilla assets to a temporary directory, and does not modify dependencies:

```sh
python3 tools/test_requiem_cities.py --config "$HOME/Library/Preferences/openmw/openmw.cfg"
python3 tools/test_requiem_cities_placements.py --config "$HOME/Library/Preferences/openmw/openmw.cfg"
```

The placement check also covers all furniture against walls and one another, five internal doors at305 poses, a64-unit kitchen route, authored-seat pitch/roll and dining-chair direction, eight plate supports, closed tables, the continuous flue, seven ceiling mounts and all71 table-setting contacts. `TABLE_SETTINGS` lists their actual supporting furniture; maintain it when adding table clutter. Outline samples require a four-unit margin, food uses its dish/board, and non-food meshes must not intersect. Seven full tapestry cloth meshes must clear architecture/furniture, have wall backing and centre on complete wall bays; mounting pegs are treated separately from cloth. Use `--plugin PATH` for a staged Cities addon. This is a geometry check; native visual review and actual NPC travel are separate. The Nov15 isolated native review passed Dulnea's six-point kitchen/hall round trip. All26 seats have also passed native sit/rise cycles on standard and beast rigs. Whole-day/simultaneous schedules and rental/bath interactions remain open.

Owned table meshes are generated from read-only extracted native `Furn_De_Table_02/04/05/06.NIF` files with `python3 tools/requiem_cities_tables.py SOURCE_DIRECTORY`; use `--check` to verify reproducibility. This preserves native visible surfaces, closes boundary loops and exports precise collision.

For the live seating audit, use an isolated fresh-game profile with the normal content/assets but without the gameplay `.omwscripts`, and register only:

```text
GLOBAL: tools/cities_seating_audit_global.lua
GLOBAL: scripts/Requiem/night_rest_global.lua
CUSTOM: scripts/Requiem/chair_actor.lua
CUSTOM: tools/cities_seating_audit_actor.lua
```

Start OpenMW with `--skip-menu --start "Balmora, Eight Plates"`. The opt-in audit probes four approaches per seat using actual `chair_motion.fit`/`canEnter`, then runs the chair controller through sit and rise for both native rigs. A live PASS now requires settled grounded support within4 units of the seat floor, with up to3 seconds for the final drop. Require52 nonblocked admission results and52 `SEAT_LIVE ... PASS` results ending in `SEAT_LIVE_DONE 52`; do not infer this from geometry alone. The audit changes only its disposable game state and is never registered in a shipped manifest.

## Ordinary Run aligned with Requiem — 2026-11-14

```sh
python3 tools/check_project.py --syntax scripts/Requiem/movement.lua scripts/Requiem/attribute_effects.lua scripts/Requiem/guard.lua scripts/Requiem/character_stat_tooltips.lua scripts/Requiem/balance_config.lua tools/test_ordinary_run.lua tools/test_backward_run.lua --test tools/test_ordinary_run.lua tools/test_backward_run.lua tools/test_levitation.lua tools/test_physical_slow.lua tools/test_guard_ward_readiness.lua tools/test_statistics_combat_breakdown.lua tools/test_birthsigns.lua tools/test_small_animal_movement_tempo.lua tools/test_ranged_handling_tempo.lua tools/test_apparel_regeneration_actors.lua --registrations
```

The new fixture executes the actual movement state/drain and complete Fatigue
owner, native restoration/correction at30/60/144FPS, bonus/armor/food/Lady and
mode boundaries, Guard credit and RU/EN running source tooltips. Native feel/
engine update order remains [UNTESTED](KNOWN_ISSUES.md#ordinary-run-aligned-with-requiem--2026-11-14).
The wider Character Statistics suite has a separately reproduced baseline
Health-tooltip failure; do not treat it as a pass or silently remove it.

## Backward running — 2026-11-14

```sh
python3 tools/check_project.py --syntax scripts/Requiem/movement.lua scripts/Requiem/balance_config.lua tools/test_backward_run.lua tools/test_levitation.lua --test tools/test_backward_run.lua tools/test_physical_slow.lua tools/test_levitation.lua tools/test_small_animal_movement_tempo.lua tools/test_ranged_handling_tempo.lua tools/test_guard_ward_readiness.lua --registrations
```

Execute the actual Player adapter and complete NPC movement owner. Check native
Run inversion, diagonal/analog inputs, direction changes on the coarse NPC tick,
stable-input write suppression, current save/load, cleanup, native floors and
mode exclusions. Existing slow, flight, creature, ranged and Guard consumers
remain in scope. Native acceptance: [backward Run](KNOWN_ISSUES.md#backward-running--2026-11-14).

## Intoxication penalty descriptions — 2026-11-11

```sh
python3 tools/check_project.py --syntax scripts/Requiem/alcohol_content.lua tools/test_alcohol_descriptions.lua --test tools/test_alcohol_descriptions.lua tools/test_alcohol_falls.lua tools/test_inventory_enchantment_presentation.lua tools/test_magic_window_player.lua tools/test_magic_effect_source.lua
```

The description fixture runs actual LOAD registration, native-shaped template
refresh, the shared effect formatter and Active Effects collector in RU/EN.
It checks all four stage values, configured Sprint/jump units, light/zero
suppression, config edits and retained source/countdown. Check native selected
rows after a full restart, especially severe-description scrolling and glyphs.
[Status](KNOWN_ISSUES.md#intoxication-penalty-descriptions--2026-11-11).

## Alcohol sprint and jump falls — 2026-11-11

```sh
python3 tools/check_project.py --syntax scripts/Requiem/alcohol_player.lua scripts/Requiem/balance_config.lua tools/test_alcohol_falls.lua --test tools/test_alcohol_falls.lua tools/test_jump_slowfall.lua tools/test_native_knockout.lua tools/test_impact_reaction_state.lua --registrations
```

Use the complete alcohol-owner fixture with deterministic RNG and native jump
witnesses, not copied probability code. It checks Run/held input/ledge safety,
Sprint/cooldown, standing jump landing, one hit/miss, stage/pause/water/immobility,
reverse XP handler ordering and current-save airborne state. The existing Jump
and Combat consumers remain covered. Native acceptance:
[Alcohol falls](KNOWN_ISSUES.md#alcohol-falls-only-on-sprint-or-jump--2026-11-11).

## Audit actual furniture placements — 2026-11-09

```sh
python3 tools/audit_furniture_placements.py --output /private/tmp/rq-furniture-audit --geometry-only --run
python3 tools/audit_furniture_placements.py --output /private/tmp/rq-bed-recheck --geometry-only --kind bed --run
python3 tools/audit_furniture_placements.py --output /private/tmp/rq-furniture-audit --report docs/audits/FURNITURE_PLACEMENTS_2026_11_09.md --recheck /private/tmp/rq-bed-recheck/results.json
python3 tools/audit_furniture_placements.py --output /private/tmp/rq-furniture-visual --geometry-only --review pillows --candidates docs/audits/FURNITURE_PLACEMENTS_2026_11_09.json --run
python3 tools/audit_furniture_placements.py --output /private/tmp/rq-furniture-clipping-visual --geometry-only --review clipping --candidates docs/audits/FURNITURE_PLACEMENTS_2026_11_09.json --run
python3 tools/check_project.py --syntax scripts/Requiem/chair_motion.lua scripts/Requiem/night_rest_actor.lua scripts/Requiem/property_watch_npc.lua --test tools/test_chair_placement.lua tools/test_shared_beds.lua tools/test_night_rest.lua tools/test_property_watch.lua tools/test_property_watch_flight.lua tools/test_property_watch_partial_run.lua
```

The native audit needs an installed OpenMW and current data paths. It creates
a separate profile/new geometry world; data and record files remain in the
user's order. Without `--geometry-only`, use a copied save and full gameplay
runtime for targeted lifecycle checks. Geometry-only checks do not certify
all NPC routes, physical settling, mesh vertices or all races. `BLOCKED` means
no admitted sampled fit, not a missing animation. Cases/limits are in the
[audit report](audits/FURNITURE_PLACEMENTS_2026_11_09.md).
Pass `--rebuild-poses` after changing the shipped bed/chair KF files; the
generated pose cache otherwise remains in the selected temporary output.

The interactive viewer uses N/B for next/previous, V for camera, R for rig,
P for phase and T for a temporary reverse preview. J, digits, Enter jumps to
a case number. A fresh native audit retains one collision witness per rig,
preferring a stable-pose contact, with exact clip progress/root/yaw and hit
metadata. A clipping review replays that witness; an absent witness falls
back to the ordinary stationary pose and must not be called a reproduced hit.
The live controller and audit share the lateral standing/exit gate from
`chair_motion.canEnter`; continuous navigation and actor state admission are
still separate. The viewer reports native completion and root/yaw error;
exclude loading frames and captures obscured by native residents. Teleport
re-enables disabled probes, so only the selected probe is teleported.
Screenshots/verdicts are separate from automated PASS/FAIL. Supply
`--visual-review docs/audits/FURNITURE_VISUAL_REVIEW_2026_11_09.json` when
regenerating the canonical report to retain explicit visual verdicts.
That JSON retains the original orientation rows and a separate
`clippingReview` section. Each clipping row links a contact-sheet panel and
records a visible/unconfirmed/obscured/submerged result, plus the retained
native replay receipt or an explicit missing-log status. Report generation
asserts that the reviewed clipping references exactly match the current
candidate set. A frozen witness is not continuous live-route acceptance.

## Shared household beds and placed pillows — 2026-11-09

```sh
python3 tools/build_settlement_schedules.py --check
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/bed_motion.lua scripts/Requiem/night_rest_actor.lua scripts/Requiem/night_rest_global.lua scripts/Requiem/settlement_schedule.lua scripts/Requiem/settlement_schedule_global.lua scripts/Requiem/settlement_schedule_actor.lua --test tools/test_shared_beds.lua tools/test_bunk_beds.lua tools/test_settlement_faction_beds.lua tools/test_vvardenfell_schedules.lua tools/test_night_rest.lua tools/test_settlement_schedule.lua tools/test_settlement_packages.lua tools/test_settlement_night_shelter.lua tools/test_bedroom_doors.lua tools/test_chair_reservations.lua tools/test_player_bed_admission.lua tools/test_player_bed_approach.lua
```

The generator reads the runtime household config through the project's LuaJIT
runner. Validate the eight residents, opaque FormId lookup, assigned halves,
night/day routes, current saves, ordinary furniture and both Tuls pillow
headings. Native acceptance is tracked in
[KNOWN_ISSUES](KNOWN_ISSUES.md#shared-household-beds-and-placed-pillows--2026-11-09).

The household test also exercises dormant-room task deferral, the exact
768-unit doorway boundary, both partners' catch-up, quiet current-save/load
and a previously dispatched off-screen journey's final bed handoff. For
faction quarters, `test_settlement_faction_beds.lua` also checks an
undiscovered resident whose available focused bunk differs from the preview.
For performance, use a separate profile and copy of the user's save with the full
content list: isolated furniture fixtures omit Requiem stat/equipment costs.
Preserve the engine's `resources/vfs-mw` data path when replacing data roots.
Compare the same location/time/viewport and count local script initialization
separately from FPS; neither is a catalogue parsing counter. The scoped
before/after measurements and remaining native checks are
[recorded here](KNOWN_ISSUES.md#schedule-activation-cost-and-venims-overload--2026-11-09).

## Unique melee potions — 2026-11-08

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/potion_catalog_content.lua scripts/Requiem/reqtificator_consumable_policy.lua tools/test_unique_melee_potions.lua tools/test_potion_replacements.lua --test tools/test_unique_melee_potions.lua tools/test_potion_replacements.lua tools/test_potion_balance.lua tools/test_consumable_compat.lua tools/test_all_melee_damage.lua tools/test_reqtificator_policy.lua tools/test_reqtificator_runtime.lua --registrations
python3 tools/audit_attribute_items.py
```

The two exact quest bottles retain protected identity/art/scripts/economy and
use existing all-melee damage, including Short Blade/H2H. Check240/300s against
ordinary damage-potion quality/exclusive lifetimes, both catalogue settings,
missing/deleted winners and no ordinary mixing/tier conversion. Both Fabricant
Elixirs remain native. [Native checklist](KNOWN_ISSUES.md#unique-melee-potion-native-checks--2026-11-08).

## Skooma presentation and ordinary effect clock — 2026-11-08

```sh
python3 tools/check_project.py --syntax scripts/Requiem/skooma_rules.lua scripts/Requiem/potion_effect_priority_player.lua scripts/Requiem/scripted_magic_effects.lua scripts/Requiem/magic_active_effects.lua scripts/Requiem/magic_effect_presentation.lua scripts/Requiem/potion_icon.lua scripts/Requiem/magicka_regen.lua scripts/Requiem/attribute_effects.lua scripts/Requiem/rest_regeneration.lua optional/requiem_hud/scripts/RequiemHUD/effect_rows.lua --test tools/test_skooma.lua tools/test_regeneration_penalties.lua tools/test_magic_effect_descriptions.lua tools/test_magic_icons.lua tools/test_player_hud.lua tools/test_magic_effect_source.lua tools/test_inventory_window.lua tools/test_potion_effect_priority.lua --registrations
python3 tools/audit_attribute_items.py
```

The actual registered potion owner must feed both UI and regeneration. Check
five benefits without a native/aggregate sixth icon, ordinary effect time at
several time scales, refresh/current-save phases, Wait/sleep boundary rates and
plain Skooma/alcohol bottles with ordinary potion overlays retained. Native
acceptance remains separate: [checklist](KNOWN_ISSUES.md#skooma-native-phase-verification--2026-11-08).

## Native Shield visual policy — 2026-11-08

```sh
python3 tools/check_project.py --syntax scripts/Requiem/content.lua tools/test_shield_visual_policy.lua --test tools/test_shield_visual_policy.lua tools/test_mage_armor_vfx.lua tools/test_mage_armor_duration.lua tools/test_fixed_armor_scrolls.lua tools/test_channel_scroll_content.lua --registrations
```

The actual native Shield LOAD override is executed with immutable template
snapshots, copied owned armor effects and a valid empty-model STATIC. Verify
nonvisual metadata/sounds and original art, no default-hit fallback refs,
late override order and unchanged Mage Armor texture. Run the actual private
presenter with native Shield alone and overlapping ordinary/fixed armor plus
expiry, reset and cleanup. Native checklist:
[Shield VFX](KNOWN_ISSUES.md#native-shield-visuals-disabled--2026-11-08).

## Numeric active-effect consequences — 2026-11-08

```sh
python3 tools/check_project.py --syntax scripts/Requiem/magic_effect_presentation.lua scripts/Requiem/magic_active_effects.lua scripts/Requiem/scripted_magic_effects.lua scripts/Requiem/illusion_control_actor.lua scripts/Requiem/elemental_stream_actor.lua tools/test_magic_effect_descriptions.lua tools/test_magic_window_player.lua tools/test_illusion_blind.lua tools/test_illusion_sound.lua tools/test_destruction_scroll_projectiles.lua --test tools/test_magic_effect_descriptions.lua tools/test_magic_window_player.lua tools/test_magic_effect_source.lua tools/test_player_hud.lua tools/test_illusion_nightmare.lua tools/test_illusion_charm.lua tools/test_destruction_scroll_projectiles.lua tools/test_physical_avoidance_blind.lua tools/test_blindness_player.lua tools/test_blinding_boots_content.lua tools/test_destruction_scroll_cloaks.lua tools/test_inventory_enchantment_presentation.lua
```

Check source-only Blind consequences/caps, recognized native and data-defined
pure units/aliases, signed penalties, conditionals, incoming post-defense DoT
snapshots versus outgoing pre-defense Cloaks, RU/EN and unchanged sources/
lifetimes. Additional full Blind/Sound/observer witness regressions currently
fail outside the new numeric assertions; baseline reproduction and native
checks are [tracked here](KNOWN_ISSUES.md#numeric-active-effect-consequences--2026-11-08).

## Live Cloak numbers in Active Effects — 2026-11-08

```sh
python3 tools/check_project.py --syntax scripts/Requiem/elemental_cloak_player.lua scripts/Requiem/magic_active_effects.lua scripts/Requiem/magic_effect_presentation.lua tools/test_destruction_scroll_cloaks.lua tools/test_magic_effect_descriptions.lua --test tools/test_destruction_scroll_cloaks.lua tools/test_magic_effect_descriptions.lua tools/test_destruction_cloaks.lua tools/test_magic_window_player.lua tools/test_magic_effect_source.lua tools/test_player_hud.lua
```

Compare read-only live DPS against actual emitted ticks for all three elements,
normal/empowered casting, perks/equipment, virtual25 scrolls and current-save
restore. Check exact source resistance, no lifecycle/payment/VFX changes, RU/EN
numeric lines and omission for unowned aggregate rows. The separate equipment-
aura model has an existing animal-import fixture mismatch; native presentation
and the additional failure are [tracked here](KNOWN_ISSUES.md#live-cloak-numbers-in-active-effects--2026-11-08).

## Short active-effect explanations — 2026-11-08

```sh
python3 tools/check_project.py --syntax scripts/Requiem/magic_effect_presentation.lua scripts/Requiem/magic_active_effects.lua tools/test_magic_effect_descriptions.lua tools/test_magic_effect_source.lua --test tools/test_magic_effect_descriptions.lua tools/test_magic_window_player.lua tools/test_magic_effect_source.lua tools/test_player_hud.lua tools/test_inventory_enchantment_presentation.lua
```

The real collector/formatter/helper model checks RU/EN explanations, exact
Cloak selectors versus native Shield, meaningful values, source/timer identity,
scripted Silence replacement/expiry, aliases, retained unknown descriptions and
duplicate-prose prevention. Existing Magic, source identity, optional HUD and
equipment formatting remain covered. Native text wrapping is
[pending](KNOWN_ISSUES.md#short-active-effect-explanations--2026-11-08).

## Raw attribute item audit — 2026-11-08

```sh
python3 tools/audit_attribute_items.py
python3 -m unittest discover -s tools -p test_audit_attribute_items.py
python3 tools/check_project.py --syntax tools/audit_attribute_items.lua
```

Use --config for an explicitly flattened profile and --output for a staging
report. No game files or third-party code/data are written. Validate winning
patches/deletions, provenance, the CELL header versus placed NAMEs, dialogue /
script awards and attribute-versus-resource identity. LOAD clears ordinary
aliases; raw ESM effects are not current gameplay. Museum targets, legacy Bound
and external library references need separate interpretation. Report artifacts
are docs/audits/attribute_items/{audit.json,items.csv,script_payloads.csv}; native replay remains
UNTESTED. Active RequiemSunsDusk empty-payload overrides are replayed with
explicitly listed external prerequisites; external Lua factories themselves
remain outside the offline harness.

## Silent bypass-start class confirmation — 2026-11-08

```sh
python3 tools/check_project.py --syntax scripts/Requiem/class_profile_ui.lua scripts/Requiem/chargen_post_editor.lua scripts/Requiem/leveling.lua scripts/Requiem/balance_config.lua tools/test_chargen_sections.lua tools/test_class_stat_preview.lua --test tools/test_chargen_sections.lua tools/test_class_stat_preview.lua tools/test_chargen_staged_profile.lua tools/test_chargen_gameplay_progress.lua tools/test_chargen_bridge_stages.lua --registrations
```

Actual UI controller and dispatcher tail verify seeded silent confirmation,
no host/pause/HUD/input/message, retained commit/funding and duplicate/failure/
retry behavior in RU/EN. The actual leveling default reader fills retired or
missing favored choices without stat writes. Existing normal class/spells/sign/
paper stages and stat preview tests remain required. Native acceptance:
[test-start class confirmation](KNOWN_ISSUES.md#silent-test-start-class-confirmation--2026-11-08).

## Furniture waiting, movement exit and sleep recovery — 2026-11-08

```sh
python3 tools/check_project.py --syntax scripts/Requiem/furniture_input.lua scripts/Requiem/bed_player.lua scripts/Requiem/chair_actor.lua scripts/Requiem/property_rest_player.lua scripts/Requiem/resource_regen_state.lua scripts/Requiem/furniture_hints.lua tools/test_player_bed_admission.lua tools/test_player_chair_controls.lua tools/test_property_rest.lua tools/test_regeneration_penalties.lua tools/test_loadout_action_hints.lua --test tools/test_player_chair_controls.lua tools/test_player_bed_admission.lua tools/test_property_rest.lua tools/test_regeneration_penalties.lua tools/test_loadout_action_hints.lua tools/test_chair_reservations.lua tools/test_tavern_seats.lua tools/test_world_action_ranges.lua tools/test_player_hud.lua tools/test_night_rest.lua tools/test_magicka_casting_regeneration.lua --registrations
```

Actual owners cover seated waiting, physical/rebound movement, ordinary rising,
repeat/menu/pause/load guards, pending permission cancellation, sleep snapshot
coalescing and native cap leakage. No healing without a Health source; positive,
expiring and flat sources still use the existing rules. Shared RU/EN strip and
HUD lifecycle remain bounded. [Native checklist](KNOWN_ISSUES.md#furniture-waiting-movement-exit-and-sleep-recovery--2026-11-08).

## Property rest admission — 2026-11-08

Screenshot175 regression is in test_player_bed_admission.lua: run the actual
permission reply and actual bed owner with native progress-before-chooser
visibility. While already using furniture, WaitDialog must initialize and hide
the otherwise empty progress shell. The same owner must not mask unsupported
or exact native-animation fallback routes. Initial entry masking remains tested.

```sh
python3 tools/check_project.py --syntax scripts/Requiem/property_rest_rules.lua scripts/Requiem/property_rest_global.lua scripts/Requiem/property_rest_player.lua scripts/Requiem/property_catalog.lua scripts/Requiem/property_catalog_data.lua scripts/Requiem/bed_player.lua scripts/Requiem/resource_regen_state.lua scripts/Requiem/balance_config.lua tools/test_property_rest.lua tools/test_player_bed_admission.lua tools/test_regeneration_penalties.lua tools/test_property_catalog.lua --test tools/test_property_rest.lua tools/test_property_catalog.lua tools/test_player_bed_admission.lua tools/test_player_bed_approach.lua tools/test_night_rest.lua tools/test_regeneration_penalties.lua tools/test_property_watch.lua --registrations
python3 -m unittest discover -s tools -p test_property_catalog.py
```

Check real cross-context admission, repeat input, live rentals/housing/faction,
stale response/load, furniture rejection and resource denial. The exporter tests
keep rest-only reviews distinct from access/watch and invalidate stale rest
fingerprints. Models cannot establish native chooser timing or actual rental
scripts. [Native checklist](KNOWN_ISSUES.md#property-rest-admission--2026-11-08).

## Full tool put-away before restoration — 2026-11-08

```sh
python3 tools/check_project.py --syntax scripts/Requiem/probe_inspection_view.lua scripts/Requiem/security_tool_holster.lua scripts/Requiem/security_hidden_traps_player.lua scripts/Requiem/security_lockpicking_player.lua scripts/Requiem/balance_config.lua tools/test_security_tool_presentation.lua tools/test_world_action_ranges.lua --test tools/test_security_tool_presentation.lua tools/test_security_tool_selection.lua tools/test_robe_equipment_compatibility.lua tools/test_bound_shield_equipment_handoff.lua tools/test_inventory_window.lua tools/test_favorites_catalog.lua tools/test_favorites_player.lua tools/test_context_probe_keyboard.lua tools/test_pickpocket_prompt.lua tools/test_world_action_ranges.lua tools/test_lock_context.lua tools/test_lockpick_keyboard_navigation.lua tools/test_lockpick_control_hints.lua tools/test_lockpick_view.lua --registrations
```

The actual shared gate/probe presenter/lock restore and pending-entry closures
must retain old models past immediate Nothing stance, through the full native
unequip interval. An8s progressing native clip may not be cut short by the old
3s restore watchdog. Check model presence at start/middle, replacement only
after stop, pending probe→pick transfer, no interim weapon redraw, current load
mid-stow and repeated inspection blocked before wear. Native checklist:
[put-away restoration](KNOWN_ISSUES.md#tool-put-away-before-weapon-restoration--2026-11-08).

## Visible security tools and native weapon sheathing — 2026-11-08

```sh
python3 tools/check_project.py --syntax scripts/Requiem/probe_inspection_view.lua scripts/Requiem/security_tool_holster.lua scripts/Requiem/security_hidden_traps_player.lua scripts/Requiem/security_lockpicking_player.lua scripts/Requiem/balance_config.lua tools/test_security_tool_presentation.lua --test tools/test_security_tool_presentation.lua tools/test_security_tool_selection.lua tools/test_robe_equipment_compatibility.lua tools/test_bound_shield_equipment_handoff.lua tools/test_inventory_window.lua tools/test_favorites_catalog.lua tools/test_favorites_player.lua tools/test_context_probe_keyboard.lua tools/test_pickpocket_prompt.lua tools/test_world_action_ranges.lua tools/test_lock_context.lua tools/test_lockpick_keyboard_navigation.lua tools/test_lockpick_control_hints.lua tools/test_lockpick_view.lua --registrations
```

The actual probe presenter, one-shot gesture, inspection consumer, shared native
sheath gate and lock capture/start/frame/scene closures run against deferred
native equipment/stance writes. Check sheath-before-hand-clear/model/equip/input,
12 weapon families, missing/slowed keys, last-copy model snapshot, interruptions,
failures, current load, stale callbacks/common surface reach, original-weapon
handoff, rejected/missing lockpick recovery and lost-weapon no-fists restoration
in the actual probe and lock restore owners. Existing selection/equipment/
exchange consumers verify logical slots and wear stay independent. Models cannot
prove mesh placement, native sheath animation or Bound dismissal behavior.
[Native checklist](KNOWN_ISSUES.md#tool-use-model-and-weapon-sheathing--2026-11-08).

## Independent security tools — 2026-11-08

```sh
python3 tools/check_project.py --syntax scripts/Requiem/security_tools.lua scripts/Requiem/equipment_compatibility.lua scripts/Requiem/inventory_catalog.lua scripts/Requiem/inventory_window.lua optional/requiem_ui/scripts/RequiemUI/favorites_catalog.lua scripts/Requiem/context_actions_player.lua scripts/Requiem/security_hidden_traps_player.lua scripts/Requiem/security_hidden_traps_global.lua scripts/Requiem/security_lockpicking_player.lua scripts/Requiem/security_lockpicking_global.lua scripts/Requiem/balance_config.lua tools/test_security_tool_selection.lua tools/test_inventory_window.lua tools/test_favorites_catalog.lua tools/test_world_action_ranges.lua --test tools/test_security_tool_selection.lua tools/test_robe_equipment_compatibility.lua tools/test_bound_shield_equipment_handoff.lua tools/test_inventory_window.lua tools/test_favorites_catalog.lua tools/test_favorites_player.lua tools/test_context_probe_keyboard.lua tools/test_pickpocket_prompt.lua tools/test_world_action_ranges.lua tools/test_lock_context.lua tools/test_lockpick_keyboard_navigation.lua tools/test_lockpick_control_hints.lua tools/test_lockpick_view.lua --registrations
```

The actual equipment owner, public ItemUsage adapter, context action/chooser
boundary, initial lockpick scanner, PLAYER wear request and GLOBAL wear closure
are exercised with independent tool grades, hands untouched, current save/load,
most-worn/depleted/lost copies, one-off choice, selected priority and fractional
wear isolated to one stack copy. Actual Inventory/Favorites consumers verify
Equip/Unequip, selected-grade marks and no native gear/restack observer.
Native test checklist: [independent tools](KNOWN_ISSUES.md#independent-security-tools--2026-11-08).

## Compact mod settings — 2026-11-08

```sh
python3 tools/check_project.py --syntax scripts/Requiem/settings_binding.lua scripts/Requiem/settings_menu.lua optional/requiem_ui/scripts/RequiemUI/settings_menu.lua tools/test_compact_settings_binding.lua tools/test_requiem_ui_settings.lua --test tools/test_requiem_ui_settings.lua tools/test_compact_settings_binding.lua tools/test_gameplay_hotkey_consumers.lua tools/test_loadout_favorite_shortcut.lua tools/test_requiem_ui_menu_close.lua tools/test_gameplay_menus.lua --registrations
```

The compact-control model reads the installed public Settings renderSetting
implementation and executes the actual Requiem renderer inside its native row,
including read-only userdata arguments from the modeled storage section.
Deliberately huge action metadata cannot become unwrapped right-hand content;
retain the existing left description and fixed wrapping key width. Cover RU/EN,
visible-caption/frame clicks, keyboard/mouse/controller, ordinary Escape clear,
exact storage/action keys, retained old assignment until commit, stale callbacks,
state-change cancellation and still-usable cached buttons. The schema model
checks the single renderer registration and core/optional separation plus F
seed/rebind/clear persistence. Four actual hotkey/favorite/close/menu-policy
consumer suites pass. No game settings files are edited by these models.
[Native checklist](KNOWN_ISSUES.md#compact-mod-settings--2026-11-08).

## Reqtificator potions and scrolls — 2026-11-08

```sh
python3 tools/check_project.py --syntax scripts/Requiem/reqtificator_consumable_policy.lua scripts/Requiem/consumable_compat.lua scripts/Requiem/reqtificator_policy.lua scripts/Requiem/reqtificator_generated.lua scripts/Requiem/potion_catalog_content.lua scripts/Requiem/potion_normalization_global.lua scripts/Requiem/channel_scroll_content.lua scripts/Requiem/alchemy_mvp_global.lua tools/test_alchemy_cures.lua tools/test_consumable_compat.lua tools/test_potion_normalization.lua tools/test_scroll_replacement_content.lua --test tools/test_reqtificator_policy.lua tools/test_reqtificator_runtime.lua tools/test_consumable_compat.lua tools/test_potion_replacements.lua tools/test_potion_normalization.lua tools/test_scroll_replacement_content.lua tools/test_channel_scroll_content.lua tools/test_scroll_replacement_rules.lua tools/test_channel_scroll_controller.lua tools/test_potion_effect_priority.lua tools/test_potion_balance.lua tools/test_bug_musk_content.lua tools/test_inventory_window.lua tools/test_alchemy_cures.lua --registrations
go -C tools/reqtificator test ./...
python3 tools/build_reqtificator.py --all --force
python3 tools/test_reqtificator_distributions.py
```

Use writable GOCACHE/GOMODCACHE if the system cache is sandboxed. Run the host
binary with the actual `--config`, `--root`, `--out` and `--language ru`, then
repeat with `--check`. Inspect the consumable HTML/JSON section. Input sources
must retain their hashes; native output/metadata must be stable on regeneration.
Metadata and patch both need to be active; fully restart after regeneration.

Naming regression: Go fixtures cover managed ALCH/BOOK RU/EN addon names,
baseline names without an addon, ignored foreign renames and normalization of
an alias changed only by name. The actual potion/scroll LOAD models retain
authored names with foreign art/scripts. Native acceptance must confirm a
renamer cannot restore an obsolete effect label, while unmanaged/native and
skipped names remain untouched.

Native acceptance: a model/icon/name/script replacer on a known potion/scroll;
unchanged stock default art/names; source-ID retention after pickup, alias
effect priority/mixing, actual use/casting, no duplicate quest callback, a deleted
source and a scroll retyped to a book. Check ordinary/native movement scrolls,
poison payloads and Bug Musk, trade/chest/theft plus current save/load.
[Status](KNOWN_ISSUES.md#reqtificator-potionscroll-compatibility--2026-11-08).

## Plain Character indicators — 2026-11-08

```sh
python3 tools/check_project.py --syntax scripts/Requiem/stats_window_integration.lua scripts/Requiem/character_stat_tooltips.lua scripts/Requiem/magic_effect_source.lua scripts/Requiem/magic_active_effects.lua tools/test_character_stats.lua tools/test_magic_effect_source.lua tools/test_perk_constellation_preview.lua --test tools/test_character_stats.lua tools/test_magic_effect_source.lua tools/test_perk_constellation_preview.lua tools/test_character_attribute_presentation.lua tools/test_perk_character_model.lua tools/test_physical_impact_ui.lua tools/test_magic_window_player.lua --registrations
```

The actual Stats owner checks43 RU/EN values, all12 AP families, one public
reader/group snapshot per read, plain cap/prose and separate source lines,
no equations/raw IDs, live/zero/invalid/missing values, signed weak effects,
flat damage and no extra page reads. Named potion/equipment/sign instances
reconcile with the direct total; expired/mismatched instances do not gain false
provenance. The shared source identity and actual active-effect consumer are
executed separately. The real Character view checks all43 rows/18 visible,
last-page hover identity, retained offset, resize/stale callbacks and native
popup wheel focus at normal/small logical sizes. Existing attribute/model/
physical-impact/Magic consumers pass. Broader navigation's unrelated book-rule
fixture gap and native checks are [tracked here](KNOWN_ISSUES.md#plain-character-indicators--2026-11-08).

## Museum exhibit pickup replacements — 2026-11-08

```sh
python3 tools/check_project.py --syntax scripts/Requiem/scripted_pickup_rules.lua scripts/Requiem/museum_pickup_profiles.lua scripts/Requiem/museum_pickup.lua scripts/Requiem/theft_global.lua scripts/Requiem/theft_chest.lua tools/fixtures/museum_pickup_scripts.lua tools/test_scripted_pickup_rules.lua tools/test_owned_theft.lua tools/test_museum_pickup.lua --test tools/test_scripted_pickup_rules.lua tools/test_museum_pickup.lua tools/test_theft_ledger.lua tools/test_theft_replacements.lua tools/test_theft_confiscation.lua tools/test_container_theft_observer.lua tools/test_book_reader.lua tools/test_book_read_context.lua tools/test_engine_world_tooltips.lua tools/test_inventory_window.lua tools/test_theft_visual.lua tools/test_property_theft_debug.lua tools/test_property_theft_item_loading.lua tools/test_crafting_book_loading.lua tools/test_inventory_drop.lua tools/test_chest_transfer.lua tools/test_chest_player.lua --registrations
```

Museum model reuses the actual GLOBAL theft/witness/receipt owners. Native
insertion is delayed until synchronization, including legal direct activation.
Cover all33 seen/unseen profiles, legal pickup, distinct marked arrivals versus
preexisting legal artifacts, one native insertion for scripted targets, competing
target locks, factory/add/remove failure, changed source/quest/visibility, pending
save cancellation and inserted-lot current-save continuation. Original scripted
Torasa dialogue is not executed or rewritten by this model.

On macOS the fixture reads the installed stock Activation Lua dispatcher;
REQUIEM_NATIVE_ACTIVATION can select its read-only path elsewhere. Its default
MWScript/ActionTake is a poison pill for managed exhibits. Missing external
source skips only this additional integration check, not owned-owner tests.
Full engine/native quest behavior stays UNTESTED. No companion/engine rebuild
or new registration; current profile already reads this core checkout.
[Acceptance](KNOWN_ISSUES.md#museum-exhibit-pickup-replacements--2026-11-08).

## Six reviewed passive script pickups — 2026-11-08

```sh
python3 tools/check_project.py --syntax scripts/Requiem/scripted_pickup_rules.lua scripts/Requiem/theft_global.lua scripts/Requiem/book_read_rules.lua tools/fixtures/passive_pickup_scripts.lua tools/test_scripted_pickup_rules.lua tools/test_owned_theft.lua tools/test_book_read_context.lua tools/test_engine_world_tooltips.lua --test tools/test_scripted_pickup_rules.lua tools/test_owned_theft.lua tools/test_book_read_context.lua tools/test_engine_world_tooltips.lua tools/test_book_reader.lua tools/test_theft_ledger.lua tools/test_theft_replacements.lua tools/test_theft_confiscation.lua tools/test_container_theft_observer.lua tools/test_crafting_book_loading.lua tools/test_inventory_window.lua tools/test_scroll_replacement_rules.lua tools/test_theft_visual.lua tools/test_property_theft_debug.lua tools/test_property_theft_item_loading.lua --registrations
```

The source fixtures are read-only native MWScript snapshots, not replacement
scripts or engine executions. Policy checks six exact item/type/script pairs,
comments/formatting versus changed/absent source, quest globals and cache
invalidation. The actual GLOBAL crime/pickup owner covers seen/unseen, retained
script/local state, duplicate/failed/stale/disabled transfer, notice legal pickup
and F Read, pending current-save cancellation/retry and confirmed provenance.
Actual context/card and existing reader/chest/ledger/observer/inventory consumers
pass. Confirm the shared module belongs to the main package; no registration or
companion generation is added. Native equip events, journal visibility and the
expulsion timer need actual gameplay validation, not a Lua fixture execution.
[Acceptance](KNOWN_ISSUES.md#six-reviewed-passive-script-pickups--2026-11-08).

## Scripted theft audit and magical-scroll reading — 2026-11-08

```sh
python3 tools/audit_scripted_theft.py --config '/Users/aleksey/Library/Preferences/openmw/openmw.cfg' --output docs/audits/scripted_theft
python3 tools/test_audit_scripted_theft.py
python3 tools/check_project.py --syntax scripts/Requiem/book_read_rules.lua scripts/Requiem/book_reader_player.lua scripts/Requiem/theft_global.lua scripts/Requiem/inventory_window.lua tools/test_book_read_context.lua tools/test_book_reader.lua tools/test_owned_theft.lua tools/test_inventory_window.lua --test tools/test_book_read_context.lua tools/test_book_reader.lua tools/test_owned_theft.lua tools/test_inventory_window.lua tools/test_engine_world_tooltips.lua tools/test_scroll_replacement_rules.lua tools/test_crafting_book_loading.lua --registrations
```

Native: magical-scroll hover has pickup without F Read; selecting it from the
inventory readies it for casting, and actual cast/consumption still succeeds.
Public Use or forced native Scroll admission must not display its text or set a
read mark. Check FP/TP, foreign/legal pickup and a plain note, which stays readable.
The audit itself remains read-only. The six reviewed passive pairs now use the
extension above; other candidates need separate adapters and quest tests.
[Scope/results](audits/SCRIPTED_THEFT.md).

## Telvanni Bug Musk — 2026-11-08

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/potion_catalog_content.lua scripts/Requiem/potion_effect_priority_player.lua scripts/Requiem/attribute_disposition_global.lua scripts/Requiem/attribute_effects.lua tools/test_bug_musk_content.lua tools/test_personality_disposition.lua tools/test_potion_effect_priority.lua tools/test_potion_replacements.lua --test tools/test_bug_musk_content.lua tools/test_personality_disposition.lua tools/test_potion_effect_priority.lua tools/test_potion_balance.lua tools/test_potion_replacements.lua tools/test_potion_normalization.lua tools/test_potion_invisibility.lua tools/test_illusion_charm.lua tools/test_creature_resistance_cap.lua tools/test_character_attribute_presentation.lua tools/test_perk_character_model.lua
```

Confirm the real native record has the new30-point/600s effect, not Fortify
Personality; bread is the cooked600s food baseline. Check male/female NPCs,
repeated/batched Use, one icon/timer refreshed to10 minutes, real replies/prices,
current save/load and expiry/removal without changing base relations/Charm.
The normalized native-potion source and public scripted add path must both work.
No addon rebuild is needed. [Current native evidence and fixture limitation](KNOWN_ISSUES.md#telvanni-bug-musk--2026-11-08).

## Casting and Magicka regeneration — 2026-11-08

```sh
python3 tools/check_project.py --syntax scripts/Requiem/casting_controller_player.lua scripts/Requiem/magicka_regen.lua scripts/Requiem/rest_regeneration.lua scripts/Requiem/stats_window_integration.lua tools/test_magicka_casting_regeneration.lua tools/test_casting_menu_input.lua tools/test_character_stats.lua tools/test_restoration_perks.lua tools/test_regeneration_penalties.lua --test tools/test_magicka_casting_regeneration.lua tools/test_casting_menu_input.lua tools/test_character_stats.lua tools/test_restoration_perks.lua tools/test_apparel_regeneration_actors.lua tools/test_regeneration_penalties.lua tools/test_channel_scroll_controller.lua tools/test_channel_item_integration.lua tools/test_actor_targeted_casts.lua
```

The new actual percentage-owner/PLAYER-predicate model covers accepted
preparation/READY/release/channel states, positive percentage bonuses, independent
flat points/s and instant restoration, accumulator reset/no catch-up, rejected/
empty attempts and lingering release labels, Stunted and NPC/biped ownership.
Actual input reset/menu cancellation clears the same gate; RU/EN Statistics
explains zero. Wait/Rest tests include admission before cast cancellation. The
Focused Mind fixture now grants its external bonus only to the intended effect,
rather than also inventing Stunted Magicka on every getEffect request.
[Native checklist](KNOWN_ISSUES.md#casting-and-magicka-regeneration--2026-11-08).

## Alternate world-book Read and reader hints — 2026-11-08

Moving-book action regression (2026-11-08):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/book_read_rules.lua scripts/Requiem/theft_global.lua extras/requiem_engine_ui/scripts/RequiemEngineUI/world_card_model.lua --test tools/test_engine_world_tooltips.lua tools/test_book_read_context.lua tools/test_owned_theft.lua tools/test_book_reader.lua tools/test_crafting_book_loading.lua
python3 tools/test_engine_ui_companion.py
```

Content identity must not depend on temporary enabled/count/container eligibility.
Keep ordinary Take/Steal, conservative F Read, real quest activation and exact
transfer checks. [Native physics replay](KNOWN_ISSUES.md#moving-book-action-flicker--2026-11-08)
remains pending; the simulated temporary-state regression is not native validation.

```sh
python3 tools/check_project.py --syntax scripts/Requiem/book_read_rules.lua scripts/Requiem/context_actions_player.lua scripts/Requiem/book_reader_player.lua scripts/Requiem/theft_global.lua extras/requiem_engine_ui/scripts/RequiemEngineUI/world_card_model.lua tools/test_book_read_context.lua tools/test_book_reader.lua tools/test_owned_theft.lua tools/test_lock_context.lua tools/test_engine_world_tooltips.lua --test tools/test_owned_theft.lua tools/test_crafting_book_loading.lua tools/test_book_reader.lua tools/test_book_read_context.lua tools/test_lock_context.lua tools/test_context_probe_keyboard.lua tools/test_loadout_action_hints.lua tools/test_suns_dusk_world_prompts.lua tools/test_chest_transfer.lua tools/test_chest_player.lua tools/test_inventory_window.lua tools/test_perk_text_layout.lua tools/test_engine_world_tooltips.lua --registrations
```

Native: E picks up a world book/scroll; F reads without moving it or drawing a
weapon. Verify an owned/skill/smithing book, first interaction/load and an altered
aim; only actual reading grants its mark/reward. Then Take through the reader
and check owned detection. Inspect RU/EN keycaps, page ends, carried books,
scroll wheel, held E, quantity/nested menus, move/resize and small viewports.
Check both ordinary OpenMW and the optional world-card companion.
Reader paper must show no Take/Close/page buttons; only book page numbers remain.
Verify mouse clicks on the bottom keycaps still turn pages, Take and Close.
Check E says Steal for protected books/inherited containers and Take for legal,
faction-permitted or quest-released sources; check RU/EN and stale reader replies.
[Pending acceptance](KNOWN_ISSUES.md#familiar-bookscroll-reader-and-owned-theft--2026-11-08).

## Character Birthsign page — 2026-11-08

```sh
python3 tools/check_project.py --syntax scripts/Requiem/birthsign_catalog.lua scripts/Requiem/perk_character_sheet.lua scripts/Requiem/perk_character_model.lua scripts/Requiem/chargen_post_editor.lua --test tools/test_perk_character_model.lua tools/test_perk_constellation_preview.lua tools/test_chargen_sections.lua tools/test_birthsigns.lua tools/test_profile_entry.lua tools/test_native_class_name.lua tools/test_chargen_bridge_stages.lua
```

The actual model/view/catalogue chain covers all13 RU/EN current-native signs,
DDS-first picker parity, native callable localization, no progression/attribute
reads or writes for the selected page, custom/missing signs, long read-only text,
missing art, unchanged-refresh scroll preservation and live attached-element
updates. Check all four tabs and Escape/stale callback cleanup at1600×900,
640×480 and320×300 logical viewports with Retina backing. Existing chargen and
LOAD ability consumers retain their focused regressions. Native rendering/input
acceptance is listed [here](KNOWN_ISSUES.md#character-birthsign-page--2026-11-08).

## Immediate world-book pickup — 2026-11-08

```sh
python3 tools/check_project.py --syntax scripts/Requiem/theft_global.lua scripts/Requiem/theft_player.lua scripts/Requiem/smithing_book_listener.lua tools/test_owned_theft.lua tools/test_crafting_book_loading.lua --test tools/test_owned_theft.lua tools/test_crafting_book_loading.lua tools/test_book_reader.lua tools/test_theft_visual.lua tools/test_theft_ledger.lua tools/test_theft_confiscation.lua tools/test_theft_replacements.lua tools/test_container_theft_observer.lua tools/test_property_theft_debug.lua tools/test_property_theft_item_loading.lua tools/test_chest_transfer.lua tools/test_chest_player.lua tools/test_perk_text_layout.lua tools/test_inventory_window.lua --registrations
```

Native: pick up legal/foreign ordinary book and scroll without opening; check no
read mark, skill-book reward or smithing knowledge. Read from inventory afterward
and verify each reward/mark once. Check first interaction/load, owned detection,
failed/duplicate pickup, placed stacks, sound and special scripted activation.
[Contract](DESIGN/STEALTH.md#books-native-reading-owned-take-and-familiar-pages--2026-11-08).

## Native race entry and optional appearance — 2026-11-08

```sh
python3 tools/build_engine_ui_companion.py --check
python3 tools/test_engine_ui_companion.py
python3 tools/test_native_startup_layouts.py
python3 tools/test_chargen_native_stages.py
python3 tools/build_chargen_name_prompt.py --check
python3 tools/test_native_chargen_host.py
python3 tools/check_project.py --syntax scripts/Requiem/chargen_race_preview.lua scripts/Requiem/native_race_menu.lua scripts/Requiem/chargen_bridge.lua tools/engine_ui_source/chargen_race_preview.lua extras/requiem_engine_ui/scripts/Requiem/chargen_race_preview.lua --test tools/test_native_race_menu.lua tools/test_chargen_race_preview.lua tools/test_engine_ui_companion.lua tools/test_engine_appearance.lua tools/test_chargen_bridge_stages.lua tools/test_chargen_sections.lua tools/test_profile_entry.lua tools/test_native_class_name.lua tools/test_chargen_staged_profile.lua tools/test_chargen_gameplay_progress.lua --registrations
```

The source template is optional-only; the ordinary registered path has no
preview/camera owner. Existing owned dock SCPT handoff bytes are unchanged,
so no localized-addon rebuild or Reqtificator refresh is needed for this task.
[Native acceptance](KNOWN_ISSUES.md#native-race-entry-and-optional-appearance--2026-11-08).

## Owned book Take and familiar reader — 2026-11-08

```sh
python3 tools/check_project.py --syntax scripts/Requiem/book_markup.lua scripts/Requiem/book_reader_player.lua scripts/Requiem/theft_global.lua scripts/Requiem/theft_chest.lua scripts/Requiem/theft_player.lua tools/test_book_reader.lua tools/test_owned_theft.lua tools/test_theft_ledger.lua --test tools/test_book_reader.lua tools/test_owned_theft.lua tools/test_theft_visual.lua tools/test_theft_ledger.lua tools/test_theft_confiscation.lua tools/test_theft_replacements.lua tools/test_container_theft_observer.lua tools/test_property_theft_debug.lua tools/test_property_theft_item_loading.lua tools/test_chest_transfer.lua tools/test_chest_player.lua tools/test_crafting_book_loading.lua tools/test_perk_text_layout.lua tools/test_inventory_window.lua --registrations
```

Native checks: open a world/inventory/skill/smithing book and a scroll, turn pages,
verify marks/reward only once; hold E at activation; read without taking; legal,
noticed/unnoticed and inherited-container Take; close/reopen during preflight,
modal/load, guard fine/jail seizure. Inspect native paper art, long RU/EN text,
images, unusual font overflow and controller/native keyboard focus.
[Contract](DESIGN/UI.md#familiar-book-reader-and-owned-take--2026-11-08).

## Personality disposition curve — 2026-11-08

```sh
python3 tools/build_personality_disposition.py --check
python3 tools/test_personality_disposition_records.py
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/derived_attributes.lua scripts/Requiem/attribute_effects.lua scripts/Requiem/attribute_disposition_global.lua scripts/Requiem/character_attribute_presentation.lua scripts/Requiem/perk_character_model.lua scripts/Requiem/stats_window_integration.lua --test tools/test_personality_disposition.lua tools/test_character_attribute_presentation.lua tools/test_perk_character_model.lua tools/test_character_descriptions.lua tools/test_perk_constellation_preview.lua tools/test_creature_resistance_cap.lua tools/test_daedra_normal_weapons.lua tools/test_illusion_charm.lua tools/test_statistics_combat_breakdown.lua tools/test_character_stats.lua --registrations
```

The builder changes only the owned GMST in all3 addons. The actual attribute
owner/publisher model covers paused updates, new/reactivated NPCs, temporary
attribute changes, independent Charm/base relation, invalid events, save/load
and conflicting settings. The accepted +50-at80 balance follow-up passed four
focused Personality/attribute-presentation/Character/Perks models and syntax of
the balance config plus those four tests. The native multiplier remains0, so
this scalar retune requires no addon rebuild. Earlier isolated native OpenMW
checks with +25-at80 passed real relationship,
whole-point rounding, additive native aggregate Charm, permanent base changes
and actual save/reload. The +50 balance itself has not been retested in-engine.
Remaining native UI/social acceptance and the unrelated
pure-reader fixed-count fixture are listed with the native checks/status:
[Personality](KNOWN_ISSUES.md#personality-disposition-curve--2026-11-08).

## Pure-Lua owned theft — 2026-11-08

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/crime_visual_evidence.lua scripts/Requiem/crime_consequences.lua scripts/Requiem/theft_crime.lua scripts/Requiem/theft_crime_actor.lua scripts/Requiem/theft_global.lua scripts/Requiem/theft_chest.lua scripts/Requiem/theft_player.lua scripts/Requiem/chest_global.lua scripts/Requiem/stealth_observer.lua scripts/Requiem/illusion_crime_actor.lua scripts/Requiem/illusion_crime_global.lua scripts/Requiem/ranged_crime_global.lua scripts/Requiem/ranged_crime_guard.lua --test tools/test_owned_theft.lua tools/test_theft_visual.lua tools/test_chest_transfer.lua tools/test_theft_ledger.lua tools/test_theft_confiscation.lua tools/test_theft_replacements.lua tools/test_container_theft_observer.lua tools/test_property_theft_debug.lua tools/test_property_theft_item_loading.lua tools/test_chest_player.lua tools/test_illusion_crime_witness.lua tools/test_illusion_crime_window.lua tools/test_illusion_fear_crime.lua tools/test_illusion_fear_target_crime.lua tools/test_illusion_frenzy_crime.lua tools/test_ranged_crime_global.lua tools/test_ranged_crime_guard.lua tools/test_ranged_crime_hit.lua tools/test_stealth_native_gate.lua --registrations
```

Native acceptance: noticed/unnoticed ordinary pickup and our chest transfers,
first action after load, paused Take All, owner/guard/follower/sleep, actual arrest,
fine/jail/confiscation, legal/corpse loot and explicit faction ownership. Check
Book/quest/scripted/native-container UI exclusions and unrelated crime behavior.
[Contract/limits](DESIGN/STEALTH.md#owned-crime-witness-detection--2026-11-08).

## Functional descriptions and no selectable Luck — 2026-11-08

```sh
python3 tools/check_project.py --test tools/test_character_descriptions.lua tools/test_character_attribute_presentation.lua tools/test_perk_character_model.lua tools/test_perk_constellation_preview.lua tools/test_class_stat_preview.lua tools/test_chargen_staged_profile.lua tools/test_chargen_sections.lua tools/test_level_xp_debug.lua tools/test_race_presentation.lua tools/test_chargen_race_preview.lua tools/test_character_stats.lua tools/test_profile_entry.lua tools/test_chargen_gameplay_progress.lua tools/test_chargen_bridge_stages.lua tools/test_native_class_name.lua tools/test_stealth_native_gate.lua tools/test_actor_interaction_query.lua
```

Scoped suites pass. The description test executes the19-skill model against
stale native descriptions and checks current RU/EN text plus7 attribute
descriptions/contributions without branding/comparison prose. Consumers cover
7 choices, owner-side Luck rejection, current saves, source-Sneak/native values
and colors, callable localization and existing UI lifecycle. Syntax-check the
changed Lua files. Native fit/acceptance UNTESTED; residual native Luck mechanics
are outside the implemented UI scope. [Status](KNOWN_ISSUES.md#functional-descriptions-and-hidden-luck--2026-11-08).

## Point-blank target channels — 2026-11-07

```sh
python3 tools/check_project.py --syntax scripts/Requiem/elemental_projectile_aim.lua scripts/Requiem/stream_channel.lua scripts/Requiem/elemental_stream_player.lua tools/test_channel_close_contact.lua --test tools/test_channel_close_contact.lua tools/test_elemental_projectile_aim.lua tools/test_casting_muzzle.lua tools/test_targeted_projectile_aim.lua tools/test_destruction_streams.lua tools/test_destruction_adept.lua tools/test_destruction_master.lua tools/test_mysticism_absorb.lua tools/test_staff_emission_aim.lua tools/test_staff_stream_provider.lua tools/test_icewind_prototype.lua tools/test_targeted_projectile_defenses.lua
```

Use actual convex physics rays for a native Kagouti check, including eye AND
palms inside its collider. Confirm one hit/exact Health per paid interval in
FP/TP for Lightning Storm and empowered aimed channels. Also cover an actor
between caster and palm, a reticle hit behind the palm plane, walls on either
side of the contact, piercing, release and unpaid beam refresh. Render bounds
only shortlist; opposed Actor rays must confirm enclosure. Test normal hand
origins and NPC channels without changing release-bolt or staff-tip aim.
[Status and existing fixture failures](KNOWN_ISSUES.md#point-blank-channel-contacts--2026-11-07).

## Lightning Storm casting gesture — 2026-11-07

Use the existing casting builder with authenticated vanilla meshes, then run
`python3 tools/test_lightning_storm_animation.py` plus the socket, glow-clearance
and held-emitter checks below. Scoped Lua consumers: prepared animation,
detection channel, Destruction Master, casting hands/VFX/muzzle, staff stream
and actor-targeted casts. Native-check FP/TP gather, post-gather backswing,
forward stroke and same-timeline hold. [Status](KNOWN_ISSUES.md#lightning-storm-animation--2026-11-07).

## Grounded Fire Storm ritual — 2026-11-07

Rebuild through `tools/build_casting_animation.py AUTHENTICATED_MESHES` and
verify with `--check`. Use `test_casting_animation.py`, `test_casting_socket.py`,
`test_casting_glow_clearance.py`, native `niftest` on all five KFs, and the scoped
Lua prepared/hand/Master/VFX/presentation/NPC/Sound/muzzle models. Fire Storm is
the ordinary two-hand exception with both carried slots empty. Check refusal
before payment and equipment interruption/refund at windup/READY/release on
PLAYER/NPC. Native inspection needs full FP/TP frames and the actual shared
timeline: slow gather, held READY, marker-gated downstroke, fixed root and one
explosion. The asset model also checks nearly straight lowered TP arms away
from the hips, wide lower TP raise before the late chest gather, caster-facing
READY/held palms, wider FP spacing around the glow, smooth palm turns and
finger clearance during the hold. Bound TP elbow width over the full clip and
hold; READY/held elbows need visible space beside the torso. Fire Storm FP
additionally requires6.5 units from the center to finger-segment proxies,
beyond generic bright-core clearance.
TP main/held Hand keys must add zero flexion/sideways fold to native neutral;
the independent FK check keeps palm-forward within6deg of the forearm axis
(native skeleton offsets are2.5–5.5deg). Inspect straight wrists on smooth skins.
Check the closer TP READY/hold reach and inspect the side view for hands/glow
against the chest, including smooth bodies and beast posture. Check READY/held
elbows farther forward and moderately out while retaining lateral bounds and
neutral wrists.
Sample the full main clip at240Hz for both minimum and maximum outward elbow
spacing, including interpolated poses: the former pinch occurred around0.33s
of the1.6s KF and again near0.80s. Inspect these intermediate front/side TP
poses on humanoid and beast rigs, rather than checking only READY/hold.
[Contract/status](DESIGN/CASTING_ANIMATIONS.md#grounded-fire-storm-ritual--2026-11-07).

## First-person casting foreground core — 2026-11-07

```sh
python3 tools/check_project.py --syntax scripts/Requiem/casting_vfx.lua scripts/Requiem/balance_config.lua scripts/Requiem/casting_core_textures.lua tools/test_casting_vfx.lua --test tools/test_casting_vfx.lua tools/test_mage_armor_vfx.lua tools/test_flight_animated_compat.lua tools/test_prepared_animation.lua tools/test_actor_ward_local.lua tools/test_actor_wards.lua tools/test_channel_scroll_integration.lua tools/test_channel_item_integration.lua tools/test_staff_stream_provider.lua tools/test_npc_magic_test_actor.lua tools/test_casting_muzzle.lua tools/test_casting_menu_input.lua --registrations
python3 tools/build_casting_foreground.py /path/to/pinned/vanilla/dds --check
python3 tools/test_casting_foreground.py
niftest -q meshes/requiem/casting_palm_core.nif
niftest -q meshes/requiem/casting_center_core.nif
```

Source DDS basenames/hashes are in `tools/casting_foreground_sources.json`;
extract from Morrowind.bsa read-only. Builder uses standard-library BC2 decoding,
no image dependency, and reads visual values from the central foreground config.
It generates35 RGBA masks, both NIFs and one Lua lookup. Alpha tests must reject
black depth texels, not merely load a valid file. Keep old KF/particle data
unchanged. Native check must inspect overlap before the fingers, not only a
point beside them, plus turning trails, both/right hands, camera/selection and
cancel/channel cleanup. [Status](KNOWN_ISSUES.md#casting-readiness-hand-particles--2026-11-06).

## Readied casting glow / empowered center — 2026-11-06

```sh
python3 tools/check_project.py --syntax scripts/Requiem/casting_vfx.lua scripts/Requiem/casting_muzzle.lua scripts/Requiem/casting_curve_codec.lua scripts/Requiem/casting_controller_player.lua scripts/Requiem/casting_controller_npc.lua scripts/Requiem/cast_animation.lua scripts/Requiem/balance_config.lua scripts/Requiem/casting_emitters.lua --test tools/test_casting_vfx.lua tools/test_casting_muzzle.lua tools/test_prepared_animation.lua tools/test_cast_hands.lua tools/test_cast_finger_idle.lua tools/test_casting_parent_pose.lua tools/test_casting_menu_input.lua tools/test_flight_animated_compat.lua tools/test_actor_wards.lua tools/test_actor_ward_local.lua tools/test_channel_scroll_integration.lua tools/test_channel_item_integration.lua tools/test_npc_magic_test_actor.lua tools/test_mage_armor_vfx.lua tools/test_targeted_projectile_aim.lua --registrations
python3 tools/build_casting_animation.py /path/to/extracted/meshes --check
python3 tools/test_casting_animation.py
python3 tools/test_casting_socket.py
python3 tools/test_casting_glow_clearance.py
python3 tools/test_casting_hold_emitters.py --previous /path/to/pre-change/casting_emitters.lua
python3 tools/build_casting_glow.py /path/to/extracted/hand01.nif --check
niftest -q meshes/requiem/casting_palm_glow.nif
niftest -q meshes/requiem/casting_center_glow.nif
```

Both builders read authenticated vanilla inputs only; glow offsets/socket and
gather fraction come from central `magicCasting.handParticles`. Restart for
five owned BONE fragments; no GLOBAL glow script is registered. The socket
fixture compares dense intermediate FK points and rigid turns; optional
`--previous DIR` requires every old arm/finger track and marker unchanged
(snapshot files named RIG.kf). Check all fragments with native niftest.
Held projectile metadata and default muzzle behavior remain unchanged.
The clearance fixture checks every five-rig READY and85 held-loop samples,
using circular bright-core radius with configured breath and a half-unit finger
proxy. It does not certify all skin meshes or loose particle trajectories.

The actual VFX fixture rejects world-coordinate events and requires one live
center through600 updates, cross-cache adoption, foreign effects and external
clear recovery. Native temporal acceptance must hold a cast and turn/move,
inspect continuous particles/trails, then cancel/release/channel and change
camera/equipment/selection. A static capture alone does not verify continuity.
[Status](KNOWN_ISSUES.md#casting-readiness-hand-particles--2026-11-06).

## Merchant purse consent — 2026-11-06

```sh
python3 tools/check_project.py --syntax scripts/Requiem/trade_player.lua scripts/Requiem/trade_global.lua scripts/Requiem/economy_barter_probe.lua scripts/Requiem/stack_quantity.lua scripts/Requiem/loadout_window_view.lua tools/test_owned_trade.lua tools/test_loadout_window_view.lua --test tools/test_owned_trade.lua tools/test_loadout_window_view.lua tools/test_inventory_window.lua tools/test_inventory_drop.lua tools/test_magic_window_player.lua tools/test_chest_player.lua tools/test_chest_transfer.lua tools/test_pickpocket_context.lua tools/test_guild_fences.lua tools/test_theft_ledger.lua tools/test_daedra_equipment_trade.lua
```

Models cover accepted-before-cap negotiation, transient consent, synchronized
settlement and actual modal input/bounds. Native review remains required for
RU/EN wrapping and physical clicks/keys. No registration or balance edit.

## Optional Sun's Dusk gameplay patch — 2026-11-06

```sh
python3 tools/check_project.py --syntax scripts/Requiem/suns_dusk_compat_player.lua scripts/Requiem/balance_config.lua optional/requiem_suns_dusk/scripts/RequiemSunsDusk/balance_config.lua optional/requiem_suns_dusk/scripts/RequiemSunsDusk/content.lua optional/requiem_suns_dusk/scripts/RequiemSunsDusk/player.lua optional/requiem_suns_dusk/scripts/RequiemSunsDusk/effects.lua optional/requiem_suns_dusk/scripts/RequiemSunsDusk/records.lua tools/test_suns_dusk_gameplay.lua tools/test_suns_dusk_content.lua --test tools/test_suns_dusk_gameplay.lua tools/test_suns_dusk_content.lua tools/test_suns_dusk_world_prompts.lua tools/test_engine_world_tooltips.lua tools/test_lock_context.lua tools/test_alchemy_cooking_keyboard.lua --registrations
python3 tools/test_suns_dusk_package.py --sun-dusk "/path/to/installed/Sun's Dusk"
python3 tools/test_optional_ui_package.py
python3 tools/package_test.py --data-root optional/requiem_suns_dusk --name Requiem_SunsDusk_Compatibility_2026-11-06.zip
```

The optional installed-mod argument only audits source hashes and record IDs;
no external implementation is imported into the patch. The Lua fixture supplies
the engine's __pairs protocol, like the existing potion fixtures. LOAD validates
order using live indexOf, not the early contentFiles.list snapshot. For native
smoke use an isolated profile with actual SD scripts/addon and the patch, plus
a minimal core presentation host. Check358 records, real source handles and
UseItem/onConsume on a new potion copied from sd_waterbottle_template. Full-
profile needs/food/innkeeper/bathing/backpack/weather and current save/load are
separate acceptance checks. Native smoke logs this session:
`/private/tmp/requiem-suns-dusk-native/run.log` (ephemeral local evidence).
[Scope/status](KNOWN_ISSUES.md#optional-suns-dusk-gameplay-patch--2026-11-06).

## Corpse and pocket introduction captions — 2026-11-05

```sh
python3 tools/check_project.py --syntax scripts/Requiem/chest_player.lua scripts/Requiem/pickpocket_player.lua tools/test_chest_player.lua tools/test_pickpocket_context.lua --test tools/test_actor_identity.lua tools/test_chest_player.lua tools/test_pickpocket_context.lua tools/test_chest_transfer.lua
```

The existing chest/pocket fixtures execute the actual common identity owner,
not a separate name mock. Cover unknown/introduced NPCs, death without dialogue,
RU/EN races, reviewed roles, creature/container titles, independent references,
current-save reset and unchanged transfers/menu ownership. Native: replay
screenshots145–146, then a known corpse and pockets before/after dialogue.
[Status and unrelated context-prompt fixture failure](KNOWN_ISSUES.md#npc-name-leak-in-loot-headings--2026-11-05).

## Shield/two-handed equipment replacement — 2026-11-05

```sh
python3 tools/check_project.py --syntax scripts/Requiem/equipment_compatibility.lua scripts/Requiem/bound_shield.lua scripts/Requiem/bound_weapons.lua scripts/Requiem/balance_config.lua scripts/Requiem/equipment_compatibility_test_bootstrap_global.lua tools/test_robe_equipment_compatibility.lua tools/test_daedra_equipment_curse.lua tools/test_bound_scroll_save.lua tools/test_bound_shield_equipment_handoff.lua --test tools/test_robe_equipment_compatibility.lua tools/test_daedra_equipment_curse.lua tools/test_bound_scroll_save.lua tools/test_bound_weapon_equip.lua tools/test_bound_shield_equipment_handoff.lua tools/test_demon_bow_swap.lua tools/test_conjuration_scroll_controller.lua tools/test_favorites_player.lua tools/test_favorites_catalog.lua tools/test_inventory_equipment_metadata.lua
```

Use the actual deferred equipment owner for both PLAYER/NPC and both equip
directions, all seven conflicting weapon types, empty/compatible right hand,
pending/manual changes, retry/current save and composition with robe/Favorites
removals. Combined Bound/compatibility tests cover shield displacement during
pending/guard/settled equipment, ordinary/Demon Bow ammo projection, failed
submission/retry, cancellation, current save/load and pending expiry/recast.
Bound tests also cover the removed shield cast prerequisite and existing lifecycle;
curse checks retain their independent damage/persistence contract. Check both
locales for the removed rejection. No native record rebuild or new registration.
Models do not establish [native inventory/AI/visual acceptance](KNOWN_ISSUES.md#shield-and-two-handed-weapon-replacement--native-validation-2026-11-05).

## Own Guard and animation-only shield bash — 2026-11-05

```sh
python3 tools/check_project.py --syntax scripts/Requiem/guard.lua scripts/Requiem/balance_config.lua scripts/Requiem/combat.lua --test tools/test_guard_animation.lua tools/test_guard_ward_readiness.lua tools/test_unarmed_guard.lua tools/test_shield_guard_powers.lua tools/test_shield_guard_transfer.lua tools/test_blocking_ward.lua tools/test_blocking_ward_sources.lua tools/test_gauntlet_blocking_ward.lua tools/test_actor_ward_local.lua tools/test_charge_controls.lua tools/test_charge_mass.lua tools/test_gameplay_input.lua tools/test_gameplay_hotkey_consumers.lua tools/test_native_knockout.lua tools/test_offhand_throw_preview.lua tools/test_prepared_animation.lua tools/test_cast_weapon_aside.lua tools/test_wards.lua tools/test_actor_wards.lua tools/test_chrysamere_ward.lua tools/test_staff_ward_animation.lua
python3 tools/build_guard_animation.py /path/to/extracted/meshes --check
python3 tools/test_guard_animation.py --meshes /path/to/extracted/meshes
```

The builder reads baked clip timing from `combat.guard.animation`; rebuild after
changing it. For one-handed Guard it also reads the corresponding third-person
`requiem_ground_carry.kf`. After rebuilding a one-hand locomotion donor, rebuild the third-person
empty-hand assets in dependency order. The gait builder uses the standing
fists and fits the right arm to the free-arm swing. Guard reads the resulting
idle and gaits for its raise and release transitions.

```sh
python3 tools/build_boxing_idle.py /path/to/extracted/meshes
python3 tools/build_fist_gaits.py /path/to/extracted/meshes
python3 tools/build_guard_animation.py /path/to/extracted/meshes
```

Shield gait samples use their own approved
arm reference under `docs/assets/shield_ground_20261201/sword_arm_reference`.
After changing a shield gesture, rebuild the shield gait samples with `tools/build_shield_strafe.py --guard-facing`
and the same extracted meshes directory. The one-hand check follows the grip
and upper arm from the drawn stance through Guard and measures the blade in the
actor’s forward frame. The bash checks measure extension, diagonal travel and
shield facing from windup through follow-through on the source and gait poses.
Official inputs/hash checks use the casting builder's three KF
sources plus `xbase_animkna.1st.kf` for native beast FP unarmed stance geometry.
Sword/supported one-hand checks require native `idle1h` left-chain rotations at
every raise/hold/lower key. TP left elbow and wrist must stay below the shoulder
and outside its lateral plane; inspect both side views and an intermediate
raise on smooth male/female and beast bodies. Preserve the beast's native
hunched stance instead of imposing the human wrist height. For the upright
one-handed Guard, measure forward wrist reach and elbow height relative to the shoulder. Check the right wrist's local rotation against the drawn grip on
every key, and the blade angle against the standing ground torso in TP and the
native stance in FP. Inspect raising, holding and lowering from the front and
side on bare bodies with a longsword and a dagger.

FP greatsword/axe support couples the palm to authored enclosing finger curves:
shaft along negative Hand Z at radial(5.72,2.12,0), whole left grasp rolled-35
degrees about it, native axial station retained. Greatsword fingers curl more
tightly than axe/blunt fingers. Check independent per-family rotations and
shaft frame; preserve right hand/weapon, static tracks and all TP resources.
Both the raw reflected grip (penetration) and its uniformly opened correction
(hovering fingers) were rejected; neither matching native armed bones nor the
absence of penetration proves an enclosing grasp.
Optional read-only actual skin checks (local NIF fixtures, not redistributed):

```sh
python3 tools/test_guard_skin_contact.py --body /path/to/de_m.1st.nif --meshes /path/to/extracted/meshes --weapon /path/to/w_battleaxe_iron.nif --shape 'Tri W_BATTLEAXE_IRON 1' --family axe
python3 tools/test_guard_skin_contact.py --body /path/to/de_m.1st.nif --meshes /path/to/extracted/meshes --weapon /path/to/w_iron_claymore.nif --shape 'Tri W_Iron_Claymore 1' --family greatsword
```

The NIF4.0.0.2 checker applies actual bone weights and inverse bind transforms,
then clips finger triangles (including mixed hand/finger borders) against the
convex native grip, with0.01 game-unit numerical contact tolerance. Both FP
resources are checked. Also measure projected root/joints/actual distal-extent
winding around the shaft: axe minimum160 degrees(135 for little finger),
greatsword180(160 for little finger); terminal Hand-local X must be below-0.65
and the nearest distal surface within0.4 unit. These bounds reject a hovering
hand even when every skin triangle clears the wood.
`--animations /path/to/snapshot/Animations` must reject the previous surface-only pose at
index enclosure and the older raw mirror at index penetration. This held-pose
fixture does not certify every mesh, glove, claw or moving transition.
Native start, TP and polearm retain their prior contact rules. Compare all
three TP files byte-for-byte; retain FP right-arm/weapon and unrelated groups.
Native-check real axe/claymore hand contact on smooth/beast meshes in full
window images, not only save-preview thumbnails. Keep one fixed pose through
the capture latency and verify the HUD weapon against its filename. No
third-party body/weapon edits. The upstream [debug screenshot API](https://github.com/OpenMW/openmw/blob/master/files/lua_api/openmw/debug.lua)
is absent from this local engine build. Read-only capture of the known test
PID's window works when that window is available. For an off-screen test
window, send the [native screenshot key](https://openmw.readthedocs.io/en/stable/reference/modding/settings/general.html)
F12 only to that launched PID and collect the new PNG from its isolated
user-data screenshot directory. This captures the engine framebuffer without
engine edits or controlling the user's separate game.

The independent `--meshes` checks compose native torso/neck and own arm tracks:
palms inward, elbows down, weapon axes near horizontal, bounded wrist bend and
supporting elbows below shoulder/grip and preserved native palm-to-shaft
contact. Contact checks allow the supporting hand to roll about the actual
weapon axis; raw relative hand rotation/distance is not the invariant. The
pre-correction polearm must fail the supporting-elbow regression. Native-load all five
`Animations/*/requiem_guard.kf` with `niftest`.
Unarmed finger checks additionally compose each native two-/three-joint chain
in palm space: curl back into the fist, reduce adjacent digit spacing without
crossing, and fold the thumb across the exterior instead of inside or upward.
The thumb base must approach the curled digits and the terminal phalanx lie
along their surface; check both, since tip-only flex leaves the base splayed.
Also bound the thumb above the folded finger surface and relax the pinky's
distal curl relative to the ring finger. TP unarmed elbows must remain on their
own side of the turned shoulder plane; a world-down pole can pull the rear arm
through the chest. Inspect both side views and an intermediate raise, including
female chest meshes. FP arm placement and unrelated families must remain stable.
TP unarmed wrists now require strict Hand/forearm-axis alignment on every
raise/lower key, not the former permissive wrist bound. Reject the preceding
held pose; native-check front/both sides and an intermediate raise. The fist
may tilt with its forearm while retaining inward palms. Both FP resources,
other families, arms/fingers and markers/static transforms must be retained.
For the FP-only spacing refinement, use the existing asset checks and native
stock/Robert's/beast FP review. Compare the three TP files byte-for-byte;
retain FP finger curves, other families, height/depth/palm orientation and
timing. Spacing art values are in the Guard generator, not gameplay balance.
The pre-fix screenshot147 pose must fail contraction. Inspect native FP close
views on stock/Robert's/beast hands; skeleton geometry alone does not prove
contact on every custom mesh or glove. Retain the other families and unarmed
arm curves in a pre-change snapshot comparison.
Sound source/license/hashes are in `THIRD_PARTY_LICENSES/KenneyImpactSounds*`;
package all five files under `Sound/Requiem/Guard`.

Native with N'Garde data/content disabled: raise each Guard tool in FP/TP;
verify lower/interrupt, ordinary/perfect contact audio/recoil, exact held grips,
no camera drift and shield face driven forward on Attack from READY. A held
Use must produce one bash and must not queue a weapon attack after releasing
Guard first. Returning/rebinding must not reopen Perfect. Change viewpoint
while holding and twice during the movement; restore the exact pose/progress.
Check current save/load, incapacitation, equipment/UI cancellation and native
torch priority. Bash remains animation-only: do not add damage/payment/XP or
NPC decisions as part of presentation fixes. Confirm actual camera mode and
active arm owner when saving native capture evidence. Also assert the actor is
grounded and record the native torso group: `idlehh`, `idle1h`, `idle2c` or
`idle2w`. A missing collision floor selects jump poses and invalidates standing
Guard comparison, even when the arm owner is correct. Inspect refined FP/TP
fists and horizontal weapons on stock/smooth/beast bodies; complete equipment,
movement, pitch and transition acceptance remains a separate native check.
For two-hand elbow review, capture both side views as well as front/FP: the
opposite armed forearm can hide the supporting elbow from one side.
The2026-11-06 follow-up must constrain the right elbow too: both elbows below
shoulders/grips for greatsword, axe/blunt and staff/spear on all five rigs.
The prior greatsword/axe pose must fail specifically on the right elbow.
Rolling the armed grip around the real shaft permits lowering it without
losing native grip. The first lowered-elbow candidate still intersects the
chest: the final TP correction intentionally moves/turns both hands and the
weapon in the native chest frame. Sample both upper-arm/forearm segments
against the chest envelope and require that intermediate candidate to fail
specifically on clearance. Keep shaft contact/wrist bounds, fingers/polearm/
unrelated clips and the latest one-hand height edits; both corrected FP files
remain byte-identical during TP clearance work. Inspect front/both TP sides
and a frozen intermediate raise on male/female smooth bodies and a beast.
The envelope is only a regression proxy; native mesh inspection remains
necessary. TP blade direction is checked against the actual shoulder line.
[Recorded scope and pending acceptance](KNOWN_ISSUES.md#own-guard-and-shield-bash--native-acceptance--2026-11-05).

## Reference gestures and channel endpoint — 2026-11-05

The casting commands below also cover `tools/test_cast_weapon_aside.lua`:
normal/empowered channels must pass charge0.65 at positive speed, stop at final
READY0.92, adopt the provider without replay, recover on release and reassert
that exact terminal key after pose loss. Asset tests compare channel and release
pose boundaries and reject crossing gathered wrists. Inspect the numbered
[FP reference set](DESIGN/CASTING_ANIMATIONS.md#skyrim-reference-gestures-and-channel-stroke--2026-11-05)
and selected TP poses on both vanilla and smooth body meshes. Native presentation
checks alone do not establish gameplay payment/provider behavior; include the
existing scroll/item/staff/Ward consumer tests when changing the shared owner.

## Charged release/channel gestures — 2026-11-05

Use the casting/asset checks below; additionally include
`tools/test_release_scroll_controller.lua`, `tools/test_fixed_armor_scrolls.lua`,
`tools/test_illusion_silence_casting.lua`, `tools/test_illusion_sound_casting.lua`
and `tools/test_staff_ward_animation.lua` for marker-gated Quick/source changes.
Syntax-check `scripts/Requiem/staff_test_player.lua` with the other runtime files.
Native: hold normal/empowered Self and aimed spells through READY, then release;
inspect compact hand → stroke → recovery in FP/TP. Quick from Spell and bare
Weapon stance must park the free hand. A channel must already hold its extended
working pose at activation. Check the short ordinary Ward reaches its complete
spread palm, empowered Ward uses both hands, and cancellation before release
does not consume a scroll or commit a reserved spell.

## Left-hand Quick/throw weapon aside and readied particles — 2026-11-05

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/cast_animation.lua scripts/Requiem/channel_animation_player.lua scripts/Requiem/offhand_throw_test_player.lua scripts/Requiem/casting_controller_player.lua scripts/Requiem/casting_vfx.lua --test tools/test_cast_weapon_aside.lua tools/test_cast_hands.lua tools/test_casting_vfx.lua tools/test_prepared_animation.lua tools/test_offhand_throw_timeline.lua tools/test_offhand_throw_preview.lua tools/test_offhand_throw_inventory.lua tools/test_flight_animated_compat.lua
python3 tools/build_casting_animation.py /path/to/extracted/meshes --check
python3 tools/test_casting_animation.py
```

For shared casting changes include the existing scroll/item/staff/Ward consumer
models. Native checks: SFP enabled, OSSC disabled; select Incinerate then draw
magic without Use and lower again. No SFP CastStart should fire. With a sword
drawn, left Quick cast and selected thrown item must retain the exact right
item, park RightArm separately, release once and recover to idle in FP/TP.
Check cancellation/load and different races/body/equipment separately.

## Base Vvardenfell settlement rosters

Build and check the rosters using the base master. To specify a different
installation, add `--master "/path/to/Morrowind.esm" --encoding cp1252`
(or the installation's text encoding). The default resolves the configured
master and reads only that file. Generation updates the per-town Lua data,
optional NPC Schedule patch and separate review register.

```sh
python3 tools/build_settlement_schedules.py --check
python3 tools/build_fort_bed_owners.py --check
python3 tools/check_project.py --test tools/test_bunk_beds.lua
python3 tools/build_ahnassi_invitation.py --check
python3 tools/check_project.py --test tools/test_vvardenfell_schedules.lua tools/test_settlement_night_shelter.lua tools/test_settlement_faction_beds.lua tools/test_settlement_packages.lua tools/test_settlement_schedule.lua tools/test_bedroom_doors.lua tools/test_tavern_seats.lua
```

## Natural furniture motion checks — 2026-11-16

```sh
python3 tools/check_project.py --syntax scripts/Requiem/chair_motion.lua scripts/Requiem/furniture_step.lua scripts/Requiem/chair_step.lua scripts/Requiem/chair_actor.lua scripts/Requiem/bed_approach.lua scripts/Requiem/bed_player.lua scripts/Requiem/night_rest_actor.lua scripts/Requiem/night_rest_global.lua scripts/Requiem/balance_config.lua --test tools/test_player_bed_approach.lua tools/test_player_bed_admission.lua tools/test_night_rest.lua tools/test_chair_placement.lua tools/test_seat_clearance.lua tools/test_chair_reservations.lua tools/test_player_chair_controls.lua tools/test_tavern_seats.lua
python3 tools/build_bed_animation.py /path/to/extracted/meshes --check
python3 tools/build_chair_animation.py /path/to/extracted/meshes --check --side-study tools/animation_assets/furniture_study/side_table_v3_runtime_trial.json
python3 tools/build_cushion_animation.py /path/to/extracted/meshes --check
python3 tools/build_bed_stride.py /path/to/extracted/meshes --check
python3 tools/test_chair_pose.py
python3 tools/test_bed_stride.py
python3 tools/test_furniture_footplants.py --report /private/tmp/furniture-footplants.json
python3 tools/check_project.py --test tools/test_furniture_bridge.lua
python3 tools/test_furniture_curves.py --report /private/tmp/furniture-curves.json
python3 tools/test_cushion_pose.py --report /private/tmp/cushion-floor-plants.json
```

The cushion builder uses Python with NumPy and SciPy. Its default `--pose pose2`
reproduces the shipped banks. Use `--pose pose3` or `--pose idle` with
`--output-root /private/tmp/cushion-trial` to bake a separate pair of banks.
Point `test_cushion_pose.py --assets` at that root to check floor support
and the two knee hinges. The source names, FBX hashes and 30 Hz sampled
inputs are in `tools/animation_assets/cushion_seats/`. To regenerate a source,
run Blender in background mode with `--python tools/import_mixamo_motion.py --
--motion-kind furniture --source <fbx> --output <work-directory>`. Each preset
uses the resulting `motion.npz` and the common source skeleton.

The FK audit honours each native controller's cyclic limb period; only pelvis
support translation is stored across all corrected clips. Compare all14 bed
directional groups on both rigs, plus front/left/right chair35 and corrected65.
Bone-segment separation supplements unclothed native observation; it is not a
mesh collision certificate. Rebuild placed-audit poses after KF changes.

The foot-plant audit additionally measures actual FK support displacement and
floor/anatomical-side clearance in eight horizontal directions on both rigs.
Use `--assets /path/to/pre-change/Animations` for the old-glide negative control.
The bridge model exercises refusal of unsafe origins and48 native-float clock
pace cases. These checks supplement, rather than replace, a moving native
review of the walk-to-animation gap and its initial blend.

For a fresh, isolated native profile with current Cities content/assets, remove
gameplay omwscripts and register only the following opt-in review manifest:

```text
GLOBAL: tools/furniture_motion_review_global.lua
GLOBAL: scripts/Requiem/night_rest_global.lua
CUSTOM: tools/furniture_motion_review_actor.lua
PLAYER: tools/furniture_motion_review_player.lua
```

It disables six Council Club residents only in that disposable new game and
creates temporary bed/open-chair/open-bench fixtures alongside dining chair0x3210.
For bench cases it hides the dining group only in that disposable game. The
beast dining-chair case starts at the supported flank; a farther admission
that returned no-local-fit is recorded separately, not counted as approach PASS.
Eight cases use ordinary/beast rigs, actual local/global owners, undressed
bodies, per-frame KF/root logs and grounded exit confirmation. F6 pauses or
continues, F7 toggles pose checkpoints, F8 goes to the next case; J+number+Enter
selects one, R repeats. Advance/repeat only after FM_DONE to avoid abandoning
an active owner. Enable F7 before a new case to inspect every checkpoint; use
native F12 for images (it also continues a held checkpoint). Record blocked admission as blocked, never as animation
PASS; geometry and normal PLAYER UI permissions need separate acceptance.

For transfer continuity set the opt-in global fixture's `measureTransfers=true`
in the isolated copy before launch. Its PLAYER observer uses actual rendering
rays against the actor, at the physical transfer and short surrounding window.
Use an isolated Video framerate limit60 for bounded scan cost. Never substitute
KF/root clocks or static checkpoints for this check. After a full restart with
the generated sidecars, collect all eight scenes; compare an old-rule recording
that reproduces both pop directions:

```sh
python3 tools/test_furniture_transition_render.py --before docs/assets/furniture_motion_20261116/render-before.txt --after docs/assets/furniture_motion_20261116/render-after.txt --output /private/tmp/furniture-render-check.json
```

Every neutral `requiem_chair_step*.kf` must have its own zero-blend YAML. OpenMW
loads a destination source's sidecar, so a wildcard in another KF's config is
insufficient. See the [OpenMW blending format](https://openmw.readthedocs.io/en/openmw-0.51.0/reference/modding/animation-blending.html).

Do not use this profile with normal saves/settings.
[Design and limits](DESIGN/NPC_AI.md#natural-furniture-motion--2026-11-16).

For actual gap traversal, the opt-in `inspectAlignment`/`continueOnScreenshot`
flags select F12/N sequences. Near-zero world scale does not itself certify
the KF clock is frozen; retain the per-frame native clock and exclude a drifted
capture. `reviewStrideSpeed` is an actor-local isolated-review override, not a
game setting. Reset it to nil for completion, pace and transfer acceptance.

For floor cushions set `cushionsOnly=true` in the isolated fixture copy. Its
first four cases exercise square/round pads on both rigs; six more cases must
refuse tilted pads, a tiny gold piece and a static cushion stack. F7 includes
the seated pose and cushion-specific entry/rise checkpoints. Enable transfer
measurement only for the final uninterrupted run, with checkpoints disabled.
The Nov17 foot-support regression measures actual shipped-KF FK, including
controller cycles and reach limits. Use `--assets /path/to/old/Animations` for
the unsupported/sliding-rise negative control; continuity alone is insufficient.

```sh
python3 tools/check_project.py --syntax scripts/Requiem/cushion_motion.lua scripts/Requiem/chair_motion.lua scripts/Requiem/chair_actor.lua scripts/Requiem/balance_config.lua --test tools/test_cushion_seating.lua tools/test_seat_clearance.lua tools/test_chair_placement.lua tools/test_chair_reservations.lua tools/test_player_chair_controls.lua --registrations
python3 tools/test_furniture_transition_render.py --cases 4 --after /path/to/cushion-run.log --output /private/tmp/cushion-render.json
```

For the actual PLAYER chair lifecycle set `playerSeatOnly=true` and
`measureTransfers=true` in the isolated GLOBAL fixture copy, start directly in
`Balmora, Lucky Lockup` (the refs must be loaded at fixture initialization), and
replace its PLAYER observer registration with:

```text
PLAYER: tools/furniture_player_review_rest.lua
PLAYER: tools/furniture_player_review.lua
```

This uses the production PLAYER `onFrame` owner on placed0x2419/0x241a, each
from both sides, with2-unit rendering rays. The rest stub supplies only the
property cancellation interface; this profile does not test gameplay rest
permission, UI or save/load. The QA modules capture `print` before lazy UI
imports, so the Requiem debug gate cannot silently suppress later cases.
The support-specific negative control must show both a secondary physical lift
and the rendered pop; neutral placement is tested independently of authored gait:

```sh
python3 tools/test_furniture_transition_render.py --cases 4 --scan-step 2 --support-before docs/assets/chair_support_20261116/render-before.txt --after docs/assets/chair_support_20261116/render-after.txt --output /private/tmp/player-chair-support.json
```

For actual PLAYER cushion cycles enable both `playerSeatOnly` and
`cushionsOnly`, use the same PLAYER wrapper/rest stub and start in
`Balmora, Council Club`. This selects only two admitted square/round scenes,
does not create the overlapping open-chair fixture, and leaves the six refusal
cases to the NPC fixture. Check2 cycles/4 transfers with `--cases 2 --scan-step 2`.

## Sleep anatomy, pillow support and transfer frames — 2026-11-20

For a read-only frame audit of the installed ordinary-bed supine→prone roll,
run `tools/audit_sleep_roll.py --output /private/tmp/bed-roll-audit`, then the
same command with `--contacts-only`. It samples cyclic tracks at60Hz on
ordinary Robert, writes30Hz renderer inputs and checks nonadjacent forearm/
chest/head/neck triangle crossings. Reuse the existing offline renderer on
its four output directories. Numeric speed/contact reports are diagnostics,
not anatomical acceptance. [Rejected baseline](assets/sleep_roll_frame_audit_20261121/README.md)
and [installed correction/evidence](assets/sleep_roll_fix_20261121/README.md).

For the whole supine entry with the actual bed/floor, add `--variant 2
--phase entry --start 0 --end 4.8 --full-bed --render-fps 12`. Use `--phase rest`
for a loop or `--phase rise` for the reverse; times are relative to that phase.
The original default remains the ordinary prone roll3.2–6.4s. The broader
[current-motion review](assets/bed_motion_review_20261121/README.md) contains
both entry choices/rest loops and actual-owner approach evidence. Its edge-entry
refinement is now installed; rest/approach acting remain proposals.

For the2026-11-22 trunk/first-leg/pillow staging correction:

```sh
python3 tools/test_bed_prone_mount.py --assets Animations --before /path/to/pre-trunk/Animations --report /private/tmp/bed-prone-mount.json
```

Use this970-group preservation window for the current combined rest/mount
change. It retains582 complete other groups and every supine rest loop. Check
both Robert bodies/sides for trunk bend, first-leg axial turn/hip swing, settled
Head/pillow contact, elbow flex, prior palm/floor-foot overlap, unchanged supine
rest and reverse rise. The preceding bank must reproduce the reported defects.
Retain the structural/80-tier checks and the roll regression without its older
narrow `--before` scope. `audit_contacts(output, hand_pairs=True)` checks hands,
forearms, torso/Head and opposing legs; visual pose acceptance is separate.
[Installed correction and exact scope](assets/bed_trunk_refinement_20261122/README.md).

For the subsequent ordinary lowpillow edge-entry refinement, use a pre-task
snapshot of both complete animation directories:

```sh
python3 tools/test_bed_entry_refinement.py --assets Animations --before /path/to/pre-entry/Animations --report /private/tmp/bed-entry-check.json
```

This checks the actual packed palm/last-floor-foot overlap, reverse rise,
all unrelated/rest knots and both late transitions from3.1s. It accounts
separately for the existing one-unit presentation settling when measuring
authoring sole drift, and retains the actual packed floor gap in the report.
The prior bank must fail the contact-order check. Use this broader388-group
preservation fixture for entry changes; the older roll fixture's optional
`--before` intentionally allows only the194 prone roll groups.
[Installed entry evidence and scope](assets/bed_entry_refinement_20261121/README.md).

For the subsequent supine-rest change, use the wider preservation fixture:

```sh
python3 tools/test_sleep_rest_refinement.py --assets Animations --before /path/to/pre-rest/Animations --rejected-assets /path/to/rejected-hip/Animations --report /private/tmp/supine-rest-check.json
```

It checks the quieter/narrower supported rest, original-rest and rejected-hip
controls, unchanged prone tracks/early supine entry through2.7s, the prior palm/
floor-foot support and reverse rise. The old entry fixture's complete late-
transition preservation check is intentionally superseded for the supine choice.
The authoring fitter retains the unrefined supine reference in memory for the
prone roll; only the supine entry settles to the refined loop. Run the ordinary
prepare/build commands with `--support lowpillow` / `--bank requiem_bed_lowpillow.kf`.
The read-only `audit_contacts(output, hand_pairs=True)` also checks hands versus
each other and Chest/Groin surfaces. Its default remains the prior roll scope.
[Rest refinement evidence](assets/supine_rest_refinement_20261121/README.md).

`tools/test_sleep_roll.py --output /private/tmp/sleep-roll-check` checks the
installed ordinary lowpillow roll against unchanged Robert skins. Optional
`--before /path/to/pre-edit/Animations` verifies unaffected knots/reversed rise;
`--rejected-assets /path/to/known-bad/Animations` must reproduce both thigh twist
and unsupported hip/chest. Use `--assets` for a staged bank. It checks both
directions at60Hz and opposing-leg/forearm versus torso/head triangles at30Hz.
Review the97 rendered poses as well; numerical passes do not certify acting.

2026-11-21 full ordinary-bed pillow rollout: use the original vanilla pillow at80% Z,
unchanged XY/UV. Source NIFs and masters stay read-only. The authoring profile
is `tools/animation_assets/furniture_study/bed_pillows_v1.json`; exact references
and removal IDs are reviewed there. Do not replace this whitelist with a
radius-only deletion. `build_bed_pillows.py` preserves existing addon records,
bed permissions/transforms and original NIF collision/material blocks, and
adds model aliases to the existing bed surface table. It writes the measured
support hull used by the existing fitter. Run its staged build before fitting.

```sh
python3 tools/build_bed_pillows.py --sources /path/to/extracted/vanilla --output /private/tmp/bed-pillow-candidate --report /private/tmp/bed-pillow-build.json
python3 tools/bed_sleep_study.py --prepare --support lowpillow --meshes /path/to/extracted/vanilla
python3 tools/build_bed_animation.py /path/to/extracted/vanilla --bank requiem_bed_lowpillow.kf --output-root /private/tmp/bed-pillow-candidate/Animations
python3 tools/test_sleep_variants.py --before Animations --assets /private/tmp/bed-pillow-candidate/Animations --bank requiem_bed_lowpillow.kf --report /private/tmp/bed-pillow-bank.json
python3 tools/test_bed_pillows.py --root /private/tmp/bed-pillow-candidate --sources /path/to/extracted/vanilla --before /path/to/prior-addon-snapshot --assets /private/tmp/bed-pillow-candidate/Animations --report /private/tmp/bed-pillow-contacts.json
python3 tools/prepare_bed_pillow_review.py --candidate /private/tmp/bed-pillow-candidate --output /private/tmp/bed-pillow-view --side
```

Extract all35 configured source bed NIFs, `misc_com_pillow_01.nif`, `xbase_anim.kf`
and `xbase_animkna.kf` from Morrowind.bsa with the standard bsatool. The staged
viewer uses a fresh world and ordinary female/male Robert, omitting optional
Requiem Visuals BODY overrides; it never writes normal settings/saves. N/B
changes the configured placed berths, R changes actor, V view, P motion phase.
It can request live rest loops and waits for equipment/body reconstruction;
an active group name alone is not native pose proof. No diagnostic is added
to the gameplay manifest. Full appearance acceptance is still manual.

Mesh/fitting commands require the existing NumPy/SciPy authoring environment;
standard `build_requiem_cities.py` remains pure Python. The full plan includes
698 beds and surveyed loose-pillow transforms, with one explicit buried-pillow
exception and four collector-stock relocations. Rebuild from the installed
state as well as the initial source state: deleted local Cities references
must retain authoring identity through the plan. Cities uses the shared pure
native-record helper and keeps its master list. Source ACTI IDs normally keep
their scripts; baked reverse aliases carry `fixedHead` to avoid double180°.

The automatic native viewer samples every source model/head-end/bunk tier
with empty furniture and both ordinary-Robert loop choices, and asserts all
planned native models/deletions. `--only-ref plugin:hex` selects follow-ups.
It does not certify full PLAYER/NPC entry/rise or native save reload.

```sh
python3 tools/prepare_bed_pillow_rollout_review.py --candidate /private/tmp/bed-pillow-candidate --output /private/tmp/bed-pillow-rollout-view
```

Install only the reviewed model/record whitelist through the builder's
`--output /absolute/repository/root --install`; deliver the additional KF,
zero-blend YAML and trial receipts on both rigs. Do not overwrite the existing
`requiem_bed.kf`: support profiles declare their target bank, and the default
builder still assembles only its original flat/canopy profiles. No save-format
change or old-save import. [Current rollout evidence and scope](assets/bed_pillows_20261121/rollout/README.md).

V5 extends the existing recipe/builder with flat and raised-canopy support.
Positive canopy corrections use central `nightRest.pillowContactStepUnits=1`;
the builder reads that same scalar from `balance_config.lua`. Other beds keep
5-unit tiers. Non-five-unit support also needs matching height-only groups in
`requiem_stride_{bed,ground,high,climb}.kf`; the existing stride generator adds
these without changing its gait. `append_pillow_support` can extend current
owned banks while preserving every old key/cycle. Keep their zero-blend sidecars.
The bed banks contain2278 groups/rig; source sleep RNG remains two choices. Regenerate source poses before assembling banks as below. Review
unmodified Robert with the actual native static head attachment and the measured
canopy fixture in `assets/sleep_motion_20261120/checks/v5/canopy-scene.json`.
The runtime owner/model selector, current save and transfer-frame tests are
still required; no old-save migration or circulation audit is part of this pass.

```sh
python3 tools/test_sleep_rest_support.py --assets /path/to/candidate/Animations --rejected-assets /path/to/v4/Animations --report /private/tmp/sleep-rest-support.json
python3 tools/test_sleep_support_tiers.py --assets /path/to/candidate/Animations --report /private/tmp/sleep-tiers.json
python3 tools/test_bed_stride_support.py --before /path/to/pre-extension/Animations --assets /path/to/candidate/Animations --report /private/tmp/sleep-stride-support.json
```

The rest fixture requires positive skin clearance and bounded hip/head/lower-leg
bearing, recording the prone chest gap separately; it is not a force simulation.
The skin triangle fixture reads the actual cyclic bank directly, without a
second flattening interpolation, and includes the raised cushion and both
support profiles. Use `--support-offset 58` for the native fine tier. The
`test_sleep_support_tiers.py` fixture compares all80 positive canopy tiers on
both rigs with the same unshifted whole-body motion. Continuity covers
entry/rest/rise and separately limits rest jitter.
The v4 bank is the floating-hip / unsupported-pillow negative control. Preserve
source loop knot times; re-sampling onto `ceil(float32 duration*FPS)` intervals
can reintroduce contact failures between fitted keys.

Use the existing animation authoring environment with NumPy/SciPy/Pillow;
the commands below assume that environment is active.

`bed_sleep_study.py --prepare` deterministically fits the retained imported
loops and full-body transition exports; it does not regenerate diffusion or
edit SDK/body dependencies. The prone source first lies supine, then rolls.
Ordinary-bed clocks are6.4s /4.8s; loops remain6.866667s /1.7s. The central8s
rise watchdog must exceed the longest rise. The existing authoring recipe,
measured mount references, actual head-support geometry and source receipts
are under `docs/assets/sleep_motion_20261120`.

The v3 ordinary-bed entry fits geometric support before local limb clearance.
Both choices use `sharedEntrySource`; the supine clock stops that source before
its roll and blends to the retained supine goal. `bedSupport` and per-choice
`support` hold authoring values. No runtime owner/episode/transfer changes are
needed. Prepare all rest goals before fitting entries. Use original Robert,
not the fitted visual-body test. Numerical passes do not establish weight or
native artistic acceptance; do visual review before exhaustive path checks.

```sh
python3 tools/bed_sleep_study.py --prepare --meshes /path/to/extracted/meshes
python3 tools/build_bed_animation.py /path/to/extracted/meshes --baseline --output-root /private/tmp/sleep-baseline
python3 tools/build_bed_animation.py /path/to/extracted/meshes --check
python3 tools/test_sleep_variants.py --before /private/tmp/sleep-baseline --report /private/tmp/sleep-structure.json
python3 tools/test_sleep_motion_continuity.py --report /private/tmp/sleep-continuity.json
python3 tools/test_bed_weight_transfer.py --assets Animations --rejected-assets /path/to/rejected-v2/Animations --report /private/tmp/sleep-support.json
python3 tools/test_bed_mount_blend.py
python3 tools/test_sleep_anatomy.py --report /private/tmp/sleep-anatomy.json
python3 tools/test_sleep_head_arms.py --native-skeletons /path/to/extracted/meshes --rejected-assets /path/to/rejected-v3/Animations --report /private/tmp/sleep-head-arms.json
python3 tools/test_bed_sleep_study.py --body female --family bed --family ground --family highbed --family climbbed --frames 49 --report /private/tmp/sleep-female.json
python3 tools/test_bed_sleep_study.py --body male --frames 49 --report /private/tmp/sleep-male.json
python3 tools/test_bed_stride.py
python3 tools/check_project.py --syntax scripts/Requiem/furniture_step.lua scripts/Requiem/balance_config.lua scripts/Requiem/bed_motion.lua scripts/Requiem/bed_player.lua scripts/Requiem/night_rest_actor.lua --test tools/test_bed_transfer_frames.lua tools/test_furniture_bridge.lua tools/test_night_rest.lua tools/test_player_bed_approach.lua tools/test_player_bed_admission.lua tools/test_shared_beds.lua tools/test_bunk_beds.lua tools/test_bedroom_doors.lua tools/test_property_rest.lua tools/test_illusion_nightmare.lua tools/test_property_watch.lua
```

The head/arm fixture also needs read-only extracted `xbase_anim.nif` and
`xbase_animkna.nif`. It independently compares their static `Head` transforms
with the stored reference and rejects the old translation-only preview.
Generate a preview body through `bed_sleep_study.attach_head` and the current
`head_support_reference.json`; older temporary preview-body JSONs are invalid.
Head parts bind through the static attachment, not directly in world coordinates.
Do not rotate the game head to compensate for a broken preview.

The native transfer comparator consumes the original four-case Robert fixture:

```sh
python3 tools/test_bed_transfer_native.py --before /path/to/old-native.log --after /path/to/fixed-native.log --assets /path/to/the-banks-used-by-those-runs --report /private/tmp/bed-transfer.json
```

It reconstructs zero-blend cue/commit boundaries only. Later blended walking
cannot be certified by sampling just its active KF. The retained standing-reference JSON records the old bed clock markers and
standing geometry; neutral-bank hashes must still match. This lets the
comparator inspect those original endpoints after the revised bed clock has
changed. A different native fixture needs its own standing reference.
The contact fixture includes an actual vanilla head and measured common-bed03
mattress bounds; it does not certify every placed replacement or raised pillow.
Full restart is required for changed KF banks. Native fixtures remain
unregistered in production. [Evidence and pending checks](assets/sleep_motion_20261120/README.md).

## Sleep furniture and NPC wake checks — 2026-11-04

```sh
python3 tools/check_project.py --syntax scripts/Requiem/furniture_hints.lua scripts/Requiem/bed_player.lua scripts/Requiem/chair_actor.lua optional/requiem_hud/scripts/RequiemHUD/player_hud.lua --test tools/test_loadout_action_hints.lua tools/test_player_bed_admission.lua tools/test_player_bed_approach.lua tools/test_chair_reservations.lua tools/test_player_hud.lua
python3 tools/check_project.py --syntax scripts/Requiem/bed_approach.lua scripts/Requiem/bed_motion.lua scripts/Requiem/bed_surfaces.lua scripts/Requiem/bed_player.lua scripts/Requiem/night_rest_actor.lua scripts/Requiem/night_rest_global.lua scripts/Requiem/stealth_observer.lua --test tools/test_player_bed_approach.lua tools/test_night_rest.lua tools/test_npc_greeting.lua tools/test_illusion_nightmare.lua tools/test_illusion_nightmare_delivery.lua tools/test_property_watch.lua --registrations
python3 tools/build_bed_animation.py /path/to/extracted/meshes --check
python3 tools/build_bed_stride.py /path/to/extracted/meshes --check
python3 tools/test_bed_stride.py
python3 tools/build_chair_animation.py /path/to/extracted/meshes --check --side-study tools/animation_assets/furniture_study/side_table_v3_runtime_trial.json
python3 tools/test_chair_pose.py
python3 tools/build_sleep_hammocks.py --check
```

Native checks include entering Teruise’s house after bedtime, crouched and
running approaches to two assigned sleepers with opposite hearing policies,
ordinary hits during sleep and during the rise, a current save on a bedroll,
and actual player rest in a ship’s elevated hammock. Check the resting torso
against actor collision, both sides, race height, the hours menu, return
aisle and previous camera. [Furniture design](DESIGN/NPC_AI.md#shared-bed-movements-and-player-rest).

2026-11-07 HUD refinement: native follow-up should check no resource/selection
meters during entry/rest/rise, immediate restore on finish/refusal, persistent
RU/EN bottom controls only in stable lying/seated poses, rebound Wait/Activate,
orbit, hidden HUD, menus, combat interruption and current load. The shared hint
renderer models cover1280/640/320 logical widths; font fit still needs native
acceptance. No other HUD element or native rest permission is changed.

## Exterior-only discovery and NPC identity checks — 2026-11-04

```sh
python3 tools/check_project.py --syntax scripts/Requiem/actor_identity_player.lua scripts/Requiem/balance_config.lua extras/requiem_engine_ui/scripts/RequiemEngineUI/location_discovery.lua --test tools/test_actor_identity.lua tools/test_location_discovery.lua tools/test_engine_world_tooltips.lua tools/test_enemy_health_hud.lua
python3 tools/test_engine_ui_companion.py
```

Identity tests execute the common owner, including RU/EN roles, named guards,
respawn/duplicate controls, exact-name matching, real Dialogue admission and
reference/current-save isolation. A read-only audit also ran15 actual official
NPC records through that owner: Imperial/chargen/house/royal/company/Skaal guards
and ordinators retain titles; Falx Carius, three named guard variants and Fargoth
remain hidden before introductions. Runtime native display replay is pending.
Discovery tests make audio and heading translation fail, require two layout
children (name/separator), ignore interiors and cancel exterior pending state
on entering them. Existing fade/current-save behavior remains covered.

## World verbs, primary rows and discovery-banner checks — 2026-11-03

```sh
python3 tools/check_project.py --syntax scripts/Requiem/context_ui.lua scripts/Requiem/balance_config.lua extras/requiem_engine_ui/scripts/RequiemEngineUI/world_card_model.lua extras/requiem_engine_ui/scripts/RequiemEngineUI/world_tooltips.lua extras/requiem_engine_ui/scripts/RequiemEngineUI/location_discovery.lua extras/requiem_engine_ui/scripts/Requiem/chargen_race_preview.lua --test tools/test_engine_world_tooltips.lua tools/test_suns_dusk_world_prompts.lua tools/test_lock_context.lua tools/test_location_discovery.lua tools/test_context_probe_keyboard.lua tools/test_skill_progress_hud.lua --registrations
python3 tools/test_engine_ui_companion.py
```

Regenerate the overlay with tools/build_engine_ui_companion.py after builder
changes. The existing PLAYER saves locationDiscovery and routes update/load/
inactive, without a new registration. Sound skillraise resolves in the official
Morrowind master to Fx/inter/levelUP.wav; reference the record, do not copy audio.
Native RU visual inspection used an isolated minimal fixture (replace=content
with official masters and one test PLAYER) because startup editors obstructed
the broad fixture. Only that test process extended duration to120s. Production
config remains4.5s; normal progression readiness is still required. No user
profile edits. Native full-profile and subjective audio acceptance pending.

## Shared charge-card checks — 2026-11-03

```sh
python3 tools/check_project.py --syntax scripts/Requiem/item_charge_presentation.lua scripts/Requiem/item_detail_card.lua scripts/Requiem/item_picker_ui.lua scripts/Requiem/inventory_catalog.lua scripts/Requiem/inventory_window_details.lua scripts/Requiem/loadout_window_view.lua scripts/Requiem/enchanting_player.lua --test tools/test_inventory_charge_preview.lua tools/test_item_charge_presentation.lua tools/test_item_detail_charge.lua tools/test_loadout_window_view.lua tools/test_inventory_window.lua tools/test_staff_enchanting_ui.lua
```

2026-11-08 reading-space/Magic/frame refinement:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/item_picker_ui.lua scripts/Requiem/item_detail_card.lua scripts/Requiem/loadout_window_view.lua scripts/Requiem/exchange_panes.lua scripts/Requiem/magic_window_player.lua scripts/Requiem/smithing_crafting_ui.lua scripts/Requiem/smithing_upgrade.lua scripts/Requiem/alchemy_mvp_player.lua scripts/Requiem/enchanting_player.lua scripts/Requiem/cooking_player.lua tools/test_loadout_window_view.lua tools/test_item_detail_charge.lua tools/test_magic_window_player.lua tools/test_smithing_keyboard_navigation.lua tools/test_alchemy_cooking_keyboard.lua tools/test_enchant_spell_keyboard.lua tools/test_staff_enchanting_ui.lua tools/test_crafting_availability_ui.lua --test tools/test_smithing_keyboard_navigation.lua tools/test_alchemy_cooking_keyboard.lua tools/test_loadout_window_view.lua tools/test_magic_window_player.lua tools/test_item_detail_charge.lua tools/test_enchant_spell_keyboard.lua tools/test_item_charge_presentation.lua tools/test_crafting_availability_ui.lua tools/test_smithing_weapon_summary.lua tools/test_inventory_window.lua tools/test_inventory_charge_preview.lua tools/test_item_picker_keyboard.lua tools/test_disenchant_layout.lua --registrations
```

PASS:13 actual-consumer/card/quote models,18 syntax targets and244 packaged paths.
Card tests use the current Wraithguard profile plus its actual display-only
reflection summary: eleven facts and title fit the reduced232px/650px reference.
A Sunder-style charged sample fits too, while compact/long cards retain scroll
access. Check the complete HUD frame/track/highlight and5px inset payment math,
exact fractional/depleted/unknown costs, lazy Magic forwarding and no bars on
scrolls/spells/powers. Actual crafting/Alchemy/enchanting builders retain their
viewport bounds, resized geometry, inputs, selection secrecy and transactions.
Native font/scroll appearance remains a
[manual check](KNOWN_ISSUES.md#shared-item-cards-and-alchemy-entry--2026-11-02).

The card quotes existing charge owners without paying or changing records.
The view signature includes the selected quote independently of effect prose.
Unknown native prices retain the pool without an estimated payment segment.

## Center HUD artwork — 2026-11-03

Generate the optional dot reticle, minimal eye states and curved Ward-meter
textures with Node and sharp:

```sh
node tools/hud/build.cjs
python3 tools/check_project.py --syntax scripts/Requiem/sneak_eye_hud.lua scripts/Requiem/ward_power_hud.lua optional/requiem_hud/scripts/RequiemHUD/player_hud.lua --test tools/test_sneak_eye.lua tools/test_ward_power_hud.lua tools/test_player_hud.lua
```

The native reticle and styled eye share one centered dot texture. The eye's
separate dot widget keeps its size while the eyelids open. The optional style
interface leaves awareness and Ward Power with their current core owners.
Use the existing Ward, staff and blocking-item models to check source parity.
Native smoke scenarios exercise rendering with scripted power snapshots.
Actual combat and item depletion/recovery remain separate gameplay checks.

## Magic icon artwork

Edit the original 48-unit silhouettes in `tools/magic_icons/glyphs.svg` and the visual assignments in `tools/magic_icons/catalog.tsv`. Full-field drawings from the approved atlas live in `tools/magic_icons/reviewed.svg`. The six shared school emblems live in `tools/magic_icons/schools.svg`. The same builder generates their white tab DDS files under `textures/Requiem/ui/categories`; the Python category builder owns the other categories. Its symbols use the atlas framing, with a shared cut for broken motifs and rank diamonds added by the builder. Each row specifies a school palette, motif, optional inset glyph and rank diamonds. Elemental Destruction uses `destruction.fire`, `destruction.shock` or `destruction.frost` in the palette column. The school still determines the game path. The final columns list effect IDs, spell IDs and any vanilla VFS paths that use the design. Blank markers are intentionally absent. With Node and the sharp package available, run:

```sh
node tools/magic_icons/build.cjs
node tools/magic_icons/build.cjs --check
python3 tools/build_loadout_category_icons.py --check
python3 tools/check_project.py --test tools/test_magic_icons.lua
```

The builder's `potion.*` pigments and `potionFamilies` select24 resource/poison/
skill/resistance variants, including native Fortify Skill. Magic and Poison
resistance use the approved explicit lilac/turquoise pigments. The three
resistance pigments alias the existing `destruction.fire/frost/shock` values.
Keys are complete motifs
(subject plus secondary mark) so Fortify Skill's `scroll_up` is selected without
coloring Drain/Damage Skill or attribute glyphs. `tools/magic_icons/potions.lua` lists five audited direct spell
equivalents, reading actual alchemy IDs and public catalog schools. The builder
uses their real artwork tone for five further rankless variants and records
`potionSpellSources`. Never infer a counterpart from native school metadata
or overwrite the explicit resource/coating/skill/resistance choices. Poison
resistance no longer uses the spell-derived color. `potionByIcon` maps neutral
source glyphs to these files; measured bounds keep existing composition.
`potion_icon.forEffects` alone selects the bottle variants, leaving school and
active-effect palettes independent.

Poison variants are neutral source masks (`potion.poison=neutral`). Generated
`potionTints='coating'` entries make the shared overlay apply the original
weapon-coating RGB multiplier to both poison and weapon badges. Do not bake
green into those masks as well; that would tint twice and change the color.
To check their consumers, also run:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/potion_icon.lua scripts/Requiem/magic_icon_catalog.lua tools/test_magic_icons.lua tools/test_inventory_window.lua tools/test_alchemy_cooking_keyboard.lua --test tools/test_magic_icons.lua tools/test_inventory_window.lua tools/test_alchemy_cooking_keyboard.lua tools/test_loadout_window_view.lua tools/test_favorites_catalog.lua tools/test_magic_window_player.lua tools/test_player_hud.lua tools/test_item_picker_keyboard.lua tools/test_item_detail_charge.lua
```

A catalogue subject ending in _summoned keeps the underlying glyph or reviewed drawing and places the item or creature portrait in front of the shared bound_equipment_gate symbol from reviewed.svg. The common transform positions the foreground silhouette at the lower right. This composition uses one opaque pigment for both layers and a transparent separator; it also applies to native bound-equipment aliases. Other uses of the base glyph keep their existing artwork.

A subject ending in `_protection` puts its base glyph or reviewed drawing in
front of the shared `protection_shield` at the lower right with a transparent
separator. `_cleansed` clips the base into the common dissolving motif;
`_cleansed_touch` adds exactly one shared palm. Their inset mark must be `-`.
All use the existing reviewed framing/rank renderer, `purifyVisible`,
`cureFragments` and `cureTouchPalm` definitions. The `elements` glyph combines
fire/frost/shock for the existing all-element damage reduction. Keep these
families in the shared builder rather than duplicating compound drawings per
spell. Ordinary resistance and independent less-damage effects can share art
without merging their gameplay identities or UI rows.

The builder also emits one neutral rankless PNG per motif and a lookup from the colored texture paths, including stock aliases. Active-effect aliases in `scripts/Requiem/magic_icons.lua` connect distinct records representing the same outcome. The generated images and Lua index ship in the ordinary data root. The builder does not read or edit installed game assets.

Scroll inventory art is also built here. `tools/magic_icons/scrolls.lua` exports
the real declared scroll/alias catalogue and the four native movement effects
from `channel_scroll_rules`; Node invokes the existing Python/LuaJIT runner.
Keep Python3 and the project LuaJIT runtime available alongside Node/sharp.
The generated `scrolls` index maps216 BOOK identities to85 composite PNGs in
`icons/Requiem/scrolls`. Fixed armor uses the rankless colored Mage Armor shield.
`scroll.png` is the unchanged32px native background decoded from
Morrowind.bsa's `icons/m/tx_scroll_open_01.dds` (the native BOOK ITEX uses `.tga`).
All129 approved native magical BOOKs use that same image. Build composites
with transparent padding and the original parchment behind the colored glyph.
Trim the glyph margins and preserve its aspect/rank marks, fitting it within
76px and anchoring it1px from the right and3px from the bottom of the128px canvas, with a thin
dark edge. This placement keeps the symbol clear of the scroll's centre.
Never overwrite shared spell/effect textures or installed assets.

Those composites are now the native square-widget fallback. Requiem rows and
cards share `potion_icon.base/effects/overlay` with bottles: `scroll_base.png`
is the same enlarged parchment alone and generated `scrollGlyphs` maps each
owned identity to its colored source. Recognize the actual composite BOOK icon
before splitting it; preserve another winning icon. The foreground starts at
58% of base width and is at most62.5% of base size. Scroll effect arrays set
`reservedSlots=1`, overriding the default three-slot bottle alignment; renderers
reserve the returned width before the name. Keep these fractions in the common
overlay, not individual inventory/Magic/Favorites renderers.

The approved miscellaneous-effect family also lives in `reviewed.svg` and
`catalog.tsv`, using the existing reviewed renderer. Keep heavy armor distinct
from unarmored protection, combat Fatigue economy from ordinary movement, and
`sketch_block_health_absorb` from ordinary native Health absorption. Generic
weapon/armor/hand glyphs remain unchanged for unrelated consumers. The shared
catalogue supplies the matching rankless neutral artwork to HUD, effect rows,
item/potion badges and crafting. Validate consumers with:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/magic_icon_catalog.lua tools/test_magic_icons.lua --test tools/test_magic_icons.lua tools/test_player_hud.lua tools/test_magic_window_player.lua tools/test_loadout_window_view.lua tools/test_alchemy_cooking_keyboard.lua
```

Alteration's `sketch_levitation` and `sketch_feather` contain the approved
wings/quill. `sketch_mage_armor` references the shared `protectionShield`
definition as a large bare shield across all three ranks and native custom
effects. `protection_shield` references that same definition for named-threat
compositions, whose corner glyphs remain separate. `sketch_light` and `sketch_light_target`
reference the shared `lightSun` definition; the latter scales it and adds the
approved flight trail. Native Light aliases use the same plain sun. Keep the
generic `sun`, `armor` and `wing` glyphs unchanged for unrelated consumers.

`sketch_muffle` is the approved boot/feather and `sketch_sound` the ringing
bell. Their symbols serve ranked spells and matching rankless effects.
The targeted Illusion Calm/Fear/Frenzy/Sleep symbols use their full-size
primary silhouette without a range arrow; Touch and mass compositions keep
their own artwork. Do not change the generic `feet`, `bell` or `target`
glyphs to update these reviewed Illusion motifs.

The eleven `sketch_detect_*` symbols share `detectionEye` from the reviewed
SVG definitions. Their framing uses the approved `-4 -3 56 62` viewBox;
the same geometry serves ranked Mysticism spells, rankless stock DDS aliases
and neutral active effects. Keep the inner category drawings in those symbols.

The two `sketch_*_intervention` symbols keep the approved tall emblem
coordinates in `reviewed.svg`. Their viewBoxes and rank-diamond placement
are defined by `reviewedFrames` in the existing builder. Rankless native and
neutral variants reuse those frames without adding the spell's diamonds.

Ward and Mirror share `arcaneWardShield` in the reviewed SVG definitions and
`wardFrame` in the builder's existing `reviewedFrames`. The Mirror symbol
adds the approved reflected-projectile paths and a transparent separating gap.
The generic `ward` glyph remains available to other shield-related motifs.

`sketch_telekinesis` is the approved side-view palm and floating cube.
Its frame and two spell-rank diamonds are defined in `reviewedFrames`;
the same symbol serves native, item and neutral effect variants.

The approved paired Magicka waves are `magickaResource` and the two Fatigue
chevrons are `fatigueResource` in the reviewed SVG definitions. Restore,
regeneration and maximum-resource compositions share their resource definition;
Absorb Magicka also references `magickaResource`. Keep their approved modifiers,
rank marks and palettes when updating either shared base drawing.

## Full combat-card suppression checks — 2026-11-02

```sh
python3 tools/check_project.py --syntax extras/requiem_engine_ui/scripts/RequiemEngineUI/world_card_model.lua extras/requiem_engine_ui/scripts/RequiemEngineUI/world_tooltips.lua --test tools/test_engine_world_tooltips.lua tools/test_suns_dusk_world_prompts.lua tools/test_enemy_health_hud.lua
python3 tools/test_engine_ui_companion.py
```

Test the actual controller with unknown/quiet/combat/dead actor replies. Entire
layout destruction must bypass passive grace, keep polling and renew native/
core caption suppression. Quiet/dead recovery, known-name persistence, stale
responses and ordinary same-actor focus grace remain covered. No native change
or HP bar. Refresh both expanded companions and restart; native replay pending.

## Plain activation and combat-aware card checks — 2026-11-02

```sh
python3 tools/check_project.py --syntax scripts/Requiem/context_ui.lua scripts/Requiem/suns_dusk_world_prompts.lua scripts/Requiem/actor_inspector.lua scripts/Requiem/balance_config.lua extras/requiem_engine_ui/scripts/RequiemEngineUI/world_card_model.lua extras/requiem_engine_ui/scripts/RequiemEngineUI/world_tooltips.lua extras/requiem_engine_ui/scripts/Requiem/chargen_race_preview.lua --test tools/test_actor_interaction_query.lua tools/test_suns_dusk_world_prompts.lua tools/test_engine_world_tooltips.lua tools/test_lock_context.lua tools/test_context_probe_keyboard.lua --registrations
python3 tools/test_engine_ui_companion.py
```

After builder edits run python3 tools/build_engine_ui_companion.py. The generated
existing PLAYER owner must forward RequiemActorInteractionState exactly once;
main core source/registration stay independent. Refresh both expanded companions,
including that generated overlay, alongside the unchanged binaries. The actual
actor-inspector test checks all Combat opponents and no debug snapshot work for
interactionOnly; the card test checks unknown/expiry/old-target/load replies.
Native replay remains pending: plain water text, additional F/R, NPC combat with
player/third party and post-combat Talk/corpse Search. No engine build required.

## Sun’s Dusk refill prompt checks — 2026-11-02

```sh
python3 tools/check_project.py --syntax scripts/Requiem/suns_dusk_world_prompts.lua extras/requiem_engine_ui/scripts/RequiemEngineUI/world_card_model.lua --test tools/test_suns_dusk_world_prompts.lua tools/test_engine_world_tooltips.lua --registrations
```

The adapter test uses the actual public-descriptor wrapper for the well
provider, tests water qualities and original native Activate, then invokes the
actual world-card model for an unnamed/named source. It rejects customContent,
unknown liquids and competing keys without hiding the original popup. No extra
provider query/input dispatch. Native well refill and appearance remain pending.

## World-card hide grace and localized-door checks — 2026-11-02

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua extras/requiem_engine_ui/scripts/RequiemEngineUI/world_selection.lua extras/requiem_engine_ui/scripts/RequiemEngineUI/world_card_model.lua extras/requiem_engine_ui/scripts/RequiemEngineUI/world_tooltips.lua --test tools/test_world_selection.lua tools/test_engine_world_tooltips.lua tools/test_suns_dusk_world_prompts.lua --registrations
python3 tools/test_engine_ui_companion.py
```

No engine changes: retain the signed five-patch world_selection_v1 binary.
Refresh expanded companions from extras/requiem_engine_ui; no ZIP required.
Tests run the actual common card owner: real-time grace with no self-renewal,
immediate new target and pickup/menu/cell/load cleanup, stripped native/F/R
hints and survival lease, destination displayName RU/EN/fallback, selector with
UI creation forbidden. Public Cell.displayName implementation and official
morrowind.cel are the source of translated door labels; do not rewrite CELL IDs.
Native replay after this follow-up is still pending in both camera modes.

## Assisted selection and keycap checks — 2026-11-02

```sh
python3 tools/check_project.py --syntax scripts/Requiem/context_ui.lua scripts/Requiem/balance_config.lua scripts/Requiem/world_focus.lua scripts/Requiem/context_actions_player.lua scripts/Requiem/suns_dusk_compat_player.lua extras/requiem_engine_ui/scripts/RequiemEngineUI/world_selection.lua extras/requiem_engine_ui/scripts/RequiemEngineUI/world_tooltips.lua --test tools/test_world_selection.lua tools/test_suns_dusk_world_prompts.lua tools/test_engine_world_tooltips.lua tools/test_lock_context.lua tools/test_context_probe_keyboard.lua tools/test_enemy_health_hud.lua tools/test_pickpocket_context.lua --registrations
python3 tools/test_openmw_world_selection_patch.py
python3 tools/test_openmw_world_tooltips_patch.py
python3 tools/test_build_openmw_chargen_test.py
python3 tools/test_package_openmw_chargen_test.py
python3 tools/test_engine_ui_companion.py
```

The build helper now authenticates16 upstream files and accepts exact prefixes
0–5 of five patches. The fifth scopes a two-frame viewport lease to native HUD
focus and Player activation; the compiled contract test proves RAII restoration
and expiry, while source proof retains spell/range/GUI paths. Full engine
Release was built separately under /private/tmp/requiem-openmw-chargen-test.
Package without --zip unless an archive is explicitly requested. Use the new
world_selection_v1 expanded app and its RequiemEngineUI/Launch UI Test.command.
Copy current extras/requiem_engine_ui into the expanded distribution after Lua
changes. Main package must exclude extras and include the own key-frame asset.

Native fixture uses isolated config/user-data and only owned temporary scripts.
After bypassing chargen, explicitly EnableInventoryMenu: otherwise native
pickup is correctly blocked despite an observed activation event. No production
permission bypass. The native smoke observed off-center basin/coin selection,
ordinary Space pickup/focus cleanup, SD R, matching F/R and Esc hiding. Capture
pixel projections normalized by physical ui.screenSize, not assumed0..1 values.
Keep broad family/camera/load/EN/full-bath acceptance pending.

## Guild fence referrals and trade — 2026-11-02

Follow-up coverage after user correction: the bridge must not have an automatic
UiModeChanged topic-teaching hook. Native proof reviews16 INFOs, rejects the
removed `req_fence_pelagiad_intro` and references to it, and leaves original
recruitment INFO1537992043127627951 untouched. The one original Drelasa reply
changes NAME only, without PC-name/rank placeholders; all its native conditions
remain. Coalesce same-topic headers. Read screenshot112 as pre-fix evidence,
not post-fix acceptance. Removing the rejected owned content is not save migration.

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/guild_fence_rules.lua scripts/Requiem/guild_fences_player.lua scripts/Requiem/trade_rules.lua scripts/Requiem/trade_player.lua scripts/Requiem/trade_global.lua scripts/Requiem/economy_restock_global.lua scripts/Requiem/economy_barter_probe.lua scripts/Requiem/inventory_extender_integration.lua tools/test_guild_fences.lua tools/test_guild_fence_legacy.lua --test tools/test_guild_fences.lua tools/test_guild_fence_legacy.lua tools/test_owned_trade.lua tools/test_daedra_equipment_trade.lua tools/test_theft_ledger.lua tools/test_dialogue_service_policy.lua --registrations
python3 -m py_compile tools/build_guild_fences.py tools/test_guild_fences_native.py
python3 tools/test_guild_fences_native.py
python3 tools/build_guild_fences.py --check
```

To regenerate authored dialogue run `python3 tools/build_guild_fences.py`. It
reads central public ranks/profile IDs, authenticates original NPC/faction
identities and adds only owned DIAL/INFO records. Never rewrite NPC service
bits, AI, inventory, appearance or source masters. The native proof verifies
rank-minus-one INFO encoding, Journal/PcExpelled conditions, completed saved
referrals, city-only leader/journal hints, exact informants and contact responses,
RU/EN in-world speech, all unrelated records and repeated-build idempotence.

The Lua tests run actual common trade/settlement and dialogue owners. Include
rank alone, wrong-town referral, no perk, native nonmerchant targets, all sale
categories, stolen Skooma/sugar, final revocation and exact response identities.
Run actual wallet functions for initial zero-gold fences, spending, current
saved state, no reopen refill and normal24h reset. The optional IE test invokes
actual filter/final acceptance/claim-cleanup closures through their production
owners. Do not replace this with forged perk flags.

After native generation refresh the ready Reqtificator with its recorded
explicit `--source` inputs; prove all equipment payloads/generated Lua unchanged
before updating master sizes/fingerprints, then check with the same inputs.
Keep installed configuration untouched. Full restart/native acceptance is still
required for dialogue ordering, drugs in inventory, real trade and RU/EN saves;
record parsing is not native compiler/gameplay validation. The broader chest
confiscation fixture blocker is recorded in KNOWN_ISSUES.
[Contract](DESIGN/ECONOMY.md#thieves-guild-fences-and-city-referrals--2026-11-02).

## Sun’s Dusk presentation adapter checks — 2026-11-01

Run `python3 tools/check_project.py --syntax scripts/Requiem/suns_dusk_world_prompts.lua scripts/Requiem/suns_dusk_compat_player.lua scripts/Requiem/context_actions_player.lua scripts/Requiem/context_ui.lua scripts/Requiem/balance_config.lua extras/requiem_engine_ui/scripts/RequiemEngineUI/world_tooltips.lua --test tools/test_suns_dusk_world_prompts.lua tools/test_engine_world_tooltips.lua tools/test_lock_context.lua tools/test_context_probe_keyboard.lua tools/test_pickpocket_context.lua --registrations`
and `python3 tools/test_engine_ui_companion.py`.
The dedicated model loads the actual registered adapter without I.SunsDusk.
Temporary native fixture: /private/tmp/requiem-suns-dusk-prompts-native; actual
Sun’s Dusk modules plus isolated config/user-data. Core startup editors alone
are bypassed. Spawn p_cure_blight_s and sd_wash_basin_red; camera selects the
potion then basin after physical F consumption. No fixture module is shipped.
Do not claim a complete introduction, bathing or full native save/load test.
See [compatibility boundary](DESIGN/COMPATIBILITY.md#optional-suns-dusk-world-prompts--2026-11-01).

## Side-by-side inventories — 2026-11-01

The shared-view quantity-button regression invokes `mouseClick()` without
arguments, matching OpenMW's native callback. Do not fabricate a button payload
for those clicks. After restart, physically click plus, minus, Cancel and Confirm
in a stack picker and check the new log for nil-event warnings. Press/drag
events still carry their own pointer payload.

```sh
python3 tools/check_project.py --test tools/test_loadout_window_view.lua tools/test_inventory_window.lua tools/test_owned_trade.lua tools/test_pickpocket_context.lua tools/test_chest_player.lua tools/test_chest_transfer.lua tools/test_container_theft_observer.lua tools/test_theft_ledger.lua tools/test_theft_confiscation.lua --registrations
python3 tools/test_requiem_native_theme.py
```

In a fresh game or after loading, open and close personal Inventory before
examining the first chest. It should show both Requiem tables. Repeat after
leaving a trade. Select Barter in ordinary Dialogue and watch the transition
through the first visible frame, including the return to Dialogue on close.

Select goods on both sides of a single offer. Verify each incoming line appears
at the top of the opposite table with exchange arrows and one quantity suffix.
Return part of a line before accepting. Check that a merchant who refuses keys
and gold lists neither and that the net payment matches the delivered stacks.
Try Ctrl+Enter on an empty pane. Only the Offer hint or plain R should submit.
Check held opening/repeated R, GUI-consumed input and modifier rejection;
Ctrl+Space must no longer submit.
At Drelasa's counter inspect Cyrodiilic Brandy. Verify that its price and last
alcohol effect are legible together at normal size. In a compact panel scroll
a longer card to each end without changing the selected row.
Use A/D and Left/Right to skip gray tabs and cross at the adjoining populated
edges. Check that only the player has a Favorites icon.
Approach a living NPC from behind, inspect a player item, take an eligible NPC
item and step out of reach. Open an ordinary chest and check both category
strips, deposit, single/stack withdrawal and Take All. In an owned chest,
deposit an equipped weapon and part of an equipped ammunition stack. Verify
the weapon slot empties and the remaining ammunition stays equipped. Take
one item with Ctrl+E, then use the slider for a partial withdrawal. Check
Backspace cancels without a transfer. Use Shift+E for the remaining stack and
R for Take All. Compare the red hand on an owned chest and a pocket
with a free chest. Inspect the stolen count after merging with legal copies.
Check bounty with and without a
witness, then pay a guard and verify the stolen quantity in the evidence
chest, the remaining legal copies and the cleared claims. Repeat with the
jail response. With E bound to Activate, hold the physical key to open a
crate, release it, select an equipped shirt on the left and press E again.
Verify one transfer, an empty shirt slot and both tables still open. Take the
shirt back from the right with E. Sample Container, Inventory, Stats, Map
and Magic throughout. A direct call to the table's key handler bypasses
OpenMW's native Enter processing. Repeat with physical Activate at low FPS and
sample the native panels at render time. Exercise an ordinary static crate,
a locked container and a corpse independently. [Test status](KNOWN_ISSUES.md#side-by-side-inventories--2026-11-01).

## Physical action hints across owned menus — 2026-11-06

```sh
python3 tools/check_project.py --test tools/test_loadout_action_hints.lua tools/test_loadout_window_view.lua tools/test_context_probe_keyboard.lua tools/test_perk_constellation_preview.lua tools/test_perk_owner_integration.lua tools/test_perk_character_model.lua tools/test_favorites_menu.lua tools/test_requiem_ui_navigation.lua
python3 tools/check_project.py --test tools/test_alchemy_cooking_keyboard.lua tools/test_smithing_keyboard_navigation.lua tools/test_teleport_keyboard_navigation.lua tools/test_spell_buying.lua tools/test_inventory_smithing_menu.lua tools/test_crafting_availability_ui.lua tools/test_staff_enchanting_ui.lua tools/test_enchant_spell_keyboard.lua tools/test_disenchant_layout.lua tools/test_chargen_sections.lua tools/test_starting_spell_ui.lua tools/test_chargen_bridge_stages.lua
```

Native acceptance remains separate. Press each shown key with the pointer away
from the footer; include Perks E/C/Space, rewards R/E, chargen R/E/Backspace,
craft E and Enchanting Learn→Confirm with E held across the transition. Verify
disabled/stale/mandatory/foreign-focus guards, layers above fullscreen shields,
RU/EN readability and complete strip space at actual GUI scale. Unbound/click-only
controls must not show a fabricated Mouse Left keycap. The native UI API queues
[layer insertion and element creation](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwlua/uibindings.cpp#L121-L156);
the pending-insertion model prevents duplicate layer requests before a flush.

## Screen-bottom inventory actions — 2026-11-06

```sh
python3 tools/check_project.py --syntax scripts/Requiem/loadout_action_hints.lua scripts/Requiem/loadout_window_view.lua scripts/Requiem/loadout_window_host.lua scripts/Requiem/window_placement.lua scripts/Requiem/exchange_panes.lua scripts/Requiem/inventory_window.lua scripts/Requiem/magic_window_player.lua tools/test_loadout_action_hints.lua tools/test_loadout_window_view.lua --test tools/test_loadout_action_hints.lua tools/test_loadout_window_view.lua tools/test_inventory_window.lua tools/test_magic_window_player.lua tools/test_owned_trade.lua tools/test_chest_player.lua tools/test_pickpocket_context.lua tools/test_loadout_favorite_shortcut.lua tools/test_inventory_preview.lua tools/test_item_picker_keyboard.lua tools/test_alchemy_cooking_keyboard.lua tools/test_smithing_keyboard_navigation.lua
```

Native acceptance is separate: check the bottom-centered strip and full-width
details in RU/EN Inventory/Magic/paired inventories, Favorite rebinding/fallback,
H Hide/Restore, Ctrl/Shift stack clicks, quantity/payment dialogs, reopening and
drag/resize at actual GUI scale. Keep the full hint strip plus margin below
panels; verify no transient native window or orphaned hint surface on close.

## Personal inventory and magic tables — 2026-10-31

```sh
python3 tools/check_project.py --test tools/test_loadout_window_view.lua tools/test_item_picker_keyboard.lua tools/test_inventory_window.lua tools/test_inventory_drop.lua tools/test_inventory_preview.lua tools/test_magic_window_player.lua tools/test_loadout_favorite_shortcut.lua tools/test_favorites_menu.lua tools/test_smithing_weapon_summary.lua tools/test_requiem_ui_settings.lua tools/test_favorites_catalog.lua tools/test_spell_presentation.lua
python3 tools/build_loadout_category_icons.py --check
```

The models check ascending and descending numeric sorting, Cyrillic names,
missing cells, selection across sorting, compact column pages, tab hit targets,
favorite key reassignment, exact-instance marks, equipped stripes and click/E
activation after hovering. Check stack names at counts one and two, equipment
cards without durability and scrolls across all Magic tabs. The icon generator
produces the category icons shared with Favorites and the red-hand mask used in the item tables.
For an engine check, hover a different dagger or spell, click, then switch
again with E. Verify the stripe independently of the highlighted row. Drop
one arrow with Ctrl+R, several with the R slider and the rest with Shift+R.
Check the carried count and the world count after each drop.
Exercise W/S row selection and A/D category switches while suppressing direct
key events and providing the held key state. Also verify ordinary arrow input,
an empty filter with no action buttons and Type sorting in both directions
under Weapons and Apparel. For camera handoff, enter from first and third person,
then close Inventory or switch to the journal. Compare the projection of a
stationary world point before, during and after using a potion with Consuming
Animated enabled in unpaused Interface. Check the whole standing body fits in
the area beside the panel. Compare the opening camera height with the standing
actor's height. Hold the cursor at each screen edge and move it inward. Check
opposite directions, a stationary view after leaving an edge, a fresh front
view after reopening and ordinary window dragging and resizing. An equipped
or readied entry should have its normal detail title and still show its stripe.
For the Inventory footer, equip armor, change the player’s gold and add or drop
an item. Compare the displayed totals with physical defense, the trade wallet
and carry data, also with an empty inventory. At minimum size check the footer against
the description, action buttons and resize grip.

## Floating window controls — 2026-10-31

```sh
python3 tools/check_project.py --test tools/test_loadout_window_view.lua tools/test_favorites_menu.lua tools/test_alchemy_cooking_keyboard.lua tools/test_smithing_keyboard_navigation.lua tools/test_staff_enchanting_ui.lua tools/test_spell_buying.lua tools/test_teleport_keyboard_navigation.lua tools/test_context_probe_keyboard.lua tools/test_lockpick_keyboard_navigation.lua tools/test_chargen_sections.lua tools/test_chargen_race_preview.lua tools/test_starting_spell_ui.lua
python3 tools/test_requiem_native_theme.py
```

The menu tests drive the real title and grip callbacks with modeled input.
In a restarted OpenMW profile, also drag with the mouse, resize a main panel and
its tools independently, close and reopen both, then change UI scale. Verify that
the selected item, scrollbar and action buttons remain usable.

## Owned inventory, magic and trade — 2026-10-31

```sh
python3 tools/check_project.py --syntax scripts/Requiem/loadout_window_view.lua scripts/Requiem/loadout_window_host.lua scripts/Requiem/inventory_window.lua scripts/Requiem/inventory_window_details.lua scripts/Requiem/magic_window_player.lua scripts/Requiem/trade_rules.lua scripts/Requiem/trade_player.lua scripts/Requiem/trade_global.lua scripts/Requiem/theft_player.lua scripts/Requiem/theft_global.lua scripts/Requiem/container_theft_observer.lua --test tools/test_inventory_window.lua tools/test_magic_window_player.lua tools/test_owned_trade.lua tools/test_container_theft_observer.lua --registrations
python3 tools/check_project.py --test tools/test_loadout_window_view.lua tools/test_favorites_catalog.lua tools/test_favorites_player.lua tools/test_requiem_ui_navigation.lua tools/test_pickpocket_context.lua tools/test_pickpocket_prompt.lua
python3 tools/check_project.py --test tools/test_theft_ledger.lua tools/test_theft_replacements.lua tools/test_theft_confiscation.lua tools/test_potion_normalization.lua tools/test_weapon_poison.lua
```

The shared view fixture checks title dragging, resizing by the corner,
independent geometry, viewport changes during a drag and reopening. It also
checks held opening keys, stale mouse events, live
refresh while paused and scrolling to either end of the description. Compact
320×240 and 400×280 logical viewports keep the status and action buttons clear
of the detail pane. The inventory fixture exercises use/equip/off-hand/scroll and
drop actions, empty filters, per-character pins, verified restacks and stale handles. The passive
chest fixture runs the actual observer against split/merge, Take All, direct
open, close, mismatched quantities and different item properties. The ledger
fixtures cover per-victim claims, legal copies, committed record replacements
and current-save replay. The confiscation fixture models stock guard responses,
prison destinations, native transfers and separately confirmed Requiem moves. Model
results and a registration scan are separate from
[native acceptance](KNOWN_ISSUES.md#owned-inventory-magic-and-trade--2026-10-31).

## Victim-side ranged crime — 2026-10-31

```sh
python3 tools/check_project.py --syntax scripts/Requiem/combat.lua scripts/Requiem/balance_config.lua scripts/Requiem/marksman_perk_bridge_global.lua scripts/Requiem/stealth_observer.lua scripts/Requiem/ranged_crime_hit.lua scripts/Requiem/ranged_crime_guard.lua scripts/Requiem/ranged_crime_reporters.lua scripts/Requiem/ranged_crime_global.lua tools/test_ranged_crime_hit.lua tools/test_ranged_crime_guard.lua tools/test_ranged_crime_global.lua --test tools/test_ranged_crime_hit.lua tools/test_ranged_crime_guard.lua tools/test_ranged_crime_global.lua tools/test_marksman_perk_actor.lua tools/test_visual_confirmation.lua tools/test_illusion_crime_witness.lua
```

The victim model enters via the actual contact/final-damage hooks. The guard
model checks impact geometry, eligibility and pursuit, and the Marksman host
model checks native/fallback accounting, two witnesses/victims, conflicting
and cumulative damage, encounter closure, current saves and payment. Also
verify the adjacent Marksman, observer and Illusion witness owners. No new
registration. These checks do not establish in-game guard navigation or arrest
dialogue. [Native retest](KNOWN_ISSUES.md#distant-ranged-crime-misses-guards-near-the-victim--2026-10-31).

## Skill progress and notification — 2026-10-31

```sh
python3 tools/check_project.py --syntax scripts/Requiem/resource_meter.lua scripts/Requiem/skill_progress_hud.lua scripts/Requiem/balance_config.lua optional/requiem_hud/scripts/RequiemHUD/hud_view.lua --test tools/test_skill_progress_hud.lua tools/test_player_hud.lua tools/test_enemy_health_hud.lua
python3 tools/check_project.py --syntax scripts/Requiem/perk_constellation_preview.lua scripts/Requiem/skill_progress_hud.lua scripts/Requiem/balance_config.lua tools/test_perk_constellation_preview.lua tools/test_skill_progress_hud.lua --test tools/test_perk_constellation_preview.lua tools/test_perk_constellation_model.lua tools/test_perk_constellation_geometry.lua tools/test_skill_progress_hud.lua
```

Scoped runs TESTED / PASS. Menu models cover all 19 bars, canonical aliases,
owner-provided fractions/XP, cap 100+, zero, invalid/missing/throwing data, in-place
refresh/scroll preservation, hidden-modal suppression and small/logical/Retina
geometry. Notification models cover real RU/EN strings/callable localization,
logical geometry, base-only 5Hz scans, chargen and load baselines, replacing
increases, resize and frame-driven real-time fade while gameplay is paused.
The latest upper-center model also requires a transparent Widget with only the
skill name/current value and shared XP meter: no broad panel, increased/character
level labels or exact XP figures. Check the new height82 and relativeY0.16
against logical Notification dimensions and retained meter/timing behavior.
The width refinement also checks identical resource-width sizing at logical
640/800/960/1024/1600/3840, centering under the independently sized title and
root growth for wide meters. The actual player HUD retains its original width.
These do not replace [native visual acceptance](KNOWN_ISSUES.md#skill-progress-and-notification--2026-10-31).

The2026-11-08 Perks character-level meter additionally uses the actual shared
resource_meter in the preview fixture. Its cases check scaled bronze frame,
inset empty/partial/full fill and highlight, in-place refresh, logical Retina
sizes640–2560 and Character overlay hiding; existing19-skill bar cases still
pass unchanged. Scoped preview/model/geometry suites and both changed Lua syntax
targets PASS. [Native appearance remains UNTESTED](KNOWN_ISSUES.md#perks-character-level-meter--2026-11-08).

The later same-day skill-meter refinement extends that shared skin to all19
overview and detailed bars. The actual renderer cases now verify bronze frame,
inset fill/highlight and empty/unavailable dimming, unchanged cap/alias/refresh
rules, separate detailed level/XP text areas and learned-halo clearance. Geometry
cases also cover the lower miniature top and both zoom endpoints. Run:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/perk_constellation_preview.lua scripts/Requiem/perk_constellation_geometry.lua tools/test_perk_constellation_preview.lua tools/test_perk_constellation_geometry.lua --test tools/test_perk_constellation_preview.lua tools/test_perk_constellation_model.lua tools/test_perk_constellation_geometry.lua
```

Four syntax targets and three suites TESTED / PASS; native appearance UNTESTED.

The overview-only compact refinement passes two changed Lua syntax targets and
test_perk_constellation_preview.lua. Its existing meter/geometry cases now
require75% overview width/height and centered skin, while detailed meter sizes
and live inset progress remain unchanged. Native appearance UNTESTED.

The subsequent detailed-width refinement passes those same two syntax targets
and renderer suite: all19 opened trees require355px design width,18px height
and retained left edge; compact overview and inset-progress checks still pass.
Native appearance UNTESTED.

Numeric-caption removal additionally checks the actual RU/EN Character model:
Class retains level/perk points without XP, the header has no XP widget and its
bar sits directly below the level, and valid skill XP leaves its status empty.
Maximum/unavailable statuses and live bar/scroll behavior remain covered.

```sh
python3 tools/check_project.py --syntax scripts/Requiem/perk_constellation_preview.lua scripts/Requiem/perk_character_model.lua tools/test_perk_constellation_preview.lua tools/test_perk_character_model.lua --test tools/test_perk_constellation_preview.lua tools/test_perk_character_model.lua
```

Four syntax targets and two suites TESTED / PASS; native appearance UNTESTED.

## Favorites native window and input — 2026-10-31

Equipment toggle, stack identity, pointer focus and tabs

```sh
python3 tools/check_project.py --syntax scripts/Requiem/item_picker_ui.lua scripts/Requiem/equipment_compatibility.lua optional/requiem_ui/scripts/RequiemUI/favorites_catalog.lua optional/requiem_ui/scripts/RequiemUI/favorites_player.lua optional/requiem_ui/scripts/RequiemUI/favorites_menu.lua --test tools/test_favorites_catalog.lua tools/test_favorites_player.lua tools/test_favorites_menu.lua tools/test_item_picker_keyboard.lua tools/test_robe_equipment_compatibility.lua tools/test_daedra_equipment_curse.lua tools/test_bound_scroll_save.lua tools/test_starting_spell_ui.lua tools/test_alchemy_cooking_keyboard.lua
python3 tools/test_optional_ui_package.py
```

Scoped checks TESTED / PASS. Models cover physical enchanted/plain equipment
toggle through the existing owner, exact instances/unrelated slots, coalesced
requests, mixed native-use/removal scheduling, current load/inactive
cleanup and later re-equip; retained category/scroll/focus through deferred counts
and equipment refresh, consumed callbacks/held Enter, all five category icons and their RU/EN hover captions
and direct selection with no header strip. Shared tab defaults, robe/shield,
curse and Bound consumers retain their separate scoped checks. Native acceptance
remains [pending](KNOWN_ISSUES.md#favorites-prototype--native-acceptance-2026-10-28).

The Favorites fixtures also cover a stationary pointer during wheel scrolling,
hover followed by click, E or Enter, direct key assignment to visible rows, and the independent
equipment stripe. Equipment models reproduce OpenMW merging a removed item
into an existing stack, preserve its original binding identity through repeated
use and save/load, and reject ambiguous transfers and failed slot replacements.

Compact layout / false Busy follow-up:

```sh
python3 tools/check_project.py --syntax optional/requiem_ui/scripts/RequiemUI/favorites_menu.lua optional/requiem_ui/scripts/RequiemUI/favorites_player.lua tools/test_favorites_menu.lua tools/test_favorites_player.lua --test tools/test_favorites_menu.lua tools/test_favorites_player.lua tools/test_item_picker_keyboard.lua
python3 tools/test_optional_ui_package.py
```

Host models exercise zero-speed/overencumbrance, stale UI Use/native attack
intent, preserved real blockers and specific reasons. Menu models render the
actual shared sectionTabs helper, check five-page mouse/keyboard reachability,
Other entries retained in All, foreign-focus guards and non-growing logical bounds.
Scoped models TESTED / PASS. Native acceptance remains below.

The menu, binding and player input models also cover cyclic A/D tab switching,
plain and modified WASD reservations, and loading a character with a reserved
shortcut. The menu fixture checks 13 rows at 560×542, shorter viewport capacities,
scroll limits and selection after resizing. These scoped models are TESTED / PASS.

Original replacement checks:

```sh
python3 tools/check_project.py --syntax optional/requiem_ui/scripts/RequiemUI/common.lua optional/requiem_ui/scripts/RequiemUI/settings_menu.lua optional/requiem_ui/scripts/RequiemUI/favorites_bindings.lua optional/requiem_ui/scripts/RequiemUI/favorites_player.lua optional/requiem_ui/scripts/RequiemUI/favorites_menu.lua --test tools/test_favorites_bindings.lua tools/test_favorites_catalog.lua tools/test_favorites_player.lua tools/test_favorites_menu.lua tools/test_gameplay_hotkey_consumers.lua tools/test_menu_hotkeys.lua tools/test_requiem_ui_navigation.lua tools/test_requiem_ui_menu_close.lua
python3 tools/test_optional_ui_package.py
```

Scoped checks TESTED / PASS. Models cover native KeyEvent userdata, chords and
current saves, direct key transfers and removal on a second press, one-click
exact-row use, navigation, existing public
consumable/equipment/selection routes; native QuickKeys replacement/show/hide,
held opening input, Escape-before-Lua and deferred overlay unpause; permission
and foreign-mode gates; navigation-disabled native triggers and menu dismissal.
Package checks enforce one optional replacement, no second Favorites opener and
RU/EN parity. No game/profile edit or archive is needed. These are source/model
checks, not [native acceptance](KNOWN_ISSUES.md#favorites-prototype--native-acceptance-2026-10-28).

## Trainer limit and NPC services — 2026-10-31

```sh
python3 tools/check_project.py --syntax scripts/Requiem/leveling.lua scripts/Requiem/balance_config.lua scripts/Requiem/dialogue_service_policy.lua scripts/Requiem/dialogue_service_redirect.lua scripts/Requiem/training_status_ui.lua scripts/Requiem/dialogue_services_content.lua scripts/Requiem/smithing_upgrade.lua --test tools/test_training_limit.lua tools/test_training_status_ui.lua tools/test_dialogue_service_policy.lua tools/test_dialogue_services_content.lua tools/test_inventory_smithing_menu.lua tools/test_smithing_keyboard_navigation.lua tools/test_dialogue_facing.lua --registrations
```

Focused model runs TESTED / PASS. Ledger checks use the actual leveling owner:
five Trainer events shared across skills, non-training sources, legacy/capped
skills, actual-level reset without banking, current save/load and character
isolation. Counter checks cover read-only ownership, logical/Retina bounds,
opaque text, no input handlers, unchanged-frame reuse and cleanup. Actual host/
policy checks cover exhausted-entry denial after Lua dispatch, admitted fifth
lesson time flow, foreign overlays, native Dialogue return, public window mapping and existing
smithing/enchanting redirects. LOAD model checks only the own blank-label
override; smithing checks verify localized compact hub titles and paid actor
routing. The UI helpers need no new PLAYER owner; only the content override
adds a LOAD registration. Native rendering/transactions are separate
[acceptance checks](KNOWN_ISSUES.md#trainer-limit-and-npc-services--2026-10-31).
These models do not prove pre-payment interception: native input batching can
run a purchase before the Lua callback. Preserve the documented same-frame race
and rapid A/Enter/click checks when reporting the limit's native status.

## Lua world cards — 2026-11-01

The same world_tooltips_v1 binary is sufficient; no rebuild is needed. Regenerate
and copy the separate companion after editing the core race owner. Core changes
are presentation hooks in context_actions_player/context_ui and target captions;
new card and reference-introduction state live only in extras/requiem_engine_ui.
The current ready expanded data root is updated; older ZIPs remain snapshots.

```sh
python3 tools/build_engine_ui_companion.py --check
python3 tools/test_engine_ui_companion.py
python3 tools/check_project.py --syntax scripts/Requiem/context_actions_player.lua scripts/Requiem/context_ui.lua optional/requiem_hud/scripts/RequiemHUD/enemy_health.lua extras/requiem_engine_ui/scripts/RequiemEngineUI/world_tooltips.lua extras/requiem_engine_ui/scripts/RequiemEngineUI/world_card_model.lua scripts/Requiem/actor_identity_player.lua --test tools/test_engine_world_tooltips.lua tools/test_lock_context.lua tools/test_context_probe_keyboard.lua tools/test_pickpocket_context.lua tools/test_enemy_health_hud.lua tools/test_engine_ui_companion.lua tools/test_engine_appearance.lua --registrations
```

Native visual fixture: /private/tmp/requiem-world-cards-native uses its own
configuration/storage/save root and temporary overrides of two Requiem startup
UI owners to reach gameplay; these fixture overrides are never shipped. Native
NPC activation was real activateBy/self, followed by closing Dialogue. A probe
requiring the identity module from another script has a separate Lua module
cache: its empty knowledge is not the actual owner's saved state. Judge the
actual card and normal owner save hooks. Native screenshot checks confirm
unknown race, post-conversation name and final separated weapon metadata.
Pinned OpenMW Flex does not implement gap: use actual spacers and fixed positions
for the new card. [Contract](DESIGN/OPENMW_UI_EXTENSION.md#lua-world-cards-and-npc-introductions--2026-11-01).

## Native world-tooltip extension — 2026-11-01

The optional helper now applies four patches to thirteen pinned engine files.
The new patch only suppresses non-GUI world cards and exposes the canonical
target through a private PLAYER API. The generated companion renews a short
lease after chargen as well. Use a new output directory to preserve earlier
test apps, e.g. `dist/openmw_ui_test/world_tooltips_v1`; packaging has a distinct
world-tooltip app identifier and requires both new capability/API markers.

```sh
python3 tools/test_openmw_world_tooltips_patch.py
python3 tools/check_project.py --syntax extras/requiem_engine_ui/scripts/RequiemEngineUI/world_tooltips.lua --test tools/test_engine_world_tooltips.lua tools/test_engine_ui_companion.lua tools/test_engine_appearance.lua
python3 tools/test_engine_ui_companion.py
python3 tools/test_build_openmw_chargen_test.py
python3 tools/test_package_openmw_chargen_test.py
```

The native test uses a disposable config/data/save root in
`/private/tmp/requiem-world-tooltip-native`, not the ordinary profile. Its
startup Interface and interactive UI can correctly make getTarget return nil;
API initialization alone does not verify visual suppression or world targeting.
Full visual acceptance remains tracked separately. The source offer contains
the exact four-patch engine tree, pinned/fetched source archives and the latest
successful build recipe/logs. [Contract](DESIGN/OPENMW_UI_EXTENSION.md#native-world-tooltip-suppression--2026-11-01).

## Inline appearance extension — 2026-11-01

The optional helper now applies three patches (cleanup, capability, appearance)
to eleven exact pinned engine files. It recognizes only complete approved
prefixes of that sequence; a mixed or foreign source tree fails before mutation.
Full Release ARM64 build and fifteen build-helper/twelve packager tests pass.
The actual four appearance controls are TESTED; full native acceptance remains
separate from the scoped tests below.

```sh
python3 tools/build_engine_ui_companion.py --check
python3 tools/test_engine_ui_companion.py
python3 tools/check_project.py --test tools/test_engine_appearance.lua tools/test_engine_ui_companion.lua tools/test_chargen_race_preview.lua --registrations
python3 tools/test_openmw_chargen_appearance_patch.py
python3 tools/test_build_openmw_chargen_test.py
python3 tools/test_package_openmw_chargen_test.py
```

Use the build command below for an isolated engine rebuild. Package the resulting
binary into a new output directory, never over a running/previous test bundle:

```sh
python3 tools/package_openmw_chargen_test.py \
  --binary /private/tmp/requiem-openmw-chargen-test/build/OpenMW.app/Contents/MacOS/openmw \
  --source-root /private/tmp/requiem-openmw-chargen-test/source-unpacked/openmw-f4bec41444 \
  --resource-version /private/tmp/requiem-openmw-chargen-test/build/OpenMW.app/Contents/Resources/resources/version \
  --out dist/openmw_ui_test/appearance_v1_release \
  --zip --companion-root extras/requiem_engine_ui
```

The optional resource-version argument replaces only the copied test app's
version stamp with the validated three-line stamp from this build. Source
archives lack Git metadata; retaining the installed app's commit suffix would
otherwise produce a false resource-version warning. Keep all other original
resources and libraries unchanged. The application has a distinct appearance
experiment identifier; its matching companion and exact source offer are
separate archives in the same output directory. Do not modify the installed app
or active profile. [Native verification scope](KNOWN_ISSUES.md#inline-appearance-editing--2026-11-01).

## Optional OpenMW UI test build — 2026-10-31

```sh
python3 tools/build_openmw_chargen_test.py --work-root /private/tmp/requiem-openmw-chargen-test --jobs 6
python3 tools/build_engine_ui_companion.py --check
python3 tools/test_engine_ui_companion.py
python3 tools/check_project.py --test tools/test_engine_ui_companion.lua tools/test_chargen_race_preview.lua --registrations
python3 tools/test_openmw_chargen_mode_cleanup_patch.py
python3 tools/test_build_openmw_chargen_test.py
python3 tools/test_package_openmw_chargen_test.py
```

TESTED / PASS: full Release ARM64 build, exact recipe end-to-end (incremental
confirmation),10 build-helper tests,4 packager tests, generated-owner models,
packaged CLI/signature and native ditto ZIP roundtrip with byte/mode/symlink
parity. Native gameplay/UI remains UNTESTED. CLI --version initializes macOS
Cocoa through SDL; the execution sandbox blocks its application-service access
and aborts even the untouched installed engine. Verify CLI with ordinary OS
application access. This does not authorize launching a game or altering settings.

The original prototype used checked OpenMW f4bec41444 source/dependencies,
cleanup/capability patches and an isolated work root/local tool environment; no installed
app, system package or active game profile changes. Use ordinary separate
translation units: upstream OPENMW_UNITY_BUILD=ON hits an unrelated existing
components/esm anonymous emptyString collision. Do not patch upstream gameplay
or source declarations to work around that optional acceleration setting.

Package with `tools/package_openmw_chargen_test.py --help`: supply the built
engine binary, untouched matching base app, exact source root and an output
directory under `dist/openmw_ui_test`. The tool creates/signs a separate test
app, verifies relocated bundled dependencies/CLI version, includes patches and
licence, and can zip the companion separately. Source/build outputs are excluded
from the main Requiem manifest. Ship exact sources and build provenance alongside
the engine experiment; no active install or distribution to others is automatic.

The compiled binary is `work-root/build/OpenMW.app/Contents/MacOS/openmw`.
Use the packaged app for execution: unrelocated official dependency libraries
can reference build-machine Homebrew paths. Packaging retains the existing
relocated Frameworks. Re-sign the copied former launcher as well as the new main
app because the former main executable seals Info.plist; never edit installed
signatures. The resulting app, companion and exact source archives are under
`dist/openmw_ui_test/`, excluded from main packaging and Git.

Models exercise actual generated controller, four repeated edits, exact capability,
absence/different-capability equivalence with current core, acknowledged lease,
queued removal, foreign focus and current-save retry. The existing C++ method
test compiles/runs the cleanup and applies it only to temporary exact source
copies. Full build/CLI success is separate from [native GUI acceptance](KNOWN_ISSUES.md#optional-openmw-ui-test-build--2026-10-31).

## Gameplay begins at paper pickup — 2026-10-31

```sh
python3 tools/check_project.py --syntax scripts/Requiem/leveling.lua scripts/Requiem/chargen_post_editor.lua scripts/Requiem/chargen_progress.lua scripts/Requiem/gameplay_input.lua scripts/Requiem/sprint_input.lua scripts/Requiem/movement.lua scripts/Requiem/guard.lua scripts/Requiem/armor_bull_rush.lua scripts/Requiem/block_shield_charge.lua scripts/Requiem/skill_progress_hud.lua optional/requiem_ui/scripts/RequiemUI/navigation_player.lua --test tools/test_chargen_staged_profile.lua tools/test_chargen_sections.lua tools/test_level_xp_debug.lua tools/test_class_stat_preview.lua tools/test_chargen_gameplay_progress.lua tools/test_skill_progress_hud.lua tools/test_gameplay_input.lua tools/test_casting_menu_input.lua tools/test_gameplay_hotkey_consumers.lua tools/test_requiem_ui_navigation.lua tools/test_guard_ward_readiness.lua tools/test_unarmed_guard.lua tools/test_mystic_dodge.lua tools/test_charge_controls.lua --registrations
python3 tools/check_project.py --test tools/test_profile_entry.lua tools/test_native_class_name.lua tools/test_menu_hotkeys.lua tools/test_favorites_player.lua tools/test_requiem_ui_menu_close.lua tools/test_mobility_magic.lua tools/test_cliff_racer_movement.lua tools/test_perk_owner_integration.lua tools/test_perk_constellation_preview.lua tools/test_perk_character_model.lua tools/test_birthsigns.lua tools/test_console_test_grants.lua tools/test_chargen_bridge_stages.lua
```

Scoped checks TESTED / PASS. Actual progression/controller models cover no
commit at book-open Inventory permission, actual-paper commit before native
completion, successful-only readiness, failure/retry, native/explicit skill XP,
live reads and current save/load after paper removal, independent funding retry
and no exit reset. Input/action/HUD checks cover ordinary early actions, stricter
Magic permission, per-domain held-key absorption, all-menu suppression and no
false starting-skill notification. Adjacent mobility fixture adds only the
neutral missing effectMagnitude=0 dependency. Registration check includes209
paths; the new stateless helper needs no owner registration.

Read-only native audit of installed OpenMW f4bec41444/Morrowind confirms BOOK ID,
Inventory-on-activation versus OnPCAdd, no race/class/sign rebuild on native exit,
QuickKeys admission and the remaining native rest restriction. No installed
engine/mod/profile files changed. These are scoped source/models checks, not
native gameplay acceptance; use the [fresh-game checks](KNOWN_ISSUES.md#gameplay-begins-at-paper-pickup--2026-10-31).

## Beast appearance footwear — 2026-11-07

```sh
python3 tools/check_project.py --syntax extras/requiem_engine_ui/scripts/RequiemEngineUI/appearance_controller.lua --test tools/test_engine_appearance.lua tools/test_robe_equipment_compatibility.lua
python3 tools/test_engine_ui_companion.py
```

Appearance tests reject any native beast apply while Boots is still worn;
cover both official races/custom beast metadata, default beast, delayed removal,
inventory/other slots, pending Continue, retry and current-load/foreign focus.
The actual common equipment owner covers paused(dt0) exact-instance removal
composed with robe cleanup. [Native feet/outfit checks](KNOWN_ISSUES.md#beast-preview-footwear--2026-11-07)
remain separate; no engine rebuild or new PLAYER registration.

## Appearance action strip and pickup ownership — 2026-11-07

```sh
python3 tools/build_engine_ui_companion.py --check
python3 tools/test_engine_ui_companion.py
python3 tools/check_project.py --syntax scripts/Requiem/chargen_race_preview.lua scripts/Requiem/context_actions_player.lua extras/requiem_engine_ui/scripts/Requiem/chargen_race_preview.lua extras/requiem_engine_ui/scripts/RequiemEngineUI/appearance_editor.lua extras/requiem_engine_ui/scripts/RequiemEngineUI/appearance_view.lua extras/requiem_engine_ui/scripts/RequiemEngineUI/presentation_config.lua extras/requiem_engine_ui/scripts/RequiemEngineUI/world_card_model.lua tools/test_engine_appearance.lua --test tools/test_engine_appearance.lua tools/test_chargen_race_preview.lua tools/test_engine_ui_companion.lua tools/test_engine_world_tooltips.lua tools/test_lock_context.lua tools/test_context_probe_keyboard.lua tools/test_suns_dusk_world_prompts.lua tools/test_loadout_action_hints.lua
```

Actual generated appearance/engine/shared hints cover pending and held E,
latest/native ACK/finish, foreign focus, load and compact/Retina bounds. Hint
layer must be above the shield and its measured strip outside movable panels.
World-card tests execute the existing context ownership predicate for free,
player/personal/faction rank/expulsion cases and live caption refresh. Native
camera/click/E/intro and scripted permissions remain [pending](KNOWN_ISSUES.md#appearance-action-strip-and-steal-label--2026-11-07).

## Lock control hints and native layout colors — 2026-11-08

```sh
python3 tools/check_project.py --syntax scripts/Requiem/security_lockpicking_player.lua scripts/Requiem/loadout_action_hints.lua --test tools/test_lockpick_control_hints.lua tools/test_loadout_action_hints.lua tools/test_lockpick_keyboard_navigation.lua tools/test_lockpick_view.lua tools/test_book_reader.lua
python3 tools/build_requiem_native_theme.py --check
python3 tools/test_requiem_native_theme.py
python3 tools/test_native_class_name_layout.py
```

Verify passive pointer propagation without callbacks/compact editors, RU/EN,
1920/960/640/320 logical bounds, state gates/cache and ordinary overlay teardown.
Do not alter the original lock input, selected-tool transaction or fixed pose.
The native theme test now feeds the actual generated Goodbye RGB values through
the installed MyGUI3.4.3 parse/stream ABI; raw layout fontcolour tags must fail.
This is a native parser test, not a rendered GUI acceptance test.
[Lock replay](KNOWN_ISSUES.md#lockpicking-control-hints--2026-11-08),
[Goodbye replay](KNOWN_ISSUES.md#goodbye-keycap-and-overview-navigation--2026-11-07).

## Goodbye action skin and overview keyboard — 2026-11-07

2026-11-08 Goodbye rendering correction:

```sh
python3 tools/build_requiem_native_theme.py --check
python3 tools/test_requiem_native_theme.py
```

Require explicit layout Widget children for the Esc frame/label and actual
NeedMouse/NeedKey=false properties. ResourceSkin Child properties are user
strings in [MyGUI3.4.3](https://github.com/MyGUI/mygui/blob/MyGUI3.4.3/MyGUIEngine/src/MyGUI_Widget.cpp#L218-L234), not visual properties. The native button must
retain Caption=#{sGoodbye}, focus and original exit/choice semantics. Verify
shared Esc metrics, unchanged panel/resize geometry at five sizes and package
resources. Full-restart native visual/click/Escape/forced-choice acceptance is
[pending](KNOWN_ISSUES.md#goodbye-keycap-and-overview-navigation--2026-11-07).

The older combined overview checks below remain applicable to that separate UI.

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/perk_constellation_geometry.lua scripts/Requiem/perk_constellation_preview.lua --test tools/test_perk_constellation_geometry.lua tools/test_perk_constellation_preview.lua tools/test_perk_constellation_model.lua tools/test_perk_owner_integration.lua tools/test_loadout_action_hints.lua tools/test_requiem_ui_navigation.lua
python3 tools/build_requiem_native_theme.py --check
python3 tools/test_requiem_native_theme.py
```

The theme verifies the original localized Button/focus, an unfilled caption,
shared keyframe/metrics and mouse-transparent decorations at five window sizes.
The actual perk preview/geometry exercise neutral/spatial/mouse focus, E/Enter
zoom, fractional widths/unequal rows/edges, foreign/reward/Character gates and
the real hint owner's held-E isolation. Native click/keyboard/hover/forced-choice
and font checks remain [pending](KNOWN_ISSUES.md#goodbye-keycap-and-overview-navigation--2026-11-07).

## Whole-card disappearance and dialogue footer — 2026-11-07

2026-11-08 one ACTUAL distance for cards/actions (supersedes gray/hint and
shortest-of-separate-ranges presentation):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/world_interaction_range.lua scripts/Requiem/world_focus.lua scripts/Requiem/context_actions_player.lua scripts/Requiem/context_ui.lua scripts/Requiem/pickpocket_rules.lua scripts/Requiem/pickpocket_player.lua scripts/Requiem/pickpocket_global.lua scripts/Requiem/chair_actor.lua scripts/Requiem/bed_player.lua scripts/Requiem/smithing_upgrade.lua scripts/Requiem/security_hidden_traps_player.lua scripts/Requiem/alchemy_mvp_player.lua scripts/Requiem/balance_config.lua extras/requiem_engine_ui/scripts/RequiemEngineUI/world_card_model.lua extras/requiem_engine_ui/scripts/RequiemEngineUI/world_tooltips.lua --test tools/test_world_action_ranges.lua tools/test_engine_world_tooltips.lua tools/test_pickpocket_prompt.lua tools/test_book_read_context.lua tools/test_lock_context.lua tools/test_pickpocket_context.lua tools/test_world_selection.lua tools/test_suns_dusk_world_prompts.lua tools/test_context_probe_keyboard.lua tools/test_enemy_health_hud.lua tools/test_player_bed_admission.lua tools/test_inventory_smithing_menu.lua tools/test_smithing_keyboard_navigation.lua tools/test_alchemy_cooking_keyboard.lua --registrations
python3 tools/test_engine_ui_companion.py
```

Check common default192 and live256 GMST in both camera modes; every otherwise
eligible row must appear/work together. Fresh F must reject old targets/reach.
Test surface-vs-origin NPC transfers, delayed probes, aimed apparatus, preserved
non-distance gates, no gray/hint/partial cards, whole-card loss expiry and no
original survival-popup leak. [Native acceptance](KNOWN_ISSUES.md#world-action-reach-presentation--2026-11-08).

2026-11-08 book FP/TP coherence:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/context_actions_player.lua scripts/Requiem/world_focus.lua extras/requiem_engine_ui/scripts/RequiemEngineUI/world_tooltips.lua tools/test_engine_world_tooltips.lua tools/test_pickpocket_prompt.lua tools/test_book_read_context.lua tools/test_world_selection.lua --test tools/test_engine_world_tooltips.lua tools/test_pickpocket_prompt.lua tools/test_book_read_context.lua tools/test_world_selection.lua tools/test_lock_context.lua tools/test_suns_dusk_world_prompts.lua tools/test_context_probe_keyboard.lua tools/test_enemy_health_hud.lua
python3 tools/test_engine_ui_companion.py
```

Require exact native-book confirmation for the display-only read reconstruction;
deny script/quest/remote books and non-read actions. Exercise the independent
fresh F success/miss after that reconstruction. Test complete Take/Read loss,
no partial Read-only revival, orbit distance 500 with head-height depth 180 versus
193, zero FP orbit and unchanged unrelated search reach. Native replay is
[pending](KNOWN_ISSUES.md#book-action-coherence-in-fptp--2026-11-08).

2026-11-08 same-frame acquisition checks:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/context_actions_player.lua extras/requiem_engine_ui/scripts/RequiemEngineUI/world_tooltips.lua tools/test_engine_world_tooltips.lua tools/test_pickpocket_prompt.lua --test tools/test_engine_world_tooltips.lua tools/test_pickpocket_prompt.lua tools/test_lock_context.lua tools/test_book_read_context.lua tools/test_suns_dusk_world_prompts.lua tools/test_context_probe_keyboard.lua tools/test_world_selection.lua tools/test_enemy_health_hud.lua
python3 tools/test_engine_ui_companion.py
```

The full context controller checks same-frame target/control acquisition,
native/ray matching, invalidation of old async HUD scans while preserving the
F revalidation callback, elapsed-time miss grace and ordinary async resumption.
The actual card checks its first layout already includes the extra action;
row changes and survival refusal states must update before metadata expiry.
Native appearance/input/performance remains [pending](KNOWN_ISSUES.md#additional-action-acquisition-delay--2026-11-08).

2026-11-08 context-source handoff regression:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/context_actions_player.lua extras/requiem_engine_ui/scripts/RequiemEngineUI/world_tooltips.lua tools/test_engine_world_tooltips.lua tools/test_lock_context.lua --test tools/test_engine_world_tooltips.lua tools/test_lock_context.lua tools/test_suns_dusk_world_prompts.lua tools/test_context_probe_keyboard.lua tools/test_enemy_health_hud.lua tools/test_world_selection.lua tools/test_book_read_context.lua
python3 tools/test_engine_ui_companion.py
```

Lose only native focus first, keep the context descriptor pending, then mark its
own missed-scan grace. The complete card/deadline must remain unchanged; expiry
must not revive it while that descriptor lingers. Also cover fresh native return,
new context-only targets and actual farther-context use. The core interface test
checks the fresh/fading metadata without changing its target or input owner.
Native replay remains [pending](KNOWN_ISSUES.md#context-action-focus-loss-flicker--2026-11-08).

```sh
python3 tools/check_project.py --syntax extras/requiem_engine_ui/scripts/RequiemEngineUI/world_tooltips.lua scripts/Requiem/balance_config.lua tools/test_engine_world_tooltips.lua --test tools/test_engine_world_tooltips.lua tools/test_suns_dusk_world_prompts.lua tools/test_lock_context.lua tools/test_context_probe_keyboard.lua tools/test_enemy_health_hud.lua
python3 tools/build_requiem_native_theme.py --check
python3 tools/test_requiem_native_theme.py
python3 tools/test_engine_ui_companion.py
```

The actual world-card test retains native/container/context/survival action
text and geometry while rejecting provider descriptors/targets/callbacks in
the saved display snapshot. Actual focus and survival lease release immediately;
existing combat/menu/object/world/current-load cases still apply. Theme checks
require the original ByeButton at the main client's bottom center, outside both
surfaces, in five viewport sizes. Native checks remain [pending](KNOWN_ISSUES.md#world-card-actions-and-dialogue-footer--2026-11-07).

## Split dialogue panels — 2026-10-31

```sh
python3 tools/build_requiem_native_theme.py --check
python3 tools/test_requiem_native_theme.py
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua
```

The native-theme fixture now treats dialogue geometry as an intentional
exception, checking separate surfaces, caption/topic alignment, native required
widgets, fixed clipping, viewport/scrollbar bounds and resize behaviour at
minimum/default/larger sizes. Five service/selection layouts additionally check
title and corner actions, minimum bounds and footer alignment. In Drelasa's
dialogue, test the empty strip above Barter and the Barter button itself at
the minimum and maximum native font sizes. The other six
layouts and existing native skin contracts remain strict. No runtime Lua/registration changes; no full gameplay
suite needed. Native acceptance is [separate](KNOWN_ISSUES.md#split-dialogue-panels--2026-10-31).

## Character sheet inside Perks — 2026-10-31

Personality numeric contribution/«Бонусы и штрафы» follow-up —2026-11-08:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/character_attribute_presentation.lua scripts/Requiem/perk_character_model.lua scripts/Requiem/perk_constellation_preview.lua scripts/Requiem/stats_window_integration.lua tools/test_character_attribute_presentation.lua tools/test_perk_character_model.lua tools/test_perk_constellation_preview.lua tools/test_character_descriptions.lua --test tools/test_character_attribute_presentation.lua tools/test_perk_character_model.lua tools/test_perk_constellation_preview.lua tools/test_character_descriptions.lua tools/test_character_stats.lua
```

The original linear-term reference cases are superseded by the approved root
curve, now strengthened:30→0,31→7,50→32,80→50 native points. Use the Personality checks at the top
of this document, including addon records, actual owner/publisher, source changes
and save/load. Character and optional SWE share the owned contribution presenter;
native font/scroll/current-value acceptance remains UNTESTED.

Escape/default-page follow-up:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/perk_constellation_preview.lua scripts/Requiem/perk_stats_autopen.lua scripts/Requiem/perk_character_sheet.lua scripts/Requiem/perk_character_model.lua scripts/Requiem/stats_window_integration.lua --test tools/test_perk_constellation_preview.lua tools/test_perk_character_model.lua tools/test_character_stats.lua tools/test_perk_text_layout.lua
```

2026-11-08 Attributes scalar-row revision: reuse the Statistics renderer for
all8 current values, with canonical descriptions/base-current/contribution
details on direct hover. Check compact rows, no inline prose/list scrollbar,
own descriptions without Statistics API reads, unchanged Class document, source
Speed, unavailable/fractional/zero operands, callable RU/EN, live value/detail-
only refresh, stale callbacks and shared passive footer guidance.

```sh
python3 tools/check_project.py --syntax scripts/Requiem/perk_character_sheet.lua scripts/Requiem/perk_character_model.lua scripts/Requiem/perk_constellation_preview.lua tools/test_perk_character_model.lua tools/test_perk_constellation_preview.lua --test tools/test_perk_constellation_preview.lua tools/test_perk_character_model.lua tools/test_character_attribute_presentation.lua tools/test_character_stats.lua
```

Five syntax checks/four scoped suites pass; actual-game appearance UNTESTED.

2026-11-08 latest revision: test the always-present own Statistics tab with SWE
absent,34 separate RU/EN values with no combined/status rows, authoritative
resource/current-bonus values, batched owner/group reads and lazy selected-page
routing. Check every canonical hover description in both locales, targeted
ordinary-defense details, absent summary header, current frozen-start
resource fields and the RU/EN Back caption without Esc. Native row viewports own
wrapping/scroll and live refresh; the common popup accepts focus for long-text
scrolling without status-refresh resets. Test footer bounds, logical800/320
typography and stale row/popup events after content changes/resize/reentry.
Tab/root cleanup and background-summary hiding
retain the existing modal lifecycle. The temporary foreign-window host is gone.
Also run test_loadout_action_hints and test_perk_constellation_geometry for the
single-row Perks opt-in and immediate top-left focus; other shared-strip
consumers keep their defaults. Existing physical-impact/attribute presentation
checks cover the retained optional SWE compatibility consumer.

Expanded list checks:18 visible readable rows, arrows/track/wheel with the shared
scrollbar, final-row reachability and correct ID after scrolling, native wheel
over a focused tooltip, retained live/resize offset, schema clamping and stale
row/scrollbar callbacks at1600/320 logical widths. Run:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/stats_window_integration.lua scripts/Requiem/perk_character_sheet.lua scripts/Requiem/perk_constellation_preview.lua tools/test_character_stats.lua tools/test_perk_constellation_preview.lua --test tools/test_character_stats.lua tools/test_perk_constellation_preview.lua tools/test_perk_character_model.lua tools/test_character_attribute_presentation.lua tools/test_physical_impact_ui.lua
```

Five syntax targets and five scoped suites TESTED / PASS; native visual
acceptance of the expanded list remains UNTESTED. Prior native acceptance covers
the old15-row presentation only.

Resource-name/hover follow-up: test_character_stats requires plain RU/EN
Health/Magicka/Fatigue headings with stable IDs and a translated hover hint.
The actual renderer requires plain Text labels, shared direct label/row hover
callbacks, tooltip opening from mouseMove without any click/focus event, and
Statistics-only passive guidance in the real hint owner. Check one-row bottom
bounds at1774/640/320, no false keycap/click action and removal on tab change.
The existing list/popup lifecycle cases remain required. Run:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/perk_character_sheet.lua scripts/Requiem/perk_constellation_preview.lua tools/test_character_stats.lua tools/test_perk_constellation_preview.lua --test tools/test_character_stats.lua tools/test_perk_constellation_preview.lua tools/test_perk_character_model.lua
```

Four syntax targets and three suites TESTED / PASS. Native hover and font fit
remain UNTESTED; model callback invocation does not establish native mouse picking.

Integer resistance ledger/font follow-up —2026-11-08: the resistance suite now
includes native-shaped integer conversion rather than only a fractional mock.
It reproduced screenshot172's24.691 value before the fix; check racial25 through
Willpower100/MR changes, fractional foreign25.5, weakness and current save/load.
The Statistics suite checks all34 RU/EN descriptions for ordinary =/ASCII -,
no unsupported math glyphs/raw IDs and the actual
native-damage explanation when it differs from the ideal product. Native
rendering/damage recheck remains required. Use the focused command below.

All Statistics calculations and independent resistance layers —2026-11-08:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/stats_window_integration.lua scripts/Requiem/attribute_effects.lua scripts/Requiem/combat.lua scripts/Requiem/elemental_hit_resolver.lua tools/test_character_stats.lua tools/test_creature_resistance_cap.lua tools/test_statistics_combat_breakdown.lua --test tools/test_character_stats.lua tools/test_creature_resistance_cap.lua tools/test_statistics_combat_breakdown.lua
```

The reader checks all34 resolved RU/EN tooltips, source-backed numeric examples,
missing/nonfinite data and cached reads. Actual owners check independent MR/ER
caps/weakness, expiry/current save/load, one combined native consumption, hidden
offsets and source/resource metadata. Combat metadata checks real AR/AP readers,
single-valued ordinary AR calls, family factors and equipped/neutral ammunition.

For a resistance-owner change, also run affected equipment/resource/delivery
consumers; documentation-only work does not require repeating these suites:

```sh
python3 tools/check_project.py --test tools/test_daedra_normal_weapons.lua tools/test_regeneration_penalties.lua tools/test_apparel_regeneration_actors.lua tools/test_character_attribute_presentation.lua tools/test_damage_reduction_scan.lua tools/test_belt_passives_content.lua tools/test_amulet_passives_content.lua tools/test_artifact_cuirass_content.lua tools/test_cuirass_passives_content.lua tools/test_gauntlet_passives_content.lua tools/test_greaves_passives_content.lua tools/test_sanguine_combat_bonuses.lua tools/test_fixed_armor_scrolls.lua tools/test_physical_impact_ui.lua tools/test_daedra_armor.lua tools/test_targeted_projectile_defenses.lua tools/test_elemental_hit_delivery.lua tools/test_destruction_elemental_profiles.lua tools/test_elemental_stagger.lua tools/test_mehrunes_razor_defenses.lua
```

These focused models passed for this task; native gameplay/UI remain UNTESTED.
Two broader aggregates remain known failures, not PASS: ring passive's stale
14-profile expectation and Goldbrand's composed Mirror assertion214.
[Native checks](KNOWN_ISSUES.md#independent-resistance-layers--2026-11-08).

Damage-tooltip follow-up: the actual Statistics reader must display each
category's own authoritative attribute/direct/total values without redirecting
to another tooltip or summarizing the other categories. Cover RU/EN, percentages
versus flat unarmed units, subtraction, zero,3-decimal tiny contributions, live
updates and unavailable/nonfinite decomposition. Keep row values unchanged and
reuse one cached owner read per tooltip. Run:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/stats_window_integration.lua tools/test_character_stats.lua --test tools/test_character_stats.lua tools/test_character_attribute_presentation.lua
```

Two syntax targets and two scoped suites TESTED / PASS; native tooltip visual
acceptance UNTESTED. No gameplay/derived-formula changes are part of this check.

Model native Interface removal before KeyPressed, same-press repeats/KeyReleased,
normal second-Escape exit, foreign modes/unrelated mode loss and restore failure.
2026-11-07: the renderer suite also runs the actual shared hint owner. Cover
E purchase and Space with GUI-consumed key events, held opening, stale clicks,
poll-before-pop (with/without a raw event), pop-before-poll, key-before-poll and
poll-only Character Escape. First press returns to the same perk/scroll, held
input stays inert, release without KeyReleased permits a separate second exit.
Mouse Back must not swallow the next Escape. Check these physically after restart.
Verify Attributes on every entry, no identity/player-name section, race/sign
retained with class and names-only Major/Minor skill lists. Native acceptance
remains separate from these fixtures. Four production syntax targets, both
scoped suites and RU/EN YAML TESTED / PASS for this follow-up.

Screenshot094/095 regression: the real RU/EN character model is also exercised
with callable table and newproxy userdata translators (matching OpenMW's
L10nContext call contract), including invalid/throwing contexts. A plain function
translator alone cannot detect this engine-boundary bug.
The preview fixture also supplies callable userdata and exercises the real
character model/helper/view chain to the native TextEdit layout; both scoped
model suites TESTED / PASS after the fix.

```sh
python3 tools/check_project.py --syntax scripts/Requiem/perk_constellation_preview.lua scripts/Requiem/perk_character_sheet.lua scripts/Requiem/perk_character_model.lua scripts/Requiem/character_attribute_presentation.lua scripts/Requiem/stats_window_integration.lua --test tools/test_perk_constellation_preview.lua tools/test_perk_character_model.lua tools/test_character_attribute_presentation.lua tools/test_stealth_native_gate.lua
```

TESTED / PASS in scoped runs: five production syntax targets and four models;
RU/EN YAML and new keys parse. UI model exercises actual native-layout wrappers,
separate child documents, modal/input/error cleanup and logical/Retina bounds;
model/helper checks use real RU/EN text and source-owner fixtures. No native
rendering or gameplay claim. Neighboring physical_impact_ui's existing final
Volendrung localization assertion remains mismatched; see
[pending checks](KNOWN_ISSUES.md#character-sheet-inside-perks--2026-10-31).

## Starting-spell navigation and tutorial casting — 2026-10-31

```sh
python3 tools/check_project.py --syntax scripts/Requiem/starting_spell_ui.lua scripts/Requiem/chargen_post_editor.lua scripts/Requiem/gameplay_input.lua scripts/Requiem/sprint_input.lua scripts/Requiem/casting_controller_player.lua --test tools/test_starting_spell_ui.lua tools/test_chargen_sections.lua tools/test_gameplay_input.lua tools/test_casting_menu_input.lua tools/test_menu_hotkeys.lua tools/test_gameplay_hotkey_consumers.lua tools/test_item_picker_keyboard.lua tools/test_profile_entry.lua tools/test_native_class_name.lua tools/test_perk_constellation_preview.lua tools/test_favorites_player.lua tools/test_requiem_ui_navigation.lua tools/test_requiem_ui_menu_close.lua --registrations
python3 tools/test_optional_ui_package.py
```

TESTED / PASS: view/actual controller checks for the standard neighboring-title
selector (all schools reachable), incomplete Back/save/review, removal of obsolete
school choices and strict Continue/native11 ownership. Shared casting checks run
separate helper caches with the real SprintInput owner in both sampler orders:
Magic-window/Controls/Magic unlock, held-before-unlock/menu-close/revocation
latches, fresh Quick/Ready input and unchanged other gameplay blocking. Actual
controller menu interruption preserves cancellation/refund rather than release.
Existing hotkey/optional UI/perk/input consumers and channel/scroll/item/staff/
Levitation regressions pass. Independent read-only API/policy review found no
blocker. Native gamepad/keyboard/rendering/gameplay remains UNTESTED.

Isolated hotkey/staff fixtures include only neutral existing craftingUi and
castingStatus dependencies; production smithing/staff behavior is unchanged.
No config/registration/native addon/save changes or engine/dependency edit.
[Contract](DESIGN/UI.md#starting-spell-navigation-and-tutorial-casting--2026-10-31),
[native acceptance](KNOWN_ISSUES.md#starting-spell-navigation-and-tutorial-casting--2026-10-31).

## Requiem native theme — 2026-10-31

Presentation tokens live in `scripts/Requiem/balance_config.lua`:
`uiPresentation.flatPanelAlpha`, `itemPickerAreaAlpha` and `nativeTheme`.
Generated native skins cannot read Lua configuration at runtime. Rebuild after
changing these tokens; the generator uses checked-in OpenMW source snapshots,
not the installed Interface Reimagined resources or a previous ZIP.

```sh
python3 tools/build_requiem_native_theme.py
python3 tools/build_requiem_native_theme.py --check
python3 tools/test_requiem_native_theme.py
python3 tools/test_native_startup_layouts.py
python3 tools/test_native_class_name_layout.py
python3 tools/test_optional_ui_package.py
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua --test tools/test_requiem_ui_navigation.lua tools/test_crafting_availability_ui.lua tools/test_item_picker_keyboard.lua
```

Scope: native resource/widget contracts, protected dialogue/startup/loading
behaviour, own assets/reproducibility, optional package boundary and existing
shared UI consumers. These checks do not constitute native rendering/input
acceptance. No archive or game/profile modification is part of the checks.
All commands above passed for this implementation. A separate read-only
`python3 tools/test_requiem_native_theme.py --installed-extenders` run verified
that the active IE/MWE/SWE use the replaced border/header assets while retaining
their native shell settings. The package manifest includes the generator and
pinned source snapshots alongside the output/license for future distributions.
[Native checklist](KNOWN_ISSUES.md#requiem-native-theme--2026-10-31),
[design](DESIGN/UI.md#requiem-native-window-theme--2026-10-31).

## Perk navigation and overview labels — 2026-10-31

```sh
python3 tools/check_project.py --syntax scripts/Requiem/perk_constellation_preview.lua tools/test_perk_constellation_preview.lua --test tools/test_perk_constellation_preview.lua tools/test_perk_constellation_model.lua tools/test_perk_constellation_geometry.lua tools/test_perk_text_layout.lua tools/test_requiem_ui_navigation.lua
```

TESTED / PASS: both syntax targets, all five scoped Lua suites, RU/EN YAML and
new documentation link targets. Real-registry audit confirms one unique lowest
root in each of19trees. Native keyboard/layout acceptance remains separate; see
[pending checks and binding limitation](KNOWN_ISSUES.md#perk-navigation-and-activate-binding-hint--2026-10-31).

## Perk skill values and spell reward removal — 2026-10-30

```sh
python3 tools/check_project.py --syntax scripts/Requiem/perk_constellation_preview.lua scripts/Requiem/perk_framework_integration.lua scripts/Requiem/balance_config.lua tools/test_perk_constellation_preview.lua tools/test_perk_owner_integration.lua --test tools/test_perk_constellation_preview.lua tools/test_perk_constellation_model.lua tools/test_perk_constellation_geometry.lua tools/test_perk_owner_integration.lua tools/test_perk_registry.lua tools/test_spell_buying.lua
python3 tools/test_ring_tutorial_scripts.py
python3 tools/build_staff_records.py --tutorials-only --check
```

TESTED / PASS: all19overview/tree values, canonical aliases/virtual skills,
zero/over100, live nonrebuilding labels, preserved TextEdit scroll, small logical/
Retina bounds and hidden level-overlay backdrop. All12early mastery purchases
leave known spells unchanged; no reward APIs/new state/chooser. Ordinary owner
funding/current saves, all199perks/189edges and spell buying remain. Own addon
native-source checks preserve control/compiled/non-message fields and unrelated
records. Ready Reqtificator is refreshed/checked with1302equipment/generated Lua
unchanged. Actual game rendering/input remains UNTESTED.

## Mandatory class starting spells — 2026-10-30

```sh
python3 tools/check_project.py --syntax scripts/Requiem/chargen_post_editor.lua scripts/Requiem/chargen_bridge.lua scripts/Requiem/starting_spell_rules.lua scripts/Requiem/starting_spell_ui.lua scripts/Requiem/balance_config.lua --test tools/test_starting_spell_rules.lua tools/test_starting_spell_ui.lua tools/test_chargen_sections.lua tools/test_chargen_bridge_stages.lua tools/test_chargen_race_preview.lua tools/test_chargen_staged_profile.lua tools/test_profile_entry.lua tools/test_native_class_name.lua tools/test_birthsigns.lua tools/test_class_stat_preview.lua --registrations
python3 tools/test_optional_ui_package.py
python3 tools/test_chargen_name_prompt.py
python3 tools/test_chargen_native_stages.py
python3 tools/test_console_grant_coverage.py
```

TESTED / PASS:5 production syntax targets,10 models,209 registrations, package/
native-source and console-grant regression checks. Rules cover0/1/6school sets,
Major/Minor dedup and exact public native Novice/known admissibility. Standalone
view covers RU/EN1/3/4/6tabs and640–1728logical/Retina bounds. The actual controller
checks mandatory hold/no exit, Minor choices, stale/foreign/host recovery, partial
current-save restoration, complete-only handoff, Birthsign Back and frozen retry.
GLOBAL checks preflight before writes, verified learning, partial failures/current
save, changed-payload refusal, known choices and completed replay without writes.
Existing native naming/race/sign/perks and profile-only debug behavior remain.

No native addon regeneration is needed. Refresh ready Reqtificator provenance
after central config edits and verify equipment/generated Lua bytes. Full restart/
fresh-game gameplay remains [manual acceptance](KNOWN_ISSUES.md#mandatory-class-starting-spells--2026-10-30).
Current ready refresh/--check PASS;1302equipment payload records/generated Lua
are byte-identical to the pre-change baseline.

## Tutorial control text refresh — 2026-10-30

```sh
python3 tools/test_ring_tutorial_scripts.py
python3 tools/build_staff_records.py --tutorials-only --check
python3 tools/test_chargen_name_prompt.py
python3 tools/test_chargen_native_stages.py
python3 tools/build_chargen_name_prompt.py --check
```

TESTED / PASS: RU/EN Normal/Power, contextual picks, Quick Cast/settings and
preparation, food/alcohol/scroll and rebound-menu message contracts. Exact native
SCPT control bytes/SCHD/SCVR/SCDT, official precedence, duplicate/malformed source,
idempotence and every unrelated own addon record are preserved. ^ActionMenuMode
is the native inventory/menu binding macro; ^ActionInventory is unsupported.
These are source/record checks, not rendered input acceptance.

To regenerate, run the existing staff builder with --tutorials-only, then the
existing build_chargen_name_prompt.py (without --source for current owned class
sources), then their --check forms. Refresh ready Reqtificator provenance after
own addon writes and compare1302equipment records/generated Lua bytes. No full
Lua gameplay test run or ZIP is needed for these text-only changes.
[Contract](DESIGN/UI.md#tutorial-text-matches-requiem-controls--2026-10-30),
[native acceptance](KNOWN_ISSUES.md#tutorial-control-text-refresh--2026-10-30).

## Console-only test kit — 2026-10-30

For a wardrobe fitting after character creation, open the ordinary console,
enter `lua rqclothes` (also `lua requiemclothes`) and close the console.
Each use grants the camp wardrobe, the wise woman's and Mabrigash seer's robes, and all ten pieces from the Grazelands,
Ashlands and coastal travel outfits. The Grazelands and coastal mantles are built into their shirts.
It also grants each original Requiem ring (`rq_ring_*`) and amulet
(`rq_amulet_*`) from the active language addon and enables the shared +50,000
carry allowance. The clothing list is
`fittingClothes` in `scripts/Requiem/alteration_test_starter_global.lua`.
The shared player hook sends a dedicated grant event and leaves the cumulative
developer kit inactive. The BODY and CLOT records ship in all three Requiem
addons. Rebuild them with `python3 tools/build_clothing_fitting_records.py`.
Fully restart OpenMW after an update to load the records and meshes.

After finishing native character creation, enter `lua requiemtest` in the game
console (`lua rqtest` is an alias), then close Console for the existing unpaused
GLOBAL setup. This uses the normal onConsoleCommand hook, not a Lua expression
or an extra program. Repeat commands are allowed. Configuration catalogs remain
enabled for content registration; enablement alone never issues test stock.
Normal new games retain ordinary skills/resources and five starting perk points.

```sh
python3 tools/check_project.py --syntax scripts/Requiem/alteration_test_starter_player.lua scripts/Requiem/alteration_test_starter_global.lua scripts/Requiem/attribute_effects.lua scripts/Requiem/smithing_book_usage_global.lua scripts/Requiem/staff_test_global.lua scripts/Requiem/staff_test_player.lua scripts/Requiem/developer_test_chest_global.lua scripts/Requiem/spell_buying_global.lua --test tools/test_console_test_grants.lua tools/test_staff_test.lua tools/test_staff_payment.lua tools/test_knock.lua tools/test_spell_buying.lua --registrations
python3 tools/check_project.py --test tools/test_alchemy_crafting_starter.lua tools/test_channel_scroll_content.lua tools/test_cliff_racer_starter.lua tools/test_crafting_book_loading.lua tools/test_gem_powder_starter.lua tools/test_icewind_starter.lua tools/test_nix_hound_starter.lua tools/test_npc_magic_test_starter.lua tools/test_potion_catalog_starter.lua tools/test_property_starter_cleanup.lua tools/test_ward_enemy.lua tools/test_weapon_poison_starter.lua
python3 tools/test_console_grant_coverage.py
```

TESTED / PASS: console/consumer models, active registration audit and syntax.
The real console fixture checks early rejection, explicit dispatch/setup/repeat,
fresh state versus current saved carry activation, no load-time setup and chest
entry/reentry versus explicit fill. Existing consumers retain configured stock,
skills/spells, native staff records/payment and ordinary purchases. Active
registration audit must prevent autonomous provisioning; historical commented-out
fixtures remain unregistered. Native event timing/grants remain UNTESTED.
[Acceptance](KNOWN_ISSUES.md#console-only-test-kit--2026-10-30).

## Mastery spell choices and revised tutorials — 2026-10-30

The reward feature and its dedicated positive test are removed. Use the current
[removal checks](#perk-skill-values-and-spell-reward-removal--2026-10-30); ordinary
spell-shop extraction and console-only kit checks remain separate. Tutorial-only
generation uses the existing builder; never patch official masters. Refresh
ready Reqtificator provenance after own addon/config edits and compare unchanged
equipment records/generated Lua.

## Native class input recovery and skill values — 2026-10-30

```sh
python3 tools/check_project.py --syntax scripts/Requiem/chargen_race_preview.lua scripts/Requiem/balance_config.lua tools/test_chargen_race_preview.lua --test tools/test_chargen_race_preview.lua tools/test_race_presentation.lua tools/test_chargen_bridge_stages.lua tools/test_chargen_sections.lua tools/test_profile_entry.lua tools/test_native_class_name.lua --registrations
python3 tools/test_native_startup_layouts.py
python3 tools/test_optional_ui_package.py
```

TESTED / PASS:3 syntax targets,6 model suites, native layouts, optional UI package
and209 registrations. The actual PLAYER model preserves the physical native ClassChoice independently
of the mode stack: check released shield/pause/camera, genuine Back/class actions,
foreign focus, stale callbacks and current recovery save/load. It must not claim
native modal dismissal or C++ creation-stage repair. Layout checks cover bounded
number viewports and visible gutters in one/two columns at small/Retina sizes.
No native addon changes, Reqtificator refresh or engine patch/build is required.
Native input/rendering remains [manual acceptance](KNOWN_ISSUES.md#native-class-input-recovery-and-skill-values--2026-10-30).

## Frontal race review and preview-first entry — 2026-10-30

```sh
python3 tools/check_project.py --syntax scripts/Requiem/chargen_race_preview.lua scripts/Requiem/chargen_bridge.lua scripts/Requiem/balance_config.lua --test tools/test_chargen_race_preview.lua tools/test_race_presentation.lua tools/test_chargen_bridge_stages.lua tools/test_chargen_sections.lua tools/test_profile_entry.lua tools/test_native_class_name.lua --registrations
python3 tools/test_native_startup_layouts.py
python3 tools/test_chargen_name_prompt.py
python3 tools/test_chargen_native_stages.py
python3 tools/build_chargen_name_prompt.py --check
python3 tools/test_optional_ui_package.py
```

The actual controller test verifies grouped card/body bounds, true frontal eye,
physical projection at1×/2×, rotated world-AABB corners, boosted-only skills,
empty section handling and exact offset restoration. Its independent native-modal
reproducer records that stock ClassChoice survives mode replacement; it does NOT
claim the underlying native issue is fixed. First-offer/current-save tests cover
the Requiem-only entry before the native editor and consumed/retry receipts.

The existing builder now owns both ClassNPC and RaceNPC script overrides/UTF8
exports in RU/EN. The one-time --source bootstrap reads the original master and
writes only own addon records; normal --check uses owned records. Preserve all
non-SCTX fields, voices, native SayDone/state40 delay and unrelated records.
After addon changes refresh ready Reqtificator and compare1302 equipment records/
generated Lua. The separately authorized2026-10-31 engine experiment is outside
these normal core checks. Native restart/acceptance remains separate.
[Contract](DESIGN/UI.md#frontal-race-review-and-preview-first-entry--2026-10-30).

## Alchemy selected ingredients — 2026-10-30

```sh
python3 tools/check_project.py --syntax scripts/Requiem/alchemy_mvp_player.lua tools/test_alchemy_cooking_keyboard.lua tools/test_crafting_availability_ui.lua --test tools/test_alchemy_cooking_keyboard.lua tools/test_crafting_availability_ui.lua
```

TESTED / PASS: four selected cards between choices/result, actual full inventory
counts and icon/name rows, selection across filters, remove/Clear, pending/stale
callbacks, current lifecycle and right apparatus placement. Actual resultCard
bounds include ten rows at800×600/960×540/1024×768/1600×900. RU/EN selected header
is present. Native acceptance remains [UNTESTED](KNOWN_ISSUES.md#alchemy-selected-ingredient-panel--2026-10-30).

## Compact smithing weapon descriptions — 2026-10-30

```sh
python3 tools/check_project.py --syntax scripts/Requiem/inventory_compact_stats.lua scripts/Requiem/item_picker_ui.lua scripts/Requiem/smithing_crafting_ui.lua scripts/Requiem/smithing_upgrade.lua tools/test_inventory_compact_stats.lua tools/test_smithing_weapon_summary.lua tools/test_smithing_keyboard_navigation.lua tools/test_sanguine_smithing.lua --test tools/test_inventory_compact_stats.lua tools/test_smithing_weapon_summary.lua tools/test_smithing_keyboard_navigation.lua tools/test_sanguine_smithing.lua tools/test_gem_powder_forge.lua tools/test_inventory_smithing_menu.lua tools/test_item_picker_keyboard.lua tools/test_enchant_spell_keyboard.lua
```

TESTED / PASS: shared IE damage/type exports, real picker RU/EN summaries, object
versus recipe identity, ordinary maximum and ranged total, exact weight rounding,
missing Combat API, projected future/current temper ratio and generated/protected
prices. Actual builders cover summary opt-in for result/source hover, stale hover,
small logical windows and wrapping. Existing service/transaction/perk consumers
pass. Native appearance remains [UNTESTED](KNOWN_ISSUES.md#smithing-compact-weapon-summaries--2026-10-30).

## Crafting notifications and apparatus captions — 2026-10-30

```sh
python3 tools/check_project.py --syntax scripts/Requiem/smithing_crafting_ui.lua scripts/Requiem/smithing_upgrade.lua scripts/Requiem/balance_config.lua tools/test_gem_powder_forge.lua tools/test_smithing_keyboard_navigation.lua --test tools/test_gem_powder_forge.lua tools/test_smithing_keyboard_navigation.lua tools/test_crafting_availability_ui.lua tools/test_inventory_smithing_menu.lua tools/test_smithing_tool_uses.lua
python3 tools/check_project.py --syntax scripts/Requiem/item_picker_ui.lua scripts/Requiem/alchemy_mvp_player.lua tools/test_item_picker_keyboard.lua tools/test_alchemy_cooking_keyboard.lua --test tools/test_item_picker_keyboard.lua tools/test_alchemy_cooking_keyboard.lua tools/test_chargen_sections.lua tools/test_enchant_spell_keyboard.lua
```

TESTED / PASS: native-notification call/options during open UI, success/failure,
per-batch count/cost, matching-result dedup and shared visible result/layout
consumers. All four apparatus tabs use real RU/EN captions at narrow/wide sizes;
read-only bundled MysticCards metrics give105px for «Кальцинатор» at17px and94px
at15px, now within118/96px active caption widths. Other tab defaults/consumers pass.
Real OpenMW notification timing and corrected captions remain UNTESTED; see
[acceptance](KNOWN_ISSUES.md#native-crafting-completion-notifications--2026-10-30).

## Crafting companions and hammer uses — 2026-10-30

```sh
python3 tools/check_project.py --syntax scripts/Requiem/item_picker_ui.lua scripts/Requiem/alchemy_mvp_player.lua scripts/Requiem/smithing_crafting_ui.lua scripts/Requiem/smithing_upgrade.lua scripts/Requiem/smithing_tools.lua scripts/Requiem/smithing_upgrade_global.lua scripts/Requiem/balance_config.lua tools/test_item_picker_keyboard.lua tools/test_crafting_availability_ui.lua tools/test_alchemy_cooking_keyboard.lua tools/test_smithing_keyboard_navigation.lua tools/test_gem_powder_forge.lua tools/test_inventory_smithing_menu.lua tools/test_projectile_smithing_policy.lua tools/test_sanguine_smithing.lua tools/test_smithing_tool_uses.lua --test tools/test_item_picker_keyboard.lua tools/test_context_probe_keyboard.lua tools/test_enchant_spell_keyboard.lua tools/test_perk_constellation_preview.lua tools/test_crafting_availability_ui.lua tools/test_alchemy_cooking_keyboard.lua tools/test_smithing_keyboard_navigation.lua tools/test_inventory_smithing_menu.lua tools/test_projectile_smithing_policy.lua tools/test_smithing_tool_uses.lua tools/test_gem_powder_forge.lua tools/test_sanguine_smithing.lua
```

Actual builders cover800×600,960×540,1024×768,1600×900 and Retina logical views,
material tabs, visible result statistics, right tool panes, keyboard/wheel focus,
service/processing paths, paused modes, current-load cleanup and stale hover.
Tool-use tests run real shared rules/GLOBAL and extracted actual PLAYER save,
load and protected-apply callbacks: exact instances, stacks/last use, one-use
output batches, failed stages, services, both protected save boundaries, native
write/split/return retries and no duplicated wear/output/XP. Projectile/Sanguine
fixture armor-price imports are isolated because it supplies only native records
under test; production price data is unchanged. Real rendering and engine item
operations remain [manual acceptance](KNOWN_ISSUES.md#crafting-companion-windows-and-hammer-use--2026-10-30).

## Race selection and full-body review — 2026-10-30

```sh
python3 tools/check_project.py --syntax scripts/Requiem/chargen_race_preview.lua scripts/Requiem/chargen_bridge.lua scripts/Requiem/race_presentation.lua scripts/Requiem/leveling.lua scripts/Requiem/balance_config.lua --test tools/test_chargen_race_preview.lua tools/test_race_presentation.lua tools/test_class_stat_preview.lua tools/test_chargen_bridge_stages.lua tools/test_chargen_staged_profile.lua tools/test_chargen_sections.lua tools/test_profile_entry.lua tools/test_native_class_name.lua tools/test_level_xp_debug.lua tools/test_perk_owner_integration.lua tools/test_perk_constellation_preview.lua --registrations
python3 tools/test_native_startup_layouts.py
python3 tools/test_native_class_name_layout.py
python3 tools/test_native_chargen_host.py
python3 tools/test_optional_ui_package.py
```

The actual PLAYER/GLOBAL fixture checks the native40→41 hold, delayed ack,
first/repeated native acceptance, Back/Edit/Continue, camera/FOV/bounding framing,
foreign mode/pause cleanup, current native/preview saves and stale transactions.
The real race/skill/trait model checks19 canonical skills, explicit race/sex
baseline sharing, complete RU/EN effects and no actor/progression writes. Layout
checks include hidden native required widgets, fixed real native acceptance
button, locally bundled resource ordering/Client/VScroll/row skin, actual owned
PNG atlas data, active VFS skins/fonts and package inclusion (209 registrations).

Models do not prove actual appearance/camera occlusion, fonts or dock speech.
Full restart/fresh-game acceptance is separate. No addon/Reqtificator rebuild or
ZIP is required because native script records/equipment stay unchanged.
[Contract](DESIGN/UI.md#race-selection-and-full-body-review--2026-10-30),
[pending](KNOWN_ISSUES.md#race-selection-and-full-body-review--2026-10-30).

## Probe popup and original tool/book stock — 2026-10-30

```sh
python3 tools/check_project.py --syntax scripts/Requiem/context_actions_player.lua scripts/Requiem/alteration_test_starter_global.lua scripts/Requiem/balance_config.lua tools/test_context_probe_keyboard.lua tools/test_crafting_book_loading.lua --test tools/test_context_probe_keyboard.lua tools/test_crafting_book_loading.lua tools/test_cliff_racer_starter.lua
```

The actual probe chooser/shared-row model requires no hover handler, retaining
inline item data and all selection/inspection dispatch tests. Book models cover
physical copies of the canonical catalog with no read event until normal use;
ordinary knowledge/perk/save tests remain. Compare the starter's explicit tool
IDs against original Morrowind LOCK/PROB records; Tribunal/Bloodmoon add none.
Native [acceptance remains pending](KNOWN_ISSUES.md#probe-popup-removal-and-revised-test-stock--2026-10-30).

## Apparatus subwindow and test tools — 2026-10-30

```sh
python3 tools/check_project.py --syntax scripts/Requiem/alchemy_mvp_player.lua scripts/Requiem/alteration_test_starter_global.lua scripts/Requiem/balance_config.lua tools/test_alchemy_cooking_keyboard.lua --test tools/test_alchemy_cooking_keyboard.lua tools/test_crafting_availability_ui.lua tools/test_cliff_racer_starter.lua
```

Use the actual alchemy controller/shared UI model for modal tool selection,
background input blocking, current/stale callbacks, tooltip lifetime, small/Retina
geometry, resize, paused foreign-mode and current-load cleanup, plus existing
ingredient/availability gates. Starter verification includes a temporary
smoke of its actual grant block against loaded-record lists, Skeleton Key,
technical-wrench exclusion and five configured hammers; no new receipt/duplicate
test machinery. Native appearance/input/issuance remain
[manual acceptance](KNOWN_ISSUES.md#apparatus-subwindow-and-test-tools--2026-10-30).

## Unified alchemy and tool lists — 2026-10-30

```sh
python3 tools/check_project.py --syntax scripts/Requiem/alchemy_mvp_effects.lua scripts/Requiem/alchemy_mvp_global.lua scripts/Requiem/alchemy_mvp_player.lua scripts/Requiem/potion_balance_rules.lua scripts/Requiem/potion_catalog.lua scripts/Requiem/potion_catalog_content.lua scripts/Requiem/potion_effect_priority_player.lua scripts/Requiem/smithing_crafting_ui.lua scripts/Requiem/smithing_upgrade.lua --test tools/test_alchemy_cooking_keyboard.lua tools/test_crafting_availability_ui.lua tools/test_smithing_keyboard_navigation.lua tools/test_gem_powder_forge.lua tools/test_inventory_smithing_menu.lua tools/test_potion_balance.lua tools/test_alchemy_cures.lua tools/test_potion_effect_priority.lua tools/test_potion_replacements.lua tools/test_ingredient_rebalance.lua tools/test_gem_powder_alchemy.lua tools/test_potion_invisibility_content.lua tools/test_potion_invisibility.lua tools/test_potion_normalization.lua tools/test_weapon_poison.lua tools/test_alchemy_poison.lua
```

Models cover actual UI controls/guards, all-result brewing and separate caps,
153 canonical bottles plus15 internal payloads, known-only preview, beneficial
pricing, exact mixed tier recognition, native queue flags/receipts and current
save/retry without duplicated adverse application. They do not model native
resisted damage, knockout animation or font fit. Use the
[native acceptance checklist](KNOWN_ISSUES.md#unified-alchemy-and-tool-lists--2026-10-30).

## Perk attribute hover descriptions — 2026-10-30

```sh
python3 tools/check_project.py --syntax scripts/Requiem/character_attribute_presentation.lua scripts/Requiem/perk_constellation_preview.lua tools/test_character_attribute_presentation.lua tools/test_perk_constellation_preview.lua --test tools/test_character_attribute_presentation.lua tools/test_perk_constellation_preview.lua tools/test_perk_character_model.lua tools/test_character_stats.lua tools/test_level_xp_debug.lua tools/test_character_descriptions.lua --registrations
```

2026-11-08 refinement: actual shared presenter/gameplay curves and reward renderer
cover all seven RU/EN attributes, separate benefit lines, threshold/anchor values,
flat/percent/whole-point units, before/after selection, deselect/reset and no
stat mutation. Current modified80 with base40 previews80 -> 81; hidden native
Speed999 reads source80. Description caching, bounded native scrolling, row-to-
popup focus transfer, cleanup/revision guards and prior perk/Character/Stats/
level-reward/save consumers pass. Native font/input fit remains a
[manual check](KNOWN_ISSUES.md#perk-attribute-hover-descriptions--2026-10-30).

## Startup presentation and paper-stage perks — 2026-10-30

```sh
python3 tools/check_project.py --syntax scripts/Requiem/chargen_post_editor.lua scripts/Requiem/leveling.lua scripts/Requiem/perk_stats_autopen.lua scripts/Requiem/perk_constellation_preview.lua scripts/Requiem/perk_framework_integration.lua scripts/Requiem/balance_config.lua --test tools/test_chargen_sections.lua tools/test_chargen_staged_profile.lua tools/test_class_stat_preview.lua tools/test_level_xp_debug.lua tools/test_perk_owner_integration.lua tools/test_perk_constellation_preview.lua tools/test_profile_entry.lua tools/test_native_class_name.lua tools/test_chargen_bridge_stages.lua tools/test_requiem_ui_navigation.lua --registrations
python3 tools/test_native_class_name_layout.py
python3 tools/test_native_startup_layouts.py
python3 tools/test_native_chargen_host.py
python3 tools/test_chargen_name_prompt.py
python3 tools/test_chargen_native_stages.py
python3 tools/build_chargen_name_prompt.py --check
python3 tools/test_optional_ui_package.py
```

Staged profile tests use real leveling/perk owners: intended skill thresholds,
current save/purchases/pool and final stat gate; actual controller tests cover
Inventory-only early grant without auto-opening, saved funding receipt, no late toast,
all13 VFS/DDS sign artwork/text, hidden Alchemy and named-pause cleanup. The
native-host test executes installed omw/ui.lua queue ordering when available;
C++ window lifecycle is a model, not a live rendering claim. Native layout tests
check engine-required widgets, geometry, stock skins/fonts and package inclusion.
Native voice/timing/input/appearance require a full restart/fresh-game acceptance.

The owned native builder now also preserves original seal speech with automatic
review continuation. Rebuild owned addons through that same builder, then run
ready Reqtificator against the current profile. Verify1302 equipment payload
records and generated Lua are byte-identical before/after; only native master
sizes/fingerprints/report provenance should change. No ZIP/distribution rebuild.
[UI](DESIGN/UI.md#startup-presentation-and-paper-stage-perks--2026-10-30),
[pending](KNOWN_ISSUES.md#startup-presentation-and-paper-stage-perks--2026-10-30).

## Birthsign text and tutorial menu access — 2026-10-29

```sh
python3 tools/check_project.py --syntax scripts/Requiem/chargen_post_editor.lua scripts/Requiem/gameplay_input.lua scripts/Requiem/sprint_input.lua optional/requiem_ui/scripts/RequiemUI/navigation_player.lua tools/test_chargen_sections.lua tools/test_gameplay_input.lua tools/test_gameplay_hotkey_consumers.lua tools/test_requiem_ui_navigation.lua --test tools/test_chargen_sections.lua tools/test_profile_entry.lua tools/test_native_class_name.lua tools/test_gameplay_input.lua tools/test_gameplay_hotkey_consumers.lua tools/test_requiem_ui_navigation.lua tools/test_menu_hotkeys.lua tools/test_casting_menu_input.lua tools/test_favorites_player.lua tools/test_requiem_ui_menu_close.lua --registrations
python3 tools/test_native_class_name_layout.py
python3 tools/test_optional_ui_package.py
```

The actual picker loads all13 real catalogue entries/balance parameters and RU/EN
prose without core.magic. Check one ordered column, all effects in full text,
no icon/hover metadata or extra headings, four logical sizes/Retina and unchanged
pending/stale/current-save flow. The shared owner model distinguishes strict
gameplay and native navigation with isolated script caches. Native paper-stage
permission is available before isCharGenFinished; a counterfactual old navigation
gate fails that precise test. Keep native permission/control checks and other
UI/gameplay consumers. No native addon/Reqtificator build is needed.

The native naming layout must inherit skin text color; a raw layout fontcolour
token is not resolved by MyGUI's TextColour property parser. Native rendering
and actual tutorial Tab behavior require restart/acceptance separately.
On macOS with the installed MyGUI library and clang++, the XML test also compiles
a temporary read-only parser probe, verifying raw token RGBA0,0,0,0 against an
opaque numeric color; other hosts explicitly skip this optional native probe.
[Contract](DESIGN/UI.md#birthsign-text-presentation-and-tutorial-navigation--2026-10-29),
[pending checks](KNOWN_ISSUES.md#birthsign-text-and-tutorial-menu-access--2026-10-29).

## Class values and skill-page specialization — 2026-10-29

```sh
python3 tools/check_project.py --syntax scripts/Requiem/chargen_post_editor.lua scripts/Requiem/leveling.lua scripts/Requiem/item_picker_ui.lua scripts/Requiem/balance_config.lua tools/test_class_stat_preview.lua tools/test_chargen_sections.lua tools/test_crafting_availability_ui.lua --test tools/test_class_stat_preview.lua tools/test_level_xp_debug.lua tools/test_chargen_sections.lua tools/test_profile_entry.lua tools/test_native_class_name.lua tools/test_crafting_availability_ui.lua
```

All 7 syntax targets and 6 suites PASS in scoped groups. The authoritative
preview model checks no writes/initialization, race/sex, actual 19-skill model,
virtual racial maxima, Major/Minor/spec/favored bonuses, floor/cap, missing race,
debug base values and equality with final application. UI models cover two tabs,
inline specialization, values/roles within fixed bounds, selection changes and
reset, no actor/stage mutation, all recent native flow/save/HUD guards, font
options and display-only underscore cleanup. Shared ordinary tooltip defaults
remain covered. Native visual fit is a separate acceptance check.
[Contract](DESIGN/UI.md#class-values-and-skill-page-specialization--2026-10-29),
[native checks](KNOWN_ISSUES.md#class-values-and-skill-page-specialization--2026-10-29).

## Native-stage class and birthsign menus — 2026-10-29

The permission/pause regression fixture refuses Interface before native
completion and stops simulation updates under the owned editor pause/native
name modes. The2026-10-30 host is hidden Alchemy; MainMenu was superseded.
Early class/sign must still render through onFrame; late debug profiles use
Interface. It checks exact host cleanup before tutorial release, pending event
replay while paused and final direct stat application only in onUpdate. The
native field contract compares MW_TextEdit with the stock CreateClass and its
registered editable text client; skin presence alone is not an input test.
An isolated counterfactual changing only the unfinished host back to Interface
fails the realistic fixture at editor opening; current production passes.
Foreign Console frames also reject queued old choice/footer/tab actions.

```sh
python3 tools/check_project.py --syntax scripts/Requiem/chargen_post_editor.lua scripts/Requiem/chargen_bridge.lua tools/test_chargen_sections.lua tools/test_profile_entry.lua tools/test_native_class_name.lua tools/test_chargen_bridge_stages.lua --test tools/test_chargen_sections.lua tools/test_profile_entry.lua tools/test_native_class_name.lua tools/test_chargen_bridge_stages.lua tools/test_birthsigns.lua --registrations
python3 tools/test_native_class_name_layout.py
python3 tools/test_chargen_name_prompt.py
python3 tools/test_chargen_native_stages.py
python3 tools/build_chargen_name_prompt.py --check
```

The existing builder now owns both the narrow prompt and authenticated native
birthsign stage region. Omit `--check` to rebuild the owned RU/EN SCTX/exports;
never modify source masters. Preserve all other native records and SCPT fields.
After own-addon writes, rerun the ready Reqtificator against current config and
verify its1302equipment payload records/generated Lua remain byte-identical;
only source fingerprints and master header sizes should change for this task.
No new distribution build or archive is needed.

Models exercise paused native observation, name→early class draft, original
sign-stage request, Back and pending guards, current stage/HUD/save/receipt
replay, final native-completion apply/point grant once, late-event suppression
and unchanged debug profile. They do not prove native SCPT compilation, actual
focus/modal timing or rendered skins. Full restart/fresh-game acceptance is
separate. [Contract](DESIGN/UI.md#class-selection-flow--native-name-only--2026-10-29),
[pending checks](KNOWN_ISSUES.md#native-class-name-only--2026-10-29).

## Class choice descriptions — 2026-10-29

```sh
python3 tools/check_project.py --syntax scripts/Requiem/chargen_post_editor.lua scripts/Requiem/item_picker_ui.lua scripts/Requiem/balance_config.lua tools/test_chargen_sections.lua tools/test_crafting_availability_ui.lua --test tools/test_chargen_sections.lua tools/test_crafting_availability_ui.lua tools/test_profile_entry.lua tools/test_native_class_name.lua tools/test_item_picker_keyboard.lua
```

All 5 syntax targets and 5 suites PASS in scoped groups. Actual-controller RU/EN
checks hover every specialization/attribute/skill, distinguish tooltip/main
Elements, preserve drafts, and cover repeated movement, focus loss, selection,
tab/reset/Birthsign/close cleanup and stale callback guards. Native/mock skill
records and real virtual descriptions exercise canonical sources. Shared checks
cover opt-in layer/logical bounds, wrapped full UTF-8 paragraphs, hash escaping,
cache refresh after geometry/layer/text changes and unchanged ordinary item rows.
No model result certifies native font fit or pointer event delivery.
[Contract](DESIGN/UI.md#class-choice-descriptions--2026-10-29),
[native checks](KNOWN_ISSUES.md#class-choice-descriptions--2026-10-29).

## Active page title background — 2026-10-29

```sh
python3 tools/check_project.py --syntax scripts/Requiem/item_picker_ui.lua tools/test_item_picker_keyboard.lua tools/test_chargen_sections.lua --test tools/test_item_picker_keyboard.lua tools/test_chargen_sections.lua tools/test_alchemy_cooking_keyboard.lua tools/test_enchant_spell_keyboard.lua
```

All 3 syntax targets and 4 focused suites PASS in scoped groups. The active title
slot matches the shared selection surface, including a nondefault alpha; neighbor
slots have no fill. Check actual class body/header equality, one-/two-page cases,
RU/EN names, stable geometry, guarded clicks and unchanged closed mode segments.
Consumer models retain enchanting selections/scroll and pending transaction gates.
Native appearance remains UNTESTED.
[Contract](DESIGN/UI.md#visible-section-navigation--2026-10-29),
[native checks](KNOWN_ISSUES.md#visible-section-navigation--2026-10-29).

## Class alignment and selection contrast — 2026-10-29

```sh
python3 tools/check_project.py --syntax scripts/Requiem/chargen_post_editor.lua scripts/Requiem/ui_style.lua scripts/Requiem/item_picker_ui.lua scripts/Requiem/balance_config.lua scripts/Requiem/enchanting_player.lua optional/requiem_ui/scripts/RequiemUI/favorites_menu.lua tools/test_chargen_sections.lua tools/test_crafting_availability_ui.lua tools/test_perk_constellation_preview.lua tools/test_favorites_menu.lua --test tools/test_chargen_sections.lua tools/test_profile_entry.lua tools/test_native_class_name.lua tools/test_crafting_availability_ui.lua tools/test_item_picker_keyboard.lua tools/test_perk_constellation_preview.lua tools/test_alchemy_cooking_keyboard.lua tools/test_spell_buying.lua tools/test_teleport_keyboard_navigation.lua tools/test_context_probe_keyboard.lua tools/test_lockpick_keyboard_navigation.lua tools/test_enchant_spell_keyboard.lua tools/test_favorites_menu.lua tools/test_disenchant_layout.lua tools/test_recharge_service_pricing.lua
```

All 10 syntax targets and 15 suites PASS in scoped groups. Class geometry now
models native Flex axes (align main, arrange cross) and calculates the actual
horizontal centers of all three name labels, navigation, choices, bottom hint
and counts. Tests retain stable page/footer geometry, all 19 skills and normal/
debug/save flows. The pre-task controller fails the no-dimming check; restoring
only its editor-axis settings reproduces the 84px error (458 vs 542). Transparent
class/Birthsign hosts still consume pointer input. Shared consumers verify
selection/shell opacity roles, composed opacity (0.60 shell plus 0.50 overlay
produces 0.80), existing navigation, quotes and transactions.
Native rendering remains UNTESTED; the older Flex model's passing result did
not certify horizontal alignment.
[Contract](DESIGN/UI.md#shared-selection-surfaces--2026-10-29),
[native checks](KNOWN_ISSUES.md#shared-selection-surfaces--2026-10-29).

## Shared selection surfaces — 2026-10-29

```sh
python3 tools/check_project.py --syntax scripts/Requiem/chargen_post_editor.lua scripts/Requiem/item_picker_ui.lua scripts/Requiem/perk_constellation_preview.lua scripts/Requiem/balance_config.lua scripts/Requiem/spell_buying_player.lua scripts/Requiem/mysticism_teleport_player.lua scripts/Requiem/context_ui.lua scripts/Requiem/security_lockpicking_player.lua optional/requiem_ui/scripts/RequiemUI/favorites_menu.lua tools/test_chargen_sections.lua tools/test_crafting_availability_ui.lua tools/test_spell_buying.lua tools/test_teleport_keyboard_navigation.lua tools/test_context_probe_keyboard.lua tools/test_lockpick_keyboard_navigation.lua tools/test_mysticism_teleport.lua tools/test_item_release_executors.lua tools/test_favorites_menu.lua --test tools/test_chargen_sections.lua tools/test_profile_entry.lua tools/test_native_class_name.lua tools/test_perk_constellation_preview.lua tools/test_item_picker_keyboard.lua tools/test_crafting_availability_ui.lua tools/test_alchemy_cooking_keyboard.lua tools/test_spell_buying.lua tools/test_enchant_spell_keyboard.lua tools/test_teleport_keyboard_navigation.lua tools/test_context_probe_keyboard.lua tools/test_lockpick_keyboard_navigation.lua tools/test_item_release_executors.lua tools/test_favorites_menu.lua
```

All 18 changed syntax targets and 14 suites PASS in scoped groups. Models cover
shared configurable inner opacity without changing explicit result/outer roles,
centered class lists and fixed bottom hints, real 19-skill RU/EN geometry,
consumer row bounds, decoration event propagation, selection/scroll/transaction
state and current save flows. Favorites checks its existing core dependency,
layer order, a non-default opacity, five viewports and resizing.

The additional `python3 tools/check_project.py --test tools/test_mysticism_teleport.lua`
currently fails before UI because its engine mock is installed after the spell
profile import. The identical pre-task failure was reproduced; do not report
that wider suite PASS. Its wrapper fixture is updated, and focused teleport
keyboard/item-release consumers pass. Native rendering remains a separate check.
[Contract](DESIGN/UI.md#shared-selection-surfaces--2026-10-29),
[native acceptance](KNOWN_ISSUES.md#shared-selection-surfaces--2026-10-29).

## Stable class pages — 2026-10-29

Compact-heading follow-up: `python3 tools/check_project.py --syntax scripts/Requiem/chargen_post_editor.lua tools/test_chargen_sections.lua --test tools/test_chargen_sections.lua tools/test_profile_entry.lua tools/test_native_class_name.lua`
passes 2 syntax targets and 3 models. Check the single 26px class-name row inside
a 34px block, absent redundant label/explanation and concise RU/EN heading;
normal/debug/name ownership and stable geometry remain covered.

Horizontal-specialization follow-up retains centered 624x42 geometry and now
checks the ordinary left stripe, shared text color and selected fill. The latest
user choice supersedes text-only colors; no separate palette remains.

Stripe-selection check: `python3 tools/check_project.py --syntax scripts/Requiem/chargen_post_editor.lua scripts/Requiem/balance_config.lua tools/test_chargen_sections.lua --test tools/test_chargen_sections.lua`
passes 3 syntax targets and 1 model, checking explicit selected/unselected styling
through switching, reset and load, as well as retained normal/debug flows.
Native appearance is a separate check.

Broader stable-page checks:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/chargen_post_editor.lua scripts/Requiem/balance_config.lua tools/test_chargen_sections.lua --test tools/test_chargen_sections.lua tools/test_profile_entry.lua tools/test_native_class_name.lua
```

The actual controller compares navigation, page, hint, choice-center, count and
footer geometry across all sections, plus profile/save flows. RU/EN geometry
uses the real skill model and weapon specializations with 27 native-record mocks:
19 active skills, groups 6/7/6, grid 814x226, every button inside the common body.
Earlier regressions rejected the 350 -> 392 body-height mismatch and hint-above
layout. Native rendering/font scale remains separate from model verification.
[Contract](DESIGN/UI.md#visible-section-navigation--2026-10-29),
[native recheck](KNOWN_ISSUES.md#stable-class-pages--2026-10-29).

## Inventory crafting entry points — 2026-10-29

```sh
python3 tools/check_project.py --syntax scripts/Requiem/alchemy_mvp_player.lua scripts/Requiem/enchanting_player.lua scripts/Requiem/smithing_upgrade.lua scripts/Requiem/smithing_upgrade_global.lua scripts/Requiem/smithing_tools.lua tools/test_alchemy_cooking_keyboard.lua tools/test_staff_enchanting_ui.lua tools/test_inventory_smithing_menu.lua --test tools/test_alchemy_cooking_keyboard.lua tools/test_staff_enchanting_ui.lua tools/test_inventory_smithing_menu.lua tools/test_smithing_keyboard_navigation.lua tools/test_menu_hotkeys.lua
```

Models cover real menu controllers/hammer dispatch and same-mode inventory
visibility; they do not certify native rendering or event timing. Additional
projectile/sanguine smithing suites currently fail in pre-existing armor economy
validation, reproduced with pre-task sources. No addon rebuild or registration
change is needed. [Native checks](KNOWN_ISSUES.md#inventory-crafting-entry-points--2026-10-29).

## Visible section navigation — 2026-10-29

```sh
python3 tools/check_project.py --syntax scripts/Requiem/item_picker_ui.lua scripts/Requiem/balance_config.lua tools/test_item_picker_keyboard.lua tools/test_chargen_sections.lua --test tools/test_item_picker_keyboard.lua tools/test_alchemy_cooking_keyboard.lua tools/test_crafting_availability_ui.lua tools/test_chargen_sections.lua tools/test_profile_entry.lua tools/test_native_class_name.lua tools/test_staff_enchanting_ui.lua tools/test_enchant_spell_keyboard.lua tools/test_physical_staff_enchanting.lua tools/test_recharge_service_pricing.lua tools/test_disenchant_layout.lua
```

The centered-title refinement passes all 4 changed syntax targets and 11 model
suites in scoped groups. Tests use the actual helper and menu controllers with
mocked OpenMW APIs. They cover full RU/EN labels, centered current/gray neighbor
sizes and cyclic order, direct clicks and one/two-page behavior without duplicate
neighbors, absence of page frames/arrows, retained closed mode segments and
bounded geometry, selection persistence, class flows and pending/stale callbacks. The
class fixture also exercises a configured three-Major/three-Minor class; this is
a fixture variation, not a change to production class counts. The availability
fixture supplies its required `openmw.input` mock.

No .omwscripts change or generated native rebuild is required. Restart OpenMW
for native RU/EN appearance, pointer and font/scale acceptance; model checks do
not certify native rendering. [Contract](DESIGN/UI.md#visible-section-navigation--2026-10-29),
[pending checks](KNOWN_ISSUES.md#visible-section-navigation--2026-10-29).

## Menu-safe gameplay input — 2026-10-29

```sh
python3 tools/check_project.py --syntax scripts/Requiem/gameplay_input.lua scripts/Requiem/sprint_input.lua scripts/Requiem/item_picker_ui.lua scripts/Requiem/chargen_post_editor.lua scripts/Requiem/perk_stats_autopen.lua scripts/Requiem/smithing_upgrade.lua scripts/Requiem/enchanting_player.lua scripts/Requiem/cooking_player.lua scripts/Requiem/casting_controller_player.lua scripts/Requiem/guard.lua scripts/Requiem/marksman_aim_player.lua scripts/Requiem/ability_system.lua scripts/Requiem/staff_test_player.lua scripts/Requiem/offhand_throw_test_player.lua scripts/Requiem/charge_contact_assist.lua optional/requiem_ui/scripts/RequiemUI/favorites_player.lua optional/requiem_ui/scripts/RequiemUI/navigation_player.lua optional/requiem_ui/scripts/RequiemUI/menu_closer.lua --test tools/test_gameplay_input.lua tools/test_menu_hotkeys.lua tools/test_gameplay_hotkey_consumers.lua tools/test_casting_menu_input.lua tools/test_item_picker_keyboard.lua tools/test_profile_entry.lua tools/test_chargen_sections.lua tools/test_native_class_name.lua tools/test_perk_constellation_preview.lua tools/test_favorites_player.lua tools/test_requiem_ui_navigation.lua tools/test_requiem_ui_menu_close.lua --registrations
python3 tools/test_optional_ui_package.py
```

The gate model uses separate helper copies with a real shared PLAYER interface,
paused sampling, custom focus before mode propagation, physical fallbacks and
native unfinished chargen. Consumer models execute actual handlers/controllers:
menu opening must cancel/refund, never simulate release, repeat an old hold or
toggle an owned menu. UI text/capture/navigation remain separate controls.
Run existing spell/scroll/item/staff and crafting keyboard consumer models when
changing those paths. No new .omwscripts entry or generated native rebuild is
needed. A full restart and native typing/menu/held-key acceptance remain separate
from mocked-engine verification.
[Contract](DESIGN/UI.md#gameplay-shortcuts-outside-menus--2026-10-29),
[pending checks](KNOWN_ISSUES.md#menu-safe-gameplay-input--2026-10-29).

## Native class name only — 2026-10-29

```sh
python3 tools/check_project.py --syntax scripts/Requiem/chargen_post_editor.lua scripts/Requiem/chargen_bridge.lua tools/test_native_class_name.lua --test tools/test_native_class_name.lua tools/test_profile_entry.lua
python3 tools/test_native_class_name_layout.py
python3 tools/test_chargen_name_prompt.py
python3 tools/build_chargen_name_prompt.py --check
```

The native widget contract preserves hidden C++ lookups; the controller model
executes actual Create/exit/redirect/blank-name and GLOBAL hold/release code.
The prompt-only model permits only the first localized MessageBox literal;
the native-stage model above separately permits the authenticated sign hold/
speech region. Other native records/SCPT fields and commands are retained.
To rebuild the owned prompt/stages, omit `--check`.
Native New Game input/rendering and controller shortcuts need separate checks;
restart to load the MyGUI resource and localized addon scripts.
[Contract](DESIGN/UI.md#class-selection-flow--native-name-only--2026-10-29),
[pending checks](KNOWN_ISSUES.md#native-class-name-only--2026-10-29).

## Dialogue-safe duels and Guard contact visuals — 2026-11-01

```sh
python3 tools/check_project.py --syntax scripts/Requiem/quest_duel_rules.lua scripts/Requiem/quest_duel_global.lua scripts/Requiem/quest_duel_actor.lua scripts/Requiem/guard.lua tools/test_quest_duel_owners.lua tools/test_unarmed_guard.lua --test tools/test_quest_duel_owners.lua tools/test_unarmed_guard.lua tools/test_quest_duel_action_permissions.lua tools/test_guard_ward_readiness.lua tools/test_unarmed_health_damage.lua --registrations
```

Models must keep the world unpaused while native Dialogue/Interface is open,
block initial and final pair hits, wait without expiring real reading time,
resume one native Combat package and retain saved post-result ceasefire. Guard
VFX tests enable actual feedback and count sparks/sound/animations for hands,
weapon/shield contact, genuine breaking hits and no-contact hold exhaustion;
ordinary idle lowering is valid. Native AI/animation/dialogue replay remains a
separate test. The broader shield-power chargen-healing fixture currently fails
identically with the pre-task Guard source; report separately, do not weaken it.

## Fork-only Giant Netch quest — 2026-11-01

2026-11-01 follow-up: the Fork no longer silences its wearer. The two historically
named `test_fork_*silence` files now verify no owned/native restriction, actual
Quick/Prepared eligibility and independent Silence preservation. Slave bracer
casting cases belong directly to their own fixture; they no longer extract the
Fork's former curse cases. Run the narrow shared consumers:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/unique_melee_enchantments.lua scripts/Requiem/item_passive_summaries.lua tools/test_fork_equipped_silence.lua tools/test_fork_constant_silence.lua tools/test_slave_bracer_silence.lua tools/test_owned_melee_payload_content.lua tools/test_reviewed_unique_weapons.lua tools/test_staff_tooltips.lua --test tools/test_fork_equipped_silence.lua tools/test_fork_constant_silence.lua tools/test_slave_bracer_silence.lua tools/test_owned_melee_payload_content.lua tools/test_staff_tooltips.lua tools/test_fork_challenge.lua tools/test_illusion_silence_casting.lua tools/test_item_passive_summaries.lua
```

The broader reviewed-weapon and Silence-provider models have independent fixture
failures at Trueflame source identity / missing `actorCanMaintain`; each was
reproduced with pre-removal Fork settings. Do not claim them passed. Private item
links are unchanged, so no addon rebuild is needed; LOAD empties the existing CE.
Refresh Reqtificator policy fingerprints using the explicit recorded order and
prove addon/generated Lua byte-identical. Native spell/reach acceptance pending.

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/combat.lua scripts/Requiem/quest_weapon_challenge_actor.lua scripts/Requiem/quest_weapon_challenge_global.lua tools/test_fork_challenge.lua --test tools/test_fork_challenge.lua tools/test_quest_duel_owners.lua tools/test_quest_weapon_native_hit.lua tools/test_fork_constant_silence.lua tools/test_fork_equipped_silence.lua tools/test_animal_combat.lua --registrations
python3 -m py_compile tools/build_fork_challenge.py tools/test_fork_challenge_native.py
python3 tools/test_fork_challenge_native.py
python3 tools/build_fork_challenge.py --check
```

`build_fork_challenge.py` updates only the3 owned addons. Read source masters
without edits; retire both old native death/equip result writers, preserve their
identities/locals and shrine gameplay commands, then localize the strict goal
and three journal entries. The native proof checks unrelated records/fields,
RU/EN source, exact reward ownership, idempotence and read-only master hashes.
It does not execute OpenMW's native compiler or establish live quest acceptance.

The Lua model executes actual LOCAL/GLOBAL owners plus the production final
Combat wrapper and installed native Combat tail. Check packet weapon identity,
actual death after queued Health commit, wrong-weapon-then-Fork, zero damage,
magic/poison/companions, healing overlap, projected overkill, acknowledged journal
retry and current save/load. Ordinary actors must register no polling owner.
Use the original world target for native acceptance, not a spawned duplicate.

After own addon changes refresh Reqtificator only after comparing equipment
payloads/generated Lua with the ready result. This pass used supported repeated
`--source` arguments from the ready report's `loadOrder`, with no `--config`,
and verified `--check` with the same explicit inputs. All1302 payloads/Lua are
identical; TES3 master sizes/source fingerprints changed. The active config has
unrelated RU/base order drift and Sun's Dusk; do not claim its `--check` PASS or
silently promote its two-item English boot-name changes. The report correctly
has no configuration-file hash for explicit inputs. Broader existing fixture
blockers and native acceptance checklist are in KNOWN_ISSUES.
[Contract](DESIGN/QUEST_DUELS.md#giant-netch-damage-only-from-the-fork--2026-11-01).

## Garding quest fist duel — 2026-10-29

2026-11-01 bounded grace/address correction: `test_quest_duel_owners` must prove
late-hit veto during grace and full ordinary damage after expiry without a cell
exit, for both outcomes, with saved remaining time rather than a renewed timer.
The developer value is `questDuels.postDuelGraceSeconds=2.0`. Native source checks
now review13 RU/EN replies in four topics, preserving result scripts/filters and
rejecting literal meta addresses or `%PCName` test-name substitution in this
quest's reviewed wording. Restart to load updated own addons. Rebuild all3 with
`build_garding_duel.py`, refresh ready Reqtificator metadata after proving
equipment payloads/generated Lua unchanged, then run its `--check`.

2026-11-01 observer integration: `test_small_animal_observer` also runs the real
generic NPC hit callback and Combat-start closure against actual published
active/ceasefire rules. Exercise sanctioned/missed pair contacts, stale prior
provocation, preparing/active/ending/ceasefire, native duel Combat, repeated
settled polls, current load, release and a different reference of the same ID.
Do not stub the quest predicate or the NPC's real Combat-entry closure. The
extracted poison-fixture closure must bind the real quest rule dependency too.

```sh
python3 tools/check_project.py --syntax scripts/Requiem/quest_duel_rules.lua scripts/Requiem/stealth_observer.lua tools/test_small_animal_observer.lua tools/test_weapon_poison_starter.lua --test tools/test_small_animal_observer.lua tools/test_quest_duel_owners.lua tools/test_quest_duel_action_permissions.lua tools/test_cliff_racer_observer.lua tools/test_stealth_native_gate.lua tools/test_npc_greeting.lua tools/test_dialogue_facing.lua tools/test_weapon_poison_starter.lua tools/test_illusion_calm_target.lua tools/test_illusion_calm_mass.lua --registrations
```

Native retest: restart or run `reloadlua` in ordinary console; leave a new
completed bout active nearby for several perception polls. The old
`START COMBAT AI ... reason=player-attack` loop must stop. Check visible walking,
late punches and retry; unit models alone do not prove these visuals.

2026-11-01 idle correction: the owner fixture must count every control setter,
including assigning the existing value. OpenMW marks the whole input snapshot
changed; ordinary Lua tables conceal this. A settled ceasefire must write no
NoAttack or Guard reset during native idle/turning or a different active fight.
An actual restarted active partner Combat is still canceled, and late damage
remains vetoed. Check quiet idle after both outcomes and current save/load in
the model; verify the visible correction in game after restart. Lua-only fix:
no native addon or Reqtificator generation required.

```sh
python3 tools/build_garding_duel.py --check
python3 tools/test_garding_duel_native.py
python3 tools/check_project.py --syntax scripts/Requiem/quest_duel_actor.lua scripts/Requiem/quest_duel_global.lua scripts/Requiem/balance_config.lua tools/test_quest_duel_owners.lua --test tools/test_quest_duel_owners.lua tools/test_quest_duel_action_permissions.lua tools/test_unarmed_health_damage.lua tools/test_unarmed_guard.lua tools/test_guard_ward_readiness.lua --registrations
```

The native builder patches only owned addons, never source masters. Verify
unrelated records/SCPT fields/other arena branches and alive quest rewards byte-
for-byte, native bridge command model, localized INFO/clones, the starting
greeting's manor cell filter and idempotence. A
source SCPT test does not run OpenMW's native compiler.

Actual-owner models exercise LOCAL/GLOBAL stat permissions, queued HitActions,
real stock Combat armor/difficulty boundary, saved actor identities/tokens,
nonlethal reservations, outcome proof/timeouts, exact reset acknowledgments,
spellbook permissions and current save/load. Action tests execute real cast,
scroll/item, ability/toggle, throw and aura consumers. Run relevant existing
consumer models once; pre-existing wider fixture failures are listed separately
in KNOWN_ISSUES. No full-suite PASS claim or external dependency edits.

2026-11-01: native acceptance is in `Vivec, St. Olms Haunted Manor`, not the
Arena. Use the original resident and a pre-bout save; prior Arena test saves are
not migrated. At quest50 talk to Garding, close dialogue and check the first
punch/GUI resume without assault bounty or bystander intervention, win/loss,
retry and saved ceasefire. No NPC/CELL override or forced player teleport.

After owned addon generation, run the ready Reqtificator against the current
active configuration. For this quest-only change all1302 equipment payload
records and generated Lua must remain byte-identical; only native TES3 master
sizes and source fingerprints change. Do not package an archive unless asked.
[Contract](DESIGN/QUEST_DUELS.md).

## Full unarmed Guard — 2026-10-29

```sh
python3 tools/check_project.py --syntax scripts/Requiem/guard.lua scripts/Requiem/balance_config.lua tools/test_unarmed_guard.lua --test tools/test_unarmed_guard.lua tools/test_shield_guard_powers.lua tools/test_shield_guard_transfer.lua tools/test_guard_ward_readiness.lua tools/test_staff_source_guard.lua tools/test_unarmed_health_damage.lua
```

The focused fixture executes the actual Guard owner and current player perk
hooks with engine/stat/animation boundaries mocked. Cover Player/NPC/biped
receivers and attackers, payable low-Fatigue ordinary/Perfect full absorption,
mixed Health/Fatigue, strict source/facing gates, same-packet deduplication,
cost/refund/recoil/XP, insufficient-Fatigue GuardBreak/recovery and unchanged
weapon/shield controls. Existing READY/item/staff/Health-only consumers remain
separate regressions. Native contact/animation/NPC choices/current-save behavior
need full restart and gameplay validation. No native addon rebuild required.
[Contract](DESIGN/COMBAT.md#full-unarmed-guard--2026-10-29).

## Fivefold fist Strength tuning — 2026-10-29

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua tools/test_unarmed_health_damage.lua --test tools/test_unarmed_health_damage.lua tools/test_all_melee_damage.lua
```

A numerical change to the existing derived Strength anchor needs no native
addon rebuild. Keep baseline health/reference and explicit item/spell bonuses
independent. The broader test_transmute_muscles currently fails missing
openmw.interfaces in armor_weight, identically with pre-change anchor50;
report it separately rather than weakening that unrelated fixture.
[Current values](DESIGN/ATTRIBUTES.md#human-fist-strength-tuning--2026-10-29).

## Human fist Health-only damage — 2026-10-29

```sh
python3 tools/check_project.py --syntax scripts/Requiem/combat.lua scripts/Requiem/balance_config.lua tools/test_all_melee_damage.lua tools/test_unarmed_health_damage.lua tools/test_belt_passives_content.lua tools/test_amulet_passives_content.lua tools/test_sanguine_combat_bonuses.lua tools/test_gauntlet_passives_content.lua tools/test_helmet_passives_content.lua tools/test_ring_passives_content.lua --test tools/test_unarmed_health_damage.lua tools/test_all_melee_damage.lua tools/test_belt_passives_content.lua tools/test_amulet_passives_content.lua tools/test_sanguine_combat_bonuses.lua tools/test_gauntlet_passives_content.lua tools/test_helmet_passives_content.lua tools/test_creature_unarmed_item_bonuses.lua tools/test_owned_melee_native_gate.lua tools/test_impact_weapon_classification.lua
python3 tools/build_creature_balance.py --check
```

The focused model reads the installed stock Combat tail. On another host set
REQUIEM_OPENMW_RESOURCES to the OpenMW resource directory containing vfs-mw;
the default is the installed macOS app resource path. No dependency file is
modified or copied into production. Check actual normalizer/config connectivity,
resource/mode/Strength/percentage/flat behavior, zero gates, one tail commit and
unchanged CREA/Sneak consumers. Armor/difficulty are explicit model boundaries.
Native collision/audio/blood/current-save acceptance is a separate restart test.
The full ring aggregate still has its pre-task charged-source assertion at20;
run/report it separately rather than bypassing that unrelated failure.
[Contract](DESIGN/COMBAT.md#human-fist-health-damage--2026-10-29).

## Native fist reach — 2026-10-29

The existing creature/native-combat builder owns fHandToHandReach alongside its
2 cadence settings. Change combat.handToHand.reach in Lua and rebuild the owned
addons; this is native generated output, not a runtime Lua record mutation.

```sh
python3 tools/build_creature_balance.py
python3 tools/build_creature_balance.py --check
python3 tools/test_creature_balance.py
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua --test tools/test_owned_melee_native_gate.lua tools/test_small_animal_attacks.lua tools/test_cliff_racer_attacks.lua tools/test_creature_attack_contact.lua
```

Check exact native Float, one GMST per addon, record count/idempotence and
unrelated-record preservation. Physical NPC fists and shared native empty-weapon
AI have different CREA scope; see the [contract](DESIGN/COMBAT.md#native-fist-reach--2026-10-29).
Live first/third-person reach and NPC/CREA closing need full restart and remain
separate from automated record/consumer verification.

## Unified level and perk window — 2026-10-29

```sh
python3 tools/check_project.py --syntax scripts/Requiem/leveling.lua scripts/Requiem/levelup_ui.lua scripts/Requiem/perk_constellation_preview.lua scripts/Requiem/balance_config.lua tools/test_level_xp_debug.lua tools/test_perk_constellation_preview.lua --test tools/test_level_xp_debug.lua tools/test_perk_constellation_preview.lua tools/test_perk_owner_integration.lua tools/test_requiem_ui_navigation.lua tools/test_gameplay_menus.lua
```

Models verify100→101 at commit, no duplicate point on rejected commit/current
load, surplus XP, fully validated reward allocation, sleep/console handoff and
pending reward persistence. The actual perk renderer covers two distinct
attributes, mutually exclusive resource choice, Reset, stale callbacks, refusal,
confirmation-to-overview, close/reopen, live native current/max resources, XP bar
clamping, in-place updates without resetting description scroll and logical
800x600/1280x720/1600x900/2560x1440 bounds. The later overlay refinement also
checks the actual shared class-panel template, topmost modal hierarchy above
All Skills, input shielding, Close/Activate/navigation guards, logical centering
and unchanged bounds with doubled Retina backing pixels. Existing ownership/199 perks/189 edges, navigation
and live-menu consumers PASS. Models do not verify native appearance/input.

For the presentation-only overlay change, the focused command is:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/perk_constellation_preview.lua tools/test_perk_constellation_preview.lua --test tools/test_perk_constellation_preview.lua tools/test_level_xp_debug.lua
```

2026-11-08 vertical-resource refinement: actual shared choice rows verify
identical attribute/resource label and value fonts, text bounds/alignment,
selection styles and320x28 design geometry. Health/Fatigue/Magicka share a
vertical column, stay inside their panel and do not overlap the allocation hint.
Five logical viewports640–2560 plus Retina, mutually exclusive +5, Reset/Confirm,
prior-level callbacks and progression/current-save models PASS. Native RU/EN
font and pointer acceptance remains pending.

The later value/message presentation pass needs only the actual renderer model
and its changed Lua syntax targets:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/perk_constellation_preview.lua tools/test_perk_constellation_preview.lua --test tools/test_perk_constellation_preview.lua
```

It also checks single numeric previews, white selection/restoration, absence of
horizontal decorative rules, native current-level/default message keys, missing
settings/localized fallback, scroll preservation, resizing and cleanup including
opening failures. These UI models do not establish native font rendering or the
actual profile's imported message language. Other progression owners are unchanged.

The subsequent single-level sequence/list selection checks are:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/leveling.lua scripts/Requiem/perk_constellation_preview.lua tools/test_level_xp_debug.lua tools/test_perk_constellation_preview.lua --test tools/test_level_xp_debug.lua tools/test_perk_constellation_preview.lua tools/test_perk_owner_integration.lua tools/test_item_picker_keyboard.lua tools/test_requiem_ui_navigation.lua
```

The core model covers2/3-level carried XP, exactly one next commit per confirmed
reward, no initial entry without sleep/debug commit, strict single-level amounts,
stale drafts, perk points and current-save resume midway. Renderer checks use
the actual shared row/accent helper: two-choice toggle, hidden/restored captions,
fresh drafts per level and rejected callbacks from the previous modal.

Restart OpenMW to load the new localized strings/layout, then use the commands
below. Test one ordinary bed sleep and one explicit debug commit; accumulated
levels must present sequential dialogs after the one initial sleep/commit. A previous level committed by the old
implementation is not retroactively compensated. No save migration or game save
was performed. [Native checklist](KNOWN_ISSUES.md#unified-level-and-perk-window--2026-10-29).

## Test character-level XP — 2026-10-29

After updating the Lua source, enter `reloadlua` in the ordinary game console
(`exit()` first if already in Lua mode), then `luap`. Complete and confirm the
Requiem character profile before using the helper.

```lua
I.RequiemLeveling.debugAddLevelXp()     -- Fill only the missing XP to the next level.
I.RequiemLeveling.debugAddLevelXp(500)  -- Alternatively, add a specified amount.
```

Use one of these commands. Success returns `true, addedXP, totalXP, requiredXP`;
failure returns `false, reason`. A ready bar receives zero XP from the no-argument
form. Explicit amounts accept finite non-negative numbers, including fractional
XP; negative/NaN/infinite values and overflow are rejected. The helper works with
all skills at100 and preserves their bases, progress and historical maxima.

For the normal path, close the console and sleep in a bed. To test the existing
reward UI immediately, run this in the same player Lua context and close the
console:

```lua
I.RequiemLeveling.commitReadyCharacterLevel()
```

The commit returns true only when XP is sufficient and no prior reward is still
unspent. It grants a real level, one perk point, two attribute points and one +5 resource choice;
this is not a visual preview. XP alone only updates readiness/native progress
and the existing RU/EN sleep notification. Current save/load uses the existing
leveling state; no new save fields, debug toggle or old-save migration.

```sh
python3 tools/check_project.py --syntax scripts/Requiem/leveling.lua tools/test_level_xp_debug.lua --test tools/test_level_xp_debug.lua
```

The focused model executes the actual XP/commit/save functions and public API
against initialized-state/stat fixtures, and the native sleep/perk-menu bridge.
The full perk renderer is checked by the recipe above. It covers both native-sleep callback and explicit
commit, no premature window, no skill/history mutation, repeated top-up,
validation and pending-reward/current-save preservation. Native console/window
acceptance remains [UNTESTED](KNOWN_ISSUES.md#test-character-level-xp--2026-10-29).

## Birthsign redesign — 2026-10-28

The catalogue/config/localization feed both LOAD abilities and native birthsign
descriptions. After changing them, rebuild only the owned birthsign records:

```sh
python3 tools/build_birthsign_records.py
python3 tools/build_birthsign_records.py --check
python3 tools/test_birthsign_records.py
```

The builder preserves unrelated addon records. It must run from the repository
root; no external dependency or Morrowind master is modified. Scoped checks:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/birthsign_catalog.lua scripts/Requiem/balance_config.lua scripts/Requiem/content.lua scripts/Requiem/chargen_post_editor.lua scripts/Requiem/speechcraft.lua scripts/Requiem/movement.lua scripts/Requiem/magicka_regen.lua scripts/Requiem/pickpocket_rules.lua scripts/Requiem/pickpocket_player.lua scripts/Requiem/pickpocket_global.lua scripts/Requiem/security_rules.lua scripts/Requiem/security_lockpicking_player.lua scripts/Requiem/conjuration.lua scripts/Requiem/weapon_poison_rules.lua scripts/Requiem/weapon_poison_global.lua scripts/Requiem/pure_bonuses.lua scripts/Requiem/combat.lua tools/test_birthsigns.lua tools/test_silver_tongue.lua tools/test_pickpocket_context.lua tools/test_conjuration_scroll_runtime.lua tools/test_weapon_poison.lua --test tools/test_birthsigns.lua tools/test_silver_tongue.lua tools/test_pickpocket_context.lua tools/test_conjuration_scroll_runtime.lua tools/test_weapon_poison.lua --registrations
python3 tools/check_project.py --test tools/test_pickpocket_prompt.lua tools/test_lock_context.lua tools/test_regeneration_penalties.lua tools/test_apparel_regeneration_actors.lua tools/test_conjuration_global_save.lua tools/test_amulet_passives_content.lua tools/test_shoe_speech_passives.lua tools/test_illusion_charm.lua tools/test_perk_owner_integration.lua tools/test_spell_absorption.lua tools/test_creature_resistance_cap.lua tools/test_illusion_muffle_integration.lua tools/test_marksman_perk_actor.lua tools/test_bound_ranged_fallback.lua tools/test_lockpick_keyboard_navigation.lua tools/test_conjuration_scroll_controller.lua
```

Models cover the real LOAD/chargen bridge, virtual access with actual skill/tool
requirements, ranged AP hit/UI, movement/regeneration and the existing food gate,
social stacking, Ritual
spell/scroll slots and Serpent payload/cache/charges/current saves. Native record
checks include language parameters, preserved foreign records and idempotence.
These checks do not establish native gameplay/UI or balance acceptance; follow
[pending checks](KNOWN_ISSUES.md#birthsign-redesign--2026-10-28).

Three broader fixtures fail identically against pre-task code: the fixed29-field
assertion in `test_pure_bonus_reads.lua`, and missing `openmw.util` in
`test_glove_summon_duration.lua` / `test_typed_summon_duration.lua`. Their unrelated
fixture repairs are outside this pass. No full-suite claim, old-save migration,
archive or commit is implied by these checks.

## Silver Tongue opposite-sex checks — 2026-10-28

```sh
python3 tools/check_project.py --syntax scripts/Requiem/social_actor_rules.lua scripts/Requiem/speechcraft.lua scripts/Requiem/economy_barter_probe.lua scripts/Requiem/perk_framework_integration.lua scripts/Requiem/balance_config.lua tools/test_silver_tongue.lua --test tools/test_silver_tongue.lua tools/test_perk_owner_integration.lua tools/test_shoe_speech_passives.lua tools/test_apparel_logical_economy.lua tools/test_illusion_charm.lua tools/test_amulet_passives_content.lua --registrations
```

The focused model executes the actual DialogueResponse host/resolver, merchant
predicate/prices and perk description. It checks both sex directions, absent or
failed records, perk gates, additive magic/caps, bribes, configuration and current
load. Native acceptance remains separate. `test_daedra_equipment_trade.lua` also
fails with pre-task barter code: its fixture lacks Actor.EQUIPMENT_SLOT required
by equipment_compatibility_rules. No unrelated fixture repair in this task.

## Explicit dialogue facing — 2026-10-28

```sh
python3 tools/check_project.py --syntax scripts/Requiem/npc_greeting.lua scripts/Requiem/dialogue_facing_relay.lua scripts/Requiem/dialogue_service_redirect.lua scripts/Requiem/stealth_observer.lua scripts/Requiem/balance_config.lua tools/test_dialogue_facing.lua --test tools/test_dialogue_facing.lua tools/test_npc_greeting.lua tools/test_visual_confirmation.lua tools/test_property_watch.lua tools/test_illusion_crime_witness.lua tools/test_illusion_control_actor.lua tools/test_small_animal_observer.lua tools/test_cliff_racer_observer.lua tools/test_pickpocket_context.lua tools/test_gameplay_menus.lua --registrations
```

The new model runs the actual PLAYER service host, queued events and actual NPC
observer/helper against independent UI/native-controls/rotation fixtures. It
checks30/60/144FPS, services and original redirects, pause, stale UI, lifecycle/
expiry, priority and UiModes coexistence. Native visual acceptance is separate.

## Front-only native greetings — 2026-10-28

```sh
python3 tools/check_project.py --syntax scripts/Requiem/npc_greeting.lua scripts/Requiem/stealth_observer.lua scripts/Requiem/balance_config.lua tools/test_npc_greeting.lua tools/test_visual_confirmation.lua tools/test_small_animal_observer.lua tools/test_illusion_crime_witness.lua --test tools/test_npc_greeting.lua tools/test_visual_confirmation.lua tools/test_small_animal_observer.lua tools/test_pickpocket_context.lua tools/test_property_watch.lua tools/test_cliff_racer_observer.lua tools/test_illusion_crime_witness.lua tools/test_illusion_fear_touch.lua tools/test_creature_behavior.lua tools/test_illusion_control_actor.lua tools/test_predator_tactics.lua tools/test_cliff_racer_vision.lua --registrations
```

Models exercise delayed Hello modifier writes, native rear greeting initiation,
front/range/yaw, base/additive foreign changes, current saves and actual observer
frame/inactive/config integration. Shared perception, PRIVATE hearing, crime,
pickpocket and creature/illusion consumers remain covered. Native turning/voice
and pickpocket feel remain UNTESTED; see [pending checks](KNOWN_ISSUES.md#npc-greetings-and-rear-approaches--2026-10-28).

## Rear-context pickpocket and live menus — 2026-10-28

```sh
python3 tools/check_project.py --syntax scripts/Requiem/pickpocket_rules.lua scripts/Requiem/pickpocket_player.lua scripts/Requiem/pickpocket_global.lua scripts/Requiem/context_actions_player.lua scripts/Requiem/gameplay_menus_player.lua scripts/Requiem/balance_config.lua tools/test_pickpocket_context.lua tools/test_pickpocket_prompt.lua tools/test_gameplay_menus.lua --test tools/test_pickpocket_context.lua tools/test_pickpocket_prompt.lua tools/test_gameplay_menus.lua tools/test_lock_context.lua tools/test_context_probe_keyboard.lua tools/test_amulet_passives_content.lua --registrations
```

These models exercise actual handlers/visibility/shared input and policy, queued
turn/reach changes, category/perk/skill gates, stale replies/ownership/XP/current
load and both UiModes callback orders. They do not establish native gameplay or
camera acceptance. The broader ring aggregate still has its pre-existing14-source
assertion, reproduced with pre-task balance/rules. [Pending native checks](KNOWN_ISSUES.md#rear-context-pickpocket--live-menus--native-acceptance-2026-10-28).

# Development workflow

## Read only what the task needs

Start with applicable sections of DECISIONS, the affected DESIGN document and related KNOWN_ISSUES / recent CHANGELOG_DEV entries. Use docs/README.md as the index. Do not reread already understood documents for every small follow-up. Search archived history and historical handoffs only when a specific question or conflict requires them.

CURRENT_WORK.md is retired by user decision. DESIGN owns system behavior and status, KNOWN_ISSUES owns unresolved problems and pending checks, and CHANGELOG_DEV owns history. Do not create a replacement global task journal. Full previous journal contents are preserved in [archived history](archive/CHANGELOG_THROUGH_2026_10_05.md); old handoffs' filenames are historical references.

## Scoped checks

Four-direction navigation + existing perk opener (2026-10-28):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/perk_stats_autopen.lua optional/requiem_ui/scripts/RequiemUI/navigation_player.lua optional/requiem_ui/scripts/RequiemUI/navigation_menu.lua tools/test_perk_constellation_preview.lua tools/test_requiem_ui_navigation.lua --test tools/test_perk_constellation_preview.lua tools/test_requiem_ui_navigation.lua tools/test_requiem_ui_menu_close.lua tools/test_requiem_ui_settings.lua tools/test_favorites_player.lua tools/test_favorites_menu.lua tools/test_gameplay_menus.lua
python3 tools/test_optional_ui_package.py
```

Models check actual All Skills owner readiness/idempotency/hotkey independence,
four immediate routes, hover/click callback preservation, disjoint hit regions,
held input, refusal/foreign modes and existing close/queue/optional boundaries.
Native appearance/input/handoff remain separate acceptance checks.

Navigation style/WASD refinement (2026-10-29):

```sh
python3 tools/build_requiem_ui_navigation_backdrop.py
python3 tools/check_project.py --syntax optional/requiem_ui/scripts/RequiemUI/navigation_menu.lua optional/requiem_ui/scripts/RequiemUI/navigation_player.lua tools/test_requiem_ui_navigation.lua --test tools/test_requiem_ui_navigation.lua tools/test_requiem_ui_menu_close.lua tools/test_requiem_ui_settings.lua
python3 tools/test_optional_ui_package.py
```

The deterministic generator builds only our own transparent background. Models
check all eight directional aliases, held keys/repeats/modifiers, compact native
captions, no hint, the single background image and retained lifecycle guards.
The follow-up also covers fixed native Text autoSize=false and arrow-body centers,
physical direction presses without Lua key events, event/poll deduplication,
refused perk-opener restoration, modifiers and foreign-focus/takeover guards.
Package checks include the optional PNG path/RGBA header and RU/EN parity. These
checks do not establish native appearance or keyboard acceptance.

Optional Requiem UI (2026-10-28):

```sh
python3 tools/check_project.py --syntax optional/requiem_ui/scripts/RequiemUI/common.lua optional/requiem_ui/scripts/RequiemUI/menu_closer.lua optional/requiem_ui/scripts/RequiemUI/settings_menu.lua optional/requiem_ui/scripts/RequiemUI/favorites_catalog.lua optional/requiem_ui/scripts/RequiemUI/favorites_bindings.lua optional/requiem_ui/scripts/RequiemUI/favorites_player.lua optional/requiem_ui/scripts/RequiemUI/favorites_menu.lua optional/requiem_ui/scripts/RequiemUI/navigation_player.lua optional/requiem_ui/scripts/RequiemUI/navigation_menu.lua scripts/Requiem/settings_menu.lua scripts/Requiem/guard_common.lua tools/test_favorites_catalog.lua tools/test_favorites_bindings.lua tools/test_favorites_player.lua tools/test_favorites_menu.lua tools/test_requiem_ui_navigation.lua tools/test_requiem_ui_settings.lua tools/test_requiem_ui_menu_close.lua --test tools/test_favorites_catalog.lua tools/test_favorites_bindings.lua tools/test_favorites_player.lua tools/test_favorites_menu.lua tools/test_requiem_ui_navigation.lua tools/test_requiem_ui_settings.lua tools/test_requiem_ui_menu_close.lua tools/test_gameplay_menus.lua tools/test_offhand_throw_preview.lua --registrations
python3 tools/test_optional_ui_package.py
```

The core-only MENU and package models verify no optional hosts/actions/settings/
locale imports; the companion overlay retains source favorites, current bindings,
item/casting rules and focus. Navigation models preserve Inventory/Journal/
QuickKeys permissions, native string-set availability, both trigger orders,
both close-on-press poller orders, pending-open cancellation, stale mode events,
native window visibility, enable-disable and known UiModes conflicts. The own
menu-closer model covers 19 window choices and nine defaults, protected modes, whole
stack, GUI-consumed physical input, independent toggles/bindings/current storage
and lifecycle latches. Shared core gameplay
menus remain real-time. No old-save import or external patch. Native optional
installation/window/input/save acceptance remains separate from models; follow
[installation](../optional/requiem_ui/README.md) and
[pending checks](KNOWN_ISSUES.md#optional-requiem-ui--native-acceptance-2026-10-28).

Cliff Racer broad moving combat orbit (2026-10-29):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/cliff_racer_tactics.lua tools/test_cliff_racer_tactics.lua tools/test_cliff_racer_observer.lua tools/test_cliff_racer_combat_loop.lua tools/test_cliff_racer_pursuit.lua --test tools/test_cliff_racer_tactics.lua tools/test_cliff_racer_observer.lua tools/test_cliff_racer_combat_loop.lua tools/test_cliff_racer_pursuit.lua tools/test_cliff_racer_evasion.lua tools/test_cliff_racer_attacks.lua tools/test_property_watch_flight.lua tools/test_predator_attacks.lua tools/test_predator_tactics.lua tools/test_predator_evasion.lua tools/test_small_animal_behavior.lua tools/test_small_animal_observer.lua tools/test_creature_attack_contact.lua tools/test_small_animal_attacks.lua
```

The user wants broad physical circuits between attacks, with short intervals.
Old no-combat-circle, frozen clearance-goal and early-arrival hover assertions
describe a superseded interpretation. Regress actual translation, radial and
angular progress, advancing destinations about one copied center, the unchanged
total2.30s limit, actual240-degree body FOV, strict120 ray contact and finite
ownership/current-load cleanup. No complete revolution is required. Native
appearance and contact cadence need a full restart and separate gameplay check.
[Current design](DESIGN/NPC_AI.md#cliff-racer-simple-close-combat-cycle--2026-10-28).

Fleeing-target interception and captured render/physics mismatch (2026-10-28):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/cliff_racer_tactics.lua scripts/Requiem/predator_attacks.lua scripts/Requiem/charge_contact_assist.lua tools/test_cliff_racer_pursuit.lua tools/test_cliff_racer_attacks.lua tools/test_cliff_racer_tactics.lua tools/test_cliff_racer_observer.lua tools/test_cliff_racer_movement.lua tools/test_owned_melee_contact.lua tools/test_melee_contact_marker.lua --test tools/test_cliff_racer_pursuit.lua tools/test_cliff_racer_tactics.lua tools/test_cliff_racer_attacks.lua tools/test_cliff_racer_observer.lua tools/test_cliff_racer_movement.lua tools/test_cliff_racer_evasion.lua tools/test_property_watch_flight.lua tools/test_predator_attacks.lua tools/test_predator_tactics.lua tools/test_predator_evasion.lua tools/test_small_animal_observer.lua tools/test_small_animal_behavior.lua tools/test_creature_attack_contact.lua tools/test_small_animal_attacks.lua tools/test_owned_melee_contact.lua tools/test_owned_melee_native_gate.lua tools/test_melee_contact_marker.lua tools/test_melee_contact_diagnostics.lua tools/test_melee_contact_geometry.lua --registrations
```

Models cover actual sampled-sight runner/executor interception, pinned windup
using installed absolute animation keys, physical collision/strict120 hits and
real last-moment misses, unreachable targets, lifecycle and shared consumers.
The marked-pose regression reproduces physics outside rendering bounds without
padding weapon range; restoring the retired broad gate must fail that case.
The saved [native log extraction](data/animal_balance/20261028_cliff_racer_pursuit.json)
predates these repairs. New native pursuit/contact feel remains UNTESTED.

Player-marked melee evidence and closer Cliff Racer attacks (2026-10-28):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/charge_contact_assist.lua scripts/Requiem/melee_contact_diagnostics.lua scripts/Requiem/charge_contact_fallback.lua scripts/Requiem/bow_enchantments_actor.lua scripts/Requiem/balance_config.lua scripts/Requiem/guard_common.lua scripts/Requiem/settings_menu.lua scripts/Requiem/predator_attacks.lua scripts/Requiem/predator_attack_contact.lua --test tools/test_melee_contact_diagnostics.lua tools/test_melee_contact_marker.lua tools/test_melee_contact_result.lua tools/test_owned_melee_contact.lua tools/test_owned_melee_native_gate.lua tools/test_owned_melee_enchant_transaction.lua tools/test_owned_melee_shield_retaliation.lua tools/test_melee_contact_geometry.lua tools/test_cliff_racer_attacks.lua tools/test_cliff_racer_tactics.lua tools/test_cliff_racer_observer.lua tools/test_creature_attack_contact.lua tools/test_small_animal_attacks.lua tools/test_predator_attacks.lua tools/test_predator_tactics.lua --registrations
```

These models use independent physical boxes/runner fixtures, actual Hit/input/
victim adapters, bounded snapshots, manual reports with automatic logging off,
same-contact async outcomes, key/menu/load boundaries and shared ground/hound
consumers. They do not prove native visual contact or keyboard behavior. Native
instructions and pending cases are in
[Combat](DESIGN/COMBAT.md#player-marked-melee-contact-evidence--2026-10-28) and
[Known Issues](KNOWN_ISSUES.md#player-marked-melee-contacts--2026-10-28).

Cliff Racer pressure, evasion, speed and aerial vision (2026-10-28):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/cliff_racer_tactics.lua scripts/Requiem/small_animal_behavior.lua scripts/Requiem/stealth_observer.lua scripts/Requiem/predator_evasion.lua scripts/Requiem/movement.lua --test tools/test_cliff_racer_observer.lua tools/test_cliff_racer_evasion.lua tools/test_cliff_racer_movement.lua tools/test_cliff_racer_vision.lua tools/test_predator_evasion.lua tools/test_small_animal_observer.lua tools/test_small_animal_movement_tempo.lua tools/test_physical_slow.lua tools/test_mobility_magic.lua tools/test_visual_confirmation.lua --registrations
```

The complete follow-up pass also runs the flight/contact/shared consumers below
(18models total). Models cover actual delayed visible-windup observation rather
than cached hidden pose reads, cooldown/current saves, finite watch, distant
Combat reacquisition/exterior continuity, Speed ownership and shared aerial
sight/action witnesses. Native gameplay is UNTESTED for this tuning pass; earlier
15-exit native evidence belongs to the first prototype. See
[current pressure design](DESIGN/NPC_AI.md#cliff-racer-pressure-reactive-flight-and-aerial-sight--2026-10-28).

Cliff Racer flight/owned contact and shared animal consumers (2026-10-28):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/cliff_racer_tactics.lua scripts/Requiem/property_watch_run.lua scripts/Requiem/predator_attacks.lua scripts/Requiem/creature_attack_profiles.lua scripts/Requiem/small_animal_behavior.lua scripts/Requiem/stealth_observer.lua scripts/Requiem/balance_config.lua scripts/Requiem/alteration_test_starter_global.lua --test tools/test_cliff_racer_tactics.lua tools/test_cliff_racer_observer.lua tools/test_cliff_racer_attacks.lua tools/test_property_watch_flight.lua tools/test_cliff_racer_starter.lua tools/test_nix_hound_starter.lua tools/test_small_animal_attacks.lua tools/test_small_animal_behavior.lua tools/test_small_animal_observer.lua tools/test_predator_attacks.lua tools/test_predator_tactics.lua tools/test_predator_evasion.lua tools/test_property_watch_partial_run.lua tools/test_property_watch.lua tools/test_creature_bite_gate.lua tools/test_creature_attack_contact.lua --registrations
python3 tools/test_creature_balance.py
python3 tools/build_creature_balance.py --check
```

Models verify signed forward flight, physical clearance, anchored territory,
finite perception, frozen passes, shared once-only Hit/disease/Combat, root-motion
release/outward body clearance, lifecycle and ground/hound consumers. Native
ordinary repeated exits/contact are scoped evidence; moving targets, other
variants, constrained spaces and native saves remain pending. See
[design](DESIGN/NPC_AI.md#cliff-racer-flying-pass-prototype--2026-10-28) and
[evidence](data/animal_balance/20261028_cliff_racer_flight.json).

Rat/Forager short bites and shared contact consumers (2026-10-28):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/creature_attack_profiles.lua scripts/Requiem/melee_contact_geometry.lua scripts/Requiem/predator_attacks.lua scripts/Requiem/property_watch_run.lua scripts/Requiem/predator_attack_contact.lua scripts/Requiem/bow_enchantments_actor.lua --test tools/test_small_animal_attacks.lua tools/test_creature_bite_gate.lua tools/test_creature_attack_contact.lua tools/test_melee_contact_geometry.lua tools/test_owned_melee_contact.lua tools/test_owned_melee_shield_retaliation.lua tools/test_predator_attacks.lua tools/test_small_animal_behavior.lua tools/test_small_animal_observer.lua tools/test_property_watch_partial_run.lua --registrations
```

Focused models PASS: exact13-source admission, copied close approach, physical
surface32/48 at actual Hit, retreat/wall/arc rejection, native-success suppression,
disease resistance/permanent transfer, Player/NPC/Creature elemental retaliation,
current-save receipts and unchanged hound/player weapon consumers. Native checks
confirm four aggressive variants approach and cause HP loss; maximum-range,
disease, retaliation, foreign/swim controls and current save/load remain UNTESTED.
The attacking-small runner's30-unit ground-height tolerance is independent of its
4-unit horizontal arrival and32/48 contact limits. Final check totals and native
method/results belong to [the evidence](data/animal_balance/20261028_small_bites.json),
[design](DESIGN/NPC_AI.md#short-physical-bites--2026-10-28) and
[pending checks](KNOWN_ISSUES.md#short-bites--native-validation-2026-10-28).

Rats/Foragers: native Combat return-home ownership and safe escape (2026-10-27):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/small_animal_behavior.lua scripts/Requiem/property_watch_run.lua tools/test_small_animal_behavior.lua tools/test_property_watch_partial_run.lua --test tools/test_small_animal_behavior.lua tools/test_small_animal_observer.lua tools/test_property_watch_partial_run.lua tools/test_property_watch.lua tools/test_predator_tactics.lua --registrations
```

The native-shaped Combat fixture inserts `AiInternalTravel`, exposed as
`Unknown`, behind the newly started package. It verifies that only the exact
new package captured around our start is admitted, foreign/preexisting packages
still block takeover, release retains the return-home routine and current load
cleans up our Combat without guessing unserializable package identity. The real
observer model checks the same perception/response path, not a second AI owner.
The escape models accept partial endpoints only at a gain of at least80 units
from copied threat evidence, reject unsafe/hostile partial routes, and verify
the2s exhausted-route wait followed by bounded retries without per-frame path
queries. Property Watch and predator consumers keep their existing default
full-path behavior; partial paths require explicit configuration and a validator.
Models are distinct from native acceptance; current live results and remaining
checks belong to [the design](DESIGN/NPC_AI.md#rats-and-kwama-foragers--2026-10-27)
and [known issues](KNOWN_ISSUES.md#rats-and-kwama-foragers--native-validation-2026-10-27).

Poison paralysis uses native knockout (2026-10-27):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/alchemy_poison_actor.lua tools/test_poison_knockout.lua tools/test_animal_poison.lua tools/test_alchemy_poison.lua tools/test_poison_property_loading.lua tools/test_weapon_poison.lua --test tools/test_poison_knockout.lua tools/test_animal_poison.lua tools/test_alchemy_poison.lua tools/test_poison_property_loading.lua tools/test_weapon_poison.lua tools/test_restoration_cure.lua tools/test_native_knockout.lua tools/test_illusion_sleep_pose.lua tools/test_animal_combat.lua tools/test_impact_reaction_state.lua tools/test_illusion_control_actor.lua tools/test_illusion_sleep_target.lua tools/test_illusion_sleep_mass.lua --registrations
```

13models PASS. The new actual poison receiver + actual Combat ledger model checks
all three victim types, independent Sleep/combat/poison leases, exact external
resource conservation, current saves/both load orders without reinjection,
Cure/PR/pause/inactive/death, late owner and failed release retry. Basic native
Player Scrib knockout/expiry/recovery is confirmed separately; other native cases
remain [pending](KNOWN_ISSUES.md#poison-paralysis-fall--native-follow-up-2026-10-27).
The broader Sleep Touch elemental-wake fixture250 remains a separate failure.

Runtime actor traits and reviewed animal abilities (2026-10-27):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/actor_trait_rules.lua scripts/Requiem/actor_traits.lua scripts/Requiem/actor_traits_content.lua scripts/Requiem/racial_effects.lua scripts/Requiem/alchemy_poison_actor.lua scripts/Requiem/poison_payload_rules.lua scripts/Requiem/animal_combat.lua scripts/Requiem/combat.lua scripts/Requiem/content.lua scripts/Requiem/alchemy_poison_content.lua scripts/Requiem/weapon_poison_global.lua scripts/Requiem/balance_config.lua --test tools/test_actor_traits.lua tools/test_animal_combat.lua tools/test_animal_poison.lua tools/test_alchemy_poison.lua tools/test_poison_property_loading.lua tools/test_weapon_poison.lua tools/test_restoration_cure.lua --registrations
python3 tools/check_project.py --test tools/test_animal_balance_profiles.lua tools/test_animal_armor.lua tools/test_daedra_armor.lua tools/test_creature_behavior.lua tools/test_creature_resistance_cap.lua tools/test_daedra_normal_weapons.lua tools/test_spirit_bear_tags.lua tools/test_nix_hound_starter.lua tools/test_selected_item_content.lua tools/test_predator_tactics.lua tools/test_predator_evasion.lua tools/test_physical_slow.lua tools/test_visual_confirmation.lua tools/test_impact_weapon_classification.lua tools/test_impact_reaction_state.lua tools/test_volendrung_impact.lua tools/test_volendrung_combat.lua tools/test_charge_mass.lua tools/test_native_knockout.lua tools/test_physical_avoidance_blind.lua tools/test_physical_avoidance_blur.lua tools/test_elemental_hit_delivery.lua tools/test_predator_attacks.lua
python3 tools/test_creature_balance.py
python3 tools/build_creature_balance.py --check
```

The30 unique Lua models cover general tag grant/removal on all three actor types,
specificity without duplicate innate passives,115 exact animals, current-save
ownership, idle stability, native AP/control/final-hit hooks and the common poison
receiver/coating consumers. Native gameplay remains UNTESTED. No animal ability
patch or Reqtificator run is required: abilities/procs are registered at LOAD and
assigned at runtime. Existing native physical-stat patch remains unchanged.
Reqtificator's report can notice changed configuration/LOAD provenance hashes;
refreshing that release report does not imply its native patch changed.
[Source audit](data/animal_balance/20261027_traits.json),
[animation audit](data/animal_balance/20261027_attack_animations.json),
[native validation and broader fixture limits](KNOWN_ISSUES.md#animal-abilities-and-runtime-trait-packages--native-validation-2026-10-27).

Player-created enchantment strength and full-kit bounds (2026-10-26):

```sh
python3 tools/check_project.py --syntax tools/test_staff_enchanting.lua tools/test_melee_handling_enchanting.lua
python3 -m py_compile tools/audit_enchant_comparison.py
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/enchanting_rules.lua tools/audit_crafted_enchant_bounds.lua tools/test_enchant_strength_balance.lua tools/test_attack_speed_enchanting.lua tools/test_apparel_passive_creation.lua tools/test_material_enchant_capacity_consumers.lua tools/test_physical_staff_enchanting.lua tools/test_resource_weapon_enchantments.lua --test tools/test_enchant_strength_balance.lua tools/test_attack_speed_enchanting.lua tools/test_apparel_passive_creation.lua tools/test_material_enchant_capacity_consumers.lua tools/test_physical_staff_enchanting.lua tools/test_resource_weapon_enchantments.lua tools/test_staff_enchanting.lua tools/test_staff_enchanting_ui.lua tools/test_active_item_enchanting.lua tools/test_nontransferable_enchantments.lua tools/test_apparel_slot_policy.lua tools/test_apparel_slot_ui.lua tools/test_apparel_ordinary_learning.lua tools/test_pauldron_enchanting_policy.lua tools/test_ranged_enchanting_identity.lua tools/test_melee_handling_enchanting.lua tools/test_daedra_enchanting.lua tools/test_weapon_paralysis_policy.lua tools/test_enchant_spell_keyboard.lua tools/test_inventory_enchantment_presentation.lua tools/test_inventory_charge_preview.lua tools/test_selected_item_content.lua --registrations
```

The numerical model checks122actual form-kind routes/121legal pairs, absence
of raw/per-effect ceilings, ordinary400versus admitted600/large-base boundaries,
converted-single dual60%, real progression and mutually compatible outfits.
Actual PLAYER/GLOBAL/NPC models retain exact payload/source/payment/current-save
checks, including inert native summary rows rather than obsolete empty-held
fixtures. [Current before/after evidence and replay commands](data/enchanting_strength/20261026_natural/README_RU.md)
compare107forms/165rows through372988ordinary creationPlan calls, plus122separate
synthetic no-ceiling boundary probes in the new model. Stronger special souls
are excluded from the ordinary reference, not clamped in gameplay. Native
balance and rendered preview/commit acceptance remain UNTESTED. No new game
registration, old-save migration or external-mod edit.

Factual equipment enchantment descriptions and Absorb Health audit (2026-10-26):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/inventory_enchantment_presentation.lua scripts/Requiem/staff_inventory_description.lua scripts/Requiem/staff_test_tooltips.lua scripts/Requiem/inventory_extender_integration.lua scripts/Requiem/channel_item_profiles.lua tools/test_inventory_enchantment_presentation.lua tools/test_staff_inventory_description.lua tools/test_weapon_health_absorption.lua tools/test_staff_tooltips.lua tools/test_selected_item_content.lua --test tools/test_inventory_enchantment_presentation.lua tools/test_staff_inventory_description.lua tools/test_staff_tooltips.lua tools/test_weapon_health_absorption.lua tools/test_equipment_cloak_aura.lua tools/test_shield_guard_transfer.lua tools/test_inventory_equipment_metadata.lua tools/test_inventory_card_cleanup.lua tools/test_inventory_charge_preview.lua tools/test_channel_item_integration.lua tools/test_blocking_ward_tooltip.lua tools/test_selected_item_content.lua
```

Models cover RU/EN factual strings, actual school owners, both IE callback
orders/layout reuse, payload/charge immutability and final LOAD-to-contact
delivery for all seven Absorb Health weapons. Native HP permanence is also
source-audited; gameplay and visual acceptance still require OpenMW.

Complete equipment world summaries (2026-10-26):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/equipment_display_effects.lua scripts/Requiem/equipment_summary_records.lua scripts/Requiem/item_world_summaries_content.lua scripts/Requiem/item_activation_summaries.lua scripts/Requiem/item_passive_summaries.lua scripts/Requiem/weapon_supernatural_effects.lua --test tools/test_equipment_display_effects.lua tools/test_equipment_world_summaries.lua tools/test_equipment_display_consumers.lua tools/test_item_passive_summaries.lua tools/test_empty_weapon_marker_selectors.lua tools/test_owned_melee_enchant_transaction.lua tools/test_staff_tooltips.lua tools/test_standard_melee_enchantments.lua tools/test_selected_item_content.lua tools/test_bound_weapon_item_metadata.lua tools/test_weapon_supernatural_effects.lua tools/test_reqtificator_policy.lua --registrations
```

The final LOAD decorator adds inert complete summaries after existing equipment
owners. Models preserve private payloads, real CE rows, exact source checks,
learning/creation/payment/current saves and RU/EN descriptions. The recipient
regression checks native Touch rows/flags for Goldbrand, Eltonbrand
and Razor, distinct Self/victim summaries, and rejects wrong-recipient metadata.
The historical empty-selector test filename now connects the final descriptive records to the
actual source/native-Use guards. Native world rendering/glow remain UNTESTED.
Rerun the ready Reqtificator to refresh sources and link Volendrung's display-only
carrier; enable its generated patch. No base-addon or executable rebuild needed.

Requiem-owned perks and all-tree window (2026-10-26):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/perk_registry.lua scripts/Requiem/perk_framework_integration.lua scripts/Requiem/perk_tree_ui.lua scripts/Requiem/perk_constellation_model.lua scripts/Requiem/perk_constellation_preview.lua scripts/Requiem/perk_constellation_geometry.lua scripts/Requiem/perk_text_layout.lua scripts/Requiem/perk_stats_autopen.lua --test tools/test_perk_registry.lua tools/test_perk_owner_integration.lua tools/test_perk_constellation_model.lua tools/test_perk_constellation_geometry.lua tools/test_perk_text_layout.lua tools/test_perk_constellation_preview.lua
```

Models use the real199-perk/19-tree/189-link catalogue without an external perk
interface. They check purchases, hidden point/skill gates, public removal refusal, effects,
current save/load and window input/layout behavior. Each current node must have
an explicit unique normalized position within its tree. The actual overview
must retain every prerequisite and rise strictly along each edge, with no
crossings, overlapping segments, unrelated endpoint touches or node-on-edge.
The owner suite also rejects malformed layout fixtures to verify its checker.
Check affected gameplay consumers
when changing effect callbacks. No third-party files or old-save imports are
needed. [Ownership/API contract](DESIGN/PERKS.md).

Native acceptance remains UNTESTED: use a new character/current-version save
with Perk Framework disabled in the launcher profile, confirm the character
profile, open the configured perk action, visit all19trees, buy using Learn and
physical E (including pointer away and held opening), and compare points/effects. Verify no refund
control and no point row/duplicate header; learned stars and learned links must
remain brighter than focus on an unlearned node. Selection never brightens links.
E must do nothing in the picker, after close, in other modes or for locked/
owned/no-point nodes. Public removal/reset must leave the full state unchanged. Save and reload that current state,
then recheck ownership, points and gameplay effects. Models do not establish
native fit, focus, mouse input or save acceptance. Inspect all19tree layouts
and miniatures for clear rising branches, especially One-Handed/Conjuration;
fixed caption bounds in the eight adjusted trees are disjoint at normal zoom,
while the existing zoom0.8 can still crowd labels. After screenshot070, also
verify native font wrapping and scrolling to the last description/requirement
line, no reset on pulses/zoom, full-width19miniatures without the previous perk
panel/counters/tile rules, and actual bidirectional constellation zoom with
matching mini/full endpoints, no header/footer leakage at maximum zoom, clickable
Close and cancellation during close/load/resize.

Standalone Reqtificator (2026-10-26):

```sh
cd tools/reqtificator
go test ./...
go run . --root ../.. --dry-run
cd ../..
python3 tools/check_project.py --syntax scripts/Requiem/reqtificator_policy.lua scripts/Requiem/reqtificator_generated.lua scripts/Requiem/reqtificator_metadata.lua scripts/Requiem/equipment_stats.lua scripts/Requiem/equipment_enchantment_capacity.lua scripts/Requiem/enchanting_rules.lua scripts/Requiem/static_data.lua scripts/Requiem/balance_config.lua --test tools/test_reqtificator_policy.lua tools/test_reqtificator_runtime.lua tools/test_equipment_lazy_load.lua tools/test_static_equipment_data.lua tools/test_equipment_enchantment_capacity.lua tools/test_equipment_enchantment_capacity_owner.lua tools/test_melee_handling_enchanting.lua tools/test_ranged_enchanting_identity.lua tools/test_material_enchant_capacity_consumers.lua tools/test_apparel_logical_economy.lua tools/test_armor_economy_services.lua tools/test_armor_charged_services.lua --registrations
python3 tools/build_reqtificator.py --all
python3 tools/test_reqtificator_distributions.py
```

Go is a developer dependency; distributed native executables embed Lua and read
the installed Requiem sources. There is no player Python/Lua/.NET dependency.
`GOCACHE`/`GOMODCACHE` can point to developer-owned writable cache directories.
`--skip-tests` is only for rebuilding an already validated unchanged snapshot.
Six platform folders are built from one source snapshot with source/binary
checksums and dependency licenses; no ZIP is created. They are separate release
artifacts, not automatically included by the ordinary mod package manifest.
[User instructions and options](../tools/reqtificator/README.md),
[field ownership and limits](DESIGN/REQTIFICATOR.md).

Use a dedicated `--out` directory. Its marker/lock and staged replacement guard
against partial updates, competing generators and overwriting unrelated files.
Never point output at a source-mod directory. `--check` compares the current
calculated set without writes; `--dry-run` writes nothing. Generated output is
not source balance and must be regenerated after input changes. Native OpenMW
acceptance and non-host native platform launches remain separate from models.

Shared Lua apparel economy consumers (2026-10-26):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/equipment_stats.lua scripts/Requiem/economy_barter_probe.lua scripts/Requiem/economy_restock_global.lua scripts/Requiem/item_picker_ui.lua scripts/Requiem/inventory_extender_integration.lua --test tools/test_apparel_logical_economy.lua tools/test_apparel_economy_services.lua tools/test_armor_economy_services.lua tools/test_inventory_equipment_metadata.lua tools/test_item_picker_keyboard.lua tools/test_material_enchant_capacity_consumers.lua tools/test_melee_handling_enchanting.lua tools/test_ranged_enchanting_identity.lua
```

The native price fixtures deliberately disagree with the logical324-item map;
actual recharge transactions must still bill the shared Lua value. Original
addons/dependencies remain unchanged. Native-required fields now use the
[approved generated transport](DESIGN/REQTIFICATOR.md); older base-addon copies
are retained and superseded by its final overlay.

Material enchantment capacities (2026-10-26):

Upper-material reserve: Glass300, Adamantium/Indoril340, Ebony380, Daedric600,
Stalhrim800. Test Saint400 and admitted600 separately; an800/1000soul must
still fail the actual Master600 gate. The strength suite's explicit options800
is an isolated future-balance model, not a gameplay admission change.

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/equipment_enchantment_capacity.lua scripts/Requiem/enchanting_rules.lua scripts/Requiem/enchanting_item_overrides.lua --test tools/test_equipment_enchantment_capacity.lua tools/test_equipment_enchantment_capacity_owner.lua tools/test_material_enchant_capacity_consumers.lua tools/test_staff_enchanting.lua tools/test_staff_enchanting_ui.lua tools/test_physical_staff_enchanting.lua tools/test_active_item_enchanting.lua tools/test_attack_speed_enchanting.lua tools/test_nontransferable_enchantments.lua tools/test_daedra_enchanting.lua tools/test_pauldron_enchanting_policy.lua tools/test_ranged_enchanting_identity.lua tools/test_melee_handling_enchanting.lua --registrations
python3 tools/check_project.py --syntax tools/test_enchant_strength_balance.lua --test tools/test_enchant_strength_balance.lua tools/test_apparel_passive_creation.lua tools/test_reqtificator_policy.lua tools/test_reqtificator_runtime.lua
python3 tools/test_lua_only_capacity_native.py
python3 tools/check_project.py --syntax scripts/Requiem/inventory_enchantment_presentation.lua tools/test_inventory_enchantment_presentation.lua --test tools/test_inventory_enchantment_presentation.lua tools/test_staff_tooltips.lua tools/test_inventory_equipment_metadata.lua
python3 tools/build_staff_records.py --check
python3 tools/audit_enchant_bases.py --out /tmp/requiem-capacity-after
REQUIEM_ENCHANT_AUDIT_BASES=/tmp/requiem-capacity-after/bases.lua REQUIEM_ENCHANT_AUDIT_CRAFTED=/tmp/requiem-capacity-after/crafted.json python3 tools/check_project.py --test tools/audit_crafted_enchant_bounds.lua
python3 tools/audit_found_enchant_ranges.py --out /tmp/requiem-capacity-after/found.json
python3 tools/audit_enchant_comparison.py --crafted /tmp/requiem-capacity-after/crafted.json --found /tmp/requiem-capacity-after/found.json --out /tmp/requiem-capacity-after/comparison.json --csv /tmp/requiem-capacity-after/comparison.csv
```

All numeric capacity tuning belongs in `enchantingMvp.itemCapacity`; exact
clothing-quality/source/family metadata is in the pure shared capacity owner.
`enchanting_rules.capacity` supplies logical capacity to preview, GLOBAL and
presentation, independently of the original record's native field. The normal
native builder has no capacity-writing API/pass. The correction guard checks
3726restored existing capacities, absence of202capacity-only overrides per
addon, source hashes and six concurrent/replacer rollback cases. Preserve
per-slot bans, source learning and all ENCH payload/charge/physical/economic
fields. Source-native offset checks in
`audit_enchant_bases.py` inspect original masters, not stale pre-balance winning
values. Model validation covers actual self/NPC transactions, staff gates,
generated/tempered/coated records, winning replacer fields, unknown third-party
items and current-save ledgers; native gameplay remains
[UNTESTED](KNOWN_ISSUES.md#material-enchantment-capacities--lua-and-replacer-validation-2026-10-26).

`enchantment_capacity_values.py --report <path>` exports1444logical source
values through the real owner, read-only. Do not reapply the superseded native
bake. Its dated table/proof remain historical; the installed correction is
documented in `native_capacity_removed_20261026.json`.
Do not overwrite the dated original audit: its XLSX/JSON/CSV are the immutable
pre-capacity snapshot; new evidence belongs in `docs/data/enchanting_capacity/`.

Inventory Extender equipment descriptions (2026-10-26):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/inventory_compact_stats.lua scripts/Requiem/inventory_enchantment_presentation.lua tools/test_inventory_compact_stats.lua tools/test_inventory_enchantment_presentation.lua tools/test_inventory_card_cleanup.lua tools/test_staff_tooltips.lua tools/test_staff_enchanting_ui.lua --test tools/test_inventory_compact_stats.lua tools/test_inventory_enchantment_presentation.lua tools/test_inventory_card_cleanup.lua tools/test_staff_tooltips.lua tools/test_staff_enchanting_ui.lua tools/test_material_enchant_capacity_consumers.lua tools/test_ranged_enchanting_identity.lua tools/test_bound_ranged_fallback.lua
python3 tools/check_project.py --syntax scripts/Requiem/inventory_compact_stats.lua scripts/Requiem/inventory_charge_preview.lua scripts/Requiem/staff_test_tooltips.lua scripts/Requiem/inventory_extender_integration.lua scripts/Requiem/magic_window_extender_integration.lua tools/test_inventory_compact_stats.lua tools/test_inventory_charge_preview.lua tools/test_staff_tooltips.lua tools/test_selected_item_content.lua --test tools/test_inventory_compact_stats.lua tools/test_inventory_charge_preview.lua tools/test_inventory_card_cleanup.lua tools/test_inventory_enchantment_presentation.lua tools/test_staff_tooltips.lua tools/test_material_enchant_capacity_consumers.lua tools/test_selected_item_content.lua
```

The models check real modifier functions, hidden diagnostics, logical selector
payloads, authored descriptions, explicit constant passives, both callback
orders, RU/EN and unchanged charge/source/physical-stat consumers. They do not
establish native tooltip wrapping/font/scale fit; use the
[visual checklist](KNOWN_ISSUES.md#inventory-extender-item-descriptions--2026-10-26).

Read-only found/crafted enchantment comparison (2026-10-26):

```sh
python3 tools/audit_enchant_bases.py
python3 tools/check_project.py --syntax tools/audit_crafted_enchant_bounds.lua --test tools/audit_crafted_enchant_bounds.lua
python3 tools/audit_found_enchant_ranges.py
python3 tools/audit_enchant_comparison.py --csv /tmp/requiem-enchant-comparison/comparison.csv
python3 -m py_compile tools/audit_enchant_bases.py tools/audit_found_enchant_ranges.py tools/audit_enchant_comparison.py
node --check tools/build_enchant_comparison_workbook.mjs
node tools/build_enchant_comparison_workbook.mjs /tmp/requiem-enchant-comparison/comparison.json /tmp/requiem-enchant-comparison/current_comparison.xlsx
```

Last command needs the bundled workspace Node runtime and `@oai/artifact-tool`;
optional `REQUIEM_WORKSPACE_NODE_MODULES` points to its absolute package folder.
The builder resolves dependencies in `/tmp`, not in the repository. Exported
XLSX is rendered and inspected; formula errors, cached summary counts, frozen
headers/columns and table filters are checked. Default Python inputs use the
configured local official masters plus explicitly craftable gap fills; external
files are read-only. Outputs default to `/tmp/requiem-enchant-comparison`; dated
canonical JSON/CSV/XLSX and [methodology](data/enchanting_comparison/README_RU.md)
are audit evidence, not runtime balance input.

The dated pre-capacity run validated107keys/165kindvariants,360335actualplans,
566eligible bases/33living soul
strengths, actual public-API capacities (native field/10), per-effect units,
current LOAD exceptions, source policies/world paths/museum deduplication and
fixed profile charge/cost.43fixed rows have no fake numeric selector power;
41reachable profiles matched actual plans and2Boots variants had no plan.
The implemented capacity pass resolves those2variants; current runs use
372988plans and all43fixed profiles are reachable.
Low skill5 is separate from earliest legal fixed-form gates40/70; master100
and dual60% remain distinct. Source hashes include native masters and52current
project files; stored input hashes permit provenance checks. No production
consumer changed, so this read-only audit does not require unrelated gameplay
suites. Live acceptance and future balancing remain separate.

Armor economy/access/strength (2026-10-26):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/equipment_armor_economy_balance.lua tools/test_armor_economy_services.lua tools/test_armor_charged_services.lua tools/test_helmet_passives_content.lua tools/test_apparel_economy_services.lua tools/test_static_equipment_data.lua tools/test_equipment_lazy_load.lua tools/test_static_data.lua --test tools/test_armor_economy_services.lua tools/test_armor_charged_services.lua tools/test_helmet_passives_content.lua tools/test_apparel_economy_services.lua tools/test_static_equipment_data.lua tools/test_equipment_lazy_load.lua tools/test_static_data.lua tools/test_apparel_authored_slots.lua --registrations
python3 tools/test_armor_economy_native_records.py --check-installed
python3 tools/test_helmet_passives_native_records.py
python3 tools/test_shield_passives_native_records.py
python3 tools/test_apparel_economy_native_records.py --check-installed
python3 tools/build_staff_records.py --check
python3 tools/audit_armor_balance.py
python3 tools/audit_armor_rarity.py
```

Common builder CLI now bakes410source-authenticated armor values; default
`build(..., armor_values=None)` preserves prior ENAM-only test contracts.
`armor_economy_values.py --report <path>` exports current prices through the
actual Lua owner. Its optional repeated `--source` accepts the five explicit
master paths; otherwise use configured OpenMW data. Other TD/OAAB items and
six system Bound records cannot enter this cohort.290authoredEnglishnames
apply only to newly copied price records. Test exact values, one authority,
all1230native observations, no nonvalue/script/ENAM changes, MAST append without
index shifts, variants/recharge and profile/weight preservation. Dated baseline
is immutable; audit tools export comparison/access evidence. Numeric balancing
and native gameplay acceptance remain [separate](KNOWN_ISSUES.md#armor-economy-and-strength--native-validation-2026-10-26).

Museum shield parity (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/guard.lua scripts/Requiem/blocking_ward_sources.lua tools/test_shield_passives_content.lua tools/test_apparel_authored_slots.lua tools/test_blocking_ward_sources.lua tools/test_shield_guard_powers.lua tools/test_blocking_ward.lua --test tools/test_shield_passives_content.lua tools/test_apparel_authored_slots.lua tools/test_blocking_ward_sources.lua tools/test_shield_guard_powers.lua tools/test_blocking_ward.lua tools/test_shield_guard_transfer.lua tools/test_apparel_slot_policy.lua tools/test_apparel_ordinary_learning.lua tools/test_nontransferable_enchantments.lua --registrations
python3 tools/test_shield_passives_native_records.py
python3 tools/build_staff_records.py --check
```

Validate25shieldidentities/23privateENCH,2exact museum pairs, protected learning,
held healing/Mirror source and registered origins, unchanged ordinary Guard/
one-pool/source cleanup, all3addons and preserved museum scripts/flags/native
fields. Authored412/558positive/23exceptions36components. Native gameplay
[acceptance](KNOWN_ISSUES.md#museum-shield-parity--native-validation-2026-10-25)
remains separate from model/record validation.

Artifact cuirasses and simultaneous equipment auras (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/content.lua scripts/Requiem/enchantment_catalog.lua scripts/Requiem/equipment_aura_sources.lua scripts/Requiem/elemental_cloak_player.lua tools/test_artifact_cuirass_content.lua tools/test_ebony_mail_victim.lua tools/test_equipment_cloak_aura.lua tools/test_apparel_authored_slots.lua --test tools/test_artifact_cuirass_content.lua tools/test_ebony_mail_victim.lua tools/test_equipment_cloak_aura.lua tools/test_apparel_authored_slots.lua tools/test_cuirass_passives_content.lua tools/test_vampiric_transfer.lua tools/test_elemental_hit_delivery.lua tools/test_destruction_cloaks.lua tools/test_destruction_scroll_cloaks.lua tools/test_actor_ward_receivers.lua --registrations
python3 tools/test_artifact_cuirass_native_records.py
python3 tools/test_cuirass_passives_native_records.py
python3 tools/build_staff_records.py --check
```

Validate8artifact/4newpairlinks,18totalcuirass/14ENCH, explicit alias/source/script
preservation; authored410/554/23exceptions36components and no generic aura form.
Actual equipped owner/victim models exercise both independent auras plus spell,
30/60/144FPS, exact-source/cell/receipt cleanup, poison defenses/noheal, actor
parity and current saves. [Native acceptance and lore limits](KNOWN_ISSUES.md#artifact-cuirasses-and-multiple-auras--native-validation-2026-10-25)
remain separate from model/native-record PASS.

First ten enchanted cuirasses (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/content.lua scripts/Requiem/enchanting_item_overrides.lua tools/test_cuirass_passives_content.lua tools/test_apparel_authored_slots.lua --test tools/test_cuirass_passives_content.lua tools/test_apparel_authored_slots.lua tools/test_apparel_ordinary_learning.lua tools/test_nontransferable_enchantments.lua tools/test_helmet_passives_content.lua tools/test_apparel_passive_actor_parity.lua tools/test_apparel_regeneration_actors.lua tools/test_robe_equipment_compatibility.lua --registrations
python3 tools/test_cuirass_passives_native_records.py
python3 tools/test_remaining_helmet_native_records.py
python3 tools/test_greaves_passives_native_records.py
python3 tools/build_staff_records.py --check
```

Validate actual LOAD/privatepayload/source learning for10 Armor1 profiles,
Player/NPC/biped current resource/regen/combat owners and untouched shared source
ENCHs/pairedgreaves/Ordinator script. Native3addonmodels prove physical/economy/
world preservation and idempotence; audit402/532/23exceptionIDs36components.
[Actual gameplay acceptance](KNOWN_ISSUES.md#first-ten-cuirasses--native-validation-2026-10-25)
remains pending independently of automated PASS.

Remaining six enchanted helmets (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua tools/test_helmet_passives_content.lua tools/test_helmet_passive_detection.lua tools/test_apparel_authored_slots.lua --test tools/test_helmet_passives_content.lua tools/test_helmet_passive_detection.lua tools/test_apparel_authored_slots.lua tools/test_detection.lua tools/test_detection_channel.lua tools/test_apparel_slot_policy.lua tools/test_apparel_slot_ui.lua tools/test_apparel_ordinary_learning.lua tools/test_nontransferable_enchantments.lua tools/test_apparel_passive_actor_parity.lua tools/test_typed_summon_duration.lua --registrations
python3 tools/test_remaining_helmet_native_records.py
python3 tools/test_helmet_passives_native_records.py
python3 tools/test_bound_helmet_native_records.py
python3 tools/build_staff_records.py --check
```

Validate18passive identities/16ENCH,25totalnativehelmetlinks,7newprofiles and
source/museum/Ordinator/reference preservation; authored392/521/22IDs35exceptions.
Actual LOAD, resource/current-save, combat, visual-concealment and passive Life
HUD fixtures remain distinct from [native acceptance/lore/AI limits](KNOWN_ISSUES.md#remaining-six-helmets--native-validation-2026-10-25).

Seven bound-armor helmets (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/content.lua scripts/Requiem/channel_item_profiles.lua scripts/Requiem/channel_scroll_rules.lua scripts/Requiem/casting_controller_player.lua scripts/Requiem/bound_armor_item_rules.lua scripts/Requiem/bound_armor.lua scripts/Requiem/bound_armor_global.lua --test tools/test_bound_helmet_content.lua tools/test_bound_helmet_lifecycle.lua tools/test_apparel_authored_slots.lua tools/test_apparel_slot_policy.lua tools/test_selected_item_content.lua tools/test_selected_item_charge_payment.lua tools/test_active_item_enchanting.lua tools/test_charged_release_controller.lua tools/test_bound_scroll_save.lua tools/test_scroll_skill.lua --registrations
python3 tools/test_bound_helmet_native_records.py
python3 tools/test_helmet_passives_native_records.py
python3 tools/build_staff_records.py --check
```

Validate all408 exact item lifetime variants, source-authenticated suit traits,
existing charge/source/creation/current-save owners and ordinary/scroll paths.
The native suite authenticates7new18totalHelmet/8Bootlinks, source ENCH and
physical/world preservation, all3 own addons, idempotence and read-only masters.
[Gameplay and NPC integration limits](KNOWN_ISSUES.md#seven-bound-armor-helmets--native-validation-2026-10-25)
remain explicit; automated tests do not establish native gameplay TESTED.

First ten enchanted helmets (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/content.lua scripts/Requiem/enchanting_item_overrides.lua scripts/Requiem/conjuration_duration.lua tools/test_helmet_passives_content.lua --test tools/test_helmet_passives_content.lua tools/test_apparel_authored_slots.lua tools/test_apparel_ordinary_learning.lua tools/test_nontransferable_enchantments.lua tools/test_typed_summon_duration.lua --registrations
python3 tools/test_helmet_passives_native_records.py
python3 tools/build_staff_records.py --check
```

Use the existing native ARMO builder:11 authenticated Armor Helmet sources,
10 private constant ENCHs and10 startup originals; Bloodworm museum alias shares
mechanics without another startup grant. Check source AODT/appearance/scripts/
flags/world/quest/source ENCH preservation, RU/EN Wounding-only name change,
ordinary exact-source learning and protected quest/artifact/museum policy.
The authored matrix expands to378 sources/511 ordinary positive components,
with17 exact-source/27 component exceptions and no generic crafting bypass.
Inspect actual equip/remove/replacement bonuses, school costs, duration of
Daedra/undead summons, social bonuses and current-save ownership after a full
restart; [gameplay remains UNTESTED](KNOWN_ISSUES.md#first-ten-enchanted-helmets--native-validation-2026-10-25).
Do not mark native gameplay TESTED from model or record validation alone.

Apparel/armor enchantment recipient matrix (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/enchantment_catalog.lua scripts/Requiem/enchanting_rules.lua scripts/Requiem/enchanting_player.lua tools/test_apparel_slot_policy.lua tools/test_apparel_authored_slots.lua tools/test_apparel_slot_ui.lua tools/fixtures/sanguine_apparel_subtypes_20261025.lua --test tools/test_apparel_slot_policy.lua tools/test_apparel_authored_slots.lua tools/test_apparel_slot_ui.lua tools/test_apparel_passive_creation.lua tools/test_active_item_enchanting.lua tools/test_attack_speed_enchanting.lua tools/test_pauldron_enchanting_policy.lua tools/test_apparel_ordinary_learning.lua tools/test_nontransferable_enchantments.lua tools/test_belt_passives_content.lua
```

Independent matrix tests all69 forms against16 exact native subtypes, partial
choices, actual common recipients/robe union, invalid enums, PLAYER orders,
authoritative commits and unchanged ingredient counts on rejection. Authored
initial audit covered367 profiles/498 components and exact15 source/25 component
exceptions; the first reviewed helmets expand this to378/511 and17/27. No generic
crafting allowance is derived from an exception. Active
creation, shared payment, crafted ledger/current saves and Attack Speed learning
retain their existing owners. Check cloth/armor hand/footwear labels on separate
tooltip lines, RU/EN, under the actual renderer after a full restart.

This policy changes no native records or registrations and requires no addon
rebuild. See [native checks and inherited fixture limits](KNOWN_ISSUES.md#apparel-recipient-matrix--native-validation-2026-10-25).
The old ring aggregate expects14 active sources despite the existing17; old
standard/resource weapon tests retain obsolete Karpal/Dagoth reason assertions.
Those failures are distinct from the focused passing recipient/source models.

Slave bracers / constant equipment Silence (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/attribute_effects.lua tools/test_gauntlet_passives_content.lua tools/test_slave_bracer_silence.lua --test tools/test_gauntlet_passives_content.lua tools/test_slave_bracer_silence.lua tools/test_fork_equipped_silence.lua tools/test_fork_constant_silence.lua tools/test_illusion_silence_casting.lua tools/test_max_magicka_penalty.lua tools/test_apparel_passive_actor_parity.lua tools/test_nontransferable_enchantments.lua
python3 tools/test_gauntlet_passives_native_records.py
python3 tools/test_slave_bracer_dialogue_native_records.py
python3 tools/test_ring_dialogue_native_records.py
python3 tools/test_apparel_names_dialogue_native_records.py
python3 tools/build_staff_records.py --check
```

The22-source content model preserves the previous20 item payloads/learning and
checks private constant Silence1 on both ordinary prison bracers. Runtime checks
use the existing equipped native-effect ledger and actual casting gate: MR0/100,
either/both hands, exact type/slot/source, removal, foreign/Fork Silence, current
save/load/death and Player/NPC/biped. Existing spell/scroll/item rules remain.
Native source/3-addon tests authenticate the original Drain Magicka3 and slave/
Dilborn release scripts, preserve prior armor, and check only the new lore text
with all conditions/scripts/key wording retained. Full-restart gameplay remains
UNTESTED; there is no new player equip lock or dependency edit.
The broader `test_illusion_silence_providers.lua` has an inherited missing
`actorCanMaintain` helper in its extracted Ward fixture at112, reproduced with
pre-task balance and attribute owner. It is not part of the passing command
above; earlier Detect/stream/Telekinesis sections pass. See KNOWN_ISSUES.

Second ten armored hand items / Wraithguard (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/blocking_ward_sources.lua tools/test_gauntlet_passives_content.lua tools/test_gauntlet_blocking_ward.lua --test tools/test_gauntlet_passives_content.lua tools/test_gauntlet_blocking_ward.lua tools/test_blocking_ward_sources.lua tools/test_blocking_ward.lua tools/test_blocking_ward_tooltip.lua tools/test_guard_ward_readiness.lua tools/test_actor_ward_local.lua tools/test_actor_wards.lua tools/test_greaves_passives_content.lua tools/test_boot_passives_content.lua tools/test_shield_passives_content.lua tools/test_nontransferable_enchantments.lua
python3 tools/test_gauntlet_passives_native_records.py
python3 tools/test_greaves_passives_native_records.py
python3 tools/test_boot_passives_native_records.py
python3 tools/test_shield_passives_native_records.py
python3 tools/test_snow_armor_unenchanted.py
python3 tools/build_staff_records.py --check
```

These cover20 exact source identities/19 constant ENCHs, ordinary/protected
learning, existing bonus consumers and the existing source/Guard/local/GLOBAL
Ward owners. Check Wraithguard's actual right/left gauntlet type/slot, registered
temper origins, one shared100WP pool and supported projectile behavior. Native
models preserve source ENCH/physical/quest script bytes and previous10 hand
records; gameplay/animations/quest/current-save acceptance remains UNTESTED.
No registration edit or full unrelated test suite is required for these profiles.
The extra `test_ward_enemy.lua` has an inherited dremora-only startup fixture
failure at18 on the existing Volendrung grant, reproduced with pre-task balance.
It is not part of the passing focused command above; see KNOWN_ISSUES.

First ten Horny Fist armored hand items (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/content.lua scripts/Requiem/enchanting_item_overrides.lua tools/test_gauntlet_passives_content.lua --test tools/test_gauntlet_passives_content.lua tools/test_greaves_passives_content.lua tools/test_boot_passives_content.lua tools/test_nontransferable_enchantments.lua --registrations
python3 tools/test_gauntlet_passives_native_records.py
python3 tools/test_greaves_passives_native_records.py
python3 tools/test_boot_passives_native_records.py
python3 tools/test_shield_passives_native_records.py
python3 tools/test_snow_armor_unenchanted.py
python3 tools/build_staff_records.py --check
```

Models use actual shared worn registration/learning and Combat helpers for
all10 ARMOGauntlet/Bracer sources, both hands, all humanoid actor kinds, weapon
isolation and existing attack-mode/native charge rules. Native model checks
source skill26/7-or9/30s, tuple subtype auth, ENAM-only3-addon generation,
other12 hand records/scripts and previous armor/native byte preservation.
Full-restart gameplay/equip/learning/save validation is separate UNTESTED work.

Reviewed enchanted greaves (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/content.lua scripts/Requiem/enchanting_item_overrides.lua tools/test_greaves_passives_content.lua --test tools/test_greaves_passives_content.lua tools/test_boot_passives_content.lua tools/test_shield_passives_content.lua tools/test_nontransferable_enchantments.lua --registrations
python3 tools/test_greaves_passives_native_records.py
python3 tools/test_boot_passives_native_records.py
python3 tools/test_shield_passives_native_records.py
python3 tools/test_snow_armor_unenchanted.py
python3 tools/build_staff_records.py --check
```

Use shared worn registrar/source policy and actual carry/ordinary AR consumers;
cover Player/NPC/biped equip/remove/current-save/foreign deltas, exact Hand Shield
teaching and protected Therana reward. Native model authenticates2 Greaves4
sources, shared Therana source/paired cuirass/reward INFO and all3 addon ENAM-only
overrides/idempotence; preserve all prior boots/shields/snow and other bytes.
No new effect/controller/dependency changes. Native gameplay acceptance remains
separate after a full restart.

Remaining enchanted boots (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/content.lua scripts/Requiem/channel_item_profiles.lua tools/test_boot_passives_content.lua tools/test_blinding_boots_content.lua tools/test_boot_channel_items.lua tools/test_channel_item_integration.lua tools/test_selected_item_content.lua tools/test_active_item_enchanting.lua --test tools/test_boot_passives_content.lua tools/test_blinding_boots_content.lua tools/test_boot_channel_items.lua tools/test_selected_item_content.lua tools/test_active_item_enchanting.lua tools/test_selected_item_charge_payment.lua tools/test_item_release_executors.lua tools/test_apparel_passive_actor_parity.lua tools/test_apparel_regeneration_actors.lua tools/test_max_magicka_penalty.lua --registrations
python3 tools/test_boot_passives_native_records.py
python3 tools/test_shield_passives_native_records.py
python3 tools/test_snow_armor_unenchanted.py
python3 tools/test_selected_item_native_records.py
python3 tools/build_staff_records.py --check
```

The boot channel test executes common channel-item integration once internally;
do not separately repeat test_channel_item_integration without a new reason.
It uses actual profile/controller/GLOBAL payment/provider for3 boot identities,
partial packets, refunds/depletion/interruption/current-save and crafted armor.
Passive tests execute actual worn registrar/learning/pure/movement/resource/
Fatigue/Impact owners for Player/NPC/biped, preserving prior Blinding/Ten Pace.
Native model covers8 ARMO sources and unchanged283/272 CLOT scope, museum scripts,
shared ENCHs/physicals/quests; only6 new native boot records per addon.
The broader test_levitation.lua has an inherited legacy-provider failure at493,
reproduced using pre-task source snapshots; new boot integration is separate
coverage, not a claim that the broad suite passed. See KNOWN_ISSUES.

Shared Player Blind visual and Blinding Speed boots (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/content.lua scripts/Requiem/enchanting_item_overrides.lua scripts/Requiem/blindness_player.lua tools/test_blindness_player.lua tools/test_blinding_boots_content.lua tools/test_illusion_blind_content.lua --test tools/test_blindness_player.lua tools/test_blinding_boots_content.lua tools/test_illusion_blind_content.lua tools/test_illusion_blind.lua tools/test_illusion_blind_vision.lua tools/test_physical_avoidance_blind.lua tools/test_shield_passives_content.lua tools/test_apparel_passive_creation.lua tools/test_nontransferable_enchantments.lua tools/test_selected_item_content.lua --registrations
python3 tools/test_boot_passives_native_records.py
python3 tools/test_shield_passives_native_records.py
python3 tools/test_snow_armor_unenchanted.py
python3 tools/build_staff_records.py --check
```

The new visual model executes actual PLAYER lifecycle/UI layer/fades, disabled/
failed queries, menus/pause, no inactive/steady UI work and derived current-load
state. Source model executes real shared LOAD/policy, optional Speed attribute,
original/museum aliases, unique/borrowed denials, timed-spell/worn source cleanup,
actual all-actor Avoidance75% cap and NPC vision. Native model authenticates both
official Armor Boots5 sources, original Speed/Blind facts, museum script/flags,
ENAM-only generation/idempotence and unaffected shield/snow/source records.
Build own addons after private link changes; current full restart/render/equip/
quest/save checks remain separate UNTESTED acceptance. No dependency changes.

Global pauldron recipient ban and snow/Hand enchantment removal (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/enchanting_rules.lua scripts/Requiem/enchanting_player.lua scripts/Requiem/balance_config.lua tools/test_pauldron_enchanting_policy.lua --test tools/test_pauldron_enchanting_policy.lua tools/test_apparel_passive_creation.lua tools/test_active_item_enchanting.lua tools/test_enchant_spell_keyboard.lua tools/test_nontransferable_enchantments.lua tools/test_disenchant_layout.lua --registrations
python3 tools/test_snow_armor_unenchanted.py
python3 tools/test_shield_passives_native_records.py
python3 tools/build_staff_records.py --check
```

Policy model uses actual shared/PLAYER/GLOBAL owners for every55 passive/13
active form, self/NPC transactions, official/mod/custom/generated shoulders,
all6 selection orders and stale preview. Confirm no mutation on rejection,
kind-aware LPauldron/RPauldron enums and12 other blank snow bases remain eligible.
Native model authenticates exactly18 official source ENAM removals, original
capacity/AODT/flags/model/script/name preservation, all3 own addon generation/
idempotence and unchanged23 shields/shared ENCH/foreign records. Rebuild own
addons after changing native removals; masters/dependencies stay read-only.
Full-restart native gem/service/creation/equip/craft verification is separate.

Final shield batch / signed maximum-Magicka penalty (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/guard.lua scripts/Requiem/pure_bonuses.lua scripts/Requiem/attribute_effects.lua scripts/Requiem/balance_config.lua scripts/Requiem/content.lua scripts/Requiem/enchantment_catalog.lua tools/test_shield_guard_powers.lua tools/test_max_magicka_penalty.lua tools/test_shield_passives_content.lua tools/test_blocking_ward.lua --test tools/test_shield_guard_powers.lua tools/test_max_magicka_penalty.lua tools/test_shield_passives_content.lua tools/test_blocking_ward.lua tools/test_guard_ward_readiness.lua tools/test_shield_guard_transfer.lua tools/test_apparel_passive_actor_parity.lua tools/test_apparel_regeneration_actors.lua tools/test_nontransferable_enchantments.lua --registrations
python3 tools/test_shield_passives_native_records.py
python3 tools/build_staff_records.py --check
```

Models use actual Guard for fixed Goblin1HP/s/Darksun5FP/s, costs/caps/READY/
life/source/knockout gates, Player/NPC/biped and registered origins; actual
resource/regen owners cover signed MP penalty, zero floor, mixed Fortify,
foreign modifier/current-save and no refill on removal. Full local/GLOBAL Ward
fixture tests authored Darksun100 alongside Spellbreaker200/Warlock100, without
summing or native Reflect. Native23-source suite preserves original DarkSun
script including bytecode/text/message and source flags/physical fields.
Only3 new ARMO records may change relative to this batch baseline; first20 and
unrelated records stay. Full-restart native checks remain separate.

Second shield batch / conditional blocking powers (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/guard.lua scripts/Requiem/blocking_ward_sources.lua scripts/Requiem/elemental_stream_actor.lua scripts/Requiem/balance_config.lua scripts/Requiem/content.lua scripts/Requiem/enchantment_catalog.lua tools/test_shield_guard_powers.lua tools/test_shield_guard_transfer.lua tools/test_shield_passives_content.lua tools/test_blocking_ward_sources.lua tools/test_blocking_ward.lua --test tools/test_shield_guard_powers.lua tools/test_shield_guard_transfer.lua tools/test_shield_passives_content.lua tools/test_blocking_ward_sources.lua tools/test_blocking_ward.lua tools/test_actor_ward_receivers.lua tools/test_disenchant_layout.lua --registrations
python3 tools/test_shield_passives_native_records.py
python3 tools/build_staff_records.py --check
```

Actual Guard model checks READY flat5HP/s gates/caps and paid normal/perfect
melee-contact claims, exact source/TTL/retirement/replay and fresh-instance
current-save sequence restoration. Shared transfer model checks real victim
resolver/final Combat tail and exact Guard/Cloak receipt routing, MR/Weakness/
absorption/godmode/overkill, no Ward/XP/heavy impact VFX. Tempered sources use
actual registered Smithing origins. Real local/GLOBAL Ward model also tests
authored Spellbreaker200/200 with simultaneous Warlock100 and no pool sum.
Native source model covers20 exact shield links and winning DLC evidence;
only new ten armor records may change, original first batch/unrelated bytes
stay. Full native restart/gameplay validation remains separate.

First ten enchanted shields (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/content.lua scripts/Requiem/enchanting_item_overrides.lua scripts/Requiem/enchanting_rules.lua tools/test_shield_passives_content.lua --test tools/test_shield_passives_content.lua tools/test_apparel_ordinary_learning.lua tools/test_apparel_passive_creation.lua tools/test_apparel_passive_actor_parity.lua tools/test_belt_passives_content.lua tools/test_ring_passives_content.lua tools/test_disenchant_layout.lua
python3 tools/test_shield_passives_native_records.py
python3 tools/build_staff_records.py --check
```

The shield model uses the real worn LOAD helper, pure reader, Guard formula and
shared source-learning analysis. Native preservation checks authenticate exact
official Shield8 ARMO sources, private ENAMs, RU/EN names, untouched source ENCH
users/physical fields/flags/scripts and record order across all3 own addons.
After changing a private link, generate own addons with build_staff_records.py;
external masters stay read-only. Native equip/block/current-load/removal and
learning require a separate full-restart check. All ten are in the active
additionalTestItems grant; the older smithing test kit is disabled.

Shared item-list keyboard navigation (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/item_picker_ui.lua scripts/Requiem/alchemy_mvp_player.lua scripts/Requiem/cooking_player.lua scripts/Requiem/smithing_crafting_ui.lua scripts/Requiem/smithing_upgrade.lua scripts/Requiem/enchanting_player.lua scripts/Requiem/spell_buying_player.lua scripts/Requiem/security_lockpicking_player.lua scripts/Requiem/context_actions_player.lua scripts/Requiem/context_ui.lua scripts/Requiem/mysticism_teleport_player.lua --registrations --test tools/test_item_picker_keyboard.lua tools/test_smithing_keyboard_navigation.lua tools/test_alchemy_cooking_keyboard.lua tools/test_enchant_spell_keyboard.lua tools/test_lockpick_keyboard_navigation.lua tools/test_context_probe_keyboard.lua tools/test_teleport_keyboard_navigation.lua
```

Use canonical input.KEY.UpArrow/DownArrow/Enter/NP_Enter and numeric event.code,
not test-only Up/Down/Return aliases. Physical W/S must work when symbol is a
Russian letter; plain symbol fallback supports w/s. See the installed OpenMW
Lua API or [official input documentation](https://openmw.readthedocs.io/en/latest/reference/lua-scripting/openmw_input.html#type-keyboardevent).
Test focus ownership with multiple real shared registrations and host modes,
not just hardcoded true. No cursor movement may trigger a gameplay transaction;
multi-select Enter delegates to its original toggle. Native key delivery,
repeat and font/focus appearance require separate OpenMW confirmation.

Disenchanting layout (2026-10-25), no native rebuild required:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/enchanting_player.lua tools/test_disenchant_layout.lua --test tools/test_disenchant_layout.lua tools/test_staff_enchanting_ui.lua tools/test_apparel_ordinary_learning.lua tools/test_nontransferable_enchantments.lua tools/test_active_item_enchanting.lua
```

The focused model supplies actual RU/EN copy to the production PLAYER builder,
checks both perk branches, fixed shell section heights, separate learned-effect
rows/tooltips, larger-list scrolling, protected/partially-known sources and the
unchanged GLOBAL destruction/learning transaction. Native font/UI rendering is
separate UNTESTED acceptance.

Approved ordinary apparel expansion (2026-10-25), current source/creation checks:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/active_item_enchanting.lua scripts/Requiem/enchantment_catalog.lua scripts/Requiem/enchanting_rules.lua scripts/Requiem/enchanting_global.lua scripts/Requiem/enchanting_player.lua scripts/Requiem/channel_item_profiles.lua scripts/Requiem/content.lua scripts/Requiem/balance_config.lua scripts/Requiem/attribute_effects.lua scripts/Requiem/movement.lua scripts/Requiem/health_regen.lua scripts/Requiem/magicka_regen.lua scripts/Requiem/combat.lua --test tools/test_apparel_ordinary_learning.lua tools/test_apparel_passive_creation.lua tools/test_active_item_enchanting.lua tools/test_apparel_passive_actor_parity.lua tools/test_apparel_regeneration_actors.lua tools/test_creature_unarmed_item_bonuses.lua --registrations
python3 tools/check_project.py --test tools/test_nontransferable_enchantments.lua tools/test_selected_item_content.lua tools/test_channel_item_integration.lua tools/test_selected_item_charge_payment.lua tools/test_item_release_executors.lua tools/test_sanguine_artifacts_content.lua tools/test_shoe_speech_passives.lua tools/test_glove_passives_content.lua tools/test_belt_passives_content.lua tools/test_robe_passives_content.lua tools/test_amulet_passives_content.lua tools/test_ring_passives_content.lua
python3 tools/test_selected_item_native_records.py
python3 tools/build_staff_records.py --check
```

The independent source fixture authenticates160 actual passive sources and39
source-backed kinds; active models coverseven sources/six sourced forms andall13
creations. Test actual PLAYER/GLOBAL learning, creation/NPC payment/refunds,
current-save crafted origins, protected original/copy/derived sources, full
constant/selector payload, mixed components, per-effect units and Muffle slots.
Actor models preserve native nonbiped/biped baselines while applying explicit
resource/carry/movement/regeneration/unarmed bonuses. Native gameplay UNTESTED;
remaining Creature attack-cost and future AI gaps stay in KNOWN_ISSUES.
Historical before-expansion source counts below describe their dated changes.

Created summon timers additionally run:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/conjuration.lua scripts/Requiem/conjuration_global.lua scripts/Requiem/conjuration_status.lua --test tools/test_crafted_summon_status.lua tools/test_conjuration_global_save.lua tools/test_conjuration_scroll_runtime.lua tools/test_typed_summon_duration.lua tools/test_glove_summon_duration.lua
```

Keep authored LOAD enumeration unchanged. Test exact missing duration creation,
cache reuse, two independent instances, current-save/in-flight recovery,
delayed/transient-failure retry and stale/expired/capped/foreign replies. Timers
are inert UI markers and must never own actual summon lifetime or create pets.

Four nontransferable ordinary effects (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/enchantment_catalog.lua scripts/Requiem/enchanting_rules.lua scripts/Requiem/enchanting_player.lua scripts/Requiem/staff_enchanting.lua tools/test_nontransferable_enchantments.lua tools/test_staff_enchanting.lua tools/test_amulet_passives_content.lua tools/test_ring_passives_content.lua --test tools/test_nontransferable_enchantments.lua tools/test_sanguine_artifacts_content.lua tools/test_shoe_speech_passives.lua tools/test_glove_passives_content.lua tools/test_belt_passives_content.lua tools/test_robe_passives_content.lua tools/test_amulet_passives_content.lua tools/test_ring_passives_content.lua tools/test_elemental_melee_disenchant.lua tools/test_attack_speed_enchanting.lua tools/test_staff_enchanting.lua tools/test_staff_enchanting_ui.lua
```

The focused test reuses the actual staff/UI fixture/shared-rule/GLOBAL owners,
not a duplicate source classifier. Deny all four catalogue entries in PLAYER
status, forged learning and player/NPC-service creation while preserving item,
soul, gold and knowledge. All160 current passive source profiles remain allowed. A
model-only reviewed mixed source may teach Shield but not any excluded kind;
verify full payload/ENCH/constant/explicit-teaches facts, registered origins,
foreign copies, ownership/perk/identity and true unique/script protections.
The source roster is expanded by the current task above. Native gameplay remains UNTESTED;
Light staff casting stays available for found/current saved crafted profiles,
but learning/creation is excluded (27 transferable/28 usable staff forms).
no native addon rebuild, registration or unrelated full suite is required.

Apparel special-source protection and ordinary-source audit (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua tools/test_robe_passives_content.lua tools/test_ring_passives_content.lua tools/test_belt_passives_content.lua --test tools/test_robe_passives_content.lua tools/test_ring_passives_content.lua tools/test_belt_passives_content.lua
python3 tools/check_project.py --test tools/test_elemental_melee_disenchant.lua
python3 tools/build_staff_records.py --check
```

The three actual LOAD/content/consumer/learning models separate historical
pre-enrollment raw/pure allowances from current denials of the six confirmed
special sources. Cover known effects, changed source/payload, registered
derivatives and foreign copies; retain15 permissions and exact generic payload
guards. Only six source-policy headers changed in balance_config; no numeric/
effect/native/registration edit requires rebuilding addons or full gameplay
tests. Keep native menu/destruction acceptance UNTESTED until tested in OpenMW.
New sources in the dated324-item audit remain proposals, not production inputs.

Apparel display names (2026-10-25):

```sh
python3 tools/build_staff_records.py
python3 tools/test_apparel_names_native_records.py --check-installed
python3 tools/test_apparel_names_dialogue_native_records.py --check-installed
python3 tools/test_apparel_economy_native_records.py --check-installed
python3 tools/test_remaining_apparel_native_records.py
python3 tools/test_ring_passives_native_records.py
python3 tools/test_amulet_passives_native_records.py
python3 tools/test_selected_item_native_records.py
python3 tools/test_robe_passives_native_records.py
python3 tools/test_belt_passives_native_records.py
python3 tools/test_glove_native_records.py
python3 tools/test_shoe_speech_native_records.py
python3 tools/test_apparel_enchantment_removal.py
python3 tools/test_ring_dialogue_native_records.py
python3 tools/build_staff_records.py --check
```

Authored79-ID names feed the existing CLOT writer with authenticated official
sources; no dated CSV or balance score is a production name input.21 reviewed
INFO texts share the existing native dialogue writer, which defaults to its
previous exact4-ring scope unless include_apparel=True. New names-only checks
preserve all non-FNAM bytes; dialogue checks preserve source/own filters,
scripts/rewards/Choice/journal indices/topic links and idempotence. Current
installed checks cover all three addons and324 unchanged canonical prices.
Existing synthetic tests without explicit name arguments retain strict source
name assertions. No Lua runtime/registration change or unrelated full suite is
needed; full restart/native acceptance remains separate.

Apparel economy and17 stronger profiles (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua tools/test_apparel_economy_services.lua tools/test_sanguine_artifacts_content.lua tools/test_sanguine_magic_cost.lua tools/test_sanguine_combat_bonuses.lua tools/test_glove_passives_content.lua tools/test_shoe_speech_passives.lua tools/test_belt_passives_content.lua tools/test_ring_passives_content.lua --test tools/test_sanguine_artifacts_content.lua tools/test_sanguine_magic_cost.lua tools/test_sanguine_combat_bonuses.lua tools/test_glove_passives_content.lua tools/test_shoe_speech_passives.lua tools/test_belt_passives_content.lua tools/test_ring_passives_content.lua tools/test_apparel_economy_services.lua tools/test_recharge_service_pricing.lua
python3 tools/test_apparel_economy_native_records.py --check-installed
python3 tools/test_remaining_apparel_native_records.py
python3 tools/test_ring_passives_native_records.py
python3 tools/test_amulet_passives_native_records.py
python3 tools/test_selected_item_native_records.py
python3 tools/test_robe_passives_native_records.py
python3 tools/test_belt_passives_native_records.py
python3 tools/test_glove_native_records.py
python3 tools/test_shoe_speech_native_records.py
python3 tools/test_apparel_enchantment_removal.py
python3 tools/test_ring_dialogue_native_records.py
python3 tools/build_staff_records.py --check
```

When changing exact native prices, run `python3 tools/build_staff_records.py`
before --check-installed. The writer's324-key map lives only in central config;
the dated audit is a test census, not a production build input. Synthetic calls
without pricing retain strict original CTDT assertions; real-addon assertions
pass explicit current canonical values. The new model separately verifies all
non-value bytes/scripts/ENAM/locale/order/flags/header/source guards/idempotence.
The service model exercises actual14-profile native-value lookup, full/partial
quotes and GLOBAL gold/soul/charge transactions. Existing Lua models cover all17
profiles/current consumers/Player/NPC/learning/caps/removal. No full unrelated
suite or new runtime registration is required. Native acceptance remains UNTESTED.

Remaining official apparel (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua tools/test_ring_passives_content.lua tools/test_shoe_speech_passives.lua tools/test_barilzar_plain_ring.lua --registrations --test tools/test_ring_passives_content.lua tools/test_shoe_speech_passives.lua tools/test_barilzar_plain_ring.lua tools/test_ranged_handling_tempo.lua tools/test_sanguine_bow_handling.lua
python3 tools/test_remaining_apparel_native_records.py
python3 tools/test_ring_passives_native_records.py
python3 tools/test_shoe_speech_native_records.py
python3 tools/test_apparel_enchantment_removal.py
python3 tools/test_ring_dialogue_native_records.py
python3 tools/build_staff_records.py --check
```

Ring113/three-shoe models exercise real consumers/two-slot/removal and authentic
raw/pure permissions, preserving Aesliip as the seventh valid teaching and its
owned current/max/save state. Raven Eye uses actual ranged handling/stamina draw
phases/class/perks, preserving crossbow/throw/release; Helseth caps/HealthRegen,
Variner Speech/Barter and Surefeet Impact15/cap75 stay with current owners.
Barilzar's actual enchanting policy remains script-sensitive after ENAM removal;
no channel/passive/charge payload. Focused native source/script/quest checks
preserve on-equip destinations/TR_SothaSil100 redirect, four Baladas rewards,
Variner/Aesliip handouts and original flags. Native scope283/272/11; all eight
existing apparel suites plus the new focused suite passed for changed source
counts. Native gameplay acceptance remains separate. No runtime owner edit or
full unrelated Lua suite is required for these data changes.

Final six utility rings (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/detect_channel_player.lua scripts/Requiem/telekinesis_player.lua scripts/Requiem/casting_controller_player.lua tools/test_selected_utility_channels.lua tools/test_selected_item_content.lua tools/test_charged_release_controller.lua tools/test_item_release_executors.lua tools/test_ring_passives_content.lua --registrations --test tools/test_selected_utility_channels.lua tools/test_selected_item_content.lua tools/test_charged_release_controller.lua tools/test_item_release_executors.lua tools/test_ring_passives_content.lua tools/test_channel_item_integration.lua tools/test_selected_item_charge_payment.lua tools/test_item_knock.lua tools/test_amulet_passives_content.lua
python3 tools/test_selected_item_native_records.py
python3 tools/test_ring_passives_native_records.py
python3 tools/test_ring_dialogue_native_records.py
python3 tools/build_staff_records.py --check
```

Real selected-owner/GLOBAL-native-charge/controller-options/provider integration
covers held Detect/Telekinesis at zeroMP/XP/native payload,30/60/144FPS paid-time
bounds/depletion, exact identity/forgery/stale stop, pending refunds/start failure
and release/source/cell/death/menu/animation/current-load cleanup. Selected14,
worn109/Fenrick real wear15/30,10 release routes/seven teleport sources/shared
marks preserve prior9 sources/108 passives. Native scope277/267/10; preserve
Adusamsi/Detect/Distant quest promises/results, original flags/shared sources
and prior record bytes/order. Native equipment/UI/quest/save acceptance remains
separate. Additional provider regressions run once: test_telekinesis_player.lua,
test_telekinesis_cost.lua, test_telekinesis_fallback.lua, test_detection_channel.lua,
test_detection_scroll_provider.lua, test_detection_scroll_controller.lua,
test_channel_scroll_provider.lua and test_channel_scroll_transactions.lua.
When shared native fixture counts change, also run the existing amulet/robe/
belt/glove/shoe/removal native suites; all eight apparel suites passed here.

Remaining eight eleventh-batch rings (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua tools/test_ring_passives_content.lua --test tools/test_ring_passives_content.lua tools/test_item_knock.lua tools/test_selected_item_content.lua tools/test_sanguine_combat_bonuses.lua
python3 tools/test_ring_passives_native_records.py
python3 tools/test_selected_item_native_records.py
python3 tools/test_ring_dialogue_native_records.py
python3 tools/build_staff_records.py --check
```

The108-profile model retains prior100/six valid teachings and nine selected
charged sources, verifies three raw/pure elemental teachings deliberately end
and five Poison denials stay. Actual Player/NPC Poison/Common/Blight100% caps/
weaknesses without MR/Corprus, H2H Normal3/Power4.5 Health-Fatigue and matching
elemental15/cap90/MR bridge cover one/two/mixed/removal. Native271/261/10 fixtures
preserve paired Toxic Cloud reward/shared poisonbloom and five Tribunal Icegrip
reward variants/highPocketsScript. No owner/registration edit; the existing
Knock integration guards the two charged exceptions. Native equipment/UI/quest/
save acceptance remains separate.

Selected charged Knock rings (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/content.lua scripts/Requiem/channel_item_profiles.lua scripts/Requiem/channel_scroll_player.lua scripts/Requiem/staff_test_global.lua scripts/Requiem/casting_controller_player.lua scripts/Requiem/targeted_spells_player.lua scripts/Requiem/targeted_spells_global.lua scripts/Requiem/knock.lua --registrations --test tools/test_item_knock.lua tools/test_selected_item_content.lua tools/test_channel_item_integration.lua tools/test_charged_release_controller.lua tools/test_item_release_executors.lua tools/test_selected_item_charge_payment.lua tools/test_knock.lua tools/test_ring_passives_content.lua tools/test_amulet_passives_content.lua
python3 tools/test_selected_item_native_records.py
python3 tools/test_ring_passives_native_records.py
python3 tools/test_ring_dialogue_native_records.py
python3 tools/build_staff_records.py --check
```

The new integration executes real selected-item authority, GLOBAL-only native
charge debit/released-proof claim and targeted LOCAL/GLOBAL Knock/security;
only engine APIs and unrelated effects are mocked. It covers distinct payment/
source tokens, all five tiers/boundaries, Key Only, unchanged traps/ownership,
refund/spent outcomes, replay/forgery/epoch/TTL and current-load races. Existing
seven apparel sources and ordinary Knock/scroll ceilings remain. Native scope
is263/253/10, selected profiles9 (seven Amulet9/two Ring8), worn rings100. Regress
staff/NPC Ward payments and scroll/elemental targeted transport for these shared
owner changes. Source/native proof preserves exact four winning Ondusi reward
branches and original fields; no new registration or external edit. Engine
equipment/UI/aim/animation/charge/current-save acceptance is still separate.
Shared consumer regression group: `test_staff_payment.lua`,
`test_actor_staff_ward.lua`, `test_channel_scroll_transactions.lua`,
`test_channel_scroll_integration.lua`, `test_destruction_scroll_projectiles.lua`.

Tenth ten worn rings (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua tools/test_ring_passives_content.lua --test tools/test_ring_passives_content.lua tools/test_amulet_final_modifiers.lua tools/test_sanguine_magic_cost.lua tools/test_regeneration_penalties.lua
python3 tools/test_ring_passives_native_records.py
python3 tools/test_ring_dialogue_native_records.py
python3 tools/build_staff_records.py --check
```

The100-profile model retains previous90/six valid teachings and proves all ten
already denied raw/pure learning. Exercise actual visual-only5/10/15 modifiers,
Expertise5 gates, school-specific Illusion5/Destruction10/cap80, Fatigue regen25,
Health15 max/current save ownership and MR10/weakness/cap90, both slots/mixed/
removal. Native261/251/10 apparel fixtures preserve Crying/Tears identities/
different capacities/shared ENCH and other weariness/weeping users. No new
owner or dialogue edit; native equipment/UI/save acceptance remains separate.

Ninth ten worn rings (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua tools/test_ring_passives_content.lua --test tools/test_ring_passives_content.lua tools/test_creature_resistance_cap.lua tools/test_spell_absorption.lua
python3 tools/test_ring_passives_native_records.py
python3 tools/test_ring_dialogue_native_records.py
python3 tools/build_staff_records.py --check
```

The90-profile model checks exact sources/raw-pure learning before all ten
approved removals, earlier80/six retained teachings, native resistance5/10/15
tiers with repeated MR/weakness/cap90, incoming-only scope, both slots/mixed/
removal and Shocking Touch's max/current Magicka25 save/load ownership. Native
251/241/10 apparel fixtures retain original fields/shared ENCHs and Dire
Shardbolt's two quests/current RU persuasion copies. No new owner/dialogue edit.
Model/record checks do not establish native equipment/UI/quest/save acceptance.

Eighth ten worn rings (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua tools/test_ring_passives_content.lua --test tools/test_ring_passives_content.lua tools/test_fire_spell_damage.lua tools/test_sanguine_magic_cost.lua tools/test_destruction_elemental_profiles.lua tools/test_scroll_skill.lua
python3 tools/test_ring_passives_native_records.py
python3 tools/test_ring_dialogue_native_records.py
python3 tools/build_staff_records.py --check
```

The80-profile model covers all ten approved raw/pure-migrated elemental teaching
removals and retains previous70 profiles/six valid Shield/Health sources. Check
actual Fire Health/Burning-only scope, school/global cost80 cap, resistance and
Wildfire weakness, owned Magicka25, both ring slots/mixed copies/removal and
virtual scroll skill25. Both Fireball IDs must remain distinct with equal10%
amplification; native241/231/10 apparel fixtures preserve original shared ENCHs,
prices/capacities and rewards/centurion. No new dialogue override or owner change.
Actual native equipment/UI/quest/current-save acceptance remains separate.

Seventh ten worn rings (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua tools/test_ring_passives_content.lua --test tools/test_ring_passives_content.lua tools/test_sanguine_combat_bonuses.lua tools/test_regeneration_penalties.lua tools/test_amulet_final_modifiers.lua tools/test_pure_bonus_reads.lua tools/test_all_melee_damage.lua tools/test_power_stamina_gate.lua
python3 tools/test_ring_passives_native_records.py
python3 tools/test_ring_dialogue_native_records.py
python3 tools/build_staff_records.py --check
```

The70-profile model checks the approved four Damage Stamina source removals
against authentic raw/pure-migrated sources and retains all prior60 profiles.
Actual Player/NPC H2H Normal/Power Health/Fatigue paths, common target defenses,
resource maxima/percentage regeneration, Black Hand's Short Blade scope and
resistance caps, both slots/mixed copies/removal are exercised. No new gameplay
owner, creature equipment slot or registration. Native tests preserve source
names/fields/shared ENCHs and quest rewards; no new dialogue override is needed.
Native equipment/UI/quest/current-save acceptance remains a separate check.

Sixth ring batch completion (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua tools/test_ring_passives_content.lua --test tools/test_ring_passives_content.lua tools/test_sanguine_combat_bonuses.lua tools/test_sanguine_magic_cost.lua tools/test_all_melee_damage.lua tools/test_destruction_elemental_profiles.lua tools/test_impact_reaction_state.lua tools/test_amulet_final_modifiers.lua tools/test_equipment_cloak_aura.lua tools/test_vampiric_transfer.lua
python3 tools/test_ring_passives_native_records.py
python3 tools/test_ring_dialogue_native_records.py
python3 tools/build_staff_records.py --check
```

The60-ring model authenticates original raw/migrated source permissions, including
Felm's deliberately ended Fire Damage teaching, and existing real consumers for
weapon-only two-branch damage, handed/directional normal/power AP/cap, Fire-only
spell Health amplification, school costs, resistance/Impact/AR/stealth/resources,
stacking and removal. Native suites use221/211/10 apparel scope. Blackjinx adds
one INFO/one DIAL group to the existing narrow override helper; preserve every
other native field and only translate quoted EN Choice captions. No broad game
suite or archive is required for these data changes. Native acceptance remains
separate; previous Vampiric implementation/visual-off is not rebalanced.

Vampiric equipped Cloak aura (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/content.lua scripts/Requiem/equipment_aura_sources.lua scripts/Requiem/elemental_hostility.lua scripts/Requiem/elemental_cloak_player.lua scripts/Requiem/elemental_hit_delivery.lua scripts/Requiem/elemental_stream_actor.lua scripts/Requiem/combat.lua --registrations --test tools/test_equipment_cloak_aura.lua tools/test_vampiric_transfer.lua tools/test_ring_passives_content.lua tools/test_elemental_hit_delivery.lua tools/test_destruction_cloaks.lua tools/test_destruction_scroll_cloaks.lua tools/test_actor_ward_receivers.lua
python3 tools/test_ring_passives_native_records.py
python3 tools/build_staff_records.py --check
```

The new emitter test runs actual source/provider/hostility/lifecycle code on all
three eligible classes with native-shaped equipment/AI. The transfer test runs
the real victim/resolver/delivery and existing Combat successful-tail wrapper
against queued native actions, including return-false veto without field edits.
This proves bounded final-resolved credit, not a post-engine actual-loss receipt.
Use existing stream/Magnus, Cloak/scroll, Charm/Nightmare, elemental profiles/
stagger and owned contact consumers for the shared delivery/tail change. Native
apparel suites use212/202/10 and51 reviewed rings, preserving the Vampiric museum
donor/exhibit. Existing scroll-content/perk extracted-fixture gaps are tracked
in KNOWN_ISSUES; do not repair unrelated production code or claim a full pass.

Fifth ten worn rings (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua tools/test_ring_passives_content.lua --test tools/test_ring_passives_content.lua tools/test_regeneration_penalties.lua tools/test_spell_absorption.lua tools/test_sanguine_combat_bonuses.lua tools/test_sanguine_magic_cost.lua tools/test_mobility_magic.lua tools/test_amulet_passives_content.lua tools/test_amulet_final_modifiers.lua tools/test_belt_passives_content.lua tools/test_selected_item_content.lua tools/test_staff_enchanting.lua
python3 tools/test_ring_passives_native_records.py
python3 tools/test_ring_dialogue_native_records.py
python3 tools/build_staff_records.py --check
```

The50-profile model retains six legitimate learning sources, including Blood's
Fortify Health, and44 denials. New cases use actual loaded/native+pure consumers
for Player/NPC resources/AR/weakness/caps, speech/cost/stealth/pickpocket, three
blunt families, Nuccius's ordinary Fatigue penalty without touching flat Restore
Fatigue or Health, and Equity's single pooled absorption writer/cap80%. Both ring
slots, stacking and removal are modeled. All8 apparel native suites now use
211sources/201private assignments. Native dialogue checks must preserve winning
official INFO/conditions/order/reward logic and translate only EN Choice captions.
The own3 INFO overrides use2 RU/EN DIAL groups. Installed sources are Russian;
actual English topic/hyperlink behavior still requires an English game check.
These checks do not establish OpenMW equipment/dialogue/quest/save acceptance.

Fourth ring batch completion (2026-10-25):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua tools/test_ring_passives_content.lua --test tools/test_ring_passives_content.lua tools/test_regeneration_penalties.lua tools/test_typed_summon_duration.lua tools/test_sanguine_magic_cost.lua tools/test_sanguine_combat_bonuses.lua tools/test_mobility_magic.lua tools/test_belt_passives_content.lua tools/test_amulet_passives_content.lua tools/test_staff_enchanting.lua tools/test_selected_item_content.lua
python3 tools/test_ring_passives_native_records.py
python3 tools/test_ring_tutorial_scripts.py
python3 tools/build_staff_records.py --check
```

Native ring tests cover40 authentic sources, exact private CLOT fields, source
flags/SCRI, quest/inventory/reward references and previous museum isolation.
Tutorial tests resolve official master precedence and preserve Tribunal's
state5/GetButtonPressed plus every non-message field. Never patch only the base
script: that loses the winning expansion control flow. All8 apparel native
suites use201sources/191assignments. Mock/record checks do not establish actual
OpenMW tutorial/equipment/quest acceptance. No whole-game suite or ZIP required.

Actor-owned Ward/Mirror mechanics (2026-10-24):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/ward_actor_rules.lua scripts/Requiem/actor_perks.lua scripts/Requiem/guard.lua scripts/Requiem/reflect_channel_player.lua scripts/Requiem/reflect_channel_global.lua scripts/Requiem/staff_test_player.lua scripts/Requiem/staff_test_global.lua scripts/Requiem/elemental_stream_actor.lua scripts/Requiem/balance_config.lua --test tools/test_ward_actor_rules.lua tools/test_actor_ward_perks.lua tools/test_actor_ward_physical.lua tools/test_actor_ward_local.lua tools/test_actor_wards.lua tools/test_actor_ward_receivers.lua tools/test_actor_staff_ward.lua tools/test_guard_ward_readiness.lua tools/test_blocking_ward_sources.lua --registrations
```

Run actual victim receiver tests and common Ward/Chrysamere/BitterMercy/Hasedoki,
targeted/mental/Sun projectile, staff payment, native charge observer, Demon/
Shadow/self-weapon and NPC casting/perk/cost consumers for shared-owner changes.
Do not infer gameplay acceptance from modeled engine services. Native record
rebuilds are unnecessary for these Lua/registration changes. The unrelated
older `test_spell_presentation.lua` Banish parameter gap remains tracked below.

Warlock's Ring blocking reflection (2026-10-24):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/guard.lua scripts/Requiem/blocking_ward_sources.lua scripts/Requiem/ward_profiles.lua scripts/Requiem/reflect_channel_player.lua scripts/Requiem/reflect_channel_global.lua scripts/Requiem/inventory_extender_integration.lua scripts/Requiem/balance_config.lua --test tools/test_guard_ward_readiness.lua tools/test_blocking_ward_sources.lua tools/test_blocking_ward.lua tools/test_blocking_ward_tooltip.lua tools/test_ring_passives_content.lua --registrations
python3 tools/test_ring_passives_native_records.py
python3 tools/build_staff_records.py --check
```

Use existing Chrysamere/BitterMercy/Hasedoki/Wards/targeted-projectile,
prepared/staff animation and staff-tooltip consumers for shared-owner changes.
Source/Guard/PLAYER/GLOBAL/UI31-ring models and eight native apparel suites
pass; actual engine services are mocked. Native gameplay remains UNTESTED.
The broader unchanged `test_spell_presentation.lua` currently fails Banish's
missing `power` parameter; [tracked separately](KNOWN_ISSUES.md#warlocks-ring--native-validation-2026-10-24).

Third ten worn rings (2026-10-24):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua tools/test_ring_passives_content.lua --test tools/test_ring_passives_content.lua tools/test_sanguine_combat_bonuses.lua tools/test_mobility_magic.lua tools/test_sanguine_magic_cost.lua tools/test_belt_passives_content.lua tools/test_amulet_passives_content.lua tools/test_staff_enchanting.lua tools/test_selected_item_content.lua
python3 tools/test_ring_passives_native_records.py
python3 tools/build_staff_records.py --check
```

The30-profile fixture retains previous20 contracts and authentic raw/migrated
learning. New cases execute native Self Light/no Night Eye, the actual percent
jump adapter/foreign Jump/airborne gates, Illusion-only and three-school Akatosh
cost/charge caps, strict9-slot native-ARMO/shield unarmored checks, resistance/MR/
weakness/cap owners, maximum-Magicka50/regen50, Wind movement/Impact and both ring
slots/removal. Eight native apparel suites use191-source/181-assignment scope,
30 original on-use/CE source payloads,31base reward/transfer INFOs and Tribunal
Phynaster museum scripts/hand-ins/foreign exhibit plus unused Akatosh duplicate.
They do not prove native equipment aggregation or quest gameplay. See the
[contract](DESIGN/ITEMS.md#third-ten-worn-rings--2026-10-24) and
[native checklist](KNOWN_ISSUES.md#third-ten-worn-rings--native-validation-2026-10-24).

Second ten worn rings (2026-10-24):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua tools/test_ring_passives_content.lua --test tools/test_ring_passives_content.lua tools/test_sanguine_weapon_charge.lua tools/test_sanguine_magic_cost.lua tools/test_amulet_final_modifiers.lua tools/test_impact_reaction_state.lua tools/test_belt_passives_content.lua tools/test_amulet_passives_content.lua tools/test_staff_enchanting.lua tools/test_selected_item_content.lua
python3 tools/test_ring_passives_native_records.py
python3 tools/build_staff_records.py --check
```

The20-profile fixture retains first10 cases and authentic raw/migrated learning,
then exercises new actual visual/impact/cost/charge/resource/carry consumers with
either ring slot, two copies, removal and common caps. Lifestone retains Fortify
Health teaching; the other9 new sources already denied it. Existing8 native
apparel suites use181-source/171-assignment scope and authenticate20 rings plus
21 quest reward/transfer INFOs, raw flags, shared ENCHs, localization and prior
addon bytes. Native equipment/UI/quest/save behavior remains UNTESTED; see the
[contract](DESIGN/ITEMS.md#second-ten-worn-rings--2026-10-24) and
[native checklist](KNOWN_ISSUES.md#second-ten-worn-rings--native-validation-2026-10-24).

First ten worn rings and two-slot summon lifetimes (2026-10-22):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/content.lua scripts/Requiem/enchanting_item_overrides.lua scripts/Requiem/conjuration_duration.lua tools/test_ring_passives_content.lua tools/test_typed_summon_duration.lua --test tools/test_ring_passives_content.lua tools/test_typed_summon_duration.lua tools/test_glove_summon_duration.lua tools/test_conjuration_scroll_runtime.lua tools/test_conjuration_scroll_controller.lua tools/test_conjuration_global_save.lua tools/test_staff_tooltips.lua
python3 tools/test_ring_passives_native_records.py
python3 tools/build_staff_records.py --check
```

The existing apparel native suites below also cover the expanded171-source /
161-assignment scope. Ring models execute authentic raw/pure-migrated learning,
RU/EN LOAD/private CE and current consumers with both physical ring slots. The
typed lifetime model enumerates288 legal cases for18 families, including two
instances of Ancestor, legal Undead140/Daedra90 totals, native status definitions,
ordinary/Quick/Empowered/item/NPC/skill25-scroll routes, IE/MWE and current saves.
The engine's actual equipped-effect aggregation remains modeled; native gameplay
is UNTESTED. This Ring8 enrollment supersedes the earlier unenrolled counts.
See the [contract](DESIGN/ITEMS.md#first-ten-worn-rings--2026-10-22) and
[native checklist](KNOWN_ISSUES.md#first-ten-worn-rings--native-validation-2026-10-22).

Final eight amulets and shared charged releases (2026-10-22):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/channel_scroll_player.lua scripts/Requiem/casting_controller_player.lua scripts/Requiem/mysticism_teleport_player.lua scripts/Requiem/restoration_healing_player.lua scripts/Requiem/channel_item_profiles.lua scripts/Requiem/casting_status_rules.lua scripts/Requiem/stealth_player.lua --test tools/test_charged_release_controller.lua tools/test_item_release_executors.lua tools/test_amulet_final_modifiers.lua tools/test_amulet_passives_content.lua tools/test_selected_item_content.lua tools/test_pure_bonus_reads.lua
python3 tools/test_amulet_passives_native_records.py
python3 tools/test_selected_item_native_records.py
python3 tools/build_staff_records.py --check
```

Actual controller/source/GLOBAL payment tests cover all five release items,
preparation/READY/button-up release marker, once-only charge/dispatch/refund,
menu/invalidations and current save disposition retries. Actual teleport/heal
executors cover shared marks/restrictions/choices, no item XP, native cures and
fixed50 Self healing, living/cap/provenance/failure cleanup. The new modifier
model executes actual stealth/profile and ordinary preparation owner snapshots;
the passive/source model now has71 profiles, selected-content model seven, pure
reader29 fields. Regress held/release scrolls, two charged channels, ordinary
healing/scroll healing, Sound/Silence and staff casting for common-owner edits.
Native gameplay remains [pending](KNOWN_ISSUES.md#final-eight-amulets--native-validation-2026-10-22).

Remaining eight seventh-batch passive amulets (2026-10-22):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua tools/test_amulet_passives_content.lua --test tools/test_amulet_passives_content.lua tools/test_regeneration_penalties.lua tools/test_sanguine_weapon_charge.lua tools/test_offhand_thrown_combat.lua tools/test_selected_item_content.lua tools/test_channel_item_integration.lua
python3 tools/test_amulet_passives_native_records.py
python3 tools/test_selected_item_native_records.py
python3 tools/build_staff_records.py --check
```

The expanded68-profile model checks actual worn LOAD payloads, RU/EN, authentic
native and pure-migrated learning (Gem Feeding's intentional Soultrap loss),
private/shared isolation, resource/regen/Speech/Conjuration/AP/weapon-charge/
Precision/ranged consumers and earlier profiles. Existing charge and throwing
models verify downstream weapon routes and G normalization; charged apparel
keeps its separate tariff. Native source checks preserve exact quest identities
and the separate unenchanted HlerVu heirloom. These do not establish gameplay
TESTED. [Manual checklist](KNOWN_ISSUES.md#seventh-batch-eight-passive-amulets--native-validation-2026-10-22).

Selected charged amulet channels (2026-10-22):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/channel_item_profiles.lua scripts/Requiem/channel_scroll_player.lua scripts/Requiem/casting_controller_player.lua scripts/Requiem/casting_status_rules.lua scripts/Requiem/detect_channel_player.lua scripts/Requiem/staff_charge.lua scripts/Requiem/staff_test_global.lua --test tools/test_channel_item_integration.lua tools/test_selected_item_charge_payment.lua tools/test_selected_item_content.lua
python3 tools/test_selected_item_native_records.py
python3 tools/build_staff_records.py --check
```

These actual-owner models use mocked public engine APIs/events, including
GLOBAL-only charge writes. Cover both items, ordinary Use/preparation, packet
acknowledgements, delayed replies/FPS, explicit item power, no Magicka/XP,
exact-copy interruption, disabled/missing-owner fallback suppression, paused and
unpaused menu ordering/no held restart, water depth, depletion/refunds and fresh
current-save cleanup including undelivered finalize/cancel messages. Also run
the existing held/release scroll, Silence/Sound and staff-stream/Flight suites
when changing these shared owners. Native checks and remaining gameplay checks
are linked from [Items](DESIGN/ITEMS.md#selected-charged-amulet-channels--2026-10-22).

Necromancer regeneration tradeoff (2026-10-21), focused shared-owner regressions:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/content.lua scripts/Requiem/pure_bonuses.lua scripts/Requiem/health_regen.lua scripts/Requiem/attribute_effects.lua --test tools/test_regeneration_penalties.lua tools/test_amulet_passives_content.lua tools/test_pure_bonus_reads.lua tools/test_robe_passives_content.lua tools/test_belt_passives_content.lua tools/test_sanguine_magic_cost.lua tools/test_sanguine_artifacts_content.lua
```

The complete regeneration-owner model covers Player/NPC, independent penalties,
zero/50/100/>100/negative magnitudes, mutations/rest, no130 gate, direct-restoration
isolation, live maximum/full/dead/range gates, current load and KO virtual debt/cap.
Models do not establish native gameplay; use the
[checklist](KNOWN_ISSUES.md#necromancer-amulet--native-validation-2026-10-21).
The older native-knockout/transmute-muscles fixtures currently lack unrelated
Weapon/interfaces mocks; see that checklist's recorded baseline failures. Do
not treat partial sections as complete suite success.

Reviewed worn amulets (2026-10-20 / extended 2026-10-21):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/content.lua scripts/Requiem/enchanting_item_overrides.lua --test tools/test_amulet_passives_content.lua tools/test_robe_passives_content.lua tools/test_belt_passives_content.lua tools/test_glove_passives_content.lua tools/test_shoe_speech_passives.lua tools/test_sanguine_artifacts_content.lua tools/test_sanguine_combat_bonuses.lua tools/test_spell_absorption.lua
python3 tools/build_staff_records.py
python3 tools/build_staff_records.py --check
python3 tools/test_amulet_passives_native_records.py
python3 tools/test_robe_passives_native_records.py
python3 tools/test_belt_passives_native_records.py
python3 tools/test_glove_native_records.py
python3 tools/test_shoe_speech_native_records.py
python3 tools/test_apparel_enchantment_removal.py
```

The earlier sixty-amulet pass used143 sources/133 private assignments, with
Ring8 unenrolled then; the current ring/native scope is documented above.
Check raw/migrated learning, private CE payloads, native original/source/dialogue
identity, RU/EN, live resources/regeneration/damage/fall/defenses and current-save
behavior. The independent official census is 81 amulets: 74/4/3 across masters.
Seven reviewed DLC amulets authenticate their exact Tribunal/Bloodmoon master,
with no base-source fallback. Expanded content checks include compound school
costs/Speech, Impact resistance, movement/jump and pickpocket/lockpick boundaries;
source learning audits distinguish native raw from migrated Speech effects and
the intentional former Arobar/Frost/Usheeja attack-teaching losses. Check the
third-batch unarmored/blunt/Fire-spell/barter/thief isolation and all60 profiles,
including unchanged Necromancer penalties. Fourth-batch checks cover school-cost
isolation, resistances/Impact,25-point Magicka ownership, regeneration25/50 and
Infectious Speech15/final Fatigue penalty25, with no old disease/raw-attribute
payload. Five fourth-batch attack-teaching permissions intentionally end; keep
quest IDs/hand-ins (especially `BM_Airship`) and first-batch Shield teaching.
Fifth-batch checks cover live handedness AP5 (Normal2.5/Power5 in the penetrating
direction, no perk required,80 cap and ranged/unarmed isolation), flatH2H3,
resource25 ownership, Speech5, MR10/Impact15 and base-only Magicka regeneration25.
All ten fifth-batch raw/migrated sources already denied learning; no teaching loss.
Sixth-batch checks cover typed amulet25 versus generic Heartrime, matching/opposite
belts, maximum90 and current-save durations; six old active summons and Lock/Open
are intentionally replaced. Verify Precision10/15 wear-only behavior, Conjuration
cost10, MR15/base regeneration25 and Magicka25. All ten already denied learning;
preserve shared ENCHs/alias pairs and distinguish Shades from Chameleon Shadows.
No starter or registration change. Models/source checks do not establish native
gameplay; use the [checklist](KNOWN_ISSUES.md#sixth-ten-amulets--native-validation-2026-10-21).

Robe/armor equipment exclusion (2026-10-20):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/equipment_compatibility.lua scripts/Requiem/equipment_compatibility_rules.lua scripts/Requiem/balance_config.lua scripts/Requiem/bound_armor.lua scripts/Requiem/inventory_extender_integration.lua --test tools/test_robe_equipment_compatibility.lua tools/test_daedra_equipment_curse.lua tools/test_bound_scroll_save.lua tools/test_bound_weapon_equip.lua tools/test_alteration_perks.lua tools/test_robe_passives_content.lua tools/test_sanguine_combat_bonuses.lua --registrations
```

Actual-owner models verify exact4 slots/category, deferred full-map writes,
both equip directions, pending cancellation/retries/current save, NPC isolation,
shared shield request and public tooltip branch; Bound lifecycle keeps restore/
marker/current-load rules. Keep curse assertions unchanged when extending API
fixtures. No native/addon rebuild is needed. Models do not establish native
inventory/menu/AI appearance or performance; use the
[pending checklist](KNOWN_ISSUES.md#robe-body-slot-exclusion--native-validation-2026-10-20).

Reviewed worn robe profiles (2026-10-20):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/content.lua scripts/Requiem/enchanting_item_overrides.lua --test tools/test_robe_passives_content.lua tools/test_belt_passives_content.lua tools/test_glove_passives_content.lua tools/test_shoe_speech_passives.lua tools/test_mysticism_sources.lua tools/test_spell_absorption.lua
python3 tools/build_staff_records.py
python3 tools/build_staff_records.py --check
python3 tools/test_robe_passives_native_records.py
python3 tools/test_belt_passives_native_records.py
python3 tools/test_glove_native_records.py
python3 tools/test_shoe_speech_native_records.py
```

All29 official robes use Robe4 authenticated private links and the shared
worn/effect owners. Verify source/template preservation, RU/EN CE payloads,
learning/provenance and actual resistance/resource/pooled-absorption/regen reads.
The native builder's robe-stage scope was83 sources:10 removals and73 private assignments,
including29 robes/28 private robe ENCHs. Elanande and both Lich records authenticate
from Tribunal; Woe and Whitewalker from Bloodmoon, without base-master fallback.
The independent native test proves the complete24/3/2 official-source census,
including the museum Lich script and shared private payload.
Preserve all earlier addon records/order and raw source/master bytes. These
models/data checks do not establish native gameplay; use the
[robe checklist](KNOWN_ISSUES.md#final-robes--native-validation-2026-10-20).

Woe/Heartrime/typed-amulet summon lifetimes also affect shared LOAD/status consumers:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/conjuration_duration.lua scripts/Requiem/conjuration_status.lua --test tools/test_typed_summon_duration.lua tools/test_glove_summon_duration.lua tools/test_conjuration_scroll_runtime.lua tools/test_conjuration_scroll_controller.lua tools/test_conjuration_global_save.lua tools/test_staff_tooltips.lua
```

Verify glove/robe/amulet/typed-belt totals0/15/25/40/50/65/75/90, no same-slot stacking,
all18 creature families, virtual25, current-save snapshots and matching LOAD/
runtime half-second rounding. Native solar, vulnerabilities, equipment and quest
behavior remain manual checks; models do not certify gameplay.

Reviewed worn belt profiles (2026-10-20):

```sh
python3 tools/build_staff_records.py
python3 tools/build_staff_records.py --check
python3 tools/test_belt_passives_native_records.py
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua --test tools/test_belt_passives_content.lua
```

The shared group contains41 exact ordinary/special belt profiles, plus separate10
Sanguine belts. Optional sourceFile selects an authenticated official master;
Ralen is read only from Tribunal.esm, with no fallback to the base master. Preserve prior native records and shared source ENCH; compare
new source copies and current addon bytes. Expand existing native/glove/shoe
scope fixtures when profiles change. Actual-owner checks cover compound worn payloads, Health Regen25/50/75
combat/rest rates, other stat consumers and learning policies; typed summon
changes additionally run `tools/test_typed_summon_duration.lua` and the existing
Aryon/Conjuration scroll/UI/save models; native equip/quest/save tests remain separate.

Sanguine artifacts (2026-10-19):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/content.lua scripts/Requiem/enchanting_item_overrides.lua scripts/Requiem/combat.lua scripts/Requiem/attack_tempo.lua scripts/Requiem/ranged_handling.lua scripts/Requiem/magic_cost_rules.lua scripts/Requiem/jump_charge_player.lua scripts/Requiem/smithing_upgrade_rules.lua scripts/Requiem/smithing_upgrade.lua scripts/Requiem/smithing_upgrade_global.lua scripts/Requiem/weapon_charge_cost.lua scripts/Requiem/bow_enchantments.lua scripts/Requiem/bow_enchantments_global.lua scripts/Requiem/staff_charge.lua scripts/Requiem/staff_test_player.lua scripts/Requiem/staff_test_global.lua scripts/Requiem/staff_test_tooltips.lua scripts/Requiem/enchanting_player.lua scripts/Requiem/enchanting_global.lua --test tools/test_sanguine_artifacts_content.lua tools/test_sanguine_combat_bonuses.lua tools/test_sanguine_magic_cost.lua tools/test_sanguine_smithing.lua tools/test_sanguine_weapon_charge.lua --registrations
```

Actual LOAD helpers, pure readers and ordinary/protected consumers are exercised,
including exact27 native identities, locale/pure migration, preview/GLOBAL learning
denials, family/armor isolation, six school costs, permanent smithing results and
single charge payment/refund. Existing expanded Jump/tempo models and affected
scroll/staff/bow/projectile consumers cover shared-owner regressions. Native
playtest/quest/save confirmation remains separate. No native item-link rebuild
is needed:27 original ENCHs are exclusive to their intended CLOT records.

Native exact apparel enchantment removal (2026-10-19 / shoes extended2026-10-20):

```sh
python3 tools/build_staff_records.py
python3 tools/build_staff_records.py --check
python3 tools/test_apparel_enchantment_removal.py
python3 tools/test_staff_records.py
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua
```

Reuse the existing equipment builder; installed OpenMW 0.51 LOAD cannot edit
Clothing. Ten current removal profiles authenticate native type/ENAM before
removal (nine shirts/pants/skirt and Sarandas Shoes1). Rilms/Conviction now have
separate reviewed worn speech profiles instead of removal. Synthetic fixtures prove ENAM-only edits, body-part/script/CTDT/name
preservation, shared ENCH/other-item isolation, RU/EN policy, category/deletion/
duplicate rejection and idempotence. Existing weapon regressions cover the
shared builder; actual addon byte comparison proves unrelated records stay
unchanged. No new script registration. Native UI/equip/use/quest checks remain
separate from these data/model tests.

Thrown absolute-damage control and material AP (2026-10-19):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/impact_model.lua scripts/Requiem/combat.lua scripts/Requiem/offhand_throw_test_player.lua scripts/Requiem/stats_window_integration.lua scripts/Requiem/alteration_test_starter_global.lua --test tools/test_thrown_material_ap.lua tools/test_volendrung_combat.lua tools/test_impact_weapon_classification.lua tools/test_offhand_thrown_combat.lua tools/test_offhand_throw_inventory.lua tools/test_physical_impact_ui.lua
```

AP tests execute actual canonical material metadata, arrow tables, actor perk
resolution and Combat hit/reconstruction/tooltip/display/summary functions.
Cover trained/untrained/progression/cap, source identity, neutral/selected G/
native references, NPC state, charge/rescue/glance, AP disabled and unchanged
damage/bow/crossbow rules. Impact models compare equal damage across different
maximum Health, unequal damage and Steel/Daedric against the same strong target.
The AP model also covers Spring/Fine Spring and Black/Fine Black nominal 100%
with ordinary perk/quality scaling, final 80% cap, actual native record API shape
and source/type isolation. The comparison starter only needs scoped syntax and
exact 51-ID catalog verification; temporary grants do not need new duplicate or
charge tests.
Native control/AP/UI behavior remains a separate validation step.

Staggering Throw Marksman perk (2026-10-19):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/perk_framework_integration.lua scripts/Requiem/marksman_perk_effects.lua scripts/Requiem/marksman_perk_bridge_global.lua scripts/Requiem/combat.lua --test tools/test_staggering_throw_perk.lua tools/test_marksman_perk_actor.lua tools/test_volendrung_combat.lua tools/test_offhand_thrown_combat.lua tools/test_impact_reaction_state.lua
```

Registration tests exercise actual requirements/funding/current reload and the
direct requirement graph edge, including existing node/edge preservation and
RU/EN config-driven descriptions. Actor tests cover ownership, explicit NPC
profile saves, central numeric authority and GLOBAL broadcast/request/reset.
Combat tests cover G/native thrown classification, ordinary force only,
resistance/no implicit KD, other weapon isolation and shared recovery immunity.
These models do not establish native tree rendering or gameplay balance.

Projectile material and smithing policy (2026-10-19):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/equipment_stats.lua scripts/Requiem/equipment_physical_material.lua scripts/Requiem/equipment_static_classification.lua scripts/Requiem/equipment_set_manifest.lua scripts/Requiem/smithing_upgrade_rules.lua scripts/Requiem/smithing_upgrade_global.lua --test tools/test_projectile_smithing_policy.lua tools/test_equipment_lazy_load.lua tools/test_static_equipment_data.lua tools/test_solvistapp_quest_contact.lua
```

The projectile policy model reads the reviewed52-record CSV but requires no
external master files or temporary exports. It exercises real metadata/rules
and both GLOBAL mutation handlers, preserving26 crafting recipes, checking
unknown/generated/enchanted records and ordinary melee/armor positive controls.
The offhand Combat model below also checks fixed full-G tooltip damage and
retained bow/crossbow behavior. Native gameplay remains a separate check.

Inventory-backed left-hand throwing (2026-10-19):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/offhand_throw_test_player.lua scripts/Requiem/offhand_throw_test_global.lua scripts/Requiem/offhand_throw_test_content.lua scripts/Requiem/offhand_throw_inventory.lua scripts/Requiem/offhand_throw_inventory_global.lua scripts/Requiem/offhand_throw_flight.lua scripts/Requiem/offhand_throw_arrow_stick.lua scripts/Requiem/combat.lua scripts/Requiem/combat_stamina.lua scripts/Requiem/charge_contact_fallback.lua --test tools/test_offhand_throw_preview.lua tools/test_offhand_throw_contact.lua tools/test_offhand_throw_inventory.lua tools/test_offhand_throw_flight.lua tools/test_offhand_throw_impact.lua tools/test_offhand_throw_arrow_stick.lua tools/test_offhand_thrown_combat.lua tools/test_offhand_throw_timeline.lua --registrations
python3 tools/build_offhand_throw_animation.py /path/to/extracted/meshes
python3 tools/test_offhand_throw_animation.py /path/to/extracted/meshes --niftest /path/to/niftest
```

Add the focused actual Combat/stamina offhand tests and affected physical/
enchanted-contact consumers when changing those adapters. Extract the vanilla
sources named/hash-locked by the builder with OpenMW `bsatool` into a flat
directory: `xbase_anim.1st.kf`, `xbase_anim.kf`, `xbase_animkna.kf`,
`xbase_anim.1st.nif`, `w_dagger_dragon.nif`; tests also need `xbase_anim.nif` and
`xbase_animkna.nif`. No Blender/Python packages or dependency writes. Five KFs/
YAML and five socket skeleton fragments ship in own Animations directories;
six earlier generated knife meshes remain unused development fixtures.

The inventory model keeps openmw.self distinct from self.object and exercises
the installed IE equipped dispatcher read-only when available. The flight model
uses audited original tip/tail witnesses, path normalization and11 aim directions
to verify the six local180-degree corrections, with+Y/stars/unknown defaults.

Impact tests locate installed SFP from current OpenMW data paths (or explicit
`REQUIEM_SFP_ROOT` / `REQUIEM_OPENMW_CFG`) and execute selected functions read-only,
not the full GLOBAL script. Arrow Stick tests discover the installed optional
mod via current config and execute its placement/impact owner with model APIs.
These reproduce fallback magic flashes and verify real-source Strike separation,
settings/filter delegation, source conservation and surface receipt guards.

Independent injection/FK checks exact parent/root semantics, existing arm curve
hashes and original geometry at first/READY/release; native niftest validates
loading. Scoped Lua models cover inventory identity/ammo exclusion, saved
selection and idempotent launch/contact/resource/XP boundaries. These establish
no native gameplay status. Restart fully to load skeleton extensions, select a
real inventory knife/dart/star, hold G with left hand free, release to throw.
See the [native checklist](KNOWN_ISSUES.md#inventory-backed-left-hand-throwing--native-checks-2026-10-19).
All new tuning belongs to `balance.offhandThrowTest`; damage/costs/XP/recovery
reuse existing shared combat rules and native GMSTs.

Run from the repository root with Python 3. The core checker needs no Python packages; the powder-image check below also needs Pillow. The Lua runner uses `luajit` on PATH, otherwise an existing OpenMW macOS LuaJIT library or `REQUIEM_LUAJIT_LIBRARY`. It does not install or modify a dependency.

Example for a local Property Debug change:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/property_debug_global.lua scripts/Requiem/property_debug_rules.lua --test tools/test_property_debug.lua
```

Check registration after changing Requiem.omwscripts:

```sh
python3 tools/check_project.py --registrations
```

For common-system changes, add the affected consumer tests to `--test`. Only when broad impact or unresolved regression risk warrants it, explicitly request the full Lua syntax/model suite:

```sh
python3 tools/check_project.py --all
```

`--all` covers Lua syntax and `tools/test_*.lua`, not Python tools or OpenMW gameplay. Python tool changes need their own focused checks. Documentation moves need content/link checks, not all game tests. Once relevant checks pass, rerun only after changes or new evidence. Automated tests never establish in-game TESTED status.

## Shared live bonus reads and maintained-source cleanup

The stateless `RequiemStaticData v1` owner must precede all consumers, through
distinct GLOBAL/local entry paths. Keep config raw keys/section aliases and the
equipment resolver's private caches. Static staff enrichment is deterministic;
no runtime state belongs in shared source tables. Focused owner/consumer checks:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/static_data.lua scripts/Requiem/static_data_global.lua scripts/Requiem/balance_config.lua scripts/Requiem/balance_config_damage_numbers.lua scripts/Requiem/equipment_stats.lua tools/test_static_data.lua tools/test_static_equipment_data.lua tools/test_staff_shared_enrichment.lua --test tools/test_static_data.lua tools/test_static_equipment_data.lua tools/test_staff_shared_enrichment.lua tools/test_equipment_lazy_load.lua tools/test_actor_metadata_loading.lua tools/test_damage_numbers_config_loading.lua tools/test_staff_roster.lua tools/test_staff_enchanting.lua --registrations
```

The portable-item theft signal must stay independent of the full balance
configuration even on pickup; the existing GLOBAL diagnostic owns its flags.
Check the real item/bridge/receiver/master-log chain and the other scoped
property consumers:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/property_theft_item.lua tools/test_property_theft_item_loading.lua --test tools/test_property_theft_item_loading.lua tools/test_property_theft_debug.lua tools/test_property_debug.lua tools/test_profile_entry.lua
```

Book recognition must not import the complete recipe/balance/equipment graph.
The full `crafting_knowledge` API must retain ordinary eager recipe tables:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/crafting_book_index.lua scripts/Requiem/crafting_knowledge.lua scripts/Requiem/smithing_book_listener.lua scripts/Requiem/smithing_book_usage_global.lua tools/test_crafting_book_loading.lua --test tools/test_crafting_book_loading.lua tools/test_crafting_availability_ui.lua tools/test_gem_powder_forge.lua
```

For the 2026-10-15 dependency reductions, exercise cold and first-use paths as
well as active owners. The small Health-number section remains part of the
central developer balance configuration, through the same public
`balance_config.damageNumbers` table; edit its single source in
`scripts/Requiem/balance_config_damage_numbers.lua`. Full config iteration must
remain ordinary Lua iteration. Focused import/source-scan regressions:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/equipment_stats.lua scripts/Requiem/attribute_effects.lua scripts/Requiem/ranged_handling.lua scripts/Requiem/armor_weight.lua scripts/Requiem/alchemy_poison_actor.lua scripts/Requiem/property_catalog.lua scripts/Requiem/restoration_healing.lua scripts/Requiem/restoration_aura_state.lua scripts/Requiem/pure_bonuses.lua scripts/Requiem/balance_config.lua scripts/Requiem/balance_config_damage_numbers.lua scripts/Requiem/damage_numbers_actor.lua tools/test_equipment_lazy_load.lua tools/test_actor_metadata_loading.lua tools/test_poison_property_loading.lua tools/test_restoration_receiver_lazy_load.lua tools/test_damage_reduction_scan.lua tools/test_damage_numbers_config_loading.lua --test tools/test_equipment_lazy_load.lua tools/test_actor_metadata_loading.lua tools/test_poison_property_loading.lua tools/test_restoration_receiver_lazy_load.lua tools/test_damage_reduction_scan.lua tools/test_damage_numbers_config_loading.lua
```

Add the affected equipment, poison/property, Restoration, protection and Health
number consumer suites when changing those paths; their scoped results and
native limitations are recorded in KNOWN_ISSUES. A cold-import model does not
establish first-use hitch size or native save/load correctness.

`pure_bonuses.get(actor, ...)` reads only optional requested result fields; omit
names for the complete mutable breakdown. Do not introduce stale actor/effect
caches to reduce allocations. Maintained orphan cleanup uses one current native
source enumeration, materializing instance IDs before deletion. Keep exact
spell/scroll/weapon ownership and retry handling. Focused checks:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/pure_bonuses.lua scripts/Requiem/movement.lua scripts/Requiem/ranged_handling.lua scripts/Requiem/combat_stamina.lua scripts/Requiem/attack_tempo.lua scripts/Requiem/maintained_self_buff.lua tools/test_pure_bonus_reads.lua tools/test_maintained_orphan_scan.lua --test tools/test_pure_bonus_reads.lua tools/test_physical_slow.lua tools/test_mobility_magic.lua tools/test_creature_behavior.lua tools/test_predator_attacks.lua tools/test_predator_evasion.lua tools/test_bonebiter_bow.lua tools/test_fixed_armor_scrolls.lua tools/test_maintained_self_buff.lua tools/test_maintained_orphan_scan.lua tools/test_illusion_scroll_invisibility.lua tools/test_potion_invisibility.lua tools/test_illusion_muffle_integration.lua tools/test_staff_self_spells.lua tools/test_staff_illusion.lua tools/test_shadow_bow.lua
```

For native comparison, use the same fresh profile/position, leave the player idle
and close the debug window. Engine `OPENMW_OSG_STATS_FILE` export with
`OPENMW_OSG_STATS_LIST=frame_rate;engine;update;rendering;event` records real frame
and Lua update durations; model `dt` and log-message gaps are not frame timings.
Keep the ordinary Lua profiler OFF for comparisons; memory instrumentation uses
an isolated temporary config and is a separate experiment. Current measurements,
limits and pre-existing broader fixture failures are in
[KNOWN_ISSUES](KNOWN_ISSUES.md#periodic-gameplay-freeze--2026-10-15).

Confirm the profile before the sampled reference-time window starts; menu frames
are not gameplay samples. Use equal-duration stationary windows and record the
cell, resolution, camera behavior and GC setting. Report tail duration/counts
and mean Lua cost, not only the single largest frame. The local 2026-10-16 tuning
uses supported `[Lua] gc steps per frame = 1000`; other installations keep their
own choice. GC0 does not disable all automatic collection; GC5000 was rejected
for higher sustained cost. No script-side collector or dependency patch exists.

### Outdoor combat frame times

Run the four-phase benchmark from the repository root in a graphical OpenMW
session with an exterior save. Use the same save and graphics settings for both
builds, and leave the keyboard and mouse idle during each run. The runner
loads a temporary copy of the save with the active mod list. Give each run a
new output directory outside the live OpenMW profile and user data.

```sh
python3 tools/benchmark_outdoor_combat.py --save "$EXTERIOR_SAVE" --output /tmp/requiem-combat-before
```

After warmup, the fixture samples eight seconds each of standing idle, repeated
one-handed swings without a shield, combat with three opponents, and swings
during that combat. The default `--opponents hounds` spawns three nix-hounds.
Use `--opponents guards` for two Imperial guards with Imperial broadswords and
a third with a steel spear. The fixture requests their weapons once before
combat. Every two seconds it logs the weapon each guard actually holds.
Both crowd phases must confirm all three expected right hands for a valid
comparison. See `guard_right_hands` and `guard_loadout_confirmed` in
`summary.json` if native AI changes a weapon. Both JSON reports record the
selected opponents. The runner checks for player animation Hit keys in both
swing phases and at least two enemies reporting a combat target in each crowd
phase. `summary.json` reports FPS, median, p95, p99 and maximum frame time,
and the count over the 60 FPS budget per phase. `run.json` records the inputs.

For an existing native trace, select the desired interval using OSG
`Reference time` in seconds. The start is inclusive and the end exclusive.
The analyzer writes JSON to stdout with frame and available engine timer
statistics. GPU time requires a GPU timer in the trace.

```sh
python3 tools/analyze_osg_frames.py /tmp/requiem-combat-before/osg-frames.txt --start "$START_S" --end "$END_S"
```

## Creature bases and native combat cadence

Numerical animal profiles live in `creatures.animalBalance`; the two hounds'
existing behavior/locomotion settings remain in `creatures.byRecordId`. Shared
native attack delay bases live in `combat.nativeAttackDelay`, all in central
balance config. Approved scope:115 exact official animal records/47 profiles
(87 ordinary sources plus28 special/quest sources),
two global attack-delay GMSTs and51 exact Daedra templates from
creatures.daedraBalance. Animals author native level/Health/Fatigue and fixed
damage in all three attack slots; their natural armor uses the existing Lua
common Armor/AP total. The shared animalProfile resolver owns blight rounding;
the Python builder does not duplicate its multipliers. The Daedra path still
authors native level/HP only, with native integer HP; exact fractional enhanced
HP belongs to the existing summon runtime. Rebuild main/RU/EN after tuning:

```sh
python3 tools/build_creature_balance.py
python3 tools/build_creature_balance.py --check
python3 tools/test_creature_balance.py
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/creature_balance_rules.lua --test tools/test_animal_balance_profiles.lua tools/test_animal_armor.lua tools/test_daedra_armor.lua tools/test_creature_behavior.lua tools/test_predator_attacks.lua tools/test_predator_tactics.lua tools/test_predator_evasion.lua tools/test_nix_hound_starter.lua tools/test_physical_slow.lua tools/test_visual_confirmation.lua --registrations
```

The generator resolves the local OpenMW load order (or explicit repeated
`--source PATH` arguments), excludes its own outputs and never writes source
content. It preserves source metadata/disease/scripts, all unrelated addon
records and master order, replaces only approved CREA/GMST records, updates
header counts and maintains explicit EN names. New animal overrides copy the
winning source; subsequent non-hound builds compose selected fields into the
existing owned record, as with Daedra. The existing hound source-copy transport
remains. This is not a generic creature-replacer merge in the inventory-only
Reqtificator. Exact source enrollment now includes the28 reviewed special living
records and excludes only10 corpse records. Preserve Good Beast's900 maximum,
native5HP/s and Health>800 quest check; all quest scripts/AI/abilities/services
remain unchanged. `--root PATH` targets a verification copy;
`--config PATH` selects another flattened configuration. Full restart and new
game/current-version saves are the development test baseline. Native parsing
and model checks do not establish movement/attack behavior in the game. Changing
an enabled flag does not revert baked native stats. Fresh actors are the
native-stat test baseline; do not add old-save migrations or Health refills.
[Design and future combat controller](DESIGN/NPC_AI.md).

## Melee handling and native weapon overrides

Numerical subtype targets and native family anchors live in
`combat.meleeHandling`. Exact enrollment is in `equipment_weapon_handling`;
extend that static map intentionally, never infer new TD/OAAB coverage from
names/models/materials. Native Speed and player phase durations use the shared
rating/family calibration; changing a diagnostic rating alone is insufficient.

```sh
python3 tools/build_melee_handling.py
python3 tools/build_melee_handling.py --check
python3 tools/test_melee_handling_records.py
python3 tools/build_staff_records.py --check
python3 tools/build_daedra_equipment.py --check
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/equipment_weapon_handling.lua scripts/Requiem/melee_handling_rules.lua scripts/Requiem/equipment_stats.lua scripts/Requiem/static_data.lua scripts/Requiem/attack_tempo.lua scripts/Requiem/bound_equipment.lua scripts/Requiem/bound_weapons_global.lua scripts/Requiem/enchanting_global.lua --test tools/test_melee_handling_metadata.lua tools/test_melee_handling_tempo.lua tools/test_melee_handling_enchanting.lua tools/test_static_equipment_data.lua tools/test_weapon_attack_speed.lua tools/test_physical_slow.lua tools/test_bound_weapon_item_metadata.lua tools/test_daedra_enchanting.lua
```

The builder supports `--root`, `--config`, repeated `--source` and
`--english-names`. It changes only Speed/Reach of existing exact WEAP records;
new overrides retain source fields, with explicit EN names where needed.
`--check` never writes. Run it after a native builder that intentionally replaces
whole source records; current staff/Bound and Daedra builders compose unchanged.
The focused Python suite checks sources, byte preservation, header/master/order,
scope, deletion/duplicate/float guards, English name coverage, CLI and idempotence.

`tools/melee_handling_english_names.json` contains235 exact original EN FNAMs,
matched by record ID against this [published original-name export](https://rrryutaro.hatenablog.com/entry/2020/07/23/125950).
All55 curated external names are already English; existing EN addon names stay.
The installed source ESMs are Russian and are never edited. Full restart is
required. Current generated-state save/load is supported; older generated record
conversion is not implemented. New generated weapons are the balance-test
baseline. [Native checklist](KNOWN_ISSUES.md#melee-subtype-handling--2026-10-18).

## Daedra level, HP and natural armor

Rebuild/verify native bases with build_creature_balance.py above. Its expanded
Python suite verifies all51 profiles and actual-addon preservation. Then use:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/creature_balance_rules.lua scripts/Requiem/conjuration_global.lua scripts/Requiem/conjuration_summon_ai.lua scripts/Requiem/combat.lua scripts/Requiem/attribute_effects.lua --test tools/test_daedra_summon_balance.lua tools/test_daedra_armor.lua tools/test_daedra_normal_weapons.lua tools/test_conjuration_global_save.lua tools/test_daedra_loadouts.lua tools/test_conjuration_scroll_runtime.lua tools/test_creature_resistance_cap.lua tools/test_actor_metadata_loading.lua
```

The summon stat model must reject GLOBAL stat writes, defer native setters,
and dispatch the actual queued BindOwner event to the actual creature-local
owner. A model that permits GLOBAL writes misses the confirmed native spawn
failure. Cover all34 versions, MP/Fatigue and undead bonuses, pending-bind save,
local failure cleanup and injured current-load without refill. Base Dremora
activation via Scourge is user-confirmed; other native checks remain separate.

Armor profiles use one common Armor/AP total; shield contributions depend on
actual equipped ordinary/cursed/registered-transformed identity. Generated
record descriptors are a small read-only projection of existing Conjuration
save state, not actor history. The ordinary exact native paths read no storage.
Current saves retain injuries and native stats without reapplying/refilling;
there are no old-save migrations. Use new actors/new games for revised bases.
Changing a runtime enabled flag does not undo already-authored native addon
records; restore/rebuild source records intentionally for a native rollback.
[First-contact timing, native tests and pending families](KNOWN_ISSUES.md#daedra-level-health-armor-and-normal-weapons--2026-10-17).

## Humanoid Daedra equipment

The numerical loadouts, exact source profiles and equipped-player curse live in
`creatures.humanoidEquipment`. The existing Conjuration GLOBAL/local owners
apply inventory/equipment once per actor, with bounded deferred equip retry;
no extra omwscripts registration or periodic world scan. Rebuild the ten owned
native identities after changing their source-copy definitions:

```sh
python3 tools/build_daedra_equipment.py
python3 tools/build_daedra_equipment.py --check
python3 tools/test_daedra_equipment_records.py
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/daedra_equipment_rules.lua scripts/Requiem/daedra_loadouts.lua scripts/Requiem/equipment_stats.lua scripts/Requiem/equipment_compatibility.lua scripts/Requiem/enchanting_global.lua scripts/Requiem/economy_barter_probe.lua scripts/Requiem/inventory_extender_integration.lua scripts/Requiem/conjuration_global.lua scripts/Requiem/conjuration_summon_ai.lua --test tools/test_daedra_equipment.lua tools/test_daedra_enchanting.lua tools/test_daedra_equipment_curse.lua tools/test_daedra_equipment_trade.lua tools/test_daedra_loadouts.lua tools/test_conjuration_global_save.lua tools/test_conjuration_scroll_runtime.lua
```

The builder only updates private WEAP/ARMO copies/header counts in the three
owned addons; it preserves all other bytes/order and never writes sources.
Its source selection uses the current OpenMW load order and ordinary Requiem
item overrides. Model/native-parser checks do not establish in-game equipment,
50HP/s curse/death or merchant UI behavior. Use current-version saves/new games;
transformed curse origins, partial curse ticks, processed world actors and
pending equip requests persist. [Gameplay checks and native barter limitation](KNOWN_ISSUES.md#cursed-daedra-equipment--2026-10-17).

When changing the shared locomotion helper or observer ownership, include
`tools/test_property_watch.lua` and the relevant Illusion control consumers.
Nix-Hound territory/flank/pack values use `creatures.predatorTactics`; the existing
observer and group relay load both new helpers without an omwscripts entry.

Rat/Forager response and fixed-run tuning use `creatures.smallAnimals`. The
existing observer hosts `small_animal_behavior`; it needs no registration.
Movement's single saved Speed adapter consumes the fixed neutral run benchmark
and audited native Run/Walk ratios, and ranged handling calibrates native attack
clip duration from current text keys. Actual bite intervals remain approximate.
The ordinary animal builder additionally authors only the13 exact sources'
Fight/Flee fields; it preserves all other source AI/script/disease/model bytes.
A native-bite profile can also opt into the existing territorial response:
ordinary Shalk combines `nativeAI=true` with `behavior='territorial'` and explicit
`nativeFight=0,nativeFlee=0`. The builder prefers these explicit AI values; other
native-bite sources keep source Fight/Flee. Check with
`test_small_animal_observer.lua`, `test_small_animal_behavior.lua`,
`test_small_animal_attacks.lua`, `test_animal_combat.lua` and
`test_creature_balance.py`. Keep native cadence/contact and encounter ownership
separate while sharing the same runner and current-save lifecycle.

After changing this response, speed or cadence:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/stealth_observer.lua scripts/Requiem/small_animal_behavior.lua scripts/Requiem/movement.lua scripts/Requiem/ranged_handling.lua --test tools/test_small_animal_behavior.lua tools/test_small_animal_observer.lua tools/test_small_animal_movement_tempo.lua tools/test_creature_behavior.lua tools/test_visual_confirmation.lua tools/test_physical_slow.lua tools/test_mobility_magic.lua tools/test_ranged_handling_tempo.lua tools/test_illusion_control_actor.lua tools/test_illusion_fear_target.lua --registrations
python3 tools/build_creature_balance.py --check
```

If native Fight/Flee tuning changes, rebuild with the existing creature builder
and run `python3 tools/test_creature_balance.py`. Tests/native record parsing do
not establish actual displacement, hit cadence, paths or current-save gameplay;
use the [native checklist](KNOWN_ISSUES.md#rats-and-kwama-foragers--native-validation-2026-10-27).

The reactive melee-windup side action uses `creatures.predatorTactics.evasion`.
It is a child of the same tactic/runner, with no registration. Its focused suite
uses public animation-pose fixtures, the real forward navigator and parent
attack handoff; native pose/appearance still needs a game test:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/predator_evasion.lua scripts/Requiem/predator_tactics.lua scripts/Requiem/predator_attacks.lua scripts/Requiem/property_watch_run.lua scripts/Requiem/balance_config.lua tools/test_predator_evasion.lua --test tools/test_predator_evasion.lua tools/test_predator_attacks.lua tools/test_predator_tactics.lua tools/test_property_watch.lua tools/test_creature_behavior.lua tools/test_physical_slow.lua tools/test_visual_confirmation.lua tools/test_illusion_control_actor.lua tools/test_illusion_fear_target.lua
```

The ordinary Nix-Hound controlled-attack trial uses
`creatures.predatorTactics.attacks`. Its executor is a module under the existing
tactic, and its victim contact adapter is hosted by the common Combat owner;
neither needs an omwscripts entry. The blighted native disease path is excluded.
After changing this executor/shared control lease or receipt save state:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/predator_tactics.lua scripts/Requiem/predator_attacks.lua scripts/Requiem/predator_attack_contact.lua scripts/Requiem/property_watch_run.lua scripts/Requiem/combat.lua tools/test_predator_attacks.lua tools/test_native_knockout.lua --test tools/test_predator_attacks.lua tools/test_predator_tactics.lua tools/test_property_watch.lua tools/test_creature_behavior.lua tools/test_physical_slow.lua tools/test_visual_confirmation.lua tools/test_illusion_control_actor.lua tools/test_illusion_fear_target.lua tools/test_native_knockout.lua tools/test_physical_avoidance_blur.lua tools/test_physical_avoidance_blind.lua tools/test_charge_mass.lua tools/test_elemental_hit_delivery.lua
```

Model checks cover the actual owners and packet/receipt route, not native
animation appearance/contact timing. Use the existing3000-unit ordinary fixture
after a full restart for [game checks](KNOWN_ISSUES.md#controlled-nix-hound-attacks--2026-10-15).

## Ingredient balance, native harvest and powder assets

Ingredient effects use `scripts/Requiem/alchemy_mvp_data.lua`; numeric ingredient
value overrides and harvest rates use `alchemyMvp.ingredientValueOverrides` and
`alchemyMvp.harvesting` in the central balance config. Native harvest inventory
is generated data, not a runtime activation roll. After an approved config change,
rebuild the narrow native patch from the source content order:

```sh
python3 tools/build_ingredient_harvest_patch.py
python3 tools/build_ingredient_harvest_patch.py --check
python3 tools/test_ingredient_harvest_patch.py
```

The default source order comes from the local OpenMW config. Use `--config PATH`
for another config or repeated `--source PATH` arguments in winning order for a
standalone source audit; `--root PATH` targets a verification copy. Source masters
are read-only and Requiem's own generated overrides are excluded as source input.
The builder reads balance through the existing LuaJIT runner, validates the exact
forty-one ordinary source containers and their expected ingredients before
writing, and changes only dedicated harvest records/header record counts and
ensures the required OAAB master is present, appended after existing masters.
Repeat runs are byte-stable. `--check` performs no writes and reports stale addon
outputs. Shared vanilla leveled lists and unrelated plugin records are preserved.
Base/RU retain winning source FNAM bytes. The EN addon replaces only target FNAM
with English family/shell metadata in the builder; preserve every other source
field and inventory rule. The CP1251 fixture checks all forty-one variants,
including Trama Shrub/Root and the three Kollop sizes, no duplicate IDs and
repeat-build stability. Numeric tuning remains solely in central config.

All three existing addons receive the complete patch, including the same OAAB
pearl list, so language overrides preserve the distribution. No separate harvest
addon is generated or packaged. OAAB Data and Tamriel Data are mandatory project
dependencies. The builder preserves existing master order and sizes and adds
`OAAB_Data.esm` only when absent. See
[installation](../README.md) and [native pending checks](KNOWN_ISSUES.md).

The pearl weighting is also checked against the primary
[OpenMW 0.51 leveled-list implementation](https://raw.githubusercontent.com/OpenMW/openmw/openmw-0.51.0/apps/openmw/mwmechanics/levelledlist.cpp).
It checks `chanceNone` first, retains every eligible entry as a candidate without
deduplicating equal IDs, then selects a uniform candidate index. Thus 65% empty
and seven equal level-1 entries (six ordinary pearls, one black pearl) give
35%×6/7=30% ordinary and 35%×1/7=5% black per container resolution. This is a
source-code audit supporting the generated distribution, not an actual gameplay
test; native harvesting and saved-container persistence remain pending.

Focused logical/LOAD/brewing regressions:

```sh
python3 tools/check_project.py --test tools/test_ingredient_rebalance.lua tools/test_alchemy_poison.lua tools/test_gem_powder_alchemy.lua tools/test_gem_powder_content.lua
```

Powder models/icons/textures use matching `gem_powder_<key>` names in Requiem
directories. Models are copies of licensed TD Flour geometry/material with only
the texture filename changed. Preserve the original masters/resources and ship
[the resource notice](../THIRD_PARTY_LICENSES/GemPowderVisuals.txt) with derived
assets; keep Tamriel_Data as a distribution dependency. Validate all seventeen
icon/texture pairs and NIF copies after asset completion:

```sh
python3 tools/test_gem_powder_visuals.py
```

This check needs Pillow and OpenMW `niftest` (on PATH or the normal macOS app
location). It checks PNG format/dimensions/transparency/shading, distinct variants,
model references, exact original geometry/material hash and native NIF parsing.
Native parsing does not establish actual OpenMW colour, placement or interaction.
Current task status belongs in the [handoff](CHAT_HANDOFF_INGREDIENT_REBALANCE.md),
not inferred from the presence of the validation command.

## Test package

```sh
python3 tools/package_test.py --name Requiem_PROPERTY_DEBUG_TEST.zip
```

This creates `dist/<name>` from the current working tree, including uncommitted runtime files. `tools/package_manifest.json` explicitly lists runtime directories, required root plugins, license directories and user-facing instructions. Hidden/cache files, developer tests, old reports, docs, Git metadata and prior ZIPs are excluded. The three existing plugin variants remain packaged; this does not change which plugins a user enables. Third-party files already shipped in the repository are copied as-is, never patched.

The builder checks all active script registrations, rejects missing inputs/duplicates/symlinks, uses stable ordering/timestamps, verifies ZIP integrity and compares every packaged file against the checkout. It prints SHA-256 and refuses to overwrite an existing archive. To inspect the current manifest without writing a ZIP:

```sh
python3 tools/package_test.py --list
```

Update the explicit manifest when a new top-level runtime directory or required root file is introduced. Do not use broad root globs or old Downloads archives to infer package contents. Numerical gameplay settings still belong in balance_config; this packaging manifest is only a developer file list.

Build a ZIP when the task asks for one, not automatically after every small edit. Keep the task's focused test instructions current before packaging. Archived reports are historical evidence and are not required for installation.

## Resource prices

All numerical ore/ingot prices belong to `crafting.resourceValues` in the central
balance config. `tools/build_resource_prices.py` resolves IDs/variants through
the shared registry and patches only main. It preserves all other target bytes,
source masters, localization files, existing master indices and CELL references.
Missing or conflicting sources/localization overrides fail for review.

```sh
python3 tools/build_resource_prices.py --native-tool /Applications/OpenMW.app/Contents/MacOS/esmtool
python3 tools/build_resource_prices.py --check
python3 tools/test_resource_prices.py
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua
```

Use `--root PATH` for a verification copy and `--config PATH` or repeated
`--source PATH` for its source order. `--check` writes no addon. This does not
rebuild ore placement or recipes. Base values differ from merchant quotes.
See [design](DESIGN/CRAFTING.md#resource-prices--2026-10-12) and
[handoff](CHAT_HANDOFF_RESOURCE_PRICES.md).

## Own mining coal record

`tools/build_mining_record.py` adds only the own scriptless coal CONT to the
three existing addons, references Tribunal's existing model, preserves every
unrelated native record and places no CELL references. Rebuild after changing
that record's metadata; source mods remain read-only.

```sh
python3 tools/build_mining_record.py --check
python3 tools/test_mining_record.py
python3 tools/check_project.py --syntax scripts/Requiem/mining_catalog.lua scripts/Requiem/mining_rules.lua scripts/Requiem/mining_player.lua scripts/Requiem/mining_global.lua scripts/Requiem/balance_config.lua --registrations --test tools/test_mining.lua tools/test_mining_player.lua tools/test_mining_impact.lua tools/test_detection.lua
```

Optional `--audit-config PATH` rechecks the stored explicit source veins/picks
and raw ingredients against that current OpenMW content order, excluding
SimplyMining/Requiem overrides. Native test instructions and permanent-depletion
rules are in [Mining](DESIGN/MINING.md) and [pending checks](KNOWN_ISSUES.md).

## Own casting animations — 2026-11-04

Current feedback policy (Nov6): existing normal/power readiness-message flags
are false. The common VFX owner emits selected-hand loops from actual
preparation through READY, with release-only body burst and same-ID channel
adoption. Preserve the native magic equip-start filter. Check with
`python3 tools/check_project.py --test tools/test_casting_vfx.lua tools/test_prepared_animation.lua tools/test_flight_animated_compat.lua tools/test_mage_armor_vfx.lua`.
The earlier particle-free preparation test scope below is historical; see the
[current contract](DESIGN/CASTING_ANIMATIONS.md#casting-readiness-feedback--2026-11-06).

`tools/build_casting_animation.py` authors five families with four hand choices
and four derived weapon-stance left variants for five FP/TP rigs (80 clips plus
three support poses), followed by80 cosmetic whole-arm hold loops per rig. Extract the original Morrowind `xbase_anim.kf`,
`xbase_animkna.kf`, `xbase_anim_female.kf`, `xbase_anim.1st.kf/nif` and `xbase_animkna.1st.kf/nif` into
one directory; all input hashes are checked. Idle axes/proportions and weapon
grip inform the authored arms. The builder also exports own palm frames and
compact native parent-reference curves into `casting_emitters.lua` and
`casting_parents_*.lua`; these let emission account for untouched body lanes.
Female TP supplies partial idle/walk overrides; beast FP supplies unarmed
overrides and a Head attachment instead of
the human Camera node. No OSSC assets or installed mod edits are involved.
The generated KFs/YAML already ship under
`Animations/`, which is included by the package manifest. No new registration.

```sh
PYTHONDONTWRITEBYTECODE=1 python3 tools/build_casting_animation.py /path/to/extracted/meshes --check
PYTHONDONTWRITEBYTECODE=1 python3 tools/test_casting_animation.py
PYTHONDONTWRITEBYTECODE=1 python3 tools/test_casting_stance.py /path/to/extracted/meshes
PYTHONDONTWRITEBYTECODE=1 python3 tools/test_casting_parent_references.py /path/to/extracted/meshes
python3 tools/check_project.py --test tools/test_casting_parent_pose.lua tools/test_casting_muzzle.lua tools/test_elemental_projectile_aim.lua tools/test_targeted_projectile_aim.lua tools/test_destruction_streams.lua tools/test_destruction_scroll_projectiles.lua tools/test_staff_emission_aim.lua tools/test_illusion_calm_projectile_delivery.lua
python3 tools/check_project.py --test tools/test_cast_finger_idle.lua tools/test_cast_hands.lua tools/test_casting_vfx.lua tools/test_prepared_animation.lua tools/test_staff_source_guard.lua tools/test_staff_healing.lua tools/test_staff_ward_animation.lua tools/test_actor_ward_local.lua tools/test_offhand_throw_timeline.lua tools/test_flight_animated_compat.lua
```

The Nov6 hold extension preserves all original80+3 clip keys/curves and base
emission frames. It appends80 `requiemcast_hold_*` loops, including rightweapon
arm drift with fixed local grip. The2.8s sine-squared cycle blends nearby valid
IK poses with bounded gain and forearm pronation, plus coordinated softer
fingers. Clavicles/inactive lanes stay fixed; wrist limits share the original
IK limiter. Validate flat seams, smooth adjacent keys, actual palm travel,
weapon grip and85-key empowered Self thumb clearance over1.5 units.
The independent stance test also checks1,000 held samples (FP<0.25 unit,
TP<1.5), in addition to the original1,200 main-gesture samples.

```sh
PYTHONDONTWRITEBYTECODE=1 python3 tools/test_casting_hold_emitters.py
```

This checks the actual generated, lazily decoded palm series against independent
KF FK for all rigs/holds. `--previous /path/to/pre-change/casting_emitters.lua`
also requires original base frames/metadata unchanged.85 frames per held hand
are packed as24-byte position/basis records and decoded only on actual use.
Muzzle uses the cosmetic clock for sockets only; gameplay clocks stay frozen.
The actual player/staff/actor Ward models enable the hold API; include them
and targeted/stream consumers after shared owner or muzzle edits. Keep the
lexical `_hold_` prefix, unmasked LowerBody priority tag and arm-only masks
together. See [design](DESIGN/CASTING_ANIMATIONS.md#held-finger-motion--2026-11-06).

For compact empowered Self preparation, asset validation measures actual digit
opening relative to the hand (over45 degrees for each non-thumb digit) plus
over2 units of wrist movement. Maintained empowered Ward instead validates
over6 units of total raise travel and a direct rest→working path:93 samples
per hand/style/rig, monotonic progress, lateral deviation under0.25 unit.
Other release gestures still require over6 units of READY→release wrist travel.
Existing grip, wrist swing/twist and continuity bounds remain.
Prepared empowered Self thumbs curl by0.10 and fold across the palm by0.24.
Validate early/READY bend22–40 degrees in FP and40–60 in TP's combined joint,
thumb placement inside the fingers, monotonic forward reach and an early palm
turn. FP's prepared thumb base allows under10 degrees of extra roll relative
to the neutral swing; release keeps its base/tip away from the wrist and its
phalange curl nonincreasing. This rejects the former wristward uncupping arc.
The trajectory regression samples185 points from start0 to terminal0.92
on both hands, release/channel styles and five rigs, against every other digit
(10,360 finger-pair samples). Joint-centre chains with a last-phalange-length
terminal extension must remain over1.5 units apart. Native
skin review is still required. Creature summoning aliases aimed; the retired
summon groups are absent. Four derived left weapon-stance variants bring the
current set to80 release/channel clips plus three supporting poses per rig.
The independent stance check compares actual KF palms under original native
parent/eye transforms at six phases, both styles, five families/four stances
and five rigs (1,200 samples). It requires FP position error below0.001 unit,
TP below1 unit and bounded orientation differences while retaining joint limits.
For native reference captures, select a real spell, enter Spell stance and drive
the shared preparation controller through its windup. Verify both arm owners and
the native torso group/clock; include the user's FOV and a grounded scene.

After a shared owner change, include the scroll/item, NPC, Ward/Mirror, self-buff
and targeted consumers documented by their focused models, not only the asset
test. The initial Nov4 migration passed70 scoped consumers and native `niftest` on all
five KFs. The preparation feedback correction extends this to72 consumers,
explicit right-hand bindings and particle-free preparation; the changed FP
resources pass native loading. Native basic/empowered Ward and Quick checks are scoped in
[KNOWN_ISSUES](KNOWN_ISSUES.md#own-casting-hand-selection--2026-11-04).

For hand-matched emission, regenerate reference modules with the same command;
they are included by the existing `scripts` package root, without registration.
Packed curves retain original float32 clocks, positions to1/4096 world unit and
normalized signed16 quaternion components. The independent reference test reads
the shipped base64/packed values and compares every native key/midpoint; the Lua
pose test separately checks stance/clock mixing, locomotion root accumulation
and female TP/beast FP overlay fallthrough. Model errors allow less than0.01 unit against
unpacked full FK, not exact bitwise equality. Native QA should compare a marker
at the shared aim origin with `animation.addVfx` on actual Hand bones (palm point
4 local units toward the fingers), including weapon-right and two-hand midpoint.
Sample FP/TP, race scale, pitch and motion; static markers alone do not test
projectile collision, payment, Ward or every procedural skeleton controller.

Healing/Hasedoki and the registered self-casting weapons retain their shared
preparation/READY/release/payment owner; their `boundWeapon` profile now resolves
to the own aimed family with the common equipment-selected hand. No separate
staff animation copy or third-party modification. Disable OSSC script/data and
fully restart for the own set. SFP and the existing Flight adapter remain.

## Elemental arrows, bolts and thrown weapons

Central `enchantingMvp.projectileEnchantments` imports the explicit56-source
`projectile_enchantments.lua` catalog (25 arrows/12 bolts/19 thrown). Fixed
Fire/Frost/Shock10/15/20/25/35 uses native Strike/Touch/area0/1s at0/0, not the
owned melee selector/payload transport. Native Ammo/Thrown ignores charge pools;
exact-shot ammo preserves its ENCH while bow/coating run separately. Native
Enchant skill-use rules remain. Current in-flight save behavior uses existing
owners; the C++ boundary is modeled, not executed by these tests.

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/projectile_enchantments.lua scripts/Requiem/content.lua scripts/Requiem/bow_enchantments_global.lua --test tools/test_projectile_enchantments_content.lua tools/test_projectile_enchantment_delivery.lua tools/test_staff_tooltips.lua tools/test_staff_shared_enrichment.lua tools/test_elemental_melee_content.lua tools/test_owned_melee_payload_content.lua tools/test_reviewed_unique_weapons.lua
python3 tools/build_staff_records.py --check
python3 tools/test_staff_records.py
python3 tools/test_original_melee_contact_records.py
```

Builder authentication adds `family='projectile'` with exact official winner/
WEAP type11/12/13/Strike ENDT/effect bytes and authored EN names. All56 source
WEAP are newly appended overrides:586 total per addon, with every former530
WEAP/other record unchanged and only header count+56. Existing native parser now
includes all56 coverage and twelve fixture families. Total370 assignments/205
descriptors (147 melee +2 casting staff +56 projectiles). Source prices, physical
fields, flags/scripts/loot and33 shared old ENCH stay. No TD/OAAB/new dependency,
registration, native Reflect or previous-version generated-record migration.
Existing temporary grant supplies20 each without new issuance checks.

Check in game after full restart with fresh carriers: native effects/VFX/MR/
absorption/Enchant XP, bow+ammo+coating, crossbow/thrown, recovery/current load and
Ward/Mirror bypass. Native ammo precedes Lua physical Avoidance; no post-Avoidance
guarantee is asserted. Individual rare-ammo learning classification is outside
this balance pass; existing generic source policy stays, creation remains blocked.
[Contract](DESIGN/ITEMS.md#elemental-projectile-enchantments--2026-10-18).

## Unified melee contact and on-hit enchantment checks

The2026-10-18 transport now uses existing Attack Tempo/Charge contact/Combat and
bow-melee payment owners. Models explicitly represent native queued magic and
the two-positive-update physical barrier; they do not establish live OpenMW
scheduling or Soultrap gem capture. No new script registration or external patch.

```sh
python3 tools/check_project.py --test tools/test_owned_melee_contact.lua tools/test_owned_melee_enchant_transaction.lua tools/test_goldbrand.lua tools/test_mehrunes_razor.lua tools/test_scourge.lua tools/test_molag_bal.lua tools/test_staff_source_guard.lua tools/test_staff_tooltips.lua tools/test_bow_enchantments.lua
python3 tools/check_project.py --test tools/test_owned_melee_native_gate.lua tools/test_owned_melee_payload_content.lua tools/test_native_enchantment_values.lua tools/test_owned_melee_shield_retaliation.lua
python3 tools/build_staff_records.py --check
python3 tools/build_daedra_equipment.py --check
python3 tools/build_melee_handling.py --check
python3 tools/test_original_melee_contact_records.py
python3 tools/test_staff_records.py
python3 tools/test_melee_handling_records.py
```

The initial231 static original melee strike sources were isolated through private
ENCH. The67-entry manifest remains authenticated against the three official
masters. The eight ten-weapon reviews override59 of those profiles and add22
source identities: effective melee families are8 original museum copies and81
reviewed (80 distinct weapons; King's Oath has two forms). Two separately
authenticated Bloodmoon casting staves extend the existing staff registry;
the56 reviewed native projectile sources extend the same builder to370
assignments and586 total WEAP per addon. Current-version pending payment/effects and native
queued magic must survive load without duplicate debit/effects. Full restart and
fresh generated test weapons are required; no old-save conversion.

For the eighty reviewed melee weapons, run the scoped LOAD/contact/AP/weight, passive
lifecycle and tooltip models; numeric balance is
`enchantingMvp.reviewedUniqueMelee`. Bipolar reuses the actual asynchronous
Fear/Courage owner; Hunter's Spear reuses actual Impact/Combat/native knockout.

```sh
python3 tools/check_project.py --test tools/test_reviewed_unique_weapons.lua tools/test_owned_melee_payload_content.lua tools/test_chrysamere_passive.lua tools/test_chrysamere_ward.lua tools/test_staff_tooltips.lua
python3 tools/check_project.py --test tools/test_bipolar_weapon_control.lua tools/test_owned_melee_enchant_transaction.lua tools/test_illusion_courage_touch.lua tools/test_illusion_fear_touch.lua tools/test_illusion_control_actor.lua tools/test_illusion_control_integration.lua
python3 tools/check_project.py --test tools/test_hunterspear_impact.lua tools/test_volendrung_impact.lua tools/test_volendrung_combat.lua
python3 tools/check_project.py --test tools/test_fork_equipped_silence.lua tools/test_fork_constant_silence.lua tools/test_keening_constant_resources.lua tools/test_illusion_silence_casting.lua tools/test_illusion_silence_providers.lua
python3 tools/check_project.py --test tools/test_quest_weapon_identity.lua tools/test_quest_weapon_native_hit.lua tools/test_solvistapp_quest_contact.lua
python3 tools/check_project.py --test tools/test_suldreni_weapon_control.lua tools/test_faction_weapon_learning.lua tools/test_bipolar_weapon_control.lua tools/test_illusion_frenzy_target.lua tools/test_owned_melee_enchant_transaction.lua
python3 tools/check_project.py --test tools/test_physical_staff_enchanting.lua tools/test_final_casting_staves.lua tools/test_staff_enchanting.lua tools/test_staff_enchanting_ui.lua tools/test_staff_roster.lua tools/test_staff_shared_enrichment.lua tools/test_staff_source_guard.lua
```

Forty original autocalc ENCH materialize the original Strike pool at LOAD with
autocalc disabled; this prevents native Use-capacity HUD/recharge clamping.
`native_enchantment_values` is the shared pure source formula; exact private IDs
retain fractional runtime quotes despite integer native ENDT fields. The payload
model compares all real source rows and independent effective cost/pool arithmetic.

Held generic ENCH effects must be empty to keep native AI manual-use rating zero.
The paired private payload retains real rows; the shared logical source serves
learning/UI/recharge. Native activeSpells receives a lazily generated saved WEAP
carrier RECORD and the real source item, never a new inventory object.
Shield outgoing/processed/ACK save phases use the existing actor owner.
Bipolar is the reviewed mental exception: both native selector/payload are empty;
its one paid receipt dispatches the existing victim-local Fear/Courage sequence
without a generic carrier. Hunter's Spear is a physical-only empty constant
selector, with neither contact payment nor a native payload. Cumulative reviewed
counts:69 ordinary paid native contacts,2 paid mental contacts,9 constants,1 physical.
Suldreni's Frenzy30/5s reuses the mental receipt/owner with empty native rows.
Adamantium Shortsword/Her Scimitar, ordinary Winterwound/Tracker, four berserker
and three silver sources are the eleven explicit learnable profiles; the other70
remain protected. Winterwound
teaches only Frost, not its slow. Their actual menu/GLOBAL learning
and ordinary creation/recharge/current-save model must use the existing policy.
Severio Fire25 and Clanbringer Frost30 are contact-only; Soscean AP20 uses ordinary
one-handed Thrust. The sixth batch changes exactly ten native ENAM links, keeping
all other production bytes/header/order and530 WEAP unchanged.
The seventh batch adds ten paid profiles and changes exactly ten more ENAM links.
Flawed Jinksword has no victim/wearer Paralysis, Barenziah's dagger is contact-only,
Tracker sword uses1000/10, and Ancient Silver Dagger keeps its native ghost
activation script/identity without a new quest adapter. Its source-script and
identity models do not confirm native pickup gameplay. Stale autocalc fixture
examples now use still-unreviewed original sources; never accept obsolete private
ENCH as a production fallback for an already reviewed source.
The final ten contact sources add Fire25/35, three Soultrap15/resource compounds
and Silver Fatigue35/30/30. The physical silver staff uses exact authenticated
melee-source classification for weapon learning; dedicated casting staves,
record-only/blank staff checks and eight crafting bases keep their former route.
Flesh Channel/Lucky Break append staff profile indices58/59, using actual
Bonewalker60s and Heal Self II40 through existing input/payment/effect owners.
Their central source facts add two `family='staff'` descriptors to the existing
exact-byte/source-winner native validation. Final-melee totals were314 assignments
and149 descriptors (147 melee +2 casting staff), with twelve ENAM-only changes.
The later56 projectile additions bring current totals to370/205/586 WEAP,
preserving those earlier records. Only eight museum copies retain original
transport balance.
Final official-source audit leaves only already-handled Magnus/Hasedoki outside
the native assignment map after Bound-helper/museum exclusions.
Both King's Oath records have equal contact effects. Fourth-batch CE includes
Symmachus Speed15/native MR10 (no extra equipped ledger), Fury Speed10 and
Hunter's battleaxe AP25 through ordinary Chop. Existing generic LOAD/UI/defense
consumers need no new runtime branch; native source scripts are preserved.
Fifth-batch Fork adds an owned binary native Silence offset in the existing
equipped ledger because native CE alone is resistible; current saves and foreign
sources are covered. Its casting regression exercises one-frame status removal
with held Quick/Use. Solvistapp has one exact target exclusion before payment to
preserve native Valbrandr health/HitOnMe scripting; the physical contact remains.
Native quest completion still needs game testing. Three newly copied native
Sunder/Keening/Fork overrides retain bespoke Speed/Reach and are outside existing
handling targets; assert WPDT/SCRI/source preservation rather than enrolling them.

## Original staff and artifact enchantment records

The installed LOAD API cannot override WEAP. `staffTest.roster`,
`staffTest.chrysamere`, `staffTest.boundWeaponItems`, `staffTest.waterSpear`,
`enchantingMvp.bowOnStrike.auriel` / `.bonebiter`, reviewed
`enchantingMvp.weaponOnStrike` / `.reviewedUniqueMelee` profiles and
`combat.rangedHandling.sanguineBow` supply the approved assignments.
`python3 tools/build_staff_records.py` assigns dedicated ENCH IDs to the
32 converted staffs, Auriel/Bonebiter/Sanguine bows, five reviewed on-hit artifacts,
Chrysamere and12 original Demon/Devil/Fiend melee records in all three Requiem
addons, plus111 reviewed simple elemental,52 standard strike and6 constant melee records, and
Water Spear (223 prior assignments), plus8 remaining museum contact conversions,
81 reviewed sources/80 distinct melee weapons and2 reviewed Bloodmoon casting
staves, plus56 authenticated elemental projectile sources (370 exact assignments).
The three existing binding bows already have
their own native ENCH links and are not additional assignments here.
Sanguine additionally copies only MODL/ITEX from the central
Steel Longbow template; WPDT and other gameplay fields stay intact. A new EN
override also receives its English FNAM. Use `--source PATH` for a
different Morrowind.esm location and `--check` for a read-only freshness check.
The builder replaces existing records in place, appends missing targets and
preserves all unrelated bytes/order. Duplicate approved WEAP records are errors.
`python3 tools/test_staff_records.py` checks native links/headers and preservation.
Skull Crusher is the explicit WPDT exception: the same central weight1.0 is
written to its first float and consumed by the logical unique override; the
remaining28 WPDT bytes stay intact. Reviewed source facts authenticate exact
official winners and never replace the old67-entry provenance manifest.
Focused gameplay models are `test_staff_roster.lua`, `test_staff_self_spells.lua`,
`test_staff_illusion.lua`, `test_staff_soultrap.lua` and the extended
`test_staff_stream_provider.lua`; these do not test temporary inventory grants.

Auriel impact coverage: `python3 tools/check_project.py --test tools/test_auriel_bow.lua tools/test_bow_enchantments.lua tools/test_restoration_sun.lua tools/test_destruction_adept.lua`. These models do not verify native visuals or temporary grants.

Sanguine passive draw coverage: `python3 tools/check_project.py --test tools/test_sanguine_bow_handling.lua tools/test_pure_bonus_reads.lua tools/test_physical_slow.lua tools/test_actor_metadata_loading.lua tools/test_bonebiter_bow.lua`. The full stamina callback model compares the same weight4 item with the bonus on/off, covers boundary-crossing frames and native-shaped ConstantEffect aggregation; real engine lifetime/poses remain manual checks.

Reviewed seven-bow economy and NPC recharge coverage:
`python3 tools/check_project.py --test tools/test_reworked_bow_balance.lua tools/test_recharge_service_pricing.lua tools/test_staff_tooltips.lua tools/test_bow_shot_charge.lua tools/test_auriel_bow.lua tools/test_bow_enchantments.lua tools/test_demon_bow_casting.lua tools/test_staff_roster.lua tools/test_shadow_bow.lua tools/test_bonebiter_bow.lua`.
These exercise actual value/origin consumers, LOAD, authoritative payment,
tooltip previews and item+soul transaction plans. Native merchant/service UI,
per-arrow charge and binding/channel refund timing still require gameplay.

Goldbrand/Eltonbrand's shared owned melee contact/defense/input/UI models:
`python3 tools/check_project.py --test tools/test_goldbrand.lua tools/test_goldbrand_defenses.lua tools/test_staff_source_guard.lua tools/test_staff_tooltips.lua tools/test_elemental_stream_visual.lua`.
Their exact WEAP/ENAM assignments are included in the existing `build_staff_records.py`
and `test_staff_records.py` checks above. Lua models and native record parsing
do not establish live combat, input or tooltip confirmation.

Razor and weapon-contact Ward/Mirror regression coverage (shared owners; native
combat remains manual):
`python3 tools/check_project.py --test tools/test_mehrunes_razor.lua tools/test_mehrunes_razor_defenses.lua tools/test_goldbrand_defenses.lua tools/test_bow_enchantments.lua tools/test_auriel_bow.lua tools/test_bonebiter_bow.lua tools/test_wards.lua tools/test_staff_source_guard.lua tools/test_staff_tooltips.lua tools/test_elemental_stream_visual.lua`.
Razor's native WEAP link uses the same staff-record builder/checks as the other
reviewed melee artifacts. No new script registration or legacy migration.

Molag Bal owned three-effect contact/charge isolation and mixed tooltip coverage:
`python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/bow_enchantments.lua scripts/Requiem/content.lua scripts/Requiem/staff_test_tooltips.lua tools/test_molag_bal.lua --test tools/test_molag_bal.lua tools/test_staff_source_guard.lua tools/test_staff_tooltips.lua tools/test_goldbrand.lua tools/test_mehrunes_razor.lua tools/test_bow_enchantments.lua tools/test_staff_soultrap.lua`.
The existing native builder/check includes the mace. Native soul capture, resource
application and skill-adjusted charge remain manual tests; no extra registration.

Scourge hybrid contact/activation and Banish balance coverage:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/content.lua scripts/Requiem/conjuration_daedra_control.lua scripts/Requiem/conjuration_global.lua scripts/Requiem/bow_enchantments.lua scripts/Requiem/bow_enchantments_actor.lua scripts/Requiem/bow_enchantments_global.lua scripts/Requiem/elemental_stream_actor.lua scripts/Requiem/staff_profiles.lua scripts/Requiem/staff_charge.lua scripts/Requiem/staff_test_player.lua scripts/Requiem/staff_test_global.lua scripts/Requiem/staff_test_tooltips.lua --test tools/test_banish_balance.lua tools/test_banish_world.lua tools/test_scourge.lua tools/test_scourge_activation.lua tools/test_targeted_projectile_defenses.lua tools/test_staff_source_guard.lua tools/test_staff_charge.lua tools/test_staff_payment.lua tools/test_staff_roster.lua tools/test_staff_tooltips.lua tools/test_mehrunes_razor_defenses.lua tools/test_molag_bal.lua tools/test_bow_shot_charge.lua tools/test_demon_bow_casting.lua
python3 tools/build_staff_records.py --check
python3 tools/test_staff_records.py
```

The Scourge models exercise both actual LOAD callback orders, canonical Daedra
contact/payment/damage, actual item input through CastingController/Conjuration,
variant perks, registered transformed identities, additive cancellation refunds
and current-save receipts. Staff LOAD exclusively authors its CastOnUse ENCH;
contact quotes the separate explicit cost. Native WEAP parsing verifies source
preservation, including other addon records. These checks do not establish
OpenMW melee, summon visuals, kill attribution or inventory UI behavior.
[Pending gameplay checks](KNOWN_ISSUES.md#scourge-contact-and-activation--2026-10-17).

For Banish-only changes, use `test_banish_balance.lua`, `test_banish_world.lua`,
`test_targeted_projectile_defenses.lua` and the affected GLOBAL save/summon models.
The world model runs actual canonical tag/victim/GLOBAL/equipment consumers:
ordinary/named/runtime-tagged/external summons<=20 disappear; higher levels take
200 damage; managed status cleanup and legacy weapon-only scope remain intact.
It also checks the GLOBAL current-level/central-cap guard and Command cleanup.
These checks do not establish native cell reset, quest death or external owner UI.

Chrysamere equipped passive, held Ward/healing and shared consumers:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/staff_profiles.lua scripts/Requiem/staff_test_player.lua scripts/Requiem/staff_test_global.lua scripts/Requiem/staff_test_content.lua scripts/Requiem/attribute_effects.lua scripts/Requiem/ward_profiles.lua scripts/Requiem/reflect_channel_player.lua scripts/Requiem/reflect_channel_global.lua --test tools/test_chrysamere_passive.lua tools/test_chrysamere_ward.lua tools/test_staff_tooltips.lua tools/test_staff_roster.lua tools/test_staff_shared_enrichment.lua tools/test_staff_source_guard.lua tools/test_staff_charge.lua tools/test_staff_payment.lua tools/test_wards.lua tools/test_staff_ward.lua tools/test_reflection_policy.lua tools/test_targeted_projectile_defenses.lua tools/test_scourge_activation.lua
python3 tools/build_staff_records.py --check
python3 tools/test_staff_records.py
```

The new actual-owner models must enforce native context/paid source credit,
flat healing/caps, actual held input/GLOBAL payment, one WP pool, projectile
return/break, release/source-loss/empty/menu stops and current-save cancellation.
Keep Shadow Bow/Hasedoki channel consumers in the scoped regression set when
changing shared staff input or credit behavior. No timed power marker is authored.
Keep existing addon records/order plus shared original ENCH/museum script intact.
Model/native-parser checks do not establish gameplay; use the
[native checklist](KNOWN_ISSUES.md#chrysamere--2026-10-17).

Original Demon/Devil/Fiend weapon family (Morrowind only; no TD/OAAB):

For price/reserve changes also run
`python3 tools/check_project.py --test tools/test_bound_weapon_item_economy.lua tools/test_reworked_bow_balance.lua tools/test_recharge_service_pricing.lua`.
The economy model uses actual price/LOAD/payment/recharge consumers and registered
source origins; native merchant/service UI remains a manual check.

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/staff_profiles.lua scripts/Requiem/staff_test_content.lua scripts/Requiem/bound_weapons.lua scripts/Requiem/bound_weapons_global.lua scripts/Requiem/bound_equipment.lua scripts/Requiem/equipment_stats.lua --test tools/test_bound_weapon_items.lua tools/test_bound_weapon_item_records.lua tools/test_bound_weapon_item_metadata.lua tools/test_demon_bow_casting.lua tools/test_demon_bow_swap.lua tools/test_bound_weapon_equip.lua tools/test_staff_roster.lua tools/test_staff_shared_enrichment.lua tools/test_staff_tooltips.lua tools/test_staff_source_guard.lua tools/test_staff_charge.lua tools/test_staff_payment.lua tools/test_weapon_self_casting.lua tools/test_staff_self_spells.lua tools/test_staff_enchanting.lua tools/test_reworked_bow_balance.lua
python3 tools/build_staff_records.py --check
python3 tools/test_staff_records.py
```

The family harness reuses actual preparation/payment/release/bound owners for
all15 sources, including exact and registered poison/temper originals, fixed60s,
refund/current-save receipt boundaries and conditional equipment restoration.
Item-only Tanto/Katana variants use original Daedric templates and explicit
blade metadata through actual generated-record/equipment/combat consumers;
ordinary learned Dagger/Longsword spells are unchanged. Native parsing protects
all prior addon bytes/order, source quest/trap flags/scripts, shared ENCH/amulet
and excluded weapons. These checks do not establish native animation/equipment,
trap/quest or UI behavior. Use the [pending checklist](KNOWN_ISSUES.md#original-demondevilfiend-weapons--2026-10-17).
The older starter-only `test_staff_test.lua` and extracted-fragment
`test_staff_stream_provider.lua` failures are already recorded in KNOWN_ISSUES;
do not count them as passing family tests or add temporary-grant machinery.

Final twelve ordinary melee sources and transferable constant Attack Speed:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/content.lua scripts/Requiem/enchanting_item_overrides.lua scripts/Requiem/enchantment_catalog.lua scripts/Requiem/enchanting_rules.lua scripts/Requiem/enchanting_player.lua tools/test_weapon_attack_speed.lua tools/test_attack_speed_enchanting.lua --test tools/test_weapon_attack_speed.lua tools/test_attack_speed_enchanting.lua tools/test_standard_melee_enchantments.lua tools/test_resource_weapon_enchantments.lua tools/test_elemental_melee_content.lua tools/test_elemental_melee_disenchant.lua tools/test_weapon_paralysis_policy.lua tools/test_staff_enchanting.lua tools/test_staff_enchanting_ui.lua tools/test_daedra_enchanting.lua tools/test_recharge_service_pricing.lua tools/test_pure_bonus_reads.lua tools/test_physical_slow.lua tools/test_water_spear.lua tools/test_bonebiter_bow.lua tools/test_reworked_bow_balance.lua tools/test_auriel_bow.lua tools/test_molag_bal.lua tools/test_staff_source_guard.lua tools/test_scourge.lua
python3 tools/test_staff_records.py
python3 tools/build_staff_records.py --check
python3 tools/test_enchanted_equipment_dump.py
```

These checks cover52 strike and6 constant source profiles, native source skill
IDs, source/payload authentication, actual UI/GLOBAL creation/knowledge/current
save and native record preservation. Equipment effect lifetime and rendered
attack animation remain [native checks](KNOWN_ISSUES.md#final-twelve-ordinary-melee-sources-and-attack-speed--2026-10-17).

Six remaining ordinary damaging manual-use sources use the same scoped standard
melee tests/native builder below. The model validates46 exact profiles, including
all6 original CastOnUse payloads, private native Touch strikes and actual
PLAYER/GLOBAL learning/creation/recharge. Source records use `viper_enu`,
`poisonbloom_en` and `wound_enu`, retaining the existing shared originals.

Turn Undead blades and held Water Spear:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/staff_profiles.lua scripts/Requiem/detect_channel_player.lua scripts/Requiem/enchanting_item_overrides.lua tools/test_water_spear.lua tools/test_standard_melee_enchantments.lua --test tools/test_water_spear.lua tools/test_standard_melee_enchantments.lua tools/test_channel_scroll_provider.lua tools/test_staff_payment.lua tools/test_staff_charge.lua tools/test_staff_roster.lua tools/test_staff_shared_enrichment.lua tools/test_staff_tooltips.lua tools/test_shadow_bow.lua tools/test_chrysamere_ward.lua tools/test_staff_source_guard.lua tools/test_resource_weapon_enchantments.lua tools/test_weapon_supernatural_effects.lua
python3 tools/test_staff_records.py
python3 tools/build_staff_records.py --check
```

These are mocked native APIs/source parsing, not a native oxygen, animation or
UI playtest. Check the [pending item checklist](KNOWN_ISSUES.md#two-turn-undead-blades-and-held-water-spear--2026-10-17).

Approved35 victim-only contact replacements and native supernatural receipts:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/content.lua scripts/Requiem/combat.lua scripts/Requiem/weapon_supernatural_effects.lua tools/test_standard_melee_enchantments.lua tools/test_weapon_supernatural_effects.lua tools/test_bound_weapon_item_metadata.lua --test tools/test_standard_melee_enchantments.lua tools/test_weapon_supernatural_effects.lua tools/test_bound_weapon_item_metadata.lua tools/test_banish_world.lua tools/test_bow_enchantments.lua tools/test_elemental_melee_content.lua tools/test_elemental_melee_disenchant.lua tools/test_resource_weapon_enchantments.lua tools/test_weapon_paralysis_policy.lua tools/test_molag_bal.lua tools/test_bonebiter_bow.lua tools/test_staff_tooltips.lua tools/test_reworked_bow_balance.lua tools/test_staff_enchanting.lua tools/test_volendrung_combat.lua tools/test_native_knockout.lua tools/test_impact_reaction_state.lua tools/test_physical_avoidance_blind.lua tools/test_physical_avoidance_blur.lua tools/test_banish_balance.lua tools/test_bound_weapon_equip.lua
python3 tools/test_staff_records.py
python3 tools/build_staff_records.py --check
python3 tools/test_enchanted_equipment_dump.py
```

Standard melee source conversions and protected original Soul Trap sources:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/content.lua scripts/Requiem/enchanting_item_overrides.lua scripts/Requiem/enchanting_rules.lua tools/test_standard_melee_enchantments.lua --test tools/test_standard_melee_enchantments.lua tools/test_elemental_melee_content.lua tools/test_elemental_melee_disenchant.lua tools/test_resource_weapon_enchantments.lua tools/test_weapon_paralysis_policy.lua tools/test_molag_bal.lua tools/test_bonebiter_bow.lua tools/test_staff_tooltips.lua tools/test_reworked_bow_balance.lua tools/test_staff_enchanting.lua
python3 tools/test_staff_records.py
python3 tools/build_staff_records.py --check
python3 tools/test_enchanted_equipment_dump.py
```

Four resource weapon archetypes (ordinary learning/creation/NPC-service,
weapon-only applicability and protected sources):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/enchantment_catalog.lua scripts/Requiem/enchanting_item_overrides.lua tools/test_resource_weapon_enchantments.lua --test tools/test_resource_weapon_enchantments.lua tools/test_weapon_paralysis_policy.lua tools/test_elemental_melee_disenchant.lua tools/test_staff_enchanting_ui.lua tools/test_molag_bal.lua
```

Transferable weapon paralysis exclusion (does not remove the native poison
actuator or rewrite old source weapons):

```sh
python3 tools/check_project.py --syntax scripts/Requiem/enchantment_catalog.lua tools/test_weapon_paralysis_policy.lua --test tools/test_weapon_paralysis_policy.lua tools/test_alchemy_poison.lua tools/test_elemental_melee_disenchant.lua
```

Simple elemental melee conversion and shared disenchant authority:

```sh
python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/content.lua scripts/Requiem/enchanting_item_overrides.lua scripts/Requiem/enchanting_rules.lua scripts/Requiem/enchanting_player.lua scripts/Requiem/enchanting_global.lua --test tools/test_elemental_melee_content.lua tools/test_elemental_melee_disenchant.lua tools/test_staff_enchanting.lua tools/test_staff_enchanting_ui.lua tools/test_daedra_enchanting.lua tools/test_recharge_service_pricing.lua tools/test_staff_roster.lua tools/test_staff_tooltips.lua tools/test_molag_bal.lua tools/test_scourge.lua tools/test_auriel_bow.lua tools/test_bonebiter_bow.lua
python3 tools/build_staff_records.py --check
python3 tools/test_staff_records.py
```

The source validator independently enumerates111 pure-elemental melee WEAP from
Morrowind.esm, including12 original CastOnUse sources, and rejects mismatched
ENCH/type/effect/mixed/deleted sources. Only explicit private links enter all
three addons; source/shared/ranged and existing records/order are preserved.
Manual reviews are in `tools/morrowind_enchanted_item_reviews.json`;105 approved
rows must use REVIEWED and boolean false artifact/questItem/specialUnique, while
six protected rows remain denied. The other725 rows and collected source/runtime
snapshots remain unchanged. Do not regenerate old runtime evidence as a new
gameplay test. New models exercise actual PLAYER menu/GLOBAL source revalidation,
registered origin guards, archetype learning/current-save, existing creation and
recharge. Native contact/resistance/cost/VFX, manual-use conversion and inherited
Avoidance/perk-refund limits still need the
[game checklist](KNOWN_ISSUES.md#simple-elemental-melee-enchantments--2026-10-17).

Deterministic physical control and Volendrung (no native addon build):
`python3 tools/check_project.py --syntax scripts/Requiem/balance_config.lua scripts/Requiem/impact_model.lua scripts/Requiem/impact_reaction_state.lua scripts/Requiem/combat.lua scripts/Requiem/armor_bull_rush.lua scripts/Requiem/block_shield_charge.lua scripts/Requiem/perk_framework_integration.lua scripts/Requiem/staff_test_tooltips.lua scripts/Requiem/stats_window_integration.lua scripts/Requiem/stealth_player.lua scripts/Requiem/stealth_skill_test_starter_player.lua --test tools/test_volendrung_impact.lua tools/test_impact_reaction_state.lua tools/test_volendrung_combat.lua tools/test_charge_mass.lua tools/test_charge_controls.lua tools/test_native_knockout.lua tools/test_staff_tooltips.lua tools/test_physical_impact_ui.lua tools/test_elemental_stagger.lua tools/test_predator_attacks.lua tools/test_physical_avoidance_blur.lua tools/test_physical_avoidance_blind.lua tools/test_illusion_sleep_pose.lua tools/test_illusion_sleep_target.lua`.
These cover force/source gates, shared reaction-end immunity, actual current save/
pause and resource owners, charge contacts and UI consumers. Native animation/
recovery and practical balance remain manual checks; no legacy migration.

For the canonical melee-family producer/consumer regression, add
`tools/test_impact_weapon_classification.lua` to the physical-control checks.
It must exercise actual normalizer output and native TYPE lookup without
manually injecting weaponSubtype; hand-authored normalized metadata alone did
not catch the live unknown-family bug. Corrected gameplay remains a separate
restart/nonlethal hit check.

Targeted projectile Ward/Mirror and Fireball-reference aim:
`python3 tools/check_project.py --syntax scripts/Requiem/targeted_spells_player.lua scripts/Requiem/targeted_spells_global.lua scripts/Requiem/projectile_delivery.lua scripts/Requiem/reflect_channel_global.lua scripts/Requiem/mobility_spells.lua scripts/Requiem/spell_cast_profiles.lua --test tools/test_targeted_projectile_aim.lua tools/test_targeted_projectile_defenses.lua tools/test_projectile_delivery.lua tools/test_wards.lua tools/test_illusion_calm_target.lua tools/test_illusion_calm_projectile_delivery.lua tools/test_release_scroll_executors.lua tools/test_mobility_magic.lua tools/test_knock.lua tools/test_elemental_projectile_aim.lua tools/test_destruction_streams.lua tools/test_destruction_adept.lua tools/test_destruction_expert_bolts.lua tools/test_restoration_sun.lua tools/test_staff_soultrap.lua tools/test_destruction_scroll_projectiles.lua tools/test_illusion_calm_mass_delivery.lua tools/test_illusion_fear_mass_delivery.lua tools/test_illusion_frenzy_mass_delivery.lua tools/test_illusion_sleep_mass_delivery.lua tools/test_reflection_policy.lua tools/test_conjuration_global_save.lua tools/test_restoration_cure.lua`.
The aim/defense models execute the actual consumer boundaries and common Ward
pool. They do not confirm native particle alignment, outward visuals or exact
live collision timing; dependency files remain read-only.
