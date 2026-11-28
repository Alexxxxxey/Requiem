# CHAT HANDOFF — experimental fire stream visuals

- Commit: base3c597cd; uncommitted, preserve earlier dirty work.
- Goal: modest visual experiment to soften Firesparks without changing gameplay.
- Design decisions: isolated derivative NIF; retain original texture, smaller dimmer particles and relatively longer tail; avoid a new visual subsystem.
- Implementation summary: SFP boltModel override for fire normal/empowered only; experimentalFireVfx toggle reverts to auto-detected original/mod effect.
- Important files: meshes/requiem/fire_stream.nif; tools/build_fire_stream_vfx.py; scripts/Requiem/balance_config.lua; scripts/Requiem/destruction_stream_global.lua; tools/test_destruction_streams.lua; docs/CURRENT_WORK.md; docs/CHANGELOG_DEV.md; docs/DESIGN/DESTRUCTION.md; this handoff.
- Balance/config values: no gameplay change; experimentalFireVfx=true, fireBoltModel=meshes/requiem/fire_stream.nif. Asset tuning: tail/body sizes18/16, alpha.35/.25, material alpha×.7, lifetimes.22/.28, body grow/fade.04/.22. Builder hash-checks vanilla source; no block topology changes.
- Migration/save compatibility: none added. Rebuild from user's vanilla meshes/w/magic_target_dst.nif extracted with bsatool. Original remains unchanged.
- Test status: IMPLEMENTED / gameplay UNTESTED. OpenMW niftest reads NIF without errors. Stream model tests PASS incl fire-only override, timing/cost/empowerment/collision/cleanup; diff check PASS. Not visually tested in game.
- Known issues: remains a chain of projectiles; continuity and brightness not guaranteed until seen moving. Native texture not repainted; no literal hand-bone tracking.
- Open questions: user's preference for new appearance.
- Recommended next step: restart OpenMW, try Firesparks normal/empowered FP/TP and near a wall; compare appearance. Set experimentalFireVfx=false for previous visuals if needed.
