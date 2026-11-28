# Морровинд — сверка интерьеров и наружных корпусов по поселениям

**2026-11-15 · IMPLEMENTED / геометрический аудит TESTED; нативная приёмка UNTESTED.**

Проверен статический реестр всех 1340 интерьерных ячеек установленной сборки. Поадресная сверка охватывает 1051 ячеек в 76 группах: города, деревни, лагеря, форты, поместья и отдельные постройки/руины за городом. Для 861 ячеек рассчитаны пробы пола/потолка/наружного корпуса. Остальные имеют явный статус и причину; отсутствие результата не считается соответствием.

Источники: 12 активных файлов контента, 1007 разрешённых моделей с SHA256. Включены Вварденфелл, Морнхолд и поселения Солстхейма; используются текущие корпуса Requiem Cities. Файлы игры и зависимостей не менялись.

[Все здания, CSV](building_fit/ALL_BUILDINGS.csv) · [Полный реестр интерьеров, включая исключения](building_fit/ALL_INTERIORS.csv) · [Сводка поселений](building_fit/SETTLEMENTS.csv) · [Наружные архитектурные части](building_fit/EXTERIOR_PARTS.csv) · [Замеры и источники, JSON](../assets/building_fit/world_20261115.json) · [Разницы высот входов](../assets/building_fit/entrance_rises_20261115.json).

## Что означают результаты

- **BELOW GROUND — пробы под грунтом: 24.**
- **INCOMPLETE — неполные данные: 83.**
- **Подземелье / связанная неархитектурная ячейка: 73.**
- **REVIEW — требуется разбор: 586.**
- **SAMPLED FIT — без сигналов в пробах: 168.**
- **UNRESOLVED — не удалось совместить: 117.**

Частичное покрытие отмечено у 174 ячеек: это включает INCOMPLETE и часть REVIEW. Конкретные пробелы указаны в поадресных таблицах.

Классификация реестра: 978 архитектурных ячеек, 73 связанных неархитектурных, 244 вне предмета сверки зданий и 45 служебных/неподключённых без привязки к поселению. Эти исключения не превращены в проверенные жилые дома. Наружные части без отдельного интерьера перечислены в отдельном CSV; для них сопоставление комнат не применимо.

У 22 ячеек найдены пары одинаковых дверных моделей с расхождением подъёмов больше 64 единиц (102 пар). Это более надёжные замеры, чем положение всего интерьера; список приведён внутри соответствующих поселений. Сюжетные стадии и фактические пороги ещё требуют нативного осмотра.

## Города, деревни, лагеря, форты и поместья

| Поселение | Ячеек | Архитектурных | С пробами | REVIEW | Не совмещены | Неполные |
|---|---:|---:|---:|---:|---:|---:|
| [Лагерь Ахеммуза](building_fit/ahemmusa_camp.md) | 9 | 9 | 9 | 2 | 0 | 7 |
| [Альд Велоти](building_fit/ald_velothi.md) | 11 | 11 | 9 | 3 | 2 | 2 |
| [Альдрун](building_fit/ald_ruhn.md) | 59 | 59 | 59 | 41 | 0 | 1 |
| [Плантация Арано](building_fit/arano_plantation.md) | 1 | 1 | 1 | 0 | 0 | 0 |
| [Плантация Арвел](building_fit/arvel_plantation.md) | 4 | 4 | 4 | 1 | 0 | 0 |
| [Бал Исра](building_fit/bal_isra.md) | 4 | 4 | 4 | 4 | 0 | 0 |
| [Балмора](building_fit/balmora.md) | 44 | 44 | 43 | 37 | 1 | 0 |
| [Форт Пёстрой Бабочки](building_fit/buckmoth_legion_fort.md) | 3 | 3 | 3 | 3 | 0 | 0 |
| [Кальдера](building_fit/caldera.md) | 20 | 20 | 19 | 16 | 1 | 3 |
| [Шахтёрское поселение Кальдеры](building_fit/caldera_mining_settlement.md) | 6 | 5 | 5 | 3 | 0 | 0 |
| [Замок Карстаага](building_fit/castle_karstaag.md) | 5 | 3 | 3 | 3 | 0 | 0 |
| [Дагон Фел](building_fit/dagon_fel.md) | 18 | 15 | 13 | 5 | 2 | 2 |
| [Плантация Дрен](building_fit/dren_plantation.md) | 10 | 10 | 10 | 3 | 0 | 3 |
| [Эбенгард](building_fit/ebonheart.md) | 17 | 17 | 14 | 14 | 3 | 0 |
| [Лагерь Эрабенимсун](building_fit/erabenimsun_camp.md) | 10 | 10 | 10 | 2 | 0 | 8 |
| [Форт Инеевой Бабочки](building_fit/fort_frostmoth.md) | 8 | 8 | 8 | 8 | 0 | 0 |
| [Призрачные Врата](building_fit/ghostgate.md) | 5 | 5 | 5 | 3 | 0 | 0 |
| [Гнаар Мок](building_fit/gnaar_mok.md) | 8 | 8 | 8 | 1 | 0 | 2 |
| [Гнисис](building_fit/gnisis.md) | 21 | 17 | 16 | 16 | 1 | 0 |
| [Плантация Гро-Баграт](building_fit/gro_bagrat_plantation.md) | 1 | 1 | 1 | 1 | 0 | 0 |
| [Хла Оуд](building_fit/hla_oad.md) | 6 | 6 | 6 | 2 | 0 | 0 |
| [Холамаян](building_fit/holamayan.md) | 1 | 1 | 1 | 0 | 0 | 0 |
| [Хуул](building_fit/khuul.md) | 10 | 10 | 10 | 3 | 0 | 1 |
| [Маар Ган](building_fit/maar_gan.md) | 16 | 16 | 16 | 16 | 0 | 0 |
| [Молаг Мар](building_fit/molag_mar.md) | 10 | 10 | 9 | 6 | 1 | 0 |
| [Форт Лунной Бабочки](building_fit/moonmoth_legion_fort.md) | 2 | 2 | 2 | 2 | 0 | 0 |
| [Морнхолд](building_fit/mournhold.md) | 76 | 36 | 32 | 26 | 4 | 6 |
| [Плато Одай](building_fit/odai_plateau.md) | 6 | 6 | 5 | 5 | 1 | 0 |
| [Поместье Омани](building_fit/omani_manor.md) | 1 | 1 | 1 | 1 | 0 | 0 |
| [Пелагиад](building_fit/pelagiad.md) | 17 | 16 | 15 | 15 | 1 | 0 |
| [Воронья Скала](building_fit/raven_rock.md) | 20 | 20 | 17 | 12 | 3 | 0 |
| [Садрит Мора](building_fit/sadrith_mora.md) | 39 | 39 | 37 | 35 | 2 | 1 |
| [Сейда Нин](building_fit/seyda_neen.md) | 14 | 13 | 13 | 6 | 0 | 2 |
| [Деревня скаалов](building_fit/skaal_village.md) | 10 | 10 | 10 | 9 | 0 | 1 |
| [Суран](building_fit/suran.md) | 12 | 12 | 12 | 12 | 0 | 0 |
| [Тель Арун](building_fit/tel_aruhn.md) | 9 | 9 | 9 | 8 | 0 | 0 |
| [Тель Бранора](building_fit/tel_branora.md) | 14 | 14 | 14 | 11 | 0 | 1 |
| [Тель Фир](building_fit/tel_fyr.md) | 4 | 3 | 3 | 3 | 0 | 0 |
| [Тель Мора](building_fit/tel_mora.md) | 11 | 11 | 11 | 10 | 0 | 0 |
| [Тель Вос](building_fit/tel_vos.md) | 8 | 8 | 8 | 7 | 0 | 0 |
| [Тирск](building_fit/thirsk.md) | 1 | 1 | 1 | 1 | 0 | 0 |
| [Поместье Улес](building_fit/ules_manor.md) | 3 | 3 | 3 | 1 | 0 | 0 |
| [Лагерь Уршилаку](building_fit/urshilaku_camp.md) | 10 | 10 | 10 | 1 | 0 | 9 |
| [Могила Увирита](building_fit/uvirith_s_grave.md) | 7 | 7 | 7 | 7 | 0 | 0 |
| [Вивек](building_fit/vivec.md) | 153 | 145 | 139 | 58 | 6 | 7 |
| [Вос](building_fit/vos.md) | 17 | 17 | 15 | 15 | 2 | 0 |
| [Лагерь Зайнаб](building_fit/zainab_camp.md) | 10 | 10 | 10 | 6 | 0 | 4 |

## Постройки и руины за пределами поселений

| Место / регион | Ячеек | С пробами | REVIEW | Не совмещены |
|---|---:|---:|---:|---:|
| [outlying: Ald Redaynia](building_fit/outlying_ald_redaynia.md) | 1 | 1 | 1 | 0 |
| [outlying: Andasreth](building_fit/outlying_andasreth.md) | 3 | 3 | 3 | 0 |
| [outlying: Ascadian Isles Region](building_fit/outlying_ascadian_isles_region.md) | 23 | 17 | 6 | 6 |
| [outlying: Ashlands Region](building_fit/outlying_ashlands_region.md) | 28 | 17 | 12 | 6 |
| [outlying: Azura's Coast Region](building_fit/outlying_azura_s_coast_region.md) | 64 | 36 | 26 | 26 |
| [outlying: Berandas](building_fit/outlying_berandas.md) | 4 | 4 | 3 | 0 |
| [outlying: Bitter Coast Region](building_fit/outlying_bitter_coast_region.md) | 31 | 14 | 10 | 17 |
| [outlying: Bitter Coast Region / Hlormaren](building_fit/outlying_bitter_coast_region_hlormaren.md) | 4 | 4 | 3 | 0 |
| [outlying: Falasmaryon](building_fit/outlying_falasmaryon.md) | 5 | 5 | 4 | 0 |
| [outlying: Falensarano](building_fit/outlying_falensarano.md) | 3 | 3 | 3 | 0 |
| [outlying: Felsaad Coast Region](building_fit/outlying_felsaad_coast_region.md) | 1 | 1 | 1 | 0 |
| [outlying: Grazelands Region](building_fit/outlying_grazelands_region.md) | 18 | 13 | 9 | 3 |
| [outlying: Hlormaren](building_fit/outlying_hlormaren.md) | 2 | 2 | 2 | 0 |
| [outlying: Isinfier Plains Region](building_fit/outlying_isinfier_plains_region.md) | 1 | 1 | 1 | 0 |
| [outlying: Kogoruhn](building_fit/outlying_kogoruhn.md) | 3 | 3 | 3 | 0 |
| [outlying: Kogoruhn / Red Mountain Region](building_fit/outlying_kogoruhn_red_mountain_region.md) | 7 | 5 | 4 | 0 |
| [outlying: Marandus](building_fit/outlying_marandus.md) | 4 | 4 | 4 | 0 |
| [outlying: Molag Mar Region](building_fit/outlying_molag_mar_region.md) | 20 | 15 | 10 | 5 |
| [outlying: Mount Kand](building_fit/outlying_mount_kand.md) | 2 | 0 | 0 | 2 |
| [outlying: Nchurdamz](building_fit/outlying_nchurdamz.md) | 1 | 0 | 0 | 1 |
| [outlying: Red Mountain Region](building_fit/outlying_red_mountain_region.md) | 2 | 0 | 0 | 2 |
| [outlying: Rotheran](building_fit/outlying_rotheran.md) | 3 | 3 | 3 | 0 |
| [outlying: Sanctus Shrine](building_fit/outlying_sanctus_shrine.md) | 1 | 1 | 0 | 0 |
| [outlying: Sheogorad](building_fit/outlying_sheogorad.md) | 28 | 17 | 14 | 11 |
| [outlying: Solstheim, Lake Fjalding](building_fit/outlying_solstheim_lake_fjalding.md) | 1 | 0 | 0 | 1 |
| [outlying: Telasero](building_fit/outlying_telasero.md) | 3 | 3 | 2 | 0 |
| [outlying: Valenvaryon](building_fit/outlying_valenvaryon.md) | 6 | 6 | 4 | 0 |
| [outlying: Vas](building_fit/outlying_vas.md) | 2 | 2 | 2 | 0 |
| [outlying: West Gash Region](building_fit/outlying_west_gash_region.md) | 29 | 21 | 12 | 7 |

## Методика и границы

Расширен существующий инструмент Балморы: общий парсер контента/моделей, нативные вращения и масштаб, LAND, лучи и сравнение пола/потолка с кровлей. Уличные двери сопоставляются взаимно по обеим точкам перехода; точка появления может лежать в соседней клетке мира. Внутренние переходы дают цепочку преобразований до корпуса. Для Морнхолда улицами считаются пять ячеек с наружным освещением; грунт измеряется по моделям мостовой, а не придумывается на нулевой высоте.

Для остальных архитектурных наборов пол ищется по направленным вверх поверхностям с уклоном до примерно 45°, с группировкой высот по 32 единицы и сеткой проб 64. Поэтому результаты нового общего прохода не обязаны численно совпадать с прежним специализированным проходом Балморы по текстурам пола. Старый набор Балморы сохранён отдельно; регрессионный прогон его 43 адресов даёт прежние статусы и метрики.

Составные имперские корпуса, башни Телванни и кантоны собираются по близким соприкасающимся архитектурным частям и всем известным уличным входам. Такое назначение **предварительное**: соседняя часть или условная стадия может исказить охват. Глубокие входные ниши, горизонтальные люки, повороты и цепочки внутренних переходов добавляют неопределённость. Инструмент не утверждает, что всё красное на плане требует перестройки.

Порог бокового значительного сигнала — 128 единиц за проекцией корпуса, высотного — 64. Более мелкий выход/разница потолка от 24 также даёт REVIEW. Это допуски анализа, не настройки баланса. Пробы с потолком под местным грунтом не объявляются выступающим надземным помещением. Отсутствующий потолок или грунт отмечается как неполное покрытие.

Реестр статический: включает будущие постройки Вороньей Скалы и другие условные/квестовые стадии; не читает конкретное сохранение и не определяет текущее Enable/Disable, время суток или ход квеста. Не выполнены сплошная сверка окон, пересечения всех квартир одного корпуса, коллизии мебели и нативные маршруты. **SAMPLED FIT не означает TESTED для всего здания.**

## Проверки и следующий шаг

Восемнадцать геометрических и граничных моделей проверяют лучи, разные диагонали LAND, отрицательные клетки, составные преобразования, взаимные переходы через границу клетки, запрет сопоставлять дверь с самой собой, архитектурные классы, узкие проходы, учёт неподключённых помещений и сохранение неизвестного грунта. По реестру проверяются уникальность адресов, отсутствие пропусков, ссылки отчётов и SHA256 исходных данных. Схемы просмотрены как расчётные изображения.

Дополнительно повторены 68 ячеек шести поселений с шагом 32: эшлендерские, обычные, имперские, нордские, Хлаалу и Телванни. [Сравнение двух сеток](building_fit/DENSE_COMPARISON.csv) · [Замеры и источники](../assets/building_fit/dense_20261115.json). Повторная сетка проверяет устойчивость выборки; точность самой привязки к входу ею не доказывается.

Следующий шаг — разбирать по одному поселению: сначала сопоставимые входы и крупные выступы при простом корпусе, затем составные/неподключённые случаи. Исправления интерьеров и фасадов этим аудитом не согласовывались и не применялись. [Команды повторения](../DEVELOPMENT.md#world-interiorexterior-audit--2026-11-15).
