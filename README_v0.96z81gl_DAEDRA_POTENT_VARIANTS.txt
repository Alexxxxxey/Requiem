Morrowind Requiem v0.96z81gl — Daedra Potent Variants

Base: v0.96z81gk SUMMON STATUS RECONCILIATION

Perk behavior:
- Elemental Binding (Conjuration 50): Flame/Frost/Storm Atronachs become POTENT variants.
- Knowledge of Oblivion (75): all Daedric summons become POTENT variants. Ogrim prefers Ogrim Titan; Dremora prefers a higher-rank installed generic Dremora when available.
- Dominion over Oblivion (100): all Daedric summons become SUPERIOR variants, including Golden Saint and Dark Seducer.

Technical:
- Variant summons use separate creature records rather than applying Elemental Binding directly to an ordinary summon.
- If an appropriate stronger installed Ogrim/Dremora record exists, it is used as the variant template; otherwise Requiem generates a variant record from the normal creature.
- Variant combat/health/magicka/fatigue tuning lives in balance_config.lua.
- Legacy z81gg elemental marker support remains only for creatures already present in old debug saves.
- Necromancy branch is not converted in this build.

Expected debug:
SUMMON CAST ... variant=potent|superior
VARIANT RECORD ... sourceKind=installed-strong|ordinary
SUMMON VARIANT ... tier=potent|superior
SPAWN ... ordinary=<id> variant=potent|superior variantSource=<kind>
