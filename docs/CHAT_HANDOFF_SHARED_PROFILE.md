# CHAT HANDOFF

- Commit: base3c597cd, uncommitted.
- Goal: one profile window for normal and OpenMW debug startup.
- Design: chargen_post_editor is the shared owner; debug mode only confirms profile, normal mode continues to Birthsign. One appearance and selection implementation.
- Implementation: class_profile_ui dispatches Requiem_OpenCharacterProfile with chosen seed after existing safe delay. Shared editor accepts profileOnly, seeds choices, uses common classLayout, confirms without stat reset or birthsign replacement, restores host and grants starter perks. Mode/draft saved by current onSave/onLoad.
- Files: scripts/Requiem/class_profile_ui.lua; scripts/Requiem/chargen_post_editor.lua; tools/test_profile_entry.lua; docs/CURRENT_WORK.md; docs/CHANGELOG_DEV.md; docs/DESIGN/UI.md; this handoff.
- Balance/config: unchanged.
- Migration/save compatibility: no migration. Current shared editor state persists profileOnly and draft.
- Test status: actual transition/confirmation function regression passes; all337Lua syntax pass. Gameplay UNTESTED. Earlier screenshot discrepancy was caused by editing the wrong window, not confirmed failure of that edited layout.
- Known issues: runtime input/focus and visual acceptance pending. Old native bridge code remains in class_profile_ui, but debug startup no longer invokes its renderer.
- Open questions: none.
- Next: restart via debug path, verify shared grid/selection/confirm and restored movement; verify ordinary creation still proceeds to Birthsign.

User acceptance — 2026-09-28: TESTED within the user’s reported check ("все ок"). Shared profile UI accepted; separate coverage of both entry paths, RU/EN and save/load was not specified.
