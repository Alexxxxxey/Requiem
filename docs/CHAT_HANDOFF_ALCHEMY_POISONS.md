# CHAT HANDOFF — Alchemical poison effects

- Commit: none; original three-effect pass was in a disconnected mirror. Integrated actual-checkout candidate installed; file/manifest verification passed.
- Goal: retain three agreed poison effects; redistribute removed ingredient effects; use poison resistance for Health damage and poison paralysis.
- Design decisions: Health damage, lingering Health damage, paralysis only. Both damage entries reference native Poison. Poison paralysis is active strictly below effective 50% resistance, checked continuously; magical Paralysis remains independent.
- Implementation: 58 slot replacements, retained existing effects/potency/order; four distinct slots per ingredient. Custom marker LOAD record plus PLAYER/NPC/CREATURE adapter with owned additive Paralysis correction. Distinct RU/EN damage labels.
- Important files: `scripts/Requiem/alchemy_mvp_effects.lua`, `alchemy_mvp_data.lua`, `alchemy_poison_content.lua`, `alchemy_poison_actor.lua`, `alchemy_mvp_player.lua`, `alchemy_mvp_global.lua`, `balance_config.lua`, `Requiem.omwscripts`, RU/EN YAML and Alchemy docs.
- Balance/config: `alchemyPoison.paralysisResistanceThresholdPercent=50`; no potency or tier changes. Counts: Health damage 32, lingering Health damage 32, paralysis 31. Fourth former poison slot on `poison_goop00` becomes Resist Poison.
- Migration/save compatibility: no migration. Native marker duration and damage use engine state; owned paralysis delta is saved/loaded for current version.
- Test status (original isolated pass; integrated and installed checks passed): real adapter model PASS (49.99/50/100 resistance, weakness, expiry, zero-magnitude marker duration, death, save/load, unrelated paralysis). Ingredient invariants PASS. Lua syntax, registration paths, diff whitespace and RU/EN keys checked. OpenMW gameplay UNTESTED.
- Known issues: the original pass left coating/crafting disabled; that temporary state is superseded by [weapon poisoning](CHAT_HANDOFF_WEAPON_POISON.md). Custom poison-paralysis marker is still not removed by native Cure Poison. Native game behavior remains UNTESTED.
- Open questions: none for three effect names or threshold; final poison duration/strength balance and cure integration remain open.
- Recommended next step: in-game verification of native Poison at 0/50/100% resistance and poison paralysis below/at/above 50%, with a concurrent ordinary magical Paralysis; then verify the already implemented weapon poison crafting/delivery after installation.

Engine API reference: [OpenMW ActorActiveEffects](https://openmw.readthedocs.io/en/openmw-0.51.0/reference/lua-scripting/openmw_types.html#type-actoractiveeffects).

Installation follow-up (2026-10-08): the earlier mirror was disconnected from
the game. The integrated candidate targets `/Users/aleksey/Code/Requiem/Requiem`
and preserves newer live changes. IMPLEMENTED / installed-file verification TESTED / OpenMW gameplay UNTESTED.
See [installation handoff](CHAT_HANDOFF_WEAPON_POISON_INSTALL.md). Fully quit and
restart OpenMW after verified installation and use a new current-version test
game; the test kit starts after character creation. No old-save migration.
