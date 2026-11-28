# Dark Seducer V28 — cuirass silhouette

2026-11-25. **DECIDED / IMPLEMENTED.** The selected V2 leather drawing sets
the overall cut. The front hem forms two arches. The low point on each side
sits close to the height of the central tip. From there, the hem rises to the
belt across the open back. The collar slopes from the nape to the front split.

[Open the editable cuirass in Blender](leather_foundation_view.blend) ·
[Open the complete character](armor_full_body_view.blend)

![V2 drawing, V27 and V28 from four angles](review/cuirass_shape_comparison.png)

![V27 and V28 on the complete character](review/cuirass_full_figure_comparison.png)

At a figure height of about 235 pixels, the longer dark flanks and the front
arches remain visible. The overall difference is modest at this distance.
The most visible remaining difference from the drawing is across the chest.
V2 describes a smoother continuous surface. The model follows the two
volumes of the frozen Robert torso, as requested for V25.
[Drawing](../cuirass_construction_v1/leather_foundation_v2.png) ·
[Comparison cameras and image sources](review/cuirass_shape_comparison_receipt.json)

## Measurements on the saved A pose

| Leather contour, in native model units | V27 | V28 |
| --- | ---: | ---: |
| Front center tip, height | 95.51 | 95.51 |
| Front arch at 28°, height | 97.50 | 97.51 |
| Side hem directly under the arm, height | 98.89 | 95.01 |
| Leather from hem to armhole at that side | 2.38 | 6.27 |
| Center of the rear hem, height | 98.45 | 98.45 |
| Collar rise from front rim to nape | 0.00 | 1.76 |

The saved T pose also shows the deeper flank. Its height under the arm
increases from 1.97 to 5.80. The front collar measurement samples the rim
25° from center to clear the split in both versions.
[Measurements on both saved poses](silhouette_measurements.json)

The [V28 art profile](../../../../tools/body_assets/dark_seducer_frame_fit_v28.json)
sets the hem, the rear return and the lowered front collar. The existing
cuirass builder applies the collar cut to the fitted mesh. The openings,
fittings and chest fit use the same construction as V27.
[Build inputs and six output scenes](build_arguments.json) ·
[Editable viewer readback](viewer_receipt.json) ·
[Seven rendered model views](review/cuirass_review.json)

**TESTED in Blender.** Six saved assemblies passed the independent body
and armor readback. The five garment poses and four head positions had
zero measured garment/body and garment/head intersections. All 14 rear
opening and support probes passed. Across 4,420 paired chest samples,
the median gap change from V27 was zero and the maximum absolute change
was 0.00002003 native units. **UNTESTED** in OpenMW and in continuous
animation. Final visual acceptance is pending.
[Compact fit results](qa_summary.json) · [Shared scene checks](scene_verification.json) ·
[Focused garment checks](leather_foundation_fit_review.json)
