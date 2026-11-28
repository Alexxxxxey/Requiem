# Dark Seducer V15 — smooth lower-plate overlap

DECIDED / IMPLEMENTED authoring correction. The user correctly identified a
real V14 lower-face dent beneath the upper rear tip. Both plates retained
0.40-native paired walls (about5mm); local fitting moved the outside face.
Final bounded saved-scene, geometry and regression checks are TESTED below.
Full moving garment construction remains FAIL; native delivery and user
artistic acceptance are UNTESTED.

**KNOWN ISSUE, later user review:** additional side/top views reveal broad
lower waviness and an oversized upper pocket despite the earlier bounded
passes. V15's actual upper inner-to-garment gap is about20mm median; fixed-angle
lower sections show a broad~4mm wave. [V16 redesign](../frame_fit_v16/README.md)
implements global body-following fairing and a small turned upper edge. The V15
structural passes remain scoped; they do not establish artistic fairness.

- [Open the complete model in Blender](armor_full_body_view.blend).
- [Same-camera V14 / V15 rear tips](plate_rear_tip_before_after.png).
- [Actual source-grid sections](plate_rear_tip_sections.png).
- [Skirt and plates from all sides](skirt_turnaround.png).
- [Real cut walls and overlap](plate_thickness_details.png).
- [Full figure](armor_turnaround.png).
- [Stored poses](armor_pose_gallery.png).
- [Reported defect](reproduce_checks/reported_lower_plate_dent.png).

## Construction

Use the existing formed-leaf/chart owner with opt-in `smoothRestNesting`.
V15 replaces contact-driven first-entry caps and iterative source-corner
insets with explicit broad analytic rest forms. The new route never falls
back to a local dent. Historical V14 profiles retain their own behavior.
The upper front/rear clearance forms leave actual room for the hands;
a broad lower bend provides the overlap without a sharp local depression.
Shorten the concealed lower root through a strictly increasing progress map:
start0.20, unchanged after0.45. Later cut-chart angle/height coordinates stay
fixed. The steel wall, closed cut edges and existing silver finish remain
0.40 native on each leaf. A small0.025-native low-front relief retains cloth
room. All tuning is in [the V15 profile](../../../../tools/body_assets/dark_seducer_frame_fit_v15.json).

Move suspension progress0.18→0.24 so the fastener seat lies inside the broad
actual steel face. The targeted readback reproduces the old axis/normal
failure at0.18. At0.24 all four attachment pairs pass T/A/cast/stride and
all four rivet axes pass in all five stored poses (minimum dot0.99848),
without changing a normal, distance limit or acceptance threshold. Seated
attachment distances remain a separate known unfinished constraint.

Preserve frozen BODY6bf1, head,39-bone rig and every non-Hip surface, including
cloth/belt geometry, full weights and UVs. V13's exact garment-support profile
remains pinned independently of the new actual metal. No gameplay, installed
resource, dependency, save/migration, commit or archive change is included.
The grey steel, silver edges, dark-green cloth and black leather palette
remains unchanged. Existing [C1](../b4_construction_c1.png) and
[colour details](../../character_visuals/body3_b4_reference_v1/color/armor_details.png)
remain artistic references, not calibrated proof of clearance.

The [whole lower-face shape audit](reproduce_checks/plate_outer_surface_shape_review.json)
uses saved actual outer triangles and direct clay/normal renders. Compare
[V14 lower face alone](reproduce_checks/v14_lower_only_clay.png) with
[V15 lower face alone](reproduce_checks/v15_lower_only_clay.png), plus the
[complete rear overlap](reproduce_checks/v15_rear_oblique_clay.png),
[normal directions](reproduce_checks/v15_lower_only_normals.png), and full
[front-oblique](reproduce_checks/v15_lower_full_front_oblique_clay.png) /
[lateral](reproduce_checks/v15_lower_full_lateral_clay.png) views. These retain
real geometry; no paint-over or smoothing of the images. The [read-only script](reproduce_checks/plate_surface_visual_audit.py)
records exact input/artifact hashes and never saves the source scenes.

## Inputs and reproduction

- Profile SHA256: `3cd7d3acc0d7c3a2fa3d987d93c4db22ae57a3f13e6871f0ea2ea1fab3de83f8`.
- Renderer SHA256: `51d526701fb298ca1d71f2fd2f09097eec09e626bbc9149ddb8087afb44f1d1a`.
- BODY SHA256: `6bf1ebd587b090ed6670e70a9adbd808d02eacd76a64f4d8dc907c03eb19c8cd`.
- Garment-support V13 SHA256: `b75d074e92e0e58d06b1814f1e7b65ce9ad8555a2b72d6d8a2b79a9490b6f4d4`.

The new close views are rendered from immutable V14 A using the exact new
camera pair; [baseline receipt](review_baseline/v14_rear_tip_render_receipt.json)
pins source and images. The [renderer](reproduce_checks/render_v14_rear_tip_baseline.py)
does not save the old scene. [Actual section extraction/plot](reproduce_checks/plate_rear_tip_sections.py)
uses direct segments of saved source-grid vertices, without fitted curves,
retouching or an arbitrary new smoothness PASS threshold.

See [Development](../../../DEVELOPMENT.md) for build and verification commands.
Keep `review_baseline/` and `reproduce_checks/` when rebuilding output.

## Verification and limits

TESTED /16 positive receipts: final scene/source readback, rest and selected
posed-cloth probes, strict five-pose plate-only preservation, material graphs,
actual paired thickness, eight source/geometry regressions, eleven invalid
BODY-input cases and finite-coordinate readback. There are57 real raw views,
17 review sheets and1 actual-section graph (**75 top-level PNG**),7BLEND scenes,
plus10 isolated clay/normal views and the separate matched V14 baseline.

BODY/head and all non-Hip geometry, including cloth/belt, retain coordinate
error0.0 in T/A/cast/stride/sit. Complete UV/weights and39-bone rig are preserved.
Material graphs and actual steel/silver face assignments pass separate checks.
All4 core shells are closed; all11,172 paired vertex offsets measure
0.399995374–0.400004679 native (about5mm). No opposite faces are missing; the
unchanged every-vertex shell-offset limit is1.1 times nominal. Opposite-face
rays are bounded interior samples, not a claim of uniform signed thickness
at every acute cut. All4,197,480 evaluated vertices across7 scenes, raw geometry,
object and rig matrices are finite; source files stay unchanged.

The reported rear-tip grid turn changes93–94°→1.740° on both sides; maximum
across the same local transverse ROI is1.766°. Radial second difference changes
+0.673/+0.691→−0.00269 native. Direct transverse/longitudinal sections no longer
have the former sharp dip/jump. Whole internal front-face maximum dihedral
angles change102.47°/107.23°→14.451°/9.782°. Neutral clay, normal maps and full
lower-face front/lateral views independently show removal of the crater.
These are measured bounded observations, not an invented universal art gate.

Final canonical T/A/cast construction PASS with zero transverse BODY, cloth,
belt, arm and outer-panel-lap contacts, plus all4 attachment pairs. Every actual
upper/lower core/trim stack passes in all5 stored poses with zero crossings.
Stride Hip/new-garment BODY/arm contacts stay0; all4 stride attachment pairs
PASS. All20 rivet-axis checks across5 poses PASS (minimum dot0.99848187).
These explicit completion witnesses prevent a known cloth failure from hiding
a new moving fastener or plate-stack regression.

TESTED FAIL / KNOWN ISSUE: stride Hip-to-cloth2321/all-cloth5123 and moving
waist. Sitting has Hip-to-BODY697, Hip-to-cloth6321/all-cloth14068,
new-garment-to-BODY1583 and lining-to-BODY678, with moving waist, seated panel
laps and attachment distances unfinished. Rivet-axis checks themselves pass.
The canonical overall construction status remains **FAIL**, separate from the
positive standing/protected-pose gates. Native NIF/KF/render/material parity,
complete animation and user artistic acceptance remain UNTESTED. No installed
game test or finished dynamic garment is claimed.

[Final manifest, current pins and explicit pose gates](qa_receipts_manifest.json).
Individual current receipts:

- [Saved scene/source](scene_verification.json), [rest fit](geometry_fit_review.json), [selected posed-cloth ROIs](pose_cloth_fit_review.json).
- [Full canonical garment/contact assembly](skirt_construction_review.json), [five-pose frozen guard](plate_revision_review.json).
- [Paired thickness](plate_thickness_review.json), [material graphs](material_graph_review.json), [finite coordinates](finite_mesh_review.json).
- [Source weights](source_binding_regression.json), [waist](waist_probe_regression.json), [strict rays](strict_ray_regression.json), [hem scope](hem_scope_regression.json).
- [Shell corners](shell_offset_regression.json), [steel/silver finishes](plate_finish_regression.json), [panel laps](panel_lap_regression.json), [closed-core nesting](plate_nesting_regression.json).
- [BODY-input controls](body_input_regression.json), [visual review](fabric_visual_review.json), [comparison recipe](comparison_recipe.json).

The [exact final read-only QA runner](reproduce_checks/final_authoring_qa.py)
retains the strengthened completion witnesses; the [finite scanner](reproduce_checks/finite_mesh_scan.py)
and [surface-audit provenance](reproduce_checks/plate_surface_visual_audit_context.json)
make these checks reproducible independently of temporary files.

See [Character visuals](../../../DESIGN/CHARACTER_VISUALS.md) and
[Known issues](../../../KNOWN_ISSUES.md) for scope and open work.
