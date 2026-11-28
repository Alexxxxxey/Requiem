# Requiem Visuals — обычное женское тело в OpenMW

2026-11-20 — IMPLEMENTED / INSTALLED; PARTIAL native TESTED.

## Сравнение 3D-моделей

Слева исходный Robert, справа точная форма, установленная в Requiem Visuals.
Нейтральные материалы, позы, камеры, свет и масштаб одинаковые; голова —
одинаковый условный макет. Составлены из проверенных реальных3D-рендеров,
без перерисовки или усиления различий. Координаты и нормали установленного
NIF сверены с показанной моделью; все четыре листа осмотрены.

- [Спереди](comparison/front.png), [со спины](comparison/back.png), [сбоку](comparison/side.png).
- [Плечевой пояс и таз крупнее](comparison/details.png).
- [Исходные изображения, хеши и метод сравнения](comparison/comparison_receipt.json).

EN: Left is original Robert; right is the exact currently installed body.
The paired actual3D renders use identical neutral materials/poses/cameras/light
and per-pair uniform scale. No model redraw or difference amplification.

## Игровой просмотр

В компоненте теперь принятая минимальная правка Robert6158 вместо прежнего
экспериментального тела.96 BODY-записей заменяют женские тела восьми обычных
человекообразных рас и их руки от первого лица. Только мастер Morrowind.esm,
без новых рас, NPC, скриптов или изменения своего персонажа в рабочем профиле.

Фактически осмотрен женский **PLAYER обычной расы Dark Elf**, использующий
те же BODY-записи, что и NPC. Только приватный стенд задаёт начальный женский
PLAYER для проверки; в выпускаемом моде такого переопределения нет.
Тестовая раса `req_visual_fit` не участвует.

- [PLAYER спереди](player_front.png).
- [PLAYER со спины](player_back.png).
- [PLAYER в профиль](player_side.png).
- [Команды, хеши и границы проверки](review_receipt.json).
- [Какие неудачные runtime-файлы удалены](removed_runtime.json).

PNG получены штатной F12 в отдельном OpenMW и скопированы без ретуши. Кожа,
бельё и головы отображаются; плечи/таз используют принятую ширину. Шесть
проверок ресурсов/записей и парсер16 моделей пройдены. Старые девять проверок
фигуры также проходят: их исторические installation pins проверяются только
с явно переданным baseline, поскольку старый runtime теперь удалён по запросу.

Ограничения: это три вида стоящего персонажа, а не полный обход всех рас,
анимаций, освещения и экипировки. Мужские/звериные тела и головы/волосы прежние;
одежда/броня не подгонялись. Окончательная оценка внешности остаётся за
пользователем. Привязка и исходная угловатость суставов Robert сохранены.
Изолированный стенд: `/private/tmp/requiem-visuals-body-review-20261120`.
Игровые сохранения не загружались и не менялись.

**EN:** Three untouched native F12 views show an actual ordinary female
Dark Elf PLAYER using the production BODY replacer. A female player record
exists only in the private QA fixture; production ships96 BODY overrides,
no player/NPC/race records or scripts. Six resource suites and16 native-parser
checks pass; native animation/race/equipment/lighting coverage and final art
acceptance remain limited. The failed runtime/test race is explicitly removed;
source models, textures and authoring history remain read-only/intact.
