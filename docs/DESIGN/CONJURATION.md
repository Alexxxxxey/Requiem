# Conjuration

Conjuration находится в активной переработке.

Не считать текущее состояние bound weapons окончательным только потому,
что код уже существует.

## Bound Weapons — IN PROGRESS

Bound weapons сейчас реализуются как отдельная система Requiem.

Последние тесты выявили проблему:

- enchanted / bound weapon charges могли закончиться;
- после этого оружие фактически разряжалось.

Это считается проблемой текущей реализации,
а не желательным gameplay behavior.

Не считать charge depletion нормальным окончательным поведением bound weapon system.

## Mystic Disruption — IN PROGRESS

На bound weapons используется / тестируется эффект,
связанный с Mystic Disruption.

Текущее представление эффекта недостаточно понятное для игрока.

Необходимо, чтобы tooltip / spell description ясно объяснял,
что именно делает эффект.

В частности, ранее возникал вопрос,
является ли magnitude показателем Armor Penetration / armor bypass.

Не фиксировать конкретную механику Mystic Disruption как FINAL,
пока она не подтверждена отдельным дизайн-решением.

Также ранее возник вопрос,
почему эффект относится к Restoration.

School assignment требует отдельной проверки;
не считать текущую школу автоматически окончательной.

## Bound weapon base stats — OPEN DESIGN QUESTION

Обсуждается вопрос:

должны ли bound weapons:

A) сохранять базовые характеристики обычного оружия
и отличаться главным образом magic/enchantment effects;

или

B) также иметь собственные изменённые weapon stats.

Не делать предположение только из текущего кода.

При принятии решения следует отдельно сравнить
с поведением bound weapons в Skyrim Requiem.

## Duration — REVIEW REQUIRED

Duration bound weapon summons должна сверяться
с design goals и Skyrim Requiem reference.

Не изменять duration автоматически только потому,
что другие параметры spell power меняются.

## Conjuration perk/spell pass — IN PROGRESS

Требуется дальнейший review:

- perk tree;
- summon progression;
- bound weapons;
- spell tiers;
- interaction with spell amplification;
- continuous / quick casting;
- NPC usage.

Не считать Conjuration complete.
