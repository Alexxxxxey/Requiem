# Backward and diagonal Jog trial — 2026-11-20

CURRENT USER-ACCEPTED PRESENTATION: all four custom diagonal Jog groups stay disabled via
`movement.directionalRunAnimation.diagonalsEnabled=false`. Straight Jog Backward,
Slow Run/Fast Sprint and the lifecycle fixes remain. Assets and historical
enabled evidence below are retained. [Disabled-config model checks](checks/no_diagonal_comparison.txt)
pass. User confirms “отлично мне так больше нравится”; retain this presentation.
Exact native test coverage and the separate inventory/standing issue are not
established by that visual preference. No further runtime/config change.

IMPLEMENTED / INSTALLED TRIAL, NOT FINAL. The user's three downloaded Mixamo
FBX now supply five custom PLAYER groups on the original, unmodified Robert
rig. No sex-specific set, body edit, Kimodo inference or external runtime
dependency is introduced. Full OpenMW restart loads the new bank.

Current runtime additionally prohibits backward/rear-diagonal Sprint and fixes
directional switching/standing cleanup. The original evidence below is retained;
the [later lifecycle fix and its exact limits](lifecycle_fix/README.md) supersede
the original per-frame motion-witness/stop behavior. KF and config bytes remain
unchanged by that fix.

| Motion | Source | Native group | Cycle at source speed |
|---|---|---|---|
| Backward | Jog Backward | requiemjogback | 0.8s |
| Forward left/right | Jog Forward Diagonal, mirrored | requiemjogforwardleft/right | 0.833333s |
| Back left/right | Jog Backward Diagonal, mirrored | requiemjogbackleft/right | 0.733333s |

Forward ordinary Run keeps the accepted Slow Run. Forward Sprint, including
diagonals and its braking tail, keeps Fast Run. Running jump, gameplay speeds,
backward penalty, acceleration, payment, input and NPC direction presentation
are unchanged. Source cadence is scaled to existing Run speed, rather than
changing gameplay speed to fit each new source.

## Selection and native turn

The existing `movement.lua` owns selection through its existing
`sprint_animation.lua` presenter. Custom groups inherit native priority/mask;
backward can retain the armed lower-body lane. No new script registration,
state schema, input owner or native direction-group replacement is needed.

Diagonal trial selection is limited to sheathed/unarmed ordinary Run near45°,
with side/forward ratio0.85–1.18 and0.16s of matching observed local motion.
The settle witness avoids activating during a pending native turn or against
a wall. Other angles, armed diagonals, side-only Run and first person retain
native presentation. First-person→third-person recovery restores the correct
forward/backward prefix and full-body mask.

The current profile has native `turn to movement direction=true`, as does the
private fixture. OpenMW0.51 rotates Root, Spine1 and Head separately; direct
diagonal FBX playback would apply that turn twice. The authored KF inverses
the steady unarmed yaw while preserving native-axis root travel. No engine,
settings or external dependency is patched. The developer flag
`movement.directionalRunAnimation.nativeTurnToMovement` records this assumption.
Armed diagonal compensation is not implemented in this trial.

Primary implementation references:
[CharacterController](https://raw.githubusercontent.com/OpenMW/openmw/openmw-0.51.0/apps/openmw/mwmechanics/character.cpp),
[Animation](https://raw.githubusercontent.com/OpenMW/openmw/openmw-0.51.0/apps/openmw/mwrender/animation.cpp),
[RotateController](https://raw.githubusercontent.com/OpenMW/openmw/openmw-0.51.0/apps/openmw/mwrender/rotatecontroller.cpp),
[native setting](https://openmw.readthedocs.io/en/openmw-0.51.0/reference/modding/settings/game.html#turn-to-movement-direction).

## Authoring and exact inputs

Central art profile: `tools/animation_assets/directional_run_trial.json`.
Runtime selection/velocities/footfall phase offsets:
`movement.directionalRunAnimation` in `scripts/Requiem/balance_config.lua`.
Native velocities in units/s: back186.725900; forward left/right214.007372/
214.012991; back right/left179.958286/179.962980. Existing gameplay balance
values are preserved.

The shared Mixamo importer supplies `motion.npz`, `skeleton.json` and an import
receipt under each source directory. `tools/build_directional_run.py` reuses
the shared KF builder, mirrors joints/rotations, counteracts native turn and
composes the five custom groups. Source FBX and Robert NIFs remain read-only.
The shared builder's opt-in4°clavicle pass now supports cycles without native
entrance/exit tails. Existing Slow/Fast/furniture defaults remain deterministic.

Both forward diagonals use leg-lane offset0.5 and knee-pole offset2.0 native
units after the initial Robert transfer reproduced shin intersections. Other
directions retain source leg placement. [Initial negative evidence](initial_skin.json)
and [final241-phase-per-body checks](validation.json) are retained.

The `native/*/source_pose.kf` files show the expected **post-engine steady pose**;
`clip.kf` contains the inverse turn needed by actual OpenMW. The composed bank
is installed at `Animations/xbase_anim/zz_requiem_directional_run.kf`.
Installed SHA256:
`8624e1c22482d9e42cf6cff9352f471b187cc0f2d2bf1c0064366aa2f66397d3`.
[Build receipt](build_receipt.json) and [all source/preserved-bank hashes](hashes.json).

## Verification and native evidence

TESTED: installed deterministic bytes, five groups, signed native-axis travel,
finite normalized/closed tracks; independent forward-engine FK restores source
pose within0.002 units/matrix error, while omitted-yaw negative controls fail.
All five directions have241 leg-skin phases on each original male/female
Robert with zero intersections. Runtime velocities/groups match authoring.
Accepted Slow/Fast/jump and `Requiem.omwscripts` hashes remain exact.

Three Lua syntax checks and ten model suites pass: directional presenter,
Sprint, running jump, movement ramp, backward Run, ordinary Run, running power
burst, levitation, jump/Slowfall and alcohol falls. Cases include phase/clock,
stable loops, actual-motion gating, weapon masks, Fast/tail priority, veto
recovery, camera, jump/pause and current-version reset/load cleanup. Shared
shoulder/ground/V4/jump/furniture authoring regressions and OpenMW KF parser
pass. [Retained check logs](checks/).

PARTIAL native TESTED in OpenMW0.51: private flat floor, original female Robert
Dark Elf PLAYER with native head/underwear and actual Requiem movement/presenter.
All five directions select correctly with advancing source clocks and signed
travel; Fast straight/diagonal/tail, backward FP→TP, armed-diagonal fallback
and stop/idle pass. Final run has no Lua errors.
[Native validator result](native_validation/validation.json),
[bounded auto-run log and manual-stage markers](native_validation/probe.log).
Private wrapper/interface scripts, floor addon and configuration are retained
beside them. Earlier wrapper/logging failures and an unbounded manual walk off
the test floor were corrected before the retained clean final run.

Native F12 screenshots, saved and manually inspected:
[forward left](native_validation/forward_left.png),
[forward right](native_validation/forward_right.png),
[back left](native_validation/back_left.png),
[back right](native_validation/back_right.png),
[backward](native_validation/back.png).

Offline previews on raw original male Robert, without head/equipment, show
the uncompensated source pose as it should appear after steady native turn.
They are **not game footage**:
[backward GIF](preview/back/preview.gif),
[forward diagonal GIF](preview/forwardLeft/preview.gif),
[back diagonal GIF](preview/backRight/preview.gif).
Render receipts and contact sheets are alongside each GIF.

## Limits and rollback

UNTESTED: user appearance acceptance, full profile/payment and native
current-save replay, native male/other races/gear/terrain, continuous foot
planting/sliding and every cross-action transition. The private sprint input/
resource interface isolates playback; it does not prove payment integration.
Actual native stills do not certify continuous contacts. The original-body
test does not certify other concurrent body-replacer art.

Disable `movement.directionalRunAnimation.enabled` and restart OpenMW to
return those directions to native presentation while retaining accepted Slow
Run, Fast Sprint and forward jump. No legacy migration, dependency edit,
localization string, new save format, commit or ZIP was made.

Commands are in [DEVELOPMENT](../../DEVELOPMENT.md#directional-jog-authoring-and-trial--2026-11-20).
