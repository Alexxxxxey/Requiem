# CHAT HANDOFF — Exterior enclosure refinement

- Commit: no new commit; previous working tree preserved.
- Goal: restore practical teleport usability while retaining exterior house-shell rejection.
- Design decisions: replace blanket open-sky restriction with roof AND almost complete horizontal enclosure; user reported previous guard too strict.
- Implementation: bidirectional physical/render roof ray above head at centre; if covered, eight chest-height horizontal probes. At least7 blocked means enclosed-exterior. No footprint-edge sky rays. Open bridge/porch/canopy eligible again. Other physical/path rules unchanged.
- Files: scripts/Requiem/teleport_safety.lua, balance_config.lua; tools/test_spatial_teleport.lua; docs/DESIGN/MYSTICISM.md, CURRENT_WORK.md, CHANGELOG_DEV.md and this handoff.
- Balance/config: exteriorEnclosureRadius=1200; exteriorEnclosureBlockedDirections=7 of8; existing exteriorSkyProbeHeight8192. TEST values, no spell-cost/range changes.
- Migration/save compatibility: no migrations or state changes.
- Tests: current user log confirms repeated covered-exterior and also independent no-local-fit/obstructed/too-close; shell rejected, roof-only/open canopy/uneven ground/rooftop/interior accepted in fixtures; spatial suite/336Lua syntax/diff pass. Gameplay UNTESTED.
- Known issues: enclosure heuristic cannot prove mesh containment; incomplete/open shells may pass, covered tightly enclosed outdoor spaces may fail. Other logged rejection types remain valid/current checks, not assumed fixed.
- Open questions: none blocking.
- Next step: restart; retry previously rejected ordinary destinations and house-shell repro; inspect new enclosed-exterior vs other failure reasons if needed.
