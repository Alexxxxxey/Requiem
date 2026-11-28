# Dark Seducer V27 — marked rear junction correction

2026-11-24. **DECIDED cut / IMPLEMENTED in the V27 authoring profile.** The user
identified two discrepancies in V26 against the selected
[leather V2 drawing](../cuirass_construction_v1/leather_foundation_v2.png).
The shoulder flares above the upper buckle, and the side panel tapers the
wrong way at the lower buckle. V26's measurements apply to that revision.

[Open the editable model from the back](leather_back_view.blend)
or [inspect the full assembly](armor_full_body_view.blend).
[Compare the upper shoulder and buckle](review/rear_junction_upper_comparison.png)
or [the lower side panel and strap](review/rear_junction_lower_comparison.png).

![Leather V2 drawing, V26, and V27 at the five marked views](review/rear_junction_concept_before_after.png)

## Changes to the rear leather

- The rear shoulder cap narrows toward the neck. The upper frames and their
  leather seats sit higher, shortening the transition into the shoulder straps.
  Each upper frame and its pin rotate together with the strap. This keeps the
  crossbars perpendicular to the strap centreline and the buckle square.
- The side panel slopes down from the armhole toward the rear frame. The
  horizontal belt enters from the side, and the panel hem turns under the
  frame. The central belt and the straight section of the main hem are
  measured separately from this curved return.
- The final cut lowers the horizontal belt and both side frames together by
  0.55 native units from trial 04 to clear the moving arm in stride. Each side
  frame still sits 0.6 units above the central buckle on its diagonal strap.

The existing cuirass owner, frozen BODY/head/rig/Hair/other armor and V25
breast-fit authority remain. Own small frame rings use an existing axial bone
rigidly; no new skeleton or body changes. Local own leather seats follow that
same axial bone so metal is supported instead of stretching with arm weights.
The lower band retains its independently reconstructed original axial donor.
The builder now defaults to the [V27 art profile](../../../../tools/body_assets/dark_seducer_frame_fit_v27.json).

Boundary vertices anchor the junctions where a straight hem starts to curve.
The builder can change the internal diagonal of a concave clipped quad when
both replacement faces point outward and agree with neighbouring normals.
The front fillet uses the same positive-face constraint.

## Authoring evidence

The [build record](build_arguments.json) lists the command, inputs and hashes
for six saved scenes. The [back-view readback](back_view_receipt.json)
confirmed the A-pose mesh, materials, weights and rig pose, with all 35 cuirass
objects visible in the rear orthographic viewport. The [shared scene
reader](scene_verification.json) passed the body, armor, pose and rest-coverage
checks on all six final assemblies.

**TESTED in Blender.** The [focused reader](leather_foundation_fit_review.json)
found zero garment/body, garment/head and frame/leather crossings and zero
opposing main-sheet facets in five saved poses (T, A, cast, stride and sit).
All four head positions and 14 rear witness stations passed. Across the 4,420
front samples shared with V26, the median change in inner gap was zero, the
maximum absolute change was 0.018888 native units and the largest final gap
was 0.160808 units. [Compact measurements](qa_summary.json).

The [trial 04 lower detail](trial_04/lower.png) shows the earlier belt height.
The [12-view render record](review/cuirass_review.json) uses the V27 cuirass
profile on the V26 A-pose assembly. The [five comparisons](review/rear_junction_comparison_recipe.json)
record the reference crops and corresponding model views.

The [repeated visual inspection](visual_review.json) found both upper frames
read as rotated squares from the rear. In the oblique view their tilt remains
steeper than drawn. The side panel is shallower and its upper edge slopes
more gently. A small notch and a faceted stitch remain beside the lower frame.

The [side-panel comparison with the arm raised](review/side_panel_recheck.png)
pairs the V2 three-quarter view with the saved V27 A pose, and the V2
construction detail with a fresh render of the saved T pose. Raising the arm
reveals a narrow leather band under the armhole. In the drawn three-quarter
view the hem rises from the flank to the buckle. V27 curves down under the
buckle, as in the drawn construction detail. Both drawings show a deeper
side panel than V27.

Actual render comparisons allow crop/uniform scale/labels only, without
repainting or hiding BODY/main leather. Native/KF/swept animation, OpenMW
materials/export, working buckle/cloth physics and final user acceptance
remain **UNTESTED**. Inherited lower-garment movement issues remain separate.
No external dependency, gameplay balance, save format or installed game changes.
