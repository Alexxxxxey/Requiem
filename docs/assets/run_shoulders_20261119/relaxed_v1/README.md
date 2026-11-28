# Relaxed Run/Sprint shoulders V1 — 2026-11-19

DECIDED / IMPLEMENTED / INSTALLED TRIAL, TEST / NOT FINAL. User approves the
small shoulder correction after the [read-only review](../README.md).

USER VISUAL FEEDBACK after installation: “по моему бег стал лучше”. Ordinary
Run looks better to the user; Sprint and exact head/equipment/terrain/transition
coverage remain unspecified. This is not an instrumented native contact test.

- [Run before/after](run_comparison.gif), [still](run_comparison.png).
- [Sprint before/after](sprint_comparison.gif), [still](sprint_comparison.png).

Before is left, V1 right; front above, back below. Actual original-male Robert
skin and KF, same clock within each pair; cropped upper-body offline renders,
not game footage. This raw body has no head/equipment. Original source timing
is retained separately for Run and Sprint. Per-view receipts pin the resources.

Both clavicles are lowered4°in each pose's torso frame. The correction is
small: actual shoulder joints drop about0.649 native units. Source asymmetry,
body sway and arm swing in each shoulder frame remain. The existing builder's
opt-in final pass changes only the two clavicle rotation tracks. Smoothstep
fades through the existing entrance/exit preserve native endpoints. Root,
legs/accepted Run ground height, torso/neck, every descendant local arm/finger
track, sound/marker text and timing, controller periods are exact before/after.

| Installed resource | SHA256 |
| --- | --- |
| Run | `cc4931d49616d89919dbfb557d361d0349db90cfe13188aa0cf278db8250e729` |
| Sprint | `62c3f583dda76be6a77cb0d06c678d161f1b0e866586807b8cc41517e2aff796` |

`run.json`/`sprint.json` contain the build recipes; `installation.json` records
the current hashes and preserved jump/registration. The existing active
authoring selector points to `mixamo_slow_run_relaxed_shoulders.json` and
records `mixamo_fast_run_relaxed_shoulders.json` under its Sprint key; each
profile centralizes4°. Ordinary source cadence22/30s and245.502581 units/s,
Sprint16/30s and443.841554 units/s, stride lengths and all gameplay/balance,
runtime Lua, priority/mask, registration, RU/EN and save behavior are unchanged.
No body/dependency/source changes, female pack, migration, commit or ZIP.

TESTED offline: deterministic candidates; disabling the pass reproduces exact
before bytes; only two KF data blocks/rotation tracks change; native endpoints,
closed loops, finite normalized quaternions, original markers/controllers.
Actual FK samples241 loop phases plus entrance/exit: depression stays within
0.000081°of4°, relative arm motion and feet/root/torso/neck stay fixed. Both
original Robert bodies at12 phases/clip have zero hand/forearm-chest triangle
intersections before and after. `validation.json` provides details. This is
sampled geometry, not continuous whole-body or native contact certification.

Run/Sprint general checks retain strict source-direction thresholds on the
unrelaxed reference, then the separate posture contract verifies the intended
correction. Source cadence/velocity, original leg skin, ground baseline, V4,
forward jump and original Slow/Fast/furniture consumers pass; compact logs are
retained here. Native OpenMW parses both KFs. Beyond the ordinary-Run user
feedback above, full-head/equipped and Sprint/cross-action coverage are UNTESTED. Old native entrance/exit foot
penetrations remain unchanged. Fully restart OpenMW for the user's review.

```sh
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/test_run_shoulders.py /private/tmp/requiem-run-width-20261119/source/xbase_anim.kf
```

Rebuild with the existing `build_kimodo_run_animation.py`, the respective source
directory and the relaxed profile; default authoring selects Run. Its existing
`selected_trial('sprint')` API reads the Sprint pair; explicit CLI
`--trial docs/assets/mixamo_fast_run_20261119 --profile tools/animation_assets/mixamo_fast_run_relaxed_shoulders.json`
rebuilds Sprint.

To undo only V1, restore `before_run.kf` and `before_sprint.kf` to their installed
paths and copy `rollback_active_run_trial.json` back over
`tools/animation_assets/active_run_trial.json`. Restart OpenMW. Original
selector snapshot and per-clip profiles are also retained here; the rollback
selector records the original Sprint profile for the current authoring API.
Keep the accepted ground correction,
prior Sprint/forward-jump lifecycle fixes, body sources and gameplay speeds.
