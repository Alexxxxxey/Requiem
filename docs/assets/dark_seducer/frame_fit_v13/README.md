# Dark Seducer V13 — thicker forged leaves and separately sewn skirt panels

DECIDED / IMPLEMENTED authoring candidate. The user requests more visible
plate thickness and a skirt that clearly consists of several sewn pieces.
Final bounded authoring checks are TESTED below; full motion retains FAIL.
Native and user visual acceptance remain UNTESTED.

[Открыть модель целиком в Blender](armor_full_body_view.blend).

- [Юбка со всех сторон](skirt_turnaround.png)
- [Сравнение с концептом](skirt_concept_comparison.png)
- [Нахлёсты, швы и отдельные края полотнищ](skirt_layer_details.png)
- [Ремень, подол и пластины крупно](skirt_construction_details.png)
- [Вся фигура](armor_turnaround.png)
- [Сохранённые позы](armor_pose_gallery.png)

## Construction

The references remain [C1, right panel3](../b4_construction_c1.png) and
[colour detail panels5–6](../../character_visuals/body3_b4_reference_v1/color/armor_details.png).
Retain dark-grey steel, dark-green woven cloth, silver edges and black leather.
The old violet/brass reference colours remain superseded. These are design
drawings, not calibrated projections of the current body.

The actual closed hip-leaf wall grows from0.16 to **0.24 native** (about3mm at
the authoring display scale). Both visible front and inner faces retain dark
steel; the actual connecting cut wall receives the existing satin silver.
This is real paired-shell geometry, not a larger decorative tube. The rolled
edge grows modestly to0.065 radius/0.045 lift. Upper/lower support extras are
0.60/0.18 native, retaining the exterior seat and wrist clearance. Nesting
clearance is0.44 native. Keep even-offset amplification disabled, the same
2N core topology/full boundary walls, frozen support-reference chart and
shared rigid per-side weight palettes. All old fit/contact acceptance values
remain unchanged.

The skirt has **six broad overlapping outer panels over twelve cloth
pleats**, plus separate pointed front/rear pieces and the continuous opaque
lining. A source-column phase of−24 centres the broad cuts on the front/back
instead of placing a redundant joining edge on the central folds. Actual
lining vertices, full original weights and explicit triangle diagonals remain
the source for the outer pieces. No skin is hidden to obtain clearance.

Each broad panel has its own finite-thickness edge, turned lap relief,
integrated facing and separate shaped hem. Alternating subtle weave directions
help distinguish neighbouring sewn pieces without changing the green palette.
The broad panels stop at nominal Z84.0 to avoid congesting the narrow belt
root; the lining and narrowed hidden pointed-piece roots still tuck beneath the belt. These
are garment-construction changes through the existing owner, not a second
cloth or rig system.

Art values are centralized in
[the V13 profile](../../../../tools/body_assets/dark_seducer_frame_fit_v13.json).
BODY6bf1, the head,39-bone rig, upper armor, boots and their original materials
remain frozen against V12. Historical V12 assets/profile are preserved. No
gameplay/balance, installed resource, dependency, save/migration, commit or
archive change is implied by this authoring version.

## Verification and limits

TESTED / final bounded readback: six saved scenes, rest/selected-pose coverage,
five-pose frozen guard, complete source mappings and material graphs pass.
The guard preserves17 BODY,11 head and222 non-skirt armor objects and the
actual39-bone rig against V12 with coordinate difference0.0. T/A/cast full
construction passes: zero BODY/cloth/arm/belt/plate and outer-lap crossings,
four attachments and142 complete binding/map records per pose. All actual
front/inner shell pairs, including corners, are checked against1.1 times nominal
wall thickness. Separate1024 opposite-face probes measure actual closed shells;
their measured distances are not a claim of uniform signed wall thickness.
The regenerated stride has zero Hip-to-BODY/arm and new-garment-to-BODY/arm
crossings. Preserve this positive check separately from its moving-cloth FAIL.
Seven geometry/source/material-assignment regression suites and eleven
body-input negative cases pass. Retain53 raw views,14 sheets and7 editable scenes.

TESTED FAIL / KNOWN ISSUE: full stride/sit textile contact and moving waistband
fit remain. Seated outer-panel laps and four attachments also fail. Overall
construction deliberately remains FAIL. A standing-pose pass does not certify
motion. Cloth folds remain simpler than the drawings. Native NIF/KF/DQ/material
parity and baked game maps remain
UNTESTED; Blender material appearance is not proof of native rendering.

Final receipts use these separate scopes:

- [Saved scene/input readback](scene_verification.json)
- [Rest fit/coverage](geometry_fit_review.json)
- [Selected moving-cloth probes](pose_cloth_fit_review.json)
- [Full garment contacts, nesting, attachments and shell pairs](skirt_construction_review.json)
- [Frozen BODY/head/rig/non-skirt comparison](skirt_revision_review.json)
- [Material graphs and negative controls](material_graph_review.json)
- [Actual opposite-face plate thickness](plate_thickness_review.json)
- [Full source fields/diagonals and negative controls](source_binding_regression.json)
- [Actual waistband and real-hole controls](waist_probe_regression.json)
- [Strict triangle-ray controls](strict_ray_regression.json)
- [Measured cut-hem coverage controls](hem_scope_regression.json)
- [Every-vertex shell/corner controls](shell_offset_regression.json)
- [Actual steel-crown/silver-wall assignment controls](plate_finish_regression.json)
- [Actual panel laps and real pierced-neighbour control](panel_lap_regression.json)
- [Eleven body-input controls](body_input_regression.json)
- [Real render review](fabric_visual_review.json)
- [Image recipe](comparison_recipe.json)

The every-vertex shell gate includes acute corners; separate opposite-face
rays measure a different property. Source-map, strict-ray and measured-hem
coverage controls retain the existing acceptance rules. Full moving contact,
native delivery and visual resemblance must be reported separately.

Reproduction uses the explicit V13 profile and existing authoring commands in
[Development](../../../DEVELOPMENT.md).

Final profile SHA256:
`b75d074e92e0e58d06b1814f1e7b65ce9ad8555a2b72d6d8a2b79a9490b6f4d4`.
Renderer SHA256:
`8d90d5a122f58ae86a71e30bff3fcc8d6dcdcdc9e57667645b55066288093935`.
The V13 default was activated before the final build; historical commands pass
their profiles explicitly. Existing acceptance thresholds remain unchanged.
