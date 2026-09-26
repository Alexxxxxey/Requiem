# Known Issues

Здесь собраны известные проблемы (`KNOWN ISSUE`) и пункты, требующие проверки или уточнения дизайна.
Непроверенные изменения сохраняют статус `UNTESTED`.
Не помечать их `RESOLVED` без подтверждённого теста.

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

- [Documentation Status](DOCUMENTATION_STATUS.md) фиксирует неуточнённую область действия правила Intelligence и расхождения дизайна с кодом, включая OOC regen, WIL MR, armor skill, class defaults и crafting.
- Это результаты статического аудита; исходные gameplay issues не исправлены и не помечены `RESOLVED`.
