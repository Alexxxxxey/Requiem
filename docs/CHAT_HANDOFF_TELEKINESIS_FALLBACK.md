# CHAT HANDOFF — Telekinesis fallback

- Commit: no new commit; base3c597cd, preserve other dirty work.
- Goal: without Lua Physics Engine, selected item teleports in front of player for manual pickup.
- Design decisions: keep existing physics channel with mod; without item-local physics, one relocation after preparation then release. No inventory insertion or custom physics.
- Implementation: missing-interface handshake carries sequence and target, validates active engaged owner; actor-forward near point with wall ray; global teleport authority validates portable/in-world/same-space/range/nearby destination. Original object, count, owner and rotation preserved. Missing-report flag reset permits repeat casts. Existing preparation and drain untouched; stops after request.
- Important files changed: Requiem.omwscripts; scripts/Requiem/{telekinesis_player.lua,telekinesis_item.lua,telekinesis_global.lua,balance_config.lua}; l10n/Requiem/{en,ru}.yaml; tools/test_telekinesis_fallback.lua; docs/{CURRENT_WORK.md,CHANGELOG_DEV.md,DECISIONS.md,DESIGN/MAGIC.md,this handoff}.
- Balance/config values changed: new fallbackPlacement distance100,height60,wallClearance20,minimumDistance35 (world units, TEST). Existing upkeep and physics tuning unchanged.
- Migration/save compatibility: restart for new global handler; no migration or persistent new state.
- Test status: IMPLEMENTED / gameplay UNTESTED. Actual mocked handlers: stale/duplicate one-shot, wall shorten/reject, global world/range validation, original owner/count, repeated item reports, existing physics route; Lua parse/diff pass.
- Known issues: point is chest-level, no gravity/ground snapping without physics; item remains reachable in world. Large mesh bounds/collision and real first/third person visibility require manual checks. Ordinary pickup handles ownership; fallback does not emulate LuaPhysics property-crime collision attribution.
- Open questions: none blocking. Mysticism perk expansion is outside this fix.
- Recommended next step: restart without Lua Physics Engine, cast at portable item, wait preparation, verify item appears ahead and upkeep/animation stop; pick up, repeat, test wall and both camera modes. With LuaPhysics enabled, verify previous pull/hold remains.
