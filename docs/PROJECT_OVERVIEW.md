# Morrowind Requiem

Morrowind Requiem — крупный gameplay overhaul для OpenMW, частично вдохновлённый философией Skyrim Requiem, но не являющийся прямым портом его механик.

Главные цели:
- более выраженная специализация персонажа;
- значимые характеристики и навыки;
- более глубокая магия;
- более тяжёлое и осмысленное развитие персонажа;
- переработка боя, скрытности, экономики, крафта и предметов;
- единая согласованная система вместо набора независимых модов.

## Project identity

Проект первоначально назывался ArmorRework.
Полное переименование в Morrowind Requiem произошло в v0.36.

Основные файлы проекта:

- Requiem.omwaddon
- Requiem_RU.omwaddon
- Requiem_EN.omwaddon
- Requiem.omwscripts
- scripts/Requiem/
- l10n/Requiem/
- textures/Requiem/

Поддерживаются RU и EN локализации.

## Balance configuration principle

Все настраиваемые числовые константы gameplay-баланса должны находиться в едином developer-facing balance config.

Не создавать отдельные разбросанные magic numbers без необходимости.

Этот конфиг предназначен для разработчика, а не как пользовательское меню настройки сложности.

## Design philosophy

Skyrim Requiem используется как важная точка сравнения и источник идей, но Morrowind Requiem может отходить от него там, где это лучше подходит Morrowind/OpenMW.

Нельзя предполагать, что механика должна быть идентична Skyrim Requiem только потому, что она им вдохновлена.

Документация проекта является каноническим источником принятых дизайн-решений.

Код показывает текущее состояние реализации, но не всегда является источником намеренного дизайна:
- некоторые системы могут быть временными;
- некоторые могут быть незавершёнными;
- некоторые решения могут быть приняты, но ещё не реализованы.

## Documentation index

- [Documentation index](README.md)
- [Documentation status and audit](DOCUMENTATION_STATUS.md)
- [Development changelog](CHANGELOG_DEV.md)
- [Canonical Decisions](DECISIONS.md)
- [Known Issues](KNOWN_ISSUES.md)
- [Development Changelog](CHANGELOG_DEV.md)

### System design

- [Attributes](DESIGN/ATTRIBUTES.md)
- [Combat](DESIGN/COMBAT.md)
- [Movement and Armor Weight](DESIGN/MOVEMENT.md)
- [Magic](DESIGN/MAGIC.md)
- [Conjuration](DESIGN/CONJURATION.md)
- [Alchemy](DESIGN/ALCHEMY.md)
- [Food and Alcohol](DESIGN/FOOD_AND_ALCOHOL.md)
- [Stealth](DESIGN/STEALTH.md)
- [Pickpocket, Lockpicking and Traps](DESIGN/PICKPOCKET_AND_LOCKPICKING.md)
- [Economy and Trading](DESIGN/ECONOMY.md)
- [Crafting and Smithing](DESIGN/CRAFTING.md)
- [Items and Equipment Database](DESIGN/ITEMS.md)
- [User Interface](DESIGN/UI.md)
- [NPC AI](DESIGN/NPC_AI.md)
- [Compatibility and External Dependencies](DESIGN/COMPATIBILITY.md)
