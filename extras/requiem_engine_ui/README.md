# Requiem Engine UI — experimental overlay

Редактор внешности с просмотром персонажа теперь доступен только с патчем
OpenMW. Без патча используется стандартный выбор расы с оформлением Requiem,
обычными кнопками подтверждения и сведениями о расе. Остальные функции этого
дополнения, включая карточки объектов и открытия мест, продолжают работать.

The full-body appearance editor now requires the engine patch. Without it,
race selection uses the standard native dialog with Requiem styling, normal
confirmation and race information. World cards and location discovery remain
available independently.

Первое посещение именованного места под открытым небом показывает только
крупное название сверху по центру, без заголовка и звука. Посещения сохраняются;
помещения и безымянные наружные ячейки не вызывают уведомление. Таблички больше не предлагают «Использовать», замки
показывают «Взломать» или «Нужен ключ». У источника воды действие стоит над
названием. Требуется текущий основной Requiem; пересборка движка не нужна.

First visits to named outdoor locations show only a large top-center name,
without a heading or sound. Visits persist; interiors and unnamed outdoor grids
are ignored. Signs do not invent Use; locks read Pick lock/Key required. Water refill
actions sit above the source name. Use current core; no engine rebuild needed.

Обычные действия «Активировать» показываются только текстом, без Space/рамки.
F/R для дополнительных действий сохраняются. У сражающихся NPC/существ вся
карточка скрывается, включая имя и расу. После подтверждения мирного состояния
она возвращается; погибших можно «Обыскать». Здоровье противников над их головами показывает отдельный мод Requiem HUD.

Безымянные стражники, ординаторы и другие распознанные роли сохраняют свои
обычные подписи до разговора. Именованные NPC по-прежнему показывают расу.

Recognized unnamed guards, ordinators and other role labels keep their native
titles before conversation. Personal names still require an introduction.

Ordinary Activate actions are text-only, without Space/keycaps. Additional F/R
remain. Combat with any opponent hides the entire living actor card, including
name/race. A fresh quiet state restores it; corpse Search remains. The separate Requiem HUD add-on shows Health above enemies attacking you.

Наши дополнительные действия проверяются в том же кадре перед появлением
карточки. Изменившиеся строки действий обновляются сразу, без ожидания таймера
характеристик предмета. Данные Sun's Dusk по-прежнему поступают от его владельца.

Requiem's extra actions are sampled in the same frame before composing the card.
Changed action rows refresh immediately, without waiting for item-stat metadata.
Sun's Dusk descriptors still come from its existing provider owner.

Карточка и выполнение всех наших действий используют одну дальность — обычную
дальность активации игры. Чтение, взлом, карманные кражи, рабочие места и мебель
учитывают одну и ту же точку наведения и удаление камеры от третьего лица.
Отдельных дополнительных дистанций, серых действий по дальности и надписи
«Подойдите ближе» больше нет. Проверки перков, владения, положения за спиной и
других условий сохраняются. F заново проверяет цель при нажатии.

The card and every owned action share the game's normal activation distance,
with the same aimed surface and actual third-person camera compensation.
Reading, locks/traps, pockets, crafting stations and furniture have no separate
interaction radius. Distance-gray rows, Move closer and its blank line are
removed. Perks, ownership, rear-sector and other non-distance gates remain;
all F actions revalidate the exact target on input.

Перемещение обычной книги не меняет основное действие «Взять/Украсть» на
«Читать». Нативная активация «Читать» остаётся у книг с настоящим квестовым
скриптом/условием; отдельное F «Читать» сохраняет свои проверки.

Moving an ordinary book does not change its primary Take/Steal action into
Read. Actual scripted/quest activation keeps its native route; the separate
F Read action retains its admission checks.

Карточка сохраняет все видимые строки, включая действие, на 0,2 секунды при
потере цели в обоих видах камеры, в том числе пока дополнительная подсказка
проверки ловушек заканчивает свою задержку. Это только отображение: цель
активации и проверку действий ведут прежние владельцы. Названия на
дверях берутся из перевода самой игры (.cel), отдельный omwaddon не требуется.
Без перевода конкретной локации сохраняется её исходное название.

The card keeps all visible lines, including actions/keycaps, for 0.2 seconds on
focus loss in either camera mode, including the additional context prompt's
pending/missed-scan handoff. This is display-only; actual focus and action
validation remain with their existing owners. Door titles use the game's installed
cell-name translations (.cel files); no extra omwaddon is required. Untranslated
locations retain their source names. Native visual replay of this follow-up is
pending; scoped models pass.

Для помощи наведению от третьего лица запускайте новую сборку
`dist/openmw_ui_test/world_selection_v1/` через соседний
`RequiemEngineUI/Launch UI Test.command`. Предмет под прицелом имеет приоритет;
иначе выбирается близкая видимая цель. Золотая отметка убрана. Обычная кнопка
действия взаимодействует с этой же целью. Меню и вид от первого лица отключают
помощь. Старая world_tooltips_v1 поддерживает карточки, но не новый выбор целей.
Основной мод и Sun’s Dusk не требуют этой сборки.

For assisted third-person selection use the new `world_selection_v1` test app
and its adjacent `RequiemEngineUI/Launch UI Test.command`. A valid crosshair
target wins; otherwise choose a nearby visible target. The gold marker is removed.
Normal activation uses that target. Menus and first person disable assistance.
The older world_tooltips_v1 supports cards without assisted selection. Core and
Sun’s Dusk do not require this build. Spell/combat aim remains unchanged.

Sun’s Dusk не обязателен. Если он установлен (API6), поддерживаемые действия
«Употребить», «Помыться» и другие входят в нашу карточку с клавишами F/R.
Неоднозначные и нестандартные подсказки сохраняют исходный вид. Файлы Sun’s Dusk
не изменяются. Поддерживается и набор обычной, солёной и подозрительной воды:
обычная клавиша «Активировать» сохраняется, но её подпись/рамка не выводятся.

Sun’s Dusk is optional. With API6 installed, supported consume/bath and other
actions join the card using F/R prompts. Ambiguous/custom prompts retain their
original UI. No Sun’s Dusk files are modified. Water/saltwater/suspicious-water refill
prompts are included; native Activate remains the action, without a key label.

В новой тестовой сборке дополнение скрывает стандартные подсказки объектов под
прицелом: предметов, дверей, контейнеров, NPC и существ. Подсказки внутри меню
сохраняются. В мире отображается компактная Lua-карточка в стиле Requiem: действие,
название, урон/защита, вес и цена. Пробитие брони и описания зачарований
не выводятся. Наши F-действия и сведения о замке/найденной ловушке входят
в ту же карточку. До первого открытого разговора NPC подписан расой;
после — именем. Знакомство сохраняется для конкретного NPC. Для разработчиков доступен
`openmw.ui._requiemWorldTooltips.getTarget(self)`; он возвращает реальный объект
нативного фокуса или nil, в том числе при открытых меню. `suppress(self,true)`
продлевает скрытие на два кадра; `suppress(self,false)` сразу снимает его.
Дополнение продлевает скрытие каждый кадр через существующий PLAYER owner.
Без дополнения, после прекращения обновлений или без нового API работают
обычные подсказки. Нужна сборка из `dist/openmw_ui_test/world_tooltips_v1/`.

The world_tooltips_v1 test engine lets this companion suppress native crosshair
cards for every object class while retaining all GUI tooltips. The companion draws a compact Requiem Lua card: action, title, normal damage/
armor, weight and value. AP/enchantment prose is omitted. Existing F actions and
known lock/trap information share the card. NPCs show their race until a real
conversation opens; introductions save per reference. The private version1 API
`openmw.ui._requiemWorldTooltips.getTarget(self)` returns the actual native focus
object or nil (also nil in GUI mode). `suppress(self,true)` renews a two-frame
lease; false releases it. This companion renews every frame through the existing
PLAYER owner. Removing/stopping it restores normal cards automatically; older
engines ignore this optional feature.

Это отдельная экспериментальная директория данных для собственной сборки OpenMW.
Добавьте её **после Requiem** и после Requiem UI, если он установлен, затем
полностью перезапустите игру. Requiem UI не обязателен.
Дополнительные `.omwscripts` / `.omwaddon` включать не нужно: используется
единственная существующая регистрация PLAYER из Requiem. Основной архив мода
этот каталог не включает.

Для временного теста распакуйте оба отдельных архива в одну папку, чтобы рядом
лежали `OpenMW Requiem UI Test.app` и `RequiemEngineUI`. Запустите
`RequiemEngineUI/Launch UI Test.command`: он использует обычный профиль и добавляет
этот data-каталог только для данного запуска, без правки конфигурации. Запуск
самого приложения отдельно не подключает дополнение. Для постоянного подключения
можно добавить этот каталог данных вручную; RequiemUI для него не требуется.

При наличии `openmw.ui._requiemChargenAppearance.version == 1` раса, пол, лицо
и волосы выбираются прямо в полнофигурном окне. Тело и текст особенностей расы
обновляются после подтверждённого движком изменения. На узком экране особенности
доступны на соседней вкладке. Списки, полосы прокрутки, перемещение и размеры окон
используют общие элементы оформления Requiem. Requiem UI не требуется.

«Продолжить» находится в общей нижней полосе с клавишей E; там же показаны
подсказки вращения и приближения камеры. Отдельной большой панели действий нет.
Кнопка ждёт подтверждения последнего изменения внешности. Чужие предметы в мире
показывают «Украсть» вместо «Взять» по существующей проверке владельца и фракции.

Камеру можно вращать перетаскиванием мыши по персонажу или стрелками под ним.
Колёсико мыши над персонажем плавно меняет приближение. Камера держится
на уровне груди; при открытии выбирается ракурс с учётом стоящих рядом актёров.
Стартовые характеристики показываются вместе с навыками и особенностями расы.
Для этого дополнения нужна соответствующая текущая версия основного Requiem.

Перед применением звериной расы (каджит/аргонианин) снимается обувь, чтобы она
не искажала ноги в предпросмотре. Обувь остаётся в инвентаре; остальное снаряжение
сохраняется. При возврате к обычной расе обувь автоматически не надевается.

«Продолжить» доступно после применения последнего выбора; завершение ожидает
подтверждения движка и сохраняет ту же остановку стартового сценария. При ошибке
можно повторить применение. Текущий выбор и намерение завершить сохраняются,
а после загрузки создаётся новая сессия и повторяется желаемое изменение.

Без нового API остаётся прежняя кнопка изменения внешности. Если доступна только
`openmw.ui.REQUIEM_CHARGEN_MODE_CLEANUP == 1`, она возвращает в предпросмотр после
закрытия стандартного выбора класса. Без обеих возможностей сохраняется маршрут
с настоящей кнопкой «Назад». Остальные стартовые меню остаются на месте.
Это не автоматическое нажатие нативного «ОК»: новый маршрут применяет внешность
через отдельный API собственной сборки движка. Сам overlay движок не исправляет.

Файл в `scripts/Requiem/` здесь **сгенерирован из текущего core**, а не является
отдельной вручную поддерживаемой копией. После изменения исходного владельца:

```sh
python3 tools/build_engine_ui_companion.py
python3 tools/build_engine_ui_companion.py --check
python3 tools/test_engine_ui_companion.py
python3 tools/check_project.py --test tools/test_engine_ui_companion.lua tools/test_engine_appearance.lua
```

Для отключения удалите эту директорию данных из профиля и перезапустите игру.
Текущее сохранение состояния поддерживается; миграции старых версий не добавлены.
Модельные проверки не заменяют проверку в собственной сборке OpenMW.

This is a separate experimental data root for the custom OpenMW build. Load it
after core Requiem and, if installed, Requiem UI, then fully restart. Requiem UI
is not required. It reuses the existing
PLAYER registration; do not add another `.omwscripts` or `.omwaddon`. The main
Requiem archive excludes this directory.

For a temporary test, extract both independent archives into the same folder,
placing `OpenMW Requiem UI Test.app` beside `RequiemEngineUI`. Run
`RequiemEngineUI/Launch UI Test.command`: it uses the normal profile and appends
this data root for that process without editing configuration. Launching the app
alone does not activate the companion. You may instead add its data directory
manually for a persistent installation; RequiemUI is not required.

With `openmw.ui._requiemChargenAppearance.version == 1`, choose race, sex, face
and hair directly in the full-body window. The body and canonical Requiem racial
description update after the engine confirms the latest selection. Narrow
screens place racial information on the neighboring tab. Shared Requiem lists,
scrollbars and movable/resizable windows supply the presentation.

Continue uses the shared bottom E action strip alongside orbit/zoom guidance,
without a separate large action panel. It waits for the latest applied appearance.
Foreign world-item pickups read Steal instead of Take using the existing personal/
faction ownership check.

Drag over the character or use the arrows below to orbit the chest-level camera.
The mouse wheel over the character smoothly adjusts zoom. Initial framing checks
nearby actors as well as scenery. Racial details include starting attributes.
Use the matching current core Requiem version with this companion.

Before applying a beast race (Khajiit/Argonian), worn boots are unequipped so
they cannot distort the preview legs. The item stays in inventory and all other
gear is preserved. Switching back does not automatically re-equip the boots.

Continue waits for the latest change to apply, then waits for native completion
before releasing the existing race-stage lease. Failed changes offer Retry.
Current saves retain the desired selection and completion intent; loading starts
a new native session and reapplies that selection rather than trusting a saved
queued action.

Without the new API the existing native Edit Appearance route remains. The
older exact numeric `openmw.ui.REQUIEM_CHARGEN_MODE_CLEANUP == 1` capability still
returns repeated native edits to the review. Without the cleanup capability the standard native race dialog is used,
with Requiem styling and no separate character review. World cards/discovery
remain available on ordinary OpenMW. Other startup menus stay in core. The inline route
uses the custom engine API rather than automating native OK; this data overlay
does not itself patch the engine.

The overlaid script is generated from the isolated optional template
`tools/engine_ui_source/chargen_race_preview.lua`; core no longer contains the
full-body appearance controller. Rebuild/check with
the commands above rather than editing it. Remove this data root and restart to
disable it. Current-state save/load is supported; old-save migration is absent.
Native behavior still needs testing with the matching custom engine build.
