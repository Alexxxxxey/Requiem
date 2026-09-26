# Development Changelog

## 2026-09-26 — Documentation reconciliation after manual review

- Согласованы канонические документы с актуальными решениями пользователя: OOC Magicka/Stamina ×2, armor skill только как scaling input явно полученного perk/effect, configurable class baseline 3 Major + 1 Minor и отдельные gates perk acquisition / recipe knowledge.
- Willpower → обычный Resist Magicka зафиксирован как `FINAL` + `IMPLEMENTED`; Intelligence может участвовать в стартовой Max Magicka, но после создания персонажа не увеличивает её и в обычном gameplay scaling влияет только на Spell Cost Reduction.
- D1, I1, I2, I3, I4 и I7 закрыты на уровне документации / design status. I6 сужен до `NEEDS IMPLEMENTATION-PATH VERIFICATION` для намеренного Adamantium gate Fundamentals + required high Smithing skill.
- Запрет Smithing XP от smelting подтверждён как `FINAL`; I8 сохранён как `POSSIBLE REGRESSION / needs runtime or code-path fix`. I5 и остальные unresolved audit items не изменены.
- Обновлены audit summaries, CURRENT_WORK и KNOWN_ISSUES. Только documentation reconciliation: игровой код не изменялся, runtime-тесты не выполнялись, новый статус `TESTED` не присваивался.
