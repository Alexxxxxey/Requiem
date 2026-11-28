# Shoulder joint study3 / Плечи и подмышки

[Literal overlays against original concepts](concept_comparison/README.md) —
2026-11-18 read-only proportion audit; model remains unchanged.

2026-11-18 — IMPLEMENTED STUDY; bounded asset/authoring-pose checks TESTED.
Selected Body3 and the study2 body/leg corrections are retained. No new breast
volume or final anatomy/user acceptance is implied.

RU: Скруглён переход плеча в торс и заново распределены веса плечевой области
на нашей производной модели. При опускании рук прежний ромбовидный провал
существенно устранён. Вершины, полностью следующие за рукой, защищены от
перетягивания к неподвижному торсу. Исходные кости и файлы Robert не менялись.
Небольшая подмышечная впадина, тонкий внутренний край руки и грубые участки
поверхности остаются. Это рабочая основа, а не законченная анатомия.

EN: Rounded the outer shoulder-root transition and refitted owned skin weights
for the wider derived body. The old lowered-arm diamond collapse is substantially
removed. Source-rigid arm vertices are protected from bridging back to the torso.
Source bones/dependency files remain unchanged. Small axilla indentation, thin
inner-arm outline and coarse facets remain; this is a working body foundation.

- **[Open complete model in Blender](shoulder_full_body_view.blend)** — current
  convenient T-pose file, updated weights included, helpers hidden in viewport.
  [Exact copy/input receipt](viewer_receipt.json). Earlier user scenes remain intact.
- [Shoulders before/after](shoulder_before_after.png),
  [current four-pose matrix](shoulder_pose_matrix.png),
  [matching composition recipe](shoulder_comparison_recipe.json).
  Actual target mesh renders, same camera/light/scale/material; no redraws.
- [T-pose](after/shoulder_t_pose.blend), [45-degree](after/shoulder_mid_pose.blend),
  [lowered arms](after/shoulder_a_pose.blend), [raised arms](after/shoulder_raised_pose.blend).
  [Eight shoulder view/weight/pose checks](after/shoulder_study_report.json),
  [eight full-body views](full_body/anatomy_study_report.json),
  [render verification and limits](render_verification.json).
- [Canonical body data](body.json), [central art profile](../../../../../tools/body_assets/female_fit_shoulder_study_v3.json),
  [same study builder](../../../../../tools/build_requiem_ribcage_study.py),
  [joint helper](../../../../../tools/body_study_shoulders.py).
- [Geometry/skin fit measurements](geometry_review.json),
  [strict posed-surface test](pose_surface_review.json),
  [combined asset verification](asset_verification.json).

Diagnosis: source coincident Chest0/UpperArm seam weights already match.
The visible A-pose wedge was collapsing outer UpperArm skin under the old
weight gradient about the fixed source pivot, not a disconnected seam or cap.
Topology identifies62 closed Chest0 fan faces. [Eight cap-color probes](cap_probe/cap_probe_receipt.json)
show zero distinctly magenta cap pixels in checked T/mid/A/raised front/back
views with actual culling; no claim is made for every camera/animation.
Every fan face is retained, not removed or inset. Outer welded geometry is
faired separately, then arm fractions are re-solved against posed oriented area.
Original source weights are retained in `sourceWeights` for provenance.

Own weight changes:986 vertex sets in Chest0/two UpperArm parts; maximum arm
fraction change0.22016. Source-rigid fraction>=0.98 and outside-support weights
remain exact, with C1 fade0.85–0.98 limiting steps and bounds. Bone palettes,
source topology/UV/skeleton/bind, distant shape/weights and endpoints remain.
Joint coordinates move at most0.46122 native units. At75 degrees, same-selection
2596 outer faces improve minimum area ratio0.0558→0.2281 and inward faces42→0.
Strict non-coplanar outer intersections154→0 at75;0/45/−45 degrees remain0.
Shared-node pairs/internal fans are excluded only from that diagnostic, not
from the mesh. Contact/coplanar/global-manifold and native motion are not proven.

**UNIMPLEMENTED: native NiSkinData weight export for this study.** The existing
NIF copier writes source weights unchanged and now refuses changed-weight
bodies to prevent silent loss of the correction. This model is current in
JSON/BLEND only. The optional test race still uses rejectedR8; no engine,
game/profile/content/save or native body resource is changed here.

UNTESTED: actual native clavicle/animation/combat/casting/furniture/equipment/
lighting and user anatomy acceptance. Head/neck/skin, new breast volume and
armor refit remain unfinished. Existing inherited Groin0 duplicate-face normal
readback exception remains outside the shoulder fix. Robert/Moranar credits
still apply. [Current project body state](../README.md).
