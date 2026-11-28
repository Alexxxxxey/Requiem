# CHAT HANDOFF — TP hand muzzle and audio

- Commit: base3c597cd; uncommitted; preserve prior work.
- Goal: third-person streams near hand and less unpleasant audio.
- Design decisions: approximate actor-relative right-hand origin, never aim by vanity camera. Replace stacked per-segment bolt/hit sounds with one quiet elemental sustain loop; keep preparation audio.
- Implementation: TP origin offset and obstruction guard in stream_channel. Local self-attached sound starts once, stops on release/interruption/reset; reset also clears all three possible loops. SFP launch uses boltSound empty and userData.impactSound empty.
- Important files: scripts/Requiem/stream_channel.lua; destruction_stream_global.lua; balance_config.lua; tools/test_destruction_streams.lua; docs/DESIGN/DESTRUCTION.md; docs/CURRENT_WORK.md; docs/CHANGELOG_DEV.md; this handoff.
- Balance/config: thirdPersonOrigin={forward=30,right=12,down=8}; sustainVolume=.2; fire Sound/Fx/envrn/fire.wav; frost Sound/Fx/envrn/wind_lt.wav; shock Sound/Fx/magic/mystT.wav. TEST visual/audio tuning only. Damage/cost/range unchanged.
- Migration/save compatibility: none; existing reset/load stops sustain sounds.
- Test status: IMPLEMENTED / gameplay UNTESTED. Stream tests verify TP/Preview offset/direction, FP convergence, one sound start per channel and stop on release, silent segment flags, existing timing/cost/piercing/cleanup.
- Known issues: no bone tracking; hand alignment and subjective audio quality need live test. Sound filenames verified against vanilla Morrowind Sound records; not auditioned in game.
- Open questions: whether chosen timbres and volume suit user.
- Recommended next step: test all three streams in third-person including pitched aim, then listen to sustain and release in both views; adjust developer config as needed.
