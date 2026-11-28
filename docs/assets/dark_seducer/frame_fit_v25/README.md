# Dark Seducer V25 — close-fitting leather foundation

Historical breast-fit stage; [current V26](../frame_fit_v26/README.md) retains
this fit and refines the exposed back construction.

2026-11-23. **DECIDED / IMPLEMENTED.** The user asks the leather cuirass to
repeat the actual breast shape as closely as possible. This supersedes the
previous smooth front-envelope drape in that region. The selected V2 still
supplies the construction; it is not a calibrated projection of the BODY.
Steel remains deferred until this leather foundation is reviewed.

[Open the editable leather model](leather_foundation_view.blend) ·
[Full assembly](armor_full_body_view.blend) ·
[Five stored poses](armor_study_report.json).

![Actual matched breast fit before/after](review/breast_fit_before_after.png)

## Shape and preservation

The existing cuirass constructor retains the frozen torso anchors and source
normals and places the breast-region leather midsurface0.16native away from
those anchors. Existing physical thickness remains0.18native. Smooth spatial
transitions preserve the rounded V24 upper armholes; skin weights, hems and
stitches are regenerated from the final physical surface. BODY, head, rig,
Hair and every other armor part remain protected. No body sculpture is hidden
behind a fit change.

V24 also fixes the real shoulder bite and projecting tongue reported by the
user. The older V23 visual assessment missed that defect; its numerical
receipts did not prove the contour correct. See the
[V23→V24 shoulder correction](../frame_fit_v24/review/shoulder_contour_before_after.png)
and the [V24→V25 preservation comparison](review/shoulder_contour_before_after.png).

A rejected intermediate V25 trial retained the old breast-envelope stage
outside the fit mask. Its large lateral differential created38 raw folded
facet pairs despite passing closure/contact checks. That envelope stage is
removed from V25. The focused final checker additionally gates the actual
raw main sheet at the existing area and adjacent-normal thresholds. No
threshold was relaxed to pass the new garment.

## Actual review and evidence

**TESTED bounded: both final readers PASS.** Six saved assemblies preserve
17 BODY meshes,11 head objects,260 other armor objects,35 Hair objects and
the39-bone rig exactly against V24. Five foundation poses and four Head cases
have zero measured BODY/head crossings. All23,190 required coverage witnesses
pass. The actual raw main sheet has no degenerate faces, winding errors,
nonmanifold edges or opposite-normal pairs at the unchanged thresholds.

On the **same4,420 actual rest-T BODY witnesses**, inner front (+Y) gap:

| Measurement | V24 | V25 |
|---|---:|---:|
| Median, native |0.860908|0.088858|
| 95th percentile, native |1.612051|0.117944|
| Maximum, native |2.143280|0.161917|

At the scene scale, the current directional median is about1.11mm and maximum
2.02mm. All witnesses pass the declared0.5native limit; missing, ambiguous and
behind-body samples are0. Five posed fit checks also pass. This is a front-axis
inner-surface measurement within the declared breast ROI, not a whole-garment
nearest-distance or physical cloth claim. See [compact QA summary](qa_summary.json).

- [Front/profile/back against selected drawing](review/leather_foundation_front_profile_back.png).
- [Other three directions against drawing](review/leather_foundation_oblique_views.png).
- [Construction close-ups](review/leather_foundation_detail_comparison.png).
- [Breast before/after provenance](review/breast_fit_comparison_recipe.json).
- [Actual twelve-view render receipt](review/cuirass_review.json).
- [Saved-scene/source verification](scene_verification.json).
- [Focused geometry/pose/inner-fit checks](leather_foundation_fit_review.json).
- [Final visual inspection](visual_review.json).
- [Build arguments and hashes](build_arguments.json).

Images compare the actual model through matched cameras using crop, uniform
scale and labels only. Other armor/Hair are hidden for the leather-focused
presentation. BODY remains visible. This is bounded authoring review, not
final user art approval or physical leather simulation.

## Retained limits

Close conformance also reproduces the source BODY's small breast relief.
The lower side armhole remains deeper than V2: higher infill previously
intersected the actual upper arm and is not reintroduced. Back/collar shapes,
leather grain, fasteners and other details still have prototype differences
from the drawings. Continuous animation, native/KF export, OpenMW material
appearance and final user acceptance remain **UNTESTED**. Existing lower-armor
stride/sit failures remain **KNOWN ISSUE**. No whole-armor motion PASS is claimed.

No installed game, third-party dependency, gameplay balance, save schema,
archive or commit changes. The six actual saved scenes replace only Cuirass;
`leather_foundation_view.blend` is a separate presentation copy.
