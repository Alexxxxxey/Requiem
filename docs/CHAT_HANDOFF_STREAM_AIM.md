# CHAT HANDOFF — First-person stream aim

- Commit: base 3c597cd, uncommitted changes; preserve earlier dirty work.
- Goal: correct Destruction stream shots below first-person crosshair (screenshot012.png).
- Design: FirstPerson uses camera origin and normalized viewport center direction; third-person/Preview/Vanity keep actor-directed emission, preventing backward free-camera firing.
- Implementation: shared stream_channel emission affects all three novice streams; SFP collision/range/cost untouched.
- Important files: scripts/Requiem/stream_channel.lua; tools/test_destruction_streams.lua; docs/DESIGN/DESTRUCTION.md; docs/CURRENT_WORK.md; docs/CHANGELOG_DEV.md; this handoff.
- Balance/config: unchanged.
- Migration/save compatibility: no migration or state changes.
- Test status: IMPLEMENTED, gameplay UNTESTED. Actual stream test with mocked camera checks FP origin/pitch and third-person/preview actor direction; stream timing/piercing/cleanup regressions PASS.
- Known issues: camera-origin visual appearance needs live verification; no hand-bone emission implemented.
- Open questions: none blocking.
- Recommended next step: test all three streams in FP looking level/up/down, then third-person, checking crosshair alignment and close obstacles.
