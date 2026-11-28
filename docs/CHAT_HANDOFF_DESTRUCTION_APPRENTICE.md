# CHAT HANDOFF — Apprentice Destruction projectiles

- **Commit:** none; the shared working tree contains pre-existing uncommitted work from prior tasks. Do not reset or stage it wholesale.
- **Goal:** add Firebolt, Icy Shard, Lightning Bolt and Lightning Jolt, with no runes.
- **Design decisions:** one Requiem-owned elemental defense outcome per hit; bolts are non-piercing and stop at solid geometry. No SFP/native gameplay damage or external dependency changes. Existing Quick/Prepared/Empowered Destruction policy applies; Jolt duration does not scale with empowerment.
- **Implementation:** `spell_catalog.lua` and `content.lua` register four inert self-marker records. `balance_config.destructionProjectiles` owns all TEST costs, speeds, preparation and payload numbers. `targeted_spells_player.lua` uses the existing release controller's direct path and launches via `elemental_stream_player.emitBolt`; the shared ray/visual owner carries a single payload to `elemental_stream_actor.lua`. That victim script and the current Ward/Mirror owner perform one Ward/Absorption/elemental outcome. `elemental_hit_resolver.resolvePayload` gates Icy Shard's physical component until accepted; `I.Combat.resolvePhysicalSpellComponent` applies the same Armor Rating/capped DR/special layers as Requiem physical attacks. Firebolt refreshes the existing one-target Burning. Jolt holds one snapshot state per caster and target, current-version save/load, 0.25s ticks, expiry/death cleanup, no tick defense rolls. Existing tagged `Combat.onHit` and target resource HUD remain the presentation/attribution route. MWE and RU/EN show Apprentice rank and current mechanics. The starter grants the four catalog spells automatically; the cumulative test library now has 78 unique spells, including three additional non-catalog entries.
- **Important files:** `scripts/Requiem/{balance_config,spell_catalog,content,elemental_stream_player,elemental_stream_actor,elemental_hit_resolver,elemental_stream_visual_global,reflect_channel_global,combat,targeted_spells_player,stream_channel,magic_window_extender_integration}.lua`; `l10n/Requiem/{en,ru}.yaml`; `tools/{test_icewind_prototype,test_wards,test_destruction_apprentice_catalog,test_icy_shard_physical,test_elemental_stream_visual,test_spell_presentation,test_reflection_policy}.lua`; `docs/{DESIGN/DESTRUCTION,DECISIONS,CURRENT_WORK,CHANGELOG_DEV}.md`.
- **Balance/config:** Firebolt 25 Fire + Burning 5/s×3s, cost22, speed3200; Icy Shard 15 Frost Health +15 physical Health +15 Fatigue, cost28, speed3200; Lightning Bolt 25 Shock Health +12.5 Magicka, cost22, speed16000; Jolt 30s of 1 Shock Health/s+2 Magicka/s, cost24, speed16000. Range75ft, preparation0.45s, Jolt tick0.25s, Shock visual tail0.12s. Empowered magnitude×2 and direct cast cost×1.5 after canonical modifiers/round-up. Apprentice mastery cost×0.45 when owned. Everything TEST / NOT FINAL.
- **Migration/save compatibility:** no old-save migration. Jolt saves attacker reference, remaining duration, damage snapshot and tick accumulator for current-version saves; load sanitizes invalid state. In-flight bolts are transient and cleared on load. Burning remains shared/persistent.
- **Test status:** automated LuaJIT model checks passed for all four payloads, first-actor non-piercing collision, elemental resistance/resource sharing, physical armor callback, absorption veto, Fire burn refresh, Jolt snapshot/refresh/save-load/no extra defense rolls, WardPower/Mirror and three Novice stream regressions. Lua syntax and RU/EN YAML parse passed. Real OpenMW gameplay is **UNTESTED**. The stale isolated `tools/test_reflection_policy.lua` fixture now includes the canonical `requiem_spell_absorption` test effect and passes; `tools/test_wards.lua` also exercises the owned Ward/Mirror route.
- **Known issues:** Dispel has no integration point for this owned Jolt state. NPC casting is not provided for these player-owned release spells; inert marker records are not a native damage fallback. Real aggression, kill attribution, impact sound/VFX, first/third-person aim, HUD and final cost behavior remain unconfirmed in game.
- **Open questions:** review provisional costs/range/speeds and whether Jolt should receive a later Dispel integration after gameplay testing.
- **Recommended next step:** start a fresh debug game, use the automatically granted four spells on the existing Dremora lineup, observe first/third-person projectiles and Magic Window, test Ward/Mirror/absorption/armor and Jolt refresh/save-load, then exit and audit `openmw.log`. Mark `TESTED` only after that live run or explicit user confirmation.

## 2026-10-03 aim follow-up

- **Commit:** none; preserve the shared dirty working tree.
- **Goal:** correct the visible first-person Firebolt offset in screenshot018 using the same muzzle/aim route as the working target streams.
- **Design decision:** both spell families use `elemental_projectile_aim.lua`; a real reticle hit is traced over the bolt's full 75ft range, while an empty ray converges at the stream's 25ft distance. A straight projectile from the hand may appear off-centre early in flight even when its impact meets the reticle.
- **Implementation summary:** removed duplicate origin/direction calculations from `stream_channel.lua` and `targeted_spells_player.lua`; shared first/third-person muzzle and wall check; added `destructionProjectiles.aimConvergenceFeet` referencing the stream range. Owned damage/collision/visual model remain unchanged.
- **Important files:** `scripts/Requiem/{elemental_projectile_aim,stream_channel,targeted_spells_player,balance_config}.lua`, `tools/test_elemental_projectile_aim.lua`, `docs/{CHANGELOG_DEV,CURRENT_WORK,DESIGN/DESTRUCTION,CHAT_HANDOFF_DESTRUCTION_APPRENTICE}.md`.
- **Balance/config:** empty-ray convergence 25ft (TEST / NOT FINAL); bolt travel and real-hit trace remain 75ft. No other numeric balance change.
- **Migration/save compatibility:** none required; in-flight bolts are transient and current-version save/load behavior is unchanged.
- **Test status:** focused muzzle/reticle/obstruction geometry test, target-stream regression, owned elemental hit regression and Apprentice catalog test pass in LuaJIT. OpenMW visual/gameplay retest is UNTESTED.
- **Known issues:** screenshot018 establishes a visual offset in the prior build; the adjusted on-screen result needs a new game screenshot. Explicit Dispel cancellation of owned Jolt remains outside this aim fix.
- **Open questions:** whether the new near/far reticle convergence feels correct in both camera modes and for all four Apprentice bolts.
- **Recommended next step:** cast Firebolt at a near and distant stationary target from first person, then check the same four bolts from third person; compare the impact point with the reticle and report any residual miss.

## 2026-10-03 central-flight follow-up — CURRENT, supersedes the hand-aim section above

- **Commit:** none; preserve the existing uncommitted working tree.
- **Goal:** make Apprentice Destruction bolts launch from the native-style centre, fly without a 75ft gameplay limit and look like one visible projectile rather than a small, fast jump.
- **Design decisions:** the new user instruction replaces the interim hand aim and 25ft convergence. Bolts use actor torso centre/rotation as the existing release projectile route does; Novice streams keep their hand route. Owned damage and one-defense-outcome handling remain unchanged.
- **Implementation summary:** `resolveCentered` supplies one origin/direction to both ordinary Requiem release projectiles and owned elemental bolts. `emitBolt` no longer assigns travel `remaining`; it stops at an actor/geometry or the same 72000-unit far-off cleanup used by OpenMW. Bolt VFX position updates each frame; Shock's artificial fast-hit visual tail is removed. The global owner still uses OpenMW's spawn/remove VFX API, which provides no direct move operation.
- **Important files:** `scripts/Requiem/{balance_config,elemental_projectile_aim,targeted_spells_player,elemental_stream_player}.lua`; `tools/{test_elemental_projectile_aim,test_destruction_apprentice_catalog,test_icewind_prototype}.lua`; `docs/{DECISIONS,CHANGELOG_DEV,CURRENT_WORK,DESIGN/DESTRUCTION,CHAT_HANDOFF_DESTRUCTION_APPRENTICE}.md`.
- **Balance/config:** Firebolt speed 1250, Icy Shard 800, Lightning Bolt and Jolt 1000 world units/s; visual scale 1.0; per-frame VFX position interval 0. No 75ft gameplay limit. 72000-unit offscreen housekeeping is engine parity, not combat range. These are TEST / NOT FINAL. Damage, Magicka cost, preparation and empowerment are unchanged.
- **Migration/save compatibility:** no legacy migration; current in-flight owned bolts remain transient and are cleared on load.
- **Test status:** LuaJIT centered launch/release adapter, stream regression, catalog, visual owner, owned collision and no-75ft-flight tests pass; syntax/diff checks pass. OpenMW visual feel and exact alignment remain UNTESTED.
- **Known issues:** world VFX only exposes spawn/remove, so the visual is re-created each frame rather than being one persistent particle emitter. This may still look unlike native flight; inspect in-game before considering a larger Requiem-side visual carrier. Existing Jolt/Dispel limitation remains.
- **Open questions:** whether a full-size, original-speed Firebolt visually matches Fireball, and whether Shock's slower flight is satisfactory.
- **Recommended next step:** compare Firebolt and vanilla Fireball from the same first-person position, then test all four bolts in third person and at long distance; check visible motion, hit point, offscreen cleanup and any flicker in a new OpenMW run.

## 2026-10-04 reticle/speed follow-up — SUPERSEDED speed/visual presentation by newer section below

- **Commit:** none; preserve the existing uncommitted working tree.
- **Goal:** fix the visibly below-crosshair first-person bolt path in screenshots 019–023 and increase projectile speeds, especially Shock.
- **Design decisions:** only the four owned Apprentice bolts use the exact camera-centre ray in first person. They spawn 35 units forward on it after a short obstruction check. Third-person bolts remain actor-centred. Ordinary Requiem release projectiles and Novice streams retain their separate paths. No spell travel cap is added.
- **Implementation summary:** `elemental_projectile_aim.resolveBolt` selects camera-centred first-person or existing actor-centred third-person origin/direction; `targeted_spells_player` calls it only for owned elemental bolts. Test speeds increased; owned collision, damage, defenses, full-size VFX and per-frame visual follow are unchanged.
- **Important files:** `scripts/Requiem/{elemental_projectile_aim,targeted_spells_player,balance_config}.lua`; `tools/{test_elemental_projectile_aim,test_destruction_apprentice_catalog,test_icewind_prototype}.lua`; `docs/{DECISIONS,CHANGELOG_DEV,CURRENT_WORK,DESIGN/DESTRUCTION,CHAT_HANDOFF_DESTRUCTION_APPRENTICE}.md`.
- **Balance/config values:** first-person spawn 35 units ahead on the camera ray; Fire 1600, Frost 1100, Lightning Bolt/Jolt 3200 world units/s. All TEST / NOT FINAL. Damage, Magicka cost, preparation, scale 1.0, no-range transport and distant cleanup unchanged.
- **Migration/save compatibility:** no old-save migration; in-flight bolts are transient and current-version load behavior is unchanged.
- **Test status:** screenshots establish the previous build's aim bug. LuaJIT geometry (including pitched camera), short obstruction, first/third-person release, catalog, owned hit/long flight and stream regressions pass. Corrected OpenMW aim and speed feel are UNTESTED.
- **Known issues:** the moving world VFX still uses spawn/remove each frame; true persistent particles are not implemented. Jolt explicit Dispel integration remains outside this task.
- **Open questions:** whether the full-size Shock VFX remains visually continuous at 3200 units/s and whether third-person actor-centred shots feel aligned enough.
- **Recommended next step:** test Firebolt and Lightning Bolt from first person on a distant stationary target and against open terrain, then test both in third person; compare impact point with the reticle and report any continued offset or flicker.

## 2026-10-04 centred visual and faster flight — SUPERSEDED Frost diagnosis by newer section below

- **Commit:** none; preserve the shared uncommitted working tree.
- **Goal:** address the visibly veering Apprentice projectile in screenshots 024–027 and increase all four bolt speeds as requested.
- **Design decisions:** the hit ray remains straight and unbounded. Fire/Lightning bolt particles use a Requiem-owned, centred variant of the vanilla Destruction NIF; Icy Shard keeps its Frost mesh. Novice streams, SFP and other dependencies remain unchanged/read-only.
- **Implementation summary:** `build_straight_elemental_bolt_vfx.py` creates a hash-checked copy of the vanilla `magic_target_dst.nif`, zeroing its initial/emitted particle velocities and four emitter/particle node translations. `elemental_stream_visual_global.lua` honours per-bolt `boltModel`; Firebolt, Lightning Bolt and Lightning Jolt select the generated Requiem asset while preserving their elemental particle texture override. Only config values change for speed; collision/damage/defenses are unchanged.
- **Important files:** `meshes/requiem/elemental_bolt_straight.nif`; `tools/build_straight_elemental_bolt_vfx.py`, `tools/{test_destruction_apprentice_catalog,test_elemental_stream_visual}.lua`; `scripts/Requiem/{balance_config,elemental_stream_visual_global}.lua`; `docs/{CHANGELOG_DEV,CURRENT_WORK,DECISIONS,DESIGN/DESTRUCTION,CHAT_HANDOFF_DESTRUCTION_APPRENTICE}.md`.
- **Balance/config values:** Firebolt/Icy Shard 3200, Lightning Bolt/Jolt 6400 world units/s, all TEST / NOT FINAL. Cost, damage, preparation, 35-unit first-person spawn, visual scale 1.0 and 72000-unit distant cleanup unchanged.
- **Migration/save compatibility notes:** no old-save migration; in-flight bolts are transient and current-version load behavior is unchanged. No third-party resource was modified.
- **Test status:** LuaJIT catalog, VFX selection, hit/damage, aim and stream regression models pass; OpenMW `niftest` parses the new NIF. Screenshots confirm the previous visible problem only. New in-game presentation and speed remain **UNTESTED**.
- **Known issues:** the world VFX still re-spawns at each projectile position because OpenMW 0.51 exposes spawn/remove, not a persistent VFX position setter. Jolt Dispel integration remains a separate limitation.
- **Open questions:** whether the centred variant stays visually coherent and whether 6400 Shock speed feels appropriate in OpenMW.
- **Recommended next step:** compare all four bolts from first person while stationary and while turning, checking the bright core against the reticle and the actual impact point; then check third-person travel and speed feel.

## 2026-10-04 Icy Shard visual-centre follow-up — SUPERSEDED aim diagnosis by newer section below

- **Commit:** none; preserve the shared uncommitted working tree.
- **Goal:** address the still-misdirected visible bolt after the user accepted the new speed.
- **Design decisions:** retain the accepted Fire/Frost 3200 and Shock 6400 speeds and the existing straight owned hit route. The 01:05 test log contains Icy Shard casts; do not infer element from the screenshot colour. Centre the Frost core in a Requiem-owned copy, and use bounded viewport diagnostics before changing the hit trajectory again. No third-party or vanilla source files are edited.
- **Implementation summary:** a hash-checked builder moves the Frost NIF root by the negated `GeoSphere01` node translation, placing its crystal core at the VFX spawn position. Icy Shard selects `elemental_bolt_frost_centered.nif`; Fire/Shock keep the previous centred particle model. `elemental_stream_player.lua` prints one `AIM` line and up to three early `FLIGHT` lines per owned bolt, including projected viewport coordinates, to identify whether the physical ray or VFX remains offset.
- **Important files:** `meshes/requiem/elemental_bolt_frost_centered.nif`; `tools/build_centered_frost_bolt_vfx.py`; `scripts/Requiem/{balance_config,elemental_stream_player}.lua`; `docs/{CHANGELOG_DEV,CURRENT_WORK,DECISIONS,DESIGN/DESTRUCTION,CHAT_HANDOFF_DESTRUCTION_APPRENTICE}.md`.
- **Balance/config values:** no speed change in this follow-up. `debugFlight=true`, `flightDiagnosticSamples=3` are temporary developer diagnostics; no gameplay balance change. Costs, damage, range policy and VFX scale are unchanged.
- **Migration/save compatibility notes:** no old-save migration. In-flight projectiles remain transient; no persistent state format changed.
- **Test status:** OpenMW `niftest` accepts the Frost copy; focused LuaJIT VFX/catalog/aim/hit tests pass. The user confirmed the previous speed feel, not the new visual alignment. Current correction is gameplay **UNTESTED**.
- **Known issues:** the prior visible offset is still user-observed; the corrected model is not yet visually confirmed. A projection trace is needed to rule out cast-time camera mode/movement before altering the hit ray. Jolt Dispel remains separate.
- **Open questions:** do `AIM` and `FLIGHT` stay near viewport `(0.5,0.5)` when the camera is stationary? Does the centered Frost model now match the actual hit path?
- **Recommended next step:** cast Icy Shard at a stationary landmark in first person without moving the camera, then inspect `AIM`/`FLIGHT` in `openmw.log` and compare the visible crystal and impact with the reticle. No console commands are required.

## 2026-10-04 Prepared Normal aim correction — aim TESTED by user; older audio state superseded below

- **Commit:** none; preserve the shared uncommitted working tree.
- **Goal:** stop standard-key Prepared Normal Apprentice bolts from leaving the first-person reticle while retaining Quick/Empowered behavior and accepted speed.
- **Design decisions:** first-person owned bolts use the rendered camera view matrix for both launch origin and forward direction; third-person remains actor-centred. No range cap or new delivery system. The previous Frost asset correction was insufficient for the cast-mode-specific defect.
- **Implementation summary:** `elemental_projectile_aim.resolveBolt` now inverts `camera.getViewTransform()` and takes the camera-space origin and local `-Z` forward vector from that one transform. This avoids the OpenMW 0.51 `viewportToWorldVector` calculation, which subtracts `camera.getPosition()` from an inverse-view point and can be biased during prepared animation. A mock test reproduces those mismatched origins. At 3456×2168, current log Quick launch projects near (1733,1083) versus Prepared Normal around (1770,1129), and FLIGHT preserves the offset.
- **Important files:** `scripts/Requiem/elemental_projectile_aim.lua`; `tools/test_elemental_projectile_aim.lua`; `tools/test_prepared_animation.lua`; `docs/{CHANGELOG_DEV,CURRENT_WORK,DECISIONS,DESIGN/DESTRUCTION,CHAT_HANDOFF_DESTRUCTION_APPRENTICE}.md`.
- **Balance/config values:** none; user-accepted Fire/Frost 3200 and Shock 6400 speeds remain.
- **Migration/save compatibility notes:** none; owned bolts are transient and no persistent format changed.
- **Test status:** focused aim mismatch, casting animation, VFX and catalog LuaJIT suites pass; `git diff --check` passes. The prepared-animation coverage count was updated from stale 74 to current 78 spells. In-game corrected trajectory is **UNTESTED**.
- **Known issues:** previous Prepared Normal aim error is user-observed; new correction awaits actual OpenMW confirmation. Separate Jolt Dispel limitation remains.
- **Open questions:** whether the view-matrix ray projects at the reticle in both first-person Prepared Normal and Empowered gameplay with all current camera mods.
- **Recommended next step:** cast Icy Shard at one fixed point via Quick, standard-key Prepared Normal and Empowered; compare visual/impact, then inspect `AIM`/`FLIGHT` in `openmw.log`. No console commands required.

## 2026-10-04 Icy Shard and both Shock bolts audio — CURRENT

- **Commit:** none; preserve the shared uncommitted working tree.
- **Goal:** give Icy Shard, Lightning Bolt and Lightning Jolt fitting native casting sounds; the user corrected the initial Jolt omission.
- **Design decisions:** use per-spell overrides in the existing casting audio owner; no new sound system, flight loop or impact change. The user confirms the previous aim correction now flies correctly in game.
- **Implementation summary:** `preparedWindupAudio.soundBySpell` maps Icy Shard→`frost_cast` and both Lightning Bolt/Jolt→`shock cast`; `preparedReleaseAudio.soundBySpell` maps them to `frost_bolt` and `shock bolt`. Controller checks per-spell ID before school default. IDs verified in Morrowind.esm SOUND records and installed WAVs.
- **Important files:** `scripts/Requiem/{balance_config,casting_controller_player}.lua`; `docs/{CHANGELOG_DEV,CURRENT_WORK,DECISIONS,DESIGN/DESTRUCTION,CHAT_HANDOFF_DESTRUCTION_APPRENTICE}.md`.
- **Balance/config values:** no gameplay numbers or speeds changed. Sound IDs only.
- **Migration/save compatibility notes:** none; no persistent state format change.
- **Test status:** previous aim alignment user-confirmed TESTED in game. New audio setup passes focused code checks; sound choice is gameplay **UNTESTED**.
- **Known issues:** native Frost and Shock cues may need listening/volume adjustment in game. Other Apprentice bolt combat behavior and Jolt Dispel remain separately unverified/limited.
- **Open questions:** whether the native cues sound right with the 0.45s preparation and on release at normal play volume.
- **Recommended next step:** cast Icy Shard, Lightning Bolt and Lightning Jolt through Quick and Prepared Normal, then decide whether to keep the native cues or adjust their volume/selection.
