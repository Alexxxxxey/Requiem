# Правила работы с проектом Morrowind Requiem

1. Репозиторий и `docs/` являются каноническим источником состояния проекта.
2. Перед изменением системы читать применимые разделы `docs/DECISIONS.md`, соответствующий `docs/DESIGN/*.md` и относящиеся к задаче записи `docs/KNOWN_ISSUES.md` / последние записи `docs/CHANGELOG_DEV.md`. Оглавление — `docs/README.md`. Не читать всю историю проекта по умолчанию; уже изученное перечитывать только при изменении контекста или появлении противоречия.
3. Не менять решения со статусом `FINAL` без явного указания пользователя.
4. Если новое указание пользователя противоречит старому `FINAL`-решению, новое указание имеет приоритет, а документацию нужно обновить.
5. При расхождении документации и текущего кода не считать автоматически ни документацию, ни код более актуальными.
   Сначала проверить историю Git, `docs/CHANGELOG_DEV.md`, при необходимости его архив и историю соответствующей реализации.
   Если после этого остаётся неоднозначность в том, какое поведение задумано как более новое, остановиться и спросить пользователя, вместо того чтобы молча менять дизайн или реализацию.
6. Не создавать параллельную систему, если можно расширить существующую.
7. Все настраиваемые числовые константы баланса хранить в централизованном developer-facing balance config.
8. Поддерживать RU и EN локализацию.
9. Сохранять совместимость с OpenMW.
10. Не менять несвязанные механики во время выполнения задачи.
11. После существенного изменения кода обновлять `docs/CHANGELOG_DEV.md`.
12. Статус системы отражать в её DESIGN-документе, открытые проблемы и ожидающие проверки — в `docs/KNOWN_ISSUES.md`, историю — в `docs/CHANGELOG_DEV.md`. Отдельный CURRENT_WORK.md не вести и не создавать его аналог под другим именем.
13. После изменения дизайна обновлять соответствующий файл в `docs/DESIGN/` или `docs/DECISIONS.md`.
14. Всегда различать статусы: `DECIDED` / `IMPLEMENTED` / `TESTED` / `UNTESTED` / `KNOWN ISSUE`.
15. Не считать реализацию протестированной только потому, что код написан.
16. Перед крупным изменением сначала изучать существующую реализацию.
17. Зависимость перка от другого перка всегда показывать соединительной линией в дереве. При добавлении/изменении requirements проверять graph metadata для UI, а не только условие получения или tree.parent.

18. На текущем этапе не реализовывать совместимость со старыми сохранениями: миграции, legacy-импорт и fallback ради предыдущих версий не нужны до отдельного указания пользователя. Сохранение/загрузка состояния текущей реализации остаются обязательными. Не запрашивать перенос старых сохранений повторно. Каноническое решение: `docs/DECISIONS.md`, «Совместимость сохранений на этапе разработки».
19. Все новые потоковые заклинания на цель строить на общем Requiem-owned шаблоне трёх стихий Разрушения: существующий канал каста/оплаты, общая трассировка снаряда, один victim-local исход Ward/поглощения/сопротивления и единое применение урона/VFX. Расширять профили и общие модули, а не вводить отдельную delivery-систему или параллельный native/SFP payload. См. `docs/DESIGN/DESTRUCTION.md`.

20. Никогда не выдавать и не применять нативный Morrowind Reflect для механики Requiem, включая тестовые предметы, способности, NPC и игрока. Отражение должно проходить только через Requiem-owned Mirror/Ward pipeline. Если конкретный транспорт попадания не поддерживается этой системой, документировать пробел и устранять его внутри Requiem, а не маскировать нативным Reflect. См. `docs/DECISIONS.md`, «Только отражение Requiem».

21. Все текущие и будущие свитки Requiem не зависят от фактического навыка магической школы. Для магического эффекта и зависящего от навыка бонуса перка считать навык равным 25 через общий `channel_scroll_rules.skillValue` и централизованный `balance.channelScrolls.effectiveSkill`; обычные заклинания используют реальный навык. Не вводить отдельный scaling для каждого свитка. Независящие от навыка перки и физические характеристики движения/прыжка сохраняют существующие правила. Каноническое решение: `docs/DECISIONS.md`, «All scrolls use virtual magic-school skill 25».

22. В игровых диалогах и репликах NPC не называть персонажа «игроком» / "player" и не использовать другие технические обращения. Использовать естественные для оригинального Morrowind обращения по контексту: «чужеземец», «путник», «ты» / «вы», подходящее звание или настоящее имя персонажа. `%PCName` допустим для осмысленного имени, но подстановка тестового имени «игрок» / "player" не должна попадать в перерабатываемые реплики. Проверять RU и EN. Правило действует и для будущей переработки квестов; технические описания и настройки не являются репликами NPC.

23. Лестницы проверять как целую архитектурную сборку: оба входа, все марши и площадки, проёмы полов, боковые стены, потолок, угловые опоры и стыки балок. Успешный проход по центральной линии не подтверждает отсутствие дыр, пересечений или неверной стыковки. При изменении любого этажа/марша заново проверять всю обслуживаемую цепь этажей, включая неиспользуемые боковые проёмы на промежуточных уровнях. Отдельно проверять видимые поверхности и коллизии, осматривать сверху/снизу/сбоку и проходить всю лестницу вверх и вниз обычным движением в установленной локации. Сохранять скриншоты проблемных стыков и исправленного результата; ограничения проверки указывать явно. См. `docs/DESIGN/REQUIEM_CITIES.md`, «Interior stairs and circulation».

24. Для каждой новой или перерабатываемой вещи Requiem делать карту нормалей ткани и отделки. Интенсивность сверять на одетой модели в OpenMW. См. [стандарт материалов одежды](docs/DESIGN/CHARACTER_VISUALS.md#normal-maps-for-worn-clothing).

25. Новую или переработанную одежду примерять в OpenMW с совместимыми по слотам вещами других комплектов. Проверять стык на талии, бёдра и подол в стойке, шаге и сидя, а также вид после снятия верхнего слоя. Для цельных платьев использовать общую категорию Dress. [Правила смешанных комплектов](docs/DESIGN/CHARACTER_VISUALS.md#mixed-clothing-sets).

26. При проверке анимаций персонажа в OpenMW снимать с него рубашку и предметы, закрывающие плечи, чтобы на записи был виден поворот плеча и движение локтя.

27. Нахлёст ткани строить по крою вещи. У пришитой обтачки край и полотно должны сходиться по шву и двигаться вместе. Для свободной полы или конца пояса моделировать место крепления, подворот, видимую изнанку и посадку поверх нижнего слоя. Проверять край крупно, под углом и в движении. См. [стандарт нахлёстов](docs/DESIGN/CHARACTER_VISUALS.md#cloth-overlaps-and-facings).

## Chat handoff

After every substantial implementation:

1. Update docs/CHANGELOG_DEV.md.
2. Update the relevant DESIGN status / KNOWN_ISSUES when system state, open problems or pending checks change. Do not maintain a separate current-work journal.
3. Update the relevant docs/DESIGN/*.md if a design decision was made or changed.
4. Do not mark anything TESTED without explicit test confirmation.

At the end of the task, output a CHAT HANDOFF block containing:

- Commit
- Goal
- Design decisions made during this task
- Implementation summary
- Important files changed
- Balance/config values changed
- Migration/save compatibility notes
- Test status
- Known issues
- Open questions
- Recommended next step

The CHAT HANDOFF must be sufficient for another ChatGPT conversation
to understand what changed without reading the full implementation first.

## Casting animation policy

2026-11-07 explicit Lightning Storm exception: `requiem_lightning_storm` uses
both free hands for its normal channel without gameplay empowerment. Its own
ritual-channel clip gathers like an empowered aimed channel, makes a small
post-gather backswing and holds that aimed pose. Central preparation is2.4s.
This overrides the general one-hand / only-empowered-two-hand rule for this
spell; preserve Master permissions, movement lock, payment and victim pipeline.

2026-11-07 explicit Fire Storm exception: `requiem_fire_storm` uses both hands
for its grounded ritual, without gameplay empowerment. It requires empty
CarriedLeft and CarriedRight slots, checked before payment and through release
for PLAYER/NPC. Slow raise/gather, READY hold and a sharp downward release use
the existing arm-only `requiemcastritualboth` clip. Do not add levitation/root
movement or change its existing preparation, cost, damage or release authority.
This supersedes the ordinary one-hand rule below for Fire Storm only.

2026-11-04 DECIDED / IMPLEMENTED. The own casting animation set uses one hand for every ordinary cast and both hands only for gameplay-empowered casting. Prefer a free left hand. If the left holds a shield, torch or another active item, cast with the right, including a weapon-holding right hand. Two-handed equipment can release a supporting grip for the spell gesture. Bound Weapon materialization uses the weapon’s wielding hand. Since 2026-12-01, Bound Heavy Bow and the Demon, Devil and Fiend Longbow bindings explicitly cast left. The other Bound Weapon spells and charged bindings explicitly cast right. Aimed Touch/Knock gestures use ordinary hand selection. Resolve actual stance/grip through the common animation owner. Explicit spell profiles choose gesture families independently of hand selection and mechanical Self/Touch/Target. See `docs/DESIGN/CASTING_ANIMATIONS.md`.

This rule includes ordinary prepared-only spells, Bound, summons and Master Rituals. Their earlier native/OSSC mappings and two-handed ordinary prepared-only/ritual poses are superseded by the own gesture families. Only empowered gameplay selects the two-hand variant and already requires both hands free for casting. The empowered Ward/Mirror uses those free hands for its two open palms. Prepared READY freeze/resume and input-release authority remain with the existing owner. Own two-hand clips claim only the two arm lanes, never Torso/Neck/Camera. Native Spell stance with a selected spell shows Requiem-owned particles at both palms. Ordinary preparation keeps only the actual casting hand; empowered preparation removes one idle loop and smoothly gathers the other into a single center between both palms, retained through READY and empowered channels. Place particles inside the curved fingers through the common owned VFX pipeline. The empowered center uses an owned LeftArm socket on the same casting/holding KF clock and one persistent actor emitter; do not recreate world VFX every frame to position it. Keep the SFP equip/unequip CastStart veto to prevent duplicate uncommitted casts. Committed release owns the body burst; active channels adopt the selected-hand/center presentation. Readiness popups are disabled. Quick and concentration keep their gameplay routes and permissions.

Prepared-only release spells (`quickCast.enabled=false`) cannot be empowered. Bound Weapons retain that permission rule; Bound Armor/Shield and creature summons keep their existing individual permissions. Preserve per-spell preparation, costs and gameplay balance when changing animation profiles. External dependencies remain read-only.

## External dependencies — READ-ONLY / постоянное правило

External dependencies are read-only by default. Requiem may inspect and integrate through their supported APIs, but must not modify third-party mod code/data/assets without explicit task-specific user approval.

Сторонние моды и библиотеки (включая SFP, OSSC, N’Garde, Inventory Extender, Magic Window Extender, Perk Framework) нельзя менять без отдельного явного разрешения пользователя на конкретную правку. Нельзя редактировать/патчить их файлы, добавлять наши файлы в их папки, менять records/resources или форкать внутреннюю реализацию в установленной копии. Удобство реализации и необходимость «сделать правильно» не являются разрешением.

Разрешены чтение/аудит кода и API, вызовы публичных API, регистрация callbacks/hooks через предусмотренные интерфейсы, adapters/bridges/wrappers и compatibility logic внутри Requiem.

Если поддерживаемого API недостаточно, остановить зависимый участок и сообщить: конкретное ограничение; доступный API и почему его недостаточно; проверенные Requiem-side варианты; возможный компромисс без изменения зависимости; отдельно — минимальную внешнюю правку, только если она действительно необходима. Решение о ней принимает пользователь. Не продолжать считать ранее предложенное разрешение ожидающим после отказа пользователя.

Для текущей задачи Destruction: SFP не изменять. Использовать только существующий публичный API. Каноническое решение: docs/DECISIONS.md, «External dependencies are read-only».

## Соразмерность работы и проверки

- Временная выдача тестовых предметов: не тратить работу на проверки полного заряда, защиты от дубликатов и повторной выдачи при загрузке сохранения. Повторная выдача допустима на текущем этапе тестирования. Такие проверки выполнять только по отдельному явному запросу пользователя.
- Начинать с поиска по затронутой системе. Исторические handoff, docs/archive и старые сборки изучать только для конкретного вопроса; Downloads не является источником текущего кода или формата сборки.
- Локальная правка: профильные тесты и синтаксис изменённых Lua; при правке Requiem.omwscripts — проверить регистрацию. Изменение общей системы: добавить тесты её потребителей; полный набор нужен при широком влиянии или нерешённом регрессионном риске. Не повторять успешные проверки без новых изменений или новой причины.
- Документационные изменения не требуют полного набора игровых тестов. Проверять ссылки и сохранность переносимых данных.
- Стандартные команды проверок и сборки описаны в docs/DEVELOPMENT.md. Архив собирать из текущего репозитория по tools/package_manifest.json, без исследования старых ZIP. Создавать ZIP по запросу задачи; небольшая правка сама по себе не требует нового архива.
- После существенной задачи handoff должен быть кратким, но покрывать перечисленные выше поля; не дублировать одну и ту же длинную сводку во всех документах.
