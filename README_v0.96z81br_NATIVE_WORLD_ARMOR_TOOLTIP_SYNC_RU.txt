Morrowind Requiem v0.96z81br — Native World Armor Tooltip Sync (RU DEBUG)

Основа: v0.96z81bq Native World Tooltip Authority.

Что изменено
============

1. Нативный tooltip брони OpenMW теперь получает финальную Requiem-защиту через
   Combat.getSkillAdjustedArmorRating.

2. Для живого экземпляра брони в это значение включён per-instance множитель
   улучшения кузнецом (tempering). Износ по-прежнему не влияет на защиту Requiem.

3. Внутренний getEffectiveArmorRating оставлен независимым от UI-хука, поэтому
   tempering применяется ровно один раз и боевая математика не удваивает бонус.

4. Inventory Extender / Requiem display stats сохраняют прежнюю семантику:
   fullConditionArmorRating = базовая защита после навыка/класса,
   armorRating = финальная защита с tempering.

5. Native World Effect Tooltip Authority из z81bq сохранён без изменения:
   Food/Potions/Alcohol показывают Requiem-эффекты, неизвестные INGR не раскрывают
   случайно ванильные алхимические эффекты при fWortChanceValue=0.

Ограничение оружия
==================

OpenMW 0.51 строит стандартный tooltip WEAP непосредственно из read-only полей
WeaponRecord (chop/slash/thrust). Lua API умеет создавать новый Generated weapon
record, но не умеет переопределить существующий WEAP record с тем же ID. Поэтому
точный Requiem-урон существующего оружия нельзя безопасно подставить в нативный
world-tooltip только Lua-хуком, как это сделано для брони.

Inventory Extender по-прежнему показывает точный динамический Requiem-урон оружия.
Для нативного world-tooltip оружия нужен отдельный plugin-level pass по WEAP records.

Стоимость
=========

Стандартный tooltip показывает поле value самой записи предмета. Если Requiem
реально переопределяет base record value, tooltip автоматически покажет новое
значение. Динамическая цена покупки/продажи у торговца (Speechcraft, disposition,
перки и т.п.) остаётся отдельной торговой величиной и в world-tooltip не подменяется.

Тест
====

Навести прицел на обычную и улучшенную кузнецом броню в мире и сравнить Armor
с Requiem tooltip в инвентаре. Для улучшенной вещи значения должны совпадать.
