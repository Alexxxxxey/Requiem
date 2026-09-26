# Alchemy

Alchemy в Requiem должна быть самостоятельной progression system,
а не просто vanilla Morrowind alchemy с изменёнными числами.

Не предполагать автоматически, что Intelligence или Luck участвуют
в силе зелий.

## Ingredient classification — FINAL direction

Еда не должна использоваться как алхимический ингредиент.

Пример принципа:
хлеб не должен использоваться для варки зелий.

Отдельно различаются:

- genuine alchemical ingredients;
- Food;
- Alcohol;
- gemstones;
- smithing / crafting resources;
- other resources.

Gemstones должны рассматриваться как Misc / отдельный ресурс,
а не как обычные алхимические ингредиенты.

Smithing resources также не должны случайно попадать в alchemy.

При этом не менять record type предметов без отдельной необходимости:
существующая классификация/маршрутизация может использовать внутренние
Requiem tags вместо массового технического преобразования записей.

Последний принцип:
сохранять оригинальные record types там, где это безопаснее для
совместимости, а gameplay-классификацию определять Requiem-системой.

## Canonical potion catalog — CURRENT IMPLEMENTATION BASELINE

Рабочей базой canonical potion catalog был принят:

v0.96z80c

В текущем проходе используется каталог примерно из 150 обычных
canonical potions.

Alcohol, Skooma, unique/quest potions и poisons не следует автоматически
перестраивать по правилам обычных canonical potions.

## Potion tier gating — CURRENT DESIGN

Используется принцип:

FinalTier = min(IngredientCap, ApparatusCap, PerkCap)

То есть доступный tier ограничивается одновременно:

- ингредиентами;
- аппаратом;
- progression/perk gate.

Не обходить эту систему отдельной скрытой формулой.

## Mortar progression — CURRENT DESIGN

Mortar задаёт один из основных tier caps.

Используемые ступени:

- Cheap;
- Standard;
- Quality;
- Exclusive.

Точные соответствия числовым tier значениям должны браться
из актуального balance/data implementation, а не придумываются
из документации.

## Alchemy perk progression — CURRENT DESIGN

Основные progression thresholds текущего прохода:

- 5
- 25
- 50
- 75

Существуют четыре основных progression perks / gates,
связанных с этими уровнями Alchemy.

Не создавать дополнительную пятую обычную ступень без отдельного решения.

## Apparatus roles — PARTIALLY DEFERRED

Mortar уже имеет важную progression/gating роль.

Более сложное разделение ролей других apparatus обсуждалось, включая идеи:

- Calcinator → magnitude;
- Retort → duration;
- Alembic → purity.

Не считать все эти роли окончательно реализованными,
если актуальный код/более новая документация этого не подтверждает.

## Continuous potion strength — DESIGN DIRECTION / REVIEW

Обсуждалась система, где готовые и самодельные зелья существуют
не только как несколько дискретных vanilla tiers,
а могут находиться на общей более непрерывной шкале силы.

Также обсуждалось влияние конкретных ingredients отдельно на:

- magnitude;
- duration.

Это направление требует согласования с canonical potion catalog
и не должно автоматически заменять текущую реализацию без отдельной задачи.

## Potion stacking — UNTESTED unless confirmed later

Изменения, связанные с запретом бесконечного stacking одинакового
potion effect, ранее были сделаны после точки, когда пользователь
уже не мог их протестировать.

Поэтому не считать эту часть TESTED без нового явного подтверждения.

Общий design intent:
одинаковый эффект не должен бесконечно складываться сам с собой.

## Alchemy transformations / mutations — PLANNED

Планируется отдельная ветка permanent body transformations,
вдохновлённая Skyrim Requiem.

Рассматривавшаяся progression structure:

Alchemy 25:
- Night Vision

Alchemy 50:
- Regeneration

Alchemy 75:
- Immunization
- Fortified Muscles / Укреплённые мышцы

Alchemy 100:
- Alchemical Intellect / Алхимический интеллект

Для transformation perks нужны не только perk points,
но и специальные / редкие ingredients.

Конкретные ingredient costs должны храниться в данных и не должны
придумываться заново без отдельного решения.

## Fortified Muscles — PLANNED semantic rule

"Укреплённые мышцы" должен усиливать:

Strength.

Не подменять этот эффект другим derived parameter.

## Alchemical Intellect — PLANNED semantic rule

"Алхимический интеллект" должен усиливать:

Intelligence.

## Night Vision transformation — PLANNED

После permanent transformation Night Vision предполагается как toggle.

Он не должен иметь:

- ограниченную duration;
- Magicka cost;
- Fatigue cost.

До получения transformation обычные potions/spells Night Eye
остаются отдельными временными средствами.

## Alchemy UI

Alchemy window должен иметь фиксированный,
контролируемый layout.

Текст не должен наезжать на другие UI blocks.

Не ухудшать читаемость UI ради отображения дополнительных данных.
