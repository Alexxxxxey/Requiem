# Full standing and walking turns — 2026-11-21

Current moving-turn correction and ordinary Run family:
[centered Walk / separate Run / Sprint](../turn_refinement/README.md).
The recordings below retain the earlier trial, before the reported hip sweep
was removed.

DECIDED / IMPLEMENTED / scoped TESTED. The user approves using Right Turn
and its reflection for standing turns, and Walking Turn 180 for walk reversals.
The additionally supplied Left Turn remains a read-only reference: its shorter
123° motion does not form a matching half-turn pair. Sources and hashes are
retained in the [source review](../turn_source_review/README.md).

## Installed behavior

The existing crouch/movement presenter owns these finite clips. Rapid native
heading changes start after 20° at 400°/s, allowing the body to keep its prior
heading while the camera turns freely. Full standing half-turns take the
source's 1.633 s and walking half-turns 1.00 s. Partial fast arcs finish at a
matching source heading. Slow arcs retain native footwork. Standing starts
and movement, or walking starts and stops/Run, remain separate interruptible
states. The existing kneeling pose, turns and moving Sneak loops remain active.

Only the visible body lags the camera. Neither native actor heading, camera
mode, input axes nor position is written by the presenter. Root-yaw variants
at 5° intervals compensate the observed native yaw; changing variants retains
the exact current source phase. Maximum quantization error is 2.5°. One root
owns the full authored turn before blending to idle, preventing the earlier
independent root/pelvis blend from choosing a duplicate 360° path.

The public phase/playback options are documented by
[OpenMW 0.51 animation API](https://openmw.readthedocs.io/en/openmw-0.51.0/reference/lua-scripting/openmw_animation.html).
The per-bank [blending rules](https://openmw.readthedocs.io/en/openmw-0.51.0/reference/modding/animation-blending.html)
use an 0.08 s entrance and zero blending between heading variants; ordinary
native blending owns the return to the native gait in another bank.

The walking plant targets 40% walking speed for 0.30 s and recovers to full
speed by 0.80 s; it never writes input axes or prevents a new action. Separate
male native/female installed Walk exit phases are selected from actual foot
poses. Surface support is fitted at 240 Hz on both original Robert meshes.
The bank adds no collision-root travel. Physics and native movement smoothing
retain actual travel; exact manual walk-turn contact feel remains to be reviewed.

At the user's additional request, ordinary Sprint now requires Run mode.
The custom Sprint binding and optional built-in Run binding cannot promote
Walk. The existing Charge override, Sprint top speed, costs and backward gate
are retained. No new game strings, registration, save schema or migration.

## Native recordings

Original Robert 0.3, male left/female right, common shirt and pants. These
GIFs are actual private OpenMW 0.51 captures, with elapsed-time frame delays.
The fixture uses a flat floor and a fixed external review camera; the recording
rate is lower than the game frame rate.

![Standing](standing.gif)

![Walking](walking.gif)

[Native checks and bank hash](openmw-check.json). Compressed raw logs are
retained for both bodies. Heading ranges are reconstructed from native actor
yaw/clip clocks and the loaded KF hip line, not a native mesh readback. Each
half-turn traversed one source clock, returned to matching Idle/Walk and stayed
below a 190° reconstructed heading range. Continuous turning started the clip
once, then released it. Stationary collision-root XY displacement stayed under
0.02 units. Slow arcs and first person excluded the source clips; starting Run
interrupted them. The accepted kneeling idle/turn still ran.

Real native inventory pause released the source turn to idle. Both bodies
reported `Sprint=false` throughout Walk with the Sprint button held,
`Sprint=true` during Run with the same button, and `Sprint=false` after
returning to Walk. Walk-turn playback also ran with Sprint held and Run off.

TESTED: scoped Lua syntax/models, actual bank clocks and all heading variants,
monotonic source 180° exits, both raw Robert foot surfaces, niftest and prior
clip preservation. Models additionally cover view/action/cell/ground/water/
jump interruptions, pause, missing clip/veto and rearming. The downloaded
FBXs and external mods were not modified. The standard game profile/save was
not loaded or changed.

Initial failures are retained in the receipt: private app plugin paths after
copying, root/pelvis 360° exit blending and interpolated foot dips in the first
30 Hz support fit. Final checks and both native runs followed their fixes.

UNTESTED: normal terrain/slopes, current-save replay, manual entry/exit foot
feel and user acceptance of the duration/body lag and walking slowdown.

## Rebuild and checks

`tools/build_crouch_walk.py --vanilla /path/to/xbase_anim.kf` extends the same
bank using `tools/animation_assets/full_turns.json`, reads heading resolution
from `balance_config.lua`, and generates `scripts/Requiem/source_turn_data.lua`.
Runtime trigger/plant values are in `movement.crouchWalkAnimation.sourceTurn`.
Run `tools/test_source_turn.py` and the Lua tests `test_source_turn`,
`test_crouch_idle_turn`, `test_backward_run`, `test_chargen_gameplay_progress`,
`test_sprint_animation`, `test_directional_run_animation`,
`test_running_jump_animation`, `test_movement_ramp`. Regeneration requires
NumPy/SciPy; game playback requires only the installed Lua/KF/YAML.

Restart OpenMW, sheathe equipment, switch to third person and turn sharply
about 180° from rest, then while walking. Assess both directions, returning
to motion and the walking plant. User acceptance remains pending.
