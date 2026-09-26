# User Interface

Requiem имеет собственные UI extensions
и не должен предполагать использование только vanilla Morrowind UI.

Совместимость с OpenMW UI и Interface Reimagined важна.

## Class selection flow — established design

После Socucius используется custom class selection flow.

Первое vanilla class window может сохраняться
только для class name / технических нужд,
с отдельным информационным объяснением.

Gameplay class profile определяется custom system.

Custom class setup — CURRENT BASELINE:

- 3 Major skills;
- 1 Minor skill.

Количество Major/Minor skills configurable через соответствующие developer/settings mechanisms.
Прежние 3 Major + 3 Minor не являются обязательным canonical setup.

В тестах вариант с 1 Major skill также работал.

Custom menu должен позволять задавать class name.

Predefined classes — PLANNED / requested.

## Race attributes — established design

Male и Female одного race имеют одинаковые attributes.

Ориентир общего стартового диапазона характеристик:

примерно 25–35 для большинства attributes,
включая Personality и Luck.

Жёсткая одинаковая сумма между расами не требуется.

Ориентировочный total range:
235–245.

Конкретная таблица рас была ранее утверждена;
не генерировать новую таблицу самостоятельно.

## Birthsign UI — PLANNED / established direction

Birthsign selection должен показывать
полное описание эффекта и его icon,
по аналогии с подходом Magic Window Extender.

## Stats Window Extender

Stats Window Extender уже используется.

Он должен показывать,
как минимум,
magicka regeneration bonus.

Планируется / предполагается расширение,
чтобы показывать больше derived information
и summary attribute bonuses.

## Inventory Extender — established direction

Weapons:

показывать damage с учётом
STR / AGI Requiem bonuses.

Ammo damage показывать отдельной строкой.

Armor:

показывать adjusted / effective worn armor weight
в списке и tooltip,
если соответствующая Requiem система активна.

Carry:

UI должен показывать maximum carry capacity.

## Perk menu — CURRENT DECISION

Perk menu больше не должен открываться
через старое menu action.

Он должен открываться отдельной клавишей.

Эта клавиша должна задаваться в settings.

## Equipment upgrade menu

Equipment upgrade UI должен использовать
новый Requiem visual style,
а не старый разрозненный UI.

## Interface Reimagined compatibility — IMPORTANT

При изменении dialogue / inventory / stats / class UI
нужно отдельно проверять совместимость с Interface Reimagined.

Не удалять и не заменять его UI behavior случайно.

Ранее попытки изменить dialogue UI
приводили к тому,
что Interface Reimagined визуально отключался.

Считать это compatibility risk.

## Dialogue UI

Отдельно обсуждалось удаление disposition / relationship bar.

Это направление требует аккуратного implementation review.

Не считать простое скрытие элемента безопасным,
если оно нарушает Interface Reimagined.
