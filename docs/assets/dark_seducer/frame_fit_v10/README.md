# Dark Seducer V10 — fitted belt, woven cloth and formed plates

IMPLEMENTED authoring model. The requested refinement covers waist fit and
belt construction, real cloth folds/hem and the silhouette/volume/thickness of
the four hip plates. Native export and user visual acceptance are UNTESTED.

[Открыть модель целиком в Blender](armor_full_body_view.blend).

- [Юбка со всех сторон](skirt_turnaround.png)
- [Пояс и подол крупно](skirt_construction_details.png)
- [Сверка с концептами](skirt_concept_comparison.png)
- [V9 / V10](detail_armor_waist_before_after.png)
- [Вся фигура](armor_turnaround.png)
- [Сохранённые позы](armor_pose_gallery.png)

## Construction

Continue the existing Б4 owner and the C1/colour-detail construction references.
Keep dark-grey steel, dark-green fabric, black leather, two unequal leaves per
side and the front/rear pointed textile overlays. C1's violet/brass colours
remain historical. The drawings guide form; they are not measured geometry.

The waist now uses actual skin triangle sections. The belt has a smooth
periodic surface fitted to those sections, a curved leather band, overlapping
tongue/keepers, ring-and-frame buckle, pin, holes, rivets and sewn borders.
Do not fit leather to the top of Robert's original underwear. Both original
underwear layers are hidden under the opaque owned armor; no skin/thigh part
is hidden to obtain clearance. Every original BODY coordinate, face, UV, full
weight and bind remains preserved.

Below the hips, a convex cross-section surrounds both legs. A downward hanging
envelope retains the broadest supporting section rather than molding cloth
into buttock/leg indentations. Gathered knife folds have real depth; the
individual lower edges have restrained changes of height and integrated sewn
facings. Twelve overlapping outer panels share exact lining vertices, explicit
triangle diagonals and complete skin weights. This also prevents Blender's
pose-dependent quad tessellation from changing the layer correspondence.

The cloth and facing materials use their own physically scaled UV weave, warp/
weft relief, pigment/slub variation and matte response. Leather and metal keep
their existing separate shaders. This is an authoring material, not a baked
native texture delivery.

The four leaves use smooth curved boundaries, a common broad anatomical
support, transverse convexity, a thin inward forged shell and
surface-following rolled edges/etching. Their nominal wall is0.16 native,
approximately2 mm at the authoring scale. Matching layers and trim share one
constant per-side full-palette DQ attachment. The four short leather hangers
remain flexible; the rivets are seated on actual outer plate faces.

## Verification and limits

TESTED / bounded final: six saved-scene readbacks, six rest geometry groups,
six selected cloth-pose ROIs and the five-pose frozen guard pass. The latter
compares17 BODY/11 head/222 non-skirt armor objects and the actual39-bone rig
against V9, maximum coordinate difference0.0. All72 full-binding/triangle-map
records pass in every stored pose. Source/waist/hole/alternate-diagonal and
material negative controls pass, including historical V8 coverage.

T/A/cast full garment construction passes: zero actual transverse BODY,
cloth-layer, arm, metal-stack and belt/cloth crossings. All110592 actual belt
vertex/interior samples pass body fit (minimum0.447605, maximum0.795521 native).
All90432 below-waist belt ordering witnesses pass. Four closed plate shells
pass1024 opposite-face thickness probes, median0.159856–0.160024 native. The
rolled silver edge supplies rounding; a redundant core bevel was removed to
eliminate microfacets. Every evaluated armor triangle passes the existing
positive-area check without loosening its threshold.

TESTED FAIL / KNOWN ISSUE: full stride/sit cloth and attachment contacts remain.
The all-pose receipt deliberately retains FAIL. Formed plate stacks remain
closed/rigid in the saved Blender poses, but the fabric still bunches under the
buttocks and rises around the thighs when seated. Full moving garment/skin,
cloth/cloth and suspension fitting is unfinished; this is not native motion
acceptance. Native NIF/KF parity, baked maps and user art acceptance remain
UNTESTED. The regular transverse cloth shoulder is retained as an art-review
observation, not hidden by an edited image.

Fifty raw gallery renders, thirteen comparison sheets and seven editable
scenes are retained. Final profile SHA256:
`3566777bf3862d2ef746d2d8208a4abf0171e1d05860ab0e836858e55fb435b7`.

Read the individual receipts for their actual status and scope:

- [Source/scene verification](scene_verification.json).
- [Rest geometry and source coverage](geometry_fit_review.json).
- [Selected posed cloth probes](pose_cloth_fit_review.json).
- [Whole garment construction and stored-pose contacts](skirt_construction_review.json).
- [BODY/head/rig/non-skirt frozen guard](skirt_revision_review.json).
- [Material graphs and negative controls](material_graph_review.json).
- [Actual plate shell thickness](plate_thickness_review.json).
- [Full source-weight controls](source_binding_regression.json).
- [Actual waist / hole controls](waist_probe_regression.json).
- [Image composition recipe](comparison_recipe.json).

The full stored-pose contact checker is stricter than selected lining probes.
Do not turn a selected ROI or neutral geometry PASS into complete motion
acceptance. In particular, the original pelvis/thigh skin field cannot be
assumed to provide finished skirt drape or rigid metal articulation at a deep
seated bend. Any failing pose remains a KNOWN ISSUE in its receipt. DQ rigidity
is measured in Blender; parity with native NIF/KF evaluation is UNTESTED.

The actual39-bone BODY rig, BODY6bf1, head, upper armor and V8 boots remain
frozen against V9. The only BODY visibility exception is covered original
underwear, explicitly validated and reported. There is no installed resource,
external dependency, gameplay/balance, save/migration, commit or ZIP change.
The ordinary Robert replacer is a separate consumer.

All art settings are centralized in
[the V10 profile](../../../../tools/body_assets/dark_seducer_frame_fit_v10.json).
Historical V9 artifacts/profiles remain unchanged. Reproduction commands are
in [Development](../../../DEVELOPMENT.md).
