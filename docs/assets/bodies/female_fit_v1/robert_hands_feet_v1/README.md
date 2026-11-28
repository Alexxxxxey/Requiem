# Robert hands and feet / Кисти и стопы Robert

2026-11-20 — DECIDED / IMPLEMENTED / INSTALLED TRIAL.
TESTED: nine focused/static checks and actual3D image inspection.
Native game appearance and final user acceptance: UNTESTED.

## Result / результат

Уточнены сгибы пальцев, ногти, мягкие сухожилия кистей, рисунок пальцев ног
и фактура подошв. Доработка действует на восемь женских рас текущего
Requiem Visuals, включая их руки от первого лица. Разрешение осталось2K.
Цвет каждой расы и крупный рисунок освещения сохранены; авторская доработка
передаётся как локальное изменение мелких/средних деталей яркости.
Модели, UV, веса, скелет, головы, бельё и исходники Robert не менялись.
Мужские/звериные тела и модели одежды/перчаток/обуви не затронуты.

**EN:** Local female hand/foot texture refinement for the eight ordinary races
already replaced by Requiem Visuals, including native first-person hands.
Refined finger creases/nails, mild hand tendons, toes and sole detail. Original
2K size, each race's RGB pigment/broad lighting, all mesh/UV/skin/rig/head/cloth
data and external sources are retained. Male/beast bodies and equipment use
their existing textures. New native visual acceptance remains untested.

## Actual mapped comparisons / сравнения на модели

В каждой паре слева исходник, справа установленная доработка. Одинаковые
геометрия, нормали, UV, поза, камера, свет и диффузный материал. Это реальные
Blender-рендеры DDS на замороженной модели6158, а не перерисованные виды
или снимки OpenMW. Новый bump/normal/specular не добавляется.

- [Тыльная сторона кисти](compare_hand_back.png).
- [Ладонь](compare_hand_palm.png).
- [Стопы](compare_feet.png).
- [Подошвы](compare_soles.png).
- [Камеры/входы/метод](model_review/im_recipe.json).

Все четыре листа осмотрены. Рисунок не создаёт лишних ногтей на ладони,
положение пальцев/ногтей осталось согласовано с существующей UV. Геометрическая
угловатость и исходные особенности стыков Robert сохраняются; перерисовка
текстур их не исправляет. Рендеры одной расы в bind-позе не подтверждают
все расы/освещение/анимации и реальный вид от первого лица в игре.

## Authoring and reproducibility / происхождение и сборка

Режим: встроенный **image_gen**, редактирование изолированных исходных
UV-островов. [Точный промпт](imagegen_prompt.txt),
[мишень](edit_target.png), [исходный результат генерации](generated_guide.png).
Генератор вернул1254×1254; это сохранённый исходный guide. При упаковке он
приводится к исходной сетке2048×2048. Это не заявка на новый4K-материал или
на восстановление информации простым увеличением размера.

Общий упаковщик `tools/requiem_robert_texture_detail.py` берёт только
ограниченный локальный luminance-detail delta. UV-маска строится из реальных
треугольников кистей/стоп и плавно затухает внутри островов. Пересекающиеся
острова других частей тела и содержащие их4×4 блоки защищены. Блоки DXT1
за пределами области правки копируются из исходника; mip-уровни учитывают
фильтрацию. Заголовок, размер DDS и полная цепочка12 mip-уровней сохранены.
Четыре текстуры белья побайтно прежние.

Центральные параметры:
`tools/body_assets/robert_hands_feet_v1.json`; существующий
`robert_frame_delivery_v1.json` включает этот локальный проход. Отключение
его `textureDetailProfile` и повторная штатная сборка возвращают исходные
DDS Robert. Отдельная система установки или новый addon не вводятся.

EN: Built-in image_gen authored the isolated-island repaint; exact prompt and
original1254px output are retained above. Deterministic game-asset packing
resamples to the original2K UV grid and transfers only bounded local luminance
detail, preserving race colour/low-frequency lighting. Protected unrelated
body blocks remain exact. DDS headers/size/DXT1/full mips are preserved.

## Validation and installation / проверки

- Six existing Visuals suites PASS: BODY-only scope, exact frozen shape/rig/UV,
  unchanged first-person geometry, read-only sources, native bounds, resources.
- Three independent texture suites PASS: modified DXT1 blocks stay inside
  hand/foot UV support at all12 mips; shared unrelated islands are protected;
  intentional unrelated-block corruption fails; original source/underwear
  hashes remain exact; first-person hands resolve the refined race texture.
- All16 native models and addon are byte-identical to the previous installed
  component. Eight owned DDS and metadata/documentation change; the bundled
  credits now describe the local derivative accurately.
- [Build receipt / per-mip boundaries](build_receipt.json).
- [Installed hashes and scope](installation_verification.json).

Reproduce using the existing Visuals build/test commands plus:

```sh
python3 tools/test_robert_texture_detail.py --robert-data "/path/to/Robert/Data Files"
```

Use the project's NumPy/Pillow environment. The separate
`review_robert_textures_blender.py` renderer accepts source-data/component/output
paths and optional race. No game profile or saved character is altered.
Fully restart OpenMW to reload the installed textures. The pre-existing
Visuals profile registration is unchanged. No gameplay/balance/save-schema
change or migration. Preserve bundled Robert/Moranar credits.
