# Pelvic study6 / Глубина таза

2026-11-18 — DECIDED / IMPLEMENTED STUDY; bounded asset/authoring-pose checks
TESTED. Final anatomy/user acceptance and native animation remain UNTESTED.

RU: Глубина тазовой области увеличена примерно на10%, с плавным переходом
к низу живота и верхней части бёдер. Ширина спереди, высота, скелет, веса,
руки и предыдущая форма талии сохранены. Внутренняя зона паха защищена от
лишнего растяжения при сгибании бедра. Это продолжение исследования5,
пока без новой груди и без переноса в игру.

EN: Roughly10% greater centered pelvic sagittal depth, with smooth transitions
to lower abdomen and upper thighs. Frontal width, height, source rig/binds and
study5 skin weights stay exact; no whole-pelvis translation, new breast volume
or native installation. Anterior inner crotch points are protected to avoid
new local hip-flex compression. Existing abdomen/thigh/waist/shoulder work stays.

- **[Complete Blender viewer](pelvis_full_body_view.blend)**,
  [viewer receipt](viewer_receipt.json).
- [Actual profile before/after](pelvis_before_after.png),
  [pelvic detail comparisons](pelvis_detail_before_after.png),
  [front and low-back underbutt comparisons](pelvis_front_underbutt_before_after.png),
  [matched composition recipe](pelvis_comparison_recipe.json).
- [T front](full_body/body_t_front.png), [profile](full_body/body_t_profile.png),
  [back](full_body/body_t_back.png), [oblique](full_body/body_t_oblique.png),
  [A profile](full_body/body_a_profile.png).
- [Current outline on the T drawing](concept_comparison/overlay_t.png),
  [original drawing](concept_comparison/overlay_original.png).
- [Measured sections and bounded pose tests](pelvic_section_review.json),
  [field review](geometry_review.json), [render verification](render_verification.json),
  [strict shoulder-surface checks](pose_surface_review.json).
- [Central art profile](../../../../../tools/body_assets/female_fit_pelvis_study_v6.json),
  [seven independent asset/pose tests](../../../../../tools/test_requiem_pelvis_study.py).
- [Previous study5](../profile_study_v5/README.md),
  [Robert/Moranar credits](../../../../../optional/requiem_visuals/THIRD_PARTY_LICENSES/RobertBodyDerived.txt).

## Scope and measurements

One additional C1 region in the existing profileFit stage acts at nativeZ60–86,
centerY0.75, peak gain0.10 nearZ74–76, lateral fade16–20. A monotone radial
fade5.25–7 protects the anterior inner crotch. Smooth posterior bypass at
relativeY−4…−0.5 leaves the visible gluteal skin outside that protection;
both exterior poles keep the gain.
These are centralized art parameters, not gameplay balance or human dimensions.
Actual section gains atZ72/74/76 are9.3715/9.9686/9.9262%; section-center drift
is≤0.042native throughout the checked band, rather than moving the whole pelvis.

1115 vertices change from study5. All X/Z coordinates, protected vertices,
17 mesh layouts,39 bones/bind transforms, source topology/UVs and study5 owned
weights are exact. The previous waist-width pass and limbs are retained.
The selected drawings include folded opaque linen and different posture;
their pelvic silhouettes are not calibrated bare-anatomy dimensions. This
is a modest artistic trial, not exact registration to every drawn contour.

The initial uniform gain compressed a small inner crotch triangle in the hip
probe (relative normalized pose area0.663). A first radial fade improved that
but a neighboring face remained0.926. Broader interior protection brings the
worst local ratio to0.971264 without excluding faces or relaxing the0.95 limit.
A symmetric version of that protection caused a broad posterior dimple despite
passing the first six suites. The final anterior-only protection removes it in
the same low-back camera. A seventh test samples3066 posterior skin rays and
normals on both sides: added slope0.1890, finite-scale curvature0.03749 and
normal change6.49°; the rejected version measures0.2780/0.11071/12.91° and
fails these bounds. They are artistic regression probes, not anatomical limits.
Evidence is retained under `history/symmetric_inner_protection` and
`history/rejected_symmetric_radial_f89`.

The initial body/config and rejected local spatial-mask profile are retained
under `history/first_pass_inner_crotch`; they are not current assets.

## Verification and limits

TESTED: seven independent contract/protected-region, actual-section, rest-facing/
normal, posterior-transition, four-arm-pose seam and three hip/knee-pose suites.
All rest faces retain direction and positive area. Hip15° and combined
hip15°/knee−45° each check1790 affected faces: minimum normalized pose area
0.434687→0.559245, worst local change0.971264; knee-only is neutral. Seams
remain coherent. Added posterior/anterior contour slopes are bounded at
0.148508/0.112531 native per native over the sampled band.

Original body14/prior study2 three suites pass; study5 rebuild is byte-identical.
Strict outer shoulder crossings remain0 at0/45/75/−45 degrees. Eight whole-body,
six shoulder and two matched low-back views inspected; target mesh/weight
readback and exact rest restoration checked. Actual position error≤0.0000048
native and weight readback error≤0.000000030; the inherited Groin0 normal
exception is explicit in the receipt. Final literal overlays use unchanged
study5 registration. These are authoring probes, not native KF tests.

KNOWN ISSUE: two inherited Groin0 hip-probe rest-relative facing indices384/816
remain, with no new indices. Tiny Groin1 face248 retains positive rest area
0.002696→0.001267native² (ratio0.46997); no rest reversal or degeneracy. The
source Groin0 duplicate-face normal-readback exception, coarse facets, small
axilla imperfections, proxy head and absent breast volume remain. These are
not certified global contact/manifold or all-animation checks.

Native owned-weight export is UNIMPLEMENTED; the older native copier refuses
to lose study3's joint weights. The optional game test race still uses rejectedR8.
Final anatomy/user approval, native motion, lighting/equipment and armor refit
remain UNTESTED. Prior study5/source dependencies, gameplay, balance and saves
are unchanged. Current body SHA256:
`1cc620914c6ed53b40cf213d2c04c5f9ac03484593ff1310785495e758d168af`.
