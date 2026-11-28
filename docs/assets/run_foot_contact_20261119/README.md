# Shared Slow Run foot support — 2026-11-19

Later, [the shoulder V1 trial](../run_shoulders_20261119/relaxed_v1/README.md)
changes only clavicle rotations; its installed KF retains this accepted root,
leg/foot and ground-height data exactly. Hashes below identify the historical
height-only candidate, not the later shoulder resource.

IMPLEMENTED / INSTALLED TRIAL, TEST / NOT FINAL. First incremental change to
foot placement, following the user's choice to preserve Slow Run stride and
cadence and improve the common locomotion base. Original Robert bodies only.

[Before/after loop comparison](comparison.gif) shows male above, female below;
before on the left, candidate on the right. Offline skinning of the actual
KF and original weights,48 synchronized phases; not game footage. The visible
reference floor is Z0 (`review_scene.json`).

The old virtual toe helper extends past the actual mesh. Its grounding leaves
the lowest real sole2.46432 native units above the reference floor. The new
profile measures actual weighted foot geometry and lowers only visual root Z.
It keeps all non-root channels, root rotation/XY, source poses, footstep/sound
times,22/30s cycle,180.035226-unit stride and245.502581 neutral Run speed.
The transition correction is limited by existing clearance; it does not deepen
old entrance/exit penetrations. No foot roll, knee-path or continuous planted-
foot/sliding improvement is claimed.

`before_run.kf` SHA256: `8560edd73bee98724b4fa2e5c4e9ed70acd83c89a186f980e00be8e30c55a859`.
`candidate.kf` / installed shared Run SHA256: `4e88dd4b654c40c84d606e07fc918ef0c1b2041abf1afa394d32417908f89a9c`.
`candidate.json` records the source/build/profile. `task_validation.json`
contains all preserved runtime/source hashes and the bounded test inventory.

TESTED offline: deterministic candidate; exact pose/XY/marker preservation;
241 loop and601 full-clip sole samples per original body; transition
non-regression. See `validation.json`. Existing Run/Fast/historical V4/jump
checks, original Slow/furniture byte identity, actual Sprint/jump Lua owner
models and OpenMW KF parsing pass; compact logs are retained here. Shared
male/female leg-skin baseline: [audit](../run_baseline_robert_20261119/README.md).

USER NATIVE VISUAL ACCEPTANCE: “в игре визуально выглядит норм”. Retain the
installed candidate as the accepted height baseline. Exact sex/equipment/
terrain/transition coverage is unspecified; instrumented native contacts are
still UNTESTED. [Read-only follow-up](stance_review.json) samples both feet at
241 phases on each original Robert body. Near-floor material surface velocity
is diagnostic; foot rotation, moving support patches, weighted deformation and
the native scene must be considered before calling it visible sliding. That
review installs no further pose or resource change.

KNOWN ISSUE: original native entrance/exit already contain below-floor foot
poses (about−3.6835 units minimum in this raw reference); these remain.
Sprint/forward jump, registration,
runtime Lua, gameplay balance, bodies/dependencies and save schema are unchanged.
No female runtime pack, migration, commit or archive is added.

Authoring profile: `tools/animation_assets/mixamo_slow_run_ground_contact.json`.
Build through the existing `tools/build_kimodo_run_animation.py` with
`--trial docs/assets/mixamo_slow_run_20261119 --profile` pointing to that file
and `--vanilla` pointing to the read-only original `xbase_anim.kf`. Verify with
`tools/test_run_foot_contact.py VANILLA_KF`; the general Run checker follows
the active selector. Ground-transition authoring values are centralized in
the profile:240 samples/s and0.25 native-unit clearance.

To undo only this trial: copy `before_run.kf` over
`Animations/xbase_anim/zz_requiem_kimodo_run.kf`; set the active selector's
`artProfile` back to `tools/animation_assets/mixamo_slow_run_trial.json` and
its source label to `Mixamo Slow Run`. Restart OpenMW. Do not restore the
rejected female pack or change Sprint/jump/balance.
