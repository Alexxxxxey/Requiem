# CHAT HANDOFF — Hidden intervention markers

- Commit: no new commit; existing working tree preserved.
- Goal: fix both interventions reporting no valid destination.
- Design decisions: keep canonical networks/spatial ordering; generated content-reference index bridges OpenMW's hidden-marker enumeration API. No handwritten destination coordinates/database.
- Implementation: source-confirmed getAll hides markers but registers their pointers. Generate filename/RefNum/cell hints from active TES3 content; load cells and resolve live references via FormId. Capture current coordinates/names. Diagnostics indexed/resolved/invalid; skip missing content and deleted references.
- Files: scripts/Requiem/intervention_destinations.lua; new intervention_reference_index.lua; new tools/build_intervention_index.py; tools/test_mysticism_teleport.lua; DESIGN/MYSTICISM.md, CURRENT_WORK.md, CHANGELOG_DEV.md and this handoff.
- Balance/config changes: none;14 marker identities generated from10 active TES3 files.
- Migration/save compatibility: none. Rebuild index when adding/changing plugins with new/moved marker placements. No plugin record mutations.
- Test status: user log diagnoses count0; mocked hidden-marker regression and teleport suite pass;331Lua syntax and diff check pass. Gameplay fix UNTESTED.
- Known issues: runtime cannot enumerate arbitrary new hidden markers; generated index must match content installation. Existing spell rank/cost limitations unchanged.
- Open questions: none for this fix.
- Next step: restart game; cast both interventions in normal/empowered modes. Inspect MARKERS and CANDIDATES logs and verify actual arrival/selection.
- Engine evidence: OpenMW revision f4bec41444214a7903bebd178389ca22ca13f646, apps/openmw/mwlua/cellbindings.cpp getAll visitor; types/types.cpp getLiveCellRefType. Downloaded read-only for diagnosis; local API docs confirm core.getFormId/world.getObjectByFormId.
