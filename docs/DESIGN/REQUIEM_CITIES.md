# Requiem Cities

## Requiem Cities Lite

2026-12-03 · DECIDED / IMPLEMENTED. Further work on the full Balmora overhaul is deferred. The active optional edition starts with the [north-road guar yard](#balmora-north-guar-yard), Velas Oran and his furnished cottage, a herd guar and the [purchasable pack guar](#velas-orans-pack-guar). The yard uses the original placements and terrain grading. The shared settlement planner loads only the keeper’s schedule for this edition. The full edition and its tools remain available in the repository.

Use one Cities edition per game. Add `optional/requiem_cities_lite` to OpenMW after the Requiem data directory. Enable `Requiem_Cities_Lite.omwaddon` after Morrowind, Tribunal, Tamriel Data and OAAB Data. For Russian, add `Requiem_Cities_Lite_RU.omwaddon` immediately after the world addon. Both languages use `Requiem_Cities_Lite.omwscripts` after Requiem. Start a fresh game when switching from full Cities. To find Velas, follow the north road below the Balmora temple terrace. Ask him about the pack guar. After purchase, activation opens the packs, F gives the aimed wait/follow order and H whistles by default.

TESTED in a fresh Russian OpenMW 0.51 session with full Cities disabled. The two animals and keeper resolved in the yard. The schedule selected Velas’s own cottage bed at 23:00. Setting the native sale flag delivered the animal and exposed its Russian pack controls in follow mode. Binary checks cover the 31 exterior and 13 interior placements, terrain, RU/EN sale branches and Russian cell translation. Lua regressions cover the original town routes, keeper schedule, cargo, whistle, orders and current save state. [Remaining gameplay checks](../KNOWN_ISSUES.md#cities-lite-guar-gameplay)

Build the native files with `python3 tools/build_requiem_cities_lite.py`. The current package includes the Lite world files, script manifest, keeper bindings, both localizations, whistle sound and five animation files.

### Personal enchanting tables

2026-12-03 · DECIDED / IMPLEMENTED. Each of the [15 paid enchanters](CRAFTING.md#paid-enchanters--2026-11-12) has a working surface for personal enchanting. Six use existing tables. Nine have separate tables, including Galbedir, whose original desk holds quest items. In Ald-ruhn’s Mages Guild, Tanar’s long Redoran table takes the place of the forge, anvil, fire and tools. Candles light one end, with a quill and inkwell at the other. Folms has a Common wooden table against the wall in Caldera’s guild, leaving the dining table for meals. Hlendrisa’s table stands level at the edge of the rug. The OAAB enchanting mat identifies the usable surface. The new tables also accept activation on the furniture itself. In Seleth’s house, the table and mat use the vanilla Strong1_Complete script, matching Hlendrisa’s availability from Stronghold stage 2. Elbert Nermarc’s workshop in Mournhold requires Tribunal.esm.

At the table the common personal menu uses the character’s own Enchant skill, perks, known effects, item and soul. Selecting the enchanting service during dialogue opens a commission with the current speaker’s repertoire, soul limit, access conditions and service fee. RU and EN use the same placements and menu handlers. [Placement source](../../tools/requiem_cities_lite_enchanters.py).

TESTED in Russian OpenMW 0.51. At all 15 shops a ray from a standing approach hit the mat, activation opened personal enchanting, and the menu remained open until the test closed it. At Galbedir, entering the enchanting service from dialogue opened paid mode with Galbedir as the provider. Both parts of Seleth’s station followed the stronghold stage. Two OpenMW views per room and render-mesh checks covered tabletop support, the feet of the nine added tables and nearby furnishings. [Per-shop results and build hash](../assets/requiem_cities_lite/enchanting_tables.json).

[Ald-ruhn before and after](../assets/requiem_cities_lite/workshop_review/ald-ruhn-before-after.jpg) · [Workshops 1–5](../assets/requiem_cities_lite/workshop_review/workshops-1.jpg) · [Workshops 6–10](../assets/requiem_cities_lite/workshop_review/workshops-2.jpg) · [Workshops 11–15](../assets/requiem_cities_lite/workshop_review/workshops-3.jpg).

## Original Requiem Cities (deferred)

DECIDED / IMPLEMENTED. Requiem Cities owns optional authored changes to Vvardenfell settlements. The native world plugin, its Russian translation and its residents' schedule bindings live in `optional/requiem_cities`. The shared Requiem planner supplies package priorities, movement, doors and furniture. It reads the Cities bindings when the world plugin is active. A new home for an existing resident can be assigned in the same town data hook. Original settlement exports continue to describe the base game.

## Interior stairs and circulation

2026-11-18 — DECIDED review sequence, explicitly requested by the user: first
finish the visual arrangement and provide an installed candidate/screenshots;
let the user manually review the rest. Run detailed passage, furniture-use and
NPC-traffic checks last. Do not hold each visual iteration for exhaustive
walking. The strict complete-stair acceptance below remains required at that
final stage when architecture changes; pending checks must stay UNTESTED.


2026-11-22 — Fighters-specific review sequence: the user's new request to
check everything carefully authorizes detailed fixture approaches and the
complete physical stair chain now. Keep native appearance, full furniture-use
cycles and ordinary NPC traffic separately labelled when not exercised.

2026-11-15 — DECIDED strict staircase acceptance after the Council Club report.
A supported centreline and a successful walk do not certify the architecture.
Check the complete assembly across every served storey whenever any flight or
floor changes: both approaches, floor openings, full-width landings/headroom,
unused side ports, walls, ceiling, corner posts and beam ends. Inspect rendered
front faces independently of collision surfaces. View joins from above, below
and the sides; walk all flights up and down with normal collisions in the
installed cell. Preserve screenshots of reported defects and the correction,
bind native evidence to the built artifact, and state untested actor/traffic
variants explicitly. Do not carry a study's walking result forward as full
structural acceptance of a replacement. This rule applies to future stairs too.

2026-11-15 — IMPLEMENTED the world-wide read-only extension:1340 interiors
inventoried;1051 addressed in47 settlements/camps/forts/estates and29 outlying
groups,861 with probes. Includes Mournhold pseudo-exteriors, Solstheim and
conditional colony stages. Composite shells and chained door registration are
explicitly approximate. Twenty-two cells have comparable entrance-rise
discrepancies over64 units. TESTED18 model fixtures, source hashes,68 dense
resamplings and unchanged Balmora metrics.117 unresolved and83 incomplete
cells retain reasons; no automatic layout/facade changes. Full window and
apartment-overlap coverage, live quest state and native acceptance UNTESTED.
[Complete index,76 reports and44 calculated sheets](../audits/MORROWIND_BUILDING_FIT.md).

2026-11-27 — IMPLEMENTED a fresh read-only comparison of42 original Balmora
interiors/69 street doors (Morrowind.esm/BSA only) and43 active interiors/66
doors. TESTED all addresses at64- and32-unit spacing and seven geometry fixtures.
The dense survey leaves3 original and4 active addresses without sampled signals;
the other39 in each survey are REVIEW, not39 confirmed broken buildings.
Current six refitted buildings all retain some diagnostic signal: guilds and
outfitter have systematic side protrusions; Eight Plates and Lucky Lockup have
local height questions; Council Club has a lower-wing/terrain fit question.
Guild floor spans also exceed the complete shell spans in one axis at the
door-aligned orientation. Earlier furniture/stair walking results do not certify
exterior fit. Native exterior/interior acceptance remains UNTESTED. No layouts,
facades, dependencies or design decisions changed.
[Current measurements and limits](../audits/BALMORA_BUILDINGS.md#повторная-сверка-оригинала-и-наших-переделок--2026-11-27).
[Schematic guild footprint overlay](../assets/requiem_cities/balmora_building_fit_20261127/guild-overlap.png)
explains the horizontal size mismatch using the measured bounds, with red
outside portions and both buildings at one scale. Rectangles are bounds, not
detailed wall/floor coverage; the diagram adds no native acceptance claim.

2026-11-27 — root-cause review: the exterior fit requirement remains unmet,
not withdrawn. Early smaller-plan fit evidence was not repeated as an enforced
whole-building acceptance gate after the full4×3 interiors. Both current shell
hashes match the15 November audit, which already marked both guilds REVIEW.
Later furniture/stair results did not resolve that warning. Current generators
verify facade/stair details but do not require complete interior containment
under one agreed exterior/interior registration. This is an unresolved
implementation/verification gap, not a decision to permit the mismatch.
[History and independent size check](../audits/BALMORA_BUILDINGS.md#почему-несовпадение-гильдий-осталось-после-переделки).

2026-11-15 — IMPLEMENTED a read-only fit audit of the active Balmora profile:
43 interiors,66 exterior doors,12 content files and111 resolved meshes.
TESTED seven independent geometry fixtures and a32-unit resampling of four
large candidates. KNOWN ISSUE: Hlaalo/Nerano Manors and Hlaalu Council Manor
have exterior upper entries about256 units above the lower doors, versus512
inside. Other contour/roof warnings remain REVIEW under approximate door
registration;11 addresses have no sampled warning, not full acceptance.
Windows, shared-house overlap and native visual/walking acceptance remain
UNTESTED. No layout/facade or dependency changed in this audit.
[Measurements, diagrams and confidence limits](../audits/BALMORA_BUILDINGS.md#сверка-действующей-сборки--2026-11-15).

DECIDED for new and reworked interiors. Place complete stock staircase records at their native scale, as in the Balmora guilds. Reserve the whole stair tile and its landings when laying out the storeys. Keep public routes wide enough for people to pass one another. Place doors off the landing or common hall and check the walk to them in game.

2026-11-15 — DECIDED clarification of that existing rule after the user's
correction: draw each complete staircase module as occupying its entire
256 ×256 bay, including its built-in turns/landings. Do not shrink the drawn
flight and treat the resulting margins as room for an extra connector or
landing. Adjacent full modules can meet only through compatible native ports
at matching elevations. An independent landing requires its own complete
bay and an explicitly revised plan. The withdrawn Council Club drawing reserved
two complete bays A1–A2 for the return. The installed source-based revision
uses the original full E1 stair module; small-flight/inserted-strip diagrams
remain invalid.

Draw a modular floor plan before editing the interior. On each wing show the 256 × 256 Hlaalu squares in that wing’s own orientation and mark which edges can meet another block. Draw a bend as a single piece and distinguish a stock connection from a proposed one. For unusual shapes, inspect a comparable existing interior model first. Prefer the complete model where it fits. A custom connecting piece must match the floor, walls and ends of the original ceiling beams. A peripheral addition with a clear purpose, such as the Mages Guild window bay, can extend a full room while preserving its modular joins.

Size enclosed rooms in whole Hlaalu modules along all three local axes. Lay the wall and doorway sections on the boundaries of the floor squares, including in rotated wings. Measure height between modular floor levels; the actual clearance follows the stock ceiling and timber. When a room needs more space, extend the building by complete bays. An angled connector may join wings along complete modular edges. The room partitions, stair flight, floor opening and landing bays use the same local grid origin throughout the storeys they serve. When the exterior gains or loses a bay, revise the interior scheme on the new footprint before using it as a construction plan. A drawing of an older installed interior is labelled as a record of that version.

Keep the floors and private rooms of a small building in one interior cell wherever practical. Use ordinary hinged doors within it. Compare stair openings, flights and landings with the exterior at each elevation. On the furnished layout, reserve a standing place on both sides of each door and the full swing of its leaf. Check in OpenMW by walking up, opening the door through normal activation, crossing and returning with furniture in place.

2026-11-15 — DECIDED: a modest underground cellar annex may extend beyond the
upper building footprint. Keep its purpose and outline explicit, use complete
native bays, and check burial rather than enlarging the above-ground facade.
For the Council Club the final revision restores the original main D–F/1–3
grid, with stock INSIDE D1 (nine bays including stock), and the original upper
2 ×2/stair assembly. It supersedes the earlier3 ×3 plus separate stockroom
proposal. The exterior outline stays. Retain structural walls/supports and
check surrounding terrain/foundations; the exception does not waive native
stairs, shared grids or circulation checks.

## Exterior Hlaalu corners

See also the current [Council Club bar proposal](#balmora-council-club--bar-proposal--2026-11-15).

DECIDED / IMPLEMENTED (2026-11-14). On reworked Hlaalu buildings, convex 90-degree house corners carry the original timber trim. Use the native ten-unit setback on each wall, giving a diagonal strip about 14 units wide. Continue it through the wall and foundation bands, meeting their cornices. The plaster bends and window bays follow their own curved outlines. Both the dimensions and texture direction come from the original exterior kit.

TESTED in OpenMW at ten street and courtyard viewpoints. The Eight Plates has two trimmed right-angle corners, the Lucky Lockup has four, and both guilds retain four each. The guilds’ inserted storey continues the timber’s original lengthwise UV gradient through the second and third floors. Clagius’s outfitter uses stock house 27, whose four corner strips were inspected. Exported geometry checks cover every new strip at four elevations and all 32 repaired triangles per guild. [Current corners](../assets/requiem_cities/balmora_hlaalu_corner_trims.jpg) · [Guild timber before and after](../assets/requiem_cities/balmora_guilds_corner_texture.jpg).

## Balmora Council Club — bar proposal · 2026-11-15

DECIDED / IMPLEMENTED in the enabled Cities addon: restore the original entrance
floor and main hall D–F/1–3, move stock D0→D1, remove the complete bedroom/side-
ramp wing, and keep all six residents. The upper large table is removed by a
subsequent explicit instruction; retained storage is unstacked. The current
implementation and acceptance limits are below. Earlier studies and receipts
in this section are historical and do not certify the current revision.

Source clarification from the subsequent lore question: the original game has
two named Council Clubs. Ald-ruhn has one private bed owned by Darvam Hlaren
(0x009f66), no rental flag or publican rental script; Darvam belongs to the
Thieves Guild. Balmora has two Banor-owned beds:0x00def6 has the rental flag,
while0x00deeb has none. Banor's greeting explicitly offers lodging; his bed
response sends the renter right and describes the left room as occupied by
a guest. `Pub_Balmora_Council` implements that rental. All six Balmora NPCs
are Camonna Tong members. These are source-record facts, not new gameplay tests.

The [Guide to Ald'ruhn](https://resdayn.sevenseacat.net/books/bk_guide_to_ald_ruhn)
calls the Council Club a cornerclub and separately locates the Redoran Council
House under Skar. The name does not establish government use or a universal
Camonna Tong affiliation. Inference: local drinking/social/business venue,
with optional lodging. Dirty Muriel's has no beds; the Black Shalk rents one.
Consequently the proposed removal is an intentional redesign of Balmora's
existing inn function, not a restoration of a universally nonresidential club.
The precise historical meaning of the name's “Council” remains unestablished.
[Record IDs, bed ownership and sources](../assets/requiem_cities/council_club_lore_20261115.json).

Read-only original-plan comparison,2026-11-15: records from Morrowind.esm
and meshes strictly from Morrowind.bsa, excluding loose/current mod resources.
The original entrance floor is2 ×2; the main room below uses a3 ×3 grid,
with a separate one-bay stock alcove. A side corner and two native half-rise
ramps lead to the bedroom junction and two two-bay rooms. Floor labels0/−256/
−512 normalize the source5/−251/−507 datum. All three views use a common source
grid A–F/0–4, independent of the new design's labels. Furniture footprints use
original reference rotations/scales; six original NPC positions and two beds
are retained. Walls are near-vertical mesh sections80 above each floor, not a
new authored layout. Source geometry/data extraction checked; no native walk
or game changes were made at that comparison stage. The later implementation
below supersedes the then-approved3 ×3 +1 ×1 target.
[Original plan geometry and provenance](../assets/requiem_cities/balmora_council_club_original_plan.json).

### Current source-based replacement · 2026-11-15

DECIDED / IMPLEMENTED after explicit approval: original entrance2 ×2, original
main D–F/1–3 (nine bays INCLUDING D1 stock), original full `in_hlaalu_room_stairsl`
at E1, and original source floor datums5/−251. Remove D0, C1–C4 and the complete
bedroom wing; no−507 bedroom floor or new−512 cellar remains. Reuse D0's native
closed hall-end at D1 and the existing D2 doorway/frame. Move its ordinary leaf
to the new doorway, removing the rental-door base/script. Preserve the original
street and interior load portals, incoming arrival and return destination.
All surviving unedited architecture, rails, beams, furnishings and reference
rotations/scales are exact source records, without the study's added enclosure.

All six NPC identities, inventories, services and Sovor's key survive. Five
residents regain their original positions; Madrale moves to(520,360,−250) in
the main hall. Keep stationary idle, suppressed old Cities schedules and an
empty obsolete pathgrid; new routes remain explicitly DEFERRED. Rental stays
disabled in both languages.

Subsequent DECIDED / IMPLEMENTED user revisions: no containers or bags stacked
on one another; unremarkable containers may be removed. The upper round table,
three chairs, candle and eight supported tableware refs are removed; the
existing bench and wall decoration remain. Stock details below supersede the
initial five-container preservation receipt.

#### Bought ready food and drink supplies · 2026-11-16

DECIDED: the club is a small drinking bar which buys ready-to-eat food. No food
is cooked on site; a kitchen, hearth, chimney and raw-ingredient preparation
area are unnecessary. Store dry prepared food and drinks. This does not change
food/alcohol mechanics, NPC merchant inventories or services.

IMPLEMENTED: remove the non-quest equipment chest0x51117. Keep seven source
container reference identities, retaining ownership/locks/traps/scales. D1
holds two separate floor crates (quest brandy0xdf30 unchanged, ordinary drinks
0xdf31), a drink barrel0xdf29 and two separate food sacks0xdf2c/0xdf2d. The
sacks hold bread `ingred_bread_01` and scrib jerky `ingred_scrib_jerky_01`, both
existing cooked/prepared foods in the Requiem nutrient mapping. No raw food
or generic ingredient list remains in these supplies. The personal special-
loot basket0xdf2b moves behind the counter at(165,190,−215.749); the cash chest
0x5c477 stays on its source bar shelf. The other seven original container refs
remain deleted; no contents from the removed equipment chest are redistributed.

The owned crate and two sack CONT records clone native meshes/container fields
and have RU/EN names. The ordinary crate and repurposed barrel use the original
`barrel_01_drinks` contents (five `random_drinks_01` entries); each food bag
reuses the original bag's count of three, selecting an existing prepared food.
These are copied source quantities, not new adjustable balance constants.
No source base record or external mod is edited; the quest crate still holds
its original five brandy bottles and preserves its quest-facing refnum.

TESTED both rebuilds, retained ref metadata/quest stock/six NPCs, exact custom
container contents/localisation/models, native parsing, no changed unrelated
records, visible stock/wall/furniture intersections (including ACTI counters),
separate floor support/footprints,52-unit entry standing space,14 floor probes
and31 expected stock-door swing poses. The existing Eight Plates placement
consumer and Cities source regression pass after adding owned CONT lookup to
the common geometry reader. New stock appearance and actual reach/lid access
in OpenMW remain UNTESTED.

#### Office and tableware corner · 2026-11-16

DECIDED / IMPLEMENTED after the user's approval to continue: fill the former
upper table corner with a modest club/accounts workspace and provide clean
wares/washing props by the downstairs serving counter. The bar still buys
ready food; no kitchen/hearth/chimney, new NPC routes or new wash gameplay.

Sixteen native-model refs0x3200..0x320f: an east-facing work chair and Dunmer
desk, small closed cabinet under the window, own readable accounts book,
inkwell/quill/candle; a tableware cupboard by the lower east wall, water-filled
basin, pitcher, cloth and bucket; two plates/two cups on the counter. All owned
portable props/containers belong to Banor; the work chair stays unowned for
ordinary seating. The ledger has natural RU/EN text, zero value, no skill
teaching/quest script/enchantment. The own cupboard copies the source four-
goblet contents. Original furniture/models retain native size; book scale.85
fits the desk's shallow writing leaf. No dependency assets are edited.

Origins use measured visible mesh contact, including the carved/sloped desk
surface and counter segments. The window planter and its grass move together
96 units west; the lower rug moves128 units north to keep the wash stand and
bucket on bare floor. Source refnums/ownership remain, as do all architecture,
original stair/rail/portals, six NPCs/services, quest stock and deferred routes.
The chair is pulled back enough for both tested rigs to enter and stand again.

TESTED source/metadata/RU-EN/non-quest book/cupboard content, native parsing,
unchanged unrelated records, visible intersections of all16 new props with
walls and furniture, measured floor/support contact,15 standing/approach points,
52-unit standing diameter and the existing stock/door probes. The common
geometry reader resolves owned BOOK records; Eight Plates consumer regression
and Cities source tests pass. In isolated OpenMW, the unchanged chair controller
completed actual sit/rise with grounded standing on both Brara's ordinary rig
and Huleeya's beast rig (2/2). Native F12 office/wash views were inspected and
saved. These finite checks do not establish all actor sizes, player walking of
all routes, full staircase seams, simultaneous traffic or full-runtime/save-load
acceptance. Actual ledger reading/container reach/ownership interactions remain
UNTESTED. Earlier full stair/door acceptance is still pending. The wash set is
scene dressing. Privy, Banor's housing and NPC schedules remain separate later
work; no migration or new adjustable balance constants.
[Checks, placements and native results](../assets/requiem_cities/balmora_council_club_furnishings.json).

![Upper office in OpenMW](../assets/requiem_cities/balmora_council_club_office.jpg)
![Tableware and washing corner in OpenMW](../assets/requiem_cities/balmora_council_club_wash.jpg)

#### Front dining passage · 2026-11-17

DECIDED / IMPLEMENTED after screenshot236: move the large table from(300,430)
to(300,518), with its13 original props, rug and four chairs. Preserve scale,
rotation, ownership and supported relative positions. The front gap to the
counter grows from43 to131 units. The user explicitly prioritises this passage
over guaranteed use of every chair. No NPC post, service, supply, stair or
Council pathgrid changes.

TESTED: source/RU–EN preservation, wall/prop/rug support, stock/door checks and
a continuous64-unit standing/walking corridor across the front. An actual
full-size PLAYER walks the aisle in both directions; native views show the
counter/table gap and rear clearance. All four chairs at their new positions,
normal traffic and full-profile save/load remain UNTESTED. Previous sit/rise
receipts apply to the older poses, not these moved chairs.
[Passage](../assets/tavern_counters_store_20261117/council-passage-wide.jpg) ·
[Evidence](../assets/tavern_counters_store_20261117/receipt.json).

#### Compact dining chairs and existing water keg · 2026-11-16

DECIDED / IMPLEMENTED. Replace the two lower large-table benches0xdecd/0xdee2
with four native `furn_de_p_chair_01` refs0x3210..0x3213. Rotate the large table
0xdeca clockwise90 degrees to(300,430), applying the same rigid transform to
all13 candle/drinkware/tableware refs, including the fallen floor cup. Preserve
source ownership, scale and other metadata. Move/turn the native rug beneath
the group and support all chair feet/table on its measured top−250.767536.
Chairs are close to the table and use the shared table-chair side entry/rise;
free outer flanks remain usable without demanding a frontal walk through the
surface. The final four poses were tested individually on both rigs.

Reuse EXACTLY the native `furn_de_kegstand` base already used in Eight Plates
(original ref0xdd22), at(550,−18,−188.064423), yaw180. Remove the corner planter
and grass together. This is an existing source recognised by Sun's Dusk's
well provider, using ordinary Activate and its refill/water-quality settings.
No custom barrel record, new refill Lua, dependency change or new required mod
is added. Actual refilling still needs the already supported Sun's Dusk.
The wash basin/cupboard and NPC routes remain as before.

TESTED: source/RU-EN/quest/NPC preservation, only the Council CELL changed in
generated content, both native addon parsers,21 fixture intersections/supports,
16 approach targets and existing stock/floor/door probes. Shared Lua regressions
pass. Native OpenMW0.51 confirms all32 approach admissions and all8 actual
sit/rise cycles with grounded standing, using left/right clips on ordinary
and beast rigs. F12 dining/water views inspected. A read-only execution of the
installed Sun's Dusk provider confirms exact-base recognition, native Activate
refill dispatch, repeated action/reset and refill/quality settings. This does
NOT certify an in-game bottle refill, full-profile player activation or current
save/load; those remain UNTESTED, alongside earlier full stair/door acceptance.
[Current seating/water receipt](../assets/requiem_cities/balmora_council_club_seating_water.json).

![Compact dining chairs in OpenMW](../assets/requiem_cities/balmora_council_club_seating.jpg)
![Existing water keg by the descent](../assets/requiem_cities/balmora_council_club_water.jpg)

The original full stair pose, rail and every surviving architecture reference
remain source-identical. Earlier PARTIAL native review loaded the rebuilt CELL
and showed upper approach views, but was interrupted before a full up/down/
structural inspection. That earlier view does not test the Nov16 stock update.
Full ordinary stair/door traversal, all upper/lower/side/beam visible/collision
joins, all container access, quests, current-version save/load, all actor sizes
and simultaneous traffic remain UNTESTED. NPC routes stay DEFERRED. The
isolated profile also reports unrelated resource/enchantment warnings.
No engine/dependency or old-save-migration changes.
[Current implementation receipt](../assets/requiem_cities/balmora_council_club_source_rebuild.json).

### Historical expanded-cellar proposals — superseded

Retain the approximately768 ×512, three-by-two-module ABOVE-GROUND footprint, street door
and external roof stair. A full rear256-unit extension fails the neighbouring
body/clearance screen: house0x007f84 begins about20 units behind the current
body bounds, and the extended northern-western corner would leave about19
units to house0x001ad3. Do not expand into that passage. The grid and exterior
bevel/reveal alignment still require an exact authored-model fit. The subsequent
earlier user decision permitted ONE underground stockroom beyond that footprint.
The latest revision additionally approves the3 ×3 underground core; it does not
authorize an above-ground rear facade extension.

DECIDED subsequent user revision: move the bar to the cellar, with drinks on
wall shelves behind Banor. The street floor is a public sitting room.
Reserve the low volume below the outside stair and one complete256 ×256
native `in_hlaalu_hall_stairsl` tile beside it. Its lower entry faces the front
landing and its upper side opening turns into the hall. The remaining two-by-two
area has a four-seat shared table and one separate seat/table for Sovor.
Avoid a large cooking installation,
music stage or bathing room in this compact first proposal.

The installed cellar, preceding the latest expansion decision, is a3 ×2 core
plus one256-square stockroom at B0, in front
of the middle bay: X256..512, Y−256..0 on the existing grid. There are seven
bays in total. Move stock outside the core, remove the former internal rear
store partitions and restore a four-seat meeting table at the right side of
the core. The main four-seat table and Sovor's seat stay upstairs. The cellar
bar consists of three straight segments with closed ends, south-facing at
planY352. Banor's proposed post is behind it at(384,416); both ends admit staff.
Two native wall shelves carry six native wine/brandy/liquor bottles. This is
major-furniture study stock, not the final quest-container contents or ownership.

The cellar floor is now−512, two modules below the street floor, rather than−256.
At the earlier height the annex ceiling would be above surrounding LAND.
Preserve the upper native L-flight at A2 and add a complete opposite-facing
L-flight at A1 inside the original footprint; their ports meet at the−256
intermediate landing, without another furnished floor. No shortened/scaled
stairs or above-ground annex. The stockroom's roughly130-unit leaf opens
north into the common hall. The future branded crate goes there; Thanelen's existing
locked chest and other personal containers must keep their contents and
ownership. The study uses empty generic containers, with no copied quest loot.
No new quest lock or access gate is proposed. Concrete NPC posts, seating
reservations and combat circulation remain future implementation work.

IMPLEMENTED: removed both beds, both references using `rent_balmora_council_door`,
Banor's rental script binding and purchase INFO. His greeting no longer offers
lodging; an actor-specific bed-topic refusal precedes generic Publican choices.
No active room/tenant directions, payment or rental flag bindings remain.
No explicit Council Club entry was found in the read-only Sun's Dusk Lua.
Maintain
RU/EN, all six original NPC identities, trade/training rules, inventories and
quest conditions. Preserve `crate_brandy`0x00df30 for `IC12_Banor`, Sovor's
key/dialogue for `TG_ManorKey`, and the relevant NPC-dependent story routes.
The external Sun's Dusk implementation remains read-only; adjust only owned
integration if needed. All changes are in Cities; source mods remain read-only.

Historical first-plan checks only: actual mesh bounds for the native furniture,
the256-square stair,225 ×115 bed being removed and130-wide door;56-unit actor
circle reaches10 upper and7 lower target points; all91 door poses avoid the
planned solid furnishings. Moving the lower table16 units east and8 south
opens the route beside the full-size stair and preserves the centred doorway.
These checks do not certify sitting, collisions, combat or simultaneous traffic.

The original2D sheet below predates the native-post/furniture correction;
its furnishing coordinates and four basement seats are superseded by the
volume study. It is retained as the initial planning step.

![Proposed bar and meeting cellar](../assets/requiem_cities/balmora_council_club_bar_plan.png)

[Plan/check generator](../../tools/plan_balmora_council_club.py) ·
[Checks and model hashes](../assets/requiem_cities/balmora_council_club_bar_plan.json).

### Historical six-bay live replacement · 2026-11-15 (superseded)

IMPLEMENTED in `Requiem_Cities.omwaddon` and its RU overlay. The original CELL
and street portal retain their identities. The portal now arrives at(640,64,1)
in the new upper hall; the original interior portal retains its exterior
destination.66 new placements plus21 retained master references remain live:
six residents,14 containers and the exit. Other old architecture, bedroom
furniture and loose decoration are retired. Reuse the existing Cities closed
tables and counter caps, byte-identical to the study meshes. A shared pure
layout module now feeds both the study and production; no study addon is
enabled or required for play.

All14 original container bases, contents, owners, locks/traps and refnums are
retained, including `crate_brandy`0x00df30 with five quest bottles, Thanelen's
locked armor chest and Banor's small cash chest. Stock fits the single annex;
barrels support baskets and two rear crates support the chest/sack stack.
Source basket1.2 and cash-chest0.78 scales are preserved and accounted for in
support heights. Banor stands behind the bar; the other five original NPCs
stand in the two halls. All original inventories, Sovor's key, faction/class,
stats and services remain. Native Follow packages tied to the old layout are
replaced by zero-radius idle. The six old schedule entries are suppressed only
when Cities is enabled; no new routes, pathgrid or routines are authored.
The old interior PGRD is cleared so it cannot direct actors through removed rooms.

TESTED source-preservation checks in both languages, exact agreement with the
accepted study for the core layout, unchanged unrelated Cities records, all14
stock meshes against walls/one another, native parsing and focused Lua/Python
checks. In isolated OpenMW the original six residents and quest crate loaded
at their new posts, the street portal worked in both directions, and Banor's
revised RU greeting/trade service appeared. Full quest completion, full-runtime
acceptance, current-version save/load and final lighting/clutter are UNTESTED.
User review precedes any new NPC navigation. Roof/reveal fit remains the
separate geometric REVIEW described below; this replacement does not certify it.

2026-11-15 — IMPLEMENTED stair enclosure correction after the user's six
screenshots215..220. Adding the lower flight left two east-facing intermediate
ports uncapped and corner posts incomplete. Added two native walls at
X256/Y128,384/Z−133 and six native corner posts, including the cellar joint
at(256,256,−389). Both full flights, their positions/rotations and furniture
are unchanged. The eight new refs use0x3100..0x3107, preserving all installed
ref identities.87 live refs. Removing only those eight refs reconstructs the
previous main addon byte-for-byte; RU changes only its master-size header.

TESTED5640 front-facing enclosure rays on the intermediate perimeter; the
reported version fails782 probes. Original NPC/container/portal preservation,
all14 stock meshes and native parsing/regressions pass. In the installed CELL
under isolated OpenMW, walked both flights from cellar to upper hall and back
with normal collisions, then inspected the base, upper opening and closed side
ports. All recorded walking samples grounded. A later camera-position teleport
was used only for a separate side-wall image, not as walking proof. One rig/
one round trip: running, all actor sizes, simultaneous traffic and full runtime
remain UNTESTED. Earlier receipts/images are historical; their walking claim
did not establish enclosure quality. NPC navigation remains deferred.
[Corrected staircase receipt and screenshots](../assets/requiem_cities/balmora_council_club_stair_review.json).

2026-11-15 — KNOWN ISSUE: the user's subsequent screenshot after a full restart
still shows a transverse beam and landing/wall edges intruding into the upper
stair opening. The previous enclosure probes and walking result did not certify
this internal joint; structural acceptance is reopened. The subsequent proposal
to turn the upper flight and insert a free landing between the two bays is
WITHDRAWN: its diagrams shrank the complete L-modules and invented space that
does not exist. Read-only visible-mesh bounds confirm a256 ×256 native footprint
(-128..128 on both horizontal axes); built-in floor strips belong to that
module, not to an extra landing. A side-facing port alone does not establish
an incorrect orientation of this L-shaped stair. No replacement orientation or
new connector is approved/implemented. Verify actual native ports, wall/beam
intrusions, opening width and headroom across both complete modules before
presenting a corrected plan. The user still requires a valid diagram first.

2026-11-15 — IMPLEMENTED corrected full-module diagram only. Retain the actual
A2 pose(128,384,−5,yaw270) and A1 pose(128,128,−261,yaw180), both native scale.
Each drawing reserves its complete256-square footprint; the shared edge is
Y256 with no intervening connector. The A2 lower floor and A1 upper floor both
meet atZ−256. The turn continues through A1's built-in upper floor strip,
not through an inserted landing. Read-only visible-mesh samples confirm floor0
at the A2 east hall port,−256 on both sides of the joint/A1 turn and−512 at the
A1 east cellar port. TESTED diagram bounds/adjacency, current transforms and
those selected support coordinates only. Full beam/wall/headroom joins and
in-game structural acceptance remain UNTESTED/KNOWN ISSUE. This is a corrected
representation of the module reservation, not a new layout or implemented fix.

Functional adequacy is NOT ACCEPTED. The full-cell drawing records the existing
two-L-flight arrangement and must not be treated as a recommended construction
plan. The stock upper-level horizontal floor strip is only40.84 units deep,
whereas the lower port is176 units wide; the narrow strip drawn as the turn
does not establish a full-width standing/turning area. These are selected mesh
dimensions, not an actor-volume or complete usable-width test (adjacent steps
may also support movement). Reassess the circulation/turn and full beam/wall
clearances before proposing the actual fix; retain complete stair modules and
the approved footprint until a revised plan is reviewed.

<a id="larger-cellar-option-under-discussion--2026-11-15"></a>
<a id="council-club-3x3-cellar"></a>
### Earlier approved3 ×3 plus1 ×1 stockroom · 2026-11-15 (superseded)

DECIDED by explicit user revision: cellar3 ×3 with a separate1 ×1 stockroom.
Nine core bays include one whole lower-flight bay and eight bays for bar,
tables and circulation; ten bays total. This supersedes the earlier six-bay
core constraint. The above-ground3 ×2 and current−512 cellar floor stay.
IMPLEMENTED updated diagram and read-only planner only; the live addon is
still the earlier six-bay core/B0 stockroom. Exact stair/furniture placement
remains a proposal for review, not a claimed in-game fix.

The new drawing expands toward the street entrance: coreX0..768/Y−256..512,
with current stock bay B0 absorbed into the hall and the separate stockroom
moved to B−1, X256..512/Y−512..−256. New A0, C0 and B−1 are full256-square
modules. This adds three lower public bays without shrinking stairs/landings.
The upper floor remains3 ×2. Full straight stair B1 descends0→−256 to the
two-bay A1–A2 return; full B2 descends−256→−512 to C2. New full native walls
separate B2's raised/back edges from cellar A2/B1 and upstairs B2 from B1.
The stock doorway moves to the shared B0/B−1 edge, Y−256. Draw zones for the
bar in A1, tables in C1 and additional hall A0/C0; exact furniture is deferred.

TESTED the updated architectural fixture: exactly nine core bays and one
stock bay,273 body centres ×33 footprint probes for visible/collision floor,
headroom and sampled walls, minimum conservative clearance164.660/164.013.
Removing the return still rejects127 centres. Syntax and diagram geometry/text
bounds pass. Full visible seam/native/furnished/door-swing acceptance UNTESTED.
[Updated three-level plan data and checks](../assets/requiem_cities/balmora_council_club_3x3_plan.json).

TESTED read-only preliminary burial screen at961 points per added bay under
the existing provisional registration. Minimum conservative ceiling cover is
214.186 at A0,159.042 at C0 and216.442 at B−1; no missing LAND samples.
The opposite rear-row screen reaches−36.852 cover, so recommend the front.
Nearby source exterior-house mesh envelopes show no overlap at the proposed
cellar height; this is not complete foundation or neighbouring-cellar acceptance.
Exact stairs, seams, furnishing, foundations and native views remain UNTESTED.
No game changes. [Candidate bounds and source evidence](../assets/requiem_cities/balmora_council_club_cellar_expansion_review.json).

### Straight stair replacement proposal · 2026-11-15

Historical compact-footprint version: the approved3 ×3 revision above now owns
the cellar outline and stockroom position. Its unchanged flight/return poses
remain the basis of the new drawing; this older receipt is not new native proof.

PROPOSED / NOT IMPLEMENTED in the game. Replaces the rejected two-L-flight
circulation with two complete straight `rqcity_eight_plates_stair` modules,
reusing the existing owned mesh unchanged at scale1. This is the existing
256-square,256-rise adaptation already used at Eight Plates, not a newly
stretched or shortened stock stair. First flight B1 at(384,128,−5,yaw180)
descends west from hall C1 to A1 at−256; second flight B2 at(384,384,−261,yaw0)
descends east from A2 to cellar C2 at−512. Two complete native corner rooms
in A1–A2 form the256 ×512 intermediate return. This area is actual reserved
circulation space, not a narrow inserted strip between flights. No furniture
on the return and no separate inhabited intermediate storey.

The above-ground3 ×2 outline and single B0 stock annex are retained. Upstairs
uses B2/C1/C2; A1/A2 above the return stay closed. Sovor's existing small table
and seat move from B1 to B2. Bar/display group moves from old B2 to cellar A1,
with the counter running north/south atX160 and drinks against the west wall;
the staff exit is north into cellar A2. Keep the public four-seat tables in
C1/C2 and the stock annex. These furnishing changes are proposals; furnished
approaches, exact original-container placements and seating are UNTESTED.
NPC routes remain deferred by the user.

IMPLEMENTED a read-only `--stairs` branch in the existing club planner;
no live layout, addon, mesh, ownership, quest, dialogue or engine changes.
TESTED273 route centres at4-unit spacing, each with32 radius28 perimeter
samples and its centre, against actual visible and collision architecture.
The required body height is160; minimum conservative headroom is164.660
visible /164.013 collision. Floor support, correct storey and sampled radial
wall clearance pass. Removing the two landing rooms rejects127 route centres
as a negative control. This is an empty architectural route, not a full
simulation of gait, all actor shapes, furniture, traffic or native acceptance.

Provisional exterior registration has no overrun at valid samples of either
flight or the return;20 missing perimeter roof projections at the return
remain REVIEW. Existing roof/reveal uncertainty is not certified away.
All visible seam/enclosure checks, furnished routes, actual OpenMW up/down
walking and current save/load remain UNTESTED. Diagram review precedes game
changes. [Exact placements, asset hashes, checks and limits](../assets/requiem_cities/balmora_council_club_straight_stair_plan.json).

![Live Council Club bar with Banor](../assets/requiem_cities/balmora_council_club_live_bar.png)

[Live replacement receipt and final addon hashes](../assets/requiem_cities/balmora_council_club_live_review.json) ·
[Native stockroom view](../assets/requiem_cities/balmora_council_club_live_stock.png) ·
[Banor's revised greeting](../assets/requiem_cities/balmora_council_club_live_greeting.png).

### Isolated volume study · 2026-11-15

Historical prototype evidence, before the live replacement above.
IMPLEMENTED outside the active profile: one new `Requiem Study, Council Club Bar`
cell,62 placements and three owned furniture resources. Reuses the existing
Cities placement writer, native asset resolver, closed-table/counter-cap
builders and penetration checker. All architectural pieces and the full stair
remain native scale. The second flight and seven-bay cellar replace the earlier
single-flight/two-seat study. No NPCs, scripts, quest records, original-reference
overrides, rental bindings or installed configuration changes. Source mods
remain read-only; generated NIFs and addon stay in the disposable stage.

Moved the bar downstairs and added two wall shelves/six drinks. Native seating
exposed blocked approaches in the earlier close armchair layout: use armless
`furn_de_p_chair_01`, move the upper common table to(640,300), Sovor's table to
(388,128), and space the four common seats on each floor134 units from the
table centre. The separate annex contains an empty crate, chest and barrel.
They reserve stock volume, not the final placement of original containers.
Final clutter, lighting, NPC schedules and pathgrid have not been authored.

TESTED calculated geometry:28 furnishings/display objects have no detected finite wall/post
or mutual mesh penetrations;91 actual leaf poses clear furniture. A56-unit
horizontal circle reaches10 upstairs and12 downstairs targets on a4-unit raster
using native wall/post and furniture footprints, with the store door open.
The lower stair bay is reserved in that planar check. A221-point collision-surface
centreline connects both flights and the shared landing, minimum sampled
overhead clearance198.74, largest point step32.01. This point screen does not
simulate an actor's radius at the tight L-turns. OpenMW `niftest` accepts all three generated resources and
`esmtool` reads the new CELL/references. Twelve active content hashes and the
configuration hash are unchanged;25 source model hashes and four staged
resource hashes are recorded. Calculated cutaways visually reviewed. Exact
seven-bay inventory and retained upper architecture/exit/first flight checked.

TESTED burial screen for the new stockroom:900 ceiling/LAND probes, minimum
terrain cover210.84, highest ceiling worldZ269.16 against groundZ480..488 under
the provisional door/shell registration. The second flight has900 covered
roof probes, minimum cover21.62. This does not establish native seam quality
or complete foundation/adjacent-cell compatibility.

KNOWN ISSUE / fit remains REVIEW: with provisional shell-local floor−51 and
XY=(planX−384,planY−256),900 real stair-ceiling probes find50 overruns up to11
units and20 missing exterior projections. The street-door pivot is about49
units behind the proposed front grid edge; the study frame at planY=0 does
not yet supply that reveal/connector. A local roof/reveal correction must be
designed before treating the assembly as an exterior/interior match. No facade
edit is made. Full seam coverage, combat and simultaneous traffic remain
UNTESTED. The isolated study did not test gameplay/rental conversion; the later
live conversion is recorded above. Native
acceptance has a separate addon-hash-bound receipt; the generator alone still
reports native gameplay UNTESTED for each freshly generated artifact.

TESTED in isolated OpenMW0.51/f4bec41444: player walked both full flights down
and back up with collision enabled, opened the native stockroom leaf and
crossed/returned through its doorway. All recorded route samples were grounded.
All nine chairs passed actual sit/rise with standard and beast rigs:18/18
cycles, plus72/72 accepted admission approaches. The earlier cramped armchairs
failed; those failures caused the revised table/seat spacing, not a controller
change. Viewed both shelves, six supported bottles and the downstairs counter
in game. Twelve active content files, normal config and settings retain their
hashes after review. The native audit used a disposable new game with gameplay
manifests excluded; it does not certify live schedules or quest compatibility.

![Actual OpenMW view of the cellar bar](../assets/requiem_cities/balmora_council_club_native_cellar.png)

[Native acceptance receipt, addon hash, seat results and movement samples](../assets/requiem_cities/balmora_council_club_native_review.json) ·
[Isolated native review preparation](../../tools/inspect_council_club.py).

![Calculated hall cutaway, not an OpenMW screenshot](../assets/requiem_cities/balmora_council_club_study_hall.png)
![Calculated cellar cutaway, not an OpenMW screenshot](../assets/requiem_cities/balmora_council_club_study_cellar.png)

[Study generator](../../tools/study_balmora_council_club.py) ·
[Placements, checks and source hashes](../assets/requiem_cities/balmora_council_club_study.json).

## Balmora north guar yard

A herd guar and a trained pack guar live in a woven fold on the mountain side of the north road, below and east of the temple terrace. The working gate faces downhill. The yard has a filled OAAB drinking basin, a water bucket, Tamriel Data straw and bales, a haystack and a wheelbarrow. Velas Oran works outside the gate and has a separate cottage with a sleeping roll, table, stool and supplies. Requiem gives him home breaks, evening seating and private sleep. Both doors of the cottage connect to native destinations.

The scene uses placed master records from Morrowind, OAAB Data and Tamriel Data. BCOM's stockyard/trough arrangements were inspected as references. The yard uses one additive exterior CELL, one new interior CELL and one exterior LAND override in Balmora (-3,-2). The terrain edit feathers the yard and hut into the existing slope. It changes 55 of 4,225 height vertices, by at most 80 game units, and recalculates nearby normals. The border, original textures and original placed objects are preserved. Another plugin supplying LAND for this cell can require a terrain patch.

## Integrated bed pillows — 2026-11-21

IMPLEMENTED / INSTALLED through the shared bed system. Core overrides the35
ordinary source models with original-shaped pillows at80% Z. Cities removes
its21 matching loose references (14 also removed by core); its native master
list and bed identities/placement/permissions remain. The Cities generator
applies the same exact-reference plan via `bed_pillow_records.py`, without
importing mesh tooling or adding a separate gameplay owner. RU dependency-size
metadata is refreshed. TESTED byte-identical standard rebuild and native
Balmora bed/bunk captures; full circulation remains deferred by the user.
[Shared design, complete scope and limits](NPC_AI.md#shared-bed-movements-and-player-rest).

## Installation and inspection of the original Cities edition

Add `optional/requiem_cities` as an OpenMW data directory. Enable `Requiem_Cities.omwaddon` after Morrowind, Tamriel Data and OAAB Data. For Russian, also enable `Requiem_Cities_RU.omwaddon` after it. Its accompanying CEL translates the new interior names. Enable `Requiem_Cities.omwscripts` after the Cities content and the Requiem runtime for pack-guar commands. Both languages share the world plugin and its placed references. The original edition is retained in the checkout. The current package ships Cities Lite.

Take the north road from Balmora and turn towards the lower slope on the left. From an exterior cell use `player->Position -19810 -9030 280 0`. The interior console ID is `Balmora, Guar Keeper's Cottage`.

Rebuild with `python3 tools/build_requiem_cities.py`. Verify the native content with `python3 tools/test_requiem_cities.py`. Pass `--config PATH` to compare the terrain with the installed master. The optional schedule regression is `tools/test_requiem_cities.lua`.

TESTED in OpenMW 0.51. The Russian keeper and room name, two guars, both player door transitions, personal bed ownership, night entry and the sleeping household lock were observed. After a clear dawn the keeper unlocked the cottage, walked back to the fold and secured the empty home. The rainy-morning home shelter was also observed. A repeat of both player door transitions confirmed the clear landing after moving the wheelbarrow. The gate spans its opening at rest. The ten-day package simulation covers the enabled and disabled combinations with the original town schedule regressions. BCOM co-installation remains UNTESTED. The placement preview shows the live scene.

[Guar yard](../assets/requiem_cities/balmora_north_guar_yard.jpg) · [Keeper's room](../assets/requiem_cities/balmora_keeper_room.jpg)

## Balmora guild facades

2026-11-15 — DECIDED / IMPLEMENTED a complete closed Fighters Guild portal.
The follow-up report of holes on every side showed that the first crown-only
repair and its checks had missed the jamb returns and joins. The portal is now
one continuous U-shaped plaster volume: front, back, both jambs, inner/outer
returns, feet, soffit and crown share their boundary vertices. The rear crown
ends under the native roof; it no longer leaves separate open fins. The original
140-wide, 255-high doorway, native architectural decoration and overall silhouette
are retained. The roof return keeps planar stock roof mapping and a narrow
native cornice. Render and collision use the same closed surfaces.

2026-11-15 footing follow-up — IMPLEMENTED. The screenshot exposed a separate
integration gap: the closed portal's feet ended at-303, while their protruding
fronts stood beyond the house plinth. Continued both supports down to-530,
just below the original foundation's-529.805 footing, using its native foundation
texture direction and V stations on the lower band. The doorway above the
existing floor keeps its original width and clearance. Closed volume alone is
no longer sufficient acceptance: the check compares the projecting supports
with the actual exported parent foundation's lower datum.

TESTED exported geometry: all1,490 portal triangles are present in both render
and collision, with no open/nonmanifold edges, inconsistent winding or degenerate
faces. There are972 entry/exit ray probes from all six sides and70 passage probes
through the doorway. Reproducible rebuild, existing bay/street/stair checks,
Python syntax and native NIF parsing pass. The previous incomplete model is
rejected by the new checks. The pre-footing mesh's projecting bottom at-303 and
the updated bottom at-530 were compared against the same stock foundation.
Visual acceptance and walking through this footing revision in OpenMW remain
UNTESTED. Review the arch from the street, at ground level, above, behind and
both sides, then cross the doorway before marking gameplay acceptance complete.

2026-11-15 Mages original-outline restoration — DECIDED / IMPLEMENTED. The user
clarified that the bay should return to its shape before fitting its end to the
house corner. This supersedes both the four-station corner junction and the
later all-storey expansion. Removed both deformations from the wall, corbel,
cornices and roof. The original elliptical wall remains vertical; the corrected
cornice texture direction stays. Native materials, window placements, interiors
and addon records are unchanged. At this restoration step the Fighters Guild
mesh was byte-identical to the preceding footing revision.

Before the banner removal below, TESTED all7,821 oriented render/collision triangles against the saved pre-corner
mesh: no missing or extra geometry. Sections at100,300 and450 match the original
175-by116 half-ellipse within .001 units. The enlarged corner-fitted outline
fails this absolute contour check. Cornice UV courses, reproducible generation,
existing guild/bay/stair checks and native NIF parsing pass. Visual acceptance
of the restored bay and preceding portal footing remains UNTESTED; earlier
native facade acceptance below does not certify these revisions.

2026-11-15 banners removed — DECIDED / IMPLEMENTED. Removed the Fighters and
Mages Guild standards, their hanging rails and mounting pegs. TESTED exactly840
banner/fixture triangles removed from each exported mesh, no other geometry
changes and identical collision. Both facades now require only native texture
paths; the normal Cities build no longer requires or copies the unused pennant
textures. Reproducible generation and native NIF parsing pass. In-game visual
acceptance remains UNTESTED.

DECIDED / IMPLEMENTED. The selected street elevation has a full-height plaster portal over the Fighters Guild door. On the Mages Guild, a rounded bay projects above the street with one middle-storey window, three upper windows and a curved roof. The paired entrances keep their original doors, places and destinations. Both plinths recede on the lane side. These screenshots predate banner removal: [Guild frontage in OpenMW](../assets/requiem_cities/balmora_guilds_frontage.jpg) · [View from the street](../assets/requiem_cities/balmora_guilds_street.jpg).

The plaster, roof, mouldings, glass and lintel use the original Morrowind texture paths. The exterior builder inserts a storey into the existing wall section, fits the roof of the projecting bay to the stock roof height and builds matching street collision. The current floor plan puts Ranis’s private quarters behind the outer bay. The public library occupies the entrance side.

TESTED in OpenMW 0.51 before the November15 mesh revisions. The character entered and returned from both guilds, walked along the storefronts and traversed the alley downhill and uphill. In a separate profile, replacing only the stock Hlaalu plaster texture recoloured the fighters’ portal, the mages’ bay and nearby original houses. [Historical texture substitution in the test profile](../assets/requiem_cities/balmora_guilds_texture_check.jpg).

To rebuild the shells, extract the stock Hlaalu interior pieces, `ex_hlaalu_b_11`, `ex_hlaalu_win_01` and `ex_hlaalu_pole_01` into a directory with lowercase NIF filenames, then run `python3 tools/build_requiem_cities_side_room.py DIRECTORY` with NumPy. The same command with `--check` checks both exterior shells and both interior bay pieces, their texture paths, the bay floor, ceiling, sill and collision, street clearance and interior stair views. The normal Cities build copies these models with the plugins.

## Guild and Lucky Lockup interior refit · 2026-11-16

DECIDED / IMPLEMENTED. Refurnish Balmora's two guilds and Lucky Lockup through
their existing native cell builders. Final reference poses are authored in
`tools/data/requiem_cities_interiors.json`; the shared build helper preserves
source reference identities and all fields except the explicitly edited pose
and explicitly listed furniture bases. Own excess additions can be omitted by
reference, expected base and reason; inherited master references cannot be
removed by this helper. No runtime furniture mover,
new master, external asset edit or schedule change is introduced.

| Building | Current furnishing |
| --- | --- |
| Mages Guild | Two west-facing bunks are separated; the third is along the opposite wall. The rear alcove contains the original wardrobe and a compact wash table. Added personal trunks, screen, floor baskets and planter are removed. Laboratory sacks stand separately along the wall; the apparatus table turns across the room and both quest chests have floor approaches. Ajira's hidden reports move rigidly with their wardrobe/basket disguises. Ranis has a small square writing table, leaving access to her bed, cupboard and wash table. The library reading table is also compact, with two chairs and its original charter/candle. All seven berths remain. |
| Fighters Guild | Armoury crates and sacks stand against walls, separately on floor. The two chests clear the stair landing. The mess table and its three native chairs clear the flight; the two added end chairs and surplus place settings are removed. Two chairs stand on its north side and one on its south side, leaving the stair bypass open. The added waiting bench and crockery cupboard are omitted. A compact issue desk replaces the oval top at the stair corner. The serving table moves to a separate wall bay; Eydis's desk and chair move north, while her scroll rack turns along the east wall; the original small table in the southwest corner gains an approach. Both wash sets move out of bed/door approaches. Hasphat's chest stands against the west cellar wall, with its basket farther south; the urn is in front of the bookcase. The upstairs crate and foot chests move into wall storage; the added weapon rack, screen and central reading group are removed so the bunks and east storage connect. The cellar keg stand takes the northwest wall corner; the food sack moves to the west wall, opening a full cross-aisle around the central post. Eydis's bed moves west of the stair supports. The food sack that blocked the last armoury crate moves to the cellar wall. Hasphat's reading desk and Wayn's forge remain. All original stock and quest references are retained. |
| Lucky Lockup | The added bed and linen shelf in the common guest passage are removed. The remaining extra guest bed lies along the far wall with an approach along its side. Four beds and four pillows remain, including the unchanged original rental identity/script/owner. The kitchen work table clears the pantry door; stock stands separately around the pantry walls. Four duplicate containers containing only ordinary random cheap food are explicitly removed. The added staff chest is removed; Todwendy's bed moves slightly east and south of the curved wall footing, and the private beds have reserved long-side approaches; the redundant wash table beside the rental bed is omitted. Supported drinks and drums, spaced dining seats, window table, street nook and keg stand remain. |

DECIDED. Retain the existing complete stair assemblies and floor openings in
this pass. Eight Plates stacks enclosed hallway-stair modules at one XY/yaw.
Its intermediate landing already has a route between the opposite stair
mouths. Stacking the guilds' or Lucky Lockup's open flights would require
reworked openings, partitions and a full-width bypass on intermediate floors;
the bypass would consume part of the apparent gain. The current rooms have
enough floor area once their furniture is correctly placed. All architectural
references, stair pieces, load portals and pathgrids retain their exact data.

TESTED: source/ownership/lock/script preservation, RU/EN generated-content
checks, whole-mesh furniture/wall and furniture/furniture intersections,
measured supports and all native door poses at three-degree intervals.
Door checking follows OpenMW 0.51's actual base-to-base+90-degree swing
([engine implementation](https://raw.githubusercontent.com/OpenMW/openmw/openmw-0.51.0/apps/openmw/mwworld/worldimp.cpp)).
The recessed hearth, enchanting mat and shelf-mounted Hasphat chest retain
their intentional non-floor supports. Eight Plates and Council Club geometry
regressions pass; generated changes are confined to the three requested cells.

Historical TESTED evidence for the preceding arrangement, superseded by the
circulation correction below: in an isolated OpenMW 0.51 review profile the preliminary whole-cell
pass samples four approaches per rig at all43 seats;342/344 are admitted, with
the training stool admitting three sides for each rig. Every berth of13 beds
has an admitted side for both rigs. Following the final spacing corrections,
all28 changed/new seats complete actual sit/rise and grounded return on both
ordinary and beast rigs:56 cycles, assembled from the latest per-seat results
in three native logs. Final geometry checks and44 native camera views also
pass. This distinguishes admission from complete animated use; the Mages
dining row and adjacent Lucky tables required extra space after the first
admission pass. [Receipt and view index](../assets/cities_interiors_20261116/receipt.json).
[Mages](../assets/cities_interiors_20261116/mages.jpg) ·
[Fighters](../assets/cities_interiors_20261116/fighters.jpg) ·
[Lucky Lockup](../assets/cities_interiors_20261116/lucky.jpg).
These local admission/sit checks did not establish a connected route from the
entrance to each fixture. The user subsequently reported obstructed passages;
the earlier receipt is not acceptance of the corrected layout.
Full gameplay-profile walking, PLAYER UI/current-save loading, ordinary NPC
sleep/eating routines and end-to-end quests remain UNTESTED. Previous stair
acceptance is retained, not reclassified as a new stair rebuild test. The
filtered profile is not acceptance of full-profile NPC equipment/idle rendering.

### Circulation correction · 2026-11-16

DECIDED / IMPLEMENTED. Remove excessive own additions rather than fill every
available space. Check an actual connected floor approach to each retained bed,
table, seat and container, in addition to mesh contacts, supports and door
sweeps. Keep all existing stairs, floor openings, portals, pathgrids and native
resident posts unchanged. The current furnishings are listed in the table
above. Source preservation includes both Ajira report offsets inside their
disguises, not just their reference IDs. The container census includes every CONT base, including urns, reagent jars and tabletop satchels. Explicit support relationships distinguish a bag on a desk from a floor-standing container; the satchels are lowered onto their actual surfaces. Upper reagent jars move to the lower shelf instead of intersecting the sloping wall. The optional private-room planter is omitted. The added random-scroll urn B31 behind the reception bookcases is omitted after a native approach failure: the remaining original shelves are accessible from the front.

Lucky's only native stock deletions in this pass are A4BF/A4C0 (`barrel_01_cheapfood5`) and A4C2/A4C3 (`com_basket_01_chpfood5`). Each holds only five ordinary random-food entries (`random_de_cheapfood_01_nc` in the barrels, `_ne` in the baskets); no unique stock, script, lock, key or trap. The existing builder guards both reused and inherited reference branches, and source regressions validate the exact original inventory. Other native quest, service, rental, ownership, lock and stock fields are preserved. This is an explicit existing-builder deletion, not a relaxation of the shared helper's ban on master omissions.

TESTED: final visible-mesh intersections, supports, positive 0–90 degree door
sweeps, source/quest metadata and RU/EN generated-content regressions. The
opt-in native PLAYER walk is separate from static endpoint admission; its
receipt records the exact layout, per-fixture results and limitations. During
this furniture-only review bystanders are kept on a different floor of the
same loaded cell in the disposable unsaved profile, preserving native
navigation agents while keeping them out of the PLAYER route. No such movement is registered in gameplay.
The review-only route sampler uses supported standing positions and clear short
connections where native navmesh/pathgrid routes miss a passage or cross
furniture. The PLAYER still walks each segment with normal collision, no jump
or intermediate teleport. Floor routes require actual architectural/rug support, allowing stock hall/room decks, raised joists and thresholds within the existing common `nightRest.walkStepHeight` (32 units). This is not permission to stand on low containers or climb furniture. The repeatable split-floor review starts each floor at its documented physical landing and tests its retained fixtures plus the return; separate cases walk the complete stair chain in both directions. Explicit case-entry teleports are isolated starts, not an entrance-to-fixture continuous-run claim. Floor-furniture hulls prevent ray-sampling gaps between shelf boards from counting as standing routes. Recorded physical stair
traces guide the existing movement driver in both directions; they do not
change stair geometry or bypass collision. The sampler uses the actual PLAYER agent bounds, 16-unit grid, diagonal container approaches and validated native corners. It turns before walking and retreats from a used fixture; endpoint admission alone is not route acceptance.
The staged and installed RU/EN addons are byte-identical; only the three requested
CELL furnishings change. [Final native views](../assets/cities_circulation_20261116/views.json) ·
[Comparison scope](../assets/cities_circulation_20261116/scope.json).
Ordinary NPC traffic, sleep/eating routines, full-profile PLAYER UI/save-load
and end-to-end quests remain UNTESTED.


TESTED / native follow-up, 2026-11-17. All143 retained floor-fixture/bed-berth
approaches have a positive ordinary-PLAYER walk result, assembled from the
unchanged floors and focused correction retries. This is not a single
continuous entrance-to-every-fixture tour. The final Fighters cellar passes all
ten containers and return (11/0); its formerly blocked small Eydis table passes
entry and return (2/0). The upper Fighters floor passes all retained berths,
fixtures and return (12/0); the upper flight passes both directions (3/0).
Lucky's shifted Todwendy bed, wash table and return pass (3/0), and its six upper
public-floor fixtures plus return pass (7/0). Latest addon hashes, positive
coverage, final images and earlier failed attempts are retained in the
[corrective receipt](../assets/cities_circulation_20261116/receipt.json).
[Current images](../assets/cities_circulation_20261116/preview.jpg).

KNOWN ISSUE in the opt-in review helper: one sequential Lucky first-floor
route strands the actor beside the native post after a preceding endpoint
(22 PASS /1 BLOCKED plus blocked retreat). A separate street-entry-to-that-chair
3708 and return pass (2/0), without another layout edit. Keep both outcomes;
do not turn per-fixture coverage into successful whole-tour acceptance.
Normal NPC traffic, full gameplay-profile/current-save checks, repeated final
sit/rise on both rigs, rental expiry and end-to-end quests remain UNTESTED.

## Balmora Mages Guild

### Exterior fit · 2026-11-28

DECIDED / IMPLEMENTED / INSTALLED. Fit the current four4×3 levels, including
both curved upper niches and the complete TD stair/floor/ceiling assemblies.
Keep all interior DATA placements, furniture, stairs, services and incoming
guide arrivals. Only the native entrance's exterior return destination changes.

The own exterior gains160 units at the far side,64 at the rear and48 at the
plain street wall. Its alley-side shoulder gains36 above the unchanged low
footing and another12 at the crown. Move the whole exterior group64 units along
local+X away from Fighters; bring the street door64 forward inside its reveal.
Keep paired load-door destinations together. Set the street-door arrival Z
to−244, beside the existing reception/guide datum; its previous−128 arrival
was122 units above the settled reception floor. Preserve its native XY/yaw.
The ellipse remains175×116 with
unchanged window sizes, centred128 farther right to match the interior niche.
Fit the plain body first, then add the bay/windows rigidly so the cornice UV
courses and glass do not stretch or change texture phase. Close the parent
model's retired second-storey window in render/collision with a plain wall
patch; its old projecting frame otherwise pokes through the fitted bay.
Move the east street
path around both new corners and the front approach; retain node identities
and sample their Z from the existing LAND. Fighters geometry is byte-identical.

TESTED source-bound geometry:2978 floor probes,21340 architectural vertices,
0 outside/above-roof results,18 entry render/collision rays,241 street nodes
and7057 edge samples. No neighbouring building crosses the fitted body. The
common standing-height lane envelope is105.74 units; the previous Fighters
envelope gate still passes. Full three-flight checks pass, including separate
visible/collision surfaces,726 roof,336 port,315 walking-width and2592 envelope
samples; minimum headroom217.26. The prior exterior fails the same gate.

The general audit now includes owned Mages bay tiles and the TD stairs' separate
floor/ceiling STATs. Earlier all-town reports retain their dated numbers; they
did not cover all of these surfaces. The disposable walk fixture now recognizes
the TD pieces and uses their collision-supported centre trace. The old hall
trace grazed the side infill; a new endpoint was also rejected inside a library
desk's footprint. Neither rejected run certifies acceptance. TESTED native:
the final whole-chain up/down/basement/return walk passes6/0. Both load-door
activations pass after correcting the arrival height. Final exterior/side
photographs and the bounded two-way lane rewalk are pending: the first lane
fixture overshot the existing rear yard boundary; later native launches were
blocked by permission-review timeouts. Native results and remaining limits are recorded in the
[evidence](../assets/mages_fit_20261128/README.md). Resident traffic, full
furniture-use cycles and current-save reload remain UNTESTED. The seven existing
Mages tapestry placement signals are identical before/after this change.

### Replanning proposal · 2026-11-17

**WITHDRAWN by the user later on2026-11-17.** Keep the installed plan and one
common bedroom. The following grid is historical, not a pending implementation
or an approved target. See the laboratory-only furnishing proposal below.

DECIDED by the user: prepare a scheme only, with no implementation in the game.
A second common bedroom may be in the basement, with dining moved to the street
floor. Review a compact laboratory, two less crowded common bedrooms and a
stacked enclosed staircase of the Eight Plates type. The current installed guild
and its source builders/refit data remain unchanged. The November16 instruction
to retain existing stairs still describes that installed furnishing pass; this
is a proposal for a later architectural revision, not an implemented override.

PROPOSAL / UNTESTED in native geometry: retain the4×3 footprint and256-unit bays.
Reserve the complete D2 bay on all four levels. Three same-facing enclosed
flights would run from D3 on the lower level to D1 on the next. On both middle
floors keep D1–C1–C2–C3–D3 clear as a bypass between flights. Do not draw a small
extra landing inside D2. Close the unused bottom D1-facing and top D3-facing
stair ports. The final flight must not require entering Ranis's private room.

| Level | Proposed zoning |
| --- | --- |
| Basement | Laboratory A1–B1 (2×1 rather than five current bays); common bedroom A2–B3 (2×2, four berths); east hall and lower stair approach. |
| Street | Dining A1–B2 (2×2); reception A3–B3 (2×1) with unchanged street-entry location; east hall, waiting area and complete stair bypass. |
| Second | Common bedroom A1–B2 (2×2, two berths); study A3–B3 (2×1); Galbedir's open east workshop retains the front bay and a reserved bypass. |
| Third | Library A1–B3 (2×3); arrival hall C1–D1; Ranis's private office C2 and bedroom C3–D3, three bays plus the existing front bay in total. |

This candidate keeps six shared berths plus Ranis's private bed. The4/2 split,
new room positions, compact three-bay Ranis quarters, door positions and study
are proposals for discussion, not individually user-approved decisions. The
stair stack recovers two bay-floors across the middle levels, not a whole room
on every floor; most sleeping space comes from reallocating the laboratory and
moving dining. Apparatus, stock/quest disguises, furniture, door swings and
long-side bed access have not yet been fitted. The curved bay is schematic on
the drawing. Existing portal/quest/service identities and read-only dependencies
must be considered before any future implementation.

TESTED only the plan data: four4×3 grids, one full D2 per floor, all44 non-stair
bays reachable in a schematic door/opening graph from the street entrance, both
intermediate bypasses and six-plus-one berth accounting. Visually reviewed the
rendered grid. NOT IMPLEMENTED; physical stair/room joins, caps, headroom,
collisions, furniture access and all native game checks remain UNTESTED. All
preliminary source edits were withdrawn after the scheme-only clarification;
both installed addons and the guild builder/refit JSON match the pre-task bytes.
[Proposed grid](../assets/mages_replan_20261117/proposal-grid.png) ·
[Plan data](../assets/mages_replan_20261117/proposal.json) ·
[Scope and checks](../assets/mages_replan_20261117/receipt.json).

### Laboratory furnishing proposal · 2026-11-17

DECIDED by the user: abandon the whole-guild replan, retain the current walls,
three staggered stairs, five-bay laboratory, one common bedroom and Ranis's
separate quarters. Start reviewing individual rooms with the laboratory. The
scheme-only limit applied to that review. It was lifted for this room by the
subsequent approval; see the implemented furnishing pass below.

PROPOSAL / UNTESTED: reuse the existing apparatus table0xDE21 as the room's
central workbench, with its retort, alembic and supported clutter following as
a rigid group. An approximate candidate isXY(−365,−300), yaw90°; exact actor
clearance and furniture/support fitting are still required. Keep Ajira's
original service desk0xDE1E as a distinct notes/preparation station. Retain the
four original apparatus; do not introduce a second crafting mechanic or a new
furnace/flue. The old screenshot audit shows the furniture around the perimeter
and large empty central floor, rather than an absence of all ingredients/tools.

Use the freed north A1 bay for one closed reagent cabinet/rack and a small wash
table with basin, pitcher and towel. The ordinary basket0xDE14 could move within
that bay to clear the wash corner. Add a restrained set of specimen jars or
drying bundles on measured wall supports between the structural timbers; the
previous high reagent shelf intersected the curved wall, so do not simply put
that omitted shelf/fern back. Keep chests/sacks individually accessible at walls,
with no stacking or new floor piles. The door-to-Ajira approach, apparatus access
and each quest/stock container's standing space take priority over filling the
floor. Preserve Ajira's service, source stock/ownership and both hidden reports'
parent offsets; Sharn's original chest stays accessible.

IMPLEMENTED only as a planning drawing/data snapshot. Read-only census records48
non-architectural references in the current laboratory, including apparatus,
loose props, storage and hanging fixtures; this is not48 newly proposed objects.
Reviewed the latest stored native views of Ajira's desk, chest wall and reagent
shelf and the rendered proposal. No fresh game launch or native placement test.
All exact new asset choices, furniture collisions, prop supports, ceiling mounts,
door sweeps and animated use remain UNTESTED. Gameplay builders/refit JSON and
both installed addons remain unchanged, verified by hashes.
[Room-only proposal](../assets/mages_lab_proposal_20261117/lab-furnishing-proposal.png)
· [Proposal data](../assets/mages_lab_proposal_20261117/proposal.json)
· [Scope receipt](../assets/mages_lab_proposal_20261117/receipt.json).

### Laboratory furnishing implementation · 2026-11-18

Historical compact-table version; superseded by the following user-requested
large-table/open-storage revision. Its walking receipts apply only to that version.

DECIDED / IMPLEMENTED after the user's “давай попробуем”: improve only the
laboratory; retain the five-bay room, current stairs, shared bedroom and Ranis's
quarters. A closed reagent cupboard and compact basin/pitcher/towel/soap wash
stand occupy the north bay. A small botanical teaching plate hangs above Ajira's
original service desk. Keep the four existing specimen jars on their verified
lower shelf; no high shelf, furnace, new ingredient stock or crafting mechanic.

The original workbench reference0xDE21 now uses the shorter, complete native
`furn_de_r_table_09` atXY(−385,−270). Its retort, alembic and ingredient tray
remain on the worktop; its original pots, bowl and three-candle group occupy the
cupboard top. Ingredient/prop supports are fitted to the actual surfaces. The
full-length central table candidates were rejected after native passage checks,
so the proposal's approximate rigid-group pose is superseded. Basket0xDE14 moves
within the north bay; sacks0xDE23/0xDE24 sit20 units farther west to leave an aisle.
No containers are stacked. Preserve source ownership, stock, locks, services and
both hidden reports' parent-local offsets. Ajira's post and all NPC routines,
architecture and pathgrids are unchanged; external dependencies remain read-only.
There are18 moved references, one visual table-base replacement and7 additions.

TESTED: source/metadata and RU/EN content checks; complete worktop/descendant
meshes against architectural surfaces and each other; prop/floor contacts,
poster backing/fixings and all native0..90° door sweeps. The shared geometry
consumer also passes on unchanged Fighters/Lucky layouts. Seven final native
views inspected in stock OpenMW0.51. An ordered PLAYER walk from the cellar
landing and return gives17 PASS/1 stopped target; an unchanged-addon retry at
the food basket's reachable standing point gives2 PASS/0 failures. Combined,
all13 target furnishings/containers plus Ajira have positive approach evidence,
including both sides of the working area and an ordinary return to the landing.
No fixture-to-fixture teleport, levitation or disabled collision. The test keeps
Ajira's native AI/post, parks other bystanders on another floor in an unsaved
world, and retains the real door leaf's collision at its fully-open native pose.

The user correctly noted OpenMW's give-way option: `NPCs avoid collisions` is
already true in both profiles; standing-NPC give-way defaults on. Do not treat
Ajira as a permanently fixed obstacle or change gameplay AI/settings for a
furniture test. The final walk uses explicit normal bypass waypoints rather than
requiring a shortest automatic route to pass through her.
UNTESTED: user visual acceptance, ordinary door/ownership activation, bathing,
alchemy UI/quests end to end and full-profile NPC traffic. No new migration,
commit or distribution archive.
[Final views and receipt](../assets/mages_lab_refit_20261118/receipt.json) ·
[Overview](../assets/mages_lab_refit_20261118/overview.jpg) ·
[North cupboard/washing](../assets/mages_lab_refit_20261118/north-storage.jpg).

### Large laboratory table and open storage · 2026-11-18

Earlier iteration; the shelving/library-chest revision below supersedes its
placement coordinates and loose-sample count.

DECIDED / IMPLEMENTED / installed. The user restores the large central workbench
and gathers all portable alchemy tools on it. Original reference0xDE21 uses the
closed native-style `rqcity_dining_table_04` (178.1×90) atXY(−405,−315).
Mortar0xDE8A, retort0xDE8B and alembic0xDE8C sit on the fitted worktop; heavy
calcinator0xDE89 stands on the floor immediately beside it. Apparatus identities,
bases, quality/weight and ownership remain. Ajira's service desk keeps notes and
preparation materials, rather than a second apparatus station.

The empty closed closet0x3510 becomes an open native poor bookshelf facing into
the room atXY(−555,−15), yaw90°. Its three boards hold the original pots, four
labelled specimen jars and the original tray with five actual ingredient
samples. Four perimeter ingredient sacks0xDE22..0xDE25 are rendered as small
functional jars on the shelves; food basket0xDE14 becomes a provisions jar.
Two Requiem-owned CONT aliases copy the source stock/capacity/flags/scripts
exactly and change only their ID, RU/EN label and model. Every placed source
reference retains its owner/lock metadata; four separate ingredient-stock rolls
remain four separate inventories. Source masters and external assets are read-only.

Retire only the now-empty authored wall board0xB32. Group the original potion
stock chests in the southeast with Sharn's personal chest. Keep the quest
basket0xDE12 beside that stock area; its hidden report follows with the original
parent-local offset. No containers are stacked; no stock is added or deleted.
The basin/pitcher/towel/soap set moves beside the west service area. All room
boundaries, stairs, NPC posts/routines and pathgrids remain unchanged. The bounded
addon delta is36 poses,7 visual-base changes,2 own stock records plus RU overrides,
and removal of1 authored wall board; there are no new placed references.

TESTED: focused content/RU/EN and source-stock/reference guards; floor/prop
supports, workbench/contents against all architecture, open-cabinet clearances
and native door sweeps. Shared geometry consumers on Fighters/Lucky still pass.
Seven final native views inspected. Installed addons match staged hashes.
The opt-in walking exporter now includes floor APPA collision footprints, so a
heavy calcinator cannot silently be treated as empty walking space.

DEFERRED by the user's explicit instruction: detailed circulation/use/traffic
acceptance comes after their manual visual review. Earlier development traversals
are preliminary evidence only, not final acceptance; do not continue repeating
routes or redesigning around automatic waypoints now. Ordinary activation,
theft/restocking, full quests and basin use remain UNTESTED. No balance/config
change, old-save migration, new dependency, commit or ZIP.
[Earlier receipt](../assets/mages_lab_large_20261118/receipt.json) ·
[Apparatus and floor calcinator](../assets/mages_lab_large_20261118/calcinator.jpg) ·
[Open cabinet](../assets/mages_lab_large_20261118/cabinet.jpg).

### Laboratory shelves and library chest · 2026-11-18

DECIDED / IMPLEMENTED / installed. Tuck the floor calcinator0xDE89 beneath the
long edge of the central table, between its legs, atXY(−370,−350). Shift the
table and supported apparatus20 units east toXY(−385,−315). Remove only the two
loose samples0xDE2D emerald and0xDE6D scrap metal; ingredient records, recipes
and container stock are unchanged.

Add two native poor bookcases. West bookcase0x3520 atXY(−570,−230), yaw90°,
holds two apprentice alembics on the upper board, two retorts in the middle and
two mortars below. These are ordinary native-size APPA, quality0.5 and owned by
the Mages Guild. The four original apparatus retain their identities/owners.
Move Sharn's original book chest0x15317 to the top-floor library atXY(−230,−570),
floor261. Its base, Sharn ownership, lock25 and all four books remain intact.

Reagent bookcase0x3521 occupies the old chest site atXY(−255,−570), yaw180°.
It holds three existing functional stock jars, the original cups/bowl/saltrice,
three common ingredient samples and two ordinary vessels. Move the nearby
potion chest toXY(−350,−490) to fit the shelf. The earlier north bookcase keeps
its labelled jars, tray and remaining samples. No stacked containers. Original
stock aliases and both hidden-report offsets are preserved.

TESTED: source/content/RU/EN guards, focused mesh support/intersection checks,
changed Python syntax and five final native OpenMW views. Calcinator does not
intersect the visible table mesh and stands on the floor. Bounded addon delta:
13 new placements,15 changed poses and2 explicit native DELE samples; all
outside-Mages records, architecture, NPC posts and pathgrids are identical.
Installed addons match the reviewed candidate. No balance/config change,
dependency edit, old-save migration, commit or ZIP.

DEFERRED by user: detailed walking/use/NPC-traffic checks until after manual
visual review. No walking audit was run for this revision. Ordinary activation,
theft/restocking and full quests remain UNTESTED.
[Current receipt](../assets/mages_lab_shelves_20261118/receipt.json) ·
[Laboratory](../assets/mages_lab_shelves_20261118/laboratory.jpg) ·
[Apprentice tools](../assets/mages_lab_shelves_20261118/basic-tools.jpg) ·
[Reagent shelves](../assets/mages_lab_shelves_20261118/reagents.jpg) ·
[Library chest](../assets/mages_lab_shelves_20261118/library-chest.jpg).

### Laboratory chair and original tapestry style · 2026-11-18

Earlier snapshot; the November19 corrections below supersede these poses and
the six-hanging count. Its source-only chair check did not establish sitting.

DECIDED / IMPLEMENTED / installed. Add one native poor chair0x3540 atXY(−415,−240), floor−507,
facing the central laboratory table from the north side. Use the original
`furn_de_tapestry_07` brown geometric cloth for the six formerly Hlaalu-branded
hangings in the dormitory, reception, dining room, workshop, library and Ranis's
room. The read-only Morrowind.esm guild cell has22 tapestries, all this base.
Retain the existing scales and heights; centre each cloth horizontally on its
256-unit wall bay, accounting for the native mesh's offset pivot. The Tamriel
map, Mages Guild crest and neutral laboratory hanging remain.

TESTED: chair faces the worktop and its visible mesh clears the table; focused
floor/door/furniture checks, all six cloth surfaces against architecture, cloth
centres, source/content/RU/EN guards and seven native views. The bounded delta
is one new chair and six NAME/DATA changes; every chest/stock reference and
outside-Mages record is unchanged. Detailed walks and actual sitting remain
UNTESTED / DEFERRED until the user's manual visual review.

PROPOSED ONLY: hiding merchant stock containers behind walls. Requiem's trade
source check accepts enabled owned containers in the same space, and restocking
reads owned containers in the merchant's cell. Native OpenMW similarly gathers
owned containers in active cells without a line-of-sight condition. This makes
hidden stock technically plausible, but it removes physical theft access. The
recommendation is visible locked storage; no hiding policy or move is approved
or implemented. Personal/quest and shared guild-supply chests stay accessible.
[Native collection rule](https://github.com/OpenMW/openmw/blob/master/apps/openmw/mwworld/worldimp.cpp#L2291-L2323).
[Current evidence](../assets/mages_chair_tapestries_20261118/receipt.json) ·
[Chair](../assets/mages_chair_tapestries_20261118/laboratory-chair.png) ·
[Original-style cloth](../assets/mages_chair_tapestries_20261118/library.png).

### Screenshot corrections: shelves, chair and tapestry fixings · 2026-11-19

DECIDED / IMPLEMENTED / installed. User screenshots239–242 reopen visual acceptance. The
new south bookcase intersected the original narrow wall shelf0xDE80; the earlier
geometry token list omitted wall shelves. Move that shelf and its two original
vessels64 units north, retaining native yaw90°. The full reagent bookcase remains
atXY(−255,−570). Stand both original potion chests independently against the east
partition atXY(−200,−500)/(−200,−435), yaw90°, clear of the footings and basket.
Keep all stock, owners/locks, Sharn's library chest and both hidden reports.

Move chair0x3540 fromY−240 to−220, retainingX−415 and its table-facing yaw.
The old pose refused actual PLAYER entry. The revised pose completed ordinary
PLAYER sit/rise/grounded return; a fresh separate beast-rig cycle also passed.
No chair solver, animation, clearance tolerance or balance setting changed.
The mixed sequential fixture's first beast claim was refused; the fresh focused
beast run passed without gameplay changes. Repeated/contended use remains
UNTESTED rather than inferred from those isolated cycles.

Replace the remaining narrow laboratory hanging0xB3A with `furn_de_tapestry_07`
at scale0.65. All seven cloths now centre on complete wall bays. Read-only native
geometry and the original upper-floor view show the top rope loop meeting the
sloping timber face, not an arbitrary plaster point or the ceiling underside.
Use the original upper/basement hook height about225.16 above the floor and fit
each loop to that timber surface, with a small2-unit mounting penetration.
Correct the heights/depths of the six previous replacements. Move workshop
hanging0xB4F from the open stair-side edge (no wall/backing) to the full north
wall bay centred atX256. Architecture and stairs remain unchanged.

TESTED source/content/RU/EN, actual meshes, floor/prop supports, door sweeps,
all wall-shelf/furniture pairs and all seven cloth surfaces/centres/rope fixings.
The old shelf intersection is a reproduced negative control. Nine final native
views reviewed. The bounded addon delta is13 DATA changes, plus NAME/XSCL on
the replaced laboratory hanging; no added/deleted references or outside-Mages
record changes. Detailed whole-guild circulation, normal NPC traffic, full
quests and full-profile save/load acceptance remain UNTESTED / DEFERRED.
[Receipt](../assets/mages_fixes_20261119/receipt.json) ·
[Shelf/chest correction](../assets/mages_fixes_20261119/shelves-and-chests.jpg) ·
[Original hanging](../assets/mages_fixes_20261119/native-upper.jpg) ·
[Corrected laboratory hanging](../assets/mages_fixes_20261119/laboratory-tapestry.jpg).

### Dining shelves, wall cupboards and prepared food · 2026-11-19

DECIDED / IMPLEMENTED / installed. Seat the four small vessels on the actual
boards of the serving shelves; move the two wide glass bowls to the broad top
of the washing-area cupboard. Hang both original cupboards with their open
backs against the east wall: goblets beside serving, wooden utensils beside
washing. Preserve their inventories and faction ownership.

Use the existing closed dining-table mesh for the serving sideboard. Arrange
bread, comberries, two cooked hound-meat portions and two cooked crab-meat
portions on the alabaster platter. Move its drinking vessel to the table corner.
A separate redware platter carries two scrib jerky portions and a scuttle pie;
these use the existing insect-food category that restores Magicka. Add eight
placed references total: one platter and seven food items, all Guild-owned.

The two cooked-meat IDs already belong to the shared cooking catalog. Cities
provides static INGR definitions of those same IDs for placed-world references,
cloning precisely the existing native templates and reading names from shared
RU/EN localization. Existing cooking LOAD registration and optional food-effect
authority remain unchanged; no new recipe, effect, model or balance value.
Architecture, stairs, NPCs, laboratory, merchant stock and quest data are unchanged.

TESTED actual-mesh support/backing and intersection checks, food-to-food
clearance, source metadata, canonical cooking templates and RU/EN names. Four
native OpenMW views reviewed. The addon delta is18 existing placement changes
(one also selects the closed table), eight new references and two static food
records with RU overrides; all other cell/actor/pathgrid records are unchanged.
Eating after pickup, cupboard activation, full-profile save/load and detailed
whole-guild circulation remain UNTESTED / DEFERRED pending manual review.
[Receipt](../assets/mages_dining_20261119/receipt.json) ·
[Serving](../assets/mages_dining_20261119/serving.jpg) ·
[Shelves](../assets/mages_dining_20261119/shelves.jpg) ·
[Serving cupboard](../assets/mages_dining_20261119/serving-cupboard.jpg) ·
[Washing cupboard](../assets/mages_dining_20261119/washing-cupboard.jpg).

### First-floor entrance and consultations · 2026-11-19

The entrance-desk portion below is superseded by the user rejection and removal
recorded in “Entrance desks removed after review”; the other corrections remain.

DECIDED / IMPLEMENTED / installed after user screenshots246–250. Remove the
backwards Mages shield decoration0xB29, the entrance bookcase0x3500 and the empty
scroll rack0x644. Retain the four ordinary Guild-owned books and arrange them
in two low stacks on two compact writing desks along the west reception wall.
Each desk has its own chair, inkwell and quill. A third new chair faces the short
west end of Marayn's original table, clear of his stationary post; the table,
source books, candle and writing objects remain at their previous installed positions.

Align both pairs of consultation benches atX0/256. Their complete-mesh central
gap is95.71 units in each row, versus56.66 north and25.18 south. The four benches,
lectern and Ranis's consultation post remain. Detailed native walking/seating
stays deferred to the agreed final circulation review.

Explicit user instruction overrides the earlier preservation of the Balmora
Guild supply chest: delete only native reference0x70562 (`com_chest_02_mg_supply`)
and its local refillable supplies. It contains ordinary scrolls, potions,
leveled wizard books and lesser soul gems, with no attached script or named
quest item. Do not rehouse that inventory. The shared container record, other
Guild supply chests, merchant stock and quest objects remain unchanged.

TESTED source/content/RU-EN, floor/prop supports, complete furniture/wall pairs,
124 door poses, both bench-end gaps and independent writing-clutter meshes.
The old south row is a negative control. Five native camera views reviewed.
The bounded addon change affects only the Mages CELL: three own refs omitted,
one native supply ref deleted, nine refs added (two desks, three chairs, four
writing items), four book placements and four bench placements changed. Two
upper books use slightly smaller scales to fit their supporting volumes.
Architecture, stairs, doors, NPCs, pathgrids, laboratory and dining remain
unchanged. Actual new-chair sit/rise, bench use, collision-enabled walking,
full-profile save/load and NPC traffic are UNTESTED / DEFERRED.
The broader installed-source suite stops at an existing XSCL/source mismatch
on five `furn_de_tapestry_04` references0x7631E/1F/20/21/24. The same five
mismatches occur in the preserved pre-task addon; no new mismatch is introduced.
Focused Mages provenance and the bounded before/after comparison pass. Leave
that unrelated source-check issue for a separate task.
[Receipt](../assets/mages_reception_20261119/receipt.json) ·
[Entrance desks](../assets/mages_reception_20261119/entrance-overview.jpg) ·
[Consultation aisle](../assets/mages_reception_20261119/benches.jpg) ·
[Marayn's table/chair](../assets/mages_reception_20261119/writing-table.jpg).

### Entrance desks removed after review · 2026-11-19

DECIDED / IMPLEMENTED / installed. The user rejects the two entrance writing
stations because they obstruct the doorway/post passage. Remove both desks,
both associated chairs and all decoration carried by them: two inkwells, two
quills and four ordinary Requiem-added books. No relocation/replacement in the
entrance. This supersedes only the two-desk part of the preceding first-floor
revision. Keep the chair at Marayn's existing table and the aligned benches.
The previously removed bookcase, scroll rack, shield and supply chest stay absent.

TESTED content/RU-EN and exact bounded delta: twelve own references removed;
every retained reference, other cell and architectural/NPC/quest/stock record
is byte-identical to the prior installed version. Two native camera views
reviewed; one overview saved. This confirms the removed obstruction visually,
not ordinary walking, NPC traffic or remaining furniture use; those remain
UNTESTED / DEFERRED. No gameplay/balance/dependency changes or save migration.
[Cleared entrance](../assets/mages_entry_clear_20261119/entrance-cleared.jpg) ·
[Receipt](../assets/mages_entry_clear_20261119/receipt.json).

### Open consultation entrance and staircase asset study · 2026-11-19

Historical door-only/stair-study stage, superseded by the installed trial below.

DECIDED / IMPLEMENTED / installed. Remove only first-floor consultation door
leaf0x55F, retaining jamb0x55E and its complete arched opening. The other three
internal doors, every room/wall/post/beam, all three flights and the pathgrids
remain unchanged. The doorway is permanently open; no replacement furnishing.

TESTED exact one-reference removal, unchanged retained/outside-cell records,
content/RU-EN, focused support/furniture geometry and93 remaining door poses.
Two native views reviewed from reception and the consultation hall. Ordinary
collision-enabled passage, NPC traffic and full-profile save/load are UNTESTED.
[Open entrance](../assets/mages_open_hall_20261119/open-door-from-entry.jpg) ·
[Hall side](../assets/mages_open_hall_20261119/open-door-from-hall.jpg).

INSPECTED ONLY, not an approved/installed staircase replacement: search the
three existing masters and inspect19 Hlaalu stair records/meshes. The stock
`in_hlaalu_room_stairsl/r` still include room walls/ceilings. Tamriel Data has
open alternatives already available through the existing master:

| Asset | Visible assembly | Local bounds |
| --- | --- | --- |
| `T_De_SetHla_I_Stairs_L_01` | Flight with the upper landing/opening frame, without the upper room enclosure. Mirrored/right and other framing variants also exist. | X/Y±128; Z−251…7 |
| `T_De_SetHla_I_Stairs_L_02` | More exposed flight with raised edges; no upper landing frame. | X±128; Y−128…118.3; Z−251…23.1 |
| Current `in_hlaalu_hall_stairsl` | Flight plus the tall room enclosure/ceiling. | X/Y±128; Z−251…251 |

Seven native asset-study views cover the current hall piece, the stock room
piece and both TD candidates from opposite sides. These are temporary objects
in a disposable profile, never new placed references in the shipped addon.
Source masters/resources remain read-only. The19-mesh inventory and seven
height-profile comparisons are retained as evidence. Matching footprint is
not a drop-in acceptance: the L01 upper frame differs from current walking
surfaces by up to183.24 units at sampled locations; the L02 sample also loses
some supported positions. Study these as candidates, not certified replacements.

Recommended next design step: use L01 as a candidate for a full-bay open stair
assembly and review its floors, top/bottom ports, ceiling, side closures and
supports across all four served levels. Existing exterior boundaries and
private-room partitions still need walls where appropriate. Before installing
any replacement, apply complete stair-chain geometry, visible/collision and
native up/down walking acceptance; do not infer it from the isolated model views.
[Open L01](../assets/mages_open_hall_20261119/TD-open-L01-back.jpg) ·
[Open L02](../assets/mages_open_hall_20261119/TD-open-L02-back.jpg) ·
[Receipt](../assets/mages_open_hall_20261119/receipt.json).

### Open stair assemblies and full consultation opening · 2026-11-19

Historical L01 trial. The screenshot-driven M01 correction below supersedes
its stair-model choice and its pending side-surface acceptance.

DECIDED / IMPLEMENTED / installed trial, awaiting the user's visual acceptance.
Remove consultation jamb0x55E as well as the already omitted leaf0x55F. The
opening now runs between the existing corner posts. Replace all three flights
0x540–542 with existing TD `T_De_SetHla_I_Stairs_L_01`, at their original poses
and native scale. Each assembly occupies its complete two-level256×256 bay;
there is no new connector landing, shortened flight or room replan.

The open TD model retains the landing frame and low stair edges, but lacks
the former upper room box. Add native TD `Ceiling_01` caps0x3590–3592 at
flightZ+128 and full `Floor_01` lower decks0x3593–3595 at flightZ−128. A bare
model substitution loses the visible lower entry deck and the upper roof.
Remove the two separately authored public hall-facing panels0x55D/0x560 at
(-256,-128,-128) and(-256,-384,-128): otherwise they conceal the new openness.
Exterior walls, private partitions and corner posts remain. The model's lower
landing frame is retained; this is not a completely rail-free staircase.

TESTED bounded binary/source delta: only these three removals, three stair
NAME changes and six new placements. All other refs, cell headers, outside-cell
records, NPC/quest/merchant data and pathgrids are unchanged. No dependency
asset or record modified; no new masters or localized names. RU differs only
in the EN master's recorded filesize. Installed EN/RU/CEL match the reviewed
stage byte for byte.

TESTED actual visible and explicit collision geometry:726 roof probes,
336 entry/exit joins,315 tread-width points and2592 exterior-envelope
comparisons. Minimum sampled headroom216.80; maximum visible-tread/ramp
difference16.00 units. Missing-cap and missing-lower-deck negative controls
reproduce those omissions. These samples do not replace native visual review.

TESTED in isolated OpenMW0.51: eleven final views of all four served levels,
including both ends, side/underside, floor openings, roof/beam joins and posts.
The actual PLAYER completed all six continuous walk legs, up and down every
flight, with ordinary controls and normal collisions, without intermediate
teleports. Actual actor half extents29.28×28.48×66.5; native render/collision
roof probes150/0 failures. Early fixture routes hit existing workshop/library
desks; correct the routes around them, without moving furniture or NPCs.
After removing the extra hall panels, repeat the complete six-leg chain.

UNTESTED / DEFERRED: user acceptance, simultaneous NPC traffic, other actor
sizes/rigs, ordinary full-profile save/reload/quest playthrough and exhaustive
furniture use. The earlier detailed furniture-route deferral still applies.
[Open hall](../assets/mages_open_stairs_20261119/wide-hall-opening.jpg) ·
[Basement opening](../assets/mages_open_stairs_20261119/basement-stair-upper.jpg) ·
[First-floor stair side](../assets/mages_open_stairs_20261119/middle-stair-lower.jpg) ·
[Grid](../assets/mages_open_stairs_20261119/grid.svg) ·
[Evidence and limits](../assets/mages_open_stairs_20261119/receipt.json).

### Stair side panels and basement guardrail · 2026-11-19

DECIDED / IMPLEMENTED / installed trial after the user's three screenshots.
The previous L01 includes a tall one-sided plaster rectangle beside the flight:
it obstructs the front view and disappears from the reverse. Earlier two-sided
triangle-intersection checks did not certify front-facing rendered surfaces.

Read-only source inspection confirms that the vanilla Balmora guild used
`in_hlaalu_hall_stairsr`/`in_hlaalu_hall_stairsl` (refs0xA3A6/0xDEC0), not a
separate wall-free flight. Cities now uses existing TD
`T_De_SetHla_I_Stairs_M_01` at the same three poses/native scales. It removes
the tall rectangular panel while retaining the opening frame and closed,
sloping lower infill. Low sides and the infill under the treads remain. M02
was rejected in the disposable stage because it omits the frame and exposes
the upper-floor join; it was never installed.

Add native `in_hlaalu_room_rail`, own ref0x3596 at(-256,-128,-128), yaw0,
native scale, along the first-floor basement opening between the retained
posts. Its bottom meets floorZ−251; the low guard spans the exposed side,
leaving the west stair entrance clear. Keep the prior separate ceilings/lower
floors, full bay reservations, all furniture/NPC/quest/stock data and pathgrids.
No dependency asset/record changed, no new masters or localized names.

TESTED exact installed delta: three stair NAME changes and one guardrail,
all retained poses/metadata and outside-cell records unchanged; RU master
filesize only. Installed EN/RU/CEL match the reviewed stage and the ordinary
profile resolves that EN addon. Content, room occupancy and focused refit
support/door checks pass. Stair probes cover726 roofs,336 ports,315 width
points and2592 envelope comparisons; min sampled headroom217.26, max visible/
collision step16.00. Add front-facing checks for both sloping outer sides and
both rail faces,36 rail support/barrier rays, and an old-L01 negative control
that reproduces the reported tall panel.

TESTED isolated OpenMW0.51: fifteen final views across all four served levels,
including reverse faces, floor/roof/beam joins and both guardrail sides. Six
continuous ordinary PLAYER legs pass every flight up/down with normal
collisions and no intermediate teleport; native roof probes150/0 failures.
UNTESTED: user acceptance, simultaneous NPC traffic/other bodies, full-profile
save/load/quests and intentionally jumping the low guard.
[Guardrail](../assets/mages_stair_sides_20261119/rail-from-hall.jpg) ·
[Reverse rail face](../assets/mages_stair_sides_20261119/rail-from-stair.jpg) ·
[Reverse stair view](../assets/mages_stair_sides_20261119/middle-side-reverse.jpg) ·
[Evidence, original refs and limits](../assets/mages_stair_sides_20261119/receipt.json).

### Galbedir workstation and screenshot cleanup · 2026-11-19

DECIDED / IMPLEMENTED / installed after screenshots252–255. Move entry rug
0xB2B to(-510,-172,-252), clear of post0x566. Remove only the own decorative
starchart0x650 and bedroom painting0xB18 (`Striders in the Dustlands`). Put
round enchanting table0x63A at(151,-620,34) in the curved window niche, with
mat0x63B at(151,-620,63). Move Galbedir's native desk0x5F5D5 to(307,-260,58),
yaw90, along the straight east wall, clear of its projecting floor trim.
Rigidly move its complete16-ref group, including the desk, quest gems, platter,
guild history, candles and pot; preserve desk-local poses and source metadata.
Add native chair0x35A0 at(219,-260,42), yaw270, facing the writing surface.

The actual sit/rise check exposed a shared solver gap: `desk` records/meshes
were not recognised as work surfaces. The front entry could drive the capsule
into the desk. Extend existing `tableDistance` classification to desk tokens,
using the same checked lateral entry, support, reservation and rise pipeline.
No new animation, owner, balance value or registration.
[Shared seating contract](NPC_AI.md#single-seat-chairs-and-stools--2026-11-04).

TESTED exact bounded addon delta:19 pose changes, two own omissions, one chair;
all other refs, architecture/stairs/pathgrids, native metadata and outside
records unchanged. EN/RU content and actual mesh support/door/furniture checks
pass. The old rug intersects post0x566; the new rug clears all posts. Four
shared Lua solver/bridge/tavern/cushion suites pass; the old desk detector fails
the new regression. Isolated OpenMW0.51 confirms8 approach admissions (four
directions on standard/beast rigs), two real sit/rise cycles and grounded
exits. Seven final layout views reviewed. Installed EN/RU/CEL match the stage.
UNTESTED: full-profile PLAYER use/reload, all desk/chair combinations,
simultaneous NPC traffic and normal quest play.
[Workshop](../assets/mages_workshop_20261119/workshop-overview.jpg) ·
[Writing chair](../assets/mages_workshop_20261119/writing-chair.jpg) ·
[Rug](../assets/mages_workshop_20261119/entrance-rug.jpg) ·
[Evidence and limits](../assets/mages_workshop_20261119/receipt.json).

### Galbedir desk and optical shelf shift · 2026-11-20

DECIDED / IMPLEMENTED / INSTALLED after the next workshop screenshot. Move
Galbedir's desk0x5F5D5 right in the reported view to(307,-484,58), yaw90,
with its complete16-ref group; move chair0x35A0 to(219,-484,42), yaw270.
Move optical shelf0xB4A left to(350,-256,120), yaw270, with stand, globe,
lens and ink vial0xB4B–0xB4E. Preserve both groups' local poses, ownership,
quest gems and container contents. The shelf occupies the middle of the
straight wall bay and clears its timber seams. No architecture, runtime,
balance or dependency changes.

TESTED:22 DATA-only reference changes in the task stage, no additions/removals,
all other records and metadata unchanged; RU overlay byte-identical. Existing
EN/RU content and furniture/support/door checks pass. The full shelf mesh
clears architecture; its old pose reproduces the intersections. Optical
tripod/globe relative fit is retained and visually reviewed. Isolated
OpenMW0.51 confirms8 admissions and2 real sit/rise cycles with grounded exits
on standard/beast rigs; four final views reviewed. Installed Mages CELL equals
the native-reviewed stage and the full addon equals a current-source rebuild;
a concurrent unrelated Eight Plates chair edit is retained in that rebuild.
User appearance acceptance, full-profile PLAYER/save-load and simultaneous
NPC traffic remain UNTESTED; exhaustive passage review stays deferred.
[Before](../assets/mages_workshop_shift_20261120/workshop-before.jpg) ·
[After](../assets/mages_workshop_shift_20261120/workshop-overview.jpg) ·
[Shelf](../assets/mages_workshop_shift_20261120/optical-shelf.jpg) ·
[Evidence](../assets/mages_workshop_shift_20261120/receipt.json).

### Ranis quarters and library furnishing revision · 2026-11-20

DECIDED / IMPLEMENTED / INSTALLED at the user's room-by-room review. Reuse
Ranis's existing cabinet and former bedside table as a corner wardrobe/wash
set in the empty northern recess. Add a water bowl and soap; retain pitcher
and towel, removing the redundant own wall shelf. Rotate the private bed and
pillow together to(-13,-478,293), yaw90; native-style `furn_de_r_wallscreen_02`
at(0,-350) shields its foot from the door. Restore the original large
`furn_de_r_table_07` at(192,-330), with its usable chair, two books, papers,
ink, quill, writing pouch, candle, bowl and a crystal ball in its tripod.
These initial table/rug and floor-incense positions are superseded by the
clearance follow-up below.

In the library, replace the empty native Masalinie desk's container appearance
with ordinary `furn_de_p_table_04`, retaining the placed reference; the source
base has no NPCO stock or script. Its unarmed writing chair reuses0xDE53 and
retains the original0.88 scale. Keep one `AB_Furn_DeMidTable04` by the south
wall with the astrolabe, candle and one reading chair beside it; remove only
the duplicate own table0x649. Both native chairs remain, with usable positions.

Retain all41 library BOOK references and their contents/ownership. Seventeen
closed books stand upright with spines toward the room. Group horizontal
bindings of matching size into piles, including the four original histories.
The sole open model, `bk_doorsofthespirit`, lies flat on the writing table.
Add two bundles of three blank OAAB parchment MISC rolls, which carry no
spell/enchantment, and a tripod crystal ball; reuse the decorative bottle.
Settle full prop footprints on the actual bevelled shelves/tabletops. The
placement audit now supports an explicit `cradleSupport` check for curved
objects resting on a surrounding rim, including raised/lowered negative
controls. This is validation only; no seating/bed/gameplay runtime changes.

TESTED:69 retained reference edits (66 DATA-only, three requested visual-base
replacements),17 additions and two own omissions; outside records, source
metadata, quest chest/reports, residents, architecture and pathgrids unchanged.
RU differs only by EN-master filesize. EN/RU content, complete furniture/door/
floor/prop-support checks, loose-prop intersections, book-model orientation and
both cradle controls pass. Nine native views reviewed in OpenMW0.51. Three
chairs each complete a real sit/rise on standard/beast rigs:24 admissions,
six seated confirmations and six grounded exits. The final soap placement
also has a native close-up. Installed EN/RU/CEL equal the reviewed stage.
UNTESTED: user appearance acceptance, use of the bed after its move,
full-profile PLAYER/save-load and simultaneous NPC traffic. Exhaustive passage
review remains deferred as requested; architecture/stairs were not changed.
[Room](../assets/mages_upper_rooms_20261120/ranis-overview.jpg) ·
[Bed/screen](../assets/mages_upper_rooms_20261120/ranis-bed-screen.jpg) ·
[Wash corner](../assets/mages_upper_rooms_20261120/ranis-household.jpg) ·
[Books](../assets/mages_upper_rooms_20261120/library-books-north.jpg) ·
[Writing table](../assets/mages_upper_rooms_20261120/library-writing-table.jpg) ·
[Receipt and limits](../assets/mages_upper_rooms_20261120/receipt.json).

### Upper-floor table clearance and book rows · 2026-11-20

DECIDED / IMPLEMENTED / INSTALLED follow-up to the user's screenshots. Move
Ranis's large table to(220,-550), its chair to(220,-445), and translate all
twelve tabletop/support props rigidly with it into the marked southern bay.
Move the rug beneath that working group and omit only own floor incense0x653.
The bed, privacy screen, wash corner and door retain their previous poses.
Shift the library writing table, chair and seven props32 units west, away
from the stair arrival: table(-292,39), chair(-292,-52).

Keep all17 closed upright library books, with spines toward the room, in six
contiguous rows against the cabinets' inner side panels. Use the actual cover
thickness and tapered panel surfaces: cover gaps under0.026 units and nearest
side contacts under0.09 units. Horizontal piles and decorative items retain
their poses. This is authored placement data only; runtime seating, architecture,
stairs, quests, residents, stock and reference metadata are unchanged.

TESTED:41 DATA-only reference edits, one own omission, no additions/base
replacements; RU master-filesize-only delta and unchanged CEL. Content,
furniture/wall/door/floor/support checks and loose-prop clearance pass. All six
book rows clear their panels; pushing their end books2 units into the panels
fails the negative controls. A static133-high,60-wide corridor from the fully
open private door around the screen to the bed's east long side clears actual
visible/explicit collision geometry at261 samples, with3132 perimeter floor
samples. This is a geometric check, not native movement confirmation.

UNTESTED: ordinary OpenMW door-to-bed walking and actual use of the two moved
chairs at their new positions; native window control was unavailable in this
session. Earlier seating/photos apply to the earlier arrangement. User visual
acceptance, bed use, full-profile PLAYER/save-load and simultaneous traffic
remain pending. No architectural/stair change or complete-stair acceptance is
claimed. [Current receipt and route](../assets/mages_upper_spacing_20261120/receipt.json).

### Washstand access and Ranis bookcase · 2026-11-20

DECIDED / IMPLEMENTED / INSTALLED from the user's next screenshots. Move the
dormitory wash table and its complete water/pitcher/soap group beside the
wardrobe, to(-550,-349), rather than across its front. Move Ranis's washstand
and settings80 units south to(297,-140); separate the towel another7 units
from the bowl. Both wardrobes and the concealed Ajira report retain their
exact placed identities, poses, contents and metadata. Reserve80 units of
standing/activation depth ahead of each wardrobe; these are native containers,
not animated hinged DOOR references.

Place one full-size native rich bookcase at(310,-325), yaw90, against the east
wall's projecting timbers. It replaces only the own wall hanging0xB6E. Ten
ordinary closed lore books form six tightly packed upright bindings against
the side panels, spines facing west into the room, and two horizontal piles.
Add a tripod crystal ball, hourglass, paper stack, loose paper and two blank
nonmagical parchment rolls, all owned by Ranis. No skill/spell book or new
base record is introduced. Retain the private bed/screen, worktable/chair and
their corridor. The bookcase back clears the column's full mesh.

Also correct the public library's two inherited pots0xDE66/0xDE67, which were
missed by the earlier loose-prop check because it considered only authored
changed/additional refs. They now stand at opposite ends of their original
shelf, with over6.7 units between each pot and the unchanged history-book pile.
Their source names, ownership, scale and other metadata remain exact.

TESTED:11 DATA-only edits,18 owned additions and one own hanging omission;
all other installed records, native metadata, quest/stock/resident data and
architecture/pathgrids are unchanged. RU changes only the EN-master filesize;
CEL is exact. Mages provenance/full furniture/door/floor/support geometry,
all touched shelf/washstand props including inherited pots, two wardrobe-front
prisms, the earlier blocker/intersection negative controls, book orientation
and tripod cradle pass. Content checks distinguish public east-facing books
from Ranis's private west-facing books and expect the replaced hanging.
Only the reviewed Mages CELL and RU master size are installed, preserving
unrelated Fighters authoring being changed concurrently in another chat.

UNTESTED: native visual review, wardrobe activation and walking to the revised
wash corners; native window control remains unavailable. Earlier pending
ordinary door-to-bed walking, relocated chair/bed use, full-profile PLAYER/
save-load and traffic checks remain pending. No runtime, balance, dependency,
save schema or stair geometry change. [Receipt](../assets/mages_wash_shelves_20261120/receipt.json).

### Ajira reports and matching clues · 2026-11-20

DECIDED / IMPLEMENTED / INSTALLED at the user's request. Preserve both original
quest scroll references and their `ajiraReports` scripts. The flower report
0x5F5D8 lies on the common-bedroom floor at(-535,-525), yaw90, under wardrobe
0xDE88 with a small end exposed at its east-facing front. The mushroom report
0x5F5D7 moves from the laboratory basket to the dining crockery rack0xDE7F,
bottom shelf at(8,-577), yaw90, behind folded linen. Stack the three original
cloths0xDEBA..0xDEBC at(8,-551), leaving that scroll's ends visible. No new
barrels/sacks, item copies, inventory stock or other furnishing moves.

The user explicitly replaces the earlier barrels/sacks/stair clue with this
dining hiding place. The old report-to-basket/source-wardrobe local-offset
invariant is superseded for these two refs; retain source identity, metadata,
enable/disable script, journal/reward requirements and item removal exactly.
Masalinie's wardrobe clue and Marayn's earlier sighting of Galbedir carrying a
scroll remain valid and unchanged.

The existing Cities builder supplies two native Galbedir/Ranis INFO text
overrides plus their six existing Requiem persuade/bribe/intimidate successes.
Copy the complete native/own social INFO fields and change only NAME text;
do not bypass disposition, faction/journal/Choice conditions or reset/result
scripts. Pair own successes to canonical `speechcraft_source_ru.json` text,
not generated ordinal IDs. Requiem's main addons/runtime are read-only in this
task. Base clue text follows the native Morrowind topic language, so the active
RU profile remains localized without configuration changes; explicit English
and Russian variants are supplied, with forced RU in the Cities translation.
Load Cities after Requiem/RU; the actual active order resolves all eight new
Russian replies. The normal INFO links and social runtime lookup IDs remain.

TESTED:five DATA-only ref edits, no added/removed refs or base records; one
DIAL/eight INFO text overrides per addon, record-count/master-size headers
only, all other records/metadata exact. RU/EN text and all eight copied native/
social conditions/results pass; missing-success and changed-result controls
fail. Actual meshes support both scrolls/cloth pile, exclude prop/wardrobe
penetration and expose clear static pickup rays within125 units of ordinary
standing eyes. Controls reject the old laboratory location and a scroll raised
into the wardrobe. Full refit/content checks and actual winning load-order
clues pass. These are static/source checks, not in-engine quest completion.

UNTESTED: native pre-quest hiding, appearance after quest start, ordinary pickup
of both scrolls, handing them to Ajira/rewards, save/load and English native UI.
Native window control remains unavailable. Earlier Galbedir scene/guide travel
and furniture/traffic acceptance remain pending. No runtime, balance, dependency,
stair/architecture or save migration change.
[Receipt and replies](../assets/mages_ajira_reports_20261120/receipt.json).

### Current installed arrangement

DECIDED / IMPLEMENTED. The original Balmora guild cell has a furnished basement and three storeys. Each level is four native Hlaalu modules long and three deep (1,024 × 768). Three staggered native-scale TD open stair assemblies, with separate lower floors and upper ceilings, connect them. The original street entrance and four incoming guild-guide services lead to reception.

| Level | Layout and residents |
| --- | --- |
| Basement | One dining table seats seven. A separate closed sideboard holds bread, comberries, cooked meat and an insect-food platter. The goblet cupboard hangs by serving; the wooden-utensil cupboard hangs by washing, with two glass bowls on top. The old sleeping room behind the internal door houses Ajira's laboratory: three original portable tools on the central table, the calcinator tucked below its edge, three open bookcases for reagents/basic apparatus, a west wash stand and merchant stock. |
| First | Reception keeps the entrance/post passage clear: the rejected writing desks/chairs and earlier bookcase/empty scroll rack are removed. A full opening between corner posts leads to consultations; both door and arch are removed. The two public stair-facing panels are also removed; a low native Hlaalu guardrail protects the exposed side of the basement opening. Ranis stands at the original guild lectern with an open Alchemist's Formulary and four aligned benches leaving a central aisle. Marayn's original table has a chair at its west end. The local Guild supply chest is removed at the user's request. |
| Second | Galbedir's round enchanting table occupies the curved window niche; her original writing desk and quest gems sit farther right along the straight east wall with a usable chair; the optical shelf is centred in the adjacent bay to the left. The large starchart and bedroom painting are removed. Activating the OAAB mat at the worktable opens personal Requiem enchanting, recharge and disenchant. Two Dunmer bunks face west and the third occupies the opposite wall. The wash table stands beside the original clothes closet, leaving its front clear; added personal trunks and screen are omitted. |
| Third | Masalinie, Estirdalin and Sharn stand in the library, which retains Sharn's original book chest. The plain writing table and chair are set back from the stair arrival; the instrument stand and one reading chair sit by the south wall. Closed upright books form tight rows against the cabinet sides, spines facing the room; horizontal books form piles, with blank parchment and a crystal ball between them. The two pots clear the history-book pile on their original shelf. Ranis has a wardrobe in the recess with its front clear, a washstand farther along the wall, a furnished private bookcase, a screened bed and one large working table in the southern bay; the floor incense is removed. Native visual/walking/furniture acceptance remains pending. |

DECIDED / IMPLEMENTED. On the street side of the second and third storeys, two adjoining stock Hlaalu room pieces follow the exterior ellipse. The floor extends up to 86 game units beyond the old wall. Galbedir’s workshop has one central window. In Ranis’s private quarters the three windows turn with the wall above a continuous timber sill. The round enchanting table is centred in the curved window niche; the writing desk stands along the straight east wall. Both niches are open to the room. Their floor, plaster, trim and wood use the stock texture paths.

TESTED in OpenMW 0.51. A character walked past the existing furniture, beyond the former wall and back into each room. The geometry check samples both sides of the tile joint and compares the curved wall, floor and ceiling against their collision. [Ranis’s three windows](../assets/requiem_cities/balmora_mages_ranis_bay.jpg) · [Galbedir’s workroom](../assets/requiem_cities/balmora_mages_galbedir_bay.jpg).

The seven residents use their original references and stationary daytime posts throughout the layout review. The Cities schedule overlay withholds their routines and overnight visitors. Two bunks retain their original references, pillows and guild ownership. All quest stock, both hidden reports, the two guild markers and the gems on Galbedir's desk retain their master identities. The flower report peeks from under the common wardrobe; the mushroom report is behind folded linen on the dining crockery rack, with matching Galbedir/Ranis clues. Her native quest script uses the new visit and return coordinates.

The earlier furnishing pass drew on four BCOM 3.3.0 interiors. Cities uses placed objects from its existing masters. The November16 circulation correction removes the dormitory's added personal chests, screen and floor baskets; clean linen, water jug, basin and soap remain. The November19 review also removes the painting. On the street-facing floors, the interior windows follow the new facade. [BCOM dormitory reference](../assets/requiem_cities/bcom_mages_bunks_reference.jpg) · [Cities bunks](../assets/requiem_cities/balmora_mages_bunks.jpg) · [Washstand](../assets/requiem_cities/balmora_mages_washstand.jpg).

Marayn has papers and a waiting bench in reception. A map of Tamriel hangs behind Ranis’s lectern. Ajira keeps samples, labelled jars and ingredient stock together in the open laboratory cabinet; the former separate wall board and added floor fern are omitted. The dining room has a place to wash dishes and store crockery. Galbedir keeps her optical lens and crystal ball together. The library shelves mix closed upright books on magic, belief and cosmology with piles of flat volumes, blank parchment and a crystal ball. Ranis keeps her candle and books on the large worktable, with the cupboard and washstand together in the recess. [Consultations](../assets/requiem_cities/balmora_mages_consultations.jpg) · [Library](../assets/requiem_cities/balmora_mages_library.jpg) · [Ranis's room](../assets/requiem_cities/balmora_mages_ranis_bedroom.jpg).

TESTED in OpenMW 0.51 for the furnished guild. Each of the seven dining chairs was used and vacated individually. All six bunk berths and the private bed were occupied at the same time in a controlled furniture check. Activating Galbedir’s work surface displayed the personal Enchant, Recharge and Disenchant menu. [Laboratory](../assets/requiem_cities/balmora_mages_lab.jpg) · [Bunks](../assets/requiem_cities/balmora_mages_bunks.jpg) · [Enchanting menu](../assets/requiem_cities/balmora_mages_enchanting_menu.jpg).

TESTED after realigning and furnishing the dormitory. The player walked through the swing door, across the room and along both aisles between bunks. In a separate furniture check, six residents lay on their assigned mattresses simultaneously, including all three upper berths. Daily routines remain deferred during the layout review.

The Cities enchanting activator takes its mesh from OAAB Data. Its localized name and activation belong to Cities. The existing personal enchanting menu supplies all three actions and their usual requirements. Galbedir's service dialogue remains a separate entry point.

Rebuild with `python3 tools/build_requiem_cities.py`. The optional geometry check uses NumPy and the stock Hlaalu room corners, side, centre, post, doorway, jambs, walls, load door and `in_hlaalu_hall_stairsl` in one directory. Run `python3 tools/build_requiem_cities_side_room.py DIRECTORY --check` to compare the exterior shells and the interior bay pieces and trace 5,400 sightlines per guild from the interior flights and landings with room doors open.

<a id="custom-exterior-study"></a>
<a id="upstairs-side-room"></a>
<a id="street-frontage-office-and-lower-hall"></a>

Earlier prototypes and their screenshots are recorded in the [development changelog](../CHANGELOG_DEV.md).

## Balmora Fighters Guild

2026-11-28 — DECIDED / IMPLEMENTED / INSTALLED: fit the existing4×3 interior
to its exterior, keeping three above-ground storeys and the basement. The
interior load door/jamb move from(168,192,0) to(168,−64,0); its arrival moves
with it. An own mirrored whole native doorway corner retains the second outside
wall, and the former opening is closed with the ordinary full side module.
The writing table/chair and all supported writing props move32 units in X and
128 in Y to the closed former-door bay, clearing the new arrival and the
middle stair departure. Their native IDs, contents and ownership are retained.

The Fighters-only exterior gains256 units at the far end and128 at the rear.
Its alley-side plaster shoulder gains36 units above the unchanged low footing,
with another12 at the upper crown. Plain bands extend without deforming window
panes or the entrance portal; render and collision share the same split/remap.
The upper landing's end post becomes an own half-column against the facade,
closing its back and retaining the original inner profile/placement. Its old
outside half no longer protrudes through the building. Mages geometry and all
other interior CELL records are unchanged. The Fighters entrance pathgrid goes
around the writing group; the adjacent street nodes/links go around the enlarged
body and front corners, with heights taken from the existing graded LAND.

TESTED geometry:2639 floor probes and17449 architectural vertices covered by
the exterior roof;0 missing/outside/high results,42 entry/old-opening/side-wall
render/collision checks,120 terrain-height lane probes (minimum77.17 units per
height slice;59.44 for the common standing envelope), and265 pathgrid clearance
checks. The same gate rejects the pre-correction exterior with418 roof misses
and64 high samples. Fighters furnishing/support checks and the full three-flight
assembly pass. Native load-door transitions both ways, the upper dorm door's
closed/open states and the exterior lane's ordinary two-way walk pass. Whole
stair-chain up/down/basement/return walk passes6/0; the changed table/chair/two
writing-bag approaches and return pass5/0. All use ordinary movement and full
native actor bounds. Above/below/side photographs of all three flights show
their enclosures, openings, posts and beam joins. Native resident traffic,
full furniture-use cycles and current-save reload remain UNTESTED.
[Geometry receipt and native evidence](../assets/fighters_fit_20261128/README.md).

DECIDED / IMPLEMENTED. The Fighters Guild occupies the opposite side of the lane. Its three-storey shell has a raised entrance surround of its own. The upper street doors and gallery are removed. The Cities overlay and exterior pathgrid follow the two surviving entrances. [Guild facades](#balmora-guild-facades).

| Level | Interior |
| --- | --- |
| Basement | Three archery targets, including a pair in the former chest corner. Two iron swords hang by their guards on the north-wall rack, clear of the stair approach. Both training mats and dummies remain. |
| Street | Wayn has one repair table with hammers. The waiting bench follows the east wall. The records cupboard hangs on the south wall, with its bottom 80 units above the floor and the guild charter on top. The plaster closes its open back. The Master-locked armoury has three iron swords displayed edge-on with their guards spanning both upper rails. |
| Second | The open mess has four dining places. The serving table beside the water keg carries bread, meat, kwama eggs, saltrice and scrib jerky. |
| Third | An unlocked door turns across the side of the landing and opens towards it. Each bunk has a chest against its foot and a furnished bedside table. The shared washstand has a pitcher, soap and a floor bucket. Hasphat keeps his original large chest beside his table and the small chest on its shelf. Eydis has a room-facing dresser with folded cloth and a brush, plus a candle table and basket. |

2026-11-25 — IMPLEMENTED / INSTALLED the raised reception cupboard. TESTED
its height, backing and charter support against the installed meshes and
inspected the result in OpenMW. [Raised cupboard](../assets/fighters_review_20261125/reception-cupboard.jpg).

2026-11-25 — DECIDED / IMPLEMENTED / INSTALLED. The dormitory jamb now spans
the side bay centred at (680, −64). The top-flight mouth at (808, 64) opens
onto the landing. Both original private-room doors and all three flights retain
their positions. The large chest belongs to Hasphat and is unlocked in the
source master. The five sword points hang clear of the floor. For the iron
weapon meshes, local +Y points down and the crossguard spans the rack depth.

TESTED in an isolated OpenMW 0.51 profile against the installed addons.
All 63 physical approach, return and landing checks passed, including all six
berths. Each flight was walked in both directions. Saved views include both
door states and all three flights from above, below and the side. Loading a
current test save restored the open dormitory door and both Hasphat chest
references. Ordinary resident traffic and complete furniture-use cycles remain
UNTESTED for this layout. [Room views and checks](../assets/fighters_review_20261125/README.md).

Historical layout and checks follow.

2026-11-22 — screenshot review of all four levels, DECIDED / IMPLEMENTED /
INSTALLED / TESTED bounded scope.
The latest user instructions supersede the previous ornate Hasphat bed and
blanket stock-preservation choice for the explicitly rejected placements.
Use the original plain `active_de_p_bed_10` for Hasphat. Both private singles
have an explicit0.9 instance scale (about203×104 units), keeping real bedside
and cross-room approaches clear; no actor or gameplay clearance is reduced.
Retain both bedroom owners/bed identities, add Eydis's personal drawers, two bunk-side tables with
candles, move the two original foot chests beside the bunks, and give each
basin a small pitcher with one shared bucket. Enclose the existing top-flight
opening with a normal unlocked Hlaalu door/jamb. Keep both original end posts,
the two private-room doors and all three original flights.

At street level remove the guild supply chest placement entirely, plus the
store's torch, flame emitter and bracket, plus its ceiling lantern and rope. Lock the store's existing door at native difficulty100, resolved as
Master by the existing Security configuration. Add OAAB standing weapon rack,
native spear holder, plain iron weapons and a wall shelf with arrows. Reception
gains a waiting bench and a records cabinet in the former public weapon-rack
bay. No service/NPC, lockpick or item-balance changes.

The mess gains a supported serving table with bread and meat. Two food bags and a
barrel occupy the corner by the wine shelf; remove the rejected plain urn and
three excess sacks from circulation.
Keep the B-flight exit and the rear dining bypass clear, including the basket;
omit the extra own bench rather than blocking that bypass. Remove the two
empty open crates and the surplus own weapon crate from the basement, move
the two native weapon-stock crates into supported armoury stacks, and put the
bucket/stool at the wall drinking corner. Other surviving stock, contents,
locks, owners and scripts retain identity; only the two declared private-bed
scales change. No old-save migration or dependency
edits. TESTED: source/RU/EN and unique IDs; all three interior refit consumers;62
Fighters furnishings,124 door poses,2731 support contacts,822 covering-outline
samples and the complete stair assembly. Accepted isolated native cases total
64/0: street20/0, training6/0, mess15/0, upper17/0 and a final full stair chain6/0.
The mess/training/upper proofs remain exact on those unchanged floors after
the final reception-cabinet correction. Armoury lock100 is logged before an
explicit unsaved review unlock; lockpicking is UNTESTED. Normal NPC traffic,
complete use/sleep/sit cycles, full artistic stair-seam views and full-profile
save/reload remain UNTESTED. One current mess walking screenshot is preserved;
remaining CUA captures selected the launcher. The isolated test profile has
unchanged stock UI/camera/video startup errors, separate from the completing
physical audit scripts. See the linked receipt for failed iterations and limits.
[Current review evidence](../assets/fighters_review_20261122/receipt.json).

Historical state before this screenshot review —
2026-11-22 — furnishing clearance correction, IMPLEMENTED / INSTALLED /
TESTED bounded scope after the user reports wall-crossing rugs/mats, floating clutter,
blocked beds and storage in circulation. Preserve the approved room grid and
three flights. Turn and support both original practice mats; move every rug
clear of complete stair walls/plinths. Declare every visible loose prop's real
support, restore stranded bread/bottle/charter to tables, fix lantern ropes to
the roof and separate towels from basin rims. Remove the own anvil, redundant
weapon crate and central rest bench. Retain all current native stock/metadata;
the separate shared integrated-pillow rollout remains authoritative.

Eydis uses a normal narrower type10 bed in the right-hand bay of the same2×1
room. Hasphat uses the existing supported Tamriel Data single wooden bed
`t_bre_furnwi_bed_01b`, with a west-side aisle, his table and small wall chest. His large owned room chest moves beside the training equipment; the
extra former-cellar chest stays in the armoury. The armoury has three supported
two-crate stacks and four separate chests in one rear-wall row; its native
leaf opens into reception, clearing access to the right-hand stock. Food bags
occupy the mess's rear-left wall; servings and all their clutter follow the
moved wall tables. Eydis's former small side table and its original drinks
now serve the training hall's west wall. The common dining table has four
usable seats and a rear aisle; the added end seat/plate are removed. Eydis's
leaf opens outward and Hasphat's inward, keeping their shared landing open.
TESTED:54 fixture/berth approaches, four floor returns and all six legs of the
whole stair chain,64/0 in accepted isolated PLAYER cases. Upper14/0, street17/0
and training9/0 are unchanged after moving only the mess table assembly's three
refs; final mess18/0 and whole chain6/0 were rerun. No native-stock deletion,
all non-pose metadata exact except the two declared bed bases. Expanded meshes,
93 door poses,822 covering-outline samples and complete stair assembly pass.
New native screenshots could not be captured after the computer-use tool
failed; normal NPC traffic, full sleep/sit/use cycles and artistic/seam-view
acceptance remain UNTESTED. The broad source guard still has the five known
Eight Plates XSCL mismatches, exact in the task baseline.
[Correction evidence](../assets/fighters_cleanup_20261121/receipt.json).

Initial trial before the furnishing correction above —2026-11-21,
DECIDED / IMPLEMENTED / INSTALLED, following the user's request to try the
revised plan in game. Preserve the footprint and all three
complete native flights. Remove both cellar hatches, its four room modules
and disconnected pathgrid loop. All105 prior native non-architecture refs,
every prior container, contents, owners, locks, scripts and scale are retained.
The former cellar's extra Hasphat chest is in the normal armoury rather than
crowding his2×1 bedroom; his original room chest, small shelf chest, bed and
table remain in that room. Both writing satchels now share Eydis's worktable.

TESTED bounded scope: source/RU/EN, furniture against walls/floors/door sweeps,
supports, complete connected pathgrid,5400 front-facing stair sightlines and
756 floor plus756 ceiling render/collision samples. In isolated OpenMW0.51,
the PLAYER walked street→second→third→second→street→basement→street with normal
collisions,6/0. Two earlier5/1 attempts retained a failed second-floor departure;
the final layout moves the common table away from the B landing, uses compact
chairs and relocates a grain sack. Keep those failed logs separate from final
acceptance. Bystanders are parked away and ordinary door activation is isolated
by the review's physical open-door poses. Native art/seam screenshots, ordinary
bedroom-door use, furniture cycles, full-profile NPC routines and quests remain
UNTESTED; user visual review still precedes exhaustive furniture/traffic checks.
[Implementation and exact limits](../assets/fighters_replan_20261121/receipt.json).

2026-11-20 — DECIDED / IMPLEMENTED. Both full-size tapestries use the original
guild's `furn_de_tapestry_06` (all32 original tapestry references use this base).
Replace the one Hlaalu-pattern hanging and centre both cloths on complete
training-hall wall bays, with their wooden brackets meeting timber. The two
small Fighters Guild crest plaques remain. TESTED: bounded source/RU/EN and
mesh checks; both final hangings inspected in OpenMW0.51. This is a decoration
change, with no room, stair, resident or service edits.

[Current room plan](../assets/fighters_review_20261122/current_plan.png)
([SVG](../assets/fighters_review_20261122/current_plan.svg)) shows all seven
main rooms, the street entry, private-room doors
and three connecting flights. It is generated from the current room grid and
partition openings, with selected actual furniture footprints. The street
floor's reception/issue, stock and repair areas are zones in one open hall.
Room roles describe the present furnishings; the diagram does not certify NPC
routines. [Checks and limits](../assets/fighters_replan_20261121/receipt.json).

The main levels use full256-unit Hlaalu modules and three stock flights on a
rotated4×3 floor plan. The five native residents keep their identities and AI;
four keep their posts, while Eydis moves to reception. The existing Cities
schedule binding points Eydis to her own added bed and binds both private
bedroom doors through the shared planner. Native beds, stools, quest and service
containers retain identity/ownership; no new route system or save migration.
The older [training photo](../assets/requiem_cities/balmora_fighters_training.jpg)
and pre-replan hatch tests are historical evidence, not current acceptance.

### Fighters Guild alternative layout — 2026-11-20

DECIDED by the user: remove the concealed cellar and give Hasphat a private
room of exactly2×1 standard modules (512×256, rotation allowed). This supersedes
the earlier design intent to retain a separate cellar and large private room.
2026-11-21 — DECIDED revision: no separate working office for Eydis. Her
worktable belongs in the reception hall, where she can receive visitors and
give assignments. The proposed second floor becomes one open mess/rest hall,
without the office partition or its door. Her private2×1 bedroom remains on
the third floor. This replaces the first proposal's3×1 office.

2026-11-21 — the user approves an in-game trial. The layout is now IMPLEMENTED
as described above; this section records the approved paper allocation.

| Level | Proposed role |
| --- | --- |
| Basement | One open training hall with two mats, dummies and the archery target; no hatch or further cellar. |
| Street | Open reception/issue, Eydis's worktable and Wayn/Fasile services; a normal3×1 armoury/store behind one door across the back of the floor. |
| Second | One open mess/rest hall with the shared table, buffet and wall benches. No dedicated office, partition or office door. |
| Third | Eydis's2×1 bedroom across the back-left two bays, Hasphat's2×1 room turned along the back-right side, and one shared sleeping/wash area with two original bunks (four berths). Both private doors open onto the common area. |

The proposal keeps the present exterior footprint, four main levels and
positions/entrance sides of all three stair bays. Four work posts stay on their
levels; Eydis's daytime post follows her desk to the street floor. Her existing
planner binding now uses her own bed. The original room/shelf chests stay with
Hasphat; the extra cellar chest is in the armoury, retaining his ownership.
Other cellar stock moves to ordinary storage/mess, preserving identity, contents, ownership,
locks and scripts. Cellar removal must handle its architecture, both paired
hatches and the disconnected pathgrid circuit together.

[Approved pre-implementation sketch, November21](../assets/fighters_layout_proposal_20261121/plan.png)
([SVG](../assets/fighters_layout_proposal_20261121/plan.svg)) is a paper drawing,
with schematic furniture. TESTED only for drawing readability, connected
module/door graph, Hasphat's two adjacent modules and retained stair-bay
positions. These checks do not verify body clearance, native doors, furniture
fit or complete stair assemblies. Implementation must repeat the full
architectural/stair inspection required by “Interior stairs and circulation”.
The archived drawing renders with `tools/render_fighters_guild_plan.py --proposal`;
the default command now draws actual installed furniture and door hinges.
The initial design pass changed no game data; the subsequent approved trial
is recorded above, with actual stock placement and separate test status.

## South Wall in Balmora — floor-plan proposal, 2026-11-25

2026-11-27 — DECIDED by the user: preserve the original first- and second-floor
footprints, without their proposed exterior enlargement. The original module
counts are13/8/6 for basement/first/second, derived directly from Morrowind.esm.
The earlier16/13/10 proposal below is superseded as the current candidate.
Basement widening is still requested; bedrooms and Habasi's room must use at
least two whole modules, while a one-bay store is acceptable. The redesign is
paused for review of the original building.

IMPLEMENTED an [original-game reference sheet](../assets/south_wall_original_20261127/all-floors.png),
using only Morrowind.esm records and original Morrowind.bsa meshes, with an
isolated source root excluding loose replacers. Wall cuts, large furnishings,
the two street doors, full stair bays and three key NPC positions are shown.
The upstairs rental room occupies two bays and contains one bed; Habasi has no
separate room. TESTED source-only inventory and13/8/6 counts; visually checked
the drawing. This reference does not certify native walking or staircase joins.
[Source receipt](../assets/south_wall_original_20261127/source.json).

The [exterior comparison sheet](../assets/south_wall_original_20261127/with-exterior.png)
adds the original `ex_hlaalu_b_10` shell in the same scale/orientation, anchored
at the lower load-door pair. Its first-floor wall section spans approximately
735.8×870.5 units, or2.87×3.40 bays; the complete model projection including
roof/base projections spans783.0×922.1 units, or3.06×3.60 bays. These are outer
width/depth bounds, not usable area or whole interior modules. The upper door
pair retains its approximately108-unit planar discrepancy; no stretching or
native fit acceptance is implied. TESTED source-only measurements and visually
checked the comparison; installed exterior inspection remains UNTESTED.

Historical PROPOSED drawing, revised27 November: a4×4 basement, Habasi's two-bay
office, three two-bay bedrooms and a one-bay store.
[Superseded three-floor sheet](../assets/south_wall_plan_20261125/revised-all-floors.png).

2026-11-25 — initial proposal. The drawings use the current interior grid,
256-unit storeys and both complete native 256 × 256 stair bays. The lower
hall keeps its tavern role. Two long tables, their benches, a counter and a
compact Hlaalu kitchen hearth occupy its existing three-by-three hall. A
two-bay washroom fills the unused space beside the lower flight and beneath
the middle floor. Its only door opens from the public lower passage.

Add one rear row of three complete bays to the first and second floors.
Downstairs in this new row, Habasi has a private receiving room, the central
bay continues the public hall and the other side holds the inn's stock.
Upstairs, a two-bay common bedroom contains one original type09 bunk and one
single bed, supplying three guest berths. Bacola has a separate one-bay room.
The original two-bay private rental room remains on the same side. Total
proposed guest capacity is four, plus Bacola's own bed. Per-berth rental and
NPC assignments await implementation. The existing shared planners remain
the integration points.

This proposal requires a rear exterior extension of approximately one module,
a roof covering the enlarged upper floor, and a kitchen chimney. The entry
plinth/porch correction below is also required. The rear
addition enters the hillside. A nearby house starts about 350 units beyond
the new rear grid edge, before allowance for the new facade thickness. The
lower street doorway anchors the survey. Matching the existing upper street
door to its native interior partner gives an approximately 108-unit planar
residual. Final upper portal/reveal and outdoor landing alignment therefore
remain part of exterior fitting. The drawings identify the proposed interior
grid separately from the measured current facade sections.

TESTED the paper arrangement with a 56-unit actor circle on a four-unit grid.
All 41 approach/door-side targets are connected with the doors open. The six
doors' 91 sampled poses each clear the drawn furniture, using a conservative
16-unit leaf-thickness envelope around the measured 14.15-unit mesh. The
stairs retain their whole bays and matching original upper/lower ports.
Native structural joins, door activation, both bunk berths, furnishing use,
resident traffic, rental/bathing and final exterior/LAND fit are UNTESTED.

[All floors](../assets/south_wall_plan_20261125/all-floors.png) ·
[Lower](../assets/south_wall_plan_20261125/lower.png) ·
[First](../assets/south_wall_plan_20261125/main.png) ·
[Second](../assets/south_wall_plan_20261125/upper.png) ·
[Exterior and slope](../assets/south_wall_plan_20261125/exterior.png) ·
[Drawing checks](../assets/south_wall_plan_20261125/plan.json).
Reproduce with `tools/plan_south_wall.py`; its compact read-only survey is
stored beside the drawings.

2026-11-27 — lower-volume correction after the user's review. The first plan
showed the above-ground outline without checking the complete lower footprint.
Seven of the fifteen lower bays lie outside that outline. Six hall bays,
G1–D3 (Г1–Д3 on the drawing), are beneath the hillside. A fresh 16-unit LAND
survey gives at least 184 units of ground above their proposed slab top Z=5.
The 128-unit radial XY / +64-unit Z sensitivity check retains about 19 units
of cover. These are calculated bounds under the stated registration. Native
construction acceptance remains UNTESTED.

KNOWN ISSUE at A4 (А4), the lower stair approach. Its proposed slab top is
about 51–52 units above the terrain. The existing house and entry steps cover
only 141 of 289 sampled points in this bay. This needs an explicit entry
plinth volume, designed jointly with the original `ex_hlaalu_dsteps_03`
ref0x001f0d and its lamps. A flat slab at Z=5 would cover part of the existing
steps. Exact plinth, step placement and collision fitting are UNTESTED. The
updated drawings identify the buried wing and this exposed bay. The earlier
41 paper routes and 546 door poses remain limited to their interior scope.
[Lower volume and hillside](../assets/south_wall_plan_20261125/lower-volume.png) ·
[Fresh survey and source hashes](../assets/south_wall_plan_20261125/lower-envelope.json).

2026-11-27 — historical A4 entry-wing variant, WITHDRAWN after the user's
clarification. The user's extension suggestion concerns the underground hall
wing. The A4 variant below came from an incorrect reading of that direction.
Add A4 to the first-floor footprint, giving it a 256 ×256 vestibule over the
exposed lower passage. The addition has one storey above the lower floor.
Move the lower street portal and the complete original porch/lamps by256
units towards local −X. The former outer doorway becomes an ordinary internal
opening. The existing proposed rear row is included in this variant.
The revised first-floor drawing uses the enlarged twelve-bay footprint.

TESTED all13 paper approach/door-side targets from the new entry, and the
retained room-door sweeps. The translated porch's XY bounding box clears the
surveyed neighbouring house bounds by about131 units. Native facade, porch,
portal/reveal and collision fitting remain UNTESTED. Exterior pathgrid and
settlement entrance points must follow the door during implementation.
This variant addresses A4. The six hall bays beneath the hillside retain
their calculated burial. A sideward strip towards the hall would cover three
of those six bays in projection.
[One-bay extension](../assets/south_wall_plan_20261125/entry-extension.png) ·
[Revised first floor](../assets/south_wall_plan_20261125/entry-extension-main.png).

2026-11-27 — PROPOSED extension towards the underground hall, matching the
user's clarified direction. Widen the exterior footprint by one256-unit bay
along G1–G3 (Г1–Г3). The added strip measures256 ×768 and covers three of the
six outlying hall bays in projection. D1–D3 (Д1–Д3) continue below the hillside.
Covering all six in projection would require two bays of extra width. The
diagram includes the previously proposed rear row; its main-body footprint
grows from11 to14 bays. A4 remains a separate porch/plinth fitting issue.

TESTED footprint counts against the saved plan and terrain bounds. The ground
across G1–G3 ranges from about189 to752 on the interior-relative Z scale.
The side volume therefore needs a massing study for its roof, exposed facade
and buried portion. Interior redistribution on this widened footprint and
native construction acceptance remain UNTESTED.
[Hall-side extension](../assets/south_wall_plan_20261125/hall-side-extension.png).

2026-11-27 — the preceding compact study follows the user's suggestion to use the
upper-left lower-floor area for the main tavern. PROPOSED a12-bay lower plan.
The two178-unit common tables and four full-size benches occupy A1–B2
(А1–Б2). Kitchen/counter work uses C1–C2 (В1–В2); the counter is two64-unit
segments long. The two-bay bath moves to C3–C4 (В3–В4), with its door opening
from the public passage in B4. The complete original L1 stair bay stays at A3.
Arrival follows A4→B4→B3→B2. The former six-bay hall wing is outside this
compact study. Its12-bay footprint lies beneath the previously proposed
main body except for the already identified A4 plinth/porch issue.

TESTED16 paper approach/door-side targets and91 door poses. Both tables,
all four benches, the public and service sides of the counter, worktable,
hearth and bath have connected approaches on the56-unit circle check.
The first trial blocked access behind the counter; moving the bath down one
row supplies a full public/work bay beside the hall. Native construction,
floor/ceiling supports, stove/flue alignment, furniture use and walking
remain UNTESTED. The combined drawing uses the previous main/upper drafts.
[Compact lower floor](../assets/south_wall_plan_20261125/compact-lower.png) ·
[Footprint comparison](../assets/south_wall_plan_20261125/compact-footprint.png) ·
[All three floors](../assets/south_wall_plan_20261125/compact-all-floors.png).

2026-11-27 — current revision follows the user's marked right-hand extension
and room-size correction. PROPOSED basement А–Г/1–4,16 bays.
The six-bay dining hall is at the upper left. Kitchen/counter uses Г1–Г2,
and the bath uses Г3–Г4. The complete L1 flight and its lower approach stay
on their common grid. Both original long tables and all four benches fit.

The first floor gains Г1–Г2, giving13 bays. Habasi occupies their two-bay
room. The former small office opens into a two-bay common receiving area.
The one-bay store В1 keeps its own door. The second floor gains Г1,
giving10 bays. Bacola's bedroom expands to В1–Г1,2×1. The shared
guest room is2×1, with its bunk and single bed; the private rental is1×2.
All three bedrooms therefore use two modules. Guest capacity remains four,
with Bacola's bed separate. These side additions are the draft massing choice
needed to fit the revised programme; roof/facade and slope fitting are pending.

TESTED47 paper approach/door-side targets and546 door poses across all three
floors. Checked each bedroom's actual rectangle is at least two modules,
Habasi's is two and the store's is one. Upper cells sit within the first-floor
footprint, and first-floor cells within the basement footprint. Native room
supports, facade/roof/LAND joints, full stair assembly, stove/flue alignment,
furniture use and resident traffic remain UNTESTED. A4 still requires joint
porch/plinth fitting.
[Current lower](../assets/south_wall_plan_20261125/revised-lower.png) ·
[First](../assets/south_wall_plan_20261125/revised-main.png) ·
[Second](../assets/south_wall_plan_20261125/revised-upper.png) ·
[All floors and footprint comparison](../assets/south_wall_plan_20261125/revised-all-floors.png).

## Clagius Clanler’s outfitter in Balmora

DECIDED / IMPLEMENTED in the original shop cell. The sales floor, upstairs workshop and cellar share a continuous pathgrid. Both street doors still lead to their original exterior destinations. The unmodified OAAB room supplies the angled sales floor and the two full landing bays at its straight end. Each bay meets a complete native 256-unit flight. The northern flight goes up to the workshop; its neighbour descends to a furnished landing. The cellar landing and main living area sit below the straight workshop wing. The facade and its street approaches retain their previous shapes. [Paper plan](../assets/requiem_cities/balmora_outfitter_stairs_sketch.png) · [Measured floor sections](../audits/BALMORA_BUILDINGS.md#где-действительно-пропадает-изгиб).

The bedroom has an ordinary owned Hlaalu door opening inward. The original personal bed, pillow and merchant containers keep their master references. The shop and rest packages share the same location. The two street doors retain their shop-closing schedule. The original hinged counter gate remains, and Clagius can leave his post around the end of the counter. The cutting table and delivery bench stand outside the route between the upper entrance and its landing.

The ground-floor entrance uses the original Hlaalu load-door frame and a pair of OAAB hall posts at the joint with room 26, following the same shop in BCOM. The two suspended type-04 shop lanterns and their cords are removed. Both rolls of cloth lie on the fixed counter to the left of the hinged gate.

The cellar extends one full module west. Clagius’s original bed fills the far end, with its headboard against the west wall. His washbasin and full bucket stand close to the bedroom entrance, with a pitcher, soap, towel and candle on the adjoining table. The private supper table and merchant chest occupy the middle bay. The Tamriel Data basin and bucket have existing Sun’s Dusk definitions for washing and water refills. [Cellar plan](../assets/requiem_cities/balmora_outfitter_wash_plan.png).

TESTED in OpenMW 0.51 with BCOM disabled. The counter leaf opened and closed, the player walked through in both directions and the cloth stayed on the fixed boards. Walked downstairs, opened the hinged bedroom door, targeted the basin and full bucket, reached both the foot and the exposed long side of the bed and returned to the street. At 23:00 the rest system reported Clagius sleeping in the relocated bed and both street entrances were locked. Using the Sun’s Dusk bathing menu and refilling a bottle are separate from these physical access checks. The earlier upstairs walkthrough, 3,600 stair sightlines and ten-day selection of the original owned bed also passed. [Washstand and bed](../assets/requiem_cities/balmora_outfitter_private_room.jpg) · [Entrance and open gate](../assets/requiem_cities/balmora_outfitter_counter_gate.jpg) · [Stairs](../assets/requiem_cities/balmora_outfitter_stairs.jpg) · [Exterior](../assets/requiem_cities/balmora_outfitter_street.jpg).

## Lucky Lockup in Balmora

### Guest washstand and public water · 2026-11-17

User review accepted this furnishing arrangement on2026-11-17. Full-profile
washing/refill and save/load checks retain their separate UNTESTED status.

DECIDED / IMPLEMENTED. Furnish the space between the two accepted guest beds
with a full-size TD `t_com_furn_basin_01` washstand and a small closed native
wooden table. Its measured top supports an OAAB soap bar, folded white towel,
Dunmer pitcher and cup. Guest toiletries are unowned. Keep the clear aisle from
the middle doorway to both beds; no bed, door, floor, stair, pathgrid or mesh
moves. Put native `furn_de_kegstand` beside the ground-floor entrance, against
the wall and accessible from the public hall. This is the same existing water
source base as the Council Club and Eight Plates, not a new water mechanic.

Sun's Dusk remains optional. Its unmodified well provider recognises the keg.
`optional/requiem_cities/SD_statics/Requiem_Cities.txt` uses its public TSV parser
to register only the placed guest washstand0x3741 as `bath=true`. The installed
TD table uses the older `shower` category, which the current `bathStatic`
provider does not read; therefore do not claim that its commented base-ID list
is active, or change every TD basin globally. The exact-reference registration
leaves other basins untouched. Existing F/ToggleWeapon bathing and Activate
refill remain with Sun's Dusk and the current shared interaction presentation.
No dependency files, gameplay Lua, balance, required masters or rental state
change. Rebuild/install both language addons.

TESTED: shared geometry census with basins included passes for both guilds and
Lucky; final Lucky309 references,48 furniture pieces,155 native door poses and
2221 support contacts pass. Table props do not intersect each other. Source
preservation/RU–EN content and the21-sightline guest-room regression pass.
Four actual PLAYER approach/return cases pass2/0 each: both beds, washstand/table
and public keg. Both unchanged-owner lie/rise cycles return grounded. The first
bed return caught the existing open doorway edge; retain that log. Repeat all
cases with additional collinear doorway points using normal movement/full
collision, no in-walk teleports or reduced agent. Six final native views cover
the amenities, both bed aisles, doorway and public-water approach. Installed
unmodified SD parser/provider models confirm only this washstand's bath action,
keg activation/refill dispatch and water-quality switches. Only Lucky CELL and
the RU master-size header change in the addons; both owned hall/exterior meshes
remain byte-identical.
[Washstand](../assets/lucky_water_20261117/guest-washstand.png) ·
[Public water](../assets/lucky_water_20261117/public-water-barrel.png) ·
[Evidence and limitations](../assets/lucky_water_20261117/receipt.json).

UNTESTED: actual full-profile wash/refill menu and consumption, normal rental
activation/expiry, NPC/simultaneous traffic, current save/load and other player
rigs. The private walking profile grants the existing rent flag, parks bystanders
and holds internal doors in their native open poses. This pass does not renew
full stair acceptance: architecture is unchanged. The accepted rear-wall chimney
and its timber overlap remain.

### Guest room, open stair port and personal storage · 2026-11-17

DECIDED / IMPLEMENTED. The second-floor angled wing is one3×1 guest room.
Remove the old cross-wall between its2×1 sleeping area and rear1×1 corner;
close that rear bay along the public-hall side. Two beds occupy opposite ends,
leaving the middle bay for the existing entrance. Preserve the original rental
bed0xA4A9 and its pillow, restore the own bed0x2490/pillow0x2498, and give the
second bed the same existing `rent_balmora_lucky` reference permission. This is
one rented room, not a separate rental service or timer. Both pillows have
measured mattress support. Update the existing PGRD room branches through the
door, removing the old shortcut across the new partition. Other residents,
services, schedules, exterior entrances, floors and both flights retain their data.

Remove only the second-floor door0x2485 and jamb0x2704 at the entrance to the
upper flight. Keep the structural end posts and full-width landing. The private
bedroom and pantry doors remain. Close both bar ends with native
`Furn_De_Bar_04` at the existing end-section references; remove the two separate
owned end panels. The counter footprint and its supported props are unchanged.

The original empty personal chest0xA4A3 belongs to Benunius Agrudilius. It now
stands in his third-floor bedroom at(740,360,529.5), replacing the surplus
Requiem-authored miscellaneous chest0x24B0. Preserve its native owner, contents
and identity. No stacked storage, new stock or balance values.

TESTED: final source preservation/RU–EN content,302 live references,45 furniture
pieces,155 native door poses,2088 support contacts and21 architectural sightlines
covering the removed stair jamb, opened old bedroom divider and closed new
boundary. Native visual review covers the two ends of the room, doorway,
chest, counter ends and the complete stair assembly from above/below/both sides.
The two-flight stair chain passes5/0; the chest approach/return passes2/0.
Two separate actual PLAYER cases walk from outside the guest door to each bed,
run the unchanged bed owner through lying/rising, return grounded to its aisle
and walk back outside:2/0 per case and2 complete bed cycles.
[Room](../assets/lucky_guest_room_20261117/guest-room.jpg) ·
[Counter, chest and open port](../assets/lucky_guest_room_20261117/changes.jpg) ·
[Stairs](../assets/lucky_guest_room_20261117/stairs.jpg) ·
[Raw evidence and scope](../assets/lucky_guest_room_20261117/receipt.json).

The initial review navigator rejected remote guest-bed goals; those attempts
are retained. Final physical checks use prescribed doorway waypoints with
ordinary PLAYER movement/collision, then the real bed controller from the
reached aisle. They do not certify automatic NPC travel or a native remote
path query. The final PGRD-only update follows those same room approaches;
geometry is unchanged. Rental dialogue/expiry, simultaneous resident traffic,
full-profile current save/load and other player rigs/outfits remain UNTESTED.
The previous empty-rear-corner arrangement below is superseded by this room.
The user-selected rear-wall chimney and accepted timber overlap remain.

### Entrance posts and public-hall follow-up · 2026-11-17

DECIDED / IMPLEMENTED after screenshots231–235. The original small gold chest
5C6EC now rests on the kitchen worktable, retaining its native reference, contents and ownership.
Both street-door jambs receive a pair of full-height OAAB timber posts, following
the existing Clagius entrance treatment. Their bases finish the tapered jamb/
plaster joins; neither street portal nor door leaf is moved.

The round group formerly trapping the rear corner moves to the empty front of
the second-floor public hall, with its original clutter and chair. A matching
second chair completes that group. A small serving table with drinks occupies
the right-hand window bay, outside the stair bypass. Window seats were rejected
after native admission tests; this is a serving surface without an unusable
chair. The other two small dining groups remain in the open hall: three dining
tables/six chairs and one serving table upstairs. The former rear corner is clear.

DECIDED / IMPLEMENTED, superseding the attempted relocation: the user rejected
the free-standing chimney in the upstairs aisle and requested the previous
rear-wall arrangement, accepting the existing timber intersections. Restore the
previous hearth/fire/grill/kettle poses and both owned hall/exterior meshes.
The generated NIFs match the pre-relocation files byte for byte. The square
chase occupies X357.78–393.78, Y410.78–441.78, Z256–758, against the rear wall;
the roof outlet returns with it. Do not move it back into the aisle to clear
boards without a new user decision. The rotated worktable, supported till,
pantry baskets and other entrance/hall improvements remain.

TESTED for the restored final layout: source metadata,305 live references,
45 furniture pieces,186 door poses and2110 support samples; closed12-triangle
render/collision wall chase and roof location; exact equality with the former
owned meshes; native visual views of the restored hearth, upstairs wall chase,
worktable/till, dining hall, serving table and clear rear corner. The doorway
photo is partly obscured by the host, so it is not full visual acceptance of
both jambs. The unchanged Eight Plates passage regression also passes.
[Final views and bounded evidence](../assets/lucky_followup_20261117/receipt.json).

KNOWN ISSUE / explicitly accepted: the old chimney passes through timber boards.
The discarded central-chimney layout's18/0,16/0,10/0 floor walks and5/0 full stair
chain remain historical evidence, not renewed walking acceptance of this final
rollback. Eight retained-chair ordinary/beast sit/rise cycles are retained for
the unchanged seating poses. Normal NPC traffic, rental/bathing, full-profile
saves and renewed PLAYER animated sitting remain UNTESTED.

### Furnishing and window correction · 2026-11-17

Historical furnishing positions/table count below are superseded by the follow-up above.

DECIDED / IMPLEMENTED. User screenshots221–230 reopen visual acceptance of
the preceding refit. Local seat and walking receipts did not cover unsupported
inherited clutter, open furniture ends or misplaced windows.

Two existing small drinking groups move from the crowded ground floor to the
second-floor public hall, with their four chairs, drinks, candles and rug.
The third existing upstairs table remains. The central ground-floor route is
freed without adding more seats or filling the stair approaches. The two
flights, floor openings, room partitions, doors, NPC posts and rental identity
retain their data.

The kitchen work table and four poor round tables use the existing Requiem
closed versions of the same furniture. Existing counter-end panels close both
outer ends of the bar. The hearth turns around its visible footprint to face
the kitchen; fire, grill and kettle follow it. Eleven hanging lights meet the
actual vault surface. The towel left after removing its washstand and the tall
rigid tapestry embedded in the vaulted stage wall are omitted. Original loose
drinkware, bottles, instruments, folded cloth and wash sets have explicit
measured furniture supports; the two empty bottles formerly on the kitchen
floor stand on the drinks rack. Original objects retain inventory, ownership
and scripts.

One shared20-window layout now drives both the interior frames and exterior
shell. Frames sit in plaster panels between timber posts, including the angled
wing and partial third floor. The two native exterior window references retain
their identities and move to their paired positions. Requiem's mesh generator
uses the opposite rotation convention to CELL references; both orientations
are checked in native views.

TESTED: source metadata preservation, generated RU/EN content, whole furniture
intersections, floor contacts,186 door poses,1976 loose-prop contact samples,
all11 ceiling mounts and absence of frames through posts. The audit now requires
every visible Lucky MISC/INGR/BOOK/ALCH/LIGH reference to have an explicit support
or ceiling mount, except the four mattress pillows and the intentional fire
emitter. Bar seams accept their union as support; the kettle requires actual
contacts on the perforated grill. Twenty-five OpenMW views cover the reported
areas, both exterior elevations and eight views of the complete stair assembly.
[Upstairs hall](../assets/lucky_visual_20261117/upstairs.jpg) ·
[Stair joints](../assets/lucky_visual_20261117/stairs.jpg) ·
[Views and receipt](../assets/lucky_visual_20261117/receipt.json).

TESTED: retained ground/third-floor walks pass17/0 and10/0. After rejecting
table placements in the narrow stair bypass, the final second-floor walk passes
all12 retained fixtures/berths and return (13/0). The complete stair chain passes
both directions and return (5/0). These are separate physical-landing starts,
not one continuous entrance-to-every-fixture tour. The wall bench uses its clear
front approach, rather than a side endpoint against the vault. All four moved
chairs complete native admission, sit, rise and grounded return on ordinary and
beast NPC rigs (eight cycles). Exterior-view switching interrupted the first
seat review; the remaining pair was completed in a stationary interior run.
Raw rejected placements and review attempts remain in the receipt.

Full-profile NPC traffic, rental expiry, bathing, current-save replay and renewed
PLAYER animated sitting remain UNTESTED. The isolated review parks bystanders
and holds internal doors at their real open pose; this does not certify normal
door/rental activation. The installed RU/EN addons and exterior mesh match the
reviewed stage byte for byte. No legacy-save migration or dependency edit.

### Standard hall window and outfitter roof

DECIDED / IMPLEMENTED in the active addon. The angled wall of Chuna’s hall has one full-size native `ex_hlaalu_win_01` on each side. Its street and interior references use the same stock model and glass, facing opposite directions. The interior frame sits between the original timber posts. The wall and its collision follow the original footprint at this window.

The roof follows Clagius’s outfitter (`ex_hlaalu_b_27`). The builder reads nine points from each side of the original sloping roof, scales the rise to the tavern’s 256-unit storey and joins the street and courtyard curves across the full depth. A broad, shallow coping runs along the perimeter. Both wings have a level section at their own height. The former west wall at the third floor is now inside this roof volume, so its two windows were removed on both sides. The street wall remains continuous through the two upper floors.

TESTED in OpenMW 0.51 from the south gate, beside the exterior stair, above the roof and inside the hall. Entered through the ground-floor door and returned to the street. Rebuilt the native records and checked the slope of the visible and collision surfaces. [South gate](../assets/requiem_cities/balmora_lucky_outfitter_gate.jpg) · [Both roofs from above](../assets/requiem_cities/balmora_lucky_outfitter_roofs.jpg) · [Inside the hall](../assets/requiem_cities/balmora_lucky_outfitter_hall.jpg).

IMPLEMENTED / TESTED (2026-11-14). The plaster above the cornice runs up to the roof across both storeys and around the courtyard bend. Its stock Hlaalu wall texture follows the perimeter horizontally. The former junction between storeys had unmatched edges and showed pinpricks of sky in motion. Checked the rebuilt wall in OpenMW from six matched courtyard positions, during lateral camera movement and from the street. [Courtyard wall before and after](../assets/requiem_cities/balmora_lucky_rear_plaster.jpg).

To reproduce the mesh check run `tools/build_requiem_cities_lucky_hall.py SOURCE --chimney CHIMNEY --check` with the native house 27, house 26, Hlaalu windows and hall parts in SOURCE. Rebuild world records with `tools/build_requiem_cities.py`.

### Chuna’s hall windows

Superseded facade study, November 12. The first version grouped three amber windows in a shallow bay and joined the two roof heights with a raised parapet. [Earlier street view](../assets/requiem_cities/balmora_lucky_chuna_street.jpg) · [Earlier interior](../assets/requiem_cities/balmora_lucky_chuna_hall.jpg).

### Three-module exterior in Balmora · 2026-11-12

DECIDED / IMPLEMENTED in the active Cities addon. Both parallel-sided wings measure three complete 256-unit modules (768) perpendicular to their own street walls. The bend is 25°. After shortening the angled end by one 256-unit bay along its street wall, the two lower floors each occupy 15.64 square modules inside the exterior wall line (previously 18.64). The third-floor footprint is 9.00 square modules. The closed four-deep version occupied 23.96. The rear plaster and roof run continuously across the joint. Street depth includes a separate native stair and balcony. [Comparison at the same scale](../assets/requiem_cities/balmora_lucky_lockup_three_module_outline.png) · [OpenMW street and gate views](../assets/requiem_cities/balmora_lucky_lockup_three_module_street.jpg).

The shell uses the entrance recesses, wall section, windows and architecture textures of the native Hlaalu kit. The flue is over the kitchen wing. Relative to the native building the installation shifts 704 units west, 64 south and 40 down to meet the dirt at the lower threshold. Shortening the wings freed 256 units of street in front of the gate compared to the four-deep placement. The exterior stair, doors, return destinations, street furnishings, walking grid in the two adjoining cells and optional schedule approaches follow the new site. Nearby houses, the gate and the courtyard arch retain their placements.

TESTED in OpenMW on the earlier two-storey shell. Walked from the gate to the lower threshold, climbed the exterior stair to the upper door, used both entrances and returned to the street at the corresponding levels. Walked along the Council Club lane and through the courtyard arch, then walked around the rear bend on a separate approach.

### Street facade studies for the shorter Lucky Lockup

Two visual prototypes are available for comparison. Both mount the entrance detail on the existing outdoor landing above the ground-floor arch. Each keeps the shortened 25° footprint, both doors, the original inn sign, window locations, and all three furnished storeys. The angled wing has a shallow plaster surround on its existing upper window. The plaster, cornices, green glass and exposed beam ends use stock texture paths.

1. **Canvas awning.** A russet cloth with a woven border hangs from weathered Hlaalu timbers. The supports stand at the parapet of the landing. The roofline rises gently above the angled wing. The fabric uses an existing Tamriel Data textile atlas.
2. **Arched loggia.** Three open plaster arches carry a flat roof over the landing. The front arch stands above the public entrance arch. The crest is on the upper right wing.

Archived alternatives. TESTED visually in isolated OpenMW profiles from the south gate, the foot of the outdoor stair and beside the lower entrance. Sampled clearances at the original upper approach and doorway in both collision meshes. Ordinary NPC traffic under these alternatives is UNTESTED. The active addon uses the [standard hall window and outfitter roof](#standard-hall-window-and-outfitter-roof). [Matched street views](../assets/requiem_cities/lucky_lockup_facades/balmora_lucky_lockup_fronts.jpg).

For an in-game preview, add either the [canvas directory](../assets/requiem_cities/lucky_lockup_facades/canvas) or the [loggia directory](../assets/requiem_cities/lucky_lockup_facades/loggia) after Requiem Cities in OpenMW’s data directory list. Both supply the same exterior mesh path. Rebuild them from the [archived short shell](../assets/requiem_cities/lucky_lockup_facades/short-shell.nif) and the original `ex_hlaalu_pole_01.nif` with `python3 tools/build_lucky_lockup_facade_studies.py DIRECTORY`. With `--check` the builder compares fresh output to the two saved models.

### Partial third storey above the straight wing

IMPLEMENTED in the active exterior mesh. The 3 × 3 bays over the right wing add one 256-unit storey. The bent hall and its courtyard join retain their lower roof. The upper walls use house 26's original plaster and cornice sections and stock Hlaalu windows. The Tamriel Data flue emerges beside the rear kitchen wall, west of the stair landing. Both street entrances and the street stair retain their locations.

TESTED the two roof heights on visible and collision surfaces and inspected the model in OpenMW from the entrance, the south gate and the courtyard. [Street view and matched gate views before and after](../assets/requiem_cities/balmora_lucky_lockup_raised_wing_street.jpg). The private rooms and their stair are installed inside this volume.

### Three-module interior sketch

DECIDED / IMPLEMENTED. All three floors share the native tavern cell. The straight wing is 3 × 3 bays and the shorter angled wing is 1 × 3. The three-bay joint accounts for the remaining 3.64 square modules of each lower floor. Their local grids meet at 25°. Each bay is 256 × 256 and each storey rises 256 units. Both flights are unscaled `in_hlaalu_hall_stairsl` references with full-bay landings. The fitted piece spans the three bays of the bend on the lower two floors. Its edges match the stock floor, ceiling timbers and collision on both grids. The plaster chase above the rear hearth follows the kitchen flue.

- **Ground floor.** Chuna’s platform spans the angled wing and part of its join. The three tables still seat nine. The open kitchen shares the hall and the freestanding counter is accessible from either end. Only the pantry has a door. [Shorter plan at both levels, with the former end outlined](../assets/requiem_cities/balmora_lucky_lockup_short_wing_plan.png).
- **Guest floor.** The twin room takes two whole bays of the angled wing. Its full-size beds run end to end along the long wall, with a shared approach on their open side. A table for two occupies the remaining bay at the window. The single room uses two street-side bays beside the balcony in the straight wing. Both have washstands. The native rental door opens from the twin room into the hall; the single-room door opens inward. The original flagged bed and door still serve Benunius’s rental.
- **Private floor.** The second flight starts at the courtyard landing beside the public flight and rises back toward the street. It serves only the straight wing. Benunius and Todwendy each have a separate 2 × 1 bedroom, washstand and storage. They share the sitting area at the top of the stair. [Upper-wing plan](../assets/requiem_cities/balmora_lucky_lockup_partial_third_floor.png).

Both street entrances and the five original residents retain their game references. The pathgrid and the optional schedule overlay use the new positions for doorways, posts, beds and the nine ground-floor seats.

TESTED in OpenMW on the shorter footprint. Compared the exterior from the same position at the south gate, walked from the lower street entrance up onto Chuna’s platform, and entered the single room and the rented twin room from the balcony floor. The native rental variable unlocked the original door. [Gate comparison, public hall and twin guest room](../assets/requiem_cities/balmora_lucky_lockup_short_wing_ingame.jpg). The stair squares and third-floor layout retain the placements previously walked from the street to both private bedrooms. Full rental dialogue, expiry and daily NPC traffic remain open.

Previous wider layout: [Ground floor](../assets/requiem_cities/balmora_lucky_lockup_open_kitchen.png) · [Furnished guest floor](../assets/requiem_cities/balmora_lucky_lockup_furnished_second_floor.png) · [In-game views](../assets/requiem_cities/balmora_lucky_lockup_three_floors_ingame.jpg).

Earlier paper studies: [Three-deep room draft](../assets/requiem_cities/balmora_lucky_lockup_three_module_room_draft.png) · [Edge stair and compact guest rooms](../assets/requiem_cities/balmora_lucky_lockup_edge_stair_guest_rooms.png).

### Lucky Lockup furnishing · 2026-11-15

DECIDED / IMPLEMENTED. Keep the existing three-floor plan and enrich its public tables, music platform and bedrooms. Added nine rugs, a neutral geometric tapestry behind Chuna, twenty-two tableware/food references, four folded washstand towels and one candle at the private sitting table. Guest towels remain unowned; private towels belong to the room's resident, and the new dining clutter belongs to Benunius. Moved the small drinking-table cup clear of the bottle and seated the four existing table candles on their actual surfaces. The stage, instruments, nine seats, beds, rental references, NPC posts, pathgrid and cell lighting settings retain their existing arrangement.

TESTED by generated-record comparison, installed-content checks and native addon parsing. Together with the Eight Plates pass, checked forty-eight prop contacts against the actual furniture meshes and 135 rug-footprint samples against floor/platform surfaces. The new furnishing's appearance and walking acceptance in OpenMW remain UNTESTED; earlier room/rental/schedule checks above do not establish acceptance of this pass.

### Earlier four-module interior proposal

Superseded footprint. The old upstairs sketch split some tiles between bedrooms. The revised drawing assigns each of the four bedrooms and the downstairs kitchen a complete 2 × 2 × 1 module volume (512 × 512 on plan, 256 from one floor level to the next). Room walls and door-jamb bays line up with the local square edges. The standard Hlaalu interior jamb spans 256 units. The swing takes place within its wall bay; the nominal floor-to-floor rise includes ceiling timbers and the floor structure. The two floor levels are 0 and +256, with the upper module ending at +512.

The rotated wing gains a 2 × 1 bay at its courtyard end. On the straight wing the kitchen projects into the courtyard by the same 2 × 1 bay, directly below Benunius’s bedroom. This brings the outline from 18.64 to 22.64 square modules per floor. Both street entrances stay by the common circulation space. The public bend retains its 25° turn and three-module connections: its model still needs fitting to the floors, posts and beams using OAAB’s `AB_In_HlaRoomBuild26` as reference. The stock OAAB join spans two modules. The two drawings below document this earlier interior brief. Room allocation in the shallower envelope remains open.

The ground floor keeps Chuna’s platform, nine seats, the serving counter and a separate kitchen door behind it. A complete native stair rises from the courtyard side toward the street, with one whole 1 × 1 landing on each level. The upper deck opens onto the upper landing. The twin guest room on the left retains the intended vanilla rental, the single guest room has a separate entrance, and Benunius and Todwendy each have their own bedroom. Guest rooms have wash sets. On the two drawings a 56-unit disc reaches the stage, both sides of the counter, the kitchen, all nine chairs, each stair mouth and a long side of all five beds with the hinged doors open. These are planar checks. These circulation results apply only to the four-deep drawings. [Ground floor](../assets/requiem_cities/balmora_lucky_lockup_modular_ground.png) · [Upper floor and floor levels](../assets/requiem_cities/balmora_lucky_lockup_modular_upper.png).

### Earlier two-storey interior

The earlier furnished version used one stock flight along the street wall and had all four bedrooms on a single upper floor. OpenMW checks at that stage covered both street entrances, the rental script and the upstairs hall. [Earlier floor plans](../assets/requiem_cities/balmora_lucky_lockup_current_floors.png) · [Joinery](../assets/requiem_cities/balmora_lucky_lockup_live_joinery.jpg) · [Stair and hall](../assets/requiem_cities/balmora_lucky_lockup_stock_stair.jpg).

## Eight Plates round-table chair contact — 2026-11-20

DECIDED / IMPLEMENTED / INSTALLED. The reported east dining chair
Morrowind.esm:0xdcb5 moves X27→51, retaining Y828/Z-226/yaw90°. Its seat/table
edge gap becomes35.4 units, matching opposite chair0xdcb4's35.7 rather than
11.4. Only this placed position changes; stock/ownership/base/architecture
and the RU overlay are preserved. The common height35 human side animation
also receives a table/chair-cleared entry and matching reverse rise.
TESTED actual-mesh contact negative controls, both Robert sexes/flanks and
two chairs, cell furniture/door/prop/tapestry checks, four actual-owner NPC
cycles. Broader traffic and final native visual acceptance remain UNTESTED;
later capture/input surface was stale. This is not a certified all-seat pass.
[Contact recipe and evidence](../assets/furniture_motion_sources_20261119/kimodo_side_table_v3/README.md).

## Eight Plates in Balmora

### Table settings and centred hangings · 2026-11-17

DECIDED / IMPLEMENTED after the floating-bottle, edge-clutter and two tapestry
reports. All retained serving-counter props follow its20-unit shift, including
nine native loose refs omitted from the old rigid group. Both unsupported end
bottles now stand on the top. Bring the quest notice inward, retain its identity
and owner, and separate dishes/drinkware/writing supplies on the other tables.
Keep all71 table props: one surplus writing-desk mug joins the pitcher/cup setting
in the rented room. Correct actual surface contacts; food rests on its plate,
platter, cutting board or bowl. Preserve the intentionally fallen floor drinkware.

Centre all seven retained tapestry rods horizontally on complete wall bays.
Use the middle of the actual angled wall for the west hanging. Move the kitchen
hanging from the bay junction to the whole east wall atY1044, and move the
cellar-stair hanging to the rented room's north wall, centred atX391. The three
bedroom hangings use0.9 scale to clear furniture, skirting and vaults. The upper
front pair centres atX−121/391; the remaining side hangings centre atY1300/788.
Only decorative poses and tapestry scale change. No floor, wall, stair, pathgrid,
NPC post, ownership, inventory, quest, service, master or dependency is altered.

TESTED: all71 tabletop props against their actual supporting meshes,13,192
outline/four-unit-margin probes, separated non-food meshes, nested food contacts;
seven complete cloth meshes against architecture/furniture and350 wall-backing
rays, plus wall-bay centring. The pre-fix addon fails the new checks, including
both floating bottles and tapestry/stair/wall intersections. Existing whole-cell
furniture,305 door poses, routes, floor drinkware, plate display, flue and mounts
also pass. Source comparison retains every ref and cell header; only53 refs'
DATA/XSCL fields change. RU/EN builds and Python syntax pass; staged and installed
addons match. Seventeen fresh isolated OpenMW views inspect counters, table
settings and all seven hangings. [Corrected counter](../assets/eight_plates_clutter_20261117/counter-east-close.jpg)
· [Moved stair hanging](../assets/eight_plates_clutter_20261117/tapestry-rented-room.jpg)
· [Artifact, views and checks](../assets/eight_plates_clutter_20261117/receipt.json).

Native seating, NPC traffic, rentals/bathing, item interactions and full-profile
current save/load were not re-tested in this decorative pass. Earlier limitations
remain UNTESTED. The prior narrow17-contact acceptance did not cover these props
or complete tapestry surfaces and is superseded by this expanded check.

### Native counter ends and bar-facing store · 2026-11-17

DECIDED / IMPLEMENTED after screenshots237–238 and the store request. Both
serving-counter ends use native `furn_de_bar_04`, with their open sockets inward
and closed sides outward (90°/270°). Remove the separate own west cap0x21B0,
which overlapped the native end; replace the east03 with04. Keep the counter's
footprint, clutter, stools, merchant post, identities and gameplay unchanged.

Rotate the existing one-bay store end0x2094 clockwise90° around(391,1300), so
its opening faces west into the kitchen behind the bar. The former stair-side
mouth is closed on both sides by the rotated end and native hallway corner
0x2095 at180°. The owned hall combines a complete native east-entry bay with
the native north-side plaster/collision wall and a matching jamb. This retains
floor, vault and timber from the complete entry; do not splice curved-corner
and entry cross-sections, which produced an open seam in an initial attempt.
The kit bays, stair mouths, flights, full landings and store size stay in place.

All15 source stock refs rotate with their bay, preserving contents, owners,
locks/traps and native scale. Move the three flat sacks14 units further east,
and the neighbouring barrel plus supported bag8 east, to clear the new jamb
and each other. No containers are removed or given new loot. The existing
PGRD store branch now comes from the kitchen at(30,1224), via(200,1224),
(200,1300), to(300,1300); retire the branch through the closed stair-side mouth.

TESTED: source/RU–EN content, bounded addon changes, counter closure/open-socket
rays, whole-cell furniture/wall/support/route checks and305 native door poses;
116 separate render/collision doorway, closure, facing-normal, north-wall and
floor probes; reproducible mesh generation, flue/collar and full stair-mesh
checks. Both flights remain byte-identical to the pre-task generator. Native
views cover both ends from front/back, the new entrance from either side,
closed former mouth, north finish and both flights from their ends and sides.
After the final wall finish, actual full-size PLAYER movement passes the full
38-point upper/cellar stair round trip and the14-point kitchen/store round trip.
No in-route teleport, noclip, jump, run or reduced actor is used. NPCs are parked
and frozen only in the unsaved private test world. The earlier bag intersections
and curved-corner seam are rejected attempts, not accepted variants.
[New store entrance](../assets/tavern_counters_store_20261117/store-door-final.jpg) ·
[Counter ends](../assets/tavern_counters_store_20261117/counter-west-front.jpg) ·
[Final views and receipts](../assets/tavern_counters_store_20261117/receipt.json).

Normal NPC travel on the revised PGRD, simultaneous traffic, container/lid/theft
interactions, rental/bathing, other rigs and full-profile current save/load remain
UNTESTED. This does not change the previous gameplay or rental rules. The older
stair-side warehouse approach and separate counter-cap notes below are superseded.


The paper plan sets out a four-by-four public floor with a west bay. The west bend meets the straight wall at the boundary between rows 3 and 4. At the writing desk a full native corner meets the next side tile. Both street doorways share the midpoint of the facade edge of bay В4. The cellar doorways on the drawing also use full-bay midpoints. [Gallery plan](../assets/requiem_cities/balmora_eight_plates_gallery_grid.png) · [Dining floor](../assets/requiem_cities/balmora_eight_plates_hall_grid.png) · [Guest floor](../assets/requiem_cities/balmora_eight_plates_guest_grid.png).

The [gallery model study](../assets/requiem_cities/balmora_eight_plates_gallery_modules.jpg) uses four unscaled Morrowind sections along the facade. These are `in_hlaalu_room_corner`, `in_hlaalu_room_side`, `in_hlaalu_room_entry` and a rotated second corner at the stair landing. Desele’s in Suran uses the entry tile and a centred `in_hlaalu_doorjamb_load` at entrances one storey apart. The paper study predates the installed Tamriel Data ledge and rail and the fitted Morrowind stair below.

In the earlier layout, TESTED in OpenMW 0.51 for visible wall gaps. The contrasting backdrop stayed hidden at the two street doorways, vaulted hall, gallery, stair landings, rented-room entrance and on both sides of the open and closed bathroom door. The street approaches to the two exterior arches also passed. The existing meshes were retained. [Street entrance, gallery, vault and bath](../assets/requiem_cities/balmora_eight_plates_wall_check.jpg).

The [Balmora tavern service table](../audits/BALMORA_BUILDINGS.md#таверны-балморы-и-их-услуги) records the four innkeepers’ current services and a proposed room programme for sizing the buildings. Guest rooms, beds and bathing rooms are counted separately. The proposed extra rooms, shared-bed rental and the South Wall bath await a floor-plan study.

DECIDED / IMPLEMENTED (2026-11-13). The street model follows the installed four-by-four hall, its projecting west bay and the east stair. The west wall turns back at the gallery and the horizontal plaster belt stops on either side of the tall dining bay. Three full-size Morrowind windows share their lateral axes and heights with the interior panes. A shallow rounded canopy on two Hlaalu timbers marks the upper bridge door. The roof clears the public hall, gallery ceiling and enclosed stair. In the earlier [size study](../assets/requiem_cities/balmora_eight_plates_plan.png) the comparison was to the original 459-unit hall.

DECIDED / IMPLEMENTED (2026-11-14). The dining hall, gallery and stairs share a level exterior deck at local Z 382. The low Hlaalu rim stands ten units above it around the entire roof. The plaster, rim and deck follow a common outline with tangent-rounded corners at the street bevel and dining bay. The native pair of recessed arches and the canopy stand on the bridge axis. The kitchen flue protrudes through the rear of the deck.

TESTED. The visible and physical deck surfaces are level. The minimum measured clearance is 57.9 units at 8,998 samples on the hall, stair and gallery ceiling. The three paired windows matched within one unit. Compared the roof from the same overhead and street viewpoints in OpenMW and used both entrances in both directions. [Overhead comparison and new street view](../assets/requiem_cities/balmora_eight_plates_level_roof.jpg).

IMPLEMENTED / TESTED (2026-11-14). Below the ground-floor trim, the plaster spans the full height of the foundation at the texture scale of vanilla house 26. The repeat follows the flared base through the corners and joins the original entrance panel. Compared six OpenMW views from the lower lanes. [Foundation before and after](../assets/requiem_cities/balmora_eight_plates_foundation.jpg).

The street facade advances 512 units towards the Razor Hole. The original sign, recessed doors, lamps and crates move with it. The shortened bridge has one stair facing each side of the street, using original Hlaalu models. The upper door opens from the deck and the lower door from beneath its arch. The outer shell uses original Hlaalu texture paths and stock-sized windows. The two native return doors open onto the moved facade. The Cities overlay moves the corresponding street approaches and Shargam’s street post.

DECIDED / IMPLEMENTED. Both entrances serve the original tavern cell. The lower door opens directly under a short timber gallery. The upper bridge door opens onto the gallery beside two tables. The vaulted dining hall retains its native Hlaalu ribs, Dulnea’s counter, stocks, key and quest notice. The west wall follows the bend in the building. A supper table sits in this bay. The working kitchen has a Tamriel Data hearth, grate and copper kettle, a bread board and a masonry flue rising to a small chimney on the rear roof. The mesh uses stock architecture and wood texture paths.

DECIDED / IMPLEMENTED (2026-11-13). Both flights occupy Г3 and use the same Cities copy of the enclosed Morrowind `in_hlaalu_hallway_stairs` module. Its stone treads, ceiling and collision ramp fit a 256-unit rise between full-bay landings. The ceiling ribs of one flight clear the stone of the flight above it. From Г2 at hall level the rear flight rises towards the street to Г4 on the gallery. From Г4 at hall level the lower flight descends away from the street to Г2 in the cellar. An open Hlaalu arch leads to the ground landing, built from `in_hlaalu_hall_3way` with a stock end behind it. The double-height hall extends the original wall uprights to the vault. Three matching `T_De_SetHla_I_LedgeSide_01` and `T_De_SetHla_I_LedgeRailSide_01` sections finish the edge facing the hall in А4–В4. The fourth bay opens onto the stair. At this joint a single full-height timber derived from `in_hlaalu_room_post` receives the ends of the rail and gallery beam. Its stone footing meets the hall floor on three sides. The quadrant over the cellar flight follows the descending stair trim. The visible moulding and collision share this local adjustment. The hall retains its four-by-four footprint and west bend.

TESTED in the actual tavern in OpenMW. A walking character traversed each flight in both directions and returned through both street entrances to their respective floors. The earlier layout passed the street-door round trips and nine overview captures. With the fitted stairs and upright, both flights were walked in both directions again. A contrasting backdrop remained hidden in seven close views of the flights and gallery joint and visible in the outside control. [Stair and both sides of the joint](../assets/requiem_cities/balmora_eight_plates_stair_joint.jpg) · [Gallery overview](../assets/requiem_cities/balmora_eight_plates_stairs_gallery.jpg).

TESTED the cellar-side footing from a camera just below the last steps and walked from the cellar to the hall and back. The hall mesh check also targets the footing below floor level. [Footing seen from the cellar before and after](../assets/requiem_cities/balmora_eight_plates_cellar_post.jpg).

The original rented and private bedrooms retain their doors, beds, ownership and rental flag. The first passage to the right leads to the rented room, as in Dulnea’s directions. Itermerel starts in the clear aisle beside the west tables. The optional Cities overlay supplies both door landings, updates resident standing and break positions, and registers five additional seats with the existing tavern seat selection.

DECIDED / IMPLEMENTED. The first public bathing room is below the Eight Plates hall. At the cellar crossing the rented bedroom is on the right and the bath is straight ahead. Two stock Hlaalu sections enclose the room. Its hinged door opens in the original tavern cell and can be closed for privacy. A wooden tub and washbasin hold water, with towels on the bench and a pitcher, soap and sponge beside the tub. Soap and towels carry no merchant ownership. Visitors can enter independently of renting a bed.

The installed Sun’s Dusk tables list the washbasin (`t_com_furn_basin_01`) for bathing, and the mod recognises the OAAB soap and towels. The large wooden tub (`t_com_furn_bath_01`) is registered as a water source. Paid access and a washing interaction at the tub itself are deferred.

TESTED in OpenMW 0.51. The character walked from the foot of the stairs through the hinged door to the long side of the tub, closed and reopened the door from inside and walked back. The rental door stayed locked. The Sun’s Dusk washing interaction at the washbasin is UNTESTED in this room. [Bathing room](../assets/requiem_cities/balmora_eight_plates_bath.jpg) · [Tub and wash supplies](../assets/requiem_cities/balmora_eight_plates_bath_tub.jpg).

TESTED in OpenMW 0.51. Walked up the public stair to the bridge door and down from the street entrance to the underground rooms. Both street doors returned to the correct outside elevation. The navigator found paths from the door to the counter, around the dining tables, to the gallery and to the rented door. Setting Dulnea’s ordinary rental variable opened the initially locked door through her vanilla script. The character then walked from the corridor to the clear side of the rented bed. The purchase dialogue and the overnight rental expiry remain UNTESTED. The original exterior bridge crossing and guild-side stair climb were verified in the preceding pass.

[Dining hall](../assets/requiem_cities/balmora_eight_plates_hall.jpg) · [Gallery and kitchen](../assets/requiem_cities/balmora_eight_plates_gallery.jpg) · [Street comparison](../assets/requiem_cities/balmora_eight_plates_street.jpg).

Rebuild the exterior with `python3 tools/build_requiem_cities_eight_plates.py DIRECTORY` using NumPy and the original `ex_hlaalu_b_26`, `ex_hlaalu_win_01`, `ex_hlaalu_pole_01` and `hlaalu_loaddoor_ 02` NIFs extracted into DIRECTORY with lowercase filenames. The exterior check reads the shipped Cities hall and stair meshes and the vanilla `in_hlaalu_room_corner`, `in_hlaalu_room_side`, `in_hlaalu_room_entry`, `in_hlaalu_hallway_end` and `in_hlaalu_hall_3way` modules from that directory. To rebuild the interior run `python3 tools/build_requiem_cities_inn_hall.py DIRECTORY` with `in_hlaalu_roomt_corner_01`, `in_hlaalu_hall_stairsl` and `in_hlaalu_hall_rail` from Morrowind. Both generators accept `--check`. The hall check samples the walking surfaces, clearance on both flights and the fit of the plaster vault under the actual exterior roof. Rebuild the standard Cities plugins with `python3 tools/build_requiem_cities.py`.

### Eight Plates furnishing · 2026-11-15

DECIDED / IMPLEMENTED. Added eighteen details to the existing interior: three rugs in the gallery and guest rooms, a meal setting at the small public table, gallery drinkware, food in the kitchen bowl and a cup at the guest writing desk. New food and tableware belong to Dulnea; rugs are unowned. Lowered the existing kitchen bowl onto its prep-table surface. Preserve the current hall, furniture, seats, bath, guestrooms, rental references, NPC positions and circulation.

TESTED the shared furnishing geometry/content checks described in the Lucky Lockup pass. The generated addon changes only the two tavern cells: fifty-five new decorative references and six corrections to existing clutter/candles, with all cell headers and other records preserved. No new masters or localized strings are required. In-game visual and walking acceptance of these details remains UNTESTED.

### Furnishing corrections and circulation · 2026-11-15

DECIDED / IMPLEMENTED after reviewing the user's twelve OpenMW screenshots (196–207). Six unsupported candle holders are replaced by native hanging lanterns; seven draped-rope assemblies attach those lights and the bath lantern to measured ceiling/beam surfaces. Repositioned all seven retained tapestries, including reversing the two front-wall hangings; cloth clears the floors, guest doors and hall windows.

The kitchen now has one front serving counter, a separate rear prep table and the existing hearth. Removed the five old rear counter sections crossing the hearth, the surplus serving table and the additional shelf. Original container contents, key, ownership and quest notice remain. Stock shelves and their contents move as rigid groups; barrels/crates and sacks occupy storage positions rather than the exit. Moved the kitchen bench onto the gallery and fitted the six dining chairs to the long table. Both guest desk chairs clear the complete door swing. Added three pathgrid nodes around the left counter end; Dulnea's existing post and the schedule overlay remain unchanged.

TESTED the shipped placement geometry: 305 door poses (five doors, both opening directions), a 56-unit-wide kitchen route, hearth/furniture separation, seven ceiling assemblies and seventeen moved prop contacts. The earlier data reproduced door/chair and hearth/counter intersections; the corrected data passes. TESTED in a fresh isolated OpenMW game: visually inspected the kitchen, gallery, guestrooms, corridor, hanging fixtures and open guest door. Dulnea's actual native Travel package reached six waypoints from her counter post into the hall and back. [Kitchen, open desk-room door and ceiling fixing](../assets/requiem_cities/balmora_eight_plates_furnishing_check.jpg). This does not test a whole day of schedules, every seating animation, bathing or the full rental dialogue/expiry cycle.

### Complete furnishing audit and plate shelf · 2026-11-15

DECIDED / IMPLEMENTED after the user's follow-up. Eight display plates stand on a Requiem-owned wooden shelf with a retaining lip, back stop and two corbels; each tilted plate rests on the board and faces the room. Keep the eight recognizable native plates and Dulnea's ownership. The shelf and continuous eight-sided hearth flue belong to the existing hall mesh. The flue overlaps the actual hearth top and passes through the vault/roof; its exterior chimney axis follows the same position.

Repositioned beds, desks, storage, shelves and bathing furniture to clear the actual wall/skirting geometry and one another. Moved the bottle display to the opposite hall wall; placed surplus provisions away from the kitchen exit. Closed native table undersides/joinery in Requiem-owned table variants and matched collision to the visible geometry. The two existing Lucky Lockup table variants use the same closure helper. External assets remain read-only.

Dining seats face their tables using the native local −Y direction. Use armless native chair01 at those places, with the corresponding seat/foot height; keep all26 seating references. Shift the serving counter, its end, props and four stools20 units towards the hall, providing an actual NPC-width kitchen aisle. Dulnea's revised post is(30,1224,−261), Traven's is(60,540,−261); the schedule overlay and pathgrid follow those posts. Preserve container contents, keys, quest notices, ownership, rentals and gameplay rules.

TESTED the exported geometry: all furniture against walls and one another, five doors at305 poses, a64-unit kitchen route, fifteen dining-chair directions, eight supported plates, closed table surfaces, the continuous flue, seven light mounts and seventeen prop contacts. Reproducible mesh generation, content/resource checks, RU/EN addon parsing and Lua/Python syntax pass. TESTED native OpenMW admission and complete sit/rise cycles for all26 seats with both Brara's standard rig and Huleeya's beast rig; after the last layout edits the affected seats were rechecked. Dulnea also completed all six native Travel waypoints from her revised post into the hall and back. Native review covers the shelf, table underside, flue/vault joint, guest rooms and bath. [Seat/rig results and Travel evidence](../assets/requiem_cities/balmora_eight_plates_seating_check.txt). [Native close views](../assets/requiem_cities/balmora_eight_plates_full_furnishing_check.jpg).

The earlier narrow circulation checks did not establish this broader acceptance. Whole-day schedules, simultaneous occupation, rental expiry and bathing gameplay remain UNTESTED. The Lucky Lockup's shared table meshes pass closure/parsing checks; this pass does not establish acceptance of its entire furnishing or seating.

### Overturned dining chair · 2026-11-15

DECIDED / IMPLEMENTED after user screenshot208. Original Morrowind ref0x00dcb4 retained a1.5358897-radian Y tilt when the earlier layout override changed only X/Y/Z and yaw. It was a sideways chair beside the round table. Clear its X/Y rotations explicitly and place it at(−160,828,−226), yaw270°. The taller round-table variant described below admits a lateral entry/exit with settled floor support. Preserve other authored rotations and the reference's identity. The common Requiem seat profile now rejects overturned furniture; see the NPC AI contract.

TESTED: the new authored-seat rotation assertion reproduces the old defect and all26 current seat references pass it. Furniture/wall/door/route checks and content/resource validation pass. Native OpenMW checks all26 seats' admission on standard/beast rigs and confirms the corrected reference's sit/rise cycle and settled return to floor on both rigs. Earlier52 lifecycle receipts tracked owner phase completion and did not establish correct orientation or standing support; ref0x00dcb4's earlier acceptance is superseded by this focused check. The opt-in native audit now waits for grounded standing support at the seat's floor elevation before reporting PASS.

### Stair landing store and recessed hearth · 2026-11-15

DECIDED / IMPLEMENTED after screenshots209–214. Move all15 loose stock containers from the dining hall/kitchen to the dead-end ground-floor landing atX332–444,Y1208–1352. Arrange barrels, crates, chests, baskets and sacks in supported stacks against the two sides; keep the front approach clear. Preserve every container reference, inventory and owner. The bar keg and kitchen display shelves remain at their workstations. Extend the existing pathgrid into the front of the store.

Replace the two long benches at the corner round table with native chair01 at the same references0x00dca7/0x00dcaa. Use an Eight Plates-only round-table variant whose top rises10 units while its feet stay on the floor; matching clutter follows the top. The fallen bottle/goblet beneath the other round table remain on the floor. Lucky Lockup table heights are unchanged. Close the open west end of native serving-counter container0x04ba40 with one owned wooden panel, fitted inward so the kitchen aisle stays clear; retain the native container and its contents.

Recess the hearth62 units into the north wall, at(80,1311,−268), yaw270°. Move its fire, grill, kettle, continuous flue and exterior chimney by the same displacement. The back of the flue meetsY1415; its top passes through the actual vault/roof. The visible firebox remains open. These are owned placement/mesh changes; external assets are read-only.

TESTED actual-mesh wall/furniture clearance,305 door poses,64-unit kitchen/store access, all26 authored seat rotations, closed tables, counter-end coverage, plate/fixture mounts and moved props. Four scoped seating Lua models and native NIF/RU/EN addon parsing pass. Native OpenMW admits all26 seats on standard/beast rigs; eight strengthened sit/rise cycles pass for both new corner chairs and both main round-table chairs, with grounded floor return checked. Dulnea completes a14-target native Travel trip from the kitchen to the warehouse approach and back (32-unit arrival tolerance). Bystanders and test probes are moved out only in that isolated profile. Final floor-drinkware adjustments are checked geometrically and visually after those cycles; they do not alter seating poses. Native views confirm the store, counter end, corner chairs, hearth and flue/vault join. [Final views](../assets/requiem_cities/balmora_eight_plates_storage_refit.jpg) · [Native receipts](../assets/requiem_cities/balmora_eight_plates_seating_check.txt).

The subsequent timber-intersection report is resolved by the plaster passage below. In the inspected main BCOM3.3.0 cell, the cooking niche is assembled from two `t_de_sethla_x_m_m_alcove_01` pieces with coals, logs, grill and cauldron. There is no separate visible shaft/ceiling junction solving this problem. External references were inspected read-only.

Whole-day schedules, simultaneous traffic, rental expiry and bath gameplay remain UNTESTED. No new masters, localized strings, balance mechanics or old-save migration are introduced by the refit; the shared tilt guard is documented above and in NPC AI.

### Plaster chimney passage · 2026-11-15

DECIDED / IMPLEMENTED on the user's approval of the proposed framed passage. Keep the hearth, shaft and exterior outlet in place. Finish the continuous timber band on either side of an owned plaster collar,76 units wide, atZ174–248. Its depth follows the shaft with18 units at the front and8 at the rear. The collar contains a real octagonal opening, with0.4-unit clearance from the shaft. Match the existing native plaster texture. Cut the original wall/ceiling/timber only within this local passage volume, identically in render and collision; no dependency, placed reference, furnishing, balance or save-state changes.

TESTED reproducible hall/stair generation, closed/oppositely wound collar boundaries, four underside probes in both render and collision, an unobstructed vertical flue opening and absence of timber inside the passage. The preceding mesh fails the new timber-intersection regression. Existing whole-cell furniture/wall/route/mount checks,305 door poses, content/RU/EN validation and native NIF parsing pass. Native OpenMW inspection covers both sides of the finished timber/plaster junction. Final screenshot capture is pending manual Mac unlock; the screen locked after the two-sided visual check. Broader NPC/rental/bath checks retain their prior statuses.

## Angled Balmora shop study

DECIDED / IMPLEMENTED as a separate console-accessible interior. Use `coc "Balmora, Bent Shop Study"`; activating its door returns to the actual outfitter’s street entrance. The angled entry wing uses OAAB’s Hlaalu room for building 26, closed at its straight end with two native corner modules. Displays of folded cloth and bolts follow the two axes. The separate study retains its original display. The outfitter now trades in the refitted original cell described above. TESTED in OpenMW 0.51 for starting in the cell, crossing the joint on foot and leaving by its door. [All 42 base-game addresses, measurements and BCOM comparison](../audits/BALMORA_BUILDINGS.md) · [Shop in OpenMW](../assets/requiem_cities/balmora_bent_shop.jpg).

## Velas Oran’s pack guar

DECIDED / IMPLEMENTED. Velas sells the saddled animal already placed in the fold (Cities ref 0x160). The keeper, schedule, cottage and the second herd animal come from the existing Cities yard. The reviewed Guar Pack provided the 300-drake price and the H whistle. The creature uses the original Morrowind.esm guar_pack mesh, r\Guar_withpack.NIF. The gesture and sound are authored in Cities.

The native “pack guar” / «вьючный гуар» topic offers a purchase or a refusal. The speaker, sale flag, stock death and available gold determine the reply. Confirming the sale takes the gold and records ownership together. Velas delivers the animal immediately outside the gate. Activate it to manage its inventory in the main Requiem companion exchange. Death ends the service and leaves the ordinary corpse loot available.

The guar follows on exterior roads and stays outside houses. Aim at the owned animal and press F to alternate between waiting and following. The optional engine card shows the primary pack inspection and the currently available order. The whistle calls the animal and always orders follow. Its default H binding is editable under Morrowind Requiem → Pack guar. A distant whistle checks a walkable landing connected to the caller, brings the same animal within calling distance and lets it walk up. Failed navigation leaves it where it was. Requiem detection’s search/combat states, engine combat reports and attacks on the animal interrupt the current order. The guar runs away and, once safe, resumes the order. A waiting guar stays where it found safety. A whistle during danger cannot bring it into the fight.

The native sale flag, the object’s inventory and the saved follow/wait order are authoritative. The global script resolves the single placed reference. The local script steers it with AI Travel and a native forced-run flag. The approach ends at a point 175 units from the owner on the animal’s side. A stopped animal starts following again beyond 245 units. The active animal checks the stopping distance while approaching. The player checks landing points only for a distant whistle. Developer balance lives in `balance_config.packGuar`. The presentation uses one 1.13-second right-arm clip per supported rig and a synthesized sound. A readied weapon or spell keeps the hands available and the whistle audible.

Original handover TESTED on OpenMW 0.51 with the Russian Cities addon. Actual dialogue confirmation took 300 of 600 drakes. The companion window showed 1,275 units of carry capacity. All three pieces of scrib jerky were moved from the packs into the character inventory and back through the native UI. The cargo survived a save, a reload and distant recalls, and the saved wait order toggled back to follow. During an actual nix-hound fight the animal increased its distance from the owner from 82 to 914 units and returned to 150 after combat. An H keypress recalled the same animal across 124,790 units and played the finite whistle gesture. Exterior/indoor handoff, the RU and EN native response branches, and failure/duplicate paths are covered by the native and focused checks. English in-game dialogue and visual hand placement across all body replacers remain UNTESTED.

TESTED on OpenMW 0.51 with the new controls. On the Balmora road the animal stopped with a visible separation. In repeated approaches the measured separation between reference positions settled around 151–199 units. The patched card displayed «Осмотреть сумы» and the order for the owned animal. Physical F switched it to wait. The default H and a reassigned key each called it back. An actual stack was withdrawn and returned through the shared exchange. The same window opened for an ordinary NPC and for Calvus Horatius.

### Whistle gesture revision — 2026-11-10

DECIDED / IMPLEMENTED. The user explicitly defines a vertical fist by the four knuckles stacked bottom to top, with the thumb uppermost. The palm faces the mouth. Keep the fist in front of and below the lips, with the thumb and index forming a curved opposed pair at lip height. The other three fingers close toward the palm. The whistle's own closed-finger pose accounts for the combined TP phalanges and separate FP joints; the former generic curl left the pads hovering. Form the fist before opening the two digits during the final part of the approach.

Thumb/index authoring uses three explicit joint-angle profiles for human TP, beast TP and detailed FP. The finger bases have bounded spread and roll. Middle and distal joints flex only around their hinge axis. Place the finished hand pose at the lips using the midpoint between its skin-pad centers. Pad offsets were measured from the read-only Robert's Bodies meshes used for review. This replaces free three-dimensional joint aiming, which produced sideways index-base bending and thumb-joint twisting despite matching its virtual endpoints.

The hand approaches and leaves along a short Cartesian path sampled through arm IK, with continuous forearm pronation and the original arm lengths. A stable bend plane and lateral clearance keep the elbow slightly outward from the torso. At the user's request, the whistle's authored elbow clearance is now 0.32 upper-arm lengths rather than 0.20, blended through the lift; the wrist trajectory and finger pose are preserved. Bone roll is transported between samples and the final pronation is distributed through the lift, avoiding ambiguous shortest rotations when the forearm reverses direction. The separate first-person mesh has forward clearance and a low wrist anchor placing the gesture near the bottom of the screen. The five clips own the right arm and its fingers. They retain the 1.13-second duration and existing whistle sound.

TESTED in OpenMW 0.51 on the Robert's Bodies Dunmer test character. The revised joint-angle profiles and closed remaining fingers were inspected in close front/side views and first person. Five-rig geometry checks include bounded index-base direction, hinge-only phalangeal flexion, pad contact, vertical knuckles, palm direction, fist formation, closed remaining fingers, compact motion and neutral endpoints. Optional checks read the actual third-/first-person body NIFs, verify thumb/index pad contact and keep the remaining distal pads near the palm without crossing its plane. These checks do not certify the appearance of every skin vertex. Visual acceptance on beast heads and other body replacers remains UNTESTED.

[Front close-up](../assets/requiem_cities/whistle_fingers_front.jpg) · [Side close-up](../assets/requiem_cities/whistle_fingers_side.jpg) · [First-person view](../assets/requiem_cities/whistle_fingers_first_person.jpg).

TESTED elbow adjustment in OpenMW 0.51 with Robert's Bodies: front lift/hold/lowering, side hold and first person. Five-rig comparison against the preceding clips preserves finger tracks exactly and wrist positions within 0.000004 game units; the held elbow moves about 2.16 units outward. Existing geometry and optional skin-pad checks pass. [Adjusted elbow pose](../assets/requiem_cities/whistle_elbow_front.jpg).

Rebuild the whistle with `python3 tools/build_pack_guar_whistle.py EXTRACTED_VANILLA_MESHES`. Add `--check` to verify the shipped assets. Check geometry with `python3 tools/test_pack_guar_whistle.py EXTRACTED_VANILLA_MESHES`. Add `--body-third BODY_TP.nif --body-first BODY_FP.nif` for read-only skin-pad checks on the reviewed body. The price and localized sale records are rebuilt by the Cities world builder. `tools/test_requiem_cities.py` checks the native records. `tools/test_pack_guar.lua` checks ownership, current-save state and commands.
