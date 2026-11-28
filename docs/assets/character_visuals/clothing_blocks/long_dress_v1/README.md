# Основа длинного платья / Calf-length dress block

Однотонное платье до икр для игровой данмерки в льняном белье V18.
Верх следует форме тела и обмотки, от бёдер юбка спускается свободно.
[Сцена Blender](long_dress.blend) · [Вид спереди и сбоку в OpenMW](fitting.jpg) ·
[Спринт, скамья и две посадки на подушку, 17,5 с](motion.mp4).

## Примерка в Blender / Blender fitting

Откройте сцену и переключайте кадры стрелками влево и вправо. В коллекции
«Dress block · Основа платья» лежит редактируемая сетка с UV и весами.
Чтобы посмотреть фигуру под одеждой, выключите глаз у коллекции платья.
Для работы над новым фасоном сохраните копию сцены.

Open the scene and use the left and right arrow keys to inspect each pose.
The dress collection contains the editable, UV-mapped and weighted mesh.
Hide that collection to see the fitting body and the linen underneath.

| Кадр / Frame | Поза | Pose |
| ---: | --- | --- |
| 1 | Стойка | Standing |
| 2 | Т-поза | T-pose |
| 3 | Шаг | Walk |
| 4 | Бег | Run |
| 5 | Спринт | Sprint |
| 6 | На скамье | Bench |
| 7 | На подушке, ноги скрещены | Cross-legged cushion |
| 8 | На подушке, ноги вперёд | Legs-forward cushion |

### Более плотная посадка / Closer bodice

В [новой сцене Blender](close_fit/long_dress_close_fit.blend) выберите платье.
В свойствах данных сетки (зелёный треугольник) откройте **Shape Keys**.
Ползунок **Прилегание / Close fit** меняет посадку на груди и талии от
первой основы (0) до более плотной (1). Сцена открывается со значением 1.
[Фигура и обе примерки в OpenMW](close_fit/openmw_comparison.jpg) ·
[Профиль и сечения рядом с платьем NioLiv](close_fit/dress_clearance.jpg).

Open the close-fit Blender scene, select the dress and use **Object Data
Properties → Shape Keys → Прилегание / Close fit**. The slider runs from
the original cut (0) to the closer bust and waist (1). For the game fitting,
load the [close-fit mesh directory](close_fit/openmw) after the base
`openmw` directory described below. Both fits use the same item and texture.
В OpenMW подключите каталог `close_fit/openmw` после базового `openmw` для
примерки более плотного варианта на том же предмете.

## Примерка в OpenMW / OpenMW fitting

В профиле с Requiem Visuals и женским телом Robert/V18 добавьте каталог
[openmw](openmw) к каталогам данных и включите `LongDressFitting.omwaddon`.
Для английского названия загрузите следом `LongDressFitting_EN.omwaddon`.
Играя за данмерку, введите команду в консоли и наденьте платье из инвентаря.

Add the same data directory to a fitting profile with the Robert/V18 female
body from Requiem Visuals. Enable the base add-on and load its English
override after it. On a female Dunmer, add the dress through the console
and equip it from the inventory.

```text
player->AddItem "req_linen_dress_block" 1
```

На скрещённых ногах расходится ткань на коленях. При спринте и в части
переходов на скамью ноги проходят сквозь юбку. Вариант посадки с ногами
вперёд можно сравнить в конце ролика и на кадре 8. Результаты проверки
относятся к этой длине и женской модели данмерки.

The cross-legged lap, sprint and some bench transitions show intersections.
The end of the video and Blender frame 8 show the separate legs-forward
cushion pose. [Measurements and motion checks](../../../../DESIGN/CHARACTER_VISUALS.md#calf-length-dress-block--2026-11-26).

Манекен основан на женском теле Robert в адаптации Moranar. Геометрия,
UV и льняная текстура платья сделаны для этой примерки. Для сравнения на
фотографиях использована обычная юбка Galleo для Robert. The dress uses
a newly made mesh and texture. The photographs include the Galleo common
skirt as a fit reference. [Robert / Moranar credits](openmw/THIRD_PARTY_LICENSES/RobertBodyDerived.txt) ·
[Galleo’s Good Clothes for Robert](https://www.fullrest.ru/files/quothoroshaya-odejdaquot-10-ili-galleo_good_clothes_rb_10).
