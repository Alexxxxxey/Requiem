# Dark Seducer V14 — further forged-plate thickness

DECIDED / IMPLEMENTED authoring candidate. Increase the actual paired hip
wall from V13's0.24 to **0.40 native, about5mm (+67%)**. Final scene, bounded
fit, five-pose preservation and regression checks are TESTED below. Full
stride/sit construction remains TESTED FAIL. Native delivery and user artistic
acceptance remain UNTESTED; successful geometry checks do not establish
resemblance to the drawings.

**KNOWN ISSUE, later user review:** a close rear-oblique view reveals a real
lower-face dent beneath the upper tip. Both walls retain their0.40-native
paired offsets; per-corner nesting deformed the lower exterior. Contact and
thickness passes above do not certify smooth formed surfaces. The render
review missed this view. [Reported defect](../frame_fit_v15/reproduce_checks/reported_lower_plate_dent.png);
[V15 corrects this defect](../frame_fit_v15/README.md) with bounded saved-scene
verification; full motion/native acceptance remains separate.

[Открыть модель целиком в Blender](armor_full_body_view.blend).

- [Пластины V13 / V14 при одинаковой камере](detail_armor_hip_plate_before_after.png)
- [Толщина, торцы и стыки крупно](plate_thickness_details.png)
- [Юбка и пластины со всех сторон](skirt_turnaround.png)
- [Вся фигура](armor_turnaround.png)
- [Сохранённые позы](armor_pose_gallery.png)

## Construction and references

The references remain [C1, right panel3](../b4_construction_c1.png) and
[colour detail panels5–6](../../character_visuals/body3_b4_reference_v1/color/armor_details.png).
Keep dark-grey steel, silver cut edges, dark-green woven cloth and black
leather. These drawings guide construction and appearance; they are not
calibrated projections or proof of mesh clearance.

Increase the real paired front/inner hip shells through the existing forged
plate owner. Both broad faces retain dark steel; actual connecting cut walls
use the existing silver finish. Retain disabled even-offset amplification,
closed boundary walls, source palettes and the all-vertex shell-offset gate.
Decorative rolled edges alone do not account for the requested thickness.
The upper front/rear margins have a small0.16-native flare while its lateral
wrist zone retains the exterior seat. The lower free support extra is0.34;
actual closed-shell stack and boundary reserves are0.18/0.13 native. These
central construction values leave the requested wall thickness intact.

The V14 nesting extension reads the **actual closed upper plate**, including
its inward face and cut walls, through the same plate/SOLIDIFY construction
used for the saved model. The lower leaf and its trim must fit beneath that
geometry with an explicit physical reserve. A cap on separate outer vertices
cannot alone bound the triangles connecting them across a cut boundary.
The completed fitter therefore evaluates the actual lower paired shell and
ordinary trim, including face interiors. It shares the exact transverse
triangle-contact owner in `tools/armor_mesh_contacts.py` with the canonical
construction checker. Actual crossing witnesses, together with barycentric
and boundary samples, constrain the original lower grid corners. Local
rest-space corrections preserve topology and the existing rigid palette;
there is no pose-specific mesh warp or added rig owner.

Convergence requires no remaining correction beyond the declared tolerance
and zero exact crossing witnesses. Its diagnostics do not establish BODY,
cloth, arm or motion clearance: final full-core/trim and whole-garment checks
remain decisive. No acceptance value is relaxed to obtain a pass.

The six-piece V13 skirt and belt use an independently pinned support reference
so a plate change does not silently reshape the fabric. The immutable
[V13 profile](../../../../tools/body_assets/dark_seducer_frame_fit_v13.json)
is pinned at `b75d074e92e0e58d06b1814f1e7b65ce9ad8555a2b72d6d8a2b79a9490b6f4d4`.
The stricter plate-only guard preserves actual BODY6bf1, head,39-bone rig,
all non-Hip equipment, skirt/belt geometry, UVs and full source weights across
all five stored poses: final saved-scene coordinate error0.0. Shader graphs
and actual steel/silver face assignments are verified by separate checks.

Art values belong to [the central V14 profile](../../../../tools/body_assets/dark_seducer_frame_fit_v14.json).
No gameplay/balance, installed resource, dependency, save/migration, commit or
archive change is part of this authoring candidate. Historical V13 artifacts
and their profile remain separate.

## Reproducible inputs

Final authoring output contains **55 real raw views,16 review sheets (71PNG)
and7BLEND scenes**. BODY/head and the established palette are reused; no
installed game resources were written.

- V14 profile SHA256: `1a3a2a8150b3aa98bfefe7f1ef12a739ffd13ba35639d37b60f41c01e555917d`.
- Renderer SHA256: `4d5ad69d259a74739d846af8e69137b74df6d9d6ae3f662ee3a215cd195cf586`.
- BODY JSON SHA256: `6bf1ebd587b090ed6670e70a9adbd808d02eacd76a64f4d8dc907c03eb19c8cd`.
- V13 garment-support profile SHA256: `b75d074e92e0e58d06b1814f1e7b65ce9ad8555a2b72d6d8a2b79a9490b6f4d4`.

Actual lower-surface fitting converged on each side with zero trace-limit
stops. Exact upper/lower crossing-pair histories were365→0 and295→0→0;
the final pass also requires no remaining sampled correction. These are
construction diagnostics; independent saved-scene contact checks remain
decisive for the complete garment and stored poses.

## Verification and limits

TESTED /16 positive receipts: final scene/source readback, rest and selected
posed-cloth probes, strict plate-only five-pose preservation, material graphs,
actual paired-wall thickness, eight source/geometry regression suites,
eleven independent invalid BODY-input cases and finite-coordinate readback.
The latter scans4,197,480 evaluated vertices across all7 scenes plus raw
geometry, object and rig matrices: zero nonfinite values. Inputs stay unchanged.

The four actual paired shells are closed, with no missing opposite faces.
Every paired-vertex offset is0.39999531–0.40000475 native; interior opposite-face
ray medians are0.39939–0.39987. Individual near-corner rays range0.00175–0.59296;
this is a bounded paired-shell result, not a claim of uniform signed thickness
at every acute cut. The existing1.1-times shell-offset limit is unchanged.

TESTED final canonical construction: T/A/cast PASS with zero transverse BODY,
cloth, belt, plate, arm and outer-lap contacts. All five upper/lower core/trim
stacks PASS with zero crossings; attachments pass in the three neutral poses.
Stride Hip-to-BODY/arm and new-garment-to-BODY/arm are separately zero.

TESTED FAIL / KNOWN ISSUE: full stride has2339 Hip-to-cloth /4987 all-cloth
pairs and moving-waist failure. Sitting has650 Hip-to-BODY,8695 Hip-to-cloth /
17624 all-cloth and1583 new-garment-to-BODY pairs, with waist/panel-lap/attachment
failures. These inherited motion limitations remain explicit: the canonical
full-construction status is **FAIL**, not upgraded by the positive protected
gates. The unchanged fabric geometry is not a finished dynamic garment.

All16 review sheets and12 additional raw views were inspected. New real cut
walls/overlap read clearly without new visible spikes/holes in those views;
the broad silhouette and grey/green/black palette remain recognizable. This
render review does not claim concept parity or final artistic acceptance.
Native NIF/KF/DQ/material parity, baked game maps and complete animation remain
separate UNTESTED gates. No installed-game check is claimed.

[Final receipt manifest and exact pose counts](qa_receipts_manifest.json).

Final receipts use these distinct scopes:

- [Every actual vertex and rig matrix finite](finite_mesh_review.json), using the retained [read-only scanner](reproduce_checks/finite_mesh_scan.py)
- [Saved scene and source readback](scene_verification.json)
- [Rest fit and coverage](geometry_fit_review.json)
- [Selected posed-cloth probes](pose_cloth_fit_review.json)
- [Full stored-pose garment, core and trim contacts](skirt_construction_review.json)
- [Strict plate-only frozen geometry/UV/weight/rig guard](plate_revision_review.json)
- [Material graphs and negative controls](material_graph_review.json)
- [Actual opposite-face wall thickness](plate_thickness_review.json)
- [Full source fields and explicit diagonals](source_binding_regression.json)
- [Actual waistband and real-hole controls](waist_probe_regression.json)
- [Strict triangle-ray controls](strict_ray_regression.json)
- [Measured hem coverage controls](hem_scope_regression.json)
- [Every-vertex shell and corner controls](shell_offset_regression.json)
- [Steel face and silver cut-wall assignment controls](plate_finish_regression.json)
- [Outer-panel laps and pierced-neighbour control](panel_lap_regression.json)
- [Accepted stack and rejected vertex-only nesting control](plate_nesting_regression.json)
- [Body-input controls](body_input_regression.json)
- [Actual render review](fabric_visual_review.json)
- [Image recipe](comparison_recipe.json)

The durable rejected fixture contains real closed cores whose vertex-only
nesting left crossed surfaces. Its [geometry](reproduce_checks/rejected_vertex_only_nesting.blend),
[profile](reproduce_checks/rejected_vertex_only_nesting_profile.json) and
[provenance](reproduce_checks/rejected_vertex_only_nesting_provenance.json)
are retained for the same canonical stack gate. The final full V14 stack
passes while this closed but crossed fixture fails with348/252 actual core
triangle pairs. The regression passes only when both outcomes are retained.

Paired vertex offsets, opposite-face thickness rays, triangle contacts and
artistic resemblance measure different properties and must stay separate.
See [Character visuals](../../../DESIGN/CHARACTER_VISUALS.md) and
[Development](../../../DEVELOPMENT.md) for design status and reproduction.
