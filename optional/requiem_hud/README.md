# Requiem HUD

Самостоятельное дополнение к основному Requiem для обычного OpenMW 0.51.
Работает с RequiemUI и без него. Подключите папку `optional/requiem_hud`
в списке папок данных OpenMW после Requiem и других тем HUD, отметьте
`RequiemHUD.omwscripts` в списке файлов и перезапустите игру.

Внизу слева показан запас сил, по центру здоровье, справа магия. Компас
следует за камерой. Справа вверху источники одного эффекта располагаются в ряд. Например, у двух прибавок к максимуму здоровья будут две соседние иконки, каждая со своей полоской времени. Все призванные существа занимают один общий ряд. Пока вы удерживаете поток на себя, видна его иконка без таймера. Постоянные эффекты и ячейки оружия и заклинания скрыты.
Над запасом сил видны название и количество выбранных стрел, болтов или метательного оружия.
Над магией — название заклинания или зачарованного предмета, выбранного для каста.
При использовании кровати или стула полоски ресурсов и эти подписи скрываются
до завершения сцены. Во время лежания и сидения внизу видны подсказки управления.
В списке эффектов сначала идут положительные, затем отрицательные, без
разделителя и дополнительного промежутка. В каждой части выше стоят эффекты,
которым осталось больше времени, ниже — те, которые скоро закончатся.
Для строки с несколькими источниками берётся время ближайшего истечения;
удерживаемые эффекты без таймера стоят после всех временных положительных
эффектов и перед отрицательными. Временный и удерживаемый источники одного
эффекта показаны в отдельных строках. Внутри строки долгие источники справа,
короткие слева. Значки положительных эффектов нейтральные с золотистой полоской,
а у отрицательных и значок, и полоска красные.
У смешанного зелья каждый эффект относится к своей части списка.
Прицел — небольшая точка. Во время подкрадывания вокруг неё раскрывается простой глаз,
а в закрытом состоянии по сторонам точки видны две прямые линии. Размер точки постоянный.
Над прицелом заряд оберега или Зеркала Шалидора показан тонкой золотой дугой
без цифр в центре. Это относится и к зачарованным предметам.
Индикатор дыхания остаётся игровым.

Над каждым видимым противником, который сейчас атакует персонажа, показаны имя и шкала с текущим и максимальным здоровьем. Чем дальше противник, тем меньше шкала. До первого разговора вместо имени NPC видна его раса. У существ отображается их название.

В настройках модов на странице **Requiem HUD** можно скрыть или показать
новые элементы во время игры. Чтобы вернуть штатные шкалы и миникарту,
отключите **и папку данных HUD, и RequiemHUD.omwscripts** в профиле,
затем перезапустите OpenMW. Штатная разметка выбирается при запуске.
Выключение настройки возвращает прежнее оформление глаза и заряда оберегов.
Для возврата штатного рисунка прицела также нужны отключение папки данных HUD
и перезапуск.

## English

An optional add-on for core Requiem on stock OpenMW 0.51. RequiemUI and the
experimental engine build are optional. Add this directory as a separate
data root after Requiem and other HUD themes, enable `RequiemHUD.omwscripts`
in Content Files, then restart OpenMW.

Fatigue, Health and Magicka appear along the bottom. A camera compass and rows
of effect icons replace the minimap and equipment boxes. Sources of the same
effect appear side by side in the upper right, each with its own countdown bar.
All summoned creatures share one row. Held self channels show an icon for the duration of the channel.
Beneficial effects come first, followed immediately by adverse effects with
no divider or extra gap. Each part sorts by remaining time: longer above,
soon-expiring below. A grouped row follows its nearest source expiry. Untimed
held effects follow all timed beneficial effects and precede adverse effects.
Timed and held sources of the same outcome occupy separate rows.
Within a row, longer sources are at the right and shorter
ones at the left. Beneficial icons remain neutral with gold countdown bars;
adverse icons and bars are red. Each outcome of a mixed potion belongs to its
own part of the list.
The selected ammunition or throwing stack appears above Fatigue with its count.
Using a bed or chair hides the resource meters and their selection captions
until the scene ends. Bottom control hints appear while lying or seated.
The spell or enchanted item selected for casting appears above Magicka. Each visible enemy attacking you has an overhead bar showing current / maximum Health. Distant enemies have smaller bars. Creatures show their names. An NPC shows their race until you speak to that individual.

The reticle is a small dot. While sneaking, simple eyelids open around the same
fixed-size dot. A closed eye has two straight strokes on either side of it.
Ward and Shalidor's Mirror power appears as a thin gold arc above the reticle
without numeric values in the center, including enchanted-item sources. The native
breathing indicator remains available.

The **Requiem HUD** mod setting controls the overlay during play. To restore
the original minimap and resource bars, disable both the HUD data directory
and its content file in the profile and restart.
The setting restores the core eye and Ward meter styling during play. Restoring
the original crosshair texture also requires removing the HUD data directory
and restarting.
