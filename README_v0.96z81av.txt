Morrowind Requiem v0.96z81av — MWE PERCENT LIST ONLY

This build rolls back the experimental percent-unit UI bridges introduced after v0.96z81an.

Kept:
- Magic Window Extender receives PERCENTAGE magnitude metadata for Requiem custom effects whose balance_config unit is percent. This is intentionally limited to MWE's own spell/effect list.

Rolled back:
- active-effect tooltip percent rewriting
- BuffTimers percent bridge
- chargen percent preview records
- Inventory Extender percent tooltip rewriting
- Alchemy/Enchanting forced percent suffixes

Gameplay values are unchanged.
