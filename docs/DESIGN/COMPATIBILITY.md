## Optional Sun's Dusk gameplay patch — 2026-11-06

DECIDED / IMPLEMENTED. The user keeps Requiem Engine UI/world interactions in
place and moves the rest of Sun's Dusk compatibility into an independently
installable data root, `optional/requiem_suns_dusk`. Enable its single
`RequiemSunsDusk.omwscripts` after both mods. It depends on the updated Requiem
core and reviewed Sun's Dusk PLAYER API6; no dependency implementation/assets
are copied or edited. [RU/EN installation and scope](../../optional/requiem_suns_dusk/README.md).

Core `suns_dusk_compat_player` now owns only discovery/presentation and forwards
food/cooking queries to optional `I.RequiemSunsDuskGameplay`. The existing
`I.RequiemSunsDuskCompat.isActive` consumer flag means gameplay integration is
active, independently of presentation. Thus core inventory food filtering and
extra cooking classification are inactive without the patch. The unchanged
world-prompts module, original action handlers, F/R ownership, assisted ray,
standalone HUD and Engine UI consumers retain their route. The Engine UI files
and registration are untouched. Core config retains presentation settings only.

The patch reuses the extracted food/classifier/cooking adapter with its own
central `balance_config.lua`. It removes forced «Only debuffs». Its LOAD owner
clears effect payloads in an exact audited list:159 spell records (including
an effect-free `startcooking_dummy` with its ID/type preserved) and199 potion
records/templates (11 addon drinks and188 generated food-effect tables).
Templates, names, models, scripts, IDs and interaction records are retained.
Native/generated consumables therefore cannot apply instant/cure/native
Reflect effects before a later cleanup. New generated liquid/stew records copy
empty payloads. No prefix sweep or blanket actor dispel is used. Validate all
identities and dependency order before edits; use live `contentFiles.indexOf`
because `list` is a cached early snapshot in LOAD context.

The PLAYER adapter uses public `I.SunsDusk.getGlobals()` to wrap only that
mod's cached spell/active-spell and Health/Magicka/Fatigue handles. Writes from
Sun's Dusk are blocked; reads and iteration still access the real actor.
Blocked removals also prevent its dirty-water/duplicate-food logic removing
unrelated native/Requiem effects. `openmw.types`, the underlying engine objects
and other owners remain unchanged. Covers scripted disease/soap/backpack
applications, hunger/temperature/Corprus damage, food/extra-sleep recovery and
woodcutting fatigue. Runtime overrides disable damage feedback paths and water
equipment damage; hygiene disease threshold is infinity because API6's zero
setting still passes its >= comparison. Existing food disease/toxicity/healing
switches and cooked-food/innkeeper behavior move with the adapter.

Need values, timers, progression and consumption/world interactions remain
owned by Sun's Dusk. Public load/settings job registries reapply the policy and
cooked registrations; guards are idempotent and excluded from saved data. No
new persistent state or migration. The patch config is startup tuning; toggling
it live/removing the patch mid-playthrough is not a supported transition.
Sun's Dusk's own static descriptions/widgets may still mention disabled bonuses;
this task deliberately preserves presentation rather than rewriting those texts.

TESTED:9 Lua syntax targets,6 scoped models,238 registration paths, optional
package/import boundary checks and read-only complete installed-record/hash
audit. Models cover core without either dependency/with SD but no patch, patch
activation, food/cooking, unchanged UI dispatch, settings reset, current-load
state/registration restoration, real-owner isolation, unavailable API and
transactional record preflight. Isolated native OpenMW0.51 with the actual
Sun's Dusk scripts/addon confirms all358 effective records are empty, native
collection iteration, source-local resource/magic guards, retained need toggles
and well/basin providers, and actual consumption/onConsume of a generated empty-
effect potion. Native test uses a minimal core host, not the complete profile.
[Remaining acceptance](../KNOWN_ISSUES.md#optional-suns-dusk-gameplay-patch--2026-11-06).

## Casting wrists with Robert's Bodies — 2026-11-05

IMPLEMENTED / scoped native poses TESTED. Own free-arm casting clips distribute
palm roll through forearm pronation, removing the wrist pinch exposed by smooth
body skinning. Shared five-rig assets retain palm paths and weapon grip; Robert's
data stays read-only. Native male dark-elf Robert's and vanilla posed-frame
checks cover FP and TP. Full sex/race/body-replacer/transition acceptance remains
UNTESTED. [Casting design](CASTING_ANIMATIONS.md#forearm-pronation-and-smooth-body-wrists--2026-11-05),
[validation](../KNOWN_ISSUES.md#smooth-body-casting-wrists--2026-11-05).

## Sun’s Dusk primary-row order — 2026-11-03

IMPLEMENTED. The optional card owner promotes supported binding Activate to a
plain primary row above the target name, preserving disabled state and reason;
other rows remain secondary. No extra provider call, binding/handler change,
required dependency or third-party file edit. Actual controller/layout models
PASS; native well visual replay pending.
[World-card contract](OPENMW_UI_EXTENSION.md#world-actions-and-first-visit-banners--2026-11-03).

## Unlabelled native Activate — 2026-11-02

IMPLEMENTED. Supersedes the Space keycap in the water-source follow-up: every
recognized provider using Activate now emits key=false and renders action text
alone in standalone and Engine UI layouts. Native binding/dispatch is untouched;
F/R labels remain, ShiftActivate shows only Shift. No external files or handlers
change. Unknown/custom fallback still belongs to Sun’s Dusk and may retain its
own labels. Adapter/card/layout and existing context consumers PASS; native
visual replay pending.

## Sun’s Dusk water-source prompts — 2026-11-02

DECIDED / IMPLEMENTED. Extend the existing descriptor adapter to recognize the
well provider’s Refill Water (including its lowercase fallback), Saltwater and
Suspicious Water labels. Render RU/EN refill actions through the same keycap/
context layout and optional world card. Preserve native preferred Activate
without a visible key label, original descriptor/handler and all refill, thirst, wetness,
repeat-use and permission mechanics. Do not rebind the action to F or duplicate
input dispatch. An unnamed source uses the localized Water source caption;
existing native source names take precedence. Unknown/custom liquids, custom
content and contested keys retain the complete original popup. No new Sun’s
Dusk requirement, third-party edits, balance setting or persistent state.

TESTED: two production Lua syntax targets, adapter/card consumer models and226
registered paths. Covers all water labels, static source caption, exact binding,
original descriptor/handler identity, no duplicate evaluation/dispatch, disabled
state, card lease/menu/load cleanup and custom/conflicting fallback. Native
water-source appearance/refill after this change remains UNTESTED. Expanded
companions refreshed; no engine rebuild or ZIP required.

## Optional assisted interaction ray — 2026-11-02

IMPLEMENTED. Requiem world_focus reads only the acknowledged selection point of
the optional test engine. Existing context recasts use that point. The existing
Sun’s Dusk adapter installs a wrapper through public I.SharedRay.version=1 /
setRayType when available; no external code or resources are edited. Without
selection it delegates to the reviewed service’s default rendering ray. This
v1 API has no getter for a previously installed ray provider: unknown versions
are left alone; coexistence with another custom v1 ray owner needs separate
review. No hard Sun’s Dusk/SharedRay/engine dependency or private module imports.
Native off-center basin R action worked; descriptor/dispatch/fallback consumer
models pass. Full bathing and other provider families remain UNTESTED.
[Selection contract/status](OPENMW_UI_EXTENSION.md#assisted-third-person-interaction--2026-11-02).

## Optional Sun’s Dusk world prompts — 2026-11-01

DECIDED / IMPLEMENTED. Sun’s Dusk remains optional for core, Requiem UI and
Engine UI. No content/master requirement, third-party module import, copied
implementation, external file/resource edit or new input handler is added.
Extend the existing RequiemSunsDuskCompat PLAYER adapter through the exposed
I.SunsDusk.getGlobals() API, its G_worldInteractions provider registry and runtime
presentation settings. This presentation bridge is reviewed for API6 only;
the existing food/cooking bridge retains its own API-version admission.

Decorate provider canInteract/getActions callbacks to observe the descriptors
already evaluated by Sun’s Dusk, returning the exact original actions. Never
query getActions a second time: bathing/music providers have side effects.
Sun’s Dusk keeps eligibility, disabled/failure handling, merchant price,
consumption, needs, animations and native ToggleWeapon/ToggleSpell dispatch.
Translate recognized consume, bath/basin/cleaning/towel, tea/coffee, firewood/fire,
instrument, recognized well refill and basic dismantling labels; retain charge counts, purchase price
and exposed refusal reason. Without an exposed refusal reason show Unavailable.
Names of third-party records are not translated by this adapter.

Render the descriptors through shared context_ui prompts, composing them into
the optional Engine UI world card when its renderer renews a .20s lease.
Otherwise use the same shared standalone HUD. Core context dispatch/prompts
cede F when the actual current Sun’s Dusk descriptor owns ToggleWeapon, so one
press cannot also open Requiem crafting. Independent R actions can coexist with
our cooking F. F/R use the existing default native binding labels, like
our current F prompts; reassigned additional bindings require separate support.
Native Activate is shown without a key label after the follow-up above.

Only after successful rendering move the old Sun’s Dusk prompt offscreen via
its runtime TOOLTIP_RELATIVE_X; do not write settings storage. Restore its
previous position on menus, HUD hide, pause, unsupported rows, renderer failure,
inactivity or load. Current-load reset drops sampled descriptors/closures and
presentation leases. No persistent state, migration or gameplay balance change.
Tuning is in balance.compatibility.sunsDusk.worldPrompts.

The API exposes preferred keys but no resolved assignments or tooltip-element
handle. Therefore contested preferred slots, customContent, unobserved registry
additions, unknown labels/providers and other API versions retain the complete
original Sun’s Dusk prompt. In particular unknown/custom well liquids,
custom camping upgrades and rich provider-specific progress layouts keep their
original UI; recognized water-source rows are supported by the follow-up above. Never
infer contested keys, discard a secondary action or intercept private builders.
The existing vanilla/unsupported-engine fallback remains usable.

TESTED: six Lua syntax checks, five scoped models and package registrations;
actual absent-mod adapter load/update, unchanged descriptors/dispatch, F collision
prevention, bath F/R composition, disabled states, exact object matching,
renderer failure, lease expiry, load reset and shared context regressions.
Native RU in an isolated profile: potion shows the combined «f Употребить» row
without the original popup; physical F consumes it. A real sd_wash_basin_red
shows disabled «f Помыться / Недоступно» and «R Облиться водой» in the card.
Evidence: dist/openmw_ui_test/world_tooltips_v1/previews/suns_dusk_{consume,bath}.png.
Native completion of bathing, other recognized families, EN, full save/load,
standalone HUD on stock OpenMW and reassigned bindings remain UNTESTED.
Expanded companion updated; prior distribution ZIPs remain older snapshots.

## Requiem native theme — 2026-10-31

IMPLEMENTED / resource and consumer checks TESTED / native acceptance UNTESTED.
The existing optional Requiem UI data
root owns the new presentation resources; load it after core and other UI
resource packs. It replaces the appearance of the 12 native windows modified by
IR and shared controls, preserving engine widget/controller contracts. IR is
not required. Disable the older compat/interface_reimagined_0_6_7 adapter when
using this theme; it is an alternative dependent on IR-specific skin names.
The current profile already has the companion last and no IR roots; no profile
edit was made. Unchecking companion scripts does not unload resource overrides.

Generic frame/header/button assets also cover Lua extenders, while their own
shell opacity/text colours keep their supported settings. No installed mod
code/resources, private builder, native controller or gameplay owner is patched.
[Scope and implementation status](UI.md#requiem-native-window-theme--2026-10-31).

## LOAD native magic IDs and cumulative test fixtures — 2026-10-28

IMPLEMENTED / scoped models and native startup TESTED. OpenMW0.51 LOAD has no
runtime `core.magic`; birthsign catalogue native rows resolve their IDs through
`content.magicEffects.records[lowercaseNativeName].id`. Preserve every current
native/pure payload, magnitude, range and lifetime; this is an API correction,
not a birthsign balance/design revision. Failure previously aborted the rest of
main content registration and channel-scroll content, then an unknown test item
ID prevented creature setup. No third-party or addon edit.

The cumulative starter now queues admitted creature fixtures before inventory
grants and advances pending placement before unrelated helper updates. Preserve
original errors and current saved handles/done flags; no generic swallowed error,
retry or migration. Native restart confirms racer SPAWN/AIRBORNE_READY and no
LOAD/cumulative-starter failure. [Evidence](../data/animal_balance/20261028_cliff_racer_missing_startup.json),
[fixture contract](NPC_AI.md#cliff-racer-simple-close-combat-cycle--2026-10-28).

## Optional Requiem UI — 2026-10-28

IMPLEMENTED / scoped models TESTED / native startup, Tab opening with tabToClose
and Enter-to-Inventory TESTED; remaining native acceptance UNTESTED. Add
optional/requiem_ui as a separate data root after Requiem and enable
RequiemUI.omwscripts. Core never registers/requires companion modules, settings,
actions or locale keys; required gameplay windows and real-time pause policy
remain usable without the optional directory. Requiem UI requires the base mod
and uses its supported shared helpers and gameplay interfaces.

Use only one preliminary-window owner. UiModes unconditionally overrides UI
controls; neither its widget nor shortcut setting releases that override, and
it exports no public replacement hook. The companion therefore declines its
selector when either UiModes.omwscripts or UiModes.omwscripts.esp is loaded.
Favorites remains independent. Disable both old content entries to use the new
selector; no installed third-party code/assets are changed or copied. Its former
camera/auto-draw/NPC-control features are outside this companion pass. No external
patch is required. Native unrelated UI-control mods still require acceptance.

Requiem UI now replaces tabToClose with an independent dismissal checkbox and
per-window choices. Disable tabToClose.omwscripts; its data directory/files need
no edits. The active runtime config and selected launcher profile have been
updated, with backups in `/private/tmp/requiem-tabtoclose-20261028-222630-*.cfg.bak`.
Other profiles are untouched. Fresh OpenMW0.51 startup confirms old content is
absent and Requiem UI loads. Own dismissal is model TESTED / native UNTESTED;
the current session is at the user's unfinished profile. The prior200ms hold evidence used the
external mod. The delayed Inventory opening also prevents our own physical
close poll from dismissing the newly opened selector.

Native Inventory still follows game controls; GUI-consumed presses additionally
need physical polling. Initial close shortcut is Tab, separately rebindable in
Requiem UI because the public API cannot read native Inventory's assigned key.
Defaults are tabToClose's eight window types, with11ordinary optional modes.
No old preferences import. Disabled selector retains native stack-pop semantics;
an underlying unselected mode can remain after native Interface/Container close.
[Dismissal contract](UI.md#menu-dismissal-replaces-tabtoclose--2026-10-28).

The native Inventory/Journal/QuickKeys permissions and current mode stack must
be preserved. Turning off the selector setting releases only our override;
turning off the whole companion removes optional UI and settings on restart.
As of 2026-10-31 Favorites replaces the public QuickKeys window in its existing
QuickKeysMenu mode, following the native control binding. This replacement
remains active with the selector off; no Q/action-binding opener remains.
Native quick-slot assignments are neither cleared nor intercepted by replacing
their configuration window. Current post-fix native acceptance is UNTESTED.
Current character bindings belong to the new PLAYER script; no old-prototype
or old-save import. The active launcher profile is not edited automatically.
[Installation](../../optional/requiem_ui/README.md),
[UI boundary](UI.md#optional-requiem-ui-boundary--2026-10-28).

## Requiem gameplay menus / UiModes — 2026-10-28

DECIDED / IMPLEMENTED; model PASS, native UNTESTED. Requiem sets ordinary
menu pause policy via the public UI interface and aligns only the two existing
UiModes no-pause settings through public storage. Both callback orders agree;
UiModes remains optional and its files/camera/controls are untouched. Main-menu
and console pause ownership is retained. [Policy](UI.md#gameplay-menus-without-pause--2026-10-28).

# Compatibility and External Dependencies

## Perk Framework detached — 2026-10-26

DECIDED / IMPLEMENTED; actual owner/model/UI and gameplay-consumer checks PASS;
native restart/acceptance UNTESTED. Requiem no longer requires Ern Perk Framework.
Its existing RequiemPerks interface now owns registration/transactions and reads
its own save-specific funding ledger; no Framework interface/module/menu access.
[Canonical perk design](PERKS.md). All19trees are accessible in the owned window,
with permanent purchases and refusal of public refund/reset. Other external dependencies are unchanged.

OverhaulErnPerkFramework.omwscripts was removed from the active openmw.cfg content
and current launcher profile2026-10-14T22:19:11. Read-back verified both; backup
copies are in /private/tmp/requiem-perk-detach-20261026-032044-*.bak. Installed
Framework files, its data-directory entry and inactive profiles remain unchanged.
Fully restart OpenMW; an already-running engine still has its original scripts.
No compatibility bridge or import for Framework-owned/older saves is implemented.
Current Requiem owner state preserves ownership, funding/points and gameplay
provider effects without replaying purchase/payment callbacks on load.


## Production Reqtificator transport — 2026-10-26

DECIDED / IMPLEMENTED; scoped models and host CLI TESTED, native gameplay and
visual acceptance UNTESTED. The user approves the standalone generator; the
pending transport choice below is now resolved. [Canonical design](REQTIFICATOR.md)
documents native field ownership, replacer preservation, opt-in new-mod scope,
unresolved-material reporting, Lua-only capacity and platform status.

Source plugins and the three existing Requiem addons remain untouched. A
generated last-loaded overlay uses the final independent records, preserving
their visual/script/flag/body-part bytes while synchronizing only approved
native-required fields. This supersedes retention of accidental old copied
flags/body-parts as authoritative fields. Unknown native enchantments remain
reported pending explicit conversion; no claim of universal mod compatibility
or complete removal of all original effects is made. External dependencies
are read-only; source/load-order changes require regeneration.

## Remaining item overrides — audit and transport boundary — 2026-10-26

Historical audit boundary, superseded by the approved generator above. Audit
COMPLETE; safe apparel accessor work IMPLEMENTED/model TESTED. Public APIs
still require selected native transport; standalone patch generation is now
implemented. No approval for engine/dependency edits or instance replacement
is inferred.

Damage/AR/logical material/weight/handling already use equipment_stats. Extend
its existing value/weight accessors to Clothing and the existing324authored
apparelValues. Our barter/restock/IE/picker/service routes now consume that owner;
crafted final prices and registered physical origins remain distinct. No prices
or original native records change in this safe extension.

Public OpenMW0.51 has no LOAD weapon/armor/clothing collection; runtime records
are read-only and createRecord produces a new Generated identity. NPC weapon
range/AI and Impact Effects still read native Reach. Per-item ENAM also cannot
be removed transparently: native/source authentication and worn/use/strike/charge
routes depend on it, and114original ENCH IDs also serve349other items. Existing
Lua-derived builder readers already cover all771link deltas. Reuse these owners
if an external selective patch is approved; do not invent a second registry.
[LOAD API](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/files/lua_api/openmw/content.lua),
[native AI weapon range](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/aicombataction.cpp#L109).

Audit-only historical discrepancies:27silver weapon overrides copy flags1from
Morrowind rather than winning Bloodmoon flags3; two TenPace bodyparts differ,
and museum TenPace lacks its source script/header flag. No deliberate design
for these differences was found; do not promote them into new balance config
or silently revert them. TenPace mass10/Muffle100 and Skullcrusher mass1 are
approved; Sanguine's Steel-bow visual template is also intentional. Current
native records remain in the base addons; generated last-loaded transport now
preserves the winning independent unmanaged fields instead of these old copies.

## Lua-only item capacity and record replacers — 2026-10-26

DECIDED / IMPLEMENTED; focused models and native-preservation checks TESTED;
native gameplay/replacer UI UNTESTED. User explicitly requires the approved
material capacities to remain in Lua rather than overriding item records.
`enchanting_rules.capacity` is authoritative for Requiem preview, self/NPC
creation and supported tooltip presentation. It resolves exact known source
identities through existing current-save transformation ledgers. Unknown
third-party identities retain their winning native capacity; names/models do
not assign material. Static metadata reuses `RequiemStaticData`.

Original native capacities remain unchanged. New crafted item records clone
the winning source's appearance/physical fields, with their registered origin
supplying logical capacity. This preserves a winning replacer's model/icon
through Requiem creation. The initial capacity bake is SUPERSEDED and removed
from all3ownaddons; their exact pre-capacity hashes were restored. No third-party
file changes or new periodic scans. [Approved values and status](ITEMS.md#material-enchantment-capacities--2026-10-26).

This is a capacity-specific guarantee. Older native overrides for authored
enchantments, names, prices and physical properties remain. The approved
[generator](REQTIFICATOR.md) now addresses their interaction with winning
replacer fields; capacity alone does not provide that preservation guarantee.
The [read-only inventory](../data/enchanting_capacity/prior_native_overrides_audit_20261026.json)
finds1312existing-master overrides and10own cursed items per addon. Overlapping
changed categories include771enchantment links,711prices and513physical-stat
records; native capacity differences are zero. A whole record can still win
over a replacer even when its appearance fields equal the master. No older
native behavior was reverted implicitly. No old-save migration.

2026-10-16: the user accepts the current optimization stage as complete and
returns to enchanted bows. Retain the implemented static-input reductions and
local GC setting. The offline equipment compiler remains an experiment, without
production integration. This scope closure does not promote pending gameplay
checks to TESTED or claim universal freeze elimination; measurements and
residual spikes remain recorded in [Known Issues](../KNOWN_ISSUES.md#periodic-gameplay-freeze--2026-10-15).

## Static inputs per script container — 2026-10-16

DECIDED / IMPLEMENTED / sandbox and affected-consumer models TESTED / native
startup and idle performance comparison TESTED; active gameplay/current-save
validation remains UNTESTED. OpenMW gives each attached script its own module
cache. The first Requiem entry in GLOBAL and in each PLAYER/NPC/CREATURE container
now publishes `RequiemStaticData v1`. Its four getters expose the container's
canonical full balance, damage-number section, equipment database and lazy
eleven-layer equipment bundle. Construction finishes before interface publication
to avoid recursion. Separate GLOBAL wrapper and local entry paths use one
implementation; all previous registrations retain their relative order.

Full config remains an ordinary 75-key Lua table; its 17-field Health-number
section is the same ordinary table through either import. Native diagnostic
prototype verified getter return identity/plain tables on Player, both NPCs and
GLOBAL, including all 11 equipment layers. LOAD/MENU/item contexts have no owner
and construct the same canonical data. This is context routing, not compatibility
with old saves. No gameplay lifecycle/update/save handlers are added.

Only static source inputs are shared. The existing equipment resolver retains
private resolved-entry/unknown/generated-origin caches; native records and live
actor/effect/stat values are not cached here. Nested source metadata references
are now shared within a container and must not become mutable gameplay state.
The existing staff normalizer is the audited exception: first use adds 124
deterministic strings to 32 roster rows, subsequent imports make no change.
Full profile graph/alias parity, separate containers and crafted-profile copies
are model-tested; `staff_profiles.lua` itself is unchanged. External APIs and
files remain untouched. [Performance limits](../KNOWN_ISSUES.md#periodic-gameplay-freeze--2026-10-15).

## Local OpenMW GC tuning — 2026-10-16

IMPLEMENTED / ordinary-profile native stationary test TESTED. This development
installation uses supported `[Lua] gc steps per frame = 1000` after isolated
comparisons with 100/1000/5000. It shortens long pauses at a higher sustained Lua
cost; it is a local engine preference, not a packaged Requiem default. No
engine/mod dependency code is patched and no script controls the collector.
Original settings are backed up; remove the single override to return to the
engine default 100. [Measurements and rollback](../KNOWN_ISSUES.md#periodic-gameplay-freeze--2026-10-15).

## OpenMW — REQUIRED

Проект разрабатывается под OpenMW.

Изменения должны проверяться с учётом OpenMW Lua/API и поведения OpenMW UI.

Не предполагать совместимость с оригинальным Morrowind executable/MWSE, если она явно не заявлена.

## N'Garde — REMOVED resource dependency — 2026-11-05

IMPLEMENTED / scoped models and isolated native presentation TESTED; full
profile/user acceptance pending. Requiem owns all seven Guard pose families,
lowering, shield recoil and the new animation-only forward bash. Sounds are
shipped Kenney CC0 files; contact sparks and supplementary Parry Sparks nodes
are deferred. There are no remaining N'Garde resource/API requirements.

Remove its data root from the OpenMW profile and disable any N'Garde content
entries (`ngarde.omwscripts`, `ngarde.omwaddon`, description/creature extras if
present), then fully restart OpenMW. Keep Use Additional Animation Sources
enabled for Requiem's own clips. Existing third-party installation files are
read-only and remain untouched. The active local profile's dedicated NGarde
data line was disabled; no N'Garde content entry was active there.

Requiem Guard mechanics/interfaces, NPC decisions, Shield Charge, item powers
and current-save sequence ownership remain. Biped creatures inherit the normal
base animation source in OpenMW; custom-creature geometry still needs visual
review. [Engine source](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwrender/creatureanimation.cpp).
[Design, captures and exact test scope](COMBAT.md#own-guard-resources-and-shield-bash--2026-11-05).

### Resource dependency audit — 2026-11-05

Historical audit: the remaining dependency was seven pose families, spark
resources/attachment nodes and five sound files. That dependency has now been
replaced. Original N'Garde animations/audio/models are not redistributed.

## OAAB Data / Tamriel Data — REQUIRED / FINAL

Обе библиотеки — обязательные зависимости Requiem, подтверждено пользователем
2026-10-14. Они используются для equipment, руды/слитков, crafting и других
ресурсов; это не только источники необязательных дополнительных предметов.
`OAAB_Data.esm` и `Tamriel_Data.esm` загружаются до Requiem.

С 2026-10-14 добыча чёрного жемчуга включена в `Requiem.omwaddon` и обе
языковые версии. Отдельный `Requiem_Harvest_OAAB.omwaddon` удалён из сборки;
его `content=`-строку нужно убрать из прежнего списка загрузки. Все три addon
явно объявляют `OAAB_Data.esm` master, сохраняя порядок прежних masters.
Режим без OAAB/TD не является поддерживаемой установкой. Сторонние файлы
остаются read-only; dependency policy не разрешает их редактирование.

## WEP

Полностью исключён.

Не использовать:
- модели;
- предметы;
- производные equipment entries.

## Community Equipment Integration

Не используется.

## Interface mods

При изменении UI необходимо учитывать существующую совместимость с Interface Reimagined и UI extenders проекта.

Не считать vanilla UI единственным возможным окружением.

## SimplyMining replacement / Graphical Herbalism — 2026-10-12

DECIDED / IMPLEMENTED: SimplyMining is incompatible with Requiem mining by
explicit user direction. Disable its addon and scripts; Requiem's mining guard
refuses all mutations/rewards while either is loaded. No external configuration,
code, records, generated references or Uninstall action is touched.
Graphical Herbalism uses OpenMW's native mesh/activation mechanism, not its MWSE
interop. Requiem blocks default harvest and controls the saved source inventory.
Native visual/contact compatibility remains UNTESTED. See [Mining](MINING.md).

## Optional OpenMW Impact Effects — 2026-10-12

IMPLEMENTED: mining observes public `I.impactEffects.addHitObjectHandler` when
Impact Effects is enabled, with late registration for content order. Its
confirmed object contacts replace mining's separate local raycast. No callback
payload, material, sound or VFX is modified; no external mod edits/dependency.
Absent/disabled provider retains standalone mining. Focused bridge/consumer
models TESTED; native sound/contact parity UNTESTED. See [Mining](MINING.md).

2026-10-18 read-only1.8b source audit: `player.lua` uses native weapon Reach for
its rendering ray: `(fCombatDistance+min(7,fCombatDistance*0.055))*Reach`.
It starts from camera/eye-derived coordinates at `min hit`, caches by record ID
and does not follow the animated weapon mesh. It does not apply actor damage;
native actor contact remains separate. At the pre-experiment observation, fCombatDistance128/Volendrung
Reach1.5 yield a202.5-unit effects ray versus192 native range. User screenshots
054/055 confirm a wall-VFX/visible-head gap, not an actor damage-range result.
No dependency code changes or claims of pose-accurate contact. The subsequent
half-Reach experiment sets Volendrung Reach0.75:101.25-unit effects ray versus96
native range, using the same external API/formula. Gameplay parity is UNTESTED.
OpenMW0.51's native melee
check uses actor bounds and range/angles, not weapon-mesh intersection:
[official combat source](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/combat.cpp).
[Known issue and next checks](../KNOWN_ISSUES.md#volendrung-wall-contact-visual-gap--2026-10-18).

## Localized addon discovery in launcher — 2026-10-16

IMPLEMENTED / header/body preservation and native esmtool parsing TESTED;
launcher refresh/profile persistence UNTESTED. RU/EN must explicitly list
Morrowind.esm as well as the existing OAAB_Data.esm master. OpenMW 0.51's
selector checks direct game dependencies; OAAB alone did not make them visible
for the selected Morrowind game. Append Morrowind without changing the old
master prefix/indices or any body records. The selected launcher profile must
also include the main Requiem data directory and content entries. Refresh or
restart the launcher after the header correction, and save the selected profile.
No external dependency or user configuration was edited by this correction.
