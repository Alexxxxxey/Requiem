# Robert body textures — read-only assessment / оценка текстур

2026-11-20. AUDITED; no texture replacement implemented or installed.

RU: Проверены31 исходный DDS и соответствие12 установленных текстур
Requiem Visuals оригиналам. Совпадение побайтное; исходные DDS повторно
проверены по SHA256 после подготовки иллюстраций. Геометрия, материалы NIF,
игровые файлы и настройки не менялись.

## Measurements / измерения

- Eight ordinary humanoid races, both sexes:16 skin atlases,2048×2048.
- Khajiit, both sexes:2 atlases,1024×1024; outside the current female replacer.
- Four shipped female underwear atlases:512×512.
- All31 source DDS use DXT1 with complete mip chains for their dimensions.
- [Full source inventory / полный список](texture_inventory.json).
- [Unchanged source/runtime verification / совпадение файлов](unchanged_verification.json).

## Visual findings / визуальные наблюдения

Осмотрены обзор восьми женских атласов, крупные исходные Imperial/Dark Elf,
мужской Breton и женское бельёF1; дополнительно просмотрен уже сохранённый
[игровой вид Dark Elf](../visuals_replacer_20261120/player_front.png).
Новый игровой обход или сравнение изменённых текстур не выполнялись.

- У кожи уже достаточно крупный атлас. Кисти/стопы занимают небольшие его
  участки и выглядят мягче крупных поверхностей туловища. Увеличение файла
  само по себе не восстановит отсутствующий рисунок.
- В цвете кожи заметно нарисованы широкие светлые и тёмные области,
  подчёркивающие мышцы и складки. Смягчение этого рисунка может сделать
  поверхность естественнее; полностью убирать его без проверки в OpenMW
  не следует. Ожидаемое улучшение ещё не подтверждено игровым сравнением.
- Мелкая фактура неоднородна; простая резкость усилит существующее зерно и
  ошибки сжатия. DXT1 установлен по заголовкам, но доля дефектов от сжатия
  отдельно от исходного рисунка не измерялась.
- У белья есть ясный рисунок ткани/швов/декора, но весь комплект размещён
  на512×512. Для близкого просмотра полезнее заново уточнить эти детали,
  чем только увеличить размер и резкость.
- Наличие границ UV-островов на плоском атласе само по себе не доказывает
  видимый шов на модели. Стыки тела/головы и конечностей требуют отдельной
  проверки с окончательными головами и несколькими вариантами освещения.

EN: Resolution is already2K for ordinary humanoid skin. The strongest possible
gain is a controlled repaint of broad painted lighting, hands/feet and the
512px underwear details, rather than an upscale alone. Existing grain should
not be sharpened indiscriminately. Atlas boundaries are not proof of model
seams; final head/body colour and lighting compatibility remains untested.

## Recommendation / рекомендация, не принятое изменение

Один пробный женский Imperial атлас на прежней UV-развёртке: сохранить
расовую палитру и цвет у шеи, аккуратно смягчить нарисованное освещение,
уточнить кисти/стопы и добавить умеренную фактуру кожи. Сравнить исходник
и пробу на одной модели при одинаковых камерах и нескольких вариантах
освещения, включая руки от первого лица. Затем решать, стоит ли продолжать
в Requiem Visuals. Размер2K/4K выбирать по реальным деталям пробы; общий
переход на4K и новые карты материалов сейчас не утверждены.

EN: Proposed pilot only: one female Imperial atlas retaining the source UV,
racial palette and neck match; compare actual mapped models, including first
person hands, before extending to other races. No approval or implementation
of a4K pack, new shader maps, geometry or skeleton changes is implied.

- [Исходные фрагменты1:1 / untouched pixel crops](texture_details_1to1.png).
- [Обзор женских атласов / female atlas overview](female_atlas_overview.png).

The previews are source conversions/crops/layout only, not enhanced textures.
