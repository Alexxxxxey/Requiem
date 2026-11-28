# CHAT HANDOFF

- Commit: uncommitted; base3c597cd.
- Goal/decision: double directed teleport maximum range.
- Implementation/config: aimedTeleport.maxDistance20000→40000units in scripts/Requiem/balance_config.lua; existing resolver reads it. No phase-thickness/cost/safety changes.
- Files: balance_config.lua; docs/CURRENT_WORK.md; CHANGELOG_DEV.md; DESIGN/MYSTICISM.md; this handoff.
- Save compatibility: no migration needed or added.
- Tests: spatial regression suite passes; gameplay UNTESTED.
- Known limits: distant destinations still require loaded usable navmesh and existing safety/reachability checks.
- Open questions: none.
- Next: restart and test a reachable destination beyond the former range.
