# Food and Alcohol

Food и Alcohol являются отдельными gameplay systems.

Не смешивать их с обычной Alchemy.

Базовый основной food/drink pool строится прежде всего на:

- Morrowind;
- Tribunal;
- Bloodmoon.

OAAB / Tamriel Data использовать для этой системы только умеренно,
если конкретный item действительно нужен.

## Food — FINAL system rule

Food effects разделяются на эксклюзивные категории.

Одновременно может действовать только один источник каждой категории.

Если игрок ест новый предмет той же категории:

- предыдущий эффект этой категории полностью заменяется;
- duration запускается заново от нового food item.

Эффекты разных food categories могут действовать одновременно.

Это не обычный potion stacking.

## Food tooltip — IMPLEMENTED direction

Food должен показывать свои Requiem effects в обычном inventory tooltip.

Игрок не должен видеть бессмысленное "???" вместо известных
Requiem food effects.

## Known accepted food examples

Зафиксированные примеры текущего design:

Meat:
- +15 Carry Weight.

Некоторые food/resource categories используются для resource regeneration,
например отдельные категории для Magicka/Fatigue restoration.

Точные списки категорий и числовые значения брать из актуальной
food database / более специализированной документации.

Не придумывать новые food categories в этом файле.

## Alcohol — FINAL architecture

Alcohol механически отделён от Food.

Отрицательные последствия алкоголя зависят от общего:

Alcohol Level

а не от уникального набора отрицательных эффектов каждого напитка.

Обычный алкогольный напиток может иметь собственный положительный эффект,
вдохновлённый его vanilla identity.

Но обычные alcohol bonuses не должны напрямую менять базовые attributes
без отдельного специального решения.

## Alcohol severity — CURRENT ACCEPTED BALANCE

Текущий принятый вариант соответствует v0.96z81bz.

Падение / тяжёлые incapacitation-like последствия происходят
только на тяжёлой стадии:

Alcohol Level 75+

Сильное опьянение ниже этой конечной стадии всё ещё должно позволять
персонажу участвовать в бою, хотя и с умеренными penalties.

## Skooma / drugs

Skooma и аналогичные drugs не являются обычной Food/Alcohol системой.

Не маршрутизировать их автоматически как обычный алкоголь.

## Status

Основной food/alcohol branch ранее был признан закрытым для текущего прохода.

Не начинать его крупную переработку без отдельного нового решения.
