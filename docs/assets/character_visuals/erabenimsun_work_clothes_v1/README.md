# Эрабенимсун · рабочая рубаха и штаны

3D-примерка по [лагерному эскизу](../ashlander_camp_women_v1/erabenimsun.png).
К рубахе пришиты ворот и край запаха. Терракотовый пояс с боковым полотнищем
надевается вместе с рубахой. У штанов две отдельные штанины и заплата на
правом колене. Талия и бёдра подогнаны по игровой модели данмерки в
льняном белье V18. Штаны лежат поверх нижней обмотки, а рубаха и пояс
учитывают толщину обоих слоёв и узел на левом бедре.

[Данмерка в белье, до и после подгонки в OpenMW](waist_fit.jpg) ·
[Детали одежды и исходный рисунок](fitting.jpg) ·
[Сцена Blender со скелетом и позами](erabenimsun_work_clothes.blend) ·
[Модель одежды для вращения](erabenimsun_work_clothes.glb).

На снимках одна данмерка в одной позе. В Blender значение 0 у параметра
сцены `Original waist and hip fit` показывает текущую посадку, а 1 — первую.
Стоя рубаха и штаны проходят поверх тела и белья в области талии и таза.
При широком шаге остаётся касание бедра, а в сидячей позе ткань пересекается
с телом на сгибе ног.

## Профиль и Т-поза

В исходном лагерном рисунке данмерка показана спереди и со спины. По нему
дорисованы обычная стойка в левом профиле, Т-поза спереди и та же Т-поза
слева. Вторым ориентиром служила схема поз.
[Исходный рисунок](../ashlander_camp_women_v1/erabenimsun.png) ·
[Новые 2D-ракурсы](pose_study/concept.png) ·
[Схема поз](pose_study/pose_axes.png) · [Запрос для рисунка](pose_study/prompt.txt).

В каждой паре рост от воротника до подошв приведён к одному масштабу
с сохранением пропорций. Отдельно показаны рукава и талия спереди.
На последней паре светлая линия переносит передний контур данмерки в белье
на кадр с рубахой в той же фазе стойки, с той же камеры.
[Сравнение 2D, OpenMW и посадки на фигуре](pose_study/comparison.jpg).

В поперечных сечениях игровой модели в Т-позе ширина рубахи на груди
составляет 26,73 единицы при ширине тела 22,76 (z=105). Чуть выше пояса
это 22,37 против 15,14 (z=94). На бёдрах рубаха занимает 30,31 единицы
по ширине, а фигура в штанах — 28,76 (z=74). На рисунке ткань над поясом
собирается в складки. В игре она образует более гладкую дугу в профиль,
а спереди нижние края поднятых рукавов выступают углами.

## Примерка в OpenMW

1. В отдельном профиле примерки с Requiem Visuals добавьте каталог
   [openmw](openmw) в список каталогов данных.
2. Включите `ErabenimsunWorkwear.omwaddon`. Для английских названий включите
   после него `ErabenimsunWorkwear_EN.omwaddon`.
3. На женском персонаже добавьте обе вещи через консоль и наденьте их
   из инвентаря. Рубаха и штаны занимают обычные одноимённые слоты.

```text
player->AddItem "req_erab_work_shirt" 1
player->AddItem "req_erab_work_pants" 1
```

## OpenMW fitting

Add the [openmw](openmw) directory to a fitting profile with Requiem Visuals.
Enable `ErabenimsunWorkwear.omwaddon`, then `ErabenimsunWorkwear_EN.omwaddon`
for English item names. Use the two console commands above on a female
character and equip the items from inventory. The trial borrows the
inventory icons, ground models and item values of the common shirt and
trousers. The worn meshes and their textiles were made for this fitting.

The Blender scene includes the ordinary female mannequin and its linen
underwrap. The [in-game comparison](waist_fit.jpg) shows the same female
Dunmer in her linen, the first cut and the current fit, in the same pose.
The Blender scene property `Original waist and hip fit` ranges from 0 for
the current fit to 1 for the first cut. The native clothing files contain
the garment surfaces and the Robert/Moranar skeleton used for their binding.
[Robert/Moranar credits and permission](openmw/THIRD_PARTY_LICENSES/RobertBodyDerived.txt).
