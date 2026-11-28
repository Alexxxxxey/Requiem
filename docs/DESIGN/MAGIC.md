## Native Shield without visual effects — 2026-11-08

DECIDED / IMPLEMENTED; LOAD-policy and Mage Armor lifecycle models TESTED /
PASS, native appearance UNTESTED. The user's latest instruction supersedes
adding Mage Armor particles to enchanted Shield sources: native `shield` should
produce no body visual feedback, while owned Mage Armor retains its existing
light particles. Armor rating, source magnitude/duration, costs, enchantment
payloads, names/icons and sounds retain their existing mechanics/data.

The existing content.lua LOAD owner overrides only native Shield presentation:
continuousVfx=false, empty particle, and cast/hit/area statics pointing to the
owned model-less STATIC requiem_shield_no_visual. An empty hitStatic reference
would invoke OpenMW's VFX_DefaultHit fallback; a valid STATIC with no model
suppresses that fallback as well. See the pinned [OpenMW playEffects source](https://raw.githubusercontent.com/OpenMW/openmw/f4bec41444/apps/openmw/mwmechanics/spellcasting.cpp).
Keep projectile transport and shared original STATIC/NIF assets unchanged.

Apply the native override at the end of the existing LOAD callback, after all
owned Mage Armor effects copied the original Shield template. Their particle
texture, native metadata and pureBonuses.mageArmorVisual.model are preserved;
the existing private Lua visual owner still tracks only owned armor/scroll
markers, never native Shield. No runtime polling, new owner, engine patch,
external mod edit, asset, numeric balance or save-format/migration change.
This record policy applies equally to native Shield from worn/used enchantments
and other sources/actors. [Native acceptance](../KNOWN_ISSUES.md#native-shield-visuals-disabled--2026-11-08).

## Official DLC scroll replacements — 2026-11-08

DECIDED / IMPLEMENTED; focused models TESTED / PASS; native gameplay UNTESTED.
The approved Tribunal/Bloodmoon follow-up adds Panacea Touch and Command Daedra
as canonical selectors under their original BOOK IDs, plus3original-ID aliases
for Heal Self II and finite Invisibility. Current registry:90canonical +127aliases
=217selectors. Preserve original acquisition; all use shared skill25 and existing
one-copy receipt authority, no Magicka/XP/empowerment. Panacea is item-only, not a
new public spell. Command extends the existing generic targeted projectile gate;
no separate delivery/defense owner or native Reflect. Details and pending native
checks: [ITEMS](ITEMS.md#unique-tribunalbloodmoon-scroll-coverage--2026-11-08).

## Percentage Magicka regeneration during casting — 2026-11-08

DECIDED / IMPLEMENTED; nine focused Lua models TESTED / PASS; native gameplay
and Statistics appearance UNTESTED. The percentage pipeline pauses for accepted
Quick/Prepared/Empowered preparation, held fully prepared READY, queued release
until commit and active Requiem channels. Released maintained buffs do not keep
it paused. Rejected/empty attempts, mere spell stance/raw held keys and obsolete
normal/power release labels are insufficient. Resume after the existing cast
release/cancel/interrupt, with no added cooldown or catch-up restoration.

The existing PLAYER controller publishes blocksMagickaRegeneration from its
actual transaction/phase fields. The shared Player/NPC/biped magicka_regen owner
reads it, or the existing RequiemNpcCasting.isCasting for supported non-player
casts. No input polling, extra delivery owner or persisted suppression flag.
Check every simulation update before accumulating the ordinary regen interval;
clear accumulated time while blocked so it cannot be credited after release.

getBreakdown exposes castingSuppressed and a zero finalPercentPerSecond while
blocked. Base/Willpower/external percentage bonuses, Focused Mind and the
FINAL out-of-combat ×2 are still calculated normally underneath. Stunted
Magicka remains independent. Both existing RU/EN regen tooltips/calculations
explain the casting gate and use the combined availability factor. Flat native
Restore Magicka, points/s potions and direct instant restoration stay entirely
with their source owners; do not subtract/refund their resource gains.

The existing Wait/Rest phase calculator calls getBreakdown with resting context:
UiModeChanged can snapshot before PLAYER cancels preparation, but skipped rest
time contains no cast. This bypasses only the transient casting gate; timed
Stunted, effect expiry, rest rates and native-gain substitution remain unchanged.
Current load retains existing cancellation/cleanup and stateless regeneration;
no old-save migration. No numeric balance/config, native record/registration,
external mod or engine changes.

[Checks](../DEVELOPMENT.md#casting-and-magicka-regeneration--2026-11-08),
[pending native acceptance](../KNOWN_ISSUES.md#casting-and-magicka-regeneration--2026-11-08).

## Colored scroll inventory icons — 2026-11-06

DECIDED / IMPLEMENTED. The scroll LOAD owner assigns a composite of the
original scroll background and approved colored spell to all216 BOOK identities (88 canonical,124 aliases,
four native movement). Fixed Mage Armor tiers use their common rankless
colored shield; aliases share canonical art. Native movement scrolls use
their existing approved effect glyphs. Whole-catalog preflight rejects missing
or neutral artwork before any record write. All 216 have suitable existing
glyphs. The common artwork builder adds85 transparent composite PNGs, retaining
the native parchment behind a colored glyph anchored in the lower-right corner,
with a dark separating edge. Transparent glyph margins are trimmed first.
Shared spell/effect assets and installed native resources remain unchanged.

The later potion-spacing refinement splits recognized scroll composites in
Requiem's own inventories/Magic Items/Favorites/cards/tooltips into the common
parchment base and the generated colored `scrollGlyphs` source. Reuse the bottle
overlay at58% horizontal offset and62.5% maximum size, so a32px base can extend
6.56px to the right; reserve one glyph slot. Native square widgets retain the
existing composite. All216 source mappings remain the same, including fixed
armor; foreign/unconverted icons are not split. This adds presentation data
and one shared base PNG, with no casting/effect/record-identity changes.

This changes inventory presentation and supersedes earlier icon preservation.
Keep models, IDs/quests, names/descriptions, selector/native enchantments,
prices/weight, virtual skill25, exact-copy authority and current saves under
their existing owners. Feature gates still prevent the corresponding writes.
Scoped Lua syntax/consumer models, builder reproducibility, source mapping,
same-offset bottle/scroll geometry and resource/contact-sheet review are TESTED;
native visual review remains UNTESTED.
[UI contract](UI.md#colored-scroll-inventory-icons--2026-11-06) /
[checks](../KNOWN_ISSUES.md#colored-scroll-inventory-icons--2026-11-06).

## Actor-to-actor spells — 2026-11-03

IMPLEMENTED. Of the 132 implemented catalog spells, 53 can deliver effects to another actor, directly or through an area or Cloak. The manual `RequiemNpcCasting.requestCast(spellId, target, options)` entry point accepts NPCs and creatures as casters. One-shot casts use the shared targeted executor or Cloak owner. Actor aim follows the target at release, and geometry still decides projectile impact. The nine offensive streams and Healing Touch use the maintained provider for payment until cancellation, interrupted casting, target loss or exhaustion. Creatures use their native magic skill for school scaling. Weapon, teleportation and other Self/object-only spells retain their original scope. Player immunity to Calm, Fear and Frenzy applies to direct and area hits. Spell lists and AI selection remain independent. [Illusion](ILLUSION.md#player-as-a-mental-spell-recipient--2026-11-03).

## Preparation and release particles — 2026-11-04

Latest spacing refinement: shared visual palmNormal3→8 moves native particles
and the FP core together farther from fingers. Rebuilt owned sockets retain
original arm/holding gestures and projectile metadata.
[Spacing/status](CASTING_ANIMATIONS.md#palm-to-glow-clearance--2026-11-07).

UPDATED2026-11-06 / DECIDED / IMPLEMENTED. Native Spell stance shows two
Requiem-owned palm glows before casting. Ordinary preparation selects its
actual hand; empowered preparation gathers the left seed into one moving
center between both palms, retained at READY/active channel. Updated2026-11-07: one persistent actor emitter on a casting/holding socket
replaces per-frame world respawning; the palm core moves toward the curved
fingers. Keep the SFP equip-start veto,
release-only body burst and separate active-buff lifecycle. Normal/empowered
readiness popups remain disabled. No timing, cost/source/permissions, spell
execution or early-cancel change.
[Contract and test scope](CASTING_ANIMATIONS.md#readied-palms-and-empowered-gathering--2026-11-06).

The later screenshot160 visibility correction adds a first-person alpha-safe
core before the hand, sharing native colour and the common particle lifecycle.
Existing poses, continuous trails and TP/NPC presentation remain. See the
[current visibility contract](CASTING_ANIMATIONS.md#first-person-palm-core-visibility--2026-11-07).

## Casting during the native tutorial — 2026-10-31

DECIDED / IMPLEMENTED; shared-input/actual-controller models TESTED / PASS;
native gameplay UNTESTED. Quick/prepared spell input no
longer waits for full native chargen completion. During the tutorial it requires
the saved paper-stage starting-stat commit, the engine's Controls and Magic
control switches, and native Magic-window access: papers enable controls, the
ring lesson exposes Magic. Existing menu/pause/
custom-editor guards remain authoritative; keys held before unlock or through
a menu must be released before starting a cast. The later paper-stage contract
also unlocks ordinary gameplay/XP at the committed profile. Reuse shared
gameplay_input/SprintInput and the
existing controller, with unchanged spell permissions/preparation/payment/
animations/Quick-disabled profiles. No cell-ID exception or engine/mod patch.
[UI/input contract](UI.md#starting-spell-navigation-and-tutorial-casting--2026-10-31).

## Class starting spells — 2026-10-30

DECIDED / IMPLEMENTED; scoped models TESTED / PASS; native acceptance UNTESTED.
Normal character creation grants one chosen Novice spell for each distinct
magic-school skill selected as Major or Minor. Specialization/race alone gives
none, and Enchanting/Alchemy are not schools. Use the existing public implemented
spell catalog and actual native Spell records; include already-known choices
without re-adding them. No new ranks, perks, costs or spell records are created.

Mandatory school tabs immediately follow class selection. Save choices in the
same editor; learn through the existing GLOBAL sign transaction at final sign
confirmation before training-room Magic availability, rather than at late native
completion. Class/sign backtracking before that point cannot collect spells.
Exact partial/current-save retries preserve learned choices without duplicates.
Central chargen.startingSpells choicesPerSchool=1/rank=novice; mastery-perk spell
rewards remain removed. Console-only developer kits remain independent.
[UI/ownership](UI.md#mandatory-class-starting-spells--2026-10-30).

## Console-only test spells and early mastery choices — 2026-10-30

DECIDED / IMPLEMENTED; scoped console/consumer models TESTED / PASS; native
acceptance UNTESTED. The user's latest explicit
request supersedes automatic cumulative startup provisioning: retain the complete
developed-spell catalog/test configurations, but issue them only after the console
command lua requiemtest (alias lua rqtest), after native character creation.
Ordinary new games get no test spellbook/skill100/resource/carry setup. Current
activated saves retain owned test effects, not an automatic repeat grant; no
purge or old-save migration. Dormant unregistered fixtures remain inactive.

The later2026-10-30 request removes free spell choices from mastery perks and
the Perks menu. Ordinary spell acquisition/known spells remain unchanged;
console test grants still require the explicit command above. The Magic-menu
tutorial announces availability and retains Quick/Prepared/concentration guidance,
without a reward promise or constant-ring lesson.
[Perks](PERKS.md#novice-and-apprentice-spell-choices--2026-10-30),
[console checks](../DEVELOPMENT.md#console-only-test-kit--2026-10-30).

## Atronach and Apprentice birthsign effects — 2026-10-28

IMPLEMENTED / scoped models TESTED / native UNTESTED; numbers TEST / NOT FINAL.
Stunted Magicka now zeros final owned natural regeneration after Willpower,
gear/perk bonuses and rest. Food keeps its existing restriction; direct potions,
absorption and permitted drains retain full strength. Atronach uses the common
absorption25 pool. Apprentice uses regen200 and explicit magic/fire/frost/shock
weakness25 without changing resistance rules. [Rules](BIRTHSIGNS.md#леди-ученик-и-атронах).

## Selected Telekinesis ring — 2026-10-25

DECIDED / IMPLEMENTED; native gameplay UNTESTED. Distant Hand uses the current
Telekinesis provider/physics/fallback through authenticated selected-item source
options. The common controller forwards its existing four-argument provider
contract; the provider spends GLOBAL-confirmed native-charge seconds rather
than Magicka for this source only. TEST300charge/10 per second in0.5s/5 packets,
30s full; ordinary spell costs/range/targeting/physics/ownership remain. Same
prepared Telekinesis visual/channel pose, no new input/transport/XP/Quick or
empowerment. Exact-source invalidation/release/menu/animation/depletion/load
stops pull and clears the selected owner through the existing controller;
stale source stops cannot cancel another active source. Existing shared pending
refund and spent transferred-time rules apply. [Item contract](ITEMS.md#final-six-utility-rings--2026-10-25).

## Selected charged Knock rings — 2026-10-25

DECIDED / IMPLEMENTED; native gameplay UNTESTED. The existing selected-item
release route admits two declared Ring8 Knock sources: Hawkshaw ceilingI/Novice
and Ondusi ceilingII/Apprentice-and-weaker. Both reuse ordinary KnockI casting/
aim/VFX with authenticated item `knockMaxTier=1/2`, never its normal/empowered
spell ceiling or a numeric event value. No learned spell/skill/perk/Magicka/XP/
Quick/empowerment and no native Open payload. Existing native-charge ownership
authorizes exactly one shared Knock application per accepted release. One
released receipt in the existing GLOBAL ledger is claimed before application;
public source and actual payment tokens remain distinct. Early abort refunds;
committed misses and invalid/strong/Key Only targets stay spent. Saved GLOBAL
epochs/ordinary target timeout reject late proofs/rays without replay. Security
tiers/Key Only/traps/ownership/crime remain canonical; ordinary spells and scroll
ceilings2/4/5 are unchanged. Actual paid LOCAL→GLOBAL→ray→Knock integration and
ordinary Knock models PASS; native equipment/animation/aim/charge/save remains
UNTESTED. [Item contract](ITEMS.md#selected-knock-rings--2026-10-25).

## Ward/Mirror actor parity — 2026-10-24

IMPLEMENTED; native gameplay UNTESTED. [Active Ward/Mirror mechanics](WARDS.md#actor-owned-wards-and-mirror--2026-10-24)
now serve Player/NPC/native biped creatures through the same local owner and
per-defender GLOBAL resolver. This closes the former NPC-owned protection gap,
including item-block powers and paid artifact Ward channels. Spell choice/AI
and remaining ordinary engine-projectile interception are separate unfinished
work. Other NPC spell executors are not implicitly implemented by this extension.

## Owned absorption resource return — 2026-10-14

## Sanguine school cost reductions — 2026-10-19

IMPLEMENTED / actual common spell/channel/UI cost models TESTED / native
UNTESTED. [Item contract](ITEMS.md#sanguine-artifacts--2026-10-19).
Six explicit pure effects select their exact magic school. School reduction
adds to generic spell cost reduction before the existing80% cap in
`magic_cost_rules`; mastery/Intelligence/armor/other multiplier ordering remains.
The shared ordinary and channel cost/quote owners consume the same result.
No raw or base school skills, perk unlocks, scroll cost or virtual skill25 rule
change. Item removal is read live without a new persistent cost owner.
DECIDED / IMPLEMENTED. `spell_absorption.lua` values existing owned spell/item
sources and credits the victim only after the existing one-outcome resolver
returns `absorb`. Elemental/Sun/resource-transfer and Illusion receivers share
this helper. Cost identity is carried through projectile, area, channel, scroll,
staff and Ward/Mirror delivery; native payloads keep their engine return.
Base-cost/charge and per-interval policy: [decision](../DECISIONS.md#2026-10-14--absorption-returns-magicka-burdenbonebreaker-respect-mr--decided).

Recent elemental hit receipts now survive current saves; release sequence also
survives recreation of its local context so fresh bolts cannot reuse old receipt
IDs. Illusion reuses its existing saved source deduplication. Transient casts do
not resume on load. Cap/overfill behavior is shared and resource writes remain
on the victim's own local script. No spell damage, absorption chance/cap, casting
permissions, payment, school XP or external mod edits.

18 focused Lua suites TESTED, including real emitters/receivers, paid scroll and
staff paths, Ward/Mirror pass-through, current saves and native defense options.
Isolated full-load-order OpenMW0.51.0 f4bec41444 at22:04 verifies actual Self
Magicka credit/cap/overfill and native MR/slow reader APIs. This is not a full
combat/casting test. Remaining checks are in [Known Issues](../KNOWN_ISSUES.md#magic-defense-fixes--validation-pending-2026-10-14).

## 2026-10-17 — Projectile defense and flight audit

DECIDED / IMPLEMENTED / focused actual-consumer models TESTED / native flight,
Ward visuals and reflection gameplay UNTESTED. User requests Banish/Burden fixes
and a catalog-wide check. Three legacy profiles shared both defects: Burden,
Banish Daedra and Command Daedra. Existing cast profiles, targeted delivery,
Fireball aim and Ward owner are extended; external dependencies remain read-only.

All generic flying Target spells, staff sources using that route and45 supported
generic projectile scroll records use elemental_projectile_aim.resolveBolt.
The 2026-11-05 [hand-matched emission](CASTING_ANIMATIONS.md#hand-matched-projectile-emission--2026-11-05)
revision supersedes this audit's centred origins: the casting palm or empowered
palm midpoint supplies the launch position; FP converges to the rendered reticle
and TP retains actor-oriented aim. Camera orbit cannot reverse the cast.
Blocked/invalid launch aim stops dispatch and preserves the pre-release
refund policy. This supersedes the old Burden first-person actor/torso policy
below. SFP flight itself has no configured gravity, acceleration, homing, motion
path, bounce or piercing; current public startPos/direction remain the transport.
No model/particle replacement or Destruction/staff-muzzle redesign is claimed.

Catalog audit:

| Flying family | Profiles | Current aim / gameplay defense owner |
| --- | ---: | --- |
| Destruction bolts/spheres/chain |10 public | Existing resolveBolt + owned elemental victim/Ward |
| Restoration Sunfire/Sunburst |2 public | Existing resolveBolt + category-gated Sun victim/Ward |
| Ranged/impact-area Illusion |12 public | resolveBolt + existing typed mental victim/Ward |
| Burden, Banish/Command Daedra |3 public | resolveBolt + new continuation in existing Ward owner |
| Private staff Soultrap |1 private | Existing resolveBolt + owned utility/Soultrap victim/Ward |

Destruction10 IDs: firebolt, icy_shard, lightning_bolt, lightning_jolt, incinerate,
icy_lance, lightning_strike, fireball, icesphere, chain_lightning (requiem_ prefix).
Illusion12: blind_target, sound_target, silence_target, calm_target, fear_target,
frenzy_target, sleep_target, nightmare, calm_mass, fear_mass, frenzy_mass,
sleep_mass (requiem_illusion_ prefix). Staff/scroll consumers inherit their
profile route; new aim model covers all28 flying profiles and45 scroll records.
Streams/hitscan retain their established separate common hand/beam aim; zones
and chain jumps retain authored geometry, rather than being flattened into bolts.

Generic collision now waits for RequiemTargetedProjectileWardCheck/Result before
applying payload. Pending projectile ID, actor, target and spell bind the response;
consume before dispatch/return prevents duplicate effects. The common Ward owner
uses one real power debit: native selected effect0 for Banish/Command30; selected
Burden40/60 as owned power because inert mobility marker has baseCost0. Stability
changes duration only. Full block ends original cast SPENT; break passes full
payload. Mirror returns a real visible carrier with its current outward origin/
direction and existing speed/spawn config, then defender becomes native caster
at return collision. Original source potency and Stability survive; token,
receipt, new payment, noise and XP do not replay. Returned copies can be blocked
but never reflected again. SFP carrier is excluded from its generic Ward pass,
so it cannot charge/cancel the same gameplay effect twice. Unknown new carrier
payload types fail closed through spell_cast_profiles.projectileWardRoute.

Native Banish/Command and Burden payloads disable native Reflect only after the
owned decision. Existing single native absorption/resistance, mobility MR rules,
Daedra level/damage/command logic, duration, school cost and save lifetimes remain.
Ordinary cast authorization is still PLAYER-only; only trusted reflection
continuations may use another actual Actor as caster. Current in-flight casts
clear on load; paused timers do not expire ownership. No replay or migration.

Known boundaries: native vanilla projectiles lack a supported cancelable pre-hit
hook in OpenMW0.51; NPC Ward provider is absent. Existing owned elemental/mental
Mirror returns are direct victim events, while this generic fix and existing SFP
Mirror return actual flight. Touch/Cloak wider Ward rules remain separately
unaudited against the projectile-only policy. Weapon on-hit bypass stays intact.
These limits are not represented as fixed by the28-profile audit. Native visual
alignment still needs in-game confirmation in both views, especially particles
whose visual centre differs from the collision path.
[Ward rules](WARDS.md#2026-10-17--targeted-utility-projectile-interception) ·
[Pending checks](../KNOWN_ISSUES.md#projectile-flight-and-utility-ward-fixes--2026-10-17).

## 2026-10-11 — Lower scroll prices; Icarian Flight is 200

**DECIDED / IMPLEMENTED / 2 changed Lua syntax targets and 2 focused
actual-LOAD models TESTED with mocked APIs / native OpenMW inventory
values/UI and merchant quotes UNTESTED.** The user lowers
the prior rank prices and sets Icarian Flight to 200. Current base prices:

| Ordinary rank | BOOK base value |
| --- | ---: |
| Novice | 50 |
| Apprentice | 100 |
| Adept | 150 |
| Expert | 250 |
| Master | 500 |

| Selected profile | BOOK base value |
| --- | ---: |
| Knock Apprentice / Expert / Master: lock ceilings II / IV / V | 100 / 250 / 500 |
| Mage Armor I–VII: +20 through +140 AR, all 300 seconds | 50 / 100 / 150 / 200 / 250 / 350 / 500 |
| Icarian Flight: existing huge Jump | 200 |
| Cure Poison Self / Touch: Apprentice / Adept | 100 / 150 |
| Healing Aura I Self / Touch: Novice / Apprentice | 50 / 100 |
| Common Disease Self/Touch; Blight Self/Touch | 100; 150 each |
| Native Divine/Almsivi Intervention, Mark, Recall | 200 each |

Knock prices use the actual lock ceiling, not executor spell rank; Ekash
(`sc_ekashslocksplitter`) inherits Master Knock at 500. Master Lich/Golden
Saint/Dark Seducer also cost 500. Ordinary Self/Touch variants follow each
spell's actual rank: different delivery profiles may have different prices.
This supersedes the former uniform-pair exception. All 88 values remain explicit in
`balance.channelScrolls.economy.values`; each of 124 aliases inherits its
`replacementKey` price regardless of original name/ID; aliases of the same
complete profile always have the same price. Native movement
values remain 200 and all 216 BOOK weights remain 0.2.

Only numeric prices and focused expectations change. Existing LOAD,
effects/mapping/names/casting, native data, feature gates, 212 selectable
identities and starter 216 IDs/648 copies/no-refill/+50,000 carry remain.
Base value still feeds existing merchant quote modifiers; trade formulas,
public-spell buying prices and stock/rarity are unchanged. Frozen evidence
is read-only; no expansion mapping or old-save migration. Full restart.
Earlier higher-price/partial-baseline sections are superseded.
[Decision](../DECISIONS.md), [economy](ECONOMY.md),
[native checks](../KNOWN_ISSUES.md).

## 2026-10-11 — Full scroll starter

**DECIDED / IMPLEMENTED / 3 changed Lua syntax targets and 2 focused models
TESTED with mocked APIs / native OpenMW startup and UI UNTESTED.** The user requests every implemented
Requiem scroll and every mapped base-Morrowind original at test start.

| Starter group | Unique IDs | Target copies per ID | Total copies |
| --- | ---: | ---: | ---: |
| Canonical owned scrolls, including Icarian Flight | 88 | 3 | 264 |
| Approved original-ID aliases | 124 | 3 | 372 |
| Native Divine/Almsivi Intervention, Mark and Recall | 4 | 3 | 12 |
| Total | 216 | 3 | 648 |

Icarian Flight is counted once although it also belongs to the 129 original
BOOKs. Native movement scrolls keep native casting; the Requiem selectable
catalog remains 88 + 124 = 212 identities, with 131 public spells unchanged.
Names/effects/mappings/cast mechanics/economics retain their current policy.

The original bootstrap replaces its old 10-ID subset/count 2 with count 3,
all gated alias `recordDefinitions` and four central `nativeRecordIds` under
`channelScrolls.originalReplacements.testBootstrap`. The existing starter
fills only the missing inventory quantity for ungranted records and saves
success per ID. Partial failures retry only missing grants; current load and
spent successful copies never refill. Previously recorded grants are not
forced to three; no old-version save migration. +50,000 carry remains.
Earlier subset totals below are superseded. [Decision](../DECISIONS.md),
[native checks](../KNOWN_ISSUES.md).

## 2026-10-11 — Apprentice Ondusi and three Knock scrolls

**DECIDED / IMPLEMENTED / 12 unique changed Lua syntax targets and 9 focused
models TESTED with mocked APIs / native OpenMW gameplay and menu fit UNTESTED.** `sc_ondusisunhinging` selects
`knockApprentice` / Knock I with `knockMaxTier=2`: Apprentice and weaker locks.
Remove `knockAdept` from catalog/profile/RU/EN entries. The remaining owned
Knock scrolls use ceilings II/IV/V (`2/4/5`); Expert and Master also open
Adept locks. No scroll has an exclusive Adept ceiling. Ordinary Knock spells
and empowerment keep their existing behavior.

Only Ondusi's original mapping changes; Galmes → Expert and Ekash → Master
remain. Original names and the 10 selected authored exceptions, IDs,
economics/references/quests and shared native ENCH records keep their policy.
The existing aiming, Normal/Quick preparation, exact-copy receipt/refund,
free Magicka/no learning/XP/empowerment, virtual skill 25 and current-save
cleanup routes are reused. No old-version save migration.

Current catalog is 88 canonical profiles (16 Alteration) + 124 original-ID
aliases = 212 selectable identities. Public spells remain 131. Three copies
of each canonical entry give 264; the full original starter adds 384,
for 648 fresh copies across 216 grant IDs. +50,000 carry remains; retry
and reload never refill successful grants. Earlier creation-stage totals
below are historical. [Decision](../DECISIONS.md),
[pending checks](../KNOWN_ISSUES.md),
[current correspondence](../../tools/fixtures/scroll_replacements_approved.csv).

## 2026-10-11 — Original scroll names retained

**DECIDED / IMPLEMENTED / 3 changed Lua syntax targets and 3 focused models
TESTED with mocked APIs / native OpenMW names and menu fit UNTESTED.** Original-ID replacement aliases
now use the incoming original BOOK name by default. Its installed game-data
localization remains authoritative; unchanged original names are not copied
into a new guessed RU/EN translation table. The canonical owned scrolls keep
their existing localized names.

114 of 124 alias names remain original. Only 10 explicit
`scroll_replacements.nameOverrides` entries assign `originalNameKey` RU/EN
creative corrections. These selected names retain
original author/image where practical while matching the approved replacement
rather than removed effects. Private fixed-Armor/lifetime payload display
names use the same resolved name as their source BOOK. Canonical effect
labels and the full replacement descriptions continue to explain actual
mechanics in inventory and magic menus. The 10 corrected titles below omit
the common scroll prefix; they are presentation exceptions, not new effects.

| RU title | EN title |
| --- | --- |
| Отпирания Галмеса | Galmes' Unsealing |
| Очищения Радрена | Radrene's Purification |
| Духовного Взора Ффигги | Fphyggi's Spirit Sight |
| Истощения Магии | Magicka Withering |
| Скованного Разума | Shackled Mind |
| Скованной Плоти | Shackled Flesh |
| Зоркого Взора Принца Ова | Prince Ov's Keen Eye |
| Пятой Преграды Транасы | Tranasa's Fifth Barrier |
| Шестой Преграды Транасы | Tranasa's Sixth Barrier |
| Седьмой Преграды Транасы | Tranasa's Seventh Barrier |

No target profile, effect, magnitude, duration, cast permission, payment,
virtual skill 25/XP rule, mapping, BOOK ID, economics or current-save owner changes.
After the Knock change above, current totals are 88 + 124 = 212 profile
identities and 131 public spells; the full starter now has 648 copies across
216 IDs, including the four native movement originals. +50,000 carry remains. Native movement records
and Icarian Flight retain their established names. Full restart is required
for LOAD display changes. [Decision](../DECISIONS.md),
[pending UI checks](../KNOWN_ISSUES.md).

## 2026-11-08 — Reqtificator scroll presentation

DECIDED / IMPLEMENTED. Known scroll identities now use the same generated
independent winners/preservation metadata as potions and equipment. LOAD keeps
external changed model/icon, body text and scripts. Managed scroll names remain
authored Requiem/localized original defaults, ignoring external renames; the four
retained native movement scrolls keep their independent names. Unchanged art
stays authored Requiem. Effects/selectors, virtual school25,
economy/weight, permissions/payment and the unreadable-magical-scroll rule
retain their owners. Deleted or retyped ordinary-book identities are skipped.
This supersedes unconditional icon/text/script writes for generated identities
in the replacement contract below. Models pass; native acceptance UNTESTED.
[Contract](REQTIFICATOR.md#potion-and-scroll-preservation--2026-11-08).

## 2026-10-11 — Original Morrowind scroll replacements

**DECIDED / IMPLEMENTED / 16 changed Lua syntax targets and 25 unique focused models TESTED
with mocked APIs / native OpenMW gameplay UNTESTED.** The user's approved
[mapping](../../tools/fixtures/scroll_replacements_approved.csv) covers all129
magical BOOKs from base `Morrowind.esm`:124 now select full existing Requiem
profiles, four native movement scrolls remain, and Icarian Flight retains its
previous replacement. The 88 canonical owned profiles remain distinct from
124 original-ID aliases; 212 inventory identities are runtime-selectable
through the shared Requiem scroll route. No expansion mapping is added.

LOAD overrides each approved original BOOK using its immutable original
record as appearance template. Model and original ID survive; inventory icons
use the approved colored spell art as of November6, superseding preservation.
Base value/weight follow the current economy section above. Original names
remain except selected authored corrections above.
Body text and inert CastOnce selector use the target's localized profile. Original shared ENCH records, placed references and quest
scripts remain intact. The original combinations and secondary effects are
replaced by the full approved target profile. This is intentional even for
approximate matches. Quest-sensitive originals keep their IDs:
`sc_summondaedroth_hto` (HT_Odirniran60), `sc_messengerscroll`
(HT_SpyBaladas100) and `sc_fiercelyroastthyenemy_unique` (IC28_Urjorad50).

An alias definition carries its original inventory record identity and the
canonical target's current metadata. Shared content/presentation/receipt
lookup admits aliases; canonical spell lookup and normal starter grants stay
on the current 88. Reuse each target's effect, skill/perk calculation,
preparation, cast permissions, delivery and cleanup owner. Exact-copy payment
removes/refunds the selected original stack, preserving ownership/item data;
it never normalizes that stack to the canonical BOOK ID. No Magicka, learned
spell, cast/effect-time XP or empowerment. Shared virtual school skill25 and
the target's normal resistance/crime rules apply. An inert selector is the
only BOOK payload; no extra native spell, original combo or Reflect follows.

Pre-dispatch cancellation/preflight failure and post-dispatch spent attempts
retain the established receipt policy. Current saves preserve original-ID
receipts and authenticated target metadata so a pending/active effect cannot
replay payment, source creation, XP or a full lifetime. Foreign effects and
native quest checks follow the existing ownership rules. Old-version saves
are not migrated. Original-ID item casting does not require an inventory
conversion handler or changes to external dependencies/script registration.

Native `sc_divineintervention`, `sc_almsiviintervention`, `sc_mark` and
`sc_leaguestep` retain native movement behavior; `sc_icarianflight` retains its
owned huge-Jump behavior. The 131 public spell catalog, 264-copy canonical
starter and +50,000 carry remain. The full saved-grant original starter adds
three of all 124 aliases (372 copies) plus three of each of the four native
movement originals (12): 648 total copies across 216 IDs. Icarian Flight is
already canonical and receives no duplicate grant. Central
`balance.channelScrolls.originalReplacements.testBootstrap` uses count 3,
all gated alias definitions and `nativeRecordIds`, preserving per-record
inventory-deficit/retry/load protection. Explicit profile pricing and uniform
weight follow the economy section above; rarity receives no new balancing.
Earlier dated school sections describe creation of owned scrolls; their
original-BOOK absence statements are superseded by this124-ID replacement
section. [Decision](../DECISIONS.md), [manual checks](../KNOWN_ISSUES.md).

## 2026-10-11 — Ten Illusion release scrolls

**IMPLEMENTED / 17 changed Lua syntax targets and 34 unique
focused models TESTED with mocked APIs / OpenMW gameplay UNTESTED.**
Current canonical catalog after the Knock change: 88 (74 release/14 channel). Ten new Illusion entries reuse
shared inert BOOK selectors, receipt/payment/refund, Normal/Quick preparation
and existing mental/maintained executors. They require no learned spell,
Magicka, XP or empowerment; all school-dependent terms use virtual25 through
the authenticated common helper. Original-world aliases are now applied by
the approved replacement section above.

Targeted player/global branches admit only exact approved control mappings;
GLOBAL reconstructs power/duration/Ward from config. Victim Ward and saved
owners preserve scroll provenance so no XP leaks on ticks/load. Invisibility
uses a private60s lifetime source in the existing concealment owner, with no
upkeep/renewal; ordinary buff exhaustion cannot remove it. Current save,
expiry, Dispel, reveal, foreign contributions and cleanup retries stay owned.
Illusion-off catalog hides only these10; cleanup-only metadata still resolves
saved sources. The ten Illusion entries grant 30 new copies once; the current
canonical starter has 264 copies,
with existing131 public spells and +50,000 carry. The full original-scroll
starter adds 384 copies, for 648 across 216 IDs as described above.
[Illusion details](ILLUSION.md), [decision](../DECISIONS.md), [native checks](../KNOWN_ISSUES.md).

## 2026-10-11 — Expert Mass Sleep and Nightmare share Illusion release ownership

**DECIDED / IMPLEMENTED / 17 unique changed Lua syntax targets and 23 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.**
Mass Sleep reuses impact-area release, one launch cost/result and independent
Sleep eligibility/defenses/KO/crime/XP. Nightmare reuses the same targeted
mental transport with an independent actor slot bound to an exact confirmed
Sleep source. Its harmless private marker has no native DamageHealth/Paralyze
payload. Actual resolved Combat damage preserves Sleep, while ordinary hostile
contact wakes it; Sleep source loss/refresh ends Nightmare. MR scales DPS once,
without a level roll or repeated defense. Effect-time XP/current-save exact
ownership remain shared; neither cast nor pause/load grants XP or replays damage.
Expert mastery75→Adept and Pain50→Mind are separate explicit graph nodes;
Mind scales Mass Sleep, Pain scales Nightmare, and prerequisites add no extra
strength layer. All numbers are TEST in balance_config; starter127/+50,000.
Other six remaining Illusion spells are deferred by the user.
[Illusion details](ILLUSION.md), [decision](../DECISIONS.md),
[native checks](../KNOWN_ISSUES.md).

# Magic

## 2026-10-11 — Impact-area Mass Frenzy

IMPLEMENTED / 8 changed Lua syntax targets and 12 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.
Adept `requiem_illusion_frenzy_mass` is a data-only shared impact-area profile using
Frenzy's source/defense/AI/XP/crime owner. Fixed20ft, solid LOS and caster exclusion.
TEST power30/30s/cost75/Ward75/prepare0.5s/speed1.5/rawXP0.1s per confirmed victim.
Mind normal60/Prepared Empowered120 at base100; no Emotion bonus, common Adept costs.
Damage keeps Frenzy; Courage is independent. Exact confirmation keeps prior Combat
or grants one nearest eligible visible actor attempt within existing1000 units,
preserving routines/foreign packages and saved initialization without repeated scans.
Each successful eligible peaceful NPC source uses the existing independent-witness
Assault; legality freezes before Fight/Combat. Hostile release reveals Invisibility.
One paid launch/final reply, nil victim tokens, current-save active sources/XP/crime
resume without replay; load cancels transient paid flights/queries. Starter125/
Illusion15/23/+50,000 retained; no new perk/shared runtime/external edit/migration.
[Illusion](ILLUSION.md), [decision](../DECISIONS.md), [checks](../KNOWN_ISSUES.md).

## 2026-10-11 — Impact-area Mass Fear

IMPLEMENTED / 8 changed Lua syntax targets and 12 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.
Adept `requiem_illusion_fear_mass` extends the existing impact-area profile with
Fear semantics; no second projectile/AI/defense/payment/XP/crime system. Fixed20ft
around collision, shared solid LOS/caster exclusion and independent sources.
TEST power30/30s/cost75/Ward75/prepare0.5s/speed1.5/rawXP0.1s per confirmed victim.
Emotion normal60/empowered120 at base100; existing matching Adept/common costs.
Damage preserves Fear; Courage rejects it. Each successful eligible peaceful NPC
source needs an independent witness for one Assault; Combat/Pursue/failed/reflected
and Creature exceptions remain. Hostile release reveals maintained Invisibility.
One paid launch/final reply, no victim tokens, current-save active sources/XP/crime
resume without replay; load cancels transient paid flight/query. Starter124/
Illusion14/23/+50,000 retained; no new perk/external edit/old-save migration.
[Illusion](ILLUSION.md), [decision](../DECISIONS.md), [checks](../KNOWN_ISSUES.md).

## 2026-10-11 — Impact-area Mass Calm

IMPLEMENTED / 14 changed Lua syntax targets and 14 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.
Adept `requiem_illusion_calm_mass` reuses reticle projectile flight/payment and
mental-control victim defenses/source/XP. Its authorized impact query shares local
area geometry/LOS with existing elemental explosions/nova. One launch/final result,
independent recipients and no victim payment tokens/native area payload. Walls and
other spaces block; caster excluded, eligible allies/neutral living actors included.
TEST power30/30s/radius20ft/cost75/Ward75/prepare0.5s/XP0.1s per confirmed victim.
Emotion normal60/empowered120 at base100; fixedradius, shared Adept costs. Current-
load flight/query cancellation keeps launch spent; active victims do not replay.
Starter123/Illusion13/23/+50,000 retained; no external edit or old-save migration.
[Illusion](ILLUSION.md), [decision](../DECISIONS.md), [checks](../KNOWN_ISSUES.md).

## 2026-10-11 — Adept ranged Sleep

IMPLEMENTED / 9 changed Lua syntax targets and 10 unique focused models TESTED with mocked engine APIs / basic native gameplay confirmed by user; edge gameplay UNTESTED.
`requiem_illusion_sleep_target` reuses existing projectile mental-control release,
one launch payment, collision recipient, victim defenses and source-confirmed
Sleep knockout/XP/crime lifecycle. Only living eligible targets outside Combat;
late Combat transition rejects at Ward return/delayed add/final queued-marker
confirmation before a fresh knockout, with the launch spent. The last guard also
fixes Touch Sleep and preserves already accepted leases.
TEST power30/30s/cost50/Ward50/prepare0.5s/XP0.1s. Mind alone scales normal60/
empowered120 at base100; matching Adept mastery and common costs remain.
Current saves do not replay marker/knockout/payment/reward. Starter122/Illusion12/23/
+50,000 retained. Native edge checks pending; no external edit or old-save migration.
[Illusion](ILLUSION.md), [decision](../DECISIONS.md), [checks](../KNOWN_ISSUES.md).

## 2026-10-11 — Maintained Adept Invisibility

IMPLEMENTED / 15 changed Lua syntax targets and 12 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.
New `requiem_illusion_invisibility` reuses the common paid maintained Self toggle,
release preparation/costs, effect-time XP and current-save additive ownership.
Full concealment with hearing/search; attacks and interaction reveal. Profiled
hostile spells reveal at committed release, native nonprofiled harmful spells
at their existing input attempt. Vision only
reduces the existing upkeep formula; no empowered greater-strength variant.
TEST activation0/upkeep3/s/prepare0.35s/XP0.1/s. Adept mastery50 after Apprentice
uses matching-rank×0.45 and the normal perk lifecycle/graph. Owned rendering cannot
replace foreign Chameleon; native-hidden sources keep their existing limitation.
Starter121/Illusion11/23/+50,000 retained. No external edit or old-save migration.
[Illusion](ILLUSION.md), [stealth](STEALTH.md), [checks](../KNOWN_ISSUES.md).

## 2026-10-11 — Sleep switches to real native knockout

IMPLEMENTED / 15 changed Lua syntax targets and 16 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.
Sleep's exact harmless native lifetime marker replaces private Paralyze. A
source lease in the shared combat underflow ledger causes real engine KO; stock
fall/root movement/lying/getup and native unconsciousness replace all frozen
sampling and public-control recovery. No fake contact, animation queue or external
setting/assets edit. Common defenses, out-of-combat restriction, power/cost/30s,
XP/crime and starter120/+50,000 remain. Shared ownership/virtual Fatigue makes
regen and own capped refund paths coexist with combat KO. Current-save source,
time/rewards/debt persist; ordinary native animation phase can replay on load.
Native capped resource operations and very large external refills retain the
limitations described in [Illusion](ILLUSION.md) and [checks](../KNOWN_ISSUES.md).
The two visual-animation entries below are historical and superseded.
See [decision](../DECISIONS.md).

## 2026-10-11 — Sleep fall/getup pacing and bounded movement wait

IMPLEMENTED / 4 changed Lua syntax targets and 3 unique focused models TESTED with mocked engine APIs / revised native feel UNTESTED.
User observed native fall/getup but found them abrupt. Separate fallSpeed0.65 and
getupSpeed0.75 give stock humanoid1.54s/2.13s. Owned getup temporarily holds public
movement/side/yaw controls and Lua jump requests, without disabling AI/packages or
extending native Sleep/Paralyze/XP. Completion/yield stops writing without an old
intent restore; tolerate horizontal2/vertical8 world-unit settling, abort larger
external motion. Current phase saves remain. Physical XY root motion of native
knockout is not supplied by frozen sampling. No external edit; starter120/+50,000.
See [Illusion](ILLUSION.md), [decision](../DECISIONS.md), [checks](../KNOWN_ISSUES.md).

## 2026-10-11 — Sleep adds owned knockout falling and lying

IMPLEMENTED / 5 changed Lua syntax targets and 7 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.
Confirmed Sleep uses a public blended knockout pose with explicit sampling through
Paralyze's frozen animation clock. Refresh and current saves preserve phase;
normal wake from lying has visual getup; later tuning above holds movement through
that phase without extending Sleep. No queue clear, Fatigue/damage/AI package change; native
knockout/death and guarded foreign takeovers retain precedence. The pre-existing
custom equal-priority API limitation is recorded in KNOWN_ISSUES. Missing keys/API keep
existing Sleep immobilization. Starter120/+50,000 carry remain.
See [Illusion](ILLUSION.md), [decision](../DECISIONS.md), [checks](../KNOWN_ISSUES.md).

## 2026-10-11 — Sleep Touch reuses shared mental release, outside combat only

IMPLEMENTED / 12 changed Lua syntax targets and 14 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.
Apprentice Sleep uses existing Touch320, frozen Mind power, one typed defense,
strongest mental owner, exact native source and effect-time XP. Victim-local Combat
checks precede Ward and recheck final/delayed application; rejection spends once.
Only private Paralyze caster is self to avoid stock Harmful extra assault/self-wake;
original caster still owns crime/XP. Final Combat accepted contacts wake even at zero
damage, with narrow owned magical zero-impact notification after defenses.
No fake hit, second roll, Nightmare exemption or source replay. The later owned
knockout visual is described above and does not use the scripted animation queue.
Current saves preserve remaining time and identities. Starter120/+50,000 carry.
See [Illusion](ILLUSION.md), [decision](../DECISIONS.md), [checks](../KNOWN_ISSUES.md).

## 2026-10-11 — Frenzy shares ranged mental control and Mind family

IMPLEMENTED / 16 changed Lua syntax targets and 18 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.
Frenzy adds a profile to the existing inert targeted projectile, launch payment,
impact mental defenses and timed owner/XP. Shared control now owns typed native
Frenzy and witnessed Assault with pre-mutation innocence. One supported native
Combat seed selects a nearby visible actor after native confirmation, preserving
existing packages without replay or arbitrary deletion. Separate Mind family perk
at base50 after Emotion owns strength/empowerment with no stacked Emotion bonus.
Current saves preserve source/time/XP/initialization; in-flight ownership stays
transient. Starter119/+50,000 carry. See [Illusion](ILLUSION.md),
[decision](../DECISIONS.md), [checks](../KNOWN_ISSUES.md).

## 2026-10-11 — Ranged Fear uses existing launch-committed mental delivery

IMPLEMENTED / 9 changed Lua syntax targets and 14 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.
The new apprentice Fear profile reuses ranged Calm's inert carrier, frozen release
snapshot, reticle aim, actual collision target, typed Ward bypass/defense and one
launch-committed payment. Shared Fear owner supplies Flee, strongest control slot,
exact current-save cleanup and effect-time XP. Existing Fear crime collection starts
at impact before native Combat changes, never on launch/miss. No transport/runtime
change, native harmful payload or second charge/defense. Starter118/+50,000 carry.
See [Illusion](ILLUSION.md), [decision](../DECISIONS.md), [checks](../KNOWN_ISSUES.md).

## 2026-10-11 — Ranged Calm launch payment and inert carrier

IMPLEMENTED / 15 changed Lua syntax targets and 19 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.
The apprentice Illusion Calm extends existing targeted-direct projectile release.
Its profile alone uses deferred reservation + `projectileCommitOnLaunch`: accepted
carrier ACK commits once, retains final feedback with9.5s derived lifetime, while
misses/resistance/load cannot refund. Missing/failed aim/launch before acceptance
refunds. Existing other projectile/Touch policies remain unchanged.

`projectileAim='reticle'` reuses common first-person rendered-view bolt aim and
third-person actor-centred aim; no homing/target ray. Harmless/unreflectable
registered carrier routes actual collision to one owned mental Ward/victim hit,
with frozen release power and impact-time recipient/resistance. Ordinary SFP
Ward skips only that registered inert mental carrier; real mental hit remains.
Current load resets in-flight ownership, preserving spent payment and inert
restored visual. See [Illusion](ILLUSION.md), [checks](../KNOWN_ISSUES.md).

## Nine Restoration release scrolls — 2026-10-10

DECIDED / IMPLEMENTED / 15 changed Lua syntax checks and 18 focused models TESTED with mocked engine APIs / native gameplay UNTESTED. Current catalog: 79 scroll types (14 held / 65 release), with three saved starter copies each (237 total). Added Common/Blight Disease and Poison cures Self/Touch, Heal Self II, Healing Aura I Self/Touch. Reuse the ordinary beneficial release routes, exact-copy receipts and shared virtual school skill 25. No Magicka, learning, XP or empowerment; pre-dispatch failures refund and dispatched attempts stay spent. Current Aura snapshots preserve healing/Respite/lifetime without payment replay. Originals remain unchanged and +50,000 test carry is retained. [Restoration details](RESTORATION.md), [decision](../DECISIONS.md), [native checks](../KNOWN_ISSUES.md).

## Eleven Mysticism detection scrolls — 2026-10-10

DECIDED / IMPLEMENTED / 11 changed Lua syntax checks and 16 focused models TESTED with mocked engine APIs / native gameplay UNTESTED. Current shared catalog:70 scroll types (14 held,56 release); cumulative starter three each once (210 total). Eleven new held entries cover every Requiem detector. They reuse existing0.35s Normal/Quick preparation, exact-copy activation/refunds, button-held ownership and load cleanup, with no Magicka/learned spell/XP/empowerment. Current ranges stay150ft; the common virtual-school-skill25 rule is retained. Legacy short detection providers now receive authenticated options consistently through start/confirm-failure cleanup.

Three verified Morrowind.esm BOOKs supply appearance/economics only, without native timed detection payload. Compact RU/EN use existing bounded public IE/MWE paragraphs. The user explicitly deferred replacing originals: original detection/Intervention/Mark/Recall records stay unchanged; teleport scrolls are not added. Saved starter grants and +50,000 carry headroom remain. Earlier school-specific sections describe their own additions;70 is the current total. No new script registration, external edit or old-save migration. [Detection](DETECTION.md), [decision](../DECISIONS.md), [pending checks](../KNOWN_ISSUES.md).

## Apprentice/Adept Destruction scrolls — 2026-10-10

DECIDED / IMPLEMENTED / 13 changed Lua syntax checks and 20 focused models TESTED with mocked engine APIs / native gameplay UNTESTED. Current shared catalog: 59 scrolls (three held, 56 release); starter three each once (177 total). Ten new release entries cover all four Apprentice attacks, three Adept group attacks and three Adept elemental Cloaks. Existing Normal/Quick preparation, release timing, one-copy receipts, virtual school skill 25 and no Magicka/learned spell/XP/empowerment are reused. Early failure refunds; dispatched misses and later errors stay spent. Elemental attacks reuse the existing damage/defense transport; Cloaks retain native defense/lifetime and save scroll identity for fixed skill on later ticks/load.

Nine immutable Morrowind.esm BOOKs supply visuals/economics only. Common LOAD and public IE/MWE paragraphs provide compact RU/EN descriptions; original world scrolls are not replaced. Starter saved grants and +50,000 carry headroom are retained until the user ends mod testing. No new script registration, external edit or old-save migration. Earlier school-specific sections describe their own additions; 59 is the current total. [Destruction details](DESTRUCTION.md), [decision](../DECISIONS.md), [pending checks](../KNOWN_ISSUES.md).

## 2026-10-09 — Conjuration release scrolls

DECIDED / IMPLEMENTED / 14 focused models TESTED with mocked engine APIs / native gameplay UNTESTED. Add 32 exact counterparts through the existing scroll catalog:18 creature summons,12 bound weapons, armor and shield; exclude Banish/Command and unimplemented Dremora Lord. The full catalog now has 49 entries (three held and 46 release), and the cumulative starter grants three of each once (147 total). Existing receipt/grant state prevents retry/load replenishment of spent copies.

New IDs are `requiem_scroll_summon_*` and `requiem_scroll_bound_*`, mapped to the canonical existing spells. BOOK appearance/economics templates are verified base Morrowind.esm `sc_summonskeletalservant`, `sc_summonflameatronach`, `sc_summonfrostatronach`, `sc_summongoldensaint` and `sc_lordmhasvengeance`. Owned CastOnce selectors contain one inert Conjuration marker; no native summon, bound, Reflect or other template payload is inherited. Existing 17 selectors and immutable native BOOK/ENCH records retain their behavior.

Reuse preparation/release visuals and exact-copy controller authority. Creature direct execution authenticates the paid source and commits before its existing logical/status/global spawn. Bound branches preflight their existing marker/API, use the shared virtual-school-skill 25 helper for perk duration markers, then commit before the existing native add/equipment lifecycle. Scrolls bypass Magicka/learning/XP and cannot be empowered. Early cancel or failure before dispatch preserves/refunds; a dispatched attempt remains spent. Creatures/Armor/Shield inherit Normal/Quick; Bound Weapons inherit Normal-only boundWeapon visuals. Base duration 60/120, summon cap, placement, shield restrictions, ammunition and skill-independent perks remain existing Conjuration rules.

`descriptionParams` supplies central Conjuration baseDuration to both LOAD and bounded public IE/MWE descriptions; school metadata belongs to each definition. LOAD preflights all description parameters before writing selectors. Current-save summon and bound local/global authority preserves live instances/status/lifetimes and cleanup without replaying casts. Native checks and existing unfinished bound issues are tracked in [KNOWN_ISSUES](../KNOWN_ISSUES.md); detailed families/lifecycle are in [CONJURATION](CONJURATION.md).

## 2026-10-09 — Telekinesis rendered-camera targeting

IMPLEMENTED / focused player and fallback models TESTED with mocked APIs / native first-person acquisition, pull and release TESTED. After the upkeep/tooltip hotfix the user confirmed that the magic menu works, while the standalone item still does not move in first person. The new native log consistently reports `rendering-ray-unmapped-hit`, before acquiring a target or charging HOLD upkeep. LuaPhysics does not replace normal item visuals; its own grab query repeats the same legacy camera calculation. OpenMW's visual ray excludes effect geometry, so cast VFX is not established as the obstacle.

Telekinesis now derives both eye and forward from `camera.getViewTransform():inverse()`, as already used for Requiem's corrected prepared elemental aim. OpenMW's legacy viewport helper computes a point from that matrix but subtracts the separate `camera.getPosition()`; the earlier prepared-cast investigation demonstrated that those origins can disagree. Acquisition and the held spring destination use the same rendered-camera basis in both first and third person. Existing visual-ray object mapping, player ignore, portable filter, range, preparation, payment and physics/fallback authority remain unchanged. The observed ground/geometry hit was consistent with a displaced ray. After installation the native log reaches ARMED→ENGAGE→PHYSICS READY→RELEASE on an iron shortsword and steel crossbow, with lower distances on repeated acquisitions; the user confirms that the item now pulls. Native third-person and load cleanup remain untested. Failed-hit diagnostics include distance when available. No balance or save-format change. See [pending checks](../KNOWN_ISSUES.md).

## 2026-10-09 — Telekinesis upkeep and tooltip recovery

The 2026-11-02 [Apprentice Mysticism decision](MYSTICISM.md#telekinesis-rank) supersedes the fixed unranked rate described here.

Historical implementation / five focused models passed with mocked APIs / native gameplay UNTESTED. Unranked `requiem_telekinesis` retained its central manual `balance.telekinesis.magickaPerSecond=10`; no new rank or mastery/stat discount is introduced. The common `magic_cost_rules.getChannelCost` supplies this validated rate only for the exact existing enabled Telekinesis record; arbitrary unranked/missing/disabled records remain unavailable. Both the channel provider and MWE tooltip use that API. This repairs an unavailable rate which previously would stop a successfully acquired channel at `missing-cost` and throw `string.format(nil)` in the tooltip.

The MWE adapter resolves legacy upkeep into a local value and never modifies shared presentation metadata. Missing/nonfinite rates display the existing RU/EN unavailable label rather than aborting tooltip construction; all prior channel permissions and public API hooks remain intact. The log's later external MWE `deepDestroy(nil layout)` follows those interrupted tooltip builds; restart is needed to discard the damaged UI state. Acquisition keeps its existing camera/visual ray/type filter, but debug output distinguishes camera failures, ray exceptions, misses, unmapped geometry and nonportable record/type. The user's standalone-item failure happened before HOLD/payment and still requires native reproduction; this task does not infer a rendering-ray defect or change targeting based on that generic message.

LuaPhysics's separate `onInit` debris record registration also fails in the same session; that external fault is outside this adapter change and does not prove the item impulse interface is unavailable. External files are read-only. Existing current-save cleanup and the missing-physics one-shot relocation remain unchanged. See [KNOWN_ISSUES](../KNOWN_ISSUES.md).

## 2026-10-09 — Seven fixed Mage Armor scrolls

DECIDED / IMPLEMENTED / focused content, controller/payment, fixed armor/combat and regression models TESTED with mocked APIs / native gameplay and tooltip fit UNTESTED. The user clarified that these are new scrolls, not changes to ordinary Mage Armor spells. Base `Morrowind.esm` contains seven Barrier scrolls: I–VI and IX; VII/VIII are absent. Add seven owned variants for a later one-to-one correspondence:

| New scroll | Read-only Barrier BOOK template | Fixed Armor Rating | Duration |
| --- | --- | --- | --- |
| Mage Armor I | `sc_firstbarrier` | +20 | 300s |
| Mage Armor II | `sc_secondbarrier` | +40 | 300s |
| Mage Armor III | `sc_thirdbarrier` | +60 | 300s |
| Mage Armor IV | `sc_fourthbarrier` | +80 | 300s |
| Mage Armor V | `sc_fifthbarrier` | +100 | 300s |
| Mage Armor VI | `sc_sixthbarrier` | +120 | 300s |
| Mage Armor VII | `sc_ninthbarrier` | +140 | 300s |

Duration is 300 seconds (5 minutes), as requested by the user. Armor ratings remain TEST / NOT FINAL, centralized in `balance.channelScrolls.mageArmor1` through `mageArmor7`. Every `requiem_scroll_mage_armor_N` reuses the existing Mage Armor I 0.30s Normal/Quick self-buff release route. Hold to prepare and release; Ready waits for its actual prepared-animation release marker, while Quick uses its existing release route. One authenticated inventory copy authorizes the cast. Early cancellation or unavailable executor preserves/refunds it; a dispatched cast stays spent. No learned spell, Magicka requirement/debit, empowerment or Alteration XP.

Armor Rating and duration are fixed for each source record. Real skill, virtual skill 25, Improved Mage Armor, mastery, Stability, empowerment and Spell Armor do not increase either value or grant additional resistances/DR. The fixed source does not qualify as ordinary Mage Armor for perk prerequisites. Ordinary armor spell balance/scaling remains unchanged. A new ordinary or scroll armor cast replaces the existing Mage Armor family in either direction; scroll ranks do not stack.

LOAD preflights the complete seventeen-scroll catalog, the central fixed custom effect and all seven immutable templates before writing. Each BOOK owns an inert CastOnce Shield-art marker. Its private `_payload` SPELL costs zero, is not a starter/learned catalog spell and contains exactly one Self effect: `requiem_scroll_mage_armor_fixed`, the fixed rating and duration. The shared pure-effect/combat system reads it as flat magical Armor Rating and uses the existing particle presentation. No native Shield or Reflect, mastery DR or resistance payload is inherited from Barrier IX. Original Barrier BOOK/ENCH records and placed copies remain unchanged; world/inventory conversion to these new records is a future task.

Compact RU/EN names/descriptions and both public IE/MWE paragraph hooks display the exact central source rating/duration, width 320 with automatic height. The cumulative starter grants three of seventeen records once (fifty-one total), preserving the existing ten saved grants; late failure, retry and current reload cannot refill successful spent copies. Native active-effect lifetime/expiry/dispel and current saves follow the shared self-buff family; loading clears transient preparation without resuming or refunding a spent cast. No old-save migration or external dependency edits. The content model covers all records/payloads/template preservation, full preflight and gates, per-record grant retries/current save and both menu parameters. `tools/test_fixed_armor_scrolls.lua` exercises the actual Quick/Ready controller and PLAYER/GLOBAL authority for all seven ranks at skills 0/25/100/175 with perk flags, exact-copy/forged-rank/replay guards, eleven refundable preflight failures, post-dispatch spent errors, modeled native lifetime/current load/expiry/dispel, particles, actual combat and Character Sheet gear/nonstacking, and ordinary III/Improved/Spell Armor regressions. Shared skill/payment/content, existing held/release routes and ordinary armor duration/VFX/Alteration models also pass. Native armor mitigation, replacement, visuals, duration and menu fit are pending in [KNOWN_ISSUES](../KNOWN_ISSUES.md); see the [decision](../DECISIONS.md) and [casting policy](CASTING_ANIMATIONS.md).

## 2026-10-09 — Fixed-tier Knock scrolls — amended 2026-10-11

DECIDED / IMPLEMENTED / native gameplay and tooltip fit UNTESTED. The current
three release entries reuse the common catalog and lock/aim/payment route;
focused verification is recorded in the current section above.

| Scroll | Record ID | Shared executor | Lock ceiling | Preparation |
| --- | --- | --- | --- | --- |
| Apprentice / Ученик | `requiem_scroll_knock_apprentice` | Knock I | II, Apprentice | 0.30s |
| Expert / Эксперт | `requiem_scroll_knock_expert` | Knock II | IV, Expert | 0.35s |
| Master / Мастер | `requiem_scroll_knock_master` | Knock III | V, Master | 0.45s |

Every ceiling includes weaker locks: Expert/Master include Adept, while
Apprentice/Ondusi rejects it. No separate Novice or Adept scroll is present.
Authenticated `knockMaxTier` supplies the ceiling; caller numeric data cannot
choose it. Actual Alteration/mastery/empowerment/Magicka do not gate or scale
scrolls. Shared virtual skill 25 remains; ordinary Knock I/II/III retains
its normal/empowered ceilings and costs.

Aim at a Door/Container, prepare and release once. Ready waits for the real
prepared-animation release marker; Quick follows its existing release route.
Reuse targeting range, bound-weapon animation, Open hand/impact VFX and
`security_rules.resolveLock`/`Lockable.unlock`. No learned spell, Magicka,
Alteration XP or empowerment. Key Only remains protected; traps, ownership,
crime, assigned keys and scripts follow ordinary Knock behavior.

Exact-copy authorization precedes execution. Early cancel, missing executor
or ray-scheduling failure preserves/refunds the copy; successful scheduling
commits the attempt. Later miss/invalid/strong/Key Only/timeout/current-load
results stay spent. Final-copy deletion permits only that paid attempt.
Current-load clears transient targeting without replay/refund; saved grants
cannot refill spent copies. No old-save migration.

LOAD preflights the current shared catalog and creates three inert Knock
CastOnce markers, using Open artwork/Target display range without native
Open application. Ondusi's original BOOK ID selects the Apprentice profile
and keeps its original name/model/value/weight; its shared native ENCH stays
intact. Galmes and Ekash retain Expert and Master mappings. Public IE/MWE
use compact RU/EN `BASE.textParagraph` descriptions, width 320/automatic
height. Focused checks cover all three ceilings/five lock tiers on Door and
Container, virtual skill/forged source/ceiling, refunds/spent outcomes and
ordinary Knock regressions. Native aiming, timing, locks and menu fit remain
pending in [KNOWN_ISSUES](../KNOWN_ISSUES.md).
[Decision](../DECISIONS.md), [casting policy](CASTING_ANIMATIONS.md).

## 2026-10-09 — Compact scroll tooltips

IMPLEMENTED / focused syntax and existing content/UI model TESTED with mocked APIs / native fit UNTESTED. The six original catalog descriptions are shared between LOAD BOOK/marker text and the public Inventory Extender/Magic Window MAGIC_ITEM modifiers. User screenshots `screenshot046.png` (Icarian Flight in the magic menu) and `screenshot047.png` (Burden in inventory) show that newlines in a single `BASE.textNormal` Text widget collapse into an excessively wide row; MWE's existing string wrapping alone did not provide a multiline widget.

Only the scroll-specific modifiers now use supported `BASE.textParagraph`: the dependencies inherit its read-only, multiline, word-wrapping TextEdit from native MWUI. Requiem sets width 320 and automatic height, retains the `requiemChannelScroll` deduplication name, and leaves generic text helpers, other tooltips and third-party files unchanged. RU/EN descriptions contain short authored lines (at most 48 characters with virtual skill 25 substituted); the three held-effect labels use plain effect names and item names retain their existing spelling. The same localized text remains authoritative in both menus, native marker descriptions and scroll bodies. It preserves hold/release, permissions, free Magicka and one-copy use, cancellation, Burden misses, 15-second jump charges, virtual-skill parameters and Icarian movement/load/Fatigue/fall behavior. This presentation change does not alter balance, casting, save state or migration policy.

Three changed Lua files parse and the existing `test_channel_scroll_content.lua` model passes with paragraph-aware mocked UI templates; these checks confirm adapter/layout and localization-parameter delivery, not native size. After a full restart compare all catalog scrolls in both menus at the user's font/UI scale. Remaining visual validation is tracked in [KNOWN_ISSUES](../KNOWN_ISSUES.md).

## 2026-10-09 — Alteration scroll catalog

DECIDED / IMPLEMENTED / focused automated models TESTED / native gameplay UNTESTED.

- Sixteen approved scrolls reuse the current Alteration profiles without requiring their learned spells: `requiem_scroll_levitation`, `requiem_scroll_water_walking`, `requiem_scroll_water_breathing`, `requiem_scroll_burden` («Свиток обузы») , `requiem_scroll_jump` («Свиток прыжка»), the remade original `sc_icarianflight` («Свиток Полета Икара»), the three fixed-tier Knock scrolls and seven fixed Mage Armor scrolls listed above. The ordered `balance.channelScrolls.catalog` and shared `channel_scroll_rules` identify channel/release sources for LOAD, controller, payment, executors, starter and UI. Each owns a CastOnce `_channel` enchantment with one inert `_marker` display effect: no gameplay payload, magnitude or duration. The fixed Mage Armor entries separately own private fixed custom-effect SPELL payloads. LOAD preflights the complete catalog before writing. The Morrowind BOOK templates are `sc_uthshandofheaven`, `sc_selynsmistslippers`, `sc_daynarsairybubble`, `sc_fadersleadenflesh` and `sc_tinurshoptoad`, plus `sc_ondusisunhinging` for Knock and the original `sc_icarianflight` for its own replacement; Tinur's Slowfall and Icarian Flight's Fortify Acrobatics are not inherited. The seven Barrier BOOKs supply immutable armor appearances only. Icarian Flight keeps its original-ID replacement; the approved 124 original aliases use the mapping described above. Their shared native enchantments, Tarhiel/quest scripts, unrelated enchanted items and public spells remain intact.
- The three channel scrolls pay for one uninterrupted hold. Preparation is free; after preparation the GLOBAL authority removes exactly one selected inventory copy and returns its receipt before the existing provider applies its owned effect. Early release/cancel preserves the scroll; rejection or cancellation before actual activation refunds a paid request. After activation the copy stays spent, and release, selection/stance change, incapacitation or animation interruption ends the effect. Levitation retains Quick/Ready, 0.5s preparation and Flight integration; its magical speed contribution uses fixed virtual Alteration 25. The water scrolls retain Ready-only Spell-stance entry, animation readiness and no empowerment. Water Walking waits for shared windup (currently 0.34s) and allows feet depth up to 256 world units, rejecting greater depth before/during preparation, activation and sustain. Water Breathing retains 2s preparation and native underwater breathing.
- Burden and Jump are prepared release scrolls, not held effects. Both reuse their existing 0.30s Normal/Quick routes and visuals without empowerment. In Ready, holding prepares to READY; button-up resumes the prepared animation, and its actual release marker triggers authorization and one dispatch. Quick preserves its existing button-up dispatch, without waiting for that prepared-animation marker. Both routes require GLOBAL exact one-copy authorization before their ordinary executor applies the effect. Early cancellation, missing executor/invalid aim or rejection before dispatch preserves/refunds the copy. Dispatch commits the copy: a Burden miss, wall hit or launch failure after the attempt does not refund it. Burden keeps its current projectile and mobility power/duration. Its existing custom-payload ResistMagicka gap remains; this scroll task adds no Ward/Mirror handling and does not establish vanilla-equivalent target defense. See the [existing Burden limitation](../KNOWN_ISSUES.md). Jump and Icarian Flight grant the existing next-jump charge with 15s lifetime. Standard Jump uses the magical height multiplier calculated at fixed virtual Alteration 25; Icarian Flight uses the generic fixed per-scroll override `jumpHeightMultiplier=1000` (TEST / NOT FINAL). Each replaces the one pending charge rather than stacking a second charge; it does not add Slowfall or sustain a Jump effect while the button is held. There is no new delivery, physics or animation system.
- Every current and future scroll ignores the caster's actual magic-school skill. School-skill scaling, including skill-dependent perk terms, reads `balance.channelScrolls.effectiveSkill` (currently 25) through shared `channel_scroll_rules.skillValue` on an authenticated scroll source. Levitation uses that value for magical flight speed throughout its hold; Jump uses it when creating its magical multiplier. Any future school-skill-dependent perk term must use the same virtual input. Water Walking, Water Breathing and Burden have no school-skill scaling. Existing flat perk benefits and physical movement/Acrobatics inputs remain intact; ordinary spells still use real school skills. New scrolls from any school must use the same helper rather than reading caster skill directly or adding a separate scaling system.
- Authenticated scroll contexts bypass all Magicka checks/debits and Alteration XP, work at zero reserve, and never add a learned spell. Ordinary spell routes retain their costs, permissions and XP. Native Use/OSSC fallback is suppressed for owned scroll casts. Ready entry requires Spell stance. A held channel tolerates automatic native lowering to Nothing only when its consumed last-copy handle is invalid/count zero and no enchanted item remains selected while Use is still held; drawing a weapon or stance loss with remaining copies interrupts. Release receipts keep the final-copy dispatch valid without authorizing another cast from a disappeared item.
- Current saves preserve deduplicated payment/cancellation/finalization receipts and per-record starter grants. Loading never resumes an unheld channel or preparation; owned channel/Jump contributions are cleared, unrelated sources remain intact, and dispatched/activated copies stay spent. No old-save migration. The current cumulative starter grants three of each canonical profile once (264 copies, including 48 Alteration copies) through `balance.channelScrolls.testBootstrap`; the full original starter adds 384 separately, for 648 across 216 IDs. Partial grant retries and reload never replenish successful spent copies. RU/EN and public Inventory Extender/Magic Window MAGIC_ITEM hooks explain each scroll's channel or release use and free Magicka. Feature, catalog and fixture gates remain centralized.

Icarian Flight reuses Jump's source-owned native modifier and removes that contribution after the next native jump. It has no Slowfall, fall-damage reduction or flight immunity, and does not alter Acrobatics, position or velocity. Existing world and Tarhiel inventory references retain `sc_icarianflight`, and no Tarhiel script is changed. The intended distance is approximately one third of base Vvardenfell for a moving launch: with current native jump GMSTs, height ×1000 estimates about 13.75 cells/112,657 units at 45 degrees, full Fatigue and 50% native encumbrance, compared with 114,688 units for one third of the base 42-cell width. This is an arithmetic balance target, native gameplay UNTESTED; running, load/Fatigue, collision and elevation determine real travel. Current Requiem jump GMSTs exclude Acrobatics from launch power; the permanent school-skill25 rule continues to hold. See the [Icarian decision](../DECISIONS.md) and [native checks](../KNOWN_ISSUES.md).

The distance estimate is an inference from the inspected native [jump impulse](https://github.com/OpenMW/openmw/blob/master/apps/openmw/mwclass/npc.cpp#L823), [moving-launch direction](https://github.com/OpenMW/openmw/blob/master/apps/openmw/mwmechanics/character.cpp#L2014), [airborne inertia/gravity](https://github.com/OpenMW/openmw/blob/master/apps/openmw/mwphysics/movementsolver.cpp#L151) and [world-unit constants](https://github.com/OpenMW/openmw/blob/master/components/misc/constants.hpp#L6), together with read-only base `Morrowind.esm` LAND bounds and current `Requiem.omwaddon` jump GMSTs. It does not establish real landing distance.

Focused verification uses `tools/test_release_scroll_controller.lua` (actual shared controller plus PLAYER/GLOBAL authorization), `tools/test_release_scroll_executors.lua` (actual authorization plus Jump, targeted/SFP and mobility paths), `test_channel_scroll_transactions.lua`, `test_channel_scroll_content.lua` and the existing held controller/provider/integration regressions. Actual controller/authority, paid executor, common transaction/content and held regression models passed with mocked engine APIs; this does not validate native gameplay. Focused fixed-skill and regression models passed with mocked engine APIs: actual Alteration 0/25/100/175 retains scroll Levitation ratio 0.60 and Jump height multiplier 1.5 without evaluating actor-school-stat getters; ordinary Jump at skill 100 retains normal 2.5 and empowered 3.25. `test_scroll_skill.lua` covers the catalog mappings, future-school mapping, lazy ordinary skill readers and shared `descriptionParams`; `test_channel_scroll_content.lua` confirms actual LOAD, MWE and IE delivery of the central localized value. Current payment/load regressions also pass. The Icarian extension passes focused models for record-specific authorization when two records share the Jump spell, fixed huge-charge potency/lifecycle and full-catalog LOAD/starter/tooltips; the original Icarian native enchantment stays unchanged. Native comparisons of the same scroll at Alteration 0/25/100 and with temporary skill changes during Levitation, plus stack/last-copy input, zero Magicka, Burden delivery and its unchanged defense limitation, Jump charge, water movement/air/depth, interruption, current save/load and tooltip checks remain pending in [KNOWN_ISSUES](../KNOWN_ISSUES.md). Shared animation behavior is described in [CASTING_ANIMATIONS](CASTING_ANIMATIONS.md).

The first Restoration healing slice and its shared living-only target rule are
documented in [RESTORATION.md](RESTORATION.md). It uses the common channel,
self-buff release, ranked cost, XP/noise and Magic Window Extender paths;
Restoration does not introduce a second casting or cost system.

Morrowind Requiem существенно перерабатывает магию.

Skyrim Requiem используется как источник идей и ориентиров, но механики не обязаны быть прямыми копиями.

При разработке необходимо различать:

- spell design;
- attribute scaling;
- perks;
- MagicEffects;
- UI representation;
- NPC spell usage.

Не добавлять скрытые связи между характеристиками и магией без отдельного решения.

## Intelligence — FINAL

В обычном gameplay scaling Intelligence влияет только на Spell Cost Reduction.

При создании персонажа Intelligence может участвовать в расчёте стартовой Max Magicka.
После создания персонажа Intelligence не увеличивает Max Magicka.

Он НЕ влияет на:

- Max Magicka после создания персонажа;
- spell magnitude;
- spell damage;
- cast chance;
- magicka regeneration;
- Magic Resistance.

Основное описание находится в ATTRIBUTES.md.

## Willpower — FINAL

Willpower влияет на Magicka regeneration и увеличивает Magic Resistance.

Основное описание и формулы находятся в ATTRIBUTES.md.

Вне боя Magicka и Stamina восстанавливаются в 2 раза быстрее.
Текущий `outOfCombatMultiplier = 2.0` является намеренным поведением (`FINAL`).

NPC могут иметь более высокий magicka regeneration, чем игрок.

Magic Resistance от Willpower рассчитывается Requiem derived attribute system
и применяется как обычный Resist Magicka.

Design decision: `FINAL`. Implementation status: `IMPLEMENTED`.
Статус `TESTED` автоматически не присваивается; требуется отдельное подтверждение теста.

## Mage Armor — FINAL first balance version

Mage Armor школы Alteration имеет три уровня.

Mage Armor I:
- 40 Armor Rating.

Mage Armor II:
- 80 Armor Rating.

Mage Armor III:
- 120 Armor Rating;
- дополнительный отдельный эффект:
  50% Less Physical Damage.

50% Less Physical Damage должен быть отдельным
multiplicative physical damage reduction layer поверх обычного Armor Rating.

Это ключевое качественное отличие мастерского Mage Armor III от первых двух уровней.

Перк улучшения Mage Armor должен усиливать только Armor Rating component.

Он НЕ должен усиливать отдельные 50% Less Physical Damage Mage Armor III.

Scaling perk должен быть плавным и зависеть от Alteration skill.

Не придумывать точную формулу scaling, если она не зафиксирована отдельно в коде/документации.

### Mage Armor duration — DECIDED / IMPLEMENTED / runtime UNTESTED

2026-09-26: по запросу сделать рост длительности аналогично Колдовству
применён rank-based подход к существующим перкам мастерства Изменения.
Отдельный дополнительный perk gate не добавлен (рабочая трактовка запроса
и выделенного пользователем примера Skyrim Requiem).

- Требуется именно перк мастерства ранга заклинания; без него остаётся база.
- Коэффициент: +1/2/3/4/5% за пункт базового Изменения для
  novice/apprentice/adept/expert/master. Ступени не складываются.
- Как в Колдовстве, навык округляется вниз и ограничивается 0–100;
  итоговая длительность округляется до ближайшей целой секунды.
- Формула: `baseDuration * (1 + skill * percentPerSkill / 100)`.
- Mage Armor I/II/III имеют ранги novice/adept/master и базу 60/60/10 секунд;
  при навыке 100 и нужных перках — 120/240/60 секунд.
- Коэффициенты в `perks.alteration.durationPercentPerSkillByRank`.
- Рейтинг брони и отдельные 50% DR III не усиливаются этой формулой;
  оба компонента III действуют одинаковое увеличенное время.
- Длительность фиксируется при выпуске. Existing active casts сохраняют свой
  остаток времени; новый cast заменяет все старые варианты семейства.
- LOAD records для 0–100 и player direct executor используют общую формулу;
  MWE показывает актуальную длительность, базовый AR и DR; RU/EN обновлены.
- Изменение охватывает player normal/quick direct path. NPC scaling и
  сторонние native cast paths не реализованы этой задачей.

LuaJIT syntax, 606 LOAD records (обычные и усиленные), perk gates, rank isolation, rounding/clamp,
одинаковая длительность компонентов III и регрессия расчётов Колдовства проверены.
Игровые проверки применения, UI, смены ранга и сохранений остаются `UNTESTED`.

### Empowered Alteration — DECIDED / IMPLEMENTED / runtime UNTESTED

2026-09-26 пользователь выбрал аналог нашего Колдовства: база брони
60/60/10 секунд, усиление ×2 длительности за ×1.5 магии.

- Перк `requiem.alteration.empowered_casting` («Усиленное изменение»):
  базовое Изменение 25, перк ученика, обычное очко перка.
- Полноценный Ready Magic использует существующую empowered pipeline;
  Quick Cast остаётся обычным. Без нового перка полноценный каст тоже обычный.
- Удвоение применяется после расчёта длительности через mastery. Наличие
  перка мастерства ранга не требуется для самого усиленного каста:
  без него удваивается базовая длительность.
- AR и процент отдельного DR III не меняются; оба эффекта продлеваются вместе.
- При Изменении 100 с нужным mastery: обычная/усиленная длительность
  I = 120/240 с, II = 240/480 с, III = 60/120 с.
- Multipliers хранятся в `magicCasting.spells[spellId].empowered`, minimum skill
  в `perks.alteration.empoweredCasting.minimumBaseSkill`. База — в
  `magic.alteration.spells`. MWE показывает усиленное время после получения перка.
- Funding сохраняется существующей системой перков; load/reset/onAdd/onRemove
  и constellation включают новый перк. Старые IDs обычных вариантов сохранены.
- `tools/test_mage_armor_duration.lua`: изолированные проверки регистрации,
  gates, release/replacement и списания магии; runtime в игре `UNTESTED`.

### Mage Armor presentation — IMPLEMENTED / appearance TESTED / intermittent recovery UNTESTED

По запросу пользователя (`DECIDED`, 2026-09-26) Mage Armor должна оставлять
небольшие светлые частицы без фиолетовой овальной оболочки. Используется
вариант штатной Shield hit модели со скрытым `Tri GeoSphere01`;
particle blocks не меняются. Путь модели: `pureBonuses.mageArmorVisual.model`.
Текстура частиц берётся из соответствующего MagicEffect. Визуал следует активному эффекту,
а не состоянию подготовки заклинания; снимается при окончании/рассеивании и
восстанавливается после загрузки. При нескольких активных рангах показывается
старший. Это presentation fix для direct casting, без изменения FINAL balance.
Прежний полный Shield VFX виден на пользовательском скриншоте. Для нового варианта
пройдены OpenMW niftest, binary diff и изолированные LuaJIT lifecycle checks.
2026-09-26 пользователь подтвердил работу исправленной брони: новый визуал — `TESTED`.
Это не подтверждает отдельно числовой баланс, perk scaling и DR III;
загрузка сохранений, expiry/dispel и покрытие обычного/quick cast остаются `UNTESTED`.

## Apprentice Alteration Light

2026-11-07 / DECIDED / IMPLEMENTED: the user's newer direction replaces the
earlier Frost Cloak palette with `restorehealth`, matching healing spells,
for both ordinary Light and Light on Target. The existing shared owner applies
its particles to readied palms, preparation/READY, the empowered center and FP
core; committed release uses that visual source's cast burst. Active white
wisp/lamp gameplay retains its owner. Syntax/scoped models TESTED; native
palette/user acceptance UNTESTED.

The Requiem spell `requiem_alt_light` is Apprentice Alteration. The existing
Alteration mastery gate and spell-cost framework apply. One public spell has
an Alteration selector; at release the shared `self-buff-direct` path applies
a private timed spell with the `requiem_alt_light_glow` effect. Four records
represent Normal and Empowered with and without Stability. Recasting removes
the active variant. A later cast turns it on again.

DECIDED / IMPLEMENTED 2026-11-03. At rest a small white wisp circles above the
caster's head. While the caster moves, the centre of the orbit follows with
inertia. A faster run produces a longer trail. After a stop the centre eases
back overhead in about a second. The orbit keeps its phase through turns.
The visible core and the point illuminating the scene share a single
non-carriable OpenMW Light object. Each active simulation frame places it at
the computed world position. A ray from the current head keeps it on the near
side of walls and ceilings. Crossing adjacent exterior cells preserves the
trail. A teleport starts the orbit at the destination.
The active spell owns the lifetime. The global script saves the lamp reference
and reuses it on load. The Light Staff shares this spell. Other Light sources
use their original native effect.

Preparation must finish before release. Quick Cast and Prepared Normal use the
normal variant. Empowered Alteration doubles duration for the existing ×1.5
Magicka multiplier. Stability extends either variant by ×1.5. The general
Requiem cost modifiers and one cast-noise event use the existing release owner
for both activation and removal. A successful activation awards one Alteration
XP event. Removal awards none. Recasting still costs Magicka. The public
tooltip reports Alteration, Apprentice, strength and effective durations in
RU/EN, without exposing private records.

The provisional config sets cost 25, magnitude 30, base duration 240s and
preparation 0.30s. Effective durations are 240/480s without Stability and
360/720s with it. The lamp has 22 world units of radius per point (660 at 30),
RGB (248, 250, 255), a 12-unit horizontal orbit every 6s, and a centre
20 units above the tracked head with 1.8 units of vertical drift at rest.
The follow time constant is 0.22s. The sampled orbit centre can trail by up
to 52 units horizontally and 8 vertically. A single displacement over 256
units also resets tracking. Current saves retain the lamp reference and
the orbit centre's displacement.
See [native verification and pending checks](../KNOWN_ISSUES.md#orbiting-alteration-light--2026-11-03).

## Light on Target

2026-11-07 / IMPLEMENTED: casting now uses `restorehealth`, matching ordinary
Light and healing spells, including ordinary/empowered hand particles and FP
cores. This supersedes the earlier Frost Cloak palette. The fired white lamp
and its delivery/impact/lighting mechanics retain their existing owner.
Syntax and scoped models TESTED; native colour acceptance UNTESTED.

DECIDED / IMPLEMENTED 2026-11-03. `requiem_alt_light_target` is a separate
Apprentice Alteration spell. A white wisp lights the scene throughout its flight.
It sticks at the first physical surface, including terrain, doors and water.
On contact with a live NPC or creature it seeks the existing targeted Ward/Mirror
decision. A passed hit makes the same lamp orbit above the target and follow it
using Self Light's motion. A corpse counts as a surface. If a marked target dies,
the wisp settles at the place of death for its remaining time.

Normal and Quick use the aimed `boundWeapon` visual and the existing targeted
release, payment and cast-noise path. Empowered uses the native prepared route.
One successful launch illuminates immediately and awards one cast XP event.
The central test settings are 25 Magicka, 0.30s preparation, 900 units/s and
60 seconds **from contact**. Empowered doubles duration, Stability multiplies
it by 1.5, and both give 180s. Each cast has its own lamp and clock. A miss
cleans up at the common eight-second flight limit. At point-blank range the
light traces the obstructed first-person muzzle segment from the eye.

The orbital and fired lights share their model, white colour and radius. The
new spell appears in the public catalogue and the eight Apprentice Light
teaching lists. Flight, resting lights and marked targets persist in current
saves. [Verification](../KNOWN_ISSUES.md#light-on-target--2026-11-03).

## Magic effect naming / semantic decisions — FINAL

Не создавать отдельный MagicEffect "Мягкая поступь".

Khajiit racial noise reduction должен использовать тот же общий эффект:

requiem_muffle
"Приглушение шагов"

Расовая часть при этом по-прежнему должна отключаться в тяжёлых сапогах.

Эффект, уменьшающий расход Fatigue на действия,
должен иметь явное название:

"Снижение расхода запаса сил на атаки и блок"

Orc racial magic defense:

Орочья кровь должна давать обычное
Magic Resistance 10%.

Не использовать для неё отдельный multiplicative layer снижения magic/elemental damage.

Breton armor casting penalty effect:

MagicEffect, ранее называвшийся "Боевая магия",
должен называться:

"Снижение штрафа брони к заклинаниям"

Название расовой особенности Breton
"Боевой маг"
можно сохранять.

Altmer weakness:

Использовать обычный vanilla эффект:

"Уязвимость к магии 15%"

Не создавать отдельный скрытый custom damage layer без необходимости.

## Spell amplification — IN DESIGN

Система усиления spell power обсуждается,
но не считать конкретную формулу окончательно утверждённой,
если она не описана в более новой документации.

При реализации будущей spell amplification обязательно проверить взаимодействие с:

- spell cost;
- perks;
- Intelligence;
- individual magic schools;
- NPC scaling;
- continuous/channelled spells.

Не вводить spell magnitude scaling от Intelligence:
это прямо запрещено текущим дизайном Intelligence.

## Continuous / maintained casting — IN PROGRESS

Поддержка заклинаний, которые необходимо поддерживать во время произнесения,
частично реализована. Work status: `TODO / NEEDS COMPLETION` (I9), подтверждён пользователем.
Нужно доделать и проверить player/NPC paths и совместимость casting systems.
См. [audit item I9](../DOCUMENTATION_STATUS.md#i9--continuous--quick-casting-частичная-реализация).

Также рассматривается совместимость с
Oblivion-Style Spell Casting / Quick Cast systems.

В будущем NPC AI должен уметь корректно использовать:

- continuous spells;
- quick casting;

если соответствующие системы активны.

Это направление ещё не считать полностью завершённым.

### Mage Armor VFX lifecycle recovery — IMPLEMENTED / runtime UNTESTED

2026-09-26: пользователь уточнил intermittent disappearance. Private ID
`requiem_mage_armor_actor_particles` отделён от MagicEffect IDs; существующий
визуал не перезапускается при update благодаря OpenMW ID deduplication,
а потерянный после engine cleanup/model rebuild повторно добавляется.
Локальный cache больше не является доказательством наличия VFX в движке.
Отсутствие активной брони снимает VFX; load/inactive и смена ранга очищают
private и старые engine-managed IDs. Изолированный тест моделирует reset,
но конкретный игровой trigger и устранение пользовательского сбоя пока `UNTESTED`.

## 2026-09-26 — Knock I–III / Стук I–III

- `DECIDED / IMPLEMENTED`: I = Novice, normal Tier I / empowered Tier II; II = Adept, normal Tier III / empowered Tier IV; III = Master, Tier V, empowerment disabled. Only three spell records, no empowered copies. Reuses `requiem.alteration.empowered_casting`; mastery cost remains ×0.45 through existing cost rules, no new casting gate.
- Latest user clarification supersedes the initial broad protected-target wording: **Key Only is the only security protection flag**. Script presence, quest involvement, an ordinary assigned key and numeric levels >100 do not independently prohibit opening. Future exceptions must use existing `specialLocks.keyOnlyRecordIds` / `keyOnlyKeyRecordIds`, shared with ordinary picking. No new exceptions were added.
- `security_rules.resolveLock` adapts Door/Container state to the existing `isKeyOnlyLock` / `lockTier` resolver. `knock.lua` only compares canonical tiers and calls `Lockable.unlock`; it never activates, inspects/disarms traps, modifies ownership/crime or invokes Security/tool/minigame code.
- Generic `targeted-direct` release in the existing controller pays/commits the normal transaction, emits existing spell noise and captures aim at actual release with an async rendering ray. Global effect execution returns one result; only OPEN routes through standard `SkillProgression.skillUsed(... Spellcast_Success)` for Alteration. TOO_STRONG/KEY_ONLY/invalid/unlocked produce no XP and no refund. There is no second native/OSSC cast.
- `TEST / NOT FINAL`: base costs 40/120/300; shared targeted range 1000 world units; preparation 0.30/0.35/0.45 seconds. Empowered cost uses the shared ×1.5 config constant also used by existing Conjuration and Mage Armor (their values unchanged). Quick Cast normal; Ready Magic uses the existing perk gate; III cannot charge an empowerment surcharge.
- LOAD custom inert effects borrow native Open artwork but have no magnitude/duration or native Open backend. Catalog/MWE/RU/EN show rank, normal/empowered tier ceilings and special-key restriction. Empowered Alteration description now includes Knock. Existing Alteration bootstrap grants all six spells, skill 100, +1000 Max Magicka/refill and 8 test perk points; no Conjuration/NPC fixtures restored.
- Checks passed with bundled LuaJIT: all five tiers × both modes × doors/containers; both explicit Key Only lists; ordinary scripted/keyed locks; >100 saturation; unchanged trap/owner/faction/stolen/crime sentinels; unlocked/invalid targets; actual LOAD registration/controller release/cost rules/API/transactions; async player→global→result, duplicate XP reply/load safety; existing noise pulse and no input double pulse; six-spell bootstrap; Mage Armor duration/VFX regression suites; 290 Lua files parse; RU/EN key uniqueness; `git diff --check`.
- Status: `IMPLEMENTED`, automated mocked checks passed; actual OpenMW aiming/animation/MWE, trapped activation, crime consequences, ordinary lockpicking and save/load remain `UNTESTED`. Do not mark this feature TESTED until an in-game check.
- Legacy numeric lock levels remain in existing Security transport/session validation/debug and native UI compatibility code, and in resolver thresholds. They were not reworked in this scoped task. Knock gameplay/UI only receive Tier I–V; no new numeric difficulty logic.
- Saves: existing IDs/schema unchanged; three new spells/effects and two scripts registered. No manual migration. Reload the game/data to register LOAD content and run the existing test bootstrap. Existing saves need in-game verification.

## 2026-09-26 — Knock presentation follow-up

- User requested visible magic and the bound-weapon casting animation. `DECIDED / IMPLEMENTED`: all three Knock profiles now use existing `boundWeapon` / `eqcastr` instead of `default` / `quickbuff`; Quick/Ready availability and release/payment remain unchanged.
- Explicit profile `vfxEffectId = 'open'` supplies native Open hand particles/cast visual to shared `casting_vfx`, independent of custom marker presentation inheritance. No native Open effect is executed.
- Shared targeted release transmits rendering-ray hit position. Global executor spawns a non-looping Open hitStatic (castStatic fallback) at that point, including TOO_STRONG/KEY_ONLY impacts. No surface hit produces no world flash. Presentation failures cannot interrupt the gameplay reply or XP flow.
- No balance numbers, spell IDs, save schema or localization strings changed. Existing OpenMW assets only; no animation assets copied.
- Mocked Knock tests extended for profile selection, all three hand/cast visuals and surface impacts on successful/failed casts. Knock + Mage Armor duration/VFX suites passed. Actual in-game visibility and eqcastr appearance remain `UNTESTED`; next step: compare Ready/Quick in first/third person and verify visible lock impact.

## 2026-09-27 — Levitation concentration spell

- `DECIDED / IMPLEMENTED`, runtime `UNTESTED`: one `requiem_alt_levitation`, Alteration Adept, concentration only, empowerment disabled. No upfront payment, no fixed lifetime; hold Quick Cast or Ready-Magic Use, release stops immediately through the existing channel owner.
- Extended the existing Detect maintained-effect provider (`RequiemDetectChannel`) with declarative catalog channel profiles. The casting controller routes `channelInterface` generically, intercepts Use without native/OSSC fallback, mutually excludes Quick/Ready owners, and receives a provider-stop callback on depletion/interruption. Uses existing `RequiemChannelAnimation` and shared casting VFX, not a new flight/casting subsystem.
- Native `Actor.activeEffects:modify(..., 'levitate')` contribution exists only while active. Subtract only the owned contribution on release, depleted Magicka, selection change, inability to move (death/paralysis/knockdown), animation interruption, disabled casting, inactive/reset/load. Save data records the owned contribution so loading clears it rather than resuming an unheld channel; unrelated Levitate is preserved. Cleanup retries if effects are temporarily unavailable.
- TEST / NOT FINAL: base upkeep 2/s out of combat, 10/s in combat; OOC→combat grace 3 s. `RequiemThreat.isInCombat() or isEngineCombat()` is authoritative (SEARCHING/COMBAT and engine combat, not a new nearby-enemy heuristic). Starting already in combat receives no fresh grace; exit returns to OOC immediately. Frames crossing the grace boundary split at that boundary.
- Actual gross drain: `(2 * oocSeconds + 10 * combatSeconds) * mastery * Intelligence * armor * BattleMage * otherExplicitModifiers`, via existing `magic_cost_rules.getCostBreakdown(...).finalCostRaw` exposed as `getChannelCost`. No one-shot minimum/rounding per frame. Adept mastery is the existing ×0.45, not a new acquisition gate. Existing natural regeneration remains independent; UI rates are upkeep before regeneration.
- TEST / NOT FINAL speed: `0.60 + 0.40 * clamp((baseAlteration - 25) / 75, 0, 1)`, preserving fractional skill. At 25/50/75/100: 60/73.33/86.67/100% of ordinary Requiem land RUN without Sprint/Dodge. This explicit spell rule is not global Alteration scaling.
- Existing movement Speed adapter inverts native Levitate speed for that target; no position/velocity flight implementation and no new directional controls. Sprint/Dodge do not increase this channel's speed. Native flight/camera/collision/overencumbrance behavior remains engine-owned. Native formula reference: [OpenMW NPC getMaxSpeed](https://github.com/OpenMW/openmw/blob/master/apps/openmw/mwclass/npc.cpp). The non-negative Speed floor can constrain the target under unusual external Levitate/GMST combinations; default single-source flight needs game verification.
- LOAD creates only an inert selector effect/spell with no magnitude/duration display. RU/EN/MWE show Adept, concentration/hold, no empowerment, dynamic gross upkeep, grace and speed. Spell list uses concentration rather than a misleading zero one-shot price. Bootstrap catalog enumeration now grants seven Alteration spells, preserving skill 100, +1000 maximum Magicka/refill and 8 perk points; old Conjuration/NPC fixtures remain disabled.
- XP: inspected Detect/Reflect/Telekinesis maintained paths; they do not award channel XP. Preserved this model: no per-frame/per-second/start reward added. Noise emits once at concentration start through the existing pulse; no repeated cast events.
- Scope: no potion/ingredient/scroll records, Rising Force, vanilla Levitate spell records or global effect settings changed. Alchemical Levitation remains an open design question; scrolls remain for their separate system pass.
- Checks: `tools/test_levitation.lua` mocked skill/FPS/grace, actual provider cleanup/save/ownership, actual Quick/Ready routing + Use interception + controller reset, actual movement adapter formula and LOAD/MWE modifier. Existing `test_knock.lua` covers seven-spell bootstrap and real cost API (2/10 → 0.9/4.5 with only mastery). Knock and Mage Armor duration/VFX suites passed; 292 Lua files parsed, RU/EN keys unique, diff whitespace clean. No game test performed; do not label TESTED.

## 2026-09-27 — Flight Animated 0.71 compatibility

- `IMPLEMENTED / runtime UNTESTED`. Inspected user-supplied Flight Animated for OpenMW 0.71 (taitechnic), `scripts/Flight/player.lua`, SHA256 `04ea1b78291fa6cd5a30fd83b7409141b003a1ebb691464ae58d2bccfb5957e5`. [Mod page](https://www.nexusmods.com/morrowind/mods/54500). Source/assets remain external and unmodified.
- Two confirmed code interactions: Flight recognizes native Levitate magnitude (already supplied by Requiem), but the Requiem held upper-body pose conflicts with its flight presentation; Flight's `switchVFX` calls `removeAllVfx`, clearing other effects including casting hands.
- New small GLOBAL probe checks `actor:hasScript('scripts/Flight/player.lua')`, then replies to the existing channel animation script. Installed assets/stale settings alone do not activate integration. Profile `levitation` delegates pose ownership only with attached Flight, enabled `animations`, supported non-beast race, available `idleflight`, and non-first-person camera.
- Shared animation controller keeps logical channel active in `external-flight` phase without imposing/reasserting its hold pose. First-person/disabled-mod/beast/no-assets fallback resumes Requiem windup/hold. Release from delegated phase skips our release overlay; never cancels Flight-owned groups. Load resets and reprobes presence.
- Shared `casting_vfx.maintainHands` idempotently restores only the two owned hand VFX during active catalog concentration, recovering from Flight's broad cleanup without replaying castStatic or removing its rings. Existing Mage Armor recovery already handles its own VFX.
- No gameplay/balance/save-schema/localization changes; native magnitude carrier stays 1 and is not inflated to force Flight's >=100 animation variant. Flight's optional LuaHelper Jump/Sneak lift controls and ring settings remain owned by Flight; they are not replaced, retuned or newly implemented by Requiem. Native concentration release/payment/cleanup remains unchanged.
- Read-only check of local openmw.cfg/settings.cfg confirmed Flight.omwscripts enabled, bundle data path present, additional animations / player movement ignores animation / smooth animation transitions enabled. No configuration edits or third-party installation performed.
- Mocked tests: `test_flight_animated_compat.lua` checks actual animation ownership/camera/settings/race/assets/load/release, attached-script global probe, hand VFX recovery/deduplication and ring preservation. Levitation, Knock and Mage Armor duration/VFX suites pass. Game transition/appearance remains UNTESTED.

## 2026-09-27 — Levitation sound and intermittent Flight report

- `IMPLEMENTED / game UNTESTED`: the user reports intermittent presentation and missing audio. Inspected latest `openmw.log` (13:56:54–13:57:49): Flight and Requiem scripts loaded, no Lua exception, but no Levitation/channel diagnostic events. Requiem master debug gate suppresses those events; log does not establish the intermittent failure's cause. Missing Flight localization / animation bone warnings are not proof of that cause.
- Confirmed code defect: catalog concentration had VFX/noise but no audible sound call. Declarative `channel.audio` now plays `alteration cast` once as a loop, volume 0.55, pitch 1.0, and owns it through the existing maintained provider. All normal stop paths (release/depletion/interruption/replace/load/inactive) stop it. No per-frame replay, native cast or additional spell-noise pulse. Sound API errors are isolated and debug logged.
- Flight presence is refreshed on every compatible cast; retain cached presence while awaiting the reply, reset on load/init. An initial negative probe no longer determines compatibility for the entire session. This is defensive hardening, not a confirmed explanation of the reported intermittency. Presence replies and audio start results use existing debug logging.
- Tests: Levitation provider audio ownership/each exit/replacement/no frame replay/audio failure; Flight initial negative → later positive and repeated casts/cached delegation passed with mocked OpenMW APIs. Runtime rendering/audio/intermittency still UNTESTED. Next reproduction should enable Settings → Requiem → Отладочные логи Requiem, and distinguish failed flight from absent flight animation/particles.
- No gameplay balance, localization, save schema, potion/ingredient/scroll or third-party bundle changes.

## 2026-09-27 — Levitation preparation and moving-cast animation

- Latest user instruction supersedes the preceding sustained-audio decision: **preparation sound only; silent concentration**. Removed channel.audio and provider-owned looping audio. Existing controller preparedWindupAudio supplies the preparation cue and stops it on activation/cancellation.
- `IMPLEMENTED / runtime UNTESTED`: channel profiles can now use existing `prepareTime`, with optional `preparationAnimationProfile`. Levitation TEST value = 0.5 s, preparation profile = default (timed quickbuff); active profile remains levitation. Shared Quick/Ready controller holds one pending preparation, blocks a second owner, then starts the maintained provider only after elapsed preparation time. Native Levitate, upkeep and start-noise begin at activation, not at button-down. Empowerment remains disabled.
- Early release, selection change, inability to move, preparation animation interruption, reset/load/inactive and disabling casting cancel pending preparation/audio/VFX without applying Levitate. Once active, existing release/depletion/interrupt cleanup remains in charge. No native/OSSC second cast. Legacy unprofiled channels retain their existing immediate behavior.
- Moving-cast diagnosis from Flight 0.71 source: its native-effect poll runs every 0.1 s; a land locomotion animation already started before that poll need not receive a fresh animation event. Compatibility now re-dispatches a still-active walk/run group once through AnimationController after 0.15 s of delegated pose. Flight's registered handler selects the replacement; Requiem does not copy its maps or implement flight animation/physics. Idle/already-flying groups are not replayed. Camera transitions re-arm the one-shot refresh. `channelAnimation.flightAnimatedRefreshSeconds=0.15` is a compatibility timing constant, not balance.
- Mocked tests pass for Quick/Ready 0.5 s preparation, no premature effect, early release/selection/death/animation cancellation, no sustain audio, existing owner/depletion cleanup, and moving walk/run re-dispatch once after modeled Flight poll. Actual animation while moving is still UNTESTED; this addresses a code-level missed-event path, not a visually confirmed fix.
- No changes to upkeep 2/10, grace 3 s, speed scaling, potions/ingredients/scrolls, RU/EN text, save format, or third-party mod files. Restart OpenMW for Lua changes; test stationary and moving Quick/Ready casts, release before/after preparation, and first↔third person.

- Follow-up verification: prepared channel passes its completed-preparation state to the existing animation controller; first-person/mod fallback enters hold directly, including camera transitions, without a second windup. Levitation/Flight, Knock and Mage Armor mocked regressions passed; all 294 Lua files parse and `git diff --check` passes. Runtime remains UNTESTED.

## 2026-09-27 — Levitation log review, LowerBody correction, compact tooltip

- Inspected latest `openmw.log`: session 14:18:02–14:18:30 has attached Flight probe but **no Levitation START/COMBAT_ENTER/COMBAT_DRAIN/STOP events**. Old `_openmw.log` dates to August 27. Therefore the user's prior combat-use episode cannot be verified from retained logs; do not mark combat upkeep TESTED. Existing mocked provider tests again verify base 2/s → 10/s after 3s grace, shared modifiers and FPS independence. No drain/balance changes.
- User confirms moving-cast animation is still wrong (`KNOWN ISSUE`). Found a concrete defect in our one-shot re-dispatch: getActiveGroup(self, 0) was copied from Flight's source, but installed OpenMW API documents BONE_GROUP.LowerBody=1. Changed our query to the named enum, added skipped-query diagnostics. Test now uses real enum values and rejects zero; it previously ignored the argument and missed this defect. External Flight script remains unmodified; its own zero-index queries may still be a compatibility limitation. Actual resolution remains UNTESTED.
- Latest screenshot `screenshot001.png` (Sep 27 14:18) confirms tooltip horizontal overflow: custom long text rows have no wrap. RU/EN Levitation description and mechanics now each have three explicit short lines (at most 65 characters), avoiding a new UI subsystem or reliance on unsupported wrapping properties. Retain hold, concentration/no empowerment, higher combat upkeep, skill scaling, current speed and grace. Existing school/rank/upkeep rows unchanged. Game sizing after fix UNTESTED.
- Files: channel_animation_player.lua, test_flight_animated_compat.lua, l10n/Requiem/{ru,en}.yaml, current/changelog/design/handoff docs. Levitation and Flight mocked suites passed; localized line lengths/key uniqueness checked. No potions/scrolls, save schema, gameplay balance or third-party file changes.
- Next: restart OpenMW; cast while walking/running and inspect lower-body animation; check tooltip. Reproduce OOC→combat while holding >3s with debug enabled and inspect the log before starting another game session (which replaces openmw.log).

## 2026-09-27 — Combat runtime evidence / Flight movement priority

- Latest user log now contains real casts. 14:28:03.410 COMBAT_ENTER, 14:28:06.406 COMBAT_DRAIN=10.000/s, 14:28:06.709 COMBAT_EXIT=2.000/s. 14:28:09.930 and later casts start combat=true, drain=10.000/s. Runtime log confirms rate selection, approximately 3s grace and return to OOC; it did not previously record accumulated deductions. Threat flickered around initial contact, explaining short expensive windows; no combat detector/grace changes made.
- Added STOP spent=... grossUpkeep=true, accumulating the provider's actual deductions, including partial final depletion. This excludes regeneration and other consumers; no per-frame logging and existing debug gate retained. Mocked checks verify 20.000 total across OOC/grace/combat and 0.100 on depletion, resetting each cast.
- User still sees walking legs. Logs show repeated REFRESH group=walkforward ok=true: the dispatch succeeds. Found omitted animation priority (API defaults to Default=0 vs Movement=5), and replay had only one extra loop. Replay now uses named Movement priority and preserves the source loop count. Only when a handler marks options.skip=true after replacement does our adapter cancel the old ground loop. Log now includes source/intercepted/active instead of presenting pcall success as animation success. No copied animation map, scripted priority or foreign flight-group cancellation.
- Tests: mocked engine priority arbitration plus actual switchAnimation and maps loaded read-only from supplied Flight 0.71 via optional REQUIEM_FLIGHT_SOURCE; reproduces old successful-but-hidden Default-priority dispatch, new dispatch selects flywalkforward. Levitation/provider accounting tests passed; 294 Lua files parse and diff check clean. In-game animation fix remains UNTESTED; log-observed combat rate transition is verified, not a blanket TESTED claim for Levitation.
- No balance/config/records/save format/third-party/potion/scroll changes. Next: restart and repeat moving cast, inspect intercepted=true and active=fly... (or mod-selected replacement), then STOP spent for a held combat cast. No need to enable extra logging: supplied session already has debug traces.

## 2026-09-27 — User acceptance: Levitation follow-up

- User explicitly confirmed “все ок” after the movement-priority correction and combat-log verification. Status: TESTED / user-confirmed for the reported flight-animation issue; current follow-up accepted, no remaining blocker reported.
- Combat rate transitions were independently observed in the preceding runtime log (2/s OOC, 10/s combat, approximately 3s grace). User acceptance does not imply every original manual test case was executed; full save/load, all race/mod configurations and resource edge cases retain their prior verification status.
- No code, balance, configuration or save changes in this acceptance update.

## 2026-09-27 — Water Breathing / Водное дыхание

2026-10-17 extension: Water Spear uses this same native utility provider through
the authenticated paid Weapon Casting source. Item-specific0.6s preparation and
300 reserve/2 charge per second do not alter ordinary spell or scroll casting.
Release/load removes only its +1 native contribution. Focused models TESTED;
native gameplay/UI UNTESTED. [Item design](ITEMS.md#two-turn-undead-blades-and-held-water-spear--2026-10-17).

- DECIDED / IMPLEMENTED, game UNTESTED: one Apprentice Alteration catalog spell `requiem_alt_water_breathing`. Native `waterbreathing` modifier is owned only during concentration; no custom oxygen/breath/drowning logic, no fixed duration, no separate perk. Reuses existing school/rank/mastery and cost metadata; no new rank gate replaces existing project rules.
- TEST / NOT FINAL profile: prepareTime=2.0 s, upkeepPerSecond=3, requireSpellStance=true, quickCast.enabled=false, empowered.enabled=false. Existing casting controller preparation → RequiemDetectChannel provider → RequiemChannelAnimation; timed default pose, preparation-only sound, held pose without second windup/native/OSSC cast. No reservation/startup/refund or Magicka drain during preparation.
- Shared provider supports flat upkeep as an alternative to combat upkeep; this branch does not query combat state. Gross deduction = getChannelCost(spell,3)*dt = 3*mastery*Intelligence*armor*BattleMage*other explicit cost modifiers*dt, without per-frame rounding/minimum. Matching Apprentice mastery alone yields 1.35/s (×0.45). Regeneration remains independent.
- Quick opt-out checked before channel routing in Requiem; native OSSC action gets a selective action filter for opted-out profiles. Ready casting and provider require Spell stance; switching to weapon cancels pending/active channel. Existing single-owner and stop callbacks preserve exclusivity. Early release, selection/death/animation interruption/reset/inactive/load/depletion clean up. Remove only owned +1 waterbreathing, preserving racial/item/other sources.
- Noise emits once on successful activation. Existing maintained channels award no XP; preserve that policy rather than add per-frame/start XP. PREPARE_START and cancellation diagnostics plus START/STOP/spent use existing debug gate; no per-tick log spam.
- LOAD concentration registration reused unchanged: inert no-duration selector, not native timed buff. MWE flat-upkeep preview shows Apprentice, preparation, no Quick/Empowered, free preparation and hands occupied. Short RU/EN multiline description. Existing catalog bootstrap now grants eight Alteration spells, skill100, +1000 Max Magicka/refill, current8 test perk points; no Conjuration/NPC fixtures restored.
- Tests passed: actual provider/controller mocked preparation/release/stance/death/selection/animation/zero/load/inactive; external native effect preservation; FPS-independent 3/s without combat API calls; Requiem/OSSC Quick rejection; real cost API Apprentice1.35/s; LOAD/MWE and eight-spell bootstrap. Levitation/Flight (including actual external handler), Knock and Mage Armor regressions pass; 294 Lua files parse; diff check passes. Underwater air/drowning and real UI/input remain UNTESTED.
- Scope: no potions, ingredients, scrolls, enchanted items, vanilla effects or oxygen UI altered. No save schema migration; restart for new LOAD spell. Native provider save cleanup already records effectId/applied contribution.

## 2026-09-27 — Continuous preparation-to-channel presentation

- User reported a second cast-like stage and two sounds. Runtime log confirms timed quickbuff reaches ready at 15:24:49.453, then old handoff stops VFX/animation and restarts quickbuff HOLD at 15:24:49.454. This is a presentation restart, not a second native spell.
- IMPLEMENTED / runtime UNTESTED: successful preparation now stops only preparation audio and transfers existing pose/particles to the provider. Same-profile animation start adopts current timed windup/hold; no cancel/replay. Provider adopts/reasserts only hand VFX without another castStatic. Failed activation and early cancellation still clear all presentation; different-profile Levitation keeps its Flight delegation.
- Concentration preparation explicitly uses one-shot school audio (no repeated loop during 2s). Other prepared spells retain prior audio behavior. No new sustain or activation sound. Exact cause of both perceived sounds was not separately acoustically measured; the confirmed presentation restart and looping preparation cue are both removed.
- Tests: actual controller keeps preparation presentation on activation; actual animation same-profile adoption makes no play/cancel calls; VFX adoption does not replay castStatic; actual audio options loop=false for concentration, unchanged default for other spells. Water Breathing/Levitation/Flight/Knock suites pass, 294 Lua files parse, diff clean. In-game sound/continuity still UNTESTED.
- No timing/upkeep/balance/save/record changes. Restart and compare one uninterrupted2s preparation → silent sustain; early release/failed activation still cancel safely.

## 2026-09-27 — Water Breathing presentation accepted

- User confirmed “ок давай считать что все хорошо” after the preparation-to-channel continuity and one-shot preparation sound fix. Current follow-up accepted; presentation transition/audio marked TESTED / user-confirmed.
- This confirmation does not establish completion of every underwater, save/load, race/source or resource edge-case test in the original manual matrix. Those retain their prior verification status.
- Documentation-only update; no code, balance, configuration or save changes. No remaining blocker reported for this follow-up.

## 2026-09-27 — Water Walking / Хождение по воде

- DECIDED / IMPLEMENTED, runtime UNTESTED: one `requiem_alt_water_walking`, Apprentice Alteration concentration. Native owned +1 `waterwalking`, only while held. No duration, special preparation, custom surface/physics, teleport or separate perk. Reuses existing school/rank/mastery metadata and existing framework rules.
- Profile: default channel animation, Spell stance required, Quick and Empowered disabled. No prepareTime override: existing immediate channel start applies effect, ordinary0.34s channel windup continues into hold. Immediate profiled channel plays existing school start audio once (no sustain loop); owner-stop callback clears preparation/start audio. No native/OSSC second cast. Existing Water Breathing/Levitation preparation unchanged.
- TEST / NOT FINAL: outOfCombatDrainPerSecond=1, combatDrainPerSecond=5, combatGraceSeconds=0. Existing RequiemThreat.isInCombat() or isEngineCombat() determines combat, identical to Levitation; no independent detector. Switching is immediate on current update. Shared upkeepWindow reports COMBAT_DRAIN for zero-grace entry (numerical allocation already immediate); no new grace behavior for Levitation.
- Gross cost = (1*oocSeconds + 5*combatSeconds) * matching mastery * Intelligence * armor * BattleMage * other explicit modifiers, via getChannelCost/raw cost. No per-frame rounding/minimum; Apprentice mastery alone gives0.45/2.25 per second. Regen remains independent. START/transition/STOP spent logging reused, no per-tick spam.
- Shared controller/provider guards reject both Quick paths and non-Spell stance, stop on weapon/selection/death/animation interruption/release/depletion/reset/inactive/load and enforce one owner. Only owned native contribution removed; item/racial/other sources preserved. Movement and camera input remain unchanged; engine handles sinking/swimming after release. No per-frame or new channel XP; one noise event at activation.
- RU/EN short multiline tooltip shows Apprentice, concentration, no Quick/Empowered, hands occupied and dynamic OOC/combat rates. Profile mechanicsKey avoids Levitation speed/grace wording; native fixed duration hidden. Existing LOAD concentration registration and bootstrap reused: now nine Alteration spells,100skill,+1000maxMagicka/refill,current8testperkpoints; no legacy fixtures.
- Tests passed: real controller/provider under mocked APIs, immediate start, FPS-independent1/5 and zero grace, active-combat start, all cleanup paths, other-source preservation, Quick/OSSC opt-out and ownership, LOAD/MWE, actual cost API0.45/2.25, nine-spell bootstrap; Levitation/Water Breathing/Flight/Knock/Mage Armor regressions,294Lua syntax,diff. Real movement/surface/swimming and UI/audio remain UNTESTED.
- No potions/ingredients/scrolls/enchantments/vanilla NPC spells or third-party changes. No save format migration; restart OpenMW for new LOAD record. Manual next: walking/back/strafe/camera, cast while swimming, release above water, combat transition, depleted Magicka and weapon switch.

## 2026-09-27 — Water Walking preparation / swimming restriction

- Latest user instruction supersedes immediate activation: effect must wait until preparation animation finishes; spell must not work underwater. IMPLEMENTED / runtime UNTESTED.
- Profile prepareWithChannelWindup=true resolves duration from shared channelAnimation.windupSeconds (currently0.34s), not a separate2s delay. waitForPreparedAnimation=true additionally gates activation on existing animation.isPrepared/hold; elapsed time alone is insufficient. Missing/interrupted animation cannot activate it. Preparation is free, early release cancels; existing pose/VFX handoff preserved.
- Native Actor.isSwimming provides environment restriction via channel.forbidSwimming=true. This intentionally rejects both submerged swimming and surface swimming, while surface walking remains allowed. Shared provider canStart is checked before preparation and during it, again before native effect application, and throughout upkeep. Entering swimming cancels the owned effect; unrelated native sources remain untouched. No water-height/oxygen/physics heuristics added.
- RU/EN rejection message and tooltip explicitly explain swimming/underwater restriction. No upkeep/grace/rank/empowerment/Quick changes.
- Mocked tests cover delayed animation-ready after timer, no effect/cost before ready, early release, underwater/direct-route rejection, immersion during preparation/active, preservation of other sources. Full channel/Knock suites pass,294Lua syntax/diff pass. Engine shoreline/submersion behavior still requires real game verification.

## 2026-09-27 — Surface swimming allowed; submersion approximation

- Latest user clarification supersedes the broad swimming ban. Surface swimming is allowed; deeper submersion is denied at preparation/start/upkeep. User asked to use breath-holding state. Inspected installed0.51 Lua docs: no breath timer/isSubmerged binding; isSwimming alone cannot distinguish these states.
- Engine source research: drowning uses World::isSubmerged independent of Water Breathing, then separately checks the breathing effect. isSubmerged tests feetZ +2*physicsRenderingHalfExtents.z/fSwimHeightScale < waterLevel. Lua also lacks those exact physics rendering extents. Camera tracking varies by view; pathfinding bounds can be a default exterior size, so neither is an exact substitute.
- IMPLEMENTED / runtime UNTESTED fallback: channel.forbidSubmerged replaces forbidSwimming. In wet cells with native swimming state, use actor:getBoundingBox().halfSize.z*2 as approximate height and existing fSwimHeightScale in the engine-style threshold. This is NOT the native breath flag and NOT guaranteed to match the oxygen bar boundary: render bounds can depend on model/pose/equipment. No camera or breathing-effect dependency, no breath timer/physics changes. Invalid bounds deny with localized retry message rather than label unknown state as submerged.
- RU/EN tooltip and rejection now permit surface swimming and prohibit underwater use. Preparation, upkeep and cleanup unchanged. Tests verify surface allowance, deeper immersion stop, another Water Breathing source not bypassing restriction, dry cell, boundary/scaled geometry; existing channel suites,294Lua parse,diff pass. Exact engine boundary and swimming-to-surface behavior need in-game validation.
- Sources: https://raw.githubusercontent.com/OpenMW/openmw/master/apps/openmw/mwmechanics/actors.cpp (updateDrowning); https://raw.githubusercontent.com/OpenMW/openmw/master/apps/openmw/mwworld/worldimp.cpp (isSubmerged/isSwimming/getPathfindingAgentBounds); https://raw.githubusercontent.com/OpenMW/openmw/master/apps/openmw/mwlua/objectbindings.cpp (getBoundingBox). Upstream implementation inspected as reference, not claimed to be an exact revision match for installed build.

## 2026-09-27 — Permissive Water Walking depth limit

- DECIDED / IMPLEMENTED, runtime UNTESTED: user reports surface swimming still rejected and explicitly allows shallow underwater casting. This supersedes strict submersion/breath-boundary rules above.
- Replace pose-dependent bounding-height approximation with max(0, cell.waterLevel - actor.position.z). Allow depth <= channel.maxWaterDepth=256 world units (feet/origin depth, TEST / NOT FINAL); block deeper water. No swimming, camera, bounding-box, oxygen or Water Breathing dependency. This intentionally tolerates a small native rise near the surface, while denying activation from deep water.
- Existing canStart guards cover preparation, activation and upkeep. Missing water data in a wet cell rejects safely; dry cells remain allowed. Initial preparation rejection logs depth/limit under the debug gate; no per-frame logging. Active depth exit removes only the owned effect with reason=water-depth.
- Preparation still waits for shared windup and animation readiness. Upkeep1/5, combat grace0, ranks, ownership and Quick/Empowered restrictions unchanged. RU/EN messages and mechanics text now explain shallow allowance.
- Checks passed: real controller/provider with mocked OpenMW APIs, surface120/shallow200/exact256 allowance, deeper-than-limit rejection, deep entry during preparation/upkeep, invalid water data, source preservation; channel/Knock/Flight regressions,294Lua syntax and diff check. No real game test performed. No potion/scroll/item/physics or save-format changes.
- Next: restart OpenMW; try surface swimming and a shallow dive, then a deep dive. Confirm preparation completes before support, deep cast rejects, release sinks normally. If surface still rejects, inspect PREPARE_REJECT depth/limit and calibrate the single developer-config threshold.

## 2026-09-27 — Slowfall and one-charge Jump

- DECIDED / IMPLEMENTED, runtime UNTESTED: Slowfall Novice concentration (Quick yes, Empowered no); Jump Apprentice one-shot charge (Quick/Empowered yes, existing Alteration perk). Shared catalog/ranks/costs/casting/animations/MWE/noise/XP; no parallel channel system or flight physics.
- TEST config: Slowfall native magnitude10, flat2Magicka/s; Jump cost30, preparation.30s, lifetime15s, height multiplier1.5..2.5 linearly across baseAlteration 25..100, clamped. Empowered increases bonus above1 by1.5: max3.25 height; shared Magicka1.5x. Native jump magnitude calculated by inverting the existing engine impulse formula; no movement input/position/velocity writes or hidden protection.
- Jump has one replaceable charge, consumed by native Acrobatics_Jump notification, not a button edge/fall event. Paused menus do not expire it; death/load/inactive clear it. Native owned Jump modifier is excluded from Requiem fall-safe distance, and removed without touching foreign effects. Noise/XP once on cast; no extra XP on jump. Slowfall follows existing channels' no-XP policy and source-safe cleanup.
- Fall resolver keeps ordinary height-based damage. Only observed airborne Slowfall descent over.10s caps stored effective drop to v²/(2g), with native gravity conversion in config. No ground-contact sample/no automatic effect immunity; fast descent can still hurt and early release accumulates new drop. This is average Z/time telemetry, not an exposed physics velocity; late activation remains conservative.
- Existing starter now grants11Alteration spells;100skill,+1000maxMagicka/refill,8perkpoints unchanged; no old fixtures. RU/EN tooltips explain Quick/Empowered, charge timeout/height and concentration upkeep without false vanilla duration.
- Automated checks passed: new charge/fall/pair mock suite, actual Quick channel/cost/LOAD/MWE/noise/bootstrap coverage and previous channel/Knock/Flight/Mage Armor regressions;297Lua parse, RU/EN YAML parse and diff check. Native flight/jump/landing and presentation still require game tests. No potions/scrolls/items/ingredients/NPC spell lists changed. Restart for new records/script; pending charge clears on load, no save migration command.
- Full formulas, changed files, engine references, known limits and manual matrix: [CHAT_HANDOFF_JUMP_SLOWFALL.md](../CHAT_HANDOFF_JUMP_SLOWFALL.md).

## 2026-09-27 — Feather / Burden mobility magic

- DECIDED / IMPLEMENTED; runtime UNTESTED. Two Apprentice Alteration one-shot spells, Quick/Empowered through existing prepared targeted-direct pipeline. Feather self-targets; Burden aims at actors. No second native/OSSC cast, no channel/upkeep, no extra perk or empowered spell record.
- Separate Mobility Load resolver: max(0,EAW*(1-FeatherReduction)+BurdenAmount). Original EAW, raw physical mass, charge/Impact Resistance, magic armor cost, AR and carry systems unchanged. Existing movement/swim/Fatigue caps consume Load; sheet reports EAW and Load separately.
- TEST config: Feather60s, EAW−40/60%, jump HEIGHT×1.20/1.35, residual fall×.70/.50, base cost25; Burden20s, load+40/60, jump HEIGHT×.75/.55, no extra fall damage, base cost30. Both preparation.30s, shared empowered Magicka×1.5. Native timed custom payloads index0/1 in one record each; strongest/equal-refresh/weaker-preserve policy, native expiry/dispel/save.
- Existing Jump owner combines charge and mobility height multipliers once, including signed suppression; existing Slowfall landing calculation precedes Feather residual reduction. NPC adapter reused; creatures retain native baseline and receive only mobility-induced changes. Starter now13Alteration spells; all current skills/Magicka/iron/perk fixtures retained.
- Automated actual runtime/mock tests cover formula/stacking/native payload confirmation, NPC/creature movement, Jump/fall/Slowfall, mass/IR/charge invariants, actual magic-cost EAW60 invariant,13spell LOAD/bootstrap, noise/XP/MWE. No game test performed. No potions/scrolls/items/ingredients/NPC lists changed.
- 2026-10-14 MR fix IMPLEMENTED: `mobility_load.strength` scales Burden by current aggregate MR minus Weakness; both load and jump use that result. Native durations and absorption remain, raw source strength still owns replacement. MR50 turns normal load+40 into+20 and jump×.75 into×.875. Feather is unaffected. Focused models TESTED; full in-game Burden/scroll, hostility, expiry/dispel and current-load checks remain pending. The native active-effect display still contains the original unscaled magnitude; gameplay and Mobility Load use the resisted value.
- Full changed files, formulas, tests, save notes and manual matrix: [Feather/Burden CHAT HANDOFF](../CHAT_HANDOFF_FEATHER_BURDEN.md). No new commit; base3c597cd, preserve pre-existing dirty work.

## 2026-09-27 — Burden aimed animation and travelling projectile

Historical transport notes: first-person torso/actor aim and missing owned Ward
interception are superseded by the2026-10-17 section above. Existing payload,
ordinary damage/resistance and cost rules remain unless explicitly stated there.

- User follow-up supersedes instant targeted-ray application for Burden. IMPLEMENTED / new delivery runtime UNTESTED. Old logs verify normal40/~20s applications and explain INVALID_TARGET on scenery; that incorrectly shared Knock's door/container hint.
- Burden now uses Knock's boundWeapon animation profile, same.30s preparation. Shared targeted-direct executor supports delivery='projectile'. Installed SFP owns real flight/collision and native-speed visuals; aim ray only selects crosshair convergence, origin is caster torso. No required target at release; wall/miss/expiry silently completes. No second native/OSSC animation/cast.
- SFP launches one hidden inert visual carrier, never the public normal+empowered payload record. Tracked impact invokes existing mobility executor exactly once with correct empowerment, followed by native-confirmed XP. Existing payment/noise once; duplicate SFP cast sound/VFX disabled, SFP owns impact. Feather/Knock unchanged; starter remains13public spells.
- Config TEST transport: aim10000units,lifetime8s,spawnOffset0,torsoHeightRatio.70,fallback96units,completionGrace1s; speed comes from SFP native/effect defaults. No balance/cost/duration/magnitude change, external SFP files untouched.
- Tests: actual client/global delivery with mocked SFP covers flight-before-effect, normal/empowered, moving victim, aim convergence, camera obstruction, walls/misses, duplicate/foreign events, pause/expiry/load, one cost/noise/XP/presentation; LOAD carrier/bootstrap/Knock/Feather and mobility/Jump/channel regressions pass. Game visuals still UNTESTED. Restart for LOAD carrier, no save migration; in-flight associations clear on load.
- Known limits: SFP required and its swimming gate retained; external launch failure reports a clear error but existing prepaid cost is not refunded. Prior custom Burden resistance limitation unchanged. Full files/test evidence/manual matrix: [CHAT HANDOFF](../CHAT_HANDOFF_BURDEN_PROJECTILE.md).

## 2026-09-27 — Burden projectile speed ×1.5

- DECIDED / IMPLEMENTED by user request; runtime UNTESTED. Burden profile now has `projectileSpeedMultiplier=1.5` (TEST / NOT FINAL), shared by normal/empowered casts. LOAD carrier registration multiplies the visual template's speed by this per-spell value; omitted multiplier defaults to1. SFP retains native GMST and race-normalisation handling, so result is1.5×previous automatic speed. No global effect or external SFP changes.
- Changed code: balance_config.lua, content.lua. Cost/magnitude/duration/preparation/lifetime unchanged. Fixed8s lifetime therefore permits a longer maximum travel distance. Restart OpenMW for LOAD record refresh; no save migration.
- Existing LOAD/Knock/bootstrap regression and303Lua syntax checks passed; diff check passed. No new game test. No new known issue; next step is compare normal/empowered bolt speed in game.

## 2026-09-27 — Burden actor-oriented projectile launch

- DECIDED / IMPLEMENTED; game UNTESTED. Latest user instruction supersedes crosshair convergence: projectile direction is actor rotation × local forward (0,1,0), including pitch/yaw, sampled at release. Free third-person camera orbit no longer changes firing direction. No aim ray or asynchronous aim delay for projectile delivery; Knock's direct targeting remains unchanged.
- Native OpenMW launchMagicBolt uses actor pitch/yaw and torso height, not a hand bone. Shared projectile originHeightRatio changes .70→.75 (native TorsoHeight); Lua render bounding height approximates engine physics rendering extents, so exact native origin parity is not claimed. Fallback96 and offset0 retained; obsolete aimRange10000 removed. Burden speed multiplier1.5, preparation, payment, collision ownership and single animation remain unchanged.
- Code: targeted_spells_player.lua, balance_config.lua; tests: test_projectile_delivery.lua. Mock client/global delivery tests cover actor direction with vertical component, opposite camera direction, no projectile aim ray, origin height, normal/empowered impact and existing ownership/resource guards. Knock/LOAD/bootstrap regression and303Lua parse checks pass. No in-game test or new TESTED status.
- No new commit (base3c597cd), no save migration. Restart OpenMW; test first/third person, camera facing character, and upward/downward shots. Existing SFP/custom resistance limits remain. No potion/scroll/external-mod changes.
- Sources: [native projectile manager](https://raw.githubusercontent.com/OpenMW/openmw/master/apps/openmw/mwworld/projectilemanager.cpp), [actor Lua rotation binding](https://raw.githubusercontent.com/OpenMW/openmw/master/apps/openmw/mwlua/objectbindings.cpp), [TorsoHeight](https://raw.githubusercontent.com/OpenMW/openmw/master/components/misc/constants.hpp).

## 2026-09-27 — Cumulative startup spell library

DECIDED / IMPLEMENTED, gameplay UNTESTED. Explicit user request supersedes earlier school-only startup restrictions: keep all implemented/developed spells in the canonical startup grant permanently across changes of test focus. The current Alteration starter now grants all45 implemented spell_catalog entries plus11 earlier utility spells (four Detect, Mirror/Ward, random/aimed teleport, Telekinesis, Muffle, invisibility). Future implemented catalog entries join automatically; noncatalog spells belong in additionalSpellIds. Do not prune this library when switching schools. Internal carriers/markers, unfinished spells and ability selectors are excluded. Invisibility's existing record is registered when requested by this starter without enabling the old stealth fixture.

Existing stats, perk points, Magicka pool/refill and item setup are unchanged; no NPC/summon fixtures enabled. Grants skip known or unavailable records. No save migration; restart OpenMW and load/start game to run the existing player-added setup. No new commit, base3c597cd. Automated bootstrap/Knock regression verifies56 requested public entries, excludes carrier/unimplemented entry, preserves stats/refill;303Lua parse and diff checks pass. Real-game spellbook verification remains UNTESTED.

CHAT HANDOFF: Goal—retain all developed spells at startup. Files—alteration_test_starter_player.lua, balance_config.lua, content.lua, tools/test_knock.lua, CURRENT_WORK, CHANGELOG_DEV, DESIGN/MAGIC, DECISIONS. Config—11 additionalSpellIds, existing grantAllImplementedSpells now covers all schools; no balance changes. Save—no migration. Known issues—unavailable records skipped; mastery requirements unchanged. Open questions—none. Next—restart/load and verify the expanded spellbook, especially older utility spells.

## 2026-09-27 — Prepared animation routing and continuous READY hold

DECIDED / IMPLEMENTED; gameplay UNTESTED. Prepared Normal retains explicit OSSC visual profiles, Prepared Empowered now uses native `spellcast` target start/release/stop independently of mechanical range. One start→stop timeline freezes at READY with speed0, resumes on input release and gates one direct gameplay effect at the release key. Shared timeline is reused by existing player animation interface and NPC controller; Quick/channel paths stay unchanged. All26 currently implemented empowered-enabled spells migrate; Bound Weapon/Armor/Shield have no empowered permission and remain normal.

No preparation/cost/potency/perk/rank changes. Central visual settings: native READY lead0.10s, normal OSSC lead0.02s. Missing animation fails closed with refund. Cumulative56spell starter preserved. Source text keys read from original first-/third-person KF; assets untouched. Automated timeline/controller tests cover0.45/1.60s preparation,5s freeze, continuous release, one application, player/NPC cancel/refund; existing magic regression suites pass. Native visual pose/continuity and camera modes require actual gameplay testing.

Permanent architecture, exact source timing, limitations and manual matrix: [Casting animations](CASTING_ANIMATIONS.md). Per-spell audit: [Casting audit](CAST_ANIMATION_AUDIT.md). Recovery context: [CHAT HANDOFF](../CHAT_HANDOFF_CASTING_ANIMATIONS.md). No new commit; base3c597cd. No save migration; restart OpenMW.


## 2026-09-27 — Stability and Spell Armor

DECIDED / IMPLEMENTED; gameplay UNTESTED. Stability (Alteration50) applies ×1.50 timed Alteration duration and ×.75 channel upkeep only. Explicit catalog lifetime policy excludes Jump charge, Knock and unrelated timers. Mage Armor mastery/empowered stacking preserved; final native duration rounded to whole seconds; Feather/Burden keep potency.

Spell Armor (Alteration75, Improved Mage Armor dependency with graph link) contributes one live5% armored/15% unarmored elemental special-protection source only while Mage Armor is active. Shared mage_armor_state resolver now serves both specializations; EAW irrelevant. Existing multiplicative protection, Character Sheet and post-cap engine adapter reused. No AR/physical DR/resistance perk or Empowered Alterations change.

Automated tests pass: records, cost API, dynamic5/15/0, independent layers, ordinary resistance composition, graph requirements and casting/channel/mobility regressions;310Lua parse/RU-EN keys/diff check. Real gameplay/UI/damage tests remain pending. Bootstrap56spells/100Alteration/+1000Magicka/8points preserved; named perks selected manually. No save migration, restart required. Architecture and manual matrix: ALTERATION_PERKS.md. Handoff: CHAT_HANDOFF_ALTERATION_PERKS.md.


## 2026-09-27 — Transmute Muscles

DECIDED / IMPLEMENTED; gameplay UNTESTED. Apprentice timed self-buff, one public record, Quick + Prepared Normal + existing native empowered route. Normal +25MaxHealth/+30Carry/+10H2H; empowered+40/+50/+15;60s both,90s with shared Stability. Explicit independent pure sources; no Strength, mass, EAW or Mobility Load modification. Existing safe max-resource lifecycle/carry/H2H/UI resolvers reused. Equal refresh/stronger replacement, weaker ignored. One release noise and cast XP, no periodic effects.

TEST config cost40 before shared modifiers, prepare0.30s, all magnitudes/duration centralized. Native ActiveSpells owns save/expiry; alternate payload indices in same record, no empowered record. Bootstrap57spells,100Alteration,+1000Magicka/refill/8points retained.

Automated lifecycle/low-highSTR/health/carry/H2H/controller/noise/MWE/LOAD and existing related regressions pass;312Lua syntax/RU-EN/diff checks pass. Real gameplay damage/UI/mass checks pending. Restart required; no migration. Architecture: TRANSMUTE_MUSCLES.md; recovery: CHAT_HANDOFF_TRANSMUTE_MUSCLES.md.


## 2026-09-27 — Telekinesis without Lua Physics Engine

DECIDED / IMPLEMENTED; gameplay UNTESTED. Existing item bridge remains authoritative for LuaPhysics availability. After existing HOLD preparation and upkeep start, missing physics now triggers one global relocation of the original portable item in front of actor facing (not third-person orbit camera), then stops concentration. No auto-pickup, clone, custom flight physics or new cast system. LuaPhysics impulse branch unchanged.

Config telekinesis.fallbackPlacement TEST distance100,height60,wallClearance20,minimumDistance35. Player ray shortens placement before a wall or rejects insufficient clearance. Global handler validates portable target, world/cell, player type, range and destination reach; preserves original instance/rotation/ownership/count. Position is a reachable point at chest level, not ground-snapped: without physics the item can remain floating for normal pickup. Very large objects require manual placement testing.

Missing-interface replies carry cast sequence; stale/duplicate replies ignored. Item notification flag resets on release so subsequent casts work. Existing Magicka spent through detection is retained; no new upfront cost or continued drain after relocation. RU/EN description updated. Automated actual handler/bridge tests pass for one-shot/stale/wall/range/world/identity/repeat/physics behavior; syntax/diff checks pass. Real game placement pending. Restart required to register global script; no save migration. Recovery: CHAT_HANDOFF_TELEKINESIS_FALLBACK.md.

## Qualitative Empowered Cast — DECIDED (2026-09-27)

Empowered Cast may grant additional control/selection inside the same spell rather than a numerical magnitude multiplier. Canonical examples: Mark opens up to three saved slots; Recall selects an occupied slot; Intervention selects up to three nearest destinations in its own network. Only controller-provided empowered=true enables these options. Quick remains normal. Existing release reservation commits before post-cast selection; cancellation has no effect and no second cost/noise/XP. Details: MYSTICISM.md.

## Spatial spell validity — DECIDED (2026-09-28)

Physical destination validity and origin-to-destination path reachability are independent checks. Normal local teleports require both; explicit empowered spatial profiles may omit path reachability but never physical landing/clearance or same-cell/quest restrictions. Current Random/Directed implementation and conservative navmesh-fit limitations are documented in MYSTICISM.md.
