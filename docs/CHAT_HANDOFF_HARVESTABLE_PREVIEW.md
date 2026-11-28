# CHAT HANDOFF — Unopened harvestables

- Commit: base3c597cd; no new commit.
- Goal: Ore/Ingredients recognize unopened organic sources without breaking Simply Mining.
- Design decisions: unresolved organic source uses potential categories from actual source CONT/LEVI metadata; resolved instance uses current inventory exclusively. Never resolve or mutate inventory. Random future loot cannot be guaranteed; preview is possible category, ignoring roll/level choice, excluding100% chance-none lists.
- Implementation summary: generator reads active load order with overrides/deletions, indexes1610organic containers and555nested lists. Shared canonical resource/ingredient classification traverses these IDs with cycle protection and perrecord cache. No mod-specific vein list. Mixed tags preserved. After depletion no record fallback.
- Important files changed: tools/build_detection_content_index.py,test_detection_content_index.py; scripts/Requiem/detection_content_index.lua,harvestable_preview.lua,detection_classification.lua; tools/test_detection.lua; docs/CURRENT_WORK.md,CHANGELOG_DEV.md,DESIGN/DETECTION.md and this handoff.
- Balance/config values changed: none.
- Migration/save compatibility notes: no migration/reset/refill; sources previously resolved by the removed bug remain unchanged.
- Test status: model test mirrors actual unresolved empty getAll; ebony, Simply Mining coal, ingredient fungus classification before activation; no Container overlap, no mutation/mining flag changes; resolved depletion/unresolved respawn; existing detection tests PASS. Python index generator regression PASS;354Lua parse and whitespace PASS. Gameplay UNTESTED.
- Known issues: preview represents potential loot; unknown/new/dynamic base records without source-index entry require index rebuild or activation. No guarantee of future randomized drop.
- Open questions: live confirmation of marker behavior before activation and mining afterward.
- Recommended next step: restart fresh test state, Detect Ore on unopened vein then mine; Detect Ingredients on unopened fungus then harvest. Regenerate index after load-order changes via python3 tools/build_detection_content_index.py.
