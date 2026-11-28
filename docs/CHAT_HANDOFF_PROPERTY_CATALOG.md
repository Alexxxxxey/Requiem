# CHAT HANDOFF — Static whole-cell property catalog (2026-10-05, Moscow)

- Commit: none; preserve the shared dirty checkout.
- Goal: export active interiors, keep separate manual whole-cell classification and show it in PROPERTY DEBUG.
- Design: kind/access/building-owner are separate; proposed/unlisted/stale effective access UNKNOWN. PRIVATE/MIXED/FACTION have no gameplay enforcement. Reviewed means developer content/design review; no automatic confirmation. Quest, guest, rank, rentals and subcell zones deferred.
- Implementation: TES3 active-order exporter + content manifest/fingerprints, raw JSON, review CSV, 63 preserved manual entries, generated runtime Lua and diagnostic lookup/logging. All 58 Ald-ruhn cells reviewed; 1,280 remaining proposals of 1,343 total. Five Balmora scans independently match exported category reference totals.
- Files: tools/build_property_catalog.py, tools/property_rules.json, tools/test_property_catalog.{py,lua}; docs/property/{manual_reviews.json,ALDRUHN_REVIEW_RU.md,generated/*}; scripts/Requiem/property_catalog{,_data}.lua and property_debug_global.lua; design/changelog/issues/test guide.
- Config: proposal/furniture/name tokens and minimum name token length 3 in developer-facing tools/property_rules.json. Existing debug enable/delay unchanged; no gameplay balance changes.
- Saves: no persistent state or migration.
- Tests: 5/5 Python tests pass (synthetic load-order/deletion/movement and stale-review cases plus all five live-cell category counts); 2/2 Lua models pass; 3/3 changed/new Lua sources parse; all 167 existing omwscripts registrations resolve. New runtime CATALOG integration UNTESTED. User's prior five-cell ownership/automatic entry scan confirmed via log.
- Known issues: content-only facts, no runtime/hash freshness detection, heuristic beds, unresolved mixed-cell zones and quest permissions. Guest access to PRIVATE manor entrances is future design, not current enforcement.
- Open questions: user review of whole-estate PRIVATE policy and future invitation/quest exceptions, especially Venim rescue.
- Next: inspect Ald-ruhn table and check CATALOG in-game under Skar. Continue settlement-by-settlement review without AI or trespass actions.
