# Эбенгард — соответствие интерьеров наружным корпусам

**2026-11-15 · расчёт текущей сборки TESTED; нативный осмотр UNTESTED.**

В реестре 17 интерьерных ячеек: архитектурных 17, с рассчитанными пробами 14. Это ячейки, не число отдельных домов: этажи и крылья могут иметь собственные ячейки.

[Общая методика и ограничения](../MORROWIND_BUILDING_FIT.md) · [Вся таблица](ALL_BUILDINGS.csv) · [Источники и замеры](../../assets/building_fit/world_20261115.json).

Статусы: REVIEW: 14, UNRESOLVED: 3.

![Расчётные планы](../../assets/building_fit/ebonheart.jpg)

## Сопоставимые входы: разница высот

Пары взаимных переходов; одинаковая модель и масштаб на каждой стороне. Измерены нижние точки моделей. Глубина дверных ниш не устраняет разницу подъёмов. Условные стадии постройки и необычные пороги требуют проверки в игре.

| Интерьер | Наружный подъём | Внутренний подъём | Разница | Пары уличных дверей |
|---|---:|---:|---:|---|
| Ebonheart, Hawkmoth Towers | -188.27 | 608.00 | +796.27 | morrowind.esm:01eb16 / morrowind.esm:01eb18 |
| Ebonheart, Hawkmoth Towers | -176.83 | 608.00 | +784.83 | morrowind.esm:01eb16 / morrowind.esm:02265c |
| Ebonheart, Hawkmoth Towers | -930.44 | -160.00 | +770.44 | morrowind.esm:01eade / morrowind.esm:01eb18 |
| Ebonheart, Hawkmoth Towers | -919.00 | -160.00 | +759.00 | morrowind.esm:01eade / morrowind.esm:02265c |
| Ebonheart, Hawkmoth Towers | -929.32 | -176.00 | +753.32 | morrowind.esm:01eadc / morrowind.esm:01eb18 |
| Ebonheart, Hawkmoth Towers | -917.88 | -176.00 | +741.88 | morrowind.esm:01eadc / morrowind.esm:02265c |
| Ebonheart, Hawkmoth Towers | 236.11 | -448.00 | -684.11 | morrowind.esm:01eb18 / morrowind.esm:01e6a1 |
| Ebonheart, Hawkmoth Towers | 224.66 | -448.00 | -672.66 | morrowind.esm:02265c / morrowind.esm:01e6a1 |
| Ebonheart, Hawkmoth Towers | 478.96 | -192.00 | -670.96 | morrowind.esm:01eb18 / morrowind.esm:01ead7 |
| Ebonheart, Hawkmoth Towers | 478.47 | -192.00 | -670.47 | morrowind.esm:01eb18 / morrowind.esm:01ead5 |
| Ebonheart, Hawkmoth Towers | 467.52 | -192.00 | -659.52 | morrowind.esm:02265c / morrowind.esm:01ead7 |
| Ebonheart, Hawkmoth Towers | 467.03 | -192.00 | -659.03 | morrowind.esm:02265c / morrowind.esm:01ead5 |
| Ebonheart, Hawkmoth Towers | -252.87 | 352.00 | +604.87 | morrowind.esm:02265e / morrowind.esm:01eb18 |
| Ebonheart, Hawkmoth Towers | -241.42 | 352.00 | +593.42 | morrowind.esm:02265e / morrowind.esm:02265c |
| Ebonheart, East Empire South Warehouse | 628.41 | 96.00 | -532.41 | morrowind.esm:01e654 / morrowind.esm:01e619 |
| Ebonheart, East Empire South Warehouse | 562.84 | 96.00 | -466.84 | morrowind.esm:01e654 / morrowind.esm:01e63c |
| Ebonheart, Hawkmoth Towers | -247.61 | 160.00 | +407.61 | morrowind.esm:01eb16 / morrowind.esm:01ead9 |
| Ebonheart, Hawkmoth Towers | -59.35 | -448.00 | -388.65 | morrowind.esm:01eb18 / morrowind.esm:01ead9 |
| Ebonheart, Hawkmoth Towers | -989.79 | -608.00 | +381.79 | morrowind.esm:01eade / morrowind.esm:01ead9 |
| Ebonheart, Hawkmoth Towers | -70.79 | -448.00 | -377.21 | morrowind.esm:02265c / morrowind.esm:01ead9 |
| Ebonheart, Hawkmoth Towers | -988.67 | -624.00 | +364.67 | morrowind.esm:01eadc / morrowind.esm:01ead9 |
| Ebonheart, East Empire South Warehouse | 557.61 | 256.00 | -301.61 | morrowind.esm:01e654 / morrowind.esm:01eabf |
| Ebonheart, East Empire South Warehouse | 140.00 | -160.00 | -300.00 | morrowind.esm:01e654 / morrowind.esm:01e616 |
| Ebonheart, Hawkmoth Towers | -295.45 | 0.00 | +295.45 | morrowind.esm:01e6a1 / morrowind.esm:01ead9 |
| Ebonheart, East Empire South Warehouse | 126.93 | -160.00 | -286.93 | morrowind.esm:01e654 / morrowind.esm:02053c |
| Ebonheart, Hawkmoth Towers | -538.31 | -256.00 | +282.31 | morrowind.esm:01ead7 / morrowind.esm:01ead9 |
| Ebonheart, Hawkmoth Towers | -537.82 | -256.00 | +281.82 | morrowind.esm:01ead5 / morrowind.esm:01ead9 |
| Ebonheart, Grand Council Chambers | -9.64 | -256.00 | -246.36 | morrowind.esm:01eb06 / morrowind.esm:01e690 |
| Ebonheart, Grand Council Chambers | -10.13 | -256.00 | -245.87 | morrowind.esm:01eb06 / morrowind.esm:01e693 |
| Ebonheart, East Empire South Warehouse | 501.48 | 256.00 | -245.48 | morrowind.esm:02053c / morrowind.esm:01e619 |
| Ebonheart, East Empire South Warehouse | -488.41 | -256.00 | +232.41 | morrowind.esm:01e619 / morrowind.esm:01e616 |
| Ebonheart, East Empire South Warehouse | 70.80 | -160.00 | -230.80 | morrowind.esm:01eabf / morrowind.esm:01e619 |
| Ebonheart, Hawkmoth Towers | -312.21 | -96.00 | +216.21 | morrowind.esm:02265e / morrowind.esm:01ead9 |
| Ebonheart, Hawkmoth Legion Garrison | 448.00 | 640.00 | +192.00 | morrowind.esm:01e68d / morrowind.esm:01e6a3 |
| Ebonheart, Hawkmoth Legion Garrison | 448.00 | 640.00 | +192.00 | morrowind.esm:01e68d / morrowind.esm:01e6a5 |
| Ebonheart, Hawkmoth Towers | -64.60 | -256.00 | -191.40 | morrowind.esm:02265e / morrowind.esm:01eb16 |
| Ebonheart, East Empire South Warehouse | -435.91 | -256.00 | +179.91 | morrowind.esm:01e63c / morrowind.esm:02053c |
| Ebonheart, East Empire South Warehouse | -422.84 | -256.00 | +166.84 | morrowind.esm:01e63c / morrowind.esm:01e616 |
| Ebonheart, Hawkmoth Towers | -677.58 | -512.00 | +165.58 | morrowind.esm:01eade / morrowind.esm:02265e |
| Ebonheart, East Empire South Warehouse | 5.23 | -160.00 | -165.23 | morrowind.esm:01eabf / morrowind.esm:01e63c |
| Ebonheart, Hawkmoth Legion Garrison | 485.68 | 640.00 | +154.32 | morrowind.esm:01e68d / morrowind.esm:01e69f |
| Ebonheart, Hawkmoth Towers | 676.45 | 528.00 | -148.45 | morrowind.esm:02265e / morrowind.esm:01eadc |
| Ebonheart, East Empire Company Hall | 138.55 | 0.00 | -138.55 | morrowind.esm:01e64c / morrowind.esm:022659 |
| Ebonheart, Hawkmoth Towers | 290.21 | 416.00 | +125.79 | morrowind.esm:01eb16 / morrowind.esm:01ead5 |
| Ebonheart, Hawkmoth Towers | 290.70 | 416.00 | +125.30 | morrowind.esm:01eb16 / morrowind.esm:01ead7 |
| Ebonheart, Hawkmoth Towers | 47.84 | 160.00 | +112.16 | morrowind.esm:01eb16 / morrowind.esm:01e6a1 |
| Ebonheart, Hawkmoth Towers | -451.97 | -352.00 | +99.97 | morrowind.esm:01eade / morrowind.esm:01ead5 |
| Ebonheart, Hawkmoth Towers | -451.48 | -352.00 | +99.48 | morrowind.esm:01eade / morrowind.esm:01ead7 |
| Ebonheart, Hawkmoth Towers | -694.34 | -608.00 | +86.34 | morrowind.esm:01eade / morrowind.esm:01e6a1 |
| Ebonheart, Hawkmoth Towers | -450.85 | -368.00 | +82.85 | morrowind.esm:01eadc / morrowind.esm:01ead5 |
| Ebonheart, Hawkmoth Towers | -450.36 | -368.00 | +82.36 | morrowind.esm:01eadc / morrowind.esm:01ead7 |
| Ebonheart, Grand Council Chambers Tower | -432.28 | -512.00 | -79.72 | morrowind.esm:01eaf2 / morrowind.esm:01eaf4 |
| Ebonheart, Hawkmoth Towers | -16.76 | -96.00 | -79.24 | morrowind.esm:02265e / morrowind.esm:01e6a1 |
| Ebonheart, Hawkmoth Towers | -693.21 | -624.00 | +69.21 | morrowind.esm:01eadc / morrowind.esm:01e6a1 |
| Ebonheart, Hawkmoth Towers | 226.10 | 160.00 | -66.10 | morrowind.esm:02265e / morrowind.esm:01ead7 |
| Ebonheart, Hawkmoth Towers | 225.61 | 160.00 | -65.61 | morrowind.esm:02265e / morrowind.esm:01ead5 |
| Ebonheart, East Empire South Warehouse | 65.57 | 0.00 | -65.57 | morrowind.esm:01e63c / morrowind.esm:01e619 |

## Все ячейки поселения

Числа в двух колонках проб — количество точек, не площадь и не число дефектов. REVIEW означает необходимость разбора. Сигналы при составном корпусе или цепочке переходов особенно зависят от привязки.

| Интерьер | Статус | Уличных дверей | За корпусом >128 ед., проб | Выше крыши >64 ед., проб | Примечание |
|---|---|---:|---:|---:|---|
| Chun-Ook, Cabin | REVIEW — требуется разбор | 1 | 0 | 13 | Высотный сигнал до 171 ед.; Неполное покрытие пола, потолка или грунта |
| Chun-Ook, Lower Level | UNRESOLVED — не удалось совместить | 0 | — | — | No usable reciprocal route to street geometry |
| Chun-Ook, Upper Level | UNRESOLVED — не удалось совместить | 1 | — | — | Ambiguous door plane morrowind.esm:0489f0 |
| Ebonheart, Argonian Mission | REVIEW — требуется разбор | 1 | 349 | 0 | Выход за корпус до 1226 ед. |
| Ebonheart, East Empire Company Hall | REVIEW — требуется разбор | 2 | 78 | 0 | Разная высота между сопоставимыми входами; Выход за корпус до 394 ед.; Составной корпус: назначение предварительное |
| Ebonheart, East Empire North Warehouse | REVIEW — требуется разбор | 1 | 0 | 0 | Составной корпус: назначение предварительное |
| Ebonheart, East Empire South Warehouse | REVIEW — требуется разбор | 9 | 273 | 9 | Разная высота между сопоставимыми входами; Выход за корпус до 4901 ед.; Высотный сигнал до 98 ед.; Составной корпус: назначение предварительное |
| Ebonheart, Grand Council Chambers | REVIEW — требуется разбор | 7 | 379 | 32 | Разная высота между сопоставимыми входами; Выход за корпус до 521 ед.; Высотный сигнал до 312 ед.; Составной корпус: назначение предварительное |
| Ebonheart, Grand Council Chambers Tower | REVIEW — требуется разбор | 2 | 0 | 77 | Разная высота между сопоставимыми входами; Высотный сигнал до 1218 ед.; Составной корпус: назначение предварительное |
| Ebonheart, Hawkmoth Legion Garrison | REVIEW — требуется разбор | 5 | 421 | 0 | Разная высота между сопоставимыми входами; Выход за корпус до 869 ед. |
| Ebonheart, Hawkmoth Towers | REVIEW — требуется разбор | 14 | 716 | 0 | Разная высота между сопоставимыми входами; Выход за корпус до 2896 ед.; Составной корпус: назначение предварительное |
| Ebonheart, Imperial Chapels | REVIEW — требуется разбор | 1 | 218 | 0 | Выход за корпус до 1333 ед. |
| Ebonheart, Imperial Commission | REVIEW — требуется разбор | 0 | 939 | 0 | Выход за корпус до 1764 ед.; Составной корпус: назначение предварительное; Цепочка внутренних переходов: 1 |
| Ebonheart, Imperial Guard Garrison | REVIEW — требуется разбор | 0 | 641 | 0 | Выход за корпус до 1665 ед.; Составной корпус: назначение предварительное; Цепочка внутренних переходов: 2 |
| Ebonheart, Six Fishes | REVIEW — требуется разбор | 1 | 172 | 0 | Выход за корпус до 511 ед. |
| Ebonheart, Skyrim Mission | REVIEW — требуется разбор | 1 | 127 | 0 | Выход за корпус до 427 ед.; Составной корпус: назначение предварительное |
| Ebonheart, Underground Caves | UNRESOLVED — не удалось совместить | 1 | — | — | No architectural floor band large enough for samples |

Никакие исправления здания этим аудитом не применялись. Окна, пересечения соседних квартир, мебель и маршруты требуют отдельной проверки.
