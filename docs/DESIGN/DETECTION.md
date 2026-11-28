# Mysticism detection expansion — 2026-09-28

## Selected Detect Enchantment ring — 2026-10-25

DECIDED / IMPLEMENTED; native gameplay UNTESTED. The final-six ring approval
adds detect_enchantment_ring to the existing selected-item route. Hold ordinary
Use after preparation: the same Detect Enchantment provider/HUD reveals items
and carriers at the current150ft range. Native item charge250,4/s in0.5s/2-charge
packets replaces Magicka; no learned spell/XP/Quick/empowerment. Extend the
legacy provider's authenticated item gate and nil-safe channel metadata checks,
not the detection scanner/renderer. Existing categories/read-only inventories,
ordinary spell/scroll/staff behavior and passive sources remain. The shared
selected owner stops/cleans up release/source invalidation/menu/load and handles
pending refunds versus spent transferred time. [Item contract](ITEMS.md#final-six-utility-rings--2026-10-25).

## Eleven held detection scrolls — 2026-10-10

DECIDED / IMPLEMENTED / 11 changed Lua syntax checks and 16 focused models TESTED with mocked engine APIs / native gameplay UNTESTED. New scrolls cover all eleven detectors: Key, Enchantment, Container, Ingredients, Ore, Objects; Life, Undead, Daedra, Constructs, Presence. IDs are `requiem_scroll_detect_key`, `_enchantment`, `_container`, `_ingredient`, `_ore`, `_objects`, `_life`, `_undead`, `_daedra`, `_construct`, `_presence`. Existing detector categories, living/undead/daedra/construct distinction, organic/container rules, passive sources, colors and HUD rendering remain authoritative. Their ordinary gameplay acceptance below does not establish these new scrolls as gameplay TESTED.

The shared held-scroll controller retains Normal/Quick permissions and existing0.35s preparation/animation. One exact copy is debited after preparation and confirmed after the provider starts. Cancel/refusal before activation returns it; an activated hold remains spent on release, interruption or current load. Authenticated last-copy deletion/native Nothing stance can continue that hold; another weapon/spell/item, death, lost animation or disabled source ends it. No Magicka/learned-spell/XP/empowerment. Current fixed150ft ranges remain fixed; shared virtual skill25 remains the rule for any school scaling.

Legacy short providers life/key/enchantment/container now receive the fourth options argument, validate the canonical provider spell identity, and stop through the same receipt owner as generic full-ID channels. Legacy animation availability/loss is enforced for a scroll while ordinary legacy animation/noise/upkeep behavior remains unchanged. Existing native dedicated detection effects are cleared on load; unrelated passive detection sources are preserved. Loading cannot resume a button hold, replay activation or refund an already activated copy.

Three read-only Morrowind.esm BOOKs (`sc_reynosbeastfinder`, `sc_mageseye`, `sc_tevralshawkshaw`) supply appearance/economics only. Their original timed native detection enchantments are not inherited, overridden or replaced. Common LOAD/IE/MWE paragraphs use compact RU/EN descriptions and central ranges. Starter grants three each once (33 new;210 total across70 types), retaining saved per-ID retries/no-refill and +50,000 carry until the user ends testing. Original Intervention/Mark/Recall and teleports are outside scope. [Decision](../DECISIONS.md), [shared scrolls](MAGIC.md), [pending checks](../KNOWN_ISSUES.md).

Status: IMPLEMENTED / TESTED in user-confirmed gameplay on 2026-09-28; current scope accepted and complete. Historical UNTESTED notes below precede that confirmation. Model audits do not establish exhaustive compatibility or performance coverage.

## Spells and economy

| Spell | Rank | Base upkeep Magicka/s |
|---|---|---:|
| Detect Ingredients / Обнаружение ингредиентов | Novice | 3 |
| Detect Ore / Обнаружение руды | Novice | 3 |
| Detect Objects / Обнаружение предметов | Adept | 8 |
| Detect Undead / Обнаружение нежити | Adept | 4 |
| Detect Daedra / Обнаружение даэдра | Adept | 4 |
| Detect Constructs / Обнаружение механизмов | Adept | 4 |
| Detect Presence / Обнаружение присутствия | Expert | 10 |

All numeric new balance is TEST / NOT FINAL in balance_config.detection:150ft,0.35s preparation, same channel input/animation controller, no empowered mode. Profiles are derived from these definitions; selectors registered by detect_life_content. Catalog grants all seven through existing cumulative bootstrap (70 unique public spells total), without NPC/item fixtures. Objects and Presence have rare metadata/design; no vendor distribution added.

New spells use existing RequiemDetectChannel generic channelInterface and magic_cost_rules.getChannelCost: baseRate × existing Intelligence × matching Mysticism mastery (0.45 when active) × applicable armor/mass/other common modifiers, using finalCostRaw without one-shot rounding/minimum; payment=rate×dt. Original four legacy detectors retain their existing flat upkeep (Key/Container3, Enchantment/Life4) per prior decision; no hidden rebalance. Universal base costs are higher than specialized counterparts; general modifiers may alter cross-rank comparisons. No upfront spell payment. Prepare→channel until release; one owner; no second native/OSSC cast; dedicated effects cleared on load, others' passive effects preserved. Spell noise once at channel start. Provider has no periodic XP awards; follows current detector policy, no new XP system.

## Canonical object classification

ingredient_database.isAlchemyIngredient uses alchemy_mvp_data.get (the same curated matrix as the alchemy UI) and rejects isNonAlchemy records. Engine INGR is not sufficient. Food, drinks, gemstones, smithing/crafting resources and unknown non-matrix ingredients are excluded. No original alchemy classification or crafting mechanics changed.

ingredient_database.resourceCategory reads resource_categories: a mining subtype independent of engine record type and existing smithingResource routing. Never classify all smithingResource as ore. Scrap Metal, hides, pelts, leather and gems remain excluded. Coal and stalhrim are included as extractable mineral resources; antimony and explicit TD ore records follow existing resource metadata. Diamond mining exists in Simply Mining but gems are intentionally outside this detector.

Exact ore/mineral record IDs:

- `ingred_adamantium_ore_01`
- `ingred_raw_ebony_01`
- `ingred_raw_glass_01`
- `ingred_dae_cursed_raw_ebony_01`
- `ingred_raw_glass_tinos`
- `ingred_raw_stalhrim_01`
- `t_ingmine_coal_01`
- `t_ingmine_antimony_01`
- `t_ingmine_orebitterstone_01`
- `t_ingmine_orebrass_01`
- `t_ingmine_orecobalt_01`
- `t_ingmine_orecopper_01`
- `t_ingmine_oregold_01`
- `t_ingmine_oregolddae_01`
- `t_ingmine_oreiron_01`
- `t_ingmine_orelead_01`
- `t_ingmine_oremercury_01`
- `t_ingmine_oreorichalcum_01`
- `t_ingmine_oreorichalcum_02`
- `t_ingmine_oreplatinum_01`
- `t_ingmine_orequicksilver_01`
- `t_ingmine_oresilver_01`
- `t_ingmine_oretin_01`
- `t_ingmine_orezinc_01`


detection_classification.item handles all five item tags. classifyHarvestable requires actual ContainerRecord.isOrganic and CURRENT inventory ingredient/ore tags, returning both ingredientSource and oreSource when mixed. Ordinary nonorganic chests/barrels remain Container regardless of contents. Organic sources are excluded from Container while they contain ingredients/ore. Latest decision 2026-09-28: ALL organic containers are excluded from the Container tag, including empty and ordinary-loot organic records. Ingredient/Ore still require source contents; Key/Enchantment signals remain independent. Every inventory scan reads current counts; depletion/refill changes on next scan, no recast.

Object union uses these exact tags, no separate category lists. Keys and enchantments in containers/NPC inventories are preserved. Multiple tags use existing marker-per-category slots, not priority loss: a mixed source can show green and copper; a chest containing key/enchantment shows three indicators. Offsets: Container0, Ingredient−.010, Ore+.010, Key−.020, Enchantment+.020 of screen width. Nearby overlapping hosts can still overlap visually.

Object colors, RGB in central theme: Container(1,.78,.18) yellow-gold; Ingredient(.30,1,.42) green; Enchantment(.72,.32,1) purple; Key(.20,.82,1) cyan; Ore(1,.48,.12) copper-orange.

## Simply Mining audit

Audited installed /Users/aleksey/Downloads/SimplyMining/scripts/SimplyMining/{database,SM_g,SM_restocking,SM_oreSpawner}.lua and SimplyMining.omwaddon plus Morrowind/Tribunal/Bloodmoon/Tamriel_Data/OAAB_Data source records.190 referenced CONT records present in this content set were checked: all organic. Example sm_coal_vein flags9, contents T_Glb_Random_Coal; vanilla rock_ebony_01 flags9, random_ebony. db_weights outputs include iron/copper/coal/silver/gold/orichalcum/diamond/adamantium/glass/ebony. All non-gem outputs covered.

SM_g removes dynamically spawned depleted nodes; for existing nodes removeNode resolves inventory then removes contents. Vanilla mining getItem rewrites inventory during mining; no prediction from record ID is needed. Resource detection follows actual contents/validity, including any later respawn/replenishment. SM_restocking is merchant inventory restocking, not a detector-owned regeneration system. No Simply Mining file or mining mechanics changed, no vein-ID adapter.

Correction 2026-09-28: detection must NEVER call inventory:resolve(). Installed Simply Mining SM_mineOre_swing.lua:729–733 requires not Container.content(hit):isResolved() for direct hits (assisted selection has the same restriction). The initial global resolve handler broke this contract and has been removed. Detection now uses the original read-only getAll approach even for unresolved inventories; it neither commits loot nor changes the resolved flag. Model regression asserts zero global mutation requests and that a vein stays eligible for mining across repeated scans. Actual unresolved leveled-list preview and mining need in-game verification. Previously committed inventory state is not reset or refilled by this fix.

## Canonical actors

2026-10-27 correction — DECIDED / IMPLEMENTED; focused tag/lifetime/consumer
models and84-descriptor comparison TESTED; native UNTESTED: exact native living
`bm_bear_spr_unique` no longer gains additive
ghost/spirit/undead tags merely from English "Spirit Bear". Detection category
was already living; that resolver and native Undead/Daedra precedence remain
unchanged. Explicit/runtime tag controls are preserved. The correction lives in
the existing additive classifier, so supernatural-weapon consumers receive the
same native living-animal facts in RU/EN without their own record exceptions.

actor_tag_rules.detectionCategory is the shared exclusive category resolver; detection_actor supplies live engine metadata. Native Creature.TYPE.Undead/Daedra take precedence; all skeletons/ghosts/bonewalkers/ancestral ghosts with native categories work across content packs. Summoning does not change TYPE, so summoned daedra remain daedra. NPCs with active Vampirism or canonical vampire abilities (vampire attributes/sun damage) or vampire class are undead; TD Orlukh has an audited explicit override. Dead actors/player are excluded from actor markers (inventory key/enchantment markers retain their old host semantics).

No native construct TYPE exists. Explicit audited record/model compatibility tables cover Spider/Sphere/Steam Centurions, SphereArcher, named/clone variants, TD armored centurions/colossus, Tribunal hulking/verminous fabricants and Imperfect. Exact audited models support generated clones; no runtime substring/name-only construct detection. Dwarven ghosts keep native Undead precedence. Unknown living NPC/creatures and ash/corprus remain living. Future mod actors with different construct models need explicit metadata extension; not claimed universal mod support. Existing additive actor tag rules are retained; the exclusive detection projection avoids broad display-name heuristics.

Presence unions living/undead/daedra/construct using the same single scan as specialized actors. Life now excludes vampires and constructs as well as undead/daedra. Actor colors: Living(.55,1,.45), Undead(.30,.55,1), Daedra(1,.22,.12), Construct(1,.68,.20).

## Rendering and performance

Existing detect_objects_player and detect_life_player HUDs generalized, no per-spell renderer. No LOS tests. Projection/camera tracking/head bounds caches/through-walls behavior preserved. Objects: one scan of nearby items/containers/actors per0.18s, classify each in-range host once, fan out tags,48markers/category cap. Actors: one scan per0.12s,32markers total, filter by category range; no four independent Presence scans. Projection updates every frame as before. Inventory traversal can still be expensive with large nearby inventories; no real-game performance measurement claimed. All theme/cadence/range/caps in developer config.

## Validation and manual checklist

- test_detection.lua PASS: curated ingredient positive; food/gem/resource/unknown negative; all canonical ore IDs; organic mixed sources; depletion/refill; ordinary chests; NPC/container keys/enchantments; read-only unresolved mining eligibility; native actor categories; vampires; summoned daedra; three Dwemer kinds/fabricants/TD; actual object and actor scan implementations (Life vs Presence), one object classification perhost; actual seven LOAD selectors.
- test_detection_channel.lua PASS: seven actual providers; modified upkeep30/60/144FPS; one start-noise; release/zero/reload removal; passive effects preserved.
- test_spell_presentation.lua PASS:70RU/EN spell tooltips,18channels; range and ranks, no native duration/upfront UI.
- test_prepared_animation.lua PASS:70 public spells,52release/18channel and nonzero preparation.
- test_levitation.lua PASS: common channel/casting routes and interrupt regressions.
- test_knock.lua PASS: cumulative70spell startup and cost/content regressions.
- Source audit190 organic Simply Mining containers; source/model inspection separate from gameplay.
- Lua syntax and whitespace checks pass. Gameplay remains UNTESTED.

Manual: cast each after preparation, release/empty Magicka/switch/load; verify colors through walls/camera movement. Place real ingredient/food/gem/hide/ore; harvest plant/mine vein while active and observe marker disappearance within cadence. Test replenishment and unresolved leveled inventories. Chest/NPC with key and enchantment retains both signals. Presence with living/vampire/undead/daedra/construct shows appropriate colors; Life excludes others. Check actual performance in dense interiors and new spell startup/MWE RU/EN. No new fixture NPCs spawned automatically.

## Files

scripts/Requiem: balance_config.lua, spell_catalog.lua, detect_life_content.lua, detect_channel_player.lua, detect_life_player.lua, detect_objects_player.lua, magic_window_extender_integration.lua, ingredient_database.lua, actor_tag_rules.lua; new resource_categories.lua, detection_classification.lua, detection_actor.lua, actor_classification_overrides.lua, actor_construct_models.lua. Requiem.omwscripts; l10n/Requiem/ru.yaml,en.yaml; tools/test_detection.lua,test_detection_channel.lua,test_spell_presentation.lua,test_prepared_animation.lua,test_levitation.lua. Documentation CURRENT_WORK,CHANGELOG_DEV,DESIGN/MYSTICISM and this design/handoff.

## Unopened organic sources — 2026-09-28 correction

The prior read-only inventory approach alone was insufficient: user reproduced empty inventories before activation. `harvestable_preview` now derives potential ingredient/ore tags from generated source CONT contents and recursively referenced LEVI entries, only while live inventory `isResolved()==false` and ContainerRecord.isOrganic. No name/model heuristics or hand-maintained vein list. Generated from active load order with last-record wins/deletions;1610 organic records,555reachable item lists. Rebuild with `python3 tools/build_detection_content_index.py` after content changes.

The exact future random drop cannot be observed without generating it. This pre-activation preview deliberately represents possible source categories (all list entries, not a level-specific roll), excluding lists with100% chance-none. It does not promise a guaranteed item. Once inventory is resolved, ONLY current items count, even when empty; record data never refills a depleted instance. When engine/mod respawns an unresolved source, preview naturally applies again. Category cache is per base record; actual contents are never cached. Unknown/dynamic organic records absent from the index remain limited to visible inventory; regenerate index for added plugins. This is a content metadata adapter, not save compatibility.

Validation: real index for rock_ebony_01, sm_coal_vein, flora_bc_shelffungus_01 with empty getAll/unresolved; excludes ordinary Container, no global mutation or resolve, resolved-empty no resource, unresolved respawn visible. Existing mixed resources/food/gems/inventory category tests pass. Generator test verifies load-order overrides/deletions, organic exclusion, list traversal/pruning and chance-none.354Lua syntax PASS. Live-game confirmation pending.

Files: tools/build_detection_content_index.py, tools/test_detection_content_index.py, scripts/Requiem/detection_content_index.lua, harvestable_preview.lua, detection_classification.lua, tools/test_detection.lua, documentation/handoff. No balance, spell, mining, alchemy, or save-state changes.

## 2026-09-28 — Organic никогда не является обычным Container

DECIDED / IMPLEMENTED / gameplay UNTESTED: по новому указанию пользователя любой ContainerRecord.isOrganic исключён из категории container независимо от содержимого и состояния resolve. Применяется к Detect Container и общей категории Detect Objects. После сбора растение/жила не получает золотой маркер. Ingredient/Ore и вторичные Key/Enchantment tags сохраняют прежние правила; неорганические сундуки/бочки остаются Container даже пустыми. Обновлены существующие регрессии на пустые/обычный loot organic и реальный scan после depletion. Без изменения добычи, resolve, баланса или сохранений.

## 2026-09-28 — Обнаружение завершено и принято

IMPLEMENTED / TESTED (пользовательское игровое подтверждение): «отлично думаю обнаружение мы сделали все работает». Текущий объём обеих веток обнаружения и последних исправлений принят; задача закрыта. Это подтверждение работы в проверенном пользователем сценарии, не сертификация всех комбинаций модов/сохранений или замер производительности. Предыдущие UNTESTED записи отражают состояние на момент реализации. Тестовые значения баланса остаются TEST / NOT FINAL. Код не менялся. См. CHAT_HANDOFF_DETECTION_COMPLETE.md.
