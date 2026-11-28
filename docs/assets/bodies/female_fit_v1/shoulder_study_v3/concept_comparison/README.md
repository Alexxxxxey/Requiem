# Body3 concept overlay audit / Наложение на концепты

2026-11-18 — IMPLEMENTED; geometric projection/layout checks and visual QA
TESTED. No body shape, weights, saved scene or game resource changed.

RU: Розовый контур — настоящая проекция текущей study3, под ней исходный
рисунок. Совмещены уровень пола и верх плечевого пояса одним равномерным
масштабом; спереди/сзади совмещена ось тела, сбоку — ось голени. Голова
условная и не участвует в выборе масштаба. Части тела не растягивались,
ноги не переставлялись. Рисунок не является точным анатомическим чертежом.

EN: Magenta is the evaluated study3 mesh contour over the unchanged drawing.
Registration uses one isotropic sole-to-deltoid scale, then body-center
translation (ankle axis in profile). No per-part warp, geometry edit or leg
reposing. The proxy head is not an alignment anchor. Drawings are qualitative.

- [T-pose, front/right/rear](overlay_t.png).
- [Original approved drawing, front/right/rear](overlay_original.png).
- [Full T-pose arm span, front/rear](overlay_t_full_arms.png).
- [Explicit registration coordinates](registration.json),
  [evaluated projection data](model_projections.json),
  [comparison receipt and bounded measurements](comparison_receipt.json).

The visible front waist is 74→80 pixels in the T drawing (+8.1%) and 95→108
in the original drawing (+13.7%) after registration. Its narrowest section
has a quantized five-row offset of20/34 pixels, respectively. The study4
section audit corrects the earlier interpretation: this statistic is unstable
on the broad near-flatZ92–98 waist and is not an anatomical height measurement.
The full T-pose
fingertip span is 589→514 pixels (−12.7%, including hand-pose differences).
Individual calf widths differ by −4.7%/+2.8% in the selected visible bands;
ankle-center separation differs far more (2.34×/3.31×), so combined leg
silhouette must not be interpreted as calf thickness. Concept edge positions
and shoulder levels are approximate; these are illustrative pixel comparisons,
not precise anatomical percentages or prescriptions for reshaping.

Known limits: source head is a proxy; breast volume is intentionally absent;
linen obscures bare pelvic contours; profile posture and limb stance differ.
Native motion remains UNTESTED. The model's source JSON and BLEND hashes are
verified unchanged by the projection exporter. No new model acceptance follows.

The user additionally requested concept drawings in the model's arm poses.
[New T/A drawn studies](../../../../character_visuals/body3_b4_reference_v1/color/model_pose_studies_v1/README.md)
are separate 2D DRAFTS, with approximate joint/stance matching. They do not
replace the original references or the geometric evidence above.

Reproduce with the existing review-sheet entry point:

```sh
blender --background --factory-startup --python tools/blender_body_concept_projection.py -- --scenes docs/assets/bodies/female_fit_v1/shoulder_study_v3/full_body --body-json docs/assets/bodies/female_fit_v1/shoulder_study_v3/body.json --output docs/assets/bodies/female_fit_v1/shoulder_study_v3/concept_comparison/model_projections.json
python3 tools/body_review_sheets.py --concept-overlay-only
```

