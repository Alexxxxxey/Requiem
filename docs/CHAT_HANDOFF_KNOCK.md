# CHAT HANDOFF — Knock I–III (2026-09-26)

- **Commit:** uncommitted working tree; base HEAD `3c597cd`. This checkout already contained unrelated edits and earlier Mage Armor/perk-line work; they were preserved. Do not treat the entire diff as this task.
- **Goal:** implement Стук I–III / Knock I–III with existing casting, empowerment, cost, Security tiers and UI.
- **Design decisions:** Knock I novice normal max Tier I, empowered II; II adept normal III, empowered IV; III master V, empowerment disabled. Reuse `requiem.alteration.empowered_casting`. Latest explicit user instruction: ONLY existing Key Only exclusions prohibit magical/ordinary picking; do not add script/quest checks or infer protection from ordinary key assignment or >100 difficulty. Future exclusions use the same existing specialLocks lists. No new perk.
- **Implementation:** `targeted-direct` extends existing player prepared-release controller. Existing transaction handles payment/reservation; actual release snapshots camera aim using async rendering ray, emits existing spell-noise pulse and sends a global event. `knock.apply` obtains state from the canonical Security resolver adapter, compares tiers and calls only `Lockable.unlock`. Result replies award standard Alteration Spellcast_Success only for OPEN, once per pending cast; TOO_STRONG/KEY_ONLY/invalid/unlocked have no XP/refund. No activation, trap inspection/disarm, Security XP/tools/minigame, ownership/crime edits or second native/OSSC cast. Three custom inert spell-effect records use Open artwork with no magnitude/duration/native Open backend. Catalog rank, existing mastery cost and MWE/RU/EN integrated.
- **Balance/config:** TEST / NOT FINAL base costs 40/120/300; prepare times 0.30/0.35/0.45 seconds; shared targeted range 1000 world units. Existing empowerment ×1.5 consolidated into one local config constant shared with Conjuration/Mage Armor, preserving their values. Matching mastery still ×0.45 through unchanged cost rules; existing Intelligence/armor/etc modifiers and rounding remain. Tier ceilings 1/3/5 and empowered 2/4/disabled are DECIDED. No separate duration scaling for Knock.
- **Migration/save compatibility:** existing IDs/schema unchanged, three new spell/effect pairs plus player/global targeted scripts in Requiem.omwscripts. No explicit save migration. Restart/reload data for LOAD records. Current Alteration test bootstrap enumerates all six spells, Alteration 100, existing +1000 maximum Magicka effect/refill, 8 perk points. Event ID retained for compatibility. Old Conjuration/Fargoth/scamp/NPC fixtures remain disabled.
- **Test status:** IMPLEMENTED; mocked LuaJIT checks passed (see below). Actual in-game feature status UNTESTED. Do not mark TESTED from these checks alone.
- **Known issues/limits:** actual OpenMW animation/aim/tooltip/ordinary picking/trap activation/crime/save behavior still needs confirmation. Prior intermittent Mage Armor particles recovery and perk graph rendering remain awaiting game confirmation, not resolved by Knock tests. Legacy numeric difficulty remains inside pre-existing Security session/transport/debug/native UI compatibility; no second tier resolver or new numeric gameplay/UI was added.
- **Open questions:** final base Magicka cost and targeted range balance; no unresolved protection-policy question.
- **Recommended next step:** reload OpenMW, verify six spells and test I normal/empowered on tiers I–III, II on I–V, III on I–V with no empowerment surcharge; test Key Only, trapped/owned locks, subsequent activation, ordinary picking, Ready/Quick, RU/EN MWE and save/load. Use master debug logging to inspect `[Requiem:Knock] CAST` entries.

## Files changed in the Knock task

New:

- `scripts/Requiem/knock.lua` — effect/tier-ceiling helper; no casting subsystem.
- `scripts/Requiem/targeted_spells_player.lua` — shared aimed release/noise/result/standard XP.
- `scripts/Requiem/targeted_spells_global.lua` — shared global effect dispatch.
- `tools/test_knock.lua` — reproducible mocked regressions.
- `docs/CHAT_HANDOFF_KNOCK.md` — this handoff.

Modified (some already contained earlier uncommitted changes):

- `Requiem.omwscripts` — register two scripts.
- `scripts/Requiem/balance_config.lua` — costs, ceilings, profiles, range, shared existing empowerment multiplier.
- `scripts/Requiem/spell_catalog.lua` — three ranked entries.
- `scripts/Requiem/content.lua` — custom LOAD spell/effect registration, preserving armor variants.
- `scripts/Requiem/security_rules.lua` — object adapter around unchanged canonical resolver and Key Only logic.
- `scripts/Requiem/casting_controller_player.lua` — generic targeted-direct executor and native-fallback exclusion.
- `scripts/Requiem/spell_noise_player.lua` — public release emission, empowered context, skip duplicate native input pulse for targeted-direct.
- `scripts/Requiem/magic_window_extender_integration.lua` — normal/empowered ceilings, description, hide native effect block.
- `scripts/Requiem/alteration_test_starter_player.lua` — document existing automatic six-spell enumeration.
- `scripts/Requiem/alteration_test_starter_global.lua` — current bootstrap labels; event/logic retained.
- `l10n/Requiem/ru.yaml`, `l10n/Requiem/en.yaml` — spells, descriptions, results, tier labels, updated existing empowerment perk description.
- `tools/test_mage_armor_duration.lua` — scope armor-specific assertions to armor-tagged catalog entries now that Alteration also contains Knock.
- `docs/CHANGELOG_DEV.md`, `docs/CURRENT_WORK.md`, `docs/DESIGN/MAGIC.md`, `docs/DESIGN/PICKPOCKET_AND_LOCKPICKING.md` — implementation/design/status and latest Key Only clarification.

## Checks run

Using LuaJIT bundled with installed OpenMW, from repository root:

- `tools/test_knock.lua`: full five-tier matrix, both modes, Door/Container; explicit key and record exclusions; scripted ordinary targets allowed; >100 maps to Master; traps/ownership/faction/stolen/crime unchanged; invalid/unlocked; actual LOAD registration, controller payment branch and Ready perk gate; actual cost rules/API/transactions, mastery ×0.45 and empowerment ×1.5; async player/global/result, success-only Alteration XP and duplicate reply/load safety; actual noise pulse/input deduplication; six-spell bootstrap, skill and Magicka refill.
- `tools/test_mage_armor_duration.lua`: armor durations/records, matching rank/perk gates, normal/empowered release and payment, AR/DR lifetime regressions.
- `tools/test_mage_armor_vfx.lua`: existing mocked lifecycle regression suite.
- All 290 project/test Lua files parsed; localization top-level keys unique; `git diff --check` passed.

No in-game test was performed during this task. UI, animation and engine persistence claims remain UNTESTED.

## CHAT HANDOFF — presentation follow-up (2026-09-26)

- Commit: uncommitted; prior changes preserved.
- Goal: visible Knock magic and trial of existing bound-weapon cast animation.
- Design: all ranks select boundWeapon/eqcastr; explicit Open presentation; one-shot world impact even on failed lock opening.
- Implementation/files: `balance_config.lua` profile animation/vfxEffectId; `casting_vfx.lua` presentation source override; `targeted_spells_player.lua` sends hit position; `targeted_spells_global.lua` spawns non-looping hit VFX without native magic; `tools/test_knock.lua` extends mocks; CURRENT_WORK/CHANGELOG_DEV/DESIGN/MAGIC and this handoff updated.
- Balance/config: animationProfile default → boundWeapon, vfxEffectId open. No numerical balance changes.
- Migration: none; existing records/save schema unchanged.
- Tests: mocked Knock and armor duration/VFX suites passed; game presentation UNTESTED.
- Known issues: user-reported missing magic had no direct hit VFX path; now implemented, actual visibility still needs confirmation. Native template-derived hand visual appearance was not confirmed; explicit source removes dependency on custom-record inheritance.
- Open questions: whether the user prefers eqcastr after seeing it.
- Next step: reload scripts/game and test all three spells, Quick/Ready, first/third person, successful/too-strong/Key Only impacts.
