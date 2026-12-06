## Floor cushion pose trials — 2026-11-25

IMPLEMENTED. The default pose on both floor-cushion shapes is the cross-legged
`Male Sitting Pose (2)`. The [female dress trial](#kimodo-side-sitting-in-a-long-dress) has its own entry, loop and rise. In the default pose the pelvis settles onto the pad, the
left heel bears weight, and the right foot tucks beneath the left shin. The rise
releases the right foot, then the left, before straightening. Both rigs use
their native knee hinge through entry and rise. The sole turns with the free
leg and respects the ground at the plant, including the longer beast foot.
The installed clip uses 3.70 s for entry, 2.40 s for seated breathing and
4.55 s for rising.

Two alternative authoring presets use the same interaction. `Male Sitting
Pose (3)` draws both knees up. `Sitting Idle (1)` tucks one leg and retains
its 326-frame interval (10.87 s) of animated torso, head and arm movement.
The two source poses contain two identical frames each. The three KFs can be
built independently. The gameplay selection is provisional pending visual
preference. [Comparison on the same cushion](../assets/cushion_poses_20261125/comparison.jpg)
and [original three-pose motion comparison](../assets/cushion_poses_20261125/openmw.mp4).

TESTED. OpenMW 0.51 played all three through ordinary PLAYER entry, sitting
and rise on the round and square cushion. Huleeya completed both shapes with
the cross-legged preset. The 60 Hz KF audit checks hinge direction and
stationary foot plants at all nine base heights on each rig. A support-tier
and self-clearance audit also passes for all three presets.

### Long-dress cushion trial

IMPLEMENTED as a separate `requiemcushiondress` family. The existing
cushion builder accepts `--pose dress --output-root <trial>/Animations`.
It emits ordinary and beast animation banks with the existing support-height
groups and entry, rest and rise markers. Only the private fitting selected
this family for the equipped Ahemmusa dress. TESTED in OpenMW on a female
Dunmer and the square cushion at height 15.
[Garment fit and recording](CHARACTER_VISUALS.md#long-dress-cushion-trial).

### Kimodo side-sitting in a long dress

2026-11-28 · IMPLEMENTED / TESTED as an in-game trial. A woman wearing an
Ahemmusa dress lowers herself onto one hip and brings both bent legs to
her right. The right palm follows the cloth on the front of the right thigh
as the knee folds. The left arm comes around the hip and settles on the lap.
Her feet stay
beside the cushion. Entry takes 3.30 s, the seated loop 1.40 s, and rising
2.67 s. The shared chair interaction selects the motion when reserving a
cushion, using the equipped Dress category, the ordinary female rig and an
available clip for the measured height. The selected group stays in the
saved seat fit. Heights 15 and 30 each have all 33 support offsets. Other
heights and rigs use the existing cushion pose.

2026-12-03 · The two [Ashlander ritual robes](CHARACTER_VISUALS.md#wise-woman-and-mabrigash-seer-robes)
use the same skirt cut and now select the same side-sitting group when worn
in the Robe slot. The controller checks those two item IDs at reservation.

The offline source is a 222-frame Kimodo SOMA-RP v1.2 take from full-body
pose constraints. Its Robert curves include foot placement, hip transfer and
hand clearance fitted to each height. Rebuild with
`python3 tools/build_cushion_animation.py EXTRACTED_MESHES --pose sidefold`.
The raw BVH, constraints and fitted curves are in
[`dress_sidefold`](../../tools/animation_assets/furniture_study/dress_sidefold).
OpenMW 0.51 completed PLAYER entry, sitting and return to the floor on the
Hlaalo Manor square cushion in plain linen and a round Council Club test
cushion with the wrap. The choice of seated silhouette is provisional.
[Both cuts in motion](../assets/character_visuals/ahemmusa_moranar_robert/cushion_sidefold.mp4).

The first version switched the left elbow's bending plane twice near 2.7 s.
The revised arm tracks use a continuous bend direction and follow the moving
thigh panels. The maximum left forearm turn between 30 Hz entry frames went
from 164.6° to 7.3° on the square cushion and from 164.3° to 4.9° on the
round cushion. The exported-bank regression checks both wrists in forearm
space and the right hand's position along the thigh throughout the fold.
Run `python3 tools/test_cushion_dress_arms.py`.
[Matched in-game close-ups](../assets/character_visuals/ahemmusa_moranar_robert/cushion_hands.mp4).

### Cross-legged entry revision

IMPLEMENTED / TESTED. The left heel takes weight near the front of the pad
while the right foot is still planted on the floor. As the pelvis settles,
the left leg opens enough for the right toes to pass underneath. Higher
pads use a wider temporary left foothold. The rest pose and independent
rise retain the same key values on both rigs.

In the earlier KF the right knee passed behind the hip and the right foot
crossed the left shin during entry. Testing only the direction of the knee
hinge and the distance between the two shins missed this defect. The entry
regression samples forward knee travel, knee flexion, foot-to-shin and
foot-to-foot distances including the toe tips, and the two simultaneous
contacts during weight transfer. Both rigs pass at all nine base heights.
OpenMW 0.51 checks cover a Dunmer on the existing west cushion in Balmora,
Hlaalo Manor and a round cushion, plus Huleeya on both shapes.
[Game comparison at normal and half speed](../assets/cushion_poses_20261125/entry_revision.mp4).

## Chair, bench and cushion transitions — 2026-11-25

DECIDED / IMPLEMENTED. PLAYER and NPCs turn toward the seated heading during
the last part of their walk. The existing chair owner joins the fitted footstep
to the seat clip once the standing support has been confirmed. It can start the
step while checking consecutive grounded samples. Losing support refits the
remaining distance from the visible feet. The sparse transfer pose follows the
actual movement of the collision capsule, including the PLAYER teleport frame.

A front chair or bench starts bending within the last 3 skeleton units of the
step, 0.09 s into the pose. A cushion uses 3 units and 0.12 s. A lateral entry
joins within 1.5 units and plays from its first key so both feet can round the
chair. A frontal rise can start transferring to the aisle in its last 0.09 s
(0.10 s for cushions). A lateral rise completes its foot arc. The departing
step accelerates over 0.13 s and brakes over 0.20 s, scaled for short distances.
The cushion rise retains its two separate floor plants before leg extension.
The existing reservation lasts through the return to the aisle.

TESTED in isolated OpenMW 0.51. On the same open chair the turn after walking
took 2.22 s before and 0.10 s after. From the start of walking to the seat clip
took 3.80 s before and 1.33 s after. On the open bench and square cushion it
fell from 3.81/3.89 s to 1.20/1.29 s. The player and Huleeya completed the
open chair, bench, stool, round and square cushion, and a side-entry chair in
the Eight Plates. Both also completed the left and right entries on a short
bench at a round table. [Normal-speed game comparison](../assets/seat_transitions_20261125/openmw.mp4).

The seat curve audit covers 102 profiles on the ordinary and beast skeletons
(`python3 tools/test_furniture_curves.py --seats-only`). All 18 cushion rise
profiles placed both feet before extension. Both V3 side clips cleared the two
placed Eight Plates chairs and their table on both Robert body fits (664 poses
per obstacle). Current-save model tests cover resuming a fitted step on its
support and refitting the remaining distance if support changes.
[Limits and placed benches](../KNOWN_ISSUES.md#seat-transitions-and-tavern-benches--2026-11-25).

## Chair final approach refinement — 2026-11-20

DECIDED / IMPLEMENTED / INSTALLED TRIAL. Improve only the short alignment
before sitting through the existing stride builder/clock. Human front/left/
right banks share a less rigid weight transfer and small opposing arm swing;
central art profile controls44-unit steps,6-unit lift,5-unit hip drop,1.2 sway,
0.6 bob and6°/5°shoulder/elbow movement. Keep neutral endpoints and planted
contacts. Other families/beast animation files and V3 sit/rise stay unchanged.
The shared chair-front consumers, including cushions, use this presentation.

Chair-family clocks smoothly accelerate0.14s and brake0.22s; peak64 stays.
Short connections reduce peak speed. Continue accounting for native clock debt
and keep a rounded endpoint until the saved double-precision pace finishes.
Beds/floor return retain constant timing. Pace persists in existing bridge
state; no new controller/registration/migration, localization or dependency edit.

TESTED16 endpoint/family and16 plant profiles (max support drift0.214),48 floor
and30 eased chair clock cases,10 consumer models and KF parser/deterministic
rebuild. Four real ordinary-Robert NPC cycles pass on the Eight Plates chair;
62 actual logged alignment frames re-skinned against the chair/table are clear.
Native PLAYER/full-profile/current-save replay, broader body/furniture and
subjective motion acceptance remain UNTESTED; CUA motion capture is stale.
[Before/after and exact scope](../assets/chair_approach_20261120/README.md).

## Eight Plates side seating contacts — 2026-11-20

DECIDED / IMPLEMENTED / INSTALLED TRIAL. Supersede V2 for human left/right
height35, base plus32 support variants per side. Lead foot rounds the chair's
front corner before lateral travel; the following foot then rounds the corner.
Extend the existing furniture contact fitter after retargeting/mirroring with
explicit pelvis/ankle curves and fixed-length legs. Keep Kimodo torso/arms,
standing/seated boundaries and breathing loop; replace the intersecting old
rise with the same cleared entry in reverse. Both transitions2.366667s. Root,
owner, reservations, front/other tiers/beast, controls and save schema unchanged.
All art parameters live in the V3 runtime recipe; no runtime IK or new bank.

TESTED:1944 actual body/table and1944 actual leg/chair triangle poses, both
ordinary Robert sexes/flanks and two placed chairs; old negative controls fail.
362 leg self-contact samples,66-group boundary/determinism/root contracts,
both-rig pose,58 continuity profiles, cell placements and KF parser pass.
Four real NPC cycles in isolated OpenMW complete seated/rise/grounded exit;
the placed admission solver selects LEFT from both tested approach positions.
UNTESTED: final native contact/appearance acceptance (later capture/input
surface was stale), native RIGHT/PLAYER/full profile/current-save replay,
other races/outfits/replacement furniture. Full restart required. No migration,
dependency edits, gameplay balance or localization change.
[Recipe, evidence and precise limits](../assets/furniture_motion_sources_20261119/kimodo_side_table_v3/README.md).

## Kimodo side seating V2 — superseded trial — 2026-11-19

DECIDED / IMPLEMENTED, TEST / NOT FINAL. User accepts the offline V2 direction
and requests an in-game trial. Install its right and mirrored left entries for
human `requiemchair{right,left}35`, including all33 existing support corrections
per side. Reuse `Animations/xbase_anim/requiem_chair.kf`; no extra runtime bank,
controller, event, registration or save state. Front entries, other heights,
beast bank, existing seated breathing loop and rise remain unchanged. Rear
bench overstep stays rejected/shelved. This is a scoped trial, not all-height
or beast adoption.

Extend the existing chair builder with explicit `--side-study`/`--rig`/staging
options and an authoring fitter. Normalize the study's mean/floor origin to
the existing seat-root frame (rootForward14); mirror motion deltas in actor
world X while keeping native side-specific bone binds. Blend the first0.16s
into the original standing key and the last0.48s into the original seated
key. Entry stays2.366667s; original installed entry was1.86s (the historical
V1 source preview was3.966667s, a different comparison). The naturalness change
is the trajectory/weight transfer, not a claim of faster installed playback.
Retain the native controller periods, group slots and loop/rise curves.

TESTED: deterministic fitted bank,66 group marker/boundary checks, unchanged
non-trial curve keys, finite/normalized/root-zero;362 original Robert leg-skin
poses without leg intersections. Both-rig pose/transfer checks,58 existing
furniture continuity profiles, OpenMW parser and five owner/admission/control/
reservation/tavern model suites PASS. In OpenMW0.51 ordinary Robert NPC Brara
Morvayn completes real shared-owner right35 and left35 cycles in Council Club,
including seated/rise/grounded exit; entry2.380/2.367s. Limited native phase
screenshots were inspected and retained; table/chair partly occlude front legs.

UNTESTED: native PLAYER/full-profile controls/current-save replay, other
characters/outfits/replacement furniture and full contact certification. Other
heights/beasts still use the prior assets. Ordinary config/settings and external
mods/engine remain untouched; the isolated demo copies the official engine
bytes and uses an owned config chain. No migration, new game strings, gameplay
balance change, commit or ZIP. User visual acceptance in game is pending.
[Trial, native evidence and reproduction](../assets/furniture_motion_sources_20261119/kimodo_side_v2/runtime/README.md).

## Furniture motion source studies — 2026-11-19 (historical offline stage)

DECIDED: shelve rear bench overstep after the user rejects its unnatural
movement. The first Kimodo side-entry study is also rejected as too cautious.
The initial side V2 proposal is offline; the later scoped runtime trial is described above.
IMPLEMENTED / GENERATED / OFFLINE REVIEW, NOT INSTALLED: keep the approach
upright, transfer weight with one lead/follow step, then move the pelvis back
and down into the chair; hands settle near the end. Eight authored full-body
keys over72 frames/30fps give a2.366667s native clip versus3.966667s in V1.
At half lateral travel the measured native pelvis drop is7.64cm versus24.49cm.
This is a changed trajectory and pose timing, not accelerated V1 playback.

Retarget onto ordinary unmodified Robert. Kimodo uses public constraints-only
in-betweening; convert SOMA constraints on CPU before float32/MPS transfer.
No text conditioning, SDK edits or official optional contact post-processing.
The old benchmark retains its offline IK/failure evidence but is not a
candidate for installation. Supplied Mixamo Sit To Stand/reversed lowering
remain references. Sitting Idle is asymmetric and still needs separate
pad-height/entry/rise fitting; it does not replace crossed-leg cushions.

TESTED offline: V2 deterministic/finite/normalized/root-zero/native-marker
checks, OpenMW KF parser and121 Robert leg-skin samples with no cross-leg
triangle intersections. The default side recipe still produces identical
constraints. Front/side previews and a shared4-second before/after comparison
were inspected. Preview framing keeps each body/fixture in view and comparison
labels on the correct screen side. V1 FBX/locomotion checks remain historical
evidence; they were not rerun for this profile-only revision.

UNTESTED: user acceptance of V2, native playback, real chair/table contacts,
mirrored entry,13 heights, beasts and cushion transitions. The diffusion model
approximates contacts (V2 raw key joint mean/max3.04/6.90cm, largest errors at
the right hand); leg-skin PASS is not full-body/furniture-clearance certification.
The existing furniture owner, installed13-height/three-route chair/cushion
resources, controls, reservations, RU/EN and current-save behavior are unchanged.
[Studies, failure evidence and previews](../assets/furniture_motion_sources_20261119/README.md).
[Side V2 recipe, comparison and checks](../assets/furniture_motion_sources_20261119/kimodo_side_v2/README.md).

## Smaller Netches and close tentacle contacts — 2026-11-17

DECIDED / IMPLEMENTED; tuning TEST / NOT FINAL. The user requests smaller
Netches, especially Bulls, with closer attacks instead of hovering high overhead.
Exact scope: `netch_bull`, `netch_bull_ranched`, `netch_bull_ilgn` and the matching
three `netch_betty` records. Native CREA scale is 0.65/0.85 respectively. The
existing animal builder changes only their XSCL in all three owned addons.
Stats, native Fight/Flee, scripts, disease/venom, quests and animation choice are
preserved. Peaceful-new-behaviour proposals are not part of this change. The
Fork quest's Giant Netch and corpse/third-party identities remain outside this
ordinary cohort; its [ground-access issue](QUEST_DUELS.md#fork-casting-restored-airborne-netch-access-pending--2026-11-01)
is not marked fixed.

Extend the existing `smallAnimals` native-only profiles, exact contact resolver,
`predator_attacks` executor and shared flying runner. No new controller, script
registration, mesh edits or external dependency edits. The native AI still owns
dispositions, combat selection, locomotion outside a correction and attack tempo.

| Profile | Native scale | START ray | Hit ray | Low contact height / forward offset at scale 1 | Maximum root-height difference |
| --- | ---: | ---: | ---: | ---: | ---: |
| Bull, all3 |0.65 |110 |130 |70 /100 |96 |
| Betty, all3 |0.85 |90 |110 |70 /0 |64 |

These are bounded rays from a configured low tentacle anchor, not body-surface
gaps or center reach. Native Bull collision extends far forward and excludes
the low tentacles; a ray starting at its root with short reach would never reach
a standing target before body collision. The base-scaled Bull anchor is 65 units
forward/45.5 up; Betty is 0/59.5. Multiply those offsets by reference `self.scale`
once; OpenMW's CREA scale is separate from that property. Do not use the generic
pathfinding-agent dimensions as proof of the Netch's real collider.

Horizontal ray fan is 0/±12 degrees around actual body yaw; native body pitch
does not turn the low tentacle hit into an overhead ray. Verify the root-to-anchor
segment too, so the forward offset cannot skip a wall. START and actual Hit both
enforce the height limit. Hit checks current physical intersection, consumes one
receipt per played attack1/2/3 and uses the existing Combat/venom receiver. A late
retreat, rear move, rise or wall can miss. Native pre-Lua success is suppressed
through the existing accuracy owner, avoiding duplicate effects/disease contacts.

Only a rejected native swing can request a bounded flight correction. It needs
a clear physical sight line and free control ownership, copies the target point
once, then uses the existing runner toward root height +16 and horizontal offset
90/75 for at most 1.2s. Native ground/flight collision still applies. Obstruction,
reaction, target/package change, timeout and another control owner stop the leg.
No hidden-target homing, teleport, collision bypass or new aggression logic.
Current saves retain serials and cancel transient attack/flight ownership on load;
no legacy migration. Interrupted native attacks do not replay.

TESTED: scoped models, native-record preservation/idempotence and six-source
OpenMW smoke with 47 owned contacts; [receipt](../data/animal_balance/20261117_netch_close.json).
A brief native screen inspection shows tentacles close to the camera, not a
complete silhouette/animation acceptance. Full ordinary play, tight terrain,
replacement models and native mid-correction save/load remain UNTESTED.

## NPC mechanics parity audit — 2026-11-16

DECIDED / IMPLEMENTED: independent weapon phases plus shared Hit-time target
selection and one affordable Normal/Power mode for damage, animation and Fatigue.
Native AI still owns attack choice, partial windup, pursuit and cooldown. Its
current Combat enemies are the only eligible Hit targets. No new tactical
abilities or perks are assigned. [Contract](COMBAT.md#npc-weapon-animation-phases--2026-11-16).

The [audit](../audits/NPC_MECHANIC_PARITY.md) inventoried89 PLAYER-only registrations
before this extension; weapon contact is now PLAYER,NPC. Contact/mode parity is
implemented with scoped model/native checks; movement commitment, ordinary-Run
Fatigue, assigned passive perks/training, consumables and missing spell lifecycles
remain separate proposals. These are not blanket authorization to change FINAL
rules or grant player perks to all NPCs.

## Kwama workers, warriors and queens — 2026-11-16 design

2026-11-22 pause clarification DECIDED / IMPLEMENTED; TEST / NOT FINAL. The
user meant the post-hit wait with native idle head movement and selected the
pause itself for correction. All3 warriors' minimum START interval is now1.3s
(was2s); phases remain0.42/0.18/0.50s. Nominal idle after recovery falls0.9→0.2s;
Hit→next START falls1.4→0.7s, subject to native frame/readiness and tempo modifiers.
No head animation replacement, new owner or change to damage/reach/venom/workers.
Four scoped suites and three Lua syntax files TESTED. Native smoke across all3
sources:22 owned contacts, START intervals1.319–1.340s, idle→next START0.202–0.239s.
[Timing receipt](../data/animal_balance/20261122_kwama_shorter_pause.json).
Visual acceptance remains UNTESTED; see [KNOWN_ISSUES](../KNOWN_ISSUES.md#kwama-behaviour-and-infection--2026-11-16).

2026-11-22 post-swing input fix IMPLEMENTED. User reports twitching after an
attack. The stand-off producer previously alternated Any/NoAttack while the
cadence owner separately vetoed premature animation and wrote NoAttack; the
last updater could therefore issue another input during cooldown. Before
pulsing, read `Combat.isRequiemCreatureAttackReady`, backed by the existing
`animal_combat` cooldown and playing-group check. Hold position with NoAttack
until both recovery playback and cooldown finish. Missing readiness keeps the
input released. No second timer, manual animation or new save fields.
Three warrior identities, both update orders, boundary timing, slow playback
and current-save cooldown are covered by real-owner integration models; the
old producer fails the cooldown-input regression. Seven scoped suites and five
syntax checks TESTED. [Native evidence and visual limits](../data/animal_balance/20261122_kwama_recovery_input.json).
Accepted native smoke:12 owned contacts across all3 warriors, START intervals
2.030–2.044s and81 stationary post-swing idle samples at the previous2s interval.
The user then clarified that the long idle pause itself was the complaint;
the input fix did not resolve that. Diagnostic-error runs are excluded.
This input fix retained64/80/56 reach and0.42/0.18/0.50s phases; the subsequent
pause change above supersedes its2s interval.

2026-11-22 reach retune DECIDED / IMPLEMENTED; TEST / NOT FINAL. The user's
follow-up screenshot shows that96/112/88 leaves too much space. All3 warriors
now use START/Hit/closing surface gaps64/80/56. Retain `nativeStandOff`, actual
Hit checks, phases/2s interval and all other stats/behaviour. Three scoped contact
models and three changed-file syntax checks TESTED. The post-swing input smoke
above also exercises current reach; full visual acceptance remains UNTESTED.
The November17 measurements below describe the superseded larger distances.

2026-11-17: the user accepts the Kwama pass, including the independent attack
phases, as complete for the current stage. Remaining coverage below is retained;
this acceptance does not claim additional tests or make TEST tuning FINAL.

2026-11-17 warrior reach follow-up: the user's screenshot reopens melee spacing.
All3 warriors initially used surface gaps96/112/88 (previously48/64/40),
superseded by the November22 tuning above. Workers/queens and timing stay unchanged.
Native Combat alone still approached to about16 in the measured terrain, even
though the previous START limit was48. `nativeStandOff` therefore extends the
existing contact executor and movement lease: within a clear physical START
witness, stop movement and pulse the public native attack control. The engine
chooses the clip and pays its cost; `animal_combat` owns the existing phases and
minimum interval. No manual animation or second damage path is introduced.
During a committed swing, hold its copied aim; actual Hit checks fresh geometry.
After the swing, retreat beyond START range, obstruction, reaction, death,
swimming, target/package change or another owner releases the lease. Existing
current-save ownership recovery cancels this transient hold; no migration.
Scoped models TESTED; native spacing/cadence evidence and acceptance limits:
[warrior reach receipt](../data/animal_balance/20261117_kwama_warrior_reach.json).

DECIDED / IMPLEMENTED. Scoped model checks and native behaviour/contact smoke
TESTED; full mine/quest, native save/load and visual acceptance remain UNTESTED.
Numerical tuning is TEST / NOT FINAL. Existing small-animal perception/runner,
native cadence, Hit-key contact and animal trait owners supply this pass.

- Workers: ordinary `kwama worker` and `kwama worker entrance` remain peaceful
  on approach, briefly watch for2s, then resume their authored routine. A real
  attack starts defensive retaliation. No unprovoked retreat or new poison.
- Infected workers: `kwama worker diseased` and `kwama worker blighted` attack
  after confirmed detection within1000, without requiring an initial hit or a
  separate close-intrusion warning. The existing actor's native Disease/Blight
  spellbook determines illness, checked every0.5s. Removing the disease (including
  native mine-queen cure scripts) switches to peaceful worker behaviour; renewed
  infection restores aggression. Cure ends disease-only aggression, not legitimate
  hit retaliation. The original scripts still own disease/quest progression;
  their Fight50/90 writes are normalized to configured0 so shared perception
  remains the first-contact authority. Illusion modifiers/ownership remain intact.
- Warriors: all3 reviewed sources watch confirmed visitors within900 and engage
  within450. Once admitted, pursuit has no distance/anchor leash and no continued
  requirement to stay within450. Visible targets remain pursued. Hidden targets
  supply only copied last-known evidence, with12s loss-of-evidence expiry; no
  tracking through walls, door teleport or new cross-interior pursuit. Death,
  invalid/different-space targets, inactivity and control owners still end or
  suspend the episode. Native NPC retaliation continues until its native Combat
  ends. Current-save Player pursuit remembers the opponent but resumes only after
  fresh confirmed sight, with no stale route/control restoration.
- Queens: all20 approved mine-queen sources, including blighted/cured/named
  variants, hold still without combat-facing turns and reject attacks even after
  a hit. Preserve native idle and all source quest/disease scripts. Shared runner
  can explicitly hold an immobile creature; it cannot grant locomotion. Contact
  receiver independently rejects queen payloads; native physical damage is0.

Ordinary record baseline (only queen damage changes in this pass):

| Family | Level | Health | Fatigue | Natural AR | Physical damage |
| --- | ---: | ---: | ---: | ---: | ---: |
| Worker | 3 | 120 | 150 | 40 | 30 |
| Warrior | 10 | 300 | 250 | 80 | 65 |
| Queen | 12 | 600 | 400 | 80 | 0 |

Worker Poison Resistance50%; warrior75% and existing venom5/s for5s; queen75%.
These existing resistances/stats and native movement speeds stay unchanged.
Blighted physical multipliers stay unchanged, including after a disease cure;
queen damage remains0 in every variant. Warrior poison keeps independent5/s
for5s doses per successful contact, as already approved. Foragers retain their
completed pass.

2026-11-17 follow-up DECIDED / IMPLEMENTED: shorten the minimum START intervals
and separate preparation, strike and recovery in the existing native cadence
owner. This completes the postponed proposal after the NPC weapon work.

| Attack family | START surface gap | Hit surface gap | Preparation | Strike to Hit | Recovery | Minimum START interval |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Worker, all4 sources |32 |40 |0.30s |0.15s |0.35s |1.6s |
| Warrior, all3 sources |64 |80 |0.42s |0.18s |0.50s |1.3s (2026-11-22) |

Total nominal START→Hit remains0.45/0.6s. Installed native clips have only
START/Hit/STOP markers; `nativeCadence.strikeStartFraction=0.6` splits START→Hit
at60% of its animation timeline. This is TEST tuning, not an authored text key.
At that cursor the existing playing clip changes speed, then Hit changes speed
for recovery. No replay, extra hit, or custom creature animation is introduced.
Speed ratios preserve the final applied slow/tempo multiplier once across all
three phases, regardless of Play-hook ordering. Switching is frame-bound; a
long frame may cross a phase boundary before its observer runs. Real Hit remains
the contact authority. A replacement missing phase keys uses total pre-contact
timing and existing cadence; missing Hit never manufactures contact.

Recovery no longer fills the cooldown. After the clip ends, the remaining
simulation-time interval only suppresses a new swing/its premature sound; native
movement continues. These are minimum intervals; native readiness may add time.
Misses reserve the same interval. Current-save state retains the phase of a
still-playing clip and remaining cooldown; a vanished/interrupted clip loses
its phase without replay. Shalk and natural-power families keep their prior
cadence. Scoped model/native timing checks are recorded in
[the follow-up receipt](../data/animal_balance/20261117_kwama_phases.json);
visual acceptance and native mid-attack save/load remain UNTESTED.

Both use actual Hit-key geometry; a late retreat/wall/side dodge can miss. A
rejected distant native swing closes toward gap24/56 for at most0.75s through
the existing navigator. No power or running-power attacks are added. Ordinary
worker notice650/leash1800/lost evidence6s; infected worker notice/attack1000,
leash2400/lost evidence8s. Warrior pre-combat disengage1800 does not cap pursuit.
All tuning is centralized in `balance_config`. Native Fight/Flee0/0 for these
27 sources; all3 owned addons rebuilt, with RU/EN names and source quest fields
preserved. First-exterior fixture now places a Worker left/Warrior right.
No old-save migration. [Native receipt](../data/animal_balance/20261116_kwama.json);
[acceptance](../KNOWN_ISSUES.md#kwama-behaviour-and-infection--2026-11-16).

## Peaceful Guars — 2026-11-16

Native correction smoke TESTED: ordinary and pack each show11 close-approach
samples with zero forward movement and no running; feral retains rush escape.
All three subsequently run after the real onHit callback. The hit is synthetic;
manual weapon input remains untested. [Receipt](../data/animal_balance/20261116_guar_passive_approach.json).

2026-11-16: after initial acceptance, the user reports unwanted pack-Guar
escape and clarifies that ordinary/pack Guars should only watch/turn when
approached. Correction DECIDED / IMPLEMENTED: `guar` uses `peacefulGuar`,
`guar_pack` uses `domesticGuar`, both with `approachEscape=false`. Only
`guar_feral` retains timid close-approach retreat/rush escape. Actual attacks
still cause escape in all three; native routines and foreign Follow/Escort
remain authoritative. This supersedes the earlier merely higher pack tolerance.
Scoped model checks TESTED; broader acceptance remains follow-up coverage.

DECIDED / IMPLEMENTED. All three Guars remain nonattacking; only feral Guars
retreat from unprovoked approach. Exact scope: `guar`, `guar_feral`, `guar_pack`.
Named Corky/Rollie/Tarvyn/White Guar and corpse sources retain their existing
stats, scripts and behaviour. Foreign Follow/Escort/Travel/control owners win.

2026-11-16 size follow-up — DECIDED / IMPLEMENTED: ordinary, feral and pack
Guars use absolute native scale0.85 through the existing central `nativeScale`
and creature builder. This is a15% linear reduction; placed-reference scales
still compose normally. Named quest/corpse sources are outside this pass.
Health, fatigue, armor, peaceful response and proximity settings stay unchanged.
Builder/syntax/movement model TESTED. Native fresh feral/pack actors render
at the reduced size and run at338/331 units/s in the straight-course probe;
existing0.82/0.90 speed multipliers remain unchanged. This is size/movement
coverage, not another full encounter acceptance. Details are recorded in
[the size receipt](../data/animal_balance/20261116_guar_scale.json).

Extend the existing small-animal observer/helper and shared movement runner.
For feral Guars, confirmed slow approach causes a brief watch, then a walking
step away inside personal space; confirmed rapid closing causes escape.
Ordinary/pack Guars only watch/turn briefly and resume their existing routine;
approach never requests a movement path, including renewed proximity after
settling. An actual actor attack causes escape in all three, never retaliation. Closing speed uses two copied sight
points against the same current origin; the Guar's own movement cannot invent
a rush. Existing perception still gates all visual reactions. Hit evidence
can identify NPC/creature threats without subsequent hidden target tracking.
Alternate reachable escape directions and bounded retries handle obstruction.
A short partial route near a fresh threat starts another leg. At safe distance,
hold briefly, release controls and resume native routine. No combat orbit,
power attack, armor penetration or attack cooldown is added.

| Setting | Feral | Ordinary / Pack |
| --- | ---: | ---: |
| Notice / personal space | 650 / 190 | Notice650 /450; retreat disabled |
| Walk-away leg / stop separation | 240 / 340 | Disabled |
| Panic distance / observed closing speed | 350 / 180 | Disabled |
| Escape leg / safe separation | 1000 / 900 | 1000 / 900 |
| Disengage distance / evidence lifetime | 2400 / 8s | 2400 / 8s |
| Watch / post-escape settle | 2s / 3s | 2s / 3s |
| Renewed threat distance while settling | 450 | No approach escape |

All values live in `creatures.smallAnimals.profiles.timidGuar/peacefulGuar/domesticGuar`.
Land speed multipliers0.82 wild /0.90 pack apply through the existing single Speed owner;
measured native straight running is approximately340 units/s, about10% above
the fixed neutral player run312. It is not a live player-speed match. Native
animation motion and terrain change instantaneous velocity. Health250,
Fatigue300, natural AR10 and level6 stay; ordinary-family physical damage50→0,
Fight0/Flee100, and native land/swim attack starts are vetoed. The shared land
runner accepts optional walking; existing consumers keep running by default.

Native onHit may queue Combat plus an anonymous return after the hit callback.
A finite exact-attacker receipt recognizes only new return packages alongside
that Combat; pre-existing anonymous quest packages remain foreign. Combat is
removed, the return stays queued while the escape owns movement, and native
routine resumes on release. Current save/load restores AI and clears transient
movement rather than resuming stale evidence; no legacy migration.

TESTED:19 focused Lua suites,4 syntax checks,25 builder tests, idempotent builder
and byte audit of all3 addons (only3 Guar damage/AIDT records per addon).
Scoped OpenMW: feral slow approach → walking retreat; hit callback → running
escape → safe-distance settle → release. Historical pack test: closer slow approach tolerated; rapid close and hit
produced escape. Approach escape is superseded by the correction above.
[Receipt and limits](../data/animal_balance/20261116_guar_peaceful.json).
Manually delivered strikes, native save/load, crowded/interior routes, quest
following in game and replacement animations remain UNTESTED. No claim of
visual polish or universal path availability. First-exterior test pair is now
feral Guar left / pack Guar right. RU/EN addons rebuilt; no new UI text.

## Base Morrowind NPC stat sheets — 2026-11-08

DECIDED / IMPLEMENTED. The restored sheets set eight native attribute bases and
the three base resource pools for 2,667 Morrowind NPC record IDs. This includes
named NPCs and records with hand-authored native stats. The roster excludes the
player, expansion additions and base IDs overridden in Tribunal or Bloodmoon.
New mod NPCs and creatures have no sheet. A replacement using the same scoped
ID receives its sheet. Native Luck is present as historical record data. The
seven visible attribute choices follow [Attributes](ATTRIBUTES.md).

Level one uses sex-specific race values, class favorites and the existing racial
resource modifiers. Each subsequent record level allocates +1 to two distinct
attributes and +5 to one resource. Allocation follows the recovered weights
for 76 classes and 53 profiles, choosing the largest outstanding allocation
in native attribute order or Health/Magicka/Fatigue order on ties. Starting
resource contributions stay fixed at level one. The compiler uses the official
master roster, the localized addon's race/class records and the developer
[balance weights](../../scripts/Requiem/balance_config_npc_progression.lua).
[Compiled values by record ID](../../scripts/Requiem/npc_stat_sheets.lua).

GLOBAL looks up the existing NPC catalog on activation and attaches a local
script with just that reference's row. Attributes apply first, then resource
bases after the engine has flushed its attribute writes. Wounded and depleted
NPCs retain their resource fractions and corpses keep zero current Health.
After initialization the two stored Magicka/Fatigue baselines allow the
existing derived-attribute update to correct OpenMW's automatic recalculations.
The correction accounts for spending, native Fortify Maximum Magicka, ordinary
modifiers and borrowed Fatigue. An independent direct base edit distinguishable
from the native formula becomes the new baseline. Current saves keep pending
initialization or completed baselines. Health and attributes are written once.
Skills, levels, equipment, perks, AI and regeneration use their existing owners.
[OpenMW 0.51 dynamic resources](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/creaturestats.cpp).

Rebuild from the repository with
`python3 tools/build_npc_progression.py --data-files "/path/to/Data Files"`. Add `--check` for
read-only verification or `--race-addon Requiem_EN.omwaddon` for EN parity.
Both localized addon inputs generate the same runtime table. Two original
non-ASCII IDs also accept their English encoding.

TESTED against the recovered CSV
(`382f2d7aeb61ac36eb594490f4e42b63b84b46e3cd605bd908ff3524c7f09cb3`).
All 29,337 original numeric fields match. Five references were also checked
in stock OpenMW 0.51, including the three bandits of Addamasartus.
[Native checks and remaining balance questions](../KNOWN_ISSUES.md#npc-stat-sheets--2026-11-08).

## Single-seat chairs and stools — 2026-11-04

2026-11-08 IMPLEMENTED: world cards and actual contextual actions share native
iMaxActivateDist and the same camera/surface metric. Separate per-action reach,
distance-gray rows and Move closer are superseded. Other permissions remain.
[Shared range contract](OPENMW_UI_EXTENSION.md#complete-world-actions-across-reach-boundaries--2026-11-08).

DECIDED / IMPLEMENTED. Activate a supported chair, stool or bench to sit. Activate again to
rise. In the confirmed player seated loop, Wait opens the ordinary targetless
native Rest chooser, retaining the same cell/property admission as standing;
a chair is never a bed target. Closing the chooser keeps the character seated.
Physical WASD and rebound movement actions start the existing rise in either
stable seated or bed-resting poses. Do not respond during menus, pause, entry
or pose restoration. Getting up cancels a pending property permission so its
late reply cannot reopen the chooser. No extra reservation or camera owner.
Each placed seat holds one actor, including a wide bench. A shared global reservation
is granted before movement, held during sitting and rising, and released on
exit. Requests for the same reference in one update are resolved in arrival
order. A late placement or release must match the actor and request number.
Separate references of the same chair model can be used at the same time.

Ordinary TES3 chairs are statics. Player activation uses the visible reference
under the interaction ray, normal activation reach and the bound Activate
action. The existing contextual prompt offers Sit down in RU and EN. The
camera frames the chair during approach and allows orbit once seated. The actor
walks to the entry of the chosen animation. An open chair uses a frontal
approach. If that walk fails, its frontal animation can start directly and
rising returns the actor to the position from which the chair was used.

2026-11-07 UI refinement, extended2026-11-08 — IMPLEMENTED. The confirmed player seated loop shows
the shared bottom Wait, Activate / WASD Get up and orbit controls instead of a one-time message. The
optional HUD hides resource meters/captions for the whole furniture scene and
restores them when it ends. Native action bindings, reservation and camera keep
their existing owners. [UI contract](UI.md#furniture-resource-visibility-and-controls--2026-11-07).

NPC seating is opt-in. From a script, send
`npc:sendEvent('RequiemUseChair', {chair=chair})` with the placed reference,
then `npc:sendEvent('RequiemLeaveChair')` to rise. On that NPC,
`I.RequiemChair.isSeated()` reports the confirmed sitting loop. Idle NPCs
keep their existing AI packages. The Seyda Neen timetable uses the same chair owner. Unlike
sleep, sitting is ineligible for Nightmare. Hostile contact, death or external
displacement ends the scene. Current saves keep reservations, phase, pose
progress, camera and exit. On load the actor refits to the physical seat before
resuming the saved animation segment.

2026-11-09 — DECIDED / IMPLEMENTED. Check final shin/foot clearance for all
seats, including freestanding benches, with horizontal side-face rays as
well as vertical probes. A clear lateral entry does not establish that the
seated legs clear the wall. Existing bench selection tries the opposite
facing/other point when this pose is blocked. Reuse the current clearance
config; no added balance values. Property watch yields for the entire chair
scene as it already does for beds, including hearing turns and pending leases.
The original user log has a Brara Morvayn `HEARD_TURN` while visiting her seat.
Model regressions cover blocked-facing selection and furniture control ownership.
The existing lateral dining support/exit permission is shared through
`chair_motion.canEnter/atFlank` by the live chair owner and placed audit;
the extraction changes no gameplay permission or tuning. A forced geometry
pose without that callback does not establish real chair admission.
[Placed-object audit and native acceptance](../KNOWN_ISSUES.md#placed-furniture-audit-and-morvayn--2026-11-09).

2026-11-16 — DECIDED / IMPLEMENTED. A fixed-facing chair near an actual table
uses the existing dining support and lateral animation path: try the nearer
supported flank, then the opposite flank. If neither is usable, refuse entry;
do not fall back to a frontal standing position through the table. The shared
solver now forwards standing/exit admission for these chairs too. Body, shin,
armrest, sweep, upright and reservation checks remain. Freestanding chairs,
backless stools and bench detection retain their existing choices.
`balance.chairs.chairTableReach={16,30,43,56}` recognises a tabletop just beyond
the front standing key; the bench probe distances remain16/30/43. No new clips,
owner, dependency edits or migration. Both rigs reuse the existing support-height
compensation and saved side/exit fields.

TESTED focused solver/placement/player-input/reservation/tavern regressions.
In the Council Club all four compact dining chairs passed32 native approach
admissions and8 actual sit/rise cycles on ordinary/beast rigs. Native animation
queries confirmed left/right35 clips and grounded standing after every rise.
Other table/chair combinations, current-version reload and a full-profile player
replay of this new layout remain UNTESTED.
[Placements and evidence](../assets/requiem_cities/balmora_council_club_seating_water.json).

2026-11-19 — DECIDED / IMPLEMENTED. Recognise `desk` as well as `table` tokens
in nearby record IDs or meshes. Writing desks use the existing lateral
work-surface entry, supported exit and compensation, with unchanged reach,
clearance, reservation, animation and save fields. Galbedir's placed writing
chair exposed the missing classification: the frontal path failed actual
sit/rise. TESTED solver/bridge/tavern/cushion regressions and an old-code
negative control;8 native approach admissions and2 actual sit/rise cycles on
standard/beast rigs pass. Other combinations and full-profile PLAYER/save-load
acceptance remain UNTESTED.
[Guild evidence](../assets/mages_workshop_20261119/receipt.json).

2026-11-15 — DECIDED / IMPLEMENTED. A seating reference's local +Z must remain within `balance.chairs.maxTiltDegrees=15` of world up. The common model profile and cached seat-fit path share this check, so fallen/inverted chairs, stools and benches do not advertise or admit seating for player or NPCs. Existing profile-loss cleanup also releases a scene/reservation and restores controls if its furniture overturns during use. Slight placement slopes and arbitrary upright yaw remain valid. No new localized text or dependency changes.

TESTED model regressions cover all three furniture families, cached fits, yaw/slight slopes and 16/88/90/180-degree tilt, plus the actual Player owner's release/control cleanup. Native OpenMW confirms refusal at88/180 degrees and admission for all26 Eight Plates seats on both standard/beast rigs. The corrected chair0x00dcb4 also has a focused native sit/rise and floor-support check. [Placement correction](REQUIEM_CITIES.md#overturned-dining-chair--2026-11-15).

22 measured models cover ordinary single chairs and backless stools in the
active world, including the Skaal chieftain's chair and placed Tamriel Data
models. Profiles use the seat centre, height, front edge and backrest direction.
A backless stool faces the approach. Both third-person rigs have authored
lowering, seated breathing and rising clips with ankle and wrist targets.
Player/NPC scale and actual collision height select the clip. Kneelers, thrones
and Karstaag's giant furniture remain outside the reviewed set.

### Benches and clearance under tables

Twelve additional placed static bench models use the same sit/stand events
and global reservation. Bench profiles specify safe points along the plank,
including the intact portions of the broken Ayleid bench and the curved
Mournhold bazaar bench. A bench alongside a table seats the actor looking
at the table, with the feet under the top. The approach may be from the
outside aisle. Test both long sides for an actual table within foot reach,
then choose the nearest usable position to the activation hit or NPC.
Straight planks have intermediate places between their measured end markers
so knees and shins can clear the supports. When all table-facing places
are blocked the request is refused. A freestanding bench still faces the
approach. All positions on one reference compete for the same reservation.

Check the seated torso and lap, then the space occupied while lowering or
rising. If a tabletop blocks the frontal motion, try the nearer flank and
then the opposite flank. Left and right clips step around the chair, swing
the legs into position and rise on the same flank. A stalled side approach
requires a grounded actor near that flank or a verified landing there.
Keep that floor position through save/load. If all three motions are blocked,
or the tabletop cuts into the seated torso, the seat has a noun-only card.
Activation checks geometry again before placement and after horizontal
settling. The side motion also checks the chair's own arms and planks.
Distances follow actor scale and race height.
At the end of the walk the actor turns on the floor. The reservation owner
coordinates the collision move with a matching standing pose on the same
rendered frame. The feet hold their world position while support settles,
then the actor takes a final stride to the first key of the chosen sit clip.
A dining table can support the collision capsule above the visible plank.
The standing pose compensates for that height on both third-person rigs.
Current saves retain the last step's origin and elapsed time.
The chair clips place the elbows nearer the ribs, roll the forearms toward the
thighs, and keep the rig's neutral wrist rotation throughout the sitting loop.
[Game checks](../KNOWN_ISSUES.md#single-seat-chairs-and-stools--2026-11-04).

## Natural furniture motion — 2026-11-16

DECIDED / IMPLEMENTED. Extend the shared furniture owner and native KF
transport. Chairs no longer advance by repeatedly freezing poses on a4-unit
grid: a single moving stride reaches the exact front/left/right standing key.
The neutral transfer sampler uses2-unit X/Y spacing split into four short
KF ranges, retaining vertical float precision. Each KF has its own zero-blend
sidecar for the compensating stance. A wildcard beside one KF does not cover
the other source files; smoothing the compensation after the physical move
caused the user-reported upward/downward pop. Generation and native silhouette
regressions now cover this boundary. Horizontal offsets use actual
race width; vertical offsets use height. The existing deferred collision move
still matches the rendered stance on its cue.

The physical walking owner ramps movement, damps steering and finishes within
3 units of the final waypoint (intermediate gates remain12). NPC bed Travel
hands off to this motor when it stops short. The final floor turn eases to
0.5 degrees at up to100 degrees/s, allowing4 seconds before its timeout.
A failed visible route cancels rather than starting a distant visual glide.
After normal chair/PLAYER bed rise, cue the matched floor transfer and play
the shared floor stride; only then release controls/AI and the chair lease.
Current saves retain deferred cues and continuous stride progress.

Bed/chair contact targets now have monotone cubic tangents, sampled with IK
at30Hz while preserving authored contact keys. Soften full arm extension and
keep an outward elbow plane through an upper-bunk pull. Left/right ankle
targets retain their anatomical sides when rolling onto the mattress; the
kneeling entry gives the lower legs space. Blend the exact neutral limb
rotations at standing endpoints. Entry/rise take20% longer; idle breathing
keeps its duration. Ordinary/beast rigs share the choreography, with cyclic
limb tracks across support tiers and a separately translated pelvis.

TESTED: focused actual-owner Lua models,9 Lua syntax checks, both-rig asset
splice/pose tests and36 joint-trajectory profiles (all14 directional bed groups plus
four representative chair/support routes per rig). These numerical checks
cover continuity, stand/loop seams and coarse forearm/calf/opposite-limb
separation; they do not certify skinned meshes. Native visual and placement
acceptance is recorded separately in
[KNOWN_ISSUES](../KNOWN_ISSUES.md#natural-furniture-motion--2026-11-16).
Full-profile PLAYER use, arbitrary outfits/body/furniture replacers and every
placed scene remain UNTESTED. No record/localization/dependency changes or
old-save migration.

### Last approach steps and foot plants — 2026-11-16 follow-up

DECIDED / IMPLEMENTED. User review found that smooth pelvis travel still
looked like sliding between the walking waypoint and the furniture's first
standing key. The old stride merely swung the legs forward while both feet
translated with the pelvis; it had no stationary support contact. The earlier
endpoint/transfer tests did not measure this defect.

The eight existing stride families now solve directional ankle contacts through
the common IK builder. One foot plants while the other lifts and advances;
the leading side opens a lateral shuffle instead of crossing the feet. Both
finish in the existing neutral standing key. A shallow weight shift accompanies
the steps and its final neutral blend raises the pelvis with the lengthening
legs. All bed/chair/cushion approach and floor-return owners reuse these clips.
Existing reservations, floor support, deferred root matching and camera remain.

Central `furnitureStep.finalStepSpeed=64` replaces88. The native clock driver
now tracks remaining distance by elapsed `dt` and compensates actual KF clock
debt. Multiplying speed by a count of repeated float samples could accelerate
the route, especially at low speed/high frame rate. Current saves retain the
remaining distance. A blocked, unsupported or out-of-compensation bridge now
refuses instead of replacing the real feet origin with its goal; each owner
cancels that entry. No engine/dependency changes or old-save migration.

TESTED models/assets: stationary support windows on16 both-rig directional
profiles (maximum drift0.088 model units; old assets fail at12.92), noncrossing
feet and floor clearance;48 quantized-clock pace cases at30/60/240fps;
eight-family endpoint checks, nine owner/consumer suites and reproduction.
Native acceptance and remaining scope:
[KNOWN_ISSUES](../KNOWN_ISSUES.md#furniture-foot-plants-and-last-approach--2026-11-16).

### Dining capsule support before placement — 2026-11-16 follow-up

IMPLEMENTED. The Lucky Lockup PLAYER report exposed a different pop from the
earlier missing-sidecar defect. A table edge missed the single centre ray but
overlapped the standing collision capsule. Physics lifted the root again after
the matched placement; the compensating neutral pose caught up one frame late.
Predict external support across the actor's actual capsule footprint before
queuing that existing transfer. Nine central/cardinal/diagonal rays ignore the
seat and retain the common floor-normal criterion. Central
`chairs.supportProbeRise=64` replaces the unrelated32-unit walking-step bound
for this support query and its GLOBAL admission. Open furniture, choreography,
reservations, floor-return positions and the existing deferred cue remain.

TESTED: seven scoped owner/placement/control/bed suites; actual PLAYER `onFrame`
in isolated OpenMW0.51 on the two placed Lucky Lockup upper-floor chairs
0x2419/0x241a, each approached from both sides. The negative control reproduces
a25.5-unit secondary root lift and36-unit projected head pop. All four corrected
neutral placements remain within2 projected units, with secondary lift under2;
eight entry/exit transfer windows pass the existing12-unit bound. Rendering
rays use2-unit bands. This is actual skinned PLAYER evidence, not just completion
or NPC lifecycle logs. Full gameplay UI/current-load/race/outfit/replacer
coverage remains UNTESTED. [Evidence and limits](../KNOWN_ISSUES.md#dining-chair-player-support-pop--2026-11-16).

## Floor cushion sitting — 2026-11-16

DECIDED / IMPLEMENTED. The sixteen native Static floor cushions (nine square,
seven round) use the shared chair actor and global single-occupant reservation.
Normal Activate offers sitting; Activate/movement rises, Wait and the optional
HUD/camera follow the existing furniture contract. Portable MISC pillows are
not seats. No new owner, script registration, records or external asset edits.

Own ordinary/beast KF families lower the body, fold the legs and hold a relaxed
cross-legged breathing pose. The common contact IK builder interpolates outward
knee planes as well as ankle/hand targets. Cushion clips
have their own zero-blend sidecars. Reuse the continuous chairfront/floor
transport and neutral compensation, including current-scene serialization.

2026-11-17 — DECIDED / IMPLEMENTED. User review rejected the reversed-entry rise:
it raised the pelvis while the legs were still unfolding in the air. Author a
separate rise: brace on the pad, clear/plant the right foot, clear/plant the left,
shift forward over them, extend the legs and collect the rear foot with a small
lift. Entry likewise lifts the first foot clear of the pad edge before planting
it, transfers onto a hand/leg support and folds the second leg. Floor contacts
remain fixed during weight transfer. Entry3.7s/rise4.55s replace2.9s/2.9s;
the2.4s idle and standing splice stay unchanged, within the existing6s rise timeout.
The shared authoring IK optionally decouples knee-plane lean from torso lean:
cushions keep the leg plane in pad space while leaning to press on it. Other
families retain their previous default and reproduce their shipped bytes.

TESTED assets:18 ordinary/beast cushion height profiles require sustained
stationary floor plants and no premature hip rise; the old asset fails this
regression. All58 furniture trajectory profiles pass continuity/stand/loop/
coarse limb checks. Bed/chair/stride assets reproduce unchanged. Native visual
and PLAYER acceptance is recorded separately in the linked KNOWN_ISSUES entry.

The measured square pad is104×80 with a13.83 top; round pads have radius43.54
and top26.98 (model units). Admission tolerates at most1 degree of tilt, checks
five base supports within5 units, samples scenery across the full footprint
every8 units plus horizontal side probes, and intersects loose-item/other-actor
world bounds with that footprint. This catches nonphysical small items between
rays. Exclude only the intended actor. The same checks run in the preview and
again before placement; dynamic admission is never saved as a permission.
Square pads face either broad edge; round pads face the approach. Actor-relative
footprint and height limits reject pads outside the supported choreography.
All runtime tuning lives in `balance.chairs.cushions`; model geometry stays
in the existing measured profile table. RU/EN titles share the normal Sit action.

TESTED:16-profile actual-solver model, shared chair/player/reservation/bed
consumer suites,58 trajectory profiles on both rigs and generator reproduction.
Native acceptance/limits are recorded in
[KNOWN_ISSUES](../KNOWN_ISSUES.md#floor-cushion-sitting--2026-11-16).
Whole-world placements, arbitrary body/furniture replacers, full-profile
PLAYER menus/camera and native current-save reload remain UNTESTED.

## Settlement schedules, quest conversations and night locks — 2026-11-04

DECIDED. An objective to speak to an NPC leaves their daily routine in control
of their location. The player can find the speaker at work, at home or on the
way. In Seyda Neen this applies to conversations with Hrisskar and Foryn.
A scene that requires a particular place, time or movement can temporarily
take priority for its participants.

DECIDED. The owner locks a private home after leaving it, opens it on
return, locks it on going to sleep and opens it on waking, including an
interrupted night. Spending time at home awake keeps it open. Merchants
can close dedicated shop entrances outside business hours. Guilds, temples, taverns and other
public venues retain public entry throughout the night. Classify each entrance
by the space it serves. Arrille can finish trading while the entrances shared
with the tavern stay available. A reviewed separate entrance serving only a
private home or shop is eligible for its own closure. The
[property catalog](PROPERTY_CATALOG.md) supplies building context. A MIXED
cell or the presence of a merchant alone cannot identify such a door.

### Base-game settlement schedules

DECIDED / IMPLEMENTED. The same priority packages serve the cities and
villages of Vvardenfell, inhabited forts, mining settlements, estates and
the four major tribal camps. Only placements originating in Morrowind.esm
enter the roster. The [settlement register](SETTLEMENT_SCHEDULE_REVIEW.md)
lists every territory and the individual cases awaiting review. An ancient
stronghold or a quest-built estate may have only native assignments.

The rebuild reads placed identities, reciprocal doors, service records,
usable furniture models, ownership, original AI and script references.
A unique personal bed can drive sleep. A named single-household dwelling
can drive daytime home visits even when its bedding is unassigned. Shared
or rented sleeping places with unclear access need review. Single ordinary entrances may be
managed for confirmed private homes. Yurt flaps,
public inns, guilds, shared entrances and keyed or trapped doors retain
their original access. Dedicated vendors' Barter and spell sales close
overnight, including shops whose physical entrance still needs review.

DECIDED / IMPLEMENTED 2026-11-07. At 22:00 a dedicated shop locks each
verified public-facing entrance. At 06:00 it releases each lock it owns.
The keeper can already be in bed or still walking there. The inside exit
remains usable. Each exterior latch has its own saved state. A picked door
stays open for that night, including after loading. A later night starts a
new closure even if the settlement was unloaded all day. Pre-existing
unowned locks keep their own state. Shops with other households or
unresolved access are listed in the [settlement register](SETTLEMENT_SCHEDULE_REVIEW.md).

A guard assigned to one of these shops uses the existing night watch
package to go on duty in the street, plaza or common gallery outside the
shop. The generator selects a connected Morrowind.esm walking point clear
of door landings and occupied posts. At opening time the guard returns to
their original position inside. Guards in temples, taverns and garrisons
continue their existing duties. The base catalogue has 58 such shops,
70 managed entrances and 24 shop guards with distinct night assignments.

Civilian home breaks, visits to local shops and taverns, and afternoon
outings use the existing clock. Each shop and inn has its own dated visitor
rotation. Locally reachable venues are ranked using their district and
exterior entrances. Outdoor social visits recur every three days for eligible
residents. Staff and miners use their workplace and local rest points.
Nearby guards of the same faction can exchange posts in pairs. Transport
stays available. A resident with no suitable bed spends the night awake.
Prisoners, slaves, hostile actors and restricted placements keep native
control. DECIDED / IMPLEMENTED 2026-11-09. A quest reference, legacy script
or authored AI package alone does not exclude an ordinary resident from
sleeping. The 220 formerly excluded placements now keep native daytime AI
and use the existing night packages for personal beds, faction berths and
public shelter. With no valid night destination they fall back to native AI.
Current Follow/Escort/Travel, combat and other active owners take precedence
in the local controller. Explicit scene conditions also yield to Galbedir's
running sabotage movement, the sleepers' active night encounters and the
confinement of Varvur Sarethi or Delyna Mandas until their rescue reaches
stage 70. After the condition ends, the ordinary night packages apply again.

DECIDED / IMPLEMENTED 2026-11-08. In Pelagiad, Ahnassi trains visitors at the
Halfway Tavern before the invitation and spends the night in the single bed
in her house. Her reviewed entrance is the level-45 keyed door `0x000dbe`.
Only the placed resident can cross it while locked. Her routine leaves the
lock, the quest key and the shared bed's original ownership intact. The
existing furniture reservation governs use of this bed by either occupant.

At stage 33 of `Romance_Ahnassi` the original script controls her disappearance.
Accepting her invitation in the ordinary dialogue grants the original house key
and advances the quest to stage 80. As soon as the conversation ends she walks
out of the Halfway Tavern, crosses Pelagiad and enters her house. The Requiem
override of `MoveAhnassi` immediately stops that script. The residence package
handles travel. When Ahnassi's cell unloads, it estimates the remaining time
to the current door from her last position, its arrival radius and her walking
speed. Each leg has its own deadline, retained across saves. Returning to her
cell resumes visible walking. The player can follow her or use the key to enter
first. Her daytime meeting point is upstairs, and at night she uses her bed.

At stage 80, asking about a gift outside the house gets a short invitation to
continue at home. Once Ahnassi is inside, the same topic opens the original
conversation about Senyndie. Its Continue choice advances the journal to 81.
The location check uses the speaker's actual cell, including when the player
reopens the topic during the conversation that granted the key.

DECIDED / IMPLEMENTED 2026-11-07. A personal bed takes priority. An
off-duty member without a personal bed can sleep in an available bed owned
by their faction in the same settlement. The placed bed must be reachable,
have no personal or conditional owner, and admit the NPC's current faction
rank. Expulsion removes access. Individual rooms and locked routes keep
their access rules. The scheduler prefers a local bunk, tries other eligible
bunks when it is occupied, and saves the chosen bed and berth for that night.
The two standard common bunk models provide a lower and upper berth. A
faction member can occupy either tier when its separate reservation is free.
The existing furniture system arbitrates actual occupancy, including the player.

In Fort Pelagiad, Angoril (Imperial Legion) owns the bed by his belongings
and Ygfa (Imperial Cult) owns the bunk in her room. Requiem records both
owners on the placed beds. Shadbak gra-Burbug (Imperial Legion) can spend the
night at the Halfway Tavern. The four beds in the South Wall belong to the
Imperial Guard NPC record. On-duty guards keep their watch.

DECIDED / IMPLEMENTED. At night an off-duty resident without a home or
available faction bed seeks the closest reachable public room with a guest vacancy in the current settlement.
Recognised homes without personal bedding retain their usual night routine.
Disputed households, quest control, watch, the lighthouse duty and transport
keep their existing packages. Eligible shelters are explicitly marked inns,
temples, chapels, guild halls and other public interiors. A private yurt or a
closed shop does not become a shelter. An evening visitor needs a guest
place to stay overnight, even when already inside.

The planner compares walking distances from the NPC's current position
through reciprocal door landings, including public corridors. It checks the
chosen route for missing, locked or trapped entrances and can try another
door or venue. Each of the 59 rooms has an individual overnight guest limit
in `balance_config.settlementSchedule.nightGuestLimits`, keyed by its original
cell name. The settings range from 1 to 12 guests. A ten-night replay identified
nine settlements where accessible rooms filled up. Six Fishes now admits ten
additional overnight guests, the Imperial Chapels six and Arrille's three.
[Coverage and remaining shortfalls](../KNOWN_ISSUES.md#overnight-guest-limits-and-prisoner-placements).
A place is reserved when a resident chooses the route. The saved route holds
that place while they travel and across reloads. Its release makes it
available when they receive another duty or a bed, die or leave the settlement
under their own control. The new night starts a new allocation. Original
occupants of the room, assigned beds and guard duties use no guest place.
With all eligible rooms full or unreachable, the regular local night
activity applies. At 06:00 the daytime packages take over. An
available public seat uses the ordinary single-occupant furniture rule.
Guests can spend the night standing. [Coverage and open cases](SETTLEMENT_SCHEDULE_REVIEW.md).

Only the player's current territory is dispatched. The global script
processes at most 16 residents and wakes at most one unloaded resident per
update. Purely local duties can wait until the room loads. Routes can pass
through the street, canton plazas, waistworks and explicitly identified
public corridors. Each hop validates both placed door references and their
actual destination cells. Switching settlements cancels the pending sweep.
Current saves retain journeys, interrupted nights, locks and the weather
context. [Verification](../KNOWN_ISSUES.md#base-game-settlement-schedules).

DECIDED / IMPLEMENTED 2026-11-06. Same-cell bedroom doors can have explicit
`bedroomDoors={{placedDoor,originalLockLevel}}` access on a placed resident.
Uulernil (`0x001db0`) has reviewed access through `0x00b994`, the level-10
ownerless door to his personally owned bed in Pelagiad. The generator verifies
this binding against Morrowind.esm. An owned bed alone grants no access to
other locked rooms in the building.

During a visible bed approach the existing door probe requests ordinary
activation of the first physical door on the route. A locked request goes to
the settlement owner, which checks the placed actor, current schedule package,
assigned bed, exact reviewed door, original level, proximity and current
key/trap/script/faction/ownership exceptions. On passing an opened doorway,
the resident closes it behind their cleared collision body so the open leaf
does not obstruct the bedside aisle. Native AvoidDoor can temporarily run
above that same owned Travel without cancelling sleep. Opening and completed
passage restart the existing approach timeout. The passage lives in the
current bed assignment across save/load. Door interaction shares the existing
Property Watch probe timings; Property Watch receives no unlock permission.
The same reviewed access serves schedule walking inside the home, including
the morning trip back to the counter from a bedroom that remained locked
during an off-screen night.
This is access and physical door use. It adds no scheduled relocking of
interior rooms; existing private-front-door sleep/wake rules still apply.

#### Ночлег в фортах Вварденфелла

Проверка 2026-11-07. В выборку вошли 173 размещения NPC и 85 спальных мест
в 38 интерьерах базовой игры. Проверены пять остальных имперских фортов,
Призрачные Врата, заставы Альд Велоти и Маар Гана, обе крепости Молаг Мара
и Тель Вос. В Эбенгарде учтены также соседние гарнизон стражи, канцелярия,
часовни и здание Совета. Пелагиад разобран выше.

В Morrowind.esm сверены владельцы кроватей, личные вещи, исходные позиции
и двери камер. Ночные пакеты проверены на десяти игровых сутках. Для проверки
фактических перемещений использован отдельный профиль OpenMW 0.51 с базовым
мастером и текущими скриптами расписаний. В каждом поселении работала полная
очередь жителей. Ниже указаны фактические назначения и помещения при пропуске
времени ночью. Порядок занятия общих коек может изменить состав посетителей
трактира. Видимый путь к каждой постели и анимация сна в этот аудит не входили.

**Кто дошёл до трактира**

За проверенную ночь в четырёх трактирах оказались 17 NPC из выборки.
Ни у одного в базовой игре нет кровати, записанной лично на него.

| Исходное место | Где оказались жители в проверенную ночь | Что есть в исходном помещении |
|---|---|---|
| Гнисис, казармы и форт Дариуса | В трактире Мадач оказались Аллиан Карбо, Вертильвиус Кинес и Вантустиус Пундус из казарм, а также капеллан Огрул, Шаркуб гро-Хашнар, Муг гро-Дулоб и Улюмфа гра-Шароб из форта. | Четыре койки форта заняли Опцио Бологра, Думбук гро-Болак, Вариан Ангиус и Стриллиан Макро. В самих казармах остались ещё четыре кровати без владельца. Сам генерал Дариус изначально находится в трактире. |
| Эбенгард, гарнизон Легиона Хищной Бабочки | До «Шести Рыб» дошли Ландорум, Небия Амфия, Эрвона Барис, Алоди Джес, Норринг и Джошур. | Пять коек Легиона были распределены. Три спальника на тюремном этаже записаны на кузнеца Сироллуса Саккуса. Сам он получил фракционную койку. |
| Молаг Мар, Крепость Стражей | Вувил Сеним и Ульмс Дратен дошли до «Отдыха Пилигрима». | Пять кроватей и тюремный спальник записаны на Бирера Индарама. Размещение обоих NPC описано ниже. |
| Маар Ган, застава | Седрис Омален и Арвзо Тарен дошли до трактира Андуса. | Все три кровати заняли их именные владельцы — Альдс Баро, Сарин Саротриль и Нулено Тедас. Оснований передавать эти места уходящим NPC не найдено. |

**Заключённые базовой игры — DECIDED / IMPLEMENTED, 2026-11-08.** Городское
расписание оставляет их под управлением исходной игры круглые сутки. Квест
может освободить или переместить персонажа. Расписание не возвращает его
принудительно в камеру и не бронирует ему место в трактире или казарме.

Проверка охватила 1 943 размещения в 64 территориях. У 12 NPC есть исходный
скрипт заключённого, ещё пять размещений в зданиях смешанного назначения
закреплены вручную. В гарнизоне Хищной Бабочки у Алоди Джес, Норринга и
Джошура есть приветствия для этого гарнизона, а двери камер заперты на 75.
Вувил Сеним находится за решёткой с замком на 55 в Молаг Маре, рядом со
спальником Бирера Индарама. В Центральной башне Тель Воса пленный легионер
`imperial guard_prisoner` стоит за решёткой с замком на 35. В самой тюрьме
Тель Воса Дро'Зхарим стоит внутри камеры, а вооружённый член Дома Телванни
Голер Андрети стоит снаружи, со стороны коридора. Голер сохраняет свой пакет.
Квестовые пленники в закрытых зонах, в том числе Фрелен Аквес в Вивеке,
сохраняют исходный AI. [Проверки](../KNOWN_ISSUES.md#overnight-guest-limits-and-prisoner-placements).

**Спорные случаи для отдельного решения**

| Место и NPC | Факты | Что предстоит решить |
|---|---|---|
| Гнисис, четыре кровати казармы (`0x04c8bd`–`0x04c8c0`) | У всех четырёх нет владельца. Подушки у каждой принадлежат Легиону. Рядом лежит легионное снаряжение. Личные стол и сундук Думбука находятся выше спальных мест. | Считать ли четыре кровати общими койками Легиона. Связи отдельных кроватей с конкретными солдатами не найдено. |
| Гнисис, капеллан Огрул (`0x002fa4`) | Состоит в Имперском культе. Четыре койки в его здании принадлежат Легиону и стоят в ряд. Ближайшая к ним личная вещь Огрула — сундук с зельями более чем в 1 000 игровых единицах. | Оставить трактир или отдельно предоставить капеллану место при гарнизоне. Оснований закреплять конкретную кровать не найдено. |
| Эбенгард, Небия Амфия (`0x0241ac`) | Её сундук с зельями стоит в 139 единицах от крайней койки `0x0241a2`. Все пять коек стоят в ряд. Рядом с другой койкой находится аналогичный сундук Фанильдила. | Считать это служебными сундуками или дать их владельцам предпочтение при выборе койки. Признаков отдельных спален нет. |
| Молаг Мар, Ульмс Дратен (`0x040035`) | Две кровати (`0x03ba69`, `0x03ba6a`) стоят почти на равном расстоянии от его исходного места. Обе и вещи рядом принадлежат Биреру Индараму. | Может ли Ульмс пользоваться одной из этих кроватей. Конкретное личное место по данным не определяется. |

**Остальные размещения.** В фортах Пёстрой и Лунной Бабочки четыре и
три легионные койки соответственно. Служащие, которым места не досталось,
могут провести ночь в самом форте. В Волверин Холле три койки принадлежат
Гильдии бойцов, в Гильдии магов кроватей нет, а поблизости доступно Имперское
святилище. У Призрачных Врат внизу Башни Заката семь спальных мест без
владельца и два места Талуро Атрена. У жителей также есть доступ к храму.
На заставе Альд Велоти четыре кровати записаны на Седама Омалена. В казарме
Тель Воса обе кровати принадлежат Цидиусу Каро, Кания Мико и Люспиниан
Хертариан могут провести ночь в Башне Служб. В редоранской крепости Молаг
Мара обе кровати записаны на Хакара, а местные жители могут уйти в храм.

### Seyda Neen daily routines

DECIDED / IMPLEMENTED. The timetable covers the 29 placed NPC references
in the two named town exterior cells and 13 interiors. The two introduction
guards at the ship and dock retain their native scripts. The three officers
in the Census and Excise Office take up their routines after chargen. A
despawned or dead resident stays absent. Vodunius's completed departure
takes precedence even before his script disables him on a cell change.

DECIDED / IMPLEMENTED. Each placed NPC uses its role's ordered list of
packages in `scripts/Requiem/seyda_neen_residents.lua`. Put an individual
override before the role list when a scene or a native quest needs control.
The planner checks the entries in order. An entry can specify time of day and
weather, and supplies a destination and action when its bindings are available.
The first applicable entry wins. Fargoth's lookout takes precedence over sleep.
Vodunius's departure and the three officers' chargen conditions yield to native
scripts. The two introduction guards always use the native package. An ordinary
conversation objective adds no override. Shopping, a tavern visit and a break
at home are separate packages that share the existing clock and rotation.

| Town time | Typical activity |
|---|---|
| 06:00–13:00 | Work or spend time in town. Street homeowners have a staggered home break. Some residents visit the counter or common room. |
| 13:00–18:00 | Selected residents visit Arrille or go home. Draren, Fine-Mouth, Foryn, Hrisskar and Tandram can also spend time outdoors. |
| 18:00–22:00 | Residents can sit at home or visit Arrille's public room. Teleri can stay there overnight. After chargen the two off-duty office staff can also shelter there. |
| 22:00–06:00 | Ten owners have individual beds. Visitors without an assigned bed spend the night awake. Outdoor guards change posts. Darvame keeps her travel service available. |

The roles and bindings are in `scripts/Requiem/seyda_neen_residents.lua`.
Day positions, private homes, shared seats, guard posts and the two sides of
each entrance use the audited Morrowind.esm placements. The common planner
takes role, clock, quest reservation and weather. Rain, thunderstorms, ash
storms, blight and blizzards send off-duty street residents to shelter.
Returning home for shelter opens the door for an awake owner.

Nine householders and Teleri share a dated rotation. On a fair day three
different residents visit the customer side of Arrille's downstairs counter
and two others can visit the upstairs common room. Each visit lasts up to
90 game minutes including travel. The buyer faces Arrille on reaching the
counter. Shopping represents a visit with no item or gold transfer.
The five street homeowners have a staggered two-hour home break, which an
outing can shorten. Each has a home seat. Vodunius spends every third
evening at the tradehouse and other evenings at home. The inn, merchant,
home and street goals share one planner. Service shifts stay available.
The day and the sorted placed identities determine the assignments across
wait, travel and reload. A reserved quest scene overrides the outings.
When the external weather is unavailable indoors the planner retains the last
known local weather until the next exterior sample.

IMPLEMENTED. Active residents continue their assigned routine locally. The
town checks for changes without waking every unloaded resident at the
eight-second interval. A first post or seat assignment in an unloaded room
waits for activation. Changes that require off-screen action are sent to at
most one dormant resident per update. An overdue door crossing or unfinished
bed placement still receives retries. The planner remembers a confirmed or
ended bed assignment for that night across save/load.

2026-11-09 — DECIDED / IMPLEMENTED. Keep calendar/package evaluation at the
territory level, but defer local task delivery for dormant residents in remote
rooms. Prepare the current room and the room beyond a reciprocal doorway
within `settlementSchedule.preloadDoorDistance=768` world units of the player.
Outside, use actual actor/goal positions around the player or the nearby
door's exterior landing; the shared `street` place is not an entire-town
activation radius. This uses the existing door graph, without NPC path queries.
Active residents, managed private-house/shop owners and already dispatched
door journeys retain their ordinary processing, including the final bed
handoff. Door lock and service policies are unchanged.

A deferred intention is stored in the existing journey receipt without
starting the actor's local script container. On approaching the room, resolve
the current package and its permissions again; an overdue unchanged intention
uses the existing catch-up/settled route. The deferred flag survives current
saves. No old-save migration or second scheduler is introduced. TESTED in
focused models and the stated full-profile OpenMW transition sample;
[measurements and remaining checks](../KNOWN_ISSUES.md#schedule-activation-cost-and-venims-overload--2026-11-09).

Visible actors walk to the reciprocal door landing with native Travel.
The global script checks the same actor, source, intended entrance and
current plan before moving the NPC through the door. Off-screen travel has
a 15-game-minute allowance. A late arrival or a substantial time skip can
settle an overdue route. Furniture uses the existing bed and chair owners.
In the upstairs tavern a chair assignment expresses a preference. Guests try
that seat first, then the other reviewed public stools and chairs in the room.
A blocked approach or a refused claim advances to the next candidate. The
existing furniture owner arbitrates simultaneous claims from NPCs and the
player. If all eight places are unavailable the guest waits in the common
room and retries after the route retry interval. Sitting in an alternative
holds it for the visit even if the preferred seat becomes free. The cursor
for the next attempt and the active furniture reservation survive save/load.
The downstairs shop stool and private furniture retain their specific bindings.
Hostile contact can interrupt sleep. An interrupted sleeper gets one bed
assignment per night. Save/load retains the trip, its earliest off-screen
arrival, furniture episode, occupancy and night-lock receipts.

The nine reviewed house entrances follow the actual placed owner. Leaving
the interior locks the outer door. Returning and waking open it. Travelling
toward bed or spending the afternoon in a chair leaves the home open. In an
unloaded home the furniture owner must actually place the resident on the
owned mattress before reporting rest. A pending pose restoration keeps the
current latch state. Picking a lock spends that closure until the next
departure or sleep. Five ordinary personally owned vanilla front locks keep
their original levels (15–30). The four originally open doors use level 20
unless they have a remembered level. A foreign lock with another level, a
key or a trap retains its policy.
Public entrances stay outside the night-lock list. At Arrille's the
front entrance stays public and the original level-70 back door retains its
native policy. Barter and spell sales close at 22:00 and open at 06:00.
The timetable uses the [existing lock rules](PICKPOCKET_AND_LOCKPICKING.md).

On Fargoth's appointed evening the planner returns him to the street ahead of
22:00 and yields while the lookout owns his route. The lookout waits for him
to be near the actual exterior stump before starting the visible trip.
Conversations and foreign Combat/Follow/Travel suspend local schedule travel.
The optional Lua NPC Schedule data patch excludes the named participants
who share outdoor routes. The Vvardenfell patch also covers other uniquely placed base-game participants with outdoor activity. Shared base IDs remain under placed-reference checks inside Requiem.
[Verification and pending checks](../KNOWN_ISSUES.md#seyda-neen-daily-routines).

### Fargoth's one-night lookout

DECIDED / IMPLEMENTED. Accepting Hrisskar's offer before 21:00 schedules
Fargoth for 22:00 that evening. Later acceptance selects the following
evening. The two native dialogue choices tell the date in RU and EN and
write the corresponding dated journal entry (20 or 21). Merely asking for
details or declining the offer does not schedule an outing.

While watching outdoors in Seyda Neen, native Wait stops on the hour step
that reaches the outing, before Fargoth starts moving. Once he sets off,
the player can wait freely. Waiting through the deposit misses the hiding
place even if the player saw Fargoth approach the stump. The player can
watch from the lighthouse or from the ground. The scene uses the original
sneaking route and pauses for eight seconds beside the stump. Requiem checks
the screen, camera and character sight lines to the placed actor during that
pause. An actual deposit advances the witnessed branch to 40. The original
reward dialogue remains available afterwards.

The calendar and deposit are owned by one saved global MWScript. The lookout
activator runs the original visible route, and the stump retains ordinary
container activation. Away from the scene the visit resolves once, even
across rest or travel. The stump receives the original gold and lockpick. The
ring transfers from Fargoth only if it was returned and he still carries it.
Opening the stump alone cannot earn credit. An unwitnessed night closes at
06:00 (finished stage 90), with a separate reply from Hrisskar.

The script builder reads `balance.fargothLookout`. Run
`python3 tools/build_fargoth_lookout.py` after changing its native timing
values. Lua validates sightings against the actual quest phase and reference.
[OpenMW verification](../KNOWN_ISSUES.md#fargoths-one-night-lookout)
and [general night routine](#teruise-girvaynes-night-routine--2026-11-04).

## Teruise Girvayne's night routine — 2026-11-04

DECIDED / IMPLEMENTED. The pilot runs only for the placed Morrowind.esm
resident 0x04ea86 (record `teruise girvayne`) in
`Seyda Neen, Terurise Girvayne's House`. Her owned `active_com_bed_03` is
reference 0x04ea88. These internal names work with both localizations.

At 22:00, a visitor already in the house sees Teruise walk to the south
aisle, sit on the mattress edge, swing her feet up and settle on the pillow.
The authored clip loops with a small breathing movement. On the usual
exterior approach after bedtime she settles while the house is inactive and
starts at the stationary key on the first visible frame. After dawn she
returns to the aisle. A direct scripted arrival can request the settled
position on activation. If the additional animation sources are unavailable,
the NPC uses the vanilla Knockout group and its separate entry alignment.
A stationary Wander holds the actor until she rises. Both routes align her
head with the pillow and confirm the same sleep episode at the loop. The
routine uses no Fatigue changes or magic effects. The local Requiem
observer suppresses perception and visual witness evidence during sleep.
At dawn the loop ends, the rise plays and the actor exits onto the bedside
floor. An accepted hostile hit interrupts immediately. Original Wander resumes
after removing the routine's own packages. She gets one attempt per night,
including nights interrupted by a hit. Competing Combat/Travel/Follow packages
take precedence. Other residents and exterior travel are outside this pilot.

`balance.nightRest` owns the schedule, placement and timing. The victim-local
save retains the night, phase and movement/animation ownership next to the
exact Nightmare binding. On reactivation the routine checks the clock and its
own bed again. [Illusion](ILLUSION.md#nightmare-during-natural-sleep--2026-11-04)
and [acceptance](../KNOWN_ISSUES.md#teruises-night-routine--2026-11-04).

### Property rest restrictions — 2026-11-08

DECIDED / IMPLEMENTED in the main Lua mod, without an OpenMW patch or optional UI.
Targetless Rest (waiting or sleeping on the floor) is prohibited in reviewed
foreign homes/private estates and individual shops, including business hours.
This prevents starting a time skip before closing; there is no closing-boundary
exception and no witness/detection roll. It adds no crime, eviction or door policy.

Rest policy is an independent, fingerprint-guarded field in the existing property
catalog: 548 rest reviews,339 RESTRICTED and209 NATIVE. The64 general access
reviews and their watch scope are unchanged. Inns, guild/temple halls, public
market areas and ruins keep native targetless rest rules. Missing/unreviewed or
stale rest metadata defaults to native rules, never inferred trespassing.
The catalog still does not describe every mod-added property or subcell zone.

A specific bed is allowed when unowned, owned by the character, permitted by
faction/rank without expulsion, or released by its current ownership global
(e.g. a rented room). Unowned native beds are the baseline for explicitly free
lodging, including within an otherwise restricted house. Original bed scripts
and native checks still run first; Requiem never clears ownership, edits rental
globals or replaces their scripts. Arbitrary dialogue invitations cannot be
inferred: authored whole-cell permissions reuse propertyWatch.permittedCells.

Whole-cell grants in balance.propertyRest.housing cover Caius after his departure
(A2_4_MiloCaiusGone5), Ahnassi's invitation (Romance_Ahnassi80), the main Great
House strongholds (HH/HR/HT_Stronghold100), the completed Factor estate
(CO_Estate50), and the permitted Blodskaal house branches (BM_SkaalAttack100–105).
A stolen key, the owner's death or ordinary faction membership does not grant
whole-cell ownership. Native quest/save state remains the authority for grants.

A single PLAYER admission owner closes restricted/bed Rest until GLOBAL reads
current quest/rental permissions; it then reopens only the exact admitted target.
Ordinary public/unknown/exterior targetless rest keeps its original direct path.
The existing bed owner re-arms/releases its widget mask around admission. Both
furniture entry and resource-rest snapshots consult the same decision. Repeated
input, getting up, a new menu, cell change, death or load cannot reuse a pending approval.
The same gate admits seated targetless Rest despite furniture's native movement
lock, but only while the chair is still seated.
Permission requests/approvals are transient and discarded on load/inactivity;
normal furniture saves and native quest/rental save state are unchanged.

2026-11-08 screenshot175 follow-up: mask only a supported bed's initial entry,
where the furniture owner consumes Rest. Already-active furniture, unsupported
beds and the exact native-animation fallback must keep the hours chooser visible.
OpenMW's Rest mode opens its separate progress window before WaitDialog; the
latter's onOpen hides progress until actual waiting starts. Masking that dialog
for an already-lying character suppressed initialization and left the empty
progress shell visible. The actual permission reply plus bed owner now has a
regression using that native visibility order: FAIL before the fix, PASS after.
No property permissions or native resources/scripts change. Native recheck pending.
[Native Rest window order](https://github.com/OpenMW/openmw/blob/master/apps/openmw/mwgui/windowmanagerimp.cpp),
[chooser initialization](https://github.com/OpenMW/openmw/blob/master/apps/openmw/mwgui/waitdialog.cpp).

TESTED: seven focused Lua models (admission, catalog, actual bed admission and
approach, night-rest owner, resource compensation, property watch),12 Lua syntax
targets, eight Python exporter/catalog tests and244 registered package paths.
Native UI timing, actual ownership/rental/faction dialogue and furniture visuals
remain UNTESTED; see the acceptance checklist in KNOWN_ISSUES.

Reference research: Oblivion and Skyrim prohibit rest while trespassing and
separately permit owned/rented beds. Their exact legal-start waiting behavior
across shop closing was not established or game-tested. The stricter all-hours
foreign home/shop prohibition above is our explicit design choice.
[Oblivion cell contract](https://cs.uesp.net/wiki/Interior_cells),
[Oblivion rest restriction](https://www.nexusmods.com/oblivion/mods/52731),
[owned beds](https://cs.uesp.net/wiki/My_First_Shop#Owners_Options),
[Skyrim rest](https://elderscrolls.fandom.com/wiki/Rest_(Skyrim)).

### Shared bed movements and player rest

2026-11-25 — DECIDED / IMPLEMENTED. On an ordinary bed the last 0.26 s
of rising can lead directly into the fitted floor step. Start from the live
KF clock and carry the rising limbs through the placement cue. Match the
visible body when the capsule moves to the aisle, then accelerate the step
over 0.12 s and blend the limbs over 0.22 s. PLAYER and NPC use the same
handoff, including accelerated NPC wake. Existing floor admission, interrupted
wake and blocked-aisle release still apply.

Once both heels land in the supine entry, slide them along the mattress
into the fitted resting pose. The low-pillow clip previously reached its
relaxed knee angle, bent both knees again and held that pose. On a canopy
bed both knees stayed high after the heels landed. The ordinary flat,
low-pillow and canopy entries now reach rest at 3.9, 3.4 and 4.0 s on the
authored clock (previously 4.8 s). Reverse the same supported movement
when rising. The sleep loop keeps its original breathing and duration.

TESTED on both packed skeletons and both approach sides for all three
support profiles. After heel contact neither knee bent again by more
than half a degree. Robert foot, palm and body support checks passed.
In OpenMW 0.51 the Caldera low-pillow bed reached rest 3.08 s after entry
began, previously 4.48 s. On the canopy the same interval changed from
4.48 to 3.69 s. Both Robert PLAYER bodies and two NPCs completed entry,
rest, rising and departure on the Caldera bed. The comparison shows the
canopy entry followed by the low-pillow departure at game speed.
[In-game comparison](../assets/bedside_pace_20261125/rise_and_heel_settle.mp4).

2026-11-25 — DECIDED / IMPLEMENTED. When a PLAYER or NPC finishes turning
and steps back to an ordinary bed, carry the last footfall into sitting.
Within 5 skeleton units of the fitted endpoint, start the chosen entry
0.32 s into its clip. OpenMW blends the two poses over 0.22 s. The shared
owner measures the remaining step from actual animation playback. Other
support types and entries without a fitted step keep their original start.

TESTED in OpenMW 0.51 with smooth animation transitions enabled. In Shenk's
Shovel, the same bent-knee pose occurred 1.56 s after walking began on the
oblique approach, previously 2.03 s. The comparison recordings run at normal
speed and align at the start of walking. Central and farther starts and the
opposite side of the bed were also exercised. The flat Breton bed
(`t_bre_furnm_bed_01a`) reached rest using the north entry in the main
animation bank. Both Robert PLAYER bodies and two NPCs completed entry,
rest, rising and departure on the Caldera bed.
[Previous and current transition](../assets/bedside_pace_20261125/step_into_sitting.mp4).

2026-11-25 — DECIDED / IMPLEMENTED. Bed approaches use ordinary walk
controls. Brake over the final 27 world units of the route, straighten
inside 38 units and turn at up to 245°/s. The fitted entry stride targets
half of the actor's native walking speed, converted along the fitted ray
to skeleton units and bounded to 43–96 units/s. Takeoff and landing use
0.10 and 0.22 s ramps. This pacing applies through the first standing key.

Start the in-place lead only inside the final admitted aisle. On an
animation-driven actor it can stop physical travel. After 0.075 s of
stationary feet there, the existing owner can complete the turn and step
from that actual floor position. Obstruction before the aisle still uses
the existing route failure path.

TESTED in OpenMW 0.51 at normal simulation speed in Shenk's Shovel. The
Robert PLAYER walked backwards at 165 world units/s on the level floor.
From the same oblique start, walking to the first lie-down key took 1.43 s
(previously 2.28 s). The central aisle took 1.52 s and the farther oblique
approach took 1.84 s. On the original approach the left foot advanced at
most one sampled screen pixel in the previous recoil direction across
placement (800-pixel-wide view). Both PLAYER bodies and both NPCs completed
entry, sleep, rise and departure. The two game recordings start together and
play at normal speed. [Before and after at the same bed](../assets/bedside_pace_20261125/approach.mp4).

2026-11-24 — IMPLEMENTED. On a short final leg behind the actor's intended
standing heading (within 88 units along the walkable route), the physical
turn starts immediately. Backward travel
accelerates as the actor turns into the step. The approach may continue up
to 8 world units past the original aisle toward the standing key after
checking clearance and floor support. A lateral arrival lets the visible
legs finish unwinding on the floor before the collision root moves.

Within 16 units of the last waypoint and 24 degrees of the final heading,
the floor walk can blend into the fitted stride's limb poses. Both owned
skeletons use the near section of the existing stride, driven by remaining
distance to the bed key. Physics moves the actor on the floor. At placement
the sparse pose carries the incoming pelvis height, then the bed stride
takes over at 43 skeleton units per second. PLAYER and NPC share this path.

TESTED in OpenMW 0.51. In the previous oblique Caldera run the left foot
moved 45.5 screen pixels forward and then came back as the actor reached
the mattress. In the revised run the sampled horizontal positions of that
foot progressed from 499 to 492 pixels in the same direction through the
transfer. The camera and actor start matched across captures, normalized
to 800 pixels wide. The central aisle and a farther oblique floor approach
were also checked. Four Robert-body PLAYER/NPC cycles reached rest and
departed. The older GIF below documents the earlier revision.
[Foot and pelvis samples and animation groups](../assets/bedside_steps_20261124/entry_joint_review.json).

2026-11-24 — IMPLEMENTED. When a bed walk reaches its last waypoint and the
standing heading is fully weighted, steer the cross-aisle error out first.
Inside 1.5 units of the final axis the walk can finish straight ahead or
backwards. Both legs of the steering correction must have clearance and floor
support. If either fails, follow the existing route to the aisle.

The bed-entry transfer now drives only the root and pelvis on the existing
offset grid. The moving limbs keep their last gait pose across the collision
move until the planted stride takes over. Restoring a placing scene can use
the full standing pose because the incoming gait is unavailable after load.

TESTED visually on the oblique female Robert PLAYER approach in Caldera.
The original preview showed the legs gathering for one frame around 0.95 s.
In a repeat of the same scene the head silhouette recovered 16 units forward
just after the transfer. With the correction the recovery measured 2 units
at 2-unit sampling resolution. The feet stayed separated at the handoff.
Four full entry, rest, rise and departure cycles also passed on the same bed
with male and female PLAYER and NPC owners. This visual measurement covers
the female PLAYER recording.
[Single-pass game capture](../assets/bedside_steps_20261124/approach_corrected.gif) ·
[Rendered silhouette measurements](../assets/bedside_steps_20261124/entry_recoil.json).

2026-11-24 — DECIDED / IMPLEMENTED. Finish the bedside turn on the approach.
The heading blend reaches full weight with 24 route units left. The final
angular correction has a 45°/s minimum rate, bounded by the remaining angle.
A largely misaligned actor starting at the aisle can still turn in place.

After the matched collision move, the first grounded, in-bounds support sample
can start the actual entry stride with a 0.12 s takeoff. The same stride plays
through the support check. Entry into the lying clip still requires stable
support and a completed stride. A lost support suspends the approach at its
played distance. A changed support tier selects the corresponding stride.
Small vertical physics settling within one tier preserves the playing clock.
Departure retains its 0.24 s takeoff and both strides retain 0.32 s braking.

TESTED in four private OpenMW cycles on one common bed. From aisle arrival
to the first active bedside stride, the observed gap fell from 0.59–0.71 s to
0.02–0.08 s. The first additional unit of stride travel followed within
0.09–0.16 s of arrival. Lua models cover lost support, tier correction, pause,
current-state restore and continuing the same clip when support is confirmed.
Other placed approaches and native save replay remain UNTESTED.
[Sampled game frames](../assets/bedside_steps_20261124/approach.gif) ·
[Timing method and four cases](../assets/bedside_steps_20261124/continuity.json).

2026-11-24 — DECIDED / IMPLEMENTED. PLAYER and NPC turn toward the bedside
standing pose while taking the last physical steps along the aisle. The shared
walking controller blends forward and lateral/backward movement over the final
64 route units, accounting for corners. The existing final turn closes the
remaining angle before placement. The initial revision used 0.24 s acceleration
and 0.32 s braking for both strides. The entry refinement above supersedes it.
Short gaps reduce peak speed. A hit during NPC departure advances the same
stride clock at the existing urgent-rise multiplier. Current saves retain the
turn direction and stride clock with the route and bridge.

TESTED on the accessible side of one ordinary bed in Shenk's Shovel, with both
ordinary Robert PLAYER bodies and two NPCs. Visual acceptance in other rooms,
with other bodies and during normal play remains UNTESTED.
[Captured steps](../assets/bedside_steps_20261124/steps.jpg) ·
[Native phase timings](../assets/bedside_steps_20261124/phases.json).

2026-11-24 — IMPLEMENTED / INSTALLED / scoped TESTED. For PLAYER matched
bed entry/exit, keep actual-root compensation until the synchronous native
`onTeleported` callback. PLAYER `onFrame` precedes delayed teleport application;
elapsed simulation time is not its commit confirmation. NPC's earlier update
and chair transfer ownership remain unchanged. Keep current episode/bridge saves.

Lowpillow supine ankles now use bind-relative anatomical hinge rotation with
artist `restRefinement.anklePlantarFlexDegrees=55`, refitted heel bearing and
the existing6° knees. This replaces preserving the imported world foot rotation
after narrowing the stance. The common supported entry reference follows the
corrected rest; prone choice remains disabled. Both ordinary Robert bodies/sides
pass60Hz rest support; both PLAYER bodies pass the private native full cycle.
All placed routes/outfits, native save replay and beast visual acceptance remain
UNTESTED. The user deferred closed eyelids on 2026-11-24.
[Evidence and limits](../assets/bed_ankles_transfer_20261124/README.md).

2026-11-23 — DECIDED / IMPLEMENTED. At the user's request disable the prone
sleep/roll choice pending substantial further animation work. PLAYER and NPC
bed use now selects only variant2 (`sleep2`, supine) through the existing shared
selector and central `nightRest.sleepVariantChoices={2}`. Preserve stable clip
IDs, authoring assets and both KF banks for later work. Hammock/high/climb sling
kinds keep their existing variant1 pose. Existing per-episode save/load ownership
is unchanged; no migration or forced interruption of an active episode.
TESTED: changed Lua syntax, actual NPC night-rest selection/save/load, PLAYER
admission and bunk suites. No new native playback check for this selection-only
change; existing supine assets are unchanged.


2026-11-22 trunk/first-leg follow-up — DECIDED / IMPLEMENTED / INSTALLED / TESTED bounded. The user rejects the arched prone rest, the first-leg
preview's torso kink, hands crossing the trunk, inverted-looking staging elbows
and a raised Head over a pillow under the upper back. Geometric clearance alone
is not acting acceptance.

Ordinary lowpillow entry reclines Pelvis and the complete local spine on one
orientation clock while retaining edge-seat translation. The former rib-cage
lead against a seated pelvis produced an80° lumbar-chain fold. Keep anatomical
knee circles with minimal femur axial turn, move the first foot toward the foot
end earlier, and retain the last floor foot until2.4s. Plant the palm behind/
beside the torso, carry its elbow outward, and reuse triangle support in torso
space for the free/released hands. Supine settling keeps its existing world-space
support mode.

Supersede the earlier unrefined supine bridge for lowpillow only. Use the actual
refined supported supine rest as the ordinary staging/roll reference. Settle
onto it during2.7–3.1s so Head reaches the pillow and both arms leave the old
brace. Keep the existing delayed arm preparation during the later roll.

For prone lowpillow rest, shift Head target6 units footward (-42→-36), limit/
regularise the three spinal fitting corrections, plant palms and keep the right
forearm outside Head. Include wrists in arm support. Clear palm/pillow contact
and the foot crossover during the roll. Body and bedding geometry, rest loop
choices/durations, group IDs, runtime owners and save fields remain unchanged.
Art parameters stay in the existing sleep profile.

TESTED: both Robert bodies/sides at60Hz; full ordinary prone entry/rest triangles
at30Hz on the rendered side, prior supine rest/contact order, reverse/standing
endpoints,80 support tiers, preservation and OpenMW parsers. Four normal-speed
actual-owner NPC cycles, both sexes/choices, complete entry,2.2s rest and rise.
No new PLAYER UI/current-save replay, all-placement/outfit or native beast
acceptance. User visual acceptance remains pending; full route checks deferred.
[Final previews, measurements and exact scope](../assets/bed_trunk_refinement_20261122/README.md).


2026-11-21 supine-rest follow-up — DECIDED / IMPLEMENTED / INSTALLED / TESTED bounded.
The user approves continuing the rest refinement, then rejects the visible
hip/thigh crease in the first trial. Narrow the resting foot separation from
about38 to26 units, soften the knees to6°, relax/asymmetrically place the hands,
and lengthen the supine breathing loop from1.7 to5.6s. Reduce breathing amplitude
and stabilise Head locally on the pillow without moving Neck's arm children.

The rejected trial used a prior knee point as a pole after narrowing almost
straight legs, producing66–80° axial thigh turns. Preserve the anatomical knee
plane relative to Pelvis instead; the final resting axial turn stays below4.22°.
Fit palm support to the actual Chest/Groin triangles under each hand sample;
a radius maximum makes hands hover and a percentile can let fingers enter the
body. Extend the same support fit to the supine settling segment, anticipating
clearance smoothly. Art lives in the existing source's `restRefinement` profile.

Retain the unrefined fitted supine pose as an in-memory authoring reference for
the accepted prone roll. All776 prone groups per rig remain unchanged. The
supine choice changes776 groups per rig across the existing four families;
ordinary early entry through2.7s remains within float rounding. Join the new
rest over the last1.6s, with hand-support activation during2.7–3.0s. Ordinary
supine entry/rise remain4.8s; the rest adds3.9s within the existing bank slots.
No new runtime owner, animation IDs, body/pillow meshes or save fields.

TESTED: both ordinary Robert bodies/sides at60Hz; rendered-side limb/hand versus
torso and opposing-hand/leg triangles at30Hz; reverse/endpoints,80 support tiers,
unchanged prone/early entry and two rejected controls. Two normal-speed native
actual-owner NPC cycles (female/male) each show two complete5.6s loop wraps
before rising. PLAYER UI/current-save replay, native beast appearance, all
placements/outfits and final user acting approval remain UNTESTED. The approach
turn/last-step proposal was subsequently implemented on 2026-11-24.
[Corrected hip comparison, native evidence and limits](../assets/supine_rest_refinement_20261121/README.md).

2026-11-21 edge-entry follow-up — DECIDED / IMPLEMENTED / INSTALLED / TESTED bounded.
The user approves improving the edge sit and recline first. Keep the pelvis
at the edge while the last foot still bears on the floor, add a12° forward
counter-lean, advance the supported upper-back motion, plant the palm before
lifting the second leg, and let the free arm follow the recline. Extend the
existing offline fitter with a scoped second pass over its supported reference;
do not advance the raw retarget or rotate the thigh parents with the torso.
Art values live in `sleep_variants_v1.json.edgeEntry`. The modification fades
back to the accepted reference during2.7–3.1s. Both transitions after3.1s, the
accepted roll/arm timing, both rest loops, durations, other families and runtime
ownership remain unchanged in that step. Supine rest was then pending and is
implemented in the follow-up above. The bedside turn followed on 2026-11-24.

TESTED: packed KF, both Robert bodies/sides/choices,60Hz geometry,30Hz sampled
nonadjacent surface contacts, reverse rise,80 support tiers, endpoints and
unrelated/rest knots. Palm and the last floor foot overlap for0.183s; the floor
test separates the existing one-unit presentation settling from sole drift.
Four normal-speed native actual-owner NPC cycles pass (both sexes × both
choices), from one known accessible side in a disposable scene. This does not
certify every route, PLAYER UI/save replay, clothing or native beast appearance.
[Implementation, packed views and limits](../assets/bed_entry_refinement_20261121/README.md).

2026-11-21 preceding review — AUDITED (historical; edge entry now implemented above).
The user gives
provisional positive feedback on the corrected roll and requests a broader
motion review. Prioritize a clearer edge sit/palm support and less concentrated
leg-transfer/recline, then relaxed/narrower supine limbs and a quieter longer
rest cycle. Final approach already slows/steps; its separate1.47–1.65s native
turn and last step are a lower-priority acting refinement. No new design is
adopted and no game asset/owner/balance/save changes are made by this audit.
[Current-motion evidence and proposed order](../assets/bed_motion_review_20261121/README.md).

2026-11-21 ordinary pillow-bed roll — DECIDED / IMPLEMENTED / INSTALLED.
At the user's request correct the rejected supine→prone transition inside the
existing fitter. Interpolate anatomical knee planes relative to Pelvis, draw
one foot back before it crosses the other ankle, fit hip/chest bearing together,
and move the arms locally during the body turn. Hands remain near the abdomen
while supine; their headward motion runs4.15–5.5s during the4.0–6.1s turn.
Apply bedding clearance to the final blended skin; a local Head adjustment
avoids moving the chest/arm chain.
Authoring values live in `sleep_variants_v1.json.proneRoll`. Preserve both rest
loops,6.4-second entry/rise, earlier mount,35 integrated bed models, body geometry,
main/hammock banks and existing runtime/save ownership. Only194 ordinary prone
entry/reverse groups per lowpillow rig change;1358 other groups remain.

TESTED bounded: ordinary male/female Robert, every97 side/top roll frames,
both directions sampled at60Hz, nonadjacent forearm/head/neck/chest and opposing
leg triangle contacts, reversed rise and packed tiers/endpoints. Thigh axial turn
stays within72.38° without winding; rolling hip gap is0.58–1.59 units instead of
the rejected18-unit bridge. No tested surface crossings remain. Rejected banks
fail the new regression. Native pose-only playback and its exact scope are in
the [fix evidence](../assets/sleep_roll_fix_20261121/README.md). Final user acting
acceptance, every placed route/outfit/body replacement and native beast visuals
remain UNTESTED. The [rejected audit](../assets/sleep_roll_frame_audit_20261121/README.md)
is retained as historical evidence, not current animation state.

2026-11-21 — DECIDED / IMPLEMENTED / INSTALLED: built-in original-shaped
pillows now cover all35 ordinary bed models in the installed GOTY/Cities world
(698 references /357 cells /839 berths). The user explicitly authorized the
rollout and independent checking after the four-bed pilot. Preserve original
XY/UV/contour at80% thickness; no reduction beyond one third. Wide mattresses
get two normal-sized pillows, each bunk tier one.47 owned NIFs include12
opposite-head variants. Preserve frames/materials/collisions, native reference
IDs, scripts and permissions. Original ACTI IDs normally remain;101 reversed
placements select owned variants. `fixedHead` aliases encode yaw/XY together
so old per-reference directions are not applied twice; loose/hammock profiles
keep those older directions. Measure both bunk mattresses, ignoring small
decorative fabric flaps. The canopy01/06 old pillow faces are replaced only.

Remove876 exact generic pillow references on/in mattresses through core and
last-loaded Cities records; never blanket-disable MISC pillow items. Four
collector pillows at Drarayne Thelas are relocated onto existing floor stacks.
Unique quest pillows, inventory/CONT stock, other floor/decor pillows, hammocks,
bedrolls and decorative STAT bedding remain. Kolfinna's overlapping scripted
beds retain their two distinct records/scripts. Rebuild Cities through the same
native-record helper; the authoring plan retains surveyed pillow transforms.

The existing fitter uses the measured original-pillow hull with all wide-bed
lane offsets. Only the owned `lowpillow` extension banks are refitted, with1552
groups per rig; original main bed/hammock banks remain unchanged. No gameplay
registration, balance value or saved field is added; no old-save migration.

TESTED bounded:47 models /408 actual-pillow Robert contact cases; final RU/EN
record/ownership/script scope;49 native NIF/KF parses; bank endpoints/seams;
5 existing owner/current-save fixtures including baked head-direction regression.
OpenMW reads all698 expected bed models and876 deletions.156 native captures
cover all35 source types, four bunk types/both tiers, selected head ends,
ordinary female pose1/male pose2, Cities, tilted and buried-pillow follow-ups.
Root inspected the captures. Five addons/profiles rebuild byte-identically.
[Images, receipts and precise limits](../assets/bed_pillows_20261121/rollout/README.md).
Full native PLAYER/NPC entry/rest/rise, native save reload, all heads/races/
outfits/scales and final anatomy/appearance acceptance remain UNTESTED. Earlier
body-bearing/elbow/neck concerns are not declared resolved by pillow checks.
Manual visual review still precedes exhaustive circulation checks.

Historical v5 — the user subsequently reports persistent native head/pillow
penetration. Its bounded offline passes below are not native acceptance.

2026-11-20 v5 — DECIDED / IMPLEMENTED / INSTALLED TRIAL. User rejects the
v4 brace elbow, arched/unsupported supine body and raised canopy pillow fit.
Fit hip/back/lower-leg/head support; preserve native Spine-parented thighs
through lumbar correction. Align head XY through the actual animated root,
retain prone arm contacts during breathing and keep the ordinary Robert mesh.
Move the braced palm farther away and lower its preferred elbow pole.

Extend the existing model profile/PLAYER/NPC owner with measured canopy01/06
and OAAB red canopy pillow support (`pillow` before the vertical suffix).
Positive canopy corrections use central `nightRest.pillowContactStepUnits=1`;
non-five-unit heights select matching `pillow` stride groups in the existing
four alignment banks on each rig. Old33 groups/gait keys/cycles remain exact;
ordinary5-unit tiers, two-choice episode RNG/current-save fields, clocks,
transfer-frame owner and hammock choreography remain. Sample fine Pelvis
controllers on their actual float32 clock, retain old tier slots and hold
exact cue poses0.02s. All art values remain in the existing authoring recipe.
No gameplay balance, dependency/body mesh or old-save migration changes.

TESTED bounded:24 actual-bank Robert skin/pillow/leg-contact cases;16 rest
bearing cases with rejected-v4 controls;8 support cases with rejected-v2
controls;64 entry/rest/rise continuity cases;32 canopy group families across
all80 positive tiers on both rigs;2278 groups/rig with exact neutral endpoints,
closed loops and198 retained hammock groups/rig; native head/hinge checks,
native KF parser,3 Lua syntax/4 owner models including current-save and
transfer cues, plus3840 stride/bed neutral endpoint comparisons. [Evidence and previews](../assets/sleep_motion_20261120/README.md).
Native visual/art acceptance, the exact screenshot reference, other models,
heads/outfits/scales and beast appearance remain UNTESTED. Manual room review
continues to precede exhaustive circulation checks.

Historical v4 — user-rejected visual presentation:

2026-11-20 v4 — DECIDED / IMPLEMENTED / INSTALLED TRIAL. User rejects v3's
head and elbow presentation. Offline NPC heads must use the original static
`Head` transform under `Bip01 Head`, not translation-only attachment to the
animated bone. Capture both native matrices/hashes in the shared reference;
use them for preview and pillow checks. The previous v2/v3 head-related tests
are invalid as native-head clearance evidence. Human rest-head support is
recalibrated; preserve original Robert and source files.

Elbow planes prefer their own body side in the chest frame rather than a high
world-Z pole. Fit local clearance, then return toward the source arm through
the prone roll. Entry head clearance shares a small upper-back/neck adjustment
while preserving world head facing; compensate native Neck-parented clavicles
to retain shoulder/hand contacts. This extends the existing builder/recipe,
not the runtime owner. Episode RNG/save, transfer-frame fix, clocks, hammocks
and gameplay balance remain unchanged.

TESTED bounded: native matrices from two skeletons, head-assembly parity and
outward-elbow cases with rejected-preview/v3 negative controls;32 corrected
head/body mattress/leg-contact cases,8 support cases,32 joint-continuity cases,
standing endpoints/rest seams/retained hammocks, anatomy and native KF parser.
See [current evidence](../assets/sleep_motion_20261120/README.md). Native visual
acceptance and all head/outfit/placement/beast-appearance combinations remain
UNTESTED; manual review still precedes exhaustive circulation checks.

Historical v3 — USER-REJECTED PRESENTATION; other geometric passes are bounded:

2026-11-20 follow-up — historical support-led trial.
The displayed v2 entry was rejected for unsupported weight transfer. The
ordinary-bed entry/rise now fits the bearing hip/thigh and back before solving
limbs locally. It does not lift the whole body to clear a hand or foot. Both
sleep choices share the same supported approach; the prone choice rolls only
after lying back. Feet draw6 units toward the bed along the floor, lift in
sequence, and land at2.9s /3.3s. The supporting palm holds a fixed mattress
point through the lowering phase; the left leg releases its heel during the
prone roll while the other leg/mattress carry support. Native anatomical
hinges, continuous bend planes and local clavicle clearance remain in the
existing authoring pipeline. Numeric art settings live in the existing sleep
recipe; gameplay balance, PLAYER/NPC owner, random episode choice, current
save/load, no-flash transfer and hammock rules do not change.

TESTED bounded:8 ordinary-Robert support cases (both sexes, sides and choices),
with all8 rejected-v2 controls failing;8 mattress/leg contact cases;32 joint
continuity cases across both native rigs; original standing endpoints, loops
and hammock groups; native KF parser. Retained loops and non-bed trajectories
match the preceding installed bank at374 samples per rig. Support is a
geometric contact band, not a force/centre-of-mass simulation. Native visual
acceptance of this v3 motion, other heads/outfits/placed beds and actual beast
appearance remain UNTESTED. Review ordinary Robert before any exhaustive
circulation audit. [Current evidence and previews](../assets/sleep_motion_20261120/README.md).


2026-11-20 — DECIDED / IMPLEMENTED / INSTALLED REVISED TRIAL. Beds, ground bedding,
highbed and climbbed retain the two supplied sleep loops (`Sleeping Idle` and
`Laying Sleeping`). PLAYER/NPC choose equally once per accepted use/night and
retain the choice through entry, sleep, rise, current save/load, rest-menu
reopen and inactive-cell reactivation. A new episode rerolls. Hammocks and
their high/climb variants retain the previous motions and never roll.

The prior narrower entry was REJECTED by the user: plausible joint positions
and passing contact fixtures had not established natural elbows/knees, head
support or the absence of a one-frame transfer flash. The revised ordinary-bed
transition uses a coherent offline full-body source. Supine entry/rise is4.8s;
prone entry/rise is6.4s and first lies back, then rolls onto the stomach.
Native elbow/knee flexion uses a single anatomical hinge. Fixed-length fitting
and temporally continuous bend planes replace independent upper/lower swings.
Climbing/kneeling retain their measured mount paths, with the same hinge and
supported-goal fitting. All33 support offsets and original standing endpoints
remain part of the existing bank; no parallel runtime animation owner is added.

Pillow support is measured against `active_com_bed_03`: its light pillow region
is painted onto the flat mattress, not a raised cushion. Head placement uses
actual vanilla female/male head geometry, separately attached to ordinary
Robert for offline checks. This is not certification of every head replacement
or raised/placed pillow. Source FBX/body meshes and external dependencies stay
read-only. Recipe: `tools/animation_assets/furniture_study/sleep_variants_v1.json`.
The source pose cancels the observed1-unit native ground lift after the
standing phase, so collision support does not leave an extra head gap. The
central rise watchdog is8s, allowing the6.4s reversed entry to finish.

The deferred transfer cue previously selected future-root compensation one
render frame before the collision move. BED now freezes at the current root on
the cue frame and changes compensation on the commit update. Chairs retain
their existing transfer owner. PLAYER and NPC use the same opt-in BED helper.
TESTED / bounded: eleven Lua consumers; eight zero-blend native transfer
boundaries on ordinary female/male Robert change from102–104-unit jumps to
less than1.01 units; negative-control logs retain the old failure. Four native
NPC cycles exercise both revised ordinary-bed variants through floor release.
Both rig banks pass all726-group origin/loop checks and32 cases of60Hz
joint continuity; the bounded human skin/head fixtures pass all20 cases.
Native `niftest` parses both installed banks. Exact scope is recorded in
[the evidence](../assets/sleep_motion_20261120/README.md).

UNTESTED / pending: manual visual acceptance, full PLAYER camera/rest-menu
cycle, native beast appearance and every placed mattress/bunk/head/outfit.
The Mac was locked during final UI inspection; engine logs are distinguished
from actual visual acceptance. Beast authoring uses its native bind and a
labelled Robert skin proxy, never a claim of tested beast appearance.


DECIDED / IMPLEMENTED. Player and NPC furniture use shares measured profiles
for 309 models across 313 functional activator records in the audited load
order (Morrowind, Tribunal, Bloodmoon and active add-ons). These include
floor mattresses, bedrolls, hammocks, canopied beds, bunks and camping
shelters. DECIDED / IMPLEMENTED 2026-11-09. The two vanilla common bunk models
and the Dunmer bed models 03 and 09 each provide two measured berths on the same activator. The model profile
records the upper mattress height. The common furniture reservation owner
tracks each tier independently, including deferred placement and save/load.
The settlement planner reserves the tier before departure and carries it
through the ordinary furniture controller. Ownership and faction rank apply
to both tiers. Each sleeper can wake and leave independently. A placed reference’s rotation,
scale, physical support and accessible side determine the alignment and camera.
A wide bed normally has a near-side lane and one occupant per activator.
DECIDED / IMPLEMENTED 2026-11-09. Four explicit household bindings in
`balance.nightRest.sharedBeds` allow Athyn/Domesea Sarethi, Bolvyn/Dilvene
Venim, Garisa/Fathasa Llethri and Beldrose/Favela Dralor to share their placed
double beds. Berths 1/2 are fixed opposite sides at the same mattress height.
Each half admits only its assigned resident, including when the other spouse
is absent, dead or awake. The common furniture owner retains each half across
deferred placement and current-save reload; wake/release is independent.
The lateral inset uses `nightRest.sharedHalfWidth=35`. No model, surname or
faction automatically grants sharing. Andrelo and Saren remain unreviewed.
Garisa uses Fathasa's double bed; his separate study bed remains in the world.
Beldrose alone gains a night route through the Redoran treasury, which stays
restricted for everyone else. Residents return to their ordinary day cells;
native daytime AI resumes on arrival. No native ownership record is changed.
The Dralor binding's `exitDoor=0x02ddcf` names the ordinary upper bedroom
door before the downstairs teleport. The existing local walking owner first
approaches/opens that unlocked door, then resumes the original exit target.
It grants no permission to unlock a door. The reviewed waypoint is retained
in the ordinary task save until the resident actually reaches the landing,
including if its door was already open. The Dralor bed also uses
`exitAlong=-144` along the bed frame: its exit root is beyond the foot end,
where the native pathgrid connects to the landing without cutting through
the bedposts in the narrow side aisle. This affects exit only; entry and
sleeping anchors stay fixed. The existing matched stride covers the move.
Native daytime handoff must also accept validated
door-arrival events until a shared resident reaches their day cell.

Placed pillows can face the opposite end of a symmetric bed. The reviewed
`nightRest.bedDirections` correction rotates both the pelvis offset and the
motion frame, preserving mattress height and both entry/exit clips. Tuls
Valen's bed `0x03f7a8` in Ald-ruhn Temple uses 180 degrees. The pillows of all
four shared beds match their existing frame. Profile caching remains by model;
household and direction settings resolve exact references through the public
FormId lookup, independently of the opaque FormId's representation.

2026-11-09 — IMPLEMENTED. Four additional exact corrections cover Tuveso
Beleth `0x020510`, Boldrisa Andrano `0x02047a` and the two single beds
`0x0204cd/0x0204ce` in Morvayn Quarters. The central `nightRest.preferredBeds`
selects Brara's already-owned double bed `0x0204d4` among her three owned beds.
The generator validates the NPC reference, bed, cell and native ownership;
it does not reassign the other two beds or change native ownership/doors.
The ten-day territory model now has 374 potential sleeping places.

Subsequent visual review of 163 pillow candidates confirms 159 reversals;
one upper Gnaar Mok hammock was a false positive, and three central-bolster
hammocks remain ambiguous and unchanged. The 159 corrections extend the same
`bedDirections` table (164 entries total), never the model cache or native
placements. The per-reference [visual evidence](../audits/FURNITURE_VISUAL_REVIEW_2026_11_09.json)
distinguishes orientation acceptance from bedside/transition clearance.
The opt-in audit can retain and replay a collision witness at its actual
rig, root/yaw and KF progress; no diagnostic script is registered in gameplay.
All 1,260 automatic clipping candidates have now received one frozen-pose
visual screening (730 seats / 530 beds), recorded separately from orientation.
507 show visible intersection/embedding in that forced pose; 527 remain
unconfirmed, 224 obscured and two submerged. Continuous live admission and
full-cycle visual acceptance remain UNTESTED. The existing lateral chair
standing/exit check is shared unchanged between the live actor and audit via
`chair_motion.canEnter/atFlank`; this does not certify pathfinding or all actor
state permissions. Screenshots and retained replay receipts are in the same
audit evidence, including an explicit gap for 105 overwritten seat logs.

NPC bed fitting tries the same `walkAisleOffsets={0,-24,24}` already used by
the player approach, for request and off-screen reactivation. Brara's central
bedside is obstructed while the -24 offset is clear. A refitted off-screen
sleep episode always synchronizes the physical root/rotation with its selected
side/clip before displaying sleep. Comparing only clip name and anchor cannot
establish heading: a centred bed can keep the same anchor while turning 180°.
Both already-asleep and still-settling activation paths have regressions.
Movement eligibility/carrying rules remain unchanged; Venim's overload is deferred.
[Checks and remaining visual work](../KNOWN_ISSUES.md#shared-household-beds-and-placed-pillows--2026-11-09).

Requiem provides
four original woven sling meshes at the vanilla paths for De beds 02, 28, 29
and 30. They reference the game’s rope, wood and metal textures and have a
flat actor-support surface underneath the curved fabric. This keeps the
visible sleeper reachable by a physical hit.

Balmora's Mages Guild uses two `Active_De_Bed_03` activators, providing four
berths. Their upper mattress is at model-space Z 65. The related Dunmer model
09 uses Z 69 and also has two berths. These models were missing from the
first common-bunk change. Ajira, Sharn, Ranis and Galbedir now participate in
night allocation. Masalinie keeps the transport duty.
The 2026-11-09 audit of all 41 original bed-related models found exactly these
four two-tier models, covering 128 base placements. All four have berth
profiles. The audit used transformed mattress geometry and bedding textures.
[Native checks](../KNOWN_ISSUES.md#balmora-guild-bunks-and-quest-residents--2026-11-09).

Raised beds have a seated entry. Ground bedding has a kneeling entry with a
hand on the mat. Suspended bedding uses a raised shoulder/leg pose and a higher
mount where the deck is far below. Both sides and both third-person rigs have
authored clips. Hammock hands retain the prior hip-rest pose; ordinary bedding uses the two
source sleep poses described above.
The original bed script must admit Rest before player entry. On a supported
bed activation Requiem temporarily hides the native hours window while OpenMW
checks rental, ownership, witnesses and enemies. An admitted bed starts the
scene. A refusal leaves the player in control. Ordinary Wait uses its native
window. Before character creation is complete, OpenMW retains its rest gate.

The camera takes a fixed position beside the chosen bed as soon as the scene
starts. It keeps that view while the character turns, walks and lies down.
The player chooses the bed by activating it. Requiem checks three entry points
on each side and walks the shortest reachable route. A short, supported
connection can finish a route where the navigation mesh stops short. A player
already standing at the edge can enter directly if the edge is clear. Activate
can cancel the walk.

For a visible bed entry the actor turns on the floor. The shared furniture
standing pose holds that position while the bed reservation owner moves the
collision body. Once support settles, OpenMW plays one continuous step from
the bedside into the first standing key of the lie-down. Requiem selects
the direction in the actor's upright frame and the distance from the actual
stopping point. The final pose matches the chosen bed side, collision height
and third-person rig. Current saves retain the direction and playback progress.
The stationary sleep pose starts directly when Teruise is already in bed on arrival.

IMPLEMENTED. At the end of an NPC's rise, the bed owner cues a standing pose
for the transfer onto the floor. The visible feet stay beside the mattress as
the collision body moves into the aisle. A short step covers any remaining
distance, then native AI resumes from that stance. A hostile hit accelerates
both the rise and this step. Bed transitions use the race's weight for
horizontal offsets and height for vertical offsets, including placed actor scale.

2026-11-16 supersedes the visible failed-route shortcut. With the owned
animation set available, a missing, stalled or timed-out physical route cancels
entry. An actor already at the supported bedside may enter there. Keep the
existing native fallback when the owned animations are absent; this is a
current installation capability, not an old-save migration. Occupancy and
native Rest permission are still checked.
After lying down, the player can orbit the body with the mouse or the right
stick. Walls and furniture limit the camera distance. The bound Wait action
opens native Rest for the occupied bed. Activate plays the rise without
sleeping. Closing the hours menu after either confirmation or cancellation
also plays the rise and restores the previous camera and controls. Current
saves retain the walking path, matched transfer/exit progress and return point, and the orbit
while lying down.

2026-11-07 UI refinement — IMPLEMENTED. Confirmed resting shows persistent
bottom sleeping-hours/Get up/orbit controls; transitions and the native hours
menu do not show that strip. RequiemBed exposes a read-only isUsingBed for HUD
resource suppression through entry/rest/rise. Finish/refusal restores the meters;
load/inactivity cleans transient hints without changing saved scenes or the
existing native rest admission. [UI contract](UI.md#furniture-resource-visibility-and-controls--2026-11-07).

An NPC-local `RequiemUseBed` event takes `bed`, optional preferred `north`
and optional `wakeOnFootsteps`. It reserves the bed through the same global
placement owner as the player. The recipient travels to a reachable aisle and
creates a real sleep episode on reaching the stationary animation. An explicit
`RequiemLeaveBed` wakes the actor. The current save retains the bed, entry
side, hearing policy, episode and global occupancy. The Seyda Neen timetable supplies the scheduled bed requests.

Both policies suppress native Hello, body turns, head tracking and the
observer's ordinary sight/interaction responses while the actor is in bed.
A settled NPC breathes in an exclusive scripted sleep loop. In hearing mode,
the existing movement-noise calculation includes movement mode, equipment,
stealth emission, distance and sound occlusion. An audible step starts a normal
rise. Ignore mode continues sleeping. An accepted hostile hit ends the sleep
episode and accelerates either a new or an ongoing rise. Nightmare's own
damage remains exempt. The rise returns control to the normal AI. Access to
private premises and resuming sleep after a visitor leaves are deferred.

The spatial measurements are in `scripts/Requiem/bed_surfaces.lua`, wake
thresholds and movement timings in `balance.nightRest`. To verify both KF
files against the original third-person sources, run
`python3 tools/build_bed_animation.py /path/to/extracted/meshes --check`.
The matching sling mesh check is `python3 tools/build_sleep_hammocks.py --check`.

# NPC AI

## Shalk bites and lighter stats — 2026-11-15

2026-11-15: the user accepts Shalks as complete for the current creature pass.
Remaining native checks below are follow-up coverage, not a new test result.

Follow-up DECIDED / IMPLEMENTED: only ordinary `shalk` now uses the existing
Kwama Forager territorial response. Notice800, confirmed-close attack350,
disengage1000 (target separation or episode-anchor leash), lost evidence2s.
Hearing can turn it toward a copied cue but does not itself authorize combat.
A received hit admits retaliation; unseen movement follows finite copied
evidence. Calm, foreign quest/control owners, inactivity and load release the
owned response. Native Fight/Flee0/0 suppress independent aggression/escape;
the existing response starts and retires its own Combat package.

`shalk_diseased`, `shalk_blighted` and the weakened diseased source keep their
previous aggressive native/observer behavior and source Fight/Flee. All four
retain the same stats, native movement/swing selection, cadence and Hit checks
below. The shared territorial helper now supports native bites using its one
existing runner and contact owner; it does not acquire the Forager's attack
interval or movement speed. The contact admission bridge is shared with the
animal cadence owner, so an out-of-range swing spends no recovery. Native-bite
retaliation starts in the hit callback, recording the engine return package
before native onHit inserts an unowned copy; subsequent sight/leash rules still
apply. Current
saves keep the receipt serial and remaining cadence, then release stale
perception/control on load. No old-save migration.

Territorial follow-up TESTED:10 focused Lua suites,24 builder checks; only
ordinary Shalk Fight/Flee bytes changed in the three addons. OpenMW0.51:
watch at500, combat at300, release at1200, passive return at500, successful-hit
callback retaliation from500. Seven swings yielded6 single25-damage hits and
one strict-range miss at37.2; minimum interval2.068s, windups0.433–0.446s.
Manual weapon provocation, native save/load and varied terrain remain UNTESTED.

DECIDED / IMPLEMENTED; numeric TEST / NOT FINAL. Ordinary and diseased Shalks
now have120 Health,30 natural AR and25 physical damage; their successful bite
adds10 Fire over the existing1s contact effect. Keep level10,250 Fatigue and
Fire75%/Poison50%/Frost weakness25%. Blight keeps the common scaling, producing
168 Health and36 physical damage with the same armor/fire. The special weakened
`shalk_diseased_hram` retains its relative weakness: Health120→48, damage30→15,
AR80→30, level5/Fatigue150 unchanged. No power attack; ordinary encounter
behavior is revised by the follow-up above.

All four exact sources use the existing native-AI contact executor. Maximum
surface gap to start a swing is24; at the actual Hit key it is32. Recheck the
same opponent, facing, vertical separation and obstacles at contact. An early
native swing request can use the existing bounded closing step toward gap16,
for at most0.75s. Native success is suppressed; only one validated receipt
enters the existing Combat/disease/fire pipeline. Fire remains post-defense:
blocked, avoided, lethal or zero-damage contacts cannot add the effect.

The existing animal cadence owner now also accepts ordinary timed bites.
Shalks reserve2s from the admitted swing's start, including misses and
interruptions. Use installed animation Start/Hit keys for a0.45s baseline
windup, composing existing speed modifiers. After Hit, stretch the recovery
tail to cover the remaining interval; native pursuit can take over. Stance
changes and rejected range admission do not spend the interval. They never
earn a charge witness or power multiplier. Current saves preserve remaining
cooldown/contact serials and discard an uncommitted contact; no old-save migration.

TESTED:14 focused Lua suites,24 native-builder checks and addon parity. A
scoped OpenMW0.51 run observed10 swings per ordinary/blighted Shalk,8 landed
receipts and2 retreat misses each. Windups were0.421–0.449s; shortest observed
start intervals2.107/2.034s respectively. Native Health120/168, physical25/36
and the registered10-point Fire record were verified. Exact range boundaries,
all four sources, duplicate/contact guards and current-save cadence are model
tested; broader gameplay acceptance remains UNTESTED. The first exterior of a
fresh test game now supplies an ordinary Shalk left and blighted Shalk right
through the existing developer fixture. Its placement is model-tested.

Validation and remaining native checks:
[Shalk acceptance](../KNOWN_ISSUES.md#shalk-bites-and-lighter-stats--2026-11-15).

## Alits and Kagouti — 2026-11-02

2026-11-16: the user accepts Alits and Kagouti as complete for the current
pass, including recovery behaviour and reduced scale. Move on to Guar design.
Outstanding coverage below remains follow-up work, not a new test result.

2026-11-16 DECIDED / IMPLEMENTED: Alit native base scale1.00→0.85 and
Kagouti1.00→0.75, including all3 Alit and5 Kagouti exact sources already
covered by the contact profiles. Central `smallAnimals.profiles.*.nativeScale`
feeds the existing creature builder's optional scale field. The builder writes
one absolute XSCL, preserving all other native fields and unrelated records;
rebuilds cannot compound the reduction. HP/Fatigue/Speed/damage/armor, attack
tempo, special attacks and the new recovery tactics remain unchanged.

Contact remains a fresh physical surface-gap check at Hit, using the reduced
body and current ray heights. Start/Hit gaps stay40/48 (Alit) and56/64 (Kagouti),
with the same32/48 closing-step goals; these are gaps between physical surfaces,
not distances between actor origins. Smaller bodies therefore shorten the
total center-to-center reach without a second numerical reach reduction.

TESTED:25 Python builder tests,4 focused Lua model suites,2 Lua syntax targets,
idempotent build, and byte comparison of all3 addons: only8 CREA XSCL fields
per addon changed. Scaled-physics models cover start/Hit boundaries and late
retreat. Scoped native OpenMW check: each ordinary species completed10 swings,
8 stationary-target hits and2 misses after retreat during windup. No duplicate
damage and no stationary miss in that run. A separate native comparison with
temporary copies of the pre-change records confirms render height ratios
0.85/0.75 (Alit123.70→105.14, Kagouti168.01→126.01 world units).
Variants, native current-save load,
slopes/crowding and subjective visual reach remain UNTESTED. Full restart and
fresh actors are the native-content test baseline; no old-save migration.
[Scale/contact receipt](../data/animal_balance/20261116_alit_kagouti_scale.json).

2026-11-16 DECIDED / IMPLEMENTED: species-specific recovery in player combat.
This reopens behavior after the earlier current-stage acceptance; reach,
stats, damage, power classification and start intervals remain unchanged.
The existing native contact executor shares its approach runner with these
short actions, triggered once at the admitted swing's actual Hit key (misses
also recover). `animal_combat` supplies normal/power/run-up classification and
the remaining attack interval; recovery never extends that interval.

- Alit: hold for0.18s, then one forward-running30-degree chord around the
  copied visible target, keeping the current radius. Alternate sides each
  admitted manoeuvre. Finish on arrival or after1.0s total. Only start within
  root distance240; observed target displacement>80 or range>240 returns to
  native pursuit immediately. No strafing, repeated orbit or backing away.
- Kagouti: only a standing/running power strike holds movement for0.65s after
  Hit, turning at at most90degrees/s. Normal attacks retain native pursuit.
  After the brief hold, native AI can close a new gap during the remaining
  cooldown and earn the existing running power; no manufactured run-up retreat.
- Both use fresh observer sight (maximum age0.5s), preserve native attack
  clips, and yield on reactions, invalid/different targets, swimming, death,
  Calm/other control and blocked routes. An Alit's own FOV loss can finish only
  its already frozen leg within the same deadline; walls/invisibility cancel.
  The runner's actual manual-control ownership is distinct from Illusion's
  suppression of admission, so cancellation restores AI instead of abandoning
  a paused lease. NPC/creature opponents retain native movement; no new
  perception source or global combat coordinator is introduced.

Central TEST / NOT FINAL tuning: `creatures.smallAnimals.profiles.alit` and
`.kagouti.recoveryTactic`. Current saves retain the alternating side, contact
serial, spent recovery notification and remaining attack cooldown. Load drops
the short route/sight and restores native controls; no replay or old-save
migration. No localized text, native records, dependencies or registration
changes. Fresh-game developer fixture: Alit left, Kagouti right.

TESTED:14 focused Lua models and9 syntax targets. Scoped OpenMW smoke:
Alit9 completed swings/contacts,9 side actions (actual forward displacement,
zero strafe input); Kagouti11 completed swings/contacts and4 power-only holds.
Both reacquired after a lateral retreat. Raw normal/power damage stayed65/97.5
and90/135; Kagouti final penetration stayed0/15%. A12th Kagouti windup was
cut off by the finite probe. Visual smoothness, tight spaces/crowds, variants,
replacers and native save/load remain UNTESTED. The inherited content-path and
external Lua Physics startup errors reproduced, outside this task.
[Native receipt](../data/animal_balance/20261116_alit_kagouti_recovery.json).

2026-11-15 accepted by the user as complete for the current creature pass.
The remaining validation items below are follow-up coverage.

2026-11-15 DECIDED / IMPLEMENTED. These eight records now use the shared
creature contact executor and receiver. Alit maximum start/contact surface
gaps are 40/48 units. Kagouti 56/64. The existing short closing step targets
32/48 respectively when native AI requests a swing too far away. Range
admission precedes spending the swing interval and run-up. At the actual Hit
key, measure fresh opposing physics rays, front arc and obstacle clearance.
Only that receipt can deliver damage. Native success and its pre-Lua side
effects are suppressed through the existing contact authority. The shared
receiver retains disease transfer, post-defense venom, normal/power damage,
AP and Impact. A validated receipt retains its attack group if playback ends
before delivery. Current saves retain contact serials; loading discards an
uncommitted contact and restores the existing remaining swing interval.

TESTED in OpenMW 0.51 on ordinary Alit and Kagouti. Each made 12 swings,
with 10 owned hits and 2 misses after retreat during windup. Each landed
contact delivered once. Initial tuning is TEST / NOT FINAL; model tests
cover exact boundaries, late obstacles/back-facing targets, current load,
all eight records and normal/standing/running-power receipts.
[Remaining checks](../KNOWN_ISSUES.md#alit-and-kagouti-power-attacks--2026-11-02).

DECIDED / IMPLEMENTED. OpenMW selects a native target and swing. Requiem
classifies the actual unarmed contact before defensive damage processing.
For an ordinary Alit the raw damage is 65 normal and 97.5 power. An ordinary
Kagouti deals 90 normal and 135 power. All three Alit and five reviewed Kagouti
records inherit these rules using their own base damage. The mating Kagouti
and pack leader retain their native quest packages.

- The first two native melee clips are ordinary at rest. The third is a power
  strike. Both standing and running power swings reach their native Hit key
  at 40% of native speed, composed with existing speed modifiers. Ordinary
  attacks reach that key at their original tempo.
- From the start of a normal swing the next swing can start after 2.4 s.
  A power swing reserves 3.2 s from its start. A miss or interrupted swing
  still spends the interval. Native readiness can make the gap longer. Each
  actor saves the remaining simulation-time interval. After the Hit key, slow
  the remaining clip if needed to cover that interval. OpenMW can turn and
  run during recovery. A forward run that takes over the lower body can earn
  the next charge. If the clip is interrupted, the actor blocks fresh swings
  for the unspent interval. OpenMW also uses attack1 for equip/unequip
  requests on non-bipeds. These stance changes do not spend attack recovery.
- A land attack can also be power after an actual forward run toward the same
  opponent: at least 0.30 s at 120 units/s or more, with both forward and
  target alignment at least 0.7. The 0.4 s grace allows braking at contact.
  Ordinary walking, lateral travel, swimming and attack animation movement
  cannot build a run-up. The run-up is spent when the next swing starts.
- Both types of power hit use the common 1.5 damage multiplier once. On a
  Kagouti only a power hit gets its 15% natural AP. An ordinary hit has 0%.
  Only the designated head strike can knock down through the normal Impact
  checks. Diseased/blighted Alit venom still goes through the existing
  successful-hit defenses. The existing observer selects targets and native AI
  pursues them; physical reach now follows the shared contact profiles above.

TESTED in OpenMW 0.51 with ordinary Alit and Kagouti. The armor log recorded
Alit raw damage 65/97.5/97.5 and Kagouti 90/135/135 for normal, standing power
and running power. Kagouti final physical penetration was 0%/15%/15%.
Original animation keys exist on all three native attack clips in both species.
With the slower tuning in a disposable OpenMW run, the shortest observed
start-to-start gaps after a normal and power swing were 2.45/3.28 s for Alit
and 2.87/3.41 s for Kagouti. A running Alit attack2 took 0.83 s from start to
damage and a standing Kagouti attack3 took 1.16 s.

The shared animal motion witness records the attacker, intended victim, group
and swing serial. A single matched native contact can consume it. Current
saves retain the witness and its consumed state; fresh movement must establish
new momentum after load. Balance remains TEST / NOT FINAL. This pass used an ordinary Alit on the left and Kagouti on the right in
the first exterior of a fresh test game; the current fixture is now Shalks. [Validation](../KNOWN_ISSUES.md#alit-and-kagouti-power-attacks--2026-11-02).

## Wild Mudcrabs and Scribs — 2026-11-01

2026-11-15 DECIDED / IMPLEMENTED: wild Mudcrab land speed rises from1.15×
to1.25× native (about8.7% over the preceding tuning). Applies to ordinary,
diseased and nest sources through the existing movement owner. Bite timing,
reach, stats and behavior are unchanged. Focused movement model TESTED;
new native speed feel UNTESTED. Merchant remains excluded.

The user accepted this pass as complete for the current stage on 2026-11-02.

DECIDED / IMPLEMENTED as revised on 2026-11-02. Wild Mudcrabs and Scribs use
ordinary creature AI and the shared Requiem observation rules. OpenMW selects
their combat movement and attack animations. The Mudcrab's custom territorial
response and the Scrib's retaliation and escape routines have been removed.

| Preserved balance | Mudcrab | Scrib |
|---|---:|---:|
| Land speed relative to native | 1.25 | 1.25 |
| Maximum surface gap at the actual Hit | 16 | 32 |
| Base physical damage | 30 | 10 (15 blighted) |

OpenMW chooses the opponent and attack for both species. For a Scrib's
requested native bite, the contact executor checks facing, height, obstruction
and physical surface distance before playback. A gap above 32 defers the swing.
If the original target is physically visible, a short land step may approach
its copied location with a preferred gap of 16. The existing ground runner
releases controls after at most 0.75 s, on arrival, or when the target, route
or control state changes. OpenMW then chooses the next action. At the real
Hit key, the same target must still pass the strict 32-unit check. Loading
drops a pending step, restores AI controls and retains the last contact serial.
Mudcrabs continue to use their existing native swing and Hit-key check. A qualifying Scrib
bite applies Requiem's poison knockout for 4 s through the victim-side poison
receiver. Effective Poison Resistance of 50% prevents paralysis and repeat
protection lasts 10 s after an applied episode ends. The receiver gives the
attacker no instruction to flee. Save/load retains the contact serial and the
normal poison state. Encounter plans and escape timers are no longer saved.

The builder takes native Fight/Flee from the source for these six records:
ordinary and diseased Mudcrabs 83/30, nest Mudcrab 90/30, ordinary and blighted
Scribs 50/0, diseased Scrib 50/30 in the reviewed masters. Merchant, follower and other special
records remain outside this change.

TESTED in disposable OpenMW 0.51 gameplay with ordinary animals. Native claw
hits delivered 30 damage. A provoked Scrib dealt 10 damage, triggered the
four-second Requiem poison knockout and continued making native attacks after
paralysis took effect. With the windup check enabled, the engine requested bites at surface gaps
of 35.5 and 39.7 in two stationary-target positions. Both requests were
deferred. After closing, the Scrib started at 26.2 and 22.0 respectively
and dealt physical damage. The poison knockout also applied. Model tests
check obstacles, a dodge after commitment, duplicate keys, interruption
of the step and restoration of controls and contact serials on load.
[Pending checks](../KNOWN_ISSUES.md#wild-mudcrab-and-scrib-encounters--2026-11-01).

## Cliff Racers accepted for the current stage — 2026-11-01

The user accepts the detailed behavior pass for ordinary, diseased and blighted
Cliff Racers as complete for this stage. The implemented combat cycle is
described below. Its final wide orbit is still UNTESTED in OpenMW. The remaining
[gameplay checks](../KNOWN_ISSUES.md#cliff-racer-simple-close-combat-cycle--2026-10-28)
can be revisited independently of work on the next creatures.

## Cliff Racer simple close-combat cycle — 2026-10-28

DECIDED / IMPLEMENTED;6 Lua syntax checks and14 scoped mocked-API models
TESTED / PASS; this wide combat orbit remains UNTESTED in native gameplay.
Numerical tuning is TEST / NOT FINAL.
The user's clarification supersedes the earlier interpretation of “no circles”:
the creature SHOULD fly around the Player on a broad circuit between attacks.
Only the previous10–20s empty intervals were unwanted. The frozen short retreat
and arrival wait were the wrong interpretation and are removed. Historical
short-retreat values/results remain in CHANGELOG_DEV and their evidence snapshots.

Extend the existing animal response, flying tactic, physical runner and attack
executor; no parallel controller. An admitted finite Combat episode approaches
the Player, attempts one close animation Hit, makes a broad moving arc, then
approaches again. There is no mandatory full revolution, distant staging point
or hovering wait before the next approach. A target stopping does not require a
new distant alignment. The optional bounded close-chase side maneuver remains.

After either a Hit or miss, cancel only the owned clip, reset runner progress
and enter the existing `clearance` stage. Copy the latest authorized observed
point once as its center. Every frame derive a new destination from the racer's
ACTUAL radial angle plus30 degrees about that same center, goal radius750 and
height400 above the copied Player root. The advancing destination cannot be
reached and held as a stationary waypoint. Forward movement and ordinary flight
rotation remain in the shared physical runner; no strafing, teleport or collision
bypass. Turn360deg/s and speed multiplier1 apply to this stage.

The750 setting is a destination radius, not a promised physical track radius:
continuous30-degree lookahead tends toward about650 horizontal radius. Actual
expansion depends on start pose, speed, terrain and the finite time. The stage
ends at2.30s regardless of radius reached or angular travel, then directly
approaches with fresh sight or reacquires the last known point. Each destination
advance preserves the same elapsed clock. Removed obsolete controls:
clearanceMinimumSeconds, clearanceArrivalDistance, clearanceDistance and
clearanceSideDistance. Pre-combat watch remains radius1400 /height400.

Keep admission of the Combat episode separate from current visual confirmation.
An already committed arc may continue around its copied center through brief
self-turn FOV loss until its same2.30s deadline; neither fresh nor hidden target
movement updates that center. Sight loss removes our native Combat package and
cancels pending attack opportunities. From ordinary approach, only at most160
units/0.25s of an already copied leg may finish, then turn toward the last seen
point through the actual240-degree body-yaw FOV. No hidden transform read or new
hidden attack. Existing8s lost-sight expiry, territory/leash and foreign-control,
reaction, obstacle, death and space guards still terminate/intercept the action.
Visible-windup evasion keeps its existing priority and cooldown.

New attacks require fresh sight, facing and plausible Hit-time proximity derived
from bounded confirmed motion samples. Planning distance135 and facing25deg do
not enlarge physical reach120. For slow targets only, a read-only physical probe
outside135 and within256 may admit an already reachable physical surface. It
emits no receipt/damage/roll. The animation's actual Hit consumes one strict
120-unit ray opportunity; genuine last-moment dodges and walls still win.

Full-body attack windup pins native translation. Moving targets select at most
0.20s start-to-Hit through actual-key playback speed (about4 for the installed
0.8s track); stationary targets retain2.2 playback (about0.364s). Preserve full
All-mask clip, start key, actual future Hit and one contact receipt. There is no
pose skip, hidden upper-body strike or injected movement. Flight multiplier1.50,
damage40/58, diseases, perception and shared creature/hound consumers are retained.

Current saves preserve existing serial/evasion state and cancel transient
attack/navigation/orbit center on load. No old-save migration, new registration,
external file edit or addon/Reqtificator rebuild. Native appearance/cadence,
moving-target contact, packs, obstacles, slopes and current load need restart
and gameplay confirmation. Mock collision spheres are stress assumptions, not
measurements of native bodies; the conservative moving70+35/360-versus300
planning boundary in the earlier snapshot is not established as solved.

Additional conservative moving fixture: flyer1135 /retreat300 with centered
70+20 spheres gives one strict contact at6.56s and no second by15.5s (Player4900
still within5000 leash). Fresh sight persists; body collision and135-distance /
25-degree start admission can strand the approach. A separate-process A/B with
the reconstructed previous frozen45/140/160 /2.20–2.30s clearance also gives
only one contact in12s. This is an existing modeled attack-planning boundary,
not evidence that the new orbit caused it. Keep this explicit stress case;
do not inflate reach/speed/leash or claim all fleeing bodies are solved.

The new tactic regression checks actual translation, radial expansion, angular
progress, continuously advancing destinations beyond arrival distance, immutable
copied center, total deadline and interruption/load. At mocked speed1135 the
isolated2.32s sampled stage moves773 units, reaches horizontal radius661 and
travels242 degrees; these are model results, not a native measurement of this
new flight. Real-body-FOV observer/runner/executor models cover repeated strict
contacts and bounded pursuit separately from visual acceptance.
Full-chain stationary1135 gives4 contacts/12s, max gap3.50s; retreat120 against
flyer450 gives3/12s, max gap3.76s. All16 prior450-speed pursuit scenarios remain
checked over their original24s windows, including targets180/250/300, without
weakening their original repeated-contact/start/gap criteria. Their physical
arc geometry/deadline checks are added alongside the new native-like cases.

Startup repair remains implemented and scoped native TESTED: after the earlier
LOAD core.magic and cumulative item-grant failures were repaired, native
22:46:35 SPAWN/AIRBORNE_READY placed one ordinary racer1800 ahead/300 above ground.
The earlier46 attack starts/45 physical-ray contacts prove startup and that
previous contact route, not acceptance of the new broad orbit.
[Startup evidence](../data/animal_balance/20261028_cliff_racer_missing_startup.json),
[historical short-cycle snapshot](../data/animal_balance/20261028_cliff_racer_simple_combat.json).

## Cliff Racer pursuit of fleeing targets — 2026-10-28

Historical implementation and failure diagnosis; superseded by the simple
close-combat cycle above. Values/tests below describe that earlier version.

DECIDED / IMPLEMENTED; numerical tuning TEST / NOT FINAL; native validation
INCOMPLETE, pursuit passivity is a KNOWN ISSUE. The user reports frequent empty-space bites against a
retreating Player and requests stronger pursuit/further speed. The prior user
log has13 racer contacts/10 misses; it is not a controlled pursuit comparison.
Source inspection identifies stationary telegraph, frozen approach/Hit goals
and a native full-body attack that can pin translation during windup.

Extend the existing `cliff_racer_tactics`, shared runner and `predator_attacks`
executor. Estimate velocity only between new confirmed same-target sight
serials. Bound sample time/displacement/speed; reset on sight loss, stale or
discontinuous evidence, target change, cancel and current load. Between polls,
prediction includes the copied sample's age; it never queries a hidden target
transform. A moving-away target enters pursuit instead of obligatory orbit/
fixed alignment. A lateral forward lane lets the racer overtake without trying
to fly through the Player's physical body, then turn inward toward the
predicted Hit point while continuing its moving telegraph.

The executor derives the next windup from actual animation start/Hit keys and
configured playback speed. Active remaining time uses the actual animation
clock/speed when available. Public clock values are absolute key time, not real
seconds, and missing keys can be nil. The installed vanilla attack2 windup is
about0.8 key seconds; playback1.5 previously meant0.533s, enough for a runner to
leave a short120-unit ray. Increase playback to2.2 (about0.364s for that asset).
No root-motion, animation-mask or synthetic translation workaround is used.

Admission predicts the target at Hit while conservatively assuming the racer
can be pinned throughout its windup. Require facing and a close plausible
future point; navigation lead may be capped, but an unreachable true prediction
cannot be clamped into attack permission. Before the final short commitment
window, a new visible sample can cancel a lost plan and retry pursuit through
the same movement lease. A pursuit miss does not force the full480-unit exit/
orbit. Successful contact retains clip cancellation and outward body clearance.
The actual animation Hit still tests one strict120-unit physical ray fan and
can miss a real sidestep; no predicted-point damage, repeated Hit or extra range.

Increase the existing exact-species flight multiplier1.20→1.50, a25% increase
over the prior version. The existing Speed owner still composes physical slow,
Mobility Load and external attributes once. Keep40/58 damage, native disease,
the normal stationary pass, shared evasions, finite perception/episode rules,
native NPC-opponent movement and ground/hound consumers. New chase/velocity/
retry state is transient; current saves retain existing attack/evasion state
and abort actions on load. No addon rebuild, migration or external asset edit.
Central tuning: `creatures.cliffRacers.flightSpeedMultiplier`, `flightTactics.pursuit`
and `attacks.swoop.speed`.
Pursuit planning defaults: minimum target/away speeds90/30, sample interval
0.04–0.35s, maximum observed speed1600 and displacement600; lateral lane240,
forward staging140 and progress margin20, arrival150; extra lead0.35s,
navigation lead caps1.2s/600, turn180deg/s; strike/abort planning distances
125/145, facing22deg, terminal commitment0.10s, retry0.25s and moving
telegraph0.20s. Planning distances do not change the real120-unit ray.

Validation uses the actual runner and executor, real absolute installed KF keys,
sampled sight, physical body collision and a fully pinned native-shaped windup.
Repeated physical120 contacts pass on straight retreat speeds120/180/250/300/350
with victim radii20/35 and conservative combined footprint120. An unreachable
speed600 target causes pursuit rather than attacks. Stop/turn, pre-terminal
cancellation, actual final-window miss, lost/stale/jumping sight, wall, nil
animation keys and current load are modeled. Shared ground/hound/evasion and
the real observer chain remain covered. These are models, not native proof of
terrain, animation synchronization or hit rate after this change.
[Pre-change native marks and timing audit](../data/animal_balance/20261028_cliff_racer_pursuit.json).

Native follow-up: the user reports inactive pursuit. The mandatory side/forward
overtake can put the Player in the flyer's rear blind sector, causing fresh-sight
loss and pursuit→circle resets. The earlier pursuit model supplied constant
visibility; its real runner/executor now fails when composed with the actual
240deg body-yaw field of view (modeled50s at target speed300:0 attacks). A new
native log fragment likewise has7 pursuit entries and no attack starts. Stopping
the target can separately send it back to align500. This is not a speed-only
problem. This diagnosis led to the subsequently approved simple cycle above: retain
admitted aggression, default to close approach, bound optional maneuvers and
reacquire from finite copied evidence. New attacks still require sight and
physical contact. A separate finite territorial-leash release is not this
sight/planning failure.

## Cliff Racer close-contact follow-up — 2026-10-28

DECIDED / IMPLEMENTED; tuning TEST / NOT FINAL; focused models TESTED with
mocked engine APIs, updated native distance/feel UNTESTED. The user reports that
the flight is interesting but the racer appears to hit from too far away.
Shorten the actual forward physical Hit ray from180 to120 and the copied
approach-goal windup threshold from220 to150. The flyer must approach before
starting its existing attack2; damage40/58, Hit timing and evade rules remain.
The120 is measured from the flyer's root-ray origin to the victim's physical
surface, so it is not directly comparable to the Rat/Forager32/48 surface gaps.
The approach threshold is not a hit guarantee or additional damage range.

The shared flight-ray receipt now carries the physical ray origin from Hit.
The victim receiver validates finite origin/Hit points and their length<=reach,
without replacing the admitted intersection with a later feet/root distance
check. A tall victim or either actor moving before local-event delivery must not
invalidate a real short ray contact. The strict ray still intersects the exact
victim first; no retrace, extended ray, retry or native fallback. Ground
surface-gap creatures and the hound's existing receipt rules remain unchanged.

Validation:3 syntax checks and7 focused/shared models PASS (racer attacks,
tactic, observer, victim contact, small-animal attacks, hound attacks/tactics).
Coverage includes actual-config inside/outside ray boundaries, finite/bounded
receipts, moved source/target roots, once-only contacts, short-reach contact
while the windup is pinned, physical-body exit and shared ground consumers.
An attempted130 windup threshold failed the modeled combined-body approach;
150 retains approach clearance without increasing the real120 ray. Native
close approaches, visual contact and moving-target results need user testing.

## Cliff Racer pressure, reactive flight and aerial sight — 2026-10-28

DECIDED / IMPLEMENTED; tuning TEST / NOT FINAL; focused models TESTED with
mocked engine APIs, updated native gameplay UNTESTED. This supersedes the first
prototype's indefinite territorial watch and numerical tuning below. The user
requests faster, more active racers, a quick escape from a visible melee windup,
and strong aerial vision. Scope remains the three exact official racer sources.

The existing movement Speed owner applies `cliffRacers.flightSpeedMultiplier=1.20`
by inverting native Fly GMSTs; no second modifier owner, base-stat edit or control
scaling above1. Existing physical slow/Mobility Load and external Speed changes
compose once. Cruise/dive/exit factors are now0.8/1/1, circle wait0.45s,
telegraph0.4s, recovery0.55s and per-slot offset0.25s. Retain the physical-body
exit bend (side250/forward100), with a shorter480-unit exit and2.75s timeout.
HP, damage40/58 and Hit timing remain unchanged. The initial reach180 is
superseded by the close-contact follow-up above.

Fresh continuous confirmed observation admits Combat after2.5s normally or0.75s
for blighted racers, even without intrusion into the original1100/1800 zone.
Close intrusion/provocation still admits it earlier. Hearing/unconfirmed/hidden
evidence cannot pay that timer; loss resets it. Already admitted Combat resumes
on fresh sight anywhere inside its existing finite episode leash, removing the
second intrusion gate that stranded a returning racer in circles. Adjacent
exterior cells in the same world retain that episode/anchor; interiors/other
spaces and ordinary ground creatures preserve their prior termination rules.

Extend the existing `predator_evasion` action used by the hound. At a new actual
perception sample only, copy the visible melee weapon's windup, point and facing.
An idle drawn weapon, ranged weapon, spell or hidden windup is not a cue. The
same one-cue, delayed/Fatigue/cooldown mechanism sends a forward-only flying side
arc and100-unit climb through the shared physical runner. Reaction0.10s,
cooldown3s, Fatigue12, chance1 within the explicit range/facing/height gates;
max distance320, reach margin200, height200, arc55deg, outward140, flight0.65s
and turn420deg/s. Chance1 adds no random rejection; cooldown, commitment, sight,
Fatigue, obstacles and timing still prevent guaranteed escape. Committed own
attacks and hit reactions win; after evasion, resume alignment rather than
another idle circle. No invulnerability or collision bypass. Current saves keep
cooldown/consumed cue and abort transient flight on load.

Racer vision extends the same shared observer/witness calculation: range4200,
horizontal cone240deg, gain×1.6, clear exposed confirmation through3000 only with
lighting visibility>=0.35. Use yaw for this species' eye cone so a target below
it remains visible without pitching the body down. Keep LoS, trained Sneak,
lighting, Invisibility and Blind; other species/NPC vision is unchanged. Notice
4200, normal/blighted leashes5000/5500. Combat perception polls0.10s (routine
polls retain0.20s), and pose reads require a new observation serial; cached sight
cannot reveal a hidden new windup between polls.

Validation:10 syntax checks,18 focused/shared models and202 registrations PASS.
Evidence: [pressure pass](../data/animal_balance/20261028_cliff_racer_pressure.json).
Native feel, actual dodge success, detection in varied light, packs and current
save/load still require user testing. No addon rebuild, migration, new script
registration or external dependency edit is required for this Lua-only pass.

## Cliff Racer flying-pass prototype — 2026-10-28

First implementation and native validation history; current tuning/pressure,
vision and evasion rules are specified above.

DECIDED / IMPLEMENTED; numbers TEST / NOT FINAL. The approved prototype is a
flying predator that watches/circles, aligns, telegraphs a swoop, attempts one
Hit, exits low through an outward bend and turns for another pass. Scope is
exactly `cliff racer`, `cliff racer_diseased`, `cliff racer_blighted` through
`balance.creatures.cliffRacers`; no new `byRecordId` balance copies. Keep the
existing animal stats and ordinary/blighted physical damage40/58, native disease
carriers and common Armor/Guard/impact/retaliation owners.

Extend the existing `stealth_observer` and `small_animal_behavior` response,
`property_watch_run` control owner, `creature_attack_profiles`,
`predator_attacks` executor and `predator_attack_contact` victim receiver.
`cliff_racer_tactics` selects flying legs inside that response. Flight uses
forward movement, yaw and pitch controls with physical corridor checks; no
gameplay teleport or ground-navmesh route. Other runner modes retain their
existing behavior. Confirmed copied perception selects legs; a committed
contact/exit route freezes its selected point rather than homing toward a hidden
target. Hearing alone turns attention and does not authorize an attack.

Ordinary/diseased racers are territorial: notice2400, attack1100, leash3500.
The initial territory anchor decides intrusion, so watching the Player cannot
move the racer close enough to provoke its own attack. Blighted racers are
aggressive: notice2600, attack1800, leash4500. Lost sight expires after8s.
Current prototype: cruise height240, watch/combat orbit radii1400/600,
telegraph0.65s, approach turn cap40deg/s, strike start220 and actual physical
ray reach180; only the existing attack2 Hit can grant one contact. Cruise/dive/
exit forward factors0.65/1/0.85 compose with native movement. Actor-derived
phase offsets stagger independent passes; this is not a coordinated pack owner.

After consuming the Hit opportunity, end only the owned attack clip and reset
the movement-progress baseline. Its full-body attack root motion otherwise pins
the flyer despite forward controls. A short outward exit leg (side300,
forward100) clears the opponent's physical body before the longer650-unit low
exit at height100; collisions remain active. Stagger/reaction, lost control or a
blocked corridor cancels the attack. NPC/creature opponents retain native AI
movement and target selection, with their actual animation Hit observed through
the same owned contact/damage path. The new swooping tactic currently targets
the Player only; autonomous non-Player swoops are not implemented.

Current-version saves preserve the response anchor, episode and shared attack
serial/receipt state; load aborts transient flight/attack/control and requires
fresh evidence. No old-save migration. Native builder exports Fight/Flee0 for
the three approved records into all three owned addons, preserving visual and
other unrelated source fields. The accepted five-small-animal startup fixture
is disabled; one ordinary racer now spawns1800 ahead,300 above native ground.
That fixture alone uses a deferred second placement after the initial ground
teleport resolves; its existing saved-handle/retirement lifecycle is reused.

Validation:8 Lua syntax checks,16 focused/shared models,202 registrations and22
native-builder Python tests PASS; three owned addons rebuilt/rechecked. Initial
native hits confirmed40 damage and exposed the exit stall. The corrected native
ordinary-racer run completed15 exits,14 physical contacts and one miss, with zero
blocked/no-progress reports.120 transform samples show real flight and an
unchanged Player position; temporary probe Health10000 allowed observation,
then that actor was removed. A fresh ordinary100HP racer remains for manual
testing, game open on main-menu pause. The final frozen exit-altitude correction
is model-checked; the native stationary target does not test changing height.
The native attack windup can still briefly hold movement; continuous motion
through every attack frame is not established. Real Player sidesteps, other
variants, broad packs/interiors, replacers, NPC/creature opponents and current
save/load in engine remain UNTESTED.
[Evidence](../data/animal_balance/20261028_cliff_racer_flight.json).
[Pending checks](../KNOWN_ISSUES.md#cliff-racer-flying-pass-prototype--2026-10-28).

## Rat and Forager current-stage acceptance — 2026-10-28

ACCEPTED FOR CURRENT STAGE by the user after the pursuit and stationary-bite
repairs. Rat/Forager behavior, movement and short bites are considered complete
for this pass; next detailed creature work is Cliff Racers. Existing scoped
TESTED/UNTESTED labels below remain factual. Broader variant/interior/lifecycle
checks are follow-up coverage, not blockers for the accepted current pass.
No Cliff Racer behavior proposal is approved or implemented by this acceptance.

## Bite acquisition and route arrival — 2026-10-28

IMPLEMENTED;2 syntax checks,5 focused/shared models and202 registrations PASS.
The user's open-game stationary Blighted Rat failure is reproduced and its
repaired repeated bites are native TESTED. Other source variants remain UNTESTED.
Screenshot072 and in-place console physics show a valid24.191725 surface gap,
startGap24, reach32 and yaw7.61deg. Both forward/reverse rays hit the exact bodies.
The remaining preferred approach0.1917 was inside navigator arrival tolerance4,
so movement stopped while the old acquisition gate kept refusing the bite.

Use `min(reach, startGap + navigation.runPathDestinationTolerance)` for acquiring
and revalidating the bite preparation. Current acquisition28/40 closes that
arrival band; preferred navigation stand-off remains24/36 and actual Hit remains
strict32/48 with the existing physical/arc/height checks. The tolerance comes
from the same central bite navigation configuration, without a new balance knob,
saved state, hound change or visual-bounds contact fallback.

Reloaded scripts in the user's game, then restored the same test rat's captured
position/heading after its normal recovery to Wander. Existing perception
naturally restarted Combat: the first corrected attack started at24.9 (>old24),
hit at6.4 (<32), followed by repeated ordinary attacks. Player coordinates stayed
exactly unchanged. Game left open on main-menu pause; no save file read/written or temporary
Requiem script/registration. [Evidence](../data/animal_balance/20261028_small_bite_arrival_deadband.json).

## Moving-target endpoint and slope follow-up — 2026-10-28

IMPLEMENTED;4 syntax checks,9 focused/shared-consumer models and202 registrations
PASS. Native backward/lateral Player pursuit by Blighted Rat TESTED; other
source variants/interior/save scenarios remain UNTESTED. The user reproduced
the issue in the native log after the first pursuit repair:
the runner rejected the whole long segment because its far end intersected the
intended Player, including a blocked point over800 units ahead. The earlier
model always kept the moving body beyond the copied endpoint and missed this
case. The bite's128-unit height gate also stopped valid distant uphill pursuit.

Pass the explicit intended contact actor to this approach
only. If a footprint ray meets that actor, continue the same ray from its hit
point while ignoring only that actor, still rejecting walls/doors/other actors
before or behind it. Default runner callers keep their original rules; native
body collision is retained. Pursuit uses copied sight points;128 height and32/48
physical reach continue to admit bites rather than decide whether a navigable
slope may be followed. No balance, registration or save-format change.

An actual fresh-game keyboard test held backward movement5s and lateral3s.
Across measured movement windows Player/Rat travelled1650.2/1649.8 and
732.4/580.9 units; the rat moved in all20 retreat samples and11/13 lateral
samples. There were zero path-block refusals caused by the distant Player.
Nine subsequent physical bites remained within32. Three brief path-exhausted
retries on uneven ground resumed movement/attacks; long/interior routing still
needs verification. No save was loaded or saved, and the temporary sampler was
removed with the exact original manifest restored.
[Native/model evidence](../data/animal_balance/20261028_small_bite_endpoint_followup.json).

## Moving-target bite pursuit repair — 2026-10-28

This first repair was insufficient in native gameplay; the endpoint/slope
follow-up above supplies the current implementation and validation status.

IMPLEMENTED;2 syntax checks,7 focused/shared-consumer models and202 registrations
PASS; native gameplay after this repair
UNTESTED. The previous short-bite probe used a stationary Player and did not
validate a running target. The user reports that rats wait until the Player
stops. Reproduction with the actual executor confirms that a copied sight point
can lag behind the moving physical body: missing contact witness called hold,
which cleared the route between perception samples.

Separate pursuit from contact admission. Without a current physical witness,
continue the existing runner toward the copied confirmed point; its navmesh and
physical obstacle checks still apply. With a witness, retain the exact24/36
stand-off. Missing witness never authorizes a bite; start and actual Hit keep
their existing physical32/48, arc and height gates. No live target transform is
read by pursuit, no native128 fallback, numerical or save-format change.
The actual executor plus actual runner model advances for40 moving-target frames
with0.2s copied observations lagging60 units, positive forward controls on every
frame, no pursuit live getters or early bite. Fresh sight after stopping permits
a strict32 Hit; a wall still blocks movement. Restoring the old hold makes that
regression fail. [Evidence](../data/animal_balance/20261028_small_bite_moving_target.json).

## Short physical bites — 2026-10-28

DECIDED / IMPLEMENTED; numeric TEST / NOT FINAL;31 Lua syntax checks,19 focused
models,202 registrations and21 native-builder Python tests PASS. Native
approach and real HP damage from the four tested aggressive variants are TESTED;
other native scenarios below remain UNTESTED. The user selects32 world units
for Rat bites and48 for Kwama Foragers. These are physical surface gaps at Hit,
not notice/Combat-start distances or center-to-center radii. Scope remains the
same10 exact rats and3 Foragers. Healthy rats retain fleeing and do not select
attacks. Global fCombatDistance128, weapons, other creatures, stats, disease
carrier lists, initial response/attack/leash ranges and run/clip targets remain.
This section supersedes the earlier native128-unit bite/contact contract and
native-cooldown description for these13 sources; previous dated sections retain
their historical implementation and test results.

OpenMW0.51 has no public individual Creature reach override. A victim-only damage
filter would run after native disease, block and elemental-shield side effects.
The existing `predator_attacks` executor and `predator_attack_contact` receiver
therefore also serve these small creatures. The helper retains a native Combat
target for intent but owns close navigation and ordinary attack1/2/3 playback;
each Hit admits only one opposed-physics-ray surface witness within32/48 and the
30deg contact arc. Shared `melee_contact_geometry` extracts the player weapon
owner's existing surface-ray calculation without changing weapon behavior.
Rendering bounds choose ray heights only; navigation extents never grant reach.

Prefer75% of reach (24/36) for approach; acquisition also admits the navigator's
existing4-unit arrival tolerance (28/40), capped at physical reach as specified
above. This retains a small windup margin, using copied
perception for approach and current target geometry only at Hit. Close navigation
uses4-unit horizontal point/destination tolerances and30-unit physical-ground
height tolerance; ordinary flee navigation retains its30/60 defaults. The latter
fix prevents a zero-horizontal navmesh node offset6–10 vertically from stranding
the closer approach. Other shared-runner users retain their original defaults.
The existing attack-clip target duration and physical-slow owner compose once;
owned recovery0.20s and acquisition settle0.10s remain separately configurable.
Native GMST/encumbrance fatigue payment is used for these owned ordinary bites.

The source accuracy owner forces native misses for the13 exact unarmed sources,
preventing native128-unit contacts and their pre-Lua side effects. Combat rejects
unowned duplicate native events before its observers. The same executor observes
actual native/foreign attack and swimattack Hit keys without taking foreign
controls, so forced attacks also obey32/48. Unrelated walk/run/idle playback
does not discard the observed attack; its original group must still play at Hit.
A native-observed receipt may pass
the healthy profile's own-attack prohibition; it does not grant healthy-rat AI
aggression. Stale/invalid/duplicate receipts are rejected before payloads.

Accepted owned contacts retain authored10/15 rat and15/22 Forager damage through
the existing animal stat resolver. Native-style permanent common/blight/Corprus
transfer uses carrier spells, fDiseaseXferChance and matching resistance/weakness,
before victim Combat as with native contact. Rejected contacts cannot infect.
The shared elemental-shield owner handles these owned contacts on Player/NPC/
Creature, including the native creature magicSkill source. Guard, Armor/AP,
Avoidance and Impact remain in the common victim pipeline. No native Reflect.

Current saves retain executor serial/cycle plus existing control restoration;
load aborts in-flight attacks and requires fresh perception. No migration or
extra registered actor script. Focused models and native acceptance results are
recorded in [bite evidence](../data/animal_balance/20261028_small_bites.json).
The second disposable OpenMW0.51 probe recorded3 contacts each from Diseased Rat
and Blighted Rat, and5 each from ordinary and blighted Foragers, during separate
8s phases. All three ordinary attack variants appeared, with actual Player HP
loss and no native fallback contacts. Maximum measured rat/Forager surface gaps
were6.6/25.2, within32/48; these close contacts do not establish the exact maximum
reach boundary. The30-unit ground-height tolerance removed the first probe's
close-path stalls; none occurred during those four short phases.
Native disease/retaliation, swimming/foreign-control and all13-source gameplay
remain separate pending checks in [KNOWN_ISSUES](../KNOWN_ISSUES.md#short-bites--native-validation-2026-10-28).

## Small-animal audible attention — 2026-10-27

IMPLEMENTED;3 Lua syntax checks,5 focused perception/control models and202
registrations PASS; native turn after this fix UNTESTED. Screenshot071 and its
23:48:10 log confirm both Foragers heard unsneaking rear footsteps: noise20.9/s
and19.1/s, distance231/364, front=false and WARNING. The helper copied the sound
but returned immediately in `aware`, leaving native Wander without a reaction.

`aware` now uses the existing runner's stationary `hold(dt, point)` to face the
copied heard or confirmed distant-sight point. Existing360deg/s turn cap,
NoAttack, zero movement, per-profile notice/leash/memory and all foreign-package,
Illusion, owner, incapacity and lifecycle guards remain. Qualified hearing still
uses the shared current-profile/noise/suspicion gates; no hearing balance change.
Quiet hidden movement cannot update the copied point, and attention expires
without fresh evidence. Fresh confirmed sight within attack range releases the
stationary lease before native Combat. Healthy rats continue their flee branch.
This adds the missing turn, not a new hearing-only approach or blind attack.
[Screenshot-correlated evidence/checks](../data/animal_balance/20261027_small_animal_hearing.json).

## Small-animal reaction repair — 2026-10-27

IMPLEMENTED; scoped native reaction checks TESTED.5 changed Lua syntax checks,
11 focused/shared consumer models,202 registrations and21 builder Python tests
PASS. The reported failure was
reproduced: native Combat inserts an internal return-home package whose public
type is `Unknown`. The observer treated this as foreign work and cancelled the
Combat it had just started. The existing helper now remembers only new package
identities appearing during its own synchronous Combat start. Pre-existing
Unknown, Follow/Escort/Travel and other-target Combat remain protected. The
native return is preserved, pruned after completion and never serialized as
userdata; current-load cleanup remains conservative until it naturally finishes.

Healthy escape accepts a partial navmesh route only when its reachable endpoint
increases distance from the copied threat point by at least80 units. Ground-point
arrival checks the actual surface beneath the actor when navmesh and actor-root
heights differ. Both are small-animal opt-ins in the shared runner. Exhausting
the five escape headings waits2s before a fresh bounded attempt; failed routes
retain their existing retry throttle. The rat keeps its no-attack hold while
waiting. Transition-only diagnostics expose the actual refusal reason.

Disposable OpenMW0.51 runs confirm Diseased Rat and both Foragers approaching
and delivering native bites, and healthy Rat escaping from about180 to790 units.
A further run confirms Blighted Rat approaches and bites when not overloaded.
Its own Black-Heart Blight can reduce native STR25 to0; random meat then causes
zero-capacity overload. The two exact blighted-rat sources receive native
Strength minimum41, leaving at least1 after their maximum40-point own drain.
This preserves disease transmission, loot and authored HP/Fatigue/armor/damage;
native derived Fatigue can still reflect STR/END changes. The floor does not
grant immunity to external Drain/Damage Strength or bypass `Actor.canMove`.
Fresh native floor verification records STR41 minus own drain28 leaves13,
capacity65 against weight4, and five15-damage bites.

Native checks establish basic reactions, not full speed/cadence, interior
routing, all13 identities, foreign quest packages or current-save transitions.
[Captured evidence](../data/animal_balance/20261027_small_animal_reaction_fix.json),
[remaining checks](../KNOWN_ISSUES.md#rats-and-kwama-foragers--native-validation-2026-10-27).

## Rat/Forager startup lineup — 2026-10-27

IMPLEMENTED; cumulative-starter model/syntax and native five-actor placement TESTED.
`creatures.smallAnimals.testBootstrap` uses the existing cumulative starter's
chargen/profile, pause and first-exterior gates. Place five ordinary native
actors on ground, forward1800 and side-2400/-1200/0/1200/2400: healthy Rat,
Diseased Rat, Blighted Rat, Kwama Forager, Blighted Kwama Forager. Placement uses
player yaw only and faces the actors back toward the player; no Combat, stat
override or extra actor script is injected. Existing starter save/load owns the
lineup handles. The old `creatures.testBootstrap` hound is disabled; its existing
exact-handle retirement remains. Automatic mining test ore is disabled separately.

## Rats and Kwama Foragers — 2026-10-27

DECIDED / IMPLEMENTED; numeric TEST / NOT FINAL. Initial focused models/native
builder checks PASS; basic native reactions now TESTED by the repair above.
Historical native-contact description: the later
[short-bite contract](#short-physical-bites--2026-10-28) replaces its contact,
close-approach and recovery rules for the13 reviewed sources.
Full speed comparison and cadence remain UNTESTED. This exact-source pass extends the existing
observer/runner, native contact and single movement/animation owners. It does
not add a registered AI script, world scan or synthetic attack delivery.

| Profile | Response | Fixed normal-run target* | Native attack animation target | Attack / disengage distance | Evidence memory |
|---|---|---:|---:|---:|---:|
| Healthy wild Rat | Flee, including when struck; no retaliation |95% |None |Notice1000 / safe1000 |3s |
| Diseased/plague Rat | Aggressive |100% |1.1s |700 /1800 |4s |
| Blighted Rat | Aggressive, longer pursuit |110% |1.0s |1000 /2400 |6s |
| Kwama Forager | Close territorial attack, short pursuit |90% |1.3s |350 /1000 |2s |
| Blighted Kwama Forager | Earlier attack, longer pursuit |100% |1.1s |500 /1400 |3s |

All rat profiles now share initial noticeDistance1000 (healthy600→1000,
diseased/plague1000 unchanged, blighted1300→1000). Qualified sight/hearing still
comes from the shared observer: noise/quiet, Sneak/Muffle, occlusion and confidence
remain authoritative, so this gate does not guarantee hearing every action at
1000. Healthy rats flee; attackers turn before fresh nearby sight admits Combat.
Attack/disengage ranges in the table remain separate. IMPLEMENTED; config syntax
and2 existing helper/observer models PASS; native updated-distance check UNTESTED.
The healthy rat's existing safe-distance comparison releases at>=1000, so its
sustained escape starts inside that boundary and ends once safe.

*Relative to the fixed neutral unarmored Player ordinary-run benchmark
(`derivedAttributes.speed.neutralSpeed`, native Player min/max walk and
`movement.playerRunSpeedMultiplier`), never the live player's/opponent's speed.
The existing Speed adapter compensates audited native animation Run/Walk ratios
7.600448285574515 for Rat and9.720845724283908 for Forager. Native Speed8/5
references preserve relative Fortify/Damage Speed, existing magic/slow ownership
and current saves; swimming retains its native baseline. Actual displacement
with different skeletons/reference scales still needs a native feel check.

Tempo changes only `attack1/2/3` and available swim equivalents, using actual
native start/stop keys lazily when a clip plays. The existing physical-slow
multiplier composes once. Native AI readiness/cooldown, facing, distance and
fatigue still affect the real bite interval; this is an approximate cadence,
not an exact guaranteed hit period. Native contacts keep disease delivery and
the existing damage/Armor/AP/Impact rules. HP/Fatigue/armor/damage, Poison50%
on Foragers and authored diseases remain unchanged; no new special attack.

`creatures.smallAnimals` owns all tuning and exact identities: four healthy,
four diseased/plague and two blighted rats, two ordinary Foragers and one
blighted Forager. Disease is independent of physical-stat variant:
`rat_diseased` retains ordinary HP but receives the aggressive response.
Rerlas pets/Pack Rat, Telvanni quest rats,10 corpse records, generated sources
and other TD/OAAB creatures are excluded; their commands/scripts remain intact.

The shared observer supplies real sight/hearing confidence and copied points.
Healthy escape uses bounded away routes through `property_watch_run`, without
seeding Combat or reading hidden live target coordinates. Aggressive response
uses native Combat against the confirmed opponent; loss of sight removes this
target's Combat and permits only a bounded frozen-point pursuit. Native package
cleanup preserves other targets and Follow/Escort/routines; Illusion, owner-bound
summons, death/inactivity and foreign control have priority. Hit provocation can
come from Player/NPC/Creature; it supplies a copied contact threat, not a new
continuous perception channel. For an aggressive animal struck by a non-Player,
native AI retains its own detection/retaliation for the finite hit-evidence
episode; absence or Invisibility of the player does not cancel that fight or
create player Combat awareness. Healthy rats still flee. A short exact-target
retaliation receipt also cleans native Combat queued after an immobile healthy
rat's hit callback; it never strips foreign mental-control packages.
Current-save ownership is stored and released
before fresh evidence reacquisition; no previous-version migration.

Main/RU/EN native bases author Fight0 and Flee100/0 for these13 exact
records, preventing native aggression from bypassing the response. The two
blighted-rat Strength floors are the repair exception documented above. The prior
AI-preservation rule is superseded for those two AI fields only; all other record
bytes, model/disease/scripts/packages and unrelated content remain unchanged.
[Native record/root-motion evidence](../data/animal_balance/20261027_small_animals.json),
[pending gameplay checks](../KNOWN_ISSUES.md#rats-and-kwama-foragers--native-validation-2026-10-27).

## Scrib poison now causes a fall — 2026-10-27

IMPLEMENTED; basic native Player cycle TESTED. Scrib's existing2s poison source
now uses the same poison-paralysis knockout lease as weapon coatings, on the
existing shared Combat owner. The engine selects fall/lying/getup; no attack AI,
damage, PR50 threshold or10s repeat-protection change. Native Player receipts
show `knockout` playing with native Paralyze0, then offset0/release and ordinary
animation completion. Other actor-model poses and native Cure/save/overlap are
UNTESTED. [Contract](ALCHEMY.md#poison-paralysis-causes-native-knockout--2026-10-27),
[evidence](../data/animal_balance/20261027_poison_knockout.json).

## Scrib paralysis native follow-up — 2026-10-27

Historical diagnostic of the previous standing implementation; the fall section
above supersedes its backend. The original absence report was not a proven bug.

IMPLEMENTED / scoped native source lifecycle TESTED; reported total failure NOT
REPRODUCED. Fresh disposable OpenMW0.51 Player tests with Poison Resistance0 and
God Mode off validate direct receipt, the actual Combat tail and real native
Scrib AI bites: owned Paralyze1 lasts2s, then10s repeat protection rejects further
bites before a new episode. Both applied effects of the same source are visible.
This establishes delivery/lifetime, not every movement/animation/cure scenario.

The current poison receiver adds native Paralyze only; it does not acquire a
Combat/Sleep knockout lease or play a fall/get-up animation. Absence of a fall
is therefore not evidence that the source failed. No fall mechanic, balance or
save change was made in this follow-up. A scripted movement comparison was
inconclusive because neither its paralysed nor free phase moved the player.

Existing `debug_log` now reports `[Requiem:AnimalPoison]` contacts/results,
source admission/retirement, effective resistance, repeat protection, owned
Paralyze transitions and native-queue error detail. `[Requiem:AnimalContact]`
reports post-defense rejection. No idle/per-frame logging or dependency edits.
The original report remains open for a reproducing trace; do not attribute it
to God Mode, which the user explicitly ruled out. Temporary native probes and
registrations were removed. [Evidence](../data/animal_balance/20261027_scrib_native_validation.json).

## Runtime trait assignment — 2026-10-27

DECIDED / IMPLEMENTED; numeric TEST / NOT FINAL; native gameplay UNTESTED. The
user approves runtime assignment by category, species, variant and individual
exception. These abilities require no Reqtificator pass or native CREA override.
The existing Player/NPC racial-effect owner now also hosts general traits on
Player/NPC/Creature; ordinary NPC racial packages retain their existing rules.

`balance.actorTraits` is the only numerical/catalog authority. Ordered
`categoryPackages` read canonical tags and optional actor-kind conditions;
`familySpecies` and `speciesPackages` resolve the existing exact reviewed animal
source profiles, followed by `variantPackages` and `individualPackages`. More
specific passive values replace earlier ones rather than adding duplicate
innate resistances. Native removals form an explicit union. A category tag by
itself still grants nothing: it must match an explicitly configured package.
No unapproved undead/Daedra/category balance is introduced; the category catalog
is currently empty, while its actual grant/removal paths are covered by models.

`actor_trait_rules` supplies the pure resolver and LOAD definitions.
`actor_traits_content` registers one native Ability per effect/magnitude, plus
five fixed contact spells. `actor_traits` is a component of the existing
`racial_effects` runtime, not a second resistance modifier owner. It reconciles
only on init/load or a canonical tag-change event. Saved `removedNative` and
`ownedSpells` ledgers allow restoration/removal of exactly its own changes.
There are no world scans, frame-by-frame package rebuilding or forced resource
refills. The ordinary attribute-effects owner still resolves MR-to-elements and
caps. RU/EN names share the existing localization catalog.

The common Combat owner consumes the approved animal attack profiles for native
Creature unarmed contacts. Exact natural AP overrides the former unarmed fallback
only where specified; all other actors retain that fallback. Designated native
`attack3`/`swimattack3` groups are heavy/head strikes, not random attack strength.
Horker/Durzog heavy stagger uses TEST1.5. Heavy control retains common size,
force, exhaustion, Guard and shared reaction/recovery immunity. Boar running
permission additionally requires measured forward movement: TEST120units/s for
0.30s, forward cosine0.7, maximum sample gap0.2s and witness lifetime0.8s.
An actor-local animation/movement witness is sent to its current combat target;
a bounded query/reply can prove a late contact without replaying damage or
overriding an already active reaction. No movement/AI action is chosen here.

The successful-hit tail delivers poison/fire only after contact/Guard/Armor/
difficulty and excludes avoided, blocked, lethal/corpse and duplicate contacts.
Native poison owns damage, resistance, Cure Poison and source attribution;
each admitted damaging poison contact adds an independent native dose, including
repeat hits by one animal (2026-11-16; supersedes same-caster refresh). Each dose
expires separately. Fire uses the existing native contact-effect transport,
with ordinary resistance/absorption once and no projectile Ward/Mirror or native
Reflect. General tag-based passive assignment is actor-symmetric; this attack
adapter is intentionally limited to reviewed native animal unarmed profiles.

Poison paralysis extends the existing `alchemy_poison_actor` receiver. One
source episode grants only its own shared knockout lease; all other magical
Paralysis remains untouched. A zero-damage native Poison effect in the same
source lets ordinary Cure Poison retire the inert paralysis marker. Both Scrib
and crafted coating procs compose it through `poison_payload_rules`. Ten-second
target-owned repeat protection starts after an applied episode ends; other
sources seen during the episode/protection are retired rather than queued for
later activation. Current source/cooldown state is saved; no old-save migration.

[Approved values](#approved-animal-resistances-and-abilities--2026-10-27),
[source audit](../data/animal_balance/20261027_traits.json),
[native checks](../KNOWN_ISSUES.md#animal-abilities-and-runtime-trait-packages--native-validation-2026-10-27).

## Approved animal resistances and abilities — 2026-10-27

DECIDED / IMPLEMENTED; numeric TEST / NOT FINAL; gameplay UNTESTED. The user
approves the proposed animal ability table, with one correction: Betty Netches
also use the Bull's poisonous attack, replacing the proposed heavy-push role.
Runtime traits implement this table without modifying native CREA records.
Existing approved level/Health/Fatigue/AR and
physical damage remain the baseline. TD/OAAB animals remain outside this scope.

| Family | Innate resistances / weaknesses | Abilities to implement |
|---|---|---|
| Rat, Guar, Slaughterfish (both sizes), Cliff Racer, Nix-Hound, Young/ordinary Wolf | No innate magical resistance | Retain authored disease carriers; current hound attack/behavior remains |
| Snow Wolf | Frost50% | Ordinary wolf abilities |
| Grizzly Bear | None | AP25%; designated heavy Power attack may knock down |
| Snow Bear | Frost50% | AP25%; designated heavy Power attack may knock down |
| Plague Wolf | Poison50% | Retain disease |
| Plague Bear | Poison50% | Retain disease; AP25%; designated heavy Power attack may knock down |
| Horker | Frost50% | Increased heavy-attack stagger |
| Tusked Bristleback | Frost50%, Poison50% | Designated running attack may knock down |
| Scrib | Poison50% | Poison-based paralysis 4 s |
| Kwama Forager / Worker | Poison50% | No new active attack effect |
| Kwama Warrior | Poison75% | Poison5 Health/s for5s on bite |
| Kwama Queen | Poison75% | No new offensive magic |
| Mudcrab | None | Existing natural AR accounts for the shell |
| Alit | Poison25% | Only the existing infected/blighted venomous variants: Poison3 Health/s for5s; ordinary Alit gains no venom |
| Kagouti | None | Power attacks only AP15%; normal AP0%; designated head strike may knock down |
| Shalk | Fire75%, Poison50%; Frost weakness25% | Fire bite adds10 Fire damage (2026-11-15 revision) |
| Dreugh | Poison50% | AP15% |
| Wild / trained / war Durzog | None | AP10/15/20% respectively; increased Power stagger |
| Bull / Betty Netch | Poison80%, Shock85% | Poison10 Health/s for5s |

Numbers are pre-defense effect strengths. Since2026-11-16, reapplication by the
same animal stacks damaging poison with independent dose durations, matching
poisoned weapons; strengths/durations above remain unchanged. See
[poison contract](ALCHEMY.md#independent-poison-doses--2026-11-16). Scrib paralysis
uses the existing poison-resistance threshold: effective Poison Resistance>=50%
prevents it. After poison paralysis ends, grant10s target-owned repeat protection,
shared across sources. Physical knockdown
permission is attack-specific, with the existing force/size/defense gates and
shared reaction/recovery immunity, never a guaranteed result or probability roll.
Initial implementation uses the explicit heavy groups and TEST multipliers
documented above; actual native animation/contact acceptance remains UNTESTED.

Remove the old MR50 from Plague Wolf/Bear, passive regeneration from ordinary
and Plague Bears, Fire weakness from Snow Wolf/Bear, and the Bristleback's old
immunities. Use the approved resistance values above. Replace the blighted
Warrior's native electric spell with the same species poison. Do not introduce
another physical damage reduction layer above the existing natural AR.

Named exceptions: Good Beast retains its quest-required Restore Health5/s;
living Spirit Bear gains MR25% (also contributes25% to each element through the
shared MR bridge), without regeneration; Dreugh Warlord gains AP25% instead of15%.
Other reviewed named animals use the species ability package, retaining authored
disease-carrier distinctions, scripts, services and quest/AI ownership. Giant
Netch gets the species venom but no regeneration, preserving the Fork quest.

Assignment now follows the runtime architecture above. This does not change the
native physical-stat builder, existing hound behavior, canonical classification
rules or the balance of unreviewed NPC/creature categories.

## Creature elemental defense and Spirit Bear classification — 2026-10-27

DECIDED / IMPLEMENTED; focused owner/consumer/source/save models TESTED; native
gameplay UNTESTED. Creatures share Player/NPC's ordinary Magic Resistance contribution
to Fire/Frost/Shock Resistance before the existing caps. This corrects the
previous early-return omission without assigning humanoid derived attributes
or changing animal stats/abilities. Any native50MR source therefore also grants50
resistance to each element when no other sources oppose it. The later animal
table above removes the former Plague Bear/Wolf MR50 and grants Spirit Bear25;
that is profile tuning, not a change to this shared resistance relationship.
[Shared attribute contract](ATTRIBUTES.md#creature-magic-resistance-also-protects-against-elements--2026-10-27).

Canonical `actor_tag_rules` excludes exact `bm_bear_spr_unique` from the broad
ghost/spirit name inference. Native ordinary Spirit Bear is an animal in RU/EN;
its English name no longer makes it undead. Actual native undead type and
explicit/public runtime tags retain precedence; genuine ghosts/spirits and
other broad heuristics are unchanged. Detection was already living and remains
so. No native record/name/script, quest, resistance or supernatural-weapon
resolver change is needed. Current load rebuilds base tags normally; no save
migration or saved-runtime-tag removal. Other known classification issues
(rat substring, Grahl/boar aliases) are outside this repair.
[Native checks](../KNOWN_ISSUES.md#creature-magic-resistance-and-spirit-bear-tags--2026-10-27).
[Scoped evidence](../data/animal_balance/20261027_defense_fixes.json).

## Special and quest animal stats — 2026-10-27

DECIDED / IMPLEMENTED; numeric TEST / NOT FINAL; scoped Lua models/native record
and source-preservation checks TESTED; native gameplay/quest completion UNTESTED.
The user approves the following28 previously excluded living source records.
They use the existing `creatures.animalBalance` resolver, native builder and
common Armor/AP owner. Six rows reuse ordinary species profiles; seventeen
additional profiles cover the remaining rows. Total coverage:115 exact records/
47 profiles, including the unchanged87 ordinary sources/28 blighted variants.
Only10 authored corpse templates remain excluded from this reviewed cohort.

| Animal/profile | Records | Level | Health | Fatigue | Natural AR | Fixed physical attack |
|---|---:|---:|---:|---:|---:|---:|
| The Good Beast |1 |15 |900 |450 |20 |120 |
| Spirit Bear |1 |25 |1200 |600 |40 |150 |
| Grizzly Bear from the Claw/Fang totem |1 |12 |650 |400 |20 |110 |
| Caenlorn Wolf |3 |20 |800 |500 |0 |95 |
| Hroldar's Wolf |1 |5 |175 |250 |0 |65 |
| The Swimmer |1 |10 |900 |350 |0 |75 |
| Corky |1 |4 |200 |250 |10 |40 |
| Rollie the Guar / Tarvyn's Guar |2 |6 |300 |350 |10 |50 |
| The White Guar |1 |10 |400 |400 |10 |60 |
| Breeding Bull Netch |1 |25 |1500 |800 |40 |90 |
| Breeding Betty Netch |1 |30 |2000 |1000 |40 |110 |
| Giant Bull Netch |1 |35 |2500 |1200 |60 |140 |
| Rerlas' Rat / Pack Rat |2 |3 |75 |150 |0 |15 |
| Rerlas' Scrib |1 |3 |80 |150 |10 |15 |
| Telvanni Sewer Rat |2 |2 |35 |75 |0 |10 |
| Vaba-Amus |1 |1 |30 |75 |10 |10 |
| Dreugh Warlord |1 |25 |1000 |600 |120 |120 |
| Old Blue Fin |1 |8 |250 |200 |0 |45 |
| Mudcrab merchant |1 |2 |100 |100 |80 |30 |
| Kagouti pack leader (`kagouti_hrk`) |1 |16 |600 |450 |20 |105 |
| Mating Kagouti |1 |12 |450 |350 |20 |90 |
| Weakened diseased Shalk (`shalk_diseased_hram`) |1 |5 |48 |150 |30 |15 |
| Weakened wild Durzog (`durzog_wild_weaker`) |1 |5 |180 |200 |10 |50 |

Values are per actor; Caenlorn's three records share one profile, not three
ranks. Damage is the same fixed physical base in all three native slots before
defenses/difficulty and retained native magic. No blight multiplier is applied
merely because a source is diseased/unique. Hound controlled attacks, ordinary
animal stats, Daedra and global cadence stay unchanged. Preserve all non-table
stats, souls, movement/scale, scripts/abilities/loot/merchant services and AI.
No new runtime module, world scan, registry or actor resource writer.

Quest invariants checked in native records/scripts:

- Good Beast is a rescued companion: `beastbearScript` requires Health>800;
  keep900 maximum and `BM_bearregen_unique` Restore Health5/s.
- Swimmer escorts the player; Caenlorn wolves perform Rigmor's execution;
  Hroldar's wolf performs its colony attack. Retain script/AI ownership.
- Guars retain Strength255 and follow/escort/quest hooks. Rerlas' animals remain
  pets; Telvanni rats remain the pest-clearing quest, with original services.
- Giant Bull Netch retains its original shrine/reward links. The later
  [Fork-only quest contract](QUEST_DUELS.md#giant-netch-damage-only-from-the-fork--2026-11-01)
  supersedes its native equipped-at-death checks: all damage must be from the
  player's Fork, including rejection of magic/poison/companions. No stat/AI
  change in that quest pass. Dreugh Warlord retains Koal Cave shrine/reward
  links. Vaba-Amus has no placement found in the
  inspected master: updating its record does not create an encounter.

This supersedes the28-special exclusion below. RU names are retained and EN
uses explicit source-name metadata. Full restart and new actors/fresh test game
are the native-stat baseline; current save/load continues without migrations
or Health refills. Native quest completion and combat acceptance remain UNTESTED
even when parsed scripts and mocked combat models pass.
[Native checklist](../KNOWN_ISSUES.md#special-animal-stats--native-validation-2026-10-27).
[Frozen preservation and exact-profile audit](../data/animal_balance/20261027_special.json),
[28-record CSV](../data/animal_balance/20261027_special_profiles.csv).

## Approved animal stat baseline — 2026-10-26

DECIDED / IMPLEMENTED; numeric TEST / NOT FINAL; focused Lua models and native
record checks TESTED; OpenMW gameplay UNTESTED. The initial approved table applies to
87 exact Morrowind/Tribunal/Bloodmoon records across30 families, including
ordinary disease variants,28 blighted records and native wolf/bear summon
templates. TD/OAAB animals are outside this pass. This extends the existing
creature balance owner; it does not introduce another actor-stat controller.

| Animal/profile | Level | Health | Fatigue | Natural AR | Fixed physical attack |
|---|---:|---:|---:|---:|---:|
| Rat |1 |25 |50 |0 |10 |
| Scrib |1 |30 |75 |10 |10 |
| Kwama Forager |1 |40 |80 |10 |15 |
| Kwama Worker |3 |120 |150 |40 |30 |
| Kwama Warrior |10 |300 |250 |80 |65 |
| Kwama Queen |12 |600 |400 |80 |0 (nonattacking, 2026-11-16) |
| Mudcrab |2 |100 |100 |80 |30 |
| Small Slaughterfish |1 |40 |30 |0 |15 |
| Slaughterfish |2 |80 |50 |0 |25 |
| Cliff Racer |4 |100 |150 |0 |40 |
| Nix-Hound |2 |125 |200 |0 |55 |
| Alit |6 |200 |250 |0 |65 |
| Guar |6 |250 |300 |10 |0 (peaceful pass, 2026-11-16) |
| Kagouti |12 |450 |350 |20 |90 |
| Shalk |10 |120 |250 |30 |25 |
| Dreugh |15 |400 |350 |100 |80 |
| Wild Durzog |10 |350 |300 |10 |80 |
| Trained War Durzog |15 |500 |350 |10 |95 |
| War Durzog |20 |650 |400 |20 |110 |
| Young Wolf |1 |80 |150 |0 |35 |
| Wolf |2 |125 |200 |0 |55 |
| Snow Wolf |6 |150 |230 |0 |65 |
| Plague Wolf |6 |175 |200 |0 |80 |
| Grizzly Bear |12 |650 |400 |20 |110 |
| Plague Bear |15 |700 |400 |20 |120 |
| Snow Bear |20 |800 |500 |20 |130 |
| Horker |6 |700 |250 |0 |65 |
| Tusked Bristleback |10 |300 |250 |20 |75 |
| Bull Netch |25 |1500 |800 |40 |90 |
| Betty Netch |30 |2000 |1000 |40 |110 |

Ordinary diseases retain the family's physical stats and native disease.
Blight adds4 levels, multiplies Health by1.4 and physical damage by1.45,
rounding each product with floor(value+0.5); Fatigue/AR stay unchanged. The
ordinary/blighted hound therefore retains125/175HP,200Fatigue and55/80 native
damage. All three native attack slots use the same fixed min=max base. The
existing ordinary-hound controller still selects55 normal/85 power/75 running;
other animals retain their native animation/attack selection and behavior.
The table is physical base damage before defenses, difficulty and preserved
native magic such as Shalk fire or Scrib paralysis, not a promise of final
Health loss on every contact.

`creatures.animalBalance` in central balance_config is the numeric/source
authority. `creature_balance_rules.animalProfile` resolves base/blighted stats
for the existing native builder; hound behavior adapters keep only their
existing speed/scale/tempo/response settings in `creatures.byRecordId`.
`build_creature_balance.py` transports level/Health/Fatigue and damage into the
three owned addons. Natural AR stays in Lua and joins the existing common
Combat Armor/AP total, with native Shield counted once and existing80% DR/AP
caps. There is no animal-only damage multiplier, native Shield ability or
Reflect. Ordinary armor0/10/20/40/80/100 gives0/5/10/20/40/50% armor reduction
before penetration and any existing separate defenses.

Initially28 special living records and10 corpse templates were excluded. The
2026-10-27 table above now covers all28 living records; only10 corpses remain
excluded. Snow Wolf and Snow Bear were already deliberate table exceptions
despite their native unique IDs.
Ordinary mine queens, their diseased/cured identities, farm netches and pack
guars do follow the approved species table; source scripts, disease and quest
links remain intact. No tag/name inference or blanket animal native-type patch.
No new summon family, perk scaling, soul values, AI, aggression, locomotion or
non-hound attack cadence change. Native wolf/bear summon templates merely share
their species bases; the existing Requiem summon state owner is unchanged.

The builder preserves source visuals/scripts/abilities/loot/other attributes
for new exact overrides. Subsequent builds compose the selected fields into
existing owned records, preserving unrelated owned data; the established hound
source-copy route remains. Reqtificator's inventory-record compatibility does
not automatically merge all creature-record replacers. Changing a runtime
enabled flag does not revert baked native stats. Use a full restart and new
actors/fresh test game for native validation; existing current-save behavior
continues without migrations or forced Health refills.

Reference: [official Skyrim Requiem6.0.2](https://github.com/ProbablyManuel/requiem/blob/v6.0.2/Requiem.esp),
Git blob68465c90b348125d59b38e9c939f2154442efe36. Wolf125HP/200Fatigue is the
original reference; our physical damage and AR are separately approved Morrowind
numbers. Skyrim natural AR and weapon-type traits were not copied numerically.
[Frozen native preservation/profile audit](../data/animal_balance/20261026.json),
[per-record CSV](../data/animal_balance/20261026_profiles.csv),
[native checklist](../KNOWN_ISSUES.md#animal-stat-baseline--native-validation-2026-10-26).

## Ward/Mirror mechanical parity; AI deferred — 2026-10-24

DECIDED / IMPLEMENTED; native gameplay UNTESTED. Player, NPC and native biped
creatures share active Ward/Mirror mechanics, including per-defender WP,
projectile interception/return, break/recharge/refund/physical DR and equipped
blocking sources. Public explicit activation is available to a future decision
layer; this task does not add spell selection, timing, targets or tactical AI.
Humanoid creature Guard can be raised/lowered through the existing mechanical
API without enrolling creatures in the NPC threat/reaction decision loop.
Spell channels mechanically exclude simultaneous physical Guard; ring/shield
blocking powers retain it. Paid artifact Ward channels keep the existing exact
charge transaction owner; no free resource path. Flat ActorPerks/current saves
also support bipeds without assigning a new loadout of perks.
[Ward contract](WARDS.md#actor-owned-wards-and-mirror--2026-10-24).

## 2026-10-17 — Applied Daedra balance

DECIDED / IMPLEMENTED / balance TEST / native gameplay UNTESTED. The approved
12-family/34-version table below now drives51 exact ordinary native/OAAB/TD
CREA profiles and every Requiem summon tier. Native addons author actual level
and HP for ordinary records and summon templates; the existing summon owner
writes actual native actor level/absolute Health for its generated versions
through the existing creature-local self owner at initial binding. The original
GLOBAL setter attempt failed in native gameplay; see the
[context repair](CONJURATION.md#summon-stat-initialization-context--2026-10-17).
Stronger source records do not multiply the agreed HP again. Other attributes,
Magicka/Fatigue, attacks, spells and existing tier skill/damage bonuses retain
their current rules. This pass also implements the ordinary Armor/AP values
below and removes native normal-weapon resistance from ALL canonically tagged
Daedra, including unique actors outside the51 generic stat profiles.

Numerical source: `creatures.daedraBalance`; existing seven weapon loadouts and
cursed loot remain in `creatures.humanoidEquipment`, now covering21 exact armed
ordinary templates. Actual native CanUseWeapons audit corrects the earlier
TD SeducDark_01 exclusion: it supports weapons and now receives the Base set.
Current source names/rank labels remain; TD Caitiff/Kynreeve/Lord variants use
the explicit Base profile rather than inventing further balance tiers.

Named/quest creatures retain their individual HP/levels. Extra families and
stronger special types without agreed numbers are excluded: Iron Atronach,
Atronach Lords, Rock Biter Clannfear and Daedroth Monarch. Ordinary Ogrim Titan
uses the accepted Potent30/1620 profile. A new Master Dremora Lord summon and
placement of stronger world ranks remain unimplemented. Mage specialization,
individual perk sets, natural-attack damage, resistances/absorption and resource
balance beyond the preserved current rules remain OPEN.

Generated family/tier metadata belongs to the existing Conjuration save owner,
published before actor creation and restored without stat writes/Health refill.
No per-actor armor registry, periodic world scan, new registration, dependency
edit or old-save migration. Native tests still must confirm queued stat writes,
actual physical damage/AP, shields and first-contact immunity suppression.

## 2026-10-17 — Humanoid Daedra warrior equipment

DECIDED / IMPLEMENTED / native gameplay UNTESTED. Seven Base/Potent/Superior
warrior loadouts now use Daedric weapons and, for Golden Saints/Dark Seducers,
Base ordinary shields and Superior tower shields. [Exact rank table, curse,
loot and trade rules](ITEMS.md#2026-10-17--cursed-weapons-of-ordinary-humanoid-daedra).
The existing Conjuration owner applies equipment once on ordinary activation
and by spell/tier on summon creation. No periodic world scan or new encounters.
Current-save state prevents replenishing looted gear on reactivation/load.
Mages and individual creature perk sets remain deferred. The later balance pass
above implements the table below and counts equipped Daedric shield AR through
the common Armor/AP calculation.

## 2026-10-17 — Provisional Daedra levels, Health and summon ranks

DECIDED starting balance / TEST / NOT FINAL / IMPLEMENTED / gameplay UNTESTED.
The following accepted table now controls ordinary native profiles and generated
summons; this supersedes its earlier documentation-only status. The twelve families contain34 versions:
ten Base/Potent/Superior families and two Base/Superior families.

| Family | Summon rank | Base level / HP | Potent level / HP | Superior level / HP |
|---|---|---:|---:|---:|
| Scamp | Novice | 10 / 200 | 15 / 270 | 20 / 320 |
| Flame Atronach | Apprentice | 15 / 300 | 20 / 405 | 25 / 480 |
| Clannfear | Apprentice | 15 / 350 | 20 / 472.5 | 25 / 560 |
| Dremora | Adept | 30 / 750 | 40 / 1012.5 | 50 / 1200 |
| Frost Atronach | Adept | 30 / 1000 | 35 / 1350 | 40 / 1600 |
| Hunger | Expert | 20 / 450 | 25 / 607.5 | 30 / 720 |
| Winged Twilight | Expert | 25 / 650 | 30 / 877.5 | 35 / 1040 |
| Daedroth | Expert | 25 / 700 | 30 / 945 | 35 / 1120 |
| Ogrim | Expert | 25 / 1200 | 30 / 1620 | 35 / 1920 |
| Storm Atronach | Expert | 35 / 800 | 40 / 1080 | 45 / 1280 |
| Golden Saint | Master | 40 / 1000 | — | 50 / 1600 |
| Dark Seducer | Master | 40 / 1000 | — | 50 / 1600 |

Potent Health is Base HP×1.35; Superior Health is Base HP×1.60. Each multiplier
uses the Base directly; Superior does not multiply the Potent result. The
listed levels are explicit native actor/record overrides; generated summons no
longer inherit the source's level/HP. OpenMW0.51's public CreatureRecord draft
does not expose these fields, so generated summons set Actor.stats.level.current
and dynamic Health through local self APIs during initial binding after placement.
GLOBAL setters are forbidden by the engine. Golden
Saint and Dark Seducer have no separate Potent version; Dark Seducer has parity with Golden
Saint at both available tiers.

Keep the named progression: Dremora Kynval→Markynaz→Valkynaz; Golden Saint
Pelaurig→Aurmazl; Dark Seducer Grakedrig→Autkendo. Potent Ogrim is the Ogrim
Titan. A separate Dremora Lord remains planned with `implemented=false` and has
no approved level/Health values here. The existing summon/variant owner remains
the integration point; no parallel stats system or legacy-system import is
authorized by this table.

NPC level context comes from the recovered earlier project's
`Requiem_PROPERTY_DEBUG_TEST/docs/npc/generated/sheets.csv`, outside this
checkout:2,667 base-Morrowind NPC rows, median level9. Representative levels
were checked against current native records: standard Imperial guards20, Caius
Cosades25, Gothren26, Aryon31, Baladas Demnevanni35, Therana44 and Divayth Fyr65.
At the time of this Daedra audit the sheet supplied level context only.
The later [NPC import](#base-morrowind-npc-stat-sheets--2026-11-08) implements its calculated values.

### Original Skyrim Requiem armor reference

Source AUDITED, Requiem6.0.3 commit `d83d5cb1264e021287fec0931016c3b540acf507`;
no gameplay implementation or balance approval follows from this comparison.
The source plugin sets armor scaling to0.1% per AR, the armor-layer cap to80%
and the vanilla hidden per-equipped-item armor factor to0. Our ordinary armor
scaling is0.5% per AR, with the same80% armor-layer cap. Without penetration:

| Atronach | Original natural AR | Original armor-only reduction | Equivalent Requiem/OpenMW AR |
|---|---:|---:|---:|
| Flame |480 |48% |96 |
| Frost |600 |60% |120 |
| Storm |720 |72% |144 |

The inspected ordinary/Potent/Thrall Atronachs share these race armor traits;
their stronger versions do not acquire a separate natural-AR increase here.
These are equivalents of the ordinary armor layer only, not approved targets
or full creature defenses. Original race perks additionally multiply incoming
physical damage: Flame all types×0.33; Frost dagger/Pierce×0.75 and sword/axe
Slash or Ranged×0.5; Storm Pierce/Slash/Ranged×0.5. Blunt has no additional
Frost/Storm multiplier. Types follow weapon keywords, not the selected attack
animation. Daedric melee weapons or Daedric arrows add×1.5 damage; they do not
remove the ordinary armor or these multipliers. Silver is absent from those
specific Atronach conditions. Example with no penetration/block:100 physical
damage against Frost becomes40 after600AR,20 with an ordinary sword,30 with
a Daedric sword. Additional multipliers can produce total reduction above80%.
Original Dremora use equipment/perks rather than one fixed racial AR.

Primary records: [armor scaling](https://github.com/ProbablyManuel/requiem/blob/d83d5cb1264e021287fec0931016c3b540acf507/components/plugins/Requiem.esp/GameSettings/fArmorScalingFactor%20-%20021A72_Skyrim.esm.yaml),
[Flame](https://github.com/ProbablyManuel/requiem/blob/d83d5cb1264e021287fec0931016c3b540acf507/components/plugins/Requiem.esp/Perks/RFTI_Trait_AtronachFire%20-%20AD3A49_Requiem.esp.yaml),
[Frost](https://github.com/ProbablyManuel/requiem/blob/d83d5cb1264e021287fec0931016c3b540acf507/components/plugins/Requiem.esp/Perks/RFTI_Trait_AtronachFrost%20-%20AD3A48_Requiem.esp.yaml),
[Storm](https://github.com/ProbablyManuel/requiem/blob/d83d5cb1264e021287fec0931016c3b540acf507/components/plugins/Requiem.esp/Perks/RFTI_Trait_AtronachStorm%20-%20AD3A47_Requiem.esp.yaml).

The earlier audit found native CREA armor counts Shield magic only, without
worn armor/Unarmored. The current implementation adds authored natural AR and
explicit equipped shield AR through common Combat. Native ResistNormalWeapons
was a separate pre-hit defense; the later user decision removes it from all
Daedra through the existing local defense-correction owner.

### Accepted starting natural armor

DECIDED starting balance / TEST / NOT FINAL / IMPLEMENTED / gameplay UNTESTED.
The user accepts these six non-humanoid Daedra values. Natural AR is
the same for Base, Potent and Superior; the Health multipliers above do not
increase it. The displayed reduction is the ordinary armor layer at0.5% per AR,
before Armor Penetration and other defenses.

| Family | Natural AR, all three tiers | Armor-only damage reduction, no AP |
|---|---:|---:|
| Scamp | 20 | 10% |
| Hunger | 30 | 15% |
| Winged Twilight | 40 | 20% |
| Clannfear | 50 | 25% |
| Daedroth | 80 | 40% |
| Ogrim | 100 | 50% |

Natural AR joins native Shield magic exactly once in common Armor/Armor
Penetration: cap ordinary reduction at80% first, then apply penetration. No
additional weapon-type physical multipliers from the original reference.

### Accepted Atronach and humanoid armor

DECIDED / IMPLEMENTED / TEST / native UNTESTED. User accepts the proposed
Atronach/Dremora values and asks for more Golden Saint/Dark Seducer armor because
of their shields. Their resulting targets are100 Base and130 Superior while
holding the assigned shield:

| Family | Base AR | Potent AR | Superior AR |
|---|---:|---:|---:|
| Flame Atronach |96 |96 |96 |
| Frost Atronach |120 |120 |120 |
| Storm Atronach |144 |144 |144 |
| Dremora |60 |80 |100 |
| Golden Saint |80+20 shield =100 |— |100+30 tower shield =130 |
| Dark Seducer |80+20 shield =100 |— |100+30 tower shield =130 |

Shield contributions20/30 use actual equipped ordinary or cursed Daedric
shield/tower shield identities, including registered transformations. Removing
that shield removes its AR contribution; carrying one is insufficient. These
are authored contributions inside the ordinary AR total, not a second damage
reduction layer. Native Shield magic remains additive and subject to the same
cap/AP. No general creature worn-armor model is introduced.

The existing attribute_effects owner cancels positive ResistNormalWeapons for
all canonical Daedra on its normal defense update, tracking only its own saved
offset. Source expiry/new sources/tag removal/current-load must not accumulate
corrections. Non-Daedra keep their resistance. This does not alter spell/ability
records, other resistance types, Ward/Mirror or the no-native-Reflect rule.
First-contact timing and native damage still require a game test.

[Summon lifecycle](CONJURATION.md), [native checks](../KNOWN_ISSUES.md#daedra-level-health-armor-and-normal-weapons--2026-10-17).

Native performance checkpoint, 2026-10-16: idle freezes reproduce outside hound
combat. Shared static inputs and lightweight item/book listeners are IMPLEMENTED;
scoped models and native idle comparisons TESTED. Interior peaks fall from 103 ms
to 43 ms with code changes and 28 ms with local GC 1000 tuning. Exterior production
GC 100→1000 reduces >50 ms frame time by 81%, while mean Lua cost rises 17% and p99
worsens. This is a smoothing tradeoff, not an overall FPS guarantee. Residual
spikes remain a KNOWN ISSUE. Final stationary checks in the Pelagiad trader and
Balmora Mages Guild (seven NPCs) have no frame >50 ms over 105 s each. Active
combat/other interiors and evasion's actual
cue/movement/success remain native UNTESTED. No AI cadence, balance or dependency
changes. The local supported engine GC setting is documented with its rollback
in KNOWN_ISSUES; it is not a packaged default.
[Measurements, limits and next work](../KNOWN_ISSUES.md#periodic-gameplay-freeze--2026-10-15).

## 2026-10-15 — Reactive side evasion from visible melee windup

DECIDED / IMPLEMENTED /9 focused Lua model suites and6 syntax targets TESTED /
native appearance, cue sampling and dodge success UNTESTED. At user request,
both configured Nix-Hounds can deliberately make a short side entry in response
to a seen melee weapon windup. This supersedes the proposal-only status below.
The action extends the existing observer-owned tactic and shared navigation
lease; ordinary controlled bites and blighted native disease keep their owners.

Only a confirmed visual sample reads the opponent's readied right-hand melee
weapon and public animation pose (`getActiveGroup` RightArm, current time,
`chop/slash/thrust start` through `max attack`). No input broadcast, hidden
transform/weapon polling, unarmed/ranged/spell cue or reaction merely to holding
a weapon. Each observed windup gets one decision, including rejected rolls;
holding the button or reacquiring the same pose does not retry it. Eligibility
requires an attack aimed within70 degrees toward the hound, vertical difference
at most120 and distance at most `min(320,fCombatDistance*weapon.reach+80)`.

Central TEST / NOT FINAL `creatures.predatorTactics.evasion`: chance55%, reaction
delay0.12s, cooldown3s, Fatigue12; fresh sight at most0.30s old. Revalidate the
same windup, facing, reach and Fatigue during the delay. A committed hound bite,
its recovery, native bite or hit/knockdown/cast reaction takes priority; only an
uncommitted acquisition may yield. Accepted pending reactions consume cooldown;
Fatigue is charged once when the movement attempt starts.

Alternate the chosen side by actor/cue identity. From the latest confirmed point,
select a50-degree angular destination at radius `max(currentDistance,150)+25`.
Freeze this goal and target-facing point on launch. Run for at most0.90s using
the existing navmesh/footprint checks. The optional turn-rate argument to the
shared runner is600 degrees/s for this action; default consumers remain300 or
their existing own setting. Keep side input/jump zero and the current20-degree
forward-motion cone. The original asset has forward walk/run and no dedicated
backward/jump clip, so this is grounded locomotion, not a new leap animation.
Then face the copied opponent position (20-degree tolerance, minimum0.12s,
maximum0.55s) and resume the existing approach/bite on the same lease. No extra
invulnerability, automatic hit negation, teleport or damage formula.

FOV-only loss caused by turning may finish this frozen leg/face under the existing
2s memory bound; no fresh pose read, goal tracking or active pack intent while
hidden. Pending reactions cannot borrow that permission. Genuine sight loss,
Calm/Fear/other ownership, death, immobility, swimming, Combat-target change or
route failure cancels through the existing lifecycle. Visible evasion retains
the pack heartbeat. A blocked chosen side can cancel the attempt; there is no
guaranteed successful dodge or alternate-side retry for the same windup.

Current saves preserve cooldown remaining and consumed visual-cue identity via
the parent's existing save owner. In-flight delay/route/facing is discarded and
owned AI restored on load; no replayed cost, route or bite, no old-save migration.
Diagnostics: `EVADE_PENDING/START/END/CANCEL/SKIP`, bounded `EVADE_CUE_ERROR`.
Models cover actual shared navigation and displacement, counterattack without
an AI gap, attack/recovery priority, cooldown/chance single consumption,0.20s
observer cadence, hidden getter traps, frozen FOV memory, failures, current load
and both hound profiles. Eight existing attack/tactic/Property Watch/creature/
slow/vision/Calm/Fear consumer suites pass. Native records still pass generator
verification; no addon, registration, dependency or asset change.
[Game checks](../KNOWN_ISSUES.md#controlled-nix-hound-attacks--2026-10-15).

2026-12-04 IMPLEMENTED. The hound checks its own interrupting animations when
it makes a decision about a newly observed windup and on every update of an
active dodge. TESTED in the Lua model with three hounds observing every 0.20 s
at 60 updates per second. During one second of idle stance and one second of
an already rejected windup, evasion called `animation.isPlaying` zero times
in each interval, down from 1800 each. The first decision still made 30 calls
across the three hounds. A new hit reaction interrupted a pending dodge on
the next update. See [outdoor frame times](../audits/OUTDOOR_COMBAT_PERFORMANCE.md).

## 2026-10-15 — Native running contact verified; backsteps remain a proposal

Native log checkpoint01:57–01:58: ordinary fixture Speed55/nativeWalk167.2;
10 normal/5 power/1 running starts,7 contacts all resolved (5 normal/1 power/
1 running),9 misses, no Requiem Lua error or path fallback. At01:58:08 the
running contact logs final Armor Applied75 at AR0, establishing one successful
native running bite. Smooth animation, general hit rate, pack/save/protection
cases are not thereby TESTED. Six pre-play aborts occur with only3 lease releases
(range/close approach), rather than the earlier33; this supports the ownership
continuity correction without proving every visual movement issue resolved.

At this earlier checkpoint, weapon-aware evasion/backsteps were a proposal /
NOT IMPLEMENTED; the reactive side action above subsequently supersedes it.
There was no
dedicated backstep action or reaction to the player's melee windup in this
controller. Existing side routing and running bites alone should not be described as
implemented evasive hops. This checkpoint changes documentation only.

## 2026-10-15 — Slower hounds and continuous pursuit after canceled windup

DECIDED / IMPLEMENTED /8 Lua model suites,4 syntax targets,6 Python generator
fixtures and exact native record comparison TESTED / changed native behavior
UNTESTED. At user request, both ordinary/blighted central Speed values60→55;
regenerate the three owned main/RU/EN addons. Only NPDT Speed changes in their
two approved CREA records; all remaining native bytes are preserved. Physical
attack playback, damage, run gates, profile size and startup Health stay as before.
The side-entry model now also runs at167.25units/s to check that the lower movement
baseline can still qualify for the140units/s running threshold.

The01:47–01:48 run contains8 normal/3 power/3 running starts and3 normal contacts,
all resolved, with no Requiem Lua error or route fallback. All three running bites
miss at observed209.6/224.8/223.6 versus reach200. The user reports improved motion
with occasional sideways appearance. The log does not record mesh/bone orientation
or prove the cause of that appearance. It does show24 pre-play range cancellations
and5 lost running approaches, each previously releasing/reacquiring the shared
control lease;33 RUN_CONTROL_RELEASE entries total.

On a valid observed Combat target, a canceled pre-play range/running plan now
hands the existing lease back to parent pursuit without enabling native AI.
Handling an acquired attack also enters the existing approach phase from the
initial native phase, so the parent can continue forward immediately after an
abort. Sight loss, real control/reaction/lifecycle loss and route failure retain
their existing release authority. No canceled animation/cost is replayed. Models
cover repeated retreat/abort, a newly unreachable running plan and current-load
release; both pre-fix executor/parent versions fail the new regressions. This
removes proven ownership churn, not a claim that all visible sideways motion is
fixed. Current-save schema is unchanged; no old-save migration.
[Pending game checks](../KNOWN_ISSUES.md#controlled-nix-hound-attacks--2026-10-15).

## 2026-10-15 — Forward turns and chase/side running bites

DECIDED / IMPLEMENTED /8 scoped Lua models,5 syntax targets, five rejected
regressions and native generator check TESTED / changed native appearance and
contact frequency UNTESTED. The user still observes occasional sideways-looking
movement and requests more running bites during pursuit and side entry.

Both configured hounds now begin forward movement only within20 degrees of
the next route direction (80 before); sharper turns use zero movement/side input.
A native full-body bite queued during acquisition finishes while holding the
same lease, instead of sliding along the flank route. No mesh, actor Speed or
movement-system/dependency patch. Failed routes still return to native AI, whose
own movement is outside this forward-only route guarantee.

The ordinary executor accepts running-only permission during an active flank.
At most600 units from copied sight and within45 degrees of its latched side/rear
sector, the existing tactic transitions into an owned inward approach. The frontal
pack role also uses this approach when eligible. It runs toward a radial140-unit
stand-off from predicted sight, avoiding a sideways detour from subtracting the
stop distance along a mismatched actor heading. Arc→approach→bite retains one
lease; it does not wait for a complete circle or a native attack window. A live
attack clears the parent navigation goal and cannot borrow frozen-leg permission.

Central TEST / NOT FINAL `creatures.predatorTactics.attacks` changes:

- Running cooldown5→2.5s; measured run0.35s/90 units/160units/s→0.20s/45/140.
- Running candidate start envelope120..260, replacing the old190..300 band.
  Earned momentum takes priority over a stationary bite even inside normal190.
- Planning horizon0.45s compares copied target motion against measured self
  velocity; predicted contact must remain within the existing reach200. Target
  escape is not shortened by the aim clamp. Only the aim/nav lead is capped100.
  This is planning, not a guarantee of contact or a replacement hit timer.
- The existing0.10s acquire settle keeps forward movement during a running
  approach; arrival at the stand-off may stop it. Earned momentum authorizes
  this short acquisition only (maximum0.35s). A queued foreign bite wins, and
  newly lost range/height cancels before playback/Fatigue. Normal/power also
  revalidate their190-unit start distance after settle.

After playback begins the running aim/stand-off are frozen; physical rays still
consume one Hit attempt and a sidestep can miss. Normal55/power85/running75,
Fatigue costs, power rules, guard/armor/avoidance, startup HP and blighted native
infection remain. Save/load retains the existing counters/cooldowns/receipts and
cancels unfinished actions; no new migration or serialized trajectory.

Models drive actual forward displacement and navigation into a side-entry75
contact, verify no acquisition brake/native AI gap, sharp-turn stop, close running
priority, stationary exclusion, escape forecast, frozen dodge and queued-bite
hold. Restoring wide turns, stop-before-run, native-only attack permission,
unconditional reach or old close-range exclusion fails the regressions. Shared
Property Watch, observer/pack, tempo/slow and Calm/Fear consumers pass.
[Pending game checks](../KNOWN_ISSUES.md#controlled-nix-hound-attacks--2026-10-15).

## 2026-10-15 — Hound contact repair and stable close flanks

Historical contact repair and native checkpoint; current steering/charge tuning
is specified above.

IMPLEMENTED /12 scoped Lua model suites,7 syntax targets, four rejected faulty
regressions and native generator check TESTED / partial native verification below.
Post-fix01:28–01:30 run:27 normal/12 power/2 running starts;24 owned contacts
(18 normal/6 power) all resolve through victim Combat with no Requiem Lua error.
Armor logs confirm final applied55/85 at AR0. Running starts are verified, but
both miss (observed range349.5/386.3 versus reach200); running75 damage remains
UNTESTED.17 misses comprise13 with observed range>200, one rock collider and
three with observed range193–200/no collider (exact angular/height cause unknown).
Three route fallbacks and one lost-sight release remain; the log does not establish
smooth visual flanking, pack behavior, current-save lifecycle or all defenses.

Initial failure and repair:
The user's01:15–01:16 OpenMW run confirms13 normal/6 power starts and15 ray
contacts, but every victim contact failed at the Cell API before Combat; four
other contact attempts missed and no running attack started. This establishes
animation selection, not working damage. `Cell:isInSameSpace` takes a GameObject,
not its Cell; the receiver now passes the attacker object. Its strict model
rejects the old call and covers another interior versus adjacent exterior space.

Close recovery below the existing150-unit flank minimum retains owned attack
pressure instead of immediately yielding to an ineligible flank/native cycle.
At150..300 units a flank keeps its current radius rather than retreating to300;
distant arcs retain their existing300-unit closing step. Central TEST tuning
adds `flankCooldownSeconds=2` after a finished/aborted flank, and increases
`turnMemorySeconds`0.8→2. During FOV-only loss the already selected frozen leg
may finish, then the same lease faces the last seen point to regain actual sight.
No hidden coordinates, new leg, prediction, attack or visible pack intent is
allowed until sight returns. This memory uses its own deadline, not visible
intent TTL. Real occlusion/darkness/Invisibility/control still release it.
Current saves retain the remaining flank cooldown; unfinished routes still
cancel and restore AI on load. No old-save migration.

The log also shows repeated short flanks paired with lost visual evidence and
range handoffs; it lacked precise lost-sight/geometry diagnostics, so it cannot
prove every individual release/miss cause. Regression models reproduce close
AI toggling, outward radius expansion and release on frozen-leg arrival. Release
reasons, miss observed range/first collider and victim `ATTACK_RESOLVED` with
variant/raw damage now supplement the existing debug log. Resolved means the
shared Combat owner ran; defenses can still reduce/avoid Health loss.55/85/75
damage, native fallback, run eligibility, actor Speed/size and startup HP remain.
[Pending game checks](../KNOWN_ISSUES.md#controlled-nix-hound-attacks--2026-10-15).

## 2026-10-15 — Controlled ordinary Nix-Hound attacks

DECIDED / IMPLEMENTED prototype /13 scoped Lua model suites and8 syntax targets
TESTED / post-fix native normal/power dispatch and55/85 applied damage verified
above; successful running contact and complete gameplay behavior remain UNTESTED.
At user request,
the existing predator tactic now contains an attack executor for the exact
ordinary `nix-hound`. It shares `property_watch_run`'s exclusive AI/control lease
with flank navigation. Blighted hounds retain native bites: their source record
has `diseaseBlackHeart`/`black-heart blight`, while the ordinary source has no
script/spells. Do not silently drop native infection while expanding this trial.

Central `creatures.predatorTactics.attacks` owns all tuning (TEST / NOT FINAL):

The action damage/animation table remains current. Running eligibility, approach
prediction/acquisition and steering numbers in the original implementation below
are superseded by the forward-turn/chase subsection above.

| Action | Group | Fixed raw damage | Playback before existing ×1.20/slows | Recovery after clip | Fatigue |
|---|---|---:|---:|---:|---:|
| Normal | `attack1` |55 |1.0 |0.20s |5 |
| Power | `attack2` |85 |0.65 |0.55s |20 |
| Running | `attack3` |75 |1.0 |0.35s |15 |

Normal start190 units, running start300, contact ray reach200, mouth height40,
vertical start limit120, pre-commit facing cone12 degrees. Two normal starts
permit a power bite, with4s power cooldown; running cooldown5s. A running bite
requires measured forward travel toward observed sight for at least0.35s/90
units at160units/s or faster, within30 degrees. A run input without displacement
does not qualify. The committed nav goal freezes140 units short of copied sight;
it does not home after the player or ask the navigator to pass through the target.
Five forward contact rays use angles0/±8/±16 degrees. Actor collision remains
native; this introduces no position writes, teleport, impulse or new assets.

Acquire the existing lease and settle for0.10s before playing an owned clip.
A previously queued native bite may finish first; acquisition times out at1.5s.
Do not overlap an owned contact with an observed native/foreign attack. Named
groups are checked lazily after native actor animation initialization. Missing
groups/API, navigation/playback failure or takeover fall back to native behavior.
The existing AnimationController/ranged adapter composes profile tempo and slow
once. Real hit reactions/foreign attacks interrupt; a suppressed NONE reaction
does not. Missing playback has0.15s callback-delivery grace and5s watchdog.

One `Hit` key consumes one contact attempt, including a geometry miss. Rays use
current attacker facing and actual first collision, without reading hidden target
transforms. Leaving the cone/reach or a first obstacle yields a miss. The target's
`predator_attack_contact` adapter validates source/variant/space/range and0.5s
freshness (receiver distance allowance100), consumes a short saved serial receipt,
then calls the existing `Combat.onHit` once. Raw damage is derived from central
config, not an event-provided damage number. Normal/run use the existing normal
synthetic strength, power the existing power strength; Guard/Avoidance/Armor/AP,
Impact, difficulty, hostility and kill attribution remain in the common owner.
No direct Health write or parallel native damage attack. Native pre-Lua contact
hooks are not recreated; infection is excluded by scope and native elemental
shield retaliation still needs an explicit compatibility audit before promotion.

Recovery retains the same lease. The frontal pack slot can chain chosen bites;
solo/other slots hand the lease directly to the existing flank route, except
close pressure and the flank cooldown described in the repair above. Real sight,
Combat target, other observer/Illusion owners, incapacity/swimming/death and cell
lifecycle retain authority. Current saves retain action serial, normal count,
remaining cooldowns, short victim receipts and the existing AI restoration marker.
Load cancels only the saved owned clip and any unfinished action; it restores AI
without replaying a hit, charging again or replaying fatigue costs. No old-save
migration. Native base55/80 fallback records and the3000-unit fixture remain.

Validation exercises actual executor, parent tactic, navigation and animation
adapters and the victim dispatch/receipt module. Four deliberate broken versions
(one-hit guard, momentum, frozen goal, receipt deduplication) fail the regression.
Existing pack/perception/Property Watch, tempo/slow, Calm/Fear, knockout current
saves, Avoidance/Blind, charge mass and elemental Combat consumers pass. Generator
check and package inclusion pass; no addon rebuild/registration/dependency edits
or ZIP. [Required game checks](../KNOWN_ISSUES.md#controlled-nix-hound-attacks--2026-10-15).

## 2026-10-15 — Fixed bites and deliberate attack feasibility

Historical fixed-bite/API audit; the controlled ordinary-hound prototype above
supersedes its NOT IMPLEMENTED status and uniform ordinary attack damage.

Fixed damage DECIDED / IMPLEMENTED /6 Python fixtures,1 Lua consumer, config
syntax, generator check and all3 native addon parses TESTED / gameplay UNTESTED.
At user request, remove the Nix-Hounds' damage spread: ordinary min=max55,
blighted min=max80, identical in all three native attack slots. These values
replace50–60/70–85 below and stay near their previous average successful damage.
Native attackStrength still exists, but `min+(max-min)*strength` is now constant.
Defenses, blocks, avoidance, difficulty and other real modifiers retain their
existing effect. Only the two CREA damage fields changed in each owned addon;
there is no runtime normalization, state change or old-save migration.

The user also asks about differing damage by animation, deliberate power attacks
and attacks from a run. These are a design direction / NOT IMPLEMENTED, pending
an owned attack executor and visual/gameplay verification. The native CREA
format already has three independent min/max pairs; our current builder writes
the same pair to each. Extending that existing profile/builder can assign fixed
per-animation damage without a new damage pipeline.

API audit: installed stock OpenMW self/animation/AnimationController APIs and
the [0.51 character controller](https://raw.githubusercontent.com/OpenMW/openmw/openmw-0.51.0/apps/openmw/mwmechanics/character.cpp)
show that non-bipedal natural attacks unconditionally choose a random
`attack1/2/3` group. `controls.use=Chop/Slash/Thrust` does not override that branch.
The supported controls can initiate an attack, face/move/run and pause AI, but
provide no exact native creature-group selector. The existing animation hook
can adjust playback; it does not select the native attack state. Supported
[scripted animation playback](https://raw.githubusercontent.com/OpenMW/openmw/openmw-0.51.0/files/lua_api/openmw/animation.lua)
can request a named group, but playing that group alone does not create a fresh
native prepared hit/target/strength state. Substituting a clip is therefore not
verified as a complete attack implementation.

The Requiem-side route to investigate is an executor under the existing
observer/tactic and shared Combat owner: choose the action, play its real group,
authorize one contact at its hit key, retain geometry/defenses/reaction handling
and prevent a second native bite. Extend current control ownership rather than
create an independent brain or write Health directly. For a running attack,
require actual observed forward travel/clear approach, then a bounded committed
strike; run input alone must not earn it, and a dodged target must be missable.
Power attacks should have readable preparation/recovery and limited frequency.
Exact animation assignments, stronger damage, timings, contact execution and
current-save lifecycle for that executor remain open. No external patch was
made or authorized; the Requiem-side executor route remains unverified. Current
compromise retains random native animation choice with fixed damage and the
existing approach/flank behavior.
[Current checks and open work](../KNOWN_ISSUES.md#nix-hound-damage-target--2026-10-15).

## 2026-10-15 — Nix-Hound two-hit damage target

Historical first damage increase; the fixed-bite subsection above supersedes its
ranges and predicted51–60/71.5–85 raw damage.

DECIDED / IMPLEMENTED /6 Python fixtures,1 Lua consumer, config syntax,
generator check and all3 native addon parses TESTED / actual Health loss
UNTESTED. The user wants an ordinary hound to kill an approximately100-Health
starting character without armor in about two successful bites. Central natural
damage increases12–25→50–60 for `nix-hound`; the blighted variant increases
18–35→70–85 to preserve its stronger profile. All three attack slots receive
the same range per variant. This supersedes the initial wolf-reference damage
below; other profile values, animation tempo, tactics and hit/defense ownership
retain their existing behavior. Numbers remain TEST / NOT FINAL.

For these non-bipedal, weaponless creatures, native `attackStrength` is a
per-attack random coefficient `min(1, 0.1 + uniform(0,1))`, rather than the
actor's Strength attribute or a tactical normal/power choice. OpenMW's
[animation controller](https://raw.githubusercontent.com/OpenMW/openmw/openmw-0.51.0/apps/openmw/mwmechanics/character.cpp)
supplies it; the [creature hit calculation](https://raw.githubusercontent.com/OpenMW/openmw/openmw-0.51.0/apps/openmw/mwclass/creature.cpp)
interpolates `minDamage + (maxDamage-minDamage)*attackStrength`. A successful
ordinary bite therefore supplies51–60 raw damage (blighted71.5–85) before the
current defenses/difficulty. Two ordinary clean hits total at least102 raw;
armor, blocks, avoidance and other protection can change the actual Health loss.

The existing builder regenerates main/RU/EN. Comparison against the immediate
pre-change snapshot confirms that only NPDT attack slots17..22 in the two CREA
records changed; every other addon byte is preserved. No runtime damage override,
new save state or old-save migration. Restart OpenMW and use a fresh test game
for the balance baseline; confirm two actual clean hits at100HP/zero protection
and compare ordinary armor. [Pending checks](../KNOWN_ISSUES.md#nix-hound-damage-target--2026-10-15).

## 2026-10-15 — Forward-running Nix-Hound flanks

Historical first forward-running pass; current memory/arrival/cooldown behavior
is superseded by the contact/flank repair above.

IMPLEMENTED /6 scoped Lua suites and4 Lua syntax targets TESTED / OpenMW
locomotion UNTESTED. At user request, the predator uses the shared navigator's
ordinary route-facing mode: turn toward the next path point, run with forward
input only, sideMovement=0, no backwards running. It no longer requests facing
the player while travelling sideways. Arc goals, path checks and native attack
handoff remain under the existing observer/tactic.

Turning away from the opponent can temporarily lose the visual cone. Only an
already owned flank may finish its selected frozen leg for at most the central
`turnMemorySeconds=0.8` since the last confirmed sample. Permission requires
FOV-only loss with current clear LoS, positive light/range, no Invisibility or
Illusion control. It does not count as visual confirmation, refresh its timer,
read new target coordinates/facing, update prediction, choose another leg or
broadcast a visible pack intent. Expiry, arrival, reaction or route failure
releases it; real occlusion/darkness/Invisibility/full blindness and lifecycle
still clear the tactic. Fresh confirmed sight resumes ordinary observed routing.

The expanded actual-closure test covers forward-only input, turn then full
forward speed when aligned, retreat/arc behavior, frozen-goal non-renewal and
expiry, observer FOV-only permission and immediate occlusion release. Shared
Property Watch, visual confirmation, creature response/tempo and Calm/Fear
consumers pass. Current saves still restore only AI ownership, with no saved
route/memory or old-save migration. No native addon or registration changes.
[Pending checks](../KNOWN_ISSUES.md#nix-hound-forward-running-flanks--2026-10-15).

## 2026-10-15 — Earlier recognition and visible pursuit flanks

The forward-running subsection above supersedes player-facing strafe locomotion
and adds the bounded frozen-leg exception for own-turn FOV loss.

IMPLEMENTED / focused models TESTED / corrected OpenMW behavior UNTESTED.
User reports late recognition, too-short attack range and straight pursuit while
backpedalling. The captured23:59–00:00 log confirms the4000-unit fixture faced
away, first sound reaction at1111, visual confirmation at1109, Combat at554;
flank attempts lasted35ms and345ms, the second ending in a zero-horizontal
path-segment fallback. The first exit's exact animation cause was not logged;
a queued-bite/acquisition race is independently reproduced by the model.

Current central tuning supersedes the initial pass below: exposed recognition
1600→2600 for these two hounds, attack600→1200, territorial rearm1250→2600.
Existing positive-light/LoS/FOV, trained Sneak, Invisibility and blindness gates
still apply. Other actors keep their shared perception settings. The startup
fixture now faces the player and moves4000→3000 at the user's request to avoid
the previous terrain; it remains outside exposed confirmation and attack range.
Saved actors retain their existing placement/facing.

Pursuit arcs now close by300 units per40-degree leg instead of collapsing every
distant approach onto radius300. This makes the first leg visibly lateral.
Use only successive confirmed visual samples for planar motion prediction:
lead0.75s, capped240 units; reject sampled speed above700 or a stale interval.
Do not read live target position/rotation, predict after lost sight, continuously
rotate a latched flank behind the player's new facing or alter physical Speed.
Flank envelope150..2400, maximum5s, initial native window0.20s, subsequent native
bite window1.25s. Rear/side role distribution and existing hit authority remain.

Do not cancel acquisition when a previously queued native bite begins one frame
after AI was paused; that animation/hit may finish while our existing complete
locomotion controls remain exclusive. New acquisition still waits for active
bites, and hit reactions/knockdown/control still yield. Native-window logs now
include the reason for release.

The same navmesh helper opts these hounds into physical-ground arrival: when
XY is near but actor-root/navmesh heights differ, a supported static-world
vertical ray must confirm that the node matches the surface under the actor.
This applies to source and terminal nodes; vertically overlapping other-floor
nodes remain unarrived. A completed leg briefly holds existing ownership with
zero inputs until the tactic advances to the next leg, preventing one-frame
native attack reacquisition between arc segments. Final arrival uses the
completed physical route plus horizontal destination tolerance. Property Watch
retains its original full-3D/default release mode. Failed/blocked routes still
restore native routing; no external dependency or movement adapter changes.

Validation:9 scoped Lua suites and7 unique Lua syntax targets pass. Expanded
actual closures cover long-range recognition/rearm/gates, retreating/turning
targets, queued bites, ground-offset multi-leg completion, rejected other-floor
nodes, native-window/owner/save recovery and the closer facing fixture. Old
queued-bite, shallow-approach and projected-ground implementations fail their
new regression cases. Native generator check passes without addon rebuild;
no new registration, old-save migration or ZIP. Live corrected appearance,
navigation and attack pressure await the user's next run.
[Pending checks](../KNOWN_ISSUES.md#nix-hound-recognition-and-pursuit-correction--2026-10-15).

## 2026-10-14 — Territorial Nix-Hounds and pack flanking

Initial implementation; the2026-10-15 section above supersedes its tuning and
path/acquisition details. Native observation/Combat entry was observed, but the
reported pursuit did not deliver the intended visible flanks.

DECIDED / IMPLEMENTED / focused models and native addon parsing TESTED /
OpenMW behavior UNTESTED. Supersedes immediate attack-on-confirm for the two
official Nix-Hounds. The existing observer now owns territorial hostility and
uses its WARNING stand-off: hold position, face copied confirmed sight, no
attack timeout, attack at distance<=600 or when struck by the player. Accepted
retreat resumes routine; hearing/lost sight still use the existing investigation.
No new detection formula or user-facing text. Summon-owner and Illusion control
gates retain priority. Native Fight90→0 in the two owned CREA bases prevents the
ordinary aggression check from racing ahead of this policy;
`territorialHostile=true` retains their Requiem hostile-candidate status. Scripted
or otherwise established native Combat remains authoritative, including targets
outside this player-specific observation policy.

`predator_tactics.lua` is an optional tactic inside the existing observer, only
for `tacticsProfile='pack_predator'`. It reuses `property_watch_run.lua` for
exclusive navmesh movement: preserve Combat packages, pause native AI only for
a short flank, write complete controls, face the observed opponent while moving
along bounded arc legs, then restore native AI for bites. Do not interrupt a bite
or hit reaction. Actor bounds, footprint rays, route failure/stuck fallback,
immobility, swimming, fleeing, foreign packages and observer/Illusion ownership
prevent or end a flank. This is the second explicit scoped use of the existing
exclusive locomotion helper; the stable Speed/Fatigue adapter is unchanged.
Property Watch's default forward-facing mode remains its prior behavior.

Only fresh, already visually confirmed Combat samples provide copied position
and facing. The tactic never queries live target position/rotation. New facing
does not continuously move an ongoing flank behind the player's back: its world
bearing is latched for that leg. Fresh negative perception/invisibility, expired
evidence, cell/range exit, death or control ends the tactic. No hidden pursuit
coordinates are supplied by tactical coordination.

The existing global group relay hosts `predator_pack.lua`. Already engaged
visible hounds announce intent every0.5s with1.5s expiry. Local groups within1400
units, sorted by actor ID, receive distinct angular slots around their observed
shared player target. Slot1 keeps frontal native pressure; other slots flank.
A lone hound chooses a left/right120-degree approach. The coordinator never
starts Combat or recruits an unaware/observing hound; each must enter Combat
through the existing hostility/provocation/native rules. Ordinary/blighted hounds
share the family; unrelated and generated records are excluded. Groups do not
form a transitive relay chain. Membership/slots are transient and rebuilt after
load, with no global saved combat brain.

Central TEST / NOT FINAL `creatures.predatorTactics` tuning: attack threshold600,
flank distances150..1400, radius300, arc steps40 degrees, maximum flank3.5s,
initial native approach0.65s, native bite window2.5s, arrival85. Path tuning:
refresh0.6s, retarget80, path point45, destination tolerance80, progress10,
stuck0.65s, retry2s, turn300deg/s, movement cone80deg; no door opening/swimming.
All routing uses the existing physical speed and slow consumers. The owned-AI
restoration marker is saved by the observer; load clears routes/perception and
restores native AI/packages before reacquisition. No old-save migration.

Validation:7 scoped Lua suites (actual predator/observer/pack closures, creature
tempo, shared Property Watch navigation, visual confirmation, Calm, Fear,
physical slow/movement),8 Lua syntax targets and6 Python native-record fixtures
pass. Generator check, all3 native addon parses and byte comparison confirm only
the two native Fight bytes changed in each addon. Gameplay checks remain in
[KNOWN_ISSUES](../KNOWN_ISSUES.md#nix-hound-pack-behavior--2026-10-14).

## 2026-10-14 — Distant startup Nix-Hound fixture

DECIDED / IMPLEMENTED / focused models TESTED / OpenMW placement and initial
aggro UNTESTED. The existing cumulative starter creates one ordinary
`nix-hound` after chargen,3000 units ahead using player yaw only and native
`onGround` placement. An indoor start waits until the first exterior. Central
`creatures.testBootstrap` owns the enabled flag, source ID and distance;
3000 (latest user change from4000) exceeds the hound's exposed confirmation2600,
attack1200 and acoustic1800 distances. The hound now faces the player;
no Combat event, local script, AI/stat change or neutralizing
effect is added to the fixture. Its ordinary tuned behavior applies on approach.

Current saves retain the owned actor/attempt receipt, including queued outdoor
placement. Loading does not reposition/refill/recreate the creature. A disabled
fixture removes only its saved handle; a failed placement cleans up and logs
once instead of retrying each frame. No migration, new registration or addon
rebuild. `test_nix_hound_starter.lua` verifies the actual cumulative closure,
pause/chargen/exterior gates, yaw/ground placement, saved placement and cleanup;
the existing poison-starter consumer passes. The older NPC-starter model stops
before execution on its stale131-spell assertion (current library132), reproduced
with pre-task balance too; that suite is not counted as passing. Check terrain,
visibility and non-immediate hostility in the real starting exterior.

## 2026-10-14 — Nix-Hound predator profile and shared attack cadence

2026-12-04 IMPLEMENTED. When a predator has sight of an armed target, the observer recognizes Requiem carry poses and uses the native weapon clock underlying the four owned one-handed attack clips. Valid timings are reused for the observed actor's recognized animation bank. Reactions still require a seen windup and the existing range, facing, stamina and cooldown checks. [Native group combat measurements](../audits/OUTDOOR_COMBAT_PERFORMANCE.md).

DECIDED / IMPLEMENTED / focused models and native addon parsing TESTED /
actual OpenMW combat UNTESTED. Start animal balancing with the two official
Morrowind Nix-Hound records. Ordinary Health125, Fatigue200 and the initial natural
bite12–25 used Skyrim Requiem's wolf as a reference. The2026-10-15 two-hit target
above supersedes only that damage; current native fallback values are below.
The blighted variant keeps
its disease/script and a stronger authored profile. These are TEST / NOT FINAL.

| Record | Scale | Health | Fatigue | Speed | Each of three native fallback attacks | Flee | Attack playback |
|---|---:|---:|---:|---:|---|---:|---:|
| `nix-hound` |0.80 |125 |200 |55 |55 fixed |0 |×1.20 |
| `nix-hound blighted` |0.80 |175 |200 |55 |80 fixed |0 |×1.20 |

At the user's subsequent request, both native base scales are reduced20% from
1.0 to0.80 through the same central profile. The builder writes one absolute
`XSCL` value, so rebuilding cannot shrink them again. Scale IMPLEMENTED / native
serialization and focused models TESTED / in-game appearance and movement
UNTESTED. Existing combat tuning stays unchanged; no runtime scaling owner.

All values and the current `territorial` response live in
`balance_config.creatures.byRecordId`. `tools/build_creature_balance.py` builds
the existing CREA overrides into all three owned addons, preserving source
model, level, other attributes/skills, soul, Magicka, flags, inventory,
scripts, disease spells and AI packages. Base/RU preserve source name bytes;
EN has English names. No dependency files are changed. TD/new/generated
Nix-Hound records do not implicitly inherit the profile.

The existing shared observer reads the response profile after explicit runtime
overrides. The subsequent territorial/pack pass above replaces this first pass's
immediate attack-on-confirm response. Neutral/Calm, summon-owner protection,
hearing/visibility and group-alert rules retain their existing authority.
The existing physical animation adapter multiplies only this creature's
unarmed `attack1/2/3` playback, composing once with Bonebreaker/other slows.
Native animation hit keys and the current damage/defense pipeline still own hits.
The initial stats/tempo pass added no controls; the scoped tactic above now
extends this observer's existing ownership.

User subsequently authorizes reducing idle attack delays for **all NPCs and
creatures**. `combat.nativeAttackDelay.npcBase/creatureBase=-0.65` builds
`fCombatDelayNPC/Creature` into all three addons. OpenMW0.51's
[native attack scheduler](https://raw.githubusercontent.com/OpenMW/openmw/openmw-0.51.0/apps/openmw/mwmechanics/aicombat.cpp)
assigns `min(base + random(0..0.99), base + 0.9)` after starting an attack.
The new assigned range is−0.65..0.25 rather than0.10..1.00 seconds;
nonpositive values skip the extra wait. Positive cooldown counts down only
when the native attack is ready, on the AI reaction tick. This is **not** a
promised0.25s total interval: windup, recovery, hit reactions, path/turning and
AI polling still apply. Native ranged/spell scheduling uses these settings too;
managed Requiem preparation, permissions, payment and animation speed are not
changed by these GMSTs. Actual balance across actor types requires testing.

Save/load uses the current native creature/AI state; no repeated runtime base
writes, healing, state migration or legacy fallback. Restart OpenMW and test
a fresh game/current-version state; old actor bases are outside migration scope.

Validation:6 Python fixture tests cover field indices, all three attack slots,
RU/EN, disease/script/other-byte preservation, source order/deletion/read-only
inputs, unsupported records/invalid values, replacement, counts, native scale
addition/replacement and idempotence. The prior scale-only rebuild preserved every
byte outside the two CREA scale fields in each addon.
7 Lua suites exercise actual Nix-Hound animation/observer closures, physical
slow/movement/save consumers, visual confirmation, Fear/Calm, poison fixture
gates and property observation.3 changed Lua modules and2 Python tools parse.
Generator `--check`, all three native `esmtool -q -C dump` runs and byte-for-byte
preservation of every unrelated record/master/header field pass. These checks
do not mark gameplay TESTED. [Pending checks](../KNOWN_ISSUES.md#nix-hound-and-shared-attack-cadence--2026-10-14).

## Full NPC tactical combat controller — DECIDED direction / NOT IMPLEMENTED

The narrow predator positioning tactic above is IMPLEMENTED. It does not yet
provide the broader action selection/executors described below.

The user intends substantial NPC combat changes: deliberate normal/power
attacks, better blocking, timely Wards, healing and offensive magic. A shared
Requiem tactical controller is appropriate; the native cadence adjustment above
is only a baseline, not its replacement. Build on the existing awareness,
combat, NPC casting/payment and spell-family authorities instead of independent
brains per mechanic. Preserve native navigation where possible, and establish
one explicit owner when taking over actor controls.

Tactical decisions also require suitable NPC executors: current partial NPC
casting does not imply complete NPC spell selection, Ward/Mirror ownership or
power/normal attack control. Extend those common owners with the controller;
do not introduce native Reflect or bypass spell permissions/payment. Exact
action priorities, threat predictions and control-ownership protocol remain
to be designed. This task does not implement that broader controller.

## 2026-10-11 — Retire the hostile startup test caster

DECIDED / IMPLEMENTED / 14 unique Lua syntax targets (4 production + 10 test files) and 14 unique focused models TESTED with mocked engine APIs / native OpenMW startup, inventory and saved-fixture cleanup UNTESTED.
The user requested removal of the hostile test mage while testing the complete
positive potion catalog. `magicCasting.npc.testBootstrap.enabled=false` disables
new fixture spawning. The cumulative starter still invokes the existing
[npc_magic_test_starter_global.lua](../../scripts/Requiem/npc_magic_test_starter_global.lua)
owner so it can retire its exact saved actor and unfinished owned setup.
Retirement sends the existing Stop event and removes only the owned fixture;
failed cleanup remains in the existing retry/saved ledger. It does not search
for ordinary NPCs by record ID, alter shared NPC casting or clear foreign casts.

The historical enabled-Falanaamo fixture sections below describe earlier tests;
the current default is disabled. Confirm after restart that a new test game has
no hostile mage. Also load a current saved fixture state and check its owned mage
is stopped/removed without respawn or renewed Combat, including removal retry.
No old-save migration or broad NPC cleanup is added. The new positive-potion
starter, existing poison/weapon kits, scroll library and +50,000 carry remain
independent of this fixture toggle.
[Alchemy](ALCHEMY.md), [decision](../DECISIONS.md),
[native checks](../KNOWN_ISSUES.md).

## 2026-10-11 — Private test caster без унаследованного native призыва

**IMPLEMENTED / 3 unique Lua syntax targets and 1 focused model TESTED with
mocked engine APIs / отсутствие второго native призыва TESTED by user.**
Лог15:15 подтвердил READY, managed Summon Scamp/cap1 и новую подготовку
0.450s→0.675s под Шумом50%: READY15:15:23.288, cast start15:15:34.710/.450,
Sound APPLIED15:15:37.656/penalty50 и следующий start15:15:39.595/.675;
cost12 не изменился, Scamp SPAWN содержит своего owner. Обычный skeleton появился раньше первого managed
каста; пользователь подтвердил одного кастера для обоих призывов. Native запись
Arrille содержит `father's hand` / «Отеческая рука» с Summon Skeleton/effect42. Это source-derived
объяснение; точный native spell cache/selection route не трассирован.

Private config теперь выбирает `falanaamo`: проверенный Morrowind.esm NPC с
NPDT52, Health67, flags8 (без autocalc), без NPCS/фракции; Altmer с обычной одеждой
без enchantments. Draft сохраняет пустой learned spell list до `createObject`.
[`NPC.createRecordDraft`](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwlua/types/npc.cpp#L45)
не поддерживает `spells={}`; копия Arrille сохраняла бы
его native NPCS; раннее чтение списка при создании объекта может предшествовать
delayed instance clear. Модель имитирует такой ранний cache до clear и проверяет
пустую основу Falanaamo, не доказывая конкретное время native/OSSC cache,
сохраняя cumulative save/ownership/no-respawn/refill/retirement regressions.
Обычные NPC, managed controller/cost/Conjuration и значения ресурсов не меняются.

Для нового template начать новую тестовую игру. Старый saved dynamic Arrille
не мигрирует и не заменяется; current-version load принимает уже созданный
exact actor без повторной настройки ресурсов/оплаты/cast/Combat и без respawn.
Пользователь подтвердил успешный повтор после замены: «отлично щас было ок».
Отсутствие второго native призыва TESTED by user; это не подтверждает
остальные native casting routes, слышимость Шума или save/load.
[Иллюзия](ILLUSION.md), [игровая проверка](../KNOWN_ISSUES.md).

## 2026-10-11 — Readiness тестового кастера после первой игровой проверки

**Native spawn/perk setup PARTIALLY TESTED; readiness fix IMPLEMENTED / 2 unique Lua syntax targets and 1 unique focused model TESTED with mocked engine APIs;
позднейшая partial native проверка managed casting описана выше.**
Лог подтверждает private fixture SPAWN `@0xe6 / Generated:0x15` в 15:03:03.931
и ActorPerks SET active=2 в 15:03:04.076. Shared NPC controller/Conjuration
загрузились, observer начал Combat, но fixture READY и managed cast start
отсутствуют. Нативная атака не доказывает, что setup driver завершил readiness.

Шум на этого NPC получил APPLIED/penalty50 в 15:03:32.828 и равный refresh
в 15:03:36.593, expiry в 15:04:05.217. Это подтверждает lifetime на цели,
но не измеряет preparation delay, пока fixture не начинает managed casts.
Readiness repair согласует confirmation с существующими shared actor
authorities: по [OpenMW0.51 CreatureStats](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/creaturestats.cpp)
изменение Willpower пересчитывает native Fatigue base после resource writes;
Magicka также derived от Intelligence/racial factor. Equality Fatigue/Magicka
не является надёжным setup witness. Остаются Health base = 1000, positive Health/Fatigue/
Magicka current, exact Conjuration = 100/Willpower = 0/два перка/MR и Weakness = 0.
Fatigue/Magicka config значения остаются первоначальной настройкой, а native
пересчитанные базы допускаются. Pending current-save продолжает confirmation
без resource/stat refill; configured load не повторяет setup/оплату/cast/Combat.
Exact ownership/no respawn/passive retry и общий casting/cost/Conjuration путь
сохраняются. SETUP WAIT логирует изменившуюся причину неподтверждённой
настройки, без повтора одинакового сообщения каждый кадр. Свежий native
READY/cast после исправления подтверждены последующим логом15:15; см. текущий раздел выше.
Общий Combat Brain и новые NPC executors этим исправлением не добавляются.
[Иллюзия](ILLUSION.md), [игровая проверка](../KNOWN_ISSUES.md).

## 2026-10-11 — Один hostile test caster для Шума, без общего Combat Brain

**DECIDED / IMPLEMENTED / 12 unique Lua syntax targets and 9 unique focused models TESTED with mocked engine APIs / позднейшая partial native проверка описана выше.**
Существующий cumulative starter вызывает `npc_magic_test_starter_global` как
helper; отдельный GLOBAL bootstrap остаётся выключенным. Helper создаёт одну
dynamic NPC с локализованным именем: изначальный template Arrille заменён
на spellless Falanaamo (см. текущий раздел выше), с пустым native spellbook,
без native оружия/брони/зелий и с собственным CUSTOM `npc_magic_test_actor`.
Actor-local setup задаёт тестовые stats/perks и Combat на игрока; повторные managed Summon Scamp requests
проходят через общий NPC controller, cost/preparation и Conjuration. Native AI
может атаковать без оружия. Тестовые Health/Fatigue = 1000, Magicka = 1500,
Conjuration = 100, Willpower = 0; owned normalization обнуляет MR/weakness,
чтобы они не искажали подготовку под Шумом. Normal-power quick casts начинают
первый request через 2 секунды и следующие через 2 секунды после завершения. Это ограниченный debug driver, не полноценный NPC
выбор заклинаний, targeted Destruction executor или новый movement controller.

Exact saved actor handle и spawn receipt исключают duplicate spawn,
включая автоматическую замену удалённого трупа. Local target/configured/
remaining recast timer сохраняются; current load не повторяет setup ресурсов,
оплату/cast или Combat. Незавершённый configure handshake при load может
повторяться идемпотентно; pending actor восстанавливает только недостающий
queued perk setup без refill stats/resources. Confirmed состояние не
перенастраивается. Dead caster автоматически не respawn. Старые пять
poison/Illusion NPC retire по своим saved handles с inert hooks и retry сохранённой
cleanup. Retirement нового кастера отменяет только его own cast source, обнуляет fixture
fight и повторно снимает Combat на saved player до завершения cleanup; чужие
AI packages с другими targets и чужие controller casts сохраняются. Poison kit остаётся enabled, только
autoSpawn=false. Ordinary NPC и
другие shared AI системы сохраняются; public 130 spells/scrolls/poison kit/+50,000 carry
остаются. No old-save migration/third-party patch/native Reflect.
[Иллюзия](ILLUSION.md), [игровая проверка](../KNOWN_ISSUES.md).

NPC AI будет постепенно адаптироваться к новым Requiem mechanics.

Не создавать отдельные конфликтующие AI frameworks для каждой системы.

## Shared systems

По возможности NPC должны использовать те же gameplay concepts,
что и player:

- movement;
- awareness;
- spell systems;
- continuous casting;
- quick casting;

но implementation может отличаться там,
где OpenMW AI требует adapter layer.

## Movement adapter — STABLE BASELINE

NPC movement adapter / activation cache:

v0.47j

был признан стабильным.

Не возвращаться к прямой записи NPC movement inputs,
которая ранее создавала feedback/conflict с OpenMW AI movement.

User-approved exception (2026-10-06): a selected property watcher may temporarily pause native AI and use complete exclusive controls only for a navmesh running leg. A new read-only observer ownership query prevents overriding search/warning/debug control; release restores native AI and preserved packages. This does not change the stable movement.lua adapter or write partial inputs alongside executing native AI.

User-requested extension (2026-10-14): the two configured Nix-Hounds may use that
same helper for bounded tactical flanks under the existing observer's ownership.
Other observers/watches see the flank in the same ownership snapshot. Complete
inputs are written only while native AI is paused; native Combat resumes for
attacks. No general NPC/creature control takeover is enabled.

Recalculation должна выполняться только,
когда relevant inputs действительно изменились.

## Stealth awareness

Stealth/group search logic должна работать через единый awareness model.

Не запускать параллельно несколько независимых detection AI systems,
если их можно интегрировать через общий Awareness Core/API.

## Group alert

Nearby allies могут получать локальные awareness/search alerts.

Не делать бесконечный relay chain.

Не копировать автоматически COMBAT state всей группе.

## Continuous / quick casting — IN PROGRESS

NPC casting adapter частично реализован; полноценное использование
continuous spell casting / quick cast ещё нужно доделать и проверить.
Work status: `TODO / NEEDS COMPLETION` (I9), подтверждён пользователем.
См. [audit item I9](../DOCUMENTATION_STATUS.md#i9--continuous--quick-casting-частичная-реализация).

Это нужно учитывать при дальнейшей переработке magic AI.

Не считать это уже реализованным только из-за поддержки player-side casting.

## NPC magicka regeneration

NPC не обязаны использовать ту же нормализацию Willpower,
что игрок.

Допустимо, что NPC имеют более высокий magicka regeneration,
если это требуется текущим combat design.

## Minimal property observation — IMPLEMENTED / OpenMW UNTESTED

Latest user policy: a reviewed PRIVATE/MIXED home/manor resident or reviewed PUBLIC/MIXED shop owner preserves routine while a visitor remains visible, and starts a check only after.75s continuous confirmed-sight loss following recognition. Confirmed visual reacquisition immediately stops checking before approaching and returns to work. Clear-LoS FOV-only loss cannot start movement; any confirmed scoped witness suppresses a new lease and another seeing witness ends an active check. Evidence comes from the existing Requiem_ThreatPulse via a PLAYER relay; neutral victim-local visualContact is intentionally false and not used. Native Travel plus tagged standing Wander preserve original routines and yield to foreign AI/observer controls. Safe yaw is written only on an established own stand with zero cached axes. Memory investigation may run to copied evidence; visible first entry/reacquisition issues no catch-up approach. Developer nonzero grace retains the former>=450/.75s/60units/s retreat catch-up and300 stop gates; gait labels are irrelevant; complete controls and ownership query preserve shared observer priority. The watcher opens ordinary closed unlocked/untrapped same-cell doors on its known route. Native AvoidDoor above an already-owned Travel now waits at most6s while renewing the lease and leaving native movement intact; initial or foreign packages still block selection.

Shared audible cues may turn PRIVATE household residents before vision, without starting a lease or changing hostile state. During an active lease, the sampled sound can update the remembered point. After the last evidence: approach up to8s (10s after a door request), then a separate4s/360-degree inspection on arrival; silence never permits querying hidden current coordinates. Scope, busy AI and current save/inactive reset clear cue/inspection/route ownership. Public/MIXED shops now allow authored-owner checks, and reviewed MIXED homes/manors allow resident checks, without changing access/crime policy. Other public/mixed/faction/unknown cells and visitors stay excluded; pre-vision sound reactions remain PRIVATE only. Latest00:57–00:58 log confirms immediate exposed recognition, runs/HOLD and opening; AvoidDoor abort and late-arrival deadline explain screenshots041/042. New cue/avoidance/inspection corrections are IMPLEMENTED and model-checked, OpenMW UNTESTED. [Design](PROPERTY_WATCH.md).

Latest01:11 run confirms the audible turn/visual reacquisition chain but finds the2s avoidance cap prematurely releasing Bolyn before native avoidance clears around3s. Cap corrected to6s; resume immediately on native completion with the same known-point route/lease. The01:16 Vindyne log now confirms a door request/avoidance/resumed memory and FOLLOW sequence; narrow geometry and Bolyn still need live checks.

User correction: an initial walking approach also stays walking through brief sight loss until the watcher has reached the visible band, legitimately begun catch-up, or arrived at a known point. Established watches retain hurry-to-last-evidence search. Retreat samples and establishment reset on load/inactive/new lease; no new detection or movement-adapter changes. New walking-entry/retreat policy is model-checked, OpenMW UNTESTED.

## 2026-10-06 — Sound-first PRIVATE guard investigation — IMPLEMENTED / OpenMW UNTESTED

The same one-watcher coordinator now permits an eligible resident guard to acquire an investigation lease from existing audible evidence before vision. Exact Guard/Ordinator Guard classes and authored Bolyn Elval are configured in propertyWatch; ordinary residents retain their sound turn. First approach walks to a copied sound point; quiet freezes it and existing bounded approach/inspection ends in return. Current audible evidence can retarget; confirmed vision changes the same lease to ordinary watch. Visual offers have priority and all offers rank against sampled evidence, never hidden player.position. No new detector, hostile state, crowd search, movement adapter or crime. Existing safe Travel/run/door/lifecycle policy remains. Scoped tests cover auditory lease, hidden getter traps, quiet/retarget/vision, competing guards, exclusions/stale grant and current recovery. Game UNTESTED; [property design](PROPERTY_WATCH.md).

## 2026-10-06 — Bound repeated quiet inspection turns — IMPLEMENTED / OpenMW UNTESTED

A PRIVATE watcher/investigator now spends a separate transient angular budget on quiet standing inspection, using existing searchSweepDegrees. Same-point fresh sound can renew waiting but cannot cause another blind circle; new approached evidence/confirmed sight/lifecycle resets the budget. Zero yaw after exhaustion is written only on the established own hold with zero movement/sideMovement, never during native Travel, AvoidDoor, release or foreign/manual ownership. Direct sound-facing is unchanged. Live Bolyn audible approach/return is observed under ongoing invisibility; current invisibility still blocks visual recognition even nearby. No stable movement/detection/door/AI restoration changes. Expanded old-failure/new-pass model covers this behavior; new cap requires live verification. [Property design](PROPERTY_WATCH.md).

## 2026-10-06 — Check a lost visitor, retain routine on visible entry

DECIDED / IMPLEMENTED / OpenMW UNTESTED. Idle sight memory is transient; a fresh negative pulse, .75s continuous-loss gate, current grant revalidation and copied-point selection replace start-on-sight. Current zero-grace confirmed sight ends checking immediately; the later live correction below supersedes the former2s nearby hold. Expiry/clear, foreign AI and lifecycle clear idle memory. Settings and scope are in [property watch design](PROPERTY_WATCH.md); no detector, hearing/HUD, shared movement, catalog/access, crime, starter or third-party change. Scoped model covers default entrance/loss/60fps/settle/repeat/shops and existing door/run/ownership recovery regressions.

## Live correction — 2026-10-06 — IMPLEMENTED / OpenMW UNTESTED

The02:21–02:22 run loaded the lost-visitor code, but isolated FOV loss, ignoring other witnesses and post-reacquisition approach defeated the intended behavior. The watcher now requires obstruction/invisibility to acquire a movement lease; open-LoS hearing only turns a PRIVATE guard. Global confirmed-sight TTL coordination suppresses new leases while a suitable witness sees the visitor and releases an active check on another witness's sight. Own confirmation ends immediately before further approach (visibleSettleSeconds2→0). No detection/hearing/HUD/hostility changes; PRIVATE invisible sound checking remains. Reviewed Pelagiad Mebestian Ence shop added to catalog; owner only, no whole-cell restriction. See [property watch design](PROPERTY_WATCH.md).

## 2026-10-06 — Untrained Sneak is visible under exposed recognition gates — IMPLEMENTED / OpenMW UNTESTED

The shared observer now uses the existing exposed1600 range also when the current PLAYER profile explicitly reports no Stealth I/II. Front cone, world LoS, positive visual rate, current-profile readiness and non-invisibility remain mandatory; trained Sneak and incomplete profiles keep accumulation. Neutral confirmation remains awareness-only, never hostility. The property watcher consumes this same evidence without new movement/lease rules. The PLAYER resolver also cancels forbidden native Sneak skill contribution, closing the no-perk raw100 benefit in ordinary theft; crime itself still uses one standard engine action. See [stealth design](STEALTH.md) for adapter save/source UI ownership, diagnostics, automated checks and the remaining native-versus-Requiem crime limitation.
