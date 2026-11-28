# CHAT HANDOFF — Resource prices — 2026-10-12

- Commit: none; preserve shared dirty checkout/unrelated work.
- Goal: install the resource price grid approved after Requiem6.0.2 comparison.
- Design decisions: base prices from the accepted proposal; all silver/gold
  variants equal. Glass100 is direct-use material, adam50/125 our own tier,
  coal5 geological coal with charcoal price reference. Scrap20/cog100 unchanged.
- Implementation: seventeen central crafting.resourceValues scalars resolve
  through crafting_records into22 native IDs. Main-only narrow override:
  thirteen ingot MISC value fields, nine raw INGR source copies/value fields.
  Source records/weights/names/models/icons/effects/flags/world refs unchanged.
  RU/EN inherit main; append Bloodmoon to source masters without renumbering.
- Important files: scripts/Requiem/balance_config.lua; Requiem.omwaddon;
  tools/build_resource_prices.py, test_resource_prices.py,
  resource_price_verification.json, ore_placement_verification.json;
  docs/DESIGN/CRAFTING.md, MINING.md, DECISIONS.md, KNOWN_ISSUES.md,
  CHANGELOG_DEV.md, DEVELOPMENT.md.
- Balance/config: ironore2/ingot7, steel20, silver25/50, gold100/200,
  orich20/45, adam50/125, ebony60/150, dwarfingot30, glass100, stal200, coal5.
  Recipes/yields unchanged: iron4→7, silver50→50, gold200→200, orich40→45,
  adam100→125, ebony120→150, steel12→20, scrap20→30, cog100→150.
- Saves: current-version native save/load required; no old-save migration.
  Stable IDs and all88CELL/197vein reference bytes preserved. Full restart needed.
- Test status: twelve focused independent builder fixtures PASS, including exact
  native field offsets, variants, preservation, malformed inputs/master layout,
  current-source failures, locale conflicts and idempotence. Lua syntax, native
  loader and independent thirteen-price-only +nine-source-copy byte audits PASS.
  Native full RU24-record snapshot before/after private save/load and EN
  startup24-record snapshot PASS:22 target prices +scrap/cog controls correct,
  every non-value public field equal to baseline. No price-test script or chance
  override. Preserve concurrent staff prototype config/docs; later staff-only
  parameters merged after native checks, identical resource table and
  native bytes verified. Merchant GUI/quotes untested. Test engines closed.
- Known issues: actual inventory/crafting/merchant visual quotes untested;
  buy/sell multipliers are retained. Earlier LuaPhysics dependency error remains
  separate; external code unchanged. No new resource implementation blocker.
- Open questions: none for approved prices; broader economy tuning later.
- Recommended next step: full restart, inspect resource values/variant parity
  and resource-processing menu. Mining remains accepted complete. See
  [price table](DESIGN/CRAFTING.md#resource-prices--2026-10-12).
