# Native OpenMW body review — 2026-11-17

PARTIAL TESTED, body revision2. Private comparison addon with two new races and
11 BODY slots each, identical native female Dark Elf head/race dimensions/flat
materials, original versus morphed Robert geometry. No normal content manifest,
real race/NPC override, installed profile change or dependency edit.

F12 captures from the isolated windowed engine, not Blender or generated art:

- [Front idle](front_idle.png): original left, wider Fit right.
- [Rear idle](back_idle.png): camera reversal puts wider Fit left, original right.
- [Fit profile](fit_side_idle.png), [walk .25](fit_walk_quarter.png),
  [run .35](fit_run_035.png), [sneak profile .25](fit_sneak_side_quarter.png).

Pose fractions are normalized native clip times, held with Scripted priority;
those screenshots do not by themselves prove continuous motion. The separate
[harness smoke receipt](harness_smoke.json) records actual bounded2s native walk
playback/root movement, auto-freeze/recenter and no Lua errors. The corrected
harness sends no pose events to the disabled baseline actor. Early development
logs had that fixture-only error; it did not affect Fit captures and is fixed.
The initial narrow-body capture is historical, not the current silhouette.

Native geometry SHA256:
`5106542f88a5fa9329ec177dea8bc2cde18a40231a6ffb21c3382cae21a968d9`.
[Review record](review_receipt.json). Unchanged source SHA is in the build report.

Inspected: native BODY assembly/head attachment, continuous silhouette and no
major visible separation at neck/wrist/calf/pelvis in these selected views/poses.
Temporary flat skin/underwear and vanilla head/hair are not final creature art.
Lighting uses no shadows; this does NOT certify cap self-shadow/PBR behavior,
all joint angles/animations, casting/combat/furniture, other races/body rigs or
clothing/armor compatibility. No final player-controlled movement/collision
acceptance is claimed. Current Б4 armor fit predates this wider body.

Rebuild with `tools/review_requiem_body.py` as documented in
[DEVELOPMENT](../../../../DEVELOPMENT.md). On macOS use `--mac-review-app` and
select its distinct Requiem Body Study app, never the shared OpenMW app ID.
The private app's engine binary is identical to the installed one; only the
private bundle identity changes. Capture with F12 from that window and close
only that test process. Live playback is bounded to2s to prevent probes walking
out of the review floor. `body_review.txt` takes view, group, fraction and optional
speed; default0 freezes the pose. The fixture is never packaged/registered.
