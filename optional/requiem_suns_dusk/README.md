# Requiem — Sun's Dusk Compatibility

Отдельный игровой патч для **Requiem и Sun's Dusk** на OpenMW 0.51.
Требуется актуальный Requiem с разделением совместимости от 2026-11-06 и
проверенная версия Sun's Dusk с PLAYER API6. Патч содержит только свои Lua-файлы;
оригинальные файлы Sun's Dusk не заменяются.

## Установка

1. Распакуйте отдельный ZIP в собственную папку либо используйте эту папку
   `optional/requiem_suns_dusk` из репозитория.
2. Добавьте её в **Data Directories** OpenMW после Requiem и Sun's Dusk.
3. В **Content Files** включите `RequiemSunsDusk.omwscripts` **после**
   `Requiem.omwscripts` и `Sun's Dusk.omwscripts`. Все обычные зависимости
   двух модов должны быть установлены.
4. Перезапустите OpenMW. Игровой профиль автоматически не изменяется.

Отдельный `.omwaddon` не нужен: записи переопределяет LOAD-скрипт патча.
Порядок подключения и наличие всех проверенных записей проверяются до правки.
Для отключения уберите подключение `RequiemSunsDusk.omwscripts` и его папку
данных из профиля, затем перезапустите игру. Перенос состояния между версиями
и удаление патча посреди прохождения пока не поддерживаются.

## Что делает патч

- Переносит из ядра интеграцию еды и кухни: блюда Requiem утоляют голод,
  классификацией еды и её собственными эффектами управляет Requiem;
  очаги и предложение готовить у трактирщика открывают нашу кухню.
- Отключает положительные и отрицательные эффекты Sun's Dusk: потребности,
  температурные состояния, намокание, питание, режим сна, купальные средства,
  рюкзаки, напитки и шаблоны приготовленной еды. Старое правило «только штрафы»
  удалено.
- Блокирует изменения здоровья, магии и запаса сил непосредственно скриптами
  Sun's Dusk, включая дополнительное восстановление во сне, вредную пищу,
  температурный урон и расход сил при рубке. Отключает повреждение экипировки
  водой. Обычные действия движка и собственные эффекты Requiem сохраняются.
- Сохраняет расчёт потребностей, еду, питьё, купание и походные взаимодействия.

**Requiem Engine UI и оформление подсказок остаются в прежних компонентах.**
Они работают и без этого игрового патча. Собственные тексты/виджеты Sun's Dusk
могут по-прежнему описывать отключённые бонусы; их переработка сюда не входит.

Настройки разработчика находятся в `scripts/RequiemSunsDusk/balance_config.lua`.
Это настройки запуска, а не переключатель во время игры. Новых эффектов
Requiem для потребностей пока нет. Каталог точных переопределений и контрольные
суммы проверенных исходных данных находятся в `scripts/RequiemSunsDusk/records.lua`.
Поддержка другой версии Sun's Dusk требует повторного аудита.

Проверены Lua-модели разделения, кухни/еды, текущего сохранения и настроек,
а также изолированный запуск OpenMW: 358 записей, настоящие игровые коллекции
эффектов/ресурсы и употребление созданного напитка. Полное прохождение с обоими
модами, все сценарии взаимодействий и игровое сохранение/загрузка остаются
**UNTESTED**.

## English

Separate gameplay patch for **Requiem + Sun's Dusk**, OpenMW 0.51. Requires
Requiem with the 2026-11-06 gameplay/presentation split and the reviewed Sun's
Dusk PLAYER API6 build. Add this directory as a separate data root, enable
`RequiemSunsDusk.omwscripts` **after both mods' scripts**, then restart OpenMW.
Their normal dependencies remain required. No original mod files are replaced;
the patch's LOAD script owns the record overrides. No separate addon is needed.
To disable, remove this scripts entry/data root and restart. Version migrations
and mid-playthrough removal are not supported at this development stage.

Moves the existing food classification, cooked-food registration, cooking-station
integration and innkeeper redirect out of core. Disables Sun's Dusk beneficial
and harmful effects, including needs, temperature/wetness, sleep/diet profiles,
bathing products, backpacks and native/generated drink/food templates. Also
blocks its direct Health/Magicka/Fatigue changes (including extra sleep healing
and woodcutting fatigue), and water equipment damage. Native engine changes and
Requiem's own effects are preserved. Need meters and interactions continue.

Requiem Engine UI and world prompts remain in their existing components and
work without this gameplay patch. Sun's Dusk's own text/widgets may still
describe disabled bonuses. New Requiem need effects are not implemented yet.
Developer configuration: `scripts/RequiemSunsDusk/balance_config.lua`, applied
at startup. Exact record identities and audited input hashes: `records.lua`.
Other Sun's Dusk builds require a fresh audit.

Lua models cover separation, food/cooking, settings and the current-load
lifecycle. Isolated native OpenMW checks cover all 358 records, real actor
collections/resource guards, and consumption of a generated empty-effect drink.
Full-profile gameplay, all interactions and native save/load remain UNTESTED.
