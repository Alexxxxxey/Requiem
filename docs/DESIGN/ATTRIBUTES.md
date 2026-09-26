# Attributes

## General rule

Характеристики должны давать выраженную специализацию, но не должны автоматически влиять на всё подряд.

Не добавлять новые эффекты характеристикам без отдельного дизайн-решения.

---

## Strength — FINAL

Strength влияет на melee damage для всего оружия ближнего боя, кроме Short Blade.

Short Blade относится к Agility.

Strength заменяет vanilla STR damage scaling для применимого melee weapon damage.

Дополнительные функции Strength:

- Carry Weight;
- flat bonus к Hand-to-Hand damage.

Ориентир carry bonus:
примерно +60 carry при высокой Strength, по духу Skyrim Requiem.

Armor Penetration от Strength не увеличивается.

---

## Endurance — FINAL

Endurance влияет на:

- сопротивление Common Disease;
- сопротивление Blight Disease;
- сопротивление Poison;
- естественное восстановление Fatigue/Stamina;
- скорость восстановления Stamina.

Vanilla END-компонент natural Fatigue regeneration заменяется системой Requiem.

Ориентиры, использовавшиеся при балансировке:

около 400 HP:
- ~43% disease resist
- ~47% poison resist

около 300 HP:
- ~35% / ~35%

около 250 HP:
- ~30% disease
- ~28% poison

Это ориентиры баланса, а не обязательная жёсткая таблица, если текущая реализация использует непрерывную формулу.

---

## Agility — FINAL

Agility влияет на:

- ranged weapon damage;
- Short Blade damage.

Short Blade специально исключён из Strength scaling.

Ammo damage должен отображаться отдельно от weapon damage там, где UI показывает подробные характеристики оружия.

---

## Speed — FINAL

Speed влияет на movement speed.

Sprint:
- активируется отдельной клавишей;
- увеличивает скорость движения;
- увеличивает Fatigue drain.

Sprint сам по себе не должен вводить отдельную RUN animation requirement.

Inventory weight не участвует в movement penalty.

Штраф надетой брони описан отдельно в MOVEMENT.md.

---

## Intelligence — FINAL

В обычном gameplay scaling Intelligence влияет ТОЛЬКО на Spell Cost Reduction.

При создании персонажа Intelligence может участвовать в расчёте стартовой Max Magicka.
После создания персонажа Intelligence не увеличивает Max Magicka.

Intelligence НЕ влияет на:

- Max Magicka после создания персонажа;
- spell magnitude;
- spell damage;
- cast chance;
- magicka regeneration;
- Magic Resistance.

Использовавшаяся Requiem-equivalence scale:

6 × INT − 80

Не расширять влияние Intelligence без отдельного дизайн-решения.

---

## Willpower — FINAL

Willpower отвечает за Magicka regeneration и увеличивает Magic Resistance.

Planning equivalence:

Magicka-equivalent = 6 × Willpower − 80

Базовый ориентир:
около 0.3% magicka regeneration в бою без бонусов.

Первый заметный bonus threshold соответствует примерно Magicka 105.

До ~100 Magicka-equivalent используется baseline progression.

Предметный bonus "magicka regen %" должен умножать только базовый regen component,
а не attribute-driven component.

Целевой endgame combat regen:
примерно 4–5% с топовым снаряжением.

Вне боя Magicka и Stamina восстанавливаются в 2 раза быстрее.
Текущий `outOfCombatMultiplier = 2.0` является намеренным поведением (`FINAL`).

NPC не обязаны иметь ту же нормализацию Willpower, что игрок:
NPC могут иметь более высокий magicka regeneration.

Magic Resistance рассчитывается Requiem derived attribute system
и применяется как обычный Resist Magicka.

Design decision: `FINAL`. Implementation status: `IMPLEMENTED`.
Не считать эту реализацию `TESTED` без отдельного подтверждения теста.

---

## Personality — DEFERRED

Полная переработка ещё не завершена.

План:
Personality должна участвовать в trade / speechcraft systems.

Не реализовывать дополнительные функции без отдельного решения.

---

## Luck — DEFERRED

План:
Luck должна влиять на thieving-related skills/systems.

Не добавлять новые функции без отдельного решения.
