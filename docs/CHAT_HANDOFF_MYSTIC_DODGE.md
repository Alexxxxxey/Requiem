# CHAT HANDOFF — Mystic Dodge

- Commit: base3c597cd; uncommitted alongside existing work.
- Goal: Mysticism perk toggles existing Dodge between physical and mystic, no second controller/key.
- Decisions: independent Mysticism50 node (no Adept/Evasion requirement); explicit mode, absolutely no failure fallback. Mystic fixed25Magicka/2s TEST, heavy allowed; same burst/physical iframe. No spell XP/noise/cast/teleport/magic immunity/new assets.
- Implementation: existing ability catalog/content/MWE selector; generic toggleState and autoGrantPerk in ability_system. Saved toggles.mystic_dodge owns mode. Existing movement.lua resolves profile, validates, pays once, uses common native movement/avoidance backend; Mystic ignores armor load during burst. Perk uses normal funding/ownership callbacks.
- Important changed files: scripts/Requiem/ability_catalog.lua; ability_system.lua; movement.lua; balance_config.lua; perk_framework_integration.lua; l10n/Requiem/ru.yaml; en.yaml; tools/test_mystic_dodge.lua; test_mysticism_perks.lua; docs/CURRENT_WORK.md; CHANGELOG_DEV.md; DESIGN/MYSTICISM.md; DESIGN/MOVEMENT.md; this handoff.
- Config: perks.mysticism.mystic_dodge.minimumBaseSkill=50; movement.dodge.mysticDodgeMagickaCost=25; mysticDodgeCooldown=2.0. Physical15Fatigue/.35cooldown/.18burst/.16iframe/1.85multiplier unchanged.
- Cooldowns: physical/mystic independently stored in movement; toggle never clears. Removed pause/inactive physical timer reset. Save/load restores bounded finite remaining values, ends burst/iframe. Menus freeze timers.
- Migration: no new legacy support/migrations; current-state persistence only.
- Tests: model-based ability/movement/save-load fixtures, perk node registration, Levitation movement/channel regression;338Lua syntax. All pass. Gameplay UNTESTED; do not call collision tests passed.
- Manual checklist: buy perk without Evasion; select power and activate with existing Active Ability action; check notifications and original Dodge key. Heavy Mystic succeeds/OFF Physical fails; both perks route correctly.25Magicka paid once, noFatigue; insufficient/cooldown failures no fallback. Toggle OFF/ON retains cooldown; regen does not clear it. Test walls/closed doors/NPC/objects/narrow corridors; grounded/swimming/paralysis; physical contact iframe without spell immunity; save/load ON and mid-cooldown; removal/reacquisition. Compare heavy/light burst distance. Repeat Physical with original values.
- Known issues/limits: no live game testing done; collision and control feel require user acceptance. No explicit new VFX.
- Open questions: final25/2 balance after playtesting.
- Next: restart for selector content registration, buy Mysticism50 perk with test points and run manual checklist above.
