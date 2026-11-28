# Compact А linen on the current Robert body — 2026-11-20

DECIDED / IMPLEMENTED / INSTALLED TRIAL. The user requests replacing only
underwear in Requiem Visuals with the selected concept, as compact as practical.
The frozen current body remains Robert6158, not the discarded body7/surface8.

![Current front/back](front_back.png)

![Matched original/new underwear](before_after.png)

These are Blender renders of the actual native mesh assemblies, using the
same skin, cameras and light. They are **not game screenshots**. No skin
geometry is hidden or reshaped for the images. Heads are outside this BODY
assembly; no replacement head is implied. Native appearance is UNTESTED.

## Design and delivery

Follow [selected А](../../../character_visuals/body3_underwear_wraps_v1/simple_wraps_a.png):
opaque unbleached linen chest/hip wraps, diagonal overlap and small knot on
the anatomical left. Reduce wrap height, bulk, knot and tails relative to the
old linen study. The chest spans approximately99.6–109.7 native Z; the main
hip wrap66.5–79, with modest front hem ease. No modern cups or sewn shorts.
A hidden linen loin strip stays anchored to the pelvis for seated coverage.

Extend [the existing garment owner](../../../../../tools/body_study_wraps.py)
and [Visuals builder](../../../../../tools/build_requiem_visuals.py). The
[art profile](../../../../../tools/body_assets/robert_compact_linen_v1.json)
pins body6158 and the existing owned linen tile. The
[delivery profile](../../../../../tools/body_assets/robert_frame_delivery_v1.json)
pins the generated garment JSON. No new bitmap generation was needed here.

Ten own garment pieces /10,802 vertices combine into the existing native
`Tri Chest 1` / `Tri Groin 1` slots in all eight female TP NIFs. One separate
1024×1024 DXT1 DDS,11 mip levels, is added. Old cloth DDS remain unused and
unchanged. The addon and96 BODY records remain byte-identical.

All15 skin geometry/instance/skin-data record sets per race remain byte-exact,
including skin UVs, normals, weights, binds and bounds. The source39-bone rig,
all previous skin/cloth/FP DDS and8 FP NIFs remain exact. Native cloth alone
has new topology, UVs and weights. Body credits remain Robert/Moranar; cloth
mesh/UVs and linen assets are Requiem-owned. No external dependency was edited.

## Checks and limits

TESTED / bounded:

- Six component, three V1 texture, three FP and four new garment checks PASS.
- OpenMW parses all8 changed TP NIFs; they exactly match the rendered stage.
- Garment shells have real closed thickness, nondegenerate faces/UVs and
  normalized weights on the existing bones. The inner strip is hidden by
  the outer wrap at rest.
- Five existing authored recipes: T, A, raised arms, stride and sitting.
  Each has38 chest and38 pelvic samples with zero uncovered samples.
  Twelve anterior thigh samples are guarded in the four upright poses.
  These are limited ray/ROI checks, not global collision or closed-volume tests.
- A deliberately displaced chest garment fails coverage. The saved initial
  failed fit has9 exposed chest samples; additional garment-only adjustments
  removed its nipple/liner poke-through and the visible stride hem cut.
- Front, back, side, oblique and posed actual3D views inspected. Installation
  matches the tested stage; old skin/FP/addon hashes remain unchanged.

![Authored pose review](pose_review.png)

UNTESTED: real native animation/material parity, full motion/skin intersections,
all race/equipment/light combinations and final user art acceptance. The short
hem rises over the upper thighs when seated; the pelvis-held inner strip is
visible beneath it. The seated thigh patch is intentionally outside the hem
and is not included in anterior-thigh occlusion counts. Inner-thigh normal
rays can escape through an open hem, so they are not a global containment test.
Source Robert joint coarseness and wrist/elbow/neck UV marks remain untouched.
Restart OpenMW fully to inspect the installed resources.

## Evidence and reproduction

[Geometry](garment_geometry_review.json) · [coverage](posed_coverage.json) ·
[native parser](native_parser.json) · [installation](installation.json) ·
[source/output hashes](review_sources.json) · [check receipt](checks.json).
[Before](before_hashes.json) and [native skin record pins](skin_blocks_before.json)
are the pre-task baseline; `before_native_body.json` freezes the decoded
Imperial before model for reproducible comparisons after installation.

Generate garments and update their delivery hash before the normal build:

```sh
python3 tools/body_study_wraps.py --body docs/assets/bodies/female_fit_v1/robert_frame_study_v1/body.json --profile tools/body_assets/robert_compact_linen_v1.json --output docs/assets/bodies/female_fit_v1/robert_compact_linen_v1/garments.json
python3 tools/build_requiem_visuals.py --robert-data "/path/to/Robert/Data Files" --master "/path/to/Morrowind.esm"
python3 tools/test_robert_underwear.py
```

Re-render comparisons with the frozen before JSON and unchanged skin textures:

```sh
blender --background --factory-startup --python tools/review_robert_textures_blender.py -- --source-data optional/requiem_visuals --before-body-json docs/assets/bodies/female_fit_v1/robert_compact_linen_v1/before_native_body.json --component optional/requiem_visuals --output docs/assets/bodies/female_fit_v1/robert_compact_linen_v1/model_review --underwear
```

No gameplay/balance, localization records, save schema/migration, new race,
registration, global skeleton, commit or archive change. RU/EN share the same
language-neutral addon. To return to original underwear, disable only
`underwearProfile` in the delivery profile and rebuild the same component;
keep skin/FP texture profiles enabled.

**RU:** В Visuals заменено только бельё текущего расширенного Robert: компактные
льняные обмотки А с маленьким узлом слева. Само тело, кожа и руки от первого
лица сохранены. Показаны3D-рендеры; новый игровой вид и реальные анимации ещё
нужно оценить после полного перезапуска OpenMW.
