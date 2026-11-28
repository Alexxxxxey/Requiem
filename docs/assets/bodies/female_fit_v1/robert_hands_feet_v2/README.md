# First-person hands V2 / Руки от первого лица V2

2026-11-20 — DECIDED / IMPLEMENTED / INSTALLED TRIAL.
Native V1 cast baseline captured; final V2 native comparison UNTESTED.
TESTED:12 component/texture checks,8 changed FP NIF native-parser checks,
one Lua syntax target and changed Python syntax. Both paired authoring
comparisons inspected. [Final check receipt](checks.json),
[installation boundaries](installation_verification.json).

## Scope and correction / объём и исправление

По замечанию пользователя сравнивать руки в позе каста и с подготовленной
магией. Новые сравнения используют настоящую модель рук от первого лица
Robert, исходные веса/UV и позы из поставляемого игрового KF. Уточнены
ногтевые пластины и складки фаланг; для восьми женских рас выделены отдельные
4K DXT1-текстуры рук от первого лица с полной цепочкой13 mip-уровней.
FP NIF меняет только ссылку на текстуру. Геометрия, нормали, UV, скелет,
игровые анимации, addon и все прежние2K текстуры тела/стоп/белья не меняются.
Мужские/звериные тела, перчатки и прочая экипировка сохраняют свои ресурсы.

В первой пробе была неверная интерпретация UV: овальные острова надписи
«finger pads» в старом промпте фактически принадлежат отдельной геометрии
ногтей. Поэтому главным образом улучшалась кожа, а ногти оставались похожи
на кожу. Это исправлено по реальной топологии987-вершинной FP-кисти:922
вершины основной поверхности и пять отдельных ногтевых компонентов.
Обе кисти дают ровно10 ногтей; каждый сопоставлен с собственным UV-островом.
Проверка в координатах последней фаланги подтверждает: дистальный край идёт
вдоль+U, поэтому светлый край рисунка приходится на кончик, не на кутикулу.

EN: User requests first-person cast/readied comparisons and clearer nails/
phalange folds. Dedicated4K diffuse textures for eight ordinary female races;
FP NIF texture references only. All FP mesh/normal/UV/weights/rig data, shipped
animations, addon and previous2K body/foot/cloth DDS remain unchanged. V1
misidentified the isolated nail islands as finger pads. V2 audits the actual
five separate nail components on each hand and packs an authored nail plate
onto each measured UV island, with its free edge matching native distal+U.

## Comparisons / сравнения

- [Каст, V1 / V2](compare_fp_cast.png).
- [Подготовленная магия, правая кисть, V1 / V2](compare_fp_ready.png).
- [Полный кадр подготовленной магии V2](model_review/de_ready_after.png).
- [Настоящий игровой исходный кадр V1](native/cast_before.png).

Две пары — **3D-рендеры**, не игровые скриншоты. Это исходные FP-меши,
скелетная деформация по настоящим кривым KF, одинаковые камера/свет/материал
внутри пары. «Каст» — `requiemcastselfchannelleft` на0.575 его диапазона;
«готовая магия» — исходный `idlespell: start`. Частицы скрыты для читаемости
текстур. Сохранены исходные1920×1440 PNG и общие целочисленные кропы без
перерисовки, повышения резкости или усиления различий. Материалы/камера
Blender не являются сертификацией идентичного вида в OpenMW.

В отдельном OpenMW0.51 подтверждены женщина-Dark Elf, FP-режим и настоящий
кастовый клип; его исходный кадр V1 сохранён штатной F12. При попытке
останавливать штатный `idlespell` полная маска ошибочно захватывала родительские
каналы и уводила руки из кадра. Такой кадр не используется как валидное
сравнение. Приватный контроллер исправлен на две arm-маски и выбирает тестовое
заклинание, но эта поправка в игре ещё не подтверждена: инструмент CUA был
удалён из сессии до съёмки V2. Не заявлять native V2 или готовую игровую пару.
Приватное окно было закрыто; игровые сохранения/рабочий профиль не менялись.

EN: Paired images are actual FP-mesh/KF Blender renders, not native screenshots.
Same camera/light/material and per-pair crops. Native V1 cast baseline exists;
readied/native-after acceptance remains untested because the computer-use tool
became unavailable. Failed readied capture is not presented as evidence.

## Inputs and reproduction / исходники и сборка

Built-in **image_gen**, two precise local edits:

- [Hand prompt](imagegen_prompt.txt), [input](hand_edit_target.png), [authored guide](hand_guide.png).
- [Nail prompt](nail_imagegen_prompt.txt), [input](nail_edit_target.png), [authored guide](nail_guide.png).

Art parameters and hashes: `tools/body_assets/robert_fp_hands_v2.json`.
The existing shared texture packer transfers bounded local luminance detail
while retaining each race's colour/broad lighting; each nail guide island is
mapped separately. Existing Visuals build now delivers8 FP DDS alongside
the existing12 DDS. Added disk size about85.3MiB; no shader/normal-map feature
dependency. No balance, script registration or save-schema change/migration.

Use existing `build_requiem_visuals.py` and its six component suites, the three
V1 texture tests and three new `test_robert_fp_textures.py` checks. They verify
real separate nail components/distal orientation/nonzero refinement, retained
V1 body/cloth hashes, native DXT1/full mips and actual FP texture links.
Eight changed FP NIFs also require `niftest -q`.

Pose authoring: `review_robert_fp_poses.py`, followed by the existing
`review_robert_textures_blender.py --first-person-json fp_poses.json`.
The original vanilla FP KF/NIF are extracted read-only from Morrowind.bsa.
`review_requiem_body.py --first-person-textures` extends the existing private
native fixture. Its commands are:

```text
playercast requiemcastselfchannelleft 0.575
playerready idlespell 0.35
```

The revised native ready-freeze controller still needs verification. Future
comparisons must retain equal race/pose/camera/light, save genuine native PNGs
and distinguish native evidence from authoring renders.
