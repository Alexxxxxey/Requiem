# Dark Seducer V9 — C1 skirt construction candidate

DECIDED / IMPLEMENTED authoring candidate. The user requests the archived
construction close-ups and rejects the first attempt as unlike the sketch.
Native export and final user visual acceptance remain UNTESTED.

[Открыть полную модель в Blender](armor_full_body_view.blend).

- [Юбка: спереди, сзади, сбоку и крепления](skirt_turnaround.png)
- [Сравнение с рисунками](skirt_concept_comparison.png)
- [Пояс и юбка: V8 / V9](detail_armor_waist_before_after.png)
- [Вся фигура](armor_turnaround.png)
- [Позы](armor_pose_gallery.png)

## References and design

[C1, right panel](../b4_construction_c1.png) is the primary construction guide:
a broad leather belt dipping toward its buckle, two unequal overlapping side
leaves with outward/downward tips, and short leather suspension tabs from the
belt to the upper leaf. The violet/brass palette is historical; keep grey
metal, silver edging, green cloth and black leather. The lower leaves' hidden
mechanics are not resolved by the drawing.

[Colour details, panels5–6](../../character_visuals/body3_b4_reference_v1/color/armor_details.png)
and [the corrected-Robert concept](../../character_visuals/dark_seducer_robert_frame_v1/armor_turnaround.png)
show pointed green textile pieces at both front and rear. Replace the previous
metal front shield with these sewn cloth overlays. Original B4 remains the
coverage reference: opaque skirt, no trousers, bare knees and shin-only metal.
The user specifically prioritizes the C1 shape after rejecting the initial
straight-belt/three-triangle model; incidental ornament is not a new redesign.

## Implementation

Extend the existing skirt/cloth/hip owner. The U-shaped belt and its tongue,
keepers, pin, holes and rivets follow a common waist height field. A frame
backs the circular buckle. Each side now has one shorter rounded leaf and a
longer diagonal leaf, with silver edges and the existing restrained etching.
Their contours are separately authored in the V9 profile rather than repeated
copies of one small triangular scale.

Twelve overlapping sewn outer panels cover the continuous opaque lining.
Shallow folds, visible overlap steps, faced lower/side edges and front/rear
pointed overlays give the fabric its own construction. The same bounded
Pelvis/Thigh field binds all textile layers. Reserve the full cloth stack
below the actual leaf surface, with a spatial fade around its edge: a ray
hit/miss discontinuity in the first trial produced visible jagged crossings.
Outer layers are projected onto the actual triangulated lining before their
offset; they are not independently approximated copies of its curved loft.
The denser authoring tessellation is a fitting tool, not a final native budget.
Those trial images are not final acceptance evidence.

Four short leather tabs reach the actual belt/top-leaf surfaces. Their
surface-oriented closed rivets and stitched edges replace the earlier implied
floating attachment. This uses the existing hip skin owner; it does not add
new bones, native simulation or a rigid hinge system. Side metal still uses
analytic cloth weights, so complete articulation remains unfinished.

Art numbers and only the three textile surface-detail settings are centralized
in [the V9 profile](../../../../tools/body_assets/dark_seducer_frame_fit_v9.json).
All BODY/head/39-bone rig, V8 boots, upper equipment and leather/metal material
settings remain frozen. The common renderer keeps historical V1–V8 branches.

## Evidence and limits

TESTED / bounded final: six saved scenes and six rest groups pass. Selected
posed-lining ROIs pass; the frozen guard confirms17 BODY/11 head/222 other
armor objects and the actual39-bone rig unchanged across five poses, maximum
coordinate error0.0. Full garment construction in T/A/cast passes with zero
actual transverse rest contacts to BODY, lining, arm armor or side plates.
Four tabs/four rivets/twelve outer panels, bindings/materials/closed layers and
whole endpoint/proximity witnesses pass. Maximum overlay/lining distance
0.369998 native; outer-panel/lining0.229938; minimum rivet/leaf normal dot0.875740.

KNOWN ISSUE / TESTED FAIL: the all-pose construction report deliberately keeps
its overall FAIL because stride and sit still have transverse contacts. These
are triangle-pair witnesses, not a count of holes:

| Pose | New garment / visible BODY | New garment / lining | New garment / arm armor | Side plates / cloth stack |
| --- | ---: | ---: | ---: | ---: |
| Stride | 559 | 753 | 786 | 481 |
| Sit | 1955 | 10586 | 0 | 16700 |

This iteration is for shape review. Do not promote the selected lining-ROI
PASS into complete motion acceptance. Art review also retains flatter/angular
leaves and stiff fabric compared with the drawn C1.

Final read-only receipts are separate in scope:

- [Saved scene/body/binding verification](scene_verification.json).
- [Rest geometry](geometry_fit_review.json) and
  [bounded cloth pose probes](pose_cloth_fit_review.json).
- [Actual skirt construction, attachments and contacts](skirt_construction_review.json).
- [Five-pose frozen guard](skirt_revision_review.json): BODY/head/actual rig and
  every object outside Skirt/Belt/Hip; changed side leaves are advisory.
- [Actual waist/hole negative control](waist_probe_regression.json): a removed
  below-waist patch rejects21 nodes/352 triangle interiors; intentionally exposed
  waist is distinguished from a hole, and historical V8 flat coverage still passes.
- [Actual-image sheet recipe](comparison_recipe.json) and
  [visual review](visual_review.json). Drawings are labelled2D, separate from
  actual saved-scene renders; no contours are painted into model images.

The V9 coverage selector uses the actual evaluated upper waist boundary;
skin above the intentionally curved belt is exposed, not a missing skirt.
Historical flat-waist tests retain their old selector and tolerances.
Forty-eight gallery PNGs, twelve sheets and seven editable scenes are retained.
Final profile SHA256: `c6c626b5ace7c794927cec97c09a87ba54fa1da8da9bf8968058c6cdc9d261aa`.

Finite source-body coverage is not a guarantee against cloth/metal or equipment
contacts. Saved-pose contact witnesses are not native animation acceptance.
Full hip articulation, seated/hand/cloth/plate contact, final ornament/maps/
production binding, native export/rendering and user art acceptance remain
UNTESTED / KNOWN ISSUE. The leaves can still be made more flowing/convex and
fabric less stiff; this is a reviewable model iteration, not a final sculpt.

This task writes no installed addon/NIF/texture, gameplay balance, external
dependency, save format/migration, commit or ZIP. Requiem Visuals remains the
separate optional component; ordinary-body delivery is a different consumer.
