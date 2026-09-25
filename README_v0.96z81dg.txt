Morrowind Requiem v0.96z81dg

Developer Inventory Extender smithing-policy tooltip.

For every weapon/armor tooltip while developerEquipmentTooltip.enabled=true:
- Craftable: Yes/No
- Crafting perk: localized smithing perk name + internal perk id
- Upgradeable: Yes/No
- Upgrade perk: all required smithing perks (material branch + Legendary Smith when applicable)

Craftability/perk comes from the filtered authoritative crafting_recipe_data catalogue.
Upgradeability/perks come from smithing_upgrade_rules.resolve(), the same resolver used by tempering gameplay.
Recipe-book knowledge is intentionally not shown as a perk.
