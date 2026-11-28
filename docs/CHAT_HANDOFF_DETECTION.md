# CHAT HANDOFF — Detection expansion

Latest correction: see CHAT_HANDOFF_DETECTION_MINING_FIX.md. The inventory resolve handler described below was removed because Simply Mining requires unresolved veins; historical implementation summary is superseded on this point.

- Commit: base3c597cd, новый commit не создавался; предшествующие изменения рабочего дерева сохранены.
- Goal: семь новых detect spells через существующую channel/HUD architecture, canonical resource/actor classification.
- Design decisions: полный источник docs/DESIGN/DETECTION.md. Organic=current contents; mixed tags retained; gems excluded even from mining. Coal/stalhrim included as mineral resources. Fabricants constructs; ash/corprus living. Life living only; Presence union. Rare Objects/Presence metadata, no vendor redistribution. Old flat detect upkeep retained; new seven use shared modified upkeep.
- Implementation summary: shared classifiers; existing two renderers generalized, no LOS; native inventory resolve handler for leveled contents; seven config-derived profiles/selectors/catalog entries; common preparation/channel cleanup/noise; RU/EN and MWE; automatic cumulative70spell startup.
- Important files changed: complete list DESIGN/DETECTION.md, section Files. Main entry points detect_life_content, detect_channel_player, detect_life_player, detect_objects_player; new detection_classification/detection_actor; ingredient_database/actor_tag_rules.
- Balance/config: detection.spells: ingredient3,ore3,objects8,undead4,daedra4,construct4,presence10 Magicka/s; range150ft, preparation0.35s, centralized color/offset theme. Existing object0.18s/actor0.12s cadence/caps retained. All TEST / NOT FINAL.
- Migration/save compatibility: no migrations. Channel effects intentionally not resumed after load; dedicated custom contributions cleared, unrelated passive effects retained. Existing global resolution materializes normal leveled loot once, never refills depleted nodes.
- Test status: automated classification, actual scans/LOAD/providers,30/60/144FPS, release/zero/load,70RU/EN tooltips, preparation/channel/bootstrap regressions PASS. Source audit190 organic mining containers. Gameplay UNTESTED, no screenshots claimed after changes.
- Known issues: arbitrary new construct models need compatibility metadata; resource classification uses current curated alchemy matrix; empty organic containers follow existing Container policy. Dense inventories need live performance check. Existing original four detect upkeep remains flat.
- Open questions: final balance/merchant distribution later; no blocking design questions.
- Recommended next step: restart game/new test state, use granted spells; check through-wall colors, harvest/depletion/refill, NPC/container multi-category signals, vampire/construct filtering, rare union spells and live upkeep. See manual checklist in DESIGN/DETECTION.md.
