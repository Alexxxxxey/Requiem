# Dark Seducer V16 — body-following fair plates

DECIDED / IMPLEMENTED authoring revision. Bounded saved-scene and geometry
checks are TESTED below. The user requests smooth plates that follow the hip
and a short turned upper root as in C1. Full moving cloth is TESTED FAIL;
native delivery and user art acceptance remain UNTESTED.

- [Complete model in Blender](armor_full_body_view.blend).
- [Skirt from all sides](skirt_turnaround.png).
- [Upper lip and construction](skirt_construction_details.png).
- [Reported upper pocket](reproduce_checks/reported_upper_gap.png).
- [Accepted construction reference](../b4_construction_c1.png).

**Later contour continuation:** the user accepts this fair fit for further
work and requests closer concept outlines and relative overlap.
[V17](../frame_fit_v17/README.md) refines the cuts over the same smooth surface,
normal spacing, wall thickness and upper curl. V16 profile/scenes/images remain
historical comparison inputs.

## Construction

The existing formed-leaf/chart owner now has an opt-in fair body surface.
Both leaves use one convex superellipse section, power2.5, with global cubic
height profiles for the two radii and a smooth height-dependent center.
Layer separation uses analytic surface-normal offsets. The new path bypasses
old worst-case radial lift, source bumps, domes, local nesting caps and summed
local radial fields. Thus plate clearance no longer introduces a local dent
or broad S-wave into the outside face. Historical profiles retain their own
routes.

The waist section and lower free edge are narrower than the first V16 trial.
Lower the first three upper-cut control heights0.60 native, the next0.30,
then retain the existing lower endpoints. This aligns the metal cut below
the fixed belt instead of pushing the entire face away to avoid the belt.
The highest root has only a short intentional turn: outward0.18 and rise0.04
native over heights82.8–83.9. The rest of the long edge follows the hip.
Both closed paired walls remain0.40 native, about5mm. Hidden-root recuts and
hanger progress0.24 retain their existing monotone charts and actual-face
fastener projection.

Refit the owned textile under the new metal through its existing owner.
The soft base keeps a raw BODY/hull floor; covering layers and folds reserve
normal-projected space for the real steel wall. Both fold caps use the same
normal projection as the base: a radial-only cap could otherwise restore
removed fold volume and intersect an outer panel with the lower leaf.
Minimum base-to-BODY design clearance is0.15 native, layer reserve0.30,
boundary blend1.5 and minimum radial/normal dot0.35. These are centralized
art geometry parameters, not weakened contact acceptance values. Complete
SOURCE maps, UVs, weights and topology remain independently checked.

BODY/head/39-bone rig, main belt and unrelated armor are frozen. Only Hip
and owned Skirt coordinates fall within the declared fit scope. The grey
steel, silver edges, green textile and black leather material graphs remain
unchanged. No dependency, installed resource, gameplay balance, save/migration,
commit or archive change is included.

## Inputs and reproduction

- [V16 art profile](../../../../tools/body_assets/dark_seducer_frame_fit_v16.json), SHA256 `59c33e2cba4bd747609de38470b2cdc4eaa256525c3075573be1c56df9e8147b`.
- Renderer SHA256 `cdde96a1d2ffc92f13c64747dbb515ade9010599168fad26e47e112c71cf54e5`.
- BODY SHA256 `6bf1ebd587b090ed6670e70a9adbd808d02eacd76a64f4d8dc907c03eb19c8cd`.

The renderer defaults to V16. Pass historical profiles explicitly. V15 is
immutable. Its extra above-view baseline is rendered with matched cameras;
[receipt](review_baseline/v15_above_render_receipt.json) and
[read-only script](reproduce_checks/render_v15_above_baseline.py) retain hashes.
Keep `review_baseline/` and `reproduce_checks/` when rebuilding this output.

[Actual physical sections](plate_body_fit_sections.png) and
[gap fields](plate_body_fit_gap_maps.png) compare the same angle/height grid,
not unrelated source chart coordinates. They are measured diagnostics only:
sparse positive rays did miss a small trial outer-panel crossing. Exact
triangle contacts, whole-face clay/normal inspection and lit views remain
separate required evidence. Image output counts do not certify that every
image was inspected or that the user accepted the art.

The [durable QA runner](reproduce_checks/final_authoring_qa.py) retains all
existing thresholds and the rejected V14 closed-core/V12 acute-corner fixtures.
[All-Belt witness](reproduce_checks/all_belt_contacts.py) includes every actual
belt object. [Physical extraction](reproduce_checks/actual_body_fit_sections.py),
[plotting](reproduce_checks/plot_body_fit_sections.py) and
[finite scan](reproduce_checks/finite_mesh_scan.py) are reproducible read-only
checks. See [Development](../../../DEVELOPMENT.md) for commands.

## Verification and limits

TESTED /16 positive receipts: saved-scene/source readback, five-pose exact
preservation, material graphs, rest/selected-pose fit, actual paired thickness,
eight SOURCE/geometry regression packages, eleven invalid BODY-input cases
and finite readback. All QA processes completed. There are60 actual raw views,
18 sheets and2 physical graphs (**80 top-level PNG**),7 BLEND scenes, plus13
separate clay/normal/top views and the matched immutable V15 baseline.

Across T/A/cast/stride/sit, BODY/head/Belt/all non-fit armor retain coordinate
error0.0 and exact full bindings/UVs/39-bone rig. Owned refitted cloth passes
its independent complete SOURCE weights/maps and negative controls. Material
graphs and steel/silver assignments pass. All4 core shells are closed;
11,172 paired offsets measure0.399996621–0.400003267 native. The unchanged
every-vertex shell offset limit is1.1 times nominal. Opposite-face samples are
bounded interior rays, not a uniform signed-thickness certificate at every
acute cut. All4,197,480 evaluated vertices across7 scenes, raw geometry and
object/rig matrices are finite; source files remain unchanged.

Final canonical T/A/cast construction PASS: BODY, primary/all cloth, arms,
new garment/lining and outer-panel-lap crossings are zero. All4 attachments
pass. Actual upper/lower core+trim stacks pass in all5 stored poses. Stride
Hip/new-garment BODY/arm contacts remain0; all4 stride attachments pass.
All20 rivet-axis checks pass, minimum absolute normal dot0.9991684969. An
additional witness includes all41 actual Belt objects, with T/stride0
crossings. These explicit gates remain separate from the full-motion result.

Shared physical angle/height rays measure upper inner-to-support median
19.6–19.7→9.1–9.4mm and lower4.8–5.0→2.9–3.1mm. Whole faces in lit, isolated
clay and normal views no longer show the former wave/dent or broad upper cup.
The lower free-edge p95~12.8–13.1mm and maximum~21.3–23.5mm remain larger than
V15 there; this is not a claim that every sampled gap shrank. Sparse rays
are MEASURED only and cannot certify absence of triangle crossings. The
[enumerated visual receipt](fabric_visual_review.json) records30 individually
inspected images, not an assertion that all80 were inspected or that motion
or user art acceptance passed.

TESTED FAIL / KNOWN ISSUE: canonical full motion remains **FAIL**. Stride
Hip-to-cloth2781/all-cloth6333, moving waist unfinished. Sitting has
Hip-to-BODY885, Hip-to-cloth6676/all-cloth14113, new-garment-to-BODY1583,
lining-to-BODY678, new-attachment-to-lining9594 and outer-panel-lap1793;
all4 seated attachment distance checks fail. These are actual V16 results,
not unchanged inherited counts: V15 seated Hip/BODY was697. The static form
correction does not finish rigid articulation or moving textile fitting.
Native NIF/KF/render parity, complete animation and user artistic acceptance
remain UNTESTED. No installed-game or finished dynamic-garment test is claimed.

[Final manifest and explicit protected gates](qa_receipts_manifest.json).
Current receipts:

- [Scene/source](scene_verification.json), [exact five-pose guard](fit_revision_review.json), [material graphs](material_graph_review.json).
- [Rest fit](geometry_fit_review.json), [selected posed-cloth ROIs](pose_cloth_fit_review.json), [paired walls](plate_thickness_review.json).
- [Full canonical construction](skirt_construction_review.json), [all actual Belt objects](all_belt_contact_review.json), [finite coordinates](finite_mesh_review.json).
- [SOURCE maps](source_binding_regression.json), [waist](waist_probe_regression.json), [strict rays](strict_ray_regression.json), [hem](hem_scope_regression.json).
- [Shell corners](shell_offset_regression.json), [plate finishes](plate_finish_regression.json), [panel laps](panel_lap_regression.json), [closed nesting](plate_nesting_regression.json), [BODY controls](body_input_regression.json).
- [Actual physical diagnostic](plate_body_fit_sections.json), [visual inspection](fabric_visual_review.json), [comparison recipe](comparison_recipe.json).
- [Whole-face art notes](reproduce_checks/art_review_notes.json), [top-view provenance](reproduce_checks/plate_top_visual_audit_context.json), [clay/normal provenance](reproduce_checks/plate_surface_visual_audit_context.json).

See [Character visuals](../../../DESIGN/CHARACTER_VISUALS.md) and
[Known issues](../../../KNOWN_ISSUES.md) for current scope.
