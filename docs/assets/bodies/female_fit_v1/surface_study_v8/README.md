# Body3 — linen wraps and skin/fabric textures / Бельё и текстуры

HISTORICAL: the user discards this runtime experiment on2026-11-20. Its native
body/test race are removed from Requiem Visuals; this authoring evidence stays
archived. [Current ordinary-character replacement](../../../../../optional/requiem_visuals/README.md).

2026-11-18 — IMPLEMENTED authoring study; bounded asset/render/readback checks TESTED.

RU: Продолжение принятой формы тела3: настоящие льняные обмотки и собственные
текстуры серо-лиловой кожи и некрашеного льна. Фигура, исходные UV, веса кожи и
скелет остаются из исследования7; голова по-прежнему условная. Это отдельная
рабочая модель Blender. По следующему запросу также перенесена в игру как
нативная ревизия9 через существующую тестовую расу Requiem Visuals:
[инструкция и реальные игровые снимки](native_review/README.md).

EN: Own opaque linen chest and hip wrapping meshes follow selected variant А,
with a small anatomical-left knot, short cloth ends, overlap folds and real
thickness. Skin and linen use original material images. Frozen Body3 form7,
source UV/weights/skeleton and proxy-head shape are retained. This surface
study8 is separate from the older rejected native body revision8. The current
optional test resource now delivers these frozen inputs as native revision9;
[in-game access and actual screenshots](native_review/README.md).

## Model and review

- [Complete textured editable model](surface_full_body_view.blend).
- [Turnaround](surface_turnaround.png), [materials/details](surface_detail_gallery.png),
  [weighted pose gallery](surface_pose_gallery.png).
- [Garment geometry](garments.json), [material/art profile](../../../../../tools/body_assets/body3_surface_v1.json),
  [garment profile](../../../../../tools/body_assets/body3_linen_wraps_v1.json).
- [Source figure and previous validation](../form_study_v7/README.md).
- Seated cloth context: [above](review/detail_sit_cloth_above.png),
  [higher front](review/detail_sit_cloth_front_high.png),
  [higher oblique](review/detail_sit_cloth_oblique_high.png).
- Chest fit: [A front](review/detail_a_chest_front.png),
  [A oblique](review/detail_a_chest_oblique.png),
  [raised oblique](review/detail_raised_chest_oblique.png),
  [raised back](review/detail_raised_chest_back.png).

The new viewer hides the retained source Chest1/Groin1 garments and adds its own
separate wrapping meshes. Body triangles and supplied normals are not reshaped
to make the clothes fit. The upper band bridges the sternum instead of forming
two molded cups; the lower garment is continuous wrapped cloth without sewn
shorts' leg openings. A separate inner linen strip beneath the hip wrap retains
pelvic coverage when its short hem lifts in seated poses. It remains inside the
selected outer cut in standing views. Images are actual3D renders, not retouched
concepts.

Own garments: 10 closed meshes, 31,218 vertices and 49,296 triangles. Their
original source-triangle transfers remain as provenance; final clothing
weights belong to the new cloth. The chest band has a lower side top under
the armpits (`4.5·sin(theta)^4` native units); front/back center heights remain.
Its center follows the thorax while the sides retain local native arm/Clavicle
influence through a smooth angular field. Both chest overlaps share the core's
full bone-weight field. This preserves the center while allowing the sides to
follow the skin when arms move. The hip wrap uses one smooth analytic anterior
thigh-to-waist field and shares its full bone-weight field with the diagonal
overlap. It does not solve each layer independently or fit individual vertices
to selected poses. Posterior source binding and the existing skeleton remain.
Cloth shadows remain enabled in the final models and renders.

The short hem lifts when seated. Low cameras see inner cloth and the covered
inner linen strip; upper context views distinguish that view beneath the hem
from skin crossing an outer cloth surface. Early fit trials contain failed
independent layer fits and are historical diagnostics, not the final model.

## Textures and provenance

- [Own skin material input](textures/skin_albedo_tile.png).
- [Own linen material input](textures/linen_albedo_tile.png).
- [Exact imagegen prompts and original output provenance](textures/prompts.json).
- Mapped skin: [base color](textures/skin_basecolor.png),
  [roughness](textures/skin_roughness.png), [micro-height](textures/skin_microheight.png),
  each 4096×4096; [retained-UV template](textures/skin_uv_template.png).
- [UV/bake and actual PNG readback](textures/skin_uv_mapping_receipt.json).

The original bitmap inputs were made with built-in image_gen and copied into
this workspace. No Robert skin/cloth texture pixels are read or redistributed.
Body geometry/topology/UVs remain a Robert/Moranar derivative, with the existing
[credit and permission notice](../../../../../optional/requiem_visuals/THIRD_PARTY_LICENSES/RobertBodyDerived.txt).
Generated material tiles are 1254×1254 originals. Skin maps use body-space
sampling baked into the existing body UV atlas with coherent regional tones;
linen UVs use physical repeat density, one tile per 8 native units. Fine grain
is footprint-filtered before the skin bake, with quiet continuous regional
tones and 20 actual nail islands. No lighting/AO is baked into skin color.

TESTED / bounded texture readback: source UVs remain exact on 15 skin parts;
995 coincident, matching-normal skin seam pairs have a 95th-percentile channel
difference 3.44/255 and maximum 6/255 in the actual PNGs. This is a measured
sample, not a global no-seam guarantee. Nails have separate tone and roughness;
actual hand/foot/neck material closeups are reviewed without increasing grain
to make it conspicuous. Visible native seams and all lighting remain UNTESTED.

Skin and cloth use separate materials. The deferred proxy head has an average
skin color, not the body atlas stretched over its sphere. The four required
texture images are packed into delivered BLENDs so they open independently.

## Verification and reproduction

- [Static shells, UVs and transfer checks](garment_geometry_review.json).
- [Eight-pose deformation samples](garment_motion_review.json),
  [inner coverage](liner_coverage_review.json), [layer measurements](garment_layer_review.json).
- [Actual render/input receipt](review/surface_study_report.json),
  [saved-scene readback](scene_verification.json), [visual review](visual_review.json),
  [combined verification](verification_summary.json).
- [Sheet composition and source PNG hashes](surface_comparison_recipe.json).

Run with NumPy/Pillow and Blender4.5 LTS as documented in
[DEVELOPMENT](../../../../DEVELOPMENT.md):

```sh
python3 tools/body_study_wraps.py
python3 tools/review_requiem_linen_wraps.py
python3 tools/body_skin_texture_audit.py --readback-only
```

The builder and read-only reviewer use the centralized art profiles above.
The source body is not rebuilt for a material pass. The existing Blender
renderer produces 82 actual PNGs across T/A, lowered/raised arms, close feet,
stride, seated and squat poses, including three higher seated-cloth views and
four chest closeups with lowered/raised arms. The foot camera stays below the
torso so feet and nails are actually visible.
The main viewer opens in A-pose with material preview and the whole figure
framed. Individual editable weighted poses are under `review/`.

## Status and limits

Canonical frozen figure SHA256:
`1b0853cd58cb06425decf66e16a3547309a4deef82a754ca0a753eb1266994f7`.
Static new mesh/UV/weight transfer checks are separate from visible coverage,
pose clearance and final material review. Historical trial collision reports
must not be mistaken for acceptance of a later mesh/hash.

Final garment SHA256:
`91844103ba2bf8617d1129b8d41f04e2647f37a3b9baf2b2394a060cd000190d`.
Mesh/UV/normalized-weight/raw-transfer checks pass; all triangles remain finite
and nonzero in eight authoring poses. 525 pubic-surface coverage rays per pose
find no uncovered sample in any of the eight poses. These are bounded samples,
not a complete physical contact or production animation guarantee.

MEASURED limits: folded surfaces still have negative local signed attachment
gaps (Sit minimum −0.13046 native; Squat −0.12825) and nonzero internal source-BODY
intersection probes. Open source closures, inner surfaces and overlapping
parts mean those counts alone do not identify a visible clip. No blanket
clearance PASS is claimed. The chest overlaps have no negative attachment gap
samples in the eight poses (minimum lower 0.019407/upper 0.074109 native).
Actual visibility is reviewed with one-sided materials and ordinary cloth
shadows. Minor source arm-root angularity at the raised side edge and two
faint triangular reliefs below the front waist remain. These are not claimed
to be fully polished character art. The inherited source Groin0 supplied-
normal readback exception remains documented separately from geometry/UV checks.

TESTED saved-scene readback: 9 BLENDs, 225 actual material checks and 90 garment
readbacks match current coordinates/UVs/weights/maps; viewer A-pose/material
preview and enabled cloth shadows are confirmed. All 82 PNGs and 3 sheets are
hash-checked. Bounded visual review covers all A angles, four whole-figure
angles in each of eight poses, selected full-size cloth/skin details and higher
seated context views; see the precise inspected-image lists in the visual receipt.
Native own-weight/new-garment export and game delivery are now IMPLEMENTED as
revision9, superseding the earlier deferral. The dedicated delivery profile
preserves every source coordinate/normal/UV/weight at float32 precision and
retains native bones/binds; cloth pieces concatenate into two BODY slots.
Ten independent resource suites,5 RU/EN record suites and niftest pass. Bounded
actual OpenMW inspection is documented separately in the native review above.
Classic basecolor only, without Blender PBR parity. Small dark cloth speckles
and a front-waist slit/overlap in the selected native chair pose require
diagnosis; native cloth clearance is not accepted. Head uses a contrasting
vanilla placeholder. Full native animations/equipment/contact/lighting and final user
art acceptance remain UNTESTED. No core runtime, engine, dependency, gameplay
balance or save change. Frozen authoring JSON/maps/BLENDs remain byte-identical.
