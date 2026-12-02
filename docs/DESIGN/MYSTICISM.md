# Mysticism — base perk tree

## Telekinesis rank

DECIDED / IMPLEMENTED, 2026-11-02. Telekinesis is an Apprentice Mysticism
concentration spell. Its existing item pull, fallback placement and input use
the same providers. The spell and its description resolve the central base
10 Magicka/s through the ordinary ranked channel formula. With Apprentice
Mysticism alone it costs 4.5 Magicka/s. The selected enchanted ring uses item
charge. The catalog drives rank display, console provisioning and the normal
Apprentice shop price.

Rank audit of the casting registry found 131 implemented learnable spells. All
have a school and rank. The remaining five profiles belong to three item effects
(Magnus absorption, Ashamanu healing and staff Soultrap), private test
invisibility and the unimplemented Dremora Lord summon. Focused models passed.
Live OpenMW checks remain UNTESTED. [Merchant distribution](ECONOMY.md#spell-merchants-and-rank-prices).

## Selected utility rings — 2026-10-25

DECIDED / IMPLEMENTED; native gameplay UNTESTED. Adusamsi, Mark and Recall rings
reuse the same authenticated selected-item release executor as the earlier
amulets: native charge40/8,90/18,90/18, five uses each, without Magicka/XP or
Quick/empowerment. They share the existing three-slot mark state/active Recall,
intervention resolver and teleport restrictions; no native parallel mark/cast.
Detect Enchantment adds a held item source to its existing provider/HUD with
charge250/4 per second and fixed current150ft range. Source/release/packet/current
load rules are those of the shared selected-item owner. Old sections describing
items as outside their original spell-only scope are historical, not the
current status of these reviewed items. [Item contract](ITEMS.md#final-six-utility-rings--2026-10-25),
[Detection](DETECTION.md#selected-detect-enchantment-ring--2026-10-25).

## Charged teleport amulets — 2026-10-22

DECIDED / IMPLEMENTED / native gameplay UNTESTED. Four approved amulets now use
the existing normal Mark/Recall/Intervention executor with an authenticated,
charge-paid selected-item source. Each has five uses:40/8 interventions,90/18
Mark/Recall. Ordinary Use/preparation/READY/release; no Magicka, learned spell,
Quick, empowerment or school XP, including later successful choice replies.
The normal spell route and XP remain unchanged. Shared saved marks, slot unlock
rules, active Recall, nearest network and final destination restrictions apply.
This supersedes the older separate-native-item-storage statement for these four
reviewed amulets only; native other items/scrolls retain their earlier behavior.
No native Mark import/migration. A dispatched attempt remains paid on missing
mark/restriction/cancel/load; before-dispatch failure refunds. Pending choices
outlive the detached source and clear on load without replay.
[Item contract](ITEMS.md#final-eight-amulets--2026-10-22).

## Absorb Magicka stream — 2026-10-13

**DECIDED / IMPLEMENTED; resource transfer partially TESTED in isolated OpenMW;
full gameplay/visuals UNTESTED.** User requests an Expert Mysticism concentration
spell transferring Magicka from the target to the caster, plus a much stronger
version for the Staff of Magnus. This is offensive resource transfer, distinct
from defensive `requiem_spell_absorption`.

`requiem_absorb_magicka` / «Поглощение магии» / Absorb Magicka is in the common
spell catalog, merchant selection and current starter library (132 public spells).
Quick and prepared channel entry share the existing 0.60s preparation/held-cast
route. Expert mastery uses the existing school/rank cost
rules; it is not a new hard casting gate. No new perk or scroll is added.

2026-11-07 DECIDED / IMPLEMENTED: the existing Empowered Mysticism perk
(`requiem.mysticism.empowered_casting`) now enables the prepared empowered
channel with both hands free. This supersedes the original no-Empowered policy
for this spell only. Reuse the common stream power/upkeep multipliers, both2:
transfer80/s and base upkeep20Magicka/s before ordinary cost modifiers, with
the same0.60s preparation,100ft range and0.10s paid interval. Quick remains
normal; Destruction empowerment alone does not unlock this spell's stronger
mode. Magnus remains150/s, unempowerable and paid by item charge. Stream
metadata selects the perk and a dedicated RU/EN empowered resource-transfer
tooltip through the existing provider/UI. No new execution/VFX/animation owner.
Seven focused Lua models and six syntax checks TESTED, including actual
40/80 transport/resistance/depletion, correct perk gate and fractional upkeep
at30/60/144FPS, stop/load cleanup, shared animation routes, staff isolation,
perk graph and both localized tooltip layouts. Native empowered gameplay,
two-hand/center visual and actual perk input acceptance remain UNTESTED.

TEST / NOT FINAL values in `balance_config.mysticismAbsorbMagicka`: transfer40/s,
base upkeep10Magicka/s before ordinary cost modifiers, range100ft, paid interval0.10s.
Power is fixed within each normal/empowered mode, with no raw-skill or
Destruction perk multiplier. Stop paying/emitting on release/interruption through the existing
maintained provider. One Mysticism successful-use XP event per active channel,
only after positive Magicka removal; misses, empty targets and blocked/absorbed
hits award none. The staff source awards no school XP and spends no Magicka.

Extend the existing stream profiles, hitscan/visual owner and victim-local
receiver; do not create a native Absorb Magicka or SFP payload. One target per
interval, solid geometry/range respected. The new beam endpoint stops at that
target; unpaid visual frames cannot transfer resources. Player Ward/Mirror runs
first, then one pooled absorption decision and effective Resist/Weakness Magicka.
A passed hit removes at most the target's current Magicka, then credits that same
amount up to the caster's current maximum. Excess credit is discarded; an already
overfilled caster is not reduced. Health/Fatigue are untouched, and there is no
Health-drain fallback when the target is empty. A zero-damage attributed Combat
contact preserves the existing hostile-hit path without a second resource hit.
Mirror reverses attacker/recipient through the shared Ward owner; native Reflect
is never used. Existing NPC Mirror/casting limitations remain separate.

Both resource writes execute on the owning actor's `openmw.self`. OpenMW's
[SelfObject stat cache](https://raw.githubusercontent.com/OpenMW/openmw/openmw-0.51.0/apps/openmw/mwlua/stats.cpp)
returns pending own-stat writes, so several same-frame segments cannot overdraw
the same reserve. Bounded debit/credit deduplication survives current saves;
channel state still stops on load. No old-save migration or dependency edit.

Isolated OpenMW0.51.0 f4bec41444 at00:58:16: three4-point hits against target7
produce target0/player10→17; the public selector loads as inert Mysticism.
Focused models additionally cover resistance/weakness, absorption, actual GLOBAL
Ward/Mirror dispatch, caps/duplicates/current-load and NPC/CREATURE/PLAYER
resource ownership, first-target/wall/range and paid-time rules. These checks do
not certify full-load-order casting, AI behavior or beam appearance. See
[Items](ITEMS.md#staff-of-magnus--2026-10-13) and
[pending checks](../KNOWN_ISSUES.md#absorb-magicka-and-staff-of-magnus--2026-10-13).

## Detection scrolls — 2026-10-10

DECIDED / IMPLEMENTED / 11 changed Lua syntax checks and 16 focused models TESTED with mocked engine APIs / native gameplay UNTESTED. By the user's clarification, add new held scrolls for all eleven Requiem detections; do not replace originals yet. Existing Intervention/Mark/Recall scrolls remain unchanged, and teleport scrolls are postponed. Detection scrolls reuse existing categories/HUD and0.35s Normal/Quick preparation, work while held, spend one confirmed copy and require no Magicka/learned spell/XP/empowerment. Current150ft ranges are fixed; any school scaling uses the common virtual skill25. Legacy alias and generic provider routes share authenticated context and owned cleanup.

Common catalog70, starter three each once (210 total), saved no-refill and +50,000 carry retained. Original three detection BOOK/ENCH records supply only immutable visual/economy templates. Current load clears held effects without resuming/replaying an activated cast. [Detection details](DETECTION.md), [Magic](MAGIC.md), [decision](../DECISIONS.md), [pending checks](../KNOWN_ISSUES.md).

2026-09-27: DECIDED / IMPLEMENTED; gameplay UNTESTED.

Five mastery perks form Novice → Apprentice → Adept → Expert → Master, at base skill 0/25/50/75/100. Empowered Mysticism requires Apprentice and skill25. All five dependencies use ownedPerkRequirement graph metadata and tree.parent; all six nodes have constellation positions. Existing point funding, add/remove and current-state save/load are reused.

Developer config: perks.mysticism; masteryCostMultiplier=.45, thresholds in each perk.minimumBaseSkill. Matching ranked Mysticism spells receive ×.45 in the existing magic_cost_rules mastery layer; rank bonuses never stack. Other cost layers remain unchanged. This creates no hard casting gate, skill scaling, duration bonus or armor exemption.

Perk ID requiem.mysticism.empowered_casting is exposed through the existing isActive interface for spell-profile requiredPerk. Only explicitly enabled release spell profiles may use it; it does not enable empowerment globally or for concentration spells. Existing unranked Mysticism utilities remain unranked and receive no invented mastery discount. Assign their ranks during the subsequent spell design pass.

Mark/Recall/Intervention work is deferred by the user's request to build the tree first. Incomplete live profiles, missing localization metadata and premature startup grants were removed; startup remains59 implemented spells. mark_slots, intervention_rules and teleport_destination are unconnected WIP modules, not completed features. Future empowered teleport profiles must require this new perk.

No backward-save compatibility or migrations. Persistence of current purchased perks uses existing funding restoration. RU/EN names and descriptions included.

Automated checks: six registrations, skill thresholds, five graph links and ownership checks, callbacks, constellation, matching-rank multiplier; existing59spell presentation, preparation and cost/startup suites. In-game tree layout, purchase/refund and save/load remain UNTESTED.

## Mark / Recall / Intervention — 2026-09-27

DECIDED / IMPLEMENTED; real gameplay UNTESTED. This section supersedes the deferred status above. Same four native spell IDs (`mark`, `recall`, `almsivi intervention`, `divine intervention`); no new spell records or empowered variants. Native installed localized names remain; Requiem supplies RU/EN descriptions/mechanics/selection UI.

Normal Mark creates slot1 if empty, replaces the sole occupied slot without a dialog, or asks which occupied slot to replace. It never increases an existing slot count. Empowered Mark always offers I–III, including Empty entries, and can create/replace any. Exactly three slots are a fixed design invariant. Capture position at release; choosing later saves that captured point. Normal Recall uses active without a menu; empowered chooses occupied slots, skipping the menu when only one exists. Successful Mark or Recall makes the chosen slot active. Cancel never mutates state.

`mysticism_teleport_global.lua` owns the single player save's `{slots,active}` state via engine onSave/onLoad and `mark_slots.restore` detached validation. Points contain cellId (including exterior worldspace identity), xyz, yaw and display name, never transient objects. Pending UI choices are runtime-only, discarded on load; choice/cast tokens reject duplicates. No legacy Mark import, migration or old-save compatibility. New implementation starts empty. Native item/scroll Mark storage remains separate; item/scroll redesign is outside this task.

`intervention_destinations.lua` reads actual `TempleMarker` / `DivineMarker` Static references from world cells, separate networks, plus teleport-door connections. `intervention_rules.lua` uses the installed OpenMW revision's cell-grid spiral (Chebyshev ring then SW→SE→NE→NW edge), with stable source order for same-cell ties. Interiors use sorted cell-ID breadth-first traversal; first exterior exit switches to its destination coordinates. Both modes use this resolver; normal takes1, empowered up to3. Interior markers are returned first according to the same traversal. No manually authored temple database, Euclidean replacement, mixed network, or map fast travel. Exterior references are enumerated per cast, not every frame; large-world performance needs an in-game check.

Reference: [OpenMW f4bec414 worldimp.cpp](https://raw.githubusercontent.com/OpenMW/openmw/f4bec41444214a7903bebd178389ca22ca13f646/apps/openmw/mwworld/worldimp.cpp), getClosestMarker and getClosestMarkerFromExteriorPosition. Same-cell marker reference ordering should be checked against native results with content packs. Point movement shares `teleport_destination.move` with Random/Aimed teleport. New four spells check Player.isTeleportingEnabled and player alive/valid both at release and final choice. No restriction bypass on empowered selection.

Profiles use existing ability-direct controller, prepareTime=.35 TEST, Quick normal, Prepared Normal without perk, Prepared Empowered with `requiem.mysticism.empowered_casting`, standard native two-handed empowered READY/release. Selection opens only after the authoritative release. No second animation or native/OSSC cast after selection. Existing hand VFX and preparation/release sound path retained.

Cost follows existing unranked directBaseCost path: ceil(native record cost × mode multiplier), shared multiplier1.5 when empowered,1 otherwise. Installed source costs: Mark/Recall18 (empowered27), interventions8 (empowered12). Existing rankless direct fallback has no Intelligence/mastery layer; no ranks or implicit new cost rules were invented here. Rank assignment/shared modifiers remain a future Mysticism design pass. Common reservation refunds early preparation interruption, commits at release before post-cast UI. Cancellation, missing mark, restriction or destination failure after release remains paid, like existing direct effects. UI never charges/refunds again.

Player emits one noise on release; one XP Spellcast_Success only on successful global reply. Duplicate/late replies do not grant XP. Cancel grants none. UI uses shared fixedWindow, two-frame delayed Interface mode host, ownership-aware close, Escape/death/load cancellation. No permanent management window. Native scrolls/potions/enchantments are unchanged. Starter grows59→63, preserving Alteration100, Magicka fixture and perk points.

Automated: mark_slots rules0/1/2/3; real global handlers with mocked world (save/load detached roundtrip, active/replacement, cancel, restriction, duplicate choice, interrupted load); interventions1/2/3+ pools and ordering; actual cell/Static adapter and teleport primitive with mocks; actual player UI continuation/noise/XP; actual ability executor one commit; all63 preparation/Quick and RU/EN MWE tests; cost/bootstrap regressions;330Lua parse and diff checks.

Manual acceptance pending: restart game, acquire Apprentice Mysticism + Empowered Mysticism; Quick/Prepared Normal first Mark→Recall; empowered three places including interior/exterior; normal replacement count; active recall changes; Cancel/Escape all menus; three-point save/restart/load; compare normal intervention to vanilla from exterior/interior, both networks and chosen destinations; scripted teleport restrictions; first/third person timing/VFX/audio and no second cast; large content-pack resolver latency. No TESTED claim without user confirmation.

## 2026-09-27 — Hidden marker lookup correction

IMPLEMENTED / gameplay UNTESTED. User log confirms normal release/payment but CANDIDATES count=0 for both networks. Earlier Static enumeration assumption was incorrect: installed OpenMW f4bec414 cellbindings.cpp registers pointers, then excludes hidden internal Marker types from getAll output. types/types.cpp classifies hidden marker IDs separately. This also applies to unfiltered getAll; simply changing the filter is insufficient.

`tools/build_intervention_index.py` reads the configured active TES3 files and generates `intervention_reference_index.lua`: original content filename + RefNum + owning cell lookup hint + network record ID, no coordinates or temple names. Current installation yields14 references. Runtime loads/registers each relevant cell through getAll(Static), then resolves actual objects with core.getFormId/world.getObjectByFormId, checks validity/count/record/network and captures live cell/position/rotation/name. Shared normal/empowered ordering is unchanged. Deleted/missing-content references are excluded. MARKERS log reports indexed/resolved/invalid counts per cast. This replaces the old whole-world Static enumeration.

The shared index also contains eight prison markers used for [guard confiscation](ECONOMY.md#owned-trade-and-stolen-provenance--2026-10-31). Each intervention network selects only its own records. Rerun `python3 tools/build_intervention_index.py` when adding content that places or moves any of these markers. The generator resolves master-relative RefNums and later overrides from the active content files.

Regression test now accurately mocks hidden markers being absent from enumeration and initially invalid until their cell registers references. Both networks resolve via FormId; missing content and zero-count references excluded. Full teleport suite and331Lua parse pass. Actual in-game intervention retest remains pending.

## Selection confirmation — 2026-09-27

User confirmed intervention functionality after hidden-marker fix: TESTED for the reported gameplay check. New UI: IMPLEMENTED / gameplay UNTESTED. Every displayed Mark/Recall/Intervention choice dialog starts with no selection. Row click only selects locally; shared item_picker_ui.selectionSlot/selectedTextColor provides the Alchemy-style pale text and gold left accent. Rebuild updates the existing element without resetting Interface ownership. Confirm is disabled until selected; only Confirm sends the chosen index. Cancel/Escape discards selection, no state change. No-menu single-destination behavior remains unchanged. Cost/noise/XP/save semantics and balance unchanged. Automated dialog regression covers empty confirmation, selection, reselection, repeated confirm and cancellation.

## Random / Directed empowered spatial casting — 2026-09-28

DECIDED / IMPLEMENTED; gameplay UNTESTED. This replaces the old one-second effect-trigger execution for these two player spells, not their spell records. Existing IDs/costs/radius/bootstrap retained. Profiles now use shared ability-direct, .35s preparation, Quick normal, Prepared Normal without perk, Prepared Empowered with requiem.mysticism.empowered_casting and shared ×1.5 cost. No separate records or body animation. Existing controller owns reservation, READY/release, VFX/audio. Aim camera origin/direction captured at release; resolution occurs next unpaused onFrame as required by synchronous rendering-ray API. This makes the former release-trigger/next-frame aim timing explicit, with no start-of-prepare lock.

**Physical validity and reachability are separate.** teleport_safety.safe requires: same-cell footprint (strict8192-unit exterior grid), floor ray within configured vertical range, sufficiently upward normal, no actor floor or underwater landing, local WALK navmesh fit within12units, conservative actor-size swept-sphere clearance, and eight support probes around its circumscribed footprint. Uses actual Actor.getPathfindingAgentBounds; radius=sqrt(halfX²+halfY²)+2, height=2halfZ. Sphere sweep uses no ignore option because installed OpenMW does not support ignore with radius>0. Includes actors in collision checks. A local navmesh fit is an additional occupancy check, never the sole physical test and never an origin path requirement. Missing physics/navmesh or ambiguous clearance fails closed. Safe islands still require locally generated WALK navmesh; unmeshed ledges are conservatively unavailable.

Normal Random retains findRandomPointAroundCircle(Walk) then castNavigationRay fallback, min1500/max3200, fallbackMin300,14attempts per existing stage,1.30radius tolerance. Each accepted candidate passes shared physical safety plus findPath(Walk) Success with endpoint tolerance24 and collision checks along path segments (no stale closed-door shortcut). Invalid/over-range candidates cannot become the fallback. Empowered samples the same radius/attempt budget, locally snaps each random position, applies the same safety gate but omits origin path query. It can therefore use isolated safe navmesh islands. The separate candidate generation is necessary: findRandomPointAroundCircle explicitly returns only reachable points. No unlimited search.

Normal Directed retains camera-centre visible ray/backoff/nearest WALK navmesh/distance limits. Adds shared physical safety, unobstructed body-height segment and Walk path validation to enforce the user's stated no-wall/reachable policy, which previously depended mostly on approximate navmesh snapping. Range20000, min140, backoff70 and snapping limits unchanged.

Empowered Directed first checks the nearest physical surface from actor chest in release aim direction. Approach69.99125109units (~1m), thickness244.969378815 (~3.5m); both TEST / NOT FINAL. Floor/ceiling-like normals and steep aim rejected. Loading-door hit is a hard rejection; ordinary physical doors are treated like other collision objects. A forward probe just beyond entry obtains the first exit surface within the cap; paired surface/object and reverse probe validate the exit. A zero-thickness sheet may use immediately adjacent safe space. Landing is immediately beyond exit by circumscribed radius+8units, checked for further collision and safe floor/clearance. Never searches beyond a failed landing for another room; second surface/second object or cramped landing rejects. Failure can fall back to the normal pre-wall destination, except loading-door phase rejection. Complex concave/multiple-sheet meshes and Bullet start-inside queries need in-game acceptance testing; analytic tests are not proof for all collision assets.

Shared teleport_local_cast is an effect continuation, not a casting/input system. At most one request per release; old pending work is discarded on init/load, cell change or origin movement>8units. Shared teleport_local_global rechecks valid living player, Player.isTeleportingEnabled, source cell/origin and exterior grid before invoking existing teleport_destination.move. Runtime token consumption rejects duplicate requests. One noise at release and one Mysticism Spellcast_Success on accepted global success reply, no periodic XP; duplicate replies ignored. Engine teleport is queued, so success reports an accepted engine operation, not measured arrival. Failure after release stays paid under existing direct-cast policy. Mark/Recall/Intervention and their UI/resolvers untouched.

Costs remain existing unranked directBaseCost: Random45 / empowered ceil67.5=68; Directed55 / empowered ceil82.5=83. No wall surcharge or second cost. No rank/mastery/Intelligence redesign.63starter spells, Mysticism100, Alteration100 and current inventory/Magicka/point fixtures retained.

Config: spatialTeleport (TEST tolerances): clearanceMargin2, landingLift3, floorSearchUp80/down240, minFloorNormalZ.65, supportStep18, localFitTolerance12, probeEpsilon1, pathEndTolerance24, originTolerance8, randomSearchHorizontal100/vertical240. aimedTeleport.phase also maxVerticalAim.35/maxWallNormalZ.35/rayHeightRatio.65/landingOffset8. Unit conversion69.99125109 is the same convention used by movement gravity. All values are developer-facing, not final balance.

Automated: actual safety/phase modules against analytic ray/sphere/box/floor fixtures: floor/void/solid/ceiling/water/exterior boundary; thin/far/thick/two walls/no-floor; ordinary closed-door pass and loading-door reject; normal Random unreachable reject/empowered accept/unsafe reject; Directed normal wall reject/empowered pass. Actual player/global continuation: release-only, duplicate suppression, one noise/XP/teleport, load/cell/origin cancellation and teleport-disabled guard. All63 preparation/Quick routes, RU/EN MWE, previous teleport dialogs/markers and existing cost/bootstrap regressions pass;336Lua parse/diff check. test_knock fixture updated to model the previously added startup Mysticism100.

Manual acceptance pending: both views; isolated same-cell Random destination; thin wall near/far and >3.5m; two walls including one combined mesh; grates and ordinary closed doors; loading doors; floorless/low-ceiling/solid landing; slopes/stairs; actual capsule embedding/falling; exterior cell boundaries; no-teleport quest zones; Quick never empowered; hold/release audio/animation; repeat and save/load. No real collision or gameplay tests performed in this task.

## Exterior shell exclusion — 2026-09-28

DECIDED / IMPLEMENTED; gameplay UNTESTED. User reports unreachable teleport destinations inside hollow exterior buildings despite valid terrain/clearance/navmesh. Add a conservative exterior eligibility rule to shared teleport_safety: five vertical columns (centre and footprint cardinal offsets) from just above feet through spatialTeleport.exteriorSkyProbeHeight=8192 TEST units must be clear in both physical and rendering queries, upwards and downwards. Reverse rays catch one-sided roofs; rendering catches visual-only shells. Queries run in the existing onFrame resolver. Missing query fails closed with exterior-query-failed; blocked columns return covered-exterior. No origin reachability is reintroduced for empowered casting.

This intentionally rejects legitimate covered exterior areas too (porches, bridges, foliage overhead); rooftops/open sky remain eligible subject to existing safety. It is a conservative roof heuristic, not a general point-in-mesh proof: roofless/incomplete shells or roofs above the probe range may evade it. Interior cells are unaffected. Both Random and Directed, normal and empowered share the rule. Mark/Recall/Intervention unaffected; no cost/perk/save changes. Tests model an otherwise valid hollow shell with one-sided visual-only roof, collision roof, open sky, rooftop, unchanged interior and missing API. Actual house repro and visual acceptance pending.

## Exterior enclosure refinement — 2026-09-28

Supersedes the open-sky rule above after user regression report and logged covered-exterior failures. IMPLEMENTED / gameplay UNTESTED. One bidirectional physics/render roof probe starts above the actor head, avoiding footprint-edge terrain intersections. If covered, eight horizontal chest-height probes check enclosure, also bidirectionally for one-sided surfaces. Reject only roof + at least7/8blocked directions within1200units (TEST config exteriorEnclosureRadius/exteriorEnclosureBlockedDirections); roof height8192 unchanged. Open canopy/bridge, uneven ground and uncovered land now pass this guard. Interiors and existing placement/reachability restrictions unchanged. This remains a heuristic: irregular/open shells can escape it, while tightly surrounded covered outdoor courtyards may be rejected. No claim of exact mesh containment. Actual geometry tests pending. Regression fixtures cover closed shell vs roof-only, uneven ground, rooftops and interiors; full spatial suite/336Lua syntax pass.

## Exterior continuity and slope landing — 2026-09-28

Latest user instruction supersedes earlier same-exterior-cell policy. Random/Directed may cross exterior grid boundaries within the source worldspace. Nearby queries remain in the current physical space; global stage explicitly resolves world.getExteriorCell(floor(x/8192),floor(y/8192),sourceCell) and checks same worldSpaceId. Interiors keep source cell; loading-door phase remains blocked. Source-cell/origin race protection still cancels a stale cast if the caster changes cell before resolution; this is not a destination grid limit.

Observed current log:5no-local-fit,3unsupported-footprint,2different-cell,1success. Separate nav fit tolerances: horizontal12 unchanged, vertical96 TEST instead of spherical12. Actual floor is still collision-ray confirmed; nav height never becomes landing height. Support probes follow the ray floor plane z=centreZ−(normalX*dx+normalY*dy)/normalZ, retaining18unit residual tolerance. Landing lift adds radius*(1/normalZ−1) for the conservative capsule on slopes; prevents its lower sphere intersecting valid inclined terrain. Existing slope limit, floor/clearance/enclosure/path checks remain. No cost/range/record/perk changes. RU/EN empowered Random text now says current world space rather than same cell.

Automated tests cover adjacent exterior grid including negative coordinates, wrong worldspace rejection, vertical nav offset40 accepted/lateral40 rejected and45degree hillside support. Existing spatial and63spell RU/EN tests pass. Gameplay UNTESTED; retest the same open-terrain locations and house shell.

## Random Teleport indoor distance — 2026-09-28

DECIDED / IMPLEMENTED, gameplay UNTESTED. User explicitly removes the minimum distance indoors, for both normal and empowered Random Teleport. `randomTeleport.interiorMinDistance=0` replaces both preferred and fallback lower bounds in interiors. Maximum3200 and exterior preferred1500–3200/fallback300 remain unchanged. Normal still requires a safe reachable point; empowered accepts safe disconnected points. After a full disk search, empowered performs up to5 shrinking disk passes with radius multiplier0.5; each disk starts at zero, so the smallest search radius is NOT a minimum allowed distance. All passes use existing14attempts and shared placement safety; final ordinary reachable fallback prevents empowerment from losing ordinary eligible points. SEARCH logs aggregate rejection reasons once per empowered resolution. No cost/casting/save/perk changes. Tests use actual resolvers with analytic engine fixtures; real indoor gameplay remains unverified. Directed Teleport functionality was confirmed by user before this change.

## Mystic Dodge — 2026-09-28

DECIDED / IMPLEMENTED / gameplay UNTESTED. `requiem.mysticism.mystic_dodge` requires base Mysticism50 and one ordinary perk point. Independent node beside Adept; no mastery or Evasion prerequisite, hence no invented prerequisite edge. Existing funding/save ownership and constellation registration apply.

The perk grants `requiem_mystic_dodge`, a power selector in the existing ability catalog/Magic window. Activate through the existing Active Ability action (not a new Dodge binding). Free, zero cooldown, no native cast/animation. Generic `toggleState` extends RequiemAbilities without adding an effect; state lives in its saved toggles.mystic_dodge. RU/EN notifications occur only on activation. Perk-owned selector reconciliation adds/removes the selector; removal turns mode off. The shared content generator and MWE ability presentation are reused.

movement.resolveDodgeMode selects exactly one profile from the explicit toggle. Mystic requires its own perk but not Evasion Dodge, pays fixed25Magicka once after checks and uses a2second independent timer. No Intelligence/mastery/EAW/spell-cost modifiers, XP event or spell-noise pulse. OFF preserves physical15Fatigue/.35second cooldown. Failed selected profile never tries the other. Both share .18second burst, .16second physical iframe and×1.85 speed multiplier. The common native collision-authoritative Speed adapter receives zero armor load during Mystic burst so armor weight/class does not scale distance. No position write/teleport/new physics or magic immunity; native obstacles remain authoritative. Existing movement-distance physical training remains, no Mysticism XP is awarded.

Shared gates: chargen finished, world unpaused, canMove, moving, not sneaking/swimming/airborne, combat stance. Existing concentration movement ownership blocks Dodge. Only Physical applies medium/heavy body armor exclusion and Evasion perk gate. Transient movement/iframe stops on pause/inactive/load as before; both remaining cooldowns persist without reset on pause/inactive, and serialize in movement onSave/onLoad. Loaded timers clamp to0..configured cooldown (NaN becomes0); toggle changes neither. No save migration.

Automated fixtures execute actual ability controller plus movement state/save functions: heavy Mystic succeeds without Evasion, OFF without Evasion fails, both-perk routing, physical armor block/Fatigue, insufficient Magicka and cooldown no fallback, toggle exploits, swimming/air/canMove locks, fixed one-time payment, selector ownership, toggle persistence and cooldown sanitization. Perk registration fixture checks skill50 and no parent. Levitation regression passes. Actual wall/closed-door/NPC/corridor contact, heavy-armor distance, native iframe hits and UI activation need in-game tests. Values25/2 are TEST / NOT FINAL in balance_config.movement.dodge.

## Mystic Dodge reachable teleport revision — 2026-09-28

Latest user instruction supersedes the non-teleport burst design above. DECIDED / IMPLEMENTED / gameplay UNTESTED. Perk now requires base Mysticism50 AND Adept Mysticism, with owned-perk graph edge; still no Evasion prerequisite. Existing input, toggle, restrictions,25Magicka and2s timer remain. Mystic no longer starts a movement burst: movement.lua queues the intent and resolves in player onFrame, then sends the shared global teleport request. No second Dodge controller, input scheme, spell cast, XP or noise path.

TEST distance = unarmored normal target walk speed × configured player run multiplier × Dodge speed multiplier × Mystic range reference (0.18 s) ×1.30. The reference retains the teleport range when the physical step uses its directional FBX clock. It follows actor-relative movement axes, not camera aim. Shared physical ray shortens destination before obstacles by actor radius; minimum40units prevents negligible movement. Navmesh point must remain within forward range. Both ordinary Directed Teleport and Mystic call teleport_safety.directed: safe floor/footprint/clearance/exterior enclosure, clear chest segment and WALK path with physical segment checks. No wall phasing or loading-door shortcut. Existing continuous exterior-world policy applies through shared global adapter.

After a valid local destination,25Magicka is reserved once and2s cooldown starts; global rejection refunds once and clears that attempt's timer. Accepted global result grants existing .16s physical-contact iframe, without speed burst or magic immunity. Global operation acceptance is not measured arrival, as for existing teleport spells. Transient requests are discarded on load; saved cooldown policy remains. No old-save migration. A save taken in the short interval between payment and global completion is not an explicitly replayed transaction.

All actual Requiem teleports through teleport_destination.move now emit RequiemTeleportArrival. A single player VFX listener waits for destination cell/position (16unit tolerance,2s timeout), then attaches one non-looping hit effect resolved from native Recall: VFX_MysticismHit with its mysticism particle texture. Native Morrowind.esm fields were inspected. Covers Random/Directed (both strengths), Recall, both Interventions and Mystic Dodge. Mark sets a point and emits no arrival. No new asset, sound, persistent gameplay effect or native casts. Vanilla teleports outside this helper are not intercepted.

Automated: actual Mystic destination accepts reachable floor, rejects missing floor/disconnected route/near wall, shortens before far wall; existing spatial suite passes. Movement request/payment/refund/duplicate-result/cooldown/locks/save tests pass; Adept requirement graph checked. Arrival tests verify deferred cell/position, one-shot, engine rejection, timeout/load cleanup. In-game distance, particles in both camera modes and collision remain UNTESTED.

## Separate teleport empowerment — 2026-09-28

DECIDED / IMPLEMENTED / gameplay UNTESTED. Latest user instruction moves all six existing teleport spell empowerments (Mark, Recall, Almsivi Intervention, Divine Intervention, Random Teleport, Directed Teleport) to `requiem.mysticism.empowered_teleportation`, named Empowered Teleportation / Усиленная телепортация. Requires base Mysticism75, Expert Mysticism and the standard perk point. Dependency check and graph line both point to Expert; new node at(.82,.30). No requirement for the general empowerment perk.

Each teleport profile's empowered.requiredPerk now names the new perk, so shared casting authorization uses separate ownership. Existing teleport empowered effects, preparations, Quick rules,1.5cost multiplier and MWE mechanics remain unchanged. General Empowered Mysticism retains its Apprentice/25 gate and is reserved for other eligible Mysticism spells; RU/EN text excludes teleportation. Channel spells remain non-empowerable. Mystic Dodge remains its separate toggleable perk ability with no empowered mode. Active ownership/save restoration use existing Mysticism funding keys; no migration or automatic substitution of old perks.

Tests: actual perk registration/requirements/graph/callbacks and exactly six new profile gates; existing Mark/Recall/Intervention player/global/casting tests pass. Game UI and purchase/cast acceptance pending.

## Directed range doubled — 2026-09-28

DECIDED / IMPLEMENTED / gameplay UNTESTED. User doubles aimedTeleport.maxDistance from20000 to40000world units, TEST / NOT FINAL. Existing shared normal destination ray/range gate consumes this config, including the empowered normal fallback. Near-wall phase approach/thickness are unchanged. Navmesh availability and reachability still constrain actual valid destinations.

## Reachability across water — 2026-09-28

DECIDED / IMPLEMENTED / gameplay UNTESTED. User explicitly permits swimming in route reachability after opposite-shore screenshot010 and PartialPath diagnostics. Shared teleport_safety.reachable now asks for Walk+Swim; placement navOptions and safe landing remain WALK-only and reject water. Full Success, endpoint tolerance and physical path-segment checks still required. No OpenDoor/UsePathgrid added. Applies to Random ordinary reachability, Directed ordinary/fallback and Mystic Dodge via shared gate. Mystic Dodge's swimming-start prohibition remains. No distance/cost/phase/save changes. Analytic regression verifies flags, dry landing acceptance, underwater rejection and incomplete route rejection. Live shore test pending; earlier path-segment-obstructed failures are not automatically resolved by this change.

## Directed Teleport without route requirement — 2026-09-28

DECIDED / IMPLEMENTED / gameplay UNTESTED. User authorizes removing pathfinding for Directed Teleport while retaining building-placement protection. The aimed resolver passes requirePath=false to shared directed safety; default remains true for Mystic Dodge. Normal Directed and empowered normal fallback no longer call findPath; existing empowered phase is unchanged. Keep all targeting/range/nav-snap/behind-surface guards, dry safe landing, footprint, clearance, exterior enclosure and direct physical segment. Random ordinary and Mystic retain Walk+Swim reachability. No costs/distances/perks/save changes. Closed exterior-shell fixture still rejects, as do missing floor/low ceiling/walls. Enclosure is still heuristic, not a proof for arbitrary open/irregular meshes. Manual building/cross-water checks pending.

## 2026-09-28 — Spatial Mastery и общая перезарядка телепортации

DECIDED / IMPLEMENTED / gameplay UNTESTED. Directed Teleport: базовый предел 5600units (~80м), округлённый из 5587.586units в сохранённой диагностике попыток 02:28:29/02:28:33 рядом со screenshot010 (02:28:36). Новый «Мастер пространства» / Spatial Mastery (`requiem.mysticism.spatial_mastery`) требует Мистицизм90 + «Усиленная телепортация», с graph-линией. Возвращает Directed предел40000units (~572м), умножает дистанцию Mystic Dodge на2 и сокращает общий cooldown с3 до0.6с. TEST / NOT FINAL, всё в balance_config; raw skill сам бонусов не даёт.

Один PLAYER interface RequiemSpatialTeleport обслуживает Directed/Random/Mystic Dodge: общий pending lock исключает одновременные запросы; cooldown начинается при успешном global result, отказ освобождает lock без cooldown. Значение фиксируется при запросе; смена режима/заклинания/перка не сбрасывает текущий таймер. Отсчёт dt при неприостановленном мире, сохранение остатка; сохранённый pending восстанавливается как cooldown без повторного перемещения. Prepared release preflight проверяет доступность до оплаты/возвращает reservation. Обычный физический dodge, Mark/Recall/Interventions не входят в этот cooldown. Mystic Dodge расход25Magicka сохранён. Посадка всё ещё ограничена safety/collision: Directed без route, Random normal/Mystic с route; удвоенная дистанция может быть обрезана препятствием. RU/EN perk и динамические MWE строки дальности/cooldown добавлены.

Проверки: spatial cooldown/rules, spatial safety/continuation, Mystic Dodge, Mysticism perks, Mark/Recall/Interventions, 63 spell tooltips RU/EN проходят; 345Lua parse и git diff --check проходят. Реального игрового теста нет. Старые сохранения не мигрируются. См. CHAT_HANDOFF_SPATIAL_MASTERY.md.

## 2026-09-28 — Телепортация завершена и принята

Пользователь подтвердил: «ок давай считать что телепортацию доделали». Текущий объём Mark/Recall/Interventions, Random/Directed Teleport, Mystic Dodge, связанных перков и меню выбора закрыт: IMPLEMENTED / принят пользователем. Дополнительные изменения не требуются до нового задания. Это подтверждение завершения, а не отчёт о прохождении каждого ручного сценария: прежние результаты проверок и ограничения сохраняются, общий статус TESTED для всех сценариев не присваивается. Тестовые балансные значения остаются TEST / NOT FINAL; закрытие задачи не делает их окончательным балансом. Код не изменён. См. CHAT_HANDOFF_TELEPORT_COMPLETE.md.

## 2026-09-28 — Ранги телепортации и обнаружений

DECIDED / IMPLEMENTED / gameplay UNTESTED: по указанию пользователя в spell_catalog добавлены десять существующих записей Мистицизма. Novice: Random Teleport, Detect Key, Detect Container. Apprentice: Directed Teleport, Detect Enchantment. Adept: Almsivi/Divine Intervention, Detect Life. Expert: Mark/Recall. MWE берёт ранги из того же каталога. Новых записей заклинаний/локализаций не создаётся; существующие RU/EN названия рангов используются. Стартовая библиотека остаётся63 уникальных заклинания: десять записей теперь выдаются из каталога, удалены только их дубликаты из additionalSpellIds.

Телепортации теперь проходят общий ranked magic_cost_rules вместо unranked native-cost fallback: существующие Intelligence/armor/mastery модификаторы и округление, matching Mysticism mastery×0.45; empowered multiplier остаётся1.5. Hard mastery gate не добавлен (в текущем дизайне мастерство снижает стоимость). У legacy Detect остаётся прежний фиксированный upkeep; ранги не меняют его формулу. MWE не выводит неиспользуемые cost modifiers для legacy channel. Это уточнение заменяет прежние записи о rankless телепортации; прочие механики не менялись.

Проверки: точные десять рангов в catalog/presentation; все63RU/EN tooltips, starter library, preparation, Mysticism perks, teleport regressions PASS;345Lua parse PASS. Реального игрового теста новых рангов нет.

## 2026-09-28 — Расширение обнаружений Мистицизма

DECIDED / IMPLEMENTED / gameplay UNTESTED: добавлены Ingredients/Ore(Novice3/s), Objects(Adept8/s), Undead/Daedra/Constructs(Adept4/s), Presence(Expert10/s),150ft,0.35s preparation, no empowerment. Новые каналы используют общий modified upkeep; старые четыре сохраняют flat upkeep. Все значения TEST / NOT FINAL.70стартовых заклинаний. Общие object/harvestable и actor resolvers; цвета central theme; существующие два HUD расширены без LOS. Organic current contents, Simple Mining190organic CONT audit, canonical ingredient matrix excludes food/gems/resources. Native Undead/Daedra + vampire state/abilities + audited construct compatibility, fabricants included; ash/corprus living. Один scan с категориями, сохранены secondary key/enchantment inventory markers. Новые проверки PASS, игровой тест не выполнялся. Детали/точные ore IDs/цвета/формулы/ограничения/список файлов: DESIGN/DETECTION.md. Контекст: CHAT_HANDOFF_DETECTION.md.

Creature Detection: Life, Undead, Daedra, Constructs, Presence. Object Detection: Key, Enchantment, Container, Ingredients, Ore, Objects. См. [Detection](DETECTION.md).

## 2026-09-28 — Обнаружение завершено и принято

IMPLEMENTED / TESTED (пользовательское игровое подтверждение): «отлично думаю обнаружение мы сделали все работает». Текущий объём обеих веток обнаружения и последних исправлений принят; задача закрыта. Это подтверждение работы в проверенном пользователем сценарии, не сертификация всех комбинаций модов/сохранений или замер производительности. Предыдущие UNTESTED записи отражают состояние на момент реализации. Тестовые значения баланса остаются TEST / NOT FINAL. Код не менялся. См. CHAT_HANDOFF_DETECTION_COMPLETE.md.

## 2026-09-28 — Защитная ветка

Актуальный дизайн оберегов: [WARDS.md](WARDS.md). WardI Novice, WardII Adept, Mirror Master; Improved Wards50, snapshot и empowered channel. IMPLEMENTED / игровой UNTESTED. Эта запись заменяет прежние сведения о рангах/зарядке/регенерации WP.

## 2026-09-30 — Defense/metamagic

См. MYSTICISM_METAMAGIC.md: пять nodes/sources IMPLEMENTED / gameplay UNTESTED. Уточнение пользователя сохраняет текущий canonical absorption pipeline; требование absorption-before-ward отменено.
