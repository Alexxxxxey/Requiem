# CHAT HANDOFF — Daedra starter spells

- Commit: no new commit; base3c597cd.
- Goal: restore Banish Daedra and Command Daedra to cumulative startup library.
- Design decisions: retain both implemented noncatalog spells permanently in existing additionalSpellIds.
- Implementation: source records exist outside spell_catalog; disabled old Conjuration setup formerly granted them. Add both IDs to active Alteration starter supplemental list; no reactivation of old fixtures.
- Important files changed: scripts/Requiem/balance_config.lua; tools/test_knock.lua; docs/CURRENT_WORK.md, CHANGELOG_DEV.md, DESIGN/CONJURATION.md, CHAT_HANDOFF_TRANSMUTE_MUSCLES.md, this handoff.
- Balance/config values changed: additionalSpellIds adds requiem_conj_banish_daedra and requiem_conj_command_daedra; no balance changes. Total59spells.
- Migration/save compatibility: restart/load existing save triggers starter; no migration.
- Test status: automated starter regression requires both IDs and59total; passed. Actual in-game grant UNTESTED. User separately confirmed Transmute Alteration school correction works (TESTED only for that correction).
- Known issues: native gameplay of these existing utility spells not revalidated here.
- Open questions: none.
- Recommended next step: restart/load and verify both Daedra spells in spellbook.
