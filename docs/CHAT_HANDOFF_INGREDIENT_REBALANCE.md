# CHAT HANDOFF — Ingredient rebalance and coloured powders, 2026-10-12

Historical task snapshot. The 2026-10-14 decisions supersede its optional-OAAB
and separate-file instructions: OAAB/TD are required, and the pearl list is now
integrated into the main/RU/EN addons. Use the current [installation](../README.md)
and [Alchemy design](DESIGN/ALCHEMY.md); original results below remain historical.

- **Commit:** none; installed into `/Users/aleksey/Code/Requiem/Requiem` through
  the guarded main transaction. The existing dirty checkout, unrelated work
  and original masters/dependency files are preserved.
- **Goal:** align ingredient strengths and free harvesting with availability,
  expand ordinary Exclusive restoration options and colour all gem powders.
- **Design decisions:** fifteen logical-property slots across eleven ordinary
  ingredients; only Black Lichen 2→30, Bloat 5→60 and Scamp Skin 10→25 change
  ingredient value. Common/heart/salt prices and all potion values/profiles remain.
  Use native container inventories and dedicated harvest lists, not an activation
  reroll. Twelve plant families give zero/one item. Base shells are 70% empty /30%
  ordinary pearl; optional OAAB override is 65% empty /30% ordinary /5% black.
  Derived TD Flour models retain geometry/material and use Requiem-owned coloured
  PNGs; preserve Tamriel_Data dependency and credits/usage conditions.
- **Implementation summary:** existing ingredient LOAD authority applies only
  three value overrides and preserves native fields/marker inheritance. Actual
  brewing gives pure Exclusive Health/Magicka/Stamina native pairs 6/3/5, or
  10/7/17 with powders; shared weaker effects and skill/discovery gates remain.
  Offline generator reads central config/source order, checks forty-one source
  containers and adds forty-one CONT/thirteen dedicated LEVI records per existing
  addon. Optional OAAB addon overrides one pearl list. Original unrelated plugin
  bytes, winning source non-inventory fields and shared vanilla lists survive,
  with one locale exception: base/RU retain source FNAM; EN uses English labels
  for all forty-one container variants (Trama Shrub/Root and three Kollop sizes
  distinct). Other source fields and approved inventory remain identical.
  Seventeen NIF copies change only texture references; icon/texture variants use
  AI editing of original flour references. Installed third-party files unchanged.
- **Important files:** `scripts/Requiem/alchemy_mvp_data.lua`,
  `balance_config.lua`, `ingredient_effect_suppression.lua`,
  `gem_powder_content.lua`, `gem_powder_catalog.lua`; three existing addons and
  new `Requiem_Harvest_OAAB.omwaddon`; `tools/build_ingredient_harvest_patch.py`,
  focused tests/package manifest; Requiem powder models/icons/textures and
  `THIRD_PARTY_LICENSES/GemPowderVisuals.txt`. Exact slot table:
  [Alchemy](DESIGN/ALCHEMY.md); workflow: [Development](DEVELOPMENT.md).
- **Balance/config values:** `alchemyMvp.ingredientValueOverrides` contains only
  Black Lichen 30/Bloat 60/Scamp Skin 25. `alchemyMvp.harvesting.maxCount=1`;
  plant chances (%): Wickwheat 30, Marshmerrow 40, Kresh 25, Trama 50, Coprinus 50,
  Scathecraw 35, Russula 60, Chokeweed 50, Saltrice 50, Stoneflower 40, Heather 60,
  Roobrush 70; pearls ordinary 30/black 5. Grinding remains yield 4, weight 0.05,
  CF time 4, value=floor(current gem value/yield), no skill/perk/hammer/Smithing XP.
  Powder properties, tools/gem/powder/positive-potion starters and +50,000 carry
  remain unchanged. Native potion values and mixture pricing are unchanged.
- **Migration/save notes:** no new state/schema or old-save migration. Native
  resolved inventory, including empty results, persists on reopen/save/load.
  Already resolved old contents retain their old stock until ordinary respawn.
  Saving before first resolution may still change the engine's usual outcome.
  Current brewing/inventory save flow remains. Fully restart OpenMW to use the
  installed changes. The optional OAAB plugin is confirmed last in live config
  and requires OAAB_Data.esm. Base works without
  that optional dependency. [Installation](../README.md).
- **Test status:** seven changed Lua syntax targets and four focused models PASS
  with mocked engine APIs: `test_ingredient_rebalance`, `test_alchemy_poison`,
  `test_gem_powder_alchemy`, `test_gem_powder_content`. Eleven Python harvest fixture
  tests PASS; generated native data passes idempotence/current-source versus
  standalone-source, exact distribution, preserved record bytes/fields and master
  checks, including CP1251-source preservation in base/RU and English-only FNAM
  replacement across all forty-one EN overrides. Rebuild changes only the EN
  addon; source files and other container bytes are preserved.
  `test_gem_powder_visuals.py` passes seventeen distinct transparent 32×32
  icons, seventeen distinct opaque shaded 64×64 textures, exact NIF geometry/
  material comparison and all seventeen models through OpenMW native NIF parsing.
  Static contact-sheet review passes colour/readability at 32×32. The guarded
  main transaction verified all 76 scoped entries against reviewed hashes. Receipt and backup are under
  the task workspace `work/ingredient_rebalance/installed_sha256.json` and
  `pre_install_backup/637cfafd0e104bfeb71b109e7035ca52`; original main receipt is
  retained. Actual OpenMW
  harvesting/brewing/trade/new powder rendering remain UNTESTED. The user's prior
  acceptance of the availability UI concerns its displayed appearance only;
  complete menu transactions and crafting flow are not established by that.
- **Known issues:** native respawn/Graphical Herbalism compatibility and resolved
  save persistence need checks. Lower forage rates reduce free supply but do not
  eliminate unchanged buy-and-brew arbitrage. Real native powder colour/alpha/
  placement remains UNTESTED despite image/model/static review. Optional CF keeps its existing
  minimum level 1 adapter limitation; the primary processing UI is ungated.
- **Open questions:** no blocking balance decision remains; native observations
  may motivate later tuning. Do not broaden this pass to potion values or common
  ingredient prices without a new decision.
- **Recommended next step:** fully restart OpenMW and inspect
  ingredient/potion values, brew native and powder restoration pairs, harvest
  fresh plants/shells, reopen/save/load resolved contents and inspect every
  powder in inventory and after drop/pickup. Native tests remain required.
