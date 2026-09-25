Morrowind Requiem v0.96z81m — ENCHANTING PERKS / SOUL GATES / MASTER DUAL EFFECT

Base: v0.96z81l.

Enchanting perk tree (Ern Perk Framework):
1) Enchanting Fundamentals — Enchant 5
   - unlocks enchanting, recharge, disenchanting;
   - new enchantments may use captured souls up to power 60;
   - unlocks Enchant-skill weapon charge efficiency, scaling linearly from 0% at Enchant 5 to 40% at Enchant 100.
2) Experienced Enchanter — Enchant 40
   - new enchantments may use souls up to 120.
3) Expert Enchanter — Enchant 70
   - new enchantments may use souls up to 180.
4) Master Enchanter — Enchant 100
   - new enchantments may use souls up to 600;
   - allows selecting a second compatible learned effect.
   - one selected effect = 100% normal strength;
   - two selected effects = each effect at 60% normal strength.

Soul-gem policy:
- enchanting checks captured soul power only; physical soul-gem type is irrelevant;
- recharge ignores the soul-power perk caps, but still requires Enchanting Fundamentals.

Test bootstrap:
- Enchant is raised to 100 without awarding character-level XP;
- at least 4 Requiem perk points are ensured;
- perks are NOT auto-purchased, so each gate can be tested in sequence;
- test inventory includes blank items, learnable enchanted items and souls for the 60/120/180/600 progression.

Important test cases:
- before Fundamentals: all three actions are blocked;
- Fundamentals: creation accepts souls <=60, recharge accepts any filled soul gem;
- Experienced / Expert / Master: creation cap becomes 120 / 180 / 600;
- without Master: selecting another effect replaces the first; only one effect can be created;
- with Master: second effect can be selected; one effect stays 100%, two effects preview/create at 60% each;
- with Fundamentals owned, using an enchanted right-hand weapon refunds part of native charge expenditure according to Enchant skill, reaching 40% at skill 100.
