# outlying: Sheogorad — соответствие интерьеров наружным корпусам

**2026-11-15 · расчёт текущей сборки TESTED; нативный осмотр UNTESTED.**

В реестре 28 интерьерных ячеек: архитектурных 28, с рассчитанными пробами 17. Это ячейки, не число отдельных домов: этажи и крылья могут иметь собственные ячейки.

[Общая методика и ограничения](../MORROWIND_BUILDING_FIT.md) · [Вся таблица](ALL_BUILDINGS.csv) · [Источники и замеры](../../assets/building_fit/world_20261115.json).

Статусы: INCOMPLETE: 1, REVIEW: 14, SAMPLED FIT: 2, UNRESOLVED: 11.

## Все ячейки поселения

Числа в двух колонках проб — количество точек, не площадь и не число дефектов. REVIEW означает необходимость разбора. Сигналы при составном корпусе или цепочке переходов особенно зависят от привязки.

| Интерьер | Статус | Уличных дверей | За корпусом >128 ед., проб | Выше крыши >64 ед., проб | Примечание |
|---|---|---:|---:|---:|---|
| Abandoned Shipwreck, Cabin | REVIEW — требуется разбор | 1 | 1 | 0 | Выход за корпус до 203 ед.; Неполное покрытие пола, потолка или грунта |
| Abandoned Shipwreck, Lower Level | UNRESOLVED — не удалось совместить | 0 | — | — | No usable reciprocal route to street geometry |
| Abandoned Shipwreck, Upper Level | UNRESOLVED — не удалось совместить | 1 | — | — | Ambiguous door plane morrowind.esm:03707c |
| Aharasaplit Camp, Zallay's Yurt | INCOMPLETE — неполные данные | 1 | 0 | 0 | Неполное покрытие пола, потолка или грунта |
| Ancient Shipwreck, Cabin | REVIEW — требуется разбор | 1 | 0 | 6 | Высотный сигнал до 447 ед.; Неполное покрытие пола, потолка или грунта |
| Ancient Shipwreck, Lower Level | UNRESOLVED — не удалось совместить | 0 | — | — | No usable reciprocal route to street geometry |
| Ancient Shipwreck, Upper Level | UNRESOLVED — не удалось совместить | 1 | — | — | Ambiguous door plane morrowind.esm:037072 |
| Andavel Ancestral Tomb | REVIEW — требуется разбор | 1 | 141 | 0 | Выход за корпус до 3589 ед. |
| Ashmelech | REVIEW — требуется разбор | 1 | 91 | 0 | Выход за корпус до 3050 ед. |
| Assumanu | UNRESOLVED — не удалось совместить | 1 | — | — | No exterior architectural body near entry |
| Big Head's Shack | SAMPLED FIT — без сигналов в пробах | 1 | 0 | 0 | В поддержанной выборке предупреждений нет |
| Derelict Shipwreck, Cabin | REVIEW — требуется разбор | 1 | 0 | 2 | Высотный сигнал до 202 ед.; Неполное покрытие пола, потолка или грунта |
| Derelict Shipwreck, Lower Level | UNRESOLVED — не удалось совместить | 0 | — | — | No usable reciprocal route to street geometry |
| Derelict Shipwreck, Upper Level | UNRESOLVED — не удалось совместить | 1 | — | — | Ambiguous door plane morrowind.esm:037095 |
| Dralas Ancestral Tomb | REVIEW — требуется разбор | 1 | 162 | 2 | Выход за корпус до 1589 ед.; Высотный сигнал до 179 ед. |
| Drethan Ancestral Tomb | REVIEW — требуется разбор | 1 | 0 | 2 | Высотный сигнал до 184 ед. |
| Ibar-Dad | UNRESOLVED — не удалось совместить | 1 | — | — | No exterior architectural body near entry |
| Nelas Ancestral Tomb | REVIEW — требуется разбор | 1 | 72 | 0 | Выход за корпус до 3963 ед. |
| Obscure Shipwreck, Cabin | REVIEW — требуется разбор | 1 | 3 | 0 | Выход за корпус до 251 ед.; Неполное покрытие пола, потолка или грунта |
| Obscure Shipwreck, Lower Level | UNRESOLVED — не удалось совместить | 0 | — | — | No usable reciprocal route to street geometry |
| Obscure Shipwreck, Upper Level | UNRESOLVED — не удалось совместить | 1 | — | — | Ambiguous door plane morrowind.esm:037083 |
| Orethi Ancestral Tomb | REVIEW — требуется разбор | 1 | 576 | 0 | Выход за корпус до 2519 ед. |
| Rayna Drolan's Shack | SAMPLED FIT — без сигналов в пробах | 1 | 0 | 0 | В поддержанной выборке предупреждений нет |
| Sarethi Ancestral Tomb | REVIEW — требуется разбор | 1 | 142 | 0 | Выход за корпус до 4845 ед. |
| Senim Ancestral Tomb | REVIEW — требуется разбор | 1 | 657 | 2 | Выход за корпус до 4310 ед.; Высотный сигнал до 198 ед. |
| Shallit | REVIEW — требуется разбор | 1 | 4 | 0 | Выход за корпус до 6200 ед.; Неполное покрытие пола, потолка или грунта; Цепочка внутренних переходов: 1 |
| Shara | REVIEW — требуется разбор | 1 | 1959 | 5 | Выход за корпус до 4902 ед.; Высотный сигнал до 245 ед. |
| Sud | UNRESOLVED — не удалось совместить | 1 | — | — | No exterior architectural body near entry |

Никакие исправления здания этим аудитом не применялись. Окна, пересечения соседних квартир, мебель и маршруты требуют отдельной проверки.
