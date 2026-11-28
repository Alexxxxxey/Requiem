# CHAT HANDOFF — Unified physical charge knockdown

- **Commit:** no new commit; base `3c597cd`. Unrelated work preserved.
- **Goal:** unify Armor Relentless Onslaught and Block Unstoppable Charge outcome physics, retaining their separate activation/contact/resource systems.
- **Status:** DECIDED / IMPLEMENTED; automated mocked tests pass; runtime **UNTESTED**. No game session was run for this change.

## Decisions and exact formulas

Shared authority: `impact_model.lua`: `chargeMass`, `calculateChargeKnockdown`, `formatChargeBreakdown`. These extend the existing impact model, not a separate stagger/knockdown framework.

Body mass retains the prior Bull Rush approximation:
`body = 75 * clamp(abs(halfExtents.x * halfExtents.y * halfExtents.z) / 55454, 0.45, 6)`.
Bounds come from the same `Actor.getPathfindingAgentBounds`; invalid/missing bounds fall back to reference volume. This is the existing size proxy, not a new exact engine mass API.

`physicalMass = body + rawEquippedArmorWeight`, excluding shields. Attacker and victim use exactly the same resolver. Raw weight is obtained through `armor_weight.getRawWeight` / canonical logical item weight, respecting the project's item definitions without applying EAW multipliers. Only equipped Armor records count, deduplicated by item; weapons, inventory load, capacity and AR never enter this mass.

- Armor rush effective attacker mass = physicalMass (x1).
- Shield rush effective attacker mass = (physicalMass + rawEquippedShieldWeight) *1.25.
- Shield must be an actual Armor.TYPE.Shield in CarriedLeft, not merely a stale Guard state. Its raw weight counts once. Weightless real shields still satisfy the equipment requirement.
- Target physical mass excludes its shield in both cases, following the same body/armor definition.
- `ratio = attackerEffectiveMass / max(1,targetPhysicalMass)`.
- `massChance = clamp(45 * ratio^1.5, 0, 95)` percent.
- `R = clamp(existing calculateImpactResistance(victim).resistance, 0, 1)`.
- `finalChance = clamp(massChance * (1-R), 0, 100)` percent.
- Roll `< finalChance` => KNOCKDOWN; otherwise STAGGER, through existing reaction pipeline.

Shield's pre-existing hard target/attacker **body-size** ratio limit remains (current maximum2.5). Exceeding it forbids knockdown but retains stagger, as before. Armor rush had no such size exclusion and does not gain one. Existing target/contact and native reaction restrictions remain authoritative.

The explicit new charge formula supersedes Shield Charge's old special-knockdown probability including its100%base, minimum chance, soft size multiplier, separate Juggernaut bonus and Sneak Acrobatics multiplier. Those functions and modifiers remain unchanged for ordinary/special melee callers. Both charge probabilities now use the displayed Impact Resistance number once, after the mass curve. Armor coverage/raw mass/training/external-effect contributions to that number remain intact.

The95%mass-curve cap is preserved; shield advantage can tie once both reach the cap. No hidden minimum or +percentage-point shield bonus introduced.

## Implementation / event flow

Armor controller calls the shared resolver, then keeps its existing mass-based Fatigue damage and failed-rush backfire formula. Backfire still follows failed final knockdown rolls, so increased resistance naturally causes more failed rolls; there is no separate backfire rebalance. Removing shield weight from body-rush mass is intentional per the new instruction; all Fatigue coefficients remain unchanged.

Shield controller retains Guard/perk/sprint/momentum/Fatigue/contact/cooldowns and adds a real equipped-shield check. Victim handler uses the same mass resolver in local victim context. Both paths converge on `onBullRushImpact` and the existing `I.Combat.onHit` Fatigue-only reaction route. Failed rolls keep the existing Fatigue floor to avoid accidental zero-Fatigue knockouts. Existing native knockdown failure falls back to stagger. No coordinate impulse/teleport or new animation controller.

Payload includes sourceType (`armorRush` / `shieldCharge`), real attacker/target masses, massRatio, massChance, impactResistance, finalChance, outcome, fatigueDamage. The victim pending data retains these fields; no1/1 placeholders. Logs show body/raw armor/shield/base/effective masses, multiplier, target breakdown, ratio, mass chance, IR, final chance, roll and result. Body log also retains backfire/Fatigue details. No frame logs added.

## Files changed

- `scripts/Requiem/impact_model.lua`: shared mass/chance/breakdown APIs; existing functions unchanged.
- `scripts/Requiem/armor_bull_rush.lua`: reuse helper; enriched payload/debug; remove duplicated mass/chance formula.
- `scripts/Requiem/block_shield_charge.lua`: actual shield requirement; shared-model comment.
- `scripts/Requiem/combat.lua`: Shield victim resolver uses mass+IR and common victim handler; real diagnostics/payload.
- `scripts/Requiem/balance_config.lua`: `perks.block.unstoppableCharge.shieldChargeMassMultiplier=1.25`, TEST / NOT FINAL. Existing curve/body constants remain in Armor bullRush config as shared authority. Remove obsolete armorMassMultiplier (formerly1) because raw armor enters physical mass directly.
- `l10n/Requiem/ru.yaml`, `l10n/Requiem/en.yaml`: both perk descriptions and Stability tooltip clarify mass/resistance and charge protection. No Character Sheet numeric/layout change.
- `tools/test_charge_mass.lua`: actual shared resolver, armor-weight, movement penalty, controller and victim checks with mocked APIs.
- `docs/CURRENT_WORK.md`, `docs/CHANGELOG_DEV.md`, `docs/DESIGN/COMBAT.md`, this handoff.

## Verification / comparison

`tools/test_charge_mass.lua` passed:
- Body75 + armor81.4, shield15, target75+114: body attacker mass156.4, shield base171.4/effective214.25, target189. Same actual target IR: body25.8294% vs shield41.4134%.
- Equal75/75 physical mass: IR0 =>45%; IR40% =>27%. Light/heavy direction,95mass cap,100%resistance=>0, no hidden minimum; shield hard-size gate retained.
- Actual armor-weight EAW multiplier1→.5: EAW96.4→48.2. Existing movement land penalty20%→14.46%. Raw physical mass156.4, charge chance and IR unchanged when changing only EAW. Inventory/AR dummy changes and duplicate equipment cannot change mass.
- Actual body roll/payload and both victim handlers: forced failed roll yields STAGGER, success KNOCKDOWN, real shield mass, Fatigue floor, missing shield rejection. Actual Shield activation still requires perk and real shield.
- Compared all pre-existing impact_model function text with HEAD: unchanged byte-for-byte. Ran prior/current actual Impact Resistance, ordinary normal/power stagger and special-knockdown calculations across multiple targets: identical results. This was a one-off baseline comparison; normal test file does not depend on `/tmp` snapshots.
- All298project/test Lua files parse; RU/EN YAML parses; git diff --check passes.

These are automated checks, **not** gameplay TESTED status. No claim that native stagger/knockdown animations or contact feel were tested in game.

## Save compatibility / scope

No persistent state/schema migration or new script registration. Restart OpenMW to reload Lua. Existing abilities/perks/cooldowns preserved. No Feather/Burden, magic physical-mass/EAW effects, ordinary melee balance, power attack impact, Stunning Charge or Devastating Cleave changes. No equipment weight records changed.

## Known limits / open questions / next step

Body mass retains the existing pathfinding-bounds approximation; this task does not recalibrate creature geometry. Shield multiplier1.25 remains provisional. In-game confirmation of chance/feel and reaction animations is outstanding.

Test the same character/target with body rush vs raised-shield charge; compare IMPACT logs. Repeat against a lighter/heavier target and at fixed mass with different Stability. Change only an EAW reduction and verify movement changes without charge mass/chance changes. Confirm failed rolls still stagger, no-shield activation fails, cooldowns/Fatigue/backfire retain prior behavior and Character Sheet Stability numbers are unchanged. Mark TESTED only after explicit game-test confirmation.

## 2026-09-27 — Charge testing equipment and skills

- User requested a full iron armor set with shield and Armor/Block100. IMPLEMENTED in existing Alteration test bootstrap; runtime UNTESTED.
- chargeTest developer config enables9iron items (cuirass, boots, greaves, helmet, two pauldrons, two gauntlets, shield) and armor/block100. Global starter adds only missing items; no duplicates on reload, no automatic equipment replacement. Player starter uses RequiemLeveling.debugSetSkillBase for canonical skills and waits for the API.
- Existing Alteration spells/skill/Magicka/perk-point setup retained. No automatic perk purchase or new combat fixture. Restart/load a game to receive items and skill setup; no save migration.

## 2026-09-27 — Equal short charge windup

- DECIDED / IMPLEMENTED by explicit user request: both Armor Bull Rush and Block Shield Charge require0.35s momentum. Armor minimumMomentumSeconds changes2.00→0.35; Shield remains0.35. Supersedes previous preservation of distinct windup times.
- Remove exact windup time from RU/EN Armor perk description and its unused localization parameter. Shield description already contains no exact time. Requirements/graph links and all contact/mass/resource rules unchanged. Armor controller reads developer config directly, including diagnostics.
- Files: balance_config.lua, armor_bull_rush.lua, perk_framework_integration.lua, ru.yaml, en.yaml and current/changelog/combat/handoff docs. No new commit, no save migration; restart OpenMW. Static Lua/YAML and diff checks passed; in-game timing UNTESTED. No known new issue or open design question; next step is test both charges with the short windup.

## 2026-09-27 — Short charge windup accepted

- User confirmed “все ок” after the0.35s windup change for both charges and removal of exact timing from perk descriptions. TESTED / user-confirmed for this follow-up; current change accepted.
- This does not establish exhaustive testing of the full mass/resistance, equipment bootstrap or reaction edge-case matrices. Those retain their prior verification status.
- Documentation-only status update; no code/config/design/save changes, no new commit. No new issue or open question reported for windup; no further action required for this follow-up.
