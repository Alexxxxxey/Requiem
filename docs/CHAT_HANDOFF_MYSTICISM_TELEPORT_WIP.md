Current implementation supersedes this historical investigation: see CHAT_HANDOFF_MYSTICISM_TELEPORT.md.

# CHAT HANDOFF — Teleport Empowerment (DEFERRED)

Superseded current status: user requested Mysticism perks first; see CHAT_HANDOFF_MYSTICISM_PERKS.md. New base tree now exists. Future teleport empowerment must require requiem.mysticism.empowered_casting. Additional intervention_rules.lua and teleport_destination.lua are unconnected WIP. Incomplete live profiles/metadata/startup grants removed;59 implemented spells retained. Historical notes below describe earlier investigation.

- Commit: no new commit; base3c597cd; previous working tree changes retained.
- Goal: implement attached request1512e70c-ad8c-4917-b8ce-ff51499a9313: Mark/Recall three slots and separate ALMSIVI/Divine nearest-three choices through existing Empowered Cast.
- Design decisions: user specifies three slots, ordinary Mark cannot increase count, normal Recall active only, empowered Recall chooses occupied slot; no extra spell variants. Legacy migration is explicitly OUT OF SCOPE per user decision2026-09-27; initialize empty slots.
- Implementation summary: investigated existing same-cell teleports and native API. Added unconnected pure mark_slots module and tests; no new spell or menu live yet.
- Important files changed: scripts/Requiem/mark_slots.lua; tools/test_mark_slots.lua; docs/CURRENT_WORK.md; docs/CHANGELOG_DEV.md; this file.
- Balance/config values changed: none. Three-slot limit is a fixed requested design invariant.
- Migration/save compatibility notes: user explicitly says never implement old-save compatibility at this development stage. Canonical rule in DECISIONS.md and AGENTS.md. Do not import native Mark or ask again. Persist/restore marks created by the current system normally. Removed the unused legacy import helper.
- Test status: pure rule tests pass including detached serialization roundtrip; engine save/load, migration, Intervention, UI, cost/noise/XP integration NOT implemented/tested.
- Known issues: native single-Mark readback unavailable but no longer needed; canonical intervention resolver uses cell-grid spiral and interior BFS, not Euclidean distance. No Mysticism perk tree currently exists; task explicitly excludes creating one. Determine appropriate empowerment access within existing controller without inventing a tree.
- Open questions: no migration question remains; rank/access details not specified by original task.
- Recommended next step: continue teleport implementation without migration without redoing previous59spell preparation work. Reuse existing controller ability-direct interface and cost reservations; preserve teleport restrictions. Verify source against installed OpenMW revision f4bec414 before implementing canonical destination ranking. Full user request is attached text; reread details when integrating.
