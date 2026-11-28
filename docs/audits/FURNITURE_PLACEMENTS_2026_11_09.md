# Аудит размещённой мебели — 2026-11-09

**TESTED: автоматический геометрический прогон и запуск клипов в OpenMW 0.51.**
Получен результат для всех 5,949 размещений Morrowind.esm в 904 ячейках. Проверяются реальные объекты по FormId, с их загруженными игровыми трансформами и окружением. Дополнения не входят в выборку. Записи и ресурсы берутся из текущего набора файлов игры.

Геометрический прогон запускает отдельный новый мир с отключёнными игровыми Lua-манифестами. Используются существующие bed_motion/chair_motion, два обычных NPC с разными скелетами, десять поз из поставляемых KF и нативные лучи вдоль костей тела. Для принятого варианта координаты костей рассчитываются из KF и целевого мирового трансформа позы. Клип запускается в трёх точках; подтверждается активная группа нижней части тела. Используется публичный [OpenMW Animation API](https://openmw.readthedocs.io/en/openmw-0.51.0/reference/lua-scripting/openmw_animation.html). Кровать проверяется с обеих сторон, с тремя штатными смещениями подхода и на обеих койках, если они поддержаны. Для стула/скамейки проверяются четыре положения подхода. Размещения мебели в пустую тестовую комнату не переносятся.

Проверенных вариантов: **13,967**; нативных запусков клипов: **41,901**. Отсутствующих/неактивных клипов и тайм-аутов в завершённом прогоне не выявлено.

| Статус | Размещений | Значение |
|---|---:|---|
| PASS | 1741 | Проверенные варианты прошли выбранные геометрические/анимационные проверки. |
| FAIL | 1261 | Автоматический кандидат на пересечение или разворот относительно подушек; требует разбора. |
| BLOCKED | 2134 | Не получено допустимого места среди проверенных сторон/смещений/подходов на обоих скелетах. |
| WARN | 8 | Посадка найдена только для одного из двух скелетов. |
| UNSUPPORTED | 802 | Объект не поддержан текущим контроллером мебели. |
| DISABLED | 3 | Объект выключен в тестовом мире; поза не проверена. |

## Исправления и повторные проверки

После полного прогона повторно проверены 29 объектов в покоях Морвейн, лавках Блонии и Тувесо, доме Болдрисы и «Южной стене». Их новые результаты включены в итоговую таблицу. Для четырёх точечных разворотов (две односпальные кровати Морвейн, Тувесо и Болдриса) повтор подтвердил направление головы; прочие замечания к переходам сохраняются в списке. Сон в двуспальной кровати Морвейн и в кровати Блонии проверен отдельно в полном игровом профиле. Скамейка «Южной стены» 0x05c7f0 после исправления выбора пространства для ног прошла на обоих скелетах.

Все кровати дополнительно проверяются с теми же тремя смещениями у борта, которые теперь использует NPC; отсутствие подходящего варианта учитывается как BLOCKED. Сон после выгрузки комнаты дополнительно получил регрессию: при смене стороны обновляются и клип, и физический поворот. Система наблюдения уступает управление NPC на мебели. Морвейн явно назначена её собственная двуспальная кровать 0x0204d4; исходное владение не менялось.

**Полный игровой профиль, отдельная копия сохранения:** PASS: четыре спящих NPC и устойчивый поворот Морвейн при слуховых сигналах.

## Пределы проверки

FAIL — список кандидатов, а не подтверждение каждого визуального дефекта. Результат лучей по костям зависит от геометрии коллизии и не охватывает все вершины одежды/тела. Сама целевая мебель исключена из этих лучей: её допустимый контакт и вход оценивает штатный контроллер. Непрерывные походы всех NPC к мебели, полный физический цикл каждой посадки, все расы/масштабы/реплейсеры и визуальная приёмка всех вариантов остаются UNTESTED. Присутствие подушки рядом ещё требует проверки её назначения; соседняя декоративная подушка может создать неоднозначный кандидат. Политика слуха/квестов и все игровые Lua-системы в новом геометрическом мире не воспроизводятся. Эти взаимодействия проверяются отдельно на полном профиле. Пользовательские сохранения, установленные зависимости и расстановка в игровых файлах не изменялись.

Полный реестр всех объектов и деталей: [FURNITURE_PLACEMENTS_2026_11_09.json](FURNITURE_PLACEMENTS_2026_11_09.json).

## Неподдержанные модели

| Модель | Количество |
|---|---:|
| `f/active_de_bed_28.nif` | 6 |
| `f/furn_dwrv_bed00.nif` | 16 |
| `f/furn_kneeling_stool_01.nif` | 780 |

780 коленных подставок предназначены для молитвы и не являются обычными стульями. Остальные 22 — статические модели кроватей, для которых текущий bed-контроллер требует Activator.

## Кровати без найденного бокового подхода — 7

| Ref | Ячейка | Объект | Замечание |
|---|---|---|---|
| `0x00e0d8` | balmora, astius hanotepelus' house | `active_de_p_bed_14` | Проверены обе стороны и смещения 0/-24/+24; в тесте не найден разрешённый подход. |
| `0x066e27` | imperial prison ship | `active_de_bed_30` | Проверены обе стороны и смещения 0/-24/+24; в тесте не найден разрешённый подход. |
| `0x0402d2` | suran, desele's house of earthly delights | `active_de_r_bed_06` | Проверены обе стороны и смещения 0/-24/+24; в тесте не найден разрешённый подход. |
| `0x030c5c` | vos, dreynos elvul's farmhouse | `active_de_p_bed_11` | Проверены обе стороны и смещения 0/-24/+24; в тесте не найден разрешённый подход. |
| `0x030c9c` | vos, ienasa radas's farmhouse | `active_de_r_bed_01` | Проверены обе стороны и смещения 0/-24/+24; в тесте не найден разрешённый подход. |
| `0x030ad9` | vos, maela kaushad's farmhouse | `active_de_p_bed_15` | Проверены обе стороны и смещения 0/-24/+24; в тесте не найден разрешённый подход. |
| `0x0560e5` | vos, runethyne andas's farmhouse | `active_de_r_bed_01` | Проверены обе стороны и смещения 0/-24/+24; в тесте не найден разрешённый подход. |

## Кандидаты на разворот к подушкам — 4

| Ref | Ячейка | Объект | Замечание |
|---|---|---|---|
| `0x01b9e7` | gnaar mok, druegh-jigger's rest | `active_de_bed_30` | FALSE_POSITIVE_OTHER_BERTH_PILLOW |
| `0x0346a2` | maar gan, mabrelle geles's hut | `active_de_bed_30` | AMBIGUOUS_CENTRAL_BOLSTER |
| `0x0130ef` | sadrith mora, vaden belas' house | `active_de_bed_30` | AMBIGUOUS_CENTRAL_BOLSTER |
| `0x030cd5` | vos, mandyn ralas's farmhouse | `active_de_bed_30` | AMBIGUOUS_CENTRAL_BOLSTER |

## Визуальная проверка направления сна

Осмотрены все 163 исходных кандидата; подтверждено и исправлено 159 разворотов. Один верхний гамак оказался ложным срабатыванием по чужой подушке; три размещения с центральным валиком остаются спорными. Эти четыре объекта сохраняют исходное направление. Для принятых поправок задан точный разворот на 180° в центральной конфигурации. Это приёмка направления сна, а не всех переходов. Покадровые сведения и снимки: [FURNITURE_VISUAL_REVIEW_2026_11_09.json](FURNITURE_VISUAL_REVIEW_2026_11_09.json).

| Ref | Ячейка | После поправки | Снимок до поправки |
|---|---|---|---|
| `0x010b5b` | ald velothi, ienas arvel's shack | native PASS | [панель 1](furniture_visual_2026_11_09/pillows/001-006.jpg) |
| `0x010b5f` | ald velothi, ienas arvel's shack | native PASS | [панель 2](furniture_visual_2026_11_09/pillows/001-006.jpg) |
| `0x067d17` | ald velothi, outpost | native PASS | [панель 3](furniture_visual_2026_11_09/pillows/001-006.jpg) |
| `0x004dca` | ald-ruhn, aryni orethi's house | native PASS | [панель 4](furniture_visual_2026_11_09/pillows/001-006.jpg) |
| `0x004d6e` | ald-ruhn, drinar varyon's house | native PASS | [панель 5](furniture_visual_2026_11_09/pillows/001-006.jpg) |
| `0x004e88` | ald-ruhn, galthragoth's house | native PASS | [панель 6](furniture_visual_2026_11_09/pillows/001-006.jpg) |
| `0x0061c3` | ald-ruhn, gildan's house | native PASS | [панель 1](furniture_visual_2026_11_09/pillows/007-012.jpg) |
| `0x020438` | ald-ruhn, goras andrelo's house | native PASS | [панель 2](furniture_visual_2026_11_09/pillows/007-012.jpg) |
| `0x0070ce` | ald-ruhn, guild of fighters | native PASS | [панель 3](furniture_visual_2026_11_09/pillows/007-012.jpg) |
| `0x00716f` | ald-ruhn, guild of mages | native PASS | [панель 4](furniture_visual_2026_11_09/pillows/007-012.jpg) |
| `0x00717e` | ald-ruhn, guild of mages | native PASS | [панель 5](furniture_visual_2026_11_09/pillows/007-012.jpg) |
| `0x04846c` | ald-ruhn, ienas sarandas's house | native PASS | [панель 6](furniture_visual_2026_11_09/pillows/007-012.jpg) |
| `0x013892` | ald-ruhn, llethri guard quarters | native PASS | [панель 1](furniture_visual_2026_11_09/pillows/013-018.jpg) |
| `0x01389e` | ald-ruhn, llethri guard quarters | native PASS | [панель 2](furniture_visual_2026_11_09/pillows/013-018.jpg) |
| `0x01389f` | ald-ruhn, llethri guard quarters | native PASS | [панель 3](furniture_visual_2026_11_09/pillows/013-018.jpg) |
| `0x0138a0` | ald-ruhn, llethri guard quarters | native PASS | [панель 4](furniture_visual_2026_11_09/pillows/013-018.jpg) |
| `0x0138a1` | ald-ruhn, llethri guard quarters | native PASS | [панель 5](furniture_visual_2026_11_09/pillows/013-018.jpg) |
| `0x0138d3` | ald-ruhn, llethri guard quarters | native PASS | [панель 6](furniture_visual_2026_11_09/pillows/013-018.jpg) |
| `0x0138da` | ald-ruhn, llethri guard quarters | native PASS | [панель 1](furniture_visual_2026_11_09/pillows/019-024.jpg) |
| `0x04b35d` | ald-ruhn, llethri guard quarters | native PASS | [панель 2](furniture_visual_2026_11_09/pillows/019-024.jpg) |
| `0x00757e` | ald-ruhn, ramoran manor | native PASS | [панель 3](furniture_visual_2026_11_09/pillows/019-024.jpg) |
| `0x007585` | ald-ruhn, ramoran manor | native PASS | [панель 4](furniture_visual_2026_11_09/pillows/019-024.jpg) |
| `0x00758c` | ald-ruhn, ramoran manor | native PASS | [панель 5](furniture_visual_2026_11_09/pillows/019-024.jpg) |
| `0x0075f4` | ald-ruhn, ramoran manor | native PASS | [панель 6](furniture_visual_2026_11_09/pillows/019-024.jpg) |
| `0x013a3b` | ald-ruhn, ramoran private quarters | native PASS | [панель 1](furniture_visual_2026_11_09/pillows/025-030.jpg) |
| `0x013a82` | ald-ruhn, ramoran private quarters | native PASS | [панель 2](furniture_visual_2026_11_09/pillows/025-030.jpg) |
| `0x013a8e` | ald-ruhn, ramoran private quarters | native PASS | [панель 3](furniture_visual_2026_11_09/pillows/025-030.jpg) |
| `0x013add` | ald-ruhn, ramoran private quarters | native PASS | [панель 4](furniture_visual_2026_11_09/pillows/025-030.jpg) |
| `0x013b34` | ald-ruhn, sarethi guard quarters | native PASS | [панель 5](furniture_visual_2026_11_09/pillows/025-030.jpg) |
| `0x013b39` | ald-ruhn, sarethi guard quarters | native PASS | [панель 6](furniture_visual_2026_11_09/pillows/025-030.jpg) |
| `0x013b66` | ald-ruhn, sarethi guard quarters | native PASS | [панель 1](furniture_visual_2026_11_09/pillows/031-036.jpg) |
| `0x03f786` | ald-ruhn, temple | native PASS | [панель 2](furniture_visual_2026_11_09/pillows/031-036.jpg) |
| `0x0389a3` | an abandoned shack | native PASS | [панель 3](furniture_visual_2026_11_09/pillows/031-036.jpg) |
| `0x068748` | andasreth, upper level | native PASS | [панель 4](furniture_visual_2026_11_09/pillows/031-036.jpg) |
| `0x02153f` | assernerairan, shrine | native PASS | [панель 5](furniture_visual_2026_11_09/pillows/031-036.jpg) |
| `0x058a9a` | balmora, balyn omarel's house | native PASS | [панель 6](furniture_visual_2026_11_09/pillows/031-036.jpg) |
| `0x00e210` | balmora, dralcea arethi's house | native PASS | [панель 1](furniture_visual_2026_11_09/pillows/037-042.jpg) |
| `0x04bf90` | balmora, dralosa athren's house | native PASS | [панель 2](furniture_visual_2026_11_09/pillows/037-042.jpg) |
| `0x00e2ea` | balmora, drarayne thelas' house | PASS | [панель 3](furniture_visual_2026_11_09/pillows/037-042.jpg) |
| `0x04bfb9` | balmora, itan's house | native PASS | [панель 4](furniture_visual_2026_11_09/pillows/037-042.jpg) |
| `0x00a2be` | balmora, meldor: armorer | native PASS | [панель 5](furniture_visual_2026_11_09/pillows/037-042.jpg) |
| `0x00fe78` | balmora, milie hastien: fine clothier | native PASS | [панель 6](furniture_visual_2026_11_09/pillows/037-042.jpg) |
| `0x00e1cd` | balmora, nine toes' house | native PASS | [панель 1](furniture_visual_2026_11_09/pillows/043-048.jpg) |
| `0x00e1a7` | balmora, rarayn radarys' house | native PASS | [панель 2](furniture_visual_2026_11_09/pillows/043-048.jpg) |
| `0x03b6c4` | balmora, temple | native PASS | [панель 3](furniture_visual_2026_11_09/pillows/043-048.jpg) |
| `0x03fe6d` | balmora, tsiya's house | native PASS | [панель 4](furniture_visual_2026_11_09/pillows/043-048.jpg) |
| `0x00e087` | balmora, tyermaillin's house | native PASS | [панель 5](furniture_visual_2026_11_09/pillows/043-048.jpg) |
| `0x00ff38` | balmora, vori's house | native PASS | [панель 6](furniture_visual_2026_11_09/pillows/043-048.jpg) |
| `0x033fa7` | dagon fel, fanar fork-beard's house | native PASS | [панель 1](furniture_visual_2026_11_09/pillows/049-054.jpg) |
| `0x033f1b` | dagon fel, fjorrod's house | native PASS | [панель 2](furniture_visual_2026_11_09/pillows/049-054.jpg) |
| `0x033ef2` | dagon fel, itar the gentle's house | native PASS | [панель 3](furniture_visual_2026_11_09/pillows/049-054.jpg) |
| `0x02bd43` | dren plantation, dren's villa | native PASS | [панель 4](furniture_visual_2026_11_09/pillows/049-054.jpg) |
| `0x02bc01` | dren plantation, verethi and dralor | native PASS | [панель 5](furniture_visual_2026_11_09/pillows/049-054.jpg) |
| `0x042386` | ghostgate, tower of dawn lower level | native PASS | [панель 6](furniture_visual_2026_11_09/pillows/049-054.jpg) |
| `0x042387` | ghostgate, tower of dawn lower level | native PASS | [панель 1](furniture_visual_2026_11_09/pillows/055-060.jpg) |
| `0x042389` | ghostgate, tower of dawn lower level | native PASS | [панель 2](furniture_visual_2026_11_09/pillows/055-060.jpg) |
| `0x04238c` | ghostgate, tower of dawn lower level | native PASS | [панель 3](furniture_visual_2026_11_09/pillows/055-060.jpg) |
| `0x042287` | ghostgate, tower of dusk | native PASS | [панель 4](furniture_visual_2026_11_09/pillows/055-060.jpg) |
| `0x04249d` | ghostgate, tower of dusk lower level | native PASS | [панель 5](furniture_visual_2026_11_09/pillows/055-060.jpg) |
| `0x04249e` | ghostgate, tower of dusk lower level | native PASS | [панель 6](furniture_visual_2026_11_09/pillows/055-060.jpg) |
| `0x04249f` | ghostgate, tower of dusk lower level | native PASS | [панель 1](furniture_visual_2026_11_09/pillows/061-066.jpg) |
| `0x0424dd` | ghostgate, tower of dusk lower level | native PASS | [панель 2](furniture_visual_2026_11_09/pillows/061-066.jpg) |
| `0x0424de` | ghostgate, tower of dusk lower level | native PASS | [панель 3](furniture_visual_2026_11_09/pillows/061-066.jpg) |
| `0x01b9e6` | gnaar mok, druegh-jigger's rest | PASS | [панель 4](furniture_visual_2026_11_09/pillows/061-066.jpg) |
| `0x01b9e7` | gnaar mok, druegh-jigger's rest | FALSE_POSITIVE_OTHER_BERTH_PILLOW | [панель 5](furniture_visual_2026_11_09/pillows/061-066.jpg) |
| `0x01baf9` | gnaar mok, nadene rotheran's shack | native PASS | [панель 6](furniture_visual_2026_11_09/pillows/061-066.jpg) |
| `0x01bafb` | gnaar mok, nadene rotheran's shack | native PASS | [панель 1](furniture_visual_2026_11_09/pillows/067-072.jpg) |
| `0x006136` | gnisis, almu cave dwelling | native PASS | [панель 2](furniture_visual_2026_11_09/pillows/067-072.jpg) |
| `0x009480` | gnisis, arvs-drelen | native PASS | [панель 3](furniture_visual_2026_11_09/pillows/067-072.jpg) |
| `0x00823c` | gnisis, madach tradehouse | native PASS | [панель 4](furniture_visual_2026_11_09/pillows/067-072.jpg) |
| `0x008259` | gnisis, madach tradehouse | native PASS | [панель 5](furniture_visual_2026_11_09/pillows/067-072.jpg) |
| `0x0081bb` | gnisis, mantiti cave dwelling | native PASS | [панель 6](furniture_visual_2026_11_09/pillows/067-072.jpg) |
| `0x0083dd` | gnisis, tansumiran cave dwelling | native PASS | [панель 1](furniture_visual_2026_11_09/pillows/073-078.jpg) |
| `0x0083ef` | gnisis, temple | native PASS | [панель 2](furniture_visual_2026_11_09/pillows/073-078.jpg) |
| `0x00bbe2` | gnisis, temple | native PASS | [панель 3](furniture_visual_2026_11_09/pillows/073-078.jpg) |
| `0x00818c` | gnisis, vabdas hut | native PASS | [панель 4](furniture_visual_2026_11_09/pillows/073-078.jpg) |
| `0x00bcad` | gnisis, vabdas hut | native PASS | [панель 5](furniture_visual_2026_11_09/pillows/073-078.jpg) |
| `0x01b7c7` | hanud, tower | native PASS | [панель 6](furniture_visual_2026_11_09/pillows/073-078.jpg) |
| `0x01b844` | hanud, tower | native PASS | [панель 1](furniture_visual_2026_11_09/pillows/079-084.jpg) |
| `0x01b845` | hanud, tower | native PASS | [панель 2](furniture_visual_2026_11_09/pillows/079-084.jpg) |
| `0x066db7` | imperial prison ship | native PASS | [панель 3](furniture_visual_2026_11_09/pillows/079-084.jpg) |
| `0x066db8` | imperial prison ship | native PASS | [панель 4](furniture_visual_2026_11_09/pillows/079-084.jpg) |
| `0x066df2` | imperial prison ship | native PASS | [панель 5](furniture_visual_2026_11_09/pillows/079-084.jpg) |
| `0x066df6` | imperial prison ship | native PASS | [панель 6](furniture_visual_2026_11_09/pillows/079-084.jpg) |
| `0x066e21` | imperial prison ship | native PASS | [панель 1](furniture_visual_2026_11_09/pillows/085-090.jpg) |
| `0x066e25` | imperial prison ship | native PASS | [панель 2](furniture_visual_2026_11_09/pillows/085-090.jpg) |
| `0x066e27` | imperial prison ship | native PASS | [панель 3](furniture_visual_2026_11_09/pillows/085-090.jpg) |
| `0x066e28` | imperial prison ship | native PASS | [панель 4](furniture_visual_2026_11_09/pillows/085-090.jpg) |
| `0x066e61` | imperial prison ship | native PASS | [панель 5](furniture_visual_2026_11_09/pillows/085-090.jpg) |
| `0x066e66` | imperial prison ship | native PASS | [панель 6](furniture_visual_2026_11_09/pillows/085-090.jpg) |
| `0x043200` | kaushtababi camp, adibael's yurt | native PASS | [панель 1](furniture_visual_2026_11_09/pillows/091-096.jpg) |
| `0x018d8e` | khuul, brurid's shack | native PASS | [панель 2](furniture_visual_2026_11_09/pillows/091-096.jpg) |
| `0x018d8f` | khuul, brurid's shack | native PASS | [панель 3](furniture_visual_2026_11_09/pillows/091-096.jpg) |
| `0x018d66` | khuul, helga's shack | native PASS | [панель 4](furniture_visual_2026_11_09/pillows/091-096.jpg) |
| `0x034608` | maar gan, assirari zama-rasour's hut | native PASS | [панель 5](furniture_visual_2026_11_09/pillows/091-096.jpg) |
| `0x03917a` | maar gan, guard tower 3 | native PASS | [панель 6](furniture_visual_2026_11_09/pillows/091-096.jpg) |
| `0x01a9ef` | maar gan, huleen's hut | native PASS | [панель 1](furniture_visual_2026_11_09/pillows/097-102.jpg) |
| `0x0346a2` | maar gan, mabrelle geles's hut | AMBIGUOUS_CENTRAL_BOLSTER | [панель 2](furniture_visual_2026_11_09/pillows/097-102.jpg) |
| `0x03909e` | maar gan, shrine | native PASS | [панель 3](furniture_visual_2026_11_09/pillows/097-102.jpg) |
| `0x03909f` | maar gan, shrine | native PASS | [панель 4](furniture_visual_2026_11_09/pillows/097-102.jpg) |
| `0x0345a0` | maar gan, tashpi ashibael's hut | native PASS | [панель 5](furniture_visual_2026_11_09/pillows/097-102.jpg) |
| `0x011f79` | mababi | native PASS | [панель 6](furniture_visual_2026_11_09/pillows/097-102.jpg) |
| `0x012e03` | mawia | native PASS | [панель 1](furniture_visual_2026_11_09/pillows/103-108.jpg) |
| `0x03bba6` | molag mar, saetring the nord: smith | native PASS | [панель 2](furniture_visual_2026_11_09/pillows/103-108.jpg) |
| `0x03b9b7` | molag mar, temple | native PASS | [панель 3](furniture_visual_2026_11_09/pillows/103-108.jpg) |
| `0x03bc03` | molag mar, vasesius viciulus: trader | native PASS | [панель 4](furniture_visual_2026_11_09/pillows/103-108.jpg) |
| `0x013e57` | odirniran | native PASS | [панель 5](furniture_visual_2026_11_09/pillows/103-108.jpg) |
| `0x01b8d2` | odirniran, tower | native PASS | [панель 6](furniture_visual_2026_11_09/pillows/103-108.jpg) |
| `0x0468f3` | rayna drolan's shack | native PASS | [панель 1](furniture_visual_2026_11_09/pillows/109-114.jpg) |
| `0x04286d` | rethan manor, tures' house | native PASS | [панель 2](furniture_visual_2026_11_09/pillows/109-114.jpg) |
| `0x012f5b` | sadrith mora, anis seloth: alchemist | native PASS | [панель 3](furniture_visual_2026_11_09/pillows/109-114.jpg) |
| `0x013082` | sadrith mora, fara's hole in the wall | native PASS | [панель 4](furniture_visual_2026_11_09/pillows/109-114.jpg) |
| `0x012d98` | sadrith mora, hleras gidren's house | native PASS | [панель 5](furniture_visual_2026_11_09/pillows/109-114.jpg) |
| `0x013247` | sadrith mora, llaalam madalas: mage | native PASS | [панель 6](furniture_visual_2026_11_09/pillows/109-114.jpg) |
| `0x013201` | sadrith mora, madran ulvel's house | native PASS | [панель 1](furniture_visual_2026_11_09/pillows/115-120.jpg) |
| `0x04d06d` | sadrith mora, pierlette rostorard: apothecary | native PASS | [панель 2](furniture_visual_2026_11_09/pillows/115-120.jpg) |
| `0x012f27` | sadrith mora, thervul serethi: healer | native PASS | [панель 3](furniture_visual_2026_11_09/pillows/115-120.jpg) |
| `0x05a06d` | sadrith mora, trendrus dral's house | native PASS | [панель 4](furniture_visual_2026_11_09/pillows/115-120.jpg) |
| `0x0131df` | sadrith mora, urtisa romayn's house | native PASS | [панель 5](furniture_visual_2026_11_09/pillows/115-120.jpg) |
| `0x012ee5` | sadrith mora, urtiso faryon: sorcerer | native PASS | [панель 6](furniture_visual_2026_11_09/pillows/115-120.jpg) |
| `0x0130ef` | sadrith mora, vaden belas' house | AMBIGUOUS_CENTRAL_BOLSTER | [панель 1](furniture_visual_2026_11_09/pillows/121-126.jpg) |
| `0x013187` | sadrith mora, volmyni dral's house | native PASS | [панель 2](furniture_visual_2026_11_09/pillows/121-126.jpg) |
| `0x012783` | sanni | native PASS | [панель 3](furniture_visual_2026_11_09/pillows/121-126.jpg) |
| `0x013fb5` | shara | native PASS | [панель 4](furniture_visual_2026_11_09/pillows/121-126.jpg) |
| `0x014a15` | shishara | native PASS | [панель 5](furniture_visual_2026_11_09/pillows/121-126.jpg) |
| `0x0122eb` | shishi | native PASS | [панель 6](furniture_visual_2026_11_09/pillows/121-126.jpg) |
| `0x048416` | sjorvar horse-mouth's house | native PASS | [панель 1](furniture_visual_2026_11_09/pillows/127-132.jpg) |
| `0x011e53` | sulipund | native PASS | [панель 2](furniture_visual_2026_11_09/pillows/127-132.jpg) |
| `0x040484` | suran, verara rendo: clothier | native PASS | [панель 3](furniture_visual_2026_11_09/pillows/127-132.jpg) |
| `0x057139` | tel aruhn, ferele athram: trader | native PASS | [панель 4](furniture_visual_2026_11_09/pillows/127-132.jpg) |
| `0x02e78c` | tel branora, fadase selvayn: trader | native PASS | [панель 5](furniture_visual_2026_11_09/pillows/127-132.jpg) |
| `0x02e89b` | tel branora, fedar davus's house | native PASS | [панель 6](furniture_visual_2026_11_09/pillows/127-132.jpg) |
| `0x02e90b` | tel branora, giron manas's shack | native PASS | [панель 1](furniture_visual_2026_11_09/pillows/133-138.jpg) |
| `0x02e88b` | tel branora, manos vavyn's house | native PASS | [панель 2](furniture_visual_2026_11_09/pillows/133-138.jpg) |
| `0x02e6ab` | tel branora, sethan's tradehouse | native PASS | [панель 3](furniture_visual_2026_11_09/pillows/133-138.jpg) |
| `0x058411` | tel mora, jolda: apothecary | native PASS | [панель 4](furniture_visual_2026_11_09/pillows/133-138.jpg) |
| `0x05850e` | tel mora, lower tower | native PASS | [панель 5](furniture_visual_2026_11_09/pillows/133-138.jpg) |
| `0x058591` | tel mora, nona's house | native PASS | [панель 6](furniture_visual_2026_11_09/pillows/133-138.jpg) |
| `0x07618f` | tel uvirith, menas' house | native PASS | [панель 1](furniture_visual_2026_11_09/pillows/139-144.jpg) |
| `0x0546f2` | ules manor, slavemaster's shack | native PASS | [панель 2](furniture_visual_2026_11_09/pillows/139-144.jpg) |
| `0x03d24b` | vas, tower | native PASS | [панель 3](furniture_visual_2026_11_09/pillows/139-144.jpg) |
| `0x03559f` | vivec, andilu drothan: alchemist | native PASS | [панель 4](furniture_visual_2026_11_09/pillows/139-144.jpg) |
| `0x03b320` | vivec, arena hidden area | native PASS | [панель 5](furniture_visual_2026_11_09/pillows/139-144.jpg) |
| `0x03500b` | vivec, canon quarters | native PASS | [панель 6](furniture_visual_2026_11_09/pillows/139-144.jpg) |
| `0x03500c` | vivec, canon quarters | native PASS | [панель 1](furniture_visual_2026_11_09/pillows/145-150.jpg) |
| `0x03543f` | vivec, jobasha's rare books | native PASS | [панель 2](furniture_visual_2026_11_09/pillows/145-150.jpg) |
| `0x03f89e` | vivec, lucretinaus olcinius: trader | native PASS | [панель 3](furniture_visual_2026_11_09/pillows/145-150.jpg) |
| `0x072f04` | vivec, milo's quarters | native PASS | [панель 4](furniture_visual_2026_11_09/pillows/145-150.jpg) |
| `0x035717` | vivec, miun-gei: enchanter | native PASS | [панель 5](furniture_visual_2026_11_09/pillows/145-150.jpg) |
| `0x02df48` | vivec, saren manor | native PASS | [панель 6](furniture_visual_2026_11_09/pillows/145-150.jpg) |
| `0x02dfa1` | vivec, saren manor | native PASS | [панель 1](furniture_visual_2026_11_09/pillows/151-156.jpg) |
| `0x041980` | vivec, simine fralinie: bookseller | native PASS | [панель 2](furniture_visual_2026_11_09/pillows/151-156.jpg) |
| `0x02c1f3` | vivec, st. delyn glassworker's hall | native PASS | [панель 3](furniture_visual_2026_11_09/pillows/151-156.jpg) |
| `0x02c1f6` | vivec, st. delyn glassworker's hall | native PASS | [панель 4](furniture_visual_2026_11_09/pillows/151-156.jpg) |
| `0x02c1fd` | vivec, st. delyn glassworker's hall | native PASS | [панель 5](furniture_visual_2026_11_09/pillows/151-156.jpg) |
| `0x02c1fe` | vivec, st. delyn glassworker's hall | native PASS | [панель 6](furniture_visual_2026_11_09/pillows/151-156.jpg) |
| `0x026e14` | vivec, st. delyn waist south-two | native PASS | [панель 1](furniture_visual_2026_11_09/pillows/157-162.jpg) |
| `0x0450ed` | vivec, st. olms waist south-one | native PASS | [панель 2](furniture_visual_2026_11_09/pillows/157-162.jpg) |
| `0x02c338` | vivec, the abbey of st. delyn the wise | native PASS | [панель 3](furniture_visual_2026_11_09/pillows/157-162.jpg) |
| `0x03b160` | vivec, the lizard's head | native PASS | [панель 4](furniture_visual_2026_11_09/pillows/157-162.jpg) |
| `0x030ad9` | vos, maela kaushad's farmhouse | native PASS | [панель 5](furniture_visual_2026_11_09/pillows/157-162.jpg) |
| `0x030cd5` | vos, mandyn ralas's farmhouse | AMBIGUOUS_CENTRAL_BOLSTER | [панель 6](furniture_visual_2026_11_09/pillows/157-162.jpg) |
| `0x0561dc` | vos, varo tradehouse entrance | native PASS | [панель 1](furniture_visual_2026_11_09/pillows/163-163.jpg) |

## Кандидаты на геометрические пересечения — 1260

| Ref | Ячейка | Объект | Замечание |
|---|---|---|---|
| `0x042c86` | @exterior:-1,7 | `furn_de_ex_bench_01` | CLIP 10-11:ex_redoran_building_02 @1 |
| `0x05f1df` | @exterior:-10,1 | `furn_com_p_bench_01` | CLIP 11-12:terrain @1 |
| `0x0417b6` | @exterior:-11,14 | `furn_de_ex_stool_02` | CLIP 11-12:furn_de_ex_table_02 @1 |
| `0x071b66` | @exterior:-11,14 | `furn_de_ex_stool_02` | CLIP 13-14:flora_tree_wg_01 @2 |
| `0x010a9d` | @exterior:-11,15 | `furn_de_ex_stool_02` | CLIP 11-12:terrain @1 |
| `0x04f138` | @exterior:-2,5 | `furn_com_p_bench_01` | CLIP 10-11:ex_imp_keep_01 @1 |
| `0x061421` | @exterior:-2,6 | `furn_de_ex_stool_02` | CLIP 10-11:furn_de_ex_table_02 @1 |
| `0x076301` | @exterior:-4,-4 | `furn_de_ex_stool_02` | CLIP 11-12:terrain @1 |
| `0x01e5d7` | @exterior:-4,18 | `furn_de_ex_stool_02` | CLIP 10-11:ex_ashl_tent_04 @1 |
| `0x03e549` | @exterior:-6,-5 | `furn_de_ex_bench_01` | CLIP 14-15:ex_de_shack_04 @1 |
| `0x0430fa` | @exterior:-7,17 | `furn_de_ex_stool_02` | CLIP 11-12:terrain @1 |
| `0x038522` | @exterior:-8,3 | `furn_de_ex_stool_02` | CLIP 14-15:furn_de_ex_table_02 @1 |
| `0x038532` | @exterior:-8,3 | `furn_de_ex_stool_02` | CLIP 11-12:ex_de_docks_end @3 |
| `0x03853d` | @exterior:-8,3 | `furn_de_ex_stool_02` | CLIP 10-11:ex_de_shack_01 @1 |
| `0x038573` | @exterior:-8,3 | `furn_de_ex_stool_02` | CLIP 5-6:ex_hlaalu_b_09 @1 |
| `0x0109bc` | @exterior:-9,17 | `furn_de_ex_stool_02` | CLIP 13-14:ex_de_docks_end @1 |
| `0x038971` | @exterior:-9,2 | `furn_de_ex_stool_02` | CLIP 10-11:ex_de_docks_centerb @3 |
| `0x01e4ad` | @exterior:11,16 | `furn_de_ex_stool_02` | CLIP 11-12:ex_ashl_tent_01 @1 |
| `0x01e4bb` | @exterior:11,16 | `furn_de_ex_stool_02` | CLIP 14-15:ex_ashl_tent_02 @1 |
| `0x01e44a` | @exterior:13,-1 | `furn_de_ex_stool_02` | CLIP 13-14:urn_04 @1 |
| `0x04384a` | @exterior:14,1 | `furn_de_ex_stool_02` | CLIP 11-12:barrel_01_random_pos @1 |
| `0x05b952` | @exterior:17,-6 | `active_de_bedroll` | CLIP 11-12:furn_de_firepit_f_01 @9 |
| `0x07390a` | @exterior:18,3 | `furn_de_ex_bench_01` | CLIP 2-3:ex_imp_towerb_dark_01 @1 |
| `0x04ddee` | @exterior:2,-6 | `furn_de_ex_stool_02` | CLIP 10-11:furn_de_ex_table_03 @1 |
| `0x04ddfe` | @exterior:2,-6 | `furn_de_ex_stool_02` | CLIP 10-11:furn_de_ex_table_03 @1 |
| `0x04ddff` | @exterior:2,-6 | `furn_de_ex_stool_02` | CLIP 11-12:furn_de_ex_table_03 @5 |
| `0x02bb00` | @exterior:2,-7 | `furn_de_ex_bench_01` | CLIP 10-11:ex_de_shack_02 @1 |
| `0x02bb01` | @exterior:2,-7 | `furn_de_ex_stool_02` | CLIP 11-12:terrain @1 |
| `0x02bb02` | @exterior:2,-7 | `furn_de_ex_stool_02` | CLIP 4-5:ex_de_shack_awning_02 @3 |
| `0x02bb2d` | @exterior:2,-7 | `furn_de_ex_stool_02` | CLIP 10-11:ex_hlaalu_b_09 @2 |
| `0x02bb39` | @exterior:2,-7 | `furn_de_ex_stool_02` | CLIP 10-11:furn_de_ex_table_03 @1 |
| `0x02bb42` | @exterior:2,-7 | `furn_de_ex_stool_02` | CLIP 10-11:furn_de_ex_table_03 @1 |
| `0x02bb5d` | @exterior:2,-7 | `furn_de_ex_bench_01` | CLIP 1-2:terrain @1 |
| `0x0468bd` | @exterior:3,24 | `furn_de_ex_stool_02` | CLIP 4-5:furn_de_ex_table_02 @4 |
| `0x043857` | @exterior:7,2 | `furn_de_ex_stool_02` | CLIP 14-15:de_p_chest_02_gold_50 @1 |
| `0x01e538` | @exterior:9,10 | `furn_de_ex_stool_02` | CLIP 7-8:com_basket_01_empty @4 |
| `0x017be4` | abanabi | `active_de_p_bed_28` | CLIP 11-12:ex_common_plat_lrg @1 |
| `0x017be5` | abanabi | `active_de_p_bed_28` | CLIP 11-12:ex_common_plat_lrg @1 |
| `0x04c845` | abandoned shipwreck, upper level | `active_de_bedroll` | CLIP 10-11:in_de_shipwreck_top @1 |
| `0x04ff78` | abernanit | `active_de_p_bed_28` | CLIP 11-12:ex_common_plat_lrg @1 |
| `0x05027c` | adanumuran | `active_de_p_bed_28` | CLIP 11-12:ex_common_plat_lrg @1 |
| `0x050293` | adanumuran | `active_de_bedroll` | CLIP 2-3:in_lavacave_09 @1 |
| `0x0502b0` | adanumuran | `furn_com_p_bench_01` | CLIP 2-3:in_lavacave_09 @1 |
| `0x04d4bb` | aharnabi | `active_de_p_bed_28` | CLIP 11-12:ex_common_plat_lrg @1 |
| `0x06069c` | aharnabi | `active_de_p_bed_28` | CLIP 11-12:ex_common_plat_lrg @1 |
| `0x059444` | aharunartus | `active_de_bed_29` | CLIP 11-12:in_lavacave_19 @1 |
| `0x059448` | aharunartus | `active_de_bed_29` | CLIP 10-11:in_lavacave_19 @1 |
| `0x01ff58` | ahemmusa camp, nummu's yurt | `active_de_bedroll` | CLIP 2-7:in_ashl_tent_banner_03 @4 |
| `0x061f26` | ahinipalit | `active_de_bedroll` | CLIP 11-12:de_p_chest_02_pos3 @2 |
| `0x017321` | ainat | `furn_com_pm_stool_02` | CLIP 11-12:ex_common_plat_end @3 |
| `0x05031c` | ainat | `active_de_p_bed_28` | CLIP 10-11:in_lavacave2_s_end @1 |
| `0x050321` | ainat | `furn_de_ex_stool_02` | CLIP 11-12:com_chest_02_misc01 @1 |
| `0x050336` | ainat | `active_de_bedroll` | CLIP 13-14:in_lavaboulder05 @1 |
| `0x05033a` | ainat | `furn_de_p_bench_04` | CLIP 14-15:ex_common_plat_lrg @4 |
| `0x050340` | ainat | `active_de_bedroll` | CLIP 1-2:ex_common_plat_rail @1 |
| `0x050349` | ainat | `active_de_bedroll` | CLIP 1-2:ex_common_plat_rail @1 |
| `0x063ab8` | ald sotha, lower level | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @1 |
| `0x010bae` | ald velothi, fevila bethrano's shack | `active_de_bed_30` | CLIP 11-12:in_de_shack_02 @1 |
| `0x010ae1` | ald velothi, ganus lloryn's shack | `active_de_bed_30` | CLIP 11-12:in_de_shack_05 @1 |
| `0x010b00` | ald velothi, ganus lloryn's shack | `furn_de_ex_stool_02` | CLIP 5-6:furn_de_ex_table_03 @4 |
| `0x010b5b` | ald velothi, ienas arvel's shack | `active_de_bed_29` | CLIP 11-12:in_de_shack_01 @1 |
| `0x010b5c` | ald velothi, ienas arvel's shack | `active_de_bed_30` | CLIP 11-12:in_de_shack_01 @1 |
| `0x010b5f` | ald velothi, ienas arvel's shack | `active_de_bed_30` | CLIP 2-3:crate_01_random_pos @1 |
| `0x010ba6` | ald velothi, ienas arvel's shack | `furn_de_ex_stool_02` | CLIP 14-15:furn_de_ex_stool_02 @1 |
| `0x010ba7` | ald velothi, ienas arvel's shack | `furn_de_ex_stool_02` | CLIP 13-14:furn_de_ex_table_03 @1 |
| `0x010abe` | ald velothi, lledsea relas's shack | `active_de_bed_30` | CLIP 11-12:in_de_shack_05 @1 |
| `0x067d17` | ald velothi, outpost | `active_de_pr_bed_24` | CLIP 11-12:furn_de_rug_02 @2 |
| `0x067d46` | ald velothi, outpost | `active_de_p_bed_03` | CLIP 11-12:in_redoran_hut_bfloor_02 @1 |
| `0x067d4b` | ald velothi, outpost | `active_de_p_bed_03` | CLIP 11-12:in_redoran_hut_bfloor_02 @1 |
| `0x067d7c` | ald velothi, outpost | `active_de_p_bed_28` | CLIP 11-12:in_redoran_hut_topfloor_01 @1 |
| `0x067dea` | ald velothi, outpost | `furn_de_p_stool_02` | CLIP 8-9:furn_de_bar_01 @2 |
| `0x010c01` | ald velothi, sathas rivul's shack | `furn_de_ex_stool_02` | CLIP 13-14:furn_de_ex_table_02 @1 |
| `0x010b37` | ald velothi, vireveri darethran's shack | `active_de_bed_30` | CLIP 11-12:in_de_shack_05 @2 |
| `0x010b54` | ald velothi, vireveri darethran's shack | `furn_de_ex_stool_02` | CLIP 13-14:furn_de_ex_table_03 @1 |
| `0x013464` | ald-ruhn, ald skar inn | `furn_de_p_bench_04` | CLIP 13-14:furn_de_p_table_01 @2 |
| `0x013829` | ald-ruhn, arobar manor bedrooms | `active_de_r_bed_20` | CLIP 2-3:de_r_closet_01_fcloth03 @1 |
| `0x013632` | ald-ruhn, arobar manor entrance | `furn_de_r_bench_02` | CLIP 10-11:furn_de_r_table_08 @1 |
| `0x006315` | ald-ruhn, bevene releth: clothier | `furn_de_r_bench_01` | CLIP 10-11:furn_de_r_table_03 @2 |
| `0x0481ad` | ald-ruhn, bevene releth: clothier | `furn_de_p_stool_02` | CLIP 4-5:in_redoran_hut_topfloor_01 @1 |
| `0x0481af` | ald-ruhn, bevene releth: clothier | `furn_de_p_stool_02` | CLIP 11-12:furn_de_loom_01 @2 |
| `0x007bd0` | ald-ruhn, cienne sintieve: alchemist | `active_de_r_bed_19` | CLIP 11-12:furn_de_r_table_08 @1 |
| `0x004e1b` | ald-ruhn, codus callonus: bookseller | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @1 |
| `0x004e23` | ald-ruhn, codus callonus: bookseller | `active_de_r_bed_01` | CLIP 2-3:light_de_lamp_04_128 @1 |
| `0x004e27` | ald-ruhn, codus callonus: bookseller | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_08 @1 |
| `0x005efd` | ald-ruhn, codus callonus: bookseller | `furn_de_r_bench_02` | CLIP 14-15:in_redoran_hut_bfloor_01 @5 |
| `0x009ef9` | ald-ruhn, council club | `furn_de_p_stool_01` | CLIP 10-11:furn_de_p_table_02 @1 |
| `0x009f02` | ald-ruhn, council club | `furn_de_p_stool_01` | CLIP 2-4:in_redoran_barracks_01 @1 |
| `0x009f04` | ald-ruhn, council club | `furn_de_p_stool_01` | CLIP 4-5:in_redoran_barracks_01 @1 |
| `0x009f05` | ald-ruhn, council club | `furn_de_p_stool_01` | CLIP 13-14:in_redoran_barracks_01 @2 |
| `0x009f7c` | ald-ruhn, council club | `furn_de_p_bench_03` | CLIP 14-15:furn_de_cushion_round_01 @1 |
| `0x048404` | ald-ruhn, council hostel | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_08 @1 |
| `0x006341` | ald-ruhn, dandera selaro: smith | `active_de_p_bed_12` | CLIP 13-14:furn_de_p_table_05 @1 |
| `0x00634c` | ald-ruhn, dandera selaro: smith | `furn_de_p_stool_01` | CLIP 5-6:furn_redoran_shelf1_01 @2 |
| `0x007263` | ald-ruhn, daynes redothril: pawnbroker | `active_de_p_bed_13` | CLIP 10-11:furn_de_p_table_05 @1 |
| `0x006220` | ald-ruhn, dravasa andrethi's house | `furn_de_p_stool_01` | CLIP 11-12:com_sack_01_ingred @3 |
| `0x004d6e` | ald-ruhn, drinar varyon's house | `active_de_p_bed_28` | CLIP 11-12:in_redoran_hut_01 @1 |
| `0x0483ac` | ald-ruhn, galsa gindu's house | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_08 @1 |
| `0x004e88` | ald-ruhn, galthragoth's house | `active_de_p_bed_28` | CLIP 11-12:in_redoran_hut_01 @1 |
| `0x0057e7` | ald-ruhn, gildan's house | `furn_de_p_chair_01` | CLIP 14-15:furn_de_p_table_05 @1 |
| `0x0061c3` | ald-ruhn, gildan's house | `active_de_p_bed_28` | CLIP 11-12:furn_de_rug_02 @1 |
| `0x0061de` | ald-ruhn, gildan's house | `furn_de_p_chair_02` | CLIP 13-14:de_p_desk_01_pos5 @1 |
| `0x020438` | ald-ruhn, goras andrelo's house | `active_de_pr_bed_26` | CLIP 11-12:furn_de_cushion_square_03 @1 |
| `0x02043c` | ald-ruhn, goras andrelo's house | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_08 @2 |
| `0x04831f` | ald-ruhn, guard tower 1 | `active_de_p_bed_03` | CLIP 11-12:in_redoran_hut_bfloor_01 @1 |
| `0x04834e` | ald-ruhn, guard tower 2 | `active_de_p_bed_03` | CLIP 11-12:in_redoran_hut_bfloor_01 @1 |
| `0x007089` | ald-ruhn, guild of fighters | `active_de_p_bed_09` | CLIP 2-7:light_de_lamp_01_128 @1 |
| `0x00708b` | ald-ruhn, guild of fighters | `active_de_p_bed_09` | CLIP 10-11:light_de_lamp_01_128 @1 |
| `0x00708c` | ald-ruhn, guild of fighters | `active_de_p_bed_09` | CLIP 5-6:light_de_lamp_01_128 @1 |
| `0x00709d` | ald-ruhn, guild of fighters | `furn_de_p_bench_03` | CLIP 2-3:in_r_building_01 @1 |
| `0x00709e` | ald-ruhn, guild of fighters | `furn_de_p_bench_03` | CLIP 10-11:in_r_building_01 @2 |
| `0x0070af` | ald-ruhn, guild of fighters | `active_de_p_bed_10` | CLIP 13-14:furn_de_p_table_05 @1 |
| `0x0070d2` | ald-ruhn, guild of fighters | `furn_de_p_stool_02` | CLIP 7-8:in_r_s_int_corner_01 @5 |
| `0x00716f` | ald-ruhn, guild of mages | `active_de_p_bed_16` | CLIP 2-3:in_r_s_room_01 @1 |
| `0x00717e` | ald-ruhn, guild of mages | `active_de_p_bed_16` | CLIP 13-14:furn_de_p_table_05 @1 |
| `0x0071b1` | ald-ruhn, guild of mages | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @1 |
| `0x0071b2` | ald-ruhn, guild of mages | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_07 @1 |
| `0x0071b3` | ald-ruhn, guild of mages | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_07 @1 |
| `0x0071b4` | ald-ruhn, guild of mages | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_07 @2 |
| `0x0071b6` | ald-ruhn, guild of mages | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @2 |
| `0x04b04a` | ald-ruhn, guild of mages | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @2 |
| `0x0484ec` | ald-ruhn, guls llervu's house | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @1 |
| `0x0484ee` | ald-ruhn, guls llervu's house | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_07 @1 |
| `0x0191bc` | ald-ruhn, hanarai assutlanipal's house | `active_de_p_bed_04` | CLIP 13-14:furn_de_p_table_02 @1 |
| `0x04846c` | ald-ruhn, ienas sarandas's house | `active_de_p_bed_28` | CLIP 11-12:in_redoran_hut_01 @1 |
| `0x00bcf1` | ald-ruhn, ilmiril's house | `active_de_p_bed_28` | CLIP 11-12:in_redoran_hut_topfloor_01 @1 |
| `0x04c098` | ald-ruhn, ilmiril's house | `furn_de_p_chair_02` | CLIP 13-14:de_p_desk_01_pos5 @1 |
| `0x013892` | ald-ruhn, llethri guard quarters | `active_de_pr_bed_25` | CLIP 10-11:de_r_closet_01_red_grd3 @1 |
| `0x0138d3` | ald-ruhn, llethri guard quarters | `active_de_pr_bed_25` | CLIP 11-12:de_r_chest_01_mcloth2 @1 |
| `0x0138da` | ald-ruhn, llethri guard quarters | `active_de_pr_bed_25` | CLIP 4-5:light_de_lamp_01_128 @1 |
| `0x013905` | ald-ruhn, llethri guard quarters | `furn_de_r_bench_01` | CLIP 14-15:furn_de_r_bench_01 @1 |
| `0x013a11` | ald-ruhn, llethri manor bedrooms | `furn_de_r_chair_03` | CLIP 11-12:furn_de_r_table_08 @1 |
| `0x0135dd` | ald-ruhn, llethri manor entrance | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_08 @1 |
| `0x0135e0` | ald-ruhn, llethri manor entrance | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_08 @1 |
| `0x0135e1` | ald-ruhn, llethri manor entrance | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_08 @1 |
| `0x0135e3` | ald-ruhn, llethri manor entrance | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_08 @1 |
| `0x04b287` | ald-ruhn, llethri manor entrance | `furn_de_r_chair_03` | CLIP 2-3:light_de_lamp_01_128 @1 |
| `0x013939` | ald-ruhn, llethri private quarters | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @1 |
| `0x013957` | ald-ruhn, llethri private quarters | `furn_de_r_chair_03` | CLIP 13-14:in_r_l_int_lcorner_01 @2 |
| `0x01395c` | ald-ruhn, llethri private quarters | `furn_de_r_chair_03` | CLIP 5-6:furn_de_r_chair_03 @1 |
| `0x03ce73` | ald-ruhn, morag tong guildhall | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @2 |
| `0x04b1f5` | ald-ruhn, morag tong guildhall | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_07 @1 |
| `0x04b1fc` | ald-ruhn, morag tong guildhall | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_07 @1 |
| `0x0204ce` | ald-ruhn, morvayn quarters | `active_de_pr_bed_07` | CLIP 10-11:in_r_l_int_partition_01 @1 |
| `0x0204d4` | ald-ruhn, morvayn quarters | `active_de_r_bed_06` | CLIP 13-14:light_de_lamp_06_128 @1 |
| `0x0204db` | ald-ruhn, morvayn quarters | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_08 @2 |
| `0x04b515` | ald-ruhn, morvayn quarters | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_08 @1 |
| `0x04b0da` | ald-ruhn, pellecia aurrus's house | `furn_de_p_bench_03` | CLIP 2-3:in_redoran_hut_bfloor_02 @1 |
| `0x0204f4` | ald-ruhn, practice room | `furn_de_r_bench_02` | CLIP 7-8:light_de_lamp_06_128 @1 |
| `0x0075d1` | ald-ruhn, ramoran manor | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_08 @1 |
| `0x0075d3` | ald-ruhn, ramoran manor | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_08 @2 |
| `0x0075f1` | ald-ruhn, ramoran manor | `furn_de_r_bench_01` | CLIP 10-11:in_redoran_l_cap_01 @1 |
| `0x0075f2` | ald-ruhn, ramoran manor | `furn_de_r_bench_01` | CLIP 10-11:in_redoran_l_cap_01 @1 |
| `0x013a95` | ald-ruhn, ramoran private quarters | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_03 @1 |
| `0x013add` | ald-ruhn, ramoran private quarters | `active_de_pr_bed_23` | CLIP 10-11:in_redoran_l_cap_01 @1 |
| `0x013aeb` | ald-ruhn, ramoran private quarters | `active_de_r_bed_20` | CLIP 5-6:urn_05_food @1 |
| `0x0202bc` | ald-ruhn, redoran council hall | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_07 @2 |
| `0x04b50b` | ald-ruhn, redoran council hall | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_07 @1 |
| `0x013b38` | ald-ruhn, sarethi guard quarters | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_03 @2 |
| `0x013b5f` | ald-ruhn, sarethi guard quarters | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_08 @1 |
| `0x013b60` | ald-ruhn, sarethi guard quarters | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_08 @1 |
| `0x04b480` | ald-ruhn, sarethi guard quarters | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_03 @1 |
| `0x0076ea` | ald-ruhn, sarethi manor | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_07 @1 |
| `0x0076eb` | ald-ruhn, sarethi manor | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @1 |
| `0x0076ec` | ald-ruhn, sarethi manor | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @2 |
| `0x0076ed` | ald-ruhn, sarethi manor | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @2 |
| `0x0076ee` | ald-ruhn, sarethi manor | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @2 |
| `0x0076fa` | ald-ruhn, sarethi manor | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @2 |
| `0x009178` | ald-ruhn, sarethi manor | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_08 @2 |
| `0x00627c` | ald-ruhn, tauryon's house | `active_de_p_bed_28` | CLIP 11-12:in_redoran_hut_01 @1 |
| `0x03f798` | ald-ruhn, temple | `active_de_p_bed_03` | CLIP 11-12:in_velothismall_room_04 @1 |
| `0x03f7a8` | ald-ruhn, temple | `active_de_p_bed_16` | CLIP 10-11:de_p_table_01_pos3 @1 |
| `0x009e1a` | ald-ruhn, the rat in the pot | `furn_de_p_stool_01` | CLIP 13-14:furn_de_p_table_02 @1 |
| `0x009e27` | ald-ruhn, the rat in the pot | `furn_de_p_stool_01` | CLIP 14-15:furn_de_p_stool_01 @1 |
| `0x009e28` | ald-ruhn, the rat in the pot | `furn_de_p_stool_01` | CLIP 13-14:in_redoran_tavern_01 @1 |
| `0x009e78` | ald-ruhn, the rat in the pot | `furn_de_p_stool_01` | CLIP 10-11:in_r_s_room_02 @1 |
| `0x009e79` | ald-ruhn, the rat in the pot | `furn_de_p_chair_02` | CLIP 10-11:furn_de_p_table_02 @1 |
| `0x00456d` | ald-ruhn, tiras sadus: general merchandise | `furn_com_pm_chair_02` | CLIP 14-15:furn_log_02 @2 |
| `0x0045aa` | ald-ruhn, tiras sadus: general merchandise | `active_de_p_bed_28` | CLIP 11-12:in_redoran_hut_01 @1 |
| `0x03d0f9` | ald-ruhn, venim manor bedrooms | `active_de_r_bed_01` | CLIP 13-14:in_redoran_l_cap_01 @1 |
| `0x03d0fc` | ald-ruhn, venim manor bedrooms | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_03 @2 |
| `0x03cfb1` | ald-ruhn, venim manor entrance | `furn_de_r_bench_01` | CLIP 2-3:in_r_l_int_lcorner_01 @1 |
| `0x03cfb2` | ald-ruhn, venim manor entrance | `furn_de_r_bench_01` | CLIP 10-11:in_r_l_int_lcorner_01 @2 |
| `0x03cfb4` | ald-ruhn, venim manor entrance | `furn_de_r_bench_01` | CLIP 5-6:in_r_l_int_lcorner_01 @1 |
| `0x03cfb6` | ald-ruhn, venim manor entrance | `furn_de_r_bench_01` | CLIP 13-14:in_r_l_int_lcorner_01 @2 |
| `0x04b5df` | ald-ruhn, venim manor entrance | `furn_de_r_bench_01` | CLIP 10-11:in_r_l_int_lcorner_01 @2 |
| `0x04b5e1` | ald-ruhn, venim manor entrance | `furn_de_r_bench_01` | CLIP 10-11:in_r_l_int_lcorner_01 @2 |
| `0x04b5e2` | ald-ruhn, venim manor entrance | `furn_de_r_bench_01` | CLIP 2-3:in_r_l_int_lcorner_01 @1 |
| `0x03cf70` | ald-ruhn, venim manor guard quarters | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_08 @2 |
| `0x03cf75` | ald-ruhn, venim manor guard quarters | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_08 @2 |
| `0x03cf85` | ald-ruhn, venim manor guard quarters | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_03 @1 |
| `0x03d07e` | ald-ruhn, venim manor private quarters | `furn_de_r_bench_01` | CLIP 10-11:furn_de_r_table_07 @1 |
| `0x03d07f` | ald-ruhn, venim manor private quarters | `furn_de_r_bench_01` | CLIP 10-11:furn_de_r_table_07 @2 |
| `0x03d082` | ald-ruhn, venim manor private quarters | `furn_de_r_bench_01` | CLIP 13-14:furn_de_r_table_07 @1 |
| `0x03d098` | ald-ruhn, venim manor private quarters | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @1 |
| `0x03d099` | ald-ruhn, venim manor private quarters | `furn_de_r_bench_01` | CLIP 13-14:furn_de_r_table_07 @1 |
| `0x0389a3` | an abandoned shack | `active_de_bed_30` | CLIP 11-12:in_de_shack_05 @1 |
| `0x01b2e9` | andasreth, lower level | `furn_de_p_bench_03` | CLIP 10-11:furn_de_p_table_04 @2 |
| `0x01b32a` | andasreth, lower level | `furn_de_p_bench_04` | CLIP 13-14:in_stronghold_hall00 @2 |
| `0x01b32c` | andasreth, lower level | `furn_de_p_bench_04` | CLIP 5-6:in_stronghold_hall00 @1 |
| `0x01b336` | andasreth, lower level | `active_de_p_bed_28` | CLIP 11-12:in_stronghold_hall00 @1 |
| `0x01b33a` | andasreth, lower level | `active_de_p_bed_28` | CLIP 11-12:in_stronghold_hall00 @1 |
| `0x01b369` | andasreth, lower level | `active_de_p_bed_28` | CLIP 11-12:in_stronghold_hall01 @1 |
| `0x01b36b` | andasreth, lower level | `active_de_p_bed_28` | CLIP 11-12:in_stronghold_hall01 @1 |
| `0x01b36c` | andasreth, lower level | `active_de_p_bed_28` | CLIP 11-12:in_stronghold_hall01 @1 |
| `0x01b36d` | andasreth, lower level | `active_de_p_bed_28` | CLIP 11-12:in_stronghold_hall01 @1 |
| `0x01b36e` | andasreth, lower level | `active_de_p_bed_28` | CLIP 11-12:in_stronghold_hall01 @1 |
| `0x01b36f` | andasreth, lower level | `active_de_p_bed_28` | CLIP 11-12:in_stronghold_hall00 @1 |
| `0x01b3ee` | andasreth, upper level | `furn_de_p_stool_01` | CLIP 14-15:furn_de_p_chair_01 @2 |
| `0x01b3f3` | andasreth, upper level | `furn_de_p_bench_03` | CLIP 10-11:furn_de_p_table_04 @2 |
| `0x01b480` | andasreth, upper level | `active_de_p_bed_28` | CLIP 11-12:in_stronghold_hall00 @1 |
| `0x01b481` | andasreth, upper level | `active_de_p_bed_28` | CLIP 11-12:in_stronghold_hall01 @1 |
| `0x01b4a0` | andasreth, upper level | `active_de_p_bed_28` | CLIP 11-12:in_stronghold_hall01 @1 |
| `0x01b4a1` | andasreth, upper level | `active_de_p_bed_28` | CLIP 11-12:in_stronghold_hall01 @1 |
| `0x01b4a2` | andasreth, upper level | `active_de_p_bed_28` | CLIP 11-12:in_stronghold_hall00 @1 |
| `0x01b4ab` | andasreth, upper level | `active_de_p_bed_28` | CLIP 11-12:in_stronghold_hall00 @1 |
| `0x02f700` | arano plantation | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_07 @1 |
| `0x02f70c` | arano plantation | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @1 |
| `0x05a203` | arkngthand, cells of hollow hand | `furn_dwrv_chair00` | CLIP 13-14:furn_dwrv_table10 @1 |
| `0x05a205` | arkngthand, cells of hollow hand | `furn_dwrv_bench10` | CLIP 13-14:furn_dwrv_steam_00 @1 |
| `0x05a220` | arkngthand, cells of hollow hand | `furn_dwrv_stool10` | CLIP 7-8:in_dwrv_corr3_01 @1 |
| `0x05a428` | arkngthand, heaven's gallery | `furn_dwrv_stool10` | CLIP 8-9:dwrv_desk00 @1 |
| `0x05a429` | arkngthand, heaven's gallery | `furn_dwrv_stool10` | CLIP 8-9:dwrv_desk00 @1 |
| `0x05a497` | arkngthand, land's blood gallery | `furn_dwrv_stool10` | CLIP 13-14:in_dwrv_wall10 @2 |
| `0x05a498` | arkngthand, land's blood gallery | `furn_dwrv_stool10` | CLIP 14-15:furn_dwrv_table10 @1 |
| `0x05a4bf` | arkngthand, land's blood gallery | `furn_dwrv_stool00` | CLIP 5-6:dwrv_desk00 @1 |
| `0x05a51c` | arkngthand, weepingbell hall | `furn_dwrv_stool10` | CLIP 5-6:in_dwrv_corr2_03 @1 |
| `0x05b82f` | arkngthunch-sturdumz | `furn_dwrv_stool10` | CLIP 14-15:furn_dwrv_fitting00 @1 |
| `0x04c78c` | arrow, cabin | `active_de_bedroll` | CLIP 11-12:com_cupboard_01_booze @1 |
| `0x04c7cb` | arrow, upper level | `active_de_bed_29` | CLIP 10-11:crate_01_empty @1 |
| `0x04c7dc` | arrow, upper level | `furn_com_pm_stool_02` | CLIP 11-12:furn_com_pm_stool_02 @2 |
| `0x04c7de` | arrow, upper level | `furn_de_ex_bench_01` | CLIP 13-14:in_de_ship_upperlevel @2 |
| `0x02d550` | arvel manor | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_07 @1 |
| `0x02d584` | arvel manor | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @1 |
| `0x02f5fb` | arvel manor, slave shack | `active_de_bedroll` | CLIP 14-15:active_de_bedroll @1 |
| `0x02f5fe` | arvel manor, slave shack | `active_de_bedroll` | CLIP 14-15:active_de_bedroll @2 |
| `0x02f613` | arvel manor, slavemaster's shack | `furn_de_ex_stool_02` | CLIP 8-9:furn_de_ex_table_03 @2 |
| `0x0762ac` | asha-ahhe egg mine | `furn_de_ex_stool_01` | CLIP 14-15:in_mold_rock_08 @1 |
| `0x021595` | ashalmimilkala, shrine | `active_de_bedroll` | CLIP 13-14:in_dae_room_l_corner_01 @1 |
| `0x04317e` | ashamanu camp, kausha's yurt | `furn_de_ex_stool_02` | CLIP 2-7:in_ashl_tent_banner_01 @1 |
| `0x01aed7` | ashanammu | `furn_com_pm_stool_02` | CLIP 10-11:ex_common_plat_lrg @1 |
| `0x050683` | ashanammu | `furn_com_p_bench_01` | CLIP 11-12:ex_common_plat_lrg @3 |
| `0x050685` | ashanammu | `active_de_bed_30` | CLIP 11-12:in_lavacave_00 @1 |
| `0x04975c` | ashinabi, smuggler den | `furn_com_pm_stool_02` | CLIP 10-11:furn_com_rm_table_03 @1 |
| `0x016fc6` | ashir-dan | `active_de_p_bed_28` | CLIP 11-12:furn_de_cushion_square_03 @1 |
| `0x049f2b` | ashirbadon | `active_de_p_bed_28` | CLIP 11-12:ex_common_plat_lrg @1 |
| `0x021542` | assernerairan, shrine | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_07 @2 |
| `0x04d3df` | assu | `active_de_p_bed_28` | CLIP 11-12:ex_common_plat_lrg @1 |
| `0x060708` | assu | `active_de_p_bed_28` | CLIP 11-12:ex_strongruin_fort05_half @1 |
| `0x04d8b0` | assumanu | `active_de_p_bed_28` | CLIP 11-12:ex_common_plat_lrg @1 |
| `0x0211b6` | assurdirapal, shrine | `active_de_bedroll` | CLIP 11-12:com_sack_02_gold_100 @2 |
| `0x058a9a` | balmora, balyn omarel's house | `active_de_p_bed_05` | CLIP 10-11:furn_de_p_table_02 @1 |
| `0x008489` | balmora, clagius clanler: outfitter | `active_de_p_bed_11` | CLIP 10-11:de_p_table_01_pos4 @1 |
| `0x0084a8` | balmora, clagius clanler: outfitter | `furn_de_p_stool_02` | CLIP 2-3:in_hlaalu_room_corner @1 |
| `0x0084a9` | balmora, clagius clanler: outfitter | `furn_de_p_stool_02` | CLIP 4-5:furn_de_p_shelf_02 @1 |
| `0x00decc` | balmora, council club | `furn_de_p_stool_01` | CLIP 13-14:light_de_lamp_04 @1 |
| `0x00decf` | balmora, council club | `furn_de_p_stool_01` | CLIP 13-14:in_hlaalu_room_corner @1 |
| `0x00dee7` | balmora, council club | `furn_de_p_stool_01` | CLIP 13-14:furn_de_p_table_02 @1 |
| `0x00deeb` | balmora, council club | `active_de_p_bed_14` | CLIP 11-12:furn_de_p_chair_02 @1 |
| `0x00a2fb` | balmora, dorisa darvel: bookseller | `active_de_p_bed_04` | CLIP 13-14:furn_de_p_table_02 @1 |
| `0x00e210` | balmora, dralcea arethi's house | `active_de_p_bed_15` | CLIP 10-11:de_p_table_01_pos4 @1 |
| `0x00e2d2` | balmora, dralosa athren's house | `furn_de_p_stool_02` | CLIP 4-5:in_hlaalu_room_corner @1 |
| `0x04bf90` | balmora, dralosa athren's house | `active_de_p_bed_16` | CLIP 10-11:furn_de_p_table_05 @1 |
| `0x0108d4` | balmora, drarayne thelas' storage | `furn_de_p_chair_01` | CLIP 11-12:furn_de_p_chair_01 @5 |
| `0x0108d7` | balmora, drarayne thelas' storage | `furn_de_p_chair_01` | CLIP 11-12:furn_de_p_chair_01 @2 |
| `0x02031a` | balmora, dura gra-bol's house | `active_de_p_bed_10` | CLIP 14-15:furn_de_p_table_05 @1 |
| `0x05c4fd` | balmora, eastern guard tower | `active_de_p_bed_03` | CLIP 11-12:in_hlaalu_hall_corner_01 @1 |
| `0x00dd62` | balmora, eight plates | `furn_de_p_chair_01` | CLIP 5-6:furn_de_p_table_02 @3 |
| `0x05c55e` | balmora, fast eddie's house | `active_de_p_bed_28` | CLIP 11-12:in_hlaalu_room_corner @1 |
| `0x00dd95` | balmora, guild of fighters | `active_de_p_bed_10` | CLIP 13-14:furn_de_p_table_05 @1 |
| `0x00ddf2` | balmora, guild of fighters | `furn_de_p_stool_02` | CLIP 8-9:furn_de_p_table_02 @4 |
| `0x00de6a` | balmora, guild of mages | `furn_de_p_chair_01` | CLIP 10-11:de_p_desk_01_ajira @2 |
| `0x00de81` | balmora, guild of mages | `active_de_p_bed_03` | CLIP 11-12:in_hlaalu_roomt_corner_01 @1 |
| `0x00de82` | balmora, guild of mages | `active_de_p_bed_03` | CLIP 11-12:in_hlaalu_roomt_corner_01 @1 |
| `0x04be34` | balmora, hlaalo manor | `active_de_r_bed_01` | CLIP 11-12:furn_de_r_chair_03 @1 |
| `0x04bf05` | balmora, hlaalo manor | `furn_de_r_bench_01` | CLIP 10-11:furn_de_r_wallscreen_01 @1 |
| `0x00fd90` | balmora, hlaalu council manor | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @2 |
| `0x00e40c` | balmora, itan's house | `furn_de_p_stool_02` | CLIP 8-9:furn_de_p_table_02 @3 |
| `0x04bfb9` | balmora, itan's house | `active_de_p_bed_15` | CLIP 10-11:furn_de_p_table_05 @1 |
| `0x00ff70` | balmora, karlirah's house | `active_de_p_bed_11` | CLIP 14-15:de_p_chest_02_fclothes4 @1 |
| `0x00ff9e` | balmora, karlirah's house | `furn_de_p_bench_04` | CLIP 5-6:furn_de_p_bookshelf_01 @1 |
| `0x00a49c` | balmora, lucky lockup | `furn_de_p_stool_01` | CLIP 2-4:in_hlaalu_room_corner @1 |
| `0x00a49d` | balmora, lucky lockup | `furn_de_p_stool_01` | CLIP 5-6:in_hlaalu_room_corner @1 |
| `0x05c6dd` | balmora, lucky lockup | `furn_de_p_chair_01` | CLIP 7-8:light_de_lamp_01_128 @2 |
| `0x05c704` | balmora, milie hastien: fine clothier | `furn_de_p_stool_02` | CLIP 2-3:in_hlaalu_hall_corner_01 @1 |
| `0x00fe02` | balmora, morag tong guild | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @2 |
| `0x00fe03` | balmora, morag tong guild | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @2 |
| `0x02040b` | balmora, nalcarya of white haven: fine alchemist | `active_de_p_bed_13` | CLIP 7-8:furn_de_screen_guar_01 @1 |
| `0x020417` | balmora, nalcarya of white haven: fine alchemist | `furn_de_p_stool_02` | CLIP 13-14:in_hlaalu_room_corner @2 |
| `0x020418` | balmora, nalcarya of white haven: fine alchemist | `furn_de_p_stool_02` | CLIP 10-11:in_hlaalu_room_corner @1 |
| `0x00fbc4` | balmora, nerano manor | `furn_de_r_bench_01` | CLIP 13-14:furn_de_r_table_07 @1 |
| `0x00fbe0` | balmora, nerano manor | `furn_de_r_bench_01` | CLIP 10-11:furn_de_r_table_07 @1 |
| `0x00e1cd` | balmora, nine toes' house | `active_de_p_bed_28` | CLIP 2-3:furn_de_screen_guar_01 @1 |
| `0x00e1a7` | balmora, rarayn radarys' house | `active_de_p_bed_15` | CLIP 10-11:furn_de_p_table_05 @1 |
| `0x059cf3` | balmora, south wall cornerclub | `furn_de_p_stool_01` | CLIP 8-9:furn_de_bar_03 @9 |
| `0x03b6c4` | balmora, temple | `active_de_p_bed_05` | CLIP 13-14:de_p_table_01_pos3 @1 |
| `0x03fe6d` | balmora, tsiya's house | `active_de_p_bed_28` | CLIP 11-12:in_hlaalu_hall_end @1 |
| `0x00e087` | balmora, tyermaillin's house | `active_de_p_bed_15` | CLIP 10-11:furn_de_p_table_05 @1 |
| `0x00e0be` | balmora, tyermaillin's house | `furn_de_p_stool_02` | CLIP 5-6:furn_de_p_table_02 @9 |
| `0x05dcd3` | balmora, western guard tower north | `active_de_p_bed_03` | CLIP 11-12:in_hlaalu_hall_corner_01 @2 |
| `0x05dcf6` | balmora, western guard tower north | `furn_de_p_stool_02` | CLIP 10-11:in_hlaalu_hall_end @1 |
| `0x05dcf7` | balmora, western guard tower north | `furn_de_p_stool_02` | CLIP 13-14:in_hlaalu_hall_end @2 |
| `0x02d0ed` | balur's farmhouse | `furn_de_ex_stool_02` | CLIP 7-8:furn_de_ex_table_03 @4 |
| `0x02d0ee` | balur's farmhouse | `furn_de_ex_stool_02` | CLIP 5-6:furn_de_ex_table_03 @4 |
| `0x03221f` | bthanchend | `furn_dwrv_stool10` | CLIP 13-14:in_dwrv_wall00 @2 |
| `0x032223` | bthanchend | `furn_dwrv_stool00` | CLIP 13-14:in_dwrv_corr2_00 @1 |
| `0x032224` | bthanchend | `furn_dwrv_bench00` | CLIP 10-11:in_dwrv_corr1_00 @1 |
| `0x0322d2` | bthuand | `furn_dwrv_stool00` | CLIP 10-11:furn_dwrv_table10 @1 |
| `0x0322d3` | bthuand | `furn_dwrv_stool00` | CLIP 5-6:furn_dwrv_table00 @3 |
| `0x0322d4` | bthuand | `furn_dwrv_stool00` | CLIP 13-14:furn_dwrv_table00 @1 |
| `0x032461` | bthungthumz | `furn_dwrv_stool10` | CLIP 10-11:ex_dwrv_header00 @1 |
| `0x05635d` | buckmoth legion fort, interior | `furn_com_rm_bench_02` | CLIP 2-7:in_impsmall_r_corner_01 @1 |
| `0x05635e` | buckmoth legion fort, interior | `furn_com_rm_bench_02` | CLIP 13-14:in_impsmall_r_corner_01 @1 |
| `0x0563a6` | buckmoth legion fort, prison | `furn_com_pm_stool_02` | CLIP 13-14:in_impsmall_endcap_01 @2 |
| `0x0563a8` | buckmoth legion fort, prison | `furn_com_pm_stool_02` | CLIP 5-6:in_impsmall_endcap_01 @1 |
| `0x0563a9` | buckmoth legion fort, prison | `furn_com_pm_stool_02` | CLIP 11-12:in_impsmall_endcap_01 @5 |
| `0x0563ab` | buckmoth legion fort, prison | `furn_com_pm_stool_02` | CLIP 2-4:in_impsmall_endcap_01 @1 |
| `0x0563ac` | buckmoth legion fort, prison | `furn_com_pm_stool_02` | CLIP 10-11:in_impsmall_endcap_01 @2 |
| `0x0285e0` | caldera, canodia felannus' house | `active_com_bed_05` | CLIP 14-15:com_chest_02_pos @1 |
| `0x0285ea` | caldera, canodia felannus' house | `furn_com_rm_chair_03` | CLIP 5-6:furn_com_rm_table_03 @3 |
| `0x02879c` | caldera, dro'shavir's house | `furn_com_pm_stool_02` | CLIP 5-6:furn_com_p_table_01 @3 |
| `0x02aee4` | caldera, ghorak manor | `furn_com_r_chair_01` | CLIP 10-11:furn_com_r_table_01 @1 |
| `0x02aee6` | caldera, ghorak manor | `furn_com_pm_chair_02` | CLIP 10-11:in_c_plain_room_side @1 |
| `0x02aef4` | caldera, ghorak manor | `active_com_bed_06` | CLIP 1-2:com_sack_01_chpfood5 @2 |
| `0x02af14` | caldera, ghorak manor | `furn_com_rm_stool_01` | CLIP 11-12:furn_com_rm_stool_01 @1 |
| `0x02af15` | caldera, ghorak manor | `furn_com_pm_stool_02` | CLIP 5-6:in_c_rich_r_cwin_bay_01 @1 |
| `0x02af26` | caldera, ghorak manor | `furn_com_rm_bench_02` | CLIP 2-3:in_c_wall_rich @1 |
| `0x02af3a` | caldera, ghorak manor | `furn_com_pm_stool_02` | CLIP 2-4:in_c_pillar_wood @1 |
| `0x024cae` | caldera, guild of mages | `furn_com_pm_chair_02` | CLIP 13-14:in_c_plain_room_corner @1 |
| `0x04f3f3` | caldera, guild of mages | `furn_com_pm_chair_02` | CLIP 5-6:furn_com_rm_table_03 @3 |
| `0x04f40d` | caldera, guild of mages | `furn_com_pm_chair_02` | CLIP 14-15:furn_com_rm_bench_02 @2 |
| `0x0282fd` | caldera, shenk's shovel | `furn_com_rm_barstool` | CLIP 8-9:furn_com_rm_bar_04 @2 |
| `0x0282fe` | caldera, shenk's shovel | `furn_com_rm_barstool` | CLIP 8-9:furn_com_rm_bar_01 @2 |
| `0x02a427` | caldera, slave shack one | `active_de_bedroll` | CLIP 13-14:furn_de_ex_table_02 @2 |
| `0x02a435` | caldera, slave shack two | `furn_de_p_stool_02` | CLIP 2-4:in_de_shack_05 @1 |
| `0x02a43a` | caldera, slave shack two | `active_de_bedroll` | CLIP 10-11:furn_de_p_table_02 @2 |
| `0x02a43e` | caldera, slave shack two | `active_de_bedroll` | CLIP 11-12:com_sack_01_ingred @1 |
| `0x028698` | caldera, valvius mevureius' house | `furn_com_rm_stool_01` | CLIP 5-6:in_c_plain_room_corner @1 |
| `0x043f07` | caldera, verick gemain: trader | `active_com_bed_04` | CLIP 13-14:furn_com_rm_table_05 @1 |
| `0x048a1d` | chun-ook, upper level | `furn_de_p_bench_04` | CLIP 10-11:in_de_ship_upperlevel @1 |
| `0x048a4b` | chun-ook, upper level | `active_de_bed_29` | CLIP 14-15:com_chest_11_moonsugar @1 |
| `0x048a5f` | chun-ook, upper level | `furn_com_pm_stool_02` | CLIP 10-11:in_de_ship_upperlevel @1 |
| `0x048a61` | chun-ook, upper level | `furn_de_p_bench_04` | CLIP 10-11:in_de_ship_upperlevel @1 |
| `0x00e480` | clutter warehouse - everything must go! | `furn_de_p_stool_01` | CLIP 10-11:furn_de_bar_01 @1 |
| `0x00e482` | clutter warehouse - everything must go! | `furn_de_p_stool_01` | CLIP 13-14:furn_de_bar_01 @1 |
| `0x00e483` | clutter warehouse - everything must go! | `furn_de_p_stool_01` | CLIP 13-14:furn_de_bar_01 @1 |
| `0x00e484` | clutter warehouse - everything must go! | `furn_de_p_stool_01` | CLIP 13-14:furn_de_bar_03 @1 |
| `0x00e485` | clutter warehouse - everything must go! | `furn_de_p_stool_01` | CLIP 13-14:furn_de_bar_01 @1 |
| `0x00e486` | clutter warehouse - everything must go! | `furn_de_p_stool_01` | CLIP 10-11:furn_de_bar_01 @1 |
| `0x00e487` | clutter warehouse - everything must go! | `furn_de_p_stool_01` | CLIP 10-11:furn_de_bar_01 @1 |
| `0x00e488` | clutter warehouse - everything must go! | `furn_de_p_stool_01` | CLIP 10-11:furn_de_bar_01 @1 |
| `0x00e48b` | clutter warehouse - everything must go! | `furn_de_p_stool_01` | CLIP 13-14:furn_de_bar_02 @1 |
| `0x00e48d` | clutter warehouse - everything must go! | `furn_de_p_stool_01` | CLIP 14-15:furn_de_p_stool_01 @1 |
| `0x00e48e` | clutter warehouse - everything must go! | `furn_de_p_stool_01` | CLIP 10-11:furn_de_p_table_02 @1 |
| `0x00e4ed` | clutter warehouse - everything must go! | `furn_de_p_chair_02` | CLIP 8-9:furn_de_p_table_06 @2 |
| `0x00e59f` | clutter warehouse - everything must go! | `furn_de_p_stool_01` | CLIP 5-6:furn_de_bar_03 @2 |
| `0x010075` | clutter warehouse - everything must go! | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @2 |
| `0x0100a2` | clutter warehouse - everything must go! | `furn_de_r_bench_01` | CLIP 10-11:furn_de_r_table_07 @1 |
| `0x0100a3` | clutter warehouse - everything must go! | `furn_de_r_bench_01` | CLIP 10-11:furn_de_r_table_07 @2 |
| `0x0100c5` | clutter warehouse - everything must go! | `furn_de_r_bench_01` | CLIP 13-14:furn_de_r_table_07 @1 |
| `0x01d20b` | clutter warehouse - everything must go! | `active_de_bed_30` | CLIP 11-12:com_sack_01_saltrice_5 @1 |
| `0x01d21b` | clutter warehouse - everything must go! | `furn_de_ex_stool_02` | CLIP 2-3:in_de_shack_04 @1 |
| `0x01d238` | clutter warehouse - everything must go! | `active_de_r_bed_02` | CLIP 11-12:com_sack_03_ingredients @1 |
| `0x01d240` | clutter warehouse - everything must go! | `furn_de_ex_stool_02` | CLIP 5-6:furn_de_ex_table_02 @2 |
| `0x01d25c` | clutter warehouse - everything must go! | `active_de_bed_30` | CLIP 14-15:barrel_02_cheapfood5 @1 |
| `0x01d25d` | clutter warehouse - everything must go! | `active_de_bed_29` | CLIP 11-12:in_de_shack_01 @1 |
| `0x01d26c` | clutter warehouse - everything must go! | `furn_de_ex_stool_02` | CLIP 14-15:furn_de_ex_stool_02 @2 |
| `0x01d26d` | clutter warehouse - everything must go! | `furn_de_ex_stool_02` | CLIP 14-15:furn_de_firepit @2 |
| `0x01d296` | clutter warehouse - everything must go! | `active_de_bed_30` | CLIP 1-2:crate_01_empty @1 |
| `0x039469` | corprusarium bowels | `furn_de_ex_stool_02` | CLIP 2-7:light_tikitorch00 @1 |
| `0x033f47` | dagon fel, anja swift-sailer's house | `active_de_p_bed_28` | CLIP 11-12:in_de_shack_05 @1 |
| `0x033f4f` | dagon fel, anja swift-sailer's house | `furn_de_ex_stool_02` | CLIP 10-11:furn_de_ex_table_02 @1 |
| `0x034262` | dagon fel, end of the world renter rooms | `active_com_bed_02` | CLIP 10-11:furn_com_rm_table_05 @1 |
| `0x03427f` | dagon fel, end of the world renter rooms | `active_com_bed_02` | CLIP 10-11:furn_com_rm_table_05 @1 |
| `0x033fa7` | dagon fel, fanar fork-beard's house | `active_de_p_bed_28` | CLIP 11-12:in_de_shack_03 @1 |
| `0x033f1b` | dagon fel, fjorrod's house | `active_de_bed_30` | CLIP 11-12:in_de_shack_03 @1 |
| `0x033e5f` | dagon fel, greidil half-troll's house | `active_de_bedroll` | CLIP 10-11:crate_01_empty @1 |
| `0x033ef2` | dagon fel, itar the gentle's house | `active_de_bed_30` | CLIP 2-3:in_de_shack_02 @1 |
| `0x043a91` | dagon fel, mette's house | `active_de_bed_30` | CLIP 2-3:in_de_shack_02 @1 |
| `0x038d60` | dagon fel, onmi hard-mouth's house | `active_de_bed_30` | CLIP 14-15:barrel_02_cheapfood5 @1 |
| `0x038d6f` | dagon fel, onmi hard-mouth's house | `furn_de_ex_stool_02` | CLIP 10-11:furn_de_ex_table_03 @1 |
| `0x03430c` | dagon fel, sorkvild's tower | `furn_dwrv_stool10` | CLIP 8-9:furn_dwrv_table10 @3 |
| `0x03430e` | dagon fel, sorkvild's tower | `furn_dwrv_stool10` | CLIP 13-14:furn_dwrv_table10 @1 |
| `0x0341d8` | dagon fel, the end of the world | `furn_com_rm_barstool` | CLIP 11-12:furn_com_rm_barstool @1 |
| `0x03939a` | dagoth ur, inner facility | `furn_dwrv_bench00` | CLIP 7-8:furn_dwrv_bucket00 @4 |
| `0x03939f` | dagoth ur, inner facility | `furn_dwrv_stool10` | CLIP 4-5:in_dwrv_corr2_03 @1 |
| `0x0393b0` | dagoth ur, inner facility | `furn_dwrv_stool10` | CLIP 10-11:furn_dwrv_table20 @1 |
| `0x0393b2` | dagoth ur, inner facility | `furn_dwrv_stool00` | CLIP 10-11:furn_dwrv_table20 @1 |
| `0x0338a1` | dagoth ur, outer facility | `furn_dwrv_bench00` | CLIP 13-14:in_dwrv_hall2_00 @1 |
| `0x0338a3` | dagoth ur, outer facility | `furn_dwrv_stool10` | CLIP 11-12:furn_dwrv_chair00 @1 |
| `0x02d141` | dirara's farmhouse | `furn_de_ex_stool_02` | CLIP 10-11:furn_de_ex_table_03 @1 |
| `0x02bbbc` | dren plantation, doves' shack | `furn_de_ex_stool_02` | CLIP 13-14:furn_de_p_bookshelf_01 @1 |
| `0x02bbbd` | dren plantation, doves' shack | `furn_de_ex_stool_02` | CLIP 10-11:furn_de_ex_table_03 @1 |
| `0x02bd34` | dren plantation, dren's villa | `furn_de_ex_bench_01` | CLIP 13-14:furn_de_ex_table_02 @1 |
| `0x02bd36` | dren plantation, dren's villa | `furn_de_ex_bench_01` | CLIP 10-11:furn_de_ex_table_02 @1 |
| `0x02bd39` | dren plantation, dren's villa | `furn_de_ex_stool_02` | CLIP 5-6:in_hlaalu_hall_corner_01 @1 |
| `0x02bd3a` | dren plantation, dren's villa | `furn_de_ex_stool_02` | CLIP 13-14:furn_de_ex_table_03 @1 |
| `0x02bc76` | dren plantation, guardhouse | `active_de_p_bed_03` | CLIP 11-12:in_hlaalu_hall_corner_01 @1 |
| `0x02bc77` | dren plantation, guardhouse | `active_de_p_bed_03` | CLIP 11-12:in_hlaalu_hall_end @1 |
| `0x02bbea` | dren plantation, helvi's shack | `furn_de_ex_stool_02` | CLIP 5-6:furn_de_ex_table_03 @4 |
| `0x052da4` | dren plantation, helvi's shack | `active_de_p_bed_28` | CLIP 11-12:in_de_shack_04 @1 |
| `0x02bbb2` | dren plantation, hlevala's shack | `active_de_p_bed_28` | CLIP 11-12:in_de_shack_05 @1 |
| `0x052db9` | dren plantation, hlevala's shack | `furn_de_ex_stool_02` | CLIP 14-15:furn_de_ex_table_02 @1 |
| `0x052dc8` | dren plantation, rethan's shack | `active_de_p_bed_28` | CLIP 11-12:in_de_shack_04 @1 |
| `0x02bcd8` | dren plantation, shipping house | `furn_de_p_chair_02` | CLIP 13-14:de_p_desk_01 @1 |
| `0x02bc01` | dren plantation, verethi and dralor | `active_de_p_bed_28` | CLIP 2-3:com_basket_01_pos @1 |
| `0x02bc0e` | dren plantation, verethi and dralor | `active_de_p_bed_28` | CLIP 2-4:com_basket_01_pos @1 |
| `0x02bc12` | dren plantation, verethi and dralor | `furn_de_ex_stool_02` | CLIP 13-14:in_de_shack_01 @2 |
| `0x052e2a` | drulene falen's hut | `active_de_p_bed_28` | CLIP 11-12:in_redoran_hut_01 @1 |
| `0x02f8f2` | druscashti, lower level | `furn_dwrv_stool10` | CLIP 10-11:ex_dwrv_header00 @1 |
| `0x02f914` | druscashti, lower level | `furn_dwrv_stool00` | CLIP 13-14:furn_dwrv_table00 @1 |
| `0x02f918` | druscashti, lower level | `furn_dwrv_stool00` | CLIP 13-14:furn_dwrv_table00 @2 |
| `0x02f919` | druscashti, lower level | `furn_dwrv_stool00` | CLIP 10-11:furn_dwrv_table00 @2 |
| `0x02f91c` | druscashti, lower level | `furn_dwrv_stool00` | CLIP 10-11:furn_dwrv_table00 @1 |
| `0x02f84a` | druscashti, upper level | `furn_dwrv_stool10` | CLIP 13-14:furn_dwrv_table10 @1 |
| `0x04ae69` | druscashti, upper level | `furn_dwrv_stool10` | CLIP 14-15:furn_dwrv_table10 @1 |
| `0x04ae6a` | druscashti, upper level | `furn_dwrv_stool10` | CLIP 10-11:furn_dwrv_table10 @1 |
| `0x06072f` | dubdilla | `active_de_p_bed_28` | CLIP 11-12:in_lavacave_05 @1 |
| `0x04d277` | dun-ahhe | `active_de_p_bed_28` | CLIP 11-12:ex_common_plat_lrg @1 |
| `0x022a60` | ebonheart, argonian mission | `furn_com_pm_stool_02` | CLIP 5-6:furn_com_rm_table_05 @3 |
| `0x022a64` | ebonheart, argonian mission | `furn_com_rm_stool_01` | CLIP 2-7:in_impbig_4way_01 @1 |
| `0x022a65` | ebonheart, argonian mission | `furn_com_rm_stool_01` | CLIP 4-5:in_impbig_4way_01 @1 |
| `0x04e968` | ebonheart, argonian mission | `furn_com_r_chair_01` | CLIP 13-14:furn_com_r_table_01 @2 |
| `0x04e8d5` | ebonheart, east empire company hall | `furn_com_rm_bench_02` | CLIP 10-11:in_impbig_wall_01 @2 |
| `0x022897` | ebonheart, east empire south warehouse | `furn_com_pm_stool_02` | CLIP 8-9:crate_01_empty @3 |
| `0x022898` | ebonheart, east empire south warehouse | `furn_com_pm_stool_02` | CLIP 13-14:in_impsmall_r_entr_03 @2 |
| `0x04e87d` | ebonheart, grand council chambers | `furn_com_rm_bench_02` | CLIP 10-11:in_impbig_wall_01 @2 |
| `0x04e87e` | ebonheart, grand council chambers | `furn_com_rm_bench_02` | CLIP 13-14:in_impbig_wall_01 @2 |
| `0x050ad8` | ebonheart, grand council chambers | `furn_com_rm_bench_02` | CLIP 2-3:in_impbig_wall_01 @1 |
| `0x050d6a` | ebonheart, grand council chambers tower | `furn_com_pm_stool_02` | CLIP 13-14:in_impsmall_spiral_end_01 @1 |
| `0x024178` | ebonheart, hawkmoth legion garrison | `furn_com_pm_stool_02` | CLIP 10-11:in_impsmall_endcap_01 @1 |
| `0x02417c` | ebonheart, hawkmoth legion garrison | `furn_com_pm_stool_02` | CLIP 13-14:in_impsmall_endcap_01 @2 |
| `0x06aaed` | ebonheart, imperial commission | `furn_com_r_chair_01` | CLIP 10-11:furn_com_r_table_01 @2 |
| `0x06ab13` | ebonheart, imperial commission | `furn_com_rm_bench_02` | CLIP 2-3:in_impsmall_r_corner_01 @1 |
| `0x0240e3` | ebonheart, imperial guard garrison | `active_com_bed_05` | CLIP 10-11:furn_com_rm_table_05 @1 |
| `0x0240ec` | ebonheart, imperial guard garrison | `furn_com_rm_stool_01` | CLIP 2-4:in_impsmall_corner_01 @1 |
| `0x0228f6` | ebonheart, six fishes | `furn_com_rm_barstool` | CLIP 5-6:furn_com_rm_bar_02 @2 |
| `0x0228f8` | ebonheart, six fishes | `furn_com_rm_barstool` | CLIP 8-9:furn_com_rm_bar_03 @2 |
| `0x0228fb` | ebonheart, six fishes | `furn_com_rm_barstool` | CLIP 5-6:furn_com_rm_bar_01 @2 |
| `0x0228fd` | ebonheart, six fishes | `furn_com_rm_barstool` | CLIP 11-12:in_c_plain_room_side @1 |
| `0x04919f` | elf-skerring, cabin | `active_de_bedroll` | CLIP 11-12:com_cupboard_01_booze @1 |
| `0x0491a3` | elf-skerring, cabin | `furn_com_pm_chair_02` | CLIP 4-5:in_de_shipcabin @1 |
| `0x049175` | elf-skerring, upper level | `active_de_bed_29` | CLIP 11-12:in_de_ship_upperlevel @1 |
| `0x03ef3e` | endusal, kagrenac's study | `furn_dwrv_stool10` | CLIP 14-15:furn_dwrv_table10 @1 |
| `0x03ef3f` | endusal, kagrenac's study | `furn_dwrv_stool10` | CLIP 8-9:dwrv_endusal_desk00 @1 |
| `0x03ef40` | endusal, kagrenac's study | `furn_dwrv_stool10` | CLIP 10-11:dwrv_desk00 @2 |
| `0x03ef43` | endusal, kagrenac's study | `furn_dwrv_stool10` | CLIP 5-6:dwrv_desk00 @1 |
| `0x03ef49` | endusal, kagrenac's study | `furn_dwrv_stool10` | CLIP 8-9:in_dwrv_corr2_00 @1 |
| `0x03ef4d` | endusal, kagrenac's study | `furn_dwrv_bench00` | CLIP 10-11:furn_dwrv_table00 @2 |
| `0x04a450` | erabenimsun camp, assemmus' yurt | `active_de_bedroll` | CLIP 2-7:in_ashl_tent_banner_03 @4 |
| `0x04db1d` | fair helas, cabin | `furn_de_ex_stool_02` | CLIP 13-14:in_de_shipcabin @1 |
| `0x04db32` | fair helas, upper level | `active_de_p_bed_28` | CLIP 11-12:in_de_ship_upperlevel @1 |
| `0x04db33` | fair helas, upper level | `active_de_p_bed_28` | CLIP 10-11:in_de_ship_upperlevel @1 |
| `0x01b5e1` | falasmaryon, missun akin's hut | `furn_de_p_bench_03` | CLIP 10-11:in_stronghold_dome00 @1 |
| `0x01b5e2` | falasmaryon, missun akin's hut | `furn_de_p_bench_03` | CLIP 10-11:in_stronghold_dome00 @1 |
| `0x01b5e3` | falasmaryon, missun akin's hut | `active_de_p_bed_28` | CLIP 11-12:in_stronghold_dome00 @1 |
| `0x049263` | falvillo's endeavor, cabin | `active_de_p_bed_28` | CLIP 11-12:in_de_shipcabin @1 |
| `0x049220` | falvilo's endeavor, upper level | `active_de_bed_29` | CLIP 14-15:com_chest_11_moonsugar @1 |
| `0x04af08` | galom daeus, entry | `furn_dwrv_bench00` | CLIP 13-14:in_dwrv_corr2_03 @2 |
| `0x04af0b` | galom daeus, entry | `furn_dwrv_stool10` | CLIP 13-14:dwrv_chest00_arenara1 @1 |
| `0x04af0c` | galom daeus, entry | `furn_dwrv_stool10` | CLIP 10-11:dwrv_chest00_arenara2 @2 |
| `0x04af13` | galom daeus, entry | `furn_dwrv_stool10` | CLIP 13-14:furn_dwrv_table20 @1 |
| `0x04ae8e` | galom daeus, observatory | `furn_dwrv_stool10` | CLIP 13-14:furn_dwrv_table00 @1 |
| `0x04ae8f` | galom daeus, observatory | `furn_dwrv_stool10` | CLIP 10-11:furn_dwrv_table00 @1 |
| `0x0421d2` | ghostgate, tower of dawn | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @2 |
| `0x0421d8` | ghostgate, tower of dawn | `furn_de_r_bench_01` | CLIP 11-12:in_velothismall_pit_02 @1 |
| `0x042384` | ghostgate, tower of dawn lower level | `active_de_r_bed_17` | CLIP 11-12:furn_de_r_table_09 @1 |
| `0x042389` | ghostgate, tower of dawn lower level | `active_de_pr_bed_07` | CLIP 11-12:furn_de_r_wallscreen_01 @1 |
| `0x042276` | ghostgate, tower of dusk | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_08 @2 |
| `0x042287` | ghostgate, tower of dusk | `active_de_pr_bed_08` | CLIP 10-11:light_de_lamp_01 @1 |
| `0x04229f` | ghostgate, tower of dusk | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @1 |
| `0x0422a6` | ghostgate, tower of dusk | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_07 @2 |
| `0x0422a7` | ghostgate, tower of dusk | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @2 |
| `0x0422a8` | ghostgate, tower of dusk | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_07 @2 |
| `0x0422d8` | ghostgate, tower of dusk | `furn_de_r_bench_01` | CLIP 11-12:in_velothismall_pit_02 @1 |
| `0x0422d9` | ghostgate, tower of dusk | `furn_de_r_bench_01` | CLIP 11-12:in_velothismall_pit_02 @1 |
| `0x0424dd` | ghostgate, tower of dusk lower level | `active_de_pr_bed_21` | CLIP 13-14:furn_de_p_table_02 @1 |
| `0x01bb23` | gnaar mok, anglalos's shack | `active_de_p_bed_28` | CLIP 10-11:com_sack_03_ingredients @1 |
| `0x01bb2b` | gnaar mok, anglalos's shack | `furn_de_ex_stool_02` | CLIP 5-6:furn_de_ex_table_02 @2 |
| `0x01ba86` | gnaar mok, arenim manor | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_03 @1 |
| `0x01bb47` | gnaar mok, caryarel's shack | `active_de_bed_30` | CLIP 11-12:furn_de_ex_stool_02 @1 |
| `0x01bb53` | gnaar mok, caryarel's shack | `furn_de_ex_stool_02` | CLIP 11-12:furn_de_ex_stool_02 @2 |
| `0x01b9e6` | gnaar mok, druegh-jigger's rest | `active_de_bed_29` | CLIP 11-12:in_de_shack_01 @1 |
| `0x01b9e7` | gnaar mok, druegh-jigger's rest | `active_de_bed_30` | CLIP 13-14:barrel_01_empty @1 |
| `0x01b9f6` | gnaar mok, druegh-jigger's rest | `furn_de_ex_stool_02` | CLIP 14-15:furn_de_ex_stool_02 @1 |
| `0x01b9f7` | gnaar mok, druegh-jigger's rest | `furn_de_ex_stool_02` | CLIP 11-12:furn_de_ex_stool_02 @2 |
| `0x01bb6d` | gnaar mok, jerian dolbanitte's shack | `active_de_p_bed_28` | CLIP 11-12:in_de_shack_04 @1 |
| `0x01bb6f` | gnaar mok, jerian dolbanitte's shack | `furn_de_ex_stool_02` | CLIP 5-6:furn_de_ex_table_03 @2 |
| `0x01bb70` | gnaar mok, jerian dolbanitte's shack | `furn_de_ex_stool_02` | CLIP 11-12:com_sack_03_ingredients @2 |
| `0x01bbcf` | gnaar mok, mush-mere's shack | `furn_de_ex_stool_02` | CLIP 7-8:furn_de_ex_table_02 @5 |
| `0x01baf9` | gnaar mok, nadene rotheran's shack | `active_de_bed_30` | CLIP 10-11:in_de_shack_01 @1 |
| `0x01bafb` | gnaar mok, nadene rotheran's shack | `active_de_bed_29` | CLIP 11-12:in_de_shack_01 @1 |
| `0x01bb08` | gnaar mok, nadene rotheran's shack | `furn_de_ex_stool_02` | CLIP 13-14:furn_de_ex_table_03 @1 |
| `0x01bb09` | gnaar mok, nadene rotheran's shack | `furn_de_ex_stool_02` | CLIP 14-15:com_sack_02_chpfood3 @1 |
| `0x01bb95` | gnaar mok, rostlogi's shack | `active_de_bed_30` | CLIP 2-4:in_de_shack_04 @1 |
| `0x0060f1` | gnisis, abelmawia hut | `active_de_p_bed_04` | CLIP 2-3:in_redoran_hut_01 @1 |
| `0x006107` | gnisis, abelmawia hut | `furn_com_pm_chair_02` | CLIP 8-9:furn_de_p_table_04 @3 |
| `0x04c943` | gnisis, abelmawia hut | `furn_com_pm_chair_02` | CLIP 10-11:furn_de_p_table_04 @1 |
| `0x05f39f` | gnisis, abelmawia hut | `furn_com_pm_chair_02` | CLIP 5-6:furn_redoran_hearth_02 @2 |
| `0x006136` | gnisis, almu cave dwelling | `active_de_p_bed_28` | CLIP 11-12:in_velothicave_03 @1 |
| `0x00842d` | gnisis, arvs-drelen | `furn_de_p_bench_03` | CLIP 10-11:in_velothismall_rail_01 @2 |
| `0x00842e` | gnisis, arvs-drelen | `active_de_p_bed_28` | CLIP 11-12:in_velothismall_room_11 @1 |
| `0x00842f` | gnisis, arvs-drelen | `active_de_p_bed_28` | CLIP 11-12:in_velothismall_room_11 @1 |
| `0x008430` | gnisis, arvs-drelen | `active_de_p_bed_28` | CLIP 11-12:in_velothismall_room_11 @1 |
| `0x008431` | gnisis, arvs-drelen | `furn_de_p_bench_03` | CLIP 10-11:in_velothismall_room_11 @2 |
| `0x008432` | gnisis, arvs-drelen | `active_de_p_bed_04` | CLIP 10-11:de_p_table_01_pos3 @1 |
| `0x008433` | gnisis, arvs-drelen | `active_de_p_bed_04` | CLIP 13-14:de_p_table_01_pos3 @1 |
| `0x008434` | gnisis, arvs-drelen | `active_de_p_bed_04` | CLIP 10-11:de_p_table_01_pos4 @1 |
| `0x008435` | gnisis, arvs-drelen | `active_de_p_bed_04` | CLIP 13-14:de_p_table_01_pos4 @1 |
| `0x0094a3` | gnisis, arvs-drelen | `active_de_p_bed_10` | CLIP 10-11:in_velothismall_room_09 @1 |
| `0x00bbff` | gnisis, arvs-drelen | `furn_de_p_stool_02` | CLIP 10-11:in_velothismall_room_09 @1 |
| `0x00bc03` | gnisis, arvs-drelen | `furn_de_p_stool_02` | CLIP 13-14:furn_de_p_table_05 @1 |
| `0x00bc05` | gnisis, arvs-drelen | `furn_de_p_stool_02` | CLIP 10-11:in_velothismall_room_09 @1 |
| `0x04c8bd` | gnisis, barracks | `active_de_p_bed_03` | CLIP 11-12:in_redoran_hut_bfloor_02 @1 |
| `0x04c8be` | gnisis, barracks | `active_de_p_bed_03` | CLIP 11-12:in_redoran_hut_bfloor_02 @1 |
| `0x04c8bf` | gnisis, barracks | `active_de_p_bed_03` | CLIP 11-12:in_redoran_hut_bfloor_02 @1 |
| `0x04c8c0` | gnisis, barracks | `active_de_p_bed_03` | CLIP 13-14:light_de_lamp_01_128 @1 |
| `0x04c8d0` | gnisis, barracks | `furn_de_p_stool_01` | CLIP 13-14:furn_de_p_table_02 @2 |
| `0x04c8d1` | gnisis, barracks | `furn_de_p_stool_01` | CLIP 13-14:in_redoran_barracks_01 @2 |
| `0x04c8d2` | gnisis, barracks | `furn_de_p_stool_01` | CLIP 10-11:in_redoran_barracks_01 @2 |
| `0x04c8d4` | gnisis, barracks | `furn_de_p_stool_01` | CLIP 2-7:in_redoran_barracks_01 @1 |
| `0x04c917` | gnisis, barracks | `furn_de_p_stool_01` | CLIP 2-7:in_redoran_barracks_01 @1 |
| `0x00817a` | gnisis, dinadad hut | `active_de_p_bed_10` | CLIP 13-14:furn_de_p_table_05 @1 |
| `0x009509` | gnisis, lasamsi cave dwelling | `active_de_p_bed_28` | CLIP 11-12:in_velothicave_02 @1 |
| `0x064de6` | gnisis, lower eggmine | `active_de_bedroll` | CLIP 10-11:in_mold_rock_04 @1 |
| `0x00823c` | gnisis, madach tradehouse | `active_de_pr_bed_08` | CLIP 4-5:light_de_lamp_01 @1 |
| `0x008263` | gnisis, madach tradehouse | `active_de_r_bed_20` | CLIP 7-8:light_de_lamp_02_128 @1 |
| `0x00826d` | gnisis, madach tradehouse | `furn_com_r_chair_01` | CLIP 10-11:furn_com_r_table_01 @1 |
| `0x008287` | gnisis, madach tradehouse | `furn_com_rm_barstool` | CLIP 13-14:furn_com_rm_bar_03 @1 |
| `0x00828a` | gnisis, madach tradehouse | `furn_com_rm_barstool` | CLIP 8-9:furn_com_rm_bar_01 @2 |
| `0x008340` | gnisis, madach tradehouse | `furn_com_r_chair_01` | CLIP 13-14:furn_com_r_table_01 @1 |
| `0x00bc34` | gnisis, man-llu hut | `active_de_p_bed_28` | CLIP 11-12:in_redoran_hut_01 @1 |
| `0x04c952` | gnisis, man-llu hut | `furn_de_p_stool_01` | CLIP 10-11:furn_redoran_hearth_02 @1 |
| `0x0081ba` | gnisis, mantiti cave dwelling | `active_de_p_bed_28` | CLIP 11-12:in_velothicave_01 @1 |
| `0x0081bb` | gnisis, mantiti cave dwelling | `active_de_p_bed_28` | CLIP 11-12:in_velothicave_01 @1 |
| `0x008139` | gnisis, shand hut | `furn_de_p_stool_02` | CLIP 11-12:de_p_chest_02_mclothes3 @2 |
| `0x04c96b` | gnisis, shand hut | `furn_de_p_stool_01` | CLIP 10-11:furn_redoran_hearth_02 @2 |
| `0x008396` | gnisis, shishara hut | `active_de_p_bed_04` | CLIP 2-3:in_redoran_hut_01 @1 |
| `0x0083dd` | gnisis, tansumiran cave dwelling | `active_de_p_bed_28` | CLIP 11-12:in_velothicave_04 @1 |
| `0x0083e4` | gnisis, tansumiran cave dwelling | `furn_de_p_stool_02` | CLIP 10-11:furn_de_screen_guar_01 @1 |
| `0x0083e5` | gnisis, tansumiran cave dwelling | `furn_de_p_stool_02` | CLIP 10-11:crate_01_eggs @1 |
| `0x00841e` | gnisis, temple | `active_de_p_bed_03` | CLIP 11-12:in_velothismall_room_04 @1 |
| `0x00841f` | gnisis, temple | `active_de_p_bed_03` | CLIP 11-12:in_velothismall_room_04 @1 |
| `0x00818c` | gnisis, vabdas hut | `active_de_p_bed_28` | CLIP 11-12:in_r_s_int_corner_01 @1 |
| `0x008194` | gnisis, vabdas hut | `furn_de_p_chair_02` | CLIP 13-14:furn_de_p_table_02 @1 |
| `0x00bcad` | gnisis, vabdas hut | `active_de_p_bed_16` | CLIP 10-11:de_p_table_01_pos3 @1 |
| `0x008150` | gnisis, yahaz hut | `active_de_p_bed_13` | CLIP 2-7:in_redoran_hut_01 @1 |
| `0x05ffe8` | gnisis, yahaz hut | `furn_com_pm_chair_02` | CLIP 13-14:furn_redoran_hearth_02 @1 |
| `0x06bbac` | gro-bagrat plantation | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @2 |
| `0x06bbb4` | gro-bagrat plantation | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_07 @1 |
| `0x0490dd` | grytewake, cabin | `furn_de_p_stool_01` | CLIP 2-3:in_de_shipcabin @1 |
| `0x049118` | grytewake, upper level | `active_de_p_bed_28` | CLIP 11-12:in_de_ship_upperlevel @1 |
| `0x049119` | grytewake, upper level | `active_de_p_bed_28` | CLIP 11-12:in_de_ship_upperlevel @1 |
| `0x04911a` | grytewake, upper level | `active_de_bed_29` | CLIP 1-2:in_de_ship_upperlevel @1 |
| `0x04911b` | grytewake, upper level | `active_de_bed_30` | CLIP 11-12:active_de_p_bed_28 @1 |
| `0x01cffa` | hla oad, fatleg's drop off | `furn_de_ex_stool_02` | CLIP 13-14:furn_de_ex_table_03 @1 |
| `0x01d013` | hla oad, fatleg's drop off | `furn_de_ex_stool_02` | CLIP 11-12:furn_de_ex_stool_02 @2 |
| `0x01d014` | hla oad, fatleg's drop off | `furn_de_ex_stool_02` | CLIP 10-11:furn_de_ex_table_03 @2 |
| `0x01d015` | hla oad, fatleg's drop off | `furn_de_ex_stool_02` | CLIP 2-3:in_de_shack_01 @1 |
| `0x01d06a` | hla oad, relien rirne's house | `active_de_p_bed_28` | CLIP 11-12:in_de_shack_05 @1 |
| `0x01d0dc` | hla oad, shurkul gro-sharga's house | `active_de_p_bed_28` | CLIP 11-12:in_de_shack_03 @1 |
| `0x007492` | hlormaren, dome | `furn_de_p_bench_03` | CLIP 10-11:in_stronghold_dome00 @1 |
| `0x007493` | hlormaren, dome | `furn_de_p_bench_03` | CLIP 10-11:in_stronghold_dome00 @1 |
| `0x007494` | hlormaren, dome | `active_de_p_bed_13` | CLIP 14-15:in_stronghold_dome00 @1 |
| `0x007496` | hlormaren, dome | `active_de_p_bed_28` | CLIP 11-12:in_stronghold_dome00 @1 |
| `0x007497` | hlormaren, dome | `active_de_p_bed_28` | CLIP 11-12:in_stronghold_dome00 @1 |
| `0x0073a2` | hlormaren, keep, bottom level | `active_de_p_bed_09` | CLIP 10-11:in_stronghold_hall00 @1 |
| `0x0073bf` | hlormaren, keep, bottom level | `furn_de_p_bench_03` | CLIP 10-11:in_stronghold_hall01 @2 |
| `0x0073f0` | hlormaren, keep, bottom level | `active_de_p_bed_13` | CLIP 10-11:in_stronghold_hall00 @1 |
| `0x005f22` | hlormaren, keep, top level | `active_de_p_bed_11` | CLIP 10-11:in_stronghold_hall00 @1 |
| `0x005f3b` | hlormaren, keep, top level | `active_de_p_bed_09` | CLIP 10-11:in_stronghold_hall00 @1 |
| `0x005f4b` | hlormaren, keep, top level | `furn_de_p_bench_03` | CLIP 10-11:furn_de_p_table_04 @2 |
| `0x007384` | hlormaren, keep, top level | `active_de_p_bed_28` | CLIP 11-12:in_stronghold_hall00 @1 |
| `0x007385` | hlormaren, keep, top level | `active_de_p_bed_28` | CLIP 11-12:in_stronghold_hall00 @1 |
| `0x007d50` | hlormaren, underground | `furn_de_p_bench_04` | CLIP 5-6:in_stronghold_divider10 @3 |
| `0x007da0` | hlormaren, underground | `furn_de_p_stool_01` | CLIP 2-3:in_stronghold_hall00 @1 |
| `0x007db1` | hlormaren, underground | `furn_de_p_bench_04` | CLIP 10-11:in_stronghold_hall01 @2 |
| `0x007db3` | hlormaren, underground | `furn_de_p_stool_01` | CLIP 2-4:in_stronghold_divider10 @1 |
| `0x007db8` | hlormaren, underground | `furn_de_p_stool_01` | CLIP 10-11:in_stronghold_hall00 @1 |
| `0x007dba` | hlormaren, underground | `active_de_p_bed_03` | CLIP 11-12:in_stronghold_hall01 @1 |
| `0x007dc0` | hlormaren, underground | `furn_de_p_bench_04` | CLIP 10-11:in_stronghold_hall00 @1 |
| `0x007dc1` | hlormaren, underground | `furn_de_p_bench_04` | CLIP 10-11:in_stronghold_hall00 @1 |
| `0x007dc2` | hlormaren, underground | `furn_de_p_bench_04` | CLIP 10-11:in_stronghold_hall01 @1 |
| `0x007dc3` | hlormaren, underground | `furn_de_p_bench_04` | CLIP 2-3:in_stronghold_hall00 @1 |
| `0x073763` | holamayan monastery | `active_de_p_bed_09` | CLIP 14-15:de_p_chest_02_pos3 @1 |
| `0x073883` | holamayan monastery | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_chair_03 @1 |
| `0x073887` | holamayan monastery | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @1 |
| `0x073889` | holamayan monastery | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @1 |
| `0x01c902` | ibar-dad | `active_de_p_bed_28` | CLIP 11-12:in_moldcave_05 @1 |
| `0x0247b7` | ihinipalit, shrine | `active_de_r_bed_06` | CLIP 2-3:light_de_lamp_09_red @1 |
| `0x0247bb` | ihinipalit, shrine | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_07 @2 |
| `0x066db7` | imperial prison ship | `active_de_bed_30` | CLIP 10-11:in_prison_ship @1 |
| `0x066db8` | imperial prison ship | `active_de_bed_30` | CLIP 11-12:in_prison_ship @1 |
| `0x066db9` | imperial prison ship | `active_de_bed_30` | CLIP 10-11:in_prison_ship @1 |
| `0x066dba` | imperial prison ship | `active_de_bed_30` | CLIP 10-11:in_prison_ship @1 |
| `0x066de0` | imperial prison ship | `furn_com_pm_stool_02` | CLIP 2-4:furn_de_shack_post @1 |
| `0x066de1` | imperial prison ship | `furn_com_pm_stool_02` | CLIP 13-14:in_prison_ship @1 |
| `0x066de3` | imperial prison ship | `furn_com_pm_stool_02` | CLIP 8-9:in_prison_ship @4 |
| `0x066de5` | imperial prison ship | `furn_com_pm_stool_02` | CLIP 13-14:in_prison_ship @1 |
| `0x066de7` | imperial prison ship | `furn_com_pm_stool_02` | CLIP 13-14:in_prison_ship @1 |
| `0x066e21` | imperial prison ship | `active_de_bed_30` | CLIP 11-12:in_prison_ship @1 |
| `0x066e25` | imperial prison ship | `active_de_bed_30` | CLIP 11-12:in_prison_ship @1 |
| `0x066e28` | imperial prison ship | `active_de_bed_30` | CLIP 11-12:in_prison_ship @1 |
| `0x066e5d` | imperial prison ship | `active_de_bed_30` | CLIP 10-11:in_prison_ship @1 |
| `0x066e61` | imperial prison ship | `active_de_bed_30` | CLIP 1-2:in_prison_ship @1 |
| `0x066e63` | imperial prison ship | `active_de_bed_30` | CLIP 10-11:in_prison_ship @1 |
| `0x0429ee` | indarys manor | `active_de_p_bed_04` | CLIP 13-14:furn_de_p_table_05 @1 |
| `0x0429ef` | indarys manor | `active_de_p_bed_04` | CLIP 11-12:furn_de_p_table_05 @2 |
| `0x0429f0` | indarys manor | `active_de_p_bed_04` | CLIP 10-11:furn_de_p_table_05 @1 |
| `0x0429f1` | indarys manor | `active_de_p_bed_04` | CLIP 10-11:furn_de_p_table_05 @1 |
| `0x042afd` | indarys manor | `furn_de_p_chair_01` | CLIP 10-11:furn_de_bar_01 @1 |
| `0x042b07` | indarys manor | `furn_de_p_chair_01` | CLIP 5-6:furn_de_p_table_02 @2 |
| `0x042b0d` | indarys manor | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_08 @1 |
| `0x042b0e` | indarys manor | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_08 @2 |
| `0x042b23` | indarys manor, berendas' house | `active_de_p_bed_28` | CLIP 11-12:in_redoran_hut_01 @1 |
| `0x042ba8` | indarys manor, manor services | `active_de_p_bed_10` | CLIP 11-12:furn_de_p_table_05 @1 |
| `0x042c13` | indarys manor, manor services | `active_de_p_bed_10` | CLIP 13-14:furn_de_p_table_02 @1 |
| `0x0429ac` | indarys manor, raram's house | `active_de_p_bed_11` | CLIP 10-11:furn_de_p_table_05 @1 |
| `0x0429d4` | indarys manor, raram's house | `furn_de_p_chair_02` | CLIP 10-11:light_de_lamp_02 @2 |
| `0x043200` | kaushtababi camp, adibael's yurt | `active_de_p_bed_28` | CLIP 11-12:in_ashl_tent_01 @1 |
| `0x018dc9` | khuul, aldi's shack | `active_de_bed_30` | CLIP 11-12:in_de_shack_05 @1 |
| `0x018dcd` | khuul, aldi's shack | `furn_de_ex_stool_02` | CLIP 5-6:furn_de_ex_table_03 @4 |
| `0x018d8e` | khuul, brurid's shack | `active_de_bed_30` | CLIP 11-12:in_de_shack_01 @1 |
| `0x018d8f` | khuul, brurid's shack | `active_de_bed_29` | CLIP 11-12:in_de_shack_01 @1 |
| `0x018d9e` | khuul, brurid's shack | `furn_de_ex_stool_02` | CLIP 14-15:furn_de_ex_stool_02 @2 |
| `0x018d9f` | khuul, brurid's shack | `furn_de_ex_stool_02` | CLIP 11-12:furn_de_ex_stool_02 @1 |
| `0x018e1c` | khuul, endris dilmyn's shack | `active_de_bed_30` | CLIP 11-12:in_de_shack_05 @2 |
| `0x018d66` | khuul, helga's shack | `active_de_bed_30` | CLIP 11-12:in_de_shack_04 @2 |
| `0x018d76` | khuul, helga's shack | `furn_de_ex_stool_02` | CLIP 2-3:in_de_shack_04 @1 |
| `0x018e3b` | khuul, miron garer's shack | `active_de_bed_30` | CLIP 11-12:in_de_shack_02 @1 |
| `0x018e74` | khuul, nelmyne andules's shack | `active_de_bed_30` | CLIP 2-3:in_de_shack_04 @1 |
| `0x018e7e` | khuul, nelmyne andules's shack | `furn_de_ex_stool_02` | CLIP 10-11:in_de_shack_04 @1 |
| `0x018e9e` | khuul, rivame samandas's shack | `active_de_bed_30` | CLIP 11-12:in_de_shack_05 @1 |
| `0x018ded` | khuul, svadstar's shack | `active_de_bed_30` | CLIP 1-2:crate_01_empty @1 |
| `0x018ed4` | khuul, thongar's tradehouse | `active_de_p_bed_28` | CLIP 11-12:in_redoran_hut_01 @1 |
| `0x018ed9` | khuul, thongar's tradehouse | `furn_de_ex_stool_02` | CLIP 4-5:furn_de_ex_table_03 @5 |
| `0x05d2f7` | kogoruhn, dome of pollock's eve | `furn_de_p_bench_03` | CLIP 11-12:furn_de_ex_table_03 @3 |
| `0x05d2f8` | kogoruhn, dome of pollock's eve | `furn_de_p_stool_02` | CLIP 14-15:furn_de_p_bench_03 @1 |
| `0x05d303` | kogoruhn, dome of urso | `furn_de_ex_stool_01` | CLIP 11-12:furn_de_ex_bench_01 @1 |
| `0x05d305` | kogoruhn, dome of urso | `furn_de_ex_bench_01` | CLIP 10-11:in_stronghold_dome00 @2 |
| `0x05d308` | kogoruhn, dome of urso | `furn_de_p_stool_02` | CLIP 14-15:furn_de_ex_table_01 @1 |
| `0x05d309` | kogoruhn, dome of urso | `furn_de_p_stool_02` | CLIP 14-15:furn_de_p_chair_01 @4 |
| `0x05d3ef` | kogoruhn, hall of maki | `furn_de_r_chair_03` | CLIP 11-12:furn_de_r_table_08 @1 |
| `0x05d3f0` | kogoruhn, hall of maki | `furn_de_p_stool_02` | CLIP 11-12:furn_de_table10 @4 |
| `0x05d3f1` | kogoruhn, hall of maki | `furn_de_p_chair_01` | CLIP 14-15:furn_de_r_table_08 @1 |
| `0x05d3f2` | kogoruhn, hall of maki | `furn_de_ex_stool_02` | CLIP 11-12:furn_de_r_table_08 @1 |
| `0x05d3f3` | kogoruhn, hall of maki | `furn_de_ex_bench_01` | CLIP 13-14:in_strongruin2_corr1_00 @2 |
| `0x05d3f4` | kogoruhn, hall of maki | `furn_de_ex_stool_02` | CLIP 13-14:in_strongruin2_corr1_00 @2 |
| `0x05d3f6` | kogoruhn, hall of maki | `furn_de_ex_stool_02` | CLIP 11-12:furn_de_ex_table_03 @1 |
| `0x05d3f9` | kogoruhn, hall of maki | `furn_de_p_stool_02` | CLIP 13-14:in_strongruin2_corr1_00 @1 |
| `0x05d3fe` | kogoruhn, hall of maki | `furn_de_p_chair_02` | CLIP 11-12:furn_de_p_table_01 @3 |
| `0x05d400` | kogoruhn, hall of maki | `furn_de_p_stool_01` | CLIP 11-12:furn_de_p_table_01 @1 |
| `0x05d473` | kogoruhn, hall of phisto | `furn_de_p_stool_01` | CLIP 11-12:furn_de_ex_stool_02 @3 |
| `0x05d476` | kogoruhn, hall of phisto | `furn_de_r_chair_03` | CLIP 14-15:furn_de_r_bench_01 @1 |
| `0x05d4d1` | kogoruhn, hall of the watchful touch | `furn_de_ex_stool_01` | CLIP 2-7:in_strongruin_hall00 @1 |
| `0x05d4d2` | kogoruhn, hall of the watchful touch | `furn_de_ex_stool_02` | CLIP 14-15:furn_de_ex_table_01 @4 |
| `0x05d4d3` | kogoruhn, hall of the watchful touch | `furn_de_p_bench_03` | CLIP 10-11:furn_de_ex_stool_02 @2 |
| `0x05d4d5` | kogoruhn, hall of the watchful touch | `furn_de_p_chair_02` | CLIP 14-15:furn_de_ex_table_01 @1 |
| `0x05d4d6` | kogoruhn, hall of the watchful touch | `furn_de_p_chair_02` | CLIP 11-12:furn_de_ex_table_01 @4 |
| `0x05d678` | kogoruhn, vault of aerode | `furn_de_ex_stool_02` | CLIP 14-15:furn_de_ex_stool_02 @2 |
| `0x05d679` | kogoruhn, vault of aerode | `furn_de_ex_stool_02` | CLIP 10-11:in_strongruin_wall10 @1 |
| `0x05d67c` | kogoruhn, vault of aerode | `furn_de_p_stool_02` | CLIP 11-12:furn_de_ex_table_02 @3 |
| `0x05d67e` | kogoruhn, vault of aerode | `furn_de_ex_bench_01` | CLIP 10-11:in_strongruin2_corr2_03 @2 |
| `0x05d680` | kogoruhn, vault of aerode | `furn_de_ex_stool_02` | CLIP 11-12:furn_de_ex_bench_01 @4 |
| `0x05d685` | kogoruhn, vault of aerode | `furn_de_p_bench_03` | CLIP 11-12:furn_de_p_table_04 @1 |
| `0x05d686` | kogoruhn, vault of aerode | `furn_de_p_bench_04` | CLIP 11-12:furn_de_p_table_01 @1 |
| `0x05d688` | kogoruhn, vault of aerode | `furn_de_p_chair_02` | CLIP 10-11:furn_de_p_table_01 @1 |
| `0x05d689` | kogoruhn, vault of aerode | `furn_de_p_stool_01` | CLIP 11-12:furn_de_ex_table_01 @4 |
| `0x05d68a` | kogoruhn, vault of aerode | `furn_de_p_stool_02` | CLIP 11-12:furn_de_ex_table_02 @3 |
| `0x049bb9` | kudanat | `active_de_bed_30` | CLIP 11-12:in_lavacave_05 @1 |
| `0x050571` | kumarahaz | `active_de_p_bed_28` | CLIP 11-12:in_ar_10 @1 |
| `0x0505a6` | kumarahaz | `active_de_bedroll` | CLIP 13-14:in_lavacave_27 @1 |
| `0x01ae4e` | kunirai | `furn_com_pm_stool_02` | CLIP 10-11:in_mudcave_10 @2 |
| `0x05061a` | kunirai | `furn_de_ex_stool_02` | CLIP 10-11:ex_common_plat_end @1 |
| `0x050629` | kunirai | `active_de_p_bed_28` | CLIP 10-11:ex_common_plat_end @1 |
| `0x050638` | kunirai | `active_de_bedroll` | CLIP 10-11:ex_common_plat_end @2 |
| `0x064619` | kunirai | `active_de_bedroll` | CLIP 2-3:ex_common_plat_end @1 |
| `0x06463d` | kunirai | `furn_de_ex_stool_01` | CLIP 10-11:furn_de_ex_table_03 @1 |
| `0x064661` | kunirai | `active_de_bedroll` | CLIP 2-3:in_mudcave_25 @1 |
| `0x057d8b` | llirala's shack | `furn_de_ex_stool_02` | CLIP 14-15:com_basket_01_pos @1 |
| `0x02d0c6` | llovyn's farmhouse | `furn_de_ex_stool_02` | CLIP 13-14:furn_de_ex_table_02 @1 |
| `0x02d0ca` | llovyn's farmhouse | `furn_de_ex_stool_02` | CLIP 10-11:in_hlaalu_room_corner @1 |
| `0x04da0c` | lonely shipwreck, lower level | `furn_de_ex_stool_01` | CLIP 11-12:in_de_shipwreckll_lg @2 |
| `0x0543da` | maar gan, andus tradehouse | `furn_de_p_chair_02` | CLIP 10-11:furn_de_p_table_01 @1 |
| `0x0543f7` | maar gan, andus tradehouse | `furn_de_p_chair_02` | CLIP 10-11:furn_de_p_table_01 @1 |
| `0x05812f` | maar gan, andus tradehouse | `active_de_r_bed_20` | CLIP 10-11:furn_de_r_table_09 @1 |
| `0x058135` | maar gan, andus tradehouse | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_08 @2 |
| `0x03478a` | maar gan, assi serimilk's hut | `furn_de_p_stool_02` | CLIP 2-7:in_redoran_hut_01 @1 |
| `0x0347b4` | maar gan, assi serimilk's hut | `active_de_p_bed_28` | CLIP 11-12:in_redoran_hut_01 @1 |
| `0x034608` | maar gan, assirari zama-rasour's hut | `active_de_p_bed_28` | CLIP 11-12:in_redoran_hut_01 @1 |
| `0x03913a` | maar gan, guard tower 1 | `active_de_p_bed_28` | CLIP 11-12:in_redoran_hut_bfloor_01 @1 |
| `0x03913b` | maar gan, guard tower 1 | `active_de_p_bed_28` | CLIP 11-12:in_redoran_hut_bfloor_01 @1 |
| `0x039156` | maar gan, guard tower 2 | `active_de_p_bed_28` | CLIP 11-12:in_redoran_hut_bfloor_01 @1 |
| `0x039157` | maar gan, guard tower 2 | `active_de_p_bed_28` | CLIP 11-12:in_redoran_hut_bfloor_01 @1 |
| `0x03917a` | maar gan, guard tower 3 | `active_de_p_bed_28` | CLIP 11-12:in_redoran_hut_bfloor_01 @1 |
| `0x034733` | maar gan, kind erushara's hut | `active_de_p_bed_10` | CLIP 2-3:furn_de_screen_guar_01 @1 |
| `0x052fb1` | maar gan, kind erushara's hut | `furn_de_p_stool_02` | CLIP 13-14:furn_de_bar_01 @1 |
| `0x052fb2` | maar gan, kind erushara's hut | `furn_de_p_stool_02` | CLIP 13-14:furn_de_bar_02 @1 |
| `0x0346a2` | maar gan, mabrelle geles's hut | `active_de_bed_30` | CLIP 11-12:in_redoran_hut_01 @1 |
| `0x038fa7` | maar gan, outpost | `active_de_p_bed_12` | CLIP 2-7:light_de_lamp_05_128 @1 |
| `0x052ffa` | maar gan, outpost | `furn_de_p_stool_02` | CLIP 2-3:in_r_s_int_corner_01 @1 |
| `0x03909e` | maar gan, shrine | `active_de_p_bed_28` | CLIP 11-12:in_r_s_room_02 @1 |
| `0x03909f` | maar gan, shrine | `active_de_p_bed_28` | CLIP 11-12:in_r_s_room_02 @1 |
| `0x0345a0` | maar gan, tashpi ashibael's hut | `active_de_p_bed_28` | CLIP 11-12:in_redoran_hut_01 @1 |
| `0x0530a5` | maar gan, ulisamsi shaddarnuran's hut | `furn_de_p_stool_02` | CLIP 5-6:furn_redoran_hearth_02 @2 |
| `0x0530a6` | maar gan, ulisamsi shaddarnuran's hut | `furn_de_p_stool_02` | CLIP 8-9:furn_redoran_hearth_02 @4 |
| `0x03461e` | maar gan, yeherradad's hut | `active_de_p_bed_28` | CLIP 11-12:in_redoran_hut_01 @1 |
| `0x0530b7` | maar gan, yeherradad's hut | `furn_de_p_stool_02` | CLIP 10-11:furn_redoran_hearth_02 @2 |
| `0x0530b8` | maar gan, yeherradad's hut | `furn_de_p_stool_02` | CLIP 10-11:furn_redoran_hearth_02 @1 |
| `0x04a00c` | maba-ilu | `active_de_p_bed_28` | CLIP 10-11:ex_common_plat_lrg @2 |
| `0x011f79` | mababi | `active_de_pr_bed_26` | CLIP 13-14:furn_de_p_table_05 @1 |
| `0x011fbe` | mababi | `furn_de_p_stool_02` | CLIP 13-14:furn_de_p_table_04 @1 |
| `0x013db9` | mababi | `furn_de_p_stool_02` | CLIP 5-6:furn_de_p_table_04 @2 |
| `0x013dc5` | mababi | `furn_de_p_stool_02` | CLIP 13-14:furn_de_p_table_04 @1 |
| `0x013de8` | mababi | `furn_de_p_chair_02` | CLIP 13-14:furn_de_p_table_05 @1 |
| `0x01c411` | mallapi | `furn_com_pm_stool_02` | CLIP 2-3:furn_de_screen_guar_01 @1 |
| `0x04d4fc` | mallapi | `active_de_p_bed_28` | CLIP 11-12:ex_common_plat_lrg @1 |
| `0x02d0af` | manat's farmhouse | `furn_de_ex_stool_02` | CLIP 5-6:furn_de_ex_table_03 @3 |
| `0x04febe` | mannammu | `active_de_p_bed_28` | CLIP 11-12:ex_common_plat_lrg @1 |
| `0x04feca` | mannammu | `active_de_p_bed_28` | CLIP 11-12:ex_common_plat_lrg @1 |
| `0x04ff08` | mannammu | `active_de_p_bed_28` | CLIP 11-12:ex_velothi_hilltent_01 @1 |
| `0x04ff09` | mannammu | `active_de_p_bed_28` | CLIP 2-3:ex_velothi_hilltent_01 @1 |
| `0x018530` | marandus, dome | `furn_de_p_bench_03` | CLIP 10-11:in_stronghold_dome00 @1 |
| `0x018531` | marandus, dome | `active_de_p_bed_13` | CLIP 10-11:in_stronghold_dome00 @1 |
| `0x01841d` | marandus, lower level | `active_de_p_bed_09` | CLIP 13-14:furn_de_screen_guar_01 @1 |
| `0x01841f` | marandus, lower level | `active_de_p_bed_09` | CLIP 10-11:furn_de_screen_guar_01 @1 |
| `0x018437` | marandus, lower level | `furn_de_p_bench_03` | CLIP 10-11:in_stronghold_hall01 @2 |
| `0x018464` | marandus, lower level | `furn_de_p_chair_01` | CLIP 10-11:furn_de_p_table_01 @1 |
| `0x018465` | marandus, lower level | `active_de_p_bed_13` | CLIP 10-11:furn_de_p_table_05 @1 |
| `0x018466` | marandus, lower level | `active_de_p_bed_13` | CLIP 13-14:in_stronghold_hall00 @1 |
| `0x0184a1` | marandus, lower level | `furn_de_p_bench_03` | CLIP 10-11:furn_de_p_table_04 @2 |
| `0x0184a2` | marandus, lower level | `furn_de_p_bench_04` | CLIP 10-11:in_stronghold_hall01 @1 |
| `0x0184a3` | marandus, lower level | `active_de_p_bed_09` | CLIP 10-11:furn_de_screen_guar_01 @1 |
| `0x0185a2` | marandus, upper level | `active_de_p_bed_11` | CLIP 14-15:com_sack_02_gold_100 @1 |
| `0x018690` | marandus, upper level | `active_de_p_bed_28` | CLIP 11-12:in_stronghold_hall00 @1 |
| `0x043151` | massahanud camp, sargon's yurt | `active_de_bedroll` | CLIP 11-12:active_de_bedroll @2 |
| `0x0163ba` | masseranit | `active_de_p_bed_28` | CLIP 11-12:ex_common_plat_lrg @1 |
| `0x0163c0` | masseranit | `active_de_p_bed_28` | CLIP 11-12:in_mudcave_26 @1 |
| `0x0163c1` | masseranit | `active_de_p_bed_28` | CLIP 11-12:in_mudcave_26 @1 |
| `0x0163c2` | masseranit | `active_de_p_bed_28` | CLIP 11-12:in_mudcave_26 @1 |
| `0x01afed` | mat | `active_de_p_bed_28` | CLIP 11-12:ex_common_plat_lrg @1 |
| `0x05072d` | mat | `furn_de_p_bench_03` | CLIP 11-12:ex_common_plat_lrg @1 |
| `0x050745` | mat | `active_de_bedroll` | CLIP 10-11:barrel_01_empty @1 |
| `0x05075f` | mat | `active_de_bedroll` | CLIP 7-8:furn_de_pathspear_04 @9 |
| `0x050760` | mat | `active_de_p_bed_28` | CLIP 11-12:ex_common_plat_lrg @1 |
| `0x050762` | mat | `furn_de_p_bench_03` | CLIP 10-11:furn_de_pathspear_03 @1 |
| `0x012e03` | mawia | `active_de_pr_bed_26` | CLIP 2-3:light_de_lamp_08_red @1 |
| `0x012e07` | mawia | `furn_com_rm_chair_03` | CLIP 10-11:furn_de_p_table_04 @1 |
| `0x050381` | milk | `active_de_p_bed_28` | CLIP 10-11:com_chest_01_empty @1 |
| `0x050390` | milk | `active_de_bedroll` | CLIP 10-11:in_moldcave_14 @1 |
| `0x050393` | milk | `furn_com_pm_chair_02` | CLIP 10-11:ex_common_plat_end @1 |
| `0x0503bc` | milk | `furn_com_p_bench_01` | CLIP 11-12:furn_de_p_chair_01 @1 |
| `0x0503ea` | milk | `furn_com_p_bench_01` | CLIP 8-9:barrel_01_ashyams @2 |
| `0x00b155` | minabi | `active_de_p_bed_28` | CLIP 11-12:furn_de_cushion_square_03 @1 |
| `0x055aa7` | minabi, bandit lair | `active_de_p_bed_28` | CLIP 11-12:ex_velothi_hilltent_01 @1 |
| `0x055aa8` | minabi, bandit lair | `active_de_p_bed_28` | CLIP 11-12:ex_velothi_hilltent_01 @1 |
| `0x055aa9` | minabi, bandit lair | `active_de_p_bed_28` | CLIP 11-12:ex_velothi_hilltent_01 @1 |
| `0x055aaa` | minabi, bandit lair | `active_de_p_bed_28` | CLIP 4-5:barrel_bandit_01 @1 |
| `0x055aab` | minabi, bandit lair | `active_de_p_bed_28` | CLIP 11-12:ex_velothi_hilltent_01 @1 |
| `0x055ab2` | minabi, bandit lair | `active_de_p_bed_28` | CLIP 2-3:ex_velothi_hilltent_01 @1 |
| `0x05da3d` | ministry of truth, holding cells | `active_de_bedroll` | CLIP 14-15:light_tikitorch00 @2 |
| `0x05db4f` | ministry of truth, prison keep | `furn_de_ex_stool_01` | CLIP 13-14:in_cavern_rail00 @1 |
| `0x03ba64` | molag mar, armigers stronghold | `active_de_p_bed_03` | CLIP 11-12:in_v_s_int_corner_01 @1 |
| `0x03ba65` | molag mar, armigers stronghold | `active_de_p_bed_03` | CLIP 11-12:in_v_s_int_corner_01 @1 |
| `0x03ba6a` | molag mar, armigers stronghold | `active_de_r_bed_01` | CLIP 5-6:de_r_closet_01_g1 @1 |
| `0x03926c` | molag mar, redoran stronghold | `active_de_p_bed_03` | CLIP 11-12:in_v_s_int_corner_01 @1 |
| `0x03926d` | molag mar, redoran stronghold | `active_de_p_bed_03` | CLIP 11-12:in_v_s_int_corner_01 @1 |
| `0x0391cb` | molag mar, st. veloth's hostel | `active_de_p_bed_03` | CLIP 11-12:in_v_s_int_corner_01 @1 |
| `0x0391cc` | molag mar, st. veloth's hostel | `active_de_p_bed_03` | CLIP 11-12:in_v_s_int_corner_01 @1 |
| `0x039233` | molag mar, st. veloth's hostel | `furn_de_p_chair_01` | CLIP 14-15:furn_de_p_table_05 @1 |
| `0x03b9b1` | molag mar, temple | `active_de_p_bed_03` | CLIP 11-12:in_velothismall_room_01 @1 |
| `0x03b9b2` | molag mar, temple | `active_de_p_bed_03` | CLIP 11-12:in_velothismall_room_01 @1 |
| `0x03bb1a` | molag mar, the pilgrim's rest | `furn_de_p_stool_02` | CLIP 13-14:furn_de_bar_01 @1 |
| `0x03bb23` | molag mar, the pilgrim's rest | `active_de_p_bed_10` | CLIP 10-11:furn_de_p_table_02 @1 |
| `0x03bb27` | molag mar, the pilgrim's rest | `active_de_p_bed_10` | CLIP 13-14:furn_de_p_table_02 @1 |
| `0x05651f` | moonmoth legion fort, interior | `furn_com_rm_bench_02` | CLIP 10-11:in_impbig_wall_01 @1 |
| `0x056536` | moonmoth legion fort, interior | `furn_com_rm_bench_02` | CLIP 5-6:in_impsmall_r_3way_01 @1 |
| `0x056537` | moonmoth legion fort, interior | `furn_com_rm_bench_02` | CLIP 2-7:in_impsmall_r_3way_01 @1 |
| `0x0320e1` | mzanchend | `furn_dwrv_chair00` | CLIP 13-14:furn_dwrv_table10 @1 |
| `0x03210a` | mzanchend | `furn_dwrv_stool10` | CLIP 10-11:ex_dwrv_header00 @1 |
| `0x036273` | mzuleft | `furn_dwrv_stool10` | CLIP 10-11:in_dwrv_corr2_03 @1 |
| `0x04d660` | nallit | `active_de_p_bed_28` | CLIP 11-12:ex_common_plat_lrg @1 |
| `0x0500f9` | nammu | `active_de_p_bed_28` | CLIP 11-12:ex_common_plat_lrg @1 |
| `0x0569d4` | nchardumz | `furn_dwrv_stool00` | CLIP 8-9:furn_dwrv_bookshelf00 @1 |
| `0x0569e9` | nchardumz lower level | `furn_dwrv_stool10` | CLIP 2-7:in_dwrv_corr4_04 @1 |
| `0x032acb` | nchuleft | `furn_dwrv_stool10` | CLIP 10-11:furn_dwrv_bookshelf00 @1 |
| `0x0569f1` | nchuleft | `furn_dwrv_bench00` | CLIP 13-14:in_dwrv_corr2_03 @2 |
| `0x0569f5` | nchuleft | `furn_dwrv_chair00` | CLIP 13-14:furn_dwrv_table00 @1 |
| `0x02f2c9` | nchuleftingth, lower levels | `furn_dwrv_stool10` | CLIP 13-14:furn_dwrv_table10 @2 |
| `0x02f1f5` | nchuleftingth, upper levels | `furn_dwrv_stool10` | CLIP 11-12:furn_dwrv_bucket00 @1 |
| `0x02f1f8` | nchuleftingth, upper levels | `furn_dwrv_bench00` | CLIP 14-15:furn_dwrv_bed00 @1 |
| `0x02f213` | nchuleftingth, upper levels | `furn_dwrv_stool00` | CLIP 10-11:furn_dwrv_table00 @2 |
| `0x02f215` | nchuleftingth, upper levels | `furn_dwrv_stool00` | CLIP 8-9:furn_dwrv_table00 @4 |
| `0x02f233` | nchuleftingth, upper levels | `furn_dwrv_stool10` | CLIP 10-11:in_dwrv_corr2_03 @2 |
| `0x02f243` | nchuleftingth, upper levels | `active_de_p_bed_28` | CLIP 11-12:in_dwrv_corr2_03 @1 |
| `0x02f244` | nchuleftingth, upper levels | `active_de_p_bed_28` | CLIP 11-12:in_dwrv_corr2_03 @1 |
| `0x064232` | nelas ancestral tomb | `furn_de_p_stool_02` | CLIP 10-11:crate_02_iron_weapons @1 |
| `0x02d11e` | nilera's farmhouse | `furn_de_ex_stool_02` | CLIP 10-11:furn_de_ex_table_02 @1 |
| `0x054b60` | nilera's farmhouse | `active_de_p_bed_28` | CLIP 11-12:in_hlaalu_room_corner @1 |
| `0x063c9d` | nissintu | `active_de_bedroll` | CLIP 10-11:barrel_bandit_01 @2 |
| `0x063cb0` | nissintu | `active_de_bedroll` | CLIP 13-14:de_p_chest_drinarvaryo1 @2 |
| `0x016e2c` | nund | `furn_de_p_chair_01` | CLIP 10-11:furn_de_p_table_01 @1 |
| `0x016e3c` | nund | `active_de_p_bed_28` | CLIP 11-12:furn_de_cushion_square_03 @1 |
| `0x01c4d4` | odaishah | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_07 @1 |
| `0x04d615` | odaishah | `active_de_p_bed_28` | CLIP 11-12:ex_common_plat_lrg @1 |
| `0x04d616` | odaishah | `active_de_p_bed_28` | CLIP 11-12:in_mudcave_26 @1 |
| `0x01767d` | odibaal | `active_de_p_bed_28` | CLIP 11-12:ex_common_plat_lrg @1 |
| `0x0176b9` | odibaal | `active_de_p_bed_28` | CLIP 10-11:furn_de_shack_basket_02 @1 |
| `0x0504a3` | odibaal | `furn_de_p_bench_03` | CLIP 11-12:com_chest_01_misc05 @1 |
| `0x0504a5` | odibaal | `furn_de_p_stool_01` | CLIP 2-7:in_pycave_27 @1 |
| `0x0504a6` | odibaal | `active_de_p_bed_28` | CLIP 11-12:ex_common_plat_lrg @1 |
| `0x0504b4` | odibaal | `furn_de_p_bench_03` | CLIP 5-6:furn_de_pathspear_04 @1 |
| `0x0504e2` | odibaal | `active_de_bedroll` | CLIP 10-11:barrel_01_pos @1 |
| `0x01ac97` | odirnamat | `active_de_p_bed_28` | CLIP 11-12:in_mudcave_26 @1 |
| `0x01ac98` | odirnamat | `active_de_p_bed_28` | CLIP 11-12:in_mudcave_19 @1 |
| `0x01ac99` | odirnamat | `active_de_p_bed_28` | CLIP 11-12:in_mudcave_26 @1 |
| `0x012049` | odirniran | `active_de_p_bed_28` | CLIP 11-12:in_velothismall_room_11 @1 |
| `0x01204a` | odirniran | `active_de_p_bed_28` | CLIP 11-12:in_velothismall_room_11 @1 |
| `0x01204b` | odirniran | `active_de_p_bed_28` | CLIP 11-12:in_velothismall_room_11 @1 |
| `0x0120e4` | odirniran | `furn_de_p_stool_02` | CLIP 4-5:furn_de_p_table_04 @4 |
| `0x0120ec` | odirniran | `furn_de_p_bench_03` | CLIP 13-14:in_velothismall_room_11 @1 |
| `0x013e57` | odirniran | `active_de_p_bed_28` | CLIP 11-12:in_velothismall_room_11 @1 |
| `0x068042` | odirniran | `furn_de_ex_stool_02` | CLIP 14-15:furn_de_ex_stool_02 @1 |
| `0x06804a` | odirniran | `furn_de_ex_stool_02` | CLIP 11-12:furn_de_ex_stool_02 @1 |
| `0x01b88a` | odirniran, tower | `active_de_p_bed_28` | CLIP 11-12:in_velothismall_room_11 @1 |
| `0x01b88b` | odirniran, tower | `active_de_p_bed_28` | CLIP 11-12:in_velothismall_room_11 @1 |
| `0x01b88c` | odirniran, tower | `furn_de_p_bench_03` | CLIP 10-11:in_velothismall_room_11 @2 |
| `0x074ed0` | odirniran, tower | `active_de_p_bed_28` | CLIP 11-12:in_velothismall_room_11 @1 |
| `0x03f002` | odrosal, dwemer training academy | `furn_dwrv_stool10` | CLIP 14-15:dwrv_chest_missile @1 |
| `0x043393` | omani manor | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @1 |
| `0x054b9a` | omani manor | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_07 @1 |
| `0x073228` | palansour | `active_de_bedroll` | CLIP 14-15:in_pycave_21 @2 |
| `0x073243` | palansour | `active_de_bedroll` | CLIP 2-3:in_py_rock_18 @1 |
| `0x00b781` | panat | `furn_com_pm_stool_02` | CLIP 10-11:ex_common_plat_end @1 |
| `0x04997e` | panat | `active_de_bed_30` | CLIP 11-12:in_mudcave_26 @1 |
| `0x049981` | panat | `active_de_bed_30` | CLIP 11-12:in_mudcave_26 @1 |
| `0x049984` | panat | `active_de_bed_30` | CLIP 11-12:in_mudcave_26 @1 |
| `0x049987` | panat | `active_de_bed_30` | CLIP 11-12:furn_log_01 @1 |
| `0x04998a` | panat | `active_de_bed_30` | CLIP 11-12:in_mudcave_26 @1 |
| `0x0057f7` | pelagiad, adanja's house | `active_com_bed_03` | CLIP 1-2:furn_de_screen_guar_01 @1 |
| `0x0057f8` | pelagiad, adanja's house | `furn_com_pm_stool_02` | CLIP 13-14:active_com_bed_03 @1 |
| `0x0057fd` | pelagiad, adanja's house | `furn_com_pm_chair_02` | CLIP 11-12:furn_com_pm_chair_02 @2 |
| `0x0057fe` | pelagiad, adanja's house | `furn_com_pm_chair_02` | CLIP 14-15:furn_com_pm_chair_02 @1 |
| `0x001cb6` | pelagiad, dralas gilu's house | `furn_com_pm_chair_02` | CLIP 13-14:in_nord_house_04 @1 |
| `0x001c71` | pelagiad, erval's house | `furn_com_pm_stool_02` | CLIP 13-14:in_nord_house_01 @1 |
| `0x0057a4` | pelagiad, farusea salas' house | `furn_com_pm_stool_02` | CLIP 7-8:in_nord_fireplace_01 @1 |
| `0x04e5a3` | pelagiad, farusea salas' house | `furn_com_pm_stool_02` | CLIP 8-9:furn_com_rm_table_05 @4 |
| `0x002dd5` | pelagiad, fort pelagiad | `furn_com_pm_chair_02` | CLIP 10-11:furn_com_p_table_01 @2 |
| `0x003781` | pelagiad, guard tower | `furn_com_rm_chair_03` | CLIP 13-14:furn_com_rm_table_03 @1 |
| `0x003782` | pelagiad, guard tower | `furn_com_rm_chair_03` | CLIP 10-11:furn_com_rm_table_03 @1 |
| `0x002b8b` | pelagiad, halfway tavern | `furn_com_rm_barstool` | CLIP 5-6:furn_com_rm_bar_03 @2 |
| `0x002b8d` | pelagiad, halfway tavern | `furn_com_rm_barstool` | CLIP 11-12:furn_com_rm_barstool @1 |
| `0x002b91` | pelagiad, halfway tavern | `furn_com_rm_stool_01` | CLIP 8-9:furn_com_rm_table_04 @3 |
| `0x0057c3` | pelagiad, halfway tavern | `active_com_bed_02` | CLIP 10-11:furn_com_rm_table_05 @1 |
| `0x03fe49` | pelagiad, halfway tavern | `furn_com_rm_barstool` | CLIP 5-6:furn_com_rm_bar_02 @3 |
| `0x059d92` | pelagiad, halfway tavern | `active_com_bed_04` | CLIP 10-11:furn_com_rm_table_05 @1 |
| `0x0019e2` | pelagiad, junal-lei's house | `furn_com_pm_chair_02` | CLIP 10-11:furn_com_cauldron_02 @2 |
| `0x0019ed` | pelagiad, junal-lei's house | `furn_com_pm_chair_02` | CLIP 13-14:in_nord_fireplace_01 @1 |
| `0x006181` | pelagiad, junal-lei's house | `active_com_bed_05` | CLIP 11-12:com_sack_01_ingred @2 |
| `0x059ee2` | pelagiad, murberius harmevus' house | `furn_com_p_bench_01` | CLIP 13-14:furn_com_p_table_01 @1 |
| `0x00598a` | pelagiad, south wall | `furn_com_pm_stool_02` | CLIP 2-7:in_impsmall_endcap_01 @1 |
| `0x00598c` | pelagiad, south wall | `furn_com_pm_stool_02` | CLIP 2-4:in_impsmall_endcap_01 @1 |
| `0x00598d` | pelagiad, south wall | `furn_com_pm_stool_02` | CLIP 2-7:in_impsmall_endcap_01 @1 |
| `0x00598e` | pelagiad, south wall | `furn_com_pm_stool_02` | CLIP 4-5:in_impsmall_endcap_01 @1 |
| `0x005990` | pelagiad, south wall | `active_com_bed_04` | CLIP 7-8:light_com_lamp_01 @1 |
| `0x005992` | pelagiad, south wall | `active_com_bed_04` | CLIP 11-12:com_sack_02_chpfood3 @1 |
| `0x00b9b7` | pelagiad, uulernil : armorer | `active_com_bed_04` | CLIP 10-11:furn_com_rm_bar_05 @1 |
| `0x02d06e` | piernette's farmhouse | `furn_de_ex_stool_02` | CLIP 7-8:furn_de_ex_table_02 @5 |
| `0x062167` | pinsun | `active_de_bedroll` | CLIP 14-15:furn_de_ex_bench_01 @1 |
| `0x062168` | pinsun | `active_de_bedroll` | CLIP 1-2:in_lava_rock_11 @1 |
| `0x062183` | pinsun | `furn_de_ex_bench_01` | CLIP 11-12:ex_common_plat_lrg @3 |
| `0x062197` | pinsun | `active_de_bedroll` | CLIP 11-12:com_chest_01_k01 @2 |
| `0x06459a` | prelude shipwreck, cabin | `furn_com_pm_chair_02` | CLIP 11-12:in_de_shipcabin @2 |
| `0x049d8f` | pulk | `active_de_bed_30` | CLIP 11-12:in_moldcave_19 @1 |
| `0x049d9c` | pulk | `active_de_bed_30` | CLIP 10-11:in_moldcave_19 @1 |
| `0x04a192` | punabi | `active_de_p_bed_28` | CLIP 11-12:ex_common_plat_lrg @1 |
| `0x0646ea` | punammu | `active_de_bedroll` | CLIP 2-3:light_tikitorch00 @1 |
| `0x0468f3` | rayna drolan's shack | `active_de_bed_30` | CLIP 11-12:in_de_shack_03 @1 |
| `0x042735` | rethan manor | `active_de_r_bed_20` | CLIP 4-5:de_r_closet_01_empty @1 |
| `0x059fef` | rethan manor, drelas' house | `furn_de_p_chair_02` | CLIP 13-14:furn_de_p_table_01 @1 |
| `0x05a014` | rethan manor, gols' house | `active_de_p_bed_12` | CLIP 10-11:furn_de_p_chair_02 @1 |
| `0x05a04b` | rethan manor, gols' house | `furn_de_p_stool_02` | CLIP 14-15:in_hlaalu_hall_end @5 |
| `0x05a04c` | rethan manor, gols' house | `furn_de_p_stool_02` | CLIP 2-3:in_hlaalu_hall_end @1 |
| `0x0428aa` | rethan manor, tures' house | `furn_de_p_chair_02` | CLIP 10-11:furn_de_p_table_01 @1 |
| `0x0428ad` | rethan manor, tures' house | `furn_de_p_chair_02` | CLIP 10-11:furn_de_p_table_01 @1 |
| `0x01f47c` | rotheran, arena | `active_de_bedroll` | CLIP 14-15:active_de_bedroll @2 |
| `0x01f487` | rotheran, arena | `furn_de_r_bench_02` | CLIP 5-6:in_strong_corr3_00 @1 |
| `0x01f489` | rotheran, arena | `furn_de_r_bench_02` | CLIP 13-14:in_strong_corr3_00 @2 |
| `0x01f48a` | rotheran, arena | `furn_de_r_bench_02` | CLIP 2-3:in_strong_corr3_00 @1 |
| `0x01f48c` | rotheran, arena | `furn_de_r_bench_02` | CLIP 13-14:in_strong_corr3_00 @1 |
| `0x01f3e6` | rotheran, communal hut | `active_de_bedroll` | CLIP 11-12:com_chest_02_lev_gold @1 |
| `0x01f3ea` | rotheran, communal hut | `furn_de_p_stool_02` | CLIP 10-11:furn_de_p_table_04 @1 |
| `0x01f3eb` | rotheran, communal hut | `furn_de_p_stool_02` | CLIP 13-14:light_tikilamp @2 |
| `0x01f3f5` | rotheran, communal hut | `furn_de_p_stool_02` | CLIP 13-14:in_stronghold_dome00 @1 |
| `0x01f416` | rotheran, communal hut | `active_de_bedroll` | CLIP 11-12:in_stronghold_dome00 @2 |
| `0x01f417` | rotheran, communal hut | `active_de_bedroll` | CLIP 14-15:active_de_bedroll @2 |
| `0x01f41a` | rotheran, communal hut | `furn_de_p_stool_02` | CLIP 10-11:furn_de_p_table_04 @1 |
| `0x01f41b` | rotheran, communal hut | `furn_de_p_stool_02` | CLIP 10-11:furn_de_p_table_04 @1 |
| `0x01f424` | rotheran, communal hut | `furn_de_p_stool_02` | CLIP 14-15:furn_de_p_stool_02 @1 |
| `0x01f425` | rotheran, communal hut | `furn_de_p_stool_02` | CLIP 10-11:furn_de_p_table_04 @1 |
| `0x01f426` | rotheran, communal hut | `furn_de_p_stool_02` | CLIP 10-11:furn_de_p_table_04 @1 |
| `0x01f427` | rotheran, communal hut | `furn_de_p_stool_02` | CLIP 14-15:furn_de_p_stool_02 @1 |
| `0x012f5b` | sadrith mora, anis seloth: alchemist | `active_de_p_bed_28` | CLIP 11-12:in_t_housepod_2flr_stair @1 |
| `0x012f95` | sadrith mora, balen vendu: monk | `active_de_bed_30` | CLIP 11-12:com_sack_02_ingred @1 |
| `0x042136` | sadrith mora, dirty muriel's cornerclub | `furn_com_rm_barstool` | CLIP 13-14:furn_com_rm_bar_01 @1 |
| `0x042137` | sadrith mora, dirty muriel's cornerclub | `furn_com_rm_barstool` | CLIP 8-9:furn_com_rm_bar_03 @4 |
| `0x042138` | sadrith mora, dirty muriel's cornerclub | `furn_com_rm_barstool` | CLIP 13-14:furn_com_rm_bar_01 @1 |
| `0x050d36` | sadrith mora, dirty muriel's cornerclub | `furn_com_pm_stool_02` | CLIP 10-11:in_c_plain_room_cwin_02 @2 |
| `0x00ba7b` | sadrith mora, gateway inn | `furn_de_p_stool_01` | CLIP 14-15:furn_de_p_stool_01 @1 |
| `0x00ba7c` | sadrith mora, gateway inn | `furn_de_p_stool_01` | CLIP 5-6:furn_de_bar_03 @2 |
| `0x050993` | sadrith mora, gateway inn | `active_de_p_bed_28` | CLIP 11-12:in_t_manor02_floor_01 @1 |
| `0x050d87` | sadrith mora, gateway inn: south wing | `active_de_p_bed_09` | CLIP 11-12:in_t_manor_01 @1 |
| `0x050ddb` | sadrith mora, gateway inn: west wing | `active_de_p_bed_09` | CLIP 11-12:in_t_manor_01 @1 |
| `0x012d98` | sadrith mora, hleras gidren's house | `active_de_bed_30` | CLIP 11-12:com_sack_01_saltrice_10 @1 |
| `0x012db7` | sadrith mora, hleras gidren's house | `furn_de_p_stool_02` | CLIP 5-6:furn_de_p_table_02 @4 |
| `0x012db8` | sadrith mora, hleras gidren's house | `furn_de_p_stool_02` | CLIP 5-6:furn_de_p_table_02 @5 |
| `0x013247` | sadrith mora, llaalam madalas: mage | `active_de_p_bed_28` | CLIP 11-12:in_t_housepod_2flr_stair @1 |
| `0x013258` | sadrith mora, llaalam madalas: mage | `furn_de_p_chair_01` | CLIP 14-15:furn_planter_01 @1 |
| `0x0131f6` | sadrith mora, madran ulvel's house | `furn_de_p_stool_02` | CLIP 8-9:furn_de_p_table_02 @5 |
| `0x013201` | sadrith mora, madran ulvel's house | `active_de_p_bed_28` | CLIP 11-12:in_t_housepod_2flr_stair @1 |
| `0x013117` | sadrith mora, meluria seleth's house | `active_de_bed_30` | CLIP 11-12:in_t_housepod_01 @1 |
| `0x01314d` | sadrith mora, meluria seleth's house | `furn_de_p_chair_01` | CLIP 13-14:furn_de_p_table_05 @1 |
| `0x012d1e` | sadrith mora, milara vedran's house | `active_de_p_bed_14` | CLIP 7-8:furn_de_screen_guar_01 @1 |
| `0x014e4f` | sadrith mora, morag tong guild | `active_de_p_bed_12` | CLIP 2-7:in_t_housepod_pole_03 @1 |
| `0x015025` | sadrith mora, nevrila areloth's house | `active_de_p_bed_28` | CLIP 11-12:in_t_housepod_2flr_stair @1 |
| `0x015030` | sadrith mora, nevrila areloth's house | `furn_de_p_stool_02` | CLIP 13-14:furn_de_p_table_02 @1 |
| `0x04d06d` | sadrith mora, pierlette rostorard: apothecary | `active_de_p_bed_28` | CLIP 11-12:in_t_housepod_2flr_stair @1 |
| `0x012d59` | sadrith mora, rolis garvon's house | `active_de_p_bed_28` | CLIP 11-12:in_t_housepod_2flr_stair @1 |
| `0x042e86` | sadrith mora, tel naga general quarters | `active_de_p_bed_03` | CLIP 11-12:in_t_s_room_center @1 |
| `0x042e8a` | sadrith mora, tel naga general quarters | `active_de_p_bed_03` | CLIP 11-12:de_r_chest_01_mcloth2 @1 |
| `0x042e8b` | sadrith mora, tel naga general quarters | `active_de_p_bed_03` | CLIP 11-12:de_r_chest_01_mcloth2 @1 |
| `0x042e8f` | sadrith mora, tel naga general quarters | `active_de_p_bed_03` | CLIP 11-12:in_t_s_room_side_01 @1 |
| `0x042e91` | sadrith mora, tel naga general quarters | `active_de_r_bed_18` | CLIP 2-3:in_t_housepod_pole_02 @1 |
| `0x042ded` | sadrith mora, tel naga upper tower | `active_de_r_bed_20` | CLIP 2-3:light_de_lamp_03_128 @1 |
| `0x04f567` | sadrith mora, tel naga upper tower | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_07 @1 |
| `0x068af3` | sadrith mora, telvanni council house, entry | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_08 @1 |
| `0x068af4` | sadrith mora, telvanni council house, entry | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_08 @1 |
| `0x012f27` | sadrith mora, thervul serethi: healer | `active_de_bed_30` | CLIP 11-12:in_t_housepod_2flr_stair @2 |
| `0x05a06d` | sadrith mora, trendrus dral's house | `active_de_bed_30` | CLIP 10-11:in_t_housepod_02 @1 |
| `0x0131df` | sadrith mora, urtisa romayn's house | `active_de_p_bed_28` | CLIP 11-12:in_t_housepod_2flr_stair @1 |
| `0x012ee5` | sadrith mora, urtiso faryon: sorcerer | `active_de_p_bed_28` | CLIP 11-12:in_t_housepod_2flr_stair @1 |
| `0x013187` | sadrith mora, volmyni dral's house | `active_de_p_bed_28` | CLIP 11-12:in_t_housepod_2flr_stair @1 |
| `0x0750e0` | sadrith mora, wolverine hall: fighter's guild | `active_com_bed_03` | CLIP 10-11:furn_com_rm_table_05 @1 |
| `0x0750e1` | sadrith mora, wolverine hall: fighter's guild | `active_com_bed_03` | CLIP 13-14:furn_com_rm_table_05 @1 |
| `0x0750e2` | sadrith mora, wolverine hall: fighter's guild | `active_com_bed_03` | CLIP 10-11:furn_com_rm_table_05 @1 |
| `0x0750eb` | sadrith mora, wolverine hall: fighter's guild | `furn_com_pm_chair_02` | CLIP 13-14:light_com_lamp_01 @1 |
| `0x050691` | sanabi | `furn_com_pm_stool_02` | CLIP 10-11:crate_01_de_fclothes @2 |
| `0x0506a4` | sanabi | `active_de_bedroll` | CLIP 10-11:crate_01_de_mclothes @2 |
| `0x0506ac` | sanabi | `active_de_bedroll` | CLIP 13-14:de_p_table_01_pos1 @1 |
| `0x0506e1` | sanabi | `furn_com_pm_chair_02` | CLIP 11-12:in_lavacave_25 @9 |
| `0x0506e3` | sanabi | `furn_com_p_bench_01` | CLIP 14-15:furn_com_p_table_01 @5 |
| `0x012783` | sanni | `active_de_pr_bed_26` | CLIP 13-14:light_de_lamp_03_256 @1 |
| `0x0127be` | sanni | `furn_de_p_stool_02` | CLIP 5-6:in_velothismall_room_09 @1 |
| `0x0127c0` | sanni | `furn_de_p_stool_02` | CLIP 7-8:light_de_lamp_01 @1 |
| `0x014c37` | sanni | `active_de_p_bed_28` | CLIP 11-12:in_velothismall_room_11 @1 |
| `0x014c38` | sanni | `active_de_p_bed_28` | CLIP 11-12:in_velothismall_room_11 @1 |
| `0x00b7ff` | saturan | `furn_com_pm_stool_02` | CLIP 13-14:crate_bandit_01 @2 |
| `0x049a45` | saturan | `active_de_bed_30` | CLIP 11-12:ex_common_plat_lrg @1 |
| `0x049a49` | saturan | `furn_de_p_bench_03` | CLIP 2-3:furn_de_screen_guar_01 @1 |
| `0x062253` | saturan | `active_de_bedroll` | CLIP 4-5:furn_de_overhang_01 @1 |
| `0x050f60` | seyda neen, arrille's tradehouse | `furn_com_rm_barstool` | CLIP 11-12:furn_com_rm_barstool @1 |
| `0x050f61` | seyda neen, arrille's tradehouse | `furn_com_rm_barstool` | CLIP 11-12:furn_com_rm_barstool @1 |
| `0x050f62` | seyda neen, arrille's tradehouse | `furn_com_rm_barstool` | CLIP 11-12:furn_com_rm_barstool @1 |
| `0x01d2dd` | seyda neen, census and excise office | `furn_com_r_chair_01` | CLIP 13-14:furn_com_r_table_01 @1 |
| `0x04e748` | seyda neen, census and excise office | `furn_com_pm_stool_02` | CLIP 5-6:furn_com_r_bookshelf_01 @3 |
| `0x01d46c` | seyda neen, erene llenim's shack | `active_de_bed_30` | CLIP 1-2:barrel_01_empty @1 |
| `0x01d42d` | seyda neen, foryn gilnith's shack | `active_de_bed_30` | CLIP 1-2:barrel_01_empty @1 |
| `0x01d43b` | seyda neen, foryn gilnith's shack | `furn_de_ex_stool_02` | CLIP 13-14:furn_de_ex_table_02 @1 |
| `0x04e84f` | seyda neen, indrele rathryon's shack | `active_de_bed_30` | CLIP 1-2:crate_02_empty @1 |
| `0x04ea88` | seyda neen, terurise girvayne's house | `active_com_bed_03` | CLIP 11-12:furn_crate_lid_01 @2 |
| `0x0594ad` | sha-adnius | `furn_de_ex_bench_01` | CLIP 13-14:in_lava_rock_10 @1 |
| `0x0594b5` | sha-adnius | `active_de_bed_30` | CLIP 11-12:furn_log_04 @2 |
| `0x0594bc` | sha-adnius | `active_de_bed_30` | CLIP 14-15:in_lavacave_09 @2 |
| `0x04a0e0` | shal | `active_de_p_bed_28` | CLIP 11-12:ex_common_plat_lrg @1 |
| `0x0507d8` | shallit | `active_de_bedroll` | CLIP 10-11:com_chest_02_lev_gold @2 |
| `0x0507e8` | shallit | `active_de_bedroll` | CLIP 14-15:com_chest_11_clothing @1 |
| `0x0507ed` | shallit | `active_de_p_bed_28` | CLIP 2-3:in_lavacave_09 @1 |
| `0x06473f` | shallit | `active_de_bedroll` | CLIP 11-12:ex_common_plat_lrg @1 |
| `0x013fb5` | shara | `active_de_pr_bed_26` | CLIP 10-11:furn_de_p_table_05 @1 |
| `0x013fb8` | shara | `furn_de_p_chair_02` | CLIP 10-11:furn_de_p_table_04 @2 |
| `0x014a2f` | shishara | `furn_de_p_stool_02` | CLIP 7-8:furn_de_p_table_04 @5 |
| `0x014a47` | shishara | `furn_de_p_chair_02` | CLIP 13-14:furn_de_p_table_05 @1 |
| `0x0122eb` | shishi | `active_de_pr_bed_26` | CLIP 7-8:light_de_lamp_03_256 @1 |
| `0x049cb7` | shushan | `active_de_bed_30` | CLIP 11-12:in_mudcave_08 @1 |
| `0x049cc9` | shushan | `active_de_bed_30` | CLIP 11-12:in_mudcave_08 @1 |
| `0x049ccc` | shushan | `active_de_bed_30` | CLIP 11-12:in_mudcave_08 @1 |
| `0x048416` | sjorvar horse-mouth's house | `active_de_p_bed_28` | CLIP 11-12:in_de_shack_04 @1 |
| `0x04842e` | sjorvar horse-mouth's house | `furn_de_ex_stool_02` | CLIP 10-11:furn_de_ex_table_03 @1 |
| `0x02d166` | small farmhouse | `furn_de_ex_stool_02` | CLIP 4-5:furn_de_ex_table_03 @4 |
| `0x02d181` | small farmhouse | `active_de_bedroll` | CLIP 14-15:crate_01 @2 |
| `0x04c7f6` | strange shipwreck, cabin | `active_de_bedroll` | CLIP 10-11:in_de_shipcabin @1 |
| `0x062304` | sud | `active_de_bedroll` | CLIP 14-15:light_tikitorch00 @1 |
| `0x011e53` | sulipund | `active_de_pr_bed_26` | CLIP 10-11:furn_de_p_table_05 @1 |
| `0x011e68` | sulipund | `furn_com_rm_chair_03` | CLIP 10-11:furn_de_p_table_04 @1 |
| `0x011e72` | sulipund | `active_de_p_bed_10` | CLIP 10-11:in_velothismall_room_09 @1 |
| `0x011e89` | sulipund | `furn_de_p_stool_02` | CLIP 13-14:furn_de_p_table_05 @1 |
| `0x011e8a` | sulipund | `furn_de_p_stool_02` | CLIP 10-11:in_velothismall_room_09 @1 |
| `0x011e8e` | sulipund | `furn_de_p_stool_02` | CLIP 13-14:furn_de_p_table_05 @1 |
| `0x011e90` | sulipund | `furn_de_p_stool_02` | CLIP 10-11:in_velothismall_room_09 @1 |
| `0x013db4` | sulipund | `furn_de_p_chair_02` | CLIP 4-5:light_de_lamp_03_256 @9 |
| `0x04026e` | suran, desele's house of earthly delights | `furn_de_p_stool_02` | CLIP 13-14:in_hlaalu_room_side @1 |
| `0x04026f` | suran, desele's house of earthly delights | `furn_de_p_stool_02` | CLIP 13-14:in_hlaalu_room_entry @2 |
| `0x040272` | suran, desele's house of earthly delights | `furn_de_p_stool_02` | CLIP 10-11:active_de_bar_door @1 |
| `0x04027d` | suran, desele's house of earthly delights | `furn_de_p_chair_02` | CLIP 8-9:furn_de_p_table_02 @2 |
| `0x075759` | suran, garothmuk gro-muzgub: smith | `furn_de_p_stool_02` | CLIP 4-5:in_hlaalu_room_corner @1 |
| `0x055cc2` | suran, goldyn belaram: pawnbroker | `active_de_bed_30` | CLIP 11-12:in_hlaalu_hall_corner_01 @1 |
| `0x055cec` | suran, guard tower | `active_de_p_bed_03` | CLIP 11-12:in_hlaalu_hall_corner_01 @1 |
| `0x055d62` | suran, ibarnadad assirnarari: apothecary | `active_de_p_bed_13` | CLIP 10-11:furn_de_p_table_02 @1 |
| `0x040613` | suran, suran slave market | `active_de_r_bed_20` | CLIP 10-11:furn_de_r_table_09 @1 |
| `0x03caa6` | suran, suran temple | `active_de_p_bed_14` | CLIP 11-12:furn_de_p_table_05 @1 |
| `0x04015a` | suran, suran tradehouse | `furn_de_p_stool_01` | CLIP 5-6:furn_de_bar_01 @2 |
| `0x04015b` | suran, suran tradehouse | `furn_de_p_stool_01` | CLIP 14-15:furn_de_bar_06 @1 |
| `0x04015d` | suran, suran tradehouse | `furn_de_p_stool_01` | CLIP 13-14:furn_de_bar_01 @1 |
| `0x057139` | tel aruhn, ferele athram: trader | `active_de_r_bed_02` | CLIP 11-12:in_t_housepod_2flr_stair @1 |
| `0x057383` | tel branora, evos goran's house | `active_de_p_bed_12` | CLIP 2-3:in_t_housepod_01 @1 |
| `0x02e78c` | tel branora, fadase selvayn: trader | `active_de_p_bed_16` | CLIP 11-12:in_t_manor_floor_01 @2 |
| `0x02e89b` | tel branora, fedar davus's house | `active_de_r_bed_02` | CLIP 11-12:in_t_housepod_01 @1 |
| `0x02e90b` | tel branora, giron manas's shack | `active_de_p_bed_28` | CLIP 1-2:com_basket_01_pos @1 |
| `0x02e88b` | tel branora, manos vavyn's house | `active_de_bed_30` | CLIP 11-12:in_t_housepod_02 @1 |
| `0x02e69f` | tel branora, sethan's tradehouse | `furn_com_rm_bench_02` | CLIP 14-15:in_t_manor_02 @2 |
| `0x02e6ab` | tel branora, sethan's tradehouse | `active_de_p_bed_28` | CLIP 11-12:in_t_s_plain_turret_02 @1 |
| `0x02e717` | tel branora, sethan's tradehouse | `active_de_r_bed_20` | CLIP 11-12:in_t_manor_01 @1 |
| `0x04ba57` | tel branora, sethan's tradehouse | `furn_de_p_stool_01` | CLIP 11-12:furn_de_p_stool_01 @1 |
| `0x04ba58` | tel branora, sethan's tradehouse | `furn_de_p_stool_01` | CLIP 10-11:furn_de_bar_01 @1 |
| `0x04ba59` | tel branora, sethan's tradehouse | `furn_de_p_stool_01` | CLIP 14-15:furn_de_p_stool_01 @1 |
| `0x04ba5b` | tel branora, sethan's tradehouse | `furn_de_p_stool_01` | CLIP 11-12:furn_de_bar_05 @5 |
| `0x057553` | tel branora, tower guardpost | `active_de_p_bed_09` | CLIP 7-8:in_t_housepod_pole_01 @1 |
| `0x0583ac` | tel mora, elegnan: clothier | `active_de_p_bed_04` | CLIP 2-3:in_t_housepod_01 @1 |
| `0x058411` | tel mora, jolda: apothecary | `active_de_p_bed_28` | CLIP 11-12:in_t_housepod_2flr_stair @1 |
| `0x058473` | tel mora, kirsty's house | `active_de_p_bed_04` | CLIP 14-15:in_t_housepod_02 @2 |
| `0x0584c4` | tel mora, liette's house | `active_de_p_bed_28` | CLIP 11-12:in_t_housepod_02 @1 |
| `0x05850e` | tel mora, lower tower | `active_de_p_bed_28` | CLIP 11-12:in_t_s_turret_03 @1 |
| `0x058553` | tel mora, lower tower | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_07 @1 |
| `0x058591` | tel mora, nona's house | `active_de_bed_30` | CLIP 14-15:in_t_housepod_01 @1 |
| `0x058688` | tel mora, the covenant | `furn_de_p_stool_01` | CLIP 14-15:in_t_manor02_cap_right @1 |
| `0x05868c` | tel mora, the covenant | `furn_de_p_stool_01` | CLIP 8-9:furn_de_bar_01 @2 |
| `0x0586a7` | tel mora, the covenant | `furn_de_p_chair_02` | CLIP 10-11:in_t_railing_pole_rails @1 |
| `0x0586f5` | tel mora, tower services | `active_de_r_bed_20` | CLIP 13-14:light_de_lamp_01_177 @1 |
| `0x058732` | tel mora, upper tower | `active_de_p_bed_03` | CLIP 11-12:de_p_chest_02_tmguards @1 |
| `0x058733` | tel mora, upper tower | `active_de_p_bed_03` | CLIP 11-12:in_t_s_room_corner @1 |
| `0x058734` | tel mora, upper tower | `active_de_p_bed_03` | CLIP 11-12:in_t_s_room_corner @1 |
| `0x058735` | tel mora, upper tower | `active_de_p_bed_03` | CLIP 11-12:in_t_s_room_corner @1 |
| `0x076134` | tel uvirith, arelas' house | `active_de_p_bed_28` | CLIP 11-12:in_t_housepod_02 @1 |
| `0x07618f` | tel uvirith, menas' house | `active_de_p_bed_28` | CLIP 11-12:in_t_housepod_2flr_stair @1 |
| `0x04378f` | tel uvirith, seleth's house | `active_de_p_bed_14` | CLIP 11-12:furn_de_ex_stool_02 @1 |
| `0x052ccb` | tel uvirith, tower lower | `active_de_r_bed_01` | CLIP 14-15:in_t_s_room_corner @2 |
| `0x044b4a` | tel vos, aryon's chambers | `active_de_r_bed_20` | CLIP 10-11:in_t_manor_02 @1 |
| `0x04c55e` | tel vos, barracks and armory | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_08 @1 |
| `0x056ca5` | tel vos, barracks and armory | `active_de_p_bed_03` | CLIP 11-12:in_impbig_4way_01 @1 |
| `0x056ca6` | tel vos, barracks and armory | `active_de_p_bed_03` | CLIP 11-12:in_impbig_4way_01 @1 |
| `0x04c3db` | tel vos, central tower | `furn_de_r_bench_01` | CLIP 13-14:in_impbig_wall_01 @2 |
| `0x04c3df` | tel vos, central tower | `furn_de_r_bench_01` | CLIP 13-14:in_impbig_wall_01 @2 |
| `0x04c666` | tel vos, services tower | `active_de_p_bed_03` | CLIP 11-12:in_impsmall_endcap_01 @1 |
| `0x04c679` | tel vos, services tower | `active_de_p_bed_03` | CLIP 11-12:in_impsmall_endcap_01 @1 |
| `0x01b671` | telasero, lower level | `furn_de_p_bench_04` | CLIP 13-14:in_stronghold_hall00 @1 |
| `0x01b6b2` | telasero, lower level | `furn_de_p_chair_01` | CLIP 11-12:furn_de_p_table_02 @3 |
| `0x01b6b4` | telasero, lower level | `furn_de_p_chair_01` | CLIP 10-11:furn_de_p_table_04 @1 |
| `0x01b6b8` | telasero, lower level | `furn_de_p_stool_02` | CLIP 10-11:in_stronghold_hall01 @1 |
| `0x01b6c9` | telasero, lower level | `furn_de_p_stool_01` | CLIP 7-8:in_strongruin_divider10 @5 |
| `0x01b6cf` | telasero, lower level | `furn_de_p_stool_01` | CLIP 10-11:in_stronghold_hall00 @1 |
| `0x01b6d0` | telasero, lower level | `furn_de_p_stool_02` | CLIP 10-11:in_stronghold_hall00 @1 |
| `0x01b74f` | telasero, lower level | `furn_de_p_bench_03` | CLIP 10-11:furn_de_p_table_04 @2 |
| `0x01b757` | telasero, lower level | `furn_de_p_bench_03` | CLIP 10-11:furn_de_p_table_04 @2 |
| `0x01b95e` | telasero, upper level | `furn_de_p_bench_03` | CLIP 10-11:in_stronghold_hall00 @1 |
| `0x01b964` | telasero, upper level | `furn_de_p_bench_04` | CLIP 13-14:in_stronghold_hall00 @1 |
| `0x01b965` | telasero, upper level | `furn_de_p_bench_04` | CLIP 13-14:in_stronghold_hall00 @2 |
| `0x01b967` | telasero, upper level | `furn_de_p_bench_04` | CLIP 5-6:in_stronghold_hall00 @1 |
| `0x05079e` | tin-ahhe | `active_de_bedroll` | CLIP 13-14:barrel_smuggler_01 @1 |
| `0x05a79e` | tower of tel fyr, hall of fyr | `active_de_r_bed_20` | CLIP 13-14:de_p_table_01_pos1 @1 |
| `0x05a847` | tower of tel fyr, hall of fyr | `furn_de_ex_stool_01` | CLIP 13-14:furn_de_p_table_01 @1 |
| `0x05a8ca` | tower of tel fyr, onyx hall | `furn_de_p_bench_03` | CLIP 4-5:in_t_s_pillar_large_01 @1 |
| `0x03950c` | tureynulal, kagrenac's library | `furn_dwrv_stool10` | CLIP 11-12:furn_dwrv_table00 @1 |
| `0x063baa` | tusenend, shrine | `active_de_bedroll` | CLIP 14-15:com_chest_02_k02 @2 |
| `0x02f6da` | ules manor, slave shack | `active_de_bedroll` | CLIP 14-15:furn_de_ex_stool_02 @1 |
| `0x02f6dc` | ules manor, slave shack | `active_de_bedroll` | CLIP 14-15:active_de_bedroll @1 |
| `0x0546f2` | ules manor, slavemaster's shack | `active_de_p_bed_28` | CLIP 11-12:in_de_shack_03 @1 |
| `0x048d3d` | ulummusa | `active_de_bed_30` | CLIP 11-12:in_pycave_05 @2 |
| `0x048d4a` | ulummusa | `active_de_bed_30` | CLIP 10-11:ex_de_shack_plank_04 @1 |
| `0x04da76` | unmarked shipwreck, upper level | `furn_de_ex_bench_01` | CLIP 11-12:in_de_shipwreck_top @1 |
| `0x01fbf1` | urshilaku camp, wise woman's yurt | `furn_de_ex_stool_02` | CLIP 2-3:in_ashl_tent_05 @1 |
| `0x01cf3e` | valenvaryon, durz's hut | `active_de_bedroll` | CLIP 14-15:com_chest_11_arms_orcis @2 |
| `0x01cf43` | valenvaryon, durz's hut | `furn_de_p_stool_02` | CLIP 10-11:furn_de_p_table_04 @1 |
| `0x01cf44` | valenvaryon, durz's hut | `furn_de_p_stool_02` | CLIP 14-15:furn_de_p_stool_02 @1 |
| `0x01cf4d` | valenvaryon, durz's hut | `furn_de_p_stool_02` | CLIP 14-15:in_stronghold_dome00 @2 |
| `0x01cf4e` | valenvaryon, durz's hut | `furn_de_p_stool_02` | CLIP 13-14:in_stronghold_dome00 @1 |
| `0x01cf75` | valenvaryon, gashna's hut | `furn_de_p_stool_02` | CLIP 11-12:furn_de_p_table_05 @2 |
| `0x01cf82` | valenvaryon, lambug's hut | `active_de_bedroll` | CLIP 10-11:furn_de_p_table_02 @1 |
| `0x01cf84` | valenvaryon, lambug's hut | `furn_de_p_stool_02` | CLIP 5-6:furn_de_p_table_05 @3 |
| `0x01cece` | valenvaryon, lurog's hut | `active_de_bedroll` | CLIP 14-15:com_chest_11_arms_orcis @1 |
| `0x01ced6` | valenvaryon, lurog's hut | `furn_de_p_stool_02` | CLIP 10-11:furn_de_p_table_04 @1 |
| `0x01ced7` | valenvaryon, lurog's hut | `furn_de_p_stool_02` | CLIP 14-15:furn_de_p_stool_02 @1 |
| `0x01ced8` | valenvaryon, lurog's hut | `furn_de_p_stool_02` | CLIP 11-12:furn_de_p_stool_02 @1 |
| `0x01ced9` | valenvaryon, lurog's hut | `furn_de_p_stool_02` | CLIP 11-12:furn_de_p_stool_02 @1 |
| `0x01ceed` | valenvaryon, lurog's hut | `furn_de_p_stool_02` | CLIP 13-14:in_stronghold_dome00 @2 |
| `0x01ceee` | valenvaryon, lurog's hut | `furn_de_p_stool_02` | CLIP 10-11:in_stronghold_dome00 @2 |
| `0x03cec0` | valenvaryon, propylon chamber | `furn_de_p_stool_02` | CLIP 14-15:furn_de_p_stool_02 @1 |
| `0x01cf2c` | valenvaryon, umug's hut | `furn_de_p_stool_02` | CLIP 8-9:furn_de_p_table_05 @3 |
| `0x01cf2d` | valenvaryon, umug's hut | `furn_de_p_stool_02` | CLIP 13-14:furn_de_p_table_05 @1 |
| `0x03d24b` | vas, tower | `active_de_pr_bed_26` | CLIP 13-14:light_de_lamp_03_256 @1 |
| `0x03d24e` | vas, tower | `furn_de_p_chair_02` | CLIP 13-14:furn_de_p_table_04 @1 |
| `0x03f0a3` | vemynal, outer fortress | `furn_dwrv_bench00` | CLIP 10-11:furn_dwrv_table00 @2 |
| `0x064542` | venim ancestral tomb | `furn_de_p_stool_02` | CLIP 4-5:furn_de_p_table_04 @5 |
| `0x03561c` | vivec, agrippina herennia: clothier | `furn_com_r_chair_01` | CLIP 13-14:furn_com_r_table_01 @1 |
| `0x035625` | vivec, agrippina herennia: clothier | `furn_com_rm_stool_01` | CLIP 7-8:light_com_lamp_02_128 @1 |
| `0x03559f` | vivec, andilu drothan: alchemist | `active_de_r_bed_02` | CLIP 11-12:in_velothismall_cap_01 @1 |
| `0x03b3df` | vivec, arena fighters quarters | `active_de_p_bed_13` | CLIP 11-12:de_p_chest_02_mclothes3 @1 |
| `0x03b3ff` | vivec, arena fighters quarters | `furn_de_p_bench_04` | CLIP 14-15:de_p_chest_02_mclothes3 @1 |
| `0x03b2d4` | vivec, arena hidden area | `active_de_r_bed_20` | CLIP 11-12:furn_planter_02 @1 |
| `0x051e8a` | vivec, arena holding cells | `furn_de_p_stool_02` | CLIP 10-11:in_velothismall_cap_01 @1 |
| `0x051e8b` | vivec, arena holding cells | `furn_de_p_stool_02` | CLIP 10-11:in_velothismall_cap_01 @2 |
| `0x051e8c` | vivec, arena holding cells | `furn_de_p_stool_02` | CLIP 10-11:in_velothismall_cap_01 @2 |
| `0x051e8d` | vivec, arena holding cells | `furn_de_p_stool_02` | CLIP 14-15:in_velothismall_cap_01 @5 |
| `0x035336` | vivec, black shalk cornerclub | `furn_com_rm_barstool` | CLIP 5-6:furn_com_rm_bar_01 @2 |
| `0x035345` | vivec, black shalk cornerclub | `furn_com_rm_barstool` | CLIP 13-14:furn_com_rm_bar_01 @1 |
| `0x03535c` | vivec, black shalk cornerclub | `furn_com_rm_chair_03` | CLIP 11-12:furn_com_rm_chair_03 @2 |
| `0x0311dc` | vivec, curio manor | `active_de_r_bed_17` | CLIP 2-4:light_de_lamp_02 @1 |
| `0x02ddf4` | vivec, dralor manor | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_08 @2 |
| `0x02de0e` | vivec, dralor manor | `active_de_r_bed_01` | CLIP 10-11:de_r_closet_01_fcloth04 @1 |
| `0x02de1f` | vivec, dralor manor | `furn_de_r_bench_01` | CLIP 5-6:in_v_s_int_corner_01 @1 |
| `0x031527` | vivec, elven nations cornerclub | `furn_com_rm_barstool` | CLIP 8-9:furn_com_rm_bar_01 @9 |
| `0x031529` | vivec, elven nations cornerclub | `furn_com_rm_barstool` | CLIP 10-11:in_v_s_int_wall_01 @1 |
| `0x031533` | vivec, elven nations cornerclub | `active_com_bed_04` | CLIP 2-7:light_de_lamp_01 @1 |
| `0x03155d` | vivec, elven nations cornerclub | `furn_com_rm_chair_03` | CLIP 8-9:in_v_s_int_wall_01 @1 |
| `0x0635ee` | vivec, foreign quarter underworks | `furn_de_ex_stool_02` | CLIP 13-14:in_sewer_bcorr2_03 @1 |
| `0x034932` | vivec, guild of fighters | `active_de_p_bed_03` | CLIP 11-12:in_v_s_int_corner_01 @1 |
| `0x03493f` | vivec, guild of fighters | `active_de_p_bed_03` | CLIP 11-12:in_v_s_int_corner_01 @1 |
| `0x034940` | vivec, guild of fighters | `active_de_p_bed_03` | CLIP 11-12:in_v_s_int_wall_02 @1 |
| `0x034941` | vivec, guild of fighters | `active_de_p_bed_03` | CLIP 11-12:in_v_s_int_wall_01 @1 |
| `0x034942` | vivec, guild of fighters | `active_de_p_bed_03` | CLIP 11-12:in_v_s_int_corner_01 @1 |
| `0x034950` | vivec, guild of fighters | `furn_com_rm_bench_02` | CLIP 2-3:in_v_s_int_corner_01 @1 |
| `0x034951` | vivec, guild of fighters | `furn_com_rm_bench_02` | CLIP 2-3:in_v_s_int_corner_01 @1 |
| `0x03484a` | vivec, guild of mages | `active_de_r_bed_17` | CLIP 13-14:de_r_closet_01_fcloth02 @1 |
| `0x03488e` | vivec, guild of mages | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @1 |
| `0x03488f` | vivec, guild of mages | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @2 |
| `0x0348c9` | vivec, guild of mages | `active_de_r_bed_01` | CLIP 4-5:de_r_closet_01_mcloth02 @1 |
| `0x0348da` | vivec, guild of mages | `active_de_r_bed_01` | CLIP 2-3:light_de_lamp_07_blue_77 @1 |
| `0x0301a5` | vivec, high fane | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_07 @1 |
| `0x0301d0` | vivec, high fane | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @2 |
| `0x0301d1` | vivec, high fane | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_08 @2 |
| `0x0301f9` | vivec, high fane | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @1 |
| `0x0301fa` | vivec, high fane | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @1 |
| `0x0520fe` | vivec, hlaalu ancestral vaults | `active_de_bedroll` | CLIP 13-14:crate_01_ash_statues @2 |
| `0x0520ff` | vivec, hlaalu ancestral vaults | `active_de_bedroll` | CLIP 13-14:crate_01_random_pos @2 |
| `0x052100` | vivec, hlaalu ancestral vaults | `active_de_bedroll` | CLIP 14-15:com_sack_gold_rnd @2 |
| `0x052101` | vivec, hlaalu ancestral vaults | `active_de_bedroll` | CLIP 5-6:in_velothismall_column_01 @1 |
| `0x0316a2` | vivec, hlaalu general goods | `active_de_p_bed_14` | CLIP 2-3:in_v_s_int_corner_01 @1 |
| `0x0315f4` | vivec, hlaalu pawnbroker | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_08 @2 |
| `0x052193` | vivec, hlaalu prison cells | `furn_de_p_stool_02` | CLIP 4-5:in_velothismall_cap_01 @1 |
| `0x063a3d` | vivec, hlaalu waistworks | `furn_de_r_bench_01` | CLIP 10-11:light_de_lamp_05_128 @1 |
| `0x0356e1` | vivec, j'rasha: healer | `active_de_p_bed_28` | CLIP 11-12:in_velothilarge_cap_01 @1 |
| `0x0356e4` | vivec, j'rasha: healer | `furn_de_p_chair_01` | CLIP 10-11:furn_de_p_table_05 @2 |
| `0x035294` | vivec, justice offices | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_07 @2 |
| `0x034f83` | vivec, library of vivec | `furn_de_r_bench_01` | CLIP 5-6:light_de_lamp_01_128 @1 |
| `0x03f915` | vivec, mevel fererus: trader | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_08 @1 |
| `0x03f935` | vivec, mevel fererus: trader | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_08 @1 |
| `0x03f936` | vivec, mevel fererus: trader | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_08 @1 |
| `0x0313e1` | vivec, no name club | `furn_com_rm_barstool` | CLIP 13-14:furn_com_rm_bar_01 @2 |
| `0x0313e2` | vivec, no name club | `furn_com_rm_barstool` | CLIP 8-9:furn_com_rm_bar_04 @2 |
| `0x0313e3` | vivec, no name club | `furn_com_rm_barstool` | CLIP 13-14:furn_com_rm_bar_01 @1 |
| `0x0313e4` | vivec, no name club | `furn_com_rm_barstool` | CLIP 13-14:furn_com_rm_bar_01 @1 |
| `0x0313e5` | vivec, no name club | `furn_com_rm_barstool` | CLIP 13-14:furn_com_rm_bar_01 @1 |
| `0x0313e6` | vivec, no name club | `furn_com_rm_barstool` | CLIP 5-6:furn_com_rm_bar_01 @2 |
| `0x035099` | vivec, ordinator barracks | `active_de_r_bed_01` | CLIP 2-7:light_de_lamp_05 @1 |
| `0x0350a0` | vivec, ordinator barracks | `active_de_r_bed_01` | CLIP 11-12:de_r_chest_01_ord1 @1 |
| `0x0350bb` | vivec, ordinator barracks | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_08 @1 |
| `0x0616d5` | vivec, ralen tilvur: smith | `active_de_p_bed_14` | CLIP 13-14:furn_de_p_table_05 @1 |
| `0x0674e2` | vivec, redoran prison cells | `furn_com_pm_stool_02` | CLIP 10-11:in_velothismall_cap_01 @2 |
| `0x02dfcc` | vivec, redoran records | `furn_de_p_chair_02` | CLIP 10-11:de_p_desk_01_pos @1 |
| `0x02dfcd` | vivec, redoran records | `furn_de_p_chair_02` | CLIP 10-11:de_p_desk_01_pos @2 |
| `0x02dfd0` | vivec, redoran records | `furn_de_p_chair_01` | CLIP 10-11:furn_de_p_table_05 @1 |
| `0x02e341` | vivec, redoran scout & drillmaster | `active_de_p_bed_03` | CLIP 11-12:in_v_s_int_corner_01 @1 |
| `0x02e342` | vivec, redoran scout & drillmaster | `active_de_p_bed_03` | CLIP 11-12:in_v_s_int_corner_01 @1 |
| `0x02dffd` | vivec, redoran treasury | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @1 |
| `0x0450ad` | vivec, redoran vaults | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @1 |
| `0x02dee7` | vivec, saren manor | `active_de_r_bed_20` | CLIP 13-14:urn_03_food @1 |
| `0x02deee` | vivec, saren manor | `active_de_r_bed_02` | CLIP 11-12:in_v_s_trapdoor_01 @1 |
| `0x04191f` | vivec, simine fralinie: bookseller | `active_de_p_bed_28` | CLIP 11-12:in_velothilarge_connector_01 @1 |
| `0x026d8a` | vivec, st. delyn canal north-three | `furn_com_pm_stool_02` | CLIP 2-3:in_v_s_int_corner_01 @1 |
| `0x026e4f` | vivec, st. delyn canal south-one | `furn_de_p_stool_02` | CLIP 10-11:in_v_s_int_corner_01 @2 |
| `0x026e52` | vivec, st. delyn canal south-one | `active_de_p_bed_04` | CLIP 10-11:furn_de_p_table_05 @1 |
| `0x026e53` | vivec, st. delyn canal south-one | `furn_de_p_stool_02` | CLIP 13-14:in_v_s_int_corner_01 @2 |
| `0x026e80` | vivec, st. delyn canal south-one | `furn_de_p_bench_04` | CLIP 13-14:barrel_01_empty @1 |
| `0x02c223` | vivec, st. delyn glassworker's hall | `furn_de_r_bench_01` | CLIP 2-4:light_de_lamp_03_128 @1 |
| `0x02c106` | vivec, st. delyn potter's hall | `furn_de_r_bench_01` | CLIP 2-7:light_de_lamp_02_77 @1 |
| `0x02c1ba` | vivec, st. delyn potter's hall | `active_de_r_bed_20` | CLIP 10-11:furn_de_r_table_09 @1 |
| `0x0677e9` | vivec, st. delyn underworks | `active_de_bedroll` | CLIP 11-12:light_pitfire01 @1 |
| `0x026ca8` | vivec, st. delyn waist north-one | `furn_com_rm_barstool` | CLIP 13-14:in_v_s_int_corner_01 @2 |
| `0x026cf7` | vivec, st. delyn waist north-two | `furn_de_r_bench_02` | CLIP 7-8:light_de_lamp_05_128 @1 |
| `0x026db4` | vivec, st. delyn waist south-one | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_03 @2 |
| `0x026db5` | vivec, st. delyn waist south-one | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_03 @2 |
| `0x026dc8` | vivec, st. delyn waist south-one | `furn_de_r_bench_02` | CLIP 5-6:furn_de_r_wallscreen_01 @1 |
| `0x06790a` | vivec, st. delyn waistworks | `furn_de_r_bench_02` | CLIP 10-11:in_vs_pitc_b_01 @1 |
| `0x06790b` | vivec, st. delyn waistworks | `furn_de_r_bench_02` | CLIP 10-11:in_vs_pitc_b_01 @1 |
| `0x02707b` | vivec, st. olms canal north-three | `furn_de_p_stool_02` | CLIP 10-11:in_v_s_int_corner_01 @1 |
| `0x027026` | vivec, st. olms canal north-two | `active_de_p_bed_03` | CLIP 11-12:in_v_s_int_corner_01 @1 |
| `0x0270d8` | vivec, st. olms canal south-two | `active_de_p_bed_28` | CLIP 11-12:in_velothismall_room_01 @1 |
| `0x0270db` | vivec, st. olms canal south-two | `furn_de_p_stool_02` | CLIP 8-9:furn_de_p_table_02 @3 |
| `0x067a13` | vivec, st. olms farmers and laborers hall | `furn_com_rm_bench_02` | CLIP 13-14:furn_com_rm_bookshelf_02 @1 |
| `0x02c72f` | vivec, st. olms haunted manor | `active_de_r_bed_06` | CLIP 14-15:furn_planter_02 @1 |
| `0x02c8e6` | vivec, st. olms tailors and dyers hall | `furn_de_p_stool_01` | CLIP 4-5:in_v_s_int_corner_01 @1 |
| `0x02c78b` | vivec, st. olms temple | `active_de_p_bed_03` | CLIP 11-12:in_v_s_int_corner_01 @1 |
| `0x02c7b4` | vivec, st. olms upper north-one | `furn_de_p_stool_01` | CLIP 5-6:de_p_desk_01_pos @1 |
| `0x02c886` | vivec, st. olms upper south-one | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_03 @1 |
| `0x026ee9` | vivec, st. olms waist north-one | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_08 @2 |
| `0x026f35` | vivec, st. olms waist north-two | `furn_de_r_bench_02` | CLIP 10-11:com_basket_01_pos @1 |
| `0x045113` | vivec, st. olms waist south-one | `furn_de_p_stool_02` | CLIP 8-9:active_de_pr_bed_23 @1 |
| `0x0349ea` | vivec, st. olms yngling manor | `active_de_r_bed_19` | CLIP 2-3:light_de_lamp_01_77 @1 |
| `0x031e73` | vivec, telvanni apothecary | `active_de_p_bed_28` | CLIP 11-12:in_velothismall_cap_01 @1 |
| `0x03f694` | vivec, telvanni canalworks | `active_de_p_bed_03` | CLIP 11-12:in_velothilarge_3way_01 @1 |
| `0x03f697` | vivec, telvanni canalworks | `active_de_p_bed_03` | CLIP 11-12:in_velothilarge_3way_01 @1 |
| `0x03f69c` | vivec, telvanni canalworks | `active_de_p_bed_03` | CLIP 11-12:in_velothilarge_corner_01 @1 |
| `0x03f69f` | vivec, telvanni canalworks | `active_de_p_bed_03` | CLIP 11-12:in_velothilarge_corner_01 @1 |
| `0x03f6a0` | vivec, telvanni canalworks | `active_de_p_bed_03` | CLIP 11-12:in_velothilarge_3way_01 @1 |
| `0x03f6a3` | vivec, telvanni canalworks | `active_de_p_bed_03` | CLIP 11-12:in_velothilarge_3way_01 @1 |
| `0x031e23` | vivec, telvanni enchanter | `furn_com_rm_chair_03` | CLIP 10-11:furn_com_rm_table_04 @1 |
| `0x031e5e` | vivec, telvanni sorcerer | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_07 @2 |
| `0x0318d2` | vivec, telvanni tower | `active_de_r_bed_18` | CLIP 13-14:mavon_drenim_closet @1 |
| `0x031d4e` | vivec, temporary telvanni housing | `active_de_p_bed_03` | CLIP 11-12:in_v_s_int_wall_01 @1 |
| `0x031d4f` | vivec, temporary telvanni housing | `active_de_p_bed_09` | CLIP 10-11:furn_de_p_table_05 @1 |
| `0x031d51` | vivec, temporary telvanni housing | `active_de_p_bed_03` | CLIP 11-12:in_v_s_int_wall_01 @1 |
| `0x031d52` | vivec, temporary telvanni housing | `active_de_p_bed_09` | CLIP 13-14:furn_de_p_table_05 @1 |
| `0x031d69` | vivec, temporary telvanni housing | `furn_de_p_bench_04` | CLIP 13-14:active_de_p_bed_09 @2 |
| `0x02c335` | vivec, the abbey of st. delyn the wise | `active_de_p_bed_03` | CLIP 11-12:in_velothismall_room_01 @1 |
| `0x02c336` | vivec, the abbey of st. delyn the wise | `active_de_p_bed_04` | CLIP 13-14:furn_de_p_table_05 @1 |
| `0x02c33d` | vivec, the abbey of st. delyn the wise | `furn_de_p_bench_04` | CLIP 10-11:com_basket_01_pos @1 |
| `0x02e05c` | vivec, the flowers of gold | `furn_com_rm_barstool` | CLIP 13-14:furn_com_rm_bar_02 @1 |
| `0x02e05d` | vivec, the flowers of gold | `furn_com_rm_barstool` | CLIP 8-9:furn_com_rm_bar_06 @2 |
| `0x02e05e` | vivec, the flowers of gold | `furn_com_rm_barstool` | CLIP 5-6:furn_com_rm_bar_01 @2 |
| `0x02e060` | vivec, the flowers of gold | `furn_com_rm_barstool` | CLIP 10-11:furn_com_rm_bar_04 @1 |
| `0x031c31` | vivec, the lizard's head | `furn_com_rm_barstool` | CLIP 10-11:furn_com_rm_bar_01 @1 |
| `0x031cdd` | vivec, the lizard's head | `furn_com_rm_bench_02` | CLIP 11-12:furn_com_rm_table_04 @4 |
| `0x031cdf` | vivec, the lizard's head | `furn_com_rm_bench_02` | CLIP 11-12:furn_com_rm_table_04 @4 |
| `0x06c7bc` | vivec, the lizard's head | `furn_com_rm_barstool` | CLIP 13-14:furn_com_rm_bar_01 @1 |
| `0x030d26` | vos, fanisea irano's farmhouse | `active_de_r_bed_18` | CLIP 10-11:furn_de_screen_guar_01 @1 |
| `0x030cd5` | vos, mandyn ralas's farmhouse | `active_de_bed_30` | CLIP 11-12:in_v_s_int_corner_01 @1 |
| `0x030bad` | vos, menus felas's farmhouse | `active_de_bedroll` | CLIP 13-14:crate_02_de_mclothes @1 |
| `0x030baf` | vos, menus felas's farmhouse | `furn_de_p_chair_02` | CLIP 14-15:furn_de_p_chair_02 @2 |
| `0x030c3b` | vos, runethyne andas's farmhouse | `furn_de_r_chair_03` | CLIP 10-11:furn_de_r_table_07 @1 |
| `0x030b55` | vos, thilse aralas's farmhouse | `active_de_r_bed_19` | CLIP 10-11:in_velothismall_wall_01 @1 |
| `0x030d93` | vos, ulvil llothas's farmhouse | `furn_de_p_stool_02` | CLIP 8-9:furn_de_p_table_02 @4 |
| `0x030d99` | vos, ulvil llothas's farmhouse | `active_de_p_bed_28` | CLIP 11-12:in_v_s_int_corner_01 @1 |
| `0x030e6b` | vos, varo tradehouse | `furn_de_p_stool_01` | CLIP 10-11:furn_de_bar_01 @2 |
| `0x030e7e` | vos, varo tradehouse | `furn_de_p_stool_02` | CLIP 13-14:in_t_manor_02 @1 |
| `0x030e7f` | vos, varo tradehouse | `furn_de_p_stool_02` | CLIP 14-15:in_t_manor_02 @1 |
| `0x030e8d` | vos, varo tradehouse | `furn_de_r_chair_03` | CLIP 13-14:furn_de_r_table_07 @2 |
| `0x030ede` | vos, varo tradehouse | `active_de_p_bed_04` | CLIP 2-4:furn_de_r_wallscreen_02 @1 |
| `0x0561d4` | vos, varo tradehouse entrance | `furn_de_p_chair_02` | CLIP 10-11:furn_de_p_table_06 @1 |
| `0x0561dc` | vos, varo tradehouse entrance | `active_de_p_bed_28` | CLIP 11-12:in_t_manor_01 @1 |
| `0x030dd6` | vos, vos chapel | `furn_de_p_stool_01` | CLIP 8-9:light_de_lamp_02_77 @1 |
| `0x00b346` | yakanalit | `active_de_p_bed_28` | CLIP 11-12:in_mudcave_26 @1 |
| `0x00b347` | yakanalit | `active_de_p_bed_28` | CLIP 11-12:in_mudcave_26 @1 |
| `0x00b348` | yakanalit | `active_de_p_bed_28` | CLIP 11-12:in_mudcave_26 @1 |
| `0x048ced` | yakanalit | `active_de_bed_30` | CLIP 11-12:in_mudcave_19 @1 |
| `0x0164f1` | yasamsi | `active_de_p_bed_28` | CLIP 11-12:ex_common_plat_lrg @1 |
| `0x0164f2` | yasamsi | `active_de_p_bed_28` | CLIP 11-12:ex_common_plat_lrg @1 |
| `0x04d75b` | yesamsi | `active_de_p_bed_28` | CLIP 11-12:ex_common_plat_lrg @1 |
| `0x05e8a3` | yesamsi | `active_de_p_bed_28` | CLIP 11-12:ex_common_plat_lrg @1 |
| `0x05955f` | zainsipilu | `active_de_bed_30` | CLIP 11-12:in_pycave_25 @1 |
| `0x059561` | zainsipilu | `active_de_bed_30` | CLIP 11-12:in_pycave_25 @1 |
| `0x06236c` | zebabi | `active_de_bedroll` | CLIP 2-3:in_lava_rock_14 @1 |
| `0x050510` | zenarbael | `active_de_bedroll` | CLIP 10-11:in_mold_rock_22 @1 |

## Визуальный разбор пересечений

Просмотрены кадры всех 1260 кандидатов: 730 сидений и 530 кроватей. Для каждого воспроизведены сохранённые положение, скелет и фаза анимации в исходной ячейке. Это разбор одного отмеченного кадра, а не приёмка непрерывного игрового цикла. Принудительная постановка NPC не доказывает, что штатный маршрут допустит такой же подход.

| Результат кадра | Объектов |
|---|---:|
| Видимое пересечение в принудительной позе | 506 |
| Видимое погружение тела в поверхность | 1 |
| Контакт не подтверждён по этому кадру | 527 |
| Нужен другой ракурс: тело или контакт закрыты | 224 |
| Подводное размещение, обычная посадка не принята | 2 |

Сохранённый журнал подтверждает совпадение клипа/фазы/поворота для 1155 кадров. У 105 ранее просмотренных сидений журнал перезаписан при перезапуске; снимки сохранены, повторная проверка журнала для них не заявляется. Затемнённые, закрытые и неподтверждённые контакты не получают PASS. Все статусы и снимки: [FURNITURE_VISUAL_REVIEW_2026_11_09.json](FURNITURE_VISUAL_REVIEW_2026_11_09.json).

| Ref | Ячейка | Результат кадра | Снимок |
|---|---|---|---|
| `0x0204db` | ald-ruhn, morvayn quarters | OCCLUDED | [панель 1](furniture_visual_2026_11_09/clipping_seats/001-012.jpg) |
| `0x04b515` | ald-ruhn, morvayn quarters | OCCLUDED | [панель 2](furniture_visual_2026_11_09/clipping_seats/001-012.jpg) |
| `0x059cf3` | balmora, south wall cornerclub | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_seats/001-012.jpg) |
| `0x042c86` | @exterior:-1,7 | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_seats/001-012.jpg) |
| `0x05f1df` | @exterior:-10,1 | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_seats/001-012.jpg) |
| `0x0417b6` | @exterior:-11,14 | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_seats/001-012.jpg) |
| `0x071b66` | @exterior:-11,14 | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_seats/001-012.jpg) |
| `0x010a9d` | @exterior:-11,15 | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/001-012.jpg) |
| `0x04f138` | @exterior:-2,5 | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_seats/001-012.jpg) |
| `0x061421` | @exterior:-2,6 | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_seats/001-012.jpg) |
| `0x076301` | @exterior:-4,-4 | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_seats/001-012.jpg) |
| `0x01e5d7` | @exterior:-4,18 | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_seats/001-012.jpg) |
| `0x03e549` | @exterior:-6,-5 | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/013-024.jpg) |
| `0x0430fa` | @exterior:-7,17 | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_seats/013-024.jpg) |
| `0x038522` | @exterior:-8,3 | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_seats/013-024.jpg) |
| `0x038532` | @exterior:-8,3 | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_seats/013-024.jpg) |
| `0x03853d` | @exterior:-8,3 | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_seats/013-024.jpg) |
| `0x038573` | @exterior:-8,3 | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_seats/013-024.jpg) |
| `0x0109bc` | @exterior:-9,17 | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_seats/013-024.jpg) |
| `0x038971` | @exterior:-9,2 | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/013-024.jpg) |
| `0x01e4ad` | @exterior:11,16 | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_seats/013-024.jpg) |
| `0x01e4bb` | @exterior:11,16 | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_seats/013-024.jpg) |
| `0x01e44a` | @exterior:13,-1 | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_seats/013-024.jpg) |
| `0x04384a` | @exterior:14,1 | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_seats/013-024.jpg) |
| `0x07390a` | @exterior:18,3 | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/025-036.jpg) |
| `0x04ddee` | @exterior:2,-6 | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_seats/025-036.jpg) |
| `0x04ddfe` | @exterior:2,-6 | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_seats/025-036.jpg) |
| `0x04ddff` | @exterior:2,-6 | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_seats/025-036.jpg) |
| `0x02bb00` | @exterior:2,-7 | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_seats/025-036.jpg) |
| `0x02bb01` | @exterior:2,-7 | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_seats/025-036.jpg) |
| `0x02bb02` | @exterior:2,-7 | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_seats/025-036.jpg) |
| `0x02bb2d` | @exterior:2,-7 | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/025-036.jpg) |
| `0x02bb39` | @exterior:2,-7 | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_seats/025-036.jpg) |
| `0x02bb42` | @exterior:2,-7 | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_seats/025-036.jpg) |
| `0x02bb5d` | @exterior:2,-7 | VISIBLE_EMBEDDING | [панель 11](furniture_visual_2026_11_09/clipping_seats/025-036.jpg) |
| `0x0468bd` | @exterior:3,24 | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_seats/025-036.jpg) |
| `0x043857` | @exterior:7,2 | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/037-048.jpg) |
| `0x01e538` | @exterior:9,10 | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_seats/037-048.jpg) |
| `0x0502b0` | adanumuran | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_seats/037-048.jpg) |
| `0x017321` | ainat | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_seats/037-048.jpg) |
| `0x050321` | ainat | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_seats/037-048.jpg) |
| `0x05033a` | ainat | OCCLUDED | [панель 6](furniture_visual_2026_11_09/clipping_seats/037-048.jpg) |
| `0x063ab8` | ald sotha, lower level | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_seats/037-048.jpg) |
| `0x010b00` | ald velothi, ganus lloryn's shack | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/037-048.jpg) |
| `0x010ba6` | ald velothi, ienas arvel's shack | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_seats/037-048.jpg) |
| `0x010ba7` | ald velothi, ienas arvel's shack | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_seats/037-048.jpg) |
| `0x067dea` | ald velothi, outpost | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_seats/037-048.jpg) |
| `0x010c01` | ald velothi, sathas rivul's shack | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_seats/037-048.jpg) |
| `0x010b54` | ald velothi, vireveri darethran's shack | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/049-060.jpg) |
| `0x013464` | ald-ruhn, ald skar inn | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_seats/049-060.jpg) |
| `0x013632` | ald-ruhn, arobar manor entrance | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_seats/049-060.jpg) |
| `0x006315` | ald-ruhn, bevene releth: clothier | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_seats/049-060.jpg) |
| `0x0481ad` | ald-ruhn, bevene releth: clothier | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_seats/049-060.jpg) |
| `0x0481af` | ald-ruhn, bevene releth: clothier | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_seats/049-060.jpg) |
| `0x004e1b` | ald-ruhn, codus callonus: bookseller | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_seats/049-060.jpg) |
| `0x004e27` | ald-ruhn, codus callonus: bookseller | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/049-060.jpg) |
| `0x005efd` | ald-ruhn, codus callonus: bookseller | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_seats/049-060.jpg) |
| `0x009ef9` | ald-ruhn, council club | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_seats/049-060.jpg) |
| `0x009f02` | ald-ruhn, council club | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_seats/049-060.jpg) |
| `0x009f04` | ald-ruhn, council club | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_seats/049-060.jpg) |
| `0x009f05` | ald-ruhn, council club | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/061-072.jpg) |
| `0x009f7c` | ald-ruhn, council club | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_seats/061-072.jpg) |
| `0x048404` | ald-ruhn, council hostel | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_seats/061-072.jpg) |
| `0x00634c` | ald-ruhn, dandera selaro: smith | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_seats/061-072.jpg) |
| `0x006220` | ald-ruhn, dravasa andrethi's house | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_seats/061-072.jpg) |
| `0x0483ac` | ald-ruhn, galsa gindu's house | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_seats/061-072.jpg) |
| `0x0057e7` | ald-ruhn, gildan's house | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_seats/061-072.jpg) |
| `0x0061de` | ald-ruhn, gildan's house | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/061-072.jpg) |
| `0x02043c` | ald-ruhn, goras andrelo's house | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_seats/061-072.jpg) |
| `0x00709d` | ald-ruhn, guild of fighters | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_seats/061-072.jpg) |
| `0x00709e` | ald-ruhn, guild of fighters | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_seats/061-072.jpg) |
| `0x0070d2` | ald-ruhn, guild of fighters | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_seats/061-072.jpg) |
| `0x0071b1` | ald-ruhn, guild of mages | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/073-084.jpg) |
| `0x0071b2` | ald-ruhn, guild of mages | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_seats/073-084.jpg) |
| `0x0071b3` | ald-ruhn, guild of mages | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_seats/073-084.jpg) |
| `0x0071b4` | ald-ruhn, guild of mages | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_seats/073-084.jpg) |
| `0x0071b6` | ald-ruhn, guild of mages | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_seats/073-084.jpg) |
| `0x04b04a` | ald-ruhn, guild of mages | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_seats/073-084.jpg) |
| `0x0484ec` | ald-ruhn, guls llervu's house | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_seats/073-084.jpg) |
| `0x0484ee` | ald-ruhn, guls llervu's house | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/073-084.jpg) |
| `0x04c098` | ald-ruhn, ilmiril's house | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_seats/073-084.jpg) |
| `0x013905` | ald-ruhn, llethri guard quarters | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_seats/073-084.jpg) |
| `0x013a11` | ald-ruhn, llethri manor bedrooms | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_seats/073-084.jpg) |
| `0x0135dd` | ald-ruhn, llethri manor entrance | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_seats/073-084.jpg) |
| `0x0135e0` | ald-ruhn, llethri manor entrance | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/085-096.jpg) |
| `0x0135e1` | ald-ruhn, llethri manor entrance | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_seats/085-096.jpg) |
| `0x0135e3` | ald-ruhn, llethri manor entrance | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_seats/085-096.jpg) |
| `0x04b287` | ald-ruhn, llethri manor entrance | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_seats/085-096.jpg) |
| `0x013939` | ald-ruhn, llethri private quarters | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_seats/085-096.jpg) |
| `0x013957` | ald-ruhn, llethri private quarters | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_seats/085-096.jpg) |
| `0x01395c` | ald-ruhn, llethri private quarters | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_seats/085-096.jpg) |
| `0x03ce73` | ald-ruhn, morag tong guildhall | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/085-096.jpg) |
| `0x04b1f5` | ald-ruhn, morag tong guildhall | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_seats/085-096.jpg) |
| `0x04b1fc` | ald-ruhn, morag tong guildhall | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_seats/085-096.jpg) |
| `0x04b0da` | ald-ruhn, pellecia aurrus's house | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_seats/085-096.jpg) |
| `0x0204f4` | ald-ruhn, practice room | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_seats/085-096.jpg) |
| `0x0075d1` | ald-ruhn, ramoran manor | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/097-108.jpg) |
| `0x0075d3` | ald-ruhn, ramoran manor | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_seats/097-108.jpg) |
| `0x0075f1` | ald-ruhn, ramoran manor | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_seats/097-108.jpg) |
| `0x0075f2` | ald-ruhn, ramoran manor | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_seats/097-108.jpg) |
| `0x013a95` | ald-ruhn, ramoran private quarters | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_seats/097-108.jpg) |
| `0x0202bc` | ald-ruhn, redoran council hall | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_seats/097-108.jpg) |
| `0x04b50b` | ald-ruhn, redoran council hall | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_seats/097-108.jpg) |
| `0x013b38` | ald-ruhn, sarethi guard quarters | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/097-108.jpg) |
| `0x013b5f` | ald-ruhn, sarethi guard quarters | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_seats/097-108.jpg) |
| `0x013b60` | ald-ruhn, sarethi guard quarters | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_seats/097-108.jpg) |
| `0x04b480` | ald-ruhn, sarethi guard quarters | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_seats/097-108.jpg) |
| `0x0076ea` | ald-ruhn, sarethi manor | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_seats/097-108.jpg) |
| `0x0076eb` | ald-ruhn, sarethi manor | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/109-120.jpg) |
| `0x0076ec` | ald-ruhn, sarethi manor | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_seats/109-120.jpg) |
| `0x0076ed` | ald-ruhn, sarethi manor | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_seats/109-120.jpg) |
| `0x0076ee` | ald-ruhn, sarethi manor | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_seats/109-120.jpg) |
| `0x0076fa` | ald-ruhn, sarethi manor | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_seats/109-120.jpg) |
| `0x009178` | ald-ruhn, sarethi manor | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_seats/109-120.jpg) |
| `0x009e1a` | ald-ruhn, the rat in the pot | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_seats/109-120.jpg) |
| `0x009e27` | ald-ruhn, the rat in the pot | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/109-120.jpg) |
| `0x009e28` | ald-ruhn, the rat in the pot | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_seats/109-120.jpg) |
| `0x009e78` | ald-ruhn, the rat in the pot | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_seats/109-120.jpg) |
| `0x009e79` | ald-ruhn, the rat in the pot | OCCLUDED | [панель 11](furniture_visual_2026_11_09/clipping_seats/109-120.jpg) |
| `0x00456d` | ald-ruhn, tiras sadus: general merchandise | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_seats/109-120.jpg) |
| `0x03d0fc` | ald-ruhn, venim manor bedrooms | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/121-132.jpg) |
| `0x03cfb1` | ald-ruhn, venim manor entrance | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_seats/121-132.jpg) |
| `0x03cfb2` | ald-ruhn, venim manor entrance | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_seats/121-132.jpg) |
| `0x03cfb4` | ald-ruhn, venim manor entrance | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_seats/121-132.jpg) |
| `0x03cfb6` | ald-ruhn, venim manor entrance | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_seats/121-132.jpg) |
| `0x04b5df` | ald-ruhn, venim manor entrance | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_seats/121-132.jpg) |
| `0x04b5e1` | ald-ruhn, venim manor entrance | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_seats/121-132.jpg) |
| `0x04b5e2` | ald-ruhn, venim manor entrance | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_seats/121-132.jpg) |
| `0x03cf70` | ald-ruhn, venim manor guard quarters | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_seats/121-132.jpg) |
| `0x03cf75` | ald-ruhn, venim manor guard quarters | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_seats/121-132.jpg) |
| `0x03cf85` | ald-ruhn, venim manor guard quarters | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_seats/121-132.jpg) |
| `0x03d07e` | ald-ruhn, venim manor private quarters | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_seats/121-132.jpg) |
| `0x03d07f` | ald-ruhn, venim manor private quarters | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/133-144.jpg) |
| `0x03d082` | ald-ruhn, venim manor private quarters | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_seats/133-144.jpg) |
| `0x03d098` | ald-ruhn, venim manor private quarters | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_seats/133-144.jpg) |
| `0x03d099` | ald-ruhn, venim manor private quarters | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_seats/133-144.jpg) |
| `0x01b2e9` | andasreth, lower level | OCCLUDED | [панель 5](furniture_visual_2026_11_09/clipping_seats/133-144.jpg) |
| `0x01b32a` | andasreth, lower level | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_seats/133-144.jpg) |
| `0x01b32c` | andasreth, lower level | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_seats/133-144.jpg) |
| `0x01b3ee` | andasreth, upper level | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/133-144.jpg) |
| `0x01b3f3` | andasreth, upper level | OCCLUDED | [панель 9](furniture_visual_2026_11_09/clipping_seats/133-144.jpg) |
| `0x02f700` | arano plantation | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_seats/133-144.jpg) |
| `0x02f70c` | arano plantation | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_seats/133-144.jpg) |
| `0x05a203` | arkngthand, cells of hollow hand | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_seats/133-144.jpg) |
| `0x05a205` | arkngthand, cells of hollow hand | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/145-156.jpg) |
| `0x05a220` | arkngthand, cells of hollow hand | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_seats/145-156.jpg) |
| `0x05a428` | arkngthand, heaven's gallery | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_seats/145-156.jpg) |
| `0x05a429` | arkngthand, heaven's gallery | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_seats/145-156.jpg) |
| `0x05a497` | arkngthand, land's blood gallery | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_seats/145-156.jpg) |
| `0x05a498` | arkngthand, land's blood gallery | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_seats/145-156.jpg) |
| `0x05a4bf` | arkngthand, land's blood gallery | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_seats/145-156.jpg) |
| `0x05a51c` | arkngthand, weepingbell hall | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_seats/145-156.jpg) |
| `0x05b82f` | arkngthunch-sturdumz | OCCLUDED | [панель 9](furniture_visual_2026_11_09/clipping_seats/145-156.jpg) |
| `0x04c7dc` | arrow, upper level | OCCLUDED | [панель 10](furniture_visual_2026_11_09/clipping_seats/145-156.jpg) |
| `0x04c7de` | arrow, upper level | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_seats/145-156.jpg) |
| `0x02d550` | arvel manor | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_seats/145-156.jpg) |
| `0x02d584` | arvel manor | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/157-168.jpg) |
| `0x02f613` | arvel manor, slavemaster's shack | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_seats/157-168.jpg) |
| `0x0762ac` | asha-ahhe egg mine | OCCLUDED | [панель 3](furniture_visual_2026_11_09/clipping_seats/157-168.jpg) |
| `0x04317e` | ashamanu camp, kausha's yurt | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_seats/157-168.jpg) |
| `0x01aed7` | ashanammu | OCCLUDED | [панель 5](furniture_visual_2026_11_09/clipping_seats/157-168.jpg) |
| `0x050683` | ashanammu | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_seats/157-168.jpg) |
| `0x04975c` | ashinabi, smuggler den | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_seats/157-168.jpg) |
| `0x021542` | assernerairan, shrine | OCCLUDED | [панель 8](furniture_visual_2026_11_09/clipping_seats/157-168.jpg) |
| `0x0084a8` | balmora, clagius clanler: outfitter | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_seats/157-168.jpg) |
| `0x0084a9` | balmora, clagius clanler: outfitter | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_seats/157-168.jpg) |
| `0x00decc` | balmora, council club | OCCLUDED | [панель 11](furniture_visual_2026_11_09/clipping_seats/157-168.jpg) |
| `0x00decf` | balmora, council club | OCCLUDED | [панель 12](furniture_visual_2026_11_09/clipping_seats/157-168.jpg) |
| `0x00dee7` | balmora, council club | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/169-180.jpg) |
| `0x00e2d2` | balmora, dralosa athren's house | OCCLUDED | [панель 2](furniture_visual_2026_11_09/clipping_seats/169-180.jpg) |
| `0x0108d4` | balmora, drarayne thelas' storage | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_seats/169-180.jpg) |
| `0x0108d7` | balmora, drarayne thelas' storage | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_seats/169-180.jpg) |
| `0x00dd62` | balmora, eight plates | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_seats/169-180.jpg) |
| `0x00ddf2` | balmora, guild of fighters | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_seats/169-180.jpg) |
| `0x00de6a` | balmora, guild of mages | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_seats/169-180.jpg) |
| `0x04bf05` | balmora, hlaalo manor | OCCLUDED | [панель 8](furniture_visual_2026_11_09/clipping_seats/169-180.jpg) |
| `0x00fd90` | balmora, hlaalu council manor | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_seats/169-180.jpg) |
| `0x00e40c` | balmora, itan's house | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_seats/169-180.jpg) |
| `0x00ff9e` | balmora, karlirah's house | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_seats/169-180.jpg) |
| `0x00a49c` | balmora, lucky lockup | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_seats/169-180.jpg) |
| `0x00a49d` | balmora, lucky lockup | OCCLUDED | [панель 1](furniture_visual_2026_11_09/clipping_seats/181-192.jpg) |
| `0x05c6dd` | balmora, lucky lockup | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_seats/181-192.jpg) |
| `0x05c704` | balmora, milie hastien: fine clothier | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_seats/181-192.jpg) |
| `0x00fe02` | balmora, morag tong guild | OCCLUDED | [панель 4](furniture_visual_2026_11_09/clipping_seats/181-192.jpg) |
| `0x00fe03` | balmora, morag tong guild | OCCLUDED | [панель 5](furniture_visual_2026_11_09/clipping_seats/181-192.jpg) |
| `0x020417` | balmora, nalcarya of white haven: fine alchemist | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_seats/181-192.jpg) |
| `0x020418` | balmora, nalcarya of white haven: fine alchemist | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_seats/181-192.jpg) |
| `0x00fbc4` | balmora, nerano manor | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/181-192.jpg) |
| `0x00fbe0` | balmora, nerano manor | OCCLUDED | [панель 9](furniture_visual_2026_11_09/clipping_seats/181-192.jpg) |
| `0x00e0be` | balmora, tyermaillin's house | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_seats/181-192.jpg) |
| `0x05dcf6` | balmora, western guard tower north | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_seats/181-192.jpg) |
| `0x05dcf7` | balmora, western guard tower north | OCCLUDED | [панель 12](furniture_visual_2026_11_09/clipping_seats/181-192.jpg) |
| `0x02d0ed` | balur's farmhouse | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/193-204.jpg) |
| `0x02d0ee` | balur's farmhouse | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_seats/193-204.jpg) |
| `0x03221f` | bthanchend | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_seats/193-204.jpg) |
| `0x032223` | bthanchend | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_seats/193-204.jpg) |
| `0x032224` | bthanchend | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_seats/193-204.jpg) |
| `0x0322d2` | bthuand | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_seats/193-204.jpg) |
| `0x0322d3` | bthuand | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_seats/193-204.jpg) |
| `0x0322d4` | bthuand | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/193-204.jpg) |
| `0x032461` | bthungthumz | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_seats/193-204.jpg) |
| `0x05635d` | buckmoth legion fort, interior | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_seats/193-204.jpg) |
| `0x05635e` | buckmoth legion fort, interior | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_seats/193-204.jpg) |
| `0x0563a6` | buckmoth legion fort, prison | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_seats/193-204.jpg) |
| `0x0563a8` | buckmoth legion fort, prison | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_seats/205-216.jpg) |
| `0x0563a9` | buckmoth legion fort, prison | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_seats/205-216.jpg) |
| `0x0563ab` | buckmoth legion fort, prison | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_seats/205-216.jpg) |
| `0x0563ac` | buckmoth legion fort, prison | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_seats/205-216.jpg) |
| `0x0285ea` | caldera, canodia felannus' house | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_seats/205-216.jpg) |
| `0x02879c` | caldera, dro'shavir's house | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_seats/205-216.jpg) |
| `0x02aee4` | caldera, ghorak manor | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_seats/205-216.jpg) |
| `0x02aee6` | caldera, ghorak manor | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_seats/205-216.jpg) |
| `0x02af14` | caldera, ghorak manor | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_seats/205-216.jpg) |
| `0x02af15` | caldera, ghorak manor | OCCLUDED | [панель 10](furniture_visual_2026_11_09/clipping_seats/205-216.jpg) |
| `0x02af26` | caldera, ghorak manor | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_seats/205-216.jpg) |
| `0x02af3a` | caldera, ghorak manor | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_seats/205-216.jpg) |
| `0x024cae` | caldera, guild of mages | OCCLUDED | [панель 1](furniture_visual_2026_11_09/clipping_seats/217-228.jpg) |
| `0x04f3f3` | caldera, guild of mages | OCCLUDED | [панель 2](furniture_visual_2026_11_09/clipping_seats/217-228.jpg) |
| `0x04f40d` | caldera, guild of mages | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_seats/217-228.jpg) |
| `0x0282fd` | caldera, shenk's shovel | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_seats/217-228.jpg) |
| `0x0282fe` | caldera, shenk's shovel | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_seats/217-228.jpg) |
| `0x02a435` | caldera, slave shack two | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_seats/217-228.jpg) |
| `0x028698` | caldera, valvius mevureius' house | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_seats/217-228.jpg) |
| `0x048a1d` | chun-ook, upper level | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_seats/217-228.jpg) |
| `0x048a5f` | chun-ook, upper level | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_seats/217-228.jpg) |
| `0x048a61` | chun-ook, upper level | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_seats/217-228.jpg) |
| `0x00e480` | clutter warehouse - everything must go! | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_seats/217-228.jpg) |
| `0x00e482` | clutter warehouse - everything must go! | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_seats/217-228.jpg) |
| `0x00e483` | clutter warehouse - everything must go! | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/229-240.jpg) |
| `0x00e484` | clutter warehouse - everything must go! | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_seats/229-240.jpg) |
| `0x00e485` | clutter warehouse - everything must go! | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_seats/229-240.jpg) |
| `0x00e486` | clutter warehouse - everything must go! | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_seats/229-240.jpg) |
| `0x00e487` | clutter warehouse - everything must go! | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_seats/229-240.jpg) |
| `0x00e488` | clutter warehouse - everything must go! | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_seats/229-240.jpg) |
| `0x00e48b` | clutter warehouse - everything must go! | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_seats/229-240.jpg) |
| `0x00e48d` | clutter warehouse - everything must go! | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/229-240.jpg) |
| `0x00e48e` | clutter warehouse - everything must go! | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_seats/229-240.jpg) |
| `0x00e4ed` | clutter warehouse - everything must go! | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_seats/229-240.jpg) |
| `0x00e59f` | clutter warehouse - everything must go! | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_seats/229-240.jpg) |
| `0x010075` | clutter warehouse - everything must go! | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_seats/229-240.jpg) |
| `0x0100a2` | clutter warehouse - everything must go! | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/241-252.jpg) |
| `0x0100a3` | clutter warehouse - everything must go! | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_seats/241-252.jpg) |
| `0x0100c5` | clutter warehouse - everything must go! | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_seats/241-252.jpg) |
| `0x01d21b` | clutter warehouse - everything must go! | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_seats/241-252.jpg) |
| `0x01d240` | clutter warehouse - everything must go! | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_seats/241-252.jpg) |
| `0x01d26c` | clutter warehouse - everything must go! | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_seats/241-252.jpg) |
| `0x01d26d` | clutter warehouse - everything must go! | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_seats/241-252.jpg) |
| `0x039469` | corprusarium bowels | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_seats/241-252.jpg) |
| `0x033f4f` | dagon fel, anja swift-sailer's house | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_seats/241-252.jpg) |
| `0x038d6f` | dagon fel, onmi hard-mouth's house | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_seats/241-252.jpg) |
| `0x03430c` | dagon fel, sorkvild's tower | OCCLUDED | [панель 11](furniture_visual_2026_11_09/clipping_seats/241-252.jpg) |
| `0x03430e` | dagon fel, sorkvild's tower | OCCLUDED | [панель 12](furniture_visual_2026_11_09/clipping_seats/241-252.jpg) |
| `0x0341d8` | dagon fel, the end of the world | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/253-264.jpg) |
| `0x03939a` | dagoth ur, inner facility | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_seats/253-264.jpg) |
| `0x03939f` | dagoth ur, inner facility | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_seats/253-264.jpg) |
| `0x0393b0` | dagoth ur, inner facility | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_seats/253-264.jpg) |
| `0x0393b2` | dagoth ur, inner facility | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_seats/253-264.jpg) |
| `0x0338a1` | dagoth ur, outer facility | OCCLUDED | [панель 6](furniture_visual_2026_11_09/clipping_seats/253-264.jpg) |
| `0x0338a3` | dagoth ur, outer facility | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_seats/253-264.jpg) |
| `0x02d141` | dirara's farmhouse | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_seats/253-264.jpg) |
| `0x02bbbc` | dren plantation, doves' shack | OCCLUDED | [панель 9](furniture_visual_2026_11_09/clipping_seats/253-264.jpg) |
| `0x02bbbd` | dren plantation, doves' shack | OCCLUDED | [панель 10](furniture_visual_2026_11_09/clipping_seats/253-264.jpg) |
| `0x02bd34` | dren plantation, dren's villa | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_seats/253-264.jpg) |
| `0x02bd36` | dren plantation, dren's villa | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_seats/253-264.jpg) |
| `0x02bd39` | dren plantation, dren's villa | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/265-276.jpg) |
| `0x02bd3a` | dren plantation, dren's villa | OCCLUDED | [панель 2](furniture_visual_2026_11_09/clipping_seats/265-276.jpg) |
| `0x02bbea` | dren plantation, helvi's shack | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_seats/265-276.jpg) |
| `0x052db9` | dren plantation, hlevala's shack | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_seats/265-276.jpg) |
| `0x02bcd8` | dren plantation, shipping house | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_seats/265-276.jpg) |
| `0x02bc12` | dren plantation, verethi and dralor | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_seats/265-276.jpg) |
| `0x02f8f2` | druscashti, lower level | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_seats/265-276.jpg) |
| `0x02f914` | druscashti, lower level | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/265-276.jpg) |
| `0x02f918` | druscashti, lower level | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_seats/265-276.jpg) |
| `0x02f919` | druscashti, lower level | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_seats/265-276.jpg) |
| `0x02f91c` | druscashti, lower level | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_seats/265-276.jpg) |
| `0x02f84a` | druscashti, upper level | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_seats/265-276.jpg) |
| `0x04ae69` | druscashti, upper level | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/277-288.jpg) |
| `0x04ae6a` | druscashti, upper level | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_seats/277-288.jpg) |
| `0x022a60` | ebonheart, argonian mission | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_seats/277-288.jpg) |
| `0x022a64` | ebonheart, argonian mission | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_seats/277-288.jpg) |
| `0x022a65` | ebonheart, argonian mission | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_seats/277-288.jpg) |
| `0x04e968` | ebonheart, argonian mission | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_seats/277-288.jpg) |
| `0x04e8d5` | ebonheart, east empire company hall | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_seats/277-288.jpg) |
| `0x022897` | ebonheart, east empire south warehouse | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/277-288.jpg) |
| `0x022898` | ebonheart, east empire south warehouse | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_seats/277-288.jpg) |
| `0x04e87d` | ebonheart, grand council chambers | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_seats/277-288.jpg) |
| `0x04e87e` | ebonheart, grand council chambers | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_seats/277-288.jpg) |
| `0x050ad8` | ebonheart, grand council chambers | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_seats/277-288.jpg) |
| `0x050d6a` | ebonheart, grand council chambers tower | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/289-300.jpg) |
| `0x024178` | ebonheart, hawkmoth legion garrison | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_seats/289-300.jpg) |
| `0x02417c` | ebonheart, hawkmoth legion garrison | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_seats/289-300.jpg) |
| `0x06aaed` | ebonheart, imperial commission | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_seats/289-300.jpg) |
| `0x06ab13` | ebonheart, imperial commission | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_seats/289-300.jpg) |
| `0x0240ec` | ebonheart, imperial guard garrison | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_seats/289-300.jpg) |
| `0x0228f6` | ebonheart, six fishes | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_seats/289-300.jpg) |
| `0x0228f8` | ebonheart, six fishes | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/289-300.jpg) |
| `0x0228fb` | ebonheart, six fishes | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_seats/289-300.jpg) |
| `0x0228fd` | ebonheart, six fishes | OCCLUDED | [панель 10](furniture_visual_2026_11_09/clipping_seats/289-300.jpg) |
| `0x0491a3` | elf-skerring, cabin | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_seats/289-300.jpg) |
| `0x03ef3e` | endusal, kagrenac's study | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_seats/289-300.jpg) |
| `0x03ef3f` | endusal, kagrenac's study | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/301-312.jpg) |
| `0x03ef40` | endusal, kagrenac's study | OCCLUDED | [панель 2](furniture_visual_2026_11_09/clipping_seats/301-312.jpg) |
| `0x03ef43` | endusal, kagrenac's study | OCCLUDED | [панель 3](furniture_visual_2026_11_09/clipping_seats/301-312.jpg) |
| `0x03ef49` | endusal, kagrenac's study | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_seats/301-312.jpg) |
| `0x03ef4d` | endusal, kagrenac's study | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_seats/301-312.jpg) |
| `0x04db1d` | fair helas, cabin | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_seats/301-312.jpg) |
| `0x01b5e1` | falasmaryon, missun akin's hut | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_seats/301-312.jpg) |
| `0x01b5e2` | falasmaryon, missun akin's hut | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_seats/301-312.jpg) |
| `0x04af08` | galom daeus, entry | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_seats/301-312.jpg) |
| `0x04af0b` | galom daeus, entry | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_seats/301-312.jpg) |
| `0x04af0c` | galom daeus, entry | OCCLUDED | [панель 11](furniture_visual_2026_11_09/clipping_seats/301-312.jpg) |
| `0x04af13` | galom daeus, entry | OCCLUDED | [панель 12](furniture_visual_2026_11_09/clipping_seats/301-312.jpg) |
| `0x04ae8e` | galom daeus, observatory | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/313-324.jpg) |
| `0x04ae8f` | galom daeus, observatory | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_seats/313-324.jpg) |
| `0x0421d2` | ghostgate, tower of dawn | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_seats/313-324.jpg) |
| `0x0421d8` | ghostgate, tower of dawn | OCCLUDED | [панель 4](furniture_visual_2026_11_09/clipping_seats/313-324.jpg) |
| `0x042276` | ghostgate, tower of dusk | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_seats/313-324.jpg) |
| `0x04229f` | ghostgate, tower of dusk | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_seats/313-324.jpg) |
| `0x0422a6` | ghostgate, tower of dusk | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_seats/313-324.jpg) |
| `0x0422a7` | ghostgate, tower of dusk | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/313-324.jpg) |
| `0x0422a8` | ghostgate, tower of dusk | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_seats/313-324.jpg) |
| `0x0422d8` | ghostgate, tower of dusk | OCCLUDED | [панель 10](furniture_visual_2026_11_09/clipping_seats/313-324.jpg) |
| `0x0422d9` | ghostgate, tower of dusk | OCCLUDED | [панель 11](furniture_visual_2026_11_09/clipping_seats/313-324.jpg) |
| `0x01bb2b` | gnaar mok, anglalos's shack | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_seats/313-324.jpg) |
| `0x01ba86` | gnaar mok, arenim manor | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/325-336.jpg) |
| `0x01bb53` | gnaar mok, caryarel's shack | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_seats/325-336.jpg) |
| `0x01b9f6` | gnaar mok, druegh-jigger's rest | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_seats/325-336.jpg) |
| `0x01b9f7` | gnaar mok, druegh-jigger's rest | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_seats/325-336.jpg) |
| `0x01bb6f` | gnaar mok, jerian dolbanitte's shack | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_seats/325-336.jpg) |
| `0x01bb70` | gnaar mok, jerian dolbanitte's shack | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_seats/325-336.jpg) |
| `0x01bbcf` | gnaar mok, mush-mere's shack | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_seats/325-336.jpg) |
| `0x01bb08` | gnaar mok, nadene rotheran's shack | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/325-336.jpg) |
| `0x01bb09` | gnaar mok, nadene rotheran's shack | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_seats/325-336.jpg) |
| `0x006107` | gnisis, abelmawia hut | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_seats/325-336.jpg) |
| `0x04c943` | gnisis, abelmawia hut | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_seats/325-336.jpg) |
| `0x05f39f` | gnisis, abelmawia hut | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_seats/325-336.jpg) |
| `0x00842d` | gnisis, arvs-drelen | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_seats/337-348.jpg) |
| `0x008431` | gnisis, arvs-drelen | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_seats/337-348.jpg) |
| `0x00bbff` | gnisis, arvs-drelen | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_seats/337-348.jpg) |
| `0x00bc03` | gnisis, arvs-drelen | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_seats/337-348.jpg) |
| `0x00bc05` | gnisis, arvs-drelen | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_seats/337-348.jpg) |
| `0x04c8d0` | gnisis, barracks | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_seats/337-348.jpg) |
| `0x04c8d1` | gnisis, barracks | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_seats/337-348.jpg) |
| `0x04c8d2` | gnisis, barracks | OCCLUDED | [панель 8](furniture_visual_2026_11_09/clipping_seats/337-348.jpg) |
| `0x04c8d4` | gnisis, barracks | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_seats/337-348.jpg) |
| `0x04c917` | gnisis, barracks | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_seats/337-348.jpg) |
| `0x00826d` | gnisis, madach tradehouse | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_seats/337-348.jpg) |
| `0x008287` | gnisis, madach tradehouse | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_seats/337-348.jpg) |
| `0x00828a` | gnisis, madach tradehouse | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/349-360.jpg) |
| `0x008340` | gnisis, madach tradehouse | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_seats/349-360.jpg) |
| `0x04c952` | gnisis, man-llu hut | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_seats/349-360.jpg) |
| `0x008139` | gnisis, shand hut | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_seats/349-360.jpg) |
| `0x04c96b` | gnisis, shand hut | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_seats/349-360.jpg) |
| `0x0083e4` | gnisis, tansumiran cave dwelling | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_seats/349-360.jpg) |
| `0x0083e5` | gnisis, tansumiran cave dwelling | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_seats/349-360.jpg) |
| `0x008194` | gnisis, vabdas hut | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/349-360.jpg) |
| `0x05ffe8` | gnisis, yahaz hut | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_seats/349-360.jpg) |
| `0x06bbac` | gro-bagrat plantation | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_seats/349-360.jpg) |
| `0x06bbb4` | gro-bagrat plantation | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_seats/349-360.jpg) |
| `0x0490dd` | grytewake, cabin | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_seats/349-360.jpg) |
| `0x01cffa` | hla oad, fatleg's drop off | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_seats/361-372.jpg) |
| `0x01d013` | hla oad, fatleg's drop off | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_seats/361-372.jpg) |
| `0x01d014` | hla oad, fatleg's drop off | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_seats/361-372.jpg) |
| `0x01d015` | hla oad, fatleg's drop off | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_seats/361-372.jpg) |
| `0x007492` | hlormaren, dome | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_seats/361-372.jpg) |
| `0x007493` | hlormaren, dome | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_seats/361-372.jpg) |
| `0x0073bf` | hlormaren, keep, bottom level | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_seats/361-372.jpg) |
| `0x005f4b` | hlormaren, keep, top level | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/361-372.jpg) |
| `0x007d50` | hlormaren, underground | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_seats/361-372.jpg) |
| `0x007da0` | hlormaren, underground | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_seats/361-372.jpg) |
| `0x007db1` | hlormaren, underground | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_seats/361-372.jpg) |
| `0x007db3` | hlormaren, underground | OCCLUDED | [панель 12](furniture_visual_2026_11_09/clipping_seats/361-372.jpg) |
| `0x007db8` | hlormaren, underground | OCCLUDED | [панель 1](furniture_visual_2026_11_09/clipping_seats/373-384.jpg) |
| `0x007dc0` | hlormaren, underground | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_seats/373-384.jpg) |
| `0x007dc1` | hlormaren, underground | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_seats/373-384.jpg) |
| `0x007dc2` | hlormaren, underground | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_seats/373-384.jpg) |
| `0x007dc3` | hlormaren, underground | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_seats/373-384.jpg) |
| `0x073883` | holamayan monastery | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_seats/373-384.jpg) |
| `0x073887` | holamayan monastery | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_seats/373-384.jpg) |
| `0x073889` | holamayan monastery | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/373-384.jpg) |
| `0x0247bb` | ihinipalit, shrine | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_seats/373-384.jpg) |
| `0x066de0` | imperial prison ship | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_seats/373-384.jpg) |
| `0x066de1` | imperial prison ship | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_seats/373-384.jpg) |
| `0x066de3` | imperial prison ship | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_seats/373-384.jpg) |
| `0x066de5` | imperial prison ship | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_seats/385-396.jpg) |
| `0x066de7` | imperial prison ship | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_seats/385-396.jpg) |
| `0x042afd` | indarys manor | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_seats/385-396.jpg) |
| `0x042b07` | indarys manor | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_seats/385-396.jpg) |
| `0x042b0d` | indarys manor | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_seats/385-396.jpg) |
| `0x042b0e` | indarys manor | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_seats/385-396.jpg) |
| `0x0429d4` | indarys manor, raram's house | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_seats/385-396.jpg) |
| `0x018dcd` | khuul, aldi's shack | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/385-396.jpg) |
| `0x018d9e` | khuul, brurid's shack | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_seats/385-396.jpg) |
| `0x018d9f` | khuul, brurid's shack | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_seats/385-396.jpg) |
| `0x018d76` | khuul, helga's shack | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_seats/385-396.jpg) |
| `0x018e7e` | khuul, nelmyne andules's shack | OCCLUDED | [панель 12](furniture_visual_2026_11_09/clipping_seats/385-396.jpg) |
| `0x018ed9` | khuul, thongar's tradehouse | OCCLUDED | [панель 1](furniture_visual_2026_11_09/clipping_seats/397-408.jpg) |
| `0x05d2f7` | kogoruhn, dome of pollock's eve | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_seats/397-408.jpg) |
| `0x05d2f8` | kogoruhn, dome of pollock's eve | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_seats/397-408.jpg) |
| `0x05d303` | kogoruhn, dome of urso | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_seats/397-408.jpg) |
| `0x05d305` | kogoruhn, dome of urso | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_seats/397-408.jpg) |
| `0x05d308` | kogoruhn, dome of urso | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_seats/397-408.jpg) |
| `0x05d309` | kogoruhn, dome of urso | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_seats/397-408.jpg) |
| `0x05d3ef` | kogoruhn, hall of maki | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_seats/397-408.jpg) |
| `0x05d3f0` | kogoruhn, hall of maki | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_seats/397-408.jpg) |
| `0x05d3f1` | kogoruhn, hall of maki | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_seats/397-408.jpg) |
| `0x05d3f2` | kogoruhn, hall of maki | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_seats/397-408.jpg) |
| `0x05d3f3` | kogoruhn, hall of maki | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_seats/397-408.jpg) |
| `0x05d3f4` | kogoruhn, hall of maki | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_seats/409-420.jpg) |
| `0x05d3f6` | kogoruhn, hall of maki | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_seats/409-420.jpg) |
| `0x05d3f9` | kogoruhn, hall of maki | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_seats/409-420.jpg) |
| `0x05d3fe` | kogoruhn, hall of maki | OCCLUDED | [панель 4](furniture_visual_2026_11_09/clipping_seats/409-420.jpg) |
| `0x05d400` | kogoruhn, hall of maki | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_seats/409-420.jpg) |
| `0x05d473` | kogoruhn, hall of phisto | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_seats/409-420.jpg) |
| `0x05d476` | kogoruhn, hall of phisto | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_seats/409-420.jpg) |
| `0x05d4d1` | kogoruhn, hall of the watchful touch | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_seats/409-420.jpg) |
| `0x05d4d2` | kogoruhn, hall of the watchful touch | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_seats/409-420.jpg) |
| `0x05d4d3` | kogoruhn, hall of the watchful touch | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_seats/409-420.jpg) |
| `0x05d4d5` | kogoruhn, hall of the watchful touch | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_seats/409-420.jpg) |
| `0x05d4d6` | kogoruhn, hall of the watchful touch | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_seats/409-420.jpg) |
| `0x05d678` | kogoruhn, vault of aerode | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/421-432.jpg) |
| `0x05d679` | kogoruhn, vault of aerode | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_seats/421-432.jpg) |
| `0x05d67c` | kogoruhn, vault of aerode | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_seats/421-432.jpg) |
| `0x05d67e` | kogoruhn, vault of aerode | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_seats/421-432.jpg) |
| `0x05d680` | kogoruhn, vault of aerode | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_seats/421-432.jpg) |
| `0x05d685` | kogoruhn, vault of aerode | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_seats/421-432.jpg) |
| `0x05d686` | kogoruhn, vault of aerode | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_seats/421-432.jpg) |
| `0x05d688` | kogoruhn, vault of aerode | OCCLUDED | [панель 8](furniture_visual_2026_11_09/clipping_seats/421-432.jpg) |
| `0x05d689` | kogoruhn, vault of aerode | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_seats/421-432.jpg) |
| `0x05d68a` | kogoruhn, vault of aerode | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_seats/421-432.jpg) |
| `0x01ae4e` | kunirai | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_seats/421-432.jpg) |
| `0x05061a` | kunirai | OCCLUDED | [панель 12](furniture_visual_2026_11_09/clipping_seats/421-432.jpg) |
| `0x06463d` | kunirai | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_seats/433-444.jpg) |
| `0x057d8b` | llirala's shack | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_seats/433-444.jpg) |
| `0x02d0c6` | llovyn's farmhouse | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_seats/433-444.jpg) |
| `0x02d0ca` | llovyn's farmhouse | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_seats/433-444.jpg) |
| `0x04da0c` | lonely shipwreck, lower level | SUBMERGED | [панель 5](furniture_visual_2026_11_09/clipping_seats/433-444.jpg) |
| `0x0543da` | maar gan, andus tradehouse | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_seats/433-444.jpg) |
| `0x0543f7` | maar gan, andus tradehouse | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_seats/433-444.jpg) |
| `0x058135` | maar gan, andus tradehouse | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/433-444.jpg) |
| `0x03478a` | maar gan, assi serimilk's hut | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_seats/433-444.jpg) |
| `0x052fb1` | maar gan, kind erushara's hut | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_seats/433-444.jpg) |
| `0x052fb2` | maar gan, kind erushara's hut | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_seats/433-444.jpg) |
| `0x052ffa` | maar gan, outpost | OCCLUDED | [панель 12](furniture_visual_2026_11_09/clipping_seats/433-444.jpg) |
| `0x0530a5` | maar gan, ulisamsi shaddarnuran's hut | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_seats/445-456.jpg) |
| `0x0530a6` | maar gan, ulisamsi shaddarnuran's hut | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_seats/445-456.jpg) |
| `0x0530b7` | maar gan, yeherradad's hut | OCCLUDED | [панель 3](furniture_visual_2026_11_09/clipping_seats/445-456.jpg) |
| `0x0530b8` | maar gan, yeherradad's hut | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_seats/445-456.jpg) |
| `0x011fbe` | mababi | OCCLUDED | [панель 5](furniture_visual_2026_11_09/clipping_seats/445-456.jpg) |
| `0x013db9` | mababi | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_seats/445-456.jpg) |
| `0x013dc5` | mababi | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_seats/445-456.jpg) |
| `0x013de8` | mababi | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/445-456.jpg) |
| `0x01c411` | mallapi | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_seats/445-456.jpg) |
| `0x02d0af` | manat's farmhouse | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_seats/445-456.jpg) |
| `0x018530` | marandus, dome | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_seats/445-456.jpg) |
| `0x018437` | marandus, lower level | OCCLUDED | [панель 12](furniture_visual_2026_11_09/clipping_seats/445-456.jpg) |
| `0x018464` | marandus, lower level | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/457-468.jpg) |
| `0x0184a1` | marandus, lower level | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_seats/457-468.jpg) |
| `0x0184a2` | marandus, lower level | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_seats/457-468.jpg) |
| `0x05072d` | mat | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_seats/457-468.jpg) |
| `0x050762` | mat | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_seats/457-468.jpg) |
| `0x012e07` | mawia | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_seats/457-468.jpg) |
| `0x050393` | milk | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_seats/457-468.jpg) |
| `0x0503bc` | milk | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_seats/457-468.jpg) |
| `0x0503ea` | milk | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_seats/457-468.jpg) |
| `0x05db4f` | ministry of truth, prison keep | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_seats/457-468.jpg) |
| `0x039233` | molag mar, st. veloth's hostel | OCCLUDED | [панель 11](furniture_visual_2026_11_09/clipping_seats/457-468.jpg) |
| `0x03bb1a` | molag mar, the pilgrim's rest | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_seats/457-468.jpg) |
| `0x05651f` | moonmoth legion fort, interior | OCCLUDED | [панель 1](furniture_visual_2026_11_09/clipping_seats/469-480.jpg) |
| `0x056536` | moonmoth legion fort, interior | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_seats/469-480.jpg) |
| `0x056537` | moonmoth legion fort, interior | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_seats/469-480.jpg) |
| `0x0320e1` | mzanchend | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_seats/469-480.jpg) |
| `0x03210a` | mzanchend | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_seats/469-480.jpg) |
| `0x036273` | mzuleft | OCCLUDED | [панель 6](furniture_visual_2026_11_09/clipping_seats/469-480.jpg) |
| `0x0569d4` | nchardumz | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_seats/469-480.jpg) |
| `0x0569e9` | nchardumz lower level | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_seats/469-480.jpg) |
| `0x032acb` | nchuleft | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_seats/469-480.jpg) |
| `0x0569f1` | nchuleft | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_seats/469-480.jpg) |
| `0x0569f5` | nchuleft | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_seats/469-480.jpg) |
| `0x02f2c9` | nchuleftingth, lower levels | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_seats/469-480.jpg) |
| `0x02f1f5` | nchuleftingth, upper levels | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_seats/481-492.jpg) |
| `0x02f1f8` | nchuleftingth, upper levels | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_seats/481-492.jpg) |
| `0x02f213` | nchuleftingth, upper levels | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_seats/481-492.jpg) |
| `0x02f215` | nchuleftingth, upper levels | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_seats/481-492.jpg) |
| `0x02f233` | nchuleftingth, upper levels | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_seats/481-492.jpg) |
| `0x064232` | nelas ancestral tomb | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_seats/481-492.jpg) |
| `0x02d11e` | nilera's farmhouse | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_seats/481-492.jpg) |
| `0x016e2c` | nund | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/481-492.jpg) |
| `0x01c4d4` | odaishah | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_seats/481-492.jpg) |
| `0x0504a3` | odibaal | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_seats/481-492.jpg) |
| `0x0504a5` | odibaal | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_seats/481-492.jpg) |
| `0x0504b4` | odibaal | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_seats/481-492.jpg) |
| `0x0120e4` | odirniran | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/493-504.jpg) |
| `0x0120ec` | odirniran | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_seats/493-504.jpg) |
| `0x068042` | odirniran | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_seats/493-504.jpg) |
| `0x06804a` | odirniran | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_seats/493-504.jpg) |
| `0x01b88c` | odirniran, tower | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_seats/493-504.jpg) |
| `0x03f002` | odrosal, dwemer training academy | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_seats/493-504.jpg) |
| `0x043393` | omani manor | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_seats/493-504.jpg) |
| `0x054b9a` | omani manor | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/493-504.jpg) |
| `0x00b781` | panat | OCCLUDED | [панель 9](furniture_visual_2026_11_09/clipping_seats/493-504.jpg) |
| `0x0057f8` | pelagiad, adanja's house | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_seats/493-504.jpg) |
| `0x0057fd` | pelagiad, adanja's house | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_seats/493-504.jpg) |
| `0x0057fe` | pelagiad, adanja's house | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_seats/493-504.jpg) |
| `0x001cb6` | pelagiad, dralas gilu's house | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_seats/505-516.jpg) |
| `0x001c71` | pelagiad, erval's house | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_seats/505-516.jpg) |
| `0x0057a4` | pelagiad, farusea salas' house | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_seats/505-516.jpg) |
| `0x04e5a3` | pelagiad, farusea salas' house | OCCLUDED | [панель 4](furniture_visual_2026_11_09/clipping_seats/505-516.jpg) |
| `0x002dd5` | pelagiad, fort pelagiad | OCCLUDED | [панель 5](furniture_visual_2026_11_09/clipping_seats/505-516.jpg) |
| `0x003781` | pelagiad, guard tower | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_seats/505-516.jpg) |
| `0x003782` | pelagiad, guard tower | OCCLUDED | [панель 7](furniture_visual_2026_11_09/clipping_seats/505-516.jpg) |
| `0x002b8b` | pelagiad, halfway tavern | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/505-516.jpg) |
| `0x002b8d` | pelagiad, halfway tavern | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_seats/505-516.jpg) |
| `0x002b91` | pelagiad, halfway tavern | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_seats/505-516.jpg) |
| `0x03fe49` | pelagiad, halfway tavern | OCCLUDED | [панель 11](furniture_visual_2026_11_09/clipping_seats/505-516.jpg) |
| `0x0019e2` | pelagiad, junal-lei's house | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_seats/505-516.jpg) |
| `0x0019ed` | pelagiad, junal-lei's house | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_seats/517-528.jpg) |
| `0x059ee2` | pelagiad, murberius harmevus' house | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_seats/517-528.jpg) |
| `0x00598a` | pelagiad, south wall | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_seats/517-528.jpg) |
| `0x00598c` | pelagiad, south wall | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_seats/517-528.jpg) |
| `0x00598d` | pelagiad, south wall | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_seats/517-528.jpg) |
| `0x00598e` | pelagiad, south wall | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_seats/517-528.jpg) |
| `0x02d06e` | piernette's farmhouse | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_seats/517-528.jpg) |
| `0x062183` | pinsun | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_seats/517-528.jpg) |
| `0x06459a` | prelude shipwreck, cabin | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_seats/517-528.jpg) |
| `0x059fef` | rethan manor, drelas' house | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_seats/517-528.jpg) |
| `0x05a04b` | rethan manor, gols' house | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_seats/517-528.jpg) |
| `0x05a04c` | rethan manor, gols' house | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_seats/517-528.jpg) |
| `0x0428aa` | rethan manor, tures' house | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/529-540.jpg) |
| `0x0428ad` | rethan manor, tures' house | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_seats/529-540.jpg) |
| `0x01f487` | rotheran, arena | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_seats/529-540.jpg) |
| `0x01f489` | rotheran, arena | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_seats/529-540.jpg) |
| `0x01f48a` | rotheran, arena | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_seats/529-540.jpg) |
| `0x01f48c` | rotheran, arena | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_seats/529-540.jpg) |
| `0x01f3ea` | rotheran, communal hut | OCCLUDED | [панель 7](furniture_visual_2026_11_09/clipping_seats/529-540.jpg) |
| `0x01f3eb` | rotheran, communal hut | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_seats/529-540.jpg) |
| `0x01f3f5` | rotheran, communal hut | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_seats/529-540.jpg) |
| `0x01f41a` | rotheran, communal hut | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_seats/529-540.jpg) |
| `0x01f41b` | rotheran, communal hut | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_seats/529-540.jpg) |
| `0x01f424` | rotheran, communal hut | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_seats/529-540.jpg) |
| `0x01f425` | rotheran, communal hut | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_seats/541-552.jpg) |
| `0x01f426` | rotheran, communal hut | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_seats/541-552.jpg) |
| `0x01f427` | rotheran, communal hut | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_seats/541-552.jpg) |
| `0x042136` | sadrith mora, dirty muriel's cornerclub | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_seats/541-552.jpg) |
| `0x042137` | sadrith mora, dirty muriel's cornerclub | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_seats/541-552.jpg) |
| `0x042138` | sadrith mora, dirty muriel's cornerclub | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_seats/541-552.jpg) |
| `0x050d36` | sadrith mora, dirty muriel's cornerclub | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_seats/541-552.jpg) |
| `0x00ba7b` | sadrith mora, gateway inn | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/541-552.jpg) |
| `0x00ba7c` | sadrith mora, gateway inn | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_seats/541-552.jpg) |
| `0x012db7` | sadrith mora, hleras gidren's house | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_seats/541-552.jpg) |
| `0x012db8` | sadrith mora, hleras gidren's house | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_seats/541-552.jpg) |
| `0x013258` | sadrith mora, llaalam madalas: mage | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_seats/541-552.jpg) |
| `0x0131f6` | sadrith mora, madran ulvel's house | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_seats/553-564.jpg) |
| `0x01314d` | sadrith mora, meluria seleth's house | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_seats/553-564.jpg) |
| `0x015030` | sadrith mora, nevrila areloth's house | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_seats/553-564.jpg) |
| `0x04f567` | sadrith mora, tel naga upper tower | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_seats/553-564.jpg) |
| `0x068af3` | sadrith mora, telvanni council house, entry | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_seats/553-564.jpg) |
| `0x068af4` | sadrith mora, telvanni council house, entry | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_seats/553-564.jpg) |
| `0x0750eb` | sadrith mora, wolverine hall: fighter's guild | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_seats/553-564.jpg) |
| `0x050691` | sanabi | OCCLUDED | [панель 8](furniture_visual_2026_11_09/clipping_seats/553-564.jpg) |
| `0x0506e1` | sanabi | OCCLUDED | [панель 9](furniture_visual_2026_11_09/clipping_seats/553-564.jpg) |
| `0x0506e3` | sanabi | OCCLUDED | [панель 10](furniture_visual_2026_11_09/clipping_seats/553-564.jpg) |
| `0x0127be` | sanni | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_seats/553-564.jpg) |
| `0x0127c0` | sanni | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_seats/553-564.jpg) |
| `0x00b7ff` | saturan | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/565-576.jpg) |
| `0x049a49` | saturan | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_seats/565-576.jpg) |
| `0x050f60` | seyda neen, arrille's tradehouse | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_seats/565-576.jpg) |
| `0x050f61` | seyda neen, arrille's tradehouse | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_seats/565-576.jpg) |
| `0x050f62` | seyda neen, arrille's tradehouse | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_seats/565-576.jpg) |
| `0x01d2dd` | seyda neen, census and excise office | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_seats/565-576.jpg) |
| `0x04e748` | seyda neen, census and excise office | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_seats/565-576.jpg) |
| `0x01d43b` | seyda neen, foryn gilnith's shack | OCCLUDED | [панель 8](furniture_visual_2026_11_09/clipping_seats/565-576.jpg) |
| `0x0594ad` | sha-adnius | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_seats/565-576.jpg) |
| `0x013fb8` | shara | OCCLUDED | [панель 10](furniture_visual_2026_11_09/clipping_seats/565-576.jpg) |
| `0x014a2f` | shishara | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_seats/565-576.jpg) |
| `0x014a47` | shishara | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_seats/565-576.jpg) |
| `0x04842e` | sjorvar horse-mouth's house | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_seats/577-588.jpg) |
| `0x02d166` | small farmhouse | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_seats/577-588.jpg) |
| `0x011e68` | sulipund | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_seats/577-588.jpg) |
| `0x011e89` | sulipund | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_seats/577-588.jpg) |
| `0x011e8a` | sulipund | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_seats/577-588.jpg) |
| `0x011e8e` | sulipund | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_seats/577-588.jpg) |
| `0x011e90` | sulipund | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_seats/577-588.jpg) |
| `0x013db4` | sulipund | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_seats/577-588.jpg) |
| `0x04026e` | suran, desele's house of earthly delights | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_seats/577-588.jpg) |
| `0x04026f` | suran, desele's house of earthly delights | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_seats/577-588.jpg) |
| `0x040272` | suran, desele's house of earthly delights | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_seats/577-588.jpg) |
| `0x04027d` | suran, desele's house of earthly delights | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_seats/577-588.jpg) |
| `0x075759` | suran, garothmuk gro-muzgub: smith | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_seats/589-600.jpg) |
| `0x04015a` | suran, suran tradehouse | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_seats/589-600.jpg) |
| `0x04015b` | suran, suran tradehouse | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_seats/589-600.jpg) |
| `0x04015d` | suran, suran tradehouse | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_seats/589-600.jpg) |
| `0x02e69f` | tel branora, sethan's tradehouse | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_seats/589-600.jpg) |
| `0x04ba57` | tel branora, sethan's tradehouse | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_seats/589-600.jpg) |
| `0x04ba58` | tel branora, sethan's tradehouse | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_seats/589-600.jpg) |
| `0x04ba59` | tel branora, sethan's tradehouse | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_seats/589-600.jpg) |
| `0x04ba5b` | tel branora, sethan's tradehouse | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_seats/589-600.jpg) |
| `0x058553` | tel mora, lower tower | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_seats/589-600.jpg) |
| `0x058688` | tel mora, the covenant | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_seats/589-600.jpg) |
| `0x05868c` | tel mora, the covenant | OCCLUDED | [панель 12](furniture_visual_2026_11_09/clipping_seats/589-600.jpg) |
| `0x0586a7` | tel mora, the covenant | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/601-612.jpg) |
| `0x04c55e` | tel vos, barracks and armory | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_seats/601-612.jpg) |
| `0x04c3db` | tel vos, central tower | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_seats/601-612.jpg) |
| `0x04c3df` | tel vos, central tower | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_seats/601-612.jpg) |
| `0x01b671` | telasero, lower level | OCCLUDED | [панель 5](furniture_visual_2026_11_09/clipping_seats/601-612.jpg) |
| `0x01b6b2` | telasero, lower level | OCCLUDED | [панель 6](furniture_visual_2026_11_09/clipping_seats/601-612.jpg) |
| `0x01b6b4` | telasero, lower level | OCCLUDED | [панель 7](furniture_visual_2026_11_09/clipping_seats/601-612.jpg) |
| `0x01b6b8` | telasero, lower level | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_seats/601-612.jpg) |
| `0x01b6c9` | telasero, lower level | OCCLUDED | [панель 9](furniture_visual_2026_11_09/clipping_seats/601-612.jpg) |
| `0x01b6cf` | telasero, lower level | OCCLUDED | [панель 10](furniture_visual_2026_11_09/clipping_seats/601-612.jpg) |
| `0x01b6d0` | telasero, lower level | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_seats/601-612.jpg) |
| `0x01b74f` | telasero, lower level | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_seats/601-612.jpg) |
| `0x01b757` | telasero, lower level | OCCLUDED | [панель 1](furniture_visual_2026_11_09/clipping_seats/613-624.jpg) |
| `0x01b95e` | telasero, upper level | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_seats/613-624.jpg) |
| `0x01b964` | telasero, upper level | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_seats/613-624.jpg) |
| `0x01b965` | telasero, upper level | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_seats/613-624.jpg) |
| `0x01b967` | telasero, upper level | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_seats/613-624.jpg) |
| `0x05a847` | tower of tel fyr, hall of fyr | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_seats/613-624.jpg) |
| `0x05a8ca` | tower of tel fyr, onyx hall | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_seats/613-624.jpg) |
| `0x03950c` | tureynulal, kagrenac's library | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/613-624.jpg) |
| `0x04da76` | unmarked shipwreck, upper level | SUBMERGED | [панель 9](furniture_visual_2026_11_09/clipping_seats/613-624.jpg) |
| `0x01fbf1` | urshilaku camp, wise woman's yurt | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_seats/613-624.jpg) |
| `0x01cf43` | valenvaryon, durz's hut | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_seats/613-624.jpg) |
| `0x01cf44` | valenvaryon, durz's hut | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_seats/613-624.jpg) |
| `0x01cf4d` | valenvaryon, durz's hut | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_seats/625-636.jpg) |
| `0x01cf4e` | valenvaryon, durz's hut | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_seats/625-636.jpg) |
| `0x01cf75` | valenvaryon, gashna's hut | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_seats/625-636.jpg) |
| `0x01cf84` | valenvaryon, lambug's hut | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_seats/625-636.jpg) |
| `0x01ced6` | valenvaryon, lurog's hut | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_seats/625-636.jpg) |
| `0x01ced7` | valenvaryon, lurog's hut | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_seats/625-636.jpg) |
| `0x01ced8` | valenvaryon, lurog's hut | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_seats/625-636.jpg) |
| `0x01ced9` | valenvaryon, lurog's hut | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/625-636.jpg) |
| `0x01ceed` | valenvaryon, lurog's hut | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_seats/625-636.jpg) |
| `0x01ceee` | valenvaryon, lurog's hut | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_seats/625-636.jpg) |
| `0x03cec0` | valenvaryon, propylon chamber | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_seats/625-636.jpg) |
| `0x01cf2c` | valenvaryon, umug's hut | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_seats/625-636.jpg) |
| `0x01cf2d` | valenvaryon, umug's hut | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_seats/637-648.jpg) |
| `0x03d24e` | vas, tower | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_seats/637-648.jpg) |
| `0x03f0a3` | vemynal, outer fortress | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_seats/637-648.jpg) |
| `0x064542` | venim ancestral tomb | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_seats/637-648.jpg) |
| `0x03561c` | vivec, agrippina herennia: clothier | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_seats/637-648.jpg) |
| `0x035625` | vivec, agrippina herennia: clothier | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_seats/637-648.jpg) |
| `0x03b3ff` | vivec, arena fighters quarters | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_seats/637-648.jpg) |
| `0x051e8a` | vivec, arena holding cells | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_seats/637-648.jpg) |
| `0x051e8b` | vivec, arena holding cells | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_seats/637-648.jpg) |
| `0x051e8c` | vivec, arena holding cells | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_seats/637-648.jpg) |
| `0x051e8d` | vivec, arena holding cells | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_seats/637-648.jpg) |
| `0x035336` | vivec, black shalk cornerclub | OCCLUDED | [панель 12](furniture_visual_2026_11_09/clipping_seats/637-648.jpg) |
| `0x035345` | vivec, black shalk cornerclub | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/649-660.jpg) |
| `0x03535c` | vivec, black shalk cornerclub | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_seats/649-660.jpg) |
| `0x02ddf4` | vivec, dralor manor | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_seats/649-660.jpg) |
| `0x02de1f` | vivec, dralor manor | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_seats/649-660.jpg) |
| `0x031527` | vivec, elven nations cornerclub | OCCLUDED | [панель 5](furniture_visual_2026_11_09/clipping_seats/649-660.jpg) |
| `0x031529` | vivec, elven nations cornerclub | OCCLUDED | [панель 6](furniture_visual_2026_11_09/clipping_seats/649-660.jpg) |
| `0x03155d` | vivec, elven nations cornerclub | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_seats/649-660.jpg) |
| `0x0635ee` | vivec, foreign quarter underworks | OCCLUDED | [панель 8](furniture_visual_2026_11_09/clipping_seats/649-660.jpg) |
| `0x034950` | vivec, guild of fighters | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_seats/649-660.jpg) |
| `0x034951` | vivec, guild of fighters | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_seats/649-660.jpg) |
| `0x03488e` | vivec, guild of mages | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_seats/649-660.jpg) |
| `0x03488f` | vivec, guild of mages | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_seats/649-660.jpg) |
| `0x0301a5` | vivec, high fane | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/661-672.jpg) |
| `0x0301d0` | vivec, high fane | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_seats/661-672.jpg) |
| `0x0301d1` | vivec, high fane | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_seats/661-672.jpg) |
| `0x0301f9` | vivec, high fane | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_seats/661-672.jpg) |
| `0x0301fa` | vivec, high fane | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_seats/661-672.jpg) |
| `0x0315f4` | vivec, hlaalu pawnbroker | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_seats/661-672.jpg) |
| `0x052193` | vivec, hlaalu prison cells | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_seats/661-672.jpg) |
| `0x063a3d` | vivec, hlaalu waistworks | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_seats/661-672.jpg) |
| `0x0356e4` | vivec, j'rasha: healer | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_seats/661-672.jpg) |
| `0x035294` | vivec, justice offices | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_seats/661-672.jpg) |
| `0x034f83` | vivec, library of vivec | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_seats/661-672.jpg) |
| `0x03f915` | vivec, mevel fererus: trader | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_seats/661-672.jpg) |
| `0x03f935` | vivec, mevel fererus: trader | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_seats/673-684.jpg) |
| `0x03f936` | vivec, mevel fererus: trader | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_seats/673-684.jpg) |
| `0x0313e1` | vivec, no name club | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_seats/673-684.jpg) |
| `0x0313e2` | vivec, no name club | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_seats/673-684.jpg) |
| `0x0313e3` | vivec, no name club | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_seats/673-684.jpg) |
| `0x0313e4` | vivec, no name club | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_seats/673-684.jpg) |
| `0x0313e5` | vivec, no name club | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_seats/673-684.jpg) |
| `0x0313e6` | vivec, no name club | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/673-684.jpg) |
| `0x0350bb` | vivec, ordinator barracks | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_seats/673-684.jpg) |
| `0x0674e2` | vivec, redoran prison cells | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_seats/673-684.jpg) |
| `0x02dfcc` | vivec, redoran records | OCCLUDED | [панель 11](furniture_visual_2026_11_09/clipping_seats/673-684.jpg) |
| `0x02dfcd` | vivec, redoran records | OCCLUDED | [панель 12](furniture_visual_2026_11_09/clipping_seats/673-684.jpg) |
| `0x02dfd0` | vivec, redoran records | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_seats/685-696.jpg) |
| `0x02dffd` | vivec, redoran treasury | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_seats/685-696.jpg) |
| `0x0450ad` | vivec, redoran vaults | OCCLUDED | [панель 3](furniture_visual_2026_11_09/clipping_seats/685-696.jpg) |
| `0x026d8a` | vivec, st. delyn canal north-three | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_seats/685-696.jpg) |
| `0x026e4f` | vivec, st. delyn canal south-one | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_seats/685-696.jpg) |
| `0x026e53` | vivec, st. delyn canal south-one | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_seats/685-696.jpg) |
| `0x026e80` | vivec, st. delyn canal south-one | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_seats/685-696.jpg) |
| `0x02c223` | vivec, st. delyn glassworker's hall | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_seats/685-696.jpg) |
| `0x02c106` | vivec, st. delyn potter's hall | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_seats/685-696.jpg) |
| `0x026ca8` | vivec, st. delyn waist north-one | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_seats/685-696.jpg) |
| `0x026cf7` | vivec, st. delyn waist north-two | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_seats/685-696.jpg) |
| `0x026db4` | vivec, st. delyn waist south-one | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_seats/685-696.jpg) |
| `0x026db5` | vivec, st. delyn waist south-one | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/697-708.jpg) |
| `0x026dc8` | vivec, st. delyn waist south-one | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_seats/697-708.jpg) |
| `0x06790a` | vivec, st. delyn waistworks | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_seats/697-708.jpg) |
| `0x06790b` | vivec, st. delyn waistworks | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_seats/697-708.jpg) |
| `0x02707b` | vivec, st. olms canal north-three | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_seats/697-708.jpg) |
| `0x0270db` | vivec, st. olms canal south-two | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_seats/697-708.jpg) |
| `0x067a13` | vivec, st. olms farmers and laborers hall | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_seats/697-708.jpg) |
| `0x02c8e6` | vivec, st. olms tailors and dyers hall | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_seats/697-708.jpg) |
| `0x02c7b4` | vivec, st. olms upper north-one | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_seats/697-708.jpg) |
| `0x02c886` | vivec, st. olms upper south-one | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_seats/697-708.jpg) |
| `0x026ee9` | vivec, st. olms waist north-one | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_seats/697-708.jpg) |
| `0x026f35` | vivec, st. olms waist north-two | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_seats/697-708.jpg) |
| `0x045113` | vivec, st. olms waist south-one | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_seats/709-720.jpg) |
| `0x031e23` | vivec, telvanni enchanter | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_seats/709-720.jpg) |
| `0x031e5e` | vivec, telvanni sorcerer | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_seats/709-720.jpg) |
| `0x031d69` | vivec, temporary telvanni housing | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_seats/709-720.jpg) |
| `0x02c33d` | vivec, the abbey of st. delyn the wise | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_seats/709-720.jpg) |
| `0x02e05c` | vivec, the flowers of gold | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_seats/709-720.jpg) |
| `0x02e05d` | vivec, the flowers of gold | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_seats/709-720.jpg) |
| `0x02e05e` | vivec, the flowers of gold | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/709-720.jpg) |
| `0x02e060` | vivec, the flowers of gold | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_seats/709-720.jpg) |
| `0x031c31` | vivec, the lizard's head | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_seats/709-720.jpg) |
| `0x031cdd` | vivec, the lizard's head | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_seats/709-720.jpg) |
| `0x031cdf` | vivec, the lizard's head | OCCLUDED | [панель 12](furniture_visual_2026_11_09/clipping_seats/709-720.jpg) |
| `0x06c7bc` | vivec, the lizard's head | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_seats/721-730.jpg) |
| `0x030baf` | vos, menus felas's farmhouse | OCCLUDED | [панель 2](furniture_visual_2026_11_09/clipping_seats/721-730.jpg) |
| `0x030c3b` | vos, runethyne andas's farmhouse | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_seats/721-730.jpg) |
| `0x030d93` | vos, ulvil llothas's farmhouse | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_seats/721-730.jpg) |
| `0x030e6b` | vos, varo tradehouse | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_seats/721-730.jpg) |
| `0x030e7e` | vos, varo tradehouse | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_seats/721-730.jpg) |
| `0x030e7f` | vos, varo tradehouse | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_seats/721-730.jpg) |
| `0x030e8d` | vos, varo tradehouse | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_seats/721-730.jpg) |
| `0x0561d4` | vos, varo tradehouse entrance | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_seats/721-730.jpg) |
| `0x030dd6` | vos, vos chapel | OCCLUDED | [панель 10](furniture_visual_2026_11_09/clipping_seats/721-730.jpg) |
| `0x0204ce` | ald-ruhn, morvayn quarters | OCCLUDED | [панель 1](furniture_visual_2026_11_09/clipping_beds/001-012.jpg) |
| `0x0204d4` | ald-ruhn, morvayn quarters | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_beds/001-012.jpg) |
| `0x05b952` | @exterior:17,-6 | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_beds/001-012.jpg) |
| `0x017be4` | abanabi | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_beds/001-012.jpg) |
| `0x017be5` | abanabi | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_beds/001-012.jpg) |
| `0x04c845` | abandoned shipwreck, upper level | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_beds/001-012.jpg) |
| `0x04ff78` | abernanit | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_beds/001-012.jpg) |
| `0x05027c` | adanumuran | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_beds/001-012.jpg) |
| `0x050293` | adanumuran | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_beds/001-012.jpg) |
| `0x04d4bb` | aharnabi | OCCLUDED | [панель 10](furniture_visual_2026_11_09/clipping_beds/001-012.jpg) |
| `0x06069c` | aharnabi | OCCLUDED | [панель 11](furniture_visual_2026_11_09/clipping_beds/001-012.jpg) |
| `0x059444` | aharunartus | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_beds/001-012.jpg) |
| `0x059448` | aharunartus | OCCLUDED | [панель 1](furniture_visual_2026_11_09/clipping_beds/013-024.jpg) |
| `0x01ff58` | ahemmusa camp, nummu's yurt | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_beds/013-024.jpg) |
| `0x061f26` | ahinipalit | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_beds/013-024.jpg) |
| `0x05031c` | ainat | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_beds/013-024.jpg) |
| `0x050336` | ainat | OCCLUDED | [панель 5](furniture_visual_2026_11_09/clipping_beds/013-024.jpg) |
| `0x050340` | ainat | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_beds/013-024.jpg) |
| `0x050349` | ainat | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_beds/013-024.jpg) |
| `0x010bae` | ald velothi, fevila bethrano's shack | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_beds/013-024.jpg) |
| `0x010ae1` | ald velothi, ganus lloryn's shack | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_beds/013-024.jpg) |
| `0x010b5b` | ald velothi, ienas arvel's shack | OCCLUDED | [панель 10](furniture_visual_2026_11_09/clipping_beds/013-024.jpg) |
| `0x010b5c` | ald velothi, ienas arvel's shack | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_beds/013-024.jpg) |
| `0x010b5f` | ald velothi, ienas arvel's shack | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_beds/013-024.jpg) |
| `0x010abe` | ald velothi, lledsea relas's shack | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_beds/025-036.jpg) |
| `0x067d17` | ald velothi, outpost | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_beds/025-036.jpg) |
| `0x067d46` | ald velothi, outpost | OCCLUDED | [панель 3](furniture_visual_2026_11_09/clipping_beds/025-036.jpg) |
| `0x067d4b` | ald velothi, outpost | OCCLUDED | [панель 4](furniture_visual_2026_11_09/clipping_beds/025-036.jpg) |
| `0x067d7c` | ald velothi, outpost | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_beds/025-036.jpg) |
| `0x010b37` | ald velothi, vireveri darethran's shack | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_beds/025-036.jpg) |
| `0x013829` | ald-ruhn, arobar manor bedrooms | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_beds/025-036.jpg) |
| `0x007bd0` | ald-ruhn, cienne sintieve: alchemist | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_beds/025-036.jpg) |
| `0x004e23` | ald-ruhn, codus callonus: bookseller | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_beds/025-036.jpg) |
| `0x006341` | ald-ruhn, dandera selaro: smith | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_beds/025-036.jpg) |
| `0x007263` | ald-ruhn, daynes redothril: pawnbroker | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_beds/025-036.jpg) |
| `0x004d6e` | ald-ruhn, drinar varyon's house | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_beds/025-036.jpg) |
| `0x004e88` | ald-ruhn, galthragoth's house | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_beds/037-048.jpg) |
| `0x0061c3` | ald-ruhn, gildan's house | OCCLUDED | [панель 2](furniture_visual_2026_11_09/clipping_beds/037-048.jpg) |
| `0x020438` | ald-ruhn, goras andrelo's house | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_beds/037-048.jpg) |
| `0x04831f` | ald-ruhn, guard tower 1 | OCCLUDED | [панель 4](furniture_visual_2026_11_09/clipping_beds/037-048.jpg) |
| `0x04834e` | ald-ruhn, guard tower 2 | OCCLUDED | [панель 5](furniture_visual_2026_11_09/clipping_beds/037-048.jpg) |
| `0x007089` | ald-ruhn, guild of fighters | OCCLUDED | [панель 6](furniture_visual_2026_11_09/clipping_beds/037-048.jpg) |
| `0x00708b` | ald-ruhn, guild of fighters | OCCLUDED | [панель 7](furniture_visual_2026_11_09/clipping_beds/037-048.jpg) |
| `0x00708c` | ald-ruhn, guild of fighters | OCCLUDED | [панель 8](furniture_visual_2026_11_09/clipping_beds/037-048.jpg) |
| `0x0070af` | ald-ruhn, guild of fighters | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_beds/037-048.jpg) |
| `0x00716f` | ald-ruhn, guild of mages | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_beds/037-048.jpg) |
| `0x00717e` | ald-ruhn, guild of mages | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_beds/037-048.jpg) |
| `0x0191bc` | ald-ruhn, hanarai assutlanipal's house | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_beds/037-048.jpg) |
| `0x04846c` | ald-ruhn, ienas sarandas's house | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_beds/049-060.jpg) |
| `0x00bcf1` | ald-ruhn, ilmiril's house | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_beds/049-060.jpg) |
| `0x013892` | ald-ruhn, llethri guard quarters | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_beds/049-060.jpg) |
| `0x0138d3` | ald-ruhn, llethri guard quarters | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_beds/049-060.jpg) |
| `0x0138da` | ald-ruhn, llethri guard quarters | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_beds/049-060.jpg) |
| `0x013add` | ald-ruhn, ramoran private quarters | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_beds/049-060.jpg) |
| `0x013aeb` | ald-ruhn, ramoran private quarters | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_beds/049-060.jpg) |
| `0x00627c` | ald-ruhn, tauryon's house | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_beds/049-060.jpg) |
| `0x03f798` | ald-ruhn, temple | OCCLUDED | [панель 9](furniture_visual_2026_11_09/clipping_beds/049-060.jpg) |
| `0x03f7a8` | ald-ruhn, temple | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_beds/049-060.jpg) |
| `0x0045aa` | ald-ruhn, tiras sadus: general merchandise | OCCLUDED | [панель 11](furniture_visual_2026_11_09/clipping_beds/049-060.jpg) |
| `0x03d0f9` | ald-ruhn, venim manor bedrooms | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_beds/049-060.jpg) |
| `0x0389a3` | an abandoned shack | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_beds/061-072.jpg) |
| `0x01b336` | andasreth, lower level | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_beds/061-072.jpg) |
| `0x01b33a` | andasreth, lower level | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_beds/061-072.jpg) |
| `0x01b369` | andasreth, lower level | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_beds/061-072.jpg) |
| `0x01b36b` | andasreth, lower level | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_beds/061-072.jpg) |
| `0x01b36c` | andasreth, lower level | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_beds/061-072.jpg) |
| `0x01b36d` | andasreth, lower level | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_beds/061-072.jpg) |
| `0x01b36e` | andasreth, lower level | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_beds/061-072.jpg) |
| `0x01b36f` | andasreth, lower level | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_beds/061-072.jpg) |
| `0x01b480` | andasreth, upper level | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_beds/061-072.jpg) |
| `0x01b481` | andasreth, upper level | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_beds/061-072.jpg) |
| `0x01b4a0` | andasreth, upper level | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_beds/061-072.jpg) |
| `0x01b4a1` | andasreth, upper level | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_beds/073-084.jpg) |
| `0x01b4a2` | andasreth, upper level | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_beds/073-084.jpg) |
| `0x01b4ab` | andasreth, upper level | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_beds/073-084.jpg) |
| `0x04c78c` | arrow, cabin | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_beds/073-084.jpg) |
| `0x04c7cb` | arrow, upper level | OCCLUDED | [панель 5](furniture_visual_2026_11_09/clipping_beds/073-084.jpg) |
| `0x02f5fb` | arvel manor, slave shack | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_beds/073-084.jpg) |
| `0x02f5fe` | arvel manor, slave shack | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_beds/073-084.jpg) |
| `0x021595` | ashalmimilkala, shrine | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_beds/073-084.jpg) |
| `0x050685` | ashanammu | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_beds/073-084.jpg) |
| `0x016fc6` | ashir-dan | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_beds/073-084.jpg) |
| `0x049f2b` | ashirbadon | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_beds/073-084.jpg) |
| `0x04d3df` | assu | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_beds/073-084.jpg) |
| `0x060708` | assu | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_beds/085-096.jpg) |
| `0x04d8b0` | assumanu | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_beds/085-096.jpg) |
| `0x0211b6` | assurdirapal, shrine | OCCLUDED | [панель 3](furniture_visual_2026_11_09/clipping_beds/085-096.jpg) |
| `0x058a9a` | balmora, balyn omarel's house | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_beds/085-096.jpg) |
| `0x008489` | balmora, clagius clanler: outfitter | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_beds/085-096.jpg) |
| `0x00deeb` | balmora, council club | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_beds/085-096.jpg) |
| `0x00a2fb` | balmora, dorisa darvel: bookseller | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_beds/085-096.jpg) |
| `0x00e210` | balmora, dralcea arethi's house | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_beds/085-096.jpg) |
| `0x04bf90` | balmora, dralosa athren's house | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_beds/085-096.jpg) |
| `0x02031a` | balmora, dura gra-bol's house | OCCLUDED | [панель 10](furniture_visual_2026_11_09/clipping_beds/085-096.jpg) |
| `0x05c4fd` | balmora, eastern guard tower | OCCLUDED | [панель 11](furniture_visual_2026_11_09/clipping_beds/085-096.jpg) |
| `0x05c55e` | balmora, fast eddie's house | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_beds/085-096.jpg) |
| `0x00dd95` | balmora, guild of fighters | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_beds/097-108.jpg) |
| `0x00de81` | balmora, guild of mages | OCCLUDED | [панель 2](furniture_visual_2026_11_09/clipping_beds/097-108.jpg) |
| `0x00de82` | balmora, guild of mages | OCCLUDED | [панель 3](furniture_visual_2026_11_09/clipping_beds/097-108.jpg) |
| `0x04be34` | balmora, hlaalo manor | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_beds/097-108.jpg) |
| `0x04bfb9` | balmora, itan's house | OCCLUDED | [панель 5](furniture_visual_2026_11_09/clipping_beds/097-108.jpg) |
| `0x00ff70` | balmora, karlirah's house | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_beds/097-108.jpg) |
| `0x02040b` | balmora, nalcarya of white haven: fine alchemist | OCCLUDED | [панель 7](furniture_visual_2026_11_09/clipping_beds/097-108.jpg) |
| `0x00e1cd` | balmora, nine toes' house | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_beds/097-108.jpg) |
| `0x00e1a7` | balmora, rarayn radarys' house | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_beds/097-108.jpg) |
| `0x03b6c4` | balmora, temple | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_beds/097-108.jpg) |
| `0x03fe6d` | balmora, tsiya's house | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_beds/097-108.jpg) |
| `0x00e087` | balmora, tyermaillin's house | OCCLUDED | [панель 12](furniture_visual_2026_11_09/clipping_beds/097-108.jpg) |
| `0x05dcd3` | balmora, western guard tower north | OCCLUDED | [панель 1](furniture_visual_2026_11_09/clipping_beds/109-120.jpg) |
| `0x0285e0` | caldera, canodia felannus' house | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_beds/109-120.jpg) |
| `0x02aef4` | caldera, ghorak manor | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_beds/109-120.jpg) |
| `0x02a427` | caldera, slave shack one | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_beds/109-120.jpg) |
| `0x02a43a` | caldera, slave shack two | OCCLUDED | [панель 5](furniture_visual_2026_11_09/clipping_beds/109-120.jpg) |
| `0x02a43e` | caldera, slave shack two | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_beds/109-120.jpg) |
| `0x043f07` | caldera, verick gemain: trader | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_beds/109-120.jpg) |
| `0x048a4b` | chun-ook, upper level | OCCLUDED | [панель 8](furniture_visual_2026_11_09/clipping_beds/109-120.jpg) |
| `0x01d20b` | clutter warehouse - everything must go! | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_beds/109-120.jpg) |
| `0x01d238` | clutter warehouse - everything must go! | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_beds/109-120.jpg) |
| `0x01d25c` | clutter warehouse - everything must go! | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_beds/109-120.jpg) |
| `0x01d25d` | clutter warehouse - everything must go! | OCCLUDED | [панель 12](furniture_visual_2026_11_09/clipping_beds/109-120.jpg) |
| `0x01d296` | clutter warehouse - everything must go! | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_beds/121-132.jpg) |
| `0x033f47` | dagon fel, anja swift-sailer's house | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_beds/121-132.jpg) |
| `0x034262` | dagon fel, end of the world renter rooms | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_beds/121-132.jpg) |
| `0x03427f` | dagon fel, end of the world renter rooms | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_beds/121-132.jpg) |
| `0x033fa7` | dagon fel, fanar fork-beard's house | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_beds/121-132.jpg) |
| `0x033f1b` | dagon fel, fjorrod's house | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_beds/121-132.jpg) |
| `0x033e5f` | dagon fel, greidil half-troll's house | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_beds/121-132.jpg) |
| `0x033ef2` | dagon fel, itar the gentle's house | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_beds/121-132.jpg) |
| `0x043a91` | dagon fel, mette's house | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_beds/121-132.jpg) |
| `0x038d60` | dagon fel, onmi hard-mouth's house | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_beds/121-132.jpg) |
| `0x02bc76` | dren plantation, guardhouse | OCCLUDED | [панель 11](furniture_visual_2026_11_09/clipping_beds/121-132.jpg) |
| `0x02bc77` | dren plantation, guardhouse | OCCLUDED | [панель 12](furniture_visual_2026_11_09/clipping_beds/121-132.jpg) |
| `0x052da4` | dren plantation, helvi's shack | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_beds/133-144.jpg) |
| `0x02bbb2` | dren plantation, hlevala's shack | OCCLUDED | [панель 2](furniture_visual_2026_11_09/clipping_beds/133-144.jpg) |
| `0x052dc8` | dren plantation, rethan's shack | OCCLUDED | [панель 3](furniture_visual_2026_11_09/clipping_beds/133-144.jpg) |
| `0x02bc01` | dren plantation, verethi and dralor | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_beds/133-144.jpg) |
| `0x02bc0e` | dren plantation, verethi and dralor | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_beds/133-144.jpg) |
| `0x052e2a` | drulene falen's hut | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_beds/133-144.jpg) |
| `0x06072f` | dubdilla | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_beds/133-144.jpg) |
| `0x04d277` | dun-ahhe | OCCLUDED | [панель 8](furniture_visual_2026_11_09/clipping_beds/133-144.jpg) |
| `0x0240e3` | ebonheart, imperial guard garrison | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_beds/133-144.jpg) |
| `0x04919f` | elf-skerring, cabin | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_beds/133-144.jpg) |
| `0x049175` | elf-skerring, upper level | OCCLUDED | [панель 11](furniture_visual_2026_11_09/clipping_beds/133-144.jpg) |
| `0x04a450` | erabenimsun camp, assemmus' yurt | OCCLUDED | [панель 12](furniture_visual_2026_11_09/clipping_beds/133-144.jpg) |
| `0x04db32` | fair helas, upper level | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_beds/145-156.jpg) |
| `0x04db33` | fair helas, upper level | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_beds/145-156.jpg) |
| `0x01b5e3` | falasmaryon, missun akin's hut | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_beds/145-156.jpg) |
| `0x049263` | falvillo's endeavor, cabin | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_beds/145-156.jpg) |
| `0x049220` | falvilo's endeavor, upper level | OCCLUDED | [панель 5](furniture_visual_2026_11_09/clipping_beds/145-156.jpg) |
| `0x042384` | ghostgate, tower of dawn lower level | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_beds/145-156.jpg) |
| `0x042389` | ghostgate, tower of dawn lower level | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_beds/145-156.jpg) |
| `0x042287` | ghostgate, tower of dusk | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_beds/145-156.jpg) |
| `0x0424dd` | ghostgate, tower of dusk lower level | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_beds/145-156.jpg) |
| `0x01bb23` | gnaar mok, anglalos's shack | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_beds/145-156.jpg) |
| `0x01bb47` | gnaar mok, caryarel's shack | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_beds/145-156.jpg) |
| `0x01b9e6` | gnaar mok, druegh-jigger's rest | OCCLUDED | [панель 12](furniture_visual_2026_11_09/clipping_beds/145-156.jpg) |
| `0x01b9e7` | gnaar mok, druegh-jigger's rest | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_beds/157-168.jpg) |
| `0x01bb6d` | gnaar mok, jerian dolbanitte's shack | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_beds/157-168.jpg) |
| `0x01baf9` | gnaar mok, nadene rotheran's shack | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_beds/157-168.jpg) |
| `0x01bafb` | gnaar mok, nadene rotheran's shack | OCCLUDED | [панель 4](furniture_visual_2026_11_09/clipping_beds/157-168.jpg) |
| `0x01bb95` | gnaar mok, rostlogi's shack | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_beds/157-168.jpg) |
| `0x0060f1` | gnisis, abelmawia hut | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_beds/157-168.jpg) |
| `0x006136` | gnisis, almu cave dwelling | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_beds/157-168.jpg) |
| `0x00842e` | gnisis, arvs-drelen | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_beds/157-168.jpg) |
| `0x00842f` | gnisis, arvs-drelen | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_beds/157-168.jpg) |
| `0x008430` | gnisis, arvs-drelen | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_beds/157-168.jpg) |
| `0x008432` | gnisis, arvs-drelen | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_beds/157-168.jpg) |
| `0x008433` | gnisis, arvs-drelen | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_beds/157-168.jpg) |
| `0x008434` | gnisis, arvs-drelen | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_beds/169-180.jpg) |
| `0x008435` | gnisis, arvs-drelen | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_beds/169-180.jpg) |
| `0x0094a3` | gnisis, arvs-drelen | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_beds/169-180.jpg) |
| `0x04c8bd` | gnisis, barracks | OCCLUDED | [панель 4](furniture_visual_2026_11_09/clipping_beds/169-180.jpg) |
| `0x04c8be` | gnisis, barracks | OCCLUDED | [панель 5](furniture_visual_2026_11_09/clipping_beds/169-180.jpg) |
| `0x04c8bf` | gnisis, barracks | OCCLUDED | [панель 6](furniture_visual_2026_11_09/clipping_beds/169-180.jpg) |
| `0x04c8c0` | gnisis, barracks | OCCLUDED | [панель 7](furniture_visual_2026_11_09/clipping_beds/169-180.jpg) |
| `0x00817a` | gnisis, dinadad hut | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_beds/169-180.jpg) |
| `0x009509` | gnisis, lasamsi cave dwelling | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_beds/169-180.jpg) |
| `0x064de6` | gnisis, lower eggmine | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_beds/169-180.jpg) |
| `0x00823c` | gnisis, madach tradehouse | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_beds/169-180.jpg) |
| `0x008263` | gnisis, madach tradehouse | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_beds/169-180.jpg) |
| `0x00bc34` | gnisis, man-llu hut | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_beds/181-192.jpg) |
| `0x0081ba` | gnisis, mantiti cave dwelling | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_beds/181-192.jpg) |
| `0x0081bb` | gnisis, mantiti cave dwelling | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_beds/181-192.jpg) |
| `0x008396` | gnisis, shishara hut | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_beds/181-192.jpg) |
| `0x0083dd` | gnisis, tansumiran cave dwelling | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_beds/181-192.jpg) |
| `0x00841e` | gnisis, temple | OCCLUDED | [панель 6](furniture_visual_2026_11_09/clipping_beds/181-192.jpg) |
| `0x00841f` | gnisis, temple | OCCLUDED | [панель 7](furniture_visual_2026_11_09/clipping_beds/181-192.jpg) |
| `0x00818c` | gnisis, vabdas hut | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_beds/181-192.jpg) |
| `0x00bcad` | gnisis, vabdas hut | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_beds/181-192.jpg) |
| `0x008150` | gnisis, yahaz hut | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_beds/181-192.jpg) |
| `0x049118` | grytewake, upper level | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_beds/181-192.jpg) |
| `0x049119` | grytewake, upper level | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_beds/181-192.jpg) |
| `0x04911a` | grytewake, upper level | OCCLUDED | [панель 1](furniture_visual_2026_11_09/clipping_beds/193-204.jpg) |
| `0x04911b` | grytewake, upper level | OCCLUDED | [панель 2](furniture_visual_2026_11_09/clipping_beds/193-204.jpg) |
| `0x01d06a` | hla oad, relien rirne's house | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_beds/193-204.jpg) |
| `0x01d0dc` | hla oad, shurkul gro-sharga's house | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_beds/193-204.jpg) |
| `0x007494` | hlormaren, dome | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_beds/193-204.jpg) |
| `0x007496` | hlormaren, dome | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_beds/193-204.jpg) |
| `0x007497` | hlormaren, dome | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_beds/193-204.jpg) |
| `0x0073a2` | hlormaren, keep, bottom level | OCCLUDED | [панель 8](furniture_visual_2026_11_09/clipping_beds/193-204.jpg) |
| `0x0073f0` | hlormaren, keep, bottom level | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_beds/193-204.jpg) |
| `0x005f22` | hlormaren, keep, top level | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_beds/193-204.jpg) |
| `0x005f3b` | hlormaren, keep, top level | OCCLUDED | [панель 11](furniture_visual_2026_11_09/clipping_beds/193-204.jpg) |
| `0x007384` | hlormaren, keep, top level | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_beds/193-204.jpg) |
| `0x007385` | hlormaren, keep, top level | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_beds/205-216.jpg) |
| `0x007dba` | hlormaren, underground | OCCLUDED | [панель 2](furniture_visual_2026_11_09/clipping_beds/205-216.jpg) |
| `0x073763` | holamayan monastery | OCCLUDED | [панель 3](furniture_visual_2026_11_09/clipping_beds/205-216.jpg) |
| `0x01c902` | ibar-dad | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_beds/205-216.jpg) |
| `0x0247b7` | ihinipalit, shrine | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_beds/205-216.jpg) |
| `0x066db7` | imperial prison ship | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_beds/205-216.jpg) |
| `0x066db8` | imperial prison ship | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_beds/205-216.jpg) |
| `0x066db9` | imperial prison ship | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_beds/205-216.jpg) |
| `0x066dba` | imperial prison ship | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_beds/205-216.jpg) |
| `0x066e21` | imperial prison ship | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_beds/205-216.jpg) |
| `0x066e25` | imperial prison ship | OCCLUDED | [панель 11](furniture_visual_2026_11_09/clipping_beds/205-216.jpg) |
| `0x066e28` | imperial prison ship | OCCLUDED | [панель 12](furniture_visual_2026_11_09/clipping_beds/205-216.jpg) |
| `0x066e5d` | imperial prison ship | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_beds/217-228.jpg) |
| `0x066e61` | imperial prison ship | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_beds/217-228.jpg) |
| `0x066e63` | imperial prison ship | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_beds/217-228.jpg) |
| `0x0429ee` | indarys manor | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_beds/217-228.jpg) |
| `0x0429ef` | indarys manor | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_beds/217-228.jpg) |
| `0x0429f0` | indarys manor | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_beds/217-228.jpg) |
| `0x0429f1` | indarys manor | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_beds/217-228.jpg) |
| `0x042b23` | indarys manor, berendas' house | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_beds/217-228.jpg) |
| `0x042ba8` | indarys manor, manor services | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_beds/217-228.jpg) |
| `0x042c13` | indarys manor, manor services | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_beds/217-228.jpg) |
| `0x0429ac` | indarys manor, raram's house | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_beds/217-228.jpg) |
| `0x043200` | kaushtababi camp, adibael's yurt | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_beds/217-228.jpg) |
| `0x018dc9` | khuul, aldi's shack | OCCLUDED | [панель 1](furniture_visual_2026_11_09/clipping_beds/229-240.jpg) |
| `0x018d8e` | khuul, brurid's shack | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_beds/229-240.jpg) |
| `0x018d8f` | khuul, brurid's shack | OCCLUDED | [панель 3](furniture_visual_2026_11_09/clipping_beds/229-240.jpg) |
| `0x018e1c` | khuul, endris dilmyn's shack | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_beds/229-240.jpg) |
| `0x018d66` | khuul, helga's shack | OCCLUDED | [панель 5](furniture_visual_2026_11_09/clipping_beds/229-240.jpg) |
| `0x018e3b` | khuul, miron garer's shack | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_beds/229-240.jpg) |
| `0x018e74` | khuul, nelmyne andules's shack | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_beds/229-240.jpg) |
| `0x018e9e` | khuul, rivame samandas's shack | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_beds/229-240.jpg) |
| `0x018ded` | khuul, svadstar's shack | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_beds/229-240.jpg) |
| `0x018ed4` | khuul, thongar's tradehouse | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_beds/229-240.jpg) |
| `0x049bb9` | kudanat | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_beds/229-240.jpg) |
| `0x050571` | kumarahaz | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_beds/229-240.jpg) |
| `0x0505a6` | kumarahaz | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_beds/241-252.jpg) |
| `0x050629` | kunirai | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_beds/241-252.jpg) |
| `0x050638` | kunirai | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_beds/241-252.jpg) |
| `0x064619` | kunirai | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_beds/241-252.jpg) |
| `0x064661` | kunirai | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_beds/241-252.jpg) |
| `0x05812f` | maar gan, andus tradehouse | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_beds/241-252.jpg) |
| `0x0347b4` | maar gan, assi serimilk's hut | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_beds/241-252.jpg) |
| `0x034608` | maar gan, assirari zama-rasour's hut | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_beds/241-252.jpg) |
| `0x03913a` | maar gan, guard tower 1 | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_beds/241-252.jpg) |
| `0x03913b` | maar gan, guard tower 1 | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_beds/241-252.jpg) |
| `0x039156` | maar gan, guard tower 2 | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_beds/241-252.jpg) |
| `0x039157` | maar gan, guard tower 2 | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_beds/241-252.jpg) |
| `0x03917a` | maar gan, guard tower 3 | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_beds/253-264.jpg) |
| `0x034733` | maar gan, kind erushara's hut | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_beds/253-264.jpg) |
| `0x0346a2` | maar gan, mabrelle geles's hut | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_beds/253-264.jpg) |
| `0x038fa7` | maar gan, outpost | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_beds/253-264.jpg) |
| `0x03909e` | maar gan, shrine | OCCLUDED | [панель 5](furniture_visual_2026_11_09/clipping_beds/253-264.jpg) |
| `0x03909f` | maar gan, shrine | OCCLUDED | [панель 6](furniture_visual_2026_11_09/clipping_beds/253-264.jpg) |
| `0x0345a0` | maar gan, tashpi ashibael's hut | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_beds/253-264.jpg) |
| `0x03461e` | maar gan, yeherradad's hut | OCCLUDED | [панель 8](furniture_visual_2026_11_09/clipping_beds/253-264.jpg) |
| `0x04a00c` | maba-ilu | OCCLUDED | [панель 9](furniture_visual_2026_11_09/clipping_beds/253-264.jpg) |
| `0x011f79` | mababi | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_beds/253-264.jpg) |
| `0x04d4fc` | mallapi | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_beds/253-264.jpg) |
| `0x04febe` | mannammu | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_beds/253-264.jpg) |
| `0x04feca` | mannammu | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_beds/265-276.jpg) |
| `0x04ff08` | mannammu | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_beds/265-276.jpg) |
| `0x04ff09` | mannammu | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_beds/265-276.jpg) |
| `0x018531` | marandus, dome | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_beds/265-276.jpg) |
| `0x01841d` | marandus, lower level | OCCLUDED | [панель 5](furniture_visual_2026_11_09/clipping_beds/265-276.jpg) |
| `0x01841f` | marandus, lower level | OCCLUDED | [панель 6](furniture_visual_2026_11_09/clipping_beds/265-276.jpg) |
| `0x018465` | marandus, lower level | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_beds/265-276.jpg) |
| `0x018466` | marandus, lower level | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_beds/265-276.jpg) |
| `0x0184a3` | marandus, lower level | OCCLUDED | [панель 9](furniture_visual_2026_11_09/clipping_beds/265-276.jpg) |
| `0x0185a2` | marandus, upper level | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_beds/265-276.jpg) |
| `0x018690` | marandus, upper level | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_beds/265-276.jpg) |
| `0x043151` | massahanud camp, sargon's yurt | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_beds/265-276.jpg) |
| `0x0163ba` | masseranit | OCCLUDED | [панель 1](furniture_visual_2026_11_09/clipping_beds/277-288.jpg) |
| `0x0163c0` | masseranit | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_beds/277-288.jpg) |
| `0x0163c1` | masseranit | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_beds/277-288.jpg) |
| `0x0163c2` | masseranit | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_beds/277-288.jpg) |
| `0x01afed` | mat | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_beds/277-288.jpg) |
| `0x050745` | mat | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_beds/277-288.jpg) |
| `0x05075f` | mat | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_beds/277-288.jpg) |
| `0x050760` | mat | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_beds/277-288.jpg) |
| `0x012e03` | mawia | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_beds/277-288.jpg) |
| `0x050381` | milk | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_beds/277-288.jpg) |
| `0x050390` | milk | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_beds/277-288.jpg) |
| `0x00b155` | minabi | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_beds/277-288.jpg) |
| `0x055aa7` | minabi, bandit lair | OCCLUDED | [панель 1](furniture_visual_2026_11_09/clipping_beds/289-300.jpg) |
| `0x055aa8` | minabi, bandit lair | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_beds/289-300.jpg) |
| `0x055aa9` | minabi, bandit lair | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_beds/289-300.jpg) |
| `0x055aaa` | minabi, bandit lair | OCCLUDED | [панель 4](furniture_visual_2026_11_09/clipping_beds/289-300.jpg) |
| `0x055aab` | minabi, bandit lair | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_beds/289-300.jpg) |
| `0x055ab2` | minabi, bandit lair | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_beds/289-300.jpg) |
| `0x05da3d` | ministry of truth, holding cells | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_beds/289-300.jpg) |
| `0x03ba64` | molag mar, armigers stronghold | OCCLUDED | [панель 8](furniture_visual_2026_11_09/clipping_beds/289-300.jpg) |
| `0x03ba65` | molag mar, armigers stronghold | OCCLUDED | [панель 9](furniture_visual_2026_11_09/clipping_beds/289-300.jpg) |
| `0x03ba6a` | molag mar, armigers stronghold | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_beds/289-300.jpg) |
| `0x03926c` | molag mar, redoran stronghold | OCCLUDED | [панель 11](furniture_visual_2026_11_09/clipping_beds/289-300.jpg) |
| `0x03926d` | molag mar, redoran stronghold | OCCLUDED | [панель 12](furniture_visual_2026_11_09/clipping_beds/289-300.jpg) |
| `0x0391cb` | molag mar, st. veloth's hostel | OCCLUDED | [панель 1](furniture_visual_2026_11_09/clipping_beds/301-312.jpg) |
| `0x0391cc` | molag mar, st. veloth's hostel | OCCLUDED | [панель 2](furniture_visual_2026_11_09/clipping_beds/301-312.jpg) |
| `0x03b9b1` | molag mar, temple | OCCLUDED | [панель 3](furniture_visual_2026_11_09/clipping_beds/301-312.jpg) |
| `0x03b9b2` | molag mar, temple | OCCLUDED | [панель 4](furniture_visual_2026_11_09/clipping_beds/301-312.jpg) |
| `0x03bb23` | molag mar, the pilgrim's rest | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_beds/301-312.jpg) |
| `0x03bb27` | molag mar, the pilgrim's rest | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_beds/301-312.jpg) |
| `0x04d660` | nallit | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_beds/301-312.jpg) |
| `0x0500f9` | nammu | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_beds/301-312.jpg) |
| `0x02f243` | nchuleftingth, upper levels | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_beds/301-312.jpg) |
| `0x02f244` | nchuleftingth, upper levels | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_beds/301-312.jpg) |
| `0x054b60` | nilera's farmhouse | OCCLUDED | [панель 11](furniture_visual_2026_11_09/clipping_beds/301-312.jpg) |
| `0x063c9d` | nissintu | OCCLUDED | [панель 12](furniture_visual_2026_11_09/clipping_beds/301-312.jpg) |
| `0x063cb0` | nissintu | OCCLUDED | [панель 1](furniture_visual_2026_11_09/clipping_beds/313-324.jpg) |
| `0x016e3c` | nund | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_beds/313-324.jpg) |
| `0x04d615` | odaishah | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_beds/313-324.jpg) |
| `0x04d616` | odaishah | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_beds/313-324.jpg) |
| `0x01767d` | odibaal | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_beds/313-324.jpg) |
| `0x0176b9` | odibaal | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_beds/313-324.jpg) |
| `0x0504a6` | odibaal | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_beds/313-324.jpg) |
| `0x0504e2` | odibaal | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_beds/313-324.jpg) |
| `0x01ac97` | odirnamat | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_beds/313-324.jpg) |
| `0x01ac98` | odirnamat | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_beds/313-324.jpg) |
| `0x01ac99` | odirnamat | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_beds/313-324.jpg) |
| `0x012049` | odirniran | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_beds/313-324.jpg) |
| `0x01204a` | odirniran | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_beds/325-336.jpg) |
| `0x01204b` | odirniran | OCCLUDED | [панель 2](furniture_visual_2026_11_09/clipping_beds/325-336.jpg) |
| `0x013e57` | odirniran | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_beds/325-336.jpg) |
| `0x01b88a` | odirniran, tower | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_beds/325-336.jpg) |
| `0x01b88b` | odirniran, tower | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_beds/325-336.jpg) |
| `0x074ed0` | odirniran, tower | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_beds/325-336.jpg) |
| `0x073228` | palansour | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_beds/325-336.jpg) |
| `0x073243` | palansour | OCCLUDED | [панель 8](furniture_visual_2026_11_09/clipping_beds/325-336.jpg) |
| `0x04997e` | panat | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_beds/325-336.jpg) |
| `0x049981` | panat | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_beds/325-336.jpg) |
| `0x049984` | panat | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_beds/325-336.jpg) |
| `0x049987` | panat | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_beds/325-336.jpg) |
| `0x04998a` | panat | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_beds/337-348.jpg) |
| `0x0057f7` | pelagiad, adanja's house | OCCLUDED | [панель 2](furniture_visual_2026_11_09/clipping_beds/337-348.jpg) |
| `0x0057c3` | pelagiad, halfway tavern | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_beds/337-348.jpg) |
| `0x059d92` | pelagiad, halfway tavern | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_beds/337-348.jpg) |
| `0x006181` | pelagiad, junal-lei's house | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_beds/337-348.jpg) |
| `0x005990` | pelagiad, south wall | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_beds/337-348.jpg) |
| `0x005992` | pelagiad, south wall | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_beds/337-348.jpg) |
| `0x00b9b7` | pelagiad, uulernil : armorer | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_beds/337-348.jpg) |
| `0x062167` | pinsun | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_beds/337-348.jpg) |
| `0x062168` | pinsun | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_beds/337-348.jpg) |
| `0x062197` | pinsun | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_beds/337-348.jpg) |
| `0x049d8f` | pulk | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_beds/337-348.jpg) |
| `0x049d9c` | pulk | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_beds/349-360.jpg) |
| `0x04a192` | punabi | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_beds/349-360.jpg) |
| `0x0646ea` | punammu | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_beds/349-360.jpg) |
| `0x0468f3` | rayna drolan's shack | OCCLUDED | [панель 4](furniture_visual_2026_11_09/clipping_beds/349-360.jpg) |
| `0x042735` | rethan manor | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_beds/349-360.jpg) |
| `0x05a014` | rethan manor, gols' house | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_beds/349-360.jpg) |
| `0x01f47c` | rotheran, arena | OCCLUDED | [панель 7](furniture_visual_2026_11_09/clipping_beds/349-360.jpg) |
| `0x01f3e6` | rotheran, communal hut | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_beds/349-360.jpg) |
| `0x01f416` | rotheran, communal hut | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_beds/349-360.jpg) |
| `0x01f417` | rotheran, communal hut | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_beds/349-360.jpg) |
| `0x012f5b` | sadrith mora, anis seloth: alchemist | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_beds/349-360.jpg) |
| `0x012f95` | sadrith mora, balen vendu: monk | OCCLUDED | [панель 12](furniture_visual_2026_11_09/clipping_beds/349-360.jpg) |
| `0x050993` | sadrith mora, gateway inn | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_beds/361-372.jpg) |
| `0x050d87` | sadrith mora, gateway inn: south wing | OCCLUDED | [панель 2](furniture_visual_2026_11_09/clipping_beds/361-372.jpg) |
| `0x050ddb` | sadrith mora, gateway inn: west wing | OCCLUDED | [панель 3](furniture_visual_2026_11_09/clipping_beds/361-372.jpg) |
| `0x012d98` | sadrith mora, hleras gidren's house | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_beds/361-372.jpg) |
| `0x013247` | sadrith mora, llaalam madalas: mage | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_beds/361-372.jpg) |
| `0x013201` | sadrith mora, madran ulvel's house | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_beds/361-372.jpg) |
| `0x013117` | sadrith mora, meluria seleth's house | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_beds/361-372.jpg) |
| `0x012d1e` | sadrith mora, milara vedran's house | OCCLUDED | [панель 8](furniture_visual_2026_11_09/clipping_beds/361-372.jpg) |
| `0x014e4f` | sadrith mora, morag tong guild | OCCLUDED | [панель 9](furniture_visual_2026_11_09/clipping_beds/361-372.jpg) |
| `0x015025` | sadrith mora, nevrila areloth's house | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_beds/361-372.jpg) |
| `0x04d06d` | sadrith mora, pierlette rostorard: apothecary | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_beds/361-372.jpg) |
| `0x012d59` | sadrith mora, rolis garvon's house | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_beds/361-372.jpg) |
| `0x042e86` | sadrith mora, tel naga general quarters | OCCLUDED | [панель 1](furniture_visual_2026_11_09/clipping_beds/373-384.jpg) |
| `0x042e8a` | sadrith mora, tel naga general quarters | OCCLUDED | [панель 2](furniture_visual_2026_11_09/clipping_beds/373-384.jpg) |
| `0x042e8b` | sadrith mora, tel naga general quarters | OCCLUDED | [панель 3](furniture_visual_2026_11_09/clipping_beds/373-384.jpg) |
| `0x042e8f` | sadrith mora, tel naga general quarters | OCCLUDED | [панель 4](furniture_visual_2026_11_09/clipping_beds/373-384.jpg) |
| `0x042e91` | sadrith mora, tel naga general quarters | OCCLUDED | [панель 5](furniture_visual_2026_11_09/clipping_beds/373-384.jpg) |
| `0x042ded` | sadrith mora, tel naga upper tower | OCCLUDED | [панель 6](furniture_visual_2026_11_09/clipping_beds/373-384.jpg) |
| `0x012f27` | sadrith mora, thervul serethi: healer | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_beds/373-384.jpg) |
| `0x05a06d` | sadrith mora, trendrus dral's house | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_beds/373-384.jpg) |
| `0x0131df` | sadrith mora, urtisa romayn's house | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_beds/373-384.jpg) |
| `0x012ee5` | sadrith mora, urtiso faryon: sorcerer | OCCLUDED | [панель 10](furniture_visual_2026_11_09/clipping_beds/373-384.jpg) |
| `0x013187` | sadrith mora, volmyni dral's house | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_beds/373-384.jpg) |
| `0x0750e0` | sadrith mora, wolverine hall: fighter's guild | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_beds/373-384.jpg) |
| `0x0750e1` | sadrith mora, wolverine hall: fighter's guild | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_beds/385-396.jpg) |
| `0x0750e2` | sadrith mora, wolverine hall: fighter's guild | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_beds/385-396.jpg) |
| `0x0506a4` | sanabi | OCCLUDED | [панель 3](furniture_visual_2026_11_09/clipping_beds/385-396.jpg) |
| `0x0506ac` | sanabi | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_beds/385-396.jpg) |
| `0x012783` | sanni | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_beds/385-396.jpg) |
| `0x014c37` | sanni | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_beds/385-396.jpg) |
| `0x014c38` | sanni | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_beds/385-396.jpg) |
| `0x049a45` | saturan | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_beds/385-396.jpg) |
| `0x062253` | saturan | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_beds/385-396.jpg) |
| `0x01d46c` | seyda neen, erene llenim's shack | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_beds/385-396.jpg) |
| `0x01d42d` | seyda neen, foryn gilnith's shack | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_beds/385-396.jpg) |
| `0x04e84f` | seyda neen, indrele rathryon's shack | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_beds/385-396.jpg) |
| `0x04ea88` | seyda neen, terurise girvayne's house | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_beds/397-408.jpg) |
| `0x0594b5` | sha-adnius | OCCLUDED | [панель 2](furniture_visual_2026_11_09/clipping_beds/397-408.jpg) |
| `0x0594bc` | sha-adnius | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_beds/397-408.jpg) |
| `0x04a0e0` | shal | OCCLUDED | [панель 4](furniture_visual_2026_11_09/clipping_beds/397-408.jpg) |
| `0x0507d8` | shallit | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_beds/397-408.jpg) |
| `0x0507e8` | shallit | OCCLUDED | [панель 6](furniture_visual_2026_11_09/clipping_beds/397-408.jpg) |
| `0x0507ed` | shallit | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_beds/397-408.jpg) |
| `0x06473f` | shallit | OCCLUDED | [панель 8](furniture_visual_2026_11_09/clipping_beds/397-408.jpg) |
| `0x013fb5` | shara | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_beds/397-408.jpg) |
| `0x0122eb` | shishi | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_beds/397-408.jpg) |
| `0x049cb7` | shushan | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_beds/397-408.jpg) |
| `0x049cc9` | shushan | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_beds/397-408.jpg) |
| `0x049ccc` | shushan | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_beds/409-420.jpg) |
| `0x048416` | sjorvar horse-mouth's house | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_beds/409-420.jpg) |
| `0x02d181` | small farmhouse | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_beds/409-420.jpg) |
| `0x04c7f6` | strange shipwreck, cabin | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_beds/409-420.jpg) |
| `0x062304` | sud | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_beds/409-420.jpg) |
| `0x011e53` | sulipund | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_beds/409-420.jpg) |
| `0x011e72` | sulipund | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_beds/409-420.jpg) |
| `0x055cc2` | suran, goldyn belaram: pawnbroker | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_beds/409-420.jpg) |
| `0x055cec` | suran, guard tower | OCCLUDED | [панель 9](furniture_visual_2026_11_09/clipping_beds/409-420.jpg) |
| `0x055d62` | suran, ibarnadad assirnarari: apothecary | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_beds/409-420.jpg) |
| `0x040613` | suran, suran slave market | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_beds/409-420.jpg) |
| `0x03caa6` | suran, suran temple | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_beds/409-420.jpg) |
| `0x057139` | tel aruhn, ferele athram: trader | OCCLUDED | [панель 1](furniture_visual_2026_11_09/clipping_beds/421-432.jpg) |
| `0x057383` | tel branora, evos goran's house | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_beds/421-432.jpg) |
| `0x02e78c` | tel branora, fadase selvayn: trader | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_beds/421-432.jpg) |
| `0x02e89b` | tel branora, fedar davus's house | OCCLUDED | [панель 4](furniture_visual_2026_11_09/clipping_beds/421-432.jpg) |
| `0x02e90b` | tel branora, giron manas's shack | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_beds/421-432.jpg) |
| `0x02e88b` | tel branora, manos vavyn's house | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_beds/421-432.jpg) |
| `0x02e6ab` | tel branora, sethan's tradehouse | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_beds/421-432.jpg) |
| `0x02e717` | tel branora, sethan's tradehouse | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_beds/421-432.jpg) |
| `0x057553` | tel branora, tower guardpost | OCCLUDED | [панель 9](furniture_visual_2026_11_09/clipping_beds/421-432.jpg) |
| `0x0583ac` | tel mora, elegnan: clothier | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_beds/421-432.jpg) |
| `0x058411` | tel mora, jolda: apothecary | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_beds/421-432.jpg) |
| `0x058473` | tel mora, kirsty's house | OCCLUDED | [панель 12](furniture_visual_2026_11_09/clipping_beds/421-432.jpg) |
| `0x0584c4` | tel mora, liette's house | OCCLUDED | [панель 1](furniture_visual_2026_11_09/clipping_beds/433-444.jpg) |
| `0x05850e` | tel mora, lower tower | OCCLUDED | [панель 2](furniture_visual_2026_11_09/clipping_beds/433-444.jpg) |
| `0x058591` | tel mora, nona's house | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_beds/433-444.jpg) |
| `0x0586f5` | tel mora, tower services | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_beds/433-444.jpg) |
| `0x058732` | tel mora, upper tower | OCCLUDED | [панель 5](furniture_visual_2026_11_09/clipping_beds/433-444.jpg) |
| `0x058733` | tel mora, upper tower | OCCLUDED | [панель 6](furniture_visual_2026_11_09/clipping_beds/433-444.jpg) |
| `0x058734` | tel mora, upper tower | OCCLUDED | [панель 7](furniture_visual_2026_11_09/clipping_beds/433-444.jpg) |
| `0x058735` | tel mora, upper tower | OCCLUDED | [панель 8](furniture_visual_2026_11_09/clipping_beds/433-444.jpg) |
| `0x076134` | tel uvirith, arelas' house | OCCLUDED | [панель 9](furniture_visual_2026_11_09/clipping_beds/433-444.jpg) |
| `0x07618f` | tel uvirith, menas' house | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_beds/433-444.jpg) |
| `0x04378f` | tel uvirith, seleth's house | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_beds/433-444.jpg) |
| `0x052ccb` | tel uvirith, tower lower | CONTACT_UNCONFIRMED | [панель 12](furniture_visual_2026_11_09/clipping_beds/433-444.jpg) |
| `0x044b4a` | tel vos, aryon's chambers | OCCLUDED | [панель 1](furniture_visual_2026_11_09/clipping_beds/445-456.jpg) |
| `0x056ca5` | tel vos, barracks and armory | OCCLUDED | [панель 2](furniture_visual_2026_11_09/clipping_beds/445-456.jpg) |
| `0x056ca6` | tel vos, barracks and armory | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_beds/445-456.jpg) |
| `0x04c666` | tel vos, services tower | OCCLUDED | [панель 4](furniture_visual_2026_11_09/clipping_beds/445-456.jpg) |
| `0x04c679` | tel vos, services tower | OCCLUDED | [панель 5](furniture_visual_2026_11_09/clipping_beds/445-456.jpg) |
| `0x05079e` | tin-ahhe | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_beds/445-456.jpg) |
| `0x05a79e` | tower of tel fyr, hall of fyr | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_beds/445-456.jpg) |
| `0x063baa` | tusenend, shrine | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_beds/445-456.jpg) |
| `0x02f6da` | ules manor, slave shack | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_beds/445-456.jpg) |
| `0x02f6dc` | ules manor, slave shack | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_beds/445-456.jpg) |
| `0x0546f2` | ules manor, slavemaster's shack | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_beds/445-456.jpg) |
| `0x048d3d` | ulummusa | OCCLUDED | [панель 12](furniture_visual_2026_11_09/clipping_beds/445-456.jpg) |
| `0x048d4a` | ulummusa | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_beds/457-468.jpg) |
| `0x01cf3e` | valenvaryon, durz's hut | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_beds/457-468.jpg) |
| `0x01cf82` | valenvaryon, lambug's hut | OCCLUDED | [панель 3](furniture_visual_2026_11_09/clipping_beds/457-468.jpg) |
| `0x01cece` | valenvaryon, lurog's hut | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_beds/457-468.jpg) |
| `0x03d24b` | vas, tower | VISIBLE_INTERSECTION | [панель 5](furniture_visual_2026_11_09/clipping_beds/457-468.jpg) |
| `0x03559f` | vivec, andilu drothan: alchemist | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_beds/457-468.jpg) |
| `0x03b3df` | vivec, arena fighters quarters | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_beds/457-468.jpg) |
| `0x03b2d4` | vivec, arena hidden area | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_beds/457-468.jpg) |
| `0x0311dc` | vivec, curio manor | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_beds/457-468.jpg) |
| `0x02de0e` | vivec, dralor manor | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_beds/457-468.jpg) |
| `0x031533` | vivec, elven nations cornerclub | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_beds/457-468.jpg) |
| `0x034932` | vivec, guild of fighters | OCCLUDED | [панель 12](furniture_visual_2026_11_09/clipping_beds/457-468.jpg) |
| `0x03493f` | vivec, guild of fighters | OCCLUDED | [панель 1](furniture_visual_2026_11_09/clipping_beds/469-480.jpg) |
| `0x034940` | vivec, guild of fighters | OCCLUDED | [панель 2](furniture_visual_2026_11_09/clipping_beds/469-480.jpg) |
| `0x034941` | vivec, guild of fighters | OCCLUDED | [панель 3](furniture_visual_2026_11_09/clipping_beds/469-480.jpg) |
| `0x034942` | vivec, guild of fighters | OCCLUDED | [панель 4](furniture_visual_2026_11_09/clipping_beds/469-480.jpg) |
| `0x03484a` | vivec, guild of mages | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_beds/469-480.jpg) |
| `0x0348c9` | vivec, guild of mages | CONTACT_UNCONFIRMED | [панель 6](furniture_visual_2026_11_09/clipping_beds/469-480.jpg) |
| `0x0348da` | vivec, guild of mages | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_beds/469-480.jpg) |
| `0x0520fe` | vivec, hlaalu ancestral vaults | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_beds/469-480.jpg) |
| `0x0520ff` | vivec, hlaalu ancestral vaults | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_beds/469-480.jpg) |
| `0x052100` | vivec, hlaalu ancestral vaults | CONTACT_UNCONFIRMED | [панель 10](furniture_visual_2026_11_09/clipping_beds/469-480.jpg) |
| `0x052101` | vivec, hlaalu ancestral vaults | VISIBLE_INTERSECTION | [панель 11](furniture_visual_2026_11_09/clipping_beds/469-480.jpg) |
| `0x0316a2` | vivec, hlaalu general goods | OCCLUDED | [панель 12](furniture_visual_2026_11_09/clipping_beds/469-480.jpg) |
| `0x0356e1` | vivec, j'rasha: healer | CONTACT_UNCONFIRMED | [панель 1](furniture_visual_2026_11_09/clipping_beds/481-492.jpg) |
| `0x035099` | vivec, ordinator barracks | VISIBLE_INTERSECTION | [панель 2](furniture_visual_2026_11_09/clipping_beds/481-492.jpg) |
| `0x0350a0` | vivec, ordinator barracks | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_beds/481-492.jpg) |
| `0x0616d5` | vivec, ralen tilvur: smith | VISIBLE_INTERSECTION | [панель 4](furniture_visual_2026_11_09/clipping_beds/481-492.jpg) |
| `0x02e341` | vivec, redoran scout & drillmaster | OCCLUDED | [панель 5](furniture_visual_2026_11_09/clipping_beds/481-492.jpg) |
| `0x02e342` | vivec, redoran scout & drillmaster | OCCLUDED | [панель 6](furniture_visual_2026_11_09/clipping_beds/481-492.jpg) |
| `0x02dee7` | vivec, saren manor | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_beds/481-492.jpg) |
| `0x02deee` | vivec, saren manor | CONTACT_UNCONFIRMED | [панель 8](furniture_visual_2026_11_09/clipping_beds/481-492.jpg) |
| `0x04191f` | vivec, simine fralinie: bookseller | VISIBLE_INTERSECTION | [панель 9](furniture_visual_2026_11_09/clipping_beds/481-492.jpg) |
| `0x026e52` | vivec, st. delyn canal south-one | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_beds/481-492.jpg) |
| `0x02c1ba` | vivec, st. delyn potter's hall | OCCLUDED | [панель 11](furniture_visual_2026_11_09/clipping_beds/481-492.jpg) |
| `0x0677e9` | vivec, st. delyn underworks | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_beds/481-492.jpg) |
| `0x027026` | vivec, st. olms canal north-two | OCCLUDED | [панель 1](furniture_visual_2026_11_09/clipping_beds/493-504.jpg) |
| `0x0270d8` | vivec, st. olms canal south-two | OCCLUDED | [панель 2](furniture_visual_2026_11_09/clipping_beds/493-504.jpg) |
| `0x02c72f` | vivec, st. olms haunted manor | VISIBLE_INTERSECTION | [панель 3](furniture_visual_2026_11_09/clipping_beds/493-504.jpg) |
| `0x02c78b` | vivec, st. olms temple | OCCLUDED | [панель 4](furniture_visual_2026_11_09/clipping_beds/493-504.jpg) |
| `0x0349ea` | vivec, st. olms yngling manor | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_beds/493-504.jpg) |
| `0x031e73` | vivec, telvanni apothecary | VISIBLE_INTERSECTION | [панель 6](furniture_visual_2026_11_09/clipping_beds/493-504.jpg) |
| `0x03f694` | vivec, telvanni canalworks | OCCLUDED | [панель 7](furniture_visual_2026_11_09/clipping_beds/493-504.jpg) |
| `0x03f697` | vivec, telvanni canalworks | OCCLUDED | [панель 8](furniture_visual_2026_11_09/clipping_beds/493-504.jpg) |
| `0x03f69c` | vivec, telvanni canalworks | OCCLUDED | [панель 9](furniture_visual_2026_11_09/clipping_beds/493-504.jpg) |
| `0x03f69f` | vivec, telvanni canalworks | OCCLUDED | [панель 10](furniture_visual_2026_11_09/clipping_beds/493-504.jpg) |
| `0x03f6a0` | vivec, telvanni canalworks | OCCLUDED | [панель 11](furniture_visual_2026_11_09/clipping_beds/493-504.jpg) |
| `0x03f6a3` | vivec, telvanni canalworks | OCCLUDED | [панель 12](furniture_visual_2026_11_09/clipping_beds/493-504.jpg) |
| `0x0318d2` | vivec, telvanni tower | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_beds/505-516.jpg) |
| `0x031d4e` | vivec, temporary telvanni housing | OCCLUDED | [панель 2](furniture_visual_2026_11_09/clipping_beds/505-516.jpg) |
| `0x031d4f` | vivec, temporary telvanni housing | OCCLUDED | [панель 3](furniture_visual_2026_11_09/clipping_beds/505-516.jpg) |
| `0x031d51` | vivec, temporary telvanni housing | OCCLUDED | [панель 4](furniture_visual_2026_11_09/clipping_beds/505-516.jpg) |
| `0x031d52` | vivec, temporary telvanni housing | OCCLUDED | [панель 5](furniture_visual_2026_11_09/clipping_beds/505-516.jpg) |
| `0x02c335` | vivec, the abbey of st. delyn the wise | OCCLUDED | [панель 6](furniture_visual_2026_11_09/clipping_beds/505-516.jpg) |
| `0x02c336` | vivec, the abbey of st. delyn the wise | VISIBLE_INTERSECTION | [панель 7](furniture_visual_2026_11_09/clipping_beds/505-516.jpg) |
| `0x030d26` | vos, fanisea irano's farmhouse | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_beds/505-516.jpg) |
| `0x030cd5` | vos, mandyn ralas's farmhouse | CONTACT_UNCONFIRMED | [панель 9](furniture_visual_2026_11_09/clipping_beds/505-516.jpg) |
| `0x030bad` | vos, menus felas's farmhouse | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_beds/505-516.jpg) |
| `0x030b55` | vos, thilse aralas's farmhouse | OCCLUDED | [панель 11](furniture_visual_2026_11_09/clipping_beds/505-516.jpg) |
| `0x030d99` | vos, ulvil llothas's farmhouse | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_beds/505-516.jpg) |
| `0x030ede` | vos, varo tradehouse | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_beds/517-528.jpg) |
| `0x0561dc` | vos, varo tradehouse entrance | CONTACT_UNCONFIRMED | [панель 2](furniture_visual_2026_11_09/clipping_beds/517-528.jpg) |
| `0x00b346` | yakanalit | CONTACT_UNCONFIRMED | [панель 3](furniture_visual_2026_11_09/clipping_beds/517-528.jpg) |
| `0x00b347` | yakanalit | CONTACT_UNCONFIRMED | [панель 4](furniture_visual_2026_11_09/clipping_beds/517-528.jpg) |
| `0x00b348` | yakanalit | CONTACT_UNCONFIRMED | [панель 5](furniture_visual_2026_11_09/clipping_beds/517-528.jpg) |
| `0x048ced` | yakanalit | OCCLUDED | [панель 6](furniture_visual_2026_11_09/clipping_beds/517-528.jpg) |
| `0x0164f1` | yasamsi | CONTACT_UNCONFIRMED | [панель 7](furniture_visual_2026_11_09/clipping_beds/517-528.jpg) |
| `0x0164f2` | yasamsi | VISIBLE_INTERSECTION | [панель 8](furniture_visual_2026_11_09/clipping_beds/517-528.jpg) |
| `0x04d75b` | yesamsi | OCCLUDED | [панель 9](furniture_visual_2026_11_09/clipping_beds/517-528.jpg) |
| `0x05e8a3` | yesamsi | VISIBLE_INTERSECTION | [панель 10](furniture_visual_2026_11_09/clipping_beds/517-528.jpg) |
| `0x05955f` | zainsipilu | CONTACT_UNCONFIRMED | [панель 11](furniture_visual_2026_11_09/clipping_beds/517-528.jpg) |
| `0x059561` | zainsipilu | VISIBLE_INTERSECTION | [панель 12](furniture_visual_2026_11_09/clipping_beds/517-528.jpg) |
| `0x06236c` | zebabi | VISIBLE_INTERSECTION | [панель 1](furniture_visual_2026_11_09/clipping_beds/529-530.jpg) |
| `0x050510` | zenarbael | OCCLUDED | [панель 2](furniture_visual_2026_11_09/clipping_beds/529-530.jpg) |

