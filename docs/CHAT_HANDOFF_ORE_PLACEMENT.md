# CHAT HANDOFF — Fixed ore placement — 2026-10-12

- Commit: no commit created; previous HEAD `3c597cd`. The shared checkout has
  substantial prior/concurrent changes. Do not reset or roll back the mining chat.
- Goal: complete fixed ore placement beyond the initial 30 caves, in the main
  Requiem addon, ready for the user's complete gameplay review.
- Design decisions: 88 selected dungeons / 197 veins; exactly one main material
  per dungeon; weak enemies do not justify expensive ore; high-tier positions
  use approved fixed hostile guards and natural dry walls. Preserve connected
  groups with original deposits. New adamantium is Tribunal-only. Unowned new
  natural veins are intentional. Some caves intentionally empty; full filter
  dispositions completed. Five own cave exceptions correct decorative false
  negatives without editing Sun’s Dusk. Gold, new diamonds and gem bonuses deferred.
- Implementation: additive native CELL/FRMR refs only in main; no separate addon,
  new config entry, runtime placement generator, localization duplicate or copied
  external asset. Stable local authored IDs; sidecar tracks only owned refs.
  Required MAST entries append Morrowind.esm, Tribunal.esm and Tamriel_Data.esm;
  existing master indices/native record bodies are preserved. Correct native
  Rx(-rx)*Ry(-ry)*Rz(-rz) scene rotation and actual loaded-reference validation
  prevent buried ore. Dry-floor and close-stance issues were repaired before release.
- Important files: Requiem.omwaddon; tools/build_ore_placement.py,
  tools/test_ore_placement.py, tools/ore_placements.json,
  tools/ore_placement_refs.json, tools/ore_placement_verification.json;
  docs/DESIGN/ORE_PLACEMENT_PLAN.csv, ORE_CANDIDATE_AUDIT.csv,
  ORE_PLACEMENT_VEINS.csv; docs/DESIGN/CRAFTING.md, MINING.md;
  docs/KNOWN_ISSUES.md, CHANGELOG_DEV.md; ORE_PLACEMENT_TEST_RU.txt;
  tools/package_manifest.json and docs/README.md.
- Balance/config: NO runtime numeric changes, prices or recipe changes. Counts:
  iron66, coal28, silver53, orichalcum40, glass6, ebony4. Existing mining
  2 accepted contacts / 1 raw, 12 contacts / 6 raw, permanent exhaustion gives
  1,182 maximum new raw units. No new perk, skill/XP or bonus gem table.
- Saves: native refs have stable IDs; current mining owns per-instance progress
  and permanent exhaustion. No old-save migration. New placement does not reset
  or refill other veins/fixtures. Use new/current test state after full restart.
- Tests: focused meaningful native builder fixtures, actual OpenMW native loader,
  all 197 actual CELL refs (position/Euler/front, floor/dry navmesh stance,
  physical aim and <=150 contact reach), exact count/guard/material audits,
  stable rebuild, original byte/source preservation. Machine-readable final
  scope and evidence are in tools/ore_placement_verification.json. Geometry does
  not establish actual player's mining contact, native sound or combat balance.
- Known issues: full walking routes/visual composition, actual pickaxe animation
  with/without Impact Effects, Graphical Herbalism depletion, mining progression
  save/load and real guard difficulty require gameplay checks. The mining chat's
  independent pending checks remain in KNOWN_ISSUES. No known remaining invalid
  native placement or missing source dependency. Complete configured startup
  reproduces a preexisting LuaPhysics destructible onInit error also seen with
  the unmodified live addon; external code was not edited. Catalog/marker,
  activation and native-reference current save/load integration pass despite it.
- Open questions: later material/economy balancing, optional gem payouts, possible
  ownership policy for future industrial mines; no answer required for this release.
- Recommended next step: full restart, follow ORE_PLACEMENT_TEST_RU.txt, use the
  complete coc/coordinate tables and report dungeon + vein ID for adjustments.
  Update authored JSON when editing placed refs, then rebuild main with
  `python3 tools/build_ore_placement.py --merge-main --append-masters --check`
  for verification; omit --check only when intentionally regenerating owned refs.

Sources under the ChatGPT mirror remain read-only. Canonical installed code is
`/Users/aleksey/Code/Requiem/Requiem`. Other chat owns the mining runtime,
Impact Effects observer, debug ebony/coal fixtures and starter pick. This task
preserves that implementation and records world placement separately.
