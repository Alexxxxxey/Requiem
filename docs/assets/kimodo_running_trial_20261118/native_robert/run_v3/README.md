# Native run v3: knee drive and heel recovery

Historical v3; [v4](../run_v4/README.md) retains its knee recovery and narrows
the ankle lanes. The exact v3 KF is archived in v4 as `previous_run.kf`.

2026-11-19 IMPLEMENTED, TEST / NOT FINAL. User visual acceptance UNTESTED.

The v2 loop read as race walking to the user. Its measured maximum knee fold
was about78°/79° and forward thigh swing34°/33°; merely increasing stride did
not produce a sufficient recovering-leg fold. This revision retains the
canonical generated source and refines its swing through the existing native
KF builder. No Robert mesh/rig or external dependency is modified.

Current own KF SHA256:
`dc7ee1b3f866392768a99ab31fce428c5a24e5b9341d998bec6fcdb730de2a3d`.
`retarget.json` contains the source/output hashes and all art values.
`previous_run.kf` and `previous_art.json` retain exact v2 for comparison.

Art config adds thigh drive24°, knee fold38°, and recovery-phase peak
positions0.65/0.38. C1 envelopes are zero outside each swing window, derived
from the ankle's rear/forward extrema. This is an approximate phase split,
not a foot-contact detector or terrain lock. The knee folds first; thigh drive
peaks later. The existing foot world orientation is retained.

Independent reconstruction of the **written KF**, sampled121 times:

| Maximum | Left | Right |
| --- | ---: | ---: |
| Knee flexion | 115.12° | 116.39° |
| Forward thigh swing | 57.88° | 56.44° |
| Ankle height, native units | 43.84 | 43.05 |

Native limb lengths are unchanged. Stance-foot world matrices match archived
v2 outside one interpolation-key margin at swing boundaries. This comparison
retains v2's stance; it does not prove perfect planting. Net trunk lean2.99°,
projected foot yaw4.35°/6.04°, root velocity222.856898 units/s, cycle0.785669s,
distance175.091755 units and native0.199997s entrance/exit remain.
[Checker output](kf-check.txt); deterministic shipped build and niftest PASS.

Actual OpenMW0.51 F12 images, using the unmodified Robert Dunmer female NIF
and original textures, **not Requiem Fit**:

- [Raised knee, side view](side_knee_drive.png), loop phase approximately0.381.
- [Loop boundary](loop_start.png), phase0.
- [Early cycle](phase_083.png), phase0.0833.

These are held engine poses, not a continuous gameplay video. Original Robert
source NIF SHA256 remains
`d8245a982758795baf710f299f6a4e7fe6986d15a825604c65433efdd3887bcd`.
The folder name of the bind-data export does not mean a Fit morph was used:
the builder reads its explicit unmodified `source_body.json` reference.

[Native log](animation-engine.log) records the fixture, held phases and an
ordinary-controller run. Its animation directory contains the exact v3 KF
hash above. After2.0099s the controller reported native
`runforward=true`, `walkforward=false`; after release `runforward=false`,
`idle=true`. Distance569.412 units is a fixture observation, not a controlled
speed comparison. UI automation timed out during further phase captures;
the planned full-cycle visual review was not completed. No synthetic GIF is
presented as recorded game motion.

UNTESTED: continuous native foot contacts/style, normal installed Requiem
profile, male/beast/equipped actors, slopes/stairs and transitions. Earlier
native Sprint/tail checks remain open. Restart OpenMW for user review. No
movement Lua/balance, save format, migration, content, localization or ZIP
changes in this revision; RU/EN use the same animation resource.
