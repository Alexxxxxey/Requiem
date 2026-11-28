## Native formula trace — 2026-11-15

AUDITED the published native detection hook: SE/AE routine IDs25812/26365,
independent stance/Run/Invisibility/noise inputs and sound/visual/skill outputs.
The inspected wrapper still calls Skyrim's machine code. Exact Run versus
Sneak branches remain UNVERIFIED; user explicitly deferred this investigation
until SkyrimSE.exe becomes available. Contact action noise is a distinct
published hook, not proof of a generic proximity sense. No mechanics/design
changes. [Evidence and limits](../audits/STEALTH_COMPARISON.md#трассировка-нативной-функции--2026-11-15).

## All-stance Muffle direction and invisible close presence — 2026-11-15

DECIDED direction: user wants movement Muffle in any stance, with a safeguard
against automatic close-range concealment from combining100% Muffle and
Invisibility. UNIMPLEMENTED: current code still applies Muffle only in Sneak;
the safeguard's exact design is not approved. [Source audit and proposal](../audits/STEALTH_COMPARISON.md#уточнение-полное-приглушение-и-невидимость--2026-11-15).

Original Requiem restricts basic spell running and makes standalone hiding
spells exclusive, but also supplies combined spells and100% equipment Muffle;
those restrictions alone do not settle the equipment+Invisibility case.
Twenty-four actual Lua profile/vision/noise scenarios TESTED show our existing
Sneak100%-Muffle + Invisibility has zero new visual/step evidence even inside160.
Native Skyrim comparison and native OpenMW acceptance UNTESTED.

PROPOSED: exact movement-noise suppression in every stance plus bounded
skill/perception-sensitive close-presence suspicion inside the existing observer.
Preserve absolute visual concealment and separate crime-witness evidence;
no through-wall sensing, civilian auto-Combat, live-coordinate relay or arbitrary
95/99% Muffle cap. No threshold/config/code changes in this task.

## Comparison with Skyrim Requiem — 2026-11-14

AUDITED against official Requiem6.0.3; no mechanics/config/design decisions
changed. [Findings, numerical scenarios and proposals](../audits/STEALTH_COMPARISON.md).
Main differences: positive-light instant recognition inside1600 for exposed/
untrained Sneak; complete source-skill benefit gates; skill-independent step
emission; Sneak-only Muffle; weaker owned sneak-attack multipliers. These include
deliberate prior decisions, not automatically implementation defects. Proposed
changes remain PROPOSED; light calibration/native cross-engine comparison UNTESTED.

Five existing scoped models PASS; three stale fixtures fail as shipped but PASS
with isolated temporary mock corrections. Twenty-four real Lua profile/vision
scenarios executed. [Outstanding fixture/native checks](../KNOWN_ISSUES.md#stealth-comparison-and-stale-test-fixtures--2026-11-14).
Ordinary crime now uses the2026-11-08 owned witness contract below; older
October native-crime descriptions remain historical.

## Movement heard during natural bed sleep — 2026-11-04

DECIDED / IMPLEMENTED. A sleeping NPC can ignore footsteps or wake on a
close audible movement cue. The sleep branch consumes the ordinary movement
noise rate and performs its own wake threshold check. It creates no visual
evidence, greeting, crime or pursuit. Native Hello is suppressed on every
side. Ordinary observer control resumes after the rise. [Furniture and
episodes](NPC_AI.md#shared-bed-movements-and-player-rest).

# Stealth

## Museum exhibit pickup replacements — 2026-11-08

DECIDED / IMPLEMENTED. Extend the same theft_global / theft_chest receipt owner
to33 exact native Tribunal display profiles (31 directly owned placements in
the static audit). museum_pickup_profiles records the existing source kind/ID,
script token fingerprint, ordinary target ID and Torasa's per-artifact local.
Reuse scripted_pickup_rules source identity; changed/missing script source,
different kind/ID, quest-permission metadata or non-singleton stacks keep native
activation. A matched profile whose target/curator/state is unavailable denies
the attempt, without a native detection retry.

Veto default Activation before its MWScript/ActionTake action. Reuse owned
witness preflight and crime authorization. museum_pickup stages one canonical
target item; source display stays in place until confirmed inventory arrival.
A private Requiem-owned Creature record, never spawned, marks only the incoming
artifact's temporary soul field, following the existing normalization marker
pattern. This prevents stacking with preexisting legal copies. Serialize same-
player/target replacement receipts. No input/official item or SCPT is rewritten.

The existing pickup receipt has a mapped destination/provenance ID and a
replacement callback. On arrival recheck source/profile/space/reach/visibility,
the bound Torasa reference (Tribunal0x10f2, MuseumScript) and its frozen local.
Then set that one local to3 and remove the display. Only confirmed source loss
and canonical bag gain publish the canonical stolen claim, one fine/reaction
and pickup sound. Failed arrival/removal or stale source/quest state retains
the exhibit, cleans only the marked unpaid lot and creates no fine. The paid
callback clears the marker and reinserts script-free targets for ordinary native
stacking. Scripted targets retain their one native insertion/OnPCAdd; they cannot
stack and are never reinserted merely to remove the marker.

All pending state stays in existing saved receipt/crime owners; theft_global
also retains the technical marker ID. Native dynamic records are saved by the
engine. An uncommitted perception query cancels on current load; an already
inserted marked arrival resumes its receipt exactly once without reissuing an
artifact. No old-save migration/import, new detector, engine/dependency change,
LOAD rewrite, new script registration or balance value.

The museum local records removal for both seen and unseen theft, as before.
Sale/donation, visibility scripts and Torasa's later fixed dialogue bounty /
PCThief refusal stay native. Their independent punishment is not suppressed.
Ash statues explicitly keep native theft; both Gnisis masks keep their native
non-pickup/shrine interactions.
Jeanne's (Джинн) independent EB_Bone/GetDetected chest quest check also stays
native by explicit user choice. It is not a pending adapter; existing owned
withdrawal detection remains in place.

TESTED / PASS:17 scoped Lua model entry points (museum also executes the owned
theft model),9 changed Lua syntax targets,242 registered package paths and core
module inclusion. All33 source fixtures and bound curator match current native
content; Morrowind.esm and Tribunal.esm retain original audit hashes. The actual
installed stock Lua Activation dispatcher was exercised with native default
activation as a poison pill. Models cover all33 seen/unseen conversions and legal pickup,
ordinary claimed IDs, legal-copy preservation, competing targets, failure /
changed-source/quest/visibility rollback, current-save cancellation/continuation
and existing reader/chest/drop/observer/confiscation consumers. Full engine
gameplay, dialogue/curator reactions, dynamic marker persistence and final native
stacking remain UNTESTED.
[Acceptance](../KNOWN_ISSUES.md#museum-exhibit-pickup-replacements--2026-11-08).

## Six reviewed passive script pickups — 2026-11-08

DECIDED / IMPLEMENTED. Extend the existing owned world-pickup owner to six
exact native record/type/script pairs: `imperial cuirass_armor`,
`imperial_chain_cuirass`, `silver_dukesguard_cuirass` / Armor / `legionuniform`;
`indoril helmet` / Armor / `ordinatoruniform`; `bk_nerevarinenotice` / Book /
`enablenotice`; `common_ring_01_mge` / Clothing / `expelledmg`.

Shared `scripted_pickup_rules` reads `core.mwscripts.records[].text` and checks
reviewed token fingerprints. Comments, whitespace/line endings and identifier
case do not affect identity; strings and token boundaries do. Different/missing
source, another attached script, wrong item kind/ID and a quest-permission
global retain native activation. The source cache compares the actual text on
each query; authorization rechecks the policy before moving, so a later change
cancels the transfer instead of retrying through native theft.

Protected items reuse fresh observer recognition, one crime authorization and
verified `theft_chest` transfer receipts, stolen provenance, value, sounds and
current-save behavior. Unknown perception denies pickup. Legal non-book items
retain standard activation. The passive notice follows the existing ordinary
book E Take/Steal and F Read policy, including the shared optional world card;
native visibility still gates reading/transfer. E creates no reading reward.
Other scripted/quest activations, containers and their separate quest detection
are not broadened.

User follow-up: ash-statue theft explicitly stays native; no ash-statue adapter
is planned. Museum display pickup now uses the reviewed replacement above;
Torasa's independent fixed dialogue fine/PCThief recognition stays unchanged.
[Source review](../audits/SCRIPTED_THEFT.md#museum-script-and-dialogue-source-review--2026-11-08).

No original record, attached script, compiled MWScript or quest local/global is
rewritten. No new native override/LOAD writer, manual OnPCAdd/OnPCEquip write or
OpenMW patch. The existing moveInto insertion uses native ContainerStore::add,
which copies reference data and registers its attached script; native insertion
supplies OnPCAdd where declared. [Object binding](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwlua/objectbindings.cpp#L458-L478),
[native script registration](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwworld/containerstore.cpp#L379-L428).
Source matching reviews available script text; it does not certify every
third-party compiled-code/text mismatch or interpret arbitrary quest code.

TESTED / PASS:15 focused Lua models,8 changed Lua syntax targets,242 registered
package paths and inclusion of the new shared module in the core package.
Read-only current-profile verification matches all six winning record/script
pairs and four source fixtures; Morrowind.esm retains the audit's SHA-256.
Models cover every pair seen/unseen, duplicate clicks, retained script/local
state, failed/stale/visibility/quest gates, current-save cancellation/retry and
confirmed receipts, plus reader/card/inventory/chest/observer/ledger consumers.
Native equip/unequip uniform state, notice journal visibility, Mages Guild timer
and actual save/load/script dispatch remain UNTESTED.
[Acceptance](../KNOWN_ISSUES.md#six-reviewed-passive-script-pickups--2026-11-08).

## Owned crime witness detection — 2026-11-08

DECIDED / IMPLEMENTED: the user selected pure-Lua owned theft consequences,
without an OpenMW patch. This supersedes the earlier requirement to retain
all native reporting internals for this first phase. Scope: ordinary unscripted
loose-item theft, the six reviewed passive-script pairs and museum replacements above, the owned
book/scroll reader's Take action and withdrawals
through the Requiem chest window. Other crimes,
deterministic unnoticed Pickpocket and dedicated Illusion eligibility retain
their owners. No engine/dependency change or engine approval is pending.

Implementation:

- `theft_global` intercepts supported Activation before standard ActionTake.
  Legal ordinary non-book pickups retain standard activation. Unreviewed
  MWScript/quest activations and werewolf activation retain their old route; ordinary native-
  container UI transfers remain native. Book/Scroll Take is now covered through
  the owned reader, including inherited container ownership.
- Before either owned transfer, the PLAYER supplies a fresh existing Sneak
  profile. The frozen same-space actor set replies through `stealth_observer`.
  `crime_visual_evidence` shares geometry/recognition and recursive Follow policy
  with the existing Illusion witness bridge. Theft requires ordinary acquired
  visual recognition or the observer's existing visual auto-confirmation:
  LoS/cone/light, own awareness threshold, concealment and fresh evidence. Neither
  hearing-only suspicion nor a partial eye is identification in either stance.
  Illusion's conspicuous open-action exception does not apply to quiet theft.
  No native Sneak/Luck/RNG awareness check and no second detector are invoked.
- Sleeping/dead/incapacitated/calmed/controlled actors and player followers,
  including recursive Follow chains, cannot testify. The actual owner may
  witness. Unknown observer/profile/ally evidence denies the action; it never
  means unseen and never falls back to Crimes. A two-context-hop drain barrier
  closes missing replies even while menus pause simulation. Space/age and player
  movement are revalidated before the one transfer. Existing pulse TTL0.90s is
  reused; central `stealthPrototype.theftActionDriftDistance=64` bounds movement.
- The existing `theft_chest` receipt owner confirms source loss and matching bag
  gain before provenance or consequences. Take All aggregates confirmed value
  under one authorization; duplicate callbacks/load cannot charge it again.
  Partial Take All failure still reports the successfully moved part. Failed
  transfers do not report. Placed singleton gold piles use their denomination;
  already-counted stacks retain count. Gold has no confiscation claim.
- Once an independent observer saw the action, eligible neighbors with native
  Alarm>=100 can report it. Bounty uses the unchanged native rule
  `max(1, floor(value * fCrimeStealing))`. `crime_consequences` shares supported
  bounty/Pursue writes with the existing ranged-crime supplement. Nearby eligible
  guards pursue; the owner can confront through the native fFightStealing/Alarm
  threshold. Existing confrontations are not replaced. An owned confrontation
  with a positive bounty is saved and removed after payment, preserving other
  targets/packages. Faction-owned property uses the public expulsion API.
- Current-save state retains serial, frozen evidence and pending verified
  transfers; an uncommitted preflight cancels on load without moving/replaying.
  Existing stolen provenance, fencing, replacement and guard confiscation remain
  with their current owners. No old-save migration/import is added. RU/EN denial
  and noticed/reported messages and ordinary pickup sounds are included.

Limits: stock Lua does not expose native crime IDs/alarmed flags/temporary crime
Disposition or an NPC's primary faction. This phase does not emulate all native
law/dialogue/script consequences. NPC-owned property without an explicit faction
cannot infer primary-faction expulsion. Full vanilla UI/quest/all-crime
parity is deferred, not claimed. No technical Invisibility/Chameleon effect is
applied. Ordinary owned pickup still breaks native Invisibility as activation did.

Original Requiem reference audit remains a behavioral guide, not an exact port:
[pickpocket GetDetected rule](https://github.com/ProbablyManuel/requiem/blob/1f775ddec0b7b98ff2d47d91080c6a5fbfb57793/components/plugins/Requiem.esp/Perks/RFTI_Player_Pickpocket%20-%20AD3A31_Requiem.esp.yaml),
[Perfected Art](https://github.com/ProbablyManuel/requiem/blob/1f775ddec0b7b98ff2d47d91080c6a5fbfb57793/components/plugins/Requiem.esp/Perks/REQ_Pickpocket_PerfectedArt%20-%20058205_Skyrim.esm.yaml),
[Skyrim lock alarms](https://github.com/ProbablyManuel/requiem/blob/1f775ddec0b7b98ff2d47d91080c6a5fbfb57793/components/papyrus-scripts/src/gamemechanics/coreScripts/lockpicking/REQ_LockpickControl.psc).
Stock0.51 Crimes cannot accept exact owned witnesses; native ActionTake bypasses
Lua Crimes wrappers. [Supported activation](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/files/data/scripts/omw/activationhandlers.lua),
[native theft reporting/fines](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/mechanicsmanagerimp.cpp#L1049-L1388).
The rejected native-effect workaround and earlier engine-provider proposal are
historical audits in CHANGELOG_DEV; neither is an implementation requirement.

TESTED / PASS: 19 focused Lua models; 20 changed Lua syntax targets and 240
registered paths checked. Models cover owned theft, actual registered observer
visual reply, chest transfer/receipts, ledger/replacements/confiscation/native
container observer, diagnostics and existing Illusion/ranged consumers.
Native gameplay acceptance is UNTESTED. The standalone
legacy `test_visual_confirmation.lua` stops on its empty stealth_noise stub's
missing movementRate in a later noisy sample, outside the changed crime path;
the actual visual theft and Illusion consumers pass.
[Acceptance/limits](../KNOWN_ISSUES.md#owned-crime-witness-detection--2026-11-08).

## Books: native reading, owned Take and familiar pages — 2026-11-08

2026-11-08 scripted-activation audit — static data and tool fixtures TESTED.
Winning content has755 scripted item records /340 scripts, including45 records
with146 protected direct references. Five protected quest books already use
owned reader Take after their native scripted activation. The six passive-script
records now use the reviewed pickup extension above;31 museum replacements,
one ash-statue record and two non-pickup masks need their specific semantics.
The original audit alone grants no arbitrary scripted pickup. Full catalogue,
source hashes, independent Jeanne quest `GetDetected` and proposed adapters:
[scripted theft audit](../audits/SCRIPTED_THEFT.md). Native quest safety UNTESTED.

Magical scrolls are now excluded from Read through shared book policy. They
remain collectible/transferable/castable through the same owners; this does not
broaden scripted activation interception or change owned theft detection.

DECIDED / IMPLEMENTED. The user requests owned theft detection for books too
and explicitly selects the familiar open-book spread with page turning.
The former Book exclusion above is superseded. Register supported UI Book and
Scroll replacements before interaction. The native Take button calls ActionTake
directly, bypassing Activation and Lua Crimes wrappers, so it must not remain
an accessible action in the replaced reader. No engine/third-party edit.
[Native Take bypass](https://gitlab.com/OpenMW/openmw/-/blob/openmw-0.51.0/apps/openmw/mwgui/bookwindow.cpp#L131-L138),
[native skill-book reading](https://gitlab.com/OpenMW/openmw/-/blob/openmw-0.51.0/apps/openmw/mwworld/actionread.cpp#L22-L51).

Later explicit direction: ordinary world Book/Scroll activation now takes the
whole placed stack immediately, without opening a reader or awarding reading
bonuses. Reuse the same pickup/receipt owner; foreign property waits for owned
recognition, legal property moves without crime work. This also works before
reader readiness. Unspecialized pickup never invokes native ActionRead. Reading
from the inventory still uses native ActionRead and once-only skill-book use/XP,
mode events and saved read marks. MWScript/quest-variable activation and werewolf
restrictions retain the existing route rather than bypassing special behavior.
An actual reader admitted through that route still has owned Take.

Subsequent explicit direction adds F/Ready Weapon Read for an aimed ordinary
world Book/Scroll without changing E pickup. Shared `book_read_rules` excludes
scripted/quest activations and invalid/carried references. The context owner
refreshes the exact ray on input; GLOBAL checks alive/non-werewolf player,
installed reader, normal activation reach and same space before the public
UseItem event. Preserve the body-to-reference distance admitted by that fresh
camera/surface ray, just as verified pickups do; reject movement beyond it.
This avoids refusing a reachable book on a table because feet/reference origins
are farther apart. Native ActionRead supplies reading admission/rewards. No theft
query, receipt, ownership claim or move is created by reading alone. The reader's
later Take keeps its actual-reading session and existing owned crime pipeline.
Styled book hints use the existing shared screen strip and quantity/modal
ownership. Scoped models PASS; native F reading and follow-up Take UNTESTED.

The lightweight smithing-book listener no longer learns from onActivated:
PLAYER forwards actual Book/Scroll UI admission to RequiemSmithingBookOpened.
Inventory-use reporting and the idempotent knowledge/save owner are retained.
Picking up a smithing book therefore does not teach recipes. Rendering,
page turns and the new Take button do not activate/read the book again. Reading
alone leaves the reference in place and creates no theft. The reader uses stock
`textures/tx_menubook.dds` with two paper pages and page numbers; scrolls retain
`textures/scroll.dds`. The standard shared placement owner allows move/resize.
Mouse buttons, E/Enter Take, arrows/A/D page turns, background wheel and Escape
close are supported; the opening key and held printable keys are latched.

`book_markup` preserves UTF-8 text/entities, paragraph breaks, inline colors,
alignment, safe VFS book-art references and explicit PAGEBREAK. Conservative
page composition is owned rather than identical to native MyGUI pagination.
Read-only native text widgets retain wrap/overflow access if an installed font
needs more room. Unsupported font faces/sizes use the current game UI font.
Actual typography, overflow, art/replacer behavior and controller operation
still require native acceptance; do not call this a pixel-identical clone.

The GLOBAL theft owner authenticates the actual Book/Scroll target and reading
generation. Closed/reopened/stale requests cannot take anything. Restricted Take
uses the same fresh observer preflight and verified source/bag receipts as other
pickups. Book stacks reuse stack_quantity: Ctrl one, Shift all, otherwise a slider.
Partial world stacks verify both the remaining source and the destination gain;
failed split moves restore outgoing copies without claiming/reporting them. Only after confirmation are claims/bounty/reaction applied. Legal Take
uses the same verified transfer without an observation/crime call. Container
books inherit source ownership; locked/trapped containers and living pockets
cannot be accessed merely by opening a reader. Current pocket-book prohibition
therefore remains. Scripted books may be taken only after their original
activation admitted the actual reader, never through an activation bypass.

The reader advertises readiness only after both native windows are replaced;
the old observational book ledger is retired on that capability announcement to
avoid duplicate claims. Read target/readiness are transient and reset on load;
PLAYER re-registers/announces, serial remains saved. Confirmed pending transfers
keep their existing receipt persistence; uncommitted Take cancels on load.
No old-save migration, balance/config, spell/effect or native record change.
The immediate-pickup revision passes 14 scoped Lua models, 5 changed Lua syntax
targets and 242 registered paths. Native pickup/read acceptance remains UNTESTED.

TESTED / PASS: focused book markup/paging/UI/held input/nonce/modal/current-save
models, actual owned theft preflight/receipts including noticed/unnoticed/legal
books, inherited ownership and rejected living pockets; existing read-mark,
smithing read callbacks, chest, confiscation and typography consumers. Native
book/scroll reading, skill reward once, E after activation, nested modal, long
RU/EN pages and actual seen/unseen theft/fine/jail/confiscation remain UNTESTED.
[UI contract](UI.md#familiar-book-reader-and-owned-take--2026-11-08).

## Optional minimal Sneak Eye — 2026-11-03

IMPLEMENTED. With Requiem HUD enabled, the existing eye renderer uses a simple
outline around the ordinary reticle's fixed-size dot. The closed state is two
horizontal strokes separated by this dot. Partial awareness controls only
eyelid height. Existing hearing/search/vision precedence,
owned-object tint and native crosshair suppression retain their owners.
[Presentation and verification](UI.md#center-hud-presentation--2026-11-03).

## Quest duels own hostility for their exact pair — 2026-11-01

FIX IMPLEMENTED; scoped models TESTED / PASS; native post-fix replay UNTESTED.
After Garding's fistfight, sanctioned punches left ordinary player provocation
latched. The native log shows hundreds of observer Combat restarts at~0.2s while
the duel's saved ceasefire removes them, producing the reported walking twitch.

The existing observer now reads shared quest-duel pair authority before ordinary
Combat entry or hit provocation. Managed polls clear prior provocation/Calm
persistence, hearing authority and pending group clues; only actual native duel
Combat can classify this pair as hostile. Perception/neutral awareness and real
conversation facing continue. No suppression for unrelated references or after
the shared pair is released. Release now includes the GLOBAL owner's two-second
post-session grace expiry; fresh assaults then use ordinary retaliation.
There is no NPC ID special case, native Fight edit, global AI disable or new
combat controller. Existing poison-fixture/Calm
suppression remains separate and unchanged. See
[duel contract](QUEST_DUELS.md#ordinary-retaliation-yields-to-the-duel-pair--2026-11-01).

## Face the player during explicit dialogue — 2026-10-28

DECIDED / IMPLEMENTED; focused models TESTED; native gameplay UNTESTED.
The user reports that speaking to an NPC behind them no longer turns the NPC.
Inspection also confirms the now-disabled optional UiModes supplied its own
dialogue-facing NPC script. Requiem now owns this gameplay behavior in core,
independently from its optional UI companion and the incidental Hello gate.

The existing `dialogue_service_redirect` PLAYER host relays only a real
`UiModeChanged` Dialogue entry and its actor to the existing NPC observer's
`npc_greeting` adapter. Aiming, normal activation without a resulting dialogue,
and the pickpocket Container window cannot start this turn. Keep the interlocutor
while Dialogue remains underneath trade/services/custom Interface windows.
When the conversation ends, changes actor or leaves that stack, release it.

Use public local controls to stand and smoothly face the current player, with
no teleport, package insertion/removal or native-AI enable toggle. Publish this
temporary ownership in the existing observer query so PRIVATE watch yields.
Combat/Pursue, fleeing, paralysis/knockdown, Illusion control and existing
observer search/warning/debug owners take priority. Death, invalid/disabled
objects, different spaces, observer processing-range exit/disable and lifecycle
clear the request; an expired relay cannot leave an NPC held. Main menu/console
pause still stops the simulation and turning. Ordinary rear Hello suppression,
native dialogue activation, perception, crime and pickpocket rules are unchanged.

Central TEST / NOT FINAL values in `stealthPrototype.nativeGreeting.dialogue`:
enabled=true, turnDegreesPerSecond=180, finishAngleDegrees=3,
refreshSeconds=.25, leaseSeconds=.75. Conversation state is transient on current
save/load and is reacquired only by the live UI relay; the existing saved Hello
modifier remains unchanged. No old-save migration or new registration/text.

If either known UiModes content entry is enabled, the relay yields to its
existing NPC controls instead of adding a second writer. External sources are
read-only; no UiModes code was patched or installed inside Requiem. Scope is
NPC conversations; creature dialogue has no new facing owner. The real queued
PLAYER host/NPC observer model covers 30/60/144 FPS, rear turns, native services
and both custom service redirects, cleanup, foreign-control handoff and optional
UiModes. Native acceptance remains pending; only the launcher was available
for inspection, with both UiModes entries disabled.

## Native greetings require a front approach — 2026-10-28

DECIDED / IMPLEMENTED; focused models TESTED; native gameplay UNTESTED.
The user reports ordinary NPCs immediately turning to greet a standing player
approaching from behind, preventing rear-context pickpocket entry. Native Hello
uses awareness/LoS and distance without a forward-body gate. This is separate
from Requiem's scoped PRIVATE resident hearing reaction.

The existing NPC observer now gates **new native greetings** with its small
`npc_greeting` adapter. Inside the actor's own native Hello distance, a player
outside the front hemisphere temporarily reduces modified Hello to zero through
an owned additive modifier. `stealthPrototype.nativeGreeting.enabled=true` and
`frontHalfAngleDegrees=90` are developer tuning, TEST / NOT FINAL. Distance still
uses source Hello and the loaded `iGreetDistanceMultiplier`; it is not enlarged
or tied to pickpocket reach, perks, stance or player detection. Run before the
slower perception poll on each simulation update so an incoming profile is not
required. Restore when in front/out of range, on invalid/dead/disabled/different-
space player/actor, observer disable/range exit or inactivity. Creatures and
debug-hostile/summon ownership do not acquire this adapter.

Base Hello and additive foreign modifiers are preserved. Save only the owned
modifier alongside the observer's existing current-version state; engine AI
stats already carry it on load, so reconcile without applying it twice. No old-
save migration. The incidental gate adds no movement/package/facing lock, new detection system, Fight/
Alarm edit, native dialogue activation replacement or third-party patch.
PRIVATE noise turns/investigations, combat, routine turns and quiet pickpocket
closure on a real turn remain unchanged. No new player-facing text/RU-EN keys.

Public API limitation: Hello=0 also suppresses native random idle voice **only
while this nearby rear gate is active**. It cannot cancel an already in-progress
native greeting; a greeting begun in front can still finish its turn. Explicit
Dialogue UI facing now follows the separate contract above; other scripted
facing is outside the incidental gate. Engine references:
[greeting state and turns](https://github.com/OpenMW/openmw/blob/f4bec41444/apps/openmw/mwmechanics/actors.cpp#L435),
[idle voice](https://github.com/OpenMW/openmw/blob/f4bec41444/apps/openmw/mwmechanics/actors.cpp#L386).
See [native acceptance](../KNOWN_ISSUES.md#npc-greetings-and-rear-approaches--2026-10-28).

## Worn shadow rings — 2026-10-24

DECIDED / IMPLEMENTED; native gameplay UNTESTED. Approved shadow rings add
visualDetectionReduction5/10/15/15/25 through the existing pure effect and actor
visual owner introduced for Shadows amulet. No production stealth changes.
Native active effects sum both ring slots and other equipped sources; the
existing bounded0..100% reader multiplies the usual stance/perk/armor/light
profile by `1-percent/100`. Removal/current-save use ordinary equipped effects,
without a new cache. No native Chameleon/invisibility, hearing/noise change or
clothing Muffle. Shadowweave's independent Impact Resistance10 uses the existing
reaction owner; there is no new dodge roll. [Table](ITEMS.md#second-ten-worn-rings--2026-10-24).
Actual stealth profile model PASS for each authored ring and both slot sums,
standing/crouching, perk/heavy-armor/light inputs, bounded total, removal/load,
and unchanged hearing/noise/hiding/skill behavior. Native gameplay UNTESTED.

## Shadows amulet visual reduction — 2026-10-22

DECIDED / IMPLEMENTED / native gameplay UNTESTED. A new inert pure effect,
`visualDetectionReduction`, enters the existing player stealth profile as an
independent multiplier after stance/skill/perk factors. Approved Shadows25
multiplies visual detection by0.75 in any stance, preserving current heavy-armor
and skill/perk gates and scene-lighting inputs. Hearing/noise, Muffle, native
Chameleon/invisibility, concealment/reveal ownership and eye HUD are unchanged.
Read live active-effect magnitude; removing gear/restoring current save returns
the existing computed result without a second cache or persistent owner.
The percentage is bounded to0–100 before multiplication. No dependency or
source asset edits. [Item contract](ITEMS.md#final-eight-amulets--2026-10-22).

## 2026-10-15 — Hound evasion uses confirmed visual evidence

IMPLEMENTED / focused models TESTED / native cue/appearance UNTESTED. The existing
hound tactic samples a readied melee weapon's windup pose only inside its
confirmed `observe` call, alongside the copied point/facing. Update frames never
read hidden target transforms, inputs or equipment/animation. Same held windup
has one decision; new cycles are recognized from observed group/key/time only.
No separate perception loop or remote player-input event. The0.20s observer
cadence is preserved; the central fresh-sight window is0.30s.

Pending reaction requires continuing fresh sight. A launched side entry may use
the existing FOV-only frozen-leg permission: fixed goal/last-seen facing, no pose
reads, new leg, target prediction or active pack intent. Real LoS/concealment/
range/control loss still releases the tactic; resumed positive sight is required
for a deliberate bite. Current load restores AI and discards pending movement.
[Action and balance](NPC_AI.md#2026-10-15--reactive-side-evasion-from-visible-melee-windup),
[pending game checks](../KNOWN_ISSUES.md#controlled-nix-hound-attacks--2026-10-15).

## 2026-10-11 — Blindness scales shared observer and witness sight

IMPLEMENTED / focused consumer models TESTED with mocked engine APIs /
native gameplay UNTESTED. The observer reads the confirmed custom Blind
aggregate and scales its maximum sight range, close visual floor and
point-blank/exposed auto-confirm distances by `max(0,1-percent/100)`.
Ordinary sight and fresh action-time crime witnesses share this one helper;
100% has zero sight, including open actions. Hearing/noise/Muffle, geometry/FOV,
invisibility, remembered positions and existing Combat are unchanged.
`blindnessPower`/`visualRangeMultiplier` appear in existing awareness/witness
snapshots and state-change diagnostics; no new polling/AI loop.
[Illusion](ILLUSION.md), [decision](../DECISIONS.md), [manual checks](../KNOWN_ISSUES.md).

## 2026-10-11 — Potion Invisibility shares the maintained source

IMPLEMENTED / 7 unique Lua syntax targets and 9 focused models TESTED with mocked engine APIs / native gameplay UNTESTED.
Ordinary PLAYER Invisibility potions now feed the same Requiem concealment profile
through a confirmed inert canonical potion marker. Sight is blocked; movement,
weapon/cast noise, search and hostile hearing-confirmed Combat keep the spell's
existing rules. Attack/hostile release/interaction use the shared immediate reveal
hooks. There is no second perception or AI system.

One additive rendering contribution serves the spell+potion union, capped at74
when foreign bonuses permit. Source loss transfers ownership without double74 or
removing the surviving source; potion-only concealment survives zero Magicka and
never awards Illusion XP. The engine owns each potion's remaining duration; current
load never reinjects or renews it. Failed interrupts/reconcile gate potion concealment
and retain cleanup ownership for retry. Foreign native Invisibility/Chameleon>=75,
including untouched unique sources, retain the native hearing-Combat limitation.
[Alchemy](ALCHEMY.md), [decision](../DECISIONS.md), [native checks](../KNOWN_ISSUES.md).

## Maintained Invisibility source — IMPLEMENTED / native gameplay UNTESTED

`requiem_illusion_invisibility` is the new Adept hands-free maintained marker.
Its confirmed owned state feeds the existing Requiem player invisibility profile;
no second perception/search/AI system. Sight is blocked, hearing and last-known
search stay available. Weapon/unarmed/ranged attack attempts and committed hostile
spell/scroll release reveal; interaction input reveals before activation dispatch.
Early canceled profiled casting, friendly casts, selection changes and own toggle
do not implicitly attack. Nonprofiled native harmful spells reveal at their
existing input attempt, including a later failed cast. Paused/UI input does not break the effect.

The provider owns only its actual additive Chameleon rendering delta, including
zero. It reconciles against aggregate minus its tracked delta so its own share
and aggregate remain at most74 when foreign effects allow it. Existing test
Invisibility74 can coexist without double74; after it expires the maintained share
fills the gap. Foreign bonuses/curses are never erased. Foreign native Invisibility
or Chameleon>=75 retain their existing engine-hidden/hearing-combat limitation.
Current saves do not inject a second delta or replay payment/XP. +50,000 carry
and existing legacy utility remain. 15 changed Lua syntax targets and 12 unique focused models passed with mocked
engine APIs; native gameplay remains UNTESTED.
[Illusion](ILLUSION.md), [decision](../DECISIONS.md), [native checks](../KNOWN_ISSUES.md).

Stealth перерабатывается в сторону более осмысленной awareness/search system,
частично вдохновлённой Skyrim Requiem.

Не использовать глобальный "вся локация знает о игроке" подход.

## Awareness model — CURRENT DIRECTION

Основные состояния прототипа включали:

UNAWARE
→ SUSPICIOUS
→ SEARCHING
→ DETECTED
→ COMBAT

Не считать конкретные старые numeric thresholds окончательными,
если они не закреплены актуальным balance config.

## Suspicion inputs

Базовая модель detection должна учитывать такие вещи, как:

- line of sight;
- view angle;
- distance;
- movement;
- noise;
- armor / Effective Armor Weight;
- Sneak-related modifiers;
- last known / heard position.

Более сложные lighting/surface systems могут внедряться отдельными проходами.

## Heard reaction — CURRENT DECISION

Когда NPC слышит подозрительный звук:

- он должен повернуться в сторону источника звука;
- если после этого видит игрока → WARNING / дальнейшая visual reaction;
- если игрок не обнаружен визуально → SEARCHING.

Это направление было принято для тестирования.

Attacking members of the13 reviewed Rat/Forager sources now implement the
initial heard turn through their existing small-animal helper's stationary
`aware` lease; healthy rats retain their flee response. Shared hearing
was already live; screenshot071 exposed an immediate no-op return in that
response. The turn uses only copied qualified cues and the existing memory;
native Combat still requires fresh nearby visual confirmation. This pass adds
no hearing-only approach/search route or hearing balance change. Scoped models
TESTED; native turn UNTESTED. [Details](NPC_AI.md#small-animal-audible-attention--2026-10-27).

## Search behavior

SEARCHING должен использовать информацию о последнем известном
или услышанном положении игрока.

NPC не должен просто "магически знать" текущее положение скрытого игрока.

## Group search — CURRENT DESIGN DIRECTION

Если один NPC обнаруживает подозрительную активность,
ближайшие союзники могут подключаться к поиску.

Но:

- им не копируется полноценное индивидуальное detection state;
- не должно быть бесконечной chain relay;
- распространение ограничивается радиусом / локальным контекстом;
- передаётся приблизительная last known position / awareness information;
- SEARCH alert не должен автоматически превращать всю группу в COMBAT.

Цель — локальный групповой поиск,
а не dungeon-wide aggro.

## Invisibility / Muffle

Invisibility должен блокировать обычное visual detection,
пока соответствующая механика не нарушена другим правилом.

Muffle / `requiem_muffle` снижает movement noise в режиме скрытности;
суммарная сила ограничена 100%. Шум оружия и каста остаётся отдельным.
Curated `requiem_illusion_muffle` теперь поддерживается после release:
Normal50% / Acoustic Empowered100%, повторный каст снимает эффект, расход
и опыт за время действия идут через общий Illusion provider. Прежняя timed
версия60с удалена. Вне Sneak effect остаётся активным/платным, но hearing
снижение не применяется. Общая Character Sheet строка активного noise
modifier сохраняет существующее отображение независимо от стойки.
[Иллюзия: реализация и тестовый баланс](ILLUSION.md).

Khajiit racial noise bonus использует эту же общую систему,
а не отдельный параллельный effect.

## Current balance status

Некоторые hearing-memory и slow-creep параметры старых v0.96x prototypes
оставались UNTESTED.

Не считать их финальным balance point только потому,
что соответствующий код существует.

## 2026-10-06 — Immediate visual recognition — DECIDED / IMPLEMENTED / OpenMW UNTESTED

The user rejects slow failure to notice a player standing openly in front of an NPC and chooses immediate recognition. The existing shared observer, for both civilian NPC awareness and hostile detection, confirms ordinary non-sneaking visualContact inside1600 units at warningThreshold+1. The existing160-unit point-blank confirmation also applies to civilians, including ordinary Sneak. VisualContact still requires the existing forward cone, unobstructed world rays and non-invisibility; illumination and movement formulas are unchanged. Sneaking beyond160 retains existing accumulation and modifiers. Confirmation waits for a received current player stance/invisibility snapshot, including after load/inactive, rather than interpreting an initial/default profile as exposed. Normal pulse cadence/polling remains, so immediate means the next perception/relay cycle.

This raises civilian awareness without changing their Fight or hostile state. Hostile response profiles still decide attack versus warning, and the obeyed-warning retreat gate is preserved. No hearing/search/group propagation, eye rendering or sneak attack formula is changed. Neutral awareness clears on load/inactive, requiring fresh evidence. Exposed distance is TEST / NOT FINAL in balance_config.stealthPrototype.exposedAutoConfirmDistance; all other thresholds retain their values. Actual observer-model tests cover both channels, boundary/Sneak/FOV/LoS/light/invisibility gates, territorial response, lifecycle and the existing PLAYER relay. Live verification remains UNTESTED; see [property watch](PROPERTY_WATCH.md) for the motivating screenshot/log and door interaction.

## 2026-10-06 — Audible cues for PRIVATE watch — DECIDED / IMPLEMENTED / OpenMW UNTESTED

The existing hearing formula now also produces perception-only noiseRate and sampled heardX/Y/Z for civilian NPCs once the current player profile is received. Existing distance attenuation, movement/armor/Sneak/Muffle, world occlusion and independent spell/weapon noise remain the authority. No sound means no source coordinates. This does not add civilian detectionScore, visual contact, hostility, group alerts or a hostile search state. The scoped property-watch relay alone allows reviewed PRIVATE household residents to turn toward audible cues before vision, or update their last-known point during an existing watch. Public/MIXED/FACTION/unknown cells and visitors receive no new AI reaction. Existing hostile hearing/combat/search policy, Sneak Eye visual-awareness semantics and all hearing balance stay unchanged. Actual observer-model coverage checks sound behind/outside LoS, sampled coordinates, quiet/Muffle/range, current-profile/lifecycle and shared relay; [watch design](PROPERTY_WATCH.md) describes safe controls and bounded search.

## 2026-10-06 — Sneak Eye audible attention / resident search — DECIDED / IMPLEMENTED / OpenMW UNTESTED

User authorizes a partially open eye for audible attention and an actual resident search, including under invisibility. This supersedes visual-only civilian eye presentation above. Existing shared noiseRate at noiseMinimumEffectiveRate (strictly positive) now retains an UNAWARE pulse for display only. An active PRIVATE resident exposes a read-only RequiemPropertyWatch.getAttentionSnapshot(): version1, heard/searching and the exact player object. The observer copies this metadata into its existing Requiem_ThreatPulse cadence/TTL; no new detection, events, location samples, AI controls or search timers. Quiet resident memory approach/inspection retains the partial cue while its actual search is active; a short heard turn retains it until that reaction ends. Scope/lease/lifecycle invalidation clears the source. Zero-TTL clears, quiet updates without active attention, normal expiry and current load prevent stale eye cues.

stealthPrototype.sneakEyeAttentionOpenness=.50 is developer-facing UI tuning, TEST / NOT FINAL. Invalid values outside the existing partial band clamp to its midpoint. Confirmed current vision retains full opening; existing gradual confidence and hostile SEARCHING/COMBAT presentation retain priority within each observer. Aggregate still chooses the strongest eye cue across observers. Sound may show partial attention in public cells without adding public AI reactions. No awareness/detection scores, hostility, combat, pickpocket detection or elemental target eligibility are promoted. Existing renderer, textures, owned-object tint and Sneak-only visibility remain unchanged; no new localized text. Transition-only [Requiem:SneakEye] AWARENESS diagnostics follow existing debug switches.

Three focused models cover the actual aggregate/renderer and elemental consumer, observer metadata identity/failure handling, and resident attention lifecycle with previous movement/door invariants. Staged and actual installed syntax/model checks PASS:7 changed Lua sources and3 focused models;14 protected files, including renderer/starter/omwscripts, unchanged. Actual in-game rendering remains UNTESTED. See [eye handoff](../CHAT_HANDOFF_SNEAK_EYE.md).

## 2026-10-06 — Auditory evidence may start a PRIVATE guard investigation — DECIDED / IMPLEMENTED / OpenMW UNTESTED

User authorizes checking the source of sound before visual detection. This supersedes the earlier no-lease-from-civilian-sound restriction only for configured resident guards in reviewed PRIVATE cells. The existing observer/hearing/Muffle/noise minimum, pulse TTL and relay are unchanged. Watch policy consumes the sampled heard point and uses the existing single lease + bounded memory approach/inspection; it never grants visual confidence or follows hidden live coordinates. Ordinary civilians/public cells retain their policy. Current confirmed vision transfers the investigation to ordinary watch. Existing Sneak Eye metadata already shows partial active searching, so no eye code/config/text changes are needed. Observer and real eye/elemental consumer models PASS; game UNTESTED. Details in [property watch](PROPERTY_WATCH.md).

## 2026-10-06 — Native Sneak mastery gate and untrained visible recognition — DECIDED / IMPLEMENTED / OpenMW UNTESTED

The user reports taking table items in Arobar Manor Entrance with four guards and Sneak100 but no Sneak perks. Live02:33:13–20 has owned-object focus (not per-item pickup proof), low confirmed awareness despite occasional forward clear LoS, and completed searches. The logged bottles/bowls/candles are authored to Ethes Evos. Requiem already sets skillReductionPerPoint=0 without Stealth I/II; normal world theft still uses native OpenMW awareness, which reads actual modified Sneak without the Requiem perk gate. This is an integration defect, not an intended benefit of unperked100.

The existing PLAYER resolver now publishes explicit sneakMastery and owns a native_sneak_gate adapter. It cancels native modified Sneak with additive non-negative SkillStat.damage when Stealth I/II is absent or the existing Heavy Armor skill-benefit gate is active. Base, progress, training/requirements/XP and original modifier are untouched. Owned damage is recalculated from source components rather than compounded; save records only its owned portion and current load subtracts that portion before resolving present perks/equipment. Disabling the developer switch or unblocking mastery restores only the owned portion. External Fortify/Damage Skill remains in the recovered source value; native Fortify Sneak cannot bypass a closed mastery gate. Supported Requiem-side Stats Window row replacement shows that source value, retains its external positive/damaged colors and native base/progression tooltip. No external scripts/plugins/settings are changed.

Shared visualAutoConfirmReason uses the existing exposedAutoConfirmDistance1600 also for an explicitly untrained Sneak profile. Both neutral awareness and hostile detection share the rule. Existing current-profile readiness, front cone, world LoS, positive visualRate and non-invisibility remain mandatory; distant targets, trained Sneak and incomplete profiles retain accumulation. This deliberately overrides the former untrained acquisition wait inside exposed range; ordinary stance/hearing/noise formulas and trained perk coefficients are unchanged. Missing mastery metadata cannot be treated as untrained. PRIVATE watch acquisition/release and one-lease behavior are unchanged.

Normal activation/theft remains one engine action, including stolen provenance, gold/script handling, legality, witness eligibility and crime consequences. No manual bounty write, second commitCrime, item transfer or crime interception is added. The adapter closes the raw-skill/no-perk bypass; it does **not** replace OpenMW's entire probabilistic crime formula with Requiem awareness. Trained native detection, fatigue/attributes, native versus Requiem LoS and special scripted/inventory actions can still differ; full crime unification is a separate unresolved integration topic.

Read-only property_theft_debug lives in the existing GLOBAL profile bridge and registers supported I.Activation callbacks for loose item types. Nil callbacks leave all subsequent handling intact. A registered item-local onActivated reports the standard original-count-zero pickup signal. ACTIVATE records pre-action ownership, count, base/native Sneak and bounty; PICKUP correlates that signal and reports bountyAfter. No per-NPC native roll result is exposed. BountyBefore/After is a sampled aggregate and may span rapid actions; it must not be interpreted as an exact per-item crimeSeen flag. Pending correlation is transient, expires after2s and resets on current load. Long book-reading sessions/custom handlers may produce paired=false/unavailable provenance; container transfers are outside this diagnostic. Both records use [Requiem:PropertyTheft], adapter transitions use [Requiem:StealthProfile] NATIVE_SNEAK_GATE.

2026-10-16: item-local diagnostics no longer import the full balance config,
including on pickup. They send the existing private event only for Player and
original count zero. The existing GLOBAL receiver owns both diagnostic flags
and returns before reading payload when disabled. This queues one ignored event
per genuine pickup when theftDebugLogging=false; policy is evaluated at delivery,
so enabling between send/delivery can produce an unpaired report. No idle,
book-reading or nonplayer event is added. IMPLEMENTED / actual item→bridge→global
and storage-backed master-log model TESTED (all flag pairs, exact references,
guard ordering and repeated initialization without replay). Native pickup and
current-save gameplay remain UNTESTED. Isolated LuaJIT retained item-module
memory after pickup is about842→1.1KiB; this is not a native heap measurement.

Developer stealthPrototype fields: nativeSneakPerkGateEnabled=true, untrainedVisualAutoConfirmEnabled=true, theftDebugLogging=true, theftDebugPendingSeconds=2.0. Exposed range1600 and all prior numeric gameplay settings retain their values; tuning remains TEST / NOT FINAL. RequiemStealth interface v3 adds getSourceSneak; existing profile v1 gains explicit mastery. Current save/load support implemented, no old-save migration.

TESTED (automated):12 changed Lua syntax checks and6 scoped models, including actual PLAYER profile/update/init/load, source skill UI builder, repeated gate updates/raw5 versus100, external skill effects, perk/armor/config switches, actual observer neutral/hostile gates/distance/lifecycle, activation-versus-pickup diagnostics and unchanged watch/eye consumer suites. Registration/package inclusion checked on installation. Actual OpenMW theft, skill UI colors, training/progression, magic restoration, book/custom activation and current save/load remain UNTESTED. Restart and repeat Arobar table theft both in view and behind geometry, compare Stealth I, Heavy Armor and invisibility, save/load during a closed gate and inspect the new logs.

## 2026-10-08 — Scoped poison-test combat authority

IMPLEMENTED / focused models TESTED / corrected gameplay UNTESTED. Only actors
with the enabled/configured `RequiemWeaponPoisonTestActor` interface can veto an
automatic Combat start while their explicit test controller is passive. The gate
runs before the shared observer reuses its prior combat flag or starts an AI
package. Active sword/crossbow trials release the gate; disabled/unconfigured
fixtures and every ordinary actor preserve existing hostile response policies.
Perception, provocation awareness, alerts, native crime and balance are unchanged.
This closes the live fixture-remove/observer-restart loop and its repeated OSSC
attachment churn. Native testing after restart remains pending; external timer
implementation remains read-only. [Known Issues](../KNOWN_ISSUES.md).

## 2026-10-10 — Read-only action-time witness vision

IMPLEMENTED / 7 focused models TESTED / native witness retest UNTESTED. New
`RequiemStealthObserver.getWitnessVisualEvidence(player)` recomputes current
visual geometry using the same extracted `visualPerception` as normal polling.
No full update, confidence/timer/pulse/control/AI mutation. Requires enabled
observer, received player profile, exact known nearby player, same space, alive
processing actor and no Requiem summon binding. Returns current distance/FOV/LoS/
rate/contact/stance/invisibility/auto-confirm reason, fresh age0, plus unchanged
cached awareness/contact and its original age. Ordinary1600 exposed confirmation,
Sneak and combat snapshot contracts are preserved. Fear's open-cast witness rule
uses this evidence inside native alarm range; it does not retune ordinary
perception. [Illusion rule](ILLUSION.md), [decision](../DECISIONS.md).

## 2026-10-10 — Open-action evidence for bounded Fear observations

DECIDED / IMPLEMENTED / correction-scoped 9 Lua syntax targets and 8 unique
focused models TESTED with mocked engine APIs / native city Assault TESTED in
the user's reported scenario; concealed casts and other native edges UNTESTED.
The same read-only witness API adds `openActionVisualRate`, calculated with shared
visibility/lighting, world LoS, profile and Invisibility gates, independently of
the regular forward cone. Only exposed non-Sneak Fear crime evidence consumes
it. Ordinary `visualRate`/contact/FOV, awareness, combat/sneak-attack eligibility,
hearing, controls and AI retain their existing behavior; Sneak witness evidence
retains current FOV and recognition.

The local crime bridge takes initial visual and Follow snapshots, then uses the
existing shared 0.20-second poll to recheck the same captured actor for at most
active1.0s. Pause freezes this window; positive observation is retained, negative
answers stay open until the deadline. Query state clears on load/inactive without
changing already gathered saved evidence. No full observer update or new
awareness/AI progression is caused by a query. Later/newly in-range actors are not
admitted. Native city reporting is still owned by Crimes; Fear's mandatory
unobstructed visibility does not promise the weapon-reporting-through-walls
behavior. [Illusion rule](ILLUSION.md), [decision](../DECISIONS.md),
[pending native checks](../KNOWN_ISSUES.md).
