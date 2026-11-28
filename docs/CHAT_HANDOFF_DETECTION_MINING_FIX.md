# CHAT HANDOFF — Detection / Simply Mining fix

- Commit: base3c597cd, no new commit.
- Goal: restore mining compatibility after detection expansion.
- Design decisions: detection is read-only; never inventory:resolve or mutate vein contents. Installed Simply Mining uses unresolved status as mining eligibility.
- Implementation summary: remove resolve request and GLOBAL handler/omwscripts entry; use getAll on unresolved inventory as original Key/Enchantment implementation. Do not change external mod or reset/refill prior state.
- Important files changed: scripts/Requiem/detection_classification.lua; deleted detection_inventory_global.lua; Requiem.omwscripts; tools/test_detection.lua; docs/DESIGN/DETECTION.md,CURRENT_WORK.md,CHANGELOG_DEV.md,CHAT_HANDOFF_DETECTION.md.
- Balance/config values changed: none.
- Migration/save compatibility notes: no migration; prior resolved flags are permanent engine state and not undone. Test fresh vein/state before prior detection scans.
- Test status: model regression for repeated scans/zero mutations/mining unresolved flag and existing detection suite PASS; syntax/whitespace PASS. Gameplay UNTESTED. Log03:55–03:58 has pick swings and no Simply Mining exceptions; code establishes incompatible eligibility contract, not a logged success/failure result.
- Known issues: already affected saved veins may remain unmineable; no reset/refill attempted. Live unresolved leveled loot preview needs confirmation.
- Open questions: live confirmation of mining and Detect Ore together.
- Recommended next step: fresh test launch/state; hit a new vein before/after detection and verify mining, depletion marker removal. Do not add save migration.
