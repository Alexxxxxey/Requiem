# PLAYER acceleration and run pose v2

Historical pose v2; [v4](../run_v4/README.md) is current. PLAYER acceleration
from this entry remains active.

2026-11-18 experimental IMPLEMENTED. Native Sprint and user acceptance UNTESTED.

Current own KF SHA256:
`109a39b7515b8e234f3324aa4658caca5f8cad5d96de0bf457fb3e7aed2a0c86`.
`retarget.json` records the art settings, source and output hashes. The previous
own KF is retained as `previous_run.kf`. Build with the existing shared KF
workflow; see `tools/build_kimodo_run_animation.py` and its checker.

Clean OpenMW0.51 F12 screenshots: [side](side.png), [front](front.png). The
unmodified Robert Dunmer female NIF and original textures are exactly the same
as the v1 source, not Requiem Fit. Native animation load is recorded in
`animation-engine.log`. These are held poses, not a continuous video.

Independent reconstruction of written KF: fixed native leg lengths; net
forward trunk lean2.99°; projected foot yaw L/R4.35°/6.06° when toe direction
has a substantial horizontal projection. Effective stride gain1.11448 with
cycle0.785669s,175.091755 units, native root velocity222.856898 units/s.
Fifteen sampled leg solves hit the reach limit and were clamped without
stretching bones. Numerical pose/root checks, deterministic build and niftest
PASS. This does not establish perfect planted-foot contacts on terrain.

Runtime model checks: `test_movement_ramp.lua`, `test_backward_run.lua`,
`test_levitation.lua`, `test_running_power_burst.lua`, `test_ordinary_run.lua`.
Timing and real Speed consumer pass; NPC/creature controls remain untouched.
Run0.30s, an additional Sprint0.60s, voluntary Sprint→Run0.12s. Walk-target
startup retains native minimum Run speed; releasing movement does not replay
old inputs. Blends are transient and reset on current-save load/lifecycle.

`movement-probe.log/json` contain native PLAYER measurements using a private
copy of a current save, with the real Requiem movement owner. Run progress
0.9974 at0.2992s and1 at0.3527s; native Run target160→389.025 for that character.
Physical position samples confirm movement but are noisy, not an accurate
frame-by-frame acceleration curve. Native minimum Run speed160 is intentional
existing engine behavior, not an exact walking-speed start.

The probe's Sprint input did **not** activate Sprint. Native Sprint/tail,
combat responsiveness and all user feel remain UNTESTED. Stock OpenMW lacks
the saved optional MWUI/HUD runtime and the full-profile fixture rendered
incorrectly; its images are excluded. Clean Robert pose review above uses the
separate minimal fixture. Private probe scripts are saved under
`fixture_scripts/` for diagnosis; never register them in gameplay. The private
app/profile is `/private/tmp/requiem-run-ramp-20261118`. Original save unchanged.

No new content records, external dependency/body edits, migration or ZIP.
RU/EN use identical animation/runtime behavior. NPC acceleration is deferred.
Next: restart the normal game, test Run/Sprint release in first/third person,
then combat, equipment and slopes/stairs; assess whether the new pose feels right.
