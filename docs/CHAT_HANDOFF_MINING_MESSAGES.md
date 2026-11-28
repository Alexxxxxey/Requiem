# CHAT HANDOFF — Mining item messages — 2026-10-12

- Commit: none created; shared dirty checkout, unrelated changes preserved.
- Goal: replace «Добыча: x/12 попаданий» with messages when mined ore or gems
  actually enter the player's inventory.
- Design decisions: separate message per received item, native ingredient name
  and issued quantity; odd hits silent. Permanent-exhaustion notice retained.
  Ordinary pickups have no mining receipt. Preserve stacking and native theft.
- Implementation: GLOBAL keeps issued-source receipts; stateless INGREDIENT
  onInit/onLoad readiness gates native activateBy. Cache intended count before
  queued teleport because native snapshot can report0. Save request status
  before activation; local pre-pickup count and later GLOBAL source/inventory
  confirmation prevent false success. Clear receipt before queuing player UI.
  Paused readiness defers the unrequested pickup until play resumes.
- Important files: scripts/Requiem/mining_global.lua, mining_reward_item.lua;
  Requiem.omwscripts; l10n/Requiem/{ru,en}.yaml; tools/test_mining.lua,
  test_mining_gems.lua, test_mining_notices.lua; docs/DESIGN/MINING.md,
  KNOWN_ISSUES.md and CHANGELOG_DEV.md.
- Balance/config: no numeric changes. Ore2hits/1unit/12hits, gem1–5% per payout,
  ownership, placement, prices, recipes and permanent exhaustion unchanged.
- Saves: current-version pending receipts/readiness saved in rewardNotices.
  Requested/rejected pickups are never automatically replayed on load; later
  manual pickup can show one receipt. Completed receipt never repeats after
  load or drop/re-pick. No old-save migration/retroactive award or message.
- Test status: five Lua syntax targets and six focused actual-module models
  PASS, including pause-before-readiness and paused pending save/load. Native
  OpenMW0.51 final staged modules PASS in isolated full profile:
  hit1 silent; hit2 raw0→1 and garnet10→11, exact name/count1 after gain;
  save/load same native reference/counts/no replay; hits3/4 resume2→4 and
  produce the next two receipts. Native observer probe also confirms merged
  stacks, rejection and drop/re-pick. Guaranteed chance only in private copied
  config. Hits were synthetic authority events with real pick/stance/physics
  contact; actual animation and visible GUI readability remain untested.
- Known issues: earlier baseline LuaPhysics destructible onInit error persists;
  external dependency untouched. Owned-vein native crime and mining animation
  timing remain existing gameplay checks. See [known issues](KNOWN_ISSUES.md).
- Open questions: none blocking this task; mining rarity/economy tuning later.
- Recommended next step: fully restart OpenMW, mine fresh veins, check exact
  ore/gem messages, save/load, drop/re-pick and permanent depletion. See
  [Mining design](DESIGN/MINING.md#received-item-messages--2026-10-12).
