Morrowind Requiem v0.96z81dj — ARMOR BALANCE TARGET PASS

Что изменено:
- Добавлен отдельный финальный слой scripts/Requiem/equipment_armor_balance.lua.
- Все числовые цели находятся только в balance_config.lua -> combat.armorRating.familyTargetsNoShield.
- Цель означает итоговый физический AR полного стандартного комплекта БЕЗ щита, без перков, tempering и других бонусов.
- Вес, стоимость, прочность и кузнечная политика этим проходом не меняются.
- Dreugh явно закреплен как Light Armor в соответствии с ранее принятым решением проекта.
- Nordic Mail = 125 AR, на уровне Dwemer.
- Debug startup: scripts/Requiem/armor_balance_test_starter_global.lua.
- Для ручной проверки используйте существующий Requiem Test Chest в Character Stuff Wonderland.

Цели:
Light: Netch/Fur 60, Chitin 70, Morag Tong 75, Wolf 80, Dark Brotherhood 85, Snow Wolf 90, Dreugh 100, Glass 110.
Medium: Bear 80, Bonemold 90, Orcish 105, Snow Bear 115, Adamantium 125, Indoril 135, Stalhrim 145, Royal Guard 160.
Heavy: Iron 100, Steel 110, Dwemer 125, Nordic Mail 125, Ebony 150, High Ordinator/Her Hand 180, Daedric 240.
