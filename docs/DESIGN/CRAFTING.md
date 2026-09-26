# Crafting and Smithing

Smithing / crafting является собственной Requiem system.

Crafting Framework может использоваться как compatibility/data foundation,
но основной пользовательский crafting runtime/UI Requiem
не обязан использовать стандартное Framework window.

## Crafting UI — CURRENT DECISION

Requiem использует собственный crafting UI.

Preview результата должен быть виден постоянно,
а не исчезать из-за выбора отдельных controls.

UI должен явно разделять:

- required ingredients/materials;
- result;
- tool requirements;
- perk/skill requirements.

## Crafting data

Native crafting использует canonical recipe data,
включая `crafting_recipe_data.lua` или его актуальный successor.

Craft execution, material deduction и Smithing XP
контролируются Requiem system.

## Smithing skill role — FINAL direction

Armorer / Smithing используется для:

- crafting;
- tempering / upgrading.

Обычный repair XP не должен засчитываться как Smithing progression.

## Dismantling — REMOVED

Dismantling не является частью текущего crafting design.

Не добавлять его обратно без отдельного решения.

## Smelting — CURRENT DECISION

Smelting:

- не требует Armorer skill;
- не даёт Smithing XP — `FINAL`.

Темп роста Smithing будет балансироваться отдельно позже.

Implementation status: статически найденный путь `awardXp` после smelting
остаётся `POSSIBLE REGRESSION`; требуется runtime-проверка или отдельное исправление code path.
См. [audit item I8](../DOCUMENTATION_STATUS.md#i8--smelting-xp).

Материальные ratios и конкретные recipes должны браться
из canonical recipe data.

## Material vs perk — FINAL architecture

Physical material и required smithing perk —
это разные понятия.

Количество реальных materials может быть больше,
чем количество perk branches.

Не использовать material name как автоматический substitute
для smithing perk.

## Upgrade rules — FINAL architecture

Item upgrade rules должны уметь хранить:

- smithing.allowed;
- requiredPerks;
- requiredMaterials.

Поддерживаются несколько required perks/materials,
если предмет этого требует.

Artifacts могут требовать больше одного perk.

## Non-upgradeable items

Некоторые предметы могут быть явно запрещены для upgrading/crafting.

Например bound weapons:

- material identity может быть Daedric;
- bound = true;
- smithing.allowed = false.

Physical/material classification не означает автоматически,
что предмет можно ковать или улучшать.

## Perk tree structure — CURRENT DECISION

Medium Armor и Heavy Armor crafting branches
не должны быть слиты в одну огромную ветку.

Ранее объединение было опробовано и отменено.

Держать их отдельными branches.

## Adamantium — CURRENT DECISION

Отдельного Adamantium perk быть не должно.

По решению пользователя после проверки I6 текущая реализация принята как правильная.
Для самостоятельного crafting и tempering Adamantium требуется perk
«Сложные металлы» / Complex Metals: `requiem.smithing.dwemer`, capability key `complex_metals`.
Прежнее правило Fundamentals + high Smithing skill заменено этим решением;
одних Smithing Fundamentals даже при высоком навыке недостаточно.

Crafting дополнительно требует recipe knowledge `adamantium_smithing`
и базовый Smithing / Armorer 75 / 80 / 85 для simple / normal / complex recipes.
Значения берутся из централизованного balance config.

Tempering использует общие ступени качества по базовому Armorer;
отдельного Adamantium skill gate 75 в этом пути нет.
Остальные item policy, tool/material requirements и дополнительные artifact gates сохраняются.
Платные NPC services обходят требования к перкам и навыку игрока;
при crafting также обходят требования к recipe knowledge игрока.

Design status: `DECIDED`. Implementation status: `IMPLEMENTED` — обе цепочки
статически прослежены до проверок допуска в коде `a448627`.
Runtime test status: `UNTESTED` в рамках этой проверки; нового игрового теста не проводилось.
См. [audit item I6](../DOCUMENTATION_STATUS.md#i6--adamantium-capability-gate).

## Smithing books — FINAL

Кузнечные perks можно получать без обязательного чтения smithing books.
Smithing books используются как knowledge gate для открытия соответствующих recipes.

Perk acquisition != recipe knowledge.
Recipe `hasSmithingKnowledge` gate соответствует этому правилу.

Не выдавать эти книги автоматически игроку на старте.

World placement книг остаётся отдельным отложенным проходом.

## Smithing tools — CURRENT DECISION

Crafting UI поддерживает selectable smithing tools.

Tool является technical gate,
а не случайным bonus/chance modifier.

Принятая progression idea:

- novice → 0;
- mercenary → 25;
- master → 50;
- grandmaster → 75;

Cyrodiil hammer:
- universal / special case.

Tool charges не должны расходоваться только из-за проверки gate.

## Material sourcing

По возможности использовать существующие материалы из:

- vanilla;
- Simply Mining;
- Tamriel Data;
- OAAB;

вместо создания лишних новых material records/models.

Не добавлять новый ресурс только потому,
что можно было бы сделать отдельную модель.
