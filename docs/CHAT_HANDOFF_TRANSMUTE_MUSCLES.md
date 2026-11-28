# CHAT HANDOFF — Transmute Muscles

- Commit: no new commit; base3c597cd. Preserve substantial pre-existing dirty work.
- Goal: predictable Apprentice timed self-buff, independent of nonlinear Strength formula.
- Design decisions: Normal25HP/30Carry/10H2H, empowered40/50/15,60s both, shared Stability90s. Quick normal allowed; prepared normal explicitOSSCquickbuff; prepared empowered existing native two-handed pipeline. One public record. Equal refresh/stronger replace/weaker ignore. Existing safe temporary resource policy, no custom HP controller.
- Implementation summary: catalog timed/pureBuff metadata, centralized config/profile; timed_self_buff helper builds12alternative effects before LOAD registration and selects3percast. Native ActiveSpells saves/owns duration. Existing self-buff-direct executor extended by metadata; same-source instances removed and replacement enqueued within one release to avoid engine merging disjoint effect indices. Existing pure-bonus effects feed health/carry/H2H resolvers. Release-owned noise avoids input duplicate; success-only cast XP; diagnostic expiry observer. MWE real values/duration and RU/EN text.
- Important files changed: scripts/Requiem/{balance_config.lua,spell_catalog.lua,content.lua,timed_self_buff.lua,casting_controller_player.lua,spell_noise_player.lua,magic_window_extender_integration.lua}; l10n/Requiem/{ru,en}.yaml; tools/{test_transmute_muscles.lua,test_knock.lua,test_prepared_animation.lua}; docs/{CURRENT_WORK.md,CHANGELOG_DEV.md,DECISIONS.md,DESIGN/MAGIC.md,DESIGN/ALTERATION_PERKS.md,DESIGN/TRANSMUTE_MUSCLES.md,this handoff}.
- Balance/config values changed: new spell cost40 andprepare0.30 TEST defaults; duration60; normal25/30/10 andempowered40/50/15 TEST. Existing empowered Magicka1.5 and Stability1.5 duration reused, unchanged.
- Migration/save compatibility: restart for LOAD record; no migration. Native active source and existing max-resource save bookkeeping persist; no separate gameplay timer/source state. Bootstrap auto-enumerates57spells, keeps skill100/+1000Magicka/refill/8points.
- Test status: IMPLEMENTED / gameplay UNTESTED. Actual Lua/mock engine tests cover low/highSTR,health full/injured/damage/heal/expire/floor/dead, fourrecasts,carry overload threshold,H2H additive source,weapon source isolation, controllerpayment/noise/XP, input suppression,MWE,immutableLOAD registration. Related prepared/channel/mobility/Stability/MageArmor/Jump/charge suites pass;312Lua parse,localizationkeys,diffcheck pass.
- Known issues/limits: no actual game visual/hit-damage/save-load test. H2H10/15 is flat source before downstream combat math. Engine correction follows existing update cadence. Pending manual validation of same-release replacement netHealth behavior. No balance changes outside new spell. Buff has no mass/mobility/weapon bonus; real physics regression remains manual.
- Open questions: none blocking; cost40/prepare0.30 chosen as provisional defaults because request did not specify them.
- Recommended next step: restart, verify57starterspells. Test Quick/Prepared/Empowered + Stability, normal↔empowered/recasts, health lifecycle/save/load/dispel, carry overload,H2H damage,STR30/100,EAW/physical mass/weapon invariance. Full formulas and matrix: DESIGN/TRANSMUTE_MUSCLES.md.


## CHAT HANDOFF — native school follow-up

- Commit: no new commit; base3c597cd.
- Goal: native Transmute belongs to Alteration, not Restoration.
- Design decisions: use spell-owned school-specific pure-effect aliases; preserve other sources.
- Implementation: LOAD clones three shared effects with school=alteration; timed_self_buff selects alias IDs; pure_bonuses adds their magnitudes to canonical keys. Recast comparison supports legacy IDs.
- Important files changed: content.lua, timed_self_buff.lua, pure_bonuses.lua; test_transmute_muscles.lua, test_knock.lua; CURRENT_WORK, CHANGELOG_DEV, TRANSMUTE_MUSCLES design and handoff.
- Balance/config values changed: none.
- Migration/save compatibility: restart/recast; existing old effects remain supported until expiry. No migration command.
- Test status: IMPLEMENTED / gameplay UNTESTED; all native payload schools asserted; resource/stacking/UI/perk regressions and312Lua parse pass.
- Known issues: in-game native school appearance awaits confirmation.
- Open questions: none.
- Recommended next step: restart, recast Transmute, inspect spell school and unchanged25/30/10 or40/50/15 bonuses.


## 2026-09-27 confirmation

Native Alteration school correction TESTED by user confirmation. Other manual lifecycle scenarios retain their previous status. Starter library later expanded to59 with two existing Daedra utility spells; see CHAT_HANDOFF_DAEDRA_STARTER.md.
