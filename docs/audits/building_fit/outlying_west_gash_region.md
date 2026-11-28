# outlying: West Gash Region — соответствие интерьеров наружным корпусам

**2026-11-15 · расчёт текущей сборки TESTED; нативный осмотр UNTESTED.**

В реестре 29 интерьерных ячеек: архитектурных 28, с рассчитанными пробами 21. Это ячейки, не число отдельных домов: этажи и крылья могут иметь собственные ячейки.

[Общая методика и ограничения](../MORROWIND_BUILDING_FIT.md) · [Вся таблица](ALL_BUILDINGS.csv) · [Источники и замеры](../../assets/building_fit/world_20261115.json).

Статусы: INCOMPLETE: 5, NONBUILDING / UNDERGROUND: 1, REVIEW: 12, SAMPLED FIT: 4, UNRESOLVED: 7.

## Все ячейки поселения

Числа в двух колонках проб — количество точек, не площадь и не число дефектов. REVIEW означает необходимость разбора. Сигналы при составном корпусе или цепочке переходов особенно зависят от привязки.

| Интерьер | Статус | Уличных дверей | За корпусом >128 ед., проб | Выше крыши >64 ед., проб | Примечание |
|---|---|---:|---:|---:|---|
| Aidanat Camp, Abassel's Yurt | INCOMPLETE — неполные данные | 1 | 0 | 0 | Неполное покрытие пола, потолка или грунта |
| Alen Ancestral Tomb | REVIEW — требуется разбор | 1 | 0 | 1 | Высотный сигнал до 180 ед. |
| Ashanammu | UNRESOLVED — не удалось совместить | 1 | — | — | No exterior architectural body near entry |
| Ashinabi | UNRESOLVED — не удалось совместить | 2 | — | — | No exterior architectural body near entry |
| Ashinabi, Smuggler Den | Подземелье / связанная неархитектурная ячейка | 0 | — | — | В поддержанной выборке предупреждений нет |
| Ashir-Dan | UNRESOLVED — не удалось совместить | 1 | — | — | No exterior architectural body near entry |
| Drulene Falen's Hut | REVIEW — требуется разбор | 1 | 0 | 32 | Высотный сигнал до 269 ед. |
| Falas Ancestral Tomb | SAMPLED FIT — без сигналов в пробах | 1 | 0 | 0 | В поддержанной выборке предупреждений нет |
| Forgotten Shipwreck | REVIEW — требуется разбор | 1 | 0 | 0 | Неполное покрытие пола, потолка или грунта |
| Ginith Ancestral Tomb | SAMPLED FIT — без сигналов в пробах | 1 | 0 | 0 | В поддержанной выборке предупреждений нет |
| Hleran Ancestral Tomb | REVIEW — требуется разбор | 1 | 82 | 3 | Выход за корпус до 2704 ед.; Высотный сигнал до 197 ед. |
| Indalen Ancestral Tomb | SAMPLED FIT — без сигналов в пробах | 1 | 0 | 0 | В поддержанной выборке предупреждений нет |
| Llervu Ancestral Tomb | REVIEW — требуется разбор | 1 | 0 | 6 | Высотный сигнал до 247 ед. |
| Mat | UNRESOLVED — не удалось совместить | 1 | — | — | No exterior architectural body near entry |
| Mila-Nipal, Manat's Yurt | INCOMPLETE — неполные данные | 1 | 0 | 0 | Неполное покрытие пола, потолка или грунта |
| Milk | UNRESOLVED — не удалось совместить | 1 | — | — | No exterior architectural body near entry |
| Randas Ancestral Tomb | REVIEW — требуется разбор | 1 | 19 | 3 | Выход за корпус до 1892 ед.; Высотный сигнал до 196 ед. |
| Reloth Ancestral Tomb | REVIEW — требуется разбор | 1 | 6 | 0 | Выход за корпус до 2393 ед. |
| Rethandus Ancestral Tomb | REVIEW — требуется разбор | 1 | 1698 | 0 | Выход за корпус до 5730 ед. |
| Salothan Ancestral Tomb | REVIEW — требуется разбор | 1 | 55 | 3 | Выход за корпус до 2737 ед.; Высотный сигнал до 199 ед. |
| Salothran Ancestral Tomb | INCOMPLETE — неполные данные | 1 | 0 | 0 | Неполное покрытие пола, потолка или грунта |
| Shashmanu Camp, Anit's Yurt | INCOMPLETE — неполные данные | 1 | 0 | 0 | Неполное покрытие пола, потолка или грунта |
| Sjorvar Horse-Mouth's House | INCOMPLETE — неполные данные | 1 | 0 | 0 | Неполное покрытие пола, потолка или грунта |
| Telvayn Ancestral Tomb | REVIEW — требуется разбор | 1 | 679 | 0 | Выход за корпус до 3662 ед. |
| Tharys Ancestral Tomb | REVIEW — требуется разбор | 1 | 0 | 2 | Высотный сигнал до 196 ед. |
| Unmarked Shipwreck, Lower Level | UNRESOLVED — не удалось совместить | 0 | — | — | No usable reciprocal route to street geometry |
| Unmarked Shipwreck, Upper Level | UNRESOLVED — не удалось совместить | 1 | — | — | Ambiguous door plane morrowind.esm:0370c8 |
| Uveran Ancestral Tomb | SAMPLED FIT — без сигналов в пробах | 1 | 0 | 0 | В поддержанной выборке предупреждений нет |
| Veloth Ancestral Tomb | REVIEW — требуется разбор | 1 | 47 | 0 | Выход за корпус до 2111 ед. |

Никакие исправления здания этим аудитом не применялись. Окна, пересечения соседних квартир, мебель и маршруты требуют отдельной проверки.
