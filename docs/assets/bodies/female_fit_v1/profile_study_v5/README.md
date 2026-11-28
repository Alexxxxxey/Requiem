# Profile study5 / Уточнение профиля

2026-11-18 — IMPLEMENTED STUDY; bounded asset/authoring-pose checks TESTED.
The user prioritizes the sagittal figure before new breast volume. This remains
an uninstalled, zero-breast foundation, not finished anatomy or character art.

RU: Живот и верх бёдер стали немного полнее в профиль. Изменяется только
глубина Y вокруг прежних центров сечений; ширина X, высота Z, скелет, веса,
руки, шея, тазовая область и нижние голени сохранены. Грудь пока не создана.
Сильный сдвиг торса на прежнем наложении нельзя целиком переносить в сетку:
у рисунков и модели различается положение таза/торса относительно голеней.

EN: Modestly fuller sagittal abdomen and upper thighs, centered on existing
sections. X/Z, source rig/binds/weights, arms/neck, pelvis and lower calves
remain exact. Different drawn posture/registration does not justify translating
the entire torso. No new breast volume, native export or installation.

- **[Whole-body Blender viewer](profile_full_body_view.blend)**,
  [viewer receipt](viewer_receipt.json).
- [Actual profile before/after](profile_before_after.png),
  [abdomen/thigh closeups](profile_detail_before_after.png),
  [matched composition recipe](profile_comparison_recipe.json).
- [T front](full_body/body_t_front.png), [profile](full_body/body_t_profile.png),
  [oblique](full_body/body_t_oblique.png), [A profile](full_body/body_a_profile.png).
- [Current outline on T drawing](concept_comparison/overlay_t.png),
  [original drawing](concept_comparison/overlay_original.png).
- [Registration sensitivity diagnostic](registration_diagnostic.png) and
  [recipe](registration_diagnostic.json): source study4 projection, one scale,
  three horizontal image translations only. No source/model posing or warping.
- [Bare-surface reference audit and uncertainty](reference_profile_audit.json),
  [field review](geometry_review.json), [render verification](render_verification.json),
  [strict shoulder-surface checks](pose_surface_review.json).
- [Central art profile](../../../../../tools/body_assets/female_fit_profile_study_v5.json),
  [six independent asset/pose tests](../../../../../tools/test_requiem_profile_study.py),
  [reproducible reference audit](../../../../../tools/check_requiem_profile_reference.py).

Final depth gain peaks near12% at nativeZ92 in the abdomen, tapering gently
upward: actual stations92/94/96 gain11.74/9.97/6.70%. Bare thigh stations54/56/59
gain10.98/11.82/11.49%. Section centers move by less0.15 native, compared with
the roughly4-unit drawing-registration offset; whole-body forward movement
is not being hidden in the shape change. Maximum vertex displacement0.83912
native, sampled field determinant minimum approximately1.0. The first16% upper-
abdomen crest made a local bulge and was rejected; selected source/config and
two actual comparison sheets are retained under `history/first_pass_upper_abdomen`.

Both drawings suggest deeper bare abdomen/thigh sections, but their pose,
cloth and arm occlusion differ. The source A-profile stationZ96 is excluded
as a bare target because it crosses cloth. Uncertainty is approximately1–2
native; no exact all-view or anatomical match is claimed. The remaining thigh
depth difference is deliberately only partly closed. Head proxy, absent breast
volume, clothing and drawn stance still limit whole-profile interpretation.

TESTED:6 independent source/rig/UV/weights/XZ/protection, rest normals/facing,
actual section, four-arm-pose seam and bounded hip/knee LBS suites. Original
body14/prior study2 three/study4 four suites pass; rebuilding study4 is byte-
identical. Strict outer shoulder crossings remain0 at0/45/75/−45. Eight full-
body and six shoulder views, exact rest restoration and actual coordinate/
weight readback checked. These probes are not native KF or all-contact tests.

KNOWN ISSUE / UNTESTED: final anatomy/user acceptance, native animations,
lighting, equipment, head/skin/breast work remain open. Small source axilla/
facet imperfections and inherited Groin0 normal readback exception remain.
Native owned-weight writer is UNIMPLEMENTED; game test resource remains
rejectedR8. Prior study4/source files, gameplay, balance and saves untouched.

