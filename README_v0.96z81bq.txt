Morrowind Requiem v0.96z81bq — Native World Effect Tooltip Authority

Changes from v0.96z81bp:
- Promotes the native world-tooltip experiment to the active Requiem tooltip authority.
- Removes the dedicated native-world-tooltip test bootstrap from Requiem.omwscripts.
- Food keeps using inert custom display MagicEffects so the standard OpenMW world tooltip shows Requiem food effects instead of question marks.
- Potions and alcohol keep their real Requiem effect lists visible through the native OpenMW tooltip.
- Requiem Alchemy ingredients remain protected by an inert managed marker.
- Because fWortChanceValue=0 is global, every effect-bearing INGR outside the canonical Requiem Food/Alchemy/resource catalogs is now neutralized to an explicit unsupported marker instead of silently exposing native effects.
- Unknown external alchemy-ingredient mods therefore require a Requiem compatibility classification to participate in Requiem Alchemy.

No second Lua tooltip is drawn; the standard OpenMW tooltip remains the only world-hover window.
