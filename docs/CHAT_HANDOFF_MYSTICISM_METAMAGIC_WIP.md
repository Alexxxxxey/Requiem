# CHAT HANDOFF — WIP, not complete

- Commit: base HEAD3c597cd, no new commit; large previous dirty tree must be preserved.
- Goal: five Mysticism defense/metamagic perks plus canonical absorption-before-ward integration.
- Design decisions: MR I25/II50/III75, +10each, II→I/III→II. Thesis75 independent, global10cost. Absorption100→Thesis,30pooled. Existing caps/policies/attribute formulas retained; separate Improved Wards untouched.
- Implementation summary: registration/graph/RUEN/config all5; player-only owned attribute_effects delta sources use existing ResistMagicka/custom cost/custom absorption. Stored in applied save data. Cost cap80 additive explicit sources, multiplicative with Intelligence. Absorption existing additive pool80cap. IMPORTANT: absorption priority NOT implemented. No new random resolver or external changes.
- Important files changed: balance_config.lua, perk_framework_integration.lua, attribute_effects.lua; l10n ru/en; tools/test_mysticism_perks.lua, new test_mysticism_sources.lua; docs CURRENT_WORK/CHANGELOG_DEV/DESIGN/MYSTICISM/MYSTICISM_METAMAGIC, this handoff.
- Balance/config: bonusPercent10 for eachMR/Thesis,30Absorption; thresholds25/50/75/75/100. All in perks.mysticism. No fixed ability or ward upkeep changes.
- Migration/save compatibility: no migration; new owned effect deltas included in existing applied onSave/onLoad.
- Test status: source stacking/removal/idempotence and graph tests PASS;359Lua parse PASS; gameplay UNTESTED. Cannot mark full task implemented.
- Known issues: SFP collision consumes WP before native absorption; OpenMW0.51 applyProtections iterates active effects for Reflect/Absorption without fixed priority. Existing pooled absorption uses native modifier; exact native roll behavior needs validation rather than assumptions. Need unified pre-defense ownership without double roll/refund. Prior native health rollback issue remains.
- Open questions: user asked via async whether integration SFP/engine may be expanded if Requiem-only cannot guarantee order; answer pending. Do not modify external paths before scope/permissions resolved. Already registered Absorption node is WIP, not validated incoming mechanics.
- Recommended next step: resolve integration approach, complete absorption order and standalone/ward/mirror/double-return tests, then gameplay. Primary engine source and local SFP analysis in DESIGN/MYSTICISM_METAMAGIC.md. Do not stop at claiming5perks done.
