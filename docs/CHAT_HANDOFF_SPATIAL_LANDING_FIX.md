# CHAT HANDOFF — Exterior continuity / terrain landing

- Commit: no new commit; prior dirty tree preserved.
- Goal: allow outdoor grid crossings and fix remaining ordinary-ground rejections from the ongoing user report.
- Decisions: user's latest instruction overrides same-cell restriction only for exterior destinations in the same world. Loading doors/interior transitions remain forbidden.
- Implementation: removed destination grid restriction in shared safety; global resolves target exterior cell in source worldspace. Vertical nav fit separated from horizontal; floor probes remain authoritative. Footprint support follows floor normal; conservative sphere gets slope-adjusted lift. Source cell/origin race guard unchanged.
- Files: teleport_safety.lua, teleport_local_global.lua, balance_config.lua; RU/EN localization; test_spatial_teleport.lua; CURRENT_WORK, CHANGELOG_DEV, DESIGN/MYSTICISM.md and this handoff.
- Config: localFitVerticalTolerance96 TEST; horizontal12 and support residual18 unchanged. No cost/range changes.
- Save compatibility: no migrations/state changes.
- Tests: log shows5no-local-fit/3unsupported-footprint/2different-cell/1success. Mock adjacent exterior/negative grid/worldspace rejection and slope/nav-height tests pass; existing spatial and63spell presentation suites pass. Gameplay UNTESTED.
- Known limitations: earlier enclosure heuristic/physics validation limitations remain. Real navmesh and slopes require retest; do not claim all misses fixed without a new game log.
- Open questions: none blocking.
- Next: restart and repeat the open-terrain casts, cross exterior boundaries and confirm house-shell rejection/interior behavior.
