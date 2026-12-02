# Casting animation policy

## Bound bow casting hand — 2026-12-01

DECIDED / IMPLEMENTED. The Bound Heavy Bow spell explicitly selects the left
hand for preparation, READY and release. Its preparation particles follow the
left palm. The Demon, Devil and Fiend Longbows use the left arm for their
dedicated weapon-cast action while the original bow is still drawn. The
spell uses the Bound gesture and the charged items use the aimed gesture.
The shared hand resolver applies this choice ahead of the ordinary drawn-bow
rule. An unrelated cast with a drawn bow uses the free right hand. Bound
Heavy Crossbow and other Bound Weapon materializations also cast right.

TESTED on the player in OpenMW 0.51. The dedicated action on each longbow
played `requiemcastaimedleft1h`, held its left-arm READY group, and equipped
the summoned bow on release. The learned spell played `requiemcastboundleft`
and attached its preparation glow only to the left palm.

## Lightning Storm gather and backswing — 2026-11-07

DECIDED / IMPLEMENTED: Lightning Storm is an explicit two-free-hand Master
exception without gameplay empowerment. `requiemcastritualchannelboth` gathers
like the empowered aimed channel, draws back slightly after the palms converge,
then extends into that channel's exact final palms. Central per-spell
preparation is2.4s, up from2.0s. Keep Quick/empowerment disabled, stationary
preparation/channel and existing gameplay owners.

Carry explicit hand choice through player preparation. After the existing
release marker, player/NPC adopt and freeze the same prepared timeline with
its held arm/finger loop, rather than replaying a legacy channel animation.
The shared free-hand permission also runs at provider admission/upkeep.
Current save/load and interruption cancel existing owners; no migration.

Five KF rigs and held-palm metadata rebuilt. Eleven Lua syntax targets/eight
focused models TESTED. Independent shipped-KF checks confirm post-gather
backswing, forward stroke, final palms, wrist separation and maximum4.048deg
per120-step preparation sample. Socket/held-emitter/finger-clearance checks
pass. At regeneration, all text keys and805 unrelated group intervals retained
their pre-task curves. Isolated OpenMW0.51 Robert's FP/TP poses inspected;
natural READY2.400s and same-clock marker→held adoption/three-second hold TESTED.
Full-profile input/payment/combat and user motion acceptance UNTESTED.
[Pending checks](../KNOWN_ISSUES.md#lightning-storm-animation--2026-11-07).

## Grounded Fire Storm ritual — 2026-11-07

DECIDED / IMPLEMENTED. The user's Skyrim video `IMG_0939.mov` supplies the
reference: slowly raise and gather both hands in front, hold the charged pose,
then drive both arms down/outward on button-up, without lifting the actor.
Fire Storm is an explicit exception to ordinary one-hand casting, not an
empowered spell: `animationHand='both'`, `requireFreeHands=true`. Both carried
slots must be empty; PLAYER/NPC reject before reservation and cancel/refund
if equipment appears during preparation, READY or before commit. RU/EN tooltip
and player rejection explain the requirement. Other spell permissions retain
their owners.

Reuse the existing release-style `requiemcastritualboth` and its matching hold
on all five rigs. The user's follow-up replaces the high TP pose: arms start
nearly straight down, freely a little out from the hips, and rise only to the
chest. Reviewing the video again, TP retains a wide lower raise and gathers
inward later, along one continuous curved path without intermediate stops.
This describes the wrist path. Elbow width stays controlled through the raise
and release; the newest READY/held refinement moves elbows farther forward
and moderately away from the torso, superseding the earlier tight tuck.
Forearm bending provides the lift.
The newest TP wrist correction keeps each Hand joint in its native neutral
rotation through the entire main clip and held loop: add no flexion, sideways
fold or axial wrist twist. Forearm rotation carries the palm turn. FP retains
its existing authored wrist motion.
The palm turn follows elbow bending rather than turning the lowered hands
inward immediately. TP release drives the hands down/out to hip level.
TP gathers closely against the chest. The newest refinement reduces READY's
authored forward reach15.5→12.5 units and raises its target3 units (still at
chest level), bringing the preceding curve control back/up as well. READY/held
elbows move farther forward with visible space beside the torso; their plane
blends from the relaxed start into this pose and returns early in the downstroke
to avoid an excessive transient spread. Release timing retains its owner.
TP wrists sit0.75 unit farther apart on each side to retain finger clearance
with the new forearm angle; their forward/height targets stay unchanged.
The TP ritual hold uses a4deg motion slice to keep that forward elbow posture
through its drift; whole-arm, forearm-roll and finger motion continue.
The latest correction keeps positive elbow space throughout the main clip,
including the middle of the raise and the transition into the downstroke.
Extend the existing two-bone IK with a TP-Fire-only lateral floor of0.24 upper
arm length: when needed, move the elbow around its IK circle to the closest
allowed plane, preserving arm lengths and the wrist target. Other clips use
the unchanged default solver. Independent native-frame FK must retain outward
elbow spacing above0.20 and below0.36 upper arm length across interpolated
main poses; READY/held forward and spacing checks remain.
The user's newer FP refinement leaves the wrists farther
apart around the central glow (about18.75 units at READY).
Both keep cupped fingers and READY/held palms facing the caster. Interpolate
the palm frame along its shortest quaternion arc, avoiding a forearm-twist
snap during the raise; the shared socket follows that continuous turn. The
paired finger hold uses the same reduced curl swing as Self cups to retain
inter-hand space; whole-arm motion continues. FP keeps the hands/energy visible.
The shared center socket follows the same animation. Existing2.0s preparation,
READY freeze,0.27 KF-second downstroke to release, marker-gated one explosion,
movement unlock and payment remain. No root/leg/torso/camera track or external
asset is added. Numerical balance and save schema retain their values.
Focused model/asset checks and isolated native presentation are recorded in
[known issues](../KNOWN_ISSUES.md#grounded-fire-storm-ritual--2026-11-07).

## Destruction channels omit the start burst — 2026-11-07

DECIDED / IMPLEMENTED: screenshot162 shows a golden/orange body flash at the
start of Lightning Ray, separate from its hand particles. Disable the common
school cast-static burst for all eight Destruction channels: the three Novice
streams, three Expert streams and Frost/Lightning Storm. Their generated
profiles set `castBurst=false`; the common VFX owner honors it both at committed
`release` and at a direct non-preparing `start`. Hand/center/FP-core particles
continue through preparation, activation and held channels. Other schools'
channels and release spells retain their existing burst policy. This narrows
the earlier committed-release/activation burst rule for Destruction channels.
Three Lua syntax checks and four focused VFX/provider/prepared/staff models
TESTED, including both entry points for all eight profiles and unaffected
Firebolt/Absorb controls. Native appearance of the correction UNTESTED.

## Light and Frost casting palettes — 2026-11-07

DECIDED / IMPLEMENTED: the user's newer direction replaces the earlier icy
Light experiment. `requiem_alt_light` and `requiem_alt_light_target` now use
`vfxEffectId='restorehealth'`, matching healing spells. All seven implemented
Frost spells share Frost Cloak's `frostshield` casting palette: Icewind, Icy
Shard, Icesphere, Frost Cloak, Icy Lance, Ice Shock and Frost Storm. The common
stream/projectile/Adept profile generators select the Cloak's visual source
for Frost; delivery keeps its own elemental definitions. The existing owner
applies each palette to readied palms, preparation/READY, normal/empowered
channels, FP cores and enabled committed cast bursts. Gesture, offsets, gameplay
and active white Light wisp retain their owners. One syntax check, five
focused models and the seven-profile audit TESTED; native visual acceptance
UNTESTED. A separate pre-existing stream-visual fixture failure is recorded
in [known issues](../KNOWN_ISSUES.md#light-and-frost-casting-palettes--2026-11-07).
[Light contract](MAGIC.md#apprentice-alteration-light).

## Palm-to-glow clearance — 2026-11-07

DECIDED / IMPLEMENTED: the user asks for more distance from the palm so the
particles do not pass through fingers. Increase shared
`magicCasting.handParticles.palmNormal` from3 to8; forward8, core view-depth3,
size, timing and continuous particle/core owners retain their values. Rebuild
both native glows, both foreground cores, and all five owned socket fragments/
KF socket curves. Ordinary left/right, dual idle and empowered gathering/hold
use the same offset. Only the attachment changes; original arm/finger tracks,
text keys and entire projectile emitter metadata remain identical.

TESTED: one Lua syntax target and two focused owner/muzzle models; foreground
asset/mask checks and four native NIF loads. Independent gap checks38,700
READY/held hand samples across all five rigs, minimum emitter-to-finger segment
distance3.6819 units versus3.1 required by circular bright-core radius2.5 with
4% breath plus a0.5 finger proxy. Independent423,440 socket samples pass with
maximum0.01709 unit midpoint/gather error and retained original arm/marker data.
Private OpenMW0.51 Robert's shock Self and stock Khajiit aimed fire probes
inspect normal/empowered holds, right hand, turns and cancel. Reproducible asset
builds pass. Evidence: `/tmp/requiem-glow-gap-20261107/`.

UNTESTED: user full-profile appearance acceptance, arbitrary gloves/skins,
all transitions and actual release/muzzle-to-glow alignment after this spacing
change. The segment test covers the bright core, not every loose particle or
arbitrary skin thickness. No spell/payment/input/balance/source/save/locale/
registration change; no migration. Full restart refreshes baked resources.

## First-person palm-core visibility — 2026-11-07

DECIDED / IMPLEMENTED. Screenshot160 confirms that the previous wrist-to-finger
shift(5→8) did not solve front/back visibility: fingers still silhouette the
whole glow. The user considers moving hands but confirms the outcome is what
matters: magic must look held in the palms. The foreground patch preserved all five KFs byte for byte; the later spacing
change above rebuilds only their socket tracks and retains arm/finger motion.

Controlled native probes compare the identical frozen Self-channel pose with
reverse/across offsets,20/40% camera-ray retreat, local-space flags and depth
changes on native particle nodes. These do not remove FP hand occlusion.
A separate billboard geometry core with depth writes does; without an alpha-
safe texture its black additive corners also hide fingers. Use a small own
billboard core with explicit depth test/write and an alpha test that discards
those corners. It lives in the same shared VFX owner alongside the unchanged
native particles, so their motion/trails continue. It is not a world respawn,
HUD image, new spell transport or animated hand replacement.
[OpenMW FP depth pass](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwrender/npcanimation.cpp) /
[NIF depth/alpha and texture overrides](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/components/nifosg/nifloader.cpp).

Two owned NIFs cover attached hand and existing empowered center socket. Their
small camera-facing quad uses the same native particle colour through a root
texture override.35 pinned vanilla BC2/DXT3 textures are decoded at build time
into owned RGBA textures; alpha is native alpha multiplied by peak RGB. Black
texels therefore never write depth over fingers. Alpha-weighted mip colours
avoid black fringes. A continuous1.6s scale breath(4%) keeps the core alive
through frozen READY; native particle systems and their clocks stay intact.

`casting_vfx.addHand` maintains the matching private core ID only for the
player's first-person view. Idle dual palms, ordinary selected hand and the
empowered center share start/hold/adoption/recovery/stop. Core IDs deduplicate
across local-script caches, survive update reassertions and clear with their
parent VFX. Third-person and NPC presentation retain native particles only;
NPC contexts never import camera. Unknown/custom texture basenames retain
native VFX without a generated core. Source hashes/map live in the builder's
manifest and generated `casting_core_textures.lua`; installed assets stay read-only.

Central `magicCasting.handParticles.foreground`: enabled, two model paths,
`depth=3`, `radius=2.5`, `alphaCutoff=8`, `period=1.6`, `breathScale=0.04`.
All are visual; no costs, input, hand choice, timing, equipment, projectile
origin, saves, registration or RU/EN wording changes. No legacy migration.
Restart OpenMW to refresh cached script/models/textures.

TESTED: four Lua syntax targets and12 focused models, including600-tick
same-instance cores, FP/TP transitions, both/right hand, cancellation, unknown
textures and NPC isolation; BC2 reference block/coverage,35 masks with no black
depth texels and visible cores, reproducible models/textures/map, native loading
of both NIFs, package registration and unchanged five KFs. Private OpenMW0.51
Robert's male dark elf shock Self channel visibly puts the bright core before
fingers and keeps trails during~0.9rad turns; stock female Khajiit aimed fire
checks right-hand colour, empowered hold and TP cleanup. The native probe has
no real spell effects. Evidence: `/tmp/requiem-palm-depth-20261107/`.

UNTESTED: user appearance acceptance in the full profile; all poses/textures/
gloves/FOV/pitch/renderer settings and full gameplay camera/channel/source
transitions. Foreground textures are baked from vanilla, not from installed
texture replacers; new custom particle textures need the common asset map.
The prior position checks below do not establish correct FP occlusion.

## Readied palms and empowered gathering — 2026-11-06

UPDATED2026-11-07 / DECIDED / IMPLEMENTED. Spell stance with a selected spell
shows a loop at each palm before pressing cast. Selection changes replace the
texture; leaving stance/access clears idle loops. Ordinary preparation keeps
only the common-policy hand, including right-hand Bound materialization.
Empowerment removes the right idle loop and gathers one left seed into a center
between both palms during the first half of its actual preparation. The center
follows windup, READY holding motion and an empowered active channel.

The user's screenshot159 and turn/idle report confirmed two defects in the
first implementation: the palm core sat too close to the wrist, and repeated
world VFX remove/spawn reset the particle simulation, causing static/switching
images and unnatural turns. Replace that renderer; do not tune its refresh rate.

`casting_vfx` now attaches one persistent actor VFX to the owned
`Bip01 L Requiem Cast` socket below the actual left Hand. Five small BONE-marked
`requiem_casting_socket.nif` extensions use the same supported injection scheme
as the existing offhand-throw socket; installed skeletons/mods stay read-only.
[Supported skeleton extensions](https://openmw.readthedocs.io/en/openmw-0.51.0/reference/modding/extended.html#skeleton-extensions).
One extra position/identity-rotation track in each own casting KF carries the
socket. Ordinary clips keep its palm offset. Two-hand windup smoothsteps toward
the actual two-palm midpoint; two-hand holding loops follow that midpoint.
Sampling the original encoded arm rotations at120Hz bounds local interpolation
error. The main/held arm state owns its clock, speed and freeze/resume. No
separate VFX motion clock, coordinate messages or per-frame emitter recreation.
The attached particle simulation keeps evolving while the cast pose is frozen,
so actor/camera turns produce ordinary native particle motion/trails.

The shared owner keeps one private center ID through READY and channel adoption
across script caches. Reassertion deduplicates that ID, restoring it only after
an external/renderer clear. Cancel/selection/load/inactive uses existing cleanup.
Idle and ordinary palm IDs remain attached to their actual hands. SFP native
equip/unequip CastStart veto, release-only body burst, popups-off defaults and
separate active buffs retain their contracts. No spell, cost/noise/XP, input,
preparation/release timing, equipment/hand permissions or gameplay balance change.

The owned palm model's four child emitter/particle offsets are now(8,8,0).
The latest spacing request increases normal3→8; the earlier forward5→8
refinement remains.
The center model stays at zero; its socket provides the offset/midpoint.
Central `magicCasting.handParticles` keeps both model paths/readiedEnabled;
`palmForward=8`, `palmNormal=8`, `centerBone='Bip01 L Requiem Cast'`,
`gatherFraction=0.5`. These offsets/timing are baked: rebuild glows and casting
assets after edits. Remove former world refresh/stale/gather-time settings and
the GLOBAL adapter/registration. Remove its unused full-pose/readied export and
sampler; original projectile emitter metadata is byte-identical to before it.
No save schema/legacy migration; full OpenMW restart loads the five new bones.

TESTED: actual-owner/consumer models verify one live center through600 update/
maintain ticks and cross-context channel adoption, recovery after external
clear, cleanup and foreign-effect isolation. Native loaders accept the two glow
models and five fragments. Independent FK checks423,440 dense socket samples
(maximum0.013799 unit error), retained original arm/finger tracks/text keys and
38,250 held projectile sockets (maximum0.000278 unit); all five-rig animation
invariants pass. Private OpenMW0.51 Robert's male dark elf Self and stock female
Khajiit aimed probes show continuous empowered READY particles during actual
~0.9rad turns, ordinary left/right placement and cancellation. An additional Self-channel probe uses
native lightningshield particles matching screenshot159 and confirms the core
inside the finger span plus continuous turning trails. Evidence is
local/ephemeral under `/tmp/requiem-continuous-glow-20261106/` and the earlier
native probe directory. This is visual presentation, not real spell gameplay.

UNTESTED: user appearance acceptance; full-profile FP idle/equip transitions,
all particle textures, gloves/body replacers, armed right-hand cases, extreme
camera/pitch and NPC/paid-source/channel gameplay combinations. Prior static
Nov6 capture checks did not establish temporal particle quality.

## Casting readiness feedback — 2026-11-06

DECIDED / IMPLEMENTED: `showSpellReadyMessage=false` and
`showPowerReadyMessage=false` suppress normal/empowered/Quick/legacy readiness
popups. Matching RU/EN optional developer strings remain. Early hand particles
and release-only body bursts retain the shared owner; the later request above
adds dual readied glows and replaces empowered hand loops with one moving center.


## Held finger motion — 2026-11-06

DECIDED / IMPLEMENTED; scoped asset/model/native checks TESTED; user visual
acceptance UNTESTED. The latest user reference, `IMG_0938.mov` (4.60s), shows
coupled forearm/palm drift with fingers shaping the held energy. Use its first
roughly3s of holding as a motion reference; its final flash/thrust belongs to
release. This supersedes the former fixed-arm, sharp1.8s finger impulses.
The motion is Requiem-authored from vanilla proportions; no Skyrim assets.

All five gesture families now have80 whole-arm hold loops per rig, appended
after the existing80 release/channel clips and three support poses. Ordinary
release spells hold around READY0.65; channels move around their working pose
at READY0.92. Ordinary hand choice, right-hand Bound materialization and
empowered-only two-hand policy remain authoritative. `rightweapon` now gets
arm drift too, with its local Hand/finger grip fixed.

The2.8s loop smoothly blends from READY toward a nearby existing IK pose
(+0.10s of release art, -0.10s of channel art), then returns. Bound the joint
blend to12° and share its gain across left weapon-stance variants. Add a
small forearm-axis turn on a smooth offset arc (5° coefficient), not wrist
axial twisting. Clavicles/shoulders and inactive arms stay fixed. The common
wrist limiter retains40°/15° Self and80°/25° aimed/Ward swing bounds. Its
extraction from the existing IK changes no original pose results.

The same sine-squared envelope drives free finger flexion, with small digit/
side differences:16/12/8° authored phalange amplitudes,1° thumb phalanges,
compact empowered Self preparation scale0.45. Thumb roots/opposition remain
fixed. Release preparation opens/retightens its cup; channel fingers curl/
relax their working pose. Ends match the original READY pose with flat
velocity. Author85 keys over the loop; no release/effect/VFX/audio text keys.

The existing `cast_animation.holdFingers` lease now presents the whole arm.
The main casting clock stays frozen and resumes through its existing owner.
Use Block priority with arm-only masks; preserve the unmasked LowerBody=
WeaponLowerBody identity tag and lexically earlier `_hold_` prefix so the
cosmetic state coexists with the main cast. Legs/torso/neck/camera remain
native, and Knockdown still outranks the hold. See [native priority/lane
selection](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwrender/animation.cpp).
Player/NPC prepared owners, ordinary channels, paid staves and actor Ward/
Mirror share this helper. Release/cancel/load/inactive/Flight cleanup retains
its existing lease checks. No separate gameplay controller or schedule.

Moving channel palms require moving sockets. Export85 FK palm frames per
held hand into the existing emitter data: signed32 positions at1/4096 unit,
signed16 forward/normal bases at1/32767,24 bytes per frame. The shared portable
codec decodes/caches only a hand actually used for emission. Muzzle lookup
uses the cosmetic clock solely for socket interpolation and the actual held
hand(s)/midpoint; spell release/payment/effects keep their original authority.
Original80+3 keys/curves and all original base-emission frames are retained.

The existing `magicCasting.channelAnimation.fingerIdle` visual switch/count
controls the extended hold too (name retained). No numeric balance/config,
locale, registration, save schema, old-save migration or external dependency
changes. Transient leases clear on current load. Restart OpenMW for new KFs.

TESTED: all-five anatomy/grip/inactive lanes/flat seams/whole-arm travel and
smooth adjacent keys;85-key empowered Self thumb clearance over1.5 units;
deterministic generation/native KF parsing and original80+3/base-emitter
retention. The common IK/wrist extraction matches2,880 previous pose/limit
combinations exactly. Independent FK validates38,250 lazy packed palm samples
with max socket error0.000278 unit. Existing1,200 stance checks plus1,000
held samples pass: moving FP stance error stays below0.25 unit, TP below1.5.
Three Lua syntax targets and24 focused consumers cover rightweapon holds,
same-state resume, player/NPC/staff/reset/Flight and moving ordinary/both-hand
muzzles. Grounded OpenMW0.51 Robert's male dark elf and stock female Khajiit
checks cover Self-both READY, Ward-both terminal pose, armed left/right and
ordinary active Ward, wrap and release, retaining main clocks/body lanes.

UNTESTED: user's likeness/style approval, all body/glove replacers, moving/
sneaking/swimming/extreme-pitch/camera transitions and new TP presentation,
native NPC/staff gameplay and combat projectile acceptance. Native probes
use the real player presentation owner in a private scene, not full combat.


## Armed left-hand placement — 2026-11-06

DECIDED / IMPLEMENTED; scoped asset/model/native presentation checks TESTED;
user visual acceptance UNTESTED. The same left clip appeared closer to the
centre with a drawn weapon because native weapon stances rotate the retained
Neck/torso parents differently from Spell stance. Extend the existing builder
and hand resolver with four derived left variants: `left1h`, `left2c`, `left2w`
and `leftcrossbow`. One-hand and thrown weapons use `left1h`, close two-hand
melee uses `left2c`, and wide blunt weapons and spears use `left2w`. Since
2026-12-01 a drawn bow occupies the left hand and an ordinary cast uses the
free right hand. The bow’s own binding is an explicit left-hand cast.
[Left-hand bow animations](COMBAT.md#left-hand-bow-animations--2026-12-01).
The other stance variants follow the native
[OpenMW0.51 weapon groups](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/weapontype.cpp)
and [idle fallback](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/character.cpp#L558).

Derive the correction from authenticated original parent frames and FP eye
attachments, then solve the same authored wrist target/palm orientation through
the existing arm IK. The shoulder stays attached, native lengths/wrist bounds
remain, and finger curves are reused. Stance variants inherit every future
gesture edit from the common authoring. Actual stance, weapon identity/socket,
native torso/camera/movement and supporting-arm ownership remain authoritative.
No extra torso lease or gameplay controller. Logical hand choice, right-hand
Bound materialization, shield/torch-right and empowered-both rules stay intact.

Append40 derived release/channel clips after the original40 on each of five
rigs:80 clips plus three supporting poses. Original clips retain their absolute
markers/curves; support poses retain relative timing/motion at later offsets.
Regenerate matching muzzle frames, including an explicit female rig; active
stance variants win emission lookup even if equipment changes during a held
pose. No balance, costs, permissions, preparation/input timing, VFX authority,
locale, registration, save schema or external dependency edits. Restart OpenMW.

TESTED: all-five asset/anatomy/continuity, deterministic build/native KF parsing,
original-clip/support/finger retention and independent native-parent FK. Across
1,200 sampled poses, FP wrist error is below0.001 unit with orientation error
below0.002 degrees; TP head-relative position stays below1 unit and palm error
below12 degrees where retained reach/wrist bounds constrain the fit. This is
reference-stance calibration, not a claim of identical world placement under
every moving parent. Four Lua syntax targets and23 focused consumer models pass.
Grounded actual-owner OpenMW0.51 Robert's male dark elf/stock female Khajiit
checks cover Ward with six weapon kinds in FP, selected TP holds, ordinary Self
READY and aimed terminal poses. Native lane logs retain the weapon stance and
aside. All bodies/gloves, moving/sneaking/swimming/extreme-pitch/camera-switch
transitions and replacement parent animations remain UNTESTED.

[Previously armed](../assets/casting/stance_before_weapon_fp.jpg),
[ordinary Ward](../assets/casting/stance_spell_ward_fp.jpg),
[armed Ward](../assets/casting/stance_weapon_ward_fp.jpg),
[two-hand close](../assets/casting/stance_close_ward_fp.jpg),
[two-hand wide](../assets/casting/stance_wide_ward_fp.jpg),
[crossbow](../assets/casting/stance_crossbow_ward_fp.jpg),
[ordinary Self](../assets/casting/stance_spell_self_fp.jpg),
[armed Self](../assets/casting/stance_weapon_self_fp.jpg),
[armed aimed](../assets/casting/stance_weapon_aimed_fp.jpg),
[stock Khajiit](../assets/casting/stance_stock_wide_fp.jpg).

## Direct empowered Ward raise — 2026-11-06

DECIDED / IMPLEMENTED; scoped asset/model/native presentation checks TESTED;
user visual acceptance UNTESTED. The user rejects the hands gathering near
the centre and then jumping outward during empowered Ward preparation. Two-hand
Ward arms now interpolate directly from rest to the existing working pose over
0–0.92, with reach and palm turn sharing that stroke. Omit both intermediate
arm targets while retaining finger closure/opening, terminal pose, recovery and
all marker timing. The matching release/channel art variants share this path;
channels still reach terminal READY0.92 at their existing preparation deadline.
The common Ward/Mirror family inherits the correction; ordinary one-hand casts
and every other family remain unchanged.

Rebuild five KFs and regenerate only the affected Ward-both READY palm frames.
Release emission frames remain identical. No runtime owner, gameplay balance,
preparation duration, protection activation/payment, particles, camera/body
ownership, save schema, localization or external dependency changes.

TESTED: all-five anatomy/grip/continuity, reproducibility/native KF parsing and
scoped retention. At93 samples per hand/style/rig require monotonic progress and
under0.25-unit deviation from the rest→working wrist segment; the former path
deviates8.89 units, the corrected path under0.004. For maintained Ward-both art,
validate full raise travel over6 units instead of demanding a separate6-unit
READY→release thrust. Other release-stroke criteria stay intact. Generated Lua
syntax and four focused models pass (prepared owner, muzzle frames, actor Ward,
staff animation). Grounded actual-owner OpenMW0.51 presentation probes cover
windup0.22/0.45/0.65/0.80, terminal hold and intermediate/held TP on Robert's male
dark elf and stock female Khajiit. Full-profile combat, all bodies/gloves and
user acceptance remain UNTESTED. Fully restart OpenMW to reload the KFs.

[Previous preparation](../assets/casting/ward_direct_before065_fp.jpg),
[direct preparation](../assets/casting/ward_direct_after065_fp.jpg),
[earlier pose](../assets/casting/ward_direct_after045_fp.jpg),
[working pose](../assets/casting/ward_direct_active_fp.jpg),
[TP preparation](../assets/casting/ward_direct_after045_tp.jpg),
[TP hold](../assets/casting/ward_direct_active_tp.jpg),
[Khajiit TP hold](../assets/casting/ward_direct_stock_active_tp.jpg),
[stock Khajiit](../assets/casting/ward_direct_stock065_fp.jpg).

## Palm-side thumb opening — 2026-11-06

DECIDED / IMPLEMENTED; scoped asset/native presentation checks TESTED;
user visual acceptance UNTESTED. The next review finds the thumb apparently
oversized and opening below the palm. Native source-idle thumb translations
remain unchanged (float rounding below1e-5), with no scale keys: this is a pose
correction, not a resized body asset. FP's forced curl-plane frame added about
36 degrees of axial rotation to its base. Replace it with a minimal swing from
the native thumb frame and a gentler opposition direction; retain the35/28-degree
phalange bends and early inside-palm preparation. TP's reduced-joint READY pose
is retained. External body meshes remain read-only.

Remove the wristward release tuck and its extra phalange curl. Other digits
start opening at0.65; thumbs follow at0.73, lift along the palmar side at0.84
and reach their existing open endpoint at0.92. Thumb joints only extend during
release; the base and tip remain directed away from the wrist. Release and
channel share this path. The previous withdrawing arc below is superseded.
Unified arm reach/turn, wrist limits, other digits/families, all markers, final
working/recovery poses and byte-identical hand emission data are retained.

TESTED: all-five asset/anatomy/continuity and10,360 full-trajectory finger-pair
checks, deterministic build, native KF parser and thumb-only snapshot retention.
New regressions reject the previous set: FP prepared extra roll relative to the
neutral swing falls from about41 to7.5 degrees (bound10); release forbids a
wristward base/tip and any increase of phalange curl. Source-idle lengths and
absence of scaling checked separately. Grounded actual-owner OpenMW0.51 Robert's
male dark elf and stock female Khajiit probes inspect READY FP/TP, slowed release
0.68/0.72/0.76/0.80/0.86/0.92, intermediate TP release and terminal channel.
These establish selected native presentation, not anatomical/skin correctness
for every body or glove. User acceptance/full-profile combat remain UNTESTED.
No gameplay balance, runtime, locale, save schema or external edits. Restart
OpenMW fully before reviewing.

[Revised READY](../assets/casting/thumb_palmar_ready_fp.jpg),
[opening0.76](../assets/casting/thumb_palmar_release076_fp.jpg),
[opening0.80](../assets/casting/thumb_palmar_release080_fp.jpg),
[opening0.86](../assets/casting/thumb_palmar_release086_fp.jpg),
[previous opening](../assets/casting/thumb_palmar_before076_fp.jpg),
[stock Khajiit](../assets/casting/thumb_palmar_stock086_fp.jpg).

## Inward Self thumbs and unified preparation — 2026-11-06

DECIDED / IMPLEMENTED; scoped asset/model/native presentation checks TESTED;
user visual acceptance UNTESTED. Screenshots151–152 and subsequent feedback
reject the exterior thumb bend and the arm reach followed by a separate palm
turn. The user now explicitly wants the thumb inside the other curled fingers;
this supersedes the exterior preparation prescribed by the two revisions below.

Refine the existing two-hand Self helper only. Curl the phalanges by0.10, carry
the base across the palm by0.24 and hold that opposed pose through READY0.65.
Use a palm-relative frame shared by human/beast rigs, with FP/TP proportions
for their different thumb segment layouts. FP bends35/28 degrees; TP's combined
joint bends55 degrees. During release, withdraw the thumb toward the palm before
fanning it out, reaching the existing open endpoint by0.90. This avoids sweeping
directly through the index. The common thumb helper used by Guard stays intact.

Two-hand Self arm reach, palm yaw/bank and wrist lean now share one smooth
rest→READY preparation stroke, omitting the separate arm-gather detour. Retain
the existing non-thumb finger closure, final READY arm pose, release/working
channel/recovery poses, marker timing and all other families/variants. Channels
pass the same revised preparation without stopping. All five KFs are rebuilt;
hand emission data remains byte-identical because its READY/release frames stay.

TESTED: five-rig anatomy/grip/continuity, deterministic build/native KF parsing,
scoped snapshot retention, three focused prepared/hand/muzzle models and one
generated-Lua syntax target. The previous set fails the new early-reach and
thumb-inside regressions. Validate early curl and READY bend, palm placement,
simultaneous early reach/turn and the complete0–0.92 thumb trajectory against
every other digit:10,360 finger-pair samples, minimum1.569 native units, bound1.5.
This joint-centre proxy is not a skin collision solver. Grounded actual-owner
OpenMW0.51 probes on Robert's male dark elf and stock female Khajiit cover early
windup0.10/0.22/0.45, READY FP/TP, slowed release0.72/0.80/0.92 and terminal
channel; Robert's TP also covers intermediate windup/release. Full-profile
combat and every body/glove combination remain UNTESTED. No runtime, gameplay
balance, locale, save schema or external dependency edits. Fully restart OpenMW.

[Previous READY](../assets/casting/thumb_bent_ready_fp.jpg),
[inward READY](../assets/casting/thumb_inward_ready_fp.jpg),
[mid preparation](../assets/casting/thumb_inward_windup_fp.jpg),
[early opening](../assets/casting/thumb_inward_release_fp.jpg),
[later opening](../assets/casting/thumb_inward_opening_fp.jpg),
[TP](../assets/casting/thumb_inward_ready_tp.jpg),
[stock Khajiit](../assets/casting/thumb_inward_stock_fp.jpg).

## Curved empowered Self thumbs — 2026-11-05

DECIDED / IMPLEMENTED; scoped asset/native presentation checks TESTED;
user visual acceptance UNTESTED. Screenshot149 shows the preceding clearance
correction leaving the prepared thumbs too straight. Refine only the existing
two-hand Self thumb helper: tilt the exterior base farther along the palm and
curl its phalanges softly. The prepared bend is about30 degrees on all rigs,
plus24 degrees at the additional FP joint. Keep the earlier smooth opening
to0.80, with the terminal release/active-channel pose and recovery retained.
Ordinary Self, other digits, arm/wrist motion, hand origins and other families
are identical to the preceding assets. The generic thumb helper shared with
Guard is unchanged.

TESTED: all-five asset/anatomy/grip/continuity checks, deterministic generation,
native KF parsing and scoped snapshot retention. READY thumb bends must be
22–40 degrees; the preceding21/17-degree phalanges fail that bound. The existing
1320-sample thumb/index clearance regression still passes, minimum1.570 native
units. This joint-centre proxy does not prove skinned clearance for every mesh.
The old inward-pointing thumb-root check remains for ordinary one-hand Self;
two-hand Self instead validates whole-digit curvature and exterior clearance.
Generated emission data is byte-identical. Grounded OpenMW0.51 actual-owner
probes cover READY FP/TP, slowed release0.72/0.80/0.92 and terminal channel on
Robert's male dark elf and stock female Khajiit. Full-profile combat and all
body/glove combinations remain UNTESTED. No runtime, gameplay balance, locale,
save or external asset changes. Fully restart OpenMW to reload KFs.

[Previous READY](../assets/casting/thumb_clear_ready_fp.jpg),
[curved READY](../assets/casting/thumb_bent_ready_fp.jpg),
[opening](../assets/casting/thumb_bent_release_fp.jpg),
[TP](../assets/casting/thumb_bent_ready_tp.jpg),
[stock Khajiit](../assets/casting/thumb_bent_stock_fp.jpg).

## Thumb clearance and aimed creature summons — 2026-11-05

DECIDED / IMPLEMENTED; scoped asset/model/native presentation checks TESTED;
user visual acceptance and full-profile combat UNTESTED. The user reports
empowered Self thumbs passing through the index fingers on button-up, and
replaces the separate creature-summoning gesture with the aimed cast.

Extend the existing thumb authoring only for two-hand Self. Its metacarpal and
phalanges now rest outside the curled index instead of underneath it. Ease the
thumbs open by clip time0.80 while the other digits finish unfolding at0.92.
READY remains0.65; release/active-channel thumb endpoints, recovery, wrists,
other fingers and other casting families retain their previous motion. The
generic thumb helper used by Guard and the remaining poses is unchanged.

The semantic `summon` animation profile now aliases `requiemcastaimed` in the
central config. All18 creature spells, their scroll/item sources and NPC casts
share the aimed hand policy and normal/empowered timelines. This is visual;
Conjuration placement, preparation, costs, duration and permissions keep their
existing owners. Remove the unused `summon` art family and its eight groups per
rig from the builder/KFs/emitter data. The own set now has five families and40
release/channel clips plus three supporting poses on each of five rigs.
Relative text-key timing is retained; absolute offsets move when the dead
groups are removed. Fully restart OpenMW to reload this asset set.

TESTED: five-rig reproducibility/native KF parsing and existing anatomy/grip/
continuity checks; two generated/config Lua syntax checks and10 focused models,
including all18 spell routes,32 Conjuration scrolls and charged-item sources.
Snapshot comparison verifies eight removed groups and identical retained motion
and relative markers except Self thumb preparation/early release. A new1320-sample
joint-centre proxy check requires thumb/index clearance over1.5 native units;
the preceding FP set reaches0.117, the corrected set stays above1.566. Its
terminal extension approximates one last-phalange length; it is not a skinned
mesh collision solver. Grounded OpenMW0.51 probes on Robert's male dark elf and
stock female Khajiit verify READY, slowed release samples0.72/0.80/0.92, TP,
active channel and normal/empowered summon routing through the actual owner.
No numerical gameplay balance, save schema, localization, registration or external
dependency change. Full body/replacer coverage remains UNTESTED.

[Old release](../assets/casting/thumb_before_release_fp.jpg),
[new READY](../assets/casting/thumb_clear_ready_fp.jpg),
[new release](../assets/casting/thumb_clear_release_fp.jpg),
[later opening](../assets/casting/thumb_clear_opening_fp.jpg),
[TP](../assets/casting/thumb_clear_ready_tp.jpg),
[stock Khajiit](../assets/casting/thumb_clear_stock_fp.jpg).
New summon: [normal READY](../assets/casting/summon_aimed_ready_fp.jpg),
[empowered READY](../assets/casting/summon_aimed_both_ready_fp.jpg),
[normal release](../assets/casting/summon_aimed_release_fp.jpg).

## Empowered preparation silhouettes — 2026-11-05

DECIDED / IMPLEMENTED; scoped asset/controller/native presentation checks
TESTED; user visual acceptance UNTESTED. User screenshots142–144 reject the
right aimed preparation palm and the upright rings formed by empowered Self
hands. Revisit Skyrim reference08 (`enb_2026-11-5_02-18-56_588.bmp`), whose
hands form oblique loose fists with diagonal forearms.

In the existing builder, turn only the aimed two-hand right preparation cup
15 degrees toward the caster (READY yaw75→90). Its left hand and working
release pose stay intact. Reauthor two-hand Self preparation: slightly wider
wrists and greater forward reach, outward/lower elbow planes, oblique inward
palms, a narrower finger fan and deeper individual phalange bends. At this
revision the thumbs kept their old opposition; the clearance revision above
supersedes that trajectory. The loose fists open on release without a
large wrist thrust. All five rigs share the revision; ordinary one-hand Self,
weapon grip, other families, supporting poses, start/end poses and all release/
recovery/active-channel key poses are retained. Channels pass the revised charge
pose and keep their existing terminal hold. Regenerate palm frames from the
actual KFs to preserve hand-matched projectile emission.

No input/timeline, gameplay permission, costs, balance, camera ownership,
particles, save schema, localization or external dependencies change. Existing
Self40/15-degree wrist-swing limits and zero axial wrist twist remain. Update
the compact Self release invariant to require wrist movement over2 units and
over45 degrees of intrinsic opening in every non-thumb digit; a wrist-only
6-unit minimum incorrectly demanded an oversized thrust for this reference.
Other release-stroke checks retain their6-unit minimum.

TESTED: five-rig asset bounds/continuity/grip invariants, deterministic generation,
native OpenMW KF parsing, generated-Lua syntax, actual prepared-controller and
hand-emission models. Snapshot comparison confirms unchanged unrelated clips,
aimed left arm, all markers/static transforms and release/recovery keys. Grounded
isolated OpenMW0.51 runs use an actually selected spell, native `idlespell`, the
shared preparation controller and verified arm owners. Inspect READY FP/TP,
release, active Self/aimed channels and downward-looking FP on Robert's male
dark elf and stock female Khajiit at60-degree FOV. These verify presentation;
full combat/race/body coverage and exact Skyrim likeness remain UNTESTED.

Compare [old Self preparation](../assets/casting/fist_before_self_ready_fp.jpg)
with [new Self preparation](../assets/casting/fist_after_self_ready_fp.jpg) and
[reference08](../assets/casting/reference_08_self_both_ready.jpg).
[Old aimed right palm](../assets/casting/fist_before_aimed_ready_fp.jpg),
[new aimed right palm](../assets/casting/fist_after_aimed_ready_fp.jpg),
[Self TP](../assets/casting/fist_after_self_ready_tp.jpg),
[Self looking down](../assets/casting/fist_after_self_ready_fp_down.jpg),
[stock Khajiit Self](../assets/casting/fist_stock_self_ready_fp.jpg),
[stock Khajiit aimed](../assets/casting/fist_stock_aimed_ready_fp.jpg).
Fully restart OpenMW to reload KFs before reviewing.

## Hand-matched projectile emission — 2026-11-05

DECIDED / IMPLEMENTED. The user's new request supersedes the older camera/
torso-centred launch origin for profiled flying spells. Ordinary casts emit
from the actual gesture's palm: free left, or right/right-with-weapon when the
left hand is occupied. Gameplay empowerment emits from the world-space midpoint
of its two palms. Animation and emission share the same equipment/stance policy
in `casting_hands.lua`; spell profiles still choose the gesture independently.
The active own arm group takes precedence if equipment changes during a held
pose. Existing release permissions, preparation, payment and damage are retained.

`build_casting_animation.py` exports palm frames at READY/release from the actual
five shipped arm clips. `casting_muzzle.lua` selects their hand/family/phase;
channel emission uses the terminal held pose, while NPC Quick can emit at its
existing READY stage. Arm clips still claim neither body nor camera lanes.
`casting_parent_pose.lua` reconstructs native lower-body/torso ancestors using
their independently exposed animation clocks. Compact generated vanilla reference
curves are lookups, not an animation owner. FP includes the native ordinary0.75
neck-pitch factor and Camera/Head attachment; beast FP unarmed groups override
human FP groups, with weapon groups falling through to the human source.
Female TP's partial idle/walk overrides likewise fall through for other groups.
Native race height/weight and reference scale are applied; FP uses uniform height.
No live bone-position getter or third-party patch is claimed.

`elemental_projectile_aim` supplies the same geometry to release bolts, generic
inert SFP carriers, projectile scrolls, paid streams/hitscan and NPC Target
delivery. FP uses the actual tracked attachment for the physical muzzle and the
inverse rendered view for reticle convergence. TP uses actor yaw/body pose and
actor aim, so camera orbit cannot move/reverse the shot. A safety ray to the hand
prevents spawning beyond nearby cover; invalid/backward aim fails before launch
under existing refund/source-consumption rules. Surface Light retains its narrow
FP eye-origin fallback against an adjacent wall. Staff-tip streams, throwing,
Touch/Self selection, reflected-return origins and unprofiled native transports
retain their existing owners. Custom creature rigs retain centred emission.

The new `magicCasting.projectiles.muzzle` config contains palmForward4,
palmNormal0, FP pitchFactor0.75, aimDistance72000 and zero FP/TP correction vectors.
The aim sampling distance is not a projectile travel cap. Remove obsolete fixed
stream hand offsets and bolt spawn-ahead35. Art curves, costs, speeds, spell
ranges, defenses, localization and save schema do not change.

TESTED:24 focused Lua consumer models,15 changed Lua syntax checks, deterministic
five-rig generation and asset invariants. Independent comparison of146502 native
key/midpoint samples bounds packed parent error to0.000585 world units and
0.003416 degrees per local curve. Isolated grounded OpenMW0.51 checks compare
world-origin markers with actual Hand-bone attachments for left, weapon-right
and empowered FP/TP poses on Robert's male dark elf and stock female Khajiit;
selected raised/lowered aim and walking poses are also sampled. These verify
presentation; an additional stock female high-elf walking probe verifies the
female parent-source clock/own arm lane.
This does not test full combat delivery/payment or every race/equipment transition.
Full-profile acceptance and custom skeleton/parent-animation compatibility remain
UNTESTED; recent native ranged-attack pitch decay and procedural turning need
additional native coverage. [Validation checklist](../KNOWN_ISSUES.md#hand-matched-projectile-emission--2026-11-05).

Diagnostic captures: [FP left](../assets/casting/muzzle_human_fp_left.jpg),
[FP weapon-right](../assets/casting/muzzle_human_fp_right.jpg),
[FP midpoint](../assets/casting/muzzle_human_fp_both.jpg),
[TP midpoint](../assets/casting/muzzle_human_tp_both.jpg),
[beast FP midpoint](../assets/casting/muzzle_beast_fp_both.jpg),
[beast TP midpoint](../assets/casting/muzzle_beast_tp_both.jpg),
[beast raised aim](../assets/casting/muzzle_beast_fp_up.jpg),
[female walking](../assets/casting/muzzle_female_tp_walking.jpg).
Green crosses attach to real Hand bones at the palm point; the thinner red
cross is the computed world origin. In one-hand poses it is covered by the
green marker; in two-hand poses it sits between them. These debug markers are
isolated QA resources and are not added to gameplay.

## Reference pose revision — 2026-11-05

DECIDED / IMPLEMENTED; scoped asset/native presentation checks TESTED, user
visual acceptance UNTESTED. User authorizes correcting the ten-frame audit.
Reauthor Self, aimed and Ward key poses in the existing five-rig builder.
Preparation cups an imagined volume; FP digits have distinct proximal/middle/
distal bends instead of one shared curl. Empowered Self gathers into a more
compact loose grip, then opens and separates its hands. TP samples the same
shape on its two native finger groups. Thumb opening is adjusted separately
to avoid an accidental thumb/index pinch in ordinary preparation.

Self hands turn obliquely toward the centre; the opening palm can partly face
the caster without becoming flat toward the camera. Its visual orientation is
independent of mechanical Self range and the outward Ward's hemisphere.
Retune wrist height, forward reach
and two-hand spacing; preserve a visible preparation-to-release stroke. Aimed
empowerment keeps the leading hand higher and turns the lower palm upward.
Empowered Ward keeps two oblique cups. Elbow poles follow hand direction, with
a stable lower plane for the supporting aimed hand through its roll/recovery.
Avoid locked full reach and the resulting rapid arm turn. Keep forearm pronation
and zero axial wrist twist. Free Self wrist bounds remain40/15 degrees;
aimed/Ward allow80/25 degrees of extension/lateral swing. All are asset geometry
limits, not gameplay balance. Weapon variants retain native local Hand/finger
grip; hand selection/empowerment permissions remain with the shared owner.

Only Self/aimed/Ward rotation tracks change. Bound/summon/ritual, supporting
poses, bone positions, text keys, masks and blending stay intact. Release
READY0.65/release0.92 and channel charge0.65/terminal READY0.92 remain; channel
poses share the revised curves and freeze only at their final key. No runtime
Lua, preparation/cost, VFX, balance, localization, save or dependency edits.

TESTED: all-five asset invariants, native KF loads and reproducibility;
before/after retained-group comparison. New invariants cover oblique Self and
paired Ward palms, a distinct supporting aimed palm, independent FP curls,
per-key wrist bounds and arm continuity (less than12 degrees per authored key).
Native OpenMW0.51: all ten FP stages inspected on male dark-elf Robert's and
stock bodies; selected TP poses and moving aimed stroke/recovery on Robert's.
The actual shared controller passes charge, adopts/holds the terminal pose
and recovers for normal/empowered Self, aimed and Ward channels. This tests
presentation only, not native effects/payment. Full sex/race/replacer, all
equipment transitions and user acceptance remain UNTESTED. Static Skyrim
frames still do not establish exact motion/timing likeness or calibrated FOV.

[Aimed comparison](../assets/casting/refined_aimed_comparison.jpg),
[Self comparison](../assets/casting/refined_self_comparison.jpg),
[Ward comparison](../assets/casting/refined_ward_comparison.jpg),
[TP sample](../assets/casting/refined_self_both_tp.jpg).
The numbered gallery below shows this earlier revision; the latest empowered
preparation is shown in the section above. Audit comparison sheets
remain frozen evidence of the earlier rejected poses.

## Reference fidelity audit — 2026-11-05

REVIEWED / KNOWN ISSUE at audit time; addressed by the revision above, with
subjective likeness still pending. This section describes the pre-revision set.
At the user's request, compare all ten original Skyrim
screenshots against ten fresh native OpenMW0.51 poses from the current assets
(male dark-elf Robert's, FP, exact READY/release keys and verified arm owners).
The current set follows the broad gesture categories but does **not** closely
match the reference silhouettes. Earlier asset/controller/load checks establish
structural correctness, not visual fidelity. The latest Self correction removes
a wrist fold without resolving this mismatch.

| Ref | Finding in current Requiem pose |
| --- | --- |
| 1 — empowered aimed release | Height asymmetry exists; the upper hand is too upright/flat and the lower hand lacks the reference's supporting cup. |
| 2 — aimed release, left | Broad outward gesture is recognisable; finger fan, wrist slant and arm silhouette still differ. |
| 3 — aimed preparation, left | Hand reads as a low, downward-curved claw instead of the reference's raised hand cupping an orb. |
| 4 — Self preparation, left | Palm faces the camera too squarely; the reference shows an oblique/side-on hand with different finger curl. |
| 5 — empowered aimed preparation | Hands gather and the right is higher, but form a roof-like pair rather than two complementary cups around a central volume. |
| 6 — Self release, left | Flat camera-facing palm replaces the reference's oblique hand and softer finger curvature. |
| 7 — Ward, left | Closest broad match: open outward hand; finger slant and forearm/framing still differ. |
| 8 — empowered Self preparation | Fingers are insufficiently curled and both hands are too parallel; the compact paired cups are missing. |
| 9 — empowered Self release | Major mismatch: two flat upright palms facing the camera instead of oblique, slightly curved hands framing the centre. |
| 10 — empowered Ward | Too flat and mirror-symmetric; reference hands are more oblique and retain a cup. |

The Self interpretation was too literal: "on Self" does not prescribe a palm
flat toward the camera. Future correction should match reference hand/forearm
orientation and individual finger curl while retaining natural wrists. Native
FP has five independent finger chains; the current builder gives non-thumb
fingers one shared curl value, losing much of the reference's finger shape.
TP's native skeleton has fewer finger groups; do not blame the FP mismatch on
that limitation. Preserve the hand-selection/empowerment and channel contracts.

[Aimed comparisons](../assets/casting/audit_aimed_comparison.jpg),
[Self comparisons](../assets/casting/audit_self_comparison.jpg),
[Ward comparisons](../assets/casting/audit_ward_comparison.jpg) retain full frames
with aspect-preserving scaling. FOV/body proportions are not calibrated to
Skyrim, so screen coordinates/size are qualitative and no percentage match is
claimed. Static screenshots cannot establish matching motion paths or timing;
those remain UNTESTED against a moving Skyrim reference. Existing channel
charge/stroke/terminal-hold logic follows the user's described sequence, but
inherits the same visual pose mismatch. This is an audit only: animation,
runtime, balance and save data are unchanged; visual corrections NOT IMPLEMENTED.

## Natural Self wrists — 2026-11-05

IMPLEMENTED / scoped asset and native presentation checks TESTED; user visual
acceptance UNTESTED; reference fidelity is a KNOWN ISSUE above. User rejects the ordinary/empowered Self hand rotation
(screenshot141). The prior zero-axial-twist fix did not prevent a sideways
wrist fold: the elbow stayed too far outside an upright inward-facing palm.
The old endpoint-only total-bend assertion missed it.

Move Self wrists slightly forward/lower, put free-arm elbows below the hands,
and let the inward palm cue yield to anatomical wrist swing throughout the
curve. Relative to native relaxed Hand, authored free Self keys allow at most
40 degrees of flexion/extension and15 degrees of lateral deviation. These are
asset geometry limits, not gameplay balance values. Keep forearm pronation,
zero residual axial Hand twist, thumb opposition and weapon grip. Both release
and channel Self clips use the corrected motion; other families and supporting
poses are unchanged. The weapon-grip Self variant follows the revised wrist
path while retaining its native local Hand/finger grip.

TESTED: all-five asset invariants now check both anatomical bend components
at every free Self key. Reproducible generation, five native KF loads and
before/after comparison pass: only Self UpperArm/Forearm/Hand rotations change;
positions, fingers, text keys, other families and support poses stay intact.
The largest adjacent Self arm-key rotation is below3.5 degrees at60Hz.
Isolated OpenMW0.51 checks on male dark-elf Robert's and standard bodies cover
FP normal/empowered READY/release, right-hand release, moving intermediate
Self/channel strokes, and TP normal/empowered release. Robert's TP also checks
the early movement that is below the FP camera. No runtime Lua, timing,
payment, VFX, hand permissions, localization, balance or save-schema change;
external dependencies remain read-only. Full sex/race/replacer, every camera
angle and user acceptance remain UNTESTED.
[Status and captures](../KNOWN_ISSUES.md#natural-self-wrists--2026-11-05).

## Skyrim reference gestures and channel stroke — 2026-11-05

DECIDED / IMPLEMENTED. User supplies ten Skyrim frames. Own authored motion
now gathers into a cupped hand rather than a tight fist. Aimed release opens
forward; Self turns the palm inward and raises it. Empowered hands gather
closer around the centre with a safe gap; aimed release staggers the two hands
in height/reach and opens the lower right hand forward. Self uses two inward
palms; Ward uses open forward/inward palms with a mild two-hand cup. Individual
visual families, bound-right selection, weapon grip and supporting-arm rules
remain with their existing resolver. The art stays Requiem-authored from vanilla
skeleton proportions; no Skyrim animation data or dependency assets are imported.

Channel motion shares the same charge and stroke curves as the corresponding
release gesture. Ordinary READY0.65 remains compact and waits for button-up;
release0.92 remains the actual release marker. A channel has charge0.65 and
terminal READY0.92: it passes charge with nonzero speed, then freezes the fully
extended/raised pose while held. Its later release key is0.94, or1.02 for
two-hand/ritual clips; the pose stays fixed through that key. Stop remains1.6.
Normal channel windup fits the whole movement to its existing preparation time,
including short casts; no initial-speed cap may prevent reaching the endpoint.
Empowered channels use the same existing continuous timeline and provider
adoption. Existing providers own activation, payment and upkeep. No preparatory
particles are added from the visual references.

Provider entry, camera fallback and lost-pose reassertion now start exactly at
the terminal ready key. Remove obsolete fractional visual settings
`channelAnimation.holdStartPoint` and `preparationTiming.readyHoldPoint`.
Per-spell preparation/cost/permission values, current-save cleanup, arm-only
ownership, thumb opposition and zero axial wrist twist remain intact.
Previous fist/charge0.65-terminal channel captures below are historical.

TESTED:43 scoped Lua consumers, focused follow-up channel/watchdog tests,2
runtime syntax targets, all-five native KF loads and reproducible generation.
Asset invariants compare channel charge with release READY, channel terminal
with release stroke, stable terminal holds, wrist separation throughout both-hand
motion, thumb opposition, bounded Self wrist bend and zero axial wrist twist.
Native OpenMW0.51: ten corresponding FP poses on Robert's; selected FP/TP
poses on Robert's and vanilla male dark elf. The actual shared player animation
controller passes charge, adopts the terminal hold and recovers for normal and
empowered aimed/Self/Ward channels. This isolated check exercises presentation,
not native gameplay effects/payment. Consumer models cover those owners.
Full sex/race/replacer/extreme-pitch/long-stall and user acceptance UNTESTED.

The native FP set follows the supplied numbering. All ten captures now show
the [reference pose revision](#reference-pose-revision--2026-11-05);
the earlier inward-palm pass was rejected by the user.

| Reference | Requiem capture |
| --- | --- |
| 1. Empowered aimed release | [Two-hand stroke](../assets/casting/reference_01_aimed_both.jpg) |
| 2. Aimed release, left hand | [Forward palm](../assets/casting/reference_02_aimed_left.jpg) |
| 3. Aimed preparation, left hand | [Cupped charge](../assets/casting/reference_03_aimed_ready.jpg) |
| 4. Self preparation, left hand | [Oblique cup](../assets/casting/reference_04_self_ready.jpg) |
| 5. Empowered aimed preparation | [Gathered hands](../assets/casting/reference_05_aimed_both_ready.jpg) |
| 6. Self release, left hand | [Oblique opening](../assets/casting/reference_06_self_release.jpg) |
| 7. Ward, left hand | [Open Ward](../assets/casting/reference_07_ward_left.jpg) |
| 8. Empowered Self preparation | [Compact paired grip](../assets/casting/reference_08_self_both_ready.jpg) |
| 9. Empowered Self release | [Two oblique hands](../assets/casting/reference_09_self_both.jpg) |
| 10. Empowered Ward | [Two Ward palms](../assets/casting/reference_10_ward_both.jpg) |

## Forearm pronation and smooth-body wrists — 2026-11-05

IMPLEMENTED / scoped asset and native pose checks TESTED; user acceptance
pending. Screenshot140 with Robert's Bodies exposes axial wrist pinching in
the open casting hand. The shared arm solver transfers palm roll from Hand
to forearm pronation around its long axis. Elbow/wrist positions and authored
world-space palm orientation remain fixed. Apply it to free casting arms in
all five rigs; weapon-grip variants and supporting poses retain their existing
solver. Only Forearm/Hand rotation tracks change. Fingers, timings and gameplay
owners are unchanged. Robert's files/records remain read-only.

Asset tests check zero residual axial wrist twist relative to the relaxed
native hand at every authored free-arm key. Existing grip/thumb/bend/endpoint
invariants, deterministic generation and five native resource loads pass.
Before/after FK comparison confirms fixed palm paths/orientations and unchanged
other tracks/text keys. Isolated native OpenMW0.51 posed frames cover dark-elf
male Robert's and vanilla bodies: FP one/two-hand Ward, Self READY/stroke,
aimed stroke and TP two-hand Ward. Final camera-switch poses are checked for
actual arm-group ownership. Full female/race/body-replacer and live-transition
acceptance remains UNTESTED. [Status and captures](../KNOWN_ISSUES.md#smooth-body-casting-wrists--2026-11-05).

## Thumb pose correction — 2026-11-05

IMPLEMENTED / scoped asset checks and native cases TESTED; user acceptance
pending. Screenshot139 shows Mirror's thumb pressed against the palm edge.
Author thumb opposition in the hand plane with a mild phalange bend, mirrored
for both hands. Thumb spread follows the open gesture; a charged curled hand
tucks it in. Correct the builder/test FK parent chain for the FP second finger
joint. Only Finger0/Finger01/Finger02 tracks change in the five shipped KFs;
other fingers, arm motion, timings, weapon grip and supporting poses stay.
Tests cover open lateral separation, sane joint bend, closed-thumb tuck and
all existing asset invariants/native resource loads/reproducibility. Native
OpenMW checks: Mirror and two-handed Ward FP/TP, charged two-hand Self FP.
Full race/body-replacer close-up acceptance remains UNTESTED.
[Captures and status](../KNOWN_ISSUES.md#casting-thumb-pose--2026-11-05).

## Charged release and channel poses — 2026-11-05

DECIDED / IMPLEMENTED. Release spells gather into a compact curled-hand pose
at READY. Holding the input freezes that pose; button-up resumes the same
animation into a visible forward/upward opening stroke. The authored markers
are start0, READY0.65, release0.92, recovery1.08, stop1.6. Preparation still fits
the existing per-spell deadline. Release at x1 now has0.27s of visible motion
after READY, rather than the former0.02/0.10s. Ordinary and empowered gestures
share this separation. Self palm tilt is reduced from125/145 degrees to50/65;
the generated wrist stays within60 degrees of the forearm at READY/release.
FP aimed preparation is raised so the compact hand stays visible.

Each family/hand variant also has an explicit `requiemcast<family>channel<hand>`
clip. At READY it already holds its extended active pose; Ward/Mirror use
spread palms. `profile.type='channel'` or a channel animation mode selects it,
independent of mechanical spell range. Player channel preparation passes that
type to the shared resolver, including empowerment/rituals. Staff channel
sources and actor Ward poses resolve the same channel set. Ordinary channels
uniformly fit their windup to the preparation deadline: the old two-phase
speed cap could freeze a short Ward before the palm fully opened. Activation,
upkeep, permissions and interruption remain provider-owned.

Player profiled Quick releases now use the existing continuous prepared
timeline, retain their reservation through the new stroke, and dispatch once
at its release marker. Scrolls latch on button-up but request exact-copy
payment only at that marker. Before dispatch, selection, movement, pose loss,
Silence, menu/reset and source validation retain their cancellation/refund
rules. The new transient `quickReleasePending` is never saved or resumed.
Prepared READY never auto-releases. Native/unprofiled Quick transport retains
its existing route. NPC prepared/empowered and source timelines share the
authored release assets; no NPC AI or scheduling change.

The supporting-arm lease now also parks free hands in Spell and bare-handed
Weapon stance. `freeRightAsideGroup` / `freeLeftAsideGroup` join the existing
`weaponAsideGroup` in the central visual config. One-hand left casting parks
RightArm; explicit right-hand Bound with a free left hand parks LeftArm.
An occupied non-casting shield/torch arm stays native; empowered casts keep
both hands active. Free-hand poses retain relaxed vanilla local hand/finger
axes, while the weapon pose keeps idle1h grip. Throwing with an empty right
hand uses the relaxed pose. Shared lease lifecycle and foreign-owner checks
are preserved; no equipment swap or external edit.

TESTED:73 scoped consumer models plus focused follow-up channel checks;6
changed-runtime syntax checks; all-five native KF loads and reproducible
generation. Asset tests cover48 gestures and3 supporting poses per rig,
substantial READY-to-release wrist travel, bounded Self wrist bend, stable
channel READY and Ward finger fan. Native grounded OpenMW0.51 checks cover
Quick from Spell/idlehh, Self/aimed normal and empowered FP/TP, active Fireshock
and ordinary/empowered Ward, with native torso/camera and recovery preserved.
Full race/body/equipment/extreme-pitch/long-frame/current-load visual acceptance
remains UNTESTED. [Checks and captures](../KNOWN_ISSUES.md#charged-casting-poses--2026-11-05).

## Weapon aside and readied magic — 2026-11-05

DECIDED / IMPLEMENTED. A left-hand Quick cast with a drawn right weapon leases
the dedicated `requiemcastweaponaside` group, shared with left-hand throwing.
The own arm-only KF parks the wrist outward/down beside the body; local
Hand/finger rotations retain vanilla idle1h grip. All five existing FP/TP rigs
ship the pose. It has only start/stop markers and cannot release a spell or
native weapon attack. Central `magicCasting.channelAnimation.weaponAsideGroup`
replaces `offhandThrowTest.weaponAsideProfile`.

The shared lease claims only RightArm at Block priority and freezes at START.
The left gesture keeps LeftArm; native torso, camera and equipment owners stay
active. Quick presentation owns the lease through windup, READY/channel adoption
and recovery. Replacement, failed start, cancellation, load and inactive cleanup
release only its owned pose. A pre-existing same-group owner rejects entry;
cleanup does not cancel a foreign resumed/replaced state. Flight delegation
preserves the logical lease until the existing presentation owner ends. Normal
right-hand casting and Spell stance initially did not acquire this overlay;
the expanded free supporting-arm policy above supersedes that restriction. Empowerment
keeps its two free hands and existing permission/cost rules. Throw timing,
source identity, original item model/socket and launch payment are unchanged.

The remaining readied-spell particles came from SFP interpreting native
`spellcast: equip start` / `unequip start` as CastStart. A Requiem callback in
the public AnimationController generic text-key chain returns false for those
two keys only when an owned catalog spell is selected. It runs before SFP's
earlier-registered generic listener. Actual native cast/release keys, other
groups and unprofiled spells pass through. SFP files/API are unchanged; no
blanket VFX removal. The prior preparation/release VFX owner remains in place.

TESTED:73 scoped Lua consumer models,6 changed-runtime syntax checks, all-five
KF invariants/native niftest loads and reproducible generation. Native stock
OpenMW0.51 with the configured SFP enabled, OSSC disabled: actual Quick
Incinerate and selected steel-knife throws in FP/TP keep `iron longsword` in
CarriedRight, split the two arm lanes, release once and return to idle1h after
recovery. Images: [Quick FP](../assets/casting/weapon_aside_quick_fp.jpg),
[Quick TP](../assets/casting/weapon_aside_quick_tp.jpg),
[throw FP](../assets/casting/weapon_aside_throw_fp.jpg),
[throw TP](../assets/casting/weapon_aside_throw_tp.jpg).
Readying/lowering Incinerate without Use emits zero SFP CastStart events;
an isolated pre-fix Requiem callback comparison emits two. UNTESTED: full
race/body/equipment/camera-switch matrix and user visual acceptance.

## Prepared presentation corrections — 2026-11-04

DECIDED / IMPLEMENTED. User confirms severely incorrect FP empowered animation, wrong
Bound Weapon hand and particles while a spell is merely prepared. Two-hand
own clips now claim LeftArm+RightArm (mask12), without Torso priority. Their
files have no torso/neck/camera curves: preserve the engine's native reset and
aiming owner rather than selecting an empty torso lane. Direct actor Ward
holds follow the same arm-only rule. FP aimed wrists are lowered;
Self preparation is moved forward/up into view. TP choreography is unchanged.

Bound Weapon profiles explicitly select their wielding hand. The bow spell
and its three charged longbows use the left hand. Other weapons use the right
hand until the established materialization handoff. This exception never follows the misleading `boundWeapon` aimed
profile name: Knock, aimed Touch and unrelated items keep equipment selection.
Ordinary Bound remains one-handed and cannot be empowered.

The original Nov4 quiet-preparation policy is superseded by the user's
Nov6 request: hand loops start at real cast preparation and persist at READY;
body castStatic still waits for committed release. Channels adopt existing
hand presentation. The later readied-palms request adds explicit dual idle glows; the SFP equip-start veto remains. Existing
payment, cancellation, source identity and current-load cleanup remain.
[Current feedback contract](#casting-readiness-feedback--2026-11-06).

TESTED:72 scoped consumer models,7 runtime syntax checks and shipped asset
invariants. Native FP Incinerate/Mage Armor READY and release, right-hand Bound
Dagger and final camera/pose captures are recorded in
[KNOWN_ISSUES](../KNOWN_ISSUES.md#prepared-casting-feedback--2026-11-04).
Full race, equipment and extreme pitch/camera-switch acceptance remains UNTESTED.

## Casting hand selection — 2026-11-04

DECIDED / IMPLEMENTED. Scoped controller/asset models TESTED; isolated OpenMW
normal and empowered Ward routes TESTED. Full equipment/race visual matrix UNTESTED.
User selects an Oblivion-like equipment-aware hand rule for the own animation
set. Every ordinary cast uses one casting hand. Bound Weapon materialization
uses the wielding hand as specified above. Otherwise prefer the left when it
is free. If the left hand holds a shield, torch or another active item, use
the right hand, including a right hand holding a weapon. A drawn two-handed
weapon can release its supporting grip for the one-hand spell gesture and
resume that grip afterward. The selector must account for actual stance and
grip rather than equating an empty CarriedLeft slot with a free hand.

The newer [Fire Storm ritual](#grounded-fire-storm-ritual--2026-11-07) is an
explicit ordinary two-hand exception. Otherwise only gameplay-empowered casting uses both hands and requires both hands free
for casting. This is the existing empowerment requirement. It applies across release,
concentration, prepared-only, summon, Bound and Master Ritual spell families,
and ordinary spell gestures used by charged item and scroll sources. A normal
Master Ritual uses one hand and retains its own ritual choreography. An ordinary
prepared-only spell also uses one hand. Hand count never grants empowerment.
The spell's explicit visual profile selects the gesture family independently
of the equipment-aware hand selection and mechanical Self/Touch/Target range.

Implement hand selection through the shared casting animation resolver and
existing animation/source owners. Each ordinary family needs left-hand and
weapon-compatible right-hand variants. Match the actual casting hand for hand
VFX and the existing emission presentation. Player/NPC and humanoid/beast
first- and third-person variants follow the same rule. Physical Guard itself
is governed by its equipment presentation owner.

The earlier native two-handed normal prepared-only and Master Ritual routes
are historical and have been replaced. The rule above supersedes
those visual choices and the earlier proposal for two-handed ordinary summons
or rituals. Prepared READY/button-up release, channel activation and source
permissions remain governed by their existing gameplay owners. Empowered
animation uses the already-required free hands, including for open-palm poses.

## Own Ward and Mirror gestures — 2026-11-04

DECIDED / IMPLEMENTED. Native ordinary/empowered Ward activation and release
TESTED without OSSC; FP/TP open-palm poses inspected in OpenMW.
The own casting-animation set gives spell-cast Ward I/II and Shalidor's
Mirror a sustained open-palm gesture. When the left hand is free, the ordinary
cast extends that hand in front of the caster, palm forward and fingers spread.
The empowered spell uses the same gesture with both hands. Preparation raises
the hand or hands into the maintained pose; ending the channel lowers them.
The first- and third-person variants must support the applicable actor rigs.

The common hand-selection rule above also applies here. An occupied left hand
selects a right-hand gesture adapted to the held item. A free casting hand has
the open-palm pose; a weapon-holding right hand preserves a plausible grip.
The empowered spell uses both already-free hands with open palms and spread
fingers. This decision defines spell animation;
equipped blocking powers and staff sources retain their presentation owners.
The existing channel owner and gameplay permissions remain authoritative.
[Ward and Mirror source rules](WARDS.md#own-spell-gestures--2026-11-04).

## Own asset set and integration — 2026-11-04

IMPLEMENTED. `requiem_casting.kf` and matching blend rules ship for humanoid,
female and beast TP, and humanoid/beast FP. Five current families — Self,
aimed, Bound, Ward and ritual — each have four hand choices (left, right,
weapon-right and empowered-both), plus four derived weapon-stance left variants,
for release and active channel choreography:80 clips plus three supporting poses.
The semantic summon profile shares aimed; its former separate art is retired.
`requiemcast<family><variant>` has explicit
start/ready/release/recovery/stop markers. Arm-only tracks leave locomotion,
head, camera and native Weapon Bone to their existing owners. The same set also
ships the weapon-aside and two relaxed supporting-arm groups described above. Two-hand clips
claim only the two arm lanes, without Torso priority. Weapon-right
keeps vanilla weapon grip. Ward fingers fan apart throughout READY/sustain.
Vanilla idle axes/proportions are the builder's only animation input; OSSC
artwork/code are not copied. Female TP uses the male proportions, beast FP
the human arm clip; their complete body/equipment visual matrices remain pending.

The common resolver selects gesture and arm for PLAYER/NPC, held channels,
prepared release, charged item gestures, scrolls and the throw's borrowed
right-arm pose. Existing staff strike/thrust presentations and physical Guard
retain their owners. Flight Animated's compatible Levitation pose stays with
its existing adapter. These are separate equipment/locomotion presentations.
Prepared-only ordinary spells use one hand; only actual empowerment uses two.
No preparation, costs, potency, mastery, source permissions or release authority
changes. Normal release leads remain0.02s; empowered and ritual0.10s.

OSSC is no longer required for artwork or Quick input. Disable its script and
data root and fully restart OpenMW. Spell Framework Plus remains required;
only unprofiled Quick casts use its public cost/chance API plus one free
`MagExp_CastRequest` after payment. Reviewed item/Strike-only source guards
still block that fallback. Profiled spells retain direct executors. Ordinary
native casts outside Requiem's profile catalog keep their native gameplay.
Optional public OSSC state/binding guards remain defensive interoperability,
not a required API. No dependency files are modified.

Current saves retain their existing effect/payment owners; transient poses
clear on load. There is no previous-version save migration or replay of a cast.
[Builder/checks](../DEVELOPMENT.md#own-casting-animations--2026-11-04),
[current audit](CAST_ANIMATION_AUDIT.md),
[pending native matrix](../KNOWN_ISSUES.md#own-casting-hand-selection--2026-11-04).

## Final selected utility rings — 2026-10-25

DECIDED / IMPLEMENTED; native visuals UNTESTED. Adusamsi/Mark/Recall retain the
existing prepared teleport READY/button-up release profiles. Detect Enchantment
and Distant Hand retain the existing explicit Detect/Telekinesis preparation
and held channel profiles. The controller forwards source options to the same
Telekinesis owner; payment does not introduce a second animation/controller.
Quick/empowerment stay disabled for item sources. No automatic prepared release
or dependency/asset edit. [Contract](ITEMS.md#final-six-utility-rings--2026-10-25).

## Charged releases and Madstone preparation — 2026-10-22

DECIDED / IMPLEMENTED / native visuals UNTESTED. Five selected amulet sources
extend the existing ordinary prepared release route: hold preparation/READY,
then button-up resumes the same animation and its release marker requests
GLOBAL charge. Prepared-only Ashamanu uses the established native two-handed
policy; normal teleport profiles retain their existing visual profile. No
automatic release on preparation completion, Quick or empowerment for items.
Existing item/scroll preparation exemptions remain. Madstone's inert worn
preparation penalty adds to strongest native/owned Sound in common casting
status, snapshot once per ordinary Player/NPC spell preparation. READY/release
speed, already-active channels and source permissions remain unchanged.
[Contract](ITEMS.md#final-eight-amulets--2026-10-22).

## Selected charged amulet channels — 2026-10-22

DECIDED / IMPLEMENTED / native visuals UNTESTED. Two approved utility amulets
use the same ordinary Use/Spell-stance preparation/readiness and channel pose
as their existing spells. They retain that pose while GLOBAL-paid native item
charge authorizes time; paid-resource capability is independent of the staff-only
weapon pose. Levitation therefore retains the ordinary Flight Animated adapter.
Quick/empowerment are disabled for these sources. Release/interruption/load
clears the hold and only the owned effect; external assets remain read-only.
[Contract](ITEMS.md#selected-charged-amulet-channels--2026-10-22).

## Left-hand knife throw experiment — 2026-10-18

DECIDED / IMPLEMENTED. The user accepted the earlier corrected FP baseline.
Inventory-backed throwing, socket-driven original models and full combat are
implemented; scoped automated models/native resource loading PASS. New native
visual/gameplay validation, TP, female/beast adaptations and the full movement/
pitch/camera matrix remain UNTESTED.

`offhandThrowTest.enabled=true` now throws the real inventory-selected weapon on
G, remappable under Requiem casting controls. Hold to wind up0.35s, keep READY
indefinitely, then release to finish and throw at the release marker. Early
button-up queues one throw after that minimum. Preparation never automatically
throws while held. Selection/consumption/combat/save ownership is documented in
[Items](ITEMS.md#inventory-backed-left-hand-throwing--2026-10-19).

One shared hand rule accepts any of the nine native melee weapon types,
including all two-handed melee types, idle native thrown weapons, or no
right-hand item. Nothing and Weapon
stances are allowed. The left equipment slot must be empty: shields and torches
are explicitly rejected, as is any other left-slot item. Bow, crossbow,
ammunition and non-weapon right items remain excluded. PLAYER admission
and GLOBAL launch authorization use the same rule and exact right-item identity.
Attacks, casting, Guard, menus, disabled controls, death and immobility still
block entry. Changing camera, cell, the initial stance or exact right item
interrupts the preparation; the throw never swaps the right item or stance.
Changing/removing/transferring the selected source also cancels before release.

The left throw remains the own `requiemoffhandthrow` KF with left clavicle,
arm, hand and finger tracks plus its own left-hand socket, derived from vanilla
throw data. The native right Weapon Bone remains untouched. Its bare
`start/ready/release/recovery/stop` keys never invoke native `throwweapon` or
`shoot release`. The shared `cast_animation` timeline plays LeftArm at Block
priority in two contiguous segments: start→READY clamps even across a long
frame, then button-up resumes READY→stop at native speed. READY is vanilla
`shoot max attack`, not the later forward-stroke `shoot min hit`. A text-key
callback plus current-time polling deduplicate release.

The right weapon hand uses the dedicated `requiemcastweaponaside` pose through
the shared animation helper, also used by armed left-hand Quick casts since
2026-11-05. Central `magicCasting.channelAnimation.weaponAsideGroup` selects it. The
auxiliary animation claims RightArm only and stays at speed 0 until completion
or cancellation; it never calls `OSSC.triggerQuickCast`, casts a spell or swaps
the right item. One supported `playBlendedAnimation` handler removes/yields this
borrowed overlay before another caller starts the same animation group. It is
registered once, with no per-throw callback accumulation. Dependencies and their
assets remain read-only; the aside uses the same own casting asset set.
Public OSSC casting state, active attack groups and both raw/resolved Use input
guard entry, including a frozen two-handed charge. A pose lease checks its
frozen start/time and speed before cleanup; losing it cancels the throw without
destroying a later caller's pose. The request carries the initial stance for
GLOBAL identity/stance revalidation too.

FP uses a source-derived correction on only the left clavicle to mirror around
the actual Camera eye plane under retained idle parents. Native post-READY
body/camera bob is not transferred. The central `holdGrip.angleDegrees=0`
keeps the native mirrored knife grip. Five own KFs cover humanoid/beast FP and
male/female/beast TP; beast FP reuses humanoid arms, and female TP the male clip,
because their vanilla files lack a throw. These adaptations need native review.

Five own `requiem_offhand_throw_socket.nif` skeleton extensions inject a unique
BONE-marked `Bip01 L Requiem Throw` child into the matching existing left hand.
Each KF adds only that socket's reflected native Weapon Bone curve; previous
FP19/TP10 arm curves remain byte-identical. The socket is a descendant of LeftArm,
so selected original record.model follows the same first/READY/release clock,
including indefinite frozen READY, without an independent animated VFX clock or
per-model generated copies. Five fragments need full OpenMW restart.
[Supported skeleton extensions](https://openmw.readthedocs.io/en/openmw-0.51.0/reference/modding/extended.html#skeleton-extensions).

Independent fragment injection/FK emulates native parent matching and root-read
semantics, comparing original geometry at13 FP/11 TP phases, including exact
first/READY/release. Accepted arm hashes/native right Weapon Bone stay unchanged;
all16 resources (5 KF,5 fragments,6 retained earlier unused knife models) load in
native niftest. Earlier fixed knife models remain development fixtures, no longer
referenced by runtime. These checks do not certify live appearance or new models.

Flight uses the existing staff reticle/near-wall aim with central left-hand
emission offsets. The selected original model disappears on release/cancel, and
an inert Target SFP selector transports it. Six backwards-oriented vanilla
knife/dart meshes receive only a flight-local 180-degree yaw through public
initialRotation; +Y steel knife/sphere dart and radial stars remain default.
Aim/velocity and held/socket transforms remain independent. No playable spell or native throw
animation is invoked. Actual damage/resource/XP/enchanted contact ownership is
in Items. Private-carrier impact VFX is suppressed independently of real Strike.
Optional Arrow Stick placement uses the actual scenery contact and corrected
flight rotation; no native shoot text keys/crosshair prediction are synthesized.
Load aborts transient poses; saved selection and committed receipts are
separate from the visual owner. SFP in-flight state is not persisted; items spent
on committed flights are not refunded or replayed. No older-save migration.
[Pending native checks](../KNOWN_ISSUES.md#inventory-backed-left-hand-throwing--native-checks-2026-10-19).

2026-10-18: Silence cancellation preserves the current physical Quick/Use input
edges across its existing reset. Removing one-frame Silence (including unequipping
Fork) does not reinterpret an already held button as a new press. No animation,
preparation/READY/empower permissions or release timing changes. IMPLEMENTED /
actual single-frame Silence/Prepared/Quick/release-scroll models TESTED / native
gameplay UNTESTED. [Fork contract](ITEMS.md#fifth-ten-reviewed-unique-melee-weapons--2026-10-18).

2026-10-16: Devil/Fiend Longbows explicitly reuse the Demon Longbow profile below:
same Healing Staff `boundWeapon/eqcastr`,0.6s preparation, held READY, button-up
release and exact bound-replacement recovery. No new animation route/asset or
timing change. IMPLEMENTED / per-source shared-controller models TESTED / native
first/third-person visuals for the two new sources UNTESTED.
[Item profiles](ITEMS.md#devil-and-fiend-longbows-shared-binding--2026-10-16).

## 2026-10-14 — Bow of Shadows uses the existing Self channel pose

IMPLEMENTED / actual-controller models TESTED / native visuals UNTESTED.
Its explicit Self `eqcastr` profile follows Hasedoki: prepare on middle-mouse,
start the paid channel while held, freeze the same pose after release marker,
then finish it on button-up. Both invisibility and movement bonus end with the
channel. No new animation assets or changes to ordinary prepared spells.
[Item profile](ITEMS.md#bow-of-shadows-held-self-channel--2026-10-14).

## 2026-10-14 — All reworked weapon types share the existing casting owner

DECIDED / IMPLEMENTED / focused models TESTED / native per-type poses UNTESTED.
Only explicitly registered Requiem weapons participate. Self-effect weapon
profiles retain the existing explicit aimed OSSC eqcastr gesture, preparation,
READY and button-up release; weapon type does not create another casting route
or infer a gesture from native effect range. Block preparation during one-hand,
alternate one-hand, two-hand/two-wide, bow, crossbow or thrown attack playback,
as well as an explicitly configured custom attack group and held Use input.
Once casting starts, the existing owner suppresses physical Use until recovery
or cancellation. No new item conversion or animation asset is introduced.
Check real first/third-person hand/weapon poses when each new item is reworked.
[Items](ITEMS.md#weapon-casting-for-all-explicitly-reworked-weapon-types--2026-10-14).

## 2026-10-14 — Demon Longbow shares the Healing Staff's release animation

DECIDED / IMPLEMENTED / focused timeline models TESTED / native pose UNTESTED.
The bow explicitly selects the same unchanged `boundWeapon` / OSSC `eqcastr`
route as Healing Staff. Existing staff input owns0.6s preparation, indefinite
READY, button-up resume and release-marker payment. The original bow remains
equipped until release dispatch. Recovery stays on that animation instance when
the bound owner confirms the intentional replacement; manual switches cancel.
The ordinary weapon-swap presentation skips only the exact source-to-bound pair
confirmed by `RequiemBoundWeapons.isEnchantmentReplacement`. It accepts the new
weapon as its last observed item without restoring the source or requesting
Nothing stance, so the cast recovery retains the already drawn bow. The user's
reported extra draw was caused by this second owner starting a normal swap;
the integration fix is IMPLEMENTED and model TESTED. User subsequently confirms
the replacement animation works in game (TESTED for that transition; camera
view unspecified). This does not confirm all other casting/equipment behavior.
The source bow's native `bowandarrow` attack animation blocks preparation.
No third-party assets, ordinary spell profiles or shared timeline timings change.
Actual lifting/hand alignment with a bow must be checked in both camera views;
the configured gesture alone is not a gameplay visual test. See [Items](ITEMS.md).

## 2026-10-13 — Wizard's Staff shares Levitation's Flight Animated integration

IMPLEMENTED / focused models TESTED / native visuals UNTESTED. The staff route
previously bypassed ordinary Levitation's Flight delegation and moving-cast
refresh, while its frozen `eqcastr` overlaid external flight. Both pose owners
now use `flight_animated_compat.lua`: the existing attached-script probe,
settings/race/assets/camera checks and one delayed movement-priority dispatch
through the normal animation handlers. Flight's maps/assets remain external.

Wizard's preparation stays `eqcastr`. After paid activation, its timeline may
suspend only its own post-release pose; source/input/charge ownership continues.
Leaving compatible third person restores a frozen right-hand hold at the release
key without preparation, effect or noise replay. Button-up while delegated
removes the effect without a recovery overlay; ordinary first-person recovery
still finishes the same staff state. No native magnitude/speed/charge changes,
save migration, new gameplay permission, dependency patch or Flight settings edit.
Other staffs and ordinary spell/scroll poses keep their established routes.

## 2026-10-13 — Healing staff uses the existing aimed OSSC gesture

DECIDED / IMPLEMENTED / focused models TESTED / replacement pose in-game UNTESTED.
User rejects the mirrored quickbuff and requests the ordinary aimed cast gesture.
`staffTest.healing.animation` explicitly uses `boundWeapon` / `eqcastr`, with
OSSC's unchanged start/release/stop keys. Its effect remains Self; visual choice
does not change delivery. The four custom `requiem_staff_self` KF variants and
their builder/provenance files are removed; no third-party asset is modified.

The existing shared timeline retains0.6s preparation, unlimited READY hold,
button-up resume and marker-gated GLOBAL charge payment followed by one heal.
The staff's ready lead0.05s and gameplay values are unchanged. Ordinary Self
spells retain quickbuff, other staff routes retain their previous animations,
and Normal/Quick/Empowered spell policies are unchanged. Native first/third-person
staff pose and input checks remain pending. See [Items](ITEMS.md#healing-self-cast-test-staff--2026-10-13).

## 2026-10-10 — Fear Touch shared aimed release

IMPLEMENTED / focused actual-controller models TESTED / native pose UNTESTED. `requiem_illusion_fear_touch` uses the existing explicit aimed `boundWeapon`/`eqcastr` for Normal/Quick and native two-handed `spellcast` target for Emotion-gated Empowered. Preparation0.35s and actual release marker use the same shared routes as Calm Touch; one reservation/result and no cast XP. The normal/empowered/native lifetime behavior is confirmed in model fixtures only. No asset or external edit. [Illusion](ILLUSION.md).

## 2026-10-10 — Calm Touch aimed pose

IMPLEMENTED / focused actual-controller/profile models TESTED / native pose UNTESTED. `requiem_illusion_calm_touch` explicitly uses the existing aimed `boundWeapon`/`eqcastr` profile for Quick and Prepared Normal, as Restoration Touch already does. Prepared Empowered keeps native two-handed `spellcast` target start/release with the same READY hold/resume. Permissions, preparation0.35s, release timing, payment and effects are unchanged. The separate shared Touch reach is320 (previously192 then256); mechanical range does not choose the visual profile. No external assets were edited. Validate first/third-person pose and release in OpenMW.

## 2026-10-09 — Fixed Mage Armor scroll self-buff release

IMPLEMENTED / focused content, controller/payment, fixed armor/combat and regression models TESTED with mocked APIs / native animation and gameplay UNTESTED. Seven new scroll sources share Mage Armor I's existing default/quickbuff profile, 0.30s preparation and self-buff-direct executor. There is no new animation/profile/asset. Ready reaches READY, waits for button-up and resumes its prepared animation until the actual release marker; Quick retains its existing release route. The exact paid source record selects one fixed private armor payload, never a caller-supplied magnitude/duration or native BOOK Shield/Reflect payload.

All seven allow Normal/Quick and reject empowerment, learned-spell/Magicka requirements and Alteration XP. Early cancellation or missing executor preserves/refunds the exact copy; dispatched casts remain spent, including final-copy removal. Shared Mage Armor replacement removes the prior ordinary/fixed family in either direction. Fixed Armor Rating +20/+40/+60/+80/+100/+120/+140 and 300s (5-minute) duration (armor ratings TEST / NOT FINAL) never receive skill/perk scaling, while ordinary spells keep their existing behavior. Current loads preserve active native-effect lifetime and clear transient preparation without resuming/spending/refunding again. Existing particle visuals follow the actual fixed effect, including expiry/dispel/reload. First/third person, prepared release timing, replacement and native visuals still need validation. See [MAGIC](MAGIC.md) and [KNOWN_ISSUES](../KNOWN_ISSUES.md).

## 2026-10-09 — Aimed Knock scroll release sources

IMPLEMENTED / focused shared-controller/authority and paid-executor models TESTED with mocked APIs / native gameplay UNTESTED. Apprentice/Adept/Expert/Master scrolls reuse Knock I/II/II/III and their existing bound-weapon preparation/Open hand and impact VFX, with 0.30/0.35/0.35/0.45s preparation. Ready reaches READY, waits for button-up and resumes the same prepared animation before its actual release marker schedules the aimed cast. Quick retains its ordinary button-up route. Each paid cast schedules one aiming ray through the shared targeted executor; it never launches an additional native Open/OSSC payload or adds an animation profile/asset. The four source records remain distinct even when Adept/Expert use the same spell profile.

All four permit Normal/Quick and reject empowerment, learned-spell/Magicka requirements and Alteration XP. Exact one-copy authorization and the consumed-final-copy exception are the existing release-scroll contract. Early cancellation, missing executor or ray-scheduling failure preserves/refunds the copy; successfully scheduled attempts remain spent on later miss, too-strong/Key Only result, timeout or load. Lock ceilings II/III/IV/V are fixed per record and include weaker locks; the virtual-school-skill-25 rule and ordinary Knock behavior remain unchanged. Current loads clear transient preparation/aim without resuming or duplicating an attempt. First/third-person release markers, lock impact presentation and both menu descriptions still need native validation; see [MAGIC](MAGIC.md) and [KNOWN_ISSUES](../KNOWN_ISSUES.md).

## 2026-10-09 — Scroll sources for existing Alteration routes

IMPLEMENTED / focused automated models TESTED / native gameplay UNTESTED. The approved Levitation, Water Walking and Water Breathing scrolls reuse their existing profiles/providers. Levitation retains 0.5s/default preparation, active levitation animation and Flight delegation; it allows Quick/Ready. Water Walking retains shared channel windup plus animation readiness; Water Breathing retains 2s/default preparation. Both water scrolls are Ready-only, require Spell stance at entry, and cannot be empowered. Water Walking's existing depth guard remains active during preparation and sustain. No spellbook entry or animation asset/profile is added. All current and future scroll effects use virtual magic-school skill 25 for school-skill scaling through the common scroll helper; this does not change preparation or cast animation timing. Burden, Jump and the remade original Icarian Flight extend the same catalog as release sources: existing 0.30s preparation, Normal/Quick permissions and spell visuals are preserved, with no empowerment.

For the three held scrolls, input passes an authenticated catalog source through the existing shared controller. Completed preparation keeps ownership while awaiting the GLOBAL one-copy payment receipt, then starts the existing provider only if the same hold/source remains valid. Release or interruption during preparation/payment cancels activation; actual activation consumes the scroll for that hold. Native Use/OSSC fallback is suppressed for all approved scroll sources, including the last-copy case. Magicka reservations and upkeep are skipped only for the authenticated scroll context; scroll casts do not award Alteration XP. Ordinary spell routes retain their resource and animation rules. See [the scroll design](MAGIC.md).

Ready entry requires Spell stance. The held Ready source tolerates native automatic lowering to Nothing only when its consumed last-copy handle is invalid or has count zero, and no enchanted item remains selected; physical Use must still be held. This authenticated exception applies to water providers as well as Levitation. Drawing a weapon or stance loss with a remaining stack interrupts normally. Pending-source Use interception stays owned through this last-copy transition until release/cancel.

For release scrolls, Ready preparation reaches READY and waits for button-up; readiness never fires the spell. Button-up resumes the prepared animation, and its actual release marker triggers GLOBAL exact-copy authorization and the single existing Burden projectile or Jump charge dispatch, including Icarian Flight's fixed enormous-height variant. Quick retains the existing button-up dispatch and does not wait for Ready's animation marker. Both routes wait for valid payment authority before executor effects. Cancellation or missing executor/invalid aim before dispatch preserves/refunds the copy; once dispatch is attempted the copy remains spent, including a projectile miss or launch failure. Consuming the last copy cannot invalidate that single paid dispatch, but cannot authorize a second one. No native scroll payload, learned spell, Magicka check/debit or empowerment participates. Jump and Icarian Flight share the subsequent one-charge lifecycle, and Burden's projectile/mobility pipeline retains its ordinary spell rules, while the scroll's school-skill inputs are fixed at virtual 25; Burden's custom ResistMagicka gap and lack of new Ward/Mirror work are documented in [KNOWN_ISSUES](../KNOWN_ISSUES.md).

Focused verification is split between `tools/test_release_scroll_controller.lua` (actual controller plus authorization), `tools/test_release_scroll_executors.lua` (actual paid executor paths), shared transactions/content and the existing held regressions. Both actual release controller/authority and paid executor models passed with mocked engine APIs; focused fixed-skill regressions also pass for the existing held/release paths. Icarian Flight adds no animation/profile, native Fortify Acrobatics payload or landing protection. Focused shared-controller/authority models confirm distinct record sources for its shared Jump spell; content and huge-charge executor models also pass with mocked engine APIs. Native animation-marker timing and Icarian Flight's long trajectory remain UNTESTED.

Historical context below describes earlier mappings; the own asset set above
supersedes OSSC/native visual names while preserving gameplay contracts.

2026-09-27 — DECIDED / IMPLEMENTED; visual gameplay UNTESTED.
User request supersedes the earlier single OSSC animation for normal and empowered preparation, immediate prepared effect on button-up, and Bound Weapon held-pose materialization-before-recovery workaround. Gameplay permissions, preparation times, cost, potency and executors do not change.

## Permanent rules

The 2026-11-04 own set and shared hand selector define current runtime.

| Mode | Body animation | Release authority |
|---|---|---|
| Quick | Explicit own family, equipment-selected arm | Existing quick controller; never empowered |
| Prepared Normal | Explicit own family, one arm; Bound materialization uses the wielding hand | Input release → resume → animation release key → one direct executor |
| Prepared Empowered | Same explicit own family, both arms | Same prepared sequence |
| Channel | Own family held at READY, both arms only when empowered; retained Flight adapter | Existing concentration provider |

Prepared spells in Requiem are not automatically released when preparation completes. After `prepareTime` the animation reaches READY and freezes until cast input is released. This applies to Normal and Empowered. Hold duration does not select empowerment. Gameplay determines mode/perk eligibility/cost before animation starts.

Mechanical range and visual family are independent. Explicit/inherited profiles
remain mandatory. Summons use `summon`, ordinary Bound Weapons `bound` through
`preparedOnlyAnimationProfile`, aimed Touch/Knock/item gestures `boundWeapon`
(the aimed family), Self utility spells `default`, Ward/Mirror `reflect` and
Master spells `masterRitual`. Quick/empowered permissions remain per spell.
The [audit](CAST_ANIMATION_AUDIT.md) distinguishes the current set from earlier
OSSC/native mappings.

## Historical asset investigation and selected pose (replaced 2026-11-04)

Read original KF text keys extracted from installed `Morrowind.bsa` with OpenMW bsatool into `/tmp/requiem_animation_audit`; no game or mod assets edited, no KF created. Original group is `spellcast`. Self/Target/Touch each have start, release and stop keys. Chosen **visual** segment is target for all empowered spells; this does not make a Self spell mechanically Target.

| Source | target start | READY (release − 0.10) | target release | target stop |
|---|---:|---:|---:|---:|
| xbase_anim.kf | 291.60001 | 292.43333 | 292.53333 | 293.60001 |
| xbase_anim.1st.kf | 195.46667 | 196.30001 | 196.40001 | 197.46667 |

Natural start→release ≈0.93333s, start→READY ≈0.83333s, full segment ≈2s. READY is a real pre-release frame in the windup, not the final/recovery frame. Its visual suitability (both hands raised) is a selected test pose, **not visually verified**. Runtime queries current animation-source text keys with `animation.getTextKeyTime`, so source timestamps are not hardcoded. Missing/invalid keys fail closed and refund before gameplay; no OSSC fallback. Modded/replaced animations can have other timings.

Native initial speed `(readyTime-startTime)/prepareTime`: ≈1.852× at0.45s, ≈0.521× at1.60s. Normal keeps the existing slow-fist/normal-speed final-raise plan where duration allows; shorter casts fit uniformly. Frame updates reassert speed and fit remaining motion to the remaining preparation time. At the deadline `setSpeed(group,0)` freezes the reached pose. Timing/pose is frame-quantized; exact subframe seeking is unavailable through the used API, so frame stalls need game evaluation.

## One timeline and owner

`cast_animation.lua` is the shared visual resolver/timeline used inside existing `channel_animation_player.lua` and the NPC controller. It owns no spell effects/resources. One `playBlendedAnimation(startKey,stopKey,autoDisable=false)` spans the entire prepared segment. At READY there is only speed=0; hold reasserts zero without replaying/cancelling. On button-up only speed is restored. Current animation time crossing the queried release text-key time latches recovery; the casting controller then dispatches the direct effect once. No arbitrary release timer; nominal remaining motion is0.10s empowered/ritual and0.02s ordinary. Recovery completes and is cleaned up without replay. Starting another cast may replace recovery.

Player input `Use` is intercepted and `controls.use` suppressed while owned. An optional compatibility cleanup cancels OSSC transients if that mod is still installed. No `triggerQuickCast`/native pulse is issued for prepared release or animation failure. Existing OSSC text-key handler ignores unmanaged casts (`Cast.isCasting=false`); inspected installed OSSC stance veto concerns equip segments, not target start→stop. OpenMW native gameplay text-key dispatch requires its own `mCanCast`; Requiem does not initiate that native cast. See [OpenMW character controller](https://raw.githubusercontent.com/OpenMW/openmw/master/apps/openmw/mwmechanics/character.cpp). These are code-level safeguards, not a substitute for a double-cast game test.

One reservation occurs on preparation start. Interruption/early button-up refunds through existing transaction helpers; input release retains the token until animation release. A consumed pending flag and recovery latch prevent duplicate commits/executors. Selection/stance loss, incapacitation, lost animation, load/inactive and disabled controller clear preparation. No extra XP/noise/body burst is created during hold. Readied palms already glow; actual preparation selects one hand or gathers the empowered center and persists at READY; the committed release gets one body burst, and active channels adopt hand sustain. Preparation/ready/release audio ownership remains; READY stays silent.

NPC normal/empowered preparation uses the same resolver/timeline, with existing AI `readyHoldSeconds` in place of a literal button. Empowered now honors that existing hold option too. NPC enters Spell stance, suppresses native use and retains its reservation until release; death/cancel before release refunds. Quick NPC route stays unchanged. NPC gameplay coverage remains governed by its existing controller/providers.

## Verification

`tools/test_prepared_animation.lua` executes real timeline and actual player controller branches under mocked engine APIs: both source timing sets;0.45/1.60s windup;0.1/1/5s holds; same play instance/no pose drift; release crossing once; recovery; Summon, Bound, Knock, Mage Armor, Jump, Feather/Burden; empowerment disabled/perk-less normal routes; duplicate completion; early/READY/release cancellation and missing animation. Actual NPC controller is exercised for empowered5s hold, one summon, cancel/death/refund. This proves mocked state behavior only.

Existing Knock/LOAD/bootstrap, Flight Animated, Levitation/Water spells, mobility, Jump/Slowfall, Mage Armor and projectile regression suites pass. No gameplay balance, rank, school, multiplier, permission, spell noise/XP, asset or item changes.56spell cumulative starter retained.

Manual acceptance required: first and third person; summon Scamp (~0.45s) and Golden Saint(1.60s); Knock I/II empowered vs III normal; Bound Weapon normal; hold0.1/1/5s; cancel early/READY; inspect smooth same-state release, hands/VFX/audio, one effect/payment/XP; camera changes during a hold and interrupted recovery. Native pose appearance and hardcoded engine animation interference remain UNTESTED.

## Follow-up — prepared-only rule and summon consistency, 2026-09-27

Latest user decision: a release spell with Quick disabled also has empowered gameplay disabled and uses native two-handed casting for its normal prepared cast. Animation never implies increased cost/power. Shared empoweredDefinition enforces this even if a future profile accidentally retains empowered.enabled=true; channels retain their provider routes. All18 implemented creature summons now permit Quick and empowerment as Scamp does; individual preparation times/costs/durations remain. Newly Quick-enabled: Ogrim, Bonelord, Lich, Golden Saint and Dark Seducer. Unimplemented Dremora Lord profile aligned for future use, without implementing/granting it.

## 2026-09-27 — Bound Weapon visual exception restored

DECIDED / IMPLEMENTED; gameplay UNTESTED. Latest user request overrides the native normal animation rule for Bound Weapons only. All12 weapon profiles explicitly set preparedOnlyAnimationProfile='boundWeapon', resolving to original OSSC eqcastr. Quick remains disabled, empowerment remains unavailable. Bound Armor/Shield retain Quick and quickbuff. Creature summons unchanged. Shared READY freeze/resume and release-key timing remain, as does the confirmed-equipment-before-draw fix.

The resolver permits an explicit prepared-only visual override; default remains native for other Quick-disabled release spells. This is a visual exception, never a gameplay permission. No cost/duration/preparation values or assets change. Actual prepared controller/timeline, all12profile policy, Armor/Shield permissions and bound equip regression pass;306Lua parse/diff pass. Real animation appearance needs game verification. No migration; restart OpenMW. No new commit; base3c597cd.

## 2026-09-27 — Standard-cast routing audit (59 startup spells)

IMPLEMENTED / gameplay UNTESTED. Standard Use previously intercepted only catalog profiles: the seven older channels fell through to a native one-shot two-hand cast. The common channelSpellProvider now gates Use and Ready entry as well as Quick. Legacy channels reuse their existing provider-owned preparation/hold/release; a transient channel descriptor only supplies controller ownership and spell-stance validation, without a new catalog payload or preparation timer. Detect preflight receives its internal provider name. Rejected preflight diagnostics tolerate absent catalog profiles.

Audit: 42 catalog release spells (18 summons, 12 bound weapons, 2 bound armor/shield, 3 Mage Armor, 3 Knock, Jump, Feather, Burden, Transmute Muscles); 4 catalog channels (Levitation, Water Walking, Water Breathing, Slowfall); 7 legacy channels (Telekinesis, Detect Life/Keys/Enchantment/Container, Mirror, Ward); 6 legacy one-shot utilities (Random/Aimed Teleport, Muffle, Invisibility, Banish Daedra, Command Daedra). The latter intentionally retain native standard casting and their existing quick route, without empowerment. Transmute follows the shared release normal/empowered resolver. No animation assets, permissions, costs, preparation durations or balance values changed.

Seven legacy channels now suppress native Use, start the existing channel animation, and stop on release/selection/death/provider termination. Quick/Ready ownership remains exclusive; empowerment is unavailable. Automated controller tests cover every legacy channel and normal native fallback, plus current channel, prepared-animation, Telekinesis fallback and 59-spell starter regressions. 314 Lua files parse; diff whitespace check passes. This is code/automated verification, not visual gameplay TESTED. Restart OpenMW; manually check all eleven concentration spells in first/third person, moving and stationary, hold/release/recast and zero Magicka. Recovery: docs/CHAT_HANDOFF_CHANNEL_ROUTING.md.

## 2026-09-27 — Preparation/release policy for all59 public spells

DECIDED / IMPLEMENTED; gameplay UNTESTED. Latest user request supersedes the previous legacy-native exceptions. Every current public spell has explicit nonzero preparation. All48 release spells wait at READY for button-up; early release cancels/refunds. All11 concentration spells wait for preparation/animation readiness, then act while held and stop on release. Existing Quick-disabled permissions and empowerment gates remain.

Six previously unprofiled release utilities now use shared direct executors: Banish/Command Daedra use targeted-direct with inert SFP carriers and their original native payload applied on collision; Random/Aimed Teleport, Muffle and test Invisibility use self-buff-direct. Four unranked self utilities opt into native base-record cost through the existing reservation/commit/refund API, not a separate payment system. Daedra remain Adept with shared costs. Native payload preserves caster and defenses; XP is emitted once only after observing a new native active-spell instance. Projectile failure never falls back to a second native/OSSC cast.

Seven legacy channels now declare channelProvider and controller-owned preparation. Detect already supports prepared animation adoption; Telekinesis and Reflect/Ward now adopt prepared HOLD without replaying windup. Reflect prepared activation is synchronous to avoid a one-frame inactive-owner race. Slowfall now has an explicit0.30s preparation; Levitation/Water Breathing additionally require animation readiness. Failed preparation animation blocks casting. Quick release interruption checks selection/death/lost-animation, refunds and cancels; button-up revalidates state.

TEST config: six new release profiles +seven legacy channels prepareTime0.35s; Slowfall0.30s. Existing other durations/costs/powers unchanged. Technical native-application observation timeout0.5s in magicCasting.targeted. RU/EN MWE explains hold-through-preparation/release and channel automatic start after preparation. No new ranks, perks, potions, scrolls or startup grants.

Automated tests: all59profiles nonzero preparation; all release profiles standard early cancel/refund, long READY, one effect after release; every Quick-enabled release profile cancellation/hold/one release/selection interruption; legacy channels Quick/Ready early cancel and automatic start/stop; modern channel regressions; Daedra projectile impact/payload/caster/defenses/one confirmed XP; utility cost reserve/refund/insufficient Magicka;59spell RU/EN MWE; Telekinesis fallback;321Lua parse and diff checks. Visual/gameplay remains UNTESTED. Full restart required for new projectile carriers. Recovery: CHAT_HANDOFF_PREPARATION_POLICY.md.

## 2026-09-28 — Empowered wards

Ward I/II/Mirror явно допускают empowered concentration. Ready route использует существующий empoweredForReady + Mysticism empowered perk; Quick normal. Native prepared two-hand timeline остаётся на READY и принимается channelEmpowered без второго play/cast; release завершает тот же timeline. Прочие channel permissions не меняются. См. WARDS.md; gameplay UNTESTED.

## 2026-09-30 — Novice Destruction streams

Три stream profile используют существующий aimed eqcastr/boundWeapon channel pose, подготовка.35s, takeover на READY. Quick/Ready одинаковы, Empowered=false. Один controller/animation owner. Gameplay visual UNTESTED; см. DESTRUCTION.md.

## 2026-10-01 — Empowered Destruction concentration

Three novice streams now support perk-gated Ready empowerment. Existing preparedEmpowered native two-hand windup freezes at READY; maintained provider adopts it via channelEmpowered (same as Wards), without a second animation start. Quick remains normal eqcastr. Release/interruption uses common cleanup. Gameplay pose UNTESTED.

## 2026-10-04 — Master Ritual exception

DECIDED / IMPLEMENTED; visual gameplay UNTESTED. Data-driven `masterRitual=true` on the three Master Destruction profiles selects the existing native two-hand `spellcast` Self text-key segment and a TEST 2.0s preparation. Fire Storm, a release spell, reaches READY and waits for button-up; it then resumes the same animation and dispatches once after the real release text key. Releasing before READY cancels/refunds. Frost/Lightning channels resume automatically while the button remains held and activate after that marker. No Quick Cast, Empowered Cast, second native/OSSC cast or new KF. The Self pose's distinct appearance and 2s pacing are pending game review; native text-key times are queried at runtime, so missing animation fails closed.

Channel rituals reuse the same timeline through its release marker, then the existing channel provider takes over with a held pose. The later user decision permits Frost movement during preparation and channeling; its profile never takes a movement-switch lock. Fire locks movement only until its explosion, and Lightning stays locked until provider stop. The casting controller owns the Controls/Jumping switch snapshot only for locking profiles and restores it on release, depletion, interruption, load and inactive. Looking stays enabled; `movement.lua` also suppresses sprint, physical Dodge and queued Mystic Dodge while locked. Actor incapacitation still uses `Actor.canMove` and cancels. This exception applies only to profiles explicitly marked `masterRitual`; ordinary prepared spells retain button-up release and existing timing.
