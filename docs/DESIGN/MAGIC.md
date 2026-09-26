# Magic

Morrowind Requiem существенно перерабатывает магию.

Skyrim Requiem используется как источник идей и ориентиров, но механики не обязаны быть прямыми копиями.

При разработке необходимо различать:

- spell design;
- attribute scaling;
- perks;
- MagicEffects;
- UI representation;
- NPC spell usage.

Не добавлять скрытые связи между характеристиками и магией без отдельного решения.

## Intelligence — FINAL

Intelligence влияет только на Spell Cost Reduction.

Он НЕ влияет на:

- Max Magicka;
- spell magnitude;
- spell damage;
- cast chance;
- magicka regeneration;
- Magic Resistance.

Основное описание находится в ATTRIBUTES.md.

## Willpower — current FINAL design

Основная функция Willpower — Magicka regeneration.

Основное описание и формулы находятся в ATTRIBUTES.md.

Out-of-combat ×2 regen не используется.

NPC могут иметь более высокий magicka regeneration, чем игрок.

PLANNED:
Willpower в будущем также предполагается использовать для Magic Resistance.

Не считать это реализованным автоматически.

## Mage Armor — FINAL first balance version

Mage Armor школы Alteration имеет три уровня.

Mage Armor I:
- 40 Armor Rating.

Mage Armor II:
- 80 Armor Rating.

Mage Armor III:
- 120 Armor Rating;
- дополнительный отдельный эффект:
  50% Less Physical Damage.

50% Less Physical Damage должен быть отдельным
multiplicative physical damage reduction layer поверх обычного Armor Rating.

Это ключевое качественное отличие мастерского Mage Armor III от первых двух уровней.

Перк улучшения Mage Armor должен усиливать только Armor Rating component.

Он НЕ должен усиливать отдельные 50% Less Physical Damage Mage Armor III.

Scaling perk должен быть плавным и зависеть от Alteration skill.

Не придумывать точную формулу scaling, если она не зафиксирована отдельно в коде/документации.

## Magic effect naming / semantic decisions — FINAL

Не создавать отдельный MagicEffect "Мягкая поступь".

Khajiit racial noise reduction должен использовать тот же общий эффект:

requiem_muffle
"Приглушение шагов"

Расовая часть при этом по-прежнему должна отключаться в тяжёлых сапогах.

Эффект, уменьшающий расход Fatigue на действия,
должен иметь явное название:

"Снижение расхода запаса сил на атаки и блок"

Orc racial magic defense:

Орочья кровь должна давать обычное
Magic Resistance 10%.

Не использовать для неё отдельный multiplicative layer снижения magic/elemental damage.

Breton armor casting penalty effect:

MagicEffect, ранее называвшийся "Боевая магия",
должен называться:

"Снижение штрафа брони к заклинаниям"

Название расовой особенности Breton
"Боевой маг"
можно сохранять.

Altmer weakness:

Использовать обычный vanilla эффект:

"Уязвимость к магии 15%"

Не создавать отдельный скрытый custom damage layer без необходимости.

## Spell amplification — IN DESIGN

Система усиления spell power обсуждается,
но не считать конкретную формулу окончательно утверждённой,
если она не описана в более новой документации.

При реализации будущей spell amplification обязательно проверить взаимодействие с:

- spell cost;
- perks;
- Intelligence;
- individual magic schools;
- NPC scaling;
- continuous/channelled spells.

Не вводить spell magnitude scaling от Intelligence:
это прямо запрещено текущим дизайном Intelligence.

## Continuous / maintained casting — PLANNED

Проект планирует поддержку заклинаний,
которые необходимо поддерживать во время произнесения.

Также рассматривается совместимость с
Oblivion-Style Spell Casting / Quick Cast systems.

В будущем NPC AI должен уметь корректно использовать:

- continuous spells;
- quick casting;

если соответствующие системы активны.

Это направление ещё не считать полностью завершённым.
