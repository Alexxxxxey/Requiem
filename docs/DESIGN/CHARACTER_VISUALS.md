# Character visuals / Requiem Visuals

## Active body for clothing — 2026-11-28

DECIDED / IMPLEMENTED. The game and launcher profiles select the original
Robert’s Bodies 0.3 for ordinary characters. The eight female humanoid races
use Robert’s own body and underwear in first and third person. The V18 frame
and linen wrap remain available as an optional visual replacer. The separate
Breton head preview can be enabled alongside stock Robert.

## Blender fitting collection

2026-12-05 · IMPLEMENTED. The [clothing review folder](../assets/character_visuals/clothing_review/) contains one standalone Robert fitting scene per wearable clothing model in the current add-on, plus the Redoran R1 outfit prototype from its GLB. The Russian item name identifies each file. Geometry and skinning come from the worn model. Diffuse and normal maps are packed. These scenes are a review snapshot and should be refreshed when a worn model or its textures change.

## Cloth overlaps and facings

2026-12-05 · DECIDED. Follow the construction in the garment concept. Trace a sewn facing into its shoulder seam, neckline, belt or fastening. Build an edge that changes the silhouette into the panel, with matching positions and skin weights along the sewn line. A shallow enclosed seam can use the cloth colour and tangent-space normal map. Give a free lap a point of attachment, a turned edge and a finished underside wherever the camera can see behind it. Carry the grain and border along the cut. In standing, walking and sitting fittings inspect the seam from an oblique angle, the underside from below and the fabric immediately beneath the free edge.

[Erabenimsun worked example](#erabenimsun-workwear-on-stock-robert).

## Mixed clothing sets

2026-12-05 · IMPLEMENTED / TESTED offline. The Ashlands, coastal and Grazelands travel trousers share a fitted upper edge. Its cut leaves room between Robert and the shirt, and the waist follows the underlying body during movement. For all three native models the waist had zero triangle intersections with Robert, the Ashlands coat waist or the Zainab light shirt waist in standing, twelve walking samples, thirty-two running samples and one seated pose. The seated Zainab shirt still intersects the trousers lower down over the thighs. Live OpenMW fitting is pending. [Before and after at the waist](../assets/character_visuals/road_outfits/trouser_waist_fit.jpg).

2026-12-05 · IMPLEMENTED. Coastal road trousers and Ashlands travel trousers use the outer Skirt slot and attach their existing Groin mesh to worn part 5. Tops with detachable panels expose their short cut over these trousers. Ordinary trousers still allow the long panels. [Offline fitting on Robert](../assets/character_visuals/mabrigash_tunic/wide_trousers_fit.jpg).

2026-12-02 · DECIDED. Fit every new or revised top and bottom on the active
body with the existing items that can share its coverage, including clothes
from other camps. Check solo, both equip orders and removal in OpenMW.
Inspect the waist, hips, free ends and hem from front, side and rear in idle,
stride and a seated pose. Check the actual equipped slots as well as the
visible result. Use the [equipment categories](ITEMS.md#dresses--2026-11-28)
to identify valid combinations.

For an ordinary skirt supporting long shirt panels, use native worn part
`Skirt` (INDX 5) and a Groin BODY. Put a long top's replaceable panels and
their dangling trim on that same worn part. Keep the bodice and waist fastening
on Chest. Stock OpenMW then draws the skirt over those panels, and removing
it restores them. Fit continuous short shirt hems and the top of each skirt
to one another on Robert, with clearance along the entire waist and hips.
Every new whole dress belongs to the shared Dress category.

IMPLEMENTED / TESTED. All five camp tops were fitted with the Zainab and
Urshilaku skirts in OpenMW 0.51 on a female Dunmer. The two skirts taper
slightly inward only above the hem. The Mabrigash sash and clasp remain
visible with a skirt, and the six hanging pieces return with trousers or
bare legs. Inspected both skirts with each top standing and during a sampled
step, plus the Mabrigash waist from behind, in profile and seated. Also checked
the ordinary `common_skirt_01`. The shipped meshes, original material maps
and all three language addon references are checked by
`tools/test_clothing_layers.py` and `tools/test_clothing_normal_maps.py`.
[Same character before and after](../assets/character_visuals/mabrigash_tunic/mixed_skirts_openmw.jpg).

The [three road outfits and their current fittings](#road-outfits-on-robert-after-the-concept-review)
extend this check to the ten travel items and their camp combinations.

### Camp clothing details from the five concept sheets

2026-12-03 · IMPLEMENTED / TESTED in OpenMW 0.51 on the stock Robert female
Dunmer. The Zainab vest has double woven binding along the V, diagonal
closure and both armholes. Both Ahemmusa dresses have a folded linen facing
running from the corner of the square neck to the opposite waist. On the
Urshilaku tunic and skirt, each front overlap has a turned free edge. The
ochre ties hang over the tunic edge, and the round hip clasp carries two
carved curls. The Mabrigash collar has a two-loop bow at the existing cord
junction. The folds on the Erabenimsun rust sash narrow toward its hip knot.

2026-12-03 · IMPLEMENTED / TESTED. On both Ahemmusa dresses the diagonal
fold is part of the linen colour and normal maps. It starts beneath the square
neck binding and follows the bodice to the belt. The Mabrigash mantle follows
a smooth curve from the collar across the shoulder, clearing the diagonal braid.
The editable scenes carry the same linen relief and shoulder geometry.
[Close-ups in OpenMW, before and after](../assets/character_visuals/ashlander_camp_women_v1/bodice_shoulder_openmw.jpg).

[Concepts and matched in-game details, before and after](../assets/character_visuals/ashlander_camp_women_v1/camp_details_openmw.jpg)
· [Editable Robert fitting for both Ahemmusa dresses](../assets/character_visuals/ahemmusa_moranar_robert/ahemmusa_camp.blend).

Checked the five tops with the Zainab skirt in a walking pose, the Urshilaku
skirt in a chair pose and the Erabenimsun trousers in idle. Also checked both
equip orders and removal on the Zainab vest and Urshilaku skirt. The seated
skirt still covers parts of the short shirt hems at the hip on both the
original and revised meshes. The fitting samples individual poses.
[Fifteen worn combinations](../assets/character_visuals/ashlander_camp_women_v1/camp_details_mixed_openmw.jpg).

## Normal maps for worn clothing

2026-12-01 · DECIDED / IMPLEMENTED. Each new or reworked Requiem garment ships
with tangent-space normals for its owned textiles, including trim. Place
`<base>_n.dds` beside the base texture and include the full mip chain.
OpenMW loads the companion with `auto use object normal maps` enabled. Pack
the corresponding non-colour tangent normals in the editable Blender material,
using Blender's green-channel convention. Shape the height from the cut and
the points where cloth gathers. Keep yarn relief fine and preserve dye and
woven colour motifs in the base texture. The soft Erabenimsun shirt is the
reference for a folded plain weave.

The first seven camp items were TESTED in stock OpenMW 0.51 on a female Dunmer.
The 25 shared material maps cover both Ahemmusa dresses and the sage wrap,
the Zainab blouse, wrap tunic and skirt, and the Erabenimsun shirt and trousers.
Compared paired daylight views close up and at playing distance. The four
editable scenes were reopened and their packed normal inputs checked.
`tools/test_clothing_normal_maps.py` follows clothing and body-part records
to the worn meshes and checks the normal DDS companions for owned materials.
[Matched in-game views](../assets/character_visuals/ashlander_camp_women_v1/normal_maps_openmw.jpg).

The [Urshilaku tunic and skirt](#urshilaku-camp-tunic-and-wrap-skirt) add three
normal atlases for the tunic body, the terracotta yoke and the skirt. The
[Mabrigash wrap tunic](#mabrigash-wrap-tunic) uses its main atlas for wool,
binding, sash and clasp. The added collar bow has its own cord map. The five
camp material directories now contain 37 normal maps, including the six
added for the latest bindings, carved fastening, cord and gathered sash.

## Optional ordinary Robert frame replacer, 2026-11-20

DECIDED / IMPLEMENTED / INSTALLED: retain Requiem Visuals and extend the existing
optional component for model replacements. Approved frozen minimal Robert
body6158 now replaces ordinary female Breton/Dark Elf/High Elf/Imperial/Nord/
Orc/Redguard/Wood Elf BODY records. All eight source variants have identical
geometry/UV/weights/rig and differing racial textures; use exact approved
coordinates/normals with each original texture mapping. Include unchanged
first-person hand geometry and12 credited Robert-derived DDS under owned paths.
Source dependency files are never edited. Superseding2026-11-20 local texture
follow-up: eight owned skin DDS include the user-requested hand/foot detail
pass below; source palette and unrelated texture blocks are retained. The
current underwear uses the V9 Chest1/Groin1 assembly and the V18 tied outer wrap.
Current FP follow-up adds8 dedicated4K hand DDS; TP body/feet stay at V1/2K.

One language-neutral `RequiemVisuals.omwaddon`,96 BODY overrides,16 NIF;
Morrowind.esm only. No shipped RACE/NPC/player override or runtime script. Male/
beast bodies and heads/hair remain from the existing setup. Existing clothing/
armor retain their separate meshes; no body refit is implied for them.
Delivery settings/hash pins: `tools/body_assets/robert_frame_delivery_v1.json`.
The neck-shortened Dark Seducer body is not this ordinary-body source.

The failed form7/surface8 runtime and test race are removed by explicit user
request:12 obsolete resource/addon/metadata files and the active test-addon
registration. At that time the profile loaded RequiemVisuals.omwaddon last.
The 2026-11-28 profile selects stock Robert and retains the preview data root.

TESTED:6 resource/record suites,9 minimal-frame regressions,16 native-parser
checks. Actual ordinary female Dark Elf PLAYER front/back/profile viewed in
an isolated OpenMW fixture using production BODY records; its QA player record
is not shipped. Full animation/race/equipment/lighting and user art acceptance
UNTESTED. [Installation and scope](../../optional/requiem_visuals/README.md),
[game evidence](../assets/bodies/female_fit_v1/visuals_replacer_20261120/README.md).
No gameplay/balance/save-format change or migration; no new global skeleton.

### Rear drape of the tied wrap V18 — 2026-11-25

DECIDED / IMPLEMENTED / INSTALLED. The back of the diagonal drape and the
left underpanel follow the curve of the seat with a gentle fall to the hem.
The front overlap, left-hip knot and fitted skirt weights carry over from V17.
TESTED on the final model in OpenMW from the side, rear and rear three-quarter
views. The revised outline follows the body's single crest in profile. The
outer drape clears the body and both underpanels in 12 sampled walk phases
and a wide stride. [Matched game views, measurements and limits](../assets/bodies/female_fit_v1/robert_rear_wrap_v18/README.md).

### Flatter front overlap V17 — 2026-11-25

DECIDED / IMPLEMENTED / INSTALLED. The front of the diagonal drape and both
underpanels follows a shallower curve from waist to hem. The tuck at the
left hip and both free ends keep the V16 shape. TESTED in frontal and
three-quarter OpenMW closeups, 12 walking phases and the held chair pose.
Chair and bed transitions retain thigh intersections.
[Front layers, motion limits and editable model](../assets/bodies/female_fit_v1/robert_front_wrap_v17/README.md).

### Refined folds on the tied wrap V16 — 2026-11-25

DECIDED / IMPLEMENTED / INSTALLED. The folds gather at the left-hip
knot and taper across the opposite hip. The drape sits closer to the
front overlap. A local extension of the left underpanel softens the
central notch. TESTED across 12 sampled walking phases. The outer drape
clears the body and both panels during the walk and clears skin in the
held chair pose. The retained limits include cloth contact in the chair
and intersections with the thigh during chair and bed transitions. [V15 and V16 from matching viewpoints](../assets/bodies/female_fit_v1/robert_refined_wrap_v16/README.md).

### Tied linen wrap from concept A — 2026-11-25

DECIDED / IMPLEMENTED. The V15 wrap on the eight ordinary female humanoid
bodies follows the diagonal edge and small hip knot on the selected drawing.
One continuous outer sheet crosses the front and gathers on the wearer's left.
The crossed knot and its two unequal ends use the garment's linen material.
The hem length and the fitted retail skirt weights of the V14 underpanels
are retained. TESTED in OpenMW and at 12 walk phases. All 45 sampled states
retain both tie ends. The drape can cross the thigh during chair and bed
transitions. [Concept, model and fit checks](../assets/bodies/female_fit_v1/robert_tied_wrap_v15/README.md).

### Retail skirt weights on the short hip wrap V14 — 2026-11-25

DECIDED / IMPLEMENTED / SELECTED. V14 supplied the two underpanels on the ordinary female bodies
of all eight supported humanoid races. V14 keeps V13's close cut. Both hip panels
sample skin weights from the worn mesh for Bethesda's `common_skirt_01`.
The retail and Robert bind poses are registered at their hips and lower
spine. Barycentric transfer from the upper band of the donor supplies an
average 49.23% of the final weight field. The rear accepts 94% on average,
the front 27% and the flanks 35%. Both preview NIFs retain all 23 geometry
blocks byte-for-byte. V9 supplies the seven underwear pieces beneath V14.

INSTALLED / TESTED. The existing 96 BODY overrides in the ordinary OpenMW
profile resolve to the shipped files. All eight third-person models parse,
and all 4,356 cloth vertices match the approved pose in each of 44 samples
for every race. [Production verification](../assets/bodies/female_fit_v1/robert_short_wrap_v14/delivery_verification.json).

TESTED. A full transfer from the same band intersects skin in the walk and
settled chair. The fitted transfer clears the skin at all 12 sampled walk
phases, the settled chair, and the authored wide stride. The two exterior
panels clear one another in 13 inspection poses. KNOWN ISSUE during chair
descent/rise and side-bed folds. [Weights, pose comparisons and editable model](../assets/bodies/female_fit_v1/robert_short_wrap_v14/README.md).

### Close-fitting hip wrap V13 — 2026-11-25

DECIDED / IMPLEMENTED TRIAL. V13 narrows the two hip panels and adjusts how
each follows its thigh. Its 98 hem vertices retain the exact V12 heights.
In neutral pose the average inner clearance of the lower half falls from
1.667 to 0.925 native units. The mean at the hem falls from 1.826 to 0.887.
In a matched OpenMW side view, the median front projection over the V9
silhouette falls from 37 to 17 pixels. V14 uses this cut in the mod.

TESTED in 13 review poses and on 12 samples from the shipped female walk
plus the native chair loop midpoint. The two layers clear each other in
the 13 review poses. Side-bed entry and rise still have skin crossings.
[Editable fitting, comparison and scope](../assets/bodies/female_fit_v1/robert_short_wrap_v13/README.md).

### Independent hip wrap V12 — 2026-11-25

DECIDED / IMPLEMENTED TRIAL. V12 adds two separate skinned linen panels over
all seven V9 pieces. Each lap follows its own thigh and overlaps its neighbour
at the front and back. The free corners rise at the slits. The final fitting
lowers the two hem references from 70.0/70.25 to 68.5/68.75 native units.
The overlapping edges have local clearance through the bend. V9 was the
selected Visuals delivery at this stage.

TESTED on the decoded Imperial mesh. The two outer facesheets have no mutual
triangle crossings in 13 sampled poses. Neither sheet intersects the tested
skin in standing, stride, wide stride, authored sitting or the three supine
samples. KNOWN ISSUE in the prone-side bed poses, including the rise. The
editable Blender scene has a weighted armature and ten marked inspection
frames. Two preview NIFs parse in OpenMW and ordinary Dark Elf standing and
held motion poses were inspected in the private game fixture.
[Pattern, comparison and captures](../assets/bodies/female_fit_v1/robert_short_wrap_v12/README.md).

### Historical V9-only selection — 2026-11-21

DECIDED / IMPLEMENTED. The user rejects both free outer-wrap experiments.
Use V9's opaque lower base and three soft actual strips without the two
exterior panels. Production already remained V9: verified all41 manifest
assets,10 installation-receipt files, garment pin and active OpenMW data/
addon selection. No runtime asset or geometry change was required. Existing
The V9 Blender model was the selected authoring/review file. V10/V11 are REJECTED /
HISTORICAL and must not be activated as unfinished follow-up work.
TESTED this task: exact file/config selection only. Previous bounded V9
pose checks remain historical; native continuous bed/all gear remain UNTESTED.
[Current model, images and rollback verification](../assets/bodies/female_fit_v1/robert_compact_linen_v9/README.md).

### Historical rejected exterior wrap V11 — 2026-11-21

REJECTED / HISTORICAL / NOT ACTIVATED. Earlier trial: raise only the two
V10 exterior hems by2.8: front72.25/back71.45, roughly one quarter shorter.
All seven V9 pieces, original17 native parts, body/rig/DDS/FP/addon and the
existing binding are exact. Same cameras/light expose the shorter hem and
visible V9 underneath. TESTED bounded:5 focused checks/13 poses,2 native
parser models,63 renders plus8 details, exact19-part/39-bone saved-scene
readback. Visual review still fails sitting/bed/stride clearance; length alone
does not fix the folding field. V11 native gameplay and final user appearance
remain UNTESTED. Keep production V9. [Model, length comparison and limits](../assets/bodies/female_fit_v1/robert_short_wrap_v11/README.md).

### Historical rejected exterior wrap V10 — 2026-11-21

REJECTED / HISTORICAL / NOT ACTIVATED. Earlier trial: the user approved
two very short overlapping front/rear exterior panels above the complete V9.
All seven V9 meshes and original17 native parts remain exact; body/skin/rig/
DDS/FP/BODY addon are untouched. Use existing shell/source-transfer helpers,
base anchors and a bounded continuous thigh-follow field. Top Z80.6, hems
69.45/68.65, side rise1.0, thickness0.035 and all tuning are centralized in
`tools/body_assets/robert_short_wrap_v10.json`; stress poses have their own
review config. No animation/body edit is used to mask defects.

Extend the same native owner to append two Groin-prefixed skinned shapes,
respecting per-shape16-bit limits without simplifying or removing V9. Share
one bind encoder and preserve all original records except the scene-root
child list/block count. The reader/render review explicitly accept19-part
trials; default17-part source validation stays strict. Native Imperial/Dark
Elf candidates parse, attach and retain exact original data. No production
profile/package is activated; current Visuals remains V9.

TESTED bounded:5 preservation/geometry/binding/bounds/finite-pose checks,
13 sampled poses,63 renders/24 bed pairs, exact19-part/39-bone Blender
readback and isolated native standing. KNOWN ISSUE: visible front-sheet/body
intersections in sitting and prone bed entry/rise, local wide-stride folds,
and rear native-idle hem specks. Positive-volume/finite triangles are not
motion acceptance. Native continuous bed/all races/gear/furniture and final
user acceptance remain UNTESTED. [Comparison, model and failed-motion evidence](../assets/bodies/female_fit_v1/robert_short_wrap_v10/README.md).

### Softer actual linen strips V9 — 2026-11-21

DECIDED / IMPLEMENTED / INSTALLED TRIAL. Refine V8's actual three
strips with a gradual closed solid rim, reduced spacing and subtly different
paths/widths. The initial too-flat art trial is rejected. Keep all four V7
pieces exact, including the complete upper and closed opaque lower base.
No body, skin/UV/weights/rig, DDS, FP, BODY addon or gameplay change.

Profile: `tools/body_assets/robert_compact_linen_v9.json`. Crown/rim thickness
0.040/0.020, transition0.12; bulk/contact clearances0.030/0.026,
0.085/0.076,0.140/0.131. Centres78.65/80.42/82.28, widths2.45/2.70/2.05;
front slopes1.45/1.62/1.25, rear−0.32/+0.12/−0.18, small two-turn path
waves0.08/0.11/0.07. Preserve the Z77 cutoff. Optional endpoint snap0.0003
removes microscopic clip slivers; prune unused vertices. Audit tolerances
are unchanged. Older profiles opt out of both new shape options.

Only lower native geometry/skin-instance/weights may change. Three actual
layers remain closed and share the exact opaque base's complete bone field.
Actual lower44456 vertices/65352 faces stays within native16-bit limits, with
little remaining face budget. Further layers/width growth need simplification.
TESTED bounded:26 focused checks,8 NIF parses,44 current-KF coverage poses,
54 lower/18 upper depth views, all actual strip outer facets in12poses,
61 renders/24 reviewed bed pairs and exact17-part/39-bone Blender readback.
Ordinary female Dark Elf PLAYER front/back and hip closeup also inspected
in a private OpenMW fixture. Entire upper/non-lower native records and30
DDS/FP/addon resources remain exact. Native continuous bed/all races/gear/
furniture/crowd performance and user appearance acceptance remain UNTESTED.
[Comparisons, model and bounded checks](../assets/bodies/female_fit_v1/robert_compact_linen_v9/README.md).

### Historical actual lower linen strips V8 — 2026-11-21

DECIDED / IMPLEMENTED / INSTALLED TRIAL. The user now requests actual
separate strips like the upper band, superseding V7's relief-only lower.
Keep all four V7 pieces exact, including the entire corrected upper and
closed opaque pelvic base. Add three solid cloth strips cut from the base's
material triangles; preserve its full barycentric binding on both thickness
lanes and real rim walls. The source texture/UV/rig/materials/DDS/FP/BODY
addon remain exact. Only Groin1 geometry/skin-instance/weight records may
change in the eight owned TP models. No external dependency edits.

Central art profile: `tools/body_assets/robert_compact_linen_v8.json`.
Centres Z78.35/80.45/82.35, widths2.6/2.65/2.1, front slope1.6/rear−0.55,
outward clearances0.045/0.125/0.205, thickness0.055. Clip the lowest strip
at Z77 rather than wrapping it into the front hip articulation. The original
lower cutoff at Z76.13 flipped two facets in one actual bed-rise sample;
retain its rejected evidence. The opaque V7 base is not cut or displaced.

The existing authoring/native pipeline concatenates seven pieces into the
same two BODY slots. Mixed native lower geometry retains an exact paired
base followed by actual solid strips. Cycles substitutes only the verified
paired-base reverse faces; every solid face and native culling remains active.
All native topology is saved in the Blender inspection file with provenance.
TESTED bounded:26 focused checks,8 NIF parses; all four V7 authored pieces
and all non-lower native records exact. Retain44 current-KF poses,54 lower/
18 upper depth views. Every native outer strip facet passes orientation/area
in12 sampled poses, without skipped faces.61 renders/24 bed pairs, exact
17-part/39-bone saved-scene readback and native ordinary PLAYER front/back/
hip closeup also pass. Native continuous bed/full races/gear/furniture/crowd
performance and user art acceptance remain UNTESTED. Actual lower43904verts/
64280faces remains within16-bit limits; additional strips need a budget review.
[Model, comparison and exact verification scope](../assets/bodies/female_fit_v1/robert_compact_linen_v8/README.md).

### Historical calm linen and posterior upper follow V7 — 2026-11-21

DECIDED / IMPLEMENTED / INSTALLED TRIAL. User approval permits the upper
posterior correction alongside softer lower windings/weave/edges. Restore
posterior source arm/clavicle retention (cosine0.3–0.7,strength1) through the
existing binding helper; re-fit the neutral-A top boundary with the original
2.4 solve bracket. All overlap pieces retain the shared core field. The
anterior upper geometry/normals/full binding stay exact; only the posterior
upper and lower cloth change. Frozen body6158/skin/rig/materials/DDS/FP/addon
remain exact. Explicit profile `modifiedNativeSlots` allows only both clothing
data/instance/weight records while all other native records stay protected.

Use two parallel0.19/0.17 lap reliefs (width0.8,front1.6/rear−0.55), aligned
cloth UVs, a soft0.045 waist roll and0.025 posterior-only leg-edge turn.
Unrestricted leg relief failed the front bed gate and is rejected. The
final roll leaves the anterior and extreme side fit exact. Keep the same
35794 clothing vertices/four pieces/two slots and thin paired lower surface.
Art profile: `tools/body_assets/robert_compact_linen_v7.json`.

TESTED bounded:24 focused checks,8 changed NIF parses,44 current-KF poses,
54 lower depth views/6 old side witnesses,18 new upper posterior views with
66 source-skin samples and144 inner-core samples in6bed+A/raised poses.
The old V6 fails the new back gate with72 exposures; V7 has zero. Neutral-A
back height span is0.000045; minimum sampled inner upper gap0.082.61 renders/
24 bed pairs and strict17-part/39-bone Blender readback pass. V6 garment output
reproduces exactly. Ordinary female Dark Elf PLAYER front/back also inspected
in an isolated OpenMW fixture using production BODY records.

PARTIAL native TESTED standing only; actual bed transitions, all continuous
motion/races/gear/mattress contacts and final user acceptance remain UNTESTED.
Near-opening contact diagnostics and source Robert seams remain explicit;
no global collision-free claim. [Comparisons, Blender and native evidence](../assets/bodies/female_fit_v1/robert_compact_linen_v7/README.md).

### Historical clearer lower windings V6 — 2026-11-21

DECIDED / IMPLEMENTED / INSTALLED TRIAL; native appearance and final user acceptance
UNTESTED. The user requests clearer winding like the upper band. Keep V5's
single thin paired surface, taut rear and protected leg-edge fit; use two
broader diagonal lap reliefs with opposing front slopes, small parallel
creases and denser local refinement. No separate intersecting strip or
displaced inner sheet. Body6158, complete upper, skin/rig/DDS/FP/addon are frozen.
Art profile: `tools/body_assets/robert_compact_linen_v6.json`.
TESTED bounded:23 focused checks,8 changed NIF parses,44 actual-KF pose gates,
54 depth-camera views/6 historical witnesses,61 renders/24 reviewed bed pairs
and strict saved-scene readback. The lower has12856 vertices/25108 faces;
whole clothing35794 vertices. All non-lower native records and30 other runtime
assets remain exact. Known inherited upper back intersections and nonzero
near-opening contact diagnostics remain; full native appearance/motion and
final user acceptance are UNTESTED.
[Current art/check receipts](../assets/bodies/female_fit_v1/robert_compact_linen_v6/README.md).

### Historical wrapped lower cloth V5 — 2026-11-21

DECIDED / IMPLEMENTED / INSTALLED TRIAL; native appearance/motion and final
user acceptance UNTESTED.
The user requests wound cloth and modest volume, plus a rear surface that
bridges the buttock cleft instead of closely tracing it. Extend the same
pelvic helper with optional rear-section fitting, continuous cloth UVs and
outward relief folds/waist roll. Keep one thin paired lower surface, full
coverage and the V4 openings; no loose skirt or offset inner sheet.
Skin6158, source skin UV/weights/rig, the entire V4 upper, all DDS, FP and
addon are frozen. Art settings: `tools/body_assets/robert_compact_linen_v5.json`.
Use a0.28-native-unit diagonal raised lap,0.10 secondary fold and small
waist roll, refined aboveZ77 with side relief faded over absX9–10.5. Protect
the extreme leg-edge facets with their exact V4 coordinates/full weights.
The lower has4132 vertices/7848 faces including reverse pairs. The actual
volume is outward surface relief, not a displaced inner sheet.

TESTED bounded:23 focused checks,8 changed NIF parses, exact full-owner/V4
reproduction,44 current-KF pose gates,54 dense camera views and6 historical
pixel witnesses,61 renders and strict saved-scene readback. All defined visible-coverage gates pass; rear depression
decreases96.76% at three measured sections. Contact diagnostics near openings
remain nonzero and do not certify global containment. New rear bed views
also expose inherited upper-band skin intersections in both V4/V5; the upper
is byte-identical and remains outside this lower-only change. Native
materials, continuous motion/races/gear and mattress placements still need
game review. [Comparisons, Blender scene and exact receipts](../assets/bodies/female_fit_v1/robert_compact_linen_v5/README.md).

### Historical simple full-coverage linen V4 — 2026-11-21

DECIDED / IMPLEMENTED / INSTALLED TRIAL; installation/check receipts are in
the linked evidence. Replace the old seven-piece lower skirt assembly with
one broad-sided pelvic linen panel. It follows frozen Groin0 skin topology,
UV charts and source weights, with a new waist cut and two leg openings.
Coincident front/back faces have opposite normals/winding and identical UV/
weights. There is no offset inner sheet or opening wall: a thick trial's
inner layer emerged above the outer during bed folds and self-shadowed black.
The string-like original Groin1 underwear is not the shape reference.
Remove the free hem, knot, overlap ends and separate hidden liner.

The apparent transparency was not alpha: V3 linen alpha is opaque and its
shells have thickness, but actual bed poses invert/collapse the skirt faces.
Use derived pelvic weights with a small static cloth-only thigh→pelvis
correction, plus a waist clearance ramp for new cut vertices. Neither body nor
KF is changed. The accepted upper style/rear rest-cut is retained; anterior
source arm-follow and a small front margin correct inherited bed exposure.
Use the existing garment/native-delivery owner, profile
`tools/body_assets/robert_compact_linen_v4.json`, and the exact V2 linen DDS.
All15 skin record sets, native rig, other DDS, FP meshes and BODY addon remain
unchanged. Keep credited Robert/Moranar derivation explicit for the lower.

Actual-KF mesh review is offline evidence, not native gameplay confirmation.
The Blender reviewer verifies the native coincident pairs, then displays an
equivalent single surface with two-sided shading to avoid Cycles' false
coplanar transparent-backface mottling; complete native faces are retained in
scene properties. It does not alter posed coordinates or source normals.
Full-profile motion, bed/mattress placements, races/gear and final appearance
remain UNTESTED.22 focused checks,16 native parses,44 posed coverage checks,
12 dense views,3729 sampled winding poses and saved-scene readback pass on the
current bed bank. [Comparisons, Blender model and exact checks](../assets/bodies/female_fit_v1/robert_compact_linen_v4/README.md).

### Historical linen fit V3 — 2026-11-20

DECIDED / IMPLEMENTED / INSTALLED TRIAL. Tighten owned cloth only, keeping
frozen Robert6158 and the V2 linen DDS exact. Chest clearance0.55→0.18,
thickness0.075→0.04; hips upper0.30→0.14, thickness0.085→0.045, lower0.34
fading over fractions0.25–0.65 to retain hem movement room. Overlap gaps and
shells are thinner. Ten pieces/41,654 vertices still occupy two native slots.

The earlier rear U arose from arm weights: A height span1.557238 despite a
flat rest cut. Preserve ordinary arm-follow; solve a static neutral-A top
boundary through the existing SkinSurface/transfer/binding owner. Rest offsets
reach−1.411835 and fade out toward the front; regenerate the full garment,
UVs/normals and weights from that cut. A rear span is0.000043, centre104.8;
T/raised move naturally. The rejected torso-anchored trial caused visible
raised-side cuts. The new contact gate includes that negative control.
Active art profile: `tools/body_assets/robert_compact_linen_v3.json`.

TESTED bounded:20 focused assertions,8 changed NIF parses, independent native
cloth data/preservation, A edge and chest A/raised contact samples. All five
chest sample sets are positive. Existing seated hip contact warning remains;
no global cloth/contact PASS is implied. V1/V2 authoring outputs reproduce
byte-identically. Blender current A assembly/packed textures reopen correctly.
PARTIAL native TESTED: ordinary female Dark Elf PLAYER front/back/side in a
private fixture, same production BODY registrations. Native rear hip hem has
an asymmetric step in this stance; seated/full hip drape remains open. Full
real motion/races/gear/light and user art acceptance are UNTESTED.
[Evidence, model and actual game captures](../assets/bodies/female_fit_v1/robert_compact_linen_v3/README.md).

### Historical linen concept-fit V2 — 2026-11-20

DECIDED / IMPLEMENTED / INSTALLED TRIAL: match the user's marked placement
and selected А construction while preserving the frozen body. Chest top is
106.9 in front and104.8 at rear centre, with a smooth transition; the back
is a narrower band below the scapulae. Keep lower chest99.6–99.8. Raise hip
top to83.0, slight front dip to82.3, retaining lower66.5; knot follows82.35.
Use narrow crossing chest layers, soft diagonal hip folds gathered toward the
left knot and fine turned edges. Keep the original hidden pelvic liner shape.

Extend the existing generator with opt-in gathered folds/overlap/edge fields;
old V1 generates byte-identically. Active profile is
`tools/body_assets/robert_compact_linen_v2.json`; ten pieces/30,526 vertices
still merge into the same two native slots. A new imagegen-owned linen tile
uses physical repeat14 and encodes as2048/DXT1/full mips. All15 skin native
record sets across8 races, prior skin/old source-cloth/FP DDS,8 FP NIFs, rig
and addon remain exact. Only the8 TP cloth assemblies and owned linen DDS change.

TESTED bounded checks and native parser are recorded with matched actual3D
front/back/side/oblique and five authored pose comparisons. The saved Blender
scene opens on the current A-pose assembly, with prior underwear isolated and
hidden and textures packed. Complete native animation/material, race/gear/
lighting and final user art acceptance remain UNTESTED. Preserve source body
UV/joint artifacts and keep the failed body7/test race retired.
[Comparisons, Blender scene and exact checks](../assets/bodies/female_fit_v1/robert_compact_linen_v2/README.md).

### Historical compact linen V1 on the frozen Robert body — 2026-11-20

DECIDED / IMPLEMENTED / INSTALLED TRIAL: replace only the two underwear parts
for all eight current female races with selected А opaque unbleached linen.
Use a narrow strapless chest wrap and short hip wrap, small left knot/tails,
real thickness/overlaps and a hidden pelvis-held loin strip. The lower hem
has limited front ease for the reviewed stride. It rises when seated; the
liner maintains pelvic coverage. No sewn shorts or modern cup construction.

Extend the existing garment/native Visuals builder. The art profile is
`tools/body_assets/robert_compact_linen_v1.json`; the delivery profile pins its
generated garment hash. Ten own cloth pieces combine into the existing two
native slots; one1024/DXT1/full-mip owned linen DDS is added. All15 skin
geometry/skin/bind record blocks in each of8 TP NIFs, all previous skin/cloth/
FP DDS,8 FP NIFs and the addon are byte-identical to the pre-task component.
Robert/Moranar body credits remain; source dependencies stay read-only.

TESTED bounded: component/texture/FP/garment checks, native parser and matched
actual-mesh front/back/side/oblique views plus five authored pose recipes.
38 chest and38 pelvic samples per pose are covered;12 anterior thigh samples
are checked in upright poses only. Open hems invalidate global containment;
these ROI checks do not prove absence of every cloth/skin intersection.
Native animation/material/equipment/race/light and final user acceptance
remain UNTESTED. Existing Robert joint/UV artifacts are outside this change.
[Build, comparisons and exact limits](../assets/bodies/female_fit_v1/robert_compact_linen_v1/README.md).

### First-person nail/phalange refinement V2 — 2026-11-20

DECIDED / IMPLEMENTED / INSTALLED TRIAL: use actual first-person cast/readied
poses for comparisons. Refine the ten separate nail mesh/UV components and
phalange folds on8 dedicated4K FP hand textures,13 mips. FP NIF references
only change; actual FP geometry/normals/UV/full weights/rig, third-person
models, all previous V1 body/foot/cloth DDS, addon and gameplay remain exact.
The prior guide incorrectly called the isolated nail islands finger pads;
their real topology/distal+U orientation is now independently checked.
Art config: `tools/body_assets/robert_fp_hands_v2.json`.

TESTED: actual mapped KF-pose comparisons inspected; component and V1/FP
resource checks recorded in the evidence. Native V1 cast baseline captured.
V2 native appearance and revised native readied freeze remain UNTESTED: CUA
became unavailable mid-task. Paired Blender images must never be called game
screenshots. Full-profile/race/gear/lighting and user acceptance remain open.
[Evidence, prompts and reproduction](../assets/bodies/female_fit_v1/robert_hands_feet_v2/README.md).

### Robert hands/feet local texture refinement V1 — 2026-11-20

DECIDED / IMPLEMENTED / INSTALLED TRIAL: refine only hands, feet and their
nails/creases for the eight current female races, including first-person hands.
Use imagegen-authored local UV-island detail with deterministic colour-preserving
packing inside the existing Visuals builder. Retain2K/DXT1/full mips, race RGB
pigment/broad lighting, protected unrelated UV blocks, original cloth, all
native models/UV/skin/rig/addon/registration and external sources. No normal
maps, broader skin repaint, male/beast/equipment change or global4K redesign.

TESTED:6 component plus3 independent DDS/UV/source/FP checks; matched actual
3D hand-back/palm/foot/sole comparisons inspected. New native appearance and
final user acceptance UNTESTED; previous native screenshots predate this pass.
Art settings: `tools/body_assets/robert_hands_feet_v1.json`.
[Prompt, actual comparisons, boundaries and installation](../assets/bodies/female_fit_v1/robert_hands_feet_v1/README.md).

### Historical Robert texture quality assessment — 2026-11-20

AUDITED, no replacement IMPLEMENTED: current12 DDS match original Robert
exactly. Ordinary humanoid skin is already2048×2048; female underwear512×512.
Visual review suggests targeted repaint of broad painted lighting, hands/feet
and cloth detail may help more than an upscale alone. One original-UV female
Imperial pilot is a recommendation, not an approved global texture redesign.
Head/body colour, mapped seams and varied native lighting must be compared
before accepting a replacement; expected improvement remains UNTESTED.
[Inventory, untouched crops and assessment](../assets/bodies/female_fit_v1/robert_texture_audit_20261120/README.md).

## MPFB face variation trial — 2026-11-20

TESTED in Blender 4.5.16 LTS with the official MPFB 2.0.18 extension.
Two adult female faces use the same source character, UV layout and existing
V2 head extraction. Each head has 4,233 vertices and 4,208 faces. The saved
heads have 9 and 11 editable shape keys. Both loaded with MPFB disabled.
A chin-width slider moved the mesh and restored the saved shape when reset.
[Editable scene](../assets/mpfb_face_trial/MPFB_Faces.blend) ·
[Front and three-quarter comparison](../assets/mpfb_face_trial/MPFB_Faces.png).

The chin-height control at 0.25 moved 13 of the 48 vertices along the lower
neck boundary by up to 1.96 mm at the source scale. For head A, a short strip
joins that loop to the 36 distinct points on the upper edge of the ordinary
female Robert neck. Both expression shapes keep the attachment edge fixed.

In OpenMW 0.51.0 a female Breton using the Requiem Visuals body turned her
head 35° in both directions with no visible opening at the join. Both eyelids
closed during an automatic blink, and the mouth opened and closed during
the vanilla voiced greeting `Hlo_BF001.mp3`. The head uses vertex colours.
A faint skin boundary remains in the project's shader settings. With default
renderer settings the neck appeared much redder than the face in the same
cell. Coverage is limited to head A on this body and this interior.
[Head A NIF](../assets/mpfb_face_trial/openmw/Head_A_Robert.nif) ·
[Native views](../assets/mpfb_face_trial/openmw/Head_A_OpenMW.png) ·
[Blink and speech](../assets/mpfb_face_trial/openmw/Head_A_Expressions.gif).

Three MakeHuman diffuse maps were adapted for the Breton variant of head A.
All use the Robert neck colour around the joined edge. The middle-aged skin
(variant 3) gave the closest cheek-to-neck colour match in the neutral studio
and was also inspected under warm lighting. With the default renderer the
red cast in the test cell now affects both the textured head and the body.
In a separate fit check, the stock `b_n_breton_f_hair_01` intersected the
eyes and exposed the crown. This head shape still needs a hair fit pass.
[Three skins in OpenMW](../assets/mpfb_face_trial/openmw/skin_comparison/Breton_Skins_OpenMW.png) ·
[Selected skin under two lights](../assets/mpfb_face_trial/openmw/skin_comparison/Breton_Skin_3_Light.png) ·
[Optional Breton sample addon, NIFs, textures and credits](../assets/mpfb_face_trial/openmw/skin_comparison/Breton_Head_Skins.zip).

The Breton V4 geometric foundation uses the approved Requiem Visuals Robert body with its original
chest contours and compact linen. The extra shoulder and waist widening was
rejected because it stretched the chest. `req_preview_breton_v4` is the normal
preview NPC. The existing `req_breton_frame_v1` record also uses the approved
body so previously placed trial NPCs retain their IDs. Both heads use the
same head resource. In the neutral stance the chosen body's outer shoulder breadth
is 36.35 cm and waist breadth is 18.07 cm.
[Authoritative V4 geometry](../assets/mpfb_face_trial/openmw/robert_fit_v4/Breton_Robert_V4.blend) ·
[Historical width comparison](../assets/mpfb_face_trial/openmw/breton_frame_v1/Breton_Shoulders_Waist_Comparison.png) ·
[Launcher instructions](../../optional/requiem_visuals/README.md#примерка-головы-бретонки-v4-в-обычной-игре).

2026-11-22 — DECIDED / IMPLEMENTED: the user explicitly selects that exact V4
Blender scene and rejects stock Morrowind hair. The existing optional preview
now uses fitted MakeHuman CC0 `bob01` hair, original strand UV/RGBA and two
new native resources. Both preview NPC IDs and the addon name remain stable.
The V5 authoring scene preserves all18 original mesh coordinates, polygons,
matrices, UV, weights and Basis/Talk/Blink keys exactly. Only hair, head-collar
normals and albedo change; no ordinary body/skeleton or NPC head replacement.
The asymmetrical fringe covers one eye by source design; hairstyle selection
and appearance are provisional. Retain CC0 source provenance/credits.

TESTED: saved-scene readback;5 focused source/export/record/alpha checks;
6 shared hand/FP texture checks; two NIF parses. Native OpenMW0.51 neutral
front/strand alpha and live automatic blink are inspected. The later native
view sequence ended when the game closed; full V5 head-turn/speech, back,
warm/cool light, helmets, normal-save replay and final acceptance remain
UNTESTED. KNOWN ISSUE: neck/nape skin/shading boundary still visible;
source strand silhouettes/detail need art review. Prior V4 speech/turn
evidence is not promoted to V5 native coverage.
[Current V5 Blender model, portraits and exact limits](../assets/mpfb_face_trial/openmw/robert_fit_v5/README.md).

## Shared female body and optional component — 2026-11-18

### Dark Seducer continuation on the minimal Robert body

2026-11-25 — DECIDED / IMPLEMENTED V29. Judge the leather cut in a T pose
and with both arms raised, using a drawing and a real model view for each.
Keep the tight inner fit requested in V25. Form the outside across the
sternum and underbust so the front reads as a continuous piece of leather.
Maintain the twin-arched hem and the open back. The flank rises into the rear
support above the belt. TESTED in Blender, including both sides of the formed
chest, the posed armholes and the full garment in the raised pose. OpenMW
appearance and continuous game motion remain UNTESTED.
[V29 comparisons, editable model and fit evidence](../assets/dark_seducer/frame_fit_v29/README.md).

2026-11-25 — DECIDED. Judge the cuirass against the broad views of the
selected leather V2 drawing at full-character scale. The front hem has two
arches with a low point at the center and on each flank. The side leather
deepens below the armhole and its hem rises toward the rear belt. The collar
stands high at the nape and slopes toward the front split. Preserve the
close fit to the Robert chest specified for V25 and the open arched back.
Buckle tilt and stitch placement do not drive further silhouette work.
IMPLEMENTED in the V28 profile. TESTED in Blender across six saved
assemblies, five garment poses and four head positions. OpenMW appearance
and continuous animation remain UNTESTED.
[V28 model and silhouette comparison](../assets/dark_seducer/frame_fit_v28/README.md).

2026-11-24 — DECIDED / IMPLEMENTED in the V27 art profile. The selected
leather V2 drawing defines both marked junctions on the exposed back. Carry
the shoulder through a short rounded turn into the upper buckle. The side
panel slopes down toward the lower side buckle and rounds under it. Seat the
side buckle on the diagonal strap above the straight central belt. Retain
the V25 front fit and the frozen Robert body and rig. Judge those transitions
in rear and oblique views and in close-up before proceeding to front metal.
TESTED in Blender. Both saved-scene readers passed. Six assemblies retain the
protected body, head, rig, hair and other armor. Five cuirass poses and four
head positions pass the intersection checks. The 4,420 front samples remain
within the fit target. Inspect the residual oblique buckle tilt and shallow
side panel in the matched views. User acceptance and OpenMW remain UNTESTED.
[V27 construction and review](../assets/dark_seducer/frame_fit_v27/README.md).

2026-11-24 — DECIDED / IMPLEMENTED V26 visible rear leather construction:
the user requests a close match to the selected V2 back because this leather
will remain exposed without rear plates. Retain V25 breast fit and all frozen
BODY/head/rig/Hair/other armor. Replace the house-shaped cut with a rounded
X/Z cubic arch, narrow actual side supports and smooth outer-yoke tapers.
Straighten the rear hem/cross-strap, align collar/central seams, add three real
overlap straps with punched overlay holes, rounded tails and five readable
square thick buckle frames with correctly directed pins. Foundation remains
under the punched overlap layers; this is not functional buckle/cloth physics.
The existing owner used the centralized V26 art profile for this stage.
Only the rear lower strap blends to a single original axial back donor
(Spine2 .8054112393 / Spine1 .1945887607), smoothly returning to nearest-torso
weights outside its declared band. This removes the unwanted arm pull while
preserving BODY and the39-bone rig. Both readers independently verify the policy.
TESTED: both final readers PASS, six protected scenes exact; five CU poses/
four Head cases have zero measured BODY/head crossings, all35 CU shells and
source bindings pass. Fourteen independent rear stations and complete bar
boundary chains pass; largest posed edge Zspan is0.000946865native. Raw main
has zero folded/degenerate/winding/nonmanifold faces. Same4,420 breast probes
retain their fit, max before/after gap delta9.536743e-7native. Old V25 optional-
policy regression and explicit missing/reversed/bowed-edge controls pass.
Remaining rough collar-edge stitches, simplified finish, native/KF/swept motion
and final user art acceptance are UNTESTED/retained prototype limits.
[V26 model, comparisons and bounded evidence](../assets/dark_seducer/frame_fit_v26/README.md).

2026-11-23 — DECIDED / IMPLEMENTED V24–V25 leather fit correction:
the user rejected the V23 shoulder bite/projecting tongue and explicitly asks
the leather cuirass to follow the actual breast shape as closely as possible.
V24 replaces the upper armhole with a rounded physical contour; V25 retains
that correction and conforms the breast region to the frozen BODY surface.
This latest instruction supersedes the earlier smoothed front-envelope drape
in that region. Keep the selected V2 construction, opaque chest, open abdomen
and central back; no body, head, rig or other armor changes. Steel is deferred.
The existing cuirass owner stores original torso anchors/normals, uses a
0.16-native midsurface offset and existing 0.18-native leather thickness,
and smoothly blends outside the breast fit while protecting the upper armhole.
The retained old front-envelope stage is disabled in V25: its lateral blend
caused raw folded facets in a rejected trial. V26 retains this fit decision.
[Current model, actual comparisons and bounded verification](../assets/dark_seducer/frame_fit_v25/README.md).
TESTED: both fresh saved-scene readers PASS; six protected assemblies remain
exact, five garment poses/four Head cases have zero measured BODY/head crossings.
On identical4,420 rest-T BODY witnesses, median inner +Y gap falls0.860908→
0.088858native and maximum2.143280→0.161917; no missing/ambiguous/behind samples.
Actual raw main facets have zero degeneracy, winding or opposite-normal pairs.
Native/swept motion and final user art acceptance remain UNTESTED; deeper
lower side armholes and inherited lower-garment movement issues remain.

2026-11-22 — DECIDED / IMPLEMENTED V23 leather foundation only:
the user selected the final leather V2 drawing for modeling before any steel.
Extend the existing cuirass owner with a connected source-derived leather
front/shoulders/collar/back-support surface, real thickness, stitches and small
buckles. Transfer original torso skin weights without modifying BODY/head/rig.
Six matched directions and three detail pairs use actual model renders.
[Editable model, comparisons and verification](../assets/dark_seducer/frame_fit_v23/README.md).
TESTED: fresh standard and focused checks PASS; six original poses preserve
BODY/head/other armor/Hair/rig exactly, five foundation poses and four Head
cases have zero measured crossings. User art/native acceptance UNTESTED.
KNOWN ISSUE: side armhole remains deeper than V2; a higher side panel failed
arm clearance in T/A/stride and was rejected. Do not treat this as an approved
design change or exact six-view match. Grain/fasteners and some contours remain
simpler than the illustration. Historical V23 default is superseded by V25;
its upper-shoulder art assessment missed the user-identified contour defect.

2026-11-22 user correction — DECIDED staged cuirass construction:
first the complete leather foundation, then metal plates. The user rejected
the developing V22 shape and asked for multi-angle 2D sheets of both the
leather-only foundation and the metal cuirass without pauldrons before
further 3D work. The C1 removed-pauldron inset explicitly supplies a leather
underlayer across shoulder and rounded armhole. Build a coherent fitted
front/shoulder foundation with the existing open central back, rather than
disconnected perimeter strips. The lower cuirass must continue below the
breasts and hug the ribs. Keep B4, the grey/green palette and protected body/rig.
[New 2D construction proposals](../assets/dark_seducer/cuirass_construction_v1/README.md)
are IMPLEMENTED; leather V2 was subsequently selected for V23 above. The
[V22 draft](../assets/dark_seducer/frame_fit_v22/README.md) is visually rejected
and has no final six-scene QA. V21 is the preserved technical baseline,
not an artistically accepted cuirass; later leather revisions own the default.

2026-11-21 — historical DECIDED / IMPLEMENTED V21 authoring assembly:
[cuirass without pauldrons, editable model and evidence](../assets/dark_seducer/frame_fit_v21/README.md).
Evaluate the next cuirass revision with zero pauldron objects in every stored
pose; B4's reduced forward pauldrons remain the eventual design direction.
Extend the existing cuirass owner: smooth pressed front, shorter leaf faces,
scalloped underbust with one common lower hem, real split collar lofted between
its actual front attachment and top neck ring, fitted shoulder bridges and
per-point rear buckles. Keep chest opaque, abdomen/back open. Two declared
Cuirass-only brushed steel/silver variants preserve every other shader.
Decorations fit the evaluated metal; no anatomy, rig or lower-armor redesign.
V20 is the protected lower-armor baseline; the existing hair obstacle owner
may refit strands to the new upper assembly without a hairstyle change.
Static mesh/contact tests, actual art review and native/game acceptance stay
separate. S-leaf detail remains simpler than the concept; no exact-copy claim.
TESTED final post-loft: standard saved-scene readback and focused cuirass QA
PASS; all6 scenes protect BODY/head/other armor/rig exactly, static torso/head
contacts and opaque coverage pass. Actual final12-image review is recorded.
Native export, production bindings and inherited moving-cloth failures remain
outside this authoring step. Final receipts and precise limits live in the
linked study; no gameplay/save/installation or third-party edits.

2026-11-21 — Three editable face and hair studies on the V17 fitting are available for art selection. The user requested bare-headed portraits while the helmet is unfinished. The selected face and hairstyle are pending. [Portraits and Blender scenes](../assets/dark_seducer/face_hair_study_v1/README.md).

2026-11-21 user correction — DECIDED / IMPLEMENTED V20, current authoring model:
[three-curve comparison, model and evidence](../assets/dark_seducer/frame_fit_v20/README.md).
The previous V19 local review missed bend direction. Recut the front exposed
neck to bow toward the central cloth, reveal a rounded cloth-facing rear root
behind the upper nose, and give the long rear margin an S-curve: steep at both
ends and more diagonal in the middle. Whole-cut endpoints, raised teeth and the body-following envelope,
normal offsets, walls, rim/upper ornament and cloth settings remain V19-exact.
The internal rear neck moves clothward to avoid a returning hook; its return
relief controls0/1 refit inside the new throat. Other motif/finish settings stay
exact. Both notches have G1 tangents; equal parameter speed is not claimed.
The pinned101×81 chart is rebaked through the existing offline owner; actual
cloth coordinates may refit through the same SOURCE owner. No new runtime owner.

The final direct/oblique views and three dedicated close-ups were compared
again for signed curvature, not just backing and overlap. An analytical
projection diagnostic separately confirms front bow reversal and rear S;
it includes hidden curves and does not certify rendered silhouette or exact
concept proportions. User art and native-game acceptance remain UNTESTED.

TESTED: all11 focused receipts PASS, plus the additional exact V19 delta guard.
BODY/head/Belt/other armor/39-bone rig and all upper leaf/trim data remain exact
across5 poses, coordinate error0.0. Complete SOURCE and actual wall/stack checks
pass; T/A/cast all contacts0, all5 metal stacks and actual Belt T/stride0.
Full motion remains TESTED FAIL: stride cloth3312/all7876 and attachment/lining12;
sit BODY1213, cloth7301/all15724, new-garment/BODY1545, lining/BODY678,
attachment/lining12040 and laps1741; moving waist/seated seats unfinished.
V20 became renderer default at this step; V21 above now owns that default.
For this historical plate revision, V17 is numeric baseline, V19 the visual before image.

2026-11-21 previous — DECIDED / IMPLEMENTED V19, curvature correction required:
[final local comparison, editable model and exact limits](../assets/dark_seducer/frame_fit_v19/README.md).
The user's repeat-review requirement was completed on the final saved model.
Both circled junctions now have continuous lower backing behind the upper
nose, short raised teeth and curved returns. The front has a shallow concave
neck; the rear tooth sits below the rounded upper nose instead of ending in
a vertical post. The return is relief on the lower leaf, not a third scale.
The historical five-view review reported a bounded structural art PASS but
missed signed curvature; that judgement is superseded by V20 above. Minor
segmented front-return sheen and broader drawing differences remain.
User art acceptance and native delivery are UNTESTED.

Extend existing plate/chart/cloth owners: pinned unfolded lower101×81 cut,
physical trim/inlay projection onto actual outer triangles, full analytical
lower-wall offset0.40 native and lower-only normal spacing. Upper remains
57×49 and exactly frozen with all its trim/ornament. BODY/head/Belt/other armor/
39-bone rig remain exact across5 poses, coordinate error0.0. The owned cloth
refits only declared upper tabard widths and outer-panel base lift through
the existing complete SOURCE map/weight owner. Palette and shell factor1.1
remain unchanged. V19 is now the renderer default; V17 is the numeric baseline.

TESTED:11 focused positives, including actual SOURCE negatives, exact upper
preservation, chart/wall/projection controls, closed shells/finishes/nesting
and7-scene finite readback (4,428,088 evaluated vertices). T/A/cast all cloth/
BODY/arms0; all5 stacks,4 stride attachment seats,all20 axis gates and actual
Belt T/stride0 pass. Nine final PNG hashes are explicitly visually inspected.
Full motion remains TESTED FAIL: stride cloth3234/all7788, attachment/lining12;
sit BODY1289, cloth7234/all15644, new-garment/BODY1545, lining/BODY678,
attachment/lining12007 and laps1759; moving waist/seated seats unfinished.
These are actual denser-mesh counts, not unchanged V17 data or collision area.

2026-11-21 latest trial — IMPLEMENTED V18 / KNOWN ISSUE, not selected:
[actual concept comparison and failed trial](../assets/dark_seducer/frame_fit_v18/README.md).
The user rejects the enlarged open front neck and asks for another explicit
comparison. Current V18 restores lower backing behind the upper nose but
still has a straight triangular front, a blunt vertical rear root and stretched
ornament; do not claim concept conformity. The intended construction is a
continuous hidden lower root, short raised front tooth with a shallow concave
neck and a compact diagonal rear junction. Stabilize that visible outline
before composing ornament in physical leaf coordinates. Upper leaf/envelope,
wall thickness, BODY and Belt are not to be enlarged to conceal differences.
Saved V18 canonical construction is TESTED FAIL (T/A/cast all cloth1044);
only scope and bounded stack/attachment/Belt witnesses ran. Primary/plates/
finite final suites NOT RUN; no final PASS manifest. Native/user art UNTESTED.
At that rejected trial boundary V17 remained baseline/default. Later V19/V20
work supersedes the trial; V19's local art review was itself corrected above.

2026-11-21 baseline — DECIDED / IMPLEMENTED V17:
[concept contours, paired overlap and exact evidence](../assets/dark_seducer/frame_fit_v17/README.md).
The user requests C1-like outlines and explicitly includes relative placement
and overlap. Recut the two leaves together: less horizontal oval in front,
diagonal upper taper, compact curved lower front tip/concave neck and coherent
rear/lateral overlap. Use four pure cubic outline boundaries with continuous
join tangents. Preserve V16 fairBodySurface, normal offsets,0.40 walls, curl,
belt fit and approximate tip heights. The altered footprint requires owned
Skirt refit through the existing SOURCE/fair-cloth owner; BODY/head/rig/Belt
and unrelated armor remain exact. No new geometry or cloth pipeline.

Bounded TESTED:9 focused receipts pass, including exact protected five-pose
coordinate error0.0, full SOURCE binding controls, actual closed walls/1.1,
finishes/nesting and finite readback. T/A/cast construction is zero-contact;
all5 plate stacks,4 stride attachments/all20 axes and all actual Belt T/stride
contacts pass. The minimum rivet-axis dot0.940710646 passes the unchanged0.85
limit but is less perpendicular than V16; do not claim identical seat quality.
Actual matched renders were inspected;16 named image files are recorded.
Shared angle/height coverage is53.32→57.64% upper and34.20→35.49% lower,
with median layer gap~2mm. These are projection diagnostics, not exact hidden
C1 area or art/contact PASS. Full moving construction is TESTED FAIL: stride
cloth2388/all5742, seated Hip/BODY611, cloth6401/all13778 plus waist/laps/seated
attachments. Native delivery and user art acceptance remain UNTESTED.

Historical V16 — DECIDED / IMPLEMENTED fair body-following plates:
[body-following fair plates and exact evidence](../assets/dark_seducer/frame_fit_v16/README.md).
The user rejects broad lower waviness and an oversized upper pocket, and asks
for the short turned upper root shown in C1. Both leaves now use one convex
power2.5 superellipse with global cubic height radii and analytic normal layer
offsets. Bypass worst-case lift, domes and summed local radial fields. Recut
both upper margins below the fixed belt instead of inflating the whole face.
Only the highest root turns outward0.18/up0.04 native. Both walls stay0.40.

The owned textile refits beneath the new metal through its existing SOURCE
owner. Base and fold caps reserve the same normal-projected wall/layer depth;
a radial-only fold cap could reintroduce an outer-panel crossing. Keep the
BODY floor and actual SOURCE bindings. This supersedes V15's revision-specific
cloth freeze only as required for the new fit. BODY/head/39-bone rig/Belt and
unrelated armor remain protected by the exact fit-scope comparison.

Bounded TESTED: all16 positive receipts pass. T/A/cast construction has zero
BODY/cloth/arm crossings; all5 actual plate stacks,4 stride attachments and
all20 rivet axes pass. All actual Belt objects have T/stride0 crossings.
Protected BODY/head/Belt/other armor and39-bone rig are exact across5 poses,
coordinate error0.0; full SOURCE cloth bindings are independently verified.
Whole lit/clay/normal views show smooth faces and a close short upper curl;
30 explicitly named images were inspected. Shared physical rays measure
upper garment gap~9mm median (V15~20mm), lower~3mm (V15~5mm); free-edge p95/max
do not improve everywhere. Rays are not contact or artistic acceptance gates.
Canonical full motion is TESTED FAIL: stride cloth2781/all6333, seated
Hip/BODY885, cloth6676/all14113, plus waist/laps/attachment distances unfinished.
These are current V16 counts, not unchanged V15 results. Native delivery and
user art acceptance remain UNTESTED.

Historical V15 — DECIDED / IMPLEMENTED smooth lower-plate forming:
[model and evidence](../assets/dark_seducer/frame_fit_v15/README.md).
The user's close rear-oblique view revealed a real V14 dent beneath the upper
tip. Both walls retained0.40 native; independent per-corner nesting changed
the lower exterior. Zero crossings did not certify formed-surface quality.
Use explicit broad analytic rest forms in the existing leaf/chart owner;
this opt-in route bypasses both first-entry caps and iterative corner insets,
with no fallback. Keep historical V14 behavior behind its explicit profile.
The upper front/rear stand-off retains actual hand room; a broad lower bend
and monotone recut of its concealed root provide physical overlap room.
The root starts at source progress0.20 and returns to the original cut chart
by0.45; every later angle/height cut coordinate remains unchanged. Both
paired walls remain0.40 native. Central art values include upper0.60 stand-off,
0.12 high-rear relief, lower−0.38 broad bend and0.025 low-front relief. Move
suspension attachment progress0.18→0.24 so all fasteners seat inside the
actual broad steel face. Do not alter normals or acceptance values to pass.
Preserve BODY/head/39-bone rig, non-Hip geometry and pinned V13 garment support.
Inspect the reported rear tip and the entire lower exterior in real lit,
clay and normal views, including with upper leaf hidden. Actual source-grid
sections measure shape independently of wall thickness and contacts.
TESTED final:16 positive scene/fit/material/thickness/source/geometry/input/
finite receipts pass. Lower point turns93–94°→1.74°, with full-face clay/normal
inspection and actual sections. All non-Hip coordinates/UV/full weights/rig
are preserved across five poses (coordinate error0.0). T/A/cast construction
and all five actual core/trim stacks pass. Protected stride BODY/arms remain0;
all four stride attachments and all20 stored-pose rivet axes pass. Full moving
cloth/waist/seated fit remains TESTED FAIL; native delivery and user artistic
acceptance stay UNTESTED. No installed resource or gameplay change.

Historical V14 — DECIDED / IMPLEMENTED further plate thickness:
[model and verification](../assets/dark_seducer/frame_fit_v14/README.md).
Increase the real hip wall from0.24 to0.40 native (about3→5mm), retaining
its upper wrist exterior. Fit the lower actual core, rim and inlay beneath the
actual closed upper shell, including its inward face and cut walls. Use a
physical trim reserve rather than subtracting wall thickness twice. Near-cut
traces and exact triangle-contact witnesses constrain the original grid;
convergence requires zero actual core/trim crossings. Authoring and QA reuse
the same existing triangle-contact math. A smooth0.16-native front/rear flare
supplies underlap room outside the lateral wrist zone. No pose warp, BODY edit
or relaxed acceptance value is allowed; historical branches remain reproducible.
The accepted V13 garment support is pinned by exact profile hash. Cloth folds,
cut panels, belt, complete source weights and UVs stay frozen while actual metal
is fitted independently. The plate-only five-pose guard protects all non-Hip
surfaces. BODY6bf1/head/39-bone rig/upper armor/boots and palette stay frozen.
TESTED actual final: T/A/cast construction passes with zero transverse
contacts; all five plate core/trim stacks pass. Stride Hip/new-garment BODY
and arm contacts remain zero. The five-pose plate-only guard preserves all
non-Hip geometry/UV/full weights/rig with coordinate error0.0. Full stride/sit
construction remains TESTED FAIL for inherited fabric/waist/seated-fit issues.
Native delivery, complete animation and user art acceptance stay UNTESTED.

Historical V13 — DECIDED / IMPLEMENTED thicker leaves and cut cloth panels:
[model and verification](../assets/dark_seducer/frame_fit_v13/README.md).
The user requests visibly thicker plates and a skirt that reads as separate
pieces. Increase the actual hip shell from0.16 to0.24 native, retain the
original exterior seat and finish real closed cut walls in the existing silver.
Reserve0.44-native underlap room for the raised lower trim. Keep the wrist
sweep clear through the original exterior seat, without a pose-specific warp.
Retain disabled even-offset amplification and paired shell topology. Use six
broader source-mapped outer panels centered on front/back, twelve underlying
pleats, staggered hems, wider integrated facings and shallow turned lap edges.
The broad center piece hangs behind the shorter pointed tabard; side panels
have independent free cuts over the retained opaque lining. Whole cut pieces
receive subtle alternate weave directions. Preserve all source corners,
explicit diagonals and full source weights. Actual shell support, root ease
and nesting remain construction parameters, not relaxed fit tolerances.
Extend actual geometry QA to every outer-panel pair and actual steel/silver
shell-face assignments, including negative controls. BODY6bf1/head/39-bone
rig/upper armor/boots and the grey/green/black palette remain frozen against
V12. Broad outer pieces stop at nominal84.0; the hidden tabard roots narrow
under the belt while the free4.2-half-width portion stays unchanged. Preserve
ordered root laps instead of collapsing both closed shells to one plane.
TESTED: final scene/rest/selected-pose, five-pose frozen guard, material graphs,
actual thickness and source/waist/ray/hem/shell/finish/lap controls pass. T/A/cast
full construction has zero BODY/cloth/arm/belt/plate and outer-lap crossings;
all four attachments pass. TESTED FAIL: stride/sit full motion, moving waistband,
seated panel laps/attachments. Native rendering/export and art acceptance remain
UNTESTED. Actual receipts stay separate from resemblance to the drawings.
The actual regenerated stride has zero Hip-to-BODY and Hip-to-arm crossings;
verify these separately so the known moving-cloth FAIL cannot hide a regression.

Historical V12 — DECIDED / IMPLEMENTED substantial C1 refinement:
[model and exact evidence](../assets/dark_seducer/frame_fit_v12/README.md).
The user rejects V11 as sufficiently close to the reference in all three
areas. Continue within the existing garment owner: broad straight-sided V
tabards, continuous mitered sewn facings, broad pleat faces and actual angular
layered cut/facing rows shared with the lining. Keep full original source
weights, exact panel corners and frozen triangle diagonals. The independent
tabard chart preserves X/ordered sagged Z and fits its real inward shell to
the actual textile stack and belt inner face; source-normal offsets that
folded the root grid are superseded. Use a thin0.045-native overlay and a
small smooth rear belt allowance within the existing actual skin-fit bounds.
Add real closed buckle/frame/ring, domed studs, hole groups, bowed keepers,
sewn bound leather and scoped fine leather/silver materials. Swept unequal
leaves carry broader flat borders, dark reveals and distinct curling vines;
the existing nesting owner reserves their actual raised trim envelope with
0.24-native stack clearance, preserving the0.16 wall and original palettes.
No second cloth/rig owner. BODY6bf1/head/39-bone rig/upper armor/boots remain
frozen against V11; retain grey/green/black. Art values belong to V12.
Disable V12 shell even-offset corner amplification; its acute lower cusp
otherwise created an inward spike near7 native despite a0.16 wall. Preserve
legacy defaults. Add an actual all-vertex shell-offset gate, including corners,
with maximum1.1 times nominal. No existing fit/contact value is relaxed.
TESTED / bounded final: six saved scenes/rest groups, selected pose ROIs,
five-pose frozen guard, complete bindings/maps/materials, actual thickness
and source/waist/ray/hem/shell negative controls pass. T/A/cast full garment
construction has zero BODY/cloth/arm/belt/plate contacts; all attachments pass.
TESTED FAIL: stride/sit cloth/contact and moving waistband, seated attachments.
Native NIF/KF/DQ/material parity and user visual acceptance remain UNTESTED.
Coverage follows the measured upper/lower garment boundaries; above-cut holes
remain failures. Strict float64 recovery fixes an actual BVH miss without
jitter or expanded tolerance. Exact receipts are recorded with the model.

Historical V11 — DECIDED / IMPLEMENTED C1 cut and trim refinement:
[model and exact evidence](../assets/dark_seducer/frame_fit_v11/README.md).
Continue the accepted grey/green/black direction with broader pointed textile
overlays, visible overlapping lower cuts and less uniform fold depth. Suspend
the cloth from the upper hip instead of tracing the groin indentation. Short
leather hangers now emerge below the belt; retain their actual plate fasteners.
Add bound belt edges, visible stitches/holes/studs and thin flat silver plate
bands/inlay over the existing closed formed shells. Give only the four hip
leaves their own satin steel finish and their new flat ornament its own silver
material; preserve upper armor/boot shader graphs. All new art values belong
to the central V11 profile. BODY6bf1, head,39-bone rig, upper armor and boots
remain frozen against V10. TESTED / bounded final: six saved scenes, six rest
groups, selected cloth-pose ROIs, all84 binding/map records per stored pose,
five-pose frozen guard, actual thickness, source/waist/material controls and
T/A/cast construction pass. Those three poses have zero transverse garment
contacts. TESTED FAIL: full stride/sit cloth/suspension contact. This is another
authoring model, not native delivery. Neutral and stored-motion receipts
remain separate; complete stride/seated
cloth contact, native NIF/KF/material parity and user art acceptance remain open.

Historical V10 — DECIDED / IMPLEMENTED skirt refinement:
[model and exact evidence](../assets/dark_seducer/frame_fit_v10/README.md).
Refine all three requested areas together: actual waist fit/firm leather belt,
cloth construction/material and smooth formed thin side plates. Extend the
existing owner; preserve Б4/C1 coverage and grey/green/black palette. Fit the
belt to raw actual skin sections with a smooth periodic surface; original
covered Chest1/Groin1 underwear is excluded from fitting and hidden, without
editing BODY geometry/UV/weights or hiding skin/thigh parts. The cloth uses
actual lower-body convex support and a hanging envelope, gathered knife folds,
restrained separate hems and integrated textile facings. Outer panels retain
actual lining vertices/full weights and explicitly frozen triangle diagonals.
Textile gets its own physically scaled weave and matte response. Four smooth
convex leaves use a thin inward shell and separate normal-following rolled trim;
shared per-side constant DQ palettes preserve each formed stack in Blender.
TESTED / bounded final: saved scenes, rest groups, selected pose ROIs, full
bindings/maps, frozen five-pose guard, material/waist/hole/diagonal controls
and actual thickness pass. T/A/cast full construction has zero transverse
contacts. TESTED FAIL: stride/sit cloth and suspensions remain open. Removing
the redundant core bevel fixes collapsed microfacets while the rolled edge
retains rounding. The39-bone source rig, BODY/head, boots/upper armor and
non-textile shaders remain frozen. Art values belong to the V10 profile. Separate visible skin,
covered source underwear, real rest construction, stored-pose contacts and
native acceptance in the receipts. Deep seated drape/complete motion and
native NIF/KF/material parity remain open; no new skeleton/native installation
is implied. Do not turn neutral/selected ROI results into full motion PASS.

Historical V9 — DECIDED / IMPLEMENTED skirt candidate:
[model and construction comparisons](../assets/dark_seducer/frame_fit_v9/README.md).
The user requests the archived close-up construction and rejects the first
candidate as unlike C1. Follow its primary forms: a leather belt dipping toward
the centre buckle, two unequal broad side leaves pointing down/outward,
layered pleated cloth, and short belt-to-top-leaf leather tabs/fasteners.
The original B4, C1 and colour detail panels5–6 identify the pointed front/rear
pieces as textile; replace the old metal shield with green sewn overlays.
The C1 violet/brass colours remain superseded by grey metal/green cloth.
Keep an opaque continuous lining below twelve overlapping outer panels;
reserve actual leaf clearance for their folds, facing and thickness, including
an edge fade rather than a discontinuous ray-hit boundary. New textile layers
project onto the actual lining triangles instead of a second approximate loft.
The short tabs
join the actual curved belt and upper leaf; they are not a new hinge/rig system.
Use the existing analytic cloth binding and centralized V9 art settings.
BODY/head/39-bone rig, V8 boots/upper armor and their materials remain frozen.
TESTED / bounded final: six saved scenes/rest groups, selected posed-lining
ROIs, five-pose frozen guard (17 BODY/11 head/222 non-skirt armor; error0.0)
and actual waist/hole negative controls pass. T/A/cast garment construction
passes with zero rest contacts. TESTED FAIL / KNOWN ISSUE: stride/sit still
intersect BODY/cloth/arm armor; the all-pose report remains FAIL. This is a
shape candidate, not complete articulation acceptance. The leaves remain more
angular/flat and fabric stiffer than C1. Native maps/export, arbitrary motion
and user art acceptance remain UNTESTED; no installed resource change.

Historical V8 — DECIDED / IMPLEMENTED boot shape and materials:
[current model and actual comparisons](../assets/dark_seducer/frame_fit_v8/README.md).
The user accepts the [front/rear shape guide](../assets/character_visuals/dark_seducer_boot_front_rear_v1/README.md)
for the next model correction and requests a clear leather/metal difference.
Retain Б4 coverage/palette, actual foot asymmetry and the frozen V7 BODY/head/
rig/non-Boot geometry. Replace the irregular shrink-wrapped rear/ankle loft
with a controlled source-clearance envelope, smooth shaft taper and a formed
heel counter. Its lower rear wall meets the shared sole without an undercut;
add a fitted counter facing/arched seam and a continuous rear construction
seam. Preserve existing source Foot/Calf transfer, compact toe and shin metal.
Leather uses matte grain; dark-grey metal uses directional brushed reflections
and sharper edges. Art settings are centralized in V8; historical profiles
retain their original branch. Skin/head/cloth/hair shader graphs stay unchanged.
These are procedural authoring materials, not baked OpenMW textures. Final
native/maps, complete motion and user art acceptance remain UNTESTED; inherited
hip articulation/contact and profile sole/arch refinement remain KNOWN ISSUE.
Bounded final check receipts are recorded with the model; they do not certify
native animation or final artistic acceptance.

Historical V7 — DECIDED / IMPLEMENTED boot refinement:
[current model and boot comparisons](../assets/dark_seducer/frame_fit_v7/README.md).
The user rejects V6's oversized lower shoe and abrupt shaft/instep join.
Keep Б4 coverage/palette, frozen BODY/head/rig, shin metal and all other armor.
Fit the smaller last along the actual outward foot axis; replace the separate
shoe/shaft with one continuous source-fitted leather upper. Source ankle/foot
triangle barycentric weights drive its Foot/Calf transition; a height-only
blend failed real foot flex and is superseded. The common sole/heel owner
uses the actual lower-upper footprint and positive physical overlap. Thin
sole/low heel and reprojected toe seam follow the concepts; no metal toes.
Art values are centralized in V7. TESTED / bounded: saved scene/source/skin
readback, six rest groups, closed footwear/heel/sole with positive overlap,
T/step/sit coverage and actual±15-degree relative foot flex. The four flex
images have manual review hashes. Native delivery, complete motion and final
art acceptance remain UNTESTED.
Frozen five-pose guard confirms17 BODY/11 head/236 non-Boot armor objects and
actual rig/topology/UV/weights unchanged, max coordinate error0.0. Lower leather
width/length reduce20.6%/14.3% versus V6. Four exact-camera historical renders,
44 gallery images, four flex images,18 sheets and seven scenes retained.

Historical V6 — DECIDED / IMPLEMENTED armor refinement:
[current model and actual comparisons](../assets/dark_seducer/frame_fit_v6/README.md).
Continue Б4 on the unchanged V5 body6bf1/head/39-bone rig. Add formed cuirass
leaf panels and a separate underbust band over the unchanged opaque backing;
compact domed pauldrons have a slightly smaller XY footprint. Add twelve
cloth panels with folds on free rear/hem regions, sewn seams/faced hem, working belt/calf/forearm
closure details and a rounded closed heel derived from the sole outline.
Dark-grey metal/dark-green skirt and all agreed coverage remain. Art numbers
are centralized in the V6 profile; historical profiles use the same renderer.

KNOWN ISSUE / hip articulation: whole rigid/DQ/local-frame trials preserve
metal shape but worsen seated BODY/cloth intersections. They are rejected
for this candidate; retain the existing analytic side-leaf binding and rigid
central shield. Side metal still bends with cloth; seated and hand/hip contact
are not production accepted. Independent finite diagnostics remain explicit
rather than changing tolerances or claiming all-motion clearance. Full native
delivery, final maps/binding and user art acceptance remain UNTESTED. No new
anatomy, native game resource or external dependency edit.
Preserve the V5 metal footprint and original cloth grid under its plates;
new hem extension/folds must not be paid for by pushing metal into the hands.
TESTED / bounded final: six saved/rest/cloth checks, unchanged BODY/head/rig,
upper panels and compact shoulders, closed shoe/sole/heel and both-foot
coverage, neck/Head/hair regressions. All21 Hip objects and their five-pose
transverse contact witnesses exactly match V5. Forty gallery renders,15
actual-image sheets and seven editable scenes are retained. None of those
checks certify complete native collision or artistic acceptance.

Historical V5 — DECIDED / IMPLEMENTED bounded neck shortening:
[current model and same-camera length comparison](../assets/dark_seducer/frame_fit_v5/README.md).
The user approves the local BODY exception after V4 remains too long-necked.
Keep6158 immutable as parent; consume a separately built reusable neck-only
body6bf1 from the existing morph owner.588 positions/normals in overlapping
Neck/Chest0 regions change; a shared monotonic Z field fixes the shoulder base
and lowers the cap/head1.5 native (about18% visible shoulder-to-chin reduction).
V4 head scale8.5 stays; all other positions, UV/full weights/nativeLayout/binds
and the actual39-bone rig remain unchanged. Collar upper122.4→120.9, lower115.4
fixed; helmet/hair follow with the lower drape preserved. Own head fit ends at
6.35 rather than6.30; face/skull outside the declared support union translate
only. TESTED / bounded: independent BODY delta/11 invalid-input cases, historical
frame/V4 regressions, saved/rest/cloth checks, rigid-face/rig, neck sections,
four Head poses/eight images and five-pose hair/crown checks. Max sampled join
19.18°, no evident new collar/jaw clipping in the reviewed views. V5 is still an
art candidate: a head-count is not aesthetic approval, and slender/straight
neck styling, production weld/weights/maps, all-motion/native acceptance remain
UNTESTED. No new native game resource or global replacement.

Historical V4 review — KNOWN ISSUE: the user still finds its neck too
long. Actual whole-figure front/profile review agrees: a long narrow near-
cylindrical span remains above the shoulders. The8-head figure ratio and
internal clavicle proxy do not establish acceptable visible neck length.
V4 is not artistically accepted. PROPOSED / UNIMPLEMENTED: another15–20%
visible-neck reduction with the current head size, requiring a small local
BODY Neck/shoulder-transition fit and lower head attachment; no skeleton
change presumed. This is not approval to change the frozen BODY input or
start another broad body reconstruction. No geometry/profile/native changes
in this review; a bounded neck exception remains a proposal.

Historical V4 — DECIDED / IMPLEMENTED head proportions, neck length unaccepted:
[current model, same-camera comparison and evidence](../assets/dark_seducer/frame_fit_v4/README.md).
The user approves correcting V3's small/narrow head and excessive neck span.
Use the same CC0 foundation with a separate sourceY5.720271444177964 cut,
uniform native scale8.5 instead of6/7/7, chinZ123.168 instead of125.33 and
front offset−1.0. Retain the frozen Robert BODY/rig and Б4 coverage/palette.
The existing lower-neck fit extends behind the protected face to sourceY6.30;
the old V3 posterior patch is absent. Eyes/helmet follow the head; existing
hair keeps BODY-relative lower drape with refined roots. Current art/profile
is V4; V1–V3 stay historical. TESTED / bounded: final saved-body, rest/cloth,
independent neck/proportion guards and four actual Head poses/eight images.
Evaluated stature/head8.035 and chin-to-clavicle proxy/head0.523 are asset
measurements, not universal anatomy. Source/UV and2013 protected-face vertices
are retained; max sampled seam tangent19.94°, not exact C1/welded continuity.
V4 posterior excess is compared with the unfitted CC0 source, because the
larger skull itself increases the raw chord; V3's old guard remains historical.
Native motion/delivery, production maps/binding and final user art acceptance
remain UNTESTED. See current evidence for hair/helmet checks and limitations.

Historical V3 audit — INSPECTED / KNOWN ISSUE, head/neck proportions:
[measured full-figure review](../assets/dark_seducer/frame_fit_v3/proportion_audit/README.md)
finds an undersized/narrow head and an excessive chin-to-clavicle span in V3.
Actual evaluated bare stature/head height is9.681; the full CC0 female source
is7.726. Chin-to-clavicle skeleton proxy/head height is0.783 vs0.518 in that
source; this is not a clinical neck-length measurement. Current head scale
`[6,7,7]` also narrows X relative to its own source. These are our assembly
choices, not a defect established in the frozen Robert BODY. Prior contour,
UV and attachment tests do not accept these proportions. No model/fit setting
changes in this audit. A larger/wider head, lower chin and newly cut owned
neck are PROPOSED / UNIMPLEMENTED; do not lift the head to match the arbitrary
old source cut again. BODY/rig and approved armor coverage remain frozen.

Historical V3 — DECIDED / IMPLEMENTED neck contour candidate, proportions rejected:
[current model and matched-camera neck views](../assets/dark_seducer/frame_fit_v3/README.md).
The user rejects V2's crooked neck, particularly in profile. Its head cut was
3.04 native units behind and1.03 below the fixed BODY join; correct the owned
head/eyes/brows/helmet placement together and retain the anatomical source
face with a small attachment fit. Placement alone still left the posterior
hollow and the user explicitly rejected that preview. Reshape the owned rear
neck through nativeZ131.03 with a smooth shallow contour;179 vertices move
only inY (maximum1.09544), leaving BODY, headX/Z and protected face/skull alone.
Broad local neck warps created worse folds and were rejected. The BODY/rig
stays frozen. Shorten head-only
normal-transfer fade5.70→5.50; shading is not a substitute for geometry.
Refit hanging hair behind the actual five-pose BODY/armor envelope and flare
the existing collar's upper edge for diagnostic head tilts. TESTED / bounded:
six scene readbacks, six rest groups, six cloth cases, full posterior-neck
regression with rejected V2/placement controls, four Head poses/eight actual
PNGs, all five hair poses and crown probes PASS their stated scopes. Matched
color views and actual unlit silhouettes were reviewed. A lower overlapping
ring step remains; native animation/export and final user art acceptance are
UNTESTED. Source/UV success is not a substitute for shape assessment.

Historical V2 — IMPLEMENTED armor candidate / neck shape REJECTED: refine the actual model toward the
[new corrected-Robert concept](../assets/character_visuals/dark_seducer_robert_frame_v1/armor_turnaround.png).
The existing renderer has a separately configured V2 leaf-armor route;
V1 settings/assets remain preserved as historical. [Current model and actual
views](../assets/dark_seducer/frame_fit_v2/README.md) include leaf plate contours,
compact forward shoulders, crescent/pendant, continuous green cloth, shaped
hip leaves, wrist transitions, tapered shin plates and smooth leather feet.
Procedural grain/weave is authoring shading, not baked native textures.

The user prioritizes a proper standalone head before fitting its helmet, then
continuing the outfit while away. The oval/lathed face is REJECTED. Its replacement
uses an actual female facial mesh derived from explicitly CC0 MakeHuman/MPFB
graphical assets; retain [license/provenance](../../tools/body_assets/seducer_head_v1/README.md).
Westly Master Headpack female Dunmer heads are read-only style references;
no Westly data is copied. Own head-only neck-normal transition leaves BODY
normals unchanged; the neck rings overlap rather than being welded.
Helmet fitting queries the actual evaluated head; hair has35 authored groups.

TESTED / bounded authoring: six final scene readbacks, six evaluated rest-T
geometry groups, six targeted posed-cloth cases and the independent head audit
PASS. Actual full-body/head/detail/pose renders and sheets were reviewed.
The posed probes first reproduced the bad waist/posterior leaks, then passed
the same source ROIs/sampling/tolerances after changing only the owned cloth
field. The side-arm metal fragments were traced to the cuirass/rim, then removed
by limiting its side sector; BODY stays untouched. Evidence and scope live in
the current model's README. Full motion clearance, native head/armor delivery,
production UV/baked maps, facial animation and user art acceptance are UNTESTED.
No new head/armor NIF or installed creature/global replacement is implied.

DECIDED: the user approves using the minimal Robert frame candidate as the
next Dark Seducer body. Its body JSON is frozen at `6158c3f53d06573b553e9cd43ef436eb8d1bc2f7c540f6c0cde895129dc61811`;
the outfit consumes it directly without another body morph. Retain B4 geometry
rules and the existing grey/green palette. The old armor consumers remain
historical; extend the existing renderer and shared pose owner for the current
fit, keeping body, own armor, and provisional head/hair separate. No new core
runtime, source dependency edit or automatic creature/global replacement.

Historical IMPLEMENTED / first armor fitting V1: [editable model and actual views](../assets/dark_seducer/frame_fit_v1/README.md).
The existing armor renderer consumes the frozen body directly and keeps source
data intact. Profile `tools/body_assets/dark_seducer_frame_fit_v1.json` owns its
fit parameters/materials/cameras. Own cuirass is reprojected outward after
fairing; skirt gains0.45 native clearance, three cloth pieces use an analytic
Pelvis/Thigh field and four own glove shells retain source hand/wrist weights.
49 rigid meshes/86 bone-parent curves retain reference binding. Closed chest,
open abdomen/back, leather hands/feet, wrist-ended bracers and shin-only metal
are checked in bounded rest regions, not a complete motion-clearance guarantee.

TESTED: six saved scenes read back exact body/UV/full weights/rig/glove inputs;
five independent T-pose geometry groups pass actual evaluated surfaces with
nodes and triangle-interior rays.13 actual renders and three sheets reviewed.
KNOWN ISSUE / unfinished: rounded pauldrons, generic plate contours, coarse
boot lasts, wrist-shell tips and seated cloth/tasset behavior need refinement.
Head/face/hair remain explicitly provisional; final topology/UV/textures,
production binding, native KF/lighting and user art acceptance are UNTESTED.
Body self-shadows are diagnostic-disabled for inherited caps; armor shadows
remain enabled. No native armor or creature replacement installed.

IMPLEMENTED / 2D DRAFT: [new drawn three-view preview](../assets/character_visuals/dark_seducer_robert_frame_v1/README.md)
uses actual front/right/back mesh renders as primary proportion references,
original B4 for cut and the previous colored sheet for palette only. Full
figures, palette and principal coverage features were visually reviewed.
Anatomical/projection equality, final face/ornament choices and actual motion
fit are not established by the drawing. Original B4 remains authoritative.

### Current working direction — minimal Robert frame trial

DECIDED / IMPLEMENTED; bounded authoring checks TESTED: start again from the clean read-only Robert female source and try only
modest shoulder/pelvis widening. This supersedes the broad form7/surface8
reconstruction as the immediate authoring direction; it does not erase those
artifacts or automatically replace native9 in the game. The shared morph owner
has a frame-only path that bypasses prior breast, torso, limb and surface-
landmark stages. Art values belong to `tools/body_assets/robert_frame_study_v1.json`.

Retain source topology/UV/weights/bones/binds, Y/Z and original underwear cut.
One continuous symmetric X field reaches coincident BODY parts and fades before
the native elbow and knees, with a protected central crotch and upper head join.
First trial: shoulder displacement up to0.8 native units per side, outer pelvic
width up to7%; these are reversible art choices, not anatomical standards.
Evaluate exact matched-camera/material/pose original and candidate renders.
The current model/status is tracked in
[the minimal frame trial](../assets/bodies/female_fit_v1/robert_frame_study_v1/README.md).
Nine independent resource suites, niftest,14 actual PNGs and12 saved-scene
readbacks pass their stated scopes; three comparison sheets and four full-size
candidate views were inspected. The widening is mild, with source joint
coarseness retained. Native motion/full equipment/shadows and user art
acceptance require separate review. Diagnostic self-shadows are disabled
equally; no production surface acceptance is inferred from the comparison.

### Historical surface preview — native revision9, removed2026-11-20

DECIDED / IMPLEMENTED: the explicit request to view the current body in game
supersedes the authoring-only delivery deferral below. Existing optional
Requiem Visuals test race/NPC now use frozen form7 plus surface8 linen and own
skin/fabric basecolor. Source body/garments/maps remain byte-identical. The
current data root was already enabled in the user's OpenMW profile; no profile
or engine change is needed. Restart OpenMW to reload the resource.

The existing native writer now replaces geometry and complete sparse weights,
updating both NiSkinData and NiSkinInstance palettes/bone links. Ten cloth
pieces concatenate into Chest1/Groin1 with recorded ranges; no welding,
normal/UV reconstruction or influence reduction.15 skin parts plus2 cloth
slots retain17 selection names,41,158 vertices and66,310 triangles. Source
bones/bind bytes stay exact; culling bounds are recalculated. Cloth shells
remain one-sided with actual thickness. Delivery settings/hash pins are in
`tools/body_assets/body3_native_v1.json`; no new body runtime.

Native PNG pixels flip vertically to match OpenMW's top-origin convention,
retaining exact authoring UVs. Classic basecolor preview only; Blender
roughness, microheight and subsurface are not converted. No global shader
settings change. The vanilla Dark Elf head/hair remain a deliberately deferred
placeholder and contrast with the grey-lilac body. No global NPC replacement,
equipment refit, gameplay/balance or save-format change.

TESTED:10 independent native resource suites, native parser and5 RU/EN record
suites. Current assembly/motion screenshots and their bounded status are kept
in [native review](../assets/bodies/female_fit_v1/surface_study_v8/native_review/README.md).
KNOWN ISSUE: small dark cloth speckles/thin overlap lines and a dark slit or
overlap at the front waist in the selected native chair pose require diagnosis.
This is not native cloth-clearance acceptance. All-animation/equipment/first-
person/full-lighting and final user art acceptance remain UNTESTED. Earlier authoring limitations below still apply.

### Current Body3 linen wraps and textures — study8

DECIDED / IMPLEMENTED STUDY; bounded authoring checks TESTED. The user's explicit follow-up authorizes
real3D underwear matching selected variant А and adding body/fabric textures.
This supersedes earlier2D-only underwear scope. Frozen study7 body SHA
`1b0853cd58cb06425decf66e16a3547309a4deef82a754ca0a753eb1266994f7`
remains the figure/UV/weights/bone source; head shape remains a proxy.

Central material owner: `tools/body_assets/body3_surface_v1.json`; garment
geometry owner: `tools/body_assets/body3_linen_wraps_v1.json`. The existing
renderer has a separate surface-study output, with no new body/runtime.
Ten closed garment meshes (31,218 vertices/49,296 triangles) use the same
skeleton and their own UV/skin weights; source-triangle transfers are retained.
The chest band bridges the sternum between the breasts like tensioned cloth;
the hip wrap is one short continuous garment without shorts' leg openings.
An internal linen strip runs from front to back beneath it to retain pelvic
coverage when the open short hem lifts, with no change to the outer drawn cut.
Opaque unbleached ecru linen, small anatomical-left side knot and restrained
fold/layer relief follow the accepted drawn reference. Retain source Chest1/
Groin1 data but hide them only in the new surface viewer.

IMPLEMENTED fit: the chest side-top drops 4.5·sin(theta)^4 native units below
the old side line, retaining front/back-center heights. Its center follows the
thorax; the sides retain native arm/Clavicle influence through the centralized
0.55–0.90 sine gate. The two overlaps share the core's full bone-weight field.
The lower wrap uses a smooth analytic anterior thigh-to-waist field and shares
that full field with its overlap. Independent per-layer pose fitting is removed.
The same standard bones drive every pose; body7, its weights and rig are frozen.
Final cloth shadows remain enabled. A raised short hem can expose inner linen
to a low camera; inspect higher seated views before treating that as a hole.

IMPLEMENTED bitmap inputs: original generated linen and grey-lilac skin tiles,
with exact prompts/provenance under
`assets/bodies/female_fit_v1/surface_study_v8/textures`. Source Robert textures
are not copied. Own 1254² bitmap inputs produce a 4096² retained-UV skin atlas,
roughness and micro-height maps, with continuous regional tones and 20 nail
islands. Linen repeats at one tile per 8 native units. Four shader images are
packed into each BLEND. The main viewer opens whole-body A-pose in material preview.

TESTED: static shells/UV/raw transfers/normalized weights; finite nonzero faces
in eight authoring poses; 525 inner-coverage rays per pose with no uncovered
sample. 995 sampled skin seams have RGB 95th percentile 3.44/255, maximum 6/255. Actual saved-
scene readback checks 9 BLENDs,225 active material chains and90 garment instances.
The 82 rendered views include eight poses, all A angles and additional seated/
arm-movement closeups; actual images and three sheets with source PNG hashes are reviewed.

KNOWN LIMITS: minor source arm-root facets and restrained triangular cloth
relief under the front waist remain. Local signed hip-layer gaps can be negative
on folded inner surfaces; no global physical-clearance PASS is claimed. Source
Groin0's supplied-normal readback exception remains explicit. Head work is
deferred. Native own-weight/new-garment export/game delivery is now implemented
as revision9 above; it was deferred at this authoring stage. Full native
animations, equipment/lighting and user art acceptance remain UNTESTED.
No gameplay/save change. [Current model and evidence](../assets/bodies/female_fit_v1/surface_study_v8/README.md).

DECIDED: the user selects build3 «Подтянутый» from the five-build comparison for
the female Dark Seducer, with a reusable body resource for other creatures.
Future global NPC-body replacement is a possibility, not authorized/enabled
scope. Keep approved armor Б4; body selection does not approve new equipment.

DECIDED: visual replacers belong to the separate optional **Requiem Visuals**
component, `optional/requiem_visuals`, independently of core/UI/Cities. Do not
make core gameplay require it or install new character art by default. Shared
body geometry, skin/material variants and character-specific equipment are
separate resources/authoring layers. Do not bake Б4 armor or a final creature
head into the generic body; no global skeleton replacement is needed for these
moderate volume changes.

DECIDED follow-up: finish/review the body before further Dark Seducer armor work.
The first morph was too close to Robert and did not reproduce the selected
concept's silhouette. Broaden shoulders and pelvis, with a fuller waist; compare
actual 3D views against the drawn reference at equal height. The drawings remain
qualitative references, not metric promises or proof of native fit.

2026-11-18 latest direction — DECIDED / IMPLEMENTED STUDY: the user rejects
revision8 as still crooked and requests a zero-breast ribcage first, followed by
new breast volumes based on the selected concepts. Local fairing of the old
breast is superseded as the working direction. This is a reconstruction of the
shape, not a claim that the Robert-derived topology/UV/rig was authored anew.

The separate [ribcage-only study](../assets/bodies/female_fit_v1/ribcage_study/README.md)
disables old lowering/projection/rounding, then reconstructs a continuous
symmetric anterior thorax with independently specified elliptic sections and
angular vertex redistribution. This removes bilateral mounds and underfolds
without collapsing their old triangles onto a plane. Authoring profile:
`tools/body_assets/female_fit_ribcage_study_v1.json`; builder reuses the existing
non-chest body morph and writes study artifacts only. No native NIF or installed
resource is produced by that historical study. Revision9 above now supersedes
the rejected revision8 resource in the optional test race.

TESTED / bounded study checks:642 core triangles have consistent orientation,
zero strict overlaps in the section chart, mirrored/seam errors below0.00002
native units, original topology/UV/weights/bones retained. Four actual Blender
views use direct candidate coordinates/normals, avoiding a second deformation
of target normals through the old breast shape key. Their core normals follow
the actual reconstructed surface. This direct-mesh study does not validate the
older production shape-key normal rendering path. The study's projection is a
surface operation; the old invertible-volume Jacobian test is not applicable.

Visual review confirms removal of the breast mounds/U-fold. Shoulder/arm and
neck transitions remain rough; final anatomy/user acceptance and native
animation remain UNTESTED. No final new breast volume or armor refit exists.
Review the ribcage and its transitions before building that volume.

2026-11-18 whole-figure follow-up — DECIDED / IMPLEMENTED STUDY2: after the
rear-view critique and drawn T-pose comparison, the user authorizes actual
back/waist/pelvis/leg correction before new breast volume. [Current study2](../assets/bodies/female_fit_v1/anatomy_study_v2/README.md)
extends the same study builder; it does not introduce a second runtime body
system. The original ribcage study and its user-editable BLEND stay intact.

Use one shared torso/pelvis/leg/shoulder coordinate field before anterior
reconstruction. Final art values: waist fill up to8.5%, lower-thorax X taper
up to6%, glute peak deprojection1.15, lower-tail fill0.8 and lumbar bridge0.38
native units; one-calf section scaling0.88 atZ31 with knee/thigh bridge1.045
atZ47. A bounded root correction retains the outer girdle and fixed pivots.
These are centralized art values in `female_fit_anatomy_study_v2.json`, not
balance, native animation or final anatomical measurements.

Part-ID/culling diagnostics established that the remaining black under-butt
shelf was an actual steep UpperLeg surface, rather than an exposed closure
face or disconnected seam. Reconstruct a common posterior X/Z surface over
that outer region, gated against its frozen measured exterior envelope;
retain buried closures and duplicate faces. Geometry normals are rebuilt
there. The initial invertible refinement and subsequent anterior/posterior
surface projections have separately scoped checks; do not apply the field's
Jacobian guarantee to a surface projection.

TESTED:3 focused source/rig/UV/weights/protected-endpoint, whole-surface facing/
normal and silhouette suites. Native-sampled refinement determinant minimum
0.78853;642 anterior core triangles and124 unique posterior core faces have
consistent chart orientation/no strict overlaps. Duplicate triangles are
excluded only from posterior overlap review, not removed. Four actual T-pose
and four weighted A-pose Blender views use the same camera/light/material/
scale as the baseline; actual hand descent and exact rest restoration checked.
The sharp posterior shelf is gone in reviewed views. No image retouching or
new drawn art substitutes for the mesh.

KNOWN ISSUE / UNTESTED: source shoulder/armpit root dimples, broad web and
angular A-pose joint wedges remain; the bounded root pass is not a complete
joint/weight refit. Neck/head remain provisional, full anatomy/user acceptance
and native animation/lighting/clothing/armor are untested. Native test race
still uses rejectedR8; no NIF, source dependency, game profile or save change.

2026-11-18 shoulder follow-up — DECIDED / IMPLEMENTED STUDY3: user authorizes
continuing with shoulders/armpits and posed joint fitting. [Current study3](../assets/bodies/female_fit_v1/shoulder_study_v3/README.md)
extends the same study builder after study2's body/leg/surface corrections.
Keep the selected build, no breast volume, and fixed skeleton/bind/endpoints.

Corrected diagnosis: coincident Chest0/UpperArm seam weights already match.
Topology identifies62 closed Chest0 fan faces; culling-correct color probes
show none of those faces exposed in the checked T/mid/A/raised front/back
views. The visible wedge is a folded outer UpperArm surface, not a detached
seam or a cap to delete/inset. Native-pivot linear skinning with the old steep
weight gradient collapses the widened rest root. A geometry-only fairing
improves T-pose but worsens A-pose and is rejected as a standalone solution.

IMPLEMENTED: Fair4 over the welded outer skin, keeping internal fan lanes
separate and all source faces/UVs. Then re-solve harmonic arm fractions with
posed oriented-area constraints at0/45/75/−45 degrees. Own derived weights
are limited to Chest0/two UpperArm parts and the centralized joint support.
Source-rigid arm fractions≥0.98 and all weights outside support stay exact;
C1 fade0.85–0.98 bounds both steps and permitted changes to prevent an inner
arm strip seen in an earlier unconstrained trial. Existing bone palettes and
maximum support are retained; source weights remain in `sourceWeights` as
art provenance, not a save migration. Skeleton/bind/UV/topology/source files
remain intact. Coordinates move at most0.46122 native units in this joint pass;
986 vertex weight sets change, maximum arm-fraction delta0.22016.

TESTED:4 independent asset/pose suites, source14/NIF parser and prior study2
three suites remain passing. Same-selection2596 outer faces at75°: minimum area
ratio0.0558→0.2281 and inward-oriented faces42→0. A separate strict non-coplanar
intersection test of all outer Chest0/UpperArm triangles finds154→0 at75°;
0/45/−45° remain0. These are bounded authoring skinning checks, not a global
contact/manifold or native animation proof. Eight actual shoulder views across
four poses and eight whole-body T/A views are checked with target geometry,
normal and weight readback; baseline presentation is identical.

Native export is UNIMPLEMENTED for these owned weights: the older NIF copier
writes source NiSkinData unchanged and now explicitly rejects a changed-weight
study instead of silently losing the repair. JSON/BLEND are current; no game
resource/profile/NPC/engine change. Full native animation/clavicle/equipment/
lighting and user anatomy acceptance remain UNTESTED. Small root indentation,
inner arm outline and coarse surface facets remain; no final skin/head/breast.

2026-11-18 proportion follow-up — DECIDED / IMPLEMENTED STUDY4:
[current waist model, exact sections and comparisons](../assets/bodies/female_fit_v1/proportion_study_v4/README.md).
One optional final X-only C1 field after surface/joint fit acts equally on
coincident skin/garment points. NativeZ82–102, lateral fade13.5–20; central
profile `female_fit_proportion_study_v4.json`. Keep all Y/Z coordinates,
skeleton/bind, skin weights, source topology/UVs and hand/foot endpoints exact.
Minimum half-width9.4934→8.7007 (−8.35%); a gentle lower minimum replaces the
old broad waist plateau. No new breast volume or native installation.

Correct earlier raster interpretation:20/34px narrowest-row offsets were
unstable on that plateau, not anatomical waist-height measurements. Actual
sections supplement the overlays. Current waist contour is close to the T
drawing and about5% wider than the original; exact agreement with every
generated reference is not a target.

The user questions whether arm length is truly wrong, rather than choosing
an altered rig. No new skeleton/arm length is authorized: Robert source,
study3/study4 share120.45154 fingertip span and bone pivots. Our broader
shoulder volumes alter apparent length, but concept mismatch alone does not
prove incorrect anatomy. Retain skeleton/hand size/endpoints pending a
separately chosen measured design and animation/grasp review.

TESTED:4 new asset/section/seam/pose suites, source14 and prior study2 three;
strict outer shoulder crossings remain0 at four authoring angles. Eight
body/six shoulder views and coordinate/weight/rest readback inspected. Native
export/animation and final anatomy/user acceptance remain UNIMPLEMENTED/UNTESTED.

2026-11-18 profile priority — DECIDED / IMPLEMENTED STUDY5:
the user explicitly defers new breast volume and requests sagittal correction
first. [Current profile model and evidence](../assets/bodies/female_fit_v1/profile_study_v5/README.md).
Audit distinguishes drawing posture/ankle-registration offsets from actual
translation-invariant depth. Do not bake the roughly4-unit full torso offset
into rest skin. Bare abdomen/thigh depth is consistently smaller in both
drawings; cloth/arm-occluded rows have separate uncertainty/exclusions.

Extend the existing bounded coordinate helper through optional `profileFit`,
after study4's waist. Only Y changes around existing section centers; X/Z,
rig/bind/weights, arms/neck, pelvic bridge and calves/endpoints remain exact.
Final art gains peak12% nearZ92 and aroundZ56–59, with compact C1 fades.
Reject the first upper-abdomen16% crest after real T/A/oblique review found
a local bump. Final sampled max displacement0.83912 and determinant≥~1.0;
centers drift<0.15native. No stance/breast/whole torso displacement added.

TESTED:6 independent contract/section/facing/seam/hip/knee authoring suites,
source14/prior3/study4four; study4 rebuild byte-identical. Four shoulder angles
retain0 strict outer crossings; eight whole-body/six shoulder views and target
geometry/weight/rest readback inspected. This is a partial artistic refinement,
not calibrated anatomy or exact matching of every generated view. Native
export UNIMPLEMENTED and final motion/anatomy/user acceptance UNTESTED.

2026-11-18 pelvic follow-up — DECIDED / IMPLEMENTED STUDY6:
the user approves a roughly10% centered increase in pelvic sagittal depth after
study5. [Current model and comparison](../assets/bodies/female_fit_v1/pelvis_study_v6/README.md).
This supersedes study5's pelvic protection only for this authorized region;
new breast volume remains deferred, source rig/arm span and frontal width stay.

Extend the same optional profileFit field, with one C1 pelvic gain atZ60–86,
centerY0.75, peak0.10 nearZ74–76 and lateral fade16–20. A monotone radial
Y fade5.25–7 protects the anterior inner crotch without notches in X/Z;
posterior bypass at relativeY−4…−0.5 retains the continuous gluteal surface.
Uniform depth scaling had compressed a small triangle in the hip-flex probe.
Measured section gains atZ72/74/76 are9.37/9.97/9.93%; centers drift<0.042native.
X/Z, study5 weights/binds/UV/topology, skeleton, previous waist width and
arms/neck/calves/endpoints are exact. Source5 remains byte-reproducible; no native resource or installation.

TESTED / bounded:7 independent asset/section/seam/arm/hip/knee suites; no new
rest reversals or tested pose-facing indices. The seventh actual posterior-ray
probe samples3066 locations/normals and rejects the broad dimple from the first
symmetric protection trial (slope/curvature/normal-change0.278/0.111/12.91°
versus final0.189/0.0375/6.49°); actual low-back comparisons confirm removal.
Worst changed-face normalized pose-area ratio versus study5 is0.9713. Eight
body/six shoulder and matched low-back views, geometry/weight/rest readback,
three comparisons and literal overlays checked; no native motion fit claim.
Inherited Groin0 rest-relative facing issues in two hip-probe triangles remain;
a tiny Groin1 rest triangle retains positive area at0.470 of baseline. Final
anatomy/user acceptance and native animation remain UNTESTED; native owned-
weight export UNIMPLEMENTED. Clothed concept outlines are qualitative references,
not calibrated bare-pelvis dimensions. Review actual renders/viewer before any
new breast volume or native delivery.

2026-11-18 complete-form study7 — DECIDED / IMPLEMENTED; bounded authoring
checks TESTED, final user/art acceptance UNTESTED. The user requests the entire
Body3 figure in one pass, new breasts, knee correction, literal contour
comparison, all-angle review and different weighted poses. Only the head is
deferred. Earlier breast deferral is superseded; source skeleton/binds, arm
length, hand/foot attachments and read-only dependencies remain.

Working authoring directory: `assets/bodies/female_fit_v1/form_study_v7`;
central art profile: `tools/body_assets/female_fit_form_study_v7.json`.
Canonical body SHA256:
`1b0853cd58cb06425decf66e16a3547309a4deef82a754ca0a753eb1266994f7`.
New paired anterior volumes have a longer upper slope and rounded lower pole,
built on the reviewed zero-breast ribcage. Affected Chest0 normals follow actual
final triangles; matched views reject the false lower-pole pockets from
transported ideal-field normals. Source cloth remains separate. Shoulder
fairing4→8 uses the existing constrained owner. The focal breast mass remains
fixed when lowering arms; the broader anterior volume proxy retains~94.5%.

Knee prominences align with the unchanged calf/foot frame; the two excessive
own patella landmarks are reduced/recentered. Owned calf↔thigh weights reuse
the common harmonic/oriented joint solver without changing rest geometry or
source provenance. Actual seated/squat views remove the reverse posterior
cusp. The existing centered thigh-depth region gains a further8.5–9.5% in
actual Z50/55/58 sections. Frontal X/Z above the knee stay exact; normalized
proximal thigh pose areas retain0.992–1.018 of study6 in three probes. No
whole-torso translation, new rest stance or global forearm/calf thinning.

Elbows retain source Forearm/Wrist/Hand weights. The study-only shoulder-spread
fade changes29–44→20–31, restoring source axial spacing at the distal forearm
(face451 span1.73675→2.44223). Read-only vanilla KF tracks confirm localZ as
actual elbow hinge; original inverse binds confirm rest-world delta transport.
The inner crease and foreshortened forearm belly also exist in raw Robert.
Forcing all rest-relative negative triangles outward introduced visible double
bands: those triangles are hidden overlaps in the inner fold. Seven interior
samples on every such triangle are covered by actual outward skin in65/90/110
probes (46/78/110 faces). No caps/faces are deleted, inset or hidden. Rejected
elbow-rebind/extra-fairing production paths were removed; historical failed
reports remain evidence of the wrong all-triangle acceptance proxy.

TESTED / bounded: seven whole-form, five knee-surface, three knee-binding and
three elbow-visibility suites;14 source and three prior-anatomy regressions;
four shoulder surface poses. Study6 is byte-reproducible. Saved-scene readback,
actual all-angle/pose images and literal sole/shoulder-registered overlays are
the review artifacts; no per-part image warp or reconstructed model picture.
Drawn arm span, stance, cloth-covered breast/pelvic edges and torso offset are
qualitative references, not calibrated bare anatomy. Source coarse facets and
normal inner-joint folds remain. Native owned-weight export/game delivery are
UNIMPLEMENTED; native KF playback, contact/equipment/lighting and final user
acceptance remain UNTESTED. Optional native test-race resource remains the
rejectedR8. No head/global NPC replacement, balance or save change.

IMPLEMENTED / body prototype revision8: `requiem_female_fit_v1` retains Robert0.3
female17 visible meshes/10730 vertices, source UVs, weights,39 bone references,
bind transforms and native scale. The shared continuous field in
`tools/requiem_body.py`, configured by `tools/body_assets/female_fit_v1.json`,
now spreads each shoulder by up to3 native units and broadens the pelvis by25%
with8% depth gain in smoothly bounded regions. Waist width-lobe gain is0.24,
previously0.14. Revision3 adds a continuous knee/calf/ankle field spanning the
native part boundary: knee width lobe0.22, calf0.32, lower transition0.10, smaller
depth lobes and0.45 posterior calf fullness. Arm gains are0.26/0.20 with an elbow
bridge0.12. These are authoring
values, NOT gameplay balance or exact final silhouette measurements. The upper
neck attachment ring, hand/foot coordinates and skeleton remain fixed. Maximum displacement3.2434
native units; minimum sampled native-vertex Jacobian determinant0.58105. This
is a surface-sampling check, not a global-field guarantee. Source files stay
read-only. Original coordinates remain in Blender Basis; Fit is a shape key.

Revision3 follows a whole-figure review, not only shoulders/pelvis: the previous
calf field vanished exactly at the knee. Fill that joint and calf with smooth
upper-thigh/ankle transitions, and fill the analogous thin elbow. Shoulder/pelvis/
waist edits remain. Neck/hands/feet are fixed; final anatomical landmarks and
surface detail remain pending, not a completed match to the illustration.
[Measured rest-band comparison](../assets/bodies/female_fit_v1/proportion_review.json)
records width increases versus revision2 of26.2% at the knee and29.3% at the calf;
these are mesh-band measurements, not posed/drawn anatomical dimensions.

Revision4 adds soft geometric landmarks after the volume pass: patella and its
shallow surrounding contour, tibial front ridge, staggered medial/lateral calf
heads, Achilles, elbow tip/front fold, lateral clavicle and soft upper-back
contours. One `anatomy` list and `anatomyProtection` region in the same shared
profile drive the common field. Only anterior/posterior coordinates change
versus revision3; width/height/frame, topology/UV/weights and neck/hands/feet stay
fixed. Current maximum landmark displacement is0.4121 native units at the knee;
these are restrained prototype landmarks, not final anatomical accuracy.
Five actual detail cameras and an equal-camera/light [before/after sheet](../assets/bodies/female_fit_v1/review/anatomy_before_after.png)
compare current lower-leg/elbow views (unchanged since revision4) against
archived revision3. [Revision4 geometry receipt](../assets/bodies/female_fit_v1/revision4_reference/anatomy_review.json).

Revision5 refines the neck/shoulder transition through `upperTransition` in the
same continuous field: flare the lower neck, softly raise trapezius and round
deltoid tops/front/back. The whole Neck part is no longer locked; the head
attachment ring at original Z>=122.5 remains exact, with a120.5–122.5 fade.
The same field acts on coincident Chest/Neck vertices, preserving their seam.
Bones, hands, feet and lower-body geometry stay unchanged versus revision4.
Maximum new displacement versus revision4 is0.7511 native units. Seven detail
cameras include front/back shoulders. [Equal-camera comparison](../assets/bodies/female_fit_v1/review/shoulders_before_after.png)
and [revision5 native geometry receipt](../assets/bodies/female_fit_v1/revision5_reference/upper_transition_review.json).

DECIDED / IMPLEMENTED revision6: soften the anterior arm/chest fold, then follow
the user's explicit chest-shape correction toward the2D reference: lower the
inherited raised mound, reduce forward projection and soften its medial join.
`upperTransition.frontArmFold` adds a compact anterior lobe across both parts;
`chestContour` applies a shared anterior-only deformation to skin and overlapping
source underwear, retaining its existing cut. It does not enlarge the whole
arm, change skeletal proportions or create new clothing. Authoring values:
fold volume0.95, chest lowering1.5 native units, excess projection scale0.84
about Y6.5 and midline setback0.60, all with smooth regional fades. Maximum
native delta versus revision5 is1.9584. [Actual comparison](../assets/bodies/female_fit_v1/review/torso_before_after.png)
and [revision6 geometry receipt](../assets/bodies/female_fit_v1/revision6_reference/torso_review.json).

Revision7 finishes shoulder shading in the same body builder. `surfaceNormals`
uses angle-weighted face normals across compatible coincident vertices in
Chest0/UpperArm, blended0.65 within smooth shoulder fades. Spatial tolerance
0.0001 native units and complete-link hard split45 degrees prevent cap/outer
skin mixing, including through a chain of intermediate normals. Preserve all
coordinates, topology/UV/weights/bones and the then-current revision6 chest shape.
For revision7, native binary comparison confirms only normal-array bytes changed;
maximum normal rotation6.1933 degrees. [Historical normal-only receipt](../assets/bodies/female_fit_v1/revision7_reference/surface_review.json).
Offline cap-color probes did not expose the highlighted closure surfaces in
the front/oblique authoring A-pose; this does not settle all native cap/overlap
cases and does not justify deleting/insetting closure faces.

2026-11-18 correction — DECIDED / IMPLEMENTED revision8: the user rejected the
initial bilateral sin² root lift because it sharpened the lower contour into
triangles. That lift is fully reverted to the revision7 uniform-lowering base.
Current `chestRounding` uses a mesh-derived Taubin guide from archived revision7
Chest0 and a mirrored compact Wendland-C2 field, shared by skin and underwear.
It rounds the local lower-pole/apex geometry while locking sternum and outer
attachment seams; source topology/UV/weights/bones remain intact. The guide is
centralized in `tools/body_assets/female_fit_chest_rounding_v1.json`, referenced
and hash-guarded by the common profile. Measured maximum displacement versus
the base is0.35247 native units; chest signed-volume change is−0.00455%.
Minimum sampled native-vertex Jacobian is0.58105; a sampled source-normal band
of±0.25 remains above0.56196. These bounded checks do not certify all space or
every animation. The user explicitly rejects the resulting breast shape; see the ribcage reset above.

The [body resource/BLEND/GLB, actual views and equal-height comparison sheets](../assets/bodies/female_fit_v1/README.md)
are current. Own flat DDSs use owned paths, not `bbr` VFS overrides or a required
Robert ESP. `tools/review_requiem_body.py` builds an isolated, unregistered
comparison with two private races/BODY/NPC sets. On macOS its optional private
app identity uses a byte-identical engine executable and read-only library
links; never target the user's running game by its shared OpenMW app ID.

TESTED:14 source/native/morph suites, including fixed head ring, coincident
Chest/Neck and Chest/UpperArm seams, local lower-pole curvature/volume/root-lock
checks, hard cap splits and facing normals. Source immutability, UV/topology/
weights/bones/bind/sidedness/bounds and `niftest` pass; current BLEND/Fit/UV/
weights/static GLB and front/oblique/profile clay views are checked. Current
revision8 native front/profile/held raised-arm pose review is PARTIAL TESTED.
The user rejects its shape; these technical checks do not accept anatomy. Earlier
revision7 native captures and revision6 timed motion evidence stay historical;
full animation/gameplay and user shape acceptance remain UNTESTED.
[Native receipts and explicit limits](../assets/bodies/female_fit_v1/native_review/README.md).
This is PARTIAL native validation, not all-animation/gameplay acceptance.

Preview correction: large Blender 'holes' were incorrectly attributed to the
source body. Native skin is one-sided; source underwear is two-sided. Match this
with culling, a Cycles backface-transparent shader and64 transparent bounces. Render the delivered BLEND after reopening it so temporary glTF export meshes cannot remain in the Cycles dependency graph.
Overlapping BODY caps also produce Cycles self-shadow acne. Offline silhouette
review disables body self-shadow rays, matching the no-shadow native fixture;
it does not delete polygons or prove manifold/PBR surface quality. The former
horizontal gray Z-band crossed the lower breast and created an artificial flat
edge; it is removed from current review views. Show the existing native
underwear geometry with owned flat materials instead. Separate neutral clay
front/oblique/profile views temporarily hide upper underwear to assess actual
geometry, then restore it. Native underwear retains its source design and
follows the common body field; no linen garment model has been introduced.

KNOWN ISSUE / UNTESTED: final skin textures, anatomical surface/joint refinement,
remaining coarse inherited joint/arm-cap contours and tiny overlap artifacts
near the source underwear/caps; chest/art acceptance remains pending,
source cap overlap/self-shadow behavior under final lighting, final head/hair,
full animation/combat/casting/furniture matrix and all-race/clothing integration.
The source duplicate pelvis face remains in NIF/BLEND (static glTF removes it).
The [Б4 consumer](../assets/dark_seducer/blockout_fit_v1/README.md) still uses the
previous narrow body profile and is now STALE for fit; refit only after body
silhouette review. It is not native armor. No creature/global NPC overrides or
production `Requiem_Visuals.omwaddon` are enabled. Adding the optional data root
alone changes nothing. Existing creature assets/gameplay remain intact.

## Body3 drawn T-pose reference — 2026-11-18

2026-11-18 comparison follow-up — IMPLEMENTED / bounded audit TESTED:
[actual evaluated study3 contours over original/T drawings](../assets/bodies/female_fit_v1/shoulder_study_v3/concept_comparison/README.md)
use one sole-to-deltoid uniform scale and translation only, no per-part warp
or leg reposing. Baseline study3 front waist is approximately8–14% wider;
full T hand span is approximately13% smaller. The old narrowest-row height
offset is unstable on a flat waist and superseded by study4's section audit. These are drawn
pixel comparisons with explicit landmark/edge uncertainty, not anatomical
targets. Individual calf breadth is close in the selected bands, while leg
stance differs substantially. Head proxy, zero breast volume, covered pelvis
and profile posture limit interpretation. Source model/scenes are unchanged.

DECIDED follow-up / IMPLEMENTED 2D DRAFT: the user requests the original
Body3 concept in the actual model's arm poses to make comparison clearer.
[T/A front/right/rear drawings and exact prompts](../assets/character_visuals/body3_b4_reference_v1/color/model_pose_studies_v1/README.md)
keep original design as authority and use actual mesh views for pose only.
Arm positions are reproduced qualitatively; ankle spacing and joint placement
still drift, especially in the A drawing. These new drafts do not supersede
the approved build or constitute calibrated projections. No geometry/game
change; user acceptance/exact pose match remain UNTESTED.

DECIDED request / IMPLEMENTED 2D DRAFT: show selected Body3 in T-pose to make
anatomical silhouette comparison easier. [Front/right/rear sheet](../assets/character_visuals/body3_b4_reference_v1/color/body_turnaround_t_pose.png)
uses the existing approved color drawing as its reference; retain selected
build, skin/hair palette and opaque linen wraps. Same drawn scale/alignment
guides, arms extended horizontally, right arm foreshortened in profile.
Visual QA checks pose/framing and qualitative continuity only. This drawing
is not a calibrated anatomical model, a metric blueprint or verification of
the current 3D mesh. User acceptance remains pending; no native/model change.
[Exact prompt/provenance](../assets/character_visuals/body3_b4_reference_v1/color/body_turnaround_t_pose_prompt.json).

## Playable body-test race — 2026-11-17

DECIDED / IMPLEMENTED: the user requests an ordinary in-game way to inspect
the current body. Separate opt-in `Requiem_Visuals_Test_RU.omwaddon` / `_EN`
define playable `req_visual_fit` (Тест тела Requiem / Requiem Body Test) and
unplaced female `req_visual_fit_npc`. Female skin parts and first-person hand
registration reference the current shared NIF. Male fallback and selectable
heads/hair reference vanilla Dark Elf resources through new BODY IDs. No Robert
ESP dependency, existing-record overrides, startup spawn, new runtime scripts,
global NPC replacement or new balanced racial-trait profile. Native Dark Elf
RADT baseline is copied for this visual test; no gameplay numbers are authored.

Use New Game → test race → Female, or summon the NPC without changing the
current character: `PlaceAtPC "req_visual_fit_npc" 1 120 0`. Clothing/armor uses
its own existing meshes and is not a new-body refit. This test is separately
enabled with the Visuals data root and exactly one language addon. The user's
RU profile is configured for it; a full engine restart is required.

TESTED:5 record suites,3 Python syntax files, existing unknown-race presentation
model; native RU NPC assembly and RaceDialog female selection/confirmation,
bare spawn command accepted. The existing private reviewer gains
`--test-race-addon` and reuses delivered registrations. [Evidence and limits](../assets/bodies/female_fit_v1/test_race_review/README.md).
Full Requiem chargen quest flow, all head/hair and first-person/clothing/armor/
animation acceptance remain UNTESTED. Known body surface/material limits remain.

## Provenance and distribution credits

The current body is **not made from scratch**. Original Robert geometry,
topology, UVs and weights form its foundation. Female-body credit: Robert and
Moranar; retain Bahamut/Razorpony as the original package's other contributors
with their actual roles. The installed0.3 ReadMe explicitly allows reuse with
credits. Preserve [the notice](../../THIRD_PARTY_LICENSES/RobertBodyDerived.txt)
and include Robert/Moranar in the optional mod's description. A bundled
derivative can have self-contained resource paths without requiring the
original ESP; this does not remove attribution. No Oblivion/Fullrest armor mesh
or textures are imported. Do not claim that a proportion edit removes source
authorship or that the whole body was authored by Requiem.

## Palette — 2026-11-17

DECIDED: the user's latest instruction supersedes violet in the archived Б4:
dark-grey gunmetal, dark-green woven skirt, silver edging and black leather.
Keep all original silhouette/coverage rules. Full-color sheets use neutral
daylight and swatches to distinguish the materials. The centralized authoring
palette is `tools/body_assets/dark_seducer_b4_palette.json`; the offline armor
scene uses separate cloth/leather materials, and the generic body stays neutral.
Shader values are placeholders, not final skin/armor texture maps or calibrated
color measurements. No installed/native gameplay appearance changes follow.

## Drawn reference set — 2026-11-17

IMPLEMENTED: [four requested sheets and exact prompts](../assets/character_visuals/body3_b4_reference_v1/README.md)
cover selected Body3 and Б4, with front/right/rear/three-quarter views and eight
detail zones each: hands/wrists, feet/ankles, neck/shoulder/chest/back, elbow,
waist/hip/skirt and knees/shins. They are intended for drawing other armor.
TESTED / visual QA: view/panel coverage and qualitative consistency only.
New strap/engraving constructions remain REVIEW REQUIRED; original Б4 wins.
Drawn turnarounds are not measured projections and cannot establish actual
body dimensions, skeleton/skin compatibility or motion clearance. Use the
separate 3D asset for production fit; image generation never replaces that check.
Four full-color versions under `color/` are current for palette; retain the
initial neutral drawings as shape/reference history, not current armor colors.

## Повседневная и парадная обувь великих домов — 2026-12-06

DECIDED / IMPLEMENTED. Прежние пары Хлаалу, Редорана и Телванни входят в рабочий и повседневный гардероб. Названия «для приёмов», «выходные», «знати» и «торжественные» в записях от 5 декабря обозначают исходные листы. В инвентаре RU и EN эти пары теперь различаются по крою. Идентификаторы прежних вещей сохраняются. Парадная обувь представлена тремя отдельными предметами типа Shoes.

| Дом и предмет | Крой и отделка |
| --- | --- |
| Хлаалу, `req_hlaalu_gala_shoes` | Кожа индиго, глубокие боковые вырезы, три сквозных ромба с золотистой окантовкой. Янтарь сидит в ромбовидной оправе у внешнего края. |
| Редоран, `req_redoran_gala_shoes` | Широкий бордовый мысок, рельефная перемычка, высокий щитковидный язычок с вышивкой и овальной гравированной серебряной застёжкой. |
| Телванни, `req_tel_gala_shoes` | Удлинённый миндалевидный мысок, тёмный сине-зелёный перед и каштановые боковины. Листовидные накладки сходятся к наружной бронзовой оправе с янтарём. |

Все три пары рассчитаны на ровную стопу Robert. Обе стороны пары крепятся через Left Foot (16). В вырезах видна родная кожа персонажа. Каждая вещь имеет отдельную модель для мира, иконку и сцену Blender со встроенными текстурами. Все три входят в тестовую выдачу одежды для примерки. [Сравнение эскизов и игровых моделей](../assets/character_visuals/great_house_formal_footwear/formal_shoes_comparison.jpg).

TESTED вне движка. На мужском и женском телах Robert проверены обе стопы и щиколотки в 43 позах. Пересечений с обувью не обнаружено. Кант и внутренняя обтачка совпадают по шву. На женской модели проверены четыре сочетания с юбкой и штанами в пяти позах. [Примерка Хлаалу](../assets/character_visuals/great_house_formal_footwear/H_fitting.jpg) · [Примерка Редорана](../assets/character_visuals/great_house_formal_footwear/R_fitting.jpg) · [Примерка Телванни](../assets/character_visuals/great_house_formal_footwear/T_fitting.jpg).

UNTESTED в графическом OpenMW. Осталось оценить блеск кожи и украшений, силу нормалей и вид парадной обуви с одеждой в игровом освещении.

### Парадные туфли Телванни на Robert

IMPLEMENTED. Для `req_tel_gala_shoes` вырез обеих туфель сформирован по поперечным сечениям стопы и щиколотки Robert. У подъёма край внутренней боковины встречается с диагональной каштановой накладкой под углом. У каждой детали своя кромка. Верх, загнутый край и подкладка сходятся на общей линии и наследуют веса стопы и голени у шва. Внутри смоделирована стелька. Каштановая деталь охватывает подъём, два кожаных листа подходят к бронзовой оправе янтаря с наружной стороны. [Сцена Blender](../assets/character_visuals/clothing_review/Парадные_туфли_Телванни.blend) · [Вырез до и после на обеих ногах](../assets/character_visuals/great_house_formal_footwear/Telvanni_gala_fit.jpg) · [Сравнение с концептом](../assets/character_visuals/great_house_formal_footwear/Telvanni_gala_comparison.jpg).

TESTED вне движка. На правой стопе женского Robert в исходной позе измерено кратчайшее расстояние от внутренней кромки до поверхности тела. После изменения кроя максимальное расстояние составило 0,27 единицы модели на наружном борту и 0,26 на внутреннем (по 32 точки на каждом). Обе стороны пары проверены на мужской и женской моделях в 43 позах, включая ходьбу, бег и положение сидя. Пересечений со стопами и щиколотками не обнаружено. На женской модели проверены четыре сочетания с юбкой и штанами в пяти позах. UNTESTED в графическом OpenMW после изменения кроя. [Запуск примерки](../assets/character_visuals/great_house_formal_footwear/Open_Telvanni_Fitting.command).

IMPLEMENTED. Носки обеих туфель укорочены в продольном направлении вместе со стелькой, подошвой, рантом и концами кожаных накладок. В исходной позе край ранта выступает за самый длинный палец Robert на 1,48 единицы модели против прежних 4,10. Замер выполнен по продольной оси стопы. TESTED вне движка на мужском и женском Robert в 43 позах. [Профиль до и после с отметкой пальцев](../assets/character_visuals/great_house_formal_footwear/Telvanni_gala_toe_length.jpg).

IMPLEMENTED. Контуры кожаных деталей повторяют рисунок концепта. Зелёная вставка сужается в острый лист, длинный изогнутый шов поднимается от ранта мыска к янтарю. Кромки выступают над кожей. Мелкое тиснение передано картами цвета, нормалей и блеска. [Концепт, прежняя и новая модель, геометрия без текстур](../assets/character_visuals/great_house_formal_footwear/Telvanni_gala_cut.jpg).

IMPLEMENTED. На наружной стороне обе кромки тёмно-коричневой вставки доходят до ранта. Верхняя накладка на подъёме отделана более светлой каштановой кожей. На внутренней стороне обеих туфель по [согласованному концепту](../../generated_images/exec-f8eb18e3-2fa3-47da-bb5d-d196315bb86c.png) выполнены сизо-голубой кожаный лист и тёмно-ореховая вставка под светлым верхним краем. Лист сходит остриём к ранту. Кромки и шов у мыска имеют собственную геометрию. [Внутренняя сторона модели рядом с концептом](../assets/character_visuals/great_house_formal_footwear/Telvanni_gala_inner.jpg).

IMPLEMENTED. На обеих туфлях сглажены выступы верхнего края над янтарём и над внутренней вставкой. По профилю стопы перемещены верх, подкладка, кромка и пришитые накладки вместе с весами кожи. [Вырез снаружи и изнутри до и после](../assets/character_visuals/great_house_formal_footwear/Telvanni_gala_rim.jpg).

### Парадные туфли Редорана на Robert

IMPLEMENTED. Для `req_redoran_gala_shoes` переделаны колодка, боковины, перемычка и щиток. Мысок удлинён, перемычка отведена к подъёму. Бордовый щиток с двойной серебряной вышивкой опирается на подъём, овальная застёжка стоит у его основания. Переработаны внутренняя сторона у свода и стык с подошвой. Сцена содержит шесть материалов с упакованными картами цвета и нормалей. Игровая пара содержит 64 976 треугольников. [Исходная сцена](../assets/character_visuals/great_house_formal_footwear/Redoran_gala_textured.blend) · [Сравнение с концептом и вид на стопе](../assets/character_visuals/great_house_formal_footwear/Redoran_gala_comparison.jpg).

Для версии до подгонки боковин: TESTED. Для обеих ног женского Robert проверены пересечения с поверхностью стопы и щиколотки в 44 позах. В отдельной сцене OpenMW осмотрены обе туфли спереди, сбоку, сверху и снизу, в стойке с юбкой, в шаге со штанами и сидя. Снимки показывают фактическую игровую модель. Мужская посадка остаётся UNTESTED. [Семь игровых ракурсов](../assets/character_visuals/great_house_formal_footwear/Redoran_gala_OpenMW.jpg) · [Открыть примерку на macOS](../assets/character_visuals/great_house_formal_footwear/Open_Redoran_Fitting.command).

IMPLEMENTED. Края выреза, подкладка и кант на обеих туфлях подогнаны по боковым сечениям женской стопы Robert. Между перемычкой и пяткой кожа заворачивается к стопе от прежнего основания у подошвы. В сечении у середины свода боковой зазор от кожи стопы до наружного края уменьшен с 1,31–1,38 до 0,35 единицы модели. Обе ноги проверены на пересечения в 44 позах вне движка. Посадка новой версии в OpenMW остаётся UNTESTED. [До и после на стопе](../assets/character_visuals/great_house_formal_footwear/Redoran_gala_side_fit.jpg).

IMPLEMENTED. Язычок имеет остроконечную верхушку, выступающие боковые углы и две плетёные серебряные полосы вокруг бордовой вставки. Корень щитка прикрывает овальная застёжка. После сравнения с игровым снимком свободную часть укоротили. После исправления стыка расстояние от центра застёжки до вершины составляет 3,97 единицы модели, наибольшая ширина щитка — 5,91. Основание язычка лежит поверх перемычки. При движении крепление под застёжкой следует за стопой. На каждой ноге в 44 позах проверены пересечения язычка и застёжки с деталями туфли. [Стык до и после](../assets/character_visuals/great_house_formal_footwear/Redoran_gala_tongue_joint.jpg). Изгиб вдоль подъёма и отворот боковых кромок сверены на женской стопе Robert. TESTED вне движка в 44 позах на каждой ноге. Повторный осмотр в OpenMW остаётся UNTESTED. [Язычок крупно рядом с концептом](../assets/character_visuals/great_house_formal_footwear/Redoran_gala_tongue.jpg).

IMPLEMENTED. Под застёжкой лежит отдельная накладка из кожи со ступенчатым передним срезом. Нижний слой перемычки виден в прямоугольных выемках. Скругление и боковая грань среза смоделированы по всему контуру, строчка идёт вдоль края накладки. После боковой примерки максимальный выступ верхней поверхности относительно перемычки уменьшен с 0,365 до 0,146 единицы модели. Глубина ступеней в выкройке уменьшена на 31%, строчка повторяет новый срез. TESTED вне движка на женском Robert в 44 позах на каждой ноге. [Концепт, текстурированная и серая модели](../assets/character_visuals/great_house_formal_footwear/Redoran_gala_stepped_leather.jpg).

### Черновая форма парадных туфель Хлаалу

IMPLEMENTED / TESTED в OpenMW 0.51.0. Предмет `req_hlaalu_gala_shoes` использует текстурированную примерочную пару для надевания и отдельный NIF для мира. Обновлена иконка, к шести материалам подключены карты нормалей и блеска с mip-уровнями. В отдельной игровой сцене на данмерке Robert осмотрены обе стопы, наружная и внутренняя стороны, подошвы снизу, посадка с юбкой, шаг в штанах и поза сидя. Светлое пятно стельки на подошвах отсутствует. [Снимки из OpenMW](../assets/character_visuals/great_house_formal_footwear/Hlaalu_gala_OpenMW.jpg) · [Запуск примерки на macOS](../assets/character_visuals/great_house_formal_footwear/Open_Hlaalu_Fitting.command). Клавиша N переключает семь видов. Для этой примерки сохранена полная сетка Blender (138 644 треугольника на пару). Мужская примерка и замер стоимости отрисовки на группе NPC остаются открытыми.

IMPLEMENTED в [текстурированной примерочной сцене](../assets/character_visuals/great_house_formal_footwear/Hlaalu_gala_textured.blend). Под подушечкой стопы увеличена толщина наружной подошвы. Обе туфли получили развёртку деталей, кожу индиго, тёплую подкладку, золотой кант по перемычке и трём сквозным ромбам, янтарь в оправе и наборный кожаный каблук. В сцену упакованы шесть пар карт цвета и касательных нормалей с каналами шероховатости и металличности. [Пять ракурсов, включая вид снизу и примерку на Robert](../assets/character_visuals/great_house_formal_footwear/Hlaalu_gala_textured_preview.jpg).

TESTED вне движка. На прямом и трёх косых видах снизу стелька скрыта подошвой. Для обеих подошв в 44 позах проверено отсутствие пересечений со стопами и щиколотками женского Robert. В сохранённой сцене проверены развёртки, веса, встроенные изображения и подключения шейдеров. Просмотр именно этого файла в интерфейсе Blender остаётся UNTESTED.

Предыдущая примерка без текстур — [Хлаалу, уточнённая посадка на подъёме](../assets/character_visuals/great_house_formal_footwear/Hlaalu_gala_fitted.blend). IMPLEMENTED в Blender. На обеих ногах перемычка расположена ближе к щиколотке, внутренний край мыска повторяет поперечный профиль стопы Robert. Для верха и оправы перенесены веса ближайших треугольников стопы. TESTED вне движка: в 44 положениях изменённые детали обеих туфель свободны от пересечений со стопами и щиколотками. В исходной позе проверена видимость пальцев под перемычкой с задних и косых верхних ракурсов. [Одинаковые ракурсы до и после](../assets/character_visuals/great_house_formal_footwear/Hlaalu_gala_fitted_comparison.jpg). UNTESTED в OpenMW.

IMPLEMENTED в той же сцене. Передний край перемычки лежит на мыске с нахлёстом. Внутренний конец укорочен и пришит к боковине по общей линии. Рядом с подошвой боковина сглажена. TESTED вне движка: в 44 положениях обеих туфель по всей линии нахлёста сохранён контакт, пересечений изменённых деталей со стопами и щиколотками Robert не обнаружено. При повторной проверке сзади и сверху пальцы скрыты. [Стык с внутренней стороны до и после](../assets/character_visuals/great_house_formal_footwear/Hlaalu_gala_medial_seam.jpg).

IMPLEMENTED в отдельной [сцене Blender](../assets/character_visuals/great_house_formal_footwear/Hlaalu_gala_blockout.blend). По [сравнению исходных моделей](../assets/character_visuals/great_house_formal_footwear/hlaalu_template_comparison.jpg) для новой примерки взяты подошва и низкий каблук парадной пары, стелька подогнана из сандалий Хлаалу. Закрытый мысок, задник и перемычка построены отдельно. На каждой перемычке три сквозных ромба и одна наружная оправа. Этот файл сохраняет первоначальный этап работы над формой.

IMPLEMENTED в черновике. Перемычка пересекает подъём по диагонали. Три сквозных ромба ступенями спускаются к наружной ромбовидной оправе с выпуклой вставкой. Линия выреза задника огибает пятку и плавно опускается к стельке. Изнутри задник заходит вперёд чуть дальше, чем снаружи.

TESTED вне движка. Сетка обеих туфель проверена на пересечения со стопами и щиколотками женского Robert в исходной позе, стойке, шаге, сидя и в восьми фазах бега. [Шесть ракурсов рядом с концептом](../assets/character_visuals/great_house_formal_footwear/Hlaalu_gala_blockout_views.jpg) · [Примерка на Robert](../assets/character_visuals/great_house_formal_footwear/Hlaalu_gala_blockout_fit.jpg). Материалы и нормали кожи и отделки теперь встроены в текстурированную примерочную сцену выше. Мужская посадка обновлённой версии ожидает игровой проверки.

## Great House clothing construction sheets

2026-12-05 · IMPLEMENTED / 2D DRAFT. У каждого из 18 комплектов есть дополнительный лист с видами сбоку и сзади в три четверти и с крупными планами края ткани. Для моделирования сверять с исходным анфасом и спинкой сторону запаха, длину слоёв, число застёжек и орнамент. Изнанка и подгиб, скрытые на исходнике, показаны как рабочий вариант конструкции. Посадка на Robert в движении проверяется для каждой конкретной модели.

| Дом | Одежда горожанок | Одежда знати |
|---|---|---|
| Хлаалу | [Три комплекта](../assets/character_visuals/hlaalu_townswomen_v1/README.md#ракурсы-для-моделирования) | [Три комплекта](../assets/character_visuals/hlaalu_noblewomen_v1/README.md#ракурсы-для-моделирования) |
| Телванни | [Три комплекта](../assets/character_visuals/telvanni_townswomen_v1/README.md#ракурсы-для-моделирования) | [Три комплекта](../assets/character_visuals/telvanni_noblewomen_v1/README.md#ракурсы-для-моделирования) |
| Редоран | [Три комплекта](../assets/character_visuals/redoran_townswomen_v1/README.md#ракурсы-для-моделирования) | [Три комплекта](../assets/character_visuals/redoran_noblewomen_v1/README.md#ракурсы-для-моделирования) |

## Hlaalu noblewomen — 2026-11-17

DECIDED scope: extend female Hlaalu clothing exploration to higher-status
civilians. IMPLEMENTED / 2D DRAFT: [three front/rear sheets and exact prompts](../assets/character_visuals/hlaalu_noblewomen_v1/README.md):
ХЗ1 fine shirt/blue waistcoat/ochre pleated skirt, ХЗ2 patterned gold reception
dress/light collar/blue belt, ХЗ3 long blue coat/ivory inner dress/gold borders.
Develop the ordinary set's shirts, folded collars and civilian layers through
finer textiles, skilled pleats and controlled ornaments. Proposed occasions do
not establish canonical ranks; cut/palette/symbol/NPC or item assignments remain
unapproved. Visual QA covers six figures/captions/coverage/flat shoes and related
civilian silhouettes. Construction/material response/jewelry fit, sitting/
walking and native fit UNTESTED. No prior art, body/native geometry, NPC wardrobe,
equipment/item mechanics or installed-game changes.

2026-12-05 · IMPLEMENTED. Повседневные туфли Хлаалу (`req_hlaalu_daily_shoes`) сделаны по листу ХЗ1. Широкий скруглённый мысок разделён продольным швом, от бокового края открытого подъёма к подошве идёт косой шов. Каблук низкий, под ровную стопу Robert. Обе туфли используют Left Foot (16) и сохраняют видимую кожу персонажа в вырезе. Выдача для примерки — `lua rqclothes`. [ХЗ1 и модель](../assets/character_visuals/hlaalu_noblewomen_v1/daily_shoes.jpg) · [Сцена Blender](../assets/character_visuals/clothing_review/Повседневные_туфли_Хлаалу.blend).

TESTED вне движка. На мужском и женском теле Robert проверены обе стопы и щиколотки в 43 позах. Пересечений с обувью не выявлено, край подкладки совпадает с кантом. На женской модели проверены пять поз с тремя парами штанов и юбкой Х1. [Смешанные комплекты и вид после снятия](../assets/character_visuals/hlaalu_noblewomen_v1/daily_shoes_fitting.jpg). UNTESTED в запущенной игре.

2026-12-05 · IMPLEMENTED. Туфли для приёмов Хлаалу (`req_hlaalu_reception_shoes`) сделаны по листу ХЗ2. У закрытого коричневого переда скруглённый мысок и три коротких шва, которые поднимаются от ранта к краю вставки. Низкий широкий каблук рассчитан на ровную стопу. Вырез открывает кожу самого персонажа. Обе туфли используют привязку Left Foot (16) и веса костей соответствующей ноги, как у сандалий Х1. Модель снятой пары имеет отдельную внутреннюю подкладку. Предмет доступен через `lua rqclothes`. [Сравнение с концептом](../assets/character_visuals/hlaalu_noblewomen_v1/reception_shoes.jpg) · [Сцена Blender](../assets/character_visuals/clothing_review/Туфли_для_приёмов_Хлаалу.blend).

TESTED вне движка. На мужском и женском теле Robert проверены обе стопы и щиколотки в 43 позах. Внутренняя обтачка стыкуется с кантом во всех этих позах. На женской модели проверены пять поз с тремя парами штанов и юбкой Х1. [Примерки](../assets/character_visuals/hlaalu_noblewomen_v1/reception_shoes_fitting.jpg). UNTESTED в запущенной игре.

2026-12-05 · IMPLEMENTED. Торжественные туфли Хлаалу (`req_hlaalu_ceremony_shoes`) повторяют профиль ХЗ3. На коричневом кожаном переде виден продольный шов. Через подъём проходит отдельная прошитая перемычка, концы которой спускаются на боковины. Низкий каблук подходит для ровной стопы Robert. Обе туфли используют слот Left Foot (16) и сохраняют родную кожу персонажа в вырезе. Выдача для примерки — `lua rqclothes`. [ХЗ3 и модель](../assets/character_visuals/hlaalu_noblewomen_v1/ceremony_shoes.jpg) · [Сцена Blender](../assets/character_visuals/clothing_review/Торжественные_туфли_Хлаалу.blend).

TESTED вне движка. На мужском и женском теле проверены обе стопы и щиколотки в 43 позах. Периметр перемычки совпадает с передом туфли во всех позах, а верхняя поверхность и строчка остаются снаружи. Кант и внутренняя обтачка движутся вместе. Примерка с юбкой Х1 и тремя парами штанов в пяти позах прошла без пересечений. [Смешанные комплекты и босые стопы](../assets/character_visuals/hlaalu_noblewomen_v1/ceremony_shoes_fitting.jpg). UNTESTED в запущенной игре.

## Hlaalu ordinary townswomen — 2026-11-17

2026-12-05 · IMPLEMENTED. The Х1 everyday sandals (`req_hlaalu_sandals`) have a broad forefoot strap, a sloping instep strap and a heel sling joined with small, domed brass rivets. The thin leather sole has a separate low heel lift. Both sexes use the same pair. The Shoes record attaches both sandals through Left Foot (16) and leaves Robert’s original toes and insteps visible, with the wearer's race and sex textures. The ground pair and inventory icon show empty sandals. Available with `lua rqclothes`. [Concept and fittings on two races](../assets/character_visuals/hlaalu_everyday/sandals.jpg) · [Packed Blender scene](../assets/character_visuals/clothing_review/Повседневные_сандалии_Хлаалу.blend).

TESTED offline on both feet in 43 poses on each of the male and female Robert references. Skin cleared the sole, straps and rivets. Both ends of each cross strap reached the footbed, and the heel sling stayed joined at both side rivets. Five mixed poses with the Х1 skirt and three pairs of trousers cleared the sandals. Both native meshes, the three localized addon records and the material maps passed their checks. Live equip/remove and daylight appearance remain UNTESTED. [Mixed fittings and barefoot reference](../assets/character_visuals/hlaalu_everyday/sandals_fitting.jpg).

2026-12-05 · IMPLEMENTED. The Х3 dress shoes (`req_hlaalu_dress_shoes`) follow the closed slip-ons in the modest best dress study. They have a centre-seamed dark-brown vamp, a short stitched tongue, a low curved opening and a broad heel under the level Robert foot. The instep shows the wearer's own skin. On Robert 0.3 the Right Foot skin contains both feet and the Left Foot skin is a one-triangle placeholder. The item claims only Left Foot (16). All 18 leather surfaces use that attachment filter and retain their original per-side bone weights. This fit targets the active Robert body. The dropped and inventory-inspection pair has recessed leather insoles. Both sexes use the same shoes. Available with `lua rqclothes`. [Concept and model](../assets/character_visuals/hlaalu_good_dress/dress_shoes.jpg) · [Blender fitting](../assets/character_visuals/clothing_review/Выходные_туфли_Хлаалу.blend).

The tongue is cut in one piece with the vamp. The centre seam and calfskin grain continue to its rounded crown. A narrow rolled edge turns inside onto the leather facing, which shares the edge’s vertex positions and weights. Both shoes passed the facing-to-edge and facing-to-vamp checks in 43 poses. [Tongues before and after](../assets/character_visuals/hlaalu_good_dress/tongue_fit.jpg).

TESTED offline on both feet in 43 poses each on female and male Robert. All shoe surfaces cleared the foot and ankle meshes. The neutral-pose underside test covered both soles, including the arch. Five female mixed fitting poses with the Grazelands, coastal and Erabenimsun trousers and the Х1 skirt found no intersections. The two NIFs passed the OpenMW reader, and the localized Shoes and BODY references were checked in all three addons. Live equipment transitions and daylight material appearance remain UNTESTED. [Mixed fittings and bare-foot removal reference](../assets/character_visuals/hlaalu_good_dress/dress_shoes_fitting.jpg).

2026-12-05 · IMPLEMENTED. The Х2 work shoes (`req_hlaalu_work_shoes`) follow the closed brown lace-up pair on the front and profile sheets. The Grazelands last supplies the starting foot shape. The lower opening, stitched quarters and plain creased vamp follow the Hlaalu design. The low heel and continuous outsole fit the stock level foot. The quarters now follow the ankle on the medial and lateral sides below the bound opening. At bind height 6.5, the right upper spans 4.73 units across a 4.28-unit Robert foot, down from 5.83. Both feet cleared the revised upper and binding in the 43 sampled female and male poses. [Front and three-quarter comparison](../assets/character_visuals/hlaalu_workwear/ankle_fit.jpg). Both sexes use the same shoes. The dropped pair has a recessed lining and supplies the inventory inspection model. The fitting command is `lua rqclothes`. [Concept and model](../assets/character_visuals/hlaalu_workwear/work_shoes.jpg) · [Packed Robert scene](../assets/character_visuals/clothing_review/Рабочие_башмаки_Хлаалу.blend).

TESTED offline on Robert. After a Blender fitting exposed the arch piercing the outsole, the heel block height was reduced from 1.99 to 0.81 native units and the sole brought down beneath the arch. All worn surfaces cleared the complete female and male Dunmer ankle and foot meshes in 43 sampled poses, including 32 run phases. The underside regression test reproduces the former clipping. [Before and after from below and in profile](../assets/character_visuals/hlaalu_workwear/heel_clearance.jpg). The full pair cleared Grazelands, coastal and Erabenimsun trousers and the Х1 skirt in five female fitting poses. Both NIFs passed OpenMW's native reader. Runtime lighting and equip/remove transitions remain UNTESTED. [Mixed fittings](../assets/character_visuals/hlaalu_workwear/work_shoes_fitting.jpg).

2026-12-03 · IMPLEMENTED, first female Robert fitting from Х1. The everyday
skirt (`req_hlaalu_town_skirt`) uses the ordinary Skirt slot. The slate-blue
cloth has broad vertical pleats, an overlapping front panel, a brown bound
hem and a narrow belt with a rectangular buckle. The skirt, trim, leather
and buckle have their own colour and normal materials. The localized item is
available for fitting. The shirt and ochre waistcoat remain concept art.
[Editable skirt on Robert](../assets/character_visuals/hlaalu_everyday/skirt.blend) ·
[Concept, rest views and sampled animation poses](../assets/character_visuals/hlaalu_everyday/skirt_fitting.jpg).

The pose study combines the worn NIF with the Zainab and Erabenimsun shirts.
Parts of the belt show through the Zainab shirt in front and the garments
intersect around the hip in the seated sample. Native mixed-set and material
checks remain UNTESTED.

Requested scope: Hlaalu clothing in the continuing female Body3 studies. The
initial batch focuses on ordinary townspeople. IMPLEMENTED / 2D DRAFT: [three
front/rear sheets and exact prompts](../assets/character_visuals/hlaalu_townswomen_v1/README.md):
Х1 light shirt/ochre waistcoat/blue-grey skirt/sandals, Х2 work shirt/waistcoat/
trousers, Х3 modest ochre best dress. Proposed cues: folded collars, soft short
waistcoats, practical urban fastenings and restrained ochre accents, interpreting
Hlaalu's local/Imperial cultural mix. Cuts/palettes/NPC assignments unapproved;
no canonical uniform established. Visual QA covers six figures/captions/coverage,
footwear and distinct civilian silhouettes. Exact construction, sitting/walking
and native fit remain UNTESTED. Higher-status drafts are tracked above. No previous
art, body/native geometry, NPC wardrobe/equipment, mechanics or game changes.

## Telvanni noblewomen — 2026-11-17

DECIDED scope: extend female Telvanni studies to noble civilian/social clothes.
IMPLEMENTED / 2D DRAFT: [three front/rear sheets and exact prompts](../assets/character_visuals/telvanni_noblewomen_v1/README.md):
ТЗ1 fine teal jacket/brown layered skirt, ТЗ2 plum reception dress/brown drape,
ТЗ3 teal inner dress/umber wrap overgown/one-shoulder drape. Develop the ordinary
set's curved panels and offset fastenings through finer textiles, layered drape,
tonal organic pattern and resin/metal fittings. These are proposed occasions,
not canonical ranks; cuts/palettes/motifs/NPC or item assignments unapproved.
Visual QA covers six figures/captions/coverage/flat shoes and coherent related
silhouettes. Exact drape/panel/clasp construction, sitting/walking/native fit
remain UNTESTED. No prior art, body/native geometry, NPC wardrobe/equipment,
item mechanics or installed-game changes.

2026-12-05 · IMPLEMENTED. Туфли знати Телванни (`req_tel_n1_daily_shoes`) сделаны по повседневному костюму ТЗ1. На передних боковинах две короткие косые строчки. Дугообразная накладка охватывает пятку и соединяется с верхом по всему краю. В глубоком вырезе видна собственная стопа персонажа. Пара использует Left Foot (16) и раздельные веса для обеих ног. Выдача для примерки — `lua rqclothes`. [Концепт и готовая пара](../assets/character_visuals/telvanni_noblewomen_v1/n1_daily_shoes.jpg) · [Сцена Blender](../assets/character_visuals/clothing_review/Туфли_знати_Телванни.blend).

TESTED вне движка. На мужском и женском теле Robert проверены обе стопы и щиколотки в 43 позах. Пересечений с обувью, разрывов у задника и расхождения обтачки с кантом не обнаружено. На женской модели в пяти позах также проверены юбка Т1 и штаны Грейзленда, побережья и Эрабенимсун. [Примерки](../assets/character_visuals/telvanni_noblewomen_v1/n1_daily_shoes_fitting.jpg) · [Швы и форма](../assets/character_visuals/telvanni_noblewomen_v1/n1_daily_shoes_detail.jpg).

2026-12-05 · IMPLEMENTED. Туфли для приёмов Телванни (`req_tel_n2_reception`) сделаны по переднему и боковому видам ТЗ2. У тёмно-коричневых туфель низкий округлый мысок и отдельная прошитая передняя деталь. Две тонкие дуги на кожаной боковине переданы тиснением в цветовой карте и карте нормалей. В вырезе видна стопа Robert. Пара закреплена через Left Foot (16), у каждой туфли веса своей ноги. Выдача для примерки — `lua rqclothes`. [Сравнение с ТЗ2](../assets/character_visuals/telvanni_noblewomen_v1/n2_reception.jpg) · [Сцена Blender](../assets/character_visuals/clothing_review/Туфли_для_приёмов_Телванни.blend) · [Швы и форма](../assets/character_visuals/telvanni_noblewomen_v1/n2_reception_detail.jpg).

TESTED вне движка. На мужской и женской моделях Robert в 43 позах проверены обе стопы и щиколотки, а также швы передней накладки и обтачки. Пересечений и расхождения швов не обнаружено. На женской модели проверены пять поз с юбкой Т1 и тремя парами штанов. [Примерки с другими комплектами](../assets/character_visuals/telvanni_noblewomen_v1/n2_reception_fitting.jpg).

2026-12-05 · IMPLEMENTED. Торжественные туфли Телванни (`req_tel_n3_ceremony`) завершают ряд ТЗ1–ТЗ3. Две косые линии, видные на боковом листе ТЗ3, переданы неглубокими складками пришитой кожаной полосы. Отдельно проработаны изогнутый шов у пятки, низкий каблук и скруглённый мысок. В вырезе видна собственная стопа Robert. Обе туфли крепятся через Left Foot (16) с весами соответствующей ноги. Выдача для примерки — `lua rqclothes`. [Сравнение с ТЗ3](../assets/character_visuals/telvanni_noblewomen_v1/n3_ceremony.jpg) · [Сцена Blender](../assets/character_visuals/clothing_review/Торжественные_туфли_Телванни.blend) · [Полоса и швы крупным планом](../assets/character_visuals/telvanni_noblewomen_v1/n3_ceremony_detail.jpg).

TESTED вне движка. На мужской и женской моделях Robert в 43 позах проверены обе стопы и щиколотки, посадка полосы на подъёме и стык канта с обтачкой. Пересечений со стопой и расхождения швов не обнаружено. На женской модели проверены пять поз с юбкой Т1 и штанами Грейзленда, побережья и Эрабенимсун. [Примерки и вид после снятия](../assets/character_visuals/telvanni_noblewomen_v1/n3_ceremony_fitting.jpg).

### Торжественное платье Телванни ТЗ3

IMPLEMENTED · На обоих плечах развёртка парчи учитывает изгиб от проймы к вороту. Цвет и карта нормалей следуют одной развёртке. TESTED вне игры на шести позах. В стойке 95-й процентиль растяжения по площади плеч снизился с 14 и 22 до 2,3 с обеих сторон. [Оба плеча до и после, включая ткань под накидкой](../assets/character_visuals/telvanni_noblewomen_v1/n3_ceremonial_gown_shoulders.jpg).

IMPLEMENTED · На спинке лифа цвет и рельеф парчи сходятся по центральному шву. Исправлена развёртка 929 треугольников, у которых ранее совпадала горизонтальная координата текстуры. Шнур надетого амулета проходит под стойкой и выходит к полумесяцу между лацканами. [Спинка и ворот до и после](../assets/character_visuals/telvanni_noblewomen_v1/n3_ceremonial_gown_back_and_cord.jpg).

IMPLEMENTED · Передний бирюзовый отворот спускается из-под бедренной броши одной мягкой складкой. По старой сетке верхний край несколько раз загибался обратно вверх, образуя зубцы в профиль. Лицевая ткань и изнанка перекроены вместе. TESTED вне игры в стойке и на кадре шага. При посадке сохраняются локальные пересечения с полами юбки. [Отворот до и после в двух ракурсах](../assets/character_visuals/telvanni_noblewomen_v1/n3_ceremonial_gown_front_turnback.jpg).

DECIDED / IMPLEMENTED · В центре ворота видна бирюзовая ткань. Украшение появляется при экипировке амулета. В общей посадке этого платья центр медного полумесяца приходится на место прежнего камня. [Платье без амулета и с амулетом](../assets/character_visuals/telvanni_noblewomen_v1/n3_ceremonial_gown_amulet.jpg).

IMPLEMENTED · Вышивка на верхней поле повторяет две композиции с листа ТЗ3. На переде ветвь растёт от косого подола вверх, со спины побеги расходятся вдоль противоположного края. Средняя пола оставлена преимущественно однотонной, на нижней тонкая ветвь следует вдоль кромки. Основа ткани непрерывна по обхвату. TESTED вне игры на экспортированной модели за полный оборот. [Концепт, прежняя и новая вышивка](../assets/character_visuals/telvanni_noblewomen_v1/n3_ceremonial_gown_brocade_reference.jpg).

IMPLEMENTED · На трёх коричневых полотнищах ТЗ3 жаккард и золотистые ветви построены по полному обороту кроя, с общей фактурой нитей и отдельным рисунком вдоль каждого подола. Под застёжкой внутренняя вставка заканчивается в нахлёсте у нижней кромки. Край запаха лифа и его кант идут по плавной диагонали от броши под пояс. TESTED вне игры: полный оборот, косые ракурсы лифа и посадка запаха на торсе Robert в стойке, шаге и сидя. [Поворот платья](../assets/character_visuals/telvanni_noblewomen_v1/n3_ceremonial_gown_orbit.webp) · [Лиф до и после](../assets/character_visuals/telvanni_noblewomen_v1/n3_ceremonial_gown_bodice_cut.jpg).

2026-12-06 · IMPLEMENTED для примерки. В основу лёг [концепт ТЗ3, вид спереди и сзади](../assets/character_visuals/telvanni_noblewomen_v1/telvanni_noble_ceremonial.png). Поверх длинного бирюзового платья лежат коричневые полотнища с вышивкой. Диагональный запах держится на трёх боковых застёжках. Драпировка с одного плеча переходит на спину. Для тканей, отделки, кожи и украшений сделаны карты нормалей.

При повторном сравнении с ТЗ3 изменён крой. Три коричневых полотнища с разной линией подола огибают бёдра. Кромки подвёрнуты, тёмная боковая пола закрывает просвет до нижней юбки, а два бирюзовых отворота видны спереди и со спины. Пояс поднимается ко второй застёжке. От плечевой броши драпировка огибает руку и спускается по диагонали спины к правой пройме. Ветви вышивки размещены по крою верхнего полотнища. [Концепт и экспортированная модель в двух ракурсах](../assets/character_visuals/telvanni_noblewomen_v1/n3_ceremonial_gown.jpg) · [Сцена Blender](../assets/character_visuals/clothing_review/Торжественное_платье_Телванни.blend).

IMPLEMENTED. На груди заложены косые складки от плечевой застёжки, у пояса отдельная сборка соединяет среднюю и нижнюю броши. Узкий вырез воротника открывает тёмную вставку у горла. У трёх светлых кабошонов и оправ настроен блик. Верхнее полотнище получило отдельную развёртку для двух разных ветвей вышивки спереди и сзади. Орнамент, основа парчи и карты нормалей включены в сцену Blender. [Концепт, предыдущий и новый крой крупно](../assets/character_visuals/telvanni_noblewomen_v1/n3_ceremonial_gown_details.jpg).

IMPLEMENTED. Лиф и пояс приталены по сечениям женского тела Robert. Ширина платья на уровне талии уменьшена примерно на 14%, ширина рукава в нижней части предплечья примерно на треть. Изогнутый кант проходит по ткани к манжете с двумя узкими рядами отделки. TESTED вне игры. В стойке, шаге и сидя манжеты и пояс свободны от пересечений с телом. [Концепт и сравнение посадки до и после](../assets/character_visuals/telvanni_noblewomen_v1/n3_ceremonial_gown_tailoring.jpg).

Предыдущая примерка с креплением у проймы. Со спины накидка сужалась к противоположной пройме. Её конец на лифе удерживала узкая коричневая перемычка с двумя поперечными закрепками. Ширина складок постепенно уменьшается к креплению. Боковые линии лифа и юбки плавнее сходятся к поясу. TESTED вне игры на экспортированной модели. Вся концевая кромка остаётся под перемычкой в стойке, шаге, сидя и с разведёнными руками. [Крепление до и после](../assets/character_visuals/telvanni_noblewomen_v1/n3_ceremonial_gown_back_attachment.jpg) · [Крепление в двух позах](../assets/character_visuals/telvanni_noblewomen_v1/n3_ceremonial_gown_back_poses.jpg) · [Переход к талии](../assets/character_visuals/telvanni_noblewomen_v1/n3_ceremonial_gown_waist.jpg).

IMPLEMENTED. Под грудью лиф прилегает ближе к телу. На задней стороне юбки запас уменьшен от ягодиц до середины бедра с плавным переходом к свободному подолу. TESTED вне игры. В стойке среднее расстояние между видимыми боковыми контурами в отмеченных зонах уменьшилось на 68% спереди и на 46% сзади. Результаты проверки пересечений ткани с телом и обувью совпали с предыдущим кроем в стойке, шаге и сидя. [Профиль до и после с контуром Robert](../assets/character_visuals/telvanni_noblewomen_v1/n3_ceremonial_gown_profile.jpg).

IMPLEMENTED. Слева из-под нижней кромки пояса выходит длинный бирюзовый отворот с подкладкой. Парные стёганые накладки с округлым кантом проходят по передней и задней сторонам каждого предплечья. Контур лифа и косые складки поверх груди смягчены. [Изменения кроя в трёх ракурсах](../assets/character_visuals/telvanni_noblewomen_v1/n3_ceremonial_gown_construction_fit.jpg) · [Рельеф одного рукава с обеих сторон](../assets/character_visuals/telvanni_noblewomen_v1/n3_ceremonial_gown_forearms.jpg).

DECIDED / IMPLEMENTED. По результату примерки восстановлена короткая накидка с провисанием между лопатками. Собранный конец ткани у правой проймы прихвачен небольшой овальной брошью со светлым кабошоном и выпуклым металлическим ободком. Боковой отворот юбки по-прежнему выходит из-под пояса. [Вид со спины до и после](../assets/character_visuals/telvanni_noblewomen_v1/n3_ceremonial_gown_back_brooch.jpg).

IMPLEMENTED. По крупным планам плеча на конструктивном листе ТЗ3 выполнена вышивка с разветвлёнными золотистыми стеблями. У передней броши побеги идут вдоль широких складок. На спине ветви поднимаются от нижнего края к плечу. Стебли имеют округлое сечение, тонкие кончики и следуют поверхности и костным весам ткани. По краю проходит узкий кант. [Концепт и примерка вышивки спереди и сзади](../assets/character_visuals/telvanni_noblewomen_v1/n3_ceremonial_gown_shawl_embroidery.jpg).

IMPLEMENTED. Накидка огибает верх рукава одной округлой поверхностью. По спине проходят две мягкие складки, нижний край плавно поднимается к правой броши. Вышивка и кант посажены на новую геометрию. TESTED вне игры. На экспортированной модели лицевая поверхность накидки не пересекает рукава и лиф в стойке, шаге, сидя и с разведёнными руками. Форму проверили в заднем ракурсе три четверти с материалами и с однотонным материалом. [Сравнение геометрии до и после](../assets/character_visuals/telvanni_noblewomen_v1/n3_ceremonial_gown_shawl_shape.jpg).

TESTED вне игры. В стойке, шаге, сидя и с разведёнными руками брошь закрывает все 35 вершин концевой кромки в задней проекции. В стойке и проверенном шаге полотно накидки не пересекается с телом. Для бокового отворота в четырёх позах ранее проверены выход из-под пояса и видимость средней линии поверх юбки.

IMPLEMENTED. Задние полотнища и бирюзовая нижняя юбка спускаются от бедра с небольшим расширением, ниже колена их кромки близки к вертикали. Форма согласована по всем слоям и канту. TESTED вне игры. На проверенном кадре шага у нижней юбки и внутренней коричневой полы устранены пересечения с правым коленом и щиколоткой. [Вид сбоку до и после](../assets/character_visuals/telvanni_noblewomen_v1/n3_ceremonial_gown_skirt_fall.jpg).

IMPLEMENTED. По рисунку ТЗ3 ворот перекроен как короткая стойка с подвёрнутой нижней кромкой. Сзади видны две линии шва, спереди края обрамляют бирюзовую вставку. TESTED вне игры. В стойке и на 68 кадрах ходьбы, бега, спринта и посадки стойка свободна от пересечений с шеей, верхом груди, головой и волосами примерочной модели. [Концепт и ворот до и после в трёх ракурсах](../assets/character_visuals/telvanni_noblewomen_v1/n3_ceremonial_gown_collar.jpg).

IMPLEMENTED. Передний бирюзовый отворот спускается из-под нижней броши, задний выходит из-под пояса. Под косым сгибом каждого видна более узкая оборотная сторона. Золотистые ветви вышиты вдоль сгибов и подшитого края. Обе детали получили свою развёртку, рисунок и рельеф нитей. TESTED вне игры. В исходной позе, стойке, шаге и сидя вся верхняя кромка переднего отворота скрыта брошью, заднего — поясом. В проверенных стойке и шаге лицевая поверхность передней складки свободна от пересечений с юбкой и телом. Сидя сохраняются пересечения передней детали у бедра и запястья. [Концепт и примерка до и после](../assets/character_visuals/telvanni_noblewomen_v1/n3_ceremonial_gown_turnbacks.jpg) · [Оба сгиба в профиль](../assets/character_visuals/telvanni_noblewomen_v1/n3_ceremonial_gown_turnbacks_side.jpg).

Женская модель Robert использует общую категорию Dress. Для примерки через `lua rqclothes` доступны платье `req_tel_n3_gown` и туфли `req_tel_n3_ceremony`. TESTED вне игры, в стойке, шаге и сидя: с торжественными туфлями Телванни и парадной обувью Хлаалу пересечений подола с обувью нет. KNOWN ISSUE: обнаружены пересечения с телом, в частности у пройм, а сидя — у бедра и полотнищ. UNTESTED в OpenMW, создание окна OpenGL завершилось ошибкой. [Примерки с двумя комплектами обуви](../assets/character_visuals/telvanni_noblewomen_v1/n3_ceremonial_gown_fitting.jpg).


## Redoran noblewomen — 2026-11-17

### Торжественный наряд Редорана РЗ3

2026-12-06 · IMPLEMENTED / TESTED в OpenMW 0.51.0. Команды `lua rqclothes` и `lua requiemclothes` используют общий список примерки. В него входит «Торжественное платье Редорана» / *Redoran ceremonial gown* (`req_redoran_n3_gown`, категория Dress). У платья собственные игровая запись, надеваемая и сложенная модели, материалы и иконка. В изолированной игре проверена выдача одного экземпляра через обработчик `lua rqclothes`.

2026-12-06 · DECIDED / IMPLEMENTED в [текущей сцене РЗ3](../assets/character_visuals/redoran_noblewomen_v1/redoran_n3_fitting_v2.blend). По концепту ворот выполнен как короткая тканевая стойка с узким разрезом спереди. Ожерелье исключено. Горловина пелерины спускается к прежней нагрудной броши. На обоих слоях верхние ряды сетки следуют дуге проймы, боковая часть лифа подходит к рукаву под пелериной. [Пройма и ворот до и после](../assets/character_visuals/redoran_noblewomen_v1/redoran_n3_armhole_collar.jpg).

TESTED в Blender. Стойка свободна от пересечений с телом, головой и обеими деталями волос во всех восьми позах сцены. TESTED в изолированной примерке OpenMW 0.51.0. Обе проймы осмотрены под углом, ворот — спереди и со спины. На контрольных кадрах шага и посадки зубчатый край под пелериной устранён. [Крупные планы в игре](../assets/character_visuals/redoran_noblewomen_v1/redoran_n3_armhole_collar_openmw.jpg).


2026-12-06 · IMPLEMENTED / 3D DRAFT. Первая [редактируемая примерка на женском Robert 0.3](../assets/character_visuals/redoran_noblewomen_v1/redoran_n3_fitting.blend) использует скелет, сетку втачных рукавов и посадку лифа и длинной нижней юбки из торжественного платья Телванни ТЗ3. По листу РЗ3 построены красное нижнее платье, тёмное распашное верхнее платье с прямой светлой отделкой, короткая пелерина с центральной застёжкой и пояс с серебряной пряжкой. Цветовые карты и карты нормалей ткани и отделки упакованы в сцену. В примерку включены торжественные туфли РЗ3.

2026-12-06 · IMPLEMENTED. Тёмное верхнее платье и красная основа перекроены по сечениям женского Robert. На уровне пояса ширина мантии уменьшилась с 21,13 до 16,84 единицы модели при ширине тела 14,66. На уровне бёдер — с 28,46 до 25,67 при ширине тела 22,35. У нижнего края ширина уменьшилась с 46,34 до 35,16. Пояс и пряжка посажены на новую талию. Пелерина повторяет контур плеч поверх рукавов. Под проймами вшиты красные ластовицы, передние полы следуют за бёдрами при посадке. [Сравнение анфас и в профиль](../assets/character_visuals/redoran_noblewomen_v1/redoran_n3_mantle_fit.jpg) · [Концепт и примерка на Robert](../assets/character_visuals/redoran_noblewomen_v1/redoran_n3_fitting.jpg).

TESTED в Blender. В стойке и на проверенном кадре шага тёмное платье свободно от пересечений с телом. В стойке пелерина свободна от пересечений с верхним платьем и рукавами. Оба подола проходят над обувью РЗ3 во всех трёх проверенных позах. TESTED в OpenMW 0.51.0 на временном экспорте через запись примерочного платья. Осмотрены стойка с туфлями РЗ3 с трёх сторон, кадры шага и посадки с туфлями Хлаалу, ткань у груди и вид после снятия. [Игровые ракурсы](../assets/character_visuals/redoran_noblewomen_v1/redoran_n3_mantle_openmw.jpg).

DECIDED scope: extend the female Redoran clothing exploration to higher-status
civilians. IMPLEMENTED / 2D DRAFT: [three front/rear sheets and exact prompts](../assets/character_visuals/redoran_noblewomen_v1/README.md):
РЗ1 fine jacket/pleated skirt, РЗ2 patterned reception dress/ivory panel, РЗ3
inner dress/open overgown/short soft mantle. Richer cloth, pleats, selective
embroidery and small silver fittings retain the ordinary set's closed, balanced
tailoring. These are proposed occasions, not canonical ranks; cuts/palettes/
symbolism and NPC/item assignments remain unapproved. Visual QA covers six
figures/captions/coverage/flat shoes and related but distinct silhouettes.
Construction, sitting/walking/native fit remain UNTESTED. No previous art,
body/native geometry, NPC wardrobe, item mechanics or installed-game changes.

2026-12-05 · IMPLEMENTED. Туфли знати Редорана (`req_redoran_n1_noble_shoes`) сделаны по повседневному костюму РЗ1. На передней кожаной детали продольная строчка доходит до кончика мыска. Поперечные швы по сторонам и косая линия соединения с боковиной читаются в профиль. Низкий каблук рассчитан на обычную постановку стопы Robert, в вырезе видна кожа персонажа. Обе туфли используют Left Foot (16) и веса костей соответствующей ноги. Выдача для примерки — `lua rqclothes`. [РЗ1 и модель](../assets/character_visuals/redoran_noblewomen_v1/n1_noble_shoes.jpg) · [Сцена Blender](../assets/character_visuals/clothing_review/Туфли_знати_Редорана.blend) · [Швы и форма](../assets/character_visuals/redoran_noblewomen_v1/n1_noble_shoes_detail.jpg).

TESTED вне движка. На двух телах Robert в 43 позах проверены обе стопы и щиколотки, крепление передней детали и соединение канта с внутренней обтачкой. Пересечений и расхождения швов не обнаружено. В пяти позах на женской модели проверены юбка Телванни Т1 и штаны Грейзленда, побережья и Эрабенимсун. [Примерки с другими комплектами](../assets/character_visuals/redoran_noblewomen_v1/n1_noble_shoes_fitting.jpg).

2026-12-05 · IMPLEMENTED. Туфли для приёмов Редорана (`req_redoran_n2_reception`) сделаны по листу РЗ2. Широкая кожаная перемычка огибает подъём, её короткие концы пришиты к боковинам. Закруглённый язычок выкроен вместе с передом. На мыске проходит поперечный шов, а низкий каблук рассчитан на обычную постановку стопы Robert. Обе туфли крепятся через Left Foot (16) с весами своей ноги. Выдача для примерки — `lua rqclothes`. [РЗ2 и готовая пара](../assets/character_visuals/redoran_noblewomen_v1/n2_reception.jpg) · [Сцена Blender](../assets/character_visuals/clothing_review/Туфли_для_приёмов_Редорана.blend) · [Перемычка и швы](../assets/character_visuals/redoran_noblewomen_v1/n2_reception_detail.jpg).

TESTED вне движка. На мужском и женском теле Robert проверены обе стопы и щиколотки в 43 позах. Периметр перемычки совпадает с верхом, края канта и обтачки сходятся без щели. На женской модели в пяти позах проверены юбка Телванни Т1 и штаны Грейзленда, побережья и Эрабенимсун. [Примерки с другими комплектами](../assets/character_visuals/redoran_noblewomen_v1/n2_reception_fitting.jpg).

2026-12-05 · IMPLEMENTED. Торжественные туфли Редорана (`req_redoran_n3_ceremony`) завершают ряд РЗ1–РЗ3. Широкая передняя деталь соединяется с боковинами по косой двумя рядами строчки. Тонкие дуги на кожаном мыске переданы цветом и картой нормалей. Низкий каблук подходит под обычную постановку стопы Robert. Обе туфли крепятся через Left Foot (16), в вырезе видна кожа персонажа. Для примерки используется `lua rqclothes`. [РЗ3 и готовая пара](../assets/character_visuals/redoran_noblewomen_v1/n3_ceremony.jpg) · [Сцена Blender](../assets/character_visuals/clothing_review/Торжественные_туфли_Редорана.blend) · [Крупный план мыска и швов](../assets/character_visuals/redoran_noblewomen_v1/n3_ceremony_detail.jpg).

TESTED вне движка. У окончательного варианта мысок плавно скруглён от ранта до подъёма. На мужской и женской моделях Robert в 43 позах проверены обе стопы и щиколотки, а также передний шов и стык канта с обтачкой. Пересечений со стопой и расхождения швов не обнаружено. На женской модели в пяти позах проверены юбка Телванни Т1 и штаны Грейзленда, побережья и Эрабенимсун. [Примерки с другими комплектами](../assets/character_visuals/redoran_noblewomen_v1/n3_ceremony_fitting.jpg).

## Redoran ordinary townswomen — 2026-11-17

DECIDED scope: ordinary Redoran civilian clothing in the continuing female
Body3 studies. IMPLEMENTED / 2D DRAFT: [three front/rear sheets and exact prompts](../assets/character_visuals/redoran_townswomen_v1/README.md):
Р1 grey tunic-jacket/pleated skirt, Р2 work shirt/trousers/apron, Р3 modest
red-brown best dress with grey sewn yoke. Proposed cues: balanced centre-front
fastenings, closed necklines, plain reinforced cloth and restrained red accents.
These are artistic interpretations, not canonical uniforms; no garment, palette
or NPC assignment approved. Visual QA covers six figures/captions/coverage,
closed shoes and civilian silhouettes. Pleat/seam/yoke/apron construction,
sitting/walking and native fit remain UNTESTED. No existing art, body/native
geometry, NPC wardrobe/equipment or installed-game changes.

2026-12-03 · IMPLEMENTED / 3D DRAFT. [Р1 editable skinned outfit](../assets/character_visuals/redoran_townswomen_v1/r1/redoran_everyday.glb)
follows the everyday sheet. The jacket uses the Robert-fitted Grazelands shirt block,
with a cut-in madder yoke, centre placket, three toggles, cuffs, belt and flared tails.
The calf-length skirt has front and back pleats and a narrow woven hem stripe.
Seven materials include embedded colour and tangent-normal maps.
The [front, back and stride fitting](../assets/character_visuals/redoran_townswomen_v1/r1/redoran_everyday.jpg)
uses Robert and existing Grazelands shoes for scale. The GLB contains the garments and skeleton.
Game integration, seated fit and mixed outfits are UNTESTED.

2026-12-05 · IMPLEMENTED. У повседневных ботинок Редорана из Р1 (`req_redoran_everyday_boots`) короткое кожаное голенище с обтачкой, фигурные швы вокруг пятки, округлый мысок и низкий каблук. Обе стороны пары используют слот Left Foot (16) на Robert и веса костей соответствующей ноги. У снятой пары видна внутренняя подкладка. Выдача для примерки — `lua rqclothes`. [Р1 и готовая обувь](../assets/character_visuals/redoran_townswomen_v1/everyday_boots.jpg) · [Сцена Blender](../assets/character_visuals/clothing_review/Повседневные_ботинки_Редорана.blend).

TESTED вне движка. Посадка на обеих ногах проверена в 43 позах на каждом из двух тел Robert. Стопы и щиколотки не пересекаются с ботинками. Обтачка и кант голенища сохраняют общий край. В пяти женских позах проверены юбка Хлаалу и штаны Грейзленда, побережья и Эрабенимсун. [Примерки с другими комплектами](../assets/character_visuals/redoran_townswomen_v1/everyday_boots_fitting.jpg) · [Жакет и юбка Р1 с собственной обувью](../assets/character_visuals/redoran_townswomen_v1/r1/r1_boots_outfit.jpg). Надевание, снятие и вид кожи при игровом освещении остаются UNTESTED в OpenMW.

2026-12-05 · IMPLEMENTED. Выходные туфли Редорана из Р3 (`req_redoran_dress_shoes`) имеют низкий каблук, открытый подъём и отдельный округлый кожаный мысок с двумя рядами строчки. Косой шов соединяет перед с боковиной, дугообразный шов обводит пятку. В вырезе видна собственная стопа Robert. Обе стороны пары используют Left Foot (16) и веса костей соответствующей ноги. Выдача для примерки — `lua rqclothes`. [Р3 и игровая модель](../assets/character_visuals/redoran_townswomen_v1/dress_shoes.jpg) · [Сцена Blender](../assets/character_visuals/clothing_review/Выходные_туфли_Редорана.blend).

TESTED вне движка. Посадка на обеих ногах проверена в 43 позах на мужской и женской моделях Robert. Между стопой и обувью не выявлено пересечений. Край мыска совпадает с передом во всех позах, внутренняя обтачка выреза сходится с кантом. Пять женских поз проверены с юбкой Х1 и тремя парами штанов. [Примерки с другими комплектами](../assets/character_visuals/redoran_townswomen_v1/dress_shoes_fitting.jpg). UNTESTED в запущенной игре.

2026-12-05 · IMPLEMENTED. Рабочие ботинки Р2 (`req_redoran_artisan_boots`) завершают тройку обуви с листов Р1–Р3. По боковому виду Р2 сделаны широкий отрезной мысок с одинарной строчкой, фигурные боковые швы и низкий наборный каблук. Скрытый под брюками край короткого голенища выполнен гладким, с внутренней кожаной обтачкой. Обе стороны пары закреплены через Left Foot (16) и используют веса костей своей ноги. Выдача для примерки — `lua rqclothes`. [Р2 и готовая пара](../assets/character_visuals/redoran_townswomen_v1/artisan_boots.jpg) · [Сцена Blender](../assets/character_visuals/clothing_review/Рабочие_ботинки_Редорана.blend).

TESTED вне движка. На мужском и женском Robert в 43 позах проверены обе стопы и щиколотки. Край отрезного мыска и стык канта с обтачкой сохраняют контакт. В пяти женских позах проверены юбка Х1 и штаны Грейзленда, побережья и Эрабенимсун. [Примерки с другими комплектами](../assets/character_visuals/redoran_townswomen_v1/artisan_boots_fitting.jpg). UNTESTED в игре.

2026-12-05 · IMPLEMENTED / TESTED вне движка. На Р2 боковина плавно переходит в подъём и голенище. Отрезной мысок вшит по локальному разрезу, рант огибает его по ровной линии. На обеих сторонах проверены форма при однотонном освещении, стык швов с текстурой, посадка на двух телах Robert в 43 позах и сочетания с другими комплектами. [Крупный план до и после](../assets/character_visuals/redoran_townswomen_v1/artisan_boots_sides.jpg).

## Telvanni ordinary townswomen — 2026-11-17

DECIDED scope: female Body3 clothing for ordinary Telvanni townspeople; mage
robes are excluded from this exploration. IMPLEMENTED / 2D DRAFT: [three new
front/rear sheets and exact prompts](../assets/character_visuals/telvanni_townswomen_v1/README.md):
Т1 everyday jacket/skirt, Т2 work shirt/trousers/apron, Т3 modest best dress and
short jacket. Proposed common cues: offset fastenings, curved seams/rounded
overlaps, narrow belts and restrained organic edging. These are artistic
inferences, not canonical uniforms. No cut, palette or NPC assignment approved.
Visual QA covers six figures/captions/coverage/closed shoes and civilian
silhouettes. T1 material-caption typo corrected via image_gen; provenance kept.
Seam/fastener/pocket construction, movement/sitting/native fit remain UNTESTED.
No existing art, body/native geometry, NPC wardrobe or installed-game changes.

2026-12-03 · IMPLEMENTED / 3D DRAFT. The first T1 fitting is the separate
calf-length skirt on stock Robert. A curved overlapping front panel carries
a narrow umber binding over a closed moss-grey shell. Both materials have
tangent normals. The female fitting item `req_tel_t1_skirt` uses the ordinary
Skirt worn part and Groin BODY in all three addons. The palette and cut remain
provisional. [Editable skinned mesh](../assets/character_visuals/telvanni_townswomen_v1/telvanni_t1_skirt.glb)
· [Offline fitting with the Zainab shirt](../assets/character_visuals/telvanni_townswomen_v1/t1_skirt_fitting.jpg).
OpenMW mixed-set fitting and worn normal intensity remain UNTESTED.

2026-12-05 · IMPLEMENTED. Повседневные туфли Т1 (`req_tel_t1_shoes`) сделаны по основному и боковому листам Телванни. Продольный шов проходит от мыска через отдельную накладку на подъёме. По бокам накладки проложены две дуги строчки. У туфель низкий наборный каблук, в вырезе видна стопа Robert. Обе стороны пары закреплены в слоте Left Foot (16) и используют веса костей своей ноги. Выдача для примерки — `lua rqclothes`. [Концепт и готовая пара](../assets/character_visuals/telvanni_townswomen_v1/t1_shoes.jpg) · [Сцена Blender](../assets/character_visuals/clothing_review/Повседневные_туфли_Телванни.blend).

TESTED вне движка. На мужском и женском теле Robert в 43 позах проверены обе стопы, щиколотки, общий шов накладки и стык канта с обтачкой. В пяти женских позах проверены юбка Т1, штаны Грейзленда, побережья и Эрабенимсун. [Примерки](../assets/character_visuals/telvanni_townswomen_v1/t1_shoes_fitting.jpg) · [Боковины с кожей и без текстуры](../assets/character_visuals/telvanni_townswomen_v1/t1_shoes_detail.jpg). Игровая примерка остаётся UNTESTED.

2026-12-05 · IMPLEMENTED. Рабочие башмаки Телванни Т2 (`req_tel_t2_work_shoes`) повторяют округлый мысок с поперечным швом и фигурные накладные боковины с листа ремесленницы. Гладкое голенище с кожаной обтачкой заходит под манжету рабочих штанов Грейзленда. Низкий каблук рассчитан на обычную постановку стопы Robert. Обе стороны пары закреплены в слоте Left Foot (16) и используют веса костей своей ноги. Выдача для примерки — `lua rqclothes`. [Концепт и готовая пара](../assets/character_visuals/telvanni_townswomen_v1/t2_work_shoes.jpg) · [Сцена Blender](../assets/character_visuals/clothing_review/Рабочие_башмаки_Телванни.blend).

TESTED вне движка. На мужском и женском теле Robert проверены обе стопы и щиколотки в 43 позах. Накладные боковины сохраняют контакт по всему контуру, обтачка сходится с кантом. В пяти женских позах проверены штаны Грейзленда, побережья и Эрабенимсун и юбка Т1. [Примерки](../assets/character_visuals/telvanni_townswomen_v1/t2_work_shoes_fitting.jpg) · [Боковины крупным планом](../assets/character_visuals/telvanni_townswomen_v1/t2_work_shoes_detail.jpg). Игровая примерка остаётся UNTESTED.

2026-12-05 · IMPLEMENTED. Выходные туфли Телванни Т3 (`req_tel_t3_dress_shoes`) завершают тройку городской обуви Т1–Т3. Глубокий вырез открывает подъём собственной стопы персонажа. Верх отделан тонким кожаным кантом, задник пришит по косой, под пяткой низкий наборный каблук. Обе туфли занимают один дополнительный слот Left Foot (16). Для примерки используется `lua rqclothes`. [Сравнение с концептом](../assets/character_visuals/telvanni_townswomen_v1/t3_dress_shoes.jpg) · [Сцена Blender](../assets/character_visuals/clothing_review/Выходные_туфли_Телванни.blend).

TESTED вне движка. На мужской и женской моделях Robert в 43 позах проверены пересечения со стопой и щиколоткой, крепление задника, обтачка и кант. В пяти положениях проверены стыки с юбкой Телванни и тремя парами штанов. [Примерки](../assets/character_visuals/telvanni_townswomen_v1/t3_dress_shoes_fitting.jpg) · [Крупный план с текстурой и без](../assets/character_visuals/telvanni_townswomen_v1/t3_dress_shoes_detail.jpg).

## Ashlander wise women, Mabrigash and travel clothes — 2026-11-17

DECIDED scope: extend the female camp-clothing exploration to wise women,
Mabrigash with a possible seer variation, and wandering civilian travellers.
IMPLEMENTED / 2D DRAFT: [six front/rear sheets and exact prompts](../assets/character_visuals/ashlander_ritual_travel_women_v1/README.md):
Ш long wise-woman robe, М practical Mabrigash tunic/panels/trousers, П proposed
seer robe/mantle, Д1 light Grazelands road clothes, Д2 enclosed ash-road clothes,
Д3 coastal mantle/layers. Role studies are barefoot; road studies have shoes or
boots. Original camp/reference assets remain unchanged.

All cuts/palettes/symbols are proposals. Original Mabrigash witch-warrior/Ghost
Snake dialogue grounds the theme, not a new canonical seer rank or hierarchy.
Ш/П are visual robe candidates; native item classification and robe mechanics
remain undecided/unimplemented. Visual QA covers twelve figures/captions,
opaque coverage, distinct role/travel silhouettes and footwear. Exact seams,
headgear/goggles, sitting/walking/casting and native fit are UNTESTED. No armor
models, body/native geometry, NPC wardrobe/equipment or installed-game changes.

The practical М study subsequently became the [Mabrigash wrap tunic](#mabrigash-wrap-tunic).

### Ashlander front closures and collars

2026-12-04 · IMPLEMENTED. The wise woman's teal collar crosses at the throat, with a wider stepped ochre trim on the shoulders. The Erabenimsun shirt has a notched stand collar, a central bow and a patterned placket that reaches the shoulder clear of the bow. The Ashlands coat has a continuous shoulder-to-sash lapel and two bows. On the coastal mantle the front panels overlap below the horn toggle, with the stepped hem visible on both levels.

The four native female meshes and matching Blender fitting scenes carry the revised shapes. Front and three-quarter views, a walking frame and a seated frame were inspected on the Robert rig outside the engine. A fresh OpenMW fitting of these revisions is pending. [Concept, previous mesh and revised mesh](../assets/character_visuals/ashlander_front_details_20261204.jpg).

2026-12-05 · IMPLEMENTED. The two side closures of the Ashlands coat tie across a narrow bound edge on the wearer's left, running from the diagonal lapel down into the sash. Each cord has two sewn-in ends, downward loops and hanging tails. The facing and cords follow the coat's local skin weights. On the Robert rig the four attachment points stayed within 0.046 model units of their cloth anchors across standing, sitting, 12 walking and 32 running samples. The native mesh and packed fitting scene carry the same closure. [Concept, previous closure and revised fitting](../assets/character_visuals/ashlands_road/coat_side_ties.jpg).

2026-12-05 · IMPLEMENTED. The upper end of the Ashlands coat's diagonal facing turns into the collar binding on the wearer's left. The narrower side binding joins it above the top tie. The six vertices across the end of the lapel stayed within 0.121 model units of the collar fold in the bind pose, idle, seated, 12 walking and 32 running samples. [Shoulder from above with and without the headwrap, and in a walking pose](../assets/character_visuals/ashlands_road/coat_shoulder.jpg).

### Wise woman and Mabrigash seer robes

2026-12-05 · DECIDED / IMPLEMENTED. Both robe skirts use a constant-width facing referenced to the visible chest facing. The sew line is offset from the actual free edge in three dimensions. In 62 transverse sections per skirt, measured along the fabric from the hem area to the sash, the wise woman facing is 3.05–3.13 native units wide and the seer facing is 3.08–3.14. Both sewn joins stay closed in 79 offline Robert poses. [Frontal and three-quarter views](../assets/character_visuals/ashlander_ritual_robes/robe_facing_width.jpg).

2026-12-05 · DECIDED / IMPLEMENTED. On both robes the turned facing follows the free edge from the bodice, beneath the sash, down to the woven hem. Its width at the waist follows the bodice facing. The lower facing replaces the corresponding section of the outer skirt panel and uses the upper facing’s fabric, with the grain along the edge. The sewn side shares positions and bone weights with the skirt. The two sides of the sewn join remained coincident in all 79 offline Robert poses. [Front three-quarter comparison and waist details](../assets/character_visuals/ashlander_ritual_robes/robe_facing_continuity.jpg).

2026-12-05 · IMPLEMENTED. The outer panel now follows the dressed Robert hip below the sash on both robes. The eased edge and its underlap follow the same hip contour. The original fitting below checked cloth against cloth. In the revised fitting the skin and underwear tie are fully covered in frame 1, idle, walking, running and ordinary sitting from three oblique angles. The two panels clear each other in 78 of 79 offline skeletal poses. See the [reported view before and after](../assets/character_visuals/ashlander_ritual_robes/robe_hip_clearance.jpg) and the [remaining deep-flexion contact](../KNOWN_ISSUES.md#ashlander-female-role-and-road-clothes--2026-11-17).

2026-12-05 · DECIDED / IMPLEMENTED. Both robe skirts and both Ahemmusa linen dresses carry the bodice overlap through the sash to one free, turned edge at the hem. The underlap extends behind that edge. The opposite hip has a shallow drape and a continuous hem. The green hip wrap covers the upper part of the linen overlap. The patterned borders follow the revised cut. Offline checks on the worn NIFs found no intersections of the exposed lip or outer panel with the underlap at the revised opening in 79 Robert poses per garment. The robe borders met the skirt at the same skinned positions in idle, a walking sample and sitting. [Waist and hem before and after on all four garments](../assets/character_visuals/ashlander_ritual_robes/skirt_wrap_fitting.jpg).

2026-12-05 · IMPLEMENTED. The wool gathers immediately below the sash across the back and flanks of each robe. Ridges of different widths and lengths fade over the upper hips. The folds are shaped in the worn meshes and fitting scenes so they follow the existing skinning and respond to light. In ten sampled Robert poses per robe the sash cleared the underlying skirt, bodice and body at every sampled sash vertex and triangle centre. [Rear silhouettes and waist details](../assets/character_visuals/ashlander_ritual_robes/robe_waist_gathers.jpg).

2026-12-05 · IMPLEMENTED. Both robe foundations use a low-contrast wool weave in the diffuse and normal maps. The charcoal skirt has a revised unwrap. In the rear idle view its area-weighted median stretch ratio fell from 1.42 to 1.14. The teal wool uses fine crossed yarns across the skirt and bodice. [Matched rear views and cloth detail](../assets/character_visuals/ashlander_ritual_robes/robe_wool_before_after.jpg).

2026-12-05 · DECIDED / IMPLEMENTED. The seer’s dark under-robe must read as a finished wrap garment with the plum cape hidden. Its neck opening is fitted to the Robert body. One continuous faced edge runs from the tucked underlap around the nape, crosses at the front V and continues diagonally into the sash. Its turned margins and wool grain follow the length of the strip. This replaces the broad collar base and separate chest strip that relied on the cape to cover their ends. The cape and garment still share their existing robe slot. Compared the base garment from the front, back and above, then restored the cape in the same fitting pose. In 79 sampled poses the lower end remained under the belt and the sampled chest section cleared the bodice. [Base garment with and without the cape](../assets/character_visuals/ashlander_ritual_robes/seer_robe_without_cape.jpg).

2026-12-05 · IMPLEMENTED. The seer’s right cape hem spans the bodice and sleeve in a shallow curve. The cloth and serpent border share their seam and spread the arm movement across the shoulder. The V collar turns under the cape. The visible diagonal facing follows the bodice between the clasped side and the opposite waist, with both ends concealed. Compared the reported front and rear views in fitting frame 1. In 79 sampled Robert poses the cape seam stayed coincident, and the top and bottom ends of the facing stayed behind the cape and sash in front projection. [Frame 1 comparison and original concept](../assets/character_visuals/ashlander_ritual_robes/seer_cape_drape_and_overlap.jpg).

2026-12-05 · IMPLEMENTED. The seer’s plum cape uses a continuous UV layout fitted to the dressed Robert surface in idle. The serpent border follows its measured arc and local width up to the shoulder clasps. Across the front panel the area-weighted median of maximum to minimum UV stretch in idle fell from 4.48 to 1.04 on the cloth and from 3.36 to 1.62 on the patterned border. The existing diffuse and normal maps use the same revised coordinates. Checked corresponding Blender face corners and native NIF UVs. [Original concept, cloth and checker comparison](../assets/character_visuals/ashlander_ritual_robes/seer_cape_weave.jpg).

2026-12-05 · DECIDED / IMPLEMENTED. The wise woman’s diagonal facing continues underneath the ochre stole to the brown sash. The visible edge disappears gradually behind the stole as on the front concept. The earlier mid-chest cut left a visible tip in the first fitting pose. The two rear bodice panels now sit below and inside the teal stand collar. In offline fittings the bodice cleared the back of the stand in 79 sampled poses and the sash concealed the entire bottom edge of the facing in each pose. [Concept and close views with the hidden facing exposed](../assets/character_visuals/ashlander_ritual_robes/wise_lapel_at_waist.jpg).

2026-12-05 · DECIDED / IMPLEMENTED. In profile the shoulder seam runs across the middle of the shoulder from the neck opening through the lower trim. The patterned stole fronts start on that seam. The teal stand collar fits the back of the Robert neck, slopes down at the front and crosses into one diagonal facing. The underlap ends underneath. The cape and its woven hem share a continuous UV layout fitted in idle and one normal map. The dark collar occupies a separate strip in that atlas. The robe's torso, sleeves and skirt use the same scale of warp and weft. The loose sash ends use the woven scale of the belt. The sleeve-to-bodice join clears the visible patch of the Robert chest in the reported side view. Compared all 13 worn shapes and their textures. The four sampled joins at the cape stayed within 0.000002 model units over 79 Robert poses. [Concept and matched shoulder views](../assets/character_visuals/ashlander_ritual_robes/wise_shoulder_collar_and_cloth.jpg) · [Full fitting and fabric details](../assets/character_visuals/ashlander_ritual_robes/wise_robe_textile_fitting.jpg).

2026-12-05 · DECIDED / IMPLEMENTED. The original rear drawing shows one plain ochre cape back. Its upper edge is turned and stitched around the dark stand collar. The two patterned stole fronts terminate at the shoulder seams. This supersedes the earlier taper of their motif around the nape. The lower end of the teal chest facing stops under the front stole where the two meet. Its previous excess reached past the side of the bodice above the sash. In rear views at 145°, 160° and 180° this end is clear of the marked area in idle, T-pose, walking, running and seated samples. The cape seams stayed within 0.00001 model units in 79 Robert pose samples. [Additional costume angles](../assets/character_visuals/ashlander_ritual_travel_women_v1/wise_woman_neck_and_side.png) · [Concept and worn mesh before and after](../assets/character_visuals/ashlander_ritual_robes/wise_back_neck_and_side.jpg).

2026-12-05 · IMPLEMENTED. The dark teal overlap runs diagonally from the throat under the ochre stole. In the frontal Robert idle fitting the angle of its centreline across the upper chest measures 23° from vertical (previously 16°). Its UVs follow the length and width of the fold. Each woven ochre band continues past the former shoulder cut and narrows into the back neckline. The base colour and normal map of each forearm wrap follow the edges of its individual turns. The shoulder joins stayed coincident in 79 sampled poses. [Concept and same-camera comparisons](../assets/character_visuals/ashlander_ritual_robes/wise_shoulder_trim_and_weave.jpg).

2026-12-05 · DECIDED / IMPLEMENTED. The wise woman's ochre bands run fore-and-aft over the sides of the shoulders and descend beside the teal collar, as in the Ш concept. The teal bodice fills the wider opening. The inner edge of each band stays within 0.023 model units of the same lateral position at the shoulder crown and upper chest in idle. The lower fronts retain the single diagonal wrap underneath. The linen forearm wraps have separate left and right cuts, flatter laps with different inclinations, and partial creases where the fabric tucks near the wrist. Their weave and folds are present in both the worn textures and the packed Blender material. Verified coincident shoulder joins and the closure of both wrap meshes in 79 Robert pose samples. [Concept, previous and current shoulder and forearm details](../assets/character_visuals/ashlander_ritual_robes/wise_shoulders_and_wraps.jpg).

2026-12-05 · IMPLEMENTED. The wise woman's ochre mantle and the two stole fronts meet the lower edge of the teal collar at a shared skinned seam. One diagonal wrap edge crosses the chest, with the opposite end tucked at the throat. The unequal stole ends follow the bodice and have a folded underside. Their woven pattern is mapped directly onto the panels. The corresponding NIF and packed Blender scene were checked for matching triangles, UVs and vertex weights. On the female Robert rig the collar, shoulder hem and front-panel seam vertices stayed together in 79 sampled poses. A live OpenMW fitting of this revision is pending. [Concept and matched front, high and profile views](../assets/character_visuals/ashlander_ritual_robes/wise_mantle_refit.jpg).

2026-12-04 · IMPLEMENTED. The upper two oval clasps on the seer's shoulder now slope down toward the viewer's right in front view. The lowest follows the steeper opposing diagonal in the drawing. Each face sits on its own patch of folded cloth. In eight fitting poses and 32 run samples the clasp centres stayed within 0.036 model units of their cloth anchors. [Original drawing and matched model views](../assets/character_visuals/ashlander_ritual_robes/seer_clasp_angles.jpg).

2026-12-04 · IMPLEMENTED. The Mabrigash seer's bodice now continues over both shoulders into full sleeves beneath the asymmetrical cape. The previous cutaway exposed one upper arm from below. The diagonal facing follows the surface and skin weights of the bodice down to the sash, with its sides set into the cloth. The exported bodice has openings at the neckline, wrists and waist. Checked the profile, low view, raised arms and running pose on Robert. The Blender scene and worn NIF carry the same revised geometry. [Before and after, including the bodice with the cape hidden](../assets/character_visuals/ashlander_ritual_robes/seer_bodice_under_mantle.jpg).

2026-12-04 · IMPLEMENTED. The seer's plum shoulder wrap now opens below a dark crossed collar. Two folds gather at the wearer's left shoulder. Three oval brass clasps follow the overlap, with the lowest closer to the centre of the chest. The second flap falls over the outer arm. Geometry and skin weights were checked between the wearable NIF and packed Blender scene. The shared trim edge and attachment of all three clasps were checked on Robert in eight fitting poses and 32 samples of the forward run cycle. The revised neckline awaits a live OpenMW fitting. [Concept and the two versions in the same standing view](../assets/character_visuals/ashlander_ritual_robes/seer_clasp_concept.jpg).

2026-12-04 · IMPLEMENTED. Both robe sashes follow the skirt at their lower edge and the bodice at their upper edge. The knot and the roots of the loose ends follow the cloth at the waist. Previously, a uniform pelvis/spine blend across the band let the bodice cover its upper edge during normal running. On the female Robert rig, checked the exported band against the bodice, skirt and body at every band vertex and triangle centre in 32 phases of the shipped forward run and all eight fitting poses. The minimum clearance across the run samples was 0.53 model units for the wise woman and 0.56 for the seer. Also sampled walking, dress sprint and chair motion. [Waist before and after](../assets/character_visuals/ashlander_ritual_robes/robe_sashes_motion.jpg).

The Mabrigash bodice now follows the Ahemmusa contour at the sides of the bust. The asymmetric plum mantle crosses the upper chest and closes beside the neck with three disc fasteners. The neckline, shoulder cloth and trim were refitted on Robert with lowered and outstretched arms. Both editable scenes carry the revised geometry and skin weights. The latest OpenMW fitting remains pending. [Seer in standing and arms-out poses](../assets/character_visuals/ashlander_ritual_robes/seer_shoulder_fit.jpg).

2026-12-04 · DECIDED / IMPLEMENTED. On the wise woman's robe the two ochre front edges start at the sides of the neck, leaving the teal crossover visible as in the Ш concept. The upper bodice continues under the collar. The shoulder cloth and trim clear the underlying bodice in the marked T-pose region. In 576 vertical samples across the two shoulder patches the lowest clearance rose from −0.225 to +0.312 mesh units. The fitting also covered idle, a walking frame and a seated frame on the Robert rig. The new OpenMW fitting remains pending. [Concept, standing and raised arms before and after](../assets/character_visuals/ashlander_ritual_robes/wise_shoulder_edge.jpg).

2026-12-04 · IMPLEMENTED. The wise woman's bodice had a second outward curve below the bust near each underarm. Isolating the torso in idle exposed the bulge behind the wide sleeve. Both side panels now follow the lateral Ahemmusa contour and blend into the existing waistband and armholes. At the sampled rib level the right half-width measures 8.79 mesh units (formerly 10.27, Ahemmusa 8.71). Sleeve coordinates and skin weights were preserved. [Front view with and without the outer pieces](../assets/character_visuals/ashlander_ritual_robes/wise_bodice_side.jpg). Inspected on the rig in idle, a walking frame and a seated frame. A new OpenMW fitting is pending.

2026-12-04 · IMPLEMENTED. Both robe foundations now follow the worn cross sections of the plain Ahemmusa dress from the upper hips through the bust. The old foundation combined a loose road-tunic bodice with an expanded Ahemmusa skirt. The fit correction tapers out toward the shoulders and below the hips. The sash and the decoration follow the cloth, while the sleeves, collar opening and hem retain their cut. On both meshes, at one plane below the bust in idle, the excess over the dress at the front centre fell from 1.88 to 0.15 mesh units and at the back from 1.43 to 0.08. Front and back measurements refer to base cloth, excluding the sash and mantle. [Matched views and horizontal sections](../assets/character_visuals/ashlander_ritual_robes/robe_bodice_fit.jpg).

Verified on the Robert rig in individual standing, step and seated frames outside the engine. The OpenMW fittings below predate this change. A new fitting with compatible accessories is pending. Since 2026-12-04 both robes remove shirts, pants and skirts. The underlying outfits in the earlier fittings were possible under the previous equipment rule.

2026-12-03 · DECIDED / IMPLEMENTED. The Ш and П studies are wearable native
robes on the stock Robert female body. Both use the lower panel and leg weights
of the Ahemmusa dress, with a longer hem and a diagonal wrap fold. The fitted
road bodice supplies the sleeve block. The wise woman's robe has flared outer
sleeves, wrapped forearms and an ochre stole. The seer wears an asymmetric
plum mantle with three disc fasteners and two embroidered front panels.
Both robes leave the head and neck free of jewelry. TESTED in OpenMW on a
female Dunmer from the front and in three-quarter view. The revised robes were
also worn standing, walking and seated over a Zainab shirt, Erabenimsun
trousers and Grazelands shoes, then removed to check the underlayers.
[Necklines and hairline before and after](../assets/character_visuals/ashlander_ritual_robes/plain_necklines_openmw.jpg)
· [Concepts and first fitting with jewelry](../assets/character_visuals/ashlander_ritual_robes/concept_openmw.jpg)
· [Wise woman fitting](../assets/character_visuals/ashlander_ritual_robes/wise_woman.blend)
· [Seer fitting](../assets/character_visuals/ashlander_ritual_robes/mabrigash_seer.blend).

**Concept comparison · 2026-12-03.** Reviewed the current robes in OpenMW
from the front, back and side, including barefoot standing views to match the
studies. The wise woman's unequal ochre stole ends and the seer's diagonal
mantle and twin embroidered panels are recognizable. Both skirts hang straighter
than the studies. In the front view the bodice wrap runs in the opposite
direction, and the skirt overlap is hard to follow from waist to hem.
Outstanding edge and trim differences are listed in
[fitting issues](../KNOWN_ISSUES.md#ashlander-female-role-and-road-clothes--2026-11-17).
[Wise woman, matched details](../assets/character_visuals/ashlander_ritual_robes/wise_edges_openmw.jpg)
· [Mabrigash seer, matched details](../assets/character_visuals/ashlander_ritual_robes/seer_edges_openmw.jpg).

`req_ash_wise_robe` and `req_mab_seer_robe` use the Robe slot and the
ordinary common robe male appearance and base item values. Each robe has a folded ground model with its own mantle and trim.
Both have RU and EN names and are available through `lua rqclothes`.
The items carry no enchantment. NPC distribution remains open.

TESTED on a female Dunmer in OpenMW 0.51. Worn samples cover the front, back,
profile, forward step, chair, sprint and one aimed casting gesture. The fits
include a Zainab shirt with Erabenimsun trousers and Grazelands shoes, and an
Urshilaku tunic with the Zainab skirt, coastal boots and a cloth glove. The
underlayers reappeared on removal. Compared the fabric relief in matched views
with object normal maps enabled and disabled. Both packed Blender scenes were
reopened and all three addons passed the worn-record and material checks.
[Mixed outfits and removal](../assets/character_visuals/ashlander_ritual_robes/mixed_openmw.jpg)
· [Fabric and trim in OpenMW](../assets/character_visuals/ashlander_ritual_robes/normal_maps_openmw.jpg).

On low cushions the cross-legged pose pulls the hem between the shoes. These
two robes share the Ahemmusa side-sitting selection on supported female rigs
and cushion heights. The height-15 seated pose was sampled in OpenMW and the
equipment selection was checked in the chair-controller test. Full entry and
rise in these robes remain UNTESTED.
[Casting, sprint and both cushion poses](../assets/character_visuals/ashlander_ritual_robes/motion_openmw.jpg).

### Grazelands road trousers

2026-12-03 · IMPLEMENTED. The first garment from the
[Grazelands road study](../assets/character_visuals/ashlander_ritual_travel_women_v1/travel_grazelands.png)
is a pair of olive-grey wool trousers for stock female Robert. The legs gather
above narrow ankle bindings. A pieced waist casing sits under the camp shirts,
and a small darn covers the right knee. The wool, casing and darn each have
their own diffuse and tangent-space normal map. The model uses the project's
Erabenimsun/NioLiv trouser fitting for the upper cut.

`req_graz_road_trousers` uses ordinary Pants and the female Groin BODY.
`lua rqclothes` grants it after character creation. All three addons include
the item. The equipped mesh, Russian and English names, normal-map mip chains
and eleven wardrobe IDs passed asset checks. The editable GLB preserves the
NIF geometry, bone weights and six material images.
[Model views](../assets/character_visuals/grazelands_road/road_trousers.jpg) ·
[Editable model](../assets/character_visuals/grazelands_road/road_trousers.glb).

Sampled idle, walking and chair keyframes with all five camp tops on Robert
in an offline renderer. The low waist clears the pale Zainab shirt in the
sampled step. In the chair pose, the trouser thighs show through portions of
the long Mabrigash panels. The later road-outfit fitting below covers the road shoes,
native lighting and clothing removal.
[Fifteen pose and top combinations](../assets/character_visuals/grazelands_road/mixed_poses.jpg).

### Grazelands road tunic

2026-12-03 · IMPLEMENTED. The second garment from the Grazelands road study
is a flax-coloured wrap tunic on stock female Robert. It has long gathered
sleeves, narrow cuffs, a folded front edge, an ochre sash tied at the hip
and a stepped woven border. The waist and wrap are fitted over the road
trousers. The sleeve follows the upper arm and forearm into the wrist.
The four cloth materials each have their own tangent-space normal map.

`req_graz_road_tunic` is an ordinary Shirt with a female Chest BODY and a
separate Groin BODY on worn part Skirt. The two camp skirts replace the
wrap and border while the shirt and sash stay visible. The fitting command
`lua rqclothes` includes the trousers and tunic in all three addons.
The [editable GLB](../assets/character_visuals/grazelands_road/road_tunic.glb)
contains the skinned mesh and packed material maps.

Viewed on Robert with both pairs of trousers, each camp skirt and bare legs
in samples of idle, walking and chair animations. The fitting renderer applied
the native part-selection rule for the camp skirts. The later road-outfit fitting below covers native equipment order,
removal and lighting. Full motion cycles remain UNTESTED.
[Front, back and stride](../assets/character_visuals/grazelands_road/road_tunic.jpg) ·
[Mixed outfits](../assets/character_visuals/grazelands_road/tunic_poses.jpg).

### Grazelands road shoes

2026-12-05 · IMPLEMENTED / TESTED offline. The toe and quarter UVs follow the cut of the leather. The shortened heel counter sits outside the quarters and tapers into the welt. The quarters, toe and ankle follow the upper through flexion. The rim and welt use distance along the edge to space the grain and stitches. Four diffuse/normal pairs, both Blender fittings, the GLB and inventory icon match this revision.

The upper, quarters, toe cap and counter on both shoes had zero triangle intersections with each other or the Robert foot and ankle in 43 sampled poses, including stride, sitting and 32 running samples. Five mixed-fitting poses covered both road trousers, the Erabenimsun trousers and the Zainab skirt. The native NIF reader accepted the mesh. UNTESTED in live OpenMW after this revision. [Side and heel comparison](../assets/character_visuals/grazelands_road/road_shoes_leather_details.jpg).

2026-12-03 · IMPLEMENTED. The third wearable piece from the Д1 travel study
is a pair of low brown leather shoes for stock female Robert. Three crossed
laces run between the quarters above a separate toe cap. The rolled collar
meets the lower trouser bindings, and a stitched welt runs above the dark sole.
The upper, trim, sole, welt and braided laces have five paired diffuse and
normal maps. The editable GLB includes both shoes, the rig and all ten images.

`req_graz_road_shoes` uses native Shoes with separate right and left Foot
BODY references in the base, RU and EN addons. The fitting command
`lua rqclothes` includes the pair. The worn NIF passed OpenMW's native reader.
An offline fitting covered the road trousers in idle and a seated pose,
the cropped Erabenimsun trousers in stride and the bare ankles from behind.

[Worn fitting](../assets/character_visuals/grazelands_road/road_shoes_fitting.jpg) ·
[Blender fitting with the tunic, trousers and shoes on Robert](../assets/character_visuals/grazelands_road/grazelands_road_fitting.blend) ·
[Editable shoes](../assets/character_visuals/grazelands_road/road_shoes.glb).

2026-12-03 · IMPLEMENTED / TESTED in OpenMW 0.51. The fitting reference for
the recut was the flat boot in Moranar’s Robert adaptation of NioLiv’s female
clothing pack (`NL_boots_l_f.nif`). Its foot panel measures 7.33 units across.
In that revision the Grazelands welt measured 8.76 across and 20.66 long, previously
10.05 across at the same length. The forefoot follows the outward sweep of
the Robert foot, the welt projects less at the sides and the collar sits
closer around the ankle. The worn mesh, GLB, fitting scene and icon share
the revised shape.

Compared the two cuts on a female Dunmer in standing and walking poses.
Checked the new shoes with the road trousers in a chair pose, the Erabenimsun
trousers in stride, the Zainab skirt, and the bare ankle. Both equip orders
with the road trousers retained the shoes and cuffs. Removing the shoes
restored both bare feet. These are sampled poses.
[Matched OpenMW views and equipment checks](../assets/character_visuals/grazelands_road/road_shoes_refit_openmw.jpg).

### Ashlands and coastal road clothes

2026-12-03 · IMPLEMENTED on stock female Robert. The Ashlands outfit has four items and the coastal outfit has three. The Ashlands outfit combines a storm coat, gathered trousers,
gaitered leather boots and a headwrap with a matching neck scarf.
The coastal outfit combines trousers, ankle boots and a wrap shirt with a slate-blue
mantle, folded hood and toggle. Each shirt carries its own pouch, belt
and replaceable skirt panels. The existing Grazelands fitting supplied the
trouser and sleeve blocks. The new outerwear, headgear and shoes were fitted to
Robert. The fittings include inventory icons and packed diffuse and normal maps.

| Outfit | Editable scene | Concept comparison | Native shirt, trousers and boots |
| --- | --- | --- | --- |
| Д2 · Ashlands | [Blender](../assets/character_visuals/ashlands_road/ashlands_road_fitting.blend) | [Front and back](../assets/character_visuals/ashlands_road/comparison.jpg) | [OpenMW samples](../assets/character_visuals/ashlands_road/openmw_fitting.jpg) |
| Д3 · Coast | [Blender](../assets/character_visuals/coastal_road/coastal_road_fitting.blend) | [Front and back](../assets/character_visuals/coastal_road/comparison.jpg) | [OpenMW samples](../assets/character_visuals/coastal_road/openmw_fitting.jpg) |

TESTED. Both packed fitting scenes reopened in Blender 4.5.16 with their Robert
figure, armature and worn clothing visible. OpenMW 0.51 samples
covered the shirts, pants and boots standing, in stride and in the chair pose,
shirt and skirt equip order, upper-layer removal and camp clothing combinations.
The Zainab skirt replaced the long shirt panels. The panels returned after
removal. The trousers can show through the front panels during hip flexion.

The Ashlands headwrap belongs to the [Headwear clothing category](ITEMS.md#cloth-headwear)
and uses the native Helmet slot and the Hair BODY
part. The actor's neck remains visible. The coastal mantle belongs to the
shirt. All seven Ashlands and coastal
items are available from `lua rqclothes` in the base, RU and EN addons. The
items use stock ground-display models.

### Road outfits on Robert after the concept review

2026-12-03 · DECIDED / IMPLEMENTED. The three travellers wear their cloth
sashes without bags. The olive Grazelands mantle and the blue coastal mantle
are part of their shirts. Each covers the shirt and upper sleeves and carries
a folded hood. The coastal shirt keeps the horn toggle. Both hoods and the
woven hems move with their supporting cloth. The Ashlands coat keeps its
sewn repairs, sleeve ties and separate headwrap. The ten road items are
available from `lua rqclothes` in the base, RU and EN addons.

In the 2026-12-03 standing reference pose, the median distance from the woven hem to the
outer shirt surface fell from 4.09 to 0.79 model units for Grazelands and
from 4.47 to 0.80 for Coast. The coastal mantle keeps a longer panel down the
centre of the back. A triangle intersection check of both mantle panels and
their woven borders against the linen, facings, wrap and sash found zero
crossings in the standing pose, twelve walk samples and the chair pose.

The Ashlands trouser cuffs follow the full circumference of each calf. The
three pairs of footwear use a closer ankle opening. The high Ashlands boots
have room for their trouser bindings. That revision retained the original toe
boxes and sole outlines. The height of the boot and the cut of the trousers
determine how much of a bare shin shows.

TESTED in OpenMW 0.51 on a female Dunmer using Robert 0.3. Checks covered
bare ankles, the matching trousers, mixed outfits, shirt removal, standing
and sampled walking and chair poses. The shoe review has eight angles per
pair, including overhead, both profiles and the underside.
[Shirt and mantle fitting](../assets/character_visuals/road_outfits/road_layers_contact_openmw.jpg) ·
[Cuffs and ankle openings before and after](../assets/character_visuals/road_outfits/road_ankles_cuffs_openmw.jpg) ·
[Footwear from eight angles](../assets/character_visuals/road_outfits/road_footwear_all_angles.jpg).

The Grazelands shoes show the closure over the instep. All three profiles
retained room over the toes. In those underside views the footprint was broad
through the middle, especially on the Ashlands and Coast boots. For comparison,
the fifteenth-century London ankle boot measures 80 mm across the tread,
28 mm at the waist of the sole and 45 mm at the heel seat. The low leather
reconstruction photographed by Cadw also shows a distinct junction between
the rear quarters and the vamp and a thinner sole edge than the game shoes.
[London Museum, boot 90.302/1](https://www.londonmuseum.org.uk/collections/v/object-32766/boot/) ·
[Cadw, photograph of a reconstructed turnshoe, p. 2](https://cadw.gov.wales/sites/default/files/2019-05/Shoesandbags.pdf#page=2).

#### Grazelands mantle and lowered hood, 2026-12-04

IMPLEMENTED. The olive mantle has one continuous patterned hem across the
chest. The hood lining, rounded rim, outer fold and mantle share vertices
and skin weights along their seams. The front fold follows the chest and the
rear shoulder has a rounded silhouette. The upper sleeves follow the cloth
locally where the two meet.

TESTED on female Robert in OpenMW 0.51. The comparison covers four standing
angles, four phases each of walking, running and sneaking with Erabenimsun
trousers, a seated pose with the Zainab skirt, and shirt removal. The doubled
front border and patches breaking through the dark hood lining disappeared
in these views. A separate mesh check across 38 poses found no
self-intersections in the shoulder garment and no crossings of the hood,
lining or rim with the shirt. The lower mantle and hem still intersect the
shirt in four of twelve running samples and five of twelve sneaking samples.
[OpenMW comparison before and after](../assets/character_visuals/grazelands_road/hood_seams_openmw.jpg).

#### Road mantles and hood openings, 2026-12-05

IMPLEMENTED on the two existing road shirts. The Grazelands D1 mantle has a continuous hem rising at the front centre, short shoulder wings and a shallow arc across the back. The coastal D3 leaves cross below the horn toggle. The first coastal cut had a broad back panel reaching below the sash. The later short fitting is described below. Each hood turns inwards into a lined pocket, rolls over the rim and falls to a pointed crown. The fabric, lining and stepped hems have matching diffuse and normal maps. The inventory icons and editable fitting assets use the revised shapes.

TESTED offline on female Robert. Neither hood, mantle nor patterned hem intersected its shirt in the standing and seated samples or the twelve phases each of walking, running and sneaking. Separate mixed fittings covered Erabenimsun trousers standing and in stride and the Zainab skirt seated. The NIF test checks the depth of both hood openings and the closed material seams of the olive mantle. The OpenMW NIF reader accepted both models. UNTESTED on a live actor after this refit, including the cloth relief in daylight and removal of the shirt.

[Grazelands D1, concept and native mesh](../assets/character_visuals/grazelands_road/mantle_hood_refit.jpg) · [Coast D3, concept and native mesh](../assets/character_visuals/coastal_road/mantle_hood_refit.jpg) · [Mixed outfits in motion on Robert](../assets/character_visuals/road_mantles_motion.jpg).

#### Grazelands front join and fitted mantle, 2026-12-05

IMPLEMENTED on the D1 travel tunic. The mantle follows the shoulders and upper sleeves of the earlier fitting. Its hem measures 34.6 model units across in the standing pose, down from 42.9. The two folded edges meet below the throat and a short vertical join leads to the raised centre of the patterned hem. Small securing stitches have matching colour and normal detail. The lowered hood has a lined recess, a rolled edge and softer folds narrowing at the front fastening.

TESTED offline on the female Robert skeleton. The hood, lining, rim, mantle and hem cleared the shirt in 38 sampled poses. The mantle also cleared the Erabenimsun trousers standing and in stride and the Zainab skirt seated. The native NIF reader, sewn-edge and hood-depth checks passed. UNTESTED on a live actor after this edit. [Concept, previous fit, corrected fit and fastening detail](../assets/character_visuals/grazelands_road/fitted_mantle_front_join.jpg).

#### Grazelands sleeve fit with outstretched arms, 2026-12-05

IMPLEMENTED. In frame 2 of the fitting scene the linen beneath both upper arms sagged into angular flaps. An earlier sleeve-to-mantle adjustment had altered both the sleeve rest shape and its shoulder weights. Restored the sleeve cut and arm binding locally and adjusted the mantle where it lies over the sleeve. The regression check compares each upper sleeve’s lower edge with the adjacent forearm in the native T-pose.

TESTED offline on Robert. The hood, mantle and woven hem cleared the shirt in all eight keyed fitting poses and the 38 sampled movement and standing/seated poses. Mixed-outfit checks covered Erabenimsun trousers standing and in stride and the Zainab skirt seated. All four saved Blender assets were read back, and the game mesh passed OpenMW’s NIF reader. UNTESTED on a live actor after this edit. [Both sleeves before and after, with and without the mantle](../assets/character_visuals/grazelands_road/tunic_sleeves_t_pose.jpg).

#### Short coastal wrap mantle, 2026-12-05

DECIDED / IMPLEMENTED. The coastal wrap shirt uses the fitted Grazelands mantle as the reference for shoulder width and back length. The blue front leaves overlap under the horn toggle. The rear patterned hem sits above the sash. In the standing fitting the coastal hem spans 34.4 units, compared with 34.6 on the Grazelands tunic. The bottom of the centre back is at 97.8 and 97.7 respectively, up from 77.7 on the former coastal model. The editable fitting scene and inventory icon use the revised cut.

TESTED offline on Robert. The hood, mantle, woven hem and front binding cleared the shirt in 38 standing/seated and locomotion samples and all eight keyed Blender fitting poses. Mixed fittings covered Erabenimsun trousers standing and in stride and the Zainab skirt seated. OpenMW’s NIF reader and the rear-length and hood-pocket checks passed. The lower cloth briefly crosses an adjacent fold in 4 of the 46 samples. The standing game sample and the fitting T-pose are clear. UNTESTED on a live actor after this edit. [Coastal mantle before and after next to the Grazelands length reference](../assets/character_visuals/coastal_road/short_mantle_fit.jpg).

#### Coastal wrap shirt weave, 2026-12-05

IMPLEMENTED. The brown shirt uses its lower wrap panel as the reference for weave scale. The bodice and both sections of each sleeve use the existing tunic colour and normal maps, with the lengthwise grain running down the sleeve. The sleeve circumference spans one texture repeat at the inner seam.

TESTED offline. The median lengthwise UV rate on the forearms and central torso is now 0.031 repeats per model unit, matching the wrap panel. The on-disk Blender UVs match the game mesh at every corner of the bodice and sleeves. OpenMW’s NIF reader accepted the model. UNTESTED on a live actor under game lighting. [Before and after with detail views](../assets/character_visuals/coastal_road/shirt_weave_fit.jpg).

#### Grazelands tunic and Ashlands coat weave, 2026-12-05

IMPLEMENTED. The torso and both sleeves of each garment use the weave scale of its own lower wrap panel. The sleeve circumference spans one repeat at its inner seam. Colour and surface relief follow the same revised UVs.

TESTED offline on Robert. The central bodice, upper sleeves and forearms now share the lower panel’s median lengthwise UV rate, 0.0331 repeats per model unit for the Grazelands tunic and 0.0297 for the Ashlands coat. Previously the central bodice of each used 0.008. The two NIFs differ from their prior versions only in the upper garment UV array. All 93,210 upper-garment UV corners were checked in each of the five Blender files. The Grazelands GLB carries the same UVs. UNTESTED on a live OpenMW actor under outdoor lighting. [Grazelands tunic comparison](../assets/character_visuals/grazelands_road/body_weave_fit.jpg) · [Ashlands coat comparison](../assets/character_visuals/ashlands_road/body_weave_fit.jpg).

#### Rear drape and woven edges of both road mantles, 2026-12-05

IMPLEMENTED. The grazing-land and coastal shirts have a shallower, continuous rear hem between the upper arms. The lower rear courses bridge the shoulder blades. The stepped pattern follows distance along the worn hem. In the standing sample the 90th-to-10th percentile ratio for the physical width of a UV repeat decreased from 2.90 (Grazelands) and 2.36 (Coast) to 1.00 on both. The rear cloth UVs follow the revised cut. The olive front and back centre seam and the coastal overlap retain their placement.

TESTED offline on Robert. On each shirt the mantle and trim cleared the underlying shirt in 46 samples, including the eight fitting poses. Both cleared Erabenimsun trousers standing and in stride and the Zainab skirt seated. The diffuse and normal maps of the hoods, linings, cloth and borders were readable with full mip chains. OpenMW’s NIF reader accepted both shirts. At this stage there was self-contact at the front/arm opening of the olive mantle and in four coastal fitting or seated samples. The subsequent profile revision below addresses the olive mantle. UNTESTED on a live actor under outdoor lighting after the revision. [Rear silhouettes and stepped hems before and after](../assets/character_visuals/road_mantles_rear_hem.jpg).

#### Grazelands mantle in profile, 2026-12-05

IMPLEMENTED. Frame 1 of the road tunic fitting showed the stepped edge folding over itself in front of the upper arm and projecting behind it. The mantle and hem now share a continuous side profile. The lower rear edge falls closer to the back. The revised shoulder weights let the bottom courses follow the arm through the transition to the chest. The woven pattern follows distance along the new hem. The hood and front join retain their construction.

TESTED offline on Robert. The exported NIF showed zero triangle intersections between the mantle/trim and the underlying garment, and zero self-intersections within the mantle and trim together, across all 38 locomotion and standing/seated samples and all eight keyed poses from the Grazelands fitting scene. Mixed fits covered Erabenimsun trousers standing and in stride and the Zainab skirt seated. All four saved Blender assets were read back with the new positions, UVs and weights. The NIF reader, sewn-seam, hood-depth and upper-sleeve checks passed. UNTESTED on a live actor after this edit. [Both side profiles before and after on frame 1, plus the raised-arm pose](../assets/character_visuals/grazelands_road/mantle_side_fit.jpg).

#### Grazelands front hem and cloth grain, 2026-12-05

IMPLEMENTED. The front hem of the olive road mantle follows the chest onto both sleeves with a shallow continuous slope in fitting frame 1. The cloth and stepped ribbon share the revised cut and shoulder weights. Separate UV layouts fit the wool to the dressed surface and space the ornament by distance along the ribbon. The olive cloth and ochre ornament have corresponding tangent-space normal maps.

TESTED offline on the exported Robert model. The two local rises along the front hem dropped from 2.01 and 1.98 model units to 0.00 and 0.02 in frame 1. Median directional texel stretch on the lower cloth dropped from 7.37 to 1.04 and on the ribbon from 12.36 to 1.32 (equal spacing is 1). The cloth and ribbon passed all 46 sampled poses without self-intersections or triangle crossings into the underlying shirt. The mixed standing, walking and seated fittings passed. All four saved Blender assets were read back with the revised geometry, weights, UVs and packed maps. Live OpenMW lighting and movement remain UNTESTED. [Front view and both sleeve close-ups, before and after](../assets/character_visuals/grazelands_road/mantle_front_weave.jpg).

#### Coastal and Ashlands boot leather, 2026-12-05

IMPLEMENTED. The two road boots use leather grain scaled to the physical size of the upper, stitched vamp, heel counter and rear seam. The curved stitch follows the edge of each reinforcement. The flexible lower part of the back seam is embossed into the hide. Both coastal straps follow the shaft and have a continuous stitched edge. The Ashlands wraps use a dedicated woven surface and a narrower return at the opening. The top sits about 2.7 model units lower to fit the Ashlands road trousers. The worn meshes, packed outfit and individual boot scenes, DDS companions and inventory icons carry this revision. [Both pairs before and after](../assets/character_visuals/road_outfits/road_boots_leather_details.jpg).

TESTED offline on Robert. The upper, toe, counter and rear seam on each boot remained clear of one another in all 43 samples, including idle, stride, sitting and 32 running phases. Both coastal straps cleared those panels. Five mixed-fitting poses covered all three road trousers, cropped Erabenimsun trousers and the Zainab skirt. The coastal pair cleared all five outfits. The Ashlands pair cleared its own, the coastal and the cropped Erabenimsun trousers. The remaining Ashlands contacts are listed in [Known Issues](../KNOWN_ISSUES.md#road-boot-mixed-fittings). Both worn NIFs passed the OpenMW reader. The live daylight and removal checks remain UNTESTED for this revision.

#### Ashlands boot wraps over the bare calf and traveller trousers

2026-12-05 · DECIDED / IMPLEMENTED. The Ashlands boot keeps its broad outer wraps. A continuous linen fold runs from the outer collar seam inward to the calf and turns down inside the opening. The traveller trouser hem slips under that return. The revised surface uses the wrap's weave and normal map, with the UV scale set by the cloth length. [Same outer width before and after, bare and with trousers](../assets/character_visuals/ashlands_road/ash_wrap_return.jpg).

TESTED offline on Robert in 43 poses. The exterior surfaces match the original wide boot vertex for vertex, including their weights. The outer seam of the fold stays coincident with the collar throughout. Only the turned-down innermost strip overlaps the matching trouser leg. Both boots clear their own legs. Opposite-leg contacts and mixed garments are tracked in [Known Issues](../KNOWN_ISSUES.md#road-boot-mixed-fittings). Both packed Blender scenes were read back and the worn NIF passed the OpenMW reader. The live fitting remains UNTESTED.

#### Side clearance at the ankle, 2026-12-05

IMPLEMENTED on the three female Robert road pairs. The leather below the Grazelands shoe opening follows the ankle more closely. The coastal and Ashlands boot uppers taper around the ankle bones with extra room for their construction. The sewn overlays follow the revised uppers. The six packed fitting scenes, the Grazelands GLB and the three inventory icons include this fit. [Front and three-quarter views on Robert](../assets/character_visuals/road_outfits/road_ankle_fit.jpg).

| Right upper in the bind pose | Section height | Inside gap, before → after | Outside gap, before → after |
|---|---:|---:|---:|
| Grazelands shoes | 7.5 | 0.86 → 0.35 | 0.94 → 0.37 |
| Coastal boots | 8.5 | 0.85 → 0.45 | 0.95 → 0.46 |
| Ashlands boots | 8.5 | 0.91 → 0.51 | 0.98 → 0.50 |

Gaps are lateral silhouette measurements against the bare foot and ankle in model units. TESTED offline in 43 poses, including 32 run samples, on both feet. The Grazelands and coastal pairs cleared the body in all sampled poses and all five mixed garments in the five fitting poses. The Ashlands pair cleared its own trousers. Its existing opposite-foot contact and mixed-garment contacts are tracked in [Known Issues](../KNOWN_ISSUES.md#road-boot-mixed-fittings). All three NIFs passed the OpenMW reader. The revised fit remains UNTESTED in live OpenMW.

#### Road footwear refit, 2026-12-04

IMPLEMENTED. The low Grazelands shoes and coastal boots now follow the Robert instep. At bind height 6.5 the right shoe's forward gap dropped from 2.04 to 0.73 model units for Grazelands and from 2.22 to 0.72 for Coast. The low shoe needed extra room at the bottom of the heel cup. The coastal heel and turned cuff fit closer beneath the trouser bindings. Both pairs retain their closures and have grain and flex creases in their leather diffuse and normal maps. The NIFs, icons, packed fitting scenes and Grazelands shoe GLB carry the revised assets.

TESTED offline on Robert. Both upper meshes cleared both feet and ankles in the eight fitting poses, idle, a seated sample and 32 phases of running. Checks with Grazelands and coastal trousers and the Zainab skirt found no garment intersections in five sampled poses including idle, walking and sitting. Both meshes passed OpenMW's native NIF reader. The revised leather still needs a daylight fitting in the engine. [Matched side and three-quarter views](../assets/character_visuals/road_outfits/road_shoe_fit_leather.jpg).

IMPLEMENTED. The tall Ashlands boots follow the Robert heel and instep more closely. At bind height 7.5, the right boot's fore-aft gap to the foot fell from 2.18 to 1.05 model units over the instep and from 1.51 to 0.98 behind the heel. The toe box has local ease over the big toe. The vamp, counter and back seam follow the ankle and foot weights. The upper and stitched overlays have leather grain, flex creases and matching normal maps. The pale upper wraps use the existing cloth. The adjusted region of both boot uppers cleared the foot and ankle meshes in eight fitting poses, a seated sample, idle and 32 run phases outside the engine. A fresh in-engine material and mixed-outfit fitting is pending. [Previous and revised boot with the body contour](../assets/character_visuals/road_outfits/ashlands_boot_fit_leather.jpg).

IMPLEMENTED. All three female road pairs use a narrower heel seat, a waist under
the arch, a lower toe box and a gently rising toe. The vamp follows the sweep
of the Robert foot. A stitched heel counter defines the back of each shoe.
The Ashlands and Coast boots also have a separate vamp, a back seam and a
turned cuff. The Ashlands cloth has a backing under the crossed wraps.
The Grazelands laces and rolled collar remain visible.

| Bind-space sole width at Y=4 | Previous | Current | Current width at the ball, Y=11.5 |
|---|---:|---:|---:|
| Grazelands | 7.80 | 5.55 | 7.49 |
| Ashlands | 8.53 | 5.75 | 7.47 |
| Coast | 8.53 | 5.75 | 7.47 |

TESTED on female Robert in OpenMW. Matched front, rear three-quarter, profile,
overhead and underside views cover all three pairs. Fittings include bare
shins, each pair's own trousers, the cropped Erabenimsun trousers in walking
and seated poses, and removal back to bare feet. An offline intersection check
found no crossings between either shoe upper below the rim and the ankle/knee
body meshes in 14 sampled poses. Updated all three packed fitting scenes and
inventory icons and the Grazelands shoe GLB.
[Before and after in OpenMW](../assets/character_visuals/road_outfits/road_footwear_refit_openmw.jpg)
· [Concepts and mixed fittings](../assets/character_visuals/road_outfits/road_footwear_refit_fitting.jpg).

#### Earlier road outfit fittings

The following plates document earlier revisions, including the removed bags.
The same front and rear angles were captured with normal maps enabled and
disabled. The folded hoods were also inspected with light from behind.
[First integrated fitting, front and back](../assets/character_visuals/road_outfits/attached_mantles_openmw.jpg) ·
[Hood folds and material checks](../assets/character_visuals/road_outfits/attached_hood_materials_openmw.jpg).

2026-12-03 · IMPLEMENTED / TESTED. The side hems of the Grazelands and
coastal mantles now follow the outer sleeves, with a little ease for arm swing.
Edge-to-edge width in the same standing fitting pose went from 46.66 to 39.71
model units for Grazelands and from 46.76 to 40.71 for Coast. The turned edge
and hood use the revised shoulder surface. Skin weights follow the upper arms
across the female forward walk. Vertex normals were fitted on the draped cloth
to keep the shading continuous across the arm and chest weights.
[Shoulder silhouettes, concept and matched OpenMW views](../assets/character_visuals/road_outfits/shoulder_drape_openmw.jpg).

OpenMW 0.51 checks covered front, back, both sides, the chair pose, mixed sets,
and twelve sampled phases of the forward walk per shirt. Mesh intersection
checks on the female walk, idle and chair poses found no contact between the
lateral woven hems and sleeves in those samples. The mantle and shirt meshes
still meet near the neckline. Running remains UNTESTED on this revision.
[Both shoulders during the step](../assets/character_visuals/road_outfits/shoulder_stride_openmw.jpg).

2026-12-03 · IMPLEMENTED / TESTED. Seen from behind, the two broad folds
on the original mantles read as collars. Both hoods now have a face opening
with a rounded edge, a recessed woven lining and a centre seam down the crown.
The short olive hood sits above the mantle border and covers the upper part of
the satchel strap. The blue hood falls lower between the shoulder blades.
The shoulder hems retain their fitted shape. The comparison shows the concept,
the original and revised rear views, the profile and the opening from above
on the same female Robert model in OpenMW 0.51. At the same light and camera
angle the opening and folds remained visible with object normal maps disabled.
Enabling the maps brought out the weave on the lining and rolled edge.
[Folded hoods on both shirts](../assets/character_visuals/road_outfits/folded_hoods_openmw.jpg).

2026-12-03 · TESTED in OpenMW 0.51. The accessory review compared the
three original front/rear studies with the current worn meshes on female
Robert. Eight views per outfit covered the front, back, waist from three
angles, neckline, a walking frame and a chair pose.
[Accessory details in the studies and in game](../assets/character_visuals/road_outfits/accessories_concept_openmw.jpg).

| Outfit | Matches the study in the initial accessory review | Differences recorded before the strap and headwrap revision |
| --- | --- | --- |
| Grazelands | The strap crosses from the left shoulder to the satchel on the right hip and passes under the hood at the back. | The study also shows a small drawstring pouch at the left sash knot. The worn shirt lacks it. The satchel sits farther out, with a more prominent rectangular buckle and a less distinct stepped border. The strap turns nearly edge-on near the hip in the front view. |
| Ashlands | A buttoned pouch hangs on the right, and the goggles rest below the rust-coloured neck wrap. | The coat panel cuts across the lower pouch. The lenses look darker and rounder than the small amber ovals in the study, and the bright rims draw more attention. |
| Coast | The pouch sits on the right, opposite the red sash ends. The short horizontal toggle at the neck reads clearly. | The study has a broader dark pouch with a short fastening tab. The worn pouch has the same body, flap and round stud geometry as the Ashlands one. The tunic panel cuts across its lower corner. |

2026-12-03 · IMPLEMENTED / TESTED. The Grazelands shoulder strap has two
edges that keep their separation down to the satchel buckles. In the front
projection of the standing fitting, its narrowest width between heights
79 and 90 increased from 0.29 to 1.96 model units. Its rear run comes around
the right hip beneath the arm. The Ashlands and Coast pouches now hang from
paired leather loops fitted around their respective sashes. The Ashlands pouch
retains its button. The wider coastal pouch has a short fastening tab.
[Bag straps before and after in OpenMW](../assets/character_visuals/road_outfits/bag_straps_openmw.jpg).

DECIDED / IMPLEMENTED. The Ashlands road headwrap is cloth throughout.
Its turned brow edges, crossed bands at the nape and overlapping neck folds
have a woven normal map. The original drawing includes goggles. The revised
item omits the lenses, rims, bridge and neck strap. The item ID stayed the same through the later move to the Helmet slot. On the fitted female Dunmer, the ears
belong to the hair mesh. The wrap covers them and removing it restores the
hair and ears. Checked front, profile and rear, removal, and the headwrap
with an Erabenimsun shirt in OpenMW 0.51.
[Headwrap study and native fitting](../assets/character_visuals/road_outfits/ash_headwrap_openmw.jpg).

2026-12-03 · FIXED / TESTED. In three-quarter and profile views the upper
edge of the neck wrap cut across the cheek. The rolled edge now sits below
the jaw and rises towards the nape, where a cloth panel joins the crown to
the wrap. All six surfaces use the Hair BODY part, leaving Robert's neck
visible beneath the chin. OpenMW 0.51 checks on female Dunmer head 01 covered
both cheeks with bare shoulders, the profile, the back, a walking frame, a
chair pose, the road coat, the Erabenimsun shirt and removal. Mesh intersection
checks found no contact between any of the six cloth surfaces and the ten
stock female Dunmer heads in the standing pose, twelve walking
phases and the chair pose. [Matched views of the jaw before and after](../assets/character_visuals/road_outfits/ash_headwrap_jaw_openmw.jpg).

| Outfit | Details retained from the concept review | Earlier full-outfit fitting |
| --- | --- | --- |
| Grazelands | Short olive mantle, folded hood, stitched satchel with strap and keepers, wrist ties, woven sash end and softer linen. The cuffs gather above the refitted lace-up shoes. | [Front, rear and details](../assets/character_visuals/grazelands_road/concept_refit_openmw.jpg) |
| Ashlands | Closer coat sleeves, wrist ties, stitched repairs on both lower panels, crossed cloth layers at the nape, less saturated sash and narrower boots with creases over the instep. | [Front, rear and details](../assets/character_visuals/ashlands_road/concept_refit_openmw.jpg) |
| Coast | Closer sleeves, folded sash, a wider woven edge on the mantle, a deeper hood fold between the shoulder blades and a horn toggle secured by loops and sewn tabs. The short boots have a narrower forefoot. | [Front, rear and details](../assets/character_visuals/coastal_road/concept_refit_openmw.jpg) |

The shirt meshes gather where the sash holds the waist and above the wrist
bindings. Each trouser leg has sloping compression folds above its own cuff
height. Main drape, turned edges and overlaps are built into the mesh. The
cloth and trim use tangent-space normal maps for weave, stitching and shallow
relief. The ten worn road meshes reference 49 distinct diffuse/normal pairs.
Checked dimensions, full mip chains and decoded normals. Compared the same
close and full-figure views with automatic object normal maps enabled and
disabled. All three complete Blender scenes reopened with packed images.
[Material comparisons](../assets/character_visuals/road_outfits/normal_maps_openmw.jpg).

Native checks included worn front and rear views, a walking frame, side and
rear chair views, removal of the original separate accessories, both shirt/skirt equip
orders with both the Zainab and Urshilaku skirts, and restoration of the long
panels after removal. Each pair of road trousers was worn with the five camp
tops and all three road tops. Each road top was also worn with Erabenimsun
trousers. Removing the Ashlands headwrap restores the hair.

The two revised shirts were also worn with a `common_glove_left_01` in both
equip orders. Removing the shirt left the glove equipped. Removing the glove
left the mantle in place. Both shirts were sampled standing, walking and
seated, with a Zainab skirt, Erabenimsun trousers and the Ashlands headwrap.
[Shirt, glove and mixed outfits](../assets/character_visuals/road_outfits/mantle_equipment_openmw.jpg).

The front panels still contact the
trousers in deep hip flexion. Full movement cycles remain UNTESTED.
[Mixed outfits and sampled poses](../assets/character_visuals/road_outfits/mixed_motion_openmw.jpg) ·
[Cross-camp waist and hem checks](../assets/character_visuals/road_outfits/cross_camp_openmw.jpg).

## Ahemmusa camp dress fitting — 2026-11-25

IMPLEMENTED / 3D DRAFT. The first Ashlander clothing trial follows the
[Ahemmusa front and rear drawing](../assets/character_visuals/ashlander_camp_women_v1/ahemmusa.png).
The ivory calf-length dress has broad shoulder straps and a square neckline.
A separate sage hip cloth wraps diagonally to a tied sash at the left hip.
The woven step follows the neckline, sash and both hems.
[Drawing and model comparison](../assets/character_visuals/ahemmusa_dress_fit_v1/comparison.jpg).

The [editable Blender fitting](../assets/character_visuals/ahemmusa_dress_fit_v1/ahemmusa_dress.blend)
uses the ordinary Robert female mannequin with its V18 underwrap and existing
pose bank. The [GLB](../assets/character_visuals/ahemmusa_dress_fit_v1/ahemmusa_dress.glb)
contains the dress alone in the standing pose. Both files embed the textile maps.
TESTED in Blender. In the standing A-pose, the evaluated dress surfaces clear
the body and underwrap. The stride, wide stride and seated samples expose
[remaining fit issues](../KNOWN_ISSUES.md#ashlander-female-camp-clothing-concepts--2026-11-17).
TESTED in OpenMW 0.51 for ordinary forward running. An isolated fitting
equipped the dress as a skirt on a female Dunmer in Ahemmusa Camp. The
camera follows the same authored dress and Requiem's `runforward` from
the front, side and rear. At full stride the knee breaks through the
ivory skirt and the lower edge follows the calves. Seated native fit and
final art acceptance remain UNTESTED. [In-game running video, 9.3 s](../assets/character_visuals/ahemmusa_dress_fit_v1/openmw_run.mp4).

**V2 fitting.** The hem follows the original cut. Every vertex in the ivory
dress and sage wrap retains its rest height. The ivory skirt has more room
in front of and behind the knees and shares motion between the hips and legs.
Narrow folds taper at different heights. On the outer wrap, folds fan from
the tied hip and fade across the slack side. Packed textile maps add a soft
shadow inside each crease. Both layers and the knot tails have been fitted
together. The draft uses the current rig and ordinary gait.
[Fold comparison](../assets/character_visuals/ahemmusa_dress_fit_v2/folds.jpg) ·
[Editable fitting](../assets/character_visuals/ahemmusa_dress_fit_v2/ahemmusa_dress.blend) ·
[Standing garment GLB](../assets/character_visuals/ahemmusa_dress_fit_v2/ahemmusa_dress.glb).

TESTED in the isolated OpenMW 0.51 fitting on a female Dunmer in Ahemmusa
Camp, with front, side and rear views of forward running. At full stride the
trailing calf still pulls up the back edge. A separate mesh check sampled
40 evenly spaced phases of the current run and 16 of the female walk.
Leg surfaces intersected the ivory skirt in 15/40 running phases (V1 35/40)
and 1/16 walking phases (V1 3/16). The sage wrap cleared the legs in all
40 running phases (V1 9/40 intersected). Counts describe mesh contact,
including areas covered by the wrap. The standing Blender pose clears the
body and underwear. Arm swing, wide stride and seated fit still have
[open issues](../KNOWN_ISSUES.md#ashlander-female-camp-clothing-concepts--2026-11-17).
[In-game running video, 9.3 s](../assets/character_visuals/ahemmusa_dress_fit_v2/openmw_run.mp4).

TESTED in OpenMW 0.51 on the same ordinary female Dunmer body with V2 equipped.
A forward player sprint in Ahemmusa Camp selected `requiemsprintforward`.
The knee flashes through the ivory front. On the square floor cushion in Hlaalo
Manor, the chair controller completed entry, cross-legged rest and rise using
`requiemcushion15`. The hem curls around the shins and leaves an opening
across the lap throughout the seated hold. The fitting room was lit more
brightly for the close-up. [Sprint, cushion entry, rest and rise](../assets/character_visuals/ahemmusa_dress_fit_v2/openmw_sprint_cushion.mp4).

A separate geometric check used the current animation files and the same
leg and garment surfaces as the ordinary run audit. During sprint, the legs
intersected the ivory skirt in 40/40 sampled phases and the sage wrap in
31/40. The corresponding counts for cushion entry were 28/32 and 27/32,
for the seated loop 16/16 and 16/16, and for rise 26/32 and 26/32.
These counts include hidden intersections. Turnaround fit remains UNTESTED.

### Long-dress cushion trial

IMPLEMENTED as an optional animation. The wearer lowers her hips toward
the cushion, takes weight on one hand and keeps her knees low with both feet
forward. The pelvis follows the thighs enough for the ivory skirt and sage
wrap to cover the lap. The trial uses the same V2 garment, hem length and
weights as the running and cross-legged fittings.

TESTED on the square cushion in Hlaalo Manor. A female Dunmer wearing V2
completed entry, seated breathing and rise twice in OpenMW 0.51 using
`requiemcushiondress15`. The front and side views show both knees under the
skirt. From the side, the front hem holds a stiff arc and the free hand
hovers over the lap. The compiled clip was also sampled against the skinned body and both
garment layers. The legs cleared both layers in all 112 entry, 73 seated
and 138 rise samples. The hands and wrists cleared both layers throughout
the seated loop. Brief wrist or hand intersections remain near the standing
end of entry and rise. Other garments and body shapes are UNTESTED.
[In-game entry, rise and side view](../assets/character_visuals/ahemmusa_dress_fit_v2/cushion_trial/openmw_dress_seat.mp4).

### Ahemmusa dress on chairs and benches

TESTED in OpenMW 0.51 with V2 equipped on a female Dunmer. She sat and stood
from an open chair (`requiemchair35`) and bench (`requiemchair45`) in the
Council Club fitting, and entered from the side and stood from the placed
chair at the round table in the Eight Plates (`requiemchairleft35down35`,
Requiem Cities, reference `0x00dcb5`). All three used the regular chair
animations. The knees stayed covered in the front views. From the side the
skirt projects in a stiff arc, and the hands sink into the cloth on the lap.

Sampling each compiled seated loop at 30 Hz found leg and hand/wrist
intersections with both the ivory dress and sage wrap in 73/73 poses per
seat. At mid-loop on the open chair and bench, the intersecting leg surface
was the right upper thigh. The counts include intersections hidden by the
outer layer. [Three in-game fittings](../assets/character_visuals/ahemmusa_dress_fit_v2/openmw_chair_bench.mp4).

### V3 narrower Ahemmusa dress

DECIDED / IMPLEMENTED as the current fitting. The ivory skirt drops straighter
from the hips, with walking ease in the front and back panels. The sage cloth
sits closer to the hips and keeps its strongest folds near the knot. The
three-quarter comparison uses the same camera and scale. Across the hem the
rest width fell from 41.32 to 32.92 model units (20%). Across the hip wrap
it fell from 33.13 to 29.90 (10%). Every vertex of both layers retains its
V2 rest height. The lower panels and hip ties were refitted on the existing
skeleton. [Silhouette comparison](../assets/character_visuals/ahemmusa_dress_fit_v3/silhouette.jpg) ·
[Editable fitting](../assets/character_visuals/ahemmusa_dress_fit_v3/ahemmusa_dress.blend) ·
[Standing 3D model](../assets/character_visuals/ahemmusa_dress_fit_v3/ahemmusa_dress.glb).

TESTED in Blender. The standing garment clears the body and linen ties.
On the native ordinary run cycle, the legs intersect the ivory skirt in
14/40 samples (V2 15/40) and the sage wrap in 0/40. During the ordinary
bench hold both layers clear the legs in 73/73 samples (V2 0/73 clear).
Leg intersections remain during entry and rise, and hand contact persists
at rest. The dedicated low cushion pose clears the legs throughout its 323
samples. Sprint still intersects the ivory skirt in 40/40 samples.

TESTED in a private OpenMW 0.51 fitting on a female Dunmer. The recording
shows the dress standing and running in Ahemmusa Camp, then a full entry and
rise on the open Council Club bench (`requiemchair45`), with a side view
of the bent hem. [In-game fitting](../assets/character_visuals/ahemmusa_dress_fit_v3/openmw_run_bench.mp4).

### V3 Ahemmusa dress without the hip wrap

DECIDED / IMPLEMENTED as a second fitting alongside the wrapped V3. The
ivory linen runs from the woven waist sash to the patterned hem. The brown
knot stays at the hip, with its two ends resting on the exposed linen.
The linen texture retains the fold and waist shading. The diagonal shadow
cast by the green cloth was removed.
[Both versions at the same scale](../assets/character_visuals/ahemmusa_dress_fit_v3_plain/silhouette.jpg) ·
[Editable Blender fitting](../assets/character_visuals/ahemmusa_dress_fit_v3_plain/ahemmusa_dress.blend) ·
[Standing 3D model](../assets/character_visuals/ahemmusa_dress_fit_v3_plain/ahemmusa_dress.glb).

TESTED in Blender. The main dress matches the wrapped V3 vertex for vertex,
including its skin weights. The standing garment clears the fitting body
and linen underwrap.

TESTED on a female Dunmer in a private OpenMW 0.51 profile. The recording
shows ordinary running in Ahemmusa Camp and sitting down, resting and
rising on the Council Club bench. The rear hem still lifts on the trailing
leg. [In-game fitting](../assets/character_visuals/ahemmusa_dress_fit_v3_plain/openmw_run_bench.mp4).

### Ahemmusa shoulder and armhole fitting

3D DRAFT / IMPLEMENTED in separate editable fittings for the
[green hip wrap](../assets/character_visuals/ahemmusa_bodice_fit/ahemmusa_green_wrap.blend)
and [plain linen](../assets/character_visuals/ahemmusa_bodice_fit/ahemmusa_plain.blend).
Both shoulder panels share mesh edges with the bodice at the front and back.
The woven band turns from the patterned shoulder along the square neckline.
The armholes curve higher and closer to the playable female torso and V18
breast binding. The front panel keeps ease below the bust.
[Matched views from the front and above](../assets/character_visuals/ahemmusa_bodice_fit/bodice_comparison.jpg).

TESTED in Blender 4.5.16. At 17 corresponding rim vertices on each side of
the standing mannequin, median clearance from the nearer cloth surface to
the torso or linen went from 1.25 to 0.39 model units. The two versions
share their bodice geometry and skin weights. The lower dress geometry and
weights through the sash (z ≤ 91) match their respective V3 sources.
The revised upper garment clears torso, binding and upper arms in the rest
pose and all ten stored poses. The right hand or wrist still intersects
the garment in three bed poses. See the waist and skirt fitting below
for the native checks on these two Blender exports.

### Ahemmusa waist and skirt fitting

TESTED both current Blender fittings against the playable female Dunmer body
and its V18 linen. In the standing pose the body spans 15.12 model units at
mid-sash (z = 89), the ivory dress 19.48 and the sash 20.77. At the hip
section z = 74, the body spans 26.73 across and 18.36 front to back. The
ivory dress spans 28.28 × 25.56, the sage layer 29.76 × 26.62. These are
outer silhouette dimensions at the same height, including underwear on the
reference. The largest excess at the hips is in profile, particularly in
front. Both dresses clear the mannequin in standing. In the wide stride the
ivory skirt intersects the thighs, knee and lower leg. In the deep sitting
pose it intersects the upper thighs and hip linen.

TESTED exports of both fittings in a private OpenMW 0.51 profile. The
[matched game views](../assets/character_visuals/ahemmusa_bodice_fit/lower_fit.jpg)
show the same female Dunmer in linen, plain dress and green wrap from three
sides at the same frozen idle frame. Both dresses were checked at one
forward-walk phase. The wrapped dress also completed entry, hold and rise
on the open Council Club bench (`requiemchair45`). The lap stays covered in
the photographed hold. Sprint and bed poses were not rerun in OpenMW for
these exports. This was a fitting review of the existing geometry.

## Calf-length dress block — 2026-11-26

IMPLEMENTED as a separate fitting for the playable female Dunmer with her
V18 linen. The first reusable garment is a plain sleeveless dress at the
Ahemmusa length. Its shoulders and bodice belong to one continuous quad mesh.
The upper panels follow sections through the body and worn linen, including
the knot on the left hip. Below the seat, the front and back panels span the
space between the legs and open towards the hem. The editable mesh has
3,156 vertices, 3,060 quads, its own UV layout and eight fitting poses.
[Blender scene and optional RU/EN fitting](../assets/character_visuals/clothing_blocks/long_dress_v1/README.md).

The common skirt from Galleo’s Robert conversion was fitted to the same
skeleton for comparison. Its top sits at z = 85.74, below our waist section
at z = 89. Its original cut intersects the V18 hip cloth and knot.
Its lower width informed the new hem. The dress has its own mesh, skin
weights and linen texture. [Galleo’s source package](https://www.fullrest.ru/files/quothoroshaya-odejdaquot-10-ili-galleo_good_clothes_rb_10).

TESTED the complete dress against the body and linen in the Blender T-pose
and standing A-pose. Both clear. The table gives full silhouette dimensions
in model units from matching horizontal sections in the A-pose.

| Section | Body with V18 linen | New dress | Previous Ahemmusa ivory dress |
| --- | ---: | ---: | ---: |
| Waist width, z = 89 | 15.12 | 16.95 | 19.48 |
| Hip width, z = 74 | 26.73 | 28.77 | 28.28 |
| Hip depth, z = 74 | 18.36 | 20.60 | 25.56 |

TESTED in an isolated OpenMW 0.51 profile. Matched front and side photographs
show the same Dunmer at the same idle time. The recording shows a wide
sprint, an ordinary bench, the usual cross-legged cushion, and the separate
long-dress cushion pose with the legs forward. [Game photographs](../assets/character_visuals/clothing_blocks/long_dress_v1/fitting.jpg) ·
[Game footage, 17.5 s](../assets/character_visuals/clothing_blocks/long_dress_v1/motion.mp4).

TESTED the exported NIF below z = 86 against both legs at sampled native
animation times. Counts give samples with a triangle intersection out of
all samples in that phase. Walking cleared 16/16. Ordinary running had
contact in 6/40 and sprinting in 39/40. On the bench the counts were
23/57 during entry, 0/73 while seated and 26/56 during the rise. With legs
crossed they were 26/32, 16/16 and 25/32. With legs forward the three
phases cleared 112/112, 73/73 and 138/138. The skirt pulls apart visually
across the lap in the cross-legged pose. Approval as a basis for finished
clothing is pending. [Open fitting issues](../KNOWN_ISSUES.md#ashlander-female-camp-clothing-concepts--2026-11-17).

### Dress clearance and NioLiv fitting

TESTED NioLiv’s original fitted dress `NL_BB_dress_b_la.NIF` and the looser
`NL_BB_dress_b_fCfS_la.nif` on the female Dunmer mesh `bb_skinf_de.nif`
from Better Bodies 2.2 with permanent underwear. The Requiem measurements
use the playable female Robert mannequin wearing both V18 linen wraps.
Each garment was measured on its own figure, with both pairs in the same
rest T-pose. The Galleo common skirt in the earlier game photographs starts
below the waist. Moranar’s conversion of NioLiv’s patterns for Robert is a
separate optional download with ten clothing and footwear meshes.
[NioLiv’s collection](https://www.nexusmods.com/morrowind/mods/985?tab=description) ·
[Better Bodies 2.2](https://www.fullrest.ru/files/bb-v) ·
[Moranar’s Robert conversion](https://www.nexusmods.com/morrowind/mods/43138?file_id=1000004506&tab=files).

The table gives the median one-sided radial distance from skin or worn
linen to the dress surface, in native model units. Horizontal rays were
sampled every degree where all dresses covered the section. The bust used
300 directions and the other sections each used 360.

| Section | NioLiv fitted | NioLiv loose | Requiem original | Requiem close fit |
| --- | ---: | ---: | ---: | ---: |
| Bust, z = 103 | 0.31 | 0.31 | 0.54 | 0.43 |
| Underbust, z = 98 | 0.29 | 0.31 | 0.69 | 0.51 |
| Waist, z = 89 | 0.28 | 0.30 | 0.90 | 0.38 |
| Full hip, z = 74 | 1.44 | 1.70 | 0.97 | 0.97 |

On 2026-11-27 the actual Robert conversion, `NL_long_dress.nif`, was
measured on the female Robert 0.3 `de_f.nif` with both original underwear
pieces. The converted dress uses NioLiv’s A bodice and sleeve UV maps.
Its one-sided medians were 0.25 at the bust, 0.27 under the bust, 0.375
at the waist and 0.87 at the full hip. The close-fit Requiem waist measured
0.377 under the same protocol. At the bust 11 of the 300 shared directions
put the dress inside Robert’s upper underwear, by up to 0.21 units. All of
those rays cleared the skin. These are static T-pose measurements.

IMPLEMENTED an adjustable fit through the bodice and waist, with local room
for the chest binding and left hip knot. The change fades out above the hips.
The Blender shape key `Прилегание / Close fit` opens at 1. Setting it to 0
recovers the previous cut. The optional OpenMW mesh uses the closer fit.
[Editable comparison](../assets/character_visuals/clothing_blocks/long_dress_v1/close_fit/long_dress_close_fit.blend) ·
[Profiles and cross sections](../assets/character_visuals/clothing_blocks/long_dress_v1/close_fit/dress_clearance.jpg).

TESTED the complete garment against the body and both linen wraps in Blender.
Standing and T-pose had zero intersections. The count of garment triangles
in contact in each of the other six stored poses matched the first cut.
In an isolated OpenMW 0.51 profile the same female Dunmer wore both fits at
the same idle time and at one forward-walk frame. The close fit still needs
a full native sprint and sitting review.
[Matched front and side views in OpenMW](../assets/character_visuals/clothing_blocks/long_dress_v1/close_fit/openmw_comparison.jpg).

### Moranar dress fitting on the Requiem V18 body

2026-11-27 · IMPLEMENTED as a local Blender fitting study. Both versions
use the same playable female Dunmer in the V18 chest and hip wraps. The
fitted copy of Moranar’s Robert conversion of NioLiv’s `NL_long_dress.nif`
covers the chest binding and the left hip knot. The sleeve heads and their
weights follow the upper arms. The original waist, lower hem, topology and
UVs are preserved. [Front and side comparison](../assets/character_visuals/clothing_blocks/long_dress_v1/moranar_v18_fitting.jpg).

TESTED against the body and both wraps in eight sampled Blender poses.
The number of intersecting garment triangles fell from 1,050 to zero in
T-pose and from 1,166 to 192 in standing. Standing contacts are confined to
the upper body. The skirt still intersects the legs or linen in sprint and
sitting. Native OpenMW motion is UNTESTED for this fitting.

### Ahemmusa dress cut from Moranar’s Robert pattern

2026-12-05 · IMPLEMENTED. The plain and hip-wrapped dresses use the [one-sided skirt overlap and hem](#wise-woman-and-mabrigash-seer-robes). The lower linen edge is visible below the green wrap.

2026-11-27 · IMPLEMENTED as a local Blender fitting on the original female
Robert Body 0.3 Dunmer with both stock underwear pieces. The bodice and skirt
use the actual body panel of NioLiv’s `NL_long_dress.nif` in Moranar’s
Robert conversion. The cut removes the sleeves and collar, retains continuous
broad straps, bridges the bust, and raises the hem to calf length. The ivory
linen, stepped borders, sage hip wrap, belt and left hip knot follow the
Ahemmusa camp drawing. The source UVs remain available on the base panel.
[Concept and three views on Robert 0.3](../assets/character_visuals/ahemmusa_moranar_robert/comparison.jpg).

TESTED in eight sampled Blender poses. The posed body and underwear clear
all garment pieces in standing, T-pose and the sampled ordinary run. The
dress also clears the hip wrap and belt in standing and T-pose. The walk
sample has 17 intersecting base-dress triangles. Sprint and all three seated
samples have intersections; the cross-legged lap opens visibly. Native
OpenMW wear is UNTESTED. This fitting was made independently of the
installed Requiem Visuals body and the earlier V18 dress.

#### Concept hem and plain linen variant

2026-11-28 · IMPLEMENTED two local Blender fittings on stock Robert 0.3.
Both use the same ivory skirt, with a gradual flare, a lower front panel,
two folded edges and a broader stepped border set farther above the hem.
The side contours follow the same width at each height. The earlier cut
started widening at different heights on either side, following the diagonal
hip wrap; this pulled one side in at the knee. The sage layer now follows
the corrected skirt. The plain version retains the belt and hip knot, with
the belt ends fitted to the exposed linen.
[Concept and earlier hem](../assets/character_visuals/ahemmusa_moranar_robert/hem_comparison.jpg) ·
[Front silhouette correction](../assets/character_visuals/ahemmusa_moranar_robert/skirt_alignment.jpg) ·
[Both versions in three-quarter view](../assets/character_visuals/ahemmusa_moranar_robert/hem_variants.jpg).

TESTED eight sampled Blender poses for each fitting. In standing cross
sections from z = 35 to 65, the maximum difference between the left and
right distances to the centreline fell from 2.06 to 0.04 model units.
Both versions clear the body and stock underwear in standing, T-pose and
the sampled walk and ordinary run. The lower skirt has no self-intersections
in the two static poses. The green cloth can cross the linen during motion.
Sprint and sitting still have leg contacts.

2026-11-28 · IMPLEMENTED in the main Requiem addons. The current female
clothing kit includes the wrapped and plain stock-Robert Ahemmusa dresses.
Each is a non-enchantable Dress in the Requiem inventory and uses the native
skirt slot for its mesh. Equipping one replaces a shirt, pants, skirt or robe.
The fitting command adds one of each to the
inventory. The player chooses which to equip. The same command now also
supplies the [Erabenimsun workwear](#erabenimsun-workwear-on-stock-robert),
the [Zainab skirt and tops](#zainab-skirt-shirt-and-wrap-tunic), the
[Urshilaku tunic and skirt](#urshilaku-camp-tunic-and-wrap-skirt), and the
[Mabrigash wrap tunic](#mabrigash-wrap-tunic).

TESTED in OpenMW 0.51. In isolated profiles, the short and full console
commands each took the player's inventory from zero to one of each dress.
Both dresses were equipped on a female Dunmer in standing idle,
both on original Robert 0.3 and with the optional Requiem Visuals replacer.
[In-game fitting on original Robert](../assets/character_visuals/ahemmusa_moranar_robert/openmw_clothing_kit.jpg).

#### Woven neckline on stock Robert

2026-11-29 · IMPLEMENTED / TESTED. The plain and wrapped dresses share a
continuous stepped border around the entire opening, over both straps.
The two upper fabric panels unfold over the shoulder crest. The motif follows
the measured length of the binding, including its rounded corners.
Matched OpenMW 0.51 views on the female Dunmer cover the front, rear and
shoulder crest. On upper linen triangles above z = 109, the 90th-percentile
ratio of maximum to minimum texture scale fell from 13.99 to 1.06
(1 denotes equal scale in both directions, triangles with cross-product
magnitude below 0.001 excluded). All worn triangle positions, normals and
bone influences match the approved standing cut, per corner.
[Before and after in OpenMW](../assets/character_visuals/ahemmusa_moranar_robert/neckline_openmw.jpg).

2026-11-29 · FIXED / TESTED. The shared ivory linen uses fine warp and weft
of varied width with short, irregular fibre highlights. Regular bright dots
in the previous base weave looked like a second motif. The neckline, facing
and hem retain their authored designs. Both packed scenes use the same
diffuse atlas as the runtime texture. Matched idle views in OpenMW 0.51
cover the front, back and hem of the plain dress and both variants at
full length. [Back detail before and after](../assets/character_visuals/ahemmusa_moranar_robert/linen_openmw.jpg).

2026-11-29 · FIXED / TESTED. The sage hip wrap and its stepped binding now
use fine, irregular yarns. The three diagonal folds keep their original
shading. Verified the front, reverse and lower border on stock female Robert
in OpenMW 0.51. [Hip wrap before and after](../assets/character_visuals/ahemmusa_moranar_robert/sage_wrap_openmw.jpg).

2026-11-30 · IMPLEMENTED / TESTED in OpenMW 0.51. The ivory linen on both
dresses gathers above the belt, pulls diagonally towards the hip knot and
falls in softer folds below it. Short tucks meet the upper edge of the sage
wrap near the knot. Compared both worn dresses from the front and rear and
the wrapped dress at playing distance.
[Belt and wrap comparison](../assets/character_visuals/ahemmusa_moranar_robert/cloth_drape_openmw.jpg).

#### Movement on stock Robert — 2026-11-28

TESTED visually in OpenMW 0.51. Two female Dunmer wore the production
wrapped and plain dresses side by side on stock Robert 0.3. The engine
confirmed the same lower-body group and requested animation time for both
actors in 492 captured comparisons across 21 clips. The main review used
front and rear three-quarter views. In the film, clip timing is adjusted
for inspection. The references include an isolated legs-forward cushion
trial and the unused prone sleep variant. The active sleep variant is supine.

| Motion | Visible result on the two dresses |
| --- | --- |
| Cross-legged cushion | The front border rises to chest height as the knees cross, especially around 70% of entry and 25% of rising. The seated hold settles lower. The separate legs-forward trial keeps the cloth over the knees through the transition. |
| Sprint and crouch-walk | In the original fitting a shin broke through above the trim at 22% of sprint and 76% of crouch-walk. The current dress-specific strides still have leg contact with the restored cut. |
| Sprint pivot, hard landing and jump | The pivot at 64% stretches the border taut between the feet. A deep landing bunches the whole panel around the knees. The standing and forward jumps pull the hem diagonally when one knee rises. |
| Swimming and knockdown | The underwater kick curls the hem back around the bent lower legs, leaving a pointed flap behind them. At the surface and during knockdown the skirt also closely follows the bend of the knees. |
| Walk, ordinary running and sidestep | The silhouette mostly follows the stride. One rear walking phase shows a small dark spot above the hem. Forward, backward and diagonal jogging show much smaller distortions than sprint. |
| Chair, bench and bed | The front chair and bench holds drape over forward knees. The sampled side chair entry and active supine sleep hold also avoid the chest-high lift. The unused prone roll draws the skirt around the bent leg. |

The fitting scene played the native clips in place. Furniture contact, water
rendering and transitions driven by player input remain UNTESTED in this pass.
[Comparison film before the inner-face fix](../assets/character_visuals/ahemmusa_moranar_robert/animation_fit.mp4) ·
[Selected frames](../assets/character_visuals/ahemmusa_moranar_robert/animation_fit.jpg).

2026-11-28 · IMPLEMENTED / TESTED. The ivory linen on both dresses and the
sage cloth and trim on the wrapped dress now render on both sides. The
Blender fitting materials already had backface culling disabled. Preserve
that setting on native export with an opaque `NiStencilProperty` using
draw mode 3 on those panels. Both NIFs retain the same geometry, UVs, skin
weights and textures.

In OpenMW 0.51, both versions showed the inside of the hem on the same
underwater kick where the back panel previously disappeared. Compared ten
matched views and animation phases before and after, including the view
from below, cushion transitions, sprint, walking and a chair hold. Shin
clipping and the hem bending up with the legs remain separate fit issues.
[Inside the hem before and after](../assets/character_visuals/ahemmusa_moranar_robert/inside_hem_openmw.jpg).

#### Forward sprint and sneak in a dress

2026-11-28 · DECIDED / IMPLEMENTED. Both playable models and both editable
Blender fittings use the concept-hem mesh and weights from before the stride
refit. The previous trial pushed the front of the skirt out even in idle.
The restored skirt keeps its calf-length hem and double-sided material.
The forward sprint and slow sneak still use the dress-specific foot placement
and lower heel lift with the original root travel, step markers and loop times.
[The two profiles in the same OpenMW idle pose](../assets/character_visuals/ahemmusa_moranar_robert/restored_skirt_profile.jpg).

TESTED on stock female Robert 0.3. OpenMW 0.51 equipped both variants and
played standing, forward sprint, slow forward sneak and both cushion heights.
In the skinned mesh check, the linen cleared the legs in rest position. It
intersected them at 54 of 64 sprint phases, 64 of 64 sneak phases, 13 of 32
ordinary walk phases and 25 of 32 ordinary run phases. Counts describe
geometric contact. The earlier refit cleared both dress strides but introduced
the standing bulge. Its archived [frames](../assets/character_visuals/ahemmusa_moranar_robert/dress_stride.jpg)
and [film](../assets/character_visuals/ahemmusa_moranar_robert/dress_stride.mp4)
document that trial.

#### Side-sitting on a cushion in the Ahemmusa dresses

2026-11-28 · IMPLEMENTED / TESTED. The Kimodo trial puts the knees together
to the character's right and keeps the feet beside the cushion. A separate
rise transfers weight back onto the feet. With the restored concept cut,
the linen intersects the legs on 189 of the 222 sampled frames at each
height. The earlier stride-refit mesh used in the following footage cleared
the legs across those frames. OpenMW 0.51
played the square and round interactions through return to standing.
[Seated view](../assets/character_visuals/ahemmusa_moranar_robert/cushion_sidefold.jpg) ·
[Entry, breathing and rise](../assets/character_visuals/ahemmusa_moranar_robert/cushion_sidefold.mp4) ·
[Pose selection and source](NPC_AI.md#kimodo-side-sitting-in-a-long-dress).

Both hands now settle on the thighs. On the earlier take the left forearm
flipped near 2.7 s and the right hand hung above the folding knee. The
revised entry and rise keep each elbow on a continuous path. With the restored cut, the hands,
wrists and forearms cleared the lower linen and edging through frames 5–216
at both heights. The sage wrap showed additional contact on frames 59–64
and 170–171 at height 30. The standing handoff still brushes the hip cloth. [Hands before and after](../assets/character_visuals/ahemmusa_moranar_robert/cushion_hands.mp4).

## Urshilaku camp tunic and wrap skirt

2026-12-01 · DECIDED / IMPLEMENTED. The female Robert fitting follows the
[Urshilaku camp drawing](../assets/character_visuals/ashlander_camp_women_v1/urshilaku.png).
A grey wrap tunic has a terracotta yoke, a bound diagonal closure, an ochre
sash and two short ends at the hip. The dark mid-calf skirt has a raised wrap
edge and a continuous stepped hem. Both items can be worn separately in the
ordinary Shirt and Skirt slots. The Robert cuts derive from NioLiv’s coat
and second skirt in Moranar’s conversion.

The yoke is a sewn panel with a thin modeled return along its lower edge.
The two sides meet in a V at the lower edge of the stock Robert neck. A narrow
facing follows the neck weights and leaves the actor's own skin visible. The ochre meander is
woven into the panel and follows the length of the hem around both shoulders.
The yoke and facing share a 1024² colour atlas and tangent-space normal map.
The mesh also carries the overlap, knot and fullness above the belt. Short gathers
rise from the sash and longer folds fall through the skirt. The two main 2048²
colour atlases have matching tangent-space normal maps. All three use full mip chains.
In bind pose the area-weighted 95th-percentile directional UV stretch was
1.16 on the tunic and 1.15 on the skirt, with a maximum below 1.19 on each.
The raster check covered all charts and their padding.

TESTED in OpenMW 0.51 on a female Dunmer. Checked the front, back, shoulder,
sash and hem in daylight, two phases of running and one of crouch-walking.
The ordinary player console command granted all nine fitting items, including
the two Urshilaku items. Switching the shirt with the skirt equipped and
switching between a dress and the separates passed.
[Original outfit fitting](../assets/character_visuals/urshilaku_camp/outfit_openmw.jpg) ·
[Editable fitting with packed materials](../assets/character_visuals/urshilaku_camp/urshilaku_camp.blend).

2026-12-01 · FIXED / TESTED in OpenMW 0.51. The original V exposed the inside of the tunic
below the visible neck. The revised neckline stayed closed in front, above
and below the collar and in two sampled phases each of running and sneaking.
The turned hem showed a narrow edge in a low-angle view with normal mapping enabled.
[Neckline before and after](../assets/character_visuals/urshilaku_camp/neckline_openmw.jpg).

2026-12-02 · IMPLEMENTED / TESTED in OpenMW 0.51. Reopened the terracotta
yoke to the actual neck on the female Robert body. Its point sits just above
the bottom of the visible neck mesh. Checked the opening on a Dunmer and a
Breton from the front and at oblique, high and low angles. The tunic sash
now measures 55.05 units around the waist in bind pose, down from 60.50.
The Erabenimsun shirt measures 54.27 at the same height.
[Concept and worn necklines](../assets/character_visuals/urshilaku_camp/open_v_neckline.jpg).

2026-12-02 · IMPLEMENTED / TESTED in OpenMW 0.51. One raised, folded edge
runs from the wearer's left side of the V across the yoke and down the grey
front to the sash. The terracotta changes to linen at the yoke hem, while
the fold and stitching continue across the join. The skinned Chest strip has
its own woven diffuse and tangent normal maps, also packed into the Blender
scene. Checked the worn edge head-on and obliquely on a female Dunmer, then
checked the tunic alone, with Erabenimsun trousers, with the Zainab skirt
in idle, stride and sitting poses, and after removing and re-equipping it.
[Concept and matched in-game views](../assets/character_visuals/urshilaku_camp/wrap_edge_openmw.jpg).

## Mabrigash wrap tunic

2026-12-01 · DECIDED / IMPLEMENTED. The practical Mabrigash tunic has a fitted
wine-coloured upper, a short shoulder cape and two overlapping dark wool panels
that reach the knees. The wine overwrap descends diagonally across the front
from the hip fastening. The back is dark directly below the sash except at the
side of the wrap. A short ochre tie and a longer embroidered wine end hang
from the clasp. The stepped hem and stitched repair distinguish the panels
from the separate brown trousers.
[Original concept](../assets/character_visuals/ashlander_ritual_travel_women_v1/mabrigash_clothes.png)
· [2D study without trousers](../assets/character_visuals/mabrigash_tunic/concept_without_trousers.png).

2026-12-02 · IMPLEMENTED. The rear shoulder cape has an angular corner over
each sleeve, a shallow centre hem and a plain strip over the centre-back seam.
The ochre brocade ends on either side of this strip. Below the sash, the wool
falls past the seat and forms two independent edges along a narrow back vent.
This removes the inward pinch below the seat visible in the previous side
fitting. The sash has crossing fabric turns, with gathers above it and diagonal
pleats running from the clasp into the wine overwrap.
[Shoulder and vent against the concept](../assets/character_visuals/mabrigash_tunic/rear_concept_before_after.jpg)
· [Orthographic profile at frame 1](../assets/character_visuals/mabrigash_tunic/back_profile_blender.jpg)
· [Belt folds in OpenMW](../assets/character_visuals/mabrigash_tunic/belt_folds_openmw.jpg).

2026-12-02 · IMPLEMENTED / TESTED. The front and rear panels taper from the hips
to the knees. Both equipment combinations use the same cut. The wine overwrap
and folded sash sit closer to the abdomen, and the panel weights let the hem
follow the thighs during a stride. In the standing orthographic view at
knee height (Z = 48), the gap between the projected body and garment fell from
7.64 to 4.18 model units behind the leg and from 5.64 to 3.79 in front.
At the belt (Z = 88) the front gap fell from 2.32 to 1.14 units.
[Matched profiles with the Robert body outline](../assets/character_visuals/mabrigash_tunic/body_clearance_profile.jpg).

2026-12-02 · IMPLEMENTED / TESTED. The front cape ends over each sleeve with a
stitched inner edge and a continuous band of brocade around the turn. The crown
follows the shoulder. At X = ±8 in the standing front view, the vertical gap to
the projected body fell from 1.64 to 0.62 model units. The cape and its turned
hem clear the shirt in all eight fitting poses and the sampled native idle.
[Concept and matched front views](../assets/character_visuals/mabrigash_tunic/shoulder_cut_comparison.jpg).

The narrow leather belt runs level around the standing waist. The clasp and
ties meet at this height. The wider cloth sash retains its diagonal wraps.
The gathers above it and the ridges of the sash use a denser, smoothed mesh.
The belt clears the sash in all eight reference poses and the sampled idle.
[Waist before and after](../assets/character_visuals/mabrigash_tunic/waist_folds_and_strap.jpg)
· [Worn shoulders, waist and sprint](../assets/character_visuals/mabrigash_tunic/shoulder_waist_openmw.jpg).

`req_mab_wrap_tunic` occupies the ordinary Shirt slot. `lua rqclothes`
grants the shirt and separate Erabenimsun trousers after character creation.
The [editable Blender scene](../assets/character_visuals/mabrigash_tunic/mabrigash_tunic.blend)
opens with the trousers hidden. Enable their fitting collection to view both.
The scene has eight marked poses and eighteen garment pieces sharing a
2048² colour atlas and tangent-space normal map with full mip chains.

TESTED in OpenMW 0.51 on the same female Dunmer, with the Pants slot empty
and with the Erabenimsun trousers equipped. In standing idle the new front
overlap covers the underwear. The fitting also sampled walking, running,
sprinting, crouching and sitting. The exported garment clears the trousers in
seven of eight reference poses. Sitting cross-legged produces
[intersections at the thighs and knees](../KNOWN_ISSUES.md#mabrigash-wrap-tunic).
The lower panels and hip wrap also cleared the bare legs and underwear in
the other seven poses. The shoulder cape clears the shirt in all eight. The
exported hem also clears the trousers in the sampled native idle frame.
The worn wool and belt relief were checked against a flat normal map under
the same in-game light after the refit.
[Concept and current outfit, front and back](../assets/character_visuals/mabrigash_tunic/fitted_outfit_openmw.jpg)
· [Side views and seated poses](../assets/character_visuals/mabrigash_tunic/fitted_profile_motion_openmw.jpg).

The [earlier short fitting](../assets/character_visuals/mabrigash_tunic/trousers_comparison_openmw.jpg)
records the high front opening that prompted the recut.

## Zainab skirt, shirt and wrap tunic

2026-12-06 · DECIDED / IMPLEMENTED / TESTED. In front view, the two sides of the red wrap neckline follow straight lines of equal slope up to the shoulder turn. The binding and the adjacent brick cloth follow the same cut. Checked the worn wrap from the front and at an angle in Blender and OpenMW 0.51. The upper wrap clears the linen in twelve sampled poses. [Blender comparison](../assets/character_visuals/zainab_moranar_robert/straight_v_blender.jpg) · [OpenMW comparison](../assets/character_visuals/zainab_moranar_robert/straight_v_openmw.jpg).

2026-12-06 · IMPLEMENTED / TESTED. The upper linen and the neckline extension share one continuous weave across the chest. The red neckline binding lies along the shoulders and follows the underlying linen as the arms move. Compared both tops before and after in Blender and OpenMW 0.51. Checked the shirt front, the red shoulder slope and clearance between both layers in twelve offline poses. [Blender comparison](../assets/character_visuals/zainab_moranar_robert/yoke_fit_blender.jpg) · [In-game comparison](../assets/character_visuals/zainab_moranar_robert/yoke_fit_openmw.jpg).

2026-12-06 · DECIDED / IMPLEMENTED. Both Zainab shirts use a plain linen collar with two rounded front corners, a small opening and a flax cord tied in a bow. The Erabenimsun workshirt supplied the reference cut and the cord loops. The ends have been fitted to the Zainab shirt front. Two short lengths of cord enter the collar at the opening. The inward fold at the neckline maintains coverage on the Chest attachment. This replaces the earlier diamond-patterned stand.

TESTED in OpenMW 0.51 on a female Dunmer with Robert’s body. Compared the Erabenimsun workshirt and both Zainab variants on the same actor from the same camera. Checked both with the Zainab skirt, Erabenimsun trousers in walking and seated poses, the left bonemold pauldron, and the skirt after shirt removal. In twelve offline poses the visible collar cleared the neck and red wrap, and the free cord loops and tails cleared the underlying linen. [Matched in-game views](../assets/character_visuals/zainab_moranar_robert/tied_work_collar_openmw.jpg) · [Mixed outfits](../assets/character_visuals/zainab_moranar_robert/tied_work_collar_outfits.jpg).

2026-12-06 · IMPLEMENTED / TESTED in OpenMW 0.51 on a female Dunmer wearing stock Robert. Equipping either Shirt replaces the Chest body part. The shared linen now reaches the retained Neck around the entire opening. The narrow binding follows the neck there and its return extends just inside the skin. The upper red wrap clears the linen at the shoulders. Checked both tops with the Zainab skirt, with Erabenimsun trousers in walking and seated poses, and the skirt after shirt removal. In twelve offline poses the visible linen and binding cleared the neck, and the returned edge stayed inside it. The regression test projects the exported shirt with just Robert’s Neck and reproduces the gap in the previous cut. [Matched in-game views from above, front and rear](../assets/character_visuals/zainab_moranar_robert/shirt_neck_fit_openmw.jpg).

2026-12-06 · DECIDED / IMPLEMENTED. Both shirts now use a shallow round linen neckline with a narrow turned binding, continuous across the front. This replaces the center slit and bartack. The upper edge of the red wrap allows room for the linen at the clavicles. The binding uses the existing linen-edge diffuse and normal maps. The worn meshes, folded models, inventory icons and three editable fittings reflect the new cut.

TESTED offline on Robert. The neckline cleared the body and the red outer layer in twelve bind, standing, stride, seated and keyed fitting poses. Mixed fittings included the Zainab skirt, Grazelands and Erabenimsun trousers, and top removal. The subsequent live fitting exposed the neck gap corrected above. [Same camera before and after, with side and rear views](../assets/character_visuals/zainab_moranar_robert/round_neckline.jpg).

2026-12-05 · IMPLEMENTED. The sleeve heads follow a continuous slope from the neck onto Robert’s shoulders. The forearm-side and torso-side fabric meet in a soft underarm fold in the lowered-arm fitting frame. Several short diagonal folds gather into the sash, with shallower gathers opening below it. The folds are in the shared linen mesh. The red tunic and its panels allow room for that volume. The sleeve UV adjustment retains the existing linen atlas and island boundaries.

TESTED offline on Robert. The final exported shoulders and neckline cleared the body in all twelve sampled bind, standing, stride, seated and fitting poses. Both tops were fitted with the Zainab skirt or trousers, including top removal. Internal underarm contact and the seated hem/trouser contact remain. UNTESTED on a live OpenMW actor after this edit. [Same fitting frame before and after](../assets/character_visuals/zainab_moranar_robert/light_shirt_sleeves_and_gathers.jpg).

2026-12-05 · IMPLEMENTED. The shared linen shirt now clears Robert at the shoulder caps and neck opening. The outer tunic allows room for the corrected linen shoulder. The binding on the neck, cuffs and hem follows the length of each strip and uses a narrow woven diffuse/normal pair. The stitch below the slit uses the same material at the appropriate scale.

TESTED offline on the exported mesh. The upper shoulders and neckline cleared the body in the bind pose, idle, stride, sitting and eight fitting frames. Area with UV stretch above 4:1 across the linen bindings fell from 88.80% to 0.03%. Mixed fittings included the Zainab skirt, trousers and removal of the shirt. Contact persists under the sleeves with arms lowered and between the seated shirt hem and trousers at the thighs. UNTESTED on a live actor after this edit. [Same camera before and after](../assets/character_visuals/zainab_moranar_robert/light_shirt_shoulders.jpg).

2026-12-05 · IMPLEMENTED. The brick-red tunic has a continuous shoulder and bust surface. The neckline and armhole bands share their edges with the body panels. The raised edge along the diagonal wrap has a folded return. New front and back UV islands follow the weave, and the bands are unwrapped lengthwise. Both Blender fittings include the revised topology, weights and packed colour and normal maps.

TESTED offline. On the neckline and armhole band, UV stretch above 4:1 fell from 10.49% of the surface to zero. On the diagonal band it fell from 26.95% to zero. Fittings covered idle, step and seated poses with the Zainab skirt and Erabenimsun trousers, including top removal. The sleeve can still intersect the side of the tunic under a lowered arm. UNTESTED on a live actor after this edit. [Matched front and three-quarter views](../assets/character_visuals/zainab_moranar_robert/tunic_seams_and_weave.jpg).

2026-12-05 · IMPLEMENTED. Both shirts use the same nearly level linen neckline with a narrow center slit and a short reinforcing stitch at its base. The brick-red tunic crosses higher on the chest. Its outer binding runs over the opposite front into the diagonal wrap, and the rim sits lower at the nape.

TESTED offline on Robert in standing, walking and seated samples with the Zainab skirt and Erabenimsun trousers, including removal of the shirt. The shared-shirt geometry and native NIF checks passed. UNTESTED on a live OpenMW actor after the recut. [Concept and matched front close-ups](../assets/character_visuals/zainab_moranar_robert/neckline_comparison.jpg).

2026-11-28 · DECIDED / IMPLEMENTED for the stock female Robert 0.3 body.
The three ordinary clothing items are a teal skirt, a short-sleeved linen shirt,
and the same full shirt under a brick-red wrap tunic. Both shirts have the ochre
sash and hip ties. The wrap tunic adds a diamond-patterned front panel and a plain rear panel. Both tops
use the Shirt slot and combine with the same Skirt. NioLiv’s coat and second
skirt pattern from Moranar’s Robert conversion provide the base cuts.
The two Blender view layers share the shirt and skirt objects. Switch between
`Одна рубаха` and `Рубаха с туникой` to see the two outfits.
[Editable Blender fitting](../assets/character_visuals/zainab_moranar_robert/zainab_camp.blend).

2026-12-02 · IMPLEMENTED / TESTED in OpenMW 0.51. Both Zainab tops share the
same fitted sash and ties in their worn meshes and Blender view layers.
At bind-pose waist height 87.55, the sash circumference measures 54.94 units,
down from 61.72 on the layered top. Checked the two Zainab tops and Urshilaku
tunic with trousers and skirts in sampled poses.
[Matched waistlines before and after](../assets/character_visuals/zainab_moranar_robert/camp_sash_fit.jpg).

2026-12-02 · IMPLEMENTED / TESTED in OpenMW 0.51. The teal skirt has a
diagonal front overlap. A narrow folded edge runs to the free corner,
where the upper panel and its stepped border cover the lower panel. The
fold has its own cloth normal map. Fitted on a female Dunmer with both
Zainab tops and the Erabenimsun, Urshilaku and Mabrigash tops. Checked
the skirt after removing the top, in three sampled strides and in a
seated pose from the front, side and three-quarter views.
[Concept and matched hems](../assets/character_visuals/zainab_moranar_robert/skirt_wrap_openmw.jpg)
· [Walking and seated](../assets/character_visuals/zainab_moranar_robert/skirt_wrap_poses_openmw.jpg).

TESTED in OpenMW 0.51. A female Dunmer received all seven fitting items through
`lua rqclothes`, switched in both directions between the tops with the skirt
equipped, then changed to an Ahemmusa dress and back. The front, rear and
profile views use matched actors and idle poses. The two worn NIFs contain
byte-identical shirt geometry, UVs and skin data, with identical materials
and texture sources. Sampled sprint, crouch and seated poses still bring
the woven panels and other layers into contact.
[Concept and both combinations](../assets/character_visuals/zainab_moranar_robert/camp_outfit.jpg) ·
[Rear and profile](../assets/character_visuals/zainab_moranar_robert/rear_and_profile.jpg).

2026-11-28 · FIXED / TESTED. Smoothed the light shirt from the lower ribs to
the waist in both variants. The earlier cut turned inward sharply below the
bust and produced a diagonal shadow in idle. The correction follows the stock
Robert torso and carries the outer cloth outward only where the shirt needs
room. In the fitted front-side region the shirt clears the body, underwear
and tunic in standing and T-pose. Checked the front and both oblique views
on the same idle frame in OpenMW. [Matched in-game close-up](../assets/character_visuals/zainab_moranar_robert/shirt_side_fit.jpg).

2026-11-29 · FIXED / TESTED. The blouse, brick wrap tunic and teal skirt
use short, irregular fibre highlights with yarn spacing fitted separately to
each fabric panel and trim. The apron diamonds, sash and hem retain their
drawn motifs. Both tops were worn with the skirt on stock Robert in OpenMW
0.51. Compared the cloth at torso, waist and skirt height and at full length.
[Matched fabric details](../assets/character_visuals/zainab_moranar_robert/woven_cloth_openmw.jpg).

2026-11-30 · IMPLEMENTED / TESTED in OpenMW 0.51. The loose linen shirt has
long soft folds at the sides. Short gathers meet the sash of the brick tunic.
Broader vertical folds taper at different heights on the teal skirt. Separate
UV regions keep the original sleeve and waistband fabrics in both worn
combinations. Compared each main fabric close up and both combinations at
playing distance. [In-game comparison](../assets/character_visuals/zainab_moranar_robert/cloth_drape_openmw.jpg).

2026-11-30 · FIXED / TESTED. The linen shirt and brick tunic have separate
front and back UV panels from the upper chest to the collar. The weave follows
the length of the shoulder surface. On the upper back above z=110 the
90th-percentile directional stretch ratio fell from 7.56 to 1.14 on the linen
and from 6.12 to 1.14 on the brick cloth. The shared blouse in both worn
models has identical geometry, skin and UVs. Checked both tops from the
rear and front in OpenMW 0.51 and reopened the packed Blender source.
[Shoulders before and after](../assets/character_visuals/zainab_moranar_robert/shoulder_weave_openmw.jpg).

2026-12-01 · FIXED / TESTED in OpenMW 0.51. The unbelted light shirt now
has low, shallow folds at the sides and short folds near its hem. The broad
vertical highlights reaching toward the armholes were replaced in the linen
colour and normal maps shared by both tops. Compared the light shirt with
the Erabenimsun shirt in the same daylight and pose and checked the result
from both sides, the rear, in a walking pose and beneath the red tunic.
[Matched linen folds](../assets/character_visuals/zainab_moranar_robert/low_folds_openmw.jpg).

The front diamond panel is now a short woven inset cut into the wrap tunic
immediately below the sash. It carries one complete lozenge with its selvedge.
The inset meets the surrounding cloth along common positions with the same
weights on either side. The original long, plain rear panel remains a free
layer. Compared the old and new fronts in standing, crouch idle and four
phases each of forward crouch-walking and running with bare legs, then with
the skirt in one pose of each movement.
[Front panel in motion](../assets/character_visuals/zainab_moranar_robert/front_facing_openmw.jpg).

## Erabenimsun camp work clothes — 2026-11-25

### Erabenimsun workwear on stock Robert

2026-12-05 · IMPLEMENTED / TESTED offline. The shirt has two overlapping front panels. A full-width upper front runs from the side of the collar across the chest and tucks beneath the rust sash. The lower front continues underneath. The free edge has a rounded turn and a narrow return of linen on its reverse. The stepped embroidery and running stitch follow the fold on the upper panel. The shirt colour and normal atlases, worn NIF and both Blender scenes contain this construction. In 79 sampled Robert poses, the folded chest edge cleared the lower panel in the exposed chest region, the upper panel cleared the sash, and 168 coincident attachment vertices stayed together. The native OpenMW reader accepted the NIF. Daylight and moving-camera inspection in OpenMW is pending. [Previous cut, revised cut and plain linen](../assets/character_visuals/erabenimsun_moranar_robert/workshirt_wrap_front.jpg).

The front hem has an even-width woven band and a turned lower margin. The rust sash has a shaped short fold over its long end, a finished reverse and a continuous turn at the free edge. [Earlier hem and sash fitting](../assets/character_visuals/erabenimsun_moranar_robert/workshirt_overlap_fit.jpg).

2026-11-28 · IMPLEMENTED. The playable shirt uses the torso and sleeves of
NioLiv's `NL_coat.nif` in Moranar's conversion. The trousers use
`NL_tights.nif` from the same collection. Both were cut and weighted on
the stock female Robert 0.3 mannequin with its underwear. The shirt has a
short sleeve, a crossover facing and a rust sash with a hanging side panel.
The trousers have separate legs, folds above the turned cuffs and a small
knee repair. The sash belongs to the shirt. Both pieces use ordinary shirt
and pants slots. The RU and EN records ship with the main Requiem addons.
Use `lua rqclothes` for the fitting kit.
[Editable Blender scene with eight poses](../assets/character_visuals/erabenimsun_moranar_robert/erabenimsun_workwear.blend).

TESTED. A female OpenMW 0.51 player received all four items through the
console command, equipped trousers and shirt together, switched to an
Ahemmusa dress and back to the workwear. The fitting scene compared two
female Dunmer of the same build in underwear and in the workwear, including
standing front, side and rear views, T-pose, walk, run, sprint, crouch-walk
and the chair animation.
[Concept and game views](../assets/character_visuals/erabenimsun_moranar_robert/workwear.jpg) ·
[Body comparison and T-pose](../assets/character_visuals/erabenimsun_moranar_robert/body_fit.jpg).

The rust sash gathers the tunic gently. The back and sides taper gradually
from the ribs and ease out over the covered waistband. In the rest mesh,
96 radial samples halfway up the sash (z=87.4) gave a median distance
from skin to outer sash of 2.19 game units on the original, 0.87 on the
tight trial and 1.63 in the game version. At z=88 the torso is 15.77 units
wide and the tunic is 17.71. At z=73 the torso is 23.23, trousers 26.29
and tunic 29.35. Both sleeve openings are about 17% larger in circumference
than the original Robert cut. The shirt, trousers and rust wrap have slightly
darker textile maps in Blender and OpenMW.
[Rear and side comparison of the two sash fittings](../assets/character_visuals/erabenimsun_moranar_robert/waist_sleeves.jpg).

TESTED in eight sampled Blender poses. The T-pose cleared the mannequin,
underwear and the overlap between the two garments. Standing and walking
cleared at the waist. Some inner sleeve contact persists with the arms
lowered or folded in front, especially on the bench. Deep hip flexion
can still bring the shirt hem, trousers and thigh together.

2026-11-29 · FIXED / TESTED. The shirt now uses surface-length fabric
panels over the shoulders and back, with separate sleeve mapping. The
collar and sleeve hems carry a narrow stitched binding. The rust belt's
weave follows its measured circumference and the depth of its folds.
In the same upper-shoulder sample as the Ahemmusa check, the
90th-percentile directional scale ratio fell from 5.13 to 1.16.
Over the main sash it fell from 1.84 to 1.27. Compared the worn shirt
before and after from the same OpenMW 0.51 cameras, including the rear
three-quarter shoulder and waist. The packed workwear scene includes the
revised mapping. Native triangle positions, normals and weights match the
prior fitting per corner.
[Rear shoulder and sash comparison](../assets/character_visuals/erabenimsun_moranar_robert/shoulder_sash_openmw.jpg).

2026-11-29 · FIXED / TESTED. Reworked the mottled surface of the work
shirt, trousers and rust sash with short, irregular fibres. The binding,
patch stitches and painted folds retain their original placement. Compared
front, rear, waist, trousers and full-length idle views in OpenMW 0.51.
[Matched workwear details](../assets/character_visuals/erabenimsun_moranar_robert/woven_cloth_openmw.jpg).

2026-11-29 · FIXED / TESTED. The shirt back bridges the groove along the
spine. The panel below the bust falls towards the sash with shallow local
gathers. The diagonal facing follows the revised surface, and the torso
atlas softens the former horizontal bands of shadow. Checked the changed
area against the body, underwear, trousers and sash in eight Blender poses.
OpenMW 0.51 checks cover the standing front, side and back and sampled
walking and running poses. [Front and back comparison](../assets/character_visuals/erabenimsun_moranar_robert/waist_folds_openmw.jpg).

2026-11-30 · IMPLEMENTED / TESTED in OpenMW 0.51. The shirt's diffuse
texture has two shallow gathers above the sash knot and one quieter fold
on the opposite side. They taper across the front panel. The packed Blender
texture matches the game texture before DDS compression. Compared both
sides and the front in idle, the shirt at playing distance, and one frame
of walking. [Before and after in OpenMW](../assets/character_visuals/erabenimsun_moranar_robert/painted_gathers_openmw.jpg).

2026-11-30 · IMPLEMENTED / TESTED in OpenMW 0.51. Two asymmetric folds
cross the lower back. The longer fold runs towards the knot. Short, mostly
vertical gathers rise from the upper edge of the sash and fade across the
waist. All are painted into the torso diffuse texture. Compared the standing
front, back, three-quarter and knot-side views, the rear at playing distance
and one walking pose. [Back and waist comparison](../assets/character_visuals/erabenimsun_moranar_robert/back_waist_gathers_openmw.jpg).

2026-11-30 · IMPLEMENTED / TESTED in OpenMW 0.51. The work trousers have
short gathers above the turned cuffs and shallow creases behind the knees.
Compared front, rear and full-length standing views and one phase of walking.
[Trouser cuff comparison](../assets/character_visuals/erabenimsun_moranar_robert/cloth_drape_openmw.jpg).

2026-12-01 · FIXED / TESTED. The sleeve and upper back share the base
cloth tone. A small recess directly under each arm retains up to 4.2%
painted darkening in the source diffuse. The existing surface and vertex
normals supply the broad change in lighting as the arm moves. Compared
the same idle pose facing into and away from daylight in OpenMW 0.51,
and checked rear, oblique, front, walking and arms-out views in the fitting room.
[Armholes in daylight and in T-pose](../assets/character_visuals/erabenimsun_moranar_robert/armhole_tone_openmw.jpg).

### Earlier V18 fitting

IMPLEMENTED / 3D DRAFT on the ordinary female Robert fitting mannequin. The
[camp drawing](../assets/character_visuals/ashlander_camp_women_v1/erabenimsun.png)
became two wearable pieces. The short-sleeved crossover shirt has a tied
collar, a woven facing and a rust waist cloth that opens into a side apron.
The separate trousers have a sewn rise, tapered mid-calf hems and one
stitched repair on the right knee. The opt-in fitting supplies both items
in RU and EN. NPC wardrobe assignment remains open.
[Drawing and front/rear fitting](../assets/character_visuals/erabenimsun_work_clothes_v1/fitting.jpg) ·
[Blender, GLB and OpenMW fitting instructions](../assets/character_visuals/erabenimsun_work_clothes_v1/README.md).

TESTED in Blender in standing, stride, wide-stride and seated poses, including
skin weights, seams and body intersections. TESTED in a private OpenMW 0.51
profile on a female Dunmer with the shirt and trousers equipped together
in their respective slots during idle and ordinary running. The underarm
and deep hip flexion still show [fit limits](../KNOWN_ISSUES.md#ashlander-female-camp-clothing-concepts--2026-11-17).
Sprinting and sitting on furniture in OpenMW are UNTESTED for this outfit.

### Waist and hip fit on the playable body

DECIDED. Fit Ashlander clothing to the underlying playable body and its worn
layers first. Use the camp drawings for the cut, textiles and ornament.
IMPLEMENTED on the Erabenimsun set. The upper trousers follow the V18 linen
wrap, with room at its left knot. The shirt hem and sash follow the clothed
hips, with ease across the front crease for bending. In the standing source,
the sash width at z=88 went from 24.02 to 21.33 native units (body 15.85).
At z=74 the shirt went from 34.40 to 30.31 (body with linen 26.73).
These are left-to-right section widths. The Blender scene keeps the first cut
under the `Original waist and hip fit` property.

TESTED in OpenMW 0.51 on the same female Dunmer, fixed idle phase, position,
camera and lighting for each comparison. The same actor wore the shirt and
trousers together during ordinary running. In Blender the standing waist and hips clear the
body and linen. The shirt hem, trousers and hanging apron clear each other
in the standing pose and both sampled strides. The seated sample still has
intersections at the lap. [Matched front, side and rear game views](../assets/character_visuals/erabenimsun_work_clothes_v1/waist_fit.jpg).

### Erabenimsun shirt in profile and T-pose

2026-12-05 · IMPLEMENTED. The work shirt has a low stand collar with a small central notch above the tie. The upper edge rises gradually toward the nape. Its sewn lower edge follows the shirt neckline. TESTED offline on Robert in 79 sampled poses for upper-rim vertex clearance. [Concept and three matched views](../assets/character_visuals/erabenimsun_moranar_robert/workshirt_collar_fit.jpg).

2D DRAFT. The front/rear camp drawing was extended with a left idle profile
and front/left views of the same T-pose. TESTED the current game shirt
against the female Dunmer body with V18 linen in those poses. In the T-pose
the shirt is 22.37 native units wide just above the sash (body 15.14 at
z=94) and 26.73 at the chest (body 22.76 at z=105). At the hips the hem is
30.31 across over the 28.76-wide trousered figure at z=74. In profile the
shirt bridges the space below the bust down to the sash. The drawing gathers
the fabric into folds there. [Paired views and the in-game body outline](../assets/character_visuals/erabenimsun_work_clothes_v1/pose_study/comparison.jpg).

## Ashlander women / camp clothing concepts — 2026-11-17

DECIDED scope: begin female Ashlander clothing from selected Body3 references,
for everyday camp life rather than expedition equipment. Barefoot study figures
represent this context; no general NPC-footwear removal rule is approved.
IMPLEMENTED / 2D DRAFT: [four related front/rear tribal directions and prompts](../assets/character_visuals/ashlander_camp_women_v1/README.md):
Urshilaku grey wrap tunic/yoke/skirt, Ahemmusa light sleeveless dress/hip cloth,
Zainab patterned over-tunic/skirt, Erabenimsun work shirt/cropped trousers.
Cuts, colors and woven motifs remain unapproved artistic proposals, not canonical
uniforms or established clan symbols. All depict ordinary camp clothes; status,
occupation, ceremonial and male variants remain open. Visual QA covers eight
figures/captions/coverage/bare feet and distinct silhouettes. Sitting/movement,
seam/overlap construction and native fit are UNTESTED. No existing art, body,
NPC equipment, native resource or installed-game changes.

## Starter prisoner clothing concepts — 2026-11-17

DECIDED scope: explore drawn clothing for the arriving starting prisoner on
selected Body3. IMPLEMENTED / 2D DRAFT: [three front/rear alternatives and prompts](../assets/character_visuals/starter_prisoner_clothing_v1/README.md):
А plain linen shirt/brown trousers/bare feet, Б faded blue tunic/cord/sandals,
В repaired layered shirts/dark trousers/low shoes. Cheap civilian construction
and restrained wear are proposals, not selected cuts/materials or game records.
No variant is approved. Visual QA covers six full figures, captions, coverage
and distinct silhouettes; exact native fit/animation remain UNTESTED. No 3D,
existing body/underwear/armor reference, starting equipment or game changes.

## Fantasy underwear concepts — 2026-11-17

DECIDED scope: drawn working references should eventually use fantasy-compatible
underwear rather than modern sportswear. The user requests several choices and
clarifies simple linen hip WRAPPINGS, like the chest wrap, instead of sewn
braies/shorts. DECIDED: variant А, plain chest and hip wraps in opaque ecru linen.
IMPLEMENTED / 2D DRAFT: [selected А four-view sheet and Б/В/Г alternatives](../assets/character_visuals/body3_underwear_wraps_v1/README.md)
and the [current color body turnaround](../assets/character_visuals/body3_b4_reference_v1/color/body_turnaround.png).
Visual QA checks four full-body angles, captions, coverage and hip-wrap silhouette.
KNOWN ISSUE: the eight-panel detail edit was rejected by image_gen; the old
color detail sheet remains an anatomy reference with outdated athletic garments.
No body geometry, armor, native resource, texture or game changes; possible
later in-game underwear is not yet approved implementation. Exact garment fit
and historical authenticity are not established by these drawings.

## Golden Saint concepts — 2026-11-17

DECIDED direction only: the user requests Golden Saint 2D concepts sharing the
Dark Seducer's armor family, with mainly plate-contour and palette differences.
IMPLEMENTED / 2D DRAFT: [ЗС-А/Б/В front/rear sheets and exact prompts](../assets/character_visuals/golden_saint_concepts_v1/README.md).
А proposes rounded/solar forms with gold/burgundy, Б cleaner faceted plates with
champagne-gold/ivory, В upward leaf/ray edges with gold/deep blue. All retain a
qualitative Body3 and similar cropped cuirass/shoulder/skirt/bracer/shin layout.
Golden skin/hair, helm crest, detailed coverage/ornaments and palettes are draft
choices, not final approvals. No variant is selected; existing Б4/body assets
and creature records are unchanged. Visual QA checks six complete figures,
labels/palette/coverage and shared style only. Native fit/skin/animation are
UNTESTED; no Golden Saint 3D model or game replacement was implemented here.

DECIDED follow-up: Golden Saint skirt fabric is ivory / слоновая кость. This
selects cloth color only, not the ЗС-Б shape. IMPLEMENTED / 2D DRAFT: [three new
ЗС-Г/Д/Е front/rear variants](../assets/character_visuals/golden_saint_concepts_v2_ivory/README.md)
explore smooth arcs/minimal ornament, short overlapping lamellae and clear
beveled facets. All keep ivory cloth and a related Б4-family silhouette/body.
Visual QA checks six complete figures, ivory actual cloth, labels and distinct
plate contours; no metric/skin/native acceptance. No plate variant is selected,
and no existing 3D, runtime resources or creature records are changed.

DECIDED follow-up: explore plate shapes resembling the supplied Oblivion Golden
Saint reference; chest must be completely covered by opaque metal up to the
collar, without a neckline opening. Ivory cloth remains. IMPLEMENTED / 2D DRAFT:
[ЗС-Ж front/side/rear sheet](../assets/character_visuals/golden_saint_concepts_v3_oblivion/README.md)
uses elongated convex leaf pauldrons, foliate relief and a fluted helmet within
the existing open-abdomen/open-back family. The initial open-neckline drawing
is superseded and retained only as edit provenance. Visual QA checks three
complete views and closed upper-chest coverage; exact construction, native fit
and motion remain UNTESTED. No final plate selection or 3D/game changes.

DECIDED follow-up: the user accepts [ЗС-Ж1](../assets/character_visuals/golden_saint_concepts_v3_oblivion/golden_saint_g1_helmet.png)
as the current working Golden Saint concept, retaining the closed metal chest
and ivory skirt. The reference-like ribbed helmet/tall side fins are rejected;
the accepted replacement uses a compact open-face bowl, shaped brow, low median
ridge and short swept-back temple plates. IMPLEMENTED / 2D DRAFT: three-view
sheet and exact helmet-edit prompt. This supersedes the unselected working
concept status above, not native acceptance: exact 3D fit/skin/motion remain
UNTESTED. No body/armor geometry, runtime resources or game changes.

DECIDED final concept-stage follow-up: the user considers the Golden Saint
concept complete and parks ЗС-Ж1 for future modeling. Do not continue redesigning
it without a new request. This closes 2D exploration only, not native acceptance.

## Almalexia concept research — 2026-11-17

DECIDED scope: inspect original Tribunal and Better Almalexia appearance and
propose a drawn design. IMPLEMENTED / 2D DRAFT: [А1 front/rear and two head studies](../assets/character_visuals/almalexia_concepts_v1/README.md).
Original-model and Plangkye Better Almalexia reference images were directly
viewed; URLs/credits/hashes and the exact built-in image_gen prompt are archived.
Nexus/UESP page access returned403; no mod package was downloaded or altered.

А1 proposes recognizable golden skin, red braided hair, indigo markings, swept
crescent pauldrons and anatomical-right-arm armor, with a connected cropped
cuirass, mature face, saffron/ivory long drapery, dark green-bronze/gold metal
and removable battle mask. Body3 drawing supplies qualitative proportions only.
All Almalexia design choices remain unapproved proposals. Visual QA checks two
complete figures, right-arm consistency, portraits/mask, coverage and captions;
exact tattoo mapping, mask/cloth/hair construction, 3D fit/skin/motion are
UNTESTED. No model, native resources, creature/quest records, installed assets,
balance, save changes or dependency edits.

User identified inconsistent skirt construction between А1 front/rear drawings.
IMPLEMENTED / 2D DRAFT correction: [А2, matching layers plus side view](../assets/character_visuals/almalexia_concepts_v1/almalexia_a2_skirt.png)
shows long ivory front/rear centers, shorter gold center overlays, gathered hip
drapes and matching lateral openings. Left-side view makes panel placement
inspectable; other armor/portraits retained. А1 is historical for the skirt.
Visual QA compares the three drawn projections only; precise pattern/fold/width
geometry and native fit/motion remain UNTESTED. No Almalexia design approval or
3D/game changes.


## Иконки и наземные модели одежды

2026-12-06 · IMPLEMENTED. У всех 45 предметов одежды Requiem с собственным кроем, включая дорожный платок в слоте шлема, есть индивидуальная иконка и отдельная статическая модель. В основном, русском и английском дополнениях используются одни и те же ресурсы. Обе версии платья Ахеммуза, одежда лагерей, ритуальные мантии, дорожные комплекты и повседневные юбки Хлаалу и Телванни получили 24 наземные модели. Для 12 вещей вместо стандартных значков сделаны прозрачные иконки 64 × 64 по моделям надетых вещей. [Иконки и наземные модели всех 24 вещей](../assets/character_visuals/clothing_review/clothing_ground_items.jpg).

Ткань сложена с учётом длины и кроя. Используются материалы надетой вещи, включая пояс, вышивку и обтачки. Платок сложен набок, дорожные башмаки и сапоги стоят пустой парой на подошвах. У каждой новой модели есть упрощённая коллизия для выбора предмета, у обуви она повторяет каждую сторону пары. Источник геометрии иконок и моделей — текущие игровые BODY NIF. Сборка записей берёт пути к предметным моделям и иконкам из каталога соответствующей надетой вещи.

TESTED вне игры. Сверены ссылки трёх дополнений, читаемость DDS и альфа-канал, материалы, опора и габариты коллизий новых моделей. Все 45 предметных моделей прочитаны штатным `niftest` OpenMW 0.51.0. Пользователь подтвердил открытие осмотра в игре и показал дефект изнанки дорожной туники Грейзленда. Выбрасывание на разные поверхности и подбор остаются UNTESTED.

2026-12-06 · IMPLEMENTED. При укладке сложенной вещи на опору вся модель сдвигается на высоту нижней точки. Прежнее выравнивание отдельных вершин совмещало слои на уровне пола. При повороте изнанкой к камере это разрывало узор каймы и давало крапинки на стыках ткани и пояса. Исправлены все 21 сложенная тканевая модель. TESTED вне игры на готовых NIF: проверка наложения граней в плоскости опоры воспроизвела дефект на 21 прежней модели и прошла на 21 новой. Сверены ракурсы сверху, снизу и сбоку, модели прочитаны штатным `niftest`. UNTESTED в игровом окне осмотра после исправления. [Туника до и после в двух ракурсах](../assets/character_visuals/clothing_review/ground_tunic_layers.jpg).

## Парчовые туфли к торжественному платью Телванни

DECIDED / IMPLEMENTED. Основа парчовых туфель Телванни (`req_tel_court_slippers`) — колодка парадной обуви Редорана. Пятка, каблук и подъём сохраняют её форму. Перед сужен по поперечным сечениям парадных туфель Хлаалу, а от шва мыска к кончику закруглён по четвёртому виду сверху. Для свободной посадки пальцев длина пары увеличена примерно на 6 %. Кожа, подкладка, лист, рант и подошва подогнаны вместе. На расстоянии 8 % длины от кончика ширина прежней модели составляла 28,0 % полной длины, парадной пары Хлаалу — 24,2 %, новой модели — 17,4 %, концепта — 17,2 %. [Сравнение мысков при одинаковой длине](../assets/character_visuals/telvanni_noblewomen_v1/court_slippers_hlaalu_toe.jpg) · [Предыдущий этап работы с редоранской колодкой](../assets/character_visuals/telvanni_noblewomen_v1/court_slippers_redoran_last.jpg).

Крой задан [вариантом 4 сверху](../../generated_images/exec-82eb5e48-f055-42fc-a10e-c22979fa11b4.png) и [уточнённым внутренним профилем](../../generated_images/telvanni_gala_medial_top_v4.png). Под поперечной кожаной перемычкой проходит сквозной каплевидный вырез с прошитой кромкой. Широкий вышитый лист идёт от наружной оправы по диагонали к внутреннему концу шва мыска. На внутренней стороне видны кончик листа, узкий бирюзовый кант и каштановая парча. Подкладка, кромка и верх привязаны к стопе по одному контуру. Пересобраны обе модели NIF, инвентарная иконка и сцена Blender. Парча и отделка получили обновлённые карты цвета и нормалей. [Вид сверху рядом с концептом](../assets/character_visuals/telvanni_noblewomen_v1/court_slippers_top_comparison.jpg) · [Наружный и внутренний бока](../assets/character_visuals/telvanni_noblewomen_v1/court_slippers.jpg).

TESTED вне движка. На мужском и женском теле Robert проверено по 43 позы. Женская пара проверена с торжественным платьем, тремя парами брюк и юбкой в пяти позах, включая шаг и посадку. [Примерка с платьем](../assets/character_visuals/telvanni_noblewomen_v1/court_slippers_fitting.jpg) · [Сцена Blender](../assets/character_visuals/clothing_review/Парчовые_туфли_Телванни.blend). TESTED в OpenMW 0.51.0 на женском Robert. Осмотрены оба мыска и край подола в стойке и сидячей позе с платьем Телванни, фаза шага со штанами Грейзленда и обувь после снятия одежды. Сверены свет на парче и коже и вид шва с обеих сторон. [Шесть игровых ракурсов](../assets/character_visuals/telvanni_noblewomen_v1/court_slippers_openmw.jpg). Мужская примерка в игре и непрерывные переходы между позами остаются UNTESTED.
