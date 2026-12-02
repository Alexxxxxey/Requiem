# Requiem perk ownership and catalogue

Status: DECIDED / IMPLEMENTED. Focused Lua models PASS; native OpenMW
acceptance UNTESTED. This document defines the maintained owner and API.
Window appearance and interaction are described in [UI](UI.md).

## All Skills keyboard focus — 2026-11-07

DECIDED / IMPLEMENTED. WASD/arrows navigate miniature focus in the existing
overview, E/Enter opens the focused tree, and the existing mouse route remains.
Focus is presentation-only, with no catalogue snapshot/purchase/point mutation.
Shared geometry defines row/column movement; no second skill list. Return from
a tree retains its miniature focus; a fresh opening immediately focuses the
top-left miniature, and no focus is saved between openings. The shared E hint owner
blocks holding Open from purchasing after zoom. Overview/model/owner/hint tests
PASS. Native EN1600×1000 opening, immediate Return, footer and return focus
TESTED; other input/scale cases remain UNTESTED.
[UI contract](UI.md#keyboard-constellation-overview--2026-11-07).

## Physical action hints — 2026-11-06

DECIDED / IMPLEMENTED. Use E purchase, F Character from All Skills, Space
All Skills, Escape Close/Back and R Reset/E Confirm for complete level rewards.
These work without pointing at the hint; no Mouse Left pseudo bindings.
Graph/tabs/allocations, registry/currency/requirements and dependency lines keep
their owners. Scoped renderer/199-perk/19-tree/189-edge models TESTED; native
visual/input acceptance UNTESTED.
[UI contract](UI.md#physical-action-hints-across-owned-menus--2026-11-06).

2026-11-07 — DECIDED / IMPLEMENTED. Screenshot161/user input reports replace
the misleading native Activate/«Включить» purchase hint with an actual menu-local
E, and Backspace All Skills with Space. Remove the native gameplay Activate
purchase registration: GUI input can consume it, and a remapped Space must not
both buy a perk and navigate. Click/E/polling retain the checked purchase owner.
Character Escape uses one latch across raw events, hint polling and native
Interface removal; the first press returns to Perks, a separate second closes.
Poll observed release when KeyReleased is absent. Two syntax checks and seven
focused models TESTED; actual-game input/visual acceptance UNTESTED.

2026-11-07 follow-up — DECIDED / IMPLEMENTED. Character is available only from
the overview, on F and its clickable hint. An open skill or tree transition
rejects admission, including queued callbacks and held F on return. The former
C binding is retired. The later screenshot revision places ordinary navigation
guidance inside one bottom action row, removes the duplicate Open instruction
and selects the top-left miniature on opening. Supplied quest/tutorial prose is
separate and hidden with Character/rewards. Four focused models and three
Lua syntax targets TESTED. The later native EN pass confirms the single-row
overview/tree hints, initial focus, F admission and Character Escape return;
other scales/input remapping remain UNTESTED.

## Owned Character Statistics — 2026-11-07

2026-11-08 later revision —7 active attribute rows after Luck removal. Luck
cannot enter a class draft or level reward through the UI or public progression
transaction; points, +1-per-attribute limits, resource choices, perk catalogue
and dependency graph remain unchanged. All19 skills and7 attributes have
current-function RU/EN descriptions without game-comparison prose. Scoped
models TESTED / PASS, native UI UNTESTED. Native Luck's residual engine use is
separately tracked, not silently neutralized. [Contract](UI.md#functional-skill-and-attribute-descriptions--2026-11-08).

2026-11-08 — Attributes now shares the owned scalar-row/popup renderer with
Statistics: seven current name/value rows, canonical descriptions and actual
base/current/contribution details on direct hover, same passive bottom guidance.
Benefit lines now use separate rows; level-reward hover adds before/after values
for selected attributes through the shared presenter/gameplay getters, with no
spending before confirmation. [Preview contract](UI.md#perk-attribute-hover-descriptions--2026-10-30).
Keep Attributes as the default, Class's text document and the existing modal/
Escape lease. Source Speed and all formulas remain with their owners. Five
Lua syntax checks and four scoped models TESTED / PASS; native appearance
UNTESTED. No perk, balance, requirement/graph, persistence or dependency change.
[Character contract](UI.md#character-sheet-inside-perks--2026-10-31).

DECIDED / IMPLEMENTED. The latest user revision replaces the temporary embedded
SWE window with a third, always-present own tab containing the requested
resource/current-bonus values. The2026-11-08 refinement splits these into34
individual rows, removing the Current Bonuses / All sources included header
and None summary. Existing Requiem readers/formatters supply the data;
SWE is unnecessary. Statistics has18 visible hoverable native wrapped labels
with the shared scrollbar/wheel handling. Retain canonical breakdowns through
lazy getTooltip(id), including current frozen-start resource fields and targeted
ordinary-defense details. Refresh/resize retain list offset; tab changes reset it.
Use the shared scrollable popup with modal-scaled typography, retained scroll,
footer bounds and stale-callback cleanup. Refresh only the selected page.
The Back to perks caption has no duplicate Esc beside its keycap.
Hide the background summary with Character so it cannot
overlap tab headings at smaller sizes. No perk catalogue, funding, progression,
requirements/graph metadata or gameplay changes.
Five Lua syntax targets and five focused reader/renderer/Character/shared-consumer
suites TESTED / PASS, including RU/EN and expanded scrolling. The new list is
native UNTESTED; prior native EN1600×1000 without SWE covered the old15-row view.
The latest same-day follow-up removes Formula from resource headings, uses
plain labels with direct row/text hover handlers and adds passive hover guidance
beside Back in Statistics' bottom row. Four syntax targets and three reader/
renderer/Character suites TESTED / PASS; native hover/font confirmation UNTESTED.
Latest damage-tooltip refinement: show a separate source-backed numeric
calculation for each damage bonus, with no redirect to Attributes or unrelated
categories. Read actual contribution/direct/total fields, retaining percentage
versus flat unarmed units. Two syntax targets and Statistics/shared-attribute
model suites TESTED / PASS; native tooltip appearance UNTESTED. No perk or
combat formula/balance changes.

The remaining2026-11-08 refinement gives every Statistics row a source-backed
numeric calculation, including separate Willpower MR, independently capped
elemental pools, AR/AP metadata, regeneration and mobility/noise components.
All34 RU/EN reader tooltips and scoped actual-owner/Combat consumer models
TESTED / PASS; native appearance/gameplay UNTESTED. The user's accompanying
resistance correction belongs to the existing attribute-effect owner, not the
perk or UI owner. No catalogue, requirement/graph, funding or progression change.
[Resistance contract](ATTRIBUTES.md#independent-magic-and-elemental-resistance--2026-11-08).
[UI contract](UI.md#character-statistics--2026-11-07).

## Novice and Apprentice spell choices — 2026-10-30

REMOVED by explicit user direction later on2026-10-30; removal IMPLEMENTED;
scoped owner/UI models TESTED / PASS; native acceptance UNTESTED. Mastery perks
no longer grant spell choices. Remove reward module/config/state production,
getSpellRewards/learnRewardSpell and appended descriptions; the ordinary registry
purchase/currency/funding remains authoritative. All199perks/189edges, mastery
requirements and effects remain. Normal spell buying/learning and already-known
spells are untouched. No old-save migration, compensation or spellbook purge.
The Perks window contains no spell chooser or resume path. Startup Magic-menu
text only announces availability and retains actual casting guidance.
[UI](UI.md#skill-values-and-removal-of-spell-choices--2026-10-30).

## Paper-stage starting perks — 2026-10-30

DECIDED / IMPLEMENTED; actual staged-leveling/perk-owner/purchase/menu/controller
models TESTED; native fresh-game acceptance UNTESTED. The same owner grants its
configured5 starting points after actual paper pickup commits starting stats, before
leaving Socucius/the training room. The later user request removes automatic
opening: Perks simply becomes available through the ordinary entry. The existing
lockpick-pickup tutorial explains Lockpicking → Cheap Tricks and the Tower
exception. This is guidance, not a free/automatic perk purchase; all skill/tool/
perk/sign exceptions remain. Tab opens the same menu.

RequiemLeveling API13 stageClassProfile validates a complete explicit draft and
stores it in the existing current-save state. Read APIs project the chosen
race/class/favored skills/resources so early purchase prerequisites are truthful.
The later2026-10-31 paper-stage contract applies native/virtual skills, attributes
and resources at actual pickup, then enables ordinary progression/XP. Before
that commit ordinary initializeState does not authorize writes from a staged
profile; afterwards readers use live skills, including training-room gains.
Final stat application cannot reset independent perk funding,
spend receipts or remaining starter pool. No second progression/currency state.

RequiemPerkMenu availability requires Inventory during unfinished chargen, not
just a confirmed profile/Stats. show(options) forwards the optional tutorial
footer to the existing renderer; a normal later opening clears it. The controller
saves its funding receipt so refusals/current loading neither duplicate points
nor open any menu. Remove the old exterior
completion/point message and late grant. Balance remains startingPerkPoints=5;
no migration. Ordinary gameplay consumers now use the same saved paper-stage
readiness; open-menu guards remain.
[Paper-stage gameplay contract](UI.md#gameplay-begins-at-paper-pickup--2026-10-31).
[UI](UI.md#startup-presentation-and-paper-stage-perks--2026-10-30).

## Ключ от поместья Нерано

DECIDED / IMPLEMENTED. Пока поручение Хабаси активно (`TG_ManorKey` от 10 до 49)
и у персонажа нет ключа, Совор Трандел в теме «Поместье Нерано» предлагает
убеждение, подкуп и выход. Обе проверки ведёт общий обработчик Красноречия.
Успех сразу передаёт ключ от верхнего этажа и записывает стадию 50. Подкуп
оплачивается один раз по обычной цене Requiem. Уже добытый ключ можно сразу
отнести Хабаси. [Проверка у Совора](../KNOWN_ISSUES.md#sovor-nerano-key).

## Silver Tongue social checks — 2026-10-28

DECIDED / IMPLEMENTED; focused Lua models TESTED; native acceptance UNTESTED.
Silver Tongue adds15 effective Speechcraft to persuasion/intimidation, increased
to30 against an NPC of the opposite sex. These are flat points, not percentages.
Developer tuning is `perks.speechcraft.silverTongue.dialogueCheckBonus=15` plus
`oppositeSexDialogueExtraBonus=15`; the new extra value is TEST / NOT FINAL.
The shared `social_actor_rules.oppositeSex` predicate reads native NPC records
for both dialogue and the existing trade bonus. Same or unknown sex receives
only the ordinary15; unknown/failed records never qualify for the extra bonus.

The perk still unlocks raw Speechcraft once, clamped0..100. Magic adds its own
`speechChecks` points without multiplication; the combined check remains capped
at150. Bribe cost uses only the unlocked raw skill, so neither flat bonus reduces
it. Opposite-sex trade remains buy×0.90/sell×1.10. Speech25/Haggling prerequisites
and graph links are unchanged. RU/EN descriptions show both live configured
bonuses. No new persistent state is required; current save/load is preserved.

Lover is now IMPLEMENTED at25/40, combining with this perk to40/70 while
counting raw skill once; see [birthsign design](BIRTHSIGNS.md#любовник-и-тень).
Tower/Thief virtual access tiers do not grant ownership or satisfy purchase
prerequisites; the existing199 perks/189 graph edges remain unchanged.

## Level-earned points — 2026-10-29

DECIDED / IMPLEMENTED; models TESTED / native UNTESTED. `commitReadyCharacterLevel`
now calls the existing `RequiemPerks.grantPerkPoints` exactly once on a successful
level commit. Central `balance.leveling.perkPointsPerLevel=1`; ordinary starting
pool5 and temporary test grants are unchanged. This repairs a missing call:
the previous commit only awarded attributes/resources, so100 remained100.
There is no100-point ceiling. A ready XP bar, UI reopen or current load cannot
issue a second point. Confirming rewards may commit the next ready level in the
same sleep-started sequence: that new level earns its own point exactly once.
Each dialog remains a single transaction, with stale-level drafts rejected.

Currency is still only starterPoints in this owner, saved alongside funding.
Pending attribute/resource rewards stay in leveling. No second ledger,
old-level compensation or migration is introduced. A missing currency API
refuses the commit before level/XP mutation. The perk window displays the live
pool on all pages, including behind the class-style level-reward modal. The
modal is part of the existing window owner, with input to underlying perks
blocked until it closes; see [UI](UI.md#level-rewards-and-character-summary--2026-10-29). Catalogue, prices,
prerequisites and all199 nodes/189 edges remain unchanged.

## Ownership and responsibilities

Requiem owns its perk catalogue, requirements, permanent acquisition, currency
and persistence. Learned perks cannot be refunded or reset. Perk Framework is no longer a runtime dependency of these
systems. Its installed files and other third-party dependencies remain
read-only. The local launcher profile and native acceptance are separate from
the absence of a dependency in project code; see [Compatibility](COMPATIBILITY.md)
and [Known issues](../KNOWN_ISSUES.md).

`scripts/Requiem/perk_framework_integration.lua` retains its historical filename
and existing PLAYER registration. It is now the Requiem perk owner, rather than
an external Framework adapter. Existing perk definitions and gameplay callbacks
remain there. No second perk implementation or duplicated gameplay catalogue
is introduced.

The current catalogue contains **199 perks in 19 trees with 189 prerequisite
edges**. Skill thresholds, descriptions, effects, one-point acquisition and
developer balance values keep their existing definitions. NPC perk policies
remain in their existing owners.

## Single source of character state

The player's save-specific `stateData` belongs to the existing PLAYER owner:

- `funding[perkId]` is the sole ownership record and records paid/free-test
  provenance. A known perk is owned exactly when it has a funding entry.
- `starterPoints` is the available Requiem perk-point pool;
  `starterUnlocked` guards the existing starting grant.
- `smithingKnowledge` records learned recipe books separately from perk
  capability and survives respec.

The `active` tables are derived gameplay flags, rebuilt from funding after
load or transaction rollback. They are not an independent ownership ledger.
Perk-point grants and purchase costs use the same owner; there is no
Framework budget alongside the Requiem pool.

`scripts/Requiem/perk_registry.lua` owns registration metadata and operations.
It stores no currency, ownership or save state. Host callbacks provide ownership
queries and transaction checkpoints. Independent registry instances do not share
character state or catalogue caches.

## Registration and requirements

`perk_tree_ui.lua` attaches each definition's stable `treeId`, localized
category, ordering and authored graph coordinates. `getPerkTrees()` derives the
selector from the actual registered catalogue; UI does not maintain a parallel
list of skills or perks.

Every current node has an explicit position, through its registered
constellation or per-perk graph metadata. Coordinates are normalized and no two
nodes in the same tree have identical authored positions. Every dependency
must rise strictly: child.y < parent.y for every real parent. Separate edges
cannot cross, overlap along a segment or touch an unrelated endpoint; an edge
cannot pass through an unrelated node. Actual shared endpoints remain legal.
Keep all prerequisites and visible links when correcting geometry.

The2026-10-26 layout audit corrects One-Handed, Smithing, Conjuration,
Destruction, Illusion, Mysticism, Restoration and Evasion in their existing
registrations; the other11trees retain their positions. Whole-owner integration
checks all199nodes/189edges across19trees for these invariants and unchanged
dependency coverage. Full views, miniatures and geometric zoom use the same
coordinates. IMPLEMENTED / geometry and lifecycle models TESTED; native
readability at different scales remains UNTESTED.

All top-level requirement entries must pass. The shared `hasPerk(...)`
constructor accepts any of its listed parents; multiple separate entries
express multiple mandatory parents. Current definitions use this constructor
and existing Requiem skill/point checks. Labels remain localized through RU/EN
Requiem strings.

Positive prerequisite metadata in `requirement.graph` is authoritative for
dependency lines and internal lifecycle tests. `tree.parent` alone cannot create a gameplay
requirement or dependency line. An omitted requirement contributes no check,
label or link. A hidden unmet requirement still blocks purchase. `hideInUi=true` hides a
requirement regardless of its current result, without weakening its check.
The universal point requirement uses that flag. The header is the single
visible points counter; perk descriptions do not repeat it. Negated and
registration-only metadata does not create a positive prerequisite edge.

## Permanent acquisition and internal transaction cleanup

`purchasePerk(id)` checks registration, existing ownership and live requirements
before invoking the existing `onAdd` once. The point requirement uses the actual
Requiem pool. Its existing callback records provenance, spends one point and
applies gameplay effects. A completed purchase must have recorded ownership;
duplicate or insufficient-point purchases do nothing.

The public `refundPerk(id)` and `respecPerks()` methods always return
`false, 'permanent-perks'`, without changing ownership, points, effects or
knowledge. This applies to paid and free-test perks, before and after load.
The window has no Refund control. This user-approved permanence supersedes
the initial detachment design that exposed reversible acquisition.

The stateless registry retains its internal removal/cascade machinery and
`onRemove` callbacks for isolated lifecycle/transaction tests. It is not exposed
through a player removal operation. Ordinary gameplay has no reset/refund path.

All mutations are non-reentrant transactions. A host checkpoint covers funding,
currency and learned knowledge. If a callback throws or fails to change the
expected ownership, the host restores the checkpoint and reconstructs gameplay
flags, smithing availability, marker abilities and the published Alchemy cap.
The UI receives failure and rebuilds from authoritative state.

## Public API and window

Existing gameplay consumers continue to use `I.RequiemPerks` and its existing
effect queries. `isActive(id)` delegates to registry `isOwned(id)`: registration
lookup plus host ownership, without allocating perk wrappers or metadata tables
on frequent gameplay reads.

The same interface exposes the owned catalogue and operations:

- `getPerkIDs`, `getPerk`, `getPerkTrees`, `getConstellation`, `getPlayerPerks`;
- `canAffordPerk`, `purchasePerk`;
- `refundPerk`, `respecPerks` remain refusal-only methods.

Perk objects expose names, descriptions, tree/category/graph metadata,
dependencies, ownership and requirement evaluation. Returned metadata tables,
tree lists and save snapshots are detached copies; UI callers cannot mutate
the registered catalogue or character state.

The configured perk action opens Requiem's window after character-profile
confirmation, initially showing All Skills when no level rewards are pending.
Pending rewards take priority as described above. No tree snapshot,
perk-node selection or detail document is created until the user opens a miniature.
Keyboard/mouse miniature focus alone is read-only; see the Nov7 contract above.
Overview shows unframed names/constellations without a last-tree return button.
All trees are selectable. Learn clicks and menu-local E, including polled
GUI-consumed input, share the same checked purchase handler. It only
runs for an available selected node in this window's Interface mode, outside
the tree selector. Closing or changing mode makes input and stale hints inert;
held/repeated input cannot rebuy an owned node. Space returns to All Skills.
No native gameplay Activate handler or additional input action is registered.
The window preserves its sky, stars, prerequisite lines, requirement card,
zoom/selection, logical UI-layer sizing and RU/EN text. All Skills uses the
read-only batch `perk_constellation_model.overview` snapshot for actual miniature
constellations, ownership styling and all existing dependency lines; learned/
total counters are not displayed. It hides
the last perk panel completely. Native wrapped detail text and short in-window
miniature-to-tree zoom transitions are presentation-only; they never mutate the owner or duplicate
Interface mode. Native acceptance remains UNTESTED. There is no old-menu
fallback or handoff to Perk Framework. Opening, switching trees and rendering
do not acquire or remove perks.

The optional four-direction navigation also opens this same window through an
explicit Up/Perks choice. `I.RequiemPerkMenu`, exposed by the existing registered
perk_stats_autopen host, provides `isAvailable`, `canOpen`, `show` and `isOpen`.
Availability checks enabled preview + confirmed profile, plus native Inventory
while chargen is unfinished; opening additionally
requires no current mode/window and is idempotent rather than toggling. The
dedicated action's enable switch controls that shortcut only. The optional
caller releases its Interface before handoff and also respects native Stats
permission. No second renderer, purchase route or automatic Inventory/Stats
opening. The existing debug event remains a separate developer route. Focused
real owner/preview models TESTED; native handoff UNTESTED.

Character summary and level rewards are now IMPLEMENTED (2026-10-29): current
level, XP bar and live current/maximum resources appear on every page. Pending
rewards open their own page before All Skills, including through ordinary
navigation/hotkey. Confirmation returns to the overview; purchases keep their
existing route. [Current layout/lifecycle](UI.md#level-rewards-and-character-summary--2026-10-29).

2026-11-08 — DECIDED / IMPLEMENTED: character-level XP and, after the follow-up
request, all19 overview/opened-tree skill bars use the shared framed gold
resource-meter skin with18px design height and their existing widths. Give
miniature halos enough clearance and place detailed XP beside the skill level;
the main graph and progression rules are unchanged. Four Lua syntax targets and
three renderer/model/geometry suites TESTED / PASS; native appearance UNTESTED.

Latest same-day overview-only refinement: miniatures use75% meter width/height
(13.5px design height), centered below the skill heading. Detailed skill and
character-level meters retain18px. Two syntax targets and the actual renderer
suite TESTED / PASS; native appearance UNTESTED.

The next detailed-skill refinement sets the opened-tree meter width to355
design pixels (previously610), retaining18px height and its left edge. Overview
sizing and captions stay unchanged. Two Lua syntax checks and the actual
renderer suite TESTED / PASS; native appearance UNTESTED.

Latest numeric-caption refinement: character header, opened skill and Character
Class page omit numeric XP. Keep level values, all bars and maximum/unavailable
skill statuses; close the removed character-header row's gap. Four Lua syntax
targets and renderer/RU/EN Character model suites TESTED / PASS; native appearance
UNTESTED. Progression mechanics and save state remain unchanged.

## Save and load

The PLAYER owner saves a detached `requiemPerkState` containing the current
Requiem state and restores derived effects directly from funding. Loading must
not re-run purchases, spend points, refund them or grant a second starting pool.
Smithing knowledge/capability and the Conjuration marker and Alchemy publication
are restored through their existing Requiem hooks.

No Framework ownership import, old-save migration or compatibility fallback is
provided. Acceptance uses a new character or a save made by this implementation,
as required by [the development save policy](../DECISIONS.md).

## Validation boundary

Focused registry models cover purchase gates, duplicates, detached metadata,
independent instances, any/all/group cascades, omission/hidden semantics,
leaf-first removal, reentry and complete rollback after callback failures.
The actual PLAYER-owner fixture checks all 199 registrations, all 19 trees and
all 189 links, every real acquisition callback, refusal of public removal/reset, point accounting,
gameplay-effect restoration, marker/Alchemy/smithing behavior and current
save/load. Window models cover all-tree access, actions and input/layout cleanup.

These model checks PASS; they do not establish native rendering or gameplay
acceptance. Pending checks include opening with Perk Framework disabled,
all-tree readability, physical E purchase/Space/Character Escape feedback, removal refusal and current-version
save/load with gameplay effects. Use the [scoped recipe](../DEVELOPMENT.md)
and maintain remaining checks in [Known issues](../KNOWN_ISSUES.md).
