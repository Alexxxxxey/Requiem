# CHAT HANDOFF — Teleport selection UI

- Commit: no new commit; previous working tree preserved.
- Goal: match other selection lists; select first, explicitly confirm action.
- Design decisions: use existing Alchemy selection primitives, no initial selection; Confirm disabled until selected. Single-destination automatic casts unchanged.
- Implementation: shared selectionSlot and selectedTextColor, in-place layout rebuild, gold left accent; RU/EN Confirm/Cancel footer. No teleport/Mark until confirmation; repeated confirmation guarded after close. Cancel/Escape clears local selection.
- Important files: scripts/Requiem/mysticism_teleport_player.lua; l10n/Requiem/ru.yaml and en.yaml; tools/test_mysticism_teleport.lua; docs/CURRENT_WORK.md, CHANGELOG_DEV.md, DESIGN/MYSTICISM.md and this file.
- Balance/config: none.
- Migration/save compatibility: no changes or migrations; selection is transient.
- Test status: prior intervention functionality explicitly confirmed by user. New selection behavior automated regression passes, all63 RU/EN spell presentation tests pass, diff check passes; new UI gameplay UNTESTED.
- Known issues: no new known issues; prior generated-marker index limitation remains.
- Open questions: none.
- Next step: visually verify Mark/Recall/intervention selection accent and Confirm in game.
