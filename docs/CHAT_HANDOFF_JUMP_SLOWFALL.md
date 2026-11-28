# CHAT HANDOFF — Slowfall + Jump

## Commit / goal / status

No new commit; base `3c597cd`. Existing unrelated working-tree changes preserved.
Implement only two player Alteration spells. IMPLEMENTED; automated mocked checks pass; **runtime UNTESTED**. No game session was run for this task.

## Design decisions

- `requiem_alt_slowfall`: Novice, concentration, Quick yes (weapon stance allowed), Empowered no. Emergency activation uses the existing immediate channel start and shared animation windup/hold/release. No upfront payment, duration or separate flight controls. Owned native `slowfall` magnitude10; never Levitate.
- `requiem_alt_jump`: Apprentice, ordinary prepared release, Quick yes, Empowered yes through `requiem.alteration.empowered_casting`. One pending charge, not a timed multiple-jump buff. New cast replaces; expires after15 unpaused simulation seconds, no refund. Menus pause its clock. Changing the selected spell retains the charge so the player can select Slowfall.
- Multipliers mean **ballistic height**, not vertical velocity: `t=clamp((baseAlteration-25)/75,0,1)`, `H=1.5+t`. Skill25/50/75/100 =>1.5/1.8333/2.1667/2.5. Empowered `He=1+(H-1)*1.5` =>1.75/2.25/2.75/3.25. The velocity target is `sqrt(H)` times the native jump impulse. These interpretations resolve the request's illustrative multiplier/bonus ambiguity without an extreme squared height increase.
- This is explicit spell-specific base-Alteration scaling. Native Acrobatics, fatigue, running and encumbrance are read only to invert the engine's existing jump formula, not to introduce a new global skill bonus.

## Architecture / implementation

Slowfall reuses RequiemDetectChannel catalog-profile routing, RequiemCastingController ownership, RequiemChannelAnimation, casting VFX, one-shot start audio, spell noise once on activation and existing fractional channel-cost API. No combat detector/rate. Release/depletion/selection/death/cannot-move/animation interruption/load/inactive use existing cleanup and remove only the owned magnitude. Weapon use input is suppressed by the existing active-channel controller; movement remains native. Current concentration spells award no XP; Slowfall follows that policy.

Jump adds a small generic `ability-direct` release executor selected by profile `releaseInterface`. Existing prepared Quick/Ready/Empowered paths reserve/commit Magicka, play presentation and suppress native/OSSC release. RequiemJumpCharge stores one multiplier/remaining lifetime. While grounded and ordinary jump controls are available, it supplies only an owned native Jump magnitude. It never sets jump input, position, velocity or movement locks. It clears the modifier while airborne/swimming/levitating/overloaded/disabled, retaining the unspent charge.

Charge consumption observes the engine's `Acrobatics_Jump` SkillProgression event (distinct from `Acrobatics_Fall`). Script is registered after leveling because handlers run in reverse order; it observes before retired-skill XP suppression without changing that suppression or granting XP. An armed flag survives an intervening airborne update until confirmation. No consumption on walking/falling/menu/input alone. Cast calls existing Spellcast_Success once and noise once; consumption grants neither. Input noise skips ability-direct profiles to prevent a second pulse.

Native magnitude inversion: engine `v=(B*K+g)/3`, where B includes native Acrobatics terms and external Jump magnitude*64; K includes native encumbrance/run/fatigue factors. Add `(sqrt(H)-1)*(B*K+g)/(64*K)`. At K<=0 add nothing; native limitations remain authoritative. Fatigue maximum uses installed API `base+modifier`. Recalculate the adapter for current native conditions, but snapshot Alteration/empowerment at cast. Native upward impulse/gravity/collisions/air control remain authoritative. No Jump fall protection or Levitate/Slowfall granted.

## Fall damage integration

Existing fall_damage.lua is distance-based, not velocity-based, and native engine damage is disabled. Ordinary falls keep the same formula and perk/racial multipliers. During actual airborne descent with native Slowfall, collect Z displacement over0.10s, estimate downward speed v, then cap stored effective fall height to `v²/(2*g)`. Landing still uses the same `(effectiveDrop-safeDistance)*damagePerUnit` resolver. No automatic Slowfall immunity, no velocity/position writes, no second damage resolver. Ground-contact frames never supply a false low-speed sample. Activation on landing does not erase old damage; a still-fast descent can hurt. After release, further drop adds danger from the retained effective height. The pending Requiem Jump modifier is excluded from existing Jump safe-distance credit; unrelated Jump sources retain existing behavior.

Limits: Z/time is an observed average, not an exposed collision impulse. Very late Slowfall with less than a full airborne sample remains conservative and can hurt. Actual native jump event delivery, relative height/distance, animations with weapons and landing tolerances require in-game validation. No claim of exact physics telemetry or exhaustive runtime success.

## Balance / config (TEST / NOT FINAL)

- Slowfall upkeep2/s, magnitude10. No combat multiplier or grace.
- Jump base cost30, preparation0.30s; charge15s; skill25..100; height1.5..2.5; empowered bonus multiplier1.5.
- Empowered Magicka uses existing shared multiplier1.5.
- Slowfall gross drain = `2 * matching mastery * Intelligence * armor * BattleMage * other modifiers * dt`, using unrounded finalCostRaw. Novice mastery alone =>0.9/s.
- Jump uses existing one-shot cost/rounding and reservation flow. Apprentice mastery alone: raw13.5, ordinary final14, empowered21 (existing final cost multiplied by1.5 and rounded). No separate cost model.
- fallDamage.gravityUnits =8.96*69.99125109 (native engine unit conversion, not new physics); slowfallSampleSeconds=.10 test sampling window. Existing safeDistance400, damagePerUnit.07 and other-source Jump credit unchanged.

## Important files changed in this task

- `Requiem.omwscripts`
- `scripts/Requiem/balance_config.lua`
- `scripts/Requiem/spell_catalog.lua`
- `scripts/Requiem/content.lua`
- `scripts/Requiem/casting_controller_player.lua`
- `scripts/Requiem/detect_channel_player.lua`
- `scripts/Requiem/jump_charge_rules.lua` (new)
- `scripts/Requiem/jump_charge_player.lua` (new)
- `scripts/Requiem/fall_damage.lua`
- `scripts/Requiem/spell_noise_player.lua`
- `scripts/Requiem/magic_window_extender_integration.lua`
- `l10n/Requiem/ru.yaml`, `l10n/Requiem/en.yaml`
- `tools/test_jump_slowfall.lua` (new), `tools/test_levitation.lua`, `tools/test_knock.lua`
- `docs/CURRENT_WORK.md`, `docs/CHANGELOG_DEV.md`, `docs/DESIGN/MAGIC.md`, `docs/DESIGN/MOVEMENT.md`, this handoff.

Existing catalog-driven Alteration bootstrap automatically grants11 spells (armor3, Knock3, Levitation, Water Breathing, Water Walking, Slowfall, Jump), preserving Alteration100, +1000Max Magicka/refill and8test perk points. No old fixtures restored.

## Migration / scope

Restart OpenMW for LOAD selectors and new player script. No migration command required. Pending Jump charge intentionally does not persist across load/inactivity/death; its owned modifier is saved for exact cleanup on load, preserving external sources. No potion/scroll/ingredient/item/vanilla NPC spell record or third-party mod changes. The shared fall resolver can recognize any existing native Slowfall source, without editing its source record.

## Verification performed

- `tools/test_jump_slowfall.lua`: scaling/clamps and native inverse math; actual charge runtime with mocked API; replacement, timeout, pause, walking off ledge, event consumption including delayed notification, second jump, blocked movement, death/load/inactive, foreign-source preservation, single cast XP/noise; actual generic release payment/reservation/rejection.
- Same suite executes actual fall resolver: ordinary damage unchanged, slow landing, fast descent despite active Slowfall, too-late activation, early release, pending Jump no protection, simulated Jump→Slowfall landing. This pair test supplies Z/ground/engine events, not native game physics.
- `tools/test_levitation.lua`: actual Slowfall Quick channel with weapon stance at144/60/30FPS, fractional upkeep, noise once, release/zero/selection cleanup, inert LOAD selector and both new MWE tooltips without vanilla duration. Existing channel regressions pass.
- `tools/test_knock.lua`: actual new LOAD records/costs, eleven-spell bootstrap, actual common cost API for both ranks, duplicate input noise suppression; existing Knock regressions pass.
- Flight compatibility, Mage Armor duration and VFX regression suites pass.297Lua files parse; RU/EN YAML parses with Ruby Psych; git diff --check passes.
- Runtime status remains UNTESTED. No tests changed that status to TESTED.

## Manual next step / open questions

1. Restart; confirm both names/ranks/tooltips and11-spell starter set. Jump Ready/Quick normal and perk-enabled hold/release; one animation authority, no second OSSC cast.
2. Cast Jump, move/open menu/walk off ledge: charge remains until timeout. Recast replaces. Press jump while overloaded/paralyzed/controls blocked: no forced jump or consumption. Clear restriction, jump: exactly one CONSUME; second jump ordinary.
3. Compare height at Alteration25/50/75/100 and normal/empowered. Confirm no lingering Jump magnitude and charge cleanup across load/death.
4. Fall without Slowfall: existing damage. Fall with weapon, hold Quick Slowfall: downward motion slows but never rises/hovers; magicka drains; release/zero/selection/other channel ends effect and restores ordinary descent.
5. Jump→real jump→select Slowfall→Quick during descent→land→release. Check charge CONSUME, Slowfall START/STOP/spent, Fall log. Test early release and very late activation separately; no stale full-height damage after established slow descent.
6. Open questions: is10 magnitude a useful descent rate; is the0.10s conservative damage sample responsive enough; is height-based1.5..2.5/empowered3.25 desirable in actual terrain? All test balance remains adjustable.

## Engine reference sources

Installed Lua docs/stock SkillProgression were inspected. Upstream source is reference, not claimed exact installed revision:
- [Native jump formula](https://github.com/OpenMW/openmw/blob/master/apps/openmw/mwclass/npc.cpp)
- [Engine actual jump notification / Slowfall factor](https://github.com/OpenMW/openmw/blob/master/apps/openmw/mwphysics/physicssystem.cpp)
- [Slowfall affects negative inertia; native gravity/collisions](https://github.com/OpenMW/openmw/blob/master/apps/openmw/mwphysics/movementsolver.cpp)
- [Gravity/unit constants](https://github.com/OpenMW/openmw/blob/master/components/misc/constants.hpp)
- [Fatigue term](https://github.com/OpenMW/openmw/blob/master/apps/openmw/mwmechanics/creaturestats.cpp)

## 2026-09-27 — Jump / Slowfall accepted

- User confirmed “все ок” after implementation and the requested game check. Current Jump / Slowfall implementation accepted: TESTED / user-confirmed for the reported gameplay check.
- This is not confirmation that every case in the manual matrix was exercised. Detailed boundary, movement-lock, late-activation and save/load cases retain their prior verification status unless separately confirmed.
- Documentation-only status update; no code, design, save or balance changes. All provisional values remain TEST / NOT FINAL. No new blocker reported.
