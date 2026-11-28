# Whole-body anatomy study2 / Общая форма тела

2026-11-18 — IMPLEMENTED STUDY / bounded checks and visual views TESTED.
Selected Body3 remains the goal; no final anatomical/user/native acceptance.

RU: Исправлены переход спины к талии, форма таза и ягодиц, резкий уступ под
ягодицами и чрезмерная выпуклость икр. Колени сохранены наполненными, переход
к бедру смягчён. Объём груди пока не создавался. Плечи/подмышки получили
ограниченную правку, но угловатые суставные стыки ещё видны. Голова — заглушка.
В игру эта версия пока не перенесена.

EN: Refined back/waist transition, glute projection and glute-to-thigh surface,
calf bulge and knee/thigh bridge. Breast volume remains absent. Shoulder/root
correction is bounded: angular armpit/part joints remain. Head is a proxy.
No final anatomy acceptance or native installation is claimed.

- **[Open complete model in Blender](anatomy_full_body_view.blend)** — new
  convenient T-pose file, helpers hidden only in viewport; original study1/user
  scene preserved. [Copy/provenance receipt](viewer_receipt.json).
- [Back/profile before and after](anatomy_before_after.png),
  [T-pose before and after](anatomy_t_pose_before_after.png).
  Actual 3D renders, matching light/cameras/material/scale; uniform layout only,
  no generated image or anatomy retouch. [Composition recipe](anatomy_comparison_recipe.json).
- [T-pose scene](after/anatomy_t_pose.blend), [A-pose scene](after/anatomy_a_pose.blend),
  [eight current views and pose checks](after/anatomy_study_report.json).
  A-pose is weighted Blender authoring deformation, not native game motion.
  T-profile alone hides nearest arm for visibility, equally before/after.
- [Canonical body data](body.json), [central authoring profile](../../../../../tools/body_assets/female_fit_anatomy_study_v2.json),
  [same study builder](../../../../../tools/build_requiem_ribcage_study.py),
  [three focused asset suites](../../../../../tools/test_requiem_anatomy_study.py).
- [Geometry/chart measurements](geometry_review.json), [verification](asset_verification.json).
  Whole-body field's sampled determinant minimum0.78853 is a separate claim
  from posterior/anterior surface projections.642 anterior triangles and124
  unique posterior faces have consistent chart orientation/zero strict overlaps.
  Original12 duplicate posterior triangles are omitted only from overlap review,
  not deleted. Source topology/UV/weights/bones/bind remain unchanged.

The black under-butt shelf was traced using culling-correct part-ID and flat
facet probes to the actual UpperLeg surface. It was not an exposed closure cap
or disconnected Groin seam. A shared posterior surface reconstructs that steep
region; the underlying geometric repair removes the shelf in back/profile
closeups and whole-body T/A views. A small inner glute crease remains.
The patch's frozen measured exterior gate uses [first-pass reference body](first_pass_reference/body.json)
SHA2565ea085ac9796daadc0979a539f1e92f6eaa2fdbb0cbe4d144864c28bec62275f.
That earlier incomplete pass is provenance, not the final model.

KNOWN ISSUE: broad shoulder web, anterior root dimple and angular A-pose
armpit wedges remain. Fixed native pivots and source part weights have not
been refitted; rest seam coincidence alone does not prove posed overlap.
Further joint/weight work must preserve source transparency and be reviewed
in real poses rather than hidden by normal blending. Final neck/head/skin,
all motion/combat/casting/furniture/clothing/armor and user anatomy acceptance
remain UNTESTED. Robert/Moranar credits remain applicable. No native NIF,
engine/dependency/game profile/balance/save changes. The optional test race
still uses rejectedR8. [Current body state](../README.md).
