# Documentation Status

## Overall status

Исходный аудит выполнен 2026-09-26 для состояния `762b63c`. Полностью прочитаны `AGENTS.md` и все 20 существовавших Markdown-файлов в `docs/`, включая 15 subsystem docs. Исходный код проверялся выборочно для определения implementation status и расхождений; полный code review, запуск OpenMW и тестирование gameplay не проводились. Бинарные `.omwaddon` не разбирались.

После ручного review пользователя 2026-09-26 документация согласована с актуальными решениями. Эти решения имеют приоритет над устаревшими формулировками первоначальной миграции. Reconciliation в `a448627` изменил только документацию: на этом этапе новых code-path исследований, исправлений gameplay или runtime-тестов не выполнялось.

Затем отдельно статически прослежены crafting/tempering paths Adamantium в `a448627`. Пользователь явно принял текущую реализацию как правильную и заменил соглашение I6 на Complex Metals (`requiem.smithing.dwemer`). I6 согласован с кодом; gameplay не изменялся, runtime-тесты не проводились.

Knowledge base охватывает все основные подсистемы, но пока преимущественно описывает решения и исторические checkpoints. Не везде указаны версия реализации, источник подтверждения теста и граница между принятой механикой и экспериментом. `FINAL` / `CURRENT DECISION` относятся к дизайну; наличие runtime-кода означает только статическое свидетельство реализации, а не `TESTED`.

На момент исходного аудита в Git были доступны исходный импорт `d44d5fc` и четыре последующих документационных коммита, без версионных tags. Последовательность импортированных частей (`25fc1fd`, `6d330be`, `762b63c`) сама по себе не доказывает, что каждое описанное в позднем файле решение новее игрового решения из раннего файла. Комментарии с номерами версий в коде также не переопределяют канонический дизайн.

После ручного review D1 и I1–I7 закрыты на уровне документации / design status. I5 закрыт по явному принятию пользователем текущей общей Medium/Heavy crafting branch; I6 — после отдельной проверки путей и принятия gate Complex Metals. Для I5/I6: `DECIDED` + `IMPLEMENTED`, без нового runtime test result. I8–I11 остаются открытыми как `TODO / NEEDS COMPLETION`: их нужно доделать и проверить. I8 включает проверку всей системы начисления XP; smelting path исправлен 2026-10-11, native gameplay ещё UNTESTED. Остальные открытые вопросы не пересматриваются. Закрытие соглашения не означает `TESTED` или исправление игрового бага.

В исходной документации проверены 19 относительных Markdown-ссылок: битых ссылок нет; все 15 subsystem docs перечислены в [Project Overview](PROJECT_OVERVIEW.md). Добавлен краткий [documentation index](README.md). Упоминание архивного ZIP в описании lockpicking — историческая ссылка в тексте, а не доступный в репозитории тестовый артефакт.

## Well documented

- [Food / Alcohol](DESIGN/FOOD_AND_ALCOHOL.md): разделение систем, замена эффектов внутри категории, общий Alcohol Level, тяжёлая стадия 75+, исключение Skooma и закрытие текущего прохода описаны согласованно.
- Основные межсистемные ограничения в [Decisions](DECISIONS.md), [Attributes](DESIGN/ATTRIBUTES.md), [Combat](DESIGN/COMBAT.md) и [Magic](DESIGN/MAGIC.md): Short Blade → Agility, остальные применимые melee weapons → Strength; характеристики не дают AP; Intelligence не усиливает spell magnitude. D1 уточнён: INT может участвовать в стартовой Magicka, но не увеличивает её после создания персонажа.
- Числовой land/swim baseline в [Movement](DESIGN/MOVEMENT.md): v0.47l, 0.30% / EAW с cap 20%, swimming 0.875% / EAW, worn armor вместо inventory weight. I3 закрыт: raw armor skill нейтрален, scaling возможен только через явно полученный perk/effect.
- Mage Armor I/II/III в [Magic](DESIGN/MAGIC.md): 40/80/120 AR, отдельные multiplicative 50% Less Physical Damage у III, усиление перком только AR. Незаданная окончательная формула scaling не подменена новой.
- Equipment source policy одинакова в [Decisions](DECISIONS.md), [Items](DESIGN/ITEMS.md) и [Compatibility](DESIGN/COMPATIBILITY.md): MW / Tribunal / Bloodmoon / OAAB Data / Tamriel Data; WEP и Community Equipment Integration исключены. N'Garde 1.4.3 остаётся внешней зависимостью.

Эта оценка относится к ясности перечисленных правил, а не к подтверждению их работы в игре.

## Partially documented

- Attributes / Combat: есть основные роли и запреты; не перенесены полная история формул, детали combat pipeline, perk progression и подтверждения конкретных балансных проходов.
- Magic / Conjuration: Mage Armor описан достаточно точно, но spell amplification, Mystic Disruption, bound stats/duration и полная поддержка casting остаются открытыми. Наличие кода не закрывает эти вопросы.
- Alchemy: описаны tier caps и progression; не разделены полностью существующие potion/poison ветки, runtime mutations и ещё обсуждаемые apparatus roles.
- Stealth / NPC AI: согласованы локальный поиск и отсутствие бесконечного relay, но не описаны контракт Awareness API, текущие переходы состояний и границы владения NPC movement между adapter и search behavior.
- Pickpocket / Lockpicking / Traps: есть рабочий checkpoint и основные правила, но не полный interaction flow и не матрица проверок сохранения состояния, UI и анимаций.
- Economy: v0.95b обозначен стабильным, однако мало сведений о текущих pricing / haggling / restock / ownership системах; skill pricing и восстановление денег остаются `OPEN`.
- Crafting / Items: общая Medium/Heavy branch принята как правильная (I5 закрыт); Adamantium gate Complex Metals принят после статического прослеживания путей (I6 закрыт). I8 — `TODO / NEEDS COMPLETION`: проверить все начисления XP, после scoped исправления smelting. Разделение perk acquisition и recipe knowledge подтверждено (I7). Отсутствуют перенесённый перечень неизвестных materials и проверенная привязка всех policy flags к данным.
- UI / Compatibility: flow, hotkey и extenders описаны; отсутствуют утверждённая таблица рас, полный перечень версий внешних API и результаты проверок macOS / Interface Reimagined.

## Needs migration / clarification

- Перенести происхождение принятых решений: дата/версия, что именно отменено, какой checkpoint проверен. Корневые исторические README / CHANGELOG / test guides не импортированы этим аудитом как новые канонические решения.
- Уточнить связь исторических END-ориентиров через HP и WIL/INT equivalence `6 × attribute − 80` с действующей моделью. В [derived_attributes.lua](../scripts/Requiem/derived_attributes.lua) бонусы вычисляются через `rootBonus`, а equivalence сохранён отдельно. Это описание implementation, а не разрешение заменить дизайн формулой из кода.
- Перенести ранее утверждённую таблицу рас и настройки class creation с источником решения. Не генерировать таблицу заново из `balance_config.lua` или `.omwaddon`.
- Для [Items](DESIGN/ITEMS.md) перенести список 74 unresolved items (31 weapon / 43 armor), его версию и model ambiguities. Формулировка «ранее оставалось» не подтверждает актуальный размер списка; без аудита load order число не пересчитано.
- Уточнить набор актуальных implementation entry points: [manifest](../Requiem.omwscripts), [balance config](../scripts/Requiem/balance_config.lua), источники recipe/item data и RU/EN. Общий config существует, но, например, `charge=100000` и `cost=1` bound enchantment заданы прямо в [bound_weapons_global.lua](../scripts/Requiem/bound_weapons_global.lua#L75). Нужно отдельно определить, какие такие значения являются настраиваемым балансом, а какие техническим workaround; централизованность всех констант не подтверждена.
- Заполнить по отдельному проходу пока пустой [Development Changelog](CHANGELOG_DEV.md). Пустой файл не является свидетельством отсутствия прежних изменений.
- Добавить version/API matrix совместимости и test evidence для OpenMW, Interface Reimagined, Stats/Inventory/Magic Window extenders, perk framework и OSSC/Quick Cast. Их упоминания в коде не доказывают проверенную совместимость всех сочетаний.
- Исторические утверждения о стабильности v0.47j/v0.47l/v0.95b, закрытии pickpocket v0.96z77a и Food/Alcohol сохраняются в прежнем объёме. Для них не хватает ссылки на конкретный test result / конфигурацию. Сообщение в [UI](DESIGN/UI.md), что вариант с 1 Major работал, не содержит версии; подтверждение позиции lockpick относится только к названному ZIP. Это не подтверждение всего текущего HEAD.
- В текущем config включён `magic.alteration.testBootstrap.enabled=true`, а [alteration_test_starter_global.lua](../scripts/Requiem/alteration_test_starter_global.lua) подключён в manifest. Это тестовая стартовая конфигурация, не окончательный world distribution и не результат теста. Другие подключённые test starter-файлы могут иметь выключенные config gates; одно имя в manifest не означает активную выдачу предметов.

## Documentation conflicts

### D1 — Intelligence и стартовая Max Magicka — RESOLVED

- File A: [DECISIONS.md — Character progression](DECISIONS.md#character-progression--final).
- File B: [ATTRIBUTES.md — Intelligence](DESIGN/ATTRIBUTES.md#intelligence--final); правило повторено в [MAGIC.md](DESIGN/MAGIC.md#intelligence--final).
- Resolution: Intelligence может участвовать в расчёте стартовой Max Magicka при создании персонажа. После создания персонажа Intelligence не увеличивает Max Magicka; в обычном gameplay scaling он влияет только на Spell Cost Reduction.
- Newer decision: явное уточнение пользователя при ручном review 2026-09-26; прежняя неоднозначность первоначальной миграции устранена в A и B.
- Status: `RESOLVED` на уровне документации. Статическое наблюдение исходного аудита согласуется с уточнением: [balance_config.lua](../scripts/Requiem/balance_config.lua#L2277), [leveling.lua](../scripts/Requiem/leveling.lua#L1130). Новый runtime-тест не проводился.

### Повторы и сочетания статусов, которые не являются противоречиями

| Повторяющееся правило | Документы | Результат |
| --- | --- | --- |
| INT → cost после создания; WIL → regen / MR | Attributes, Magic, Decisions | Стартовая Magicka оговорена отдельно; WIL → MR — `FINAL` + `IMPLEMENTED` по ручному review, без автоматического `TESTED`. |
| STR / AGI / Short Blade / запрет attribute AP | Decisions, Attributes, Combat | Согласованы; позднего отменяющего решения в `docs/` нет. |
| Только worn armor для weight penalties | Decisions, Attributes, Movement | Согласованы в контексте веса. Не делают иные штрафы, например опьянение, запрещёнными. |
| Equipment sources и исключение WEP | Decisions, Items, Compatibility | Согласованы. Material sourcing из Simply Mining в Crafting не является расширением equipment pool. |
| Muffle и локальный group search | Magic, Stealth, NPC AI | Согласованы; поиск не равен групповому COMBAT. |
| Материал отдельно от craftability / perk | Crafting, Items | Согласованы; пример Daedric identity bound weapon не решает открытый вопрос его base stats. |
| Четыре brewing gates и mutations до Alchemy 100 | Alchemy | Разные ветки; пятая обычная quality-ступень не утверждена. |

Повторы сохранены: массовое удаление сократило бы контекст отдельных subsystem docs. В частности, `FINAL first balance version` Mage Armor не утверждает отсутствующую окончательную формулу scaling; `CURRENT IMPLEMENTATION BASELINE` potion catalog не утверждает непрерывную шкалу зелий. Отменённые объединение melee branches, отдельный Adamantine perk, dismantling и прежний perk menu action не представлены в документах как действующий дизайн.

Смешение DESIGN / IMPLEMENTATION STATUS остаётся в формулировках вроде «Food tooltip — IMPLEMENTED direction», «Stats Window Extender уже используется», «Crafting UI поддерживает…» и общих заголовках `PLANNED` у систем с частичным runtime. Их нельзя читать как `TESTED` или автоматически заменять на `FINAL`. Статическая проверка наличия реализации приведена ниже; остальные неоднозначные статусы вне подтверждённых ручным review решений не переписаны.

## Design / implementation discrepancies

Основные ссылки на код относятся к статическому просмотру `762b63c`; отдельная проверка I6 выполнена для `a448627`. Ниже отдельно указаны актуальный дизайн после ручного review и implementation observations. `RESOLVED` означает закрытие вопроса документации / design status по явному решению пользователя. `TODO / NEEDS COMPLETION` — согласованная незавершённая работа, которую нужно доделать и проверить; этот статус сам по себе не подтверждает игровой баг. `POSSIBLE REGRESSION` сохраняет неопределённость до проверки. Никакой статус в этом разделе автоматически не означает `TESTED`.

### I1 — Out-of-combat Magicka / Stamina regeneration

**Design:** `FINAL` — вне боя Magicka и Stamina восстанавливаются в 2 раза быстрее. `outOfCombatMultiplier = 2.0` является намеренным поведением; см. [Decisions](DECISIONS.md), [Attributes](DESIGN/ATTRIBUTES.md) и [Magic](DESIGN/MAGIC.md).

**Current implementation:** [resource_regen_state.lua](../scripts/Requiem/resource_regen_state.lua) выбирает combat/OOC multiplier; `resourceRegeneration.outOfCombatMultiplier=2.0` в [config](../scripts/Requiem/balance_config.lua#L4221). [magicka_regen.lua](../scripts/Requiem/magicka_regen.lua#L54) применяет этот multiplier после расчёта процентного regen; оба скрипта подключены в manifest. При этом внешний regen bonus добавляется к WIL bonus перед умножением на base rate, то есть отдельного повторного умножения attribute component предметным бонусом здесь не обнаружено.

**Status:** `RESOLVED — documentation was stale`. Актуальное поведение подтверждено ручным review пользователя; это не regression. Исправлена документация, новый runtime-тест не проводился.

### I2 — Willpower → Magic Resistance

**Design:** `FINAL` — Willpower увеличивает Magic Resistance через обычный Resist Magicka, рассчитываемый Requiem derived attribute system. См. [Attributes](DESIGN/ATTRIBUTES.md) и [Magic](DESIGN/MAGIC.md).

**Current implementation:** [derived_attributes.lua](../scripts/Requiem/derived_attributes.lua#L111) вычисляет `willpowerMagicResistancePercent`; [attribute_effects.lua](../scripts/Requiem/attribute_effects.lua#L416) применяет результат как Resist Magicka. Threshold и anchor настроены в [config](../scripts/Requiem/balance_config.lua#L2604).

**Status:** `RESOLVED` на уровне design/status: `FINAL` + `IMPLEMENTED`, подтверждено ручным review пользователя. `TESTED` не присвоен; для него требуется отдельное подтверждение теста.

### I3 — Armor skill и Effective Armor Weight

**Design:** [Movement](DESIGN/MOVEMENT.md), `FINAL architecture`: само значение armor skill никогда не даёт Requiem bonus автоматически. Skill может быть только scaling input для явно полученного perk/effect; без него не уменьшаются EAW, movement penalty или fatigue penalty.

**Current implementation:** [armor_weight.lua](../scripts/Requiem/armor_weight.lua#L90) возвращает `1.0` из `skillWeightMultiplier`; рабочий расчёт использует `explicitArmorWeightMultiplier` через perks. В [config](../scripts/Requiem/balance_config.lua#L2855) raw skill curves нейтрализованы. Это намеренное поведение. Land/swim коэффициенты 0.30 / 20 / 0.875 совпадают с документацией.

**Status:** `RESOLVED — documentation was stale`. Raw-skill neutralization подтверждена ручным review пользователя; утверждение об автоматическом бонусе высокого skill удалено. Новый runtime-тест не проводился.

### I4 — Class selection defaults

**Design:** [UI](DESIGN/UI.md): количество Major / Minor skills configurable; `CURRENT BASELINE` — 3 Major + 1 Minor.

**Current implementation:** [config](../scripts/Requiem/balance_config.lua#L2239) задаёт 3 Major + 1 Minor; [chargen_post_editor.lua](../scripts/Requiem/chargen_post_editor.lua#L41) и [class_profile_ui.lua](../scripts/Requiem/class_profile_ui.lua#L26) читают эти значения.

**Status:** `RESOLVED` — текущий configurable baseline 3 Major + 1 Minor подтверждён пользователем. Прежний setup не является обязательным каноническим значением. Это решение не является новым test confirmation.

### I5 — Medium / Heavy crafting branches

**Design:** `DECIDED` — пользователь явно принял текущую реализацию как правильную: общая Medium/Heavy crafting branch, отдельная Light branch. В [Crafting](DESIGN/CRAFTING.md#perk-tree-structure--current-decision) прежнее требование разделения Medium/Heavy заменено этим решением.

**Current implementation:** [smithing_perk_common.lua](../scripts/Requiem/smithing_perk_common.lua#L48) задаёт общий путь Bone → Complex Metals → Ebony → Daedric с `branch='heavy'` для Medium/Heavy; [perk_framework_integration.lua](../scripts/Requiem/perk_framework_integration.lua#L3617) регистрирует эти группы. Отдельно идёт Light branch.

**Status:** `RESOLVED` — соглашение приведено к явно принятой пользователем структуре кода. `DECIDED` + `IMPLEMENTED`; runtime `UNTESTED` в рамках review. Игровой код не менялся, нового теста нет.

### I6 — Adamantium capability gate

**Design:** `DECIDED` — после проверки пользователь явно принял реализацию как правильную. Для самостоятельного crafting/tempering Adamantium требуется Complex Metals / «Сложные металлы» (`requiem.smithing.dwemer`, capability `complex_metals`); отдельного Adamantium perk нет. Прежнее соглашение Fundamentals + high Smithing skill заменено. Детали — в [Crafting](DESIGN/CRAFTING.md#adamantium--current-decision).

**Current implementation evidence:** статически прослежены обе цепочки в `a448627`, включая проверки допуска:

- Crafting: [recipe data](../scripts/Requiem/crafting_recipe_data.lua#L21) назначает `complex_metals`, [catalog](../scripts/Requiem/crafting_recipe_catalog.lua#L25) сохраняет `perkKey`, [perk metadata](../scripts/Requiem/smithing_perk_common.lua#L60) связывает его с `requiem.smithing.dwemer`. В [recipeUnlocked](../scripts/Requiem/smithing_crafting_ui.lua#L135) наличие перка проверяется через `isActive` вместе с knowledge `adamantium_smithing`. [recipeStatus](../scripts/Requiem/smithing_crafting_ui.lua#L252) проверяет skill, materials и tool; skill requirements 75/80/85 получаются из [balance config](../scripts/Requiem/balance_config.lua#L1452). Compatibility gate Crafting Framework также проверяет `activeByPerk[rule.perkKey]` в [smithing_recipe_gate.lua](../scripts/Requiem/smithing_recipe_gate.lua#L55).
- Tempering: [material mapping](../scripts/Requiem/smithing_upgrade_rules.lua#L33) и [rules.resolve](../scripts/Requiem/smithing_upgrade_rules.lua#L108) формируют `requiredPerks` с `requiem.smithing.dwemer`; подмены на Fundamentals для обычных Adamantium items нет. [statusFor](../scripts/Requiem/smithing_upgrade.lua#L360) блокирует действие без required perks, а [improve](../scripts/Requiem/smithing_upgrade.lua#L857) повторно вызывает эту проверку. Навык определяет общую quality tier по [config](../scripts/Requiem/balance_config.lua#L1191); отдельного Adamantium gate 75 здесь нет. Item policy и дополнительные artifact gates продолжают применяться.
- [RequiemPerks.isActive](../scripts/Requiem/perk_framework_integration.lua#L4790) читает состояние именно соответствующей smithing group; Fundamentals не заменяет Complex Metals. Global handlers [craft](../scripts/Requiem/smithing_upgrade_global.lua#L510) и [temper](../scripts/Requiem/smithing_upgrade_global.lua#L315) исполняют запросы локального пути и не переназначают required perk. Платные NPC services обходят проверки перков/навыка игрока; crafting также обходит knowledge игрока.

**Earlier evidence:** точная строка `adamantium=fundamentals+skill` в текущих Lua-исходниках не найдена; сообщённые ранее runtime diagnostics не воспроизводились. Правило Fundamentals сохранилось в историческом [changelog v0.95h](../CHANGELOG.txt#L3575), комментарии config и старом cleanup test, но не определяет текущие проверки допуска. Новое явное решение пользователя имеет приоритет.

**Status:** `RESOLVED` — соглашение I6 приведено к принятой реализации; расхождение дизайна и кода закрыто решением пользователя. `DECIDED` + `IMPLEMENTED` по статическому прослеживанию; runtime `UNTESTED` в рамках этой проверки. Изменений кода и нового подтверждённого игрового теста нет. I5 и другие audit items этим решением не пересматриваются.

### I7 — Smithing books в текущем проходе

**Design:** [Crafting](DESIGN/CRAFTING.md), `FINAL`: кузнечные perks можно получать без обязательного чтения smithing books; книги служат knowledge gate для соответствующих recipes. Perk acquisition != recipe knowledge.

**Current implementation:** [smithing_crafting_ui.lua](../scripts/Requiem/smithing_crafting_ui.lua#L140) блокирует обычные smithing recipes без `hasSmithingKnowledge`; [perk_framework_integration.lua](../scripts/Requiem/perk_framework_integration.lua#L244) проверяет сохранённый knowledge flag. `requireKnowledgeBooks=false` касается покупки perks, а не этого recipe gate. Smelting и paid NPC service имеют исключения. Автовыдача книг выключена, что соответствует второй части документированного правила.

**Status:** `RESOLVED` — perk acquisition и recipe knowledge являются отдельными gates. `hasSmithingKnowledge` для рецептов соответствует правилу; документация уточнена по ручному review пользователя. Это не новый runtime test result.

### I8 — Smelting XP

**Design:** `FINAL`, подтверждено ручным review: [Crafting](DESIGN/CRAFTING.md) запрещает Smithing XP от smelting. Темп роста Smithing будет балансироваться отдельно позже.

**Current implementation:** 2026-10-11: native processing bypasses Armorer and
`awardXp` for smelting. Optional CF preview/finalize returns zero XP. Focused
actual-module models cover processing/ordinary crafting gates and XP; native
OpenMW behavior is still `UNTESTED`. See [Gem powder handoff](CHAT_HANDOFF_GEM_POWDERS.md).

**Status:** `TODO / NEEDS COMPLETION` for the broader all-skills XP audit.
The specific smelting code path is fixed; no blanket correctness claim is made.

**Remaining work:** verify processing in-game and audit other skills/XP sources;
fix confirmed issues. This does not set new growth formulas or XP balance.

### I9 — Continuous / quick casting: частичная реализация

**Design / work scope:** [Magic](DESIGN/MAGIC.md), [NPC AI](DESIGN/NPC_AI.md) и [Development changelog](CHANGELOG_DEV.md) фиксируют частичную реализацию и дальнейшую доработку. Пользователь подтвердил, что continuous / quick casting, включая NPC support и compatibility, ещё нужно доделать и проверить.

**Current implementation:** player-side [casting_controller_player.lua](../scripts/Requiem/casting_controller_player.lua), [channel_animation_player.lua](../scripts/Requiem/channel_animation_player.lua) и [reflect_channel_player.lua](../scripts/Requiem/reflect_channel_player.lua) подключены. NPC [casting_controller_npc.lua](../scripts/Requiem/casting_controller_npc.lua#L310) поддерживает quick/ready/empowered для доступных release profiles, но `requestCast` отклоняет profiles другого типа. Это не подтверждает полноценные NPC maintained spells или полную интеграцию выбора заклинаний AI.

**Status:** `TODO / NEEDS COMPLETION` — частичная implementation уже есть; полноценные player/NPC paths и compatibility требуют доработки и проверки. Полная поддержка NPC continuous casting не подтверждена. I9 остаётся открытым; runtime `UNTESTED` в рамках review, нового кода или теста нет.

### I10 — Alchemy mutations и apparatus caps

**Design / work scope:** [Alchemy](DESIGN/ALCHEMY.md) фиксирует частично реализованные transformations / mutations и незавершённые роли Calcinator / Retort / Alembic. Пользователь подтвердил необходимость дальнейшей доработки мутаций, progression / ingredient gates и аппаратов; окончательные роли аппаратов этим решением не утверждаются.

**Current implementation:** [alchemy_mutations_player.lua](../scripts/Requiem/alchemy_mutations_player.lua), [ability_catalog.lua](../scripts/Requiem/ability_catalog.lua#L137) и [attribute_effects.lua](../scripts/Requiem/attribute_effects.lua#L112) содержат mutation runtime, Night Vision toggle и применение STR/INT bonuses; mutations включены в config и manifest. [alchemy_mvp_global.lua](../scripts/Requiem/alchemy_mvp_global.lua#L303) уже ограничивает tier всеми четырьмя apparatus caps. Само это gating не подтверждает отдельные magnitude/duration/purity роли аппаратов.

**Status:** `TODO / NEEDS COMPLETION` — доделать и проверить mutations, ingredient requirements, progression, эффекты и apparatus roles. Частичная implementation не означает завершение системы; runtime `UNTESTED` в рамках review. I10 остаётся открытым; никакие роли аппаратов не переведены в `FINAL`, нового кода или теста нет.

### I11 — Bound weapon charges / Mystic Disruption

**Design:** [Conjuration](DESIGN/CONJURATION.md) и [Known Issues](KNOWN_ISSUES.md) сохраняют проблему charge depletion и вопросы о значении/школе Mystic Disruption; base stats и duration открыты.

**Current implementation:** [bound_weapons_global.lua](../scripts/Requiem/bound_weapons_global.lua#L55) задаёт большой, но конечный заряд 100000 и cost 1 для CastOnStrike enchantments. Это mitigation, не доказательство невозможности истощения. [combat.lua](../scripts/Requiem/combat.lua#L3553) читает Mystic Disruption как bound trait и добавляет AP из config; найденный путь не делает Restoration окончательно выбранной школой MagicEffect. Duration вынесена в [conjuration_duration.lua](../scripts/Requiem/conjuration_duration.lua), классификация bound equipment — в [bound_equipment.lua](../scripts/Requiem/bound_equipment.lua).

**Status:** `TODO / NEEDS COMPLETION` — пользователь подтвердил, что bound weapon charges / Mystic Disruption ещё нужно доделать и проверить. `KNOWN ISSUE` по charge depletion и вопросы description / school / base stats / duration остаются открытыми. Существующие AP/stats/duration не перенесены как новый `FINAL`-дизайн. Runtime `UNTESTED` в рамках review; формулировка «последние тесты» в Conjuration не содержит версии результата. Нового кода или теста нет.

### Выборочно подтверждённые implementation paths без нового design decision

- [Combat](../scripts/Requiem/combat.lua#L488) раздельно рассчитывает Short Blade от AGI и melee от STR; ranged также использует AGI. В проверенном AP builder не найден бонус AP от характеристик.
- Mage Armor numbers находятся в [config](../scripts/Requiem/balance_config.lua#L2667); perk multiplier применяется к AR в [combat.lua](../scripts/Requiem/combat.lua#L785), а отдельный damage layer — после AR/AP в `adjustDamageForArmor`. Это статическое соответствие, не `TESTED`.
- [equipment_catalog.lua](../scripts/Requiem/equipment_catalog.lua) содержит source values только для пяти разрешённых ESM; это не полноценный аудит всех моделей/бинарных зависимостей и redistribution.
- [food_effects_player.lua](../scripts/Requiem/food_effects_player.lua#L286) удаляет прежние instances категории перед новым эффектом; [alcohol_player.lua](../scripts/Requiem/alcohol_player.lua) использует общий level. В [config](../scripts/Requiem/balance_config.lua#L5057) падения ограничены `severe`, начинающимся с 75. Tooltip runtime присутствует в [inventory_extender_integration.lua](../scripts/Requiem/inventory_extender_integration.lua#L1235).
- [settings_menu.lua](../scripts/Requiem/settings_menu.lua) и [perk_stats_autopen.lua](../scripts/Requiem/perk_stats_autopen.lua#L196) содержат отдельный настраиваемый perk-menu action; Stats и Inventory integration подключены. Визуальная совместимость с Interface Reimagined остаётся непроверенной в этом аудите.
- [stealth_group_alert_global.lua](../scripts/Requiem/stealth_group_alert_global.lua) и [stealth_observer.lua](../scripts/Requiem/stealth_observer.lua) содержат локальный relay и собственное awareness state; старые prototype numbers не перенесены в DESIGN как окончательные.
- [pickpocket_rules.lua](../scripts/Requiem/pickpocket_rules.lua#L170) и [config](../scripts/Requiem/balance_config.lua#L1250) содержат XP 1 / 3.5 / 8 и максимум +50%; [pickpocket_global.lua](../scripts/Requiem/pickpocket_global.lua#L198) проверяет обнаружение жертвой и отделяет незамеченную кражу от обычной witness-проверки.
- [smithing_tools.lua](../scripts/Requiem/smithing_tools.lua) содержит selectable capability gate; thresholds 0/25/50/75 и выключенное consumption указаны в config. Отдельный special case «Cyrodiil hammer» требует привязки документированного имени к конкретному record ID; он не подтверждён этим просмотром.

## Untested implementations

Для текущего HEAD нет зафиксированного общего runtime test result. Ни наличие файла, ни включённый config, ни test starter не дают статус `TESTED`. Исторические подтверждения из DESIGN / Current Work не отменяются, но не распространяются на все последующие изменения.

| Область | Свидетельство реализации | Test status в рамках аудита |
| --- | --- | --- |
| Potion non-stacking | [potion_effect_priority_player.lua](../scripts/Requiem/potion_effect_priority_player.lua) | `UNTESTED` прямо сохранён в Alchemy / Known Issues. |
| Hearing-memory / slow-creep / group search | [stealth_observer.lua](../scripts/Requiem/stealth_observer.lua), [relay](../scripts/Requiem/stealth_group_alert_global.lua) | Старые параметры явно `UNTESTED`; новый test result не найден в канонической документации. |
| Mage Armor III и scaling perk | Config, `mageArmorRuntime`, активный Alteration test starter | Реализация видна; тестовый fixture не является подтверждением теста. |
| Alchemy mutations / Night Vision | I10 | Частично `IMPLEMENTED`; `TODO / NEEDS COMPLETION`, runtime `UNTESTED`. |
| Player channels / NPC quick release | I9 | Частично реализовано; `TODO / NEEDS COMPLETION`, full NPC continuous support не подтверждён. |
| Bound enchantment mitigation / Mystic Disruption | I11 | `TODO / NEEDS COMPLETION`; `KNOWN ISSUE` сохраняется, закрывающего теста нет. |
| Perk hotkey / Stats / Inventory / class / dialogue UI | UI integration files | Текущие сценарии macOS / Interface Reimagined не подтверждены; прежний тест 1 Major имеет только узкую историческую область. |
| Crafting branches / Adamantium / XP | I5, I6, I8 | I5/I6 закрыты на уровне соглашений; runtime `UNTESTED` в рамках review. I8 — `TODO / NEEDS COMPLETION`: все начисления XP требуют проверки; smelting остаётся possible regression. |
| Smithing perk / recipe gates | I7 | Разделение gates подтверждено, вопрос документации закрыт; нового runtime test result нет. |
| OOC regen / WIL MR / raw armor skill | I1–I3 | Design acceptance подтверждён ручным review; I2 — `FINAL` + `IMPLEMENTED`. Закрытие статусов не даёт `TESTED`. |

## Open design questions

Только сохраняющиеся вопросы из канонической документации. D1 и соглашения I1–I7 закрыты; I5/I6 согласованы с явно принятой пользователем реализацией. I8–I11 остаются задачами на доработку и проверку (`TODO / NEEDS COMPLETION`), с сохранением незавершённых design questions.

- [Attributes](DESIGN/ATTRIBUTES.md): Personality → trade/speechcraft и Luck → thieving остаются `DEFERRED`.
- [Magic](DESIGN/MAGIC.md): формула spell amplification, взаимодействие со стоимостью, школами, perks, NPC и channelled spells; окончательная формула Mage Armor scaling не дополняется догадками.
- [Conjuration](DESIGN/CONJURATION.md): смысл/tooltip/школа Mystic Disruption, обычные или изменённые bound base stats, duration review, дальнейший perk/spell/summon pass.
- [Alchemy](DESIGN/ALCHEMY.md): специальные apparatus roles, непрерывная сила зелий и вклад ингредиентов в magnitude/duration, доработка частично реализованных transformations и их data-defined ingredient costs (I10).
- [Economy](DESIGN/ECONOMY.md): skill influence на buy/sell prices и автоматическое восстановление денег торговцев. Имеющиеся [haggling](../scripts/Requiem/economy_haggling.lua) / [restock](../scripts/Requiem/economy_restock_global.lua) реализации не закрывают эти вопросы.
- [UI](DESIGN/UI.md): predefined classes, birthsign descriptions/icons, дальнейшее расширение Stats и review disposition bar / Interface Reimagined.
- [Pickpocket / Lockpicking / Traps](DESIGN/PICKPOCKET_AND_LOCKPICKING.md): requested tool-use animation при совместимости с OpenMW.
- [NPC AI](DESIGN/NPC_AI.md): полноценное использование maintained/quick casting. [Stealth](DESIGN/STEALTH.md): дальнейшие lighting/surface passes. Ни один старый prototype threshold не утверждён этим аудитом.
- [Crafting](DESIGN/CRAFTING.md): world placement книг остаётся отложенным; knowledge gate для рецептов и общая Medium/Heavy branch подтверждены. I8 требует проверки всех начислений XP; новые правила баланса progression здесь не задаются.

## Documentation coverage

Статусы оценивают полноту документации, не качество реализации и не тестовое покрытие. `GOOD` — правила в пределах описанного subsystem ясны; `PARTIAL` — основа есть, но не хватает контекста; `NEEDS REVIEW` — существенная неоднозначность или рассогласование с implementation.

| Subsystem | Status | Основание |
| --- | --- | --- |
| [Attributes](DESIGN/ATTRIBUTES.md) | PARTIAL | D1/I1/I2 закрыты на уровне дизайна и документации; происхождение формул и test evidence ещё неполны. |
| [Combat](DESIGN/COMBAT.md) | PARTIAL | Основные scaling/AP правила согласованы; полный pipeline и perk details не перенесены. |
| [Movement](DESIGN/MOVEMENT.md) | PARTIAL | Baseline и skill/perk architecture согласованы (I3); test evidence текущей реализации неполон. |
| [Magic](DESIGN/MAGIC.md) | PARTIAL | Mage Armor описан; casting/amplification и статусы неполны. |
| [Conjuration](DESIGN/CONJURATION.md) | PARTIAL | Незавершённость правильно отмечена; нужны решения по уже открытым вопросам и test evidence. |
| [Alchemy](DESIGN/ALCHEMY.md) | PARTIAL | Gating описан; mutations/apparatus implementation и планы не разделены полностью. |
| [Food/Alcohol](DESIGN/FOOD_AND_ALCOHOL.md) | GOOD | Основные правила и границы систем согласованы; текущий pass закрыт по документации. |
| [Stealth](DESIGN/STEALTH.md) | PARTIAL | Направление ясно; state/API details и tests неполны. |
| [Pickpocket/Lockpicking/Traps](DESIGN/PICKPOCKET_AND_LOCKPICKING.md) | PARTIAL | Есть checkpoint и правила; не полный flow/test record. |
| [Economy](DESIGN/ECONOMY.md) | PARTIAL | Stable checkpoint указан; pricing/restock design требует переноса и уточнения. |
| [Crafting](DESIGN/CRAFTING.md) | NEEDS REVIEW | I5–I7 закрыты на уровне соглашений; I8 — TODO по всем начислениям XP; smelting исправлен, native UNTESTED. Runtime test evidence неполон; special hammer identity не привязана к record ID. |
| [Items](DESIGN/ITEMS.md) | PARTIAL | Sources/material policy ясны; unresolved material list и актуальный audit snapshot отсутствуют. |
| [UI](DESIGN/UI.md) | PARTIAL | Configurable class baseline подтверждён (I4); не хватает race table и compatibility results. |
| [NPC AI](DESIGN/NPC_AI.md) | PARTIAL | Общие ограничения есть; частичный casting runtime и awareness API не описаны полно. |
| [Compatibility](DESIGN/COMPATIBILITY.md) | PARTIAL | Политика зависимостей ясна; version/API/test matrix отсутствует. |
