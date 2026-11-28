# CHAT HANDOFF — Weapon poisoning

- Commit: none; original coating pass was in a disconnected mirror. Integrated actual-checkout candidate installed; file/manifest verification passed.
- Goal: consume a poison bottle to coat the held weapon; show effects/charges; use charges and apply poison on melee/projectile contacts; allow pre-coated NPC weapons.
- Design decisions: equipped CarriedRight weapon required; existing coating blocks replacement; one initial frozen charge; ordinary successful melee contact spends one; native launcher release spends a charge even on miss; exact ammo record snapshots prevent poison leaking to a later shot. No NPC auto-coating AI. Explicit potion/poison laboratory modes prevent mixed beneficial/harmful results.
- Implementation: 15 inert selector bottles; ItemUsage interception plus safe player onConsume fallback/refund; save-owned instance/token ledger; marker item registration; actor-local physical hit/release observation; exact single-arrow/bolt reservation/equip acknowledgment and saved launched payload; native Poison resistance once, separate poison paralysis marker/50% resolver; existing IE tooltip modifier adds effects/charges. Authored global NPC preparation hook takes a singleton weapon and an existing poison record ID.
- Important files: `scripts/Requiem/weapon_poison_global.lua`, `weapon_poison_actor.lua`, `weapon_poison_item.lua`, `weapon_poison_rules.lua`, `weapon_poison_cache.lua`; existing alchemy/catalog/content, Inventory Extender and potion-priority integration; script manifest, balance config, RU/EN localization; `tools/test_weapon_poison.lua`.
- Balance/config: `chargesPerApplication=1`; projectile lease 120s; release confirmation 1s. TEST Health damage tiers 5/10/15/20/30 DPS for 1s; lingering 1/2/3/4/6 DPS for 5s; paralysis 1/2/3/4/5s. Poison-paralysis resistance threshold remains 50%. Existing ingredient potencies and ordinary potion numbers unchanged.
- Migration/save compatibility: current global coating/ammo/proc/flight snapshots and item token saved/loaded; no old-save migration. Empty coatings are removed. Cache rebuilt on new game/load. Inert quick-key bottle selectors do not harm the user.
- Test status (original isolated pass; integrated and installed checks passed): six actual LuaJIT focused/regression model scripts PASS (weapon poison, poison effects, creature resistance cap, Restoration Poison Protection, projectile delivery, Bound Weapon equip). Actual poison adapters and IE row patch tested with mocks; server mode filtering checked. Changed Lua syntax, RU/EN YAML, registrations, links and diff checked. All real OpenMW gameplay remains UNTESTED.
- Known issues: native inventory auto-merging of identical unheld weapons may discard coated object identity; transfer/drop/trade/stack workflows need live audit before support is claimed. Short Health damage uses one-second native Poison, not an instantaneous custom subtraction. Native Cure Poison does not remove the poison-paralysis marker. Generated per-shot ammo records remain in the native save database. No NPC self-coating logic.
- Open questions: final strength/duration balance, future extra-charge perk and NPC decision-making are deferred; transfer/stack identity needs a dedicated compatible solution if native merging is observed.
- Recommended next step: use the laboratory's Poisons mode to brew a bottle, then verify sword/bow/crossbow application, invalid-use refunds, poison immunity/50% paralysis, misses, delayed hits after recoating, quick slots, NPC-equipped poisoned weapon, save during flight and IE tooltip. Audit identical-weapon transfer/stack cases.

Suggested ordinary ingredient pairs with slot-one effects: Health damage — Spore Pod + Gold Kanet; lingering damage — Ash Salts + Ampoule Pod; paralysis — Bungler's Bane + Coda Flower. Existing knowledge/fundamentals/apparatus requirements still apply.

API evidence: [ItemUsage quick-key limitations](https://openmw.readthedocs.io/en/openmw-0.51.0/reference/lua-scripting/interface_item_usage.html), [onConsume after consumption](https://openmw.readthedocs.io/en/openmw-0.51.0/reference/lua-scripting/engine_handlers.html), [native shoot release](https://gitlab.com/OpenMW/openmw/-/blob/master/apps/openmw/mwmechanics/character.cpp), [native item stacking](https://gitlab.com/OpenMW/openmw/-/blob/master/apps/openmw/mwworld/containerstore.cpp).


2026-10-08 follow-up: the canonical startup now provisions a complete weapon
poison kit and five named test actors. Use the [automatic test guide](WEAPON_POISON_STARTER_TEST_RU.md)
and [starter handoff](CHAT_HANDOFF_WEAPON_POISON_STARTER.md) for the current setup.

Installation follow-up (2026-10-08): the earlier mirror was disconnected from
the game. The integrated candidate targets `/Users/aleksey/Code/Requiem/Requiem`
and preserves newer live changes. IMPLEMENTED / installed-file verification TESTED / OpenMW gameplay UNTESTED.
See [installation handoff](CHAT_HANDOFF_WEAPON_POISON_INSTALL.md). Fully quit and
restart OpenMW after verified installation and use a new current-version test
game; the test kit starts after character creation. No old-save migration.
