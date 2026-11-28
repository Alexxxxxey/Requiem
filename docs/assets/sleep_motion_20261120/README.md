# Sleep anatomy, pillow support and transfer frames — 2026-11-20

## Current v5 bearing and raised pillow correction — 2026-11-20

DECIDED / IMPLEMENTED / INSTALLED TRIAL. Bounded offline checks pass; native
visual/art acceptance remains UNTESTED. The user rejects
v4's braced elbow, floating/arched supine body and unsupported raised canopy
pillow. Preserve the two episode-selected source styles and the hammock route.
Extend the existing fitter and model profiles; do not replace Robert or an
external dependency.

- Fit hip, upper back, lower legs and the correctly attached head separately.
  Keep the native Spine-parented thighs from following a lumbar correction.
  Human source body/heads remain unmodified; a small prone hip-lane correction
  belongs to the existing authoring recipe.
- Convert head alignment through the actual animated root frame. The previous
  use of the neutral bind root rotated the requested longitudinal correction
  into a lateral displacement.
- The measured native common canopy01/06 cushion rises9.83 units above the
  mattress. A second support profile (`pillow`) targets its real position and
  sloping surface. `bed_motion` selects it from `bed_surfaces` before the
  existing vertical correction suffix. Positive canopy tiers use the central
  1-unit step to remove the former several-unit rounding gap; ordinary tiers
  remain5 units. RNG and current-save fields stay the same. Measured same-geometry OAAB red canopy variants use the same profile.
- Move the braced palm slightly farther away, lower its elbow pole and retain
  palm support. Prone resting arms keep their mattress contacts during the
  breathing loop; do not switch elbow poles from frame to frame.
- Fit face-interior/edge samples as well as vertices against the convex pillow
  ridge. Preserve fitted source loop knots when packing the bank; a second
  differently timed interpolation can reintroduce bedding penetration. Fine
  Pelvis tiers sample at their actual float32 native clock to stay aligned with
  the cyclic bone tracks; existing tiers retain their timeline slots. Exact
  contact/neutral poses hold for0.02s around synchronization cues so high-clock
  float32 markers do not capture a fractional entry pose as the rest loop.

**TESTED bounded — `checks/v5/`:**

- `contacts.json`:16 female/male × both sides/styles/support profiles,
 49 entry and25 rest samples, no mattress/cushion or inter-leg intersections.
 `contacts-tier58.json`:8 more cases on the real fine positive tier. These
 sample the actual bank's cyclic controllers directly. A second flattened
 interpolation was an invalid contact oracle for a coupled planted pose.
- `rest-support.json`:16 hip/head/lower-leg bearing cases and2 rejected-v4
 controls. The supine back is constrained; the prone chest gap is recorded
 separately. `support.json`:8 transition-support cases; all8 rejected-v2
 controls fail. Positive skin clearance is a geometry check, not a force model.
- `tiers.json`:32 group families on both rigs × all80 positive tiers,
 17 whole-body FK samples each; maximum position difference from the
 unshifted motion is0.053 units. This catches Pelvis/cyclic-bone phase errors
 that a root-height or group-name check misses.
- `continuity.json`:64 entry/rest/rise cases at60Hz. Maximum rest joint step
 is0.073 units/frame. `structure.json`:2278 groups,4556 matching stand endpoints,
 2278 closed loops and198 retained hammock groups per rig; finite normalized
 tracks and stationary animation origin.
- `head-arms.json`, `anatomy.json`: native head attachment/parity, outward
 braced arms, actual-head clearance and native knee/elbow hinges, with legacy
 head/v3-arm negative controls. `lua.log`:3 syntax checks and4 owner fixtures,
 including model selection, current-save and root-transfer cues. `niftest.log`:
 native parser accepts both final bed banks and8 extended stride banks.
- `stride-support.json`:3840 whole-body neutral endpoint comparisons for both
 rigs/four alignment families, all80 positive offsets, both sides and three ray
 ends. Fine support resolves to actual stride groups; the old33 groups, all
 original gait keys/cycles and text clocks are retained exactly. The existing
 stride generator adds64 height-only groups per bank, without regenerating the
 installed gait. `stride-support-build.json` records prior/new hashes; blending
 sidecars and movement/transfer ownership remain unchanged.
- `installed.json`: final SHA256/size and matching installed-bank receipts.
 `canopy-measurements.json`, `canopy-scene.json` and `canopy-native-scene.json`:
 original model measurements and offline fixtures. No source body/model edit.

**Previews on unmodified Robert — offline, not native OpenMW captures:**

- [Supine entry,4.8 seconds](v5_supine_preview/preview.gif).
- [Prone entry,6.4 seconds](v5_prone_preview/preview.gif).
- [Rest on the raised pillow](v5_rest_pose.png).
- [Braced elbow before/after](v5_elbow_compare.png).

The GIF rewinds at its end; that cut is not evidence of a runtime transfer
flash. Extracted preview samples/hashes are in `checks/v5/preview-extraction.json`.
Native art acceptance, the exact reference in the user's screenshot, arbitrary
model/head/outfit/scale combinations and beast appearance remain UNTESTED.
The original Robert body is the review target; beast geometry uses only a
retargeting proxy. Manual room review still comes before circulation audits.

## Historical v4 head and elbow correction — 2026-11-20


DECIDED / IMPLEMENTED / INSTALLED TRIAL. The user rejected v3's backwards head
and inverted elbows in the GIF. These are two distinct defects:

- The offline head was attached by translation to `Bip01 Head`, omitting the
  actual native static `Head` node. Even its neutral standing face pointed
  backwards and its centre sat too low. `head_support_reference.json` now
  records the exact local matrix and NIF hash of `Head` under `Bip01 Head` for
  both native rigs. Assembly and support fitting use that same native transform.
  OpenMW's [NPC body-part mapping](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwrender/npcanimation.cpp#L221)
  selects `Head`; original NIFs supply the matrices. No engine/dependency edit.
- A fixed high world-Z elbow pole passed hinge checks but bent the upper arm
  toward the ceiling while lying back. The bend now prefers its own body side
  and follows the chest frame. A local floor constraint supplies only the
  needed clearance. During the prone roll it blends to the source arm pose.
  Both original rest choices remain, with recalibrated human head/pillow fit.

During entry, pillow clearance can raise the upper back/neck slightly while
retaining head facing. Native clavicles are children of Neck; compensate their
local transforms to keep the shoulders and the already planted hand in place.
The existing bed owner, root transfer, episode choice/persistence, durations,
hammocks and gameplay balance remain unchanged. Source bodies/heads/SDK are
read-only; original Robert is the review body.

**TESTED — bounded evidence in `checks/v4/`:**

- `head-arms.json`: exact static attachment matrices from both original NIFs;
  female/male head skin agrees with native attachment to below1e-10 units;
  four ordinary-bed groups face forward and retain outward elbows while
  lowering. The old translation-only preview fails with16.73-unit vertex error;
  the rejected v3 right elbow crosses inward. These negative controls catch
  defects that the old hinge/head-floor fixtures missed.
- `contacts.json`:32 female/male × bed/ground/highbed/climbbed × side × choice
  cases,49 entry plus25 rest samples each; no mattress or leg intersections.
- `support.json`:8 ordinary-bed support cases pass and all8 v2 negative controls
  fail. `continuity.json`:32 both-rig cases pass. `structure.json`:726 groups,
  1452 matching standing endpoints,726 closed rest loops and198 retained
  hammock groups per rig. `anatomy.json`: corrected actual-head rest clearance
  and anatomical hinges pass. Both banks parse with native `niftest`.
- `rejected-v3-native-head.json` records the newly revealed prone head/mattress
  overlap when the rejected bank is measured through its real attachment.
  Earlier v2/v3 **head-related** passes used the wrong assembly and are invalid
  as native-head clearance evidence. Other historical bounded results are
  retained with their original scope, not promoted to current visual acceptance.
- `installed.json` records guarded old/new hashes. Human head support is now
  recalibrated, so v3's claim of unchanged rest-loop samples does not apply to v4.

**UNTESTED:** current native visual acceptance, every head/outfit/placed bed,
actual beast head/skin appearance, physical force/balance. Native-matrix parity
and a corrected offline view are not a completed in-game visual review.

`headarms_entry_preview/preview.gif` and `headarms_supine_preview/preview.gif`
show exact installed ordinary entry samples with original Robert and the
correctly attached vanilla head. Durations are6.4s /4.8s. Each GIF restarts from
standing at its end; this is not a runtime transfer flash. The preceding preview
folders remain rejected historical evidence. Restart OpenMW to reload the KFs.

## Rejected v3 supported entry — 2026-11-20

USER-REJECTED / head and elbow presentation. The old head-related passes
used an incorrect offline attachment and are invalid as native-head evidence.
Its replacement is the v4 trial described above.

Historical status: DECIDED / IMPLEMENTED / INSTALLED TRIAL. The displayed v2 entry was **rejected**
for floating hips/legs and missing weight transfer. Ordinary-bed entry/rise
now fits the visible bearing body first and solves limbs locally. Feet draw
6 units toward the bed along the floor, then lift separately. The right heel
lands at2.9s and left at3.3s; the left palm holds its mattress point during
lowering. The left heel releases during the prone roll instead of pulling
both knees into the same space. Both choices share this approach; supine
settles at4.8s, prone rolls and settles at6.4s. Rise reverses the same contacts.

The fit uses unmodified original Robert male/female geometry. Clavicle/limb
corrections clear a shoulder without lifting the bearing pelvis; continuous
bend planes avoid near-straight knee/elbow flips. All art settings extend
`tools/animation_assets/furniture_study/sleep_variants_v1.json` and the existing
builder. Source rest loops, non-bed routes, episode RNG/persistence, hammock
rules, transfer-frame fix and gameplay balance remain unchanged. Third-party
code, SDK and installed bodies were not edited.

**TESTED — bounded offline/native-parser checks:**

- `checks/v3/support.json`:8 candidate cases pass (female/male × south/north
  × both choices); all8 matching rejected-bank cases fail. Real skin contacts
  on the finite mattress or floor stay in a2-unit band, with at least two nearby
  vertices. This band accounts for mesh density and interpolation, not force
  simulation. Maximum observed gap is1.912 units. The planted palm gap is
  0.616–0.637 units with horizontal drift below0.00002 units; heel gaps during
  their planted phase are0.589–0.624 units. Floor ankle-height drift is below
  0.192 units, with small horizontal floor repositioning allowed.
- `checks/v3/contacts.json`:8 Robert cases,49 entry plus25 loop samples each;
  no mattress or left/right leg intersections.
- `checks/v3/continuity.json`:32 cases across both native rigs; maximum joint
  step6.217 units at60Hz and velocity change2.771 units/frame. These are
  continuity bounds, not artistic acceptance.
- `checks/v3/structure.json`:726 groups per rig,1452 matching standing endpoints,
  726 closed loops and198 retained hammock groups per rig.
- `checks/v3/unchanged.json`:22 base groups,374 samples per rig; rest loops and
  complete non-bed trajectories match v2 with zero position difference.
- `checks/v3/anatomy.json`, `niftest.log`: actual-head pillow bounds, elbow/knee
  hinge checks and both native banks parse. `installed.json` records guarded
  previous/current hashes. Prior v2 native transfer tests remain historical.

**UNTESTED:** v3 native visual acceptance, physical load/balance, all heads,
outfits and placed bed variants, actual beast appearance. The beast rig has
joint/structure coverage, not a Robert-body visual certification. No full
room/circulation audit was started; manual art review remains first.

`support_entry_preview/preview.gif` (6.4s) and
`support_supine_preview/preview.gif` (4.8s, overhead) show exact ordinary-bed
entry samples from the installed bank on original Robert outside the game.
Each GIF resets to standing at its end; that reset is not a runtime transfer.
The older `entry_preview/` and `supine_preview/` below are rejected v2 evidence.
Full OpenMW restart is required to reload the new KF files.

## Historical v2 anatomy and transfer work

IMPLEMENTED / INSTALLED REVISED TRIAL. The previous narrower motion was **rejected by the
user** for unnatural elbows/knees, unsupported head placement and an entry
flash. Its earlier passing fixtures were not visual acceptance. New final
checks are under `checks/v2`; old checks below `checks/` describe the superseded
trial and must not be presented as acceptance of this replacement.

## Motion and ownership

The supplied `Sleeping Idle.fbx` / `Laying Sleeping.fbx` remain read-only source
sleep loops,6.866667s /1.7s. The existing PLAYER/NPC bed owner still chooses
50/50 once per use/night, retains that choice through current save/load and
reentry, and rerolls for a new episode. Hammock/high/climb motions remain as
before and never roll.

Ordinary-bed entry/rise now uses coherent offline full-body transition sources.
The supine transition is4.8s. The prone transition is6.4s: sit, lie back, then
roll onto the stomach. Original Robert vertices/weights are unchanged. Native
elbow/knee flexion uses its anatomical axis; fixed-length limb fitting uses a
continuous bend plane. It does not place independent swings on the upper and
lower limb. The measured kneeling/climbing paths remain their own authoring
references, with the same anatomical correction and supported sleep goal.
No new runtime animation owner or third-party dependency patch is introduced.

The tested common bed03 has a **painted flat pillow**, not raised geometry.
`head_support_reference.json` retains actual vanilla female/male head geometry
and source hashes for offline attachment to ordinary Robert. Pillow X bounds
are measured from its UV region and bed-owner anchor. Authoring also cancels
the1-unit native ground lift after standing: the native common-bed fixture
settles at bedZ+21.38 above collisionZ20.38; the painted mattress isZ20.28.
Tests represent that ground lift explicitly, without changing the standing
endpoint. The extra0.10-model-unit collision/visible difference is retained.
This does not certify every head replacement or raised/placed pillow.

The deferred cue used to select a future-root pose **one frame before** the
physical collision move. Both BED consumers now freeze relative to the current
root on that frame, change compensation on the commit update, and track the
actual root through settling. Chairs keep their prior owner. The central rise
watchdog is8s so the6.4s reversed transition is not cut short.

## Evidence and limits

- `checks/v2/native_transfer.json`, the retained standing-reference JSON and
  paired native logs: eight zero-blend cue/commit boundaries. The old102–104-unit
  displacement becomes less than1.01 units. This reconstructs actual recorded
  native root/group/time frames; subsequent blended walking is excluded.
- `checks/v2/native_playback.log`: four actual OpenMW0.51 NPC cycles using the
  ordinary Robert ESP: female Brara/male Alvis × both forced variants, through
  approach, entry, sleep, rise and release to the floor. RNG/persistence are
  exercised separately by the Lua models.
- `checks/v2/structure.json`: both rigs, all726 groups,33 support offsets,
  standing origins, loop seams and retained hammock families.
- `checks/v2/continuity.json`:60Hz joint motion, including fingers/toes, both
  directions/styles and bed/ground/highbed/climbbed on both rigs.
- `checks/v2/anatomy.json`: ordinary-bed anatomical hinge direction and actual
  female/male vanilla head support above the authoring mattress plane.
- `checks/v2/female_contacts.json`:49 entry poses plus25 loop poses for all16
  family/side/style cases on ordinary female Robert. `male_contacts.json`
  covers the four ordinary-bed cases on male Robert. These use actual skin
  triangles and the measured common-bed mattress fixture, not every placed bed.
- `checks/v2/mount_blend.log`: blending an identical pose preserves joints and
  bend direction on both native rigs; a retained reversed-plane regression control inverts them.
- `checks/v2/lua_checks.log`: eleven PLAYER/NPC furniture consumers, including
  current-choice persistence, cue/commit ordering and load/admission behavior.

Offline previews are labelled as offline, use ordinary Robert with a separately
attached vanilla head, and are **not game footage**. Final UI inspection was
blocked by the locked Mac. User visual acceptance, the full PLAYER camera/rest
menu, native beast appearance, every outfit/head/placed mattress/bunk and raised
pillow remain **UNTESTED**. A native playback pass is not art acceptance. The
beast authoring skin is a labelled Robert proxy on the native bind.

TESTED / bounded final: all listed model/structure/continuity/contact checks
pass; both installed banks parse with native `niftest`. Ordinary-bed groups
are byte-identical to the groups in the successful native/contact run;
`native_pose_identity.json` records that comparison. `installed.json` records
the guarded replacement hashes. These passes do not override the visual limits
above. `entry_preview/preview.gif` and `supine_preview/preview.gif` show the
revised ordinary-bed entries on unmodified Robert, outside the game.

## Reproduction

See `docs/DEVELOPMENT.md`, “Sleep anatomy, pillow support and transfer frames”.
`bed_sleep_study.py --prepare` fits fixed imported/generated exports; it does
not rerun diffusion. Each `transition/` directory retains its constraints,
source motion and SDK receipt. `mount_reference/` retains measured source paths
and hashes of the previous installed bank. The source trial itself was not
visually accepted. `build_bed_animation.py --baseline` still reconstructs the
original baseline; default build assembles the revised bank from the current
recipe. No runtime test fixture is registered in production. Full restart is
required to load changed KF files. No archive, commit, source FBX, installed
body, SDK or external mod is changed by the authoring workflow.
