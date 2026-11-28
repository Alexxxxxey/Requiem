# Dark Seducer V19 — front and rear plate junctions

**User correction, 2026-11-21:** the previous bounded structural review below
missed the direction of curvature in the front neck, rear root and long rear
edge. V19 is historical evidence, not accepted contour conformity. The next
revision must compare the actual bows and inflection, rather than only the
presence of backing, teeth and overlap. Its numerical QA remains valid for
its recorded scope; it does not certify artistic correctness.

2026-11-21. **IMPLEMENTED authoring model.** This revision corrects the two
junctions circled by the user. The comparison was repeated on the final saved
model after the intermediate trials were corrected. Native delivery and user
artistic acceptance remain **UNTESTED**.

![Final local comparison](plate_root_concept_review.png)

[Open the complete model in Blender](armor_full_body_view.blend) ·
[Five-angle before/after](plate_contour_before_after.png) ·
[Whole armor](armor_turnaround.png) · [Stored poses](armor_pose_gallery.png)

## Shape and construction

The lower plate now continues behind the rounded upper nose, with a shallow
front concavity, a short raised tooth and a smooth return across its face.
The rear tooth sits below the upper nose and the backing curves behind it;
the long vertical rear cut is removed. The returns are relief on the existing
lower plate, not a third overlapping scale. Both lower outlines follow the
same body-fitting convex surface as before.

The lower cut uses a pinned, unfolded 101×81 grid; the upper remains 57×49.
Physical-space rim and ornament placement follows the actual outer triangles.
The lower inner wall uses a full analytical 0.40-native offset, about 5 mm.
The unchanged rest-bake subsequently introduces float32 rounding; the wall
guard checks exact construction before that bake and exact saved coordinates
after it. Both upper plates, their trim/ornament, BODY, head, Belt, other armor
and the 39-bone rig remain exactly equal to V17 across all five saved poses.

The existing cloth owner refits the three upper front/rear tabard half-widths
to 2.8/1.35/1.4 at heights 78/81.3/83.8, and outer-panel base lift to 0.12.
All SOURCE correspondence and weights remain required. Lower rolled-rim lift
is −0.025; the physical rim-band lift is 0.005. The global legacy rim settings,
upper geometry, wall thickness, maximum shell factor 1.1 and palette remain
protected. These are authoring settings, not gameplay balance changes.

## Verification and limits

**TESTED: all 11 focused positive receipts pass.**
[The final manifest](qa_receipts_manifest.json) pins each receipt and separately
retains the canonical full-motion failure. SOURCE, chart/wall/projection,
material ownership and original shell/nesting negative controls passed with
their acceptance limits unchanged. The four closed cores contain 21,948 paired
outer/inner vertex measurements; actual offsets range from 0.399996607 to
0.400003068 native after float32 storage/rest-bake.

Final saved construction passes T, A and casting poses with zero hip contacts
against BODY, every cloth layer and arm armor. All five complete metal stacks,
four stride attachment seats, twenty rivet-axis checks and actual Belt
contacts in T/stride pass. Protected geometry/rig coordinate error is 0.0.
All seven saved scenes pass finite geometry/matrix readback: 4,428,088 evaluated
vertices, zero nonfinite scalars.

**Full garment motion remains TESTED FAIL.** Actual current counts are:

| Pose | Hip/BODY | Hip/primary cloth | Hip/all cloth | Other unresolved checks |
|---|---:|---:|---:|---|
| T / A / cast | 0 | 0 | 0 | None in the bounded construction checks |
| Stride | 0 | 3,234 | 7,788 | Waist; attachment/lining 12 |
| Sit | 1,289 | 7,234 | 15,644 | New garment/BODY 1,545; lining/BODY 678; attachment/lining 12,007; panel laps 1,759; waist and four attachment distances |

These are actual triangle-pair counts on the denser V19 mesh, not unchanged
V17 data or directly comparable collision areas. The minimum rivet-axis dot
is approximately 0.94071, above the unchanged 0.85 gate; its seat is not
perfectly perpendicular. No native animation, export or game acceptance is
implied by the protected checks.

The final visual review covers the circled local shape/overlap in five actual
matched views and close-ups. A slight segmented highlight remains on the
front return at extreme close range; the two silhouette edges are continuous.
Ornament density, overall skirt drape and other armor details still differ
from the drawing. This is not an exact-copy or whole-armor artistic approval.
See [the inspected image receipt](fabric_visual_review.json).

## Reproduce

The current profile is
[`dark_seducer_frame_fit_v19.json`](../../../../tools/body_assets/dark_seducer_frame_fit_v19.json).
The existing renderer and cloth/plate owners are extended, rather than replaced.
SciPy is used only by the offline chart baker; loading the pinned chart in
Blender needs no SciPy. [Exact build arguments](reproduce_checks/build_arguments.json),
[QA instructions](reproduce_checks/README.md),
[raw matched-render receipt](contour_comparison_render_receipt.json) and
[comparison recipe](comparison_recipe.json) retain the final inputs and crops.

The numeric comparison baseline is [V17](../frame_fit_v17/README.md).
[V18](../frame_fit_v18/README.md) remains a rejected historical trial.
No installed resource, dependency, gameplay, save/migration or package changed.
