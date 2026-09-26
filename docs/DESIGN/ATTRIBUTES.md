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

Intelligence влияет ТОЛЬКО на Spell Cost Reduction.

Intelligence НЕ влияет на:

- Max Magicka;
- spell magnitude;
- spell damage;
- cast chance;
- magicka regeneration;
- Magic Resistance.

Использовавшаяся Requiem-equivalence scale:

6 × INT − 80

Не расширять влияние Intelligence без отдельного дизайн-решения.

---

## Willpower — FINAL for current design

Willpower отвечает прежде всего за Magicka regeneration.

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

Out-of-combat ×2 regen НЕ используется.

Отдельный OOC detector не требуется.

NPC не обязаны иметь ту же нормализацию Willpower, что игрок:
NPC могут иметь более высокий magicka regeneration.

Future / planned:
Willpower также предполагается использовать для Magic Resistance по аналогии с идеями Skyrim Requiem.

Это ещё не следует считать реализованным, если код этого не делает.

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
