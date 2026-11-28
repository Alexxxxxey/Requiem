# outlying: Bitter Coast Region — соответствие интерьеров наружным корпусам

**2026-11-15 · расчёт текущей сборки TESTED; нативный осмотр UNTESTED.**

В реестре 31 интерьерных ячеек: архитектурных 31, с рассчитанными пробами 14. Это ячейки, не число отдельных домов: этажи и крылья могут иметь собственные ячейки.

[Общая методика и ограничения](../MORROWIND_BUILDING_FIT.md) · [Вся таблица](ALL_BUILDINGS.csv) · [Источники и замеры](../../assets/building_fit/world_20261115.json).

Статусы: INCOMPLETE: 1, REVIEW: 10, SAMPLED FIT: 3, UNRESOLVED: 17.

## Все ячейки поселения

Числа в двух колонках проб — количество точек, не площадь и не число дефектов. REVIEW означает необходимость разбора. Сигналы при составном корпусе или цепочке переходов особенно зависят от привязки.

| Интерьер | Статус | Уличных дверей | За корпусом >128 ед., проб | Выше крыши >64 ед., проб | Примечание |
|---|---|---:|---:|---:|---|
| Abernanit | UNRESOLVED — не удалось совместить | 1 | — | — | No exterior architectural body near entry |
| Aharunartus | UNRESOLVED — не удалось совместить | 1 | — | — | No exterior architectural body near entry |
| An Abandoned Shack | INCOMPLETE — неполные данные | 1 | 0 | 0 | Неполное покрытие пола, потолка или грунта |
| Andrano Ancestral Tomb | SAMPLED FIT — без сигналов в пробах | 1 | 0 | 0 | В поддержанной выборке предупреждений нет |
| Andrethi Ancestral Tomb | REVIEW — требуется разбор | 1 | 357 | 2 | Выход за корпус до 3283 ед.; Высотный сигнал до 195 ед. |
| Grytewake, Cabin | REVIEW — требуется разбор | 1 | 0 | 13 | Высотный сигнал до 487 ед.; Неполное покрытие пола, потолка или грунта |
| Grytewake, Lower Level | UNRESOLVED — не удалось совместить | 0 | — | — | No usable reciprocal route to street geometry |
| Grytewake, Upper Level | UNRESOLVED — не удалось совместить | 1 | — | — | Ambiguous door plane morrowind.esm:03f58b |
| Heran Ancestral Tomb | REVIEW — требуется разбор | 1 | 599 | 0 | Выход за корпус до 2809 ед. |
| Mallapi | UNRESOLVED — не удалось совместить | 1 | — | — | No exterior architectural body near entry |
| Neglected Shipwreck, Cabin | UNRESOLVED — не удалось совместить | 1 | — | — | Ambiguous door plane morrowind.esm:037097 |
| Neglected Shipwreck, Lower Level | UNRESOLVED — не удалось совместить | 0 | — | — | No usable reciprocal route to street geometry |
| Neglected Shipwreck, Upper Level | UNRESOLVED — не удалось совместить | 1 | — | — | Ambiguous door plane morrowind.esm:03709b |
| Norvayn Ancestral Tomb | SAMPLED FIT — без сигналов в пробах | 1 | 0 | 0 | В поддержанной выборке предупреждений нет |
| Remote Shipwreck, Cabin | REVIEW — требуется разбор | 1 | 6 | 0 | Выход за корпус до 355 ед.; Неполное покрытие пола, потолка или грунта |
| Remote Shipwreck, Lower Level | REVIEW — требуется разбор | 0 | 12 | 0 | Выход за корпус до 1202 ед.; Цепочка внутренних переходов: 1 |
| Remote Shipwreck, Upper Level | REVIEW — требуется разбор | 1 | 19 | 2 | Выход за корпус до 1126 ед.; Высотный сигнал до 326 ед.; Неполное покрытие пола, потолка или грунта |
| Samarys Ancestral Tomb | SAMPLED FIT — без сигналов в пробах | 1 | 0 | 0 | В поддержанной выборке предупреждений нет |
| Sarys Ancestral Tomb | REVIEW — требуется разбор | 1 | 667 | 0 | Выход за корпус до 3683 ед. |
| Shal | UNRESOLVED — не удалось совместить | 1 | — | — | No exterior architectural body near entry |
| Shunned Shipwreck, Cabin | REVIEW — требуется разбор | 1 | 1 | 0 | Выход за корпус до 134 ед.; Неполное покрытие пола, потолка или грунта |
| Shunned Shipwreck, Lower Level | UNRESOLVED — не удалось совместить | 0 | — | — | No usable reciprocal route to street geometry |
| Shunned Shipwreck, Upper Level | UNRESOLVED — не удалось совместить | 1 | — | — | Ambiguous door plane morrowind.esm:0370a3 |
| Shurinbaal | UNRESOLVED — не удалось совместить | 1 | — | — | No exterior architectural body near entry |
| Thelas Ancestral Tomb | REVIEW — требуется разбор | 1 | 14 | 2 | Выход за корпус до 2271 ед.; Высотный сигнал до 197 ед. |
| Unexplored Shipwreck, Cabin | REVIEW — требуется разбор | 1 | 2 | 0 | Выход за корпус до 213 ед.; Неполное покрытие пола, потолка или грунта |
| Unexplored Shipwreck, Lower Level | UNRESOLVED — не удалось совместить | 0 | — | — | No usable reciprocal route to street geometry |
| Unexplored Shipwreck, Upper Level | UNRESOLVED — не удалось совместить | 1 | — | — | Ambiguous door plane morrowind.esm:037092 |
| Yasamsi | UNRESOLVED — не удалось совместить | 1 | — | — | No exterior architectural body near entry |
| Zainsipilu | UNRESOLVED — не удалось совместить | 1 | — | — | No exterior architectural body near entry |
| Zanabi | UNRESOLVED — не удалось совместить | 1 | — | — | No exterior architectural body near entry |

Никакие исправления здания этим аудитом не применялись. Окна, пересечения соседних квартир, мебель и маршруты требуют отдельной проверки.
