# CHAT HANDOFF

- Commit: base3c597cd; changes uncommitted.
- Goal: reassign three skills, align chargen headings, group perk trees into three rows.
- Decisions: Alchemy/Evasion stealth; Marksman combat. Rows combat→magic→stealth; stable tree ID order within each. Long rows remain pannable.
- Implementation: skill_model overrides plus starting-stat specialization lookup; chargen top alignment; perk category row/order metadata; generic optional metadata support in installed EPF constellation layout.
- Files: scripts/Requiem/skill_model.lua, leveling.lua, chargen_post_editor.lua, perk_tree_ui.lua; tools/patch_perk_specialization_rows.py; docs/CURRENT_WORK.md, CHANGELOG_DEV.md, DESIGN/UI.md, this handoff.
- External file changed: /Users/aleksey/Downloads/ErnPerkFramework---Tyrus-Revision-TyrusPatch-BetaTest/scripts/ErnPerkFramework/constellationpage.lua. Reapply repository patch script if framework is replaced. Script checks expected source before writing and is idempotent.
- Balance/config: no numeric tuning; specialization reassignment affects existing class bonuses and learning multipliers.
- Migration/save compatibility: no migration; current save/load retained. No retroactive starting-stat recalculation added.
- Test status: latest screenshot007 inspected;336repository Lua files and external framework syntax pass; actual skill definitions and row metadata checked for overrides/native aliases. Gameplay UNTESTED.
- Known issues: runtime layout and narrow screens still need visual confirmation; external framework update may require patch reapplication.
- Open questions: none.
- Next step: restart; inspect chargen headers and perk map rows in RU/EN, pan wide rows.
