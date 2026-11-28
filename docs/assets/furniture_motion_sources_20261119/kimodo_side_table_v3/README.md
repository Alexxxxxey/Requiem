# Eight Plates side seating contact correction · 2026-11-20

IMPLEMENTED / INSTALLED TRIAL, NOT FINAL. Replaces V2 only for the human
left/right tier35 entries and base plus32 support variants per side (66 groups).
The existing KF, owner, registration, reservation and current-save state remain.
Front/other heights/beast are unchanged. Rear bench overstep remains shelved.

The reported east round-table chair is Morrowind.esm:0xdcb5, table0xdcad.
Its original seat/table gap was11.4 units versus35.7 on opposite chair0xdcb4.
Move only placed X27→51 (+24); final gap35.4. A concurrent Cities rebuild
already incorporated this source change; do not overwrite its unrelated Mages
changes with an older staged plugin. RU is a localization-only overlay and
inherits the EN geometry; it contains no target CELL to patch.

V2 moved the lead foot through the chair while hips advanced toward the table.
The old native rise also intersects the chair. Kimodo constraints remain
approximate: the new raw study alone still fails real-chair contact tests.
Reuse Requiem's fixed-length furniture contact fitter after normalization and
mirroring: authored PCHIP pelvis/ankle trajectories, forward knee pole, native
flat foot orientation. Zero reach clamps on143 samples per flank. Preserve
Kimodo torso/arm motion and original standing/seated boundaries; retain the
old seated breathing loop. Rise retraces the cleared entry in reverse.
Entry and rise each2.366667s. Start blend0.16s, seated blend0.48s; rootForward14.
The recipe is centralized in side_table_v3_runtime_trial.json, separate from
the raw diffusion source recipe. No runtime IK or physical collision bypass.

TESTED offline: exact rendered-triangle SAT, ordinary unmodified male Robert
and female Robert at actual Dunmer height1/width1 or0.9, both flanks, both real
chairs.1944 full visible-body/table poses and1944 leg/chair poses have zero
intersections. Preserved V2/old placement negative controls fail7/8 table cases
and8/8 chair cases. This checks sampled surfaces, not continuous collision or
head/outfit meshes.362 leg-skin self-contact poses pass; deterministic66-group
boundaries/unchanged other curves/root/controller periods, both-rig pose and
58 furniture continuity profiles pass. OpenMW niftest accepts the KF. The
Eight Plates cell's existing furniture/door/prop/tapestry placement test passes.
The shelf/chair X-bounds are recorded separately; this is not a full aisle walk.

TESTED native, bounded: official unmodified OpenMW0.51, isolated disposable
Eight Plates world with ordinary Robert male Alvis Teri/female Brara Morvayn.
Four shared-owner NPC cycles from two approach positions reach seated/rise/
grounded exit. The admission solver chooses LEFT for all four; native RIGHT
on this placed chair is not established. The observed entry/rise last about
2.38/2.37s. The final asset was staged before this engine launch. No normal
user config, saves or external mod/engine files were edited.

UNTESTED: final native phase-by-phase visual acceptance, PLAYER/full profile,
current-save replay, clothing/equipment, other heights/races/replacement
furniture and wider circulation. Initial native views were visible, but later
CUA captures showed a stale scene with blank margins and keys did not appear
in the review log; no trustworthy final phase PNGs were retained. Do not
present the numerical/model checks as complete native appearance acceptance.
Full OpenMW restart is required for the installed KF.

Evidence: runtime/build.json, validation.json, table-clearance-fixed.json,
chair-clearance-fixed.json, curves.json, pose-check.log, placement-check.log,
native-events.txt and installation.json. Right/left flattened KFs are review
exports; the installed bank SHA is recorded in installation.json.

## Reproduce the runtime bank

Use the ordinary authoring Python environment with NumPy/SciPy. Build the
native base bank into a private output first if a pre-trial bank is needed.

```sh
python tools/build_chair_animation.py /path/to/extracted/meshes --rig xbase_anim --output-root /private/tmp/chair-base/Animations
python tools/build_chair_animation.py /path/to/extracted/meshes --rig xbase_anim --side-study tools/animation_assets/furniture_study/side_table_v3_runtime_trial.json --check
python tools/test_chair_side_study.py --base /private/tmp/chair-base/Animations/xbase_anim/requiem_chair.kf --trial Animations/xbase_anim/requiem_chair.kf --profile tools/animation_assets/furniture_study/side_table_v3_runtime_trial.json --output /private/tmp/chair-side-check
python tools/test_chair_table_clearance.py --after Animations/xbase_anim/requiem_chair.kf --cache /private/tmp/chair-contact-cache --output /private/tmp/table-contact.json --frames 121
python tools/test_chair_table_clearance.py --after Animations/xbase_anim/requiem_chair.kf --cache /private/tmp/chair-contact-cache --output /private/tmp/chair-contact.json --obstacle chair --frames 121
```

For negative controls, rebuild historical side_confident_v2_runtime_trial.json
into a private output and supply --before; use --before-plugin with only the
original X27 restored for the table regression. Never reinstall V2 or an old
Cities plugin to run a negative test. Raw Kimodo SDK/model/generation provenance
is in generated/receipt.json and the historical source-study instructions.
No commit, archive, balance/localization/save-schema or dependency change.
