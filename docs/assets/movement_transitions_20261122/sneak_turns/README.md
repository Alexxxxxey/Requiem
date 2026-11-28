# Alternating recovery and moving Sneak turns — 2026-11-22

The moving-Sneak choreography below is superseded by the
[gait-continuous refinement](../sneak_turn_flow/README.md). Alternating-turn
completion and quiet-input rearm remain current.

IMPLEMENTED / scoped TESTED. Alternating yaw could prevent a turn's early
finish until OpenMW naturally disabled the finite group. Walk/Run then kept
their logical gait without a fresh visible animation event. The existing
owner now restores that captured loop and keeps the quiet-input rearm guard.
The baseline native log reproduces idle in both Walk and Run. Sprint stayed
live in that sequence and also passes a finite-expiry model; its runtime is
unchanged.

New distinct left/right forward-moving Sneak turns use the same owner and
phase-preserving heading bins. Slow takes1.15s, fast0.80s. Common planted
choreography fits the accepted gait's torso/arms over a low two-foot stance,
steps sequentially and resumes its slow/fast loop at a fitted phase. Idle on
one knee, prior gait clips and all420 previous groups remain preserved.

- [Slow Sneak turn — native, both ordinary Robert bodies](slow.gif)
- [Fast Sneak turn — native, both ordinary Robert bodies](fast.gif)
- [Slow contact sheet](slow-contact.png) · [Fast contact sheet](fast-contact.png)
- [Native cases, hashes and scope](openmw-check.json)
- [Full bank geometry and420 preserved groups](geometry-check.json)
- [Both Robert bodies: low stance, skin and planted feet](support-check.json)
- [Pre-fix female](before-female.log.gz) · [Fixed female](female.log.gz) · [Fixed male](male.log.gz)

Private OpenMW0.51 fixture, ordinary Robert0.3 male/female and common clothes,
actual Requiem movement/Sprint owners. Stationary rests explicitly reset
position between independent suites; no mid-suite recenter occurred. Native
checks cover alternating Walk/Run/Sprint/Sneak Walk/Sneak Run, both new turn
directions, advancing clocks, gait return, sideways interruption and slow/fast
Sneak toggles. Standard profile/saves and third-party files are untouched.

The asset checks use actual KF/body FK and sole/knee skin; these are not
native bone readbacks. Maximum supporting ankle XY drift is0.0087 units.
The bank/parser and integrated source, Sprint, idle, jump, directional Run,
backward Run and movement-ramp model regressions pass. Source sampling keeps
interpolation neighbours and bounds float32 bank-clock quantization by the
actual angular speed when comparing compensation variants.

Runtime plants in `balance_config.lua/sourceTurn`: slow50% for0.22s, recovery
by0.90s; fast65% for0.14s, recovery by0.62s. Existing top speeds, stamina,
detection and other turn profiles are unchanged. Art settings are in
`tools/animation_assets/full_turns.json`; shared authoring is in
`tools/build_crouch_walk.py` / `tools/build_movement_transitions.py`. Ship the
updated KF/YAML, generated metadata, owner and central config together.

UNTESTED: normal terrain/slopes, visual acceptance, footstep audio and
current-save replay. Restart OpenMW for changed Lua/KF/YAML. No save schema,
migration, registration, localization, dependency, ZIP or commit change.
