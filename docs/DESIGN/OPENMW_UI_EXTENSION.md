# Optional OpenMW UI experiment

## Pack guar actions — 2026-11-10

IMPLEMENTED / TESTED in the patched build. Native focus on Velas’s purchased guar shows the primary pack inspection verb and the available wait/follow order. Cities supplies the labels for the owned reference. Core resolves the current F target and reach. The standard actor combat and visibility rules apply. [Pack guar](REQUIEM_CITIES.md#velas-orans-pack-guar).

## Moving books retain pickup identity — 2026-11-08

FIX IMPLEMENTED; three production syntax targets, five scoped Lua models and
companion provenance TESTED / PASS. User OBSERVED: any book can temporarily show
Read while moved with Lua Physics Engine, then return to Take when settled.
The old model treated every false isOrdinaryWorldBook result as special/native
Read activation, conflating content identity with live enabled/count/container
eligibility. A temporary-state model reproduces Steal becoming Read on the old
branch and passes after the correction. The exact live transient field has not
been captured; native physics replay remains UNTESTED.

book_read_rules.hasSpecialActivation now checks only actual MWScript/reference
quest-variable activation. The card and existing GLOBAL pickup owner share it.
Ordinary book identity stays Take/Steal; removed/carried book references produce
no world card. Independent F reading keeps its conservative state, actor,
quest and common-range checks. No invalid or unavailable pickup is authorized.
Scripted/quest books retain their native activation/reader route, and magical
scroll reading remains forbidden. No balance, input, save, registration or
engine change. Read-only audit of installed Lua Physics1.3 confirms movement
teleports the current object without rewriting Book records/activation flags;
no dependency edit or new required dependency is introduced.
[Native check](../KNOWN_ISSUES.md#moving-book-action-flicker--2026-11-08).

## Complete world actions across reach boundaries — 2026-11-08

DECIDED / IMPLEMENTED. Latest explicit user direction supersedes both gray
out-of-reach rows/Move closer and the proposed minimum-of-separate-ranges gate.
Card presentation and every owned contextual action use ONE native activation
limit: iMaxActivateDist (normally192). Use the same camera-to-hit distance minus
actual third-person orbit, and the same compensated ray endpoints. Do not keep
extra crafting/trap reach or a separate body-origin pocket/furniture radius.
There is no distance-gray state, hint or reserved hint line. A newly admitted
card contains all otherwise eligible actions. Actual focus/range loss retains
the complete existing0.20s presentation snapshot, then hides it as a whole;
it never changes action admission or permits using a stale snapshot.

world_interaction_range owns the live GMST limit and the centralized192 fallback;
world_focus owns local camera/surface geometry. All F actions now recast and
classify the exact object on input. Stations, Read, trap checks/disarm, apparatus,
enchanting/cooking and furniture use that same limit. Pocket entry/lifetime use
the admitted NPC surface, preserving the rear sector, perks, life and combat.
GLOBAL pocket transfer rechecks those shared rules plus the origin separation
admitted by the current PLAYER surface check, as in the existing owned Book
route. This avoids rejecting a reachable NPC because its origin is farther away.

Preserve the same origin-relative surface through delayed probe selection/equip
and the aimed apparatus's laboratory list; recheck common reach on execution.
The unrelated nearby-tool discovery radius stays unchanged. Old forgeDistance320,
pocket access.maxDistance192 and the trap/context+48 allowance are removed.
Unchanged non-distance permissions still determine whether an action exists.
Sun's Dusk remains optional: observe supported descriptors, retain its original
non-distance refusal reasons/handlers and do not call providers again. A card
withheld by shared reach keeps the original survival popup delegated/suppressed.
No dependency edits, native binary/API change, input binding, registration or
save-schema change; surface offsets and previews are transient/current-load reset.

TESTED:15 production Lua syntax targets,14 focused Lua suites,242 registered
package paths and generated companion provenance. Covers one live limit in FP/TP,
changing the GMST to256 for all families, fresh crafting F refusal/success,
NPC origin220/surface180 with successful GLOBAL transfer and closure at193,
large trap/apparatus origins, delayed rechecks, no gray/hint/partial cards,
non-renewing whole-card grace, provider suppression and existing UI consumers.
Native full-profile rendering/input UNTESTED. Expanded companions refreshed;
no ZIP or engine rebuild. [Pending checks](../KNOWN_ISSUES.md#world-action-reach-presentation--2026-11-08).

## Coherent book actions in both camera modes — 2026-11-08

Historical implementation; its book-only/context-only cutoff is superseded by
the complete-action range policy above.

IMPLEMENTED. User reports intermittent first-person Read/Take loss and no Read
in third person. Ordinary book cards now require native book focus: a missing
native target retains the complete prior card only for the existing 0.20s, then
hides it. A still-fresh context Read descriptor cannot create/revive a partial
Read-only card. Farther trap/station contexts keep their existing fallback.

For an ordinary book still identified by the native focus API, a disagreeing
auxiliary render ray may rebuild only the same book-read descriptor through
the existing policy/range classifier. Recheck the exact native object; never
admit a different action, quest/scripted book, invalid state or remote Read.
This stabilizes display/control acquisition; F still requires its independent
fresh exact-object ray and GLOBAL validation. No read/pickup is performed by
the display path.

The common world_focus.cameraDistance reads actual orbit distance, zero in FP.
Book trace length includes that distance and Read reach uses camera-to-hit minus
orbit distance, matching [pinned native focus](https://github.com/OpenMW/openmw/blob/f4bec41444214a7903bebd178389ca22ca13f646/apps/openmw/mwworld/worldimp.cpp).
This avoids measuring a head-height book from the feet or truncating its trace
behind the character. Ordinary activation depth remains unchanged, including
on input. Other actions retain the previous camera search envelope; no forge/
trap/pocket range or third-party provider changes.

TESTED: all three reproductions fail on preceding code; seven Lua syntax
targets, eight scoped card/context/input/book/survival/selection/HUD suites and
companion provenance pass. Covers a 500-unit orbit/head-height book at depth 180,
depth 193 refusal, FP render disagreement, fresh F success/miss, Take/Read
cohesion and no partial-card revival. Native full-profile replay UNTESTED.
[Pending check](../KNOWN_ISSUES.md#book-action-coherence-in-fptp--2026-11-08).

## Same-frame additional actions — 2026-11-08

DECIDED / IMPLEMENTED. The first native card must include its eligible Requiem
extra action, rather than adding it after the 0.05s async scan plus 0.10s metadata
refresh. Before reading the descriptor, the existing PLAYER onFrame card calls
RequiemContextActions.refreshWorldPrompt(nativeObject). The same core owner
casts one synchronous rendering ray at the acknowledged interaction point,
matches the actual hit to that native object (with the focused-book display
exception above) and uses its existing classifier,
target, eligibility, controls and miss-grace path. The read-only getWorldPrompt
remains a separate getter. No new input/target owner, fake hit point or range bypass.

A newer frame sample invalidates only older asynchronous HUD scans, not the
independent F input revalidation callback. The ordinary scan timer is reset by
the frame sample; asynchronous scanning resumes when frame sampling stops or
there is no native focus, preserving farther-context/native-less furniture.
Frame misses use elapsed real time, never one scanInterval per rendered frame.
UI, pause, invalid target, choice, release and current-load guards remain.

Live action/detail/key/binding/disabled changes, including observed Sun's Dusk
rows, refresh immediately instead of waiting for item-stat metadata. Stable
cards still avoid rebuilding; the metadata interval and 0.20s hide delay are
unchanged. Sun's Dusk providers/handlers are not re-evaluated or modified.
Core works without the companion; no engine API/binary/registration change.

TESTED: first-card acquisition regression fails before the fix; four Lua syntax
targets, eight scoped card/input/context/book/survival/selection/HUD models and
companion provenance pass. Native rendering/input/performance acceptance is
UNTESTED. [Pending check](../KNOWN_ISSUES.md#additional-action-acquisition-delay--2026-11-08).

## Context-scan handoff keeps the whole card — 2026-11-08

IMPLEMENTED. The Nov7 display snapshot did not cover native focus disappearing
while the asynchronous context scan still returned the same chest on its own
miss grace. Rebuilding that as context-only removed Open before the other rows.
The core's existing read-only getWorldPrompt now marks its retained descriptor
with fading=true after a missed scan. The card ignores fading descriptors as
new presence. A native-to-context-only handoff for the same object keeps the
complete prior snapshot for the original 0.20s deadline, without refreshing it.
Source changes trigger an immediate presentation update; actual reacquisition
refreshes presence normally. Fresh farther context can become context-only after
that deadline; different targets replace the old card immediately.

No extra target/input owner or timing constant. Native focus and provider/input
validation retain their existing owners. Snapshots still exclude descriptors,
object references, callbacks and the freshness flag. Genuine farther-context,
native-less furniture, Sun's Dusk, combat and lifecycle behavior remain supported.

TESTED: regression fails on the preceding code at the missing Open row; four Lua
syntax targets, seven scoped card/context/survival/input/HUD/selection/book models
and generated companion provenance pass. Native visual replay UNTESTED. Refresh
current core and expanded companion; binaries are unchanged.
[Pending check](../KNOWN_ISSUES.md#context-action-focus-loss-flicker--2026-11-08).

## Appearance editor is optional only — 2026-11-08

DECIDED / IMPLEMENTED. The full-body appearance/review controller now exists
only in this optional companion. Core and RequiemUI open native RaceDialog with
Requiem styles, without a separate review or repeat native Edit route. This
supersedes earlier statements that core shares the preview/camera/reverse turn.
The registered PLAYER/VFS path and common GLOBAL race-stage bridge stay single.

Generate the overlay from tools/engine_ui_source/chargen_race_preview.lua, whose
source hash is embedded in the output. This template is excluded from the main
package. Core delegates to scripts/Requiem/native_race_menu.lua. An optional
overlay without exact numeric REQUIEM_CHARGEN_MODE_CLEANUP1 delegates to that
same native route; world-card/discovery update, events and persistence remain
available independently. Matching patched engines retain inline editing,
footwear handling, safe native cleanup, camera and current-session persistence.
The cleanup-only experimental engine can still use its safe native Edit route;
ordinary unpatched OpenMW cannot enter it.

Controller, optional editor and package/layout models TESTED / PASS. Actual new
ordinary/optional native startup and RU/EN rendering remain UNTESTED. No engine
rebuild, native addon change, dependency edit, balance value or save migration.
[Core contract](UI.md#native-race-dialog-without-the-engine-patch--2026-11-08),
[acceptance](../KNOWN_ISSUES.md#native-race-entry-and-optional-appearance--2026-11-08).

## Beast-race footwear during appearance editing — 2026-11-07

DECIDED / IMPLEMENTED. Before applying an appearance whose native Race.isBeast
is true (including Khajiit/Argonian), remove the currently worn Boots instance
through RequiemEquipmentCompatibility.requestUnequip. Wait until the actual
slot is empty before queuing native appearance apply. This avoids rebuilding
a beast body with retained humanoid footwear. Other slots/instances are kept,
boots remain in inventory and are not automatically re-equipped on returning
to a humanoid race. No racial/item record or general equipment-rule change.

Use the existing paused onUpdate(dt=0) and deferred full-map equipment owner;
no extra setEquipment writer, frame handler or engine patch. Appearance remains
pending/Continue-disabled while removal waits. Rejection uses the existing
error/Retry presentation. Pending appearance application is transient; current
load starts a new session and reconstructs removal from the desired tuple and
actual native equipment, with no saved item reference or migration.

TESTED: controller syntax, actual generated appearance/engine/hint model and
actual shared equipment-owner model. Cover both official beast races and a
custom beast, humanoid preservation, delayed removal, unrelated slots/inventory,
Continue gating, repeated sex changes, refusal/retry, paused composition with
robe rules and current-save/foreign-focus recovery. Native visual acceptance
UNTESTED. [Pending checks](../KNOWN_ISSUES.md#beast-preview-footwear--2026-11-07).

## Appearance bottom actions and Steal caption — 2026-11-07

DECIDED / IMPLEMENTED. Screenshot166 shows the capable appearance editor's old
Continue panel and scattered camera guidance. Replace that panel with the
existing shared action-hint strip: plain orbit/zoom guidance and E Continue at
the bottom of the logical screen. A dedicated interactive hint layer sits above
the existing chargen input shield. Movable editor/details panes reserve its
measured height, including compact/Retina screens. Camera gestures/arrows keep
their existing body-region callbacks; their duplicate guide text is hidden.

The same generated PLAYER owner forwards raw E and polls the common hint
owner. Continue still requires the latest actual tuple/native apply receipt,
and only native finish releases the dock lease. Pending-held E, stale clicks,
foreign focus, load and inactive cleanup retain the common guards. No new
registration/native API/binary. Core exposes only an optional camera-hint
visibility parameter; its ordinary fallback keeps its existing presentation.
Remove obsolete enhanced footer geometry, retaining current appearance saves.

World pickup actions read the existing context owner's exposed
isOwnershipCrime predicate: foreign personal ownership or denied faction use
shows Steal/Украсть; player/free/permitted faction items show Take/Взять.
Only the previous Take branch changes. Reading, containers, provider actions
and all actual activation/crime mechanics retain their owners.

TESTED: eight scoped Lua syntax files, eight focused appearance/card/context/
survival/hint suites, generated companion provenance and paired locale keys.
Native visual/input/quest-permission acceptance UNTESTED.
[Pending checks](../KNOWN_ISSUES.md#appearance-action-strip-and-steal-label--2026-11-07).

## Whole-card disappearance grace — 2026-11-07

DECIDED / IMPLEMENTED. Keep all visible action lines together with the title,
stats and details for the existing 0.20s focus-loss interval in both camera modes.
This supersedes the Nov2 action-stripping rule. Native Activate, primary provider
actions, context F and survival F/R remain visually in place until the whole
card expires or is replaced. Freeze a display-only snapshot: copy key/action/
detail/disabled and plain item fields, never provider targets, callbacks or
eligibility. Actual focus, input revalidation and the survival presentation lease
still release immediately. Existing combat/menu/object/world/load cleanup wins.
No new target grace, binding, gameplay balance or binary/API change.

TESTED: actual card/controller and four related context/survival/HUD suites,
three syntax targets and companion provenance checks. Native visual replay is
UNTESTED. The Goodbye footer is a separate change to the existing optional native
theme, with no engine rebuild: [UI contract](UI.md#dialogue-goodbye-footer--2026-11-07).

## Seat and bed world cards — 2026-11-04

DECIDED / IMPLEMENTED. Requiem's core interaction provider supplies the
localized object noun and bound Activate verb for usable furniture. Engine
UI draws the verb once, above the noun. Nameless statics use the reviewed
chair, stool or bench label; a native bed keeps its localized record name.
Tucked seats retain the noun and suppress Sit down. The card's short
display grace retains the noun and action text (Nov7 revision). Sun's Dusk primary actions and secondary
bindings still use their existing dispatch. [Checks](../KNOWN_ISSUES.md#benches-seat-clearance-and-furniture-cards--2026-11-04).

## Silent exterior location titles — 2026-11-04

DECIDED / IMPLEMENTED. User revision removes Location discovered text and all
audio calls/settings. The first-visit banner contains only the large translated
name and separator, with the existing fade/timing. Only named exterior cells
qualify; entering an interior cancels an active/pending exterior banner and
never announces or adds a new interior visit. Adjacent town cells still group
by worldspace/native name. Current saved exterior visits remain valid; no
migration or history import. The saved set is still copied on save/load.

Removed obsolete header size/height and sound ID/volume/pitch tuning plus the
unused paired locale heading key. Keep duration4.5s and remaining layout values.
NPC captions now use the shared core’s reviewed role-name exceptions, described
in the [UI identity contract](UI.md#npc-role-labels-before-introduction--2026-11-04).

TESTED: three Lua syntax targets, four scoped model suites and companion
provenance/RU-EN/exclusion checks. Discovery tests forbid audio and heading
localization, check exterior-only notices/interior cancellation, town grouping,
menu/pause/HUD/fade/resize and current-save isolation. Native post-change visual
replay is UNTESTED; the Nov3 screenshot below predates this revision. Expanded
companions refreshed; core identity change also requires current main Requiem.
Same engine binaries, no ZIP, new registration, gameplay balance or external edit.

## World actions and first-visit banners — 2026-11-03

DECIDED / IMPLEMENTED. Remove generic Use from ACTI: native Activator.activate
returns NullAction for ordinary actors, and signs/decorations share the class.
Known Requiem/Sun’s Dusk providers remain authoritative for advertised actions;
scripted activation itself is unchanged. Lock captions use security_rules.resolveLock:
LOCKED=Pick lock, KEY_ONLY=Key required, unlocked=Open/Gather. Open doors retain
Close; stale numeric lock level does not imply locked status. Perks, keys, traps,
crime and actual input admission remain with their existing owners.

The existing world-card controller promotes a supported Sun’s Dusk binding
Activate row to spec.primary above the object title. Remove it from secondary
survival rows and suppress a duplicate native verb. Preserve disabled alpha,
reason/detail and the unlabelled key policy; Shift/F/R rows stay secondary.
Title remains the real object name or localized Water source for an unnamed
well. Standalone supported-descriptor presentation remains usable.

location_discovery runs through the existing generated PLAYER overlay with
update/save/load/release hooks. Use the native non-picking Notification layer,
Requiem gold/shadow typography, top-center heading and larger translated cell
name, a thin separator and4.5s fade. Use native sound skillraise at volume.45,
pitch.9; no copied audio. All tuning is balance.uiPresentation.locationDiscovery.
Interiors key by cell ID; named exterior cells key by worldspace/native name so
walking across town grid boundaries does not announce again. Ignore unnamed
exteriors/region grids. Intro cells count silently until isGameplayReady; pending
current discoveries wait for menus/pause/HUD hide. Freeze active time while
hidden, sound once on display, replace pending locations on travel and remove
an old banner after leaving its location. Ordinary revisits and current-save
reload do not replay it. Persist a copied plain key set; no legacy/native visit
import, UI-state serialization, XP, map markers or input/pause ownership.
The feature is part of the separate Engine UI companion, not mandatory core/HUD.

TESTED: six production/generated Lua syntax targets, six scoped consumer models,
229 registrations and companion provenance/RU-EN/single-owner/exclusion checks.
Models cover signs/unknown scripts, shared lock statuses, action-before-title,
water/card/lock/chooser/skill HUD regressions, discovery grouping, intro silence,
menu/pause/HUD/fade/resize, one sound, pending replacement and save isolation.
Native RU visual TESTED in a minimal isolated vanilla scene: top-center
«Открыта новая локация / Сейда Нин». Native fixture extended display to120s only
for inspection; shipping duration remains4.5s. Full-profile transitions/save-load,
EN appearance, actual sign/lock/well replay and subjective sound fit UNTESTED.
Expanded companions refreshed, binaries unchanged, no new ZIP or external edits.

## Hide the entire combat actor card — 2026-11-02

DECIDED / IMPLEMENTED. User correction replaces Talk-only hiding: show no
world-card content for a fighting living NPC/creature, including identity,
actions/context/survival rows and footer. Unknown/expired combat state also
withholds the card until a fresh quiet reply. Keep the same lightweight actor
query and native focus/activation; do not filter the selected target or add HP.

Model.isHiddenActor is shared by model and controller. The controller destroys
the displayed card and clears passive-grace content immediately, preserving the
pending combat query so polling and post-combat restoration continue. Renew
native suppression and core caption delegation even while no card is drawn.
No old native tooltip, context HUD or resource-HUD name should substitute for
it. Ordinary quiet-actor focus gaps may retain the same still-fresh reply during
the existing passive grace; another target, expiry, menu and load discard it.
Death restores ordinary corpse Search; per-reference introductions persist.
The separate [optional HUD](UI.md#enemy-health-above-attackers--2026-11-02) draws Health above active attackers.

TESTED: two production Lua syntax targets, three scoped consumer models and
companion provenance/single-owner checks. Explicit tests cover unknown race,
known name, combat suppression without .20s grace, continued polling, return
to peace, native/context suppression while empty, unchanged actual focus,
corpse recovery, stale replies, ordinary grace and survival/resource consumers.
Native visual replay remains UNTESTED. Expanded world_selection_v1 and
world_tooltips_v1 companions updated; same binaries, no ZIP or new config.

## Plain activation verbs and actor combat state — 2026-11-02

DECIDED / IMPLEMENTED. Ordinary Activate has no keycap/name in world prompts:
show Refill water like Talk/Open. Additional F/R remain. ShiftActivate keeps
only Shift. Core context_ui accepts explicit key=false for this presentation;
Sun’s Dusk descriptors retain their original binding and handler. String stamps
support the false key, and both standalone and composed layouts omit its frame.
Unknown/custom Sun’s Dusk fallback remains owned by that mod.

The follow-up above requires a current inCombat=false response for the whole
living actor card. Combat with another NPC also suppresses it. Living creatures
still have no Talk offer; corpse Search remains. PLAYER cannot directly inspect another
actor's AI: extend the existing actor_inspector request with interactionOnly,
return only actor identity, request token and boolean from public local
I.AI.getTargets('Combat'). Never collect inventory/effects or alter AI for hover.
The generated existing PLAYER overlay forwards RequiemActorInteractionState
into world_tooltips. No second registration, full debug reply or engine patch.
Poll only the current living actor using the existing refreshSeconds=.10;
expire state via worldCard.actorStateSeconds=.35. Unknown state now withholds
the whole actor card until the first quiet reply. Actor/token checks reject old target/load/menu
replies. Clear transient state with the existing card lifecycle, persist none.

TESTED: seven production/generated Lua syntax targets, five distinct scoped
consumer models,226 registrations; generated-overlay/source hash and single
PLAYER routing checks. Includes peaceful/combat/third-party opponent/unknown,
quiet-state expiry and return, stale target/load replies, light-vs-debug query,
plain Activate rows in standalone/card layouts, preserved Shift and F/R,
provider/dispatch/fallback, context locks and chooser regressions.
Native appearance and combat transition replay remain UNTESTED. Refresh the
expanded companion and core, restart the same test app; no rebuild or ZIP.

## Passive hide grace and localized door titles — 2026-11-02

DECIDED / IMPLEMENTED. Follow-up user direction removes the gold selection
marker completely; assisted third-person targeting remains. No selector HUD
element is created. The shared world-card controller retains title/stats/details
for balance.uiPresentation.worldCard.hideDelaySeconds=.20 after focus disappears,
regardless of camera mode. A new target replaces it immediately. Retained content
is display-only: the Nov7 revision retains action text/keycaps too, but never
an activation target/callback or the survival presentation lease for a missing row.
Menus, pause, hidden HUD, invalid/depleted objects, pickup into inventory,
cell change, release, renderer failure and current load bypass/reset the grace.
Only real target presence refreshes its deadline. No persistent display state.

Teleport-door titles now prefer destination Cell.displayName, the public engine
name incorporating installed .cel translations. Fall back to Cell.name, then
the door's record name if needed. This matches the existing shared teleport
name policy without importing its GLOBAL-only module into PLAYER. Never rename
CELL identities, destination links or external records. Russian official .cel
files are present in the reviewed local game data. English/localized content
continues supplying its own display name; an absent third-party translation is
not invented and a Lua menu-language change cannot translate content by itself.
No separate language omwaddon or engine rebuild is required for these changes.

TESTED: four production Lua syntax targets, world-card/selection/survival models
and223 registered paths. Models cover .20s expiry without self-renewal, immediate
new target, same-target return, no stale actions/leases, pickup/menu/cell/load
cleanup, translated/English/empty/missing destinations and no marker creation.
Native post-change visual acceptance, including both camera modes, remains
UNTESTED. Existing native smoke evidence below predates this follow-up.
Expanded world_selection_v1 and world_tooltips_v1 companions are refreshed;
prior ZIPs/previews remain earlier snapshots.

## Assisted third-person interaction — 2026-11-02

DECIDED / IMPLEMENTED. The user selected a basic BTPS-like scope: convenient
nearby visible target selection (the marker was removed by the follow-up above). This optional companion extends
the existing world-card owner; no second PLAYER registration or activation
handler. A valid center target wins. Otherwise score nearby named items,
containers, doors, activators and actors by screen proximity, physical distance
and a small current-target preference. Probe up to three bounding-box points;
require an exact unobstructed rendering-ray hit and native activation distance.
World-to-viewport x/y are pixels on this pinned engine and must be normalized
by ui.screenSize(). Statics are outside the public nearby candidate lists.

The fifth patch, openmw-0.51-world-selection.patch, adds PLAYER-only private
selectionVersion=1, setSelectionPoint(self, Vec2/nil), getSelectionPoint(self)
and ui.REQUIEM_WORLD_SELECTION=1. Validate actual player, world epoch, finite
normalized coordinates; renew a two-frame main-thread lease, clear on world
reset. A scoped native guard applies the viewport ray only in updateFocusObject
and Player::activate, and only in ThirdPerson. Native range, eligibility,
GUI/cursor paths and ownership/theft remain unchanged. Spell/combat focus is
unscoped and unchanged. This specifically extends the earlier no-focus-change
world-card contract for the optional selector only.

Lua releases the point in menus, pause, hidden HUD, disabled controls,
first person, missing capability or renderer failure. No selection marker is
drawn after the follow-up above. No persistent selection, synthetic activation or
save migration. Existing context actions use the same acknowledged viewport;
the optional Sun’s Dusk bridge integrates its public SharedRay v1 setter.
Tuning: balance.uiPresentation.worldSelection. No gameplay balance change.

TESTED: seven Lua syntax targets/seven consumer models, registrations; exact
five-patch replay, unchanged spell/range/GUI paths and compiled C++ lease/scope
proof; build/package helper tests; ARM64 Release build, signatures and CLI.
Native isolated-profile checks: off-center basin and coin selected/marked,
ordinary Space picked each up and advanced/cleared focus; Sun’s Dusk R used the
selected basin; F/R shared keycap appearance; Esc hides card/marker. The fixture
must EnableInventoryMenu after skipping chargen: native pickup correctly stays
blocked without that permission. No production restriction was weakened.
Native broad object-family/crowd/occlusion acceptance, rapid camera motion,
first-person transitions and full save/load remain UNTESTED.

Ready expanded distribution: dist/openmw_ui_test/world_selection_v1/; app ID
org.openmw.requiem-ui-test.world-selection-v1. Use its companion launcher.
The old world_tooltips_v1 binary supports cards but lacks assisted selection.
Core/Requiem UI and Sun’s Dusk remain independent optional installations.
Five patches authenticate16 original engine files; accepted source prefixes0–5.

## Optional survival prompt composition — 2026-11-01

IMPLEMENTED: the existing world-card renderer consumes optional
RequiemSunsDuskCompat descriptors and renews their presentation lease only after
successful composition. Bath statics outside native focus can use their existing
survival target without a false native Activate action. Failure/menus release
the lease and the core adapter restores its shared standalone prompt.
Sun’s Dusk and Requiem UI remain optional. [Contract/status](COMPATIBILITY.md#optional-suns-dusk-world-prompts--2026-11-01).

## Lua world cards and NPC introductions — 2026-11-01

DECIDED / IMPLEMENTED. The separate companion now renders one compact,
noninteractive, borderless gold HUD card below the crosshair using core
context_ui/MWUI typography. Read the patched engine's actual focus. Display an
action, bounded name, canonical Normal damage/armor, weight/value. The latest user instruction removes weapon penetration from
world cards. No enchantment prose, condition, power damage or debug rows.
Use existing itemTooltipSpec, Combat, compact stats and tempered-name owners.
Do not alter activation or add an Activate binding label that can be wrong.

Extend the existing context-action owner with read-only getWorldPrompt(object)
and a renewable presentation lease. Merge its exact current F action and lock
detail into the card; do not duplicate perk/tool/trap/action admission logic.
Only the existing detected-trap owner can reveal a trap warning. Context-only
targets beyond native Activate reach retain their F action without a false
native-action offer. Loss/failure of the renderer restores the old context HUD.
The optional HUD and the world card obtain names from the same core interface.

2026-11-08 book action update — IMPLEMENTED: ordinary world books/scrolls now
advertise E Take/Steal, matching core pickup, with a separate F Read supplied by
the existing context descriptor. Shared core book policy retains native Read
wording for special quest/MWScript activation. This is a Lua presentation change
in the owned companion; no engine patch change. Scoped model PASS; native
world-card/input acceptance UNTESTED.

Core's RequiemActorIdentity player script owns the per-reference introduction set. Before
actual Dialogue entry show NPC race; afterwards show native name. A real
UiModeChanged Dialogue event with valid living NPC and actual Dialogue stack
marks that reference. Hover, idle Hello, activation failure and pockets do not.
Persist the plain ID set through the core identity script’s save/load hooks;
do not persist objects or import old/native conversation history. Creatures
retain their names. Core/requiem_ui do not require the patched engine.

Controller renews native suppression only after successful rendering. Menus,
hidden HUD and pause remove the card; unsupported engines keep ordinary UI.
Settings live in balance.uiPresentation.worldCard and the context presentation
lease in balance.contextActions. RU/EN included; no gameplay balance changes.

Scoped models pass. Native RU checks observed an unknown guard as «Имперец»
and Fargoth's name after an actual activateBy conversation. The final iron dagger
card shows Normal damage24, weight1.65 and value40 in separated columns, with
no AP. Explicit spacers/positions are used: this pinned Flex has no gap property.
Native full save/load, other families, context actions, EN and compact visual
fit await checks.
No binary change is required beyond world_tooltips_v1. Update its expanded
companion and use the current core. The old ZIPs remain previous snapshots.

## Native world tooltip suppression — 2026-11-01

DECIDED / IMPLEMENTED; Release ARM64 build, package/CLI/signatures and scoped
C++/Lua contracts TESTED / PASS; native visual acceptance pending. Add fourth
patch `openmw-0.51-world-tooltips.patch` (total13 engine files). Only the non-GUI
world-focus branch of ToolTips::update may be suppressed, after its previous
widgets have been hidden. Keep inventory/barter/console GUI and world-mouseover
branches byte-identical. Do not change focus, activation, ownership/theft checks,
other HUD or object records. Suppression applies to every native object class.

Expose private LOCAL-only, strict read-only `ui._requiemWorldTooltips.version=1`
and numeric marker `ui.REQUIEM_WORLD_TOOLTIPS=1`. Both methods require actual
player SelfObject. `suppress(self,bool)` queues a two-render-frame lease, checked
again against player/world epoch before execution. Renew every PLAYER onFrame;
false releases. Expiry and ToolTips::clear restore native behavior when the owner
stops, on new/load world or without the companion. No persistent engine flag or
saved engine receipt. The old engine remains a no-op for this optional feature.

`getTarget(self)` returns LObject for the current native focus or nil, including
nil in GUI mode. It continues working while the card is suppressed and gives
the future Lua renderer the same object as the native card. No custom card is
implemented in this task. The generated optional overlay invokes the separate
world_tooltips module even after chargen completes; keep one PLAYER registration.
Core Requiem/RequiemUI and third-party mods acquire no engine dependency.

New ready build: `dist/openmw_ui_test/world_tooltips_v1/`, distinct app identity;
previous appearance build and installed OpenMW remain untouched. Companion,
engine and corresponding source offer are separate artifacts.

## Wheel zoom, expanded race list and reverse facing — 2026-11-01

DECIDED / IMPLEMENTED; scoped models TESTED / PASS. This supersedes the two
fixed full/waist plans below. Wheel over the body adjusts clamped continuous
zoom (0–1, step0.08, maximum lower-body crop0.75); retain chest-level framing,
drag orbit, smoothing and current-state zoom/yaw saves. The companion race list
fills available panel height instead of the old240px cap. Adapt row height30→22
to fit the native ten races and omit the scrollbar when all fit. Small windows
or larger foreign race lists retain scrolling when necessary.

The existing GLOBAL race hold temporarily turns the actual player180° without
changing position/cell, using public same-cell teleport with rotation. Capture
original Z/Y/X angles once and restore them on matching release or loss of the
held stage. Save those angles; reissue absolute desired facing after load rather
than adding another turn. Since2026-11-08 only the optional editor requests this
turn; native-only core entry consumes the offer without a preview lease. Guard/native script remain enabled and unmoved. No engine
rebuild or new PLAYER registration.

A disposable native OpenMW run opened the updated editor for30 frames at yaw−π
and unchanged dock position. The castRay error did not recur. Physical wheel/
drag, visual guard overlap, native restoration and save/load remain UNTESTED;
model checks cover state transitions.

## Stable orbit and two preview plans — 2026-11-01

DECIDED / IMPLEMENTED; scoped Lua models TESTED / PASS, native visual/input
acceptance UNTESTED. Since2026-11-08 this concerns only the optional live
appearance/review editor. It uses chest-level, level-horizon framing with standing physics
dimensions, cached by race/sex. Hair, head and animation bounds cannot change
framing. A saved full/waist view and yaw support drag orbit and arrow buttons.
Use real-time exponential interpolation while paused; orbit follows an arc,
not a straight line through the actor. Reapply the cached pose while an engine
appearance request is pending. Restore the original camera/HUD on handoff.

Initial clearance includes Actor collisions and searches both sides and behind
the player for the least obstructed view. Do not disable, move or hide the dock
guard: its native script owns tutorial progression. Manual orbit retains the
chosen angle and collision clearance; limited space and partial off-axis actor
overlap still need native acceptance. No engine/binary change is required.
OpenMW forbids ignore with a nonzero sweep radius: query scenery with a
world-only sphere sweep, then actors with a separate zero-radius ray ignoring
the player. Never combine these options into a single cast.

Both ordinary and enhanced reviews show all eight starting attributes from the
existing leveling preview, without writing stats or including later class
bonuses. Skills retain the boosted-only filter. Attributes and full racial prose
remain reachable in bounded scrollable text, including compact windows. Layout
and camera tuning belong to `balance.uiPresentation.chargen.racePreview`.

## Inline appearance editing — 2026-11-01

DECIDED / IMPLEMENTED. Scoped C++/Lua models and the ARM64 build/package pass.
Native Russian OpenMW checks confirm all four controls immediately update the
same full-body model. Continue, the complete intro, native current-save reload,
English and compact physical layouts remain UNTESTED. The user requests sex,
race, face and hair controls directly in the existing full-body race review.
Extend only the optional engine and its separate companion. Keep
core Requiem/RequiemUI, the existing race-stage owner/lease, class/sign flow and
paper-stage progression contract unchanged.

Add a private versioned `openmw.ui._requiemChargenAppearance` namespace. Enumerate
playable races and head/hair choices using the native record filters. A session
can begin only for the local player at the early native race hold (dock guard
state41, unfinished chargen and creation stage no later than RaceChosen).
Recheck authority when queuing and executing each change. Requests carry a
session and increasing identifier; newer changes supersede queued older ones.
Current save/load starts a new session and reissues only the saved desired
appearance. Do not import an older version's state or persist engine sessions.

Use the native NPC appearance/render path with its mechanical rebuilding
disabled. Ordinary native callers keep their existing rebuilding default.
Changing face/hair must not clear spells/effects, reset attributes/skills/XP,
refill resources, unequip gear or move the player. The UI shows the actual
verified race/sex and recalculates its existing canonical racial description/
boosted-skill presentation; paused gameplay effects resume their normal owner
after leaving review. Reframe the same actual model through the existing camera
owner. Each control works in place without opening the native race/class window.

Continue waits for the latest applied appearance and a final engine receipt.
Only this final receipt synchronizes the native race-choice stage; it opens no
next native menu. Then release the existing dock hold through its usual owner.
Errors retain the editor for retry. Foreign menus keep focus, all configured
gameplay hotkeys stay blocked, and camera/pause/HUD ownership restores normally.

The companion owns the new layout, strings and presentation tuning. Use our
shared style, a playable-race list, sex selector and previous/next face/hair
controls with counts. On wide screens place controls/body/race details side by
side; compact logical views keep controls and full prose reachable by scrolling
or the standard section selector. Preserve current window-placement behavior
where applicable. No new gameplay balance values or extra PLAYER owner.

Without the appearance capability retain the earlier native editing path. The
new API is not a general post-creation appearance changer: it rejects requests
after the early race hold ends, including all paper-stage gameplay.

This section supersedes the earlier prototype's exclusion of live editing below.

The final separate build is in `dist/openmw_ui_test/appearance_v1_release/`;
the earlier cleanup-only build and the installed OpenMW remain untouched.
Its source offer contains all three patches and the exact patched engine tree.
Only the copied resource version stamp is aligned with the archive-built binary
(`0.51.0` without a Git suffix); other original resources and bundled libraries
remain byte-identical. [Checks and remaining acceptance](../KNOWN_ISSUES.md#inline-appearance-editing--2026-11-01).

## Distribution and ownership — 2026-10-31

DECIDED / IMPLEMENTED for the narrow prototype; full ARM64 engine build,
packaged CLI/signature/ZIP roundtrip and scoped models TESTED / PASS;
native GUI acceptance UNTESTED. The user now authorizes a separate test OpenMW
build, superseding the previous refusal for this task only. Do not replace the
installed engine or edit its active configuration automatically. New runtime
scripts/addons/resources belonging to this experiment must be installed apart
from both core Requiem and RequiemUI. Existing startup menus stay in core.

The first target is macOS ARM64, based on the installed OpenMW0.51 commit
f4bec41444 and its matching2026-02-24 dependency set. An executable replacement
requires matching platform/architecture/runtime libraries. For this test deliver
a separate, locally signed application bundle with its libraries and resources,
plus a separately packaged data root. A Windows/Linux/Intel release requires
its own build and verification; no universal replacement binary is promised.

Core Requiem and RequiemUI continue to work without either component. The main
package manifest excludes `extras/`; the companion archive is produced separately.
No mandatory engine dependency, new core registration or active-profile edit.

## Engine scope

Apply the existing three-file `openmw-0.51-chargen-mode-cleanup.patch` to an
isolated source checkout. Removing GM_Race/GM_Class closes the corresponding
RaceDialog/ClassChoiceDialog, including its actual MyGUI modal ownership. Both
top-stack pop and covered-mode removal are handled. Do not accept a choice,
change chargen stages, modify appearance or invent a new creation controller.

Add the separate `openmw-0.51-chargen-cleanup-capability.patch`: the read-only
`openmw.ui.REQUIEM_CHARGEN_MODE_CLEANUP` numeric value1 advertises this exact
cleanup contract to the optional companion. This is a private experimental
extension, not an upstream OpenMW API. Publish the marker only with the cleanup
implementation. No new runtime assets or native addon records are required.

## Separate Requiem companion

`extras/requiem_engine_ui` is a generated VFS overlay of our own existing
`scripts/Requiem/chargen_race_preview.lua`. It reuses that script's single PLAYER
registration and race-stage lease; do not register a second competing owner.
Generate it from the isolated appearance template with
`tools/build_engine_ui_companion.py`; embed the source hash and reject generator
drift. The ordinary core path delegates to native race entry; class/sign flow,
RequiemUI and native records are unchanged.

Only with exact numeric capability1, phase `native` and the acknowledged race
lease may it remove the class hub produced by native appearance confirmation.
Request removal once, return, and wait until a later frame observes dismissal
before showing the existing full-body review. Respect Console/foreign focus,
current-state save/load, pause/camera restoration and all menu-input protection.
Without the capability the overlay uses the same native-only race entry as core. RequiemUI is optional and supplies no required API here.

This fixes the narrow repeated Edit → native OK → review route. It does not
provide auto-OK, live pending appearance, a full replacement race editor or
arbitrary new native menu APIs. Further engine/UI extensions need separate scope.

## State and checks

Keep existing save-specific ownership. Save only the overlay's pending cleanup
receipt in its same owner; never persist an already queued native operation as
executed. Reacquire the lease after load and request dismissal once again if
needed. No old-save migration or repair of previously frozen sessions.

The build helper downloads exact checked sources/dependencies into a work root,
applies both patches there and records the recipe. Packaging copies the original
app, replaces/relocates its engine executable and signs only the test copy.
The former copied launcher must also be re-signed after Info.plist changes:
its old main-executable signature seals that plist. Record both launcher hashes;
all Frameworks and other copied executables remain byte-identical. Raw official
dependency libraries can contain build-machine paths; only the verified relocated
Frameworks from the matching base app enter this test distribution.
Keep patch/source/licence information with the test distribution. Do not place
engine binaries or companion files in the main Requiem archive.

Deliverables are in `dist/openmw_ui_test/`: independent app ZIP, companion ZIP
and exact source/build-recipe ZIP. Extract app and companion beside each other;
the companion's `Launch UI Test.command` appends its data root only for that
process, without changing the normal profile. Direct app launch leaves the
companion inactive. No automatic replacement of `/Applications/OpenMW.app`.

[Build/checks](../DEVELOPMENT.md#optional-openmw-ui-test-build--2026-10-31),
[native acceptance](../KNOWN_ISSUES.md#optional-openmw-ui-test-build--2026-10-31).
