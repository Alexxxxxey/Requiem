## Skooma effect presentation — 2026-11-08

DECIDED / IMPLEMENTED; focused automated models TESTED / PASS; native UNTESTED.
HUD and Active Effects show five separate euphoria bonuses using the existing
neutral icons, configured values, Potion source and shared 300-second timer.
The common scripted-status pipeline projects these rows from the single native
gameplay carrier; suppress that carrier in sourced and aggregate views. The
real `RequiemPotionPriority` interface supplies statuses after refresh/load.
Lethargy has an ordinary mm:ss countdown over 1800 effect seconds. Inventory,
trade, containers, Favorites and item cards keep the original Skooma bottle
without effect glyph overlays, like alcohol. Other potion art is unchanged.
Skooma's shared item description lists all five configured bonuses separately,
both phase durations, normal/Khajiit withdrawal penalties and refresh/restore
rules. Do not shorten the inert carrier to an uninformative "Euphoria 1" row.
The same formatter serves personal and exchange item descriptions in RU/EN.
[Gameplay and clocks](ALCHEMY.md#skooma-euphoria-and-finite-withdrawal--2026-11-08).

## Silent bypass-start class profile — 2026-11-08

DECIDED / IMPLEMENTED; six Lua syntax targets and five scoped controller/
leveling/bridge suites TESTED / PASS; native launch UNTESTED. User requests no
class-creation window during the Pelagiad/skip-menu test launch. The former
popup existed to choose Requiem Major/Minor skills, favored attributes and
specialization when native chargen was bypassed. Simply removing it would
leave an unconfirmed profile and block XP level-reward/console operations.

The existing class_profile_ui dispatcher now sends silent=true through its
existing Requiem_OpenCharacterProfile event after the same safe-start gate.
chargen_post_editor reuses the existing seeded draft, validation, setClassProfile
with applyStartingStats=false and idempotent starting-perk funding. It creates
no UI/host, pause, HUD change or success message. Failed commits remain closed
and retry via the existing dispatcher; an already confirmed profile ignores
late silent events. Normal Socucius native-name/class/spells/sign/papers flow
and explicitly requested interactive profile editing remain with their owners.

The leveling owner's default native profile keeps active favored attributes
and fills a retired Luck/missing favored choice from the canonical active
attribute order. Missing native class specialization defaults to combat; the
existing skill normalizer already supplies configured nonoverlapping roles.
This only makes the seed complete for confirmation, without rewriting current
native stats, engine ClassRecord, XP, inventory or spell supply. No new owner,
registration, balance value, save schema or migration.
[Native checklist](../KNOWN_ISSUES.md#silent-test-start-class-confirmation--2026-11-08).

## Plain perk names in security messages — 2026-11-08

IMPLEMENTED; RU/EN source/placeholder checks TESTED, native rendering UNTESTED.
The reported `_Мелкие хитрости_` has no underscores in its source name or
requirement message: those templates used guillemets/curly quotes. Remove the
surrounding quotation marks from lock/trap perk requirements and probe-training
messages in both locales. Use plain names, without Markdown or a broad text
sanitizer. The exact native font fallback was not reproduced; verify the
message after restart. No perk names, requirements or other prose change.

## Independent security tools — 2026-11-08

DECIDED / IMPLEMENTED. Inventory and optional Favorites use the existing
RequiemEquipmentCompatibility owner for separate lockpick/probe selections.
Equip/Unequip and the gold stripe represent a selected tool grade, alongside
ordinary weapon/shield equipment. All usable copies of that grade have the
same selected status; offered sales and foreign items remain unmarked.
Selection starts no native equip/restack observer. Actual tool use has its
separate scoped hand presentation: native weapon sheathing first, then the
visible probe/lockpick, with original hand/stance restored afterward.
[Use contract](PICKPOCKET_AND_LOCKPICKING.md#tool-use-presentation--2026-11-08).
Core Inventory works without the optional Favorites/UI mod. RU/EN probe-convenience settings describe the
chooser without implying a temporary hand swap. Lua presenter/owner models
TESTED; native acceptance UNTESTED.
[Rules and lifecycle](PICKPOCKET_AND_LOCKPICKING.md#independent-tool-slots--2026-11-08).

## Lockpicking control strip — 2026-11-08

DECIDED / IMPLEMENTED. Lock/trap sessions reuse loadout_action_hints for four
bottom hints: mouse angle, held Left mouse tension, W/S tool change and Esc exit.
The opt-in passive rendering path has no click callbacks/focusable editors and
propagates pointer events; original lock input/transactions and native exit keep
ownership. Other menus retain their default interactive strip. Session gates,
logical viewport/compact wrapping, stable cache and ordinary overlay cleanup
are covered by scoped models; full native replay UNTESTED.
[Lock contract](PICKPOCKET_AND_LOCKPICKING.md#shared-control-hints--2026-11-08).

## Compact mod settings — 2026-11-08

DECIDED / IMPLEMENTED; six focused Lua models/five syntax targets and current
registration/package paths TESTED / PASS; native appearance/input UNTESTED.
The user observed the Morrowind Requiem Scripts settings page growing wider
than the screen, with a horizontal scrollbar. Installed OpenMW0.51's public
Settings row already supplies a title and300px wrapped description on the left;
its inputBinding renderer adds the action name again and an unwrapped action
description on the right. The latter determines an excessive intrinsic width.

The existing core settings_menu MENU owner registers RequiemInputBinding through
I.Settings.registerRenderer. settings_binding returns a boxed physical-assignment
control only: fixed120 logical text width, native wrapping/automatic height,
localized unassigned/recording/device labels and direct caption/frame click
handlers. Keep the native left-side title/description, group layout/reset/search
and action metadata. No reimplementation of the whole Settings menu or global
inputBinding override. Other mods and the native scripts/resources are untouched.
Renderer arguments accept native read-only storage proxies; do not require a Lua table.
All13 core binding settings and optional Requiem UI's close binding reference
this single renderer/capture owner. HUD's checkbox and other setting types keep
their existing native presentation.

Capture writes the same OMWInputBindings section and exact existing setting ID,
action/trigger key and keyboard/mouse/controller device/button structure.
Starting capture retains the old assignment until a new press commits. Escape
writes the standard device-less clear, which remains non-nil across restart and
therefore does not re-seed Favorites F. Refresh through the public setting setter;
never reset an action, gameplay preference or physical binding just for layout.
Stale replaced controls cannot start capture. Game-state changes cancel pending
capture and refresh its caption without invalidating still-cached Settings
buttons. No pending capture state is saved; current ordinary preferences remain
with native permanent Settings storage. No old-save migration.

The model executes our renderer through the installed Settings renderSetting
function: retain one wrapped explanation, omit duplicate action text, bound the
key control, rebind all three devices, clear, preserve exact action/storage IDs,
handle stale callbacks/state changes and leave the foreign renderer untouched.
Separate schema/default and actual input/favorite/optional-close/menu-policy
consumers pass. Native RU/EN font/scale fit and actual rebinding still require
checking after a full restart. [Checks](../DEVELOPMENT.md#compact-mod-settings--2026-11-08),
[pending](../KNOWN_ISSUES.md#compact-mod-settings--2026-11-08).

## Plain Character indicators — 2026-11-08

DECIDED / IMPLEMENTED; seven focused Lua models and seven changed-Lua syntax
targets TESTED / PASS; native appearance/input UNTESTED. Rename «Статистика» to
«Показатели» / Stats, retaining the statistics page/key and position. Attributes
remains the default. Replace mathematical hovers in this page with the existing
current-value line, a short functional description/cap, then a Sources heading
and one signed contribution per line. No equations, min/max expressions, remaining-
damage products, raw IDs or redirects to other descriptions. Zero/unknown and
native scroll/focus/refresh behavior remain with the established Character view.

Short-blade damage prose states only that it increases short-blade damage;
omit the redundant Strength exclusion. The actual Agility contribution stays
in the source lines. This is wording only, with no damage-rule change.

Melee AP prose names perks and active effects as its sources. Do not use the
ambiguous "skill alone grants no penetration" sentence, which can sound like
there is a separate penetration skill. Attack scope and the cap remain visible.

Expand AP from three skill groups to12 individual rows: short blades, swords,
war axes, maces, greatswords, battleaxes, warhammers, staves, spears, bows,
crossbows and thrown weapons. Use the Combat summary's existing numeric family
profiles, normal/power percentages, ranged reference and configured cap; do not
parse localized group ranges or create new combat formulas. Keep the ranges
where the attack strength differs. The list now has43 rows, with18 visible and
the existing shared arrows/track/wheel and retained offset/hover identity.

character_stat_tooltips presents the same cached resource/derived/Combat/impact/
regen/noise readers. Known attribute/perk/training/armor/mutation components use
their public owner fields. For direct effects enumerate live native sources
only when the hovered component needs them, resolve shared pure/timed aliases
and identify actual potion, equipment, birthsign, race, food and spell names.
magic_effect_source shares identity rules with the existing active-effect view.
Expired sources are omitted; original IDs are never substituted for names.
Only attribute sources whose sums fit the authoritative component are expanded;
residual or conflicting provenance stays «Другие источники» / Other sources.
This includes effects provided through direct native modifiers without a source
instance. It does not infer a perk from every Ability or assume every residual
is equipment. Source instances/handles are never saved or cached across reads.

Resource maxima split the already-frozen starting racial contribution once,
level investments and live effects/penalties. Damage keeps flat unarmed units.
Ordinary resistance shows its own capped pool/weakness; MR does not become an
elemental source. Keep a short conditional native-rounding explanation when
actual engine protection differs. Regen contributions use actual percent-of-
maximum per second, with separate changes from Focused Mind and peaceful mode;
Health has no invented innate recovery. Casting/Stunted pauses are plain prose,
and flat restoration remains independent. Armor/impact/movement/noise use their
actual source contributions and applicable limits.

Special protection lists each native source separately and explains in words
that sources apply to remaining damage rather than adding directly. The Fire/
Frost/Shock row now reads the owner's combined effective protection, including
all-element sources and the raised shield, so its current number matches the
listed layers. Unknown combined results stay unavailable. This is presentation
only: resistance/absorption/guard mechanics, caps and resource rates are unchanged.

No native records, new registration, balance/config values, dependency edits or
save-schema/migration changes. The optional SWE adapter remains optional; this
contract concerns the owned Character page. [Checks](../DEVELOPMENT.md#plain-character-indicators--2026-11-08),
[pending native checks](../KNOWN_ISSUES.md#plain-character-indicators--2026-11-08).

## One distance for world cards and actions — 2026-11-08

DECIDED / IMPLEMENTED; focused syntax/model checks TESTED / PASS; native visual/
input acceptance UNTESTED. Latest clarification removes gray out-of-range rows,
Move closer and reserved spacing. Cards and all owned actions use the same live
native activation distance and camera/surface metric, including pockets, working
stations, delayed probe choice and furniture. This changes actual action reach,
not just card visibility. All F actions recast on input. Perks, ownership, rear
sector and other non-distance gates remain. Real loss retains the full0.20s
display snapshot, then hides everything; it grants no stale action authority.
[Shared contract](OPENMW_UI_EXTENSION.md#complete-world-actions-across-reach-boundaries--2026-11-08).

## Character Birthsign page — 2026-11-08

DECIDED / IMPLEMENTED; scoped model/layout/consumer checks TESTED / PASS;
native appearance/input UNTESTED. Perks → Character has four visible tabs:
Class, Attributes, Statistics and Birthsign. Every opening still starts on
Attributes. The last page displays the current native Player.getBirthSign:
centered name, original native sign artwork and the same complete canonical
localized effect description shown during creation, with current catalogue
parameters. Custom non-catalogue signs use their native record prose. Reuse the
existing RU/EN PerkCharacterBirthsign label; no extra controls or hover guidance.

birthsign_catalog.presentation and artworkPath are shared with the chargen
picker. Native BSGN owns the name/texture; known effects use catalogue prose.
Normalize texture prefixes/slashes, prefer existing VFS DDS over named TGA,
respect replacers and never copy game art. Missing sign data is unavailable;
missing art frees its space while retaining readable full prose.

Extend the existing Character child Element: name and square artwork above a
read-only native TextEdit viewport. Art uses the picker's central maximum208.
Native wrapping/scrolling keeps long descriptions reachable; unchanged status
refresh retains the Element and text viewport/scroll. A changed current sign,
prose or art updates that same attached Element. Tab/close/error/foreign-focus
and Escape cleanup remain with the existing sheet/Interface owner. The page is
lazy and requests no progression/derived-attribute/Statistics snapshot or writes.

No sign-change action, balance/config, native record, registration, copied asset,
external dependency or save-schema change. Tab selection remains ephemeral;
current sign persistence is the native game's responsibility. No migration.
[Birthsign design](BIRTHSIGNS.md#просмотр-знака-в-меню-персонажа--2026-11-08),
[checks](../DEVELOPMENT.md#character-birthsign-page--2026-11-08),
[pending](../KNOWN_ISSUES.md#character-birthsign-page--2026-11-08).

## Native race dialog without the engine patch — 2026-11-08

DECIDED / IMPLEMENTED; focused controller/consumer and native-layout models
TESTED / PASS; actual native input/rendering and tutorial acceptance UNTESTED.
Explicit user direction supersedes ordinary preview-first/full-body review and
the native class-popup recovery below. Without the optional engine patch use
the standard RaceDialog: race, sex, head/hair, native head image, skill/power
information and real OK/Back. Keep only Requiem's flat styling; restore native
widget geometry and remove the fake Preview caption and hidden-detail hint.
The native head image remains part of the standard appearance dialog.

The existing dock source still hands state40 to the shared GLOBAL bridge. Its
initial41 hold now offers either native entry or the optional enhanced editor.
Core's single PLAYER registration delegates to native_race_menu: queue native
ChargenRace once after foreign focus clears, observe the real mode, then send
Requiem_RacePreviewNative to consume/release only that initial offer. Stock
MenuMode pauses the original dock delay while appearance is open. No separate
review, repeat editor invocation, camera/orbit, facing change, HUD/pause or
Alchemy host is acquired. Repeated offers cannot reopen a confirmed dialog.

Current saves retain pending/native/completed entry; foreign focus wins on load.
An open native session may be recreated; completed entry replays a possibly
queued GLOBAL receipt without reopening Race. The optional editor's matching
lease is never released by this native ACK. No migration/repair of old frozen
sessions. Class, spell selection, birthsign and census papers keep existing flow.

The enhanced source template moved to tools/engine_ui_source outside the main
package. Its generated Engine UI overlay still reuses the same PLAYER path;
only exact native cleanup capability1 selects its appearance controller.
On ordinary OpenMW that overlay uses the same native route while retaining its
independent world cards/discovery. See [optional contract](OPENMW_UI_EXTENSION.md#appearance-editor-is-optional-only--2026-11-08),
[checks](../DEVELOPMENT.md#native-race-entry-and-optional-appearance--2026-11-08)
and [pending acceptance](../KNOWN_ISSUES.md#native-race-entry-and-optional-appearance--2026-11-08).

## Familiar book reader and owned Take — 2026-11-08

2026-11-08 moving-book correction — IMPLEMENTED; scoped regression/consumer
models PASS, native Lua Physics replay UNTESTED. Choose native Read only for
actual MWScript/quest-variable activation, never from failed instance/read
eligibility. Ordinary Take/Steal identity survives movement; removed/carried
references have no world card. F Read admission remains independently gated.
[Contract](OPENMW_UI_EXTENSION.md#moving-books-retain-pickup-identity--2026-11-08).

Magical-scroll reading — DECIDED / IMPLEMENTED (2026-11-08). A native Book with
`isScroll=true` and a nonempty enchantment offers no F Read. Public Book Use
reading is vetoed in the existing GLOBAL book owner; forced/scripted native
Book/Scroll reader admission is dismissed before paper/text creation. Inventory
read marks exclude it. Shared `book_read_rules.isMagicScroll` also retains the
inventory's existing select-for-casting route. Pickup, chest/trade transfers,
selection/casting, school25 rules and plain unenchanted notes remain unchanged.
This supersedes earlier statements offering reading for every ordinary Scroll.
Seven scoped Lua models and eight changed syntax targets PASS; native input/
render/casting acceptance UNTESTED. No engine/dependency or native record edit.

2026-11-08 hover follow-up — IMPLEMENTED: native book focus owns the complete
Take/Steal plus F Read card. A short native-focus gap retains both rows together;
no context-only Read card follows it. FP render-phase disagreement does not
remove an otherwise valid native-focused Read. TP trace/reach compensate actual
camera orbit distance, including head-height books, without increasing normal
activation depth. Fresh F and GLOBAL validation retain authority.
[Contract and checks](OPENMW_UI_EXTENSION.md#coherent-book-actions-in-both-camera-modes--2026-11-08).

Subsequent explicit direction — DECIDED / IMPLEMENTED: ordinary world book/scroll
activation now picks up immediately through the existing theft/receipt owner.
Open it from inventory to read, or use the alternate world F action below;
pickup creates no read mark, skill-book reward or smithing knowledge. Scripted/quest activation remains native, with owned Take
if it actually opens a reader. The familiar page presentation below is retained.
Scoped models/syntax/registration PASS; native acceptance remains UNTESTED.

2026-11-08 alternate Read — DECIDED / IMPLEMENTED. Aimed ordinary world books
and scrolls offer F/Ready Weapon «Читать» / Read through the existing context
ray/prompt/input owner, including its optional world-card delegation. E/Activate
still takes the placed stack. Recast the exact target on input and validate
reach/state in GLOBAL; public UseItem reaches native ActionRead without pickup.
No alternate action bypasses MWScript/quest-variable activation or werewolf
restrictions. The optional world card labels E as Take/Steal and F as Read.

The familiar reader adds `loadout_action_hints` keycaps for A/D previous/next
pages, E Take when the book is not carried, and Escape Close; a scroll instead
shows the mouse-wheel action. First/last-page and pending Take hints are disabled.
The E action caption is «Украсть» / Steal when the shared `chest_rules`
source-ownership policy classifies taking as theft, otherwise «Взять» / Take.
Container ownership, corpse/evidence and faction rank use the same policy as
actual Take. Quest MWScript permission is queried from the existing GLOBAL
reader owner and matched to book/source/session; until that reply a protected
source retains the conservative Steal caption. This metadata is display-only:
actual Take always rechecks permissions and uses the existing crime pipeline.
Later explicit direction — DECIDED / IMPLEMENTED: remove the duplicate Take,
previous/next and Close controls from the paper book and scroll. Keep book page
numbers. All action clicks use the shared bottom strip; keyboard and wheel
input remain with the existing owner. The focused reader model and two syntax
checks PASS; final native appearance UNTESTED.
The existing key owner keeps arrows, Enter and held-opener guards. Hints reserve
bottom space through shared placement, disappear under quantity/nested menus,
and destroy stale callbacks on close/load. 13 scoped models and 10 changed Lua
syntax targets PASS; native layout/input and ActionRead acceptance UNTESTED.

DECIDED / IMPLEMENTED. Explicit user preference: retain an open book with page
turns, rather than the discussed dark scrolling panel. Book/Scroll are supported
UI replacements inside Requiem; native ActionRead/activation still own reading,
skill-book rewards and existing read/smithing marks. Only presentation and Take
are replaced, because the native button bypasses Activation interception.

Use the original game book/scroll textures, two book pages, numbers and native
page-turn sounds. Shared placement supplies move/resize; the current game font
and parsed text/colors/paragraphs/art are retained, with conservative owned
pagination and read-only overflow access. Exact native page breaks/font styling
are not reproduced. E/Enter Take, arrows/A/D pages, background wheel, Escape,
mouse controls and a held opening-key guard share the ordinary menu input owner.
The carrying inventory's book has no Take button. Multiple copies use the
shared quantity picker (Ctrl one, Shift all, otherwise slider), with exact stack
count validation before the transfer. Nested modals retain the
pinned reference/session; stale/duplicate/failed results cannot close or take a
new reader. Registration/readiness and serial recover on current load.

Take delegates to the existing verified theft owner, using actual reader-target
admission, inherited container permissions and fresh owned detection. Merely
reading is never theft. Living-pocket access remains prohibited. No external
files, native records, balance/config or old-save migrations changed.

Scoped Lua reader/markup and ownership models plus typography, inventory marks,
smithing read callbacks and chest/confiscation consumers TESTED / PASS. Native
visual/read/skill/transfer/controller acceptance is UNTESTED.
[Theft contract](STEALTH.md#books-native-reading-owned-take-and-familiar-pages--2026-11-08).

## Spell-cost reduction book — 2026-11-07

DECIDED / IMPLEMENTED. The general `requiem_spell_cost_reduction` outcome uses
a plain open book, without a Magicka glyph, minus, arrow or secondary badge.
Replace only `sketch_spell_cost_reduction` in the existing reviewed SVG; retain
its neutral palette, identity and path. Bottles and active-effect views share
the same outcome artwork. School-specific cost modifiers keep their school
emblems. No mechanics, balance/config, locales or save-format change.

Scoped catalog syntax/model and deterministic build TESTED; large/24px preview
reviewed. Native visual acceptance UNTESTED.
[Verification](../KNOWN_ISSUES.md#spell-cost-reduction-book--2026-11-07).

## Potion effect colors — 2026-11-07

DECIDED / IMPLEMENTED. Bottle effect overlays use explicit outcome colors.
Health restoration, regeneration and maximum use
pink `ed91b2`; Fatigue's same three outcomes use lime green `b8d96b`; Magicka's use
light blue `78c5ec`. Ordinary venom, lingering venom and paralysis use the
original poisoned-weapon green. Five directly matched spell outcomes use the
actual corresponding spell's color. Skill-related boosts use yellow `f2d36b`:
lockpicking precision, pickpocket expertise, Block, melee damage, short-blade
damage and ranged damage. The existing native Fortify Skill bottle glyph also
uses yellow, without adding a recipe or effect. Fire, Frost and Shock resistance
use their elemental spells' exact pigments: `de6255`, `80c9ed` and `f2cf61`.
Magic resistance uses lilac `b69adf` (approved A1), and Poison resistance uses
turquoise `65c6ae` (approved B1), overriding its earlier Restoration blue.
Five other potion outcomes remain neutral. Do not infer a spell match from a
native school or similar purpose.
Each effect in a mixture keeps its own color; retain the bottle, approved glyph
silhouettes, order, transparency, compact spacing and status marks.

Extend the existing SVG builder with29 rankless PNG variants and `potionByIcon`
metadata, including their measured ink bounds. Only `potion_icon.forEffects`
selects these variants, covering all inventory/exchange/Favorites bottle rows,
cards/tooltips and available/selected/projected Alchemy bottles. Native aliases
resolve through their existing neutral glyph. Scroll/spell art, neutral active
effect resources and the HUD/adverse-row draw tint retain their own policies.
No effect/spell records, mechanics, balance, locales, registration or saved
state changes. The hues are an initial visual choice, not FINAL balance.

Poison's visible color is the neutral mask multiplied by `rgb(.54,.92,.40)`.
Keep that same base and tint
for both contexts: the builder's poison PNGs are byte-identical neutral masks,
and `potionTints='coating'` selects the original renderer tint. Avoid baking a
second green into the bottle texture. The weapon's mask/tint/layout stay exact.

The approved direct equivalents are:

| Potion outcome | Reference public spell | Pigment |
| --- | --- | --- |
| Water Breathing | requiem_alt_water_breathing | Alteration violet |
| Invisibility | requiem_illusion_invisibility | Illusion green |
| Cure Common Disease | requiem_rest_cure_common | Restoration blue |
| Cure Blight Disease | requiem_rest_cure_blight | Restoration blue |
| Cure Poison | requiem_rest_cure_poison | Restoration blue |

`tools/magic_icons/potions.lua` reads the real alchemy effect IDs and public
spell schools. The builder takes the reference artwork's actual tone, retaining
the bottle's existing rankless silhouette; `potionSpellSources` records the five
color links. Resist Poison now uses its explicit bottle pigment rather than
the spell-derived color. Existing resource/coating/skill/resistance overrides
take precedence. Similar-purpose
spells do not qualify: carry capacity is not Feather's Mobility Load, defensive
Spell Absorption is not Absorb Magicka's resource transfer, and lock precision
is not Knock. No extra spell, item effect or school is invented.

Latest Magic/Poison resistance update: three Lua syntax targets and four
consumer models TESTED, covering exact resistance pigments, all29 bounds,
five spell links, five neutral outcomes and retained resource/coating/skill
colors. Deterministic build passes; all870 retained prior icon/category assets
are unchanged, with two PNGs added and one obsolete spell-color badge removed.
Only bottle projection/source/bounds catalog tables change. Both resistance
glyphs are reviewed large/24px; native visual acceptance UNTESTED.
[Verification](../KNOWN_ISSUES.md#potion-effect-colors--2026-11-07).

## Keyboard constellation overview — 2026-11-07

DECIDED / IMPLEMENTED. In All Skills, physical WASD/arrows move a shared
mouse/keyboard miniature focus; its name turns gold without a tile background
or border. Opening without a retained focus selects the geometrically top-left
miniature immediately, including reopening. Horizontal movement stays in its row without wrapping; vertical movement selects the
nearest column in the next populated row, using the existing mini geometry.
E (including the shared polled hint) or Enter/numpad Enter opens that tree
through the existing guarded zoom. Focus alone creates no tree snapshot,
perk selection, detail document or purchase. Mouse clicking still opens directly.

Returning with Space or moving below a tree keeps its miniature focused;
closing resets that transient focus, and reopening selects the top-left tile.
Character/reward/transition/foreign-mode guards
remain. A held E from Open cannot buy a root after the transition. RU/EN has
one Open action. Ordinary navigation guidance shares the same single bottom
row with Open/Character/Close (or Learn/All Skills/Close in a tree), with no
second controls paragraph or duplicate Open instruction. The shared strip opts
into weighted, non-wrapping cells for Perks only; other menus retain their layout.
No registration, progression,
requirements/graph metadata, balance or save changes.

TESTED: actual geometry/preview, catalogue/owner, shared hint and optional
navigation models; Lua syntax. Native EN1600×1000 opening, immediate Return,
one-row controls and return focus PASS. Other scales, RU native rendering and
arbitrary remapped/gamepad input remain UNTESTED.
[Pending checks](../KNOWN_ISSUES.md#goodbye-keycap-and-overview-navigation--2026-11-07).

## Physical action hints across owned menus — 2026-11-06

DECIDED / IMPLEMENTED. Extend the existing strip to Perks/Character/level
rewards, Favorites/navigation, Alchemy/mixing/mode choice, Cooking, Smithing/
Smelting/Tempering/hub, Enchanting/Recharge/Disenchant, spell buying, teleport
destinations, probe choice, class/start spells/sign and quantity/confirmation.
Terminal commands move out of panels; structural lists, tabs, tools, sliders,
effect toggles and reward allocations stay. Scope is owned Lua presentation.

2026-11-07 explicit exception — DECIDED / IMPLEMENTED. The four-direction
Requiem UI navigation cross has no bottom Select/Close hints or footer inset;
center it in the full viewport. Keep mouse, direct WASD/arrows, Enter/numpad
Enter and Escape through its existing menu/player input owner. Its player poll
covers confirmation/dismissal as well as directions, without a hidden hint UI.
Other menus retain their strips. Two syntax targets and navigation/dismissal
models TESTED / PASS; native follow-up UNTESTED.

2026-11-07 IMPLEMENTED: the optional capable appearance editor also uses the
shared strip for E Continue and bottom orbit/zoom guidance; the ordinary native
editing fallback remains unchanged. [Companion contract](OPENMW_UI_EXTENSION.md#appearance-bottom-actions-and-steal-caption--2026-11-07).

User correction: a keycap means actual physical input without pointing at the
hint. Never invent Mouse Left for a click-only callback. `newMenu` extends the
existing hint owner with keyboard/polling edges; callbacks retain all eligibility,
transaction and mandatory-stage guards. Clicks are an additional route. An
unassigned action or row-only Favorite gesture has an ordinary unframed control.
Perk purchase uses menu-local E; it does not depend on native Activate routing.

| Surface | Physical actions |
| --- | --- |
| Perks | Overview WASD/arrows focus, E/Enter opens, F Character; tree E buys, Space All Skills; Escape Close/Back; rewards R Reset/E Confirm when complete. |
| Craft/services | E primary, R Alchemy Clear, Backspace Enchanting Back/Cancel, Escape Close. Enter structural selection stays. |
| Chargen | R Class Reset, E Continue/Finish, Backspace Back where allowed; Escape cannot bypass mandatory stages. |
| Favorites/navigation | Favorites E Use/Backspace Clear binding; free-key assignment stays. Navigation Enter selects. Escape closes. |
| Probe/dialogs | Enter selects probe, Escape cancels; quantity/confirmation retain E/Enter Confirm and Escape/Backspace Cancel. |

Reuse contextual keycaps/native text. An interactive Actions layer above
Windows/fullscreen shields keeps hints reachable; queue shared layer insertion
once before creation. Shared service/pair shells reserve full strip/margin/gap
for main, tools and modal bodies. Destroy on close/load, hide on foreign focus,
reject stale/disabled callbacks and latch opening/newly-introduced held keys.
One E cannot auto-confirm the next chargen or destructive Enchanting stage.
No perk requirements/edges, craft rules, balance/config, save schema/migration,
registration or external dependency changes. RU/EN adds Cancel/Clear binding.
40 Lua syntax targets and33 scoped models TESTED; chargen native-stage source
checks pass. Native visual/input acceptance UNTESTED.
[Verification](../KNOWN_ISSUES.md#physical-action-hints-across-owned-menus--2026-11-06).

## Screen-bottom inventory actions — 2026-11-06

DECIDED / IMPLEMENTED. Personal Inventory and Magic plus paired Trade,
container/corpse and pocket views omit the corner Close button and the item
action buttons beside/below the description. Show their actions as clickable
keycap-and-caption hints centered at the bottom of the screen. Reuse
`context_ui.keycap` and its existing frame; no broad backdrop. A separate
screen-level element stays at the screen edge while the panel moves/resizes.
Reserve its full height, bottom margin and8px gap from floating-window space;
the saved normalized position/size format stays unchanged. Descriptions use
the freed width. Tiny layers keep bounded native wrapping/scrolling rather
than shrinking every hint's text. Existing row/icon metrics remain relative
to the panel space left above the strip.

Show actual physical E for the primary action, R for Drop and H for Magic
Hide/Restore; Enter remains an alternative to E. Favorites reads the current
mod binding, including mouse/controller labels matching the settings renderer.
If a present assignment has no readable key name, show the exact localized
`SettingsMarkFavoriteName`, never a guessed F. Escape closes the view. Preserve
Favorite's existing priority on conflicts: advertise Enter if it occupies E,
or a real Backspace shortcut if it occupies R/H/Escape. Refresh hints when
the binding or conflict changes. Unassigned/row-only Favorite actions have no
keycap. Empty/read-only rows have no item actions.

The first exchange command also moves to the strip: R for Offer or
Take All. Price adjustment/Max controls stay with the quoted amount and retain
their perk/refusal gate. All hint clicks invoke the existing action owner and
quantity/modal path, preserve modifiers and reject stale/disabled callbacks.
Hide the strip during quantity/consent dialogs and foreign focus; destroy it
with its window and recreate on reopen. Other owned menus now use the
[same physical-action strip](#physical-action-hints-across-owned-menus--2026-11-06).
No new settings, native binding getter, gameplay,
balance/config, localization strings, engine dependency or save migration.

Scoped syntax and models TESTED; native visual/click/readability acceptance
UNTESTED. [Verification](../KNOWN_ISSUES.md#screen-bottom-inventory-actions--2026-11-06).

2026-11-07 — DECIDED / IMPLEMENTED. Replace Ctrl+Space everywhere it was a
menu command with plain R: Offer in Trade and Take All in container/corpse
views. Update physical dispatch, GUI-consumed key polling and RU/EN captions.
Modified R does not trigger these global commands. Keep held-opening and
once-per-press guards, quantity/consent owners and personal Inventory R Drop.
Two syntax checks and five focused models TESTED; native input replay UNTESTED.

2026-11-08 chest theft captions — DECIDED / IMPLEMENTED. In container/corpse
views, primary Take uses «Украсть» / Steal for a row whose existing source
`theftRisk` is true, otherwise «Взять» / Take. The bulk command uses «Украсть всё» /
Steal all for a protected source, otherwise «Взять всё» / Take all. Reuse shared
ownership, faction rank, quest release and corpse/evidence rules. Player-to-chest
Store is unchanged. Keep the bulk caption stable while a pending transfer
disables it. E/R, quantities and owned detection remain unchanged. Two focused
models and two changed Lua syntax targets PASS; native appearance UNTESTED.

## Numeric active-effect consequences — 2026-11-08

DECIDED / IMPLEMENTED / scoped models TESTED / native appearance UNTESTED.
Active Effects details replace bare strength text with short prose and explicit
signed flat/percent/per-second values for recognized native effects and the
data-defined pure-bonus catalogue, including maintained aliases. Use current
source magnitude, never the originating spell's unmitigated record. Preserve
source identity, timers, service-effect admission and unknown mod formatting.
Re-use concise explanations and registered pure-effect descriptions; do not
assign invented units to unknown effects or numerical strength to permissions.

Custom Blind displays the miss chance and screen darkening that this source
would cause alone. Derive both from the same central configs as Avoidance and
the Player veil; state the combined miss cap. Blind100 currently means75%
isolated weapon misses at the75% cap and60% darkening, not100% misses or a fully
black screen. Explicit source-only wording prevents summing nonlinear veil/
Avoidance projections as though they were additive. Blur/absorption also show
their combined caps. Ordinary resistances retain source contribution plus
ordinary cap; MR's separate elemental layer is not counted as an elemental
bonus. Health regeneration shows percent of maximum Health/s before penalties;
conditional blocking/aura and strongest slow effects keep their conditions.

Accepted scripted snapshots now carry their already-resolved power/DPS.
Display effective Blind/Sound/Charm, control level limits, Nightmare damage,
Burning Health DPS and Jolt Health/Magicka DPS. Boolean Silence/Courage/Freeze/
reaction markers do not become strength1. Incoming Burning/Jolt values already
include the victim's protections at application/refresh; the existing stored
DoT is not recalculated when later equipment/resistance changes. Outgoing Cloak
values retain their explicit before-target-defenses label.

No gameplay, resistance policy, source/XP/crime clock, balance, registration or
save-schema change. The worn boots' nonharmful custom Blind carrier remains
independent of MR; its adverse UI color is presentation-only. Hostile spell
Blind retains the owner's single MR resolution.
[Verification](../KNOWN_ISSUES.md#numeric-active-effect-consequences--2026-11-08).

## Short active-effect explanations — 2026-11-08

DECIDED / IMPLEMENTED / scoped models TESTED / native appearance UNTESTED.
Magic's Active Effects detail card adds a short functional explanation after
the existing magnitude and source information. Prefer wearer-facing outcome
text over spell preparation, perk and cost instructions. Cover native adverse
effects, common resource/resistance/movement bonuses, owned item bonuses and
confirmed scripted statuses through the existing `magic_effect_presentation`.
Reuse concise authored RU/EN descriptions where applicable; maintained pure-buff
aliases share their underlying effect's explanation. Unknown effects retain
their existing formatter/record description without inferred mechanics.

The three exact Requiem Cloak selectors replace their transport magnitude
(`1`) with their actual aura behavior and defensive resistance. Native Shield
templates do not inherit Cloak semantics. Silence explains the ordinary-spell
restriction and scroll/enchanted-item exemption; Sound describes slower
preparation, not a spell-failure chance. Scripted control/elemental statuses
append their short explanation to the existing source name. Preserve meaningful
values, source separation, private-carrier replacement, hidden adjustments,
timers, sorting, icons and adverse tint. No gameplay, balance, registration,
engine, dependency or save-schema change; the HUD continues using only the
existing shared icon/tint policy.

2026-11-08 numeric Cloak refinement: show outgoing Health DPS, Frost Fatigue
DPS or Shock Magicka DPS and this exact native source's defensive resistance
on separate RU/EN lines. The existing Cloak owner exposes a read-only
`getActiveDetails(spellId, activeSpellId)`; emission and presentation share its
live payload calculation. Retain empowerment, live elemental perks/equipment
and committed scroll virtual-skill identity. Fire includes conditional Burning
DPS and duration when unlocked. Damage is labeled before the target's defenses.
Display up to two decimals without trailing zeros. Do not infer amounts from
selector magnitude, actor-wide resistance or an unowned aggregate; without the
matching active owner/source retain the short prose. No state/timer/payment
writes, new saved fields or combat-rule changes.

[Numeric verification](../KNOWN_ISSUES.md#live-cloak-numbers-in-active-effects--2026-11-08).

[Verification](../KNOWN_ISSUES.md#short-active-effect-explanations--2026-11-08).

## Adverse active-effect rows — 2026-11-06

DECIDED / IMPLEMENTED. In Magic's Active Effects tab, tint an adverse effect's
icon and every row cell (name, remaining time and source) with the HUD's existing
light Health red `bf5542`. Preserve this tint on hover/selection; keep the
existing selection background. Beneficial rows retain their ordinary colors.
Apply the policy to timed instances, direct modifiers, permanent effects and
scripted statuses already admitted by the existing collector. Sorting, filtering,
lifetimes and the separate detail card keep their existing behavior.

Extract the optional HUD's existing outcome classification into core
`magic_effect_presentation`; both views share its native harmful fallback,
Requiem inert-carrier/alias overrides, scripted-status policy and red pigment.
The shared table supports a row tint for its base icon and all text cells and
includes it in the refresh signature. No duplicate classification, texture
rewrite, gameplay flag, balance/config, localization, registration, engine
dependency or save-schema change. This works without the optional HUD enabled.

Seven Lua syntax targets and seven scoped consumer models TESTED; native
visual acceptance UNTESTED.
[Verification](../KNOWN_ISSUES.md#adverse-active-effect-rows--2026-11-06).

## Larger inventory rows — 2026-11-06

DECIDED / IMPLEMENTED. Personal Inventory, all Magic tabs and both panes of
Trade, container/corpse loot and pickpocketing use one row profile from
`loadout_table.inventoryMetrics`. Normal rows are40px with32px item icons and
16px text; compact rows are30px with24px icons and13px text. This replaces
personal30px/exchange28px rows and the24px icon cap (19px in compact rows).
Names, highlights, equipped stripes and potion/coating overlays follow the
larger row/icon geometry. Existing independent status badges retain their size.

The actual Inventory and Magic owners opt into these metrics; the exchange renderer
uses the same profile for both sides. The common renderer accepts an icon-size
option while keeping its previous default for other table consumers.
Recalculate visible-row count, scrolling and keyboard selection from the new
height. Retain shared category/column/transfer behavior and selected-item cards.
Single-panel layouts below the300x220 logical minimum retain their dense rows
while scaling, keeping lower action targets/totals usable. Paired inventories
retain their existing small-layout scale and the larger compact profile.

Scoped model checks TESTED; native visual/readability acceptance UNTESTED.
No new settings/localization, balance, registration or save-schema changes.
[Verification](../KNOWN_ISSUES.md#larger-inventory-rows--2026-11-06).

DECIDED / IMPLEMENTED follow-up: keep Type at176px to address the long RU
names in screenshot155. At the user's request, remove Stack weight and
Value/weight from every inventory category, including both exchange panes.
Retain unit Weight and Value, with Damage for weapons and Armor for apparel.
The freed width goes to Name through the existing column layout. Keep the
larger row/font/icon sizes, full localized captions and narrow-column paging.
Type in mixed Magic lists retains the shared width. Changed Lua syntax and
five scoped consumer models TESTED; post-fix native readability UNTESTED.

## Colored scroll inventory icons — 2026-11-06

DECIDED / IMPLEMENTED. Retain the ordinary inventory scroll as the background
and place the matching approved colored spell glyph in front for all216 BOOK identities:
88 canonical profiles, 124 original-ID aliases and four retained native
movement scrolls. Use the common spell artwork, including school/element
pigment and existing rank marks. The seven fixed Mage Armor tiers instead
share the colored rankless Mage Armor shield: their common Mage Armor I
executor does not describe the fixed tier. Aliases use the exact canonical
picture, including those previously mapped to ordinary native Shield art.

DECIDED / IMPLEMENTED follow-up: Requiem inventory/exchange rows, Magic Items,
Favorites, selected cards and item tooltips use the same `potion_icon` overlay
as bottles. Keep parchment as the base and the colored glyph as a separate
image at x=0.58 of the base size, y=base minus glyph size; the glyph is at most
0.625 of the base. A32px base gives an18.56px start and20px glyph, extending
6.56px past the base. Narrow layouts use the existing width clamp. Reserve one
slot for a scroll rather than the three-slot bottle alignment, and keep the
name after the returned art width.

The common builder emits `icons/Requiem/scroll_base.png` and the generated
216-entry `scrollGlyphs` lookup, reusing the existing colored sources. Split
only a recognized scroll's actual Requiem BOOK composite; unconverted/foreign
winning icons retain their own presentation. The base is the original icon
shared by all129 audited native magical BOOKs, enlarged exactly as before.

The85 precomposed square icons remain the native-inventory fallback, with the
preceding trimmed76px corner glyph,1px right/3px bottom inset and dark edge.
The existing LOAD owner still assigns those BOOK icons after preflight.
Divine/Almsivi Intervention, Mark and Recall use their approved colored native
effect artwork and retain native casting. All 216 have suitable existing art
(85 existing composites plus the shared base); no missing-art exception remains.

The earlier BOOK-icon preservation rule is superseded. Models, IDs, names,
text/selector rules, enchantment data, balance, casting, skill25 and current-save
ownership retain their existing authorities. Shared active-effect textures and
HUD rules are independent. Scoped checks TESTED; native visual review UNTESTED.
[Verification](../KNOWN_ISSUES.md#colored-scroll-inventory-icons--2026-11-06).

## Beneficial-first HUD effects — 2026-11-06

DECIDED / IMPLEMENTED. The optional HUD keeps one continuous upper-right list:
beneficial rows first, adverse rows below, with no separator or extra gap at
the boundary. Within each category, sort by remaining seconds descending:
soon-expiring rows are lower. A grouped row uses its earliest source deadline;
held-only rows have no deadline and follow all timed beneficial rows, before
adverse effects. A timed and held source of the same outcome use separate rows
so the held icon always reaches this beneficial tail. Sources within each timed
row also sort by remaining seconds descending (longer at right, shorter at
left). Equal times use existing type/source IDs for deterministic ties.
Recollection after refresh/expiry updates the ordering. Countdown fill still
uses the fraction of original duration, independently of the sort key.

Beneficial icons retain their neutral artwork and gold countdowns. Adverse
icons receive the same existing light Health red tint as their countdown
fills. The Active Effects table now shares this draw-time tint for adverse
icons and text; spell-selection icons, shared textures and item/potion effect
badges retain their existing palette. Held self channels remain beneficial
icons without countdown bars.

Classify each outcome rather than its spell/potion/caster: a mixed source may
contribute to both portions. Use native `MagicEffect.harmful` for ordinary and
unknown add-on effects, plus presentation-only overrides for inert Requiem
carriers. Pure bonus metadata and aliases identify bonuses; the five worn
penalties, slows, poison/paralysis and accepted adverse elemental/Illusion
statuses identify drawbacks. Do not change gameplay hostility/resistance flags.
Target Light follows the ordinary beneficial Light outcome. Permanent/hidden
effect filtering, overflow handling, timing and gameplay remain with their
existing owners. Both views use the shared core presentation policy; no engine
patch, localization or save-state changes.

Scoped collector/widget checks TESTED; native visual review UNTESTED.
[Verification](../KNOWN_ISSUES.md#beneficial-first-hud-effects--2026-11-06).

## Miscellaneous effect icon family — 2026-11-05

DECIDED / IMPLEMENTED. Apply the approved miscellaneous-effect review:
60 redrawn outcomes and 13 retained resource/Jump/school emblems. The former
71 review cards now cover 73 distinct outcomes: heavy armor versus unarmored
protection and combat versus ordinary-movement Fatigue economy have separate
drawings. These are existing effect identities, not new mechanics or records.

Use large unframed secondary glyphs with transparent separation. Impact bursts
identify damage bonuses, motion strokes speed, weapons piercing a shield armor
penetration, hourglasses slowing/duration, and the shared Magicka/Fatigue glyphs
with a downward arrow resource economy. Armor types, blocking restoration,
auras, movement, crafting/social bonuses, poison potency/charges and intoxication
use the approved silhouettes. Summon modifiers reuse the approved Oblivion gate
and Daedric/undead portraits. Active effects retain the common neutral palette.

Extend the existing reviewed SVG/catalogue and builder; all consumers keep the
common resolver. Equivalent native Drain Magicka, Swift Swim and Chameleon
aliases receive their matching approved outcome, retaining their existing VFS
paths and selection pigments. Blocking Health absorption has a separate shield
drawing; ordinary Absorb Health keeps its earlier artwork. Preserve public
spell artwork, rank marks, palettes, effect IDs/schools, balance, localization,
save schemas and third-party assets.

Resource/consumer checks TESTED; native visual review UNTESTED.
[Verification](../KNOWN_ISSUES.md#miscellaneous-effect-icon-family--2026-11-05).

## Shared introductions in corpse and pocket headings — 2026-11-05

DECIDED / IMPLEMENTED. The two-table corpse search and pickpocket headings use
the existing RequiemActorIdentity.name, just like the world card and enemy HUD.
An unknown personal-name NPC remains the localized race, including after death;
searching or stealing never introduces that reference. Actual prior dialogue
retains the name after death. Reviewed generic role titles and creature/container
names retain the existing shared policy. No extra introduction state or native
record mutation. Both ordinary and patched OpenMW use these core-owned tables.

TESTED: actual identity owner composed with the chest and pocket controllers,
RU/EN race headings, known/unknown corpses, roles, creature/container names and
current-save/reference isolation. Native post-fix visual review is UNTESTED.
[Reported screenshots and pending check](../KNOWN_ISSUES.md#npc-name-leak-in-loot-headings--2026-11-05).

## Dialogue Goodbye footer — 2026-11-07

2026-11-08 second screenshot/color correction — FIX IMPLEMENTED. The first
layout correction made the frame visible, but its key remained invisible/dark.
Unlike skin properties, layout Colour/TextColour do not resolve fontcolour tags:
the installed MyGUI3.4.3 parser returns RGBA0/0/0/0 for the raw macro. Generate
explicit shared nativeTheme.selectedTextColor RGB for the frame and Esc label.
The actual installed parse/stream paths TESTED those generated values as opaque;
the old macro now fails the focused regression. No geometry, handler or palette
change. Corrected full native visual/input replay remains UNTESTED.

The first-stage correction and underlying native-button contract follow.

2026-11-08 screenshot correction — FIX IMPLEMENTED. The native game showed the
caption but no Escape decoration. In the actual MyGUI3.4.3 runtime, ResourceSkin
Child Property entries are stored as user strings, not applied as widget
properties ([upstream implementation](https://github.com/MyGUI/mygui/blob/MyGUI3.4.3/MyGUIEngine/src/MyGUI_Widget.cpp#L218-L234)). Thus the old ImageTexture,
Caption and NeedMouse/NeedKey settings did not initialize the intended visuals
or passive input behavior; the previous XML-only test missed that ABI distinction.

Keep the same native ByeButton and its unfilled caption skin; move the frame
and key label into explicit layout Widget children, where properties are applied.
Use the shared readable Esc label rather than Escape (key width36 at existing
24px height,16px text and8px gap). Localized native sGoodbye, click/Escape,
focus/selected/disabled states, forced-choice restrictions, footer placement and
window drag/resize retain their existing owners. No Lua close shim or engine
patch. Only two of92 generated theme outputs change; no balance/config, locale,
registration or save changes.

TESTED: regression rejects the previous skin-child form; deterministic generation,
resource/widget/input-declaration/package contracts and five-size geometry PASS.
Native corrected visual/click/forced-choice/font acceptance remains UNTESTED;
full restart is required to reload MyGUI resources.
[Pending check](../KNOWN_ISSUES.md#goodbye-keycap-and-overview-navigation--2026-11-07).

DECIDED / IMPLEMENTED. In the existing optional Requiem UI native theme,
the original localized ByeButton sits centered below both dialogue panels as
an independent bottom action row. The two surfaces end above it; the topic
viewport keeps its usable height and the history panel keeps its 220px height.
Native Goodbye, topic/service/history, choice/forced-dialogue rules, focus,
dragging, resizing and caption ownership are retained. No Lua close substitute,
new native API, engine rebuild, third-party edit or dependency for Engine UI.
The core fallback layout remains unchanged; the footer belongs to Requiem UI.

Screenshot follow-up — 2026-11-07 DECIDED / IMPLEMENTED: use a dedicated
RequiemUI_GoodbyeAction skin on that same native button. Draw Escape in the
shared interaction_key_frame.png beside a light, shadowed Goodbye caption,
without a surrounding button frame or fill. Reuse contextPrompt key size24,
key text16 and gap8; native dialogue action width230/text16 match the existing
menu hint composition. Decorations are mouse/key transparent; the original
Button, localized caption, focus/selected state and Goodbye handlers remain.
Theme contracts/package resources and five-size geometry TESTED. Native visual,
click/Escape, gamepad and forced-choice acceptance remain UNTESTED.

The existing theme generator owns placement. Central
`nativeTheme.dialogue.actionHeight = 28` replaces its old hardcoded button height;
`padding = 12` supplies
the gap. TESTED: native-theme resource/widget/skin/package contracts, generation
parity and five viewport sizes. Native mouse/keyboard/font-scale acceptance is
UNTESTED. [Pending checks](../KNOWN_ISSUES.md#world-card-actions-and-dialogue-footer--2026-11-07).

## Mage Armor plain shield — 2026-11-05

DECIDED / IMPLEMENTED. Mage Armor I/II/III use a large plain shield with no
lower-right threat glyph, replacing the earlier breastplate. Their one/three/
five rank diamonds and Alteration pigment are retained. Custom effect and scroll
aliases use its rankless neutral form. The `protectionShield` SVG definition
is shared with named protections, which keep their existing threat overlays.
Only the five Mage Armor PNGs and their ink bounds change; all mappings and
gameplay remain intact.
[Verification](../KNOWN_ISSUES.md#mage-armor-plain-shield--2026-11-05).

## Named protection and cure icon rules — 2026-11-05

DECIDED / IMPLEMENTED. Resistance or protection against a named threat
uses a large shield as its primary silhouette, with a large glyph of that
threat overlapping the lower-right corner. Apply the same composition across
schools and sources; retain spell palettes/rank marks and neutral effect art.

Normal resistances, elemental-shield aliases and independent less-damage
layers share their threat's artwork while keeping separate effect identities
and rows. The combined elemental reduction uses all three elemental glyphs;
impact resistance uses armor, existing Corprus resistance uses its bone and
fall-damage protection uses the existing Slowfall motif. The latter remains
visually distinct from Slowfall itself.
Ward/Mirror, Mage Armor and ordinary armor-rating Shield keep their own motifs.

DECIDED / IMPLEMENTED. Cure Common Disease, Cure Blight Disease and Cure Poison
use the approved dissolving mushroom/skull/venom-drop motif for Self and that
motif above exactly one palm for Touch. Plus signs and nested hands are removed.
Existing native Cure Corprus and Cure Paralysis reuse the same composition with
their bone/scorpion glyphs. The shared catalogue and artwork builder apply the
rule across spell, item, scroll, potion and native aliases. Palettes, rank marks,
effect payloads, balance and save schemas are unchanged.
[Status](../KNOWN_ISSUES.md#named-protection-and-cure-icon-rules--2026-11-05).

## Approved Alteration icon family — 2026-11-05

DECIDED / IMPLEMENTED. Levitation uses the approved paired wings and Feather
a single quill. Mage Armor I/II/III now use the plain large shield described
above, with their existing one/three/five rank diamonds and no corner badge.
Light uses approved sun A; Light on Target reuses the exact same sun with its
flight trail. Both Light spells retain two rank diamonds and have no range
arrow. The reviewed SVG definitions share one `lightSun` drawing.

The common catalogue supplies the matching neutral rankless outcomes to HUD,
active effects and item badges, including native Light, Levitation, Feather,
Mage Armor and existing source aliases. Native selection palettes remain
intact. Generic `sun`, `armor` and `wing` artwork remains available to unrelated
motifs; Destruction and Restoration artwork is unchanged. Only presentation
changes: no school, effect payload, balance, targeting or save-schema changes.
[Verification](../KNOWN_ISSUES.md#approved-alteration-icon-family--2026-11-05).

## Illusion hearing icons and arrowless targets — 2026-11-05

DECIDED / IMPLEMENTED. Muffle uses approved A1: a boot overlapped by a feather
with a transparent separating gap. Sound uses approved B2: a ringing bell with
sound waves, without the former diamond badge or range arrow. Both drawings
serve their existing spell, effect and source aliases through the shared
catalogue; active effects use the same rankless neutral motif.

The targeted Calm, Fear, Frenzy and Sleep icons drop their range arrows and
enlarge the existing main silhouette to fill the field. Touch hands, mass
compositions, green Illusion pigment and all spell-rank diamonds are retained.
This revision concerns Illusion artwork only; effect records, targeting,
costs, durations and gameplay keep their existing owners.
[Verification](../KNOWN_ISSUES.md#illusion-hearing-icons-and-arrowless-targets--2026-11-05).

## Enchantment icons on items, in the picker and on the player — 2026-11-13

DECIDED / IMPLEMENTED. Absorb Fatigue uses two chevrons with the same return arrow as Absorb Magicka and Health. Damage splits the affected resource symbol. Weakness to Magicka uses a broken shield with waves. Temporary maximum Fatigue loss uses chevrons with a minus, and Stunted Magicka uses waves with a slash.

A staff enchantment uses the school-colored artwork of the spell it delivers without rank diamonds. The crafting picker, player commissions and native item effects share its marker. Active Sleep uses the target or mass crescent and Courage uses its own rankless spell silhouette. Real paralysis retains the scorpion. Inert equipment descriptions are visible on the item card and are filtered by their registered identities when OpenMW exposes them as active entries.

[Gallery](../audits/enchantment_icons/gallery.html) · [OpenMW verification](../KNOWN_ISSUES.md#enchantment-icon-review--2026-11-13).

## Magicka waves and Fatigue chevrons — 2026-11-05

DECIDED / IMPLEMENTED. The approved resource family uses two wavy bands for
Magicka and two right-facing chevrons for Fatigue. These replace the former
four-point star and runner in restoration, regeneration and maximum-resource
icons. Absorb Magicka uses the same waves with its existing curved arrow.
The enlarged upward-arrow and plus compositions, palettes, spell ranks and
neutral rankless active-effect treatment remain unchanged. The shared catalogue
also supplies these motifs to potion effect badges and stock texture aliases.

The own vector drawings share `magickaResource` and `fatigueResource` in the
reviewed SVG definitions. Only artwork changes; records, mappings and gameplay
remain intact. [Verification](../KNOWN_ISSUES.md#magicka-waves-and-fatigue-chevrons--2026-11-05).

## Absorb Magicka resource glyph — 2026-11-05

DECIDED / IMPLEMENTED. Absorb Magicka uses the approved paired Magicka waves
with its existing curved absorption arrow. The spell retains
Mysticism pigment and four rank diamonds; native/item aliases and neutral
effects reuse its rankless version. Magnus's absorption selector shares the
same absorption artwork. Restore, regeneration, maximum Magicka and absorption
reference one `magickaResource` SVG definition, updated with the approved
resource family above. No effect, school or gameplay changes.
[Verification](../KNOWN_ISSUES.md#absorb-magicka-resource-glyph--2026-11-05).

## Telekinesis icon — 2026-11-05

DECIDED / IMPLEMENTED. Telekinesis uses the selected side-view open palm
with a floating cube and a short suspension line above the hand. The shared
reviewed drawing replaces the hand/spiral composition for the public spell,
native effect and existing enchanted-item aliases. The spell retains its
Mysticism pigment and two rank diamonds; existing item palette assignments
remain intact. Active effects use the same rankless neutral artwork.
Only artwork changes; physics, targets and casting retain their existing owners.
[Verification](../KNOWN_ISSUES.md#telekinesis-icon--2026-11-05).

## Ward and Mirror icon family — 2026-11-05

DECIDED / IMPLEMENTED. Ward I and II use the selected shield outline with
a hollow diamond. Shalidor's Mirror reuses that shield and adds an impact
spark, a short dashed incoming trail and a solid outgoing magical projectile.
The shared shield drawing lives in the reviewed SVG definitions. Both motifs
use the approved square framing and Mysticism pigment; Ward I/II/Mirror
retain one/three/five rank diamonds. Effect, held-channel and item aliases
reuse the rankless neutral artwork through the existing catalogue.
Only the Mysticism Ward/Mirror motifs change; generic shield artwork and
all protection, power, reflection and casting mechanics keep their owners.
[Verification](../KNOWN_ISSUES.md#ward-and-mirror-icon-family--2026-11-05).

## Intervention emblems — 2026-11-05

DECIDED / IMPLEMENTED. Almsivi Intervention uses the supplied geometric
four-segment palm with straight fingers, surrounded by three triangular
corner fragments. Divine Intervention uses the intact Imperial dragon with
the diamond above its head. Both retain Mysticism's rose pigment and three
rank diamonds. The approved tall framing is shared by the spell, native
texture aliases and neutral rankless effect artwork. Teleportation spells
have no common overlay badge. This change affects only the two intervention
motifs; their destinations, costs and gameplay remain under the existing owners.
[Verification](../KNOWN_ISSUES.md#intervention-emblems--2026-11-05).

## Detection icon family — 2026-11-04

DECIDED / IMPLEMENTED. All eleven detection spells use the approved common
eye outline with the detected category replacing the pupil: ingredients,
keys, containers, ore, enchantments, Daedra, life, constructs, undead,
objects and presence. The complete eye replaces the former corner badges
and unrelated standalone layouts. Spell art retains Mysticism's rose
pigment and rank diamonds. Held/active effects use neutral rankless copies.
Native detection aliases, scrolls, selectors and enchanted-item markers
resolve to the same category artwork through the existing catalogue.
Only presentation changed; detection categories and mechanics are intact.
[Verification](../KNOWN_ISSUES.md#detection-icon-family--2026-11-04).

## Creature summon icons — 2026-11-04

DECIDED / IMPLEMENTED. All 18 implemented creature summons share the
reviewed Oblivion gate background used by bound equipment. The recognizable
portrait sits at the lower right, with a transparent gap and the same
opaque pigment as the gate. Both Daedra and undead use the shared layout.
Ranked spells and rankless item/scroll/effect aliases reuse the same art;
active effects remain neutral.
[Verification](../KNOWN_ISSUES.md#creature-summon-icons--2026-11-04).

## Summoned equipment icons — 2026-11-04

DECIDED / IMPLEMENTED. Bound weapon, armor and shield artwork shares the
Oblivion gate emblem behind the item. Both layers have the same color and
opacity; a narrow transparent gap separates their silhouettes. The item is
offset to the lower right. The shared layout covers 12 weapon shapes and
two armor/shield shapes from the 14 implemented equipment-summoning spells.
Native boots, gloves and helm icons retain their previous artwork.

Catalog subjects ending in _summoned use one common composition in the
existing icon builder. Its gate drawing lives in reviewed.svg. Public spells
retain their rank diamonds and Conjuration pigment. Effects and scroll/item
aliases use the same item/gate geometry, with rankless neutral active art.
[Verification](../KNOWN_ISSUES.md#summoned-equipment-icons--2026-11-04).

## NPC role labels before introduction — 2026-11-04

DECIDED / IMPLEMENTED. RequiemActorIdentity preserves exact reviewed native
role labels before dialogue: Guard/Ordinator, house/royal/company/Skaal guards
and other unnamed official roles. RU names reviewed against the three official
masters; EN aliases cover the same categories. TES3 exposes no named/unnamed
flag. Do not classify by class/faction/respawn or repeated names: those include
named captains and alternate quest records. Personal names still require actual
Dialogue with the individual reference. Current-save introductions are unchanged.
Unknown mod-specific titles retain the normal policy until reviewed. Metadata
lives beside the existing shared identity owner, affects only display and is
read by both optional world cards and enemy Health captions. No NPC record edit.

TESTED: actual identity-owner model, world-card and enemy-HUD consumer models;
15 real official NPC records (10 role-labelled records and5 named controls),
including Falx Carius and named guard variants. Native post-change replay is
UNTESTED. Discovery banners now show only a silent exterior name; see the
[updated companion contract](OPENMW_UI_EXTENSION.md#silent-exterior-location-titles--2026-11-04).

## Command Daedra symbol — 2026-11-04

DECIDED / IMPLEMENTED. Command Daedra uses the selected concept 1, a horned
daedric face crossed by two joined chain links. A transparent gap separates
the chain from the face at small sizes. The spell uses the Conjuration
palette and three rank diamonds; its effect uses the neutral rankless art.
[Verification](../KNOWN_ISSUES.md#command-daedra-symbol--2026-11-04).

## Furniture resource visibility and controls — 2026-11-07

DECIDED / IMPLEMENTED. Screenshot170 shows the old bed message over the Health
meter. During an admitted player bed/chair scene, including entry and rising,
the optional Requiem HUD hides Health/Magicka/Fatigue and their ammunition/magic
selection captions. Read RequiemBed.isUsingBed and the existing
RequiemChair.isUsingChair; scene completion/refusal restores current values
immediately, without waiting for the ordinary sample interval. Do not change
stats, the compass/effects, native HUD visibility or camera/control ownership.

The core furniture owners replace their one-time control messages with the
shared bottom keycap strip on native non-picking Notification. Show sleeping
hours, get up and orbit guidance only in confirmed bed resting; seated chairs
show waiting hours, get up and orbit. The get-up keycap includes the localized
Activate action name and explicit physical WASD. Hide during transition, menus, pause, hidden HUD,
load/inactivity and finish; recreate from the current pose after restoration.
Cache unchanged logical dimensions. Core tips also work without the HUD addon.

Use localized Wait/Activate control names: stock Lua does not expose their
rebound native key labels. Never guess E/T. The Nov8 user-requested physical
WASD route and rebound native movement actions use the same furniture owners
and shared furniture_input helper; menu/pause/restore guards prevent accidental
rising. Native Wait/Activate actions retain their bindings. Getting up invalidates
pending hours admission. Mouse/right-stick orbit remains with furniture_camera. RU/EN maintained. No
new registered owner, config, saved state, engine or dependency-file changes.

2026-11-08:11 Lua syntax targets and11 focused models TESTED / PASS: actual
chair/bed input, property admission/cancel, sleep compensation, shared RU/EN
strip at1280/640/320 logical widths, cleanup/cache, resource/caption restore,
reservations and schedule consumers. Native appearance/input/recovery after
restart UNTESTED. [Current acceptance](../KNOWN_ISSUES.md#furniture-waiting-movement-exit-and-sleep-recovery--2026-11-08).
[Checks](../DEVELOPMENT.md#sleep-furniture-and-npc-wake-checks--2026-11-04),
[acceptance](../KNOWN_ISSUES.md#furniture-hud-and-bottom-controls--2026-11-07).

## Furniture labels — 2026-11-04

DECIDED / IMPLEMENTED. The optional world card places Sit down or Lie down
above the name of the object under the reticle. A blocked chair displays its
name alone. [Engine UI details](OPENMW_UI_EXTENSION.md#seat-and-bed-world-cards--2026-11-04).

## First-visit banners and world-card verbs — 2026-11-03

DECIDED / IMPLEMENTED in the optional Engine UI companion. Signs do not invent
Use. Locked containers/closed doors read Pick lock (Key required for explicit
key-only locks). Sun’s Dusk Activate verbs appear above the target title;
additional F/R stay below. First visits to interiors/named exterior locations
show a top-center gold heading, large translated name and subdued native sound.
Visit state survives current-save reload; intro visits are silent and unnamed
exterior grids do not announce. Native RU banner appearance observed; other
acceptance is in the [contract/status](OPENMW_UI_EXTENSION.md#world-actions-and-first-visit-banners--2026-11-03).

## Banish Daedra symbol — 2026-11-03

DECIDED / IMPLEMENTED. Banish Daedra uses a horned daedric face whose
right side dissolves into separate shards. The user selected non-arrow
concept 2 on 2026-11-04. The public spell retains the Conjuration palette
and three rank diamonds. Its effect and weapon aliases share the neutral
rankless version.
[Verification](../KNOWN_ISSUES.md#banish-daedra-symbol--2026-11-03).

## Frost and poison symbols — 2026-11-03

DECIDED / IMPLEMENTED. Freeze and generic Frost Damage use a six-armed
snowflake. The same base glyph appears in frost resistance, weakness, shield
and damage-reduction symbols. Individual frost spell illustrations retain
their own silhouettes. Generic Poison uses the existing venom-drop drawing
shared with short-damage bottled poison and the coated-weapon marker. Lingering bottled poison uses the same split drop with a smaller hourglass overlapping its lower-right edge.
Paralysis uses one scorpion silhouette for bottled poison and magical paralysis, including their active effects.
The shock-resistant Bound Armor item selector shares its icon with Resist Shock.
Active effects stay neutral; the weapon overlay keeps its green tint.
[Verification](../KNOWN_ISSUES.md#frost-and-poison-symbols--2026-11-03).

## Incoming timed magic on the player — 2026-11-03

DECIDED / IMPLEMENTED. Magic’s Active Effects tab and the optional HUD read timed scripted outcomes from the affected player alongside native spell instances. Burning shares one refreshable entry. Lightning Jolt has one timer per caster. Freeze and Shock reaction use the actual control hold, excluding the subsequent cooldown. An attached Light on Target uses the global lamp’s expiry after its Ward result passes. Independent marks retain their identities through current-save load. Confirmed Illusion control uses its owner’s timer in place of the private native spell row, including shortened Silence and dispellable player control markers. Sources without a lasting effect do not create a timer. [Verification](../KNOWN_ISSUES.md#incoming-timed-magic--2026-11-03).

## School emblem review — 2026-11-03

DECIDED / IMPLEMENTED. A school's menu tab, fallback emblem and effects that
modify that school share one silhouette from `tools/magic_icons/schools.svg`.
The approved set uses a split bare/leafy tree for Alteration, a daedric oval
and curl for Conjuration, a flaming hand for Destruction, three triangular
spirals for Illusion and a spread-winged bird for Restoration. Mysticism uses
the initial Oblivion-inspired two-level emblem: an eye below a ring with
short wavy rays, connected by a vertical stem.

The common artwork builder emits white 32px tab DDS files for the existing
gray/gold state tint, school-colored 128px fallback emblems and neutral
rankless versions for the six school cost-reduction effects. These effects
use the base emblem alone. The ordinary potion catalogue currently has one
general spell-cost reduction; that effect keeps its general symbol.
[Verification](../KNOWN_ISSUES.md#shared-school-emblems--2026-11-03).

## Base resource symbols — 2026-11-03

DECIDED / IMPLEMENTED (appearance updated 2026-11-05). Health uses a heart,
Magicka two wavy bands, and Fatigue two right-facing chevrons. Each resource has three
effect compositions, for nine icons in total:

| Effect | Composition |
| --- | --- |
| Restore the current resource | Base symbol alone, without an additional sign |
| Increase regeneration | Base symbol with an upward arrow |
| Increase the maximum resource | Base symbol with a plus sign |

The enlarged arrow and plus overlap the lower-right edge of the base symbol
with a transparent separating gap. The shared vector catalogue supplies 128px
school-colored spell artwork and neutral rankless effect artwork, including
HUD and potion overlays. Native Restore effects use the plain symbol even when
their payload lasts several seconds. Dedicated percentage-regeneration effects
use the arrow. Native Fortify aliases and Transmute Muscles' maximum-Health
bonus use the plus. Heal Self spell tiers retain their rank marks.
[Verification](../KNOWN_ISSUES.md#resource-effect-symbols--2026-11-03).

## Experimental magic icons — 2026-11-02

DECIDED / IMPLEMENTED. Spell and effect artwork uses larger 128×128 school-colored silhouettes with transparent backgrounds and a dark outline. Alteration is violet, Conjuration ochre, non-elemental Destruction red, Illusion green, Mysticism rose and Restoration blue. Elemental Destruction uses ember red for fire, warm yellow for shock and ice blue for frost, including elemental weakness icons. Attribute and skill increases, decreases, restoration and absorption use neutral stone. An actual catalog spell always takes its own school's palette, even if an underlying effect has another school or neutral artwork. On compound icons, a large secondary symbol overlaps the lower right of the main drawing. The small diamonds along the bottom distinguish spell tiers. Source spells, effects, school labels and gameplay stay under their existing owners.

New icon proposals are shared in chat for review before they enter the game. Build review sheets from the implemented Requiem spell catalog and player-facing effects registered by Requiem. A native template, installed add-on record, or technical wrapper alone does not qualify for its own icon. Group the same effect across sources in one review card. For example, invisibility from the Shadow Bow, a scroll, a potion or the spell uses the same primary glyph. Rank diamonds belong to the spell. The approved right-hand artwork from the six school sheets and neutral sheet is in use, including the Daedric and undead portraits. Full-field drawings distinguish spell shapes such as sparks and fireballs, and give Levitation, Slowfall and Feather separate silhouettes. Cards whose two sides already matched keep that design.

The book, spell merchant, class selection, favorites, active effects, timed HUD and effect pickers use the common artwork catalogue. On the player, timed effects, direct modifiers and held self channels use rankless neutral glyphs. The same invisibility silhouette covers spell, potion, scroll and Shadow Bow. The three Transmute Muscles results share their individual icons with equivalent bonuses from other sources. Unknown effects borrowing a recognized icon share its neutral form. For an unrecognized custom texture these two views use the neutral emblem. Distinct effects may share a visual family. In spell and item selection, unknown add-on effects retain their supplied artwork; hidden markers keep their existing treatment. Replacement textures under the original stock paths cover engine menus. A native widget that only knows a shared texture path cannot distinguish the records behind it. The Requiem views can, using the record ID. [Verification](../KNOWN_ISSUES.md#experimental-magic-icons--2026-11-02).

2026-11-06 presentation refinement: the optional HUD and Active Effects table
add a red draw-time tint to adverse glyphs; the table also tints every text
cell. Shared neutral textures retain their palette. See
[the row contract](#adverse-active-effect-rows--2026-11-06) and
[the HUD contract](#beneficial-first-hud-effects--2026-11-06).

## Selected spell cards — 2026-11-02

DECIDED / IMPLEMENTED. The personal Magic window, spell merchant and starting-spell picker share the item-card layout. The icon (up to 44px) sits at the left of both title and description. Use the spell’s catalog artwork when available, followed by effect art or the school emblem. A native spell without any school or effect icon uses the Spells emblem. All three read the same ordered, localized spell fields, including current cost or upkeep, casting instructions and mechanics. The book also retains native spell/power descriptions. Merchant price and class-choice progress stay in the surrounding window. [Verification](../KNOWN_ISSUES.md#selected-spell-cards--2026-11-02).

## Alchemy entry menu — 2026-11-03

DECIDED / IMPLEMENTED. After gaining Alchemy Fundamentals, using an apparatus opens the same compact choice panel as smithing, with independent saved geometry. Choose ingredient brewing or bottle mixing by click or with W/S, Up/Down and Enter. Close or Escape exits directly. The workbench and tools appear together after selection. [Verification](../KNOWN_ISSUES.md#alchemy-entry-menu--2026-11-03).

## Inventory and crafting item cards — 2026-11-02

2026-11-13 DECIDED / IMPLEMENTED / TESTED in OpenMW. Creation and commission pickers keep a two-row selection summary. Incomplete recipes reserve no result card or price line. A ready recipe gives about one third of the remaining height to its scrollable card (160–240 logical pixels). The list uses the rest. Selecting a row keeps it in view as the preview appears. This updates the earlier 300px enchanting target below.

2026-11-08 reading-space and charge-skin revision — DECIDED / IMPLEMENTED;
scoped models TESTED / PASS, new native appearance UNTESTED. Workbenches reserve
reading space before distributing height to their lists: target260px for
smithing/tempering/alchemy/cooking, retaining former80px (cooking76px) minimums
when the logical layer cannot fit the full form. Their result panels grow with
the card. Enchanting targets300px with160px minimum, grows its default creation
shell by140px, reserves the complete summary and keeps a full candidate row.
All existing content, knowledge/availability/payment rules and bounds survive.

Personal Inventory/Magic table defaults now allow840px height. The detail panel
targets240px or32% of available body height, bounded to retain three table rows.
This replaces an initial overly generous45%/260px attempt after user feedback.
Half-width exchange cards retain their larger45%/260px reading target because
their facts wrap more; table rows still retain their minimum space. Saved user
geometry remains subject to ordinary existing bounds; no geometry migration.
Pane geometry does not depend on hovered text, so rows never move under the
pointer. Ordinary facts should fit directly; long/narrow-screen text retains
the existing bounded scroll access instead of being clipped or dropped.

Use Wraithguard/wraithguard_jury_rig as dense owned-property references: seven
constant effects, the separate blocking-reflection summary and ordinary armor
metadata. This is a maximum native-effect count in the reviewed current
equipment profiles, not proof of the longest possible text across foreign or
crafted records. Actual card models fit all eleven reference facts plus title
in232px at650px width; a nine-line Sunder-style charged weapon also fits. Full
native comparison remains pending; the attempted current UI session was at
class creation and console input did not produce a usable audit.

Magic item rows now publish the same lazy item_charge_presentation quote as
Inventory. Existing view signatures update exact charge/cost changes; depleted
items retain0/max, while scrolls/spells/powers have no item-charge bar. The
shared item_detail_card bar uses core resource_meter's HUD bronze frame, inset
track and upper highlight, retaining blue fill, gold clamped next-payment span
and exact captions. Fractions now map to the same5px inset as HUD meters. No
optional HUD requirement, copied skin, balance/config or save change.

DECIDED / IMPLEMENTED — 2026-11-03 charge-bar follow-up. Selected enchanted
items in personal and exchange inventories and the enchanting creation result
share a fixed blue current/maximum charge bar below the scrollable description.
The bar starts at the title's left edge and is at most 260 logical pixels
wide, shrinking to the available text column on compact cards.
The gold trailing segment marks the next payment, clamped to the available
charge. Reuse `inventory_charge_preview` geometry and exact gameplay-owner
quotes through `item_charge_presentation`; channels quote one labeled second,
hybrids their contact action and active apparel its fixed price. Creation
previews use the finished full pool and current weapon discounts. Keep depleted
`0 / N`, hide nonpositive pools, and show a plain current/maximum bar when an
unowned native payment has no supported quote. No Extender dependency or guessed
native price. Inventory text no longer repeats the charge totals. The fixed
bar reduces the scrolling body without covering it and refreshes when only
charge, price or worn/perk discounts change.
[Verification](../KNOWN_ISSUES.md#shared-enchantment-charge-bars--2026-11-03).

The enchanting selection summary uses two columns for Item/Soul and the two
effect slots. Its finished-item card now grows from160px up to300px, with the
full summary reserved and at least one candidate row. Current creation defaults
are706×898px (personal) and706×924px (NPC), bounded by the logical viewport and
existing saved geometry. The shared short charge bar stays below the body.

DECIDED / IMPLEMENTED. Potion and poison icons use the bottle record’s own image and a rankless glyph for each visible effect, with the [independent bottle palette](#potion-effect-colors--2026-11-07) for resource outcomes and poisons. Inventory rows, both exchange panes, their selected-item card and Favorites share the composition. Alchemy uses it for available and selected bottles, hover details and the projected result. Ingredient brewing shows only the properties already known in the preview. A weapon with an active poison coating shows a green venom drop at this same lower-right position in inventory and exchange rows and in the selected-item card. The drop follows the particular weapon and disappears when its remaining charges reach zero. The first glyph overlaps the lower-right edge of the bottle. Subsequent glyphs follow in a single row, with at most one logical pixel between visible silhouettes. The shared layout uses horizontal ink bounds measured by the artwork builder. List rows reserve space before the name for three effects, expanding for longer mixtures and scaling down when space is tight.

DECIDED / IMPLEMENTED. Personal inventory, both sides of barter, containers, corpses and pickpocketing, and all four crafting disciplines use the inventory selection layout. The item icon sits to the left of its name and a single column of wrapped facts. Long descriptions scroll inside the panel. Exchange terms, ownership and book-read status come from the selected inventory row. Workbenches supply projected facts for the finished item and retain their existing availability badge. See [verification](../KNOWN_ISSUES.md#shared-item-cards-and-alchemy-entry--2026-11-02).

## Enemy health above attackers — 2026-11-02

DECIDED / IMPLEMENTED. Requiem HUD draws one Health bar per visible NPC or creature whose active Combat package targets the player. A first hit or crosshair focus is unnecessary. Each frame projects a point directly above the actor’s current position. Its height comes from the top of that actor’s collision body, measured once and refreshed on a scale change. If the body cannot be sampled, the HUD keeps a single render-height measurement for that actor. Weapon and shield poses do not move the anchor. Actors behind solid scenery or the camera, defeated actors and third-party combat targets lose their bar. The HUD profile also hides the native enemy meter. The bar displays current / modified maximum Health. It narrows as the distance from the player increases, from full width in melee to 55% at 1600 world units, with room for the digits. The bottom edge stays anchored while the bar scales.

Core’s player-side RequiemActorIdentity records introductions on entry into actual Dialogue with a living NPC. Both the HUD and the patched world card use its display name. Two references to the same NPC record can have different introductions. [Verification](../KNOWN_ISSUES.md#enemy-health-above-attackers--2026-11-02).

## No hover card for combat actors — 2026-11-02

DECIDED / IMPLEMENTED. The user's clarification hides the entire card for a
fighting NPC/creature, including name/race, all actions/details and footer.
Use the existing query and retain caption delegation while empty; bypass hide
grace for combat. Quiet state restores the card, death restores Search. Combat
HP is handled by the separate optional HUD described above. Scoped models PASS; native replay pending.
[Contract](OPENMW_UI_EXTENSION.md#hide-the-entire-combat-actor-card--2026-11-02).

## Plain native actions and no Talk during combat — 2026-11-02

DECIDED / IMPLEMENTED. Native Activate verbs have no keycap/name in our world
prompts, including Sun’s Dusk refill rows; retain additional F/R and shifted
modifiers. Living NPC Talk requires a fresh peaceful actor-local Combat-package
state, including fights with third parties. Creature/corpse captions and native
interaction behavior are preserved. Scoped models PASS; native replay pending.
[Contract](OPENMW_UI_EXTENSION.md#plain-activation-verbs-and-actor-combat-state--2026-11-02).

## Water-source interaction prompts — 2026-11-02

IMPLEMENTED. Sun’s Dusk Refill Water now joins the shared interaction layout,
with RU/EN refill text, an unlabelled native Activate action and a Water
source heading for unnamed statics. Preserve original handlers and fallback for
custom/ambiguous actions. No mandatory dependency or third-party file edit.
[Contract/status](COMPATIBILITY.md#suns-dusk-water-source-prompts--2026-11-02).

## Center HUD presentation — 2026-11-03

DECIDED / IMPLEMENTED. The optional HUD supplies the dot reticle, minimal
Sneak Eye and thin gold Ward/Mirror arc through the existing presentation
owners. Follow-up 2026-11-06: remove the current / maximum charge digits from
the arc center, as requested after screenshot156. Keep its dimensions, location,
track and smooth32-segment fill. Spell Ward I/II, Shalidor's Mirror and the
same enchanted-item providers share this text-free renderer; core fallback
remains a segmented arc. Power, recharge and visibility remain with their
existing owners. No new setting, engine patch, balance or save change.
Three changed Lua syntax targets and two scoped HUD models TESTED, covering
spell/item providers, charge fill, live style toggle and lifecycle. Post-change
native visual acceptance UNTESTED.
[Verification](../KNOWN_ISSUES.md#center-hud-presentation--2026-11-03).

## Standalone Requiem HUD — 2026-11-02

DECIDED / IMPLEMENTED. Requiem HUD has its own data root, content file and
settings page. It requires the main mod and runs on stock OpenMW 0.51.
The optional MyGUI layout groups the native meters, minimap, equipped slots,
equipment caption and effect box under an invisible parent. The enemy meter also joins this parent. Breathing and cell caption remain native. The native crosshair uses the optional dot texture. Lua draws a noninteractive
overlay. It respects native HUD visibility, menus and tutorial permissions.
Fatigue at left, Health at center and Magicka at right use current and modified
maximum values. Fatigue reads Requiem's virtual current value during a hold.
Compass bearings follow the camera, including extra yaw, and interior north
markers. Timed effects show icons with a bar for the fraction of time remaining:
gold for beneficial outcomes and light Health red for adverse ones. Held self channels use their neutral glyph while active, without a timer. The HUD omits permanent effects, outgoing streams and passive equipment blocking. Light uses the same neutral sun across sources.

DECIDED / IMPLEMENTED. Each type of active effect has one row at the upper right.
Its sources extend horizontally to the left, each with its own icon and remaining
time. A maximum Health potion shares a row with the maximum Health bonus from
Transmute Muscles. Health restoration and regeneration each have their own row.
Attribute and skill effects are grouped by the affected stat. All creature summons
share one row and keep their individual portraits. Bound equipment has separate rows.
Beneficial rows precede adverse rows in one continuous list, with no separator
or extra gap. Each category sorts by remaining seconds descending, with rows
using their earliest source deadline. Held rows follow all timed bonuses and
precede adverse effects; timed/held sources of one type use separate rows. Equal times
use stable type/source IDs. Adverse glyphs and countdowns receive the same red
tint; beneficial glyphs remain neutral with gold countdowns.
Each effect icon normally occupies 42 UI units. Crowded rows shrink to fit the
space beside the compass and above the meters. A single +N reports the number
of individual icons that do not fit. [Verification](../KNOWN_ISSUES.md#grouped-hud-effect-icons--2026-11-03).

Above Fatigue, show the equipped ammunition's localized name and exact
stack count, including a single remaining arrow or bolt. Above Magicka, show
the selected spell or castable enchanted item's name. A selected off-hand throwing
stack replaces absent ammunition. Native right-hand throwing weapons also supply
the count when neither alternative is selected. Both captions are plain text and disappear
when their slot is empty or its inventory/magic permission is unavailable.

The in-game checkbox hides the Lua overlay. Removing both optional profile
entries and restarting restores the whole native HUD.
[Verification](../KNOWN_ISSUES.md#standalone-requiem-hud--2026-11-02).

## World-card disappearance and door translations — 2026-11-02

2026-11-08 IMPLEMENTED acquisition follow-up: eligible additional Requiem actions
are sampled by the same owner in the render frame before the native card is
composed. Changed action rows bypass the slower item-stat refresh; hide grace
is unchanged. [Contract and checks](OPENMW_UI_EXTENSION.md#same-frame-additional-actions--2026-11-08).

2026-11-08 IMPLEMENTED follow-up: a lingering context-scan target must not
rebuild the same native card without its Open/Take row or restart the hide
deadline. Use the existing context owner's fading marker and keep the complete
snapshot across that source handoff. Fresh context-only targets remain usable.
[Contract and verification](OPENMW_UI_EXTENSION.md#context-scan-handoff-keeps-the-whole-card--2026-11-08).

DECIDED / IMPLEMENTED. User removes the target marker. Keep assisted targeting;
retain the visible card for .20s on brief focus loss in both camera modes.
The Nov7 revision also retains native/context/survival action text and keycaps;
actual targets, callbacks and provider leases are not retained. New targets,
menus, invalid/picked-up objects, cell changes and load clear/replace the old
presentation without delay. Teleport doors use Cell.displayName, including the
installed game's .cel translations, without renaming cells or adding a plugin.
Scoped models PASS; post-change native visual acceptance UNTESTED.
[Contract/status](OPENMW_UI_EXTENSION.md#passive-hide-grace-and-localized-door-titles--2026-11-02).

2026-11-07 DECIDED / IMPLEMENTED: replace the pickup caption Take with Steal
when the existing context owner's read-only ownership predicate denies use.
Personal/player ownership and faction membership/rank/expulsion use that same
predicate. Books keep Read, containers keep their lock/open verb and providers
retain their action. No pickup/crime rule changes. RU/EN and live ownership
caption refresh are model-tested; native/scripted permissions remain UNTESTED.

## Shared interaction keycaps and assisted selection — 2026-11-02

DECIDED / IMPLEMENTED. F and R use the same own rounded frame asset and game-font
text, uppercase ASCII letters, centered vertically with the action. The old
special tall F image is no longer used. Central contextPrompt settings: key24,
key font16, action font18, gap8, row height28. Longer labels widen the same frame.
No new localization strings; existing RU/EN labels stay with their owners.
Native basin F/R appearance observed; shared context/lock consumers pass.
The optional Engine UI selector chooses a nearby visible interaction target
in third person, preserving existing action owners. Its initial marker was
removed by the follow-up above.
[Selection contract/status](OPENMW_UI_EXTENSION.md#assisted-third-person-interaction--2026-11-02).

## Sun’s Dusk interaction rows — 2026-11-01

DECIDED / IMPLEMENTED. The optional existing compatibility adapter supplies
localized survival rows to the shared context HUD and Engine UI world card.
Sun’s Dusk retains actual action/input/eligibility ownership; core yields a
conflicting F action. No new required mod or patched third-party files.
Native RU consume and wash-basin rows observed; remaining acceptance and
unsupported-row fallback are tracked in the [compatibility contract](COMPATIBILITY.md#optional-suns-dusk-world-prompts--2026-11-01).

# User Interface

## Осмотр модели предмета — 2026-12-05

DECIDED / IMPLEMENTED. В личном инвентаре, торговле, карманной краже, сундуке, при обыске тела и обмене со спутником клавиша C открывает осмотр выбранного предмета. Колесо в обоих направлениях прокручивает список или описание под указателем. В парном окне выбор принадлежит активной стороне. Таблицы и их команды скрываются. Центр экрана занимает модель из поля `model` записи предмета, включая наземные модели одежды. Перетаскивание с зажатой ЛКМ вращает предмет по горизонтали и вертикали. Повторное нажатие C возвращает к текущей категории, стороне и строке, если предмет ещё доступен.

Оружие отображает штатный рендерер лежащего предмета OpenMW. Временный экземпляр наследует тип, модель и зачарование выбранного оружия. Ось вращения проходит через середину границ наземной модели в нейтральной позе. Осмотр измеряет уже размещённую копию один раз и удерживает эту точку в центре экрана при повороте. Подбор копии заблокирован. После закрытия или загрузки сохранения экземпляр удаляется. Стопка в инвентаре или товар в мире остаётся на месте.

Внизу экрана общая панель подсказок инвентаря показывает вращение с зажатой ЛКМ и клавишу C для возврата. Клавиши выделены рамками, подписи действий имеют светлый цвет и тень.

За предметом остаётся текущая игровая сцена. Личный инвентарь сохраняет выбранный ракурс персонажа, парные окна — вид собеседника или окружения. Временная модель вращается перед камерой вокруг собственного центра с учётом смещения проекции инвентаря. Инвентари, экипировка и предложение торговли сохраняются. Количество и подтверждение сделки продолжают принимать ввод в своих диалогах. [Статус проверки](../KNOWN_ISSUES.md#item-inspection).

## Side-by-side inventories — 2026-11-01

2026-12-05 · DECIDED / IMPLEMENTED. Barter, pickpocketing, chests, corpses
and companion sharing open with the personal Inventory panel's saved width
per side and its height. With no saved size they use the personal defaults.
Both sides narrow equally to fit the screen and leave room below for commands.
An explicit corner resize still sets the size for that exchange window.
The selected item from either side appears in the lower left card, with the
same list split, card padding and reading height as personal Inventory.
[Verification](../KNOWN_ISSUES.md#exchange-window-size).

2026-11-08 IMPLEMENTED: the shared catalog displays Telvanni Bug Musk's type
as «Духи» / Perfume in personal and exchange inventories, while retaining its
Potions tab/category and native item type. This is one exact-record presentation
exception; no new tab or gameplay classifier. Four inventory/trade/chest/pocket
models and changed catalog syntax TESTED / PASS; native caption fit UNTESTED.

DECIDED / IMPLEMENTED. Barter, rear-context pickpocketing and searches of chests or dead actors
use two versions of the personal inventory table. The player is on the left.
The right heading names the merchant or container; NPC headings follow the
[shared introduction policy](#shared-introductions-in-corpse-and-pocket-headings--2026-11-05). Both tables use the
personal inventory's item types, stack names and sortable columns. The player
has nine category icons. The other side has eight, omitting Favorites.
Empty categories stay visible in gray and cannot be selected. Category,
sort direction, column page, selection and scroll are independent.
Equipped stripes and selection highlights are
independent. Both panels move by either caption and resize together.

Hover to inspect. A click, E or Enter invokes the selected row's primary
action. The player's pocket pane is read-only. A/D or Left/Right steps through
populated tabs in visual order. Moving right past the last tab on the left
enters the right pane at its first available tab. Moving left across that
boundary reverses the transition. The outer screen edges stop navigation.
W/S or Up/Down changes rows. Tab retains its menu-close binding. Home/End
reaches the beginning/end of its list. Click column headings to sort and use the column arrow when the window is narrow.

The player's armor, gold and carried weight/capacity stay at the bottom left.
Item details sit below the tables; row-specific actions and the first global
command use the [screen-bottom hint strip](#screen-bottom-inventory-actions--2026-11-06).
The merchant's gold and net payment stay at the bottom right in every category.
The ±1, ±10 and Max buttons appear only with the Haggling perk at an NPC
who is willing to negotiate. An insult hides them for that merchant until
the refusal expires. The Offer hint and R confirm the quoted price.
2026-11-06: if an accepted proposal exceeds the merchant's purse, show a
two-choice modal with the agreed amount and actual gold: Cancel or Sell for
that gold. Check negotiation before displaying it. Freeze background actions;
Cancel/Backspace/Escape returns to the editable offer, and confirm dispatches
the accepted basket at the displayed reduced payout, including zero. Held
opening input cannot confirm it. Reuse the existing quantity-dialog modal
owner and retain its native-mode/input lifecycle. Changed funds require review,
and closing/loading drops unsubmitted consent. Scoped models TESTED; native
readability/interaction UNTESTED.
[Trade contract](ECONOMY.md#owned-trade-and-stolen-provenance--2026-10-31).
Goods offered to buy or sell appear at the top of the recipient's
table with a gold pair of exchange arrows. The name shows the reserved stack
count once, using the usual suffix. Selecting that row returns the
chosen amount to its source. Physical ownership and gold change on acceptance.
The player's sale list and category availability include only goods this
merchant accepts under the current trading and fencing rules.

The reading area below the left table grows with the window. The positions
of the item rows stay fixed as the selection changes. Long descriptions in
the paired and personal tables support a separate scrollbar, the mouse wheel
and Page Up/Page Down. The controls scroll the selected description independently
of either inventory list.

Confirmed chest and corpse withdrawals play the item's standard pickup sound.
Deposits use its placement sound. Take All plays the pickup sound for the first
transferred item once. Adding or returning an item in a barter offer plays its
pickup sound, and an accepted trade plays the gold sound once. Choosing a
quantity, cancelling it, and refused or empty transfers are silent.

For stack transfers and inventory drops, Ctrl selects one and Shift selects
the whole available stack. A plain click, E or Enter on a transferable stack
opens the quantity slider. A single item transfers directly. The slider
starts at the full amount. Drag it or use the arrow keys, then confirm.
Cancel or Backspace dismisses the picker. Physical Escape can also dismiss the
parent menu through OpenMW's own binding. Ctrl+Enter selects one from a row.
R invokes the separate Offer or Take All command when available.

IMPLEMENTED / model TESTED, native replay UNTESTED (2026-11-02): quantity
buttons handle OpenMW's payload-free `mouseClick`. Minus, plus, Cancel and
Confirm keep the picker-instance guard; a late click from a closed picker
cannot change or submit a newly opened one. Mouse press/drag and keyboard
selection retain their existing event contracts.

A red hand on a player's stack marks stolen copies. Its details give their
number. On a chest or NPC row, the same hand indicates that taking the item
is theft. All eligible pocket rows carry it. Container marks follow the
same ownership, faction rank and quest permissions as the actual transfer.
Withdrawals and Take All recheck the displayed permission before moving goods.
Coins can show the theft warning before pickup. The wallet pools them after pickup.

A pale green open book with a check marks titles this character has read.
Opening the native Book or Scroll reader in the world or from inventory
records the title by record ID in the character's save. Hovering, moving
or buying an item, or readying an enchanted scroll, does not count as reading.
Every visible copy gets the badge and the “Already read” detail in the personal
inventory and on either side of trade, chests and pickpocketing. The shared
row applies this after each window filters its items. NPC pockets currently
show readable notes and scrolls and exclude ordinary books.

Selecting Barter in Dialogue opens the Requiem tables as soon as OpenMW
announces the Trade window. The player's native inventory is hidden in that
same transition. Merchant stock fills the already-open tables when it arrives.

For an unlocked, untrapped, non-organic container with no script or opening
animation, Requiem can open the real Container mode with its two native panels
already hidden. The player must have inventory access and activate that exact
container. Other container activations follow OpenMW's normal path. Once a
container opens, the tables can also sit above a previously open menu.
Closing them returns to the previous mode. Holding the E that opened the
chest leaves its contents in place. A fresh E or Enter operates on the selected
row. The tables handle deposits, chosen withdrawal quantities and Take All,
including owned chests, equipment and items with
scripts. Depositing an entire equipped stack removes it from its slot.
Depositing part of an equipped stack leaves the remainder in the slot. A
refused transfer, such as storing a bound item or filling a chest beyond
capacity, shows its reason and leaves the tables open. Taking from a chest
without permission uses the crime and confiscation rules in the
[economy contract](ECONOMY.md#owned-trade-and-stolen-provenance--2026-10-31).
OpenMW handles locks and traps. Ordinary player activation of a dead actor after
the death animation opens Container with native panels already masked. The direct
route applies contact disease once. An activation-intercepting or unreadable
MWScript and death-animation admission remain with OpenMW. For these native
opens the UI masks the admitted corpse at the engine's mode callback. For a dead NPC,
the right pane uses its shared introduction caption and actual inventory;
creatures retain their native names. The same quantity
picker, deposits, withdrawals and Take All apply. Corpse loot is legal, and
ordinary container capacity checks apply only to containers. Follow-up
2026-11-06 DECIDED / IMPLEMENTED: omit body disposal and its native-window
handoff. The public Lua API does not expose the complete native disposal
operation; do not replace it with raw object deletion. Closing and reopening a
body keeps the paired search. Living actors keep the usual dialogue, companion
and pocket paths. Post-change syntax and three scoped models TESTED; native
replay UNTESTED.
[Verification and remaining checks](../KNOWN_ISSUES.md#side-by-side-inventories--2026-11-01).

## Personal inventory and spellbook tables — 2026-10-31

DECIDED / IMPLEMENTED. Personal Inventory and Magic display a full-width table
above the selected entry's description and actions. The 9 Inventory and 13 Magic
categories have individual icon buttons. The title area names the current
category and shows the name of any category under the pointer. Click an icon or
use the existing left/right navigation keys. Empty categories in the personal
inventory, spellbook and Favorites are dimmed and skipped.

2026-11-07 — DECIDED / IMPLEMENTED. Personal Inventory and Magic independently
retain their last active category across close/reopen in their existing view
instances (`rememberTab`). Store it only in the view's local memory: no save
field or persistent UI-storage write. Fresh instances start at the first tab.
Keep the existing availability fallback when a remembered category becomes
empty; selection and list offset still reset on opening. Other callers,
including paired exchange views, retain their initial-category policy.
Six Lua syntax checks and five focused models TESTED; native reopen acceptance
UNTESTED. [Checks](../KNOWN_ISSUES.md#personal-window-tab-memory--2026-11-07).

Personal Inventory shows armor, gold and carried weight / capacity below the
item description and actions, even when the inventory is empty. Armor matches
the character's physical defense summary, and gold matches the amount available
to spend in trade. Weight and capacity use Requiem's carry calculation. Armor
and weight show tenths, and gold shows whole coins. On narrow windows each
label sits above its value.

| Category | Sortable information alongside the name |
| --- | --- |
| Inventory | Type, unit weight and unit value. Weapons show combat subtype and damage. Apparel shows the armor or clothing piece type and armor rating. Stack weight and value/weight columns are omitted to leave more room for names. Equipment durability is omitted from the list and item cards. Tools still show their remaining uses. |
| Spells and schools | School, rank and casting cost. Mixed lists also identify the entry type. Channel costs are labeled per second. |
| Magic items | School and available charge for supported items. Usable enchanted items and scrolls appear exclusively on this tab, including when marked as favorites. |
| Powers and active effects | The Powers tab shows school and readiness. Active Effects is the last tab. Each source has its own row with remaining time and a short source category. Intoxication is labeled Alcohol. The wrapped detail shows the full source name on its own line, meaningful magnitude and a short functional explanation for supported effects; Cloak transport values are replaced by aura prose. Permanent effects are labeled. Engine adjustments for hit chance, carry capacity, pooled absorption, resistance conversion and caps do not add rows. Independent sources of the same effect remain visible. |

Click a column heading to sort, then click again to reverse it. The Type column
sorts the displayed localized labels. For example, Weapons distinguishes a
dagger, a longsword and an arrow, and Apparel distinguishes a cuirass, a helmet
and a shirt. Numeric fields
use their underlying values, including rank order. Missing values go last in
either direction. The selected entry stays selected when rows move. Each tab
keeps its own sort while playing. A narrow table keeps the name column in place
and pages the remaining headings with the right-edge arrow.

Stacks display their count after the name (`Стрела x 100`), starting at two.
Sorting by name uses the underlying name. Moving the pointer onto a row selects
it and shows its details. W/S move between rows and A/D switch tabs. The
arrow keys provide the same navigation. Inventory, Magic and Favorites also
sample physical WASD key state while focused, so a GUI-consumed press still
moves once. The highlight
follows this focus. A separate gold stripe marks equipped gear or readied
magic. The detail title shows the name, stack count where applicable and
favorite status. The stripe carries the equipped or readied status.
A left click or **E** performs the focused entry's main action. In Magic
this readies the spell or item for casting. In Inventory **R** chooses how many
copies of the focused stack to drop on the ground ahead or at the player's feet.
Ctrl+R drops one and Shift+R drops the stack. Using and equipping are single actions.
Selecting a carried light toggles it in the left hand in Inventory and Favorites.
A bound item stays in the inventory. Dropping a scripted item sets its native
OnPCDrop flag on the outgoing instance when declared. An unreadable item
script or mesh keeps the item in the bag and displays a message.
Press **F** to toggle the focused entry's gold favorite star. The key is configurable in Morrowind Requiem → Requiem
Interface → Toggle favorite. The screen-bottom hint shows the actual assignment
and uses the same character-owned mark as the shortcut. H hides/restores a
Magic entry. An explicit favorite binding takes priority over a
conflicting use or drop shortcut. Active effects are read-only. Companion Favorites reads
the existing Inventory and Magic marks. Table controls and artwork ship in the
main mod. Category switches, numeric sorting and favorite toggles through the
UI handlers are TESTED on OpenMW 0.51. The English compact-layout run also
exercised paging with a logical viewport of 213×133.
[Checks](../DEVELOPMENT.md#personal-inventory-and-magic-tables--2026-10-31).

## Moving and resizing floating windows — 2026-10-31

DECIDED / IMPLEMENTED. Drag the title with the left mouse button to move a
floating Requiem menu. Drag the gold grip in its bottom right corner to resize
it. The upper left corner stays in place during resizing. Each panel remembers
its position and size in OpenMW's local player settings across characters and
restarts. Position is proportional to available space and size is in logical UI
pixels. Opening a window on a smaller screen fits it inside that screen.

This covers Inventory, Magic, Trade, Pickpocket, Favorites, Alchemy, Cooking,
Smithing (craft, smelt and temper), Enchanting (including recharge and
disenchantment), spell purchases, teleport destinations, lockpicks, probes and
the smithing service chooser. Apparatus and hammer panels initially follow
their workbench and can be positioned independently. Character creation
remembers its class, starting spells, birthsign and two race-preview panels
separately. Lists and descriptions use the available space. The Perks menu,
navigation screen and HUD keep their fullscreen or overlay layout.

The optional native theme adds title dragging and a corner grip to OpenMW's
Travel, Training, Merchant Repair, Item Selection and fallback Spell Buying
windows. These dialogs use MyGUI's window actions. Their native controllers
own opening placement and can center a dialog again when opening or refilling it.

TESTED in OpenMW 0.51 with pointer input for Inventory resizing and native
Training title dragging, growing, shrinking and closing at its minimum size.
A full game restart restored Inventory's saved size and position.
Separate in-engine checks invoked the actual resize handlers for Favorites,
Alchemy, smithing improvement and the associated tool panels and confirmed
their dimensions after reopening.
The shared Lua and consumer tests exercise both gestures, small viewports and
menu-specific controls. [Remaining in-game checks](../KNOWN_ISSUES.md#floating-window-placement-and-size--2026-10-31).

## Owned inventory, magic and trade — 2026-10-31

DECIDED / IMPLEMENTED. The personal Inventory and Magic screens share a dark
flat panel, category navigation, selected row, detail pane, action buttons,
mouse wheel and keyboard controls. Each opens a blank Interface through its
own permission check. Closing it returns control to the game. The optional
Requiem UI picker routes Right to Inventory and Left to Magic. Without the
picker, the ordinary Interface can still show native inventory and magic.

Inventory initially opens on the right, with the camera facing the player in
the space alongside the panel. The other three windows start in the center.
The inventory camera opens in front of the player at chest height and fits the
whole standing figure beside the panel. Holding the pointer at the left or
right screen edge orbits the character in the corresponding direction.
Moving the pointer inward stops at the current angle. The next opening
starts with the front view. Equipping a weapon, raising a shield or drinking a potion keeps the shot
steady. Moving the panel or changing its size reframes the actor in the available
space. The camera tries another angle near a wall and restores the prior view when
Inventory closes or another menu takes over. All four windows use the common
[floating window controls](#moving-and-resizing-floating-windows--2026-10-31).

| Surface | Data and actions |
| --- | --- |
| Personal Inventory | Live stacks, exact equipment, item use, off-hand throwing choice, scroll selection, Requiem weight/capacity, item details and saved favorites. Food, alchemy ingredients and resources follow their actual Requiem classifications. A selected stack offers use/equip, favorite and drop. An empty tab has no item actions. |
| Personal Magic | Learned spells and powers, usable enchanted items, active effects, schools, favorites and hidden entries. Selection and descriptions read the existing gameplay owners. |
| Favorites | The optional Quick Keys companion reads the two Requiem owners. Its character bindings continue to resolve verified equipment restacks. |
| Trade | Barter opens the player and merchant inventories side by side with one shared offer. [Economy contract](ECONOMY.md#owned-trade-and-stolen-provenance--2026-10-31). |
| Containers and companions | Requiem uses its two inventory tables for native Container and Companion admissions. Living companions accept transfers when the engine opens sharing for that actor. The companion pane reports load and capacity. Scripted hirelings keep the native minimumprofit account. Successful transfers adjust it by item value and quantity, and closing with a deficit requires confirmation. A confirmed deficit also ends the underlying dialogue. Dead actors use the chest tables. Theft applies to restricted containers. [Pickpocket contract](PICKPOCKET_AND_LOCKPICKING.md#owned-pocket-window--2026-10-31). |

The PLAYER interfaces `RequiemInventoryWindow` and `RequiemMagicWindow`
expose version 1, open/close, visibility and per-character marks. Magic also
exposes spell presentation fields. Requiem does not publish the third-party
interface names `InventoryExtender` or `MagicWindow`. Some consumers inspect
the old widget tree or change templates directly. Compatibility with a
particular third-party integration needs a working implementation of the calls
and layout it actually uses.

For this profile remove both window-extender content entries and their two data
roots, keep the Requiem and optional companion data roots, then fully restart
OpenMW. Current saves store Requiem marks and bindings per character. There is
no import of the old Extender pins or stolen ledger. Spell buying, starting
spells and perk spell rewards read the shared Requiem spell fields. The older
sections below describe prior owners.

TESTED in an isolated OpenMW 0.51 profile without either Extender. Both personal
windows opened and closed, their view actions marked one item and one spell,
and a purchase from Arrille returned to Dialogue. A Russian 960×680 run
confirmed header and carry-weight contrast, both panes and the first and last
lines of a wrapped spell description. Scroll details with the mouse wheel,
Page Up/Page Down, Home or End. English rendering, other UI scales and
physical input still await acceptance. [Installation](../../optional/requiem_ui/README.md),
[checks and limitations](../KNOWN_ISSUES.md#owned-inventory-magic-and-trade--2026-10-31).

TESTED in OpenMW 0.51 after fixing the weapon detail provider. The personal
inventory rendered an iron dagger, Staff of Magnus, Magebane, Demon Longbow
and Water Spear during keyboard selection and periodic refresh.

## Skill progress and level-increase notification — 2026-10-31

DECIDED / IMPLEMENTED; scoped renderer/owner and notification models TESTED /
PASS; native visual acceptance UNTESTED. All 19 overview tiles show a framed gold
skill-progress bar directly below the skill name and level. The constellation
sits below the bar, with room for the glow around its highest star. An opened
tree shows a larger bar below the skill level, without a numeric XP caption.
Read existing
RequiemLeveling.getSkillProgress; keep smithing→armorer and enchanting→enchant
aliases, including virtual skills. Do not duplicate XP formulas. At the central
skill cap or above, show a full bar and “Maximum skill level” in the tree;
missing/invalid data shows a dim empty track and an unavailable caption there.
Zero remains valid. Refresh existing widgets on the 0.2s menu status tick without
resetting graph focus or description scrolling. Character and level-reward
overlays hide the bars as well as skill names/values; hidden bars are not polled.
The Character Class page still lists Major/Minor skill names only.

2026-11-08 skill-meter refinement — DECIDED / IMPLEMENTED. Extend the character
level/resource-meter skin to every skill: bronze inset frame, dark track, gold
fill and bright upper highlight,18px design height at the existing widths.
Both menu meter types share the same local scaled-skin adapter and core
resource_meter. Keep current inset fill/highlight widgets for0.2s updates;
zero hides both, unavailable data dims the complete meter. Overview bars stay
at tile y40; miniature node centers move from59–143 to73–143, preserving the
bottom and clearing even learned halos. Inside a tree, level and XP share the
y118 row in separate250/345px areas with15px gap; the bar is at y147–165, above
the unchanged main graph. Preserve cap/aliases/XP, focus, scroll, modal hiding,
RU/EN and saves. Four Lua syntax targets and three renderer/model/geometry
suites TESTED / PASS, including all19 skills and logical Retina800–1600 layouts;
native visual acceptance UNTESTED.

Latest2026-11-08 overview-only refinement — DECIDED / IMPLEMENTED. Render all19
overview meters at75% of their previous width/height (18→13.5px design height),
centering the complete shared skin in its existing space. Scale frame/insets/
highlight together. Detailed skill and character-level meters, labels, miniature
geometry, XP rules and refresh remain unchanged. Two Lua syntax targets and the
actual Perks renderer suite TESTED / PASS, including centering, all19 compact
bars, detailed-size retention, inset progress and logical Retina bounds.
Native visual acceptance UNTESTED.

Latest detailed-skill width refinement — DECIDED / IMPLEMENTED. Shorten the
opened-tree meter610→355 design pixels, matching the character-level meter.
Keep its left edge (x64), y147 and18px height, frame thickness, captions and
610px text area. Compact overview and character-level meters are unchanged.
Two Lua syntax targets and the actual renderer suite TESTED / PASS, including
all19 detailed widths, inset progress, retained overview sizing and logical
Retina bounds. Native appearance UNTESTED.

Latest numeric-caption refinement — DECIDED / IMPLEMENTED. Remove the character
header's XP row, numeric skill-XP caption and the Class page's duplicate XP line.
Keep character/skill level values, framed progress bars and non-numeric maximum/
unavailable skill statuses. Move the character meter y107→75 and its sleep
caption y135→103 to close the empty row; retain all meter widths/heights and
current progress validation/owners. The Class Progress section contains level
and perk points only. RU/EN preserved. Four changed Lua syntax targets and the
renderer plus real RU/EN Character model suites TESTED / PASS, including absent
numeric XP, live fills, maximum/unavailable statuses, logical Retina bounds and
header spacing. Native visual acceptance UNTESTED.

Restyle the existing skill_progress_hud owner with gold skill-name/value text
and the shared resource meter. The2026-11-07 screenshot169
revision replaces the unframed strip with the resource meters' bronze inset
frame, dark track and bright upper highlight; Character XP keeps a gold fill.
The stateless resource_meter skin is shared by this notification and optional
HUD resource bars, with no dependency on the HUD companion. The latest same-day
user revision moves the notification to upper center, removes the broad dark
panel and keeps only the skill name/current value above the bar. Remove both
the Skill increased and Character level captions; omit exact current/required
XP figures in both locales, including inside the bar. This notification bar retains its
existing character-XP meaning, distinct from the menu's skill-XP bars. It stays
on the existing non-picking Notification layer, with no UI mode,
cursor, pause or input ownership. Logical layer sizing handles resize/Retina.
Central uiPresentation.skillProgressHud controls preferred title width520, padding16, gap4,
relativeY 0.16 (previously0.78), skillTextSize22 and barHeight18. The removed
caption textSize setting is no longer used. Default height is82 (previously130).
The transparent Widget root has exactly two children: title and meter. The
meter retains its own dark track/bronze frame. The fill uses the inset track width, not the outer
frame. Keep the 0.2s base-only scan, 3s lifetime and final 0.5s fade. Partial XP
does not trigger a popup; a scan chooses the largest increase and later increases
replace the visible notification, with no queue. Scan in onUpdate; rendering,
resize and real-time expiration use onFrame, including paused menus. Load and
inactivity clear the transient UI and establish a silent baseline; chargen
starting-stat changes remain silent. No progression/save/registration change,
migration or external dependency edit. RU/EN maintained. Four Lua syntax targets
and the actual notification/player HUD/enemy HUD models PASS for this revision;
native visual follow-up remains UNTESTED. The latest upper/transparent revision
passes two production syntax targets and the actual RU/EN notification model,
including existing lifecycle/timing and logical/Retina geometry. Resource meter geometry/colors/text/
cache remain unchanged after sharing the existing skin.

Latest width refinement — DECIDED / IMPLEMENTED. XP and player resource meters
use the same core resource_meter.width(viewportWidth): the existing responsive
resource width rule is extracted unchanged. Center the XP bar under the title;
keep title space independent and enlarge the transparent root if a wide-screen
meter exceeds it. No optional HUD dependency. Three production syntax targets
and notification/player/enemy HUD models PASS, including RU/EN,640/800/960/1024/
1600/3840 logical widths, inset fill and unchanged resource widths. Native visual
follow-up remains UNTESTED.
[Checks](../DEVELOPMENT.md#skill-progress-and-notification--2026-10-31),
[native acceptance](../KNOWN_ISSUES.md#skill-progress-and-notification--2026-10-31).

## Trainer counter and disabled spell creation — 2026-10-31

DECIDED / IMPLEMENTED; focused helper, actual host/policy and LOAD models
TESTED / PASS; native rendering/input UNTESTED. Extend the existing
dialogue_service_redirect owner with dialogue_service_policy; preserve its
smithing/enchanting redirects, native Dialogue stack and facing relay.
[Training allowance](ECONOMY.md#five-trainer-lessons-per-level--2026-10-31) stays
in RequiemLeveling. Its entry guard runs after native mode changes, not before
native payment; see the [same-frame input race](../KNOWN_ISSUES.md#trainer-limit-and-npc-services--2026-10-31).
The remaining/limit readout uses the shared flat style and
RU/EN text in a small top-center, noninteractive Notification-layer panel only
while Training is the top mode. Background opacity is independent of opaque
text. Relative positioning and logical layer width handle resizing; unchanged
status does not rebuild the panel. Load/inactivity and leaving Training hide it.
No extra Interface mode, pause, input capture or replacement training window.

Spell creation is not implemented and is unavailable. The own LOAD script
dialogue_services_content blanks `sSpellmakingMenuTitle`; native dialogue
renders this as a mouse-inert empty separator, so a small gap can remain.
The policy discovers SpellCreation windows through public `getWindowsForMode`,
registers no-op show/hide callbacks through `registerWindow`, and cancels that
mode with a localized message if it is requested. Keep NPC service flags and
spell-buying/enchanting behavior. This uses supported APIs entirely inside
Requiem, without engine or external-mod patches. Full restart is required for
the LOAD change. [Checks](../DEVELOPMENT.md#trainer-limit-and-npc-services--2026-10-31),
[acceptance and limitation](../KNOWN_ISSUES.md#trainer-limit-and-npc-services--2026-10-31).

## Split dialogue panels — 2026-10-31

DECIDED / IMPLEMENTED. Scoped native contracts, five-size geometry models and
the NPC mouse target are TESTED. User screenshot requests
the IR-like composition within our own theme: NPC name above the right-hand
topics, conversation text in a separate lower central/left panel, and no
surrounding filled window. Disposition and Persuasion remain hidden. This
supersedes the initial theme's unchanged dialogue geometry only.

DECIDED / IMPLEMENTED — 2026-11-07. Native persuasion outcomes are
neutralized silently. Remove the one-time disabled-persuasion popup, including
when a native persuasion response is received around service selection.
Disposition rollback and developer logging retain their existing behavior.

Extend the existing native-theme generator with dialogue-only window/list skins.
The window retains native Client, resize actions and the stock MW_Caption;
remove its full-window background and move Caption plus the drag strip above
the fixed-width topics column. Native setTitle still supplies the actor name.
Two independent BlackBG panels use the shared 0.60 opacity; topic rows have no
second inset background. The Nov7 revision places localized Goodbye below both
panels in a centered footer. Keep native topic/service/history
handlers. Other windows and the core fallback/old IR adapter are unchanged.

The history panel stays bottom-anchored and grows horizontally; its independent
viewport clips the native BookPage, which grows/scrolls with the typeset history.
The right-side history scrollbar retains native width subtraction. TopicsList
stretches with its clipping viewport during resize. A transparent widget
measured in the topic font intercepts the exposed edge of the hidden NPC
Persuasion button. The first visible service retains its original position.
Creatures without a Persuasion row can lose their first topic.
Native controller activation addresses list indices directly.

Central build-time uiPresentation.nativeTheme.dialogue values: topicsWidth=224,
panelGap=24, historyHeight=220, padding=12, minimumWidth=560, minimumHeight=330
(logical UI pixels). Preserve the existing saved/native window placement;
no profile write, extra Lua owner, localization string, save field or migration.
The native theme is already active in this installation; restart is required.
[Checks](../DEVELOPMENT.md#split-dialogue-panels--2026-10-31),
[acceptance](../KNOWN_ISSUES.md#split-dialogue-panels--2026-10-31).

## Functional skill and attribute descriptions — 2026-11-08

2026-11-08 later wording revision — IMPLEMENTED; scoped models TESTED / PASS;
native appearance UNTESTED. Remove the generic three-decimal rounding notice
from every Attribute/Statistics/damage tooltip and the optional shared consumers.
Remove its RU/EN key. This supersedes the earlier requirement to append that
notice; numeric precision, formulas and native-font-safe signs remain unchanged.

Personality numbers/wording follow-up —2026-11-08 IMPLEMENTED / scoped models
TESTED / PASS; native appearance UNTESTED. Replace «поправки»/adjustments in the
base/current equation with «Бонусы и штрафы»/Bonuses and penalties. Personality's
hover shows only «Влияние на отношение: {value} п.» / "Effect on disposition:
{value} pts." under the latest wording request. Remove the displayed formula,
per-point increment, coefficient and scope explanations from this contribution.
The accepted root-curve follow-up now reads the owned whole-point bonus rather
than the old native linear GMST term: threshold30, no penalty at/below30,
+50 at80 after the accepted stronger-bonus revision, nearest integer.
Missing/conflicting ownership remains unavailable;
do not invent a result or a separate UI-only curve.
Character and the optional SWE consumer share the same read-only presenter.
[Owned formula/scope](ATTRIBUTES.md#personality--disposition-root-curve--2026-11-08).

DECIDED / IMPLEMENTED; scoped models TESTED / PASS, native acceptance UNTESTED.
All19 active skills and7 active attributes use authored RU/EN explanations of
present function. Distinguish perk-unlocked techniques from bonuses granted by
raw skill. Omit game names, comparisons, retired mechanics and missing-feature
disclaimers. Attribute*DescriptionRequiem remains an internal key only.
Personality explains its disposition role rather than unassigned bonuses.

Skill_model supplies canonical descriptions for native and virtual skills.
Class choices/available-skill metadata and optional Stats Window do not inherit
old native prose. Description overrides alone must preserve native values/colors:
hasCustomDisplayName selects whole-line replacement; ordinary native lines keep
their value reader/source-Sneak adapter with canonical description/owned XP
tooltip. Third-party files remain read-only.

Luck is absent from owned Character/Stats Window/inspector displays, favored
choices, race preview and reward rows. The progression owner also rejects Luck
in class drafts/rewards; native class defaults filter it out. Native/raw engine
data and remaining native Luck contributions are not neutralized by this UI
change. [Scope](ATTRIBUTES.md#luck--removed-from-owned-choices--2026-11-08).
No balance, perk graph, save-schema or migration change.
[Acceptance](../KNOWN_ISSUES.md#functional-descriptions-and-hidden-luck--2026-11-08).

## Character sheet inside Perks — 2026-10-31

2026-11-08 Attributes refinement — DECIDED / IMPLEMENTED / scoped models
TESTED / PASS; native appearance UNTESTED. Match Statistics: seven compact
label/value rows in canonical attribute order, gold label and ivory current
value, direct hover on text and the full row. Reuse the same row renderer,
spacing, popup styling/scroll/focus, live refresh and stale-callback lifecycle.
All seven fit at the top without a list scrollbar. Explanatory prose is hover-
only: canonical attribute description, base + actual source-current adjustment
equation and existing attribute-only contributions.
Source Speed remains authoritative; never expose the movement adapter as a
bonus or recalculate gameplay curves. Unknown operands remain unavailable.
The existing passive hover/footer guidance now appears on both scalar pages;
Class retains its native text document. RU/EN Willpower text describes the
already-decided independent MR layer rather than an elemental source increase.
Five Lua syntax checks and four reader/helper/renderer suites pass, including
all7 current rows, callable localization, source Speed/fractional/zero/missing values,
native-shaped direct hover at1600/320 logical widths, live value/detail-only
refresh and tab/close stale callbacks. Existing34-row Statistics and Escape/
modal behavior retain their tests. No gameplay/balance/dependency/save change.

DECIDED / IMPLEMENTED; scoped read-only data/presentation models TESTED / PASS.
The Statistics integration and physical Escape return were checked in OpenMW
on 2026-11-07; other native acceptance remains separately tracked.
The Character footer action (F) opens a read-only
modal within the existing perk Interface lease from the All Skills overview.
2026-11-07 refinement: hide that action inside a skill tree and reject opening
from raw/polled F, stale callbacks and either half of the tree transition.
Return through All Skills before opening Character. This supersedes tree entry
and the former C binding. Ordinary navigation help now belongs inside the
single bottom action row. A supplied quest/tutorial message remains a separate
paragraph above that row; both are hidden behind Character and level rewards.
While Character is open, hide background skill names and values in all overview
tiles and the background level/resources/points summary. This keeps Character
headings readable on smaller viewports. Closing restores the current labels;
live refresh, tab changes and resizing must not reveal them behind the modal.
Use the established flat outer/body surfaces and neighboring-title tabs.
Every opening starts on Attributes. Class uses native scrolling text and shows race/birthsign, the actual Requiem class,
specialization/favored attributes, Major/Minor skill names without numeric values,
level/perk points and current/max Health/Fatigue/Magicka, without numeric XP.
Attributes shows all seven active current values in compact rows; descriptions,
base/current calculations and attribute-only contributions appear on hover.
Existing derived/source Speed owns effective values, without exposing
the movement adapter. Unknown data shows an em dash. No new gameplay formulas.
Remove the Identity heading and native player-name row. Class skill lists show
names only; this supersedes the earlier “Name: value” presentation. Skill values
remain in the ordinary overview and opened skill tree.

Reuse RequiemLeveling, native records/dynamics and one RequiemDerivedAttributes
snapshot per read. Shared character_attribute_presentation also serves the
existing Requiem Stats Window adapter. Personality explains its disposition
role; Luck is absent from the owned set. Resource maxima are read, not recomputed
from current attributes. Refresh through the existing menu status cadence only
while the sheet is open; keep its child text viewport between value updates.

2026-11-07 user revision supersedes the temporary SWE host: Statistics
is always the third tab and contains the requested Requiem formula/current-bonus
values. The2026-11-08 refinement separates them into34 individual rows, removing
summary/service lines. The2026-11-08 Birthsign addition is the fourth tab:
show all four headings together and retain Attributes as the default. Class keeps its text document; Attributes shares Statistics rows.
Statistics
uses18 visible native wrapped row labels with colored inline values,
separate hover hit areas and the shared scrollbar for the longer list.
[Statistics contract](#character-statistics--2026-11-07).

Back/Escape closes only the sheet, preserving tree focus, zoom and perk document.
Native GameMenu pops Interface before Lua KeyPressed. Handle sheet Escape before
the ordinary mode guard: when its owned host is now empty, reacquire Interface
with no native windows, then close the sheet. An intact Interface needs no
reacquisition. Never restore over Console/MainMenu/another nonempty mode, on
unrelated mode loss, or after the root has closed. Consume repeated Escape
events until KeyReleased or an observed physical release; existing close/load/
inactivity/error cleanup resets that latch. The2026-11-07 fix routes both footer
Back and root Close keyboard callbacks through the same Escape owner. If native
GameMenu pops the mode after polled Back, the still-held return press may restore
only that empty owned host. A separate subsequent Escape exits the root normally. This narrow
native-pop recovery uses public UI only, not a global Cancel/input override.
Block background selection, purchases, navigation and zoom. Pending level rewards
preempt it; transitions cannot open it. Host close/load/foreign mode/render or
snapshot errors destroy its document and retain normal Interface ownership.
No whole-screen darkening. Remove Home reset guidance and the Activate Learn hint;
Home still resets graph zoom; E purchases eligible perks and Space opens All Skills.
This supersedes native Activate purchase and the temporary Backspace shortcut.
No balance/config, persistence, registration or external dependency changes.
[Acceptance](../KNOWN_ISSUES.md#character-sheet-inside-perks--2026-10-31).

Screenshot094/095 correction: OpenMW core.l10n returns a callable L10nContext
userdata. Invoke that context through its call interface inside protected error
handling; do not require Lua type 'function'. The latter incorrectly replaced
all translated headings, attribute names and bonus descriptions with em dashes,
while native record names/numbers remained visible. RU/EN model fixtures now
cover callable userdata and tables as well as ordinary functions. Debug profile
values remain independent from this presentation fix. Native recheck pending.

## Race preview camera and starting attributes — 2026-11-01

Historical ordinary-core contract, superseded on2026-11-08 by native-only race
entry. Preview/camera behavior below is retained only by the optional patched
engine companion; it is no longer an ordinary-core acceptance requirement.

2026-11-07 DECIDED / IMPLEMENTED: the optional live appearance editor waits
for the shared equipment owner to remove Boots before applying a beast race.
Footwear remains in inventory; returning to a humanoid does not auto-equip it.
All other equipment is preserved. [Contract](OPENMW_UI_EXTENSION.md#beast-race-footwear-during-appearance-editing--2026-11-07).

Updated: continuous wheel zoom replaces the two fixed plans. The existing
GLOBAL hold turns the actual player180° in ordinary and enhanced review, then
restores original facing. The enhanced race list fills available left-panel
height and shows ten races without scrolling at normal tall sizes. Controlled
native opening/actual turn TESTED; physical input, occlusion, restoration and
native save/load remain UNTESTED. [Current contract](OPENMW_UI_EXTENSION.md#wheel-zoom-expanded-race-list-and-reverse-facing--2026-11-01).

IMPLEMENTED in ordinary core and the generated optional engine companion.
Show all eight starting attributes through the canonical race calculator, next
to the existing boosted skills and racial prose. The chest-level camera uses
stable physics bounds, smooth race changes, drag/arrow orbit and full/waist-up
plans. Initial framing considers nearby actors without disabling the dock
script's guard. Scoped models pass; native occlusion, smoothness and physical
input remain UNTESTED. [Contract](OPENMW_UI_EXTENSION.md#stable-orbit-and-two-preview-plans--2026-11-01).

## Optional Lua world cards — 2026-11-01

IMPLEMENTED. The engine companion uses native focus and shared context_ui to
show a compact gold action/name/stat card. Existing context actions, lock tiers
and detected traps occupy that same card, through a renewable presentation
handoff; their mechanics stay unchanged. Normal damage and armor/weight/value
come from current inventory/Combat owners. Enchantment prose and debug rows stay
out of the world card. NPC race is replaced by name only after actual Dialogue
entry, saved per reference. Resource bars delegate their actor caption to avoid
unknown-name leaks. Scoped models and native RU NPC/name/weapon checks pass; other
native visual/input/save cases remain pending. [Contract](OPENMW_UI_EXTENSION.md#lua-world-cards-and-npc-introductions--2026-11-01).

## Optional native world tooltip suppression — 2026-11-01

IMPLEMENTED in the optional test engine/companion. Hide all native crosshair
object cards while retaining native GUI tooltips and focus/activation behavior.
A private PLAYER Lua API exposes the canonical focused object for the future
custom renderer; its two-frame suppression lease requires a live optional owner.
No replacement card yet and no core/third-party changes. Build and scoped checks
pass; native visual acceptance pending. [Contract](OPENMW_UI_EXTENSION.md#native-world-tooltip-suppression--2026-11-01).

## Optional engine UI experiment — 2026-10-31

DECIDED / IMPLEMENTED for the separately installed experiment. Since November1,
its full-body review directly edits race, sex, face and hair; these four controls
are TESTED in Russian OpenMW. Scoped engine/controller models pass; native
Continue, the complete intro and current-save reload remain UNTESTED. Keep
core/RequiemUI unchanged and usable without it. The modal cleanup
and capability live in the test engine; its generated race-preview integration
is a separate `extras/requiem_engine_ui` data root excluded from the main archive.
This supersedes older refusal statements only for the explicit experiment, not
the normal engine-independent startup path. The new private appearance API is
restricted to the early race hold and updates the actual body without resetting
mechanical state. Without it, the companion retains the native editing route.
[Canonical contract](OPENMW_UI_EXTENSION.md).

## Gameplay begins at paper pickup — 2026-10-31

DECIDED / IMPLEMENTED; scoped controller/progression/input/action/HUD models
TESTED / PASS; native fresh-game acceptance UNTESTED. Actual pickup of BOOK
`chargen statssheet` commits the already confirmed Requiem class profile through
RequiemLeveling.finalizeStartingProfileAtPapers(). Require native Inventory
permission and the book in the player's inventory: OnActivate enables Inventory
before taking it, so permission alone is insufficient. Apply starting attributes,
native/virtual skills, level/XP baseline and resources in onUpdate, then publish
the existing saved startingStatsApplied flag only after successful application.
Failures keep gameplay/XP gated and retry without changing the confirmed draft.

The same owner exposes side-effect-free isGameplayReady(): the saved commit or
native completion. chargen_progress is a stateless reader for existing consumers.
After the commit, ordinary mod actions (sprint/dodge, Guard/Ward, charges,
abilities, crafting shortcuts, Favorites and QuickKeys) and native/explicit
Requiem XP routes no longer wait for the exterior. Read live skills thereafter;
staged values must not hide earned progression. HUD starts from the committed
baseline, without announcing starting skill bonuses as level-ups.

All open-menu/custom-window/pause guards and per-key physical release latches
remain. Spell input additionally requires native Controls/Magic switches and
Magic-window permission during the unfinished tutorial. No native permission,
CharGenState, engine or external mod is changed. Native rest still waits for
CharGenState=-1. Console developer kit `lua requiemtest` retains full native
completion gating.

Mark the existing editor completed at the paper commit. Fund the existing five
starting perk points afterwards, retrying funding independently without opening
Perks. Native exit, giving the papers away and current save/load never reapply
starting stats or reset earned skills/XP/resources/perk purchases. No new saved
ledger, balance values or old-save migration. This supersedes the late-stat and
blanket pre-exterior gameplay restrictions in the older sections below.
[Checks](../DEVELOPMENT.md#gameplay-begins-at-paper-pickup--2026-10-31),
[native acceptance](../KNOWN_ISSUES.md#gameplay-begins-at-paper-pickup--2026-10-31).

## Starting-spell navigation and tutorial casting — 2026-10-31

DECIDED / IMPLEMENTED; scoped view/controller/shared-input models TESTED / PASS;
native visual/input acceptance UNTESTED. Starting spells
use the standard shared neighboring-title sectionTabs selector, matching class/
alchemy navigation: current school centered, previous/next clickable. Remove
boxed toggle styling and '+ ' prefixes; every selected school remains reachable
by cycling the same single strip. Back returns to the class skills page even
with incomplete spell choices, preserving applicable selections and native11
hold/owned pause. Continue still validates every school. This supersedes the
earlier no-Back/two-row presentation, not the mandatory completion requirement.
The irreversible sign-commit lock and exact partial retry stay unchanged.

Quick/prepared spell input gets a narrow early tutorial permission after native
Controls/Magic switches and the Magic-window permission are enabled. It no
longer waits for full CharGenFinished/exterior. Native UI modes, world pause,
class/race/starting-spell/sign/custom windows and held-until-release protection
still block casting. The later paper-pickup contract above unlocks ordinary
gameplay shortcuts and requires the committed profile for tutorial casting.
The existing shared SprintInput owner samples casting actions/physical Ready Use
with this policy; merely relaxing the controller would leave the old latch.
No location checks, native permission writes, engine/dependency changes or save
migration. [Checks](../DEVELOPMENT.md#starting-spell-navigation-and-tutorial-casting--2026-10-31),
[acceptance](../KNOWN_ISSUES.md#starting-spell-navigation-and-tutorial-casting--2026-10-31).

## Requiem native window theme — 2026-10-31

DECIDED / IMPLEMENTED; native resource/asset/widget checks and scoped Lua
consumers TESTED / PASS; live rendering/input UNTESTED. The user chooses the current Requiem
class/alchemy/perk style for all Interface Reimagined surfaces: dark borderless
panels, native readable typography and warm amber emphasis. Extend
`optional/requiem_ui`, preserving the existing core UI helpers and gameplay
controllers. The new theme supersedes IR appearance preservation for users
of this companion; the older IR adapter remains an alternative only.

The audited installed IR 0.6.7 changes 12 native layouts directly. Their Requiem
coverage keeps native names, widget types, client widgets, actions and layout
anchors; shared skins also cover ordinary dialogs and common controls.
The later split-dialogue design moves its caption above the topics. Five
native service and selection layouts now also use the
[floating window controls](#moving-and-resizing-floating-windows--2026-10-31).

| Native surface | Owner at the original theme release, before the independent window cutover |
| --- | --- |
| Dialogue | Native controller with Requiem disposition hiding and Persuasion clipping |
| Inventory | Inventory Extender; native layout remains available |
| Trade | Inventory Extender; native layout remains available |
| Magic | Magic Window Extender; native layout remains available |
| Statistics | Stats Window Extender; native layout remains available |
| Map | Native map, pins and navigation |
| Item selection | Native selection controller |
| Spell buying | Requiem's existing spell shop; native layout remains available |
| Merchant repair | Existing native service/controller |
| Travel | Existing native service/controller |
| Training | Existing native service/controller |
| Loading | Native splash/scene/progress controller |

Own native surfaces use the existing 0.60 shell and 0.50 selection overlay tokens;
text/icons are independently opaque. Preserve functional drag/resize/pin/focus
regions even where ornament is removed. Do not put a list fill over progress
bars or icons using shared MW_Box overlays. Preserve FullBlackBG semantics for
existing core tutorial notices, and MW_Dialog.Client for interactive messages.
Existing chargen, HUD mechanics and Lua gameplay windows retain their owners.

Inventory/Magic/Stats Extender windows use their own copied/private templates.
Their generic native frame, heading and button assets can be replaced through
the normal data-root resource mechanism. Their background opacity and text
colours remain inherited from their supported/native settings. None exposes a
whole-shell theme callback; do not patch BASE.window or mutate implementation
tables to force exact parity. This is a documented visual limitation, not a
reason to recreate their controllers or request an external patch.

The offline generator produces 91 files including 12 layouts, 12 shared XML
resources, 61 original geometric DDS replacements retaining native dimensions
and 6 owned surface/state/grip DDS textures. Pinned OpenMW 0.51 source snapshots, provenance,
license/notice and generator accompany the package; no IR pixels/source are
copied. Required named widget/Client/action geometry and semantic resource,
ownership/topic colours are retained. Native class/text/race/messages checks,
optional boundary/RU/EN parity and 209 registration paths pass. Existing Lua
navigation, selection/keyboard and crafting-availability consumers also pass.

The active profile already loads this optional data root last; it currently
contains no Interface Reimagined or old IR compatibility root. No launcher
configuration change is required here. For another installation, load the
companion after core and UI resource packs; disable IR and its old skin adapter
for standalone presentation. IR's separate font-alias settings are not replaced.
Removing only RequiemUI.omwscripts disables its convenience actions but does
not unload textures/layouts: remove the optional data root to disable the theme.
Both require a complete restart. Current saves need no new fields/migration.

[Installation](../../optional/requiem_ui/README.md),
[pending checks](../KNOWN_ISSUES.md#requiem-native-theme--2026-10-31).

## Perk navigation and quieter overview — 2026-10-31

DECIDED / IMPLEMENTED; scoped renderer/model/geometry/text/navigation checks
TESTED / PASS; native rendering/input acceptance UNTESTED. In a skill tree,
physical W/A/S/D duplicate Up/Left/Down/Right, including non-Latin keyboard
layouts. Modified direction chords do not navigate. Down or S from a lowest
node, with no lower candidate, returns to the overview through the existing
reverse zoom. Modal level rewards, transitions and foreign UI focus keep their
input guards; navigation never purchases a perk.

Opening any tree selects its lowest starting perk independently of catalogue ID
order or ownership, resets zoom and uses existing graph coordinates. All19current
trees have one root, also their unique lowest node. Equal-height future entries
use left-to-right then ID order. Remove the global constellation heading,
overview title/count and Combat/Magic/Stealth captions. Preserve the three rows,
skill names/current values, character header, tree heading and dependency lines.
No changes to perk requirements, balance, ownership or saved state.

The 2026-11-06 strip supersedes the earlier removal of the Activate hint:
purchase uses its exact controls label, not a guessed physical key. Keep the
remappable native trigger; no binding getter, caption macro or config scrape.
[Acceptance](../KNOWN_ISSUES.md#perk-navigation-and-activate-binding-hint--2026-10-31).

## Mandatory class starting spells — 2026-10-30

DECIDED / IMPLEMENTED; scoped PLAYER/GLOBAL/rules/view models TESTED / PASS;
native gameplay/input/rendering UNTESTED. After the normal Requiem class editor,
open a mandatory starting-spell stage in the same host before releasing native11.
One tab per unique magic school selected in Major or Minor, in stable school
order; specialization/racial bonuses and non-school magical skills add no tabs.
With no selected schools, skip the stage. Each tab requires exactly one public
implemented Novice native Spell from that school. Already-known spells remain
valid choices; private/test/unfinished/foreign-rank entries are excluded.

The list and description use matching translucent panels. Spell names in the
list and the selected heading show the first effect's icon, as in personal Magic,
with the school emblem as a fallback. The focused description wraps. The list
shows a scrollbar only when more offers exist below the visible area. The
footer counts completed choices across the required schools, with errors taking
precedence. The descriptions come from the spell shop. The later standard selector uses one neighboring-title row, with
all schools reachable by cycling it. Continue is inactive until every tab has a
valid choice. Back returns to class choices even when incomplete; no Close/Cancel
resumes gameplay or advances native11.
Escape/missing-host recovery retains the mandatory stage, native hold and owned
pause. Foreign Console/system focus is preserved. Save stage/choices/active tab
in the existing editor; known choices survive current save/load. Birthsign Back
can still revise class and reopen this stage, retaining only applicable choices.

Selections remain a draft until irreversible sign confirmation, before the
training-room Magic unlock. The existing GLOBAL sign transaction validates and
learns them before releasing13→15. Its existing receipt now binds sign/class/
choices and tracks partial/complete status; known spells are skipped, each add
is verified, retries/current saves cannot replay grants or change a partial
transaction. After submitting that final confirmation, editor class/sign choices
are locked and retry remains available on failure. No late full-chargen grant.

The profile-only debug editor and removed mastery-perk rewards stay unchanged.
Central chargen.startingSpells={choicesPerSchool=1,rank='novice'}. No new script
registration, native addon edit, engine/dependency change or old-save migration.
[Checks](../DEVELOPMENT.md#mandatory-class-starting-spells--2026-10-30),
[acceptance](../KNOWN_ISSUES.md#mandatory-class-starting-spells--2026-10-30).

## Skill values and removal of spell choices — 2026-10-30

DECIDED / IMPLEMENTED; actual renderer/owner/model checks TESTED / PASS; native
rendering/input UNTESTED. Every one of19overview tiles displays the current base
skill beside its name. Every opened tree shows a localized “Skill level” caption.
Use RequiemLeveling.getSkillBase, including staged class values/virtual skills;
smithing maps to armorer and enchanting to enchant. Native NPC getters are only
a fallback for real native skills; unavailable virtual values show an em dash.
Zero and values above100 remain valid. Refresh existing labels on the current
0.2s status tick without rebuilding the tree or resetting description scrolling.
Hide names/values behind the level-reward overlay as before.

Remove mastery spell-choice overlay, input branches and reward APIs/entitlements.
Perk purchase stays in its tree; reopening resumes no spell chooser. No change to
ordinary spell learning, already-known spells, perk requirements/effects or
level-up attribute/resource choices. Remove the free-spell promise from the
first RU/EN Magic tutorial popup; preserve Quick/Prepared/concentration/control
instructions and native timing. Own addons rebuilt; third-party files unchanged.
[Ownership](PERKS.md#novice-and-apprentice-spell-choices--2026-10-30).

## Tutorial text matches Requiem controls — 2026-10-30

DECIDED / IMPLEMENTED; scoped native-source/preservation checks TESTED / PASS;
in-game rendering/input acceptance UNTESTED. Reuse the existing own tutorial
builders and original message timing, changing only authenticated message text.

- CharGenDagger teaches discrete melee: release before full wind-up for Normal,
  hold through full wind-up for automatic Power; Power deals more damage and
  requires more Fatigue. Do not apply this explanation to bow draw.
- CharGenStuffRoom teaches activating a locked chest/door. Default selection
  takes a pick from inventory and allows changing it in the lock window; retain
  Cheap Tricks/Tower guidance and allow the manual-only tool setting.
- CharGen_ring_keley teaches supported Quick Cast with a weapon drawn, the real
  Morrowind Requiem → Spell Casting → Quick Cast binding, held preparation and
  release versus concentration. The later user request removes the mastery-spell
  promise; the first popup now only announces Magic-menu availability.
- Refresh food category replacement/raw meat, separate alcohol/intoxication and
  selecting/casting magical scrolls versus reading letters/books. Other audited
  movement/activation/light/rest/map/journal/papers/captain advice remains valid.
- Ring, StatsSheet and the existing owned ClassNPC menu hints use the native
  ^ActionMenuMode binding rather than literal right-click/B. Existing ReadyItem,
  ReadyMagic and Activate macros remain. Never invent ^ActionInventory.

Extend the existing tutorial-only writer to Dagger/StatsSheet; update ClassNPC
through its existing owned bridge builder, preserving all class/sign/seal/race
stages. All SCHD/SCVR/SCDT fields, script control bytes and unrelated addon records
remain exact. RU/EN and original PC/gamepad branches are maintained. Refresh
ready Reqtificator provenance after native addon changes; equipment stays equal.
No gameplay/config/save changes, external edits or new registration.
[Checks](../DEVELOPMENT.md#tutorial-control-text-refresh--2026-10-30),
[acceptance](../KNOWN_ISSUES.md#tutorial-control-text-refresh--2026-10-30).

## Mastery spell choices and revised tutorials — 2026-10-30

Spell-choice presentation and rewards are superseded/REMOVED by the later
[user direction](#skill-values-and-removal-of-spell-choices--2026-10-30).
Paper pickup still enables ordinary Perks access and funds five points without
automatic opening. CharGenStuffRoom retains Cheap Tricks/Tower guidance; Thief
rules are unchanged. Magic-menu availability and real casting guidance replace
the old constant-ring lesson, with no spell-reward promise. Preserve native
pickup/acknowledgment/menu gates and Fargoth/Azura story behavior.

## Native class input recovery and skill values — 2026-10-30

Historical ordinary-core contract, superseded on2026-11-08 by native-only race
entry. Preview/camera behavior below is retained only by the optional patched
engine companion; it is no longer an ordinary-core acceptance requirement.

DECIDED / IMPLEMENTED; scoped models TESTED / PASS, native input/rendering UNTESTED.
The user rejects limiting
appearance editing to one visit. When actual ChargenClass appears during race
review/editing, remove the Requiem overlay, restore camera/HUD and release only
our pause/host. Preserve the real native class mode and its buttons. Show a RU/EN
hint to use native Back, which closes ClassChoice and returns to RaceDialog.
Keep the dock hold until Back returns ownership or a native class route takes
over; on Generate/Pick/Create/name/later chargen routes release our controller.
Persist the current native-class recovery phase; do not replace an existing
native/foreign menu during load. Stale preview callbacks stay invalidated.

This prevents the Requiem input trap when the real class mode is observed. It
does not dismiss a native modal, repair OpenMW's creation stage or guarantee
repeated full-body review: Back → Race → OK can reopen ClassChoice. Already
orphaned native dialogs under an unrelated mode are not detected/repaired.
OpenMW/source patches and third-party files remain unchanged and unauthorized.

Skill values use fixed read-only paragraph viewports with right alignment and
central uiPresentation.chargen.racePreview.skillValueInset=12 logical pixels.
Retain the existing14px panel padding, giving at least26px from value viewport
to panel edge, plus a separate4px gap from skill names, in either column.
No gameplay balance changes or old-save migration.
[Checks](../DEVELOPMENT.md#native-class-input-recovery-and-skill-values--2026-10-30),
[acceptance](../KNOWN_ISSUES.md#native-class-input-recovery-and-skill-values--2026-10-30).

## Frontal race review and preview-first entry — 2026-10-30

Historical ordinary-core contract, superseded on2026-11-08 by native-only race
entry. Preview/camera behavior below is retained only by the optional patched
engine companion; it is no longer an ordinary-core acceptance requirement.

DECIDED / IMPLEMENTED for appearance changes and the initial Requiem review;
scoped UI/camera logic TESTED, native acceptance UNTESTED. Repeated native Edit
still has the ClassChoice modal KNOWN ISSUE below; do not mark that fixed.

Remove the selected race's left stripe entirely; selected text remains bright.
The list keeps the existing native selection and namespaced resource contract.
Delete the unused selection atlas. Preview now groups its body/footer and larger
information card around the screen center rather than anchoring the card to the
far-right edge. Central presentation bounds: scene1040×900, details480×620,
columnGap24. Names/values/body text use16px, headings18–20px. Show only skills
whose value exceeds balance.chargen.skills.base (currently5); omit unavailable
values and the empty skill section. The canonical19-skill calculator is unchanged.

Camera eye is exactly in front of the actor (frontYawDegrees0), without the old
physical sideways offset. Move the image with public projection offset instead;
convert logical UI points to physical pixels and save/restore that offset with
the existing camera snapshot. Frame all world-AABB corners, including depth and
rotated extents, using framingMargin1.12. Body, footer and card remain inside
logical/Retina bounds; dock guard/scenery occlusion needs native checking.

Initial review now opens BEFORE the native editor. Extend the existing own native
builder with a CharGenRaceNPC override in Requiem_RU/EN: at state30 keep SayDone
and state40 but replace EnableRaceMenu with the Requiem handoff. Preserve all
other script fields/stages/voice paths, including the original1.5s dock delay.
The existing GLOBAL bridge holds40→41 before offering Requiem_RacePreviewOpen;
retry until the PLAYER claims it and persist the offer/consumption receipt.
The PLAYER starts its view from the existing default appearance, and only Edit
opens native ChargenRace. Continue without editing is allowed; later native
ClassCreate supplies its own minimum creation stage, while Requiem final stats
retain the existing full-completion gate. No engine code is changed.

KNOWN ISSUE / user OBSERVED in screenshots088/089: on repeated native acceptance,
OpenMW spawns ClassChoiceDialog, then changing the mode leaves that dialog visible
and modal. The former fixture equated mode change with closing the native dialog,
which was insufficient. A separate reproducer now explicitly keeps the native
modal alive. Hiding alpha/controls cannot release its input ownership. The user
originally chose “Оставить OpenMW без изменений”. The later2026-10-31 request
authorizes only the separate optional [test build](OPENMW_UI_EXTENSION.md);
normal core keeps the existing native recovery. Initial-review
entry is solved in Requiem, but repeated native ClassChoice dismissal is not.
The later input-recovery contract above keeps its real Back button available
instead of placing the Requiem shield over that modal.

No race/class/perk balance, external edits or save migration. Current Requiem
receipts/snapshots remain mandatory. Native script additions require an owned
addon build and Reqtificator provenance refresh; equipment payload stays identical.
[Checks](../DEVELOPMENT.md#frontal-race-review-and-preview-first-entry--2026-10-30),
[pending](../KNOWN_ISSUES.md#frontal-race-review-and-preview-first-entry--2026-10-30).


## Alchemy selected ingredient panel — 2026-10-30

DECIDED / IMPLEMENTED; controller/actual shared layout models TESTED / PASS;
native rendering UNTESTED. Window order: ingredient choices → selected
ingredients → potion result. Reuse smithing’s selection-area appearance and
fixed122px two-column/four-card layout (44px rows/icon32). Selected cards show
full-inventory counts even when filtered out of the choice list; click removes
one choice. Move Clear to the selected header. Retain existing hover/knowledge
rules and reject pending/stale callbacks. Add RU/EN header text.

Result card is80px and its area112px: up to eight known effects plus value/weight
fit without hiding result facts to make room. Reduce inventory visible rows and
redundant hints on short screens; use76px minimum scrollbar space. A short but
wider main window uses one skill/cap metadata line. Main heights539 at800×600,
506 at960×540 and734 at1024×768/1600×900; right apparatus placement is unchanged.
[Alchemy contract](ALCHEMY.md#selected-ingredient-panel--2026-10-30).

## Smithing weapon summaries — 2026-10-30

DECIDED / IMPLEMENTED; scoped formatter/preview/controller models TESTED / PASS;
native rendering UNTESTED. Crafting/tempering weapon results and source-list hover
show the same compact facts as Inventory Extender: localized type, one ordinary
damage value, item value and logical weight. Omit AP, power/directional damage,
reach and condition in this smithing-only summary. Keep results always visible
and standard post-action notifications unchanged. Name/type wrap in80px result
cards; type is under the name, damage/value/weight beside it.

Reuse inventory_compact_stats.damageValue/weaponTypeName. Melee damage is the
largest Normal direction; bow/crossbow damage is the complete current shot with
compatible equipped ammo. Real objects preserve instance identity; crafting uses
its recipe record. Temper preview applies future/current multiplier before one
integer rounding. Generated variants preview the actual native result price;
protected original-ID items retain their inventory price. Weight is unscaled and
keeps IE two-decimal precision (e.g.0.05). No gameplay/transaction changes.

Shared picker weaponSummary is opt-in for smithing. Other item types and other
menus keep their existing metadata; IE retains its original melee type row.
External Inventory Extender code/resources remain read-only.

## Crafting companion tool windows — 2026-10-30

DECIDED / IMPLEMENTED; scoped controller/shared layout models TESTED / PASS;
native appearance/input UNTESTED. Replace
the centered alchemy apparatus modal and inline smithing hammer lists with
always-visible right-side tool windows, near the lockpick selector's screen edge.
Main recipe/ingredient controls remain interactive. Alchemy keeps one tab per
apparatus type; smithing creation/tempering show rich hammer rows and remaining
uses. Preserve all technical gates, nearby apparatus and selected-tool behavior.

Use item_picker_ui.rightToolLayout against the logical Windows viewport to keep
both windows inside the screen without overlap; reduce main visible rows and
wrap names on small viewports. Shared scrollbar pointer focus directs keys/wheel
to the intended list. Rebuild/close/load/foreign-mode handling owns both windows
and tooltip lifetime under the existing Interface owner.

At800×600, alchemy uses454×539 plus302×566; personal crafting uses454×541
plus302×392, tempering454×558 plus302×392. The gap is12px. Larger viewports
allow706px main /360px tool widths;960×540 and Retina logical bounds are covered
by actual-controller models without reducing text sizes globally.

Apparatus headers alone reserve37.5% of the strip for the centered active title,
with4px gaps and1px text insets. The normal360px pane keeps17/14px captions;
under300px strip width use15/12px captions to fit the minimum302px pane. Keep
full RU/EN names, allow multiword wrapping and preserve all other tab defaults.
This fixes user-observed clipping of «Кальцинатор» in screenshot091. Bundled-font
widths and controller models are checked; native corrected rendering UNTESTED.

Crafting material filters use shared centered-title/gray-neighbor sectionTabs.
User clarification on the same date supersedes the mistaken hover-only result:
keep icon/name/statistics visible in the shared resultCard. “Result popup” means
standard post-action success/failure feedback after Create/Improve. Always use
ui.showMessage with showInDialogue=false, including services above Dialogue.
Crafting has no embedded timed/accumulating notice; each confirmed response
reports its own batch and paid amount. Preserve the existing token deduplication.
Keep recipe availability, material requirements and action buttons visible.
Shared display cleaning removes underscore divider lines/runs from picker text
and hover prose without rewriting source strings or identifier underscores.
Shared item rows own their hover instance, so a late leave from a replaced row
cannot hide another row's current popup, including identical tooltip keys.

## Race selection and full-body review — 2026-10-30

Historical ordinary-core contract, superseded on2026-11-08 by native-only race
entry. Preview/camera behavior below is retained only by the optional patched
engine companion; it is no longer an ordinary-core acceptance requirement.

DECIDED / IMPLEMENTED; scoped model/layout checks TESTED; actual OpenMW camera,
input, skin rendering and dock timing UNTESTED. User explicitly chooses to hide
native race skills/powers in the appearance editor and show Requiem information
in the full-body review after real native acceptance. Live uncommitted native
race data is private; do not infer it from cursor/keys or show the previous race.

Native editor is680×600: original320px square head preview/sex/face/hair controls,
a centered race list with the shared0.60shell/0.50selection-area appearance and
selected text emphasis, plus Back/Preview (the newer pass removes the stripe). Keep required SkillList/SpellPowerList
and headers under a disabled invisible parent so C++ can fill them safely.
Their vanilla skill names/effect rows are never shown. The real native OK button
is fixed-size MyGUI::Button with its engine-supplied caption transparent and an
own localized child caption “Посмотреть персонажа” / “Preview character”. It
keeps the original acceptance handler; no synthetic click or appearance setter.

Own list resources are bundled in openmw_chargen_race.layout as a Resource file:
RequiemRaceChoice, RequiemRaceList, then the ResourceLayout named exactly that
filename. LayoutManager loads/registers these through ResourceManager before
instantiation. No global skin registry or third-party file is overridden. Keep
ListBox's Client/VScroll/SkinLine/HeightLine contract. The former MainSkin stripe/atlas is removed by the newer pass; selected text
states retain the native active indication.

After native acceptance, the PLAYER race owner shows the actual player using
camera.Static, framed from world bounding box, FOV/aspect and reserved UI areas.
A right panel shows the19 active Requiem starting skills and full text-only
racial traits, including active racial abilities. Read-only race_presentation
uses RequiemLeveling.previewRaceProfile (API13), which shares the final class
calculator but applies only base5 + native racial bonuses/virtual-source maxima,
before class/specialization/favored bonuses. No actor/progression/stat writes.
Known races reuse canonical racial_traits/ability_catalog prose; foreign extras
retain plain effect text. No effect icons or hover-only descriptions. Compact
skill columns leave a separate scrollable ability pane visible.

Edit Appearance restores the camera/HUD and reopens the native editor with its
committed choices. Continue restores them and releases the original dock flow.
The existing GLOBAL bridge holds only CharGenRaceNPC40→41 and returns41→40 with
timer0, preserving its original1.5s delay/speech; no native addon rewrite. Wait for
an acknowledged hold, including a request observed while native30 is becoming40.
The expected repeat-native ChargenClass mode is intercepted, but this does not
actually close the stock ClassChoice modal. User screenshot089 confirms it can
remain visible and block input; this is a KNOWN ISSUE, not native TESTED. Engine
changes were declined. Back to Name/foreign menus/error/inactive retain their
existing scoped handling.
Use a unique pause/camera-feature tag and restore only owned state; ordinary
Alchemy policy and other pauses stay intact. Current saves retain phase, camera
snapshot and hold transaction; stale replies cannot cancel a newer transaction.
The existing gameplay input owner blocks mod shortcuts throughout this UI.

Presentation tuning is centralized under uiPresentation.chargen.racePreview;
no race/class/perk balance, external edits, old-save migration or active game-save
writes. The fixed native editor requires680×600 logical viewport; the Lua review
adapts to logical/Retina views. Camera occlusion by the dock guard/scenery,
custom skeletons, fonts and small native editor viewports need live acceptance.
[Checks](../DEVELOPMENT.md#race-selection-and-full-body-review--2026-10-30),
[pending](../KNOWN_ISSUES.md#race-selection-and-full-body-review--2026-10-30).


## Probe choice without hover popups — 2026-10-30

DECIDED / IMPLEMENTED; actual chooser/shared-row model TESTED / PASS; native
acceptance UNTESTED. The user observed a probe tooltip surviving selection and
requests no hover popup in this chooser. Do not pass item/tooltip metadata to
its shared rows, so they install no hover callback that can recreate a popup
after closure. Retain icon, name, condition, count, selection, keyboard/scroll
and the existing equip/inspection transaction. Other item lists keep tooltips.

## Alchemy apparatus subwindow — 2026-10-30

The later companion-window decision above supersedes modal placement and its
Back/Escape-only return flow. Original implementation history follows.

DECIDED / IMPLEMENTED; controller/shared layout models TESTED / PASS; native
appearance/input UNTESTED. The user
replaces the four inline apparatus lists with an owned subwindow. Main laboratory
cards summarize the four selected tools; clicking one opens its type's tab.
Mortar / Retort / Alembic / Calcinator use the existing centered-title and gray
neighbor navigation. The active type presents normal rich item rows with icon,
full name and visible quality description, plus existing item hover metadata.
Selecting applies immediately and leaves the subwindow open for the other tabs;
Back/Escape returns to brewing with ingredient and apparatus choices intact.

Use the existing Interface/keyboard owner and a transparent full-viewport input
shield. Underlying recipe/filter/brew actions are blocked while tools are open;
keyboard/wheel operate the tool list. Hide stale tooltips and reject old callbacks
on tab/selection/rebuild/close/foreign-mode transitions, including paused frames;
current load/inactive cleanup removes transient windows. Keep logical viewport
sizing, legal nearby tools and all original quality/ownership gates. The main
window is at most906×696 (768×562 at800×600); the child is at most706×522 with five
rich rows. Small viewports reduce visible row counts while retaining text sizes
and scrolling. This is a presentation change; unified recipes, consumption and
smithing lists are unchanged.
[Checks](../DEVELOPMENT.md#apparatus-subwindow-and-test-tools--2026-10-30),
[native acceptance](../KNOWN_ISSUES.md#apparatus-subwindow-and-test-tools--2026-10-30).

## Alchemy tabs and vertical tools — 2026-10-30

DECIDED / IMPLEMENTED; scoped controller/layout models TESTED / PASS; native
appearance UNTESTED. Alchemy effect filters now use shared sectionTabs: current
title centered with smaller gray clickable neighbors, joined to the ingredient
list. No manual Potion/Poison toggle; the brewing result is classified from its
effects ([mechanics](ALCHEMY.md#unified-brewing-and-mixed-potions--2026-10-30)).
Strip underscore divider-only lines/runs from display captions without rewriting
canonical source prose or identifiers.

The inline alchemy and smithing lists and their dimensions below are superseded
by companion tool windows above; effect tabs remain current. Mortar,
Retort, Alembic and Calcinator previously each had a vertical list with shared
selection accent, hover descriptions and scrollbar. Preserve preferred/strongest
default, legal nearby-world apparatus and every quality/ownership gate. Tool-list
wheel scrolling must not scroll ingredients. Selection/filter callbacks reject
pending requests, foreign modes and stale layouts; hover never changes selection.

Alchemy derives fixed geometry from the Windows logical viewport, never Retina
backing pixels. Maximum906×722 uses four ingredient rows and three tool rows per
column. At800×600 it fits768×568 with two ingredient/tool rows and the same text
sizes; shared scrollbars reach the rest. Preserve40px effect navigation even in
the compact layout so long titles can wrap. Resize reflows the same menu; choice
changes do not change its outer size. Models cover800×600,1024×768,1600×900 and
Retina equivalents; native custom-font fit remains unconfirmed.

Smithing creation/tempering place five compact34px hammer choices beside required
materials in a fixed666×222px block, retaining the previous shell/footer and five
main rows. Per-tool suitability and hover requirements remain; a weak tool can be
selected but cannot bypass the authoritative craft/temper gate. Tool hover consumes
wheel input so the main list stays still. Processing and NPC services keep their
tool-free paths. No external edits or new UI save state.
[Checks](../DEVELOPMENT.md#unified-alchemy-and-tool-lists--2026-10-30),
[native acceptance](../KNOWN_ISSUES.md#unified-alchemy-and-tool-lists--2026-10-30).

## Perk attribute hover descriptions — 2026-10-30

2026-11-08 revision — DECIDED / IMPLEMENTED; six focused models/four changed-Lua
syntax checks and244 registration/package paths TESTED / PASS; native appearance
UNTESTED. All seven active attribute rows in the level-reward overlay show the
canonical RU/EN Attribute*DescriptionRequiem text followed by current numeric
benefits, one per line. Selected rows compare each benefit as before -> after;
deselect/reset restores the current values. The ordinary list still shows one
base-plus-draft attribute value: this revision changes only tooltip comparisons.

Extend character_attribute_presentation, retaining its attribute-only owner
fields and localized contribution templates. Character/Attributes uses the same
multiline templates for its current contributions. Reward projections call the
existing derived_attributes getters at the effective source value and value+1;
there is no second formula/config owner. Use the derived snapshot's source value
or native modified value, with the Movement-owned source Speed instead of the
hidden native adapter. Buffed attributes affect their own benefit; separate perk,
potion/equipment benefit totals are not folded in. Personality uses gameplay's
whole-point rounding and preserves Unavailable for its existing GMST conflict.
Post-chargen resource maxima are frozen and are not projected from attributes.

Reuse item_picker_ui.showTooltip and chargen presentation settings (500px width,
280px bounded scrolling body, 18/16px title/body), on the Windows logical viewport.
Cache one description per row/modal generation; pointer moves only reposition
the popup. Native row-to-popup focus transfer leaves the text reachable for
scrolling; genuine leave clears next frame. Revision/generation/row guards reject
stale callbacks. Rebuild, reset, selection, close and next-level handoff clear the
popup. Hover and all projections are read-only; spending/save behavior and
balance/config values are unchanged.
[Checks](../DEVELOPMENT.md#perk-attribute-hover-descriptions--2026-10-30),
[native acceptance](../KNOWN_ISSUES.md#perk-attribute-hover-descriptions--2026-10-30).

## Startup presentation and paper-stage perks — 2026-10-30

DECIDED / IMPLEMENTED; focused actual-controller/leveling/perk/public-UI/XML
models TESTED; native appearance, SCPT compilation, speech and fresh-game timing
UNTESTED. This supersedes the earlier late starting-point timing and MainMenu
host below; class/sign mechanics and native naming ownership remain unchanged.

- Native class naming retains hidden required LabelT and an own localized
  RequiemNameHeading (“Имя класса” / “Class Name”). Native name typing still
  inherits MW_TextEdit color; no raw fontcolour color override.
- Class Continue calls RequiemLeveling.stageClassProfile before releasing11→12,
  including a review after Sign→Back. The same saved owner exposes intended
  skills/resources to perk requirements/UI. Staging does not write native
  stats/XP; the later paper-pickup contract commits them after the sign step.
- After actual paper pickup and successful stat commit, grantStartingPerkPoints
  funds the existing idempotent pool. The later revised-tutorial request removes
  automatic opening; ordinary Perks access becomes available and the existing
  lockpick tutorial supplies guidance. Save tutorialPerksGranted with the current
  flow. A refused grant retries without duplicate funding. Perks needs
  Inventory while native chargen is unfinished; Stats alone is insufficient.
  Tab/navigation uses the same owner; ordinary hotkeys unlock at the same commit.
- After sign13→15, restore original Class2 voice/timer in15;16 waits SayDone,
  automatically enters17, then retains the native Stats/controls/tutorial route.
  No EnableStatReviewMenu or additional confirmation. Papers apply starting
  stats once; full completion performs no repeat grant/reset/notification.
- Birthsign remains one vertical list and fully visible canonical effect prose,
  now920×566 maximum with selected native square artwork above the text. The
  configured artwork maximum208 shrinks with logical body bounds. Normalize
  native texture separators/prefix and prefer DDS through VFS, as native code
  does; missing artwork leaves the text available. No copied game assets,
  effect icons, hover-only effects or changed sign mechanics.

Early editor host is now Alchemy with windows={}. MainMenu has no Lua window ID,
so that empty filter cannot hide it (the user's screenshot confirmed the leak).
Installed omw/ui.lua queues disabling Alchemy before pushing its native mode;
its disabled window skips onOpen and inherited setPtr/onFrame have no gameplay
side effects. Inventory permissions remain closed until native scripts unlock
them. Normal Requiem Alchemy is real-time, so acquire the builtin Pause event
under the unique RequiemChargenEditor tag only for the early editor. Release
that tag on close/inactive/current load and reacquire with the restored host;
foreign pause tags and modes stay intact. Finished debug profiles keep Interface.
All paused UI work remains onFrame; direct gameplay stats remain onUpdate.

Own MyGUI overrides also style native character-name input, race selection and
all three standard MessageBox layouts. Race is now680×600 with a320px square head
preview and separated race/appearance/skill/power areas. MessageBox keeps native
autosizing, timers, buttons/results and focus; common layout sharing extends
appearance to other native notices. Interactive roots retain MW_Dialog's native
Client required by C++ sizing, hide its inherited chrome with root alpha0, and
opt backdrop/text/buttons out of inherited alpha. Timed VBox keeps only its
message child so background decoration does not consume autosize flow space.
Interactive buttons are created as MW_Button
by C++ and retain that skin. No global skin/engine/third-party modifications.

The race editor/review is superseded by the2026-10-30 contract above. Full-body
post-commit review is now IMPLEMENTED / native UNTESTED. LIVE pending appearance
still belongs to native RaceSelectionPreview (head camera/private draft); public
camera movement cannot read/apply that pending race/sex/head/hair. A separate
NPC mannequin remains unused and would not solve final player application.
Follow-up automatic-arrow audit: a commit/reopen loop would provide updates after
individual face/hair changes, but the required native accept operation is not
exposed. Lua mode removal only closes/discards the draft; it does not invoke
onRaceDialogDone/selectRace. Public input has no native event injection; layout
properties/controllers cannot connect arrow clicks to the OK delegate. Installed
MyGUI ControllerRepeatClick emits its own unsubscribed C++ event, not native OK.
Thus automatic per-arrow commit remains unavailable through the checked mod-side
interfaces; an engine bridge applying the current native draft without advancing
chargen would enable that loop. Automatic per-arrow application is not implemented; the post-commit review above
uses a real native button, with no engine edits.
[Native commit/transition](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwgui/charactercreation.cpp).

The newer native editor is680×600 and can clip below that logical size. The
separate Lua full-body review adapts to the viewport; native acceptance remains
pending.

Native contract audit targets installed OpenMW0.51.0/f4bec41444:
[RaceDialog](https://github.com/OpenMW/openmw/blob/f4bec41444/apps/openmw/mwgui/race.cpp),
[private head preview](https://github.com/OpenMW/openmw/blob/f4bec41444/apps/openmw/mwrender/characterpreview.cpp),
[interactive sizing](https://github.com/OpenMW/openmw/blob/f4bec41444/apps/openmw/mwgui/messagebox.cpp).

[Checks](../DEVELOPMENT.md#startup-presentation-and-paper-stage-perks--2026-10-30),
[pending acceptance](../KNOWN_ISSUES.md#startup-presentation-and-paper-stage-perks--2026-10-30).


## Birthsign text presentation and tutorial navigation — 2026-10-29

DECIDED / IMPLEMENTED; real13-sign RU/EN, layout/lifecycle and tutorial navigation
models TESTED; native appearance/input and post-fix paper-stage acceptance
UNTESTED. The sign picker uses one vertical list and a separate full text pane.
Title is only “Знак рождения” / “Birthsign”; remove the subtitle, extra choose
heading, ability/spell rows, effect icons and hover instructions. Known signs
use the existing birthsign_catalog description with current balance parameters;
unknown native signs retain their record prose. No effect calculation is moved
into UI. The wrapped read-only text field keeps long prose scrollable. Row and
pane/footer geometry fit the tested640x480/800x600/1024x768/1280x900 logical
sizes and Retina backing. The same owner retains stage, Back, pending/ACK and
stale-callback protections. Remove the unused icon/tooltip renderer and caches;
class-choice hover descriptions are unaffected.

Native naming: the layout must not override TextColour with
`#{fontcolour=normal}`. MyGUI layout TextColour parsing receives this token raw,
while ResourceSkin1.1 expands tags. The actual installed parser turns the raw
token into RGBA0,0,0,0, making typed text transparent despite a correct native
commit. Inherit the normal color from MW_TextEdit instead; keep the flat panel,
engine EditName/OK and hidden native contract.

Optional Tab navigation now uses the existing bridge's UI permission query
`menuAllowed` / `isMenuNavigationAllowed` (RequiemSprintInput v6). It still
rejects any mode/pause/custom window, including a class/sign UI whose native
host is not yet visible. Only an explicitly gameplayOnly registered blocker is
ignored for native UI navigation: before paper commit chargen blocks gameplay
hotkeys, but not the Inventory/Journal permission that the tutorial already
unlocked. Native CharGenStatsSheet OnActivate enables Inventory; after taking
papers the selector follows those actual allowed windows and Controls, without
waiting for exterior/full chargen completion. Do not enable native permissions
earlier. Perks unlocks at the paper stage as described above; QuickKeys now uses
the same gameplay-ready boundary. No Stats-only pre-paper fallback is added. No new registration,
balance, native addon, saved fields or migration.
[Checks](../DEVELOPMENT.md#birthsign-text-and-tutorial-menu-access--2026-10-29),
[pending checks](../KNOWN_ISSUES.md#birthsign-text-and-tutorial-menu-access--2026-10-29).


## Class values and skill-page specialization — 2026-10-29

DECIDED / IMPLEMENTED; scoped preview/controller/shared-tooltip models TESTED;
native appearance UNTESTED. The class editor now has only Favored Attributes
and Skills, initially opening Favored Attributes. Specialization is selected
above the three corresponding skill columns on Skills; no separate page remains.
Retain the selected left stripe, fixed body/footer dimensions and all choice caps.

Every attribute and skill row shows one numeric value. During normal creation,
RequiemLeveling.previewClassProfile computes race/sex base values plus the draft's
favored, Major/Minor and specialization bonuses. Its calculator is also used by
applyStartingClassStats, so preview and final application share the same rules:
base/racial skills, strongest racial source for virtual skills, category/spec
bonuses, floor/cap and favored attributes. Preview performs no actor, progression,
profile or initialization writes and is available during unfinished chargen.
Actual paper pickup now applies the draft after native class/sign acceptance.
Profile-only debug editing
still uses applyStartingStats=false, showing current base values without adding
bonuses that its confirmation would not apply. Missing preview values show an
em dash. Selected values are bright; specialization also brightens affected skill
values even when those skills are not Major/Minor. Selection changes recompute
from the same baseline rather than accumulating bonuses.

The real 19-skill layout is 814x262: a 20px Specialization label, three 266x34px
buttons at y=24 with 8px column gaps, then the 196px grid at y=66. Choice/value
cells are 210x26 with a separate 36px Major/Minor role; favored rows stay 320x28.
Both pages retain their 350px body and 278px choice viewport. Initial/reset entry
is Favored Attributes; normal staged class/sign flow and current saves remain.

Hover title/body text grows to 18/16px, with a 500px popup width and 280px
paragraph body. Shared tooltip defaults for other menus stay 15/13px. Remove
underscore separator-only lines and whitespace-delimited runs from generated
display text; preserve actual class names, identifiers and canonical source
prose. The user explicitly defers editorial review of descriptions to a later
task; this change does not rewrite their meaning.
[Checks](../DEVELOPMENT.md#class-values-and-skill-page-specialization--2026-10-29),
[native checks](../KNOWN_ISSUES.md#class-values-and-skill-page-specialization--2026-10-29).

## Class choice descriptions — 2026-10-29

DECIDED / IMPLEMENTED; focused shared-tooltip and actual class models TESTED;
native appearance/font fit UNTESTED. Hovering a specialization, favored attribute
or active skill in the class editor shows its title and description. Reuse the
canonical Attribute*DescriptionRequiem strings for all eight attributes and
skill_model.activeDefinitions.description for all 19 skills, including native
records and Requiem virtual/Smithing overrides. Three RU/EN specialization texts
explain their focus, higher starting skills and faster progression without
inventing a relative XP percentage. No mechanics or selection rules change.

Extend item_picker_ui.showTooltip with optional description, descriptionHeight,
layer and logical viewport. It uses the existing perk_text_layout.paragraph for
native wrapping and literal-hash escaping; ordinary item tooltips keep their
existing rows/default layer. The class passes its own layer above InputBlocker
and the layer's logical dimensions, including on Retina displays. Its configured
width is 500px and description body height 280px under uiPresentation.chargen;
its title/body text sizes are 18/16px through opt-in shared typography fields.
The shared helper bounds the popup to the supplied viewport and refreshes its
cached layout when size, layer or description changes. Full text is retained;
actual fit of long descriptions and custom fonts requires native verification.

The existing class choice-button renderer attaches mouseMove/focusLoss only
when description text is present. Hover never changes a draft. Destroy/rebuild
clears the shared tooltip; generation checks prevent stale hover or focus-loss
callbacks from restoring or hiding a newer tooltip after tab/choice/reset/close.
No parallel tooltip owner, native/third-party edits or new save fields.
[Checks](../DEVELOPMENT.md#class-choice-descriptions--2026-10-29),
[native checks](../KNOWN_ISSUES.md#class-choice-descriptions--2026-10-29).

## Shared selection surfaces — 2026-10-29

DECIDED / IMPLEMENTED; focused helper/consumer models TESTED; native appearance
UNTESTED. The latest screenshot feedback reverses the earlier contrast rule:
selection areas are moderately denser than their surrounding windows. The user
rejected an overly strong contrast. `item_picker_ui.selectionAreaAlpha()` /
`area()` share `uiPresentation.itemPickerAreaAlpha=0.50`; the outer window uses
`uiPresentation.flatPanelAlpha=0.60` through `ui_style.flatPanelAlpha()`. The
selection overlay composes over the shell: 1-(1-0.60)*(1-0.50)=0.80 effective
opacity, compared with 0.60 outside the list. Do not compare the two raw alpha
values as if the surfaces were separate. Only backgrounds change; text, icons
and selected/disabled states retain their opacity.

Crafting, alchemy, cooking, enchanting, tempering, class choices, the Birthsign
list, level-reward choices, spell buying, teleport destinations, contextual
choices and the lockpick selector use the shared selection surface. Preserve
row geometry, scrollbars, callbacks, pending gates and input owners. The active
page title in the shared navigation has the same selection background as its
page; neighboring titles keep the outer-window background. Class name,
Birthsign details and the class editor's enclosing panel have no additional
fill. Enchanting's locked explanations, recharge result and disenchant preview
are transparent over the shell; other explicit 0.30 result previews stay lighter
than selections. The optional Requiem UI Favorites shell now reads the shared
outer alpha independently from its shared list alpha.

Remove the full-screen dimming Image from the class/Birthsign editor. Keep its
transparent Widget host, mouse event shield, viewport positioning and existing
input lifecycle. This does not change other modal owners or external menus.
Native/third-party menus, retired renderers and the constellation graph remain
outside the shared list rule. No external dependency, gameplay, localization,
registration or save-schema changes.

[Checks](../DEVELOPMENT.md#class-alignment-and-selection-contrast--2026-10-29),
[native acceptance](../KNOWN_ISSUES.md#shared-selection-surfaces--2026-10-29).

## Inventory crafting entry points — 2026-10-29

DECIDED / IMPLEMENTED; focused menu models TESTED with mocked APIs; native
OpenMW / Inventory Extender behavior UNTESTED. Using a filled soul gem or an
alchemical apparatus closes inventory before the existing Requiem menu opens.
Explicitly clear the UI mode before acquiring the empty Interface host: replacing
an already active Interface with another window mask can leave registered
inventory windows visible. NPC enchanting keeps its existing Dialogue stack.

Using a configured smithing hammer closes inventory and opens the existing hub
with Craft / Temper / Process resources, regardless of the portable-hotkey setting.
The hub retains its existing deferred host and close lifecycle; closing a custom
menu does not reopen inventory. No new window owner, dependency edits or gameplay
balance changes. [Crafting contract](CRAFTING.md#inventory-hammer-menu--2026-10-29),
[native checks](../KNOWN_ISSUES.md#inventory-crafting-entry-points--2026-10-29).

## Visible section navigation — 2026-10-29

DECIDED / IMPLEMENTED; focused shared-helper and actual consumer models TESTED;
native RU/EN appearance, pointer targeting and font/scale fit UNTESTED. The user's
latest choice supersedes both the filled-list and outlined-tab appearance:
show the current page title in the center, with the previous and next page names
to its left and right. The current title is light and 17px; neighbors are gray
and 14px, still clickable. The active title's full slot has the same black
background as the selection body, using `selectionAreaAlpha()` with zero
padding. Neighbor slots remain unfilled. No arrows, outlines, selection stripes
or underline separators. After switching, the newly selected title and its
background stay centered.
Three or more pages use cyclic previous/current/next order. Two pages have only
one distinct neighbor: right of the first or left of the second, without a
duplicate label. A one-page header contains only its centered title.

`item_picker_ui.sectionTabs` handles presentation and dispatches the selected id
to the existing controller. Current-tab, right-button and disabled clicks are
no-ops. Class drafts and enchanting components, cursors and scroll offsets stay
with their current owners; pending crafting rejects queued tab callbacks.
W/S, arrows and Enter retain their existing item-list roles. Presentation values
are centralized in `balance.uiPresentation.sectionTabs`: activeTextSize=17 and
neighborTextSize=14. Neighbor gray reuses the existing shared gray text color,
without disabling the click. Closed mode switches retain activeAlpha=0.18,
inactiveAlpha=0.08, borderAlpha=0.45 and activeBorderAlpha=0.95; page navigation
does not use those mode-switch fills/outlines. Its active background reuses the
selection-area alpha, with no separate opacity setting. The obsolete
inactiveInset is removed.
No gameplay balance, permissions or save-schema changes.

The class editor heading is only “Создание класса” / “Class Creation”. Below
it, show the actual native class name without the redundant “Class Name” label
or the explanation that naming happens in the native editor. The name block is
34px high (26px text plus 4px top/bottom padding); native name ownership and
normal/debug profile flows remain unchanged.

The class editor shows Favored Attributes / Skills. Specialization is selected
above its matching skill column inside Skills, with the ordinary left stripe,
shared selected text color and subtle fill. All three controls use the existing
makeChoiceButton path. Attribute/skill choices include live numeric previews.
Its eight favored attributes form one centered vertical list: 320x28px rows, 3px gaps,
245px total. User feedback identified movement between the old 350px and 392px
pages and crowded text around navigation. Both current pages reserve the same
350px body through one local `classPageBody` renderer. Navigation is 40px high,
with a 16px gap before the body. The combined block has a fixed 406px height and
top alignment, preventing content length from moving navigation or the footer.
Remove duplicate Specialization/Favored headings inside the page; the centered
navigation title supplies the section name. Each body has 12px padding and a
fixed 278px choice viewport. Center the choices horizontally and vertically in
that viewport; keep the explanatory hint in its own 36px wrapping slot BELOW
the choices, separated by 12px. The choice center and hint position stay fixed
when the number of rows changes. The full 19-skill catalog occupies a 196px
grid; specialization controls and grid together fit in 262px. The two-attribute
cap and toggle behavior remain.

Screenshot084 exposed an 84px logical left offset of navigation and choices
relative to the class-name axis. OpenMW Flex uses `align` for its main axis and
`arrange` for its cross axis; the old model had these reversed. The vertical
editor/page/content hosts now use align=Start / arrange=Center. The class-name
content explicitly occupies 1068x26 at the default window width, with 8px side
and 4px vertical padding. The remaining actual class name, navigation, choices,
bottom hint and counts share one horizontal center. The corrected model calculates those
positions using the native axes; its previous passing assertions did not prove
horizontal alignment. Native verification of this fix remains UNTESTED.

Move global selection counts below the body with a 16px gap and regular 15px
text, separating status from navigation. The editor remains 470px high, with
446px content and 12px top/bottom padding; the outer class window stays 1120x820.
Presentation settings are centralized under `uiPresentation.chargen`:
classPageHeight=350, classNavigationHeight=40, classSectionGap=16. The page uses
the same `item_picker_ui.area` surface as enchanting; its enclosing editor is
transparent to avoid stacking another inner tint. This local refinement
preserves the shared navigation and the accepted enchanting layout.
[Class geometry checks](../DEVELOPMENT.md#stable-class-pages--2026-10-29),
[native recheck](../KNOWN_ISSUES.md#stable-class-pages--2026-10-29).
Only `chargen_post_editor` owns this normal/debug UI; the inactive legacy layout
inside `class_profile_ui` does not become another editor. Normal Birthsign/Back,
reset, confirmation and current save/load keep their existing flow.

Enchanting shows Item / Soul Gem / Effect; recharge shows Enchanted Item / Soul
Gem, using 40px navigation. Headers match the 666px list width and join the 286px list
without a gap in a 666x326px block. The effect's Enter hint occupies the existing subtitle line.
Creation now uses the larger item-card defaults described above; the ordinary recharge shell grows from 610 to 622px high
to fit navigation and bottom controls. The locked recharge shell stays unchanged.

Historical alchemy controls below are superseded by the2026-10-30 effect tabs,
vertical tool lists and unified brewing route above. Alchemy shows ingredients,
apparatus and result together. Its former
180x32px footer slot contains a closed two-segment Potions / Poisons mode switch
instead of one cycling button. This uses `sectionTabs` with `variant='toggle'`
and gap=0: both segments keep all four edges, distinct from the text-only page
navigation. The 706x756px shell and ingredient selection/cursor remain.
Cooking has no page sequence. Effect/material filters and apparatus/hammer
cycles retain their existing controls. No external dependency edits, new saved
fields or old-save migration.

[Checks](../DEVELOPMENT.md#visible-section-navigation--2026-10-29),
[native acceptance](../KNOWN_ISSUES.md#visible-section-navigation--2026-10-29).

## Gameplay shortcuts outside menus — 2026-10-29

DECIDED / IMPLEMENTED; focused gate, hotkey, combat and casting models TESTED;
native gameplay, text entry and RU/EN menu acceptance UNTESTED. All twelve core
configured actions, optional Favorites/open/assignment keys and the optional
configured CloseMenus action are suppressed in every UI mode. This includes
unknown/future modes and menus that leave the world running. Unfinished native
chargen is also protected during gaps before the saved paper-stage commit. Closing a window
with the same mod hotkey is superseded by this user's all-menus policy.

`gameplay_input.lua` leaves native input untouched and delegates its shared
held-key state to the existing `RequiemSprintInput` PLAYER interface v6. OpenMW
attached scripts have separate require caches; a helper-local latch alone is
insufficient. The bridge samples registered Boolean actions and physical default
readers on every onFrame, including paused console/chargen frames. Consumers
also recheck live mode so a menu opened later in that frame blocks stale input.
Shared item-picker, perk-owner and active class-editor queries cover custom
windows before Interface becomes visible or while its host is restored.
Each held action remains consumed until physical release after menu
entry; default physical readers have separate latch keys from Boolean actions.

The later paper-stage contract unlocks ordinary actions after the committed
starting profile. Tutorial casting still requires native Magic-menu/control
permission. Shared SprintInput API6 classifies casting action/physical
readers so generic blocked consumers cannot relatch permitted spell input.

Quick/prepared spell input, Guard/aim, sprint/dodge, abilities, portable smithing,
enchanting/cooking, staff casting, offhand throwing and the contact-debug marker
use the gate. Entering a menu cancels active preparation/channel input through
existing owners, refunding uncommitted reservations once. It must not interpret
blocked input as release, spend/release a queued cast, or restart an old hold
on closing. Prepared Use preserves its upstream held latch even if the menu
opens between native binding resolution and the controller frame.

UI navigation remains active: text/editing, remapping/capture, mouse, arrows,
Enter/Escape, owned menu callbacks and native Inventory dismissal. Optional
native Journal/QuickKeys triggers cannot open another window over a foreign
menu; tutorial Inventory/Journal follow already-unlocked native permissions
through the separate UI gate above. Their ordinary close paths remain. Default physical Tab stays
UI dismissal; a deliberately assigned extra CloseMenus mod action is suppressed
inside menus, with no substituted Tab fallback for that assignment. This
supersedes the earlier configured-close/toggle behavior below. Existing service
APIs still open their intended windows; no third-party key owner is changed.

No new script registration, settings, balance values or saved fields. Existing
RU/EN close-key help explains the new suppression; current save/load uses the
existing lifecycle. No old-save
migration. [Checks](../DEVELOPMENT.md#menu-safe-gameplay-input--2026-10-29),
[native acceptance](../KNOWN_ISSUES.md#menu-safe-gameplay-input--2026-10-29).

## Level rewards and character summary — 2026-10-29

DECIDED / IMPLEMENTED; focused core/bridge/rendering/consumer models TESTED;
native gameplay, RU/EN appearance and input UNTESTED. The old `levelup_ui` modal
renderer is removed. Its existing PLAYER host retains native sleep interception
and hands pending rewards to the sole `I.RequiemPerkMenu` owner, waiting for other
menus to close. XP readiness alone still does not commit/open a level.

2026-11-08 character-level meter — DECIDED / IMPLEMENTED. Replace only the
header's thin character-XP strip with the common core resource_meter skin:
bronze inset frame, dark track, gold fill and bright upper highlight. Retain
355px design width, increase design height8→18, scale all skin parts with the
menu and move the sleep-readiness caption below it (design y123→135). Keep
the existing level/XP captions and0.2s live status refresh; update fill/highlight
in place using the inset width, hiding both at zero. Hide the entire meter with
the Character overlay. All skill-progress bars remain unchanged. No optional
HUD dependency, XP calculation, balance/config or save changes. Two Lua syntax
checks and three Perks renderer/model/geometry suites TESTED / PASS, including
logical Retina sizes640–2560, empty/partial/full XP and overlay visibility.
Native visual acceptance UNTESTED.

The later2026-11-08 requests also remove the numeric XP row (meter y75, sleep
caption y103) and apply this skin to skill bars; see the
[current skill-meter contract](#skill-progress-and-level-increase-notification--2026-10-31).

Vanilla flash fix: enumerate `I.UI.WINDOW` without assuming a plain Lua table.
OpenMW exposes this collection as iterable read-only userdata; rejecting it
previously skipped registration and left the native dialog visible until the
0.20s mode poll. Register `LevelUpDialog` through the existing public
`I.UI.registerWindow` at startup, disabling its vanilla renderer before sleep.
The show callback queues the existing handoff for the next update, bypassing the
idle poll delay. Table/userdata startup and first-frame callback models TESTED;
visual absence of the flash after an OpenMW restart remains UNTESTED. No engine
or third-party code edits; unsupported UI APIs retain the existing fallback.

User refinement: pending rewards now open a centered modal ABOVE the ordinary
All Skills overview; the earlier embedded reward page is superseded. The perk
page and live character header remain visible behind a dim input shield. The
modal uses the current class editor's shared `ui_style.flatPanelTemplate`, native
textHeader/textNormal and existing section/selection opacity. Reset/Close/
Confirm now use the physical-action strip; allocation controls stay inside.
The current seven active attributes form one centered vertical list,
superseding both the two-column layout and the mistaken horizontal row. Each
compact row shows its full localized name on the left and value on the right.
The centered rows are320px wide, bringing the aligned value column closer to
the labels while retaining full RU/EN names and the existing font size.
Beneath the list, Health, Fatigue and Magicka form a second centered vertical
list. The2026-11-08 user revision replaces the horizontal cards: both lists now
use one choice renderer with320x28 design rows,30px vertical pitch,16px label/value
text and identical typography, column widths, alignment and selection accents.
Names are left-aligned and values use the same right-side column as attributes.
The resource panel shares the attribute panel's x/width; extend its height to144
and move the allocation hint below it, retaining the880x750 modal bounds.
The RU/EN heading says “Увеличить на {value}” / “Increase by {value}”, with the
increment read from the existing balance config; no “Resource” category label.
This layout revision is IMPLEMENTED; two syntax targets and the actual renderer/
level-reward models TESTED / PASS at640–2560 logical widths and Retina backing
sizes. Native RU/EN appearance/input remains UNTESTED. Reward quantities, mutual
resource selection, Reset/Confirm and current-save behavior are unchanged.
Reset, Close and Confirm remain inside the dialog. Attribute rows use the
shared `item_picker_ui.selectionSlot`/accent, with white selected labels/values. Click to
select, click again to deselect; at most two different rows, +1 each. Plus/minus
controls are removed. While the modal is present, hide skill names above the
constellations and Combat/Magic/Stealth headings; keep the stars/header in place.
Restore those captions after the final confirmation. RU/EN hints explain selection.
Show only one preview number per attribute/resource: permanent base plus the
current draft (+1 or+5), white when selected; deselection restores its base and
normal text color. No old/new pairs or arrow glyph. These are temporary previews,
not writes until confirmation. The dialog now has a native reflection above the
choices; its maximum logical size is880x750, scaling down with20px margins
independently of the full perk page.
Mouse clicks outside, underlying navigation/Close, wheel and Activate cannot
operate perks while rewards are pending. Two different attributes receive +1 each; one
resource gets +5 maximum. No attribute cap100 is introduced. A complete draft is
validated by `RequiemLeveling.applyLevelRewards` before any spend. Permanent
changes stay in leveling; drafts are temporary and clear on closing/loading.
Invalid/incomplete/stale selections cannot partly consume the reward. Confirm
removes the overlay, revealing the usable All Skills page in the same Interface
instance after the final reward; it buys no perk. If carried XP is sufficient,
confirmation prepares the next single-level reward and rebuilds a fresh modal
instead. Its heading shows the new level and selections start empty. Old modal
callbacks are bound to their level and cannot act on the next dialog.

Esc/the modal Close dismiss the whole owned window without spending pending
rewards; reopening Perks shows the overlay again.
The sleep bridge does not force an immediate reopen loop after dismissal.
Current load reoffers pending rewards. Another level remains blocked until the
existing reward is spent, then the same leveling owner commits at most one next
ready level. One sleep therefore starts a sequence of separate dialogs, rather
than requiring another sleep for every accumulated level. Never combine awards
into a pool or grant multiple levels from one confirmation. Current XP/pending
state suffices to resume; no extra queue/save fields. No pending reward means
XP alone cannot enter the sequence. Explicit debug commit follows the same route;
normal entry still requires sleep. No second menu/purchase owner.

Every page shows level, a horizontal XP bar (clamped0..100%, full surplus still
shown numerically), the sleep-ready hint, the live perk-point pool and native
current/maximum Health, Fatigue and Magicka. Maximum is base+modifier, including
equipment/active effects; reward previews use the authoritative permanent base.
Status refreshes in place while open, without rebuilding a selected description
or losing its scroll. The header shares logical/Retina scaling and RU/EN text.

Each committed level now grants one perk point via the existing currency owner;
see [ownership](PERKS.md#level-earned-points--2026-10-29). No save schema/migration,
registration or external changes. Overlay/guard/scale models pass; the new
appearance and hit-testing still require native RU/EN acceptance. No game/save
was changed. [Checks](../DEVELOPMENT.md#unified-level-and-perk-window--2026-10-29),
[pending acceptance](../KNOWN_ISSUES.md#unified-level-and-perk-window--2026-10-29).

## Level-up reflections and separator policy — 2026-10-29

DECIDED / IMPLEMENTED; actual renderer/lifecycle model TESTED; native RU/EN
font, imported messages and pointer/scroll presentation UNTESTED.
Read `Level_Up_LevelN` for the already committed Requiem level through the public
`core.getGMST`, then `Level_Up_Default` if absent/empty. This matches the native
[OpenMW LevelupDialog lookup](https://github.com/OpenMW/openmw/blob/master/apps/openmw/mwgui/levelupdialog.cpp).
Texts follow the installed game's imported language; no copied message catalogue
or external config/mod edits. If neither native setting is present, use a short
original Requiem reflection localized in RU/EN, explicitly not a copied vanilla
quote. The current local top-level config contained no direct Level_Up rows;
this alone does not establish the effective merged native settings.

A read-only native TextEdit viewport keeps long translations reachable. Reuse
its independent Element across selection/live header updates to preserve scroll;
recreate on level/scale/text change and destroy on confirmation/close/failure.
No game-state or message persistence is added.

User-wide UI direction: do not use underscore strings or typographic horizontal
rules as separators in new/reworked interfaces. Prefer spacing and grouping.
This pass removes decorative header/footer/button rules in the perk window and
replaces middle-dot separators in its captions with ordinary punctuation.
Functional XP bars, prerequisite links and shared vertical selection accents
remain. Other menus are not redesigned as part of this local change.

## Level-up test command — 2026-10-29

DECIDED / IMPLEMENTED; focused progression/complete UI model TESTED; native
console, sleep and window appearance UNTESTED. The user requests level XP for
testing the reward menu without changing skills. The existing PLAYER interface
`I.RequiemLeveling` v11 exposes `debugAddLevelXp(amount)`. With no argument it fills
only missing XP to the current threshold; a finite non-negative amount adds that
much XP through the existing owner. A confirmed character profile is required.

The helper updates the native readiness bridge and existing RU/EN notification
immediately, while preserving skills, historical maxima and pending rewards.
It does not commit a level or change the ordinary sleep requirement. For an
explicit console test, the existing `commitReadyCharacterLevel()` can commit a
ready level and let the reward modal open above Perks when other menus close. Its existing
one-unspent-transaction guard remains. The modal still grants two distinct +1
attribute choices and one +5 resource choice; this is real progression, not a
preview. No new state, old-save migration, gameplay debug toggle or balance.

[Commands and checks](../DEVELOPMENT.md#test-character-level-xp--2026-10-29),
[native acceptance](../KNOWN_ISSUES.md#test-character-level-xp--2026-10-29).

## Four-direction navigation with Perks — 2026-10-28

DECIDED / IMPLEMENTED; focused navigation/real perk-owner models TESTED; native
appearance/input/handoff UNTESTED. User accepts the four-direction selector and
replaces Character with Perks: Up=Perks, Left=Magic, Right=Inventory, Down=Map.
A fresh arrow press opens its destination immediately, without Enter. No fifth
sector; Favorites retains its own configured shortcut (initially Q). User's
2026-10-29 refinement also maps W=Perks, A=Magic, D=Inventory, S=Map. A key already
held before opening cannot choose until released and freshly pressed; modifiers
and repeats remain guarded.

Presentation follows the inspected UiModes composition: a compact centered
360x360 logical soft dark cross, an empty center and four native textNormal
captions. Available captions inherit the native font/color; hover is orange,
unavailable choices muted. No footer hint, separate gold arrows, center marks or
rectangular highlights. Requiem owns its original generated transparent texture
(`textures/RequiemUI/navigation_cross.png`); third-party assets/code stay read-only.
2026-10-29 screenshot076 exposed default Text autoSize ignoring the authored size,
so text sat at the top-left of each target. Captions now explicitly set
autoSize=false and center both axes on the visible arrow bodies: (180,86),
(86,180), (274,180), (180,274) at logical360x360, with disjoint click rectangles.
[Native Text sizing contract](https://openmw.readthedocs.io/en/openmw-0.51.0/reference/lua-scripting/widgets/text.html).
Four disjoint click targets retain localized captions and mouse hover. Hover
changes colors in place, preserving a queued click callback. Click opens; Enter
may confirm a hovered target but has no default/previous selection. Tab/Esc close.
Retain logical Windows-layer sizing, held-opening-key latches, queued Inventory
opening, stale-generation guards, native takeover detection and shared keyboard
focus. Both the older rectangular list and geometric-arrow presentation are
replaced, not kept in parallel. Focused navigation/closer/settings models and
optional package/resource/RU-EN checks PASS; native styling/input remains UNTESTED.

Direction input combines onKeyPress with per-frame physical rising-edge polling
through input.isKeyPressed. Both use the SAME held latch, including the snapshot
at show(); preserve modifiers, availability and current focus checks. Poll only
while the selector exists, after closer/queued opening and current-mode checks;
never send a polled direction into a different menu. This addresses the verified
engine boundary where active GUI text input consumes printable KeyPressed events
but arrows may still reach Lua. It does not establish the trigger for every
reported episode. SDL scancodes are physical; RU/EN layout alone is not the cause.
The installed UiModes already polls physical input, so its similar reported
symptom is not diagnosed by this finding. External mods/engine remain unchanged.
[OpenMW0.51 input consumption](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwinput/keyboardmanager.cpp#L28-L59).

Perks calls the existing core `I.RequiemPerkMenu` interface only after releasing
the selector's Interface and rechecking the current mode. Availability requires
native Stats permission, an enabled constellation window and confirmed character
profile. The public owner remains the registered perk_stats_autopen PLAYER host;
the optional mod does not instantiate the renderer. Refused/failed opening can
restore the compass only if no new foreign mode exists. Dedicated perk action
and debug event keep their existing routes; explicit Up selection is not an
Inventory/Stats auto-open. Every successful perk opening shows All Skills.

The initially deferred character summary is now IMPLEMENTED by the2026-10-29
level-reward pass above: level/XP and live resources in the same perk window.
The four-direction navigation itself still only hands off to that owner.

## NPC facing during dialogue — 2026-10-28

DECIDED / IMPLEMENTED; focused models TESTED; native gameplay UNTESTED.
After disabling UiModes the user requests turning NPCs toward the player when
spoken to. This is core gameplay behavior: the existing dialogue-service PLAYER
host sends a short renewable conversation request to the existing NPC observer.
Only an actual Dialogue entry supplies the actor. Dialogue beneath barter,
native services and custom service Interface panels retains the interlocutor;
closing/replacing that stack releases it. Existing Smithing/Enchanting redirects
and their actor arguments are preserved. No input, camera, layout or pause-policy
change; no dependency on Requiem UI being enabled. With either UiModes content
entry active, its original NPC facing remains the sole writer.
[Control ownership, tuning and save behavior](STEALTH.md#face-the-player-during-explicit-dialogue--2026-10-28).

## Optional Requiem UI boundary — 2026-10-28

The 2026-10-31 extension also places the native visual theme in this same data
root. Gameplay ownership and the following script boundary remain unchanged.

DECIDED / IMPLEMENTED; scoped models TESTED; native startup, Tab opening with
tabToClose and Enter-to-Inventory TESTED in OpenMW0.51; remaining enable-disable/
window/input/current-save acceptance UNTESTED. User separates convenience UI
from windows needed by Requiem gameplay. The companion contains Favorites,
the preliminary native-window selector and configurable menu dismissal.
The new dismissal owner is native UNTESTED. Alchemy, enchanting, smithing,
cooking, required item/tool menus, perks, chargen/leveling and gameplay owners
remain in core. The current real-time menu policy also remains core.

`optional/requiem_ui` is an independent data root. Its RequiemUI.omwscripts
registers its own MENU settings, PLAYER favorites and PLAYER navigation hosts.
Nothing is registered by Requiem.omwscripts. Core settings/actions/identifiers
and Requiem localization no longer contain Favorites. The companion has its own
RequiemUI namespace/page and optional keyboard binding IDs. It requires Requiem
and reuses its shared text, keyboard-focus, staff and gameplay helpers; it does
not duplicate gameplay. The installed launcher profile is not automatically changed.
[Installation and disable instructions](../../optional/requiem_ui/README.md).

The four-direction navigation shows Perks, Magic, Inventory and Map. Favorites
replaces the native QuickKeys window as described below and uses its game action.
The native Inventory trigger opens navigation; Journal/QuickKeys retain their
permission gates. Choose only currently allowed native
windows through public I.UI. Own only the UI-control override while the selector
is enabled; disabling its checkbox returns the native handlers independently
of Favorites. No camera, automatic weapon draw, pause or NPC-control owner.

Installed UiModes offers no public hook to replace/release its Inventory owner:
uiModesWidget=false still intercepts Inventory, and uiModesShortcuts controls
only extra keys. A parallel handler/settings bridge is insufficient. The safe
Requiem-side solution is exclusive navigation ownership: disable old UiModes
content entries to use the new selector. If either known UiModes entry is active,
the companion declines the override and notifies once; Favorites remains usable.
Favorites and menu dismissal remain independent of selector ownership.
No external source/assets are edited, copied or imported; no external patch is
required. See [compatibility](COMPATIBILITY.md#optional-requiem-ui--2026-10-28).

The selector shares the core keyboard-focus stack, native logical/Retina sizing,
generation guards and exact Interface cleanup. Mode handling reads CURRENT mode,
native window visibility and focus; stale UiModeChanged events cannot close a
new selector or remove a foreign Interface. Preserve permission gates, foreign
modes, load/inactive cleanup, setting changes and held-key suppression.

The native allowed-window API returns a name-to-name set; availability normalizes
its truthy entries rather than comparing them with boolean true. Inventory
opening skips one complete input-polling frame, then acquires Interface on the
next frame. This lets a physical close-key poll observe the opening press before
a window exists, independent of script order. It remains necessary for our own
menu closer after replacing tabToClose.
Cancel the pending request on a second Inventory request, explicit close, foreign
mode, lost permissions, pause/death, disable/load/inactive or Journal/QuickKeys.
Do not retry a failed opening. Models use native string-set permissions and both
close-poller orders. Native checks reproduced the original swallowed Tab and the
same-press closure with a150ms hold; after repair a200ms hold opens the selector.
The test session was not saved; character profile and launcher settings were not
changed by this repair.

Bindings now belong to the companion PLAYER identity. Current companion saves
load normally; the earlier embedded prototype's test bindings and old action
IDs are not imported. No old-save migration. Core remains usable with the entire
optional directory removed. Packaging declares/validates both data roots while
keeping the companion inactive until its root/content are explicitly enabled.

## Menu dismissal replaces tabToClose — 2026-10-28

DECIDED / IMPLEMENTED; actual closer/navigation/settings models and native
startup without tabToClose TESTED; standalone dismissal, GUI focus, binding
changes and current storage acceptance UNTESTED. User replaces tabToClose with
Requiem UI behavior. Extend the existing
navigation PLAYER host with `menu_closer.lua`; do not register another control
owner or edit/import third-party sources. The master checkbox and mode choices
are independent of the selector. As of 2026-11-03, Tab closes Dialogue by default
alongside Interface, Container, Book, Scroll, Journal, Rest, QuickKeysMenu and
Repair. A saved preference takes precedence. Ten service/companion modes may
be enabled individually; system, chargen, level-up,
confirmation and unknown modes cannot be opted into forced dismissal.

Native Inventory invokes dismissal before navigation. Also poll the configured
physical close shortcut on its rising edge: GUI keyboard navigation/search may
consume Tab before either native bindings or Lua key events. The engine exposes
no public native-binding getter, and `isActionPressed(Inventory)` reads that same
consumed native channel. Therefore initial physical Tab is separate from native
Inventory; a Requiem UI Boolean inputBinding replaces it. When rebinding the
game's Inventory key, assign the same key here. An explicit empty binding disables
the extra poll; native Inventory handling remains. Do not claim automatic native
remap discovery. [Engine input boundary](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwinput/keyboardmanager.cpp#L28-L59).

Use public `I.UI.setMode(nil)` to clear the current stack. Its delayed Lua-stack
update avoids reopening from the builtin Inventory handler when the selector is
disabled and has relinquished its override. Native Inventory may still pop an
Interface/Container above an unselected Dialogue, leaving that underlying mode;
this matches native/tabToClose fallback and is covered in both handler orders.
With selector ownership, eligible stack dismissal clears all underlying modes.
Custom windows clean up through their existing mode-loss/focus lifecycle. A
physical press made before a window exists cannot close that later window;
held input/load/inactive/settings changes latch input, and closing cancels queued
navigation. Current preferences live in independent permanent Settings storage;
no old tabToClose settings/save import or migration.

`common.closeModes` centralizes the 19 supported modes and nine defaults; no gameplay
balance values. RU/EN settings identify window types and the native-remap limit.
The active openmw.cfg and selected launcher profile2026-10-14T22:19:11 now omit
tabToClose.omwscripts; data roots, installed dependency files and other profiles
are unchanged. Backups: `/private/tmp/requiem-tabtoclose-20261028-222630-*.cfg.bak`.
Fresh OpenMW0.51 startup at22:40:51 loads RequiemUI and both locales, with no
optional-host exception and no tabToClose content/PLAYER registration. The
launcher initially restored its in-memory old list; its selected checkbox was
then disabled and both saved configurations rechecked. The current session is
at the unfinished profile the user chose to complete; no confirmation/save.
Prior native Tab evidence above predates this replacement and does not validate
its standalone dismissal behavior.

## Favorites window prototype — 2026-10-28

DECIDED / IMPLEMENTED; focused Lua models TESTED; native acceptance of the
2026-10-31 fixes/replacement UNTESTED. User reported that rows only highlighted
and every entry-key assignment was rejected. The companion
`scripts/RequiemUI/favorites_player.lua` retains one PLAYER host and per-character
chords; it now replaces `UI.WINDOW.QuickKeys` through public `UI.registerWindow`.
The existing native/navigation `QuickKeysMenu` trigger opens it using the game's
actual binding, including remapped keyboard/controller controls. Remove the
prototype Q fallback and separate Favorites action/setting. This replacement is
independent of the optional Inventory picker and keeps the existing real-time
QuickKeysMenu policy. No second input override or dependency/engine patch.

Render inside the already admitted QuickKeysMenu mode; never add Interface.
Native hide callbacks release widgets/focus without removing the mode stack;
explicit close removes only our focused QuickKeysMenu. Choosing/using a favorite
keeps the window open; a foreign mode opened by an item retains native ownership.
Respect Controls,
death/werewolf and current profile readiness, refuse foreign underlying menus,
and latch held navigation/bound keys at native show. Disabling the companion
restores the native window; disabling only Inventory navigation retains Favorites.

`favorites_catalog.lua` now reads the Requiem Inventory and Magic owners' saved
marks. The earlier prototype read IE.getContext().favoriteItems and
MagicWindow.getStat(Constants.TrackedStats.PINNED). Union
exact item.id favorites with pinned magicItems. Spells/powers must be pinned and
present in the actual spellbook. Exclude passive abilities, stale pins and
vanished objects. The two Requiem window owners own the marks. OpenMW can merge a removed
wearable into a carried stack and retire its object ID. For removal through
Favorites, including replacement in the same slot, accept one existing stack
only when its count gains the full removed quantity and the remaining stack
counts for that record agree. Keep the original row and binding while the
source mark exists. An explicit mark on the surviving stack takes precedence.
The companion stores verified stack identities per character. Other inventory
changes do not establish a link.

2026-10-31 compact/busy follow-up — DECIDED / IMPLEMENTED; scoped models TESTED,
native correction UNTESTED. The full-size window is 560×542 logical pixels and
shows thirteen 34px rows. Shorter viewports show fewer rows, down to four,
before the window scales further to fit. On large or Retina screens it keeps
the same logical size.
Use existing `item_picker_ui.sectionTabs` with the opt-in `showAll` presentation:
all five category icons remain visible. The header names the active or hovered
category, the active tab matches the list surface, and left/right navigation wraps. Default tabs in other windows retain
their centered-neighbor layout. Remove Name/Hotkey headings and their strip:
the list begins at the tabs' bottom edge without a vertical gap. Five pages:
All, Weapons, Apparel, Magic, Consumables. Remove only the Other tab; books,
tools, lights and miscellaneous favorites remain selectable/bindable under All.

The compact translucent list shows icons, quantities and assigned keys.
A gold stripe at the left marks worn equipment and the currently selected spell,
power or enchanted item. Pointer and keyboard focus share a pale row background.
Moving the pointer over a row focuses it. A click, Enter or plain physical E uses the favorite
and keeps the window, category and scroll. Up/Down and W/S move focus.
A or Left opens the previous tab and D or Right opens the next, wrapping through
all five tabs. Home/End select the first/last entry. Native Escape or the
QuickKeys opening control closes the window. The list ends at the bottom margin.

Press an eligible key, optionally with Ctrl, Alt or Shift, to edit the focused
visible row. One press moves an existing chord from its previous owner and
replaces the row's former chord. Pressing its own chord again clears it.
Delete/Backspace also clears it. W, A, S and D are reserved for navigation, and E for confirmation.
This reservation covers Ctrl, Alt and Shift combinations as well as plain keys.
When loading a character, discard any stored WASD or E chords and restore the other
eligible bindings in their existing format.
The right-hand key labels refresh immediately.
Assignment errors use a transient game message. Native KeyEvent fields are
read directly. Held keys and repeated callbacks cannot replay an edit or use.
Normal refresh reflects queued counts, equipment and exhausted rows.
Conflicts with custom mod controls remain protected. Existing inputBinding ignores
modifiers, so its plain K also conflicts with Ctrl+K. Protect known system/menu
keys, including default F1. Native remapped keys cannot all be inspected, including
a remapped opening key. Entry mouse/gamepad bindings are outside this prototype.

KNOWN LIMITATION: public APIs cannot inspect every native remapped key or cancel
native quick-slot equipment actions. The companion README documents overlapping
native controls and slots. Public OSSC.cancelPendingQuickkey vetoes this press's
queued quick cast, including reversed callback order; it cannot cancel native
slot equipment changes. No broad engine/input override or claim of universal
conflict detection.

Spells/powers use setSelectedSpell only. Nonwearable CastOnce/CastOnUse magic
items are selected without spending charge/copies. Portable lights, weapons, armor and clothing
(including enchanted clothing and Requiem staff/hybrids) toggle physical equipment:
the existing RequiemEquipmentCompatibility owner sends public UseItem through
native restrictions/ItemUsage for equip, or removes that exact instance if worn.
Its single equipment-map write composes removal with existing robe/shield rules
and preserves other slots. It waits through native UseItem scheduling before
building a removal map, so mixed equip/unequip cannot erase a newly equipped item.
No Favorites-owned setEquipment writer. Ordinary
consumables/books use public UseItem, preserving their current handlers.
This supersedes the old no-unequip and wearable-enchantment-selection behavior.
Latest equipment/persistent-window/all-tabs models and scoped consumers TESTED /
PASS; native gameplay acceptance remains UNTESTED.
A true UseItem/unequip-request result means a queued
request, not proof of final use/equip. Revalidate the exact favorite at selection;
reject during death, explicit paralysis/knockdown/unconsciousness, control
restrictions, Guard, casting/staff/channel work, world pause or foreign UI.
Do not gate inventory use on `Actor.canMove`: native maximum speed is also zero
when overencumbered. Read actual paralysis, raw Fatigue/owned knockout and native
fall animations instead; no gameplay state changes. Held Use/native attack intent
still blocks gameplay hotkeys, but not clicks/Enter within the owned menu: native
mouseRelease precedes action resampling, and controls.use is not cleared in menus.
Eight RU/EN explanations identify the actual blocker instead of generic Busy.
Normal casting and public UseItem remain under their current owners.

Use the shared item_picker_ui keyboard focus stack and logical Windows-layer
bounds on Retina. Stale callbacks, repeats and held input
across mode/load boundaries cannot select. Refresh at most twice per second
while open. Unchanged display snapshots keep widgets, scroll and focus.
Close/load/inactivity/errors release only our QuickKeysMenu/focus; a native hide
or foreign-mode transition only releases the view/focus.

`favorites_bindings.lua` saves primitive normalized chords keyed by
item:originalMarkedInstanceId or spell:recordId in the host's current save. No old-save
migration/import. Recreated/upgraded/consumed items never silently transfer a
key onto another identical copy; favorite/bind the replacement explicitly.
RU/EN strings are maintained together; gameplay balance is unchanged.

Before separation, native startup loaded the embedded host without a favorites
exception, at the unfinished character profile the user chose to complete. No
profile confirmation or save was made. This historical evidence does not verify
the new companion owner or its native window/input/persistence.

## Gameplay menus without pause — 2026-10-28

DECIDED / IMPLEMENTED. Scoped policy and compatibility models pass. Ordinary
guard dialogue and arrest are TESTED in OpenMW 0.51. The full menu matrix is
UNTESTED. Requiem owns the policy through public `I.UI.setPauseOnMode`, in
`gameplay_menus_player.lua`, independently of UiModes being installed.
Inventory/map/stats/magic and Requiem Interface panels, containers/pickpocket,
companion inventory, journal/books/scrolls, ordinary dialogue/barter, alchemy/enchanting,
spell buying/creation, merchant repair/self repair/recharge, training/travel,
quick-key assignment and level-up selection run without UI pause. Main menu,
console and engine loading/chargen/rest/jail time-skip flows retain their native
pause owners. No blanket Unpause, UI-stack replacement or camera/input changes.

The installed UiModes already exposes `SettingsUiModes.inventoryDontPause` and
`dialogsDontPause`; the inspected persistent values were true/false. Requiem
aligns any existing false values to true through public storage, on startup,
current load and relevant setting notifications. Both UiModes callback orders
converge on the same policy; no polling or independent menu implementation.
Other UiModes preferences are untouched; no third-party files are modified.
An absent UiModes setting is not fabricated. Requiem remains authoritative if
one of those two options is subsequently switched off while it is enabled.
Persistent preference alignment is intentional, not an old-save migration.

Fully restart OpenMW for the new PLAYER registration. Verify that moving NPCs
continue during inventory, trading and journal use, including pickpocket closure
on turn/out-of-reach; Escape/main menu and console must still pause the world.

### Guard arrest choices — 2026-11-02

DECIDED / IMPLEMENTED. Pause the world while a guard waits for an arrest
decision. OpenMW ends `AiPursue` when it opens Dialogue. With a high outstanding
bounty it can start another pursuit and reset the choices on the next frame.

The existing PLAYER menu policy requests its own `RequiemGuardArrest` pause on
OpenMW 0.51's synchronous `_onUiModeChanged` hook when the interlocutor is a
guard and the bounty is positive. The matching `DialogueResponse` confirms
the winning INFO by its guard class, Alarmed or PcCrimeLevel condition and
Choice command. A different greeting releases the provisional pause. This
check is independent of the language of the answers.

Keep the pause through writ choices and the resistance reply until Goodbye.
Payment or jail clears the bounty and releases the pause immediately so the
native settlement can finish. A change of speaker, exit or load also releases
the arrest's tag. Nested menus keep their own pause policy.
[Native checks and limits](../KNOWN_ISSUES.md#guard-arrest-dialogue--2026-11-02).


## Factual equipment enchantment descriptions — 2026-10-26

DECIDED / IMPLEMENTED; focused presentation/consumer models TESTED; native
Inventory Extender visual acceptance UNTESTED. Detailed equipment descriptions
use short effect names and actual values, following the factual style of
[Requiem's enchantments](https://github.com/ProbablyManuel/requiem/blob/main/components/plugins/Requiem.esp/MagicEffects/EnchFrostDamageFFContact%20-%2004605B_Skyrim.esm.yaml).
Do not append generic magic-effect prose, particles/flavor, native points/range
suffixes, casting-button instructions or reminders that a staff can also strike.
On-hit damage/absorption with a native one-second transfer window displays
only name and magnitude. Real control/Soultrap durations, damage over time,
rates, areas and item-specific conditions remain visible. Actual Self benefits
of a contact payload explicitly name the wielder. Percentages and per-second
units remain where meaningful; per-piece armor, unarmored bonuses and auras
retain their conditions/radius. Unknown third-party custom effects keep their
public formatter/description fallback.

`inventory_enchantment_presentation` owns this equipment-only formatting.
Both public IE callback orders preserve logical contact payloads and live
charge. Authored unique descriptions use the same concise contract in RU/EN.
`staff_inventory_description` asks existing school/power/Conjuration preview
owners for numerical facts and removes duplicate summon duration rows. Missing
previews and unique hybrid powers retain their authored paragraph. Ordinary
spell/scroll descriptions, MWE effect formatting, mechanics, payment and native
world-hover rendering keep their existing owners. The names-only native world
hover limitation below is a separate outstanding issue.

## Complete equipment world summaries — 2026-10-26

IMPLEMENTED; focused RU/EN LOAD and menu-consumer models TESTED; native world
rendering UNTESTED. The user replaces the earlier empty contact-marker style
with Eleidon's Ward's approach: short names for every power in world hover,
detailed effect facts in inventory. Existing actual CE effects remain visible; missing
Lua-owned powers receive inert localized native rows. Contact rows distinguish
Self effects; active captions name the actual power instead of an opaque
artifact title. Multi-power items keep separate short properties, including
blocking Mirror and all three Chrysamere effects.
The user-observed erroneous "On Self" suffix on Goldbrand is corrected:
victim contact descriptors use native Touch, actual Self effects remain Self.
Native range suffixes are engine-rendered and follow the descriptor recipient.
The correction is IMPLEMENTED / model TESTED / native rendering UNTESTED.

Names-only world hover is REQUESTED / NOT IMPLEMENTED / KNOWN ISSUE. Audit of
installed OpenMW0.51/public UI and IE APIs finds no native crosshair-tooltip
modifier. The engine's [effect widget](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwgui/widgets.cpp#L409-L437)
adds range text unless its internal NoTarget/Constant flag is set;
[equipment tooltips](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwgui/tooltips.cpp#L477-L490)
do not expose NoTarget to Lua. MGEF flags cannot suppress the suffix. Do not
change ENCH trigger types, use invalid ranges or blank global GMST strings to
alter world presentation. The minimal exact solution needs a world-context
NoTarget flag in OpenMW. No engine/dependency changes are authorized or applied.

IE filters verified display metadata before rendering real effect descriptions.
Staff/hybrid adapters resolve private payloads/full authored paragraphs; active
apparel MWE descriptions replace its native selector group. Charge and physical
rows retain their owners. No dependency or engine changes. Native caption fit,
glow and ordinary crosshair cards require a full-restart visual check.
[Item contract](ITEMS.md#complete-equipment-world-summaries--2026-10-26).

## 2026-10-26 — Requiem-owned perk window

DECIDED / IMPLEMENTED; owner, model, window/hotkey and gameplay-consumer
checks PASS; current native all-tree/purchase/save acceptance UNTESTED.
[Canonical perk ownership/transaction design](PERKS.md). The existing dedicated
perk action opens directly on the settled All Skills overview, on every open
and reopen. No tree is selected or fetched until a miniature is chosen.
All Skills selects among all19trees inside the same window. Learn and the
native remappable Activate trigger («Включить» in RU Controls) call the same
checked RequiemPerks purchase path. No Refund control; learned perks are permanent
and public owner removal/reset methods refuse without mutation.
After each purchase attempt refresh ownership, availability, requirements and points;
denied operations show a localized message. The same199definitions and189links
supply both gameplay and UI. No external menu bridge or Framework lookup remains.
The existing PLAYER perk_stats_autopen host forwards callbacks; no registration
change or second input controller.

Borderless native OpenMW UI uses the original generated dark-nebula sky and
original star/halo/line sprites. Existing graph metadata supplies every coordinate
and positive prerequisite line; all199nodes have explicit, distinct positions
within their trees. Every dependency rises strictly toward its child. Separate
branches have no intersections, overlapping segments, unrelated endpoint
touches or lines through other nodes; real common endpoints are allowed.
The2026-10-26 audit adjusts eight existing layouts and verifies all19trees,
preserving all199perks/189links and their requirements. Miniatures and zoom
inherit the same geometry. Graph models PASS; native visual acceptance remains
UNTESTED. Captions in the eight adjusted trees have disjoint fixed bounds at
normal zoom; the existing fixed-size labels may still overlap at zoom0.8.
The card shows localized description, requirements and
ownership. Native measured wrapping/scrolling is described below. Mouse/arrows/
WASD select; Down/S at the lowest perk returns to the overview; graph wheel zooms,
Home resets zoom, Escape closes. Activate is handled only while this window owns
Interface and its tree selector is closed, with an available selected node.
Owned/locked/no-point nodes do not dispatch a purchase. The point requirement
still gates acquisition but is omitted from card presentation whether met or
unmet; the global header counter remains, without duplicate description text.

Learned stars have a constant bright gold halo/star and gold caption. Selecting
a node slightly increases its star/halo brightness and size, without an underline.
Learned ownership remains the strongest signal. Links have three levels: bright
gold between learned endpoints, softer gold toward a currently learnable perk,
and dim muted lines toward locked perks. Availability uses the existing live
requirements, including points; selection alone never changes a link. All
prerequisite lines remain present. Latest visual tuning is IMPLEMENTED; native
acceptance UNTESTED.
Skill reading uses RequiemLeveling and the
native NPC skill API. Screen fit/resize uses the Windows layer's logical size,
with raw-screen fallback. Create the layout before acquiring Interface;
close/load/inactivity/error paths release only this window's lease. All Skills
keeps that lease and changes its content without opening another menu.

Screenshot070 reproduces clipped descriptions: native Text defaulted to
single-line/autosize, so inserted line breaks and fixed width were ineffective.
FIX IMPLEMENTED / native acceptance UNTESTED. `perk_text_layout` explicitly
sets fixed bounds, multiline and native word wrapping. Titles, graph names,
buttons and overview labels use that path. The full description and colored
requirement sections use one read-only TextEdit viewport; MyGUI owns actual
font measurement and wheel-scroll range, without estimated character counts,
manual content heights or truncated strings. The document is a separate child
ui.Element, cached by node/content/scale. Parent pulse/transition updates skip
its layout, preserving native scroll; selection/scale/content changes replace
it, and overview/close/load destroy it. Host card-wheel handling never rebuilds
or zooms; an unknown initial pointer position cannot accidentally zoom.

All Skills is a full-width overview with three specialization rows and no
overview/group titles or count, perk card, selection, Learn button or last-skill
subtitle. Each tile contains that tree's actual miniature nodes and dependency
lines and learned/available states. No learned/total counters or yellow
top stripes are shown on the tiles; the learned/total tree subtitle is removed
too. Ownership remains visible through stars and links. `model.overview` makes
one ID/catalogue traversal and one lookup per unique perk, sharing the same
node/edge builders as a tree snapshot. The overview is refreshed on entry and
cached during animation; no parallel catalogue or per-frame owner queries.
All 19 skills show their name and level, the skill XP bar and the constellation
in that order against the sky. Invisible hit
regions retain existing selection bounds and zoom geometry. Selecting a
miniature is the only route into a tree; All Skills has no Back to Tree or
last-tree shortcut. A tree page retains All Skills to zoom out. Stable overview
pages do not perform pulse updates.

View changes retain one Interface lease and animate the actual constellation
between its miniature and full-tree positions over0.45seconds. Shared pure
`perk_constellation_geometry` supplies the exact static and moving endpoints.
Interpolate star/halo positions, sizes, brightness and link endpoints with smooth
easing; selected-tree sprites are temporarily replaced by this moving graph.
The surrounding page text/panel fades, without the former horizontal page slide.
Return to All Skills performs the reverse movement into the same miniature;
choosing a miniature selects its lowest entry perk at normal overview zoom. Closing/reopening
returns to All Skills rather than a remembered tree when no level rewards are
pending; pending rewards now open their page first.

The moving viewport itself interpolates between the tile bounds and the full
graph bounds; its internal offset preserves absolute star positions. This keeps
previously clipped stars out of the header/footer at maximum zoom and leaves
the footer Close button clickable. Read owner snapshots once before starting,
never during frames; swap page content once at the midpoint, restore static
sprites/remove the overlay at completion. Purchases, tree navigation, node
selection, zoom and arrows remain blocked during movement. Escape/close/load/
other mode and rendering errors cancel transition and child document safely.
If a tree has no valid geometry, retain a short opacity fallback. Native zoom,
font and scroll acceptance remains UNTESTED.

Assets remain textures/Requiem/ui/perks/destruction_sky_v1.png and four
original deterministic sprites from tools/build_perk_preview_sprites.py.
All trees temporarily share this sky; their layouts and names are distinct.
RU/EN captions and errors are provided. The historical config name
perks.constellationPreview.enabled controls this owned window; false disables
it without an external fallback. No numerical balance change or extra save data
for UI selection/zoom. Framework is disabled in the active OpenMW profile;
a full restart is required before native acceptance.

## 2026-10-26 — Destruction constellation visual trial

Historical predecessor, superseded by the owned window above. The first trial
was a read-only15-node/14-link Destruction view with All Skills transferring to
Framework. Screenshot069 proved native opening but exposed raw3456x2168 versus
logical1728x1084 cropping. The logical-layer and strict native *Arrow fixes
have model regressions; current fit at actual font/GUI scales remains UNTESTED.
The user owns character-profile completion. No third-party assets or source
were copied or edited. The unrelated test_destruction_perks READY fixture still
fails on missing castingStatus after its perk-rule assertions pass.


## Inventory Extender item descriptions — 2026-10-26

DECIDED / IMPLEMENTED; focused model checks PASS, native visual acceptance
UNTESTED. The latest user direction makes equipment cards compact while keeping
the existing IE theme, name/type, armor rating, tempered names, coating and
equipment-slot restrictions. Weapon Damage is one value: the largest ordinary
attack among Chop/Slash/Thrust, never Power. Armor penetration shows its attack
direction and ordinary value. Ranged damage is the current complete shot including
compatible equipped ammunition; no separate ammo contribution row. Hide speed
and reach. The detailed Combat display API remains available for a future view;
no replacement detailed-information menu is implemented.

Hide standalone activation type, charge totals and base/per-hit cost rows.
Existing effect descriptions explain activation. Keep the blue charge bar and
its current/maximum numbers; a gold segment at the right edge of the filled
portion marks the next payment, clamped to remaining charge. Quotes come from
the existing owner, including perks and worn bonuses: weapon hit/shot, prepared
item activation, or one second for channels (rate is labeled inside the bar).
Hybrid weapons preview contact cost; their alternative ability remains described
with its effect facts. Active apparel uses its existing fixed charge rules. Native unowned
weapons use IE's public skill-adjusted cost before the existing Requiem reduction.
No native payment or resource state is changed. No new bar is created when one
is absent or a quote is unavailable.

Price/weight icons are always the final row; separate IE weight/value mode keeps
its corresponding rows at the bottom. Both Requiem tooltip callbacks run the
same idempotent final presentation. Complete descriptions remain expanded.
The ranged `type` row names the weapon rather than its skill: Light/Heavy Bow,
Light/Heavy Crossbow, Thrown weapon, Arrow or Bolt, localized in RU/EN. Bow and
crossbow class comes from the existing `marksman_weapon_class.classify(item)`
owner, including exact crafted/tempered/coated/Bound identities; no weight/name
guess or separate debug class row. If classification is unavailable, show only
Bow/Crossbow. Preserve the native type for melee/other items and on layout reuse.
Hide enchantment capacity from item tooltips, including blank staffs, in both
IE modes. Remove both native `enchantCapacity` and `requiemStaffCapacity` rows
after either callback. Capacity remains visible in the existing enchanting
menu via its unchanged shared accessor. The former tooltip-only capacity row
producer is removed; no capacity balance, records, eligibility or transactions
change. Focused RU/EN/type/provenance/menu/hidden-row models PASS; native follow-up
UNTESTED.
Screenshot067/068 follow-up: charge captions are rounded to the nearest integer
in IE/MWE bars, owned charge text and magic-item list values. Channel captions
and selected-apparel descriptions format a display copy; exact charge, cost,
payable uses/time and marker geometry remain fractional. Compact damage/AP
rows use stable names and supported `layout.userData` restoration metadata,
so independent player-script environments and copied/proxied UI layouts cannot
append a second pair. Gold cost markers also deduplicate by their stable name.
Focused independent-module/copy/rounding models PASS; native follow-up UNTESTED.
Follow-ups after screenshot066: hide the native `condition` durability bar on
weapons and armor, including unenchanted items; the later user request extends
the existing weapon filter to armor. This is presentation only.
The independent enchantment `charge` bar remains, except a zero-capacity `0/0`
bar on enchanted Arrow/Bolt/MarksmanThrown records (2026-10-26 follow-up).
The existing presentation pass hides that bar before optional effect/API paths;
positive pools, including depleted `0/N`, and other weapon types retain charge.
Unknown/autocalculated pools are preserved. Native item health data and gameplay
are unchanged. Focused model PASS; native
visual confirmation of the hidden bar remains UNTESTED.
Material, mod/database provenance, duplicate class, fallback diagnostics and
crafting/tempering eligibility/perk IDs are developer-only and disabled by
default through `balance.developerEquipmentTooltip`.

Enchanted weapons, armor and clothing always show their visible effect values
as bounded multiline paragraphs, without compact effect icons. The factual
description contract above supersedes appended generic effect explanations.
Complete staff/channel/artifact paragraphs
replace their redundant effect list. Physical-only artifact explanations do
not replace a separate magical payload. A mixed equipped passive retains its
explicit constant trigger beside paid on-hit effects. Effects without authored
prose retain their numeric information. Ingredient, food and potion knowledge
presentation is unchanged.

Use only public IE tooltip modifiers/helpers/templates from Requiem. Resolve
owned melee's real payload through the existing source owner in both finalizers;
an inert held ENCH must not erase the displayed effects when callbacks run in
either order. Preserve custom-spell overrides, current charge, RU/EN wording
and reuse cleanup. No mechanics, ENCH/MGEF records, save schema or external
dependency files change. Shared magic-menu charge behavior remains in its
existing adapter. Check the compact card, gold marker, actual wrapping, height
and font/UI-scale fit in game;
see [pending checks](../KNOWN_ISSUES.md#inventory-extender-item-descriptions--2026-10-26).

## Shared item-list keyboard navigation — 2026-10-25

DECIDED / IMPLEMENTED; seven actual helper/consumer model suites PASS, native
OpenMW key delivery/rendering UNTESTED. User requests W/S and Up/Down across
our item-selection menus. Extend existing item_picker_ui, not third-party UI
files or a second menu/input controller. Canonical KeyboardEvent.code handles
physical W/S (including another keyboard layout) and UpArrow/DownArrow; symbol
fallback handles w/s. Ctrl/Alt/Shift/Super chords are ignored. Each press moves
one adjacent row without wrapping. Selection follows current displayed sort/
filter and scrolls just enough to stay visible; empty lists do nothing, fresh
Down chooses first/Up last. Existing mouse/wheel interactions remain.

Single-choice lists reuse their current selection/veto/preview logic, never
purchase/craft/learn/confirm a transaction on movement. In multi-select Alchemy
and enchanting effects, arrows move a separate logical cursor; Enter/NumEnter
uses the existing add/remove callback. Ingredient/dual-effect limits and hidden
knowledge/perk/capacity gates stay. Disabled rows retain their own inspection or
selection veto; cursor focus cannot brighten availability colors or replace
the selected-component state. RU/EN hints explain the separate Enter toggle.

Visual follow-up after screenshot065: user rejects a full-row keyboard outline.
IMPLEMENTED / focused models PASS / native follow-up UNTESTED. Mouse selection
and keyboard focus now use exactly one existing left stripe (position1,5,
width2, original height/inset/alpha), visible when selected OR focused. No
horizontal/right border or duplicate stripe, including selected+focused. Focus
still does not add/remove components, change selected-only text styling or
brighten disabled availability; consumer selection/navigation is unchanged.

A transient focus stack inside the same shared picker owns keyboard input.
Register on showing, unregister on close/reset; rebuilding an existing window
never raises it above a newer modal. A live top owner must match its native
host mode (normally Interface, SpellBuying for the spell shop). Closed/stale/
throwing registrations are pruned; Console/Dialogue/other modes and pending
transactions suppress navigation. No new save data or global input binding.

Covered owned lists: Alchemy ingredients; cooking recipes; smithing recipes/
processing and tempering items; enchanting items/souls/effects, recharge items/
souls and disenchant sources; spell-shop offers; contextual probe choice and
the lockpicking tool selector. The teleport destination chooser also uses the
same selection/focus rule with its existing explicit confirmation. Probe
arrows only highlight; Enter invokes its former choice action. Lockpick
selection retains the existing tension/animation/pending/help/session gates,
without a lock attempt or tool wear. Probe lists use a bounded five-row shared
scrollbar when necessary. Inline apparatus/hammer < > cycles remain their
existing controls; they are not separate item lists. Native inventory/barter/
pickpocket Inventory Extender rows remain external-owned and unchanged.

All gameplay authority, tool selection transactions, item counts, prices,
recipe/knowledge gates, native addons and external dependency files stay.
Check actual W/S/arrow repeat, Russian/English layout, scrolling, mouse-to-key
switching, nested modals, blocked rows and cancellation in OpenMW. Shared model
checks 119 viewport grids, modifiers/Enter, focus lifetime and focus/availability
layout; actual consumers exercise action boundaries and current selection.

## Disenchanting explanation and individual effects — 2026-10-25

IMPLEMENTED; actual PLAYER/layout and transaction models PASS; native OpenMW
font/rendering UNTESTED. screenshot064.png confirms the long top explanation
was clipped into one line and two independent teachings were joined in one
preview title. RU/EN copy now explicitly contains two shorter lines, rendered
as separate bounded24px Text nodes in a48px subtitle on both ordinary and
perk-locked views. Do not depend on native word wrapping or a single itemRow
multiline title.

The existing selected source's row.teaches owns preview order/content. Each
archetype has its own30px row/icon and separate tooltip result row. Keep one
heading and one destruction warning/status; no copied source magnitude,
combination, forbidden component or new teaching policy. Partially known items
retain the shared rule's exact teaching list. Four effects are visible (current
maximum source is Five Fingers of Pai); larger reviewed profiles use the same
shared scrollbar independently of the main item list, resetting on selection
change. The five-row source list and transaction/confirmation stay unchanged.

Use a stable706x720 disenchant shell with200px preview, including empty/blocked/
single/multiple/pending states. The670px explicit sections/gaps fit its688px
inner height; selection does not resize the window or move lower controls.
Tooltip width520 accommodates separate effect labels/icons. No shared picker,
third-party UI file, gameplay number, knowledge/save schema or native addon
change. Validate actual RU/EN font/UI scale, four effects, confirmation and
bottom controls in OpenMW. [Item owner](ITEMS.md#ordinary-apparel-enchanting-connected--2026-10-25).

## Seven selected amulets — 2026-10-22

DECIDED / IMPLEMENTED / native UI UNTESTED. Extend the public MWE MAGIC_ITEMS
getter from two utility channels to exactly seven authenticated charged CLOTs,
retaining native scrolls. Five new releases show Self/teleport behavior, native
charge/cost/remaining uses in RU/EN IE/MWE descriptions; channel descriptions
keep per-second/time fields. The three new worn amulets stay outside this list.
Use original selection callbacks and ordinary casting input; no added key or
dependency edit. Inert selectors remain defined when gameplay is disabled so
declared ownership can suppress native fallback without dangling ENCH links.
[Contract](ITEMS.md#final-eight-amulets--2026-10-22).

## Magic items: two charged amulet exceptions — 2026-10-22

DECIDED / IMPLEMENTED; native list/selection/tooltips UNTESTED. The approved
Levitation and Water Walking amulets join enchanted scrolls through the same
public MWE MAGIC_ITEMS getter and original line selection callbacks. Exact
Clothing/private CastOnUse profile authentication is required; other equipment,
passive jewelry and weapon-casting duplicates stay filtered. Requiem RU/EN
tooltips describe hold, native charge,10charge/s and remaining payable time.
The ordinary Spell-stance Use input owns preparation/hold, with no new key.
This supersedes only the equipment exclusion for these two exceptions in the
2026-10-14 policy below. Existing scroll list acceptance does not test this
new extension. Dependencies remain read-only.

## Magic Window Extender: scroll-only magic items — 2026-10-14

DECIDED / IMPLEMENTED / basic native list filtering TESTED by user. By request, the magic
items section contains only enchanted scrolls. The existing Requiem integration
replaces the public `TrackedStats.MAGIC_ITEMS` getter through `trackStat` with
inventory BOOKs whose native `isScroll` flag is true and whose enchantment is
eligible for the original MWE list (neither ConstantEffect nor CastOnStrike).
This includes vanilla, Requiem and other mods' scrolls without a catalog whitelist;
ordinary books, unenchanted notes and enchanted equipment are excluded.

MWE retains its section builder, search/school filters, edit/pin/hide controls,
selection and tooltips. Spells/powers, inventory visibility and dedicated weapon
casting are unchanged. The public getter refreshes with MWE's normal inventory
tracking; no external files, gameplay numbers, localization or save data change.
Syntax and existing school/scroll-tooltip/staff-tooltip regression models pass;
the user confirms that only the bow-damage issue remained after restart, accepting
the scroll-only list. Inventory refresh, filter/edit behavior and external-scroll
coverage still need specific OpenMW checks.

## Production availability — 2026-10-12

DECIDED / IMPLEMENTED; focused mock-layout validation recorded in the handoff;
native OpenMW rendering UNTESTED. Production lists use the existing shared
`item_picker_ui.itemRow`, with explicit `available=true/false` for a real action
or component gate. Available rows have warm light text, full-brightness icons
and a small checkmark. Unavailable rows have gray text, icons at0.38 alpha and a
small prohibited symbol. Separate Requiem-owned image markers avoid dependence
on a font's checkmark/prohibition glyphs. Selection remains the gold left bar:
selecting a blocked recipe must not brighten its text or icon. Blocked recipe
and material rows retain their existing selection/hover callbacks and reasons;
consumers with a pre-existing selection veto, such as incompatible enchantment
effects or oversized souls, retain that veto.

The marker has its own reserved18-pixel slot with6-pixel gap. Quantities are
kept separately and shifted left; names/details and result metadata reserve
space for the marker. `resultCard` follows the same visual rule and remains
non-interactive. Unspecified availability keeps ordinary item selection and
summary placeholders without a marker; legacy `disabled=true` still dims text
and now also dims icons. The three presentation values live in
`balance.uiPresentation.itemAvailability`; no gameplay numbers changed.

Crafting/resource processing, cooking, tempering and enchanting/disenchanting
pass their existing eligibility gates; material rows show whether the required
quantity is present. Tool rows use the existing suitability check only where
there is a current requirement. Enchantment creation preview additionally
reflects the existing service-gold requirement. Alchemy marks the result with
the same permission to attempt brewing as its button: two ingredients, a
mortar, the current perk gate and no pending request. Unknown effect matches
must never affect this mark or disable otherwise usable ingredients.

This fixes two observed problems in `screenshot049.png`: the Lua
`canCraft and nil or gray` expression made even available unselected recipes
gray, while passing only a gray color let selection brighten unavailable rows.
No crafting transactions, inventory quantities, learning, resource costs,
recipes, source masters, third-party mods or save schema changed. Manual
checks: available/unavailable × selected/unselected, quantities, requirements,
hover and repeated opening at actual RU/EN font/UI scales, with the installed
Interface Reimagined. See [handoff](../CHAT_HANDOFF_CRAFTING_AVAILABILITY.md).

## Requiem spell-buying window — DECIDED / IMPLEMENTED / OpenMW UNTESTED

The normal dialogue “Spells” service opens the merchant's Requiem window.
Since 2026-11-02 it shares the school navigation, two translucent panes, spell
rows and native scrolling description with the class starting-spell picker.
Rows show a 28px effect icon. The selected card follows the shared spell-card design above. The list
shows a scrollbar only when its rows exceed the available height. Descriptions
use the existing localized Requiem Magic fields, the public MWE builder or the
catalog fallback. The read-only paragraph retains the complete description.

A mixed merchant opens on All, with tabs for schools actually offered. A
single-school merchant opens on that school. Opening and switching schools
leave the preview unselected. Each row has a separate price or Known column.
The balance and selected purchase status are outside the list. Selection by
mouse or keyboard previews the spell. Only Buy sends a purchase request.
Known entries remain inspectable. Insufficient gold or a pending purchase
disables Buy, and a successful purchase updates the offer on every tab.
The global transaction verifies the service, stock, ownership, price bounds
and gold. [Merchant stock and economy](ECONOMY.md#spell-merchants-and-rank-prices).

## Test Health numbers — IMPLEMENTED / gameplay UNTESTED

2026-10-16: GLOBAL/actor imports now obtain the same ordinary small section from
their container's static-data owner; full config/section alias preserved. Other
contexts retain canonical construction. The sampler still imports only its
section and owns no additional state. [Contract](COMPATIBILITY.md#static-inputs-per-script-container--2026-10-16).

2026-10-15 dependency reduction IMPLEMENTED / cold-import and actual sampler/
relay/HUD models TESTED / native rendering UNTESTED. The canonical developer
section is authored in `balance_config_damage_numbers.lua`; the complete
`balance_config.damageNumbers` exports that exact ordinary table. Actor samplers
can import this section without retaining unrelated balance data. All seventeen
fields, raw config keys/iteration, Health sampling, relay, cleanup and tuning
remain unchanged. No lazy config proxy or duplicate numbers.
[Recurring-freeze evidence](../KNOWN_ISSUES.md#periodic-gameplay-freeze--2026-10-15).

Temporary developer HUD: red rising `-Health` numbers show *observed* Health loss and green rising `+Health` numbers show *observed* Health gain on nearby NPCs, creatures **and the player**. The shared sampler compares current Health at successive updates after OpenMW applies damage/healing; it does not use requested hit/heal amounts or claim an attacker/healer. Native healing, potions and passive regeneration can therefore appear too. Health maximum changes are ignored, healing at full Health produces no number, fractional gains accumulate, and opposite changes observed in separate updates retain separate aggregates. Two opposite changes between the same pair of samples are visible only as their net change. Changes within TEST 1.0s are grouped per actor to keep rapid effects readable. Values, red/green colors, minimum displayed amounts, grouping, distance, lifetime, size and first-person player anchors are in `balance_config.damageNumbers` (TEST / NOT FINAL).

For NPCs/creatures the local sampler sends measured changes through the existing global proximity relay to the player HUD. The player script samples its own actual Health into the same HUD directly, without a second global round-trip. Third-person numbers follow the player's head like other actors; first-person player numbers use separate visible red/green anchors near the screen center rather than projecting the invisible body behind the camera. Actor markers use OpenMW 0.51 `camera.worldToViewportVector`, fade, rise, cap at 12 entries, and clear on load/inactive. Projection is calibrated against the centre camera ray like Detect markers to accommodate backing-pixel coordinates. Do not reject numbers merely because `I.UI.getMode()` or `isHudVisible()` indicates an interface/HUD state: UI overhauls can report these during gameplay; the HUD layer controls ordinary visibility. The numbers remain separate from the three-resource target panel above. LuaJIT models verify player/actor loss and gain, first/third-person positioning, both projection formats, aggregation, Health maximum changes and cleanup. Actual OpenMW rendering and placement remain **UNTESTED**.

Requiem имеет собственные UI extensions
и не должен предполагать использование только vanilla Morrowind UI.

Совместимость с OpenMW UI и Interface Reimagined важна.

## Class selection flow — native name only — 2026-10-29

DECIDED / IMPLEMENTED; focused PLAYER/GLOBAL, current-state lifecycle, RU/EN
layout and native-source preservation models TESTED; actual OpenMW rendering,
input, native SCPT compilation and fresh-game timing UNTESTED.

The user's latest request supersedes the post-chargen class/sign sequence.
Normal New Game now follows the original tutorial stages:

1. Socucius requests `ChargenClassCreate`. Only the native name field and
   confirmation are visible; the engine still creates the real ClassRecord.
2. After native confirmation and a stable exit, the SAME Requiem class editor
   opens immediately while native chargen is unfinished. Its Continue stages
   the chosen specialization, favored attributes and configurable Major/Minor
   skills. The later mandatory starting-spell stage above requires one Novice
   choice for each selected magic school before releasing `CharGenClassNPC`
   from11 to12. Name confirmation alone never releases that hold.
3. Restore the original state12 SayDone gate, one-second timer and localized
   `CharGen Birth.wav` speech. At the original state14 `EnableBirthMenu` point,
   enter the Requiem-owned hold13 instead and open our existing sign picker.
   Successful GLOBAL sign application releases13 to15; the vanilla sign dialog
   is not opened and no sign is silently skipped.
4. The confirmed profile is staged in leveling before the sign step. Actual
   paper pickup applies starting stats once, unlocks gameplay/XP and funds Perks.
   Full native completion preserves that progress, with no late points/toast
   and no second normal class/sign editor.

Earlier menus select a saved draft. The dedicated paper finalizer applies it
after native class/sign recalculation has finished; the general stat-changing
API remains gated until gameplay readiness. Read-only previewClassProfile shares
the final calculation without applying it. Native exit only updates tutorial
state and permissions; it does not rebuild class/race/sign stats. Bypass/debug startup now silently confirms the seeded profile with
`applyStartingStats=false`, without a class window or Birthsign request;
explicit interactive profile requests still use the shared editor. Late queued
profile-dispatch events cannot reopen a completed normal character.

`mygui/openmw_chargen_create_class.layout` owns a borderless560x200 native modal:
black shell0.60, separate field overlay0.50, full-opacity native label/input/
confirmation centered with spacing. Keep the original native `MW_TextEdit`
input skin and use `SandTextButtonC` for confirmation; do not modify global
skins or external resources. The earlier LuaTextEdit styling is superseded by
the input regression fix; its successful registration alone did not establish
native EditBox presentation.
These XML alpha values mirror the current shared style, without a runtime Lua
config link. Preserve every named widget/type required by native C++, hiding
and disabling its mechanical controls, Description and Back. Native code supplies
the hidden Name and confirmation captions in the installed language and keeps field focus;
its class dialog does not override this geometry. Native ClassRecord remains
the authoritative name for `%PCClass` and dialogue; its hidden5+5 defaults do
not define Requiem's gameplay profile.

The existing PLAYER owner observes native name mode onFrame, including paused
frames. Before native chargen finishes, class and sign use hidden `Alchemy`
with a dedicated named pause as described in the2026-10-30 contract. MainMenu's
empty window filter did not hide its buttons. Inventory/Interface is refused
before native permissions; do not enable Stats early or change global pause policy. Bootstrap/render/restore and
pending sign-event replay run from PLAYER onFrame even without simulation
updates. GLOBAL queued events still process while paused; direct final gameplay
stat application stays in onUpdate. Finished debug profiles retain Interface.
Store/remove the exact owned host and preserve its original HUD state; foreign
Console/system modes keep focus while our higher input shield is hidden.
Choice/footer/tab callbacks require the current render generation and owned
mode, so queued clicks from the hidden editor cannot change its draft or rebuild
above a Console/system overlay.
Class and sign retain their existing layer and keyboard exclusion.
Back from sign returns to the staged class; Continue returns to sign
without releasing the native class step again. While a sign request is pending,
reject repeat confirmation, selection changes and Back. Match ACK by native
stage and requested sign ID. Preserve drafts, stage, original HUD state and
pending requests in current saves. GLOBAL persists only the completed sign
receipt needed to re-ack a lost pending response after13→15; replay neither
changes sign/spells nor advances the script again. No old-save migration/import.
An unconfirmed native name window that is not restored after load is requested
again, rather than inferring that load itself confirmed it.

Name/Race/old class hub navigation retains its existing retry/reset guards.
The owned RU/EN native builder authenticates and changes only the introduction,
original sign-stage/seal-speech region and explicit hold; all other SCPT fields/native
records stay intact. Reqtificator source fingerprints/master sizes are refreshed;
equipment payload and generated Lua remain unchanged. No external mod/engine
edit, new registration or balance change.

Custom class setup — CURRENT BASELINE:

- 3 Major skills;
- 1 Minor skill.

Количество Major/Minor skills configurable через соответствующие developer/settings mechanisms.
Прежние 3 Major + 3 Minor не являются обязательным canonical setup.

В тестах вариант с 1 Major skill также работал.

Predefined Requiem profiles — PLANNED / requested.

Known native limitation: controller-menus handlers dispatch Description/Back
directly even for invisible widgets. The bridge catches Back→hub; the hidden
Description controller shortcut is not blocked by this layout. Full controller
support is not claimed. Another mod overriding the same layout may win by VFS
priority. No engine/dependency edits or save migration. Native acceptance and
[pending checks](../KNOWN_ISSUES.md#native-class-name-only--2026-10-29).

### Legacy/debug profile startup — DECIDED + IMPLEMENTED, in-game UNTESTED

По запросу пользователя legacy/debug Character Profile должен появляться вскоре после
начала обычного игрового режима. Ожидание задаётся в секундах:
`balance.chargen.profileOpenDelaySeconds = 1.0`, плюс до одного интервала
idle-проверки состояния (~0.5 секунды). Время считается каждый update;
пауза его не увеличивает, другое открытое окно сбрасывает ожидание.
После подтверждения профиля окно автоматически повторно не открывается.
Normal startup uses the native-stage flow above; profile confirmation still gates the perk hotkey.

## Race attributes — established design

Male и Female одного race имеют одинаковые attributes.

Ориентир общего стартового диапазона характеристик:

примерно 25–35 для большинства attributes,
включая Personality и Luck.

Жёсткая одинаковая сумма между расами не требуется.

Ориентировочный total range:
235–245.

Конкретная таблица рас была ранее утверждена;
не генерировать новую таблицу самостоятельно.

## Birthsign UI — IMPLEMENTED / native UNTESTED

The existing shared picker displays one vertical sign list and full textual
Requiem effects in a separate scrollable pane, with no ability icons or hover-only
details. Its title is only “Знак рождения” / “Birthsign”. It now opens at the original tutorial's sign
stage, after its original speech, through the native-stage flow above.
Effect mechanics and the13-sign catalogue are unchanged; native appearance,
mouse/focus and tutorial timing still require OpenMW acceptance.
[Catalogue](BIRTHSIGNS.md).

## Character Statistics — 2026-11-07

The later [plain-indicator contract](#plain-character-indicators--2026-11-08)
supersedes the formula-heavy hovers and three bundled AP rows described below.
The current tab is «Показатели» / Stats and has43 rows, including12 AP families.
Existing ownership/scrolling remains; the following layout history used34 rows.

Native font/integer follow-up —2026-11-08 IMPLEMENTED / models TESTED / PASS;
new native appearance UNTESTED. Screenshots171/172 show ≈ and Unicode minus
rendered as underscore-like missing glyphs. Use ordinary = and ASCII - in every
Statistics formula, including damage and generated special-reduction terms;
add a localized note that displayed numbers are rounded to3 decimals. This
supersedes the previous ≈ typography requirement below. When actual native
integer resistance corrections differ from the ideal remaining-damage product,
show actual damage out of100 as a separate explained line. Never change the
ordinary elemental source value to hide that rounding. All34 RU/EN descriptions
are checked for missing glyphs/raw underscore IDs and resolved rounding notes.
[Resistance ledger repair](ATTRIBUTES.md#independent-magic-and-elemental-resistance--2026-11-08).

DECIDED / IMPLEMENTED. The latest user direction removes the live SWE host and
third-party registry projection. Statistics is a Requiem-owned, always-present
Character tab. The2026-11-08 refinement replaces the original15 bundled rows
with34 individual values:3 resource maxima,4 damage bonuses,3 armor-penetration
categories, armor rating, physical reduction, stability,8 ordinary defenses,
7 special reductions,3 regeneration rates, movement speed, carry capacity and
movement noise. No Current Bonuses / All sources included header or None summary.
No extra skills, class, factions, need bars or mod widgets. Zero remains an actual
numeric value; every row has a tooltip.

The existing stats_window_integration PLAYER script now also publishes
I.RequiemCharacterStats.getSnapshot, independently of SWE. Reuse its established
formatters and authoritative resource/derived/combat/impact/regeneration/noise
readers; do not create a second set of calculations. One resource and one derived
snapshot serve a read; shared group readers (including physical defense and AP)
are cached once per read, even when they supply several rows. AP's existing
summary exposes the same already-formatted category values; do not parse localized
combined strings or duplicate formulas. Query this page only while selected, through the existing
Character refresh cadence. Its detached rows are read-only; absent owner data
shows an em dash. Each Statistics row has its own native Text label and hover
container, so wrapping/list scrolling never requires guessing which rendered line lies
under the pointer. Display up to18 rows in the existing532px design-height area
at the existing18px font, reserving room for the shared verticalScrollbar.
Use its arrows/track and existing wheelOffset rules. Scale all scrollbar parts
with Character. Live updates retain row viewports and list offset; resize also
retains offset. Scrolling rebuilds only the owned presentation, invalidates old
row/scrollbar callbacks and binds each visible slot to its actual statistic ID.
Schema changes clamp offset; tab change/reopening reset it. A focused hover
popup retains native description-wheel scrolling. No external UI Element, root-layer lease, geometry
mutation, controller Jail route, extra window mode or persistent state remains.

The temporary perk_stats_window host and its tests are removed. RU/EN add scalar
labels and retain existing value formats, including flat unarmed damage, AP
ranges, signed resistance and per-second regeneration units. Existing Class/Attributes, purchases, rewards,
Interface ownership and Escape behavior remain. No balance/config, registration,
save schema/migration, dependency-file or OpenMW changes.
The2026-11-08 revision passes five Lua syntax targets and five scoped reader/
renderer/Character/shared-attribute/physical-impact suites, including all34
localized values/tooltips and scrolling at1600/320 logical widths. Native visual
acceptance for the expanded list is UNTESTED. Prior native EN1600×1000 without
SWE covered the old15-row presentation, clean headings and Escape return.

Latest resource-name/hover refinement — DECIDED / IMPLEMENTED. Display Health,
Magicka and Fatigue (Здоровье, Магия, Запас сил) without Formula; keep their
internal IDs and values. Replace row TextEdit with the normal bounded Text
paragraph, giving both the visible label and surrounding row the same direct
mouseMove/focus handlers. This avoids requiring input focus or a click on the
read-only field. Use only stock OpenMW UI events ([0.51 source](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/components/lua_ui/widget.cpp#L58-L71));
Class and the scrollable tooltip retain TextEdit. Preserve cache,
hover generations, popup focus/wheel, list offset and cleanup. Statistics alone
adds a passive localized “Hover a statistic for details” footer item, with no
keycap/click action, alongside Back in the existing single-row hint owner.
Four Lua syntax targets and three reader/renderer/Character suites TESTED / PASS:
RU/EN names and hover hint, direct label mouseMove without click/focus, retained
34-row scrolling/tooltips and real bottom-strip bounds at1774/640/320 logical
widths. Native confirmation of hover and font fit UNTESTED.

Latest damage-bonus tooltip refinement — DECIDED / IMPLEMENTED. Each damage row
gets its own explanation instead of the four-category summary and Attribute
tooltip redirect. Show current Strength/Agility value, its actual contribution,
direct effect contribution and a numeric addition using the authoritative total
from RequiemDerivedAttributes. Reuse the existing attribute*/pure*/total fields;
never infer a missing component as zero, reconstruct the attribute curve, change
gameplay or present the result as full attack damage. Melee/short/ranged remain
percentages, unarmed remains flat damage points. Explain weapon-category scope,
including Short Blade's exclusion from Strength. Up to3 decimal places and ≈
keep the displayed equation honest under rounding; the row's usual1-decimal
format stays unchanged. Missing/nonfinite components show Unavailable. The
optional SWE combined tooltip composes these same descriptions from one owner
snapshot; other statistics/hover/scroll/footer ownership remain unchanged.
Two changed Lua syntax targets and Statistics/shared-attribute model suites
TESTED / PASS, including RU/EN, targeted category, exact source components,
flat units, positive/negative/zero/tiny/live values, invalid data and no redirect.
Native tooltip visual acceptance UNTESTED.

Remaining Statistics calculations —2026-11-08 DECIDED / IMPLEMENTED; focused
models TESTED / PASS. All34 scalar tooltips now show actual source terms and
numeric results: resource base/investments/current modifiers; AP family/material/
perk/effect factors; AR components and reduction limit; Stability components;
ordinary resistance sources/weakness/own cap; multiplicative special reductions;
regeneration attributes/effects/mutations/penalties/combat or rest factors;
carry, armor speed penalty and stable movement-noise factors. Extend existing
read-only breakdowns with source metadata rather than reverse-engineering final
totals. Willpower is a distinct MR contribution. Matching elemental resistance
shows only its own pool and explains the separate MR damage factor; MR cannot
spend its cap. See [mechanical correction](ATTRIBUTES.md#independent-magic-and-elemental-resistance--2026-11-08).
Fatigue's mutation is separated from the aggregate effect pool without double
counting. Keep the previous damage tooltips, cache, ≈/3-decimal precision and
Unavailable policy. RU/EN tests require every description to resolve with no
missing operands, and verify representative actual equations. Combat metadata,
resource/defense/current-save and equipment/delivery consumers pass scoped models.
Native long-tooltip wrapping, popup scrolling and live source changes remain
UNTESTED. No extra rows, SWE dependency, footer/hover behavior or persistent UI
state; numerical balance configuration is unchanged.

2026-11-07 hover follow-up — DECIDED / IMPLEMENTED. Preserve the14 original
Requiem descriptions through lazy I.RequiemCharacterStats.getTooltip(id); the
Current Bonuses header had no tooltip and was later removed from the owned tab.
Both the optional
SWE adapter and owned page use the same formatters. Resource descriptions now
read Leveling's actual frozen startingBase, included racial modifier, investments,
base maximum and effective magic bonus, rather than obsolete attribute-formula
fields. No resource calculation changes.

The common item-picker tooltip opts into a native scrollable description. Show
the row's current value before its breakdown, scale typography with Character
and constrain bounds above the bottom hints. Defer leave until focus can enter
the popup, allowing wheel scrolling. An unchanged pointer/status refresh does
not update the tooltip Element and reset its native scroll. Tab/resize/close/
mode cleanup invalidates old row and popup callbacks. Class and
ordinary item tooltips retain their existing renderers. Remove the duplicate
Esc from the RU/EN Back to perks caption; keep its Escape keycap.

All14 RU/EN descriptions, shared consumers and lifecycle/bounds models TESTED.
Native EN1600×1000 without SWE confirms formula hover, scaled text, regeneration
scrolling, popup focus, Escape cleanup and the caption. The final footer-bound
and late-event refinements are model TESTED; native RU/other scales remain UNTESTED.
[Checks](../DEVELOPMENT.md#character-sheet-inside-perks--2026-10-31),
[acceptance](../KNOWN_ISSUES.md#owned-character-statistics--2026-11-07).

## Stats Window Extender

SWE is not required for Character or Statistics and can be disabled/removed.
The prior full-window embedding decision is superseded by the own Statistics
contract above. The existing optional SWE adapter remains a consumer of the
same Requiem-owned display functions when that mod is independently installed;
it does not supply data to the owned tab. Third-party rows registered through
SWE are intentionally outside the new Statistics scope. No external files are
modified.

## Equipment information requirements (original Inventory Extender presentation)

Weapons:

показывать damage с учётом
STR / AGI Requiem bonuses.

Ammo damage показывать отдельной строкой.

Armor:

показывать adjusted / effective worn armor weight
в списке и tooltip,
если соответствующая Requiem система активна.

Carry:

UI должен показывать maximum carry capacity.

## Perk menu — CURRENT DECISION

Окно перков открывается отдельной настраиваемой клавишей и явным выбором
«вверх / Перки» в опциональном Requiem UI. Последний маршрут добавлен по
указанию пользователя 2026-10-28. Само открытие инвентаря или Stats не должно
автоматически открывать перки. Оба обычных входа используют существующего
владельца окна и проверку подтверждённого профиля.

### Perk dependency lines — DECIDED / IMPLEMENTED / runtime UNTESTED

Каждая зависимость перка от другого перка должна отображаться линией в дереве
(явное правило пользователя, 2026-09-26). В ErnPerkFramework связь строится по
`requirement.graph`, а не по `tree.parent`. Общий `ownedPerkRequirement`
теперь передаёт `kind='perk', mode='any', perkIds={parentId}`, сохраняя прежний
check получения. Это исправляет отсутствующую связь «Усиленное изменение» →
«Ученик Изменения» и применяется ко всем потребителям этого помощника.
Фактическая отрисовка в игре после исправления — `UNTESTED`.

## Equipment upgrade menu

Equipment upgrade UI должен использовать
новый Requiem visual style,
а не старый разрозненный UI.

## Interface Reimagined compatibility — IMPORTANT

The2026-10-31own-theme decision above explicitly replaces IR appearance when
Requiem UI is enabled. The following compatibility notes describe the older
IR-preserving option; gameplay constraints still apply.

При изменении dialogue / inventory / stats / class UI
нужно отдельно проверять совместимость с Interface Reimagined.

Не удалять и не заменять его UI behavior случайно.

Ранее попытки изменить dialogue UI
приводили к тому,
что Interface Reimagined визуально отключался.

Считать это compatibility risk.

## Dialogue UI — Interface Reimagined 0.6.7 compatibility

Historical alternative: superseded visually by the2026-10-31Requiem native
theme. Do not load this adapter after the new companion; it requires IR skins.

IMPLEMENTED / XML, VFS priority and static checks TESTED / native
OpenMW rendering after restart UNTESTED. `screenshot048.png` came from the
earlier order with Interface Reimagined main54985 0.6.7 after Requiem: IR's
`mygui/openmw_dialogue_window.layout` won the VFS lookup and restored native
disposition `40/100` and “Убеждение”. The user has since moved IR before
Requiem. That order selects Requiem's hiding/clipping layout, but also its
default skins; the user explicitly asks to retain IR's appearance.

The optional Requiem data root
`compat/interface_reimagined_0_6_7` supplies a Requiem-owned dialogue layout
and must load after both Interface Reimagined and Requiem. Add one `data`
entry after them without rearranging the user's current entries. It retains
the baseline widget
names required by OpenMW, off-screen/transparent Disposition widgets and
clipping of the engine-owned first TopicsList row. Four skin attributes keep
Interface Reimagined's transparent lower-caption window, two faded boxes
and thin scrollbar. The normal Requiem layout remains the default without
Interface Reimagined; enable this optional root only with version 0.6.7 and
its skin resources. External mod files remain read-only.

Static checks confirm parsed XML, seven required widget names/types, hidden
Disposition/DispositionText properties, eight skins resolved through the VFS,
and baseline geometry after normalizing exactly four skin attributes. The
optional root contains one layout; the config adds one final `data` entry
after both mods and preserves all previous entries and their order. Only the
dialogue layout winner changes; the standard layout and HUD are unchanged.
The package manifest includes the optional compat folder; script
registrations are unchanged.

The inherited first-row clipping uses a fixed offset and depends on font
height and native TopicsList positioning. Font/UI scale or native resizing
may expose the row or clip a real topic; this existing risk needs an OpenMW
check. The patch preserves the four IR skins, without promising identical
pixel geometry at every scale.

After a full restart, verify hidden disposition/Persuasion, retained theme
and NPC name/caption, clickable topics and merchant services, history/topic
scrolling, font/UI scale, window resizing and repeated opening. Check the standard layout
without the optional root as well. Layout checks do not establish native
rendering or change disposition, dialogue or Speechcraft mechanics.

## 2026-09-27 — Levitation tooltip overflow

Screenshot001 confirms horizontal overflow from unwrapped long custom text rows. IMPLEMENTED: RU/EN descriptions and mechanics use three explicit short lines each, preserving the existing textNormal template. No general tooltip rework. Localization checks pass; in-game sizing remains UNTESTED.

## 2026-09-27 — Feather/Burden mobility display

IMPLEMENTED / runtime UNTESTED. Short RU/EN MWE sections show duration, normal/empowered mobility, jump HEIGHT and Feather fall multipliers plus Quick/Empowered availability. Hide native payload rows; never imply vanilla carry-weight changes. Character Sheet mobility tooltip retains original EAW and adds effective Mobility Load; cache signature includes both. [Handoff](../CHAT_HANDOFF_FEATHER_BURDEN.md).

## 2026-09-27 — Unified spell descriptions and Magic Window Extender

DECIDED / IMPLEMENTED; visual gameplay UNTESTED. All59 current public/startup spells now have concise RU/EN descriptions in the Alteration style: concrete effect first, relevant limitation second, quantitative values in mechanics. Catalog entries default descriptionKey from nameKey. A presentation-only registry covers the13 legacy utilities without enrolling them in ranked cost/mastery gameplay.

MWE uses the same school/rank, cost/upkeep, description, cast-mode and mechanics layout. Existing profile permissions drive Quick/Empowered labels; all11 channels show hold behavior and upkeep rather than a zero upfront cost or fixed duration. Seven legacy channels show their actual unmodified provider config rates; modern channels retain live shared-cost previews. Legacy unranked spells explicitly say rank unassigned and show native record base cost, never a fabricated discounted final cost. Missing modern channel preview shows unavailable upkeep, not zero. Internal native marker rows are hidden; meaningful legacy detection radius, barrier pool/protection, Muffle duration/noise and Daedra power/duration are shown from existing config. Invisibility description reflects Requiem visual concealment with hearing still active, without claiming unimplemented break-on-action behavior.

One UTF-8-aware text-line wrapper preserves authored breaks and caps ordinary lines at58characters for both locales. Shared duration labels and description placement eliminate family-specific duplicates. No gameplay, balance, permissions, save schema, potion or scroll changes. Existing MWE templates and modifier API retained.

Automated actual-layout audit covers59spells ×2locales,11channels, description coverage, localization parameters, duplicate rows, hidden markers, legacy cost/rank fallback,58character wrapping and untouched unknown spells. Transmute/Knock/starter/channel regressions pass; Lua syntax and diff checks pass. Real MWE sizing with installed UI mods remains UNTESTED; restart and visually inspect representative long RU/EN tooltips. Recovery: docs/CHAT_HANDOFF_SPELL_DESCRIPTIONS.md.

## Skill specialization rows — 2026-09-28

DECIDED / IMPLEMENTED / runtime UNTESTED. User assigns Alchemy and Evasion to Stealth, Marksman to Combat. Canonical skill_model definitions own these overrides; native records are unchanged. Starting specialization bonus and learning use the same definitions. Chargen skill columns align at their top, with explicit top-left content placement. Perk constellations use exactly three specialization rows within the Requiem Skills section: Combat, Magic, Stealth. Trees within a row have stable ID order, independent of RU/EN localized titles. Existing panning handles wide rows; do not wrap a specialization into extra rows. Optional category.layoutRow/layoutOrder extends installed EPF; unannotated sections retain automatic packing. Tree aliases enchanting→enchant and smithing→armorer resolve native skill metadata. No perk requirements or graph links changed.

### Chargen heading correction — 2026-09-28

Screenshot008 disproved the previous Flex alignment fix. IMPLEMENTED / runtime UNTESTED: replace independent skill columns with one explicitly positioned Container grid. All specialization headers use y=0; skill rows start at30 with28unit spacing. Shared height uses the largest group. Selection callbacks, role labels, templates and locales remain unchanged. This supersedes the earlier claim that column alignment was fixed; actual visual confirmation is pending.

### Shared profile editor — 2026-09-28

DECIDED / IMPLEMENTED / runtime UNTESTED. User identified two separate profile windows: debug/bypass startup used class_profile_ui while normal creation used chargen_post_editor. This is the actual cause of the earlier screenshot discrepancy, superseding the assumption that the edited Flex layout was still being shown. Both startup paths now use chargen_post_editor's classLayout and controller. class_profile_ui only dispatches Requiem_OpenCharacterProfile at its existing safe-gameplay delay for the debug startup path. Its old layout is no longer called by that path; native bridge handlers remain untouched.

Debug mode profileOnly seeds existing choices/class name, submits setClassProfile(..., applyStartingStats=false), grants starter points through the existing idempotent API, closes the shared host and does not request Birthsign. Normal mode starts blank immediately after native naming and stages choices before the separately requested original Birthsign step; starting stats wait for native completion. Current-state save/load persists mode and draft; no old-save migration introduced. All future profile appearance changes belong in the shared editor. Regression executes actual start/confirm functions with mocked interfaces; real input/focus/layout verification remains pending for both starts.

User acceptance — 2026-09-28: TESTED within the user’s reported check ("все ок"). Shared profile UI accepted; separate coverage of both entry paths, RU/EN and save/load was not specified.
