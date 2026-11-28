Morrowind Requiem v0.96z81cz — base weapon/shield smithing policy + enchanted model inheritance

Changes:
- Gondolier helm: no crafting, no tempering.
- Duplicate Tribunal addamantium_helm: Adamantium tempering, no duplicate recipe.
- dreugh_cuirass_ttrm: Dreugh tempering, no duplicate recipe.
- silver_helm_uvenim: Steel tempering only; intrinsic Silver material retained.
- Riekling shield: no crafting, no tempering.
- short bow / long bow: leather tempering with Basic Smithing; no crafting.
- wooden staff / herder_crook: no crafting, no tempering.
- Imperial broadsword / shortsword: Steel tempering only, no crafting. Imperial Netch Blade keeps Netch combat material but uses Steel as tempering material.
- chitin short bow: added to Chitin crafting + tempering.
- dreugh club / dreugh staff: added to Dreugh crafting + tempering.
- Corkbulb ammo: no crafting; ammo remains non-temperable.
- Improvised tools, Tribunal Goblin weapons/darts, Bloodmoon Huntsman/Riekling weapons, Nordic Pick: explicit no-craft/no-temper.
- Ordinary enchanted base-game weapons can now inherit tempering policy from an unenchanted canonical weapon when the exact model AND weapon type match. Scripted/quest records, explicit denies, artifacts, TD/OAAB records, and ambiguous shared-model cases do not use this fallback. This never creates crafting recipes.
- Added temperMaterial metadata so the repair/tempering resource can differ from the intrinsic combat material without changing combat balance.
