## Ordinary Run Fatigue suppression — 2026-11-14

DECIDED / IMPLEMENTED; focused actual-owner models TESTED / PASS; native
gameplay UNTESTED. The existing Fatigue owner subtracts the movement owner's
weighted ordinary-Run suppression from the END/item/mutation regeneration
bonus pool, clamps at zero, then applies existing out-of-combat and final
penalty multipliers. Positive bonuses can offset suppression; flat restores
remain separate. A zero resulting natural rate enables the movement owner's
small conditional exhaustion. Guard and Statistics read the same resolved
rate. Explicit Wait/Rest bypasses locomotion suppression. No new ledger/timer,
Magicka rule, migration or change to the FINAL outside-combat ×2.
[Movement contract](MOVEMENT.md#ordinary-run-aligned-with-skyrim-requiem--2026-11-14).

## Skooma bonuses and withdrawal — 2026-11-08

IMPLEMENTED / shared owners and phased Wait/Rest models TESTED / PASS; native
UNTESTED. The pure reader exposes fixed25movement/25attack/50unarmed/50Health/
500Fatigue from one active euphoria marker; no raw attribute changes. The
existing potion-priority state supplies finite natural Magicka/Fatigue-regeneration
penalties100%, Khajiit50% TEST, with future phase overrides for Rest compensation.
Lethargy now lasts 1800 ordinary effect seconds; pauses freeze, Wait/Rest uses
skipped game seconds / time scale. All callers use the owner's actual public
`RequiemPotionPriority` interface, fixing the previous namespace mismatch.
Flat restores/Health regen, existing stat/save ownership and independent sources
stay separate. Stats tooltips name the actual withdrawal reduction.
[Contract](ALCHEMY.md#skooma-euphoria-and-finite-withdrawal--2026-11-08).

# Attributes

## Personality description: merchant prices — 2026-11-08

DECIDED / IMPLEMENTED: the canonical RU/EN Personality description also explains
that good relations with merchants let the character buy for less and sell for
more. This describes the existing disposition-based trade factor, not a separate
Personality price modifier. Gameplay/config/save state unchanged. Existing RU/EN
character-description model TESTED / PASS; native wording/fit check UNTESTED.

## Speed description — 2026-11-08

DECIDED / IMPLEMENTED: use only “Скорость определяет быстроту передвижения.” /
“Speed determines how quickly you move.” in the canonical attribute description.
Remove curve and worn-armor commentary from this description. Gameplay unchanged.
Existing RU/EN character-description model TESTED / PASS; native wording UNTESTED.

## Willpower description — 2026-11-08

IMPLEMENTED / existing RU/EN description and attribute-presentation models
TESTED / PASS; native wording check UNTESTED. The canonical Willpower
description and numeric contribution text list Magicka regeneration, Magic
Resistance and the description's starting-Fatigue role. Remove the extra
Fire/Frost/Shock damage claim from both: elemental protection belongs to the
separate Magic Resistance layer, not an additional Willpower benefit. Gameplay,
balance values and current-save state are unchanged.

## Independent Magic and elemental resistance — 2026-11-08

Native integer-ledger correction —2026-11-08 IMPLEMENTED; native-shaped owner
models TESTED / PASS, actual-game recheck UNTESTED. Screenshot172 shows Fire
24.691% after Willpower100, despite the racial25% source. OpenMW0.51's
[activeEffects.modify binding](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwlua/magicbindings.cpp#L833-L842)
takes an integer delta. The previous double-precision mock hid the fact that our
ledger remembered a fraction that the engine never applied. Source extraction
then subtracted that fraction from the racial pool on each update.

Resistance writers now explicitly truncate each submitted delta to the native
integer grid and advance ownership only by that applied amount, with the
existing epsilon handling near whole numbers. Sub-point deltas do not write or
change ownership. Reuse modifyEffectTo's opt-in wholePoints path for resistance
sources, caps, post-cap reductions and MR elemental equivalents; leave unrelated
carry and other effect writers on their existing path. This repairs source
isolation rather than rounding the displayed25% by hand. A separate read-only
nativeProtectionPercent records the actual aggregate after weakness. The ideal
product remains explanatory; when native integer corrections differ, Statistics
also shows actual remaining damage. Fractional foreign sources are preserved.
No new numerical balance, owner, timer, dependency or save schema/migration.

DECIDED / IMPLEMENTED; actual-owner and scoped consumer models TESTED / PASS;
native gameplay UNTESTED. The user's explicit correction supersedes the additive
MR bridge for Player/NPC/Creature. Ordinary MR and ordinary Fire/Frost/Shock each
subtract their own weakness and apply their own existing90% cap. MR never enters
the elemental source pool, its reserve against weakness or its control threshold.
The FINAL Willpower-to-ordinary-MR formula remains unchanged.

For elemental damage, remaining damage is
`D × (1 - MR/100) × (1 - ER/100) × (1 - specialElementReduction/100)`.
MR10/Fire50 therefore leave45 damage out of100; Statistics still shows Fire50.
MR90/Fire90 leave1. Negative net resistance increases only its own layer;
overcap sources offset only that pool's weakness. Less non-elemental Magic Damage
does not enter this elemental product. Existing all-element/type-specific/raised-
shield special reductions retain their own multiplicative composition.

Stock Morrowind needs an equivalent native elemental total. Reuse the existing
`magicFire/Frost/Shock` ledger for the correction
`(100 - protectionAfterElementSpecial) × ordinaryMR/100`, applied after the
independent caps and elemental special reduction. Native spells and owned
receivers consume that combined native magnitude once, subject to the integer
correction precision described above. All raw-source readers
and presentation offsets subtract this correction, together with cap/post-cap
offsets. `getOrdinaryElementalResistance` consequently returns only the matching
element's ordinary pool. No new transport, resolver, timer or defense roll.
Creature handling retains native attributes/resources and its previous scope.

Read-only breakdowns now expose ordinary resistance source contributions,
including Willpower, school perks, equipped contributions, mutations and the
remaining native sources. Resource maxima expose base, positive Fortify, actual
capacity penalty, foreign modifier and final maximum. These are presentation
metadata, not a second formula owner or new saved state.

Upstream audit: official Requiem commit
`1f775ddec0b7b98ff2d47d91080c6a5fbfb57793` stores
[ResistMagic](https://github.com/ProbablyManuel/requiem/blob/1f775ddec0b7b98ff2d47d91080c6a5fbfb57793/components/plugins/Requiem.esp/MagicEffects/REQ_Alch_ResistMagic%20-%20039E51_Skyrim.esm.yaml)
and [ResistFire](https://github.com/ProbablyManuel/requiem/blob/1f775ddec0b7b98ff2d47d91080c6a5fbfb57793/components/plugins/Requiem.esp/MagicEffects/REQ_Alch_ResistFire%20-%2003EAEA_Skyrim.esm.yaml)
as distinct actor values and
[fPlayerMaxResistance=90](https://github.com/ProbablyManuel/requiem/blob/1f775ddec0b7b98ff2d47d91080c6a5fbfb57793/components/plugins/Requiem.esp/GameSettings/fPlayerMaxResistance%20-%20007F05_Requiem.esp.yaml).
These records establish separate source pools and the upstream player cap;
the product above is our explicit damage-composition contract, not a formula
printed inside those records. Our existing actor-wide cap policy is unchanged.

Models cover independent caps/weakness, expiry, negative layers, special scope,
one receiver consumption, hidden offsets and current save/load without drift.
No balance/config values, registration, save schema, migrations or dependencies
changed. [Native acceptance and existing aggregate failures](../KNOWN_ISSUES.md#independent-resistance-layers--2026-11-08).

## Player regeneration during waiting and sleep — 2026-11-05

2026-11-08 regression repair — IMPLEMENTED / model TESTED, native recheck UNTESTED.
A property permission close/reopen can emit Rest -> Rest. The resource owner
must begin the first admitted snapshot even when the mode name does not change;
an active snapshot must survive repeated callbacks, including a capped native
heal. Consumed/cancelled callbacks cannot request another admission. This fixes
the modeled native +5 Health leak at Endurance50 with zero Health regeneration
(FAIL before/PASS after), while all three Requiem rates and flat effects retain
the existing rules below. No GMST, rate, effect, record or save format changed.

DECIDED / IMPLEMENTED. Each completed hour in the native Wait or Rest dialog
gives the player the same natural Health, Magicka and Fatigue recovery as
standing still for that duration. At Requiem's time scale of 10, one game hour is 360
simulation seconds. Health needs a regeneration source. Stunted Magicka blocks
natural Magicka recovery. The usual combat multiplier, perks, regeneration
penalties, maximum pools and remaining duration of temporary sources apply.
Flat Restore effects, including food, contribute their own points.

The existing player resource owner observes the dialog and corrects OpenMW's
hourly native restoration using the three live rate owners. Cancellation gives
credit only for hours actually advanced. The current-save format is unchanged.
The native “Until Healed” button still chooses the duration using the engine's
estimate. Every hour it advances uses the same Requiem recovery rule.
[OpenMW 0.51 rest implementation](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/actors.cpp)
and [verification](../KNOWN_ISSUES.md#wait-and-sleep-regeneration--2026-11-05).

## Creature Magic Resistance also protects against elements — 2026-10-27

Historical additive formula below is SUPERSEDED by
[independent layers](#independent-magic-and-elemental-resistance--2026-11-08).
Creature MR still protects from elemental damage, through its separate layer.

DECIDED / IMPLEMENTED; focused actual-owner/source/save models TESTED; native
gameplay UNTESTED. Creature handling now calls the same ordinary Magic-to-Element bridge
as Player/NPC before applying resistance caps. Each positive native Resist
Magicka source adds its raw magnitude to Fire/Frost/Shock Resistance through
the existing owned `magicFire`/`magicFrost`/`magicShock` ledger. The shared helper
excludes owned MR cap/post-cap corrections, so repeated updates/current loads
cannot feed corrections back into the source. Source changes/removal update the
same contributions rather than adding a second layer or multiplying damage.

Own elemental resistance and elemental weakness compose with the bridge before
the existing90% cap. MR overcap remains useful against elemental weakness, as
on humanoids. Weakness to Magicka retains the existing humanoid source policy;
this repair does not redesign that relationship. Example: a creature with50MR
and no other effects has50 Fire/Frost/Shock Resistance. Adding20 native Frost
Resistance produces70 Frost; adding50 Fire Weakness produces0 net Fire.

No derived Endurance/Willpower bonuses, new creature resource formulas, poison/
disease/paralysis changes, native Reflect, balance tuning, registration or save
schema change. Existing creature cap, absorption, Daedra normal-weapon handling
and biped equipped-resource branches remain. Current save/load uses the existing
owned correction fields; no old-save migration. Effects refresh through the
existing actor update, not a new synchronous pre-hit hook.
[Native checks](../KNOWN_ISSUES.md#creature-magic-resistance-and-spirit-bear-tags--2026-10-27).
[Scoped evidence](../data/animal_balance/20261027_defense_fixes.json).

## Maximum Magicka item penalty — 2026-10-25

DECIDED / IMPLEMENTED; actual pure/resource/regen models PASS, native gameplay
UNTESTED. Darksun introduces nonharmful `maxMagickaPenalty`, flat100, separate
from positive `maxMagicka`. Existing resource owner subtracts once and clamps
its signed contribution so total capacity never goes below0, preserving foreign
modifiers. Penalty changes capacity/clamps current only: removing it never
refills Magicka. Positive Fortify keeps its previous current-resource delta.

The existing ownedResourceModifier.magicka ledger stores the actual signed
applied contribution. A separate saved ownedMagickaFortifyBonus retains positive
source magnitude, preventing an already-worn Fortify bonus from being granted
again when the penalty changes or after current load. Base/foreign-source
changes at the zero floor recompute correctly. Other maximum resources,
regeneration formulas/rest multipliers and nonbiped behavior remain unchanged.
Player/NPC/biped use the same owner. No parallel writer, native attribute drain,
new timer or old-save migration. [Item](ITEMS.md#final-three-worn-shields-official-enchanted-scope-complete--2026-10-25).

## Worn regeneration penalties — 2026-10-21

DECIDED / IMPLEMENTED; real Player/NPC Health/Fatigue owner and pure-reader models
TESTED; native gameplay UNTESTED. Necromancer Amulet introduces two central,
nonharmful pure effects: `healthRegenerationPenalty` and
`fatigueRegenerationPenalty`. Their positive percentage magnitudes do not drain
attributes and are not reduced by wearer Magic Resistance. Existing percentage
regeneration owners apply `max(0, 1 - penaltyPercent / 100)` to the final rate.
50 halves regeneration;100 or more stops it without becoming resource damage.
Negative/missing magnitudes are neutral. There is no resource-130 condition.

Health suppression includes external regeneration sources and mutation Health
regeneration; without such a source the rate remains zero. Fatigue suppression
follows Endurance/item/mutation bonuses and the existing out-of-combat multiplier.
Native natural-Fatigue correction, full/dead/range gates, KO virtual debt/cap and
current-save ownership stay unchanged. Direct healing and flat Restore Fatigue
remain independent. Existing Character Sheet final rates use these same owners;
Health exposes `penaltyPercent`/`penaltyMultiplier`/`penaltyEffectId`, Fatigue runtime
exposes `fatiguePenaltyPercent`/`fatiguePenaltyMultiplier`.

Magicka's positive bonus continues to modify only base regeneration; Willpower
progression and FINAL out-of-combat Magicka/Fatigue x2 are unchanged. No new timer,
controller, persistent ledger or old-save migration.
[Item values and status](ITEMS.md#necromancer-amulet-unconditional-regeneration-tradeoff--2026-10-21).

## Fork native Silence joins the equipped modifier ledger — 2026-10-18

DECIDED / IMPLEMENTED / actual Player/NPC/Creature equipped-ledger/status-gate
and current-save models TESTED / native equipment timing UNTESTED. Fork's central
`passive` magnitude derives from its native CE Silence1 row. Existing authenticated
held-weapon lookup/cached origin and saved `applied` ledger now also own
`equippedWeaponSilence`. Add/remove only that native aggregate modifier; wearer
MR cannot erase it, foreign Silence survives, steady ticks/current load do not
stack it. Native equipment CE may coexist as another binary contribution without
amplifying Silence. No attribute formula, cap or other equipped resistance changes.

Use the existing0.1s update/processing-range contract, without inventory scanning,
new timer/controller/equip callback or secondary casting gate. Keening maximum/
current Magicka50 uses the existing Player/NPC pure-resource owner; Creature's
existing cap-only resource behavior remains. No old-save import or migration.
[Item contract](ITEMS.md#fifth-ten-reviewed-unique-melee-weapons--2026-10-18).

2026-10-16: static balance inputs now share one ordinary canonical table within
each GLOBAL/actor script container. Derived attributes, bonus snapshots and
modifier ownership remain live and local to their existing systems; no stat
cache or cadence change. [Implementation contract and validation](COMPATIBILITY.md#static-inputs-per-script-container--2026-10-16).

## One live source scan for damage reductions — 2026-10-15

IMPLEMENTED / bounded-work and actual consumer models TESTED / native active
protection gameplay UNTESTED. `pure_bonuses.getDamageTakenReductions` enumerates
current native spells/effects once for all seven reduction kinds, then queries
their current aggregate magnitudes through one effects handle. Each source keeps
its own magnitude/order and multiplicative contribution; unmatched aggregate
modifiers remain an additional source. Positive scanned sources still count when
the aggregate is zero. Public standalone readers and mutable breakdowns retain
their behavior. Spell Armor appends its existing self-only live source, including
its separate current armor/perk/equipment checks. No cross-frame cache, formula,
polling, balance or save change.
[Performance evidence](../KNOWN_ISSUES.md#periodic-gameplay-freeze--2026-10-15).

## Carry helper imports on the player path — 2026-10-15

IMPLEMENTED / focused cold-context and attribute models TESTED / native carry
gameplay UNTESTED for this change. `attribute_effects` loads `armor_weight` only
inside its existing player-only carry replacement and Character Sheet paths.
NPCs/creatures retain their current carry behavior without loading equipment
metadata for an unused helper. Player correction, modifier ownership, public
breakdown, update cadence, balance and current-save state are unchanged.
[Recurring-freeze evidence](../KNOWN_ISSUES.md#periodic-gameplay-freeze--2026-10-15).

## Live bonus reader allocation reduction — 2026-10-15

IMPLEMENTED / focused models and native idle performance comparison TESTED /
active-buff native gameplay UNTESTED. The existing `pure_bonuses.get(actor, ...)`
accepts optional result field names. With none, it still returns the complete
24-field mutable breakdown. Every call obtains current effects once; requested
movement/attack readers avoid building unrelated native effect results. There is
no cached actor handle/result between calls and no delayed effect refresh.
Aliases remain additive; slows retain strongest-source selection, unscanned
modifiers, current MR/Weakness and existing clamping. Maximum-resource, carry and
multiplicative protection rules stay with their existing owners. Invalid/missing
effects remain neutral; a misspelled requested field raises an error.

Movement, shared physical animation speed, player attack tempo and attack Fatigue
request only consumed fields. No formula/config/save/localization change.
[Performance evidence and unresolved stalls](../KNOWN_ISSUES.md#periodic-gameplay-freeze--2026-10-15).

## General rule

Характеристики должны давать выраженную специализацию, но не должны автоматически влиять на всё подряд.

Не добавлять новые эффекты характеристикам без отдельного дизайн-решения.

## Developer startup carry headroom

DECIDED / IMPLEMENTED / syntax and existing carry regression TESTED / native gameplay UNTESTED. The active cumulative starter contributes +50,000 player carry weight through `magic.alteration.testBootstrap.debugCarryWeightBonus` and the existing `attribute_effects` bonus pipeline. It has no timer, does not change Strength, and uses the same owned Feather/Burden correction and Character Sheet/Inventory Extender capacity as other carry sources. Current save/load retains the owned correction without accumulating the bonus. Both previous equipment/Marksman test fixtures stay disabled.

Retain this setting across test-focus changes until the user explicitly ends mod testing. It is developer configuration and does not alter the FINAL Strength progression below. See [canonical decision](../DECISIONS.md) and [pending native check](../KNOWN_ISSUES.md).

## Developer startup Health pool — 2026-10-15

DECIDED / IMPLEMENTED / focused startup/resource-owner model and2 syntax targets
TESTED / actual OpenMW startup UNTESTED. At user request, the active cumulative
starter now applies the existing `requiem_test_max_health` pure effect for combat
testing: +10,000 maximum and current Health for3,600s. A100-HP character therefore
has10,100 current/max HP. Central `magic.alteration.testBootstrap` enables it via
`grantMaxHealthTestEffect`/`maxHealthTestSpellId`; magnitude/time remain in the
existing `pureBonuses.testSpells.maxHealth` definition. The prior Magicka pool
and the new Health pool use the same starter helper and existing maximum-resource
owner, retaining standard expiry/current-save behavior and existing RU/EN names.
No base-stat progression change, invulnerability, new content record or migration.
For the current high-HP hound test, compare per-hit Health loss; the earlier100-HP
two-hit lethality/percentage-of-Health Impact checks require disabling this grant.
[Pending native checks](../KNOWN_ISSUES.md#startup-health-pool--2026-10-15).

---

## Human fist Strength tuning — 2026-10-29

DECIDED / IMPLEMENTED;2 Lua syntax checks and2 focused models TESTED / PASS;
native balance feel UNTESTED. User approves reducing ONLY the derived Strength
flat H2H bonus fivefold: handToHandFlatBonusAtAnchor50→10 at Strength80.
Keep threshold40, shared anchor80 and the square-root curve. Above40:
bonus =10 * sqrt((Strength−40)/(80−40)); at/below40 it is0. This preserves the
FINAL flat-bonus direction; no native Strength scaling is restored.

At Strength80 the bonus is10; at100 it is12.24745. With the existing neutral
Health base12.5 and Power×1.5, fists deal22.5/33.75 at80 and24.74745/37.12117
at100 before armor/block/difficulty, without racial/equipment/spell bonuses.
For comparison, Steel Dagger at Agility100 gives45.04280/67.56419 on its best
Thrust: fists are about55% of that same-mode damage. At Strength30 fists remain
12.5/18.75. Explicit item/spell flat H2H and percentage sources, weapon Strength
bonus48%, carry bonus60 and other attributes remain unchanged. Attribute UI reads
the same derived helper automatically. No native record, new state or migration.
[Health-only owner](COMBAT.md#human-fist-health-damage--2026-10-29).

## Strength — FINAL

Strength влияет на melee damage для всего оружия ближнего боя, кроме Short Blade.

Short Blade относится к Agility.

Strength заменяет vanilla STR damage scaling для применимого melee weapon damage.

Дополнительные функции Strength:

- Carry Weight;
- flat bonus к Hand-to-Hand damage.

Ориентир carry bonus:
примерно +60 carry при высокой Strength, по духу Skyrim Requiem.

Armor Penetration от Strength не увеличивается.

---

## Endurance — FINAL

Endurance влияет на:

- сопротивление Common Disease;
- сопротивление Blight Disease;
- сопротивление Poison;
- естественное восстановление Fatigue/Stamina;
- скорость восстановления Stamina.

Базовая Выносливость также определяет переносимость алкоголя. Каждое постоянное
очко поднимает порог тяжёлого опьянения на единицу. Порог равен 45 плюс базовая
Выносливость, средняя и сильная стадии начинаются на одной и двух третях этого
значения. [Стадии и дозы](FOOD_AND_ALCOHOL.md#alcohol-severity--current-accepted-balance).

Vanilla END-компонент natural Fatigue regeneration заменяется системой Requiem.

Ориентиры, использовавшиеся при балансировке:

около 400 HP:
- ~43% disease resist
- ~47% poison resist

около 300 HP:
- ~35% / ~35%

около 250 HP:
- ~30% disease
- ~28% poison

Это ориентиры баланса, а не обязательная жёсткая таблица, если текущая реализация использует непрерывную формулу.

---

## Agility — FINAL

Agility влияет на:

- ranged weapon damage;
- Short Blade damage.

Short Blade специально исключён из Strength scaling.

Ammo damage должен отображаться отдельно от weapon damage там, где UI показывает подробные характеристики оружия.

---

## Speed — FINAL

Speed влияет на movement speed.

Sprint:
- активируется отдельной клавишей;
- увеличивает скорость движения;
- увеличивает Fatigue drain.

Sprint сам по себе не должен вводить отдельную RUN animation requirement.

Inventory weight не участвует в movement penalty.

Штраф надетой брони описан отдельно в MOVEMENT.md.

---

## Intelligence — FINAL

В обычном gameplay scaling Intelligence влияет ТОЛЬКО на Spell Cost Reduction.

При создании персонажа Intelligence может участвовать в расчёте стартовой Max Magicka.
После создания персонажа Intelligence не увеличивает Max Magicka.

Intelligence НЕ влияет на:

- Max Magicka после создания персонажа;
- spell magnitude;
- spell damage;
- cast chance;
- magicka regeneration;
- Magic Resistance.

Использовавшаяся Requiem-equivalence scale:

6 × INT − 80

Не расширять влияние Intelligence без отдельного дизайн-решения.

---

## Willpower — FINAL

Willpower отвечает за Magicka regeneration и увеличивает Magic Resistance.

2026-11-08 casting gate — DECIDED / IMPLEMENTED / scoped models TESTED:
Willpower's percentage-regeneration contribution pauses with the full natural
Magicka pipeline while preparing/holding/releasing a cast or channeling. Flat
restoration remains active. No Willpower curve, MR or combat/rest multiplier
change. [Contract](MAGIC.md#percentage-magicka-regeneration-during-casting--2026-11-08).

Planning equivalence:

Magicka-equivalent = 6 × Willpower − 80

Базовый ориентир:
около 0.3% magicka regeneration в бою без бонусов.

Первый заметный bonus threshold соответствует примерно Magicka 105.

До ~100 Magicka-equivalent используется baseline progression.

Предметный bonus "magicka regen %" должен умножать только базовый regen component,
а не attribute-driven component.

Целевой endgame combat regen:
примерно 4–5% с топовым снаряжением.

Вне боя Magicka и Stamina восстанавливаются в 2 раза быстрее.
Текущий `outOfCombatMultiplier = 2.0` является намеренным поведением (`FINAL`).

NPC не обязаны иметь ту же нормализацию Willpower, что игрок:
NPC могут иметь более высокий magicka regeneration.

Magic Resistance рассчитывается Requiem derived attribute system
и применяется как обычный Resist Magicka.

Design decision: `FINAL`. Implementation status: `IMPLEMENTED`.
Не считать эту реализацию `TESTED` без отдельного подтверждения теста.

---

## Personality — disposition root curve — 2026-11-08

DECIDED / IMPLEMENTED. The user accepts the proposed square-root curve with
threshold30 (explicitly retaining the common threshold rather than25), shared
anchor80 and, after the accepted stronger-bonus revision, +50 disposition at
that anchor (superseding +25). There is no penalty at/below30,
including racial starting Personality25. Above30:
`50 × sqrt((modified Personality - 30) / (80 - 30))`.
The exact root remains in the pure breakdown; the native contribution is rounded
to the nearest whole point, with halves up. Thus31→7,35→16,40→22,50→32,60→39,
80→50,100→59. This integer is also the displayed bonus. All balance values live in
`balance_config.derivedAttributes.personality`; the existing root helper is reused.

The owned addons override only `fDispPersonalityMult` to0, removing the engine's
linear Personality term. No engine patch or external-mod edits are required.
The GLOBAL attribute publisher reads actual modified player Personality on every
update, including paused dialogues, and publishes changed whole-point bonuses
to active NPCs and immediately on activation/player addition. The existing
actor-local `attribute_effects` owner applies only its additive `Charm` aggregate
portion and saves its integer ledger with the other derived effects. It creates
no spell, timer, dispellable source or magical Charm exemption. Player/Creature
receive no such aggregate bonus. NPC base disposition, quest/script/gift/insult
changes, genuine Charm and the player's actual attribute remain independent.
Current-version save/load restores the ledger without applying it twice; inactive
NPCs refresh when activated. A later nonzero `fDispPersonalityMult` override is a
configuration conflict: remove the owned root-curve term, report once in the log and show
Unavailable rather than silently stacking two curves.

Native race/faction/crime/disease/drawn-weapon terms, final integer disposition
and0..100 limits remain. The real resulting relationship is consumed by native
replies and our existing Speechcraft/trade calculations; there is no separate
price-only bonus. Character and optional Stats Window share one read-only
presenter and show only «Влияние на отношение: {value} п.» / "Effect on disposition:
{value} pts.". No formula/coefficient prose is appended to that line. Aggregate
presentation offsets hide our non-spell portion without hiding real Charm.
Telvanni Bug Musk now supplies a separate targeted30-point bonus, not Personality.
The shared publisher event v2 includes `bugMuskBonus`, qualified through the
existing native-sex predicate; the local owner saves `bugMuskDisposition` and
sums both owned offsets only for hiding their non-spell Charm aggregate. Native
marker presence caps the perfume term before potion-priority normalization;
same/unknown sex receive0. Its600s lifetime/reapplication is owned by native
active spells and the existing potion-priority slot, never by an attribute timer.
[Perfume contract](ALCHEMY.md#telvanni-bug-musk--opposite-sex-disposition--2026-11-08).
Nov8 artifact follow-up: pure `dispositionBonus` is added to the publisher's
root correction, rounded to whole points. The existing `personalityDisposition`
ledger now owns this combined root+direct term, without a new ledger/event
version/save schema. Moon-and-Star supplies30; both/unknown NPC sexes qualify.
The root/tooltip still reports only actual Personality. A conflicting native
GMST suppresses only the root term, while direct item bonuses remain active.
Presentation offsets hide the combined correction and retain genuine Charm.
[Artifact contract](ITEMS.md#blinding-speed-and-moon-and-star-without-attribute-boosts--2026-11-08).
Other planned Personality functions remain DEFERRED.

Latest +50-at80 balance: IMPLEMENTED / four focused math/owner/publisher/save/
presentation/Character/Perks models and five changed-Lua syntax checks TESTED /
PASS. Prior broader defense/Charm/social consumer models passed. Earlier
isolated native OpenMW mechanics checks at +25-at80 TESTED / PASS:
actual disposition at25/30/31/35/40/50/80, foreign aggregate Charm+7/removal,
base disposition+5 and a real current-version save/reload preserve independent
contributions. The new +50 balance has not been retested in native OpenMW;
native Character appearance and real spell-cast acceptance remain UNTESTED.
See [known issues](../KNOWN_ISSUES.md#personality-disposition-curve--2026-11-08).

---

## Luck — removed from owned choices — 2026-11-08

DECIDED / IMPLEMENTED; scoped models TESTED / PASS, native UI acceptance
UNTESTED. The user's request supersedes the former deferred thieving-role plan.
There are7 active player-facing attributes. Luck is absent from Character,
optional Stats Window rows, class favored choices, race preview, level rewards
and actor-inspector attribute lists. The progression owner rejects Luck in
class drafts and reward transactions; native class defaults cannot reintroduce
it as a favored choice. Remove its owned label/description and native-description
override. No new Luck purpose, perk, investment or old-save migration.

Native OpenMW's eighth field remains in engine records and raw development
data. This task does not zero it, rewrite crime reporting or remove every
native contribution. Ordinary RACE data and numerical balance are unchanged.
Residual native influence remains OPEN for a separate mechanical decision:
standard crime awareness still uses attributes, as already documented in
[Stealth](STEALTH.md). The initial audit wrongly presented dormant native
elemental-shield retaliation as an active owned feature. Cloaks use those
effect IDs for presentation; the old retaliation adapter concerns actual native/
foreign shields. Owned ingredient tasting reveals and applies slot 1 using the Requiem profile. The native
ingredient formula is a passthrough for sources outside the owned catalogue,
not the owned brewing or tasting mechanic.

All seven canonical attribute explanations now state their current function,
including Personality's disposition role, without game names/comparison prose
or missing-feature disclaimers. [UI/description contract](UI.md#functional-skill-and-attribute-descriptions--2026-11-08),
[native acceptance/residual questions](../KNOWN_ISSUES.md#functional-descriptions-and-hidden-luck--2026-11-08).
