# Linen underwear V2 — concept placement and cloth refinement

2026-11-20 — DECIDED / IMPLEMENTED / INSTALLED TRIAL in Requiem Visuals.
The user requests closer fidelity to selected А: lower the chest wrap, place
its rear edge below the scapulae and lower than its front, and raise the hips.
Refine cloth geometry/texture only; the current Robert6158 body stays frozen.

![Concept and actual model](concept_comparison.png)

This comparison shows garment placement/construction on two different body
designs. The2D concept is not a silhouette target for another body alteration.
All3D pictures here are Blender renders of actual native assemblies, not game
screenshots. [Previous/current matched comparison](before_after.png).

![Current front/back](front_back.png)

## Changes

- Chest centre top:106.9 front /104.8 rear native Z, versus109.7/109.4 in V1.
  Smooth front/rear transition; lower edge remains99.6–99.8. The rear band is
  visibly narrower and under the scapulae. No additional front lowering.
- Hip top83.0, front dip82.3, versus79.0/78.7 previously. Keep lower edge66.5
  and move the small anatomical-left knot to82.35.
- Narrow crossing chest overlaps, soft diagonal hip folds gathered toward
  the left knot, shallow ripples and fine turned edges. Ten pieces/30,526
  vertices still combine into the original two native cloth slots.
- New owned matte ecru linen tile, physical repeat14 native units. Built-in
  imagegen created the1254-square source; encode as power-of-two2048 DXT1
  with12 mip levels. This encoding preserves source detail; it does not add
  new detail beyond the generated source. No normal/PBR map was introduced.
- Keep the previously checked low hidden liner endpoints77.8/78.2 and pelvis
  binding. Raising them with the outer waist exposed a rear strip/coverage
  gap; that candidate was rejected and corrected before installation.

Use the existing [garment owner](../../../../../tools/body_study_wraps.py),
[Visuals builder](../../../../../tools/build_requiem_visuals.py) and
[V2 art profile](../../../../../tools/body_assets/robert_compact_linen_v2.json).
Optional new shape fields leave historical V1 output byte-identical.
[Delivery profile](../../../../../tools/body_assets/robert_frame_delivery_v1.json)
pins the active profile/generated garment hashes. V1 assets remain historical.

Only8 TP NIF cloth assemblies and the own linen DDS change in runtime. All15
skin geometry/instance/skin-data record sets per race, original rig/binds,
skin/FP/source-cloth DDS,8 FP NIFs and addon remain exact. No external mod,
body/head/equipment model, gameplay, registration or save schema change.
The failed reconstructed body7/test race remains retired. Robert/Moranar
credits are retained in Visuals; new cloth topology/UVs and linen are owned.

## Inspection and limits

TESTED bounded:18 focused checks (6 component,3 V1 skin,3 FP,6 garment),8
OpenMW NIF parses, native cloth data/weights across all races, real boundary
positions, body/FP preservation and hidden-liner rest coverage. Five authored
pose recipes cover38 chest and38 pelvic samples each;12 anterior thigh
samples are checked in the four upright poses. A deliberately displaced chest
garment fails coverage. These limited samples do not establish global
collision-free cloth or real animation behavior.

![Pose review](pose_review.png)

Front/back/side/oblique/T/raised/stride/sit views inspected and independently
reviewed against А. The finer weave reads as linen rather than the rejected
coarser18-unit trial. Actual images remain the acceptance reference; no claim
of exact replication of painted folds. The short outer hem rises when seated
and the inner strip becomes visible; this is simple skin binding, not cloth
simulation. Existing Robert wrist/elbow/neck UV/joint marks remain untouched.

The [Blender file](model_review/compact_linen_review.blend) was independently
reopened. Current17-part assembly is visible in A-pose; the previous assembly
is isolated and hidden. File textures are packed. Actual positions match the
posed final NIF within3.82e-6 native units; coordinates/corner normals are
finite. NumPy/Blender emitted matmul warnings during review, but explicit
finite checks and independent saved-scene readback found no invalid values.

UNTESTED: new native game appearance/materials, complete real motion/contact,
all race/gear/lighting combinations and final user art acceptance. The texture
repeat preview has no broad tonal seam; exact thread phase at tile boundaries
is not mathematically certified. Restart OpenMW fully for native review.

## Sources, checks and reproduction

[Test outputs](checks_log.txt) · [native parser](native_parser.json) ·
[coverage](posed_coverage.json) · [geometry](garment_geometry_review.json) ·
[V1 regression](previous_profile_regression.json) ·
[scene readback](scene_readback.json) · [installation](installation.json) ·
[source/output hashes](review_sources.json).

New textile used built-in imagegen, with no CLI fallback:
[saved PNG](textures/linen_albedo_tile.png),
[complete prompt](textures/texture_prompt.txt),
[generation/texture receipt](textures/texture_receipt.json).
The prompt asks for matte unbleached linen, irregular warp/weft and natural
slubs, even albedo lighting, with no baked folds/shadows/garment outline/text.

`before_native_body.json` and `before_textures/linen_wraps.dds` freeze V1 for
future comparisons after the installed linen changes. Old pre-linen skin/FP
pins remain in `before_hashes.json` / `skin_blocks_before.json`; the immediate
V1 runtime snapshot is `before_runtime_hashes.json`.

```sh
python3 tools/body_study_wraps.py --body docs/assets/bodies/female_fit_v1/robert_frame_study_v1/body.json --profile tools/body_assets/robert_compact_linen_v2.json --output docs/assets/bodies/female_fit_v1/robert_compact_linen_v2/garments.json
# Update delivery underwearGarmentsSha256 to the generated file hash.
python3 tools/build_requiem_visuals.py --robert-data "/path/to/Robert/Data Files" --master "/path/to/Morrowind.esm"
python3 tools/test_robert_underwear.py
blender --background --factory-startup --python tools/review_robert_textures_blender.py -- --source-data optional/requiem_visuals --before-body-json docs/assets/bodies/female_fit_v1/robert_compact_linen_v2/before_native_body.json --before-cloth-texture docs/assets/bodies/female_fit_v1/robert_compact_linen_v2/before_textures/linen_wraps.dds --component optional/requiem_visuals --output docs/assets/bodies/female_fit_v1/robert_compact_linen_v2/model_review --underwear
```

No balance, localization records, migration, commit or archive change. RU/EN
share the same addon. To reproduce V1, use its retained art/garment profile
and corresponding delivery garment hash; keep the skin/FP profiles enabled.

**RU:** В Visuals улучшено только бельё: верх опущен спереди и под лопатки
сзади, набедренная обмотка поднята. Добавлены мягкие собирающиеся складки,
тонкие края и новая фактура льна. Тело и руки сохранены. Blender-файл открывает
текущий вариант в A-позе с упакованными текстурами. Игровой вид ещё UNTESTED.
