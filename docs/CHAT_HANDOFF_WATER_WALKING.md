# CHAT HANDOFF — Water Walking (2026-09-27)

- Commit: no new commit; base3c597cd; preserve existing unrelated dirty work.
- Goal: Apprentice Alteration concentration Water Walking, hands occupied, costly in combat, native physics only.
- Design decisions: Ready Magic only; no Quick/Empowered, fixed duration, separate perk or special2s preparation. Effect activates at existing immediate channel start, normal shared windup/hold remains. No grace.
- Implementation: catalog/profile uses RequiemCastingController → RequiemDetectChannel → RequiemChannelAnimation; native waterwalking +1 contribution owned/removed like other native concentration effects. Existing stance/exclusivity/Quick filters reused. Zero-grace combat-entry logging corrected generically; dynamics through existing cost/threat APIs. Immediate profiled channel one-shot start sound uses shared audio; stops with channel. Tooltip mechanicsKey selects short RU/EN text. Existing LOAD/bootstrap reused unchanged.
- Important files changed: scripts/Requiem/spell_catalog.lua, balance_config.lua, casting_controller_player.lua, channel_rules.lua, detect_channel_player.lua, magic_window_extender_integration.lua; l10n/Requiem/{ru,en}.yaml; tools/test_levitation.lua, test_knock.lua; docs/CURRENT_WORK.md, CHANGELOG_DEV.md, DESIGN/MAGIC.md, this handoff.
- Balance/config: magic.alteration.spells.requiem_alt_water_walking.cost=0; profile channel.outOfCombatDrainPerSecond=1,combatDrainPerSecond=5,combatGraceSeconds=0,magnitude=1; requireSpellStance=true,quickCast.enabled=false,empowered.enabled=false,animationProfile=default,vfxEffectId=waterwalking,mechanicsKey=WaterWalkingMechanics. Rates TEST / NOT FINAL. No separate prepareTime. No other spell balance changed.
- Formula: (1*OOCdt+5*combatDt)*mastery*Intelligence*armor*BattleMage*otherExplicitModifiers through raw getChannelCost, without minimum/rounding. Apprentice mastery alone0.45/2.25 per second; regen independent. Combat from RequiemThreat.isInCombat() or isEngineCombat(), same as Levitation.
- Migration/save compatibility: no manual migration/schema change; restart for LOAD registration. Existing starter grants nine spells with current100Alteration/+1000max/refill/8points. Remove only owned native effect on exit/load, preserving unrelated Water Walking. Potions, scrolls, ingredients, enchanted items, vanilla NPC spells unchanged.
- Test status: IMPLEMENTED; mocked actual controller/provider lifecycle, FPS/no grace/combat transitions, cost API, ownership/Quick/stance, LOAD/MWE/bootstrap and prior regression suites pass;294Lua syntax/diff pass. No actual game test: UNTESTED.
- Known issues: engine swimming-to-surface behavior, release above water and actual animation/movement need game verification. No workaround physics added speculatively. Existing project mastery rules reused, no new hard acquisition gate.
- Open questions: final rates after gameplay; need for any minimal swimming transition adaptation only if engine testing establishes a problem.
- Recommended next step: manual matrix below; mark only confirmed cases TESTED.

## Manual matrix — UNTESTED

1. Restart; verify nine Alteration spells and existing bootstrap resources. RU/EN Apprentice tooltip: concentration, Quick/Empowered unavailable, OOC/combat upkeep, no false duration or Levitation speed text.
2. Ready magic, hold cast: native effect on, ordinary one start animation/sound then hold, no second cast. Requiem/native OSSC Quick must not apply effect with either magic or weapon readied.
3. Walk forward/back/strafe and turn camera above water; no concentration movement lock. Start while swimming: observe native behavior, no teleport.
4. Release above water: effect off, engine handles entry into water/swimming. Repeat/start/release and zero Magicka; no lingering platform.
5. OOC → combat: first update charges combat rate without grace. Exit returns to OOC. Account for shared modifiers and natural regeneration; use STOP spent for gross deductions.
6. Switch weapon/spell, interrupt, die, save/load, deactivate: effect removed and controller recovers. Verify other legitimate native Water Walking source survives.
7. Try second concentration/Quick while held: no parallel owner. Regress Water Breathing's free2s preparation and Levitation's3s combat grace/Flight animation.

## CHAT HANDOFF — Preparation and underwater restriction follow-up

- Commit: no new commit; base3c597cd; unrelated work preserved.
- Goal: effect only after preparation animation; forbid underwater use.
- Design decisions: supersedes immediate activation in earlier sections. Use shared0.34s windup plus animation-ready gate, free preparation. Native Actor.isSwimming rejects underwater and surface swimming; no restriction while walking on surface.
- Implementation: declarative prepareWithChannelWindup/waitForPreparedAnimation in profile; spell_cast_profiles resolves shared time. Controller awaits hold and provider canStart; provider rejects/cancels channel.forbidSwimming at start/preparation/active. No second pose/VFX restart.
- Important files: balance_config.lua, spell_cast_profiles.lua, casting_controller_player.lua, detect_channel_player.lua, l10n/Requiem/{ru,en}.yaml, tools/test_levitation.lua; CURRENT_WORK/CHANGELOG_DEV/DESIGN/MAGIC/this handoff.
- Balance/config: no new numeric balance; preparation references channelAnimation.windupSeconds=0.34; forbidSwimming=true. Upkeep1/5 and grace0 unchanged.
- Migration/save: no schema changes, restart OpenMW. Other native sources preserved; no potion/scroll/item edits.
- Test status: mocked delayed animation readiness, free early cancellation, swimming start/direct rejection, entering water during prepare/upkeep, prior channel and Knock regressions pass;294Lua syntax/diff pass. Runtime UNTESTED.
- Known issues: isSwimming is broader than head submersion: surface swimmers cannot cast either. Explicit in UI; no custom water detection used.
- Open questions: confirm shoreline and walking-on-water engine states behave as expected in game.
- Next: cast from shore and confirm no surface support before pose-ready; release early; attempt underwater and while surface swimming; enter water during preparation; verify rejection/cleanup and normal surface walking after successful cast.

## CHAT HANDOFF — Surface swimming / breath predicate research

- Commit: no new commit; base3c597cd.
- Goal: allow surface swimming, block submerged player, investigate native breath-holding condition.
- Design: broad swimming ban superseded. Native breath/isSubmerged state unavailable in installed Lua API; no camera/air-timer hacks. Use explicitly approximate actor geometry threshold; do not claim exact oxygen-state parity.
- Implementation/files: balance_config.lua flag forbidSubmerged; channel_rules.lua pure submersion comparison; detect_channel_player.lua supplies water level/render bounding height/fSwimHeightScale, guards prep/start/active via existing canStart; RU/EN messages and tooltip; tools/test_levitation.lua, current/changelog/magic docs.
- Formula: feetZ + fullBoundingHeight/fSwimHeightScale < cell.waterLevel, evaluated in wet cells where Actor.isSwimming is true. Native engine uses physics rendering height instead of Lua render bounds; model/pose/equipment may shift the threshold. Dry/non-swimming states allowed. Invalid data gets a retry error. Water Breathing effect ignored for this restriction.
- Balance/config: no numeric balance changes; normal preparation and1/5upkeep unchanged.
- Migration/save: none; restart for Lua. No potion/scroll/item/oxygen/physics edits.
- Tests: mocked surface swimming allowance, underwater start/active cancellation, independent breathing effects, dry cells, boundary and scaled height; existing channel regressions and294Lua syntax/diff pass. Runtime UNTESTED.
- Known issue: approximate boundary may differ from engine oxygen bar; not a direct breath flag. Native swimming-to-surface transition also still unverified.
- Open questions/next: test on surface, then dive until oxygen bar appears; compare rejection boundary in both camera modes and different poses. If exact parity is required, expose native isSubmerged via an engine API change rather than claim Lua bounding geometry is exact.

## CHAT HANDOFF — Permissive shallow-water casting (latest)

- Commit: no new commit; base3c597cd; unrelated working-tree changes preserved.
- Goal: allow surface swimming/shallow casting; prevent deep-water activation lifting the player to the surface.
- Design decisions: user supersedes strict submerged/breathing boundary. Fixed configurable feet-depth allowance, independent of character pose or swimming state.
- Implementation: shared provider canStart compares max(0, waterLevel - feetZ) <= maxWaterDepth at preparation/start/upkeep; preserves preparation animation gate and owned-effect cleanup. Controller logs depth/limit once per rejected preparation. RU/EN shallow/deep wording.
- Important files: scripts/Requiem/{balance_config,channel_rules,detect_channel_player,casting_controller_player}.lua; l10n/Requiem/{ru,en}.yaml; tools/test_levitation.lua; docs/{CURRENT_WORK,CHANGELOG_DEV,DESIGN/MAGIC,CHAT_HANDOFF_WATER_WALKING}.md.
- Balance/config: replace forbidSubmerged with channel.maxWaterDepth=256 world units, TEST / NOT FINAL. Upkeep1/5, grace0 and shared0.34s windup plus animation-ready gate unchanged.
- Migration/save compatibility: no format migration; restart OpenMW to load Lua. Other native effects preserved. No potions, scrolls, ingredients or third-party files changed.
- Test status: mocked provider/controller surface/shallow/boundary/deep/preparation/cleanup tests pass; channel, Knock, Flight regressions pass;294Lua parse and git diff --check pass. Runtime UNTESTED.
- Known issues: fixed feet-depth allowance is deliberately not a breath/head-submersion test; unusual character scales may need threshold tuning. Small native upward reposition near the surface is explicitly accepted by user; actual swimming transition requires game validation.
- Open questions: whether256 gives sufficient tolerance for the player's actual surface-swimming pose/location.
- Recommended next step: test surface, shallow and deep casts after restart; use PREPARE_REJECT depth/limit diagnostics if rejected unexpectedly.

## 2026-09-27 — Water Walking depth fix accepted

- User replied “отлично” after the permissive depth fix. TESTED / user-confirmed for the reported surface-swimming casting issue; current fix accepted.
- This confirmation does not establish that every deep-water boundary, character scale, interruption or save/load case was tested. Those retain their previous verification status.
- Documentation-only status update. No code, design, balance or save changes; maxWaterDepth=256 remains TEST / NOT FINAL. No remaining blocker reported for this follow-up.
