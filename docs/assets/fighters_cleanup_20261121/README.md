# Fighters Guild furnishing correction · 21–22 November 2026

Installed review candidate: remove the added anvil and clear floor coverings,
loose clutter, storage aisles and six bedside approaches. Preserve the agreed
room grid, both2×1 bedrooms and three native flights. The dining table has four
usable seats; its former end place blocked circulation. Reuse the existing
supported Tamriel Data single wooden bed for Hasphat; no external asset is edited.

[Current measured plan](current_plan.png) · [SVG](current_plan.svg) ·
[Exact receipt and installed hashes](receipt.json) · [Original anvil view](before_anvil.png).

TESTED bounded:64 accepted physical results across five isolated cases. Upper
floor14/0, street17/0 and training9/0 remain exact after moving only the three
mess serving-table assembly refs. The final mess is18/0; the whole three-flight
chain is separately6/0 with ACCESS_ALL_DONE. Source/RU/EN, complete loose-prop
support,63 furniture meshes,93 door poses,822 covering-outline samples and
render/collision stair assembly pass. Earlier failures and interrupted walks
remain separate in `native/`; do not treat them as accepted results.

No corrected native screenshots were obtained after the CUA tool timed out.
The plan is not an in-game view. Full sit/sleep/use cycles, normal NPC traffic,
quests, native seam-view art acceptance and full-profile save/reload remain
UNTESTED. The broad installed-source guard still has five pre-existing Eight
Plates tapestry-scale mismatches, exact in the task baseline; focused Fighters
provenance passes. No balance, save schema, migration, external-mod edits,
commit or ZIP.
