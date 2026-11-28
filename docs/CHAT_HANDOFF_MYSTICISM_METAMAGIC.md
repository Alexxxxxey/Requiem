# CHAT HANDOFF — 2026-09-30

- Commit: base HEAD3c597cd, нового commit нет; сохранить предыдущий dirty tree.
- Goal: пять Mysticism perks через существующие характеристики; завершено в уточнённом scope.
- Design decisions: пользователь отменил требование Absorption-before-Ward. Magical Absorption100 требуетThesis и добавляет30percentage points к requiem_spell_absorption. Не создавать incoming interceptor или менять SFP/Ward/engine. Improved Wards отдельно возвращает10–25% реально потраченнойWP только successful full magic block (Mysticism50–100), без refund на break/physical.
- Implementation summary: MR I25/II50/III75 дают+10pp каждый, II→I/III→II. Thesis75 независимая,10%globalcost. Absorption100→Thesis. Parent+graph edges. Player attribute_effects owned deltas в общих ResistMagicka/custom cost/custom absorption; per-source removal и save/load через applied. RU/EN absorption tooltip явно percentage points. MR входит в общую resistance/Character Sheet; Willpower неизменён. Explicit cost sources add/cap80 then multiply Intelligence factor, все школы/canonical upkeep. Fixed Dodge/flat ward cost не менялись. Absorption pool additive/cap80, прежний native resolver и порядок.
- Important files changed: текущий turn — l10n/Requiem/{ru,en}.yaml, docs/DECISIONS.md, CURRENT_WORK.md, CHANGELOG_DEV.md, DESIGN/MYSTICISM.md, DESIGN/MYSTICISM_METAMAGIC.md, этот handoff. Реализация предыдущего turn: balance_config.lua, perk_framework_integration.lua, attribute_effects.lua; tools/test_mysticism_perks.lua,test_mysticism_sources.lua.
- Balance/config values changed: текущий turn — нет; общий task MR10each,Thesis10,Absorption30; skill25/50/75/75/100, централизовано perks.mysticism.
- Migration/save compatibility notes: без миграций; existing applied onSave/onLoad хранит новые source deltas.
- Test status: perk graph/threshold/ownership, sources stacking/removal/idempotence/caps и ward refund/block/break/dispatch model tests PASS; diff check PASS. Gameplay UNTESTED, не утверждать полную native absorption regression по mocks.
- Known issues: ранее выявленный native health rollback остаётся отдельным. Existing engine/SFP ordering intentionally retained, absorption-before-ward больше не требуется.
- Open questions: блокирующих нет. Предыдущий вопрос о внешней интеграции закрыт указанием пользователя; никаких внешних изменений не делалось.
- Recommended next step: игровой тест5перков, MR Character Sheet, cost нескольких школ сINT/gear/potions, absorption с другими источниками и независимый Improved Wards refund. Старый WIP handoff исторический, больше не текущий статус.
