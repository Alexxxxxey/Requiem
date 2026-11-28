# CHAT HANDOFF — Burden aimed animation and projectile

Date: 2026-09-27. IMPLEMENTED / in-game UNTESTED.

Latest actor-oriented follow-up below supersedes historical crosshair-aim descriptions.

## Commit

No new commit; base `3c597cd`. Preserve the existing dirty working tree. Supersedes instant ray-hit delivery for Burden described in CHAT_HANDOFF_FEATHER_BURDEN.md.

## Goal / decisions

User reports Burden displays the locked-door/container prompt, asks for the same aimed animation as Knock, and a travelling spell bolt toward the crosshair like original Morrowind.

- Burden now uses `animationProfile='boundWeapon'`, exactly the existing Knock profile; preparation.30s and shared Quick/Empowered controller unchanged.
- General profile opt-in `delivery='projectile'` on existing targeted-direct executor. Only Burden currently opts in; Knock remains direct and Feather self-targeted.
- No target is required to fire. Camera ray determines aim point only; the projectile's later collision determines the actual target. Wall/empty/dead target/expired flight = MISS, no locked-door prompt or XP.
- Reuse installed Spell Framework Plus `I.MagExp.launchSpell` and `MagExp_ProjectileCollision/Expired`, already used by Reflect. Do not write new projectile physics, modify external SFP, or invoke a second native/OSSC cast.
- One hidden inert visual transport record `requiem_alt_burden_projectile` with one zero-duration, zero-magnitude custom visual effect. Not given to player; not an empowered duplicate or second gameplay spell. SFP must never launch the two-payload public record or it would apply normal and empowered together.
- On tracked collision, invoke existing mobility application once with the stored normal/empowered selection. Existing native expiry, stacking, absorption/reflection and success-confirmed XP remain. The *inert carrier* is unreflectable; real Burden payload retains native defense flags. This does not introduce a visible reflected return bolt for native payload reflection.

## Implementation

- `scripts/Requiem/projectile_delivery.lua` (new): track SFP projectile ID → original release, dispatch one hit, silently complete misses/expiry, pause-aware timeout, clear transient associations on load. Logs LAUNCH/HIT/MISS/LAUNCH_FAILED.
- `scripts/Requiem/targeted_spells_player.lua`: aim from torso toward crosshair ray hit/far point, no instant victim selection. Capture aim at release; fallback forward when camera obstruction is behind caster. Per-profile invalid-target message replaces Knock hint for Burden. Existing token duplicate/XP/noise ownership retained.
- `scripts/Requiem/targeted_spells_global.lua`: dispatch delivery by profile; feed actual collision through existing effect executor, omit duplicate hit VFX because SFP owns impact presentation.
- `scripts/Requiem/content.lua`: profile-driven inert transport record creation; native Burden/Feather effects still unused.
- `scripts/Requiem/balance_config.lua`: aimed animation, projectile profile and central transport parameters.
- `l10n/Requiem/ru.yaml`, `en.yaml`: living-target message and explicit SFP launch-unavailable message. Knock's existing localized prompt unchanged.
- `tools/test_projectile_delivery.lua` (new), `tools/test_knock.lua`: delivery/record regression coverage.
- Docs updated: CURRENT_WORK, CHANGELOG_DEV, DESIGN/MAGIC, prior Feather/Burden handoff, this handoff.

SFP launch uses `isFree=true` because the controller already paid; SFP grants no launch XP. `castSound=''` and `muteCastVfx=true` suppress duplicate launch presentation while leaving flight/hit audio to SFP. No animation API is invoked. Carrier is non-piercing/non-bouncing with area0. Momentum/direction/collision/presentation are SFP-owned. Gameplay target effect is added only after collision; XP follows existing asynchronous native confirmation.

## Config / balance

No change to cost30, duration20s, normal/empowered load40/60 or jump.75/.55. Preparation stays.30s and shared empowered cost×1.5.

New `magicCasting.projectiles` TEST transport values: aimRange10000 world units, maxLifetime8s, spawnOffset0 (do not skip walls at muzzle), originHeightRatio.70 of actor bounding height, originFallbackHeight96units, completionGrace1s. Origin is caster torso, not third-person camera. Latest speed adjustment: Burden profile projectileSpeedMultiplier=1.5 scales only its LOAD visual carrier speed. SFP still applies native GMST/race settings, producing1.5×previous automatic speed for normal and empowered casts. Future profiled spells may reuse this delivery.

## Save compatibility

Restart OpenMW for the new LOAD carrier. No migration commands, no potion/scroll changes. In-flight ownership is intentionally transient across loading; restored inert carriers cannot deliver stale payloads. Already-applied timed Burden persists by its existing native save behavior. Existing starter still13public Alteration spells.

## Evidence / tests

Before changes, openmw.log showed normal Burden applications to `farusea salas` at17:59:08 and `junal_lei` at17:59:22, magnitude40/~20s; NPC movement reported Load40, land−12%, Fatigue7/s. Other rays hit empty space/containers/scenery and returned INVALID_TARGET, explaining the incorrect Knock hint. This verifies only those old normal-effect observations, not the new delivery.

Automated tests passed (mock engine/SFP, NOT an in-game test):

- Real client/global routes: no target needed, no instant payload, normal/empowered delivered once at collision, different/moving victim selected by collision, duplicate/foreign events ignored.
- Caster-origin/crosshair aim convergence, behind-caster camera obstruction fallback, walls/misses, expiry, pause, load cleanup and unavailable-SFP path.
- Same profile as Knock, one noise, confirmed-success XP, launch marked already-paid, cast audio/VFX suppressed and no duplicate impact VFX.
- LOAD internal carrier inert and hidden; public bootstrap stays13; Feather/Knock behavior and cost/XP regressions.
- Mobility, Jump/Slowfall and concentration regression suites; Lua/YAML parsing and whitespace check.

Inspected installed SFP source and README at `/Users/aleksey/Downloads/Spell Framework Plus/`: actual launch parameters, inert carrier collision events, no launch animation, `isFree` payment/XP gate, explicit empty castSound and muteCastVfx. These external files were read only.

## Known issues / open questions

- New visuals, first/third-person trajectory, sound, real collision timing and SFP settings still require game testing: UNTESTED.
- SFP must be enabled; unavailable/refused launch reports an explicit failure, with no fallback to instant hit. Existing controller pays before dispatch; failed external launch does not currently refund the cast.
- SFP's existing swimming restriction can reject Target spells; no global SFP settings were changed.
- Existing custom Burden ResistMagicka limitation is unchanged; see prior handoff. No new balance question or unrelated design change.

## Recommended next step

Restart. Compare Burden's preparation with Knock; fire into empty space, at a wall, then at an NPC who moves during flight. Verify visible bolt originates from caster, tracks initial aim (no homing), hits first obstacle, applies Burden only on actor contact, normal40/empowered60, no door hint, no extra launch animation/sound or Magicka charge. Repeat first and third person. Inspect `[Requiem:Projectile]` LAUNCH/HIT/MISS and `[Requiem:Burden] APPLY` order. Do not mark TESTED until gameplay is confirmed.

## CHAT HANDOFF — speed follow-up, 2026-09-27

- Commit: no new commit; base3c597cd.
- Goal: Burden bolt1.5×faster.
- Decision: per-spell multiplier relative to native automatic speed, normal/empowered equal.
- Implementation: LOAD visual carrier speed = template.speed × profile.projectileSpeedMultiplier; default1.
- Files: balance_config.lua, content.lua, CURRENT_WORK, CHANGELOG_DEV, DESIGN/MAGIC, this handoff.
- Config: Burden projectileSpeedMultiplier=1.5, TEST / NOT FINAL; other balance unchanged. Same8s lifetime means longer maximum travel distance.
- Save compatibility: restart for LOAD refresh; no migration.
- Tests: existing LOAD/Knock/bootstrap regression,303Lua syntax and diff pass; game UNTESTED.
- Known issues: previous SFP/custom resistance limitations unchanged; none new identified.
- Open questions: gameplay tuning after testing.
- Next step: restart and compare normal/empowered Burden flight speed.

## 2026-09-27 — Burden actor-oriented projectile launch

- DECIDED / IMPLEMENTED; game UNTESTED. Latest user instruction supersedes crosshair convergence: projectile direction is actor rotation × local forward (0,1,0), including pitch/yaw, sampled at release. Free third-person camera orbit no longer changes firing direction. No aim ray or asynchronous aim delay for projectile delivery; Knock's direct targeting remains unchanged.
- Native OpenMW launchMagicBolt uses actor pitch/yaw and torso height, not a hand bone. Shared projectile originHeightRatio changes .70→.75 (native TorsoHeight); Lua render bounding height approximates engine physics rendering extents, so exact native origin parity is not claimed. Fallback96 and offset0 retained; obsolete aimRange10000 removed. Burden speed multiplier1.5, preparation, payment, collision ownership and single animation remain unchanged.
- Code: targeted_spells_player.lua, balance_config.lua; tests: test_projectile_delivery.lua. Mock client/global delivery tests cover actor direction with vertical component, opposite camera direction, no projectile aim ray, origin height, normal/empowered impact and existing ownership/resource guards. Knock/LOAD/bootstrap regression and303Lua parse checks pass. No in-game test or new TESTED status.
- No new commit (base3c597cd), no save migration. Restart OpenMW; test first/third person, camera facing character, and upward/downward shots. Existing SFP/custom resistance limits remain. No potion/scroll/external-mod changes.
- Sources: [native projectile manager](https://raw.githubusercontent.com/OpenMW/openmw/master/apps/openmw/mwworld/projectilemanager.cpp), [actor Lua rotation binding](https://raw.githubusercontent.com/OpenMW/openmw/master/apps/openmw/mwlua/objectbindings.cpp), [TorsoHeight](https://raw.githubusercontent.com/OpenMW/openmw/master/components/misc/constants.hpp).

### CHAT HANDOFF — current launch follow-up

- Commit: no new commit; base3c597cd.
- Goal: native-style actor-facing Burden launch independent of orbit camera.
- Design: actor rotation owns pitch/yaw; native-style .75 torso origin using approximate Lua bounds, not a hand attachment.
- Implementation/files: targeted_spells_player.lua removes projectile aim ray; balance_config.lua updates origin/removes aim range; test_projectile_delivery.lua verifies camera independence. CURRENT_WORK, CHANGELOG_DEV, DESIGN/MAGIC and this handoff updated.
- Config: originHeightRatio .70→.75; aimRange removed; speed1.5 unchanged.
- Migration: none; restart scripts/OpenMW, existing saves supported.
- Tests: delivery and Knock regression,303Lua parse passed; gameplay UNTESTED.
- Known issues: exact physics rendering extents not exposed by used Lua API; torso-origin approximation and previous SFP/resistance limitations remain.
- Open questions: visual acceptance after gameplay test.
- Next: orbit camera in front of character, cast forward/up/down in both camera modes; verify no backward shot or extra cast.
