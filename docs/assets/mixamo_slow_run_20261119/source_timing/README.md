# Original Slow Run cadence — 2026-11-19

Later2026-11-19 validation: the [Fast Run native fixture](../../mixamo_fast_run_20261119/README.md)
now confirms this ordinary Run clock at0.733316s and Run/Sprint restoration.
Continuous native foot planting/visual transitions and full-profile acceptance
remain UNTESTED. The initial failed native attempt below is historical.

DECIDED / IMPLEMENTED / INSTALLED TRIAL. Offline checks TESTED; native timing
and user acceptance UNTESTED.

The user wants the downloaded Slow Run's existing stride and rhythm, and
explicitly chooses slower ordinary running to retain them. No additional IK,
longer-limb trick or pose refinement is applied. Every pose/root key value
matches the initial transfer in `../slow_run.kf`; only key times change.

| Neutral ordinary PLAYER Run | Initial transfer | Source-cadence revision |
| --- | ---: | ---: |
| Gameplay speed, native units/s | 370.5 | 245.502581 |
| Ordinary Run / Walk ratio | 2.85 | 1.888481390891914 |
| KF loop, seconds | 0.807851 | 0.733333 |
| KF root velocity, units/s | 222.856898 | 245.502581 |
| Travel per full left/right cycle | 180.035226 | 180.035226 |
| Predicted engine cycle, seconds | 0.485925 | 0.733333 |

Speed decreases33.74%. Average left/right footfall interval becomes0.366667s
at the neutral unarmored baseline. Speed/armor/equipment/race modifiers retain
their existing rules; this is not a universal fixed cadence for all actors.
Source FPS30 and22 frame intervals determine0.733333s. Fixed native Robert
limb lengths and source direction/twist mapping remain.

OpenMW0.51 computes animation velocity from root travel between loop keys,
then adjusts playback by actual movement speed / that velocity:
[root velocity](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwrender/animation.cpp#L167),
[native playback scaling](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/character.cpp#L2203).
The old fast cadence is therefore predicted by180.035226/370.5; retiming
the file alone would be canceled by this scaling. The paired source-time
KF and authorized gameplay speed change preserve both quantities together.

The shared builder's art profile selects `timingMode=source`; its default
`nativeVelocity` path retains historical Kimodo assets. The sole ordinary
Run scalar lives in `scripts/Requiem/balance_config.lua`. Existing movement
owner,0.30/0.60/0.12s ramps, Sprint target, Dodge/flight/Power reference,
NPC/creature Speed rules and Fatigue costs stay unchanged. At a fixed speed,
unchanged loop travel also retains the settled NPC/Sprint cycle period;
native transitions remain unverified. RU/EN share the resource/config.
No dependency/source FBX, save format, profile settings or script registration
was changed. No migration, commit or ZIP.

Installed KF SHA256:
`8560edd73bee98724b4fa2e5c4e9ed70acd83c89a186f980e00be8e30c55a859`.
[Installation and calibration receipt](installation.json),
[retarget receipt](slow_run.json), [installed checks](installed-check.txt),
[niftest](installed-niftest.txt). Previous source transfer is `../slow_run.kf`;
`previous_art.json` preserves its art settings. Previous ordinary ratio2.85
is recorded in the installation receipt.

TESTED: deterministic installed asset; exact all-pose/root-value comparison;
source direction error≤0.67157°; unchanged native limb lengths and closed
loop;241 full-clip original Robert skin poses with184 exact triangle tests;
historical v4 regression; Python syntax; balance Lua syntax; five Lua suites
covering ramp, actual Player Speed inversion, backward/NPC rules, flight,
Power burst and ordinary Fatigue. These checks do not certify native contact.

[Offline same-clock comparison](preview.gif), [six phases](contact.png).
Left is the previous transfer retimed to its engine-equivalent neutral speed;
right is the current source-cadence KF.90 frames/3s, unchanged original Robert
reference mesh, flat materials. This illustrates the predicted pace difference;
it is **not** game footage or an engine measurement. The explicit previous
illustration KF is `previous_at_neutral_speed.kf`; it is never installed.

Native app control failed with `unknown or expired node_repl continuation`.
The prepared private fixture at `/private/tmp/requiem-slow-run-timing-20261119`
did not launch and produced no log/screenshot. Native loop timing, foot
planting, equipment/terrain, Run/Sprint transitions and user approval remain
UNTESTED. Fully restart OpenMW, then review unarmed/sheathed ordinary forward
Run in third person. Test with a neutral unarmored character for direct source
tempo comparison; normal character modifiers can change the resulting pace.
