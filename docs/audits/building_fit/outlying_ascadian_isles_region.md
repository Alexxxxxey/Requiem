# outlying: Ascadian Isles Region — соответствие интерьеров наружным корпусам

**2026-11-15 · расчёт текущей сборки TESTED; нативный осмотр UNTESTED.**

В реестре 23 интерьерных ячеек: архитектурных 23, с рассчитанными пробами 17. Это ячейки, не число отдельных домов: этажи и крылья могут иметь собственные ячейки.

[Общая методика и ограничения](../MORROWIND_BUILDING_FIT.md) · [Вся таблица](ALL_BUILDINGS.csv) · [Источники и замеры](../../assets/building_fit/world_20261115.json).

Статусы: INCOMPLETE: 2, REVIEW: 6, SAMPLED FIT: 9, UNRESOLVED: 6.

## Все ячейки поселения

Числа в двух колонках проб — количество точек, не площадь и не число дефектов. REVIEW означает необходимость разбора. Сигналы при составном корпусе или цепочке переходов особенно зависят от привязки.

| Интерьер | Статус | Уличных дверей | За корпусом >128 ед., проб | Выше крыши >64 ед., проб | Примечание |
|---|---|---:|---:|---:|---|
| Adanumuran | UNRESOLVED — не удалось совместить | 1 | — | — | No exterior architectural body near entry |
| Alof's Farmhouse | INCOMPLETE — неполные данные | 1 | 0 | 0 | Неполное покрытие пола, потолка или грунта |
| Balur's Farmhouse | SAMPLED FIT — без сигналов в пробах | 1 | 0 | 0 | В поддержанной выборке предупреждений нет |
| Desolate Shipwreck, Cabin | REVIEW — требуется разбор | 1 | 35 | 0 | Выход за корпус до 552 ед.; Неполное покрытие пола, потолка или грунта |
| Desolate Shipwreck, Lower Level | REVIEW — требуется разбор | 0 | 42 | 0 | Выход за корпус до 1081 ед.; Неполное покрытие пола, потолка или грунта; Цепочка внутренних переходов: 1 |
| Desolate Shipwreck, Upper Level | REVIEW — требуется разбор | 1 | 5 | 24 | Выход за корпус до 181 ед.; Высотный сигнал до 468 ед.; Неполное покрытие пола, потолка или грунта |
| Dirara's Farmhouse | SAMPLED FIT — без сигналов в пробах | 1 | 0 | 0 | В поддержанной выборке предупреждений нет |
| Lleran Ancestral Tomb | SAMPLED FIT — без сигналов в пробах | 1 | 0 | 0 | В поддержанной выборке предупреждений нет |
| Llovyn's Farmhouse | SAMPLED FIT — без сигналов в пробах | 1 | 0 | 0 | В поддержанной выборке предупреждений нет |
| Manat's Farmhouse | SAMPLED FIT — без сигналов в пробах | 1 | 0 | 0 | В поддержанной выборке предупреждений нет |
| Nilera's Farmhouse | SAMPLED FIT — без сигналов в пробах | 1 | 0 | 0 | В поддержанной выборке предупреждений нет |
| Nund | UNRESOLVED — не удалось совместить | 1 | — | — | No exterior architectural body near entry |
| Othrelas Ancestral Tomb | REVIEW — требуется разбор | 1 | 0 | 1 | Высотный сигнал до 193 ед. |
| Panat | UNRESOLVED — не удалось совместить | 1 | — | — | No exterior architectural body near entry |
| Piernette's Farmhouse | SAMPLED FIT — без сигналов в пробах | 1 | 0 | 0 | В поддержанной выборке предупреждений нет |
| Punammu | UNRESOLVED — не удалось совместить | 1 | — | — | No exterior architectural body near entry |
| Sandas Ancestral Tomb | REVIEW — требуется разбор | 1 | 136 | 0 | Выход за корпус до 3092 ед. |
| Sarano Ancestral Tomb | SAMPLED FIT — без сигналов в пробах | 1 | 0 | 0 | В поддержанной выборке предупреждений нет |
| Small Farmhouse | SAMPLED FIT — без сигналов в пробах | 1 | 0 | 0 | В поддержанной выборке предупреждений нет |
| Sterdecan's Farmhouse | INCOMPLETE — неполные данные | 2 | 0 | 0 | Неполное покрытие пола, потолка или грунта |
| Uncharted Shipwreck, Lower Level | UNRESOLVED — не удалось совместить | 0 | — | — | No usable reciprocal route to street geometry |
| Unchartered Shipwreck, Cabin | REVIEW — требуется разбор | 1 | 0 | 15 | Высотный сигнал до 488 ед.; Неполное покрытие пола, потолка или грунта |
| Unchartered Shipwreck, Upper Level | UNRESOLVED — не удалось совместить | 1 | — | — | Ambiguous door plane morrowind.esm:037075 |

Никакие исправления здания этим аудитом не применялись. Окна, пересечения соседних квартир, мебель и маршруты требуют отдельной проверки.
