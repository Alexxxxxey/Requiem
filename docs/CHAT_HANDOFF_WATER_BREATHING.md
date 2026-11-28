# CHAT HANDOFF — Water Breathing (2026-09-27)

- Commit: no new commit; base 3c597cd; preserve pre-existing dirty project changes.
- Goal: implement first concentration Water Breathing for OpenMW 0.51 with native breathing only.
- Design decisions: Apprentice Alteration; Ready Magic only, hands in Spell stance; no Quick or Empowered; free2s preparation, then flat3/s before existing cost modifiers. Both values TEST / NOT FINAL. No combat multiplier/grace or oxygen subsystem.
- Implementation summary: catalog/profile registration reuses existing LOAD concentration selector and bootstrap. Shared controller honors channel Quick opt-out and stance through preparation; native OSSC action filter respects opt-out. Shared Detect maintained provider gains flat upkeep and stance guard, adds/removes only its native waterbreathing contribution. Preparation-only sound and no second cast. Existing noise-on-activation, no maintained XP rewards.
- Important files changed: scripts/Requiem/spell_catalog.lua, balance_config.lua, casting_controller_player.lua, detect_channel_player.lua, magic_window_extender_integration.lua; l10n/Requiem/ru.yaml and en.yaml; tools/test_levitation.lua and test_knock.lua; docs/CURRENT_WORK.md, CHANGELOG_DEV.md, DESIGN/MAGIC.md and this handoff. Existing content.lua / bootstrap scripts reused without edits.
- Balance/config values: magic.alteration.spells.requiem_alt_water_breathing.cost=0; casting profile prepareTime=2.0, channel.upkeepPerSecond=3, native magnitude1, requireSpellStance=true, quickCast.enabled=false, empowered.enabled=false; default animation/preparation profile, waterbreathing VFX. No other spell balance changed.
- Actual cost: 3 × mastery × Intelligence × armor × BattleMage × other explicit modifiers × dt, via getChannelCost/raw final cost. Apprentice mastery alone ×0.45 →1.35/s. No preparation cost/minimum/rounding. Regen independent.
- Migration/save compatibility: no schema/manual migration. Restart OpenMW to register new LOAD spell; existing Alteration bootstrap grants all8 spells and current resources. Provider-owned saved native contribution clears on load. Other Water Breathing sources preserved. Potions/scrolls/ingredients/enchanted items unchanged.
- Test status: IMPLEMENTED; mocked automated tests pass for free preparation/early release/stance/selection/death/animation/depletion/load/inactive, native ownership, FPS and no combat query, both Quick paths, real cost, LOAD/MWE/bootstrap; Levitation/Flight/Knock/Mage Armor regressions pass; syntax/diff checks pass. No in-game test performed: UNTESTED.
- Known issues: native oxygen behavior and actual underwater input/rendering require game verification; no attempt to read/reset breath timer. Mastery/rank behavior follows existing framework, no bespoke perk/gate. Other unrelated project work remains dirty.
- Open questions: final2s/3s balance after gameplay; future air API explicitly deferred.
- Recommended next step: run manual matrix below and record only explicitly confirmed TESTED cases.

## Manual matrix — UNTESTED

1. Restart: eight Alteration spells, existing100 skill/+1000maxMagicka/refill/test points; RU/EN Apprentice/concentration tooltip with2s free preparation and calculated upkeep, Quick/Empowered unavailable, no false duration.
2. Select Water Breathing, ready magic, hold <2s and release: no effect and no cost. Hold2+s: native effect active, preparation sound ends, upkeep starts. Repeat while swimming/underwater.
3. Near empty vanilla air, begin preparation: ordinary air/drowning continues until native effect activates. While held engine breathing works; release resumes normal engine rules. No custom oxygen variable/UI.
4. Compare gross upkeep at different FPS and combat states; baseline3/s before modifiers, e.g.1.35/s with only Apprentice mastery. Account separately for natural regeneration.
5. Attempt Requiem Quick and native OSSC Quick in both weapon and magic stances: no concentration. Ready cast with weapon invalid; switching to weapon during preparation/active stops. No second/native cast or simultaneous channel.
6. Release, switch spell, interrupt animation, die, deplete Magicka, save/load and inactive/cell changes: owned effect clears and controller recovers. Existing racial/item Water Breathing survives.
7. Debug logs: PREPARE_START, cancel or START, STOP/spent; no COMBAT switching for this spell and no per-frame noise/XP.

## CHAT HANDOFF — Presentation continuity follow-up

- Commit: none; base3c597cd.
- Goal: remove perceived second cast stage and repeated sound.
- Decisions: transfer prepared presentation on success instead of cancel/restart; concentration preparation sound plays once.
- Implementation/files: casting_controller_player.lua stops only audio at activation, cleans up on failure; channel_animation_player.lua adopts same-profile pose; casting_vfx.lua accepts hand-VFX adoption; detect_channel_player.lua adopts instead of replaying castStatic. Tests updated in test_levitation.lua/test_flight_animated_compat.lua; current/changelog/magic docs updated.
- Balance/config: unchanged2s/3s; no new config. Migration/save: none, restart required for Lua.
- Tests: mocked actual controller/animation/VFX/audio handoff checks and channel/Knock regressions pass; syntax/diff pass. Runtime UNTESTED.
- Known issue: audio source not independently acoustically measured; code/log-confirmed presentation restart and looping prep cue fixed.
- Open question/next step: user to confirm seamless preparation and one preparation cue after restart, with release and zero-Magicka cleanup intact.

## CHAT HANDOFF — User acceptance

- Commit: no new commit; base3c597cd, existing work retained.
- Goal: record user's acceptance of Water Breathing presentation fix.
- Design decisions: unchanged.
- Implementation: documentation-only; preparation-to-channel transition and sound TESTED / user-confirmed.
- Important files: CURRENT_WORK, CHANGELOG_DEV, DESIGN/MAGIC, this handoff.
- Balance/config: unchanged; 2 s preparation / 3 Magicka per second base upkeep remain TEST / NOT FINAL.
- Migration/save: no changes.
- Test status: current presentation accepted; no blanket claim for the entire manual matrix.
- Known issues: no remaining presentation blocker reported; untested edge cases retain earlier status.
- Open questions: none for this follow-up; final balance remains provisional.
- Recommended next step: continue with user's next task; complete broader manual regression when appropriate.
