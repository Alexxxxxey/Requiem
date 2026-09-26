# Economy and Trading

Рабочим стабильным checkpoint экономики/торговли считается:

v0.95b

## Current pricing scope

Текущий основной pricing pass охватывает:

- weapons;
- armor;
- crafting materials.

Другие категории могут быть переработаны позже.

## Per-item prices — CURRENT PREFERENCE

Предпочтительно хранить individual item price data
в данных / item database,
а не вычислять все цены исключительно внутри Lua.

Lua может применять общие правила,
но item-specific canonical values должны быть доступны как data.

## Skill influence on trading — OPEN DESIGN

Влияние skills на buy/sell pricing требует отдельного design pass.

Не считать текущую реализацию автоматически окончательной.

## Vendor money restoration — OPEN / REVIEW

Рассматривалась идея убрать автоматическое ежедневное восстановление
денег торговцев.

Это не следует маркировать FINAL,
пока отдельное решение не будет явно подтверждено.
