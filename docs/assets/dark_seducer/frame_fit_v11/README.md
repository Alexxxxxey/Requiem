# Dark Seducer V11 — C1 cloth cut, short hangers and satin silver trim

IMPLEMENTED authoring refinement of V10 toward the existing2D construction
references. Keep the accepted dark-grey steel, green textile and black leather.
Native export and user visual acceptance remain UNTESTED.

[Открыть модель целиком в Blender](armor_full_body_view.blend).

- [Юбка со всех сторон](skirt_turnaround.png)
- [Сравнение с2D-концептами](skirt_concept_comparison.png)
- [Пояс, крепления и подол крупно](skirt_construction_details.png)
- [V10 / V11](detail_armor_waist_before_after.png)
- [Вся фигура](armor_turnaround.png)
- [Сохранённые позы](armor_pose_gallery.png)

## Form and materials

The primary shape reference remains the skirt panel in
[C1](../b4_construction_c1.png), supported by the original Б4 and
[coloured detail panels5–6](../../character_visuals/body3_b4_reference_v1/color/armor_details.png).
The drawings guide shape and construction; they are not calibrated geometry.
C1's historical violet/brass colours remain superseded.

The front and rear textile overlays are broader, longer and taper to a point.
Their upper roots narrow between the hip leaves, with integrated cloth facings
measured on the actual3D edge. The lower skirt has distinct overlapping cut
edges and less uniform fold depth. Its hanging envelope starts higher on the
hip, so the front cloth follows suspension rather than the groin indentation.
Twelve outer panels retain actual lining vertices, full weights and explicit
triangle diagonals. Selected source row hems preserve this exact correspondence.

Four shortened leather suspension tabs emerge below the curved belt, replacing
the long diagonal strips across its face. Bound upper/lower leather edges,
visible stitching, holes and studs make the belt construction clearer.
The existing actual-skin waist fit and physical belt/cloth ordering remain.
Only covered original Chest1/Groin1 underwear is hidden; all source skin/thigh
parts remain visible and original BODY geometry/UV/full weights stay unchanged.

The existing four formed closed plate shells retain their0.16-native wall.
New thin flat silver bands accompany the rolled outer edge; tapered inlay
has a dark surround and satin silver face. Lower-leaf ornament starts below
the area covered by the upper leaf. New Hip-only steel/silver materials give
these leaves a softer metallic response without changing upper armor/boots.
Cloth remains matte woven green with its own physical UV weave and a slightly
lighter sewn facing. These are Blender authoring materials, not baked OpenMW
maps. All art values are in the
[central V11 profile](../../../../tools/body_assets/dark_seducer_frame_fit_v11.json).

## Verification and limits

TESTED / bounded final: six saved scenes, six rest geometry groups, selected
cloth-pose ROIs and the frozen five-pose guard pass. The latter compares17 BODY/
11 head/222 non-skirt armor objects plus the actual39-bone rig against V10,
maximum coordinate error0.0. All84 full-binding/map records and23 actual trim/
material-face records pass per stored pose. Full-weight/reference/diagonal,
actual curved-waist/hole/historical V8 and material graph controls pass.
Existing Metal/Edge/Leather candidate graphs match actual V10 graphs exactly;
all seven used surface models pass active graph verification. The unused
declared Cloth seam graph is absent in both scenes and is not claimed tested.

T/A/cast full garment construction has zero transverse contacts. Actual belt
fit remains0.447605–0.795521 native; minimum belt-ahead-of-cloth gap is0.009995.
Four closed actual shells pass1024 opposite-face probes, medians0.159882–
0.160024 native. Metal-stack transverse crossings remain zero in all five
poses. No threshold is relaxed. Neutral construction, selected cloth-pose
ROIs and complete stored-pose contacts remain different scopes.

TESTED FAIL / KNOWN ISSUE: full stride/sit cloth and suspension contacts remain
an acceptance gate; the all-pose report deliberately remains FAIL. Deep seated
drape still bunches around the buttocks/thighs;
the rear central overlay also retains a visible transverse shoulder. The
front tip remains softer/rounder than the straight drawn V, and the ornament
remains simpler than the2D reference. These observations remain visible in the
actual renders. Native
NIF/KF/DQ parity, baked maps, arbitrary motion and user art
acceptance remain UNTESTED. No full-motion PASS is implied by static clearance.

- [Source/scene verification](scene_verification.json)
- [Rest geometry/source coverage](geometry_fit_review.json)
- [Selected cloth-pose probes](pose_cloth_fit_review.json)
- [Whole garment construction/stored-pose contacts](skirt_construction_review.json)
- [BODY/head/rig/non-skirt frozen guard](skirt_revision_review.json)
- [Material graphs/negative controls](material_graph_review.json)
- [Actual plate wall thickness](plate_thickness_review.json)
- [Full source-weight controls](source_binding_regression.json)
- [Actual waist/hole controls](waist_probe_regression.json)
- [Image composition recipe](comparison_recipe.json)
- [Actual-render visual review and remaining differences](fabric_visual_review.json)

Profile SHA256:
`af899670e110159a48cb643956b662af2fdeecf6e9039e445ffc227df552cccf`.
Fifty raw renders, thirteen comparison sheets and seven editable scenes are
retained. The renderer's default profile is now V11; the build record pins the
source before that default-only activation, and all recorded model commands
pass the same V11 profile explicitly.
The actual39-bone rig, BODY6bf1, head, upper armor and boots are frozen against
V10. V10 artifacts/profile remain preserved. No installed resource, external
dependency, gameplay/balance, save/migration, commit or ZIP change.
Reproduction commands are in [Development](../../../DEVELOPMENT.md).
