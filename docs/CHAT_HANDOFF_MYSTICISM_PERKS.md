# CHAT HANDOFF — Mysticism base perks

- Commit: no new commit; HEAD3c597cd; prior dirty working tree retained.
- Goal: user chose base Mysticism tree before continuing teleport spells.
- Design decisions: five sequential mastery perks; Empowered Mysticism branches from Apprentice. Same cost-only mastery policy as other schools; no ranks invented for existing utilities.
- Implementation summary: six registrations with explicit requirement graph/constellation, RU/EN, shared point funding and active-state save/load, hasMagicMastery/isActive, shared cost multiplier. Empowerment permission available to future profiles via requiredPerk='requiem.mysticism.empowered_casting'. No existing channel empowerment enabled.
- Important files changed: scripts/Requiem/{balance_config,perk_framework_integration,magic_cost_rules}.lua; l10n/Requiem/{ru,en}.yaml; tools/test_mysticism_perks.lua; docs/DESIGN/MYSTICISM.md; CURRENT_WORK/CHANGELOG_DEV and this handoff. Removed incomplete teleport live wiring from balance/presentation and reverted premature helper use in aimed/random teleport adapters.
- Balance/config values changed: perks.mysticism enabled=true; masteryCostMultiplier=.45; mastery skill thresholds0/25/50/75/100; empoweredCasting.minimumBaseSkill=25.
- Migration/save compatibility notes: no old-save migrations; normal current-state perk funding persistence reused.
- Test status: automated perk registration/graph/callback/cost tests,59spell presentation, prepared animation, Knock/cost/bootstrap regression pass; Lua parse and diff checks pass. Gameplay UNTESTED.
- Known issues: unranked Mysticism utilities still lack ranked mastery modifiers. Empowered perk is infrastructure until supported Mysticism release profiles are connected. Unconnected teleport modules remain WIP; no incomplete profiles activated.
- Open questions: ranks and individual empowerment behavior of remaining Mysticism spells to be designed in their task.
- Recommended next step: inspect tree in game (five-node spine, Apprentice branch, skill/point requirements), then resume attached teleport request1512e70c with new requiredPerk; implement current-state persistence only. Startup remains59spells.
