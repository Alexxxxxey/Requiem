# CHAT HANDOFF — automatic Icewind defense test

## 2026-10-03 — Icewind stream stagger suppression

- **Commit:** no new commit; base HEAD `3c597cd`, existing dirty tree preserved.
- **Goal:** prevent each Icewind stream segment from repeatedly staggering its target, matching the control behavior seen with Lightning Sparks.
- **Design decisions:** retain the tagged `Combat.onHit` path for damage/hostility/kill attribution; use the existing Requiem Impact/AnimationController hook to skip only owned elemental `hit*`/`swimhit*` recoil. Do not change physical Impact or other magic hits.
- **Implementation summary:** `prepareImpactResponse` queues `STREAM_NO_STAGGER` for `requiemResolvedElemental` Magic; `modifyImpactAnimation` sets `options.skip=true` for the matching recovery animation. A focused callback model covers tagged, untagged, swimming, physical NONE and physical STAGGER cases.
- **Important files changed:** `scripts/Requiem/combat.lua`, `tools/test_elemental_stagger.lua`, current work, changelog, Destruction/Combat design, known issues and this handoff.
- **Balance/config values changed:** none.
- **Migration/save compatibility notes:** none; transient pending animation state already resets on load.
- **Test status:** focused LuaJIT callback, elemental delivery and Icewind transport models PASS; gameplay UNTESTED.
- **Known issues:** OpenMW may retain its internal HitRecovery state until the next update despite skipping the animation. Absorb80 fixture and other Icewind prototype gaps remain unchanged.
- **Open questions:** whether a target can continue movement/attacks without a perceptible interruption during a sustained Icewind channel.
- **Recommended next step:** in a new OpenMW run, channel Icewind on a hostile moving/attacking actor and compare control response with Lightning Sparks; inspect log if recoil persists.

## 2026-10-03 — Missing red numbers and persistent hit sound follow-up

- **Commit:** no new commit; base HEAD `3c597cd`, existing dirty tree preserved.
- **Goal:** make the temporary floating damage readout visible and quiet repeated Icewind impact sounds.
- **Design decisions:** keep the attributed `Combat.onHit` damage path and Frost impact VFX; stop only OpenMW's automatically played `Health Damage` on a tagged elemental-hit victim via its public sound API. Let the HUD layer own visibility rather than trusting UI mode/visibility under overhauls.
- **Implementation summary:** `damage_numbers_player.lua` calibrates `worldToViewportVector` against the camera-centre ray, matching the existing Detect HUD's handling of backing-pixel coordinates. The actor sampler, global relay and player HUD emit a bounded number of diagnostic lines. `elemental_hit_delivery.lua` stops the victim's `Health Damage` after the native handler and logs two before/after playback samples, without changing damage, hostility or kill logic.
- **Important files changed:** `scripts/Requiem/{damage_numbers_actor,damage_numbers_global,damage_numbers_player,elemental_hit_delivery,icewind_prototype_actor,balance_config}.lua`; `tools/{test_damage_numbers,test_elemental_hit_delivery,test_icewind_prototype}.lua`; current work, changelog, UI/Destruction design, known issues and this handoff.
- **Balance/config values changed:** no damage/cost/timing values; `damageNumbers.debugLogging=true` for the next focused test.
- **Migration/save compatibility notes:** none; transient UI clears on load, no old-save migration.
- **Test status:** the 20:31–20:32 pre-fix game log confirmed all scripts loaded and actual Health deltas of 2/1/3 on normal/Resist50/Weak50 targets. Focused LuaJIT tests pass via the installed OpenMW LuaJIT dylib. Corrected HUD and sound behavior are gameplay UNTESTED.
- **Known issues:** engine grunts/pain may still sound after suppressing `Health Damage`; `absorb80` fixture still does not acquire its requested effective effect. The current HUD can show other nearby Health losses too, since it measures stats rather than player attribution.
- **Open questions:** whether the HUD is visible in both camera modes and whether the remaining audible hit sound was solely `Health Damage`.
- **Recommended next step:** restart the normal debug game, damage a Dremora with Icewind, inspect the red number/audio, exit and inspect `ACTOR_SEND → RELAY → HUD_RECEIVED → HUD_FRAME` in `openmw.log` if any stage is still missing.

## 2026-10-03 — Latest log, quiet impacts, floating damage numbers

- **Commit:** no new commit; base HEAD `3c597cd`, existing dirty tree preserved.
- **Goal:** inspect the new game log, remove Icewind's extra hit sound to match Lightning Sparks, and show red damage values over targets for testing.
- **Design decisions:** display actual nearby NPC/CREATURE Health loss, independent of projectile delivery or attacker; group 0.18s of loss per target. This is a temporary diagnostic HUD, not a replacement enemy Health bar or damage authority. Keep the Frost impact visual but do not play Requiem's `frost hit` sound.
- **Implementation summary:** `icewind_prototype_actor.lua` no longer calls `core.sound.playSound3d`; its visual uses `impactVfxInterval`. New victim-local sampler → global relay → player HUD displays rising red numbers over actor head, with distance/max-visible limits, menu/HUD gating and transient cleanup.
- **Important files changed:** `Requiem.omwscripts`; `scripts/Requiem/{balance_config,icewind_prototype_actor,damage_numbers_actor,damage_numbers_global,damage_numbers_player}.lua`; `tools/{test_icewind_prototype,test_damage_numbers}.lua`; current work, changelog, Destruction/UI design, known issues and this handoff.
- **Balance/config values changed:** no damage/cost values. Replaced `impactSoundInterval=.35`/`impactSoundVolume=.25` with `impactVfxInterval=.35`; TEST damage-number settings include aggregate `.18s`, range `2500`, at most `12` visible, lifetime `.90s`, red text size `22`.
- **Migration/save compatibility notes:** no old-save migration. The new HUD and sampler reset on load; no persistent damage-number state.
- **Test status:** 20:16–20:17 *pre-change* game log confirmed six targets, normal/Resist90/Weak50 Health losses 2.00/0.20/3.00, and fragile death after four hits. LuaJIT model suites pass for silent Icewind impacts and the sampler/relay/HUD. New sound/UI behavior is gameplay UNTESTED.
- **Known issues:** `absorb80` still had effective Spell Absorption 0, so its test is invalid; later Fatigue diagnostics are confounded by regeneration/depletion. Native `Combat.onHit` victim sounds may remain. The 90% source fixture does not test a 100% source against the CREATURE cap.
- **Open questions:** whether the red numbers sit correctly above actors in OpenMW first/third person, and why native Spell Absorption on the test Dremora is ineffective.
- **Recommended next step:** start a fresh debug game, cast Icewind and Lightning Sparks at separate Dremora, check red actual-Health numbers and absence of Requiem's repeated `frost hit` sound, then inspect `openmw.log` for new script errors. Keep the absorption scenario out of balance conclusions until `READY | absorb=80`.

## 2026-10-03 — Requiem-only reflection and creature resistance cap

- **Commit:** no new commit; base HEAD `3c597cd`, long-lived dirty tree preserved.
- **Goal:** stop using native Morrowind Reflect even in tests and explain/fix the 100%-resistant Dremora.
- **Design decisions:** native Reflect is forbidden for Requiem player/NPC reflection and fixtures. Only the existing Requiem Mirror/Ward owner may reflect supported hits. Ordinary 90% Magic/elemental resistance caps apply to creatures as well as player/NPC.
- **Implementation summary:** removed Mirror's native guard record/creation, native global probe/hook, the Icewind victim's native Reflect chance and the `reflect100` Dremora. Existing channel cleanup still removes the former guard ID if present. Registered `attribute_effects.lua` for CREATURE with a cap-only branch, and neutralized native Reflect sources on PLAYER/NPC/CREATURE at the next 0.1s update. Automatic fixture is now six Dremora: normal, resist50, resist90, weak50, absorb80, fragile.
- **Important files changed:** `AGENTS.md`, `Requiem.omwscripts`, `scripts/Requiem/{attribute_effects,balance_config,reflect_channel_content,reflect_channel_player,reflect_channel_global,icewind_prototype_actor,icewind_test_actor,icewind_test_content}.lua`, RU/EN localization, focused Lua tests and project docs.
- **Balance/config values changed:** no canonical balance values changed; 90% ordinary elemental cap retained. Removed temporary native Reflect test scenario and unused guard duration.
- **Migration/save compatibility notes:** no old-save migration. Current player channel cleanup removes the previous guard ID on init/load/start/stop; current fixture save/load remains. Start a fresh debug game for the six-target lineup.
- **Test status:** LuaJIT focused cap/content, Icewind starter/prototype, Ward and Mysticism source regressions pass. No OpenMW gameplay test of the new code yet.
- **Known issues:** ordinary engine/vanilla magic projectiles lack Requiem Mirror reflection without the forbidden native fallback; NPC-owned Mirror provider is pending. Existing vanilla/third-party Reflect records are not converted, and a short post-application interval before native-effect neutralization requires live verification. Absorb80 fixture readiness and owned Icewind multi-hit parity remain unverified.
- **Open questions:** whether the CREATURE cap applies before actual OpenMW hit resolution in a fresh run; how to intercept engine projectiles through a Requiem-owned transport without changing external mods.
- **Recommended next step:** fresh debug start, inspect six `READY` targets and Frost damage on `resist90`; separately test SFP Mirror and determine a Requiem-side engine-projectile strategy. Do not restore native Reflect.

## 2026-10-03 follow-up: no-damage Dremora / Frost cap

- **Commit:** no new commit; base HEAD `3c597cd`, long-lived dirty tree.
- **Goal:** explain why a Dremora was not losing Health and align the Frost-resistance test with Requiem's cap.
- **Design decisions:** the ordinary elemental cap is 90% for PLAYER/NPC; the Dremora CREATURE fixture is a direct native Ability, so it must request no more than 90% when used as a cap-aligned test. Keep the separate Reflect 100 target.
- **Implementation summary:** slot 3 changed from `resist100` to `resist90`, with a 90% Frost Resist ability and RU/EN label. The resolver model now expects 0.2 Health/Fatigue from a normal 2-damage segment. No production damage formula or UI changed.
- **Important files changed:** `scripts/Requiem/balance_config.lua`, `icewind_test_actor.lua`, `icewind_test_content.lua`, `tools/test_icewind_starter.lua`, `test_icewind_prototype.lua`, RU/EN localization, current work, changelog, Destruction design, known issues and this handoff.
- **Balance/config values changed:** temporary slot-3 Frost Resist 100% → 90%; canonical 90% cap unchanged.
- **Migration/save compatibility notes:** no old-save migration; start a new debug test for fresh fixture actors. Existing saved test creatures may retain old direct abilities.
- **Test status:** 16:33–16:34 live log confirms old slot-3 100% resistance caused 0 damage and slot-6 Reflect emitted return events. LuaJIT fixture/resolver tests pass; corrected 90% fixture gameplay UNTESTED.
- **Known issues:** slot 5 `absorb80` still had effective absorption 0 and took normal damage; reflected hit sampled 0 player Health lost against 2 requested. Native target Health bar remains intentionally absent for the owned Icewind route.
- **Open questions:** whether OpenMW applies/samples 0.2 Health per segment on the corrected 90% Dremora; why the absorption ability and reflected player damage fail live validation.
- **Recommended next step:** run a fresh debug game and inspect `READY | scenario=resist90 | resist=90` and `APPLIED | health=0.20/...` on the third target, then separately investigate absorption and reflected-player damage.

## 2026-10-03 follow-up: Spell Absorption cap correction

- **Commit:** no new commit; base HEAD `3c597cd`, long-lived dirty tree.
- **Goal:** align the temporary Icewind absorption target with Requiem's 80% Spell Absorption cap after the user caught the invalid 100% fixture.
- **Design decisions:** canonical pooled sources cap at 80% for PLAYER/NPC; the Dremora CREATURE fixture is a direct native 80% effect and does not test pooling. Keep the test maximum at 80%, with no new interception or third-party edits.
- **Implementation summary:** renamed `absorb100` to `absorb80` in fixture configuration, ability creation, local readiness checks and model tests; changed requested magnitude and RU/EN label to 80. Other six targets, damage and UI remain unchanged.
- **Important files changed:** `scripts/Requiem/balance_config.lua`, `icewind_test_actor.lua`, `icewind_test_content.lua`, `tools/test_icewind_starter.lua`, `test_icewind_prototype.lua`, RU/EN localization, current work, changelog, Destruction design, known issues and this handoff.
- **Balance/config values changed:** temporary fixture absorption request 100% → 80%; canonical cap was already 80% and is unchanged.
- **Migration/save compatibility notes:** no old-save migration. Start a fresh debug run for a new fixture lineup; previous test actors retain their old ability/state in an existing save.
- **Test status:** LuaJIT fixture and resolver tests PASS; corrected fixture gameplay UNTESTED. The prior live `absorb100` reported `confirmed=false | absorb=0`, so no absorption outcome was validated.
- **Known issues:** native effect readiness on the Dremora may still fail; reflected player Health and one batched hit also remain unresolved from the latest log.
- **Open questions:** why the direct native absorption ability did not contribute an effective magnitude on the creature, and whether the corrected 80% ability does.
- **Recommended next step:** restart the normal debug test and inspect the fifth target's `READY` line. Only if it reports `confirmed=true | absorb=80` should repeated Icewind hits be used to assess probabilistic absorption.

## 2026-10-03 follow-up: native bar decision and 14:46–14:48 log

- **Commit:** no new commit; base HEAD `3c597cd`, long-lived dirty tree. Preserve unrelated changes.
- **Goal:** remove the unwanted substitute Health bar and audit the user's latest Icewind test log.
- **Design decisions:** the owned `Combat.onHit` route bypasses OpenMW native spellcasting's `setEnemy`; installed public Lua API does not expose that call. The user prefers no custom target bar if native cannot be triggered. Third-party mods remain read-only.
- **Implementation summary:** removed the prior-turn `target_health_hud.lua`, player manifest entry, post-hit event, test and `targetHealthHud` config. Damage, channel, VFX, sounds and fixtures are unchanged.
- **Important files changed:** `Requiem.omwscripts`, `scripts/Requiem/icewind_prototype_actor.lua`, `balance_config.lua`, `tools/test_icewind_prototype.lua`; deleted `scripts/Requiem/target_health_hud.lua` and `tools/test_target_health_hud.lua`; updated current work, changelog, Destruction design, known issues and this handoff.
- **Balance/config values changed:** removed HUD-only size/position/timer; no gameplay balance change.
- **Migration/save compatibility notes:** no old-save migration; removing this transient UI does not affect saved gameplay state. Existing fixture save/load remains.
- **Test status:** latest live log confirms seven spawned Dremora, six effective defense fixtures, Frost bolt VFX and impact audio initialized. Single-hit Health loss: normal 2, Resist 50 1, Weakness 50 3, Resist 100 0. Fragile 8-Health target died on its fourth hit. Model/regression suites PASS after HUD removal. No new game run after this removal; do not mark the remaining scenarios TESTED.
- **Known issues:** `absorb100` remained at effective absorption 0 and took normal damage; four Reflect events sampled 0 player Health loss against 2 requested; one normal two-hit batch sampled 2 vs 4 expected; late Fatigue samples are confounded by regeneration/depletion. An unrelated Lua Physics Engine `onInit` error remains in the external mod and was not edited. Reflected return lacks a traveling bolt.
- **Open questions:** why the absorption ability fails to become effective, whether reflected player damage is genuinely suppressed or only its diagnostic is premature, and whether the two-hit batch was dropped or sampled before the second native hit.
- **Recommended next step:** investigate the absorption fixture and reflect/batched-hit diagnostics with a focused Requiem-side probe, then retest. Keep the custom target bar removed.

## 2026-10-03 historical: experimental enemy Health bar (reverted above)

- **Commit:** no new commit; base HEAD `3c597cd`, long-lived dirty tree. Preserve unrelated changes.
- **Goal:** show enemy Health during player-owned Icewind damage after the user screenshot showed no native bar.
- **Design decisions:** OpenMW 0.51 native spellcasting calls `WindowManager::setEnemy` for harmful player magic, but the Requiem-owned ray goes through victim-local `Combat.onHit`; there is no installed public Lua `setEnemy` binding. Use a Requiem-only UI bridge rather than a second native spell. Third-party dependencies remain read-only.
- **Implementation:** the victim-local Icewind script samples actual Health after the queued `HitAction` (two actor updates) and sends name/current/max Health to a player-local HUD. The HUD appears after player-owned hits, refreshes on subsequent hits, hides in menus/when the HUD is hidden and expires after 2 seconds. No damage, defense, projectile or absorption logic changed.
- **Important files changed:** `Requiem.omwscripts`, `scripts/Requiem/icewind_prototype_actor.lua`, new `target_health_hud.lua`, `balance_config.lua`, `tools/test_icewind_prototype.lua`, new `tools/test_target_health_hud.lua`, `docs/CURRENT_WORK.md`, `CHANGELOG_DEV.md`, `DESIGN/DESTRUCTION.md`, `KNOWN_ISSUES.md`, this handoff.
- **Balance/config values changed:** TEST / NOT FINAL `targetHealthHud`: enabled, 220×14 bar at relative (0.5, 0.82), hold 2 seconds. Icewind damage and upkeep unchanged.
- **Migration/save compatibility notes:** no old-save migration; HUD is transient and clears on load. Existing current-version fixture state remains.
- **Test status:** LuaJIT HUD, delayed-hit, fixture, visual, elemental delivery, stream and Ward suites PASS; HUD visual appearance/placement in OpenMW remains UNTESTED. The user's 14:32 live run confirms seven spawned Dremora, six `READY | confirmed=true`, native Frost bolt VFX and impact sound initialized, and 1.00 actual Health loss per normal segment on the Resist 50 fixture. The screenshot confirms the missing native bar before this change.
- **Known issues:** `absorb100` logged `confirmed=false | absorb=0.0`; its absorption scenario remains invalid. Later Resist 50 Fatigue samples had negative observed deltas due to concurrent regeneration; Health samples stayed 1.00. Reflected return still has no traveling bolt. Other defense outcomes and player kill credit remain open.
- **Open questions:** whether the new bar is readable and well placed in first and third person; why the absorption fixture fails to reach effective 100%.
- **Recommended next step:** restart the usual debug test, cast Icewind on one Dremora and verify the red bar appears with declining Health and disappears shortly after release. Exit to inspect the log. Investigate the absorption fixture before judging its defense behavior.

## 2026-10-03 follow-up: one Dremora, missing bolt and disliked hit audio

- **Commit:** no new commit; base HEAD `3c597cd`, long-lived dirty tree. Preserve unrelated changes.
- **Goal:** make the automatic Icewind defense lineup appear and add provisional projectile/impact presentation for the owned Icewind test path.
- **Design decisions:** retain the existing Requiem-owned ray and attributed `Combat.onHit`; visuals must not create a second SFP/native spell or absorption roll. Third-party mods remain read-only. The user tests through the normal debug starter, with no console setup.
- **Implementation:** the 14:10 OpenMW log showed slot 1 `SPAWN_FAILED | stage=attach-script | Unknown script`. `icewind_test_actor.lua` is now `CUSTOM` in `Requiem.omwscripts`. The player ray sends visual position/stop events; new `icewind_prototype_visual_global.lua` tracks a looping native Frost bolt VFX with a 0.05s update interval, spawns a Frost hit VFX and clears stale visuals. Victim-local damage plays low-volume `frost hit` no more than once per target per 0.35s. `BOLT_VFX_READY` and `IMPACT_SOUND_READY` log first successes. No SFP/OSSC file changed.
- **Important files changed:** `Requiem.omwscripts`, `scripts/Requiem/icewind_prototype_player.lua`, `icewind_prototype_actor.lua`, `icewind_prototype_visual_global.lua`, `balance_config.lua`, `tools/test_icewind_starter.lua`, `test_icewind_visual.lua`, `test_icewind_prototype.lua`, `test_destruction_streams.lua`; current-work, changelog, Destruction design, known issues and this handoff.
- **Balance/config:** temporary `visualUpdateInterval=.05`, `visualScale=.25`, `impactSoundInterval=.35`, `impactSoundVolume=.25`; existing seven-target positions and damage unchanged.
- **Migration/save compatibility:** no old-save migration. Current-version starter tracks fixture references; transient moving visuals stop on channel reset/load or after stale timeout. Start a new debug run to retest the corrected fixture.
- **Test status:** LuaJIT starter, visual lifecycle, owned ray, elemental delivery, stream and Ward regressions PASS. The old live run confirms the slot-1 attach failure and basic owned damage on that single Dremora. Seven spawned/configured targets, bolt appearance and improved audio remain gameplay UNTESTED.
- **Known issues:** native OpenMW NPC `onHit` may still play pain dialogue on each damaging hit; public Combat payload has no selective mute. New Frost sound does not suppress this. Reflected return has no traveling bolt. Player kill credit and defense outcomes are not yet live verified.
- **Open questions:** whether the vanilla bolt VFX looks continuous and performs acceptably at 0.05s updates; whether the new impact audio makes hits tolerable despite native victim vocalizations; whether all seven defense magnitudes are `confirmed=true`.
- **Recommended next step:** restart OpenMW with the normal debug starter, no commands. Verify seven Dremora in a row; cast Icewind and observe visible bolt/impact sound, then exit. Audit `openmw.log` for `LINEUP_READY`, seven `READY`, `BOLT_VFX_READY`, `IMPACT_SOUND_READY`, `COLLISION`, `APPLIED`, `ABSORB` and `REFLECT`. If visuals/sound are acceptable and defense tests pass, restore the temporary prototype/auto-spawn switches to false until production migration is complete.

## Earlier state

- **Commit:** no new commit; base HEAD `3c597cd` with a long-lived dirty working tree. Preserve unrelated changes.
- **Goal:** test the Requiem-owned Icewind hit resolver in OpenMW without requiring any console setup commands.
- **Design decision:** the user explicitly prefers automatic test-run provisioning in the existing starter/bootstrap over console commands. The previous `lua rqice` and `rqice` attempts failed in OpenMW; their command scripts and runtime gate were removed. This is a temporary test build, not a production promotion.
- **Implementation:** `alteration_test_starter_global.lua` spawns seven neutralized Dremora after character generation, 350 units ahead at 120-unit side intervals. Left to right: normal, Frost Resist 50, Frost Resist 100, Frost Weakness 50, Spell Absorption 100, Reflect 100, fragile (8 Health). `icewind_test_actor.lua` performs local AI/resource setup and applies native Requiem test abilities. Spawn and effective-defense `READY` logs identify scenarios. Save/load tracks the lineup and prevents duplicate complete lineups. `icewindPrototype.enabled=true` temporarily routes Icewind to the owned ray; Fire/Shock remain SFP. No external mod changed.
- **Important files:** `scripts/Requiem/alteration_test_starter_global.lua`, `balance_config.lua`, `icewind_test_actor.lua`, `icewind_test_content.lua`, `stream_channel.lua`, `icewind_prototype_player.lua`, `icewind_prototype_actor.lua`, `reflect_channel_global.lua`, `Requiem.omwscripts`, `tools/test_icewind_starter.lua`, `tools/test_icewind_prototype.lua`, RU/EN ability names, `docs/CURRENT_WORK.md`, `CHANGELOG_DEV.md`, `DECISIONS.md`, `DESIGN/DESTRUCTION.md`, `KNOWN_ISSUES.md`, this file.
- **Balance/config:** TEST / NOT FINAL: forward 350 units, side spacing 120 units, target resources 200, fragile Health 8, native defense magnitudes 50/100%, configuration delay 0.25s, readiness log delay 0.1s and timeout 2s. Owned Icewind normal hit remains 2 Health + 2 Fatigue per paid segment, empowered 4+4.
- **Migration/save compatibility:** no old-save migration. Current-version starter save data retains fixture actor references and pending actor-local configuration; actor-local saves retain scenario labels and re-log effective defenses after load. If all seven are valid after load, the starter does not respawn them. In-flight owned rays still reset on channel/load.
- **Test status:** LuaJIT mocked automatic starter, content records, local AI writes, save/load deduplication, owned ray, hit application, Ward and stream regressions PASS. Automatic lineup and defense outcomes remain gameplay UNTESTED. Earlier live runs confirmed basic owned NPC/creature Health/Fatigue damage, victim death and NPC hostility only.
- **Known issues at the earlier handoff:** the moving Icewind bolt was absent then; the follow-up above added a provisional VFX. Travelling reflected return is still absent. The automatic lineup does not exercise NPC-owned incoming Ward hits or aligned two-target piercing. Player kill credit and defense outcomes await live proof. The first command-driven fixture failed and has been removed.
- **Open questions:** will seven targets spawn in the user's debug-start position without geometry obstruction, and will their effective native defense values match `READY | confirmed=true`? Does tagged Combat.onHit preserve player kill credit?
- **Recommended next step:** restart OpenMW and begin the usual debug test start with no console commands. Check seven Dremora in a row in front of the character, then cast Icewind briefly at individual slots (left-to-right order above). Exit and audit `openmw.log` for `LINEUP_READY`, seven `READY` lines, `COLLISION`, `APPLIED`, `ABSORB` and `REFLECT`. Restore `icewindPrototype.enabled=false` and `testHarness.autoSpawn=false` after the focused audit.
