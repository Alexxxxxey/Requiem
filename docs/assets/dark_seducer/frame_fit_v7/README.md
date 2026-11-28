# Dark Seducer V7 — slimmer boots / форма сапог

DECIDED / IMPLEMENTED authoring candidate. Only the leather boots change;
the V6 body, head, skeleton, shin metal and other armor remain frozen.
Native delivery and final user art acceptance remain UNTESTED.

Открыть [полную модель в Blender](armor_full_body_view.blend).

- [Сапоги до и после](boots_before_after.png)
- [Четыре крупных ракурса](boot_turnaround.png)
- [Профиль рядом с концептом](boot_concept_comparison.png)
- [Сапоги вместе с поножами](detail_armor_boot_before_after.png)
- [Вся фигура](armor_turnaround.png)
- [Проверочные позы](armor_pose_gallery.png)

## Design and implementation

The user rejects V6's oversized lower shoes and abrupt ankle join. Use the
accepted Б4 and corrected-Robert concepts for a compact rounded leather toe,
lower instep, fitted ankle, thin sole and low heel. Retain leather feet,
bare knees and metal only on the shins. The drawings are illustrative design
references, not measured projections.

V6's actual last is9.199 wide/22.100 long native units against a source foot
6.700/17.986. Its forefoot center is too far inward, making the compensating
width particularly large on the inner side. Fit the new last along the actual
outward foot direction and remove excess heel/toe/instep volume.
The final actual leather envelope belowZ6 is7.308 wide/18.939 long:20.6%
narrower and14.3% shorter than V6. Source foot is unchanged. These are asset
bounds, not a universal anatomical standard.

The former independent closed shoe and open shaft are replaced by one
continuous radial leather upper, including the ankle transition. The smooth
outer envelope contains the compact authored last and the actual same-side
foot/ankle source with0.30 native clearance. Outward-only smoothing retains
coverage. Upper shaft/metal design is preserved. A height-only ankle field
failed actual foot flex; transfer the existing source Foot/Calf weights from
the nearest source triangle with barycentric interpolation instead. Upper
and end caps use the same field, with Calf-only binding above13 native.
No BODY geometry, source skin weights, rest bones or animations are edited.

The shared sole/heel builder now takes the actual low-upper footprint rather
than the old independent last outline. Keep a rounded inset heel and positive
physical overlap. Reproject the restrained toe seam around the actual upper
until it meets the sole; remove the independent rolled ankle ring.

All art numbers are in [the V7 profile](../../../../tools/body_assets/dark_seducer_frame_fit_v7.json).
Body input remains `6bf1ebd587b090ed6670e70a9adbd808d02eacd76a64f4d8dc907c03eb19c8cd`.
External Robert/Westly installations are read-only. This extends the existing
armor renderer and bindings; historical V1–V6 profiles remain explicit inputs.

## Evidence and limits

TESTED / bounded final authoring checks:

- [Six saved scenes](scene_verification.json): BODY/UV/full source weights/
  actual39-bone rig preserved, complete boot binding palettes and normalized
  weights, declared source-Ankle mode and rest coverage.
- [Six rest probe groups](geometry_fit_review.json) and
  [shoe construction](construction_fit_review.json): source-foot coverage in
  T/step/sit, closed upper/sole/heel, heel containment and positive physical
  overlap. No missing/uncovered samples. Minimum upper/sole overlap0.023186
  native at the rounded edge; the previous small separation is corrected.
- [Actual foot flex](foot_flex_review.json): both feet rotate±15 degrees
  relative to their calves, rather than relying on step/sit with no relative
  foot rotation. Six-direction coverage and upper closure pass both cases;
  minimum sampled clearance0.035690 native. Four actual images in
  [foot_motion](foot_motion/) were inspected and their hashes retained.
- [Frozen revision guard](boot_revision_review.json) and
  [same-camera V6 baseline](review_baseline/render_receipt.json) record the
  unchanged body/head/rig/non-Boot armor and the actual comparison inputs.
  All17 BODY,11 head and236 other armor objects (including Shin) match in
  five poses: maximum coordinate error0.0, with equal topology/UV/weights/rig.
- Forty-four gallery images, four historical camera renders, four foot-flex
  images,18 sheets and seven editable scenes. [Final visual review](visual_review.json)
  and [sheet recipe](comparison_recipe.json) retain the actual input hashes.

The geometric source-foot coverage test is deliberately stronger than merely
hiding the original foot in render. It is still a finite directional witness,
not complete solid containment or a guarantee for arbitrary native motion.

The before/after detail images render the preserved V6 scene with the exact
new review cameras and scale. No source scene is resaved or retouched.
The sheet recipe records source image hashes and uniform display resizing.

Known inherited issues from [V6](../frame_fit_v6/README.md), including hip
metal bending/seated contacts, remain separate from this boot-only change.
Final maps/UV, native export, complete motion/equipment contact and artistic
acceptance remain unfinished. A finite foot-flex test is not native animation
or a proof covering all possible poses.
Small rear-leather surface unevenness remains visible; this is not accepted
as final sculpt/material finish and should not be confused with the removed
independent shaft edge.

No installed NIF, creature/race/global replacement, gameplay balance, save
format, migration, commit or ZIP is produced.
