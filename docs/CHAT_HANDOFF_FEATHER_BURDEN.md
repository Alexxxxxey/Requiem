# CHAT HANDOFF — Feather / Burden mobility magic

Latest follow-up: [Burden projectile delivery](CHAT_HANDOFF_BURDEN_PROJECTILE.md) supersedes the initial instant ray-hit route below; normal/empowered balance remains unchanged.

Date: 2026-09-27. Status: DECIDED / IMPLEMENTED; in-game UNTESTED.

## Commit / working tree

Base HEAD `3c597cd`; no new commit. Working tree already contained accepted Alteration, charge, localization and other work. Preserve it. This task adds Feather/Burden only; old vanilla source records are not migrated.

## Goal

One-shot Apprentice Alteration **Пёрышко / Feather** (self) and **Обуза / Burden** (aimed actor), Quick and Empowered through existing casting/cost/noise/XP. No concentration/upkeep, no native carry-weight mechanics. Test starter now grants13Alteration spells; existing100Alteration,+1000MaxMagicka/refill,8perkpoints, iron kit and Armor/Block100 setup retained.

## Design decisions

- No prior rank decision found; both Apprentice, per current user instruction. No new perk. Existing `requiem.alteration.empowered_casting` enables magnitude empowerment, shared Magicka multiplier1.5. Duration never scales with skill/mastery/empowerment for these spells.
- **Raw Physical Mass** remains existing body mass + raw nonshield equipped armor (Shield Charge's existing shield handling unchanged).
- **EAW** remains armor/perk resolver output; no new effects enter `armor_weight.lua`.
- **Mobility Load** is a separate read-only view: `max(0, EAW*(1-FeatherReduction)+BurdenAmount)`. Example60*.6+40=76. Used by existing movement/swim/Fatigue formulas only; jump/fall use the explicit multipliers below.
- No direct Speed bonus/debuff effect. The existing movement adapter still translates desired movement into engine Speed internally, as it did before. EAW0+Feather leaves run speed unchanged.
- Jump modifiers mean **ballistic height**, matching the accepted Jump spell architecture, not impulse. `Hfinal=HjumpCharge*Hfeather*Hburden`. Native impulse scales once by `sqrt(Hfinal)`. Strongest Jump3.25 × Feather1.35 =4.3875height, approximately2.09464impulse; Burden still applies. No iterative/exponential feedback.
- Two payload entries inside **one spell record each**, selected by native ActiveSpells index0normal/index1empowered. No extra empowered spell records; no native cast of the combined record. Custom effect IDs (`requiem_alt_feather_mobility`, `requiem_alt_burden_mobility`) never execute vanilla Feather/Burden carry semantics.
- Native ActiveSpells owns duration, dispel and save/load. Same-type strongest magnitude wins; weak recast cannot refresh/weaken stronger; equal refreshes; successful stronger replaces weaker. New application is confirmed before older instances are removed, preserving old effect if new payload is absorbed/reflected. Resolver reads maximum, never sums temporary overlap. Feather and Burden coexist.

## TEST / NOT FINAL config

All in `balance_config.lua`, `mobilityMagic`, `magic.alteration.spells` and `magicCasting.spells`.

| Value | Feather normal / empowered | Burden normal / empowered |
|---|---|---|
| Duration |60 /60s|20 /20s|
| Mobility |EAW−40% /−60%|load+40 /+60|
| Jump height |×1.20 /×1.35|×0.75 /×0.55|
| Residual fall damage |×0.70 /×0.50|×1 /×1|
| Base cost |25|30|
| Preparation |0.30s (shared hold/empower pipeline)|0.30s|

`mobilityMagic.applicationTimeout=1.0s` bounds asynchronous native confirmation. This is not an effect duration or upkeep.

Cost is the existing one-shot formula: base cost × matching mastery × Intelligence × armor EAW cost × Battle Mage × other explicit modifiers, followed by existing minimum/rounding; empowered payment uses existing ceil(normal final cost ×1.5). Matching mastery currently×.45. No cost subsystem changes.

Land penalty `min(20,Load*.30)%`; swim `min(70,Load*.875)%`. Existing Fatigue load multipliers: land `1+min(250,Load*1)/100`, swim `1+min(350,Load*1.5)/100`. Existing run/swim/sprint/perk modifiers remain; land walking remains free. No periodic standalone damage to Fatigue.

## Implementation

- `mobility_load.lua`: pure formula plus read-only maximum active native payload scan, component interpolation, remaining duration for diagnostics.
- `mobility_spells.lua`: global native payload application/confirmation, strongest-only cleanup and success reply. Reuses existing targeted executor. Feather's profile self-target flag bypasses aim ray; Burden retains existing aimed rendering ray/range. No second native/OSSC cast or animation.
- `targeted_spells_player/global.lua`: generic effect dispatch and asynchronous result support; XP once after APPLIED, existing duplicate-token protection. One noise at release, none on maintenance/expiry. No XP for invalid/no-effect/weak-skipped casts. No custom XP model.
- `movement.lua`: consume Load in existing land/swim/Fatigue paths and NPC cache; expose truthful EAW and separate Load. Existing debug cadence includes raw/EAW/Feather/Burden/Load; APPLY/EXPIRE only on transitions. EXPIRE also covers removal/dispel; not a diagnosis of removal cause.
- Existing movement adapter is registered for creatures too: use native creature walk GMSTs; apply only the ratio/change from baseline EAW penalty to effective penalty, and extra movement Fatigue load, preserving preexisting native creature baseline. Usual unarmored creatures receive+40/+60 load directly. No AI axis writes. Existing engine minimum-Speed floor can limit observed slowdown, particularly on already slow actors.
- `jump_charge_player.lua` now shared PLAYER,NPC native Jump owner. Pending player charge and mobility components resolve together; signed native Jump correction permits Burden suppression without disabling jumping. Existing ground/swim/levitate/control/encumbrance gates retained. Native creature movement has no Npc jump formula; no custom creature jump physics added.
- `fall_damage.lua`: after existing observed Slowfall descent/safe-distance/perk/racial calculation, multiply residual damage by Feather. Burden has no multiplier. Exclude all owned native Jump correction (including negative adjustment) from unrelated Jump safe-distance credit.
- Short RU/EN MWE mechanics replace misleading native effect rows. Character Sheet mobility tooltip reports both EAW and Load, and existing penalty fields use effective Load.

## Important files changed in this task

- `Requiem.omwscripts`
- `scripts/Requiem/balance_config.lua`
- `scripts/Requiem/spell_catalog.lua`
- `scripts/Requiem/content.lua`
- **new** `scripts/Requiem/mobility_load.lua`
- **new** `scripts/Requiem/mobility_spells.lua`
- `scripts/Requiem/targeted_spells_player.lua`
- `scripts/Requiem/targeted_spells_global.lua`
- `scripts/Requiem/movement.lua`
- `scripts/Requiem/jump_charge_player.lua`
- `scripts/Requiem/fall_damage.lua`
- `scripts/Requiem/magic_window_extender_integration.lua`
- `scripts/Requiem/stats_window_integration.lua`
- `l10n/Requiem/ru.yaml`, `l10n/Requiem/en.yaml`
- **new** `tools/test_mobility_magic.lua`
- `tools/test_jump_slowfall.lua`, `tools/test_charge_mass.lua`, `tools/test_knock.lua`, `tools/test_levitation.lua`
- `docs/CURRENT_WORK.md`, `docs/CHANGELOG_DEV.md`, `docs/DECISIONS.md`, `docs/DESIGN/MOVEMENT.md`, `docs/DESIGN/MAGIC.md`, `docs/DESIGN/UI.md`, `docs/KNOWN_ISSUES.md`, this handoff.

No changes in this task to armor_weight, magic_cost rules/API, impact_model, Bull Rush/Shield Charge, armor perks, inventory/carry, potions, scrolls, ingredients, enchanted items or NPC spell lists. Existing dirty changes in some such files predate this task.

## Save compatibility

Restart OpenMW for new LOAD records/script registrations and catalog grants. No console migration required. Native timed spells persist remaining duration in saves; movement and Jump remove only serialized owned adapters and rebuild from current effects. Existing Jump charge remains transient/clears on load. Pending application confirmations are transient (loading during that short window may omit XP, never persist an unpaid cast or duplicate XP). No source-item migration.

## Test status

Automated LuaJIT tests, mocked engine boundaries (NOT game tests):

- Resolver heavy/naked, normal/empowered, both=76, strongest replacement/equal refresh/weak preservation, expiration, no-effect/reflection result, pause and duplicate confirmation.
- Whole NPC movement adapter: truthful EAW, Load, land/swim/Fatigue caps, state save/load and cleanup. Creature baseline / Burden / expiry.
- Actual Jump runtime matrix ordinary/normal/empowered × Feather/Burden/both; signed suppression, stable repeated updates, charge consumption and cleanup.
- Actual fall runtime: baseline/Feather/empowered/Burden/both, Slowfall residual damage and safe landing cases.
- Actual physical mass/EAW/Impact Resistance/both charge chances unchanged with active Feather or Burden.
- Actual magic cost API retains EAW60 and identical armor multiplier/final cost with active mobility effects.
- Actual LOAD records,13spell starter, self-target release/no ray, one noise, confirmed-success XP, generic casting payment, MWE mechanics replacement.
- Existing Levitation/WaterBreathing/WaterWalking/Slowfall, Flight compatibility, Mage Armor duration/VFX and charge regressions.
- 301Lua files parse; RU/EN YAML parse; git diff whitespace check.

## Known issues / limitations

- **Native custom-effect resistance mapping:** custom effect IDs do not inherit the static vanilla Burden→ResistMagicka mapping in inspected upstream OpenMW. We pass native defense flags normally for Burden, so absorption/reflection remain enabled, but do **not** claim ordinary Resist Magicka reduces this custom payload. No parallel resistance model introduced here. Installed engine behavior still needs actual verification. Source: https://raw.githubusercontent.com/OpenMW/openmw/master/apps/openmw/mwmechanics/spellresistance.cpp (`getEffectResistance` early return for unmapped IDs). Static mapping reference: https://raw.githubusercontent.com/OpenMW/openmw/master/components/esm3/loadmgef.cpp (`makeResistancesMap` / `getResistanceEffect`). Inheritance of visual template does not change effect ID.
- Native payload processing, hostile reaction, actual jump impulse quantization, animation/sound/VFX, dispel and save reload require real OpenMW tests. Engine research used current upstream, not a proven exact source revision of the installed build.
- Existing NPC movement refresh cadence/minimum native speed remain; UI describes formula, actual engine minimum can limit slowdown. Native flying creatures use their flight formula, so flight slowdown is not claimed to match land/swim percentages.
- Native custom effect tooltips outside MWE may show payload magnitude; inventory/carry effects are still absent. MWE spell list suppresses the two selectable payload rows.

Jump formula reference: https://raw.githubusercontent.com/OpenMW/openmw/master/apps/openmw/mwclass/npc.cpp (`Npc::getJump`); signed magic magnitude: https://raw.githubusercontent.com/OpenMW/openmw/master/apps/openmw/mwmechanics/magiceffects.cpp (`EffectParam::getMagnitude`).

## Open questions

Future common custom hostile-effect resistance policy, if required; exact cost/magnitude balance after gameplay. No final balance declaration. Potions/scrolls/other vanilla sources remain deferred.

## Recommended next step — manual matrix

Restart game; verify both spells in current Alteration starter, Apprentice rank, preparation then one release, Quick/normal/empowered and hands free; no second animation/sound cast.

1. Equipped EAW60: Feather36/24; Burden100/120; Feather40%+Burden40=76. Compare run/swim/Fatigue and caps, then effect expiry. Naked Feather no speed benefit, naked Burden40/60 slows.
2. Same equipment: record Carry Capacity/inventory bar, spell cost, raw physical mass/charge chance and Stability before/after each; unchanged.
3. Ordinary Jump, each mobility variant, normal/empowered Jump, Jump+Feather/Burden/both; expire/recast/save-load restores baseline. Check negative native Jump correction in actual engine.
4. Same ledge: baseline, Feather normal/empowered, Slowfall, Slowfall+Feather; Burden must not add damage.
5. Strong→weak, weak→strong, equal recast; no stacking. Valid/invalid target, dead target, reflected/absorbed casts, hostile reaction, dispel, load/cell transition.
6. Verify short RU/EN tooltips and raw/EAW/Load diagnostics; inspect APPLY/EXPIRE logs. Report exact cases before changing UNTESTED to TESTED.
