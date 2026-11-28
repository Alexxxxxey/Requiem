# CHAT HANDOFF — Adept Daedra utilities

- Commit: no new commit; base3c597cd, preserve previous dirty work.
- Goal: Banish Daedra and Command Daedra are Adept Conjuration.
- Design decisions: canonical rank metadata; existing shared cost/mastery rules apply, no new hard perk gate or cast mode.
- Implementation: two catalog entries, external record registration retained; presentation merges utility mechanics with catalog rank; supplemental startup entries removed because catalog now grants both. Total59 remains.
- Important files changed: scripts/Requiem/spell_catalog.lua, content.lua, spell_presentation.lua, balance_config.lua; tools/test_knock.lua, test_spell_presentation.lua; docs/CURRENT_WORK.md, CHANGELOG_DEV.md, DESIGN/CONJURATION.md and this file.
- Balance/config: ranks now Adept; base costs80/120 and effect values unchanged. Existing Adept mastery×0.45 and shared cost modifiers now apply. Only supplemental startup list changes in config.
- Migration/save compatibility: restart; existing IDs unchanged; no migration.
- Test status: IMPLEMENTED, gameplay UNTESTED. Actual rank/cost API tests, matching mastery,59spell RU/EN layout/startup,321Lua syntax and diff checks pass.
- Known issues: live visual/cost behavior awaiting game confirmation; casting remains original native/OSSC one-shot, empowerment unavailable.
- Open questions: none.
- Recommended next step: restart and check Adept rank and cost in MWE with/without Adept Conjuration mastery.
