# Dark Seducer V29 — leather cuirass with the arms raised

2026-11-25. **IMPLEMENTED** in the V29 authoring model. The original
[leather V2 drawing](../cuirass_construction_v1/leather_foundation_v2.png)
defines the garment. Two new 2D sketches show how that cut might look with
the arms extended and raised. The two model columns are actual Blender
renders with matched cameras and poses.

[Open the interactive arm-pose viewer in Blender](review/arm_pose_viewer.blend).
Orbit the character and scrub from frame 1 (T pose) to frame 25 (arms raised).
Only the two upper arms are keyed. Frames 1, 7, 13, 19 and 25 were reopened
and checked for intersections between the cuirass and the body and head,
and between the frames and leather. Each returned zero.
[Viewer readback and wrist elevations](review/arm_pose_viewer.json)

![Front silhouette in both poses](review/cuirass_raised_comparison_front.png)

![Rear three-quarter silhouette in both poses](review/cuirass_raised_comparison_rear_oblique.png)

The main change is visible across the front. The outside of the leather
spans the hollow at the sternum and curves into the ribcage. Its inside
still follows the underlying torso. The central tip, twin hem arches and
sloping collar retain their V28 proportions. Under the arm, the flank closes
slightly higher and meets the rear support with a short rounded return.
The support follows the arm less as it rises. The raised rear three-quarter
view still shows more bare flank than the drawing. Trial cuts with more
coverage crossed the frozen upper arm in stride.

[Full front T pose](review/t_pose/front.png) ·
[Full raised pose from both sides](review/raised_arms/raised_arms.png) ·
[Editable A-pose cuirass](leather_foundation_view.blend)

The two independent costume sketches were made with built-in ImageGen.
V2 supplied the costume design. Two V28 Blender views per pose supplied
the limb directions and cameras. The front is orthographic and the back is
seen at three quarters. Figure proportions in the sketches are approximate.
[T-pose concept](review/concept_t_pose.png) ·
[Raised-arm concept](review/concept_raised_arms.png) ·
[Generation prompts](review/concept_prompts.json) ·
[Comparison scale and crops](review/cuirass_raised_comparison_receipt.json)

## Geometry and verification

| Native model units | V28 | V29 |
| --- | ---: | ---: |
| Outer chest hollow at height 104, T pose | 2.505 | 0.670 |
| Inner chest hollow at the same section | 2.509 | 2.509 |
| Leather height directly under the arm, T pose | 5.795 | 6.282 |
| Leather height directly under the arm, raised pose | 5.883 | 6.379 |
| Width of rear opening at height 106, raised pose | 14.233 | 13.523 |

The chest measurement is the difference in forward depth between the sternum
and the crest of the panel in the same horizontal slice. Both walls belong
to one connected leather mesh. The mesh builder forms the outside and fits
the inside before applying the armature. Short triangles along the cut
armhole were merged and retriangulated before forming its edge thickness.
[V29 art profile](../../../../tools/body_assets/dark_seducer_frame_fit_v29.json) ·
[Build record](build_arguments.json)

**TESTED in Blender.** Both independent scene checks passed. Six saved
assemblies retained the protected body, head, hair, rig and other armor.
The five standard body poses, four head positions and the additional raised
pose had zero measured cuirass/body and cuirass/head intersections. The
raised pose puts both wrists 41.99° above horizontal as measured from the
shoulders. The formed front and lining passed separate checks for proper
triangle crossings, overlapping coplanar faces, degeneracy and inner-facing
direction in both T and raised poses. All 4,420 paired chest-fit samples
and all 14 rear witnesses passed. The largest inner chest gap was 0.209.
[Fit and silhouette summary](qa_summary.json) ·
[Raised pose and contacts](review/raised_arms/render_receipt.json) ·
[Shared scene checks](scene_verification.json) ·
[Focused garment checks](leather_foundation_fit_review.json)

**UNTESTED** in OpenMW. These are Blender authoring scenes and sampled poses.
The native armor export, in-game lighting, continuous gameplay motion and
final art acceptance are pending.
