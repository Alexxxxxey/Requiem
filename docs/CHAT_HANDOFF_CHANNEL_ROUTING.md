# CHAT HANDOFF — Standard cast channel routing

- Commit: no new commit; base 3c597cd; working tree contains earlier unrelated changes.
- Goal: audit current spells and fix Telekinesis/Detect playing native one-shot animation on standard cast.
- Design decisions: existing provider resolver is authoritative for both Quick and standard Use; legacy channels keep provider-owned windup/hold/release. Legacy one-shot spells keep native standard casting. No new spell or channel subsystem.
- Implementation: Use interception and Ready entry now recognize all seven legacy providers without catalog profiles; transient descriptor enforces stance and ownership; real profile/nil is passed to preparation so no duplicate preparation is introduced. Detect preflight normalizes internal provider name; diagnostics are nil-safe.
- Important files changed: scripts/Requiem/casting_controller_player.lua; tools/test_levitation.lua; tools/test_prepared_animation.lua; docs/CURRENT_WORK.md; docs/CHANGELOG_DEV.md; docs/DESIGN/CASTING_ANIMATIONS.md; docs/DESIGN/CAST_ANIMATION_AUDIT.md; this handoff.
- Balance/config values changed: none.
- Migration/save compatibility: no serialized state or records changed; restart OpenMW to reload Lua.
- Test status: IMPLEMENTED, automated checks pass; gameplay UNTESTED. All seven legacy standard routes tested for provider identity, native suppression, hold/release/recast, selection/death/provider stop, ownership. Existing channel, prepared animation, Telekinesis fallback, Knock/starter tests pass; 314 Lua files parse; git diff --check passes.
- Audit coverage: all59startup spells =42catalog release +4catalog channel +7legacy channel +6legacy one-shot. Bound weapons retain eqcastr and no Quick/empowerment; prepared empowered release retains native two-hand target. Eleven total channels have a standard-controller route.
- Known issues: actual visual animation appearance and mod interaction not verified in game; Telekinesis fallback placement previously implemented remains awaiting game confirmation.
- Open questions: none blocking this fix.
- Recommended next step: restart and test standard cast while magic is readied, holding then releasing, first/third person and while moving. Check Telekinesis and four Detect spells first, then Mirror/Ward and four mobility channels. Verify single preparation, sustained pose, immediate stop and repeated use; record logs if a particular pose still fails.
