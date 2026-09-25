Morrowind Requiem v0.96z78 — ALCHEMY MAGIC EFFECT FOUNDATION

Base: accepted v0.96z77a Pickpocket checkpoint.

This build adds stable custom MagicEffect records required by the planned Requiem Alchemy system.
It does NOT yet create potion recipes or rebalance ingredients.

New custom effect records:
- Fortify Health Regeneration
- Fortify Block
- Lockpicking Precision
- Pickpocket Expertise
- Fortify Alteration / Conjuration / Destruction / Illusion / Mysticism / Restoration
- Slow
- Damage Magicka Regeneration
- Damage Stamina Regeneration
- Fear
- Frenzy

Already-existing Requiem custom effects are reused for Fortify Health/Magicka/Stamina, Magicka/Stamina regeneration, Melee/Short Blade/Ranged damage and Carry Weight. Native OpenMW/Morrowind effects remain authoritative for Restore H/M/S, elemental/magic/poison resistances, cures, Invisibility, Water Breathing, Paralysis, Damage H/M/S and Weakness effects.

Developer test:
- dedicated alchemy_effects_test_starter_player.lua grants technical test spells for the NEW custom records.
- the spells currently validate record registration, localization and UI presentation only.
- gameplay consumers for effects such as Health Regen, Lockpicking Precision, Pickpocket Expertise, Slow, Fear/Frenzy and school fortification are intentionally wired in later focused passes.

Expected log:
[Requiem:AlchemyEffects] v0.96z78 FOUNDATION READY | custom=15 | ...
[Requiem:AlchemyEffectsTest] v0.96z78 READY | granted=15 | foundationOnly=true
