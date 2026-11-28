# Body3 form study7 / Тело3: общая форма и суставы

2026-11-18 — IMPLEMENTED STUDY; bounded authoring checks TESTED.
The next [surface study8](../surface_study_v8/README.md) adds own linen wraps and
skin/fabric textures on this frozen figure; this page keeps its form7 evidence.

The user authorizes the entire body-form pass except the head, including new
breast volume, knee direction, contour comparison and different weighted poses.
This supersedes breast deferral from studies5/6. No game installation.

RU: Рабочее тело3 на прежнем скелете. Грудь построена заново на проверенной
грудной клетке; смягчён рельеф коленей и согласовано их направление со стопами.
Исправлена привязка кожи в глубоких сгибах коленей. Голова остаётся условной.
В предплечьях сохранены исходные веса; наша деформация ширины плеч теперь
плавно заканчивается около локтя и не сжимает продольные участки предплечья.
Подготовлены реальные виды, сравнения контуров и позы для самостоятельного осмотра.

EN: Selected moderately fit Body3, same native skeleton/binds and hand/foot
attachments. New breast volumes, knee alignment/landmark cleanup and owned
joint weights are separate authoring stages in the existing builder. Head work
is deferred. Forearm/Wrist/Hand weights remain exact; the shoulder-spread fade
ends near the native elbow, restoring distal longitudinal spacing. Source
Robert/Moranar files remain read-only and credited. Final user/art acceptance
and native animation remain UNTESTED.

Canonical body SHA256:
`1b0853cd58cb06425decf66e16a3547309a4deef82a754ca0a753eb1266994f7`.

## Review files

- [Complete editable Blender model](form_full_body_view.blend).
- [Before/after](form_before_after.png), [all angles](form_all_angles.png),
  [pose gallery](form_pose_gallery.png), [detail gallery](form_detail_gallery.png).
- [Actual contour over T drawing](concept_comparison/overlay_t.png),
  [original drawing](concept_comparison/overlay_original.png).
- [Viewer receipt](viewer_receipt.json), [render receipt](render_verification.json),
  [saved-scene readback](scene_verification.json),
  [composition/input hashes](form_comparison_recipe.json),
  [combined verification summary](verification_summary.json).
- Individual editable poses: [T](form_review/form_t_pose.blend),
  [A](form_review/form_a_pose.blend), [arms down](form_review/form_down_pose.blend),
  [raised](form_review/form_raised_pose.blend),
  [feet closer](form_review/form_closefeet_pose.blend),
  [stride](form_review/form_stride_pose.blend), [seated](form_review/form_sit_pose.blend),
  [squat](form_review/form_squat_pose.blend).
- Additional [110° elbow pose](deep_elbow_review/form_deep_elbow_pose.blend),
  [front closeup](deep_elbow_review/detail_deep_elbow_front.png) and
  [oblique closeup](deep_elbow_review/detail_deep_elbow_oblique.png).

The model has neutral preview materials and source underwear; it is not a skin
texture, new underwear design or armor refit. The source upper cloth is hidden
for anatomical surface review. The profile's nearer arm is hidden only in the
explicitly labelled T-profile inspection; it is not deleted. Saved poses use
actual weighted bones, not painted/reconstructed body silhouettes.

## Shape and binding

The same shared builder extends the reviewed study6; no second runtime body
system is added. Central art owner:
[female_fit_form_study_v7.json](../../../../../tools/body_assets/female_fit_form_study_v7.json).
All numeric shaping and weight-solver parameters are authoring values, not
runtime balance or measured human dimensions.

New paired anterior volumes retain a long upper slope, a lower apex and a
rounded lower pole, with a compact C1 root. Centers±5.7/Z103, projection3.8,
width radius5.4, upper/lower radii7.8/4.6, squared footprint and apex broadening
0.6. The sternum remains shallow. Final Chest0 normals come from actual target
triangles, blended only over the new volume. Transported ideal-field normals
had produced false dark lower-pole pockets in coarse source rings; matched
normal-only renders identify and correct that difference without changing
geometry, lights or materials.

Knees: source native calf/foot axes were not inward. The old own patella
landmarks were centered too medially and too strong. Their new center is
8.6611/Z44.3, prominence0.25 and surrounding contour−0.04, versus6.75 and
0.55/−0.10 previously. A bounded anterior X field of up to0.82 aligns the
actual forward prominence with the unchanged calf/foot frame; sagittal shape,
posterior skin and foot attachments are protected in that stage.

The deep posterior knee cusp came from abrupt calf/thigh weight gradients.
Own derivative weights use the same bounded harmonic/oriented joint solver
as shoulders; no source dependency is patched. Rest vertices/normals and
original source-weight provenance stay intact. The reviewed trial replaces
near-reverse meridian turns~164–169° with~46–55°, without inflating the knee
into a ball. Caps are retained; the exposed cusp was outer skin.

Reference review also identified the bare thigh profile as too shallow. The
existing centered thigh-depth region is refined by a further8.5–9.5% in actual
Z50/55/58 sections, with smooth taper toward the knee and pelvis. Frontal X/Z
above the knee remain exact; no stance, skeleton or whole-torso translation
is applied to follow the drawings. Proximal thigh surface-area retention in
three hip/knee probes stays within0.992–1.018 of study6 after normalization by
rest area. Four matched profile/oblique/seated/squat views accept this modest
art correction; it is not an assertion of exact human dimensions.

Shoulder fairing increases4→8 pairs in the existing constrained owner. Elbow
review uses the actual native Forearm hinge axis carried through the current
shoulder pose. Read-only vanilla KF tracks independently confirm localZ;
source inverse binds agree with the rest-world transport within1.53e−5.
The shoulder-spread fade changes29–44→20–31 in this study alone. Actual source
face451's longitudinal span is restored1.73675→2.44223, exactly its source
span. Source elbow/wrist/hand weights remain literal, with no new elbow rebind.

The source already has a foreshortened forearm belly and inner-elbow crease.
Trying to force every rest-relative negative triangle outward introduced
extra visible bands: those triangles belong to hidden skin overlaps in the
fold. Actual outward skin covers all seven tested interior points on each of
46/78/110 such triangles in65/90/110-degree probes. No faces are deleted,
inset or hidden for this result. Unaccepted rebinds and their failed diagnostic
reports remain historical evidence; their experimental solver extensions were
removed. A natural inner crease and coarse source facets remain permissible.

## Verification and scope

[Whole-form/pose checks](form_review.json),
[knee surface checks](knee_surface_review.json),
[knee joint binding checks](knee_joint_review.json),
[elbow source/visibility checks](elbow_visibility_review.json),
[four-pose shoulder surface checks](pose_surface_review.json).
The isolated knee stages are generated from the same central profile using
`--disable-stage`; these diagnostics are not alternate delivered bodies.
Seven whole-form, five knee-surface, three knee-binding and three elbow-
visibility suites pass;14 source-body and three prior anatomy suites also pass.
The final batch contains77 actual PNG renders and12 saved-file readbacks
(11 unique source pose scenes plus the copied full-model viewer). All use the
canonical body above. Independent visual review accepts this current prototype
after the eight T/A views, four sheets, two overlays and65/110° elbow closeups;
this does not substitute for the user's final shape judgement.
Frozen study6 rebuilds byte-identically. Dense elbow visibility is sampled,
not a global manifold/contact proof. Saved-scene checks retain the inherited
Groin0 supplied-normal readback exception (maximum89.927°); this is explicitly
not a normal PASS. Position/weight/UV/pose readback has its separate scope.
[Raw control and dense ray evidence](raw_robert_control/elbow_union_visibility_review.json),
[native axis evidence](raw_robert_control/native_elbow_axis_review.json),
[source bind evidence](raw_robert_control/source_bind_transport_review.json).

Reference overlays come from the final evaluated saved scenes, one
sole-to-shoulder uniform scale and translation only. Preserve the selected
Body3; different drawn posture, longer drawn arms, folded cloth and leg stance
must not be hidden by per-part warping or treated as measured bare anatomy.
The separate closer-feet pose uses real thigh rotations, not a changed rest rig.

UNTESTED: final user/art acceptance, native KF/game animations, lighting and
equipment. Native owned-weight export is UNIMPLEMENTED; the optional test-race
NIF remains the earlier rejectedR8. This work changes no engine, game profile,
records, balance or saves. Source topology/UVs and bones remain derived from
Robert/Moranar. [Credits/permission](../../../../../optional/requiem_visuals/THIRD_PARTY_LICENSES/RobertBodyDerived.txt).
