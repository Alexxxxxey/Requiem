# Requiem Visuals / Визуальные реплейсеры Requiem

Отдельный опциональный мод для реплейсеров моделей. Основной Requiem, UI,
HUD и Cities могут работать без него.

## Текущая замена тел

В активном профиле для примерки одежды включён оригинальный Robert’s Bodies
0.3. Описанную ниже версию с льняной обмоткой можно выбрать отдельно,
подключив `RequiemVisuals.omwaddon`.

Женские тела восьми человекообразных рас заменены расширенным Robert:
бретонцы, данмеры, альтмеры, имперцы, норды, орки, редгарды и босмеры.
Это точная принятая минимальная правка плечевого пояса и таза из
[сравнения с оригиналом](../../docs/assets/bodies/female_fit_v1/robert_frame_study_v1/README.md).
Сохранены исходные грудь/живот/суставы Robert, UV, веса, скелет, расовые
палитры кожи. На текстурах кистей и стоп уточнены складки
пальцев, ногти и мелкая фактура; остальная кожа прежняя.
Поверх льняного белья V9 надета короткая юбка V18. Как на концепте
«А — Простые обмотки», край ткани поднимается к левому бедру и собирается
в узел с двумя короткими концами. У узла складки заметнее, к правому бедру
они постепенно разглаживаются. По центру спереди верхний край запаха и
ткань под ним ложатся плавнее. Сзади ткань повторяет плавную дугу бедра
и свободно опускается к подолу. Под запахом лежат два полотнища
с весами «Простой юбки» Morrowind, подогнанными к короткому подолу.
Юбка видна на обычной модели персонажа, когда эту часть тела не закрывают
надетая одежда или доспехи.

На данмерке в OpenMW проверены шаг и сидячая поза. При опускании на стул,
вставании и сильном сгибании на кровати бедро местами проходит сквозь ткань.
[Задний контур в OpenMW и модель Blender](../../docs/assets/bodies/female_fit_v1/robert_rear_wrap_v18/README.md) ·
[Сравнение передних складок](../../docs/assets/bodies/female_fit_v1/robert_front_wrap_v17/README.md).

Головы и волосы остаются от установленных реплейсеров.
Для рук от первого лица дополнительно используются отдельные4K-текстуры:
уточнены ногтевые пластины и складки фаланг. Текстуры тела и стоп остаются2K.
[Сравнения в позах каста и подготовленной магии](../../docs/assets/bodies/female_fit_v1/robert_hands_feet_v2/README.md)
пока являются3D-рендерами; игровая проверка V2 ещё ожидается.
Мужские и звериные тела не меняются.

Замена действует на обычных персонажей соответствующих рас, включая своего
персонажа. Чтобы оценить фигуру, снимите одежду и броню, закрывающие тело:
их собственные модели пока не подгонялись под новую ширину.

Прежнее неудачное экспериментальное тело и тестовая раса удалены из мода.
В основном `RequiemVisuals.omwaddon` новых рас, NPC, заклинаний,
скриптов и механик нет. Отдельная примерка головы описана ниже.

## Подключение

1. Добавьте этот каталог в список данных OpenMW.
2. Включите `RequiemVisuals.omwaddon` после Robert и других реплейсеров тел.
3. Полностью перезапустите OpenMW после установки/обновления моделей.

Мастер — только `Morrowind.esm`. Исходный Robert ESP не требуется: используемые
модели и текстуры включены в компонент. Для остальных тел можно продолжать
использовать Robert или другой реплейсер. Один файл подходит для RU и EN;
он изменяет только96 BODY-записей и не меняет локализованные названия.

В текущем профиле мод уже подключён. Старые `Requiem_Visuals_Test_*.omwaddon`
больше не нужны и удалены. Тестовое имя `req_visual_fit_npc` не используется.

### Примерка головы бретонки V4 в обычной игре

В лаунчере OpenMW откройте **Data Files → Content Files** и отметьте
`RequiemBretonV4Preview.omwaddon`. Для этой примерки нужен включённый
`RequiemVisuals.omwaddon`. Запустите игру, откройте консоль и введите
`PlaceAtPC "req_preview_breton_v4" 1 120 0`. Бретонка появится перед
персонажем с открытой шеей и каре MakeHuman `bob01`. Её можно обойти при обычном игровом
освещении. Бретонка использует принятое улучшенное тело Robert. Ранее
добавленная модель с ID `req_breton_frame_v1` после перезапуска также
использует это тело.
[Текущая примерка V5 в Blender](../../docs/assets/mpfb_face_trial/openmw/robert_fit_v5/Breton_Robert_V5.blend) ·
[Ракурсы и границы проверки](../../docs/assets/mpfb_face_trial/openmw/robert_fit_v5/README.md).
V5 сохраняет все вершины, UV, веса и мимику выбранной пользователем V4.
Изменены волосы, материал и нормали у стыка головы; стык оттенков ещё заметен.
Стандартные волосы Morrowind не используются. Это отдельная примерка:
обычные NPC и головы персонажа не заменены. Название файла и ID примерки V4
сохранены. Для волос включены исходные CC0 credits MakeHuman.
Чтобы закончить примерку, выйдите без сохранения и снимите
галочку с `RequiemBretonV4Preview.omwaddon`.

## Проверка и ограничения

Шесть проверок ресурсов/записей и парсер OpenMW для16 NIF пройдены. Форма всех
восьми тел точно соответствует принятой модели. Локальная доработка кистей
и стоп дополнительно прошла три проверки границ UV/DDS, исходников и общей
текстуры рук от первого лица. Неизменённые блоки текстур сохраняются побайтно;
новый рисунок осмотрен на 3D-модели с одинаковым светом/камерами.
[Сравнения и ограничения](../../docs/assets/bodies/female_fit_v1/robert_hands_feet_v1/README.md).
Игровой вид новых текстур пока UNTESTED; для просмотра полностью перезапустите
OpenMW. Приведённые ниже прежние игровые снимки сделаны до этой доработки.
Руки от первого лица сохраняют исходную геометрию и привязку Robert.
Проверен настоящий женский PLAYER обычной расы в OpenMW спереди, сзади и сбоку:
[игровые снимки и границы проверки](../../docs/assets/bodies/female_fit_v1/visuals_replacer_20261120/README.md).
Полные анимации, все сочетания головы/расы/экипировки и окончательное принятие
внешности остаются UNTESTED. Исходная угловатость суставов Robert сохраняется.

[Профиль доставки](../../tools/body_assets/robert_frame_delivery_v1.json) ·
[Состав и хеши](metadata/robert_frame_replacer.json) ·
[Credits и разрешение Robert/Moranar](THIRD_PARTY_LICENSES/RobertBodyDerived.txt).
Исходные файлы сторонних модов не изменялись. Баланс и формат сохранений прежние;
старые тестовые сущности не мигрируются на текущем этапе разработки.

**EN:** Optional visual replacers, independent of Requiem core/UI/HUD/Cities.
The active clothing-fitting profile uses the original Robert’s Bodies 0.3.
To use the custom frame, enable `RequiemVisuals.omwaddon` after body replacers
and fully restart OpenMW.
It replaces ordinary female Breton, Dark Elf, High Elf, Imperial, Nord, Orc,
Redguard and Wood Elf bodies with the approved small Robert shoulder/pelvis
width correction. Source skin skeleton, weights, UV and racial palettes are
retained. The V18 wrap gathers into a left-hip knot with two short ends, following
concept A. The folds taper towards the opposite hip. The diagonal front
overlap has a flatter surface on both layers. At the back, the linen follows
the curve of the seat and hangs clear at the hem. The underlying panels use
fitted weights from Morrowind's worn `common_skirt_01`. OpenMW checks on an ordinary female
Dark Elf cover the walk and the settled chair pose. The panels can still
clip the thigh during chair transitions and deep side-bed folds.
[Rear profile in OpenMW and editable model](../../docs/assets/bodies/female_fit_v1/robert_rear_wrap_v18/README.md) ·
[Front overlap](../../docs/assets/bodies/female_fit_v1/robert_front_wrap_v17/README.md).

Local hand/foot texture detail is refined; unrelated
body data remain unchanged. FP hands additionally use dedicated4K textures
with refined nail plates/phalange folds; TP body/feet remain2K. The new
cast/readied comparisons are actual-mesh/KF Blender renders; native V2
appearance remains untested. Unrelated
top-level DDS blocks remain exact. Male/beast bodies and heads/hair are unchanged. Existing clothing
and armor retain their own meshes and have not been refitted.

Morrowind.esm is the only master; required derived meshes and original credited
Robert/Moranar textures and credited local derivatives are included, so Robert ESP is optional. The addon is
language-neutral and changes96 BODY records only. The failed experimental body
and test-race addons have been removed. Six focused suites and16 native-parser
checks pass; actual ordinary female-player front/back/profile views are linked
above; those native pictures predate the hand/foot repaint. Three additional
UV/DDS/source/first-person checks pass; actual model comparisons use matched
cameras/light. The new texture pass still needs native visual acceptance.
Complete animation/equipment/race coverage and final art acceptance
remain untested. Keep the bundled credits. No external dependency, gameplay,
skeleton or save-format change; no old test-entity migration.

**EN — optional head preview:** Enable `RequiemBretonV4Preview.omwaddon`
alongside Visuals, fully restart and use `PlaceAtPC "req_preview_breton_v4" 1 120 0`.
The existing preview now has fitted MakeHuman CC0 `bob01` hair. All18 meshes,
UVs, weights and expression coordinates from the user-selected V4 Blender
scene are exact; only hair, head collar shading and albedo are updated.
The regular96-record body addon and ordinary NPC heads remain unchanged.
Five focused checks, saved-scene readback and two OpenMW NIF parses pass.
Native front appearance/strand alpha are inspected; the neck colour boundary
remains visible. Full V5 native turn/speech/lighting/equipment review and final
art acceptance remain UNTESTED. Exit without saving and disable the optional
preview when done. See the linked V5 scene/evidence and bundled hair credits.
