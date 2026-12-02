# Character visuals / Requiem Visuals

## Active body for clothing — 2026-11-28

DECIDED / IMPLEMENTED. The game and launcher profiles select the original
Robert’s Bodies 0.3 for ordinary characters. The eight female humanoid races
use Robert’s own body and underwear in first and third person. The V18 frame
and linen wrap remain available as an optional visual replacer. The separate
Breton head preview can be enabled alongside stock Robert.

## Mixed clothing sets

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
[Mabrigash wrap tunic](#mabrigash-wrap-tunic) shares one atlas across its wool,
binding, sash and clasp. The ten fitting items use 29 textile normal maps.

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

## Hlaalu ordinary townswomen — 2026-11-17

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

## Redoran noblewomen — 2026-11-17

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
