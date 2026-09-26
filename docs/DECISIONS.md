# Canonical Decisions

Этот файл содержит особенно важные межсистемные решения.

## Character progression — FINAL

На каждом уровне игрок получает 2 очка характеристик.

Нельзя вложить оба очка в одну характеристику:
максимум +1 к конкретной характеристике за один уровень.

Обычный лимит характеристики 100 в custom level-up UI снят.

Health / Magicka / Stamina не должны автоматически увеличиваться от повышения соответствующих характеристик после создания персонажа.

Максимальные Health / Magicka / Stamina увеличиваются отдельным выбором:
+5 к выбранному ресурсу за уровень.

Характеристики влияют на стартовые значения H/M/S при создании персонажа.

## Attribute Armor Penetration — FINAL

Ни одна характеристика не должна увеличивать Armor Penetration.

Armor Penetration зависит от weapon skill / связанных оружейных систем, но не от STR/AGI/INT и т.п.

## Movement weight — FINAL

Вес инвентаря не влияет на скорость движения.

Для штрафов движения учитывается только надетая броня.

## Balance constants — FINAL

Все основные настраиваемые числовые gameplay-константы должны быть централизованы в developer-facing balance config.

## Localization — FINAL

Поддерживать RU и EN.

Любой новый пользовательский текст должен учитывать обе локализации.

## External asset policy — FINAL

N'Garde 1.4.3 является внешней зависимостью.

Анимации N'Garde не должны копироваться или перераспространяться внутри архива Requiem.

## Equipment source policy — FINAL

Разрешённые источники канонического equipment pool:

- Morrowind
- Tribunal
- Bloodmoon
- OAAB Data
- Tamriel Data

WEP исключён полностью:
не использовать ни его предметы, ни его модели.

Community Equipment Integration не используется.
