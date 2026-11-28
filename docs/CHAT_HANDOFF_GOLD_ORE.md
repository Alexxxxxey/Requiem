# CHAT HANDOFF — Gold caves — 2026-10-12

- Commit: none; shared dirty checkout, unrelated changes preserved.
- Goal: make several already-authored caves gold-bearing.
- Design decisions: replace all7 silver veins in Mannammu3, Nallit2, Mallapi2
  with gold. One material per dungeon; nearby fixed hostile guardians with clear
  sight. No new placements; original natural deposits and Tribunal policy stay.
- Implementation: source-record02/03 variant swap using existing TD gold veins.
  Exactly equal visible/collision geometry permits unchanged wall positions,
  rotations and scales. Preserve stable native IDs/ownership/other records.
  Extend authored builder material/strict guarded policy to gold and refresh
  canonical tables, model-profile hashes and three schematic maps.
- Important files: Requiem.omwaddon; tools/build_ore_placement.py,
  test_ore_placement.py, ore_placements.json, ore_placement_refs.json,
  ore_placement_verification.json; docs/DESIGN/ORE_PLACEMENT_PLAN.csv,
  ORE_CANDIDATE_AUDIT.csv, ORE_PLACEMENT_VEINS.csv, ORE_PLACEMENT_MAPS.md,
  CRAFTING.md, MINING.md; docs/DECISIONS.md, KNOWN_ISSUES.md, CHANGELOG_DEV.md;
  docs/assets/ore_placement/{mannammu,nallit,mallapi}.png;
  ORE_PLACEMENT_TEST_RU.txt. No external file or user config change.
- Balance/config: no numeric runtime change. Counts197 veins/88 dungeons,
  silver46/gold7; six raw per vein means gold42 total, silver276, overall1182.
  Gold uses existing raw t_ingmine_oregold_01 and3% gem pool. Prices/recipes,
  gem weights, exhaustion, other190 references and fixtures are unchanged.
- Saves: current-version save/load required; stable references preserved.
  No older silver-instance migration, reset or refill. Use current/new test state.
- Test status: nineteen meaningful builder fixtures, native esmtool loader,
  winning resource/geometry equality and exact seven-native-NAME-only binary
  preservation PASS. Actual loaded gold geometry7/7 PASS; source IDs, native
  orientation, dry floor, walking navmesh, reach and guard eye-to-stance sight.
  Native gold inventory0→1/save-load1/continued2 and two exact received-item
  messages PASS without replay or forced bonus chance. Synthetic hits used real
  equipped pick/stance and physics contact. Other190 refs retain previous
  geometry evidence and are byte-unchanged; they were not rerun this task.
  Physical pickaxe animation and actual visual/combat gameplay untested.
- Known issues: earlier LuaPhysics dependency startup error remains separate;
  external files untouched. Gameplay difficulty/appearance require user review.
- Open questions: none blocking; prices and recipe use can be balanced later.
- Recommended next step: fully restart; `coc "Mannammu"`, `coc "Nallit"`,
  `coc "Mallapi"`; mine gold and check exact received-item message/save-load.
  [Full plan](DESIGN/ORE_PLACEMENT_PLAN.csv),
  [coordinates/maps](DESIGN/ORE_PLACEMENT_MAPS.md),
  [pending checks](KNOWN_ISSUES.md).
