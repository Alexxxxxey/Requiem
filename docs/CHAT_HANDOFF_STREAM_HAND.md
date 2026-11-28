# CHAT HANDOFF — first-person hand muzzle

- Commit: base3c597cd; uncommitted; preserve existing work.
- Goal: remove blinding camera-origin projectiles, spawn near casting hand.
- Design decisions: approximate camera-space hand offset, converge toward crosshair physics hit; prevent muzzle placement beyond walls. Third-person unchanged.
- Implementation: stream_channel computes view basis, muzzle and aim via nearby.castRay(ignore self). Blocked eye-to-muzzle ray skips emission, not upkeep. SFP still owns damage/piercing/collision.
- Important files: scripts/Requiem/stream_channel.lua; scripts/Requiem/balance_config.lua; tools/test_destruction_streams.lua; docs/DESIGN/DESTRUCTION.md; docs/CURRENT_WORK.md; docs/CHANGELOG_DEV.md; this handoff.
- Balance/config: destructionStreams.firstPersonOrigin forward35/right8/down12 units, TEST visual tuning. DPS/upkeep/range unchanged.
- Migration/save compatibility: no changes, no migrations.
- Test status: IMPLEMENTED / gameplay UNTESTED. Stream model checks PASS: offset with pitched view, crosshair convergence, blocked muzzle, TP/Preview unchanged; prior timing/piercing/cleanup tests PASS.
- Known issues: approximate hand placement, not actual bone tracking; appearance/brightness require in-game verification with current animation/FOV.
- Open questions: none blocking.
- Recommended next step: test FP at level/up/down and near walls with all three elements; tune offset if needed.
