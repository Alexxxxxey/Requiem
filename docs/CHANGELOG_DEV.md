# Development Changelog

## 2026-09-26 — I6 Adamantium agreement aligned with implementation

- По явному решению пользователя текущая реализация Adamantium принята как правильная: crafting/tempering требуют Complex Metals (`requiem.smithing.dwemer`), отдельного Adamantium perk нет. Прежнее соглашение Fundamentals + high skill заменено.
- Документированы различия gates: crafting требует knowledge `adamantium_smithing` и Armorer 75/80/85; tempering использует общие ступени качества без отдельного Adamantium gate 75. Сохранены исключения для платных NPC services.
- I6 закрыт как `RESOLVED` после статической проверки путей в `a448627` и согласования дизайна: `DECIDED` + `IMPLEMENTED`, runtime `UNTESTED`. Обновлены Crafting, audit summaries, CURRENT_WORK и KNOWN_ISSUES.
- Только документация: игровой код, I5, I8 и остальные audit items не изменены; новый статус `TESTED` не присваивался.

## 2026-09-26 — Documentation reconciliation after manual review

- Согласованы канонические документы с актуальными решениями пользователя: OOC Magicka/Stamina ×2, armor skill только как scaling input явно полученного perk/effect, configurable class baseline 3 Major + 1 Minor и отдельные gates perk acquisition / recipe knowledge.
- Willpower → обычный Resist Magicka зафиксирован как `FINAL` + `IMPLEMENTED`; Intelligence может участвовать в стартовой Max Magicka, но после создания персонажа не увеличивает её и в обычном gameplay scaling влияет только на Spell Cost Reduction.
- D1, I1, I2, I3, I4 и I7 закрыты на уровне документации / design status. I6 сужен до `NEEDS IMPLEMENTATION-PATH VERIFICATION` для намеренного Adamantium gate Fundamentals + required high Smithing skill.
- Запрет Smithing XP от smelting подтверждён как `FINAL`; I8 сохранён как `POSSIBLE REGRESSION / needs runtime or code-path fix`. I5 и остальные unresolved audit items не изменены.
- Обновлены audit summaries, CURRENT_WORK и KNOWN_ISSUES. Только documentation reconciliation: игровой код не изменялся, runtime-тесты не выполнялись, новый статус `TESTED` не присваивался.
