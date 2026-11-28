## 2026-11-08 — Independent rest reviews — DECIDED / IMPLEMENTED

The user's approved rest restriction authorizes a second catalog consumer in the
main Lua mod. Optional nested `rest` reviews in manual_reviews.json have their
own policy/sourceFingerprint, independently of general access metadata. Current
scope:548 rest reviews (339 RESTRICTED,209 NATIVE); all64 general access reviews
and1,279 access proposals retain their prior status. A rest-only review does not
promote access/watch permission. A stale rest fingerprint exports UNKNOWN;
unlisted/unreviewed cells retain native rest rules. The CSV exposes both review
statuses. General invitations/rental/quest/subcell legal access remain deferred;
this consumer only admits waiting/sleeping. [Rest design](NPC_AI.md#property-rest-restrictions--2026-11-08).

Rest fields were added to the canonical facts/catalog snapshot, without
refreshing unrelated installed content. A staged current-load-order export
passes validation; four NATIVE rest reviews become stale because their content
changed, while all enforced RESTRICTED fingerprints remain valid. Runtime does
not assert that an offline content review is a live permission test.

## 2026-10-15 — Runtime rows on first lookup

IMPLEMENTED / focused import and real-row lookup models TESTED / native interior
watch gameplay UNTESTED for this change. `property_catalog` loads its generated
rows on the first `lookup` through the normal module cache. Existing exterior/
disabled watch gates therefore avoid retaining interior metadata. The lookup API,
case normalization, reviewed/unknown access, row fields and snapshot behavior
remain unchanged. No catalog content, access policy, watch cadence or save change.
[Recurring-freeze evidence](../KNOWN_ISSUES.md#periodic-gameplay-freeze--2026-10-15).

## 2026-10-06 — Whole-cell watching without access enforcement

The user authorizes lost-visitor checks for reviewed PRIVATE residents, reviewed MIXED home/manor residents and authored owners of reviewed PUBLIC/MIXED shops. The catalog and its access classifications remain unchanged: visiting a shop or Sarethi Manor is not prohibited by watching. Current runtime includes13 reviewed shops; other settlements still need catalog review. No new geometry/subcell marking, crime or faction/rental access rule. This supersedes the PRIVATE-only consumer scope below; see [watch design](PROPERTY_WATCH.md).

## 2026-10-05 — Minimal watch consumer authorized

The newer user request authorizes PROPERTY WATCH to consume only REVIEWED PRIVATE metadata and factual residentNpcIds. The older diagnostic-only restriction below is superseded for this one reaction; other access types stay unenforced. No crime/trespass penalties or quest permissions. See [watch design](PROPERTY_WATCH.md).

# Static interior property catalog — DECIDED / IMPLEMENTED / live lookup partially TESTED

Unit of review is an entire TES3 interior cell. Kind, access policy and presumed building owner are separate fields. Apart from the explicitly authorized watch and rest consumers above, this is a diagnostic/design catalog, never a crime/trespass authority. A family estate's guard room is PRIVATE, not automatically accessible to every Redoran member. MIXED access alone cannot restrict a whole cell; a separate reviewed restPolicy may restrict time skip. Rental, guest, quest and rank permissions and subcell zones are deferred.

## Data workflow

Run `python3 tools/build_property_catalog.py` from the repository root against the active `openmw.cfg`. Optional `--config <flattened-config>` selects another load order. The exporter resolves last data-directory precedence and content ordering, TES3 object overrides, reference master identities, replacement of reference ownership, deletions, moved exterior references and door destinations. It validates binary bounds and fails on unresolved masters, unsupported included configs and missing content. NPC services are extracted from AIDT plus travel destinations. Original game/mod files are read-only.

- `docs/property/generated/interior_facts.json`: raw placed references, NPC metadata, ownership summaries, door links, per-cell content fingerprint and ordered content SHA-256 manifest.
- `tools/property_rules.json`: centralized developer-facing token/heuristic configuration. Training is not a public-business signal. Suggestions use content names, services and beds; they are not confirmed access rules.
- `docs/property/manual_reviews.json`: preserved human-authored decisions, source fingerprint, review basis and notes. Never overwritten by the exporter.
- `docs/property/generated/catalog.json` and `catalog_review.csv`: complete review queue.
- `scripts/Requiem/property_catalog_data.lua`: generated compact runtime data; `property_catalog.lua` provides lookup by lowercased engine cell ID; each authorized consumer uses its own reviewed policy.

A changed cell fingerprint invalidates its review (`STALE_REVIEW`, effective access UNKNOWN) while keeping original manual notes/decisions untouched. A review for a removed cell fails generation so its decision cannot silently disappear. Update the manual entry only after review, including its new fingerprint. Added/unlisted interiors return UNKNOWN. Proposed entries also return effective access UNKNOWN; their suggested access is logged separately. Never auto-promote proposals to REVIEWED. REVIEWED means developer content/design review, not user-approved gameplay or live-tested permission enforcement.

Current export: 1,343 interiors from 10 active TES3 content files; 64 developer reviews (all58 Ald-ruhn cells, five Balmora diagnostic cells and the live-tested Pelagiad merchant interior),1,279 proposals. Ald-ruhn review table: `docs/property/ALDRUHN_REVIEW_RU.md`. Other settlements remain a review queue; this does not claim the whole world is manually classified.

## Runtime validation and limits

Existing PROPERTY DEBUG logs CATALOG beside live ownership and the older HYPOTHESIS. The older heuristic is retained as a comparison, never given priority over the catalog. The log prefix is now `[Requiem:PropertyDebug]`; translated display names are compared with cell.displayName, record IDs with cell.name. No new omwscripts entry is needed for required utility modules; existing global/player registrations stay unchanged. No new save state or migrations.

The user log dated 2026-10-05 22:59–23:02 confirms five automatic entries and ownership scans without read errors; exporting the same content reproduces exact doors/containers/loose-items reference totals for all five. A second user log dated 2026-10-05 23:37–23:38 confirms the new CATALOG line: Manor District PUBLIC and Arobar Entrance, Guard Quarters, Private Quarters and Bedrooms PRIVATE, all REVIEWED. This tests those five runtime lookups only. Manual-command/save reload, failure handling and remaining cells are UNTESTED. The first watcher run did not start because its awareness adapter used neutral victim-local contact; that separate consumer is corrected pending a new gameplay test.

Extraction is content-only: no script-generated objects, deleted/moved save references, live NPC schedules/enabled state, .cel display localization, bed rental globals or quest state evaluated. Furniture recognition is heuristic. The manifest identifies this load order; runtime lookup does not verify plugin hashes and cannot detect changed content without regeneration. Rebuild after installing/updating content. Whole-cell access and assumed building owners are authored design decisions, not claims that engine ownership establishes legal entry.

Focused checks: synthetic plugin override/deletion/master/movement tests, stale review preservation, token rules, generated coverage and five-cell audit; Lua lookup/proposal/unknown behavior and existing PROPERTY DEBUG consumer model; syntax and registrations. Source format: OpenMW 0.51 `components/esm3/loadcell.cpp`, `cellref.cpp`, `loadnpc.cpp`, `aipackage.hpp` in the official repository.

## 2026-10-06 — Pelagiad merchant review

Latest live CATALOG was PROPOSED/UNKNOWN for Pelagiad, Mebestien Ence: Trader, so the reviewed-only watch consumer correctly stayed disabled there. Added reviewed SHOP/MIXED row with owner mebestian ence, matching trader services and content/live owned bed +9 containers +67 loose refs. Separate imperial guard ownership is not shop ownership. Exact cell/NPC spelling difference is retained. Fresh exporter reproduces every raw fact/content hash; only this catalog cell changes. Entry to the public shop remains allowed; no quest/legal permission is inferred. Consumer and newly reviewed behavior game UNTESTED. Six exporter tests, including the live(1door,23containers,119loose) counts and review fingerprint, PASS in stage and actual checkout.
