# Combat

Combat design должен работать совместно с:

- attributes;
- weapon skills;
- Armor Penetration;
- stamina;
- armor weight;
- perks;
- inventory/UI display.

## Melee attribute scaling — FINAL

Strength влияет на melee weapon damage,
кроме Short Blade.

Short Blade использует Agility.

Requiem scaling заменяет vanilla Strength damage scaling
для применимых melee weapons.

## Ranged attribute scaling — FINAL

Ranged weapon damage зависит от Agility.

Ammo damage является отдельной частью урона
и при подробном отображении в UI должно показываться отдельно.

## Armor Penetration — FINAL

Attributes НЕ увеличивают Armor Penetration.

Ни Strength, ни Agility, ни другие attributes
не должны напрямую давать AP.

Armor Penetration относится к weapon skill /
weapon systems / perks,
в зависимости от конкретного типа оружия.

## Hand-to-Hand — FINAL direction

Strength даёт flat bonus к Hand-to-Hand damage.

Не возвращать vanilla STR scaling,
если Requiem system уже заменяет его.

## Melee perk structure — CURRENT DECISION

One-handed и Two-handed perk progression
должны быть раздельными ветками.

Ранее идея объединения рассматривалась,
но была отвергнута.

Не объединять их обратно без отдельного решения.

## Ranged perk philosophy — CURRENT DECISION

Damage bonuses от ranged perks
предпочтительно давать фиксированными ступенями.

Первый основной ranged perk также должен
уменьшать stamina cost в зависимости от weapon skill.

Точные коэффициенты должны быть вынесены в balance config.

## Bow / crossbow categories — CURRENT ITEM DECISIONS

Следующие решения по классификации уже принимались:

- Orcish Short Bow → Heavy;
- Bone Bow → Light;
- Bow of Shadows → Light.

Не менять эти категории без отдельного решения.

## Heavy / Light ranged weapons

Light и Heavy bows/crossbows должны иметь
ощутимо разные gameplay profiles.

При balance pass необходимо сравнивать:

- damage;
- stamina cost;
- speed / handling;
- perk interactions;

а также соотношение ranged damage и melee damage.

Skyrim Requiem используется как balance reference,
но не как обязательная точная таблица.
