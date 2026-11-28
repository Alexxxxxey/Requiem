# Dark Seducer V24 — rounded upper armhole correction

Historical shoulder correction; the [current V25 model](../frame_fit_v25/README.md)
retains it and additionally follows the BODY breast surface more closely.

2026-11-22. **DECIDED / IMPLEMENTED local shoulder correction.**
The user identified an inward bite and projecting tongue at the upper
armhole on both shoulders. These were real contour defects missed in the
V23 visual assessment, not an intended part of the selected leather design.
V23's contact/source receipts remain historical evidence; its earlier
shoulder art verdict is superseded.

[Editable corrected leather model](leather_foundation_view.blend) ·
[Matched before/after high views](review/shoulder_contour_before_after.png).

![Actual upper-armhole correction](review/shoulder_contour_before_after.png)

## Correction and inspection

The angular cut used on the torso was unsuitable for the flat shoulder:
it intersected the outer shoulder limit and made the edge dive inward, then
reverse outward. A single physical rounded crown now owns the upper contour.
The short front join is rounded by positive arc-length filtering with one
global displacement bound and local harmonic continuation into the garment.
The source-body clearance is restored before transferring the original skin
weights and rebuilding the hem/stitches. No new armor layer or patch covers
the error. Main-body positions and the rig remain protected.

Art settings are centralized in `tools/body_assets/dark_seducer_frame_fit_v24.json`:
upper transition Z110.8–111.4, physical crown Y radius12, join sigma0.55,
maximum boundary displacement0.10 native with five interior support rings.
Existing material/clearance/thickness settings and lower armhole design are
retained. A before/after face-normal guard rejects newly inverted faces.

The review adds actual high-right, high-left and top-front shoulder views to
the previous six directions and three close-ups. The before images load V23
read-only with identical cameras; comparisons use crop, uniform scale and
labels only. Hair/other armor are hidden for presentation, while BODY and
the leather remain visible. The marked inward notch and outward tongue are
the local acceptance target. A small smooth change in curvature is allowed;
no local PASS is promoted to exact whole-concept or production acceptance.

Final art and fit evidence:

- [Ordinary six-direction comparison](review/leather_foundation_front_profile_back.png).
- [Other three directions](review/leather_foundation_oblique_views.png).
- [Three detail pairs](review/leather_foundation_detail_comparison.png).
- [High-view comparison provenance](review/shoulder_contour_comparison_recipe.json).
- [Actual render provenance](review/cuirass_review.json).
- [Focused foundation fit](leather_foundation_fit_review.json).
- [Saved-scene/source verification](scene_verification.json).
- [Final visual inspection](visual_review.json).
- [Build arguments and hashes](build_arguments.json).

## Retained limits

The lower side armhole remains deeper than the selected V2 drawing. A higher
side infill was rejected in V23 because of arm intersections; V24 does not
reintroduce it. The preserved body gives a fuller bust and different posture.
Leather grain, strap-end/buckle construction and some other contours remain
prototype details. Native/swept animation, export, OpenMW materials and final
user art acceptance remain **UNTESTED**. Existing lower-garment movement issues
are unchanged. See the [V23 scope and limits](../frame_fit_v23/README.md).

No game installation, third-party assets, gameplay balance or save formats
changed. The new study replaces only Cuirass in six protected V23 scenes and
has a separate presentation viewer. No archive or commit was requested.
