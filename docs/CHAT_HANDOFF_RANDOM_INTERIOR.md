# CHAT HANDOFF — Random Teleport indoors

- Commit: base `3c597cd`; changes uncommitted in existing working tree.
- Goal: fix indoor Random Teleport failure and remove its indoor minimum distance.
- Design: no minimum indoors for normal or empowered; exterior distance policy unchanged. Placement safety remains mandatory; normal requires reachability, empowered does not.
- Implementation: interior limits override, bounded empowered shrinking-disk search, ordinary reachable fallback, aggregate SEARCH diagnostics. Shared casting/placement and Directed Teleport unchanged by this fix.
- Important files: scripts/Requiem/random_teleport_player.lua; scripts/Requiem/balance_config.lua; tools/test_spatial_teleport.lua; docs/CURRENT_WORK.md; docs/CHANGELOG_DEV.md; docs/DESIGN/MYSTICISM.md; this handoff.
- Config: interiorMinDistance=0; interiorNearSearchPasses=5; empoweredFallbackRadiusScale=0.5. Existing attempts14/max3200/exterior min1500/fallback300 retained. TEST tuning.
- Save compatibility: no migration or legacy support; no new persisted state.
- Test status: spatial regression suite passes,336Lua files parse. Fixtures verify empowered disconnected point below220units, normal100units indoors, exterior100reject/400fallbackaccept. Gameplay UNTESTED for this change. User confirmed Directed Teleport works before this task.
- Known issues: bounded random sampling cannot guarantee finding every valid point; no valid safe floor still causes a paid failure under existing policy. Exterior shell heuristic limitations unchanged.
- Open questions: none blocking; real interior acceptance pending.
- Next step: restart game and try normal/empowered Random Teleport in the previously failing small interior; inspect SEARCH logs if failures remain.
