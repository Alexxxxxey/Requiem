# Pickaxe mining

## Automatic ebony fixture disabled — 2026-10-27

IMPLEMENTED; focused starter/player/global models TESTED; native startup
UNTESTED. At the user's request, `mining.testVein.enabled=false` stops the
automatic nearby ebony vein and its associated automatic pickaxe grant. Manual
`lua rqmining` remains available. No scan/deletion of world ore or already saved
veins, migration, mining balance or fixed-world placement change. This supersedes
the automatic-enable setting in the dated fixture entry below.

2026-10-12 — IMPLEMENTED / ACCEPTED by the user for the current development
stage. Mining mechanics, fixed ore placement, gemstone bonuses, received-item
messages and the three gold caves are complete. No further mining feature work
is scheduled. Existing focused/native checks remain TESTED within their recorded
coverage; unexercised physical swings, visuals, native crime and economic tuning
remain optional release/balance checks rather than blockers for this stage.
Ore/ingot price comparison is separate resource economy work.
The approved resource prices are now implemented separately in
[Crafting](CRAFTING.md#resource-prices--2026-10-12); mining rates and stock stay.

Requiem replaces SimplyMining. The user explicitly excludes concurrent use.
Disable both `SimplyMining.omwscripts` and `SimplyMining.omwaddon`; the runtime
refuses to claim containers, block activation, grant ore or spawn its fixture
while either is loaded. It warns once per load. External files, settings,
generation and existing SimplyMining references are never changed or removed.
No SimplyMining Uninstall or saved-state import is invoked.

## Contact and rewards

2026-10-12 — IMPLEMENTED optional Impact Effects 1.8b contact adapter. The
user reports mineable contacts with no corresponding Impact sound. Read-only
inspection found that Impact Effects traces at `min hit` from its own camera/
weapon-reach origin; the original Requiem trace ran at later `hit` from the
player centre. With the public `I.impactEffects.addHitObjectHandler` interface
present and `Settings_impacteffects.enable=true`, use its confirmed object and
contact point as the sole local contact authority. Capture the actual approved
pick at the min-hit key, then consume that eligible swing only on the callback.
No callback means no progress; later `hit` cannot run the standalone trace.
No extra ray or forced sound/VFX is added. The observer does not mutate callback
fields or return false. Impact Effects retains material/audio/VFX and user
volume/noSound settings. Registration is delayed-safe for its later content
order and is not repeated on each frame/load. Disabled/absent Impact Effects
uses the standalone path below. No new mandatory dependency or external edit.

Existing Requiem eligibility/reach/duplicate gates still apply; public contacts
outside mining reach are not awarded. Stale callbacks expire via central
`impactContactWindowSeconds=0.5`; weapon changes, load, pause, death, wrong
objects and duplicate callbacks are rejected. The public callback supplies no
weapon/swing ID, so the adapter binds it to the pending min-key pick snapshot.
Four focused mock-model consumers (bridge, standalone, global and Detection)
TESTED; native sound/contact consistency remains UNTESTED.

In standalone mode, a real melee animation `chop hit`, `slash hit` or `thrust hit` key in a weapon
group triggers a Requiem-owned contact check. Native Combat.onHit is actor-only
and does not report container hits. The actually equipped right-hand object must
be a Weapon with an explicit approved ID. Aimed physical contact must match a
second player-centred physical ray within melee reach; an asynchronous rendering
ray must also hit the same container. Occlusion, a different target, spells,
shooting, min/max-hit keys, a sheathed or changed weapon, death, pause and stale
callbacks after load are rejected. This is contact tracing at the native hit
key, not a native weapon-mesh collision event or an assisted nearby-node search.
First/third-person aim and the installed animations need native verification.

`balance_config.mining` holds all tuning: hitsPerYield=2, orePerYield=1,
hitsToExhaust=12, hitReach=150 world units, duplicateHitSeconds=0.10.
Every second accepted hit produces one corresponding raw material; twelve hits
produce six units. No mining skill, XP, new perk, extra durability/fatigue tax,
ore prices or recipe changes are introduced. Bonus gemstones are now enabled
with the explicit per-material tables below. Roll only on an ore payout;
ordinary swings and odd accepted hits never roll.

Rewards are created once with the vein's ownership metadata and passed through
public `activateBy` native item pickup, preserving native theft/permission
handling. They are not replayed after load. If another pickup handler rejects
the action, the owned item remains at the player's feet for normal pickup.
Native delivery, merged stacks and rejected-pickup observation are TESTED in
isolated engine probes; native crime in an owned mine remains UNTESTED.

## Received-item messages — 2026-10-12

DECIDED / IMPLEMENTED / focused models and native integration TESTED. Remove
the per-hit `MiningProgress` counter. Each actual mining pickup shows
`MiningReceived`: RU «Добыто: {name} ×{count}.», EN «Mined: {name} ×{count}.».
Ore and bonus gems have separate messages, using the winning native ingredient
name and this transaction's issued quantity, never the size of a merged stack.
Odd hits are silent. The permanent-exhaustion and other interaction notices stay.

GLOBAL stores each issued source reference, actor, record ID, name and intended
count in `rewardNotices`. A stateless Requiem `INGREDIENT` observer announces
readiness from `onInit` / `onLoad`; only a registered pending reward can trigger
the native pickup. Persist `awaitingPickup=false` before `activateBy`, so a
rejected pickup is not automatically retried on load. A newly created object
can report count0 before queued teleport finishes; cache the rules-supplied
quantity when preparing the reward. No custom script attachment or unique
ingredient record is needed; ordinary inventory stacking is retained.
If a menu pauses the world before readiness, defer the unrequested pickup until
the first resumed update. Local onLoad readiness reconstructs this transient
queue from saved pending receipts; no paused activation or duplicate request.

The local `onActivated` snapshot captures inventory count before native pickup.
Its GLOBAL confirmation runs after that action: require the same player,
source consumption or player parent-container, and an inventory increase of at
least the issued quantity. Remove the receipt before queuing its message.
Rejected pickup gives no success message; a later ordinary pickup can confirm
once. Drop/re-pick, duplicate events and load cannot repeat a completed receipt.
Unrelated ingredients and the inaccessible vein marker have no receipt.

Current saves include pending receipts and readiness status; no old-save
migration or retroactive messages. Ore yields, hit quota, ownership, gemstone
chances and permanent exhaustion are unchanged. Six focused actual-module
models cover these paths, rollback and existing player/Impact/Detection consumers.
The menu-pause race and save/load during paused readiness are also model-tested.
OpenMW 0.51 final-module integration confirms odd-hit silence, exact raw+gem
receipts after inventory gain, ordinary stacking, current save/load without
replay and progress continuation2→4. Native rejected pickup/drop-re-pick were
also checked in an isolated observer probe. Synthetic hit events used real
equipped pick/stance and physics contact; physical swings and GUI readability
still require user gameplay confirmation. The forced gem chance was private
test configuration only. See [pending checks](../KNOWN_ISSUES.md) and
[handoff](../CHAT_HANDOFF_MINING_MESSAGES.md).

## Catalog and dependencies

`mining_catalog.lua` has 110 explicit supported container IDs: 109 independently
verified Morrowind/Tribunal/Bloodmoon/Tamriel_Data sources and one own coal vein.
Outputs use ten raw IDs in `crafting_records.materials`: iron, copper,
coal, silver, gold, orichalcum, adamantium, ebony, glass and diamond.
Seven Tamriel Data copper containers pay out `t_ingmine_orecopper_01`. The placement map includes 25 copper veins in 12 dungeons across eight regions. Matching uses explicit record IDs.
The source audit files supplied by the user were checked against the current
independent records and canonical raw-material registry; the local facts are
preserved in `tools/mining_sources.json`. The separate fixed placement pass is implemented in main; see [Crafting](CRAFTING.md#fixed-ore-placement--2026-10-12).

Approved picks: `miner's pick`, `bm nordic pick`, `t_de_ebony_pickaxe_01`,
`ab_w_flintpickaxe`, `ab_w_toolebonypick`. OAAB is required. Defensive missing-record
handling does not create absent pick IDs or define an OAAB-free installation. War picks, climbing
picks and invented IDs containing "pick" do not qualify.

`requiem_coal_vein` is an organic, scriptless CONT in the three existing Requiem
addons, with no native respawn and no inventory before runtime initialization.
Native FLAG=9 combines mandatory bit8 and Organic bit1; Respawn bit2 is absent.
The initial FLAG=1 caused a user-confirmed fatal loader error; corrected on
2026-10-12. All container flags in the three addons now pass the loader-rule
audit; native record loading and a private complete configured startup are now TESTED
by the placement pass; actual pickaxe gameplay remains UNTESTED.
It references Tribunal's existing `i\Contain_rock_Apy_09.NIF`, the same available
model used by SimplyMining's coal record, without copying an asset or requiring
that addon. Existing TD `t_glb_mine_orecoal_01` is also supported.
`tools/build_mining_record.py` regenerates only this own record and preserves
all unrelated records. Base/RU use «Угольная жила», EN uses Coal Vein.

## Persistent ownership of veins and permanent exhaustion

Global state is keyed by object.id, with the exact object reference, hit count
and explicit exhausted flag. Different instances of one record never share
progress. Current saves restore that state; no old-save migration/import.

**Exhaustion is permanent by explicit user instruction.** There is no game-time
reset, recovery setting, reroll or reset command. Native source-container respawn
cannot restore Requiem progress: active/load reconciliation resolves and
normalizes the source inventory from saved exhaustion. An inaccessible one-unit
ore marker remains while a vein is mineable; exhausted inventory is empty.
The marker is never a reward. Public per-object activation handlers plus a
container-type guard return false, preventing ordinary menus and native harvest.
Detection remains read-only and can see the marker while mineable; after
exhaustion it sees no ore. Mining, not Detection, owns this deliberate resolution.

## Graphical Herbalism

Installed Graphic Herbalism 1.04 supplies MWSE scripts and mesh overrides, not
an OpenMW Lua mining API. Its MWSE `interop.lua` exposes only message-format
helpers. No external script, mesh, record or setting is modified.
The installed supported rock meshes include `HerbalismSwitch` and
`RootCollisionNode`; this was checked read-only, including the coal model's
Apy_09 override. OpenMW implements their native harvest/switch behavior;
its activation interface can stop default collection before ActionHarvest.
See [OpenMW native herbalism documentation](https://github.com/OpenMW/openmw/blob/master/docs/source/reference/modding/extended.rst)
and [0.51 container implementation](https://raw.githubusercontent.com/OpenMW/openmw/openmw-0.51.0/apps/openmw/mwclass/container.cpp).

The one-unit marker is intended to retain the unharvested appearance until the
last hit; empty inventory represents exhaustion. With ordinary meshes, the rock
may retain its appearance, but the same exhaustion/activation rule applies.
The native appearance refresh and physical/render tracing with and without
these overrides remain UNTESTED; do not claim validated compatibility yet.

## Requested ebony test fixture and pickaxe — 2026-10-12

IMPLEMENTED / focused global fixture model TESTED; native placement/inventory
UNTESTED. The user requests an ebony vein and a mining pick in inventory.
`mining.testVein.enabled=true` now creates one `rock_ebony_03` near the player
and grants one `miner's pick`, without auto-equipping it. Numeric defaults remain
forwardDistance=110, scale=0.5, groundProbeHeight=256, groundProbeDepth=512,
groundOffset=1; pickaxeCount=1 is centralized in the same fixture config.

The existing coal test, if already created, remains untouched along with its
saved progress/exhaustion. The same placement routine now stores the additional
ebony reference in `testEbonyVein` and the one-time inventory grant in
`pickaxeGranted`. No migration/import, deletion, respawn or progress reset.
Repeated startup, `lua rqmining` and current save/load do not create another
ebony vein or grant another pick. An exhausted ebony fixture is not replaced.
If startup finds no ground, move to clear ground and request `lua rqmining`.
Disable this developer fixture setting before production deployment; it does
not delete already created fixtures. Fixed world placement is implemented separately in main; see [Crafting](CRAFTING.md#fixed-ore-placement--2026-10-12).

## Bonus gemstone finds — updated 2026-12-06

DECIDED / IMPLEMENTED; four changed Lua syntax targets and seven focused mocked
models TESTED. This is the initial balance profile, not final economy tuning.
User authorizes occasional stones from ore. Use the existing payout transaction
and weighted selector; one successful find creates one ordinary stone, usable
by the existing forge grinding recipes. No new records, perk, mining skill,
placement network, resource price, powder potency or regeneration.

| Vein material | Chance per ore payout | At least one find in six payouts | Stone pool and relative weights |
|---|---:|---:|---|
| Iron, copper | 1% | 5.9% | garnet50, onyx30, jade20 |
| Coal | 1% | 5.9% | onyx100 |
| Silver | 2% | 11.4% | amethyst30, sapphire30, topaz25, emerald15 |
| Gold | 3% | 16.7% | emerald20, sapphire25, topaz25, ruby20, diamond10 |
| Orichalcum | 3% | 16.7% | jade40, topaz25, onyx25, ruby10 |
| Glass | 4% | 21.7% | emerald25, sapphire25, jade25, ruby20, moonstone5 |
| Ebony | 5% | 26.5% | amethyst30, diamond25, ruby25, onyx10, moonstone10 |
| Adamantium | 5% | 26.5% | diamond35, ruby25, moonstone25, jade15 |

All weights sum to100. Chance applies once per successful raw payout, currently
every two accepted hits. Six independent opportunities before permanent
exhaustion; multiple finds on one vein are possible, each for one stone. No
extra per-instance bonus cap or new saved field. Reconciliation/activation/load
never roll; previous exhausted veins remain exhausted and do not grant stones
retroactively. Original source containers and the 197 authored refs use the
same material-key table.

Ten grindable gemstones are available in ore pools: three from Morrowind,
four from OAAB and three from Tamriel Data. Ordinary and black pearls come
from shells. Jade, onyx and moonstone use their ordinary TD ingredient IDs.
Diamond deposits pay one diamond on each payout. Its quality uses the same roll as a bonus gem. The provisional flawless share is 10% within each species, preserving both ore yields and species weights. Stalhrim uses its separate mining route. Gold is now authored in Mannammu
(3 veins), Nallit (2) and Mallapi (2), replacing seven silver veins. It uses the
existing gold raw payout and3% gemstone table; no mining tuning was changed.

The selected bonus is checked against public Ingredient.records before creation.
A missing OAAB input (unsupported installation) means no bonus for that roll; retain the primary raw
payout and do not choose again or redistribute its probability to another stone.
Rewards use the same native ownership/pickup path and complete before progress
commits. Gem creation/placement failure removes this transaction's staged
raw/gem objects and leaves vein progress unchanged. Native pickup rejection
retains the owned item at the player; load never replays that already-issued
payout. No automatic refill or test chance override is installed.

Statistical expectation for the new197 placement set at six payouts each is
21.84 bonus stones across all types; this is an
expectation, not a guaranteed allotment. A fully mined ebony vein still has a
73.5% chance to give no extra gem. User-reported occasional drops, native
physical swing timing and real economic balance require gameplay confirmation.
See tools/test_mining_gems.lua for deterministic weighted-boundary and actual
GLOBAL transaction models, and the current gameplay checks in KNOWN_ISSUES.

Pending native checks live in [KNOWN_ISSUES](../KNOWN_ISSUES.md).

Historical native gemstone transaction (October pool) TESTED in a private full configured profile:
all14 real inputs exist, missing Ingredient.records returns nil, and two
synthetic authoritative hits with a real equipped pick/stance and raycast
contact give primary ore plus one existing garnet. Private save/load preserves
counts/reference without replay; the next two hits resume saved progress2→4
and issue the next raw+gem. Guaranteed chance was applied only to the copied
test config, not production. This does not test actual animation keys or
native crime on an owned vein. Only the documented preexisting LuaPhysics
onInit failure appeared. User profile/settings/saves untouched.
