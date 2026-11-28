# Requiem UI — optional companion / опциональный мод

Requires the main Morrowind Requiem mod and its shared UI/gameplay helpers.
This directory is a separate OpenMW data root; its files are not active merely
because the parent Requiem directory is installed.

## Собственное оформление окон — 2026-10-31

В диалоге «Прощайте» находится по центру в отдельной нижней строке под обеими
панелями: рамка клавиши Esc и светлая подпись, как у кнопок наших меню.
Это исходная кнопка игры с обычными правилами завершения разговора;
пересборка OpenMW не требуется. IMPLEMENTED; проверки структуры и пяти размеров
окна TESTED, визуальная проверка исправления в игре UNTESTED (2026-11-08).
Рамка и Esc теперь заданы в разметке самой кнопки: прежние свойства внутри
скина MyGUI не применялись. Цвета рамки и Esc заданы явными RGB-значениями темы:
цветовые подстановки в разметке не раскрываются. После обновления полностью
перезапустите игру.

Companion также содержит тему Requiem: плоские тёмные панели, спокойные
заголовки, обычный игровой шрифт и тёплое выделение выбора. Она охватывает
12 окон, которые напрямую меняет Interface Reimagined: диалог, инвентарь,
торговлю, магию, характеристики, карту, выбор предмета, покупку заклинаний,
ремонт у торговца, путешествия, обучение и загрузку. Общие элементы оформления
применяются и к обычным диалогам, кнопкам и полосам прокрутки.

Interface Reimagined для этой темы не нужен. В другом профиле ставьте эту
директорию после Requiem и остальных UI-ресурсов. Для самостоятельной темы
отключите Interface Reimagined и старый адаптер
`compat/interface_reimagined_0_6_7`. Эта тема использует игровой шрифт.

Личный инвентарь и магия теперь открываются в двух окнах Requiem с общим
оформлением. В навигации нажмите вправо для инвентаря или влево для магии.
Чтобы передвинуть окно Requiem, потяните за заголовок левой кнопкой мыши.
Чтобы изменить размер, потяните за золотую метку в правом нижнем углу.
Так можно настроить и Избранное, ремёсла, списки инструментов и окна
создания персонажа. Игра запоминает положение и размер каждой панели
для всего профиля, в том числе после перезапуска.
В штатных окнах обучения, путешествий, ремонта, выбора предмета и покупки
заклинаний тема также включает перенос и растягивание. При новом открытии
движок может снова поставить такой диалог в центр.
Из профиля OpenMW уберите `InventoryExtender.omwscripts` и
`MagicWindowExtender.omwscripts`, а также обе директории данных этих модов.
Полностью перезапустите игру. Stats Window Extender для наших окон не нужен: вкладка
«Статистика» в меню персонажа показывает формулы ресурсов и текущие бонусы Requiem.

В торговле, карманной краже и сундуке показаны две таблицы с вкладками
личного инвентаря. У каждой стороны свои фильтр и сортировка. A/D меняет
сторону, Shift со стрелками влево и вправо — категорию. Наведите курсор для осмотра и щёлкните
по строке для её основного действия. Ctrl+Enter подтверждает сделку или
забирает всё из сундука. Для переноса из чужого или скриптового сундука
таблица открывает штатное окно.

Основные действия в наших окнах показаны подсказками по центру нижнего края
экрана. Указанная клавиша выполняет действие без наведения на подсказку.
В перках E изучает перк, F открывает персонажа из общего списка, пробел — все навыки.
Общий список сразу выделяет верхнее левое созвездие; подсказки находятся в одной нижней строке.
Escape возвращает из персонажа к перкам; следующее нажатие закрывает перки.
В ремесле E выполняет основную операцию.

При открытии инвентаря камера показывает персонажа спереди в полный рост
с уровня груди. Подведите курсор к самому левому или правому краю экрана,
чтобы осмотреть персонажа по кругу. Отведите курсор от края, чтобы
остановить камеру.
Внизу под описанием предмета видны общая броня персонажа, количество золота и
вес инвентаря. Вес показан вместе с пределом грузоподъёмности.
Наведите курсор на строку инвентаря или магии, чтобы увидеть описание.
Щелчок или **E** надевает или использует предмет, а в магии выбирает
заклинание или предмет для следующего каста. Золотая полоска отмечает
экипировку и выбранную магию. В инвентаре **R** выбрасывает одну вещь из
выбранной стопки. Количество видно рядом с названием, начиная с двух.
Свитки и зачарованные предметы в окне магии находятся во вкладке
«Волшебные предметы». В инвентаре, магии и Избранном категории показаны значками. Название категории видно
при наведении. W/S перемещают выделение, A/D переключают вкладки.
На вкладках «Оружие» и «Снаряжение» столбец «Тип» сортирует, например,
кинжалы и мечи или шлемы и кирасы. Щёлкните по заголовку столбца для сортировки и ещё раз для
обратного порядка. В узком окне кнопка `>` открывает следующие столбцы.
Чтобы поставить или снять звёздочку, выделите строку и нажмите **F**.
Клавиша меняется в **Morrowind Requiem → Интерфейс Requiem → Отметить в избранном**.
Сундуки, тела и инвентарь спутника используют штатные действия
игры. Метки вещей и заклинаний сохраняются для текущего персонажа. Старые
метки двух расширений нужно выставить заново.

Тема загружается из **директории данных**, а не из `RequiemUI.omwscripts`.
Чтобы отключить только Избранное/навигацию/закрытие, отключите скриптовую
запись. Чтобы убрать и оформление, отключите также директорию
`optional/requiem_ui`. После любого изменения полностью перезапустите игру.
Сохранения и игровые правила не меняются. **IMPLEMENTED**; проверки структуры,
ресурсов, сборочного состава и существующих Lua-окон — **TESTED / PASS**.
В OpenMW 0.51 управление мышью проверено в Инвентаре и Обучении. Остальные
ожидающие игровые проверки перечислены в документации проекта.

## Native theme (English)

Goodbye is centered in a separate bottom action row below both dialogue panels,
with the shared Esc keyframe and plain light caption used by our menu hints.
It retains the original native button and conversation rules; no engine rebuild
is needed. IMPLEMENTED; contracts/five-size geometry TESTED, native visual/input
acceptance UNTESTED (2026-11-08). The frame and Esc are explicit layout widgets;
MyGUI did not apply their former skin-child properties. Frame/text colors use
resolved theme RGB; layout color macros do not expand. Fully restart after updating.

The companion includes a Requiem native theme for all 12 direct Interface
Reimagined windows and shared controls. Flat dark surfaces and warm selection
emphasis follow the current Requiem class/alchemy/perk UI. IR is not required;
load this data root after core and other UI resources. For standalone styling,
disable IR and its old 0.6.7 dialogue adapter; IR's separate font-alias settings
are not replaced. Existing native and Requiem gameplay controllers stay.

The picker opens Requiem's matching Inventory and Magic screens. Left-drag
the title to move a floating Requiem window, or the gold bottom-right grip to
resize it. Favorites, workbenches, tool lists and character creation support
the same gestures. Each panel remembers its position and size across
characters and game restarts. The native Travel, Training, Merchant Repair,
Item Selection and fallback Spell Buying dialogs also support both gestures.
OpenMW can recenter those dialogs when they open again. Remove
`InventoryExtender.omwscripts`, `MagicWindowExtender.omwscripts` and their
two data roots from the profile, then restart OpenMW. Trade, pockets and ordinary containers show two inventory tables. Each side
has its own category and sort order. A/D switches sides and Shift+Left/Right
changes category. Hover to inspect and click for the row action. Ctrl+Enter
submits an offer or takes everything from a chest. Owned and scripted chest
transfers, corpse disposal and companion profit use the native controls. Stats Window
Extender is not required for Character/Statistics; Requiem supplies the resource
formulas and current-bonus summary directly. Mark items and spells in the Requiem screens
to use them in Favorites. New marks are saved per character. Marks from the
two retired Extenders are not imported. Native mouse checks cover Inventory and
Training. Other themed dialogs still need in-game visual and input checks.

Inventory opens with a front view from chest height and shows the whole
character. Hold the pointer at the left or right screen edge to orbit the
character. Move the pointer away from the edge to stop.
Owned menus show primary actions in a screen-bottom hint strip. Pressing the
shown key performs the action without pointing at the hint. In Perks, C opens
Character, Space opens All Skills and E learns the selected perk. Escape returns
from Character to Perks; a separate second press closes Perks. Crafting uses E
for its primary operation.

The bottom of Inventory shows the character's total armor rating, gold and
carried weight alongside carrying capacity.
Hover over a row to select it. Left click or **E** uses or equips an item, or
readies a spell or enchanted item. A gold stripe marks equipped gear and readied
magic. In Inventory, press **R** to drop one item from the selected stack.
Stack counts appear after the name starting at two. In Magic, scrolls and
enchanted items appear only on the Magic Items tab.
All categories in Inventory, Magic and Favorites have visible icons. Hover for the category
name. W/S move between rows and A/D switch tabs. The Type column on Weapons
and Apparel sorts by subtype, such as dagger, longsword, helmet or cuirass.
Click a column heading to sort, or click again to reverse the order. The
`>` button pages through columns in a narrow window. Select a row and press
**F** to toggle its favorite star. Change the binding under **Morrowind Requiem
→ Requiem Interface → Toggle favorite**.

Disabling RequiemUI.omwscripts removes companion actions; **remove its data
root as well to disable the visual theme**. No save migration is needed.
Build-time palette values live in the main mod's
`scripts/Requiem/balance_config.lua`, under `uiPresentation.nativeTheme`;
the existing outer/list alpha values are shared. Rebuild generated assets
with `python3 tools/build_requiem_native_theme.py` from the repository root.
The package includes the generator, pinned native source snapshots and
[OpenMW attribution](licenses/OpenMW_NOTICE.txt).

## Установка

1. В лаунчере OpenMW добавьте **эту папку** `optional/requiem_ui` в директории
   данных после основного Requiem.
2. Включите `RequiemUI.omwscripts` после `Requiem.omwscripts`.
3. Для нового предварительного меню отключите старые `UiModes.omwscripts`
   и `UiModes.omwscripts.esp`. Их установленные файлы менять или удалять не нужно.
4. Отключите `tabToClose.omwscripts`: закрытие окон теперь входит в Requiem UI.
   Папку старого мода можно оставить.
5. Полностью перезапустите OpenMW. Настройки находятся на странице **Requiem UI**.

Эквивалентные строки конфигурации для этого checkout:

```ini
data="/Users/aleksey/Code/Requiem/Requiem/optional/requiem_ui"
content=RequiemUI.omwscripts
```

При переносе мода укажите собственный путь к этой папке. Активный профиль
лаунчера автоматически не изменяется.

## Что входит

- **Избранное:** заменяет стандартное окно быстрых клавиш и открывается той же
  игровой кнопкой (по умолчанию F1), включая её переназначение в управлении игрой.
  Показывает предметы и магию, отмеченные в собственных окнах Requiem. Один щелчок выбирает заклинание, надевает/снимает предмет экипировки
  или употребляет зелье, еду, алкоголь. Окно остаётся открытым, количество и
  экипировка обновляются в списке. Жёлтая полоска слева отмечает надетые вещи
  и выбранную магию. Наведение мыши, W/S и стрелки вверх/вниз выделяют строку.
  A и стрелка влево открывают предыдущую вкладку, D и стрелка вправо — следующую.
  С последней вкладки можно перейти на первую и обратно. Для выбора выделенной записи нажмите E или Enter.
  Если при снятии через избранное вещь объединяется со стопкой одинаковых вещей,
  меню сохраняет её строку и клавишу при однозначном объединении.
  Чтобы назначить горячую клавишу, выделите строку и нажмите нужную клавишу
  или сочетание с Ctrl, Alt или Shift. Если сочетание уже занято другим избранным,
  оно перейдёт на выделенную строку. Повтор того же сочетания снимает назначение.
  W, A, S, D и E зарезервированы, в том числе в сочетаниях с Ctrl, Alt или Shift.
  Delete и Backspace также очищают клавишу, Escape закрывает окно.
  Заклинания после выбора применяются обычным способом. Отдельной кнопки Q нет.
  Под пятью вкладками помещается до 13 строк. Если высоты экрана недостаточно,
  окно показывает меньше строк. Книги, инструменты и прочие
  предметы доступны во «Все», без отдельной вкладки «Прочее». Перегруз не мешает
  выбору; при настоящем ограничении сообщение объясняет причину.
- **Выбор окна:** действие открытия инвентаря показывает крест из четырёх
  направлений: вверх — Перки, влево — Магия, вправо — Предметы, вниз — Карта.
  Стрелки и WASD сразу открывают раздел, Enter не нужен: W — Перки, A — Магия,
  D — Предметы, S — Карта. Удерживаемую при открытии клавишу нужно отпустить
  и нажать снова. Мышью можно навести
  и нажать; Tab/Esc закрывают меню. Перки открываются на странице «Все навыки».
  Оформление — компактный полупрозрачный тёмный крест с обычными игровыми
  подписями в центре стрелок и оранжевым выделением, без подсказки снизу.
  Фоновая текстура своя.
  Избранное доступно через игровую кнопку быстрых клавиш независимо от навигации.
  Предварительное меню можно отключить в настройках этого мода независимо от
  Избранного. Без старого UiModes это возвращает стандартное открытие окон.
  Используется клавиша снаряжения из управления игрой, в том числе Tab.
- **Закрытие окон:** По умолчанию Tab завершает диалог и закрывает инвентарь и окна
  Requiem, контейнеры, книги, свитки, журнал, отдых, быстрые клавиши и ремонт
  предметов. В разделе «Какие окна закрывать» на странице Requiem UI можно
  отключить закрытие диалога или включить его для других окон, например торговли.
  Системные окна, создание персонажа, повышение уровня и подтверждения исключены.
  Функция работает и при отключённом предварительном выборе окна.

Действие «Снаряжение» учитывается по назначению в игре. Для окон, перехватывающих
ввод, дополнительно опрашивается физическая Tab. OpenMW не позволяет автоматически
узнать игровое назначение клавиши: если переназначите снаряжение, укажите ту же
клавишу в **Requiem UI → Клавиша закрытия меню**. Своя привязка заменяет Tab;
очистка отключает дополнительный опрос, сохраняя обычное действие снаряжения.

Если старый UiModes включён, новый выбор окна не захватывает управление и
сообщает о конфликте. Избранное и закрытие окон продолжают работать. Проверки клавиш видят
назначения модов, но OpenMW не позволяет проверить все стандартные переназначения
или отменить действие нативного быстрого слота. Используйте свободные клавиши
и свободные нативные слоты.

## Что остаётся в Requiem

Алхимия, зачарование, кузница, готовка, перки, развитие персонажа, инструменты
и остальные необходимые игровые окна. Владельцы использования предметов,
подготовки/применения магии и ограничения экипировки остаются в основном моде.
Текущие правила паузы тоже остаются в Requiem. Companion не меняет камеру,
автоизвлечение оружия или управление NPC и не заимствует исходники/картинки UiModes.

Для отключения скриптовых функций уберите `RequiemUI.omwscripts` из списка и
перезапустите игру. Для отключения темы уберите также директорию данных,
как описано выше. Это отключает необязательные функции и их страницу настроек.
Основной Requiem работает самостоятельно. Когда companion включён, его
обработчик избранного помогает сохранить назначенную клавишу при смене экипировки.

## Состояние и проверки

Назначения клавиш сохраняются для персонажа в новом PLAYER-владельце.
Тестовые назначения прежнего встроенного прототипа не импортируются; старые
сохранения не мигрируются на текущем этапе разработки. Новый предмет после
улучшения/пересоздания нужно отметить и привязать заново.

IMPLEMENTED; статус профильных моделей и ожидающих игровых проверок см. в
`docs/DESIGN/UI.md` и `docs/KNOWN_ISSUES.md` основного репозитория.
Открытие по Tab с tabToClose и переход по Enter в инвентарь проверены в OpenMW0.51.
Это более ранняя проверка: собственная замена tabToClose проверена моделями,
и загрузилась в новом сеансе без старого мода. Её ввод/фокус/закрытие и сохранение
настроек ещё требуют игровой проверки. Для нового оформления и WASD полностью
перезапустите OpenMW: уже запущенный сеанс продолжает использовать старые скрипты.
При выключенном предварительном меню обычное
закрытие инвентаря может оставить нижележащий диалог, как в стандартном управлении.

## English

Add this directory as a separate data root after Requiem and enable
`RequiemUI.omwscripts`. For the new native-window picker, disable both old
UiModes content entries. Restart OpenMW. Settings have their own **Requiem UI**
page. Favorites replaces the native Quick Keys window and follows its game
control binding (default F1), including remapping; there is no separate Q opener.
One row click selects a spell, equips/unequips equipment or uses a consumable.
The window stays open and refreshes quantities/equipped markers in place.
The gold stripe marks worn gear and active magic. Hover or use W/S or Up/Down to
highlight a row, then press E or Enter to use it. A or Left opens the previous tab.
D or Right opens the next tab. The first and last tabs wrap in either direction.
When unequipping through Favorites
merges an item into an identifiable stack, its row and key follow that stack.
Press a key or a Ctrl, Alt or Shift combination to bind it to the highlighted row.
A chord used by another favorite moves to this row. Press it again to clear it.
WASD and E are reserved, including combinations with Ctrl, Alt or Shift.
Delete and Backspace also clear the binding. Escape closes the window.
Native quick slots can still respond to their assigned keys. OpenMW exposes
only some native control bindings for conflict checks.
Up to 13 rows fit below the five tabs. Shorter viewports show fewer rows.
Books, tools and other
miscellaneous entries remain in All without a separate Other tab. Encumbrance
does not prevent selection; actual restrictions receive specific explanations.
Also disable `tabToClose.omwscripts`;
its installed files can remain. The picker checkbox can be disabled
independently. With old UiModes enabled, the new picker stays inactive and
Favorites and menu dismissal remain usable. Source mods and engine files are
never modified. Dismissal has an independent switch and per-window choices:
Dialogue and the eight original tabToClose windows start enabled. The ten
remaining window types, including Barter, are opt-in. System, chargen,
level-up and confirmation modes are excluded. Native Inventory follows game
controls; GUI-consumed input also uses physical Tab initially. If Inventory is
rebound, set the same extra close binding here: public native-key discovery is
unavailable. A custom binding replaces Tab; clearing it disables extra polling.
Opening still waits past the initial polling frame. Native Tab opening with the
old external mod was verified earlier; standalone own dismissal/focus/rebinding/
current preferences remain UNTESTED; standalone
startup without the external script is verified. With the picker disabled, native inventory
closing may leave an underlying unselected dialogue, matching native fallback.

The picker has four directions: Up opens the existing All Skills perk window,
Left opens Magic, Right Inventory, Down Map. WASD duplicates these directions:
W=Perks, A=Magic, D=Inventory, S=Map. A fresh press opens directly; keys held when
opening need release/repress. The compact transparent dark cross uses native
captions centered within the arrows, orange hover and original Requiem artwork,
without a footer hint;
mouse hover/click also works. Favorites uses the native Quick Keys control. Perks requires a
confirmed profile and enabled preview, independent of its dedicated hotkey.
The new compass/perk handoff is model TESTED / native UNTESTED. More character
information in the perk window is planned for a later pass.
Fully restart OpenMW for the new style/WASD; the already-running session retains
the previous scripts.

The main Requiem mod retains required gameplay windows, item/casting owners and
its real-time menu policy. Disabling this companion restores native navigation
when no other navigation mod is active. Current character bindings save/load;
the previous embedded prototype is not imported. Native acceptance is separate
from model tests.
