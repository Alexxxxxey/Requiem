# Kimodo native run trial on ordinary Robert Body

This page preserves v1 evidence. [Current pose v4](run_v4/README.md);
[existing PLAYER acceleration](run_v2/README.md).

2026-11-18 IMPLEMENTED / limited native TESTED, not final visual acceptance.
Engine: OpenMW0.51.0. Initial Requiem Fit checks were superseded by the user's
instruction to use ordinary Robert Body and are not delivered as evidence.

The private review NPC uses an unmodified copy of the installed Robert Dunmer
female `Meshes/bbr/de_f.nif`, SHA256
`d8245a982758795baf710f299f6a4e7fe6986d15a825604c65433efdd3887bcd`, with
original Robert textures from its read-only Data Files root. Only its private
BODY/NPC references select that copy; dependency files are untouched. It is
not the flattened source-preview mesh from the earlier body-art fixture.

Native F12 captures of held phases from the final KF:
[front](front.png), [side](side.png), [back](back.png).
These are actual engine screenshots, not a recorded continuous video.

`retarget.json` pins the input motion and output KF hashes and cycle details.
Final output SHA256:
`f6c020b99f0433b115f7f943441a30bca2387d0c5be4becce3cfc8b984ee63e3`.
Native parser checks and `tools/test_kimodo_run_animation.py` PASS.

`vanilla-engine.log` and `kimodo-engine.log` contain the same private actor's
two-second ordinary-control run and subsequent idle. The latter also includes
an excluded12s attempt: the actor ran off the finite fixture floor, producing
a blank view. Two-second measurements only: vanilla712.073425 /new713.091980
units; stopped Y783.182129 /783.362244. Root-loop velocity is preserved
numerically at222.856898 units/s. This small sample does not establish exact
travel equivalence on all terrain or in the full Requiem profile.

Repro: `tools/build_kimodo_run_animation.py` + its focused checker, using the
existing generated `../motion.npz`, `../skeleton.json`, documented original
Robert bind JSON and read-only vanilla `xbase_anim.kf`. No Kimodo SDK/weights
required to rebuild the game KF. The shared writer is `build_bed_animation`.
OpenMW's [native velocity implementation](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwrender/animation.cpp#L167)
uses group loop endpoints; its supported additional-animation mechanism loads
the own `Animations/xbase_anim/zz_requiem_kimodo_run.kf`.

Private review directory/app:
`/private/tmp/requiem-kimodo-game-20261118/Requiem Kimodo Run.app`.
Saved `fixture_scripts/` are test-only; never register them in gameplay.
`body_review.txt` commands select view/group/normalized point/speed; commands
with `native_run` use ordinary movement controls and stop after point seconds
(zero means2s). Restrict these to2s on the finite floor. The scene contains
only the source Robert actor after the correction; Requiem Fit stays disabled.

Remaining: foot-contact cleanup, full Requiem load-order review, male/beast
bodies, equipment/casting overlays, slopes/stairs, directional transitions and
user approval of the style. No gameplay Lua, numeric balance, RU/EN strings,
content records or save behavior changed. Remove the single own KF and restart
to undo the trial; no old-save migration.
