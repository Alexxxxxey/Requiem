# Dark Seducer V5 — shorter neck / укороченная шея

DECIDED / IMPLEMENTED authoring candidate. Saved-body/rest/cloth and independent
neck/rig/head-pose checks TESTED in their bounded scopes. Native OpenMW delivery,
all-motion clearance and final user art acceptance remain UNTESTED.

Открыть [полную модель](armor_full_body_view.blend) или
[голову без шлема](head_review.blend) в Blender.

- [Длина шеи до и после, крупно](neck_length_before_after.png)
- [Полная фигура до и после](proportions_before_after.png)
- [Профиль головы и шеи](neck_profile_before_after.png)
- [Голова с четырёх сторон](head_turnaround.png)
- [В доспехах](armor_turnaround.png)
- [Наклоны и повороты головы](neck_head_poses.png)

## What changed

The user finds V4 still too long-necked and approves a further15–20% visible
neck reduction while keeping its head size. The frozen6158 body remains the
historical parent; V5 consumes a separate [bounded neck derivative](../../bodies/female_fit_v1/robert_neck_study_v1/README.md)
through the existing shared body owner. Current body SHA is
`6bf1ebd587b090ed6670e70a9adbd808d02eacd76a64f4d8dc907c03eb19c8cd`.

The same smooth Z field shortens both overlapping BODY neck regions above
the fixed shoulder base. Upper cap and whole head move down1.5 native units,
about18% of the prior visible shoulder-to-chin span. All other body positions,
UVs, full weights, bind transforms and the standard skeleton remain unchanged.
Head scale stays8.5/8.5/8.5, with the same facial foundation, eyes, colors and
helmet design. This does not infer realistic anatomy from a head-count ratio.

The head's own protected throat/nape fit extends slightly6.30→6.35 for the new
outgoing BODY tangent. Face/anterior jaw and upper skull are translated only;
the agreed fit-support union is explicitly excluded from the rigid-face test.
No new posterior sculpt or broad body reconstruction.

Collar lower edge stays115.4; upper edge122.4→120.9 follows the shorter neck,
preserving its connection to the cuirass. Helmet/frontal locks follow the
head; long hair starts follow it and fade into the previous shoulder-relative
lower paths. Root clearance−0.04 and existing buried-root definition remain.
Б4 coverage, dark-grey metal/dark-green skirt and all other armor stay unchanged.

## Evidence and limits

[Build report](armor_study_report.json) pins the current profile, body and
renderer. [Body input verification](../../bodies/female_fit_v1/robert_neck_study_v1/body_input_verification.json)
independently bounds the588-position exception. The [scene readback](scene_verification.json),
[rest coverage](geometry_fit_review.json) and [posed cloth](pose_cloth_fit_review.json)
PASS their same bounded scopes; unchanged regions are verified rather than
assumed from matching screenshots.

[Neck/rig/face audit](neck_geometric_audit.json) compares the actual39-bone
rest rig against pinned V4 and verifies translation-only protected face/skull.
The body exception changes no rest matrices or weights. Shared Neck/Chest0
vertices remain coincident and cap translation is uniform. Final maximum
sampled seam tangent19.183°, median3.692°, without relaxing the old20° limit.
The separate [four actual Head poses](neck_pose_diagnostic.json) retain sampled
attachment drift≤6.99e−6; unsigned collar minima are0.695/0.571/0.455/0.455
native. Those are samples, not complete swept collision or native animation.

Actual [neutral measurements](proportion_review/measurements.json) and
[image recipe](comparison_recipe.json) retain the V4 cameras, scale and crops.
The15 sheets use real mesh renders, uniform display resizing and labels only;
there is no redrawn silhouette. Head size and shoulder positions are preserved.
Use the focused neck-length comparison for the specific complaint, not the
whole-body head-count as artistic approval.

[Upper hair](upper_hair_actual_check.json) reports zero exposed-skin and zero
crossings with all20 helmet meshes.2312 expected buried-root candidate hits
are confined to the cap/two first thin strips, maximum0.457666 native; these
are recorded rather than claimed as zero skin intersections. All35 caps are
[inside the scalp](hair_root_gap_review.json).
[Lower hair in five saved poses](hair_drape_actual_check.json) has minimum
sampled posterior gap0.219985 and no detected crossings; the
[evaluated crown](crown_clearance_review.json) has radial gap≥0.173051.
[Four static plus eight Head-pose images](helmet_collar_visual_review.json)
were inspected with no evident new collar/jaw or hair-over-metal issue.
The four executed read-only helpers live in [reproduce_checks](reproduce_checks/),
with hashes pinned to the receipts. This is not native hair simulation or
all-motion contact acceptance.

## Reproduce

Use [the current development commands](../../../DEVELOPMENT.md#dark-seducer-concept-fit-and-head-on-minimal-robert--2026-11-19).
The existing renderer now defaults to V7; reproduce this historical V5 by
passing [V5 art settings](../../../../tools/body_assets/dark_seducer_frame_fit_v5.json)
explicitly. The [neutral helper](proportion_review/reproduce_measurements.py)
accepts `--scene`, `--profile` and `--output`, checks the saved scene hash and
never saves it. Generate its two images/measurements before composing sheets.

KNOWN ISSUE / unfinished: overlapping head/BODY rings are not welded production
topology; a small bare edge/under-jaw fold can remain. Hair/materials are still
authoring studies. Full native deformation, equipment/hair contact, final maps
and facial/neck binding remain UNTESTED. No new NIF, installed race/creature/
global replacement, gameplay/balance change, migration or save-format change.

[Historical V4](../frame_fit_v4/README.md) remains preserved and artistically
unaccepted for its neck length. V5 itself awaits user art review.
