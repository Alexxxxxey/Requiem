# Requiem Reqtificator

## Русский

Это отдельная программа подготовки совместимости для OpenMW. Скачайте вариант
для своей системы и процессора: Windows, Linux или macOS; x64 (`amd64`) либо
ARM64 (`arm64`). Устанавливать Python, Lua, Go или .NET не требуется. Go нужен
только разработчику для сборки программы; интерпретатор Lua встроен в неё.

Версия 0.2.1 также объединяет знакомые Requiem зелья и магические свитки.
Патч восстанавливает итоговую запись стороннего мода, а связанные LOAD-скрипты
сохраняют изменённые модель, иконку, текст свитка и привязанный скрипт.
Эффекты, сила, длительность, стоимость и вес остаются у существующих владельцев
Requiem. Переработанные предметы всегда получают наши названия, соответствующие
их новым эффектам; сторонние переименования на них не переносятся. Названия
непереработанных предметов и записей, исключённых из преобразования, сохраняются.
Без внешних изменений сохраняются наши обычные значки.
Зелье с индивидуальным оформлением сохраняет свой ID в рюкзаке; его механики
по-прежнему определяются утверждённым соответствием. Скриптовые варианты зелий
не подменяются, удалённые записи не восстанавливаются, смена свитка на обычную
книгу учитывается. Сочетание скрипта с новой механикой требует проверки и
показывается в разделе «Зелья и свитки» отчёта.

Новые ID зелий/свитков не получают придуманную классификацию: эта часть работает
с существующими точными каталогами. `--include-mod` продолжает относиться к
новому снаряжению. После изменения модов или обновления Requiem пересоберите
патч, оставьте его последним в списке и полностью перезапустите игру.

Поместите папку своего варианта, например `darwin-arm64`, внутрь установленного
Requiem: `Requiem/Reqtificator/darwin-arm64/`. Рядом с каталогом `Reqtificator`
должен находиться каталог `scripts/Requiem`. Программа читает актуальные таблицы
Lua из установленного Requiem: они не зашиты в исполняемый файл.

Запустите `Run Reqtificator.cmd` в Windows, `Run Reqtificator.command` в macOS
или `Run Reqtificator.sh` в Linux. Можно также запустить исполняемый файл из
терминала. Для просмотра параметров:

```sh
./Reqtificator --help
```

Если автоматическое определение путей не подходит, укажите их явно:

```sh
./Reqtificator --config "/путь/openmw.cfg" --root "/путь/Requiem" --language ru
```

В Windows исполняемый файл называется `Reqtificator.exe`. Пути с пробелами нужно
заключать в кавычки. `--root` указывает на каталог Requiem, содержащий `scripts`,
а `--config` — на конфигурацию OpenMW с активным порядком загрузки.

Читается выбранный файл и подключённые им каталоги `config=`. Если у вас
нестандартный запуск OpenMW с дополнительными параметрами командной строки
или отдельными настройками базовой установки, передайте конфигурацию с полным
набором активных `data` и `content`. Неизвестные программе пути установки
`?local?` и `?global?` требуют явных путей; программа сообщает об этом и
останавливается, чтобы не создавать патч по неполному набору данных.

Программа читает активные плагины в порядке загрузки, берёт итоговую запись
предмета и меняет только поля, которыми управляет Requiem. Модели, иконки,
части тела и прочие неуправляемые поля сохраняются. Исходные моды и конфигурация
OpenMW не редактируются. Предыдущий результат генерации исключается из входных
данных.

В зависимости итогового плагина попадают только моды, предоставляющие записанные
предметы, использованные данные внешнего вида/названия или связанные зачарования,
скрипты и части тела, вместе с зависимостями этих модов. Несвязанный ESP не
становится зависимостью только из-за присутствия в списке загрузки. В отчёте
зависимости патча показаны отдельно от полного списка обработанных плагинов.

Результат по умолчанию находится в `Requiem/generated/Reqtificator`. Добавьте
каталог результата в `data` OpenMW и включите сгенерированный плагин **после
всех плагинов, изменяющих предметы**. Программа печатает необходимые строки
настроек после успешной генерации. После изменения набора или порядка модов
запустите генерацию заново.

В каталоге результата:

- `Requiem_Reqtificator.omwaddon` — итоговый плагин совместимости.
- `scripts/Requiem/reqtificator_generated.lua` — каталог импортированных предметов.
- `report.html` — отчёт для просмотра в браузере.
- `report.json` — подробные данные для проверки и разработки.

Для новых предметов стороннего мода включите его явно:

```sh
./Reqtificator --include-mod "My Weapons.omwaddon"
```

Без `--include-mod` новые предметы из сторонних плагинов автоматически не
импортируются. Знакомые Requiem предметы при этом получают свои точные правила,
включая предметы из утверждённого списка дополнений для крафта.

Если надёжно определить материал не удалось, предмет попадёт в отчёт.
Название, модель и высокий исходный урон сами по себе не считаются достаточным
основанием назначить материал. Разрешения на крафт, улучшение и снятие
зачарования не выдаются автоматически.

`--dry-run` позволяет проверить входные данные без записи результата.
`--out DIR` задаёт отдельный каталог результата; `--language en` переключает
сообщения и HTML-отчёт на английский. `--check` проверяет, соответствует ли уже записанный
результат текущим входным данным, без перезаписи; указывайте тот же язык, что и
при генерации. Эта программа не заменяет
запуск самой игры.

## English

Version 0.2.1 also merges known Requiem potions and magical scrolls. The overlay
restores the independent winning record; connected LOAD owners preserve changed
models, icons, scroll text and attached scripts while existing Requiem
owners retain effects, strength, duration, price and weight. Without external
changes, authored Requiem art remains. Managed items always use authored Requiem
names matching their replacement effects, ignoring external renames. Unmanaged
items and skipped conversions retain their names. Customized potion aliases keep their
inventory ID. Scripted aliases are not converted; deleted records are not
revived and scroll-to-book changes are respected. Scripts combined with managed
mechanics are listed for review in the Potions and scrolls report section.

Consumables use exact existing catalogues, without guessing mappings for new
IDs. `--include-mod` still opts new equipment into its conservative import.
Regenerate after changing mods/updating Requiem, load the overlay last and fully
restart the game. Input plugins are never edited.

This is a standalone OpenMW compatibility generator. Choose the release for
your operating system (Windows, Linux or macOS) and CPU (`amd64` for x64,
`arm64` for ARM64). Users do not need Python, Lua, Go or .NET installed. Go is
only a build-time requirement; the Lua interpreter is included in the program.

Place the selected release directory inside your Requiem installation, for
example `Requiem/Reqtificator/linux-amd64/`. The Requiem root must contain
`scripts/Requiem`. The program reads the installed Lua balance tables, so those
tables are not frozen into the executable.

Run the supplied `Run Reqtificator` launcher, or use a terminal:

```sh
./Reqtificator --help
./Reqtificator --config "/path/openmw.cfg" --root "/path/Requiem" --language en
```

On Windows the executable is `Reqtificator.exe`. Quote paths containing spaces.
`--root` selects the Requiem directory containing `scripts`; `--config` selects
the OpenMW configuration that declares the active load order. Standard paths
are detected automatically when possible.

The selected file and its `config=` chain are read. If your OpenMW launch adds
command-line overrides or separate installation-level settings, supply a
configuration containing the complete active `data` and `content` lists.
Installation-dependent `?local?` and `?global?` tokens require explicit paths;
the generator stops with an explanation rather than guessing those paths.

The generator reads active plugins in load order and applies Requiem rules to
the winning item record. Models, icons, body parts and other unmanaged fields
are preserved. Source mods and OpenMW configuration are read only. The previous
generated patch is excluded from the input.

Output masters include only providers of emitted items, contributed appearance
or names, and linked enchantments, scripts and body parts, plus those providers'
declared dependencies. Unrelated ESPs do not become masters merely because they
are active. The report lists patch dependencies separately from all scanned
input plugins.

Output defaults to `Requiem/generated/Reqtificator`. Add that directory to
OpenMW's `data` paths and enable the generated plugin **after all plugins that
change items**. Successful generation prints the required configuration lines.
Run it again after changing your mod set or load order.

The output contains:

- `Requiem_Reqtificator.omwaddon`: the final compatibility plugin.
- `scripts/Requiem/reqtificator_generated.lua`: imported item metadata.
- `report.html`: a report you can open in a browser.
- `report.json`: detailed machine-readable audit data.

Use `--include-mod "My Weapons.omwaddon"` to opt a third-party plugin into new
item import. New third-party items are not imported without this explicit
option; known Requiem items still use their exact rules, including approved
crafting imports. Unresolved materials are reported for review, rather than guessed
from names, models or high damage. Crafting, improvement and disenchanting
permissions are not enabled automatically. `--dry-run` validates inputs without
writing output; `--out DIR` selects another output directory. `--check` verifies
existing generated files against the current input without rewriting them;
use the same `--language` as during generation because it also selects the
HTML report language.

## Developer builds / Сборка для разработчика

From the Requiem repository root / из корня репозитория:

```sh
python3 tools/build_reqtificator.py
python3 tools/build_reqtificator.py --all
python3 tools/build_reqtificator.py --target windows-amd64 --target linux-arm64
```

Choose one build command. The default builds the host target; `--all` builds all six OS/CPU combinations.
Go tests run once before compilation. Output goes to
`dist/reqtificator/<os>-<arch>/`, including a launcher, this README, dependency
licenses and SHA-256 checksums. Every target uses the same temporary source
snapshot; `SOURCE_SHA256.json` records its inputs. CGO is disabled. No ZIP is created. `--force`
only replaces a release folder bearing this builder's marker. Cross-compilation
does not constitute a native OS launch or gameplay test.

After building all targets, verify their formats and checksums / после сборки
всех вариантов проверьте форматы и контрольные суммы:

```sh
python3 tools/test_reqtificator_distributions.py
```

Сборка по умолчанию создаёт вариант для текущей системы. `--all` создаёт шесть
вариантов; тесты Go выполняются один раз перед сборкой. Каждый каталог содержит
готовую программу, стартовый файл, эту инструкцию, лицензии и контрольные суммы.
Все варианты собираются из одного снимка исходников с контрольными суммами
в `SOURCE_SHA256.json`. Для замены предыдущей собственной сборки добавьте
`--force`. CGO отключён. ZIP автоматически не создаётся. Успешная кросс-компиляция не
означает, что запуск проверен на каждой системе.
