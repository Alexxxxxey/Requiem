# Waist proportion study4 / Талия и пропорции

2026-11-18 — IMPLEMENTED STUDY; bounded geometry/authoring-pose checks TESTED.
No game/native installation, new breast volume or final anatomy acceptance.

RU: Талия выбранного тела №3 примерно на8.35% уже в минимальном сечении,
с мягким нижним минимумом. Общее поле меняет только X на высоте Z82–102;
это не вертикальный перенос торса. Таз, ноги, руки, веса и скелет сохранены.
Координаты Y/Z каждой вершины остались точными.

EN: Selected Body3 receives a gentle waist refinement, approximately8.35%
narrower at its minimum. One final shared X-only field at nativeZ82–102 acts
after existing surface/shoulder fitting. Every Y/Z coordinate, source rig,
weights, pelvis, legs and hands remain unchanged. Not final character art.

- **[Whole-body Blender viewer](proportion_full_body_view.blend)**;
  [viewer receipt](viewer_receipt.json).
- [Actual waist before/after: front/back/profile](waist_before_after.png),
  [composition recipe](waist_comparison_recipe.json).
- [Current contour over T concept](concept_comparison/overlay_t.png),
  [over original concept](concept_comparison/overlay_original.png),
  [full arm-span comparison](concept_comparison/overlay_t_full_arms.png).
- [Full-body T front](full_body/body_t_front.png),
  [profile](full_body/body_t_profile.png), [back](full_body/body_t_back.png),
  [A front](full_body/body_a_front.png), [back](full_body/body_a_back.png).
- [Actual mesh sections](proportion_measurements.json),
  [Robert/current arm audit](arm_proportion_review.json),
  [geometry review](geometry_review.json),
  [render readback and limits](render_verification.json),
  [strict shoulder-pose surface check](pose_surface_review.json).
- [Central art profile](../../../../../tools/body_assets/female_fit_proportion_study_v4.json),
  [shared helper](../../../../../tools/body_study_anatomy.py),
  [four independent tests](../../../../../tools/test_requiem_proportion_study.py).

Diagnosis correction: old half-width is nearly flat at Z92–98 (about9.5
native), so a five-row raster minimum is unstable. Earlier20/34px offsets
are not an accurate anatomical waist-height measurement. Actual sections
sampled at0.1 identify a numerical old minimum Z96.6/halfX9.49339 and new
Z92.0/halfX8.70068. These extrema are not themselves an anatomical verdict.
Current overlay waist-width difference is about0% against the T drawing and
5.3% against the original drawing. This remains a qualitative comparison of
different poses and uncertain drawn edges, not calibrated anatomy.

Arm decision: no length/skeleton change. Source Robert, study3 and study4
share120.45154 native fingertip span and the same shoulder/elbow/wrist pivots.
The concept's approximately13% larger span does not prove incorrect source
anatomy. A genuine length change retaining hand size would require new rest
joints/binds, then animation/grasp checks. The user's follow-up question does
not authorize that change. Our broader shoulders alter apparent arm length.

TESTED:4 focused contract/rest-surface/actual-section/four-pose seam suites;
prior study2 three and original body14 suites pass. Strict non-coplanar outer
shoulder intersections remain0 at0/45/75/−45 degrees. Final field minimum
sampled determinant about0.905; maximum displacement0.965 native. Eight whole-
body and six shoulder views retain previous camera/light/material settings;
target coordinates/weights, actual hand descent and exact rest restoration
checked. These checks do not certify all contacts, native motion or anatomy.

KNOWN ISSUE: small axillary indentation/source facets and inherited Groin0
normal-readback exception remain. Final breast/head/skin/equipment and native
animation are UNTESTED or unfinished. Owned-weight native export UNIMPLEMENTED;
test race remains rejectedR8. Prior study3 JSON/BLEND and source dependency
stay unchanged. No balance/save change.

