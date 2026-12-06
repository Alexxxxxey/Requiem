## 2026-12-04 — Robes replace shirts, pants and skirts — DECIDED

Equipping any native robe removes the shirt, pants and skirt (including a
dress), in addition to the existing body armor exclusions. Choosing a
conflicting garment afterwards removes the robe. Displaced items stay in the
inventory until equipped again. The same rules apply to the player and NPCs.
[Equipment rules](DESIGN/ITEMS.md#robes-replace-cuirass-pauldrons-and-greaves--2026-10-20).

## 2026-12-06 — Обычные и безупречные драгоценные камни

Для 12 выбранных видов приняты две отдельные модели и иконки. Обычный камень сохраняет прежний ID. У безупречного собственный ID, а при измельчении получается тот же порошок. Кольца отложены. Стартовые настройки для проверки в игре — 10% безупречных среди найденных камней каждого вида и двойная базовая цена. [Кузница](DESIGN/CRAFTING.md#ювелирные-камни--2026-12-06).

## 2026-12-02 — Skirts and pants replace each other — DECIDED

Equipping any skirt takes off pants and equipping pants takes off the skirt.
The most recently chosen item stays equipped. A shirt or tunic can be worn
with either. Every item classified as Dress replaces shirt, skirt, pants and
robe under the existing whole-outfit rule. Displaced items stay in the
inventory. [Equipment rules](DESIGN/ITEMS.md#dresses--2026-11-28) ·
[Mixed-set fitting](DESIGN/CHARACTER_VISUALS.md#mixed-clothing-sets).

## 2026-12-01 — Normal maps for Requiem clothing — DECIDED

Ship tangent-space normal maps with every new or reworked Requiem garment.
Give the fabric, bindings and other owned textile surfaces relief appropriate
to their construction. The soft Erabenimsun shirt fitting sets the reference
strength for shallow folds. Review the worn garment in OpenMW at close range
and at playing distance. [Material standard and examples](DESIGN/CHARACTER_VISUALS.md#normal-maps-for-worn-clothing).

## 2026-11-28 — Preserve the approved clothing silhouette in motion fitting — DECIDED

Use the approved standing cut and proportions as the reference for clothing.
When a limb breaks through only in particular animations, work on that motion or
on deformation that preserves the resting shape. Record residual contact when
a substantial permanent change to the garment would be needed. Both Ahemmusa
variants use their pre-stride concept hem.
[Restored profile and motion checks](DESIGN/CHARACTER_VISUALS.md#forward-sprint-and-sneak-in-a-dress).

## 2026-11-28 — Stock Robert and the Dress clothing category — DECIDED

Use the original Robert’s Bodies in the active profile. Keep the customized
frame as an optional fitting. Ahemmusa dresses are ordinary, non-enchantable
clothing. Dress / Платье replaces shirt, pants and skirt in one equip action
and is mutually exclusive with a robe. [Item rules](DESIGN/ITEMS.md#dresses--2026-11-28).

## 2026-11-25 — Fit the back of the tied wrap to the seat — DECIDED

The cloth should follow the curve of the seat in profile, with one smooth
crest and a little ease at the hem. Keep the diagonal pull towards the
left-hip tie, the V17 front overlap and the existing hem height.
[Side view against the body contour](assets/bodies/female_fit_v1/robert_rear_wrap_v18/native/marked_detail.jpg).

## 2026-11-25 — Reduce the folds across the front of the tied wrap — DECIDED

Flatten the remaining ridge along the front diagonal and the transverse
fold on the exposed underpanel. Preserve the short hem, the gathering at
the left hip and the V16 side and rear silhouette.
[Front comparison](assets/bodies/female_fit_v1/robert_front_wrap_v17/README.md).

## 2026-11-25 — Soften the silhouette of the tied linen wrap — DECIDED

Keep the diagonal front edge and the small left-hip knot from concept A.
Let the gathering fade away from the knot. The opposite hip should have a
smooth outline in front and rear views, and the diagonal edge should pass
smoothly over the two lower panels. Keep their independent leg movement.
[Fold comparison](assets/bodies/female_fit_v1/robert_refined_wrap_v16/README.md).

## 2026-11-25 — Tie the short linen wrap as in concept A — DECIDED

The diagonal front edge and the folds on the back gather at the wearer's left
hip. Use the small fabric knot and two unequal ends from the selected drawing.
Keep the length and fitted underpanels of V14 on the ordinary Robert bodies.
[Original four-view concept](assets/character_visuals/body3_underwear_wraps_v1/simple_wraps_a.png).

## 2026-11-25 — Ship the V14 short wrap in Requiem Visuals — DECIDED

The user selected the fitted V14 seen in OpenMW for the mod. Ship its two
linen panels over the seven V9 underwear pieces on all eight ordinary
female humanoid races supported by the existing BODY replacer. Keep the
close V13 cut and the fitted `common_skirt_01` weights from the V14 preview.
This supersedes the earlier V9-only delivery and V14 trial status.
[Model and motion limits](assets/bodies/female_fit_v1/robert_short_wrap_v14/README.md).

## 2026-11-25 — Use an original Morrowind skirt as a skinning reference — DECIDED

Use the worn Bethesda skirt mesh referenced by a base-game clothing BODY
as a source of vertex weights for the short wrap. Keep V13's cloth cut
and fit. Align the donor rig to the target and compare the result on the
same walk, chair and bed poses before selecting the trial binding.
The source ESM and BSA are read-only.
[Weight transfer and comparisons](assets/bodies/female_fit_v1/robert_short_wrap_v14/README.md).

## 2026-11-25 — Closer fit for the short linen wrap — DECIDED

The user wants the outer linen closer to the body. Bring both V12 panels in
over the hips and upper thighs at their current length. Keep the front and
back overlap, the waistband and the seven V9 underwear pieces. Make V13
available as a fitting on the ordinary Robert frame. V9 is the selected
Visuals delivery.
[Fitting and motion checks](assets/bodies/female_fit_v1/robert_short_wrap_v13/README.md).

## 2026-11-25 — Short linen wrap with independent hip panels — DECIDED / IMPLEMENTED TRIAL

The user reopens the short outer-wrap experiment and then requests a slightly
longer hem. Keep the selected V9 underwear as the base for the new fitting.
V12 wraps one panel around each hip with a front and rear overlap. Lower both
hems by 1.5 native units from the first V12 fitting. Keep the model as a
separate trial while the side-sleep folds still intersect the body.
[Model and pose comparisons](assets/bodies/female_fit_v1/robert_short_wrap_v12/README.md).

## 2026-11-22 — Shorten Kwama warrior post-attack wait — DECIDED / IMPLEMENTED

User clarifies that the reported twitch is standing and turning the head for
1–2s after a hit, and explicitly selects shortening the pause. Set the shared
warrior minimum START interval2→1.3s for all3 sources; TEST / NOT FINAL. Preserve
windup/strike/recovery0.42/0.18/0.50s, leaving about0.2s nominal idle after the
return motion instead of0.9s. Keep existing readiness/stand-off/Hit owners,
reach, damage and poison. No head/idle animation changes or worker retuning.
[Current contract](DESIGN/NPC_AI.md#kwama-workers-warriors-and-queens--2026-11-16-design).

## 2026-11-22 — Gate Kwama attack input with existing cadence — DECIDED / IMPLEMENTED

After the user's post-attack twitch report, the stand-off producer must wait for
the current `animal_combat` cooldown and recovery playback before sending native
attack input. Expose a read-only Combat readiness bridge; preserve the same
movement lease while waiting. Animation veto remains a final guard, not the
input scheduler. No independent timer, balance change or save migration.
[Contract and acceptance](DESIGN/NPC_AI.md#kwama-workers-warriors-and-queens--2026-11-16-design).

## 2026-11-22 — Reduce Kwama warrior spacing — DECIDED / IMPLEMENTED

The user's follow-up screenshot rejects the November17 warrior range as too
large. Reduce all3 exact warriors' START/Hit/closing surface gaps96/112/88 to
64/80/56; TEST / NOT FINAL. Keep the existing native stand-off adapter and fresh
Hit geometry, phases/cadence, damage, venom and pursuit. No new behaviour,
state, record or migration. [Current contract](DESIGN/NPC_AI.md#kwama-workers-warriors-and-queens--2026-11-16-design).

## 2026-11-21 — Return to V9 linen strips — DECIDED / IMPLEMENTED

The user rejects the outer-wrap experiments and requests returning to the
version before their motion defects. Select V9: the complete opaque lower
base with three soft actual strips, without the V10/V11 exterior panels.
V9 was never replaced in production; retain its exact existing delivery.
V10/V11 are REJECTED / HISTORICAL, not pending candidates for activation.
Keep their evidence only. Body/rig/textures/FP/addon/gameplay remain unchanged.
[Selected model and verification](assets/bodies/female_fit_v1/robert_compact_linen_v9/README.md).

## 2026-11-21 — Shorter exterior wrap V11 — DECIDED / IMPLEMENTED TRIAL

At the user's request, shorten only the two V10 outer panels by2.8 native
units: front/back hem72.25/71.45. Retain all V9 underneath, body/rig/textures
and existing binding. This is a separate length trial. Motion intersections
remain; keep production V9 active. [Comparison and limits](assets/bodies/female_fit_v1/robert_short_wrap_v11/README.md).

## 2026-11-21 — Short outer wrap V10 trial — DECIDED / IMPLEMENTED / KNOWN ISSUE

The user approves trying a very short front/rear outer wrap with overlapping
open sides over the retained V9 underwear, to the marked hem. This permits
the short free-hem experiment only; all seven V9 pieces, body/rig/skin/UV/full
weights/DDS/FP/addon and external dependencies remain unchanged. Extend the
existing authoring/native owner, not gameplay or global skeletons.

The trial is built and reviewed. Closed geometry and preservation pass,
but sitting/bed flexion still makes the exterior sheet intersect the body;
native idle has small rear-hem spots. Do not activate it or label its motion
safe. Keep V9 installed and preserve the separate reproducible trial and
its failed-motion images. No new save/state/migration mechanism.
[Trial and exact scope](assets/bodies/female_fit_v1/robert_short_wrap_v10/README.md).

## 2026-11-21 — Softer actual linen strips V9 — DECIDED / IMPLEMENTED

The user approves refinement of V8: retain actual strips while softening
rims/shadows, varying widths/slants slightly and reducing layer spacing.
Keep the entire upper, opaque V7 pelvic base, body6158, rig/full skin weights,
all DDS/FP/BODY addon and gameplay exact. This extends the existing strip
owner with optional tapered thickness and a small smooth clearance transition;
opacity stays solid and rim walls stay closed. Keep nested layer offsets and
the Z77 lower cutoff. Centralize all art values in the V9 profile.

The first very thin rim trial lost the winding's readability and is rejected.
The chosen crown/rim thickness is0.040/0.020 over a0.12 native transition;
layer crowns sit at radial offsets0.030/0.085/0.140, with contact offsets
0.026/0.076/0.131. Preserve the previous closed-edge audit tolerance. Snap
microscopic cut endpoints within0.0003 native units and prune unused vertices
rather than keeping near-coincident clipping slivers. Full source barycentric
binding remains auditable. Existing profiles retain their previous behavior.
[Current evidence](assets/bodies/female_fit_v1/robert_compact_linen_v9/README.md).

## 2026-11-21 — Actual lower linen strips V8 — DECIDED / IMPLEMENTED

The user explicitly requests lower underwear built from actual strips, like
the chest. This supersedes V7's single-surface-only lower construction. Keep
the complete approved V7 opaque pelvic base and upper byte-exact; add three
separate closed-thickness strips with real overlap rims. Share the base's
full barycentric bone field across each strip's outer/inner/wall vertices.
Keep a compact fit and coverage beneath every lap; no free skirt or displaced
inner body shell. Robert6158 skin, UV, full weights, skeleton, all DDS/FP,
BODY registrations and gameplay remain unchanged. External sources are read-only.

Stop the lowest strip at native Z77, above the sensitive front hip fold:
the first trial extended to Z76.13 and flipped two facets in sampled bed rise.
That trial is rejected. All art values belong to the V8 profile. Current
verification/installation status is in CHARACTER_VISUALS and KNOWN_ISSUES.
[Current evidence](assets/bodies/female_fit_v1/robert_compact_linen_v8/README.md).

## 2026-11-21 — Softer linen windings and posterior upper follow V7 — DECIDED / IMPLEMENTED

The user approves broader, calmer lower laps, weave following the winding,
softer edges and correction of the upper band in bed poses. This explicitly
supersedes V6's upper freeze for the posterior binding/rest-cut refit only.
Keep frozen Robert6158 skin/UV/full weights/rig, anterior upper form/binding,
all DDS/FP/addon and gameplay exact. Restore posterior source arm/clavicle
follow through the existing binding owner, then re-fit the neutral-A top cut.
Keep the level A edge; T/raised follow the skin naturally.

Lower laps become parallel and broad rather than sharply crossing. Align
their cloth UVs and soften the waist/posterior leg edge in the same thin
paired surface. Retain the proven anterior leg rim and extreme side facets;
do not restore a loose skirt, displaced inner sheet or crossing strip.
V7 is the installed trial. Bounded offline checks TESTED; ordinary PLAYER
native standing PARTIAL TESTED. Native bed/full-profile motion and final
user acceptance remain UNTESTED.
[Current evidence](assets/bodies/female_fit_v1/robert_compact_linen_v7/README.md).

## 2026-11-21 — Stronger lower linen windings V6 — DECIDED / IMPLEMENTED

The user requests a clearer wrapped-cloth appearance, like the chest band.
Use two broad diagonal lap reliefs with opposing front slopes and small
parallel creases in the existing continuous lower surface. Increase local
refinement to smooth their edges; retain V5's taut rear, full coverage,
zero-separated face pairs and protected extreme leg-edge facets. Do not add
separate intersecting layers or restore a free skirt hem. The frozen body,
entire upper, linen DDS, FP and addon remain exact. Native appearance and
final user art acceptance are UNTESTED.
[V6 evidence](assets/bodies/female_fit_v1/robert_compact_linen_v6/README.md).

## 2026-11-21 — Linen V5 wrapped lower cloth and taut rear — DECIDED / IMPLEMENTED

The user wants the lower garment to read as wound cloth like the upper band,
with a little volume, and explicitly rejects tracing the rear cleft. Keep the
closed V4 waist/leg cut and thin paired construction. Add broad diagonal
raised folds/waist roll in the same surface; bridge the posterior cavity with
a smooth section envelope. Use an own continuous around-body cloth UV chart
with its seam on the left flank, retaining the exact linen DDS.

Body6158, all skin records/rig/skin UVs, the accepted V4 upper garment, FP,
addon and gameplay remain unchanged. Do not restore the skirt/free ends,
displaced inner shell or separate intersecting overlap strip. A taut rear
intentionally differs from skin-facet normals; assess actual cloth integrity
and visible coverage rather than requiring it to copy the body cleft.
V5 supersedes V4 as the installed art trial after bounded mesh/KF review.
Native OpenMW appearance and user acceptance remain UNTESTED.
[Current evidence](assets/bodies/female_fit_v1/robert_compact_linen_v5/README.md).

## 2026-11-21 — Linen V4 simple full-coverage lower garment — DECIDED / IMPLEMENTED

The user reports apparent one-sided transparency and broken skirt deformation
in bed poses, and explicitly rejects Robert's string-like underwear shape.
Replace the lower wrap, loose ends/knot and hidden liner with one close-fitting
opaque linen garment: broad sides, full front/rear/crotch coverage, waist and
two leg openings. Use a thin surface with coincident opposite-winding front/
back faces; no separately offset inner sheet or opening walls. The latter
reversed locally under skinning and produced a black self-shadowing cavity.
Derive its fit/weights from the
credited Robert/Moranar pelvic skin, never the high-cut source underwear.
This supersedes V1–V3's lower skirt design; retain frozen Robert6158 body,
native rig, all textures, first-person resources and addon.

Actual bed checks also found inherited upper-band exposure. Preserve the
accepted band style and neutral rear edge; restore anterior source arm-follow
and add a small front-edge coverage margin through the existing garment owner.
Keep shared native culling properties unchanged; the lower alone has explicit
paired faces. Do not change animations/body to hide the defect.
Separate actual-KF posed-mesh checks from native gameplay/art acceptance.
[Historical V4 evidence](assets/bodies/female_fit_v1/robert_compact_linen_v4/README.md).

## 2026-11-20 — Linen V3 closer fit and neutral rear edge — DECIDED / IMPLEMENTED

The user requests tighter underwear and a straighter rear chest band. Keep
Robert6158 skin/rig, V2 linen and ordinary arm-follow; change garment shape
only. Reduce chest clearance/thickness to0.18/0.04, upper hips0.14/0.045 and
layer offsets. Preserve lower-hem motion room with0.34 fading toward the
upper fit. Fit the static rear/side upper cut to neutral A (arms75 degrees),
then rebuild real sections/UVs/normals/weights. Target A rear Z104.8; allow
natural deformation in T/raised. A rigid posterior torso anchor was rejected:
it levels all poses but cuts raised-side skin. Do not restore it or require
all-pose horizontal cloth. No body, skeleton, animation or texture change.
[Current evidence](assets/bodies/female_fit_v1/robert_compact_linen_v3/README.md).

## 2026-11-20 — Linen concept-fit V2 — DECIDED / IMPLEMENTED

The user asks for closer fidelity to the selected А concept and marks the
placement: lower front chest edge, still lower rear edge under the scapulae,
and higher hips. Refine garment geometry and fabric texture only; retain
frozen Robert6158 skin/UV/weights/rig and prior skin/FP resources. The new
front/rear top targets are106.9/104.8 native Z; hip top83.0 with a slight
front dip. Preserve the short lower edge, hidden pelvic strip and small left
knot. Add soft gathered/diagonal folds, narrow crossing chest overlaps and
fine turned edges through optional fields in the existing garment owner.
Use a new owned matte ecru linen tile; the previous linen DDS alone may change.
This supersedes the V1 garment shape/texture, not the body or gameplay.
[Current evidence](assets/bodies/female_fit_v1/robert_compact_linen_v2/README.md).

## 2026-11-20 — Compact linen underwear on current Robert — DECIDED / IMPLEMENTED

The user explicitly requests the selected А linen concept in Requiem Visuals,
as compact as practical, changing underwear only. This supersedes retaining
source underwear in the minimal-frame trial; it does not approve another body
reconstruction. Replace only Chest1/Groin1 with own opaque ecru chest/hip wraps,
small anatomical-left knot and a hidden pelvic coverage strip. Reuse the
existing garment owner and owned linen tile; do not revive the failed body7.
Keep all15 skin geometry/UV/normal/weight records, original rig, all previous
skin/FP DDS, FP models, addon and gameplay unchanged. The cloth alone has new
topology/UV/weights. Native animation and final art acceptance remain UNTESTED.
[Current evidence](assets/bodies/female_fit_v1/robert_compact_linen_v1/README.md).

## 2026-11-20 — First-person hand texture comparisons/refinement — DECIDED / IMPLEMENTED

The user requests first-person cast/readied comparison poses and clearer nail
plates/phalange folds. Use actual FP geometry and shipped animation poses;
keep race/camera/light equal. Dedicated higher-density4K FP diffuse resources
are an implementation choice for this local trial, not a global4K body pack.
Retain all normalized UVs/mesh/weights/rig, shipped animations and V1 third-
person body/foot/cloth resources. Correct V1's mistaken nail-island identity;
real nails are separate mesh components, not finger pads. Native screenshots
and Blender authoring renders must remain explicitly distinguishable.
[Evidence and limits](assets/bodies/female_fit_v1/robert_hands_feet_v2/README.md).

## 2026-11-20 — Local Robert hand/foot texture detail — DECIDED / IMPLEMENTED

The user accepts only the proposed hand/foot quality improvement for the
current Visuals body. Refine those original-UV skin islands on the eight
ordinary female racial textures, including shared first-person hands. Preserve
racial palettes/broad lighting,2K/DXT1/mips, underwear, unrelated body areas,
all native geometry/UV/weights/rig/heads and external source packages. This
supersedes byte-identical skin delivery only within those local texture areas;
it does not approve an overall skin/cloth repaint,4K pack or other body change.
Use the existing optional Visuals builder and credited owned DDS paths.
Native/final art acceptance remains UNTESTED.
[Design/evidence](DESIGN/CHARACTER_VISUALS.md#robert-handsfeet-local-texture-refinement--2026-11-20).

## 2026-11-20 — Requiem Visuals ordinary female Robert replacer — DECIDED / IMPLEMENTED

The user requests a separate model-replacer mod and explicitly chooses the
existing optional Requiem Visuals component. Replace ordinary female bodies
with the approved minimal Robert shoulder/pelvis candidate6158, rather than
the discarded form7/surface8 experiment. This supersedes the earlier no-global-
replacement restriction for eight ordinary non-beast female races only.
Keep male/beast bodies, heads/hair, skeleton, weights, gameplay and existing
clothing/armor meshes unchanged. Source racial skin/underwear textures are
retained and credited, not replaced by the old lilac preview material.

The user explicitly authorizes deleting the failed experimental runtime body
and test race. Remove both test addons, old resource/metadata files and the
active test-addon registration; retain authoring studies and historical
evidence. One language-neutral RequiemVisuals.omwaddon supplies96 BODY
overrides and own resources, with Morrowind.esm as its only master. No RACE,
NPC/player override or runtime script is shipped. Enable after body mods in
the existing profile; no automatic sex/race change or old test-entity migration.
[Current component](../optional/requiem_visuals/README.md).

## 2026-11-17 — Optional Requiem Visuals and reusable female build3 — DECIDED

The user selects body build3 «Подтянутый» for the Dark Seducer and requires a
reusable body for other creatures, potentially NPCs later. Global NPC replacement
is not enabled/approved scope. Replacers belong in separate optional Requiem
Visuals, independently of core/UI/Cities. Keep body, materials and character
equipment separate; preserve the current skeleton for moderate volume changes.
The initial body is a credited Robert/Moranar derivative, retaining topology,
UVs and weights; do not claim from-scratch authorship. Keep the source read-only
and include its permission/credits notice with derived resources.

Body-first follow-up: the initial morph remained too close to Robert. Broaden
shoulders/pelvis and fill the waist toward the selected drawn silhouette before
further armor work. Compare actual 3D views at equal height; do not treat the
illustrations as measured projections. The unchanged native skeleton remains
the prototype contract; expanded native acceptance is still required.
Further follow-up: compare the whole figure, explicitly knees/calves and their
thigh/ankle transitions, not just shoulder/pelvic width. The calf field must not
vanish at the knee; also review arm/elbow volume against the same concept.
Continue with soft geometric anatomical landmarks while retaining the selected
build3 mass and native body contract. This does not approve a more muscular
build, a new head, a skeleton replacement or final art acceptance.
Next body-first refinement includes the lower neck/trapezius/deltoid transition.
The lower Neck part may change through the shared continuous field; keep its
upper head-attachment ring and coincident Chest/Neck seam exact. Keep bones,
hand/foot attachments and selected body mass; no armor refit is implied yet.
Further follow-up: soften the anterior arm/chest fold and correct the overly
raised/projected breast shape toward the accepted2D concept. Keep the shared
field across skin/overlapping underwear, selected frame, source cut and native
skeleton; this does not approve new underwear art or a different body build.

2026-11-18 superseding correction: after rejecting the bilateral sin² root lift
and subsequent local mesh fairing, the user requests removing breast volume
first, reviewing a correct ribcage, then constructing the breast shape anew
from the accepted concepts. Keep this first stage as an independent body study;
no new final breast or native installation is implied by the study. Retain
source topology/UV/weights/rig only while they permit a clean surface; do not
preserve the failed old contour merely for compatibility. The result remains
a credited Robert-derived body, not entirely original source topology.

Remove the misleading horizontal gray review band. Assess actual coordinates
with neutral materials and correct target normals. The new study uses direct
candidate geometry instead of deforming already-target normals through the
Robert Basis shape key. Source underwear is unchanged in the native body;
the study hides its upper layer for surface inspection only. No underwear
redesign is authorized. [Ribcage stage](assets/bodies/female_fit_v1/ribcage_study/README.md).

2026-11-18 whole-figure correction: the user approves proceeding with back,
waist, pelvis and leg corrections after reviewing the current mesh and the
Body3 T-pose drawing. Keep the zero-breast stage while refining this foundation;
compare actual T and relaxed-arm authoring views against the preserved previous
study. Selected build3 remains the target; the AI drawing is qualitative, not
calibrated anatomy. Keep this as a separate study until native export is
explicitly completed and checked. No source rig/UV/weights changes are made in
this pass; shoulder joint/weight fitting remains open. [Study2](assets/bodies/female_fit_v1/anatomy_study_v2/README.md).

2026-11-18 shoulder continuation: the user authorizes the next joint/armpit
stage after study2. Refit the owned derived shoulder skin weights when needed
for the chosen broader root, while retaining actual native skeleton/bind,
source UV/topology and original source-weight provenance. This supersedes
source-weight immutability as a current-study implementation condition only;
it does not authorize modifying Robert or other dependencies. Preserve rigid
arm/outer-support weights and coherent coincident points. Diagnose closed faces
before changing them; current62 fan faces remain present and uninset. Keep the
new result in a separate study3; native weight export must be implemented and
checked before any future game delivery. [Study3](assets/bodies/female_fit_v1/shoulder_study_v3/README.md).

2026-11-18 proportion follow-up: refine the waist using bounded common X-only
correction on the same owned study, without new breast volume/source changes.
Retain Y/Z, standard skeleton/bind, skin weights and hand/foot endpoints. A
broad old waist plateau makes five-row raster minimum heights unstable; use
actual sections and qualitative reference comparison. The user's question
about Robert anatomy does not approve a new skeleton: source/current spans
and pivots are identical. A drawn13% mismatch does not establish incorrect
source anatomy or a correct lengthening. Arms stay unchanged pending an
explicit derived-rig design choice and animation/grasp review.
[Study4 evidence](assets/bodies/female_fit_v1/proportion_study_v4/README.md).

2026-11-18 profile priority: new breast construction is deferred at the user's
explicit request until the profile foundation is reviewed. Compare actual
section depth separately from drawn posture/registration. Refine bare abdomen
and thigh depth modestly around existing centers, keeping X/Z, skeleton/binds,
weights, previous waist width and protected regions. Do not transfer a large
global drawing offset into torso geometry or use clothed silhouettes as bare
surface targets. [Study5](assets/bodies/female_fit_v1/profile_study_v5/README.md)
is a separate uninstalled study; no game delivery or anatomical acceptance.

2026-11-18 pelvic follow-up: the user approves a roughly10% sagittal pelvic
volume trial on study5, retaining frontal width, source rig and existing owned
weights. Use the existing shared profileFit field with smooth lower-abdomen/
thigh transitions and anterior inner-crotch protection; posterior skin must
retain a smooth contour, checked by local surface samples and actual low-back
views in addition to section extrema; do not translate the
whole pelvis or derive bare dimensions directly from folded cloth. Breast work
remains deferred. [Study6](assets/bodies/female_fit_v1/pelvis_study_v6/README.md)
is an uninstalled JSON/BLEND study; no skeleton, source dependency, native
resource, gameplay or save change is authorized by this art iteration.

2026-11-18 whole-form continuation — DECIDED: the user now authorizes new
breast volume, knee alignment and all remaining body-form refinement except
the head in one uninterrupted pass. This supersedes breast deferral from
studies5/6. Keep selected Body3 and unchanged native skeleton/arm span; no
unapproved rig replacement or third-party edit. Compare actual front/profile/
rear contours with accepted2D, inspect all angles, and use real weighted
poses. Correct visible defects rather than merely passing section extrema.
Deliver a complete editable model and evidence; distinguish authoring checks
from native KF/lighting/equipment acceptance. No new head or game installation
is implied by this figure-form pass.

2026-11-18 underwear/material continuation — DECIDED: the user now explicitly
requests implementing the accepted2D linen underwear on the actual Body3 model
and adding textures. This supersedes the earlier drawings-only/no-new-underwear
scope below. Make separate opaque ecru chest and hip wrapping meshes, with
continuous coverage, restrained layered folds and a small anatomical-left side
knot; no sewn shorts or modern bra cups. A separate inner linen loincloth strip
keeps pelvic coverage when the short open hem lifts in seated poses; it stays
inside the outer wrap in standing views and does not change its selected cut.
Keep frozen study7 body form, source
UV/weights/skeleton and deferred proxy head. Create owned grey-lilac skin and
unbleached linen texture assets, preserving source dependency files read-only.
Use the existing authoring renderer and shared weighted pose machinery; do not
create another body runtime. Deliver textured editable Blender models and
actual garment/material/pose evidence. Native export/game installation remains
a separate unimplemented step; no global NPC replacement or gameplay change.

Latest explicit palette overrides violet in archived Б4: dark-grey metal and
dark-green skirt; silver trim/black leather and all Б4 coverage/shape rules stay.
Full-color turnarounds/details are drawn references, not measured projections.
Underwear follow-up: the user selects variant А, simple opaque unbleached linen
wraps around chest and hips, for the working drawings. This supersedes modern
athletic clothing in current body references; it does not authorize native
underwear, body geometry or armor changes. [Selected concept and status](assets/character_visuals/body3_underwear_wraps_v1/README.md).
Working native body/Blender assets exist; final surface/texture/animation and
creature-record replacement acceptance remain pending. No global body
replacement or new core runtime dependency; separate test access is below.
[Current design](DESIGN/CHARACTER_VISUALS.md).

In-game inspection follow-up: authorize a separately enabled playable test race
and unplaced female test NPC using the current shared body. Keep vanilla races/
NPCs unchanged, vanilla Dark Elf heads/hair and male fallback, and no new racial
gameplay or runtime controller. RU/EN native addons depend only on Morrowind.esm.
Enable the RU test in the user's profile; no automatic player race change/spawn.

2026-11-18 native surface follow-up — DECIDED: the user explicitly requests
in-game access to the current body with underwear/textures. This supersedes
the earlier authoring-only/native-delivery deferral. Export frozen form7 and
surface8 through the existing native body writer, including owned skin weights,
all ten linen pieces and owned basecolor maps. Retain the source skeleton/binds,
UVs and existing test race/NPC IDs; combine cloth only into the existing Chest1/
Groin1 native slots without welding or dropping influences. Only optional
Requiem Visuals resources change; no global NPC replacement or new runtime.
Keep source files and frozen authoring studies unchanged. Native basecolor
preview does not claim Blender roughness/subsurface/microheight parity. Head
work and final user/art acceptance remain deferred.

2026-11-18 minimal Robert follow-up — DECIDED: after assessing the heavily
modified body, the user requests trying only modest shoulder/pelvis widening
from clean Robert. This supersedes broad reconstruction as the immediate
working direction. Use the read-only raw Robert NIF, not form7/surface8, and
the existing shared body morph owner with only its frame fields enabled.
Retain original underwear, topology, UVs, weights, native bones/binds and Y/Z.
Use a small common symmetric X field with smooth adjacent transitions; preserve
neck/head join, elbows/hands, knees/calves/feet and central crotch. Compare
actual original/candidate renders with identical materials, poses, cameras and
lighting before deciding whether it looks better. This is an uninstalled trial,
not an assertion that a narrower body is anatomically wrong or that wider
proportions are universally more natural. Preserve previous studies/native9
for reference. No automatic game-resource/global NPC replacement, new materials,
new underwear, head work or armor refit in this trial.

2026-11-18 Dark Seducer continuation — DECIDED: the user now selects the minimal
Robert frame candidate as the body for the next Dark Seducer attempt. Consume
its frozen body JSON `6158c3f53d06573b553e9cd43ef436eb8d1bc2f7c540f6c0cde895129dc61811`
without further body morphs and fit the approved B4 outfit in the existing
armor authoring pipeline. Retain dark-grey metal/dark-green skirt, opaque
chest/open abdomen and back, compact forward shoulders, leather gloves/feet,
wrist-ended bracers and bare knees/shin-only metal. Keep the body reusable and
armor separate in optional Requiem Visuals; source dependencies remain read-only.
The follow-up also requests a drawn2D preview on the corrected Robert body.
Use actual mesh front/profile/back as primary proportion references; the
illustration is not a measured projection or proof of3D fit. Original B4 wins
over incidental face/hair/ornament changes in the new drawing. Head/face and
native production acceptance remain separately tracked, with no automatic
creature/global replacement or gameplay change from the authoring stage.

2026-11-19 concept-fit continuation — DECIDED: the user requests making the
actual Dark Seducer model resemble the new three-view corrected-Robert concept.
Use that sheet for plate contours, layered details and overall appearance,
retaining the frozen Robert body and B4 coverage/grey-green palette. Refine
the existing armor renderer with separately versioned authoring settings;
preserve the first fitting and its settings for comparison.
The user then explicitly prioritizes a proper standalone head before further
helmet fitting. Review the head without helmet in front/profile/three-quarter
views, then fit the helmet to that reviewed shape. The old procedural oval/
Gaussian facial foundation is rejected as a production basis. User-supplied
Westly Master Headpack in Downloads is a read-only shape/style reference;
this does not authorize editing its installation or automatically bundling its
meshes/textures. Head/body/armor remain separate; native delivery and final
appearance/animation acceptance require their own explicit evidence.

Implementation choice: the separate facial foundation derives from explicitly
CC0 MakeHuman/MPFB core graphical data, with retained provenance/license. It is
not described as wholly original topology or as Westly-derived geometry. Own
character fitting/color, eyes, eyebrows and helmet remain separate authoring
work. This does not add an addon/runtime dependency. The user subsequently
requests continuing the armor while away and having a concrete model/views
ready to inspect; preserve all earlier body/cut/palette constraints.

2026-11-22 Breton follow-up — DECIDED: use the exact user-designated
`docs/assets/mpfb_face_trial/openmw/robert_fit_v4/Breton_Robert_V4.blend` as
the authority for body, head and neck. Preserve its mesh/expression coordinates;
do not substitute another neck or return to the rejected widened body.
The user rejects vanilla Morrowind hair and requests MakeHuman hairstyles as
the basis. Start with explicitly CC0 system hair bob01 and retained provenance;
fit only the hair. This is one optional head preview, not approval of that
style as final or authorization to replace all ordinary NPC heads. Collar
material/normal refinement may continue separately; its visible seam is not
considered solved by a successful export.

2026-11-19 neck follow-up — DECIDED: the user rejects the crooked V2 neck,
especially in profile, and explicitly requests correction. Correct the owned
head/neck attachment and inspect bare and armored front/profile/back views.
Routine head assembly placement and hanging-hair refitting may change to
remove the cause; the frozen reusable Robert BODY, its skeleton and approved
outfit coverage/palette remain unchanged. Preserve V2 as comparison evidence.
Source/UV/eye validity and smooth shading do not establish a correct neck shape.

2026-11-19 proportion-audit follow-up — INSPECTED / KNOWN ISSUE: the user asks
to verify head size and neck length. Actual full-figure review finds that our
CC0 head scale/placement yields9.681 head heights and an excessive neck span.
This does not establish a Robert BODY anatomical defect or authorize another
body/skeleton reconstruction. Retain the frozen BODY/rig, separate head and
existing armor owner. A larger head/lower chin/new owned neck cut is a proposal
for the next fit, not an implemented or accepted design. Do not use the arbitrary
source extraction plane as an anatomical landmark for head placement.

2026-11-19 proportion correction — DECIDED: the user approves correcting the
head scale/width and lowering its placement, then rebuilding the owned neck
attachment and reviewing the complete figure and armor. Use the existing
authoring owner with a separately versioned V4 profile and re-cut CC0 head;
keep the reusable Robert BODY/rig frozen. Do not lift the head again to align
an arbitrary old extraction plane. Preserve V3 as the measured before input.
Numerical fit settings are art choices subject to actual mesh/pose review,
not universal anatomical standards; native delivery and final user acceptance
remain separate.

2026-11-19 local neck exception — DECIDED: after reviewing V4, the user agrees
that its visible neck remains too long and approves a further15–20% reduction
with the current head size. This supersedes the frozen-BODY restriction only
for the bounded neck/shoulder transition. Use the existing shared morph owner
on a separate derivative of6158; apply the same field to overlapping Neck and
Chest0 neck vertices, retain all other positions, topology/UV/full weights,
native bone hierarchy/binds and original source JSON. Start with a1.5-native
upper-neck/head lowering and preserve the shoulder base. No new skeleton is
presumed; verify actual poses before any claim. Refit the collar and existing
hair/helmet, preserve V4 as comparison. No broad body reconstruction or native
installation is authorized by this authoring step.

## 2026-11-17 — Longer Kwama warrior melee reach — DECIDED / IMPLEMENTED

User reports the warrior's long arms passing through the target at its own
chosen stopping distance. All3 exact warriors use START/Hit/closing surface
gaps96/112/88, replacing48/64/40; TEST / NOT FINAL. Extend the existing native
contact executor with a species-opted-in movement hold and public attack-control
pulse at physical START range, because native Combat otherwise approaches too
close. Keep native clips, costs, shared phases/cadence, Hit-time physical contact,
venom/stats and encounter/pursuit rules. Worker/queen profiles are unchanged.
No engine/dependency edits, new controller or legacy migration.
[Contract](DESIGN/NPC_AI.md#kwama-workers-warriors-and-queens--2026-11-16-design).

## 2026-11-17 — Smaller ordinary Netches and closer attacks — DECIDED / IMPLEMENTED

User requests reduced size, especially for Bulls, and close approaches instead
of high overhead attacks. Initial TEST scale: Bull0.65, Betty0.85, including
ordinary/ranched/breeding sources. Retain current stats, venom, native aggression
and quests. Extend the existing native contact/flight owners with low tentacle
rays at actual Hit, a height gate and bounded corrective approaches. No new full
animal behaviour pass or Fork-quest Giant resize is implied.
[Contract and exact values](DESIGN/NPC_AI.md#smaller-netches-and-close-tentacle-contacts--2026-11-17).

## 2026-11-17 — Kwama attack phases and shorter cadence — DECIDED / IMPLEMENTED

Finish the deferred Kwama proposal: worker minimum START interval1.6s, warrior2s,
superseding the2/2.4s baseline below. Separate windup/strike/recovery through the
existing native cadence owner. Initial TEST durations are0.30/0.15/0.35s for workers
and0.42/0.18/0.50s for warriors; preserve total pre-contact0.45/0.6s and actual
Hit authority. Native clips lack a strike-start key; central fraction0.6 of
START→Hit defines the boundary. Recovery is independent of the remaining interval.
Retain reach, movement, stats, independent venom doses, illness/quest behaviour,
persistent warriors and stationary queens. No new attack modes or external edits.
[Current contract](DESIGN/NPC_AI.md#kwama-workers-warriors-and-queens--2026-11-16-design).

## 2026-11-16 — NPC Hit-time contact and affordable discrete attacks — DECIDED / IMPLEMENTED

User approves the next audit step: extend the existing contact and stamina owners
to NPC weapons. Actual Windup-ended progress chooses requested Normal/Power;
full-price affordability latches the final mode. One Hit-time target/receipt
supplies damage, poison, magic and shield retaliation. Preserve native AI,
existing damage/cost numbers and profile durations; use Power Strike/Follow fields
for admitted Power. Settle committed cost at Hit against the native fee; interrupted
released attacks remain paid, current-load cancels without replay. No NPC perks,
run/Charge or player movement commitment are implicitly granted. The earlier
same-visual-cadence/early-target/timer-cost baseline below is superseded for owned
NPC melee. [Contract and native clamp limitation](DESIGN/COMBAT.md#npc-weapon-animation-phases--2026-11-16).

## 2026-11-16 — Independent NPC weapon phases — DECIDED / IMPLEMENTED

User requests separate NPC weapon windup/strike/recovery and an audit of
player-only mechanics. Extend the existing animation adapter and shared melee
handling interpretation; keep player input and native NPC AI ownership distinct.
Initial TEST phase selectors use existing full-windup/normal-strike/normal-follow
seconds, with independent1/1/1 multipliers. Keep native partial-charge decisions,
damage/Fatigue/contact owners and actual installed animation keys. Do not grant
perks, change NPC stats, implement a new AI controller or modify dependencies.
This supersedes NPC-native-Speed-only playback in the October18 handling decision
for recognized weapon phases. [Contract](DESIGN/COMBAT.md#npc-weapon-animation-phases--2026-11-16).
Other parity findings are recommendations in the [audit](audits/NPC_MECHANIC_PARITY.md),
not implemented gameplay changes or a new FINAL rule.

## 2026-11-16 — Damaging poison doses stack — DECIDED / IMPLEMENTED

Every admitted animal venom contact and poisoned-weapon hit adds an independent
native Poison dose, including repeated hits from the same attacker. Each dose
retains its own magnitude, remaining duration and caster; later hits neither
replace nor prolong earlier doses. This explicitly supersedes animal venom's
former same-spell/caster refresh rule. Weapon coatings already use this policy.
Keep current magnitudes/durations, native resistance/Cure Poison/attribution,
hit eligibility, coating charges and current-save ownership. Scrib paralysis
keeps its existing single-episode policy and10s post-end protection; no change
to fire, shock or other damage-over-time systems. No old-save migration.
[Contract](DESIGN/ALCHEMY.md#independent-poison-doses--2026-11-16).

## 2026-11-16 — Stationary Kwama queens and persistent warriors — DECIDED / IMPLEMENTED

User selects Kwama workers/warriors/queens. Queens remain stationary and
nonattacking, without scripted combat-facing turns. Warriors keep the proposed
warning/intrusion role but, after engagement, pursue to the end of combat;
the earlier short-chase proposal is rejected. Follow-up explicitly requires
aggressive diseased/blighted workers; healthy workers defend only after attack.
Native disease removal, including queen-cure scripts, restores peaceful worker
behaviour; reinfection restores aggression. Preserve real hit retaliation and
all original quest/disease scripts. The shared observer owns first-contact
aggression despite the original worker script's Fight50/90 writes.
Warrior pursuit ignores distance/anchor leashes after engagement; hidden targets
still require last-known evidence and may be lost after12s. No omniscient tracking
or cross-interior teleport. All20 queens hold without facing and reject attacks;
their physical damage becomes0. Other stats/poison strengths/speeds stay unchanged.
Worker/warrior Hit reach40/64 and minimum attack intervals2/2.4s are TEST values
through existing contact/cadence owners, with0.45/0.6s windups. Native attacks
remain ordinary; no new power strikes. No legacy save migration.
[Design and current baseline](DESIGN/NPC_AI.md#kwama-workers-warriors-and-queens--2026-11-16-design).

## 2026-11-16 — Ordinary and pack Guars watch approaching visitors — DECIDED / IMPLEMENTED

User clarification supersedes the prior ordinary/pack retreat and rush escape.
Only `guar_feral` retreats from proximity/rushing. `guar` and `guar_pack` use
watch/turn-only approach (`approachEscape=false`) and resume native routine;
foreign quest Follow/Escort still wins. Actual-hit escape remains unchanged.
Keep scale0.85, stats, speed, attack veto and all feral behaviour.
[Contract](DESIGN/NPC_AI.md#peaceful-guars--2026-11-16).

## 2026-11-16 — Smaller ordinary and pack Guars — DECIDED / IMPLEMENTED

User requests slightly smaller Guars after the peaceful behaviour pass.
Choose native base scale0.85 for `guar`, `guar_feral`, `guar_pack`, using the
existing central animal profiles/builder. Keep stats and peaceful behaviour;
named quest Guars retain their existing records. Numeric size is TEST / NOT FINAL.
[Design](DESIGN/NPC_AI.md#peaceful-guars--2026-11-16).

## 2026-11-16 — Peaceful ordinary and pack Guars — DECIDED / IMPLEMENTED

User approves the proposed peaceful Guar pass. Exact ordinary/feral/pack
sources never retaliate: watch, walk away from slow close approach, run from
rushing or attacks, settle and resume routine. Pack animals tolerate closer
approach; named quest Guars and foreign scripted work remain preserved.
Keep Health250/Fatigue300/AR10; disable attacks and set family damage0.
Central land multipliers0.82 wild /0.90 pack target approximately340 units/s in the tested
native models. This supersedes the earlier ordinary Guar damage50/unchanged-AI
baseline only for these three records. Numeric tuning remains TEST / NOT FINAL.
[Contract and verification](DESIGN/NPC_AI.md#peaceful-guars--2026-11-16).

## 2026-11-13 — Enchanting requires an obtainable dismantling source — DECIDED / IMPLEMENTED

Allow a form in personal crafting and paid commissions only when a reworked item obtainable during ordinary play teaches that specific form. Item-specific restrictions and explicit exclusions still apply. A commissioned item, test prototype, protected item or unreviewed external item cannot qualify a new effect. All three masters know the resulting 53 forms, and lesser artisans retain their applicable specialties. [Verified forms and sources](audits/ENCHANTMENT_TRANSFER.md#действующий-список).

## 2026-11-13 — Found-only enchantments — DECIDED / IMPLEMENTED

The 22 designated effects, including both weapon penetration and attack-speed variants and Muffle, are exclusive to existing enchanted items. Apply this exclusion to source analysis, personal recipes and paid commissions. A verified mixed item can teach its remaining permitted components. This supersedes earlier transfer and crafting permission for these specific effects, including the October weapon Attack Speed decision. [Complete list](DESIGN/ITEMS.md#found-only-enchantments--2026-11-13).

## 2026-11-12 — Paid enchanters and their specializations — DECIDED / IMPLEMENTED

Retain the 15 paid enchanters and soul caps. Nonmasters share cumulative common effects and add personal specialties. Every master offers all currently transferable forms. Folms Mirel requires active Mages Guild rank 8 (Wizard), Galar Rothan at the Council House requires active House Telvanni rank 8 (Master), and Elbert Nermarc serves without faction membership. Hlendrisa Seleth is an expert in the developed stronghold. These requirements apply to commissions and recharge. [Roster](DESIGN/CRAFTING.md#paid-enchanters--2026-11-12) · [Transfer audit](audits/ENCHANTMENT_TRANSFER.md).

## 2026-11-09 — World clock — DECIDED / IMPLEMENTED

Use the original Skyrim Requiem world time scale of 10. At normal speed,
six minutes of unpaused play advance the calendar by one hour. Apply
`balance.gameTimeScale` when the player enters a new or loaded game.
Wait, sleep and NPC schedules continue to use the engine clock.

## 2026-11-08 — Sinyaramen/Quarra melee damage; Fabricants deferred — DECIDED / IMPLEMENTED

The user replaces raw Strength on Sinyaramen's Potion and Ancient Quarra Blood
with increased melee damage. Current configurable TEST defaults are +20% and
+50%. The user rejects the original20s lifetime in favor of the current analogous
potion balance: +5/10/15/20/25% lasts60/120/180/240/300s. Sinyaramen uses240s,
matching the20% quality potion; Quarra uses the exclusive300s lifetime while
retaining its special50% strength. Use the existing `allMeleeDamage` effect
and Combat readers, including Short Blade and unarmed, without ranged/spell
damage or raw attributes. Exact special LOAD overrides retain source identity,
names/art/scripts/economy/acquisition and native consumption/stacking. Keep both
outside ordinary recipes, normalization and tier priority; add their identities
to the existing Reqtificator special policy. No engine/dependency edits or save
migration. The user explicitly defers Verminous/Hulking Fabricant Elixirs:
retain native Speed10/Strength10 for10s until later DLC work. This is a temporary
scope exception to the no-item-attribute-boost policy, not a replacement design.
Automated checks PASS; native quest/consumption acceptance UNTESTED.
[Contract](DESIGN/ALCHEMY.md#unique-melee-potions--2026-11-08).

## 2026-11-08 — Skooma: five visible bonuses, real-time lethargy, plain bottle — DECIDED / IMPLEMENTED

The user corrects the earlier clock: lethargy lasts 30 ordinary gameplay
minutes (1800 effect seconds), excluding pauses. Preserve Wait/Rest advancement
using normal effect timing, skipped game seconds / current time scale. Euphoria
remains five minutes. Its five configured bonuses appear separately in HUD and
Active Effects, with existing icons, numbers and timers. Reuse the existing
scripted-status presenter over one atomic native marker; hide that carrier and
its aggregate, without changing mechanics, stacking or source/save ownership.
Skooma inventory art has no effect overlays, like alcohol; retain the bottle.
RU/EN maintained. Automated models TESTED / PASS; native acceptance UNTESTED.
[Current contract](DESIGN/ALCHEMY.md#skooma-euphoria-and-finite-withdrawal--2026-11-08).

## 2026-11-08 — Skooma:5-minute euphoria,30-game-minute lethargy — SUPERSEDED CLOCK

The subsequent user correction above supersedes only the game-minute clock and
extends presentation. The remaining gameplay decisions below still apply.

The user accepts approximately official Requiem bonuses and clarifies that the
finite half-hour replaces persistent **lethargy**, not euphoria. It is30game
minutes, including Wait/Rest, rather than30real minutes or an instant sleep cure.
Use5simulation minutes of movement25%, attack speed25%, unarmed50, max Health50
and max Fatigue500, with no raw attributes. Re-dosing refreshes one source and
suppresses withdrawal without stacking bonus/time or permanent addiction debt.
Lethargy reduces natural Magicka/Fatigue regeneration; current TEST balance is
100%,50% for native Khajiit. Flat restoration and Health regeneration stay
independent. Reuse existing potion LOAD/priority, pure/stat/resource and UI status
owners; preserve source identity/art/economy/scripts and OpenMW compatibility.
No engine/dependency edits or old-save migration. Native gameplay UNTESTED.
[Contract](DESIGN/ALCHEMY.md#skooma-euphoria-and-finite-withdrawal--2026-11-08).

## 2026-11-08 — Blinding Speed100% movement and Moon-and-Star30 disposition — DECIDED / IMPLEMENTED

The user replaces Boots of Blinding Speed's raw Speed200 with movement speed
+100%, including the museum form, and Moon-and-Star's raw Personality5 with
actual NPC disposition+30. Keep shared Blind100 and the ring's existing separate
Speech checks30. This supersedes the Oct25 preserved-Speed200 exception and
Oct24 retained-Personality baseline. Reuse existing movement/pure effects and
player-disposition publisher/NPC correction ledger; no separate equipment timer,
base-attribute/base-disposition edit, source script change or engine patch.
No old-save migration; current effect/ledger save/load stays with existing owners.
[Implementation/current checks](DESIGN/ITEMS.md#blinding-speed-and-moon-and-star-without-attribute-boosts--2026-11-08).

## 2026-11-08 — Approved official DLC scroll replacements — DECIDED / IMPLEMENTED

The user approves four playable Tribunal/Bloodmoon replacements and matching
handling for Bloodmoon's existing test duplicate. Panacea Touch cures poison,
common/blight disease (living target, no Corprus); Savage Tyranny uses existing
Command Daedra30/60s; Bodily Restoration uses Heal Self II40base Health; Hidden
Killer/test duplicate use finite Invisibility60s with ordinary break conditions.
This extends the earlier base-Morrowind mapping scope for exactly these five
BOOK IDs; retain their IDs/acquisition and the common virtual-school25 scroll
rules, no Magicka/XP/empowerment and one-copy receipt authority. Panacea remains
item-only. No new world distribution, native master/shared ENCH/script edits,
external mod edits, engine patch or old-save migration. Current registry90
canonical/127aliases/217selectors. Focused models TESTED / PASS; native gameplay
UNTESTED. [Current design](DESIGN/ITEMS.md#unique-tribunalbloodmoon-scroll-coverage--2026-11-08).

## 2026-11-08 — Shield has no body VFX; Mage Armor keeps particles — DECIDED / IMPLEMENTED

The user explicitly reverses the earlier request to share Mage Armor's visual
with enchanted Shield. Mute native Shield presentation through an owned LOAD
record override, preserving its armor benefit and other gameplay. Retain owned
Mage Armor/scroll particles and their existing owner. Snapshot those templates
before muting the native source; use a valid empty-model STATIC to avoid native
default-hit fallback. Do not replace shared assets or edit third-party files.
[Contract](DESIGN/MAGIC.md#native-shield-without-visual-effects--2026-11-08).

## 2026-11-08 — No raw attribute increases from item magic — DECIDED / audit complete, remediation PARTIAL

The user reaffirms that equipment, potions, enchantments and spells must not
increase raw character attributes. This supersedes the narrow Oct25 decision
preserving native Speed200 on the original/museum Boots of Blinding Speed.
The current request is an audit, including weapons, potions and scrolls; this
turn changes no effect, balance magnitude, record or acquisition behavior.
Replacement gameplay/magnitudes remain unspecified. Raw attribute damage/drain
and restoration are reported separately; do not infer a new blanket ban on
hostile debuffs or repairing attribute damage from this positive-bonus rule.

The audit must apply winning load order and Requiem LOAD replacements before
flagging inherited vanilla effects. Keep museum-to-original conversions,
unreferenced native Bound records and external resource-library templates
separate from ordinary Requiem acquisition. [Findings](DESIGN/ITEMS.md#raw-attribute-item-audit--2026-11-08).

## 2026-11-08 — Readable item cards and shared HUD-framed charge — DECIDED / IMPLEMENTED

Reserve more vertical reading space in smithing/tempering, alchemy, cooking,
enchanting and personal/exchange inventory; grow regular shells and give lists
the residual while keeping usable rows and bounded small-screen scrolling.
Personal inventory's final detail target is240px/32%, refined after the user
found the first larger area excessive. Use Wraithguard's seven constant effects,
blocking-reflection summary and armor metadata, plus a charged Sunder-style
weapon, as dense layout references; do not claim a universal longest text.

Magic Items uses the same exact lazy charge quote and bar as Inventory. Reuse
the existing core resource_meter HUD skin for the frame/track/highlight, keeping
blue charge, clamped gold next-payment preview, fractional/zero pools and exact
captions. Scrolls/spells/powers remain outside rechargeable-item presentation.
No independent cost formula, optional-HUD dependency, balance/config, gameplay
or save-schema/migration change. New native appearance remains UNTESTED.
[Contract](DESIGN/UI.md#inventory-and-crafting-item-cards--2026-11-02).

## 2026-11-08 — No class window on bypass test launch — DECIDED / IMPLEMENTED

Explicit user direction: suppress automatic class creation during the existing
Pelagiad/skip-menu test launch. Silently confirm its seeded native/Requiem
profile through the existing validated commit and starting-perk owner so XP/
level rewards remain available. Do not apply starting stats, open a UI/pause/
HUD host, show a success toast or run sign/starting-spell selection. Complete
missing/retired favored seed choices through the existing leveling default
reader. Normal new-game class creation is unchanged; no new migration or owner.
This supersedes only automatic interactive debug-profile dispatch.
[Contract](DESIGN/UI.md#silent-bypass-start-class-profile--2026-11-08).

## 2026-11-08 — Seated waiting and movement to get up — DECIDED / IMPLEMENTED

The user adds native waiting while seated and physical WASD to leave either a
chair or a bed. The existing PLAYER furniture owners handle both physical keys
and rebound movement actions through one shared input helper. Stable poses rise
through their ordinary animation; held/repeated input does not restart it.
Menus, pause and pose restoration retain input ownership. Getting up cancels
pending property admission so a delayed reply cannot reopen hours selection.

Chairs open ordinary targetless native Rest, retaining the standing cell's
wait/rest restrictions and the existing foreign-property admission gate; a chair
is never passed as a bed target. The same optional-HUD visibility, reservations,
camera and current-save pose restoration remain. Add RU/EN Wait and Activate /
WASD hints to the existing bottom strip. This extends the Nov7 chair controls.

Keep the already-decided resource rule: sleep and waiting use only Requiem
recovery rates/flat effects, never an additional native sleep bonus. Repair the
coalesced Rest -> Rest admission snapshot rather than changing rate balance or
original records. [Furniture](DESIGN/NPC_AI.md#single-seat-chairs-and-stools--2026-11-04),
[resource contract](DESIGN/ATTRIBUTES.md#player-regeneration-during-waiting-and-sleep--2026-11-05).

## 2026-11-08 — Property wait and sleep admission — DECIDED / IMPLEMENTED

The user approves prohibiting waiting in foreign homes/shops throughout the day,
retaining sleep in own/rented/permitted places. Enforce before native time skip
in the main Lua mod, with no OpenMW patch or original record/script changes.
Specific beds use live ownership, rental globals and faction/rank permission;
free native beds remain permitted. Whole-cell own/invited housing uses authored
quest grants and the existing explicit property permission map. Do not infer
ownership from keys, a dead owner or generic faction membership.

Extend the existing catalog with independent fingerprint-guarded rest reviews;
this supersedes its diagnostic-only restriction for this consumer, without
promoting proposed legal access or expanding property-watch authority. Unknown
or stale rest metadata keeps native rules. No crime/eviction, shop-hours boundary
scheduler or general trespass system is introduced. Furniture and rest-resource
owners share one admission decision. [Contract](DESIGN/NPC_AI.md#property-rest-restrictions--2026-11-08).

## 2026-11-08 — Vertical resource choices in level rewards — DECIDED / IMPLEMENTED

Place Health, Fatigue and Magicka vertically beneath the attribute list, with
the same row width/height, typography, name/value columns and selection style.
Use one shared choice renderer for both lists; resize the resource panel and
move its following hint while retaining the existing modal size. This supersedes
the2026-10-29 horizontal resource-row decision. Keep one selected+5 resource,
two distinct+1 attributes, draft validation, rewards and current-save behavior.
No balance/config, new localization or dependency changes.
[Contract](DESIGN/UI.md#level-rewards-and-character-summary--2026-10-29).

## 2026-11-08 — Attribute benefit lines and level-reward comparisons — DECIDED / IMPLEMENTED

Show each attribute-derived benefit on its own localized line in Character
tooltips and level rewards. Reward hover adds current numeric contributions
under the canonical prose; a selected attribute compares before -> after using
the shared gameplay getters at the effective source attribute and selected+1.
This supersedes the old no-pairs rule for tooltip benefit values only; the
attribute/resource list retains its one preview number. Extend the existing
shared presenter, preserving modifiers/source Speed, frozen resource maxima,
whole-point Personality and read-only projections. No new formula owner,
balance/config, spend/save schema or dependency changes.
[Contract](DESIGN/UI.md#perk-attribute-hover-descriptions--2026-10-30).

## 2026-11-08 — Finish tool put-away before restoring equipment — DECIDED / IMPLEMENTED

Explicit user follow-up: wait for the actual pick/probe hand animation to end
before replacing it with the original weapon. Nothing stance alone is not a
completion signal. Reuse the installed pickprobe unequip start/stop interval,
existing trap/lock owners and shared sheath helper; retain models until stop.
Probe → pick handoff must wait too, with no intermediate weapon redraw. Keep
independent tool selections, original hand/stance saves and all gameplay costs.
[Contract](DESIGN/PICKPOCKET_AND_LOCKPICKING.md#complete-tool-put-away-before-restoration--2026-11-08).

## 2026-11-08 — Visible probe use and weapon sheathing — DECIDED / IMPLEMENTED

The explicit follow-up refines independent tool selection: it must not remove
the probe model during actual use, and an equipped drawn weapon must first be
sheathed before probe/lockpick use. Keep independent saved tool slots. Extend
existing trap/lock presentation owners, share the native sheath gate and preserve
the original weapon/stance. Probe detection still uses its selected exact item;
automatic lockpick disarm follows the visible probe gesture without another
press, with an authenticated hand snapshot transfer and current reach recheck.
This supersedes the former no-probe-hand-presentation implementation, not the
independent selection rule. [Contract](DESIGN/PICKPOCKET_AND_LOCKPICKING.md#tool-use-presentation--2026-11-08).

## 2026-11-08 — Independent lockpick and probe slots — DECIDED / IMPLEMENTED

Explicit user direction: equipping a lockpick or probe selects its independent
tool slot without putting it in a hand or displacing the weapon. The selected
probe bypasses the context chooser; the selected lockpick takes priority when
starting the existing minigame. Extend the existing equipment owner and shared
inventory/Favorites presenters. Selection is by grade, resolving the most worn
usable carried copy; preserve current save/load, no old-save import. A one-off
probe chooser stays available when no probe is selected. Existing in-session
lockpick presentation and all tool/perk/wear balance remain unchanged.
This supersedes the earlier temporary probe-equip/restore implementation.
[Contract](DESIGN/PICKPOCKET_AND_LOCKPICKING.md#independent-tool-slots--2026-11-08).

## 2026-11-08 — Lockpicking controls use the shared hint strip — DECIDED / IMPLEMENTED

Show mouse angle, held LMB tension, W/S tool change and Esc exit in the shared
bottom keycap style. Presentation is passive and preserves the existing lock
input/selection/exit owners, all gameplay state/transactions and the fixed 3D
scene transforms. Clear with its current overlay lifecycle; do not restore the
removed first-time instruction modal. Keep RU/EN and compact logical sizes.
[Contract](DESIGN/PICKPOCKET_AND_LOCKPICKING.md#shared-control-hints--2026-11-08).

## 2026-11-08 — Compact mod-setting bindings — DECIDED / IMPLEMENTED

The user requests a settings page that does not expand horizontally or require
scrolling right. The stock inputBinding renderer repeats its action title and
an unwrapped action description inside the right-hand control. Keep native
Settings row titles/wrapped explanations/search metadata, but register a
Requiem-only compact binding renderer through the public Settings API. Show
only the bounded physical assignment on the right; keep all action metadata.

One existing core MENU owner handles capture for core and optional Requiem UI.
Use the same OMWInputBindings IDs/action records and device-less Escape clear;
keep default values, stored assignments and the favorite F seed. No replacement
of the global stock renderer, engine/third-party edit, new setting/registration,
balance/config change or save migration.
[Contract](DESIGN/UI.md#compact-mod-settings--2026-11-08).

## 2026-11-08 — Managed consumable names follow Requiem effects — DECIDED / IMPLEMENTED

The user's correction supersedes external rename preservation for potions and
scrolls whose effects Requiem replaces. Their names come from the current LOAD
catalogue/alias owner and active RU/EN addon, with original baseline names for
scroll templates lacking an addon override. External renames cannot describe
an obsolete effect. Retain foreign art/scripts; a rename alone does not retain
a potion alias ID. Unmapped items, skipped conversions and retained native
movement scrolls keep their independent names. Equipment naming is unchanged.
[Contract](DESIGN/REQTIFICATOR.md#potion-and-scroll-preservation--2026-11-08).

## 2026-11-08 — Reqtificator includes potions and scrolls — DECIDED / IMPLEMENTED

Extend the existing generator and generated overlay to exact managed ALCH/BOOK
IDs. Preserve independent appearance/scripts and unmanaged native
bytes, retain Requiem mechanics through the existing LOAD owners, and connect
their writes to shared generated preservation metadata. Retain customized alias
inventory IDs so normalization cannot erase external presentation. Protect
scripted aliases, deletions and scroll-to-book changes; report scripted managed
mechanics for review. Keep unrelated/new consumable IDs native without guessing
new mappings. No extra generator, balance table, engine patch or save migration.
[Contract](DESIGN/REQTIFICATOR.md#potion-and-scroll-preservation--2026-11-08).

## 2026-11-08 — One distance for world cards and actions — DECIDED / IMPLEMENTED

Latest explicit clarification: use one actual distance for both card appearance
and every owned action, rather than selecting the shortest of separate limits.
Use native iMaxActivateDist and shared actual camera/surface geometry. Remove
extra crafting/trap reach and body-origin pocket/furniture distance checks.
All F actions revalidate the fresh ray; delayed tools and pocket transfers retain
that admitted surface reach. Non-distance permissions retain their owners.
Remove distance-gray actions, Move closer and its blank reserved line. Existing
complete-card disappearance grace remains presentation only. Sun's Dusk stays
optional/read-only, with its existing supported descriptor and input owners.
[Contract](DESIGN/OPENMW_UI_EXTENSION.md#complete-world-actions-across-reach-boundaries--2026-11-08).

## 2026-11-08 — Plain Character indicators and weapon-specific penetration — DECIDED / IMPLEMENTED

The user replaces numeric/formula-heavy Character Statistics hovers with:
current value, a brief functional description including the applicable cap,
and one line per contribution/source. Rename the tab «Показатели» / Stats,
retaining its internal statistics page ID. Replace the three bundled AP rows
with12 separate existing weapon families; the page now has43 rows. Preserve
ordinary MR/elemental separation, authoritative numbers, read-only ownership,
scrolling and unavailable values. This supersedes the earlier UI-formula mandate.

Use actual native source instances for named potions, equipment, birthsign,
race, spells and food where available. Reconcile them against the authoritative
component; unidentified or conflicting provenance remains Other sources.
Never fabricate a potion/item/perk label or turn multiplicative protection into
an additive total. Explain stacking in prose. Fire/Frost/Shock special rows now
show their existing combined effective protection, including all-element sources
and a raised shield; source-only rows still expose their own layer. No gameplay
calculation, cap, balance/config, engine/dependency or persistence change.
[Contract](DESIGN/UI.md#plain-character-indicators--2026-11-08).

## 2026-11-08 — Keep unavailable world actions visible — SUPERSEDED

Superseded by the later explicit one-distance decision above. Historical choice:

The user chooses full action rows rather than hiding rows at different ranges.
Gray only actions outside their own reach, with one «Подойдите ближе» / Move
closer hint and reserved space. This supersedes book-only focus/camera handling
and the loss of native verbs on fresh farther context cards. Keep the existing
whole-card disappearance grace on actual focus loss. Shared camera compensation
must not extend per-action gameplay limits. Preview skips reach alone and cannot
capture F or authorize actions; other eligibility gates retain their owners.
No third-party changes or new mandatory dependencies.
[Contract](DESIGN/OPENMW_UI_EXTENSION.md#complete-world-actions-across-reach-boundaries--2026-11-08).

## 2026-11-08 — Pause percentage Magicka regeneration during casting — DECIDED / IMPLEMENTED

The user specifies: accepted cast preparation and held READY, plus active
channels, stop percentage Magicka regeneration; flat points/s and instant
restoration (including potions) continue normally. Extend the existing caster
and percentage-regeneration owners, without raw-key gating, technical effects,
negative resource corrections or an independent casting state. Include queued
release up to commit, and resume without a new cooldown after release/cancel.
A rejected/empty attempt or lingering release-mode label is not an active cast.

Discard blocked simulation time before the regen accumulator. Apply the same
owned-state rule to supported NPC/biped casts. Expose casting suppression in
the existing breakdown/Statistics calculation. Rest snapshots represent no
active cast, even if menu admission precedes the controller's cancellation frame.
Keep percentage rates, Focused Mind, combat/rest multipliers, Stunted Magicka
and independent flat restoration rules unchanged. No new balance value, engine/
dependency change or save migration.
[Contract](DESIGN/MAGIC.md#percentage-magicka-regeneration-during-casting--2026-11-08).

## 2026-11-08 — Read-only Birthsign tab in Character — DECIDED / IMPLEMENTED

The user requests a separate Birthsign page inside Perks → Character with the
same full description and picture as sign selection. Add it after Statistics;
reuse the canonical catalogue/picker prose, native names and native VFS artwork,
including replacers. Keep Attributes as the initial tab and all four headings
visible. The page reads the current native sign and never changes it. Use a
scrollable read-only description and existing Character host/lifecycle, with
no new gameplay owner, persistence or engine requirement.
[Contract](DESIGN/UI.md#character-birthsign-page--2026-11-08).

## 2026-11-08 — World book activation is pickup — DECIDED / IMPLEMENTED

Implementation clarification: only actual MWScript/reference quest-variable
activation selects the native Read route. Transient movement/instance eligibility
cannot change ordinary Take/Steal identity. F Read and actual pickup admission
retain their own validity checks. [Moving-book fix](DESIGN/OPENMW_UI_EXTENSION.md#moving-books-retain-pickup-identity--2026-11-08).

Later explicit direction: magical scrolls cannot be read. Define them by native
Book `isScroll=true` plus a nonempty enchantment. Omit F Read, block public Book
Use reading and dismiss forced reading UI; retain pickup, cast selection and
casting. Ordinary notes/unenchanted scrolls remain readable. This supersedes
the earlier blanket offer of F Read for ordinary world Scroll records below.

Explicit user direction supersedes the ordinary world-book read-first route.
Activating an ordinary world Book/Scroll takes the placed stack through the
existing verified pickup owner. Foreign ownership uses only owned detection;
legal pickup skips crime work. Subsequent explicit direction adds the existing
F/Ready Weapon context action to read an ordinary world Book/Scroll in place,
without taking it. Reading/skill-book rewards/read marks happen through the
existing native reading/Use owners, from inventory or that alternate action.
Special MWScript/quest-variable activation and werewolf restrictions keep their
current native route; a reader admitted there retains owned Take handling.

World F rechecks the aim ray, then GLOBAL validates the world reference, reach,
actor and reader readiness before the public UseItem event. Reading prepares
no theft; a later Take still uses owned detection. The reader retains paper
pages and adds shared screen-level keycap hints, hidden under nested modals.

World activation must not teach smithing knowledge. The existing lightweight
book listener now receives actual Book/Scroll UI admission from the PLAYER
relay, retaining the inventory-use owner and idempotent saved knowledge.
No second transfer/detector, record/balance/config change, engine/dependency edit
or old-save migration. [Contract](DESIGN/STEALTH.md#books-native-reading-owned-take-and-familiar-pages--2026-11-08).

## 2026-11-08 — Native race dialog without the engine patch — DECIDED / IMPLEMENTED

The user explicitly removes the ordinary full-body review/Preview character
route: repeated native appearance confirmation can advance OpenMW to class
creation. Core Requiem and RequiemUI use the real native race/appearance dialog
with its normal information, OK/Back and Requiem styling only. The optional
patched-engine companion retains the enhanced editor. This supersedes the
October preview-first/native-Back and November ordinary-core camera decisions.

Keep one registered PLAYER path and the existing GLOBAL dock handoff. The core
route opens Race once, observes it, then consumes/releases the initial offer;
it never owns a preview host, camera, HUD, pause or repeat Edit button. Persist
current native entry/completion and replay a queued release receipt on load.
The optional controller/template stays outside the main package and selects
the same native route without the exact engine cleanup capability. Class,
starting-spell, birthsign and paper-stage rules remain with their existing owners.
No balance, engine/dependency edit or old-save migration.
[Contract](DESIGN/UI.md#native-race-dialog-without-the-engine-patch--2026-11-08).

## 2026-11-08 — Restore the calculated base-Morrowind NPC sheets — DECIDED / IMPLEMENTED

Use the recovered class/level sheets for all 2,667 scoped NPCs, including
hand-authored and named records. Import their native base attributes and
Health, Magicka and Fatigue. The original actor level selects the sheet.
Keep the current player's progression, the separate creature profiles and
existing skill, perk and regeneration rules. This authorizes the NPC import
that the October Daedra level audit only used as reference.
[Scope and balance rules](DESIGN/NPC_AI.md#base-morrowind-npc-stat-sheets--2026-11-08).

## 2026-11-08 — Keep Jeanne's quest detection native — DECIDED

The user does not require owned detection for Jeanne's chest-specific quest
recognition. Keep `jeannechestscript` / `EB_Bone` and its native GetDetected,
journal/greeting behavior intact. No adapter is planned; this is an intentional
scope boundary rather than unfinished theft integration. Existing owned chest
withdrawal detection retains its owner. Russian NPC name is «Джинн», not «Жанна».
[Audit](audits/SCRIPTED_THEFT.md#scripted-containers-and-independent-quest-detection).

## 2026-11-08 — Museum pickup uses owned detection, dialogue stays native — DECIDED / IMPLEMENTED

User authorizes the museum pickup adapter after reviewing native behavior.
Keep original item/SCPT records and sale/donation/dialogue logic intact; veto
default activation for exact reviewed display profiles, reuse owned witness and
verified receipt owners, deliver the ordinary artifact and retain canonical
stolen provenance. Update Torasa's existing per-artifact local to3 only after
arrival confirmation, including unseen theft. Preserve her later fixed total
dialogue bounty and local PCThief refusal. Stage/clean incoming lots with a
Requiem-owned technical marker; never consume a preexisting legal copy. Current
pending receipt/save behavior is required; no old-save migration or engine patch.
Ash statues and both non-pickup Gnisis masks remain native.
[Contract](DESIGN/STEALTH.md#museum-exhibit-pickup-replacements--2026-11-08).

## 2026-11-08 — Keep ash-statue theft native — DECIDED

The user does not require owned detection for ash-statue theft. Keep
`misc_6th_ash_statue_01` / `ashstatuetopic` on its current native activation and
theft route, including AddTopic. Do not implement the previously proposed ash
statue adapter. The subsequent museum decision above authorizes its pickup
adapter; Torasa's dialogue crime/PCThief rules remain unchanged.
[Audit](audits/SCRIPTED_THEFT.md).

## 2026-11-08 — Six passive-script items use owned pickup — DECIDED / IMPLEMENTED

The user authorizes only the six passive candidates in the scripted-theft audit.
Extend existing theft pickup/receipt owners, matching exact item kind/ID,
attached script and reviewed source-token fingerprint. Keep original records,
scripts, quest state and native inventory/equip dispatch intact. Unreviewed,
changed/unavailable source and quest-permission activation remain native; stale
authorized actions cancel. The notice follows ordinary E Take/Steal and F Read.
No generic script bypass, new detector, native override or engine patch.
[Contract](DESIGN/STEALTH.md#six-reviewed-passive-script-pickups--2026-11-08).

## 2026-11-08 — Pure-Lua theft with owned detection — DECIDED / IMPLEMENTED

The user selected owned theft consequences without an OpenMW patch, initially
for ordinary world pickups and withdrawals through the Requiem chest UI.
Use existing ordinary visual recognition alone, with a pre-transfer fresh
profile/witness handshake and verified once-only transfer receipts. Do not call
native Crimes afterward or use technical concealment effects. Extend current
provenance/observer/consequence owners; keep other crimes, deterministic
Pickpocket and dedicated Illusion policy unchanged.

This explicitly supersedes preservation of all native legal internals for this
bounded phase. The subsequent Book/Scroll reader extension covers its Take
button too, while preserving native reading and the user's familiar two-page
appearance. Other scripted/quest activation and native-container UI transfers
remain outside it. Native crime-ID/Disposition/alarmed and primary-NPC-faction
parity are deferred; no engine modification/approval is pending. Current-save
receipts/evidence persist, uncommitted preflights cancel without replay, and no
legacy migration is added. [Contract and verification](DESIGN/STEALTH.md#owned-crime-witness-detection--2026-11-08),
[limits/native acceptance](KNOWN_ISSUES.md#owned-crime-witness-detection--2026-11-08).

## 2026-11-08 — Functional descriptions and no selectable Luck — DECIDED / IMPLEMENTED

Attribute/skill explanations describe current functions in ordinary player
language. Do not explain differences from Morrowind, mention Requiem, retired
systems or unimplemented bonuses in these descriptions. Maintain RU/EN and use
one canonical description for each of the19 active skills and7 attributes.

Remove Luck from the owned Character/Stats Window/race/inspector displays,
favored-attribute choices and level rewards, including owner-side validation.
It has no assigned player-facing role. Native engine fields/raw data still
exist; this change does not neutralize all remaining native Luck contributions
or redesign crime detection. The user is asking about those residual paths;
record their exact scope rather than treating dormant/foreign adapters as
confirmed current mechanics. [Current status](DESIGN/ATTRIBUTES.md#luck--removed-from-owned-choices--2026-11-08),
[description/UI contract](DESIGN/UI.md#functional-skill-and-attribute-descriptions--2026-11-08).

## 2026-11-08 — Independent Magic and elemental resistance; Statistics calculations — DECIDED / IMPLEMENTED

The user explicitly rejects adding Magic Resistance to Fire/Frost/Shock
Resistance before their own cap. Apply each ordinary pool's weakness/cap
independently, then multiply remaining damage. MR10 and Fire50 leave45 of100
Fire damage, while the Fire statistic remains50. MR90 and Fire90 leave1.
This supersedes the additive bridge policy, including the2026-10-27 creature
extension. Preserve the FINAL Willpower contribution to ordinary MR and existing
central caps. Less non-elemental Magic Damage remains outside elemental damage.
Player/NPC/Creature share the existing native-equivalent correction owner and
saved fields; no second receiver, absorption roll or external modification.

Every owned Statistics row should show its actual source terms, limits and
numeric result, read from the authoritative owner. MR shows Willpower separately;
the elemental explanation shows MR as a separate damage layer. Keep RU/EN,
read-only cached snapshots, existing row values/hover/scroll ownership and
Unavailable for missing operands. No balance-number or save-schema changes.
[Resistance contract and upstream evidence](DESIGN/ATTRIBUTES.md#independent-magic-and-elemental-resistance--2026-11-08),
[UI contract](DESIGN/UI.md#character-statistics--2026-11-07).

## 2026-11-07 — Point-blank channel contacts — DECIDED / IMPLEMENTED

A target channel must hit an actor touching or enclosing the casting hands;
such an actor is a collision rather than a launch obstruction. Keep the actual
palm/midpoint origin and forward aim. Carry one initial physical contact through
the existing paid stream/hitscan transport, with its normal first-target/pierce
policy and one victim-local Ward/Mirror/absorption/resistance outcome. This
clarifies the hand-matched emission contract; no backwards projectile, melee
radius damage, second native/SFP payload or separate damage owner.
If camera and hands both start inside an actor collider, use render bounds only
to shortlist and opposing native Actor raycasts to confirm containment. World
geometry still rejects/terminates emission. Release bolts and calibrated staff
adapters keep their current rules. No balance, permissions or save-schema change.
[Design/status](DESIGN/DESTRUCTION.md#point-blank-target-channels--2026-11-07).

## 2026-11-07 — Grounded two-hand Fire Storm — DECIDED / IMPLEMENTED

The user supplies `IMG_0939.mov`: slowly raise/gather both hands in front,
hold at READY, sharply lower them on release; omit Skyrim's actor lift.
The user explicitly approves requiring both hands free. Fire Storm becomes
an ordinary two-hand exception, without empowerment. Require empty carried
slots before payment and through PLAYER/NPC commit; interruption refunds the
existing reservation. Reuse the owned ritual clip, center VFX and current
2.0s/READY/release-marker/explosion/movement owners. No numerical balance,
save schema or external-dependency change.
The user's same-day refinements start TP with arms nearly straight down and
freely a little out from the hips, then raise widely before gathering at chest
level. Both FP/TP READY/held palms face the caster. The newest FP instruction
supersedes its earlier close-hand request: leave a wider gap around the central
glow. TP retains the close final gather, with its trajectory and palm turn
guided by the video.
The earlier TP correction kept elbows close to the torso; the newest explicit
instruction relaxes READY/hold to place them farther forward and moderately
away from the body. The latest instruction also requires visible elbow space
through every intermediate raise/release pose, superseding preservation of
the relaxed elbow plane wherever it pinches against the torso. Keep width
controlled without moving the wrist path.
TP removes authored wrist bending throughout the clip and hold: keep the
native neutral Hand rotation and turn the palm via the forearm. READY/held
hands stay close against the chest at the slightly raised chest-level endpoint.
The release returns toward its existing elbow plane within that clearance.
The existing downward release and gameplay owners remain.
[Design/status](DESIGN/CASTING_ANIMATIONS.md#grounded-fire-storm-ritual--2026-11-07).

## 2026-11-07 — Lightning Storm two-hand gather and backswing — DECIDED / IMPLEMENTED

The user requests an empowered-channel-like two-hand gesture for normal
Lightning Storm, slightly longer preparation and a small backswing after the
hands come together. Make it an explicit two-free-hand Master exception without
empowered gameplay. Initial central preparation2.4s replaces2.0s (TEST / NOT
FINAL). Reuse the ritual-channel clip, common timeline, held loops and gameplay
owners. [Contract/status](DESIGN/CASTING_ANIMATIONS.md#lightning-storm-gather-and-backswing--2026-11-07).

## 2026-11-07 — No school body burst for Destruction channels — DECIDED / IMPLEMENTED

The user rejects the orange/golden startup body flash visible on Lightning Ray
in screenshot162. All Destruction channels disable the one-shot cast-static
burst through their existing profiles and shared VFX owner, including direct
and committed prepared starts. Retain continuous hand/center particles and
gameplay owners. This supersedes the earlier universal channel-activation
burst policy only for Destruction channels. [Current contract/checks](DESIGN/CASTING_ANIMATIONS.md#destruction-channels-omit-the-start-burst--2026-11-07).

## 2026-11-07 — Healing particles for Light; Frost Cloak palette for Frost — DECIDED / IMPLEMENTED

The user replaces the earlier icy Light palette: both Light spells use the
healing `restorehealth` visual source. Every implemented Frost spell uses
Frost Cloak's `frostshield` casting particles through the existing profile/VFX
owner. Keep elemental delivery definitions and gameplay on their existing
owners. [Current contract/checks](DESIGN/CASTING_ANIMATIONS.md#light-and-frost-casting-palettes--2026-11-07).

## 2026-11-07 — More room between palm and casting glow — DECIDED / IMPLEMENTED

The user requests a larger palm-to-particle gap to avoid fingers intersecting
the glow. Increase shared visual `handParticles.palmNormal`3→8 and rebuild
native hand glows, foreground cores and empowered socket resources together.
Original arm/finger motion, all text keys, projectile emission metadata and
all gameplay rules remain. The foreground depth correction and persistent
particle lifecycle continue. [Design/checks](DESIGN/CASTING_ANIMATIONS.md#palm-to-glow-clearance--2026-11-07).

## 2026-11-07 — Visible magic in the palms — DECIDED / IMPLEMENTED

The user confirms the desired result, rather than a required hand displacement:
magic must look held in the palms. Screenshot160 rejects the prior offset-only
fix. Retain the accepted poses and continuous particle owner; add a first-person
alpha-safe depth-writing billboard core in front of the palm/socket. It shares
native colour and lifecycle, with35 owned texture masks compiled from pinned
vanilla inputs. TP/NPC particles and all gameplay remain unchanged. Unknown
custom textures need the common map; no installed asset/engine modification.
[Design/checks](DESIGN/CASTING_ANIMATIONS.md#first-person-palm-core-visibility--2026-11-07).

## 2026-11-07 — Continuous empowered particles on an owned socket — DECIDED / IMPLEMENTED

The user's screenshot/turn report rejects the first world-spawned center's
resetting particle motion and wristward palm placement. Use one persistent
actor emitter on an owned LeftArm socket, driven by the same casting/held KF
clock as the hands. It gathers during the first half of preparation and keeps
native particle evolution/trails through READY/channel/turns. Move the palm
core from(5,3,0) to(8,3,0), inside the curved fingers. Extend the existing BONE
attachment scheme; no installed skeleton/dependency edit. Remove the world
render adapter and its unused timing/sampler metadata. Hand rules, gameplay
preparation/release/payment and source authority remain unchanged.
[Current contract/checks](DESIGN/CASTING_ANIMATIONS.md#readied-palms-and-empowered-gathering--2026-11-06).

## 2026-11-06 — Dual readied palms; one empowered center — DECIDED / IMPLEMENTED

The latest user instruction supersedes quiet equipped magic: native Spell
stance with a selected spell shows a loop at both palms. Ordinary casts keep
only their common-policy hand; empowered preparation removes the right loop
and smoothly gathers the left into one center between the palms. It follows
actual windup/READY/channel arm motion. Correct the lateral native glow offset
with owned palm/center assets and existing emitter/muzzle/VFX owners. Retain
the SFP equip-start veto; these idle glows never execute a cast or its noise/
cost/body burst. No gameplay hand rules, timing, payment, source or save change.
[Design and validation](DESIGN/CASTING_ANIMATIONS.md#readied-palms-and-empowered-gathering--2026-11-06).

## 2026-11-06 — Hand particles from preparation; no readiness popups — DECIDED / IMPLEMENTED

The user removes normal/empowered readiness notifications and asks for hand
particles by READY, preferably from preparation start. Disable the existing
Spell/Power ready-message defaults. Start the shared selected-hand VFX loops
when an actual cast begins preparation; keep them through READY and let active
channels adopt the same IDs. The later dual-readied-palms decision supersedes quiet native magic equip/selection.
Body bursts remain exclusive to committed release/activation; costs, timing,
hand rules and cancel/save cleanup keep their existing owners. This supersedes
the Nov4 no-particles-in-preparation/READY policy, not its stance filter or
release-authority fixes. [Design/checks](DESIGN/CASTING_ANIMATIONS.md#casting-readiness-feedback--2026-11-06).

## 2026-11-06 — No immunity after physical recovery — DECIDED / IMPLEMENTED

At the user's request, remove the five-second protection after physical stagger
and knockdown. All physical sources still share the current reaction lock,
including its full native recovery/get-up, but the next qualifying contact is
eligible immediately after it ends. This supersedes the post-recovery interval
in the 2026-10-16 deterministic physical-control decision, including artifacts,
ranged/thrown hits, both charges and Armor backfire.

Set `combat.impact.controlImmunitySeconds` from5 to0. Only electrical stagger
retains five-second target protection after its0.45s reaction ends. Its existing
owner now sets the admission timer to reaction duration plus cooldown. Freeze,
Ward restart lockout, damage, force thresholds and source permissions keep
their existing rules. Current saves retain the existing state shape; no legacy
migration. [Current contract and checks](DESIGN/COMBAT.md#no-immunity-after-physical-recovery--2026-11-06).

## 2026-11-06 — Free casting fingers move during holds — DECIDED / IMPLEMENTED

Prepared release spells and active channels retain cosmetic holding motion
while their main casting clock stays frozen. The user's later `IMG_0938.mov`
reference supersedes fixed arms/sharp finger impulses: use a smooth coupled
forearm, palm and finger cycle. Include weapon-holding arm motion while keeping
its local Hand/finger grip. Keep ordinary/empowered hand rules, input, timing,
release/payment/effect authority. Preparation/READY hand particles follow the
latest Nov6 readied-palms/empowered-center decision.
The existing hold owner and emitter pipeline extend to this motion; the
cosmetic clock may position a moving palm socket, never release a spell.
[Current design and test scope](DESIGN/CASTING_ANIMATIONS.md#held-finger-motion--2026-11-06).

## 2026-11-06 — Optional Sun's Dusk gameplay patch, existing UI retained — DECIDED / IMPLEMENTED

The user authorizes a separately installable Requiem / Sun's Dusk gameplay
compatibility patch. Keep Requiem Engine UI, world prompts and assisted-ray
presentation in their existing components. Move the existing food authority,
cooked-food registration, cooking-station integration and innkeeper redirect
out of core into `optional/requiem_suns_dusk`. Core retains a thin optional
interface bridge for its consumers; without the patch it applies no Sun's Dusk
gameplay overrides or food-tooltip filtering.

For the current stage suppress Sun's Dusk beneficial/adverse player effects,
including direct resource changes, while retaining need tracking and world
interactions. This supersedes the former forced «Only debuffs» setting. The
accepted separate-patch plan authorizes scoped record overrides owned by this
patch, not edits to installed third-party files or resources. Requiem effects
remain with their existing owners. Future replacement need effects are undecided.
No previous-save migration or mid-playthrough uninstall support is introduced.
[Implementation and validation](DESIGN/COMPATIBILITY.md#optional-suns-dusk-gameplay-patch--2026-11-06).

## 2026-11-06 — Both elbows stay below two-hand Guard grip — DECIDED / IMPLEMENTED

The user rejects the two-hand elbow beside the face. Extend the existing
shaft-aware grip authoring: roll the armed right grip of greatsword/axe-blunt
so both elbows remain below shoulders and grips. The user then rejects the
lowered-elbow candidate because the arm crosses the chest. TP now moves/turns
the complete paired grip into the actual chest frame and opens both elbows;
preserve palm-to-shaft contact rather than the old world weapon position or
fixed left pose. Check the complete upper-arm/forearm path and both side views.
Retain the cleared FP correction, fingers and prior one-hand refinements.
The screenshot153 follow-up's alignment-only FP correction is then rejected
for an open grip. Replace it with the complete reflected working native right
`idle2c` grip: left finger rotations and coupled shaft/palm frame. That raw
mirror is then rejected for index/haft skin penetration, and the next
surface-only correction is rejected for an open grasp. Reauthor the coupled
palm/fingers: shaft along negative Hand Z at radial(5.72,2.12,0), left grasp
rolled-35 degrees around the shaft, distal fingers returning toward the palm.
Use tighter greatsword curves than the wider axe/blunt grip. Check actual skin
triangles, enclosure and distal-pad proximity together. This supersedes the
mirrored contact,0.3 Y-clearance and uniformly opened fingers; earlier(4.5,2,0)
alignment without enclosing curves remains rejected. Preserve native axial
placement, right hand/weapon and all TP
poses; native entry and TP/polearm contact rules remain.
Staff/spear already has a lowered right elbow and retains its curves. No new
runtime owner, gameplay/timing change or third-party edit.
[Current design and checks](DESIGN/COMBAT.md#both-elbows-below-grip-in-two-hand-guard--2026-11-06).

## 2026-11-06 — Armed right elbow opens outward in one-hand Guard — DECIDED / IMPLEMENTED

The user explicitly identifies the armed right elbow as the one pressed into
the torso. Open that elbow outward in TP sword/supported Guard, with the grip
rolled about the blade axis to bound wrist bend. Retain the lowered left arm,
hand position, horizontal weapon direction, FP resources, other families and
timings. This supersedes only the right-arm pose from the prior free-hand task.
The next instruction lowers the armed hand in FP and raises it in TP: shift
5 units down/up respectively while retaining horizontal hand position, grip
orientation and the outward TP elbow. This supersedes the unchanged-hand-height
and FP-resource-retention statements above for this requested refinement.
[Implementation and scoped checks](DESIGN/COMBAT.md#outward-armed-elbow-in-one-hand-guard--2026-11-06).

## 2026-11-06 — Free left arm stays down in one-hand Guard — DECIDED / IMPLEMENTED

The user rejects raising the free left hand and requires TP chest clearance.
Both sword and supported one-hand Guard retain the full left chain's native
`idle1h` rotations during raise/hold/lower; the right hand performs the weapon
block. Keep the beast's native hunched stance. No raised fist or supporting
palm for these two own families. Other Guard families, ownership and timings
retain their rules. Read-only N'Garde inspection is a visual reference only;
its resource dependency remains removed.
[Implementation and scoped validation](DESIGN/COMBAT.md#lowered-free-hand-in-one-hand-guard--2026-11-06).

## 2026-11-06 — Armed left casts retain ordinary hand placement — DECIDED / IMPLEMENTED

The user requests the same left-cast placement with a right-hand weapon as
without it. Derive stance-corrected left gestures from the existing authoring
and original native parent/eye frames. Keep logical hand selection, actual
weapon stance/equipment, supporting-arm lease and native torso/camera/movement
owners. Use the same derived clips for shared prepared/Quick/channel consumers
and matching projectile emission; no extra controller or balance change.
[Implementation and test scope](DESIGN/CASTING_ANIMATIONS.md#armed-left-hand-placement--2026-11-06).

## 2026-11-05 — Creature summons share aimed casting — DECIDED / IMPLEMENTED

The user removes the separate creature-summoning gesture and requests the same
animation as aimed spells. Preserve the semantic `summon` profile as an alias
of the common aimed family; retire the unused art/KF groups. This applies to
ordinary and empowered creature spells and their inherited scroll/item/NPC
sources, with the existing hand/equipment policy. It does not convert summons
to a projectile or alter placement, preparation, payment, duration or permissions.
Bound materialization and other gesture families keep their current rules.
[Implementation and scoped validation](DESIGN/CASTING_ANIMATIONS.md#thumb-clearance-and-aimed-creature-summons--2026-11-05).

## 2026-11-05 — Projectiles follow the casting hand — DECIDED / IMPLEMENTED

The user replaces the old centred launch rule for Requiem's profiled spells.
Ordinary flying spells emit from their casting palm under the existing common
hand policy; gameplay-empowered spells emit halfway between both palms.
Use the current gesture and native body pose, retain FP reticle convergence and
TP actor-oriented aim, and extend the shared aim helper across bolts/carriers,
scrolls, streams/hitscan and NPC Target delivery. Existing hand permissions,
payment/refunds, Ward/Mirror, flight speed/range and external dependencies stay
with their owners. This supersedes camera/torso-centred origin statements in
the Oct4/Oct17 aim decisions, while preserving their reticle/orbit guarantees.
[Implementation and scoped validation](DESIGN/CASTING_ANIMATIONS.md#hand-matched-projectile-emission--2026-11-05).

## 2026-11-05 — Shields and two-handed weapons replace each other — DECIDED / IMPLEMENTED

The user replaces the former player-only one-handed-weapon prerequisite.
PLAYER and NPC may equip a shield with an empty right hand, a one-handed weapon
or a tool. A newly equipped shield removes the equipped two-handed weapon;
a newly equipped two-handed weapon removes the shield. This includes two-handed
melee weapons, staves, bows and crossbows; thrown weapons are compatible.
No shield rejection/message is emitted, including Bound Shield casting.
Use the existing robe/equipment owner and one composed deferred native map.
Track item instances and retain the pending winner across current save/load;
initial/simultaneous unresolved conflicts prefer the shield. Displaced items
stay in inventory and are not automatically restored. Existing Bound lifecycle
restoration of a prior shield remains separate. Daedric curse remains player-only.
No third-party edit, numerical balance change or old-save migration.
[Contract and validation](DESIGN/ITEMS.md#shield-and-two-handed-weapon-replacement--2026-11-05).

## 2026-11-05 — Clearer fist and weapon Guard silhouettes — DECIDED / IMPLEMENTED

2026-12-02 override for one-handed weapons. Bring the drawn hand in front
of the ribs with a low shoulder and bent elbow. The forearm is level from
elbow to wrist. The blade points steeply upward, slightly forward and inward.
A third-person shield bash draws the plate toward the chest and across to the
sword side before extension. The 2026-12-02 finish is centered in front of the
head and upper chest. After the nearly straight contact, the elbow folds and
the shield face turns toward the opponent on that line. First person follows
the same arc with a smaller sword-side windup and keeps the right weapon
aside from shield raise through held Guard and bash.
[Current poses](DESIGN/COMBAT.md#one-handed-guard-and-diagonal-shield-bash).

The user's subsequent fist review requires a thumb folded outside the other
digits and closed finger spacing. Refine only the unarmed finger rotations:
compact curl/adduction and an exterior thumb across the index/middle. Retain
arm placement, timings and the corrected two-hand grips; casting thumb profiles
and external body meshes remain untouched.
[Closed-fist design](DESIGN/COMBAT.md#closed-unarmed-guard-fingers--2026-11-05).
The follow-up explicitly requests the thumb pressed against the other digits
as in a tightly clenched fist: bring its base closer and fold the tip along
their outer surface, retaining the other digits and all arm placement.
The next review adds rear-arm/chest clearance, a gentler pinky and thumb/middle
separation. Open TP elbows in the turned shoulder plane while keeping them
lowered; retain native torso/camera ownership and the accepted FP arm placement.
Relax the outer digit's distal curl and increase exterior thumb clearance.
The following user correction forbids wrist bends in TP unarmed Guard. Align
the hand's long axis with the forearm throughout owned raise/hold/lower keys;
allow its palm to tilt with the forearm rather than enforcing a vertical hand.
Retain pronation in the forearm, arm/finger placement and FP resources.
The subsequent FP review requests slightly closer hands. Move each FP unarmed
fist 2.5 units toward the center (the follow-up adds 1 unit per hand); retain height/depth, palm/fingers, timing and
all TP resources. This supersedes the preceding unchanged-FP statement only
for this requested spacing refinement.

The user's refinement of the own Guard set turns unarmed palms toward the
actor, lowers the elbows and brings weapon blades/shafts into a more horizontal
protective position. Reauthor the existing arm-only assets on all five standard
rigs, preserving authentic two-hand grips and native torso/camera behavior.
Shield poses/bash, combat rules and raise/READY/Perfect timing are unchanged.
[Design and verification](DESIGN/COMBAT.md#clearer-fist-and-weapon-guard-poses--2026-11-05).

The subsequent user review rejects the left elbow of two-hand Guard. Allow the
supporting grip to roll around the shaft, retaining its axial location and
palm contact geometry instead of a rigid relative orientation of both hands.
Keep the elbow below shoulder/grip, preserve horizontal weapon direction and
existing timings. [Correction](DESIGN/COMBAT.md#natural-supporting-elbow-in-two-hand-guard--2026-11-05).

## 2026-11-05 — Own Guard resources and animation-only shield bash — DECIDED / IMPLEMENTED

The user explicitly replaces the N'Garde dependency with own animation clips,
open-source audio and no contact sparks for now. This supersedes the former
external-resource requirement; third-party files remain read-only and original
N'Garde assets are not redistributed. Seven Guard families, lowering and shield
recoil share the existing RequiemGuard owner. Raise/READY/Perfect timing,
protection, resource costs, NPC decisions and item powers retain their rules.
Use native torso/camera/attachment behavior with arm-only own clips, preserving
two-hand grip geometry and smooth-body forearm pronation.

Hold READY shield Guard, then press Attack for an authored face-forward bash
and return to the held pose. One press cannot queue a weapon attack or another
bash; return and viewpoint restoration do not reopen Perfect. The user clarifies
that this stage is animation-only: damage/contact, stagger, XP and additional
Fatigue cost are deferred, with no new NPC bash decision. Current-load state
retains existing sequence data and clears transient motions; no old-save
migration. Audio uses five unmodified Kenney Impact Sounds CC0 files with
original notice, source URLs and hashes. [Current design and test scope](DESIGN/COMBAT.md#own-guard-resources-and-shield-bash--2026-11-05).

## 2026-11-05 — Cupped casting gestures and continuous channel stroke — DECIDED / IMPLEMENTED

Use the user's ten Skyrim screenshots as visual references for own gestures:
cupped preparation, a forward aimed release, inward/upward Self palms, gathered
two-hand preparation, asymmetric empowered aimed release and open Ward palms.
Keep equipment-aware casting hands, actual empowerment permissions and the
free supporting-arm policy. Preserve the own thumb and forearm-pronation fixes.
Subsequent user feedback rejects unnatural ordinary/empowered Self rotation:
keep the inward/upward cue within a natural wrist bend, with elbows below the
hands; the exact world-space palm direction yields to joint alignment.
[Self correction/status](DESIGN/CASTING_ANIMATIONS.md#natural-self-wrists--2026-11-05).
The subsequent ten-frame audit finds the current camera-facing Self palms and
several prepared/empowered poses still unlike the references (KNOWN ISSUE).
"Inward/upward" is not a prescription for two flat palms facing the camera;
reference fidelity remains pending. [Audit](DESIGN/CASTING_ANIMATIONS.md#reference-fidelity-audit--2026-11-05).
User authorizes the next art pass: oblique Self hands, distinct finger curls,
paired cupped preparation, an underhand supporting aimed gesture and cupped
empowered Ward. IMPLEMENTED with scoped validation; user likeness acceptance
remains UNTESTED. [Revision](DESIGN/CASTING_ANIMATIONS.md#reference-pose-revision--2026-11-05).

Channel clips share the release spell's charge/stroke motion. A release spell
waits at READY0.65 for button-up and reaches release0.92. A channel passes the
same compact pose at charge0.65 without stopping and holds terminal READY0.92.
Fit that entire movement into the existing per-spell preparation deadline;
providers retain activation/upkeep/payment. Hold/reassert the exact terminal
key rather than a fractional windup. This supersedes the earlier channel pose
that went directly to extension at0.65. [Design/status](DESIGN/CASTING_ANIMATIONS.md#skyrim-reference-gestures-and-channel-stroke--2026-11-05).

## 2026-11-05 — Charged release poses, separate channel gestures and free supporting arm — DECIDED / IMPLEMENTED

User requests a compact charged pose while holding a prepared release spell,
followed by an active gesture on button-up. Channel spells use separate working
poses, already extended toward the target while their effect is active. Own
release clips retain READY at0.65 and now reach the release stroke at0.92;
per-spell preparation/cost/permission values stay. Player profiled Quick release
uses the existing continuous timeline and commits at its release marker too.
Early/late interruption before that marker refunds through the existing owner.

Park the free non-casting arm in Spell and unarmed Weapon stance as well as the
armed right hand. Preserve an occupied shield/torch arm and both empowered
casting hands. Self gestures must avoid the earlier downward wrist fold.
[Current implementation and validation](DESIGN/CASTING_ANIMATIONS.md#charged-release-and-channel-poses--2026-11-05).

## 2026-11-08 — Per-room limits for overnight guests — DECIDED / IMPLEMENTED

The user chose individual limits for public rooms following the Six Fishes
crowd in Ebonheart. This supersedes the unlimited admission of 2026-11-05.
After checking personal and faction beds, reserve space at the nearest
reachable public room with a vacancy. A reservation counts from departure
through the end of the stay. If all rooms are full, use the resident's usual
local night activity. People based in that room, occupants with assigned beds,
guards on duty and the player can enter independently. Daytime visits and
individual furniture occupancy keep their existing rules.
Retune individual rooms where the ten-night replay shows that reachable
shelters are full. Captives in mixed-use buildings retain native control of
movement around the clock, including when their faction supplies beds.
Use the placed reference and original evidence for an unscripted inmate.
Native quests continue to control release and escort.
[Settlement schedules](DESIGN/NPC_AI.md#base-game-settlement-schedules).

## 2026-11-05 — Armed right hand aside during left Quick/throw — DECIDED / IMPLEMENTED

User requests moving the armed right hand aside during left-hand Quick casting
and left-hand throwing. Share one own static `requiemcastweaponaside` pose and
the existing RightArm lease; preserve the equipped item and native grip. Hold
through left-arm recovery, then return to the native stance. Casting with the
right hand, free hands in Spell stance and empowerment retain their routes.
This replaces borrowing the Self cast's first frame for throws; no dependency
edit or gameplay/balance change. The former quiet-readied policy is superseded by the Nov6 dual idle glows; keep its duplicate-event protection: the public AnimationController hook filters native equip/unequip
start keys before SFP mistakes them for casts. Real cast/release keys and
unprofiled spells pass through. [Implementation and checks](DESIGN/CASTING_ANIMATIONS.md#weapon-aside-and-readied-magic--2026-11-05).

## 2026-11-04 — Bound materialization uses right hand; quiet preparation — DECIDED / IMPLEMENTED

2026-12-01 DECIDED / IMPLEMENTED. Bound Heavy Bow and the Demon, Devil and
Fiend Longbow bindings cast with the left hand, where the bow materializes.
Other Bound Weapons, including the heavy crossbow, keep the right-hand rule.
[Spell and item routes](DESIGN/CASTING_ANIMATIONS.md#bound-bow-casting-hand--2026-12-01).

User explicitly selects the hand in which a summoned weapon appears: Bound
Weapons and their charged item bindings cast with the right hand. Preserve the
existing equipment-before-draw materialization owner and disabled Quick/
empowerment permissions. Explicit `animationHand='right'` is independent from
visual family: ordinary Knock/Touch aimed gestures retain the free-left rule.

The earlier quiet-preparation rule is superseded by2026-11-06: selected-hand
particles start with actual preparation and persist at READY. The body burst
still belongs to committed release, channels adopt hand sustain, and merely
equipping magic now gets the later dual-palm idle presentation. Existing active buffs, costs, preparation,
cancellation and once-only release retain their owners.
[Current casting implementation](DESIGN/CASTING_ANIMATIONS.md#prepared-presentation-corrections--2026-11-04).

## 2026-11-04 — Equipment-aware casting hands; two hands only for empowerment — DECIDED / IMPLEMENTED

User adopts Oblivion-like hand selection for all ordinary spell gestures.
Cast with a free left hand. If the left hand holds an active shield, torch or
other item, cast with the right, including while it holds a weapon. A supporting
two-hand grip can be released temporarily for an ordinary spell gesture.
Use two casting hands only for actual empowered gameplay, which already requires
both hands free. The empowered Ward/Mirror open-palm pose uses those free hands.
Ordinary prepared-only
spells, summons, Bound and Master Rituals all use one hand. Gesture family and
mechanical spell range are independent of hand selection.

This supersedes the older native two-handed normal prepared-only/ritual visual
choices and the proposed two-handed ordinary summon/ritual gestures. The own
set and shared resolver are implemented; no OSSC asset/runtime dependency.
Native basic/empowered Ward routes and palm poses have scoped OpenMW checks;
the full race/equipment visual matrix is UNTESTED. The
existing casting/source owners remain responsible for gameplay. See
[hand-selection contract](DESIGN/CASTING_ANIMATIONS.md#casting-hand-selection--2026-11-04).

## 2026-11-04 — Settlement schedules cover base Vvardenfell — DECIDED / IMPLEMENTED

Include cities, villages, inhabited forts, mining settlements and the four
major tribal camps of Morrowind.esm. Reuse the priority planner and furniture
owners. Keep disputed housing, restricted entrances and quest movement in a
[separate per-placement register](DESIGN/SETTLEMENT_SCHEDULE_REVIEW.md).
[Implementation](DESIGN/NPC_AI.md#base-game-settlement-schedules).

## 2026-11-09 — Quest references allow ordinary night rest — DECIDED / IMPLEMENTED

The user rejects denying NPC sleep solely because they participate in quests.
Use the common night packages for residents with scripts, targeted dialogue
or authored AI. Preserve native daytime control. A live movement/combat owner
or a specific active scene can temporarily take precedence. Captivity
continues to use the prisoner rules until release.
[Night scheduling](DESIGN/NPC_AI.md#base-game-settlement-schedules).

## 2026-11-09 — Two occupants on common bunk beds — DECIDED / IMPLEMENTED

The two standard common bunk models and Dunmer beds 03/09 have independently
reservable lower and upper sleeping places. Extend the existing furniture controller and settlement
planner with the selected berth, including current saves and interrupted
entry or exit. A personal owner or eligible faction member uses the original
access rules. Model geometry provides the tier height.
[Sleep furniture](DESIGN/NPC_AI.md#shared-bed-movements-and-player-rest).

## 2026-11-09 — Four explicit couples share their double beds — DECIDED / IMPLEMENTED

Only Athyn/Domesea Sarethi, Bolvyn/Dilvene Venim, Garisa/Fathasa Llethri and
Beldrose/Favela Dralor share the four reviewed placed double beds. Assign a
separate fixed half to each resident through the existing furniture owner and
night schedule. A missing spouse does not give their half to another NPC.
Garisa joins Fathasa in the manor bedrooms. Other wide beds remain single;
Andrelo and Saren remain pending review. Beldrose can leave his vaults post
for home and return in the morning; this grants no public treasury corridor.

Correct Tuls Valen's reversed sleep against his separately placed pillows
through a per-reference direction, rotating the pelvis and both entry clips
together. Do not reverse the shared model for every placement.
[Implementation and checks](DESIGN/NPC_AI.md#shared-bed-movements-and-player-rest).

## 2026-11-09 — Defer remote settlement task activation — DECIDED / IMPLEMENTED

Keep the territory calendar and existing priority packages. Deliver local
tasks to active/nearby residents; prepare a neighboring room only near its
physical doorway (`settlementSchedule.preloadDoorDistance=768`). Preserve
managed house/shop latches and already started door journeys. Quiet intentions
use the existing saved journey receipts and catch up against current package
conditions when approached. Avoid waking every local script container merely
to put a remote resident to bed.

The user explicitly defers Bolvyn Venim's overloaded armor/sleep problem to
future NPC perk allocation. Do not bypass native movement eligibility or
change his stats, equipment or carrying capacity for this fix.
[Runtime scope and checks](DESIGN/NPC_AI.md#seyda-neen-daily-routines).

## 2026-11-09 — Placed furniture and Morvayn's bed — DECIDED / IMPLEMENTED

Test base-game furniture in its actual loaded scene, with current resource/
record files, not just isolated model copies. Distinguish native clip startup,
sampled geometric findings, safe admission refusals, unsupported/disabled
objects and unverified full visual/physical cycles. Keep per-reference review
results in the [furniture audit](audits/FURNITURE_PLACEMENTS_2026_11_09.md).

Choose Brara Morvayn's own double bed explicitly among her three owned beds.
Use the existing player aisle offsets for NPC bedside fitting as well. An
off-screen fit change must update physical heading and clip together, including
the still-settling case. All chairs/benches require final leg-space clearance;
property watching/hearing yields to the chair owner. Extend the existing
furniture controllers/config; no native placement/ownership/dependency edits.

The subsequent visual review of 163 placed pillow candidates applies 159
confirmed reversals through the same exact-reference direction config. Keep
one false positive and three ambiguous central-bolster placements unchanged.
A confirmed sleeping direction
does not clear separate approach/entry/rise findings. Retain screenshots and
reproducible native collision witnesses in the existing audit workflow.
Record forced-pose visual findings independently from live-route reproduction:
a visible intersection at a replayed frame does not establish that ordinary
gameplay admits the same approach. Obscured/unconfirmed contacts remain open;
never turn a missing or overwritten verification receipt into PASS.

## 2026-11-04 — Ordered settlement packages and shared tavern seating — DECIDED / IMPLEMENTED

A resident's individual overrides precede the ordered role packages. The
first applicable package sets the activity. Arrival in Arrille's common room
allows the actor to take another public seat if the preferred seat is occupied
or obstructed. The shared furniture reservation is authoritative.
[Seyda Neen routines](DESIGN/NPC_AI.md#seyda-neen-daily-routines).

## 2026-11-04 — Private homes open while the owner is home and awake — DECIDED / IMPLEMENTED

In Seyda Neen the placed householder locks their entrance after going out or
going to bed and unlocks it on returning or waking. The mixed-use entrance
at Arrille's stays public. Daytime home breaks, visits to the upstairs tavern
and visits to the downstairs shop use the same settlement timetable.
[Schedule and exceptions](DESIGN/NPC_AI.md#seyda-neen-daily-routines).

## 2026-11-04 — One actor per placed chair — DECIDED / IMPLEMENTED

The player can activate ordinary chairs, stools and benches. NPCs can receive an
explicit sit or stand request. The first request reserves the whole placed
seat for its actor before approach, including when two NPCs request it in
the same frame. A bed and a chair use the same furniture reservation owner.
A wide bench still has a single occupant. A blocked sitting volume prevents
both ordinary entry and the shortcut for a failed walking route. A clear
seated pose under a table permits lateral entry and rise on the same free
side when the frontal motion intersects the table. On a dining bench the
actor faces the tabletop regardless of the side of approach. The [Seyda Neen timetable](DESIGN/NPC_AI.md#seyda-neen-daily-routines) now assigns seats through this owner.
[Chair use](DESIGN/NPC_AI.md#single-seat-chairs-and-stools--2026-11-04).

2026-11-16 chair-at-table refinement — DECIDED / IMPLEMENTED. Fixed-facing
chairs beside a detected table prefer the nearer usable lateral entry/rise,
then the opposite side; if both are blocked, refuse. Reuse the bench dining
support/exit pipeline and existing clips. Ordinary open chairs and stools keep
their current approach. [Implementation and limits](DESIGN/NPC_AI.md#single-seat-chairs-and-stools--2026-11-04).

2026-11-16 natural furniture motion — DECIDED / IMPLEMENTED. The physical
approach accelerates and slows near its final floor waypoint; NPC bed Travel
hands off to the same short walking owner. Final turns ease into the required
heading. Beds, chairs and benches use the existing continuous native stride
for final alignment and matched floor transfer after rising. Keep controls
and a chair reservation until the exit stride finishes. Author contact targets
with continuous tangents and re-solve limbs between poses; preserve planted
contacts, body-side ordering and neutral stand/loop endpoints on both rigs.
Each neutral compensation KF requires its own zero-blend sidecar; this
position correction must take effect with the physical transfer.
Entry/rise take20% longer, with the breathing loop unchanged. Tail clipping is
accepted; body self-intersection is not. No dependency or engine changes.

2026-11-21 built-in bed pillows — DECIDED / IMPLEMENTED / INSTALLED.
The user rejects excessively flat pillow geometry. Preserve the original
Morrowind portable pillow's recognisable contour, length, width and UV at80%
thickness; the permitted reduction is at most one third. Use two original-sized
pillows on wide beds and one on each bunk tier. After the four-bed pilot, the
user explicitly authorized applying this to the other beds and independently
checking them before their later manual review. All35 ordinary models used in
the installed GOTY/Cities world are now covered. Remove only explicitly
surveyed on/in-mattress generic pillows; move collector stock to existing floor
stacks. Keep portable/quest items elsewhere and hammocks. Preserve native bed
identity, scripts, permissions and head direction; reuse the existing fitter,
profiles and owner. No external dependency changes or save migration.
[Rollout evidence and limits](assets/bed_pillows_20261121/rollout/README.md).

2026-11-21 supine-rest refinement — DECIDED / IMPLEMENTED / INSTALLED.
The user approves continuing the lying animation improvements. The ordinary
integrated-pillow supine choice uses a5.6s quieter loop, closer feet, soft knees
and relaxed hands. Correct the rejected hip crease through anatomical knee
planes; preserve original Robert geometry and the accepted prone roll. Extend
the existing fitter/profile, retain runtime/random choice/save ownership and
leave hammocks/main banks unchanged. Native acceptance is bounded to two
ordinary Robert NPC cycles; final user acting approval remains pending.
[Design and evidence](DESIGN/NPC_AI.md#shared-bed-movements-and-player-rest).

2026-11-20 preview correction — DECIDED / IMPLEMENTED. Rigid NPC heads in
furniture previews and support checks use the native static `Head` node under
`Bip01 Head`, including its local rotation/translation. Verify neutral-facing
assembly against the original skeleton before relying on pillow clearance.
Elbow hinge checks require a separate body-relative bend-plane check; numerical
contact passes never override a user's visual rejection.
[Implementation and acceptance](DESIGN/NPC_AI.md#natural-furniture-motion--2026-11-16).

2026-11-16 last-approach correction — DECIDED / IMPLEMENTED. The approach
between the floor waypoint and furniture's standing key must use directional
steps with stationary support feet, rather than translating a pelvis over
decorative leg swings. Reuse the same furniture owner/stride families and
matched transfers. Travel pace follows elapsed time; a repeated float sample
is not permission to accelerate. Invalid bridges cancel without changing the
visible origin. [Contact gait](DESIGN/NPC_AI.md#last-approach-steps-and-foot-plants--2026-11-16-follow-up).

2026-11-16 floor cushions — DECIDED / IMPLEMENTED. Add cross-legged sitting
to the large square/round Static cushions through the existing chair owner,
reservation, walk/transfer, camera and controls. Admit level, supported,
unoccupied pads only; check loose items as well as scenery above the surface.
Small portable MISC pillows keep pickup. No external resource or engine edit.
[Admission and verification](DESIGN/NPC_AI.md#floor-cushion-sitting--2026-11-16).

2026-11-07 furniture presentation — DECIDED / IMPLEMENTED. For player bed/chair
scenes hide only the optional HUD's resource meters and selection captions;
restore them at scene completion. Stable lying/seated poses show persistent
bottom controls in the shared style instead of the old message. Keep native
Wait/Activate bindings, furniture permission/reservation, animation and camera
owners; use action names when their rebound key labels are unavailable.
[Contract](DESIGN/UI.md#furniture-resource-visibility-and-controls--2026-11-07).

## 2026-11-04 — Natural bed sleep admits Nightmare — DECIDED / IMPLEMENTED

The first resident is Teruise Girvayne in her Seyda Neen house. A confirmed
bed-sleep episode is a second eligible source for the existing Nightmare spell.
Its own damage preserves that episode. An ordinary accepted hostile hit or the
end of the night ends the binding before further damage. This extends the
October 11 magical-Sleep-only decision below. Exhaustion and a lying animation
alone remain ineligible. NPC routine sleep keeps ordinary Fatigue. NPCs and the player share Requiem’s
third-person bed movements. Furniture support covers functional beds, floor bedding and bedrolls in the
active content. Decorative furniture requires an explicit sleeping use case.
Player use follows native bed permission and rest rules. On activation the player
walks to a free side and lies down. The 2026-11-16 natural-motion refinement
supersedes the earlier visible shortcut: with Requiem animations installed,
an impossible or stalled walk cancels entry instead of teleporting through
the room. The existing no-own-animation native fallback is preserved.
If the bed has no standing room, the rise returns to the pre-transfer position.
The view stays fixed beside the bed during
the approach and entry. Once lying down, mouse or stick orbits the body. Wait opens
the hours menu, and Activate allows getting up without sleeping. Individual NPC sleep
episodes may ignore movement or wake on audible footsteps. Natural bed sleep
suppresses greetings and player-facing turns in both modes. Hit wake uses a
faster rise and ends the Nightmare binding immediately. Private/public
admission, asking the visitor to leave, pursuit and returning to bed after
departure are separate design work. Teruise retains the original house routine within the [Seyda Neen timetable](DESIGN/NPC_AI.md#seyda-neen-daily-routines). [Night routine](DESIGN/NPC_AI.md#teruise-girvaynes-night-routine--2026-11-04).

## 2026-11-04 — Silent exterior titles and NPC role labels — DECIDED / IMPLEMENTED

The user removes the discovery heading and sound and restricts announcements
to named exterior locations. Interiors produce no announcement. Keep the large
translated name, separator, fade and current-save visit set. This supersedes
the Nov3 interior/header/sound presentation.

NPCs whose visible native name is a generic role (Guard/Ordinator and reviewed
RU/EN equivalents) retain that label before introductions. TES3 has no named-NPC
flag; use exact reviewed role names, not class, faction, respawn or duplicate
record counts. Named guards retain race-until-conversation. Extend the existing
shared RequiemActorIdentity so both hover cards and enemy HUD use one policy.
2026-11-05 IMPLEMENTED: corpse-search and pocket table headings also use that
owner. Death/search/theft reveal no personal name without actual prior dialogue;
no additional introduction state. [Inventory headings](DESIGN/UI.md#shared-introductions-in-corpse-and-pocket-headings--2026-11-05).
Unknown add-on role titles need review/list extension; do not guess names.
[UI contract](DESIGN/UI.md#npc-role-labels-before-introduction--2026-11-04).

## 2026-11-03 — Truthful world actions and location discoveries — DECIDED / IMPLEMENTED

Shop-sign/ACTI classification alone cannot advertise Use; keep its title and
only provider-owned actions. Locked containers/closed doors say Pick lock,
explicit key-only locks say Key required, unlocked targets keep Open/Gather.
Use the existing shared lock resolver without changing actual activation.
Sun’s Dusk native Activate rows belong above the target title, like ordinary
native actions; retain secondary F/R below and preserve disabled/detail state.

The optional Engine UI companion announces first visits to interiors and named
outdoor locations in the top-center Notification layer, with translated title
and a subdued native skillraise sound. Group adjoining exterior cells by native
name/worldspace, ignore unnamed grids, record intro visits silently, and persist
only the current implementation’s visit set. No XP/map discovery or native
record changes, old-save import or new registration. Core/HUD remain independent.
[Contract/status](DESIGN/OPENMW_UI_EXTENSION.md#world-actions-and-first-visit-banners--2026-11-03).

## 2026-11-03 — Actors can cast applicable Requiem spells on the player — DECIDED

An explicit NPC or creature cast can reach the player under the same range, target category, defense and effect rules as a player cast. This supersedes the player-caster and NPC/creature-recipient restrictions in the historical Illusion decisions. The player is immune to all forms of Calm, Fear and Frenzy. Self and object spells retain their targets. Combat AI spell selection is a separate task. [Magic](DESIGN/MAGIC.md#actor-to-actor-spells--2026-11-03).

## 2026-11-07 — Independent potion effect colors — DECIDED / IMPLEMENTED

The user separates bottle-overlay hues from magical schools: Health's restore,
regeneration and maximum glyphs pink, Fatigue's lime green (later refinement), Magicka's light blue;
all three current poison outcomes match the original coated-weapon green
(superseding the initial dark green). Apply these colors in inventories
and Alchemy through the shared bottle overlay, including mixed compositions.
Later request: where a potion has a direct equivalent in the current public
spell catalog, use that spell's actual color. Approved six: Water Breathing,
Invisibility, Cure Common/Blight Disease, Cure Poison and Resist Poison.
Retain explicit resource/coating colors. Later skill-group request: color
lockpicking, pickpocketing, Block and melee/short-blade/ranged damage yellow,
including the existing generic Fortify Skill glyph when shown on a bottle.
This changes art only; no skill levels or recipes are added. Later elemental
request: Fire, Frost and Shock resistance use the exact Fire/Frost/Shock spell
pigments (`de6255`, `80c9ed`, `f2cf61`), through the existing bottle palette.
Similar purposes, native school labels, composite buffs or test spells do not
establish equivalence. Later approved A1/B1 request: Magic resistance uses lilac
`b69adf`, and Poison resistance turquoise `65c6ae`, superseding the latter's
spell-derived Restoration blue on bottles. Five other potion outcomes remain
neutral; five direct spell-color links remain.
Keep the approved silhouettes, actual bottle image and compact layout. This
refines bottle neutrality, without changing spell/school colors or the neutral
active-effect resources and their existing adverse draw tint. No effect/spell
or gameplay change. Initial shades and verification:
[UI](DESIGN/UI.md#potion-effect-colors--2026-11-07).

## 2026-11-03 — Element colors in Destruction — DECIDED / IMPLEMENTED

Fire, shock and frost use separate pigments within the school palette for spells and effect selection. This refines the earlier one-color-per-school rule. The rankless active-effect palette remains neutral across sources. [Visual design](DESIGN/UI.md#experimental-magic-icons--2026-11-02).

## 2026-11-03 — Bottle mixing and three-effect limit — DECIDED / IMPLEMENTED

The laboratory combines any two eligible ordinary bottles of the same quality. Distinct compositions need no shared effect or compatibility list. Matching single effects raise the quality by one tier where available. For bottled inputs, take distinct effects from the first bottle, then the second, keeping at most three. Ingredient brewing keeps at most three unlocked shared effects in selected ingredient / slot order. This supersedes the October 30 requirement to keep every match. Classify and price the retained effects. [Alchemy](DESIGN/ALCHEMY.md#mixing-finished-bottles--2026-11-03).

## 2026-11-02 — Neutral artwork for effects on the player — DECIDED / IMPLEMENTED

The optional HUD and the Active Effects tab use a single neutral palette. The icon identifies the resulting effect across schools, spells, potions, scrolls and equipment. Spell selection keeps the school palette and rank diamonds. Multi-effect spells show the individual results on the player. This supersedes the violet active Light exception. [UI design](DESIGN/UI.md#experimental-magic-icons--2026-11-02).

2026-11-06 refinement — DECIDED / IMPLEMENTED: the optional HUD tints adverse
icons red to match their countdowns. Beneficial HUD icons and all Active Effects
tab icons retain the neutral palette; shared textures are unchanged. Within
the beneficial/adverse portions of one continuous list, sort remaining seconds
descending so expiring rows are lower. Grouped rows follow their nearest
deadline. The later November6 instruction puts held-only rows after all timed
bonuses and before adverse effects. Timed and held sources of the same outcome
use separate rows to honor that position. No boundary gap or separator.
[HUD contract](DESIGN/UI.md#beneficial-first-hud-effects--2026-11-06).

## 2026-11-02 — Casting another spell breaks invisibility — DECIDED / IMPLEMENTED

Player concealment from Requiem invisibility spells, scrolls and potions ends when another spell is successfully cast, including a helpful spell or a self channel. A launched attack counts even if it misses or is resisted. Choosing a spell, preparing, canceling or failing to cast preserves concealment. This supersedes the earlier hostile-only cast classifier. [Illusion](DESIGN/ILLUSION.md).

## 2026-11-02 — School palette and neutral attribute icons — DECIDED / IMPLEMENTED

The experiment changes icon artwork only. Keep all spell and effect records, school assignments, labels, costs, requirements and mechanics intact. Use a neutral visual palette for attribute modification effects and one color per school for public spells. [Visual design](DESIGN/UI.md#experimental-magic-icons--2026-11-02).

## 2026-11-02 — Enemy health belongs to the optional HUD — DECIDED / IMPLEMENTED

Supersedes the temporary core target resource panel. The standalone Requiem HUD shows Health above each visible actor actively attacking the player. Its title uses the localized creature name, or an NPC’s race until a conversation with that individual reveals their name. Core owns the introductions and exposes them to both optional displays. The patched engine companion continues to hide the whole combat hover card. [HUD design](DESIGN/UI.md#enemy-health-above-attackers--2026-11-02).

## 2026-11-02 — Hide the entire combat actor card — DECIDED / IMPLEMENTED

User correction supersedes the earlier Talk-only suppression: a fighting living
NPC/creature has no hover card, including name/race, actions, details or footer.
Use the existing actor-local combat query. Unknown/expired state also withholds
the card to prevent an initial name flash; confirmed quiet state restores it.
Combat suppression bypasses passive hide grace and keeps native/context caption
fallbacks suppressed. Keep corpse Search and introductions. A combat HP bar is
explicitly deferred to a separate task; no new bar is added here.
[Contract/status](DESIGN/OPENMW_UI_EXTENSION.md#hide-the-entire-combat-actor-card--2026-11-02).

## 2026-11-02 — Spell merchant coverage and neutral prices — DECIDED / IMPLEMENTED

Give every spell service a repertoire reflecting its original purpose and
strength. Every public spell must be purchasable without faction membership.
Higher ranks have fewer sellers, with Master spells reserved for powerful mages.
Neutral player-facing quotes by rank are 300 / 1,000 / 2,000 / 5,000 / 15,000
gold before ordinary trade modifiers. This replaces the earlier test prices and
Arrille fixture. Telekinesis is an Apprentice Mysticism spell in the shared
gameplay catalog. Apply the ordinary ranked channel modifiers to its base
10 Magicka/s. [Magic](DESIGN/MYSTICISM.md#telekinesis-rank) and [merchant implementation](DESIGN/ECONOMY.md#spell-merchants-and-rank-prices).

## 2026-11-02 — Plain Activate verbs and combat-aware Talk — DECIDED / IMPLEMENTED

Follow-up user instruction removes Activate/Space labels from Requiem world
prompts, including all recognized Sun’s Dusk providers. Keep the action text
and actual native binding; F/R still describe additional actions. ShiftActivate
shows only its Shift modifier. Hide Talk for a living actor in combat with any
opponent. Keep names, corpse Search and native activation behavior. Read actual
actor-local AI packages through the existing inspector, not aggregate player
danger or Fight/stance guesses. Unknown/expired state must not offer Talk.
[UI contract/status](DESIGN/OPENMW_UI_EXTENSION.md#plain-activation-verbs-and-actor-combat-state--2026-11-02).

## 2026-11-02 — Standalone, opt-in Requiem HUD — DECIDED

Package the replacement player HUD as its own mod for stock OpenMW, independent
of RequiemUI and the patched engine companion. Only an explicitly enabled HUD
data root and content file replace the native presentation. The main mod and
window companion do not register this HUD. [Design](DESIGN/UI.md#standalone-requiem-hud--2026-11-02).

## 2026-11-07 — Keep world-card action text; bottom Goodbye — DECIDED / IMPLEMENTED

The user supersedes action stripping during the existing 0.20s world-card hide
grace. Retain every visible action/title/detail row as a sanitized presentation
snapshot; no stale interaction target, provider callback, input eligibility or
survival presentation lease. Existing replacement/lifecycle/combat gates win.
Use the existing optional Requiem UI theme to move the native localized Goodbye
button to a centered bottom row below both dialogue panels. No engine change
is needed for its placement, and no new theme dependency is added to Engine UI.
Screenshot follow-up: style that original button like the menu action hints,
with the shared Escape keyframe plus plain light Goodbye text, no broad frame.
Nov8 rendering correction keeps the same design/native button, but puts the
passive keyframe/short Esc label into layout Widget properties: MyGUI3.4.3 treats
skin-child properties as user strings and did not initialize those visuals.
[Card contract](DESIGN/OPENMW_UI_EXTENSION.md#whole-card-disappearance-grace--2026-11-07),
[footer contract](DESIGN/UI.md#dialogue-goodbye-footer--2026-11-07).

## 2026-11-07 — Beast appearance removes worn footwear — DECIDED / IMPLEMENTED

The user requests Khajiit/Argonian legs without retained humanoid footwear in
character creation. Before applying a native beast race, request removal of
the exact Boots instance through the existing equipment owner and wait for
actual removal. Keep the item in inventory and every other slot unchanged;
do not auto-equip it when switching back. Use native Race.isBeast metadata,
the existing paused/deferred equipment route and current appearance session/
finish guards. No extra equipment writer, gameplay rule, engine rebuild or
legacy migration. This is the narrow footwear exception to retaining the
creation outfit. [Contract](DESIGN/OPENMW_UI_EXTENSION.md#beast-race-footwear-during-appearance-editing--2026-11-07).

## 2026-11-07 — Appearance action strip and owned-item pickup — DECIDED / IMPLEMENTED

Move the optional live appearance editor's Continue and orbit/zoom instructions
to the existing screen-bottom action strip. E and click use the current native
apply/finish authority; no separate button panel or new input owner. Reserve
the strip above/beyond the full-screen chargen shield and outside movable panes.
Only optional helper support changes in core; ordinary fallback is unchanged.

For world objects whose action was Take, display Steal when the existing context
ownership predicate denies taking. Reuse it through a read-only interface;
do not create another ownership/crime system or change actual activation.
[Contract](DESIGN/OPENMW_UI_EXTENSION.md#appearance-bottom-actions-and-steal-caption--2026-11-07).

## 2026-11-07 — Keyboard selection in All Skills — DECIDED / IMPLEMENTED

Extend the existing perk overview with physical WASD/arrow miniature focus and
E/Enter opening through its current zoom. Use actual miniature rectangles for
nearest-row/column navigation, gold names without new tile borders, the same
mouse focus and existing owner/input gates. Focusing never selects/buys a perk;
holding Open cannot purchase after the page changes. The latest screenshot
revision selects the top-left miniature on each fresh opening. Ordinary
navigation guidance and action keycaps occupy one bottom row; Open appears once.
[UI contract](DESIGN/UI.md#keyboard-constellation-overview--2026-11-07).

## 2026-11-02 — Remove target marker; smooth passive world cards — DECIDED / IMPLEMENTED

The user's follow-up supersedes the marker part of the earlier assisted-selection
scope: remove it, retain the targeting helper. Hold passive world-card content
for .20s after focus loss in both camera modes. Nov7 supersedes only the action
text removal; interaction targets are never held. New targets and menu/object/world lifecycle changes take
precedence. Door titles use the existing engine-translated Cell.displayName;
no native CELL rename or extra localization omwaddon is needed for installed
translations. Missing translations retain source content names.
[Contract/status](DESIGN/OPENMW_UI_EXTENSION.md#passive-hide-grace-and-localized-door-titles--2026-11-02).

## 2026-11-02 — Optional third-person selection and marker — DECIDED / IMPLEMENTED

The user chooses basic assistance selecting a nearby visible target and marking
it. Extend the optional Engine UI world-card owner and native interaction ray;
do not add a parallel activation system. Preserve a valid center target, native
reach and ownership; require line of sight. Context actions and supported public
SharedRay consumers share the acknowledged ray. Keep spell/combat aim centered.
The earlier world-tooltip decision’s no-focus-change restriction is superseded
only for this optional capability. Core, Requiem UI and Sun’s Dusk remain usable
independently. F/R prompts use one shared frame/font with a smaller centered
letter. No third-party mod edits or old-save migration.
[Contract and test status](DESIGN/OPENMW_UI_EXTENSION.md#assisted-third-person-interaction--2026-11-02).

## 2026-11-15 — Shalk lighter bites — DECIDED / IMPLEMENTED

Follow-up: ordinary `shalk` adopts the existing Forager territorial response,
notice800/attack350/disengage1000/lost evidence2s and native Fight/Flee0/0.
Both diseased sources and blighted Shalks retain previous aggressive behavior.
Keep existing Shalk stats, speed,0.45s windup,2s cadence and24/32 bite geometry;
share the existing observer/response/native contact owners.

The user approves120 Health,30 natural AR,25 physical plus10 Fire,24/32-unit
start/contact surface gaps,2s minimum start-to-start cadence and approximately
0.4–0.5s windup (configured0.45s). Extend the existing native contact/cadence
owners; no power attack or separate encounter AI system. Blight keeps common scaling;
the special weakened source keeps its relative Health/damage reduction. Native
movement and existing resistance/disease/fire defenses remain authoritative.
This supersedes the earlier Shalk physical/fire values. Numbers TEST / NOT FINAL.
[Contract and validation](DESIGN/NPC_AI.md#shalk-bites-and-lighter-stats--2026-11-15).

## 2026-11-02 — Alit and Kagouti power attacks — DECIDED / IMPLEMENTED

2026-11-16 scale follow-up DECIDED / IMPLEMENTED: all reviewed Alits use
native base scale0.85; all reviewed Kagouti use0.75 (previously1.00).
Keep their current stats and behavior. Preserve Hit-time physical geometry:
the smaller body itself reduces origin-to-origin reach; existing start/Hit
surface gaps40/48 and56/64 remain, validated with reduced bodies. This explicitly
supersedes the earlier preservation of their original scale.

2026-11-16 follow-up DECIDED / IMPLEMENTED: in visually confirmed player
combat, Alits make one short side approach between bites; Kagouti briefly
brace after a power strike and otherwise pursue directly. Reuse the native
contact executor's navigation lease and the existing animal cadence owner.
This supersedes unrestricted native movement for those short recovery windows,
including the earlier permission to pursue immediately after every power Hit.
Keep attack ranges, intervals, damage, venom and power-only Kagouti AP.
Normal NPC/creature-opponent movement remains native. Numeric tuning is
TEST / NOT FINAL; see the linked contract for scoped validation and limits.

2026-11-15 follow-up. Replace native contact selection for all reviewed Alit
and Kagouti records with the existing shared creature Hit-time surface check.
Start/contact gaps are 40/48 for Alit and 56/64 for Kagouti. Native movement,
power classification and cadence keep their existing owners. These reach
values are TEST / NOT FINAL.

Both families gain normal, standing power and running power attacks. Use the
existing animal attack witness and common Combat damage/Armor/Impact pipeline.
The follow-up sets minimum start-to-start intervals of 2.4 s after a normal
swing and 3.2 s after a power swing. Standing and running power windups both
play at 40% of native speed. After contact, native pursuit can take over
during the recovery animation. These numbers are TEST / NOT FINAL.
Kagouti natural armor penetration is 0% on normal hits and 15% on both kinds
of power hit. This supersedes the previous all-hits AP rule. Keep the designated
head strike's existing conditional knockdown and preserve Alit venom by variant.
[Contract](DESIGN/NPC_AI.md#alits-and-kagouti--2026-11-02).

## 2026-11-02 — Guild fence referrals reveal towns, not names — DECIDED / IMPLEMENTED

Follow-up correction: the user rejects the assistant-added unconditional
Habasi/Balmora recruitment hint and automatic guild-topic teaching. Retain the
original ordinary guild/recruitment replies and their conditions. Remove that
extra native intro and PLAYER hook; previously approved private fence clues
remain rank/referral-gated. Keep Drelasa's reported `%PCRank %PCName` address
corrected to outlander in RU/EN, preserving its native conditions, under the
existing FINAL in-world-dialogue policy. No save/topic unlearning migration.

The user approves existing Ladia Flarugrius (Pelagiad), Elmussa Damori (Caldera)
and Natesse (Tel Mora), unlocked through Habasi (Balmora), Aengoth (Ald-ruhn) and
Big Helende (Sadrith Mora) respectively at public guild ranks2/4/6. A promotion
alone is insufficient: the corresponding leader must provide that city's
referral. Leaders name only the city and suggest asking in taverns about Guild
members. The latest user instruction supersedes the initial direct-name hint
proposal. Local informants supply the member's identity; finding them is an
exploration aid, not an additional forced quest gate.

Use existing native dialogue/journals to save independent referrals. Require
current qualifying membership/non-expulsion in visible trade and GLOBAL final
settlement. Guild fences buy ordinary categories, stolen goods and any contraband
without Speechcraft Merchant/Fencing perks; preserve shared intrinsic non-sale,
funds, ownership and transaction rules. Ordinary traders keep existing policy.
Use existing Barter/purse/claim owners; no new trading system, NPC override or
dependency modification. Initial test purses1000/2000/3000 use the shared saved
24-hour wallet reset. RU/EN authored speech avoids technical addresses. Models
and record checks PASS; native gameplay acceptance UNTESTED.
[Contract](DESIGN/ECONOMY.md#thieves-guild-fences-and-city-referrals--2026-11-02).

## 2026-11-02 — Mudcrabs and Scribs use standard creature behavior — DECIDED / IMPLEMENTED

The user retires the dedicated encounter behavior for the six wild Mudcrab
and Scrib sources. Restore the source Fight/Flee settings and let them use
normal creature behavior. Retain the numeric stat and speed tuning, physical
reach 16/32, and Requiem Scrib poison paralysis for 4 s. For a native Scrib
attack only, defer a physically unreachable windup and permit a short closing
step toward that same target. Native AI retains all encounter decisions.
[Contract](DESIGN/NPC_AI.md#wild-mudcrabs-and-scribs--2026-11-01).

## 2026-11-01 — Side-by-side inventories — DECIDED

Show the player's personal inventory table on the left and a second inventory
table on the right in Barter, contextual pickpocketing, ordinary containers and corpse searches.
Use the personal inventory's category icons, columns and player totals. Each
side filters and sorts independently. Keep the Offer command accessible
with either table filtered or empty. Show price adjustment buttons only with
the Haggling perk and a merchant who is willing to negotiate.
The player's pocket inventory supports
inspection. An actual player activation opens the tables directly for a
verified ordinary, unlocked, untrapped, non-organic container with no script
or opening animation. OpenMW handles activation when these conditions cannot
be confirmed. Perform all chest transfers in the two tables, including
equipped items, owned chests and Take All. Moving the entire equipped stack
unequips it. A partial transfer leaves the remainder equipped. Check the
container's theft permissions on withdrawal and account for stolen copies at
the usual guard confiscation. Depositing in someone else's chest is legal.
Display transfer refusals in the tables. Once OpenMW opens a dead NPC or
creature for looting, use the chest tables for the entire search. Corpse loot
is legal. Follow-up 2026-11-06: remove the separate disposal command and native
window handoff at the user's request. The installed public Lua API has no call
to the engine's complete corpse-disposal operation; raw object removal is not
a substitute for its persistent-body/death-script handling. Requiem's paired
tables do not offer body deletion. Living companions keep their controller.
[Exchange windows](DESIGN/UI.md#side-by-side-inventories--2026-11-01).

DECIDED. Horizontal navigation crosses between panes at their adjoining edges.
Show Favorites only on the player side. Dim and skip empty categories.
Show only items the current merchant accepts in the player's sale list. Mark
pending purchases and sales with an exchange icon at the top of the recipient's list until
the deal is accepted. Use the same quantity picker for all inventory transfers
and dropping items. Ctrl selects one and Shift selects all. Using items from
Inventory and Favorites stays a single action. Mark stolen copies in the bag
and prospective theft in chests and pockets.

Mark every visible copy of a book or note this character has opened for
reading, using its book record. The badge belongs to the common inventory
row and follows the same rule on both sides. Ordinary books remain hidden
from NPC pockets under the existing pickpocket rules.

## 2026-10-31 — Independent inventory, magic and merchant windows — DECIDED

Personal Inventory and Magic use one Requiem layout. Both are available with
Inventory Extender and Magic Window Extender removed from the OpenMW profile.
The Requiem UI picker opens the personal windows. The main mod owns their
contents, vanilla permissions, actions and per-character marks. Keep native
Inventory for protected physical transfers, companions and corpse disposal.
The November 1 exchange decision above updates the ordinary container view. Requiem owns the Trade window,
contextual pickpocket UI and merchant-facing stolen-item provenance.

This supersedes the earlier IE/MWE requirements for equipment presentation,
Favorites sources, merchant transactions and pickpocketing. Earlier entries
below describe the integrations used at the time. Stats Window Extender is an
optional compatibility consumer; the later own Statistics tab does not require
it. No external dependency edit or old-state import.
[Design and scope](DESIGN/UI.md#owned-inventory-magic-and-trade--2026-10-31).

Follow-up 2026-11-06 — DECIDED / IMPLEMENTED. Remove corner Close and panel
item-action buttons from Inventory/Magic and paired Trade/container/corpse/
pocket views. Move actions and the first exchange command to clickable
screen-bottom keycap hints in the shared contextual style. Use actual known
menu keys and the configured Favorite binding; unresolved assignments use the
exact controls-setting name. Add H for Magic Hide/Restore. Keep price controls
with the offer, existing action/quantity owners and saved geometry; reserve
the hint strip during movement/resizing. No new engine dependency.
[Contract/status](DESIGN/UI.md#screen-bottom-inventory-actions--2026-11-06).

Later follow-up2026-11-06 — DECIDED / IMPLEMENTED. Extend the strip to other
owned Lua menus, including Perks, Character/rewards, crafting/services,
Favorites/navigation, chargen and quantity/confirmation. A keycap represents
actual physical input independent of pointer position. Remove the temporary
Mouse Left fallback for click-only callbacks; assign real menu keys or leave
an ordinary unframed control. Native Activate retains its trigger and exact
controls name. Preserve mandatory/transaction gates and structural selectors.
[Contract/status](DESIGN/UI.md#physical-action-hints-across-owned-menus--2026-11-06).

2026-11-07 navigation exception — DECIDED / IMPLEMENTED. The user's screenshot168
removes Select/Close hints only from the four-direction navigation cross. Keep
its original controls and center it without a footer inset. Other strips remain.

Follow-up2026-11-07 — DECIDED / IMPLEMENTED. User reports nonworking perk
purchase/Space and Character Escape closing both layers. Perks now uses explicit
E Learn and Space All Skills; remove the native gameplay Activate purchase hook
and its «Включить» keycap, superseding the native-trigger policy above/below.
Use one Escape latch across raw events, polling and native mode-pop orderings;
return only from Character on the first press, close Perks on a separate second.
Keep the existing registry/point/requirement owner and foreign-mode isolation.
[Implementation/status](DESIGN/PERKS.md#physical-action-hints--2026-11-06).

The two personal windows use sortable tables and show all category icons at
once. Favorites uses the same icon strip. A hovered row is selected. Left click
and E equip, use or ready it. A gold stripe marks equipped gear and readied
magic independently of the selection. Show stack counts beside the name from
two upward and omit equipment durability. Magic lists scrolls and enchanted
items only in its Magic Items tab. Personal Inventory opens with a full-body
view of the character. R drops the selected quantity under the November 1 stack controls.
The personal panel offers item actions directly. Physical exchanges between
inventories follow the November 1 exchange decision above. Weapons and Apparel
both sort by localized subtype. Personal Inventory opens at chest height with
the whole character in frame. Holding the pointer at either horizontal screen
edge rotates the view around the player. Gear and consumption animations keep
the framing stable. Personal item and magic detail titles omit the selection
suffix. The gold stripe identifies equipped gear and readied magic.
The bottom of personal Inventory shows the character's total armor rating,
available gold and carried weight against capacity.
The shared favorite shortcut toggles the selected row's mark and defaults to F.
[Table behavior](DESIGN/UI.md#personal-inventory-and-spellbook-tables--2026-10-31).

## 2026-10-31 — Skill XP in Perks and refreshed increase notification — DECIDED / IMPLEMENTED

Show progress toward the next skill level in all 19 overview tiles and every
opened tree through bars, without numeric current/required XP captions. Read the existing
progression owner, with a full bar at the configured cap. Hide these widgets
under Character/level-reward modals; Class Major/Minor lists remain names only.
Restyle the existing skill-increase notification using the current flat Requiem
theme, retaining its character-XP bar with an explicit label. Preserve skill
gain/chargen rules and timing; no new progression or notification owner.
2026-11-07 screenshot169 refinement: use the Health/Magicka/Fatigue meter's
bronze frame, dark track and upper highlight, with gold Character-XP fill.
Keep the centered character-level caption; remove exact XP figures entirely,
including from inside the bar. Share only the presentation skin in core so
the optional HUD is unnecessary for this notification.
Latest same-day user refinement supersedes the lower panel and character-level
caption: upper-center notification, only skill name/current value plus the XP
meter, no broad backdrop, Skill increased label, Character level label or exact
XP figures. Keep the shared framed meter and existing progression/timing owner.
The later width refinement uses the exact resource-meter responsive width for
the centered XP bar; title space stays independent. Both owners use the common
core width function, with no dependency on the optional HUD.
2026-11-08 Perks refinement: apply that shared framed gold skin to the menu's
character-level XP bar only. Keep its existing header width/placement and XP
caption, scale the18px design-height meter with the menu, and leave all skill
bars unchanged. This is presentation only; progression and timing stay owned
by the existing systems. The later same-day user instruction extends the same
framed18px skin to all19 overview skill bars and opened trees. Retain their
widths, XP owners and captions; give miniature halos more vertical clearance
and place detailed XP beside the skill level above the bar.
Latest overview-only refinement: render those miniature meters at75% width
and height, centered under their skill headings. Detailed skill and character
level meters keep their existing size.
The next detailed-skill refinement shortens only the opened-tree meter from
610 to355 design pixels, matching the character-level meter width. Keep its
left edge,18px height and stroke/insets; captions and compact overview stay as is.
Latest user refinement removes numeric XP text from the character header,
opened skill and Character Class page. Keep level values, progress bars and
non-numeric maximum/unavailable skill statuses. Close the removed header row's
gap; no XP formula, meter size or progression-owner change.
[Contract](DESIGN/UI.md#skill-progress-and-level-increase-notification--2026-10-31).

## 2026-10-31 — Five paid trainer lessons per actual level — DECIDED / IMPLEMENTED

The user requests a maximum of five paid lessons per level, shared across all
trainers. Use actual Requiem character level; unused lessons do not accumulate
and pending level XP does not renew them. Central config:
`leveling.maxTrainingLessonsPerLevel=5`. Persist paid native Trainer events in
the existing character progression owner; keep native training payment/time
and current skill conversion. Gate fresh Training entries and show remaining
lessons in a noninteractive companion panel. Let the admitted fifth lesson
finish its native time progression. No external patch or old-save migration.
The current asynchronous entry guard has a
[known payment race](KNOWN_ISSUES.md#trainer-limit-and-npc-services--2026-10-31);
it does not fully guarantee the intended paid-lesson limit.
[Contract](DESIGN/ECONOMY.md#five-trainer-lessons-per-level--2026-10-31).

## 2026-10-31 — Hide unimplemented spell creation — DECIDED / IMPLEMENTED

The user requests hiding Spell Creation because Requiem does not implement it.
Blank its native dialogue service label in an own LOAD content override and
disable/cancel its window through public UI APIs in the existing service owner.
The native empty-label separator may leave a gap. Keep NPC flags, spell buying
and enchanting unchanged; do not implement a replacement editor or patch an
external dependency. [Contract](DESIGN/UI.md#trainer-counter-and-disabled-spell-creation--2026-10-31).

## 2026-11-01 — Lua world cards and names learned by conversation — DECIDED / IMPLEMENTED

The user's Skyrim references supply compact action/name/metadata composition;
retain Requiem's borderless gold MWUI/context style. The optional companion owns
the replacement card and reference-specific NPC introductions. Reuse native
focus, inventory/Combat stats and the existing context action owner, merging F
actions and known trap/lock information without duplicating mechanics. Reveal
an NPC's native name after actual Dialogue entry; hover/pockets/idle Hello are
insufficient. Persist current introductions without importing historical saves.
Keep world descriptions minimal and omit enchantment prose and weapon AP
(the user's latest direction). Core only exposes
shared presentation hooks and caption coordination; engine remains optional.
[Contract](DESIGN/OPENMW_UI_EXTENSION.md#lua-world-cards-and-npc-introductions--2026-11-01).

## 2026-11-01 — Optional Lua control of native world cards — DECIDED / IMPLEMENTED

The user authorizes extending the optional OpenMW patch to hide all native
crosshair object cards, with a future Lua rendering replacement. Restrict
suppression to the non-GUI world-tooltip branch; retain GUI cards, activation,
native focus and ownership checks. Expose native focus and a renewable short
suppression lease to actual PLAYER Lua only. The separate engine companion
renews it, including after chargen; removing it restores native behavior.
Do not make core Requiem or RequiemUI require this engine. This supersedes older
public-API limitation findings for the optional experiment only, not stock
OpenMW. [Contract](DESIGN/OPENMW_UI_EXTENSION.md#native-world-tooltip-suppression--2026-11-01).

## 2026-11-01 — Wheel zoom and temporary reverse facing — DECIDED / IMPLEMENTED

Replace the full/waist button with continuous mouse-wheel zoom. Give the race
list available left-panel height so ten native races fit normal tall layouts.
Temporarily turn the actual player180° during the existing race hold, restoring
original facing on release; apply to ordinary core and the optional editor.
Preserve position, stats and guard script. Use supported GLOBAL rotation through
same-cell teleport; persist original angles and reissue absolute facing after
load, without old-save migrations. [Contract](DESIGN/OPENMW_UI_EXTENSION.md#wheel-zoom-expanded-race-list-and-reverse-facing--2026-11-01).

## 2026-11-01 — Chest-level race camera, orbit and starting attributes — DECIDED / IMPLEMENTED

The user's newer request supersedes the original body-center eye height. Use
stable standing physics bounds, a chest-level horizontal camera, smooth race
changes, drag/arrow orbit and full/waist-up views. Search an unobstructed initial
angle with actor-aware clearance rather than disabling the scripted dock guard.
Both ordinary core and optional live editor show all eight starting attributes
from the existing race calculator. Keep class bonuses, gameplay stats and NPC
state unchanged; save the current selected view without old-save migrations.
[Contract](DESIGN/OPENMW_UI_EXTENSION.md#stable-orbit-and-two-preview-plans--2026-11-01).

## 2026-11-01 — Edit appearance inside full-body race review — DECIDED / IMPLEMENTED

The user requests direct sex/race/face/hair changes while the camera shows the
actual player. Extend the separate test engine/companion; do not move this
requirement into core Requiem or RequiemUI. Keep the existing race-stage owner.
Expose native playable-race/body-part choices and queued, acknowledged changes
through a private versioned engine API restricted to the early race hold.

Reuse appearance/model rebuilding without the native blanket stat/spell/resource/
equipment reset. Controls update the model in place. Continue waits for the
latest actual appearance and final receipt, then resumes the existing tutorial
without a native race/class popup. Current save/load reacquires a session; old
save migration and post-creation appearance editing remain outside scope.
[Contract](DESIGN/OPENMW_UI_EXTENSION.md#inline-appearance-editing--2026-11-01).

## 2026-10-31 — Separate optional OpenMW UI test build — DECIDED / IMPLEMENTED

The user authorizes a test engine patch and requires all its additional runtime
files to install separately from core Requiem and RequiemUI. This overrides the
earlier engine-build refusal for this specific experiment. Existing startup
menus stay in core; do not make the main mod require the patched engine.

Start with the prepared native race/class-choice modal cleanup on exact
OpenMW f4bec41444. Add a private versioned read-only capability probe and a
separate generated overlay of our own race-preview controller. Reuse its owner;
do not create a second race-stage state machine. No-capability execution keeps
current core recovery. No auto-OK, live appearance or wider engine API in this
prototype. Build/package separately for each platform; the first test is an
independent macOS ARM64 app, without replacing the installed engine/config.
[Contract](DESIGN/OPENMW_UI_EXTENSION.md).

## 2026-10-31 — Gameplay and progression begin at paper pickup — DECIDED / IMPLEMENTED

The user explicitly moves ordinary gameplay, final starting-stat application and
XP from full native chargen completion to receiving the census papers. This
supersedes the older final-native-only stat/XP and gameplay-shortcut rules below.
Keep every open-menu/custom-window/pause and held-key-release guard.

Use the existing staged RequiemLeveling profile and saved startingStatsApplied
commit, not a second progression ledger. Actual BOOK `chargen statssheet` pickup
plus native Inventory permission authorizes a dedicated onUpdate finalizer;
opening the book alone does not. Apply all starting stats/resources successfully
before readiness, then fund the existing five points without opening Perks.
Current save/load, handing away the book and native exit preserve earned progress
and do not repeat application. Casting still requires native Magic/Controls/
Magic-window permissions. Keep native rest and `lua requiemtest` fully-native-
completion gated. No engine/external mod changes or old-save migration.
[Contract](DESIGN/UI.md#gameplay-begins-at-paper-pickup--2026-10-31).

## 2026-10-31 — Dialogue as two visual panels — DECIDED / IMPLEMENTED

User requests IR-like dialogue composition: remove the shared window fill,
put NPC name above topics on the right, and place history in a separate lower
central/left panel. Keep current hidden disposition/Persuasion and our flat
theme. Extend the own native-theme generator with dialogue-specific skins and
layout; retain native name/topic/history/service/input controllers. No external
IR code/assets or installed files are changed. Keep native saved placement,
current saves and other windows. [Contract](DESIGN/UI.md#split-dialogue-panels--2026-10-31).

## 2026-10-31 — Read-only Character sheet in Perks — DECIDED / IMPLEMENTED

2026-11-07 latest Statistics revision supersedes the temporary SWE integration:
keep only the15 resource-formula/current-bonus rows from the user's screenshot
in an always-present Requiem-owned tab. Reuse the existing Requiem display
functions and native Character text viewports. The later hover refinement
retains their14 Requiem-owned breakdowns in scrollable hover popups; the summary
header had none. SWE is no longer a dependency;
its third-party registry/widget projection is removed. Class/Attributes and
the Attributes default remain. Hide the background level/resource summary behind
Character so it cannot overlap the tab headings.

2026-11-08 refinement supersedes the15 combined rows: every scalar is a separate
localized row (34 total), with no Current Bonuses / All sources included header
or None summary. Preserve resource/combat/derived readers and canonical hover
breakdowns; ordinary-defense tooltips now describe the selected resistance.
Keep readable text in18 visible rows with the shared scrollbar and wheel rules.
Live refresh/resize retain list position; wheel over a focused tooltip stays
native description scrolling. No gameplay, SWE dependency or external edits.

Latest same-day refinement: resource headings are Health/Magicka/Fatigue
(Здоровье/Магия/Запас сил), retaining internal statistic IDs. Statistics rows
are ordinary display labels with direct mouse-hover handlers on both the label
and full row; no click/edit focus is required. Keep native TextEdit only for
scrollable descriptions. Advertise hover through a passive, localized Statistics-
only entry in the existing single bottom action row beside Back to perks.

The next damage-tooltip refinement makes each of the four damage bonuses
self-contained: current Strength/Agility contribution + direct effect bonus
and the owner's actual final value. Do not redirect to an Attribute tooltip or
show the other three categories in the selected row. Read the existing
attribute*/pure*/total fields without reconstructing attribute formulas or
estimating full attack damage. Melee/short/ranged use percentages; unarmed uses
flat damage units. The optional SWE summary composes these same four descriptions.

2026-11-07 explicit user refinement: open Character only from the All Skills
overview, using F and its bottom hint. Hide/block it in an individual skill
and during navigation transitions, superseding the earlier tree access and C
shortcut. The later screenshot refinement puts ordinary navigation guidance
in the same single bottom row as the action hints; quest/tutorial prose remains
separate when supplied. The read-only data, ordinary skill navigation and Escape owner remain.

User removes Home reset guidance and the Activate Learn hint, and requests a
Character button inside Perks. Use a modal with Class/Attributes tabs, canonical
class/skill values and all eight effective attributes with their existing bonus
breakdowns. Add identity/race/birthsign, level/XP/points and current resources.
Reuse existing owned readers/presentation; keep purchases and level rewards
separate, one Interface lease, and no gameplay/state/balance change. Removing
the hint supersedes the earlier pending native-binding-label requirement.
Later refinement: hide background skill names/values while Character is open,
including the selected tree title/value, and restore them when it closes.
Open Attributes first and remove Identity/player-name rows. The latest user
refinement removes numbers from class Major/Minor lists entirely (names only),
superseding the preceding colon format. Sheet Escape must return to Perks even when native GameMenu has
already popped its Interface; restore only that empty owned host for this press.
[Contract](DESIGN/UI.md#character-sheet-inside-perks--2026-10-31).

## 2026-10-31 — Standard starting-spell tabs, Back and early casting — DECIDED / IMPLEMENTED

The user requests standard tab styling and Back from starting spells to class
selection, including incomplete choices. Use the shared neighboring-title
selector and preserve valid choices/hold; mandatory school completion applies
to Continue, not Back. This supersedes the original no-Back/two-row design.

Quick Cast being blocked until exterior was caused by the general native-chargen
input gate. Spell input may begin after native Magic menu and Controls/Magic
permission, while every open-menu/custom-editor/pause and release latch remains.
Do not unblock unrelated gameplay shortcuts or change engine permissions. Use
the existing shared input owner/controller, without cell-specific workarounds.
[Contract](DESIGN/UI.md#starting-spell-navigation-and-tutorial-casting--2026-10-31).

## 2026-10-31 — Requiem-owned native window theme — DECIDED / IMPLEMENTED

The user requests our own styling for every window covered by Interface
Reimagined and explicitly chooses to extend the current class/alchemy/perk
style: flat dark translucent panels, ordinary game typography and warm amber
selection. This supersedes the earlier request to preserve IR's appearance,
including the optional IR0.6.7 dialogue skin adapter, when using this theme.
It does not change dialogue rules, native widget actions or gameplay.

Extend the existing optional Requiem UI data root with native presentation
resources; retain the core's required gameplay windows and current helpers.
Use OpenMW native layout contracts and own flat assets, without copying IR
assets or changing installed engine/mod files. Extender windows keep their
existing controllers and supported settings: generic frame/header/button
textures can be themed, but their privately constructed shell colours/alpha
are not replaced through undocumented implementation mutation.

The shared 0.60 outer / 0.50 selection presentation values remain canonical for
owned surfaces. New build-time native palette tokens belong to
balance_config.uiPresentation.nativeTheme. Current saves and localization
remain intact; no migration. [Scope and status](DESIGN/UI.md#requiem-native-window-theme--2026-10-31).

## 2026-10-31 — Perk navigation and overview labels — DECIDED / IMPLEMENTED

User adds WASD alongside tree arrows, Down/S from the lowest perk to all skills,
and initial selection of the starting perk when opening any tree. Use existing
graph coordinates and transition/input ownership, not catalogue string order.
Remove constellation branding, overview title/count and specialization captions;
retain names/current values and the tree/character information. No gameplay,
balance or save changes. Requested actual native Activate key in the hint is
originally blocked: no public native-binding getter or Lua caption expansion
exists in installed OpenMW0.51. Superseded later today by removal of the hint
in the Character sheet request; do not modify external code.
[UI contract](DESIGN/UI.md#perk-navigation-and-quieter-overview--2026-10-31).

## 2026-10-30 — Required Novice spell per selected class school — DECIDED / IMPLEMENTED

The user requests a mandatory window immediately after class choices: one tab
per Major/Minor magic school, with exactly one Novice spell in each before exit.
No selected schools means no window. Specialization/racial bonuses add no tabs;
already-known public Novice spells remain valid choices. Use existing catalog,
class editor/host and current save state; do not restore removed mastery rewards.

Keep choices as a draft through Birthsign Back/Class review. Grant them in the
existing irreversible GLOBAL sign transaction, before13→15 and the Magic lesson,
so changing schools cannot collect extra spells. Persist immutable partial/
complete receipt and exact retry, verify native learning and skip known spells.
Once that final transaction is submitted, lock class/sign edits; retry remains.
No old-save migration, new native records, engine or external dependency edits.
[Contract](DESIGN/UI.md#mandatory-class-starting-spells--2026-10-30).

## 2026-10-30 — Skill values in Perks; no mastery spell rewards — DECIDED / IMPLEMENTED

Show current base skill values in all19overview tiles and every individual tree,
using the existing skill owner and live status refresh. The user explicitly
withdraws obtaining spells through Perks: remove early mastery reward mechanics,
chooser/state/API/config and tutorial promises. Retain ordinary spell acquisition,
known spells, existing perk effects/requirements/points and sleep-level rewards.
This supersedes the earlier two-spell decision below; no old-save migration.
[Contract](DESIGN/UI.md#skill-values-and-removal-of-spell-choices--2026-10-30).

## 2026-10-30 — Teach actual Requiem controls in native tutorials — DECIDED / IMPLEMENTED

User requests power attacks, contextual lockpick selection and Quick Cast with
weapons/settings in the original tutorial prompts, plus an audit of other advice.
Keep original prompts/timing and gameplay; replace only their text through the
existing Requiem-owned builders. Teach discrete melee rather than native variable
charge, default inventory pick selection on locked-object activation and supported
Quick Cast/preparation. Correct outdated food/alcohol/scroll advice and native
menu key literals via ^ActionMenuMode. Preserve every non-message control byte,
class/sign/seal permissions and both languages/PC-gamepad branches.
[Contract](DESIGN/UI.md#tutorial-text-matches-requiem-controls--2026-10-30).

## 2026-10-30 — Test kit only by console command — DECIDED / IMPLEMENTED

2026-12-07 · DECIDED / IMPLEMENTED. The fitting command includes each original
Requiem ring and amulet and activates the cumulative kit's configured carry
allowance. The two commands share one allowance. The fitting command keeps
its own grant event. [Test provisioning](DESIGN/ITEMS.md#console-only-test-provisioning--2026-10-30).

2026-11-28 · DECIDED / IMPLEMENTED. Use a separate console command for
the clothing currently under rework: `lua rqclothes` or `lua requiemclothes`.
After character creation each request adds one of each fitting item. It has
its own global event and does not enable the cumulative developer kit.
As of 2026-12-03 the kit contains twelve items fitted to stock female Robert. It
includes the two Ahemmusa dresses, the Erabenimsun work shirt and trousers,
three Zainab items, the separate Urshilaku wrap tunic and skirt, and the
Mabrigash wrap tunic. The Grazelands road trousers and long-sleeved wrap tunic complete the current list.
The Zainab skirt pairs with either the light shirt or the same complete
shirt with a wrap tunic over it. Both tops occupy the ordinary Shirt slot.
The Erabenimsun patterns are NioLiv's coat and tights adapted by Moranar.

User explicitly requests that all test items, spells and skills be issued only
after a console command. This supersedes earlier automatic cumulative starter
grants while retaining their complete catalogs/configuration. Use the existing
PLAYER console hook and GLOBAL provisioning routes: lua requiemtest, alias lua
rqtest, after character creation. Ordinary class/race stats and starting5perk
points remain. Save explicit test activation for carry effects, not automatic
load-time grants. Staff gameplay record registration is independent of giving
items. Optional chest stocking also requires the command. The sample merchant fixture was superseded by permanent spell sales on 2026-11-02.
Do not revive dormant/unregistered fixtures or purge earlier boosted saves.
[Magic contract](DESIGN/MAGIC.md#console-only-test-spells-and-early-mastery-choices--2026-10-30).

## 2026-10-30 — Optional Perks access and two early mastery spells — DECIDED / IMPLEMENTED

The spell-reward part is superseded/REMOVED by the later decision above; ordinary
optional Perks access and early funding remain current.

The user supersedes forced paper-stage Perks opening: preserve early ordinary
access/five points, open only on player request. Explain the lockpicking perk and
Tower exception in the existing lockpick-pickup tutorial. User clarifies Thief
was confused with Tower; neither sign changes.

Each newly acquired Novice/Apprentice mastery perk in any magic school grants
two free spell choices of that exact school and rank. Higher ranks grant none.
Use existing perk ownership/save state and spell catalog, excluding already
known/private/unfinished/unranked records. Preserve unused choices on defer/load
and consume only after native learning. Present them inside the existing Perks
window. Teach this rule in the original Magic-menu tutorial and remove ring
constant-effect explanations; native tutorial gates/story remain.
[Contract](DESIGN/UI.md#mastery-spell-choices-and-revised-tutorials--2026-10-30).

## 2026-10-30 — Keep native Back usable during race recovery — DECIDED / IMPLEMENTED

The user rejects a one-edit restriction and requests a clickable cancellation
path for the unexpected standard class menu. Yield the Requiem overlay/input,
camera and pause to actual ChargenClass. Retain its real Back/class actions;
do not replace the native modal with a Lua host or pretend to close it. Native
Back returns to appearance editing, not directly to full-body review. Preserve
current recovery state/hold ownership. Repeated native acceptance may still
open ClassChoice; the engine limitation stays documented.

Inset skill numbers within bounded right-aligned viewports. No gameplay changes.
The user's conditional question about building OpenMW does not revoke the earlier
decline of engine edits/builds; the proposal remains unapplied with no approval
pending. [Contract](DESIGN/UI.md#native-class-input-recovery-and-skill-values--2026-10-30).

## 2026-10-30 — Preview first; OpenMW cleanup declined — DECIDED / IMPLEMENTED

User requests no selected-race stripe, a larger nearby card, frontal character,
only skills above the ordinary5 baseline, and review before appearance editing.
Implement presentation in the existing race owner. Use projection shift rather
than moving the eye sideways. Initial review is offered by an own RaceNPC state30
handoff after SayDone, before any native race modal is created; Edit remains the
real native appearance gateway. Preserve native speech/timers and Requiem balance.

User explicitly answers “Оставить OpenMW без изменений” to the proposed engine
cleanup/build. Keep the source patch review-only; no engine changes or pending
approval. Repeated native acceptance can still leave ClassChoice visible/modal:
this is OBSERVED / KNOWN ISSUE and is not fixed by mode-stack changes. Do not
claim native closure from Lua fixture passes or introduce a one-edit restriction.
[Contract](DESIGN/UI.md#frontal-race-review-and-preview-first-entry--2026-10-30).

## 2026-10-30 — Crafting result means a post-action notification — DECIDED / IMPLEMENTED

User explicitly clarifies the request: show standard success/failure messages
after Create (and existing Improve), including while the menu is open. Use the
public ui.showMessage option showInDialogue=false for NPC services too. Remove
the embedded timed/accumulating craft notice; each message describes one action.
Restore always-visible result statistics. This supersedes the hover-only reading
in the earlier entry below. Transaction/perk/tool/XP rules are unchanged.
[Crafting](DESIGN/CRAFTING.md#crafting-ui--current-decision).

## 2026-10-30 — Right-side crafting tools, material tabs and hammer wear — DECIDED / IMPLEMENTED

Replace alchemy's centered modal and smithing's inline hammer choices with
right-side companion windows while keeping main menus interactive. Material
filters use shared neighboring-title tabs; crafting result statistics move into
the standard item hover popup over a compact icon/name target. Remove decorative
underscore dividers from displayed crafting-family text.

Personal crafting and tempering spend one native hammer use per successful
action/batch. Selection/gate checks, failed requests, NPC services and processing
do not spend uses. Keep concrete-instance ownership, single-copy stack handling,
current save state and centralized costs. This supersedes the previously disabled
tool consumption and modal/inline presentation, not recipe/perk/skill rules.
[UI](DESIGN/UI.md#crafting-companion-tool-windows--2026-10-30),
[crafting](DESIGN/CRAFTING.md#hammer-use-and-companion-selectors--2026-10-30).

## 2026-10-30 — Native appearance editor followed by Requiem review — DECIDED / IMPLEMENTED

Keep native race/sex/face/hair selection and its real acceptance. Hide standard
skill/power information; after Preview show the actual player full-body with
Requiem skills and full text racial traits. The user explicitly accepts this
post-commit information timing because native pending race is not exposed.
Style the native list through own namespaced resources in its layout, preserving
engine-required widgets. No engine/dependency edits or synthetic input.

Use the existing GLOBAL chargen bridge to hold/resume the dock race script and
one PLAYER race-phase owner for camera/review. Current state/transaction receipts
and exact owned pause/camera cleanup are mandatory; no old-save migration.
Reuse the shared starting-stat calculator for read-only selected-race baseline
skills; mechanics/balance unchanged. Models TESTED; native acceptance UNTESTED.
[Contract](DESIGN/UI.md#race-selection-and-full-body-review--2026-10-30).

## 2026-10-30 — Probe popup removal and original-tool/book test stock — DECIDED / IMPLEMENTED

Remove item hover popups from the probe chooser; retain its inline information
and selection/inspection behavior. Restrict startup lockpicks/probes to the
original game record IDs, including Skeleton Key and Bent Probe. Keep the five
smithing hammers. Do not purge existing inventory or remove external content.

The explicit user request overrides the ordinary no-starting-books rule for
temporary testing: enable the existing integrated grant of all16 smithing recipe
books as physical items. Reading still teaches knowledge; skill/perk gates stay.
No new grant owner or migration. [UI](DESIGN/UI.md#probe-choice-without-hover-popups--2026-10-30),
[crafting](DESIGN/CRAFTING.md#smithing-books--final).

## 2026-10-30 — Alchemy apparatus subwindow and complete tool test stock — DECIDED / IMPLEMENTED

The later user request replaces the four inline alchemy apparatus columns with
a separate subwindow: one tab per tool type, normal icon/name/quality rows and
full hover details. Compact selected-tool cards open it; selection is immediate,
and Back/Escape retains the brewing draft. Use the same Interface/keyboard owner
and block background actions while open. Smithing lists and brewing rules stay.

Initially extend the existing startup test grant with every loaded lockpick/probe
record (restricted to original IDs by the later decision above),
including Skeleton Key, and all five configured smithing hammers. Exclude the
technical wrench visual and repair prongs. Central toolTestGrantCount=1; repeated
test grants are allowed. No new bootstrap or old-save migration. Native acceptance
remains UNTESTED. [UI](DESIGN/UI.md#alchemy-apparatus-subwindow--2026-10-30),
[test stock](DESIGN/CRAFTING.md#complete-tool-test-grant--2026-10-30).

## 2026-10-30 — Unified alchemy and vertical tool choices — DECIDED / IMPLEMENTED

The user replaces manual Potions/Poisons selection with one brewing route. Keep
every eligible common effect: entirely harmful mixtures are weapon poisons;
any beneficial effect makes a drinkable potion containing all adverse effects
too. Result kind selects the existing potion or poison perk cap, with unchanged
ingredient/skill/apparatus limits. Known-only previews must not reveal hidden
matches through kind, price or quality. Adverse effects add no sale value to a
drinkable mixture; use the existing beneficial-mixture formula without new numbers.

Keep beneficial non-stacking in the existing potion-priority owner. Mixed records
carry inert adverse selectors until consumption; the owner submits their active
counterparts once, through native Poison resistance and the shared paralysis/Cure
witness. No resistance reroll or rebuilding an already-applied harmful effect.
Pure poison coating, Serpent and ordinary/quest/foreign potions retain their routes.

Alchemy effect filters use the current shared centered-title/gray-neighbor tabs.
Each apparatus type and smithing hammer uses a vertical selectable list; the
later decision above moves alchemy's lists into a subwindow. Remove
alchemy underscore dividers and the mode toggle. No external changes or old-save
migration. Focused models TESTED; native appearance/gameplay UNTESTED.
[Alchemy](DESIGN/ALCHEMY.md#unified-brewing-and-mixed-potions--2026-10-30),
[UI](DESIGN/UI.md#alchemy-tabs-and-vertical-tools--2026-10-30).

## 2026-10-30 — Paper-stage perks, startup styling and illustrated signs — DECIDED / IMPLEMENTED

The latest user request supersedes final-chargen-only starting perk availability
and the hidden-MainMenu assumption. Confirm the class in the existing leveling
state before the sign step; expose projected prerequisite skills without native
stat/XP writes. Native paper/Inventory permission funds the same starting pool
and triggers one Perks opening with lockpicking guidance after prompts close.
Keep final starting-stat application at full native completion; remove its late
completion/point toast. No separate confirmation after the restored seal speech.

Use original sign artwork with the one-column/text-effects picker and compact
its geometry. Hide a filterable Alchemy window during early class/sign editing;
its native open handler does not run. A dedicated pause tag belongs only to
this editor; preserve normal menu policy and foreign pauses. Restyle own native
name/race/common MessageBox layouts. Common notices share that appearance;
interactive buttons retain native creation. Full-body race/appearance editing
needs engine support and remains unimplemented, with the larger native head
preview as the current compromise. No mechanical balance/external edits or
migration. Scoped models TESTED; native acceptance UNTESTED.
[Contract](DESIGN/UI.md#startup-presentation-and-paper-stage-perks--2026-10-30).

## 2026-10-29 — Text-only birthsigns and original tutorial menu permissions — DECIDED / IMPLEMENTED

User requests one vertical birthsign list, effects fully expressed as ordinary
text, title only Birthsign, and no duplicate choice heading. Use the existing
canonical13-sign prose/parameters; remove the separate icon/ability renderer.
Keep original-stage flow, effects, pending/Back/save behavior and the existing
shared class renderer. Restore visible native naming by inheriting its skin
color instead of parsing a fontcolour macro as a raw layout color.

Tab/Inventory follows native tutorial permissions after taking the papers,
independently of the stronger gameplay-hotkey ban until chargen finishes.
Expand the existing shared input owner with a UI-only query that still rejects
modes, pause and custom windows. Do not enable native permissions earlier or
remove perk/QuickKeys gates. No balance, external edits or migration. Scoped
models/parser TESTED; native final appearance/input/Tab acceptance UNTESTED.
[Contract](DESIGN/UI.md#birthsign-text-presentation-and-tutorial-navigation--2026-10-29).

## 2026-10-29 — Early editor uses a permitted paused host — DECIDED / IMPLEMENTED

Preserve the requested name→class→original sign timing while fixing native
new-game permissions. Use MainMenu with its native window hidden for unfinished
chargen, and Interface only after completion/debug startup. Keep native Stats
permission and system pause policy unchanged. Frame handlers operate UI and
queued requests through pause; simulation handlers alone apply final stats.
Restore the exact owned host and preserve foreign menu focus. Retain the flat
name panel but restore the original MW_TextEdit native input skin. Models
TESTED; native symptom and blocked-host cause observed, fixed-game acceptance
UNTESTED. [Contract](DESIGN/UI.md#class-selection-flow--native-name-only--2026-10-29).

## 2026-10-29 — Live class values and specialization within Skills — DECIDED / IMPLEMENTED

Use two class pages: Favored Attributes and Skills, initially Favored Attributes.
Choose specialization above the skill groups on Skills. Show one projected value
per attribute/skill, including race/sex and current draft bonuses. Reuse the
leveling owner's starting-stat calculation for a read-only preview available
before native chargen finishes; retain the mutating API's completion gate and
apply once afterward. Profile-only debug edits show actual base values because
they do not apply starting-stat changes. No gameplay balance or save-schema change.

Increase class hover titles/body to 18/16px and their width/body bounds to
500/280px. Remove decorative underscore separators from display text while
preserving the real class name and canonical prose. Description editorial review
is explicitly deferred. Models TESTED; native appearance UNTESTED.
[Contract](DESIGN/UI.md#class-values-and-skill-page-specialization--2026-10-29).

## 2026-10-29 — Class and sign menus at their native tutorial stages — DECIDED / IMPLEMENTED

User requests a Requiem-style native naming window, our class editor directly
before/after it, and our sign picker at the original game's sign step. Choose
name first, then the existing shared class editor while Socucius's class script
is held11. Only confirmation of that draft releases11→12. Restore original sign
speech/timer, then replace the original sign-menu opening with hold13 and our
picker; successful sign application releases13→15. This supersedes the earlier
post-chargen class/sign sequence without replacing native class-name ownership.

Use a compact borderless native layout and already registered MyGUI skins.
Retain engine-required hidden widgets and native confirmation. The early editor
stages choices; existing leveling applies starting stats once native chargen is
finished, preserving its safety gate and debug profile-only behavior. Keep one
class/sign renderer, current-stage draft/HUD persistence and exact lost-ACK sign
receipt; add no migration, balance or external edits. Scoped models TESTED;
native appearance/input/SCPT/timing UNTESTED.
[Contract](DESIGN/UI.md#class-selection-flow--native-name-only--2026-10-29).

## 2026-10-29 — Class choice hover descriptions — DECIDED / IMPLEMENTED

Specializations, favored attributes and skills in the active class editor show
hover descriptions through the existing shared tooltip helper. Reuse canonical
Requiem attribute strings and skill-model descriptions; add only the missing
three specialization descriptions in RU/EN. Keep hover separate from selection,
use the class layer/logical viewport, wrap paragraphs natively, and clean up on
leave/rebuild/close with stale-callback protection. No mechanic, class-profile
or save-schema change. Models TESTED; native rendering UNTESTED.
[Contract](DESIGN/UI.md#class-choice-descriptions--2026-10-29).

## 2026-10-29 — Centered class choices and shared list surfaces — DECIDED / IMPLEMENTED

The latest user screenshot feedback reverses the previous subtle-list/dense-shell
appearance, then asks for a softer difference. Use flatPanelAlpha=0.60 for the
window and itemPickerAreaAlpha=0.50 for the list overlay, including Favorites.
These layers compose to 0.80 effective list opacity; keep the contrast moderate. Remove the class/Birthsign full-screen dimming image
while retaining its transparent input shield. Nonselection class/name/details
and enchanting explanatory/result hosts must not inherit the dense list alpha.

Align class navigation, choices, bottom hints and counts beneath the same axis
as the actual class name. Preserve fixed page/footer geometry and all selection
rules. Follow native Flex axes: align is main, arrange is cross. Correct the
model as well as the implementation; earlier model passes did not verify the
screenshot's horizontal offset. Shared helpers and existing controllers remain
the owners. No gameplay, localization or save-schema changes. Focused models
TESTED; native appearance UNTESTED.
[Contract](DESIGN/UI.md#shared-selection-surfaces--2026-10-29).

## 2026-10-29 — Visible section tabs and vertical favored attributes — DECIDED / IMPLEMENTED

Use previous/current/next navigation in class creation, enchanting and recharge.
The latest user refinement adds a background behind the active title's full
slot, matching the selection body via the shared selectionAreaAlpha getter.
Neighbor titles have no additional fill. Preserve current spacing and captions.
Keep the current title centered, light and 17px; clickable neighbors are gray
and 14px. Cycle through page order without arrows, frames or selection stripes. With two pages, show the single distinct neighbor on its original side
without duplication; with one page, show only the centered title. Use the existing
shared item-picker helper and menu controllers. Enchanting headers stay at list
width. Class pages reserve the same 350px body with 40px navigation and a 16px
gap; duplicate body headings are removed. The user's spacing refinement moves
class counts below the body, separated from navigation, in regular text.
Center each class choice list horizontally/vertically in its fixed viewport;
keep explanatory text in a fixed slot beneath the list, never above it.
Keep class window size and all navigation/body/footer positions stable during
page switches. No text underline separators.
The class heading is “Создание класса” / “Class Creation”; retain the actual
class name but omit “Class Name” and the native-editor explanatory line.
Compress the transparent name block to one 26px row plus 4px vertical padding.
This changes presentation only, not how the native class name is created.
Specialization choices now share the Skills page above their corresponding
columns, retaining one horizontal row and the ordinary selected
left vertical stripe, shared text color and subtle fill. The latest user request
supersedes text-only selection and its separate white/gray palette; remove that
unused branch and config. Keep the current owner and fixed page/hint geometry.
Class favored attributes form one vertical list. Alchemy has no page sequence;
its Potions / Poisons modes use closed adjacent segments while all panels stay visible.
Effect/material filters and apparatus/hammer cycling remain distinct controls.

Preserve drafts, item-list keys, permissions, pending-action guards, normal/debug
class flows and current save/load. Only shared presentation settings are configured;
no gameplay changes or new saved fields. Focused models TESTED; native RU/EN
appearance and interaction UNTESTED.
[Contract](DESIGN/UI.md#visible-section-navigation--2026-10-29).

## 2026-10-29 — Mod shortcuts act only outside menus — DECIDED / IMPLEMENTED

User requests that every configurable Requiem key be inactive whenever ANY
menu is open, including native chargen/text entry, inventory, trading, journal,
perks, crafting and console. Apply the same rule to optional Requiem UI keys
and favorite assignments. This supersedes earlier own-window hotkey toggling
and the configured extra CloseMenus action while a menu is present. Native
Inventory/default Tab/Escape and a window's actual navigation, text entry and
binding capture retain their UI roles.

Use one Requiem-owned gameplay-input gate through the existing PLAYER bridge;
check current UI mode, world pause and custom window focus. Sample held keys
even in paused menus and require release before a later gameplay press. Menu
entry interrupts existing spell/staff/throw preparation through its cancellation
owner, never through a synthetic release. Do not modify engine input, external
mods, input assignments, balance or save schemas. Scoped models TESTED; native
typing/menu/gameplay acceptance UNTESTED.
[Contract](DESIGN/UI.md#gameplay-shortcuts-outside-menus--2026-10-29).

## 2026-10-29 — Compact level choices and direct action caption — DECIDED / IMPLEMENTED

User rejects the side-by-side attribute/resource lists and clarifies that all
eight attributes should form one vertical list. This supersedes two columns of
four and the mistaken horizontal interpretation. Keep compact centered rows,
with full localized names on the left and values on the right.
Place Health, Fatigue and Magicka in one equal horizontal row beneath them.
Set the maximum logical dialog to880x750 while
preserving native reflections, shared selection style and safe viewport margins.
Use “Увеличить на {value}” / “Increase by {value}” instead of “Resource”; the
increment comes from the existing config. Two distinct+1 attributes, one+5
maximum choice and one perk point per committed level remain unchanged.

Repair startup native-window registration for OpenMW's read-only userdata, so
sleep hands off through the public window override without awaiting the delayed
mode poll. No external edits, new state or migration. Focused models TESTED;
native flash/appearance acceptance UNTESTED.
[Contract](DESIGN/UI.md#level-rewards-and-character-summary--2026-10-29).

## 2026-10-29 — Level values, reflections and UI separators — DECIDED / IMPLEMENTED

User requests one visible attribute/resource value: base plus the selected
reward, white for selected choices; no old/new pairs. Add the original level-up
reflections through the installed game's public settings (`Level_Up_LevelN`,
then `Level_Up_Default`), matching native OpenMW. Missing imported text receives
an authored RU/EN Requiem reflection. The message viewport scrolls long native
translations, retaining position across selection changes.

Do not use underscore strings/typographic horizontal rules as UI separators in
future or reworked windows. Use spacing/grouping. Remove decorative horizontal
header/footer/button lines here and middle-dot caption separators; preserve
functional XP bars, prerequisite graph edges and selection indicators.
No progression/balance/save change. Renderer model TESTED; native appearance and
effective imported text UNTESTED. [Contract](DESIGN/UI.md#level-up-reflections-and-separator-policy--2026-10-29).

## 2026-10-29 — Level rewards inside the perk window — DECIDED / IMPLEMENTED

User replaces the old standalone reward window with the current Requiem perk
window, retaining sleep as the gameplay level-up gate. A committed level opens
a reward modal above All Skills: two distinct +1 attributes and one +5 maximum
resource choice, then unobstructed All Skills in the same window. Always show current level, an XP
progress bar and current/maximum Health, Fatigue and Magicka. This implements
the previously deferred character summary; the old reward renderer is removed.

Later user refinement on the same date supersedes the embedded full-page reward
presentation: use a separate centered window over the visible perk overview,
matching the current class editor's shared flat panels and native typography.
One Interface/state owner remains; a dim shield blocks background input. Confirm
removes only the modal. Esc/modal Close still dismiss the owned window and leave
pending rewards for reopening.

Further user refinement: hide skill names and Combat/Magic/Stealth headings
behind the modal. Select two ordinary list rows, each+1, using the existing shared
selection style; no plus/minus controls. One sleep starts sequential single-level
dialogs for all currently affordable levels. Confirming one reward may commit
exactly the next level, with a fresh selection; the same attribute can be chosen
again on a later level. This supersedes the previous one-level-per-sleep behavior,
while retaining the initial sleep gate and FINAL two distinct attributes/+5
resource awards. Existing XP and pending state persist the sequence without a
new queue or migration.

Repair missing perk-point progression: each committed level grants one point
through the existing currency owner (`leveling.perkPointsPerLevel=1`). Filling
XP, rendering and loading grant no point; after allocation, only a successful
commit of the next distinct level can award its next point.
Starting/test pools and purchases are unchanged; no100-point cap or old-level
backfill. Current saves preserve pending rewards, not UI drafts. Models TESTED,
native gameplay/appearance UNTESTED. [Contract](DESIGN/UI.md#level-rewards-and-character-summary--2026-10-29).

## 2026-10-28 — Four directions; Up opens Perks — DECIDED / IMPLEMENTED

User accepts the four-direction navigation and replaces the proposed Character
destination with Perks. Up=Perks, Left=Magic, Right=Inventory, Down=Map. Fresh
arrow opens immediately; mouse hover/click remains supported. Four options only;
Favorites stays separate from the cross (its own shortcut is superseded by the
2026-10-31 native QuickKeys replacement below). Keep the existing native Inventory opening
and Tab/Esc dismissal, held-key guards, permissions and real-time policy.

2026-10-29 user refinement: WASD duplicates the four directions (W=Perks,
A=Magic, D=Inventory, S=Map), with release/fresh-press required for keys already
held when opening. Remove the opening hint. Use a compact dark transparent cross,
native captions and orange hover similar to inspected UiModes, with original
Requiem artwork; no external code/assets are changed or copied. This supersedes
the first pass's arrow-only input and gold geometric-arrow presentation.
Follow-up: center the actual captions inside the visible arrow bodies. Keep the
existing event path and add physical direction polling with the same held-key,
modifier, focus and availability guards, so GUI-consumed letters remain usable.
No external engine/mod patch or change to the one-press selection contract.

Use a guarded public opener on the existing core perk host; it opens All Skills
after confirmed profile without depending on the separate hotkey enable switch.
No renderer duplication or automatic Inventory/Stats opening. This supersedes
the older dedicated-key-only UI wording for this explicit selection. Models
TESTED; native appearance/input/handoff UNTESTED. More character information in
the perk window is an accepted future direction, DEFERRED / NOT IMPLEMENTED;
exact contents have not been chosen. [UI contract](DESIGN/UI.md#four-direction-navigation-with-perks--2026-10-28).

## 2026-10-28 — Implement all thirteen birthsigns — DECIDED / IMPLEMENTED

User authorizes the full birthsign draft, including Lover, then corrects Tower
and Thief: add one virtual learned-perk tier for lock/pickpocket access, including
rank0→1. This supersedes Tower's proposed lock-tier/tool-tier reduction. Tower
without perks admits locks I–II, one real perk I–IV, two I–V; actual tool quality
and trap/key-only gates remain. Thief without perks admits category1, then2/3
with one/two real perks; raw skill5/45/90 and spatial/item restrictions remain.
Virtual ranks grant no perk ownership or purchase prerequisites/graph changes.

Implement the remaining roles at the documented starting values, all TEST /
NOT FINAL. Native sign identities/textures remain; replace their spell lists
with one own constant ability each. Use existing pure/combat/resource/movement/
social/security/poison/conjuration owners, shared absorption and Stunted Magicka.
No daily powers, native Reflect, external edits or old-save migration. Scope
models/native-record validation TESTED; actual OpenMW gameplay/UI UNTESTED.
[Canonical table and contracts](DESIGN/BIRTHSIGNS.md).

## 2026-10-28 — Opposite-sex social bonuses — DECIDED

User requests stronger Silver Tongue and Lover checks against the opposite sex,
then selects implementing the perk now and recording Lover only in the birthsign
proposal. Silver Tongue IMPLEMENTED: ordinary15 plus opposite-sex extra15
(total30; extra tuning TEST / NOT FINAL). Shared native NPC-sex predicate with
existing trade; no scaling of raw skill/magic, cap150 and bribe rules preserved.
Lover remains PROPOSED / NOT IMPLEMENTED at25/40; combined flat bonuses40/70,
raw skill counted once. No other birthsign changes. Models TESTED, native UNTESTED.
[Perk contract](DESIGN/PERKS.md#silver-tongue-social-checks--2026-10-28),
[Lover proposal](DESIGN/BIRTHSIGNS.md#любовник-и-тень).

## 2026-10-28 — Explicit dialogue turns the interlocutor — DECIDED / IMPLEMENTED

User requests facing the player on starting conversation. Core Requiem owns a
smooth local-control turn/standing hold while the actual Dialogue stack remains
open, including its services. Extend the existing dialogue host/NPC observer;
keep incidental rear Hello prevention and pickpocket rules. Release on closure,
target switch, lifecycle/invalid state and lease expiry; threats/control owners
keep priority. Preserve native AI packages and enable state. With UiModes active,
yield to its existing NPC owner. This adds no control owner to optional Requiem UI.
Focused models TESTED; native implementation UNTESTED.
[Contract](DESIGN/STEALTH.md#face-the-player-during-explicit-dialogue--2026-10-28).

## 2026-10-28 — Requiem UI replaces tabToClose — DECIDED / IMPLEMENTED

User replaces external tabToClose with own optional UI behavior. Extend the
existing navigation PLAYER host with an independent master toggle. As of
2026-11-03, Dialogue joins the eight original default window types. The ten
remaining window types are opt-in. Keep current Settings persistence
and RU/EN. Preserve protected/system/chargen modes and existing custom-window
cleanup. Use native Inventory plus physical close-key polling because GUI focus
can consume native triggers. Public API cannot discover the native assigned key:
default extra shortcut is Tab; custom inputBinding must be rebound alongside
Inventory if needed. Clear it to disable only the extra polling route.

Selector ownership and native fallback remain as before. Retain queued opening
to avoid same-press close. Disable only tabToClose content in the current runtime
config/selected launcher profile; do not modify installed dependency files or
import its preferences. Models and standalone native startup TESTED; replacement
native dismissal acceptance UNTESTED at the user's unfinished profile.
[Contract](DESIGN/UI.md#menu-dismissal-replaces-tabtoclose--2026-10-28).

## 2026-10-28 — Convenience UI is an optional companion — DECIDED / IMPLEMENTED

User separates optional convenience UI from required gameplay windows. Move
Favorites runtime/settings/strings into the independent optional/requiem_ui data
root with RequiemUI.omwscripts and its own settings page. Add an original native-
window selector in that companion as the replacement for UiModes navigation.
Keep alchemy/enchanting/smithing/cooking, perks, character/gameplay UI, shared
helpers and the existing real-time menu policy in core.

Use one native-navigation owner. UiModes has no public release/replace hook;
its installed source remains read-only. The new selector declines ownership
when either known UiModes content entry is active; disabling those entries is
the supported installation choice. Favorites can coexist with the old selector.
No camera/auto-draw/NPC-control import. Active launcher settings are left intact.
Current companion bindings save/load; no embedded-prototype or old-save import.
Scoped models PASS; native optional enable/disable and UI acceptance UNTESTED.
[Boundary](DESIGN/UI.md#optional-requiem-ui-boundary--2026-10-28),
[installation](../optional/requiem_ui/README.md).

## 2026-10-28 — Front-only native greetings — DECIDED / IMPLEMENTED

The user's rear-pickpocket test exposed native Hello turning NPCs toward a
standing player behind them. Gate new nearby greetings through the existing
observer/public AI-stat API: front hemisphere allowed, rear temporarily Hello0.
Preserve base Hello, additive foreign modifiers, dialogue activation, routines,
PRIVATE hearing and threat responses. No movement locks or external edits.
Front half-angle90 is TEST / NOT FINAL; native Hello distance is retained.
Temporary idle-voice suppression and completion of already-started greetings
are explicit API limits. Models TESTED; native fix UNTESTED.
[Contract](DESIGN/STEALTH.md#native-greetings-require-a-front-approach--2026-10-28).

## 2026-10-28 — SkyUI-inspired favorites and optional entry keys — DECIDED / IMPLEMENTED

User authorizes a working prototype combining Inventory Extender item favorites
and Magic Window Extender pinned magic, with keyboard assignment inside the
window. Keep marks in existing owners; Requiem owns presentation and current-
character bindings. Use public adapters and existing item-use/casting routes;
spell keys select without casting. Unbound entries remain selectable. Keep
real-time Interface and external dependencies read-only.

Prototype Q is configurable under Requiem / Interface. Reject known custom-key
conflicts and expose the native remapped/quick-slot limitation. Missing exact
instances never select another identical record. Four focused models PASS;
native startup confirmed, window/input/use/current-save acceptance UNTESTED.
[Window contract](DESIGN/UI.md#favorites-window-prototype--2026-10-28).

2026-10-31 refinement — DECIDED / IMPLEMENTED: a row click immediately selects
spells, equips/selects items or uses consumables through the existing owners;
Assign never activates the row. At the user's request Favorites replaces native
QuickKeys through public UI.registerWindow in QuickKeysMenu, following the native
game control binding. This supersedes prototype Q and its separate setting/action;
entry chords remain per character. No engine/dependency change or new UI-control
override. Preserve native Escape/same-button dismissal: close the whole window
and discard unfinished capture, without restoring the mode on that press.
Model checks TESTED; post-fix native acceptance UNTESTED.

2026-10-31 compact follow-up — DECIDED / IMPLEMENTED: use the shared centered
section tabs in a smaller fixed logical window; remove Other as a separate page
while keeping its entries in All. Overencumbrance and stale menu mouse/attack
input are not reasons to reject inventory selection/use. Keep actual gameplay
restrictions and explain each blocker. Scoped models TESTED; native UNTESTED.

2026-10-31 equipment/layout refinement — DECIDED / IMPLEMENTED: show all five
tabs simultaneously, retaining shared page styling, and remove the column-header
strip so tabs directly meet the list. Favorite weapons/armor/clothing now toggle
equip/unequip (including enchanted wearables). Reuse public UseItem plus the
existing equipment reconciler's exact-instance removal request. Selection/use
keeps Favorites open and refreshes the existing list; native close/foreign-menu
ownership remains. Supersedes prior neighboring-only tabs, no-unequip and
close-on-activation behavior. Native correction UNTESTED.

2026-10-31 — DECIDED / IMPLEMENTED. The left gold stripe identifies equipment
and active magic. Hover moves the same focus as the arrow keys. A click or Enter
uses the focused entry. Remove the equipment captions and repeated footer name.
When a Favorites action returns worn gear to a stack, keep the original row and
key if the transfer to one existing stack can be verified. The extenders still
own the marks.

2026-10-31 — DECIDED / IMPLEMENTED. Pressing an eligible key or chord assigns it
directly to the highlighted, visible favorite. Transfer the chord from its former
owner, or clear it when the highlighted entry already owns it. Keep the existing
navigation, confirmation and dismissal controls. Remove the Assign buttons,
footer actions and hints. The row's key label shows the result.

2026-10-31 — DECIDED / IMPLEMENTED. Reserve W/A/S/D for movement and Favorites navigation,
including modified chords in the assignment restriction. Plain W/S select
rows and A/D cycle through the five tabs. Show thirteen rows at full size and
fewer on short screens.

Plain physical E also confirms the focused favorite. Reserve E and its
modifier combinations for every Favorites entry.

## 2026-10-28 — Rear-context pickpocket and live gameplay menus — DECIDED

User replaces the prior FINAL Sneak+Activate/victim-detection rule: the shared
context HUD offers pickpocketing from behind a living reachable NPC with the
existing Nimble Fingers root perk. No stance or target/bystander detection gate.
Keep categories/perks/skill/level gates, deterministic transfer, XP and stolen
provenance. Turning/leaving reach closes quietly and rejects pending transfer;
no caught/crime consequence. See [Pickpocket](DESIGN/PICKPOCKET_AND_LOCKPICKING.md).

User also explicitly requests Requiem-owned unpaused gameplay menus compatible
with UiModes, and confirms main menu/console must retain pause. Use supported
UI pause policy and align the two existing UiModes options through storage;
no dependency code edits or blanket engine unpause. See [UI](DESIGN/UI.md#gameplay-menus-without-pause--2026-10-28).

## 2026-10-27 — Rats and Kwama Foragers: response and movement — DECIDED / IMPLEMENTED

2026-10-28 follow-up: user explicitly selects physical bite reach32 for the10
reviewed rat sources and48 for the3 Foragers. This supersedes native-only contact
and the no-owned-bites constraint below for this exact cohort. Extend the existing
Predator attack executor/receiver and shared physical-surface geometry; do not
change global fCombatDistance128, weapon Reach, notice/attack/leash distances or
other creature sources. Native successful contacts are suppressed before native
disease/block/shield processing; one actual Hit-key surface receipt enters the
same victim Combat. Preserve native-style carrier disease transfer and existing
elemental-shield retaliation in their shared owners. Healthy rats still flee;
their foreign/native attacks, if externally forced, use the same short contact.
Current owned action/serial state saves and recovers; no old-save migration.
[Current bite contract](DESIGN/NPC_AI.md#short-physical-bites--2026-10-28).

The user approves the proposed detailed pass. Healthy wild rats flee without
retaliating; diseased/plague and blighted rats remain aggressive. Kwama Foragers
attack at close range and abandon a broken chase; blighted variants are faster
and more persistent. Scope is13 exact reviewed official sources, not every
`rat` substring/tag. Rerlas pets/Pack Rat, Telvanni quest rats, corpse records and
TD/OAAB additions retain their previous behavior.

Extend the existing stealth observer and exclusive navmesh runner; retain the
common sight/hearing evidence, Illusion/summon/foreign-package authority and
native contact/disease/Combat damage path. Healthy fleeing creates no Combat
package. Fleeing and lost-sight pursuit use copied evidence, not hidden live
target coordinates. Cleanup targets the episode's own opponent; do not erase
Follow/Escort/routines. No new attack rolls, synthetic bites or special powers.
The `aware` state must turn on the spot toward its copied qualified heard or
confirmed distant-sight point through the existing runner; hearing alone does
not start Combat or a new approach route. Fresh nearby visual confirmation
hands this stationary lease back to native Combat. Existing per-profile memory
ends quiet attention; healthy rats retain fleeing instead of this turn.
The user subsequently approves noticeDistance1000 for all healthy, diseased/plague
and blighted rat profiles (previously600/1000/1300). This is the initial response
gate for qualified sight/hearing, not a guaranteed noise detection radius.
Preserve the common hearing formula and separate attack/disengage distances.

OpenMW creates an internal return-home `AiInternalTravel` package when Combat
starts from Wander; the public AI API exposes it as `Unknown`. Capture package
identities immediately before/after our own Combat start and admit only newly
created targetless `Unknown` packages from that transaction. Preserve their
native return routine on release and retain transient identity ownership while
the package remains present. Preexisting/foreign `Unknown`, Follow/Escort/Travel
and unrelated Combat remain guards. Do not serialize native package userdata or
guess its identity after current-version load: clean up our saved Combat target
and let the preserved native return routine finish before another takeover.

Healthy escape may opt into the shared runner's `PartialPath` handling only
when the reachable endpoint increases distance from the copied threat point by
at least80 units. Other runner consumers retain full-path-only behavior unless
they explicitly opt in and provide their own validator. Exhausting the configured
escape angles holds NoAttack for2s, then permits another bounded attempt with
the existing navigator retry throttle. Repeated perception polls do not bypass
this deadline; a failed route must not become a permanent frozen fallback.

All tuning belongs to `creatures.smallAnimals`. Fixed normal-run targets are
95/100/110% for healthy/diseased/blighted rats and90/100% for ordinary/blighted
Foragers, relative to the neutral unarmored Player run baseline, without live
opponent scaling. The existing movement owner compensates the audited native
Run/Walk root-motion ratios. Attack animation duration targets1.1/1.0s and
1.3/1.1s retain native cooldown/contact; these are approximate bite cadences,
not guaranteed damage intervals. HP/Fatigue/armor/damage/traits remain approved.

Prevent original native aggression from racing the observer by authoring Fight0
for only these13 sources, with Flee100 for healthy rats and0 for attackers.
This explicitly supersedes AI-field preservation for those two fields only;
scripts, diseases, source assets and AI packages remain preserved in main/RU/EN.
The reaction-failure repair permits native Strength minimum41 only for
`rat_blighted` and `rat_cave_hhte2`, centrally in animal source profiles. Their
own preserved Black-Heart Blight can drain40 Strength; the remaining minimum1
gives capacity5, enough for native meat loot. Preserve higher source Strength,
the actual disease/drain and ordinary external immobilization. Rat natural
bites do not use native humanoid/weapon Strength scaling; authored HP, Fatigue,
armor and damage are unchanged. Native derived Fatigue may still recalculate
from STR/END. This is an exact source repair, not a general Strength floor.
Current-version state/ownership must save/load; no old-save migration.
[Design](DESIGN/NPC_AI.md#rats-and-kwama-foragers--2026-10-27).

## 2026-10-27 — Poison paralysis causes native knockout — DECIDED / IMPLEMENTED

The user explicitly requests falling from poison paralysis. Replace the poison
receiver's owned native Paralyze contribution with `poison-paralysis:<activeSpellId>`
in the existing Combat-owned native knockout ledger, through its common facade.
This applies to crafted weapon coatings and Scrib bites on Player/NPC/Creature.
No second resource owner, fake hit, forced animation, AI override or native
Paralyze: the latter would freeze the real knockout animation clock.

Retain the same native marker/zero-Poison Cure witness, effective Poison
Resistance<50%, dynamic resistance checks, source lifetime, first-source episode
and10s post-applied-episode protection. Do not add physical Impact force/admission
or its separate immunity to poison. Sleep/physical leases remain independent;
attacks do not wake poison paralysis. Inactive actors release technical holding
without inventing source expiry or immunity, then resume only a live receipt.
Current saves adopt the exact Combat lease without reinjection; failed restores
remain retryable. No previous-version migration or new balance numbers.

The engine owns fall/lying/getup and ordinary native KO consequences. Recovery
animation may outlast the unchanged poison lifetime. Basic native Player Scrib
entry/release/recovery TESTED; other actor poses/Cure/overlap/save gameplay
UNTESTED. [Contract](DESIGN/ALCHEMY.md#poison-paralysis-causes-native-knockout--2026-10-27),
[evidence](data/animal_balance/20261027_poison_knockout.json).

## 2026-10-27 — Runtime trait packages and approved animal abilities — DECIDED / IMPLEMENTED

The user approves category-tag -> species -> variant -> individual assignment
and the animal ability table, including poisonous attacks for both Netch sexes.
Perform these assignments in Lua at runtime; no Reqtificator/native CREA change
is needed. Extend the existing racial-effect reconciliation owner to creatures,
using central balance.actorTraits, exact reviewed animal identities, native
Ability records and saved ownership ledgers. Tags remain facts, with an explicit
package catalog deciding which facts grant abilities; no new unreviewed undead
or other-category balance is implied. NPC racial traits retain their rules.

Reuse common Combat/Impact for natural AP, designated heavy/head/running attack
permission and final successful-hit venom/fire; reuse native poison and the
existing poison-paralysis receiver for2s Scrib paralysis and10s target repeat
protection. Current Cure Poison can remove paralysis through a zero-Poison
witness composed into the same current source, including crafted coating procs.
No guaranteed physical control, native Reflect, second resistance formula,
parallel attack AI, world scan or resource refill. Preserve authored disease,
quest/service/AI and Good Beast regeneration; no old-save migration. Numeric
TEST / NOT FINAL; native gameplay UNTESTED.
[Contract/table](DESIGN/NPC_AI.md#runtime-trait-assignment--2026-10-27).

## 2026-10-27 — Creature MR parity and living Spirit Bear — DECIDED / IMPLEMENTED

The additive Magic-to-Element formula below is SUPERSEDED by the independent
layers decision of2026-11-08. Creature parity and Spirit Bear classification
remain; see [current contract](DESIGN/ATTRIBUTES.md#independent-magic-and-elemental-resistance--2026-11-08).

The user explicitly requests both repairs found by the animal-ability audit.
Reuse the Player/NPC ordinary Magic-to-Element helper for creatures before
caps: raw positive MR sources add to each elemental resistance through the
existing saved correction ledger. Preserve elemental weaknesses/overcap/caps,
current humanoid source policy, native creature attributes/resources and other
defenses. No new multiplier, cap, stat owner or balancing numbers.

Exact `bm_bear_spr_unique` must not become undead through its English display
name. Apply a narrow correction in the canonical additive classifier, keeping
actual native undead type, explicit/runtime tags and genuine ghost families.
Detection's existing living category and all native names/data/scripts remain.
No dependency/native-addon edit, registration, save schema or old-save migration.
Native gameplay UNTESTED. [Defense](DESIGN/ATTRIBUTES.md#creature-magic-resistance-also-protects-against-elements--2026-10-27),
[classification](DESIGN/NPC_AI.md#creature-elemental-defense-and-spirit-bear-classification--2026-10-27).

## 2026-10-27 — Special animal physical stats — DECIDED / IMPLEMENTED

Apply the approved special table to all28 previously excluded living animals.
Extend existing central profiles/source map, native creature builder and common
Armor/AP total: six rows reuse ordinary species profiles and seventeen new
profiles bring coverage to115 source IDs/47 profiles. Preserve the previous87
ordinary sources and28 blighted variants; only10 corpse templates stay out.

Good Beast retains900HP and native Restore Health5/s, preserving its quest's
Health>800 threshold. Preserve other scripts/AI/quest hooks, souls, non-table
stats, abilities, movement, models, loot and services. No global boss multiplier,
new controller, blight inference or soul rebalance. All three native attack slots
receive the approved fixed physical base; AR remains in Lua. The preceding
pending-special exclusion is superseded. Current save/load remains without
old-save migrations/refills. Numeric TEST / NOT FINAL; native gameplay UNTESTED.
[Full table/invariants](DESIGN/NPC_AI.md#special-and-quest-animal-stats--2026-10-27).

## 2026-10-26 — Animal physical stats and natural armor — DECIDED / IMPLEMENTED

Apply the user-approved30-family table to87 exact official animal records,
including ordinary disease variants and native wolf/bear summon templates.
Ordinary disease keeps species stats; blight adds4 levels, Health×1.4 and
physical damage×1.45 rounded to nearest integer, retaining Fatigue/AR. Named
specials without an approved row and corpse templates are excluded; the
explicit Snow Wolf/Snow Bear rows are included. No blanket TD/OAAB enrollment.

Keep all numeric tuning/source profiles in central creatures.animalBalance.
Extend the existing native creature builder for level/Health/Fatigue and fixed
damage in all three native slots; use the existing common creature Armor/AP
owner for natural AR. No separate reduction layer, native Shield/Reflect,
generated animal registry or periodic stat writer. Existing hound behavior and
controlled55/85/75 attacks remain; preserve other attributes, souls, abilities,
diseases, scripts, loot and AI. Special magic awaits a separate pass; the
2026-10-27 decision above covers the28 deferred living profiles. Current
save/load remains; no old-save migration/refill.
Numeric TEST / NOT FINAL; models/native parsing TESTED; gameplay UNTESTED.
[Full table and scope](DESIGN/NPC_AI.md#approved-animal-stat-baseline--2026-10-26).

## 2026-10-26 — Upper material capacity reserve — DECIDED / IMPLEMENTED

The user approves Glass300, Adamantium340, Indoril340, Ebony380, Daedric600 and
Stalhrim800 for weapons and armor. Lower materials and clothing stay unchanged.
This supersedes the matching initial capacity values: Ebony nearly fits the
whole Golden Saint400 soul, while Daedric/Stalhrim provide reserve for stronger
souls. Keep min(capacity, actual soul), all effect coefficients and the ordinary
reference400. No doubling perk or exceptional-soul multiplier is added.

Use the existing central Lua capacity owner, equal across armor parts/weapon
subtypes, preserving native/replacer records. Existing source, recipient, soul/
perk/gem gates, fixed profiles, charges and current-created stored strengths
remain unchanged. In particular, real native1000/1500 souls are still blocked
by Master600; their admission/balance needs a separate decision. No old-save
migration. Numeric TEST / NOT FINAL; focused models TESTED; native UNTESTED.
[Design](DESIGN/ITEMS.md#upper-material-capacity-reserve--2026-10-26).

## 2026-10-26 — Natural enchantment strength with Golden Saint reference — DECIDED / IMPLEMENTED

The user explicitly rejects strict effect-strength limits. Remove every
per-effect maximum and the global raw50 ceiling. The strongest ordinary
reference is the best currently eligible base plus a Golden Saint soul,
native400; calibrate existing per-effect linear coefficients to this scenario.
Do not silently replace effect caps with a400-soul clamp. Stronger special
souls await separate balancing; retain their existing values and current
perk/service gates rather than granting or banning them in this task.

Compute raw floor(min(logical capacity,actual soul)/10), minimum1; linearly
convert and round to the effect's units, minimum1; Master pairs keep60% of each
single result with integer rounding. Keep reserve/cost/fees based on raw budget.
All67coefficient targets preserve the preceding strongest ordinary endpoints;
lower-capacity recipients can lose former plateaus. One scale still serves
each passive across Armor/Clothing, preserving material/capacity differences.

This supersedes the capped-strength decision below. Existing world/artifact
effects, unique/slot/learning protections, fixed staff/active profiles and
aggregate gameplay caps remain. Current-created records retain stored strengths;
no old-save migration or external/native-addon edit. Numerical TEST / NOT FINAL;
focused model/consumer checks TESTED, native balance acceptance UNTESTED.
[Current design](DESIGN/ITEMS.md#player-created-enchantment-strength--2026-10-26).

## 2026-10-26 — Balance crafted enchantment strength against world items — DECIDED / IMPLEMENTED

HISTORICAL: the explicit caps in this pass are SUPERSEDED by the user's natural
Golden Saint reference decision above. Preserve its audit as baseline evidence.

After material capacities and the comparison audit, the user authorizes the
strength pass. Central per-effect weapon/passive scales replace raw-unit weapon
strength and the temporary apparel coefficients. Keep existing capacity, slots,
source/unique protections, soul/perk gates, charges/service prices and fixed
staff/active forms. Do not change world-item effects or require all artifacts
to exceed master-crafted items in every individual component.

Compute the capped single-effect magnitude/duration first, then apply Master's
existing60% fraction to each final component, rounding to whole units/minimum1.
Raw powerValue remains the existing payment/service budget. This explicitly
supersedes the old raw-before-unit dual calculation and weapon1..50 conversion;
skill still adds no direct magnitude multiplier. Shared creationPlan remains
the owner for preview and self/NPC GLOBAL commits. All numerical settings are
TEST / NOT FINAL. Native gameplay acceptance UNTESTED.

Audit compatible full outfits. Crafted visual reduction stays at15per source,
so six allowed slots total90 rather than reaching complete visual invisibility.
Existing aggregate caps and additive per-piece AR stay unchanged; item cap2 is
not a global18AR limit. Effects/price/rarity of found gear and all unique forms
remain untouched. Current-created strengths persist exactly on save/load;
no old-save migration, native base-addon/dependency edit or new controller.
[Design and numerical examples](DESIGN/ITEMS.md#player-created-enchantment-strength--2026-10-26).

## 2026-10-26 — Strictly rising perk trees without crossing branches — DECIDED / IMPLEMENTED

Every positive perk prerequisite must lead strictly upward: the dependent node
has a lower normalized y than each parent. Separate branches cannot cross,
overlap along a segment, touch an unrelated endpoint or pass through another
perk. Lines may meet at their actual shared prerequisite/dependent node.
Keep every real requirement and its visible link; do not remove dependencies
to simplify a layout.

Correct authored coordinates in the existing registrations, shared by the full
tree, miniature and zoom. Audit all19trees; eight require changes, eleven retain
their positions. All199perks/189links, gameplay callbacks, costs, balance and
current-save format remain unchanged. Whole-owner geometry/lifecycle models
PASS; native OpenMW visual acceptance UNTESTED.
[Catalogue contract](DESIGN/PERKS.md), [window](DESIGN/UI.md#2026-10-26--requiem-owned-perk-window).

## 2026-10-26 — Overview-first perk menu with unframed skills — DECIDED / IMPLEMENTED

User requests All Skills immediately on every menu open, replacing the default
Destruction tree. Build only the overview initially; do not select/fetch a tree
or construct its description until a miniature is chosen. Remove Back to Tree
and its last-skill shortcut from the overview. Tree pages keep All Skills for
reverse zoom. Reopening always starts from the overview.

Show just each skill's caption and actual constellation on the sky: remove the
rectangular tile background as well as the previously removed rules/counters.
Keep invisible click bounds, real graph/ownership styling and geometric zoom.
This supersedes earlier initial-Destruction/Back behavior. No balance, save,
registration or external dependency change; native acceptance UNTESTED.
[Window contract](DESIGN/UI.md#2026-10-26--requiem-owned-perk-window).

## 2026-10-26 — Zoom into constellation; remove learned counters/tile rules — DECIDED / IMPLEMENTED

User clarifies that a smooth transition means enlarging the actual miniature
constellation into its tree and shrinking back, rather than a page fade/slide.
Implement geometric star/halo/link interpolation with shared static endpoints,
soft page-chrome fading and no world-camera manipulation. Preserve one Interface
lease, live purchase requirements and transition cancellation/input guards.
Keep the moving graph clipped between its tile/full-graph bounds; the footer
Close button remains outside that viewport. Native acceptance UNTESTED.

Remove learned/total text everywhere in the perk UI, including miniatures and
tree subtitles, and remove each overview tile's yellow top rule. Learned stars/
links still indicate ownership; point currency and skill-level labels remain.
This supersedes progress captions and fade/slide-only transitions in the prior
pass. No balance, save, requirement, registration or external dependency change.
[Window contract](DESIGN/UI.md#2026-10-26--requiem-owned-perk-window).

## 2026-10-26 — Full-width skill constellations and native perk text — DECIDED / IMPLEMENTED

User requests a description-fit fix from screenshot070, a full-width All Skills
view without the previous perk card, actual constellation miniatures and smooth
transitions. Use native fixed multiline/wrapped text and a read-only measured
scroll document, not character-count height estimates. Keep that document as
an independent child Element so star pulses cannot reset scrolling.

Populate all19miniatures from the current registry's actual199nodes/189links
through one read-only batch overview; no separate perk catalogue or fake shapes.
Show names/progress and retain ownership/availability styling. Fade/shift pages
inside the same Interface lease, blocking transactions during transitions and
cancelling transient work on close/load/mode changes. No new input action,
third-party asset/source edits, balance or save change. Native acceptance
UNTESTED. [Window contract](DESIGN/UI.md#2026-10-26--requiem-owned-perk-window).

## 2026-10-26 — Available perk paths and selection glow — DECIDED / IMPLEMENTED

User follow-up supersedes the selected-node underline and learned-only bright
paths from the preceding UI pass. Remove the underline, slightly brighten the
selected star/halo and softly highlight links toward perks currently available
to learn. Completed paths remain brighter than available paths; locked paths
stay dim. Derive availability from existing graph state, never from selection.
No prerequisite, acquisition, points, balance, localization or save change.
[Window contract/status](DESIGN/UI.md#2026-10-26--requiem-owned-perk-window).
Native visual acceptance UNTESTED.

## 2026-10-26 — Permanent perks and owned-menu input/visibility — DECIDED / IMPLEMENTED

User explicitly forbids perk refunds to match Skyrim/Requiem progression.
Learned perks are permanent: remove Refund UI and refuse public refundPerk and
respecPerks with no ownership/currency/effect mutation. This supersedes the
reversible acquisition exposed during Framework detachment; no balance/cost,
requirements, perk IDs, dependencies or current-save schema change.

Learned nodes must dominate visual focus: fixed bright gold ownership, modest
selection marker, bright links only between learned endpoints. Selection does
not highlight links to either predecessors or future children. Keep all
prerequisite lines. Hide the universal point requirement from the card and its
repeated description header while retaining the actual gate and global counter.
The remappable native Activate trigger («Включить» in RU Controls) learns the
selected available perk through the same handler as Learn; no hardcoded key.
[Canonical contract/status](DESIGN/PERKS.md), [window](DESIGN/UI.md#2026-10-26--requiem-owned-perk-window).
Native refinement acceptance remains UNTESTED.

## 2026-10-26 — Complete equipment world summaries — DECIDED / IMPLEMENTED

The user's newer instruction explicitly supersedes the earlier same-day empty
contact-selector presentation: show every equipment power briefly in world
hover, as on Eleidon's Ward, rather than an incomplete subset. Inventory keeps
full descriptions. Actual CE rows and active primary identities remain; missing
Lua-owned properties receive inert named rows derived from existing profiles.
Contact-only static, player-created and Bound weapons share the same exact
summary helper and private real payload owner. Zero baseCost makes descriptors
contribute zero native AI/cost; they grant no gameplay, VFX or learnable effect.
Existing source/payment/learning checks exclude only verified metadata.
Native range suffixes must reflect the described recipient: victim contact
properties use Touch; actual owner effects use Self. Inertness does not justify
labelling victim damage "On Self". The private gameplay payload is unchanged.

Volendrung's intrinsic Impact gets a display-only CE carrier linked by the
replacer-preserving generated patch. Its physical property remains independent
of magic/charge. No other balance changes, external edits or old-save migration.
Keep the intentionally hidden Daedra curses and Barilzar quest-script identity.
Focused LOAD/consumer models TESTED; native world/UI/gameplay UNTESTED.
[Current contract](DESIGN/ITEMS.md#complete-equipment-world-summaries--2026-10-26).

## 2026-10-26 — Requiem owns perks; remove Perk Framework dependency — DECIDED / IMPLEMENTED

User explicitly approves detaching now after the owned constellation trial.
Requiem owns registration, requirements/dependency metadata, learned state,
points, purchase/refund/cascade/respec, current-state persistence and UI.
Extend the existing RequiemPerks owner and its funding ledger; do not create a
second ownership/currency authority. Preserve existing perk IDs,199definitions,
19trees,189positive links, prices and gameplay callbacks. Existing consumers
keep the same gameplay interface; isActive reads registered funding directly.
The historical perk_framework_integration.lua filename remains the registered
PLAYER state owner, without any external Framework lookup/import.

The owned window provides all trees and Learn/Refund. All Skills is an internal
tree selector. Remove the old menu bridge rather than transferring Interface to
another mod. Disable OverhaulErnPerkFramework.omwscripts in the active OpenMW
profile; leave external code/data/assets and inactive profiles untouched.
No old-save import, migration or fallback; current-state save/load is mandatory.
This supersedes earlier Framework ownership/UI descriptions and references to
Framework-specific graph requirements: the same graph now belongs to Requiem.
[Design and test status](DESIGN/PERKS.md). Native acceptance remains UNTESTED.

## 2026-10-26 — Load-order Reqtificator and conservative mod imports — DECIDED / IMPLEMENTED

User explicitly approves a standalone generator preserving record replacers
and reporting unresolved materials. Balance remains in installed Lua owners;
an independent Go executable embeds Lua and emits a final TES3 transport patch,
optional exact runtime metadata and RU/EN HTML/JSON reports. Ready executables
target Windows/Linux/macOS amd64/arm64; users need no separate language runtime.
[Contract and status](DESIGN/REQTIFICATOR.md).

Resolve active independent records in load order, excluding old generated
output and stale copies of originals in Requiem's own addons. Preserve winning
models/icons/body parts/scripts/header flags/unmanaged bytes; intentional
Sanguine-template and cursed-source appearance rules remain explicit. This
preservation policy resolves the audit's unowned silver flags and Ten Pace
script/body-part discrepancies without inventing new balance values. Keep the
three base addons unchanged; the last-loaded generated patch restores the
independent winning fields while applying existing native-required fields.
Capacity remains Lua-only. Reviewed ENAM links use the current owned profiles;
unreviewed effects are preserved and reported, never silently deleted or
converted to guessed effects. Shared original ENCH records are not cleared.

New items require a selected first-defining plugin (`--include-mod`). Exact
reviewed rules precede unanimous same-model/kind/subtype evidence; ambiguous
items remain Basic/unknown with a report and no automatic crafting, tempering
or source-learning permission. Installed TD/OAAB libraries are not wholesale
imported. Runtime reuses equipment_stats and existing source/capacity owners.
No third-party edits, item-instance replacement or old-save migration. This
supersedes the earlier pending transport proposal and the experiment-only
scope of the 2026-10-16 offline compiler, not its performance measurements.
Models/host CLI TESTED; native OpenMW/replacer acceptance remains UNTESTED.

## 2026-10-26 — Material-based enchantment capacities — DECIDED / IMPLEMENTED

User approves all capacity tables before tuning enchantment strength. Capacity
follows material; light/medium/heavy materials should have a modest ascending
advantage, while Stalhrim is the highest and exceeds Daedric. All armor parts
of one material use equal capacity; existing recipient restrictions already
distinguish slots. No new per-slot armor multiplier. Existing pauldron and
Shirt/Pants/Skirt prohibitions remain. [Approved numeric scale](DESIGN/ITEMS.md#material-enchantment-capacities--2026-10-26)
includes comparable-tier class comparisons, equal weapon-subtype capacities,
clothing quality/type values and robe premium. The initial Stalhrim400/
Daedric340 and other upper-material numbers are superseded by the later
[reserve decision](DESIGN/ITEMS.md#upper-material-capacity-reserve--2026-10-26).
User follow-up supersedes the initial native bake: capacity must be applied
in Lua tables/accessors, without original-item record overrides. One central
`enchantingMvp.itemCapacity` table and shared `enchanting_rules.capacity` serve
1444exact source identities and8staffbases. Existing crafted/tempered/coated
origin ledgers and exact cursed-Daedra mapping retain material identity;
unmanaged third-party items keep winning native values. Invalid registered
origins fail closed. The initial bake was removed from all3addons; the normal
builder no longer writes capacity. Older unrelated native overrides remain
a separate compatibility limitation. Numeric tuning TEST / NOT FINAL;
model/no-native-write validation PASS, native gameplay UNTESTED. Existing effect-strength
conversion, found ENCH payloads, soul/perk/staff thresholds, learning/slots,
prices/physicals/scripts and current save ownership stay. No dependency edit,
old-save migration, new key/controller or registration.

## 2026-10-26 — Armor price/strength/access pass — DECIDED / IMPLEMENTED

User explicitly authorizes immediate price and strength corrections for all
armor, following the apparel/weapon approach. Audit408official+8approvedcraft
imports; price410non-Bound IDs through the existing armor economy and native
AODT writer.104exact prices (102enchanted+2plainAuriel), three incomplete family
values and Clavicus30Speech/20Barter supersede earlier numeric preservation
for these fields only. Source/class/physical/craft/learning/script/distribution
rules stay. [Exact contract and table](DESIGN/ECONOMY.md#armor-prices-effect-strength-and-access--2026-10-26).

No uniform artifact multiplier, native effect-cost scoring or parallel runtime
price owner. Verified access informs prices; no inferred scarcity from name,
native flags, list rank labels or museum duplicates. Other effects remain.
Preserve fixed donation gold and actual-restoration NPC recharge5%formula.
All3ownaddons bake the same final prices; new EN copies receive authored names,
required master headers append without shifting old indices. External masters
remain read-only. Current save/load stays; no old-save migration. Balance TEST /
NOT FINAL; scoped validation PASS, native gameplay UNTESTED.

## 2026-10-25 — Museum shields match originals — DECIDED / IMPLEMENTED

User approves exact main-version effects for Tribunal Eleidon/Spell Breaker
museum aliases. Same private constant ENCHs, source-protected/nonlearnable;
preserve native museum scripts/flags/world identity. Extend existing exact
Guard-resource and blocking-Ward source matching with explicit alias IDs and
registered temper origins, no parallel controller. Eleidon Block10/Health100/
Guard-ready5HP/s; Spell Breaker Block10/MR20/blocking Mirror200WP-200WP/s.
No native Reflect/old on-use payload, new payment/perks/AI, external edit or
old-save migration. Add2simple startup copies; numeric balance unchanged and
native gameplay UNTESTED. [Contract](DESIGN/ITEMS.md#museum-shield-parity--2026-10-25).

## 2026-10-25 — Four artifact cuirasses / multiple auras — DECIDED / IMPLEMENTED

User approves Lord MR25/Poison75/0.2%maxHP/s; Ebony Fire50/MR20/Armor25 AND
Poison Aura5HP/s; Savior MR40/Poison75; Dragon Fire75/HP75/Stamina75, all constant.
2026-11-05 DECIDED / IMPLEMENTED amendment: the user removes Ebony's Shield25
from both the main and museum copy. Fire50/MR20/Poison Aura5HP/s remain.
All4museum aliases match; all8 protected. [Exact contract](DESIGN/ITEMS.md#four-artifact-cuirasses-and-independent-equipment-auras--2026-10-25).

Extend the existing shared equipment/Cloak provider to explicit Armor and
Clothing slots and multiple independent families. Ebony+Vampiric+one spell
Cloak coexist, same range/targets/tick; poison uses common victim defenses,
never heals, and has no Destruction perk/XP/Magicka or native poison payload.
Keep a neutral unique/nonlearnable marker; native Reflect remains forbidden.
Preserve source/scripts/economy, add4main startupcopies, no external changes,
new controller/registration or old-save migration. Numeric values TEST / NOT
FINAL; native gameplay UNTESTED. Book-prose correction remains a later RU/EN pass.

## 2026-10-25 — First ten cuirasses — DECIDED / IMPLEMENTED

User approves ten constant worn replacements: Merisan FPregen25%; Chiding FP25;
Heart Wall MR10%; Chest of Fire Fire15%; Therana Carry50; Dreugh FP50; Erur-Dan
HPregen50% (0.1% maxHP/s at current base)/FPregen25%; Mountain Spirit Armor10;
Soscean HP50; Hand Armor10. [Exact identities/policies](DESIGN/ITEMS.md#first-ten-enchanted-cuirasses--2026-10-25).
First4ordinary sources teach their exact existing forms; remaining6 stay
protected, including script-sensitive ordinary Hand and registered tempers.

Use existing worn/native ARMO/resource/regen/combat/source owners. One exact
Therana Body-carry exception does not widen crafting. Preserve all names,
physicals/economy/source ENCHs/quest/scripts and grant10startupcopies. Allnumbers
TEST / NOT FINAL; gameplay UNTESTED. No new heal formula, controller, external
edit, registration, raw skill/attribute, native Reflect or old-save migration.
Four major artifacts/museum aliases were subsequently completed in
[the artifact pass](DESIGN/ITEMS.md#four-artifact-cuirasses-and-independent-equipment-auras--2026-10-25).

## 2026-10-25 — Remaining six helmets — DECIDED / IMPLEMENTED

Latest user choices supersede the earlier unimplemented alternatives: Oreyn
Health75/Stamina75; Silver plain Health (TEST25 selected); Bear Scent unique
passive Life (previously proposed50feet retained); Heartfang Ranged10%/visual
notice−15%. User permits either Bearkind proposal: select flat H2H5/allmelee10%.
Keep the unchanged first proposal for Hand: Restoration cost−10%, ordinary
faction script-sensitive source. No activation, raw attribute/skill bonus or
native Reflect. [Exact profiles and scope](DESIGN/ITEMS.md#remaining-six-enchanted-helmets--2026-10-25).

Preserve source/museum identity/scripts/economy, protect all7 from learning and
add6main startup copies. Exact authored Head exceptions never widen crafting;
Life uses the existing passive owner. Numeric tuning TEST / NOT FINAL; native
gameplay UNTESTED. No new AI, external edit, registration or old-save migration.

## 2026-10-25 — Seven bound-armor helmets — DECIDED / IMPLEMENTED

User approves replacing all seven ordinary demon/devil/fiend helmet effects
with full eight-piece Bound Armor on selected-item use, no shield, base120s
and five casts per full charge. Add only full-set traits: devil helm MR15%;
devil cephalopod/mole crab Requiem spell absorption15%; fiend helm Shock25%.
Demon variants have no extra trait. Source helmet is replaced by the bound
helmet, so traits must belong to the generated suit rather than its source.
Existing bound perks apply with item virtual school skill25. Do not introduce
native Reflect, another activation key, spell payment or a new lifecycle.

Ordinary source learning teaches plain `item_bound_armor`, Head-only; fixed
conditional traits stay with their found source profiles. Native selectors are
private/inert; shared original records and all physical/economic/world data
remain. Central numbers TEST / NOT FINAL. Current saves retain suit source,
no old-save compatibility. [Implementation](DESIGN/ITEMS.md#seven-bound-armor-helmets--2026-10-25).
Native gameplay UNTESTED; inherited NPC selected-use/full-suit parity remains
an explicit issue rather than a claimed supported behavior.

## 2026-10-25 — First ten enchanted helmets — DECIDED / IMPLEMENTED

User approves the [first ten helmets table](DESIGN/ITEMS.md#first-ten-enchanted-helmets--2026-10-25)
under the new recipient matrix: Holy Fire fire-spell damage10%; Wounding ranged
damage5%, renamed RU «Шлем стрелка» / EN “Marksman's Helm”; Storm Destruction
cost reduction5%; Merisan Restoration cost reduction5%; Velothian Magicka
regeneration25%. These five ordinary sources may teach only their exact existing
forms. Icecap keeps Frost Resistance30%; Frald replaces native Reflect with Magic
Resistance15%; Gotren gets Conjuration cost reduction10% and Daedra summon
duration25%; Masque gets Speech checks20 and Barter15%; Bloodworm gets
Conjuration cost reduction15% and undead summon duration50%, including its
Tribunal museum alias. These protected sources do not teach enchantments.

All are worn ConstantEffect/Self, duration/area/cost/charge0; no activation,
raw skill/attribute bonus or native Reflect. Values are TEST / NOT FINAL.
Use central `enchantingMvp.helmetPassives` and the existing common worn/native
ARMO/source-learning owners for Player/NPC/biped consumers. Preserve identities,
source ENCHs/other users, physicals/economy/capacity/scripts/quests and existing
protection classifications; named quest gear is not automatically an artifact.
Add only exact Icecap/Frost and Frald/Magic authored-location exceptions, without
opening generic resistance crafting on heads. Add10 simple main-item startup
copies; museum alias shares mechanics and is not another startup grant.
No new system, dependency edit or old-save migration. Native gameplay UNTESTED.

## 2026-10-25 — Apparel and armor enchantment recipient matrix — DECIDED / IMPLEMENTED

User approves the complete [recipient matrix](DESIGN/ITEMS.md#apparel-and-armor-enchantment-recipient-matrix--2026-10-25)
for all55 ordinary passive apparel forms,13 active utilities and existing weapon
Attack Speed when used on apparel. One developer-facing
`enchantingMvp.apparelSlots` policy in the central balance config owns anatomical
recipient categories; the existing shared rules must enforce it in item-first/
effect-first previews and authoritative self/NPC-service commits. Keep source
learning, unique protection, provenance, capacity, perks, effect counts,
charge/payment and current-save ownership independent and unchanged. Newly
enabled apparel Attack Speed uses central `perPower=0.2`, minimum1/maximum10%
(TEST / NOT FINAL); existing weapon raw-power1..50 behavior and all other
magnitude scales remain unchanged.

Retain the global bans on every Armor pauldron and Clothing Shirt/Pants/Skirt.
Enable Belts; Shoes share the footwear matrix with armored Boots, superseding
the earlier Muffle-only Shoes exception. Both glove/gauntlet/bracer hands share
the hand category. Robes inherit the union of body and greaves permissions
because they already replace cuirass/pauldrons/greaves, without extra effects or
capacity. Muffle remains footwear-only. Unarmored Armor may go only on qualifying
Clothing (robe/gloves/shoes/belt/jewelry), never onto Armor that disables its own
bonus. General Attack Speed gains hands/jewelry; its weapon route stays intact.

Ordinary authored items should generally follow the same matrix. Preserve15
exact audited authored exceptions in central `apparelSlots.authoredExceptions`,
including ordinary `belt of iron will` MR10 and `belt of wisdom` Magicka25;
these do not grant generic crafting permission or alter learning protection.
The linked design lists all affected IDs/effect keys. Previously explicit unique
designs remain individual exceptions. Speech/Barter/Smithing/Light remain
ordinary but nontransferable; unique Guard healing/fatigue/drain, blocking
Mirror, Vampiric aura, plot scripts and authored drawbacks do not become player
enchantment forms. No native Reflect, equipment Night Eye or transferable
Paralysis. No found-item strength/economy rebalance, old-save migration or
external edit. Unreviewed native helmets/cuirasses await their own review.

Reference research: official Requiem6.0.2 retains Skyrim's ordinary ENCH
WornRestrictions lists; its Stability restriction is body/feet/shield/jewelry.
This is background for the approved Morrowind matrix, not a runtime dependency.
Shared rules, PLAYER slot tooltips and authoritative creation are implemented.
Independent matrix, authored367-source and actual-menu models PASS; native
gameplay remains UNTESTED. Detailed validation is tracked in the linked design.

## 2026-10-25 — Slave bracers impose constant Silence — DECIDED / IMPLEMENTED

User chooses permanent Silence on both original Slave bracers. Either worn
source prevents ordinary spells; use native Silence1 and the existing exact
equipped-effect ledger so Magic Resistance cannot remove the drawback. Preserve
the shared Silence gate's scroll/item exceptions and already-maintained rules.
No maximum-Magicka penalty, drain, new casting gate or controller. Correct actual
LBracer/RBracer types/hand slots and private CE links; existing Player/NPC/biped
and current applied-ledger save ownership handle equip/remove/foreign effects.

These ordinary prison items remain nonlearnable and excluded from crafting/
tempering. Preserve IDs/native physicals and all slave/Dilborn release scripts.
Adapt the one explicit lore response's RU/EN property wording via the existing
own-addon text pipeline while retaining key/removal text and all native logic.
Add2 startup copies, update2 review rows; all22 official enchanted armored hand
items are now reviewed. No external edit, new binding/registration or old-save
migration. Native gameplay UNTESTED.
[Contract](DESIGN/ITEMS.md#slave-bracers-permanent-silence-armored-hands-complete--2026-10-25).

## 2026-10-25 — Second ten armored hand items — DECIDED / IMPLEMENTED

Approve the [next10 gauntlet proposal](DESIGN/ITEMS.md#second-ten-armored-hand-items--2026-10-25)
with Bonedancer weapon attack speed5% in place of movement speed. Boneweave AR10;
Glory left AR15/right unarmed5; Hand left all melee5%/right weapon speed5%;
Randagulf left weapon speed10%/right all melee15%. Both Wraithguards retain AR10,
Blight50%, elemental/Poison10%, increase MR10→20% and replace native Reflect with
our Guard-triggered100WP/100WP per second Mirror, free of Magicka/item charge
and extra physical DR. Use the one existing actor-owned Ward pool and extend
its equipped-source adapter to authenticated gauntlet type/hand slots.

Four ordinary Bone/Hand sources permit exact existing form learning; Glory,
Randagulf and Wraithguard remain protected. Preserve native identities, shared
source ENCHs and Wraithguard scripts/Keening-Sunder safety/repaired first-equip
injury. Central values, existing RU/EN/bonus/Combat/Guard owners,10 simple startup
grants and current-save ownership; no external edits, new controller/native
Reflect or old-save migration. Numeric tuning TEST / NOT FINAL; gameplay
UNTESTED. Only2 Slave bracers remain for separate review.

## 2026-10-25 — First ten armored Horny Fist items — DECIDED / IMPLEMENTED

User approves permanent flat unarmed damage2 for each weak netch/padded/
bonemold item and3 for each strong netch/chitin item,10 records total. Ordinary
sources may teach the existing hand_to_hand_damage form. Reuse shared worn,
source-learning, Combat and native ARMO systems; bonuses sum before normal
combat modifiers. Preserve native identity/physicals/world/shared ENCHs and
other12 hands, no placement for orphan strong right Netch. Add10 startup copies.
No new activation/effect/controller/dependency edit or old-save migration.
[Contract/status](DESIGN/ITEMS.md#first-ten-armored-hand-items-horny-fist--2026-10-25).

## 2026-10-25 — Implement two enchanted greaves — DECIDED / IMPLEMENTED

User approves constant carry weight50 for Therana's Daedric greaves and ordinary
Armor Rating10 for Her Hand greaves. Hand is ordinary faction equipment and
may teach the existing Shield archetype; Therana unique quest reward stays
protected. Use existing worn/pure carry/ordinary AR/source-learning owners and
shared native ARMO builder, with private links preserving shared source ENCHs,
paired Therana cuirass, item identities and quest reward. Snow greaves remain
blank; no TD/OAAB expansion, extra activation, Ward/Mirror/native Reflect,
physical/economy/Smithing edit or old-save migration. Add2 startup originals.
[Contract/status](DESIGN/ITEMS.md#reviewed-enchanted-greaves-official-scope-complete--2026-10-25).

## 2026-10-25 — Implement remaining enchanted boots — DECIDED / IMPLEMENTED

User approves the remaining boots table. Apostle/museum share held Levitation
1200 charge at10/s (120s); Dwemer300 at10/s (30s), same0.5s packets/skill25.
Conoon constant movement10%/Fatigue50; Hand Impact20; Wolfwalkers movement10%/
Fatigue regen50%. Retain existing Ten Pace Muffle100 and Blinding Speed's last
approved custom Blind100/native Speed200. Supersede their previous remaining-
boots proposal status; do not apply the excluded Blinding Speed40% proposal.

Extend selected-item armor support through existing channels/payment/levitation
and common ARMO builder, with exact source/type/payload checks and equal alias
mechanics. No extra key, worn requirement, Magicka/XP or native payload. Ordinary
Hand boots permit Impact learning; named special Wolfwalkers/Conoon and artifact
sources stay protected. Preserve native IDs/physical/economy/quest/museum/source
ENCHs and current-save owners, no old-save migration or dependency edits.
[Contract/status](DESIGN/ITEMS.md#remaining-enchanted-boots-official-scope-complete--2026-10-25).

## 2026-10-25 — Shared Blind darkens Player; Blinding Speed boots — DECIDED / IMPLEMENTED

User requests noticeable partial Player darkening from our existing Blind and
the same effect on Boots of Blinding Speed. Use one read-only Player consumer
of `requiem_illusion_blind_penalty`, not native Blind or global screen fades.
Central TEST visual cap60%, square-root strength curve,0.2s in/out; world-only
noninteractive layer below HUD, hidden in UI/pause and reset on load/death/error.
Original/museum boots become custom Blind100 with original native Speed200
preserved. Ordinary spell defenses/power20/40 and shared physical75% cap/NPC
vision remain; enabling Player mental-spell reception or NPC casting is outside
this request. Other six boots and the earlier proposed40% speed change are not
approved by this narrow change. Preserve identities/source ENCHs/museum script,
unique learning protection and current-source save ownership; no old-save migration.
[Implementation/status](DESIGN/ILLUSION.md#2026-10-25--shared-blind-player-darkening),
[boots](DESIGN/ITEMS.md#boots-of-blinding-speed-use-shared-blind--2026-10-25).

## 2026-10-25 — No enchanting any pauldrons; clear snow armor — DECIDED / IMPLEMENTED

User explicitly clarifies a global recipient prohibition for ANY left/right
Armor pauldron, including ordinary/mod/generated sources, every effect/perk and
self/NPC service. Supersede their previous inclusion in general Armor creation.
Use common shared type/selection/commit gates and RU/EN reason; no dependency
or native-capacity patch. Remove ENAM from all16 Snow Wolf/Snow Bear pieces and
two Hand pauldrons; retain original capacity/physical fields/shared ENCHs. The
12 non-pauldron snow pieces remain eligible blank bases under existing rules.
Reuse existing native ARMO builder, recipe outputs and service/gem-use routes;
no new controller, old-save migration or unrelated price/balance edit.
[Contract/test status](DESIGN/ITEMS.md#snow-armor-unenchanted-all-pauldrons-forbidden-as-recipients--2026-10-25).

## 2026-10-25 — Final three enchanted shields — DECIDED / IMPLEMENTED

User approves the [final table](DESIGN/ITEMS.md#final-three-worn-shields-official-enchanted-scope-complete--2026-10-25).
Darksun block10/heldFatigue5 per second/Mirror100-100/maxMagicka-100, retaining
original Player vampire5HP/s script; Hand block10/Impact20; Goblin block5/held
Health1 per second/movement-10%. All numeric tuning TEST / NOT FINAL. Extend
existing actual Guard resource restoration and one-pool Mirror, no native
Reflect/NightEye/activation key. Maximum-Magicka penalty is capacity-only,
floor0 and no refill on removal, preserving positive Fortify semantics/current
save ownership. Hand is ordinary faction gear and teaches both components;
other two remain protected. Physical fields/scripts/first20/Smithing and rejected
shield-bash state stay. Official23 enchanted-shield scope complete; native
gameplay UNTESTED, no old-save migration or dependency edit.

## 2026-10-25 — Second shield batch and held blocking powers — DECIDED / IMPLEMENTED

Approve the [revised ten-shield table](DESIGN/ITEMS.md#second-ten-worn-shields--2026-10-25).
Wounds/Spirit block only; Saint Health50 instead of Fatigue; Shadow block5 plus
MR15 by explicit answer. Eleidon retains HP100/block10 and heals fixed5HP/s only
while its real shield Guard is READY, replacing proposed percentage regeneration.
Blood Feast absorbs base5Health on successful paid non-break melee blocks via
existing owned victim/health-transfer pipeline, ordinary MR/Weakness/absorption.
Spellbreaker block10/MR20/200WP-200WP/s uses existing blocking Mirror, no native
Reflect. Preserve actor parity, ordinary caps and current-save hit identity;
registered tempering origins preserve powers, borrowed ENCHs do not.
Existing source protections remain: five new ordinary sources learn permitted
components, Light cannot transfer, special/unique shields remain protected.
Numbers TEST / NOT FINAL; native gameplay UNTESTED. No new key/controller or
external dependency edit.

## 2026-10-25 — First ten enchanted shields — DECIDED / IMPLEMENTED

Approve the first shield batch with the user's replacements: seven ordinary
Feather/Holy/Veloth variants gain only Guard absorption +5 percentage points;
Blessed/Blessed Tower and Succour of Indoril gain maximum Health25 plus the same
Guard bonus. The Indoril correction replaces proposed maximum Fatigue25. Values
are TEST / NOT FINAL. Constant while equipped; existing Guard cap and Perfect
Parry stay. Reuse common worn/stat/Guard owners and private per-item ENCH links.
Reviewed ordinary sources teach block, plus Health separately on the three
mixed profiles, under the already approved ordinary-source policy. Preserve
physical fields/rarity protections/source ENCH users and Velothian smithing
exclusions; no active item key, native Reflect or dependency edit.
[Contract/status](DESIGN/ITEMS.md#first-ten-worn-shields--2026-10-25).

## 2026-10-25 — Common keyboard selection in owned item menus — DECIDED / IMPLEMENTED

User requests neighboring-item navigation with W/S and Up/Down throughout our
item-selection menus. Keep one implementation in existing item_picker_ui and
per-consumer selection callbacks. Move one row, clamp without wrapping and
follow current sort/filter with automatic viewport movement. Single-choice
lists select/preview; multi-select ingredient/effect lists use a distinct
cursor and Enter toggle, preserving all action/perk/knowledge gates. Movement
must not create, buy, learn, destroy, brew or attempt a lock.

Visual clarification after screenshot065: only the original left stripe marks
keyboard focus/selection. Remove the new full-row outline; shared visual state
is selected OR focused, while component inclusion remains logically separate.

Top registered live Requiem window owns input only in its correct host mode;
rebuilds do not steal focus. Transient registration/cursors clear on close/load.
Native/external inventory rows and inline apparatus/hammer cycle controls are
outside this item-list change. No dependency edits, balance or save migration.
[Coverage and validation](DESIGN/UI.md#shared-item-list-keyboard-navigation--2026-10-25).

## 2026-10-25 — Connect approved ordinary apparel enchantments — DECIDED / IMPLEMENTED

User authorizes full connection of the previously agreed ordinary effects and
learning from nonunique sources. Supersede the earlier NOT IMPLEMENTED scope:
55 passive kinds and13 active forms now use the existing catalogue, shared
preview/GLOBAL transactions and charged utility owners.167 approved apparel
sources (160 passive/seven active),152 new. Unique/unclassified sources and
Speech/Barter/Smithing/Light exclusions remain protected.16 passive kinds and
seven active forms have no approved ordinary source in this apparel scope;
registration does not grant knowledge or open unique sources.

Central per-effect creation scales replace raw-unit assumptions for the49 new
passive kinds, retaining the six earlier1:1 scales, two-effect Master gate and
60% multiplier. All new numbers TEST / NOT FINAL. Muffle-only Shoes is a narrow
recipient exception needed for the agreed footwear-only effect; other bonuses
remain unavailable on Shoes and other forbidden clothing subtypes. Active forms
stay single-effect, fixed utility strength/effective skill25, central item/soul
minimums and soul-defined charge; reuse existing selected preparation, channel/
release, receipt and utility transport. Current-created passive/active apparel
extends the same crafted-origin/save ledger, not a second system.

Close mechanical biped recipient gaps in the existing stat/movement/regeneration
owners; NPC AI/timing remains separate. Nonbiped creature balance stays. No
found strengths/prices/names, source addon/quest payloads, external dependency
files, new controls or legacy migration. [Implementation and validation](DESIGN/ITEMS.md#ordinary-apparel-enchanting-connected--2026-10-25).

## 2026-10-25 — Exclude social, Smithing and Light transfer — DECIDED / IMPLEMENTED

User excludes the entire Social/Crafting and Lighting groups from the proposed
list: Speech checks, Barter, Smithing Improvements and Light. These remain
ordinary authored effects but are explicitly nontransferable, not unique
powers. Their existing item bonuses remain. The remaining55 ordinary passive
effect kinds and the previously listed ordinary active utilities are approved
in principle, subject to the independent nonunique-source gate.

Add a dedicated nontransferable catalogue policy and shared PLAYER/GLOBAL
learning/creation rejection for all four. A reviewed mixed ordinary source may
teach other allowed components only with explicit teaches, the exact private
ENCH and complete authenticated constant payload; do not enable generic mixed
sources or bypass true unique/source/script/origin protections. No source
profile is enrolled here; current count15 and six special-source denials stay.
The same Light exclusion applies to its staff form: all28 casting definitions
remain usable, while27 forms can be learned/created. Found/current saved crafted
Light staffs keep their casting/charge profiles; they cannot teach or commission
the excluded form through a separate staff route.

This supersedes the preceding Speech/Barter promotion and Light/Smithing
availability approval. The revised prospective source scope is167 (160 passive/
seven active;152 new), excluding five sources with no transferable component.
Jack of Trades retains only its proposed Lockpicking Precision component.
[Implementation/status](DESIGN/ITEMS.md#four-nontransferable-ordinary-effects--2026-10-25).
Focused/shared models PASS; native gameplay UNTESTED. Broad55-effect/source/
charged-creation expansion remains NOT IMPLEMENTED. No authored bonus, number,
slot, native addon, registration, save schema or external dependency change.

## 2026-10-25 — Ordinary effects are transferable from ordinary items — DECIDED

User authorizes almost all ordinary enchantment effects, provided the source
item is not unique. Separate the two gates: a unique/artifact/special quest
item cannot be destroyed even for an ordinary component; an ordinary effect
does not become unique merely because it also appears on an artifact. Ordinary
resistances, regeneration, school cost reductions, social/security/stealth and
physical bonuses are eligible in principle, subject to the later four explicit
exclusions above. Speech/Barter are ordinary but now nontransferable; their
catalogue policy must not mislabel the exclusion as a unique artifact power.
No further per-effect approval is required for these ordinary categories.

A mixed ordinary item teaches its transferable ordinary components as separate
archetypes, excluding drawbacks and genuinely unique powers. It does not teach
the complete authored combination or copy found magnitudes. Keep the existing
single destruction/shared knowledge ownership; learning several archetypes
does not change the two-effect/Master creation limit. A normal active utility
is not unique merely because it uses a charged release/channel delivery route.
Genuinely unique mechanics include the Vampiric aura, block-triggered Mirror
and Barilzar's plot teleport. Protect their unique sources independently.

This supersedes the previous requirement for a separate availability decision
for each ordinary apparel bonus, subject to the explicit exceptions above. Retain
the six special-source denials, source provenance/payload validation, existing
recipient-slot restrictions, native Reflect prohibition, special-ability Night
Eye, poison-only Paralysis and footwear-only Muffle. Unsupported legacy native
payloads are not restored through learning current reworked items.

Design approval is DECIDED; broad catalogue/source/creation expansion is NOT
IMPLEMENTED. Current production source count remains15. Inventory identifies
152 new eligible ordinary sources (145 passive/seven active), plus the15
retained permissions/two edge cases;73 other sources still need uniqueness
review. Existing central power conversion needs effect-specific unit/scaling
review before broadly exposing it. [Scope and implementation gaps](DESIGN/ITEMS.md#ordinary-effect-transfer-policy--2026-10-25).

## 2026-10-25 — Protect special apparel learning sources — DECIDED / IMPLEMENTED

User identifies the Hortator rewards as unique and requests a review of all
current apparel learning sources before expanding the ordinary source roster.
The former policy preserved a generic technical permission without correctly
classifying these rewards. Protect the three Hortator items and three further
confirmed special sources: `blood ring` (Dagoth Gilvoth's trophy),
`bm_ring_aesliip` and `belt of the armor of god`. Six existing profiles now deny
disenchanting with `special-unique`; remove their teaches while retaining their
effects, trigger, all numeric values, prices and native identities.

This explicitly supersedes earlier preserve-learning decisions for these six.
No global policy reorder, artifact/Smithing retagging, shared-catalog change,
retroactive forgetting, migration or dependency edit. Existing script/artifact,
source-link, payload and registered-origin guards remain. Keep15 other current
permissions:13 ordinary distributed sources, unplaced generic Champion Belt and
classification-pending Brawlers Belt. A sole holder/name/price does not prove
unique or artifact status. [Audit, remaining sources and proposed expansion](DESIGN/ITEMS.md#apparel-learning-source-review--2026-10-25).

The other303 sources were audited separately:36 potential existing-archetype
sources (14 single-effect/22 mixed),120 needing new archetypes or policy,
73 remaining protected/unenchantable and74 needing provenance review. These
are PROPOSED / NOT IMPLEMENTED; no new source permission, craftable slot or
learnable effect is approved by this audit. Native gameplay UNTESTED.

## 2026-10-25 — Apparel names follow reviewed effects — DECIDED / IMPLEMENTED

User approves the previously proposed apparel/jewelry names with one exception:
`amulet of domination` keeps **Амулет господства / Amulet of Domination**.
Apply the other79 bilingual display-name revisions from the324-item audit;
the remaining245 keep their current names. Preserve named artifact/quest
identities unless a reviewed name explicitly promises an absent mechanic.
Sanguine Stolid Armor's quest/topic name remains unchanged. The
[approved comparison](data/morrowind_enchanted_items/apparel_names_20261025.csv)
includes wording, abbreviation and spacing fixes as well as semantic changes.

Use explicit Requiem-owned native CLOT.FNAM overrides in the existing apparel
writer, with matching visible dialogue/journal corrections through the existing
INFO owner. Retain raw IDs, topic links, conditions, reward/result scripts,
prices, effects, charges, teaching and all other mechanics. No external master
edit, runtime rename owner, startup grant or save migration. This supersedes
earlier source-name preservation only for the approved display strings.
Scoped automated preservation/name/dialogue checks PASS; native gameplay
UNTESTED. Full OpenMW restart is required to reload the native display strings.

## 2026-10-25 — Apparel prices and specialist strength — DECIDED / IMPLEMENTED

User authorizes all necessary price and effect-strength changes after the
324-item audit, with live validation to follow. Adopt explicit TEST / NOT FINAL
`economy.apparelValues` for all324 reviewed official clothing/jewelry IDs:
311 changed/13 preserved. Bake values into native CLOT through the existing
writer; retain one price authority for inventory/barter/recharge and unchanged
5% actual-restoration NPC fee. No runtime scoring or new pricing owner.

Apply17 [targeted profile changes](DESIGN/ECONOMY.md#apparel-prices-and-targeted-strength-pass--2026-10-25):
Glib20/Enterprise20, two Sanguine armor belts retain+2/max18 and add Impact10,
Safekeeping30/HornyFist8, six school rings20, Rilms15, PeakstarMR15/Impact10,
FelmFire15, Shashev20/50 and Signet25/20 with WeakMR10 retained. Existing owners,
permissions, explicit conditions/Smithing5%, Zenithar hierarchy and special
Mirror/aura/teleport mechanics remain. No OAAB/TD/ARMO or unused/museum sources.
This supersedes prior price-preservation wording and the listed old magnitudes,
not the preserved source/quest/learning rules. Automated checks PASS; native
gameplay UNTESTED. Full restart; no save schema or old-save migration.

## 2026-10-25 — Complete remaining official apparel — DECIDED / IMPLEMENTED

User approves five [proposed passives](DESIGN/ITEMS.md#remaining-official-apparel-completed--2026-10-25)
and explicitly removes Barilzar's Summon Fabricant without replacement bonuses
for now. Keep its exact scripted on-equip teleport/menu/quest redirect and
script-sensitive creation prohibition; remove only restored mazed_band_end.ENAM.
Surefeet Impact15; Helseth MR25/Poison75/HealthRegen100 (=0.2%MaxHP/s); Variner
Speech15/Barter10; Aesliip MP75/regen25 with its existing MP teaching; Raven Eye
physical ranged15/bow-draw10. Existing owners/caps/timing only, no native Reflect/
Night Eye, new system, input, eligibility or external edit. Exact sourceFile for
DLC replacements/removal, original scripts/flags/names/shared ENCHs/rewards stay.
Add six simple starter copies. Worn rings113/shoes3/removals11, selected14;
ring review135 (131/4), clothing83/84, no unresolved official gameplay candidates
after five unused records/three museum proxies are accounted for. Numbers TEST /
NOT FINAL; native gameplay UNTESTED. No old-save migration.

## 2026-10-25 — Final six utility rings — DECIDED / IMPLEMENTED

User approves the [final six](DESIGN/ITEMS.md#final-six-utility-rings--2026-10-25):
Adusamsi Divine Intervention, shared Mark/Recall releases, held Detect Enchantment
and Telekinesis paid by native item charge, and worn Fenrick Precision15. Extend
existing selected-item/payment/provider/teleport owners and retain shared marks,
destination restrictions, detection HUD and physics/fallback behavior. No new
key, transport, native gameplay payload, Magicka/XP/Quick/empowerment or external
edit. Exact item authority and existing pending-refund/transferred-time-spent
rules remain; current load stops holds without resetting charge or resuming.
Keep source flags/shared ENCHs/quest promises/rewards and learning denials; add
six simple starter copies. Current worn109/selected14/census126/4, with only four
previously excluded unused duplicates left unreviewed. TEST charges40/8,90/18,
90/18 for releases; Detect250 at4/s and Telekinesis300 at10/s, each0.5s packets.
Original item prices remain. No old-save migration; native gameplay UNTESTED.

## 2026-10-25 — Complete eleventh ring batch — DECIDED / IMPLEMENTED

User approves the [remaining eight](DESIGN/ITEMS.md#eleventh-ring-batch-completed--2026-10-25):
Viperbolt Poison Resistance5/10/15, Poisonblooms Poison20/CommonDisease25,
Toxic Cloud Poison25/Blight25 and Firefist/Icegrip/Stormhand H2H3/matching
elemental resistance15. All constant while worn through existing owners/private
links. The three fist sources deliberately stop teaching elemental damage;
five Poison sources retain their prior denial. Preserve shared poisonbloom,
Toxic Cloud paired reward, five Tribunal Icegrip rewards/removal script and all
previous rings. Add eight simple starter copies. Hawkshaw/Ondusi stay charged
Knock with ceilings1/2, and all nine selected profiles remain. No new runtime
owner/effect, activation, Reflect, Night Eye, dependency edit or legacy migration.
Numeric balance TEST / NOT FINAL; native gameplay UNTESTED.

## 2026-10-25 — Charged Knock rings — DECIDED / IMPLEMENTED

User selects two exceptions from the eleventh proposal: Hawkshaw opens Novice
locks, Ondusi opens Novice/Apprentice locks on use through Requiem. Extend the
existing selected charged-release, native-charge ledger and canonical Knock/
Security/aim paths; no native Open backend or second controller. Both use KnockI
with separately authenticated fixed item ceilings1/2, independent of skill/
perks/empowerment, no Magicka/XP/Quick. Key Only remains the sole explicit lock
protection; traps/ownership/crime and ordinary spells/scrolls stay. TEST costs
50/10 and100/20 give five uses; preserve original sources/names/rewards, add two
starter copies. At that stage the other eight remained proposals; no passive
Precision is applied to these two.
No external edit or legacy migration. Native gameplay UNTESTED.
[Contract](DESIGN/ITEMS.md#selected-knock-rings--2026-10-25).

## 2026-10-25 — Tenth ten worn rings — DECIDED / IMPLEMENTED

User approves the [tenth table](DESIGN/ITEMS.md#tenth-ten-worn-rings--2026-10-25).
Replace ten Blind/Drain powers with constant worn bonuses: Blind/Caliginy/Wild
Sty visual5/10/15, Crying/Tears Illusion5 each, Distraction Pickpocket5, Shame
FatigueRegen25, Wounds Health15, Sphere MR10 and Wizard's Fire Destruction10.
Use existing owners/caps and private native links; no new effect/controller,
activation, Reflect, Night Eye or Muffle. Both Crying/Tears records remain
distinct with equal bonuses and shared historical ENCH. All ten already denied
learning; retain that protection without removing any valid teaching. Preserve
source/shared weariness/weeping users, original fields/placements and all earlier
rings/aura; add ten simple starter copies. No dependency edit or legacy
migration. Numeric balance TEST / NOT FINAL; native gameplay UNTESTED.

## 2026-10-25 — Ninth ten worn rings — DECIDED / IMPLEMENTED

User approves the [ninth table](DESIGN/ITEMS.md#ninth-ten-worn-rings--2026-10-25).
Replace nine ordinary/Dire/Cruel bolt powers with matching permanent Fire/Frost/
Shock Resistance5/10/15%; Shocking Touch gives Shock Resistance15%/Magicka25.
Use consistent tiers despite the former native Cruel/Dire Frost/Shock inversion.
All ten deliberately cease teaching their former damage archetypes. Existing
resistance/resource owners, caps/weaknesses and private native links remain the
only implementation; no new owner, effect, learning exception or activation.
Preserve original source/shared ENCHs/fields/rewards, Dire Shardbolt's two quests
and RU persuasion copies, all prior rings/aura; add ten simple starter copies.
No native Reflect, Night Eye, dependency edit or legacy migration. Numeric
balance TEST / NOT FINAL; native gameplay UNTESTED.

## 2026-10-25 — Eighth ten worn rings — DECIDED / IMPLEMENTED

User approves the [eighth table](DESIGN/ITEMS.md#eighth-ten-worn-rings--2026-10-25).
Replace ten active elemental enchantments with constant worn Fire amplification,
Destruction economy, matching resistances and Magicka through existing owners.
Wildfire gains Fire amplification15% and Fire Weakness10%. All ten deliberately
cease teaching their former damage archetypes; no historical-source exception or
hidden payload. Both Fireball IDs retain distinct identities/fields and private
links with the same bonus. Preserve original shared ENCH users/quest rewards,
all earlier rings and Vampiric aura; add ten simple starter copies. No new
controller/effect owner, active power, Reflect, Night Eye, external edit or
legacy migration. Numeric balance TEST / NOT FINAL; native gameplay UNTESTED.

## 2026-10-25 — Seventh ten worn rings — DECIDED / IMPLEMENTED

User approves the [seventh table](DESIGN/ITEMS.md#seventh-ten-worn-rings--2026-10-25).
Replace ten active enchantments with permanent worn Hand-to-Hand, resource/
regeneration, Short Blade and resistance bonuses through existing owners and
private native links. Fleabite/Hornhand/Ironhand/Knuckle Luck deliberately stop
teaching Damage Stamina; all ten replacements are nonlearnable. Vampire's Kiss
uses ordinary Health regeneration, separate from the existing Vampiric aura.
Preserve exact original Ring8 names/fields/source ENCHs/users/quest rewards and
all previous rings; add ten simple starter copies. No new effect, controller,
active power, native Reflect, Night Eye, external dependency edit or legacy
migration. Numbers remain TEST / NOT FINAL; native gameplay remains UNTESTED.

## 2026-10-25 — Complete sixth ring batch — DECIDED / IMPLEMENTED

User approves the remaining9 [table entries](DESIGN/ITEMS.md#sixth-ring-batch-completed--2026-10-25).
Reuse existing worn/cost/Impact/resistance/stealth/AP/fire owners and private
native links; Vampiric's separate aura/disabled wearer particles remain. Apply
Heartbite/Sacrifice weapon-only damage through the existing equal melee/short
blade branches, excluding Hand-to-Hand. Dahrk follows ordinary handed/direction/
normal-power AP/cap rules; Felm amplifies Fire spells and ends its former Fire
Damage teaching. All9 nonlearning, no new effect owner/active power/native
Reflect/Night Eye. Adapt obsolete Blackjinx Fear-description RU/EN while retaining
quest/choice/reward and independent Demoralize teaching. Add9 starter copies.
No source master/dependency edits, legacy migration or unrelated rebalance.

## 2026-10-25 — Vampiric wearer particles removed — DECIDED / IMPLEMENTED

User reports excessive particles on the wearer and permits a lighter effect or
removal. Disable the Vampiric provider's own wearer loop through central
`wearerVisual=false`, preserving aura mechanics and ordinary elemental Cloak
visuals. No replacement asset, dependency edit or native record rebuild.

## 2026-10-25 — Vampiric Ring drains through a worn aura — DECIDED / IMPLEMENTED

User replaces only the sixth-table Vampiric proposal with a hostile Health aura
using Cloak target logic. Extend the existing Cloak owner/equipped provider and
victim-local transfer route; no parallel delivery system or native Absorb.
Initial TEST5HP/s per target, shared12ft/0.25s, one family for two copies, no
charge/MP/XP/skill scaling or previous proposed regeneration/fire weakness.
Player/NPC/biped mechanics share authenticated equipment/current-load rules;
NPC targeting uses its own Combat set, with no new AI. MR/pooled absorption
remain; projectile-only Ward/Mirror cannot intercept the aura. Healing uses
bounded final admitted native-Combat damage/projected target HP and owner max,
not an unavailable per-HitAction actual-loss receipt. Preserve original donor,
museum/source identities and nonlearning; add one starter copy. Other9 items
remain proposals. [Contract](DESIGN/ITEMS.md#vampiric-ring-cloak-aura--2026-10-25).

## 2026-10-25 — Fifth ten worn rings — DECIDED / IMPLEMENTED

User approves the [fifth table](DESIGN/ITEMS.md#fifth-ten-worn-rings--2026-10-25).
Convert Blood/Heart/Soul, Sheogorath Signet, Nuccius, Murdrum, both Foe rings,
Surrounding and Equity to constant worn effects through existing owners and
private native links. Preserve Blood's existing Fortify Health teaching; other9
remain nonlearning. Nuccius trades its on-use blood cost for Fatigue regen−25%,
and Equity grants pooled absorption15%/MR15% without native Reflect. Adapt only
the mechanically obsolete Nuccius/Equity dialogue RU/EN, retaining quests and
choice/reward logic. Keep actual used world IDs, shared source ENCHs, unused
duplicates and classifications. Add10 simple starter copies. No new effect,
controller, active power, OAAB/TD item, legacy migration or unrelated rebalance.

## 2026-10-25 — Complete fourth ring batch — DECIDED / IMPLEMENTED

User resumes the proposed batch; implement its remaining9 as worn passives,
keeping already completed Warlock/Moon-and-Star. Witch Charm supplies the
replacement Illusion10% economy. [Approved table](DESIGN/ITEMS.md#fourth-ring-batch-completed--2026-10-25).
Reuse existing effect owners/caps and private native links; preserve Hortator
Fortify Health teaching and scripted Keley/Azura protections. Adapt only winning
Keley tutorial MessageBox text RU/EN; Azura's independent story restoration
stays. Add9 starter copies. No new controller, active/Night Eye/native Reflect
effect, OAAB/TD item, equipment slot, legacy migration or unrelated rebalance.

## 2026-10-24 — Mechanical actor parity; Ward/Mirror — DECIDED / IMPLEMENTED

User explicitly requires added mechanics to work for Player, NPC and humanoid
creatures; AI selection/timing is separate later work. Extend existing owners
rather than treating NPC exclusion as a design rule. Active Ward/Mirror now
has one shared implementation with independent state for each defender; native
`CreatureRecord.isBiped` qualifies humanoid creatures, regardless of category.
Preserve ordinary spell/resource/perk/physical DR, paid artifact transactions
and item-block rules. Explicit start/stop APIs provide mechanical activation;
no new autonomous spellcasting or creature Guard decisions. No native Reflect,
external dependency changes or old-save compatibility. The ordinary engine-bolt
interception gap is separate and remains open.
[Contract](DESIGN/WARDS.md#actor-owned-wards-and-mirror--2026-10-24).

## 2026-10-24 — Warlock's Ring reflects during block — DECIDED / IMPLEMENTED

User keeps permanent Magic Resistance20% and movement speed5%, replacing its
on-use reflection with the existing Requiem Mirror effect while physical Guard
is READY. Physical block remains functional. Use a reusable equipped-source
profile for future unique shields, within the existing single WP pool/resolver.
Initial TEST balance matches Chrysamere:100WP/100WP per second, no added physical
DR, Magicka/charge payment, skill/perk scaling or XP. Magical break applies the
shared lockout without forcing a casting stagger or lowering physical block.
No native Reflect, new key, dependency edit, old-save migration or other
fourth-batch ring implementation. [Design](DESIGN/ITEMS.md#warlocks-ring--2026-10-24).

## 2026-10-24 — Third ten worn rings — DECIDED / IMPLEMENTED

User approves the [third ring table](DESIGN/ITEMS.md#third-ten-worn-rings--2026-10-24),
with `ring of night-eye` granting Illusion cost reduction10 instead of Night Eye.
Light grants permanent Self Light20; Hoptoad jump height25; Caius Precision20 /
Pickpocket Expertise10; used `akatosh ring` Conjuration/Mysticism/Restoration
cost10 each plus weapon charge economy10; Septim all-melee10/unarmored AR10 /
Speech checks10. Retain Denstagmer's Fire/Frost/Shock30 and Phynaster's Poison/
Magic/Shock20; Mentor maximum Magicka50/regeneration50; Wind movement10/Impact15.
Append the existing central ringPassives group (30 now), private CLOT/ENCH links
and shared native/pure worn owners. No new runtime controller, effect identity,
raw skill/attribute payload, native Reflect/Night Eye, Muffle, dependency edit,
starter grant or legacy migration. All10 new sources remain nonlearnable;
previous3Shield and Lifestone Health teaching retained. Preserve raw flags,
classifications, exact quest/museum/unused/exhibit identities and shared ENCHs.
Census39 implemented/91 unreviewed including9Sanguine; values TEST / NOT FINAL,
native equipment/UI/quest/save gameplay UNTESTED.

## 2026-10-24 — Night Eye excluded from equipment bonuses — DECIDED

While reviewing the third ring proposal, the user rejects permanent Night Eye20
on `ring of night-eye` and reserves Night Eye for special abilities. Equipment
reviews must not assign that effect. For this ring, Illusion spell/channel cost
reduction10% was the replacement proposal; the later approval/implementation is
recorded above. This equipment-scope decision does not
rework the existing Illusion spell/ability catalog or define a new ability list.
[Item proposal](DESIGN/ITEMS.md#third-ring-proposal-night-eye-replacement--2026-10-24).

## 2026-10-24 — Second ten worn rings — DECIDED / IMPLEMENTED

User approves the [second ten-ring table](DESIGN/ITEMS.md#second-ten-worn-rings--2026-10-24).
Five shadow rings grant owned visual detection reduction5/10/15/15/25; Shadowweave
also gives Impact Resistance10. Transcendent Wisdom reduces Conjuration cost10;
Transfiguring Wisdom reduces weapon charge expenditure10. Juicedaw grants carry50,
Lifestone maximum Health25, Heartstone maximum Fatigue25. Append the existing
central `enchantingMvp.ringPassives` group (20 now), using existing pure effects,
LOAD/consumer/policy owners and ten private CLOT/ENCH links. Retain Lifestone's
Fortify Health teaching and prior three Shield sources; new other9 remain
nonlearning. No native Chameleon/Sanctuary/Fortify Skill/attribute replacement
payload, new effect/controller, clothing Muffle, dependency edit or starter grant.
Native names/flags/scripts/quests/shared original ENCHs remain. Current-save
behavior is unchanged; no old-save migration. Values TEST / NOT FINAL, gameplay
UNTESTED. Census29 implemented/101 unreviewed including9Sanguine.

## 2026-10-22 — First ten worn rings — DECIDED / IMPLEMENTED

User approves the [first ten-ring table](DESIGN/ITEMS.md#first-ten-worn-rings--2026-10-22).
Life grants maximum Health25; Regeneration healthRegeneration50 (0.1% maximum
Health/s); Feather carry25; three Barriers ordinary Shield3/6/9; Mage maximum
Magicka25/regeneration25; Fighter all-melee damage5/maximum Fatigue25; Thief
pickpocket expertise10/lockpicking precision10; Ancestor Undead summon duration25.
All are constant while worn, using existing effects/owners and ten private ENCH
links in central `enchantingMvp.ringPassives`. Preserve original CLOT identity,
shared ENCHs, RU/EN, quest transfers, flags and other users. Three Barriers
retain Shield teaching; the other seven do not introduce transferable effects.
Extend existing summon timer enumeration for both native ring slots, including
two instances of one ring; no new cap, timer/controller or actor-side multiplier.
No native Reflect, dependency edit, startup grant or old-save migration.
Balance TEST / NOT FINAL; native equipment/quest/save gameplay UNTESTED.

## 2026-10-22 — Final eight amulets — DECIDED / IMPLEMENTED

User approves the [final table](DESIGN/ITEMS.md#final-eight-amulets--2026-10-22).
Retain four normal teleport functions with five native-charge uses each, shared
Requiem marks/restrictions and normal item casting; Ashamanu uses Self Health50
and two disease cures, also five uses. Extend existing selected-source release
preparation/payment/executor paths, with no new button/Magicka/XP/Quick/empowerment.
The three worn passives are Shadows visual reduction25/Illusion economy15,
Flesh regeneration100/three resistances50, and Madstone MR25/preparation penalty25.
New visual/preparation pure modifiers extend existing owners; preparation adds
to the strongest Sound impairment. No native Chameleon invisibility, Sound
failure roll or Reflect; no clothing Muffle. Preserve source quest identities
and existing spell/scroll/staff behavior. Current saves retain charge/receipts
and clear holds/choices, without legacy migration. No new test grant.
All81 amulets implemented, native gameplay UNTESTED; values TEST / NOT FINAL.

## 2026-10-22 — Remaining eight seventh-batch amulets — DECIDED / IMPLEMENTED

The user approves the [remaining eight proposed passives](DESIGN/ITEMS.md#remaining-eight-seventh-batch-amulets--2026-10-22).
Use permanent worn bonuses: Sixth House Health/Fatigue-regeneration tradeoff,
Domination Speech/Conjuration economy, both native Light items, Agustus weapon
penetration/MR, Gem Feeding weapon-charge economy, enchanted HlerVu Precision,
and Zainab Thong ranged damage/Fatigue. Existing owners/caps and eight private
CE links; no raw skills/attributes, new controller or item-effect archetype.
Gem Feeding intentionally stops teaching Soultrap. Quest/source identities,
original shared ENCHs, prior60 worn profiles, two charged channels and their
existing grants remain. No additional grant or old-save migration. Values
TEST / NOT FINAL; native gameplay UNTESTED. Review73 implemented/8 unreviewed.

## 2026-10-22 — Selected charged apparel channels — DECIDED / IMPLEMENTED

The user approves active exceptions for `amulet of levitating` and
`amulet of water walking`: select them beside scrolls in the existing magic
window and hold ordinary Use in Spell stance. Extend the existing selected-source
controller, prepared/channel animations, utility provider and GLOBAL native-charge
ledger. Charge pays ongoing effect time; the item is never consumed. No new key,
Magicka, learned-spell requirement, school XP or empowerment. Quick is disabled
for these two item sources. Silence/Sound follow existing item exemptions.

Only the two authenticated CLOT/private CastOnUse ENCH links enter this route;
their native selector markers carry no Levitate/Water Walking payload. Other
equipment stays filtered out. New `enchantedItem` source authority is separate
from scroll identity/payment/last-copy exceptions and weapon pose/payment tokens.
The scroll virtual-skill25 FINAL remains unchanged. Item potency is explicitly
authored per profile in `balance.channelItems`: TEST effectiveSkill25, native
charge600,10charge/s in0.5s/5charge packets. Existing weapon-only charge discounts
do not apply. Neither the remaining eight proposed amulets nor other clothing
are changed by this approval.

Exact-item/selection/stance/cell/hold invalidation ends the channel. Initial
failed activation and pending unconsumed packets refund through GLOBAL;
transferred active packets remain spent. Current-version load clears holds and
owned effects, closes pending receipts and retains native charge; no old-save
migration or auto-resume. Native gameplay/visuals UNTESTED. See
[contract](DESIGN/ITEMS.md#selected-charged-amulet-channels--2026-10-22).

## 2026-10-21 — Sixth ten permanent amulets — DECIDED / IMPLEMENTED

The user explicitly approves the [sixth table](DESIGN/ITEMS.md#sixth-ten-worn-amulets--2026-10-21),
including replacing six active summons and active Lock/Open with worn bonuses.
Igniis Daedra duration25/Fire25; Bone+Graveward Undead duration25 each;
Ghost+Ancestor Conjuration cost10 each; Shades Undead duration25/Magicka25;
Blood+Crimson Despair MR15/Magicka regeneration25 each; Locking/Opening Precision
10/15 (tool wear only). Existing three alias pairs retain equal new bonuses and
distinct private links; Chameleon Shadows stays unreviewed. Typed amulet25 joins
existing generic and matching belt bonuses to90% maximum, with one amulet slot.
All ten already denied learning; no teaching loss, earlier Shield permission
retained. Existing50 profiles stay intact. Values TEST / NOT FINAL; no new
effect/controller, native Reflect, Muffle, grant, dependency edit or old-save
migration. Native gameplay UNTESTED. Review63 implemented/18 unreviewed.

## 2026-10-21 — Fifth ten permanent amulets — DECIDED / IMPLEMENTED

The user approves the [fifth ten](DESIGN/ITEMS.md#fifth-ten-worn-amulets--2026-10-21):
Bonebiter nominal one-/two-handed weapon AP5 each (Normal2.5/Power5 in the
penetrating direction, common80 cap, no mandatory perk); Clench flatH2H3; Evil
Eye Speech5; Fuddle Magicka25; Gripes Fatigue25; Hex MR10; Spirit Health25; Stumble
Impact15; Woe Magicka regeneration25; Red Despair MR10/regeneration25. All
constant while worn, TEST / NOT FINAL. Reuse existing effects/owners and private
source links, without raw attributes/skills or new controller. All ten sources
were already denied learning and stay nonlearnable; no teaching loss, earlier
Shield permission retained. Sixth House is outside this batch. No grant, native
Reflect, clothing Muffle, dependency edit or old-save migration. Native gameplay
UNTESTED. Review53 implemented/28 unreviewed.

## 2026-10-21 — Fourth ten permanent amulets — DECIDED / IMPLEMENTED

The user approves the [fourth ten](DESIGN/ITEMS.md#fourth-ten-worn-amulets--2026-10-21):
Admonition Frost25/Impact15; Far Silence Illusion cost15; both ordinary Silence
items Illusion cost10; Sotha Shock25/Destruction cost10; Thunderfall Shock25/
Magicka25; Infectious Charm Speech15/Fatigue regeneration penalty25; Doze/Sleep
Fatigue regeneration25/50; Soulpinch Magicka25/regeneration25. All constant while
worn, TEST / NOT FINAL. Infectious Charm loses its original Disease Weakness;
the sole drawback is a25% reduction to final percentage Fatigue regeneration,
not native resource drain. Preserve its `BM_Airship` identity/hand-in and all
other source quests/rewards. Existing pure effects/owners suffice; no new
controller, native Reflect, clothing Muffle, raw skills/attributes or grant.
Replacing five original attack payloads intentionally ends their former Frost,
Shock and resource-damage learning as specified in the contract; earlier Shield
permission stays. No dependency edit
or old-save migration. Native gameplay UNTESTED. Review43 implemented/38 unreviewed.

## 2026-10-21 — Remaining nine of the third amulet proposal — DECIDED / IMPLEMENTED

The user approves all [remaining nine proposed effects](DESIGN/ITEMS.md#remaining-nine-of-the-third-amulet-batch--2026-10-21):
Heartfire Fatigue50/movement10/unarmored AR15; Heartheal flatH2H5/melee10/ordinary
AR15; Heartrime Magicka75/Conjuration cost15/summon lifetime25; Heartthrum Magicka50/
absorption15/Shock25; Gaenor barter15/expertise5/precision15; Suldreni blunt15/
weapon-block Fatigue saving10; Arobar Fire-spell damage15/Fire25; Frost/Usheeja
Frost25 each. All constant while worn, TEST / NOT FINAL numbers. Reuse existing
owners and private source links. Extend the common summon LOAD slot enumeration
to amulets; maximum item bonus90%. Arobar/Frost/Usheeja intentionally stop teaching
their old attack effects after becoming worn bonuses; other prior permissions,
especially Shield, stay intact. Necromancer keeps its newer unconditional four
effects. No grant, native Reflect, dependency edit or old-save migration. Native
gameplay UNTESTED. Current amulet review33 implemented/48 unreviewed.

## 2026-10-21 — Simple unconditional Necromancer Amulet — DECIDED / IMPLEMENTED

The user requests Conjuration cost reduction and Magicka regeneration, with
Health/Fatigue regeneration penalties, without resource-130 thresholds. Initial
TEST / NOT FINAL balance: cost -25%, Magicka regeneration +50%, Health/Fatigue
regeneration -50% each. The penalties halve each final percentage regeneration
rate, including positive sources/mutations and Fatigue rest bonus, without damage
at zero or affecting direct restoration. Reuse existing worn/stat/cost owners;
keep base-only positive Magicka scaling and FINAL out-of-combat x2. Original
source stays nonlearnable. Only this item from the latest ten-item proposal is
approved/implemented; other nine await review. No grant, native Reflect,
dependency edit or old-save migration. Native gameplay UNTESTED.
[Contract](DESIGN/ITEMS.md#necromancer-amulet-unconditional-regeneration-tradeoff--2026-10-21).

## 2026-10-21 — Second ten permanent amulets — DECIDED / IMPLEMENTED

The user approves the [second table](DESIGN/ITEMS.md#second-ten-worn-amulets--2026-10-21):
Zenithar/Verbosity Speech10; both Maran Speech5 and Restoration/Mysticism/
Conjuration cost5 each; Unity Magicka50/global cost5; Heart MR10/fire20;
Teeth Impact25; Hunter Speed movement10/jump height25/Fatigue regeneration25;
Hunter Strength melee15/Impact20; Helseth pickpocket5/lockpicking precision10/
movement5. All are permanent worn bonuses through existing owners and private
native links. Teeth replaces Paralysis Resistance with physical Impact
Resistance; the poison-paralysis rule stays unchanged. No Muffle, native Reflect,
new effect/archetype, controller, raw-skill/perk gate changes, dependency edits,
starter grants or old-save migration. All new ten already denied learning and
remain nonlearnable; earlier Shield permission is preserved. Native gameplay
UNTESTED. Current review: 23 implemented / 58 unreviewed official amulets.

## 2026-10-20 — First ten permanent amulets — DECIDED / IMPLEMENTED

The user approves the [first ten amulets](DESIGN/ITEMS.md#first-ten-worn-amulets--2026-10-20):
Health25, Fatigue25, Fatigue regeneration25%, AR10, pooled Spell Absorption10,
melee physical damage10%, Poison Resistance25%, two Health-regenerating balms
at 0.05% maximum Health/s and fall damage reduction50%. All are permanent while
worn, using existing central worn/stat owners and private ENCH links. No native
SlowFall is added to the last item. Preserve original dialogue/reward IDs and
shared source users. Shield's prior `shield` teaching remains; other nine were
unsupported/removed and remain nonlearnable. No new archetype/creation gate,
native Reflect, Muffle, grant, third-party edit or old-save migration. Existing
three Sanguine amulets stay unchanged; other 68 official amulets remain unreviewed.
Native gameplay UNTESTED.

## 2026-10-20 — Complete robes; Mirror robes grant Magicka — DECIDED / IMPLEMENTED

The user accepts the final robe group with one correction: the four Mirror
robes grant maximum Magicka25 instead of the proposed Mysticism-cost reduction,
keeping own resistance20%. Implement the rest of the
[final table](DESIGN/ITEMS.md#final-robes-all29-official-records-implemented--2026-10-20)
with existing permanent worn effects, including Woe's generic summon lifetime25
and native Sun Damage1, Whitewalker's Fire Weakness25 and Lich's Magic Weakness25.
Preserve the museum Lich identity/script and shared new payload. All29 official
robe records are now implemented. Final9 are nonlearnable; replacing
Whitewalker's old attack effects intentionally ends its `frost_damage` learning.
No new archetype, native Reflect, Muffle, active-use clothing, external edit,
starter grant or old-save migration. Native gameplay UNTESTED.

## 2026-10-20 — Item Muffle belongs to footwear; second caster robes — DECIDED / IMPLEMENTED

The user accepts the caster-focused next batch with movement-noise reduction
reserved for footwear. Elanande receives25% Magicka regeneration instead, keeping
Illusion cost -15%. All10 use the
[caster table](DESIGN/ITEMS.md#caster-focused-robe-enchantments--2026-10-20)
through the existing central worn/stat owners and private native links. All10
were already denied by actual source learning rules and remain nonlearnable;
do not grant new resource/regen learning. First10 and Hortator permission remain.
No change to spell/racial/perk Muffle sources, enchantment archetypes, equipment
exclusion, dependency files, starter grants or old-save compatibility. Native
gameplay UNTESTED.

## 2026-10-20 — Robes mainly support magic and casting — DECIDED

The user steers robe enchantments toward mainly magical bonuses: Magicka,
regeneration, spell-cost reduction and magical utility/protection. Rework the
next-ten proposal around that direction instead of ordinary Health, physical
armor/carry/movement/control bonuses. The
[revised per-item table](DESIGN/ITEMS.md#caster-focused-robe-enchantments--2026-10-20)
was initially PROPOSED; the newer approval above implements it with Elanande's
regeneration replacing Muffle. Existing first10 robe profiles and four-slot
equipment exclusion remain unchanged by this design direction.

## 2026-10-20 — Robes replace four body armor slots — DECIDED / IMPLEMENTED

The user explicitly makes robes replace cuirass, both pauldrons and greaves.
Apply to the native clothing category on PLAYER/NPC, including plain and crafted
robes; preserve all other equipment rules and item/enchantment stats. Extend
the existing compatibility owner, using last observed new-side priority and
deterministic robe priority for initial/simultaneous conflicts. Displaced items
stay in inventory, without automatic re-equipping after robe removal. Compose
asynchronous full-map writes; preserve current pending choice through save/load.
Keep prior shield/curse behavior player-only. Bound Armor replaces the robe on
cast; robe replacement cleans up the set without restoring body armor beneath
the robe. RU/EN tooltip explains the slots. No foreign record/code modification,
native multi-slot hack, new runtime controller or old-save migration.
Native gameplay UNTESTED.
[Contract](DESIGN/ITEMS.md#robes-replace-cuirass-pauldrons-and-greaves--2026-10-20).

## 2026-10-20 — First ten worn robes — DECIDED / IMPLEMENTED

The user expands apparel work to robes and approves the
[first10 permanent effects](DESIGN/ITEMS.md#first-ten-worn-robes--2026-10-20).
Elemental/poison Guards give30% own resistance; Magic Guard15% MR. Four Eaters
give20% own resistance plus10 percentage points of existing pooled general Spell
Absorption. Hortator gives50 maximum Magicka plus25% regeneration. Use existing
worn/effect/resource owners and private native links, preserving shared sources
and quest identities. Preserve Hortator's existing `fortify_magicka` learning
only; other9 remain unsupported/nonlearnable. Do not add regeneration learning
or resistance/absorption archetypes. Remaining19 robe records, OAAB/TD and other equipment are
outside this batch. No native Reflect, new controller/effect, starter grant,
dependency change or old-save migration. Native gameplay UNTESTED.

## 2026-10-20 — Final nine belts / typed summon lifetime — DECIDED / IMPLEMENTED

Approve [the last9 worn profiles](DESIGN/ITEMS.md#final-nine-belts-all51-records-implemented--2026-10-20).
All51 official enchanted belts are now implemented. Typed summon belts grant25%
to Undead/Daedra respectively; item bonuses add with Aryon15 to40%, x1.40.
Extend only the existing shared Conjuration helper/owner/status timer registry,
with authored slot-aware LOAD combinations and existing lifetime snapshots.
Bound gear/Command, virtual-scroll skill25, costs/caps/variants remain unchanged.

Other effects use existing Impact/social/picklock/unarmed/resource/Blunt/unarmored
owners and central values. Private ENCH links preserve shared originals/quests.
All9 are nonlearnable; Knuck's old Damage Stamina learning ends because its
approved payload becomes unsupported flat Hand-to-Hand, while its old ring/source
retains Damage Stamina. Preserve prior12 ordinary learning approvals. No new
archetype, belt-creation permission, controller, starter grant, dependency edit,
script registration, save schema or old-save migration. Native gameplay UNTESTED.

## 2026-10-20 — Third belt batch, including three Heartfire forms — DECIDED / IMPLEMENTED

Approve [ten named belts / twelve records](DESIGN/ITEMS.md#third-worn-belt-batch-ten-names-twelve-records--2026-10-20).
Heartfire forms all receive H25/F25/fire20/poison20; healing belts use existing
Health Regen magnitudes25/50/75 for0.05/0.10/0.15% max Health/s, same in combat.
Ralen Speech10, Peakstar MR10, Watcher/Father AR5/10, ArmorGod AR20+MR10 and
Malipu regeneration0.10%/s plus weapon/block saving10. All worn constant effects.

Use the shared worn-passive/stat owners and private native links. Extend exact
source authentication to Tribunal for Ralen through an official-master-only
sourceFile enrollment, preserving existing base-source behavior. Preserve only
ArmorGod's pre-existing Shield learning; other11 sources remain nonlearnable.
No new archetype, slot eligibility, dependency edit, starter grant, effect,
controller, save schema or old-save migration. Native gameplay UNTESTED.

## 2026-10-20 — Second ten belts — DECIDED / IMPLEMENTED

Approve the [next10 fixed worn effects](DESIGN/ITEMS.md#second-ten-worn-belts--2026-10-20):
Speech5, Movement5%, Impact Resistance20%, MR10%, weapon/block Fatigue saving10%,
Magicka25/50, all melee10%, ordinary AR5/20. Hortator's native20 becomes50.
Use existing central belt profiles, worn LOAD helper and consumers, with private
ENCH links preserving shared originals/quest IDs. Keep identical native RU names
of Notorgo and Iron Will; disambiguate by record ID. Preserve learning of only
the3 already allowed Shield/Magicka sources; other7 remain nonlearnable. No new
archetype, enchanting eligibility, effect/locale definition, controller, starter
grant, dependency edit or old-save migration. Native gameplay UNTESTED.

## 2026-10-20 — First ten belts and general melee bonus — DECIDED / IMPLEMENTED

Approve [the10-belt table](DESIGN/ITEMS.md#first-ten-worn-belts--2026-10-20):
ordinary AR5/10/15, carry20, maximum Health/Fatigue25, all melee base damage10%.
All are worn constant effects without activation/charge. Reuse existing content/
physical/resource owners and native equipment builder, with private ENCH links
to preserve shared-source jewelry/shields/unreviewed belts and quests.

Orc's approved general melee bonus includes Short Blade and Hand-to-Hand through
a new explicit `allMeleeDamage` stat in existing Combat owners. Keep the older
Strength-only `meleeDamage`, separate unarmed flat bonuses and ranged/magic rules.
Preserve learning of the8 existing Shield/Health/Fatigue sources; source audit
confirmed generic runtime already permits these despite old UNREVIEWED false
metadata. Feather/Orc stay unsupported/nonlearnable; add no new archetype or
belt creation eligibility. Central values only; no third-party changes, new
starter grant, registration, save schema or old-save migration. Native gameplay
UNTESTED; focused checks are recorded in the design/status documents.

## 2026-10-20 — Restore Rilms/Conviction as speech footwear — DECIDED / IMPLEMENTED

Newer user instruction supersedes removing magic from `shoes of st. rilms` and
`shoes_of_conviction`. Give permanent worn bonuses to Requiem Speech checks:
+5 and+10 respectively, configured in `enchantingMvp.shoePassives`. Reuse the
existing effect/social owner and shared worn-passive LOAD registration. Restore
only those2 native CLOT links using private ENCH IDs; preserve shared originals,
item identity/physical/quest data and other equipment. Both stay nonlearnable;
no activation, native skill/attribute increase or enchanting eligibility change.
Sarandas shoes stay unenchanted. No new test grant, dependency edit or old-save
migration. Source/native byte/syntax checks TESTED; gameplay UNTESTED.
[Contract](DESIGN/ITEMS.md#rilms-and-conviction-speech-footwear--2026-10-20).

## 2026-10-20 — All17 worn gloves — DECIDED / IMPLEMENTED

Approve the [complete17-record table](DESIGN/ITEMS.md#worn-gloves--2026-10-20).
Clothing should normally provide worn passives; active-use effects require an
explicit exception. These gloves have only constant effects and cannot teach
crafting enchantments. Preserve the3 existing Sanguine profiles. Add14 exact
profiles, including Ember/Left Zenithar aliases and both Bloodmoon gloves.
Use existing spell-damage/summon/movement/social owners. Fire spell damage+10%
includes Burning; summon lifetime+15% affects creatures only. Gambolpuddy's
movement−10% is a fixed worn penalty, not an MR-resistible hostile slow.
Deceit gives Pickpocket expertise+10 (target-level requirement reduction).

Reuse shared original ENCH only where all users are approved alias gloves.
Wiles must use a private ENCH/CLOT link to preserve Variner's Ring and love_en.
Centralize values and grant the14 new profiles at startup, one each. No OAAB/TD,
new enchanting eligibility, dependency edits or old-save migration. Source/model/
syntax/native record checks TESTED; gameplay UNTESTED.

## 2026-10-20 — Unenchant three selected shoes — DECIDED / IMPLEMENTED

Remove CLOT.ENAM from `sarandas_shoes_2`, `shoes of st. rilms` and
`shoes_of_conviction`; do not apply the proposed worn replacement bonuses.
Reuse existing central unenchanted-apparel profiles/native builder (12 sources
now, exact Shoes1 enrollment). Preserve IDs, RU/EN names, physical fields,
models/scripts/quest references and other users of their original shared ENCH.
No automatic extension to other footwear or player enchanting eligibility.
Surefeet's proposed Impact15 is still pending. Native source/model/byte checks
TESTED; gameplay UNTESTED. No dependency edit or old-save migration.
[Contract](DESIGN/ITEMS.md#remove-enchantments-from-three-shoes--2026-10-20).

## 2026-10-19 — All27 Sanguine artifacts — DECIDED / IMPLEMENTED

Approve the [complete worn-effect table](DESIGN/ITEMS.md#sanguine-artifacts--2026-10-19).
Typed armor is fixed+2 total AR per equipped matching raw-class armor item,
including matching shields, up to+18 for9; no percentage increase. Fluid Evasion
is+15 AR only without any armor/shield; magical armor and clothing are allowed.
Martial Craft permanently amplifies only the personal tempering bonus by5%,
without changing progression/gates/fixed policies or paid NPC work. Same-tier
retempering must produce a strictly stronger result and pay normal materials.
Retain the other approved values, including six own-school15% cost reductions
and weapon-only20% charge saving. Every artifact is ConstantEffect and protected
from disenchanting. Preserve original IDs/ENCH/placements/quests through the
existing LOAD owner; never grant native Reflect or Fortify Skill. All new balance
constants stay centralized. No dependency edits, new script registration or old
save migration. Focused models/source audit/syntax TESTED; native gameplay
UNTESTED.

## 2026-10-19 — Remove enchantments from all reviewed shirts, pants and skirt — DECIDED / IMPLEMENTED

The user approves removing magic from the nine listed apparel records:
`caius_shirt`, `expensive_shirt_hair`, `maras_blouse`, `restoration_shirt`,
`zenithar_frock`, `caius_pants`, `peakstar_pants_unique`, `tailored_trousers`,
`maras_skirt`. Remove their native CLOT.ENAM link, not the shared ENCH records.
Preserve item IDs, RU/EN names, models/body parts, weights, prices, capacities,
scripts/flags and all existing world/inventory/quest references. The earlier
proposed +25 stamina enchantment for Restoration Shirt is superseded.

OpenMW 0.51's installed LOAD API has no Clothing collection. Extend the existing
native equipment builder in `tools/build_staff_records.py`; do not introduce
dynamic replacement items, a new runtime owner or dependency patch. Explicit
source enrollment/authentication lives in `enchantingMvp.unenchantedApparel`.
All three own addons receive the nine native overrides; new EN overrides use
explicit English FNAMs. Other equipment and shared ENCH remain unchanged.
Existing Requiem rules already deny enchanting Shirt/Pants/Skirt and stay intact.
Current native record save/load remains engine-owned; no older-save migration.
Native byte/model checks TESTED; in-game UI/equip/use/quest checks UNTESTED.
[Design](DESIGN/ITEMS.md#unenchant-shirts-pants-and-skirt--2026-10-19).

## 2026-10-19 — Accept thrown weapons; begin apparel without robes or jewelry — DECIDED

The user accepts thrown weapons as complete for the current stage and moves to
enchanted equipment. This closes active thrown implementation/balance work;
it does not certify every pending native test or remove documented native/SFP
limitations. Retain those as deferred checks, without reopening thrown work
unless requested.

Latest scope correction: start with CLOT belts, shoes, left/right gloves,
shirts, pants and skirts. Exclude robes, rings, amulets and ARMO for now.
Existing no-OAAB/TD rule remains. The source audit covers 84 official records:
81 Morrowind, 1 Tribunal, 2 Bloodmoon, including duplicate/quest/special sources
which still require classification. Preserve the historical Morrowind-only
catalog and its original/runtime snapshot distinction.

The first ten simple-apparel replacements are PROPOSED only: permanent armor,
maximum resources and carry weight. No gameplay, balance-config, disenchant or
enchanting-eligibility changes are implemented by those proposals. Use existing
effect owners when implementation is chosen; preserve protected-item policy.
[Audit and proposed batch](DESIGN/ITEMS.md#enchanted-apparel-without-robes-or-jewelry--2026-10-19).

## 2026-10-19 — Thrown comparison kit and Tribunal dart nominal AP — DECIDED / IMPLEMENTED

Grant the current reviewed gameplay collection at startup: 37 official records
plus 14 existing OAAB/TD crafting gap fillers, 100 units each. Exclude the
technical cut `azura_star_unique`; use the active cumulative Alteration starter,
not the disabled smithing fixture. Count is centralized in
`offhandThrowTest.testGrantCount`; no automatic equipment or new grant ledger.

`spring dart`, `fine spring dart`, `black dart` and `fine black dart` have
100% NOMINAL AP through `combat.thrownArmorPenetrationOverrides`. User explicitly
requires normal material-like Marksman perk scaling and retains the common 80%
FINAL cap. Thus untrained is 0%, trained clean contact is 80%; contact-quality
scaling and higher-perk progression use the existing pipeline. This is not
unconditional final AP or an armor bypass. Steel physical damage/material and
existing enchantments remain unchanged. Same source lookup drives actual G/
native hits, reconstruction, tooltip and character sheet. No dependencies,
registration or save-schema changes; no old-save migration. Focused models
TESTED; new native grant/AP checks UNTESTED.
[Contract](DESIGN/COMBAT.md#tribunal-dart-nominal-ap-and-comparison-kit--2026-10-19).

## 2026-10-19 — Thrown damage-based control and arrow-material AP — DECIDED / IMPLEMENTED

User wants thrown weapons to remain low-damage control weapons, explicitly
retaining their CURRENT physical damage, with stronger thrown weapons better
able to stagger strong targets. Preserve24×material physical bases. Ordinary
thrown Impact uses absolute post-armor physical damage instead of a percentage
of maximum Health: TEST `clamp(damage/40,0,1.5)` with weapon rating0.75 and the
existing Staggering Throw×3 perk. Chip damage gains no floor. Resistance, body
size/fatigue, nonlethal positive damage, attacker exhaustion, Guard/Avoidance and
the common reaction-end+5s immunity remain. No new knockdown permission; the
perk multiplier stays separate from explicit knockdown force.

Thrown AP shares the existing ARROW material table, including the common Marksman
root/Piercing/Penetrating progression0/1/1.5/2 and80% cap. Thrown charge remains
fixed full-AP for G and native contacts; it does not adopt bow partial-draw rules.
Remove the former fixed2% exception from hits, reconstruction, diagnostics,
tooltips and character sheet. The character sheet uses the exact selected G
source through its existing owner's read-only getter, or a native right-hand
throwing weapon, otherwise a marked neutral material reference. Other ranged
and melee rules remain. No additional OAAB/TD enrollment, old-save migration,
dependency modification or new state owner. All new tuning is centralized.
Focused models TESTED; new native balance/AP/UI checks UNTESTED.
[Combat](DESIGN/COMBAT.md#thrown-control-and-material-penetration--2026-10-19).

## 2026-10-19 — Marksman Staggering Throw — DECIDED / IMPLEMENTED

User adds a Marksman perk for strong thrown-weapon stagger, requiring base
Marksman20 and the first perk, Ranged Combat Training. Register
`requiem.marksman.staggering_throw` / Сокрушительный бросок / Staggering Throw
with a real requirement graph edge to the root. Central TEST tuning is
`perks.marksman.staggeringThrow.staggerForceMultiplier=3.0` with
`minimumBaseSkill=20`.

Only ranged hits classified as thrown gain the attacker's actor-owned stagger
multiplier. Use the existing deterministic Impact threshold and target reaction
state, including resistance, damage/exhaustion/Guard/Avoidance gates and5s
protection after recovery. Add no damage, AP or knockdown permission; the bonus
does not increase the separate Stunning Precision knockdown force. Preserve
Bow/crossbow/melee effects. Player funding remains framework-owned; NPCs gain
the perk only through explicit profiles, resolved from the same central config.
Current player funding and NPC profile save/load are retained by their existing
owners; no old-save migration or dependency modification.
Focused automated models TESTED; native gameplay/tree layout UNTESTED.
[Combat contract](DESIGN/COMBAT.md#marksman-staggering-throw--2026-10-19).

## 2026-10-19 — Centurion darts, full G damage and no projectile tempering — DECIDED / IMPLEMENTED

User explicitly classifies both `centurion_projectile_dart` and
`centurion_projectile_dart_shock` as Dwemer. Apply canonical physical material
`dwemer`; their shared full thrown base becomes26.4 with current balance.
G always releases at strength1 regardless of held time; show one full-damage
value rather than an unreachable35%–100% range.

No MarksmanThrown, Arrow or Bolt may be improved by smithing at this stage.
Preserve available crafting recipes. Deny upgrades in canonical resolved policy,
smithing rules and mutation handlers; projectile damage display ignores tempering.
This resolves the audit's missing-tempering concern by prohibiting that feature,
not by adding a contact multiplier. Self-enchanting remains prohibited under its
existing rule. No old-save migration; current save/load semantics stay intact.
Focused automated checks TESTED; native gameplay UNTESTED.
[Items](DESIGN/ITEMS.md#thrown-physical-damage-audit--2026-10-19),
[Crafting](DESIGN/CRAFTING.md#projectiles-craftable-but-not-temperable--2026-10-19).

## 2026-10-19 — Thrown surface presentation and optional Arrow Stick — DECIDED / IMPLEMENTED

User requests ordinary throws without a magical surface explosion, verification
of native enchantment behavior, and compatibility with Arrow Stick58299. Native
OpenMW source skips physical-projectile explosion when area<=0; all current19
reviewed thrown enchantments are zero-area. Suppress the inert SFP selector's
inherited impact VFX for all throws, retaining real actor-contact Strike.

For environment recovery, extend the existing throw owner with an optional bridge
to Arrow Stick1.6.3's published placement event. Honor its chance/enchantment
settings and delegate material/water/effects/pickup/despawn to that owner. Use the
real authenticated SFP collision and corrected model rotation rather than native
crosshair/scatter prediction. No actor sticking, dependency edits, parallel loot
placement or duplicate native release events. This extends the earlier scenery-
spent policy only when the optional loaded mod accepts placement. Native game
checks remain UNTESTED. [Contract](DESIGN/ITEMS.md#inventory-backed-left-hand-throwing--2026-10-19).

## 2026-10-19 — Real inventory left-hand throws — DECIDED / IMPLEMENTED

User extends the accepted animation experiment to real inventory throwing weapons
and explicitly includes damage and enchantments immediately. This supersedes the
earlier cosmetic-only limitation. Preserve original MarksmanThrown identity and
use public inventory hooks for virtual equipped selection, mutually exclusive
with native Arrow/Bolt ammo: the engine cannot equip a real thrown record into
Ammo without redirecting it to the right hand. No proxy arrows or dependency
changes. Use the chosen original model on a unique own left-hand socket whose
native mirrored curve shares the arm clock; no per-model copies/clock swaps.

Commit one exact owned source unit only after a valid inert SFP launch; aborts
cost nothing. The same source record enters ordinary Ranged Combat normalization,
Guard/Avoidance/armor/AP and victim lifecycle; deliver current elemental Strike
once on post-Avoidance contact with native MR/absorption and contact Ward/Mirror
bypass. Reuse existing fatigue/Marksman/Enchant progression and native GMST
recovery. Full-power thrown strength1 does not scale with held time. Request,
physical/resource/XP receipts and selection persist for current saves; pose aborts
on load. SFP cannot persist flight, so committed in-flight units remain spent,
without replay/refund. No previous-version migration. New native gameplay remains
UNTESTED. [Contract](DESIGN/ITEMS.md#inventory-backed-left-hand-throwing--2026-10-19).

## 2026-10-19 — Offhand melee hands and Quick Self aside — DECIDED / IMPLEMENTED

The user accepts the corrected FP left-hand throw as good, at least matching the
original animation. This confirms the observed FP baseline, not the complete
body/race/camera matrix. Extend entry to any of the nine melee weapon types,
including two-handed melee, idle native thrown weapons, and empty hands in
Nothing/Weapon stance. Keep the left slot empty: shields and explicitly confirmed
torches reject entry. Bow, crossbow, ammunition and non-weapon right items remain
excluded. Native thrown weapons are allowed while idle, following the user's
explicit equipment exclusions; an actual throwing attack still blocks entry.
Share the rule between PLAYER and GLOBAL; exact right item and initial stance
are revalidated, with transitions cancelling the throw.

Move the right weapon hand aside using only the frozen RightArm start pose of
the common Quick Self profile: central `weaponAsideProfile='default'` currently
resolves `quickbuff` through the existing shared animation helper. Keep the
borrowed pose at speed 0 through completion/cancel, without an OSSC cast trigger,
equipment swap, new asset or dependency edit. One supported playBlended handler
yields that overlay before an external same-group cast; no per-throw callbacks.
The accepted left throw, 0.35s minimum, unlimited READY, early-up queue, release
marker and cosmetic-only gameplay remain unchanged. No numeric balance or save
format change. New aside/2H visuals and the wider native matrix remain UNTESTED;
focused actual-module hand/overlay/lifecycle models and shared casting consumer
regressions PASS; native aside/2H presentation still needs confirmation.
[Current contract](DESIGN/CASTING_ANIMATIONS.md#left-hand-knife-throw-experiment--2026-10-18).

## 2026-10-19 — Offhand FP pose mirrors around the eye — DECIDED / IMPLEMENTED

Screenshot061 shows the READY phase correction still leaves the fist too far
inward. FP must mirror the native arm around the Camera eye plane, not assume
that a parent bone's local Z is camera-right. Bake a source-derived rigid
correction into only the left clavicle; preserve the idle parent frame, right
weapon, all other arm curves and existing hold/release route. Native torso bob
after READY is not transferred to the retained parents. Restore native mirrored
knife grip with central `holdGrip.angleDegrees=0`; the former88-degree custom
turn displaced the handle along the fingers. No new combat or camera controller.
Later FP acceptance and the hand/aside extension are recorded above; the full
native matrix remains UNTESTED.
[Current contract](DESIGN/CASTING_ANIMATIONS.md#left-hand-knife-throw-experiment--2026-10-18).

## 2026-10-18 — Held offhand windup and calibrated knife grip — DECIDED / IMPLEMENTED

User requests a windup while holding G and a throw only after button-up, and
authorizes correcting the screenshot-confirmed grip. The cosmetic preview uses
the shared prepared timeline with an explicit left-arm-only route and a native
READY marker (`shoot max attack`, the fully drawn-back pose; `shoot min hit`
belongs to the subsequent forward stroke). Windup takes0.35s; READY can be held indefinitely. An early button-up
queues the throw after that minimum windup. Release occurs only at the subsequent
animation release marker. This adds no damage/power scaling, stamina cost or item
consumption. Ordinary spell/weapon casting permissions and timelines retain their
defaults. Only this visual route clamps its first segment at READY and restarts
the same group at that identical pose on button-up, preventing a long frame from
playing through release during a hold.

Static held knife and READY-rebased animated release meshes separate the frozen
hold from the independent VFX clock. Select FP/common TP/beast TP pairs. A central
TEST grip correction initially turned the knife88 degrees about the handle pivot;
that proposed calibration is superseded by the native grip decision above.
Own YAML disables blending only into our start/ready keys. No dependency changes.
See [current animation contract](DESIGN/CASTING_ANIMATIONS.md#left-hand-knife-throw-experiment--2026-10-18).

## 2026-10-18 — Left-hand throw animation experiment — DECIDED / IMPLEMENTED

User authorizes trying a custom left-hand throw before deciding whether to pursue
the full mechanic. First deliver a developer-gated cosmetic knife preview: keep
the right weapon equipped, animate only the left arm, hide the held knife and
launch one inert SFP visual at the custom release key. No damage, inventory
consumption, enchantments, poison, XP, stamina cost or production dual-wield rule
is introduced. Test input is G with an ordinary remappable action. Both hands,
casting/Guard/attack state and cancellation are checked. New assets derive only
from the user's vanilla Morrowind files; installed dependencies stay read-only.
This does not approve the researched dual-wield mod as a dependency.
See [animation status](DESIGN/CASTING_ANIMATIONS.md#left-hand-knife-throw-experiment--2026-10-18).

## 2026-10-18 — All enchanted projectiles use simple elemental damage — DECIDED / IMPLEMENTED

User replaces every remaining arrow/bolt/thrown enchantment with only Fire,
Frost or Shock: poison/paralysis remain separate launcher coatings. Enroll all56
official-master sources (25 arrows/12 bolts/19 thrown), including the lootable
Centurion dart. No TD/OAAB records or new physical/material/price rules. Central
`enchantingMvp.projectileEnchantments` owns explicit source/element/tier mapping:
fixed10/15/20/25/35 over1s, Touch/area0. Details and notable replacements are in
[Items](DESIGN/ITEMS.md#elemental-projectile-enchantments--2026-10-18).

Use the existing native projectile CastOnStrike route, with one real native
elemental row per private ENCH, no autocalc and cost/reserve0. Native Ammo/Thrown
does not debit weapon charge; the consumed projectile is the resource. Preserve
the shared bow payment/effect and launcher poison owners, native resistance/
absorption/Enchant skill-use rules, and contact Ward/Mirror bypass. No second
damage relay/controller/native Reflect or physical Avoidance timing rewrite.

Centurion dart is player loot from `replenishammoShock`, so it shares Shock25
without the old area; its NPC attack also changes. Correct Wasting Shard and
Cruel Viper Bolt's mismatched old Shock to Frost. Remove every old poison,
Paralysis, weakness, resource/attribute damage, silence/blind/dispel, skill buff,
Self row and old5000 Slaying damage from these exact replacements.

Learning/default artifact/script protections remain existing rules; this pass
does not add a source whitelist/blanket ammo ban or permit creating enchanted
ammo. Native simple elemental rows can become recognized by the generic learning
path, including named sources without existing protection; individual rarity/
quest-source classification is not newly decided here. Use existing test supply
at20 each. Current saves use existing native/ammo owners; no previous-version
generated-record migration, dependency edit or registration. Scoped models and
native records TESTED; native gameplay UNTESTED.

## 2026-10-18 — Final ten melee weapons and two Bloodmoon staves — DECIDED / IMPLEMENTED

User approves all twelve remaining proposals. Apply the ten fixed contact
profiles and two item-use profiles in the
[final table](DESIGN/ITEMS.md#final-ten-melee-weapons-and-two-casting-staves--2026-10-18).
Four ordinary berserker weapons teach Fire; three ordinary silver weapons teach
Damage Stamina. The three Soultrap quest/special sources stay protected. Retain
all previous71 reviewed profiles. No transferable Paralysis or new archetypes.

Silver Staff of Paralysis remains physical melee with Fatigue30 on hit. Native
type5 alone cannot classify it as a casting staff: the existing enchanting
classifier accepts an exact item authenticated by the existing melee-source
owner. Only that source follows ordinary weapon learning; record-only/blank/
unknown/casting-staff classification and the existing staff crafting catalogue
stay. Do not introduce a parallel staff catalogue or broad name/type exception.

Flesh Channel uses the ordinary Bonewalker summon, base60s, through the existing
staff→casting→Conjuration owners, without its old self damage. Lucky Break uses
ordinary Heal Self II, base40, through the existing healing owner, replacing
random Luck. Existing item input/prepare/release/charge/refund/current-save and
spell perks/limits remain; no Magicka, school XP or empowerment. Both new casting
sources are protected from learning. Authored central source facts extend the
existing native byte validator to these two Bloodmoon sources; no TD/OAAB scope.

Keep prices, physical fields, names/assets/scripts and museum copies. Existing
count1 supply includes all twelve; no new controller, native Reflect, dependency
edit, script registration or previous-version migration. Scoped actual-consumer
models/native records are TESTED; native gameplay remains UNTESTED.

## 2026-10-18 — Seventh ten weapons; simpler strike effects — DECIDED / IMPLEMENTED

User approves the seventh table, including removal of both victim and wearer
Paralysis from the Flawed Dwemer Jinksword. Apply only the agreed contact powers
through the existing reviewed profile group; exact source identities, provisional
values and charges are in the
[seventh-batch table](DESIGN/ITEMS.md#seventh-ten-reviewed-melee-weapons--2026-10-18).
Barenziah's Daedric Dagger changes from manual use to Fire40 on hit; Tracker's
Longsword gets paid Frost30 instead of the original zero-cost/zero-reserve Frost.

Preserve the Ancient Silver Dagger's exact native ID and `BILL_MarksSpiritSummon`
activation script through existing scripted-item identity rules. No new quest
controller, script changes or target exclusion. Ordinary witch Winterwound
Daggers and Skaal Tracker swords teach only the standard Frost archetype under
the user's standing non-unique learning rule; the dagger's slow is not learned.
Blood Axe remains protected because its Absorb Health is a catalogue unique
effect. Other seven new sources remain protected; previous61 profiles stay.

Keep prices/physical fields/scripts/assets, museum copies and TD/OAAB exclusions.
Use existing contact/charge/slow/learning/save owners and count1 test supply, with
no new registration, native Reflect, dependency edit or old-save migration.
Scoped models/native records are TESTED; native gameplay remains UNTESTED.

## 2026-10-18 — Sixth ten weapons; Severio and Clanbringer elemental contact — DECIDED / IMPLEMENTED

User approves the sixth table, replacing Severio's proposed Stamina Cost
Reduction and Clanbringer's Impact Resistance/Attack Speed with simple elemental
contact damage. Developer chooses Fire25 for Severio and Frost30 for Clanbringer.
The other eight proposals remain; exact identities, values and costs are in the
[sixth-batch table](DESIGN/ITEMS.md#sixth-ten-reviewed-melee-weapons--2026-10-18).

Extend the existing reviewed profile group. Suldreni's Mace uses the existing
paid-contact receipt and victim-local Frenzy owner at power30 for5s, with one
hostile resistance/absorption outcome and no projectile Ward/Mirror, generic
native payload, school scaling/XP or extra spell crime. Soscean uses ordinary
one-handed Thrust AP20, with no directional exception or Impact permission.
Adamantium Shortsword and Her Ebony Scimitar are reviewed faction equipment
held by multiple NPCs: permit their approved resource/elemental archetypes through
the existing shared learning policy. The other eight remain protected. Preserve
Clanbringer's scripted Thirsk appearance and existing record identity policy.

All values are provisional. Keep original prices, physical fields, scripts,
assets, museum copies and earlier profiles; no TD/OAAB enrollment, native
Reflect, dependency edits, new controller or previous-version save migration.
Silence continues to permit scrolls and enchanted items, as the user reaffirmed.
Scoped actual-consumer models and native record checks are TESTED; native gameplay
of this new batch remains UNTESTED.

## 2026-10-18 — Fifth ten uniques; Fork silences its wearer — DECIDED / IMPLEMENTED

Fork Silence is superseded by the explicit2026-11-01 user removal below. Other
items and shared Silence rules in this historical decision remain unchanged.

User approves the fifth table and replaces the proposed Fork contact damage
with constant Silence on its wearer, preserving the original restriction on
casting. Other approved effects are in the
[fifth-batch table](DESIGN/ITEMS.md#fifth-ten-reviewed-unique-melee-weapons--2026-10-18).
Use existing central profiles, paid contact/pure-stat/Impact/equipped owners;
Sunder adds Shock40 and the Volendrung1.5/1.5 physical Impact exception.

Fork uses native ConstantEffect Silence1 plus the existing equipped-effect
ledger's own binary Silence contribution. OpenMW equipment Silence can otherwise
be resisted by its wearer; this curse must still block ordinary spells at high
MR. The existing aggregate native Silence gate remains the sole cast authority,
without a separate Fork gate/controller/spell. Save/remove only the owned offset;
foreign Silence survives. Existing scroll/item and maintained-buff rules remain.
Silence cancellation preserves held input edges: clearing the status does not
restart a canceled cast until a fresh press. Preparation/READY/button-up release
and all animation permissions/timings stay.

Preserve Sunder/Keening Wraithguard damage/journals and Heart checks, Fork's Netch
quest, and Solvistapp's Valbrandr quest. Existing smithing/poison identity rules
already preserve artifacts/scripted weapons; explicitly preserve Solvistapp ID
through the existing equipment metadata without granting artifact perks/stats.
Valbrandr's native script consumes `HitOnMe Solvistapp` each time health falls;
new Frost DoT would cause a false quest failure. Exclude only Solvistapp's paid
enchantment against exact `draugr_valbrandr` before charging/delivery, leaving its
one ordinary physical hit and native script intact. No quest variable/script or
third-party edits. Other poison/spell/companion damage retains native quest rules.

Keep physical fields/prices/types/assets, museum copies, RU/EN and old41 profiles.
Current save owners remain; no previous-version migration or new registration.
Native gameplay of this batch remains UNTESTED.

## 2026-10-18 — Fourth ten unique melee weapons — DECIDED / IMPLEMENTED

User approves the proposed fourth batch, revising Seasplitter to Damage Fatigue
only, Airan-Ammu's Axe to elemental contact damage, and Fury to Attack Speed
only. Retain proposed Fury speed10%; choose Fire25 for the unspecified element.
The other approved effects and provisional costs are in the
[fourth-batch table](DESIGN/ITEMS.md#fourth-ten-reviewed-unique-melee-weapons--2026-10-18).

Apply identical Fire40/Damage Fatigue30 to both King's Oath records. Symmachus
uses native ConstantEffect Attack Speed15/MR10 through existing pure-stat and
defense consumers, with no extra equipped MR ledger or native Reflect. Hunter's
battleaxe has nominal Two-Handed AP25 through ordinary Chop and Normal/Power
rules. Bloodskal retains its native one-handed type; Light of Day retains its
existing separate vampire-owner damage script. Preserve all scripts, physical
fields, prices, museum copies and RU/EN. No TD/OAAB sources or new controller.
The reviewed group now has40 distinct weapons/41 source profiles, all protected
from learning and covered by existing count1 test supply. Current save/load
uses existing owners; no previous-version record migration. Native gameplay of
this new batch is UNTESTED.

## 2026-10-18 — Third ten uniques: immediate Bipolar cure and Hunter Impact — DECIDED / IMPLEMENTED

User changes Bipolar Blade to Fear followed immediately by Courage on the same
victim, explicitly without a period of Fear, and Hunter's Spear to the current
Volendrung physical Impact effect. Retain the other eight proposals.
[Exact identities, provisional magnitudes and charges](DESIGN/ITEMS.md#third-ten-reviewed-unique-melee-weapons--2026-10-18).

Bipolar uses the existing paid-contact receipt and victim-local Illusion owner:
Fear30 then Courage15s, Fear fallback15s; one charge debit, one hostile absorption/
MR outcome, no projectile Ward/Mirror, school XP or additional Illusion crime.
Courage is attempted even if Fear fails; only confirmed Courage cures owned
Fear and protects from subsequent Fear under the existing Courage rules.
Native scheduling may make the initial Fear visually unnoticeable. Keep exact
source cleanup, strongest-source limits and paired deferred order/current-save
continuation. No native generic Fear/Rally enchantment or separate controller.

Hunter's Spear has no paid magic and reuses Volendrung's configured1.5 stagger/
1.5 knockdown force and Power-only artifact knockdown permission, with ordinary
thresholds, target gates and recovery immunity. All thirty reviewed weapons stay
non-disenchantable and in the existing count1 test supply. Preserve prices,
physical records, museum copies, dependencies and RU/EN. No TD/OAAB enrollment,
native Reflect or previous-version migration. Native gameplay remains UNTESTED.

## 2026-10-18 — Second ten unique melee weapons and Bitter Mercy hybrid — DECIDED / IMPLEMENTED

User replaces seven of the proposed second batch powers with elemental contact
damage. Bitter Mercy combines Shock contact with held reflection like Chrysamere,
without its healing or Fire Resistance; remove the original native Reflect and
summon. Shimsil, Illkurok, Stormforge, Conoon Chodala's Axe, Airan-Ahhe's Spirit
Spear and Widowmaker receive only elemental on-hit powers, replacing their
earlier proposed passive/use effects. Retain the proposed Temreki Soultrap/Absorb
Fatigue, Black Hands Absorb Health/short movement slow and Ane Teria movement/
attack slow. Developer chooses the unspecified elements and provisional values
in the [second-batch table](DESIGN/ITEMS.md#second-ten-reviewed-unique-melee-weapons--2026-10-18).

Extend existing reviewed unique profiles and shared contact/source/learning
owners; all twenty remain non-disenchantable. Bitter Mercy uses the existing
staff input/payment and Mirror/Ward providers with one shared1500 pool:
contact10, channel30/s prepaid as3/0.1s,100WP/100WP/s, no physical DR, Magicka,
school XP or scaling. Contact reductions remain ordinary Enchanting rules.
Release/menu/unequip/empty/break stops the held power; current load never resumes
it automatically. Keep the contact payload separate from the sole staff-owned
held marker. Hybrid refunds preserve intervening contact spending. No native
Reflect, dependency edit or new controller/save owner.

Keep original names/prices/physical fields and museum copies; new sources are
Morrowind.esm only, no TD/OAAB. Existing profile-group startup/load grant includes
all twenty at count1. Current save/load uses existing owners; no old generated
record migration. Native gameplay remains UNTESTED.

## 2026-10-18 — Ten reviewed unique melee weapons — DECIDED / IMPLEMENTED

User approves ten proposed unique weapon effects, with Crescent changed to extra
armor penetration and Skull Crusher additionally made very light. Extend existing
contact/payload, native constant/pure-stat, equipped resistance and unique weight
owners. No separate combat or enchantment controller. Central provisional values
and exact identities: [Items table](DESIGN/ITEMS.md#ten-reviewed-unique-melee-weapons--2026-10-18).

Crescent grants nominal Two-Handed AP25 percentage points through its explicit
Slash direction, ordinary Normal/Power multipliers and cap. User's follow-up
replaces the greatsword family's Thrust direction for this exact weapon and its
registered poison/temper forms. Other greatswords keep Thrust; subtype/perks
remain greatsword/twohanded. Skull Crusher grants
Attack Speed15% and actual/logical weight1.0 while retaining its native one-handed
type. Magebane combines paid Damage Magicka60 with equipped Resist Magicka15%,
including at empty charge. Other approved effects use fixed on-hit magnitudes;
Umbra retains Soultrap-first delivery and the two undead weapons reuse existing
Turn Undead20. Eight paid profiles receive100 base contacts per pool; existing
Enchanting discounts and prices remain. All ten are protected from learning.

This explicitly replaces the preceding transport-only balance decision for7
overlapping original records, adding the3 other reviewed identities. Preserve
the immutable67-entry provenance manifest and60 remaining original profiles.
Museum copies/other quest stages/other TD/OAAB records are outside this review.
Keep dependencies read-only, existing RU/EN presentation and current save owners;
no previous-version generated-record migration. Native gameplay is UNTESTED.

## 2026-10-18 — Requiem-owned melee contact and on-hit enchantments — DECIDED / IMPLEMENTED

User selects the Requiem-side repair and unified on-hit owner. Extend existing
Attack Tempo, Charge contact assistance, Combat and bow/melee payment/delivery
modules. Player weapon contacts select a live target at the animation Hit key;
release freezes only the exact weapon, direction and Normal/Power mode. Charge
keeps its swept witness in the same owner. Suppress the old native player contact
before its successful-hit side effects and reject its victim Combat tail; never
replay a second native attack. Unsupported foreign native strike weapons retain
their native route. Engine/dependencies remain read-only and unchanged.

Contact-geometry correction after the one-handed gameplay regression: admission
uses current physics surface gap under the existing weapon Reach, not pathfinding
agent extents or distance between feet. Separate horizontal yaw and native pitch
admission; body-aware rays retain occlusion. Target render bounds only choose
limited height samples/cull far targets; actual opposing physics witnesses
admit contact. Source height/eyes use player feet and engine tracked head because
first-person render bounds contain arms/weapon only. No blanket Reach increase,
new attack controller, external patch or enchantment rebalance.

Restore the owned visual Strike offset and medium Normal/large Power follow from
released mode in the existing Attack Tempo, because native suppression zeros the
engine's visual strength. Keep central phase/recovery/input values and native
audio; no duplicate swish playback or new animation controller.

Convert231 static native melee strike sources (111 elemental+52 standard+Molag
Bal+67 remaining official weapons) to empty held CastOnUse selectors plus paired
private ENCH carrying their unchanged real payload rows. Empty selectors have
zero native AI rating; do not rely on clearing an already chosen native item
cast or on an unaffordable-cost sentinel. Shared authenticated logical sources
retain learning/UI/recharge. GLOBAL uses generated WEAP carrier RECORDS only
(no world/inventory objects) for native magic, with the exact real item attached. Four previously owned artifact profiles retain their
explicit behavior. Created melee and authoritative Bound perk weapons use the
same contact/payment contract; Bound remains free. Reject manual native use.
Keep bow release payment, constants and manual/channel powers in their owners.
The67 newly covered weapons retain their current effects and balance; the user
will choose their replacement enchantments later. No additional TD/OAAB scope.

One post-Avoidance contact owns one terminal charge receipt and one physical
commit. Generic effects use one native activeSpells application per recipient,
with Soultrap first and normal resistance/absorption; Ward/Mirror do not block
contact effects. Queue magic before resuming the same physical attack after two
positive unpaused victim updates. Preserve source-specific artifact exceptions,
Self/area recipients and ordinary learning/recharge/UI. Empty charge, failed
artifact procs and retries cannot repeat payment. Pending current-version save
state and receipts survive load; retry the same payment on a delayed reply rather
than committing physical death without acknowledgement. No old-save migration.

For40 original autocalc sources, freeze the computed original Strike capacity
into the private native ENCH with autocalc disabled. Otherwise native Use-capacity
calculation can halve/clamp the pool during automatic recharge. Shared pure
`native_enchantment_values` retains the original fractional contact quote through
exact source IDs; integer native ENDT fields do not redefine payment balance.

This supersedes older native CastOnStrike transport choices, including Molag
Bal; it does not change their approved effect values. Automated models and
native record checks do not establish live OpenMW ordering/contact/capture.
Native gameplay remains UNTESTED. [Implementation](DESIGN/COMBAT.md#native-melee-release-time-target-selection--2026-10-18).

## 2026-11-01 — Remove the Fork's equipped Silence — DECIDED / IMPLEMENTED

The user explicitly removes Silence from the Fork of Horripilation. Retain its
exact quest/private link but make the existing constant payload empty and remove
the profile's owned passive. No replacement effect, reach/stat rebalance, global
Silence change or alteration of the strict Netch damage rule. Self magic remains
legal; damaging magic/poison/companions remain forbidden for that quest.
The reported airborne-target access problem awaits a separate behavior/geometry
choice; proposals are not accepted balance decisions. Scoped tests PASS, native
casting/reach acceptance UNTESTED.
[Contract](DESIGN/QUEST_DUELS.md#fork-casting-restored-airborne-netch-access-pending--2026-11-01).

## 2026-11-01 — Giant Netch takes damage only from the Fork — DECIDED / IMPLEMENTED

The user requires every damaging hit against the quest Giant Netch to come from
the Fork of Horripilation, and explicitly confirms that magic, poison and
companions also violate the condition. Audit actual resolved contacts throughout
the encounter, rather than equipment at death or just the killing blow. A
violation is irreversible for that attempt; misses and fully prevented damage
do not violate it. A clean Fork kill advances the original quest to60; a failed
kill advances55. Preserve the native shrine's return-Fork/Spear reward/stage70.

Extend the existing final Combat result with an observing quest owner and a
GLOBAL journal authority; no parallel hit/damage system. Native effect and Health
audits cover non-contact damage. Retire only the old native result writers in
owned addons and explain the strict condition in RU/EN acceptance/journal text.
Keep target stats/placement unchanged. The later explicit user instruction above
removes the Fork's equipped Silence.
Current audit/journal confirmation state saves; no old-save migration. Native
gameplay acceptance remains UNTESTED.
[Contract](DESIGN/QUEST_DUELS.md#giant-netch-damage-only-from-the-fork--2026-11-01).

## 2026-11-01 — In-world address in NPC dialogue — FINAL

The user explicitly requires that NPC dialogue never address the protagonist
as «игрок» / "player", and asks to retain this for future quest rework. Use
Morrowind's contextual in-world forms: «чужеземец» / "outlander", a fitting
title, actual character name or natural ты/вы/you. `%PCName` is valid for a real
name, but not when it exposes the source test PLAYER name `игрок` / "player".
Apply to new/reworked NPC replies in both RU and EN; technical documentation and
settings are outside NPC speech. Persist the authoring rule in AGENTS22.
The Garding/Bero quest uses outlander in its six affected replies; source IDs,
conditions and result scripts remain intact. Do not globally rename characters.

## 2026-11-01 — Bounded protection after a quest duel — DECIDED / IMPLEMENTED

The user reports unwanted post-duel invulnerability. Supersede the previous
ceasefire lasting until cell departure/new admission: keep ending-session
protection and only2s of simulation-time grace after active-session cleanup.
Use central `questDuels.postDuelGraceSeconds=2.0` (TEST / NOT FINAL). Save remaining
time; expiry republishes no ceasefire, restoring ordinary damage/retaliation
without leaving the manor. Keep late-hit protection during grace and the shared
observer's sanctioned-hit isolation; no fresh hostility merely from expiry.
No Health/stat rebalance, reward change, legacy migration or external edit.
[Contract](DESIGN/QUEST_DUELS.md#bounded-result-protection-and-in-world-address--2026-11-01).

## 2026-11-01 — Garding fights at Bero's manor; retries retained — DECIDED / IMPLEMENTED

The user explicitly moves the bout from Arena Pit to Dram Bero's manor and
keeps repeat attempts. Use the existing Garding resident in
`Vivec, St. Olms Haunted Manor`; no duplicate, forced placement or NPC/CELL
override. Remove only his native Arena branch/teleport and Arena DuelActive
ownership; update the dialogue cell filter, request results and RU/EN replies.
Journal/rewards, nonlethal rules, GUI suspension and saved ceasefire stay shared.

Confirm the NPC's actual native Combat target before admitting the player's
first punch or a resumed bout. Keep a bounded readiness handshake, using the
existing AI interface; do not clear crimes or disable bystanders. Numeric balance
is unchanged. Native navigation, bystander/crime behavior and gameplay UNTESTED.
[Contract](DESIGN/QUEST_DUELS.md#manor-location-and-retained-retries--2026-11-01).

## 2026-11-01 — Dialogue-safe fist duels and physical Guard feedback — DECIDED / IMPLEMENTED

User reports the unpaused dialogue allowing Garding to attack and a lethal
extra hit after the loss message. Require actual PLAYER UI readiness and
suspend the pair while a native menu is open, without pausing the world. Retain
an exact pair ceasefire beyond native result acknowledgment until a new valid
bout or arena departure, including current saves and final-tail queued hits.
Do not block PLAYER attacks against unrelated actors after the bout.

User explicitly rejects sparks for bare-hand Guard and for stance exhaustion.
Emit metal VFX only on actual weapon/shield contact; preserve sounds, ordinary
lowering/recovery and genuine impact GuardBreak feedback. Current combat
balance is unchanged. Arena location and authored nonlethal retries remain;
user asks about their design, not an approved replacement in this correction.
[Duel contract](DESIGN/QUEST_DUELS.md#unpaused-dialogue-and-safe-completion--2026-11-01),
[feedback](DESIGN/COMBAT.md#guard-feedback-requires-contact--2026-11-01).

## 2026-10-29 — Reusable nonlethal quest fist duels — DECIDED / IMPLEMENTED

User approves Garding's Bero Support duel without weapons, armor or magic,
nonlethal for both participants and reusable for later quests. Dram explains
the main rules; Garding reminds them and explicitly requests admission. Permit
ordinary unenchanted clothes; forbid enchanted items, consumables, casts,
scrolls/item powers, throws and outside help. Temporary active magic must end;
preserve food/alcohol and permanent passive abilities. A violation/defeat permits
retry with no quest reward and champion restoration, preventing cumulative chip
damage. Do not normalize either fighter's attributes, skills, Health or Fatigue.

One shared Lua session/actor rule set extends existing Combat and action owners.
Native arena/dialogue bridge keeps the original journal/reward owner; other
arena quests retain their scripts. Remove Garding's native health70/knockout/death
auto-wins; dead-champion support is refused. Current balance surrender20%, floor1,
checks0.1s and bounded confirmation are TEST / NOT FINAL; native gameplay UNTESTED.
[Contract](DESIGN/QUEST_DUELS.md).

## 2026-10-29 — Full block against unarmed hits with bare hands — DECIDED / IMPLEMENTED

User approves fully blocking unarmed hits with bare hands while armed hits
remain impossible to block without a weapon/shield. Keep current humanoid-only
admission (Player/NPC/native-biped Creature); do not expand it to animal natural
attacks or projectiles. Set central handtohand ordinary base/cap1.00/1.00 and
bypass ordinary Fatigue-ratio weakening for this tool only. Perfect hands cannot
absorb less than ordinary hands. Preserve all shared READY/facing/resource
checks, holding/contact costs, Perfect cost/perk/recoil benefits and insufficient
Fatigue GuardBreak. No free protection against an unaffordable hit; no other
tool rebalance or new controller. Native acceptance UNTESTED.
[Contract](DESIGN/COMBAT.md#full-unarmed-guard--2026-10-29).

## 2026-10-29 — Fivefold reduction of fist Strength bonus — DECIDED / IMPLEMENTED

User approves the proposed reduction: derivedAttributes.strength.
handToHandFlatBonusAtAnchor50→10. Keep Strength threshold40, anchor80/root curve,
Health base12.5 and Normal/Power multipliers1/1.5. Strength100 now gives+12.24745
and total24.74745/37.12117 Health before defense, without other bonuses, versus
Steel Dagger45.04280/67.56419 at matching Agility100. Reduce only attribute flat
bonus, not explicit equipment/spell/racial H2H or weapon/other Strength effects.
FINAL flat-bonus direction stays intact; no new cap/controller/record/state.
Native balance acceptance remains UNTESTED.
[Contract](DESIGN/ATTRIBUTES.md#human-fist-strength-tuning--2026-10-29).

## 2026-10-29 — Human fists deal Health only — DECIDED / IMPLEMENTED

The user explicitly selects only Health instead of Health+Fatigue. Successful
human NPC/Player fist contacts convert either positive native resource payload
to the existing normalized Health formula, with damage.fatigue0. The same
normalizer/attack/tail owns the change; no second delivery/direct Health write.
Preserve previous Health strength, flat Strength/item effects, percentage sources,
Normal/Power, ordinary armor/Guard/Avoidance/difficulty and zero-payload rejection.
Centralize the existing reference100 and Health scale0.25 under combat.handToHand.

This supersedes the earlier native fatigue-until-knockout resource behavior
ONLY for ordinary human fists. Failed/zero/weapon/ranged/magic, natural CREA and
NPC werewolves keep their existing routes. No new sneak bonus, knockout perk,
legacy converter activation or state/migration is introduced. Native reach0.40
and its documented shared-AI consequence remain as decided separately.
[Contract](DESIGN/COMBAT.md#human-fist-health-damage--2026-10-29).

## 2026-10-29 — Shorter native fist reach — DECIDED / IMPLEMENTED

The user reports excessive fist distance after the weapon Reach reduction.
Use native fHandToHandReach0.40 from centralized `combat.handToHand.reach`,
generated into all three owned addons by the existing native-combat builder.
With unchanged fCombatDistance128, fists have51.2 reach versus dagger64 and
ordinary one-handed76.8. Numerical value is TEST / NOT FINAL; native visual/AI
acceptance remains UNTESTED. Preserve current damage, timing, contact owner,
weapon/creature physical contact ranges and state; do not add a second H2H contact controller.

This supersedes the half-Reach experiment's unarmed exclusion ONLY for native
NPC attacks (Player included; engine werewolves share that branch). Unarmed
CREA, humanoid or animal, use distinct native/owned natural-attack reaches and
are not converted to human fist physical reach. The shared native empty-weapon
AI approach/start calculation DOES use this GMST for CREA too, so those native
opponents seek a closer distance; document and test that consequence rather
than claiming their AI is unchanged. Requiem-owned creature contacts retain
their separate ranges. No global fCombatDistance change,
external patch, old-save migration or new per-actor range gate.
[Contract](DESIGN/COMBAT.md#native-fist-reach--2026-10-29).

## 2026-10-18 — Slightly increase one-handed Reach — DECIDED / IMPLEMENTED

User requests a small increase for all managed one-handed weapons after the
half-Reach experiment. Developer balance choice: add0.10 Reach to each of the11
one-handed profiles: dagger/tanto0.50, shortsword/wakizashi0.55, other1H0.60.
Keep the8 two-handed profiles at the half-Reach values. Same handling scope and
existing native/generated owners; speed and phase timing stay unchanged.
This supersedes the preceding one-handed half-Reach targets. Native gameplay
remains UNTESTED. [Current table](DESIGN/ITEMS.md#approved-subtype-values--2026-10-18).

## 2026-10-18 — Half-Reach melee experiment — DECIDED / IMPLEMENTED

Historical initial experiment; the later one-handed adjustment above supersedes
its11 one-handed values. User requests halving attack distance after the wall-contact
observation. Halve Reach for all19 currently managed melee construction profiles,
including their518 native identities and newly generated Bound/enchant/poison/
temper/cursed derivatives. Preserve speed ratings, native Speed and all player
phase timings. Keep the previous scope exclusions; this experiment does not
change projectile range, unarmed/creature attacks or the global combat-distance
setting. The baseline and current experimental Reach are both retained in the
[subtype table](DESIGN/ITEMS.md#approved-subtype-values--2026-10-18).
Native gameplay and visual contact accuracy remain UNTESTED; no final contact
calibration is claimed. Use the existing config/helper/native builder, with no
dependency edits or old-generated-record migration.

## 2026-10-18 — Approved melee subtype handling — DECIDED / IMPLEMENTED

User accepts the proposed18 subtype pairs and separate long spears as the19th
handling subtype. Apply the [approved table](DESIGN/ITEMS.md#approved-subtype-values--2026-10-18)
uniformly across materials and ordinary enchantments, including clear-form
unique/museum records. Scope:455 official records+55 explicitly crafted external
gap-fill records+8 derivative cursed identities. The20 bespoke/ambiguous forms
outside the approved constructions remain unchanged. No new item exceptions
are chosen in this pass. All other TD/OAAB weapons remain outside the scope.

Speed values are relative ratings, with straight sword1, continuing the current
Skyrim-like player cadence. Preserve the existing coarse family calibration:
native Speed=family native anchor*target rating/family rating; player phase
seconds=family phase seconds*family rating/target rating. All six player phases
use the same ratio in the existing Attack Tempo owner; native NPC playback uses
the authored native Speed. Perks/pure haste/physical slow compose once. Preserve
the separate native Power recovery visuals and mechanical recovery lock.

Handling identity is independent of damage/skill/perk construction. Shared
metadata and native Reach must agree. Ordinary crafted weapon provenance extends
the existing enchanting save owner and is consulted only for handling; it must
not change canonical pricing/material/damage inheritance. Existing Bound,
poison, temper, cursed and generated-record owners remain authoritative. No
parallel controller, runtime model/name inference or old-save migration.

## 2026-10-18 — Melee Speed/Reach audit scope and future subtype normalization — DECIDED

User requests uniform base Speed and Reach within each melee construction
subtype, with individual exceptions to be chosen explicitly afterwards.
First report existing deviations; do not apply normalization before this review.
At the audit stage exact targets were pending; the later approved handling
decision above implements the accepted values. Individual exceptions remain pending.

Include original Morrowind, Tribunal and Bloodmoon weapons. Exclude TD/OAAB
except the explicitly supported, craftable gap-fill weapons in
`equipment_set_manifest` that also have an actual smithing recipe. Current
intersection contains55 external melee bases (30 OAAB/25 TD), not every external
weapon with a compatible material or model. Requiem cursed copies are derivative
copies, not independent statistical baselines. For this audit use the mode of
162 ordinary craft bases, counting each base once; enchanted/artifact/museum
copies must not determine the reference. An observed mode is not an approved
target or proof that every deviation is a bug.

Subtype inference by model/record evidence is audit-only. Do not silently change
runtime construction profiles or classify special forms as ordinary weapons.
The later approval separates the three curated long spears. Player Attack
Tempo and native NPC Speed have different consumers and must be considered when
the actual normalization is designed.
[Audit/status](DESIGN/ITEMS.md#melee-speedreach-audit--2026-10-18).

## 2026-10-17 — Final twelve ordinary melee sources and transferable Attack Speed — DECIDED / IMPLEMENTED

User assigns the remaining ordinary melee sources: direct Health damage becomes
Fire; the6 former +7 weapon-skill utilities become a small Attack Speed bonus;
Aegis and Merisan Club become single Damage Stamina sources. Developer TEST
choices: Netch2 Fire15/600/6, Spider2 Fire10/400/4, Aegis Damage Stamina20/800/8,
Merisan10/400/4 (power/reserve/base cost). All6 damaging effects are fixed1s Touch
CastOnStrike,area0; remove both original Aegis effects, including paralysis.

For the6 skill weapons, use provisional constant +10% Attack Speed while equipped,
through the existing native ConstantEffect and pure `requiem_fortify_attack_speed`.
This follows native equipped lifetime, including sheathed equipment; no timed
activation, charge upkeep or separate controller. The trigger choice was offered
as an optional clarification and implemented using the stated recommended default.
Only existing armed attack timing consumers apply the bonus; no extra native
Fortify Attack/Skill, movement, casting or Hand-to-Hand speed.

All12 ordinary sources are learnable. Add weapon-only `attack_speed` with explicit
`weaponTrigger='constant'`; shared selection, PLAYER display and creation must
honor this metadata. A single ENCH cannot combine constant and strike effects:
reject mixed-trigger dual recipes, including forged GLOBAL requests. Existing
soul/capacity power scaling applies to crafted haste (not a fixed10% inheritance),
with native Self/duration0/charge0/cost0. Native spellmaking/enchanting visibility
flags stay hidden; the Requiem catalogue explicitly authorizes this creation.
Use existing native records/save and pure readers, no additional stat/lifetime
owner. Names, physical stats, prices, assets, loot and shared original ENCH stay.
[Design/status](DESIGN/ITEMS.md#final-twelve-ordinary-melee-sources-and-attack-speed--2026-10-17).

## 2026-10-17 — Remaining ordinary damaging CastOnUse weapons — DECIDED / IMPLEMENTED

User extends the existing ordinary melee conversion to clear damaging manual-use
sources that match already approved archetypes/mappings. Native source audit
finds exactly6 remaining ordinary sources:4 Iron Viper weapons (`iron viperaxe`,
`iron viperblade`, `iron vipercleaver`, `iron vipermauler`) with `viper_enu`
Poison become Damage Stamina5,200 reserve/base2; Steel Poisonsword with
`poisonbloom_en` Poison becomes Damage Stamina10,400/4; War Axe of Wounds with
`wound_enu` Drain Health becomes Fire15,600/6. Reuse central weak/cruel/dire TEST
tiers, matching the existing iron/steel Viper and Wounds families.

All six become fixed1s Touch CastOnStrike,area0 and teach their existing ordinary
archetype. Steel Poisonsword's former ranged area10 payload is replaced by that
single-contact rule. This changes only the six exact original records; existing
shared ENCH, names, physical data, prices, assets and loot are preserved. Other
Self skill/restoration, mixed, direct Health-damage and special/quest/artifact
sources remain undecided. No new effects, controllers, grants or old-save migration.
[Design/status](DESIGN/ITEMS.md#remaining-ordinary-damaging-castonuse-weapons--2026-10-17).

## 2026-10-17 — Two Turn Undead blades and held Water Spear — DECIDED / IMPLEMENTED

User explicitly replaces the former Self-use effects of Steel Blade of Heaven
(`steel blade of heaven`) and Saint's Black Sword (`saint's black sword`) with
Turn Undead on strike, matching Spear of Light: fixed20 marker for1s,
reserve800/base cost8. Reuse the current victim-local native receipt resolver:
undead receive20 magic damage, those at level<=20 flee for6s, subject once to
native resistance/absorption. Both ordinary sources teach `turn_undead`.

Water Spear (`water spear`) instead becomes held Water Breathing through the
existing Weapon Casting preparation/payment and `RequiemDetectChannel` native
utility owner. Sustain only during an authenticated paid hold; remove only the
owned +1 native Water Breathing contribution on release/interruption/load.
Central TEST economy is300 reserve and2 charge/s (1 per0.5s prepaid packet),
using the shared0.6s item preparation. No Magicka, school XP or new transferable
utility archetype. Exact original and registered poison/temper variants qualify.
Preserve physical data, prices, assets, loot and shared original ENCH. No grants,
old-save migration or third-party changes.
[Implementation/status](DESIGN/ITEMS.md#two-turn-undead-blades-and-held-water-spear--2026-10-17).

## 2026-10-17 — Approved victim-only on-hit replacements — DECIDED / IMPLEMENTED

User narrows the proposal to existing on-strike, non-Self, ordinary melee
weapons and explicitly chooses: Poison→Damage Stamina; Paralysis→Damage Stamina;
Drain Health→Fire; Spear of Light→Turn Undead. Apply only35 reviewed records:
26 Poison,4 Paralysis,4 Drain Health and1 Light. The4 direct Health-damage
netch/spider weapons remain undecided;17 manual/Self/mixed sources stay excluded.
No absorption substitution is approved in this pass.

Extend `enchantingMvp.standardMelee` and existing native contact/learning owners.
Reuse central elemental TEST tiers:5/200/2,10/400/4,15/600/6,20/800/8,25/1000/10
(power/reserve/base cost), all fixed1s Touch. Poison family source ENCH selects
its explicit tier; former paralysis uses20, former Drain Health15, Spear20.
Spear uses the shared Turn Undead resolver:20 magic damage to undead and fear
through level20 for the existing6s before native resistance reduces power.
Living targets receive neither custom outcome. All35 are ordinary learnable
sources; preserve original names, physical data, prices and distributions.

The new native Turn Undead source requires an applied native marker as payment
and defense proof, consumed once by activeSpellId/item/caster in the shared
victim resolver. Remaining charge is not payment proof: a final paid hit can
leave0, and positive charge may be insufficient. Preserve receipts through
existing Combat current-save state; retire rejected-contact receipts and do not
remove other effects from mixed ENCH. Use the already-resolved native power
once, skipping a second defense check for the resulting fear. Keep existing
paid bow dispatch and non-native Bound fallback routes.
[Source map and status](DESIGN/ITEMS.md#approved-victim-only-on-hit-replacements--2026-10-17).

## 2026-10-17 — Standard melee on-hit source mapping — DECIDED / IMPLEMENTED

User authorizes unambiguous existing ordinary weapon mappings to approved
Requiem on-hit effects. Keep the Morrowind-only melee scope; do not invent
replacements for Health damage/drain, poison, paralysis or unrelated utility.
Three sources pass the source/distribution review: Daunting Mace becomes Damage
Stamina10; Spirit-Eater becomes Damage Magicka10; Mephala's Teacher becomes
Frost10 + Damage Stamina10. All native Touch strike effects last1s with fixed
magnitude; reserve/base cost are400/4 for the single effects and800/8 for the
pair. These are developer TEST values, using the existing native contact owner.
All three are ordinary leveled Temple stock/rewards; Daunting Mace also appears
in ordinary weapon loot. They can teach their one/two archetypes through the
existing explicit source policy. Drain→Damage is scoped to these exact records.

Protect three previously unreviewed Soul Trap sources instead of treating them
as ordinary: Soul Drinker is a unique quest reward; Dwemer Pneuma-Trap and
Scourge of Bthungth have sole authored placements without generic loot sources.
No native source conversion is applied to these three. Karpal/Dagoth, existing
artifacts, staffs, ranged/ammunition/thrown and TD/OAAB remain outside the pass.
Preserve physical data, prices, distributions and shared original ENCH.
[Source table/status](DESIGN/ITEMS.md#standard-melee-on-hit-sources--2026-10-17).

## 2026-10-17 — Four transferable resource weapon effects — DECIDED / IMPLEMENTED

User approves Damage Stamina, Damage Magicka, Absorb Stamina and Absorb Magicka
for ordinary weapon enchanting; other new effect proposals remain undecided.
The resource absorptions are no longer artifact-only archetypes. Absorb Health
and poison remain outside the transferable library; Paralysis stays excluded.
Use the existing shared catalogue, learning, weapon creation and NPC-service
route with native `damagefatigue`, `damagemagicka`, `absorbfatigue` and
`absorbmagicka`. Do not alias temporary native Drain Magicka/Fatigue to damage.
Source magnitude/charge is not inherited when learning. Existing source
protections still apply even when an artifact contains a learnable effect.

This approves the four archetypes, not a new magnitude/cost tier or a mass
conversion of original weapons. Existing original sources remain unchanged;
unreviewed named `karpal's friend` and mixed `dagoth dagger` are explicitly
blocked pending item review. NPC creation can supply an ordinary source for
subsequent learning through the existing loop. No new native records, old-save
migration, test grants or third-party changes.
[Design/status](DESIGN/ITEMS.md#four-resource-weapon-enchantments--2026-10-17).

## 2026-10-17 — No transferable weapon paralysis — DECIDED / IMPLEMENTED

User rejects repeatable Paralysis weapon enchantments and retains paralysis for
weapon poisons. Remove the `paralysis` learnable weapon archetype and classify
native `paralyze` as excluded from player/NPC-service enchanting. This is a
catalog policy change, not a change to the native MagicEffect: existing poison,
spell, scroll and combat-control consumers keep their current behavior.
Existing original weapons still carrying native paralysis await an explicit
replacement review; do not silently invent a new effect or remove shared native
ENCH records. No old-save conversion/migration is added.
[Current scope and pending sources](DESIGN/ITEMS.md#no-transferable-weapon-paralysis--2026-10-17).

## 2026-10-17 — Simple elemental melee enchantments — DECIDED / IMPLEMENTED

User requests all clear elemental weapon enchantments and learning from every
non-unique source; explicitly limits this pass to melee. Review111 original
Morrowind.esm weapons with one Fire/Frost/Shock effect, including12 former
CastOnUse items normalized to contact. Exclude ammunition/thrown/ranged, TD/OAAB,
mixed effects, existing converted staffs and previously reworked artifacts.
The105 ordinary sources teach existing elemental archetypes;6 artifact/quest/
special uniques are explicitly protected, including registered poison/temper
origins. Learn the archetype, never the found magnitude/charge.

Use existing player-created weapon semantics: private native CastOnStrike ENCH,
one Touch effect for1s, fixed magnitude and explicit central TEST reserve/cost.
Ordinary tiers5/10/15/20/25; named protected values are in central config.
Preserve physical records/prices/distribution and shared source ENCH. No second
damage/charge/defense owner, new effect archetype, native Reflect or spell.
Native melee retains its existing pre-Lua Avoidance/skill-cost/perk-refund limits;
this task does not replace it with Goldbrand's post-Avoidance owned relay.

PLAYER preview and GLOBAL destruction share source analysis. GLOBAL derives
policy and learned effects from actual item data instead of trusting client
`teaches`. The original catalog-only FINAL audit remains source evidence; this
user-authorized scoped review now integrates111 rows, leaving725 others pending.
[Source map, balance and status](DESIGN/ITEMS.md#simple-elemental-melee-enchantments--2026-10-17).

## 2026-10-17 — Original binding weapon prices and reserves — DECIDED / IMPLEMENTED

User requests a price/charge review after the weapon-family conversion. Central
developer TEST prices: each Tanto1000, Katana1500, Demon Mace3500, Spear1500,
Battleaxe1750; the three reviewed bows retain1500. Demon Mace's physical Ebony
base must not be priced below an ordinary Ebony Mace (current1920).
Tanto reserve/cost becomes150/10; other forms retain300/20. Every full reserve
provides15 fixed60s activations. Equivalent Demon/Devil/Fiend/named/trapped copies
within one form share the same effect economy. No new version power tiers.

Profiles feed price-only rows to the existing canonical equipment economy;
native WPDT and physical characteristics remain unchanged. Charge uses existing
LOAD, payment, refund and recharge owners. No recharge-service formula, perk,
duration or save-schema change. [Table/status](DESIGN/ECONOMY.md#original-binding-weapon-economy--2026-10-17).

## 2026-10-17 — Original Demon/Devil/Fiend weapon family — DECIDED / IMPLEMENTED

Extend the reviewed Demon Longbow binding to all original Morrowind weapons
whose activated enchantment summons a weapon:15 source records, including the
three existing bows, Anarenen's named tanto and the trapped Fiend Spear copy.
User explicitly excludes every TD/OAAB weapon, including Azra's Mace.
User further specifies tanto→tanto and katana→katana. Add item-only Bound Tanto/
Katana variants from original Daedric templates, reusing Dagger/Longsword spell
profiles and the existing Bound lifecycle without new learned spells/scrolls.
Other sources summon the existing Requiem Mace, Spear, Battleaxe or Heavy Bow.
Use the same prepared Weapon Casting action,
fixed60s lifetime and central TEST charge economy (reviewed above); remove the original
secondary elemental shields from these weapon activations.

Reuse current casting/payment/bound owners and conditional exact-source
restoration, including registered poisoned/tempered sources. The12 newly
converted weapons receive private ENCH links; shared source enchantments remain
unchanged. Preserve physical stats, appearance, flags, source scripts
and distribution. No spell permission/perk rebalance or old-save migration.
[Implementation and status](DESIGN/ITEMS.md#original-demondevilfiend-weapon-family--2026-10-17).

## 2026-10-17 — Chrysamere passive and held channel — DECIDED / IMPLEMENTED

User explicitly corrects the initial timed implementation: reflection and5HP/s
must be a held Weapon Casting channel like Shadow Bow. Equipped Fire Resistance
remains25%. TEST tuning:100WP/100WP/s versus Mirror200WP/200WP/s; reserve1500,
30charge/s paid as3 per0.1s. No fixed duration or150-per-use activation. Fixed item
power has no skill/perk/empowerment/refund/physical DR scaling or Magicka/XP.

Extend existing attribute, staff-channel payment and Ward owners, using one
private inert CastOnUse ENCH selector and one WP pool. The same paid held time
authorizes reflection and healing; release/unequip/menu/empty charge/break stops
both. Remove the timed Spell/marker/lifetime/fallback/save layer. Current-save
channel reset never auto-resumes or replays healing/refills charge. Native Reflect
is forbidden. Preserve
existing physical stats/visuals and shared original ENCH/museum copy.
[Design](DESIGN/ITEMS.md#chrysamere--2026-10-17).

## 2026-10-17 — Banish applies to all eligible Daedra — DECIDED / IMPLEMENTED

User explicitly corrects the earlier summon-only spell rule: Banish Daedra
removes ANY canonical Daedra at level20 or lower, including ordinary/named and
unregistered summoned actors; higher-level Daedra receive200 damage. No new
special exception for named/quest actors is introduced. Existing managed summons
keep lifecycle/status cleanup; ordinary targets disappear with their inventory
without a corpse or synthetic death. Extend the existing spell victim/GLOBAL
owners with an explicit world-removal flag. Weapon Banish and Scourge contact
rules retain their existing behavior. Level20/damage200, rank/cost/cast permissions
and projectile defenses are unchanged. Models TESTED; native Banish UNTESTED.
[Current design](DESIGN/CONJURATION.md#banish-numbers-and-scourge-summon--2026-10-17).

## 2026-10-17 — Scourge hybrid and Banish numbers — DECIDED / IMPLEMENTED

User approves Scourge's two effects:100 fixed pure Health damage on contact
against every canonical Daedra, including summons, plus normal Dremora summon
on item activation through the existing enchanted-item/Conjuration route.
Contact never instantly removes a summon and bypasses MR/weakness, absorption,
Ward/Mirror and physical armor. Keep normal summon perks/variants, base60s and
the common cap. Central TEST item economy is one1500-charge pool, base use100
and contact10, with existing applicable payment modifiers. Preserve117.5
physical damage, mass12.5, value10000 and original visuals/identity.

Extend existing contact and staff owners: one private CastOnUse ENCH/inert
selector is authored only by staff LOAD; exact original/private ENCH and
registered poison/temper origins retain both powers. Other items cannot acquire
the artifact power by sharing its ENCH. Current-save charge/receipt/summon
owners remain; no external changes or old-save migration.

Initially change only Banish's numbers to level20/fallback200. The later decision
above supersedes this entry's registered-summon-only removal restriction;
preserve its direct-Health fallback, Adept/base80 and cast flags.
Command30/base120/60s remains unchanged. Existing legacy magnitude/MR mapping,
registry, saved-receipt and XP limitations are not repaired by this decision.
[Items](DESIGN/ITEMS.md#scourge--2026-10-17),
[Conjuration](DESIGN/CONJURATION.md#banish-numbers-and-scourge-summon--2026-10-17).

## 2026-10-17 — Daedra balance and ordinary weapon damage — DECIDED

Apply the accepted12-family/34-version level/HP table and ordinary natural AR
through the existing creature/summon/Combat owners. All Daedra lose native
ResistNormalWeapons protection, including uniques outside generic stat
replacement. Preserve unrelated resistances and no-native-Reflect policy.
Current runtime cancels the positive resistance with a saved owned offset on
the usual local defense update; native first-contact timing remains UNTESTED.
Do not alter foreign ability/spell records or dependencies.

Starting TEST AR: Dremora60/80/100; Flame/Frost/Storm Atronach96/120/144.
Golden Saint/Dark Seducer Base80 plus actual equipped Daedric shield20, Superior
100 plus actual tower shield30, giving100/130 while equipped at the user's
request for more protection due to shields. Other accepted natural AR remains
Scamp20/Hunger30/WingedTwilight40/Clannfear50/Daedroth80/Ogrim100, equal across
tiers. All contributions join one Armor/AP total; no separate original
Atronach weapon-type multipliers. Mage roles and unique/extra-family stats
remain separate pending balance. [Current implementation](DESIGN/NPC_AI.md#2026-10-17--applied-daedra-balance).

## 2026-10-17 — Full Fatigue admission for player Power attacks — DECIDED / IMPLEMENTED

User requires enough Fatigue to cover the full Power attack cost. Player melee
classification checks existing final cost at the Power threshold, before
release/payment. Exact equality succeeds; insufficient funds give NORMAL with
no Power commitment/burst. Quote reuses Combat Stamina cost and modifiers;
admission stays fixed for that attack after payment. No upfront reservation,
second payment, NPC-native attack redesign or migration. Supersedes historical
zero-Fatigue moving Power. [Status](DESIGN/COMBAT.md#2026-10-17--full-fatigue-required-for-player-power-attacks).

## 2026-10-17 — All targeted projectile aim and utility interception — DECIDED / IMPLEMENTED

Explicit user direction selects Destruction Fireball as the flight reference for
Banish Daedra, Burden and every other Requiem flying spell. This supersedes the
older Burden first-person actor-pitch/torso-only aiming policy. All targeted
projectiles and their supported scrolls now use existing elemental_projectile_aim
resolveBolt: rendered-view reticle in first person, existing actor-centred third
person. No changes to Fireball/Destruction streams, projectile speeds or balance.

Extend the existing targeted carrier and common reflect_channel Ward owner to
cover Banish Daedra, Command Daedra and Burden before actual payload application.
The carrier is inert; one gameplay Ward decision consumes real source power.
Banish/Command use their selected native effect power (now20/30 respectively,
following the later Banish numerical change); Burden uses selected
central40/60 magnitude despite its marker baseCost0. Full Ward block spends the
cast without applying the native effect. Break passes the full effect. Mirror
launches an actual outward unreflectable return carrier through the same flight
owner; it applies only after return collision, with defender as actual caster,
original potency/Stability, no second payment/XP and no repeat-reflection loop.
After the owned decision native Reflect is explicitly bypassed, while the one
existing native resistance/absorption application remains. No native Reflect
source, external code/asset edit, duplicate Ward pool or second delivery system.

Audit covers27 public flying spells plus private staff Soultrap (28 profiles),
with existing elemental/Sun and typed mental defense owners retained. Unsupported
future targeted carrier types fail closed until assigned a defense route. The
current native vanilla interception and NPC Ward-provider limitations remain;
non-projectile Touch/Cloak/weapon-contact policy is a separate scope. Existing
transient casts clear on load without refund/replay; no legacy migration.
[Audit/status](DESIGN/MAGIC.md#2026-10-17--projectile-defense-and-flight-audit).

## 2026-10-16 — Deterministic physical control — DECIDED / IMPLEMENTED

The post-recovery5s physical interval in this historical decision is superseded
by [the 2026-11-06 policy](#2026-11-06--no-immunity-after-physical-recovery--decided--implemented).

Explicit user instruction supersedes the earlier Volendrung probability profile
and inherited ordinary/melee-capstone/charge rolls. All Requiem physical stagger
and explicit knockdown outcomes compare effective force against thresholds;
there is no physical control RNG. Ordinary Melee/Ranged hits can stagger without
a perk. Knockdown requires an explicit source: melee capstone, Stunning Precision,
Armor/Block charge, or Volendrung Power. Natural negative-Fatigue knockout remains
an independent engine resource consequence. Magical Freeze/Shock/Sleep and
unrelated enchantment procs (including Razor10%) retain their existing rules.

Central TEST values: stagger threshold1, knockdown threshold2; ordinary force
retains weapon/Normal-Power/damage-fraction/Fatigue/size modifiers, then Impact
Resistance and Juggernaut. Explicit melee knockdown uses pre-resistance ordinary
force×2, special size/resistance and Acrobatics; Volendrung instead uses×1.5,
with its ordinary physical stagger boost×1.5 already included once in raw force.
Melee perk permission takes priority without a second artifact check. Failed
knockdown falls through to ordinary force, never guaranteed stagger. The>2.5×
relative body-volume gate still prohibits explicit melee/artifact knockdown.
Power Shot multiplies ordinary ranged force×2 inside its existing target-size
gate; Stunning Precision additionally requires the knockdown threshold (1s).

Both charges use force1.5×(effective attacker mass/target mass)^1.5×(1−Impact
Resistance), with the same1/2 thresholds. Physical mass remains body+RAW worn
armor; Shield adds actual shield mass then×1.25 and retains its hard size gate
for knockdown. Armor failed forward knockdown against a heavier target can
backfire only if inverse charge force reaches the knockdown threshold; the
attacker checks its own immunity independently of the target. Both controllers
report contact; existing victim Combat resolves control. Non-KD
charge Fatigue damage is capped above zero, including immune/NONE outcomes.

One victim-local physical state covers every source/wielder: no repeated
physical control during a reaction, then5s immunity AFTER native recovery ends.
Damage continues. Only successful control starts protection; insufficient force,
blocked/avoided/lethal damage and exhausted attacks do not consume a window.
Existing native animations, reversible knockout ledger (normally1.5s) and damage
owner remain. Observe actual hit/knockout/recovery groups with isPlaying;0.75s
start grace bridges callback-before-play/missing animation. Current state/lease/
immunity save-load and paused timers are mandatory, without old-save migration.

Volendrung remains exact original `dwarven_hammer_volendrung` plus registered
poison/temper origins for armed actors; physical158.5/mass27.5/value14000, no
ENCH/charge. Existing developer grant and public RU/EN tooltip are retained.
No extra hit/controller, addon rebuild, dependency edit or native Reflect.
[Rules/status](DESIGN/COMBAT.md#2026-10-16--deterministic-physical-control).

## 2026-10-16 — Mace of Molag Bal: three native contact effects — DECIDED / IMPLEMENTED

User explicitly confirms three effects together: Soultrap, Absorb Magicka and
Absorb Fatigue on hit. TEST values in the existing `weaponOnStrike.molagBal`
profile: Soultrap3s, fixed25 Magicka +25 Fatigue over1s, reserve1500/base cost15,
one developer copy. Replace old Absorb Strength/long variable Magicka effects.
Preserve physical117.5, mass12.5, RequiemValue12000, original model/quest ID.

Use the existing engine CastOnStrike route with one private ENCH, not the
asynchronous owned melee relay: native on-strike is applied before the physical
Lua hit, allowing Soultrap to participate in a lethal first contact. A generic
owned event arrives too late to guarantee that order; no deferred physical-hit
controller or soul-capture implementation is added. Native soul eligibility,
gem selection, per-effect defenses, resource caps and charge skill adjustment
remain engine-owned; existing native PLAYER perk refund remains. This is not
the exact-conserved-transfer contract of the separate Magnus/Expert stream.

Extend the existing profile/content/native builder/description/grant registry.
A common authenticated `meleeProfile` serves presentation; `meleeSource` remains
owned-only and cannot double-pay or double-deliver native contact effects.
Native UI costs remain native, with an explicit authored base15/current-charge
row rather than a false fixed15→9 or100-hit quote. Ward/Mirror do not intercept
this on-hit ENCH; no native Reflect is granted/applied. Native Avoidance/timing
limits are documented, not silently redesigned. Original shared ENCH and museum
`_x` remain intact. No old-save migration, external edit or new registration.
[Behavior and limits](DESIGN/ITEMS.md#mace-of-molag-bal--2026-10-16).

## 2026-10-16 — Weapon contact enchantments bypass Ward/Mirror — DECIDED / IMPLEMENTED

User clarifies that magical interception by Wards and Shalidor's Mirror applies
to incoming magic projectiles; an enchantment delivered by a weapon contact has
no projectile for Mirror to redirect. Apply the contact exception generally,
not only to reviewed artifacts: native and player-crafted CastOnStrike melee,
ordinary enchanted bows and Auriel's on-hit Sunburst all bypass Ward/Mirror,
spend no WardPower and cause no reflection/refund. Existing Ward physical DR
is a separate rule and is unchanged. Ordinary weapon magic retains its existing
resistance/weakness and Spell Absorption rules. Activated weapon/staff spell
projectiles remain on their existing magical-defense route.

This explicitly supersedes the Ward/Mirror interception assumed in the earlier
Goldbrand, Eltonbrand and bow implementations. The weapon routes are implemented
inside Requiem's existing owners; native Reflect and dependency edits remain
forbidden. This task does not rework unrelated Touch, Cloak or mental-spell
routes; projectile-only interception is the design rule, not a claim that every
non-weapon transport has already been audited. See [Wards](DESIGN/WARDS.md#2026-10-16--weapon-contact-enchantments).

## 2026-10-16 — Mehrunes' Razor: 10% for 500 irresistible Health — DECIDED / IMPLEMENTED

User requests a 10% chance per successful melee contact to deal500 additional
Health damage, ignoring Magic Resistance and Spell Absorption. Ward/Mirror
cannot intercept this contact enchantment under the general rule above. This
is fixed damage, not an unconditional kill; common combat attribution, lethal
and essential-actor behavior remain authoritative. There is no Destruction
scaling, random damage range or inherited native Poison/Disintegrate payload.
Preserve original ID/quest/model and current physical99/mass4.4/value12000.

Extend the existing reviewed `weaponOnStrike` registry. Developer TEST charge
balance is1000 reserve/base10 per successful paid contact, including a failed
proc; the existing Enchanting discount applies once. Miss/Avoidance/empty charge
never roll or pay. One GLOBAL chance roll follows payment and a terminal saved
receipt, so duplicate delivery, recharge and current-version load cannot reroll
an old contact. Use one private inert ENCH and the common victim/VFX/UI/input
owners; grant one developer copy. No new controller, migration, registration,
external patch or native Reflect. [Item status](DESIGN/ITEMS.md#mehrunes-razor--2026-10-16).

## 2026-10-16 — Eltonbrand: stronger fire only — DECIDED / IMPLEMENTED

User requests Eltonbrand as a straightforward higher-Fire version of Goldbrand.
Developer TEST profile:45 fixed Fire per successful melee contact, reserve1000/
base expense10 (100 contacts before discounts), one developer copy. Preserve
physical base101.5, mass8.65, RequiemValue15000, model, original ID and quests.
Replace the old native Fire/Fortify Attack/Restore Fatigue payload with this one
owned Fire component; do not add buffs, resource restoration or new powers.

Extend the existing explicit `weaponOnStrike` registry/content/native builder
and grant loop for both profiles. Each exact ENCH and original/registered origin
keeps its own private hit ID. Existing contact/payment/receipt, Ward/Mirror,
absorption, resistance, VFX, UI and native-use guards are shared. Goldbrand stays
30/1000/10. Native `bluebrand`/`goldbrand` ENCH and museum `_x` remain unchanged;
the original Eltonbrand WEAP gets its private link in Requiem's addons. This
supersedes only the prior Goldbrand task's exclusion of Eltonbrand from rework.
No new controller, save schema or old-save migration.
[Status](DESIGN/ITEMS.md#eltonbrand-stronger-fire-only--2026-10-16).

## 2026-10-16 — Goldbrand: fixed fire on melee contact — DECIDED / IMPLEMENTED

User chooses Goldbrand as the first melee artifact after the bow pass. Preserve
its physical/economy profile93.5/8.65/12000, model, identity and quest distribution.
Developer TEST enchantment:30 fixed Fire damage on one successful melee contact,
reserve1000/base cost10 (100 contacts before Enchanting discounts). Misses and
explicit physical Avoidance do not pay. A contact blocked by physical Guard still
delivers the separate magic component; the existing Ward/Mirror, Spell Absorption
and Fire resistance/weakness resolve it. No Destruction scaling, Burning, spell
XP, area damage or manual weapon cast is introduced.

Keep one charge owner in existing Enchanting GLOBAL. An inert CastOnUse ENCH
prevents native melee double damage/payment; exact native Use/Quick/Ready are
blocked through existing Requiem guards. Only the original Goldbrand and its
registered poison/temper origins inherit this power. Assign a private ENCH in
our addons; original shared `goldbrand`, museum `_x` and Elton Brand stay intact.
Reuse Combat contacts and the existing victim/visual/Ward owners rather than
adding a controller or damage resolver. Current save/load retains contact and
payment receipts; no old-save migration. [Status](DESIGN/ITEMS.md#goldbrand-fixed-fire-on-contact--2026-10-16).

## 2026-10-16 — Reviewed bow prices, reserves and NPC recharge fees — DECIDED / IMPLEMENTED

User requests coherent prices/charge for all seven reworked original bows and
explicitly includes the general NPC recharge-fee correction. Developer TEST
prices: Auriel12000, Shadow10000, Bonebiter1500, Sanguine2500 and each of the
three identical binding bows1500. Preserve physical stats and existing effects.
Base reserve/cost: Auriel1500/25 (60 arrows); Bonebiter300/6 (50 arrows); binding
family300/20 (15 fixed60s casts); Shadow600 at2/s,1 per0.5s (300s); Sanguine
remains constant with no charge. These replace earlier raw/provisional values.

Explicit ordinary enchanted-weapon price overrides join the existing unique
numeric layer as value-only rows; they do not gain artifact/unique physical
bonuses. UI/trade use canonical RequiemValue, independent of native fallback.
NPC recharging costs5% of base item value for a full reserve, proportional to
the actual charge restored by the selected soul, rounded half-up with minimum1
gold for positive restoration. Preview and GLOBAL use one actual-plan helper;
creation keeps its separate50% fee. Soul-gem consumption and recharge power
remain unchanged. [Economy/status](DESIGN/ECONOMY.md#reviewed-enchanted-bow-economy--2026-10-16).

## 2026-10-16 — Sanguine Sureflight: fast Steel Heavy bow — DECIDED / IMPLEMENTED

User chooses a Heavy bow with the same launcher base damage and model as Steel
Longbow, with faster drawing instead of the proposed resource-drain effects.
Use Steel/Heavy metadata and its existing base48 tier; no new damage multiplier.
The passive ConstantEffect replaces the old activated Marksman+7 enchantment.
Provisional central draw-speed bonus25% multiplies only start→max-attack playback
and matching Fatigue timing: Heavy0.80→1.00, draw duration1.00→0.80s before other
modifiers. Full draw cost and hold drain rate retain existing Heavy rules.
The2026-10-18 audit confirms these are reference-timer durations; snapshot the
calculated Fatigue window per draw instead of resizing it when a modifier changes
mid-draw. This does not claim an engine animation-progress receipt.
Keep native weight4/value80, identity/distribution and physical WPDT fields;
replace model/icon from the Steel Longbow template. No new activation or charge
payment. [Implementation/status](DESIGN/ITEMS.md#sanguine-sureflight-fast-steel-heavy-bow--2026-10-16).

## 2026-10-16 — Devil and Fiend Longbows share Demon binding — DECIDED / IMPLEMENTED

User requests the same bow-summoning effect as the reworked Demon Longbow for
`devil longbow` and `fiend longbow`. Both use the existing Weapon casting action,
prepared `boundWeapon/eqcastr` release and fixed60s Requiem Bound Heavy Bow,
with exact original-source restoration. Replace their old native Bound/Lightning
Shield combination with the same pure binding route; no native secondary payload.
Keep individual source ENCH identities and raw charge/base-cost fields explicit:
Devil70/14, Fiend55/11; Demon remains30/6. These are explicit non-autocalc values,
not a promise to preserve the original autocalculated economy. Physical stats,
world distribution and ordinary Bound spells/perks stay unchanged.
The later bow-economy review above supersedes these initial raw charge values.
[Implementation and status](DESIGN/ITEMS.md#devil-and-fiend-longbows-shared-binding--2026-10-16).

## 2026-10-16 — Share static inputs within each OpenMW script container — DECIDED / IMPLEMENTED

Reduce repeated Lua roots through the supported `RequiemStaticData v1` interface,
registered before consumers in GLOBAL and each PLAYER/NPC/CREATURE container.
Keep canonical balance values and the existing equipment resolver. Getters return
ordinary tables with their raw keys and aliases intact; no config proxy or
sharing of resolver caches, actor state or spell/effect snapshots. GLOBAL uses a
separate entry path to the same implementation, as required by OpenMW registration
rules. LOAD/MENU/item contexts retain canonical construction. Existing staff
roster enrichment may add its deterministic derived strings once per container;
runtime crafted profiles still copy templates and own their state. No save schema
or migration. [Contract and validation](DESIGN/COMPATIBILITY.md#static-inputs-per-script-container--2026-10-16).

## 2026-10-14 — Merge OAAB harvest into main addons — DECIDED / IMPLEMENTED

User requests merging the separate harvest addon into Requiem. The single
`req_harvest_pearl` list is now included identically in the main/RU/EN addons:
65% empty, 30% ordinary pearl, 5% black pearl. Keep numeric balance and native
container resolution unchanged. Add OAAB as a master without reordering existing
masters. Retire the separate file, package entry and load-order entry. This
supersedes the earlier separate-file installation rule; both OAAB and TD remain
mandatory. No new state or save migration. See [Alchemy](DESIGN/ALCHEMY.md).

## 2026-10-14 — Absorption returns Magicka; Burden/Bonebreaker respect MR — DECIDED

User requests restoration of Magicka on owned Spell Absorption and Magic
Resistance attenuation of Burden and Bonebreaker's negative effects.

Implementation policy: return1Magicka per base spell-cost/weapon-charge unit,
configured by `spellAbsorptionReturn.magickaPerCost`. Scrolls use their represented
spell's base cost; zero-cost selectors are not the value of their payload. Apply
the existing empowered cost multiplier. Channels return only the corresponding
paid interval's base upkeep/charge; Cloak and moving-zone cost is distributed
across their duration/travel time. Multiple staff payloads split one base charge
cost equally; every eligible area victim has its own absorption outcome.
No damage-based refund, extra defense roll, native payload or native refund is
introduced. Ward block alone returns nothing through this mechanism. Credit is
victim-local, capped at current Max Magicka and never lowers an overfilled pool.

The two custom slows use current aggregate `Resist Magicka - Weakness to Magicka`
through their shared gameplay readers: multiplier `max(0,1-net/100)`.
This also responds to resistance changes while the native source is active.
Keep native durations, absorption/dispel/save ownership and existing potency/
movement caps; Burden load and jump attenuation stay coherent. No new native
Reflect, dependency changes or old-save migrations. See [Magic](DESIGN/MAGIC.md#owned-absorption-resource-return--2026-10-14).

## 2026-10-14 — OAAB Data and Tamriel Data are mandatory — FINAL

User reaffirms the existing requirement: both OAAB Data and Tamriel Data are
mandatory Requiem dependencies, including equipment, ore/ingots, crafting and
other resources. Old wording describing OAAB as optional is stale and superseded.
The harvest list is now integrated into the main and language addons by the
merge decision above; no separate harvest plugin is required.
No dependency files or gameplay balance change. See [Compatibility](DESIGN/COMPATIBILITY.md).

## 2026-10-14 — Bonebiter Bow: Bonebreaker — DECIDED

User accepts replacing the original Agility damage with a physical control
enchantment: movement −20%, physical attack speed −15%, both for5s on arrow
impact. Repeated hits refresh duration without stacking penalties. No additional
magic damage. Values are provisional. Preserve original physical weapon and
quest distribution; use the existing charge-on-every-released-arrow owner.
[Implementation and limitations](DESIGN/ITEMS.md#bonebiter-bow-bonebreaker--2026-10-14).

## 2026-10-14 — Bow enchantment charge is paid on every released arrow — DECIDED

User explicitly drops world-impact explosions and requests charge consumption
on every actual shot, including misses. This supersedes the earlier impact-only
payment rule below. Scope: the existing bow CastOnStrike route, including Auriel,
authored/player-enchanted bows and poison-coated variants. Cancelled draws do
not pay; insufficient charge leaves an ordinary physical arrow. Effects still
require the existing successful/eligible actor hit. Self/CastOnUse weapon casts
retain their dedicated input and economy; no additional shot fee for those bows.
Existing ENCH costs and the Enchanting perk discount are unchanged.
[Implementation/status](DESIGN/ITEMS.md#bow-charge-on-release--2026-10-14).

## 2026-10-14 — Auriel's Radiance on arrow impact — DECIDED

User accepts solar burst on arrow hits against undead/Daedra and explicitly
requires operation indoors and at night. No time, weather or sunlight gate.
Use existing Sun damage/category/area-defense rules, preserve physical bow
attacks. Payment is now on every released arrow, as superseded above; the Sun
effect still requires an eligible impact.
Initial TEST values:50 Sun damage,10ft radius,1500 capacity,25 base charge per
shot; shared Enchanting charge economy still applies. Only the reviewed
Auriel artifact and its registered derivatives receive this power.
[Implementation/status](DESIGN/ITEMS.md#auriels-bow-solar-arrow-impacts--2026-10-14).

## 2026-10-14 — Bow of Shadows: invisibility and movement channel — DECIDED

User requests a held Self enchantment on the Bow of Shadows granting
invisibility and +10% movement speed. Use the existing dedicated weapon action,
Self channel animation and charge owner, with existing Requiem concealment
and reveal rules. Both bonuses last only while the channel is active; speed
is a movement-percent bonus, not a Speed-attribute increase. Scope is this
explicitly reworked artifact. Charge upkeep10/s is a provisional implementation
baseline; capacity340 is retained. [Implementation/status](DESIGN/ITEMS.md#bow-of-shadows-held-self-channel--2026-10-14).

## 2026-10-14 — Weapon casting applies only to explicitly reworked weapons — DECIDED

The middle-mouse/remappable Weapon casting action supports Requiem-reworked
Self-effect weapons of any weapon type, not only staffs and bows. Only explicit
profiles and their authenticated owned/crafted records participate. An ordinary
native CastOnUse/Self enchantment, or an unreviewed item sharing an owned ENCH,
does not enroll a weapon. Do not convert untouched weapons automatically.
Reuse the current input, explicit cast-animation profile, preparation/READY/
button-up release, charge transaction and effect executor. A weapon's physical
attack must not overlap preparation. Ordinary physical attacks stay available.
This task adds no new item effects, balance values or weapon conversions.
See [Items](DESIGN/ITEMS.md#weapon-casting-for-all-explicitly-reworked-weapon-types--2026-10-14).

## 2026-10-14 — Demon Longbow retains binding through weapon casting — DECIDED

User rejects replacing the original binding with a curse/life-drain concept:
Ra'Virr's dialogue describes ordinary Telvanni imitations that temporarily become
bound weapons. Keep that identity. For `demon longbow`, use the same dedicated
button, preparation/READY/button-up release and unchanged OSSC `eqcastr` gesture
as the Healing Staff. The original bow stays equipped through preparation;
replacement starts only at the release marker after native item-charge payment.
No activation from arrow impact or automatic release when preparation finishes.

Reuse Requiem Bound Heavy Bow creation/equip/cleanup. Item duration is fixed60s;
the spell's duration perks do not change this item marker. Existing bound weapon
stats/ammunition/traits remain owned by their current system. Restore the
carried original bow/ammunition when this binding ends without overwriting a
later manual equipment choice. Scope is this bow; other Telvanni imitation
weapons are not converted yet. [Implementation](DESIGN/ITEMS.md).

## 2026-10-13 — Staff enchanting thresholds and full learning/creation loop

DECIDED / IMPLEMENTED; balance numbers TEST / NOT FINAL; native playtest UNTESTED.
User authorizes the complete existing-menu disenchant → learn → create loop.
Use current smithing-catalog bases. A same-day explicit follow-up also permits
found `wooden staff`: originally capacity20, Novice forms with minimum soul
strength15. The approved2026-10-26 material table supersedes this capacity with40;
the same ordinary soul/rank thresholds now also allow Apprentice forms.
Enchanting eligibility does not require a smithing recipe for this approved
exception; wooden crafting/tempering remain excluded.
Each concrete staff form requires BOTH minimum item capacity and minimum real
soul strength; keep existing perk soul caps. One effect per created staff.
Fireball is Adept with minimum capacity80 (now satisfied by Steel120 after the
material pass). Stronger souls
increase charge, not the learned spell's strength. Learn a form by destroying
an explicitly eligible source; scripted, artifact, quest, special unique and
unreviewed items remain protected. Ordinary spell learning is separate.

Existing NPC enchanting knowledge supplies ordinary forms whose authored
source is protected; the crafted result may itself be disenchanted. Artifact
powers and unique amplified/combined variants are excluded. Existing authored
staff assignments stay intact even where they exceed new creation thresholds.
Reuse current paid staff casting/animations/native ENCH charge, not a second
casting system. No dependency edits or old-save migration. Current-save profile
and knowledge persistence are required. Tables, source allowlist and statuses:
[Items](DESIGN/ITEMS.md#staff-disenchanting-and-creation--2026-10-13).

## 2026-10-12 — Ingredient availability, native harvest and coloured powders — DECIDED

Implement the approved fifteen slot changes across eleven ordinary ingredients
and only three base-value overrides: Black Lichen 30, Bloat 60, Scamp Skin 25.
Preserve common/heart/salt prices and all potion values/effect profiles. Improve
ordinary pure Exclusive Restore availability to native Health 6/Magicka 3/Stamina 5
pairs; powders bring totals to 10/7/17. Existing quality/discovery rules remain.
Exact slots and percentages are in [Alchemy](DESIGN/ALCHEMY.md).

Reduce twelve abundant plant families to one possible ingredient per container;
centralize chances in `alchemyMvp.harvesting`. Build narrow native CONT/own LEVI
overrides in all three existing addons, preserving unrelated/source fields and
shared vanilla lists. Base/RU retain winning source names; EN changes only FNAM
to English family/shell labels so Russian source names cannot override English
installations. Inventory and every other container field retain the same rules.
Shells use 65% empty /30% ordinary /5% black distribution. The 2026-10-14 merge
includes this list directly in every addon, superseding the original two-layer
packaging. Native resolved inventory persists; already
resolved old contents wait for ordinary respawn, no new save migration/reroll
system. Pre-resolution save outcome changes remain the engine's usual behavior.
Reduced free harvesting does not eliminate unchanged buy-and-brew arbitrage.

Replace the pale placeholder with seventeen Requiem-owned coloured PNG icon/
texture pairs and licensed TD Flour-derived NIF copies, retaining geometry and
material and changing only texture paths. Keep Tamriel_Data as a distribution
dependency and the resource notice; no installed master/dependency edits.
Grinding costs/gates/XP, starter grants and powder properties remain unchanged.
IMPLEMENTED and installed in the current live checkout /7 Lua syntax targets, 4 focused mocked Lua
models, 11 Python fixtures and complete 17-pair PNG/NIF validation TESTED.
Transparent icons are 32×32, opaque textures 64×64; native NIF parsing and static
colour/readability review pass. The guarded main transaction verified all 76 scoped
entries against reviewed hashes. The separate harvest entry was retired by the
2026-10-14 merge. Actual
OpenMW harvesting/brewing/rendering remain UNTESTED.
[Handoff](CHAT_HANDOFF_INGREDIENT_REBALANCE.md).

## 2026-10-11 — Starter kit for all grindable gemstones and powders — DECIDED

The user requests every permitted gem input and every manufactured powder at
startup. Grant all seventeen of each from the shared catalog; defaults ten
copies each under independent `alchemyMvp.gemPowderTestBootstrap`. Use the
existing craft receipt map, deduplicating the four overlapping ordinary gems.
Skip unavailable native pairs without recording them. Initial deficits only,
retain excess, current save/load/new-game and no refill after use remain.
No new state schema/migration or changes to grinding/Alchemy balance.
IMPLEMENTED / focused mock starter models TESTED / native OpenMW UNTESTED.
See [Alchemy](DESIGN/ALCHEMY.md).

## 2026-10-11 — Forge grinding of ordinary gemstones — DECIDED

Add gem powders through the existing forge resource-processing system:4 ordinary
base-game gems +13 OAAB gems,1 input → 4 portions, no separate perk or Armorer/hammer
requirement, no Smithing XP. Exclude TD gems and unique/cursed/scripted inputs.
Use the discussed17 × 4 logical-property draft as the initial ingredient matrix;
future balancing remains possible. Initial temporary visuals referenced TD Flour,
with base Bonemeal fallback; this placeholder is superseded by the 2026-10-12
decision. Stable Requiem
INGR IDs use the normal Alchemy knowledge/crafting and engine inventory saves.
Centralize numeric defaults in `crafting.gemPowders`; portion value is
floor(winning source gem value / yield), preventing profit from grinding alone.
Natural ingredient values/potencies/harvest were outside that initial scope;
the 2026-10-12 decision supersedes their unchanged state. Potion values remain.
Fix the existing FINAL no-skill/no-XP smelting mismatch in native processing
and CF XP hooks; retain CF minimum level 1 adapter limitation. Broader I8 XP audit
remains open. IMPLEMENTED / focused mock models TESTED / native gameplay UNTESTED.
See [Alchemy](DESIGN/ALCHEMY.md), [Crafting](DESIGN/CRAFTING.md).

# Canonical Decisions

## 2026-10-11 — Base-game alchemy crafting supplies at startup — DECIDED / IMPLEMENTED

DECIDED / IMPLEMENTED / 5 unique Lua syntax targets (2 production + 2 test files + 1 source fixture) and 3 unique focused models TESTED with mocked engine APIs / native OpenMW startup, inventory and crafting UNTESTED.
The user requested several copies of base-game alchemy tools and all base-game
ingredients. Use independent `alchemyMvp.craftingTestBootstrap.enabled=true`,
`apparatusCount=2`, `ingredientCount=10` and fixed source-derived ID lists:
20 usable tools (five grades × four types; 40 copies), all 95 ingredients
(950 copies), including unique/scripted ingredients. The source contains 22 APPA;
exclude its two skooma pipes `apparatus_a_spipe_01` / `apparatus_a_spipe_tsiya`,
which are not Requiem brewing tools, and expansion/mod-only IDs.

Keep separate saved `craftingProvisioned` and positive-potion `provisioned`
ledgers: independent toggles, initial deficits only, excess retained, successful
queued-move receipts, no refill after use/sale/brewing, unfinished-ID retry on
repeated setup/load, and new-game reset. Current test saves lacking only the new
crafting map receive supplies while retaining positive receipts. Remove only the
four master-tool/six ingredient entries from the old poison-kit config; the
complete helper owns these supplies and avoids queued overlap. Retain all other
kit entries, +50,000 carry, scrolls and hostile-caster disablement.

Do not change ingredient/apparatus prices, potion balance, Alchemy skill/perks,
crafting rules or enable the old broad fixture. Ingredient prices are a later
user decision. No old-payload migration/repair. Fully restart OpenMW; either a
new game or existing current test save can receive the supplies.
[Alchemy](DESIGN/ALCHEMY.md), [native checks](KNOWN_ISSUES.md).

## 2026-10-11 — Uniform potion weight, full positive starter and hostile caster off — DECIDED / IMPLEMENTED

DECIDED / IMPLEMENTED / 14 unique Lua syntax targets (4 production + 10 test files) and 14 unique focused models TESTED with mocked engine APIs / native OpenMW startup, inventory and saved-fixture cleanup UNTESTED.
The user approves ordinary positive potions and poisons, including crafted
mixtures, at uniform weight 0.5. Set all five `alchemyMvp.tierWeights` entries
accordingly; existing canonical LOAD and approved alias inheritance apply the
weight. The complete previously approved positive magnitude/duration/price tables
and mixture economics remain in force. Other item categories and quality
appearance retain their established rules.

Enable `alchemyMvp.catalogTestBootstrap` with `count=2`: the existing cumulative
starter grants 138 distinct canonical positive IDs ×2 =276 bottles, including all
five qualities of 27 scalable families and the three fixed cures. Use a current
saved per-ID grant map and unfinished-ID retry on repeated setup/load, with no
replenishment after use/sale/load
and no duplicate grant while native inventory moves are queued. Do not add the
original aliases or 15 poisons to this positive grant. Existing poison/weapon kits,
scroll library, their saved provisioning and +50,000 carry remain.

Disable `magicCasting.npc.testBootstrap.enabled` and retain the existing helper's
exact-owned saved actor retirement/retry. This removes the debug hostile caster
without broad NPC edits or a new cleanup system. Crafted-mixture cache version
advances 2→3: preserve current schema 3 identity/price/weight, reject older schema 2,
create new records for later crafting, and do not repair existing old generated
bottles. No legacy migration is introduced.
Fully restart OpenMW/new current-version test game for native checks.
[Alchemy](DESIGN/ALCHEMY.md), [economy](DESIGN/ECONOMY.md),
[NPC fixture](DESIGN/NPC_AI.md), [pending checks](KNOWN_ISSUES.md).

## 2026-10-11 — Complete positive-potion balance and priced mixtures — DECIDED / IMPLEMENTED

DECIDED / IMPLEMENTED / 11 unique Lua syntax targets (6 production + 5 test files) and 8 unique focused models TESTED with mocked engine APIs / native OpenMW gameplay and merchant quotes UNTESTED.
The user approved all 30 positive families / 138 canonical records. Use the exact
family magnitudes, durations and values recorded in [Alchemy](DESIGN/ALCHEMY.md)
and [Economy](DESIGN/ECONOMY.md), centralized in `balance_config.lua`.
Restore Health/Magicka/Stamina are 3/5/8/10/12 points/s for 20s. The final duration
amendment gives the seven combat buffs (Melee, Short Blade and Marksman damage,
Block, Impact Resistance, Spell Cost Reduction and Spell Absorption), plus
Movement Speed, 60/120/180/240/300s. The final prices supersede the earlier draft:
three damage families 15/35/60/100/150; Block 10/25/45/75/110;
Impact 15/35/60/100/150; Spell Cost 25/60/110/175/250;
Absorption 30/70/125/200/300; Speed 20/45/80/130/200.

Positive mixtures, including fixed cures, cost the nearest multiple of5 of
`max(effect values) + 0.5 * sum(other effect values)`; half-way values round
upward. Pure-poison mixtures and all poison balance retain their prior rules.
The shared `potion_balance_rules` API supplies `value`, `profile`, `mixtureValue`
and `tierForRecord` to canonical LOAD, alias inheritance, authoritative crafting,
knowledge-safe preview and current potion priority. Recognize generated quality
from exact canonical effect payload/price/appearance rather than the old common
quality-price table. Earlier value 35 cures and generic positive prices/profiles
remain historical text and are superseded by the approved tables.

Perks keep the existing brewing access/quality ceilings and do not multiply the
strength/duration of a consumed bottle. One active source per logical effect,
stronger replacement/equal refresh/weaker suppression, fixed single-variant cures,
current-version record/cache/active-source save/load and concealed-effect preview
rules remain. Bottle identities/weights/names/models/icons, ingredients, existing
consumer mechanics and defenses, trade modifiers, other potion categories and
starters/+50,000 carry remain. No old-save migration or third-party changes;
fully restart OpenMW and use a new current-version test game for native checks.
Prepare and check the candidate in the task-local verification copy; install
only the approved file whitelist with atomic copies and byte verification.
No bundle or ZIP is required by this pass.
[Native validation](KNOWN_ISSUES.md).

## 2026-10-11 — Lower scroll prices; Icarian costs 200 — DECIDED / IMPLEMENTED

The user finds the prior prices too high and sets ordinary ranks to
Novice 50/Apprentice 100/Adept 150/Expert 250/Master 500; Icarian Flight 200.
Knock Apprentice/Expert/Master 100/250/500 follows lock ceilings II/IV/V,
not executor rank, so Ekash now costs 500. Mage Armor I–VII costs
50/100/150/200/250/350/500 for fixed +20…140 AR/300 seconds. Ordinary variants
use each spell's actual rank: Poison Self/Touch 100/150 (Apprentice/Adept),
Aura I Self/Touch 50/100 (Novice/Apprentice); Common Disease both 100 and
Blight both 150. This supersedes prior uniform Self/Touch pricing because
the delivery variants are distinct complete profiles.
Master creature summons cost 500. Native Divine/Almsivi Intervention, Mark
and Recall retain their specific price 200; all BOOK weights remain 0.2.

Keep all 88 prices explicit in `balance.channelScrolls.economy.values`;
all 124 aliases inherit their actual target's `replacementKey` price,
independent of ID/name; aliases of the same complete profile stay equally
priced. Only price numbers and focused expectations change:
existing LOAD/effects/mapping/names/casting/native data/gates, 216 BOOK IDs/
212 selectable identities and starter 648 copies/no-refill/+50,000 carry remain.
Base values still use existing merchant quote modifiers; trade formulas,
spell-buying floors and stock/rarity remain. Source evidence is read-only;
no expansion mapping, external edit or old-save migration. Full restart.
2 changed Lua syntax targets and 2 focused actual-LOAD models TESTED with
mocked APIs; native values/UI and merchant quotes UNTESTED.
This supersedes earlier higher-price decisions.
[Magic](DESIGN/MAGIC.md), [economy](DESIGN/ECONOMY.md),
[checks](KNOWN_ISSUES.md).

## 2026-10-11 — Initial scroll rank prices — HISTORICAL / SUPERSEDED

The higher rank prices and Icarian 1,000 below record the prior pass; the
user's lower-price decision above supersedes those values and the uniform
Self/Touch pair exception.

The user requests prices matching the other scrolls' ranks and specifically
1,000 for Master Ekash. Set ordinary rank prices to Novice 100, Apprentice
200, Adept 400, Expert 700 and Master 1,000. Keep all 88 profile prices as
explicit numeric data in `balance.channelScrolls.economy.values`; do not
introduce a new runtime pricing formula. This supersedes the prior partial
canonical-template baseline.

Price the scroll's useful effect for exceptions: Knock Apprentice/Expert/
Master costs 200/700/1,000 by fixed lock ceilings II/IV/V, not executor spell
rank; `sc_ekashslocksplitter` inherits Master Knock at 1,000. Mage Armor
I–VII (+20 through +140 AR, each 300 seconds) costs
100/200/300/450/600/800/1,000; Icarian Flight costs 1,000. Self/Touch pairs
share the higher-ranked useful effect's price: Cure Poison 400 each
(Adept), Healing Aura I 200 each (Apprentice). Common Disease cures remain
200 each and Blight cures 400 each. The three implemented Master creature
summons (Lich, Golden Saint, Dark Seducer) and Mage Armor VII remain 1,000.

All 124 aliases inherit their actual canonical target price via
`replacementKey`, independent of original ID/name/native value. Native
Divine/Almsivi Intervention, Mark and Recall remain 200 each; all 216
current BOOKs remain weight 0.2. Existing merchant buy/sell modifiers still
apply to base value; quotes are not fixed to those amounts. Public-spell
buying rank floors, stock/rarity and trade formulas are unchanged.

The pass changes central numeric prices and focused checks only. LOAD
preflight/registration, effects/mappings/names/descriptions/models/icons,
native ENCH/text/scripts, original IDs/quests, gates, current-save casting,
212 selectable identities/131 public spells and once-only 216-ID/648-copy
starter/+50,000 carry remain. Frozen native evidence is read-only; no
expansion originals, external edits or old-version save migration. Full
restart is required. Two changed Lua syntax targets and two focused actual-LOAD models
TESTED with mocked APIs; native inventory
values/UI and merchant quotes UNTESTED. [Magic](DESIGN/MAGIC.md),
[economy](DESIGN/ECONOMY.md), [checks](KNOWN_ISSUES.md).

## 2026-10-11 — Initial partial scroll price pass; weight is 0.2 — HISTORICAL / SUPERSEDED

This records the initial partial pass. Its retained-template price baseline
is superseded by the rank/useful-effect decision above; uniform weight,
native movement economics and preservation/gate rules remain.

The user requests a shared economic rule for the current 216 scroll IDs:
88 canonical owned profiles (including Icarian Flight), 124 approved
base-Morrowind aliases and four retained native movement scrolls. Store all
88 profile base prices explicitly in `balance.channelScrolls.economy.values`,
with common `weight=0.2` and four native values in `economy.nativeValues`.
Every alias uses its canonical target's price via `replacementKey`,
irrespective of its original ID, name or former enchantment. Other profile
prices initially retain their
canonical native-template baseline; this is not a complete rarity rebalance.

Set the three implemented Master creature-summon profiles — Lich, Golden
Saint and Dark Seducer — to 1,000 gold each. Set Mage Armor VII (+140 Armor
Rating for 300 seconds) to 1,000. Native Divine/Almsivi Intervention, Mark
and Recall (`sc_leaguestep`) each have base value 200. Every in-scope BOOK
has weight 0.2, including the four native movement originals.

These are BOOK base values; merchant buy/sell quotes still use existing
trade, disposition, skill/perk and barter modifiers. Do not change those
formulas or the separate public-spell buying rank floors. The new value/
weight rule supersedes the earlier requirement to retain original economics.
Model/icon, original IDs/references, current original-name policy, descriptions,
approved effects/mappings and exact-copy casting remain. The four native
movement overrides change only value/weight and preserve their native
enchantments, names, text and scripts. Immutable 129-record source evidence
remains unchanged; expansion originals are outside this pass.

The main scroll feature gate prevents all LOAD writes. Disabling original
replacements excludes alias writes while canonical and four retained native
economic overrides remain; existing school gates are respected. Starter
216 IDs/648 copies, saved no-refill grants, +50,000 carry and current-save
casting ownership are unchanged. No old-version save migration or external
dependency edit. Five unique changed Lua syntax targets and three focused
actual-LOAD models TESTED with mocked APIs; native inventory values/weight
and merchant quotes UNTESTED. [Magic](DESIGN/MAGIC.md),
[economy](DESIGN/ECONOMY.md), [checks](KNOWN_ISSUES.md).

## 2026-10-11 — Give every implemented/base-Morrowind scroll at test start — DECIDED / IMPLEMENTED

At the user's request, the starter targets three copies of all 88 canonical
scrolls, all 124 approved original-ID aliases and the four preserved native
movement originals: `sc_divineintervention`, `sc_almsiviintervention`,
`sc_mark` and `sc_leaguestep` (Recall). This is 216 unique IDs / 648 copies.
Icarian Flight is already among the canonical 88 and base originals 129;
it receives one three-copy grant, never a duplicate original grant.

Replace the former two-copy/10-ID original kit with all feature-gated alias
`recordDefinitions` plus central `nativeRecordIds`; set
`channelScrolls.originalReplacements.testBootstrap.count=3`. The canonical
starter remains three each. Existing once-per-record saved grants fill only
an ungranted record's inventory deficit; successful grants are never refilled
on retry, current-load or later consumption. No forced top-up of previously
recorded grants and no old-version save migration. +50,000 carry remains.

Effects, names, approved mappings, original records and casting are unchanged.
There are still 88 canonical + 124 alias identities = 212 Requiem-selectable
profiles and 131 public spells; the four extra starter IDs keep native casting.
DECIDED / IMPLEMENTED / 3 changed Lua syntax targets and 2 focused models
TESTED with mocked APIs / native OpenMW startup and UI UNTESTED. [Design](DESIGN/MAGIC.md), [checks](KNOWN_ISSUES.md).

## 2026-10-11 — Ondusi is Apprentice; remove the Adept Knock scroll — DECIDED / IMPLEMENTED

The user changes `sc_ondusisunhinging` to `knockApprentice`: Knock I with
`knockMaxTier=2`, opening Apprentice and weaker locks. Remove `knockAdept`
from the owned catalog, its profile and RU/EN keys; there is no separate
Adept-ceiling scroll. The three remaining sources have ceilings II/IV/V
(`knockMaxTier=2/4/5`). Expert and Master still open all weaker tiers,
including Adept. Ordinary Knock spells and empowerment are unchanged.

This supersedes the earlier four-scroll plan and changes only Ondusi's
original-ID mapping. Ondusi, Galmes and Ekash retain their current naming
policy; the other 123 aliases, original IDs/references/economics and native
ENCH records are preserved. Reuse exact-copy receipts, existing preparation,
virtual skill 25, zero Magicka/no learning/XP/empowerment and current-save
cleanup. No old-version save migration.

Current catalog: 88 canonical profiles + 124 aliases = 212 selectable
identities, including 16 canonical Alteration scrolls; 131 public spells
remain. The current full starter gives 648 copies across 216 IDs as decided
above; +50,000 carry remains. Earlier
creation-stage catalog/grant totals below are historical.
DECIDED / IMPLEMENTED / 12 unique changed Lua syntax targets and 9 focused
models TESTED with mocked APIs / native OpenMW gameplay and menu fit UNTESTED. [Design](DESIGN/MAGIC.md), [checks](KNOWN_ISSUES.md).

## 2026-10-11 — Preserve original scroll names with selected authored exceptions — DECIDED / IMPLEMENTED

The user requests the original names for replaced Morrowind scrolls and
allows a small explicit set of creative corrections when an old name would
misdescribe its approved new behavior. Preserve the incoming original BOOK
record's name by default, including the localization supplied by installed
game data. Do not rename every alias to its canonical target scroll.

114 of 124 alias names remain original; 10 selected exceptions use
`scroll_replacements.nameOverrides` and `originalNameKey` RU/EN authored names.
The exceptions are Galmes' Unsealing, Radrene's Purification, Fphyggi's Spirit Sight,
Magicka Withering, Shackled Mind, Shackled Flesh, Prince Ov's Keen Eye and
Tranasa's Fifth/Sixth/Seventh Barrier. Corrections retain the original
author/image where practical and describe the new effect without promising
removed effects or changing the approved mapping. Owned canonical scroll
names and native Divine/Almsivi Intervention, Mark, Recall and Icarian Flight
keep their existing policy. Private fixed-Armor/lifetime SPELL display names
match their source BOOK; effect labels/descriptions remain target mechanics.

This supersedes the former blanket replacement-name clause below. It changes
presentation only: 124 mappings and the current 212 selectable identities, spell effects,
casting/payment/virtual skill 25, descriptions, economics/IDs/quests/current-save
rules remain; the current full starter has 648 copies as decided above.
No save migration or balance change is introduced by naming.
3 changed Lua syntax targets and 3 focused models are TESTED with mocked
APIs; native names/menu fit remain UNTESTED. [Shared design](DESIGN/MAGIC.md), [checks](KNOWN_ISSUES.md).

## 2026-10-11 — Approved base Morrowind scrolls use Requiem profiles — DECIDED / IMPLEMENTED

The user approves the complete reviewed correspondence for base `Morrowind.esm`:
129 magical BOOK records comprise124 new replacements, four preserved native
movement scrolls and the already replaced Icarian Flight. The checked-in
[mapping fixture](../tools/fixtures/scroll_replacements_approved.csv) is the
exact approved source-to-profile contract, including thematic substitutions
and removal of combined original effects. Tribunal/Bloodmoon and other
expansion records are outside this mapping.

Keep every original BOOK ID and placed/container/merchant/quest reference.
Preserve its original localized BOOK name except selected authored corrections
under the current naming decision above. Override body text with the target
profile's RU/EN description and select its entire Requiem behavior. Preserve the original
model; as of 2026-11-06 inventory icons place the approved colored spell artwork
over the original scroll background. The shared builder precomposes85 textures
for all216 BOOK identities, including four native movement originals. Requiem
inventory windows additionally split these into base plus colored foreground
using the same outside-the-item overlay spacing as potions; native square
widgets retain the composite. Fixed
Mage Armor tiers share the colored rankless shield. This supersedes inventory
icon preservation; see [UI](DESIGN/UI.md#colored-scroll-inventory-icons--2026-11-06).
Base value/weight follow the current economy decision above,
superseding their earlier preservation. Do not edit shared original ENCH records and
do not convert inventory copies to a different record ID. A quest that gives
or removes an original ID continues to address that same ID, including
`sc_summondaedroth_hto`, `sc_messengerscroll` and
`sc_fiercelyroastthyenemy_unique`.

Reuse existing inert CastOnce selectors and exact-copy item receipts,
Normal/Quick or held casting permissions, zero Magicka/learning/XP,
no empowerment, virtual school skill25 and current-save cleanup. The native
BOOK alias authenticates and spends its original inventory identity; its
canonical target supplies potency, delivery, duration, defenses and perks.
Aliases are not additional spells or a second casting/inventory system.
88 canonical profiles plus 124 native alias identities give 212 selectable
Requiem profiles. Preserve native `sc_divineintervention`,
`sc_almsiviintervention`, `sc_mark` and `sc_leaguestep` (Recall).
`sc_icarianflight` remains the existing owned huge-Jump profile under its
original ID and is counted among the 88, not among the 124 aliases.

The replacement stage itself added no balance changes; the current economy
amendment above now controls BOOK value/weight. No old-version save migration;
current-version alias receipts,
remaining effect ownership and spent-copy rules must survive load without
replay/refill. The canonical starter gives 264 copies; the current full original
starter adds 372 alias copies and 12 native movement copies: 648 total across
216 IDs, with Icarian Flight counted once. +50,000 carry remains. Saved
per-record grants prevent retry/reload refill; central
`balance.channelScrolls.originalReplacements.testBootstrap` owns full-original
count/native-record settings and gated alias discovery.
16 changed Lua syntax targets and 25 unique focused models are TESTED with
mocked APIs; native OpenMW replacement behavior and UI/quest workflows are UNTESTED.
[Shared design](DESIGN/MAGIC.md), [pending checks](KNOWN_ISSUES.md).

## 2026-10-11 — Ten Illusion scrolls; excluded eight variants — DECIDED / IMPLEMENTED

User approves one change for Courage Touch, Charm Touch, ranged Calm/Fear/Frenzy,
Sound, Blind, Invisibility Self, ranged Sleep and Silence. Do not add scrolls
for Mass Sleep, Nightmare, Mass Calm/Fear/Frenzy, Blur, Night Eye or Muffle.
No original-world BOOK mapping or replacement is part of this task.

Reuse current Normal/Quick spell preparation and shared exact-copy release
receipts. No learned spell, Magicka, XP or empowerment. School-dependent
Illusion effect/perk terms use the FINAL common virtual skill25 helper;
independent perks/category permissions and resistance/crime rules remain.
The nine controls use existing mental delivery/victim ownership, not native
BOOK payloads. GLOBAL reconstructs numeric potency from approved metadata
and the family-perk boolean snapshot. Scroll origin survives the victim Ward
round-trip and current-save ownership so no timed XP appears later.

Invisibility is a one-shot60s Self effect, not an unpaid maintained toggle.
Reuse maintained concealment/rendering/potion union, own a separate private
inert60s marker, preserve hearing and attack/interaction reveal. Refresh from
a new copy resets60s; normal spell casting can toggle the owned effect off.
No upkeep, marker renewal or XP; other paid buffs exhausting Magicka cannot
end the scroll. Exact remaining time/delta/marker persist without replay.
Current total after the Knock change: 88 scrolls (74 release/14 channel),
131 public spells unchanged; cumulative
starter grants three of each new ID once,30 additional copies, and keeps
+50,000 carry. Existing template books supply appearance; the current economy
decision above controls explicit profile prices and weight. The original
correspondence is implemented as described above; rarity remains unbalanced.
[Illusion](DESIGN/ILLUSION.md), [shared scrolls](DESIGN/MAGIC.md), [checks](KNOWN_ISSUES.md).

## 2026-10-11 — Слепота ученика: фиксированные20%/40% — DECIDED / IMPLEMENTED

Пользователь выбрал Apprentice для `requiem_illusion_blind_target`. Использовать
существующий aimed projectile/mental victim owner для живых допустимых
NPC/Creature. Normal20%, Prepared Empowered40% с Обманом зрения; actual
Illusion/Intelligence/Willpower не усиливают процент или duration. Fixed20s,
TESTcost/Ward35/prepare0.5s/rawXP0.1/s; common school mastery/cost rules остаются.
Один Ward/Mirror/absorption/MR-minus-Weakness исход. MR сокращает процент,
Weakness увеличивает; no level ceiling, cap100. После MR/cap округлить один раз
к целому проценту: native [`ActiveEffects:modify`](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwlua/magicbindings.cpp#L833-L842)
принимает integer. Итоговый zero отклоняется без эффекта/XP/crime.

Inert exact lifetime marker и отдельный собственный additive custom magnitude
не задействуют builtin Blind. На weapon Melee/Ranged contact ослепление
атакующего даёт цельному existing Avoidance composition отдельный source:
один общий roll с Blur/perks и cap75%, без второй hit-check или уменьшения
урона. Магический урон не затрагивать; blinded defender сам не получает бонус.
Sight max distance и close floor distance умножать на `max(0,1-percent/100)`;
общий sight helper и action-time witnesses используют тот же множитель,
включая auto-confirm. При100% зрение не подтверждает даже close/open action.
Hearing, noise, remembered positions, current Combat и invisibility сохранять.

Отдельный blind owner: равный/сильный процент обновляет срок, слабый не заменяет;
XP только по confirmed effect time, без cast/queue/miss/pause/replay. Подтвердить
native source до additive modifier и crime/XP; exact cleanup вычитает только
свою величину, retry ledger сохраняет неудачную очистку и foreign contributions.
Current save/load принимает persisted native magnitude без двойного добавления.
Witnessed Assault только по мирному NPC, ANY Combat exemption сохраняется.
PLAYER casts only; не добавлять NPC Blind casting/PLAYER reception/scroll,
old-save migration/native Reflect/external dependency patch. Six deferred
Illusion spells и masterOPEN не реализуются автоматически.
21 syntax/30 focused models TESTED with mocks. Пользователь подтвердил
«работает»: basic OpenMW gameplay TESTED by user; отдельные native
взаимодействия и current save/load остаются без отдельного подтверждения.
[Иллюзия](DESIGN/ILLUSION.md), [бой](DESIGN/COMBAT.md), [зрение](DESIGN/STEALTH.md).

## 2026-10-11 — Шум замедляет только подготовку, с оригинальным sample — DECIDED

Реализовать следующим одно Apprentice Target `requiem_illusion_sound_target`,
семейство Обман слуха: base+50% к времени подготовки, fixed20s, cost/Ward35,
prepare0.5s/rawXP0.1s. Acoustic открывает силу
`50 × (1 + min(baseIllusion,100)/100)`; Prepared Empowered×2/cost×1.5,
normal+100%/empowered+200% при base100. Без перка skill не усиливает эффект.
Один shared Ward/Mirror/absorption/MR-minus-Weakness исход ослабляет процент,
не duration; Weakness усиливает процент, zero отвергается, level ceiling нет.
Отдельный strongest `sound` slot обновляется равной/большей resolved силой.

Коэффициент фиксировать при старте новой Quick/Prepared/channel preparation;
начатую подготовку, READY, release/recovery и active channel не пересчитывать.
Scrolls/enchantments освобождены. Managed PLAYER/NPC controllers читают максимум
owned Sound penalty и foreign native Sound; не складывать их. Свой marker
inert и не заполняет builtin Sound: нового native failure RNG не добавлять.
Сам Шум кастует только PLAYER по живой допустимой NPC/Creature цели через общий
mental executor; NPC Sound casting и Player reception не добавлять. Общие managed
PLAYER/NPC controllers поддерживают preparation timing только profiled casts;
native legacy/unprofiled и third-party executors не получают новый modifier.

Использовать исходный sample SOUND `magic sound`, скопировав его в собственный
alias `requiem_illusion_sound_loop`; confirmed victim owner играет3D loop
volume0.6/pitch1 и останавливает только alias. Foreign `magic sound` не трогать.
Audio API failure прекращает свой source с диагностикой и exactalias cleanup;
начальная ошибка не выдаёт crime/XP за неподтверждённый эффект.
XP за active source time;
current source/remaining/elapsed сохранять без add/payment/XP/crime replay,
audio restart только после подтверждения lifetime.
Peaceful NPC witnessed Assault как Fear, любая цель в Combat освобождена.
Current save обязателен; old-save migration/native Reflect/external patch нет.

IMPLEMENTED / 21 unique Lua syntax targets and 25 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.
130 public (101release/29channel),20of27 Illusion/9of14 perks; starter/+50,000
carry сохранены. Свиток Шума не добавлять. Слепота DECIDED/NOT IMPLEMENTED,
rankOPEN/Visual family proposal; прежние шесть отложенных/masterOPEN остаются.
Это уточняет прежний план +50/+100% Шума и его открытые rank/audio scope.
[Иллюзия](DESIGN/ILLUSION.md), [проверки](KNOWN_ISSUES.md).

## 2026-10-11 — Expert Безмолвие; Шум с оригинальным audio и Слепота позже — DECIDED

Пользователь принимает Sound/Silence/Blind и повышает Silence до Expert;
реализовать сейчас только `requiem_illusion_silence_target` / Безмолвие.
Живая NPC/Creature цель, общий aimed projectile/mental victim owner и отдельный
silence slot без level ceiling. Base duration5s, cost/Ward75, prepare0.5s,
raw effect-time XP0.1s. Обман слуха даёт duration
`5 × (1 + min(baseIllusion,100)/100)`, Prepared Empowered×2/cost×1.5, cap20s;
без семейного перка фактический навык не усиливает эффект. Один shared Ward/
absorption/MR-minus-Weakness исход: MR сокращает duration, Weakness увеличивает,
итог cap20s. No repeated rolls/второй Willpower. Strongest priority сравнивает
frozen resolved duration:
равное/сильное обновляет срок, слабое не заменяет источник.

Native private Silence payload20s принадлежит exact activeSpellId и снимается
по разрешённому оставшемуся времени; foreign Silence сохраняется. Все собственные
PLAYER/NPC ordinary-cast gates читают native aggregate Silence. Новые spells,
preparation и active channel блокируются; scrolls/enchantments доступны,
ранее наложенные timed buffs и toggle-maintained Illusion продолжаются.
Shared Fear witnessed-Assault policy применяется только к подтверждённому
эффекту по мирному NPC, с прежним Combat exemption. Effect-time XP, remaining
source/current save, exact cleanup и crime ledger сохраняются без add/payment/
XP/crime replay. Нет old-save migration/native Reflect/third-party patch.

Sound **DECIDED / NOT IMPLEMENTED**: casttime+50%/+100% на20s, с оригинальным
sample Morrowind на всё время эффекта; native loop player-only, volume/player/NPC
audio scope и implementation остаются OPEN. Blind **DECIDED / NOT IMPLEMENTED**:
20%/40% weapon Avoidance и уменьшение visual detection distance. Ранги обоих
OPEN, предлагаемые семейства Sound/Hearing и Blind/Visual. Не добавлять
их runtime/records/starter автоматически в этот шаг.
Silence IMPLEMENTED / 21 unique Lua syntax targets and 25 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.
Public129/Illusion19of27/perks9of14/+50,000 retained. Нет Silence scroll или
нового NPC casting/PLAYER mental reception/NPC-owned Ward/Mirror. Шесть прежних
отложенных эффектов остаются; мастерские кандидаты OPEN.
[Иллюзия](DESIGN/ILLUSION.md), [проверки](KNOWN_ISSUES.md).

## 2026-10-11 — Очарование повышает отношение живого NPC вне боя — DECIDED

Пользователь одобряет одно новое Apprentice Touch `requiem_illusion_charm_touch`:
бонус отношения20 на60s, baseCost30/preparation0.5s/Ward30/rawXP0.1s. Только живой
NPC вне Combat, с общими Touch/mental delivery и victim owner. Emotions perk
разрешает силу `20 × (1 + min(baseIllusion,100)/100)` и Prepared Empowered×2,
empowered cost×1.5; duration60s фиксирована, без перка skill не усиливает эффект.
Одна Ward/absorption/MR-minus-Weakness проверка уменьшает бонус, затем бонус
округляется один раз до native integer Charm перед zero/strongest-source
проверкой; нулевой результат отвергается. Уровень цели
не ограничен, Willpower не считается повторно. NPC Ward/Mirror owner и каст NPC
не добавляются; native Reflect запрещён.

Собственный strongest charm slot независим от контроля/Courage/Nightmare.
Равное/сильное наложение обновляет lifetime, слабое не вытесняет. Combat и принятое
враждебное попадание прекращают Charm. Private inert native marker сохраняет
remaining lifetime; отдельный аддитивный вклад в Charm aggregate улучшает цены,
обычные reply thresholds и социальные проверки через текущее отношение с cap100.
Не менять base disposition: квесты, подарки, оскорбления, преступления и чужой
Charm сохраняются после окончания. Методы, перки Красноречия, ранговые/фракционные/
квестовые требования не обходятся. Сам Charm непреступен, как Calm; память о
преступлениях и свидетельство не отключаются. Существующее правило раскрытия
поддерживаемой невидимости при mental release сохраняется, как у Calm.

XP только во время подтверждённого эффекта, без cast/resist/pause/load XP.
Current save/load сохраняет источник, delta и elapsed XP без marker/delta/time/
payment/XP replay; no old-save migration. Balances остаются TEST. IMPLEMENTED;
11 unique Lua syntax targets and 18 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.
Starter128/Illusion18of24/perks9of14/+50,000 carry retained. Шесть отложенных
эффектов, мастерские кандидаты OPEN и будущие свитки не реализуются автоматически.
[Иллюзия](DESIGN/ILLUSION.md), [проверки](KNOWN_ISSUES.md).

## 2026-10-11 — Ordinary potion Invisibility uses Requiem concealment — DECIDED

User explicitly authorizes making potion Invisibility follow the spell's hearing
rules. Replace the ordinary canonical potion payload with an inert localized
marker, keep five durations10/15/20/30/45s and existing priority/mixture/alias rules,
and extend the current maintained concealment owner rather than add another AI.
The shared profile blocks sight, permits hearing/search/hostile Combat and breaks
on attack/hostile release/interaction under existing input guards. Potions cost no
Magicka/upkeep and give no Illusion XP or perk scaling. Spell+potion union owns one
capped74 cosmetic delta, preserving foreign effects and current-save native lifetime.
Only PLAYER potion intake is supported; no NPC drinking or old-save migration.
Unique/foreign native invisibility retains its known engine limitation.
The Illusion scope remains17 spells/9 perks, deferred master concepts OPEN;
+50,000 carry stays until mod testing is complete.
[Alchemy](DESIGN/ALCHEMY.md), [Stealth](DESIGN/STEALTH.md), [checks](KNOWN_ISSUES.md).

## 2026-10-11 — Завершить текущий этап Иллюзии; мастерские заклинания пересмотреть — DECIDED

Пользователь завершает Иллюзию на текущем этапе и хочет дополнительно
обдумать мастерские заклинания. Текущий результат: 17 реализованных
заклинаний и 9 перков; другие эффекты и оставшиеся перки не реализовывать
автоматически. Фантомная боль, Вуаль тишины и Массовое воодушевление отложены.
Предложения Покров теней, Массовый кошмар и Фантомный убийца сохраняются
как кандидаты с концепцией OPEN, требующей нового обсуждения до реализации.
Это уточняет прежний согласованный каталог; мастерский состав не окончателен.

Изменение только документационное. Прежние TEST/UNTESTED и ожидающие
проверки в OpenMW сохраняются.
+50,000 тестовой переносимости остаются до завершения тестирования всего мода.
[Иллюзия](DESIGN/ILLUSION.md), [проверки](KNOWN_ISSUES.md).

## 2026-10-11 — Only Mass Sleep and Nightmare now; six remaining Illusion spells deferred — DECIDED

The user selects `requiem_illusion_sleep_mass` (Expert, Mind) and
`requiem_illusion_nightmare` (Expert, Pain). Defer Phantom Pain, Veil of Silence,
Mass Courage, Shroud of Shadows, Mass Nightmare and Phantom Killer until a new
request. Retain their agreed catalog as planned; do not register or grant them.

Mass Sleep reuses projectile impact-area20ft, one launch payment/result,
independent per-victim Ward/absorption/MR/level/control/KO/crime/XP and all four
fresh-Sleep outside-Combat guards. TEST power30/30s/cost100/Ward100/.5s/speed1.5/
XP0.1s per victim; Mind normal60/Empowered120 at base100, cost×1.5, fixed radius
and duration. Native source/KO/foreign-resource behavior stays shared.

Nightmare uses the same aimed release/defense/source transport and actor owner,
with a separate slot bound to an exact confirmed current Sleep/KO source.
Actual Health damage preserves Sleep; any wake, Sleep refresh/replacement,
expiry or Dispel ends Nightmare before another tick. Exhaustion KO alone is
ineligible. TEST5 Health/s for15s/cost75/Ward75/.5s/speed1.5/XP0.1s. Pain perk50
requires Mind and grants +100% at base100, then Prepared Empowered×2/cost×1.5;
Emotion/Mind prerequisite bonuses do not stack. MR/weakness scale DPS once,
zero is resisted; no Nightmare level ceiling or repeated defense rolls.
Shared resolved Combat delivery avoids nonlethal aggression contact, retains
native lethal caster attribution, and authenticates the narrow owned attack
exception rather than trusting a Nightmare ID/flag. Ordinary hostile hits wake.
One positive confirmed source can report witnessed Assault using existing
eligibility/evidence; no per-tick crime replay. Current saves retain source,
Sleep binding, effect time and exact cleanup without replay; paid transient
projectiles cancel on load. No old-save migration or native Reflect.

Add Expert75→Adept mastery and Pain50→Mind with graph edges; matching Expert
cost×0.45. Starter127/Illusion17of23/perks9of14/+50,000 retained.
IMPLEMENTED / 17 unique changed Lua syntax targets and 23 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.
[Illusion](DESIGN/ILLUSION.md), [checks](KNOWN_ISSUES.md).

## 2026-10-11 — Mass Frenzy uses the shared impact-area and Mind-owned Frenzy rules — DECIDED

Continue the agreed Illusion catalog after Mass Fear with Adept
`requiem_illusion_frenzy_mass` / Массовая ярость. Data-only shared projectile-
impact area: fixed20ft, ground/static/actor surface, solid World/Door/HeightMap
visibility, same space and caster/Player/dead/ineligible exclusions. Eligible
neutral/allied living actors remain. No second transport, native area payload,
defense, payment, control/XP/crime owner or AI implementation.
TEST power30/30s/cost75/Ward75/prepare0.5s/speed1.5/rawXP0.1s per confirmed victim.
Mind Manipulation alone scales base Illusion to normal60/Prepared Empowered120 at
100 with cost×1.5; Emotion is its prerequisite without a second strength bonus.
Radius and duration stay fixed; existing matching Adept/common costs apply once.
Each actual area recipient gets a unique saved mental source and nil payment token.
The existing typed Ward handshake forwards NPC/Creature recipients because its
Ward/Mirror owner is PLAYER-only; no NPC Ward or Player reception is introduced.
Frenzy uses private typed native Fight1000, separate from its level ceiling. Damage
persists; Courage neither blocks nor cures Frenzy and keeps its independent slot.
After exact native confirmation, retain prior Combat or make one nearest eligible
visible actor scan in existing1000 units, including caster/player/followers/other
recipients. Start native Combat with cancelOther=false and preserve routines.
Persist frenzyCombatInitialized even when no candidate is found; no repeated scans,
continuous nearest-target guarantee or arbitrary Combat deletion on expiry/load.
Each first recipient hit freezes legal origin before Ward/Fight/Combat changes;
active hostile-control refresh preserves that origin. Existing independent visible
NPC testimony and successful native confirmation permit at most one Assault per
eligible peaceful source. Other affected actors follow current testimony rules;
Combat/Pursue/Creature/victim-alone/follower/reflected/failed exceptions remain.
One launch/final delivery reply; misses/empty/resisted/query failure/load stay spent,
preflight refund remains. Active source/lifetime/XP/crime/Combat-seed current saves
do not reapply or replay. No cast/pause/load XP. Starter125/Illusion15/23/perks7/14/
+50,000 retained; no new perk, external edit, old-save migration or scroll.
IMPLEMENTED / 8 changed Lua syntax targets and 12 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.
[Illusion](DESIGN/ILLUSION.md), [checks](KNOWN_ISSUES.md).

## 2026-10-11 — Mass Fear reuses impact-area delivery and witnessed Fear ownership — DECIDED

Continue the agreed Illusion catalog after Mass Calm with Adept
`requiem_illusion_fear_mass` / Массовый страх. Reuse its projectile-impact area,
solid local geometry and single collision/query/payment/result ownership, with
existing Fear's independent per-victim defenses, private typed Demoralize source,
Courage rejection and strongest Calm/Fear/Frenzy/Sleep slot. Ground/static/actor
impacts seed fixed20ft; walls/other spaces/caster/Player/dead/ineligible recipients
are excluded, eligible neutral/allied living actors remain.
TEST power30/30s/cost75/Ward75/prepare0.5s/speed1.5/rawXP0.1s per confirmed victim.
Emotion/base-skill alone scales normal60/Prepared Empowered120 at base100,
empowered cost×1.5; radius and duration remain fixed, existing Adept/common costs
apply once. Native Flee magnitude1000 is separate from the level ceiling. Damage
does not end Fear; no forced Lua movement or new AI package ownership.
Each actual impact recipient gets a unique saved source ID and no cast-payment
token. Existing successful-source witness crime begins before victim delivery;
victim-local innocence freezes before Ward/Combat changes and persists across
active hostile-control refresh. Each eligible peaceful NPC needs its own independent
witness and positive native confirmation for at most one native Assault per source.
Other affected NPCs follow the same existing testimony eligibility; victim alone,
followers, Combat/Pursue, failed/resisted/reflected effects and Creature victims do
not generate Assault. Preserve bounded original-actor observation window/Follow
snapshot and engine-owned consequences; no new aggregate bounty or direct write.
Confirmed source-time XP is per victim; no cast/pause/load XP. Active sources,
remaining time, XP/crime and Combat-seed flags retain current-save behavior.
In-flight/query ownership clears on current load; paid launches stay spent.
Starter124/Illusion14/23/perks7/14/+50,000 carry retained; no new family/perk,
old-save migration, external dependency edit or mass Frenzy/Sleep/scroll addition.
IMPLEMENTED / 8 changed Lua syntax targets and 12 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.
[Illusion](DESIGN/ILLUSION.md), [checks](KNOWN_ISSUES.md).

## 2026-10-11 — Mass Calm uses an impact-centered projectile — DECIDED

The user explicitly selects a projectile affecting the area around its impact.
Implement Adept `requiem_illusion_calm_mass` / Массовое успокоение through the
same release/payment/reticle projectile, transient collision owner and mental-
control victim pipeline. Ground/static/dead-actor impacts may seed the area.
Use the existing local area actor geometry/solid-ray policy via a shared helper;
no second native/SFP area payload or mental transport. The original authoritative
impact and frozen power/profile own a short LOCAL query; GLOBAL consumes it once,
validates caster/space/radius/eligible unique recipients, then allocates existing
source IDs per victim. No cast/payment token is sent to victims; one final delivery
result closes the existing caster request. A launch spends once even with empty,
blocked/resisted recipients or later timeout/load; preflight refunds remain.
Calm includes eligible neutral/allied living actors, excluding the caster/Player,
other spaces, ineligible categories and recipients shielded by solid geometry.
Each target owns one Ward/Mirror/absorption/Magic Resistance/level decision, strongest
control replacement and source-confirmed XP/damage/expiry/Dispel/save lifecycle.
Calm remains outside witnessed Assault, while its mental-control release still
reveals maintained Invisibility under the existing classifier. These are distinct
rules; early canceled preparation does not reveal or spend.
TEST power30/30s/radius20ft/cost75/Ward75/prepare0.5s/XP0.1s per victim. Emotion only
scales to normal60/empowered120 at base100, with empowered cost×1.5 and fixedradius.
Adept mastery and Intelligence/armor use existing shared costs. No new family/perk.
In-flight/query ownership clears on current load; spent casts do not replay/refund.
Active victim sources/lifetime/XP preserve existing current-save behavior without
reapplication. No old-save migration/external edit. Starter123/Illusion13/23/
perks7/14/+50,000 retained. Future Mass Fear/Frenzy/Sleep can use the shared area
profile, but are not added in this slice.
IMPLEMENTED / 14 changed Lua syntax targets and 14 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.
[Illusion](DESIGN/ILLUSION.md), [checks](KNOWN_ISSUES.md).

## 2026-10-11 — Adept Sleep extends the existing projectile mental-control route — DECIDED

The user asks to continue the agreed Illusion catalog after Invisibility. Implement
`requiem_illusion_sleep_target` / Сон as Adept single-target ranged Sleep. Preserve
Touch Sleep and the same only-outside-Combat restriction, actual native knockout,
living eligibility, strongest-source slot and wake-on-accepted-hostile-contact.
Use the existing inert projectile and one initial victim Ward/Mirror/absorption/
Magic Resistance/level check. Combat is rechecked at impact, returned Ward result
and delayed add, plus first queued-marker confirmation before a fresh knockout.
This final queue guard also applies to Touch Sleep; already accepted/restored or
transferred leases keep their lifecycle. Initial APPLIED accounting is not repeated
by a later queue rejection. Native hit/assault/paralysis effects are not manufactured.
Projectile launch commits once; misses and late rejection stay spent. Preflight
failure/canceled preparation keep the existing refund policy. Witnessed Assault
and XP accrue only through existing confirmed-source ownership. Hostile release
breaks maintained Invisibility through the common noise hook, even if silenced.
Mind Distortion alone opens base-skill scaling and Prepared Empowered; Emotion
never stacks a second bonus. TEST power30/30s/cost50/Ward50/prepare0.5s/XP0.1s,
normal60/empowered120 at base100 with Mind, empowered cost×1.5. Adept rank mastery
uses existing×0.45; Intelligence/armor remain in the shared cost pipeline.
Current-save source/lifetime/XP/crime/knockout debt persist without reinjection or
replay; no old-save migration. Starter122/Illusion12/23/perks7/14/+50,000 retained.
No mass/scroll/Nightmare exception or NPC-caster/Player-reception addition.
IMPLEMENTED / 9 changed Lua syntax targets and 10 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.
[Illusion](DESIGN/ILLUSION.md), [checks](KNOWN_ISSUES.md).

## 2026-10-11 — Adept Invisibility is maintained through the shared Illusion owner — DECIDED

The user approves the next catalog spell: hands-free toggle, full visual
concealment, audible detection/search and attack/interaction break. Implement new
`requiem_illusion_invisibility`; retain the old explicitly named test utility and
all implemented starter spells. No separate effect/state/delivery/stealth system.
Use the existing inert dispellable marker, maintained delta/pay/XP/save lifecycle,
release caster and common costs. Fixed concealment has no useful greater-strength
empowered variant in this slice; Vision still reduces upkeep at base skill via
the existing up-to25% rule. Temporary skill modifiers do not scale it.

The shared Requiem stealth profile supplies absolute visual concealment. Native
Chameleon is rendering only: the owner dynamically caps its own additive share
at configured74 and aggregate74, deriving foreign share from aggregate minus its
tracked actual delta. Zero own delta is valid; external bonuses remain untouched.
Foreign native Invisibility or >=75 Chameleon retain the existing engine-hidden
and hearing-combat limitation; never disable their source as a workaround.

Weapon/unarmed/ranged attack attempts reveal even on a miss. Hostile casts reveal
at the existing committed release, before dispatch, including scroll delivery;
early canceled preparation of profiled spells does not. Nonprofiled native harmful
spells use the existing Use input attempt and reveal even on a later failed cast.
Friendly buffs/cures and the own toggle are
not attack releases. Interaction input reveals before activation dispatch, even
if that attempted action fails. Paused/UI actions must not break concealment.
Source cleanup/disabled/death/inactive/empty Magicka stop own state; current saves
restore exact tracked ownership without a second add/payment/XP award.

Adept mastery is the next planned central mastery: base Illusion50, requires
Apprentice, matching-rank×0.45, ordinary funding/respec and visible graph edge.
No existing branch prerequisites or nodes move. TEST/NOT FINAL activation0,
preparation0.35s, upkeep3/s, XP0.1/s. Starter121, Illusion11/23 and7/14 perks;
+50,000 carry remains. No old-save migration or external edit.
IMPLEMENTED / 15 changed Lua syntax targets and 12 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.
[Illusion](DESIGN/ILLUSION.md), [stealth](DESIGN/STEALTH.md), [checks](KNOWN_ISSUES.md).

## 2026-10-11 — Sleep uses the real engine knockout — DECIDED

The user reports that visual slowdown does not help and authorizes true native
knockout. Replace private Paralyze/frozen-animation sampling with an inert owned
native duration marker and `sleep:<sourceId>` in the same actor-local underflow
ledger used by combat knockdowns. The public negative-Fatigue setter causes the
native controller to select knockout; it owns fall/root motion/lying/getup and
all ordinary KO consequences. No fake hit, private animation replay, controls,
AI reset, queue clear, external edit or global blending-setting change.

Combat exports the single owner through `I.Combat.requiemNativeKnockout` so
separate script sandboxes cannot create independent debts. The shared ledger
tracks one additive offset and independent source leases.
Only the last release returns the borrow once; an already genuine negative
resource remains exhausted. Regeneration/refunds use raw+offset and current caps;
knockout input/root motion cannot floor or spend the underflow. Native/external
capped resource effects keep native knockout semantics; giant instant refills may
interrupt raw KO for one native frame before Lua's hold. Those limitations are
recorded rather than hidden by replaying damage or restoring an old snapshot.

Marker/time/XP/crime plus ledger ownership persist in current saves without
reinjection or source/reward replay. Ordinary native animation phase is not
serialized: load may replay fall/recovery. No old-save migration. Stock speed1
replaces the previous0.65/0.75 visual timings and movement hold. Central
`illusion.sleepKnockout.enabled=true`; shared existing combat reserve min25/mult1
remains. Spell power20/30s/cost35/XP0.1s, Mind/defenses/outsideCombat and
starter120/+50,000 carry remain. IMPLEMENTED / 15 changed Lua syntax targets and 16 unique focused models TESTED with mocked engine APIs /
native gameplay UNTESTED.
[Illusion](DESIGN/ILLUSION.md), [combat](DESIGN/COMBAT.md), [checks](KNOWN_ISSUES.md).

## 2026-10-11 — Softer Sleep fall and complete getup — SUPERSEDED

The user observed working native fall/getup but found them too abrupt. Separate
central `illusion.sleepPose.fallSpeed=0.65` and `getupSpeed=0.75` replace the scalar
speed. Stock humanoid keys therefore give approximately1.54s fall and2.13s getup;
other models retain their own native key timing. Sleep stays30s, with immediate
hostile-hit wake and no effect XP after waking.

During an owned getup, `holdMovementDuringGetup=true` writes only public controls
movement/sideMovement/yawChange0 and jumpfalse. Native AI remains enabled with its
packages; stop writing when the phase finishes or yields, without restoring an old
intent snapshot. This deliberately replaces the previous instant release on any
movement so the actor can finish standing before walking. It adds a bounded
locomotion wait after wake, without extending Paralyze or Sleep. Normal ground
settling is allowed; external displacement beyond horizontal2 or vertical8 world
units releases the pose. Death/inactivity/disable/native knockout/foreign takeover
retain immediate cleanup. Current phase/time saves remain; no migration.
The public controls path is [applied after native AI](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/actors.cpp#L1467-L1492).
Native AI jump and custom controls arbitration require gameplay checks. Explicit
speed0 seeking also lacks stock knockout's physical XY root motion; no synthetic
movement or external changes are added in this tuning. Starter120/+50,000 unchanged.
IMPLEMENTED / 4 changed Lua syntax targets and 3 unique focused models TESTED with mocked engine APIs / revised native feel UNTESTED.
[Illusion](DESIGN/ILLUSION.md), [checks](KNOWN_ISSUES.md).

## 2026-10-11 — Sleeping targets fall and lie in the native knockout pose — SUPERSEDED

The user requests visible knockout-style falling for Sleep. Add a Requiem-owned
visual helper to the existing confirmed Sleep owner, using public AnimationController
blended animation and the model's `knockout` text keys. Private Paralyze still owns
immobilization; neither Fatigue, AI, damage nor Sleep balance changes. Paralyze freezes
normal animation time, so fall/getup use explicit frozen pose samples. Never use or
clear the shared scripted animation queue. Preserve foreign animation and native
knockout/death; unavailable model keys/API retain the existing immobilization with
one diagnostic for that Sleep, rather than an unrelated animation fallback.

Fall ends in a held lying pose; confirmed Sleep refresh transfers visual ownership
without falling again. Normal wake/expiry/Dispel after lying starts visual getup.
The later tuning above holds locomotion briefly through getup, with significant
external movement releasing the pose. Waking during a partial fall releases that
pose directly. Death/inactivity/disable and
foreign takeover release only a still-owned pose, without getup. Current saves
restore phase/progress without reapplying native Sleep, replaying XP/crime or
restarting a fall; visual recovery can persist after the effect has ended.
Central `illusion.sleepPose`: enabled, group `knockout`, fallSpeed0.65/getupSpeed0.75,
ownershipTimeTolerance0.001, sampleKeyOffsetSeconds0.002 to avoid stock boundary
sound keys. Native keys define fall/getup duration. No migration,
external changes or new spell/perk; starter120 and +50,000 carry remain.
IMPLEMENTED / 5 changed Lua syntax targets and 7 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.
[Illusion](DESIGN/ILLUSION.md), [checks](KNOWN_ISSUES.md).

## 2026-10-11 — Sleep Touch is restricted to targets outside combat — DECIDED

The user adds the balance restriction that Sleep can affect only a target outside
combat. Implement apprentice `requiem_illusion_sleep_touch` through existing Touch320,
Mind empowerment, mental defense/strongest owner, witness crime and effect-time XP.
TEST power20/30s/cost35/Ward35/prepare0.5s/native Paralyze100/XP0.1s; Mind base100
normal40/empowered80, cost×1.5, no Emotion stacking. Victim checks its Combat at
incoming attempt, Ward return and delayed add; existing Combat rejects/spends once,
unavailable query fails closed. Successful hostile contact wakes even at zero damage;
miss/cancellation/absorption/Ward block does not. No future Nightmare exemption yet.

Only private Sleep native caster is the victim: stock Harmful Paralyze would otherwise
create another attributed hit/assault. Original caster remains XP/crime owner; exact
backend source identity persists/removes without touching foreign Paralyze. One owned
mental defense, with no poison or paralysis resistance roll. Native immobilization
now has the separate owned knockout pose described above; no fake damage, stat
snapshot or animation-queue takeover.
Courage is independent, strongest Calm/Fear/Frenzy/Sleep slot shared. Current saves
preserve lifetime/source/XP/crime without reapplication; no migration. Starter120
(91release/29channel), Illusion10/23, perks6/14, +50,000 carry remains.
IMPLEMENTED / 12 changed Lua syntax targets and 14 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.
[Illusion](DESIGN/ILLUSION.md), [checks](KNOWN_ISSUES.md).

## 2026-10-11 — Apprentice Frenzy and separate Mind family — DECIDED

Add `requiem_illusion_frenzy_target` / Ярость through shared mental projectile,
defenses, exact native source, timed owner/XP and witnessed Assault. TEST power20,
30s, cost35/Ward35/preparation0.5s/speed×1.5/native Frenzy Fight1000/XP0.1 per second;
damage persists. Mind Manipulation (base50, parent Emotion, visible graph) alone
scales base Illusion power to40 at100 and unlocks empowered80/cost×1.5; no Emotion
stack. Courage does not affect Frenzy. Strongest Calm/Fear/Frenzy slot is shared.

Native high Fight does not itself acquire arbitrary neutral NPCs. After exact
source confirms, preserve existing Combat; otherwise select nearest eligible
nearby visible actor once in TEST radius1000 and start native Combat without
canceling routines. Player/caster/followers can be selected. Ray heights120/70/75;
exclude dead/invalid/unprocessed/different-space/hidden/blocked candidates.
Persist initialization even if no candidate; no repeated scans or load replay.
A pre-confirmation save preserves false and still gets its first attempt on
confirmation; completed true never repeats. No old-state fallback is added.
Native target choice/pathing/additional hostility remains; Combat may outlast magic
and lacks package ownership IDs, so never remove arbitrary Combat on expiry.

Freeze innocence before Fight/Combat and share original active hostile-control
origin across Fear/Frenzy refresh. Existing witness/Combat exceptions remain.
Current active source/XP state and in-flight spent-cost rules persist; no migration,
NPC caster, Player reception, scroll/mass version. Starter119/+50,000 carry.
IMPLEMENTED / 16 changed Lua syntax targets and 18 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.
[Illusion](DESIGN/ILLUSION.md), [checks](KNOWN_ISSUES.md).

## 2026-10-11 — Apprentice ranged Fear reuses ranged Calm transport and Fear owner — DECIDED

`requiem_illusion_fear_target` / Страх is the eighth implemented Illusion spell.
Data-only apprentice profile: same inert projectile/reticle aim/accepted-launch
payment as ranged Calm, same typed mental defenses/Flee/Combat/source ownership
and damage persistence as Fear Touch. TEST power20/30s/cost35/Ward35/prepare0.5s,
speed×1.5/native Demoralize1000/raw effect XP0.1/s. Emotion base100 gives40 normal
or80 empowered; empowerment cost×1.5. No second defense, runtime or cast XP.

Crime is evaluated on the actual recipient at impact, preserving existing witness
and legality gates, including any existing Combat/Pursue and victim-alone exemption.
Only a confirmed successful eligible native Fear source can confirm one Assault.
No release/miss crime; current active-save/XP/source and launch payment rules remain.
Starter118/+50,000 carry; no migration, NPC caster, Player reception, scroll or mass
version. IMPLEMENTED / 9 changed Lua syntax targets and 14 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.
[Illusion](DESIGN/ILLUSION.md), [checks](KNOWN_ISSUES.md).

## 2026-10-11 — Apprentice ranged Calm through shared projectile and control owner — DECIDED

Continue agreed Illusion catalog with `requiem_illusion_calm_target` / Успокоение.
Reuses existing SFP inert flight/collision and GLOBAL mental/Ward/victim/XP route,
with delivery-aware Touch reach and actual collision recipient. Reticle bolt aim
in first person, actor-centred third person, no homing. TEST fixed30s/base power20,
cost35/Ward35/preparation0.5s, Emotion base-skill power up to×2 at100 and Prepared
Empowered×2/cost×1.5, native Calm100/raw effect XP0.1/s, carrier speed×1.5/shared8s
flight. No new owner/AI rule, Calm crime, native defense/Reflect or cast XP.

Touch Calm/ranged Calm/Fear share strongest control slot and cumulative XP;
private sources remain distinct, damage breaks Calm, Courage coexists. New
profile alone defers cost until accepted launch ACK, commits once, retains final
feedback through derived9.5s timeout; hit/miss/load/reset never refund a launched
projectile. Aim/dependency/launch failure before acceptance refunds. Other
projectile/Touch cost policies remain unchanged. Registered inert mental carriers
skip ordinary SFP Ward/veto, allowing only the real typed mental hit to defend.

Current saves preserve active source/XP without replay/extension; in-flight
ownership is transient on load with spent cost and inert visual carrier. No
old-save migration, scroll, mass effect, Player mental reception or NPC caster.
Starter117/+50,000 carry. IMPLEMENTED / 15 changed Lua syntax targets and 19 unique focused models TESTED with mocked engine APIs / native
flight/AI/menu/save gameplay UNTESTED. [Illusion](DESIGN/ILLUSION.md),
[casting](DESIGN/MAGIC.md), [checks](KNOWN_ISSUES.md).

## 2026-10-10 — Apprentice Blur through shared physical Avoidance — DECIDED

Next agreed catalog spell is `requiem_illusion_blur` / Размытие. Reuse maintained
Self release/toggle/upkeep/owned integer delta/current-save/paid-effect XP.
TEST fixed20% normal and40% Vision Empowered; no skill magnitude scaling.
Vision base-skill discount up to25% at100 remains the family scaling; hearing and
emotion do not unlock/discount it. Activation0, preparation0.35s, upkeep2/s ×1.5
empowered, raw XP0.1/s. Apprentice common costs apply once.

Data-only `requiem_blur` enters existing `physical_avoidance` max-only group
`illusion-blur`; one shared roll combines with Evasion multiplicatively and caps
at75%. All armor states, Player/NPC/Creature, Melee/unarmed/Ranged contacts;
Magic and Icy Shard excluded. Active Dodge remains deterministic. No native
Sanctuary/Reflect or new concealment. To make canceled hits skip Requiem poison,
move the existing poison observer behind the combat Avoidance callback via local
`RequiemWeaponPoisonHit.observeHit`; no independent earlier hit registration.
Avoided melee keeps charges; ranged release spending remains even on misses.
Native on-strike enchantment/disease may already occur before Lua and remains a
known inherited limit, without rollback/external changes.

Starter116 and +50,000 carry; current saves preserve deltas without replay,
no old-save migration or scroll/NPC selection. IMPLEMENTED / 14 changed Lua syntax targets and16 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED. [Illusion](DESIGN/ILLUSION.md),
[combat](DESIGN/COMBAT.md), [poison](DESIGN/ALCHEMY.md), [checks](KNOWN_ISSUES.md).

## 2026-10-10 — Next novice Illusion: Courage Touch — DECIDED

Continue the agreed catalog with `requiem_illusion_courage_touch` / Воодушевление.
A beneficial Touch320 buff on a chosen living NPC/Creature cures exact owned Fear
only after native Rally confirmation and rejects new Requiem Fear while active.
It coexists with Calm in a separate beneficial slot in the existing control owner.
No faction/follower restriction or allegiance change is implied; choosing a target
can benefit an enemy as well. Non-self/non-Player living eligibility remains.
No hostile Ward/Mirror/MR/Absorption/level check, crime, damage break, observer
suppression, NPC-cast cancellation or new Combat. Keep native combat/routines;
Rally reduces native Flee, but unreachable/impossible-attack forced flee remains.
Foreign Fear sources are not removed and full immunity to them is not promised.

Family scaling is duration-only for Courage. Without Emotional Manipulation it
lasts30s regardless of skill. With that perk: `30 * (1 + clamp(baseIllusion,0,100)/100)`;
Prepared Empowered doubles this to a120s maximum. Skill modifiers do not scale it,
and Hearing/Vision perks do not unlock it. TEST cost20, preparation0.35s,
empowered cost×1.5, raw active-effect XP0.1/s and technical native Rally2000.
Private payload lasts120s; the exact source owner ends at its frozen granted time.
Reuse common aimed Normal/Quick/Empowered, Touch, payments and cumulative XP,
now deduplicated per target/control-vs-courage slot. Current saves preserve both
sources without replay; no old-save migration. Starter catalog becomes115 spells;
+50,000 carry retained. IMPLEMENTED / 12 changed Lua syntax targets and 17 focused models TESTED with mocked engine APIs /
native gameplay UNTESTED. [Illusion](DESIGN/ILLUSION.md), [checks](KNOWN_ISSUES.md).

## 2026-10-10 — Bounded observations of open Fear Assault — DECIDED

The user wants the town's ordinary assault reporting and guard response for an
open Fear cast. Replace the single witness query with a TEST 1.0-second window
over the same actors captured before delivery. Capture their initial Follow
snapshot immediately; take initial visual evidence and recheck unresolved
negative observations on the existing shared 0.20-second stealth poll. A positive
observation is retained. Confirmed successful Fear and a resolved independent
witness graph permit one early native Assault; otherwise wait until the window
ends. Do not admit newcomers or actors outside the initial alarm-radius set.

For a non-sneaking caster, fresh shared open-action visibility may qualify even
behind the witness: require world LoS, positive visual rate/lighting, no
Invisibility, the received profile and exact nearby player, but not the ordinary
forward cone. `openActionVisualRate` is read-only crime evidence; regular observer
perception, awareness, controls and AI retain their current FOV rules. Sneaking
retains current FOV and shared recognition/auto-confirm requirements. This is a
scoped compromise: native weapon Assault can report through walls, whereas Fear
still requires unobstructed sight. Do not promise identical native eligibility.

`illusion.controlCrimeWitnessTimeoutSeconds` changes 0.5→1.0; active simulation
time advances the window and pause freezes it. Gathered evidence remains saved,
but current load/inactive clears open local observation queries without gathering
new evidence. Native Crimes still owns Alarm, bounty, guard/faction/disposition
consequences and receives at most one call per source. Victim/follower exclusions,
successful-effect confirmation and the post-expiry Combat exemption remain.
IMPLEMENTED / 9 Lua syntax targets and 8 unique focused models TESTED
with mocked engine APIs and actual production modules / native city Assault
TESTED in the user's reported scenario on2026-10-10; broader native checks
UNTESTED.
[Illusion](DESIGN/ILLUSION.md), [stealth API](DESIGN/STEALTH.md),
[pending checks](KNOWN_ISSUES.md).

## 2026-10-10 — Fresh visual witnesses for open Fear casts — DECIDED

Historical first correction; the bounded observation and open-action rule above
supersede its single-query/FOV/reply-deadline details.

The user requests correction of missed witnesses after the successful peaceful
Kunthar cast at22:43:31. An exposed, non-sneaking caster seen through current
shared Requiem geometry counts as a witness observation inside native alarm
range, without waiting for ordinary idle awareness75 or its1600-unit exposed
confirmation radius. Sneaking retains shared auto-confirm or fresh cached
recognition requirements. Current facing, world LoS, visual rate/lighting,
invisibility, received profile and exact nearby player identity still gate it.
Fresh action-time evidence reuses the regular observer's exact visual formula;
querying it must not advance awareness, AI, controls, pulses or polling timers.
Victim/follower exclusions, post-expiry Combat exemption and successful-effect
confirmation remain. One query freezes evidence;0.5s remains the reply deadline,
not a period for admitting later bystanders. IMPLEMENTED / 7 focused models TESTED /
native Assault retest UNTESTED. [Illusion](DESIGN/ILLUSION.md).

## 2026-10-10 — Preserve post-Fear Combat exemption — DECIDED

After the live22:32–22:33 retest, the user explicitly chooses to preserve the
existing Combat exemption, including a Combat context created by Fear and still
present after its expiry. Do not add persistent Fear-provocation provenance or
remove native AI packages to make a later cast punishable. Active Fear refresh
continues to retain the already frozen original eligibility. Successful Fear on
a peaceful recipient still needs an independent visual witness. No spell power,
MR, witness or native crime rule changes. Bounded victim-local result and
eligibility diagnostics are IMPLEMENTED; end-to-end native Assault remains
UNTESTED. [Illusion](DESIGN/ILLUSION.md).

## 2026-10-10 — Fear crime requires an independent witness — DECIDED

Direct user instruction supersedes the previous absence of Fear crime handling.
Successful Fear on a peaceful NPC is Assault only when a third-party NPC visually
recognizes the caster through the existing Requiem observer. Victim alone never
causes Crimes, including guards. Exclude player/followers, incapacitated actors,
victim's opponents, other-space/out-of-radius/stale evidence; save frozen evidence
and one source decision. Native Crimes owns ordinary consequences after the gate.
Freeze observable legal eligibility before delivery/AI changes, keep it for active
Fear refresh, require confirmed positive native source and successful behavior;
failed/resisted/absorbed/blocked/reflected applications do not register crime.
No direct bounty or external edit. Native legality approximation and witness/API
limits are explicit in [Illusion design](DESIGN/ILLUSION.md). IMPLEMENTED / focused
models TESTED / native gameplay UNTESTED. No old-save migration.

## 2026-10-10 — Next Illusion spell: Fear Touch — DECIDED

Continue one spell at a time with the agreed novice Fear Touch. Extend the common mental-control owner, delivery, typed Ward and cumulative effect-XP systems; use existing Emotional Manipulation/base-skill scaling and living eligibility. TEST power10/30s/cost20/preparation0.35s/empower×2/cost×1.5/rawXP0.1s and shared Touch320. Fear persists under damage; Calm retains damage break. They share one strongest control slot, equal/stronger replacing exactly one prior source.

Native DemoralizeHumanoid/Creature temporarily owns Flee, with technical magnitude1000 distinct from the level ceiling; no forced Lua locomotion or native defense repeat. Preserve existing Combat/routines. A neutral target receives one Combat context against caster only after native confirmation, cancelOther=false; retain this package for native AI to end because there is no safe package ownership ID. The Combat seed adds no crime itself; the witness policy above governs successful Fear Assault. Observer releases its controls and suspends responses for both controls, retaining perception; NPC preparation cancels/refunds and fresh casts are gated. Native item/healing/werewolf/path/target exceptions remain explicit limitations. Current saves retain exact native source/elapsed/one-time seed without replay; no old-save migration. IMPLEMENTED / focused models TESTED / native gameplay UNTESTED. [Illusion](DESIGN/ILLUSION.md).

## 2026-10-10 — Touch reach320 and correct Calm invalid-target hint — DECIDED

User asks for a further small reach increase and removal of the incorrect locked-door/container message from Calm. Shared `magicCasting.touchRange` increases256→320 (+25%, TEST / NOT FINAL), affecting Calm and existing Restoration release/channel/scroll routes. Illusion control profiles set the existing `invalidTargetMessage=TargetedSpellActorRequired` override, using RU/EN living-target text; Knock retains its own door/container hint. No separate distance/message executor, native ray-length change or save migration. IMPLEMENTED / focused models TESTED / native reach and UI retest UNTESTED. [Illusion](DESIGN/ILLUSION.md).

## 2026-10-10 — Aimed Calm pose and shared Touch reach — DECIDED

User requests aimed casting for Calm Touch and a slightly larger Touch radius. Explicit existing `boundWeapon`/`eqcastr` applies to Quick/Prepared Normal; Empowered retains native target `spellcast`, independent of mechanical Touch. Increase centralized `magicCasting.touchRange` from192 to256 (+one third, TEST / NOT FINAL), shared by Calm and Restoration release/channel routes and menu presentation. Keep camera-ray first-hit selection and actor-origin range checks, with inclusive boundary; no per-spell radius, asset change, save snapshot or migration. IMPLEMENTED / focused models TESTED / native pose/reach UNTESTED. [Illusion](DESIGN/ILLUSION.md), [Restoration](DESIGN/RESTORATION.md).

## 2026-10-10 — First timed Illusion control: Calm Touch — DECIDED

Continue one spell at a time with Calm Touch, using the shared release/Touch and owned Ward pipeline. Initial eligible targets are living NPC/Creature only; Player/caster/dead/undead/daedra/construct/vampire are excluded. Power is a level ceiling reduced once by aggregate MR minus native Weakness to Magicka; Willpower is already in MR. Absorption is one initial shared resolver outcome. No native Reflect or second native resistance/cast-chance roll.

TEST / NOT FINAL: base power10, duration30s, cost20, preparation0.35s, empowered cost×1.5/power×2, raw effect-time XP0.1/s. Emotional Manipulation requires base25 + Apprentice and adds up to100% power at base100, independently from Hearing/Vision. Real committed Health/Fatigue/Magicka damage breaks Calm; zero/missed/avoided/fully blocked contact does not. Engine owns a precise private Calm Fight modifier; Requiem suspends its AI reactions without resetting relationship/crime/provocation. Stronger owned Calm rejects weaker, equal/stronger refreshes without stacking. Current-save source and cumulative XP identities persist without reapplying or extending the effect; no old-save migration. Player casting only initially; NPC casting/Player control/NPC Ward remain future work. IMPLEMENTED / mocked models TESTED / native gameplay UNTESTED. [Illusion](DESIGN/ILLUSION.md).

## 2026-10-10 — Maintained Muffle and Acoustic family — DECIDED

Continue one spell at a time by converting the existing Muffle ID to the shared hands-free maintained Illusion provider, with effect-time XP instead of cast XP. Preserve current Sneak-only movement-noise reduction, aggregate100 cap, armor contribution and independent weapon/casting cues. Preserve Khajiit50 and Ten Pace Boots100; own only the spell delta. No native Chameleon, new hearing system, scroll or NPC AI choice. Normal50/Acoustic Empowered100, activation0, base upkeep1/s ×1.5 empowered, raw XP0.1/s, and Acoustic base-skill reduction up to25% at100 are TEST / NOT FINAL. Acoustic requires base Illusion25 and Apprentice, visible alongside Vision; families never unlock/scale each other. The effect is maintained/paid outside Sneak and while stationary as well, so elapsed-effect XP still accrues there.

Two masks retain independent cost/XP/save states and preserve external sources. Exhausting their shared last Magicka clears all maintained effects in that same update. Current-version save/load persists native ownership without duplication or replay; old timed saves are not migrated. Curated starter replaces the duplicate additional Muffle ID and retains +50,000 carry. IMPLEMENTED / mocked models TESTED / native gameplay UNTESTED. [Illusion](DESIGN/ILLUSION.md), [Stealth](DESIGN/STEALTH.md).

## 2026-10-10 — Maintained Illusion learns during effect time — DECIDED

The user explicitly requires maintained spells to train their school while their effect lasts, never at casting. First Night Eye uses the shared release caster and a maintained actor provider: hands-free toggle, native owned illumination, time-based Magicka upkeep and fractional effect-time XP through existing class learning multipliers. Pauses, activation/deactivation, source loss/death, loading and missing leveling API create no XP or replay; the last partially paid frame accrues proportionally. Every maintained spell has a central adjustable raw XP/second; 0.1 for Night Eye is TEST / NOT FINAL, to be balanced in-game.

Initial test parameters: fixed strength50/100, activation0, upkeep1/s ×1.5 empowered; Visual Manipulation unlocks empowerment and base-skill upkeep reduction up to25% at100. Common mastery/Intelligence/armor/equipment costs remain shared. Implement only Night Eye plus Novice→Apprentice→Visual tree now, leaving the other agreed spells/perks planned. Current-version save/load ownership persists without doubling the native effect; no old-save migration. +50,000 testing carry remains enabled. IMPLEMENTED / mocked models TESTED / native gameplay UNTESTED. [Illusion](DESIGN/ILLUSION.md).

## 2026-10-10 — Illusion catalog and separate family empowerment — DECIDED

The user approves Illusion as perception, emotions, sleep and phantasms, with hands-free maintained masking and one initial resistance check per hostile effect/target. Record the 23-spell Novice→Master catalog and the corrected 14-perk tree: five matching-rank masteries, seven family empowerment perks, Quiet Casting and Master of Mind. There is no universal Empowered Illusion perk. Hearing, Vision, Emotions, Mind Distortion, Pain and Agony, Environmental Deception and Mind Destruction unlock only their own spell family; Sleep belongs to Mind Distortion, without a second Emotions scaling bonus. Environmental Deception requires both Hearing and Vision. Quiet Casting affects Illusion only; Master of Mind expands appropriate mental eligibility without bypassing Magic Resistance or adding another scaling layer.

Masteries retain existing 0/25/50/75/100 base-skill thresholds and matching-rank ×0.45 cost, with no new hard spell acquisition/cast gate. Willpower already contributes through Magic Resistance; Intelligence remains cost-only. Shadow creatures/clones are deferred. Numeric balance, initial resistance formula, effect/category rules, exact Blur and Killer constraints and empowered parameters remain OPEN. Original entry was documentation-only. Current status: PARTIALLY IMPLEMENTED through Night Eye, maintained Muffle and Calm Touch above;20 planned spells remain unimplemented. No Illusion scrolls or old-save migrations; +50,000 testing carry remains. [Complete catalog, graph dependencies and open questions](DESIGN/ILLUSION.md).

## 2026-10-10 — Nine Restoration scrolls — DECIDED

Add new scroll counterparts for Cure Common Disease, Cure Blight Disease and Cure Poison on Self and Touch; Heal Self II; Healing Aura I on Self and Touch. Reuse the existing ordinary spell identities, beneficial living-only eligibility, preparation and release owners. Touch means the current 192-world-unit reach. Originals are not replaced. All nine are release scrolls, including the two timed Auras, rather than held healing channels.

One exact copy commits immediately before native Self application or accepted Touch ray dispatch. Early cancellation and failed preflight refund; an attempted Touch miss, invalid recipient or late failure stays spent. Self Aura I rejects a stronger owned Aura before commitment; recipient-side Touch family checks remain authoritative. No learned spell, Magicka, XP or empowerment. School-dependent healing perks use common virtual Restoration 25; flat Respite and existing rank-based Aura replacement remain unchanged. Current Aura snapshots and native markers retain rate, Respite and remaining lifetime through save/load without replaying payment. Keep the starter's +50,000 carry bonus until the user ends testing. IMPLEMENTED / 15 changed Lua syntax checks and 18 focused models TESTED with mocked engine APIs / native gameplay UNTESTED. [Restoration](DESIGN/RESTORATION.md), [shared scrolls](DESIGN/MAGIC.md).

## 2026-10-10 — New scrolls for all eleven Mysticism detections — DECIDED

The user explicitly chooses all eleven Requiem detections and new scrolls only. Add Key, Enchantment, Container, Ingredients, Ore, Objects, Life, Undead, Daedra, Constructs and Presence to the shared held-scroll catalog. Do not replace original BOOK/ENCH/world records in this task; original Intervention/Mark/Recall scrolls stay unchanged and no teleport scrolls are added.

Use existing detection categories/HUD, 0.35-second Normal/Quick preparation and hold-until-release channel. One copy is paid after preparation and confirmed only when the provider starts; early cancel/rejection refunds, while an activated hold stays spent after release/interruption/current load. No Magicka, learned spell, XP or empowerment. Retain the common virtual-school-skill25 rule; current detection ranges are fixed at existing150ft. Legacy provider aliases must receive the same authenticated context as the seven full-ID providers; cleanup must stop the matching owned channel. Ordinary detector upkeep, animation/noise policy and passive effects stay intact.

Three directly verified Morrowind.esm detection BOOK templates provide appearance/economics only. Shared catalog becomes70 (14 held/56 release), with three saved starter copies each (210 total); retain +50,000 carry until testing ends. IMPLEMENTED / 11 changed Lua syntax checks and 16 focused models TESTED with mocked engine APIs / native gameplay UNTESTED. [Detection](DESIGN/DETECTION.md), [Magic](DESIGN/MAGIC.md), [pending checks](KNOWN_ISSUES.md).

## 2026-10-10 — Apprentice/Adept Destruction scrolls — DECIDED

Add one owned release scroll for every implemented Apprentice/Adept Destruction catalog spell: Firebolt, Icy Shard, Lightning Bolt, Lightning Jolt; Fireball, Icesphere, Chain Lightning, Fire Cloak, Frost Cloak and Lightning Cloak. Reuse ordinary Normal/Quick preparation and the existing elemental/Cloak executors, with shared exact-copy receipts, virtual school skill 25 and no Magicka, learned spell, XP or empowerment. School-dependent elemental perks use 25; existing live flat perks remain live. Early cancellation/preflight failure preserves or refunds the copy; dispatched attacks, misses and later native Cloak errors stay spent.

Cloaks retain the ordinary 60-second native selector/+10 resistance source, exclusive replacement, hostile-only offense and saved remaining state. Save the scroll identity so later ticks/load keep virtual 25 without recreating a native source or replaying payment. Existing transient attacks clear on load and stay spent. Nine verified Morrowind.esm BOOK templates provide appearance/economics only; no inherited native damage/shield payload or original world-scroll replacement. Shared catalog 59, starter three each once (177 total); retain +50,000 carry until the user ends mod testing. IMPLEMENTED / 13 changed Lua syntax checks and 20 focused models TESTED with mocked engine APIs / native gameplay UNTESTED. [Destruction](DESIGN/DESTRUCTION.md), [Magic](DESIGN/MAGIC.md), [pending checks](KNOWN_ISSUES.md).

## 2026-10-10 — Keep startup carry headroom until mod testing ends — DECIDED

At the user's explicit request, the canonical cumulative starter adds +50,000 carry weight to the player without an expiry. Keep this bonus enabled across changes of test focus and future starter edits until the user explicitly ends mod testing. Central `magic.alteration.testBootstrap.debugCarryWeightBonus` feeds the existing player-only derived carry correction and UI; no Strength increase or temporary spell is needed. Existing owned-effect save/load prevents repeated application from stacking. This is developer test configuration, not release balance. IMPLEMENTED / syntax and existing carry regression TESTED / native gameplay UNTESTED. See [Attributes](DESIGN/ATTRIBUTES.md) and [pending check](KNOWN_ISSUES.md).

## 2026-10-09 — Conjuration summoning scroll counterparts — DECIDED

The user approves one scroll for each implemented creature summon and explicitly includes summoned weapons, armor and shield. Add 32 owned release selectors:18 creature summons,12 Bound Weapons, Bound Armor and Bound Shield. Exclude Banish Daedra, Command Daedra and unimplemented Dremora Lord. The existing shared scroll catalog grows from 17 to 49; the cumulative fixture grants three of each once (147 total), with saved per-record grants and no retry/reload refill.

Each source maps to its existing spell, preparation, visual profile and execution/lifecycle system. Creature summons, Armor and Shield retain Normal/Quick; Bound Weapons retain Normal-only and their existing boundWeapon/eqcastr visual exception. All scrolls prohibit empowerment, bypass Magicka/learned-spell requirements and spell XP, and commit exactly one authorized inventory copy immediately before dispatch. Pre-dispatch failure/cancel preserves/refunds it; a later native marker/spawn failure remains a spent attempt. Shield weapon compatibility and summon cap/replacement remain unchanged.

Keep central base lifetimes 60 s for creatures and 120 s for equipment. The FINAL virtual-school-skill 25 rule applies through `channel_scroll_rules.skillValue` to Stabilized Binding and bound duration perks; flat undead-duration, variant, equipment-trait, placement and cap perks retain existing behavior. Five verified base Morrowind.esm BOOKs supply immutable visuals/economics only; all owned inert markers are Conjuration and inherit no native summon/bound payload. RU/EN descriptions use central baseDuration/skill and the existing bounded IE/MWE paragraph hooks.

Current-version local/global summon and local bound-equipment state must retain original instances, timers, statuses and ownership through load, without replaying casts or recreating gear. No old-save migration, external edits or vanilla correspondence pass. IMPLEMENTED / 14 focused models TESTED with mocked engine APIs / native gameplay UNTESTED. See [Conjuration](DESIGN/CONJURATION.md), [scroll system](DESIGN/MAGIC.md) and [pending checks](KNOWN_ISSUES.md).

## 2026-10-09 — Seven new fixed Mage Armor scrolls — DECIDED

The user clarified that the request concerns new Mage Armor scrolls; ordinary Mage Armor spells and their FINAL balance remain unchanged. Match the number of Barrier scrolls present in base `Morrowind.esm`: seven records, I–VI and IX, with VII/VIII absent. Add owned `requiem_scroll_mage_armor_1` through `_7`; use `sc_firstbarrier`, `sc_secondbarrier`, `sc_thirdbarrier`, `sc_fourthbarrier`, `sc_fifthbarrier`, `sc_sixthbarrier`, `sc_ninthbarrier` only as immutable appearance/economics templates. The eventual native-to-owned world/inventory correspondence is not implemented by this task.

Fixed ratings are +20/+40/+60/+80/+100/+120/+140, TEST / NOT FINAL in the central scroll catalog. At the user's follow-up, all seven scrolls last 300 seconds (5 minutes). No skill, mastery, Stability, Improved Mage Armor, empowerment or Spell Armor term increases the fixed Armor Rating/duration or adds DR/resistances. These scrolls do not qualify as ordinary Mage Armor for perk prerequisites. Each source maps to the current Mage Armor I 0.30s Normal/Quick self-buff route with exact-copy authority, early-cancel/pre-dispatch refund, no Magicka/learned-spell/XP and no empowerment. Shared family replacement handles ordinary/fixed armor in either direction without stacking; existing particle presentation and native active lifetime/expiry/dispel/current saves apply. The permanent virtual-school-skill-25 helper remains the rule for scrolls that have school scaling; these fixed values have no such scaling.

LOAD creates inert BOOK/ENCH selectors and seven private, zero-cost/non-starter native SPELL payloads containing only the fixed custom flat-AR effect, Self range and exact rating/duration. No original Barrier Shield/Reflect or Master DR/resistance payload is inherited. Original BOOK/ENCH/world references and external files stay untouched. Compact RU/EN and public IE/MWE descriptions receive each source's central rating/duration. The cumulative starter grants three of each of seventeen records once (fifty-one total); saved earlier grants, partial retries and current reload never refill spent copies. No old-save migration. IMPLEMENTED / focused content model TESTED with mocked APIs / native gameplay and tooltip fit UNTESTED; see [MAGIC](DESIGN/MAGIC.md), [casting policy](DESIGN/CASTING_ANIMATIONS.md) and [native checks](KNOWN_ISSUES.md).

## 2026-10-09 — Fixed-tier Knock scrolls — amended 2026-10-11

The current three owned scrolls cover Apprentice, Expert and Master locks,
with canonical ceilings II/IV/V; each opens weaker locks. The former Adept
entry is removed by the 2026-10-11 decision above; there is no separate
Novice or Adept scroll. `requiem_scroll_knock_apprentice`,
`requiem_scroll_knock_expert` and `requiem_scroll_knock_master` use existing
Knock I/II/III executors and central `knockMaxTier=2/4/5`. Authenticated
source metadata determines the ceiling, never actual Alteration or an
incoming numeric override. Ordinary Knock ceilings/empowerment remain.

Reuse the shared aimed release route, bound-weapon casting visuals/Open VFX,
canonical Security tier/Key Only resolver and `Lockable.unlock`. Hold to
prepare and release once; Ready uses its prepared-animation marker and Quick
uses its ordinary release route. Preparation remains 0.30/0.35/0.45 seconds.
No learned spell, Magicka, Alteration XP or empowerment; the shared virtual
skill 25 rule applies. Key Only remains protected; traps, ownership, crime,
assigned keys and scripts follow ordinary Knock rules.

Exact-copy authorization pays one attempt. Early cancellation, missing
executor or ray-scheduling failure preserves/refunds the copy; successful
ray scheduling commits it. A later miss, invalid/strong/Key Only lock,
timeout or current-load cleanup remains spent. Native Open is inert Target
artwork, never a second payload. `sc_ondusisunhinging` now authenticates the
Apprentice profile under its original ID/name; its shared native ENCH stays
unchanged. Shared LOAD, grants, gates and bounded IE/MWE descriptions apply.
No old-save migration or external edits. Native gameplay/menu fit remain
UNTESTED; current focused verification is recorded above.
[MAGIC](DESIGN/MAGIC.md), [casting policy](DESIGN/CASTING_ANIMATIONS.md),
[pending checks](KNOWN_ISSUES.md).

## 2026-10-09 — Icarian Flight is an enormous next-jump scroll — DECIDED

At the user's request, remake the original «Свиток Полета Икара» as the existing Jump scroll's one-shot next-jump charge with exceptionally high power. Retain the original Morrowind BOOK ID `sc_icarianflight`, so its existing world, container and Tarhiel inventory references reach the new behavior. Requiem's LOAD override changes only that BOOK to the owned inert selector; the native `sc_icarianflight_en` enchantment, Tarhiel's scripts and external files are untouched. The old Fortify Acrobatics 1000/7s payload is not used. There is no Slowfall, fall-damage reduction, hidden immunity, teleport, position/velocity write or second jump system.

Add `icarianFlight` to the same scroll catalog, mapping the source record to `requiem_alt_jump`. Reuse 0.30s Normal/Quick preparation, single dispatch on release, one-copy payment/refund, no Magicka/empowerment/Alteration XP and the existing 15s next-native-jump charge/current-load cleanup. The generic authenticated Jump-scroll potency override is centralized as `balance.channelScrolls.icarianFlight.jumpHeightMultiplier=1000` (TEST / NOT FINAL). This describes magical **height**, not a native Jump magnitude or Acrobatics skill. All scrolls still obey the permanent virtual-school-skill-25 rule; ordinary Jump and the standard Jump scroll retain their current potency.

The intended moving launch covers approximately one third of the base Vvardenfell map. Native impulse/inertia arithmetic estimates about 13.75 cells (112,657 world units) for a 45-degree moving launch, full Fatigue and 50% native encumbrance, close to one third of the base 42-cell map width (114,688 units). This is a balancing estimate, not guaranteed range or confirmed gameplay. Running, load, Fatigue, terrain/collision and elevation affect the trajectory; current Requiem jump GMSTs remove Acrobatics from the launch formula. Native landing remains hazardous. The cumulative starter now grants three of all six scrolls once (eighteen total); no old-save migration. IMPLEMENTED / focused models TESTED with mocked engine APIs / native gameplay UNTESTED; native flight calibration is tracked in [MAGIC](DESIGN/MAGIC.md) and [pending checks](KNOWN_ISSUES.md).

## 2026-10-09 — All scrolls use virtual magic-school skill 25 — FINAL

At the user's explicit request, every current and future Requiem scroll ignores the caster's actual magic-school skill. Whenever an effect or skill-dependent perk term scales with a magic-school skill, calculate it using virtual skill 25. This applies to every school, not only Alteration. Keep the number centralized in `balance.channelScrolls.effectiveSkill`, and route scroll scaling through the shared `channel_scroll_rules.skillValue` helper with an authenticated scroll context; ordinary spells keep their real skill input. Do not copy a skill-25 branch or literal into each new scroll executor. Existing skill-independent perk benefits remain as currently implemented; this decision introduces no blanket removal of perks or physical movement/jump attribute changes.

All current scroll profiles follow this rule; Icarian Flight uses its explicit fixed magical-height override under the same authenticated source contract. Levitation uses virtual Alteration 25 for its magical speed contribution throughout the paid hold; Jump fixes its magical next-jump multiplier at the same virtual skill when the charge is created. Water Walking, Water Breathing and Burden have no school-skill scaling to replace. Preparation, permissions, free Magicka, one-copy payment/refund, no scroll XP, and current-version load cleanup retain their existing rules. This supersedes the caster-Alteration scaling statements in the earlier Levitation and Burden/Jump scroll decisions below. IMPLEMENTED / focused fixed-skill and regression models TESTED with mocked engine APIs / native gameplay UNTESTED. Actual Alteration 0/25/100/175 gives the same scroll Levitation ratio 0.60 and Jump height multiplier 1.5 without evaluating actor-school-stat getters; ordinary Jump at skill 100 keeps normal 2.5 and empowered 3.25. Shared helper/future-school mapping and central description parameters are covered by `test_scroll_skill.lua`; actual LOAD, MWE and IE parameter delivery is covered by `test_channel_scroll_content.lua`. See [MAGIC](DESIGN/MAGIC.md) and [pending checks](KNOWN_ISSUES.md).

## 2026-10-09 — Burden and Jump release scrolls — DECIDED

The user approves Burden and Jump scrolls after the three maintained Alteration scrolls. Add owned `requiem_scroll_burden` and `requiem_scroll_jump` to the same catalog, using their existing prepared release profiles/executors rather than converting their mechanics into channels. Both inherit 0.30s preparation, Normal/Quick and normal potency, without empowerment, learned spells, Magicka checks/cost or Alteration XP. Ready dispatch follows button-up plus its actual prepared-animation release marker; Quick keeps its ordinary button-up dispatch. One exact inventory copy is committed at dispatch after GLOBAL authorization; early cancellation preserves/refunds it, while an attempted Burden launch/miss remains spent. Burden retains the current projectile/mobility behavior and known custom ResistMagicka gap; no Ward/Mirror handling or vanilla-equivalent defense processing is added. Jump retains the next-jump charge, 15s lifetime and Alteration scaling. Use `sc_fadersleadenflesh` and `sc_tinurshoptoad` only as BOOK templates; the owned inert enchantments do not inherit native payloads or Tinur's Slowfall. Existing three channel routes remain intact. Starter grants three of each approved scroll once (fifteen total), with per-record current-save grant/payment state; loads clear transient preparation/owned effects and do not refund dispatched copies or refill grants. No old-save migration, vanilla record replacement or external dependency changes. IMPLEMENTED / focused automated models TESTED / native gameplay UNTESTED; verification uses actual controller/authority `test_release_scroll_controller.lua`, paid executor `test_release_scroll_executors.lua`, shared transaction/content and old held regression models; see [MAGIC](DESIGN/MAGIC.md), [casting policy](DESIGN/CASTING_ANIMATIONS.md) and [pending checks](KNOWN_ISSUES.md).

## 2026-10-09 — Held Water Walking and Water Breathing scrolls — DECIDED

The user approves adding Water Walking and Water Breathing using the existing held Levitation scroll contract. Create owned `requiem_scroll_water_walking` and `requiem_scroll_water_breathing` in the same ordered catalog, with one copy consumed after preparation for one continuous Magicka-free hold, including zero Magicka. Reuse existing profiles/providers: both water spells remain Ready-only with Spell stance at entry, animation readiness and no empowerment; Water Walking keeps its shallow-water/depth256 guard, while Water Breathing keeps2s preparation and native underwater breathing. The authenticated consumed-last-copy stance exception applies to all approved scrolls. Early cancellation/refund, active-spent current-load cleanup and preservation of other sources remain shared. The existing starter grants three each once with saved per-record grant state and partial-retry protection; no old-save migration, vanilla replacement or external dependency changes. IMPLEMENTED / focused models TESTED / native gameplay UNTESTED; see [MAGIC](DESIGN/MAGIC.md), [casting policy](DESIGN/CASTING_ANIMATIONS.md) and [pending checks](KNOWN_ISSUES.md).

## 2026-10-09 — One held Levitation scroll — DECIDED

The user approves one prototype scroll, new or adapted from an existing Levitation scroll. Implement one new owned `requiem_scroll_levitation`, leaving the current vanilla scroll catalogue unchanged. One copy is consumed after the existing 0.5s preparation for one continuous hold; it costs no Magicka and works at zero Magicka without learning Levitation. Release before activation preserves/refunds the copy, while release or interruption after activation ends flight with the copy spent. Reuse the current Levitation provider, animations and Alteration-based speed scaling. Current load clears the owned effect instead of resuming an unheld cast; no old-save migration. The existing cumulative starter provides three copies once for gameplay checks. IMPLEMENTED / focused models TESTED / native gameplay UNTESTED; see [MAGIC](DESIGN/MAGIC.md) and [pending checks](KNOWN_ISSUES.md).

## 2026-10-05 — Documentation and development workflow — DECIDED

At the user’s request, CURRENT_WORK.md is retired. System design/status belongs in DESIGN; outstanding issues and pending checks belong in KNOWN_ISSUES; change history belongs in CHANGELOG_DEV and its linked archive. Do not create another global current-work journal. The complete former journals and versioned root reports are preserved as historical evidence, read only when relevant. Use scoped verification and the repository-owned package manifest/tool; do not infer packaging from old Downloads archives. See [development commands](DEVELOPMENT.md). No gameplay or previous FINAL mechanical decision changes.

## 2026-10-04 — Restoration Sun damage is non-elemental and category-gated — DECIDED / IMPLEMENTED / gameplay UNTESTED

Sunfire and Sunburst are Requiem-owned offensive Restoration spells. Only actors classified by the existing Detection resolver as undead (including vampires) or daedra can receive a hit; summon status and allegiance do not change eligibility. The category gate runs before Ward/Mirror, Spell Absorption, damage, hostility and successful-hit XP. Sun damage uses effective ordinary Magic Resistance minus Weakness to Magicka, subject to the project's existing cap handling; Fire/Frost/Shock Resistance, Less Elemental Damage and elemental control perks do not apply. The existing owned projectile, Ward/Mirror, victim-local one-outcome resolver, Combat hit adapter and VFX route are shared; no native/SFP damaging spell or second defense roll is added. Sunburst affects every visible eligible actor in its radius except the caster, including neutral or allied actors. Both spells support Quick/Prepared Normal and explicitly disable Empowered. Numeric values are TEST / NOT FINAL. No third-party dependency is modified. See `docs/DESIGN/RESTORATION.md`.

## 2026-10-04 — Ordinary Restoration disease cures preserve Corprus — FINAL

Requiem's Common/Blight disease-cure spells use only OpenMW's native `curecommondisease` and `cureblightdisease` effects. They never invoke `curecorprusdisease`, broadly remove all disease effects, or write a parallel disease/quest flag. Common and Blight stay separate, and **Corprus is not cured by ordinary Common/Blight cure spells**. This protects the original Corprus story state while allowing vanilla quest scripts to observe native cure of a diseased actor. Applies to the four Self/Touch Requiem-owned cures; their live quest behavior remains UNTESTED. See `docs/DESIGN/RESTORATION.md`.

## 2026-10-04 — Destruction elemental perk branches — DECIDED / IMPLEMENTED / gameplay UNTESTED

The existing five Destruction rank perks and Empowered Destruction remain unchanged. Fire (Pyromancy → Cremation → Fire Mastery), Frost (Cryomancy → Deep Freeze → Frost Mastery), and Shock (Electromancy → Electrostatic Discharge → Lightning Mastery) each add one skill-scaled specialization, one higher-rank control/Burning unlock, and one Mastery. The base specialization requires Destruction 25 + Apprentice; the second tier requires Destruction 50 + only its specialization; elemental Mastery requires Destruction 100 + only its second-tier elemental perk. The newer user direction removes Adept/Master Destruction as additional second/third-tier requirements. Each remaining prerequisite is represented as a Perk Framework graph requirement. Base Destruction skill grants no passive bonus without the matching perk. Specialization power is +0.25 percentage points per base skill, and Mastery adds +5 points, additively. Mastery also applies ×0.90 matching-element spell cost through the shared one-shot/channel resolver and +25 percentage points ordinary matching-element Resistance through `attribute_effects.lua`. All values are TEST / NOT FINAL in `balance_config.lua`.

Fire Burning is unlocked only by Pyromancy at Novice/Apprentice and Cremation at Adept/Expert/Master; the canonical single Burning state remains. Frost Freeze and Shock action interruption use the same rank split, one successful owned-hit defense outcome, and raw ordinary matching-element Resistance minus Weakness **before** the ordinary damage cap or Special Protection. Thresholds are 25/25/50/75/100 by rank, strictly below. Freeze is 2s with a target-wide 5s cooldown; Shock is a separate short 0.45s queued `hit1` reaction with its own target-wide 5s cooldown and no Impact Resistance roll. Freeze uses a held queued `idle` and Frost VFX, while the player additionally has movement/fighting/magic switches locked and Dodge gated. Active action locks are cleared on death/inactivity/load; cooldowns persist in current-version saves. Exclusive queued animation behavior for NPC/creature actions and the visual result require live OpenMW testing. External dependencies remain read-only.

## 2026-10-04 — Fire cast/release cues follow Fireball — DECIDED

Incinerate, Firenova and Fire Storm use Fireball's current `destruction cast` preparation and `destruction hit` release SOUND IDs via the existing Requiem casting audio maps. This newer instruction supersedes the previous `requiem_fire_cast`/`requiem_fire_hit` selection for these three spells; the aliases remain available to other Fire spells. Fire Storm plays its preparation cue once through its longer ritual rather than looping it. No projectile impact sound, animation, mechanics or third-party data changes. IMPLEMENTED; actual OpenMW audio UNTESTED.

## 2026-10-04 — Master Storm movement, targets and sound — DECIDED

The user's newer instructions supersede the earlier common stationary ritual, hostile-only Fire Storm and automatic Fire Storm activation design. Frost Storm permits movement during preparation and channeling; Fire Storm remains stationary until release, and Lightning Storm remains stationary for both preparation and channeling. Fire Storm is a release spell: after its 2s preparation it stays at READY while the cast button remains held, then activates after button-up at the animation's release marker. Frost/Lightning are concentration spells and still activate automatically after preparation while held. Fire Storm uses Firenova's allegiance-independent visible-actor policy, excluding its caster and retaining geometry obstruction. Fire Storm retains exactly Firenova's Fire preparation/release SOUND IDs; its short preparation sample plays once instead of looping repeatedly through the longer Master ritual. IMPLEMENTED; actual OpenMW movement, damage, timing and audio UNTESTED. No third-party code, data or assets changed.

## 2026-10-04 — Firenova targeting and elemental collision presentation — DECIDED

Firenova is friendly fire: every visible actor in its radius may be hit regardless of faction or combat state, except its caster. This supersedes the preceding hostile-only Firenova design; Destruction Cloak hostility rules are unchanged. Use the installed vanilla elemental area statics as separate collision presentation for the specified Adept and Expert elemental projectiles, keeping the existing victim hit statics and single Requiem-owned damage/defense resolution. Lightning Ray's sampled beam uses a centred Requiem-owned model with Shock particles rather than the vertically offset native Shock hit static. IMPLEMENTED / resulting OpenMW appearance and gameplay UNTESTED; no third-party dependency or original game asset modified.

## 2026-10-04 — Apprentice Frost/Shock bolt cues — DECIDED

Icy Shard uses native Frost cast and bolt-release SOUND IDs; Lightning Bolt and Lightning Jolt both use native Shock cast and bolt-release IDs in the existing Requiem casting controller. The user explicitly corrected the initial omission of Lightning Jolt. Per-spell audio overrides take precedence over school defaults; READY remains silent. Do not add a sustained flight loop or alter impact sound handling for this request. Other spells keep their prior school cues. IMPLEMENTED / new audio gameplay UNTESTED. The user has confirmed that the preceding bolt aim correction flies correctly in game; this does not validate the new sounds.

## 2026-10-04 — First-person Apprentice bolt ray during prepared animation — DECIDED

The intended rule remains flight through the reticle centre for all three cast modes. The user's new test and bounded viewport log show Prepared Normal uses a displaced ray, whereas Quick is near centre. For the four Requiem-owned Apprentice bolts, calculate the first-person launch eye and forward vector from the same inverse OpenMW view transform used to render the scene. Do not derive the forward vector from `viewportToWorldVector` plus `camera.getPosition()` while prepared animation can separate those origins. Keep third-person actor-centred behavior, the accepted 3200/6400 TEST speeds and the existing straight owned transport. The prior Frost-core recentering is a presentation change and did not solve this aim error. IMPLEMENTED / gameplay UNTESTED; no external dependency modified.

## 2026-10-04 — Icy Shard visual origin and aim diagnostics — DECIDED

The previous Fire/Shock particle-centering decision did not cover Icy Shard. Preserve the user's accepted 3200/6400 speed values and the existing straight Requiem-owned hit route. Centre the vanilla Frost crystal mesh in a Requiem-owned copy for the Apprentice Icy Shard only. Add bounded viewport projection logs for bolt launch and early flight while apparent aim remains unresolved; they are diagnostic, not a new targeting rule. Gameplay alignment is still UNTESTED. No external dependency or vanilla asset is edited.

## 2026-10-04 — Apprentice bolt visual centre and speed — DECIDED

Screenshots 024–027 show visible particle drift after the first-person hit ray was centred. Keep the straight Requiem-owned hit trajectory and the existing no-range-cap policy. Firebolt and both Shock Apprentice bolts use a Requiem-owned, centred copy of the vanilla Destruction particle model; Frost keeps its existing mesh. Do not modify vanilla or third-party resources. TEST speeds replace the prior values: Firebolt and Icy Shard 3200; Lightning Bolt and Lightning Jolt 6400 world units/s. Novice stream visuals and movement stay separate. This is IMPLEMENTED, but the corrected appearance remains gameplay UNTESTED.

## 2026-10-04 — Apprentice bolt first-person reticle alignment — DECIDED

Screenshots 019–023 confirm that the previous torso-centred launch from first person travels persistently below the reticle. The newer user instruction requires these four Requiem-owned Apprentice bolts to follow the exact central camera ray in first person, while retaining actor-centred launch/orientation in third person. This supersedes the first-person actor-orientation part of the 2026-10-03 decision below. The bolts still have no 75ft gameplay cap; other Requiem release projectiles and Novice streams keep their existing aim routes. TEST speeds are increased to Fire 1600, Frost 1100, Lightning Bolt/Jolt 3200 world units/s. The user-observed miss belongs to the preceding build; this correction is IMPLEMENTED and its OpenMW result remains UNTESTED.

## 2026-10-03 — Apprentice bolts: native-style central flight — DECIDED

The user's newer direction replaces the interim hand-muzzle/25ft convergence and 75ft travel design for Apprentice Destruction bolts. Firebolt, Icy Shard, Lightning Bolt and Lightning Jolt launch from the actor's torso centre along actor pitch/yaw, matching the existing native-style Requiem release projectile origin; target streams keep their separate hand muzzle. Bolts have no gameplay range cap, stopping at the first actor or geometry. Their speed and visual size should resemble original Morrowind target spells rather than the previous small, very fast stream-like bolts. The owned collision/damage/defense route remains authoritative; no second native/SFP cast. Very-distant 72000-unit cleanup matches OpenMW's projectile housekeeping and is not a spell range mechanic. Gameplay appearance remains UNTESTED.

## 2026-10-03 — Apprentice Destruction owned bolts — DECIDED

Firebolt, Icy Shard, Lightning Bolt and Lightning Jolt use one non-piercing extension of the existing Requiem-owned elemental hit route. The same incoming Ward/Mirror and Spell Absorption outcome gates direct elemental damage, Icy Shard's armor-mitigated physical fragment, secondary resources, shared Burning and Jolt state. Jolt ticks do not generate new spell-defense rolls. Existing Destruction mastery, empowered cast, release animation, cost/noise/XP and MWE routes apply. SFP and other dependencies remain READ-ONLY; no rune spells are in this tier yet. All numeric balance values are TEST / NOT FINAL. Gameplay is UNTESTED.


## 2026-10-03 — Temporary target resource HUD — DECIDED

The user reversed the earlier removal of the experimental Requiem target Health bar for testing. The restored panel shows Health, Magicka and Fatigue for targets hit by Requiem-owned streams. It reads live actor stats and never applies damage or launches a native spell to force OpenMW's enemy bar. This is a TEST UI, enabled through developer config, not a final combat HUD design. The earlier instruction to keep the custom bar removed is historical and superseded by this request.

## 2026-10-03 — Единый Requiem-owned шаблон потоковых заклинаний на цель — FINAL

По прямому указанию пользователя «Искры огня», «Ледяной ветер» и «Искры молний» используют один Requiem-owned маршрут: существующий channel/preparation/cost owner, общий ray/piercing transport, victim-local Ward/Spell Absorption/elemental resistance outcome, `Combat.onHit` adapter и визуализацию по профилю стихии. Для одного попадания не запускается параллельный SFP/native damage spell и не выполняется второй бросок поглощения. Это решение заменяет прежнее временное ограничение «только Icewind prototype; Fire/Shock остаются на SFP» и снимает блокировку secondary Frost/Shock damage на уровне выбранной архитектуры. Fire Burning остаётся одним обновляемым Requiem-owned состоянием на цели; Frost Health/Fatigue и Shock Health/Magicka разделяют стихийный множитель и исход защиты. Все последующие потоковые заклинания **на цель** расширяют этот общий шаблон через профили; отдельная delivery-система требует нового явного решения. Игровое поведение новой общей реализации пока `UNTESTED`, даже если модельные проверки прошли. Сторонние зависимости остаются READ-ONLY.

## 2026-10-03 — Только отражение Requiem — FINAL

По прямому указанию пользователя нативный Morrowind `Reflect` нельзя использовать для отражения магии игроком или NPC, даже в тестах. Источник и обработчик отражения — только Requiem-owned Mirror/Ward pipeline. Не добавлять native Reflect Ability, Spell, предмет или тестового актёра. Существующие источники native Reflect на PLAYER/NPC/CREATURE нейтрализуются Requiem-owned коррекцией эффективной величины, без изменения чужих records; это ближайший update, а не синхронный engine pre-hit hook, и его нужно проверить в игре. Если входящий транспорт нельзя перехватить текущими API, оставить соответствующий сценарий явно `KNOWN ISSUE / UNTESTED` до Requiem-side решения; не возвращать нативный guard как скрытый fallback. Визуальный ресурс с названием `reflect` не является механическим эффектом, но не должен создавать native Reflect gameplay. Это решение заменяет прежний OpenMW 0.51 guard/probe fallback для «Зеркала Шалидора».

Обычный лимит Fire/Frost/Shock Resistance 90% распространяется на PLAYER, NPC и CREATURE через существующий локальный `attribute_effects.lua`. Тестовая дремора раньше была CREATURE с прямой 100% Frost Resist Ability, а локальный кап был зарегистрирован только для PLAYER/NPC; поэтому она получила настоящий нулевой стихийный урон. Значение лимита остаётся в `balance_config.lua`; игровой тест нового CREATURE пути ещё требуется.

## 2026-10-03 — Test-run setup through starter scripts — DECIDED

For focused gameplay test builds, provision required items, creatures and NPCs automatically through the current Requiem starter/bootstrap scripts. Do not require the user to type test setup commands in the OpenMW console. Keep each fixture explicitly gated by developer configuration, avoid duplicate spawns after current-version save/load, and remove or disable the fixture when the test focus ends. This decision does not turn a temporary test actor or prototype into a permanent gameplay feature.

## 2026-10-01 — Requiem owns damage calculation for its spells — DECIDED

The investigation log below describes earlier builds. The 2026-10-03 FINAL target-stream decision above supersedes its statements that Fire/Shock still use SFP, secondary damage is disabled, or the owned route is only a temporary Icewind prototype.

По прямому указанию пользователя итоговую формулу урона для Requiem-заклинаний должен рассчитывать Requiem. Начать с трёх потоков Разрушения; общий resolver проектировать для следующих Requiem-заклинаний, без одновременного переписывания vanilla spell/potion/scroll records. SFP может оставаться транспортом/системой столкновений через публичный API, но не должен дополнительно наносить native damage тому же попаданию. Health и вторичный Stamina/Magicka урон одного попадания обязаны разделять одну стихийную защиту и один исход поглощения/отражения.

Это направление дизайна, а не утверждение о завершённой реализации. Текущие потоки всё ещё используют native elemental payload; Frost/Shock resource secondary выключены. Перед заменой проверить, что inert SFP carrier не вызывает лишний native defense roll, и сохранить правила Ward, агрессию/атрибуцию урона, save/load и другие эффекты попадания. Не создавать второй независимый roll поглощения рядом с native payload. Если существующее решение о native Spell Absorption потребуется изменить при миграции, обновить его явно в документации одновременно с кодом. Сторонние моды остаются READ-ONLY.

2026-10-01 audit: inert carrier does **not** satisfy that condition with the installed public SFP interface. The migration is BLOCKED at the application boundary, not abandoned as a design goal. Keep the current native payload until a transport with selective pre-application veto or a Requiem-owned projectile delivery is explicitly selected and verified. No second absorption roll may be introduced as a workaround.

User next required a narrower hybrid audit before any fully Requiem-owned projectile/damage delivery: retain SFP projectile and native elemental Health effect, and add Requiem secondary Frost/Shock resource damage only upon a confirmed successful primary application. The installed SFP `onEffectApplied`/`MagExp_OnEffectApplied` signal is insufficient: it reports a queued `activeSpells:add` before OpenMW resolves absorption/reflection, so an absorbed primary still emits it. This exploration does not authorize a transport rewrite or an SFP edit; see DESIGN/DESTRUCTION.md.

2026-10-03: after that negative result, user authorized an **isolated one-hit Icewind prototype** as the next step. It is a developer-only opt-in path, not authorization to replace all production streams or weaken defense requirements. The installed SFP remains read-only.

2026-10-03 continuation: a Requiem-side tagged `Combat.onHit` adapter and a callback into the existing Ward owner were implemented inside that disabled prototype. This selects a candidate hit-application boundary for testing; it does not mark native hostility/kill attribution or Ward gameplay as TESTED, enable production migration, or alter the read-only dependency rule.

2026-10-03 temporary test build: `icewindPrototype.enabled=true` activates only the Icewind prototype long enough for a controlled gameplay/log audit. This does not reverse the decision that it is an unverified prototype; restore false after the test unless visual, reflection, and live mechanical requirements are satisfied.

2026-10-03 follow-up: the temporary build was switched off after the live damage audit. A new developer-only `rqice on/off` gate permits explicit subsequent tests without enabling the owned path at startup; it resets off after load. Neither the fixture nor the partial live result promotes the prototype to production.

2026-10-03 log-audit clarification: first-run immediate Health/Fatigue samples were taken before OpenMW's queued native `HitAction`, so they cannot establish damage failure. NPC hit contact and aggression were observed. The temporary flag remains true only for a follow-up run with delayed `APPLIED` diagnostics; it is still not a production decision. Restore false after obtaining that audit while presentation/defense gaps remain.

2026-10-03 follow-up audit: basic owned hit application to creature/NPC was observed in game, including victim death. The remaining defense/visual gaps prevent production promotion. The temporary flag has been restored to `false`; active Icewind again uses SFP/native Health damage. This does not reverse the Requiem-owned formula goal.

## 2026-10-01 — External dependencies are read-only — FINAL

External dependencies are read-only by default. Requiem may inspect and integrate through their supported APIs, but must not modify third-party mod code/data/assets without explicit task-specific user approval.

Постоянное правило пользователя: SFP, OSSC, N’Garde, Inventory Extender, Magic Window Extender, Perk Framework и любые другие сторонние моды/библиотеки считаются READ-ONLY. Разрешено изучать их код/API, вызывать поддерживаемые API, регистрировать предусмотренные callbacks/hooks, писать adapters/bridges/wrappers и compatibility logic внутри Requiem.

Без отдельного явного согласия на конкретную правку запрещено редактировать/патчить внешние файлы, добавлять файлы в папки зависимости, менять records/resources, форкать её внутреннюю реализацию в установленной копии. Сложность задачи/удобство/желание полной корректности не отменяют запрет.

Если корректного Requiem-side решения нет, остановить этот участок и сообщить: ограничение; доступные API и чего в них недостаёт; проверенные варианты внутри Requiem; возможный компромисс; отдельно минимальную внешнюю правку, если действительно необходима. Только пользователь решает, разрешить ли её.

Текущий Destruction: SFP не изменять; запрос установки application-transform hook отменён, не ожидает согласия. Вторичные эффекты трёх потоков теперь рассчитываются общим Requiem-owned маршрутом согласно новому FINAL-решению выше; внешнего патча нет.


## 2026-09-30 — Magical Absorption: дополнительный источник — DECIDED

Уточнение пользователя2026-09-30 отменяет прежнее требование менять порядок на absorption-before-ward. Перк Mysticism100 (+prerequisite Metamagical Thesis) добавляет30percentage points к существующему requiem_spell_absorption, с его stacking/cap/order/resource semantics. Новый incoming interceptor, перестройка SFP/Ward и второй absorption resolver не нужны. Improved Wards остаётся отдельным successful magical block refund:10–25% реально потраченнойWP при Mysticism50–100; на break/physical refund0.


## Совместимость сохранений на этапе разработки — DECIDED

По указанию пользователя от 2026-09-27, до отдельного изменения этого решения **совместимость со старыми сохранениями не разрабатывается**.

- Не добавлять миграции старого состояния, импорт старых записей/меток, legacy fallback или версии схем ради загрузки сохранений предыдущих реализаций.
- Не усложнять новую архитектуру ради старых сохранений и не запрашивать решение об их переносе в каждой задаче.
- Проверять новую реализацию на новой игре или состоянии, созданном актуальной реализацией. Старые сохранения могут быть несовместимы.
- Обычное сохранение и восстановление состояния **текущей реализации** обязательно, когда этого требует механика. Это правило не отменяет save/load для новых меток и других persistent-систем.
- Новое указание отменяет прежние требования миграции в текущих заданиях, включая перенос ванильной одиночной Mark. Для новой системы меток исходное состояние — пустые слоты; старую точку не импортировать.
- Не удалять уже существующий код совместимости в несвязанных системах отдельным массовым рефакторингом.


Этот файл содержит особенно важные межсистемные решения.

## Character progression — FINAL

На каждом уровне игрок получает 2 очка характеристик.

Нельзя вложить оба очка в одну характеристику:
максимум +1 к конкретной характеристике за один уровень.

Обычный лимит характеристики 100 в custom level-up UI снят.

Health / Magicka / Stamina не должны автоматически увеличиваться от повышения соответствующих характеристик после создания персонажа.

Максимальные Health / Magicka / Stamina увеличиваются отдельным выбором:
+5 к выбранному ресурсу за уровень.

Характеристики влияют на стартовые значения H/M/S при создании персонажа.

Intelligence может участвовать в расчёте стартовой Max Magicka при создании персонажа.
После создания персонажа Intelligence не увеличивает Max Magicka.
В обычном gameplay scaling Intelligence влияет только на Spell Cost Reduction.

## Willpower / Magic Resistance — FINAL

Willpower увеличивает Magic Resistance через обычный Resist Magicka,
рассчитываемый Requiem derived attribute system.

Implementation status: `IMPLEMENTED`.
Статус `TESTED` требует отдельного подтверждения и не следует из наличия реализации.

## Out-of-combat regeneration — FINAL

Вне боя Magicka и Stamina восстанавливаются в 2 раза быстрее.
Текущий `outOfCombatMultiplier = 2.0` является намеренным поведением.

## Attribute Armor Penetration — FINAL

Ни одна характеристика не должна увеличивать Armor Penetration.

Armor Penetration зависит от weapon skill / связанных оружейных систем, но не от STR/AGI/INT и т.п.

## Movement weight — FINAL

Вес инвентаря не влияет на скорость движения.

Для штрафов движения учитывается только надетая броня.

## Armor skill / EAW — FINAL architecture

Само значение armor skill никогда не даёт Requiem bonus автоматически.
Skill может использоваться только как scaling input для явно полученного perk/effect.

Без соответствующего perk/effect высокий armor skill сам по себе не уменьшает
EAW, movement penalty или fatigue penalty.
Текущая raw-skill neutralization является намеренной.

## Balance constants — FINAL

Все основные настраиваемые числовые gameplay-константы должны быть централизованы в developer-facing balance config.

## Localization — FINAL

Поддерживать RU и EN.

Любой новый пользовательский текст должен учитывать обе локализации.

## External asset policy — FINAL

По явному указанию пользователя 2026-11-05 N'Garde больше не является
зависимостью: Guard использует собственные анимации Requiem и открытые CC0-звуки.

Анимации N'Garde не должны копироваться или перераспространяться внутри архива Requiem.

## Equipment source policy — FINAL

Разрешённые источники канонического equipment pool:

- Morrowind
- Tribunal
- Bloodmoon
- OAAB Data
- Tamriel Data

WEP исключён полностью:
не использовать ни его предметы, ни его модели.

Community Equipment Integration не используется.

## Mobility magic — DECIDED, 2026-09-27

Explicit user instruction extends the FINAL movement-weight rule: inventory weight still does not affect gradual movement, but named Feather/Burden effects may change a separate **Mobility Load**. `max(0,EAW*(1-FeatherReduction)+BurdenAmount)` feeds existing movement/swim/Fatigue formulas; original EAW remains authoritative for magic cost. Raw physical mass/Impact Resistance/AR/carry do not change. Feather and Burden are Apprentice one-shot spells with magnitude-only empowerment, fixed60/20second TEST durations. Their jump multipliers mean height to match accepted Jump, combined once; Feather reduces residual fall damage, Burden does not increase it. Values/ranks/formulas and implementation limits: [handoff](CHAT_HANDOFF_FEATHER_BURDEN.md). IMPLEMENTED / runtime UNTESTED.

## 2026-09-27 — Cumulative startup spell library

DECIDED / IMPLEMENTED, gameplay UNTESTED. Explicit user request supersedes earlier school-only startup restrictions: keep all implemented/developed spells in the canonical startup grant permanently across changes of test focus. The current Alteration starter now grants all45 implemented spell_catalog entries plus11 earlier utility spells (four Detect, Mirror/Ward, random/aimed teleport, Telekinesis, Muffle, invisibility). Future implemented catalog entries join automatically; noncatalog spells belong in additionalSpellIds. Do not prune this library when switching schools. Internal carriers/markers, unfinished spells and ability selectors are excluded. Invisibility's existing record is registered when requested by this starter without enabling the old stealth fixture.

Existing stats, perk points, Magicka pool/refill and item setup are unchanged; no NPC/summon fixtures enabled. Grants skip known or unavailable records. No save migration; restart OpenMW and load/start game to run the existing player-added setup. No new commit, base3c597cd. Automated bootstrap/Knock regression verifies56 requested public entries, excludes carrier/unimplemented entry, preserves stats/refill;303Lua parse and diff checks pass. Real-game spellbook verification remains UNTESTED.

CHAT HANDOFF: Goal—retain all developed spells at startup. Files—alteration_test_starter_player.lua, balance_config.lua, content.lua, tools/test_knock.lua, CURRENT_WORK, CHANGELOG_DEV, DESIGN/MAGIC, DECISIONS. Config—11 additionalSpellIds, existing grantAllImplementedSpells now covers all schools; no balance changes. Save—no migration. Known issues—unavailable records skipped; mastery requirements unchanged. Open questions—none. Next—restart/load and verify the expanded spellbook, especially older utility spells.

## 2026-09-27 — Prepared animation routing and continuous READY hold

DECIDED / IMPLEMENTED; gameplay UNTESTED. Prepared Normal retains explicit OSSC visual profiles, Prepared Empowered now uses native `spellcast` target start/release/stop independently of mechanical range. One start→stop timeline freezes at READY with speed0, resumes on input release and gates one direct gameplay effect at the release key. Shared timeline is reused by existing player animation interface and NPC controller; Quick/channel paths stay unchanged. All26 currently implemented empowered-enabled spells migrate; Bound Weapon/Armor/Shield have no empowered permission and remain normal.

No preparation/cost/potency/perk/rank changes. Central visual settings: native READY lead0.10s, normal OSSC lead0.02s. Missing animation fails closed with refund. Cumulative56spell starter preserved. Source text keys read from original first-/third-person KF; assets untouched. Automated timeline/controller tests cover0.45/1.60s preparation,5s freeze, continuous release, one application, player/NPC cancel/refund; existing magic regression suites pass. Native visual pose/continuity and camera modes require actual gameplay testing.

Permanent architecture, exact source timing, limitations and manual matrix: [Casting animations](DESIGN/CASTING_ANIMATIONS.md). Per-spell audit: [Casting audit](DESIGN/CAST_ANIMATION_AUDIT.md). Recovery context: [CHAT HANDOFF](CHAT_HANDOFF_CASTING_ANIMATIONS.md). No new commit; base3c597cd. No save migration; restart OpenMW.

## 2026-09-27 — Bound equip confirmation and consistent summon modes

DECIDED / IMPLEMENTED, gameplay UNTESTED. All18 implemented creature summons now permit Quick and empowered prepared casting like Scamp. Removed Quick prohibition for Ogrim/Bonelord/Lich/Golden Saint/Dark Seducer; future Dremora Lord profile aligned but still unimplemented. Preparation/cost/duration/multiplier values unchanged.

Permanent rule: prepared-only release spells cannot be empowered and use native two-handed animation with normal gameplay. Shared permission gate, visual resolver and summon/Knock previews honor this. Full profile reaches player animation router; NPC already uses it. Bound Weapons therefore use native normal preparation; channels unchanged.

Bound Weapon creation formerly queued equipment and drew immediately. Now waits for exact bound-instance confirmation before Weapon stance; bounded retries preserve other equipment/ammo and correct old-slot restoration during handoff. Central technical config magic.conjuration.boundWeaponEquip: confirmationTimeoutSeconds1.0, stanceGuardSeconds0.35 (existing duration), retrySeconds0.05. Timeout/expiry cleans temporary gear/marker; intentional sheath after handoff retains cleanup behavior. No indefinite equipment lock. Identified ordering hazard fixed; actual reported visual case needs gameplay confirmation.

Actual lifecycle mocked with deferred equipment passes old sheathed weapon, restoration race, ammo/shield preservation, timeout/expiry/sheath cleanup. Prepared/player/NPC and all18summon tests, Knock/LOAD/bootstrap, channel/Flight regressions pass.306Lua syntax/diff checks pass. No save migration; restart. No new commit (base3c597cd);56spell starter retained. Recovery context: docs/CHAT_HANDOFF_SUMMON_MODES.md.

## 2026-09-27 — Bound Weapon visual exception restored

DECIDED / IMPLEMENTED; gameplay UNTESTED. Latest user request overrides the native normal animation rule for Bound Weapons only. All12 weapon profiles explicitly set preparedOnlyAnimationProfile='boundWeapon', resolving to original OSSC eqcastr. Quick remains disabled, empowerment remains unavailable. Bound Armor/Shield retain Quick and quickbuff. Creature summons unchanged. Shared READY freeze/resume and release-key timing remain, as does the confirmed-equipment-before-draw fix.

The resolver permits an explicit prepared-only visual override; default remains native for other Quick-disabled release spells. This is a visual exception, never a gameplay permission. No cost/duration/preparation values or assets change. Actual prepared controller/timeline, all12profile policy, Armor/Shield permissions and bound equip regression pass;306Lua parse/diff pass. Real animation appearance needs game verification. No migration; restart OpenMW. No new commit; base3c597cd.


## 2026-09-27 — Stability and Spell Armor

DECIDED / IMPLEMENTED; gameplay UNTESTED. Stability (Alteration50) applies ×1.50 timed Alteration duration and ×.75 channel upkeep only. Explicit catalog lifetime policy excludes Jump charge, Knock and unrelated timers. Mage Armor mastery/empowered stacking preserved; final native duration rounded to whole seconds; Feather/Burden keep potency.

Spell Armor (Alteration75, Improved Mage Armor dependency with graph link) contributes one live5% armored/15% unarmored elemental special-protection source only while Mage Armor is active. Shared mage_armor_state resolver now serves both specializations; EAW irrelevant. Existing multiplicative protection, Character Sheet and post-cap engine adapter reused. No AR/physical DR/resistance perk or Empowered Alterations change.

Automated tests pass: records, cost API, dynamic5/15/0, independent layers, ordinary resistance composition, graph requirements and casting/channel/mobility regressions;310Lua parse/RU-EN keys/diff check. Real gameplay/UI/damage tests remain pending. Bootstrap56spells/100Alteration/+1000Magicka/8points preserved; named perks selected manually. No save migration, restart required. Architecture and manual matrix: DESIGN/ALTERATION_PERKS.md. Handoff: CHAT_HANDOFF_ALTERATION_PERKS.md.


## 2026-09-27 — Stability prerequisite and startup LOAD repair

DECIDED / IMPLEMENTED, gameplay UNTESTED. Latest user instruction adds Adept Alteration as Stability prerequisite, with requirement.graph edge; skill50 and bonuses unchanged.

Fresh21:02:11 log identifies missing starter spells: content.lua:564 pairs(table expected, got userdata) aborts onContentFilesLoaded during Feather/Burden Stability payload generation. Previous implementation reread registered engine effects and tried to copy/mutate them as Lua tables. Build all four alternatives locally before the single record assignment instead. No starter grants removed or filtered; existing56spell cumulative bootstrap remains. Full restart required to rerun LOAD; no new game/migration command needed.

Regression now mocks immutable userdata record getters, verifies all four payloads submitted at registration and subsequent spell registration continues. Actual dependency check rejects without Adept and accepts with it, graph edge asserted. Existing56spell bootstrap, Stability/protection/cost,1212MageArmor record tests and310Lua syntax/diff checks pass. In-game confirmation pending.


## 2026-09-27 — Transmute Muscles

DECIDED / IMPLEMENTED; gameplay UNTESTED. Apprentice timed self-buff, one public record, Quick + Prepared Normal + existing native empowered route. Normal +25MaxHealth/+30Carry/+10H2H; empowered+40/+50/+15;60s both,90s with shared Stability. Explicit independent pure sources; no Strength, mass, EAW or Mobility Load modification. Existing safe max-resource lifecycle/carry/H2H/UI resolvers reused. Equal refresh/stronger replacement, weaker ignored. One release noise and cast XP, no periodic effects.

TEST config cost40 before shared modifiers, prepare0.30s, all magnitudes/duration centralized. Native ActiveSpells owns save/expiry; alternate payload indices in same record, no empowered record. Bootstrap57spells,100Alteration,+1000Magicka/refill/8points retained.

Automated lifecycle/low-highSTR/health/carry/H2H/controller/noise/MWE/LOAD and existing related regressions pass;312Lua syntax/RU-EN/diff checks pass. Real gameplay damage/UI/mass checks pending. Restart required; no migration. Architecture: DESIGN/TRANSMUTE_MUSCLES.md; recovery: CHAT_HANDOFF_TRANSMUTE_MUSCLES.md.


## 2026-09-27 — Telekinesis without Lua Physics Engine

DECIDED / IMPLEMENTED; gameplay UNTESTED. Existing item bridge remains authoritative for LuaPhysics availability. After existing HOLD preparation and upkeep start, missing physics now triggers one global relocation of the original portable item in front of actor facing (not third-person orbit camera), then stops concentration. No auto-pickup, clone, custom flight physics or new cast system. LuaPhysics impulse branch unchanged.

Config telekinesis.fallbackPlacement TEST distance100,height60,wallClearance20,minimumDistance35. Player ray shortens placement before a wall or rejects insufficient clearance. Global handler validates portable target, world/cell, player type, range and destination reach; preserves original instance/rotation/ownership/count. Position is a reachable point at chest level, not ground-snapped: without physics the item can remain floating for normal pickup. Very large objects require manual placement testing.

Missing-interface replies carry cast sequence; stale/duplicate replies ignored. Item notification flag resets on release so subsequent casts work. Existing Magicka spent through detection is retained; no new upfront cost or continued drain after relocation. RU/EN description updated. Automated actual handler/bridge tests pass for one-shot/stale/wall/range/world/identity/repeat/physics behavior; syntax/diff checks pass. Real game placement pending. Restart required to register global script; no save migration. Recovery: CHAT_HANDOFF_TELEKINESIS_FALLBACK.md.

## 2026-09-27 — Preparation/release policy for all59 public spells

DECIDED / IMPLEMENTED; gameplay UNTESTED. Latest user request supersedes the previous legacy-native exceptions. Every current public spell has explicit nonzero preparation. All48 release spells wait at READY for button-up; early release cancels/refunds. All11 concentration spells wait for preparation/animation readiness, then act while held and stop on release. Existing Quick-disabled permissions and empowerment gates remain.

Six previously unprofiled release utilities now use shared direct executors: Banish/Command Daedra use targeted-direct with inert SFP carriers and their original native payload applied on collision; Random/Aimed Teleport, Muffle and test Invisibility use self-buff-direct. Four unranked self utilities opt into native base-record cost through the existing reservation/commit/refund API, not a separate payment system. Daedra remain Adept with shared costs. Native payload preserves caster and defenses; XP is emitted once only after observing a new native active-spell instance. Projectile failure never falls back to a second native/OSSC cast.

Seven legacy channels now declare channelProvider and controller-owned preparation. Detect already supports prepared animation adoption; Telekinesis and Reflect/Ward now adopt prepared HOLD without replaying windup. Reflect prepared activation is synchronous to avoid a one-frame inactive-owner race. Slowfall now has an explicit0.30s preparation; Levitation/Water Breathing additionally require animation readiness. Failed preparation animation blocks casting. Quick release interruption checks selection/death/lost-animation, refunds and cancels; button-up revalidates state.

TEST config: six new release profiles +seven legacy channels prepareTime0.35s; Slowfall0.30s. Existing other durations/costs/powers unchanged. Technical native-application observation timeout0.5s in magicCasting.targeted. RU/EN MWE explains hold-through-preparation/release and channel automatic start after preparation. No new ranks, perks, potions, scrolls or startup grants.

Automated tests: all59profiles nonzero preparation; all release profiles standard early cancel/refund, long READY, one effect after release; every Quick-enabled release profile cancellation/hold/one release/selection interruption; legacy channels Quick/Ready early cancel and automatic start/stop; modern channel regressions; Daedra projectile impact/payload/caster/defenses/one confirmed XP; utility cost reserve/refund/insufficient Magicka;59spell RU/EN MWE; Telekinesis fallback;321Lua parse and diff checks. Visual/gameplay remains UNTESTED. Full restart required for new projectile carriers. Recovery: CHAT_HANDOFF_PREPARATION_POLICY.md.

## 2026-10-04 — Master Destruction ritual exception

Historical decision below is superseded for Fire Storm and Frost Storm by the newer Master Storm movement/release decision at the top of this file.

DECIDED / IMPLEMENTED; game UNTESTED. User explicitly introduces a shared Master Ritual for Fire/Frost/Lightning Storm. This is the narrow exception to the earlier rule that every release spell waits at READY for button-up: Master Fire Storm activates automatically at the native release marker while the button remains held. Master Frost/Lightning channels likewise activate at that marker. Quick and Empowered are disabled; ritual movement is locked. Fire/Frost unlock on activation; Lightning remains rooted throughout channel. Existing native spellcast Self segment and Requiem-owned elemental paths are reused; no external code/assets or old-save migration. All numbers remain TEST / NOT FINAL; see DESIGN/DESTRUCTION.md and DESIGN/CASTING_ANIMATIONS.md.

## Morrowind-only enchanted item audit and disenchant knowledge — FINAL

2026-10-11, explicit user decision. Complete the existing equipment export
workflow with clothing/jewelry and separate scrolls, using only IDs from
Morrowind.esm. Preserve existing equipment classification; original source facts,
resolved OpenMW snapshots and manual Requiem fields remain distinguishable.
Artifacts, quest items, scripted items and special uniques default to forbidden
for disenchanting. Unclassified entries await review, not automatic approval.
Disenchanting teaches an effect archetype, never the exact strength of the found
enchantment. This task collects evidence only; enforcement changes and balance
are outside scope. See [Items](DESIGN/ITEMS.md).

## 2026-10-12 — Requiem pickaxe mining replaces SimplyMining — DECIDED

Explicit user direction: SimplyMining will be disabled and is incompatible with
Requiem mining. Do not build a concurrent integration or modify its files,
settings, generation or old references. Requiem owns supported-vein contact,
payout, activation blocking and current-save instance state. Start at one raw
ore per two accepted pickaxe contacts, twelve contacts/six payouts per vein.
**Veins never regenerate**: the user's correction supersedes the proposed
72-game-hour rule; no recovery timer/setting is implemented. No world placement
plan in this task, only one saved nearby test vein. Copper and Bloodmoon
stalhrim remain outside this mechanic; bonus gem tables/chances are undecided
and disabled. See [Mining](DESIGN/MINING.md).


## 2026-10-12 — Ore payouts can find gemstones — DECIDED

User authorizes gemstone finds. Supersedes the earlier undecided/disabled
bonus status: use only the fourteen non-pearl ordinary grinding inputs from
Morrowind/OAAB, explicit per-material pools and central numeric tuning. Initial
per-payout rates iron/coal1%, silver2%, gold/orich3%, glass4%, ebony/adam5%;
one stone per successful roll, six independent payouts per permanently
exhausted vein, no new cap/save schema. No roll on mere swings, activation or
load. Missing optional gem skips that bonus without blocking raw ore or reroll.
Native ownership and transaction rollback apply to gemstones too. No price,
powder strength, perk, source mod or world placement changes. Gold placements
remain deferred even though its payout pool is ready. See [Mining](DESIGN/MINING.md).

## 2026-10-12 — Three authored gold caves — DECIDED

User authorizes gold in some of the existing ore dungeons. Supersede the earlier
deferred gold placement: convert all seven silver veins in Mannammu (3), Nallit
(2) and Mallapi (2) to matching TD gold02/03 records. Every selected vein has
a nearby fixed hostile native guardian and clear sight; gold follows the
strict guarded material policy. Matching meshes have exactly equal geometry,
so keep authored/native identities, transforms, wall anchors and ownership.
No extra vein, new master, source edit, price/recipe adjustment, runtime mining
change or older-save migration. Total197/88 remains; silver46, gold7. Existing
gold payout and3% gemstone pool apply. New diamond placement stays deferred;
adamantium remains Tribunal-only. See [Crafting](DESIGN/CRAFTING.md) and
[gold handoff](CHAT_HANDOFF_GOLD_ORE.md).

## 2026-10-12 — Ore mining accepted as complete — DECIDED

The user explicitly considers ore mining finished at the current development
stage. Accept the installed pickaxe mechanics, permanent exhaustion, authored
197 veins/88 dungeons, gold caves, gemstone bonuses and received-item messages.
No further mining implementation is planned absent a new user request. Existing
TESTED/UNTESTED scopes remain factual; acceptance is not evidence that every
optional release check passed. Retain current test fixtures while broader mod
tests continue. Resource ore/ingot price comparison is separate economy work.
See [Mining](DESIGN/MINING.md).

## 2026-10-12 — Ore and ingot prices approved — DECIDED

User approves the full proposed resource price grid after the pinned Requiem
6.0.2 comparison. Central crafting.resourceValues is the sole numeric owner;
use the shared registry, equal silver/gold variants and a main-only native
price patch. Glass100 follows its direct crafting use, adam50/125 is an own
tier, geological coal5 uses charcoal as a price reference. Keep scrap20/cog100,
all weights/models/effects/names, recipes and completed mining mechanics. Base
values do not include merchant multipliers. Preserve source files, localization
inheritance and prior native master indices. Current-save checks remain required;
no old-save migration. See [Crafting](DESIGN/CRAFTING.md#resource-prices--2026-10-12).

## 2026-10-13 — Healing staff: authorized right-hand OSSC copy — SUPERSEDED

The user originally authorized a right-hand quickbuff copy inside Requiem.
After visual review, the user rejected that adaptation and asked to remove it.
This permission is historical; the current visual decision follows below.

## 2026-10-13 — Healing staff uses ordinary aimed OSSC animation — DECIDED

Use the existing unmodified aimed `boundWeapon` / `eqcastr` gesture also used by
ordinary targeted spells. Remove the custom mirrored quickbuff assets, builder
and derivative metadata from Requiem. Keep preparation/hold/button-up release,
Self healing, charge, ordinary melee and other spells/staffs unchanged. This is
an explicit visual choice, not inference from Self/Target mechanics. No edits
to installed OSSC or other dependencies. [Implementation/status](DESIGN/ITEMS.md#healing-self-cast-test-staff--2026-10-13).


## 2026-10-13 — Magnus and Expert Mysticism: channelled Magicka transfer — DECIDED

User requests a strong offensive Magicka-transfer stream for the Staff of Magnus
and the same effect as an Expert Mysticism spell. This supersedes the artifact's
previous defensive Spell Absorption + Restore Health assignment. Keep the real
artifact and extend the shared Requiem-owned channel/transport/defense receiver;
no parallel native/SFP payload, native Reflect or third-party edits.

Implementation baseline: spell40Magicka/s (base upkeep10/s), staff150/s
(base60charge/s, original capacity5700),100ft and0.60s preparation. These numbers
are TEST / NOT FINAL choices, not user-approved final balance. Transfer cannot
exceed target reserves or overfill the caster; no Health fallback is included.
No new Empowered mode or staff XP/scaling policy for the remaining roster in
the original implementation.

2026-11-07 DECIDED / IMPLEMENTED: at the user's request, the Expert spell now
supports prepared empowerment with the existing Empowered Mysticism perk and
both hands free; Quick stays normal. Extend the common stream profile with its
required perk and resource-transfer tooltip. Reuse shared power/upkeep factors2
(80Magicka/s transfer,20/s base upkeep); retain preparation/range/defense/XP
owners. These numbers remain TEST / NOT FINAL. This supersedes only the spell's
earlier no-Empowered policy. Magnus retains its unempowerable item source.
[Spell/status](DESIGN/MYSTICISM.md#absorb-magicka-stream--2026-10-13),
[artifact/status](DESIGN/ITEMS.md#staff-of-magnus--2026-10-13).


## 2026-11-08 — Personality disposition uses the shared root curve — DECIDED

The user accepts threshold30, anchor80 and, in the stronger-bonus follow-up,
+50 relationship points at80, superseding the initial +25.
At/below30 the contribution is0, including starting25; no penalty. Above30 use
`50 × sqrt((Personality - 30) / 50)`, with the current modified attribute.
Replace the native linear term; do not stack it. Native whole-point application
and the one-line RU/EN tooltip use the same nearest integer. Preserve actual
Personality, NPC base relationship, genuine Charm, other native disposition
terms and the0..100 final limit. Existing dialogue/Speechcraft/trade consumers
read that real relationship. Implementation stays in the base mod and owned
addons, using public OpenMW APIs; no engine/dependency edit or old-save migration.
[Implementation/status](DESIGN/ATTRIBUTES.md#personality--disposition-root-curve--2026-11-08).


## 2026-11-08 — Telvanni Bug Musk gives opposite-sex disposition — DECIDED

The user replaces this bottle's Fortify Personality with +30 disposition toward
the player for NPCs of the opposite native sex. Do not change the player's
attribute. No repeated-use stacking: refresh one fixed source, not bonus or time
addition. The later instruction makes duration equal to bread/cooked food:
600s /10 minutes, superseding the initial60s preservation. Retain original
bottle identity/art/economics and all other sources. Reuse potion priority and
actual NPC disposition owners; no separate timer, recipe or engine patch.
[Implementation/status](DESIGN/ALCHEMY.md#telvanni-bug-musk--opposite-sex-disposition--2026-11-08).


## 2026-11-11 — Drunken falls require sprint or a real jump — DECIDED

The user removes intoxication falls from ordinary running. Retain the severe75+
stage and existing sprint/cooldown/knockdown behavior; a confirmed native jump
checks once on landing, including jumps in place. Held/blocked input, ledge
falls and ordinary airborne motion do not qualify. Replace the former0.50/s
run risk with a central0.50 per-jump landing probability. Observe the existing
public Acrobatics_Jump callback before leveling's XP veto without changing XP.
Keep pause/swim/movement gates and current-save jump witness ownership.
[Implementation/status](DESIGN/FOOD_AND_ALCOHOL.md#alcohol-falls-sprint-and-jump-only--2026-11-11).
