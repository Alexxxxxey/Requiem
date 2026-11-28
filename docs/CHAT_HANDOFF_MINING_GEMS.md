# CHAT HANDOFF — Mining gemstones — 2026-10-12

- Commit: no commit created; existing HEAD3c597cd, dirty shared checkout.
- Goal: enable rare ordinary gemstone finds while mining supported ore.
- Design decisions: fourteen non-pearl grinding inputs from Morrowind/OAAB;
  explicit material pools, one stone per successful payout roll, six independent
  opportunities per permanently exhausted vein. No bonus cap/new saved field.
  Diamond deposits pay their normal primary diamonds only. No TD gems/cursed
  variants or pearls. Gold payout is supported but gold veins have not yet been
  authored; its smelting exists and equipment recipes do not consume its ingots.
- Implementation: enable central mining.bonuses, resolve IDs from the existing
  gem_powder_catalog, reuse mining_rules.bonus and mining_global transaction.
  Check selected Ingredient.records before creation; missing optional input
  skips only its bonus, no probability redistribution/reroll or blocked raw ore.
  Gem uses the same ownership/native activation as ore. Duplicate, exhausted
  and save/load reconciliation paths never award another bonus. Creation or
  teleport failure rolls back staged raw+gem and leaves progress unchanged.
- Important files: scripts/Requiem/balance_config.lua, mining_global.lua;
  tools/test_mining.lua, test_mining_gems.lua;
  docs/DESIGN/MINING.md, CRAFTING.md, DECISIONS.md, KNOWN_ISSUES.md,
  CHANGELOG_DEV.md; ORE_PLACEMENT_TEST_RU.txt.
- Balance/config: bonuses.enabled=true; per payout iron1%, coal1%, silver2%,
  gold3%, orich3%, glass4%, ebony5%, adam5%. Weighted pools in MINING.md,
  count1/find. Whole-vein any-find chance5.9–26.5% over six payouts. Expected
 21.84 finds over the new197 veins, not guaranteed. Existing2/1/12 ore payout,
  reach, exhaustion, recipes, prices, powder potency and fixtures unchanged.
- Saves: no schema change/migration, refill or retroactive reward. Only future
  accepted payouts roll; currently exhausted veins remain exhausted. Native
  save/load confirmation and explicit synthetic-handler scope are documented
  in the final native report; real physical swing remains distinct.
- Test status: four Lua syntax targets and seven focused deterministic models
  PASS (weighted/chance edges; real GLOBAL ownership, rollback, missing optional
  gem, pickup rejection, duplicate/load/depletion; player/Impact/Detection and
  powder content/forge consumers). Native probe results appended below.
- Known issues: initial rarity/economy and real physical mining/pickup feel need
  user gameplay confirmation. No gem on one complete vein is normal. Earlier
  unrelated LuaPhysics onInit error remains documented; external code untouched.
- Open questions: later economy tuning and gold placement. Existing diamonds
  remain base-game deposits, adamantium Tribunal, stalhrim native Solstheim
  outside this pickaxe catalog; Dwemer comes from scrap, steel from iron+coal,
  copper has no current consuming recipes. This task changes none of those.
- Recommended next step: fully restart, mine fresh supported veins, inspect
  stone + matching raw counts, grind a found stone at a forge, save/load and
  confirm no duplicate award/permanent depletion. Do not expect a gem every vein.

Native integration TESTED in a private full configured profile: all14 gemstone
IDs are real ingredients and grinding inputs; missing Ingredient.records ID
returns nil without throwing. A guaranteed chance and the existing garnet were
set only in the private copied config. Two synthetic real-authority events with
a real equipped pick/weapon stance and native raycast contact gave iron0→1 and
garnet10→11. Private save/load kept those counts and the same native vein ID,
without replay. Two further events resumed progress2→4 and gave the next
raw+gem. This proves native reward/persistence, not actual animation-key input.
Production chances remain1–5%; no forced/test-only drop is installed. Only the
previously baseline-proven unrelated LuaPhysics initialization error appeared.
All user settings/saves and external mods remain untouched.
