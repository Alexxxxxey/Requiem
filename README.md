# Morrowind Requiem

A gameplay overhaul for Morrowind on OpenMW 0.51. Requiem reworks character progression, combat, magic and crafting. It supports Russian and English.

## Installation

1. Enable Morrowind, Tribunal and Bloodmoon. Install and enable Tamriel Data (`Tamriel_Data.esm`), OAAB Data (`OAAB_Data.esm`) and Spell Framework Plus.
2. In the OpenMW launcher, add the Requiem folder to **Data Directories**.
3. In **Content Files**, load the following entries after the dependencies, in the order shown. Use exactly one language addon. The example uses Russian. For English, replace the last line with `content=Requiem_EN.omwaddon`.

```ini
content=Requiem.omwaddon
content=Requiem.omwscripts
content=Requiem_RU.omwaddon
```

Restart OpenMW after changing data directories or content files.

Requiem animates the player eating, drinking potions and beverages, and applying Telvanni Bug Musk. To use them in a profile with Consuming Animated, disable `Consuming Animated.omwscripts` in **Content Files** and restart OpenMW.

## Optional components

- **Requiem HUD** shows health, magicka, fatigue, a compass and timed effects. [HUD setup](optional/requiem_hud/README.md)
- **Requiem UI** adds Favorites, a window picker, configurable menu shortcuts and a window theme. The main mod provides the inventory, magic and perk windows. [UI setup and compatibility](optional/requiem_ui/README.md)
- **Requiem Visuals** provides a Robert-based female body replacer for the eight non-beast races. [Visuals setup](optional/requiem_visuals/README.md)
- **Requiem Cities Lite** adds the north Balmora guar yard, its keeper Velas Oran, his purchasable pack guar and personal enchanting tables at all 15 paid enchanters. Add `optional/requiem_cities_lite` as a data directory. Enable `Requiem_Cities_Lite.omwaddon`, then `Requiem_Cities_Lite_RU.omwaddon` for Russian, and `Requiem_Cities_Lite.omwscripts` for either language. When switching editions, disable the old Cities data directory and all its content entries. [Location and controls](docs/DESIGN/REQUIEM_CITIES.md#requiem-cities-lite)
- **Sun's Dusk compatibility patch** connects Requiem food and cooking to Sun's Dusk. [Patch setup](optional/requiem_suns_dusk/README.md)

## Compatibility

- **Reqtificator** generates a compatibility patch for equipment, potions and scrolls from the active mod list. Add the generated data directory and load `Requiem_Reqtificator.omwaddon` last. Regenerate the patch after changing the load order or updating Requiem. [Reqtificator instructions (RU/EN)](tools/reqtificator/README.md)
- **Interface Reimagined 0.6.7** has an optional dialogue layout that keeps its appearance and hides the native disposition bar and Persuasion row. Place the compatibility directory after both mods in the OpenMW data directory list.

  ```ini
  data="/path/to/Requiem"
  data="/path/to/Interface Reimagined"
  data="/path/to/Requiem/compat/interface_reimagined_0_6_7"
  ```

- **SimplyMining** conflicts with Requiem mining. Leave both `SimplyMining.omwaddon` and `SimplyMining.omwscripts` disabled to use Requiem mining. [Mining details](docs/DESIGN/MINING.md)

## Development

After character creation, enter `lua requiemtest` (alias `lua rqtest`) in the console for the test kit, or `lua rqclothes` for clothing fittings.

To build a test archive in `dist/`, run `python3 tools/package_test.py --name Requiem_TEST.zip` from the repository root. [Package manifest](tools/package_manifest.json)

- [Documentation and system designs](docs/README.md)
- [Project rules](AGENTS.md)
- [Development commands](docs/DEVELOPMENT.md)
- [Known issues and pending checks](docs/KNOWN_ISSUES.md)
- [Recent changes](docs/CHANGELOG_DEV.md)

## Credits

Ashlander clothing uses patterns by NioLiv, converted by Moranar for Robert’s Bodies. Gemstone powder models use Tamriel Data and Project Tamriel’s flour model. [Clothing credits](THIRD_PARTY_LICENSES/AshlanderClothing.txt) · [Body model credits](THIRD_PARTY_LICENSES/RobertBodyDerived.txt) · [Gemstone powder credits and usage notice](THIRD_PARTY_LICENSES/GemPowderVisuals.txt)
