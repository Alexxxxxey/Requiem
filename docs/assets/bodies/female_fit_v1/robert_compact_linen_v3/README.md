# Closer linen fit and a level rear chest edge — V3

DECIDED / IMPLEMENTED / INSTALLED TRIAL. Refine the existing А linen
wraps toward the [selected concept](../../../character_visuals/body3_underwear_wraps_v1/simple_wraps_a.png):
closer cloth fit, a lower rear chest edge under the shoulder blades, a slightly
higher front edge, and the raised hip wrap introduced in V2. The reusable
Robert6158 body remains frozen. Final native appearance acceptance is UNTESTED.

![Front](model_review/after_a_front.png)
![Back](model_review/after_a_back.png)

These matched Blender renders use actual native meshes, skin, UVs and weights.
They are not game screenshots. The packed
[Blender scene](model_review/compact_linen_review.blend) contains the before/new
assemblies. [Other views and pose recipe](model_review/recipe.json) include
side/oblique, T, raised arms, stride and sitting.

[Matched before/after](before_after.png) · [rear edge close-up](back_before_after.png) ·
[current front/back](front_back.png) · [installation](installation.json) ·
[saved scene readback](scene_readback.json) · [historical owner regression](previous_profiles_regression.json) ·
[source/output hashes](review_sources.json).

## Changes and preserved data

- Chest clearance0.55→0.18 and thickness0.075→0.04 native units. Overlap gaps
  and thickness are reduced. The core grid is128×56 for smoother fitting.
- Rear upper edge targets104.8 in the neutral A pose; the front is106.9.
  The lower chest edge stays approximately99.6–99.8. A static rest-cut fit
  lowers selected side/rear boundary points by at most1.411835, while leaving
  the front and ordinary arm-follow weights intact. It is a garment cut,
  not an animation-time correction or a body/skeleton change.
- Hip clearance is0.14 near the upper edge, fading to0.34 at the lower part
  to retain the earlier lower silhouette. Top83/back and82.3/front, hem66.5,
  left knot82.35 remain from V2. Physical gathered folds, turned edges and
  the hidden pelvis-held coverage strip remain.
- The same V2 warm linen tile, physical repeat14 and2048 DDS are retained.
  This pass adds no new painted texture, normal map or shader.

Ten owned pieces /41,654 vertices occupy only the existing Chest1/Groin1 slots.
All15 skin geometry/instance/skin-data record sets across8 female races, body
UVs/normals/weights/binds, original39-bone rig, FP models, skin/FP DDS, addon
and gameplay are preserved. Robert/Moranar body credits remain. External
dependencies stay read-only; failed experimental bodies/test races stay retired.

## Verification and limits

TESTED / bounded:20 focused checks —8 garment,6 component,3 skin DDS,3 FP —
and OpenMW parser checks for8 changed TP NIFs. See [logs](checks_log.txt),
[garment suite](test_log.txt), [native parser](native_parser.json) and
[closed geometry/UV/weights](garment_geometry_review.json).

[Posterior edge](posterior_edge.json): neutral A rear height span fell from
V2's1.557238 to0.000043 native units, measured on both sides and centre back.
Raised/T edges deform naturally with the arms; they are not required to stay
rigidly horizontal. A rejected rigid posterior-binding control cuts skin;
[the current chest gate](chest_clearance_gate.json) retains positive sampled
gaps in A/raised poses. The static cut fixes neutral alignment without imposing
that rejected all-pose rigidity.

[Matched clearance samples](sampled_skin_clearance.json),144 per region:
neutral chest median distance0.593→0.255; raised chest0.546→0.209;
neutral hips0.423→0.325. These nearest-skin distances are diagnostics, not
complete cloth contact proof. [Five-pose coverage](posed_coverage.json) retains
38 chest/38 pelvic samples per pose and12 anterior-thigh samples in upright
poses only. The inner strip is hidden at rest and covers the pelvis beneath
the short raised seated hem.

KNOWN ISSUE: [all-pose clearance](all_pose_skin_clearance.json) retains a seated
hip-contact warning already present in V2:14 samples below−0.01/min−1.293536
before,16/min−1.288491 now. Chest samples remain positive across all five poses;
stride hip minimum−0.006953 has no sample below−0.01. Open seams/concavities
make signed-normal distances approximate; do not label this global collision
PASS. Full native motion/material/equipment/race/light parity and user art
acceptance remain UNTESTED. `native_first_trial/` contains superseded trial
captures, not final acceptance evidence. Existing Robert joint/UV artifacts
are outside this garment-only change.

## Native standing review

PARTIAL native TESTED: actual ordinary female Dark Elf PLAYER uses the same
production BODY records. [Front](native/player_front.png),
[back](native/player_back.png), [side](native/player_side.png),
[receipt and limits](native_review_receipt.json). These are untouched F12
PNGs from a private OpenMW fixture; no game save/profile was loaded or changed.
The neutral back band is straighter. The native rear hip hem has a small
asymmetric step in this stance; lower-wrap full drape/contact remains open.
This does not replace full animation/race/gear/light/user acceptance.

## Rebuild

Use NumPy/Pillow Python and the existing owner/profile; update the delivery
garment hash after generation, then build the same optional component:

```sh
python3 tools/body_study_wraps.py --body docs/assets/bodies/female_fit_v1/robert_frame_study_v1/body.json --profile tools/body_assets/robert_compact_linen_v3.json --output docs/assets/bodies/female_fit_v1/robert_compact_linen_v3/garments.json
python3 tools/build_requiem_visuals.py --robert-data "/path/to/Robert/Data Files" --master "/path/to/Morrowind.esm"
python3 tools/test_robert_underwear.py
```

The [art profile](../../../../../tools/body_assets/robert_compact_linen_v3.json)
owns fit constants; [delivery](../../../../../tools/body_assets/robert_frame_delivery_v1.json)
owns source/output pins. `before_native_body.json` freezes V2 for comparisons;
`before_runtime_hashes.json` and `skin_blocks_before.json` pin preserved data.
No balance/localization/save schema/migration change. Fully restart OpenMW
after installation.

**RU:** Обмотки прилегают ближе; верхняя кромка сзади выровнена в обычной
стойке. Движение ткани вслед за руками сохранено. Тело и текстуры V2 прежние.
Показаны3D-рендеры; стоящий персонаж также осмотрен в OpenMW. Полные
анимации и окончательный внешний вид ещё требуют проверки.
