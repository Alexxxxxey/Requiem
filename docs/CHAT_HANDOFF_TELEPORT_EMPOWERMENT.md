# CHAT HANDOFF

- Commit: base3c597cd; uncommitted alongside previous work.
- Goal: separate all teleport spell empowerment from general Mysticism empowerment.
- Decisions: new Empowered Teleportation requires Mysticism75 + Expert Mysticism, one standard point; no general Empowered Mysticism requirement. General perk stays for other eligible spells.
- Implementation: new existing-tree node with parent requirement graph; active.mysticism.empowered_teleportation uses existing funding/save restoration and isActive lookup. Six teleport profiles change requiredPerk. RU/EN names and descriptions updated.
- Files changed: scripts/Requiem/balance_config.lua; scripts/Requiem/perk_framework_integration.lua; l10n/Requiem/ru.yaml; l10n/Requiem/en.yaml; tools/test_mysticism_perks.lua; tools/test_mysticism_teleport.lua; docs/CURRENT_WORK.md; docs/CHANGELOG_DEV.md; docs/DESIGN/MYSTICISM.md; this handoff.
- Balance/config: perks.mysticism.empowered_teleportation.minimumBaseSkill=75. Teleport base/empowered effects/costs/animation unchanged; Mystic Dodge unchanged.
- Migration/save compatibility: no migrations or automatic conversion of old general perk. Current funding-state persistence reused.
- Test status: perk registration skill75/Expert graph/ownership and six-profile gate tests pass; teleport mechanics and casting/UI controller regression passes; Lua syntax passes. Gameplay UNTESTED.
- Known issues: none newly observed; game tree/cast validation pending.
- Open questions: none.
- Next: restart, buy Expert→Empowered Teleportation and check teleport empowerment; general empowerment alone should no longer unlock it.
