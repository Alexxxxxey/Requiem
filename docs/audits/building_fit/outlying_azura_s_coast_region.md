# outlying: Azura's Coast Region — соответствие интерьеров наружным корпусам

**2026-11-15 · расчёт текущей сборки TESTED; нативный осмотр UNTESTED.**

В реестре 64 интерьерных ячеек: архитектурных 62, с рассчитанными пробами 36. Это ячейки, не число отдельных домов: этажи и крылья могут иметь собственные ячейки.

[Общая методика и ограничения](../MORROWIND_BUILDING_FIT.md) · [Вся таблица](ALL_BUILDINGS.csv) · [Источники и замеры](../../assets/building_fit/world_20261115.json).

Статусы: BELOW GROUND: 1, INCOMPLETE: 6, NONBUILDING / UNDERGROUND: 2, REVIEW: 26, SAMPLED FIT: 3, UNRESOLVED: 26.

## Все ячейки поселения

Числа в двух колонках проб — количество точек, не площадь и не число дефектов. REVIEW означает необходимость разбора. Сигналы при составном корпусе или цепочке переходов особенно зависят от привязки.

| Интерьер | Статус | Уличных дверей | За корпусом >128 ед., проб | Выше крыши >64 ед., проб | Примечание |
|---|---|---:|---:|---:|---|
| Abanabi | UNRESOLVED — не удалось совместить | 1 | — | — | No exterior architectural body near entry |
| Abebaal Egg Mine | UNRESOLVED — не удалось совместить | 1 | — | — | No exterior architectural body near entry |
| Aharnabi | UNRESOLVED — не удалось совместить | 1 | — | — | No exterior architectural body near entry |
| Andalen Ancestral Tomb | REVIEW — требуется разбор | 1 | 3 | 3 | Выход за корпус до 1826 ед.; Высотный сигнал до 198 ед. |
| Arano Ancestral Tomb | REVIEW — требуется разбор | 1 | 0 | 0 | Небольшое краевое/высотное расхождение |
| Arenim Ancestral Tomb | REVIEW — требуется разбор | 1 | 22 | 1 | Выход за корпус до 2545 ед.; Высотный сигнал до 197 ед. |
| Arys Ancestral Tomb | SAMPLED FIT — без сигналов в пробах | 1 | 0 | 0 | В поддержанной выборке предупреждений нет |
| Ashamanu Camp, Kausha's Yurt | INCOMPLETE — неполные данные | 1 | 0 | 0 | Неполное покрытие пола, потолка или грунта |
| Ashirbadon | UNRESOLVED — не удалось совместить | 1 | — | — | No exterior architectural body near entry |
| Baram Ancestral Tomb | REVIEW — требуется разбор | 1 | 60 | 0 | Выход за корпус до 4873 ед. |
| Bensiberib Camp, Odaishah's Yurt | INCOMPLETE — неполные данные | 1 | 0 | 0 | Неполное покрытие пола, потолка или грунта |
| Beran Ancestral Tomb | INCOMPLETE — неполные данные | 1 | 0 | 0 | Неполное покрытие пола, потолка или грунта |
| Deserted Shipwreck, Cabin | REVIEW — требуется разбор | 1 | 1 | 0 | Выход за корпус до 181 ед.; Неполное покрытие пола, потолка или грунта |
| Deserted Shipwreck, Lower Level | UNRESOLVED — не удалось совместить | 0 | — | — | No usable reciprocal route to street geometry |
| Deserted Shipwreck, Upper Level | UNRESOLVED — не удалось совместить | 1 | — | — | Ambiguous door plane morrowind.esm:030292 |
| Dreloth Ancestral Tomb | REVIEW — требуется разбор | 1 | 0 | 1 | Высотный сигнал до 197 ед. |
| Forgotten Vaults of Anudnabia, Forge of Hilbongard | Подземелье / связанная неархитектурная ячейка | 0 | — | — | В поддержанной выборке предупреждений нет |
| Hanud | REVIEW — требуется разбор | 1 | 0 | 6 | Высотный сигнал до 245 ед.; Составной корпус: назначение предварительное |
| Hanud, Tower | REVIEW — требуется разбор | 0 | 3 | 0 | Выход за корпус до 4978 ед.; Составной корпус: назначение предварительное; Цепочка внутренних переходов: 1 |
| Hlaalu Ancestral Tomb | SAMPLED FIT — без сигналов в пробах | 1 | 0 | 0 | В поддержанной выборке предупреждений нет |
| Hlervi Ancestral Tomb | REVIEW — требуется разбор | 1 | 179 | 0 | Выход за корпус до 2003 ед. |
| Hlervu Ancestral Tomb | REVIEW — требуется разбор | 1 | 10 | 2 | Выход за корпус до 1183 ед.; Высотный сигнал до 194 ед. |
| Indoranyon | UNRESOLVED — не удалось совместить | 1 | — | — | No reciprocal street door |
| Indoranyon, Propylon Chamber | REVIEW — требуется разбор | 1 | 0 | 82 | Высотный сигнал до 642 ед.; Составной корпус: назначение предварительное |
| Kaushtababi Camp, Adibael's Yurt | INCOMPLETE — неполные данные | 1 | 0 | 0 | Неполное покрытие пола, потолка или грунта |
| Kumarahaz | UNRESOLVED — не удалось совместить | 1 | — | — | No exterior architectural body near entry |
| Lonely Shipwreck, Cabin | UNRESOLVED — не удалось совместить | 1 | — | — | Ambiguous door plane morrowind.esm:03704e |
| Lonely Shipwreck, Lower Level | UNRESOLVED — не удалось совместить | 0 | — | — | No usable reciprocal route to street geometry |
| Lonely Shipwreck, Upper Level | UNRESOLVED — не удалось совместить | 1 | — | — | Ambiguous door plane morrowind.esm:03704d |
| Lonesome Shipwreck, Cabin | REVIEW — требуется разбор | 1 | 1 | 0 | Выход за корпус до 178 ед.; Неполное покрытие пола, потолка или грунта |
| Lonesome Shipwreck, Lower Level | UNRESOLVED — не удалось совместить | 0 | — | — | No usable reciprocal route to street geometry |
| Lonesome Shipwreck, Upper Level | UNRESOLVED — не удалось совместить | 1 | — | — | Ambiguous door plane morrowind.esm:037068 |
| Lost Shipwreck, Cabin | UNRESOLVED — не удалось совместить | 1 | — | — | Ambiguous door plane morrowind.esm:03705a |
| Lost Shipwreck, Lower Level | UNRESOLVED — не удалось совместить | 0 | — | — | No usable reciprocal route to street geometry |
| Lost Shipwreck, Upper Level | UNRESOLVED — не удалось совместить | 1 | — | — | Ambiguous door plane morrowind.esm:037059 |
| Maba-Ilu | UNRESOLVED — не удалось совместить | 1 | — | — | No exterior architectural body near entry |
| Marvani Ancestral Tomb | REVIEW — требуется разбор | 1 | 178 | 1 | Выход за корпус до 2649 ед.; Высотный сигнал до 198 ед. |
| Masseranit | UNRESOLVED — не удалось совместить | 1 | — | — | No exterior architectural body near entry |
| Mawia | REVIEW — требуется разбор | 1 | 145 | 150 | Выход за корпус до 398 ед.; Высотный сигнал до 839 ед.; Составной корпус: назначение предварительное |
| Minabi | Подземелье / связанная неархитектурная ячейка | 1 | — | — | В поддержанной выборке предупреждений нет |
| Minabi, Bandit Lair | UNRESOLVED — не удалось совместить | 0 | — | — | No usable reciprocal route to street geometry |
| Odirniran | REVIEW — требуется разбор | 1 | 338 | 5 | Выход за корпус до 3111 ед.; Высотный сигнал до 245 ед. |
| Odirniran, Tower | REVIEW — требуется разбор | 0 | 2268 | 0 | Выход за корпус до 6820 ед.; Цепочка внутренних переходов: 1 |
| Omaren Ancestral Tomb | REVIEW — требуется разбор | 1 | 101 | 0 | Выход за корпус до 3718 ед. |
| Prelude Shipwreck, Cabin | REVIEW — требуется разбор | 1 | 5 | 0 | Выход за корпус до 227 ед.; Неполное покрытие пола, потолка или грунта |
| Prelude Shipwreck, Lower Level | UNRESOLVED — не удалось совместить | 0 | — | — | No usable reciprocal route to street geometry |
| Prelude Shipwreck, Upper Level | UNRESOLVED — не удалось совместить | 1 | — | — | Ambiguous door plane morrowind.esm:03706b |
| Ravel Ancestral Tomb | SAMPLED FIT — без сигналов в пробах | 1 | 0 | 0 | В поддержанной выборке предупреждений нет |
| Raviro Ancestral Tomb | REVIEW — требуется разбор | 1 | 0 | 1 | Высотный сигнал до 198 ед. |
| Redas Ancestral Tomb | REVIEW — требуется разбор | 1 | 382 | 0 | Выход за корпус до 4282 ед. |
| Releth Ancestral Tomb | REVIEW — требуется разбор | 1 | 258 | 0 | Выход за корпус до 2808 ед. |
| Sadryon Ancestral Tomb | REVIEW — требуется разбор | 1 | 122 | 1 | Выход за корпус до 2608 ед.; Высотный сигнал до 163 ед. |
| Sanni | REVIEW — требуется разбор | 1 | 730 | 8 | Выход за корпус до 2516 ед.; Высотный сигнал до 245 ед. |
| Savel Ancestral Tomb | REVIEW — требуется разбор | 1 | 122 | 0 | Выход за корпус до 2498 ед. |
| Sobitbael Camp, Mal's Yurt | INCOMPLETE — неполные данные | 1 | 0 | 0 | Неполное покрытие пола, потолка или грунта |
| Strange Shipwreck, Cabin | REVIEW — требуется разбор | 1 | 4 | 0 | Выход за корпус до 223 ед.; Неполное покрытие пола, потолка или грунта |
| Strange Shipwreck, Lower Level | UNRESOLVED — не удалось совместить | 0 | — | — | No usable reciprocal route to street geometry |
| Strange Shipwreck, Upper Level | UNRESOLVED — не удалось совместить | 1 | — | — | Ambiguous door plane morrowind.esm:037047 |
| Tukushapal | BELOW GROUND — пробы под грунтом | 0 | 0 | 0 | Цепочка внутренних переходов: 1 |
| Tukushapal, Sepulcher | INCOMPLETE — неполные данные | 0 | 0 | 0 | Неполное покрытие пола, потолка или грунта; Цепочка внутренних переходов: 2 |
| Unknown Shipwreck, Cabin | UNRESOLVED — не удалось совместить | 1 | — | — | No exterior architectural body near entry |
| Unknown Shipwreck, Lower Level | UNRESOLVED — не удалось совместить | 0 | — | — | No usable reciprocal route to street geometry |
| Unknown Shipwreck, Upper Level | UNRESOLVED — не удалось совместить | 1 | — | — | Ambiguous door plane morrowind.esm:037054 |
| Verelnim Ancestral Tomb | REVIEW — требуется разбор | 1 | 1452 | 1 | Выход за корпус до 4759 ед.; Высотный сигнал до 180 ед. |

Никакие исправления здания этим аудитом не применялись. Окна, пересечения соседних квартир, мебель и маршруты требуют отдельной проверки.
