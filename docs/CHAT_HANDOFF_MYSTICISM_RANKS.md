# CHAT HANDOFF — Ранги Мистицизма

- Commit: base3c597cd, без нового коммита.
- Goal: назначить указанные пользователем ранги десяти заклинаниям.
- Design decisions: Novice — Random/Detect Key/Container; Apprentice — Directed/Detect Enchantment; Adept — обе Intervention/Detect Life; Expert — Mark/Recall. Общий каталог каноничен для MWE и mastery cost. Hard mastery gate не добавлен.
- Implementation summary: десять существующих записей добавлены в spell_catalog; стартовые дубликаты удалены из extras, все63 заклинания продолжают выдаваться. Teleport теперь использует ranked cost rules, включая matching mastery×0.45, Intelligence/armor и existing mode multiplier/rounding. Detect по-прежнему использует flat upkeep; неиспользуемые скидки скрыты в legacy channel tooltip.
- Important files changed: scripts/Requiem/spell_catalog.lua, balance_config.lua, magic_window_extender_integration.lua; tools/test_spell_presentation.lua; docs/CURRENT_WORK.md, CHANGELOG_DEV.md, DESIGN/MYSTICISM.md.
- Balance/config values changed: ранги; базовые цены, время подготовки, upkeep, дальности и cooldown не менялись. Финальная стоимость телепортов теперь учитывает общие модификаторы каталога.
- Migration/save compatibility notes: миграций нет; existing records/state unchanged.
- Test status: точные ранги,63RU/EN tooltips, starter library/cost regression, prepared casting, Mysticism perks, teleport regressions PASS;345Lua parse PASS. Gameplay UNTESTED для назначения рангов.
- Known issues: Detect upkeep пока фиксированный, mastery discount на него не распространяется.
- Open questions: нет в текущем объёме.
- Recommended next step: проверить ранги в MWE и стоимость телепортаций с соответствующими перками.
