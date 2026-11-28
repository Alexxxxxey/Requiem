# Dark Seducer V17 — concept contours and paired overlap

2026-11-21 — DECIDED / IMPLEMENTED authoring revision. Focused saved-scene
checks are TESTED below. The user requests closer C1 plate outlines and
explicitly asks that relative placement and overlap follow the concept too.
Full moving cloth is TESTED FAIL; native delivery and user art acceptance
remain UNTESTED.

- [Complete model in Blender](armor_full_body_view.blend).
- [Matched V16 / V17 contours and overlap](plate_contour_before_after.png).
- [Concept and actual model](plate_concept_comparison.png).
- [Layer placement and top edge](plate_overlap_details.png).
- [Whole outfit](armor_turnaround.png), [stored poses](armor_pose_gallery.png).

## Shape and placement

Refine the existing two-leaf cut charts over the unchanged V16 fair body
surface. The upper front is less horizontally oval, with a more diagonal
sweep into the lateral/rear point. The larger lower leaf has a compact raised
front tip, a small concave neck and a broad lower body. Its front root no
longer reads as the old wide flat-ended triangle. The four outline boundaries
are pure two-segment cubic curves with continuous join tangents, replacing
the additive `freeContour` fields. Chart tip heights stay approximately74.0
and65.8 native; the change is not simply longer plates.

Treat the two leaves as a pair. The upper remains outside and covers the
lower root, while the short curved front tip and lower body remain visible.
The rear/lateral cut regains overlap lost in the first V17 trial. Preserve
V16 layer normal offsets rather than using an increased radial gap. The small
upper root curl, fit below the belt, convex superellipse envelope, cubic height
radii and0.40-native walls (about5mm each) remain unchanged. A real shadow
under the upper wall does not by itself mean the two footprints do not overlap.

The restored lower root requires textile support outside the old V16 metal
footprint. A frozen-cloth trial produced actual crossings. Refit owned Skirt
through the same existing V16 fair-cloth/SOURCE owner with its normal-projected
wall/layer reserve and BODY floor; no parallel cloth pipeline or new geometry
clamp is added. All numeric material/textile/fair-surface and contact settings
are identical to V16. BODY/head/39-bone rig, Belt and unrelated armor remain
protected by an exact five-pose fit-scope comparison. Full SOURCE maps and
weights are checked separately after the allowed cloth coordinate refit.

C1 and the colour detail panels are illustrative references. Their hidden
lower-leaf area cannot be measured from the drawing, so no invented exact
"C1 overlap percentage" or silhouette PASS threshold is used. Original grey
metal/green cloth/black leather/silver edges remain. No gameplay, dependency,
installed-resource, save/migration, commit or archive change is included.

## Inputs and reproduction

- [V17 profile](../../../../tools/body_assets/dark_seducer_frame_fit_v17.json), SHA256 `cc9ab871657b43eb8ac259b56d56c1333fd3d27791b0762c0458380eb3d3367c`.
- Renderer SHA256 `5acda70e9e2667a0557d7459132b1488d50189414a9b0e5c6fac95a74351754d`.
- V16 profile SHA256 `59c33e2cba4bd747609de38470b2cdc4eaa256525c3075573be1c56df9e8147b`.
- BODY SHA256 `6bf1ebd587b090ed6670e70a9adbd808d02eacd76a64f4d8dc907c03eb19c8cd`.

The renderer defaults to V17; its algorithm bytes match V16 after normalizing
that single default-profile change. Historical profiles/scenes remain intact.
Use the declared focused view filter, not an assertion that unrelated head
or boot views were rendered again. [Matched actual T-scene renderer](reproduce_checks/render_matched_contours.py)
reads both saved scenes without rebuilding leaves or saving either scene.
It retains real new suspension pieces, common cameras/light and exact hashes.
[Receipt](contour_comparison_render_receipt.json), [sheet recipe](comparison_recipe.json).

[Actual contours](plate_contour_projection.png) and
[paired footprint/overlap](plate_overlap_footprint.png) use saved evaluated
triangles and one physical angle/height grid. They are MEASURED diagnostics,
not contact or artistic acceptance gates. Exact triangle contacts and actual
closed-shell measurements remain separate. The boundary projection includes
hidden rear edges; it is not a visible frontal silhouette. Judge the artistic
contour from the matched actual renders. Preserve `review_baseline/` and
`reproduce_checks/` when rebuilding. See [Development](../../../DEVELOPMENT.md).

## Verification and limits

TESTED /9 focused positive receipts: allowed profile/source scope, actual
saved-scene/source readback, exact protected five-pose preservation, actual
paired walls, unchanged1.1 shell-offset limit with the original rejected V12
fixture, steel/silver finishes, full closed-core nesting with the rejected V14
fixture, finite coordinates and complete actual SOURCE cloth maps/weights with
negative controls. All relevant processes completed. Unrelated BODY-input and
shader negative suites were not rerun or relabeled as V17 tests: renderer
algorithm equality, unchanged inputs/material settings and current actual
source/face readback are explicit prerequisites for this focused scope.

Protected BODY/head/Belt/other armor retain exact coordinates0.0, full bindings,
UVs and39-bone rig across T/A/cast/stride/sit. Owned Skirt refits under the new
footprint and separately passes SOURCE maps/weights. All4 core shells are
closed;11,172 paired offsets measure0.399996607–0.400003068 native, about5mm.
The every-vertex1.1 offset limit is unchanged; bounded opposite-face rays do
not certify uniform signed thickness at every acute tip. All4,197,480 evaluated
vertices across7 scenes, raw geometry and object/rig matrices are finite.

T/A/cast construction PASS with BODY, primary/all cloth, arms, new garment,
lining and panel-lap crossings zero; all4 attachments pass. All5 actual
core+trim plate stacks pass. Stride Hip/new-garment BODY/arms remain0;
all4 stride attachments and every actual Belt T/stride contact pass.
All20 rivet axes pass the unchanged0.85 gate. Minimum dot is0.940710646 on
left suspension rivet1, versus V16's0.999168: accepted by the existing gate,
but less perpendicular. Do not call its axis quality unchanged or exact.

The shared physical angle/height projection measures a common footprint of
53.32→57.64% of the upper and34.20→35.49% of the lower projected coverage.
This is not the hidden surface area or an exact C1 target. Median radial
upper-inner/lower-outer gap remains about2.0mm, minimum about1.63mm. The stored
face/rim contacts, not positive ray samples, establish the bounded stacking
result. Actual lit front/profile/oblique/back views show the diagonal contour,
compact curved tip and coherent pair. [Visual evidence](fabric_visual_review.json)
enumerates16 individually inspected images; no every-output or user art PASS
is inferred. There are25 main renders,4 supplemental current T views,5 sheets,
2 diagnostic graphs (**36 top-level PNG**),4 matched V16 baseline images and
7 BLEND scenes.

TESTED FAIL / KNOWN ISSUE: full moving construction remains **FAIL**. Stride
Hip-to-cloth2388/all-cloth5742, moving waist unfinished. Sitting has
Hip-to-BODY611, cloth6401/all-cloth13778, new-garment-to-BODY1583,
lining-to-BODY678, attachment-to-lining9571 and outer-panel-lap1769; all4
seated attachment distances fail. These are new V17 counts, explicitly retained
against V16 (stride2781/all6333; seated BODY885/cloth6676/all14113), not
unchanged inherited results. Complete articulation, moving fabric/waist,
seated attachments and the less perpendicular rivet seat remain follow-up work.
Native NIF/KF/render parity and user art acceptance are UNTESTED. No installed
OpenMW or finished dynamic garment is claimed.

[Final manifest, source pins and explicit pose gates](qa_receipts_manifest.json).
Current receipts:

- [Profile/source scope](profile_scope_review.json), [scene/source](scene_verification.json), [exact five-pose guard](fit_revision_review.json), [SOURCE maps](source_binding_regression.json).
- [Actual walls](plate_thickness_review.json), [shell-offset controls](shell_offset_regression.json), [finishes](plate_finish_regression.json), [closed nesting](plate_nesting_regression.json), [finite readback](finite_mesh_review.json).
- [Full canonical construction](skirt_construction_review.json), [all actual Belt objects](all_belt_contact_review.json), [actual contour/overlap data](plate_contour_measurements.json).
- [Named visual inspection](fabric_visual_review.json), [matched render provenance](contour_comparison_render_receipt.json), [sheet recipe](comparison_recipe.json).

The durable [focused QA runner](reproduce_checks/final_authoring_qa.py),
[scope audit](reproduce_checks/scope_audit.py),
[actual contour extraction](reproduce_checks/actual_contour_measurements.py)
and [plotter](reproduce_checks/plot_contour_measurements.py) retain current
inputs and the original acceptance limits. No old V16 receipt is reused as a
new V17 result.

[Character visuals](../../../DESIGN/CHARACTER_VISUALS.md),
[known issues](../../../KNOWN_ISSUES.md).
