# CHAT HANDOFF — novice Destruction streams

- Commit: base HEAD `3c597cd`; changes uncommitted. Repository contains substantial prior work; do not reset unrelated changes.
- Goal: implement Firesparks / Огненные искры, Icewind / Ледяной ветер, Lightning Sparks / Искры молний as symmetric novice concentration streams.
- Status: IMPLEMENTED / UNTESTED in game. Automated checks PASS; not gameplay TESTED.

## Design decisions

Use existing casting_controller_player → channel_animation_player → RequiemDetectChannel maintained provider. No additional input/resource/channel owner. Quick and Ready→Attack use the same normal-strength concentration after preparation; empowerment disabled. Existing preparation animation profile is boundWeapon/eqcastr. Release, selection change, zero Magicka, death and provider interruption stop emission and cancel outstanding SFP segments. Native movement remains available; Fighting/use are blocked during the channel and restored on exit.

Shared stream_channel handles paid-time emission and successful-hit XP; destruction_stream_global launches installed SFP piercing projectiles. No Requiem collision engine, damage application or actor hit-set. Native fire/frost/shock effects deliver instant health damage, without secondary effects. SFP owns resistance and incoming-magic behavior. Unlimited actor piercing uses omitted pierceLimit and pierceRepeatHits=false; world geometry stops segments. Installed SFP keeps its own per-step safety limit.

Finite straight stream_path uses SFP motionPathVersion1 to cap travel distance: the default projectile ray looks ahead twice its frame movement. This adapter supplies positions only; SFP retains collision and damage. SFP files/assets were not modified. Missing supported SFP cancels the channel with existing unavailable-projectile feedback.

## Implementation and important files

- scripts/Requiem/balance_config.lua: shared destructionStreams config and three channel profiles.
- scripts/Requiem/spell_catalog.lua: Novice Destruction entries; automatic cumulative starter now74 spells.
- scripts/Requiem/content.lua: three inert public selectors and three internal native elemental damage records.
- scripts/Requiem/detect_channel_player.lua: generic stream hooks, preview DPS, cleanup and save/reset integration.
- scripts/Requiem/stream_channel.lua: emission timing, controls, hit-confirmed XP.
- scripts/Requiem/destruction_stream_global.lua: SFP sessions, emission, cancellation and save/load projectile cleanup.
- scripts/Requiem/stream_path.lua: finite straight motionPath adapter.
- Requiem.omwscripts: global backend registration.
- scripts/Requiem/magic_window_extender_integration.lua: mechanics DPS parameter.
- l10n/Requiem/{ru,en}.yaml: names, descriptions, shared mechanics and Destruction school label.
- tools/test_destruction_streams.lua: new implementation/registration/path/SFP loop checks.
- tools/test_levitation.lua, test_detection_channel.lua, test_prepared_animation.lua, test_spell_presentation.lua: stream mocks/routes and cumulative counts.
- docs/DESIGN/DESTRUCTION.md: detailed design, SFP audit, test matrix and limitations.
- docs/DESIGN/CASTING_ANIMATIONS.md, docs/CURRENT_WORK.md, docs/CHANGELOG_DEV.md: current implementation documented.

## Balance/config — TEST / NOT FINAL

All three:20 Health DPS,10 base Magicka/s,25ft,.10s interval (2damage per segment),.35s preparation,1600units/s projectile speed,.25visual scale. Existing22.1units/ft conversion gives552.5units. Origin height ratio.85; spawnOffset0; lifetime grace.05s; cancellation bookkeeping grace1s; hit logging off. SFP collision radius12 is an upstream constant, not controlled by visual scale.

Actual drain = existing magic_cost_rules.getChannelCost(selectorSpellId,10).cost × paid dt; canonical Intelligence, mastery and shared cost modifiers apply. No upfront spell charge. One existing noise pulse per activation. Existing Destruction Spellcast_Success XP is awarded once on confirmed actor hit per channel, never each frame or for empty air.

## Save compatibility

No legacy migrations/imports added. Current save tracks outstanding projectile IDs for cancellation on load; local saved Fighting state is restored. An active channel does not resume automatically after loading.

## Tests

PASS: test_destruction_streams, test_levitation, test_detection_channel, test_prepared_animation, test_spell_presentation, test_knock;363 Lua files parse; git diff --check.

Stream test exercises actual provider and backend with engine mocks:50segments/5s at30/60/144FPS;100nominal damage before defenses; modified upkeep; one noise/XP; release/death/zero cleanup; actual LOAD records; finite range. Installed SFP piercing loop is executed with mock rays for A→B→C and A→wall→B, including repeated-hit suppression. This is not an in-game scene/resistance test.

## Known issues / open questions

Gameplay visuals, aiming, native resistance totals, terrain collision and save/load cancellation remain UNTESTED. Origin uses actor bbox/rotation rather than a hand bone; check FP/TP appearance. SFP motionPath's own substep cap can shorten travel on a long frame stall. Event-based cancellation follows engine event scheduling; verify no visible trailing damage after release. No new Destruction perks, NPC AI, potions, scrolls or assets were introduced; prior disabled Dremora fixture remains disabled.

## Recommended next step

In OpenMW test all three starter spells via Quick and Ready→Attack: preparation, hold, release, depleted Magicka; three actors in line; actor behind wall/door/rock and just outside25ft; five-second damage against appropriate elemental resistances; FP/TP visuals and save/load during active stream. Inspect Requiem:DestructionStream START/STOP logs; enable debugHits only when diagnosing collisions. Record actual results before marking TESTED.
