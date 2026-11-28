# CHAT HANDOFF — rejected fire visual experiment

- Commit: base3c597cd; uncommitted; preserve earlier changes.
- Goal: respond to screenshot013.png showing smaller discrete fire bolts and no useful improvement.
- Design decisions: stop using unsuccessful experimental asset; restore previous appearance.
- Implementation summary: experimentalFireVfx=false returns SFP automatic visuals. Asset and builder remain available but inactive. No gameplay/audio/animation changes.
- Important files: scripts/Requiem/balance_config.lua; tools/test_destruction_streams.lua; docs/CURRENT_WORK.md; docs/CHANGELOG_DEV.md; docs/DESIGN/DESTRUCTION.md; this handoff.
- Balance/config values changed: experimentalFireVfx true→false; no balance changes.
- Migration/save compatibility: none.
- Test status: previous experiment evaluated negatively by user; rollback IMPLEMENTED, gameplay UNTESTED. Stream model regression PASS.
- Known issues: existing stream still looks like individual bolts; reducing size/lifetime is insufficient. No continuous effect delivered.
- Open questions: design of a genuinely elongated/continuous visual asset remains open.
- Recommended next step: confirm restored size on restart; for further visual work prototype different emitter/shape before promising a smoother stream. Do not re-enable rejected asset by default.
