# Economy and Trading

In Seyda Neen, Arrille offers barter and spells from 06:00 to 22:00. The
night closure uses his exact placed reference. The shared tavern entrance
stays open. [Settlement timetable](NPC_AI.md#seyda-neen-daily-routines).


## Thieves Guild fences and city referrals — 2026-11-02

2026-11-02 FOLLOW-UP / IMPLEMENTED: screenshot112 shows Drelasa's original
guild reply rendering «Приветствую, % игрок». It contains `%PCRank %PCName`;
the source test character is named `игрок`. Override only this exact INFO's
text (`6024184862763024602`) with «Приветствую, чужеземец» / "Greetings,
outlander", retaining all native filters, disposition, links and result script.

2026-11-02 USER CORRECTION / IMPLEMENTED: the assistant-added unconditional
recruitment hint and automatic guild-topic teaching are rejected. Remove
`req_fence_pelagiad_intro`, the PLAYER UiModeChanged hook and its config/text.
Ordinary guild/recruitment replies retain their original availability and
disposition/faction conditions, including original joining INFO1537992043127627951.
Keep the natural-address text-only fix above and the previously approved
rank/referral-specific fence clues. Current authoring has16 INFOs and coalesces
same-topic headers. The builder retires the rejected record in owned content;
this is not save migration or unlearning already known native topics.
Three changed Lua syntax checks, actual bridge/trade and native source/filter/
localization/removal/idempotence proofs PASS. Native replay UNTESTED; restart
required. No numeric balance or NPC-record changes.

DECIDED / IMPLEMENTED. Three existing members become guild fences without
NPC/appearance/service-record overrides. Approved public Lua guild ranks are
one-based:2/4/6. Central config: `economy.guildFences`.

| Fence | Referring branch leader | Minimum guild rank | Local tavern informant | Test barter purse |
| --- | --- | ---: | --- | ---: |
| Ladia Flarugrius, Pelagiad | Habasi, Balmora |2 | Drelasa Ramothran |1000 |
| Elmussa Damori, Caldera | Aengoth, Ald-ruhn |4 | Shenk |2000 |
| Natesse, Tel Mora | Big Helende, Sadrith Mora |6 | Thaeril |3000 |

The user requires leaders to reveal only the city, with advice to ask in its
taverns about Guild members. Neither the leader response nor its journal entry
names a fence. Existing Pelagiad rumors do not name Ladia. Exact informants get
additional responses under the existing/localized Thieves Guild topic after
that city's referral, pointing to its member. Original replies remain intact
except the exact Drelasa address correction above.
Asking the informant helps locate the contact; it is not a second mandatory
permission flag. At the actual contact the Fences topic opens existing Barter.

Rank alone, knowing the topic, another city's referral and Speechcraft perks
cannot unlock these contacts. The character needs the matching leader's saved
referral and current qualifying guild membership; expulsion/loss of rank suspends
access. Leaders/contacts have native exact-speaker/PC-faction/rank conditions;
leaders and contacts also reject native PCExpelled. Three private native journals
save independent discovery at10, including save/load; completed contact entries
do not leave three unfinished errands. LUA rechecks authorization in display,
stock opening and GLOBAL final settlement, including revocation after opening.
No custom discovery cache, scan, polling controller or old-save migration.

Authorized fences accept every ordinary sale category, legal and stolen goods,
Skooma/moon sugar and other contraband without Merchant/Fencing perks. Existing
intrinsic non-sale restrictions (gold/keys/bound/cursed items), funds, prices,
ownership/confiscation, charge/instance data, buyback, XP and legal-copy-first
claim retirement remain. In particular they still recognize their own property.
Ordinary merchants retain their existing perk rules and native refusal behavior.
The owned dialogue topic opens Barter directly, avoiding the native drug-service
refusal route only for these contacts. Native Barter accepts actors without
service bits; our offer/stock/settlement permission supplies their services.
Existing stock/purse authority recognizes the three records, initializes their
configured test budgets once, then uses normal saved spending/24-hour reset.
Reopening/loading never tops up a spent purse. Other NPC services are unchanged.

IMPLEMENTED in shared trade rules, existing wallet/IE adapters and an event-only
PLAYER dialogue bridge. The native builder adds only dialogue/journal records
to the3 owned addons; all NPC and equipment bytes remain untouched. Both own
tables and optional IE filters/final offer/claim cleanup use the same policy.
RU/EN text uses in-world speech. Core base/RU use Russian topics; EN uses English.

TESTED: six distinct focused Lua models,9 production Lua syntax checks,three new
test files, Python/native dialogue/rank/record/idempotence proofs and223 registered
paths PASS. Coverage includes per-city thresholds, no-referral/forged opening,
stolen contraband/all categories without perks, late revocation, original-owner
confiscation, native response identity, current journal/wallet state and no
reopen refill. Native compiler/topic order/physical dialogue/contraband/trade
gameplay acceptance remains UNTESTED. Ready Reqtificator refreshed with its
recorded explicit inputs; equipment payloads/generated Lua stay byte-identical.

## Owned trade and stolen provenance — 2026-10-31

DECIDED / IMPLEMENTED. Barter uses Requiem's player-facing offer and a GLOBAL
receiver that validates the merchant, stock, concrete stacks, quantities,
accepted categories, ownership, prices and funds. Completed sales reach the
existing Speechcraft/commerce progression owner. Merchant/fencing, cursed
equipment, seller recovery and buyback rules apply inside the Requiem route.

The November 1 presentation lists the player's goods accepted by this merchant
on the left and saleable merchant stock on the right. The filter uses the
current character's trade permissions. A mixed offer can contain purchases and
sales at once. A reservation deducts the displayed amount from its source and
adds a row with gold exchange arrows at the top of the receiving table. Selecting it reverses
all or part of the reservation. Closing without acceptance discards the offer.
Merchant gold, net payment and Offer stay visible across category changes.
Manual price controls require Haggling and an NPC with no active haggle
lockout. An insult restores the quoted price and hides those controls for
the duration of that merchant's refusal. Ordinary purchases and sales remain
available at the quoted price.

2026-11-06 DECIDED / IMPLEMENTED: evaluate the full requested, unclamped
offer through the existing haggle/final-counter/ownership rules before handling
an insufficient merchant purse. Refused, countered or insulting proposals do
not open a payout-consent dialog. Once accepted, a net payout exceeding the
merchant's gold offers Cancel or Sell for the exact displayed purse. This
works without Haggling and for mixed baskets; zero coins still requires explicit
consent. Cancel leaves the editable basket, goods and gold intact. Do not cap
the proposal before the merchant evaluates it or bypass negotiation limits.

Reserve the existing owned receipt while the two-choice modal freezes the
offer; transfer, disposition success, Speechcraft XP and merchant stock updates
remain behind synchronized GLOBAL settlement. Confirming releases the consent
phase and dispatches the accepted basket at the lower payout. Recheck the exact
displayed purse locally and globally; a change rejects the transaction with
`FundsChanged`. Original-victim confiscation retains its zero-gold path, without
a sale-consent dialog. The economy interface is version10 with
`resolveOwnedFunds`; no new trading owner or pricing/haggle/XP formula.

Unsubmitted consent and its queued XP/stock are transient and excluded from
the current save receipt. Closing/cancelling/loading cannot commit them. Actual
dispatched receipts retain the existing saved proof/recovery contract; no new
save fields or old-save migration. Seven syntax targets, eleven scoped models
and RU/EN placeholder/key checks TESTED; native interaction/layout UNTESTED.
[Verification](../KNOWN_ISSUES.md#merchant-purse-consent--2026-11-06).
[Exchange UI](UI.md#side-by-side-inventories--2026-11-01).

The character's Requiem ledger counts by item record and victim. Confirmed
loose-item theft, successful contextual pickpocket transfers and withdrawals
from owned containers feed it. The inventory detail pane shows the total claim
for the selected record. The red hand and its stack count use the same
allocation of claims across carried copies as confiscation. Potion normalization and weapon coating transfer claims
once the original is debited. For identical copies, claims that the remaining
originals can cover stay on the source record.
Taking an item while its resolved owner is already dead does not create a new
stolen claim. This explains the unmarked goods taken after Nalcarya's death
in the user's November 2 check; it does not clear earlier theft claims.

The [chest window](UI.md#side-by-side-inventories--2026-11-01) opens in
response to an actual container activation. The two tables validate the
source, destination and quantity of each transfer. A deposit in an owned chest
uses the same capacity and organic-container checks as any other deposit.
An unauthorized withdrawal, including Take All, now uses the
[pure-Lua theft preflight](STEALTH.md#owned-crime-witness-detection--2026-11-08):
existing ordinary observer recognition is authoritative, without a native
awareness reroll. Confirmed receipts aggregate the action value for owned
bounty/guard reaction. Requiem records the quantity taken against the victim.
Stolen gold counts towards the crime but has no confiscation claim. On a
verified stock guard fine or jail response, Requiem finds the evidence chest
through the actual prison marker, accounts for goods the engine already
seized, and confirms the remaining transfers before retiring claims. The saved
ledger is separate from the engine's private native provenance. TESTED in
OpenMW 0.51 with the standard fine and jail responses in Pelagiad. Both
transferred three stolen copies to the evidence chest and left two legal
copies of the same item with the player.

TESTED in isolated native OpenMW 0.51. Arrille sold the player one iron dagger
for 102 gold. Taking his placed iron arrow produced one claim against Arrille
on both sides of the interface. The October 31 sale list excluded it before the Fencing
perk. With the perk, offering it to Arrille returned the arrow to him, retired
the claim, left both gold balances intact and returned to Dialogue. Selling to
a different fence and trade failure cases await in-game checks. See the
[observation boundary](../KNOWN_ISSUES.md#owned-inventory-magic-and-trade--2026-10-31).

## Five trainer lessons per level — 2026-10-31

DECIDED / IMPLEMENTED; focused ledger and service-policy models TESTED / PASS;
native transactions UNTESTED; the asynchronous entry guard has a KNOWN ISSUE
below. All trainers share one recorded allowance of five paid lessons per
actual Requiem character level, configured by
`leveling.maxTrainingLessonsPerLevel=5`. Unused lessons do not carry forward.
XP sufficient for a future level does not reset the allowance; an actual higher
level does. Repeated reads, reopening menus, changing trainers and current
save/load cannot restore spent lessons.

The existing RequiemLeveling owner saves `trainingLessons={level,used}` with the
character and exposes a read-only status. Count native `Trainer` skill-increase
events after native purchase validation, including paid legacy/capped-skill
events; ordinary skill use, books and scripted gains do not consume lessons.
Keep the existing skill conversion, XP, price, gold and native time progression.
No account-wide storage, separate transaction owner or old-save migration.

The existing dialogue-service owner checks fresh Training entries after native
mode changes, rather than before the native transaction. It closes exhausted
entries once Lua runs; same-frame input can race that check and spend native
gold/time without a sixth skill gain. The progression guard cannot refund that
payment. An admitted session stays alive at zero until native Training leaves
the mode stack, so the fifth lesson's time progression can finish; foreign
overlays do not revoke that admission. Show a read-only companion counter beside
the native menu; see [UI](UI.md#trainer-counter-and-disabled-spell-creation--2026-10-31)
and [race/acceptance](../KNOWN_ISSUES.md#trainer-limit-and-npc-services--2026-10-31).

## Shared Lua clothing prices — 2026-10-26

IMPLEMENTED; focused models TESTED; gameplay UNTESTED. The existing
equipment_stats.getRequiemValue now reads all324authored apparelValues for
Clothing, alongside the existing weapon/armor owners. Our barter probe, restock,
Inventory Extender presentation and item picker use the shared accessor for
Clothing; existing service_pricing already delegates to it. No numeric price,
merchant formula, source permission or native record changes.

Player-created clothing keeps its independently calculated final record value;
the registered base is physical provenance, not permission to reset its price.
getLogicalWeight follows existing crafted/tempered source ledgers only for a
matching clothing slot, otherwise retaining the winning native weight. Unknown
mod and forged/cyclic origins do not acquire another source's price/weight.
No new carry correction, name layer or old-save migration. This prepares the
Lua side; native barter/AI/external-helper consumers still require a separate
[transport decision](COMPATIBILITY.md#remaining-item-overrides--audit-and-transport-boundary--2026-10-26).

## Armor prices, effect strength and access — 2026-10-26

DECIDED / IMPLEMENTED; numeric tuning TEST / NOT FINAL; native gameplay and
merchant UI UNTESTED. User explicitly authorizes immediate price and effect
adjustments for all armor. Scope:408official winning ARMO plus8explicitly
craftable gap fillers (7OAAB Dreugh pieces and TD Indoril greaves). Six system
Bound records stay outside pricing;410real items use one final price each.
Other TD/OAAB armor is excluded. [Full old/new table](../data/morrowind_armor/armor_balance_20261026.csv),
[comparison/method](../data/morrowind_armor/armor_balance_20261026.json),
[immutable before snapshot](../data/morrowind_armor/armor_economy_before_20261026.json),
[access evidence](../data/morrowind_armor/armor_rarity_20261026.json),
[native preservation proof](../data/morrowind_armor/armor_native_preservation_20261026.json).

The existing armor economy remains the numeric owner. `economy.armorValues`
authors104exact overrides:102reviewed enchanted identities, including museum
aliases/Ten Pace, plus plain Auriel and its museum copy. Apply these after
ordinary family/model inheritance so enchantments retain a premium without
passing it to their plain base or another variant.109logical prices change;
all other ordinary family rules remain, except three corrected incomplete
set-value targets: Imperial Steel650→1000 (same AR110/weight55 as Steel),
Nordic Iron500→800 (AR105 versus Iron100/set700), Trollbone1000→1200 (AR115/
weight50 versus Steel110/55). Standard Iron700 and Steel1000 stay. No physical
AR/class/weight/durability/capacity, distribution, quest or learning changes.

Before this pass405of416native/logical prices disagreed, and50of102enchanted
items inherited exactly their bare physical base price. Native AODT prices
now match the actual existing owner for all410items in all3ownaddons;400native
values change. This is offline baking, without a second price resolver, live
effect scoring or world scan. Base gold values remain distinct from merchant
quotes and condition/skills; the trade and service formulas stay unchanged.

| Item | Before logical gold | Current base gold |
| --- | ---: | ---: |
| Bear Scent / Heartfang / Wolfwalkers | 50 each | 3000 each |
| Gotren's Cephalopod / Erur-Dan | 30 /314 | 2500 /3000 |
| Glory gauntlets | 14 each | 1500 each |
| Plain Demon / Devil / Fiend helmets | 22–100 | 2000 /3000 /2500 |
| Apostle / Ten Pace Boots | 2500 /3500 | 5000 /7000 |
| Bloodworm / Oreyn / Clavicus | 2500 /6000 /8000 | 6000 /8000 /9000 |
| Savior / Dragonbone / Ebony Mail | 6000 /10000 /12000 | 10000 /12000 /15000 |
| Spell Breaker / Eleidon | 7500 /10000 | 12000 /15000 |
| Plain Auriel Shield, including museum copy | 8000 | 4500 |

Prices account for physical quality, mass, source effect/conditions and verified
access, rather than a blanket artifact multiplier. Azura's Servant AR240,
Saint's Shield, Holy Fire and Spirit of Indoril occur in leveled/merchant stock;
their names do not establish unique scarcity. Native list names `rankN` are not
faction-rank requirements, list INTV thresholds are player levels, and original
NPC levels are not current Requiem difficulty. Museum conversion/return does
not create independent artifact access; fixed scripted museum donation gold
is unchanged. Unobserved access is recorded as unknown/possibly unused, without
a scarcity premium. Auriel retains a collectible premium over ordinary Ebony
Shield2000, but its equal physical quality, greater mass and absent enchantment
do not justify8000. Do not add an enchantment to resolve that price discrepancy.

Only Clavicus changes strength: Speech checks20→30, Barter15→20%, using the same
worn/social consumers/caps and protected learning. The existing stronger
Randagulf/Wraithguard/Oreyn/cuirass/held-shield packages already differ from
ordinary counterparts, so no mass buff is warranted. Preserve all conditions,
curses/Blind, special powers, current save ownership and FINAL mechanics.

Ten charged armor profiles retain reserves/effects/costs. Existing NPC full
recharge remains5%ofbasegold, proportional to actual restoration: plain Demon
helm100; Devil150; Fiend125; Apostle250 (main/museum); Dwemer Flying Boots60.
Partial/overflow gems and authoritative GLOBAL gold/soul/charge handling are
unchanged. No Magicka/XP/new input or old-save migration.

Common native builder adds290price-only ARMO records per addon and changes117
existing AODT values. Existing names/ENAM/scripts/flags/physical fields and
unrelated bytes/order stay.290new English copies use explicit authored English
translations; existing EN/RU names are preserved. Required Tribunal/Bloodmoon/TD
MAST blocks append to localized headers without reordering prior indices; main
masters stay. All5external masters/assets remain read-only.104exact overrides
are numeric config, not duplicated runtime constants; export tables are dated
evidence.102existing review entries change notes only, preserving classifications.

Focused real Lua owner/resolver/current-variant, LOAD/social, charged GLOBAL
services, shared-data/lazy and source-learning models PASS.1230native price
observations plus preservation/idempotence/source/header guards and prior
helmet/shield/apparel native regressions PASS. Config restoration proves only
104prices/3familyprices/Clavicus strength changed; all410logical weights and
source hashes are preserved. Full restart and [native acceptance](../KNOWN_ISSUES.md#armor-economy-and-strength--native-validation-2026-10-26)
remain required. No commit or ZIP.

## Apparel prices and targeted strength pass — 2026-10-25

DECIDED / IMPLEMENTED; numeric balance TEST / NOT FINAL. Automated content,
consumer, service and native checks PASS; native gameplay/merchant UI UNTESTED.
User authorizes all necessary price and strength changes after the audit below.
The [324-item old/new table](../data/morrowind_enchanted_items/apparel_balance_20261025.csv)
and [preservation/comparison evidence](../data/morrowind_enchanted_items/apparel_balance_20261025.json)
record this implementation; the earlier audit remains a pre-change snapshot.

### Exact prices

Central `balance.economy.apparelValues` contains explicit base gold values for
all324 reviewed official CLOT IDs.311 prices change,13 remain; ten plain
garments/shoes retain their source prices. Barilzar's scripted teleport is
priced5000 despite having no ENAM. Existing record identities, source/learning/
artifact classifications, access, slots, weights, capacities and quests stay.
No OAAB/TD, ARMO, unused source duplicates or museum proxies enter this pass.

Prices reflect effect magnitude, combinations, conditions/penalties and special
mechanics, with explicit premiums for selected named/major items. Comparable
same-slot enchanted payloads now share prices; ordinary unenchanted fabric
quality remains distinct. These are authored values, not a runtime sum of raw
percentages or a blanket artifact multiplier. Examples:

| Item(s) | Previous value | Current value |
| --- | ---: | ---: |
| Surefeet / Bitter Hand | 2 /2 | 700 /800 |
| Mage Ring / Spiritstrike Ring | 10 /162 | 1400 each |
| Four elemental/poison Mirror robes | Fire4380, others438 | 1800 each |
| Three Heartfire belt aliases | 20000 each | 4500 each |
| Sanguine six school rings | 1500 each | 4000 each |
| Saint Rilms' Shoes / Peakstar belt | 500 /20 | 2000 /2500 |
| Shashev / Sheogorath Signet | 22000 /30000 | 6500 each |
| Moon-and-Star / Helseth | 2000 /10000 | 12000 /15000 |
| Warlock / Vampiric | 22000 /32000 | 15000 /18000 |
| Necromancer's Amulet / Woe / Lich | 240 /10000 /22000 | 10000 /12000 /16000 |

The existing native apparel writer now accepts exact values and authenticates
each ID against its winning official Morrowind/Tribunal/Bloodmoon CLOT source.
For prices it changes only CTDT.value; ENAM enrollment remains the existing
separate explicit scope. Price-only Sanguine/glove/Moon-and-Star records retain
their native enchantment links. Missing EN records use explicit English display
names; existing localized names remain. Inventory, barter, services and native
fallback read the same record.value. No second logical pricing owner, dependency
edit, runtime scan, source-master modification or merchant formula change.

### Seventeen stronger worn profiles

| Profile(s) | Current effect after this pass |
| --- | --- |
| Sanguine Glib Speech | Speech checks20 (was10) |
| Sanguine Enterprise | Barter20% (was15%) |
| Sanguine Balanced / Stolid Armor | Keep +2 total AR per matching medium/heavy piece, maximum18; add Impact Resistance10% |
| Sanguine Safekeeping / Horny Fist | Precision30% (was20%); flat H2H8 (was5) |
| Six Sanguine school rings | Respective school cost reduction20% (was15%) |
| Saint Rilms' Shoes | Speech checks15 (was5) |
| Peakstar's belt | MR15% plus Impact Resistance10% (was MR10%) |
| St. Felm's Fire | Fire spell Health damage15% (was10%); retain Fire Resistance15% |
| Shashev's Ring | Illusion cost reduction20% /Poison Resistance50% (was10/30) |
| Sheogorath Signet | Speech25 /Illusion cost reduction20%; keep Magic Weakness10% (was15/10/10) |

Reuse the same LOAD/pure bonus/combat/cost/social owners for Player and NPC.
Typed armor and Impact are separate effects in the same profile, not a new
protection layer. Preserve the explicit +2/max18 armor rule, Sanguine Smithing5%,
Fluid Evasion's no-armor/no-shield condition, Muffle only on footwear, Zenithar
Left/Right below Warning/Wiles and all current learning permissions. No native
Reflect/Night Eye or active-use powers added. Warlock blocking Mirror, Vampiric
cloak/transfer/no-wearer-VFX, Moon-and-Star Personality5/Speech30 and Barilzar's
original three-destination/quest-redirect script remain unchanged.

### Charged-item consequences and validation

All14 charged profiles keep their effect, reserve and cost. Existing NPC recharge
still bills5% of item base value for a full reserve, proportional to actual
restoration with existing rounding/minimum. Full-reserve examples:

| Charged source(s) | Base value | Full recharge | Reserve before discounts |
| --- | ---: | ---: | --- |
| Almsivi / Divine amulets and Adusamsi ring | 500 | 25 | Five releases |
| Mark amulet/ring | 1000 | 50 | Five releases |
| Recall amulet/ring | 1200 | 60 | Five releases |
| Hawkshaw / Ondusi | 300 /600 | 15 /30 | Five releases, Novice /Apprentice ceiling |
| Ashamanu | 1500 | 75 | Five releases |
| Levitation /Water Walking | 1500 /600 | 75 /30 | 60s each |
| Detect Enchantment /Telekinesis | 800 /1200 | 40 /60 | 62.5s /30s |

Native model verifies all972 price observations, winning source/English copy,
price-only/ENAM separation, unchanged non-value bytes/scripts/flags/order,
invalid scope/value/source guards and idempotence. Nine existing apparel native
suites, dialogue and builder --check PASS. All three addons add41 price-only CLOT
records and change270 existing CLOT prices:1172/44436/1049 records including
headers. Existing native ENCH/SCPT/INFO/DIAL and other records/three masters stay
byte-identical. Config restoration proof preserves every byte outside the17
profile blocks and new exact price map. Metadata updates17 entries, preserves
other839/order/classification and every original13 CSV source column.

Seven focused Lua content/consumer models PASS, including Player/NPC typed
AR18/Impact10 and cap75/removal, school20/two-copy40/cap80/UI/channel costs,
Speech/Barter/Precision/H2H8-Power12 and affected ring/shoe/belt/native/pure
learning policies. New14-source real recharge-plan/GLOBAL gold/soul/charge model
and existing recharge service regression PASS. Synthetic model APIs do not
establish native gameplay acceptance. No save schema/migration, startup, input
or runtime-owner change. Fully restart OpenMW to reload base prices and LOAD
effect magnitudes; all324 copies already belong to the existing startup grant.
[Native checklist](../KNOWN_ISSUES.md#apparel-economy-and-strength--native-validation-2026-10-25).

## Apparel and jewelry price and strength audit — 2026-10-25

Historical pre-pass AUDIT; the implementation above supersedes its pending
proposals/status. Prices and present-tense descriptions below refer to the
captured pre-change snapshot. No production change occurred during the audit
itself; the later authorized pass implements the prices and17 targeted profiles.

The [324-row snapshot](../data/morrowind_enchanted_items/apparel_economy_audit_20261025.csv)
and [evidence/method](../data/morrowind_enchanted_items/apparel_economy_audit_20261025.json)
cover every IMPLEMENTED ID in the four apparel review CSVs:81 amulets,131 rings,
51 belts,29 robes,17 gloves, six shoes and nine shirts/pants/skirt. This includes
299 worn sources,14 selected charged items and11 removed enchantments, one of
which is Barilzar's scripted teleport. Exclude the five deliberately unused
records, three museum ring proxies, OAAB/TD and ARMO. Compare the winning official
Morrowind/Tribunal/Bloodmoon sources with each of the three own addon variants;
current config profiles cover323 IDs plus the separate Moon-and-Star owner.

All324 base gold values still equal their original source values in all three
variants. Reworking ENCH effects did not reprice CLOT. Clothing currently uses
native CTDT.value in inventory/trade/services, without the WEAP/ARMO logical
price overrides or an automatic enchantment surcharge. These are base values,
not merchant buy/sell quotes.58 items cost at most10, another125 cost11–100;
median75.24 cost more than10000. This distribution describes the reviewed set,
not rarity or encounter frequency.

### Concrete price inconsistencies

| Current item(s) | Base value | Current benefit / comparison |
| --- | ---: | --- |
| Surefeet (`common_shoes_02_surefeet`) | 2 | Impact Resistance15% |
| Bitter Hand (`bitter_hand`) | 2 | Magic Resistance10% |
| Hawkshaw Ring (`hawkshaw ring`) | 2 | Five Novice Knock uses per full reserve |
| Mage Ring / Spiritstrike Ring | 10 /162 | Both Maximum Magicka25 and Magicka Regeneration25%, same ring slot |
| Doze Charm / Amulet of Rest | 8 /51 | Both Fatigue Regeneration25%, same amulet slot |
| Chameleon Ring / Caliginy Ring | 15 /63 | Both visual detection reduction10%, same ring slot |
| Ring of Fireball / Ring of Fireballs | 59 /171 | Both Fire spell damage10%, same ring slot |
| Flame/Frost/Shock/Poison Mirror robes | 4380 /438 /438 /438 | Matching design: respective resistance20% plus Maximum Magicka25; fire is ten times the other variants |
| Shashev's Ring (`ring_shashev_unique`) | 22000 | Illusion cost reduction10% and Poison Resistance30%; no other special mechanic |
| Sheogorath's Signet Ring | 30000 | Speech checks15, Illusion cost reduction10%, Magic Weakness10%; no other special mechanic |

The complete mechanical comparison includes slot, conditions, penalties,
learning/teaching, charged cost/reserve/skill/ceilings, special owners and
attached scripts.33 groups share mechanics;21 have different prices. Adding
equal weight/enchantment capacity leaves25 groups,15 with different prices.
These counts include unenchanted garments. They identify review candidates,
not automatically incorrect prices: material/quality, appearance, access,
scripted identity and rarity can justify a premium. No rarity is inferred from
the name, price, native flags or a single observed holder. The snapshot supplies
curated flags and observed native distribution/reward evidence separately.

### Rare or named items with little advantage

Same-slot comparisons below identify six immediate item candidates (the two
Sanguine belts count separately). They do not mean every quest reward must be
strictly better than every ordinary item. All proposed numbers remain OPEN.

| Item now | Comparator now | Proposed direction, NOT IMPLEMENTED |
| --- | --- | --- |
| Sanguine Glib Speech amulet: Speech10, value1500 | Verbosity: Speech10/value120; Domination: Speech10 and Conjuration cost reduction15%/value1000. Both comparators are other quest rewards. | Speech20 gives Sanguine a clear specialist advantage. |
| Sanguine Balanced/Stolid Armor belts: +2 total AR per matching medium/heavy piece, at most18, value1500 each | Armor of God belt: unconditional Shield20 and MR10, value33; another quest gift, not proven ordinary random loot | Preserve the explicitly agreed +2/max18; discuss adding Impact Resistance10% rather than silently raising the per-piece bonus. |
| Saint Rilms' Shoes: Speech5, value500 | Shoes of Conviction: Speech10, value100; another cult reward | Speech15 would make the recovered temple relic meaningfully stronger. |
| Peakstar's embroidered belt: MR10, value20 | Iron Will belt: MR10/value6; Armor of God also has MR10 plus Shield20 | MR15 plus Impact Resistance10% would distinguish the Incarnate's gift. |
| St. Felm's Fire: Fire spell damage10% and Fire Resistance15%, value72 | Fire Storm ring: Fire spell damage10% and Fire Resistance20%, value53 | Fire spell damage15% with Fire Resistance15% creates an offensive niche. Its Temple rank8 distribution is confirmed; formal artifact status is unknown. |

Secondary candidates: Sanguine Silver Wisdom has Illusion cost reduction15%
against Blackjinx's15% plus Mysticism10%; Enterprise has Barter15% against
Gaenor's Barter15% plus Pickpocket5/Precision15. Both comparators are other named
quest items, so this is relative specialization, not proof that ordinary loot
outclasses every artifact. Safekeeping LEFT Precision20 and Treachery RIGHT25
are different hands and can be worn together; do not claim strict dominance.
Nervion's ancestral ring and the ordinary Ancestor's Ring deliberately retain
the same Undead Summon Duration25 through their original quest exchange.

Preserve intentional differences: Zenithar Left/Right are explicitly weaker
than Warning/Wiles. Helseth's Poison75/MR25/HealthRegen100 versus Sanguine Poison50
is a legitimate higher tier, not an automatic need to buff Sanguine. The same
applies to expensive endgame Heart Ring versus conditional Sanguine Fluid Evasion.
Do not silently discard the agreed armor-only/unarmored conditions or smithing5%.

### Special mechanics and pricing approach

Warlock's value22000 includes blocking Mirror100 alongside MR20/Speed5;
Vampiric32000 includes the existing draining cloak5HP/s and bounded transfer;
Barilzar30 retains its original on-equip three-destination teleport despite no
ENAM. Moon-and-Star2000 has owned Speech30 plus retained native Personality5,
not its obsolete native Speechcraft5. These must not be priced as empty or
ordinary single-effect passives. Woe/Lich/Whitewalker/Gambolpuddy/Necromancer
retain genuine strengths and penalties. Robes occupy cuirass/pauldrons/greaves;
cross-slot raw magnitude comparisons are not strict dominance.

Recommended next price pass: first settle the small named-item strength changes,
then assign explicit reviewed per-item base values. Equal-strength effects in
the same slot should have a comparable enchantment component; retain a justified
base-quality/access premium. Account for conditions, penalties, teaching and
special mechanics. Do not sum raw Health, percentages, flat H2H or utility into
one unweighted score. Existing created-enchantment power pricing can be an
anchor only for matching supported effects, not a universal artifact formula.
Ordinary iron weapons40–255, Steel armor set1000 and named bows1500–12000 provide
current economy anchors; these do not establish new apparel prices.

The smallest implementation path is centralized exact values plus the existing
native apparel CLOT writer changing only CTDT.value (uint16, maximum65535).
This would keep inventory, native fallback, barter and services on one authority,
without introducing a parallel pricing owner or changing third-party mods.
NPC recharge already bills5% of base value for a full reserve, proportional to
actual restored charge; any price pass must review that consequence for all14
charged items without silently changing the fee formula or their effect budgets.
No exact new apparel prices, blanket artifact multiplier or effect buffs were
decided here. No old-save migration or game test was needed for this audit.

Validation: exact324-ID CSV coverage,323 canonical profiles plus Moon-and-Star,
14 charged profiles and four special owners; native/source link and price
comparisons for all three variants PASS. Independent root reparse confirms972
current native price comparisons. CSV JSON cells/counts/source hashes PASS;
runtime/config/addons/master inputs unchanged. Native price/UI/gameplay strength
acceptance remains UNTESTED. [Open review](../KNOWN_ISSUES.md#apparel-prices-and-rare-item-strength--2026-10-25).

## Original binding weapon economy — 2026-10-17

DECIDED / IMPLEMENTED / focused price/origin/LOAD/charge/recharge models TESTED /
native gameplay/merchant/service UI UNTESTED. User
requests coherent prices and reserves for all15 original weapon-binding sources.
These developer TEST values supersede the initial all300/20 melee defaults and
native price fallbacks; TD/OAAB items remain excluded.

| Source form, all reviewed versions | Base RequiemValue | Reserve | Per activation | Full reserve |
| --- | ---: | ---: | ---: | --- |
| Tanto, including Anarenen's | 1000 | 150 | 10 | 15×60s |
| Katana | 1500 | 300 | 20 | 15×60s |
| Demon Mace | 3500 | 300 | 20 | 15×60s |
| Spear, including trapped copy | 1500 | 300 | 20 | 15×60s |
| Battleaxe | 1750 | 300 | 20 | 15×60s |
| Existing Demon/Devil/Fiend bows | 1500 | 300 | 20 | 15×60s |

Equivalent source versions now summon the same counterpart for the same time,
so they have equal economy within each form. Tanto has the cheaper activation
and reserve, consistent with its lower weapon/spell tier. Demon Mace retains its
physical Ebony base:3500 exceeds the ordinary Ebony Mace's current1920 value.
Other melee source prices previously ranged125–10000 despite equivalent binding.
These are base values; ordinary merchant quote modifiers still apply.

All numbers live in `balance_config.lua`: `boundWeaponItemTypes` overrides the
shared binding defaults; the12 profiles' `value` fields populate value-only
`economy.weaponUniqueBalance.overrides` during canonical config construction.
The three existing bow price rows remain unchanged. The existing equipment
resolver supplies prices to inventory, barter and services, including registered
poison/temper origins, without granting artifact damage/weight or rewriting native
WPDT prices. Existing LOAD records supply explicit non-autocalc reserve/cost;
GLOBAL payment, cancellation/refund and soul recharge retain their existing rules.
NPC recharge fees therefore use the updated RequiemValue through the existing
actual-restoration formula; the formula and soul conversion do not change.

No native addon rebuild, localization key, effect/duration/permission change,
new price/charge owner, save schema or migration. Restart to recreate LOAD ENCH.
The focused model checks all15 exact prices/reserves, original/poison/temper
chains, unchanged physical fields,15 paid uses/refunds and existing soul/NPC fee
consumers; bow/UI/casting/charge/shared-data regressions pass. Native link
freshness remains53 assignments, without writes.
[Source map](ITEMS.md#original-demondevilfiend-weapon-family--2026-10-17) /
[pending native checks](../KNOWN_ISSUES.md#original-demondevilfiend-weapons--2026-10-17).

## Cursed Daedra equipment cannot be sold — 2026-10-17

DECIDED / IMPLEMENTED / focused models TESTED / native merchant UI UNTESTED.
[Cursed weapon/shield identity](ITEMS.md#2026-10-17--cursed-weapons-of-ordinary-humanoid-daedra)
retains the ordinary value and common metadata; no zero-value workaround.
The existing IE player inventory filter rejects these sale rows before NPC-only
Merchant/Fencing rules. The Requiem resolveHaggle bridge also validates actual
state.selling before every acceptance, including creature merchants and cached
final offers. Refusal leaves the basket removable and sends the RU/EN message
EconomyCursedEquipmentNoSale. Poison/temper/Requiem-enchant origins retain the
no-sale property. Ordinary same-name items and buying remain unchanged.

KNOWN ISSUE: the checked public OpenMW API lacks an equivalent per-item veto
for native barter when IE is disabled; current no-sale enforcement covers the
IE/Requiem route. No dependency code is modified. Existing trade save/lifecycle
remains; persistent curse origins belong to the enchanting authority.

## Reviewed enchanted bow economy — 2026-10-16

DECIDED / IMPLEMENTED / focused logical-price, charge and transaction models
TESTED / native gameplay/merchant/service UI UNTESTED. These developer TEST
values cover the seven reworked original Morrowind bows and supersede earlier
raw/provisional economy numbers in individual item sections. Prices are base
RequiemValue; existing merchant quote/disposition/perk factors still apply.

| Bow | Base value | Reserve | Base expense | Full reserve before discounts |
| --- | ---: | ---: | --- | --- |
| Auriel | 12000 | 1500 | 25 per released arrow | 60 arrows |
| Bonebiter | 1500 | 300 | 6 per released arrow | 50 arrows |
| Shadows | 10000 | 600 | 1 per0.5s /2 per second | 300s |
| Demon / Devil / Fiend, each | 1500 | 300 | 20 per binding | 15 fixed60s bindings |
| Sanguine Sureflight | 2500 | none | passive ConstantEffect | no charge |

Prices live in `economy.weaponUniqueBalance.overrides`. The existing numeric
layer applies value-only rows for explicitly reviewed non-artifact records,
preserving damage, mass, material, crafting policy and rarity identity. Canonical
prices reach IE/MWE inventory/value helpers, trade and service readers through
the existing equipment resolver, including registered poison/temper origins.
Native record values are not rewritten by this pass.

Strike-bow inventory/MWE tooltips now use the same `bow_enchantments.shotCost`
helper as GLOBAL payment. Auriel/Bonebiter display cost per arrow, including
the current Fundamentals discount, and live current/maximum charge; native
effect descriptions remain visible. This is a read-only preview, not another
charge owner. Existing staff and passive Sanguine tooltip routes are preserved.

The table describes baseline payment. Strike bows retain their authoritative
GLOBAL Fundamentals discount once, including misses, and minimum1 cost. Binding
and channel reserve use authored base cost; the old PLAYER refund observer's
native reliability is not newly established here. No perk/defense policy change.
Self recharging keeps soulPower×1 for these bows; the ×10 crafted-staff exception
and soul-gem prices/consumption are unchanged.

The user also authorizes the general NPC recharge correction. Central
`npcCraftServices.enchanting.rechargePriceFractionOfItemValue=0.05` replaces
the previous50%-of-missing-reserve service charge. One shared helper computes
`round_half_up(RequiemValue ×0.05×rechargeAmount/maxCharge)`, minimum1 gold for
positive restoration. `rechargeAmount` is the selected soul's actual capped
restoration, not all missing charge. UI waits for an actual item+soul plan;
GLOBAL recomputes it from current records and owns payment/rollback. For Auriel,
restoring100/1500 costs40 gold,20 costs8, a full1500 costs600; the player still
provides the filled soul gem. Enchantment creation retains its independent50%
fee; smithing and ordinary merchant formulas are unchanged. Invalid/zero plans
have no recharge transaction. No new save state, migration or dependency edit.
[Item status](ITEMS.md#reviewed-enchanted-bow-economy--2026-10-16) / [native checks](../KNOWN_ISSUES.md#enchanted-bow-economy-and-npc-recharge--native-validation-pending-2026-10-16).

## 2026-10-11 — Uniform ordinary potion weight

DECIDED / IMPLEMENTED / 14 unique Lua syntax targets (4 production + 10 test files) and 14 unique focused models TESTED with mocked engine APIs / native OpenMW startup, inventory and saved-fixture cleanup UNTESTED.
All 138 canonical positive potions and 15 canonical poison bottles now weigh 0.5
regardless of quality, including the three fixed cures. Newly crafted positive
and pure-poison mixtures inherit 0.5 from their canonical template. Approved
ordinary original aliases inherit that same weight through existing LOAD.
Names, quality models/icons and all earlier family prices, magnitude/duration
values and positive/pure-poison mixture price rules remain unchanged. The prior
quality-weight ladder is superseded; merchant quote modifiers and other item
categories retain their existing rules.

The complete positive startup kit grants 138 distinct canonical IDs ×2 =276
bottles, total potion weight 138 before other existing kits. Its current per-ID
saved grant map prevents stock replenishment after consumption, sale or reload;
original aliases/poisons receive no extra copies from this new positive grant.
Existing scroll/poison/weapon provisioning and +50,000 carry remain.

Crafted-mixture cache schema 3 accepts only current records. Older cache schema 2
is discarded without rewriting existing generated items; subsequent crafting
creates a record with current 0.5 weight. No legacy repair/migration is supplied.
Fully restart OpenMW and use a new current-version test game for native weight,
card/inventory/merchant presentation and startup-stock validation.
[Alchemy](ALCHEMY.md), [decision](../DECISIONS.md),
[native checks](../KNOWN_ISSUES.md).

## 2026-10-11 — Approved positive-potion family prices

DECIDED / IMPLEMENTED / 11 unique Lua syntax targets (6 production + 5 test files) and 8 unique focused models TESTED with mocked engine APIs / native OpenMW gameplay and merchant quotes UNTESTED.
The complete positive-potion price pass now covers 30 families / 138 canonical
records. Prices below are explicit family data in `balance_config.lua`, resolved
through the shared `potion_balance_rules.value`; they replace the former common
5/15/35/80/175 ladder for positive potions. Qualities are Bargain / Cheap /
Standard / Quality / Exclusive. Each fixed cure has one value and record at every
allowed brewing quality.

| Positive potion family | Base value, gold |
|---|---|
| `restoreHealth` | 20 / 40 / 60 / 80 / 100 |
| `restoreMagicka` | 15 / 30 / 50 / 70 / 85 |
| `restoreStamina` | 20 / 30 / 50 / 75 / 85 |
| `fortifyHealth` | 20 / 40 / 70 / 110 / 150 |
| `fortifyMagicka` | 15 / 35 / 60 / 90 / 130 |
| `fortifyStamina` | 15 / 30 / 50 / 80 / 110 |
| `healthRegeneration` | 20 / 40 / 70 / 110 / 150 |
| `magickaRegeneration` | 30 / 60 / 90 / 130 / 180 |
| `staminaRegeneration` | 20 / 40 / 60 / 90 / 130 |
| `resistFire` | 20 / 40 / 70 / 110 / 160 |
| `resistFrost` | 20 / 40 / 70 / 110 / 160 |
| `resistShock` | 20 / 40 / 70 / 110 / 160 |
| `resistMagic` | 30 / 60 / 100 / 150 / 220 |
| `resistPoison` | 20 / 40 / 70 / 110 / 180 |
| `meleeDamage` | 15 / 35 / 60 / 100 / 150 |
| `shortBladeDamage` | 15 / 35 / 60 / 100 / 150 |
| `marksmanDamage` | 15 / 35 / 60 / 100 / 150 |
| `block` | 10 / 25 / 45 / 75 / 110 |
| `impactResistance` | 15 / 35 / 60 / 100 / 150 |
| `spellCostReduction` | 25 / 60 / 110 / 175 / 250 |
| `spellAbsorption` | 30 / 70 / 125 / 200 / 300 |
| `movementSpeed` | 20 / 45 / 80 / 130 / 200 |
| `lockpickingPrecision` | 10 / 20 / 35 / 50 / 70 |
| `pickpocketExpertise` | 20 / 40 / 60 / 90 / 130 |
| `invisibility` | 40 / 70 / 110 / 170 / 250 |
| `waterBreathing` | 10 / 20 / 35 / 50 / 70 |
| `carryWeight` | 20 / 40 / 70 / 120 / 200 |
| `cureCommonDisease` | 50 |
| `cureBlightDisease` | 150 |
| `curePoison` | 150 |

A positive mixture costs
`round_to_nearest_5(max(effect values) + 0.5 * sum(other effect values))`;
exact half-way values round upward. Include every distinct actual effect,
including fixed cures at their fixed prices. Bargain Restore Health 20 + Restore
Magicka 15 costs 30; Common Disease 50 + Blight 150 + Poison 150 costs
250. Authoritative crafting and the knowledge-safe result preview use
the same rule; the preview includes only known effects. Pure-poison mixture
pricing, poison values and coatings are unchanged.

Canonical LOAD and approved ordinary aliases inherit the same family values.
A generated mixture's exact canonical payload, price and appearance identify its
quality for the existing stronger/equal/weaker consumption rule. Current-version
cache/save/load preserves the created record and price. These are base values;
merchant quotes continue to apply existing buy/sell, disposition, skill, perk and
barter rules. Trade formulas, restock/rarity thresholds, stock and spell/scroll
prices are unchanged. Bottle weights/models/icons retain their quality data.

The candidate was prepared and checked in the task-local verification copy.
Installation uses the approved whitelist, atomic copies and byte verification.
Native inventory values, crafting card prices and quotes still need a full
restart/new current-version test game. No old-save migration, source or external-mod edits.
Cumulative starters and +50,000 carry remain unchanged.
[Complete potion magnitudes/durations](ALCHEMY.md), [decision](../DECISIONS.md),
[native checks](../KNOWN_ISSUES.md).

## 2026-10-11 — Lower scroll rank prices — IMPLEMENTED / native validation pending

The user finds the previous prices too high. Ordinary scroll base values
are now Novice 50/Apprentice 100/Adept 150/Expert 250/Master 500. Exceptions:
Knock Apprentice/Expert/Master 100/250/500 by lock ceiling II/IV/V (Ekash 500);
Mage Armor I–VII 50/100/150/200/250/350/500 for +20…140 AR/300 seconds;
Icarian Flight 200. Ordinary variants use each spell's actual rank: Poison
Self/Touch 100/150, Aura I Self/Touch 50/100; Common Disease both 100 and
Blight both 150. Prior uniform Self/Touch pricing is superseded: the delivery
variants are distinct complete profiles. Master creature summons cost 500. Native
Divine/Almsivi Intervention, Mark and Recall keep their specific price 200.

All 88 prices remain explicit in `balance.channelScrolls.economy.values`;
124 aliases inherit the actual target's `replacementKey` price, independent
of name/ID; aliases of one complete profile remain equally priced.
Four native movement prices and common weight 0.2 remain:
216 BOOK IDs/212 Requiem-selectable identities. These are base values;
existing buy/sell/disposition/skill/perk/barter modifiers still determine
merchant quotes. Public-spell buying floors and stock/rarity are unchanged.

Only numeric prices and focused expectations change. Existing LOAD,
effects/names/mappings/casting/native data/gates and saved starter 648 copies/
no-refill/+50,000 carry remain. Source evidence is read-only; no expansion
mapping, external edits or old-save migration. Full restart for new values.
2 changed Lua syntax targets and 2 focused actual-LOAD models TESTED with
mocked APIs; native values/UI and merchant quotes UNTESTED.
Earlier higher prices are superseded.
[Detailed prices](MAGIC.md), [decision](../DECISIONS.md),
[checks](../KNOWN_ISSUES.md).

## Spell merchants and rank prices

DECIDED / IMPLEMENTED, 2026-11-02. All 96 NPC records offering Spells in
Morrowind, Tribunal and Bloodmoon have explicit teaching lists. The selection
follows original spell effects, strength and specialties. The eight independent
Vvardenfell sellers together cover all 132 public spells, including Light on
Target at the eight sellers of Apprentice Light. They occupy reachable
cells and have no personal Service Refusal entry. The two developer-cell sellers
and the quest-gated Only-He-Stands-There do not count toward this coverage.

| Rank | Sellers per spell in the official records | Neutral player price (gold) |
|---|---:|---:|
| Novice | 12 | 300 |
| Apprentice | 8 | 1,000 |
| Adept | 5 (3 for Detect Objects) | 2,000 |
| Expert | 3 (2 for Detect Presence) | 5,000 |
| Master | 1–2 | 15,000 |

Master sellers are level 20–40 magic specialists. On Vvardenfell, independent
level-25 mages Erer Darothril and Leles Birian together teach all nine Master
spells. The four reworked native travel IDs are eligible. Telekinesis is an Apprentice Mysticism spell and follows its normal rank price. The private test
invisibility spell is excluded. Its public Illusion counterpart is sold.

The existing GLOBAL spell shop adds the listed spells to the active merchant
through the actor spell API. The UI and purchase handler intersect that actor's
current book with their teaching list. A new, unlisted spell merchant receives
one Novice spell in the most common primary school of their original spells
(Heal Self I for an empty repertoire) and can sell any public Requiem spells
they already know. Ordinary dialogue service conditions still apply. The test
command gives no merchant stock.

The five values above are the starting **purchase quotes** at neutral
disposition without trading bonuses. For pricing, divide the configured target
by the ordinary maximum trade factor, then apply the same buy quote as for an
item, including Haggling-gated Speechcraft, disposition, Silver Tongue and
Fortify Barter. At neutral disposition, Haggling and Speechcraft 100 give 180 /
600 / 1,200 / 3,000 / 9,000 gold before other discounts. The transaction debits
gold, teaches the spell and credits the merchant through the existing service.

Static source audit and focused Lua models passed. Live OpenMW distribution and
progression balance are UNTESTED. [Teaching lists](../../scripts/Requiem/spell_merchant_stock.lua)
and [pending gameplay check](../KNOWN_ISSUES.md#spell-merchants-and-rank-prices).

Рабочим стабильным checkpoint экономики/торговли считается:

v0.95b

## Current pricing scope

Текущий основной pricing pass охватывает:

- weapons;
- armor;
- crafting materials;
- current owned/base-Morrowind scrolls, with explicit profile prices and
  uniform weight as described above;
- reviewed official clothing/jewelry:324 explicit native values in the apparel
  pass above, including the ten retained plain garments and scripted Barilzar.

Другие категории могут быть переработаны позже.

## Per-item prices — CURRENT PREFERENCE

Предпочтительно хранить individual item price data
в данных / item database,
а не вычислять все цены исключительно внутри Lua.

Lua может применять общие правила,
но item-specific canonical values должны быть доступны как data.

## Skill influence on trading — OPEN DESIGN

Влияние skills на buy/sell pricing требует отдельного design pass.

Не считать текущую реализацию автоматически окончательной.

## Vendor money restoration — OPEN / REVIEW

Рассматривалась идея убрать автоматическое ежедневное восстановление
денег торговцев.

Это не следует маркировать FINAL,
пока отдельное решение не будет явно подтверждено.

## 2026-10-08 — Entry heavy armor prices — IMPLEMENTED / gameplay UNTESTED

User-approved no-shield ordinary family RequiemValue: Iron400→700; Steel650→1000. Existing slot allocation/rounding yields Iron cuirass244 (two gauntlets53 each preserve exact set total700), Steel cuirass350. Standard-family shields follow existing additional shares: Iron buckler105/shield175/tower210; Steel150/250/300. Armor protection, weight, weapon prices, special/faction/unique overrides and barter rules unchanged. Syntax and actual allocation checks pass; gameplay price display remains UNTESTED. Restart OpenMW and check ordinary Iron/Steel inventory and merchant quotes. No saved-data migration.

## 2026-10-08 — Iron weapon prices — IMPLEMENTED / gameplay UNTESTED

User-approved economy.weaponEconomy.materialValueMultiplier.iron changes0.65→0.85. Existing five-gold rounding yields dagger40, shortsword60, straight sword100, claymore205, warhammer255. Ordinary supported iron weapons use this shared material tier; named unique/artifact weapons inheriting the iron economy baseline also follow it unless an explicit value override wins. Other material tiers, weapon damage/weight and barter formulas unchanged. Lua syntax and actual economy rounding checks pass; OpenMW inventory/merchant quotes UNTESTED. No migration; restart OpenMW.
