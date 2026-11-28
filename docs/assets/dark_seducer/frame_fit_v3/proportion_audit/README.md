# Head and neck proportions / пропорции головы и шеи — 2026-11-19

INSPECTED / KNOWN ISSUE. The current V3 head is too small and narrow for this
figure; its chin-to-clavicle span is excessive. This audit changes no model,
art profile, frozen BODY/rig, third-party asset or installed game resource.
Correction is PROPOSED / UNIMPLEMENTED; prior bounded fit tests are not anatomy
or user art acceptance.

![Actual current figure with measurement guides](proportions_measured.png)

## Actual evaluated model

| Quantity | Current V3 |
| --- | ---: |
| Bare foot → crown | 139.965 native |
| Chin → crown | 14.458 native |
| Stature / head height | **9.681** |
| Chin → clavicle skeleton level, vertical | 11.317 native |
| That span / head height | **0.783** |
| Upper cranial band width, ears excluded | 8.404 native |
| Current head source scale X/Y/Z | 6 / 7 / 7 |

The crown is the evaluated skin surface maximum, without helmet/hair. The
chin is the retained source anatomical vertex732 / extracted1123 after fitting.
The clavicle level averages the two inner `Bip01 L/R Clavicle` bone heads.
**This bone proxy is not clinical neck length.** Cranial width uses sourceY
7.1–7.5, excluding ears; it is not claimed as exact euryon–euryon breadth.
The extra decimal digits in [raw measurements](measurements.json) identify
the model calculation, not medical precision. Cameras are orthographic.

[Front](figure_front.png) · [Profile](figure_profile.png) ·
[Exact image crop/recipe](figure_recipe.json).
The source BLEND SHA256 is
`55c06d90a02eca77b0027cc39edf9a342693792003159cff985e30899ec18da3`;
it was read without saving. BODY input remains frozen at
`6158c3f53d06573b553e9cd43ef436eb8d1bc2f7c540f6c0cde895129dc61811`.

## Independent comparisons and their limits

1. [The full CC0 female source](source_proportion_comparison.json), after the
   same female-young macro and restricted to physical `body` faces, has7.726
   head heights and a chin-to-clavicle proxy/head ratio0.518. This is a
   consistent source-model comparator, **not a universal human standard**.
   `[6,7,7]` additionally compresses width by14.3% relative to its depth/height.
2. In [Mandy Stirling's original anthropometry report for CACFOA](https://www.ergo-eg.com/uploads/books/FireFighterAnthropometry.pdf),
   PDF pages22–23,316 adult women have head height measured menton→vertex:
   mean217.6mm,5th–95th percentile203–233mm. Head breadth above/behind the ears
   has mean149.4mm,5th–95th140–158mm. These are cohort measurements, not limits
   for every adult woman. At the preview's **assumed**0.0125m/native scale,
   our figure is about175cm tall with18.1cm head height and a10.5cm upper
   cranial-band width. The latter uses an approximate mesh band, so it is not
   an exact landmark-for-landmark comparison. The small head also persists in
   the dimensionless full-figure ratio, independent of this unit convention.
3. [Roos et al., PLOS ONE,2020](https://journals.plos.org/plosone/article?id=10.1371/journal.pone.0219954)
   define anthropometric neck length as vertical C7→tragion. Our chin-to-bone
   span does not measure that quantity, so it is not compared directly to
   their neck-length statistics.

Our old neutral head proxy had18 native units of height. The CC0 replacement
kept the crown near the old level while its chin rose to125.33, leaving a
14.46-unit head. This shrinkage and placement are our assembly choices:
Robert BODY contains no head, so this does not demonstrate a Robert defect.

## Proposed next fit — not implemented

Keep BODY/rig frozen. Try a head about17.5–18.5 native units high, restore its
transverse scale, and lower the chin about1.5–2.2 native units. One source-
relative starting candidate uses uniform scale8.5 instead of6/7/7, chin
Z123.168, head height17.663 and approximately8 heads in the full figure.
This implies about22% more height and42% more width than the present source
scales; the differing percentages correct the earlier X compression.

Re-cut/rebuild the owned head's lower neck around the fixed BODY attachment
instead of raising the whole head to meet arbitrary source cutY5.4. The
source-relative starting cut is aroundY5.720. These are fit candidates to
render and assess, not selected settings or universal anatomical numbers.
Recheck bare front/profile/back/full figure, helmet/hair/collar and actual
head poses after any correction. This audit does not grant native motion fit.

## Reproduction

Run [the read-only measurement/render helper](reproduce_measurements.py) in
Blender from the repository root, supplying `--scene` with the current
`armor_a_pose.blend` and `--output` with a new review directory. It reads the
current V3 source/profile, renders the saved geometry and checks that the
source BLEND hash did not change. Cropping/guide lines alter no model contours.
[The source-model comparator helper](reproduce_source_comparison.py) takes
`--source-dir` (the read-only CC0 base/macro directory), `--measurements`,
`--body-json` and `--output`; it preserves all inputs and records their hashes.
Its reproduced numeric fields matched the initial calculation to1e−12.
The original CC0 extraction/provenance remains with the head foundation.

[Current candidate and bounded checks](../README.md).
