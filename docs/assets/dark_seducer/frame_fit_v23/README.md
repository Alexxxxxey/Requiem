# Dark Seducer V23 — leather foundation alone

**Subsequent user correction:** the upper armhole has a visible inward bite
and protruding tongue on both shoulders. The earlier visual assessment missed
this defect; its shoulder verdict is superseded. Numerical receipts below
remain historical contact/source evidence, not proof of a correct contour.
The correction is tracked in [V24](../frame_fit_v24/README.md).

2026-11-22. **DECIDED / IMPLEMENTED authoring model.**
The user selected the leather foundation V2 drawing as the next modeling
reference and requested the foundation alone, compared carefully from all
sides. Steel armor and pauldrons are deferred.

[Open the editable leather-focused Blender model](leather_foundation_view.blend).
Other armor and hair are hidden in this presentation copy. The complete
body remains available for inspection; no source body geometry was repainted
or reshaped. The six ordinary pose scenes retain their original visibility.

![Actual model compared with the drawing](review/leather_foundation_front_profile_back.png)

- [Front three-quarter, left profile and rear three-quarter](review/leather_foundation_oblique_views.png).
- [Armhole/shoulder, collar and lower fastening details](review/leather_foundation_detail_comparison.png).
- [Accepted 2D foundation V2](../cuirass_construction_v1/leather_foundation_v2.png).

## Construction

The existing cuirass owner has an explicit leather-only stage. One connected
garment forms the opaque front, both shoulders, split standing collar, rear
yoke, side supports and horizontal back strap. Five real openings are cut
from the source-derived surface before physical leather thickness is added.
The protected Robert torso provides skin weights by independently verifiable
nearest-triangle barycentric transfer. No alternate skeleton or body morph
is introduced.

The garment is cut from subdivided actual torso triangles. A horizontal
cylindrical chart was rejected because it folds on the flat shoulder.
Garment-only coincident vertices are welded to close tiny source seam gaps;
the source BODY is unchanged. Bounded positive-neighbor fairing restores
outward clearance. A smooth front-body height envelope gives the leather
some tension across breast relief instead of copying sharp local skin detail.
The shoulder edge has a smaller local gap. Turned edges, fine stitching,
continuous construction seams and five small buckles use three Cuirass-owned
material variants through the existing leather/steel shader owners.

Current art settings are centralized in
`tools/body_assets/dark_seducer_frame_fit_v23.json`: leather thickness0.18,
ordinary gap0.38, restored ordinary minimum0.29, shoulder gap0.17/minimum0.14,
collar top119.4 native units. These are authoring settings, not gameplay
balance. Source BODY JSON remains pinned to `6bf1ebd5…`.

## Comparison and remaining differences

The nine actual views are compared with the six concept directions and three
close-ups using crop, uniform scale and labels only. The compositor records
camera positions, source hashes and every temporarily hidden object. It
does not mirror or warp the model, hide BODY/Cuirass, or paint a better shape
over the render. The drawing is not a calibrated orthographic projection;
the preserved body and poses differ from the illustrated figure.

The continuous front, paired lower scallops/central V, standing split collar,
opaque coverage, open back, narrower side supports and straight lower back
strap now follow the drawing's construction. The leather's front tension and
connected seam paths were refined after comparing the actual views.

**KNOWN ISSUE: the side armhole remains deeper than V2.** Raising the side
panel closer to the illustrated cut was tested as a separate candidate and
rejected: the actual preserved torso/upper-arm envelope intersects that
panel in T/A/stride. The clean final cut retains arm clearance. It is not an
exact six-view match, and the side discrepancy is not treated as an approved
design change. The rear opening's upper arch is also more angular at its
center; stitching/buckle details are simpler than the painting. Body frame,
bust projection and posture are preserved rather than warped to the drawing.
Procedural leather grain is more uniform than the painted material, especially
in extreme close-ups. These are visible prototype limits, not a final art pass.

## Verification

**TESTED: both final formal readers PASS.** All six ordinary stored scenes
preserve17 BODY meshes,11 head objects,260 other armor objects,35 Hair objects
and the39-bone rig exactly against V21: protected coordinate/matrix delta0.0.
There are26 Cuirass objects and zero pauldrons in each scene. The presentation
viewer is separate and is not included in the six-scene visibility claim.

T/A/cast/stride/sit each have zero raw/visible BODY/head transverse crossings.
Four whole-foundation Head cases also have zero crossings. All23,190 required
coverage witnesses pass. The main garment is one connected surface with five
openings before thickness; its evaluated physical shell closes correctly.
Source skin-transfer error is at most2.98e-8; full bindings, exclusive material
variants and negative controls pass. Across the stored set,3,876,744 evaluated
vertices have zero nonfinite positions/normals. Steel-gap and Coons checks
are explicitly inapplicable to this leather stage. Pinned inputs are unchanged.
The root and an independent reviewer inspected the nine final images and
three comparison sheets; their art verdict remains a reviewable prototype,
with the deeper armhole and other differences above explicitly unresolved.

Final verification results are recorded in the linked receipts, independently
of artistic acceptance. User acceptance, swept/native animation, production
retopology/export and OpenMW rendering remain **UNTESTED**.

- [Saved-scene/source/bindings verification](scene_verification.json).
- [Focused five-pose foundation QA](leather_foundation_fit_review.json).
- [Actual render and camera provenance](review/cuirass_review.json).
- [Comparison crops and image hashes](review/leather_foundation_comparison_recipe.json).
- [Personally inspected final images and art limits](visual_review.json).
- [Exact build arguments and source hashes](build_arguments.json).

The existing lower-garment stride/sit failures remain **KNOWN ISSUE**. Their
geometry is preserved here, not retested or repaired by this leather task.
See the [V20 motion limits](../frame_fit_v20/README.md).
No installed resources, game records, external dependencies, gameplay,
balance, save formats or migrations were changed. No archive or commit was
requested. Robert/Moranar source credits remain applicable.

## Reproduction

Use the existing focused renderer with the V21 A scene and V23 profile,
`--rebuild-cuirass --leather-foundation --isolate-foundation` and
`--save-pose-set` into this versioned study. The constructor uses frozen
BODY arrays without changing source rig pose channels. The six saved scenes
are CU-only replacements, not regenerated copies of lower armor or hair.
The separate presentation viewer hides non-Cuirass armor only for inspection.
The ordinary renderer default is V23.

Run the existing `tools/check_dark_seducer_cuirass.py` with this study/profile
and V21 as the before study/profile, plus
`tools/verify_requiem_body_scene.py --armor-study-dir … --armor-profile …`.
Both read the stored six-scene set. The foundation stage checks its own
leather surfaces and bindings; steel-gap/Coons tests explicitly do not apply.
The next step is user review of this foundation and its side cut before steel.
