# Dark Seducer V21 — cuirass without pauldrons

**Historical technical assembly.** The user subsequently rejected the cuirass
appearance and requested a leather-first reconstruction. See the
[new 2D construction study](../cuirass_construction_v1/README.md). The numerical
receipts below remain historical test evidence, not artistic acceptance.

2026-11-21. **DECIDED / IMPLEMENTED authoring revision.**
The user requested the cuirass as the next part, modeled and assessed with
the pauldrons removed. The approved B4 design and grey/green palette remain;
pauldrons are omitted from this assembly, not replaced by a new shoulder design.

![Actual cuirass comparison](review/cuirass_concept_comparison.png)

[Complete editable Blender model](armor_full_body_view.blend) ·
[Matched V20 / V21](review/cuirass_before_after.png) ·
[Collar and shoulder construction](review/cuirass_collar_armhole_comparison.png) ·
[Actual open back](review/back.png) · [Actual profile](review/rightprofile.png)

## Construction and reference

The existing `concept_cuirass()` owner now supports a smooth pressed shell,
rounded authored silhouette sections, a genuinely open front collar and
body-supported shoulder bridges anchored to the actual front/rear components.
The collar loft spans the neck/chest seam instead of copying its radial jumps
into false metal folds.
The chest remains fully opaque; abdomen and central back remain open.
The breast leaves are shorter than V20's long neck-to-breast cones. A higher
central underbust arch and lower central V form the separate lower band.
The band shares the backing's lower cut and thickness, its lift fades to zero
at the cut, and its one visible lower hem replaces the duplicate backing cord.
The inner ornaments end inside the band rather than projecting below it.
This is an aligned layered authoring construction, not a welded production mesh.

Rear buckles are fitted point by point to the torso; a central underbust buckle
is present. The lower strap routes below the opaquely posed upper arms.
Inlays land on the evaluated solidified/beveled metal, not a buried midsurface.
Two declared Cuirass-only variants use the existing brushed-metal material
owner: quieter dark-grey steel and clearer silver. All other material settings
retain V20 values. No new texture or third-party asset is introduced.

The shape authority is [original B4](../concept_b4_front_back.png), supported by
[C1 construction](../b4_construction_c1.png) and the
[colour close-ups](../../character_visuals/body3_b4_reference_v1/color/armor_details.png).
C1 contains a partly disassembled shoulder inset, not a full clean turnaround
of the entire cuirass without pauldrons. No such full original image is claimed.
Comparisons contain actual renders with crop/scale/labels only; concept body
proportions and pose differ, so they are not calibrated orthographic overlays.

## Verification and limits

**TESTED: both final post-loft saved-scene and focused checks PASS.**
Six stored scenes preserve17 BODY meshes,11 head objects,260 other armor
objects and the39-bone rig exactly against V20: maximum protected coordinate
and matrix error **0.0**. There are59 Cuirass objects and **0 pauldrons**.
The35 Hair objects retain topology/UV/full bindings/materials/profile;
9 strands refit through the existing obstacle owner, maximum component delta
0.7182201743 native (about9 mm). This is not a new hairstyle or hair-contact proof.

T/A/cast have **0 raw BODY/head transverse crossings**,24,198 directional
coverage witnesses have0 failures, and all8 required physical metal/leather
shells close with consistent orientation and positive volume. Actual opaque
shader ownership, material exclusivity and complete bindings pass. Four Head
cases (nod±15°, yaw±30°) have0 collar/BODY/head crossings. Both negative
controls and all input pins pass. Six scenes contain **3,684,660 evaluated
vertices**, with0 nonfinite vertices or normals. Thin open strap sheets and
cord ends are explicitly listed, not certified as watertight production solids.
The root personally inspected the9 final focused images and3 final sheets
after the loft correction; the receipt records these12 exact hashes.

Current independent receipts:

- [Saved-scene, source, bindings and mesh verification](scene_verification.json).
- [Focused cuirass fit and exact protected geometry](cuirass_fit_review.json).
- [Actual camera/render provenance](review/cuirass_review.json).
- [Comparison sources, crops and hashes](review/cuirass_comparison_recipe.json).
- [Explicitly inspected final images](visual_review.json).

The independent receipts distinguish source/mesh checks, static contacts,
actual visual review and native testing. No generated-image count constitutes
inspection, and no static probe certifies continuous animation or all possible
body contacts. Directional coverage concerns the unchanged central chest,
back and abdomen regions. Proper triangle crossings are separate from tangent
contact or containment without a crossing.

The leaves/scrollwork are still simpler and rounder than the drawn S-leaf
construction. Metal is still smoother/glossier than the drawn finish. There
is a small supported bridge standoff over the clavicle.
These are recorded authoring/art limitations,
not exact-concept or final user acceptance. The previous detached bridges,
multiple lower teeth, jagged back straps and long stray strips were rejected
and corrected during iteration.

The existing lower-garment stride/sit contact failures remain **KNOWN ISSUE**;
this task does not rerun or upgrade their motion verdict. See the
[V20 motion table](../frame_fit_v20/README.md). Exact lower geometry and its
stored-pose preservation are checked independently here. Production skinning,
retopology, native NIF/KF delivery, OpenMW materials/animation and user artistic
acceptance remain **UNTESTED**. No active game/profile or external mod changes.

## Reproduction and scope

[Exact completed build arguments and input hashes](build_arguments.json).
The profile is `tools/body_assets/dark_seducer_frame_fit_v21.json`; it keeps
the pinned BODY JSON `6bf1ebd5…`, head source,39-bone rig and lower armor owner.
The renderer default is V21. Historical profiles retain enabled shoulders
unless they explicitly set `geometry.shoulders.enabled=false`.

The focused checks use `tools/check_dark_seducer_cuirass.py` with this study,
V21 profile and the V20 study/profile as `--before-dir` / `--before-profile`.
Run the existing `tools/verify_requiem_body_scene.py` with `--armor-study-dir`
and `--armor-profile`. Both run in Blender and read the stored scenes.
`tools/render_dark_seducer_cuirass_review.py` loads the actual saved A scene
without rebuilding for the final review; the baseline uses explicit temporary
pauldron removal from read-only V20. The separately labeled profile diagnostic
hides only the nearer arm to expose the side construction.
`tools/body_review_sheets.py --cuirass-study-dir …/review
--cuirass-before-dir …/review_baseline` creates the existing compositor's
three focused comparison sheets.

No balance/gameplay/save-format values, migrations, third-party files,
installation, archive or commit are part of this task. Robert/Moranar body
credits and the retained head provenance remain applicable.
