# Morrowind Requiem

OpenMW mod development repository. Current code and documentation in this checkout are the source of truth.

- [Documentation and system designs](docs/README.md)
- [Project rules](AGENTS.md)
- [Development commands](docs/DEVELOPMENT.md)
- [Known issues and pending checks](docs/KNOWN_ISSUES.md)
- [Recent changes](docs/CHANGELOG_DEV.md)

**OAAB Data (`OAAB_Data.esm`) and Tamriel Data (`Tamriel_Data.esm`) are required
dependencies of Requiem.** Install and load both before Requiem; they supply
equipment, crafting materials and other resources used by the mod.

Spellcasting uses Requiem's own animation set. OSSC is no longer required:
disable `Oblivion Style Spell Casting OSSC.omwscripts` and remove its data root,
then fully restart OpenMW. Spell Framework Plus remains required.
[Animation rules and validation](docs/DESIGN/CASTING_ANIMATIONS.md).

Blocking also uses Requiem's own animations and shipped CC0 sounds. N'Garde is
no longer required: disable its content entries, remove its data root and fully
restart OpenMW. Hold shield Guard, then press Attack for the new forward shield
bash; it is currently an animation preview, with combat effects deferred.
[Guard design, captures and validation](docs/DESIGN/COMBAT.md#own-guard-resources-and-shield-bash--2026-11-05).

Perks use Requiem's own registry, saved ownership and constellation window.
Perk Framework is no longer required; disable
`OverhaulErnPerkFramework.omwscripts` in the active OpenMW profile and fully
restart the game. [Perk system and validation status](docs/DESIGN/PERKS.md).

Test items, spells and boosted skills are issued only by an explicit console
command after character creation: `lua requiemtest` (alias `lua rqtest`). Normal
new games retain ordinary class/race stats and five starting perk points.
[Developer test command and validation](docs/DEVELOPMENT.md#console-only-test-kit--2026-10-30).

For the current clothing fitting, enter `lua rqclothes` after character creation.
It adds the wrapped and plain Ahemmusa dresses. Both appear as Dress / Платье,
replace shirt, pants and skirt, and have zero enchantment capacity. The fitting
uses original Robert’s Bodies 0.3 with the optional Requiem body replacer
disabled. [OpenMW fitting on a female Dunmer](docs/assets/character_visuals/ahemmusa_moranar_robert/openmw_clothing_kit.jpg).
The dress pattern is by NioLiv, converted for Robert by Moranar and tailored
for Requiem. [Clothing credits](THIRD_PARTY_LICENSES/AshlanderClothing.txt).

[Requiem HUD](optional/requiem_hud/README.md) is a separate opt-in companion
for stock OpenMW. It adds three resource bars, a compass and timed effect
icons, independently of the window theme or experimental engine build.

[Requiem UI](optional/requiem_ui/README.md) is an optional companion for Favorites,
a window picker, configurable tabToClose-style menu dismissal and our
flat native window theme. The theme covers Interface Reimagined's 12 direct
windows without requiring IR; native rendering remains UNTESTED. Add its
directory as a separate data root and enable
`RequiemUI.omwscripts` only when desired. Use one navigation owner: disable the
old UiModes content entries for the new picker and tabToClose.omwscripts for own
menu dismissal. Required gameplay windows and
the real-time menu policy remain in the main Requiem mod.
Removing only the script entry leaves the visual theme active; remove the
companion data root and restart to disable its textures/layouts as well.

Inventory and Magic use Requiem's own matching screens. In the Requiem UI picker
choose Right for Inventory or Left for Magic. Remove
`InventoryExtender.omwscripts`, `MagicWindowExtender.omwscripts` and both mods'
data roots from the OpenMW profile, then fully restart the game. Ordinary
container and companion transactions still use the game windows. Stats Window
Extender is not required: Perks → F / Character → Statistics shows Requiem’s
resource/current-bonus summary directly. [Window setup](optional/requiem_ui/README.md).

[Requiem Visuals](optional/requiem_visuals/README.md) is a separate optional
character-replacer component in development. Enable `RequiemVisuals.omwaddon`
to replace ordinary female bodies of eight non-beast base races with the small
Robert shoulder/pelvis-width correction. The V18 linen wrap has a smooth front overlap, gathers into a small
knot at the left hip and follows the curve of the seat. Its underlying panels use fitted weights from Morrowind’s Common Skirt.
The body retains the Robert skin UVs, weights and skeleton, with
[full Robert/Moranar credits](THIRD_PARTY_LICENSES/RobertBodyDerived.txt).
Male/beast bodies, heads/hair and existing equipment meshes are unchanged.
The failed experimental body and test race have been removed. Core/UI/Cities
do not require it. / Отдельный опциональный мод заменяет обычные женские тела
восьми человекообразных рас на слегка расширенный Robert. Поверх белья V9
надета короткая льняная юбка V18 с гладким запахом спереди, узлом на левом бедре и плавным задним контуром,
а нижние полотнища используют веса оригинальной «Простой юбки».

The coloured gemstone powders use models derived from Tamriel Data's flour
resource. Retain the included
[resource credits and usage notice](THIRD_PARTY_LICENSES/GemPowderVisuals.txt).
Thank you to the Tamriel Data and Project Tamriel resource contributors. Original
third-party masters and resource files are not modified.

Harvesting, including OAAB black pearls, is included in the main addon and both
language variants. Enable these files after the existing Morrowind/TD/OAAB entries:

```ini
content=Requiem.omwaddon
content=Requiem.omwscripts
content=Requiem_RU.omwaddon
```

Use `Requiem_EN.omwaddon` instead for English. Remove the retired
`content=Requiem_Harvest_OAAB.omwaddon` entry from an existing load order;
the separate file is no longer supplied. Plant harvesting permits at most one
ingredient; pearl-bearing shells give 65% empty, 30% ordinary pearl and 5% black
pearl. Existing resolved container contents remain until normal respawn. Fully
restart OpenMW after installing or changing content entries.

For equipment record replacers, run the standalone Reqtificator for your OS/CPU
and add its generated data directory plus last-loaded
`Requiem_Reqtificator.omwaddon`. Re-run after mod-list/order or Requiem policy
changes. It preserves winning appearance/scripts, reads installed Lua balance
and writes material/enchantment review reports without changing source mods.
Ready executables include Lua; players need no Python/Go/.NET installation.
[RU/EN instructions](tools/reqtificator/README.md) and
[design, scope and test status](docs/DESIGN/REQTIFICATOR.md).

With **Interface Reimagined 0.6.7**, add the optional Requiem dialogue data
folder after both mods in `openmw.cfg`:

```ini
data="/path/to/Requiem"
data="/path/to/Interface Reimagined"
data="/path/to/Requiem/compat/interface_reimagined_0_6_7"
```

This keeps Interface Reimagined's dialogue appearance while hiding the native
disposition bar and Persuasion row. The optional folder contains only the
dialogue layout; no extra plugin is needed. Enable it only with Interface
Reimagined 0.6.7 installed, and fully restart OpenMW after changing the data
list. Without that mod, use Requiem's ordinary data folder alone.

Build a flat-root test package from this checkout:

```sh
python3 tools/package_test.py --name Requiem_TEST.zip
```

The output is in `dist/`; existing archives are never overwritten. Package contents are defined in `tools/package_manifest.json`. Historical release notes are in `docs/archive/releases/`.

Pickaxe mining now replaces SimplyMining: disable both `SimplyMining.omwaddon`
and `SimplyMining.omwscripts` before testing. Requiem refuses its mining runtime
while either is enabled; it does not run SimplyMining Uninstall or change its
files/settings. Restart OpenMW with the updated Requiem addons and scripts.
The current test config creates one ebony vein nearby and grants one miner's
pick once per save; an earlier coal fixture remains untouched. Equip a
mining pickaxe and hit it: one ore per two contacts, permanent exhaustion after
twelve. `lua rqmining` requests that same single fixture if startup placement
failed; it cannot refill or replace it. Native gameplay/GH validation is pending.
See [mining design and test details](docs/DESIGN/MINING.md).

## Requiem Cities

The optional Balmora north guar yard uses OAAB Data and Tamriel Data. Add the `optional/requiem_cities` data directory and enable `Requiem_Cities.omwaddon`. For Russian, enable `Requiem_Cities_RU.omwaddon` immediately after it. Enable `Requiem_Cities.omwscripts` for the pack guar. Ask Velas Oran about the animal, activate it to manage its packs and whistle with H outdoors. Requiem supplies the keeper’s daily schedule. [Location, console command and previews](docs/DESIGN/REQUIEM_CITIES.md).
