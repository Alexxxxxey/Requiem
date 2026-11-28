# Crouch Walk, Run and stationary pose

Current2026-11-24 routing uses the owned one-knee idle, slow Crouched Walking
and separate fast Standing Run. Native playback confirms distinct groups and
stride-rate scaling; fast Sneak is not accelerated Walk. Fast moving turns now
require150° in0.30s; slow moving turns remain disabled. Idle/gait handoff and
scoped0.40/0.45s blending are described in the
[current transition evidence](../sneak_transitions_20261123/README.md).
The original import table below describes source history; Female Crouch Pose
has since been replaced by the owned kneeling idle.

IMPLEMENTED as an installed trial on original male and female Robert. Each
source folder holds the read-only FBX sampling receipt, skeleton and motion.

| Input | In-game use |
| --- | --- |
| Female Crouch Pose.fbx | Static Sneak idle for both sexes, including when Run is held |
| Crouched Walking.fbx | Forward slow Sneak and the native forward diagonal |
| Crouch Walk Back.fbx | Backward slow Sneak and the native rearward diagonal |
| Crouch Walk Right.fbx | Lateral slow Sneak, mirrored for left |
| Standing Run Forward.fbx | Fast Sneak forward and on forward diagonals |
| Standing Run Back.fbx | Fast Sneak backward and on rearward diagonals |
| Standing Run Right.fbx | Fast Sneak right and its mirrored left counterpart |
| Standing Run Left.fbx | Previous fast Sneak left, retained for comparison |

The shared third-person KF contains unique Requiem groups. The runtime reacts
only to sheathed player Sneak. Moving clips retain native masks and priorities and
moving clips play at actual speed divided by the respective source stride velocity. The
FBXs have complete gait cycles. The two identical frames of the idle are held
for a second and looped with stationary fingers and no footstep cues. Movement
cues mark when each foot slows along the actual direction of travel. Forward
and lateral fast Sneak use the incoming sole contact of the fitted animation.

The initial fast forward clip covered a stride of 247 game units in 0.867 s at the
original tempo. Before tuning, the reference character ran in Sneak at
146.25 units/s and played that cycle at 51% speed. The 1.40 multiplier brings
it to 204.75 and 72%, below the ordinary forward Run at 245.5. These are
engine-reported speeds. Measured world travel on the same floor went from
146 to 205 for the male fixture and from 132 to 184 for the female fixture.
Both use the game's existing character movement scale. The backward and side
clips have shorter strides and use their own playback rates. A Run toggle
keeps the leading foot even when the two source cycles begin on opposite feet.
[Original forward running stride in OpenMW](run/forward_ingame.png).

## Shorter forward stride

This revision covered 210 game units per cycle (previously 247) at the
same authored duration. Both ankles travelled 15% less fore and aft relative
to the hips. The two-bone fit preserves segment lengths, the original foot
roll and upper-body posture. At 205 units/s, the game plays the new clip at
85% of its authored tempo. Steps fall 0.513 s apart, previously 0.603 s.
[Side-by-side playback in OpenMW](run/stride_comparison.gif).

Checked the exported sole geometry at 193 times across one cycle on each
ordinary Robert body. For a vertex within one game unit of the floor for at
least five samples, median fore-aft travel over that interval was 2.9 units
on the left and 0.7 on the right. The largest excursions were 4.6 and 2.3.
The earlier medians were 3.6 and 0.8. This measures residual slide during
contact on a flat surface.

Grounded PLAYER fast Sneak now uses the existing directional scale for
backward travel. In the two native runs the reference actor reached about
205 units/s forward, 161 on the rear diagonal and 143 straight back.
Ordinary forward and backward running measured 246 and 172 respectively.

The pose is visibly deeper than the moving clips on the original bodies. At a
sampled forward step the hips were about 23.5 native units above the stationary
pose. The feel of the rise into the first step awaits user review.

## Softer forward landing

The four-unit drop at the hips gives the knee room to flex as weight transfers
onto the lead foot. The fit preserves the foot roll and takes out most
fore-aft slide while the sole is planted. It applies to the forward clip used
for fast Sneak straight ahead and diagonally forward.
[Before and after in OpenMW, same camera and playback speed](run/landing_comparison.gif).

Measured across 240 points in the exported cycle on each ordinary Robert body.
Contact starts when any visible sole vertex comes within one unit of the floor.
For slide, track each vertex throughout that continuous interval, including
across the loop seam, and count contacts lasting at least five samples.

| Measurement | Previous | Softer landing |
| --- | ---: | ---: |
| Maximum clearance under the lower of the two soles | 18.32 | 9.58 |
| Cycle with both soles more than 3 units off the floor | 35% | 23% |
| First contact, left / right, as a fraction of the cycle | 0.342 / 0.863 | 0.288 / 0.808 |
| Loaded knee flexion at 40% / 90% of the cycle | 57° / 55° | 69° / 66° |
| Largest planted fore-aft travel, left / right | 4.84 / 2.25 | 0.40 / 0.42 |

TESTED in OpenMW 0.51 on a flat floor. Both runs measured 0.513 s per step
on average. The reference forward speed is 205 units/s and mean torso lean
is 37.1°. The forward gait-switch phase offset is now 0.028423, and the
left/right sound markers use the revised contacts. Full-profile sound and
uneven terrain await review.

## Mirrored left fast Sneak

The independent left clip turned the shoulders in the same direction as
the right clip. It also leaned further forward and covered less ground per
stride. For the trial, the builder reflects Standing Run Right before fitting
it to Robert and exchanges the left and right joint tracks and foot contacts.
The retained left FBX sampling is available for reverting the trial.
[Previous and mirrored left travel in OpenMW, same speed and camera](run/left_comparison.gif).

The shoulder angle below is the signed heading of the line between the two
upper-arm joints relative to the lateral axis. Measurements use 80 equally
spaced phases on the exported lateral groups.

| Measure | Previous left | Mirrored left | Right |
| --- | ---: | ---: | ---: |
| Mean shoulder angle | −27.8° | +31.7° | −31.7° |
| Mean forward torso lean | 33.8° | 25.5° | 25.5° |
| Game units travelled per authored cycle | 168.3 | 195.1 | 195.1 |
| Average step interval at 204.8 units/s | 0.41 s | 0.48 s | 0.48 s |

Only the three fast-left groups changed. Their sound markers swap sides
relative to the right clip. TESTED in OpenMW 0.51, including slow-to-fast
and fast-to-slow left on both ordinary Robert bodies. With auto-turn off,
the male fixture also completed a left–right–left reversal using the raw
strafe groups. The user's feedback on the subsequent foot fit is recorded below.

## Lateral foot support

The fast side steps counter horizontal movement of the lowest part of the
sole while it bears weight. The correction takes pelvis sway into account
and releases smoothly as the foot lifts. The fixed-length leg fit preserves
the authored foot roll, 195-unit stride and 0.48 s mean step interval at
204.8 units/s. The mirrored left step exchanges the two foot contacts.
[Same-phase OpenMW close-up at half speed](run/side_support.gif).

The table uses the same one-unit contact band and 240 samples per cycle as
the forward landing check. Values are the largest travel of any planted
sole vertex on flat ground, including contact across the loop seam.

| Measurement in game units | Before | After |
| --- | ---: | ---: |
| Along travel, foot with the longer contact | 3.86 | 0.52 |
| Along travel, opposite foot | 1.05 | 0.14 |
| Across travel, foot with the longer contact | 2.20 | 0.24 |
| Across travel, opposite foot | 0.26 | 0.12 |
| Peak clearance under the lower sole | 6.56 | 6.56 |

On both models the exported markers agree with the incoming contact to
within 0.001 of a cycle. OpenMW delivered alternating left and right
SoundGen events in both directions. A separate male test also covered
left–right–left reversals with auto-turn off. The user reports that the
revised motion looks better. Audition in normal gameplay and uneven ground
await review.

## Fast Sneak posture

The latest trial lifts the chest by a further 5°, the neck by 2° and the head
by 1°. The cumulative lifts are 13°, 6° and 3° in the source-facing frame.
The hip branches retain their previous motion.
The following angles measure the pelvis-to-neck line from vertical in the
forward plane, averaged over 41 evenly spaced samples of each exported cycle.

| Direction | Original mean | First revision | Second posture revision, before mirroring |
| --- | ---: | ---: | ---: |
| Forward | 44.7° | 40.0° | 37.1° |
| Backward | 50.3° | 45.6° | 42.7° |
| Left | 41.4° | 36.8° | 33.8° |
| Right | 32.6° | 28.2° | 25.5° |

TESTED on the original male and female Robert models in OpenMW 0.51 with the
same four movement inputs. Each clip advanced during travel. The forward
profile comparison holds the same camera and 45% stride phase for both shots.
An exported-bank comparison verified identical root and leg tracks, all
movement markers, and all nine previous slow and stationary groups.
[Original and first revision](run/posture_comparison.png) ·
[First revision and current posture](run/posture_comparison_v2.png).

## Relaxed stationary pose

2026-11-21 IMPLEMENTED / TESTED in OpenMW 0.51. The raised left hand now hangs
beside the leading knee, the shoulders sit lower and both hands use the relaxed
fingers from the ordinary unarmed idle. The horizontal position and depth of
the hips and both legs are identical to the previous pose. In the exported KF
the pelvis-to-neck line leans forward 16.9° from vertical, previously 23.9°.
All eight moving groups have identical keys to the earlier bank.

Checked both body models turning from standing to crouch, holding the pose for
seven seconds and starting a slow step. [Female front](idle_relaxed_front.png)
· [Female profile](idle_relaxed_side.png) · [Male profile](idle_relaxed_male_side.png).

## Stationary pose in the normal profile

TESTED on a private copy of a normal-profile save with the ordinary male
Robert body, the active mod list and smooth transitions. The original setup
requested both `idlesneak` and `requiemcrouchidle` 249 times each during a
three-second stationary interval. Sampling the active group alone missed those
restarts. The fixed setup played each once. Native idle continued underneath
the visible pose on all four body groups. Both stops after forward steps and
returning from first person selected the pose once per transition.

These November 20 screenshots show the earlier arm pose. OpenMW captured the
same third-person view after stopping in both runs.
[Before](idle_before.png) · [Fixed](idle_fixed.png).

## Rebuild and verify

Use the existing FBX importer in Blender with `--motion-kind locomotion-set`
to resample a source. Build from the retained imports with
`python tools/build_crouch_walk.py --vanilla /path/to/xbase_anim.kf` in the
project's KF authoring environment. The build writes the common additional
animation bank and [measured clip data](build.json).

TESTED in isolated OpenMW 0.51 with the ordinary Robert models, the real
movement owner and a flat floor. Use the
[walking fixture](../walking_refinement_20261120/native/fixture), select the
male or female plugin and substitute [the crouch probe](player.lua). The data
profile loads the repository KF directly. Start at (0, -1000, 2) on the fixture
floor to leave room for the full sequence. Each run exercises 25 stages,
including slow/fast/slow forward and left, both fast lateral directions,
fast backward movement, diagonals, stationary Run, third/first/third person,
raised fists, sheathing, ordinary Walk, and ordinary forward and backward Run. The
[results](playback.json) check stable group, advancing clock, signed physics
travel, contact phase across gait changes, a single start per stationary
crouch and its uninterrupted loop clock.
With sheathed auto-turn disabled, a separate male Robert run selected the
two unrotated lateral groups and travelled left and right across the floor.
The fixture uses controlled input and gear. It does
not cover slopes, beast rigs, inventory or a full-profile save/load round trip.
The current runs include native lateral footstep event timing as well as
marker checks from the KF. The sounds await audition in normal gameplay.

```sh
python tools/test_crouch_run_landing.py
python tools/test_crouch_walk_native.py --male docs/assets/crouch_walk_20261120/male.log.gz --female docs/assets/crouch_walk_20261120/female.log.gz --output /tmp/crouch-playback.json
```

## Kneeling idle and turns

2026-11-21 DECIDED / IMPLEMENTED / scoped TESTED. The final pose follows the
user's PCA Style 01 reference, with the rear knee out, shin back/in, raised
heel and toes at the floor. The initial sharply folded ankle was rejected and
replaced. The pose uses original Robert limb lengths and a 3.6 s subtle
breathing cycle. The existing crouch presenter plays a finite left/right step
when native heading changes. An authored 45° / 0.70 s step scales with turning
speed. Input remains responsive when starting to move.

![Current kneeling pose in OpenMW](kneeling/idle.png)

![Stationary right turn in OpenMW](kneeling/turn.gif)

The images are actual OpenMW 0.51 captures on the ordinary Robert 0.3 bodies
with a common shirt and pants. A private flat fixture exercises two 90° turns,
a quick 180° turn, forward/lateral/fast Sneak, first person, draw/sheathe and
standing. Both actors remained stationary during turning. Each returned to
one uninterrupted idle. [Playback receipt](kneeling/openmw-check.json),
[male log](kneeling/male.log.gz), [female log](kneeling/female.log.gz).

Offline visible-skin checks verify front/rear foot and knee support on both
raw Robert bodies, rear ankle direction, turn clearance and exact idle
endpoints. A before/after comparison preserves all 16 moving loop variants.
Focused presenter models cover jitter, no per-frame restart, finite completion
and movement/pause/camera/cell/stance/air/water cleanup. Current-save replay,
slopes, sound and visual acceptance in ordinary gameplay await review.

Runtime settings are in `movement.crouchWalkAnimation.turn`. Pose settings are
in `tools/animation_assets/crouch_kneeling_trial.json`, consumed by the existing
crouch build. Third-party download files were inspected read-only. Reference
[Pretty Combat Animations SE](https://www.nexusmods.com/skyrimspecialedition/mods/3761).

## Relaxed arms in kneeling idle

2026-11-21 DECIDED / IMPLEMENTED / scoped TESTED. Following the user's PCA
reference, both elbows move back, the left wrist rests beside the leading leg
and the right behind the hip. The palms face the body. Forearm pronation
preserves the native relaxed wrist. Native finger curl is reduced to 55%.
The same pose is used throughout the stationary stepping clips.

![Arm revision in actual OpenMW](kneeling/hands-comparison.png)

The comparison shows the ordinary female Robert in the same private OpenMW
view. Both original male and female bodies were checked in idle, turns and
return to movement. The main kneeling views and turning GIF above show the
current arm revision. [Playback receipt](kneeling/openmw-check.json).

The exported bank preserves all lower-body/torso samples, markers and all
16 moving loops. The current contact test also verifies inward palms on
both raw body exports. The own authoring profile contains the hand/elbow
positions and finger curl. Gameplay tuning and save state retain their current
format. Normal-terrain and current-save visual review remain pending.
