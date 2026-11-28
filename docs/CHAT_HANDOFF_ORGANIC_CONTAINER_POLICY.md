# CHAT HANDOFF — Organic container policy

- Commit: base3c597cd; no new commit.
- Goal: prevent harvested plants/veins becoming Detect Container targets.
- Design decisions: any isOrganic record is never an ordinary Container tag, even empty or containing ordinary loot. Applies to specialized and universal detectors. Overrides prior empty-organic policy.
- Implementation summary: shared detection_classification.object checks ContainerRecord.isOrganic directly; resource and key/enchantment tags unchanged.
- Important files changed: scripts/Requiem/detection_classification.lua; tools/test_detection.lua; docs/CURRENT_WORK.md,CHANGELOG_DEV.md,DESIGN/DETECTION.md.
- Balance/config values changed: none.
- Migration/save compatibility notes: no migration/state change, no inventory resolution or refill.
- Test status: existing detection regression updated for organic empty/ordinary loot, harvested sources and actual scan; PASS. Gameplay UNTESTED for this change.
- Known issues: prior unresolved-preview limitations remain; unusual organic loot containers also excluded intentionally.
- Open questions: none.
- Recommended next step: harvest a plant/vein and verify it disappears from resource detection without appearing as Container; ordinary empty chest stays visible.
