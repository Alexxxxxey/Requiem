# Centered Walk and separate ordinary Run turn — 2026-11-21

Subsequent Turn→Sprint fix and heel/body posture correction:
[current native recordings](../sprint_handoff_posture/README.md).
The recordings below retain the earlier centered-motion trial.

DECIDED / IMPLEMENTED / scoped TESTED. The user reports a large side sweep
during Walk turns and requests calmer ordinary Run footwork, retaining the
previous broad reversal for Sprint.

The prior Walk source removed only linear endpoint travel. Its residual hip
arc reached **26.412 game units** from the native actor; visual-yaw compensation
swept that offset sideways. Moving turns now remove all authored planar hip
translation, retaining vertical weight transfer and source footwork. Walk and
ordinary Run have numerically zero extra planar pelvis offset. Actual actor
travel and camera/input remain native-owned.

Ordinary Run gets right/left `requiemjogturn*`, adapted from Walking Turn 180
at **0.85 s**, with native limb lengths, 0.85 horizontal step scale and 0.85
swing-height scale. Maximum ankle separation is **41.70 units**, versus
**82.64** in the unchanged Sprint clip. The existing `requiemrunpivot*` is now
selected only by Sprint presentation. The existing movement owner supplies its
common Sprint request/state/tail query to the existing source-turn presenter;
no second Sprint policy or input owner is introduced. Run recovery selects a
matching phase of the installed Slow Run.

Central `sourceTurn.running` plant targets65% speed for0.18s and recovers by
0.65s. Walk retains its prior plant settings. Artist settings are in
`tools/animation_assets/full_turns.json`. Top speeds, costs, Sprint-from-Walk
rejection and other locomotion remain unchanged. No new strings, registration,
save schema, migration or external edits.

## Native recordings

Actual OpenMW0.51, original Robert0.3 male left/female right, common clothes and
a flat private floor. GIF delays follow simulation timestamps; recording frame
rate is lower than native playback.

![Centered walking turn](walking.gif)

![Ordinary Run turn](running.gif)

![Retained Sprint turn](sprint.gif)

[Geometry and preservation](geometry-check.json)
· [Native routing and exact bank hash](openmw-check.json).
Both compressed logs are retained. Both directions of each gait selected one
correct family, kept its clock and resumed Walk/Run/Sprint. Sprint→Run used the
new ordinary Run family on the next reversal. Run→Walk and a real native
inventory pause released the turn. No recentering or script errors occurred.

TESTED: the native cases above on both bodies; six source turns, phase-safe
heading variants, monotonic half-turns, centered moving hips and both visible
Robert foot surfaces. **126 unaffected prior groups** retain sampled poses and
timing, including Sprint pivots, standing turns and accepted Sneak. Scoped Lua
models cover gait/Sprint ownership, interruptions, rearming, missing assets/veto
and existing Sprint/directional/jump/backward/ramp consumers. niftest, Python
compilation and kneeling checks pass. Geometry figures are shipped-KF FK,
not a native bone readback; native recordings confirm visible centering/routing.

UNTESTED: user acceptance, slopes, varied manual steering/speeds and current-save
replay. Native motion still follows movement and smoothing; the fixed defect
is the extra visual sweep relative to the actor. Rebuild/check commands remain
in `docs/DEVELOPMENT.md`; ship the KF, YAML and generated Lua metadata together.
