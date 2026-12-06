## Savage Tyranny scroll — 2026-11-08

DECIDED / IMPLEMENTED; generic projectile/receipt/defense models TESTED / PASS;
native gameplay UNTESTED. sc_savagetyranny now casts existing Command Daedra
through the generic projectile route, shared Ward/Mirror and one native
absorption/resistance outcome. Keep existing victim-local Daedra eligibility,
level ceiling30 and duration60s. No area command, native Reflect, learned-spell
prerequisite, Magicka/XP or empowerment; shared scroll school skill25 applies.
Preserve the original BOOK ID/acquisition; price150/weight0.2. Ordinary Command
spell permissions/cost/balance remain unchanged. The direct summon/Bound scroll
models keep their32-entry scope; Command has its targeted projectile model.
[Complete DLC policy](ITEMS.md#unique-tribunalbloodmoon-scroll-coverage--2026-11-08).

# Conjuration

## Отпускание призванного оружия

DECIDED / IMPLEMENTED. При ручном убирании призванного оружия персонаж отбрасывает его правой рукой. Для десяти видов оружия ближнего боя используется боковой взмах из `Disarmed.fbx`. Начальная поза учитывает одноручный, двуручный или широкий хват. Поддерживающая рука разжимается до броска. Для призванного тяжёлого лука взмах зеркально перенесён на левую руку. Арбалет сохраняет прежний способ убирания.

Штатная метка `unequip detach` и раскрытие кисти совпадают по времени. Снятие эффекта, исчезновение временного экземпляра и его боеприпасов выполняет существующий обработчик призванного оружия для игрока и NPC. При смене оружия отпускание разрешает передать слот выбранному предмету. Окончание длительности и развеивание сразу убирают призванный предмет. Отдельная физическая копия при броске не создаётся.

TESTED в моделях Lua и экспортированных KF. Траектория кисти и раскрытие пальцев проверены для четырёх хватов на пяти скелетах. Визуальная проверка в игре — UNTESTED. Исходные координаты движения, отпечаток FBX и кадр отпускания хранятся в `tools/animation_assets/bound_dismiss.json`. Для пересборки используется `python3 tools/build_bound_dismiss.py <каталог исходных KF>`, для проверки — тот же вызов с `--check`.

## Golden Saint visual concepts — 2026-11-17

IMPLEMENTED / 2D DRAFT: [three Golden Saint front/rear concepts](../assets/character_visuals/golden_saint_concepts_v1/README.md)
share the Dark Seducer equipment language with modest plate-shape/palette
changes. No variant is selected and no 3D, creature record, summon mechanics,
equipment or installed assets are changed. [Visual scope/status](CHARACTER_VISUALS.md#golden-saint-concepts--2026-11-17).

Later user decision fixes ivory skirt cloth. [Additional ЗС-Г/Д/Е sheets](../assets/character_visuals/golden_saint_concepts_v2_ivory/README.md)
explore new smooth/layered/faceted plate contours; armor shape remains unselected
and this follow-up changes only drawn references/documentation.

Next [ЗС-Ж front/side/rear draft](../assets/character_visuals/golden_saint_concepts_v3_oblivion/README.md)
explores the user-supplied Oblivion plate reference with ivory cloth and an
explicitly fully metal-covered chest up to the collar. Shape remains unselected;
no summon/equipment mechanics or native assets change.

DECIDED next: the user accepts ЗС-Ж1 as the working concept after replacing
the disliked tall-finned ribbed helmet with a compact open-face helmet and low
median ridge. Closed chest and ivory cloth remain. [Selected sheet and prompt](../assets/character_visuals/golden_saint_concepts_v3_oblivion/README.md).
IMPLEMENTED / 2D DRAFT only; no Golden Saint model, native fit/motion acceptance
or summon/game change is implied.

## Dark Seducer original visual — approved Б4 concept, 2026-11-17

2026-11-18 current continuation — DECIDED: the next armor consumer uses the
minimally widened clean Robert candidate, replacing the earlier broadly
reconstructed Body3 as its immediate body target. Keep approved B4 and the
grey-metal/green-skirt palette below. [Body and exact source](../assets/bodies/female_fit_v1/robert_frame_study_v1/README.md).
[New drawn preview](../assets/character_visuals/dark_seducer_robert_frame_v1/README.md)
uses actual model front/profile/back references; it is an illustration rather
than measured fit or native appearance evidence. No summon mechanics, tiers,
stats or loadouts change. Actual current armor work is tracked in
[Character visuals](CHARACTER_VISUALS.md).

2026-11-19 current — IMPLEMENTED V5 bounded neck shortening:
[current model and comparison](../assets/dark_seducer/frame_fit_v5/README.md).
The user permits a local derivative of6158 in the reusable Neck/Chest0 overlap,
with a1.5-native lower cap/head and retained head size/standard rig. Refit collar
and helmet/hair in the existing authoring owner. Independent body/source/rig/
face and bounded pose/contact checks are TESTED; art and native acceptance
remain UNTESTED. No summon mechanics, creature record or native delivery change.

Historical V4 — IMPLEMENTED head proportion correction:
[current model and same-camera evidence](../assets/dark_seducer/frame_fit_v4/README.md).
The same recut CC0 head is enlarged/widened and lowered on the frozen BODY/rig;
eyes/helmet and existing hair fitting follow. Final bounded source/rest/cloth/
neck tests and four Head poses are TESTED; art acceptance, native motion/export
and complete clearance remain UNTESTED. No creature/summon gameplay change or
native delivery. Visual implementation/status lives in Character visuals.

Historical V3 audit — KNOWN ISSUE / inspected: its head is too small
and narrow and its chin-to-clavicle span is excessive in full-figure review.
[Measurements and limits](../assets/dark_seducer/frame_fit_v3/proportion_audit/README.md).
Earlier bounded fit tests do not accept anatomical proportions. No model,
native delivery or summon-mechanics change from this audit; correction remains
UNIMPLEMENTED and the frozen BODY/rig remains unchanged.

Historical V3 consumer — IMPLEMENTED neck contour candidate, proportions rejected:
[current model and actual neck comparisons](../assets/dark_seducer/frame_fit_v3/README.md).
Correct the head assembly placement against the frozen BODY cut by
`[0,+3.04,+1.03]` native units; retain the original face/skull basis rather than
force the misplaced neck into a short transition. Placement-only was also
rejected; V3 additionally reshapes the posterior neck through nativeZ131.03,
retaining a small gentle concavity. Helmet follows the head; hanging hair and
collar clearance are refitted. Final saved-scene/rest/cloth/neck tests, four
Head poses/eight images, five hair poses and crown probes pass their bounded
authoring scopes. Actual profile/silhouette review is distinct from source/UV
validity and from user art acceptance. The lower rings still overlap rather
than being welded; native animation/export remains UNTESTED.
No summon mechanics, BODY/rig, creature record or native delivery changes.

Historical V2 consumer — IMPLEMENTED armor / neck shape REJECTED;
[editable model and actual views](../assets/dark_seducer/frame_fit_v2/README.md).
[Current art profile](../../tools/body_assets/dark_seducer_frame_fit_v2.json)
uses the same frozen minimal Robert body6158, retaining its geometry/UV/full
weights/rig and preserving [archived first fit v1](../assets/dark_seducer/frame_fit_v1/README.md).
The existing renderer now constructs shaped leaf plates, compact shoulders,
forward hip tassets, tapered greaves and smoother leather shoes. Own gloves
retain source hand weights; the added smooth wrist overlap is reference-rigid
to Forearm and has no native hand-animation acceptance.

The rejected analytical/lathed head is replaced by an actual female mesh derived
from the explicitly CC0 MakeHuman/MPFB graphical assets. Retain the extracted
head, source hashes and license in [head provenance](../../tools/body_assets/seducer_head_v1/provenance.json).
No addon/program logic is imported. Westly Master Headpack female Dunmer heads
are read-only style references only; no Westly resources copied or modified.
Own neck fitting, eyebrows, eyes and lip color remain an authoring candidate.
The helmet fits the actual evaluated head;35 separate hair groups replace the
wide ribbons. A head-only normal blend softens the neck join without changing
BODY data. The overlapping neck rings are not production-welded/skinned.

TESTED / bounded authoring: six final scene readbacks, six evaluated rest-T
groups, six posed-cloth regression cases and the independent head audit PASS.
The waist/seated-posterior cloth leaks and A-pose side-arm metal fragments
found in the first combined review are corrected and rechecked. Actual views
and inspection limits are retained with the model. Final art, production
UV/textures/skinning, full motion clearance and native head/armor animation remain
UNTESTED. No native head/armor installation, creature/global
replacement, summon mechanics/tiers/stats/loadouts, balance or save change.
The drawn concept remains a separate illustration, not an image of the mesh.

DECIDED: use the original female Dark Seducer concept **Б4** as the visual
direction for a Requiem-owned character in optional Requiem Visuals. Its current
body target is the frozen minimal Robert candidate above; the broader Body3
attempt remains historical.
The user explicitly reverted Б5's hand-plate extension and selected Б4.
[Approved front/back image](../assets/dark_seducer/concept_b4_front_back.png) ·
[Source, hash, requirements and credits](../assets/dark_seducer/selected_concept.json).

Retain compact forward-oriented pauldrons, the high-collar cropped cuirass
with fully covered chest and open abdomen, open back with its narrow straps,
opaque skirt/hip tassets without trousers, full-finger leather gloves and
forearm metal ending at the wrist. Knees remain bare; metal covers the shins,
while the feet remain plain leather. Keep the chosen helmet and restrained
silver edging. The user's later palette decision below supersedes the archived
image's violet: dark-grey metal and dark-green skirt. Recognition comes from the silhouette;
do not import the Oblivion/Fullrest model or its textures.

IMPLEMENTED: archive of the approved 2D sheet and its immutable source hash.
This generated concept is not a geometric reference extracted from Robert's
body and does not establish fit. The offline 3D blockout described below is
separate from a game-ready model: no creature-record replacement or native
animation changes are implemented. Game appearance and deformation are
UNTESTED. The installed Robert's Bodies0.3 Readme permits
reuse with credits; retain the listed authors and leave dependency files intact.

IMPLEMENTED / 2D draft references, 2026-11-17: [T1 front/side/back sheet](../assets/dark_seducer/b4_turnaround_t1.png)
and [C1 construction closeups](../assets/dark_seducer/b4_construction_c1.png).
[Provenance, hashes and limitations](../assets/dark_seducer/working_reference_v1.json) ·
[Exact built-in image-generation prompts](../assets/dark_seducer/working_prompts_v1.json).
T1 clarifies the profile; C1 proposes a compact pauldron tab/upper-arm loop,
lateral cuirass buckles with the existing narrow back strap and hip plates
attached to the belt over the opaque skirt. These are drawn construction
proposals for review, not new approved appearance changes. The original Б4
image remains authoritative wherever a derived contour/ornament differs.

The sheets are not projections from Robert geometry and have no measured scale,
validated thickness or established motion clearance.

IMPLEMENTED / offline blockout V1, 2026-11-17: [editable Blender scene](../assets/dark_seducer/blockout_v1/dark_seducer_b4.blend),
[static GLB review copy](../assets/dark_seducer/blockout_v1/dark_seducer_b4_review.glb)
and four actual Cycles renders. [Provenance, credits and limits](../assets/dark_seducer/blockout_v1/README.md).
The scene imports the installed Robert female Dark Elf `de_f.nif`:17 visible
meshes,10730 vertices and39 bone references, retaining source geometry, UVs,
normals and weights. The skeleton is an authoring reference; the display A-pose
is not a native animation. This archived first fit kept original body proportions;
the later build3 selection and implementation are described below.
Seven other non-beast female NIFs have identical raw body geometry; racial
engine scaling and textured in-game anatomy were not assessed.

Own separate-part rough armor has a closed front/open abdomen/back, opaque
skirt, leather hands/feet and shin-only metal. Placeholder head, swept hair,
simple fittings and materials establish volumes only; they are not accepted
final interpretations of Б4. TESTED: source hash/geometry/weights retained,
finite evaluated geometry/no zero-area triangles, all1074 source vertices
within the skirt height inside its smooth envelope, shin/wrist boundaries,
four rendered rest/A-pose views and static GLB reimport/bounds. The GLB exporter
omits one reversed duplicate pelvis face from the source; the `.blend` keeps it.
[Verification receipt](../assets/dark_seducer/blockout_v1/verification.json).
Full plate clearance, production skinning, topology/optimization, head/hair,
final UV/textures and native deformation/rendering remain UNTESTED or unfinished.
Next production step: review these actual volumes against Б4, refine plate
silhouettes and attachments, then resolve motion clearance before final texture
or engraving work. Native movement/rendering acceptance follows before enabling
a replacement. No game install or external dependency files changed.
This visual decision does not change summon family, tiers, stats or loadouts.

IMPLEMENTED / 2D body-proportion proposal A, 2026-11-17: the user requests only
an image exploring fuller, more natural-looking proportions from front/profile/
back. [Comparison and exact prompts](../assets/dark_seducer/body_proportions_a/README.md).
Top row is a drawn approximation of Robert, not a measured projection; bottom
row proposes fuller shoulders/arms/back/legs and a softer, less pinched waist.
This first proposal did not itself approve a body/global replacer or establish
joint/animation compatibility. Archived V1 and original Б4 remain unchanged.
Supplementary front/feet-together views include softer and more athletic
alternatives in the same draft folder; neither is approved or implemented in 3D.
The user finds the strongly defined athletic draft excessive. A new five-build
front comparison explores slender, soft/rounded, lightly athletic, robust and
moderately muscular alternatives with gentler definition. The user subsequently
selects build3 for the Dark Seducer and a reusable base; no global NPC replacement.

DECIDED / IMPLEMENTED working shared-body follow-up, 2026-11-17: [current body,
optional mod, credits and test boundaries](CHARACTER_VISUALS.md). Shared Fit V1
has its own native preview NIF/BLEND and independent body layers; a separate Б4
consumer refits the armor blockout. Source topology/UV/weights/bones remain
Robert/Moranar-derived. Six asset suites, native parsing and both Blender/GLB
consumers are TESTED; native animation/appearance and inherited source seams
remain UNTESTED or unresolved. No creature record overrides or game installation.

DECIDED palette update: dark-grey metal, dark-green skirt fabric, silver trim
and black leather. This explicit user instruction overrides only the old Б4
palette, not its coverage/shape rules. [Full-color body/armor turnarounds and
detail sheets](../assets/character_visuals/body3_b4_reference_v1/README.md) are
drawn production references for other armor concepts; geometry/fastenings still
need 3D review. Placeholder 3D shaders follow the same palette. Summon mechanics,
tiers, stats, loadouts, installed models and core dependencies are unchanged.

## Banish shares Command Daedra visuals — 2026-11-07

DECIDED / IMPLEMENTED: `requiem_conj_banish_daedra.vfxEffectId` now uses
`commandcreature`, matching Command Daedra. The existing casting owner selects
its hand particles/cast burst; the existing LOAD carrier registration inherits
the same native projectile visual template. Actual Banish payload and its
level20/fallback200, cost80,0.35s preparation, Quick/empowerment permissions
and shared projectile defenses retain their owners. Four focused models and
Lua syntax TESTED; native visual acceptance UNTESTED. Restart OpenMW for the
generated projectile record. No new assets or external edits.
[Pending checks](../KNOWN_ISSUES.md#banish-daedra-legacy-projectile-defense-gap--2026-10-16).

## Recovered Bound ammunition and recasting — 2026-11-06

IMPLEMENTED / scoped models TESTED; corrected OpenMW gameplay UNTESTED.
The existing GLOBAL factory retires carried ammunition with the exact generated
arrow/bolt record of the new summon before moving in its fresh grant. Recovered
projectiles can otherwise survive the tracked stack's cleanup; native inventory
merging leaves the newly created handle empty and breaks local equip/cleanup.
Keep the existing50-round grant and cached records: no per-cast records or
second ammunition owner. Ordinary ammunition, other record IDs and other actors
are untouched. Spells, scrolls and item bindings share this factory; exact-item
cleanup, current-save state, costs, traits and durations remain unchanged.

The deferred-move regression reproduces the failure before the fix and passes
48 bow/crossbow/item-marker, PLAYER/NPC, pickup/recast and current-save cases.
The shared save fixture now excludes uncarried draft objects from inventory.
[Native acceptance](../KNOWN_ISSUES.md#recovered-bound-ammunition--native-retest-2026-11-06).

## Creature summon gestures reuse aimed casting — 2026-11-05

DECIDED / IMPLEMENTED; scoped route/source models and isolated native presentation
TESTED; full-profile gameplay/user acceptance UNTESTED. The user retires the
separate summoning animation. Keep the semantic `summon` profile and map it to
the shared aimed family for all18 creature spells and inherited scroll/item/NPC
sources. Normal casts use the common equipment-selected hand; empowerment uses
both. Delete the unused summon KF groups instead of maintaining another copy.
Mechanical placement/Self range, preparation, cost, duration, perks, permissions,
source identity and save lifecycle retain their current owners. Bound Weapon/
Armor/Shield gestures and hand rules remain separate.
[Casting contract and captures](CASTING_ANIMATIONS.md#thumb-clearance-and-aimed-creature-summons--2026-11-05).

## Bound Shield equipment permission — 2026-11-05

DECIDED / IMPLEMENTED; scoped lifecycle/current-save and scroll-controller
models TESTED / PASS; native gameplay UNTESTED. Bound Shield's existing
`canCast` API no longer requires a one-handed right-hand weapon and emits no
equipment rejection. Empty hands, tools and all weapon types may cast it;
materialization delegates shield/two-handed replacement to the shared
PLAYER/NPC equipment policy. Keep duration, costs, perks, Quick/empowered
permissions, current-save state, expiry and prior-shield restoration unchanged.
No displaced two-handed weapon is automatically restored.
[Equipment contract](ITEMS.md#shield-and-two-handed-weapon-replacement--2026-11-05).

Bound two-handed weapons also yield to a newly selected shield during pending
equip, the short stance guard and settled use. Their existing owner prepares
owned-ammo cleanup/restoration in the common map, suspends retries only after
successful submission and ends its marker/items when native removal confirms.
The current saved `equipmentDisplaced` flag keeps that projection through load;
canceling the shield choice resumes the ordinary lifecycle. A displaced item
source does not restore its original Demon Bow over the shield. Failed requests
retain the original retry behavior. Combined PLAYER/NPC deferred-model cases,
including original/changed ammo, cancellation, expiry/recast and save/load,
TESTED / PASS; native handoff remains UNTESTED.

## Bound Weapon casting hand — 2026-11-04

DECIDED / IMPLEMENTED. Ordinary Bound Weapon spells and charged item bindings
use the hand in which the weapon materializes. Bound Heavy Bow and the Demon,
Devil and Fiend Longbow bindings cast left. Other Bound Weapons cast right.
The shared resolver reads `animationHand` independently from gesture family. This
is not a right-hand override for Knock or every `boundWeapon` aimed profile.
Existing preparation, payment, equipment confirmation before drawing, duration
and restored-item/source ownership remain unchanged. Bound spells keep Quick
and empowerment disabled; only empowered gameplay elsewhere uses two hands.
The [casting policy](CASTING_ANIMATIONS.md#prepared-presentation-corrections--2026-11-04)
supersedes older animation names/hand choices below.

## Ritual reserved undead slot — 2026-10-28

IMPLEMENTED / scoped models TESTED / native UNTESTED; numbers TEST / NOT FINAL.
Ritual adds one reserved undead slot and25 additive creature-duration points.
Ordinary cap1/2/3 still limits non-undead; total cap2/3/4 uses existing summon
instances and spell/scroll timers. Evict oldest non-undead for ordinary overflow,
then oldest overall for total overflow; no-bonus FIFO unchanged. Current save
retains exact instances/timers, no migration. [Rules](BIRTHSIGNS.md#ритуал-и-змей).

## Item-sourced full Bound Armor — 2026-10-25

IMPLEMENTED; numeric tuning TEST / NOT FINAL, native gameplay UNTESTED.
[Seven ordinary helmets](ITEMS.md#seven-bound-armor-helmets--2026-10-25)
reuse the existing eight-piece Bound Armor owner, with no shield. The selected
item replaces Magicka payment; virtual school skill25 feeds existing Mystic
Maelstrom duration (base120/with perk180s), and all existing equipment quality
and trait perks remain. This does not change the ordinary spell or the FINAL
virtual25 scroll rule. Source-specific base/scaled markers only identify
plain/MR15/absorption15/Shock25 suits; they are not another summon transport.

The generated cuirass owns combined source/perk resistance traits. Its cache
signature, active-marker authentication and current-save state include the
source family. Any piece removed, expiry, death or recast removes the entire
suit/trait; previous gear restoration follows the existing owner. Recast
captures original equipment before asynchronous cleanup to avoid retaining
references to a previous temporary set. Original ordinary/scroll markers keep
their existing path. No old-save migration or native Reflect/absorption.

NPC charged-item execution and local full-suit ownership remain an inherited
parity gap. The GLOBAL generator alone accepting an actor does not establish
working NPC use; AI and execution parity must be handled explicitly later.

## First reviewed helmet summon bonuses — 2026-10-25

IMPLEMENTED; focused actual-owner/LOAD/status and existing scroll/lifetime
models PASS, native gameplay UNTESTED. Gotren's helmet adds Daedra duration25%;
Bloodworm and its museum alias add Undead duration50%, through the same existing
typed pure bonuses. The shared authored-status enumerator includes
`helmetPassives` in one `armor:0` slot, distinct from Clothing's numeric type
space. Helmet alternatives and museum aliases never stack; both native Ring8
slots keep their existing independent choices. No extra lifetime owner or
second application of a bonus. Existing skill/perk/cast/item/NPC/virtual25-scroll
routes, committed current-save lifetime, expiry and arbitrary-crafted timer
fallback retain their owners. The historical clothing-only combination model
is isolated for its exact old lists; the new helmet model verifies head+ring
alternatives and actual status coverage. No new cap, save format, migration or
external edit. [Approved item effects](ITEMS.md#first-ten-enchanted-helmets--2026-10-25).

## Created apparel and arbitrary summon timers — 2026-10-25

IMPLEMENTED; actual local/GLOBAL models PASS, native gameplay UNTESTED.
Created generic/Undead/Daedra-duration bonuses use the existing pure duration
calculation and committed local lifetime. Do not multiply it again or enlarge
the authored LOAD slot-combination catalogue for arbitrary crafted magnitudes.
If its exact timer is absent, existing conjuration_global creates/caches an
inert Self status via the supported generated-Spell API after a successful
registered summon. Existing authored timers retain their path.

A retry identifies only caster/instance; GLOBAL obtains spell/remaining time
from its own committed UI-only snapshot. The snapshot never despawns or extends
the actual creature. Local binds one neutral status to a still-live summon and
validates exact marker/range/area/magnitude/duration. Ignore expired/capped/dead/
foreign replies; track generated ownership for orphan cleanup. Cache and status
ownership persist in existing current-save state; unresolved requests resume
from remaining time, without re-summoning/reapplying. Bounded retries recover
from delayed replies or transient record creation failures; central UI-only
`magic.conjuration.statusRecordRetrySeconds=1.0`. No external mod,
native Reflect, broad precomputation or additional gameplay transport.
[Apparel connection](ITEMS.md#ordinary-apparel-enchanting-connected--2026-10-25).

## Ancestor rings and two ring slots — 2026-10-22

DECIDED / IMPLEMENTED; native gameplay UNTESTED. The approved `ancestor's ring`
grants Undead summon duration25% while worn. Extend the existing pure
`conjuration_duration.possibleSummonBonuses` family/slot enumeration for
`ringPassives` and both native Ring8 slots, including two copies of one ring.
One ring adds25; two add50. Other equipment types still contribute one authored
choice per physical slot. LOAD status timers now cover legal Undead sums through
140% (x2.40 with Aryon15+Woe25+amulet25+belt25+two rings50); Daedra stays90%.
These maxima are equipment combinations, not new or changed hard caps.

The actual actor uses the existing native summed pure effects once and existing
perk/cast multiplication, ordinary/Quick/Empowered/item/NPC/virtual25-scroll
owners, previews and current-save chosen lifetimes. Bound equipment, Command,
Daedra, variant/cap/payment rules and old saved timer handling are unchanged.
No engine import in the pure LOAD helper, separate lifetime owner or migration.
[Ring table](ITEMS.md#first-ten-worn-rings--2026-10-22).
Scoped syntax, updated288-case actual timer/owner/preview/save model, new ring
consumer model and five shared summon/scroll/save/tooltip regressions PASS;
these do not establish native equipment/status/save gameplay acceptance.

## Typed amulet summon lifetimes — 2026-10-21

DECIDED / IMPLEMENTED; six scoped actual-owner/LOAD/UI/scroll/save models and
syntax TESTED; native gameplay UNTESTED. Igniis grants Daedra25% lifetime;
Bone Charm, Graveward and Shades grant Undead25%. The user replaces their original
active summons with worn bonuses; Ghost/Ancestor instead grant Conjuration cost10.
Existing `conjuration_duration` already enumerates amulet profiles by clothing
slot, so no helper/runtime production change is needed. Only one amulet choice
contributes: typed25 or Heartrime's generic25, never both. Igniis includes
atronachs. Opposite typed families do not contribute.

Aryon15+Woe25+typed amulet25+matching belt25 still yields90%, x1.90; typed aggregate
may be50 while generic is40. Legal totals remain0/15/25/40/50/65/75/90. Current
ordinary/Quick/Empowered/item/NPC/scroll, preview, LOAD marker and current-save
owners share the result. Existing saved lifetime is not recomputed after removing
gear/loading; current raw half-second rounding remains. Bound gear/Command,
virtual scroll skill25, payment, caps, variants and creature stats are unchanged.
No extra controller, timer, save schema or old-save migration.
Validation enumerates72 actual legal equipped combinations, including no/matching/
opposite typed belts and none/generic/typed amulet choices. All18 creature families
retain ordinary/Quick/Empowered/item/virtual25-scroll outcomes, with native/NPC,
saved chosen lifetimes after removal/load and actual IE/MWE/staff previews.
[Approved item table](ITEMS.md#sixth-ten-worn-amulets--2026-10-21).

## Worn summon lifetimes with Heartrime — 2026-10-21

DECIDED / IMPLEMENTED; six focused actual-owner/LOAD/UI/scroll/save models and
syntax TESTED; native gameplay UNTESTED. Approved Amulet of Heartrime
adds generic creature-summon lifetime25% through the current pure stat. Extend
the existing LOAD profile enumeration with `amuletPassives`/Amulet9, retaining
one choice per clothing slot. Aryon15+Woe25+Heartrime25+matching typed belt25 gives
90%, x1.90; legal totals are0/15/25/40/50/65/75/90. Both Undead and Daedra use the
generic bonus, with their matching belt only. Live owner, ordinary/Quick/Empowered/
item/NPC/scroll routes, previews and status registration remain shared. Existing
half-second rounding is retained. Saved chosen lifetime is never recomputed on
gear removal/current load. Bound gear, Command, virtual scroll skill25, payment,
caps, variants and stats are unchanged; no new runtime controller/schema/migration.
[Approved amulets](ITEMS.md#remaining-nine-of-the-third-amulet-batch--2026-10-21).

## Worn summon lifetimes with Woe — 2026-10-20

IMPLEMENTED /6 scoped actual-owner/LOAD/status/UI/scroll/save models and syntax
TESTED; native gameplay UNTESTED. Mantle of Woe adds generic creature-summon
lifetime25% through the existing pure stat. It adds to Aryon's Helper15% and
the matching Undead/Daedra belt25%, giving65% maximum, x1.65. LOAD now derives
possible sums0/15/25/40/50/65 from glove/belt/robe profiles by native clothing
slot; alternatives in one slot cannot stack. This extends the earlier belt
contract below without another runtime owner.

All18 creature families and ordinary/Quick/Empowered/item/NPC/scroll routes,
live previews and status markers share the existing calculation. Final native
status-key rounding tolerates floating-point noise at half seconds:
`60*1.5*1.65` and `60*(1.5*1.65)` both produce149 seconds, while148.4999 still
produces148. This prevents a missing LOAD timer for a valid equipped combination.
Chosen lifetime stays in current summon state; gear removal/save/load never
recomputes it. Bound gear/Command, virtual scroll skill25, costs, caps, variants
and creature stats are unchanged. No schema or old-save migration.
[Robe effects](ITEMS.md#final-robes-all29-official-records-implemented--2026-10-20).

## Bound Armor and robe exclusion — 2026-10-20

IMPLEMENTED / actual lifecycle/current-save model and syntax TESTED;
native gameplay UNTESTED. The new shared robe rule excludes Cuirass, both
Pauldrons and Greaves. Bound Armor's existing single full-set equip request
removes a worn robe when the new cast succeeds. A robe replacing required bound
pieces triggers existing full-set cleanup; prior equipment restoration skips
the four conflicting slots whenever a real robe is currently worn, including
lagged `hasEquipped` and current-load cases. Other restored pieces retain their
rules, and a displaced robe is never auto-restored on expiry. Bound Shield,
durations/costs/traits/scroll skill25 and other lifecycle rules are unchanged.
[Equipment contract](ITEMS.md#robes-replace-cuirass-pauldrons-and-greaves--2026-10-20).

## Typed worn summon lifetimes — 2026-10-20

IMPLEMENTED / focused actual-owner/LOAD/status/UI/scroll/save models and syntax
TESTED; native gameplay UNTESTED. Bone Guard belt grants Undead25%, Scamp Slinker
belt grants Daedra25% (including atronachs); Aryon's existing generic15% adds to
the matching item bonus: total40%, x1.40. The pure shared helper selects only
creature-summon tags and sums item percentages before the existing perk/cast
multipliers and final duration rounding. Unmatched types, Bound gear, Command,
virtual-scroll skill25, payment/caps/variants/stats remain unchanged.

The existing owner supplies live magnitudes; LOAD has no engine imports and
derives possible bonus sums from central glove/belt profiles by clothing slot,
so alternative belts never combine. Pre-register0/15/25/40 timer durations for
relevant catalog ranks, skill/perk/Empowered/scroll cases. Existing previews and
ordinary/Quick/Empowered/item/scroll creation share the calculation. Store chosen
lifetime in existing summon state; gear removal/load never re-multiplies it.
No new controller, delivery, save schema or migration.
[Final belt contract](ITEMS.md#final-nine-belts-all51-records-implemented--2026-10-20).

## Worn creature-summon lifetime bonus — 2026-10-20

IMPLEMENTED / focused owner models and syntax TESTED; native gameplay UNTESTED.
Aryon's Helper now grants+15% creature summon lifetime through the existing
binding-duration owner and pure duration helper. Common ordinary/Quick/Empowered/
scroll and item summon routes snapshot the result at creation; existing save
state retains that lifetime after equipment removal/load. LOAD status records
and live duration previews include the same configured multiplier with final
rounding. Bound weapons/armor/shields, command, caps/variants/stats and the
shared scroll virtual skill25 are unchanged.
[Item contract](ITEMS.md#worn-gloves--2026-10-20).

## Native weapon Turn/Banish admission — 2026-10-17

IMPLEMENTED / focused native-contact/Bound/bow/banish models TESTED / gameplay
UNTESTED. Existing native weapon Turn Undead/Banish effects now require an
actually applied source/item/caster marker receipt rather than a positive
remaining-charge test. The last paid hit may leave zero charge; insufficient
positive charge, resisted/absorbed markers and duplicate callbacks cannot
produce a free custom result. Native resolved power is reused once and current
receipt IDs persist through the existing victim Combat state. Mixed effects
and paid bow dispatch stay with their existing owners; static Bound perk
fallback remains only for ENCH without native custom markers. This does not
change Banish spell/Scourge levels or damage, generic weapon Banish's existing
summon-only removal permission, or grant native Reflect.
[Combat implementation/status](COMBAT.md#native-supernatural-weapon-contact-receipts--2026-10-17).

## Summon stat initialization context — 2026-10-17

IMPLEMENTED / strict actual-owner models TESTED / native Scourge Base summon
TESTED by user confirmation. Enhanced variants and injured-summon save/load
remain native UNTESTED.

Native log CONFIRMED: the earlier GLOBAL level/Health writes fail with
`Allowed only in local scripts for 'openmw.self'` and abort Daedra spawns,
including Scourge's Dremora. Its item input/payment/direct release succeeds;
the fault is the common summon initialization. Earlier permissive stat mocks
did not represent the engine's write-context restriction.

Correction uses the existing creature-local `conjuration_summon_ai` owner and
`RequiemConjurationBindOwner` initialization. GLOBAL retains record generation,
metadata, marker abilities, equipment and lifecycle authority. Actor level and
dynamic stats are initialized only through local `self`; native setters are
deferred, so absolute HP and existing tier/undead multipliers use one initial
snapshot. GLOBAL retains the initial descriptor in each summon entry; load
redelivers binding once without clearing Combat/Pursue. Local saved completion
prevents replay/refill; failed initialization reports to the existing GLOBAL
cleanup with exact actor/instance validation. Spell catalog import occurs only
when a summon actually initializes, not on every ordinary creature. This is an
API-context repair; balance, summon permissions and Scourge charges are unchanged.
Verification status and remaining native checks belong in
[KNOWN_ISSUES](../KNOWN_ISSUES.md#summon-stat-initialization-context--2026-10-17).

## Banish numbers and Scourge summon — 2026-10-17

DECIDED / IMPLEMENTED / focused actual detector/LOAD/transport/lifecycle models
TESTED / native Banish gameplay UNTESTED. User's later correction explicitly
extends spell banishment to ANY canonical Daedra at current level<=20, including
ordinary, named, runtime-tagged and unregistered summoned actors. Stronger
Daedra receive200 fallback Health damage. Values remain in central
`perks.conjuration.daedraControl`. Adept rank, base cost80,
preparation0.35s, Quick enabled/Empowered disabled and existing cost modifiers
remain. Command stays power30, base cost120 and duration60s. Ward now quotes
the selected native Banish power20; no new victim damage/resistance resolver
or XP repair is implied.

The victim's canonical tag interface and actual Actor level admit the target.
The existing `RequiemBanishSummonedActor` request now carries explicit
`allowWorldDaedra=true` only for this spell. GLOBAL rechecks actual current level
against the request power capped by central20. Managed summons retain existing
removeInstance/owner-status cleanup; other eligible actors are removed with
their inventory, and owned equipment/Command state is forgotten. Shared record
metadata/caches remain. This is disappearance without a corpse or synthetic
death/kill-credit. Runtime tag decisions are not replaced by a GLOBAL base-record
classifier. Existing weapon requests omit the flag and retain their previous
registered-summon-only policy and power. Scourge still only damages on contact.

Scourge activation reuses `requiem_conj_summon_dremora` and the existing item
casting/summon owners: normal Dremora, base60s, ordinary duration/variant perks
and summon cap. Its separate100-damage contact never invokes Banish removal.
The item's shared1500-charge pool and TEST use100/contact10 costs are documented
in [Items](ITEMS.md#scourge--2026-10-17).
[Remaining legacy issues](../KNOWN_ISSUES.md#banish-daedra-legacy-projectile-defense-gap--2026-10-16).

## Absolute Daedra levels and Health — 2026-10-17

DECIDED / IMPLEMENTED / strict actual34-version model TESTED / native Base
Dremora via Scourge TESTED; complete table and save/load native UNTESTED.
`creatures.daedraBalance` now supplies every approved Base/Potent/Superior level
and HP, with only Base/Superior for Golden Saint/Dark Seducer. The public0.51
Creature draft has no level/HP fields; the existing creature-local summon owner
sets Actor.stats.level.current and dynamic.health base/modifier/current on self
during initial owner binding after placement. GLOBAL stat writes were invalid
and are superseded by the context repair above. Covered Daedra skip the old
source-HP multiplier. Strong Ogrim Titan
or installed Dremora source HP cannot inflate the approved absolute values.
MP/Fatigue, existing combat/magic skill bonuses, damage markers, spell ranks,
cast permissions and cleanup keep their current owners/rules. Undead and other
uncovered summons retain their previous scaling.

The same owner saves/publishes generated record family/tier descriptors before
creating an actor, so common Armor/AP sees the configured natural armor. Current
load restores descriptors/caches only, without reapplying levels, refilling HP
or respawning creatures. Native queued-stat timing before actual first contact
is UNTESTED. [Complete table and remaining gaps](NPC_AI.md#2026-10-17--applied-daedra-balance).

## Humanoid Daedra equipment by summon tier — 2026-10-17

DECIDED / IMPLEMENTED / native gameplay UNTESTED. The existing GLOBAL summon
owner now assigns the [seven warrior loadouts](ITEMS.md#2026-10-17--cursed-weapons-of-ordinary-humanoid-daedra)
by exact summon spell and Base/Potent/Superior tier. The registered local summon
AI owner handles the equipment event through the public Actor API. This changes
inventory/equipment. The subsequent absolute-stat pass above changes the covered
levels/HP; combat/magic skills, spell rank/cost/duration, Quick/Empowered
permissions and AI retain their existing rules.
Golden Saint and Dark Seducer still have only Base/Superior tiers.

The GLOBAL authority also assigns supported ordinary world templates once on
activation. Their cursed gear remains loot; temporary summons still disappear
on death/expiry with their inventory through the existing removeInstance path.
Applied actor state persists with current summons and prevents gear replenishing
after load/reactivation. No migration or second summon-lifecycle owner. Mage
roles and new world distribution of higher ranks are deferred.

## Banish/Command projectile interception and aim — 2026-10-17

IMPLEMENTED / focused actual transport/Ward/native-consumer models TESTED /
native gameplay UNTESTED. The user-requested correction extends existing
projectile_delivery and reflect_channel owners before the native Daedra marker.
Both spells now use Fireball's shared first-person reticle/third-person actor
aim. Ward consumes the selected native power exactly once (current Banish20,
Command30; both were30 before the later numerical change): block stops it,
break passes it, Mirror launches a real outward carrier and applies only on
return collision with defender as caster. Returned copies carry no new payment/
XP and cannot reflect again. Native Reflect is bypassed after this owned
handshake; native absorption/resistance still act once. Adept rank,80/120 costs,
Command60s, Quick/Empowered permissions and existing victim/registry logic stay
unchanged. Current Banish power20/fallback200 are the numerical update above.
Legacy direct-Health/magnitude/XP/registry
limitations below are not redesigned here. The former Ward/Mirror delivery gap
is IMPLEMENTED as fixed but requires live verification.
[Shared policy/status](MAGIC.md#2026-10-17--projectile-defense-and-flight-audit).

## Banish Daedra existing behavior audit — 2026-10-16

HISTORICAL audit snapshot: power30/fallback30 below describe the2026-10-16
state. Current power20/fallback200 supersede those numbers only. Delivery
findings about Ward/Mirror bypass are superseded by the2026-10-17 fix above;
the victim-side mechanism and registry limitations remain.

IMPLEMENTED legacy behavior / source AUDITED / two existing transport and summon
registry models TESTED / victim-side/native defenses and gameplay UNTESTED.
Before implementing Scourge, user requests an audit of the existing spell.
`requiem_conj_banish_daedra` is Adept, base cost80, preparation0.35s, Quick enabled,
Empowered disabled. Power30 and fallback damage30 are central daedraControl
values, without skill/perk scaling of power or damage; existing cost modifiers
remain. No supported Banish scroll is added.

Victim `conjuration_daedra_control` requires canonical daedra. A summoned actor
with current level<=30 sends RequiemBanishSummonedActor; GLOBAL removes only an
entry in its current Requiem summon registry. Other daedra lose30 current Health
directly, ignoring delivered magnitude and without a victim damage-defense or
attribution owner. Non-daedra receive no custom effect. Actor.stats.level is a
valid installed OpenMW0.51 common Actor API. An unregistered actor manually tagged
summoned can enter a no-op removal branch without fallback damage.

The inert SFP carrier directly dispatches the original native spell on collision;
no native resistance/absorption/reflect ignore flags are set. Thus native marker
admission remains distinct from the fixed post-marker30HP deduction. Requiem
Ward/Mirror do not gate this direct native application: Ward's SFP target veto
only protects SFP's own carrier application, and carrier unreflectable prevents
Mirror re-emission. This is a concrete legacy projectile-defense integration gap,
not authorization to use native Reflect. XP observes a new native active-spell
instance, not confirmed category/result. Existing weapon_supernatural_effects
has a similar power-level removal/fallback-damage branch; using power50 there
would remove registered summoned daedra<=50 and damage other daedra50, rather
than guarantee50 damage for every daedra hit. No gameplay/design/code change is
made by this audit. [Pending gap](../KNOWN_ISSUES.md#banish-daedra-legacy-projectile-defense-gap--2026-10-16).

## Bound ranged native template fallbacks — 2026-10-18

IMPLEMENTED / actual GLOBAL factory model TESTED / native gameplay UNTESTED.
Correct existing fallback IDs for Heavy Crossbow/bolt to the actual vanilla
`steel crossbow` / `steel bolt`, replacing nonexistent underscored IDs. Curated
TD templates remain preferred when present. The fallback retains Bound Heavy
identity/native Speed1.0, not the ordinary Steel crossbow Light class. Missing
both templates still reports creation failure; no new item, dependency edit,
balance or save-format change. Models cover absent/present optional templates
and explicit missing-template failure.

## Bound weapon record-only stats — 2026-10-14

IMPLEMENTED / focused models and native base-bow tooltip TESTED.
User reported Demon Longbow damage25 but its bound replacement20, still present
after the first bound-classifier fix and a full restart. Native console inspection
identified the remaining failure in `equipment_stats.weaponRecord`: its fallback
used a lowercased catalog key for a native lookup. OpenMW resolves `Generated:0x1b`
but returns nil for `generated:0x1b`. The item path already retained Bound/Heavy;
the record-only tooltip path selected Basic/Light20. Both the bound classifier
and the common weapon resolver now resolve the original record ID before any
canonical catalog-key fallback. Canonical metadata lookup remains unchanged.

The tooltip fix made no balance change: central base tier stays Orcish (heavy
bow65), upgraded Mystic Maelstrom tier Ebony (75). A subsequent explicit user
decision reclassifies the source Demon bow from Steel/Light25 to Steel/Heavy48;
see [Steel bows](COMBAT.md#2026-10-14--steel-bows-are-heavy). These are
launcher bases before attributes, condition/perks and separate ammunition.
The regression now models case-sensitive generated IDs, reproducing20 before
the common-resolver fix and65/75 plus heavy crossbow78 afterward. Bound melee,
ordinary fallback, poison identity and material-consumer models pass.
In OpenMW0.51, after `reloadlua`, the same created Bound Heavy Bow resolves as
Bound/Orcish/Heavy through item, record and ID; its inventory tooltip visibly
shows Attack65, Bound material and Heavy class. This verifies the base-bow
tooltip, not native hit damage, Maelstrom/crossbow gameplay or a fresh end-to-end
Demon cast. Existing bound balance/charge issues remain open. No save-format change.

## Demon Longbow item binding — 2026-10-14

2026-10-17 extension IMPLEMENTED / focused cast/lifecycle/generated-record models
TESTED / native gameplay UNTESTED: all15 original
Morrowind Demon/Devil/Fiend weapon sources now use this same lifecycle, including
the named tanto/trapped spear copies. The12 new private item markers resolve
to existing Bound Dagger/Longsword/Mace/Spear/Battleaxe metadata; the three bows
keep their existing markers. User explicitly requests matching tanto/katana
forms: item profiles override only the logical Bound item ID, and the same
GLOBAL owner uses original Daedric Tanto/Katana templates. Explicit blade
metadata keeps their actual subtypes and ordinary Orcish/Ebony progression;
no learned spell/scroll is added. Fixed60s and reviewed item economy (Tanto150/10,
others300/20;15 uses each) remain independent
of spell lifetime/cost, while ordinary Bound stats/traits still apply. Registered
poison/temper originals restore through exact item identity/provenance. No TD/OAAB
conversion, parallel Bound owner or save-schema change.
[Full source map/status](ITEMS.md#original-demondevilfiend-weapon-family--2026-10-17).

2026-10-16 extension IMPLEMENTED / per-source lifecycle models TESTED / native
Devil/Fiend gameplay UNTESTED:
`devil longbow` and `fiend longbow` now use this same existing lifecycle through
their own exact profiles and unique private60s markers. Separate markers retain
the correct original weapon/ammo owner for restoration. Original native Lightning
Shield is removed from these two item payloads; ordinary Conjuration spells,
duration perks, bound stats and traits are unchanged. [Profiles and economy](ITEMS.md#devil-and-fiend-longbows-shared-binding--2026-10-16).

IMPLEMENTED / focused lifecycle models TESTED / native gameplay UNTESTED.
The dedicated weapon-casting release applies an item-specific fixed60s marker
using the ordinary Bound Heavy Bow effect. `bound_weapons.lua` resolves that
marker to the existing catalog entry, retaining the shared create/equip guard,
ammunition, traits, replacement and cleanup. It never runs native Bound Longbow
in parallel. Mystic Binding duration applies to ordinary spells/scrolls as
before; this item has its own fixed lifetime. Only item-origin bindings save
and conditionally restore the original carried weapon/ammo slots. Current-save
references persist, without legacy migration or changes to ordinary bound casts.
Earlier bound charge/Mystic Disruption issues remain open. [Items](ITEMS.md).

## 2026-10-09 —32 summoning scrolls

DECIDED / IMPLEMENTED / 14 focused models TESTED with mocked engine APIs / native gameplay UNTESTED. Add counterparts for all implemented summoning spell families, including the equipment scope explicitly confirmed by the user:

| Family | Scrolls | Existing base lifetime |
| --- | --- | --- |
| Creatures |18 |60 s |
| Bound Weapons |12 |120 s |
| Bound Armor |1 |120 s |
| Bound Shield |1 |120 s |

Creature counterparts: Ancestral Ghost, Skeletal Minion, Scamp, Bonewalker, Clannfear, Flame Atronach, Greater Bonewalker, Dremora, Frost Atronach, Hunger, Daedroth, Winged Twilight, Storm Atronach, Ogrim, Bonelord, Lich, Golden Saint and Dark Seducer. Equipment counterparts: Dagger, Shortsword, Longsword, Greatsword, War Axe, Battleaxe, Mace, Warhammer, Staff, Spear, Heavy Bow, Heavy Crossbow, Armor and Shield. Sources use `requiem_scroll_summon_*` and `requiem_scroll_bound_*` and map to their exact existing `requiem_conj_*` spells. Banish/Command and unimplemented Dremora Lord are excluded.

The shared PLAYER/GLOBAL exact-copy release receipt remains casting authority. The controller passes an authenticated source to `castDirect` for creatures; that executor resolves perks/duration before consuming it once immediately before logical/status/global spawn. The three bound branches validate the existing native marker/API, resolve the perk marker using shared virtual skill 25, then consume once before adding that marker. A valid final-copy receipt continues after the selected BOOK disappears. Missing interfaces/records and early cancel are refundable; an attempted dispatch stays spent on a later creation/add error. Bound Shield no longer rejects right-hand equipment under the later shared replacement policy. There is no Magicka transaction, school XP, spell-learning requirement or empowerment for scroll sources.

Base duration stays central 60/120. Skill-dependent Stabilized Binding, Mystic Binding and Mystic Maelstrom duration terms use `channel_scroll_rules.skillValue`25; ordinary actor/NPC spells retain real skills. Existing matching-mastery condition for Stabilized Binding remains. Flat Necromancy/Ritualism, Dark Infusion, Daedra variants, Extended Binding, summon cap and equipment traits retain their existing meaning. LOAD registers additional status lifetimes for high-rank scrolls at virtual 25. Preparation and visuals are inherited; Normal/Quick remains available for creatures/Armor/Shield, while weapons retain Normal-only boundWeapon/eqcastr.

Current-save persistence retains actor summon order/sequence, seen native IDs, elapsed lifetime, status IDs and the original GLOBAL actor/owner references/caches/follow state. Native statuses are restored by the engine; load never respawns or rebuffs a creature. Local bound state retains current item/ammo/pieces, prior equipment where tracked, active marker, seen IDs, traits and lifecycle/equip guards; native marker expiry stays authoritative. Normal updates resume cleanup and replacement. Current pending events retain their original authority; no receipt replay or old-save migration is introduced. Existing bound charge/Mystic Disruption open issues below remain open.

The starter grants three of each once via the shared catalog (96 new copies;147 total). RU/EN public IE/MWE descriptions state the central base lifetime, virtual skill, existing perks and inherited cast mode. Native testing must cover every counterpart, last-copy and stack use, zero Magicka/no learned spell, skill/perk comparison, placement/cap/variant, gear handoff/ammo/shield replacement and current-save expiry/cleanup. See [shared scrolls](MAGIC.md), [decision](../DECISIONS.md) and [known issues](../KNOWN_ISSUES.md).

Conjuration находится в активной переработке.

Не считать текущее состояние bound weapons окончательным только потому,
что код уже существует.

Work status по [audit item I11](../DOCUMENTATION_STATUS.md#i11--bound-weapon-charges--mystic-disruption):
`TODO / NEEDS COMPLETION`, подтверждён пользователем.
Нужно доделать и проверить bound weapon charges / Mystic Disruption;
вопросы base stats, duration, описания и школы эффекта остаются открытыми.
Существующий `KNOWN ISSUE` по charge depletion не закрыт; новый `TESTED` не присваивается.

## Bound Weapons — IN PROGRESS

Bound weapons сейчас реализуются как отдельная система Requiem.

Последние тесты выявили проблему:

- enchanted / bound weapon charges могли закончиться;
- после этого оружие фактически разряжалось.

Это считается проблемой текущей реализации,
а не желательным gameplay behavior.

Не считать charge depletion нормальным окончательным поведением bound weapon system.

## Mystic Disruption — IN PROGRESS

На bound weapons используется / тестируется эффект,
связанный с Mystic Disruption.

Текущее представление эффекта недостаточно понятное для игрока.

Необходимо, чтобы tooltip / spell description ясно объяснял,
что именно делает эффект.

В частности, ранее возникал вопрос,
является ли magnitude показателем Armor Penetration / armor bypass.

Не фиксировать конкретную механику Mystic Disruption как FINAL,
пока она не подтверждена отдельным дизайн-решением.

Также ранее возник вопрос,
почему эффект относится к Restoration.

School assignment требует отдельной проверки;
не считать текущую школу автоматически окончательной.

## Bound weapon base stats — OPEN DESIGN QUESTION

Обсуждается вопрос:

должны ли bound weapons:

A) сохранять базовые характеристики обычного оружия
и отличаться главным образом magic/enchantment effects;

или

B) также иметь собственные изменённые weapon stats.

Не делать предположение только из текущего кода.

При принятии решения следует отдельно сравнить
с поведением bound weapons в Skyrim Requiem.

## Duration — REVIEW REQUIRED

Duration bound weapon summons должна сверяться
с design goals и Skyrim Requiem reference.

Не изменять duration автоматически только потому,
что другие параметры spell power меняются.

## Conjuration perk/spell pass — IN PROGRESS

Требуется дальнейший review:

- perk tree;
- summon progression;
- bound weapons;
- spell tiers;
- interaction with spell amplification;
- continuous / quick casting;
- NPC usage.

Не считать Conjuration complete.

## 2026-09-27 — Bound equip confirmation and consistent summon modes

DECIDED / IMPLEMENTED, gameplay UNTESTED. All18 implemented creature summons now permit Quick and empowered prepared casting like Scamp. Removed Quick prohibition for Ogrim/Bonelord/Lich/Golden Saint/Dark Seducer; future Dremora Lord profile aligned but still unimplemented. Preparation/cost/duration/multiplier values unchanged.

Permanent rule: prepared-only release spells cannot be empowered and use native two-handed animation with normal gameplay. Shared permission gate, visual resolver and summon/Knock previews honor this. Full profile reaches player animation router; NPC already uses it. Bound Weapons therefore use native normal preparation; channels unchanged.

Bound Weapon creation formerly queued equipment and drew immediately. Now waits for exact bound-instance confirmation before Weapon stance; bounded retries preserve other equipment/ammo and correct old-slot restoration during handoff. Central technical config magic.conjuration.boundWeaponEquip: confirmationTimeoutSeconds1.0, stanceGuardSeconds0.35 (existing duration), retrySeconds0.05. Timeout/expiry cleans temporary gear/marker; intentional sheath after handoff retains cleanup behavior. No indefinite equipment lock. Identified ordering hazard fixed; actual reported visual case needs gameplay confirmation.

Actual lifecycle mocked with deferred equipment passes old sheathed weapon, restoration race, ammo/shield preservation, timeout/expiry/sheath cleanup. Prepared/player/NPC and all18summon tests, Knock/LOAD/bootstrap, channel/Flight regressions pass.306Lua syntax/diff checks pass. No save migration; restart. No new commit (base3c597cd);56spell starter retained. Recovery context: docs/CHAT_HANDOFF_SUMMON_MODES.md.

## 2026-09-27 — Bound Weapon visual exception restored

DECIDED / IMPLEMENTED; gameplay UNTESTED. Latest user request overrides the native normal animation rule for Bound Weapons only. All12 weapon profiles explicitly set preparedOnlyAnimationProfile='boundWeapon', resolving to original OSSC eqcastr. Quick remains disabled, empowerment remains unavailable. Bound Armor/Shield retain Quick and quickbuff. Creature summons unchanged. Shared READY freeze/resume and release-key timing remain, as does the confirmed-equipment-before-draw fix.

The resolver permits an explicit prepared-only visual override; default remains native for other Quick-disabled release spells. This is a visual exception, never a gameplay permission. No cost/duration/preparation values or assets change. Actual prepared controller/timeline, all12profile policy, Armor/Shield permissions and bound equip regression pass;306Lua parse/diff pass. Real animation appearance needs game verification. No migration; restart OpenMW. No new commit; base3c597cd.


## 2026-09-27 — Restore Daedra utility starter spells

IMPLEMENTED / gameplay UNTESTED. Banish Daedra and Command Daedra are registered by content.registerDaedraControlSpells outside spell_catalog. Only the disabled historical Conjuration fixture explicitly granted them; cumulative starter additionalSpellIds omitted them. Added requiem_conj_banish_daedra and requiem_conj_command_daedra to that permanent supplemental list. Current total59spells. No spell gameplay/rank changes or old fixtures enabled. Existing startup regression explicitly requires both IDs and confirms59grants; diff check passes. Restart/load to apply; no save migration or new commit.

Separately: user confirms Transmute native Alteration school correction works in game (TESTED for that correction only). This does not mark all Transmute lifecycle/combat scenarios tested.

## 2026-09-27 — Daedra utilities assigned Adept

DECIDED / IMPLEMENTED; gameplay UNTESTED. User assigns Banish Daedra and Command Daedra to Adept Conjuration. Both now have canonical spell_catalog entries, joining existing rank-based cost/mastery/armor modifiers. Matching Conjuration Adept mastery applies existing×0.45 cost; no new hard perk acquisition/cast gate is introduced. Native records remain owned by registerDaedraControlSpells; no summon tag, new animation profile or empowerment added. Base costs80/120, powers and duration unchanged.

MWE preserves utility descriptions/mechanics while taking school/rank from catalog and using live shared cost breakdown. Cumulative starter now contains48catalog +11supplemental spells (still59); the two spells remain permanently granted through catalog. Automated actual cost/API checks verify Adept and matching mastery, full59spell RU/EN MWE and startup regressions pass;321Lua syntax/diff checks pass. Restart; saves need no migration. Recovery: CHAT_HANDOFF_DAEDRA_RANK.md.
