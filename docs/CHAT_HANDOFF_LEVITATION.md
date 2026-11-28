# CHAT HANDOFF — Levitation (2026-09-27)

- **Commit:** no new commit. Base HEAD `3c597cd`; preserve the pre-existing dirty worktree (Mage Armor, Knock, perk/UI and documentation work).
- **Goal:** one Alteration Adept concentration Levitation spell. Potions, ingredients and all scroll changes excluded.
- **Design decisions:** hold-to-maintain, no empowerment, no upfront cost or duration, native Levitate; only this spell explicitly scales speed with base Alteration. Ordinary land run is the comparison baseline, never Sprint/Dodge. Start already in combat = immediate combat upkeep, no recast grace exploitation. No new perk or hard acquisition gate beyond existing rank/mastery architecture.
- **Implementation:** catalog profile `type='channel'`, `channelInterface='RequiemDetectChannel'` extends the existing maintained Detect effect provider. The casting controller routes the profile for Quick and Ready Use, intercepts native Use, rejects overlapping owners, and resets channel state when the provider stops. Existing channel animation/VFX are reused. Native effect contribution is added/removed directly, never a timed buff. There is no second native/OSSC cast and no custom flight physics/input scheme.
- **Important files:** enumerated below.
- **Balance/config:** TEST / NOT FINAL 2 OOC / 10 combat Magicka per second, grace 3 s; 60% at base Alteration 25 to 100% at 100, clamped and linear. One native Levitate magnitude point is the activation carrier; movement speed is calibrated by the existing movement adapter. New visible spell has zero upfront cost.
- **Migration/save compatibility:** existing IDs and potion/scroll records unchanged. Provider saves its own native contribution and removes that saved amount on load, never resuming concentration automatically; other Levitate sources remain. No manual migration. Reload data for the new LOAD record. Existing Alteration bootstrap grants seven catalog spells, skill 100, +1000 maximum Magicka/refill, 8 perk points; no old Conjuration/Fargoth/scamp/NPC fixture re-enabled.
- **Test status:** IMPLEMENTED. Mocked LuaJIT tests passed; actual gameplay UNTESTED. No runtime guarantee claimed from mocked assertions alone.
- **Known issues/limitations:** native flight/landing, control binding, rendered tooltip and real save/load require game confirmation. Native Speed floor can limit exact ratios with unusual external Levitate magnitude or altered fly-speed GMSTs. Gross upkeep is separate from existing regeneration, so the visible resource bar may decline more slowly or rise in the large test Magicka pool. Earlier Mage Armor intermittent VFX/perk graph tasks still await their own game confirmations.
- **Open questions:** final upkeep/speed/grace balance after playtesting; whether alchemical Levitation should exist; future system-wide scroll pass. Maintained spell XP remains as currently implemented (none); do not invent a new XP policy in this task.
- **Recommended next step:** run the manual matrix below in OpenMW, then refine test balance only from user feedback.

## Exact formulas and ownership

`speedRatio = 0.60 + 0.40 * clamp((baseAlteration - 25) / 75, 0, 1)`

| Base Alteration | Flight / normal land run |
|---|---|
| 25 or less | 60% |
| 50 | 73.33% |
| 75 | 86.67% |
| 100 or more | 100% |

Land run comes from existing Requiem movement target and `playerRunSpeedMultiplier`, without Sprint/Dodge. The movement module retains ownership of its Speed adapter. It inverts OpenMW's native `fMinFlySpeed + (Speed + LevitateMagnitude)/100 * (fMaxFlySpeed-fMinFlySpeed)` and the existing encumbrance factor. Original source: [OpenMW NPC getMaxSpeed](https://github.com/OpenMW/openmw/blob/master/apps/openmw/mwclass/npc.cpp). Native camera direction, collision and flight mechanics remain untouched.

`drain = (oocSeconds * 2 + combatSeconds * 10) * costMultiplier`

`costMultiplier = mastery * Intelligence * armor * BattleMage * otherExplicitModifiers`

This is existing `magic_cost_rules` raw final cost for unit base rate, with no one-shot minimum or rounding. Adept mastery ×0.45 gives 0.9/4.5 per second before the other modifiers. Resource regeneration remains independent. Ordinary unprofiled Detect/Reflect rates were not rebalanced.

Combat uses existing `RequiemThreat.isInCombat() or isEngineCombat()`. The former includes SEARCHING/COMBAT semantics; WARNING alone is not combat. Only OOC→combat during concentration sets the three-second grace. A frame crossing the boundary is split into cheap/expensive portions. Exiting combat resets grace immediately. Starting in combat uses expensive upkeep immediately.

Release, empty Magicka, changed selection, inability to move (including death/paralysis/knockdown), channel animation interruption, disabled casting, inactive/reset/load stop the effect. Only owned native magnitude is removed, not other spell/potion/scroll Levitate sources. A provider callback resets the controller immediately; no automatic restart while the same key remains held.

Noise uses one existing spell-noise pulse at start. Detect/Reflect/Telekinesis had no channel XP calls; this behavior is preserved without a new XP resolver or frame-based rewards.

## Files changed in this task

New:

- `scripts/Requiem/channel_rules.lua` — pure concentration grace, explicit skill interpolation and native flight inverse math; no input/physics owner.
- `tools/test_levitation.lua` — mocked integration/regression harness.
- `docs/CHAT_HANDOFF_LEVITATION.md` — this handoff.

Modified (some already dirty before this task):

- `scripts/Requiem/balance_config.lua` — zero upfront cost and declarative concentration profile/test values.
- `scripts/Requiem/spell_catalog.lua` — one Adept Alteration spell.
- `scripts/Requiem/content.lua` — inert selector record, no finite duration/native cast.
- `scripts/Requiem/detect_channel_player.lua` — extend existing provider with native owned contribution, save cleanup, combat upkeep and preview.
- `scripts/Requiem/casting_controller_player.lua` — generic channel routing, Ready Use support, ownership/interruption, native suppression.
- `scripts/Requiem/movement.lua` — reuse owned Speed adapter for flight target; exclude Sprint/Dodge while this movement mode is active; immediate refresh on lifecycle transitions.
- `scripts/Requiem/magic_cost_rules.lua`, `scripts/Requiem/magic_cost_api.lua` — expose continuous raw rate with all existing modifiers.
- `scripts/Requiem/magic_cost.lua` — skip native upfront adjustment for profile-owned concentration.
- `scripts/Requiem/spell_noise_player.lua` — skip duplicate native input pulse for concentration profiles.
- `scripts/Requiem/magic_window_extender_integration.lua` — concentration/upkeep/speed presentation, suppress native duration and zero one-shot price.
- `scripts/Requiem/alteration_test_starter_player.lua`, `scripts/Requiem/alteration_test_starter_global.lua` — current bootstrap labels; existing catalog enumeration automatically grants the seventh spell.
- `l10n/Requiem/ru.yaml`, `l10n/Requiem/en.yaml` — name, description, concentration/upkeep/mechanics text.
- `tools/test_knock.lua` — seven-spell bootstrap expectation, shared real cost API coverage.
- `docs/CURRENT_WORK.md`, `docs/CHANGELOG_DEV.md`, `docs/DESIGN/MAGIC.md` — state, design, formulas and status.

No new `.omwscripts` registration needed: maintained provider already registered. No potion/ingredient/scroll, native Levitate record, global GMST or perk changes made in this task. Pre-existing unrelated dirty files are not part of this change.

## Checks performed

- `tools/test_levitation.lua`: fractional skill/clamps, multiple timestep sizes and exact grace boundary integration; actual provider start/stop/depletion/selection/death/animation/inactive/load/other-source preservation; noise once and provider replacement; actual controller Quick/Ready routing and Use interception, controller clearing on empty Magicka; actual movement adapter inverse verifies 60–100% ordinary run even with Sprint/Dodge flags; LOAD selector and MWE modifier hide false duration/upfront cost.
- `tools/test_knock.lua`: existing Knock regressions, actual cost rules/API with Adept multiplier and no rate rounding/minimum, seven-spell bootstrap.
- `tools/test_mage_armor_duration.lua`, `tools/test_mage_armor_vfx.lua`: existing regression suites passed.
- 292 project/test Lua files parsed in bundled OpenMW LuaJIT; localization key uniqueness and `git diff --check` passed.
- No in-game test was performed.

## Manual test matrix — UNTESTED

1. Reload OpenMW/data; verify seven Alteration spells, skill 100 and existing test resources/perk points. No Conjuration/NPC fixture.
2. Hold/release/recast through both Quick and Ready Use. Native flight starts, direction/camera work, release ends flight without a timed tail. Check first/third-person animation and VFX, no parallel OSSC animation.
3. Compare gross OOC/combat upkeep accounting for mastery, Intelligence, armor and independent regeneration. Use smaller Magicka pool for depletion, verify zero clamp and immediate controller/effect stop.
4. Start OOC, enter combat: 3 s cheap, then expensive. Exit: cheap immediately. Start/recast while already in combat: expensive immediately. Check SEARCHING and engine combat.
5. Base skill 25/50/75/100 and fractional values: flight ~60/73.33/86.67/100% ordinary land run. Sprint/Dodge cannot accelerate it. Check armor changes and landing.
6. Change selected spell, attempt Reflect/Ward/Detect/another cast, release/restart, die/paralyze/knockdown or interrupt channel animation: only one owner and no residual owned Levitate.
7. Save while flying, reload: concentration is off and owned contribution removed. Verify another legitimate native Levitate source is not erased. Cell transition/inactive cleanup.
8. RU/EN MWE: Alteration Adept, concentration/hold, empowerment unavailable, upkeep/speed/grace, no fixed duration.
9. Regression: Detect family, Reflect/Ward, Knock, Mage Armor, ordinary land walk/run/Sprint/Dodge remain functional outside the concentration flight mode.

## CHAT HANDOFF — Flight Animated compatibility (2026-09-27)

- Commit: no new commit; base `3c597cd`; preserve earlier dirty worktree.
- Goal: compatible Levitation presentation with supplied Flight Animated 0.71.
- Design decisions: Flight owns third-person flight pose only when its script is attached, animations enabled, non-beast race and idleflight available. Requiem retains logical concentration and first-person/fallback pose. No native magnitude inflation to select a different Flight variant.
- Implementation: generic per-animation-profile `flightAnimatedCompatibility` flag, global attached-script probe (hasScript is global-only), `external-flight` phase in existing animation controller, camera/settings fallback and no conflicting release overlay; idempotent own hand VFX recovery after Flight removeAllVfx.
- Important files: NEW `scripts/Requiem/flight_animated_compat_global.lua`, `tools/test_flight_animated_compat.lua`; MODIFIED `Requiem.omwscripts`, `balance_config.lua`, `channel_animation_player.lua`, `casting_vfx.lua`, `detect_channel_player.lua`, `tools/test_levitation.lua` (mock interface), CURRENT_WORK/CHANGELOG_DEV/DESIGN/MAGIC/this handoff. All Lua filenames except tools are under `scripts/Requiem/`.
- Balance/config: Levitation animationProfile default → levitation; new profile reuses quickbuff and opts into optional Flight compatibility. No numerical balance changes.
- Migration/save: no migration/schema change. Reprobe on init/load; keep Flight installed externally and restart OpenMW for new global script registration. Original bundle and user settings unmodified; Flight already enabled locally.
- Tests: compatibility harness + Levitation/Knock/Mage Armor duration/VFX mocked suites passed; actual game rendering UNTESTED.
- Known issues/limits: Flight's optional LuaHelper vertical Jump/Sneak controls remain its own movement override; this patch does not redesign/retune that optional feature. Flight chooses animation variants from its original logic, while Requiem's carrier magnitude remains 1. Native stop and resource ownership remain unchanged. First/third-person transitions and mod ring restoration still require real game confirmation.
- Open questions: user's assessment of resulting animation/particle appearance; no new balance decision.
- Recommended next step: with Flight enabled, hold Levitation in third person, move/idle/turn, wait for its delayed rings, switch first↔third person, release and deplete Magicka. Test Flight animations/rings toggles and supported beast fallback; check Mage Armor particles while both effects are active. Confirm no persistent flight and no competing held-cast pose.

Source inspected: external Flight 0.71 `scripts/Flight/player.lua`, SHA256 `04ea1b78291fa6cd5a30fd83b7409141b003a1ebb691464ae58d2bccfb5957e5`. Author taitechnic; [mod page](https://www.nexusmods.com/morrowind/mods/54500). No files from that bundle were copied into Requiem.

## CHAT HANDOFF — Sound / intermittent Flight follow-up (2026-09-27)

- Commit: no commit; base `3c597cd`, pre-existing dirty work preserved.
- Goal: diagnose intermittent Levitation/Flight presentation from logs and restore casting audio.
- Decisions: concentration owns optional profile audio for its entire lifetime, independent of animation text keys/Flight delegation. Refresh Flight presence per cast; no new flight/animation subsystem.
- Implementation: optional `channel.audio` starts one looping school cast sound; provider stop always stops owned sound. Audio failure cannot abort gameplay cleanup. Repeat global Flight probe without discarding cached positive result; init/load reset it. Existing debug output records presence/audio outcomes.
- Files: `scripts/Requiem/{balance_config,detect_channel_player,channel_animation_player}.lua`; `tools/test_{levitation,flight_animated_compat}.lua`; `docs/{CURRENT_WORK,CHANGELOG_DEV,DESIGN/MAGIC,CHAT_HANDOFF_LEVITATION}.md`.
- Config: Levitation channel.audio = soundId 'alteration cast', volume 0.55, pitch 1.0; sound loops for concentration. Drain/grace/speed unchanged.
- Saves: no schema/migration changes; restart OpenMW to load updated Lua. No third-party mod or OpenMW settings edited.
- Test status: automated mocked Levitation/Flight suites passed including audio exit/failure cases. Actual sound quality/rendering remain UNTESTED, not TESTED.
- Known issue: reported intermittency is not diagnosed conclusively. Latest log contains startup/quit and warnings, but no cast traces or Lua exceptions. Per-cast probe hardening addresses a possible early attachment miss, not a proven cause.
- Open question: whether 'works intermittently' means flight physics, animation, or particles; clarification requested.
- Next step: enable Requiem debug logs in game settings, repeat Quick/Ready casts and idle/move/camera transitions; verify audible sustain and silence immediately after release/zero Magicka; inspect START/STOP, FLIGHT PRESENCE and POSE DELEGATED/RESUMED traces for the failing attempt.

## CHAT HANDOFF — Preparation / silent sustain / moving casts (2026-09-27)

- Commit: no new commit; base `3c597cd`; preserve existing unrelated changes.
- Goal: preparation-only audio, configurable delay before flight, and Flight animation when casting while already moving.
- Design: latest user request supersedes sustained loop. Profiled channels share timed preparation and preparedWindupAudio, then automatically activate while held. Empowerment remains disabled. Flight retains animation selection.
- Implementation: controller pending channel preparation shared by Quick/Ready; no effect/upkeep before completion; all cancellation paths remove presentation. Provider sustain audio removed. One-shot current ground locomotion re-dispatch after Flight's effect poll avoids waiting for stop/start movement to produce a new animation event.
- Important files: `scripts/Requiem/{casting_controller_player,detect_channel_player,channel_animation_player,balance_config}.lua`; `tools/test_{levitation,flight_animated_compat}.lua`; CURRENT_WORK, CHANGELOG_DEV, DESIGN/MAGIC and this handoff.
- Config: Levitation prepareTime=0.5 (TEST / NOT FINAL), preparationAnimationProfile='default'; channel.audio removed; channelAnimation.flightAnimatedRefreshSeconds=0.15 (compatibility delay after Flight's 0.1s poll). Existing audio settings reused; upkeep/speed/grace unchanged.
- Migration/save compatibility: no save schema/record changes or manual migration; restart OpenMW. No third-party edits, potions/scrolls changes, new localization strings or native casts.
- Tests: mocked Levitation and Flight preparation/moving-transition suites passed. Real gameplay/rendering/audio remains UNTESTED. Other regression results recorded in current task response.
- Known issues: visual transition fix is inferred from source and modeled in tests, not confirmed in game. Flight owns optional vertical controls. Existing source-specific flight speed limitations remain unchanged.
- Open questions: user preference for 0.5 s preparation; actual moving-cast appearance after restart.
- Recommended next step: compare Quick/Ready while standing/walking/running/strafing, both cameras; verify early release does not lift, preparation sound stops at activation, sustain is silent, release/depletion lands immediately. Enable Requiem debug logging for remaining failures.

- Follow-up verification: prepared channel passes its completed-preparation state to the existing animation controller; first-person/mod fallback enters hold directly, including camera transitions, without a second windup. Levitation/Flight, Knock and Mage Armor mocked regressions passed; all 294 Lua files parse and `git diff --check` passes. Runtime remains UNTESTED.

## CHAT HANDOFF — Combat log review / LowerBody / tooltip (2026-09-27)

- Commit: no new commit; base 3c597cd; existing dirty work preserved.
- Goal: check combat expense from logs, fix post-run leg animation and oversized spell description.
- Decisions: no balance change without evidence. Use documented named bone enum. Keep tooltip compact via RU/EN line breaks.
- Implementation: our Flight locomotion refresh queries animation.BONE_GROUP.LowerBody instead of invalid zero; skipped queries debug logged. Mock now rejects wrong enum. Levitation description/mechanics each three short lines.
- Important files: scripts/Requiem/channel_animation_player.lua; tools/test_flight_animated_compat.lua; l10n/Requiem/{ru,en}.yaml; CURRENT_WORK, CHANGELOG_DEV, DESIGN/{MAGIC,UI}, this handoff.
- Config/balance: unchanged (2/10 per second before modifiers; 3s grace; 0.5s preparation).
- Migration/save: none; restart OpenMW. Third-party mod and potions/scrolls untouched.
- Test status: Levitation/Flight mocked tests passed, RU/EN unique keys and <=65-character lines passed. Actual animation/tooltip runtime UNTESTED.
- Known issues: user's moving-cast failure not yet confirmed resolved. External Flight 0.71 also uses zero bone queries; our fix does not patch the external mod. Latest log session 14:18:02–14:18:30 has no Levitation casts, so prior combat drain cannot be verified; code tests do verify the fivefold base increase after grace.
- Open questions: does corrected lower-body lookup resolve actual leg animation; does tooltip fit with user's scale?
- Next step: test both in game and hold flight through OOC→combat >3s; retain/read openmw.log before another launch overwrites it. Look for START, COMBAT_ENTER, COMBAT_DRAIN and FLIGHT LOCOMOTION REFRESH/SKIP.

## CHAT HANDOFF — Runtime combat proof / priority fix (2026-09-27)

- Commit: no new commit; base 3c597cd, existing dirty work retained.
- Goal: verify combat drain from new logs and fix still-missing moving flight animation.
- Decisions: retain combat/balance; distinguish requested rate from actual gross spent. Movement replay must preserve movement priority/loop lifetime, not just call success.
- Implementation: STOP reports accumulated actual upkeep deductions. Flight replay uses PRIORITY.Movement, source loop count, cancels old ground group only after handler skip confirms interception; diagnostic reports active lower-body group.
- Files: scripts/Requiem/{detect_channel_player,channel_animation_player}.lua; tools/test_{levitation,flight_animated_compat}.lua; CURRENT_WORK/CHANGELOG_DEV/DESIGN/MAGIC/this handoff.
- Config/balance: unchanged. No migration/save changes; restart OpenMW. Third-party mod/potions/scrolls untouched.
- Test status: actual log verifies COMBAT_ENTER 14:28:03.410 → 10/s 14:28:06.406 → OOC 2/s 14:28:06.709, subsequent casts start at 10/s. Gross accumulated charge logging added now, not present in that recording. Mocked accounting/depletion tests and actual external Flight handler under mocked animation arbitration pass; syntax/diff pass. Actual animation fix UNTESTED.
- Known issues: source threat briefly oscillates around first contact, resetting existing grace; no speculative redesign. Actual mod/engine presentation may still differ from mocks.
- Open questions: whether current priority correction resolves visible walking legs; next log now reveals interception and actual active group.
- Next: moving cast after restart, then hold in stable combat and inspect REFRESH source/intercepted/active plus STOP spent. Keep log before a later launch replaces it.

Runtime evidence retained:
```text
[14:28:03.410 I] L@0x1[scripts/requiem/detect_channel_player.lua]:	[Requiem:Levitation] COMBAT_ENTER | grace=3.00s
[14:28:06.406 I] L@0x1[scripts/requiem/detect_channel_player.lua]:	[Requiem:Levitation] COMBAT_DRAIN | drain=10.000/s
[14:28:06.709 I] L@0x1[scripts/requiem/detect_channel_player.lua]:	[Requiem:Levitation] COMBAT_EXIT | drain=2.000/s
[14:28:09.930 I] L@0x1[scripts/requiem/detect_channel_player.lua]:	[Requiem:Levitation] START | skill=100.00 | speed=1.000 | combat=true | drain=10.000/s
```

## CHAT HANDOFF — User acceptance (2026-09-27)

- Commit: no new commit; implementation base 3c597cd; existing work retained.
- Goal: record user's “все ок” confirmation of the latest Levitation fixes.
- Design decisions: unchanged.
- Implementation summary: documentation-only acceptance; latest flight-animation correction is TESTED / user-confirmed. Combat rate transitions already verified from runtime logs.
- Important files: CURRENT_WORK, CHANGELOG_DEV, DESIGN/MAGIC, CHAT_HANDOFF_LEVITATION.
- Balance/config values: unchanged.
- Migration/save compatibility: no changes.
- Test status: user confirmed current result; no assertion that all original manual matrix cases were tested.
- Known issues: reported moving-flight animation blocker resolved by user confirmation; untested edge cases retain earlier status.
- Open questions: none for this accepted follow-up; broader test balance remains provisional.
- Recommended next step: continue with the user's next requested feature; retain the manual matrix for later full regression testing.
