## Драгоценные камни и порошки — 2026-12-06

IMPLEMENTED. Кузница измельчает 12 обычных камней. Из Morrowind используются алмаз, рубин, изумруд и жемчуг. Из OAAB — аметист, чёрный жемчуг, гранат, сапфир и топаз. Из Tamriel Data — обычные нефрит, оникс и лунный камень. Один камень даёт четыре порции порошка. Этот список заменяет октябрьский набор из 17 видов во всех рецептах, таблицах добычи и тестовой выдаче Requiem.

| Порошок | Свойства по порядку открытия (сила) |
|---|---|
| Нефрит | Сопротивление огню (3), увеличение здоровья (2), стойкость (2), восстановление здоровья (1) |
| Оникс | Сопротивление яду (3), сопротивление магии (2), стойкость (2), поглощение заклинаний (1) |
| Лунный камень | Восстановление магии (3), регенерация магии (3), сопротивление холоду (2), увеличение магии (2) |

Проверка двухкомпонентных чистых зелий высшего качества для обычных ингредиентов Morrowind и наших порошков при открытых свойствах даёт 10 сочетаний для здоровья, 7 для магии и 14 для запаса сил. Исходные камни классифицируются как ресурсы. Названия новых камней и порошков доступны на русском и английском. Предметы и размещения самих внешних библиотек сохраняются.

## Анимация употребления зелий

IMPLEMENTED. Нативное событие `onConsume` у персонажа запускает жест продолжительностью 2,2 секунды. Персонаж поднимает открытый флакон, наклоняет его у губ и опускает руку. Пять стандартных флаконов открываются для жеста и сохраняют размеры корпуса в мире. Для заменённых и незнакомых моделей показывается модель из записи употреблённого предмета. Скума и оружейные яды исключены. Для еды, выпивки и телваннийского мускуса действуют [отдельные жесты](FOOD_AND_ALCOHOL.md#анимации-еды-выпивки-и-духов). Расход, применение эффекта и звук питья обслуживают существующие системы.

Одна рука воспроизводит собственный KF Requiem. С убранным оружием персонаж пьёт правой рукой, с обнажённым оружием выбор руки учитывает хват. Если заняты обе руки, обычное оружие проходит существующую анимацию убирания и возвращается в боевую стойку, пока в слоте тот же предмет. С занятыми руками и призванным оружием жест пропускается, чтобы сохранить привязку. Текущий жест прекращается при атаке, смене снаряжения или перспективы. Инвентарь и горячие клавиши «Избранного» допускают следующее употребление после завершения жеста. Повторные нажатия пропускаются. При досрочном прерывании оставшееся время жеста отсчитывается по времени симуляции и сохраняется при загрузке. После загрузки временный флакон убирается и восстанавливается стойка для того же убранного оружия.

Пакет содержит клипы первого и третьего лица для гуманоидов и зверорас. Для просмотра собственного жеста в установке с Consuming Animated отключить `Consuming Animated.omwscripts` и перезапустить OpenMW. Если его публичный интерфейс сообщает об активной анимации, Requiem уступает ему показ.

TESTED — модельные Lua-проверки, чтение KF/NIF средствами OpenMW и внеигровая примерка на женском Robert. UNTESTED — воспроизведение в игре. [Предпросмотр движения](../assets/potion_drink/potion-drink.webp).

Проба алхимического ингредиента использует отдельный жест свободной рукой (`rqtasteright` / `rqtasteleft`, 1,76 с). Общий контроллер показывает мировую модель только после подтверждения расхода одной единицы. Расход и открытие первого свойства остаются в системе алхимии. [Пример с комуникой](../assets/potion_drink/ingredient-taste.webp).

## Действие съеденного ингредиента

DECIDED / IMPLEMENTED — 2026-12-06. После расхода порции персонаж получает первое свойство из матрицы Requiem. Первая проба также открывает это свойство. Знание, навык алхимии и качество ингредиента не влияют на силу пробы. Инвентарь и клавиши «Избранного» передают подтверждение в один обработчик.

За основу берётся профиль уценённого зелья или яда. Коэффициент `alchemyMvp.ingredientTasteMultiplier` равен 0,5. У числовых эффектов сохраняется длительность. Например, комуника даёт +5 к максимуму магии на 300 с, рубраш — 5% сопротивления яду на 60 с. Для полуцелой величины используются соседние целые границы OpenMW. У смолы это диапазон 1–2 здоровья/с на 20 с со средним 1,5. У временных свойств без числовой силы вдвое короче длительность, включая 0,5 с паралича до учёта защиты. Мгновенные лекарства снимают соответствующее состояние целиком.

Одинаковые полезные свойства обновляются. Более сильное зелье получает приоритет. Ядовитые свойства применяются к самому персонажу через обычное сопротивление яду и совместимы с излечением от отравы. TESTED — модельные проверки всех первых свойств, очереди применения, повторной пробы и загрузки состояния. UNTESTED — проверка в игре.

## Unique melee potions — 2026-11-08

DECIDED / IMPLEMENTED; focused LOAD/Combat/compatibility models TESTED / PASS;
native gameplay and quest acceptance UNTESTED. Exact `p_sinyaramen_unique` and
`p_quarrablood_unique` replace their native Strength20/50 with shared pure
`allMeleeDamage`20%/240s and50%/300s. At the user's correction, match our ordinary
damage-potion lifetimes:20% quality lasts240s; Quarra keeps its special50% and
uses the exclusive300s lifetime. These configurable TEST values are in
`alchemyMvp.uniquePotionOverrides`. The existing Combat pipeline covers
all nine melee weapon types, including Short Blade, and unarmed physical base
damage; ranged/spell/enchantment damage and raw attributes remain independent.

Extend the existing special potion LOAD owner and Reqtificator special plans.
Only effects change; native IDs, names, art, scripts, value/weight/flags and world
or dialogue acquisition remain. Respect compatibility deletion skips and missing
sources. Keep protected identities outside ordinary alchemy recipes, aliases,
normalization, mixing and tier priority; native drinking/timers/stacking and
current native effect save/load remain. No added effect/controller, registration,
engine/dependency edit, native master edit or old-save migration. Existing RU/EN
all-melee text and icons describe the payload in inventory and Active Effects.

The user defers both Tribunal Fabricant Elixirs: retain native Speed10/10s on
Verminous and Strength10/10s on Hulking until later DLC work. The refreshed audit
clears these two base-game quest bottles and leaves304direct raw-attribute item
findings, including those two deliberately deferred official sources.
[Native checks](../KNOWN_ISSUES.md#unique-melee-potion-native-checks--2026-11-08).

## Skooma euphoria and finite withdrawal — 2026-11-08

DECIDED / IMPLEMENTED; focused automated models TESTED / PASS; native gameplay UNTESTED.
The user accepts roughly the official Skyrim Requiem6.0.3 bonuses, replacing
Morrowind Skooma's raw Strength/Speed buffs and Intelligence/Agility penalties.
The user's latest correction makes **lethargy last 30 minutes of ordinary
gameplay**, using 1800 effect seconds. Pauses freeze the timer; waiting/sleeping
advance it like ordinary effects (skipped game seconds / current time scale).
This supersedes the earlier 30-game-minute instruction. Euphoria remains 300s.

Exact potion_skooma_01 retains its identity/name/art/script/economy/acquisition.
The existing potion LOAD owner gives it one inert300simulation-second euphoria
marker. The shared pure reader gates fixed bonuses by marker presence, never
summed magnitude: movement25%, attack speed25%, unarmed damage50, max Health50,
max Fatigue500. Existing movement/attack/resource owners apply/remove them;
no raw attribute or skill adjustment, new recipe or native payload executes.
The existing potion-priority owner gives this exact special bottle one slot,
including when ordinary priority is disabled, preserving native deferred-add/
removal receipts and current saves. Re-dosing refreshes300s without additive
bonuses/time, suppresses the current withdrawal and starts one fresh withdrawal
when euphoria ends. Dispel/removal of euphoria starts that finite withdrawal.

The existing priority owner saves the phase/remaining time. A shared pure
skooma_rules helper projects ordinary effect time through both phases and
skipped game hours. Natural Magicka/Fatigue regeneration is reduced
by100%; the TEST balance default for native Khajiit is50%. Flat potion/spell/
perk restoration and Health regeneration are independent. The existing native
Wait/Rest compensation forecasts both phase boundaries within a skipped hour,
including coalesced skips; sleep does not instantly clear the state or restore
Health natively. Current-version load reanchors clocks without replaying a drink,
refilling, stacking or reapplying native buffs. No old-save migration.

Common Active Effects/HUD statuses expose five separate euphoria bonuses, each
with its existing neutral effect icon, configured value, Potion source and the
same countdown/bar. The private native carrier and its aggregate are hidden in
both views. The single carrier still owns gameplay atomically: this presentation
does not add five native sources, stack bonuses or introduce separate timers.
Adverse Lethargy uses the existing neutral Stamina icon, normal/Khajiit strength
and an ordinary mm:ss countdown. The real public `RequiemPotionPriority`
interface supplies UI and regeneration; the previous nonexistent interface name
is corrected, and tests bind the actual registration. Stats tooltips name the
actual withdrawal reduction. Skyrim hallucination visuals are not ported.

Inventory presentation keeps Skooma's original bottle with no effect glyph
overlays, like alcohol. The shared item-art resolver applies this policy to
inventory, exchange, Favorites and item cards; ordinary potion overlays remain.
Its shared inventory effect formatter expands the inert marker into the five
bonuses on separate lines, euphoria duration, subsequent lethargy duration and
both normal/Khajiit regeneration penalties, plus refresh and flat-restore rules.
All values come from the existing balance config; RU/EN describe the bottle's
full gameplay payload rather than the carrier magnitude. Focused formatter,
inventory/card, active-effect and icon models TESTED / PASS; native wrapping
UNTESTED. Records, icons, gameplay and save ownership are unchanged by this text.

Config: alchemyMvp.skooma (300/1800 effect-seconds,25/25/50/50/500 bonuses,100/50
penalties). No engine patch/dependency/master/script edit or new registration.
Reqtificator special policy retains compatible foreign presentation/scripts.
The item remains excluded from ordinary normalization/food/alcohol/ingredients;
existing special test-starter acquisition stays. [Native checks](../KNOWN_ISSUES.md#skooma-native-phase-verification--2026-11-08).

# Alchemy

## Reqtificator potion compatibility — 2026-11-08

DECIDED / IMPLEMENTED. Existing exact catalogue/alias identities now participate
in the same Reqtificator as equipment. Generated native winners and shared
LOAD preservation retain foreign art/scripts/flags while the current
catalogue still owns mechanics/economy/names. Foreign renames never replace a
managed potion's authored name; a rename alone does not retain an alias ID.
Foreign customized aliases keep their
inventory ID, using existing alias effect priority; scripted aliases/targets
and deleted targets skip conversion. Hidden poison payloads and new mixtures
retain no template quest script; real bottle templates remain unchanged.
No new mapping for arbitrary foreign IDs, numeric balance, brewing,
stacking/quantity or save-state owner. Models pass; native acceptance UNTESTED.
[Full contract](REQTIFICATOR.md#potion-and-scroll-preservation--2026-11-08).

## Telvanni Bug Musk — opposite-sex disposition — 2026-11-08

DECIDED / IMPLEMENTED. Replace the exact native `potion_t_bug_musk_01` effect
(+40 Personality for60s) with +30 real disposition toward the player for NPCs
of the opposite native sex. Same/unknown sex and Creatures do not qualify.
The latest duration instruction supersedes60s:600s /10 minutes, equal to cooked
food/bread (`food_effects_data` marks bread cooked; cooking.cookedDurationSeconds
is600). Reapplication refreshes the full600s, never magnitude or additive time.

Use `alchemyMvp.telvanniBugMusk` for item/effect IDs and all numeric balance.
The existing potion LOAD owner replaces only this bottle's effect, retaining
its name/model/icon/weight/value/script. The localized inert custom effect
inherits existing Charm art, has a native duration and cannot be enchanted or
spellmade. No Fortify Personality or native Charm is applied to the player.
The item remains protected from ordinary potion normalization and does not
become an ingredient effect, recipe, ordinary catalogue line or alcohol/food. Inventory
presentation now labels this exact record «Духи» / Perfume. This is a display
subtype only: keep its native Potion type and `potions` category/tab, including
both exchange panes; it does not introduce a new tab or consumption rule.

The existing potion-priority owner has one explicit fixed special slot, using
its current deferred-add/removal receipts, same-strength replacement and save
ledger. This slot remains exclusive even if ordinary beneficial priority is
disabled. Native active spells own duration, expiry and save/dispel; repeated
native sources are normalized into one30-point/600s source. The existing GLOBAL
disposition publisher reads marker presence rather than summed magnitude,
uses the shared native sex predicate and sends a separate bonus to each NPC.
Thus even a queued unnormalized pair cannot give60 relation points. The existing
NPC-local attribute owner saves/applies only its own `bugMuskDisposition` Charm
aggregate portion, separate from Personality, genuine Charm and base relation.
Refresh/expiry/source removal, pause, activation and current saves reuse those
owners; presentation offsets hide only the non-spell correction. Native final
relationship still caps at100; existing dialogue and trade consumers see it.

RU/EN LOAD, actual priority/queue/save, opposite-sex publisher/owner and ordinary
potion/Charm/social consumers TESTED / PASS (11 focused Lua models;9 changed-Lua
syntax targets). Final600s native OpenMW checks TESTED / PASS: real opposite-sex
relationships, one30-point/600s source after double reapplication, unchanged
Personality, foreign Charm and actual save/reload/removal. Native icon/text fit
and actual UseItem/drinking-animation acceptance remain UNTESTED;
[status](../KNOWN_ISSUES.md#telvanni-bug-musk--2026-11-08).
No engine/external dependency edits, addon rebuild or old-save migration.

## Mixing finished bottles — 2026-11-03

DECIDED / IMPLEMENTED. Alchemy Fundamentals unlocks the entry menu at a world apparatus and when using a carried apparatus. Choose ingredient brewing or bottle mixing before the laboratory and its apparatus window appear. The mode stays selected until the laboratory closes. Using an apparatus without the perk shows the localized requirement and keeps a personal inventory open. Choose two equal-quality catalog potions, poisons or recognizable crafted mixtures. Two copies can come from one stack. Two identical single effects upgrade one tier, subject to the existing potion/poison perk and apparatus ceilings. Fixed cures and Exclusive bottles have no higher tier. Other mixtures retain the input quality and skip repeated effects. The first bottle takes precedence when the union exceeds three effects. The preview shows the retained contents before two bottles are consumed for one result.

For ingredients, consider each distinct unlocked common property in order of its first occurrence across selected ingredients and their slots. Only the first three matches contribute to the result, its quality, price, classification and discoveries. The pre-brew estimate uses known properties only. Entirely adverse results coat weapons, and mixtures containing beneficial effects can be drunk. Newly brewed mixtures use the existing cache and save handling. [Verification](../KNOWN_ISSUES.md#bottle-mixing--2026-11-03).

## Five-minute potion effects — 2026-11-03

DECIDED / IMPLEMENTED. Health regeneration, carry weight and the three maximum-resource bonuses last 300 seconds from Bargain through Exclusive. Quality governs magnitude. Each component of a newly brewed mixture takes its own duration from its canonical bottle. The numeric table below includes this revision. Stock OpenMW 0.51 verified all 25 bottle durations.

## Laboratory entry and result card — 2026-11-02

IMPLEMENTED / entry and brewing TESTED on stock OpenMW 0.51. Opening from an apparatus or the world acquires an empty Interface mode immediately through addMode. The first frame can now distinguish an open laboratory from a closed one. The result uses the [inventory-style card](UI.md#inventory-and-crafting-item-cards--2026-11-02) with known effects and their magnitudes/durations. Unknown mixtures retain their existing disclosure rules.

## Selected ingredient panel — 2026-10-30

DECIDED / IMPLEMENTED; actual controller/shared layout models TESTED / PASS;
native appearance/input UNTESTED. Add a fixed selected-ingredient area between
the inventory/effect choices and potion result, matching smithing ingredient
areas. Up to four rich rows in two columns show icon, name and required1/owned
count. Build from the complete inventory list so effect filters never hide
existing choices. Clicking a selected card removes it through the existing
chooser; pending/stale callbacks cannot alter selection. Clear is in this
area’s header. Empty selection uses the existing selection guidance.

Keep the right apparatus companion and current brewing/knowledge/save owners.
Adapt visible inventory rows to logical space; at800×600 the main window is
454×539 with2rows, at960×540 it is556×506 with1row. Normal-height views keep5rows.
2026-11-08 result reading-space refinement IMPLEMENTED / actual layout and
knowledge/availability models TESTED / PASS; native new appearance UNTESTED.
The former80px result now targets260px when the logical layer can fit the form,
with its area growing by the same amount and recipe rows taking the residual.
Compact layers preserve80px minimum and native scroll access. A ten-known-fact
result fits without scrolling on the regular1600x900 model; knowledge secrecy,
selected ingredients and apparatus owner remain unchanged. Header is RU/EN. No balance/state rules
or new registration. [UI](UI.md#alchemy-selected-ingredient-panel--2026-10-30).

## Right-side apparatus selection — 2026-10-30

DECIDED / IMPLEMENTED; actual controller/shared layout models TESTED / PASS;
native appearance/input UNTESTED. Move
the apparatus selector to an always-visible right-side companion window with
its four type tabs, rich item rows and shared hover details. The main window
remains interactive; selection changes its existing quality preview immediately.
Retain recipe/knowledge/nearby-tool rules and current knowledge save state.
Correct screenshot091's clipped «Кальцинатор» by reserving a wider centered tab
and reducing caption padding. Full RU/EN names remain; only compact apparatus
headers reduce font size, while ordinary panes retain17/14px. Actual shared and
controller label/layout models TESTED / PASS; native corrected rendering UNTESTED.
[Presentation contract](UI.md#crafting-companion-tool-windows--2026-10-30).

## Apparatus selection subwindow — 2026-10-30

Centered modal presentation is superseded by the companion window above.

DECIDED / IMPLEMENTED; actual controller/shared layout models TESTED / PASS;
native appearance/input UNTESTED. Move apparatus
selection from four inline columns into a separate shared-style tabbed subwindow.
One tab per tool type shows icon/name/quality rows and full item hover data.
Main selected-tool cards open the corresponding tab. Selection remains immediate;
returning to brewing keeps ingredients and selected tools. No new apparatus
roles, tier formulas, brewing mode or save migration.
[UI contract](UI.md#alchemy-apparatus-subwindow--2026-10-30).

## Unified brewing and mixed potions — 2026-10-30

DECIDED / IMPLEMENTED; scoped brewing/content/consumption models TESTED / PASS;
native gameplay UNTESTED. This supersedes the manual mode filtering below.
Gather all unlocked common supported effects. effectCatalog.resultKind is shared
by client and authority: all harmful means weapon poison; at least one beneficial
effect means drinkable potion with its adverse effects retained. Ignore any supplied
craftKind request. The complete result kind chooses the existing potion/poison
perk cap; the single final tier still takes the weakest ingredient/apparatus cap.
UI kind/name/value/preview tier use only known groups, including their own perk
cap, so unknown positive or adverse matches cannot leak through result metadata.
All applicable common effects are discovered on successful brewing as before.

potion_balance_rules shares canonical multi-effect composition and exact tier
recognition with the existing consumption owner. Mixed drink prices use beneficial
effects only and the existing additional-effect multiplier/rounding; pure poison
and positive prices remain unchanged. Existing 153 catalog bottles remain; add
15 internal active poison counterparts, never distributed as inventory bottles.
Mixed recipes retain inert selectors so their adverse payload has not already
passed native resistance when the priority owner processes consumption.

The same potion_effect_priority_player splits beneficial components under the
existing strongest/equal-refresh rules, then submits each adverse component once
per consumed source. Native Poison resistance applies once; absorption/Reflect
are bypassed as for existing contact poison. Paralysis includes the shared
zero-Poison Cure witness and uses the existing native knockout owner. Preserve
accepted nil-return additions; failed submissions retry individually through saved
pendingAdverse receipts without replaying accepted siblings. Disabling beneficial
priority leaves native positive sources intact but still applies adverse components
once. Pure weapon poisons and external/quest/drink sources are excluded. No
new consumption controller, damage formula, perk numbers or save migration.

The window uses effect tabs and, after the later refinement above, an apparatus
selection subwindow with shared selection/scroll/tooltip controls; the mode toggle
is gone. Presentation details
and native acceptance are in [UI](UI.md#alchemy-tabs-and-vertical-tools--2026-10-30)
and [KNOWN_ISSUES](../KNOWN_ISSUES.md#unified-alchemy-and-tool-lists--2026-10-30).

## Apparatus use closes inventory — 2026-10-29

IMPLEMENTED; actual laboratory controller model TESTED with mocked APIs; native
UNTESTED. Inventory apparatus use explicitly clears the previous UI mode before
opening the empty Interface host, so an already-open inventory is dismissed.
The existing preferred apparatus, brewing rules and world entry remain unchanged.
[Shared entry contract](UI.md#inventory-crafting-entry-points--2026-10-29).

## Serpent weapon poisons — 2026-10-28

IMPLEMENTED / scoped models TESTED / native UNTESTED; numbers TEST / NOT FINAL.
Serpent25% strengthens damage magnitude or paralysis duration once when coating,
rounded to native integers, with one extra charge after Poison Practical. Proc
cache includes strength; paralysis witness follows enhanced duration. Shared
application handles inventory, quick-key and interface routes; saved coatings
retain captured strength/spent charges. Bottle price, crafting and immunity stay.
[Rules](BIRTHSIGNS.md#ритуал-и-змей).

## Poison paralysis causes native knockout — 2026-10-27

DECIDED / IMPLEMENTED;13 scoped Lua models PASS; basic Player Scrib native
knockout cycle TESTED. The user requests a fall from poison paralysis, including
weapon coatings and animal venom. The existing victim-local receiver now acquires
`poison-paralysis:<activeSpellId>` through `native_knockout`'s facade into the
single `I.Combat.requiemNativeKnockout` owner. It never writes native Paralyze,
Fatigue, an animation, controls or AI directly. OpenMW owns fall/lying/getup and
ordinary KO consequences; getup can outlast the unchanged native poison duration.
Foreign magical Paralysis is untouched, including its native interaction with KO.

Retain effective Poison Resistance<50%, dynamic resistance suppression/resumption,
Scrib 4 s (revised 2026-11-02) / crafted 1–5 s, native marker/zero-Poison Cure witness and first-source episode.
Only an actually acquired/adopted lease sets episodeApplied;10s poison repeat
protection begins when that applied episode ends, not when a hold is unavailable.
Physical force/Impact immunity does not gate poison, and hostile hits do not wake
it. Cure/expiry/death release only the poison namespace; Sleep/combat keep their
own holds. Deactivation releases technical holding but preserves a live episode
for resumption without starting cooldown/retiring its receipt.

The Combat ledger owns one reversible resource offset for every consumer.
Current poison state saves its lease key/episode/protection/retired receipts, not
another debt. Load performs no resource write, then adopts the exact existing
Combat lease. Delayed owner readiness and failed final release retry; no private
owner, previous-save migration or missing-saved-lease reinjection. Untouched
actors retain cold imports; diagnostics remain event-only. RU/EN describes a fall.

Native actual Scrib bites on Player (PR0/GodMode off) show a poison lease, native
`knockout` animation, Paralyze0, then source expiry/offset0 and native recovery
completion. NPC/Creature poses, native coating/Cure/save/overlap remain UNTESTED;
real receiver/ledger models cover all three types, both load orders and overlaps.
[Evidence](../data/animal_balance/20261027_poison_knockout.json),
[pending checks](../KNOWN_ISSUES.md#poison-paralysis-fall--native-follow-up-2026-10-27).

## Poison-paralysis contact diagnostics — 2026-10-27

Historical standing-Paralyze implementation; the native-knockout section above
supersedes its backend and old saved-owned-modifier shape.

IMPLEMENTED / native Player delivery and lifetime TESTED. Actual native Scrib
bites in fresh OpenMW0.51 games with Poison Resistance0/God Mode off produce
owned Paralyze1 for2s and10s repeat protection; the inert marker and zero-Poison
witness share the real activeSpellId. The reported total failure was not
reproduced. Physical movement comparison and native Cure/save/multiple-target
cases remain unconfirmed; this does not mark the full system TESTED.

Event-only `[Requiem:AnimalPoison]` diagnostics use the existing master debug
gate: contact result/rejection reason, source/target/proc, effective Poison
Resistance, remaining protection, receipt effects and owned Paralyze transitions.
Native queue errors retain detail. Untouched/unchanged frames never poll the
logger. Current paralysis only supplies native immobilisation; fall/get-up or
Combat knockout ownership is not implemented. No balance/save change.
[Native follow-up](NPC_AI.md#scrib-paralysis-native-follow-up--2026-10-27).

## Independent poison doses — 2026-11-16

DECIDED / IMPLEMENTED; six scoped Lua model suites and seven native delivery/
expiry scenarios TESTED. [Native receipt](../data/animal_balance/20261116_poison_stacking.json)
confirms three same-caster doses, older-first expiry, PR50/100 and mixed animal/
weapon doses on fresh creatures. Real combat input, native Cure and overlapping
dose save/load remain UNTESTED; see [KNOWN_ISSUES](../KNOWN_ISSUES.md#poison-dose-stacking--2026-11-16).
Each admitted damaging animal contact now uses native `stackable=true` through
the existing victim poison receiver. Repeat contacts from one attacker, even
within one update, add separate doses with independent expiry and attribution.
The poisoned-weapon receiver already uses this rule and remains unchanged in
behaviour; regression coverage now checks repeat hits of the same cached proc.
Simultaneous doses sum damage; a new dose never refreshes an older one's timer.
Native Poison still owns resistance, Health damage, Cure Poison and active-source
save/load. No parallel damage loop, dose cap or custom dose save ledger is added.

Current central values remain Alit3/s for5s (infected variants only), Kwama
warrior5/s for5s and Netch10/s for5s. Weapon bottle strengths/durations and charge
costs are unchanged. Scrib's marker remains nonstackable and keeps its existing
single-episode ownership and10s protection after paralysis ends, including
protection against weapon paralysis. Burning and other damage-over-time policies
are outside this change. No addon rebuild, localization or old-save migration.

## Animal venom and shared poison-paralysis protection — 2026-10-27

DECIDED / IMPLEMENTED; numeric TEST / NOT FINAL; native gameplay UNTESTED.
Successful reviewed animal contacts call the existing victim poison owner through
`RequiemAlchemyPoison.applyAnimalPoison(attacker, spellId)`. Only configured poison
procs are accepted. Native Poison owns Health damage/resistance/cure/attribution;
damaging doses now stack even for the same caster (2026-11-16 decision above
supersedes the original refresh rule), with each source remaining distinct.
No Ward/Mirror, native Reflect or Spell Absorption applies to contact venom.

The existing inert paralysis marker keeps the effective Poison Resistance<50%
threshold and dynamic resistance checks. One native source episode now owns
the knockout lease described above. Once an applied episode ends,10s target repeat protection
blocks all new poison-paralysis sources, including coatings. Other receipts seen
during the episode/protection are retired, never delayed until protection ends.
World pause freezes episodes/protection and rejects new contact applications.
Source identity, knockout lease, protection and retired receipts use current-save
state; foreign magical Paralysis is never removed or replaced.

`poison_payload_rules.withParalysisWitness` copies current payloads and appends a
zero-damage native Poison effect with the marker's range/duration. Native Cure
Poison removes that witness; the receiver then stops only its own paralysis,
without deleting another effect in the mixed spell. Both fixed Scrib and dynamic
coating procs use this shared composition. Source inspection/models support this
OpenMW0.51 contract; actual engine cure timing/zero-Poison presentation remain
UNTESTED. Marker-only legacy payloads are not supported or migrated.
[Animal table](NPC_AI.md#approved-animal-resistances-and-abilities--2026-10-27),
[native checks](../KNOWN_ISSUES.md#animal-abilities-and-runtime-trait-packages--native-validation-2026-10-27).

## Elemental ammunition and launcher coating coexist — 2026-10-18

IMPLEMENTED / actual shared ammo/poison/bow/current-save composition models TESTED /
native gameplay UNTESTED. All56 reviewed projectile ENCH now carry one fixed
elemental row, removing old native poison/paralysis from those exact ammunition
records. Separately applied launcher poison/paralysis keeps its existing recipe,
coating, release payment, target gates and victim owner. The exact-shot carrier
preserves the source ammo ENCH; native ammunition, owned bow enchantment and
coating apply once through separate existing paths. No poison balance, state,
coating target or resistance changes. Native ammo ENCH still precedes Lua physical
Avoidance; later bow/poison rejection cannot cancel it. See
[projectile contract and native limits](ITEMS.md#elemental-projectile-enchantments--2026-10-18).

## Original special-consumable starter kit — 2026-10-17

IMPLEMENTED / focused helper smoke and ordinary-catalog regression TESTED /
native inventory UNTESTED. The cumulative starter's existing
potion_catalog_test_setup now also reads alchemyMvp.consumableTestBootstrap:
enabled,3 copies each. Selection is9 original-game alcohol IDs from alcohol.drinks
plus12 explicit original special/drug/quest bottles in central itemIds, including
Telvanni Bug Musk (potion_t_bug_musk_01) and Heroism. Total21 selected IDs/63copies
when all Morrowind/Tribunal/Bloodmoon records are available. User explicitly
excludes OAAB and Tamriel Data; no protected/alias catalog-wide grant or name
pattern inference is used. Missing native Potion records are skipped.

Use existing helper timing/inventory grants/current save state; no additional
GLOBAL, migrated state or duplicate-grant system. Existing138ordinary positive
potions and other starter stock remain unchanged. No native item effects,
classification, RU/EN names, recipes or alcohol/drug mechanics change. Focused
ordinary-catalog fixture explicitly isolates this kit and general artifact grants.

## Poison receiver config on activation — 2026-10-15

IMPLEMENTED / focused import and poison ownership models TESTED / native poison
gameplay UNTESTED for this change. The existing poison-paralysis actor adapter
loads its canonical threshold config when a live marker on an actor with positive
Health first needs it. It retains every existing effect/source/Health read and
the same-frame threshold decision. Zero-magnitude marker duration, resistance/weakness, owned
modifier cleanup, foreign Paralysis and current-save behavior are unchanged;
inactive saved ownership can clear without loading unused balance data.
No balance, API, cadence or save-format change.
[Recurring-freeze evidence](../KNOWN_ISSUES.md#periodic-gameplay-freeze--2026-10-15).

## Ingredient availability and coloured powders — 2026-10-12

DECIDED / IMPLEMENTED and installed in the current live checkout / seven Lua syntax targets, four
focused mocked Lua models and eleven Python harvest fixtures TESTED; seventeen
derived models pass native NIF parsing. All seventeen transparent 32×32 icons and
opaque 64×64 textures pass validation; their contact sheet passes colour/readability
review at icon size. The guarded original transaction verified all 76 scoped entries against reviewed hashes.
On 2026-10-14 the OAAB pearl list was merged into the three main/language addons;
the separate harvest entry is retired. Actual OpenMW gameplay
remains UNTESTED. Automated
checks do not establish native harvesting, brewing or rendering behavior.

Apply these fifteen logical-property changes to eleven ordinary ingredients in
[alchemy_mvp_data.lua](../../scripts/Requiem/alchemy_mvp_data.lua). Other slots,
unique/cursed counterparts, powder properties and the existing skill/perk,
discovery and weakest-effect quality rules retain their current behavior.

| Ingredient | Slot changes: effect and potency |
| --- | --- |
| Corkbulb root | 1 Restore Health 3→2; 4 Lockpicking Precision 3→2 |
| Stoneflower petals | 1 Fortify Magicka 3→2 |
| Hackle-lo leaf | 1 Restore Stamina 3→2; 2 Water Breathing 3→2; 3 Stamina Regeneration 3→2 |
| Saltrice | 1 Restore Stamina 2→1 |
| Wickwheat | 1 Restore Health 2→1; 2 Damage Health 3→1 |
| Ordinary Daedra heart | 1 Restore Magicka 2→3 |
| Frost salts | 2 Restore Magicka 2→3 |
| Ghoul heart | 4 Paralysis 3→Restore Health 3 |
| Black lichen | 3 Paralysis 2→Restore Health 3 |
| Scamp skin | 1 Lingering Damage Health 2→Restore Stamina 3 |
| Ash salts | 1 Lingering Damage Health 2→Restore Stamina 3 |

Only three ingredient base values change through the existing LOAD ingredient
authority: Black Lichen 2→30, Bloat 5→60 and Scamp Skin 10→25. Numeric overrides
are `alchemyMvp.ingredientValueOverrides`. Common ingredient, heart and salt
prices retain their current values; all potion values, effect strengths,
durations, weights and mixture pricing are unchanged. Lower harvesting frequency
reduces free collection; it does not remove possible buy-and-brew arbitrage from
unchanged merchant restocking and crafting prices.

At the current brewing rules, ordinary native pairs can produce pure Exclusive
Restore Health/Magicka/Stamina in 6/3/5 ways; including powders gives 10/7/17.
These counts exclude unique/cursed inputs and mixed-effect results. Health uses
Black Lichen or Ghoul Heart with Corkbulb Root, Corprus Weepings or Resin. Magicka
uses any pair of ordinary Daedra Heart, Frost Salts and Void Salts. Stamina uses
Ash Salts + Hackle-lo/Russula/Scamp Skin, or Scamp Skin + Hackle-lo/Russula.
Shared weaker secondary effects can lower a mixture's quality: Black Lichen +
Ghoul Heart and Ruby Powder + Ghoul Heart are not pure Exclusive recipes.
[Actual brewing model](../../tools/test_ingredient_rebalance.lua).

### Native plant and shell contents

`alchemyMvp.harvesting` centralizes the successful-draw percentages below and
`maxCount=1`. The builder applies them to all thirty-eight ordinary containers
in these twelve families. Each harvest resolves either zero or one ingredient.

| Family | Chance of one ingredient |
| --- | ---: |
| Wickwheat | 30% |
| Marshmerrow | 40% |
| Kresh | 25% |
| Trama | 50% |
| Coprinus | 50% |
| Scathecraw | 35% |
| Russula | 60% |
| Chokeweed | 50% |
| Saltrice | 50% |
| Stoneflower | 40% |
| Heather | 60% |
| Roobrush | 70% |

The three pearl-bearing Kollop variants yield at most one pearl. Each shell has a
65% chance to be empty, 30% to contain a white pearl and 5% to contain a black
pearl. Starting 2026-12-06, 10% of each colour's finds are flawless. The main,
RU and EN addons carry the same native list. All three addons declare `OAAB_Data.esm` as
a master. OAAB Data and Tamriel Data are mandatory for Requiem as a whole.
Empty shells, unique flora, Black Lichen, ore and generic
organic supply containers retain their original inventories.

The [builder](../../tools/build_ingredient_harvest_patch.py) reads numeric balance
and source records, producing forty-one narrow CONT overrides and thirteen
dedicated LEVI lists in each existing addon, including the complete pearl list.
Original shared `random_*` lists and unrelated plugin records remain
unchanged. Winning source container models/scripts/flags and other fields are
preserved. Base/RU keep source FNAM names; the EN addon replaces only those names
with English family labels, keeping Trama Shrub/Root and Large Kollop/Kollop/Small
Kollop distinct. This prevents the Russian source ESM from forcing Russian plant
names on English installations. Only approved inventory entries and EN display
names change. Do not introduce an
activation-time reroll or modify installed source masters/dependencies. The
current OpenMW LOAD API cannot replace native container inventories/leveled lists.

Native resolved contents, including an empty result, persist on reopen and
save/load. Already resolved old contents remain until ordinary respawn; no save
migration is added. Saving before first native resolution can still allow the
engine's ordinary outcome reroll. Native respawn and harvesting integrations
retain their existing behavior and need in-game checks.

### Powder appearance

All seventeen powders now use their own coloured PNG icons/textures and NIF
copies under Requiem paths. Models retain the licensed TD Flour geometry and
material; only their texture filename changes. PNG variants use AI image editing
with the original flour images as references. Installed Morrowind, OAAB and TD
masters/resources remain untouched. Bonemeal remains the harmless ingredient
template; model/icon appearance no longer depends on the template's appearance.
Keep Tamriel_Data as a distribution dependency and ship the
[resource notice](../../THIRD_PARTY_LICENSES/GemPowderVisuals.txt). The
[visual check](../../tools/test_gem_powder_visuals.py) passes all seventeen distinct
transparent 32×32 icons, seventeen distinct opaque shaded 64×64 textures, exact
geometry/material preservation and native OpenMW NIF parsing. Static contact-sheet
review confirms colour/readability at 32×32; actual inventory/drop appearance
remains UNTESTED. See
[current handoff](../CHAT_HANDOFF_INGREDIENT_REBALANCE.md) and
[pending checks](../KNOWN_ISSUES.md).

## 2026-10-11 — Complete gem and powder starter kit

DECIDED / IMPLEMENTED / focused Lua starter models TESTED with mocked APIs;
native OpenMW startup and inventory UNTESTED.

At the user's request, the existing cumulative starter now grants all seventeen
grindable gem inputs and seventeen powder outputs. Developer defaults are
`alchemyMvp.gemPowderTestBootstrap={enabled=true,gemCount=10,powderCount=10}`.
The shared powder catalog supplies IDs: four ordinary base gems plus thirteen
OAAB gems; no TD, unique or cursed inputs. Native Ingredient records are checked
before granting each pair, so unavailable OAAB pairs are skipped without receipts.

Use the existing saved `craftingProvisioned` map for both kits. The four base
gems already belong to this map: fresh combined setup gives ten each, without
queued overlap. The extra kit adds thirteen OAAB gems and seventeen powders to
the original 115 craft IDs: 145 unique IDs and 1290 copies (40 tools +1250 INGR).
Gem/powder kit alone gives 34 IDs and 340 copies. Its defensive missing-record
handling can yield only eight IDs without OAAB; this is not a supported installation mode.
First grant fills stock deficits and retains excess. Successful queued moves
are recorded immediately; use/sale/brewing/save/load never refill recorded IDs.
Current test saves receive the thirty newly added IDs once; previously granted
base gems retain their existing receipts. No new state field, migration, parent
starter hook, record/effect/price/harvest or carry-weight change.

After full restart, load a current test save or begin a new game. Inspect all
seventeen gems in Misc/resources and all seventeen powders in Ingredients;
then test forge grinding and Alchemy, followed by save/load/no-refill.
[Helper](../../scripts/Requiem/potion_catalog_test_setup.lua),
[focused model](../../tools/test_gem_powder_starter.lua).

## 2026-10-11 — Gem powders through forge processing

DECIDED / IMPLEMENTED / focused Lua models TESTED with mocked OpenMW APIs;
native forge UI, ingredient use and 3D appearance UNTESTED.

The forge's existing resource-processing route now includes seventeen recipes:
four ordinary Morrowind gemstones (diamond, ruby, emerald, pearl) and thirteen
OAAB gemstones. Tamriel Data gemstones, cursed/scripted variants and unique
variants are excluded. One gem produces four portions; grinding requires no
perk, Armorer skill or hammer and grants no Smithing XP. The nine previous
smelting recipes remain in the same window. Native processing is immediate;
`craftingTime` is used only by the optional Crafting Framework adapter.

The shared [catalog](../../scripts/Requiem/gem_powder_catalog.lua) owns exact
source/output IDs and the previously discussed four-property powder matrix.
These initial properties are implemented, with future balance review still
possible. Natural-ingredient potencies and harvest rolls were unchanged in that
initial pass; the 2026-10-12 section above records their approved rebalance.
Potion prices remain unchanged. Each output is a stable Requiem INGR record created in
LOAD before ingredient suppression, participates in brewing/tasting/knowledge
and normal inventory/world presentation, and is excluded from gemstone/Misc
classification. Source gems remain gemstone resources. Ingredient quality and
slot discovery use the existing Alchemy rules.

The initial shared pale TD Flour/Bonemeal placeholder is superseded by the
Requiem-owned coloured assets described above. Grinding IDs, ingredient template,
effects and source gem records retain their existing roles.

[Developer config](../../scripts/Requiem/balance_config.lua) owns
`crafting.gemPowders`: enabled, yield=4, portionWeight=0.05, craftingTime=4.
Portion value is floor(current winning gem value / configured yield), so
combined output value does not exceed the input. There is no extra grinding
profit; potion economics are unchanged. Missing OAAB inputs skip their LOAD
outputs and those grinding recipes are hidden in the native window.

Stable content IDs use ordinary engine inventory save/load; no generated
powder cache or old-save migration is needed. Existing current saves load
these definitions after a full OpenMW restart. The developer kit supplies ten of each ordinary stone and powder plus one of each flawless stone across the current twelve species. Its receipts preserve spent supplies. Native check: approach a forge, use Ready Weapon,
choose resource processing, grind a gem, brew/taste/drop a portion, then
save/load and verify the remaining counts and ingredient tooltip.

The former native smelting skill/XP mismatch is fixed for all processing;
CF preview/finalize also award zero. CF's required minimum recipe level 1
is retained as an adapter limitation; the main native window accepts Armorer 0.
The broader all-skill XP audit I8 remains open. See
[handoff](../CHAT_HANDOFF_GEM_POWDERS.md) and [pending checks](../KNOWN_ISSUES.md).

## 2026-10-11 — Base-game crafting supplies in the cumulative starter

DECIDED / IMPLEMENTED / 5 unique Lua syntax targets (2 production + 2 test files + 1 source fixture) and 3 unique focused models TESTED with mocked engine APIs / native OpenMW startup, inventory and crafting UNTESTED.
The existing [positive catalog helper](../../scripts/Requiem/potion_catalog_test_setup.lua)
also handles independent `alchemyMvp.craftingTestBootstrap`: `enabled=true`,
`apparatusCount=2`, `ingredientCount=10`. Fixed `apparatusIds`/`ingredientIds`
come from the active base-game `Morrowind.esm`, without expansion/mod-only IDs or
a scan of merged runtime stores. The source contains 22 APPA and 95 INGR records:
use all 20 brewing tools (five grades × four types), two each =40 copies, and all
95 ingredients, ten each =950 copies. Existing Requiem tool classification
excludes `apparatus_a_spipe_01` and `apparatus_a_spipe_tsiya`. Unique/scripted
ingredients are included; native properties/scripts are preserved.
[The source fixture](../../tools/fixtures/morrowind_alchemy_test_ids.lua) records
the independent base-file lists and source hash; [the focused model](../../tools/test_alchemy_crafting_starter.lua)
checks exact sets and actual helper integration.

`craftingProvisioned` is separate from positive-potion `provisioned`; either grant
can be disabled independently. Fill only initial stock deficits, retain excess,
and record successful queued moves immediately to prevent duplicate setup.
Save/load copies both ledgers and new game clears both. A current test save
without the new crafting map starts that map empty while preserving its existing
positive receipts. Use/sale/drop/brewing never replenishes recorded supplies;
unfinished IDs can retry on repeated setup/load without an automatic update loop.

The complete grant now owns all crafting supplies. Remove only four master-tool
and six ingredient entries from `alchemyPoison.testFixture.items` to avoid
queued overlap with the old small kit. Fresh combined setup has two of each tool
and ten of each ingredient; existing excess is retained without cleanup. Other
weapon/ammunition/poison/previous potion kit entries remain.

The starter itself does not change ingredient/apparatus prices, potion balance
or normal Alchemy progression. The newer approved ingredient-price changes are
recorded above; apparatus prices remain unchanged.
Do not enable the old broad alchemy fixture. The 138-positive-potion grant,
+50,000 carry, scrolls and disabled hostile mage remain. No old-payload migration
or repair is added. Fully restart OpenMW; a new game or existing current test
save can receive the new supplies. Native startup/scripts/crafting remain pending.
[Decision](../DECISIONS.md), [native checks](../KNOWN_ISSUES.md).

## 2026-10-11 — Uniform potion weight and complete positive starter

DECIDED / IMPLEMENTED / 14 unique Lua syntax targets (4 production + 10 test files) and 14 unique focused models TESTED with mocked engine APIs / native OpenMW startup, inventory and saved-fixture cleanup UNTESTED.
At the user's request, every ordinary canonical positive potion and poison weighs
0.5, including the three fixed cures, every quality and newly crafted positive or
pure-poison mixtures. All five `balance.alchemyMvp.tierWeights` values are 0.5.
Approved original aliases inherit the canonical weight through existing LOAD
replacement; appearance still follows quality. Earlier quality-dependent bottle
weights below are superseded. The previously approved magnitudes, durations,
family prices and mixture-value formula are unchanged.

The existing cumulative starter delegates a positive catalog grant to
[potion_catalog_test_setup.lua](../../scripts/Requiem/potion_catalog_test_setup.lua),
controlled by `alchemyMvp.catalogTestBootstrap.enabled=true` and `count=2`.
It grants only 138 distinct canonical positive IDs ×2 =276 bottles: all 27 scalable
families across five qualities plus the three fixed cures. Original aliases and
the 15 poison IDs are outside this new grant; the existing poison/weapon kit and
scroll library keep their independent grants. The current saved per-ID grant map
prevents replenishment after use, sale or load. A repeated setup after a partial
failure or load can retry unfinished IDs without repeating successful grants;
missing stock is filled only before the first successful recorded grant. Deferred native inventory movement must not
cause the same successful grant to be issued twice.

The uniform-weight update introduced crafted-mixture cache version 3. The November 3 duration revision advances it to 4 and preserves current record identity, price and weight across save/load. Earlier cache versions are rejected; new crafting builds a fresh current record. Existing old
generated bottles are not rebuilt or repaired, and no legacy migration is added.
Priority continues to call `tierForRecord(record,potionRecords)` with its actual
Potion record store; canonical payload, price and appearance remain the quality
witnesses even though every current bottle has the same weight.

The hostile debug caster is disabled via `magicCasting.npc.testBootstrap.enabled=false`.
Its existing owner retires only its saved exact actor and pending owned setup;
ordinary NPC behavior is unchanged. Existing +50,000 carry, spell/scroll grants,
poison/weapon kits and their no-refill state remain. Fully restart OpenMW and use
a new current-version test game to check the complete catalog; separately check
owned caster retirement in a current saved fixture state.
[Economy](ECONOMY.md), [NPC fixture](NPC_AI.md), [decision](../DECISIONS.md),
[native checks](../KNOWN_ISSUES.md).

## 2026-10-11 — Approved complete positive-potion balance

DECIDED / IMPLEMENTED / 11 unique Lua syntax targets (6 production + 5 test files) and 8 unique focused models TESTED with mocked engine APIs / native OpenMW gameplay and merchant quotes UNTESTED.
The user approved the complete 30-family balance, then extended the seven combat
buff families and Movement Speed to 60/120/180/240/300 seconds and supplied their
final prices. This is the current numeric baseline for 138 positive canonical
records (27 families with five qualities and three fixed cures). The 15 poison
records and pure-poison mixture economics retain their existing balance.
Earlier generic positive profiles/prices and fixed cure value 35 below are
historical and are superseded by this section.

Every five-entry row is ordered Bargain / Cheap / Standard / Quality / Exclusive.
Duration is in seconds; value is base gold before existing merchant modifiers.
Fixed cures each have one Standard record at every permitted brewing cap; their
zero magnitude/duration are native no-magnitude, immediate cures. Invisibility
and Water Breathing also have no magnitude; their zeros are record metadata.

| Family / magnitude unit | Magnitude | Duration, seconds | Base value, gold |
|---|---|---|---|
| Restore Health, points/s (`restoreHealth`) | 3 / 5 / 8 / 10 / 12 | 20 / 20 / 20 / 20 / 20 | 20 / 40 / 60 / 80 / 100 |
| Restore Magicka, points/s (`restoreMagicka`) | 3 / 5 / 8 / 10 / 12 | 20 / 20 / 20 / 20 / 20 | 15 / 30 / 50 / 70 / 85 |
| Restore Stamina, points/s (`restoreStamina`) | 3 / 5 / 8 / 10 / 12 | 20 / 20 / 20 / 20 / 20 | 20 / 30 / 50 / 75 / 85 |
| Fortify Health, points (`fortifyHealth`) | 10 / 20 / 30 / 40 / 50 | 300 / 300 / 300 / 300 / 300 | 20 / 40 / 70 / 110 / 150 |
| Fortify Magicka, points (`fortifyMagicka`) | 10 / 20 / 30 / 40 / 50 | 300 / 300 / 300 / 300 / 300 | 15 / 35 / 60 / 90 / 130 |
| Fortify Stamina, points (`fortifyStamina`) | 10 / 20 / 30 / 40 / 50 | 300 / 300 / 300 / 300 / 300 | 15 / 30 / 50 / 80 / 110 |
| Health Regeneration, effect % (`healthRegeneration`) | 50 / 80 / 100 / 150 / 200 | 300 / 300 / 300 / 300 / 300 | 20 / 40 / 70 / 110 / 150 |
| Magicka Regeneration, % (`magickaRegeneration`) | 50 / 60 / 70 / 80 / 100 | 300 / 300 / 300 / 300 / 300 | 30 / 60 / 90 / 130 / 180 |
| Stamina Regeneration, % (`staminaRegeneration`) | 50 / 60 / 70 / 80 / 100 | 300 / 300 / 300 / 300 / 300 | 20 / 40 / 60 / 90 / 130 |
| Resist Fire, percentage points (`resistFire`) | 10 / 20 / 30 / 40 / 50 | 60 / 120 / 180 / 240 / 300 | 20 / 40 / 70 / 110 / 160 |
| Resist Frost, percentage points (`resistFrost`) | 10 / 20 / 30 / 40 / 50 | 60 / 120 / 180 / 240 / 300 | 20 / 40 / 70 / 110 / 160 |
| Resist Shock, percentage points (`resistShock`) | 10 / 20 / 30 / 40 / 50 | 60 / 120 / 180 / 240 / 300 | 20 / 40 / 70 / 110 / 160 |
| Resist Magic, percentage points (`resistMagic`) | 5 / 10 / 15 / 20 / 25 | 60 / 120 / 180 / 240 / 300 | 30 / 60 / 100 / 150 / 220 |
| Resist Poison, percentage points (`resistPoison`) | 10 / 20 / 30 / 40 / 50 | 60 / 120 / 180 / 240 / 300 | 20 / 40 / 70 / 110 / 180 |
| Melee damage, % (`meleeDamage`) | 5 / 10 / 15 / 20 / 25 | 60 / 120 / 180 / 240 / 300 | 15 / 35 / 60 / 100 / 150 |
| Short Blade damage, % (`shortBladeDamage`) | 5 / 10 / 15 / 20 / 25 | 60 / 120 / 180 / 240 / 300 | 15 / 35 / 60 / 100 / 150 |
| Marksman damage, % (`marksmanDamage`) | 5 / 10 / 15 / 20 / 25 | 60 / 120 / 180 / 240 / 300 | 15 / 35 / 60 / 100 / 150 |
| Block, % (`block`) | 5 / 10 / 15 / 20 / 25 | 60 / 120 / 180 / 240 / 300 | 10 / 25 / 45 / 75 / 110 |
| Impact Resistance, % (`impactResistance`) | 5 / 10 / 15 / 20 / 25 | 60 / 120 / 180 / 240 / 300 | 15 / 35 / 60 / 100 / 150 |
| Spell Cost Reduction, % (`spellCostReduction`) | 5 / 10 / 15 / 20 / 25 | 60 / 120 / 180 / 240 / 300 | 25 / 60 / 110 / 175 / 250 |
| Spell Absorption, percentage points (`spellAbsorption`) | 5 / 10 / 15 / 20 / 25 | 60 / 120 / 180 / 240 / 300 | 30 / 70 / 125 / 200 / 300 |
| Movement Speed, % (`movementSpeed`) | 5 / 10 / 15 / 20 / 25 | 60 / 120 / 180 / 240 / 300 | 20 / 45 / 80 / 130 / 200 |
| Lockpicking Precision, % (`lockpickingPrecision`) | 10 / 20 / 30 / 40 / 50 | 60 / 60 / 60 / 60 / 60 | 10 / 20 / 35 / 50 / 70 |
| Pickpocket Expertise, points (`pickpocketExpertise`) | 1 / 2 / 3 / 4 / 5 | 60 / 60 / 60 / 60 / 60 | 20 / 40 / 60 / 90 / 130 |
| Invisibility, no magnitude (`invisibility`) | 0 / 0 / 0 / 0 / 0 | 10 / 15 / 20 / 30 / 45 | 40 / 70 / 110 / 170 / 250 |
| Water Breathing, no magnitude (`waterBreathing`) | 0 / 0 / 0 / 0 / 0 | 30 / 45 / 60 / 90 / 120 | 10 / 20 / 35 / 50 / 70 |
| Carry Weight, points (`carryWeight`) | 25 / 50 / 75 / 100 / 150 | 300 / 300 / 300 / 300 / 300 | 20 / 40 / 70 / 120 / 200 |
| Cure Common Disease, fixed (`cureCommonDisease`) | 0 | 0 | 50 |
| Cure Blight Disease, fixed (`cureBlightDisease`) | 0 | 0 | 150 |
| Cure Poison, fixed (`curePoison`) | 0 | 0 | 150 |

Restore Health/Magicka/Stamina provide 3 / 5 / 8 / 10 / 12 points per second for 20s,
so one uninterrupted full effect restores 60 / 100 / 160 / 200 / 240 points before the
resource maximum limits actual restoration. The existing priority mechanism
keeps one active source per logical potion effect: stronger replaces weaker,
equal refreshes the full duration, weaker is consumed without replacing the
stronger effect. This rule also applies separately to each effect of a mixture.

Health Regeneration keeps the existing base 0.2% of maximum Health per second:
effect magnitudes 50/80/100/150/200 yield 0.10/0.16/0.20/0.30/0.40% MaxHealth/s
for 300s before other independent sources. Magicka/Stamina regeneration magnitudes
are bonuses to their existing regeneration calculations, with their current
combat/out-of-combat rules; the final points/s remain character-dependent.
Fortify resources keep their existing maximum/current-resource lifecycle.

Alchemy perks govern access and the craft quality ceiling, without strengthening
or extending an already manufactured bottle when consumed. Fundamentals permits
brewing up to Cheap; Potion Brewing / Advanced Potion Brewing / Master Potion
Brewer raise that ceiling to Standard / Quality / Exclusive. The weakest
ingredient/perk/apparatus ceiling still determines the scalable result.
Restoration Improved Healing and Respite remain healing-spell consumers and do
not alter these potion payloads. Permanent mutation bonuses remain independent.

All family magnitudes, durations and values are centralized in
[balance_config.lua](../../scripts/Requiem/balance_config.lua).
The shared [potion_balance_rules.lua](../../scripts/Requiem/potion_balance_rules.lua)
provides `profile(effectKey)`, `value(effectKey,tier)`,
`mixtureValue(keys,tier)` and `tierForRecord(record)` to the existing canonical
LOAD, global craft, knowledge-safe player preview and effect-priority consumers.
Approved ordinary aliases inherit their canonical payload/value through the
existing replacement catalog. Positive mixtures use
`round_to_nearest_5(max(effect values) + 0.5 * sum(other effect values))`,
including fixed cures; half-way rounding goes upward. For example Bargain Health
and Magicka restoration costs 30; the three fixed cures together
cost 250. Pure-poison mixtures retain their prior tier price.

Generated mixture quality is recognized by its exact canonical effect payloads,
expected mixture value and bottle appearance, rather than a single generic
price-per-quality table. Current-version generated record/cache and active-source
save/load preserve record identity, prices, remaining duration and priority
without creating a refreshed effect on load. Hidden effects do not contribute
to preview metadata before the player knows them.

Existing source IDs, names/RU-EN localization, models/icons, quality bottle weights,
ingredients, knowledge/access/tool gates and Requiem Invisibility reveal/hearing
rules remain. Other potion categories, source references and external mods are
outside this pass. Cumulative starters and +50,000 carry remain unchanged.
No old-save migration is added; fully restart OpenMW and use a new current-version
test game before native validation. The candidate was prepared and checked in the task-local verification copy.
Installation uses the approved file whitelist, atomic copies and byte
verification; model success does not certify native gameplay.
The focused validation comprises
[approved balance/pricing](../../tools/test_potion_balance.lua),
[cures/crafting/preview/cache](../../tools/test_alchemy_cures.lua),
[effect priority/current saves](../../tools/test_potion_effect_priority.lua),
[approved replacements](../../tools/test_potion_replacements.lua),
[normalization](../../tools/test_potion_normalization.lua),
[Invisibility LOAD](../../tools/test_potion_invisibility_content.lua),
[Invisibility runtime/mixtures](../../tools/test_potion_invisibility.lua) and
[unchanged alchemical poison](../../tools/test_alchemy_poison.lua).
The updated Invisibility closures and mixture fixtures use the current family
prices and shared recognition rules. These model results do not establish native
gameplay timing, UI or merchant behavior.

[Economy](ECONOMY.md), [decision](../DECISIONS.md),
[pending native checks](../KNOWN_ISSUES.md).

## 2026-10-11 — Невидимость зелий через общую Requiem-механику

DECIDED / IMPLEMENTED / 7 unique Lua syntax targets and 9 focused models TESTED with mocked engine APIs / native gameplay UNTESTED.
Обычные пять качеств невидимости используют inert `requiem_potion_invisibility`
вместо native Invisibility. Сохраняются имя/иконка, ингредиенты, tier priority и
длительности10/15/20/30/45s. Утверждённые aliases и изготовленные смеси получают
тот же эффект через существующий каталог. Unique/quest/foreign records не меняются.

PLAYER potion-priority подтверждает отдельный живой canonical source и его
положительный native durationLeft. Shared maintained owner блокирует зрение,
сохраняет слух/search/hearing-confirmed Combat и владеет единственным capped
Chameleon rendering delta для суммы spell+potion. Зелье не требует Magicka/перков,
не оплачивает upkeep и не даёт XP Иллюзии. Native marker владеет остатком срока;
приоритет сильнее/равный/слабее сохраняется. Атака, hostile release и interaction
снимают невидимость по общим правилам заклинания; early canceled preparation,
friendly casts и paused/UI input её не снимают.

Interrupt сначала разбивает только поддерживаемую смесь на прежние per-effect
источники, затем снимает только её невидимость. Exact retired IDs и pending
cancellation не дают queued add/remove снова вернуть эффект. Ошибки удаления
немедленно закрывают concealment и сохраняют cleanup ownership для retry.
OpenMW0.51 возвращает nil из add и присваивает active ID при применении очереди.
Owned canonical source узнаётся по nil caster/item, record/effect и beforeIds;
native drinking имеет caster=self. Используется публичная итерация по exact ID,
без недоступного getByActiveSpellId. [Native API](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwlua/magicbindings.cpp#L631-L742).
Current save/load восстанавливает реальные native IDs/остаток срока и own delta
без повторной выдачи marker, срока, Magicka или XP; старые saves не мигрируются.
Native foreign Invisibility/Chameleon>=75 сохраняют прежнее ограничение движка.
NPC drinking/внешнее scripted применение potion на NPC не добавлены: текущий
priority intake остаётся PLAYER. [Stealth](STEALTH.md), [проверки](../KNOWN_ISSUES.md).

Alchemy в Requiem должна быть самостоятельной progression system,
а не просто vanilla Morrowind alchemy с изменёнными числами.

Не предполагать автоматически, что Intelligence или Luck участвуют
в силе зелий.

## Ingredient classification — FINAL direction

Еда не должна использоваться как алхимический ингредиент.

Пример принципа:
хлеб не должен использоваться для варки зелий.

Отдельно различаются:

- genuine alchemical ingredients;
- Food;
- Alcohol;
- gemstones;
- smithing / crafting resources;
- other resources.

Gemstones должны рассматриваться как Misc / отдельный ресурс,
а не как обычные алхимические ингредиенты.

Smithing resources также не должны случайно попадать в alchemy.

При этом не менять record type предметов без отдельной необходимости:
существующая классификация/маршрутизация может использовать внутренние
Requiem tags вместо массового технического преобразования записей.

Последний принцип:
сохранять оригинальные record types там, где это безопаснее для
совместимости, а gameplay-классификацию определять Requiem-системой.

## Canonical potion catalog — CURRENT IMPLEMENTATION BASELINE

Рабочей базой canonical potion catalog был принят:

v0.96z80c

В текущем проходе используется каталог из 138 обычных canonical potions
(27 видов × 5 качеств + 3 исцеляющих зелья без градаций) и 15 ядов.

Alcohol, Skooma и unique/quest potions не следует автоматически перестраивать.
Обычные poisons используют отдельные три семейства canonical catalog.

## 2026-10-09 — Approved ordinary potion and poison replacements

DECIDED / IMPLEMENTED / focused models TESTED / native gameplay UNTESTED.
Пользователь разрешил согласованную таблицу замены. `potion_replacements.lua`
содержит 396 точных source IDs из Morrowind, Tribunal, Bloodmoon, Tamriel Data
и OAAB: 343 новых соответствия и 53 дополнительных варианта существующих видов.
Качество каждого ID задано явно по утверждённой таблице; три исцеляющих вида
всегда используют свой единственный состав. 129 исходных canonical IDs уже
покрыты прежним LOAD. 139 исключённых напитков/особых предметов и 11 записей
для отдельного решения (в том числе Heroism) не меняются. Полная независимая
проверочная таблица из 675 строк: `tools/fixtures/potion_replacements_approved.csv`.

LOAD заменяет существующую source record шаблоном соответствующего canonical
potion: совпадают название RU/EN, описание эффектов, icon/model, weight/value и
сам состав. ID предмета в мире, контейнере или у торговца сохраняется. Отсутствующие
записи необязательных модов не создаются; source с native MWScript пропускается.
Точное соответствие не выводится из имени, цены или величины эффекта во время игры.

Утверждённые приблизительные замены намеренно убирают старые utility effects:
Levitate/Jump/Mark/Recall становятся movementSpeed, Light/Detect Creatures —
marksmanDamage, Reflection — spellAbsorption; native Reflect не выдаётся.
Resist Paralysis становится resistPoison и подчиняется обычному порогу 50% только
для ядовитого паралича. Испорченные смешанные составы становятся одним из трёх
ядов без прежних полезных эффектов. Все poison aliases используют существующие
inert selectors и weapon-coating pipeline; положительные aliases получают
точный tier в существующей potion-priority системе даже до смены ID.

GLOBAL/PLAYER/CUSTOM normalizer меняет эти aliases только в инвентаре игрока.
Количество и текущие item properties/ownership сохраняются. Созданная целевая
стопка сначала прибывает, подтверждается отдельной soul-меткой и лишь затем
удаляется соответствующее количество исходных банок. Метка — ID одного приватного
Creature record; существо никогда не создаётся в мире. На каждый target ID
одновременно допускается одна операция, поэтому существующая canonical стопка
не может ошибочно подтвердить прибытие. После оплаты обычная целевая стопка
повторно проходит native moveInto и объединяется с обычными копиями. Стопки с
нестандартными свойствами сохраняют свои свойства отдельно. Отмена удаляет
только неоплаченный временный экземпляр; позднее прибытие также очищается.

Публичные Inventory Extender hooks скрывают временные банки, блокируют их use /
pickup и один раз перестраивают данные после завершения или отмены. Native
quick-key consumption положительной временной банки оплачивается исходной банкой;
для inert poison временная операция отменяется без расхода исходного яда и без
попытки покрытия. Обычные poison-use handlers пропускают временную метку.

Новые aliases и рост стопки ждут три unpaused update phases до замены: Inventory
Extender успевает зарегистрировать кражу после native transfer, который уже
очистил owner. Затем public `getContext().stolenItems` переносит имеющиеся victim
counts на canonical ID без повторной регистрации преступления. Исходные theft
consequences при взятии предмета остаются обычными. Нативный private stolen ledger
нельзя переназначить поддерживаемым API: владелец/конфискация могут не распознать
новый ID; пользователь явно принял это ограничение. Смена ID для свежих покупок /
переносов в paused menu может завершиться после закрытия меню; world/UI effects
у alias к тому времени уже canonical.

Текущий save/load сохраняет pending/paid операции, маркер, очереди и receipt serials.
Native saveGame исполняет отложенные native действия перед Lua onSave; оплаченная
операция после загрузки никогда не создаёт банки повторно. Отсутствующий неоплаченный
маркер отменяется. Уже отправленный local onConsume receipt сохраняет sentinel proof,
поэтому последняя временная банка оплачивается один раз даже после потери count0
native handle при загрузке. Сам native EngineEvents::OnConsume до local callback
движок не сохраняет: сохранение в этом узком sub-frame после обходного quick-use
может оставить применённый положительный эффект без списания alias. Public API
не предоставляет подтверждения такого события; обычные временные UI rows скрыты /
заблокированы. Этот native edge ещё требует gameplay проверки.
Старые сохранения не мигрируются. Настройки в
`balance_config.lua.alchemyMvp.normalization`: enabled=true, scanIntervalSeconds=0.25,
maxTransactionsPerScan=16, arrivalTimeoutSeconds=5. Баланс канонических эффектов,
заряды ядов и распределение ингредиентов не изменены.

`tools/test_potion_replacements.lua` проверяет всю утверждённую таблицу, исключения,
LOAD templates, missing/scripted records, poison selectors и pre-conversion tiers.
`tools/test_potion_normalization.lua` проверяет native queue/restacking, количество,
свойства, provenance, текущий save/load, отмену, late arrival, quick consumption и
IE cache/hooks. Cure, potion-priority и weapon-poison consumer models также проходят.
Проверка в OpenMW после полного рестарта и новой тестовой игры ещё UNTESTED;
pending scenarios перечислены в [KNOWN_ISSUES](../KNOWN_ISSUES.md).

## 2026-10-09 — Single-variant cure potions

DECIDED / IMPLEMENTED / focused models TESTED / OpenMW gameplay UNTESTED.
По указанию пользователя Cure Poison, Cure Common Disease и Cure Blight Disease
имеют по одному составу, без пяти градаций качества. Сохранены существующие
обычные IDs: `p_cure_poison_s`, `p_cure_common_s`, `p_cure_blight_s`. Чтение базового
Morrowind.esm подтверждает по одной обычной записи; отдельное особое зелье
Требониуса (`p_cure_common_unique`) остаётся вне canonical catalog.

LOAD создаёт только эти три записи вместо прежних 15. Любой допустимый уровень
крафта возвращает тот же ID; сохранены прежние Standard bottle, weight0.75/value35
из `balance_config.lua`, native instant/no-magnitude эффекты и отдельные Common /
Blight cures. Название, предпросмотр и сообщение результата RU/EN не добавляют
качество. Standard здесь только сохранённый шаблон, не дополнительное требование
к навыку, перку или аппарату; обычные проверки доступа/ингредиентов сохраняются.

Смеси только из этих исцеляющих эффектов также имеют один cache signature/record
при всех пяти исходных caps; текущий save/load сохраняет созданную запись.
В смеси с масштабируемым эффектом обычный FinalTier продолжает ограничивать его
силу, цену, вес и внешний вид; cure остаётся постоянным. Шаблон берётся от
масштабируемого эффекта. Предпросмотр использует только известные общие эффекты:
скрытый эффект не раскрывает себя качеством, иконкой или ценой.

Баланс остальных видов и ингредиентов не изменён. Первоначальная пауза массовой
замены снята последующим указанием пользователя; текущая реализация описана выше.
Нет миграций старых сохранений. Проверка: `tools/test_alchemy_cures.lua`;
четыре runtime Lua и новый тест проходят syntax checks; cure model и четыре
профильных consumer models — TESTED. Diff, RU/EN keys, локальные ссылки и
независимое review проверены. Native brew/stack/use и внешний вид после полного
рестарта ещё UNTESTED.

## Potion tier gating — CURRENT DESIGN

Используется принцип:

FinalTier = min(IngredientCap, ApparatusCap, PerkCap)

То есть доступный tier ограничивается одновременно:

- ингредиентами;
- аппаратом;
- progression/perk gate.

Не обходить эту систему отдельной скрытой формулой.
Для трёх исцеляющих видов без градаций результат после этих проверок всегда
использует единственный состав, как описано выше.

## Mortar progression — CURRENT DESIGN

Mortar задаёт один из основных tier caps.

Используемые ступени:

- Cheap;
- Standard;
- Quality;
- Exclusive.

Точные соответствия числовым tier значениям должны браться
из актуального balance/data implementation, а не придумываются
из документации.

## Alchemy perk progression — CURRENT DESIGN

Основные progression thresholds текущего прохода:

- 5
- 25
- 50
- 75

Существуют четыре основных progression perks / gates,
связанных с этими уровнями Alchemy.

Не создавать дополнительную пятую обычную ступень без отдельного решения.

## Apparatus roles — PARTIALLY DEFERRED

Work status: `TODO / NEEDS COMPLETION` (I10), подтверждён пользователем.
Ограничение tier всеми четырьмя apparatus уже найдено в коде;
специальные роли и их взаимодействия ещё нужно уточнить, доделать и проверить.
См. [audit item I10](../DOCUMENTATION_STATUS.md#i10--alchemy-mutations-и-apparatus-caps).

Mortar уже имеет важную progression/gating роль.

Более сложное разделение ролей других apparatus обсуждалось, включая идеи:

- Calcinator → magnitude;
- Retort → duration;
- Alembic → purity.

Не считать все эти роли окончательно реализованными,
если актуальный код/более новая документация этого не подтверждает.

## Continuous potion strength — DESIGN DIRECTION / REVIEW

Обсуждалась система, где готовые и самодельные зелья существуют
не только как несколько дискретных vanilla tiers,
а могут находиться на общей более непрерывной шкале силы.

Также обсуждалось влияние конкретных ingredients отдельно на:

- magnitude;
- duration.

Это направление требует согласования с canonical potion catalog
и не должно автоматически заменять текущую реализацию без отдельной задачи.

## Potion stacking — UNTESTED unless confirmed later

Изменения, связанные с запретом бесконечного stacking одинакового
potion effect, ранее были сделаны после точки, когда пользователь
уже не мог их протестировать.

Поэтому не считать эту часть TESTED без нового явного подтверждения.

Общий design intent:
одинаковый эффект не должен бесконечно складываться сам с собой.

## Alchemy transformations / mutations — IN PROGRESS

Отдельная ветка permanent body transformations, вдохновлённая Skyrim Requiem,
частично реализована. Work status: `TODO / NEEDS COMPLETION` (I10).
Требуется доделать и проверить progression, ingredient gates и эффекты;
наличие runtime-кода не означает завершение всей ветки или статус `TESTED`.

Рассматривавшаяся progression structure:

Alchemy 25:
- Night Vision

Alchemy 50:
- Regeneration

Alchemy 75:
- Immunization
- Fortified Muscles / Укреплённые мышцы

Alchemy 100:
- Alchemical Intellect / Алхимический интеллект

Для transformation perks нужны не только perk points,
но и специальные / редкие ingredients.

Конкретные ingredient costs должны храниться в данных и не должны
придумываться заново без отдельного решения.

## Fortified Muscles — PLANNED semantic rule

"Укреплённые мышцы" должен усиливать:

Strength.

Не подменять этот эффект другим derived parameter.

## Alchemical Intellect — PLANNED semantic rule

"Алхимический интеллект" должен усиливать:

Intelligence.

## Night Vision transformation — PLANNED

После permanent transformation Night Vision предполагается как toggle.

Он не должен иметь:

- ограниченную duration;
- Magicka cost;
- Fatigue cost.

До получения transformation обычные potions/spells Night Eye
остаются отдельными временными средствами.

## Alchemy UI

Historical 2026-10-29 presentation, superseded by unified brewing above:
visible Potions / Poisons segments replace the cycling mode button through the shared
`item_picker_ui.sectionTabs` helper, in the same 180x32px footer slot. The refined
`variant='toggle'` presentation has adjoining closed outlines, distinguishing
brewing modes from the current centered-title/gray-neighbor page navigation. Switching
preserves selected ingredients and cursor and never implicitly brews. Pending,
foreign-mode and stale callbacks cannot change the mode. Ingredients, apparatus
and result remain visible together; filters and apparatus controls are unchanged.
See [shared navigation](UI.md#visible-section-navigation--2026-10-29).

2026-10-12 — DECIDED / IMPLEMENTED / native rendering UNTESTED: the result card
uses the shared checkmark/prohibited availability style. It reflects the
existing permission to attempt brewing (at least two ingredients, mortar,
current perk gate, no pending request), never whether hidden effects match.
Unknown mixtures remain brewable attempts; ingredient selection, knowledge and
known-only preview metadata are unchanged. See [UI](UI.md#production-availability--2026-10-12)
and [handoff](../CHAT_HANDOFF_CRAFTING_AVAILABILITY.md).

Alchemy window должен иметь фиксированный,
контролируемый layout.

Текст не должен наезжать на другие UI blocks.

Не ухудшать читаемость UI ради отображения дополнительных данных.

## 2026-10-08 — Three alchemical poison effects

DECIDED / IMPLEMENTED / focused model TESTED / OpenMW gameplay UNTESTED.
Only `damageHealth`, `lingeringDamageHealth`, and `paralysis` remain in the
alchemy poison catalog. Both Health damage entries now reference native `poison`
instead of `damagehealth`; native Poison Resistance, Weakness to Poison and Cure
Poison therefore govern the damaging payload. Instant versus lingering behavior
must be supplied by the payload duration; the native damage type is shared.
Their RU/EN alchemy names remain distinct.

Poison paralysis uses the inert `requiem_poison_paralysis` marker, not native
`paralyze` in the ingredient catalog. A victim-local adapter on PLAYER/NPC/CREATURE
adds/removes only its own +1 native Paralysis modifier while the marker is active
and effective Poison Resistance (`resistpoison - weaknesstopoison`) is strictly
below the configurable 50% threshold. At exactly 50%, no owned paralysis remains.
It rechecks current resistance while active; raising resistance suppresses it,
lowering resistance can restore it until the original marker expires. Native
magical Paralysis and other modifiers are preserved. Marker duration remains
engine-owned; owned correction is saved/loaded for the current version. The marker
is non-harmful metadata to avoid unintended native Resist Magic scaling; it is
not exposed to spellmaking/enchanting. Do not use it as a general hostile spell.

58 old poison slots were redistributed, preserving existing retained effects,
slot order, potency and beneficial entries. All 79 ingredients retain four
distinct effects. Distribution: Health damage 32, lingering Health damage 32,
paralysis 31. `poison_goop00` previously had four poison slots: it now contains
all three retained effects plus `resistPoison` to avoid a duplicate fourth effect.

The three-effect pass initially left crafting/coating disabled; the coating
implementation below supersedes that temporary state. The2026-10-27 shared
receiver above also makes native Cure Poison end its owned poison paralysis
through a zero-Poison witness, while preserving ordinary magical Paralysis.
Real OpenMW poison damage reduction, marker duration, paralysis animation, cure
and UI require in-game verification. No old-save migration.

## 2026-10-08 — Weapon poison coating

DECIDED / IMPLEMENTED / focused models TESTED / OpenMW gameplay UNTESTED.

### Bottles and crafting

The2026-10-30 unified route above supersedes the original explicit Potions/Poison
mode filtering. Pure poison recipes contain only the three poison effects and
use the existing separate poison perk cap. Ingredient potency, knowledge,
apparatus limits and ordinary potion tiers retain their behavior. There are
15 Requiem-owned single-effect poison
bottles (three effects × five tiers); shared multiple poison effects can use the
existing generated mixture path. Ordinary, unique/quest potions and drinks are
not identified as poison bottles or replaced.

Bottles contain harmless display-only selectors. Inventory use is intercepted by
ItemUsage. Quick keys / scripted player consumption, which bypass that interface,
are handled by onConsume: remove the inert selector, apply the coating or refund
one bottle on validation failure. A bottle must never damage/paralyse its user.

TEST balance in `balance_config.alchemyPoison.profiles`:

| Effect | Magnitude by tier (Bargain → Exclusive) | Duration |
|---|---|---|
| Health damage | 5 / 10 / 15 / 20 / 30 Poison damage per second | 1 second |
| Lingering Health damage | 1 / 2 / 3 / 4 / 6 Poison damage per second | 5 seconds |
| Poison paralysis | no magnitude | 1 / 2 / 3 / 4 / 5 seconds |

Health damage uses a short one-second native Poison payload, rather than an
instant scripted Health subtraction. Both damage variants therefore retain native
Poison Resistance/Weakness/Cure Poison handling. These initial numbers are TEST,
not a finalized balance decision.

### Applying and spending charges

Use a bottle with a Weapon equipped in CarriedRight (melee, bow or crossbow).
Without one, or if it already has charges, reject and retain/refund the bottle.
Arrows, bolts and thrown weapons are not coating targets in this pass. Only a
successful coating consumes one bottle. Without Poisoncraft (`Ядоведение`,
`requiem.alchemy.poison_practical`), the default is `chargesPerApplication=1`.
With that owned perk, the total is the greater of the baseline and
`floor(base Alchemy / poisonPractical.skillStep) * poisonPractical.chargesPerStep`.
The centralized defaults are step25 and one charge per step: base Alchemy
25/50/75/100 gives1/2/3/4 total charges, not an extra baseline charge at100.
Temporary Fortify/Drain Skill does not affect this base-skill progression.
Initial charges are captured once when coating begins; later skill/perk/config
changes cannot refill or resize either a pending or existing coating. Zero charges
delete its ledger entry and tooltip row, allowing
a new poison. Coatings are instance/token-based, not shared across original copies.
Ordinary first coating replaces one equipped copy with a dedicated native record;
protected unique/scripted/Bound weapons retain their original object, with an
uncoated stack remainder split away where necessary. Token item script never
owns/refills charge counts.

The local `RequiemWeaponPoisonHit.observeHit` accepts surviving successful
physical melee/ranged contacts, excluding failed/avoided contacts, magic and
unarmed attacks. The existing combat callback calls it after its single explicit
Avoidance decision, before normalization, instead of a separate earlier hit hook.
Avoided melee preserves its coating charge and dispatches no payload; ranged
release has already spent the shot by design, and avoided contact does not deliver
its payload. See [Blur/combat ordering](COMBAT.md). Focused verification pending;
native gameplay UNTESTED. Melee contacts spend
one charge and deliver its saved native spell payload. Poison ignores spell
absorption/reflection; native Poison resistance is applied once by the engine.
The existing distinct poison-paralysis marker/50% victim rule is reused. Physical
hit/aggression/kill attribution remains on the existing/native routes; poison
retains the physical attacker as its caster. Lethal physical hits spend the charge
but do not apply another payload to an already dead target.

### Exact arrows/bolts, including misses

For each coated launcher shot, a single equipped arrow/bolt uses a fresh generated
record copied from its original immutable record, with the same visible name,
model, enchantment and damage fields. Its distinct ammo ID identifies that exact
projectile in AttackInfo; the launcher itself is not cloned or changed. The global
reservation/equip acknowledgment debits one original ammo only after equip succeeds.
Native `shoot release` plus actual carrier depletion commits one poison charge,
even if the projectile never hits. Cancellation/dry release does not spend poison;
unused carrier cancellation restores the original ammo and its item properties.
Changing launchers/ammo, or actor death, cancels unused reservations.

The launched payload snapshot is independent of later coating/weapon state.
Delayed hits, weapon swapping and multiple charges cannot transfer a missed shot's
poison to another arrow or double-debit its charge. A shot lease is used at most
once, expires after TEST 120 simulation seconds, and ends when a recoverable
carrier becomes an ordinary world/inventory item. Canceling an in-flight shot
is not supported; spent charges are already final. Generated ammo records remain
in the native save database, as other dynamic records do.

### Inventory Extender, NPCs and persistence

The existing Requiem tooltip modifier adds localized poison effects and remaining
charges to the weapon tooltip, directly below Speed and above Enchantment Capacity.
When capacity is hidden, the row still follows Speed; if Speed is absent it precedes
Enchantment Capacity, with end-of-tooltip fallback if neither anchor exists.
Rebuilding removes stale tooltip rows and preserves normal weapon stats. The local
replacement completion calls IE's public `update()` once to rebuild inventory data
after native equipment confirmation, also respecting a later player weapon choice.
This clears a cached temporary third sword without closing inventory. A redraw
alone retains stale item rows. Cancellation/refund and late-carrier cleanup request
the same coalesced player-local rebuild; the pending flag survives current save/load.
NPC/CREATURE victim adapters use the same payload path, and actors
holding pre-coated weapons use the same charge/release rules. NPCs do not decide
to use bottles or coat weapons themselves. Authored/future global NPC preparation
can call `I.RequiemWeaponPoison.coatExistingWeapon(weapon, potionId)` on a singleton
weapon instance. No NPC self-coating intelligence is added; the test fixture below provisions
its own explicitly named NPC trial weapons.

Current-version global save/load stores coatings, token indices, generated proc
IDs, ranged reservations and in-flight payloads. The cache is rebuilt on load/new
game. Token scripts follow native item copies without restoring spent charges.
No old-save migration. Ordinary weapons now receive one dedicated native Weapon
record on their first coating: native restacking cannot merge it with another
copy. Record-to-token lookup preserves the existing charge ledger across native
item transfers even before the item's registration callback; the record is reused
on recoating. Its source-record alias persists after depletion and current load,
so material, damage/speed/value, halberd classification and tempering metadata
continue to use the original equipment rules.

At the user's request, the smithing exception also applies here: artifacts and
`preserveRecordId` items retain their original native object. Native MWScript
weapons retain their local state; Bound weapons retain their temporary lifecycle.
These cases assume the intended unique item, rather than artificially duplicated
scriptless artifacts. Ordinary replacement waits for the inventory destination
before removing exactly one original and consuming the bottle. It copies current
condition/charge/soul/ownership after native movement, then re-equips locally while
respecting a later equipment/spell selection. Current saves own pending movement,
cancellation cleanup and committed equipment recovery. A current full load
reissues an unpaid inventory move once when its destination is absent, since the
native action queue is not saved. Canceled operations release the actor's lock;
late destinations are removed by their pending item callback/record cleanup.
NPC trials wait for an actually held coated weapon before READY, then refresh the
held-weapon reference on activation.

Through Inventory Extender's public context, exactly one positive stolen victim
count follows an ordinary replacement, with unchanged stolen totals and no new
crime call. The native private stolen-record ledger has no public remap API;
base-record-specific native quest/crime checks remain a compatibility limitation
for ordinary dynamic records, as with temper variants. Protected records avoid
that replacement. External code/data files remain read-only. Transfer/drop/trade,
real native stacking and the new artifact exception require live OpenMW checks.

### Validation

Focused models exercise the actual LOAD/global/actor adapters, inert bottle
records, no-weapon/duplicate/direct and quick-key refusal/refund, ordinary potion
exclusion, server recipe mode filtering, player/NPC melee, frozen 1/3-charge
applications, 50%/100% native payload routing, poison paralysis boundary, launcher
misses and dry/canceled releases, exact delayed shot after recoating, recovered
ammo, NPC crossbow, current save/load and the real IE tooltip patch. Additional
resistance, Restoration Poison Protection, projectile delivery and Bound Weapon
models pass. The cached-inventory regression starts with two identical singleton
swords, snapshots the temporary third carrier, then requires native/UI quantity two
after replacement, one equipped/coated and one uncoated. Cancellation and late
cleanup must also clear cached rows without closing inventory. These are model
checks, not confirmation of native gameplay. The user reports the ghost-row fix
appears to work; broader duplicate/transfer/NPC checks remain pending.

See [weapon poison handoff](../CHAT_HANDOFF_WEAPON_POISON.md) and
[OpenMW ItemUsage API](https://openmw.readthedocs.io/en/openmw-0.51.0/reference/lua-scripting/interface_item_usage.html).


## 2026-10-08 — Automatic weapon poison test fixture — IMPLEMENTED / gameplay UNTESTED

The current canonical cumulative starter provisions poison testing through
`alchemyPoison.testFixture`, retaining its public spell library and ordinary
player stats/perk setup. The temporary kit covers all 15 poison bottles, weapons,
ammo and laboratory supplies. Three named NPC targets have fixture-owned exact
0/50/100 effective poison resistance and no automatic Health refill. Activation
of living targets explicitly resets resources/temporary effects. Two separately named
NPCs hold pre-coated melee/crossbow weapons; activation alone starts/stops their
Combat trial and re-coats an empty weapon for an explicitly requested new trial.
No independent NPC coating intelligence is added.

The existing starter delegates to a global setup helper, waits for actor-local
configuration/native equipment confirmation, then uses the ordinary coating
interface. Current save state preserves kit grant, references, owned resistance
and trial status; no load replenishment or duplicate spawn. Disabling the gate
undoes owned resistance corrections and stops those actors' Combat, without
removing these world NPCs. The newer installed startup policy is preserved:
Cure Poison testFixture.enabled=true and autoSpawn=false, including its temporary
self-test spell; Icewind autoSpawn=false. Existing exact saved references of
retired old test fixtures are cleaned by their established startup route;
unrelated actors are untouched. No native Reflect source or external mod changes.

See [test guide](../WEAPON_POISON_STARTER_TEST_RU.md) and
[handoff](../CHAT_HANDOFF_WEAPON_POISON_STARTER.md).

## 2026-10-08 — Correct installation target — installed; file/manifest verification passed

The earlier poison passes were implemented in the disconnected ChatGPT project
mirror `Requiem_PROPERTY_DEBUG_TEST`. OpenMW loads
`/Users/aleksey/Code/Requiem/Requiem`, so those files could not provision the
reported test kit in the running game. The integrated candidate now targets that
actual checkout and preserves its newer unrelated runtime/configuration changes.
The 36 installed files match the tested candidate byte-for-byte; 1009 unrelated
file hashes, including plugins, are preserved. Runtime registration paths and
package inclusion are checked. This does not establish live gameplay.

Fully quit/restart OpenMW and start a new test game
with the current files. Finish character creation before expecting the kit and
targets. Current-version save/load remains supported; no old-save migration.
The pending/live checks belong in [Known Issues](../KNOWN_ISSUES.md); details in
[installation handoff](../CHAT_HANDOFF_WEAPON_POISON_INSTALL.md).


Installation follow-up: generated ammunition must be resolved by its unique
record ID after native moveInto completes; the source handle is consumed by that
move. Player/NPC adapters wait for actual local equipment confirmation before
source-ammo payment. An exact released/depleted carrier or matching first hit can
confirm the first shot if it precedes the acknowledgment; debit/payload happen
once. Canceled pending moves retain cleanup across current saves, avoiding extra
ammo. `alchemyPoison.ammoArmTimeoutSeconds=2.0` gates failed setup. Target reset
removes only temporary active spells, preserving permanent race/equipment effects.
The integrated model tests exercise deferred moves/equipment and both callback
orders. Actual OpenMW visuals and combat remain UNTESTED.
# Live-log correction — 2026-10-08

IMPLEMENTED / focused models TESTED / corrected OpenMW gameplay UNTESTED.
The22:45–22:47 session reaches0/50/100 resistance-target readiness, but weapon
coating and both NPC combat preparations throw `Key not found: MarksmanArrow`.
Installed OpenMW defines `Weapon.TYPE.Arrow` and `Weapon.TYPE.Bolt`; the shared
rules now use those names. The model enum rejects nonexistent keys as native
OpenMW does, covering both coating exclusions and bow/crossbow ammunition pairing.

The same session repeatedly reapplies `p_cure_poison_s` (3164 normalizations).
Instant native potion effects can remain briefly in ActiveSpells; they must not
be recreated by the persistent-effect priority layer. Instant-only potions retain
their native application. Mixed potions retain native instant effects while only
persistent effects enter existing stronger/equal/weaker priority handling.
Queued ActiveSpells.add returns the new instance ID before that instance is
iterable; managed state records that returned ID, avoiding a second normalization
when the queued instance appears. A scan batches concurrent sources to one
strongest candidate per logical effect, avoiding multiple pending native adds. Current-version managed save/load remains;
balance and tier policy are unchanged. Live correction checks are tracked in
[Known Issues](../KNOWN_ISSUES.md).

## 2026-10-08 — Lighter starter inventory

IMPLEMENTED / focused starter model TESTED / gameplay UNTESTED. The cumulative
starter no longer grants iron armor or its shield; existing Armor/Block test
skills stay enabled. The player receives10 iron arrows, with100 bolts and NPC
ammunition unchanged. The rest of the poison kit and public spell library remain.
This changes new provisioning only; current saved inventory is preserved without
migration or automatic trimming. The existing starter model verifies the reduced
stock and that spending three arrows survives load without refill.

## 2026-10-08 — Native spell record API correction

IMPLEMENTED / focused models TESTED / OpenMW gameplay UNTESTED. The22:58 log
shows17 failures when creating the poison payload record, including both NPC
combat preparations. Native enum access is `core.magic.SPELL_TYPE.Spell`;
`core.magic.spells` contains the record store/draft factory and has no TYPE field.
The corrected test mock uses that public structure and rejects unknown spell-store
keys. It reproduces the old exception and passes actual global/local coating,
hit, shot and save/load adapters after the correction. Read-only native/public
API audits found no other concrete mismatch in these paths. The poison design,
balance, ten-arrow starter and current save format are unchanged. Actual native
coating and combat verification after restart remain pending in
[Known Issues](../KNOWN_ISSUES.md).

## 2026-10-08 — Test-fixture combat authority

IMPLEMENTED / focused models TESTED / corrected gameplay UNTESTED. The23:02–23:14
live session confirms all five NPC preparations, including native pre-coated
weapons. It also reveals repeated threat-observer Combat starts on the same actors
while the fixture clears Combat in passive mode, triggering114 OSSC timer errors.
The attached test actor exposes `I.RequiemWeaponPoisonTestActor.isPassive()`;
the shared Requiem Combat-start function defers to this explicit fixture owner.
Three resistance targets and idle weapon trials stay under passive test control.
Activated sword/crossbow trials allow existing native combat and observer retries;
stopping or loading a stopped trial restores the gate. The existing `fighting`
save state is used without migration. Disabled/unconfigured fixtures and ordinary
actors retain default behavior. Awareness, native retaliation/crime and the
external OSSC implementation are unchanged. Pending live checks are in
[Known Issues](../KNOWN_ISSUES.md).


## 2026-10-08 — Preserve poison on ordinary duplicate weapons

IMPLEMENTED / automated models TESTED / OpenMW gameplay UNTESTED. Native
unequip/restack ignores attached Lua scripts and can discard an original coating
reference. Dedicated ordinary record identity, persistent source aliases and
record-token lookup prevent that merge. Artifact/preserveRecordId, MWScript and
Bound originals stay intact. Focused regression models native restacking, delayed
move/equip, cancellation/current saves, separate poisons and exact one-unit
replacement with selected enchantment and IE stolen provenance. The real equipment
metadata/directional consumers retain glass/daedric/halberd and tempered quality.
Native UI, transfer and NPC trial checks still require a restart/game run.

## 2026-10-09 — Poisoncraft application charges

DECIDED / IMPLEMENTED / four focused models TESTED / native gameplay UNTESTED.
The existing practical poison perk also scales weapon-coating charges from base
Alchemy using the formula above. Its existing quality cap and perk graph remain.
The existing local perk publisher includes explicit `poisonPractical` ownership in
`RequiemAlchemyPerkCapChanged`; the global coating authority saves that flag and
reads current base Alchemy when an application begins. Inventory, quick consumption
and player `coatExistingWeapon` applications share the same calculation.
Authored NPC preparation keeps the configured baseline, independent of player
perks/skill; NPC self-coating AI is still absent. The saved coating/pending count
remains authoritative across transfers, charge spending and current-version load.
Taking or removing the perk affects subsequent applications only. No old-save
migration. RU/EN practical-perk descriptions show the charge rule from config.
Regression checks actual applications at threshold boundaries, no-perk high skill,
temporary modifiers, inventory/quick/interface routes, pending snapshots, spent
charges and current load, perk removal/recoat, NPC baseline and four missed shots.
Five modified Lua syntax checks and the existing starter/identity/poison-effect
models pass. Live perk UI and native hit/shot/load validation remain pending.
