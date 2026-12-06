# Crafting and Smithing

## Paid enchanters — 2026-11-12

DECIDED / IMPLEMENTED. В игре 15 платных зачарователей. Основы, опытный зачарователь и эксперт работают с душами до 60, 120 и 180 соответственно. У каждого есть общие чары своей и предыдущих ступеней плюс личная специализация. После запрета 13 ноября трое мастеров знают все 53 чары с подтверждёнными предметами для разбора и работают с душами до 600. На совместимом предмете мастер накладывает один эффект полной силы или два по 60% каждый. Посохи и чары при использовании принимают один эффект. Перезарядка принимает подходящую душу любой силы.

С 3 декабря в Cities Lite у каждого из этих 15 зачарователей есть рабочий стол. Активация поверхности открывает личное зачарование, перезарядку и изучение чар. Доступные действия, сила и известные эффекты берутся у самого персонажа. Пункт зачарования в разговоре открывает платный заказ у собеседника с его набором чар, пределом души, ценой и условиями доступа. [Расстановка и проверка](REQUIEM_CITIES.md#personal-enchanting-tables).

### Мастера и доступные зачарования

| Мастер | Где найти | Условие для зачарования и перезарядки |
|---|---|---|
| Фольмс Мирель | Кальдера, Гильдия магов | Действующий член Гильдии магов, «Волшебник» (Wizard), восьмой ранг, или выше |
| Галар Ротан | Садрит Мора, вход в Дом совета Телванни | Действующий член Дома Телванни, «Мастер» (Master), восьмой ранг, или выше |
| Элберт Нермарк | Морнхолд, Зал ремесленников | Доступен независимо от членства |

Галар уже работает при Совете и рассказывает о зачарованных двемерских центурионах. Его мастерство в Requiem — назначение для этой услуги. В исходных данных у Гильдии «Волшебник» занимает восьмую ступень, у Телванни «Волшебник» — седьмую, «Мастер» — восьмую. Повышение и восстановление после исключения вступают в силу при следующем обращении. У Фольмса и Галара условие проверяется при открытии меню и ещё раз перед оплатой. Квестовые реплики, торговля, обучение и иные услуги сохраняют оригинальные условия.

### Общие знания младших ступеней

| Начиная со ступени | Общие чары |
|---|---|
| Основы | Увеличение здоровья и запаса сил, переносимый вес, сопротивление холоду |
| Опытный | Щит, урон огнём и холодом, сопротивление огню, увеличение магии |
| Эксперт | Урон электричеством, сопротивление электричеству и магии, регенерация магии и здоровья |

| Зачарователь | Где найти | Ступень | Специализация сверх общих знаний |
|---|---|---|---|
| Танар Ллерви | Альд’рун, Гильдия магов | Основы | Холод, посох Ледяного ветра |
| Марен Уварен | Тель Арун, частная мастерская | Основы | Передвижение, регенерация запаса сил, ядоустойчивость |
| Гальбедир | Балмора, Гильдия магов | Опытный | Регенерация магии, сопротивление электричеству и посох захвата души |
| Янанд Маулиниэ | Вивек, Гильдия магов | Опытный | Регенерация здоровья, удешевление Восстановления и Иллюзии, посохи успокоения |
| Аленус Венду | Тель Вос, Башня услуг Телванни | Опытный | Удешевление Изменения, передвижение и посох Обузы |
| Дабиэнн Морнардл | Садрит Мора, Гильдия магов в Волверин Холле | Эксперт | Разрушение, боевые посохи огня и молнии |
| Баруси Веним | Тель Арун, жилые помещения башни Телванни | Эксперт | Стихийные посохи |
| Одениан Валиус | Вивек, мастерская Телванни | Эксперт | Скрытность, иллюзии, страх и сон |
| Хлендриса Селет | Тель Увирит, дом Селет | Эксперт | Общий репертуар эксперта. Появляется после развития крепости по исходному сюжету |
| Ллетер Вари | Альд’рун, частная мастерская | Эксперт | Блокирование |
| Миун-Гей | Вивек, частная мастерская | Эксперт | Скрытность, короткие клинки, луки и замки |
| Фарас Тирано | Призрачный Предел, нижний уровень Башни Рассвета | Эксперт | Отпугивание нежити и солнечные посохи |

Из обычных храмов и Имперского культа платное зачарование убрано. Фарас обслуживает гарнизон Призрачного Предела. В Молаг Маре нового зачарователя нет. Куорвинн сохраняет обучение. [Эффекты, закрытые для заказа](ITEMS.md#found-only-enchantments--2026-11-13) · [53 эффекта и предметы для разбора](../audits/ENCHANTMENT_TRANSFER.md#действующий-список) · [Настройки репертуаров](../../scripts/Requiem/balance_config_enchanters.lua) · [Проверки](../KNOWN_ISSUES.md#paid-enchanter-checks--2026-11-12).

## Projected item descriptions — 2026-11-02

DECIDED / IMPLEMENTED. Use the [shared item card](UI.md#inventory-and-crafting-item-cards--2026-11-02) for smithing, tempering, cooking and enchantment creation. Meals retain weight and value beside their effects. Enchanting quotes the finished item's value and charge. Tempering displays projected defense or damage, value and weight, retaining the enchanted item's effect descriptions.

The enchanting result now shows the finished charge pool on the shared blue
bar with a gold segment for one use, or one labeled second for channels.
The read-only quote uses current weapon discounts and fixed active-apparel
prices. Permanent effects have no charge bar. [Checks](../KNOWN_ISSUES.md#shared-enchantment-charge-bars--2026-11-03).

The two-column creation summary takes 114 logical pixels while the selection is incomplete. A ready recipe adds the scrollable finished card, 160–240 pixels depending on the available height, and the applicable price line. The item, soul and effect lists use the rest.
The charge bar aligns with the title and is capped at 260 logical pixels.

2026-11-08 reading-space follow-up IMPLEMENTED: smithing, tempering and cooking
also target260px result cards and grow their panel/shell before handing leftover
height to recipe rows. Compact layers retain bounded scrolling and existing
minimum content sizes. The common charge bar uses resource_meter's HUD frame.
Profiled layout/charge models TESTED / PASS; native new appearance UNTESTED.
No crafting, balance/config, price/availability or current-save change.

## Smithing hub title and NPC catalogues — 2026-10-31

2026-11-08 IMPLEMENTED: world cards and actual contextual actions share native
iMaxActivateDist and the same camera/surface metric. Separate per-action reach,
distance-gray rows and Move closer are superseded. Other permissions remain.
[Shared range contract](OPENMW_UI_EXTENSION.md#complete-world-actions-across-reach-boundaries--2026-11-08).

FIX IMPLEMENTED; focused actual hub/service and keyboard/geometry models
TESTED / PASS; native post-restart rendering UNTESTED. Screenshot093 shows the
long NPC service explanation clipped in the compact hub's single-line heading.
Use existing short localized `NpcSmithingTitle` / `SmithingHubTitle` there;
the action rows describe the available operations. Keep shared context-window
geometry, detailed service descriptions, routing, payments and input unchanged.
[Acceptance](../KNOWN_ISSUES.md#trainer-limit-and-npc-services--2026-10-31).

Paid enchanters now use the [individual repertoires and perk limits](#paid-enchanters--2026-11-12). The smithing service still works as follows.

- All NPC smiths offer the shared available smithing/resource recipe catalogue.
  In service mode `recipeUnlocked` bypasses player books/perks, and
  `recipeStatus` bypasses player skill and hammer requirements. Existing record
  availability, ingredients and service gold checks remain. See
  [smithing_crafting_ui](../../scripts/Requiem/smithing_crafting_ui.lua) and
  [crafting_recipe_catalog](../../scripts/Requiem/crafting_recipe_catalog.lua).

Personal crafting and enchanting continue to use the character’s own knowledge and perks.

DECIDED (2026-11-14, extended2026-11-15), pending implementation. The five Ashlander camp traders may make and temper chitin armor and weapons to order using implied hand tools. Their commissions require no placed anvil, forge or tool. This exception concerns paid chitin crafting and tempering in the camps. The [workshop and clientele audit](../audits/SMITHING_WORKSHOPS.md#кто-принимает-заказы) names all five and distinguishes confirmed equipment from proposed access for the other smiths.

DECIDED / NOT IMPLEMENTED (2026-11-15). Commissioned crafting and tempering
are offered together by every selected smith, within that smith's material/item
specialization. Do not create a tempering-only provider category. The current
working list has37 providers, including workshops that still need equipment;
individual knowledge, skill and access assignments remain to be finalized.
Existing item-type tempering prohibitions remain; resource processing is a
separate service question. The Ashlander hand-tool exception covers both
services for chitin equipment. Discussion/documentation only until the user
separately authorizes game changes.

DECIDED / NOT IMPLEMENTED (2026-11-15). Remove commissioned crafting,
tempering and resource processing from Wayn, Yambagorn gro-Shulor and Orero
Omothan. They have anvils but no forges; do not plan new forges, chimneys or
replacement outdoor workshops for them. Keep their other services and placed
anvils. This does not change personal station rules. The proposed roster now
has17 public smiths,5 Ashlander crafters,15 restricted providers and14 NPCs
without smithing commissions. Other access assignments remain proposals.
The user explicitly keeps this work at roster/design discussion: do not apply
these service or building changes in game until separately instructed.

2026-11-15 workshop geometry audit TESTED in native OpenMW: none of the13
ordinary indoor forges has a visible connected smoke duct. Sabrina's stove and
corresponding exterior chimney are present; Sirollus has an interior chimney,
whose route to an exterior outlet is unconfirmed. Tuveso's central ceiling
opening is not a confirmed route outside the Skar complex. The
[smoke-extraction audit](../audits/SMITHING_WORKSHOPS.md#дымоотвод-в-помещениях--2026-11-15)
records every site and proposed indoor/outdoor treatment. Construction,
relocations and new station/service gates are NOT IMPLEMENTED; these proposals
do not change the current catalogue or the Ashlander decision.

## Hammer use and companion selectors — 2026-10-30

DECIDED / IMPLEMENTED; actual tool/PLAYER/GLOBAL transaction models TESTED / PASS;
native gameplay UNTESTED. Enable native
hammer-use consumption for successful personal crafting and tempering. Spend
one use per completed recipe action (including a multi-item output batch) or
improvement, on the concrete selected hammer. Never spend for previews, rejected
requests, ingredient failures, NPC services or resource processing. Split a
stack before changing its selected copy's native condition; only the exhausted
copy is removed. Keep costs in central smithing tool config and reuse the
existing tools/global transaction owners. Current protected-item completion
must acknowledge the actual improvement before spending its use.

perks.smithing.tools.consumeUseOnCraft/consumeUseOnTemper=true; useCost=1.
Inventory display and authority use the same most-used eligible concrete copy.
Native condition writes run in GLOBAL; the existing equipment durability reset
only covers weapons/armor and never refills repair tools. Exact-instance use
receipts retain accepted wear and any detached stack remainder across current
saves/retries without repeating result/material creation. A vanished ambiguous
handle returns remaining copies and reports failure instead of substituting a
different tool. Protected PLAYER saves retain the pending identity/target and
completed ledger token; GLOBAL can replay the paid material acknowledgement,
never the payment request. Crafting saves retain pending result/XP receipts.
Load closes transient windows; resumed transactions do not reopen them. No
old-save migration or new transaction owner.

Material tabs, visible result cards and right-side hammer selectors are
defined in [UI](UI.md#crafting-companion-tool-windows--2026-10-30). Source code
previously only checked tools and explicitly disabled use consumption; this is
an authorized change to that behavior, with no recipe/skill/perk/XP rebalance.

## Complete tool test grant — 2026-10-30

IMPLEMENTED; scoped starter model and grant-block smoke TESTED / PASS; native
issuance UNTESTED. The existing cumulative alteration_test_starter_global grants
one of each original Morrowind lockpick/probe (six of each, including Skeleton
Key and Bent Probe), plus all five hammers from the existing smithing catalog.
The later user request replaces enumeration of all loaded tool records with
an explicit original-record list. Tribunal/Bloodmoon add no lockpicks/probes;
external additions and the technical wrench visual are excluded. Repair prongs
are not smithing hammers. No new bootstrap, skill/perk grant, duplicate
receipt, charge normalization or third-party edit.

Central magic.alteration.testBootstrap.toolTestGrantCount=1 controls quantity.
The same config's originalSecurityToolIds holds the12 verified base-master IDs;
replacements of those IDs remain valid, additional mod records are not selected.
Keep existing onPlayerAdded timing: completed chargen and at least0.75 seconds
of unpaused updates. Current loads can grant another copy, intentionally allowed
for this temporary test stock. No save migration. Full restart/load is required
to run the updated source. [Checks](../DEVELOPMENT.md#probe-popup-and-original-toolbook-stock--2026-10-30).

## Inventory hammer menu — 2026-10-29

DECIDED / IMPLEMENTED; actual ItemUsage/PLAYER hub model TESTED with mocked
OpenMW APIs; native interaction UNTESTED. All hammers in the existing central
smithing tool list open Craft / Temper / Process resources from inventory.
Inventory closes first; this entry is available independently of the portable
hotkey setting. Reuse the current hub, personal crafting/processing and tempering
controllers, including their material, tool, skill, perk and knowledge gates.
Existing automatic/tool selection remains unchanged. Repair prongs keep the
repair-disabled message; NPC use opens no player UI. Repeated activation cannot
stack a second hub over existing smithing/crafting. RU/EN adds a hammer-specific
caption; native repair stays suppressed. No balance or persistent-state changes.
[UI lifecycle](UI.md#inventory-crafting-entry-points--2026-10-29).

## Sanguine Martial Craft tempering — 2026-10-19

IMPLEMENTED / actual rules/preview/GLOBAL/current-state cache models TESTED /
native gameplay UNTESTED. [Item contract](ITEMS.md#sanguine-artifacts--2026-10-19).
A worn personal Smithing Improvement bonus changes only the excess tempering
multiplier: `1 + (ordinary - 1) * (1 + bonus/100)`; Martial Craft bonus5%.
Do not change base Armorer tier selection, maxTier, item permission, perk,
knowledge, selected hammer or material requirements. Fixed multipliers and
paid NPC service results are unaffected. Preview, request and GLOBAL validation
use the same formula, rechecking current worn effects. Existing ledgers/variants/
cache persist the result after removal and save/load. A stronger result at the
same tier may be applied with ordinary costs, without downgrade/repeat stacking.
No new save schema or old-save migration.
## Projectiles craftable but not temperable — 2026-10-19

DECIDED / IMPLEMENTED / focused automated models TESTED; native menus/gameplay
UNTESTED. All MarksmanThrown, Arrow and Bolt records are ineligible for smithing
improvements, including enchanted and external records. The final equipment
policy and smithing resolver agree; GLOBAL apply-variant/protected-material
handlers reject these types before creating records, spending materials or
charging for NPC services. Existing crafting recipes remain available, including
the26 reviewed thrown recipes and their14 OAAB/TD gap-fill items. No dependency
changes, new UI strings or old-save migration. Current save/load remains on
existing owners. Improving projectiles is deferred until a separate decision.
[Decision](../DECISIONS.md#2026-10-19--centurion-darts-full-g-damage-and-no-projectile-tempering--decided--implemented).

## Solvistapp keeps native quest identity — 2026-10-18

DECIDED / IMPLEMENTED / actual metadata/smithing/poison rule models TESTED /
native quest gameplay UNTESTED. Solvistapp's human-curated equipment entry adds
only `preserveRecordId=true`. Existing tempering/coating owners retain the native
ID for `HitOnMe Solvistapp`, with ordinary material/perk/physical rules; no artifact
flag or Legendary requirement. Sunder/Keening/Fork already inherit identity
preservation from artifact/scripted policy. Current saves use existing owners,
without old generated-item migration or dependency edits.
[Fifth-batch quest contract](ITEMS.md#fifth-ten-reviewed-unique-melee-weapons--2026-10-18).

## Lightweight book recognition — 2026-10-16

2026-11-08 IMPLEMENTED; focused models TESTED / PASS; native acceptance UNTESTED.
Ordinary world activation now picks up books without reading them. The same
lightweight registered listener receives RequiemSmithingBookOpened from actual
PLAYER Book/Scroll mode admission, instead of learning onActivated. Inventory
Use still reports through smithing_book_usage_global; saved/idempotent recipe
knowledge, technical perk requirements and the ordinary public graph are unchanged.
Merely giving/picking up a smithing book cannot grant knowledge.

IMPLEMENTED / actual import/reading/recipe-gate/current perk-owner save-load
models TESTED / native reading and save-load gameplay UNTESTED. Canonical
`crafting_book_index` owns the existing book definitions, ID map, tokens and
recognition function. World-book listeners and global inventory-use detection
import this small index without recipe/balance/equipment catalogs. The existing
`crafting_knowledge` module still eagerly exports complete ordinary definitions,
recipe arrays and the same recognition function/map for recipe consumers.
No lazy table proxy, second classifier, unlock rule, recipe, localization or
save format changes. Isolated LuaJIT retained ordinary-book listener memory is
1,567,095→28,079bytes; this is a model, not a native heap measurement.

Smithing / crafting является собственной Requiem system.

Crafting Framework может использоваться как compatibility/data foundation,
но основной пользовательский crafting runtime/UI Requiem
не обязан использовать стандартное Framework window.

## Crafting UI — CURRENT DECISION

Requiem использует собственный crafting UI.

Значок, название и характеристики будущего результата видны постоянно через
общий resultCard. Уточнение пользователя от2026-10-30: «всплывающий результат»
означает стандартное уведомление **после выполнения** «Создать» / «Улучшить».
Ошибочное изменение на hover-only preview отменено.

Дополнение2026-10-30 — DECIDED / IMPLEMENTED; scoped models TESTED / PASS;
native rendering UNTESTED. Для оружия результат ковки/улучшения и hover исходного
предмета используют компактный формат Inventory Extender: тип, один обычный урон,
стоимость, вес; без AP, дальности и списка обычных/силовых ударов. Общие функции
типа/урона принадлежат inventory_compact_stats. Улучшение показывает будущий урон
с коэффициентом future/current до округления; цену generated-варианта рассчитывает
существующий service_pricing, protected original-ID сохраняет цену инвентаря.
Вес не умножается; hover показывает фактическое состояние выбранного экземпляра.
[UI contract](UI.md#smithing-weapon-summaries--2026-10-30).

DECIDED / IMPLEMENTED; scoped models TESTED / PASS; native display UNTESTED.
После подтверждённого ответа существующей операции использовать
ui.showMessage(message, {showInDialogue=false}) для успеха и ошибки, даже пока
окно открыто. Это поддерживаемый OpenMW API: уведомление не попадает в нижележащий
Dialogue у кузнеца. Каждое сообщение содержит результат одной операции и её оплату;
встроенной строки, таймера и накопления серий больше нет. Существующий pending/token
guard ковки отбрасывает посторонние и повторные ответы; XP/транзакции не меняются.
Существующие RU/EN сообщения используются без изменения.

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

2026-10-11: `IMPLEMENTED` — native processing accepts Armorer 0 and bypasses
Smithing XP; optional CF preview/finalize also compute zero. Focused actual-module
models `TESTED`; native gameplay `UNTESTED`. CF's minimum recipe level 1 remains
an adapter limitation. I8 stays `TODO / NEEDS COMPLETION` for the broader audit
of all skills and XP sources; this fix does not establish their correctness.
See [audit item I8](../DOCUMENTATION_STATUS.md#i8--smelting-xp).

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

По явному решению пользователя текущая структура кода принята как правильная:
Medium Armor и Heavy Armor используют общую crafting branch (`branch='heavy'`).

Путь: Smithing Fundamentals → Bone Armor → Complex Metals → Ebony → Daedric.
Light branch остаётся отдельной: Smithing Fundamentals → Chitin → Dreugh → Glass.

Прежнее требование разделять Medium и Heavy branches заменено этим решением.
Design status: `DECIDED`. Implementation status: `IMPLEMENTED`.
I5 — `RESOLVED` на уровне соглашения; нового runtime test result нет (`UNTESTED` в рамках review).
См. [audit item I5](../DOCUMENTATION_STATUS.md#i5--medium--heavy-crafting-branches).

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

Обычная игра не выдаёт эти книги автоматически на старте. Явное указание
пользователя от2026-10-30 вводит временное исключение для тестирования:
включить существующий `crafting.debug.grantAllSmithingBooksOnStart`, выдающий
физические копии всех16 канонических книг из `crafting_records.books`.
Выдача не отмечает книги прочитанными и не открывает рецепты; знания по-прежнему
получаются чтением, а требования навыков/перков остаются прежними.
IMPLEMENTED / actual book-grant/read/knowledge models TESTED / PASS; native
issuance UNTESTED. Uses the already registered smithing_book_usage_global owner.

World placement книг остаётся отдельным отложенным проходом.

## Smithing tools — CURRENT DECISION

Crafting UI поддерживает selectable smithing tools.

2026-10-30 — IMPLEMENTED / scoped models TESTED / native appearance UNTESTED:
creation and tempering show all five hammer types as vertical choices, now moved
to the right-side companion window described above. Keep tool availability/requirements, preferred selection,
hover and existing authoritative validation; remove inline arrow cycling. Services
and resource processing remain tool-free. Successful personal actions now spend
hammer uses as described above; gate checks remain read-only.
[UI contract](UI.md#alchemy-tabs-and-vertical-tools--2026-10-30).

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

## Resource prices — 2026-10-12

DECIDED / IMPLEMENTED: user approved these base record values, before merchant
buy/sell multipliers. One owner: `balance.crafting.resourceValues`; native
`tools/build_resource_prices.py` expands the shared material/variant registry.

| Material | Raw resource | Ingot |
|---|---:|---:|
| Iron | 2 | 7 |
| Copper (provisional, 2026-12-06) | 5 | 10 |
| Steel | — | 20 |
| Silver | 25 | 50 |
| Gold | 100 | 200 |
| Orichalcum | 20 | 45 |
| Adamantium | 50 | 125 |
| Ebony | 60 | 150 |
| Dwarven metal | scrap20 / cog100 (unchanged) | 30 |
| Glass | 100 | — |
| Stalhrim | 200 | — |
| Coal | 5 | — |

All four silver ingots share50; all three gold ingots share200. Diamonds, other gems, powders and ordinary alchemy ingredient prices are
unchanged. Raw glass is used directly as the finished crafting material;
its100 follows refined malachite rather than raw malachite. Adamantium50/125
is our own tier between orichalcum and ebony. Coal5 uses charcoal as the price
reference; it remains the existing geological coal record.

Existing recipes/quantities remain: two ore per ordinary ingot; iron ingot+coal
per steel; one scrap per dwarven ingot or one cog per five. Base-value totals:
iron4→7, silver50→50, gold200→200, orich40→45, adam100→125, ebony120→150,
steel12→20, scrap20→30, cog100→150. This is a record-value comparison, not a
claim of merchant arbitrage after trade multipliers.

Patch only main Requiem.omwaddon:13 existing MISC ingot value fields and9 new
INGR raw-resource overrides copied from winning independent sources. Preserve
all other bytes: weights, names, models, icons, flags, native effects and world
refs. RU/EN contain no target overrides and inherit main prices unchanged.
Append Bloodmoon.esm to existing masters without changing prior indices for
the stalhrim override. Source mods and settings remain read-only. Ingredient
LOAD suppression inherits native values; its separate botanical/skin price
table does not overlap. Existing harvest/mining/ore builders preserve this patch.

Focused builder/preservation/idempotence checks TESTED; native record lookup
and current save/load coverage is in [handoff](../CHAT_HANDOFF_RESOURCE_PRICES.md).
Merchant quotes/UI appearance remain separate gameplay checks. No old-save
migration, fixture cleanup, ore placement, yield, regeneration or XP change.

## Material sourcing

По возможности использовать существующие материалы из:

- vanilla;
- Simply Mining;
- Tamriel Data;
- OAAB;

вместо создания лишних новых material records/models.

Не добавлять новый ресурс только потому,
что можно было бы сделать отдельную модель.

## Примерка простых колец — 2026-12-06

DECIDED / IMPLEMENTED. Все кузнечные кольца унисекс. Каждый дизайн использует одну форму на мужской и женской кисти. У простых серебряного и стального колец обод расширен. Для вида от третьего лица внутренний контур всех 15 колец повторяет три сечения указательного пальца Robert. На простом золотом кольце максимальный измеренный боковой и радиальный зазор по выборке сечений сократился с 0,252 до 0,048 единицы NIF.

IMPLEMENTED для примерки. По одному кольцу без камней из меди, железа, серебра, стали, золота и эбонита. На каждый металл приходится один предмет CLOT в выбранном языковом аддоне, одна модель лежащего кольца и одна иконка. Для получения в игре используется `player->additem "rq_ring_plain_copper" 1`. Для остальных металлов суффиксы `iron`, `silver`, `steel`, `gold`, `ebony`. Рецепты и стоимость будут определены после выбора моделей. Тестовые кольца весят 0,1, имеют нулевую цену и ёмкость зачарования.

Визуальная модель следует за костью указательного пальца соответствующей руки. Посадка рассчитана по сечениям мужской и женской кисти данмеров Robert для двух камер. Закрытая ячейка перчатки скрывает кольцо на этой руке. Игрок и NPC используют штатные ячейки колец. TESTED: загрузка NIF, чтение записей RU/EN, логика двух рук, переключение камеры, перчатка и восстановление после загрузки в Lua-тесте. UNTESTED: вид в самом OpenMW в движении, при сжатии кисти и на других типах рук.

Для вида от первого лица внутренний контур всех шести колец подогнан по трём сечениям согнутого указательного пальца, с зеркальной посадкой для второй руки. На кистях Robert в позе кулачной стойки максимальный измеренный зазор у золотого кольца уменьшился с 0,40 до 0,065 единицы NIF. Проверены обе руки, поза заклинания и кадры удара вне игрового окна. Золотой металл имеет более приглушённую основу RGB 185, 149, 96. [До и после на одном кадре анимации](../assets/smith_rings/fist_comparison.jpg).

[Шесть моделей](../assets/smith_rings/plain_rings.jpg) · [Посадка на кисть Robert](../assets/smith_rings/hand_fit.jpg) · [Модели для Blender, GLB](../assets/smith_rings/Smith_Rings.glb).

## Кузнечные кольца с камнями — 2026-12-06

Обод у всех девяти моделей плавно расширяется к низкой оправе. Золотое с бриллиантом получило форму небольшой печатки, у серебряного овальный лунный камень уложен поперёк пальца. Со стороны ладони обод остаётся узким. [Золотое кольцо до и после и на обеих моделях кисти](../assets/smith_rings/unisex_diamond.jpg).

IMPLEMENTED для примерки. Добавлены девять колец по двум листам концептов, с готовыми моделями камней Requiem. Для бриллианта использована безупречная огранка. Один и тот же камень встречается на разных металлах. У эбонитового кольца медная оправа. Предметы используют штатные ячейки колец, отображаются на свободной от перчатки руке и имеют отдельные модели для мира и иконки. Как у простых тестовых колец, масса 0,1, стоимость и ёмкость зачарования нулевые. Рецепты отложены до утверждения моделей.

| Оправа | Сочетания и ID |
| --- | --- |
| Сплошной ободок | `rq_ring_copper_garnet`, `rq_ring_silver_moonstone`, `rq_ring_gold_onyx`, `rq_ring_gold_diamond`, `rq_ring_ebony_garnet` |
| Два загнутых конца полосы | `rq_ring_copper_jade`, `rq_ring_silver_garnet`, `rq_ring_copper_onyx`, `rq_ring_silver_sapphire` |

TESTED вне игрового окна. Для 45 NIF проверены чтение, контакт камня с оправой и крепление оправы к ободу. Модели камней и оправ проверены на пересечения с кистями Robert с двух сторон, в исходной позе от третьего лица для обоих полов и в позах заклинания, кулака и удара на женской модели от первого лица. Проверены записи RU/EN и логика смены колец, рук, камеры и перчаток. [Все кольца](../assets/smith_rings/gem_rings.jpg) · [Бриллиант на пальце](../assets/smith_rings/gem_hand_fit.jpg).

## Общая посадка кузнечных амулетов

DECIDED / IMPLEMENTED. На одном персонаже в одной одежде все кузнечные амулеты занимают одинаковое положение. Одежда определяет ход шнура, точку подвеса и наклон. Для открытого торса используется базовая посадка соответствующего тела. Модель каждой подвески создаётся один раз с ушком в начале координат. Сборщик применяет к ней общие посадки из `tools/body_assets/amulet_clothing_fits.json` и выпускает готовые игровые модели. При замене амулета в том же комплекте меняется подвеска. При смене верхней одежды меняется посадка.

Передняя часть шнура укорочена по вырезу льняного платья Ахеммуза. На базовой посадке центр ушка поднят на 6,6 единицы NIF. Нижний край полумесяца теперь оказывается на открытой коже чуть выше каймы. На торжественном платье Телванни ушко поднято до 113,096 единицы NIF. Центр полумесяца находится на высоте 112,069, где прежде был вшит овальный камень. Эту точку подвеса и ход шнура задаёт профиль одежды для всех кузнечных амулетов. На этом платье шнур скрыт под стойкой сзади и по бокам, а короткий передний участок виден внутри выреза. Глубина и наклон определяются одеждой. TESTED на моделях, в исходной позе и пяти кадрах анимаций. [Высота подвески до и после](../assets/smith_amulets/copper_crescent_height.jpg).

## Примерка медного полумесяца — 2026-12-06

IMPLEMENTED. Первый амулет для примерки — медная пластина в форме полумесяца с пробитым ушком, медным колечком и кожаным шнуром. Команда `player->additem "rq_amulet_copper_crescent" 1`. Один предмет для обоих полов, обычная ячейка амулета. На игроке от третьего лица и на NPC амулет следует за верхней частью груди. При смене одежды выбирается форма шнура и наклон подвески для верхней видимой вещи. Для примерки использованы две модели торса Robert и 13 женских моделей нашей одежды. Кираса скрывает украшение. Масса 0,2, цена и ёмкость зачарования нулевые. Рецепт и экономику оставили до утверждения модели.

TESTED вне игры. У шнура, соединительного колечка и пластины проверены пересечения треугольников с телом и тканью в исходной позе и на отдельных кадрах стойки, шага, бега, кулачной стойки и скрытного шага. На 90 сочетаниях пересечений не обнаружено. Проверены все 16 NIF, записи RU/EN, текстуры и логика переодевания. UNTESTED в игровом окне. [Посадка без рубашки, на рубахе Зайнаб, льняном платье Ахеммуза и мантии шаманки](../assets/smith_amulets/copper_crescent_fit.jpg).

После игровой примерки на рабочей рубахе Эрабенимсун опущена верхняя петля шнура. На этой рубахе боковые участки опущены примерно на 2,8 единицы NIF, шнур огибает основание ворота. Высота подвески сохранена. Повторно проверены все 15 посадок на тех же кадрах. [Рубаха Эрабенимсун до и после](../assets/smith_amulets/copper_crescent_collar.jpg).

## Кузнечные амулеты без камней — 2026-12-06

IMPLEMENTED для примерки. В дополнение к медному полумесяцу выпущены все пять оставшихся эскизов из [листа концептов](../assets/jewelry_concepts/smith_amulets_plain.png). У каждого свой предмет CLOT в RU/EN, иконка и модель для мира. Игрок и NPC используют общую посадку одежды. Медная трубка сделана из полоски металла со швом и открытыми торцами, короткое ушко соединяет её с общим кольцом. Прототипы весят 0,2 и имеют нулевую стоимость и ёмкость зачарования. Рецепты будут определены после примерки.

| Название | ID |
| --- | --- |
| Железное звено | `rq_amulet_iron_link` |
| Серебряное перо | `rq_amulet_silver_feather` |
| Медная трубка | `rq_amulet_copper_tube` |
| Стальная развилка | `rq_amulet_steel_fork` |
| Эбонитовая капля | `rq_amulet_ebony_drop` |

TESTED вне игры. У пяти вещей проверены игровые модели, замена модели при смене амулета и пересечения с телом и тканью в 15 посадках на шести кадрах. Для льняной рубахи Зайнаб уточнён общий ход шнура по вороту. [Крупный план и вид на платье Ахеммуза](../assets/smith_amulets/plain_amulets.jpg).

## Ювелирные камни — 2026-12-06

У всех 12 видов есть обычная и безупречная форма. Основной мод заменяет модель и иконку обычного камня по прежнему ID. У безупречного варианта своя запись ингредиента `requiem_gem_<вид>_flawless`, вес исходного камня и двойная базовая цена. Оба качества видны в категории драгоценностей. Безупречный вариант узнаваем по огранке, силуэту или, у жемчуга, округлости и перламутру. [Сравнение моделей](../../optional/requiem_gem_preview/README.md).

У лежащих камней обоих качеств одинаковая максимальная ширина для каждого вида. Диаметр обычного септима по мешу `gold_001` составляет 4,48 игровых единицы. Белая и чёрная жемчужины занимают 1,70 и 1,80 единицы, алмаз — 2,20, гранат — 2,60, нефрит — 3,15, лунный камень — 3,25. Меши используют направленный блик от источников света и приглушённую сферическую карту отражения. У безупречных камней блик ярче и уже. [Сравнение в масштабе с септимом](../assets/gem_studies/loose_gem_polish.webp).

Для игровой дистанции при свете свечей карта отражения получила две широкие светлые полосы и дополнительный узкий блик. Алмаз и топаз сильнее всего пропускают фон. У аметиста, рубина, сапфира, изумруда и граната прозрачность слабее, у лунного камня почти незаметна. У безупречного варианта каждого из восьми видов прозрачность выше. Обе жемчужины, оникс и нефрит непрозрачны. [Модели в тёплом освещении на двух фонах](../assets/gem_studies/loose_gem_clarity.webp).

В кузнице можно явно выбрать, какой камень измельчать. Одна штука любого качества даёт четыре порции одного и того же порошка. Для осмотра комплект разработчика выдаёт по одному безупречному камню каждого доступного вида. Рецепты украшений отложены.

## Gem grinding — 2026-10-11

The forge menu “Resource processing” / «Обработка ресурсов» includes smelting and
24 grinding recipes for 12 species (4 Morrowind, 5 OAAB, 3 Tamriel Data).
One gem yields four portions. Grinding has no skill, perk or hammer requirement
and awards no Smithing XP. Native UI and the optional CF adapter share
[gem_powder_catalog.lua](../../scripts/Requiem/gem_powder_catalog.lua);
`crafting.gemPowders` centralizes yield/weight/CF time. Outputs are stable alchemy
INGR records; the initial common placeholder is superseded by the coloured
appearance described below.
See [Alchemy](ALCHEMY.md) for matrix, value bound, registration, save/load and
manual checks. The 2026-10-12 ingredient pass below now owns harvest/pricing.

### Ingredient rebalance and powder appearance — 2026-10-12

DECIDED / IMPLEMENTED and installed in the current live checkout; gameplay UNTESTED. Powder outputs
now reference seventeen Requiem-owned coloured icons/textures and TD Flour-derived
models. Only model texture paths change; retain Tamriel_Data as a distribution
dependency and the [credits/license notice](../../THIRD_PARTY_LICENSES/GemPowderVisuals.txt).
Seventeen distinct transparent 32×32 icons and opaque shaded 64×64 textures pass
PNG validation; all seventeen models pass exact geometry/material comparison and
native NIF parsing. Static colour/readability review passes at icon size.
Scoped installed-file hashes match; the separate OAAB harvest entry is last in
the live config. Native inventory/world appearance remains UNTESTED.

Harvest container names are localized separately: base/RU retain winning source
FNAM; all forty-one EN overrides use English family/shell labels. Other source
fields and the approved inventory rules remain identical between languages.
The new CP1251-source regression brings the harvest fixture suite to eleven tests.

Grinding is still one ordinary gem → four portions, with no skill/perk/hammer or
Smithing XP; value remains floor(current gem value /4), portion weight 0.05 and
CF time 4. The four-property matrix for all seventeen powders, recipe inputs, transactions, refunds,
native processing gates and starter grants do not change. Bonemeal supplies the
safe Ingredient template; each result has its own packaged appearance.

Natural Alchemy changes are fifteen slots across eleven ingredients, three
ingredient price overrides, twelve plant families with at most one harvested
item and the OAAB black-pearl distribution. See
[Alchemy](ALCHEMY.md#ingredient-availability-and-coloured-powders--2026-10-12)
for exact values and save behavior. Potion values and the brewing/quality rules
remain unchanged. Lower forage frequency does not guarantee removal of merchant
buy-and-brew profit.

## Production list availability — 2026-10-12

DECIDED / IMPLEMENTED / displayed availability appearance accepted by the user;
full native menu interactions and crafting flow remain UNTESTED. Crafting/resource processing,
cooking and tempering use explicit eligibility states in the shared picker:
light text/full icon/checkmark versus gray text/dim icon/prohibited marker.
Selection is independent, quantity is retained, and blocked recipes remain
inspectable. Required materials and current hammer suitability use the same
style. Existing gates, service pricing, XP and transactions are unchanged.
See [UI](UI.md#production-availability--2026-10-12) for the shared contract and
[handoff](../CHAT_HANDOFF_CRAFTING_AVAILABILITY.md) for checks.


## Fixed ore placement — 2026-10-12

2026-10-12 — ACCEPTED by the user as complete for the current development
stage, together with mining mechanics, gem bonuses and pickup messages. Recorded
validation limits remain explicit below; resource prices are a separate topic.

DECIDED / IMPLEMENTED in the main `Requiem.omwaddon`: 197 additive native
references in 88 selected Morrowind.esm dungeons. The initial 30 were only the
first selection; the current full candidate review is complete. No separate
shipping addon or new content entry. RU/EN contain no duplicate world refs.

The [selection table](ORE_PLACEMENT_PLAN.csv) includes exact coc names, one main
material per dungeon, finite stock and final placement cells. Material totals:
iron 66, coal 28, silver 46, gold 7, orichalcum 40, glass 6 and ebony 4 veins. At the
unchanged mining profile, six raw units per vein, maximum new stock is 1,182
units. This changes placement only; prices, recipes, bonuses, mining thresholds,
and startup fixtures remain unchanged.

All placements are fixed and independent of player level. Weak opposition
cannot justify expensive deposits. Guarded gold/orichalcum/glass/ebony surfaces are
inside the actual fixed hostile guardian's cell, with a clear local sight line
and at most 1,300 units to an approved guardian. Corpse, slave, peaceful worker,
friendly quest actor, distant boss and strongest possible leveled roll do not
justify a high-tier deposit. Native levels are evidence, not a finalized
Requiem difficulty score. Sneaking past guards remains a valid approach; actual
combat difficulty still requires gameplay assessment.

Preserve all 210 original Morrowind natural deposits and their 20 interiors;
exclude their entire connected dungeon groups from new placement. New adamantium
remains restricted to Tribunal/Mournhold; its original twenty Tribunal deposits
are unchanged. Ashirbadon has glass. Stalhrim keeps its existing Solstheim route.
Copper replaces 12 iron, 6 coal and 7 silver veins in 12 dungeons. The forge processes two units of copper ore (`t_ingmine_orecopper_01`) into one ingot (`rq_ingot_copper_01`) with no perk, hammer or Smithing XP. See the [placement maps](ORE_PLACEMENT_MAPS.md).
Gold now replaces seven silver veins in Mannammu (3), Nallit (2) and Mallapi (2).
New diamond deposits and material prices remain deferred. Bonus gemstones
are now implemented separately; see [Mining](MINING.md#bonus-gemstone-finds--updated-2026-12-06).

The unchanged Sun’s Dusk classifier is only a discovery aid: 185 qualifying
interiors, 154 door-connected groups, 18 groups with existing deposits and 136
remaining candidate groups. Every group now has an explicit disposition.
Own cave exceptions: Addamasartus, Palansour, Ibar-Dad, Kora-Dur and Shushishi,
which the original filter suppresses due to bones or daedric architecture.
Thirty suppressed cave-geometry interiors were additionally reviewed. Constructed
rooms, urban/inhabited components, underwater caves, quest-only areas and some
ordinary/egg caves intentionally receive no new veins. Empty decisions are
authored geography, not an unfinished selection queue. See the
[full disposition audit](ORE_CANDIDATE_AUDIT.csv).

Counts are per whole dungeon, including multi-part mines. Mamaea ebony is only
in Sanctum of Black Hope near Araynys; Kogoruhn ebony only in Bleeding Heart
near Elam. Odaishah orichalcum uses the storm-atronach section, and Kora-Dur
glass the fixed unique Menta Na. New natural veins are intentionally unowned;
no owner is inferred from nearby actors or from unrelated containers. Original
ownership remains unchanged. The existing mining pipeline still preserves
ownership when extracting from owned native veins.

`tools/ore_placements.json` is the authored source for record ID, cell, native
XYZ position/radian rotation and scale. `tools/ore_placement_refs.json` tracks
stable local FRMR IDs so rebuilds replace only our generated refs. The builder
copies original CELL properties and appends masters without reindexing existing
references. It preserves unrelated addon record bytes. Only main gets world
references; localization overrides continue to provide names normally.
Gold conversion — 2026-10-12: reuse the same stable authored/native references,
wall anchors, positions, rotations, scales and ownership. Matching TD silver02/
gold02 and silver03/gold03 have exactly equal visible and explicit collision
triangles and transforms; meshes/textures resolve in the current source profile.
Each gold vein retains a nearby fixed hostile guardian with clear sight. The
builder now requires gold to obey the same exact-cell/fixed-guard rules as other
expensive materials. No new points, masters, source edits, runtime mining change
or migration. All seven now pay the existing gold raw ingredient and use its
existing3% gemstone payout pool. Native loader, strict guard fixtures and exact
seven-reference byte-diff preservation TESTED; scoped live geometry/payout checks
are recorded in the current [gold handoff](../CHAT_HANDOFF_GOLD_ORE.md).

Native TES3 scene rotation is Rx(-rx)*Ry(-ry)*Rz(-rz); Lua spawn rotations cannot
be serialized blindly. Exported positions were checked as actual loaded CELL
references, not transient substitutes. Manual editor changes must be reflected
in the authored JSON before rebuilding.

TESTED: native loader, all authored counts/materials/guards, exact collision
surfaces, native ore orientation, dry standing positions on the walking navmesh, exposed
physical aim and 150-unit contact reach; stable rebuild and original/source
preservation. Complete walking routes and visual composition in actual play, pickaxe animations/Impact
Effects, guard combat difficulty, GH depletion and full mining save persistence
remain UNTESTED unless separately confirmed. Native geometry checks do not
establish actual player mining. Individual coordinates are in the
[vein table](ORE_PLACEMENT_VEINS.csv) and [review maps](ORE_PLACEMENT_MAPS.md); the user checklist is
[ORE_PLACEMENT_TEST_RU.txt](../../ORE_PLACEMENT_TEST_RU.txt).

The execution plan is completed in this order: full filter/disposition review;
fixed-material/guard selection; collision-based wall authoring; native reference
validation and repair; merge into the latest main addon; repeat native loader,
preservation and integration checks; install and supply the full test table.
No automatic runtime generation, dependency edits or source-resource copying.
TESTED in the complete configured mod profile: all 197 records recognized by
mining, activation interception and marker1 before/after a private native save/load,
with the same reference identity and position. No physical pickaxe hit or
partial-hit/exhaustion state was exercised by this check.

Separate mining runtime checks are tracked in [KNOWN_ISSUES](../KNOWN_ISSUES.md).

## Pickaxe mining — 2026-10-12

DECIDED / IMPLEMENTED; focused mocked models TESTED; native gameplay UNTESTED.
Requiem replaces incompatible SimplyMining. Every two accepted equipped-pick
contacts yields one existing raw ore; twelve contacts permanently exhaust an
individual saved vein. No regeneration or recipe/economy/XP changes. Fixed world placement is described
above. The separate mining chat retains its saved nearby test fixtures and pick.
See [Mining](MINING.md) for contact, ownership, catalog and pending GH checks.
