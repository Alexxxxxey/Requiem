Morrowind Requiem v0.96z81dd — filtered physical material/model audit

Development-only audit refinement; gameplay metadata is unchanged.

Scope:
- all equipment records originating from Morrowind.esm, Tribunal.esm, Bloodmoon.esm;
- external OAAB/Tamriel Data equipment ONLY when the record is explicitly selected with supported=true in scripts/Requiem/equipment_set_manifest.lua;
- arbitrary dependency equipment in the complete generated equipment_catalog.lua is ignored and cannot be used as a model/material reference candidate;
- technical VFX/projectile helper records are counted in summaries but no longer spam ITEM lines.

The exact active-load-order WeaponRecord/ArmorRecord model is still logged for every unresolved real in-scope item. Exact model + record type is compared only against other in-scope classified equipment; native immutable stats are used as a tie-breaker when the same model is shared by multiple materials.

This build intentionally DOES NOT assign materials yet. It produces a clean review set before physical materials are written back independently of craftable/upgradeable policy.
