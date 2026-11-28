# CHAT HANDOFF — Stability / Spell Armor

- Commit: no new commit; base3c597cd. Working tree includes substantial pre-existing changes; preserve them.
- Goal: finish two substantive Alteration perks, without modifying Empowered Alterations.
- Design decisions: explicit catalog lifetime timed/channelled/instant/special; Stability50 requires Adept Alteration, ×1.50timed, ×.75upkeep only. Spell Armor75 requires Improved Mage Armor with visible graph edge, no other parent; active Mage Armor gives5% armored/15% unarmored special elemental protection. Shared physical equipment qualification and active-rank resolver. Existing multiplicative protection composition.
- Implementation summary: alteration_perks helpers + LOAD stable duration variants + player cast selection; targeted global payload indices2/3 snapshot caster perk at release. Channel multiplier applied exclusively by getChannelCost. Live elemental source in pure_bonuses; combat uses the same mage_armor_state slots/qualification/raw helper. MWE actual values and localized bonus notes. Framework registration, persistence/isActive and constellation nodes. Diagnostics deduplicated.
- Important files changed: scripts/Requiem/{alteration_perks.lua,mage_armor_state.lua,balance_config.lua,spell_catalog.lua,mage_armor_duration.lua,content.lua,casting_controller_player.lua,targeted_spells_player.lua,mobility_spells.lua,magic_cost_rules.lua,magic_window_extender_integration.lua,pure_bonuses.lua,combat.lua,perk_framework_integration.lua}; l10n/Requiem/{ru,en}.yaml; tools/{test_alteration_perks.lua,test_mage_armor_duration.lua,test_knock.lua,test_levitation.lua}; docs/{DESIGN/ALTERATION_PERKS.md,DESIGN/MAGIC.md,CURRENT_WORK.md,CHANGELOG_DEV.md,DECISIONS.md,this handoff}.
- Balance/config values changed: only new perks.alteration.stability minimumBaseSkill50,durationMultiplier1.50,channelUpkeepMultiplier.75; spellArmor minimumBaseSkill75,armoredElementalSpecialProtection.05,unarmoredElementalSpecialProtection.15. Existing spell/perk values unchanged.
- Migration/save compatibility: restart for LOAD variants; existing spells/effects persist, their duration not retroactively changed. No migration command. Special protection is derived, not a saved Spell Armor modifier. Generic native post-cap adapter retains existing0.10s update cadence.
- Test status: IMPLEMENTED / gameplay UNTESTED. Actual Lua under mocked OpenMW: record/preview variants allskillsteps/ranks, live protection5/15/0, equipment/sources/expiry/ranks, post-cap ordinary resistance and independent physical layer, fourchannel costs and initial-cost isolation, actual graph registration. Existing MageArmor/VFX, Knock, Levitation/WaterWalking/WaterBreathing/Slowfall, Jump, mobility/projectile, prepared animation regressions pass.310Lua syntax, localization uniqueness and diff checks pass.
- Known issues/limitations: no real game test yet. Native durations require nearest-second rounding after multiplier; no fractional native duration guarantee. Engine elemental corrections update at existing cadence, not a new immediate callback. No named-perk grant interface in current bootstrap: choose perks using retained8points;56spells,100Alteration,+1000Magicka unchanged. No old NPC fixtures enabled.
- Open questions: none on requested design. Gameplay verification pending.
- Recommended next step: restart, buy Novice/Improved Mage Armor/Stability/Spell Armor; compare MageArmorI/III duration and fourchannel upkeep without/with Stability. Confirm Character Sheet «Особая защита»15→5→15 on equip/remove, zero on expiry, same across ranks, with ordinary resistances and independent MageArmorIII physical protection. Test actual Fire/Frost/Shock hits and RU/EN tooltips. See DESIGN/ALTERATION_PERKS.md for formulas and full matrix.


## CHAT HANDOFF — prerequisite/startup follow-up

- Commit: no new commit; base3c597cd.
- Goal: Stability requires Adept; restore startup spells.
- Design decisions: Adept Alteration prerequisite and visible graph edge replace independent Stability node.
- Implementation: fixed LOAD crash caused by pairs on engine effect userdata; Feather/Burden alternatives now built entirely in local Lua tables before registration. Starter logic and56spell list unchanged.
- Important files changed: scripts/Requiem/content.lua, perk_framework_integration.lua; tools/test_knock.lua, test_alteration_perks.lua; docs/CURRENT_WORK.md, CHANGELOG_DEV.md, DECISIONS.md, DESIGN/ALTERATION_PERKS.md, this handoff.
- Balance/config values changed: none; only prerequisite.
- Migration/save compatibility: full OpenMW restart for LOAD; existing save supported, no migration. Already-owned Stability not forcibly removed.
- Test status: IMPLEMENTED / gameplay UNTESTED. Actual registration with read-only userdata mock, dependency check/graph,56spell starter, full perk andMageArmor tests,310Lua parse/diff pass.
- Known issues: prior mocked records were mutable tables and missed native boundary; new regression covers it. Game recovery not yet confirmed.
- Open questions: none.
- Recommended next step: restart OpenMW and load save; verify startup spell library and Adept→Stability line, ensure no content.lua LOAD errors.
