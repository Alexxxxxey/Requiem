# Female Basic Locomotion Pack — 2026-11-19

REVERTED BY USER / OFFLINE ONLY / NOT INSTALLED. The user rejected this
trial and requested the previous animations. The female runtime KF was moved
to `female_locomotion.kf` in this documentation directory; the builder/profile
now output only this offline candidate. Female-specific jump routing and
Sprint phase tuning were removed. Current runtime is Slow Run, Fast Run and
the previous forward running jump for both sexes; other movements/jumps use
their original pre-pack native sources. Body/physics/speeds and source FBX
files are unchanged. Four runtime-resource/registration hashes match the
pre-trial baseline; nine scoped suites pass. Native rollback recheck is
UNTESTED and requires a complete OpenMW restart.
[Rollback evidence](validation/rollback_validation.json).

The remainder records the rejected trial and its historical validation,
not current installed behavior.

DECIDED / IMPLEMENTED / INSTALLED TRIAL, TEST / NOT FINAL. User requests the
local Female Basic Locomotion Pack for women. All source FBX files stay
read-only; their receipts/hashes are inventoried. Erika Archer is a source
character mesh and is not installed. The reference body is original Robert,
pinned SHA2562aca01bf…, not the optional Fit body or a mesh from this pack.

## Historical trial mapping

| Source | Native group | Source duration |
|---|---|---:|
| idle.fbx | idle | 248/30s |
| walking.fbx | walkforward | 29/30s |
| running.fbx | runforward | 21/30s |
| left/right strafe walk.fbx | walkleft / walkright | 28/30s |
| left/right strafe.fbx | runleft / runright | 20/30s |
| left/right turn (2).fbx | turnleft / turnright | 34/30s |
| jump.fbx | requiemfemalejump; derived native jump | source indices17–46 |

The turn files without `(2)` contain a baked90-degree turn. They are audited
but excluded: native rotation already supplies the turn. The selected `(2)`
files step in place without adding a second body rotation. There is no
backward/sneak/swim/Sprint-specific source in this folder; existing sources
continue to supply those motions.

The existing sampler accepts `--motion-kind locomotion-set` so idle, lateral
and turning sources are not incorrectly required to travel forward. The
shared Robert retarget builder handles cyclic two-axis root travel, removes
linear travel before closing pelvis sway and zeros stationary root XY.
`build_female_locomotion_pack.py` composes the resulting groups; it does not
copy/fork retarget math. Numeric authoring choices are centralized in
`tools/animation_assets/female_locomotion_pack.json`.

Original uncorrected running/strafe sources intersected Robert's thicker leg
skin. Five clips use a2-unit anatomical outward ankle offset and6-unit outward
knee-pole bias in the existing fixed-length leg solver. This uses the pelvis's
lateral direction, not world X, so sideways motion is handled correctly.
Bone lengths, body geometry, source root stride distance and timing stay.
No reach clamp was needed. The final independent skin checks use2410 poses
and exact triangle SAT, not merely overlapping projections. No leg-surface
intersections remain at these samples.

## Runtime and scope

The only new runtime KF is
`Animations/xbase_anim_female/zz_requiem_female_locomotion.kf`.
OpenMW loads this bank for female non-beast NPCs/player, above the shared
humanoid bank. Male, Argonian/Khajiit and first-person banks are untouched.
This selection follows the engine's [per-group animation support](https://openmw.readthedocs.io/en/stable/reference/modding/extended.html)
and [0.51 NPC source loading](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwrender/npcanimation.cpp#L418).
Beast women need their own anatomy-specific trial and are deliberately not
redirected to a human skeleton. Custom NPC animations can retain native
higher resource precedence.

The existing PLAYER movement owner selects `requiemfemalejump` for confirmed
female humanoid jumps, including standing/walking/forward Run/Sprint; male
and beast eligibility remains the previous forward Run/Sprint rule. It uses
the same jump presenter/witness/lifecycle, not a second controller. The native
Jump group remains active; the derived NPC/native jump has a held apex loop
and finite recovery. Physics, input, jump charge/costs and fall damage are
unchanged in code/config. Actual contact selects landing. First-person body
resources remain absent and camera recovery uses the existing safe path.

Sprint retains Fast Run. Its female transition offset is−0.001488095238095233
(Fast left contact19/32 minus female Run left contact(5/12)/(7/10)); male
−5/96 remains. No gameplay movement multiplier changes. Female walk/run KF
root velocities are131.498422 /295.732955 native units/s. Engine playback
scales their source cadence to actual movement speed; do not claim original
source timing in game while preserving a different gameplay speed. The
native neutral PLAYER still measures Walk130, Run245.502594 and Sprint443.84.

No new script registration, actor/NPC records, body meshes, persistent save
fields or external dependency changes. Existing transient presenters clean
up current-version load/inactivity. No migration, commit or distribution ZIP.

## Verification

`validation/validation.json` records4537 PLAYER and4516 NPC native samples,
zero Lua errors. Both female and male NPCs show idle/walk/run with advancing
clocks; the female-only group exists only on the female NPC. PLAYER idle,
walk, Run, both turns, standing/run/Sprint jump, landing/Run/Sprint recovery
and midair perspective switch PASS. First-person samples contain no female
body jump. The initial resource-readiness sample precedes Player bank load;
subsequent samples verify the bank. `native_idle.png` is actual game output.

Turn-to-movement behavior selected forward groups during raw side input.
Distinct strafe clips are installed and pass KF/FK/skin checks; their combat-
stance native visual acceptance remains UNTESTED. The private fixture uses
original Robert female Dunmer plus female Ranis/male Caius clones, synthetic
input/readiness/Fatigue boundaries. Fatigue refill is intentionally synthetic:
its jump heights are not gameplay calibration evidence. The full Requiem
profile, equipment/guard/casting/furniture transitions, slopes/stairs, native
current-version save/load and subjective visual acceptance remain UNTESTED.

Nine scoped Lua suites pass, including actual male/female/beast parent
routing and actual female group/phase in the existing presenters. Deterministic
bank, finite normalized channels, closed loop poses, held native Jump loop,
constant native leg lengths, signed travel and241 poses per source pass.
Slow/Fast/historical Kimodo/running-jump deterministic/geometry regressions
pass; two concurrent offline furniture sources rebuild byte-for-byte.
Niftest/registration checks pass. Shared male Run/Sprint/jump KF and
Requiem.omwscripts hashes are unchanged. Sources and tests are retained here.

`preview_run/preview.gif` compares normalized source cycle phases on original
Robert (left current Run, right female pack). This is an OFFLINE pose preview,
not native gameplay or a comparison of real-time gameplay cadence. Source
FBX meshes are not used. The private native fixture is not game bootstrap.
