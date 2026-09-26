# Known Issues

Здесь собраны известные проблемы (`KNOWN ISSUE`) и пункты, требующие проверки или уточнения дизайна.
Непроверенные изменения сохраняют статус `UNTESTED`.
Не помечать gameplay-проблемы `RESOLVED` без подтверждённого теста.
Устаревшие формулировки документации могут быть закрыты по явному решению пользователя;
это не присваивает реализации статус `TESTED`.

## Conjuration

- Bound weapon charges могут неожиданно исчерпываться.
- Mystic Disruption недостаточно ясно описан игроку.
- School assignment Mystic Disruption требует review.

## UI / macOS

- Interface Reimagined compatibility необходимо проверять после изменений dialogue/UI XML/layout.
- Некоторые UI изменения ранее приводили к тому, что Interface Reimagined переставал визуально применяться.

## Alchemy

- Часть potion non-stacking changes остаётся `UNTESTED`, если после них не было отдельного подтверждения.
- Некоторые apparatus roles ещё требуют design/review.

## Items

- Существует остаточный список equipment items с неизвестным / неоднозначным physical material.
- Material нельзя назначать наугад.

## Stealth

- Часть hearing-memory / slow-creep balance старых prototypes остаётся `UNTESTED` без отдельного подтверждения.

## Crafting

- Не путать debug/testing setup с final world distribution.

## Documentation / implementation review

- В [Documentation Status](DOCUMENTATION_STATUS.md) D1, I1, I2, I3, I4 и I7 закрыты на уровне документации / design status после ручного review пользователя. Это не подтверждение новых runtime-тестов.
- I5 (Medium/Heavy crafting branches) остаётся открытым без изменения решения.
- I6 (Adamantium) — `RESOLVED`: после статического прослеживания обеих цепочек пользователь принял текущий gate Complex Metals (`requiem.smithing.dwemer`) для crafting/tempering. Прежнее правило Fundamentals + high skill заменено; `DECIDED` + `IMPLEMENTED`, runtime `UNTESTED` в рамках проверки.
- I8 (smelting XP) — `POSSIBLE REGRESSION / needs runtime or code-path fix`. Дизайн `FINAL`: smelting не даёт Smithing XP; найденный путь `awardXp` не исправлен этой документационной задачей.
- Остальные unresolved audit items и gameplay issues сохранены без изменений.
