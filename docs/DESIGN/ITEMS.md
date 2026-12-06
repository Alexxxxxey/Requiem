## Уникальные модели колец GOTY

DECIDED / IMPLEMENTED · 2026-12-06. Реплейсеры охватывают 13 индивидуальных моделей из Morrowind и Bloodmoon, в том числе повторные записи для тех же артефактов в Tribunal. Среди 179 записей колец трёх официальных мастер-файлов эти модели используют 19 ID. Кольцо Барилзара использует стандартную модель дорогого кольца.

| Оригинал | Основные ID для примерки |
| --- | --- |
| Луна-и-Звезда, кольцо Гирцина | `moon_and_star`, `bm_ring_hircine` |
| Кольца крови, души, сердца | `blood ring`, `soul ring`, `heart ring` |
| Кольца Денстагмера, Учителя, Хаджита, Финастера | `ring_denstagmer_unique`, `ring_mentor_unique`, `ring_khajiit_unique`, `ring_phynaster_unique` |
| Кольцо окружения, Вампирическое, Чернокнижника, ветра | `ring_surrounding_unique`, `ring_vampiric_unique`, `ring_warlock_unique`, `ring_wind_unique` |

Восемь печаток получили новые ободы, огранённые вставки и оправы. Их палитра и узоры на щитках взяты из текстур соответствующего предмета. У Луны-и-Звезды с нуля построены разомкнутый обод, серп, золотая пятиконечная звезда и тёмные вставки. У кольца Гирцина переработаны обод и посадка волчьей головы. У трёх колец Шестого дома сохранены исходные украшения и материалы, ободы скруглены. Для игрока и NPC используются общие модели унисекс и действующие ячейки колец. Шесть дополнительных ID покрывают три музейные версии и три дубликата Шестого дома.

Для мира используются исходные пути `meshes/c`. Если профиль загружает Morrowind Optimization Patch после Requiem, поместить каталог `optional/requiem_artifact_rings` после него в списке каталогов данных. Там находятся мировые модели и инвентарные иконки этих 13 колец. Для примерки на macOS [скрипт запуска](../../tools/preview_artifact_rings.command) добавляет каталог на один сеанс. Пример команды консоли — `player->additem "ring_mentor_unique" 1`.

Иконки отрендерены с игровых NIF на прозрачном фоне в 64 × 64 и проверены в ячейке 32 × 32. Используются исходные имена ресурсов DDS и TGA. В текущем профиле пути к этим иконкам заданы у 18 записей, включая три музейные версии. У технического дубликата `artifact_soul_ring` поле ITEX отсутствует. Игровое кольцо `soul ring` получает новую иконку. [Все иконки в двух размерах](../assets/smith_rings/artifact_ring_icons.png).

TESTED вне игрового окна. Прочитаны 65 игровых NIF, проверены привязки и контакты оправ и декоративных деталей на обеих руках мужского и женского данмера Robert в исходной позе, а также на обеих женских кистях от первого лица при колдовстве, в кулаке и на кадре удара. Контакт обода с кожей в тест деталей не входит. Визуальный осмотр в OpenMW остаётся UNTESTED. [Печатки до и после](../assets/smith_rings/artifact_rings_signets.jpg) · [Пять особых силуэтов](../assets/smith_rings/artifact_rings_emblems.jpg) · [Примерка на кистях](../assets/smith_rings/artifact_rings_worn.jpg).

## Found-only enchantments — 2026-11-13

DECIDED / IMPLEMENTED. Следующие 22 эффекта действуют на предметах, которые ими уже зачарованы. Изучение при разборе, самостоятельное зачарование и заказ у любого зачарователя для них закрыты.

| Группа | Эффекты |
|---|---|
| Оружие | Скорость натяжения лука, скорость атак, скорость атак короткими клинками, пробитие брони одноручным и двуручным оружием |
| Защита и скрытность | Сопротивление ошеломлению и опрокидыванию, сопротивление обычным болезням, сопротивление мору, поглощение заклинаний, приглушение шагов |
| Расход ресурсов и магия | Снижение расхода запаса сил на атаки и блок, экономия заряда оружия, усиление огненных заклинаний, продление призыва даэдра и продление призыва нежити |
| При использовании | Пометка, Возврат, Божественное вмешательство, Вмешательство Альмсиви, Хождение по воде, Отпирание замков новичка и Призванная броня |

Предмет только с запрещёнными чарами сохраняется при попытке разбора. Проверенный смешанный предмет даёт только разрешённые эффекты. Общего продления призыва существ, лечения болезней, отпирания замков ученика и снижения визуальной заметности эти ограничения не касаются.

Для личных чар и заказов требуется подтверждённый источник среди доступных в игре переработанных вещей. Разбор проверенных предметов даёт 53 разных эффекта (36 оружейных или постоянных и 17 форм посохов). Приглушение шагов встречается на защищённых от разбора Ботинках лёгкой походки. [Все 53 эффекта и примеры предметов](../audits/ENCHANTMENT_TRANSFER.md#действующий-список).

## Skooma attribute replacement — 2026-11-08

DECIDED / IMPLEMENTED; actual LOAD/priority/pure/regen/Rest/UI models TESTED / PASS;
native gameplay UNTESTED. potion_skooma_01 now has5-minute fixed euphoria bonuses
and 30 ordinary gameplay minutes of finite lethargy (pause freezes; Wait/Rest
uses normal effect timing), replacing all inherited raw attribute changes.
Preserve the original bottle identity/presentation/economy and ordinary protected
status; the special LOAD/priority owners and Reqtificator policy handle it.
Inventory views retain the bottle without effect glyph overlays, like alcohol;
HUD/Active Effects show the five euphoria bonuses separately.
[Complete contract](ALCHEMY.md#skooma-euphoria-and-finite-withdrawal--2026-11-08).
The current audit also clears Sinyaramen/Quarra through their
[melee replacements](ALCHEMY.md#unique-melee-potions--2026-11-08):304direct item
records remain. Only the two intentionally deferred Fabricant Elixirs remain
among ordinary official attribute-boost potion sources.

## Blinding Speed and Moon-and-Star without attribute boosts — 2026-11-08

DECIDED / IMPLEMENTED; focused automated models TESTED / PASS; native gameplay UNTESTED.
The user replaces raw Speed200 on both original and museum Boots of Blinding
Speed with movement speed+100%, retaining shared Blind100 and its current caps.
Both exact boot profiles use the existing pure movementSpeed effect/consumer;
base Speed, source IDs, protection from learning, story scripts and gold3000 stay.
This supersedes the Oct25 preserved-Speed200 exception and the unused40% proposal.

Moon-and-Star replaces raw Personality5 with actual NPC disposition+30, retaining
its separate Speech checks30. Use the existing pure_bonus_migration owner and
moon_and_star_en; no parallel ring-passive profile, native Charm payload or
attribute boost. Register one inert pure disposition effect (flat, Illusion,
nonlearnable), with shared RU/EN description/numeric presentation and Charm art.
The existing GLOBAL player-disposition publisher adds its live whole-point value
to the root-curve correction. The existing NPC actor ledger applies/saves that
combined correction; no event version, timer, registration or save-schema change.
It works for both/unknown NPC sexes independently of opposite-sex perfume, genuine
Charm, quests/base disposition and the native0..100 final cap. A native-GMST curve
conflict removes only the Personality term. Unequip/paused dialogue/activation and
current load reuse the existing correction/cleanup owners.

Central values: enchantingMvp.bootPassives.profiles movementSpeed100 for the two
aliases; speechcraft.moonAndStar.dispositionBonus30 (dialogueCheckBonus30 retained).
No native master/shared source ENCH/script/model/quest/economy or dependency edits,
engine patch, new acquisition, old-save migration, commit or archive. Current
review JSON/ring CSV are reconciled; native source evidence columns are unchanged.
The existing raw-attribute audit confirms all3artifact IDs are clear.
The artifact-stage baseline was307; after Skooma and the two quest potions,
the current audit leaves304direct findings and two deferred official boosts.
[Native acceptance](../KNOWN_ISSUES.md#blinding-speed-and-moon-and-star-native-checks--2026-11-08).

## Unique Tribunal/Bloodmoon scroll coverage — 2026-11-08

DECIDED / IMPLEMENTED; focused Lua model checks TESTED / PASS; native gameplay UNTESTED.
The approved four playable DLC scrolls and Bloodmoon's test duplicate now use
Requiem-owned selectors and the existing shared scroll receipt/casting rules.

| Origin | Existing BOOK ID | Requiem replacement |
| --- | --- | --- |
| Tribunal | sc_chridittepanacea | Panacea on Touch: cure poison, common and blight disease in one release; living targets only, no Corprus |
| Bloodmoon | sc_savagetyranny | Existing Command Daedra projectile: level ceiling30,60s, ordinary Ward/Mirror/absorption/resistance |
| Bloodmoon | sc_bodily_restoration | Existing Heal Self II, base40 Health with ordinary healing modifiers |
| Bloodmoon | sc_hiddenkiller | Existing finite Invisibility60s with ordinary break conditions |
| Bloodmoon | sc_chappy_sniper_test | Same Invisibility60s; existing test copy, no new world distribution |

Keep the original BOOK IDs/acquisition references; do not edit official masters,
shared native ENCHs, scripts or third-party files. Runtime LOAD replaces each
BOOK's selector/text/presentation/economy, using its incoming model and the
existing compatibility policy. Panacea and Savage Tyranny are canonical entries
under their original IDs; the other three are aliases. Current census90 canonical,
127 aliases,217 selectors; four retained native travel BOOKs give221 starter IDs.
The existing developer starter grants three of each according to its settings;
ordinary loot/quest/distribution records are unchanged.

All use shared virtual school skill25, no Magicka/XP or empowerment, one exact
copy per committed release. Before-release cancellation retains/refunds it;
accepted misses and resisted/blocked hits remain spent. Panacea has a private
inert casting identity, never a new learned/service spell, and applies the three
existing Touch cure records after preflighting the whole combination. Prices:
Panacea150/Savage Tyranny150; common scroll weight0.2. Other entries inherit their
canonical profiles. Config: balance_config.channelScrolls/restorationPanacea.
No old-save migration; current receipt/effect save/load owners remain in place.
Native acceptance remains [pending](../KNOWN_ISSUES.md#official-dlc-scroll-native-verification--2026-11-08).

## Raw attribute item audit — 2026-11-08

USER POLICY DECIDED / AUDITED / remediation PARTIALLY IMPLEMENTED. No raw
attribute increase from item/potion/enchantment/spell magic. Blinding Speed and
Moon-and-Star are now corrected as described above, alongside the DLC scrolls.
Skooma is also corrected in its current special contract above. Sinyaramen and
Quarra now use all-melee damage20%/240s and50%/300s, without raw Strength. The user
explicitly defers the two Fabricant Elixirs below until later DLC work.

Read-only audit covers10active binary content files including the current
Reqtificator winner, then Requiem LOAD changes:2,365weapons,2,029armor,
1,596clothing/jewelry,2,864books/scrolls and725potions (9,579total; includes87
LOAD-created books and39potions). Actual passive compiler, Ten Pace, scroll,
potion, alcohol, pure-bonus, staff-selector and enabled RequiemSunsDusk LOAD
loaders are replayed offline. The optional patch's reviewed external LOAD
prerequisites are listed separately, not counted as observed native items.
Exact contact profiles/other selectors are projected from central config;
inert prerequisite MGEF metadata is stubbed. This is not a running-save test.
Raw effects found: Fortify/Absorb/Drain/Damage/Restore Attribute, with resource
maxima and custom pure bonuses deliberately excluded. No direct native stat-write
commands were found on the scanned item MWScript attachments. Three scripted
spell paths are reported separately: Ring of Azura casts Hand of Azura on pickup
(repairs six damaged attributes100, not a Fortify bonus); TD Namira's Shroud adds
a Personality -30 disguise; TD Olgol Gromuk's Private Notes can teach Unearned
Genius (Intelligence +40for30s). The TD rows are resource-library records, not
proof of acquisition in this profile. Their actual command and payload are in
script_payloads.csv and the JSON, separately from304 direct effect records after
the scroll/artifact/Skooma/unique-potion follow-ups.

Two non-museum official sources intentionally retain direct raw boosts after LOAD:

| Source | Raw attribute payload |
| --- | --- |
| Verminous Fabricant Elixir / verminous_fabricant_elixir | Speed +10,10s |
| Hulking Fabricant Elixir / hulking_fabricant_elixir | Strength +10,10s |

Ordinary reworked official weapons show no raw attribute payload. Three old
museum weapon records still have one: Mace of Molag Bal_x absorbs Strength1–15
for30s, Symmachus dagger_x fortifies Endurance10for1s, Veloth's Judgment_x drains
Agility25for10s. Warlock's Ring_x also fortifies Speed10–20for30s. The existing
reviewed pickup path converts these four records to originals whose current
payloads have no raw attributes; do not call them four ordinary-player leaks.
Both Blinding Speed forms now use movement speed100 without a raw Speed
boost, including the museum target. Native bound_boots Speed10 and bound_gauntlet_right
Agility10 templates also remain. The current Bound Armor generator explicitly
sets enchant='' for non-cuirass copies, so these template effects are not
inherited by our conjured boots/gloves. Further legacy/foreign native Bound
delivery is outside this item-record audit.

All ordinary official Fortify Attribute scrolls and sc_bodily_restoration are
normalized. Bodily Restoration now heals Health instead of repairing attributes.
29scroll IDs with raw inherited attribute payloads are cleared by LOAD, so a
raw-ESM scan would misclassify them. The audit artifacts were regenerated after
the approved scroll/artifact/Skooma/quest-potion changes (304remaining direct item
records). Core potion LOAD removes raw attribute payloads from232IDs; the active
optional Sun's Dusk patch clears five additional templates (237total).
Bug Musk and rewritten alcohol are examples of false positives in a raw-ESM scan.
Both changed quest bottles and both deferred DLC elixirs remain protected from
ordinary normalization; only the two approved exact overrides change effects.

The full loaded-data report has304remaining records:8official (two sources,
four museum aliases and two native Bound templates),282Tamriel
Data and14OAAB. External references include test/library
cells and unplaced NPC/container/leveled definitions. Their existence is not
proof of normal playable distribution; external Lua factories and a current-save
inventory were not executed. Keep these296asset records separate from the two
deferred official sources. Reviewed Sun's Dusk runtime prerequisites are modeled
only to replay our companion's unconditional empty-payload override; native
version/API compatibility is not established by this audit. No third-party data/code was changed.

Artifacts: [JSON with content/source hashes, effects, reference evidence,
normalization and museum targets](../audits/attribute_items/audit.json),
[flat CSV](../audits/attribute_items/items.csv).
[Scripted spell paths](../audits/attribute_items/script_payloads.csv).
Reproduce with tools/audit_attribute_items.py; four Python parser/provenance
fixtures, Lua syntax and the full read-only replay PASS. Native equipped/drunk/
cast outcomes remain UNTESTED. Replacement magnitudes/design are pending.

# Items and Equipment Database

## Shield and two-handed weapon replacement — 2026-11-05

DECIDED / IMPLEMENTED; focused equipment/Bound/current-save/consumer models and
Lua syntax TESTED / PASS; native gameplay UNTESTED. This supersedes the earlier
player-only requirement to wield a one-handed weapon with a shield.
The shared `equipment_compatibility.lua` owner applies the same rule to PLAYER
and NPC: a shield can remain equipped with an empty right hand, a one-handed
weapon, thrown weapon or tool. A newly equipped shield displaces a two-handed
weapon; a newly equipped two-handed weapon displaces the shield. Native types
LongBladeTwoHand, BluntTwoClose/BluntTwoWide, SpearTwoWide, AxeTwoHand,
MarksmanBow and MarksmanCrossbow conflict, including generated/enchanted/Bound
items of those types. Displaced items stay in inventory; removing the winning
item does not automatically restore them. A first-observed or simultaneous
ambiguous conflict prefers the shield, matching robe-style deterministic ties.

Reuse the existing deferred full-map reconciliation, instance identity,
retry/cancellation and public Favorites equip/unequip requests. Compose hand,
robe/body-armor and explicit removals into one fresh map, preserving other gear.
Save `shieldWeaponWinner` alongside the existing robe winner so a pending new
weapon choice survives current save/load; reset observed object maps on load.
`combat.equipmentCompatibility.shieldReplacesTwoHandedWeapon=true` replaces
the old `shieldRequiresOneHandedWeapon` setting. Retry remains0.10s; no numerical
balance changes. NPC gets no player UI or Daedric curse processing.

For a shield displacing a Bound two-handed weapon, the Bound owner's
`prepareEquipmentDisplacement` projects owned-ammunition removal/restoration
into this same map. A successful submission marks `current.equipmentDisplaced`
and suspends Bound's short equip guard until native removal confirms; failed
submissions leave the lifecycle active. Repeated pending updates/current load
retain the ammo projection. Removing the shield before native application
cancels that handoff and resumes normal Bound cleanup. Confirmed displacement
ends the marker/temporary items without restoring a source Demon Bow over the
shield. No second equipment writer or new balance timer is introduced.

Bound Shield no longer rejects casting with an empty or two-handed right hand;
materialization uses the same shared equipment policy. Existing expiry/cleanup
and restoration of a previous shield remain with the Bound owner; a displaced
two-handed weapon is not restored. Remove the obsolete rejection key in RU/EN.
No new owner, registration, native record rebuild, external edit or old-save
migration. [Pending native checks](../KNOWN_ISSUES.md#shield-and-two-handed-weapon-replacement--native-validation-2026-11-05).

## Enchanted item sheen

DECIDED / IMPLEMENTED. Enchantment adds no animated sheen to an item's 3D
model. Core Requiem supplies transparent black DDS frames at the 32 stock
`textures/magicitem/caust00.dds` through `caust31.dds` paths. OpenMW adds
the sampled RGB to the surface, so black contributes no light in any frame.
The same frames also supply the brief glow on objects casting spells and on
targets of native Open, Lock and door telekinesis.

TESTED in stock OpenMW 0.51. At a fixed camera and lighting, the placed Chiding
Cuirass with the override rendered pixel-identically to the ordinary chitin
cuirass that shares its mesh. The stock enchanted version showed moving
highlights. [Remaining checks](../KNOWN_ISSUES.md#enchanted-item-sheen).

## Console-only test provisioning — 2026-10-30

2026-12-07 · IMPLEMENTED / TESTED in OpenMW 0.51.0. After character creation,
`lua rqclothes` grants the fitting wardrobe and one of every Requiem-authored
ring and amulet. The current language addons supply 15 rings and six amulets.
Vanilla jewelry with replacement models retains its original ID and stays outside
the kit. The command activates the same saved carry allowance as `lua rqtest`.
Both commands share one bonus. Only the full kit activates skill and spell setup.

DECIDED / IMPLEMENTED; scoped console/consumer models and registration audit
TESTED / PASS; native acceptance UNTESTED. The user moves all active
test item/spell/skill provisioning behind lua requiemtest (alias lua rqtest)
after character creation. Preserve the existing cumulative item/spell catalogs
and configuration; ordinary startup/loading does not grant them. This covers
the cumulative GLOBAL/PLAYER fixture, smithing books, staff/blanks/soul gems and
bow test kit, optional developer chest fill and Arrille's sample spell stock.
Ordinary staff record registration/payment/gameplay remains independent of test
issuance. The large test carry allowance requires explicit saved activation.
Loading alone never reissues a kit; repeating the command is allowed. Normal
class/race stats and five starting perk points remain ordinary gameplay.
Unregistered historical fixtures stay inactive; no old-save cleanup/migration.
[Checks](../DEVELOPMENT.md#console-only-test-kit--2026-10-30).

## Upper material capacity reserve — 2026-10-26

DECIDED / IMPLEMENTED; numeric TEST / NOT FINAL; focused models TESTED;
native gameplay UNTESTED. The user approves Glass300, Adamantium340,
Indoril340, Ebony380, Daedric600 and Stalhrim800 for both weapons and armor.
Lower materials and all clothing quality capacities stay unchanged. This
supersedes only the corresponding numbers in the initial material-capacity
table, not its Lua-only owner, source/recipient rules or equal capacity across
parts and weapon subtypes.

Keep the existing min(capacity, actual soul) formula and all effect coefficients.
Ebony uses95% of Golden Saint400; Daedric and Stalhrim use400 and retain200/400
capacity for stronger souls. With the existing Health scale, Saint400 gives
Ebony57/Daedric60/Stalhrim60. A permitted600 soul gives Daedric90/Stalhrim90;
an800 soul would give Daedric90/Stalhrim120, but is not currently permitted.
No capacity perk, exceptional-soul multiplier or new effect-strength ceiling.

Actual native special souls1000/1500 still exceed the existing Master600
admission. Their values, gem/perk admission and balance remain a separate open
task. A larger base does not bypass that gate. Fixed staff/active forms, charge
rules and current-created stored strengths remain unchanged. Ordinary400
reference maxima and compatible specialist-kit maxima remain unchanged.
Capacity remains entirely in central Lua; base addons and third-party files
are not rewritten. Generated Reqtificator metadata was refreshed and checked.
Seventeen focused models and five changed-Lua syntax checks pass. A fresh
reference audit runs384960 creationPlan calls/107forms/165routes and preserves all1650
checked strength endpoints and43fixed profiles; individual upper-material
items can still become stronger within these unchanged global ranges.
[Reserve validation](../data/enchanting_capacity/upper_material_reserve_20261026.json).

## Player-created enchantment strength — 2026-10-26

DECIDED / IMPLEMENTED; numeric TEST / NOT FINAL; focused shared-plan, PLAYER/
GLOBAL/NPC and current-save models TESTED; native balance acceptance UNTESTED.
The user's latest correction explicitly removes strict per-effect and global
raw-power ceilings. The strongest ordinary reference is the best currently
eligible base with a Golden Saint soul (`golden saint`, native soulValue400).
Stronger special souls are outside this balancing pass. This supersedes the
preceding capped implementation, including its raw50 and per-effect maxima.

One shared `creationPlan` still serves preview and authoritative self/NPC
creation. Raw power is floor(min(logical capacity, actual soul power)/10), with
minimum1 and no upper clamp. Each existing weapon/passive scale is linear:
round(raw power * perPower), minimum1. Its `perPower` is calibrated to reproduce
that effect's preceding strongest ordinary reference value, without clipping
larger results. All67scales have no `maximum`. `ordinarySoulReference` in central
`enchantingMvp.creation` documents400/id; it is never a gameplay soul clamp.
All weapon and55passive reference budgets are40; Clothing-only Unarmored Armor
uses the actual best robe budget34. One passive scale serves Armor/Clothing;
lesser-capacity jewelry/clothes naturally give less than their former plateau.

Examples at the ordinary reference: Stalhrim800 + Saint400 gives raw40;
Fire35/40 yields35damage, weapon Attack Speed15/40 yields15%, Health60/40 yields
60 and Magicka80/40 yields80. With an admitted stronger600soul and an unmanaged
eligible base of capacity800, raw60 gives53Fire,23%weapon speed or90Health.
These boundary fixtures prove absence of hidden ceilings; they are not a new
source, distribution or special-soul permission. Daedric600/Stalhrim800 now
provide real material reserve above400; usable strength still follows the
lesser of capacity and admitted actual soul power, while charge follows soul.
Existing perk soul gates60/120/180/600 remain; actual1000souls remain rejected.
No special soul values, availability, gem capacity or perk definitions change.

Master pairs keep60% of each rounded single-effect magnitude/duration, rounded
again with minimum1. Raw powerValue, service fees, weapon reserve/cost and1s
contact timing retain their owners. No effect/source/unique/slot policy changes;
fixed staff/active profiles remain fixed. Current-generated strengths persist
exactly through save/load; new coefficients apply when making new items. No
old-save migration, native base-addon rewrite, dependency edit or new controller.

At100/all perks/ordinary400soul, actual compatible specialist kits give+351HP,
+500MP or+49%Attack Speed (34gear+15one-handed weapon). These are distinct builds,
not simultaneous bonuses. Separate maxima are22%general/63%school cost saving;
a real dual general+school kit totals51%, before other bonuses and the existing
80%aggregate cap. HP regeneration gear adds288%of base, or+0.576%maximumHP/s at
the existing0.2%base. Typed armor totals13per piece *9matching pieces =+117AR;
this is additive across sources, not a global18AR rule. Unarmored clothes give
+92AR with robe/cuirass/greaves exclusion preserved. Visual reduction totals78%
from six ordinary sources under the new linear coefficients. Existing aggregate
resistance, absorption, Guard, Impact and visual-detection rules are unchanged.
These are current ordinary reference outcomes, not hard limits.

[Current natural-reference evidence](../data/enchanting_strength/20261026_natural/README_RU.md)
contains min/max5/100, single/dual, source/base witnesses and preservation checks.
[The capped pass](../data/enchanting_strength/20261026/README_RU.md) remains historical
only; its plateau values and per-item ceilings do not describe current rules.

## Factual enchantment text and permanent absorption — 2026-10-26

DECIDED / IMPLEMENTED; Lua presentation/delivery models TESTED; native visual
and combat confirmation UNTESTED. [Equipment description contract](UI.md#factual-equipment-enchantment-descriptions--2026-10-26)
removes generic prose/control tutorials and technical contact timing from
Inventory Extender. Actual amounts, meaningful duration/area/rates and unique
conditions remain. Item-specific RU/EN paragraphs are concise; ordinary staff
facts use existing spell owners rather than a second balance table. No damage,
duration, charge, cost or resistance balance changed.

Shadowsting's active payload is Absorb Health20 with a native1s transfer window,
plus its separate movement slow20%/3s. The HP transfer is permanent: OpenMW
[changes current health directly](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/spelleffects.cpp#L828-L840),
without an expiry refund. The technical1s is hidden in its on-hit description;
the slow's real3s remains. The same contract is checked for all seven reviewed
Absorb Health weapons: Umbra, Black Hands Dagger, Wings of the Queen of Bats,
Gravedigger, Dagoth Dagger, Shadowsting and Blood Axe. The final LOAD-to-global
delivery model checks their real source/payload, single paid application and
empty/retry behavior. Existing Vampiric Ring and Blood Feast Shield direct
transfer consumers also pass. No replacement absorption mechanic or save data.

## Complete equipment world summaries — 2026-10-26

DECIDED / IMPLEMENTED; focused LOAD/source/learning/payment/UI models TESTED;
native OpenMW world rendering and gameplay acceptance UNTESTED. The user now
chooses Eleidon's Ward's presentation: world hover names every equipment power,
while inventory keeps its detailed explanation. This explicitly supersedes the
earlier same-day empty-marker decision, including Goldbrand, Eltonbrand,
Mehrunes' Razor, Auriel and generic melee selectors.

The final registered LOAD owner runs after existing contact, worn and staff
definitions. Real ConstantEffect rows and active primary selector identities
remain intact. Generic contact selectors gain inert short names derived from
their private real payload; Self recipients are named separately. Goldbrand/
Eltonbrand name Fire damage, Razor its lethal proc, Scourge both summoning and
Daedra contact power, Auriel Sunburst. Missing properties come from existing
owners: blocking Mirror, Magebane's resistance, physical artifact Impact,
mental sequences, Crescent's slashing condition, Chrysamere's three properties,
Shadow movement, Hasedoki protection and bound-armor bonuses. No numeric combat,
effect, charge or price balance changes.

`equipment_display_effects` owns exact canonical inert rows. These custom
MGEFs have zero baseCost/native AI rating, no magnitude/duration, harmful or
learning flags, and no VFX/sounds. Stable collision-free IDs encode source
effect, attribute/skill and Self/victim identity. Only whitelisted exact IDs
with canonical parameters count as metadata; arbitrary prefixes or malformed
rows do not bypass source checks. Generic native delivery ignores these rows.
Melee source validation still requires its exact private payload and expected
summary list; hybrid/active validation retains its exact primary selector.
Learning strips only verified metadata before existing full-payload checks.
Created and Bound melee weapons use the same summaries and private payload
owner, preserving current save/load and payment. No old-save migration.
The supernatural contact reader resolves that private payload after excluding
verified summary rows; generated Bound Banish/Turn Undead remains functional.

Recipient-label correction IMPLEMENTED / focused models TESTED / native fit
UNTESTED: the user observed Goldbrand's contact description ending in native
"On Self". The prior descriptor was always Self despite its victim payload.
Contact descriptions now use Touch for victim powers and Self only for actual
Self payloads; MGEF range flags agree. Semantic contact/offensive notes use the
central `itemWorldSummary.descriptionRecipients`; owner defenses/healing stay
Self. Exact metadata validation checks the expected recipient per identity.
This changes descriptions only; actual payload ranges and damage are retained.

Most native effects already describe themselves and remain untouched. Native
arrows/bolts/thrown effects keep existing impact delivery. Unreviewed native
equipment keeps its original descriptions. Hidden cursed Daedra gear and
Barilzar's quest scripts retain their explicitly agreed presentation.

Volendrung has no gameplay enchantment; a description-only zero-cost CE carrier
is declared in `itemWorldSummary.intrinsicItems` and linked by Reqtificator.
Its actual physical Impact remains independent of ENCH/charge. The generated
patch must be enabled for this additional link; base addons and external mods
are not rewritten. Other changes are Lua/localization and require a full game
restart. [Native checks](../KNOWN_ISSUES.md#complete-equipment-world-summaries--native-validation-2026-10-26).

## Reqtificator transport and optional equipment metadata — 2026-10-26

DECIDED / IMPLEMENTED; focused owner/consumer and generator models TESTED;
native OpenMW acceptance UNTESTED. [Generator contract](REQTIFICATOR.md) resolves
the remaining record-replacer boundary. Installed Lua remains the balance
authority; generated native transport applies existing necessary speed/reach,
price, exact mass and ENAM fields over winning independent visual/script data.
Capacity remains exclusively logical. Three base addons are not rewritten.

The optional `reqtificator_generated` layer extends the existing static bundle
and equipment_stats at lower priority than any authored layer. Exact ID/kind/
native subtype validation prevents an imported record from receiving another
slot's former metadata. Known-material imports can use central material
capacity; unresolved items retain native capacity/armor data and explicit
Basic/unknown construction. Existing current-origin ledgers remain shared.
Neither metadata nor classification grants crafting/tempering/disenchantment.
No new gameplay controller, periodic scan, registration or save schema.

## Material enchantment capacities — 2026-10-26

DECIDED / IMPLEMENTED; numeric TEST / NOT FINAL; native gameplay UNTESTED.
User approves the complete proposed tables before effect-strength tuning and
the later [upper-material reserve](#upper-material-capacity-reserve--2026-10-26).
Material determines
capacity, with a modest light/medium/heavy advantage among comparable quality
tiers; Stalhrim must exceed Daedric and be the highest material. Every armor
part of the same material/family uses the same capacity, including ordinary
and tower shields. Existing pauldron and Shirt/Pants/Skirt bans remain separate.
Central `enchantingMvp.itemCapacity` owns all numbers; the shared Lua accessor
applies them without overriding original native item records. Existing authored effect strength,
creation conversion, souls/perks and source/recipient policies stayed unchanged
in that capacity pass; the current strength conversion is specified above.

Approved logical armor capacity, in Requiem UI units:

| Class | Material / family | Capacity |
| --- | --- | ---: |
| Light | Netch leather / ordinary fur | 60 |
| Light | Chitin | 80 |
| Light | Wolf | 100 |
| Light | Snow Wolf | 140 |
| Light | Dreugh | 180 |
| Light | Glass | 300 |
| Medium | Bonemold | 100 |
| Medium | Bear | 120 |
| Medium | Snow Bear | 160 |
| Medium | Orcish | 200 |
| Medium | Adamantium | 340 |
| Medium | Indoril | 340 |
| Medium | Stalhrim | 800 |
| Heavy | Iron | 80 |
| Heavy | Nordic Iron | 100 |
| Heavy | Steel | 120 |
| Heavy | Trollbone | 160 |
| Heavy | Dwemer | 220 |
| Heavy | Nordic Mail | 240 |
| Heavy | Ebony | 380 |
| Heavy | Daedric | 600 |

The class advantage is not a blanket multiplier: Glass300 still exceeds
Iron80. Comparable examples are Chitin80/Bonemold100/Steel120,
Dreugh180/Orcish200/Dwemer220 and Glass300/Adamantium340/Ebony380.
Project classes, not vanilla guesses, apply: Dreugh is light and Stalhrim
medium. Imperial/Velothian constructions sharing a material inherit its
capacity; their differing armor classes do not add another multiplier.
The logical Indoril family is deliberately distinct from ordinary Bonemold.
Physical raw-resource tags alone cannot choose all profiles. Exact family/
inheritance overrides handle Indoril340, NordicIron100, Trollbone160,
NordicMail240 and snow hides; otherwise use canonical material precedence.
Her Hand uses Chitin80, Royal Guard Adamantium340, Brotherhood Leather60;
Morrowind Nordic Ringmail uses its canonical Iron80. Both fake Sunder records
have explicit capacity-only Dwemer220 provenance; combat/material/Smithing
metadata is not rewritten. No rarity multiplier or new enchanting permission.

Approved weapon capacity: use the same material value as armor above where
present; Wood40, ordinary Bone60, Netch60 and Silver140 complete the ordinary
weapon materials. Nordic weapon material uses240. All short/long blades,
one/two-handed axes/blunts, spears, bows/crossbows and casting staves of the
same material receive the same value. No size/weight/
subtype multiplier. Thus Glass300, Ebony380, Daedric600 and Stalhrim800 are
consistent across ordinary weapon and armor recipients. Arrows/bolts/thrown
remain ineligible. Existing staff rank/soul gates are unchanged and checked
against this scale: Wood40 reaches Apprentice, Steel120/Silver140 Adept,
Dreugh180 Expert, Glass300/Ebony380/Daedric600/Stalhrim800 Master. The current
roster has no Master form; the threshold is an eligibility ceiling.

Clothing has four existing quality tiers, not a reliable universal fabric/
precious-metal taxonomy. Approved capacities:

| Quality | Shoes / cloth gloves / belts | Robes | Rings / amulets |
| --- | ---: | ---: | ---: |
| Common | 60 | 100 | 80 |
| Expensive | 120 | 180 | 140 |
| Extravagant | 180 | 260 | 220 |
| Exquisite | 240 | 340 | 300 |

Robes get a modest premium because they occupy cuirass/pauldrons/greaves;
the other clothing recipients share one capacity at each quality. These are
capacity units, not damage or percentage bonuses. The current strength
conversion, actual souls, fixed utility/staff gates and full-kit validation
are specified above. Capacity alone does not resolve all world-versus-crafted
strength differences. Keep all approved
recipient, learning, unique-source, effect-count and save policies unchanged.

IMPLEMENTED source scope:1444records =557weapons+410armor+477clothing, including only
explicitly craftable gap fills beyond the three official masters.477exact clothing-quality rows contain441ordinary-model
provenances and36reviewed special qualities; no runtime localized-name/model/
weight inference. Preserve technical `werewolfrobe` and unlisted flesh weapon
`bm nord leg` (native7), Bound templates, ammo/thrown and forbidden underwear.
Pauldrons receive their material capacity but remain forbidden recipients.

The user's follow-up explicitly requires Lua-only application to preserve
record replacers. `enchanting_rules.capacity` is the common preview/GLOBAL/UI
accessor, backed by pure `equipment_enchantment_capacity.resolve`. Eight
existing staff bases refer to the same central material numbers. Exact source
identity comes from the existing crafted/tempered/coated origin ledgers through
`enchanting_item_overrides.sourceRecordId`; current save/load retains those
ledgers. Existing exact cursed-Daedra identities also retain Daedric600, without
changing curse or source permissions. Unknown third-party items and explicit
technical exclusions keep the winning native capacity; damaged origin chains
or incompatible managed kinds fail closed. No name/model inference or new
save migration. Blank staff admission remains exactly eight original bases.

Static equipment inputs reuse the existing per-container `RequiemStaticData`
owner. No repeated inventory scan, new controller/registration or dependency
edit. Self and NPC creation clone the winning item's model, icon and physical
fields; new generated records use existing provenance rather than rewriting
the original item. Native API capacity may therefore differ from Requiem's
logical capacity; consumers must use the shared accessor.

The latest UI decision hides capacity from ordinary item tooltips, including
blank staffs. Both native and Requiem-owned capacity rows are removed by the
existing finalizer; its former capacity-row producer is removed. The enchanting
menu and actual creation/NPC rules still use the same shared accessor and show
logical capacity there. No capacity value, eligibility, native field or external
UI file changes. Hidden-row and unchanged menu/transaction models PASS; native
visual follow-up UNTESTED.

The initial native bake is SUPERSEDED. It was precisely removed:1242previous
capacity fields restored and202capacity-only overrides removed from each of
the3ownaddons. All3addon hashes exactly match their pre-capacity baseline;
the normal builder has no capacity writer. Earlier ENCH/name/price/physical
overrides remain and require separate compatibility work; this change does
not promise universal replacer compatibility.
[Correction proof](../data/enchanting_capacity/native_capacity_removed_20261026.json).
The earlier [native table](../data/enchanting_capacity/material_capacities_20261026.csv)
and [native-bake proof](../data/enchanting_capacity/native_preservation_20261026.json)
are historical evidence only, not the installed implementation.

The [prior strength audit](../data/enchanting_comparison/README_RU.md) is a
preserved pre-capacity snapshot. A fresh actual creationPlan audit after this
pass executes372988plans/107forms/165comparisons with all variants reachable.
At100/all perks/real400soul, elemental weapon raw power is Iron8/Steel12/
Glass24/Daedric34/Stalhrim40; health reaches40on armor/34on robes/30on jewelry.
The skill5 soul gate still limits maximum6. Generic single/double effect
formula and dual60% were unchanged in that snapshot. Both boot utility routes are now reachable
on Steel120; soul thresholds remain.14/63numeric ordinary maxima still exceed
crafting (4/63even exceed its maximum with their minimum); these are historical
pre-strength findings. [Post-capacity snapshot](../data/enchanting_capacity/strength_after_capacity_20261026.json).
The [implemented strength pass](#player-created-enchantment-strength--2026-10-26)
supersedes that numeric comparison; current native acceptance remains pending.
Model/no-native-write validation PASS; [live acceptance](../KNOWN_ISSUES.md#material-enchantment-capacities--lua-and-replacer-validation-2026-10-26)
remains UNTESTED after a full restart.

## Found versus player-created enchantment audit — 2026-10-26

Historical pre-capacity snapshot; current capacities are documented above.
READ-ONLY AUDIT IMPLEMENTED; model/record validation PASS, native gameplay
UNTESTED. User requests every player-creatable form compared with current world
items at minimum/maximum Enchant skill. No new balance decision or production
change. [Full RU report and tables](../data/enchanting_comparison/README_RU.md)
cover107catalogue keys/165effect-kind comparisons, separating ordinary teachable
sources, protected sources, confirmed distribution and unused templates. Museum
aliases are deduplicated. Own bases include official items and only explicit
craft-gap imports; arrows/bolts/thrown are not crafting recipients.

Actual shared creationPlan is exercised against1705native base candidates and
33distributed living-soul strengths, with566eligible bases and360335plans.
Low scenario is skill5/Fundamentals; maximum100/all perks. Fixed forms also show
their earliest legal5/40/70 gate separately. Knowledge is assumed; missing
ordinary sources do not remove the existing NPC-commission/disenchant route.
Skill has no direct magnitude multiplier: soul gates, capacity and per-effect
scales govern strength; charge efficiency and dual60% remain separate.
Actual general capacity ceilings80weapon/120clothing/225armor yield raw8/12/22,
below configured raw50. Slot restrictions can lower these further. Fixed staff/
active profiles compare payload and charge, never inert selector0/1 values.

Audit identifies a broad created-versus-ordinary strength gap and two configured
armor utility routes with no eligible base: Water Walking needs40capacity and
Levitation80, but qualifying blank Boots reach26.3. Clothing routes work. These
are [open balance/reachability findings](../KNOWN_ISSUES.md#enchantment-strength-comparison--audit-findings-2026-10-26),
not authorization to change formula, recipient rules, sources or artifact power.
No native addon, dependency, price, grant or save-schema change.

## Armor economy and specialist strength — 2026-10-26

DECIDED / IMPLEMENTED; numeric TEST / NOT FINAL; native gameplay UNTESTED.
The [armor economy pass](ECONOMY.md#armor-prices-effect-strength-and-access--2026-10-26)
audits416records and synchronizes410non-Bound native/logical prices.104exact
prices cover102enchanted sources and2plain Auriel identities;3incomplete
ordinary family values are corrected. Only Clavicus strength changes: Speech
checks30/Barter20, superseding its earlier20/15below. All other authored effect
packages, classifications, source/recipient/learning rules, scripts, physical
properties and distribution stay. Museum prices match main items; donation
gold remains separate. Existing startup grants are unchanged. Current saves
use existing owners; no old-save migration or external edit. Scoped models,
native record validation and3addonbuild/check PASS; actual game acceptance
remains [UNTESTED](../KNOWN_ISSUES.md#armor-economy-and-strength--native-validation-2026-10-26).

## Museum shield parity — 2026-10-25

DECIDED / IMPLEMENTED; existing numeric tuning TEST / NOT FINAL, native gameplay
UNTESTED. User requires both exact Tribunal museum copies to share their main
version's private constant ENCH and all passive/block-triggered mechanics:

| Museum ID / preserved script | Effects, identical to main |
| --- | --- |
| `towershield_eleidon_unique_x` / MuseumEleidonsward | Block10, Health100; fixed Health5/s only while the actual shield Guard is READY |
| `spell_breaker_unique_x` / MuseumSpellBreaker | Block10, Magic Resistance20; held-block Mirror200WP/200WP per second |

Central shieldPassives now25identities/23ENCH; no additional ENCH or controller.
Explicit recordIds extend existing Guard resource and blocking-Ward source
authentication to each exact pair, including registered temper origins. Keep
canonical Ward provider/receipt identity and exact equipped object/slot checks;
source change/removal/current-load resets remain shared. Ordinary physical
blocking, actor eligibility, spell/staff priority and one Ward pool stay.
No old on-use healing/Silence/native Reflect payload, Magicka/charge/XP, new
key or learning permission. Both copies stay script-protected/nonlearnable.
Native writer permits only the two exact shared shield ENCH alias pairs,
preserving flags1024/scripts/names/physical/economic/world/quest fields and
original shared ENCH users. Two simple museum startup copies aid comparison.
Authored412profiles/558positivecomponents;23exceptions36components unchanged.
No external edits or old-save migration. [Acceptance](../KNOWN_ISSUES.md#museum-shield-parity--native-validation-2026-10-25).

Focused content/Guard/Ward/source/learning and native-record validation PASS;
all3ownaddons rebuilt/checked. Fresh baseline confirms2new ARMO rows only,
with all previous unrelated record bytes/order preserved. Model/record checks
do not establish native in-game acceptance.

## Official enchanted armor coverage audit — 2026-10-25

IMPLEMENTED coverage complete; native gameplay acceptance remains separate.
Winning ARMO census across Morrowind/Tribunal/Bloodmoon:126original enchanted
identities =102reworked (including both Ten Pace Boots through existing Muffle
LOAD and both museum shields) +18explicitly cleared +6system-owned Bound
templates. No unconverted non-system original armor remains. TD/OAAB are not
enrolled by this original-item pass. [Museum completion](#museum-shield-parity--2026-10-25).

## Four artifact cuirasses and independent equipment auras — 2026-10-25

DECIDED / IMPLEMENTED; numeric tuning TEST / NOT FINAL; native gameplay
UNTESTED. Updated 2026-11-05 at the user's request: remove Shield25 from both
Ebony Mail identities. Its two resistances and poison aura remain; the existing
LOAD owner applies the central profile in RU/EN, with no native addon change.
Current authored scope:412profiles/556positivecomponents;23exceptions36components.
Shield removal passes RU/EN LOAD/actor armor, authored-slot, ordinary-cuirass,
poison-victim and passive-summary models. Native acceptance remains UNTESTED;
the existing common aura fixture failure is recorded in the acceptance link below.

| Artifact / exact main ID | Constant effects |
| --- | --- |
| Lord's Mail / `lords_cuirass_unique` | Magic Resistance25%, Poison Resistance75%, Health regeneration100% (0.2%maxHP/s at current central base) |
| Ebony Mail / `ebon_plate_cuirass_unique` | Fire Resistance50%, Magic Resistance20%, poison aura5HP/s |
| Savior's Hide / `cuirass_savior_unique` | Magic Resistance40%, Poison Resistance75% |
| Dragonbone / `dragonbone_cuirass_unique` | Fire Resistance75%, Health75, Stamina75 |

Each exact Tribunal `_x` museum copy shares its original private ENCH and
mechanics, preserving MuseumLordsMail/MuseumEbonyMail/MuseumSaviorsHide/
MuseumDragonBone; main Lord retains LegionUniform. All8 source/temper origins
are nonlearnable artifacts. All4 main sources enter simple startup grants,
without museum duplicates. Central cuirassPassives now18identities/14ENCH;
common native writer permits only four explicit artifact alias pairs. Source
IDs/names/AODT/economy/capacity/flags/appearance/scripts/world/quest/source ENCHs
are preserved; all3 own addons rebuilt. No external edit or old-save migration.

Ebony is a second exact equipped profile in `equipmentAuras`, with explicit
Armor1/Cuirass source kind/type/slot and both source IDs; Vampiric explicitly
remains Clothing Ring8/LeftRing/RightRing. The existing Cloak owner enumerates
all valid profiles deterministically, authenticates native private constant
ENCH and exactly one matching neutral fixed Self marker, and keeps independent
source epochs/cleanup. A shared spatial/hostility scan per equipment tick serves
both worn auras. Two copies of one unique provider do not stack; Ebony,
Vampiric and one ordinary elemental Cloak can coexist without replacing each
other. No new activation/charge/Magicka/XP/AI/perk scaling or delivery system.

Poison uses existing Cloak radius12feet/tick0.25s and target rules; native poison
resistance/weakness and existing pooled absorption resolve in the common
victim-local owner, without a second MR pass or projectile Ward/Mirror.
Poison never heals or receives a Health-transfer receipt. Only Vampiric keeps
its exact source/item/slot/epoch/cell-bound, expiring/replay-safe Health receipt.
Both authored equipment wearer loops default off; ordinary Cloak visuals stay.
Source removal/change/cell/death/inactive/current-load cleanup is independent;
current saves keep ordinary timed Cloak state, while equipment is rediscovered
and no stale transfer receipt is restored. Separate bounded equipment catch-up
continues to use the common cap and does not alter spell catch-up.

New neutral poisonAura has RU/EN text and an explicit unique/nonlearnable
catalogue identity, not a recipe. Authored410sources/554positivecomponents,
23exactexceptions36components;386passive+24active,14activeforms. Generic slot
matrix remains unchanged. All official enchanted cuirasses are now reviewed
except system Bound Cuirass; snow cuirasses remain blank. Artifact-book prose
is unchanged, with specific inherited/new mismatches tracked for a faithful
later RU/EN pass. [Acceptance](../KNOWN_ISSUES.md#artifact-cuirasses-and-multiple-auras--native-validation-2026-10-25).

Focused model/native-record validation PASS, including shared-aura regressions
and exact8new native records per addon; actual in-game acceptance remains
UNTESTED. Full official winning21record audit confirms18reviewed+2snowcleared+
system-owned Bound Cuirass only.

## First ten enchanted cuirasses — 2026-10-25

DECIDED / IMPLEMENTED; numeric tuning TEST / NOT FINAL; native gameplay
UNTESTED. User approves all ten constant worn replacements below.

| Source / exact record ID | Constant effect | Source learning |
| --- | --- | --- |
| Merisan / `merisan_cuirass` | Fatigue regeneration25% | `fatigue_regeneration` |
| Chiding / `the_chiding_cuirass` | Stamina25 | `fortify_stamina` |
| Heart Wall / `heart wall` | Magic Resistance10% | `resistmagicka` |
| Chest of Fire / `chest of fire` | Fire Resistance15% | `resistfire` |
| Therana reward / `daedric_cuirass_htab` | Carry weight50, matching paired greaves | Protected special reward |
| Dreugh shrine reward / `dreugh_cuirass_ttrm` | Stamina50 | Protected special reward |
| Erur-Dan / `erur_dan_cuirass_unique` | Health regeneration50%, Fatigue regeneration25% | Protected named main-quest source |
| Mountain Spirit / `mountain spirit` | Armor Rating10 | Protected named source |
| Soscean / `ebony_cuirass_soscean` | Health50, retained strength | Protected quest source |
| Her Hand / `indoril_almalexia_cuirass` | Armor Rating10, replacing Heavy Armor skill | Script-sensitive ordinary faction source |

Health regeneration50 is the existing max-Health percentage regeneration input:
central base0.20% *50% gives0.10% of maximum Health per second, without a new
flat-heal formula, extra cast or rest multiplier. Fatigue25 retains the existing
percentage-regeneration units. Shared resource/regen/combat consumers own
Player/NPC/biped equip/removal/current-save behavior. No new runtime controller,
activation, charge, native Reflect, raw skill/attribute or source restoration.
Robes continue to replace actual worn cuirasses under the existing slot rules.

Central `enchantingMvp.cuirassPassives` has10exact Armor1 profiles/10private
constant Self ENCHs. Common LOAD/override/native ARMO readers extend the prior
armor owners. Preserve exact source IDs/names/AODT/economy/capacity/flags/scripts,
appearance, original shared ENCHs and quest/NPC/world references. In particular,
Merisan/fire/shared Therana greaves and `OrdinatorUniform` must remain intact.
Four ordinary sources teach only their complete authenticated private payloads;
six protected sources and registered temper origins remain denied. Therana's
Body carry50 is one exact authored exception, never generic Body carry crafting.

Authored audit now402sources/532positivecomponents/23exactexceptions36components;
378passive+24active identities,14activeforms, unchanged generic matrix. All10
main sources enter simple startup grants; all3 own addons are rebuilt. No
external edit, new registration, old-save migration, physical/economic/name
change or ZIP. Existing RU/EN effect presentation is reused. Read-only quest/
script/lore audit found no concrete old-effect promises requiring text changes.

The four major artifacts and their four museum aliases are implemented in
[the subsequent artifact pass](#four-artifact-cuirasses-and-independent-equipment-auras--2026-10-25).
Bound Cuirass is system-owned and snow cuirasses remain blank.
[Native acceptance](../KNOWN_ISSUES.md#first-ten-cuirasses--native-validation-2026-10-25).

## Remaining six enchanted helmets — 2026-10-25

DECIDED / IMPLEMENTED; numeric tuning TEST / NOT FINAL; native gameplay
UNTESTED. Latest user choices override both earlier unimplemented proposals.
All six use constant worn effects; there is no item activation or upkeep.

| Item / source ID | Approved effect | Learning policy |
| --- | --- | --- |
| Oreyn Bearclaw / `helm_bearclaw_unique` | Health75, Stamina75 | Artifact protected |
| Imperial Silver / `silver_helm_uvenim` | Health25 (ordinary strength selected for testing) | Named quest source protected |
| Her Hand / `indoril_almalexia_helmet` | Restoration spell cost reduction10% | Ordinary faction item, script-sensitive |
| Bear Scent / `bm bear helmet eddard` | Own passive Detect Life50 feet | Special unique protected |
| Bearkind / `bm bear helmet_ber` | Hand-to-hand damage5, all-melee damage10% | Special named source protected |
| Heartfang / `bm wolf helmet_heartfang` | Ranged damage10%, visual detection reduction15% | Named quest source protected |

Oreyn's Tribunal museum copy `helm_bearclaw_unique_x` shares the exact payload;
preserve MuseumHelmBearclaw. Hand keeps OrdinatorUniform and remains ordinary,
not an artifact. Only the six main identities enter simple startup grants.
All seven source policies remain nonlearnable, including registered tempers;
no generic Head crafting or protection bypass follows from the new effects.
Five exact-source Head exception rows add eight components (Oreyn main/museum,
Silver, Bearkind, Heartfang). Detect Life is an existing unique passive outside
the transferable catalogue, not a new enchanting form or slot exception.

Central `enchantingMvp.helmetPassives` now has18 identities/16 constant ENCHs;
the common native helmet writer has25 links including the seven selected-item
sources. Authored audit392 sources/521 ordinary positive components,22 exact
exceptions/35 components;24active sources/14forms and ordinary matrix unchanged.
Existing max-resource/current-save, combat, cost, stealth and detection owners
apply the effects. All-melee10 includes the existing H2H reference calculation;
flat H2H5 retains the existing Normal/Power handling. Visual concealment changes
sight notice only, not movement noise, hearing or skill. Life50 uses ordinary
living-only classification, channel coexistence/range rules and HUD cleanup;
no native DetectAnimal/Reflect, raw skills/attributes, charges or new controller.

Resource/combat/cost bonuses use existing Player/NPC/biped consumers. Detection
HUD and full visual-concealment controller are PLAYER behavior; NPCs can carry
the effect, but no NPC awareness/stealth AI is implemented or claimed here.
Native source ENCHs, item names/looks/AODT/economy/capacities/flags/scripts and
world/quest/museum references remain intact; own addons override seven ENAMs.
No external edit, registration or old-save migration. Current save/load remains.
All official enchanted helmets are now reviewed except the system-owned
`bound_helm`; previously cleared snow helmets remain unenchanted.

The Oreyn sentence in two original artifact books still describes Agility and
Endurance. A faithful later RU/EN lore pass is pending; do not force a Russian
book body into the EN addon merely to replace one English sentence. Existing
Bloodworm lore issue in these same books remains. See [acceptance and limits](../KNOWN_ISSUES.md#remaining-six-helmets--native-validation-2026-10-25).

## Seven bound-armor helmets — 2026-10-25

DECIDED / IMPLEMENTED; tuning TEST / NOT FINAL; native gameplay UNTESTED.
The seven ordinary Morrowind demon/devil/fiend helmets now use selected-item
release through the existing charged-item casting and full Bound Armor owners.
Select a carried copy and use the existing Spell-stance action; wearing the
source is unnecessary. No new key, Magicka, school XP, Quick or empowerment.
Full charge600/cost120 gives five casts. Base lifetime120s, eight pieces,
no shield. Existing quality/trait perks apply; skill-dependent duration uses
item effective Conjuration25 (180s with Mystic Maelstrom).

| Source | Additional full-set trait |
| --- | --- |
| demon helm; demon cephalopod; demon mole crab | None |
| devil helm | Magic resistance15% |
| devil cephalopod helm; devil mole crab helm | Requiem spell absorption15% |
| fiend helm | Shock resistance25% |

Traits live on the generated cuirass; any missing piece, expiry, death or
recast cleans the whole set and its traits. Source-specific lifetime markers
extend the existing owner, including perk duration variants and current saves.
GLOBAL derives the permitted trait from the actual active marker identity,
not arbitrary local effect magnitudes. Cuirass caches include source traits;
perk resistances combine with source resistances without cross-source reuse.
No native Reflect or Spell Absorption payload is introduced.

All seven remain ordinary and teach the plain `item_bound_armor` active form.
It can be crafted only on Head, with minimum capacity80/soul120, fixed cost120
and soul-based maximum charge. Conditional source-only traits are not copied
into the crafted form. Other learning/capacity/charge protections remain.
This adds one form to the recipient matrix (70 total), with24 authored active
sources/14 active forms and385 total reviewed apparel/armor identities.
All511 ordinary positive passive components and17 exact-source/27 component
exceptions remain unchanged. Central config: `channelItems.boundArmor`,
`profiles`, `creation.forms`, `enchantingMvp.apparelSlots`.

Preserve original IDs/names/physical fields/prices/capacities/scripts/flags,
world/quest/NPC/list references and shared source ENCHs. Native overrides
change only the seven ARMO ENAM links to private inert CastOnUse selectors;
three own addons are rebuilt through the common writer. RU/EN descriptions
show central lifetime and traits. Seven simple startup copies are supplied.
Existing NPC selected-item activation/full Bound Armor local-owner parity is
an inherited open gap; this task does not introduce AI or claim NPC use works.
See [acceptance checks](../KNOWN_ISSUES.md#seven-bound-armor-helmets--native-validation-2026-10-25).

## First ten enchanted helmets — 2026-10-25

DECIDED / IMPLEMENTED; numeric tuning TEST / NOT FINAL, native gameplay
UNTESTED. User approves the first10 reviewed helmets under the new
recipient matrix. All bonuses are worn constant effects, with no charged use.

| Item / exact record ID | Constant effects | Learning |
|---|---|---|
| Holy Fire / `helm of holy fire` | Fire-spell damage10% | `fire_spell_damage` |
| Marksman's Helm / `helm of wounding` | Ranged damage5%; RU «Шлем стрелка» / EN “Marksman's Helm” | `ranged_damage` |
| Storm / `storm helm` | Destruction Magicka cost reduction5% | `spell_cost_reduction_destruction` |
| Merisan / `merisan helm` | Restoration Magicka cost reduction5% | `spell_cost_reduction_restoration` |
| Velothian / `velothian_helm` | Magicka regeneration25% | `magicka_regeneration` |
| Icecap / `icecap_unique` | Frost Resistance30% | Protected quest source |
| Frald / `imperial_helm_frald_uniq` | Magic Resistance15%; replaces native Reflect | Protected quest source |
| Gotren / `cephalopod_helm_htnk` | Conjuration Magicka cost reduction10%; Daedra summon duration25% | Protected quest source |
| Masque of Clavicus Vile / `daedric_helm_clavicusvile` | Speech checks20; Barter15% | Protected artifact; social effects remain nontransferable |
| Bloodworm / `bloodworm_helm_unique`, museum `bloodworm_helm_unique_x` | Conjuration Magicka cost reduction15%; undead summon duration50% | Protected artifact; museum script preserved |

Central `enchantingMvp.helmetPassives` owns11 exact source identities/10 private
ENCHs, including one mechanically identical Bloodworm museum alias. Existing
worn content, pure bonuses, spell-cost/regeneration/summon duration and ordinary
source-learning consumers own Player/NPC/humanoid equipment behavior. No new
activation route, effect definition, controller, native Reflect or raw skill/
attribute bonus. Regeneration retains the current percentage units. Alternative
helmet sources are equipment-slot alternatives, never simultaneous worn bonuses.

Five ordinary sources teach only the table's existing form after shared exact
record/private ENCH/complete payload/Armor Helmet/origin authentication. Named
quest items and genuine artifacts remain protected, including registered
temper origins and the script-sensitive museum identity. Do not infer artifact
status from a `_unique` suffix: Masque/Bloodworm use existing artifact evidence;
Icecap, Frald and Gotren are protected quest equipment. The latter two resistance
sources are exact authored-location exceptions only; no general head resistance
recipe or source-protection bypass is added.

The common native ARMO writer preserves IDs, original ENCHs/other users, AODT,
appearance/bodyparts, value/capacity/durability/flags/scripts, Smithing policy,
loot/NPC/quest/museum references. Wounding's one approved RU/EN name change is
the only native name change. Private payloads are ConstantEffect/Self, duration/
area/cost/charge0. Add10 simple startup copies of the main identities, excluding
the museum alias; earlier equipment grants remain. Update11 review rows only,
without broad classification changes. No external edit, new registration or
old-save migration; current worn/native-effect ownership remains mandatory.

The expanded authored audit is378 profiles (361 passive plus17 active),511
ordinary positive components,17 exact-source/27 component exceptions. Further
native helmets and cuirasses await separate review; Snow helmets remain blank,
Bound armor and TD/OAAB additions are outside this batch. Actual helmet UI,
equip/unequip, actor bonuses, ordinary learning, quest/museum and current-save
behavior remain [UNTESTED](../KNOWN_ISSUES.md#first-ten-enchanted-helmets--native-validation-2026-10-25).

Focused actual LOAD/source-learning/shared actor-consumer and summon-duration
models PASS, including head-slot alternatives and current duration status;
expanded378-source matrix audit and test Lua syntax PASS. Native11-source/
10-ENCH temporary three-addon generation and shared gauntlet adapter regression
PASS, preserving original source payloads/Reflect and museum script while
changing only approved links and Wounding's RU/EN name. These checks do not
confirm native gameplay. All3 own addons rebuilt and builder `--check` PASS;
captured before-task comparison confirms only11 new helmet ARMO records/header
counts per addon, all prior unrelated bytes/order intact. All3 source master
SHA256 hashes remain unchanged. Current duration helper/scroll/648 clothing
combinations, five prior apparel source/actor models and201 packaged script
registrations PASS.
Direct quest/museum property text remains compatible; the old Bloodworm
ability sentence in two books is a separate text-only KNOWN ISSUE linked above,
not an extra ability supplied by the new enchantment.

## Apparel and armor enchantment recipient matrix — 2026-10-25

DECIDED / IMPLEMENTED; automated models PASS, native gameplay UNTESTED. User approves
the complete matrix below. Canonical developer-facing policy is
`balance.enchantingMvp.apparelSlots`; existing shared `enchanting_rules`
recipient checks must own both menu orders and authoritative creation for
Player and NPC services. No parallel enchanting system, effect owner or native
slot/capacity patch. Item provenance, unique/source protections, perks, maximum
two passive effects/Master60%, active single-effect rule, charge/payment and
save ownership remain independent gates. Existing magnitude scales remain;
the newly enabled apparel Attack Speed form receives its own scale below.

Implemented in existing shared `effectCompatible` / `selectionStatus` /
`creationPlan`, so PLAYER preview and GLOBAL self/NPC creation agree. An
effect-first passive pair must share an actual anatomical recipient, not only
the broad Armor/Clothing kind; robe Body+Legs union is considered. Unknown/missing
subtypes reject rather than matching absent enum values. PLAYER tooltips list
permitted parts on separate bounded rows, including Clothing-only labels for
Unarmored Armor, with RU/EN parity. No new script registration or native records.

Reference evidence: the [official Requiem6.0.2 plugin](https://github.com/ProbablyManuel/requiem/blob/v6.0.2/Requiem.esp)
retains Skyrim ordinary ENCH WornRestrictions lists (not new Requiem FLST
overrides); the inherited locations are documented in the
[published Skyrim guide](https://primagames.com/eguides/elder-scrolls-v-skyrim-eguide/essentials/inventory/inventory).
The [Requiem6.0.2 changelog](https://github.com/ProbablyManuel/requiem/blob/v6.0.2/components/documentation/src/Changelog.md#requiem-602---unbroken-road--bugfix-pack-2)
explicitly assigns Stability to body, feet, shield and jewelry. The following
Morrowind policy is an approved adaptation, not a claim that Requiem uses these
same extra slots or permits every effect on jewelry in Skyrim.

Recipient categories:

- **Head**: Armor Helmet. **Body**: Armor Cuirass. **Legs**: Armor Greaves.
- **Hands**: either Armor gauntlet/bracer or Clothing glove. Both hands use the
  same permissions; this does not merge their independent equipped slots.
- **Feet**: Armor Boots or Clothing Shoes. **Belt**: Clothing Belt.
- **Shield**: Armor Shield. **Jewelry**: Clothing Ring or Amulet, including both
  ring slots. The two jewelry types have identical permissions in this matrix.
- **Robe**: inherits the union of Body and Legs permissions because the existing
  robe equipment rule replaces cuirass, both pauldrons and greaves. No extra
  effect count, capacity or multiplicative magnitude is granted.
- Every Armor left/right pauldron and Clothing Shirt/Pants/Skirt remains globally
  forbidden, including mod/generated records. Positive capacity never overrides
  the ban. Belts are newly enabled; the former Muffle-only Shoes gate is replaced
  by the complete Feet category. Script/unique/provenance checks still apply.

All55 ordinary passive forms appear exactly once in these35 grouped rows.
`shield` means ordinary Armor Rating, never projectile Ward. The source/item
classification gate is separate from where a known form can be created.

| Form keys and meaning | Permitted recipient categories |
|---|---|
| `fortify_health`: maximum Health | Body, Legs, Belt, Shield, Jewelry |
| `fortify_magicka`: maximum Magicka | Head, Body, Hands, Jewelry |
| `fortify_stamina`: maximum Fatigue | Body, Legs, Feet, Belt, Shield, Jewelry |
| `health_regeneration` | Body, Belt, Jewelry |
| `magicka_regeneration` | Head, Body, Jewelry |
| `fatigue_regeneration` | Body, Legs, Feet, Belt, Jewelry |
| `carry_weight` | Hands, Legs, Feet, Belt, Jewelry |
| `all_melee_damage`, `melee_damage`, `axe_damage`, `blunt_damage`, `long_blade_damage`, `short_blade_damage`, `spear_damage` (7 distinct forms) | Hands, Belt, Jewelry |
| `ranged_damage` | Head, Hands, Jewelry |
| `hand_to_hand_damage` | Hands, Belt, Jewelry |
| `bow_draw_speed` | Hands, Jewelry |
| `short_blade_attack_speed` | Hands, Jewelry |
| `one_handed_armor_penetration`, `two_handed_armor_penetration` (2 forms) | Hands, Belt, Jewelry |
| `stamina_cost_reduction`: attack and block cost | Hands, Legs, Belt, Jewelry |
| `shield`: ordinary flat Armor Rating | Body, Hands, Legs, Belt, Shield, Jewelry |
| `block` | Hands, Belt, Shield, Jewelry |
| `impact_resistance`: stagger/knockdown resistance | Body, Legs, Feet, Belt, Shield, Jewelry |
| `light_armor_per_piece`, `medium_armor_per_piece`, `heavy_armor_per_piece` (3 forms) | Body, Hands, Belt, Jewelry |
| `unarmored_armor` | Clothing Robe, Gloves, Shoes, Belt, Jewelry only; never Armor |
| `resistfire`, `resistfrost`, `resistshock` (3 forms) | Body, Feet, Shield, Jewelry |
| `resistmagicka` | Body, Shield, Jewelry |
| `resistpoison`, `resistcommondisease`, `resistblightdisease` (3 forms) | Body, Legs, Belt, Shield, Jewelry |
| `movement_speed` | Feet, Belt, Jewelry |
| `jump_height` | Feet, Jewelry |
| `fall_damage_reduction` | Feet, Jewelry |
| `muffle` | Feet only |
| `visual_detection_reduction` | Hands, Feet, Jewelry |
| `pickpocket_expertise` | Hands, Jewelry |
| `lockpicking_precision` | Head, Hands, Belt, Jewelry |
| `spell_absorption` | Body, Shield, Jewelry |
| `fire_spell_damage` | Head, Body, Hands, Jewelry |
| `spell_cost_reduction`: all schools | Head, Body, Jewelry |
| `spell_cost_reduction_alteration`, `spell_cost_reduction_conjuration`, `spell_cost_reduction_destruction`, `spell_cost_reduction_illusion`, `spell_cost_reduction_mysticism`, `spell_cost_reduction_restoration` (6 forms) | Head, Body, Jewelry |
| `summon_duration`, `undead_summon_duration`, `daedra_summon_duration` (3 forms) | Head, Body, Belt, Jewelry |
| `weapon_charge_cost_reduction` | Head, Hands, Jewelry |

The existing `attack_speed` weapon form additionally accepts **Hands, Jewelry**
for apparel; its already-approved weapon recipient behavior stays. Add a
central apparel-only magnitude scale: `perPower=0.2`, minimum1%, maximum10%
(TEST / NOT FINAL), instead of applying the existing weapon raw-power1..50%
range to clothing. Weapon creation remains raw-power1..50 and all other scales
and found magnitudes stay. General
weapon speed, Short Blade speed and bow draw speed remain distinct forms and
retain their existing combat consumers. No unarmed/Quick-G throwing/spell speed
bonus is introduced by expanding recipients.

All-melee includes existing unarmed support; the narrower Strength-family
`melee_damage` excludes Short Blade, unarmed and ranged. Unarmored Armor still
disables while any actual Armor is equipped, including a shield, regardless of
raw AR/material/appearance; it is therefore forbidden on Armor recipients.
Regeneration keeps its current units, not a new flat HP/s interpretation.
Typed armor still counts actual armor class/parts and current caps; AP,
absorption/resistances and all other existing caps remain unchanged.

All13 ordinary active utility forms retain their existing single-effect
selected-item release/channel/payment route and fixed school skill25:

| Forms | Permitted recipients |
|---|---|
| `item_almsivi`, `item_divine`, `item_mark`, `item_recall` (4) | Jewelry |
| `item_waterwalking`, `item_levitation` (2) | Feet, Jewelry |
| `item_open_novice`, `item_open_apprentice` (2) | Jewelry |
| `item_detect_enchantment`, `item_telekinesis` (2) | Jewelry |
| `item_restore_health`, `item_cure_common`, `item_cure_blight` (3) | Jewelry |

No new key or separate apparel activation controller. Neither registration nor
slot compatibility grants knowledge or opens a protected source. Uniqueness of
a source and the ordinary status of its logical utility remain separate.

Four positive ordinary types remain explicitly **nontransferable**, even on a
compatible part. These are authored-item distribution guidelines only:

| Authored ordinary effect | Normal authored locations |
|---|---|
| Speech checks | Head, Jewelry |
| Barter | Head, Hands, Jewelry |
| Smithing Improvements | Hands, Belt, Jewelry |
| Light | Head, Shield, Jewelry |

Previously approved Speech on St. Rilms/Conviction shoes and Zenithar hand items
are explicit exceptions. Mixed ordinary sources may still teach allowed components only;
these four never become learnable through mixed-item or staff routes.

True special mechanics remain individually assigned, not new general forms:
Guard-triggered Mirror on approved shields/gauntlets/jewelry; held-Guard Health
restoration, held-Guard Fatigue restoration and successful-paid-block Health
absorption on their approved shields; Vampiric Ring aura; native Speed200 on
Blinding Speed boots paired with our Blind100; and retained plot scripts such
as Barilzar's teleport. The Blood Feast trigger is per successful qualified
block, not HP/s. Mirror uses only our one actor-owned Ward/Mirror pool, never
native Reflect. Authored movement/regen/maximum-Magicka/preparation penalties,
Fire/Magic Weakness, Sun Damage, Silence and our Blind remain item drawbacks,
not learnable forms. Equipment Night Eye/transferable Paralysis stay excluded.

Existing found ordinary items generally match this matrix. Slot gates govern
**new creation** and must not silently deactivate already-authored equipped
effects or weaken source-learning authentication. An exact-source audit found
two ordinary exceptions; preserve their already-approved MR10/Magicka25 rather
than invent replacement effects. Another13 protected identities require
effect/location exceptions; their existing classification/protection is
unchanged, not a blanket relabel as unique. Central
`enchantingMvp.apparelSlots.authoredExceptions` records only these exact
record-ID/effect-key pairs for authored compliance auditing, never generic
creation permission or protection bypass:

| Exact authored record ID(s) | Allowed authored exception(s) |
|---|---|
| `belt of iron will` (ordinary) | `resistmagicka` (10%) |
| `belt of wisdom` (ordinary) | `fortify_magicka` (25) |
| `sanguinebeltsureflight` | `ranged_damage` |
| `aryongloveleft` | `spell_cost_reduction_conjuration` |
| `aryongloveright` | `summon_duration` |
| `bitter_hand` | `resistmagicka` |
| `black_blindfold_glove` | `spell_cost_reduction_illusion` |
| `hortatorbelt` | `fortify_magicka` |
| `artifact_belt_of_heartfire`, `belt of heartfire`, `extravagant_belt_hf` | `resistfire` |
| `peakstar_belt_unique`, `belt of the armor of god` | `resistmagicka` |
| `wraithguard`, `wraithguard_jury_rig` | `resistmagicka`, `resistblightdisease`, `resistfire`, `resistfrost`, `resistshock`, `resistpoison` |
| `icecap_unique` (first reviewed helmets) | `resistfrost` (30%) |
| `imperial_helm_frald_uniq` (first reviewed helmets) | `resistmagicka` (15%) |

The original15 identities retain their approved magnitudes, prices, source
eligibility and native/equipped behavior; recipient policy itself requires no
native addon rebuild. The first reviewed helmet batch adds the two exact-source
exceptions above, bringing the current total to17. Its native payload changes
and build are documented separately. The four excluded ordinary effect
guidelines and unique powers above remain a separate category from these
learnable-form/location exceptions. Remaining unreviewed native helmets and
cuirasses stay outside the authored-profile audit and await later review. The
recipient-matrix task changed no found magnitude, economy, physical capacity,
loadout, plot payload or dependency; its sole new creation scale is apparel
Attack Speed described above.

Current-version crafted/save ownership remains obligatory. No old-save
migration/import, retroactive removal/forgetting or compatibility fallback.
Full-set magnitude/capacity balance across two hands, two rings, belts and
greaves is a later balance review, not a numeric change in this task.
[Validation and remaining audit](../KNOWN_ISSUES.md#apparel-recipient-matrix--native-validation-2026-10-25).

Automated PASS: independent69-form/16-subtype matrix and invalid/missing enum
cases; real PLAYER both selection orders/disabled preservation/tooltips/RUEN;
authoritative GLOBAL rejection with no ingredients spent; full56-passive and
13-active creation/payment/ledger/current-save consumers; unchanged weapon
Attack Speed scaling, source learning/exclusions, staff/ranged/owned-melee,
NPC-service, apparel actor/resource/regeneration and reviewed content models.
Original exact authored audit covered367 profiles/498 positive components and15
source/25 component exceptions. The first reviewed helmet expansion now covers
378 profiles/511 components and17 source/27 component exceptions; all17 active
sources comply. New apparel Attack Speed
uses the existing crafted passive origin/knowledge/current-save ownership.
Broader inherited fixtures have unrelated stale count/reason assertions as
listed in KNOWN_ISSUES; no gameplay TESTED claim follows from modeled checks.

## Slave bracers: permanent Silence; armored hands complete — 2026-10-25

DECIDED / IMPLEMENTED; native gameplay UNTESTED. User chooses constant Silence
on each `slave_bracer_left` / `slave_bracer_right`. Either equipped bracer blocks
ordinary spells under the existing shared casting status rules, including new
Quick/prepared casts and channel preparation/sustain. Existing scroll/enchanted
item exceptions and already-maintained spell rules remain. No new spell gate,
Magicka penalty/drain or paid activation is introduced.

Central `enchantingMvp.gauntletPassives` enrolls both exact Morrowind LBracer9/
RBracer10 records. Private `requiem_gauntlet_slave_l_en` and
`requiem_gauntlet_slave_r_en` are ConstantEffect Self Silence1, duration/area/
cost/charge0. The common worn registrar retains the original shared
`slave_bracer_en` (native Drain Magicka3) and native Silence definition. Existing
RU/EN native effect names/descriptions are reused. The full reviewed family is
now22 item identities/21 private ENCHs; previous20 bonuses and learning policies
remain. Bound2 and already-cleared Snow4 are excluded; no TD/OAAB expansion.

Extend the existing `attribute_effects` equipped-source owner and saved `applied`
ledger with `equippedArmorSilence`, taking the maximum configured Silence value
of exact equipped bracer sources. Authenticate actual Armor LBracer/RBracer,
correct LeftGauntlet/RightGauntlet slot, original ID and private constant ENCH;
inventory/foreign copies/wrong slot or type do not qualify. No inventory/world
scan or separate controller. The native aggregate contribution ensures even
Magic Resistance100 cannot neutralize this equipped drawback. Player/NPC/biped
consumers read the same native Silence. Removing one of two keeps the other
source; removal/death/load use the existing ledger without clearing foreign
Silence. The later2026-11-01 Fork change removes its independent equipped source.

Both are ordinary prison gear, explicitly blocked from disenchanting/learning
(`item-blocked`), not artifacts. Existing no-craft/no-temper policy, IDs, slots,
names/models/physical/economy/capacity/source flags remain. Add2 simple startup
copies and update only2 existing review rows. Slave NPC scripts (`slaveScript`,
`eleedalScript`, `abebaalSlaves`) and Tribunal Dilborn release INFOs continue to
drop/remove these same IDs; no new player equip lock or key/removal system.

Update only visible text of Morrowind lore INFO `3021613648919731009` through
the existing own-addon dialogue builder: shackles impose Silence preventing
spellcasting while worn. Preserve its key/removal statement, topic/links,
conditions/scripts and other response content; provide RU and EN. Source masters
and third-party dependencies stay read-only. Existing native ARMO writer creates
only the2 new private links; original shared ENCH and prior armor are preserved.
Current native CE state and existing applied ledger own save/load; no old-save
migration, new script registration, effect definition, binding or ZIP.

Focused22-source LOAD/RUEN/learning/content, actual equipped-ledger/casting gates
and MR0/100 Player-NPC-biped/save/removal/foreign/Fork models PASS. Existing Fork,
Silence casting, Chrysamere, resource/actor-parity and nontransferable regressions
PASS. Native22-source/3-addon and exact lore4-ring/21-apparel regressions, syntax
and build checks PASS; inherited broad Silence-provider fixture failure remains
documented separately. Build/--check and captured addon baseline verify exactly
2 ARMO plus DIAL/INFO and HEDR count additions per addon (base1279/RU44543/EN1156
total records); every pre-existing record/order and unrelated review row stays
unchanged. Full restart equipment/casting/quest/UI/current-save
gameplay remains
[UNTESTED](../KNOWN_ISSUES.md#slave-bracers--native-validation-2026-10-25).

## Second ten armored hand items — 2026-10-25

DECIDED / IMPLEMENTED; numeric tuning TEST / NOT FINAL, native gameplay UNTESTED.
User approves the next10 proposal with one correction: Bonedancer gives weapon
attack speed5%, replacing the proposed movement5%. All10 have worn constant
passives; Wraithguard additionally activates the existing Mirror while Guard
is READY. No charged activation or temporary attribute/skill buff.

| Item / record ID | Constant bonus while equipped |
| --- | --- |
| Boneweave / `boneweave gauntlet` | Ordinary Armor Rating10 |
| Bonedancer / `bonedancer gauntlet` | Weapon attack speed5% |
| Glory left / `gauntlet_of_glory_left` | Ordinary Armor Rating15 |
| Glory right / `gauntlet_of_glory_right` | Flat unarmed damage5 |
| Hand left / `indoril_almalexia_gauntlet_l` | All melee base physical damage5%, including unarmed |
| Hand right / `indoril_almalexia_gauntlet_r` | Weapon attack speed5% |
| Randagulf left / `gauntlet_fists_l_unique` | Weapon attack speed10% |
| Randagulf right / `gauntlet_fists_r_unique` | All melee base physical damage15%, including unarmed |
| Wraithguard right / `wraithguard` | Ordinary Armor Rating10; Magic Resistance20%; Blight Disease Resistance50%; Fire/Frost/Shock/Poison Resistance10% each |
| Wraithguard repaired left / `wraithguard_jury_rig` | Same passives as the right variant |

Central `enchantingMvp.gauntletPassives.profiles` now contains20 exact source
identities and19 private ENCHs. Existing worn registrar deduplicates the identical
Wraithguard alias pair. Existing pure/Combat/attack-tempo/ranged owners apply the
bonuses to Player, NPC and humanoid creatures. General attackSpeed accelerates
equipped weapon attacks; unarmed cadence remains under its existing rules.
No movement bonus, new pure effect, recipient-slot policy or damage controller.
Ordinary AR uses normal armor/protection/AP, not magical Ward power.

Boneweave, Bonedancer and both ordinary faction Hand gauntlets teach their exact
ordinary Shield/attack_speed/all_melee_damage forms. Glory is a protected quest
reward pair; Randagulf/Wraithguard are protected artifacts, including registered
temper origins. Borrowed private ENCHs, wrong armor types and changed payloads
follow the shared source policy. Earlier10 Horny Fist profiles remain unchanged.

Both Wraithguards use central `blockingWards` gauntlet profiles: fixed100WP,
100WP/s recharge, zero Magicka/charge/extra physical DR, shared start0, delay0.75s
and break lockout1.25s. Extend the existing equipped-source adapter with exact
native LGauntlet/RGauntlet type and corresponding LeftGauntlet/RightGauntlet slot;
registered Smithing origins use the same authenticated armor policy as shields.
The existing local Guard and victim-global Ward/Mirror remain the only owners:
one pool, explicit spell/staff priority, ordinary physical block retained,
shared source-loss/menu/death/inactivity/current-load cleanup. Existing RU/EN
effect labels and blocking reflection description apply to both variants.
No native Reflect is present in their new passive payload. The separate
unsupported native-engine projectile interception gap remains open.

Extend the existing native ARMO writer/source validation and preserve all source
IDs, types, names/physicals/prices/capacities/flags/models, native quests/world
references and shared original ENCHs. Preserve `wraithguardScript`,
`ouch_wraithguard`, `wraithguardEquipped` and Keening/Sunder interaction; the
repaired variant retains its original first-equip permanent Health injury.
Add10 simple startup copies and review metadata (8 updated rows and2 new Hand
rows). Only the2 Slave bracers remain unreviewed; bound2/snow4 and TD/OAAB stay excluded.
No external edits, new script registrations or old-save migration. Current
native CE state and existing Ward reset/save owners remain responsible.

Focused actual LOAD/RUEN/source-learning/bonus/Combat/weapon-tempo models PASS,
including earlier10 unchanged sources and current actor consumers. Shared
adapter/IE/Guard/local Player-NPC-biped/GLOBAL/projectile/one-pool/current-load
models, existing ring/shield/actor Ward regressions and Lua syntax PASS. Native
20-source/3-addon generation/idempotence/quest-script preservation and previous
boots/greaves/shields/snow regressions PASS. Build/--check and baseline proof show
only10 added ARMO/header entries each (base1275/RU44539/EN1152 total records);
every pre-existing native record/order and unrelated metadata row is preserved.
Actual equipment/UI/blocking/quest/current-save gameplay remains
[UNTESTED](../KNOWN_ISSUES.md#second-ten-armored-hand-items--native-validation-2026-10-25).

## First ten armored hand items: Horny Fist — 2026-10-25

DECIDED / IMPLEMENTED; tuning TEST / NOT FINAL, native gameplay UNTESTED. User
approves constant unarmed damage on all10 ordinary Horny Fist gauntlets/bracers:

| Pair, each item | Original skill bonus /30s Use | Constant flat unarmed damage |
| --- | --- | --- |
| Padded cloth bracers | Hand-to-Hand7 | +2 |
| Ordinary netch gauntlets | Hand-to-Hand7 | +2 |
| Bonemold bracers | Hand-to-Hand7 | +2 |
| Strong netch gauntlets | Hand-to-Hand9 | +3 |
| Chitin gauntlets | Hand-to-Hand9 | +3 |

Central `enchantingMvp.gauntletPassives.profiles` carries exact10 Morrowind
ARMO types6/7/9/10 with distinct private ENCHs, constant trigger and existing
`handToHandDamage` pure effect. Shared worn registrar runs after greaves;
Player/NPC/humanoid-creature Combat consumes the same aggregate. Both hands
sum (pairs4/6, mixed5) before existing normal/power/armor/charge rules. Weapon
attacks are unaffected; no parallel damage controller, skill buff or paid use.
Existing RU/EN effect names/descriptions and current native source save/load stay.

All10 ordinary sources teach the existing hand_to_hand_damage form after exact
source/private ENCH/payload authentication; registered temper origins follow
the shared policy. Name/observed rarity does not make these material/quality
variants unique. Retain the weak right Netch's distinct source `_enu`; other
weak5 use dynamic horny fist_en, strong4 masterful horny fist_en. Source native
skill26 is Hand-to-Hand. Padded bracers are ARMO, outside earlier CLOT gloves.
The strong right Netch record has no found native placement/inventory/list/
INFO grant; preserve that state, adding only its temporary startup copy.

Generic native ARMO config reader now accepts scalar or allowed-type tuple,
retaining each exact subtype; all older wrappers keep their source rules.
Existing writer changes only10 ENAM links, with explicit EN names on new EN
records. All3 own addons gain10 armor records/header entries. Preserve IDs
(including embedded spaces), RU source whitespace, physical/economy/capacity/
flags/scripts/models/Smithing and loot/world/quest placement, original shared
ENCHs and all previous armor records. Ten existing review rows become ordinary
learning sources;10 startup copies use the existing simple developer grant.
No migrations, native Reflect, dependency edits, new effect or registration.

Of22 eligible original armored hand records,10 are now reviewed and12 await
separate proposals (Hand2, Boneweave/Bonedancer2, Glory2, Randagulf2, Wraithguard2,
Slave2). Bound2 and already-cleared Snow4 are excluded. Existing other12 powers/
quest scripts remain unchanged; no TD/OAAB expansion.

Focused LOAD/source-learning/Combat and native source/idempotence/preservation
models PASS. Native equip/UI/combat/learning/current-save gameplay remains
[UNTESTED](../KNOWN_ISSUES.md#first-ten-armored-hand-items--native-validation-2026-10-25).

## Reviewed enchanted greaves; official scope complete — 2026-10-25

DECIDED / IMPLEMENTED; numeric tuning TEST / NOT FINAL, native gameplay UNTESTED.
User approves both remaining official enchanted greaves: Therana reward
`daedric_greaves_htab` carries constant carry weight50; ordinary Hand faction
`indoril_almalexia_greaves` carries constant ordinary Armor Rating10. Snow
Wolf/Bear greaves remain blank under the prior removal. No enchanted museum/
bound greaves or adopted TD/OAAB gap fillers were found; no scope expansion.

Central `enchantingMvp.greavesPassives.profiles` authenticates2 ArmorGreaves4
sources from Morrowind/Tribunal. Private `requiem_greaves_therana_en` uses the
existing pure carry bonus, while `requiem_greaves_hand_en` uses ordinary native
Shield10, separate from active Ward/Mirror/Reflect. Existing worn LOAD helper
registers after boots, pure carry/normal AR consumers support Player/NPC/biped,
and current equipment/derived-stat/save owners apply and remove the bonuses.
No extra controller, probabilistic effect, activation, charge or new locale
keys; existing RU/EN carry and Shield labels/descriptions are reused.

Therana is a special unique reward alongside `daedric_cuirass_htab` for
HT_AurielBow100 and remains nontransferable. Isolate its greaves link only:
shared original `theranafeather_en_uniq`, paired cuirass and original quest INFO
stay untouched. Hand greaves originally Fortify Medium Armor5 (SKIL index2)
are ordinary gear on Salas Valor and five temple Hands. Permit one Shield
teaching only after full exact source/private ENCH/payload authentication,
including registered temper origins; foreign borrowed ENCHs do not inherit it.
The teaching is the normal Armor Rating archetype, not an active Ward power.

Native builder extends existing shared ARMO source/writer with narrow greaves
wrappers. Each own addon gains2 exact ARMO overrides/header entries only;
IDs, RU/EN names, appearance, AODT/value/capacity/flags/scripts/world/rewards and
existing Smithing policy stay. All prior8boots/23shields/18snow removals and
other record bytes/order remain. Add both originals to existing startup items;
update2 review rows, preserving historical catalog snapshots. No economy or
save schema change, old-save migration or dependency edit.

Focused actual LOAD/RUEN/learning/carry/AR/current-save models, native source/
generation and affected existing runtime regressions PASS; actual
equip/learning/carry/AR/current-save gameplay remains
[UNTESTED](../KNOWN_ISSUES.md#reviewed-greaves--native-validation-2026-10-25).

## Remaining enchanted boots; official scope complete — 2026-10-25

DECIDED / IMPLEMENTED by user approval of the remaining boots table; numeric
balance TEST / NOT FINAL, native gameplay UNTESTED. All7 distinct official
wearable enchanted boots are reviewed, plus3 museum aliases. Snow Wolf/Bear
boots stay blank; Bound Boots and unenchanted TD/OAAB crafting gap fillers stay
outside this rework. Source masters/dependencies remain read-only.

| Boots | Current effect |
| --- | --- |
| Apostle (`boots_apostle_unique`, museum `_x`) | Selected held Levitation;1200 charge,10/s,5 per0.5s packet,120s full reserve |
| Dwemer Boots of Flying (`dwemer_boots of flying`) | Same held Levitation;300 charge,10/s,5 per0.5s packet,30s full reserve |
| Conoon Chodala (`conoon_chodala_boots_unique`) | Constant movement speed10%; maximum Fatigue50 |
| Her Hand (`indoril_almalexia_boots`) | Constant Impact Resistance20 percentage points within existing75% common cap |
| Wolfwalkers (`wolfwalkers`) | Constant movement speed10%; Fatigue regeneration50% |
| Ten Pace (`tenpaceboots`, museum `_x`) | Existing constant Muffle100 unchanged |
| Blinding Speed (original/museum) | Shared Blind100 plus movement speed100%; Nov8 follow-up replaces native Speed200 |

Five passive boot records (four distinct ENCHs) use the existing worn helper;
three declared armor channel records (two distinct ENCHs) extend channelItems.
Total8 private native boot links; Ten Pace2 retain their prior shared Muffle
registration. Newly approved stats use existing pure readers/owners for Player,
NPC and humanoid creatures, with normal limits/units/removal/current save.
Hand boots are ordinary faction equipment on six official NPCs and teach only
Impact Resistance after full source authentication; Conoon/Wolfwalkers and all
other artifact/special/museum sources stay protected. Wolfwalkers are a named
singleton-owner special source, not declared a quest item merely from rarity.

Selected Armor Boots reuse existing item-list selection, normal preparation,
held provider, GLOBAL exact-copy native charge, interruption/refund and current
save ownership. Effective magic-school skill25; no Magicka/skill XP/Quick/
empowerment. As with existing selected amulets, carrying/selecting is enough;
no new worn requirement or control. NPC activation/timing remains the inherited
selected-item limitation, separate from passive stat parity. Runtime validates
actual Armor.TYPE.Boots, exact record/private ENCH, marker-only payload and
charge/cost; crafted armor retains its existing general recipient rules.
Apostle/museum aliases must have identical mechanics; LOAD preflights both then
registers one private marker/ENCH. Descriptions/remaining charge are RU/EN.

Native builder enrolls armor channels through the same ARMO reader/writer,
skipping them in CLOT extraction. All3 own addons gain exactly6 further boot
records; earlier Blinding2, shields23, snow removals18 and every other native
record/order remain. Original IDs/names/appearance/AODT/value/capacity/flags/
scripts/distribution/quest/museum identity and six shared source ENCHs stay.
Yagrum says the Dwemer enchantment is damaged but promises no random strength
or duration; its short reserve keeps that flavor without RNG. Apostle lore
contains no conflicting numeric/activation promise; no INFO edit required.

Six original startup copies added, completing all7 original test pairs; no
museum proxies, auto-equip, full-charge correction or duplicate-grant logic.
Eight review rows reconcile new powers and preexisting Ten Pace; immutable
catalog snapshots stay. No economy rebalance, save schema/old-save migration,
new controller/registration, native Reflect or dependency edit.

Focused passive/channel/selected/native models PASS. Existing broad
`test_levitation.lua` still stops at legacy-provider assertion493, reproduced
with pre-task config/content/profile snapshots; do not mark it PASS or silently
change unrelated channel behavior. Boot controller/provider/payment integration
is independently covered. Actual equip/flight/charge/quests/save tests remain
[UNTESTED](../KNOWN_ISSUES.md#remaining-boots--native-validation-2026-10-25).

## Boots of Blinding Speed use shared Blind — 2026-10-25

DECIDED / IMPLEMENTED; automated content/native/source/consumer checks TESTED;
native equip/render/quest/save gameplay UNTESTED. User authorizes partial Player
darkening from our Blind and the same Blind effect on these boots. Exact
`boots of blinding speed[unique]` (Morrowind) and museum proxy
`boots of blinding speed_x` (Tribunal) share private `requiem_boots_blinding_en`.
Central `enchantingMvp.bootPassives.profiles` carries2 source-authenticated Armor
Boots5 profiles: custom `requiem_illusion_blind_penalty`100. The Nov8 follow-up
replaces native Fortify Speed200 with pure movementSpeed100; no raw attribute
boost remains on either form. The unused40% proposal is superseded. Other boots
remain governed by the current table above.

Worn penalty is fixed100 and bypasses hostile spell resistance; ordinary Blind
spells still resolve their one defense outcome before applying owned additive
power. Shared weapon Avoidance keeps its75% cap, NPC vision reads the same
aggregate, and Player world darkening caps60% with smooth0.2s transitions.
An expiring spell removes only its delta, preserving worn100; unequipping the
boots preserves an independent remaining spell contribution. No native Blind
or native Reflect payload is used on these two records.

Shared LOAD registers the inert aggregate independently of the enabled spell
roster before any dependent worn ENCH. Existing worn registrar now copies an
explicit affectedAttribute only when supplied; all earlier payloads retain their
shape. Both exact/registered-derived sources stay protected from learning via
the same item policy; private ENCH possession does not open a borrowed source.
Builder extends its existing ARMO source/writer. All3 own addons gain only2
boot records and header counts; original source ENCH/other records/order, item
IDs, RU/EN names, AODT/prices/capacity/appearance, flags and museum conversion
script remain. Add one original pair to the existing starter. No new charge,
active use route, economy rebalance, external edit or old-save migration.
[Shared visual/status](ILLUSION.md#2026-10-25--shared-blind-player-darkening).

## Snow armor unenchanted; all pauldrons forbidden as recipients — 2026-10-25

DECIDED / IMPLEMENTED by explicit user clarification: enchanting is forbidden
for ANY left/right pauldron, independent of set, material, provenance, external
mod, generated/tempered record, perk, effect or self/NPC service. This supersedes
the previous general Armor recipient permission for those two subtypes. The
rule concerns creating enchantments; it does not change armor equipment slots,
physical protection/tempering policy or unrelated source distribution.

Remove native ENAM from18 exact official records: all8 Snow Wolf pieces/all8
Snow Bear pieces (Bloodmoon) and the two Her Hand pauldrons (Tribunal). All16
snow pieces lose original Frost Resistance5; Hand pauldrons lose Poison5 and
Paralysis5. Both full snow sets become blank; their12 non-pauldron cuirasses,
greaves, helmets, boots and gauntlets remain ordinary enchanting recipients
under existing capacity/perk/soul rules. The six cleared pauldrons remain
forbidden, like every other pauldron. Crafting outputs use the same now-blank
source IDs; recipes/materials/perks/tempering permissions stay.

Central `enchantingMvp.unenchantedArmor.profiles` authors exact ID/source master/
Armor type/original ENCH metadata. Existing native builder shares its ARMO
source authentication/writer with the23 reviewed shields, removing only target
ENAM and supplying explicit EN names only when adding a new EN override.
Preserve original capacity, prices, weight, AR, durability, models/icons, scripts,
flags, names and world/NPC/quest references. Native `snow shield` and Hand ENCH
definitions/other users stay; no global effect deletion, runtime equipment
scanner, new controller or third-party data edit. All23 shield records and
other addon bytes/order remain unchanged.18 review rows and startup copies
support inspection; no auto-equip or permanent knowledge removal.

Existing shared `canEnchantItem` rejects actual Armor.TYPE.LPauldron/RPauldron
before capacity/payload/source exceptions; `effectCompatible` independently
rejects all55 passive/all13 active forms for either subtype. PLAYER candidate
lists/all selection orders and GLOBAL self/NPC creation transactions share
these rules and revalidate at commit, so a stale preview/forged request spends
no item/soul/gold and creates no record. Kind-aware enums do not confuse CLOT
numeric types2/3 with Armor pauldrons. Dedicated failure copy is RU/EN.

Normal filled soul-gem use is already replaced by public ItemUsage override;
native NPC Enchanting service is already redirected to the Requiem service UI.
Inventory Extender has no separate creation route. No broad native-capacity
zeroing, dependency edits or external-record patching is needed for this rule.
Current save/load owners stay; no previous-version migration/import is added.

Automated policy/transaction/UI/native preservation checks PASS; full-restart
native rendering/equip/self+NPC/craft checks remain UNTESTED. Native removals
require restarting OpenMW. Historical source catalogs remain immutable evidence;
current state is this contract, the central profiles and authored review rows.

## Final three worn shields; official enchanted scope complete — 2026-10-25

DECIDED / IMPLEMENTED; numeric tuning TEST / NOT FINAL, native gameplay
UNTESTED. User approves all three proposals. Current scope23 official enchanted
shield records is complete:16 ordinary learning sources/seven protected. Prior
batch sections below retain their dated counts. Exclude Bound Shield and museum
proxies; previously unenchanted artifacts (including Auriel's Shield) are not
silently enrolled. No TD/OAAB expansion.

| Original record ID | Approved effects |
| --- | --- |
| `darksun_shield_unique` | Block10; fixed Fatigue5/s while actual shield Guard READY; blocking Mirror100WP/100WP per second; maximum Magicka-100 |
| `indoril_almalexia_shield` | Block10; Impact Resistance20 |
| `goblin_shield_durgok_uni` | Block5; fixed Health1/s while actual shield Guard READY; movement speed-10% |

Block values mean additive percentage points within ordinary Guard's existing
cap. Three private ConstantEffect/Self ENCHs preserve original IDs, names,
models/bodyparts, raw flags, weight/AR/value/capacity, scripts and all world/
quest/NPC references. The final three source ENCHs remain unmodified. Native
builder enrolls exact Morrowind/Tribunal winners; first20 shields and unrelated
records/order remain unchanged in all3 own addons. Add three startup copies to
the existing cumulative developer grant, no auto-equip.

Generalize existing Guard held-resource restoration from Eleidon to configured
Health/Fatigue profiles. Exact current shield/tool/private ENCH, live READY,
input/stance/mobility/resources/menu/pause/death/knockout gates remain. Restore
after normal hold payment: Darksun adds5FP/s, not a cost multiplier or percentage
regeneration, and cannot revive exhausted/broken Guard or virtual Fatigue debt.
Goblin heals1HP/s with the same no-revival/maximum constraints as Eleidon5.
Walking Guard is allowed. Preserve overmaximum resources subject to normal
existing costs. Ordinary original shields avoid Smithing-origin lookups; only
registered generated tempering variants may resolve an origin. Goblin's existing
unique-no-temper/craft exclusion stays.

Darksun uses the existing one-pool blocking Mirror100/100, no charge/Magicka,
scaling or extra physical DR. Native Reflect/Night Eye are absent from its new
payload. Preserve `darksunScript` bytecode/text/message and original Player-only
vampire5HP/s curse exactly; do not invent a new curse controller or extend its
recipient scope. New max-Magicka drawback is a nonharmful pure marker, magnitude
100, through the existing signed resource ledger. Capacity floor0; lowering
capacity clamps current, removal never refills MP. Positive Fortify current/
maximum semantics stay separate, including mixed sources and current saves.
[Resource contract](ATTRIBUTES.md#maximum-magicka-item-penalty--2026-10-25).

Hand shield is normal faction equipment used by five Hands of Almalexia, not a
one-person artifact. It teaches block and impact resistance separately after
exact full source/payload authentication. Darksun stays script-protected;
Goblin retains unique protection. Raw flag1024 on Darksun/Goblin is preserved,
never treated as evidence of NPC-only use. Goblin has a real shield bodypart and
unique Durgok chest placement in Old Mournhold: Tears of Amun-Shae.

Reuse Player/NPC/biped mechanics; no tactical AI, new key/controller, external
mod edit, native Reflect, legacy migration or change to rejected shield bash.
Current-save resource ownership includes signed actual Magicka modifier and
separate positive Fortify magnitude. Automated checks and native acceptance
are distinct; full-restart native testing remains pending.

## Second ten worn shields — 2026-10-25

DECIDED / IMPLEMENTED; balance TEST / NOT FINAL, native gameplay UNTESTED. User
revises the proposed table: Wounds/Spirit retain only block; Saint uses maximum
Health instead of Fatigue; Eleidon replaces percentage regeneration with fixed
healing only while holding the actual shield block. The explicit Shadow answer
chooses Magic Resistance15 instead of the proposed block-cost reduction.

| Original record ID | Approved effects |
| --- | --- |
| `shield_of_light` | Block5; constant Light20 |
| `shield of wounds` | Block5 only |
| `spirit of indoril` | Block5 only |
| `saint's shield` | Block10; maximum Health50 |
| `azura's servant` | Block10; Magic Resistance15; Frost Resistance25 |
| `shadow_shield` | Block5; Magic Resistance15 |
| `shield of the undaunted` | Block5; maximum Fatigue25; Impact Resistance15 |
| `blood_feast_shield` | Block5; base Absorb Health5 on successful paid melee block |
| `spell_breaker_unique` | Block10; Magic Resistance20; block-triggered Mirror200WP/200WP per second |
| `towershield_eleidon_unique` | Block10; maximum Health100; fixed Health5/s while actual shield block is READY |

Block values are additive percentage points of ordinary Guard absorption, within
its existing cap; raw skill and Perfect Parry timing stay. All payloads use
private constant Self ENCHs (duration/area/cost/charge0), existing worn/stat and
Guard owners. Saint's winning native record is Bloodmoon; Eleidon's is Tribunal.
No old Feather/heal/summon/offensive native payload survives on these items;
original shared ENCHs and unrelated users remain unchanged.

Eleidon's new inert `guardHealing` marker describes flat Health/s. Existing
Guard applies it after the actual block cost, only with the matching real
shield/tool, READY, valid stance/input/resources and no menu/pause/death/source
loss. Guard walking remains allowed. Maximum Health, percentage regeneration,
regeneration penalties and spell-healing perks do not scale this fixed source;
cap to current maximum, preserve overmaximum and never revive.

Blood Feast's inert `guardHealthAbsorb` marker is a unique power. Existing Guard
registers a bounded exact hit/victim/spell/source claim before sending one
common owned hit after a successful normal/perfect melee block with positive
Fatigue payment. Full contact-refund perks do not undo that payment. No ranged,
magic, failed/zero/back/unqualified/break contact triggers it. The existing
victim-local elemental hit owner resolves Magic Resistance/Weakness/absorption
once, bypasses projectile-only Ward/Mirror and sends its bounded final-resolved
Health-transfer receipt to the exact Guard owner. Only actual committed
resolved damage, capped against projected victim Health, can fund healing;
Weakness may amplify the base5. No Destruction XP or heavy aura/impact VFX.
This shares Vampiric Ring transfer semantics; queued native damage does not
provide an exact post-HitAction loss acknowledgment.

Claims expire after2s and storage is capped256, from central `blockingItems`.
Consume once; source loss, death or space change irreversibly invalidates the
claim. Lowering Guard alone does not cancel an already successful contact.
Current save/load preserves the monotonic hit sequence and clears pending
claims; stale/replayed credit cannot revive or overfill the owner. Existing
Guard and stream owners support Player/NPC/native biped creatures; AI remains
separate. Tempered shield powers use only the existing registered Smithing
origin, retaining actual instance/type/private ENCH/owner/tool authentication;
foreign copies with a borrowed ENCH are rejected.

Spellbreaker reuses existing `blockingWards` and the one Ward/Mirror pool;
fixed200/200, start0, ordinary shared recharge delay/break lockout, no Magicka,
charge, skill/perk scaling or extra physical DR. Physical block remains. A worn
Warlock Ring and this shield never sum pools. Native Reflect is never applied.
[Ward contract](WARDS.md#equipped-blocking-reflection--2026-10-24).

Five new ordinary leveled/merchant sources teach their exact permitted positive
components; Light remains nontransferable. Shadow remains protected pending
source rarity classification; Undaunted is a legendary MS_WhiteGuar80 unique
reward, Blood Feast has a unique drain power, and Spellbreaker/Eleidon remain
artifacts. Do not add equipment-database artifact flags merely to deny learning.
Current armor total20:15 ordinary learning sources/five protected. Preserve
all source IDs/names/models/physical fields/values/capacities/flags/scripts,
world distribution, museum hand-in proxies and prior smithing policies. Add all
ten to the existing active cumulative developer grant, no auto-equip. No TD/OAAB,
external edits, new binding/controller, source migration or ZIP/commit.

Automated/native validation results are in CHANGELOG_DEV and KNOWN_ISSUES;
implementation is not native-game TESTED. At this batch's completion Darksun,
Hand and Goblin remained; the final batch above now completes them.

## First ten worn shields — 2026-10-25

DECIDED / IMPLEMENTED; numeric balance TEST / NOT FINAL, native gameplay
UNTESTED. The user replaces the earlier proposed Feather/Holy/Veloth bonuses
with ordinary Guard improvement. Blessed/Blessed Tower retain proposed Health25
and add the same Guard bonus; the later explicit correction gives Succour of
Indoril Health25 plus Guard instead of Fatigue25. All are constant while equipped.

| Original record ID | Constant effects |
| --- | --- |
| `feather_shield` | Guard absorption +5 percentage points |
| `holy_shield` | Guard absorption +5 percentage points |
| `holy_tower_shield` | Guard absorption +5 percentage points |
| `velothis_shield` | Guard absorption +5 percentage points |
| `veloths_tower_shield` | Guard absorption +5 percentage points |
| `velothian shield` | Guard absorption +5 percentage points |
| `veloths_shield` | Guard absorption +5 percentage points |
| `blessed_shield` | Maximum Health +25; Guard absorption +5 percentage points |
| `blessed_tower_shield` | Maximum Health +25; Guard absorption +5 percentage points |
| `succour of indoril` | Maximum Health +25; Guard absorption +5 percentage points |

Reuse existing `block` pure bonus and ordinary Guard absorption/cap. No raw Block
skill increase, chance, Perfect Parry change or separate physical DR layer. The
common actor owners apply these bonuses to Player/NPC/biped creatures; tactical
AI is separate. The existing maximum-Health owner removes the bonus on unequip.
Central `enchantingMvp.shieldPassives` and the common worn LOAD helper supply ten
private ConstantEffect/Self ENCHs (duration/area/cost/charge0). The shared source
`veloth's benison_en` and `feather_en` remain unchanged for unrelated items.

All ten are reviewed ordinary sources: no script/native flags/artifact entry;
nine have ordinary leveled/merchant distribution. `holy_shield` also being a
quest reward does not override its ordinary distribution. `veloths_shield` is
an unplaced generic variant, not claimed obtainable in ordinary play. Under the
existing ordinary-effect policy seven teach `block`; the three mixed sources
teach `fortify_health` and `block` separately after complete source/private
ENCH/Armor Shield8/constant payload authentication. Preserve unique protection
and current creation slot/perk/strength rules.

The existing native builder gains an ARMO link adapter alongside its unchanged
CLOT adapter. Only the ten ENAM links change; preserve original IDs, localized
names, models/icons, raw flags, physical AR/weight/value/capacity, scripts and
world/list/quest references. Four Velothian smithing exclusions stay. The old
smithing starter containing four Veloth variants is disabled, so add all ten to
the active cumulative developer item grant, one each, without auto-equip. No external
mod edits, native Reflect, new key/controller or legacy-save migration.

Focused LOAD/Guard/learning and native preservation checks are tracked in
CHANGELOG_DEV; full-restart native equip/block/removal/learning/load remains
UNTESTED. The earlier324-source apparel audit remains a clothing/jewelry-only
snapshot; these ten armor sources are a separate reviewed batch.

## Ordinary apparel enchanting connected — 2026-10-25

DECIDED / IMPLEMENTED; automated integration checks below, native gameplay
UNTESTED. User authorizes the remaining agreed ordinary effects. The existing
catalogue/shared PLAYER preview/GLOBAL destruction and creation transaction now
supports55 ordinary passive kinds, plus13 active forms (Novice/Apprentice Open
are distinct forms). No new input or delivery system. Numeric creation tuning
is TEST / NOT FINAL in the central balance config; found strengths/prices/names,
source native records/quests and all six special-source denials remain.

Within324 reviewed official apparel sources,167 are permitted:160 passive and
seven active,152 newly enabled (145 passive/seven active).39 passive kinds and
six active forms have an approved ordinary source;16 passive kinds and seven
active forms have none in this scope. Registering a form never authorizes
learning it from a unique or unclassified source. Preserve the existing
unplaced Champion Belt and classification-pending Brawlers Belt permissions;
other source uncertainty stays protected. No TD/OAAB expansion.

Presentation follow-up: selected teachings now render as separate effect rows
and tooltip rows with their own icons; RU/EN instruction uses two bounded lines.
The fixed disenchant shell has room for four effects and a shared independent
scrollbar for larger lists. Source rules/knowledge/destruction are unchanged.
[UI layout/status](UI.md#disenchanting-explanation-and-individual-effects--2026-10-25).

An authenticated mixed ordinary passive source teaches permitted positive
components separately;46 newly enabled sources are mixed. It does not teach
penalties, excluded properties or the found combination/strength. Exact item
identity, private ENCH, constant Self/duration0/area0, all effect IDs/magnitudes
and explicit teaches must agree. Genuine unique-component rejection remains;
none of the newly enabled sources needs weakening it. Current-created apparel
uses the existing GLOBAL crafted-origin/save ledger, including exact effects,
so a commissioned two-effect item can later teach its components without
opening generic unreviewed mixtures or foreign copies.

Creation keeps the original perk rules and maximum two effects,
Master requirement and60% strength for each of two passive effects. Central
`enchantingMvp.creation.passiveMagnitudeScales` converts shared power1..50 to
proper units for55 kinds. Existing six scales stay1:1/max50. Examples at max
power: H2H+5, typed armor+2 per equipped piece, all-melee+15%, narrow weapon
families+20%, armor penetration+15%, school cost reduction15%, global cost
reduction/absorption10%, Magic Resistance25%, disease resistances100%, elemental
resistance50%. Health regeneration25 means0.05% maximum HP/s, not25 HP/s.
Keep Strength-family melee, Short Blade and all-melee/H2H bonuses distinct.

Muffle remains footwear-only. The former Muffle-only Shoes exception and Belt
exclusion described the original connection stage; both are superseded by the
approved [full recipient matrix](#apparel-and-armor-enchantment-recipient-matrix--2026-10-25).
Both item-first/effect-first selection and GLOBAL commit must use that shared
policy. Shirts/Pants/Skirts and all pauldrons remain forbidden.

Active ordinary sources: Almsivi/Divine/Mark/Recall/Water Walking amulets,
Hawkshaw Ring and Ring of Mark. Learn only their logical authenticated profiles,
not native selector payloads. Remaining active forms are Levitation, Apprentice
Open, Detect Enchantment, Telekinesis, Restore Health, Cure Common Disease and
Cure Blight Disease; their present source protection remains. Active creation
is single-effect and cannot mix with passive/weapon/staff effects. It uses
central minimum item capacity/soul power and soul-defined native charge, with
fixed release cost or existing channel packet cost, effective school skill25.
Reuse selected-item preparation/release/channel, charge receipts/refunds and
existing utility executors. Current-created profiles travel through the same
GLOBAL handshake/storage/save ledger; exact generated record/ENCH/subtype/
selector/charge authentication rejects foreign lookalikes and tampering.

Health/Magicka regeneration owners now register CREATURE with the common biped
anatomy gate, using ordinary shared formulas, death/range limits and current
active carriers. Nonbiped creature balance stays. Other recipient parity fixes
and native checks are tracked with the integration results; this is mechanical
support, not new NPC decision-making. Biped unarmed item damage supplements its
native base without human normalization. Biped attack stamina-cost reduction
remains a [known exact-native-cost gap](COMBAT.md#humanoid-creature-worn-item-bonuses--2026-10-25);
Guard reduction works. Jump/stealth AI remains separate future work.

Arbitrary crafted summon-duration bonuses retain the existing lifetime owner.
Missing exact UI timers are generated/cached on demand inside existing local/
GLOBAL Conjuration owners, with registered-instance/remaining-time authority,
current-save ownership, stale cleanup and bounded retry. The authored LOAD
cross-product is unchanged. [Contract](CONJURATION.md#created-apparel-and-arbitrary-summon-timers--2026-10-25).

Tests use actual PLAYER/shared rules/GLOBAL learn/create/payment/save owners,
all160 passive sources,55 passive creations and active-form consumers. Exact
payload/provenance/unique/nontransferable/slot/dual/NPC-service guards and
preservation of native addons/source values are required. Native equip/use,
charge/recharge, removal/load and RU/EN UI still need a full-restart game check.

## Four nontransferable ordinary effects — 2026-10-25

DECIDED / IMPLEMENTED; automated models PASS, native gameplay UNTESTED.
Speech checks, Barter, Smithing Improvements and Light remain ordinary but
nontransferable. Found items keep their bonuses. Shared source analysis tracks
these separately from genuine unique powers. Pure-exclusion items cannot be
destroyed for learning; reviewed mixed sources may teach only their allowed
components after full authentication. Jack of Trades teaches Lockpicking only.

The Light staff route is closed too:28 usable casting definitions/27 learnable
forms. Found/current saved crafted Light staffs retain casting and normal
charge, but cannot teach or commission that form. No native Reflect, equipment
Night Eye or transferable Paralysis is added. The old staff self-spell fixture
aggregate-count failure at line36 predates this change; per-profile releases,
including Light, succeed. See current integration status above.

## Ordinary effect transfer policy — 2026-10-25

[Какие зачарования доступны для своих предметов — ревизия 12 ноября](../audits/ENCHANTMENT_TRANSFER.md).

DECIDED / IMPLEMENTED by the connection above. Ordinary source identity and
ordinary effect identity are independent gates. An artifact cannot be destroyed
just because its bonuses also exist on ordinary items. Vampiric draining aura,
block-triggered Warlock Mirror and Barilzar plot teleport remain exceptional.
No further per-effect approval is required for the agreed ordinary kinds, apart
from the four explicit exclusions. Preserve unique/script/source/origin safety
and existing combat/defense caps; native MGEF allowsEnchanting flags are not
changed to expose the Requiem menu.

[Current effect/source matrix](../data/morrowind_enchanted_items/apparel_effect_policy_20261025.json)
contains68 current passive/native keys:59 ordinary positive kinds (55 permitted/
four excluded), seven drawbacks, one unique aura and one protected native
attribute component. It records independent source evidence and current
runtime status; historical audit files remain dated snapshots.

## Apparel learning source review — 2026-10-25

Historical audit stage. Current source counts/permissions are superseded by
[the implemented expansion above](#ordinary-apparel-enchanting-connected--2026-10-25);
its six unique protections, source evidence and unresolved rarity stay valid.

DECIDED / IMPLEMENTED: protect six special learning sources. Scoped Lua models
PASS; native menu/destruction/gameplay UNTESTED. The user's Hortator correction
supersedes earlier permission-preservation language for these six items.
The pre-enrollment generic runtime allowed them because the CLOT records lacked
an item script, protected ID suffix or curated artifact entry. Previous apparel
passes mistakenly retained that technical permission. Official Aryon dialogue
even explicitly calls the robe an ancient artifact. Existing script/artifact
protection is functional; this is a source-classification correction.

| Newly protected source | Provenance |
| --- | --- |
| `hortatorrobe` — Мантия Наставника | Telvanni Hortator reward; four Aryon INFO replies/aryonScript |
| `hortatorring` — Кольцо Наставника | Redoran Hortator reward |
| `hortatorbelt` — Пояс Наставника | Hlaalu Hortator reward |
| `blood ring` — Кольцо крови | Dagoth Gilvoth's sole personal trophy/ward |
| `bm_ring_aesliip` — Кольцо Аэслиипа | Aesliip/BM_Draugr85 reward |
| `belt of the armor of god` — Пояс Доспехов Бога | Elam Andas/town_Vivec55 unique reward |

Each actual profile changes only disenchantable true->false, reason to
special-unique and removal of teaches. Trigger, payload, effects, charge,
prices, raw IDs, names, starter grants and every other config byte remain.
PLAYER preview/GLOBAL destruction share the existing rule, which rejects
explicit false before allowing a transfer. Preserve known archetypes/current
knowledge saving; no forced forgetting or old-save compatibility work.
Do not add an artifact flag to equipment_database merely to block learning:
that would affect Legendary Smithing. Existing review classification flags are
retained; explicit source-learning protection and evidence are authored here.

Current eligible sources21->15: robe0, ring4, belt10, amulet1. These are twelve
Shield/ordinary armor-rating sources, two maximum-Health sources and one
maximum-Fatigue source. There is now no approved maximum-Magicka source within
this324-item clothing/jewelry collection. This does not delete the archetype or
change other equipment, NPC commissioning or already learned knowledge.

Retain Amulet of Shield, three Barrier rings/Lifestone, three Barrier belts,
Hunter/Herder/Khan/Blood/Vigor belts and the two existing edge cases. Brawlers
Belt has only Kaushad as its native holder; its uniqueness remains unproven and
its old permission stays pending classification. Champion Belt is an ordinary
unplaced template with no references in the three masters; retaining its
permission is not a claim that it can be found in ordinary play.13 other retained
sources are directly represented in ordinary leveled lists. No distribution edit.

The [324-item review](../data/morrowind_enchanted_items/apparel_learning_audit_20261025.csv)
and [evidence/status data](../data/morrowind_enchanted_items/apparel_learning_audit_20261025.json)
separate six implemented denials from the PROPOSED / NOT IMPLEMENTED expansion
of the303 previously denied sources:

| Review group | Sources | Meaning |
| --- | ---: | --- |
| Existing archetype candidates | 36 | Ordinary distribution;14 single-effect/22 mixed; no permissions added |
| New archetype/policy required | 120 | Ordinary sources whose effects are not currently transferable |
| Keep protected/no enchantment | 73 | Confirmed special/scripted/quest cases, Sanguine or removed enchantments |
| Provenance needs review | 74 | Insufficient evidence; no inference from a single holder/name/value |

Six clothing-compatible archetypes already exist: Shield, maximum Health/
Magicka/Fatigue, Magicka Regeneration and Movement Speed. The first proposed
14 ordinary single-effect sources are:

| Archetype | Proposed sources |
| --- | --- |
| Movement Speed | Belt of Feet of Notorgo |
| Armor rating | Father's Belt, Watcher's Belt |
| Maximum Health | Amulet of Health, Spirit Charm, Life Ring, Ring of Wounds |
| Maximum Magicka | Belt of Wisdom, Fuddle Charm, Ring of Nullification |
| Maximum Fatigue | Amulet of Stamina, Gripes Charm, Heartstone |
| Magicka Regeneration | Woe Charm |

Mixed candidates require an explicit choice of one/both existing archetypes
and exact full-payload authentication. Learning transfers an archetype rather
than the source's strength or whole combination. Resistances, school cost,
Health/Fatigue regeneration, stealth/security and physical bonuses require a
separate catalogue/power decision; Speech/Barter are currently unique policies.
No silent promotion of a catalogue-unique power or unsupported property.
Learning from a belt does not permit enchanting belts: existing creation slots
remain rings/amulets/robes/left and right gloves. No new source permission,
archetype, slot, external change, native rebuild or registration in this task.

Three real content/learning models retain historical raw/pure baseline evidence
and test the six current denials with known-state, altered source/payload,
registered derivatives and foreign copies. Other15 exact permissions/ordinary
payload guards stay. Metadata changes six of856 entries; other850/order/flags
remain. Three CSVs change notes for exactly six rows; all source13 columns and
other bytes remain. Native addons and shared rules/catalog/Smithing owners are
byte-identical. Full restart reloads the policy for native validation.

## Apparel display names — 2026-10-25

DECIDED / IMPLEMENTED; scoped automated checks PASS, native gameplay UNTESTED.
User approves79
RU/EN name revisions and explicitly retains **Амулет господства / Amulet of
Domination**. The other245 of324 reviewed items retain their current names.
[Approved old/new names](../data/morrowind_enchanted_items/apparel_names_20261025.csv).
These include semantic, wording, abbreviation and trailing-space fixes; some
revisions affect only one locale. Preserve Sanguine Stolid Armor's quest/topic
identity and the other named items outside the explicit list.

One authored bilingual map feeds the existing native apparel writer after its
source-name fallback; omitted name arguments retain previous builder contracts.
Display-name changes are CLOT.FNAM only. Matching visible prose is corrected
inside Requiem-owned INFO overrides through the existing dialogue writer.
Raw item/topic IDs, hyperlink targets, conditions, reward/result scripts,
prices, effects, charges, learning, models and all other native fields remain.
Existing324 startup copies need no new grants. No runtime owner, save schema,
migration, external dependency edit or numeric balance change. Full restart
reloads native names; live inventory/dialogue/journal validation is UNTESTED.

Canonical strings: `tools/apparel_names.json` (79 exact IDs/RU/EN); visible prose:
`tools/apparel_name_dialogue.json` (21 exact INFO IDs in11 original DIAL groups).
The latter covers eight fire-resistant robe mentions, two Elvul glove replies,
two Kaye plain-shirt replies, two charge/stamina amulet journal entries, Fargoth's
reply/journal and five Kaye detection-ring mentions. Remove obsolete restoration/
blinding promises and their obsolete link labels; retain all other explicit
topic-link targets. EN prose keeps original Russian hyperlink tokens because
the installed official DIAL identities are Russian; no guessed aliases or topic
renames. Existing own INFO merges text only, retaining its filters/scripts.

All three addons rebuilt: actual FNAM changes78/78/70 (Base/RU/EN; some approved
rows change only one locale), plus21 INFO/11 DIAL headers each. Record totals
including TES3 are1204/44468/1081. Prior record positions and all non-FNAM bytes,
245 retained items, balance config, review metadata, tutorial script and official
masters remain unchanged. [Dated preservation proof](../data/morrowind_enchanted_items/apparel_names_20261025.json).
Focused name/dialogue/economy and existing native apparel/ring dialogue suites
verify strict enrollment, source/encoding guards, quest/reward/script/header
preservation and idempotence. No runtime Lua or registration change.

## Apparel economy and rare-item comparison — 2026-10-25

DECIDED / IMPLEMENTED; numeric balance TEST / NOT FINAL, native gameplay UNTESTED.
User authorizes the complete price/strength pass after the audit. Exact324
central values change311 prices/preserve13;17 targeted worn profiles gain the
approved-direction specialist bonuses through existing Player/NPC owners.
[Current implementation/table/checks](ECONOMY.md#apparel-prices-and-targeted-strength-pass--2026-10-25).
The [earlier audit](../data/morrowind_enchanted_items/apparel_economy_audit_20261025.csv)
stays a pre-change snapshot. Preserve source/quest/learning/classification and
special Mirror/aura/teleport behavior, Sanguine armor+2/max18/Smithing5%/conditions
and weaker Zenithar Left/Right. Native writer changes only CLOT.value for
pricing; English copies receive explicit names. All324 existing startup grants
stay; no new owner/input/save schema/migration or external dependency edit.
Focused Lua/native/service/preservation checks PASS; full restart for live tests.

## Complete reviewed apparel startup collection — 2026-10-25

IMPLEMENTED; configured coverage/syntax PASS, native issuance UNTESTED. User
requests only filling the existing startup script. Audit found241 of324 reviewed
official apparel/jewelry IDs already covered by additionalTestItems plus the
existing27 Sanguine/14 glove grants. Append the83 missing count1 entries to
balance.magic.alteration.testBootstrap.additionalTestItems:41 belts,29 robes,
nine shirts/pants/skirt with removed enchantments, Sarandas/Rilms/Conviction
shoes and moon_and_star. No auto-equip or new grant controller/event/runtime
behavior, duplicate prevention, full-charge handling or old-save migration.

Fresh evaluation of current balance config confirms all324 IMPLEMENTED IDs from
the four review CSVs are in enabled cumulative issuance (329 raw rows minus
five unused records); three museum proxies stay excluded. All prior config
bytes remain, adding only87 lines/83 grants. Existing onPlayerAdded starter
runs after chargen and0.75s nonpaused world time; ordinary load/start lifecycle
and all previous grants stay. This is configured startup coverage, not a live
inventory observation. No native addon rebuild, balance/effect/localization or
save-schema change. [Native issuance check](../KNOWN_ISSUES.md#complete-apparel-startup-collection--2026-10-25).

## Remaining official apparel completed — 2026-10-25

DECIDED / IMPLEMENTED; native gameplay UNTESTED. User approves the other five
proposals and explicitly changes Barilzar to removal of Summon Fabricant with
no replacement bonus for now. Five permanent worn profiles and one native
ENAM removal reuse existing owners. Original Morrowind/Tribunal/Bloodmoon only;
no OAAB/TD. Numeric balance TEST / NOT FINAL; prices/physical fields preserved.

| Original CLOT / private ENCH or removal | Implemented effect |
| --- | --- |
| `common_shoes_02_surefeet` / `requiem_shoes_surefeet_en` | Impact Resistance15% |
| `helseth's ring` / `requiem_ring_helseth_en` | Magic Resistance25%; Poison Resistance75%; Health Regeneration100 (0.2% maximum Health/s) |
| `variner's ring` / `requiem_ring_variner_en` | Speech checks+15; Barter10% |
| `mazed_band_end` / remove CLOT.ENAM | Original scripted teleport only; no new passive/charge/cast effect |
| `bm_ring_aesliip` / `requiem_ring_aesliip_en` | Maximum Magicka75; Magicka Regeneration25% |
| `bm_ring_marksman` / `requiem_ring_raven_eye_en` | Physical ranged damage15%; bow draw speed10% |

Central shoePassives3/ringPassives113/unenchantedApparel11; selected charged
profiles14 unchanged. Native apparel scope283/272 private/11 removals. Ring CSV
now135 rows (131 IMPLEMENTED/4 excluded unused), adding the five omitted DLC
sources while preserving the original130 rows. Nonrobe/nonjewelry CSV84 now83
IMPLEMENTED/one unchanged unplaced Slippers of Doom. Robes29/29 and amulets81/81
remain complete. Across the four source reviews329 rows,324 resolved and five
unused records; three museum copies redirect to reviewed originals. There are
no remaining individual gameplay candidates in this official enchanted CLOT
scope. Full gameplay acceptance is separate from record/implementation coverage.

Raven Eye's rangedDamage15 covers bow/crossbow/thrown physical damage, not
magic/enchantments. bowDrawSpeed10 affects only shoot-start to full-draw and the
existing full-draw stamina timer, not release/recovery/crossbow reload/throwing.
Existing sources add (two10 give x1.20), class/perk multipliers stay. No raw
Marksman/Night Eye. Speech15 modifies checks, not raw skill. MR/Poison/Impact
retain ordinary90/100/75% caps/weaknesses. Helseth's old Reflect/MR100/Paralysis100/
RestoreHealth10/RestoreFatigue10 packet is fully replaced, not layered beneath
the new one; no universal paralysis immunity or new resistance owner. Poison
retains its existing poison/paralysis rules. HealthRegen100 is0.2% live maximum
Health/s, not100HP/s or native flat10HP/s. Native Reflect remains prohibited.

Aesliip retains Magicka75, with regeneration25 replacing Willpower10 while
preserving its willpower/magic reward theme. Keep its legitimate existing
fortify_magicka teaching via reviewed-ring-passive/constant/teaches metadata;
regeneration is not a second teaching. Do not infer new artifact/quest/special
classification from native flag0x400. Surefeet/Helseth/Raven Eye retain removed-
effect learning denials, Variner retains unsupported Charm denial and Barilzar
has no enchantment. No new archetype/creation eligibility or other teaching loss.

Barilzar's restored mazed_band_end loses only CLOT.ENAM. Keep original
mazedbandEnd_Script/SCRI, all fields/rewards and on-equip Vivec/Mournhold/SothaSil/
Cancel menu, including TR_SothaSil100 redirect to Mournhold High Chapel. Native
mazedband/Summon Fabricant and all other users remain untouched. No Conjuration
cost/absorption or other replacement bonus, new activation key, charge/selected
source, common Mark state or rewritten teleport. Existing script-sensitive
creation prohibition remains after the enchantment removal; no blank ENCH or
item substitution. The separate original mazed_band is unchanged.

Native writer extends the existing declared-removal path to Ring8 and carries
explicit sourceFile for removals as for replacements. Four ring profiles and
Barilzar authenticate exact Tribunal/Bloodmoon sources; no base-game fallback.
Preserve Surefeet's four Baladas/Ondusi book reward variants, Variner's family-
relic reward/shared love_en and existing private Zenithar Wiles, Aesliip's
reward/Willpower text/flag0x400, Helseth holder/flag0x2000 and Raven Eye hollow
stump. Base/RU native names stay source-identical; new EN overrides are explicit
localized names, not an assertion that installed EN masters were audited.
Existing RU/EN effect descriptions cover all bonuses; no new effect/runtime
owner/script registration/dependency edit. Grant one simple copy of all six
without auto-equip or extra issuance logic. Native current-save behavior remains
engine/shared-owner owned; no old-save migration. Full restart reloads native
records and is required for new profile/startup validation.

Config/test syntax and200 registered paths PASS. Three focused Lua models
PASS:113-ring authentic raw/pure/learning and real Player/NPC consumers,
three shoes including Surefeet actual Impact15/cap75/raw-pure denial, and
Barilzar no-ENAM/actual script-sensitive learning/creation policy. Seven valid
ring teachings remain including Aesliip; its max/current/save-load ownership
preserves spent Magicka without refill. Helseth caps/regen, Variner Speech/
Barter and Raven Eye actual ranged handling/stamina phases cover one/two/mixed/
removal. Bow draw-only effect composes with class/perks; crossbow/throw/release
and native Night Eye remain absent/unchanged as specified. Two existing ranged
handling/tempo and Sanguine bow consumer regressions PASS. No runtime owner edits.

Eight existing native apparel suites plus focused remaining-apparel quest/
script/source model, dialogue/builder/check/Python syntax/preservation proof
PASS. Each addon adds only six CLOT/header count,1131/44395/1008 including TES3;
apparel283/272/11. All previous native bytes/order/three masters remain. JSON856:
one existing Surefeet update/five DLC additions, other850 entries/old flags
preserved. Ring CSV135 retains all130 prior rows/source bytes; clothing84
changes only Surefeet's review tail,83 other rows/all13 source prefixes remain.
Proof includes18 source quest/script/shared-ENCH/holder hashes; no SCPT/INFO/DIAL
overrides. Barilzar changes only ENAM, source teleport script/destinations/
TR_SothaSil100 redirect stay. Config adds18 lines for six profiles/six grants
plus one relevant comment; all other previous config bytes preserved.
Proof: `/tmp/requiem-dlc-six-native-20261025/preservation_proof.json`.
Native equipment/UI/quest/combat/current-save gameplay remains UNTESTED.
[Native checklist](../KNOWN_ISSUES.md#remaining-official-apparel--native-validation-2026-10-25).

## Apparel and jewelry coverage audit — 2026-10-25

AUDITED; the six gaps discovered here are now implemented in the completed
section above. The earlier130-row ring census covered Morrowind.esm only.
Official winning enchanted CLOT source records total332: originally324 rows in
four review CSVs, three museum ring copies and five omitted DLC rings. Add the
five DLC sources to the existing ring CSV; current329 review rows cover every
original official source except the three museum proxies.

Current nonrobe/nonjewelry83/84 resolved (73 replacements/10 removals), robes29/29,
amulets81/81 and rings131/135 (130 retained/replaced effects plus one Barilzar
removal). The five deliberately untouched unused records are slippers_of_doom,
akatosh's ring, artifact_blood_ring, artifact_heart_ring and artifact_soul_ring.
Surefeet was an actual four-variant Baladas book reward, and the five DLC rings
had not been individually reviewed despite generic effect migration/suppression.
The new completion resolves these exact omissions without enrolling OAAB/TD.

The separate ring_phynaster_unique_x/ring_warlock_unique_x/ring_vampiric_unique_x
museum scripts remove a picked-up copy and grant the already reviewed original;
they are not three additional wearable effects to redesign. Source/master counts
and review coverage do not certify actual native equipment/quest gameplay.
[Current validation scope](../KNOWN_ISSUES.md#enchanted-apparel-review--2026-10-19).

## Final six utility rings — 2026-10-25

DECIDED / IMPLEMENTED; native gameplay UNTESTED. User approves all six from the
final table. Original Morrowind Ring8 only; no OAAB/TD. At this batch's completion: central worn profiles109,
selected charged sources14 (seven amulets/seven rings), census126 IMPLEMENTED/
4 UNREVIEWED of130: all base-game candidates are complete; the four unreviewed
rows are previously excluded unused duplicates, not pending gameplay items.
Numeric balance TEST / NOT FINAL; original item prices/physical fields remain.

| Original CLOT / private ENCH | Effect / mode | TEST charge |
| --- | --- | --- |
| `adusamsi's_ring` / `requiem_ring_adusamsi_en` | On-use Requiem Divine Intervention | 40/8, five uses |
| `detect_enchantment_ring` / `requiem_ring_detect_ench_en` | Held Requiem Detect Enchantment, existing150ft HUD detection | 250,4/s,0.5s/2 packets;62.5s full |
| `fenrick's doorjam ring` / `requiem_ring_fenrick_en` | Permanent worn Lockpicking Precision15% | No charge |
| `mark_ring` / `requiem_ring_mark_en` | On-use shared Requiem Mark | 90/18, five uses |
| `recall_ring` / `requiem_ring_recall_en` | On-use shared Requiem Recall | 90/18, five uses |
| `ring of telekinesis_unique` / `requiem_ring_distant_hand_en` | Held Requiem Telekinesis item pull/hold | 300,10/s,0.5s/5 packets;30s full |

Precision15 uses the existing worn/pure/security modifier: strain wear is
multiplied by0.85 for this source alone, without changing lock tiers, raw skill,
correct-zone width, tool/perk gates or automatically opening/locking objects.
No new effect or native Lock. Both ring slots use the existing worn reader.

Five utilities extend balance.channelItems.profiles. Select the exact inventory
copy in the ordinary magic list, Spell stance and normal Use. Intervention/
Mark/Recall retain prepared READY/button-up release and the existing teleport
executor, destination restrictions, three-slot mark state and active mark.
They do not create an item-specific mark store. Held Detection/Telekinesis
retain their explicit spell visual profiles and current preparation, with the
existing channel pose. No new input, Magicka, learned spell, school XP, Quick
or empowerment; item Silence/Sound exemptions remain. Authored effectiveSkill25
is item metadata, not a change to the separate FINAL scroll skill rule.

Detect's existing provider now accepts authenticated selected items for its
legacy aliases and safely handles their absent channel metadata. The existing
HUD/categories/read-only scans/range stay. Telekinesis's existing provider now
receives castSource through the controller's existing four-argument bridge and
consumes confirmed paid seconds; normal spell Magicka remains unchanged.
Retain rendered-camera targeting, range1800/break3000, speed/physics settings,
item ownership/count and current Lua Physics/fallback placement transports.
No new detection or item-moving backend and no dependency edits.

Both channels reuse the selected owner/GLOBAL native-charge ledger and current
packet lifecycle: initial failed start or pending unaccepted packets refund;
transferred active time remains spent. Stop on release, exact-source/selection/
stance/cell invalidation, death, menu, animation interruption or exhausted paid
time. Current-version load clears holds/effects/pull and closes pending receipts
without resuming casts or resetting charge. Native ItemData recharge remains;
weapon charge discounts do not apply. No old-save migration.

Private CastOnUse native selectors contain inert custom markers only, not
native Detect/Telekinesis/Mark/Recall/Intervention payloads. Fenrick uses a
private constant worn link. Existing LOAD writers, RU/EN descriptions and
selected-item charge/time/uses UI cover the additions. All six already deny
learning from authentic raw and pure-migrated payloads: first five unsupported,
Distant Hand additionally protected by unique-or-quest-id. Preserve that denial;
no valid teaching is lost or new archetype/creation permission added. Add one
simple starter copy of each without auto-equip or extra issuance logic.

Source audit: original Ring8 CastOnUse/no SCRI; Distant Hand flag0x400, others0.
Adusamsi's Oracle dialogue promises Divine Intervention; its NPC escape remains
separate RemoveItem/journal/Disable logic. Distant Hand's two Thieves Guild
rewards promise remote taking/theft. Preserve original functions, flags,
holders, source/shared ENCHs, reward/quest/crime results. Detect Enchantment has
two Silver Staff grants including unquoted AddItem; Mark is in random_loot_special.
No direct world/inventory/list/SCPT/INFO or current scripts/CF_recipes references
were found for Fenrick/Recall; both remain conservatively included. The four
excluded duplicates are akatosh's ring/artifact_blood_ring/artifact_heart_ring/
artifact_soul_ring and stay untouched.

Runtime/config/test syntax and200 registered paths PASS. Five focused models
PASS:109 worn/raw-pure/learning/Fenrick actual strain wear,14 selected inert
LOAD/RU/EN/UI sources,10 release controller routes, seven actual teleport sources
with shared GLOBAL marks, and real selected Detect/Telekinesis integration.
The latter executes the actual selected owner/GLOBAL native-charge ledger/
controller option bridge/providers at zero Magicka, without XP/native payload;
30/60/144FPS paid-time bounds/depletion, forged/stale source, start failures,
pending refunds and release/source/owner/cell/death/stance/menu/animation/load
cleanup preserve independent effects/physics. Eight existing Telekinesis/Detect/
scroll models, earlier selected-channel/payment models and focused Knock/
71-amulet regressions PASS. Fenrick15/30 affects only actual strain wear.

Eight native apparel suites/dialogue/builder/check/Python syntax/preservation
proof PASS: each addon adds only six CLOT/header count,1125/44389/1002 including
TES3, apparel277/267/10. Previous native bytes/order/three masters,845 other JSON
entries/124 CSV rows/all13 source columns/classifications remain. Adusamsi escape/
missing-item/rewards, two unquoted Detect grants, Distant Hand flag/promises/
rewards, Mark list and prior Ondusi variants are checked. Proof:
`/tmp/requiem-final-six-native-20261025/preservation_proof.json`.
Config adds exactly39 lines for six profiles/six grants; previous bytes preserved.
No new concrete defect found. Actual native equipment/UI/animation/charge/quest/
current-save acceptance remains UNTESTED.
[Native checklist](../KNOWN_ISSUES.md#final-six-rings--native-validation-2026-10-25).

## Selected Knock rings — 2026-10-25

DECIDED / IMPLEMENTED; native gameplay UNTESTED. User selects
only Hawkshaw/Ondusi from the eleventh proposal and replaces their suggested
passive Precision with charged on-use Requiem Knock. The other eight are now
implemented in the completed eleventh section below. Original Morrowind Ring8;
no OAAB/TD.

| Original CLOT / private ENCH | On-use lock ceiling | TEST charge/cost |
| --- | --- | --- |
| `hawkshaw ring` / `requiem_ring_hawkshaw_en` | Tier I / Novice only | 50/10, five uses |
| `ondusi's key` / `requiem_ring_ondusi_en` | Tier II / Apprentice and Novice | 100/20, five uses |

Both extend `balance.channelItems.profiles`, not ringPassives. Current totals
after the remaining DLC pass are14 selected charged sources (seven amulets/seven rings),
113 worn profiles and census131 IMPLEMENTED/4 UNREVIEWED of135; the four unused
duplicates stay excluded. Select the exact inventory
copy in the ordinary magic list, use Spell stance, prepare/hold READY and release
Use at the normal Knock animation marker. No new input or worn-slot requirement.
Preparation/range/hand/impact presentation reuse `requiem_alt_knock_1` and the
canonical targeted-direct ray captured at release. No native Open application.

The two ceilings are authored `knockMaxTier=1/2`, authenticated from the exact
selected profile, never inferred from spell rank, skill, empowerment or packet
numbers. Ordinary Knock I–III and scroll ceilings2/4/5 remain. No Magicka, learned
spell/perk/skill requirement, school XP, Quick or empowerment. The shared item
Silence/Sound exemptions and normal native ItemData recharge remain; weapon
charge savings do not discount these costs. Effective item skill25 remains
ordinary selected-item metadata and does not determine this fixed ceiling.

Reuse the existing GLOBAL native-charge ledger, extending its paid release
receipt with a one-shot nonrefundable launch proof for authenticated Knock items.
Capture the exact actual payment token/item/record/cell and public source token;
targeted GLOBAL claims that released receipt once before shared Knock executes.
Current-load epoch/timeout invalidate stale proofs and late rays; existing
closure/refund acknowledgements remain. Early cancellation/missing executor/
ray-scheduling failure refunds; accepted scheduling spends one attempt even
for miss, too-strong, Key Only or subsequent load. No parallel payment balance.

Use `security_rules.resolveLock` and `Lockable.unlock` only: Novice1–20 and
Apprentice21–40 boundaries, both Door/Container, Key Only protected. Ordinary
scripts/assigned keys/quest involvement do not themselves prohibit opening;
above100 remains TierV. Do not activate, disarm/trigger traps, or change ownership,
crime or key/script state. Native names/fields/flags/shared ENCHs remain, including
all four Ondusi rewards with winning Tribunal/Bloodmoon journal corrections.

Private CastOnUse ENCHs contain only new inert Target markers using Open artwork.
`markerRange='target'` extends the existing LOAD writer; earlier seven retain
their default Self markers, and ordinary Knock SPELL records stay unchanged.
Existing RU/EN/IE/MWE item descriptions show ceilings, charge and remaining uses.
Both old sources already denied learning; retain channel-item protection with
no new teaching. Add one starter copy of each. No dependency edit, new script
registration or old-save migration.

Eight native apparel suites/dialogue/builder/check/Python syntax/content Lua
syntax and preservation proof PASS: each addon adds only two CLOT/header count,
1111/44375/988 including TES3, apparel263/253/10. Earlier native bytes/order,
three master hashes,849 other JSON entries/128 CSV rows and all13 source columns/
classifications remain. Proof:
`/tmp/requiem-knock-rings-native-20261025/preservation_proof.json`.
Config/test/runtime syntax, previous-byte preservation, RU/EN keys and200
registered paths PASS. Six selected-item models PASS, including real LOCAL
selector/GLOBAL debit/release-proof claim/aim/Knock/result integration. Five
uses/depletion, exact public/payment tokens, forged ceilings/empowerment/source,
replayed Finalize, five lock tiers/boundaries/Key Only/trap-owner invariants,
early cancellation, synchronous/asynchronous aim, pending/committed load races,
late callbacks and TTL are covered without MP/XP/native Open. Ordinary Knock
and prior100-ring/71-amulet consumer models PASS. Five shared staff payment,
NPC Ward payment, scroll transaction/integration and elemental scroll projectile
regressions PASS. Actual native equipment/UI/aiming/animation/charge/
current-save/quest behavior remains UNTESTED.
[Native checklist](../KNOWN_ISSUES.md#selected-knock-rings--native-validation-2026-10-25).

## Eleventh ring batch completed — 2026-10-25

DECIDED / IMPLEMENTED; native gameplay UNTESTED. User approves the remaining
eight after the two Knock exceptions above. Permanent worn poison/disease
protection and three Hand-to-Hand/resistance pairs use existing owners. Numbers
TEST / NOT FINAL. Original Morrowind only; no OAAB/TD. Central ringPassives108;
census120 IMPLEMENTED/10 UNREVIEWED of130, including separate9 Sanguine profiles,
Moon-and-Star and two selected Knock rings. Selected charged profiles remain9.

| Record ID / source RU name | Permanent worn effects |
| --- | --- |
| `viperbolt ring` / Кольцо гадючьего укуса | Poison Resistance5% |
| `dire viperbolt ring` / Кольцо ужас. гадючьего укуса | Poison Resistance10% |
| `cruel viperbolt ring` / Кольцо жест. гадючьего укуса | Poison Resistance15% |
| `ring of poisonblooms` / Кольцо ядовитых цветов | Poison Resistance20%; Common Disease Resistance25% |
| `ring of toxic cloud` / Кольцо отравленного облака | Poison Resistance25%; Blight Disease Resistance25% |
| `ring of firefist` / Кольцо огненного кулака | Hand-to-Hand damage+3; Fire Resistance15% |
| `ring of icegrip` / Кольцо инеевого захвата | Hand-to-Hand damage+3; Frost Resistance15% |
| `ring of stormhand` / Кольцо руки грозы | Hand-to-Hand damage+3; Shock Resistance15% |

Use the same explicit normal5/Dire10/Cruel15 progression as the previous bolt
rings, replacing the original Poison order normal1–4/Cruel3–7/Dire5–11. Poison,
Common Disease and Blight Disease use their existing separate native sources/
100% caps; MR does not add Poison/Disease protection, and no Corprus resistance
is added. Fist+3 is flat in the Health/Fatigue branches before defenses,
ordinary Power+4.5; no new elemental punch payload. Their elemental resistances
retain ordinary MR/weakness/net90% cap. No new owner, activation, Reflect, Night
Eye or Muffle is added for these eight.

Source audit confirms these eight original Morrowind CLOT Ring8/flag0/no SCRI,
with actual l_m_rings distribution. Toxic Cloud is paired with Fire Storm in
HT_SlaveRebellion100 INFO12221252512500912603. Icegrip has five Tribunal
MS_HolyElf100/200 rewards and highPocketsScript removal. Preserve all item IDs,
source fields/holders/placements/reward logic and the shared poisonbloom_en used
by original steel poisonsword. No conflicting mechanical promise was found in
the inspected reward/dialogue scope; no dialogue rewrite needed.
Private `requiem_ring_{viperbolt,dire_viperbolt,cruel_viperbolt,poisonblooms,toxic_cloud,firefist,icegrip,stormhand}_en`
links use the existing CLOT builder and worn LOAD registration; existing RU/EN
native/pure effects describe the new payload. Add eight simple starter copies
without auto-equip or extra issuance logic. No runtime owner, registration,
dependency/classification or old-save migration change. Both selected Knock
sources, their payment/ceiling behavior and original rewards remain unchanged.

Firefist/Icegrip/Stormhand previously taught fire_damage/frost_damage/shock_damage
from authentic raw/pure-migrated payloads: their removed Damage Health companion
did not block the one recognized element. The approved nonlearnable worn
replacements remove these three sources. Other five already denied unsupported
native Poison; the selected Knock pair separately retains its former denial.
All eight replacements deny learning under ring-passive. No hidden old damage,
new learnable passive or historical-source exception; six earlier legitimate
Shield/Health teachings and other weapon learning sources/archetypes remain.

Six utility candidates remain (ten raw rows minus four proven unused
duplicates). Two no-reference utility rings remain
included under the conservative count described below.

Automated108-profile authentic raw/migrated source/learning/LOAD/RU/EN and actual
Player/NPC consumer model PASS. One/two/mixed/removal, separate Poison/Common/
Blight100% caps/weaknesses/no MR or Corprus, H2H Health/Fatigue Normal3/Power4.5
and elemental15 with ordinary90% cap/MR bridge are exercised without additional
elemental hit or outgoing weapon/spell amplification. Three focused actual
Knock/selected-content/Sanguine-combat regressions and config/test syntax PASS.
Existing100 worn profiles, nine selected sources, Vampiric aura and six valid
teachings remain; no shared runtime owner was edited.

Eight native apparel suites, dialogue regression, builder/check, Python syntax
and preservation proof PASS. Each addon adds only eight CLOT/header count:
1119/44383/996 including TES3, apparel271/261/10. Earlier native bytes/order,
three master hashes,843 other JSON entries/122 CSV rows and all13 source columns/
classification flags are preserved. Proof includes shared poisonbloom, paired
Toxic Cloud reward and all five Icegrip INFO/removal-script hashes:
`/tmp/requiem-eleventh-eight-native-20261025/preservation_proof.json`.
Config adds exactly eight profiles/grants, preserving all previous bytes.
Native equipment/UI/quest/current-save gameplay remains UNTESTED.
[Native checklist](../KNOWN_ISSUES.md#eleventh-eight-rings--native-validation-2026-10-25).

## Tenth ten worn rings — 2026-10-25

DECIDED / IMPLEMENTED; native gameplay UNTESTED. User approves the ten-item
table. Replace Blind/Drain powers with permanent worn stealth, school economy,
resource and resistance bonuses through existing owners; numeric balance TEST / NOT FINAL.
Original Morrowind only; no OAAB/TD. Central ringPassives100; census110
IMPLEMENTED/20 UNREVIEWED of130, including separate9 Sanguine profiles and
existing Moon-and-Star.

| Record ID / source RU name | Permanent worn effects |
| --- | --- |
| `blind ring` / Кольцо ослепления | Visual detection reduction5% |
| `caliginy ring` / Кольцо Калгини | Visual detection reduction10% |
| `crying ring` / Плачущее кольцо | Illusion cost−5% |
| `ring of tears` / Кольцо слез | Illusion cost−5% |
| `wild sty ring` / Кольцо дикого свинарника | Visual detection reduction15% |
| `distraction ring` / Кольцо беспокойства | Pickpocket Expertise5 |
| `shame ring` / Кольцо стыда | Fatigue regeneration+25% |
| `ring of wounds` / Кольцо ран | Maximum Health15 |
| `ring of sphere of negation` / Кольцо сферы отрицания | Magic Resistance10% |
| `ring of wizard's fire` / Кольцо колдовского огня | Destruction cost−10% |

Visual bonuses affect visual detection in all stances; no movement-noise,
invisibility or Night Eye effect. Expertise5 uses the existing target-penalty
reduction without raw skill/perk unlocks. Fatigue regeneration25 is a percentage
bonus to the ordinary rate, not flat regeneration or attack economy. Health15
uses the owned maximum/current resource path. MR10 retains the existing
MR-to-element protection and90% cap; school economy retains matching-school/
global80% cap. No new effect owner, activation, native Reflect or Mirror power.

Source audit: all ten Morrowind CLOT Ring8/flag0/no SCRI, no earlier individual
rework and actual l_m_rings distribution. Crying/Tears
are two used records sharing crying eye_enu and equal Blind1–10/Target5s;
capacity150/10 differs, price8 is equal. Give them the same approved bonus while
preserving both identities/fields/source ENCH. Preserve shared weariness_en
users (Shame, original Chiding Cuirass/Daunting Mace) and weeping wound_en users
(Wounds, original Weeping Robe), all holders/placements and other source records.
No direct SCPT/INFO item grant/reference or conflicting mechanical promise was
found in the inspected native dialogue. Wizard's Fire/Sphere/Wounds originally
use Drain Health, not Fire; Wild Sty uses Blind, not Frenzy.
Ten private `requiem_ring_{blind,caliginy,crying,tears,wild_sty,distraction,shame,wounds,sphere_negation,wizards_fire}_en`
links use the existing CLOT builder and worn LOAD registration; existing RU/EN
effects describe the new payload. Add ten simple starter copies without
auto-equip or extra issuance logic. No owner/controller, registration, effect,
dependency/classification, learning exception or old-save migration change.

Learning audit: authentic raw/pure-migrated first five Blind sources deny
removed-effect; Distraction's Drain Intelligence, Shame's Drain Fatigue and the
three Drain Health sources deny unsupported-effect. None currently provides
valid learning, so the approved nonlearnable passives remove no existing
teaching. No hidden old payload, new learnable passive or provenance exception.

At tenth-batch completion there were16 remaining candidates (20 raw rows minus four proven unused
duplicates). The two no-reference utility rings remain
included in this conservative count as described below.

Eight native apparel suites, dialogue regression, builder/check, Python syntax
and preservation proof PASS. Each addon adds only ten CLOT/header count:
1109/44373/986 including TES3, apparel261/251/10. All earlier record bytes/order,
three master hashes,841 other JSON entries/120 CSV rows and all13 source columns/
classification flags remain. Config adds only ten profiles/grants; prior bytes
are preserved. Proof:
`/tmp/requiem-tenth-ten-native-20261025/preservation_proof.json`.
Automated100-profile authentic raw/migrated learning/LOAD/RU/EN and actual
Player/NPC consumer model PASS, plus three focused visual/school-cost/regen
regressions and config/test syntax. One/two/mixed/removal, all-stance visual-only
notice, Expertise gates, school caps, ordinary Fatigue regen, MR weakness/cap/
single elemental bridge and Wounds max/current save/load ownership are covered.
Wounds retains spent Health and handles min1/dead0/removal without resurrection;
engine ordering remains modeled. Actual equipment/UI/current-save acceptance
remains UNTESTED.
[Native checklist](../KNOWN_ISSUES.md#tenth-ring-batch--native-validation-2026-10-25).

## Ninth ten worn rings — 2026-10-25

DECIDED / IMPLEMENTED; native gameplay UNTESTED. User approves the ten-item
table and former damage-learning source removals. Apply the matching
elemental-resistance progression to nine ordinary/Dire/Cruel bolt rings, plus
Shocking Touch. All effects constant while worn through existing resistance/
resource owners; numeric balance TEST / NOT FINAL. Original Morrowind only;
no OAAB/TD. Central ringPassives90; census100 IMPLEMENTED/30 UNREVIEWED of130,
including separate9 Sanguine profiles and existing Moon-and-Star.

| Record ID / source RU name | Permanent worn effects |
| --- | --- |
| `flamebolt ring` / Кольцо пламенной стрелы | Fire Resistance5% |
| `dire flamebolt ring` / Кольцо ужас. пламен. стрелы | Fire Resistance10% |
| `cruel flamebolt ring` / Кольцо жесток. пламен. стрелы | Fire Resistance15% |
| `shardbolt ring` / Кольцо летящих осколков | Frost Resistance5% |
| `dire shardbolt ring` / Кольцо ужас. летящих осколков | Frost Resistance10% |
| `cruel shardbolt ring` / Кольцо жест. летящих осколков | Frost Resistance15% |
| `sparkbolt ring` / Кольцо электрического разряда | Shock Resistance5% |
| `dire sparkbolt ring` / Кольцо ужас. электр. разряда | Shock Resistance10% |
| `cruel sparkbolt ring` / Кольцо жест. электр. разряда | Shock Resistance15% |
| `ring of shocking touch` / Кольцо электрического касания | Shock Resistance15%; Maximum Magicka25 |

Use ordinary additive elemental resistance/weakness/MR-protection rules and the
existing90% resistance cap; Shocking Touch uses owned maxMagicka25. No outgoing
damage amplifier, new effect owner/controller, activation power, Reflect, Night
Eye or Muffle. Adopt the explicit common normal5/Dire10/Cruel15 progression,
deliberately replacing the original inverted Frost/Shock power order (Cruel3–7
versus Dire5–11); original Fire was normal1–4/Dire5–11/Cruel8–16.

Source audit confirms all ten original Morrowind CLOT Ring8/flag0/no SCRI, no
prior individual override and real l_m_rings distribution. Preserve
exact item IDs/names/fields/shared source ENCHs/users, original holders and world
placements. Dire Shardbolt is rewarded by TG_SadrithMoraDefenses100 and
HH_EbonyDelivery110; source INFO20056111982881732606/719746601474914742 and the
current RU persuasion copies rq9103841po/bo/io contain no conflicting mechanical
promise. Preserve all reward/result/condition logic; no dialogue edit needed.
Private `requiem_ring_{flamebolt,dire_flamebolt,cruel_flamebolt,shardbolt,dire_shardbolt,cruel_shardbolt,sparkbolt,dire_sparkbolt,cruel_sparkbolt,shocking_touch}_en`
links use the existing CLOT builder and worn LOAD registration; existing RU/EN
effects describe the new payload. Add ten simple starter copies without
auto-equip or extra issuance logic. No new owner/controller, effect/registration,
dependency/classification, learning exception or old-save migration change.

All ten previously taught their matching Fire/Frost/Shock damage archetype from
authentic raw and pure-migrated payloads. The approved nonlearnable passive
replacements remove those ten sources and deny learning under ring-passive.
No hidden damage, new learnable resistance/resource
effect or historical-source learning exception. The archetypes and other weapon
learning sources remain available.

At ninth-batch completion there were26 remaining candidates (30 raw rows minus four proven unused
duplicates). Two no-reference utility rings stay included in this conservative
count as described below.

Automated90-profile authentic raw/migrated learning/LOAD/RU/EN and actual
Player/NPC consumer model PASS, plus two focused resistance-cap/pooled-absorption
regressions and Lua syntax. Actual native correction/incoming resolver cases
cover every tier, one/two/mixed/removal, weakness35, repeated MR0/20/200 and
cap90 without double counting. All ten leave outgoing damage/other elements/
secondary resources/weapon/H2H/school costs unchanged. Shocking Touch's owned
max/current Magicka25/50 survives actual save/load handlers without double
application and subtracts once on removal; engine ordering remains modeled.

Eight native apparel suites, dialogue regression, builder/check, Python syntax
and preservation proof PASS. Each addon adds only ten CLOT/header count:
1099/44363/976 including TES3, apparel251/241/10. All earlier record bytes/order,
three master hashes,841 other JSON entries/120 CSV rows and all13 source columns/
classification flags remain. Config changes are exactly ten profiles/grants;
all prior bytes are preserved. Proof:
`/tmp/requiem-ninth-ten-native-20261025/preservation_proof.json`.
Actual equipment/UI/quest/current-save gameplay remains UNTESTED.
[Native checklist](../KNOWN_ISSUES.md#ninth-ring-batch--native-validation-2026-10-25).

## Eighth ten worn rings — 2026-10-25

DECIDED / IMPLEMENTED; native gameplay UNTESTED. User approves the ten-item
table, including Wildfire's Fire Weakness and all ten former learning-source
removals. Replace active elemental damage with constant worn effects through
existing owners; numeric balance TEST / NOT FINAL. Original Morrowind only.
Central ringPassives80; census90 IMPLEMENTED/40 UNREVIEWED of130, including the
separate9 Sanguine profiles and existing Moon-and-Star. No OAAB/TD.

| Record ID / source RU name | Permanent worn effects |
| --- | --- |
| `firestone` / Огненный камень | Fire spell Health damage+5% |
| `ring of fireball` / Кольцо огненных шаров | Fire spell Health damage+10% |
| `ring of fireballs` / Кольцо огненных шаров | Fire spell Health damage+10% |
| `ring of fire storm` / Кольцо огненного шторма | Fire spell Health damage+10%; Fire Resistance20% |
| `ring of ice bolts` / Кольцо ледяных стрел | Destruction cost−5%; Frost Resistance15% |
| `ring of ice storm` / Кольцо ледяного шторма | Destruction cost−10%; Frost Resistance20% |
| `ring of lightning bolt` / Кольцо молнии | Destruction cost−5%; Shock Resistance15% |
| `ring of lightning storm` / Кольцо шторма молний | Destruction cost−10%; Shock Resistance20% |
| `ring of shockballs` / Кольцо шаровых молний | Destruction cost−5%; Maximum Magicka25 |
| `ring of wildfire` / Кольцо дикого огня | Fire spell Health damage+15%; Weakness to Fire10% |

Fire amplification uses existing fireSpellDamage, including permitted Burning
Health damage, without affecting weapon/strike-enchantment damage, secondary
Fatigue/Magicka, non-Fire elements or duration. No new Frost/Shock amplification
key: those rings reuse existing Destruction school economy and
matching native resistance. Ordinary caps/weaknesses and virtual scroll skill25
remain. Wildfire adds the approved new wearer drawback, not a claim that
the original source had a curse. No active power, Night Eye, Muffle or Reflect.

Source audit: all ten are original Morrowind CLOT Ring8/flag0/no SCRI, without
previous individual native/config overrides and with real
l_m_rings references. Both Fireball IDs are used, share fireball_en and the same
RU name; source price/capacity differ59/150 versus171/600. Apply the same passive
bonus, preserve their distinct identities/physical fields and shared source
ENCH rather than merging them. Firestone's IC17_Witch50, Fire Storm's
HT_SlaveRebellion100 and Lightning Storm's HT_DahrkMezalf100 reward responses
contain no conflicting mechanical description; preserve reward/centurion logic.
Private `requiem_ring_{firestone,fireball,fireballs,fire_storm,ice_bolts,ice_storm,lightning_bolt,lightning_storm,shockballs,wildfire}_en`
links use the existing native CLOT builder and worn LOAD registration; existing
RU/EN effects describe the new payload. Add ten simple starter copies without
auto-equip or new issuance logic. No owner/controller, registration, learning
exception, dependency/classification or old-save migration change.

All ten previously taught their matching Fire/Frost/Shock weapon-damage
archetype from authentic raw and pure-migrated sources. The approved passive
replacements cease teaching it and deny learning under ring-passive.
An amplification/resistance/cost effect is not the damage archetype, and merely
setting teaches would not pass current payload authentication. No provenance
exception, hidden attack payload or new learnable passive is added. The
existing damage archetypes and other weapon learning sources remain available.

At eighth-batch completion there were36 remaining candidates (40 raw rows minus four proven unused
duplicates). The two no-reference utility rings remain included under the
conservative count described in the seventh section below.

Eight native apparel suites, dialogue regression, builder/check, Python syntax
and preservation proof PASS. Each addon adds only ten CLOT/header count:
1089/44353/966 including TES3, apparel241/231/10. All earlier record bytes/order,
three master hashes,841 other JSON entries/120 CSV rows and all13 source columns/
classification flags are preserved. Proof:
`/tmp/requiem-eighth-ten-native-20261025/preservation_proof.json`.
Automated80-profile authentic raw/migrated learning/LOAD/RU/EN and actual
Player/NPC consumer model PASS, plus four focused Fire/Burning, school-cost,
elemental-profile and scroll-skill regressions. Config/test syntax and exact
previous config/grant bytes PASS. One/two/mixed rings, removal, launch snapshots,
virtual scroll skill25, max Magicka25, ordinary weakness/caps and MR-to-Fire
protection are covered. Actual equipment/UI/quest/current-save acceptance remains
UNTESTED.
[Native checklist](../KNOWN_ISSUES.md#eighth-ring-batch--native-validation-2026-10-25).

## Seventh ten worn rings — 2026-10-25

DECIDED / IMPLEMENTED; native gameplay UNTESTED. User approves the ten-item table,
including the four former learning-source removals. All ten use permanent worn
bonuses through existing owners. Numbers are TEST / NOT FINAL. Original
Morrowind only; no OAAB/TD. Central ringPassives70; census80 IMPLEMENTED/50
UNREVIEWED, including the separate9 Sanguine rings and existing Moon-and-Star.

| Record ID / source RU name | Permanent worn effects |
| --- | --- |
| `ring of fleabite` / Амулет блошиного укуса | Hand-to-Hand damage+2 |
| `ring of hornhand` / Кольцо роговой руки | Hand-to-Hand damage+4 |
| `ring of ironhand` / Кольцо железной руки | Hand-to-Hand damage+6 |
| `ring of knuckle luck` / Кольцо удачливого кастета | Hand-to-Hand damage+5; Fatigue regeneration+25% |
| `ring of exhaustion` / Кольцо истощения | Maximum Fatigue+25; Fatigue regeneration+25% |
| `ring of nullification` / Кольцо аннулирования | Maximum Magicka+25 |
| `spiritstrike ring` / Кольцо духовного удара | Maximum Magicka+25; Magicka regeneration+25% |
| `ring of vampire's kiss` / Кольцо поцелуя вампира | Health regeneration0.05% of current maximum Health/s |
| `ring of the black hand` / Кольцо черной руки | Short Blade physical damage+10%; Poison Resistance20% |
| `ring of the five fingers of pai` / Кольцо пяти пальцев Паи | Hand-to-Hand damage+3; Fire/Frost/Shock Resistance10% each |

Hand-to-Hand uses the existing flat bonus to its Health/Fatigue damage branches,
before target defenses; the ordinary power multiplier remains. Knuckle Luck
uses Fatigue regeneration, not staminaCostReduction, which excludes fists.
Vampire's Kiss uses healthRegeneration25 (=0.05HP/s at100 maximum HP), not
the separate Vampiric Ring aura. The Black Hand bonus covers Short Blades only.
No new controller, effect owner, native Reflect, Night Eye or activation power.

Source audit: all ten are Morrowind CLOT Ring8/flag0/no SCRI and have actual
source references. Fleabite is a ring despite its original RU name saying
Amulet; retain that name. Hornhand's MV_OutcastAshlanders110
and Knuckle Luck's MS_Hannat70 rewards have no conflicting mechanical dialogue.
Vampire's Kiss originally contains Self Absorb Health, not a Touch attack.
Keep exact item/source/quest identities and shared ENCH users. Ten private
`requiem_ring_{fleabite,hornhand,ironhand,knuckle_luck,exhaustion,nullification,spiritstrike,vampire_kiss,black_hand,five_fingers}_en`
links use the existing native CLOT builder and shared worn LOAD registration.
RU/EN tooltips reuse existing localized effects. Add one of each to the cumulative
starter without auto-equip or additional issuance logic. No owner, engine
registration, dependency, classification or old-save migration change.

Fleabite/Hornhand/Ironhand/Knuckle Luck previously taught damage_stamina from
their authentic raw and pure-migrated sources. The approved nonlearnable worn
replacements remove those four sources; no hidden former attack payload or new
learnable fist effect. The other six already granted no valid learning. All ten
now deny learning under ring-passive; earlier legitimate Shield/Health sources
and the Damage Stamina archetype's availability elsewhere remain unchanged.

At seventh-batch completion the130 source rows were80 IMPLEMENTED/50 UNREVIEWED. Excluding
the four previously proven unused duplicates (`akatosh's ring` and
`artifact_blood_ring`/`artifact_heart_ring`/`artifact_soul_ring`) leaves46 remaining
candidates. The pre-implementation audit of all60 found54 with direct native
world/inventory/list/script/
dialogue references in the three official masters and three current addons.
The other two, `fenrick's doorjam ring` and `recall_ring`, also have no current
grant/runtime reference found; retain them in the conservative46 pending a
decision, rather than silently classifying them as unused.

Automated70-profile content/source/learning/RU/EN and actual Player/NPC consumer
model PASS, plus six focused combat/resource/regen/pure-reader regressions and
Lua syntax. Both Health/Fatigue H2H branches, Normal/Power, target defense,
two-ring/mixed stacking and removal are covered. Eight native apparel suites,
dialogue regression, builder/check and Python syntax PASS. Each addon adds only
ten CLOT/header count:1079/44343/956 including TES3, apparel231/221/10. All earlier
record bytes/order and three master hashes are preserved. Only ten JSON/CSV rows
change;841 other JSON entries/120 CSV rows, all13 source columns and classification
flags stay byte-identical. Proof:
`/tmp/requiem-seventh-ten-native-20261025/preservation_proof.json`.
Existing creature natural-attack and percentage-Health-regeneration owners are
not expanded by this data pass; no new clothing slots are added.
Actual equipment/UI/quest/current-save acceptance remains UNTESTED.
[Native checklist](../KNOWN_ISSUES.md#seventh-ring-batch--native-validation-2026-10-25).

## Vampiric Ring cloak aura — 2026-10-25

DECIDED / IMPLEMENTED; native gameplay UNTESTED. User selects only
`ring_vampiric_unique` from the sixth proposal and replaces its suggested
regeneration/Fatigue/fire-weakness package with a Health-draining worn aura.
The other9 sixth-batch items are now completed in the section below. Central
ringPassives now113; census131 IMPLEMENTED/4 UNREVIEWED (51/61/69 at this aura's
initial implementation). Original Morrowind only.

TEST / NOT FINAL:5 Health/s per eligible target before MR, shared Cloak radius12ft
and tick0.25s,1:1 bounded resolved-damage transfer up to wearer maximum Health.
`balance.equipmentAuras.profiles.vampiric` owns item/private-ENCH/marker/hit IDs,
power and defense policy; radius/cadence come directly from destructionCloaks.
The private nonharmful `requiem_vampiric_aura` data marker displays5 Health/s
RU/EN; it is not a native Absorb payload or a learnable enchantment.

Wearer presentation: user found the looping Absorb Health particles excessive.
DECIDED / IMPLEMENTED: `equipmentAuras.profiles.vampiric.wearerVisual=false`
disables that loop on all wearers and removes an existing owned loop. No lighter
replacement asset or external edit. Aura mechanics, marker/tooltip and ordinary
elemental Cloak visuals are unchanged; native visual confirmation is pending.

Extend the existing elemental_cloak_player local owner to PLAYER/NPC/biped
CREATURE, with an early inert animal return. Timed elemental Cloak source,
exclusivity, payment, remaining duration and save/load remain independent. An
authenticated exact CLOT Ring/private ConstantEffect ENCH in LeftRing/RightRing
creates one equipped aura family; two copies do not stack. No stance/key/charge/
Magicka/XP/perk scaling. The equipped-source path scans nearby actors only
while its provider is equipped.
Equipment discovery runs at the shared cadence; active source validation also
stops stale receipts after removal. Catch-up is capped at4 equipment ticks,
without changing ordinary spell catch-up. Aura/receipt/VFX clean on source
change, death, inactive and current load; source is freshly read from native
equipment. No old-save migration. A worn aura coexists with one elemental Cloak.

Target choice reuses shared Cloak valid/live/nonself/same-space/inclusive-radius
rules, with no new LOS requirement. Player keeps RequiemThreat SEARCHING/COMBAT/
engineCombat; NPC/biped reads its own public AI Combat-target set once per tick,
failing closed without that API. Neutral/warning actors are excluded, and no
new AI selection is added. NPCs acquire targets only after their Combat package
contains them; the player-specific threat table is not reused for NPCs.

One existing victim-local resolver applies pooled Spell Absorption and effective
Magic Resistance/Weakness, then the ordinary tagged no-stagger Combat damage
path/kill attribution. This aura has no projectile: canonical Ward/Mirror bypass
is an authenticated definition property, never a packet flag. No native Reflect,
Armor mitigation, secondary Fatigue damage, Burning or Destruction skill bonus.
Returned packets cannot fund healing. Credits require an emitted pending
hit/victim/source/load-epoch token, finite bounded amount, valid same-space
victim and living still-equipped owner; current max Health caps gains. Pending
TTL2s/count256, threshold0.001, all central developer config. A legitimate killed
victim may still provide its last bounded Health; a corpse is not selected anew.

OpenMW0.51 queues HitAction and exposes no per-hit completion receipt. Transfer
therefore uses the final successful Lua damage admitted to native Combat and a
shared projected living-HP ledger, not a claimed exact post-engine HP delta.
Only the existing Requiem successful-hit tail can mark the exact synchronously
bound attack table as admitted; an early handler veto cannot fund healing.
Other owned hits/Burning reserve the same ledger; unrelated queued native/melee
damage, later engine veto and sub-1HP death can still differ. No aggregate-delta
guess or direct victim Health write is used; Player God Mode yields no credit.
This native attribution limitation requires gameplay validation and remains
explicit rather than being hidden by native Absorb or an engine modification.

Private `requiem_ring_vampiric_en` preserves the source physical/name/flag/SCRI
fields, Ald Redaynia holder, original shared `vampire's touch`, museum donor,
scripted `ring_vampiric_unique_x` exhibit and both hand-ins. It stays nonlearning.
Add one starter copy. All3 addons append only this1 CLOT+header count; totals
1058/44322/935 including TES3, apparel212/202/10. Other native records,850 JSON
entries/129 CSV rows, source columns/classifications and3 master hashes remain.
Actual source/provider/hostility/receiver/queued-Combat models,51-ring LOAD/
learning/RU/EN checks and focused stream/Cloak/scroll/Illusion/contact regressions
PASS. Eight native record suites/builder/preservation proof, Lua syntax and
200 registered paths PASS. Native equipment/VFX/combat/save acceptance remains
UNTESTED; unrelated stale fixture branches are listed in KNOWN_ISSUES.
[Native checklist](../KNOWN_ISSUES.md#vampiric-ring-aura--native-validation-2026-10-25).

## Sixth ring batch completed — 2026-10-25

DECIDED / IMPLEMENTED; native gameplay UNTESTED. User approves the remaining9
items. Vampiric was completed separately with the aura above; its visual-off
profile is preserved. These9 use constant worn effects and existing owners.
Central ringPassives60; census70 IMPLEMENTED/60 UNREVIEWED. No OAAB/TD.

| Record ID / name | Permanent worn effects |
| --- | --- |
| `ring_blackjinx_uniq` / Черное зло | Illusion cost−15%; Mysticism cost−10% |
| `ring_dahrkmezalf_uniq` / Кольцо Дарка Мезальфа | One-handed and two-handed melee Armor Penetration+10 percentage points, ordinary modifiers/cap80% |
| `ring_shashev_unique` / Кольцо Шашева | Illusion cost−10%; Poison Resistance30% |
| `warden's ring` / Кольцо хранителя | Magic Resistance15%; Impact Resistance15% |
| `ring of medusa's gaze` / Кольцо взгляда медузы | Ordinary Shield AR10; Impact Resistance25% |
| `ring of aversion` / Кольцо антипатии | Visual detection reduction20% |
| `heartbite ring` / Кольцо сердечной боли | Maximum Health25; physical melee-weapon damage5% |
| `sacrifice ring` / Кольцо жертвы | Physical melee-weapon damage10% |
| `st. felm's fire` / Огонь Святого Фелмса | Fire spell Health damage10%; Fire Resistance15% |

The former Vampiric regeneration proposal was not implemented. Heartbite/Sacrifice
originally damage an enemy by Touch; no original wearer curse is implied and
these profiles assign neither a drawback. No native Reflect, Night Eye, Muffle,
automatic paralysis or active item power.

Exact original Morrowind Ring8/flag0/no SCRI sources use private
`requiem_ring_{blackjinx,dahrk_mezalf,shashev,warden,medusa,aversion,heartbite,sacrifice,felm}_en`
links; original physical/name/quest fields and shared source ENCHs stay. No new
controller, effect owner, classification inference or old-save migration.
Heartbite/Sacrifice use existing equal `meleeDamage`+`shortBladeDamage`5/10:
the mutually exclusive weapon branches cover all9 armed melee types without
adding Hand-to-Hand damage. Their two native tooltip rows describe those scopes.
Dahrk uses the existing handed AP keys: only the family's penetrating direction,
normal5/power10 percentage points before other ordinary modifiers/cap80%.
Felm uses Fire spell Health/Burning amplification, not resource/physical/weapon
enchantment damage. Other owners retain existing cost/Impact/AR/stealth rules.

Blackjinx's source is Absorb Luck/Burden, but Raven Omayn's
response258030180245451464 described Fear. Update only its obsolete mechanical
description RU/EN to the passive magic bonuses while preserving
HT_BlackJinx choices3/4, reward and separate Demoralize teaching. Preserve both
Baladas turn-ins for Dahrk, Shashev's original inventory ID, Warden's vampire-hunt
distribution/rewards, Medusa's MV_SlaveMule reward and other source placements.
Choice numbers/result code/conditions/link order remain; only selected quoted
Choice captions are translated for EN. The previous Nuccius/Equity overrides
and all Vampiric source/museum/aura details stay untouched. Add one of each9
to the cumulative starter without auto-equip or new issuance logic.

Authentic raw and pure-migrated St. Felm previously taught `fire_damage`.
This approved passive replacement stops that weapon-effect teaching,
because Fire spell damage amplification is a different nonlearnable property.
Other8 retain their previous denial, as does Vampiric; all9 new profiles are
nonlearning. Previous legitimate Shield/Health teaching stays. Native equipment,
UI, dialogue, quests and current-save gameplay remain UNTESTED.
Automated60-ring LOAD/RU/EN/authentic-source/learning/consumer model and eight
focused regressions PASS. Eight native apparel suites, expanded4INFO/3DIAL
dialogue test, builder/check, Lua/Python syntax and preservation proof PASS.
Each addon adds only9 CLOT+1 Blackjinx DIAL+1 INFO/header count:1069/44333/946
including TES3, apparel221/211/10. Every earlier record byte/order, Vampiric,
previous dialog overrides and3 master hashes are preserved. Census changes only
9 reviewed JSON/CSV rows;842 other JSON entries/121 CSV rows, all13 source
columns and classification flags remain byte-identical.
[Native checklist](../KNOWN_ISSUES.md#sixth-ring-batch--native-validation-2026-10-25).

## Fifth ten worn rings — 2026-10-25

DECIDED / IMPLEMENTED; native gameplay UNTESTED. User approves the fifth table.
All effects are constant while worn and reuse existing passive owners. Central
ringPassives now50 profiles; source census60 IMPLEMENTED/70 UNREVIEWED, including
the separate9 Sanguine profiles and Moon-and-Star. Original Morrowind only.

| Record ID / name | Permanent worn effects |
| --- | --- |
| `blood ring` / Кольцо крови | Max Health50; Fire Resistance20%; Magic Resistance10% |
| `heart ring` / Кольцо сердца | Ordinary Shield AR20; Fire/Frost/Shock Resistance20% each |
| `soul ring` / Кольцо души | Max Magicka50; Shock Resistance20% |
| `sheogorath's signet ring` / Кольцо-печатка Шигората | Speech checks15; Illusion cost−10%; Weakness to Magicka10% |
| `nuccius_ring` / Проклятое Кольцо Нуцциуса | Movement speed5%; Fatigue regeneration−25% |
| `murdrum ring` / Кольцо Мурдрума | Visual detection reduction20%; Pickpocket Expertise10 |
| `foe-grinder` / Врагобой | Blunt physical damage15% |
| `foe-quern` / Врагомол | Blunt physical damage5% |
| `ring_surrounding_unique` / Кольцо окружения | Visual detection reduction30% |
| `ring_equity_uniq` / Кольцо справедливости | Pooled Spell Absorption15%; Magic Resistance15% |

Numeric balance TEST / NOT FINAL. Private
`requiem_ring_{blood,heart,soul,sheogorath,nuccius,murdrum,foe_grinder,foe_quern,surrounding,equity}_en`
links retain the10 native Ring8/flag0/no-SCRI identities, physical/name fields,
shared source ENCHs and quest/distribution paths. Use actual world Blood/Heart/
Soul, leaving unused `artifact_*` duplicates untouched. Both Foe variants remain
quest rewards; Signet possession still gates Azura's quest. No artifact/quest
classification is inferred from names or suffixes.

Authentic raw and pure-migrated Blood already teaches Fortify Health; preserve
that permission explicitly. Other9 remain nonlearning. Heart uses ordinary AR,
Foes modify only physical blunt damage, Nuccius uses the existing Fatigue regen
penalty, and Equity joins one pooled absorption roll/cap80%. Sheogorath retains
the shared native weakness/cap owner. No new controller, active power, Night Eye,
Muffle, native Reflect or unrelated balance change.

Nuccius's explicit running/blood-loss and Equity's limited-use dialogue receive
RU/EN text updates describing worn effects. Preserve topic/INFO identities,
conditions, linked order, reward and choice logic. Original masters and external
dependencies stay read-only. Add one of each10 to the existing cumulative starter
without auto-equip or new issuance logic. No legacy migration; current equipment
aggregation/removal and current save/load remain the existing owners' contract.
Automated50-profile LOAD/RU/EN/learning and actual consumer models plus focused
regeneration/absorption/cost/combat/mobility/apparel regressions PASS. Eight native
apparel suites, tutorial/dialogue tests, builder/check, syntax and preservation
proof PASS. Each addon adds only10 CLOT+2 DIAL+3 INFO and header counts, preserving
all earlier records/ordering; totals including TES3:1057/44321/934. Apparel has
211 sources/201 private assignments/10 removals. Census changes only10 reviewed
JSON/CSV rows, preserving841 other JSON entries/120 CSV rows, source columns and
classification flags. Three official master hashes remain unchanged. Native
equipment/UI/dialogue/quest/save acceptance remains UNTESTED.
[Native checklist](../KNOWN_ISSUES.md#fifth-ring-batch--native-validation-2026-10-25).

## Fourth ring batch completed — 2026-10-25

DECIDED / IMPLEMENTED; native gameplay UNTESTED. User resumes the last proposed
batch after completing Warlock's Ring. Implement the remaining9; preserve that
ring's new blocking Mirror and the older Moon-and-Star owner. Witch Charm is
the replacement for the already completed Moon-and-Star. Central ringPassives
now40 profiles; source census50 IMPLEMENTED/80 UNREVIEWED, including9Sanguine
and Moon-and-Star outside this family. Original Morrowind only, no OAAB/TD.

| Record ID / native name | Permanent worn effects |
| --- | --- |
| `ring_keley` / Гравированное кольцо исцеления | Maximum Health10 |
| `mother's ring` / Кольцо матери | Health regeneration0.05% current maximum Health/s |
| `hortatorring` / Кольцо Наставника | Maximum Health50; Impact Resistance10% |
| `expensive_ring_01_hrdt` / Кольцо предков Нервиона | Undead creature-summon lifetime25% |
| `witch charm` / Талисман ведьмы | Illusion spell/channel cost−10% |
| `ring of azura` / Кольцо Азуры | Fatigue regeneration50%; Magicka regeneration25%; no Night Eye |
| `ring_khajiit_unique` / Кольцо Хаджита | Visual detection reduction25%; movement speed5% |
| `ring_marara_unique` / Кольцо Марары | Jump height25%; ordinary Shield AR15; Magic Resistance15% |
| `ring_fathasa_unique` / Кольцо Фатасы | Fire Resistance30%; ordinary Shield AR5 |

Numeric balance TEST / NOT FINAL. Mother uses existing healthRegeneration25
against base0.20%/s, giving0.05%/s in or out of combat, without a second healer.
Reuse existing native/pure worn/stat/cost/mobility/Impact/duration owners and
their caps/removal/current-save rules. These are native Ring8 clothing profiles;
Player/NPC consumers are verified without granting creatures new clothing
slots or claiming unimplemented generic Creature movement/stealth/resource paths.
No new runtime owner/effect, reflection, Night Eye, active power or AI.

Private `requiem_ring_{keley,mother,hortator,nervion,witch,azura,khajiit,marara,fathasa}_en`
links preserve original names/physical fields/flags/SCRI/placements/quest IDs
and shared source ENCHs. Hortator's authentic raw and migrated source can teach
Fortify Health: retain that permission explicitly; Impact is not learnable.
Keley/Azura keep `script-sensitive` protection; other6 remain nonlearning.
Previous Shield/Lifestone teaching is retained. No classification is guessed
from artifact-like names or unique suffixes.

Keley's tutorial receives only RU/EN MessageBox text changes teaching permanent
wear/removal/max Health. Resolve the winning official master script, including
Tribunal's state5/GetButtonPressed gate; preserve every condition/variable/
transition/EnableMagicMenu/control flag and non-SCTX byte. Requiem appends its
own same-ID SCPT override; no original master is edited. OpenMW compiles SCTX;
legacy SCDT remains unchanged. Azura's complete story script, including its
once-only `hand of azura` Restore Attributes cast, stays byte-identical.
Fargoth/chargen/Hortator/Nervion/Mephala/Azura/Marara/Fathasa paths remain.

Add one of each9 to the existing cumulative starter without auto-equip or new
issuance logic. No legacy migration. Native delta is9 tail CLOTs plus1 tutorial
SCPT and header counts:1042/44306/919 including TES3; apparel201sources/
191private assignments/10removals. Census JSON851 and CSV130 change only these9
review rows, preserving original13source columns/other rows/classification flags.
Automated40-profile LOAD/learning/consumer models, eight native suites, winning
tutorial/master-precedence tests, builder/check and preservation proof PASS.
Actual engine equipment/UI/tutorial/quest/save checks remain UNTESTED.
[Native checklist](../KNOWN_ISSUES.md#fourth-ring-batch--native-validation-2026-10-25).

## Warlock's Ring — 2026-10-24

DECIDED / IMPLEMENTED; native gameplay UNTESTED. User selects only
`ring_warlock_unique` from the pending fourth batch: permanent Magic Resistance20%
and movement speed5%, plus reflection while ordinary block is fully raised.
Central `enchantingMvp.ringPassives` now31 profiles. Private
`requiem_ring_warlock_en` uses existing native/pure worn effects, no native Reflect
or selectable on-use power. Item identity, native physical/name fields, Vindamea
inventory, `MG_WarlocksRing` and separate scripted Tribunal museum exhibit remain.
The original shared `warlock's sphere` ENCH and books are preserved. Unique-source
learning remains denied. Add one to the existing cumulative starter for testing,
without auto-equip or new issuance logic. No old-save migration.

The reusable [blocking Ward provider](WARDS.md#equipped-blocking-reflection--2026-10-24)
uses fixed100WP/100WP/s like Chrysamere, with no Magicka/charge payment or added
physical DR. Ordinary physical blocking continues. No new key or channel casting
animation. Inventory Extender's supported modifier displays an authenticated
RU/EN description from central config, including power/recharge values.
Future shields may use the same source profiles; none changed in this task.
The subsequent [actor-owned extension](WARDS.md#actor-owned-wards-and-mirror--2026-10-24)
enables this blocking power for eligible NPC/creature owners as well as Player,
and paid Hasedoki/Chrysamere/Bitter Mercy channels through explicit mechanical
activation. This does not add AI choices or grant unsupported equipment slots.
Native engine-projectile interception remains a separate gap.

Native builder has192 apparel sources/182 private assignments/10 removals;
all3 addons append only this CLOT plus header count (1032/44296/909 including
TES3). Census41 IMPLEMENTED/89 UNREVIEWED; only this item's JSON/CSV review row
changes, preserving source columns, classification flags and other rows.
Actual31-ring LOAD/native+pure MR/movement/learning model, eight native apparel
suites, builder/check, syntax and record/master preservation proof PASS. These
are automated checks; native equipment, UI, block and quest gameplay UNTESTED.
The other nine fourth-batch proposals remain unimplemented.
[Pending checks](../KNOWN_ISSUES.md#warlocks-ring--native-validation-2026-10-24).

## Moon-and-Star existing rework — census reconciliation (2026-10-24)

Historical baseline below: Nov8 replaces retained Personality5 with disposition30
while keeping Speech checks30; see the current artifact section at the top.

IMPLEMENTED since v0.95a; this audit changes bookkeeping only. User correctly
recalls that `moon_and_star` already has bespoke Requiem behavior. The initial
Git commit d44d5fc, `pure_bonus_migration.reworkMoonAndStar`, archived v0.95a
release notes and the resolved runtime export agree: `moon_and_star_en` gives
constant Speech checks30 from `balance.speechcraft.moonAndStar.dialogueCheckBonus`,
while retaining original native Personality5. There is no Barter bonus. Keep
this existing owner and the MoonAndStar story script; do not add a parallel
ringPassives profile or apply the newly proposed Speech20/Barter10 replacement.

The CSV/JSON UNREVIEWED marker was stale. Mark this one item IMPLEMENTED under
`speechcraft.moonAndStar`, preserving script-sensitive nonlearning, unknown
classification flags and original13source columns. Census now40 IMPLEMENTED /
90 UNREVIEWED:30 ringPassives+9Sanguine+this existing item. Other129CSV rows and
850JSON entries/order stay unchanged. Source/runtime catalogs remain historical.
Data/whitespace checks PASS; no new runtime, addon, balance, grant or save change.
Native gameplay was not rerun. Exclude Moon-and-Star from the pending fourth10.
A possible replacement is `witch charm` (Illusion cost reduction10%), still a
proposal pending approval; the other nine proposals are unchanged.

## Third ten rings — test inventory (2026-10-24)

IMPLEMENTED / native issuance UNTESTED. By user request append one of each
third-batch ring to existing cumulative
`magic.alteration.testBootstrap.additionalTestItems`. All30 current ringPassives
now have starter entries; retain earlier20,81amulet and Sanguine grants. Reuse
current chargen-ready/startup/load flow without auto-equip, new grant/state/
charge/duplicate handling, balance or native-record changes. Repeated test
issuance remains allowed. Config syntax and exact30-profile coverage PASS.
The fourth ten-ring batch remains a proposal pending approval.

## Third ten worn rings — 2026-10-24

DECIDED / IMPLEMENTED; native equipment/UI/quest/save gameplay UNTESTED. User
approves the third10 with the explicit Night Eye replacement. Central
`enchantingMvp.ringPassives` has30 profiles, plus9 earlier Sanguine rings.
Balance TEST / NOT FINAL. All10 are original Morrowind Ring8 records; no OAAB/TD.

| Original CLOT ID | Private ENCH suffix (`requiem_ring_*_en`) | Permanent worn effect |
| --- | --- | --- |
| `ring of night-eye` | `night_eye` | Illusion spell/channel cost -10%; no Night Eye |
| `light ring` | `light` | Self Light20 |
| `hoptoad ring` | `hoptoad` | Jump height25% |
| `caius_ring` | `caius` | Lockpicking Precision20%; Pickpocket Expertise10 |
| `akatosh ring` | `akatosh` | Conjuration/Mysticism/Restoration cost -10% each; weapon charge cost -10% |
| `septim ring` | `septim` | All-melee damage10%; unarmored AR10; Speech checks10 |
| `ring_denstagmer_unique` | `denstagmer` | Fire/Frost/Shock Resistance30% each, retained |
| `ring_phynaster_unique` | `phynaster` | Poison/Magic/Shock Resistance20% each, retained |
| `ring_mentor_unique` | `mentor` | Maximum Magicka50; Magicka regeneration50% |
| `ring_wind_unique` | `wind` | Movement speed10%; Impact Resistance15% |

Append the existing family only. Shared worn LOAD registration, effect IDs/RUEN
and live resource/regen/jump/movement/security/defense/cost/charge/dialogue owners
stay unchanged. Ten private ENCHs ConstantEffect/Self/duration0/cost0/charge0
replace only the selected CLOT links. Source flag0/no SCRI, native names/models/
prices/enchant capacities/placements/NPC inventory/quest IDs remain. Four sources
were already native ConstantEffect; retain resistance values while replacing
their attribute carriers where approved. No artifact/quest classification is
inferred from names, value or unique suffixes. The unused `akatosh's ring` and
scripted Phynaster exhibit `ring_phynaster_unique_x` remain outside this pass.

Night Eye is excluded from this ring; it uses the existing Illusion cost effect
and shared school/global80% cap. Light changes its original Target delivery to
native permanent Self. Hoptoad uses existing percent jump-height/native refresh
handling. Caius Precision changes only wear, with existing native skill/perk/tier
and pickpocket rules. Akatosh's three-school bonuses combine additively with
normal gear before80%; weapon charge10 joins the common95%/minimum1 rules and
all weapon routes, without discounting charged apparel or scroll consumption.
Septim uses the existing strict `mage_armor_state.armored` criterion: any native
ARMO/shield disables its10 AR; clothing/robes and magical Shield alone do not.
Its melee/Speech bonuses are independent, with existing normalization/raw gates.
Resistance sources retain common weaknesses/caps and ordinary DR/AP. Mentor
uses existing maximum-Magicka ownership and ordinary player-rest/NPC regeneration
rules; Wind movement/Impact preserve common movement/cap75/reaction rules.
Two ring slots sum native effects; existing save/remove owners handle the result.

Authentic raw and pure-migrated audits deny all10 originals: NightEye/Caius/
Akatosh removed-effect; Light/Hoptoad unsupported-effect; Septim raw removed-effect
and migrated unique-effect; four unique-ID artifacts protected in both views.
No learning permission is lost and no archetype/blank-item crafting permission
is added. Preserve the previous3Shield+Lifestone Health exact-source learning.
Keep original Light/Caius/Imperial Cult quest rewards and all Phynaster museum
hand-in/script/exhibit paths. Original books remain; Wind speed matches the
lore description. No new controller/effect/cache, native Reflect/Night Eye,
clothing Muffle, dependency edit, startup grant, schema or old-save migration.
Earlier20 ring and81 amulet grants remain scoped to their existing collections.
[Native checklist](../KNOWN_ISSUES.md#third-ten-worn-rings--native-validation-2026-10-24).

All3 addons change only10 tail CLOTs/header counts; earlier record bytes/order
and three official master hashes unchanged. Totals including TES3:1031/44295/908;
apparel builder191 sources/181 assignments/10 removals. Native ring test covers30
source identities including4original CE,31base quest reward/transfer INFOs and
Tribunal museum scripts/hand-ins/foreign exhibit isolation. Eight native suites,
Python syntax and builder --check PASS. [Census](../data/morrowind_enchanted_items/ring_review_20261022.csv)
130 rows:39 IMPLEMENTED/91 UNREVIEWED; metadata851 changes10, other841/order/flags
and all13 CSV source-column prefixes/other120 complete rows retained.

Automated validation: expanded30-profile actual LOAD/RUEN/raw+pure learning and
consumer model PASS. It checks no Night Eye, native Self Light, native jump
adapter with existing foreign Jump/airborne gates, exact school-only/cost/charge
caps, strict9-slot ARMO/no-shield Septim gate, resistance/weakness/MR/cap owners,
maximum-Magicka/regen50, Wind movement/Impact and two-copy removal. Three shared
combat/mobility/cost plus four prior apparel/enchanting/selected-item models PASS
(eight Lua models); config/test syntax, eight native suites and Python syntax /
builder --check / scoped whitespace PASS. Native gameplay remains UNTESTED.

## Third ring proposal: Night Eye replacement — 2026-10-24

DECIDED: the user rejects Night Eye20 for `ring of night-eye`, reserving Night
Eye for special abilities. Do not introduce Night Eye through reviewed equipment.
The replacement proposal is permanent Illusion spell/channel cost reduction10%
while worn, using the existing school economy effect and shared80% cost cap.
The replacement and the third10 are approved and implemented in the section
above. The equipment restriction remains; existing spell/ability definitions
and the previously scoped starter grants are unchanged.

## Second ten rings — test inventory (2026-10-24)

IMPLEMENTED / native issuance UNTESTED. By user request append one of each
second-batch ring to the existing cumulative
`magic.alteration.testBootstrap.additionalTestItems`. All20 current ringPassives
now have starter entries; retain first10,81amulet and Sanguine grants. Reuse
current chargen-ready/startup/load behavior without auto-equip, new script,
charge/state/duplicate handling or balance/native-record changes. Repeated test
issuance is allowed. Config syntax and exact20-profile coverage PASS.
Third-batch effects remain proposals until approved.

## Second ten worn rings — 2026-10-24

DECIDED / IMPLEMENTED; native equipment/UI/quest/save gameplay UNTESTED.
User approves ten more official Morrowind rings; `enchantingMvp.ringPassives`
now has20 profiles, plus9 earlier Sanguine rings. Balance TEST / NOT FINAL.

| Original CLOT ID | Private ENCH suffix (`requiem_ring_*_en`) | Permanent worn effect |
| --- | --- | --- |
| `ring of shadow form` | `shadow_form` | Visual detection reduction5% |
| `chameleon ring` | `chameleon` | Visual detection reduction10% |
| `eye-maze ring` | `eye_maze` | Visual detection reduction15% |
| `shadowweave ring` | `shadowweave` | Visual detection reduction15%; Impact Resistance10% |
| `shadowmask ring` | `shadowmask` | Visual detection reduction25% |
| `ring of transcendent wisdom` | `transcendent` | Conjuration spell/channel cost -10% |
| `ring of transfiguring wisdom` | `transfiguring` | Weapon charge cost -10% |
| `juicedaw ring` | `juicedaw` | Carry weight50 |
| `lifestone` | `lifestone` | Maximum Health25 |
| `heartstone` | `heartstone` | Maximum Fatigue25 |

Append existing group only: shared worn LOAD registration, pure effect IDs and
RU/EN, stat/resource/carry/visual/impact/cost/charge owners stay unchanged. All10
private ENCHs ConstantEffect/Self/duration0/cost0/charge0, source CLOT Ring8.
Retain original CLOT IDs, names, physical fields, raw flags0/no SCRI, placements,
NPC inventories, native quest rewards/transfers and shared original ENCH users.
Juicedaw FG_DebtOrc, Chameleon TG_BadGandosa, EyeMaze HH_EbonyDelivery and ShadowForm
TG_KillIenith retain exact native identities. No artifact classification is
inferred from price/name/strength. No OAAB/TD or unused duplicate enrollment.

Visual reductions use the existing native active-effect sum and bounded0..100%
reader; multiply the visual profile after its usual stance/skill/perk/armor/
lighting factors. Hearing/noise and footwear-only Muffle are unchanged. Two
Shadowmasks contribute50 visual points; no native Chameleon/invisibility. Woven
Impact10 follows the shared75% cap and deterministic reaction owner, replacing
native Sanctuary rather than adding a dodge chance. School economy10 affects
Conjuration only and existing ordinary/Quick/Empowered/channel/UI costs under
80%; it does not grant a school skill. Weapon economy10 is additive under95%/
minimum1 across existing weapon routes, without discounting charged apparel or
consuming fewer scrolls. Juicedaw50 and both25 resources use existing modifier
ownership, including two equipped copies/removal, with no raw attributes.

Authentic raw and pure-migrated learning audits retain Lifestone's Fortify Health
permission through an exact one-effect private constant payload; original3
Shield ring teaching stays. Other9 already denied (8removed-effect,
Juicedaw unsupported-effect), so no permission is lost and no new archetype or
blank-item creation eligibility appears. Existing source/provenance/known/payload
guards remain. Source skill13 means Conjuration and9 means Enchant; the approved
replacements do not accidentally buff Blunt Weapon or Armorer.
No new runtime controller/effect/cache, native Reflect, dependency edit, startup
grant, schema or legacy migration. Current native equipped-effect/save behavior
is retained; earlier10 ring and81 amulet grants remain scoped to those items.
[Native checklist](../KNOWN_ISSUES.md#second-ten-worn-rings--native-validation-2026-10-24).

Source/build proof: all3 addons change only10 tail CLOTs/header counts, previous
record bytes/order and official master hashes retained. Counts including TES3:
1021/44285/898; generalized apparel181 sources/171 assignments/10 removals.
[Ring census](../data/morrowind_enchanted_items/ring_review_20261022.csv)130 rows:
29 IMPLEMENTED (20+9Sanguine),101 UNREVIEWED. JSON851 updates10, other841/order/raw
flags preserved; all13 CSV source-column bytes and other120 rows unchanged.
Expanded20-profile actual LOAD/RUEN/raw+pure-learning/consumer model, four shared
charge/cost/visual/impact and four prior apparel/enchanting/selected-item models
PASS; config/test syntax, eight native suites, Python syntax and builder --check
PASS. Gameplay remains UNTESTED. Five shadow profiles exercise all stance/perk/
heavy-armor factors and two-slot sums/removal; hearing/noise/hiding remain, Impact
uses75 cap, cost remains matching-school80, weapon charge95/min1. Existing first10
consumer/source contracts remain in the same fixture.

## First ten rings — test inventory (2026-10-24)

IMPLEMENTED / native issuance UNTESTED. User requests the first10 implemented
rings in inventory. Add one of each exact `ringPassives` ID to the existing
central `magic.alteration.testBootstrap.additionalTestItems`. Reuse the current
chargen-ready/startup/load grant without auto-equipping or extra charge/state/
duplicate handling. Earlier amulet/Sanguine grants stay intact; repeated test
issuance is allowed. Config syntax and exact ten-profile coverage PASS.
The later second-batch implementation above does not extend this starter grant.

## First ten worn rings — 2026-10-22

DECIDED / IMPLEMENTED; native equipment/UI/quest/save gameplay UNTESTED.
The user approves these10 official Morrowind rings as permanent worn bonuses.
Nine earlier Sanguine rings remain unchanged. Balance TEST / NOT FINAL, stored
in `balance.enchantingMvp.ringPassives`; no OAAB/TD enrollment.

| Original CLOT ID | Private ENCH suffix (`requiem_ring_*_en`) | Constant effect while worn |
| --- | --- | --- |
| `life ring` | `life` | Maximum Health25 |
| `cl_ringofregeneration` | `regeneration` | Health regeneration50 = 0.1% maximum Health/s before existing penalties |
| `feather ring` | `feather` | Carry weight25 |
| `first barrier ring` | `barrier_1` | Ordinary Shield3 AR |
| `second barrier ring` | `barrier_2` | Ordinary Shield6 AR |
| `third barrier ring` | `barrier_3` | Ordinary Shield9 AR |
| `mage_ring` | `mage` | Maximum Magicka25; Magicka regeneration25% |
| `fighter_ring` | `fighter` | All-melee damage5%; maximum Fatigue25 |
| `thief_ring` | `thief` | Pickpocket Expertise10; Lockpicking Precision10% |
| `ancestor's ring` | `ancestor` | Undead summon duration25% |

Reuse the existing `registerWornItemPassives` LOAD path, pure definitions and
RU/EN effect names/descriptions, native Shield and resource/regen/carry/combat/
security/summon owners. All10 private ENCHs are ConstantEffect/Self/duration0,
zero charge/cost. No old healing/casting/attribute/summon payload remains on the
reviewed items. Original shared ENCHs/other users are preserved. Native CLOT
names, prices, models, enchant capacities, flags (Regeneration0x400), no-script
state and exact quest reward/transfer IDs remain unchanged; do not infer new
artifact classifications from that flag. Three Barrier rings retain their
original Shield teaching through authenticated exact source/payload policies;
other seven replacements add no learnable archetype. Earlier worn families and
blank-ring crafting eligibility stay unchanged.

Two native ring slots sum their equipped bonuses normally; no new inventory
scan/cache is added. `conjuration_duration.possibleSummonBonuses` now includes
ring profiles and enumerates Ring8 choices twice for native LOAD status timers,
including two copies of Ancestor. One ring adds25%, two add50%, Undead only.
The shared live actor reader/perk/cast/save owners stay unchanged; maximum legal
worn Undead total becomes140% (x2.40), Daedra remains90% (x1.90). These are current
equipment maxima, not hard caps. Saved summons keep their chosen lifetime after
gear changes/load. Bound gear, Command, scroll skill25 and school XP are unchanged.
No new controller, native Reflect, clothing Muffle, dependency edit, startup
grant, migration or save schema. [Native checklist](../KNOWN_ISSUES.md#first-ten-worn-rings--native-validation-2026-10-22).

Validation: actual ring LOAD/RUEN/source-learning/consumer model and typed timer
model (288 legal equipment cases for18 creature families), five summon/scroll/
save/tooltip and eight prior worn-family/enchanting/reader regressions PASS.
Six scoped Lua syntax checks, eight native suites, Python syntax and builder
--check PASS; native gameplay remains UNTESTED. All3 addons add only10 tail CLOTs
and header counts, with earlier bytes/order/master hashes preserved; totals
1011/44275/888 including TES3. Apparel builder171 sources/161 assignments.
[Ring census](../data/morrowind_enchanted_items/ring_review_20261022.csv)130 rows:
19 IMPLEMENTED (10new+9Sanguine),111 UNREVIEWED. Metadata851 changes10 only;
other841/order/classification flags and all13 original census columns retained.
Raw/pure-migrated sources confirm Shield learning3, other7 already denied.

## All enchanted amulets — test inventory (2026-10-22)

IMPLEMENTED / native issuance UNTESTED. By user request, the cumulative starter
grants one of each of all81 official enchanted amulets in the reviewed census:
78 exact IDs in `magic.alteration.testBootstrap.additionalTestItems`, plus the
three existing Sanguine amulet grants. The remaining76 IDs join the earlier two
utility amulets without changing item effects, native records or auto-equipping.
Reuse the existing chargen-ready/startup/load flow; repeated issuance is allowed.
No OAAB/TD items, charge overrides, new grant ledger or old-save migration.
Config syntax and exact census-set coverage PASS. Earlier no-new-grant notes
refer to their individual implementation batches and are superseded here.

## Final eight amulets — 2026-10-22

DECIDED / IMPLEMENTED; actual controller/payment/executor,71/7 content/UI/source,
modifier/29-field reader, relevant regression/native/syntax models PASS;
OpenMW gameplay/visuals UNTESTED. The user approves the
last table. All81 official enchanted amulets are now IMPLEMENTED /0 UNREVIEWED:
71 central worn profiles, three earlier Sanguine amulets, seven selected charged
items (two channels and five releases). Earlier counts are historical. No OAAB/TD.

| Original CLOT ID | Approved behavior |
| --- | --- |
| `amulet of almsivi intervention` | Ordinary Almsivi Intervention; charge40/cost8, five uses |
| `amulet of divine intervention` | Ordinary Divine Intervention; charge40/cost8, five uses |
| `amulet of mark` | Ordinary Mark in shared Requiem state; charge90/cost18, five uses |
| `amulet of recall` | Recall to shared active Requiem mark; charge90/cost18, five uses |
| `amulet of ashamanu (unique)` | Self Health50 plus Cure Common/Blight Disease; charge530/cost106, five uses |
| `amulet of shadows` | Worn visual detection reduction25%; Illusion spell cost reduction15% |
| `amuletfleshmadewhole_uniq` | Worn Health regeneration100 (0.2% maximum Health/s), Poison/Common/Blight Disease Resistance50% each |
| `madstone` | Worn Magic Resistance25%; ordinary spell preparation penalty25% |

All numbers are TEST / NOT FINAL in `balance.channelItems` and
`enchantingMvp.amuletPassives`. Eight private31-character-safe ENCH links isolate
the exact CLOTs: `requiem_amulet_{almsivi,divine,mark,recall,ashamanu,shadows,flesh,madstone}_en`.
Original source ENCHs, names, flags, placements, dialogue/quest IDs and other
users remain. Ashamanu MS_WhiteGuar, Flesh HT_FleshAmulet and Madstone
B2_AhemmusaSafe transfers retain exact identities. No new grant; the earlier
two utility test grants stay intact. No native Reflect, native Sound payload,
clothing Muffle, dependency edit, old-save migration or parallel casting owner.

### Selected release and payment

The existing selected-item owner/controller now accepts `castType='release'`
alongside channels. Select in the ordinary magic list, prepare in Spell stance,
hold READY, then release Use; only the animation release marker requests GLOBAL
payment. Preparation and early cancellation are free. GLOBAL revalidates exact
instance/owner/selection/spell/stance/mobility/cell and reserves the authored
native charge cost. These sources have no Magicka, school XP, learned-spell or
perk requirement, Quick or empowered route, weapon-charge discount, copied
scroll consumption or virtual-skill inheritance. Item Silence/Sound exemptions
remain. Existing ordinary spell profiles/preparation are reused; Ashamanu has
one private inert selector and prepared-only Self release profile0.35s.

The authenticated executor consumes exactly one paid release receipt immediately
before dispatch. The source detaches its payment into the persisted GLOBAL
finalize/cancel acknowledgement journal before a teleport can change cell or
open a choice window. Duplicate/stale responses cannot dispatch twice; a release
never creates paid channel time. Missing executor or invalidation before dispatch
refunds. After dispatch, no mark/restricted destination/choice cancellation,
miss/failure or load remain spent attempts, matching ordinary releases. Current
load clears holds/pending choices and retries closure/refund, without replaying
the effect or refilling charge. Only native ItemData stores current charge.

### Existing effect owners

Teleport amulets use `RequiemMysticismTeleport`'s existing normal four actions,
shared `{slots,active}` state, destination resolver and restriction checks.
Normal Mark createsI only when empty and later replaces existing slots; it never
unlocks additional slots. Recall uses active; interventions choose one nearest
marker of their own network. Pending choices retain the authenticated paid-item
origin flag to suppress spell XP; the detached source need not stay selected.
No native Mark-store migration or second teleport is added.

Ashamanu extends `RequiemRestorationHealing.releaseItem`: fixed50 Self Health
through the existing healing helper, no Restoration perk scaling/Respite/XP,
and the existing two native Self cure spell sources with ordinary beneficial
defense bypass. It retains the normal living-only healing gate. Disease cures
are native cure effects, not a second disease-removal system; poison and Corprus
are not included. The private item ENCH/SPELL carries no native healing/cure
payload, so dispatch occurs once. Flesh gives resistance and regeneration,
not automatic cure of existing disease/poison.

Two new inert pure bonuses extend the existing owners:
`visualDetectionReduction` / `requiem_visual_detection_reduction` multiplies
the player's existing visual detection profile by0.75 while worn, leaving
crouch/skill/perk/armor/lighting and hearing factors in place, without native
Chameleon or invisibility. `spellPreparationPenalty` /
`requiem_spell_prepare_penalty` enters shared Player/NPC casting status:
`1 + (max(native Sound, owned Sound) + item penalty)/100`.
Madstone alone gives1.25; hostile Sound50 plus it gives1.75. Freeze the result
for that preparation; release/READY and already-running channels are unchanged.
Item/scroll exemptions apply before this calculation. Both use current native
active-effect state and existing cleanup/save owners; no new persistent cache.

RU/EN show release use/cost/remaining uses or channel time in existing IE/MWE
adapters, and the list now accepts exactly seven authenticated charged CLOTs
alongside all eligible scrolls. Three new worn items stay outside the active
list. All eight replacements are nonlearnable; no new learnable archetype.
[Validation](../KNOWN_ISSUES.md#final-eight-amulets--native-validation-2026-10-22).

Native/source verification: only+8 CLOTs/header counts, all previous addon record
bytes/order and three official master hashes intact; totals1001/44265/878 with
TES3, apparel161 sources/151 assignments. JSON851 updates8/retains other843 and
flags/order; CSV81 retains all13 source columns and other73 complete rows.
Actual raw and pure-migrated sources all denied learning (Shadows removed-effect,
other seven unsupported-effect); all replacements remain denied, no new loss.
Relevant focused models PASS; broader old fixture limitations remain listed in
Known Issues. This does not mark gameplay/quest/animation behavior TESTED.

## Remaining eight seventh-batch amulets — 2026-10-22

DECIDED / IMPLEMENTED; expanded68-profile actual content/consumer/source-learning
and retained channel/regression/native/source/syntax models PASS; native gameplay
UNTESTED. The user approves the remaining
eight proposed passives after the two charged utility exceptions. All are base
Morrowind CLOT Amulet9, including the misleadingly named `thong`. Central worn
profiles68 plus Sanguine3 and charged channels2 give73 IMPLEMENTED /8 UNREVIEWED
of81 official enchanted amulets. Older counts below describe earlier stages.
Balance values TEST / NOT FINAL; OAAB/TD excluded.

| Original record ID | Permanent effect while worn |
| --- | --- |
| `amulet of 6th house` | Maximum Health50; final percentage Fatigue regeneration -25% |
| `amulet of domination` | Speech checks10; Conjuration spell cost -15% |
| `amulet of light` | Self Light20 |
| `light amulet` | Self Light20, identical to the previous item |
| `amulet_agustas_unique` | Nominal one-/two-handed armor penetration10 each; Magic Resistance15% |
| `amulet_gem_feeding` | Weapon enchantment charge cost -15% |
| `hlervu_locket_unique` | Lockpicking Precision10% |
| `thong` | Physical ranged damage +10%; maximum Fatigue25 |

Append only `enchantingMvp.amuletPassives`; reuse existing pure/native effects,
worn LOAD registration, resource/stat/regen/cost/penetration/ranged/security
owners and RU/EN effect localization. Eight separate private31-character-safe
ENCHs use `requiem_amulet_{sixth_house,domination,light,light_plain,agustus,gem_feeding,hlervu,thong}_en`:
ConstantEffect, Self, duration0, cost0, charge0. Prior60 profiles, two charged
channels and their two startup grants stay intact. No new controller, effect
archetype, activation, native Reflect, clothing Muffle or external dependency edit.

Sixth House uses the existing final Fatigue regeneration penalty after bonuses,
mutations/rest and knockout recovery; direct Restore Fatigue is unchanged.
Its original effect was Drain Personality, not Corprus infection. Agustus nominal
penetration10 gives Normal5/Power10 only in the existing penetrating direction,
under the80% cap, without a mandatory weapon perk; unarmed/ranged/other damage
directions receive no such bonus. Gem Feeding's item charge bonus works without
Enchanting Fundamentals and joins existing weapon discounts/caps, including
bow/melee/staff/channel/hybrid routes; it never discounts the two apparel
channels. Thong's ranged bonus uses the common normalized ranged chain once,
including G throwing; no projectile/AP change. Precision affects lockpick wear
only, preserving lock tier/difficulty, sweet spot and skill/perk gates.

Both Light items reuse the engine's constant Self Light; this does not change
the custom stealth lighting sampler. `light amulet` retains its source RU name
«Амулет легкости»; it is not a Feather payload. Source IDs, names, flags,
placements, scripts/dialogue/quest references and original shared ENCHs remain.
Agustus's exact-ID Satyana/MS_ArenimTomb hand-in is preserved. The converted
enchanted `hlervu_locket_unique` is separate from the actual unenchanted Bal
Molagmer quest heirloom `exquisite_amulet_hlervu1`, which remains untouched.
Gem Feeding's vampire reward and Zainab ceremonial `thong` keep exact IDs.

All eight replacements are nonlearnable. Gem Feeding intentionally loses its
old `soul_trap` source-learning permission; no hidden Soultrap payload or new
archetype is retained. Other original denials and earlier Shield learning stay
unchanged. Native build updates only these eight CLOT links/header counts;
native source payloads are not overwritten. No additional grants, save schema
change or old-save migration. Current native worn effects use existing save/load
owners. [Pending validation](../KNOWN_ISSUES.md#seventh-batch-eight-passive-amulets--native-validation-2026-10-22).

Verification preserves all prior addon record bytes/order and official master
hashes. Builder153 reviewed apparel sources/143 private assignments; addons
993/44257/870 records including TES3. JSON851 updates only8 existing entries,
with original flags/order and other843 intact. CSV81 updates only8 reviews,
preserving all13 original source columns and other73 complete rows.

## Selected charged amulet channels — 2026-10-22

DECIDED / IMPLEMENTED; scoped actual-owner/content/UI/native/source/syntax
models PASS; native OpenMW gameplay/visuals UNTESTED. These two form the active
exception to the worn passives. At their initial implementation the earlier60
worn profiles/Sanguine3 were retained, giving65 IMPLEMENTED /16 UNREVIEWED.
The later eight approved passives are described above.

| Original CLOT ID | Existing held effect | Private ENCH |
| --- | --- | --- |
| `amulet of levitating` | Levitation | `requiem_amulet_levitation_en` |
| `amulet of water walking` | Water Walking | `requiem_amulet_waterwalk_en` |

Select the exact inventory copy in the normal magic window, then hold ordinary
Use in Spell stance. Existing spell preparation/readiness starts the maintained
provider after payment; release, death/incapacitation, animation loss, selection,
stance/cell change, menu/inactive, disable or depletion ends it. No extra binding
or weapon-casting input, Magicka, learned spell, school XP, empowerment or Quick.
Selected item casting follows the existing item Silence/Sound exemption. No
separate worn-item requirement is added; native selection may equip where
applicable. Other clothing/passive jewelry is not added to the magic list.

`balance.channelItems.profiles` authors each item's power and native charge:
TEST / NOT FINAL600 capacity,10charge/s,5charge per0.5s packet, explicit effective
Alteration25 (current Levitation speed ratio0.60). This fixed item value is
independent of `channelScrolls.effectiveSkill`; ordinary spells and weapon
profiles retain their rules. Water Walking keeps its existing depth256 guard.
Weapon charge savings never discount apparel. Normal recharge uses the same
native ItemData pool; no parallel saved charge counter.

Extend `channel_scroll_player`'s selected-source authority with a distinct
`kind='enchantedItem'`, while retaining the existing registered interface.
Exact CLOT type9, record/private ENCH, inventory owner/count, selected instance,
spell selection, cell, stance and held token are checked. The GLOBAL staff
ledger uses a separate charged-item token namespace and revalidates the source.
The shared utility provider separates paid time from the staff-only pose: these
items keep the normal prepared/channel animation and Flight integration.
Private CastOnUse ENCHs contain inert selector markers only; no native active
Levitate/Water Walking payload or Reflect is emitted.

Preparation is free. GLOBAL reserves a packet before activation; its receipt is
finalized only after provider start/confirmation. The running provider prefetches
one packet while at most one interval remains. Each accepted transfer is spent;
unused queued credit/pending reservations refund additively up to native capacity,
preserving intervening pool changes. Short final packet fractions cannot sustain
an effect. Release/load do not refund already transferred fractions or resume a
hold. Current saves retain serials/outstanding exact receipts and native charge;
load removes only the provider's owned native contribution and cancels pending
payments. A saved outbound disposition journal retains finalize/cancel requests
until GLOBAL acknowledges exact receipt closure; load retries even when saving
between event delivery stages or after the source was already released. This
prevents lost refunds or orphaned paid receipts. Native/OSSC fallback for owned
selectors remains suppressed when the source owner/registry is unavailable or
the feature is disabled. Opening a paused or unpaused menu consumes the current
physical press; a fresh release/press is required afterwards. No migration for
older saves or external dependency edit.

2026-10-22 follow-up, DECIDED / IMPLEMENTED / in-game issuance UNTESTED: at the
user's request, add one original copy of each amulet to existing
`magic.alteration.testBootstrap.additionalTestItems`. The cumulative starter
grants them after chargen readiness through its existing player-added handshake.
No automatic equipment, charge overrides, duplicate guard or saved grant ledger.

Source quest IDs/scripts/flags, original shared ENCHs and the other79 amulets
remain intact. Both were already nonlearnable; no new disenchantment archetype.
RU/EN descriptions show the held action, rate, native charge and payable time.
[Manual validation](../KNOWN_ISSUES.md#charged-amulet-channels--native-validation-2026-10-22).

## Sixth ten worn amulets — 2026-10-21

DECIDED / IMPLEMENTED; expanded60-profile actual content/learning/consumer model,
six duration-owner/LOAD/UI/scroll/save models, two prior cost/belt models and
native/source/metadata/syntax checks TESTED; native gameplay UNTESTED. The user approves this table
and the replacement of six active summons and active Lock/Open with permanent
worn bonuses. Values TEST / NOT FINAL. Current review:60 central profiles plus
Sanguine3, or63 IMPLEMENTED /18 UNREVIEWED of81 official amulets. Earlier counts
are historical; OAAB/TD remain excluded.

| Record ID | Constant effect while worn |
|---|---|
| `amulet of igniis` | Daedra creature-summon lifetime +25%; Fire Resistance25% |
| `bone charm` | Undead creature-summon lifetime +25% |
| `graveward amulet` | Undead creature-summon lifetime +25% |
| `ghost charm` | Conjuration spell cost -10% |
| `summon ancestor amulet` | Conjuration spell cost -10% |
| `amulet of shades` | Undead creature-summon lifetime +25%; maximum Magicka25 |
| `blood despair amulet` | Magic Resistance15%; Magicka regeneration +25% |
| `crimson despair amulet` | Magic Resistance15%; Magicka regeneration +25% |
| `amulet of locking` | Lockpicking Precision10% |
| `amulet of opening` | Lockpicking Precision15% |

Append only `enchantingMvp.amuletPassives`, reusing existing pure/native effects,
RU/EN, worn/stat/cost/learning/security/summon owners. All10 authenticate Morrowind
Amulet9 and use separate private CE/Self/duration0/cost0/charge0 ENCHs:
`requiem_amulet_{igniis,bone,graveward,ghost,ancestor,shades,blood_despair,crimson,locking,opening}_en`.
The shorter Crimson ID respects the native31-character limit. Bone/Graveward,
Ghost/Ancestor and Blood/Crimson pairs keep equal new bonuses with distinct
private links and preserve their shared original ENCHs. `amulet of shades` is
the Bonewalker item; the separate same-RU-name `amulet of shadows` with Chameleon
is outside this batch and remains unreviewed. All previous50 profiles stay intact.

These six former summoning items no longer summon on use. Their duration bonuses
join current creature-summon rules across spells/scrolls/items, with one equipped
Amulet9 choice. Igniis affects Daedra including atronachs; Bone/Graveward/Shades
affect Undead. Positive types cannot leak to the other family. Generic Aryon15
and Woe25 plus a typed amulet25 and matching typed belt25 still give90%, x1.90;
the legal totals0/15/25/40/50/65/75/90 are unchanged. No extra runtime owner or
duration-helper edit; LOAD already enumerates amulet profiles by slot. Bound
gear/Command, costs, caps, variants and creature stats retain their rules.
[Duration contract](CONJURATION.md#typed-amulet-summon-lifetimes--2026-10-21).

Conjuration cost10 affects that school only under the shared80% cap. Locking and
Opening lose active Lock/Open; Precision only reduces lockpick wear by10/15%,
without changing lock difficulty, sweet spot, raw skill, tool/perk requirements
or opening locks automatically. MR15 follows ordinary weakness/cap accounting;
regeneration25 increases the base Magicka component rather than the Willpower
component, preserving combat/rest/NPC rules. Magicka25 uses the current owned
maximum/current delta once, including clean removal/current-save ownership.

Authentic raw and real pure-migrated source learning: Blood/Crimson already deny
`removed-effect`; other8 deny `unsupported-effect`. All10 stay nonlearnable with
no additional teaching loss; first-batch Shield remains learnable. No hidden
active payload or new learnable archetype. Preserve IDs, original source/shared
ENCHs, names, prices, capacities, flags, models, placement and rewards. Scoped
official INFO/SCPT/BOOK audit found no direct ID/name/source-ENCH dependencies;
this does not establish in-game quest validation.

Native scope143 sources/133 assignments plus10 removals. All3 addons gain only10
CLOTs/header+10; earlier bytes/order, all3 master hashes and370 weapon links stay
intact. Seven prior DLC sources retain exact-master authentication. Six native
suites and builder --check pass, including explicit preservation of Chameleon
Shadows. Manual metadata stays851 rows with ten updates only, preserving other841
entries/order/raw flags; CSV keeps all13 source columns and other71 rows. Models
cover72 actual one-profile-per-slot combinations and all18 creature families,
including typed50+generic40, opposite-type isolation and saved chosen lifetime.
No new effect, controller, dependency edit, script registration, starter
grant, save schema or old-save migration. Current CE/resource/summon owners retain
persistence. Full restart required.
[Native checklist](../KNOWN_ISSUES.md#sixth-ten-amulets--native-validation-2026-10-21).

## Fifth ten worn amulets — 2026-10-21

DECIDED / IMPLEMENTED; expanded50-profile actual content/learning/consumer model,
three prior combat/belt models, source/native/metadata and syntax checks TESTED;
native gameplay UNTESTED. The user approves these ten constant worn replacements,
TEST / NOT FINAL values. Current review:50 central
profiles plus Sanguine3, or53 IMPLEMENTED /28 UNREVIEWED of81 official amulets.
Earlier counts describe previous stages; OAAB/TD remain excluded.

| Record ID | Constant effect while worn |
|---|---|
| `bonebiter charm` | One-handed and two-handed weapon Armor Penetration +5 percentage points each, nominal |
| `clench charm` | Flat Hand-to-Hand damage3 |
| `evil eye charm` | Speech checks +5 |
| `fuddle charm` | Maximum Magicka25 |
| `gripes charm` | Maximum Fatigue25 |
| `hex charm` | Magic Resistance10% |
| `spirit charm` | Maximum Health25 |
| `stumble charm` | Impact Resistance15% |
| `woe charm` | Magicka regeneration +25% |
| `red despair amulet` | Magic Resistance10%; Magicka regeneration +25% |

Append only central `enchantingMvp.amuletPassives`; use existing pure/native
effects, RU/EN and current stat/combat/learning owners. All10 sources authenticate
Morrowind Amulet9, without attached scripts. Each has a separate private
`requiem_amulet_{bonebiter,clench,evil_eye,fuddle,gripes,hex,spirit,stumble,woe,red_despair}_en`
CE/Self/duration0/cost0/charge0 payload. All previous40 profiles remain unchanged,
including ordinary Heartheal Shield15 and the Necromancer/Infectious penalties.

Bonebiter uses both existing handedness AP effects, added to explicit perk AP
without requiring a perk or scaling with raw skill. The weapon's penetrating
attack direction receives +2.5 percentage points on Normal and +5 on Power
attacks; other directions, unarmed and ranged gain none. Existing80% AP cap,
armor/damage rules, prediction and weapon tooltips remain authoritative. This
does not grant universal AP on every swing or alter material/perk requirements.
Clench adds flat3 to Hand-to-Hand Health/Fatigue damage through the existing
owner, outside the percentage reference component, without weapon/ranged damage.

Resource25 uses the current owned maximum/current delta once and removes through
the same owner. Speech5 changes dialogue checks, not raw skills/perk gates.
Magic Resistance10 uses ordinary weaknesses/caps, not native Reflect/absorption.
Impact15 uses the current75% cap and deterministic reactions/repeat protection.
Magicka regeneration25 adds to the base component, not the Willpower-derived
part; existing player/NPC, processing and combat/rest rules remain unchanged.

Authentic raw and actual pure-migrated pre-enrollment sources all deny learning
as `removed-effect`; no old permission is lost. All10 replacements remain
nonlearnable; earlier Shield teaching remains. Original source/shared ENCHs,
IDs, flags, models, prices, capacities, placement and names are retained, including
the native trailing space in Woe's RU name. Scoped source audit found no direct
ID/name references in official INFO/SCPT/BOOK; this is not a native gameplay test.
The Sixth House amulet is outside this batch and remains unreviewed.

Native scope133 sources/123 private assignments plus10 removals. Each addon gains
only10 CLOTs/header+10; every previous record byte/order, all3 official master
hashes and370 weapon links are retained. The seven prior DLC links still
authenticate their actual masters. Six native suites and builder --check pass.
Manual metadata stays851 rows, changing these10 only; other841 entries/order/raw
flags remain intact. CSV retains all13 original columns and other71 rows.
No new effect/archetype, controller, dependency edit, script registration,
starter grant, save schema or old-save migration. Existing CE/resource owners
retain current-save persistence. Full restart required.
[Native checklist](../KNOWN_ISSUES.md#fifth-ten-amulets--native-validation-2026-10-21).

## Fourth ten worn amulets — 2026-10-21

DECIDED / IMPLEMENTED; expanded40-profile actual content/learning/consumer model,
four prior owner models, source/native/metadata and syntax checks TESTED; native
gameplay UNTESTED. The user approves the following ten constant worn replacements;
values are TEST / NOT FINAL. Current review:
40 central profiles plus Sanguine3, or43 IMPLEMENTED /38 UNREVIEWED of81 official
amulets. Counts in earlier sections describe previous stages. OAAB/TD excluded.

| Record ID | Constant effect while worn |
|---|---|
| `amulet of admonition` | Frost Resistance25%; Impact Resistance15% |
| `amulet of far silence` | Illusion spell cost -15% |
| `amulet of silence` | Illusion spell cost -10% |
| `silence charm` | Illusion spell cost -10% |
| `st. sotha's judgement` | Shock Resistance25%; Destruction spell cost -10% |
| `thunderfall` | Shock Resistance25%; maximum Magicka25 |
| `amulet of infectious charm` | Speech checks +15; final Fatigue regeneration -25% |
| `doze charm` | Fatigue regeneration +25% |
| `sleep amulet` | Fatigue regeneration +50% |
| `soulpinch charm` | Maximum Magicka25; Magicka regeneration +25% |

Append only central `enchantingMvp.amuletPassives`, reusing existing effects,
RU/EN and stat/cost/learning owners. All10 have separate private
`requiem_amulet_{admonition,far_silence,silence,silence_charm,sotha,thunderfall,infectious,doze,sleep,soulpinch}_en`
CE/Self/duration0/cost0/charge0 payloads. Two ordinary Silence records retain
identical bonuses with distinct links; their shared original ENCH stays intact.
Infectious Charm authenticates Bloodmoon, without a base-master fallback; other
nine are Morrowind. Existing30 profiles, including ordinary Heartheal Shield15
and Necromancer25/50/50/50, remain unchanged.

Resistance and Impact use existing weakness/cap accounting (Impact cap75%) and
deterministic control/repeat protection. Cost reductions affect their own school
only, summed with other sources under the shared80% cap. No native Silence,
Paralysis or attack payload remains in these replacements. Resource bonuses use
the current owned maximum/current delta once. Positive Fatigue/Magicka bonuses
remain additive to their existing base regeneration components; Soulpinch does
not multiply the Willpower-derived part. Combat/rest rules stay unchanged.
Infectious Charm's existing final-rate penalty multiplier is0.75 after positive
bonuses/mutations/rest, without reducing direct/flat Restore Fatigue. It no
longer grants raw Personality, native Drain Fatigue or Disease Weakness. Speech15
affects checks, not raw skills/perk gates; no new attribute or regeneration owner.

Authentic pre-enrollment raw/pure-migrated learning: Admonition taught
`frost_damage`, Sotha/Thunderfall `shock_damage`, Doze `damage_stamina`, and
Soulpinch `damage_magicka`. Their approved non-damage replacements intentionally
end these five permissions. Silence3/Infectious already denied `removed-effect`,
Sleep `unsupported-effect`. All10 replacements deny learning; earlier Shield
teaching remains. No hidden attack effects, learnable archetypes or forging rules.

Preserve source IDs, shared ENCHs, models, prices, capacities, flags, placement and
quest/dialogue rewards. Admonition's Baladas book rewards, Far Silence's
`TG_BadGandosa` reward and Sleep's `EB_Bone` reward remain unchanged. In particular,
Infectious Charm remains the same `BM_Airship` inventory/hand-in item; existing
removal and1500/2000 gold outcomes are untouched, and the social role is retained.
Native scope123 sources/113 private assignments plus10 removals; all3 addons gain
only10 CLOTs/header+10, keeping all previous bytes/order, official master hashes
and370 weapon links. Seven DLC amulets authenticate their actual master. Native
source audit retains the three Bloodmoon INFO hand-in outcomes; this does not
establish in-game quest validation. Metadata850→851 via nine existing reviews and
one new Bloodmoon entry; other841 entries/prior order/raw flags stay unchanged.
CSV keeps all13 raw columns and other71 rows; all81 census amulets now have manual
metadata entries. New DLC classifications remain unknown, without inference from
native persistence flags. Six native suites and builder --check pass.
No starter grant, dependency edit, registration, save schema or old-save migration.
Current CE/resource owners handle save/load. Full restart required.
[Native checklist](../KNOWN_ISSUES.md#fourth-ten-amulets--native-validation-2026-10-21).

## Remaining nine of the third amulet batch — 2026-10-21

DECIDED / IMPLEMENTED; actual content/learning/consumer models, native/source/
metadata and syntax checks TESTED; native gameplay UNTESTED. The user approves
the remaining nine from the proposal; Necromancer retains its newer four-effect
contract below. Values are TEST / NOT FINAL. Current review is30 central profiles
plus Sanguine3, or33 IMPLEMENTED /48 UNREVIEWED of81 official amulets. Counts in
earlier entries are historical. OAAB/TD remain excluded.

| Record ID | Constant effect while worn |
|---|---|
| `artifact_amulet of heartfire` | Maximum Fatigue50; movement speed +10%; Armor Rating15 only without any armor/shield |
| `artifact_amulet of heartheal` | Flat Hand-to-Hand damage5; physical melee damage +10%; ordinary Armor Rating15 |
| `artifact_amulet of heartrime` | Maximum Magicka75; Conjuration spell cost -15%; creature-summon lifetime +25% |
| `artifact_amulet of heartthrum` | Maximum Magicka50; pooled Spell Absorption15 percentage points; Shock Resistance25% |
| `amulet_gaenor` | Barter +15%; Pickpocket Expertise5; Lockpicking Precision15% |
| `amulet_salandas` | Blunt-weapon damage +15%; weapon-attack/block Fatigue cost -10% |
| `exquisite_amulet_arobar1` | Fire-spell Health damage +15%; Fire Resistance25% |
| `amulet of frost` | Frost Resistance25% |
| `amulet_usheeja` | Frost Resistance25% |

Append only `enchantingMvp.amuletPassives`; all9 have separate private
`requiem_amulet_{heartfire,heartheal,heartrime,heartthrum,gaenor,salandas,arobar,frost,usheeja}_en`
CE/Self/duration0/cost0/charge0 links. Reuse current effects, RU/EN and owners.
Gaenor/Salandas authenticate Tribunal; the other seven authenticate Morrowind.
Preserve IDs, source/shared ENCHs, models, prices, capacities, flags, distribution
and dialogue rewards. Frost/Usheeja share original `freezing touch_enu` but use
separate new links. Salandas's actual displayed name is Suldreni's Amulet.

Heartfire's armor-free AR rejects every equipped armor piece, including zero-AR
pieces and shields, but permits clothing. Heartheal's ordinary Shield15 remains
with armor/shields equipped; both use current AR/AP/caps. Heartheal's existing
flat Hand-to-Hand contribution stays outside the percentage reference component;
both Health/Fatigue damage follow their current rules. All-melee covers nine
physical weapon types and unarmed; Salandas covers three blunt families only.
Weapon/block cost saving does not reduce sprint or unarmed costs. Arobar affects
Fire-spell Health damage, not Magicka/Fatigue damage, other elements or costs.
Resistance, absorption, maximum-resource and cost effects keep their common
caps/weaknesses/ownership. Gaenor changes prices and existing expertise/precision
checks, not raw skills, perks, lock difficulty or sweet spot.

Heartrime extends the existing LOAD summon-duration slot enumeration to amulets.
Aryon15+Woe25+Heartrime25+matching typed belt25 yields90%, x1.90; legal totals
are0/15/25/40/50/65/75/90. Same-slot alternatives cannot combine. Existing live
owner, previews, status markers and saved lifetimes share these values; no
Bound/Command or scroll-skill/cost/cap/stat change.
[Duration contract](CONJURATION.md#worn-summon-lifetimes-with-heartrime--2026-10-21).

Authentic pre-enrollment raw and real pure-migrated source learning: four Hearts
deny `unique-or-quest-id`; Gaenor/Salandas deny `removed-effect`. Arobar previously
taught `fire_damage`, and Frost/Usheeja taught `frost_damage`, in both phases.
Replacing these three attack payloads with the approved worn bonuses intentionally
ends those permissions. All9 replacements are nonlearnable; do not add hidden
attack effects or new archetypes to retain unrelated teaching. Earlier Shield
learning and all earlier21 profiles (including Necromancer) remain unchanged.

Native scope113 sources/103 private assignments plus10 removals; each addon gains
only9 CLOTs/header+9, with every earlier byte/order (including Necromancer), all
official master hashes and370 weapon links retained. Metadata848→850: seven
existing reviews plus two DLC additions, other841 entries/prior order/raw flags
preserved; new DLC classification stays unknown. CSV keeps all13 raw columns and
other72 rows. No grant, dependency edit, registration, save schema or old-save
migration. Current CE/resource/summon owners retain current-save persistence.
Full restart required. [Native checks](../KNOWN_ISSUES.md#third-amulet-batch--native-validation-2026-10-21).

## Necromancer amulet: unconditional regeneration tradeoff — 2026-10-21

DECIDED / IMPLEMENTED; actual owner/content/learning models, source/native data
and syntax checks TESTED; native gameplay UNTESTED. The user replaces the
Necromancer Amulet proposal with four unconditional worn effects. Initial values
are TEST / NOT FINAL:

| Record ID | Constant effect while worn |
|---|---|
| `necromancers_amulet_uniq` | Conjuration spell cost -25%; Magicka regeneration +50%; Health regeneration -50%; Fatigue regeneration -50% |

There are no resource-130 conditions. Magicka uses the existing additive bonus
to base regeneration, preserving Willpower and combat/rest rules. Each negative
regeneration effect multiplies the entire matching percentage regeneration rate
by `max(0, 1 - penaltyPercent / 100)`, after positive bonuses, mutations and the
existing Fatigue rest multiplier. Health without a positive regeneration source
remains at zero; no damage results. Direct Health restoration and flat Restore
Fatigue effects remain separate. Existing Character Sheet final rates reflect
the penalties. [Regeneration contract](ATTRIBUTES.md#worn-regeneration-penalties--2026-10-21).

Append one central `enchantingMvp.amuletPassives` profile and two nonharmful pure
effect definitions, with positive carrier magnitudes and RU/EN descriptions.
Extend existing Health/Fatigue owners and `pure_bonuses`; no parallel controller
or native attribute drain. The private `requiem_amulet_necromancer_en` is
CE/Self/duration0/cost0/charge0; former maximum-resource, attribute, absorption
and restoration effects are absent. Original MW source ID, shared ENCH, fields,
models, price, flags and quest/dialogue identity are preserved. Authentic raw and
pure-migrated source learning both deny `removed-effect`; the replacement remains
nonlearnable, without teaching loss or new crafting permissions.

Current review: 21 profiles plus Sanguine3, or 24 IMPLEMENTED / 57 UNREVIEWED of81.
Only this item from the third-ten proposal is implemented; the other nine remain
unreviewed. Manual metadata stays848 rows, changing one entry only; the CSV keeps
all13 source columns and other80 rows. Native scope104 sources/94 private
assignments plus10 removals. All3 addons gain one CLOT/header+1; every earlier
record/order and all official master hashes are unchanged. First20 profiles,
Shield learning and existing370 weapon links remain intact.

No starter grant, dependency edit, script registration, save schema or old-save
migration. Current-save persistence stays with existing CE/stat/KO owners; full
restart required. [Native checks](../KNOWN_ISSUES.md#necromancer-amulet--native-validation-2026-10-21).

## Second ten worn amulets — 2026-10-21

DECIDED / IMPLEMENTED; authentic source-learning audit, expanded 20-profile amulet
model, six prior consumer models, six native apparel suites, metadata/source and
syntax checks TESTED; native gameplay UNTESTED. The user approves these ten
permanent worn effects. Current amulet review: 23 IMPLEMENTED (20 profiles plus
three earlier Sanguine amulets), 58 UNREVIEWED of 81 official records. Earlier
batch counts below describe preceding stages; OAAB/TD remain excluded.

| Record ID | Constant effect while worn |
|---|---|
| `zenithar_whispers` | Speech checks +10 |
| `amulet of verbosity` | Speech checks +10 |
| `maran amulet` | Speech checks +5; Restoration, Mysticism and Conjuration spell costs -5% each |
| `linus_iulus_maran amulet` | Same four bonuses as Maran Amulet |
| `amulet_unity_uniq` | Maximum Magicka +50; global spell cost -5% |
| `heart_of_fire` | Magic Resistance 10%; Fire Resistance 20% |
| `teeth` | Impact Resistance +25% |
| `bm_amulspd1` | Movement speed +10%; jump height +25%; Fatigue regeneration +25% |
| `bm_amulstr1` | Physical melee damage +15%; Impact Resistance +20% |
| `helseth's collar` | Pickpocket Expertise +5; Lockpicking Precision +10%; movement speed +5% |

Append only central `enchantingMvp.amuletPassives`, using the existing LOAD,
pure-bonus/stat, cost and learning/provenance owners. All 20 profiles have
separate private CE/Self/duration0/cost0/charge0 ENCHs, including the two Maran
records with identical effects. Verbosity and Helseth authenticate from Tribunal;
both hunter amulets from Bloodmoon, with no base-master fallback. Source IDs,
body parts, models, values, capacities, flags, distribution and dialogue rewards
are retained. No new localization or effect identity is needed; existing RU/EN
effect descriptions remain authoritative.

Speech changes only dialogue checks, not raw skills or perk requirements.
Maran school reductions apply only to the matching three schools; Unity applies
globally, combined with other sources under the common 80% cost cap. MR/fire
follow existing resistance/weakness/cap accounting. Impact Resistance uses the
current deterministic stagger/knockdown model and common 75% cap. `teeth` replaces
its native Paralysis Resistance with this physical control resistance; poison
paralysis continues to use Poison Resistance under its existing threshold rule.
Melee damage includes all nine physical melee types and unarmed, without ranged
or spell damage. Movement and Fatigue regeneration retain their additive owners;
jump25 means height +25%, using the same native adapter as existing Sanguine
footwear, and does not consume a prepared Jump charge. Pickpocket Expertise
reduces only the extra requirement from victim level, preserving base item/perk
gates. Lockpicking Precision reduces tool wear, not lock difficulty or sweet spot.

Actual `disenchantPlan` on native originals and real pure migration denies all
new ten. Zenithar/Teeth: unsupported-effect; Verbosity/Maran/Linus: removed-effect
raw, unique-effect after Speech migration; Unity/Heart/hunter pair/Helseth:
removed-effect in both phases. All remain nonlearnable (`amulet-passive`), with
no teaching loss. New maximum Magicka/movement do not open learning permissions.
The first batch's Shield teaching and all earlier profiles remain unchanged.

Native builder --check and six apparel suites pass: each addon gains only ten
new CLOTs/header +10, retaining every earlier record byte/order and all three
official master hashes. Current scope: 103 sources, ten removals/93 private
assignments, including 20 amulets; 370 weapon links retained. Source review CSV
keeps all 13 raw columns and 71 out-of-scope rows; six existing manual reviews plus
four new DLC reviews bring metadata to 848 rows, keeping the previous 844-row
order and 838 out-of-scope rows. Preserve prior classifications; new DLC
classifications are unknown, without inferring artifacts from value or native
persistence flags. Historical catalogs and other audits remain.

No controller, script registration, starter grant, dependency edit, save schema
or old-save migration. Current CE/save owners remain responsible for persistence;
full restart required. [Native checks](../KNOWN_ISSUES.md#second-ten-amulets--native-validation-2026-10-21).

## First ten worn amulets — 2026-10-20

DECIDED / IMPLEMENTED; source-learning audit, new amulet consumer model, seven
prior worn/absorption models, six native apparel suites and Lua syntax TESTED;
native gameplay UNTESTED. The user approves the following ten
permanent worn replacements. This expands the earlier jewelry exclusion; OAAB/
TD remain excluded. Source census: 81 enchanted CLOT Amulet9 records, 74 from
Morrowind, four Tribunal and three Bloodmoon. Three Sanguine amulets were already
implemented; this batch brings the total to 13 implemented / 68 unreviewed.
Displayed names do not define the slot: `thong` (Zainab's belt) is Amulet9, and
the two distinct `amulet of shades` / `amulet of shadows` share a Russian name.

| Record ID | Constant effect while worn | Private ENCH |
|---|---|---|
| `amulet of health` | Maximum Health +25 | `requiem_amulet_health_en` |
| `amulet of stamina` | Maximum Fatigue +25 | `requiem_amulet_stamina_en` |
| `amulet of rest` | Fatigue regeneration +25% | `requiem_amulet_rest_en` |
| `amulet of shield` | Armor Rating +10 | `requiem_amulet_shield_en` |
| `amulet of spell absorption` | Pooled Spell Absorption +10 percentage points | `requiem_amulet_absorption_en` |
| `amulet of mighty blows` | Physical melee damage +10% | `requiem_amulet_mighty_en` |
| `amulet of balyna's antidote` | Poison Resistance 25% | `requiem_amulet_antidote_en` |
| `amulet of balyna's soothing bal` | Restore 0.05% of current maximum Health/s | `requiem_amulet_balyna_en` |
| `balm amulet` | Restore 0.05% of current maximum Health/s | `requiem_amulet_balm_en` |
| `amulet of slowfalling` | Fall damage reduction 50% | `requiem_amulet_slowfall_en` |

Central `enchantingMvp.amuletPassives` extends the same worn LOAD helper and
per-record learning/provenance owner. All ten are CE/Self/duration0/cost0/charge0;
all ten original sources are Morrowind Amulet9. Reuse existing pure effects and
RU/EN descriptions. No attribute/skill mutation or new controller. Maximum
resources use existing caps/ownership; Fatigue regeneration25 adds to the base
regeneration bonus, not 25 Fatigue/s. Health regeneration magnitude25 maps to
0.05% maximum Health/s through the current owner, equally in/out of combat.
Melee bonus covers all nine physical melee weapon types and unarmed, preserving
the current damage rules. Shield adds ordinary AR with existing AP/DR rules;
Spell Absorption adds to the shared pool under its 80% cap. Poison/fall reduction
use their existing owners/caps. Slowfall amulet reduces landing damage without
adding native SlowFall or changing descent speed.

Actual `disenchantPlan` on authentic raw and migrated original effects allows
only `amulet of shield`, teaching existing `shield`. Keep that permission with
exact reviewed constant payload validation (`reviewed-amulet-passive`). Mighty
Blows was denied as removed-effect; the other eight as unsupported-effect.
All nine remain nonlearnable (`amulet-passive`); no existing teaching is lost and
new Health/Fatigue/regeneration effects do not grant new learning permissions.
No archetype or item-creation eligibility change.

Private native links preserve shared source ENCHs, original IDs, models, names,
prices, capacities, placement and dialogue rewards, including absorption,
Mighty Blows and Slowfall. Both balms keep separate private ENCHs with identical
effects. Six native suites and builder --check pass: all three addons gain only
ten CLOTs and header count +10; earlier record bytes/order and all official
masters remain unchanged. Current builder scope is 93 sources: ten removals and
83 private assignments. Existing 370 weapon links stay intact.

No starter grant, script registration, external dependency edit, save schema or
old-save migration. Existing native CE/current-save owners handle persistence.
Full restart required. Source facts and current review status are separated in
the [81-record audit](../data/morrowind_enchanted_items/amulet_review_20261020.csv).
All 13 source columns were independently rechecked against the three official
masters, including original ENAM capitalization. Manual metadata keeps 844 rows,
updating only these ten existing entries; the other 834 entries and all raw
artifact/quest/special classifications/order are preserved. Seven unreviewed DLC
records are added only to the CSV, not the runtime policy. Historical catalogs
and earlier apparel/robe audits remain unchanged.
[Native checklist](../KNOWN_ISSUES.md#first-ten-amulets--native-validation-2026-10-20).

## Final robes: all29 official records implemented — 2026-10-20

DECIDED / IMPLEMENTED; scoped content/learning/resource/cost/summon/native/source/
metadata models and syntax TESTED; native gameplay UNTESTED. This completes the
official robe review:24 Morrowind,3 Tribunal and2 Bloodmoon records,28 names.
Earlier incomplete counts below describe preceding batches of the same day.
The user replaces the proposed Mysticism-cost reduction on the four Mirror
robes with a small maximum-Magicka bonus. Their own resistance stays20%.

| Record ID | Constant effect while worn |
|---|---|
| `flamemirror robe` | Maximum Magicka25, Fire Resistance20% |
| `frostmirror robe` | Maximum Magicka25, Frost Resistance20% |
| `shockmirror robe` | Maximum Magicka25, Shock Resistance20% |
| `poisonmirror robe` | Maximum Magicka25, Poison Resistance20% |
| `exquisite_robe_drake's pride` | Maximum Magicka50, Fire Resistance25%, Mysticism spell cost -15% |
| `mantle of woe` | Maximum Magicka150, Conjuration spell cost -20%, creature-summon lifetime +25%, native Sun Damage1 |
| `bm_nordic01_robe_whitewalk` | Illusion spell cost -20%, Frost Resistance40%, Fire Weakness25% |
| `robe_lich_unique` / `robe_lich_unique_x` | Maximum Magicka200, Magicka regeneration50%, Magic Weakness25% |

All9 use central `enchantingMvp.robePassives`, existing worn/stat owners and
private CE/Self/duration0/cost0/charge0 ENCH links. Both Lich records share one
identical private ENCH; the museum copy retains exact `MuseumRobeLich` script.
No native Reflect, active-use effect, Muffle, new learnable archetype or item
grant. Existing four-body-slot robe exclusion and earlier20 profiles remain.
Resource/regeneration/cost/resistance/weakness effects retain their common
owners and caps. Sun Damage1 is the native base magnitude with engine sunlight
scaling, not unconditional1 Health/s. OpenMW's
[Sun Damage implementation](https://github.com/OpenMW/openmw/blob/master/apps/openmw/mwmechanics/spelleffects.cpp)
checks exterior/quasi-exterior and sun visibility/height; native day/night,
interior and weather behavior in the installed build remains UNTESTED.

Woe's generic25 adds to Aryon15 and the matching typed belt25: up to65%, x1.65.
Extend the existing LOAD enumeration to robe slots: legal sums are
0/15/25/40/50/65; alternatives in one slot cannot stack. A shared status-key
rounding tolerance fixes148.5 seconds resolving to148 or149 solely from floating
point multiplication order. Both LOAD and runtime now choose149. Existing
summon state snapshots lifetime; gear removal/current load never multiplies it
again. Bound gear, Command, virtual scroll skill25, costs, limits and creature
stats remain unchanged. [Duration contract](CONJURATION.md#worn-summon-lifetimes-with-woe--2026-10-20).

Actual native/migrated source learning audit: Mirror4, Drake and Woe already
denied; base Lich denied as unique and museum copy as script-sensitive.
Whitewalker previously taught `frost_damage`. Removing its old attack payload
intentionally ends that permission; the new worn defensive effects do not teach
anything. All final9 deny learning; earlier Hortator permission is retained.
The corrected Weeping source fixture uses native18 Drain Health, previously
denied as unsupported, not Damage Health/removed-effect. No gameplay change
arises from that fixture correction.

Native builder scope is83 apparel sources:10 removals/73 private assignments,
including29 robes/28 private robe ENCHs. All3 addons gain exactly9 CLOTs and a
matching header count; all earlier records/order stay byte-identical. Correct
official master, IDs, source ENCHs, fields and scripts are preserved; all3 master
hashes unchanged. Independent tests cover the complete official29-robe census.
Manual review metadata now has844 rows:5 scoped existing updates/4 new DLC rows;
prior flags/order retained, new DLC specialUnique=true and artifact unknown.
The robe CSV is29 IMPLEMENTED, with its13 source fields/order preserved.
Historical catalogs and84-row nonrobe audit are unchanged.

Expanded29-profile content/learning/consumer model,6 summon models,4 cost/belt/
equipment/derived-effect regressions and5 native apparel suites pass, alongside
syntax and builder --check. No native playtest is inferred. No new registration,
save schema, old-save migration, third-party edits or starter grant. Full restart
required. [Pending checks](../KNOWN_ISSUES.md#final-robes--native-validation-2026-10-20).

## Caster-focused robe enchantments — 2026-10-20

DECIDED / IMPLEMENTED for the second10 profiles; scoped content/cost/resource/
learning/native/source/metadata models and syntax checks TESTED;
native gameplay UNTESTED.
The user wants robes to provide mainly magical/casting
bonuses. Prefer maximum Magicka, regeneration, global/own-school spell-cost
reduction and magical utility/protection. Ordinary Health, carry weight,
physical AR, movement and physical-control bonuses should not be the default
identity of the next robe batch. Keep worn permanent effects as the default.
The implemented four-body-slot exclusion and first10 approved robe profiles
remain in place. The user accepted this batch with movement-noise reduction
reserved for footwear. Elanande instead receives Magicka regeneration25%.

The second10 below are IMPLEMENTED, replacing the earlier conversational
Health/carry/armor table. All20 reviewed robe records now use central
`enchantingMvp.robePassives` and the existing worn LOAD/stat owners.

| Record ID | Constant effect while worn |
|---|---|
| `veloth's robe` | Restoration spell cost -10%, Magicka regeneration25% |
| `robe of st roris` | Restoration spell cost -20%, Magicka regeneration50% |
| `extravagant_robe_01_red` | Alteration and Mysticism spell costs -10% each |
| `robe of burdens` | Alteration spell cost -15% |
| `robe of trials` | Maximum Magicka25, Magicka regeneration25% |
| `weeping robe` | Destruction spell cost -15%, Magicka regeneration25% |
| `adusamsi's_robe` | Illusion spell cost -20%, maximum Magicka25 |
| `robe_of_erur_dan` | Maximum Magicka50, global spell cost -5% |
| `extravagant_robe_02_elanande` | Illusion spell cost -15%, Magicka regeneration25% |
| `hort_ledd_robe_unique` | Conjuration spell cost -15%, Magic Resistance10% |

These use existing stat/effect owners. Percent regeneration adds to the current
external bonus to base regeneration; school/global cost reductions retain the
common80% cap. Native MR retains the common90% cap. No new spell-skill,
attribute, controller, native Reflect, active-use clothing, new archetype or
dependency modification. Item Muffle is reserved for footwear (shoes/boots);
existing spell/racial/perk sources retain their own rules. Current authored
equipment uses it only on Sanguine Stalking shoes; no robe receives it.

All second10 use private `requiem_robe_*_en`, CE/Self/duration0/cost0/charge0.
Native builder authenticates19 robe sources from Morrowind and Elanande from
Tribunal with no base-master fallback. Source IDs, fields/models/quests/scripts,
shared originals (Veloth's many other users, Ring of Wounds and Medusa's Gaze)
and first10 profiles are preserved. Each of3 addons gains exactly10 CLOTs,
header+10; prior records/order are byte-identical and3 official masters retain
their hashes. Total native apparel scope74 sources/64 private assignments.

Actual pre-enrollment `disenchantPlan` audit, both native and migrated, finds
all new10 already denied. Hort-Ledd is an artifact in the canonical equipment
DB, so its recognized Shield never authorized learning. Others are unsupported
or removed original effects. Keep all10 nonlearnable: new Magicka/regeneration
payloads do not grant learning. The earlier Hortator maximum-Magicka permission
remains. Manual review updates9 existing rows and adds Elanande, retaining all
839 prior rows and their relative order (840 total). Only verified
Hort-Ledd artifact classification changes from unknown to true. The29-row robe
CSV retains source evidence and first10 rows:20 IMPLEMENTED /9 UNREVIEWED.
Historical catalogs and84-row nonrobe audit remain unchanged.

Expanded20-profile actual LOAD/cost/resource/regen/learning model passes with
four existing Sanguine-cost/glove/belt/robe-equipment regressions. Config/test
Lua syntax, native builder --check, all5 robe/belt/glove/shoe/removal native
suites and changed Python syntax pass. No native gameplay status is inferred.

No starter grant, script registration, save schema, old-save migration or new
equipment rule. Full restart required.
[Native checks](../KNOWN_ISSUES.md#second-ten-caster-robes--native-validation-2026-10-20).

## Cloth headwear

2026-12-05 · DECIDED / IMPLEMENTED. The Ashlands road headwrap is the first
item in the Headwear / Головной убор clothing category. Personal and exchange
inventories read the same authored subtype registry as dresses. The headwrap
uses a zero-rated native Helmet and the Hair body part. It replaces another
helmet in either equip order and leaves both glove slots free. Requiem treats
the fabric as unarmored for combat, Evasion, Mage Armor, armor weight and
casting costs. Enchantments follow head-slot compatibility, and a crafted
copy retains Headwear through its registered origin. Weight 2, value 4 and
native enchantment points 20 carry over from the original item. The same
Hair mesh supplies both native sex references. Native record and Lua
classification checks passed. In-game fitting after the slot change is pending.

## Dresses — 2026-11-28

DECIDED / IMPLEMENTED. The two Ahemmusa dresses and the Telvanni ceremonial gown share the Dress / Платье
subtype in Requiem's personal and exchange inventories. Their native skirt
attachment preserves the cut on stock Robert. For every item classified as Dress, putting it on replaces a
shirt, pants, skirt, or robe. Choosing any of those garments afterwards takes
the dress off. Displaced items stay in the inventory. A dress is ordinary
clothing, compatible with armor and accessories. Its native enchantment
capacity is zero and Requiem rejects it for personal and artisan enchanting.
The inventory detail card uses the standard clothing fields.

TESTED on a female Dunmer player in OpenMW 0.51 with the active content list.
Fifteen equips covered dress-to-dress, switching to and from ordinary clothing
and robes, plus preservation of the belt, armor and inventory items. The
inventory returned the localized Dress subtype for both IDs, and the common
enchanting eligibility check rejected each. PLAYER/NPC model tests also cover
loading during a pending replacement. [Dress and skirt in the game inventory](../assets/character_visuals/ahemmusa_moranar_robert/dress_inventory_ru.png).

2026-12-02 · DECIDED / IMPLEMENTED / TESTED. Ordinary skirts and pants also
replace each other on PLAYER and NPC. The last choice wins in either direction.
Both allow a shirt or tunic. The shared equipment owner resolves these slots
in the same deferred equipment write as dresses and armor. An initially
ambiguous simultaneous assignment favors the skirt. The player inventory
passed 20 equip steps in OpenMW 0.51, including base-game clothing, both
camp skirts, work pants, the Mabrigash tunic and both dresses. The deferred
PLAYER/NPC tests cover a pending replacement across save/load.

2026-12-05 · DECIDED / IMPLEMENTED. Wide trousers occupy the native Skirt slot and retain the Pants label in Requiem inventories. The first two are the Coastal road trousers and Ashlands travel trousers. Register future wide pairs as Pants in the authored clothing categories and rebuild the clothing records. Existing skirt/pants and dress replacement rules apply. Armor layering is deferred. [Fitted examples](../assets/character_visuals/mabrigash_tunic/wide_trousers_fit.jpg).

## Robes replace cuirass, pauldrons and greaves — 2026-10-20

DECIDED / IMPLEMENTED / focused equipment/Bound/save/tooltip/consumer models,
syntax and script-registration checks TESTED; native gameplay UNTESTED.
Every actual `Clothing.TYPE.Robe` replaces Cuirass, LeftPauldron,
RightPauldron and Greaves on PLAYER and NPC. This category rule includes plain,
found enchanted, player-created and external-mod robes without editing their
records. It supersedes unrestricted layering from the earlier robe pass; its
effect magnitudes were unchanged by the equipment rule itself. The second-ten
caster batch is implemented separately above.
Helmet, boots, gauntlets/gloves, shield, weapons/ammunition, belt
and jewelry retain their existing rules. The later
[shield/two-handed replacement](#shield-and-two-handed-weapon-replacement--2026-11-05)
supersedes the former player-only shield prerequisite. No armor rating is added
by wearing a plain robe; unequipped items stay in inventory.

2026-12-04 · DECIDED / IMPLEMENTED. The same robe rule now also removes a
shirt, pants and a skirt, including a Dress in the native Skirt slot. Equipping
any of these after the robe takes the robe off. The compatibility owner
resolves clothing and armor together, leaving displaced pieces in inventory.
TESTED in PLAYER/NPC Lua models, including rapid swaps and current save/load.
Native gameplay for this extension is UNTESTED.

Extend the existing `equipment_compatibility.lua` owner to PLAYER,NPC, with
shared native clothing/slot predicates in `equipment_compatibility_rules.lua`.
Robe and clothing swaps are silent in both equip orders. Slot information is
available in the robe tooltip. Actor startup
TESTED in OpenMW 0.51 with Arrille's equipment interface available after load.
Newly equipped robe removes the four armor pieces; newly equipped armor in any
of those slots removes the robe. Track actual instance IDs, not record IDs.
Initial/otherwise ambiguous simultaneous conflict prefers the robe. Removing
the robe never automatically restores displaced armor. NPC also receives the
later shared shield replacement, while Daedric curse/UI remain player-only.

Reconcile actual equipment for inventory, quick-key, script and NPC paths.
The installed OpenMW0.51 revision `f4bec41444` calls local `onUpdate` with dt0
while paused and applies queued actions during synchronized updates, so inventory
reconciliation does not wait for unpause or need another frame handler.
OpenMW's local `Actor.setEquipment` queues a full equipment map; native CLOT
body-part coverage cannot reserve extra equipment slots. Compose robe/shield
removals into one fresh map. Observe actual confirmation, coalesce repeated
requests with central0.10s retry, preserve newer choices and supersede an older
queued map if the player manually cancels its robe/armor choice. Current-save
pending winner is saved as a string; observed objects/maps reset on load.
No separate item whitelist, controller, third-party patch or old-save migration.

2026-10-31 Favorites integration — IMPLEMENTED; scoped owner/catalog/curse/Bound
models TESTED / PASS; native acceptance UNTESTED. The same owner exposes
`RequiemEquipmentCompatibility.requestEquip(item)` and `requestUnequip(item)`.
Equip validates the current inventory and sends public UseItem without forcing
it, then defers full-map reconciliation through two native update phases. Global
events/UI callbacks/local updates precede synchronized native application; a
fresh request renews this scheduling barrier. This avoids a mixed equip/unequip
write dropping newly worn gear. Failed/handled ItemUsage cannot leave a lock,
and existing curse processing continues. This is engine scheduling, not a balance
timer. For self-local exact-instance removal, queue until the next reconciliation,
then compose all removals with existing robe/shield cleanup in one current map.
Unrelated slots/copies survive. Explicit requests are consumed after a successful
queued write, not reapplied against a later re-equip by another owner; transient
requests are cleared on load/inactive and do not alter the save format. Equip
retains native restrictions; Bound equipment lifecycle and
Daedric curses retain their owners. [Favorites contract](UI.md#favorites-window-prototype--2026-10-28).

Bound Armor explicitly removes a robe in its existing full-set equip write.
If a robe replaces Bound Armor, existing loss-of-piece cleanup ends the whole
bound set; restoration skips the four occupied-by-robe positions, even when
native `hasEquipped` lags. Other bound pieces retain their restoration rules.
Expiry does not re-equip a displaced robe. Bound Shield is unchanged.
[Conjuration](CONJURATION.md#bound-armor-and-robe-exclusion--2026-10-20).

Inventory Extender's existing Requiem tooltip modifier adds a RU/EN robe-only
description of the four excluded slots. Central config is
`combat.equipmentCompatibility.robeReplacesArmor`, `robeArmorSlots` and
`reconcileRetrySeconds`. No enchantment balance, content/addon rebuild or new
grant is part of this change. Existing official source inventories contain59
NPC records with robe plus potentially conflicting armor; that is inventory
evidence, not confirmed equipment. Their native appearance/defense/AI behavior
needs manual checking under the new common rule.
[Pending checks](../KNOWN_ISSUES.md#robe-body-slot-exclusion--native-validation-2026-10-20).

## First ten worn robes — 2026-10-20

DECIDED / IMPLEMENTED / scoped Lua/native/source/metadata checks TESTED;
native gameplay UNTESTED. The user
expands the earlier apparel scope to robes, still excluding OAAB/TD. Read-only
audit of all3 official masters finds29 enchanted robe records:24 Morrowind,
3 Tribunal and2 Bloodmoon, representing28 names plus the museum Lich duplicate.
Implement only the following10 Morrowind records; the other19 are unchanged.

| Record ID | Constant effect while worn |
|---|---|
| `flameguard robe` | Fire Resistance30% |
| `frostguard robe` | Frost Resistance30% |
| `shockguard robe` | Shock Resistance30% |
| `poisonguard robe` | Poison Resistance30% |
| `magickguard robe` | Magic Resistance15% |
| `flameeater robe` | Fire Resistance20%, pooled Spell Absorption10 percentage points |
| `frosteater robe` | Frost Resistance20%, pooled Spell Absorption10 percentage points |
| `shockeater robe` | Shock Resistance20%, pooled Spell Absorption10 percentage points |
| `poisoneater robe` | Poison Resistance20%, pooled Spell Absorption10 percentage points |
| `hortatorrobe` | Maximum Magicka50, Magicka Regeneration25% |

Central `enchantingMvp.robePassives` extends the existing worn LOAD helper and
native equipment builder, authenticating native Robe4/source ENCH. All10 are
ConstantEffect/Self/duration0/cost0/charge0, using private `requiem_robe_*_en`
links. Preserve IDs, physical/model/script/quest data and shared source ENCH,
especially `magickguard_en` on Magebane. Existing RU/EN effect definitions and
native item names are reused, with explicit English names for new EN overrides.

Resistance follows the current aggregate caps. Absorption is the existing pooled
chance to absorb a whole spell of any school, with resource return through the
existing native/owned paths and common80% cap; do not add an elemental-only
resolver or second roll. Regeneration25 adds to the existing external percentage
bonus to base regeneration, retaining Willpower/combat/rest/perk rules. Maximum
Magicka uses the existing pure resource owner. No new unarmored-only restriction.

Actual `disenchantPlan` audit before enrollment, for native and migrated source
payloads, finds all9 Guards/Eaters already unsupported. They remain nonlearnable;
no resistance/absorption archetype is introduced. Hortator already teaches
`fortify_magicka` and retains that existing permission with authenticated full
two-effect CE payload and explicit `teaches='fortify_magicka'`. Regeneration25
is not a newly taught archetype; source tampering, foreign copies and unregistered
generated identities cannot gain its policy. Creation eligibility is unchanged.

Focused content/learning/resource/regen/absorption model and5 existing worn/
Mysticism/absorption regressions pass, with changed Lua/Python syntax checks.
Robe/belt/glove/shoe/removal native suites and builder `--check` pass. All3
addons gain exactly10 CLOTs/header+10; every prior record stays byte-identical
and in the same order. Official masters remain unchanged. Native scope64
sources/54 private links includes all earlier reviewed apparel. Review JSON
changes exactly10 existing rows, retaining all839 rows/order;9 unknown protection
classifications remain, while Hortator retains the reviewed ordinary learning
classification. Separate29-row CSV preserves source facts:10 implemented and
19 unreviewed. Historical catalogs and84-row nonrobe audit remain unchanged.

No native Reflect, new effect/locale definition, controller, starter grant,
world placement, script registration, dependency edit, save schema or old-save
migration. Current native equipment/effect save/load stays with existing owners.
Full restart is required for the addon/LOAD changes.
[Source and review evidence](../data/morrowind_enchanted_items/robe_review_20261020.csv).
[Native checks](../KNOWN_ISSUES.md#first-ten-worn-robes--native-validation-2026-10-20).

## Final nine belts: all51 records implemented — 2026-10-20

DECIDED / IMPLEMENTED / focused content/stat/learning/native/typed-summon models,
source/config/runtime syntax and actual3-addon byte checks TESTED; native equip/
UI/combat/quest/save gameplay UNTESTED. Append9 approved records to existing
`enchantingMvp.beltPassives`, now41 ordinary/special profiles plus10 separate
Sanguine profiles. All51 official enchanted belt records are implemented; none
remain pending in this category. No OAAB/TD or new world placements.

| Record ID | Constant effect while worn |
|---|---|
| `belt of free action` | Impact Resistance30 percentage points |
| `belt of jack of trades` | Lockpicking precision10%, Speech checks5, Barter5% |
| `belt of northern knuck knuck` | Hand-to-Hand flat damage5 |
| `bone guard belt` | Undead summon lifetime+25% |
| `founder's belt` | Max Health25, Max Fatigue25, Poison Resistance20 |
| `linus_iulus_stendarran_belt` | Blunt physical damage10%; AR10 only without armor/shield |
| `scamp slinker belt` | Daedra summon lifetime+25%, including atronachs |
| `seizing` | Carry weight50 |
| `stendarran belt` | Same Blunt10% / unarmored AR10 as Linus version |

All use existing worn ConstantEffect/Self/duration0/cost0/charge0 LOAD owner.
Reuse existing Impact/common75% cap, social/picklock, Hand-to-Hand Health/Fatigue
flat, resource/poison/carry, typed Blunt weapon family and strict no-ARMO/no-shield
AR predicate. Matching Stendarran effects apply to physical blunt types3/4/5
only; clothes/magical armor are allowed for unarmored AR, any actual armor or
shield disables it. No native skills/attributes, spell damage, native Reflect,
new active summon/telekinesis channel or new probability is introduced.

Two new preferred RU/EN pure keys (`undeadSummonDuration`, `daedraSummonDuration`)
extend the existing Conjuration owner/helper/status calculation. Only creature
summons with the matching existing catalog tag qualify. Add worn item percentage
points before one multiplier: generic Aryon15 + matching belt25 =40%, x1.40,
not x1.4375; mismatched typed bonuses are excluded. Existing perk/Empowered
multipliers and final rounding retain their order. LOAD enumerates authored
bonuses by clothing slot (one belt choice at a time), registering0/15/25/40%
status durations for every relevant rank/perk/skill/scroll combination. Ordinary,
Quick, Empowered, scroll virtual25 and item routes use the same live preview/
creation result. Lifetime snapshots persist after unequip/current load without
reapplication; Bound gear, Command, caps/variants/stats/costs are unchanged.
[Conjuration contract](CONJURATION.md#typed-worn-summon-lifetimes--2026-10-20).

Each source receives its own authenticated private `requiem_belt_*_en` through
the existing native builder. All3 addons gain9 CLOT overrides; every prior native
record/order is byte-identical, header+9. Preserve IDs/models/CTDT/value/capacity/
flags/scripts and quest references; translate only new EN FNAMs. Original shared
ENCHs/rings/amulets and two Stendarran source forms retain their original users.
Linus uses the short private ID `requiem_belt_linus_en` (<32 characters).

Actual native/migrated source-policy audit confirms all8 non-Knuck sources were
already denied. Knuck previously taught Damage Stamina; approved replacement
removes that payload in favor of flat Hand-to-Hand5, which has no learnable
archetype. It therefore no longer teaches `damage_stamina`. Do not invent a
hidden effect or teach an absent payload; its shared original ring/source ENCH
retains the old effect. All9 new profiles are nonlearnable; the earlier12 approved
ordinary sources keep learning, all29 other ordinary profiles deny. No new
archetype or belt-creation permission. Exact9 metadata/CSV changes retain raw
source evidence/flags/order. Current84 rows:10 removals/72 replacements/2 unchanged.
At that stage only Surefeet and unplaced Slippers of Doom remained unchanged in this apparel
review. No starter grant, script registration, dependency edit, save schema or
old-save migration. Full restart required.
[Native checks](../KNOWN_ISSUES.md#final-nine-belts--native-validation-2026-10-20).

## Third worn belt batch: ten names, twelve records — 2026-10-20

The remaining-nine list/counts below describe the earlier stage; the final-batch
section above now completes all51 belt records. Earlier effects are retained.

DECIDED / IMPLEMENTED / focused content/learning/health-regeneration/native models,
source/config/Python syntax and actual3-addon byte checks TESTED; native equipment/
UI/combat/quest/save gameplay UNTESTED. Append12 approved records to existing
`enchantingMvp.beltPassives` (32 ordinary profiles). Every effect is fixed worn
ConstantEffect, Self, duration0, cost/charge0, through the existing shared LOAD
helper and stat owners. No new effect, locale, delivery, gameplay formula or
runtime/save controller.

| Record ID | Constant effect while worn |
|---|---|
| `artifact_belt_of_heartfire`, `belt of heartfire`, `extravagant_belt_hf` | Max Health25, Max Fatigue25, Fire/Poison Resistance20 each |
| `belt of balyna's soothing balm` | Health regeneration0.05% max Health/s |
| `life belt` | Health regeneration0.10% max Health/s |
| `hearth belt` | Health regeneration0.15% max Health/s |
| `belt_goval` | Speech checks+10 |
| `peakstar_belt_unique` | Magic Resistance10 |
| `watcher's belt` | Ordinary AR5 |
| `father's belt` | Ordinary AR10 |
| `belt of the armor of god` | Ordinary AR20 and Magic Resistance10 |
| `malipu_ataman's_belt` | Health regeneration0.10% max Health/s; weapon/block Fatigue cost−10% |

The existing Health Regen owner uses central base0.20% max Health/s multiplied
by pure `healthRegeneration` magnitude/100. Therefore approved profile magnitudes
25/50/75 produce0.05/0.10/0.15%/s. Same rate in and out of combat, no natural
regen without a source, no resource-regeneration out-of-combat multiplier.
Current maximum Health, alive/range gates, tick cadence and native stat bounds
remain. Malipu uses magnitude50 plus existing staminaCostReduction10 for weapon
attacks and blocking, not sprint or unarmed expenditure. The existing physical,
MR/fire/poison, social/resource caps and equip/removal/save behavior remain.
Native Fire Shield/Sanctuary/attributes are removed only from these private
payloads; original shared ENCH records keep their owners and later common LOAD
conversions. All three Heartfire variants receive the same four explicit effects.

Each receives a private `requiem_belt_*_en` link in all3 own addons. The existing
native builder exports an optional exact `sourceFile`, restricted to official
master filenames, and authenticates each source only in its declared master.
`belt_goval` explicitly selects Tribunal.esm; it must never fall back to a same-ID
base record. Other reviewed sources retain the existing provided-master default.
Source type3/ENAM/deletion/duplicate guards stay. All prior addon records/order
remain byte-identical;12 new CLOTs preserve source physical/model/body/flag/script
fields and IDs, with private ENAM and new explicit EN names only; header+12.
No world placement or quest-reference changes. Heartfire's two unplaced base-
catalog aliases stay unplaced, and Temple/Peakstar/Malipu/Ralen identities stay.

A24-case native/migrated policy audit confirms only Armor of God already teaches
`shield` among these12; preserve it with authenticated two-effect CE payload.
Other11 remain denied (including existing artifact/unique guards), without new
archetypes or belt enchanting eligibility. Add missing Tribunal Ralen review
metadata with unknown artifact/quest/special flags; preserve all existing flags
and raw84-row source evidence. CSV now10 removals/63 replacements/11 unchanged;
42of51belts implemented (32 batch records plus10 Sanguine),9 remain:
`belt of free action`, `belt of jack of trades`, `belt of northern knuck knuck`,
`bone guard belt`, `founder's belt`, `linus_iulus_stendarran_belt`,
`scamp slinker belt`, `seizing`, `stendarran belt`.
No starter grant, script registration, dependency edit, save schema or old-save
migration. Full restart needed for new native links and LOAD profiles.
[Native checks](../KNOWN_ISSUES.md#third-worn-belt-batch--native-validation-2026-10-20).

## Second ten worn belts — 2026-10-20

Historical batch counts below are superseded by the third-batch cumulative
status above; all approved effects/policies remain.

DECIDED / IMPLEMENTED / focused content/learning/stat/native models, source
authentication, config syntax and actual3-addon byte checks TESTED; native equipment/UI/combat/quest/save gameplay UNTESTED.
Append10 approved profiles to existing `enchantingMvp.beltPassives` (20 profiles
now). All are fixed worn ConstantEffect, Self, duration0, cost/charge0. Reuse the
existing LOAD/pure/Combat/movement/guard/social/impact owners; no new effect
identity, locale string, controller, registration or gameplay formula.

| Record ID | Constant effect while worn |
|---|---|
| `belt of charisma` | Speech checks+5 |
| `belt of feet of notorgo` | Movement speed+5% |
| `belt of fortitude` | Impact Resistance+20 percentage points |
| `belt of iron will` | Magic Resistance+10% |
| `belt of nimbleness` | Weapon attack and block Fatigue cost−10% |
| `belt of wisdom` | Maximum Magicka+25 |
| `bugharz's belt` | All melee base physical damage+10% |
| `herder's belt` | Ordinary armor+5 |
| `khan belt` | Ordinary armor+20 |
| `hortatorbelt` | Maximum Magicka+50 (previous native constant20) |

Impact Resistance uses the existing common stagger/knockdown model and75% cap,
without adding recovery immunity. Nimbleness reuses the shared pure reduction
consumed by Combat weapon attacks and Guard; no sprint or Hand-to-Hand reduction.
All-melee follows the first-batch shared owner, including Short Blade and unarmed
base Health/Fatigue, preserving separate flat bonuses/ranged/magic rules.
Shield is ordinary AR under existing AP/DR rules, not a projectile Ward.
Movement/social/resources/MR compose through their existing owners and caps.

Create10 private `requiem_belt_*_en` links with the existing authenticated Belt3
builder. All original shared ENCH and other users (including the old Notorgo/
Iron Will effects and Peakstar's belt) stay intact. Each own addon gains10 CLOTs;
all prior native records/order are byte-identical, header count+10. New source
copies preserve IDs, CTDT/physics/value/capacity/models/body groups/flags/scripts;
only private ENAM and new explicit EN FNAMs differ. RU/base source names are kept,
including the two existing identical «Пояс железной воли» names. No rename or
world/quest change; Hortator remains the Hlaalu quest reward and Bugharz's two
fixed holders remain.

Actual pre-implementation native/migrated learning audit confirms only Herder,
Khan and Hortator already teach known archetypes (`shield`, `shield`,
`fortify_magicka`). Preserve those3 with exact private CE payload validation;
retain denial for the other7 previously unsupported attribute sources. Do not
silently promote Wisdom/Notorgo merely because their new pure effects match an
existing archetype. No new learnable effect or belt creation eligibility.
Update exactly10 review policies/CSV rows while preserving all raw source facts,
flags and unrelated records. Current84-row totals:10 removals/51 replacements/
23 unchanged;30of51belt records implemented (20 ordinary batch profiles plus10
Sanguine),21 remain. No OAAB/TD, starter grant, third-party edit, save schema or
old-save migration. Current CE save/load stays engine-owned; full restart needed.
[Native checks](../KNOWN_ISSUES.md#second-ten-worn-belts--native-validation-2026-10-20).

## First ten worn belts — 2026-10-20

This section records the first batch; cumulative completion counts are updated
by the second-batch section above. Its effects and learning policies are retained.

DECIDED / IMPLEMENTED / focused content/learning/resource/Combat/native models,
syntax and source/native-builder byte checks TESTED; native equipment/
UI/combat/learning/quest/save gameplay UNTESTED. The user approves the first10
belt replacements. All are worn ConstantEffect, Self, fixed magnitude, duration0,
cost/charge0. Values and exact authenticated Belt3 source facts live in central
`enchantingMvp.beltPassives`. No OAAB/TD or other belt effects are changed.

| Record ID | Constant effect while worn |
|---|---|
| `first barrier belt` | Ordinary armor+5 |
| `second barrier belt` | Ordinary armor+10 |
| `third barrier belt` | Ordinary armor+15 |
| `brawlers_belt` | Ordinary armor+5 |
| `hunter's belt` | Ordinary armor+10 |
| `champion belt` | Ordinary armor+15 |
| `feather belt` | Carry weight+20 |
| `blood belt` | Maximum Health+25 |
| `belt of vigor` | Maximum Fatigue+25 |
| `belt of orc's strength` | All melee base physical damage+10% |

Reuse the shared worn-passive LOAD helper, existing native Shield/ordinary AR
owner and pure resource/carry owners. Shield joins the normal AR/AP/DR layer,
with existing80% physical DR cap; it is not a projectile Ward. A new explicit
`allMeleeDamage` pure effect feeds the existing Combat damage reader for all9
melee weapon types, including Short Blade, plus the existing Hand-to-Hand
Health/Fatigue base calculation. It adds10 percentage points to the normalized
base; separate Strength/H2H flat bonuses remain. The older `meleeDamage` keeps
its Strength-weapon semantics and other existing sources are unchanged. Shared
real hit/preview/failed-contact reconstruction use the same owners. Ranged/G,
spell/enchantment payloads, shield charge and Werewolf damage are unchanged.
Preferred RU/EN name/description are registered through existing content.

Each belt receives a private `requiem_belt_*_en` via the existing native builder;
original ENCHs also belong to rings, amulets, shields, unreviewed belts and the
historically unenchanted Restoration Shirt. Never overwrite those shared source
records. Exact source CTDT/ENAM authentication and Belt3 enrollment produce10
new CLOT overrides in each own addon. All prior native records/order remain
byte-identical, header count+10; new source copies retain IDs/physics/models/
body groups/flags/scripts, with only private ENAM and explicit new EN FNAMs.
No world placements/quest references or foreign dependency records change.
Champion Belt remains unplaced in the base catalog, Brawler's Belt retains its
single Kaushad inventory placement; no inferred artifact/quest flags are added.

Learning preserves actual existing runtime behavior: six Shield sources still
teach `shield`, Blood teaches `fortify_health`, Vigor teaches `fortify_stamina`.
Earlier manual UNREVIEWED/false metadata did not govern generic runtime policy;
an audit of native and migrated source payloads confirmed these8 were already
learnable. The reviewed policies now authenticate private ENCH, ConstantEffect,
exact Self payload/magnitude and known archetype. Shared matching supports both
literal effect IDs and configured pure keys; other source validation stays.
Feather and Orc remain unsupported/nonlearnable; no carry/all-melee archetype,
new enchanting slot permission or recipe is introduced. Foreign copies of
private reviewed ENCH remain blocked by existing provenance rules.

Source CSV retains84 historical rows:10 removals/41 replacements/33 unchanged.
20 of51 belt records are implemented (10 Sanguine plus this batch),31 remain.
Review metadata changes exactly these10 sources, preserving original flags.
No new starter grant, script registration, controller, save schema, old-save
migration or dependency edit. Current worn effects/save/load remain engine-owned.
Full restart is needed to load new native links/effect records.
[Native checks](../KNOWN_ISSUES.md#first-ten-worn-belts--native-validation-2026-10-20).

## Rilms and Conviction speech footwear — 2026-10-20

DECIDED / IMPLEMENTED / source authentication, focused content/social/native
models, syntax and actual3-addon byte checks TESTED; native UI/equipment/dialogue/quest/save gameplay UNTESTED.
The user's newer instruction supersedes the removal of magic from these two
shoes. `shoes of st. rilms` now grants constant `speechChecks`+5;
`shoes_of_conviction` grants constant `speechChecks`+10. Both feed existing
Requiem social checks while worn; neither increases native Personality or
Speechcraft, offers activation, nor grants a new transferable enchanting effect.
Native capacity/creation eligibility and existing social rules stay unchanged.

Central `enchantingMvp.shoePassives` profiles reuse the shared worn-passive LOAD
helper and existing localized `speechChecks` effect. The existing native builder
restores their CLOT.ENAM using private `requiem_shoes_st_rilms_en` and
`requiem_shoes_conviction_en`, leaving original shared `shoesstrilms_en` and
`zenithar_gospel_en` and all other users intact. All3 own addons change only
these2 existing CLOT.ENAM links; every other native field/record/header/order
is byte-identical to the pre-task snapshot. IDs/models/values/flags/scripts and
Temple quest references remain. No new effect definition, runtime controller,
script registration, dependency edit, test grant or save schema/migration.
Current CE equipment/save state remains engine-owned; full restart required.

Remove these2 from `unenchantedApparel`, leaving10 removals (9 shirts/pants/skirt
and Sarandas shoes). The84-row source audit retains raw native facts and now
records10 removals/31 replacements/43 unchanged. Both manual review policies
are protected `shoe-passive`; original quest/artifact flags are preserved.
[Native checks](../KNOWN_ISSUES.md#rilms-and-conviction-speech-footwear--native-checks-2026-10-20).

## Worn gloves — 2026-10-20

DECIDED / IMPLEMENTED / source audit, focused content/consumer/native-builder
models and syntax TESTED; native equipment/UI/combat/quest/save gameplay UNTESTED.
All17 official CLOT glove records are now reviewed (8 left/9 right,15 Morrowind
and2 Bloodmoon; aliases included). No OAAB/TD, armor gauntlets or other apparel
are enrolled. Clothing should normally provide worn passives; activation effects
require a separate explicit design choice. These17 are all ConstantEffect,
Self, cost/charge0, protected from disenchanting and do not unlock new player
crafting effects. Existing enchanting slot eligibility is unchanged.

| Record ID | Constant effect while worn |
|---|---|
| `aryongloveleft` | Conjuration spell/channel cost−10% |
| `aryongloveright` | Creature summon lifetime+15% |
| `bitter_hand` | Magic Resistance+10% |
| `black_blindfold_glove` | Illusion spell/channel cost−10% |
| `bm_black_glove_l_s` (Deceit / Обман) | Pickpocket expertise+10 |
| `bm_black_glove_r_s` | Lockpicking precision+25% |
| `ember hand`, `ember_hand` | Fire spell Health damage+10%, including Burning |
| `extravagant_rt_art_wild` | Max Magicka+50, Hand-to-Hand damage+5, movement speed−10%, Fire Weakness15% |
| `left_hand_of_zenithar`, `left_hand_of_zenithar_en` | Barter+10% |
| `right_hand_of_zenithar` | Speech checks+5 |
| `zenithar's_warning` | Barter+15% |
| `zenithar's_wiles` | Speech checks+10 |
| `sanguinelglovesafekeeping` | Existing lockpicking precision+20% |
| `sanguinerglovehornyfist` | Existing Hand-to-Hand damage+5 |
| `sanguinergloveswiftblade` | Existing Short Blade attack speed+10% |

Balance for14 newly implemented records is in `enchantingMvp.glovePassives`;
the3 Sanguine profiles keep their existing owner/values. The shared LOAD helper
registers12 distinct new constant ENCH definitions, validating matching effects
for original alias pairs. The source audit covers loaded CLOT/ARMO/WEAP/BOOK
users: only `love_en` has an unrelated user, Variner's Ring. Therefore Wiles
receives private `requiem_glove_zenithars_wiles_en`; the existing native equipment
builder authenticates its RightGlove5 source and changes only its CLOT.ENAM.
All3 own addons carry that link; original `love_en`/ring and other native fields
remain intact. Original IDs, models, prices, capacities and quest references
stay intact. Raw audit/catalog evidence is historical; review policies and CSV
record current replacements (84 rows:12 removals/29 replacements/43 unchanged).

Three new nonlearnable pure effects extend existing owners:
- `fireSpellDamage`: Fire Health damage only, through shared caster hit profiles
  and Health multiplier; ordinary/Empowered/scroll spells and Burning participate.
  Secondary resources, physical fragments, enchantments, poisons and other
  elements do not. Existing perk/virtual-scroll-skill behavior stays intact;
  projectiles retain the item bonus captured at launch, while channel/cloak
  ticks read live equipment. Burning and Ward expected payload use the same
  multiplier, preserving one Ward/Mirror/absorption/resistance outcome.
- `summonDuration`: multiplies creature lifetime at creation, after existing
  binding/undead/Empowered modifiers, with one final duration rounding. Common
  ordinary/Quick/Empowered/scroll and Scourge routes participate; preview/status
  records include the configured+15%. Existing saves retain the already chosen
  lifetime; removing the glove does not shorten an active summon. Bound gear,
  command, summon count/stats and scroll virtual skill25 are unchanged.
- `movementSpeedPenalty`: fixed signed reduction in the shared movement-speed
  stat, using existing player/NPC movement and sheet consumers. This worn
  drawback is not scaled by Magic Resistance; hostile `movementSlow` retains
  its separate existing strongest-source/MR rules.

Pickpocket expertise reduces only the extra required skill from target level;
base item/perk gates remain. Native Fire Weakness uses existing native rules.
Preferred RU/EN names/descriptions cover all3 new effects. No new controller,
registration, external dependency edit or old-save migration. Current native
CE state and existing summon/Burning save owners remain responsible for load.
Starter grants one of each new14 profile after character/profile readiness
(`glovePassives.testGrantCount=1`); existing Sanguine grant supplies the other3.
Repeat grants on current test loads remain allowed; no auto-equipping.
[Native checks](../KNOWN_ISSUES.md#worn-gloves--native-validation-2026-10-20).

## Remove enchantments from three shoes — 2026-10-20

Historical implementation: the newer Rilms/Conviction speech-footwear decision
above supersedes removal for those2. Sarandas shoes remain unenchanted; the
12-removal counts below describe the earlier stage.

DECIDED / IMPLEMENTED / source authentication, focused builder models and actual
three-addon byte preservation TESTED; native UI/equip/quest gameplay UNTESTED.
User removes magic from `sarandas_shoes_2` (Extravagant Shoes / Модельные ботинки),
`shoes of st. rilms` and `shoes_of_conviction`, replacing the earlier proposed
Light/stamina/speech passives with no enchantment. Extend the existing
`enchantingMvp.unenchantedApparel` enrollment to12 exact sources and the native
builder's allowed source class to Shoes1. Remove only CLOT.ENAM; preserve original
IDs, names/models/body parts, prices/weights/capacities, scripts/flags and native
quest references. Base/RU source names stay intact; new EN overrides use explicit
English FNAMs. Original shared ENCHs (`light_en`, `shoesstrilms_en`,
`zenithar_gospel_en`) and all their other users remain unchanged.

All three own addons are rebuilt: exactly3 new CLOT records each, with all prior
native records byte-identical and only header count+3. The prior9 removals and
27 Sanguine effects remain. No LOAD/runtime/effect/eligibility/save owner change,
new script registration, dependency edit or old-save migration. The shoes stay
outside current player enchanting creation eligibility. Existing native current
save/load remains engine-owned; full restart is needed to reload native records.
No new test grant is added for these unenchanted quest items.

The84-row apparel source audit retains original facts:12 removals,15 Sanguine
replacements and57 unchanged records. Thus72 physically worn records remain
enchanted, including the15 already reviewed Sanguine pieces. Shoes left to decide:
At that stage Surefeet's Impact15 was only PROPOSED; it is now implemented
in the remaining official pass above. The two
Sanguine shoes remain implemented, and the unplaced Slippers of Doom remain
unchanged. [Native checks](../KNOWN_ISSUES.md#three-unenchanted-shoes--native-checks-2026-10-20).

## Sanguine artifacts — 2026-10-19

DECIDED / IMPLEMENTED / source audit, focused actual-owner models and syntax
TESTED; native equipment/UI/quest/save gameplay UNTESTED. User approves all27
Threads of the Webspinner, including rings/amulets as an explicit exception to
the ordinary apparel review scope. No OAAB/TD items are enrolled. Balance is
provisional and centralized in `balance.enchantingMvp.sanguineArtifacts`; new
pure effect identities live in the same config's `pureBonuses.effects`.

All are worn ConstantEffect, cost/charge0 and explicitly non-disenchantable.
The active cumulative starter grants every configured Sanguine profile after
character/profile readiness; `sanguineArtifacts.testGrantCount=1` gives one each
(27 total), without auto-equipping, duplicate guards or extra charge handling.
Grant code/config syntax and exact27-profile selection TESTED; native grant
UNTESTED. Existing starter load/repeat behavior remains.
The original27 ENCHs each have exactly one intended CLOT user in the current
loaded native content (including inspected external masters). Existing LOAD
`content.lua` replaces only their effects after registering the pure effects;
no CLOT, native addon, ID/name/model/value/placement or quest-script changes.
Later pure-bonus migration preserves these explicit rows. The original source
and runtime catalogs retain their historical source facts;15 physical-apparel
rows and all27 manual review policies now record the approved replacements.

| Record ID | Constant effect while worn |
|---|---|
| `sanguineamuletenterprise` | Barter15% |
| `sanguineamuletglibspeech` | Speech checks+10 |
| `sanguineamuletnimblearmor` | Light Armor+2 AR per equipped matching item |
| `sanguinebeltbalancedarmor` | Medium Armor+2 AR per equipped matching item |
| `sanguinebeltdeepbiting` | Axe physical damage+15% |
| `sanguinebeltdenial` | Block absorption+10 percentage points |
| `sanguinebeltfleetness` | Movement speed+10% |
| `sanguinebelthewing` | Long Blade physical damage+15% |
| `sanguinebeltimpaling` | Spear physical damage+15% |
| `sanguinebeltmartialcraft` | Personal tempering improvement bonus+5% |
| `sanguinebeltsmiting` | Blunt physical damage+15% |
| `sanguinebeltstolidarmor` | Heavy Armor+2 AR per equipped matching item |
| `sanguinebeltsureflight` | Bow/Crossbow/Thrown physical damage+15% |
| `sanguinelglovesafekeeping` | Lockpicking precision+20% |
| `sanguinerglovehornyfist` | Hand-to-Hand damage+5 |
| `sanguinergloveswiftblade` | Short Blade attack speed+10% |
| `sanguineringfluidevasion` | AR+15 only without any armor/shield |
| `sanguineringgoldenw` | Alteration spell/channel cost-15% |
| `sanguineringgreenw` | Restoration spell/channel cost-15% |
| `sanguineringredw` | Destruction spell/channel cost-15% |
| `sanguineringsilverw` | Illusion spell/channel cost-15% |
| `sanguineringsublimew` | Poison Resistance+50% |
| `sanguineringtranscendw` | Conjuration spell/channel cost-15% |
| `sanguineringtransfigurw` | Weapon charge cost-20% |
| `sanguineringunseenw` | Mysticism spell/channel cost-15% |
| `sanguineshoesleaping` | Jump height+50%; Fall damage-25% |
| `sanguineshoesstalking` | Sneaking movement noise-50% |

Typed armor counts occupied matching raw Light/Medium/Heavy armor slots, including
a shield of the matching type and each gauntlet/pauldron separately: +2 total
actor AR each, at most9 pieces/+18 AR for a full set. Add once after ordinary
coverage-weighted physical AR, without multiplying item AR, native Shield or
Mage Armor. Use raw classes before the merged skill model. Fluid Evasion reuses
`mage_armor_state.armored`: any equipped ARMO/shield disables+15; CLOT and magical
armor do not. Existing physical DR/AP caps and consumers remain authoritative.

Family damage uses the shared physical damage/normalization/prediction/display
owner. Short Blade-only speed extends existing player tempo/NPC animation and
never accelerates other weapons, spellcasts or throwing. Six school cost bonuses
join generic reduction additively before the existing80% cap, shared by ordinary
spells, channels and quotes; no school skill or scroll costs change. Leaping uses
the existing native jump adapter's height multiplier, combined once with Jump/
Feather/Burden, no item cast/charge/XP; its separate fall reduction remains shared.

Martial Craft acts only during personal permitted tempering:
`multiplier = 1 + (ordinaryMultiplier - 1) * 1.05`. Only the improvement bonus is
amplified (1.20→1.21), not total damage/AR. Preserve base-skill tiers, all item/
perk/tool/material gates, fixed-multiplier item policies and paid NPC services.
Persist the result through existing ordinary/protected ledgers, variants and
cache. Same-tier retempering is allowed only for a strictly stronger result,
with ordinary material cost; no downgrade or repeat stacking.

Transfiguring adds20 percentage points to the existing weapon charge discount,
under its existing95% cap. Shared quote/payment owner covers owned bow/melee,
weapon activations and staff channels, including hybrids, exactly once. Ordinary
owned contact retains minimum1; staff packets may be fractional. Native unowned
Use/Strike refunds run in GLOBAL, with exact current-charge guards and owned
source exclusion; PLAYER carried ItemData remains read-only. Clothing and
scrolls are excluded. Foreign native Use still requires the engine's original
undiscounted charge before refund; own reviewed activation routes use the true
reduced price directly. This inherited native admission limit is documented,
not hidden with a second payment controller.

No new runtime script registration, dependency edits or old-save migration.
Current saves keep engine-owned worn effects and existing smithing/charge state.
[Native checks](../KNOWN_ISSUES.md#sanguine-artifacts--native-validation-2026-10-19).

## Unenchant shirts, pants and skirt — 2026-10-19

DECIDED / IMPLEMENTED / source authentication, focused models and actual native
byte preservation TESTED; in-game presentation/equipment/quest checks UNTESTED.
User removes enchantments from all nine reviewed records in these categories:
5 shirts (`caius_shirt`, `expensive_shirt_hair`, `maras_blouse`,
`restoration_shirt`, `zenithar_frock`), 3 pants (`caius_pants`,
`peakstar_pants_unique`, `tailored_trousers`) and `maras_skirt`.

The existing native builder `tools/build_staff_records.py` reads explicit source
facts from `balance.enchantingMvp.unenchantedApparel.profiles`, authenticates
original CLOT type and ENAM, and removes only ENAM from source/current overrides.
OpenMW 0.51 LOAD cannot directly edit Clothing records, so no unsupported LOAD
collection, empty placeholder ENCH or dynamic item substitution is used.
Shared ENCH records retain other users. All original item fields/IDs/references
and current overrides remain, with explicit English FNAMs only when adding a
new EN override. Base/RU names stay source-identical. All three own addons carry
the same nine removals. Existing native records elsewhere and all preexisting
addon records are byte-identical; headers only gain the nine record count.

There are no costs, charges, effects to learn or worn benefits on these items.
The existing Shirt/Pants/Skirt creation restriction already prevents Requiem
reenchanting; eligibility and native enchant capacities are unchanged. Current
native save/load stays engine-owned; no older generated/save migration. Full
restart/new-start check is the development baseline.

The original audit keeps all 84 source rows and raw ENCH facts. Its new
`requiem_action` / `requiem_enchantment_id` columns mark these nine as removed;
75 enchanted belts/gloves/shoes remain. Manual review metadata records no
learnable effect. The earlier Restoration Shirt +25 stamina proposal is withdrawn;
the other nine simple-belt proposals remain deferred, not implemented.
[Native checks](../KNOWN_ISSUES.md#unenchant-shirts-pants-and-skirt--native-checks-2026-10-19).

## Enchanted apparel without robes or jewelry — 2026-10-19

Scope DECIDED; source/data audit IMPLEMENTED, native gameplay UNTESTED. Current
coverage audit2026-10-25:83/84 records IMPLEMENTED (73 replacements/10 removals).
All51 belts/all17 gloves are complete; six used shoes are resolved: two Sanguine,
two Speech, unenchanted Sarandas and Surefeet Impact15. Nine shirt/pants/skirt
enchantments are removed. Surefeet is now implemented in the remaining official
pass; unplaced `slippers_of_doom` is kept
unchanged. Earlier incomplete counts/drafts below are historical. Scope is
physical CLOT only, excluding robes, rings, amulets, ARMO and OAAB/TD.
Pre-rework native-binary evidence contains 84 records: 51 belts, 17 individual
gloves (8 left/9 right), 7 shoes records, 5 shirts, 3 pants and 1 skirt;
81 originate in Morrowind, 1 Tribunal and 2 Bloodmoon. Counts include copies
and special/quest records, not 84 approved ordinary disenchant sources.
57 are native OnUse and 27 ConstantEffect.

[Apparel review CSV](../data/morrowind_enchanted_items/clothing_review_20261019.csv)
separates origin/current native source, raw ENCH evidence and proposed fields.
It is read-only design evidence, not a runtime index or a replacement for the
existing manual policy JSON. It does not include LOAD changes: pure resource/
carry/absorption and Mercantile/Speechcraft conversions already apply through
existing `pure_bonus_migration`; Moon-and-Star and native Reflect suppression
retain their current owners. Attribute/skill enchantments are not universally
inert; assess their actual consumers before choosing explicit replacements.

Earlier draft: the nine belt values below are now IMPLEMENTED by the first-ten
belt pass above; the Restoration Shirt proposal remains withdrawn.
First Barrier Belt
and Brawler's Belt +5 ordinary AR; Second Barrier Belt and Hunter's Belt +10 AR;
Third Barrier Belt and Champion Belt +15 AR; Feather Belt +20 carry weight;
Blood Belt +25 maximum Health; Belt of Vigor +25 maximum
Fatigue. No charge use is proposed for these passives. These are review values,
not approved or implemented balance. Ordinary AR is not a projectile Ward.
The earlier draft itself did not change gameplay; the approved belt pass above
now owns current effects and preserves actual existing learning behavior.

Implementation must reuse the existing LOAD/enchantment/pure-bonus owners.
Found-item gameplay and learnable archetypes are separate: current clothing
learning supports Shield, maximum H/M/F, Magicka Regeneration and Movement
Speed; additional effects needed explicit catalogue decisions at this historical
stage. The later [recipient matrix](#apparel-and-armor-enchantment-recipient-matrix--2026-10-25)
enables Belts/full footwear and supplies current anatomical restrictions.
Quest/artifact/special sources need explicit
protection before review approval. See [remaining footwear and creation scope](../KNOWN_ISSUES.md#enchanted-apparel-review--2026-10-19).

## Thrown weapons accepted for the current stage — 2026-10-19

DECIDED / IMPLEMENTED / accepted as complete for the current stage by the user.
No new thrown code or balance change. Existing focused tests and limited native
confirmations retain their exact status; acceptance is not certification of
every native checklist. Native right-hand enchantment/Avoidance ordering,
in-flight load loss and optional Arrow Stick behavior remain documented deferred
limitations. Active work moves to apparel above.

## Thrown comparison starter — 2026-10-19

DECIDED / IMPLEMENTED / syntax and exact catalog comparison TESTED; native grant
UNTESTED. The active `alteration_test_starter_global.lua` grants all 51 gameplay
records from the existing audit after profile completion: 37 official plus
14 previously included OAAB/TD crafting gap fillers. Includes Steel/Daedric
darts and all ordinary/enchanted knife/dart/star variants. Exclude only technical
cut `azura_star_unique`. `balance.offhandThrowTest.testGrantCount=100` controls
units per type; no auto-equipment, new grant ledger or duplicate/charge checks.
The disabled smithing starter stays disabled.

Spring/Fine Spring and Black/Fine Black darts now have 100% nominal AP, using
the usual material-like Marksman perk scaling/contact quality and the common
80% final cap, as explicitly confirmed by the user. Without the root AP is 0;
clean trained contacts reach 80%. This does not change their Steel material,
physical base 24 or current enchantments. Exact source IDs and central values
are documented in [Combat](COMBAT.md#tribunal-dart-nominal-ap-and-comparison-kit--2026-10-19).

## Thrown physical damage audit — 2026-10-19

Audit complete; user follow-up DECIDED / IMPLEMENTED / focused automated models
TESTED; native damage playtest UNTESTED. Scope is
38 official-master MarksmanThrown records plus exactly14 OAAB/TD gap-fill records
present in the filtered crafting catalog (7 OAAB,7 TD). These include26 actual
crafting recipes (12 official,14 external). `azura_star_unique` is a technical
cut weapon-form record, not the soul gem; keep it visible in the audit but
exclude it from proposed combat balance. The two Tribunal Centurion darts are
lootable/replenished by scripts, so do not discard them as projectile helpers.
[All52 records and current elemental payloads](../data/thrown_damage_audit_20261019/included_weapons.csv).

Actual `equipment_stats.getWeaponStats` has no explicit damage/minRatio override
for any of these52 records. Shared Combat therefore uses `24 * materialMultiplier`
for a full throw; native chop damage is normalized away. Knife/dart/star of the
same material have equal physical base damage. The CSV lists unrounded bases at
Agility30, without perks/buffs and before armor/other defenses. Native
chop columns are raw WEAP fields, not original-engine final Health damage.
The source column identifies the catalog's origin master, not the last official
or Requiem override; native physical fields were unchanged in the audited stack.
G always releases at strength1 regardless of held time; tooltip minimum equals
maximum as a full-G preview. Native right-hand thrown attacks retain their
existing actual-strength normalization. All thrown/arrow/bolt smithing upgrades
are prohibited, while crafting
recipes remain available. Projectile damage display ignores tempering metadata.
Damage tuning is now centralized in `combat.thrownDamage` with unchanged24/.35.
Thrown AP follows arrow material rows and Marksman progression, replacing the
old fixed2% exception. The CSV includes untrained/root/Piercing/Penetrating AP
percentages; root values are listed below. Current19 enchanted records add separate fixed Fire/Frost/Shock10–35
for1s; physical and elemental defenses are separate, so these are not universal
final Health totals.
The four Tribunal dart exceptions above now override nominal AP; their CSV rows
include the override and current capped progression, without changing damage.

| Material | Full G physical base | AP with root perk | Craftable knife/dart/star variants |
|---|---:|---:|---|
| Chitin |19.2|8%|dart, star|
| Bonemold |20.4|10%|dart, star|
| Iron |21.6|12%|knife|
| Silver |22.8|18%|dart, star|
| Steel |24|16%|knife, dart, star|
| Dwemer |26.4|22%|knife, star|
| Orcish |27.6|24%|knife, star|
| Glass |30|28%|knife, dart, star|
| Adamantium |31.2|30%|knife, dart, star|
| Ebony |33.6|34%|knife, dart, star|
| Daedric |38.4|40%|knife, dart, star|

No root means0 AP; Piercing/Penetrating multiply the material value by1.5/2,
capped at80%. G/native thrown AP is full rather than draw-scaled. Item/crafting
tooltips and character sheet agree, including exact selected G material through
the existing owner's read-only interface. Ordinary thrown stagger uses actual
post-armor damage/40, clamped0–1.5, with rating0.75 and the existing×3 perk; it
does not divide by maximum Health. Stronger materials can cross a tough target's
threshold through both damage and AP. All immunity/resistance/knockdown rules
remain. [Current combat contract](COMBAT.md#thrown-control-and-material-penetration--2026-10-19).

Physical-damage observations requiring future balance decisions: Spring Dart and Fine
Spring Dart retain native chop50–100/55–110 but currently resolve to Steel24.
User explicitly assigns both Centurion darts Dwemer material: their physical
base is now26.4 rather than21.6. Their native chop20–50 is unchanged. The
physical Judgement dart is Daedric38.4, distinct from the arrow enchantment of
the same name.

The audit's tooltip35%–100% discrepancy is corrected to full/full. Missing
tempering in thrown contact is no longer a supported-feature defect: the user
prohibits improving all thrown weapons, arrows and bolts. Do not add that
multiplier or migrate old generated projectiles. See [Crafting](CRAFTING.md#projectiles-craftable-but-not-temperable--2026-10-19)
and [native validation](../KNOWN_ISSUES.md#thrown-damage-follow-up--native-validation-2026-10-19).

## Inventory-backed left-hand throwing — 2026-10-19

DECIDED / IMPLEMENTED / scoped automated checks PASS; native gameplay UNTESTED.
User confirms real G launches but reports missing equipped indication and some
handle-first models. The corrective implementation below awaits native review.
The earlier cosmetic preview now uses a real, exact inventory stack. Click a
throwing weapon in the player's inventory to select it, click again to clear;
Inventory Extender's public equipped override marks that original item. Native
MarksmanThrown records cannot occupy the engine Ammo slot: it redirects them to
CarriedRight. Keep their real type, identity, weight, price, model and enchantment,
without proxy arrow records or dependency edits. IE's renderer passes the
`openmw.self` wrapper, while event/ownership APIs pass `self.object`: the public
equipped override accepts both identities for this player only. Tests keep those
representations distinct and exercise the installed IE helper. The supported virtual choice
and real arrows/bolts are mutually exclusive. Selection clears only Ammo through
a full equipment map; right weapon and armor stay equipped. Equipping real ammo
later clears the thrown selection. Barter/container actions keep their own use.
[OpenMW allowed slots](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwclass/weapon.cpp#L78-L98).

G/remappable input retains the accepted left arm animation, shared own right-hand
weapon-aside pose (relaxed when the right hand is empty;2026-11-05),
0.35s minimum windup, unlimited READY and button-up release. The left hand
must be empty (including no torch); melee/2H, idle native thrown right weapons
and bare hands are allowed, bows/crossbows are excluded. Source, owner, quantity,
initial right item/stance, camera/cell and casting/attack/Guard permissions are
revalidated. Cancel, blocked near-wall aim and failed launch do not consume an
item. A successfully created inert SFP carrier commits exactly one original
stack unit; a failed source removal cancels that carrier without a refund clone.
All throws use full ordinary thrown strength1; longer READY does not add power.

Five own skeleton fragments add `Bip01 L Requiem Throw` under the left hand;
the mirrored native Weapon Bone curve shares the arm KF clock. Attach the chosen
original model directly, so knives/darts/stars need no per-model mesh variants.
Flight also respects original model axes: iron/glass knives and steel/Daedric/
ebony/silver darts point along local -Y, so central `flightModelYawDegrees`
rotates those six models 180 degrees locally through public SFP `initialRotation`.
The original direction/velocity/aim stay; no held-model/socket correction is
applied. Steel knives and Centurion sphere darts point+Y, and radial stars keep
their default orientation. Model paths normalize case, slashes and meshes/.
Accepted arm payloads stay unchanged. Full restart is required to discover the
new skeleton extensions. Detailed [animation contract](CASTING_ANIMATIONS.md#left-hand-knife-throw-experiment--2026-10-18).

GLOBAL authenticates SFP collision against its committed shot and exact source
record, then the victim calls the ordinary Combat pipeline as Ranged with that
record in `ammo`. Existing raw/material/Agility/Marksman, armor/AP, physical Ward
DR, Guard, Avoidance, hit response and quest hit lifecycle apply. Native normal
weapon resistance and silver/werewolf modifiers precede normalization, using
existing effects/GMSTs; central `enchantedWeaponsAreMagical=true` mirrors the
engine's default Game setting because it has no public Lua getter. The right
weapon never supplies damage, enchantment, coating, weight or skill XP.

Only a post-Avoidance landed contact delivers the selected source's CastOnStrike
through the existing shared native-enchantment owner, once, without charge debit.
A zero-damage Guard block is contact. Current reviewed19 enchanted thrown sources
are fixed elemental Touch effects; native MR/absorption apply, magical Ward/
Mirror and native Reflect do not intercept contact enchantments. No thrown poison
coating is added. Existing native+Requiem thrown fatigue is paid once on committed
launch; landed contacts grant normal Marksman and, for Strike, Enchant use XP.
No new damage or XP formula. Unenchanted landed shots use native
`fProjectileThrownStoreChance` recovery into a non-player victim's inventory;
misses are spent and enchanted shots are not recovered from actor hits.
Scenery recovery is optionally owned by Arrow Stick below.
[Native recovery](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/combat.cpp#L199-L274).

The inert flight always sets public SFP `userData.suppressImpactVfx=true`.
An empty hitModel alone falls back to its Fire Damage-template area/bolt static,
causing a fake magic explosion even for ordinary weapons. Suppress that carrier
presentation on both scenery and actors; actual Strike contact remains separate.
Native projectile onStrike attempts scenery contacts too, but `mFromProjectile`
with area<=0 skips the explosion. Only positive-area effects produce a surface
blast and nearby AoE. All current19 reviewed thrown effects have area0, so none
should magically explode against a wall, including enchanted ones.
[Native projectile contact](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/combat.cpp#L199-L274),
[native explosion condition](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/spellcasting.cpp#L36-L112).
This audits the project's native OpenMW route, not a separate Bethesda executable
playtest. Future positive-area custom-thrown scenery payloads require a shared
native-enchantment surface implementation; no current source has that payload.

Optional [Arrow Stick1.6.3](https://www.nexusmods.com/morrowind/mods/58299) bridge
uses only its public `ArrowStick_PlaceNewArrow` event and settings. On one
committed authenticated non-actor collision, validate launch worldspace/interior
and source, then pass the original record, actual hit point/object, corrected
flight rotation and a finite water-plane crossing. Never synthesize a native
shoot release or predict another crosshair hit. Root consumes the collision;
one-shot shot metadata also prevents another acceptance roll/event. The adapter
reads stickChance (negative uses native GMST) and stickEnchanted, while Arrow
Stick owns creation, material/water filters, effects/sounds, pickup and despawn.
Its native preflight scatter/timer prediction does not apply to these real SFP
collisions. No Requiem loot clone/fallback and no Arrow Stick installation/edit;
without the optional loaded mod there is no environment recovery. Native arrows/
bolts/right-hand launches keep Arrow Stick's own existing path. Actor contacts,
including dead actors, never enter the surface bridge. New APIs add no UI strings
or balance numbers. IMPLEMENTED / actual installed-handler models PASS / native
sticking and impact visuals UNTESTED.

Current save/load preserves exact owned selection, request/shot serials and saved
victim/resource/XP receipts. An awaiting physical result may be re-queried through
the same receipt without repeating damage/magic/XP. Windup/held poses abort on
load. SFP does not save flight simulation: restored in-flight carriers are
cancelled, their committed items remain spent, and no flight is replayed/refunded.
No compatibility/migration for older implementations. All tuning remains in
`balance.offhandThrowTest`; existing combat and native GMST costs are reused.

## Elemental projectile enchantments — 2026-10-18

DECIDED / IMPLEMENTED / scoped actual LOAD/native UI/arrow-bolt-thrown/poison-bow
coexistence/current-save/Ward models and native binary checks TESTED / native
gameplay UNTESTED. User requests only simple elemental damage on all enchanted
projectiles, keeping poison/paralysis with separately applied launcher poisons.

`enchantingMvp.projectileEnchantments` imports the central
`scripts/Requiem/projectile_enchantments.lua`:56 explicit official sources,
25 arrows/12 bolts/19 thrown, Fire13/Frost27/Shock16. Every private ENCH is native
CastOnStrike, false autocalc, one fixed Touch/area0 effect over1s, cost0/reserve0.
There is no marker, generic melee selector/payload, new MagicEffect/public spell
or damage controller. Original shared33 ENCH and all earlier item profiles stay.

| Central tier | Fixed damage over1s | Source count |
| --- | ---: | ---: |
| weak |10 |13 |
| cruel |15 |17 |
| dire |20 |9 |
| special |25 |8 |
| exceptional |35 |9 |

Preserve ordinary Fire/Frost/Shock themes; poison/paralysis become Frost, old
Health damage Fire, resource/control/skill utility Shock. Exact explicit mapping
is central, not inferred at runtime from names or old payloads. Wasting Shard
and Cruel Viper Bolt become Frost, correcting their old mismatched Shock rows.
All four Wasting arrows are cruel15. Notable special25 sources: Grey Holding is
Frost25; Grey Nonsense/Unraveling and Flying Viper Shock25; Judgement Arrow,
Spite Dart and Carnius Arrow Frost25; Centurion Dart Shock25. Exceptional35:
Her Dart/Carmine pair Shock35, Bleeder pair/Slaying Arrow Fire35, Black pair/
Sadri Arrow Frost35. Slaying no longer carries5000 Health damage. No old poison,
Paralysis, weakness, resource/attribute damage, silence, blindness, dispel, skill
bonus, Self effect or area remains in any replacement. Names/prices/physical
fields/assets/scripts/loot stay, so some inherited names still refer to poison.

The Centurion projectile is not an inaccessible helper: Tribunal's
`replenishammoShock` replenishes it and adds five on death for the player to find.
Include it in the user's all-projectile scope; its creature attack also changes
from Shock5–15/s2s/area15 to fixedShock25/1s/area0. Keep the script and loot IDs.
No exact projectile `HitOnMe`/health-budget quest blocker or attached source
SCRI was found in the official source audit, including Slaying Arrow.

For native arrows/bolts/right-hand throws, OpenMW applies the projectile's ENCH
once in native projectile collision before the Lua physical contact. The new
G left-hand route above instead owns one post-Avoidance receipt. Ammo/Thrown CastOnStrike skips enchantment charge
checks/debits; each shot consumes its projectile, with normal native recovery.
The old native Enchant CastOnStrike skill-use path is not changed. Source:
[OpenMW0.51 projectile hit](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/combat.cpp#L259),
[item enchantment casting](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/spellcasting.cpp#L267).
The existing generated exact-shot carrier copies its source ENCH unchanged.
It does not apply another copy: bow magic and launcher poison retain their own
separate payment/delivery. Native MR/absorption still apply once. Actual Requiem
Ward/Mirror handling skips all56 Strike ENCH without WP spending/return shots;
genuine spell/item-use projectiles keep their usual defenses. Physical Ward DR
remains. No native Reflect is issued.

Known inherited timing limit for the native route: ammo enchantment precedes Requiem physical
Avoidance. The later physical/bow/poison rejection cannot retroactively veto
that native effect. This data conversion does not claim post-Avoidance delivery
or implement an ordering rewrite. C++ boundaries are modeled/source-verified,
not executed by Lua tests. Native visuals/combat still need game testing.

Native item effects remain the tooltip data source. The existing Requiem IE
presentation shows their localized details and, after the 2026-10-26 follow-up,
hides the meaningless zero-capacity `0/0` charge bar for Arrow/Bolt/MarksmanThrown.
Positive/unknown/autocalculated pools and all other weapon types are preserved;
no payment wrapper, record change or new localization key is introduced.
Zero-capacity projectiles have no recharge action. UI model PASS; native visual
confirmation remains UNTESTED.
Existing generic learning recognizes eligible elemental ammo; existing artifact/
script/default policies stay, and creating enchantments on ammo/thrown remains
disallowed. No new per-source permission policy is added. Named Slaying,
Judgement, Spite and Carnius projectiles currently lack explicit protection and
may now teach their elemental archetype through that existing generic rule;
individual special-source classification remains a separate OPEN review.

Existing startup/load weapon grant includes this profile group with central
`testGrantCount=20`; duplicate temporary supplies remain allowed. No grant/
duplicate/refill checks were added. Use a full restart/load/unpause and newly
generated shot carriers; previous-version generated-record migration is absent.
Current exact-shot/poison/bow/native save owners and fields are unchanged.

Native builder extends its existing exact-byte/source-winner validator with
`family='projectile'`, restricted to original types11/12/13/Strike and these56
sources. Central metadata supplies authored English names; RU/base FNAM stays
source-identical. Totals370 assignments/205 descriptors,586 WEAP per addon.
Independent production proof:56 source-preserving WEAP additions (ENAM only,
plus EN FNAM), all previous530 WEAP/other records byte-identical and same order;
only header record count increases56. Physical fields/prices/flags/scripts and
original shared effects stay. No TD/OAAB changes, dependencies, registration,
new save owner or runtime damage relay.

TESTED: independent56-ID/tier/element LOAD matrix, invalid-effect guard and
shared ENCH/MGEF/source isolation; native UI pass-through for all56; ordinary
learning/current protections/no recharge/no ammo creation; actual arrow+enchanted
bow+coating, crossbow bolt+coating, thrown, exact ENCH/origin, in-flight current
load/replay and Ward/Mirror bypass; prior111 elemental/metadata and81 reviewed
LOAD/contact consumers; scoped syntax;12 native-builder fixture families,
immutable-source/parser/all56 coverage, rebuilt production cases/freshness.
[Native checks](../KNOWN_ISSUES.md#elemental-projectiles--native-validation-and-inherited-timing-gap-2026-10-18).

## Final ten melee weapons and two casting staves — 2026-10-18

DECIDED / IMPLEMENTED / scoped actual LOAD/contact/learning/staff input/payment/
Conjuration/healing/UI/current-save models and native binary checks TESTED /
native gameplay UNTESTED. User approves the complete final twelve-item table.
Extend the existing central `enchantingMvp.reviewedUniqueMelee` group for ten
contact sources and `staffTest.fleshChannel`/`.luckyBreak` for two casting sources.
All values and charges are provisional.

| Weapon / exact record | New effect | Reserve / base cost |
| --- | --- | ---: |
| Berserker's Silver Axe / `bm nordic silver axe_ber` | Fire25 on hit |1000 /10 |
| Berserker's Silver Battleaxe / `bm nordic silver battleaxe_ber` | Fire35 on hit |1000 /10 |
| Berserker's Silver Claymore / `bm nordic silver claymore_ber` | Fire35 on hit |1000 /10 |
| Berserker's Silver Longsword / `bm nordic silver longsword_ber` | Fire25 on hit |1000 /10 |
| Souldrinker / `daedric dagger_soultrap` | Soultrap15s + Absorb Magicka25 on hit |1200 /12 |
| Dwemer Pneuma-Trap / `dwarven axe_soultrap` | Soultrap15s + Absorb Fatigue25 on hit |1200 /12 |
| Scythe of Bthuangth / `dwarven halberd_soultrap` | Soultrap15s + Damage Magicka40 on hit |1200 /12 |
| Silver Axe of Paralysis / `silver axe of paralysis` | Damage Fatigue35 on hit |1000 /10 |
| Silver Staff of Paralysis / `silver staff of paralysis` | Physical melee, Damage Fatigue30 on hit |1000 /10 |
| Silver Sword of Paralysis / `silver sword of paralysis` | Damage Fatigue30 on hit |1000 /10 |
| Staff of the Flesh Channeler / `bm_ebony_staff_necro` | Item use: Bonewalker, base60s; no old self damage |1500 /50 |
| Haakon's Lucky Break / `lucky_break` | Item use: one Heal Self II, base40; replaces random Luck |1000 /20 |

Ten contact profiles use fixed Touch/area0 damage/absorption over1s and the
existing authenticated one-debit selector/private payload/effect-before-physical
receipt. Soultrap is the first payload row, lasting15s, before the resource
effect. Each pool permits100 base contacts before existing Enchanting reductions.
Native MR/absorption and contact Ward/Mirror bypass remain. The old berserker
sources have no wearer penalties; only their old Health damage is replaced.
The silver weapons have no remaining Paralysis. Names and native types stay.

Four berserker sources are ordinary leveled loot and explicitly teach
`fire_damage`; three silver sources teach `damage_stamina`. Existing exact
profile/private-ENCH/payload and registered poison/temper authority governs all
seven. Soultrap sources retain specific `quest-item`/`special-unique` denials.
The reviewed group now has80 distinct weapons/81 source profiles:69 ordinary
native paid contacts,2 mental paid contacts,9 constants,1 physical. Eleven source
profiles are learnable and70 protected; the former71 effects/policies stay.

The physical silver staff is native type5 but is not a dedicated casting
profile. `staff_enchanting.isStaff(record,item)` uses the existing authenticated
`bow_enchantments.meleeSource(item)` to select ordinary weapon learning, and
`enchanting_rules.recordAndKind` passes the exact item. Record-only queries,
unknown/foreign/malformed sources, existing casting staves and eight blank staff
bases retain their prior route. No circular module initialization, additional
catalogue or new physical-staff crafting base is introduced. Learning teaches
the standard weapon archetype; ordinary weapons can receive it. Existing
dedicated staff crafting/services remain separate.

The two casting profiles append at indices58/59 of `staff_profiles.all`, leaving
all prior indices and the32-entry original roster unchanged. LOAD creates only
their inert Self markers; no native harmful/summon/heal payload or new public
spell. Use existing item prepare/READY/button-up release, charge, cancellation,
refund, empty/broken/menu/unequip and current-load behavior. Flesh Channel has30
base uses and Lucky Break50. No Magicka, school XP, empowerment or scroll skill25
rule applies. Bonewalker uses ordinary Necromancy/Ritualism duration, Dark
Infusion and summon cap/oldest replacement/current-save owners; no Daedric rank
variant is invented. Healing40 is the existing central Heal Self II value;
Improved Healing, Respite, health/resource caps and living-only eligibility stay.
Both sources/registered derivatives are protected from learning. RU/EN explain
base duration/healing and charge use. Existing count1 supply includes all twelve.

Builder source authentication adds two `family='staff'` descriptors from these
central profiles, reusing exact ENDT/effect/type/source-winner validation and
the existing official-master reader. Totals:314 assignments/149 descriptors
(147 melee +2 casting staff),530 WEAP per addon. Independent before/after proof
confirms exactly twelve ENAM changes in each production addon, with every other
byte/header/order/physical field/script/name/price preserved. The immutable67
original manifest has59 reviewed overlaps; only eight deliberately excluded
museum copies remain transport-only. Final official enchanted-melee audit finds
only already-handled Magnus/Hasedoki outside this assignment map after museum
and native Bound-helper exclusions. No other ordinary source remains to review
within the agreed official-master scope; TD/OAAB stay excluded.

TESTED: all81-source LOAD/contact/payment/last-empty/replay/registered origins/
learning; physical staff real menu→GLOBAL learn/create/recharge/current-save and
old casting staff consumers; both new casting profiles through actual input→
GLOBAL payment→Conjuration/healing including ordinary perks/caps/eligibility,
cancel/refund/replay/current-save; prior healing/Scourge/charge, source guard,
roster/metadata/UI; scoped syntax; eleven native-builder fixture families,
immutable-source parser and rebuilt production/freshness checks. The fractional
autocalc UI fixture now uses an untouched museum Fang because every ordinary
original has been reviewed. No production legacy fallback. Game testing remains
separate. Full restart/load/unpause and fresh generated derivatives required;
no previous-version migration, registration, dependency edits or native Reflect.
[Native checklist](../KNOWN_ISSUES.md#final-twelve-weapons--native-validation-pending-2026-10-18).

## Seventh ten reviewed melee weapons — 2026-10-18

DECIDED / IMPLEMENTED / scoped actual LOAD/contact/slow/UI/learning/quest-identity
and native binary models TESTED / native gameplay UNTESTED.
User approves the seventh proposal, including removal of both old Paralysis
effects from the Flawed Dwemer Jinksword. Extend
`enchantingMvp.reviewedUniqueMelee`; no new runtime controller. All magnitudes and
charges remain provisional. Damage/absorption uses fixed Touch/area0/duration1s;
Winterwound's explicit slow lasts3s.

| Weapon / exact record | New effect on hit | Reserve / base contact cost |
| --- | --- | ---: |
| Blood Axe / `bm reaver battle axe` | Absorb Health20 + Damage Fatigue30 |1200 /12 |
| Winterwound Dagger / `bm winterwound dagger` | Frost30 + movement slow20%/3s |1200 /12 |
| Dagger of Judgement / `dagger of judgement` | Damage Fatigue30 |1000 /10 |
| Flawed Dwemer Jinksword / `dwe_jinksword_curse_unique` | Damage Fatigue40; no victim or wearer Paralysis |1000 /10 |
| Ebony Spear / `ebony spear_hrce_unique` | Fire30 + Damage Fatigue20 |1200 /12 |
| Erur-Dan's Spear / `erur_dan_spear_unique` | Damage Fatigue30 |1000 /10 |
| Ancient Silver Dagger / `silver dagger_hanin cursed` | Damage Fatigue30 |1000 /10 |
| Barenziah's Daedric Dagger / `daedric dagger_bar` | Fire40; replaces manual use |1000 /10 |
| Skaal Tracker's Nordic Silver Longsword / `bm nordic_longsword_tracker` | Frost30; now paid contact |1000 /10 |
| Nordic Axe of Paralysis / `bm nordic silver axe_spurius` | Damage Fatigue40 |1000 /10 |

All ten use the existing authenticated selector/private payload/one-debit
contact and effect-before-physical receipt, with100 base contacts per pool before
Enchanting reductions. Native resistance/absorption and contact Ward/Mirror
bypass remain. The ordinary native names of Ebony Spear, Daedric Dagger and
Nordic Silver Longsword stay; exact IDs distinguish their special variants.
Remove the old random poison, attribute damage/drain, armor disintegration and
Paralysis from these replacement profiles; no new Self payload or manual cast.

Winterwound appears on four ordinary witch/frysehag forms; Tracker's sword on
three Skaal Tracker forms. Their profiles explicitly permit learning only
`frost_damage` through the existing exact-payload/source policy, including
registered poison/temper origins. The slow does not enter the learned catalogue,
and ordinary creation retains standard power/perk rules. Blood Axe is repeatable
Reaver equipment but its Absorb Health is still a catalogue unique effect, so it
remains protected; no partial-learning exception or new archetype. The other
seven new sources remain protected. Cumulative learning policy is4 permitted
source profiles/67 protected; previous Adamantium/Her exceptions are unchanged.

Ancient Silver Dagger's winning WEAP is Bloodmoon with its original Morrowind
ENCH. Keep `BILL_MarksSpiritSummon`: native OnActivate spawns the ghost once per
reference, saves its local `done`, then activates the item. Eight placed Ibar-Dad
copies retain this behavior. Existing mwscript identity rules already preserve
the native ID/object through tempering/coating, so no production identity change
or quest target exclusion is needed. Official script/INFO audit finds no
weapon-hit/health-budget condition for this batch; Tracker holder quest scripts
count deaths without checking weapon effects. Native quest/pickup testing remains
pending. No test-grant behavior was changed or tested.

Cumulative:70 distinct weapons/71 source profiles:59 ordinary native paid
contacts,2 mental paid contacts,9 constants,1 physical. Existing count1
startup/load supply includes all new originals. The immutable67-source manifest
has49 reviewed overlaps, leaving18 transport-only originals. Builder312
assignments/147 non-elemental descriptors;530 WEAP per addon. All ten already
have native overrides. Independent production proof confirms exactly ten ENAM
changes in each addon, with all other bytes/header/order/names/scripts/WPDT
preserved. Existing current-save owners remain; no previous-version migration,
registration, dependency edit, native Reflect, museum or TD/OAAB enrollment.
Actual71-source LOAD/contact/payment/UI models, Winterwound strongest-slow/expiry,
four-source menu→GLOBAL learning→ordinary creation/recharge/current-save, scripted
quest identity and handling/enchanting models pass. Eleven native-builder fixture
families, immutable-source parser, rebuilt production cases and freshness pass.
UI/handling fractional-autocalc fixtures use still-unreviewed originals instead
of obsolete private selectors from the now-reviewed Dagger of Judgement. No
production legacy fallback was introduced. Native gameplay remains separate.
Restart OpenMW and load/unpause; use fresh generated derivatives.
[Native checklist](../KNOWN_ISSUES.md#seventh-ten-weapons--native-validation-pending-2026-10-18).

## Sixth ten reviewed melee weapons — 2026-10-18

DECIDED / IMPLEMENTED / scoped actual LOAD/contact/Frenzy/learning/AP/slow/UI and
native binary models TESTED / native gameplay UNTESTED. User replaces the proposed Severio and Clanbringer passives with only
elemental contact damage. Extend `enchantingMvp.reviewedUniqueMelee`; all values
remain provisional. Fixed damage/absorption uses Touch/area0/duration1s, with the
explicit slow duration below.

| Weapon / exact record | New effect | Reserve / base contact cost |
| --- | --- | ---: |
| Adamantium Shortsword / `adamantium_shortsword_db` | Damage Fatigue40 on hit |1000 /10 |
| Shadowsting / `bm_ebonylongsword_s` | Absorb Health20 + movement slow20%/3s on hit |1200 /12 |
| Stalhrim Longsword of Flame / `bm ice longsword_fg_unique` | Fire35 on hit |1000 /10 |
| Her Ebony Scimitar / `ebony scimitar_her` | Frost30 + Damage Fatigue30 on hit |1200 /12 |
| Soscean's Shortsword / `ebony shortsword_soscean` | Equipped nominal One-Handed Armor Penetration20 percentage points |0 /0 |
| Elanande's War Axe / `ebony war axe_elanande` | Fire25 on hit |1000 /10 |
| Suldreni's Mace / `dwarven mace_salandas` | Frenzy power30/5s on hit |1000 /10 |
| Severia's Imperial Shortsword / `imperial shortsword severio` | Fire25 on hit |1000 /10 |
| Clanbringer / `bm nordic silver longsword_cft` | Frost30 on hit |1000 /10 |
| Uvenim's Silver Spear / `silver spear_uvenim` | Turn Undead20 on hit |1000 /10 |

Nine paid sources each allow100 base contacts before existing Enchanting cost
reductions. Ordinary damage/Turn Undead/slow reuse the authenticated one-debit
contact, native defenses and strongest-slow owners. Ward/Mirror remain
projectile-only. Soscean's nominal AP20 follows ordinary short-blade Thrust,
Normal0.5/Power1 and cap80, giving an isolated10/20 percentage-point contribution
before other bonuses/cap. No new direction or physical Impact exception.

Suldreni uses empty native selector/payload rows and the existing
`RequiemIllusionControl.onWeaponContact` entry after payment. Its central
`mentalControl` profile selects the existing Frenzy spell definition; source,
power30 and duration5s are re-authenticated locally. Existing living NPC/Creature
eligibility, strongest-control slot, MR-adjusted level ceiling, one absorption
outcome/return, Frenzy combat behavior, source cleanup and current-save continuation
remain. No second native mental transport, Ward/Mirror, skill/empower scaling,
school XP, Magicka casting payment or additional Illusion crime. Normal weapon
assault remains. RU/EN tooltips describe the fixed power and duration.

The Adamantium blade is carried by multiple Dark Brotherhood assassins; Her
Scimitar by multiple Hands. Explicitly permit these two reviewed sources to teach
`damage_stamina` and `{'frost_damage','damage_stamina'}` respectively through the
existing shared PLAYER/GLOBAL learning authority, exact private ENCH and registered
poison/temper origins. Learning teaches the standard archetype, not these found
magnitudes; the other59 reviewed source profiles remain protected. No broad
permission for other named/unreviewed weapons. Clanbringer retains `thirskdudes`,
its original Thirsk activation conditions and existing identity preservation.

Cumulative state:60 distinct weapons/61 source profiles:49 ordinary
paid native contacts,2 paid mental contacts,9 constants,1 physical. Existing count1
test supply includes the new originals. The immutable67-entry manifest has40
reviewed overlaps, leaving27 transport-only originals. Builder totals311
assignments/146 non-elemental profiles,530 WEAP per addon. All ten already have
native overrides; production before/after byte proof confirms exactly ten ENAM
link changes in each addon, with every other byte/header/order unchanged.
Prices, WPDT, scripts,
names/assets, museum/TD/OAAB sources and registrations stay. Existing save owners
remain; no previous-version migration. Full restart/load/unpause and fresh
generated derivatives are required. Scoped models exercise actual GLOBAL→Prepared→
victim-local Frenzy, one debit/defense, source confirmation/deferred current-load
continuation/expiry, previous Bipolar/control consumers, and the actual learning
menu→GLOBAL transaction→standard creation/recharge/current-save path. Both new
learning exceptions use existing profile policy; no runtime learning changes.
Eleven native-builder fixture families, original-source parser, three rebuilt
production cases and builder freshness pass. These do not establish gameplay.
[Pending native checks](../KNOWN_ISSUES.md#sixth-ten-weapons--native-validation-pending-2026-10-18).

## Fifth ten reviewed unique melee weapons — 2026-10-18

2026-11-01 OVERRIDE / IMPLEMENTED: the user removes the Fork's Silence. Its
private constant ENCH has no effects and no owned passive. Holding it permits
ordinary magic unless another source silences the wearer. Exact quest identity,
physical stats, nonlearning policy and Fork-only Netch rules remain. Scoped
LOAD/equipment/casting/UI/quest models TESTED; native gameplay UNTESTED.
[Current contract](QUEST_DUELS.md#fork-casting-restored-airborne-netch-access-pending--2026-11-01).

DECIDED / IMPLEMENTED / scoped actual LOAD/contact/Impact/CE/resource/Silence/UI/
quest-identity models and native binary checks TESTED / native gameplay UNTESTED.
The user approves the table,
replacing Fork's proposed Magicka damage with constant Silence on the wearer.
Extend `enchantingMvp.reviewedUniqueMelee`. Fixed paid effects use Touch/area0/
duration1s except the explicit slow durations below. All values remain provisional.

| Weapon / exact record | New effect | Reserve / base contact cost |
| --- | --- | ---: |
| Sunder / `sunder` | Shock40 on hit + Volendrung-like intrinsic Impact1.5/1.5 |1200 /12 |
| Keening / `keening` | Equipped Attack Speed20% + maximum Magicka50 |0 /0 |
| Fork of Horripilation / `fork_horripilation_unique` | No magical effects (Silence removed2026-11-01) |0 /0 |
| Solvistapp / `solvistapp` | Frost30 + movement slow20%/3s on hit, with exact quest-target exception below |1200 /12 |
| Agustas' Sword / `claymore_agustas` | Damage Fatigue40 + attack slow15%/5s on hit |1200 /12 |
| Wind of Ahaz / `wind of ahaz` | Equipped Movement Speed10% + Attack Speed10% |0 /0 |
| Clutterbane / `clutterbane` | Absorb Fatigue30 on hit |1000 /10 |
| Racerbeak / `racerbeak` | Damage Fatigue25 on hit |1000 /10 |
| Karpal's Friend / `karpal's friend` | Damage Fatigue35 on hit |1000 /10 |
| Dagoth Dagger / `dagoth dagger` | Absorb Health15 + Absorb Fatigue20 on hit |1200 /12 |

The seven new paid sources each allow100 base contacts before current Enchanting
reductions, through the same authenticated one-debit/native payload/physical
receipt. Standard resistance/absorption and contact Ward/Mirror bypass remain.
Slows use existing strongest-source native markers and physical consumers.
Sunder's intrinsic Impact works independently of charge: common force thresholds,
size/IR/Acrobatics/Guard/exhaustion gates, Power-only artifact knockdown permission,
native1.5s knockdown lease and protection only during the active reaction
(2026-11-06: no post-recovery immunity). Shared UI shows Shock40,
its normal contact cost, and one additional physical Impact paragraph.

Keening and Wind use native constant lifetime and existing pure-stat consumers.
Keening maximum/current Magicka50 is managed by the existing resource ledger for
Player/NPC, including spent pool/current load/unequip. The later ordinary-apparel
connection extends that same resource ledger to bipeds; nonbipeds stay unchanged.
The Fork's private CE is now empty and its old owned Silence source is removed.
Foreign Silence survives equip/unequip/current load and still cancels ordinary
spell preparation/channels through the shared status owner. There is no new
Magicka drain, contact payload, charge, XP or crime. The earlier shared
cancellation fix preserves held Quick/Use edges until actual release/fresh press.

Source scripts/quest identities remain: Sunder/Keening retain Wraithguard damage,
pickup journals and Heart hit sequence; Fork retains its exact quest identity,
with the later Fork-only Netch damage audit replacing the equipped death check.
The public builtin Combat path reaches native `_onHit` once with the successful
physical weapon ID. Artifact/scripted identity rules already protect those
weapons through poison/temper. Solvistapp additionally sets only
`preserveRecordId=true` in existing equipment metadata, retaining normal material/
perk/physical rules. Valbrandr's native `HitOnMe` consumes the last weapon ID and
checks every health decrease; Frost DoT would incorrectly fail this quest.
Only canonical Solvistapp versus exact `draugr_valbrandr` skips its entire paid
enchantment before cost/carrier/delivery. Its one ordinary physical hit still
reaches the unchanged quest. No native quest variables/scripts are patched.
Other damage sources retain the quest's original restrictions.

Cumulative:50 distinct weapons/51 source profiles:41 ordinary paid native contact,
1 paid mental contact,8 constants,1 physical. All forbid disenchanting; existing
count1 startup/load supply includes the new originals. The immutable67-entry
manifest now has32 reviewed overlaps, leaving35 transport-only originals.
Builder totals:309 assignments/144 non-elemental profiles. The three new native
overrides Sunder/Keening/Fork copy their official source fields, preserving TYPE,
WPDT, SCRI and bespoke native Speed/Reach outside the existing handling targets;
only private ENAM and English FNAM in EN change. Other seven existing records
change ENAM only. Production proof confirms530 WEAP per addon, seven ENAM-only
replacements plus three source-preserving overrides/header count+3; all other
bytes/order remain. No prices, physical balance, assets,
museum/TD/OAAB sources, registrations or previous-version migration change.
Restart OpenMW and load/unpause; use fresh generated derivatives.
[Pending native checks](../KNOWN_ISSUES.md#fifth-ten-unique-weapons--native-validation-pending-2026-10-18).

## Fourth ten reviewed unique melee weapons — 2026-10-18

DECIDED / IMPLEMENTED / scoped actual LOAD/contact/CE/AP/defense/UI models and
native binary checks TESTED / native gameplay UNTESTED. User revises three proposals:
Seasplitter has only Damage Fatigue; Airan-Ammu's Axe gets elemental damage
(developer choice Fire25); Fury retains only the proposed Attack Speed10%.
Extend the existing `enchantingMvp.reviewedUniqueMelee` central profile group.
Fixed contact effects below use Touch/area0/duration1s; existing Turn Undead
resolves its own undead eligibility, damage/Fear/level behavior.

| Weapon / exact record | New effect | Reserve / base contact cost |
| --- | --- | ---: |
| Light of Day / `lightofday_unique` | Fire25 + Turn Undead30 on hit |1200 /12 |
| Bloodskal / `bm_nordic_silver_lgswd_bloodska` | Frost35 on hit |1000 /10 |
| Seasplitter / `bm_saber_seasplitter` | Damage Fatigue40 on hit |1000 /10 |
| King's Oath / `king's_oath`, `king's_oath_pc` | Fire40 + Damage Fatigue30 on hit, identical on both forms |1200 /12 each |
| Dagger of Symmachus / `glass dagger_symmachus_unique` | Equipped Attack Speed15% + Resist Magicka10% |0 /0 |
| Blessed Spear / `ebony spear_blessed_unique` | Turn Undead30 on hit |1000 /10 |
| Fury / `fury` | Equipped Attack Speed10% |0 /0 |
| Greed / `greed` | Absorb Magicka25 on hit |1000 /10 |
| Airan-Ammu's Axe / `war_axe_airan_ammu` | Fire25 on hit |1000 /10 |
| Hunter's battleaxe / `bm_hunter_battleaxe_unique` | Equipped nominal Two-Handed Armor Penetration25 percentage points |0 /0 |

Eight paid source profiles (seven distinct weapons; King's Oath has two forms)
each allow100 base contacts before current Enchanting reductions. They reuse the
same empty held selector/private payload and authenticated one-debit contact
receipt, ordinary native magic defenses and contact Ward/Mirror bypass. The
three constants use native equipped lifetime, without contact charges. Symmachus
MR10 is already included by the common native-effect aggregate and90% MR cap;
the humanoid elemental bridge and Creature's existing cap-only behavior stay.
It has no `passive` field and no second resistance ledger bonus.
There is no native Reflect in its replacement. Fury has no damage bonus or old
Blind/skill penalties. Seasplitter has no manual-use channel. Greed's old native
absorption/attribute penalty and the other replaced source effects are removed
from these exact new private enchantments.

Hunter's battleaxe uses the family's ordinary Chop direction, nominal25 with
Normal0.5/Power1 multipliers (12.5/25 percentage points before the common80% AP
cap). It gains no Impact exception. Its generic RU display name remains
«Сев. серебряный боевой топор»; it is separate from Heart-Fang's earlier reviewed
axe. Bloodskal remains one-handed and retains its pickup quest script. Light of
Day retains `lightofdayScript`, including existing7HP/s vampire-owner damage;
that is independent of the new enchantment. Both King's Oath scripts/quest
identity stay. No weapon prices, damage, weight, Speed/Reach, assets, source
scripts or museum/TD/OAAB copies are edited.

Cumulative:40 distinct reviewed weapons/41 flat source profiles:34 ordinary
paid native contact +1 paid mental contact +5 constants +1 physical. The existing
count1 startup/load grant includes all source profiles, including both King's
Oath forms; temporary repeated copies are allowed. The immutable67-entry source
manifest now has26 reviewed overlaps, leaving41 transport-only originals.
Builder totals:305 assignments/140 non-elemental profiles,527 WEAP per addon.
Before/after checks on all three production addons prove exactly eleven ENAM
changes; every other byte/header/order/script/physical field is preserved.
Existing current-save
owners retain payment/provenance/native constant lifetime; no new controller,
registration or old-generated migration. Restart OpenMW, load and unpause; use
freshly generated poison/temper forms.
[Pending native checks](../KNOWN_ISSUES.md#fourth-ten-unique-weapons--native-validation-pending-2026-10-18).

## Third ten reviewed unique melee weapons — 2026-10-18

DECIDED / IMPLEMENTED / scoped LOAD/contact/mental/Impact/UI and native record
models TESTED / user-reported native smoke TESTED (2026-10-18) / detailed native
matrix UNTESTED. User reports the current changes look OK, without enumerating
individual weapon/edge-case checks. Extend the same central
`enchantingMvp.reviewedUniqueMelee` group. Damage/absorption below is fixed over1s,
Touch/area0. Prices, physical weapon fields and earlier twenty profiles remain.

| Weapon / exact record | New effect | Reserve / base contact cost |
| --- | --- | ---: |
| Wings of the Queen of Bats / `axe_queen_of_bats_unique` | Absorb Health20 |1000 /10 |
| Bipolar Blade / `bipolar blade` | Fear power30, immediately followed by Courage15s on the same victim |1000 /10 |
| Mace of Slurring / `mace of slurring` | Damage Magicka40 |1000 /10 |
| Hunter's Spear / `bm_hunterspear_unique` | Volendrung-like physical Impact; no paid magic |0 /0 |
| Spear of the Snow Prince / `steel spear snow prince` | Frost35 |1000 /10 |
| Heart-Fang's unique Nordic silver axe / `bm_axe_heartfang_unique` | Frost40 |1000 /10 |
| Gravedigger / `gravedigger` | Absorb Health20 + Damage Fatigue30 |1200 /12 |
| Stormfang / `nordic claymore_stormfang` | Shock35 |1000 /10 |
| Rammekald / `warhammer_rammekald_unique` | Frost30 + Damage Fatigue20 |1000 /10 |
| Frostgore / `bm frostgore` | Frost25 |1000 /10 |

The nine paid profiles allow100 base contacts before existing Enchanting cost
reductions. Ordinary damage retains native resistance/absorption and contact
Ward/Mirror bypass. The Heart-Fang record retains its existing generic display
name; ordinary Nordic silver axes are not enrolled. No TD/OAAB or museum copies.

Bipolar uses one authenticated paid receipt and the existing victim-local
Illusion owner, with no native generic damage carrier or native Fear/Rally ENCH
rows. Its held selector and paired logical payload are empty. Fear has fixed
power30 and fallback duration15s; MR reduces its level ceiling and absorption
resolves once. Absorption restores authored contact cost10 through the common
`spellAbsorptionReturn.magickaPerCost`, once. Courage is beneficial, receives no
hostile defense or level check, and is attempted even when Fear fails. Both
effects target the struck living NPC/Creature; the existing Player/self/dead/
nonliving exclusions remain. No skill/empower scaling, Magicka payment, school
XP or additional Illusion crime; normal weapon assault retains its own rules.

The user's explicit timing is Fear then Courage in the same contact, without an
intentional delay. Only confirmed native Courage removes owned active/queued
Fear; failed/pending Courage does not fake a cure, and foreign sources survive.
Existing Courage blocks further Fear while active. Existing strongest-source
rules still apply, including stronger Courage rejecting a shorter refresh and
the shared Calm/Fear/Frenzy control slot. Fear can therefore be visually
unnoticeable. Paired deferred additions preserve Fear-before-Courage order even
while retiring an earlier control; current save/load resumes accepted weapon
deferred owners without replaying payment, defenses or effects. Other spell
deferred-load rules are unchanged.

Hunter's Spear aliases Volendrung's intrinsic Impact config: stagger force1.5
and knockdown force1.5. Power attacks obtain the same artifact knockdown
permission, subject to ordinary force/size/IR/Acrobatics/exhaustion/Guard/death
gates; ordinary attacks do not gain that permission. Shared thresholds remain
1 for stagger/2 for knockdown and native knockdown lease1.5s. Since2026-11-06,
physical protection ends with native recovery, without extra immunity.
Its spear subtype/Thrust AP stay. An empty private ConstantEffect
selector retires old magic; `trigger='physical'` creates no charge or hit payload.

Current cumulative status:30 reviewed profiles (26 ordinary paid native contact,
1 paid mental contact,2 constants,1 physical). All remain non-disenchantable;
the existing startup/load group grants one of each. The immutable67-entry source
manifest has21 reviewed overlaps, leaving46 transport-only originals. The native
builder remains299 assignments/134 non-elemental profiles and527 WEAP per addon;
all three production addons differ from the preceding batch only in these ten
ENAM links. Restart OpenMW, load and unpause; use newly generated derivatives.
Existing current-save owners are retained, with no old-generated migration,
new script registration, dependency edit or native Reflect.
[Pending native checks](../KNOWN_ISSUES.md#third-ten-unique-weapons--native-validation-pending-2026-10-18).

## Second ten reviewed unique melee weapons — 2026-10-18

DECIDED / IMPLEMENTED / scoped LOAD/contact/shared-payment/Ward/UI and native
record models TESTED / native gameplay UNTESTED. The user revises seven proposed
powers to elemental contact damage; the three unchanged proposals remain.
Extend `enchantingMvp.reviewedUniqueMelee` in the same central profile file.
All damage/absorption magnitudes below are fixed over1s, Touch/area0; duration
exceptions are explicit. Existing prices and physical handling remain.

| Weapon / exact record | New effect | Reserve / base contact cost |
| --- | --- | ---: |
| Spear of Bitter Mercy / `spear_mercy_unique` | Shock30 on hit; held item-casting reflects projectiles with100WP |1500 /10 |
| Shimsil / `we_shimsil` | Frost20 on hit |800 /8 |
| Illkurok / `we_illkurok` | Shock25 on hit |1000 /10 |
| Stormforge / `we_stormforge` | Shock30 on hit |1000 /10 |
| Conoon Chodala's Axe / `conoon_chodala_axe_unique` | Fire25 on hit |1000 /10 |
| Airan-Ahhe's Spirit Spear / `airan_ahhe's_spirit_spear_uniq` | Frost25 on hit |1000 /10 |
| Widowmaker / `widowmaker_unique` | Fire30 on hit |1000 /10 |
| Temreki, Shackler of Souls / `we_temreki` | Soultrap15s + Absorb Fatigue25 on hit |1200 /12 |
| Black Hands Dagger / `daedric dagger_mtas` | Absorb Health15 + movement slow20%/3s on hit |1200 /12 |
| Ane Teria's Mace / `ane_teria_mace_unique` | Movement slow20% + attack slow15%, both5s on hit |1000 /10 |

The selected Fire/Frost elements and all numerical tuning are provisional
developer balance choices. The nine ordinary contact pools permit100 paid
contacts before existing Enchanting reductions. The slows reuse the existing
pure physical-slow carriers/strongest-source consumers, without native Blind,
permanent attribute damage, chance rolls or Paralysis. Temreki reuses the common
Soultrap-first/native magic-before-physical receipt. Standard magic resistance/
absorption and contact Ward/Mirror bypass retain their existing rules.

Bitter Mercy is the first reviewed generic contact+held-channel hybrid. Its
`staffTest.bitterMercy` profile aliases the same reviewed identity/reserve and
uses Chrysamere's fixed Mirror power100WP, recharge100WP/s,0 physical DR, with
30 charge/s paid as3 per0.1s. It has no healing, resistance passive or summon.
Protection starts from0, respects the existing recharge pause/break, and returns
only successfully blocked supported magical projectiles. No native Reflect is
registered or applied. Existing unsupported projectile/NPC-provider limits stay.

Staff LOAD exclusively owns its inert held Self CastOnUse selector at cost3;
the contact registrar creates only its paired Shock payload at cost10. Both LOAD
orders are covered. Exact original/private ENCH and registered poison/temper
origins retain both powers; foreign or malformed marker sources do not qualify.
The existing staff charge reader quotes3 for channel packets despite logical
recharge/contact effects quoting10. GLOBAL is the sole charge writer; hybrid
cancellation refunds only its own packet against the current pool, preserving
intervening contact debits and current-save receipts. Releasing the button,
menu, unequip/source loss, empty/unavailable payment, inactivity or Ward break
ends reflection. Load resets the channel with no auto-resume, charge refill,
Magicka cost, school XP, healing or second Ward pool.

Shared RU/EN tooltips display Shock and reflection together,30 charge/s and the
perk-adjusted contact quote separately, with the same reserve. Existing Scourge
per-use hybrid formatting remains. Other nine items have no manual-use power.
All twenty reviewed uniques remain protected from learning and are included
automatically by the existing startup/load group grant at count1. Repeated test
copies are allowed; no new grant checks/ledger or charge setup was introduced.

The immutable67 original-source manifest remains unchanged. Eleven reviewed
records now overlap it, leaving56 transport-only originals and20 reviewed
profiles. Native builder total:299 assignments/134 non-elemental profiles.
All ten new identities already existed in the three addons: exactly10 ENAM-only
replacements,527 WEAP per addon, no added records or other byte/order/header
changes. Original masters and dependencies remain read-only. Current save/load
uses existing provenance/payment/channel owners; no old-generated migration.
Full OpenMW restart required, followed by load/unpause for the test supply.
[Native checks](../KNOWN_ISSUES.md#second-ten-unique-weapons--native-validation-pending-2026-10-18).

## Ten reviewed unique melee weapons — 2026-10-18

DECIDED / IMPLEMENTED / scoped actual LOAD/contact/payment/passive/UI and native
record models TESTED / native gameplay UNTESTED. User approves the proposed ten
profiles, replacing the Crescent proposal with extra armor penetration and
adding very low Skull Crusher weight. Numerical owner:
`balance.enchantingMvp.reviewedUniqueMelee`, imported from
`scripts/Requiem/unique_melee_enchantments.lua`. Values are provisional balance,
not FINAL. Existing prices remain unchanged.

This section records the first batch. The latest batch section above owns the
current cumulative counts; the first ten's effects and balance are unchanged.

| Weapon / exact record | New effect | Charge / base contact cost |
| --- | --- | ---: |
| Trueflame / `nerevarblade_01_flame` | Fire40 for1s on hit |1000 /10 |
| Hopesfire / `sword of almalexia` | Shock40 for1s on hit |1000 /10 |
| Mace of Aevar Stone-Singer / `bm_mace_aevar_uni` | Frost30 + Damage Fatigue20 for1s on hit |1000 /10 |
| Veloth's Judgement / `daedric warhammer_ttgd` | Fire25 + Turn Undead20 for1s on hit |1200 /12 |
| Cleaver of St. Felms / `cleaverstfelms` | Absorb Magicka25 for1s on hit |1000 /10 |
| Magebane / `glass claymore_magebane` | Damage Magicka60 for1s on hit; equipped Resist Magicka15% |1000 /10 |
| Daedric Crescent / `daedric_crescent_unique` | Equipped Two-Handed Armor Penetration25 percentage points; Slash direction |0 /0 |
| Skull Crusher / `warhammer_crusher_unique` | Equipped Attack Speed15%; actual and logical weight1.0 |0 /0 |
| Umbra Sword / `longsword_umbra_unique` | Soultrap15s + Absorb Health15 for1s on hit |1200 /12 |
| Stendarr's Hammer / `stendar_hammer_unique` | Damage Fatigue50 + Turn Undead20 for1s on hit |1500 /15 |

Eight contact profiles use the existing empty held CastOnUse selector/private
payload, exact source/origin authentication, one paid contact receipt and normal
magic defenses. Magnitudes are fixed, area0, Touch; Soultrap is applied first.
Turn Undead is the existing `requiem_turn_undead_weapon` marker: resolved power20
before defense reduction, damage to undead through its current multiplier and
Fear only at or below the resolved power's level limit. Ward/Mirror do not intercept contact.
Each pool allows100 paid contacts before existing Enchanting cost reductions;
Avoidance is free, while a confirmed contact may pay even if magic defenses
negate its effect. Existing Guard-zero/contact rules remain.

The two equipped powers use native ConstantEffect lifetime with existing pure
stat carriers/consumers, without charge payment. Crescent follows normal
mode/cap rules and has an explicit Slash direction override: its nominal25
contributes12.5 percentage points on a Normal Slash or25 on Power Slash, before
other AP and the80% cap. Thrust/Chop gain no ordinary directional AP. The override
is centralized in its reviewed profile and resolved by `weapon_specializations`
for both Combat and the inventory/crafting AP rows, including registered poison/
temper origins. Other greatswords and museum copies keep the family direction;
weapon type, subtype and perk eligibility remain unchanged. No new armor formula.
Skull Crusher retains its original native BluntOneHand type. Its weight1 is
shared by the native WEAP and existing logical unique override, without Feather.
Magebane extends the existing equipped artifact resistance ledger for player,
NPC and creature, including caps, unequip and current save/load. Its passive
works at zero charge and appears as a separate constant row in the shared
RU/EN tooltip; it is not part of the paid payload.

All ten explicitly forbid disenchanting, including authenticated poison/temper
forms. Review applies only to these exact original records: museum `_x` copies,
earlier Trueflame quest stages and other TD/OAAB weapons are not enrolled.
The original67-entry source manifest remains immutable; reviewed profiles win
over its7 overlapping records. Effective native builder families now include60
transport-only originals and10 reviewed uniques, with293 isolated ENCH assignments.
Each of the three addons has527 WEAP records:9 existing records change ENAM only;
Skull Crusher adds one source-preserving override with weight1 and its private
ENAM (plus the original English name in EN). Physical damage, Speed/Reach,
scripts/assets/quest flags and unrelated record bytes/order remain unchanged.

Current save/load reuses existing receipt, provenance and resistance owners;
there is no migration of old generated records. Full OpenMW restart and fresh
generated derivatives are required for native validation.
[Pending checks](../KNOWN_ISSUES.md#ten-reviewed-unique-melee-weapons--native-validation-pending-2026-10-18).

Follow-up: the existing developer startup/load staff→bow/melee handshake now
issues one original copy of each reviewed profile, controlled by
`enchantingMvp.reviewedUniqueMelee.testGrantCount=1`. Repeated temporary copies
are allowed; no new grant ledger, charge initialization or grant tests. Lua
syntax checked; native inventory issuance UNTESTED. Restart OpenMW and load the
test save, or start a new test game and confirm the profile.

## Created bow and crossbow physical identity — 2026-10-18

IMPLEMENTED / actual GLOBAL→metadata→Combat/current-save models TESTED / native
creation/UI gameplay UNTESTED. New player-enchanted bows/crossbows now register
committed base provenance in the existing `crafted` save table and
`RequiemEnchantingOrigins` projection. The shared equipment resolver inherits
only material, rangedClass and logical weight for authenticated Generated ranged
weapons with exact registered ENCH and matching base native type. Registered
poison/temper origins compose normally. The generated record identity and price
remain its own; native strike effects and payment retain their existing owner.
Other melee/apparel metadata and unknown-source fallback rules are unchanged.
Current-version save/load restores the same projection without charge refill;
there is no old-generated-record migration. Test newly enchanted weapons.
[Timing and corrections](COMBAT.md#bow-and-crossbow-timing-audit--2026-10-18).

## Unified melee on-hit enchantments — 2026-10-18

DECIDED / IMPLEMENTED / scoped source/UI/payment/save models TESTED / native
gameplay UNTESTED. All231 static native melee on-hit sources now use the same
Requiem contact owner:111 elemental+52 standard+Molag Bal+67 remaining official
weapons. Four previously owned artifact profiles (Goldbrand, Eltonbrand, Razor,
Scourge) retain their explicit rules. The67 are transport-only conversions;
their current effects and balance remain for a later user-directed redesign.
They include ordinary/unique/expansion/museum forms, not a new TD/OAAB batch.
The later ten-weapon review above supersedes the balance/links for7 of these67;
60 retain their original transport-only profiles. Counts below describe this
initial conversion, before that review.

`melee_on_strike_sources` is the explicit source-authenticated67-entry manifest;
private ENCH links isolate shared original enchantments. The existing native
builder now owns290 assignments (223 prior+67), adding5 missing official WEAP
overrides per addon. Existing WEAP bytes, including Speed/Reach/names, are
preserved except the enrolled67 ENAM links. All3 addons contain526 WEAP records.
Only Requiem addons change; original masters/mods remain read-only.

Native auto-on-strike is disabled by empty private CastOnUse selectors on held
weapons. Empty rows make native AI manual-use rating zero. Paired private ENCH
retains generic real effects for native resistance/absorption, Soultrap,
attribute/skill variants, Self/area, tooltips and existing learning rules. The
existing manual-use guards reject these contact records for player/NPC. Original
effect values/reserves/costs are retained; skill-independent Requiem payment and
existing Enchanting perk reduction quote the same cost in UI/recharge.
Ward/Mirror cannot intercept weapon-contact magic; artifact exceptions remain.

The40 original autocalc sources retain immutable raw provenance in the manifest.
At LOAD the shared pure `native_enchantment_values` computes their original
Strike capacity and freezes it into explicit private ENCH, autocalc disabled.
This prevents native CastOnUse capacity/HUD/automatic-recharge clamping to the
smaller Use pool. Native ENDT cost is integer; runtime payment/UI quote keeps
the original fractional formula through exact private source IDs. No reserve
or effect rebalance is implied by this required transport correction.

The shared source provides logical real effects to learning/recharge/tooltips.
GLOBAL creates a saved generated payload WEAP RECORD lazily per payload ENCH; it
creates no inventory/world carrier object. Native activeSpells uses that record
and the exact real source item, with its localized name.

Created melee strike plans author the same empty-selector/private-payload pair.
Existing crafted
save entries retain the paired ENCH IDs and publish read-only
`RequiemEnchantingOrigins.origins/kinds/enchantments/payloads`; only
authenticated `kind='weapon'` can enroll, never a generated casting staff.
Generated Bound melee perk ENCH uses the same generic effects at zero charge cost,
authenticated by `RequiemBoundWeaponRecords`, a projection of the existing Bound
save owner. Exact private ENCH and registered poison/temper origins are required;
borrowing a name or enchantment never grants artifact/free-Bound behavior.
Created/Bound ranged, casting staffs, constants and channel/activation powers
retain their existing routes. Bound items remain protected from learning.

One confirmed post-Avoidance contact owns one terminal debit and suspends the
same physical hit until its magic is queued first. Generic Soultrap precedes
all other native effects in one application per recipient; physical resumes
after two positive unpaused updates. Pending stages/receipts survive current
save/load; generic native magic is not requeued. No old-save migration.
[Combat contract](COMBAT.md#native-melee-release-time-target-selection--2026-10-18),
[pending native checks](../KNOWN_ISSUES.md#native-melee-target-is-selected-before-strike-contact--2026-10-18).

Older sections below describing native CastOnStrike transport are historical
and superseded by this section; their approved effect/balance decisions remain.

## One-handed Reach adjustment — 2026-10-18

DECIDED / IMPLEMENTED / focused native/metadata/generated/tempo models TESTED /
native gameplay UNTESTED. User requests slightly longer one-handed reach after
the half-Reach experiment. Add0.10 to all11 managed one-handed profiles:
dagger/tanto0.40→0.50, shortsword/wakizashi0.45→0.55, other1H0.50→0.60.
Keep the8 two-handed profiles, native Speed and player phase timings unchanged.
Central config, main/RU/EN native records and newly generated melee derivatives
share the new targets through the existing handling owners. Scope, dependencies
and save behavior stay unchanged. Full restart and native contact/AI checks
remain; use new generated test weapons. [Current table](#approved-subtype-values--2026-10-18).

## Half-Reach melee experiment — 2026-10-18

DECIDED / IMPLEMENTED / focused native/metadata/generated/tempo models TESTED /
native gameplay UNTESTED. User requests an experimental50% reduction after the
Volendrung wall-contact observation. At this initial stage all19 profiles used half
their previous Reach, across the same518 native identities in main/RU/EN and
newly generated melee derivatives. Speed ratings, native Speed and all player
phase timings stay unchanged. The later one-handed adjustment above supersedes
the11 one-handed values. See the baseline/current columns in the
[subtype table](#approved-subtype-values--2026-10-18).

Only centralized `combat.meleeHandling.profiles.*.reach` and the rebuilt native
Reach fields change. No scope expansion, global combat-distance edit, dependency
patch or old-generated-record migration. Full OpenMW restart and new generated
test weapons are required; actual wall/actor contact remains to be checked.

## Melee subtype handling applied — 2026-10-18

DECIDED / IMPLEMENTED / scoped native/parser/controller/metadata/generated-record
models TESTED / native gameplay UNTESTED. The user accepts the table below,
including separate long spears. All three owned addons now contain518 managed
melee WEAP records (455 official+55 curated external+8 cursed), plus3 previously
managed bows. Add290 missing overrides per addon; preserve the existing records'
bytes except WPDT Speed/Reach. New EN records use235 explicit original English
names and55 existing external ASCII names. Original masters and external mod
files are read-only; prices/damage/assets/scripts/enchantments/flags/loot stay.

`combat.meleeHandling` is the central numerical owner for19 profiles and9 native
animation-family anchors. `equipment_weapon_handling` is an exact518-ID handling
map, shared by the existing lazy static-data owner. No runtime naming/model or
material inference enrolls other weapons. Twenty bespoke/ambiguous official
forms and1267 other external melee records retain their prior handling.

The shared helper computes native Speed from native family anchor*target rating/
family rating. Existing Attack Tempo derives all6 phase durations inversely
from that same rating ratio; namespaced managed keys preserve the original9
coarse fallbacks for other weapons. Normal minimum release, Power threshold/
auto-release, release snapshots, movement/Sprint gates and independent native
Power follow visuals/mechanical recovery remain with the existing controller.
Perks, pure haste and slow apply once; NPCs use native Speed without a second
handling animation multiplier. Reach is shared by native records and resolved
weapon metadata, including poison/temper/cursed versions.

All12 generated Bound melee forms set draft Speed/Reach from the same helper;
the existing Bound classifier supplies their handling identity. Ranged Bound
forms are unchanged. Ordinary created melee weapons extend existing enchanting
`crafted` save entries with authenticated `kind='weapon'/recordId/baseId` after
successful item/soul consumption. A read-only `RequiemEnchantingOrigins` projection
is rebuilt on current load/new game/committed creation. Staff publication remains
staff-only. Equipment consults this origin only for handling, preserving the
prior generated price/material/damage/weight/canonical-ID behavior. No new saved
owner or migration; existing generated records/cache keep current-save behavior.

Rebuild/check workflow: [DEVELOPMENT](../DEVELOPMENT.md#melee-handling-and-native-weapon-overrides).
Full OpenMW restart required. Freshly generated weapons are the balance-test
baseline; no conversion of previous-version generated records is implemented.
[Native gameplay checklist](../KNOWN_ISSUES.md#melee-subtype-handling--2026-10-18).

Native observation2026-10-18: logs confirm Volendrung selects managed
`handling:warhammer2H` at rating0.60. Wall-only screenshots054/055 expose a
[visual contact gap](../KNOWN_ISSUES.md#volendrung-wall-contact-visual-gap--2026-10-18).
Actual actor damage distance and other families remain gameplay UNTESTED;
the accepted handling values are unchanged by this diagnosis.

## Melee Speed/Reach audit — 2026-10-18

Pre-normalization audit snapshot. DECIDED: original+explicit craft-gap-fill scope and future uniform base values
per construction subtype, followed by explicitly chosen item exceptions.
Audit artifacts IMPLEMENTED / source-count, whitelist, partition and independent
outlier reconciliation TESTED / normalization NOT IMPLEMENTED / gameplay UNTESTED.
No weapon records, runtime classifications, balance or attack timings changed.

The active native record snapshot contains475 official melee records and55
curated craftable external bases (30 OAAB/25 TD). The latter require both
supported/craftable manifest membership and an actual smithing recipe. All other
TD/OAAB weapons are excluded. Eight Requiem cursed copies preserve their source
parameters and are excluded as independent items. Native loaded overrides have
not changed original Speed/Reach. Earlier official-vs-all-mod ranges are different
cohorts, not before/after Requiem balance values.

Use162 ordinary crafted bases (107 official+55 external), each counted once,
to find the reference pair for18 ordinary subtypes. This is an observed modal
pair, not an approved future target. There are27 craft-base deviations and78
deviating WEAP records, including4 museum copies (74 records after those copies
are removed). Another20 records in12 special construction groups have no
ordinary craft baseline. There are34 same-NIF/native-type differences, a separate
comparison which also catches items that match the overall subtype mode.

Data snapshot (2026-10-18, coefficients, not attacks/second or world metres):

- [18-subtype summary and reference shares](../data/melee_speed_reach_audit_20261018/subtype_summary.csv).
- [All530 included records, source/craft flags and audit-only subtype evidence](../data/melee_speed_reach_audit_20261018/included_weapons.csv).
- [All78 deviations, including individual enchanted/museum versions](../data/melee_speed_reach_audit_20261018/outliers.csv).
- [34 same-model/native-type differences and their exact craft anchors](../data/melee_speed_reach_audit_20261018/same_model_differences.csv).

Audit-only evidence refines ambiguous runtime fallbacks without changing gameplay:
e.g. OAAB Glass Dai-Katana, Stormforge's halberd model and unique blades. Keep
Skullcrusher's native one-handed/warhammer-model conflict and bespoke forms
separate. Trueflame versions have Speed1.35/1, real/fake Sunder1.5/1.3, and
Frostgore/ordinary Riekling lance1/1.3, all Reach1. Long spears currently share
the runtime spear profile; a dedicated long-spear subtype remains undecided.

Maces have several ordinary speeds (modal1.3/Reach1 is only5 of12 craft bases;
1.5/1 accounts for4). Staff Reach1.8 versus1.5 splits4/3 ordinary bases. Neither
is a single accidental outlier. Fourteen enchanted shortswords use Speed2.5
versus2 for the identical base model. Six Dwemer/Ebony mace variants use1.3
versus1.5 for that same model. Exact names/IDs remain in the linked CSVs.

Player Attack Tempo currently uses nine native-type timing profiles; individual
`record.speed` is diagnostic context rather than its phase-duration input.
Native NPC timing still consumes native Speed. Native Reach is the physical
contact input; it matches logical metadata in the audited snapshot. The recent
constant Attack Speed enchantments are additional bonuses, not base Speed edits.
Future normalization must account for these consumers; this audit makes no
subtype-specific tempo implementation or target-value decision.

### Approved subtype values — 2026-10-18

User requests values close to the originals, with somewhat shorter daggers and
short swords and longer claymores/two-handed axes. The general direction is
DECIDED; the user subsequently accepted these numbers and the19th long-spear
profile. IMPLEMENTED / scoped models TESTED / gameplay UNTESTED. The later
Reach experiment, including the later one-handed adjustment, is active in the final column; the preceding column
retains the approved baseline for comparison. Use Skyrim Requiem-like relative cadence and retain the ordinary
Morrowind subtype ordering where useful. Speed here is a normalized target
rating (straight one-handed sword=1), not native Morrowind WPDT Speed and not
attacks/second. Reach uses the existing Morrowind coefficient scale, not Skyrim's
post-Reqtificator values. Native NPC playback and existing player phase timings
are calibrated in their current owners as described above.

Implementation constraints: do not copy these ratings into native WPDT Speed
(e.g. native dagger2.5 to rating1.3 is not an equivalent change). The former
diagnostic `attackTempo.*.speedRating` now supplies the family anchor to the
existing controller's subtype conversion; phase seconds remain explicit. Rating1.3
does not currently promise exactly30% more attacks per second. Native Reach and
the authoritative equipment metadata Reach must be updated together, since
metadata can override the native value. Preserve the current single composition
of perks/pure Attack Speed/physical slow and decoupled Power recovery handling.

| Construction subtype | Approved speed rating | Baseline Reach | Active experiment Reach |
| --- | ---: | ---: | ---: |
| Dagger | 1.30 | 0.80 | 0.50 |
| Tanto | 1.25 | 0.80 | 0.50 |
| Shortsword | 1.15 | 0.90 | 0.55 |
| Wakizashi | 1.20 | 0.90 | 0.55 |
| Straight one-handed sword | 1.00 | 1.00 | 0.60 |
| Broadsword | 0.95 | 1.00 | 0.60 |
| Sabre/scimitar | 1.05 | 1.00 | 0.60 |
| Katana | 1.10 | 1.00 | 0.60 |
| Club | 0.90 | 1.00 | 0.60 |
| Mace | 0.80 | 1.00 | 0.60 |
| One-handed axe | 0.90 | 1.00 | 0.60 |
| Claymore | 0.75 | 1.50 | 0.75 |
| Dai-katana | 0.80 | 1.50 | 0.75 |
| Two-handed axe | 0.70 | 1.50 | 0.75 |
| Two-handed warhammer | 0.60 | 1.50 | 0.75 |
| Staff | 0.85 | 1.80 | 0.90 |
| Spear | 0.85 | 1.80 | 0.90 |
| Halberd | 0.80 | 1.80 | 0.90 |
| Long spear (three curated OAAB records) | 0.80 | 2.00 | 1.00 |

The baseline shortened ordinary daggers/tantos by20% and shortswords/wakizashi by10%.
It extends modal claymore/dai-katana/two-handed axe Reach from1 to1.5 while
preserving warhammer1.5 and ordinary staff/spear/halberd1.8. The user also accepts
separating the three curated OAAB long spears from ordinary spears at
speed0.80/Reach2.00. No other external weapon is inferred into this subtype.
Material and ordinary enchantment do not change the subtype base;
special item exceptions remain for a later explicit pass. The active experiment
first halved every baseline Reach, then added0.10 to all one-handed profiles,
without changing speed.

## Final twelve ordinary melee sources and Attack Speed — 2026-10-17

DECIDED / IMPLEMENTED / scoped native-source/LOAD/PLAYER/GLOBAL/pure-consumer/
preservation models TESTED / native gameplay/UI UNTESTED. User assigns all12
remaining ordinary original Morrowind melee sources; none remain undecided in
this reviewed ordinary melee pool.38 special/quest/artifact sources remain separate.

| Source | New effect | TEST power / reserve / base cost |
| --- | --- | --- |
| Glass Netch Dagger, Imperial Netch Blade | Fire on strike,1s | 15 /600 /6 |
| Iron Spider Dagger, Steel Spider Blade | Fire on strike,1s | 10 /400 /4 |
| Steel Jinkblade of the Aegis | Damage Stamina on strike,1s | 20 /800 /8 |
| Merisan Club | Damage Stamina on strike,1s | 10 /400 /4 |
| Steel Broadsword/Claymore of Hewing, Dagger of Swiftblade, Spear of Impaling Thrust, War Axe of Deep Biting, Warhammer of Smiting | Constant Attack Speed while equipped | +10%,no charges |

Six damaging profiles extend existing `enchantingMvp.standardMelee` (52 total).
Netch/Spider replace direct Damage Health with fixed Fire,area0. Aegis's mixed
Paralysis + Self Fortify Attack becomes only Damage Stamina; Merisan's manual
Self Restore Fatigue becomes native Touch strike. Exact original ENCH/effect/
range/type evidence is recorded, preserving source case `netch Venom_en`.
Existing native resistance/absorption/payment/learning owners retain their rules.

`enchantingMvp.constantMelee` holds6 explicit source profiles and the central
TEST `attackSpeedPercent=10`. They replace original Self Fortify Skill7/30s use
payloads with private native ConstantEffect Self `requiem_fortify_attack_speed`,
fixed10,duration0,charge0,cost0. Original skill IDs5/5/22/7/6/4 are authenticated
by the builder. The optional trigger clarification uses the stated recommended
constant default. Native lifetime follows equipment, including when sheathed;
no separate effect modifier/timer/input or saved ledger is introduced.
The existing pure reader sums the bonus with racial/general attack-speed
percentages, and existing player Attack Tempo/NPC animation consumers compose
that percentage once with perk multipliers and physical slow. Player normal/
Power timing phases accelerate; NPC native physical attacks share it. No native
accuracy/skill benefit, Hand-to-Hand, spellcast or locomotion acceleration.

All12 sources teach their existing/new archetype through ordinary PLAYER/GLOBAL
learning. The6 haste sources use exact private ENCH plus original/registered
poison/temper identity and strict native CE/Self/duration0/fixed-magnitude payload
checks; foreign copies/mismatched payloads are denied without consumption.
New weapon-only `attack_speed` metadata declares `weaponTrigger='constant'`.
Shared partial selection and authoritative creation reject any mixed constant/
strike pair, even before item/soul selection or with forged dual requests. PLAYER
effect rows and preview show the constant trigger. Existing GLOBAL native record
creation already supports Self ConstantEffect WEAP and remains unchanged.
Crafted strength follows existing capacity/soul/dual formulas (100-budget→10%,
200→20%, existing maximum power50), not the found10% value. Native recharge is
unavailable at zero reserve. Current native generated-record save/load and learned
knowledge owners are reused; no migration or transient resume owner. RU/EN names
are present; the pure effect remains hidden from native crafting menus.

The existing builder adds exactly12 WEAP links per addon (223 assignments),
returns the same4-tuple API with58 combined source profiles (52 strike+6 constant),
and validates explicit original skill IDs while retaining default Skill/Attribute
-1 for other sources. All preceding record bytes/order/masters and original
physical fields/prices/assets/scripts/flags/loot/shared ENCH are preserved.
Only12 manual rows change:173 reviewed (163 allowed/10 denied),663 pending.
No test grants, source ESM/external edits, new registrations, commit or ZIP.
Existing native ordinary strike Avoidance/Enchant-cost/refund limits remain.
[Native checks](../KNOWN_ISSUES.md#final-twelve-ordinary-melee-sources-and-attack-speed--2026-10-17).

## Remaining ordinary damaging CastOnUse weapons — 2026-10-17

DECIDED / IMPLEMENTED / focused native-source/builder/preservation, LOAD and
actual PLAYER/GLOBAL models TESTED / native gameplay/UI UNTESTED. User authorizes
clear damaging manual-use sources to use the already approved strike mappings.
A full original-source scan, excluding current reviewed assignments, finds
exactly6 such ordinary melee weapons; no additional ordinary manual resource
damage/drain/absorption source is pending.

| Source | Original ENCH / payload | Fixed new Touch strike | Reserve / base cost |
| --- | --- | --- | --- |
| Iron Viperaxe, Viperblade, Vipercleaver, Vipermauler | `viper_enu`: Poison5–9,5s,Touch | Damage Stamina5,1s | 200 /2 |
| Steel Poisonsword | `poisonbloom_en`: Poison3–6,1s,Target,area10 | Damage Stamina10,1s | 400 /4 |
| War Axe of Wounds | `wound_enu`: Drain Health1–10,1s,Target | Fire15,1s | 600 /6 |

All are native CastOnUse originals and now use native CastOnStrike,area0. Central
`standardStrikeProfile` accepts an explicit source cast-type override; the
previous35 helper-created Strike profiles keep their default. The6 new entries
record exact source ENCH/effect/type evidence and reuse weak/cruel/dire balance
tiers. Existing learning/creation/recharge owners authenticate exact original or
registered poison/temper identity plus expected private ENCH/payload. Each source
teaches Damage Stamina or Fire; source magnitude is not inherited when learning.
No new effect, delivery/payment/defense owner or localization key is introduced.
Ward/Mirror remains projectile-only and native resistance/absorption retains
ordinary strike rules; pre-Lua Avoidance/native Enchant-cost/refund limits remain.

The existing builder adds exactly6 WEAP links per addon (211 assignments), with
all earlier bytes/order preserved and only header count+6. Preserve original
physical fields/prices/assets/scripts/flags/masters/loot and shared ENCH, with
authored original EN names. Only6 manual review rows change:161 reviewed
(151 allowed/10 denied),675 pending. `standardMelee` has46 profiles.

Remaining ordinary melee sources:12 (4 direct Health-damage netch/spider,
6 Self Fortify Skill, Merisan Club Self Restore Fatigue and mixed Aegis), plus
38 special/quest/artifacts. No grants, old-save item migration, source ESM or
external edits, commit or ZIP.
[Pending native checks](../KNOWN_ISSUES.md#remaining-ordinary-damaging-castonuse-weapons--2026-10-17).

## Two Turn Undead blades and held Water Spear — 2026-10-17

DECIDED / IMPLEMENTED / focused source/LOAD/authority/channel models TESTED /
native gameplay/UI UNTESTED. User approves these three exact ordinary original
Morrowind weapons, extending the previous pass beyond its Strike/non-Self filter.

| Weapon | Former payload | New behavior | Reserve / cost |
| --- | --- | --- | --- |
| Steel Blade of Heaven / `steel blade of heaven` | Self Levitate, manual use | Turn Undead on strike20,1s | 800 /8 per native strike |
| Saint's Black Sword / `saint's black sword` | Self Restore Fatigue + Restore Health, manual use | Turn Undead on strike20,1s | 800 /8 per native strike |
| Water Spear / `water spear` | Self Water Breathing100s on strike | Water Breathing only while holding Weapon Casting | 300 /2 per second |

Both blades extend `enchantingMvp.standardMelee` (40 profiles) with exact original
ENCH/effect/range/type evidence. Their private Touch CastOnStrike payload uses
existing `requiem_turn_undead_weapon`: only undead take baseline20 magic damage;
level<=20 flee for6s. Native resolved marker power handles resistance/absorption
once, and Ward/Mirror remains projectile-only. Both sources teach `turn_undead`
through the existing authenticated learning/creation/recharge owners.

Central `staffTest.waterSpear` appends one exact held profile (56 profiles,
53 original records,32 staff roster unchanged). It shares the existing0.6s
Weapon Casting preparation, Self `eqcastr` hold, GLOBAL-only charge ledger and
0.5s prefetch/paid packets. The existing `requiem_alt_water_breathing` provider
accepts the authenticated item source in weapon stance and adds only +1 native
`waterbreathing`. It consumes no Magicka, reads no school skill and awards no XP.
The ordinary spell/scroll preparation, stance and costs stay with their owners.
Release, source loss, menu, death/incapacitation, animation interruption, empty
charge and inactivity stop the effect. Current-save cleanup removes the saved
owned native contribution without resuming transient input; unrelated breathing
sources survive. Registered poison/temper source IDs resolve to original metadata.
The private inert Self selector replaces the old timed strike effect and has
RU/EN held-use descriptions and live charge/s UI. Water Breathing has no approved
transferable weapon archetype; the channel source has an explicit deny policy.

The native builder adds exactly3 WEAP links in each addon (205 assignments),
validates original source facts and preserves earlier record bytes/order,
physical fields/prices/assets/scripts/flags/masters/loot and shared ENCH. Manual
review now has155 rows (145 allowed/10 denied),681 pending; only these3 rows
change. Remaining ordinary melee proposals:18, plus38 special/quest/artifacts.
No new grants, dependency edits, ZIP, commit or old-save item migration.
[Pending native checks](../KNOWN_ISSUES.md#two-turn-undead-blades-and-held-water-spear--2026-10-17).

## Approved victim-only on-hit replacements — 2026-10-17

DECIDED / IMPLEMENTED / native-source/builder/preservation, LOAD and actual
PLAYER/GLOBAL models TESTED / native gameplay/UI UNTESTED. User restricts this
pass to ordinary original melee weapons whose source ENCH already triggers on
strike and has no Self effects. Of the39 filtered proposals,35 receive the
explicitly selected replacements;4 netch/spider direct Health-damage sources
remain unchanged and undecided.17 manual/Self/mixed ordinary sources, all
unique/quest/special items, ranged/ammunition/thrown and TD/OAAB are excluded.

| Source family | Count | New native Touch strike | Power / reserve / base cost |
| --- | ---: | --- | --- |
| Iron Viper (`viper_en`, remaining3 on-strike forms) | 3 | Damage Stamina | 5 /200 /2 |
| Cruel Viper (steel/silver/explicit Cruel) | 14 | Damage Stamina | 10 /400 /4 |
| Dire Viper (including Glass Poisonsword) | 5 | Damage Stamina | 15 /600 /6 |
| Wild Viper | 2 | Damage Stamina | 20 /800 /8 |
| Last Wish / Spiderbite (`sting_en`) | 2 | Damage Stamina | 25 /1000 /10 |
| Dwemer/Glass Jinkblade and Steel Jinkblade/Jinksword | 4 | Damage Stamina | 20 /800 /8 |
| Battle Axe/Warhammer of Wounds, Gavel of the Ordinator, Sword of White Woe | 4 | Fire | 15 /600 /6 |
| Spear of Light | 1 | Turn Undead | 20 /800 /8 |

All markers/damage last1s, magnitudeMin=Max. These TEST numbers reuse the
existing central tiers via `standardStrikeProfile`; no name/effect guess enrolls
an item at runtime. Every new profile records original ENCH, source effect IDs
and `sourceCastType='on_strike'`. `standardMelee` now has38 profiles (previous3
retained). Private native ENCH preserves all shared originals, including those
still used by unselected Poison/Paralysis/Drain Health/Light sources. Existing
disenchant policy teaches Damage Stamina, Fire or Turn Undead and authenticates
exact original/registered poison/temper identity plus expected payload.

The two supernatural weapon MagicEffects now register before any ENCH references
them. Spear uses existing `requiem_turn_undead_weapon`: only canonical undead
receive20 magic damage and those at level<=20 flee for6s, before native resistance
can reduce damage and the fear ceiling. The custom marker itself inherits no
native Demoralize behavior. Player/NPC wielders share the victim-local resolver;
Ward/Mirror does not intercept the contact. No native Reflect is granted.

The shared native Turn/Banish resolver now consumes one actually applied marker
receipt matching item/caster/activeSpellId rather than guessing from remaining
charge. It therefore accepts the last paid hit at0 charge and rejects unpaid,
absorbed or completely resisted contacts. Native-resolved magnitude is used
once; fear skips a second resistance/absorption/Reflect check. Duplicate
callbacks cannot repeat damage, failed physical contacts retire their native
receipt, and queued paid hits retain separate receipts. Only seen active IDs
are kept and expired IDs are pruned at the next contact; existing Combat
save/load persists the set. Paid bow dispatch stays with its current owner;
Bound static fallback is used only if the ENCH lacks native custom markers.
[Combat details](COMBAT.md#native-supernatural-weapon-contact-receipts--2026-10-17).

The existing builder adds exactly35 WEAP links per addon (202 assignments total)
and authenticates source Strike/non-Self/type/effect data. All old record bytes
and order remain unchanged; only header count grows35. Preserve original names
(authored EN equivalents), physical records, prices, assets, flags/scripts,
masters and distributions. No source ESM or external dependency edits, grants,
old-save conversions or ZIP. Manual review adds35 approved rows:152 reviewed
overall (143 approved/9 denied),684 unreviewed; source/runtime exports remain
dated evidence. Native elemental/pre-Lua Avoidance/Enchant charge-refund limits
remain; this is not a general native contact rewrite.
[Native verification and remaining sources](../KNOWN_ISSUES.md#approved-victim-only-on-hit-replacements--2026-10-17).

## Standard melee on-hit sources — 2026-10-17

DECIDED / IMPLEMENTED / native-source/builder/preservation and focused actual
LOAD/PLAYER/GLOBAL models TESTED / gameplay/UI UNTESTED. User asks to apply our
existing on-hit effects wherever ordinary original weapons have an unambiguous
mapping. Keep the established Morrowind-only melee scope. Review of the remaining
pool yields three sources; unsupported Health damage/drain, poison, paralysis
and utility effects are not assigned speculative replacements.

| Original weapon / ID | Original payload | Fixed new strike payload | Reserve / base cost |
| --- | --- | --- | --- |
| Daunting Mace / `daunting mace` | Drain Fatigue, manual Target | Damage Stamina10 for1s | 400 /4 |
| Spirit-Eater / `spirit-eater` | Drain Magicka, manual Target | Damage Magicka10 for1s | 400 /4 |
| Mephala's Teacher / `mephala's teacher` | Frost + Drain Fatigue, manual Touch | Frost10 + Damage Stamina10, each1s | 800 /8 |

Central `enchantingMvp.standardMelee.profiles` owns these TEST values, exact
source ENCH/effect IDs, private `requiem_std_*` links and learned archetypes.
The existing LOAD registrar creates native non-autocalc Touch CastOnStrike
payloads; no custom MagicEffect, spell, attack/charge owner or second defense
roll is introduced. All three former manual casts become contact-only. Native
OpenMW resistance/absorption, pre-Lua Avoidance and native Enchant cost caveats
remain those of the existing elemental/player-created route. Ward/Mirror is
projectile-only. Private ENCH isolates every shared original.

All three sources appear in generic `l_m_enchantitem_temple_rank8_2`, including
the restocking `de_r_chest_01_thirandus`; Daunting Mace also appears in ordinary
blunt loot. None is a canonical artifact or scripted source. Explicit policies
teach Damage Stamina, Damage Magicka, or both Frost and Damage Stamina,
respectively; learning does not inherit source strength. Shared PLAYER/GLOBAL
analysis authenticates exact private ENCH and effect IDs/count/order, supports
registered poison/temper origins and denies foreign copies using the private
ENCH. Mephala's Teacher can teach both archetypes; ordinary dual creation still
requires its existing perk and uses the existing power reduction.

The existing native builder authenticates original ENCH/type/effect order and
adds exactly3 WEAP links in each addon (167 reviewed assignments total). All
prior records/order remain byte-identical; header count alone increases by3.
Original physical fields, prices, models/icons, scripts/flags, masters and loot
remain unchanged. EN names are authored; RU/base preserve source names.

Source review also corrects the earlier overly broad classification of three
Soul Trap weapons. `daedric dagger_soultrap` is the sole TelvanniSpy quest reward;
`dwarven axe_soultrap` and `dwarven halberd_soultrap` each have one authored shop
placement without generic loot/inventory links. They now explicitly deny
disenchanting as quest/special uniques, including registered derivatives. Their
native effects/records remain unchanged. No ordinary found absorption or Banish
Daedra source is invented; the later approved pass supplies Turn Undead through
Spear of Light. NPC-created ordinary sources remain
available through the existing service. Karpal/Dagoth stay protected pending
their own review. Six manual rows are updated:3 approved sources +3 denials;
117 reviewed total,719 unreviewed. Archived source/runtime exports stay dated.
No grants, save migration, dependency edits or ZIP.
[Native checks/open limits](../KNOWN_ISSUES.md#standard-melee-on-hit-sources--2026-10-17).

## Four resource weapon enchantments — 2026-10-17

DECIDED / IMPLEMENTED / focused actual PLAYER-menu→GLOBAL learning/creation/
recharge/current-save and source-policy models TESTED / native gameplay/UI
UNTESTED. User approves four additional transferable weapon archetypes:

| Archetype | Native alias | Behavior |
| --- | --- | --- |
| `damage_stamina` | `damagefatigue` | Damage victim Fatigue |
| `damage_magicka` | `damagemagicka` | Damage victim Magicka |
| `absorb_stamina` | `absorbfatigue` | Native Fatigue absorption |
| `absorb_magicka` | `absorbmagicka` | Native Magicka absorption |

All four are weapon-only and use the existing native Touch CastOnStrike creation
plan, central `enchantingMvp.creation` power/charge/cost and dual-effect rules.
No effect-specific numerical balance is introduced. RU/EN names cover both new
damage keys; absorption retains its existing localized names. The two absorption
archetypes move from unique-only to learnable; Absorb Health and poison remain
unique-only, and Paralysis remains removed. Other new effects are not approved.
The ordinary weapon catalogue now supports ten archetypes including the three
elements, Soul Trap, Turn Undead and Banish Daedra.

Creation through an NPC service does not require player knowledge. Its ordinary
result can be disenchanted to learn the archetype via the existing shared loop.
Learning stores the key, not the source magnitude/reserve, and current-save
knowledge/record restoration retains its existing owners/schema. Artifact,
script, special-source and registered poison/temper protections remain active.

The subsequent [ordinary-source pass](#standard-melee-on-hit-sources--2026-10-17)
supplies Damage Magicka/Stamina through three explicit Drain→Damage conversions.
Original native Damage Magicka has no WEAP source; native Damage Fatigue occurs
on the named `karpal's friend`. Absorb Magicka occurs on protected Molag Bal;
Absorb Fatigue occurs on protected `daedric warhammer_ttgd` and mixed `dagoth
dagger`. The two unreviewed named sources keep explicit deny entries pending
their own review. Native Drain effects remain distinct aliases; conversion is
per reviewed item, not a global reinterpretation. Loot, prices and grants are
unchanged.
[Pending native checks](../KNOWN_ISSUES.md#four-resource-weapon-enchantments--2026-10-17).

## No transferable weapon paralysis — 2026-10-17

DECIDED / IMPLEMENTED / focused shared-rule/PLAYER/GLOBAL and poison models
TESTED / gameplay/UI UNTESTED.
User keeps paralysis with weapon poisons and excludes it from transferable
weapon enchantments. `enchantment_catalog` no longer offers `paralysis` as a
learnable key; native `paralyze` resolves as a removed effect. Existing shared
PLAYER preview and GLOBAL transactions reject learning the single-effect
sources and reject creation, including an NPC-service request or a supplied
obsolete/forged key. Other approved weapon archetypes remain supported; Turn
Undead and Banish Daedra still lack ordinary authored sources for learning.
Native poison/spell/control behavior
is untouched. No native records or saved crafted items are converted.

The subsequent approved on-hit pass replaces ordinary `dwemer jinksword`,
`glass jinkblade`, `steel jinkblade` and `steel jinksword` with Damage Stamina.
Mixed-effect `steel jinkblade of the aegis` still carries source paralysis and
awaits its separate replacement: its Self effect excludes it from that pass. Special
uniques, ammunition and already converted staff profiles are not enrolled in a
new automatic effect sweep. [Pending verification/sources](../KNOWN_ISSUES.md#no-transferable-weapon-paralysis--2026-10-17).

## Simple elemental melee enchantments — 2026-10-17

DECIDED / IMPLEMENTED / focused LOAD/source-policy/actual menu→learn→create→
recharge models and native preservation TESTED / gameplay/UI UNTESTED.
User requests all simple elemental weapons with ordinary sources learnable,
then explicitly limits the scope to melee.111 original Morrowind.esm sources
now have private ENCH:105 ordinary,6 protected. Preserve current Goldbrand/
Eltonbrand and the converted staff roster; exclude ranged/ammunition/thrown,
TD/OAAB and mixed/non-elemental payloads. Original physical data, prices, models,
icons, scripts/flags and distribution are unchanged.

Use the existing native player-created weapon route: CastOnStrike, one Touch
Fire/Frost/Shock effect, duration1s, magnitudeMin=Max and no autocalculation.
Native OpenMW owns contact, charge, elemental resistance and absorption; the
Requiem Ward/Mirror projectile pipeline does not intercept it. No duplicate
Goldbrand relay, spell cast, native Reflect, custom MagicEffect or school scaling
is introduced. Original `firedamage`/`frostdamage`/`shockdamage` aliases retain
the existing learnable archetypes and creation formulas.

Central `enchantingMvp.elementalMelee` contains111 explicit profiles, shared
duration and TEST tiers. Original ENCH IDs classify the reviewed source group
at construction; gameplay never guesses enrollment from localized names.

| Ordinary source family | Fixed damage | Reserve | Base cost |
| --- | ---: | ---: | ---: |
| Flame/Shard/Spark, Firebite/Shockbite | 5 | 200 | 2 |
| Cruel | 10 | 400 | 4 |
| Dire | 15 | 600 | 6 |
| Wild | 20 | 800 | 8 |
| Burning/Freezing/Shocking Touch | 25 | 1000 | 10 |

These are nominal ENCH cost/reserve, not a claim of100 actual native hits:
the engine's Enchant skill cost formula still applies. Dire Frost/Shock now
have the intended stronger15 tier instead of their source3–7 shared with Cruel.
`iron shardmauler` retains its actual source Shock effect despite its name.

| Protected item | Element | Fixed damage | Reserve / base cost |
| --- | --- | ---: | ---: |
| Banhammer | Fire | 20 | 600 /6 |
| Cloudcleaver | Shock | 25 | 1000 /10 |
| Redas' Axe | Shock | 25 | 1000 /10 |
| Stormkiss | Shock | 30 | 1000 /10 |
| Fang of Haynekhtnamet | Shock | 35 | 1000 /10 |
| Ice Blade of the Monarch | Frost | 40 | 1000 /10 |

Fang/Ice Blade are canonical artifacts; Cloudcleaver/Redas have authored quest
usage; Banhammer/Stormkiss are explicitly reviewed special uniques with sole
authored holder/placement. All six reject disenchanting. Ordinary named loot
such as Fireblade, Icicle, Icebreaker, Last Rites, Snowy Crown and Stormblade
remains learnable: source leveled/inventory evidence distinguishes it from
special uniques, rather than treating every named record as unique.

The12 former manual uses now also trigger on contact: six Iron Shard Touch
weapons, five Shockbite Target weapons and Stormkiss. This removes their manual
elemental cast while keeping the source weapon. Each private ENCH isolates
shared originals, including `sparkbolt_en` and `lightning bolt_en` on rings.
The existing native builder patches111 WEAP links in all three addons; total
reviewed assignments164. EN adds original English names; RU/base retain source
FNAM. Every prior addon record/order remains byte-identical, as do masters.

`enchanting_item_overrides` indexes the reviewed exact profiles and resolves
registered poison/temper origin before policy. The actual private ENCH is
required for ordinary reviewed sources; foreign copies cannot inherit the
allowlist by sharing its ENCH. Canonical artifact metadata and original script/
unique guards remain. `enchanting_rules.disenchantPlan` supplies both PLAYER
preview and GLOBAL commit; GLOBAL recomputes learned archetypes and ignores
client-supplied `teaches`. Existing Fundamentals, ownership and exact-record/
ENCH gates still apply. Known-effect dedup and PLAYER ordinary knowledge save
remain; the staff knowledge/creation owner is unchanged. No save schema/migration.

The111 corresponding manual rows in `tools/morrowind_enchanted_item_reviews.json`
are REVIEWED (105 boolean-safe approvals/6 denials); all725 other rows are
preserved. Source/runtime catalog exports remain dated evidence, not refreshed
gameplay snapshots. The existing startup developer supply now grants one of each
of these111 weapons via `elementalMelee.testGrantCount=1`; repeat issuance is
allowed, without a new grant ledger or charge initialization. Syntax checked;
native inventory issuance UNTESTED. No startup collector, new registration or
external dependency edit. Full restart required.
[Native checks and inherited limits](../KNOWN_ISSUES.md#simple-elemental-melee-enchantments--2026-10-17).

## Original Demon/Devil/Fiend weapon family — 2026-10-17

DECIDED / IMPLEMENTED / focused casting/lifecycle/LOAD/UI/native-record models
TESTED / native gameplay UNTESTED. Extend the existing
[Demon Longbow](#demon-longbow-dedicated-button-binding--2026-10-14) route to
all original Morrowind weapon-binding items. User explicitly excludes TD/OAAB
weapons; Azra's Mace retains its separate original effects.

| Original source records | Existing Requiem replacement |
| --- | --- |
| `demon tanto`, `devil tanto`, `devil_tanto_tgamg`, `fiend tanto` | Bound Tanto |
| `demon katana`, `devil katana`, `fiend katana` | Bound Katana |
| `demon mace` | Bound Mace |
| `devil spear`, `fiend spear`, `fiend spear_dae_cursed` | Bound Spear |
| `fiend battle axe` | Bound Battleaxe |
| Existing `demon longbow`, `devil longbow`, `fiend longbow` | Bound Heavy Bow |

All15 use the existing Weapon Casting preparation0.6s, held READY and button-up
release through the same explicit `boundWeapon/eqcastr` animation. The original
weapon stays equipped during preparation. One confirmed payment applies the
profile's private binding marker and creates the corresponding ordinary Requiem
Bound weapon for a fixed60s. No channel, Magicka, school XP, Quick/Empowered or
Mystic Binding duration scaling is added. Existing Bound stats/traits/perks and
ordinary physical attacks retain their current owners.

User explicitly requests the matching tanto/katana forms. Their item profiles
keep the existing Dagger/Longsword casting/marker metadata and add only an
explicit `boundItemId` override to the same Bound creation request. GLOBAL
creates `requiem_bound_tanto` / `requiem_bound_katana` from original `daedric tanto` /
`daedric katana` templates, with localized Bound names. These are item-only
variants; no learned spell, scroll, rank or permission changes. The existing
classifier recognizes their Bound Orcish/Ebony progression and explicit
`tanto1H` / `katana1H` blade profiles for actual combat/directional damage.

Central `boundWeaponItemBalance` and `boundWeaponItemTypes` in `balance_config.lua`
supply duration60 and the reviewed TEST economy: Tanto150/10; other forms300/20.
All15 have15 activations per full pool. The12 explicit `staffTest.boundWeaponItems`
profiles also supply value-only rows to the existing equipment economy. All
versions of one form share a price; Demon Mace retains a premium for its Ebony
physical base. [Current prices/reserves](ECONOMY.md#original-binding-weapon-economy--2026-10-17).
Focused price/origin/recharge and all15 casting/LOAD/UI models pass; native
merchant/service quotes and gameplay charge remain UNTESTED.
Each new profile has a private ENCH/selector/binding marker; source Fire/Frost/
Lightning Shields no longer accompany these weapon activations. Generic RU/EN
descriptions interpolate the actual Bound weapon name. New entries append after
the previous43 registry entries without changing their identities/order.
Each receives one temporary developer starter copy through the existing owner.

The existing Bound lifecycle saves and conditionally restores the exact original
weapon/ammo objects on expiry, Dispel, sheath or cleanup. Registered poisoned/
tempered originals qualify through the existing provenance registry; their charge,
condition and coating stay on the original object, rather than being copied to
the temporary Bound weapon. Manual equipment changes and dropped/transferred
originals are respected. Current saves retain existing references/lifetime and
payment receipts; loading does not recast/refill. No new save schema or migration.

The existing native weapon builder assigns private ENCH only to the12 new
source WEAP records in all three Requiem addons. Their other bytes remain intact,
including Anarenen's record flags and `BILL_MarksDaedraSummon` on the trapped
Fiend Spear. Source/shared ENCH records, TD/OAAB weapons, armor/shields, physical
stats, models, icons and distribution remain unchanged; native WPDT prices stay
intact while canonical RequiemValue uses the reviewed price-only overrides. The EN addon
uses English source names for newly appended overrides. No dependency edit or
new script registration. Full restart required for native links and LOAD records.
[Pending checks](../KNOWN_ISSUES.md#original-demondevilfiend-weapons--2026-10-17).

## Chrysamere — 2026-10-17

IMPLEMENTED / focused models/native record checks TESTED / basic held-channel
gameplay TESTED by user confirmation2026-10-17 ("вроде ок"). Detailed native
edge cases and UI remain UNTESTED; see the pending checklist below.
Original `claymore_chrysamere_unique` grants25% Fire Resistance
while actually equipped in CarriedRight, through the existing saved attribute
effect ledger and ordinary resistance cap. It applies to PLAYER/NPC/CREATURE;
inventory/stowed/foreign same-ENCH items do not qualify. Exact original and
registered poison/temper derivatives retain the power.

User correction supersedes the earlier timed activation: after preparation,
holding Weapon Casting maintains fixed100WP reflection (baseline Shalidor's
Mirror200WP) and flat5HP/s healing through the existing Restoration helper.
Both effects stop when the held paid channel ends.100WP/100WP/s and1500 reserve/
30charge per second (3 per0.1s prepaid packet) are central TEST choices in
`staffTest.chrysamere`; user specifies25% and5HP/s.
Protection charges from0, uses the shared0.75s recharge pause and reflects only
successful full projectile blocks. No chance roll, skill/perk scaling, Magicka,
school XP, refund, physical DR or native Reflect is added.

The existing staff input/payment route used by Shadow Bow maintains the cast;
the existing Hasedoki paid Ward adapter supplies the exact active source and
confirmed prepaid time to the same reflect_channel PLAYER/GLOBAL owners. Healing
is granted only for that paid held time. Release, unequip/source loss, menu,
empty/unavailable charge, inactivity and Ward break stop reflection AND healing.
There is one WP pool and no simultaneous second Ward, timed fallback or post-cast
buff. Current load follows ordinary channel reset without auto-resume, healing
replay or charge refill. Staff animation/input ownership stays with that route.

Staff LOAD alone owns the private inert CastOnUse selector/ENCH; there is no
timed power Spell or native lifetime marker. Healing is local and projectile
returns use the common pipeline. No native Restore Health payload is duplicated.
The native builder links only
the original weapon to `requiem_chrysamere_en` in all three addons, preserving
physical122.5, mass15, value15000 and visuals. Shared `chrysamere_en` and the
scripted museum copy `claymore_chrysamere_unique_x` remain untouched. Starter
grants one through the existing staff fixture. No new registration, dependency
change or old-save migration. [Native checks](../KNOWN_ISSUES.md#chrysamere--2026-10-17).

## Scourge — 2026-10-17

DECIDED / IMPLEMENTED / focused LOAD/contact/activation/UI/record models TESTED /
native Base Dremora activation TESTED by user after the
[summon context repair](CONJURATION.md#summon-stat-initialization-context--2026-10-17).
Native contact, enhanced variants, charge/UI and save/load checks remain UNTESTED.
Exact original `daedric_scourge_unique`
has two effects sharing one1500-charge pool: successful melee contact against
any canonical `daedra` adds100 fixed pure Health damage; item activation summons
the normal Dremora for base60s through the existing enchanted-weapon casting and
Conjuration owners. Normal summon perks, enhanced variants, duration and summon
cap still apply. Contact never instantly banishes/removes a summon, and has no
Destruction skill/perk scaling or proc roll.

The victim checks its canonical tags before the contact relay can spend charge,
then rechecks before damage. The common resolved-Magic damage tail preserves
hostility/kill attribution and essential metadata; Magic Resistance/weakness,
Spell Absorption, Ward/Mirror and physical armor do not reduce this100. Other
targets receive no extra damage and spend no contact charge. Exact original
identity plus private ENCH is required; registered poison/temper derivatives
retain both powers, while unrelated copies sharing an ENCH are rejected.

Central TEST profiles `enchantingMvp.weaponOnStrike.scourge` and
`staffTest.scourge` set base contact cost10 and activation cost100. Existing
Enchanting cost reduction/minimum still applies to contacts; activation uses
the existing staff payment rules. Hybrid cancellation refunds only its own
reserved activation cost against the current pool, capped at capacity; an
intervening contact debit remains spent. Current-save pending receipts preserve
that refund amount and prevent a second refund. LOAD `staff_test_content` is the sole owner
of the inert Self selector/private `requiem_scourge_en` at cost100/reserve1500;
the contact registrar skips hybrids and quotes the explicit10 independently.
The three owned addons link only the original WEAP to that private ENCH.
Physical117.5, logical mass12.5, value10000, model/icon and source raw stats
remain unchanged; the original shared `curse of scourge` ENCH is untouched.

Current-save charge, summon lifecycle and contact receipts retain their existing
owners; no old-save migration, additional registration or dependency change.
[Pending native checks](../KNOWN_ISSUES.md#scourge-contact-and-activation--2026-10-17).

## 2026-10-17 — Cursed Daedric longsword starter

IMPLEMENTED / new native grant UNTESTED. The existing cumulative starter's
`magic.alteration.testBootstrap.additionalTestItems` grants one
`rq_cursed_daedric_longsword` after chargen/profile completion, with no automatic
equip. The existing Volendrung grant is retained. This replaces the nine-piece
Golden Saint visual preview in future starter grants. Reuse the existing starter
lifecycle; no inventory purge, old-save migration or additional duplicate/refill
machinery is introduced. [Pending native check](../KNOWN_ISSUES.md#cursed-daedra-equipment--2026-10-17).

## 2026-10-17 — Golden Saint equipment visual preview

RETIRED after the user's appearance review: the OAAB Golden Saint Claymore and
eight TD Golden Saint armor pieces were visually rejected. Their temporary
starter grants are removed; no further appearance check is pending. Source
records/assets remain unmodified, and previously granted items are not removed
from existing inventories.

## 2026-10-17 — Cursed weapons of ordinary humanoid Daedra

DECIDED / IMPLEMENTED / balance TEST / native gameplay UNTESTED. Mage roles
are deferred. All seven warrior ranks use ordinary Daedric equipment:

| Family / rank | Weapon alternatives | Shield |
|---|---|---|
| Dremora Kynval, Base | Claymore | — |
| Dremora Markynaz, Potent | Battleaxe | — |
| Dremora Valkynaz, Superior | Spear / Warhammer | — |
| Golden Saint Pelaurig, Base | Longsword / Shortsword | Daedric Shield |
| Golden Saint Aurmazl, Superior | Mace / War Axe | Daedric Tower Shield |
| Dark Seducer Grakedrig, Base | Longsword / Shortsword | Daedric Shield |
| Dark Seducer Autkendo, Superior | Mace / War Axe | Daedric Tower Shield |

`creatures.humanoidEquipment` owns the loadouts, exact source profiles and curse
numbers. Eight weapons and two shields have separate Requiem-owned cursed
records with ordinary names, models, raw stats and value. The common equipment
resolver uses their ordinary catalog metadata, so Requiem damage, material,
logical weight, armor and price also match the ordinary versions. Curse
identity remains separate from that metadata alias; it is not an enchantment
and consumes no charge. Poisoning, tempering and Requiem enchanting retain it;
the enchanting authority saves and publishes generated-item origins.

The player loses50 Health/s while at least one cursed weapon/shield is actually
equipped, including sheathed equipment. The existing equipment policy checks
actual equipment after compatibility reconciliation and accumulates elapsed
unpaused time into0.1s ticks. Only the two current record identities are cached;
changing gear or loading clears the relevant result, without a growing map or
repeated origin-cache copies for an unchanged generated item. Weapon plus shield
produce one curse, not100HP/s.
Unequipping stops damage and discards any unfinished exposure; carrying an item
is safe. The common resolved Magic hit tail handles damage/death without an
attacker, physical reaction, armor, resistance, absorption, Ward or Mirror roll.
No native Reflect or native curse ability is added. NPC/creature wielders do
not receive this player-only curse. The interval remainder persists in current
saves; no old-save migration is supported.

The existing Conjuration GLOBAL owner equips exact ordinary world templates
once on activation and equips generated summons by their actual spell/tier.
It replaces previous weapon/shield loot while retaining other inventory;
ordinary enemies leave cursed equipment. Summons retain their existing removal
on death/expiry, including their inventory. Source profiles now cover21 exact
native/OAAB/TD armed templates. A corrected native CanUseWeapons audit includes
TD SeducDark_01; the earlier non-weapon exclusion was incorrect.
Only two explicit TD warrior profiles remove their native Bound Longsword spell
so it cannot override the assigned physical weapon. No dependency files change.
New higher-rank encounters are not placed: their loadouts currently occur
through enhanced summons. Native `dremora_lord` receives the ordinary Base gear
profile without redefining its rank or implementing the planned Master summon.

Existing IE inventory filters reject cursed sale rows, and the Requiem haggle
bridge rejects any actual selected sale basket before acceptance, including
creature merchants and cached final offers. Ordinary value is retained. The
player can remove selected items normally. KNOWN ISSUE: checked public APIs
provide no equivalent per-item veto for native barter with IE disabled; this
guarantee covers the current IE/Requiem trade route. No external patch is made.

The later [Daedra balance pass](NPC_AI.md#2026-10-17--applied-daedra-balance)
implements the approved HP/level/natural-armor table. Individual creature perks,
mage roles and cleansing mechanics remain deferred.
Salvage/smelting policy remains OPEN. See [creature balance](NPC_AI.md#2026-10-17--provisional-daedra-levels-health-and-summon-ranks)
and [native validation](../KNOWN_ISSUES.md#cursed-daedra-equipment--2026-10-17).

Asset reference AUDITED: OAAB2.6.2 provides the two-handed
`AB_w_GoldStClaymore`; TD26.08 provides eight Golden Saint armor pieces, with no
separate Aureal/Mazken weapon set found. The visual preview above is retired
after the user's rejection; these unmodified source items are not assigned by
the new generic Daedric loadouts.

Original Skyrim Requiem6.0.3 reference commit
`d83d5cb1264e021287fec0931016c3b540acf507`: Scourge of Oblivion describes50HP/s
with resistance/absorption bypass, but its active effect has actor value None,
so that native record's actual damage was not verified or copied. Original
Dremora Inferno weapons also have Fire damage, suffixes and reduced value; our
ordinary appearance/stats requirement differs.
[Ability](https://github.com/ProbablyManuel/requiem/blob/d83d5cb1264e021287fec0931016c3b540acf507/components/plugins/Requiem.esp/Spells/REQ_Ench_EquipAbility_ScourgeOfOblivion%20-%20005914_Requiem.esp.yaml),
[effect](https://github.com/ProbablyManuel/requiem/blob/d83d5cb1264e021287fec0931016c3b540acf507/components/plugins/Requiem.esp/MagicEffects/REQ_Ench_ScourgeOfOblivion_DamageHealth%20-%20005911_Requiem.esp.yaml),
[weapon](https://github.com/ProbablyManuel/requiem/blob/d83d5cb1264e021287fec0931016c3b540acf507/components/plugins/Requiem.esp/Weapons/REQ_Weapon_Dremora_Sword%20-%2000591B_Requiem.esp.yaml).

## Volendrung — 2026-10-16

DECIDED / IMPLEMENTED / focused automated models TESTED / native combat/UI
UNTESTED. User chooses physical stagger/knockdown on exact original
`dwarven_hammer_volendrung` and registered poison/temper origins. Current TEST
`combat.impact.artifactWeapons.volendrung`: staggerForceMultiplier1.5 and
knockdownForceMultiplier1.5 for Power. The latter multiplies raw ordinary force
already containing the artifact stagger boost once. Result must reach shared
knockdown threshold2 after special resistance/size/Acrobatics; normal attacks
only compare boosted ordinary force with stagger threshold1. Capstone permission
uses its own stronger special factor instead, without a second outcome.
No probability, per-attempt cooldown or guaranteed fallback stagger remains.

The subsequent live family audit found that the old Impact metadata fallback
used unknown1.0 for this hammer. IMPLEMENTED: canonical melee subtype now reaches
Impact (native-type specialization lookup for metadata-free contacts), restoring
the intended warhammer rating1.4 without changing config, artifact factors or
physical damage. TESTED by23:38–23:42 restarted trace: every Volendrung Impact
reports warhammer_2h; ordinary stagger, Power knockdown, suppression and later
re-admitted Power are observed. Other-family/game coverage remains incomplete;
the revised immediate post-recovery readmission is native UNTESTED, and earlier
unknown-family traces are historical.

Common knockdown lease1.5s; ALL physical control shares victim protection during
the active reaction, including other weapons/wielders and charges. Since2026-11-06
there is no extra immunity after recovery. Failed thresholds start no reaction.
[Current policy and status](COMBAT.md#no-immunity-after-physical-recovery--2026-11-06).

Preserve physical158.5, logical mass27.5, value14000, native model/icon, magical
flag, quest and record identity. This is a permanent physical property without
an ENCH/charge pool. No addon changes are needed. Foreign/museum-like IDs and
ordinary hammers remain artifact-neutral. Existing public IE/MWE modifier adds
one RU/EN config-driven force/duration paragraph and preserves native
rows/list callbacks; reused layouts remove it for unrelated items. Existing
general starter grants one original in additionalTestItems. The current shared
control state/knockdown save owner is Combat; no old-save migration, separate
controller, registration or external modification.
[Pending native validation](../KNOWN_ISSUES.md#deterministic-physical-control--2026-10-16).

## Mace of Molag Bal — 2026-10-16

DECIDED / IMPLEMENTED /8 scoped Lua syntax targets,12 unique focused models
and Python/native-builder preservation checks TESTED / OpenMW combat/UI
UNTESTED. User confirms all three effects on original `mace of molag bal_unique`:
Soultrap3s; Absorb Magicka25 and Absorb Fatigue25 over1s. All numeric choices
remain TEST in `enchantingMvp.weaponOnStrike.molagBal`: reserve1500/base cost15,
one developer copy. The old Absorb Strength and30s variable Magicka payload are
replaced. Physical117.5, mass12.5, value12000, model/icon, quests and ID remain.

The same reviewed registry now supports `nativeStrike`. LOAD authors only the
three native Touch effects in private `requiem_molag_bal_en`; it creates no inert
marker, private spell or extra owned damage. Native application precedes the
physical hit ([OpenMW0.51 NPC](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwclass/npc.cpp#L628-L641),
[Creature](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwclass/creature.cpp#L300-L315)),
so Soultrap can be present for death processing. Actual one-hit capture still
needs a game test and a suitable empty soul gem. Native eligibility does not
add NPC/black-soul capture.

`bow_enchantments.meleeProfile` authenticates exact ENCH plus original/registered
poison/temper origin for presentation; `meleeSource` continues to return only
owned inert powers, preventing a second relay/debit/payload. Engine charge and
the existing native PLAYER delta refund remain the only payment path. Native
MWE cost/value callbacks and native cost/type tooltip rows are preserved; the
shared read-only adapter adds explicit base15, live reserve and RU/EN3-effect
text. Fixed authored native magnitudes do not imply a guaranteed exact transfer
from a depleted/dead target. [Native semantics and pending checks](../KNOWN_ISSUES.md#molag-bal-three-contact-effects--2026-10-16).

The existing builder appends just the original WEAP to each addon (private
ENAM; EN also receives its name). All previous body bytes/order, including
Goldbrand/Eltonbrand/Razor, remain unchanged. Original shared `mace of molag
bal_en`, museum `_x`/script and native WPDT remain intact. Existing grants include
one original mace. No new controller, registration, legacy migration or external
modification. Current native charge/active-effect/soul state uses engine saves.

## Mehrunes' Razor — 2026-10-16

DECIDED / IMPLEMENTED /18 focused Lua syntax targets and18 unique models plus
Python/native builder preservation checks TESTED / OpenMW gameplay/UI UNTESTED. Original `mehrunes'_razor_unique` now has a10% chance to add500 fixed
Health damage on a successful paid melee contact. The private profile in
`balance.enchantingMvp.weaponOnStrike.razor` ignores Magic Resistance/weakness
and Spell Absorption; all contact enchantments bypass Ward/Mirror. It uses the
common resolved-Magic damage owner, hostility/kill attribution and essential
rules. There is no Sun target restriction, physical-armor reduction, native
Poison/Disintegrate Armor, Destruction scaling, Burning, spell XP or direct-kill
shortcut. Physical99, mass4.4, value12000, model and quest identity are preserved.

TEST charge balance:1000 reserve/base10 per successful contact, also when the
chance fails;100 attempts before discounts. One roll occurs after the existing
exact-item debit and terminal receipt. Misses/Avoidance, empty charge, repeated
contacts, synthetic magic and foreign/shared-ENCH items cannot obtain a roll.
Current save/load preserves the common receipt/serial state, including failed
procs; recharge never revives an old attempt. Goldbrand30 and Eltonbrand45 Fire
keep their charge rules and now bypass Ward/Mirror with the other on-hit powers.

The three addons assign the original WEAP a private inert CastOnUse ENCH;
original `mehrune's razor_en` remains unchanged. LOAD's harmless selector uses a
Dispel visual template with no native payload and a specific RU/EN description,
while the actual contact impact uses Damage Health visuals. Native Use,
Quick/Ready and middle-mouse casting remain blocked through the shared guards.
The developer grant supplies one copy. The read-only tooltip displays10%/500,
per-hit cost/current charge and the failed-proc charge rule. No legacy migration
or new registration/controller/dependency edit.
[Pending native checks](../KNOWN_ISSUES.md#mehrunes-razor-and-on-hit-ward-policy--2026-10-16).

## All weapon on-hit powers bypass Ward/Mirror — 2026-10-16

DECIDED / IMPLEMENTED / focused automated models TESTED / gameplay UNTESTED.
This covers reviewed melee artifacts, ordinary and player-enchanted bows,
Auriel's area impact and native player-crafted CastOnStrike melee effects.
The generic bow owner delivers native effects without asking Ward; owned
contact packets bypass Ward before common victim resolution. Auriel preserves
its weapon origin through its shared Sunburst emitter. SFP callbacks pass native
CastOnStrike ENCH events without spending WP or reflecting. Other magical
resistances/absorption and all charge owners are unchanged; Razor's explicit
exception is above. Released weapon/staff spell projectiles retain the ordinary
Ward/Mirror path. Existing physical Ward DR is unchanged.
[Defense scope and limitations](WARDS.md#2026-10-16--weapon-contact-enchantments).

## Eltonbrand: stronger fire only — 2026-10-16

DECIDED / IMPLEMENTED /9 changed Lua syntax targets,9 unique scoped Lua models
and Python/native-record builder checks TESTED / OpenMW combat/UI UNTESTED.
`katana_bluebrand_unique` (Клеймо Эльтона) now uses the same paid contact power
as Goldbrand with45 fixed Fire instead of30. Central
`enchantingMvp.weaponOnStrike.eltonbrand` sets reserve1000, base cost10 and one
developer copy:100 contacts before Enchanting discounts. Existing physical
base101.5, logical mass8.65, value15000, model/icon and quest identity remain.
Its old native Fortify Attack and Restore Fatigue bonuses are removed from the
active item payload. There is no separate buff, resource restoration, area,
Burning/Destruction scaling, spell XP or manual cast.

The explicit registry's source lookup, private-hit lookup, LOAD and developer
grant now iterate the same reviewed profiles. Existing Goldbrand behavior stays
30/1000/10. Payment after physical Avoidance, one attacker discount, Guard contact,
empty-charge physical attacks, current-save receipts and exact poison/temper
origins retain the common rules below. The same victim/VFX owners resolve45 Fire; on-hit magic bypasses Ward/Mirror
under the later general contact rule, while absorption credits base10 Magicka, and shared tooltips show45
with cost10→6 at40% discount. Both private hit IDs are admitted independently.

The native builder exports all reviewed profiles in deterministic order. Each
addon appends only Eltonbrand's WEAP with private ENAM `requiem_eltonbrand_en`;
the new EN override also receives its [English name, Eltonbrand](https://elderscrolls.fandom.com/wiki/Eltonbrand).
All preexisting body records and order, including owned Goldbrand, are byte-
identical; TES3 header count increases by one. WPDT/model/icon/script/flags and
original `bluebrand`/`goldbrand` ENCH plus museum `_x` are preserved. No new input,
registration, state schema, dependency edits or legacy migration.
[Pending native checks](../KNOWN_ISSUES.md#eltonbrand--native-validation-pending-2026-10-16).

## Goldbrand: fixed fire on contact — 2026-10-16

DECIDED / IMPLEMENTED / focused contact/payment/defense/UI/LOAD/native-record
models TESTED / OpenMW gameplay and inventory UI UNTESTED. Goldbrand
(`katana_goldbrand_unique`, Золотая марка) retains physical base93.5, logical
mass8.65 and value12000. Central `enchantingMvp.weaponOnStrike.goldbrand`
sets TEST30 fixed Fire damage, reserve1000/base expense10 and one developer copy.
This is100 successful contacts before the existing Fundamentals discount; empty
charge leaves ordinary physical attacks. No damage roll, Destruction perk/skill
scaling, Burning, spell XP, area effect or middle-mouse activation.

The existing post-Avoidance Combat hook confirms a melee contact, then relays it
to the attacker's context for its own Enchanting snapshot. Enchanting GLOBAL pays
once from the exact item and dispatches a private weapon packet to the common
victim owner. Physical Guard/armor may reduce physical damage to zero without
canceling this contact's magic; misses/Avoidance and synthetic Magic hits never
trigger it. The later general contact rule excludes Ward/Mirror; absorption
(base10 Magicka return) and Fire resistance/weakness use the existing elemental route. Successful paid hits remain spent
when magic is absorbed/resisted. Save/load retains bounded receipts and
contact/delivery serials; recharge cannot revive an old unpaid contact.

The original WEAP gets only private ENAM `requiem_goldbrand_en` in the three
addons (plus English FNAM on the new EN override). LOAD registers an inert
CastOnUse selector with authored charge fields; native melee therefore cannot
cast/pay a second effect. Existing native Use and Requiem Quick/Ready guards
reject this exact selector, and the old refund observer skips its GLOBAL-owned
debit. UI replaces the native Use caption with an on-hit description, displays
30 Fire and shared discounted per-hit cost/current charge. All behavior checks
require exact ENCH plus original or registered poison/temper identity.

The shared original `goldbrand` ENCH, museum `_x`, model, WPDT, quests and
external dependencies remain intact. Eltonbrand has since received its own
profile in the section above. Native-record tests for this Goldbrand pass prove every
preexisting record after the TES3 header and its order unchanged; only the
approved WEAP is appended and the header's record count increases by one.
No new script registration, controller, legacy migration or ZIP.
[Pending native checks](../KNOWN_ISSUES.md#goldbrand--native-validation-pending-2026-10-16).

## Reviewed enchanted bow economy — 2026-10-16

IMPLEMENTED / actual price/origin/LOAD/charge and payment models TESTED / native
UI/gameplay UNTESTED. Current family balance is in [Economy](ECONOMY.md#reviewed-enchanted-bow-economy--2026-10-16):
Auriel12000/1500/25; Bonebiter1500/300/6; each binding bow1500/300/20;
Shadow10000/600/2 per second; Sanguine2500 with no charge. This notation is
price/reserve/base cost, before perk discounts; binding duration stays60s.
Effects, damage/mass, Sanguine's faster draw and existing charge owners remain.
The four ordinary magic bows receive only explicit RequiemValue rows from the
existing numeric layer, without artifact or unique-physical bonuses. NPC
recharge now bills5% of item value times actual restored reserve fraction;
creation keeps50%. CastOnStrike inventory/MWE cost rows share the GLOBAL
`bow_enchantments.shotCost` helper and show discounted expense per arrow with
live current/maximum charge, preserving native effect descriptions. Passive
Sanguine retains its existing no-charge route.
[Pending native coverage](../KNOWN_ISSUES.md#enchanted-bow-economy-and-npc-recharge--native-validation-pending-2026-10-16).

## Offline equipment compilation experiment — 2026-10-16

EXPERIMENT IMPLEMENTED in temporary overlays / exhaustive module comparisons
and native startup/idle A/B TESTED / production integration NOT IMPLEMENTED.
The production resolver and four-getter static-data contract below stay intact.
The prototype calls the existing canonical resolver offline to compile final
rows from all eleven source layers; it does not duplicate the merge algorithm.
Inputs include an actual post-LOAD OpenMW snapshot of 2,357 Weapon and 2,027
Armor records, native enum values, source/balance hashes and winning content.
All numeric gameplay values and RU/EN data stay unchanged.

The existing owner gains an additive lazy `getCompiledEquipment` only in the
prototype. Resolvers make private shallow copies of final rows and retain their
live generated/poison/tempering/Bound paths. The ordinary path retains the
compiled graph instead of constructing eleven source graphs; canonical small
database fallback and the four original getters remain. Explicit `_x` exceptions
and nested aliases inside the compiled graph are preserved.

35,041 public output bundles match across 4,389 source IDs / 8,750 unique source
and alias queries, including live runtime fixtures and consumer isolation. This
is value/API behavior coverage, not complete graph-identity compatibility: the
compiled nested `nativeDamage` table differs from the equal table returned by
the old raw metadata getter. That exception is accepted for this experiment
only. A production design must resolve or explicitly define that boundary and
implement stale-artifact validation/rebuild rules.

Isolated retained-memory savings are modest: about 266 KiB for one owner with two
consumers; initial all-ID processing 21.642→12.210 ms in the LuaJIT model. Warm
lookups are similar. Native stationary A/B does not establish a clear maximum
frame improvement. No persistent runtime/registration/addon/settings/save
change is adopted. [Measurements, provenance and remaining gates](../KNOWN_ISSUES.md#offline-equipment-compilation-experiment--2026-10-16).

2026-10-16: the existing resolver's eleven lazy static layers now come from one
`RequiemStaticData` owner per GLOBAL/actor container. Resolver caches and runtime
generated/poison/Bound behavior stay with their existing owners. Shared-input,
cache-isolation and consumer models TESTED; native startup/idle TESTED, active
equipment/current-save gameplay UNTESTED. Staff profiles retain their full public
graph and aliases; audited deterministic roster enrichment needs no code change.
[Static-data contract](COMPATIBILITY.md#static-inputs-per-script-container--2026-10-16).

## Equipment metadata on first use — 2026-10-15

IMPLEMENTED / focused import and resolver models TESTED / native equipment
gameplay UNTESTED for this change. The existing `equipment_stats` resolver loads
its eleven metadata layers on the first nonempty entry resolution. Empty queries
retain their prior results; default material still comes from the canonical
database. Layer order, entry identity/inheritance, ordinary/generated/Bound
classification, logical weight/value and support policy retain the same APIs.
`armor_weight` loads classification/resolver helpers only when an actual item
needs them; shared ranged handling loads its Marksman classifier for bow/crossbow
handling. First use pays the deferred initialization cost. There is no new
resolver, config, gameplay cadence, balance value or save format.
[Recurring-freeze measurements and remaining checks](../KNOWN_ISSUES.md#periodic-gameplay-freeze--2026-10-15).

## Bonebiter Bow: Bonebreaker — 2026-10-14

Startup hotfix: the new ENCH must be registered **after** its pure-effect IDs.
The initial order aborted the main LOAD callback and caused missing supplies
and dependent weapon effects. Corrected registration order and native full-load
startup/content/inventory presence TESTED in OpenMW0.51.0; actual combat/casting
was then UNTESTED. On2026-10-16 the user confirms Bonebiter works in game and
accepts it before proceeding to other bows. This does not confirm other weapons'
casting. [Failure and verification](../KNOWN_ISSUES.md#content-startup-abort-after-bonebiter--fixed-2026-10-14).

DECIDED / IMPLEMENTED / focused models and user-reported native gameplay TESTED.
Accepted for the current stage on2026-10-16; individual edge cases below were
not separately reported as tested by the user.
`bonebiter_bow_unique` now uses `requiem_bonebiter_en`, a CastOnStrike payload
with two data-only effects: movement ×0.80 and physical attack tempo ×0.85
for5s. Repeat hits refresh native duration; strongest active source wins even
across different bow copies/casters. No additional damage, attribute-drain
payload, spellcasting slowdown, area effect or middle-mouse activation.

Central `enchantingMvp.bowOnStrike.bonebiter` owns provisional20/15%/5s and
current capacity300/base cost6 (50 arrows before discounts). Price1500 is explicit
in the reviewed bow economy; the former raw60/12 baseline is superseded.
Existing Enchanting discounts and paid-arrow
receipts apply, including misses. Existing test supply adds the original bow.
It is not enrolled as a learnable/disenchantable effect.

Pure-effect readers take maximum source magnitudes. Existing movement adapters
apply the movement multiplier for Player/NPC/Creature, preserving their speed
floors and external Speed changes. NPC/creature onset/expiry is observed on the
existing0.25s movement tick. Existing player tempo and shared ranged/NPC
animation handlers apply attack slow once, including unarmed/creature attacks;
bow Fatigue draw timing uses the same multiplier. Current animation phases are
not forcibly restarted. Native ActiveSpells owns duration, refresh, dispel and
save/load; existing movement adapters keep their saved modifier ownership.

Shared bow delivery retains Requiem Ward/Mirror and native absorption. Native
Reflect is disabled. **2026-10-14 MR fix IMPLEMENTED:** the existing pure-effect
reader now scales both slow magnitudes once by current aggregate MR minus
Weakness to Magicka, before the existing percentage clamp. At MR50 penalties
are10% movement and7.5% attacks;5s duration and strongest-source rules remain.
Changes in MR while affected update actual penalties. Native source magnitudes
remain raw display data. Model cases include MR0/50/100, Weakness and changing
resistance; the actual native aggregate/reader API is also TESTED in isolation.
The user's native confirmation does not independently establish the full
resistance/defense/save-load matrix. See [coverage limits](../KNOWN_ISSUES.md#bonebiter-bow--native-validation-and-resistance-gap-2026-10-14).

The existing builder changes only this weapon's ENAM (and new EN localized
name/header where needed) in all3 Requiem addons. Physical stats/model/script,
original quest identity/distribution and all other records are preserved. RU/EN
effect text is registered at LOAD. Full restart required; no old-save migration
or dependency edits. Native edge cases not specified in the user's confirmation
remain unverified.

## Sanguine Sureflight: fast Steel Heavy bow — 2026-10-16

DECIDED / IMPLEMENTED / focused runtime models TESTED / native gameplay UNTESTED.
`shortbow of sanguine sureflight` now resolves as Steel/Heavy, with the same
launcher base48 as ordinary Steel Longbow, before attributes/perks/ammunition.
Curated metadata and physical material agree; tempering uses Steel with the
existing Basic Smithing requirement. Native weight4/value80 are preserved;
the later logical-price pass sets RequiemValue2500 independently.
The existing native weapon builder copies Steel Longbow MODL/ITEX and assigns
`requiem_sanguine_sureflight_en`; other gameplay fields and world distribution
retain the original record, with an English name for the new EN override.
No new model/assets or source-master writes.

`combat.rangedHandling.sanguineBow` owns the record/template/ENCH identities and
provisional drawSpeedPercent25/testGrantCount1. LOAD creates a ConstantEffect
with the shared pure `bowDrawSpeed` stat, replacing the old activated Marksman+7.
The stat's percentage is read by the existing ranged animation and Fatigue
owners. It multiplies only bow SHOOT start→max attack; release/follow, crossbow,
melee and casting animations do not receive this bonus. It composes once with
Quick Shot, racial attack speed and physical slow. Standard Heavy0.80 becomes
1.00 draw playback, shortening reference full draw1.00→0.80s (20% less time).
The same-weight full draw still costs4.25 Fatigue and subsequent hold5/s before
other efficiency effects. Faster drawing does not discount the completed draw.
The2026-10-18 audit freezes the reference Fatigue window per attack, so mid-draw
bonus/slow changes cannot resize partial payment. The0.80s timing comparison is
reference-based, not a measured native animation receipt; see the timing audit.

Native ConstantEffect owns equipped lifetime, including ordinary copied ENCH on
poison/temper derivatives. No new timer, retained live-stat cache, input action,
charge payment or save state. The pure reader keeps selected-field queries;
its complete breakdown gains `bowDrawSpeedPercent`. RU/EN effect descriptions
and the existing bow developer supply include the item. Full restart required;
no old-save migration. [Native checks](../KNOWN_ISSUES.md#sanguine-sureflight--native-validation-pending-2026-10-16).

## Devil and Fiend Longbows: shared binding — 2026-10-16

DECIDED / IMPLEMENTED. Focused integration models and the player's cast through
bound replacement in OpenMW 0.51 are TESTED. The user requests the same
binding as [Demon Longbow](#demon-longbow-dedicated-button-binding--2026-10-14)
for `devil longbow` and `fiend longbow`. Both explicitly join the existing
`staff_profiles` registry; old entries retain their order. All three bows
cast with the left arm as of 2026-12-01.
[Bound bow casting hand](CASTING_ANIMATIONS.md#bound-bow-casting-hand--2026-12-01).
The dedicated action (default middle mouse) prepares for 0.6s, holds READY until button-up and pays at
the existing release marker. The ordinary Requiem Bound Heavy Bow replaces the
source for a fixed60s, using the same animation, ammunition, recovery and
conditional original weapon/ammo restoration. No Magicka, spell XP or additional
controller. Their old native Lightning Shield/Bound payload is replaced by one
inert Self selector, so no electrical shield is applied.

Central `staffTest.devilLongbow` and `staffTest.fiendLongbow` retain their own
original ENCH IDs (`devil longbow_en`, `fiend_longbow_en`). All three binding bows
now use explicit capacity300/base cost20 (15 fixed60s casts) and price1500 after
the family economy pass. Initial raw70/14,55/11 and Demon30/6 are superseded. The existing
charge/recharge owner and interruption refunds apply; this does not assert
equivalence to the original autocalculated economy. Each profile has a unique
private binding spell and selector, preserving exact source checks/restoration.
Shared Demon RU/EN descriptions already describe this same effect. Each adds
one copy through the existing developer grant; duplicate issuance remains allowed.

LOAD overrides the two original ENCH records; native weapon links are already
correct. No addon rebuild, physical rebalance, distribution change, dependency
edit, registration or save-schema change. No old-save migration. Full restart
required. [Pending native checks](../KNOWN_ISSUES.md#devil-and-fiend-longbows--native-validation-pending-2026-10-16).

Actual shared input/timeline, GLOBAL charge authority and bound lifecycle models
pass separately for Demon/Devil/Fiend: per-source charge, exact ENCH/source
guards, cancellation/refund, single paid marker/recovery, current-save receipt
replay protection and conditional original/ammo restoration. LOAD replaces only
the reviewed ENCH payloads, with unique fixed60s binding markers and RU/EN
descriptions. Other weapon, channel, enchanting and shared-data consumers pass.
These models do not establish native visual/equipment timing for the new sources.

## Remaining original bow enchantments — 2026-10-16

The original Morrowind bow list now has individual Requiem behavior after the
Devil/Fiend and Sanguine changes above; their native checks retain their own
UNTESTED status. Sanguine's old Self CastOnUse Marksman+7 for30s is replaced by
the passive draw bonus. The Russian source name of `fiend longbow` matches
`demon longbow`, so use IDs to distinguish them.
[Source scope and catalog](../data/morrowind_enchanted_items/README.md).

This remaining-item scope is limited to Morrowind.esm. Tribunal's museum Shadow Bow
`longbow_shadows_unique_x` has its own script/record and original ENCH; it is not
enrolled by the current exact-ID Shadow Bow profile. Museum Auriel and Bloodmoon's
Carnius bow have no original ENCH. Do not automatically treat museum copies or
third-party bows as approved additional profiles.

## Bow charge on release — 2026-10-14

DECIDED / IMPLEMENTED / five focused model suites TESTED / native gameplay UNTESTED.
Every released CastOnStrike bow arrow pays once, even on a miss, physical
Avoidance or an ineligible primary target. Cancelled draws do not pay. Existing
hit effects/eligibility, costs, perk reduction and physical arrow damage remain;
no new explosion on terrain/walls. Empty/insufficient charge produces a physical
arrow only; recharging later cannot empower that already-fired arrow.

Extend the existing `weapon_poison_*` native-ammunition reservation/release owner
for uncoated enchanted bows too. One exact ammo carrier serves both poison and
bow magic. Its original material/damage/AP metadata is published through the
existing origins cache. Native release plus carrier depletion commits one shot;
a very early native hit also confirms release before the deferred local Ack.
The local perk snapshot is sent before equipment confirmation. A paid receipt
belongs to that arrow and firing bow, surviving weapon changes and zero charge.
The Enchanting GLOBAL interface owns payment and existing delivery/impact serial;
the shared ammo owner saves reservations/receipts in its current-version ledger.
No module-cache state sharing between independent scripts is assumed.

Focused models cover misses/cancel/no depletion, first-shot confirmation races,
last paid/empty flights, later recharge, NPC/base and player/perk costs, current
save/load, moved sources, poison coexistence, ammo metadata and original
Ward/Mirror/Sunburst behavior. Native timing remains pending in
[Known Issues](../KNOWN_ISSUES.md#bow-release-charge--native-validation-pending-2026-10-14).

## Auriel's Bow: solar arrow impacts — 2026-10-14

DECIDED / IMPLEMENTED / focused models TESTED / native gameplay UNTESTED.
`ebony_bow_auriel` gains **Auriel's Radiance / Сияние Ауриэля**. A successful
physical arrow hit on Undead (including vampires) or Daedra triggers one Sun
burst: TEST50 damage to each eligible visible actor within10ft (about3m),
excluding the shooter. It works indoors/outdoors, day/night, without weather
or sunlight checks. Living actors/constructs cannot trigger or receive Sun
damage. Allies/summons follow the ordinary Sunburst category rules. Primary
victims receive Sun damage once; the physical arrow remains separate. A lethal
arrow can still trigger the burst against nearby eligible actors.

Central `enchantingMvp.bowOnStrike.auriel` sets TEST capacity1500/base cost25.
Existing Enchanting perk charge economy applies once per released arrow,
including misses, Avoidance and ineligible primary targets. Insufficient charge
leaves ordinary physical damage. Resisted/absorbed/Ward-blocked/Mirror-reflected
outcomes do not refund payment or spend another charge per area victim. No Magicka, Restoration scaling or spell-cast XP.
No middle-mouse activation or new animation is added for this impact effect.

The original master has no ENCH. The existing weapon-record builder adds only
its dedicated ENAM to the original WEAP in all three Requiem addons, preserving
physical fields/Heavy identity/model/icon/script and world distribution; EN
has its English name. LOAD registers an inert CastOnStrike display selector.
Exact artifact identity (including registered poison/temper derivatives) plus
ENCH is required; shared-ENCH foreign items do not inherit the artifact power.

The shared ammo owner and Enchanting GLOBAL send the paid hit center to the shared
Sunburst explosion/LoS/VFX executor. The existing victim-local Sun resolver owns
one Ward/Mirror, absorption and Magic Resistance outcome; no native damaging
payload, extra projectile or parallel defense system. The paid impact serial
persists in current Enchanting state. RU/EN descriptions and the existing test
bow grant include Auriel. No dependency edits, old-save migration or ZIP.
[Pending checks](../KNOWN_ISSUES.md#auriels-bow--native-validation-pending-2026-10-14).

## Bow of Shadows: held Self channel — 2026-10-14

The later Bonebiter LOAD-order failure also interrupted this feature's supporting
content. That shared startup failure is fixed and native channel-record presence
is TESTED; no Shadow Bow design/balance/handler change was needed. Actual channel
casting remains pending.

DECIDED / IMPLEMENTED / focused Lua models TESTED / native gameplay UNTESTED.
The explicitly approved `longbow_shadows_unique` uses the existing remappable
Weapon casting action (default middle mouse). Hold through the shared0.6s
preparation to start invisibility and +10% movement speed; keep holding to
sustain both. Release, interruption, unequip, lost charge or reveal stops both.
It uses the existing Self `eqcastr` pose held after its release marker, like
Hasedoki. Ordinary bow attacks remain available outside the channel.

`staffTest.shadowBow` is the central profile. Current reserve600 supports300s;
provisional upkeep2 charge/s is paid in1-charge/0.5s packets with the existing
prefetch/receipt/refund owner. No Magicka, magic-school scaling, perks or XP.
The original `dram's will` ENCH becomes an inert Self selector with RU/EN
description; this replaces its old timed Invisibility/Speed-attribute payload.
The native weapon record, appearance, distribution and Light physical stats
remain unchanged. The existing developer grant includes one copy of the bow.
No additional vanilla weapon or learnable/disenchantable form is enrolled.

Extend `RequiemMaintainedSelfBuff` through its shared external-channel interface:
exact active weapon/token plus prepaid time authorize a private dispellable
marker. Existing concealment/hearing/reveal rules and capped spell/scroll/potion
rendering are shared; no native Invisibility payload or second stealth owner.
The bow has an independent state so release preserves unrelated concealment.
Speed adds10 to the existing pure movement-percent bonus, not the Speed
attribute; removal subtracts only that contribution. Attack/interaction reveals
and ends the channel. Current load removes saved channel-owned deltas instead
of resuming transient held input; no old-save migration or dependency edits.

`test_shadow_bow.lua` exercises the real maintained owner and actual weapon
input/timeline/GLOBAL charge path with native APIs modeled. It covers paid
holding, both effect lifetimes, source/charge/Dispel/reveal interruptions,
foreign-source isolation, queued markers and current-load cleanup. Existing
spell/scroll/potion, Healing, Demon, Hasedoki animation, eligibility and tooltip
models also pass. [Pending gameplay checks](../KNOWN_ISSUES.md#bow-of-shadows--native-validation-pending-2026-10-14).

## Weapon casting for all explicitly reworked weapon types — 2026-10-14

DECIDED / IMPLEMENTED / six focused Lua model suites TESTED / native gameplay
for newly covered weapon types UNTESTED. The existing `staff_profiles` registry
and `staff_test_player` controller already accept registered weapons without a
staff/bow type restriction. Preserve that owner for swords, daggers, axes, blunt
weapons, spears, bows, crossbows and thrown weapons when explicitly reworked.
Eligibility remains an approved profile plus its exact authored or registered
generated/crafted record; native Self/CastOnUse effects never auto-enroll items.
No additional vanilla weapon is converted by this change.

Fix the remaining staff-specific physical-attack check: a new cast press now
checks one-handed (including `weapononehand1`), two-handed/two-wide, bow,
crossbow and thrown attack groups, plus a profile's explicit custom group.
The existing Use-button guard covers held attacks. Preparation0.6s, unlimited
READY, button-up release, explicit eqcastr profile for current Self weapons,
charge payment/refund and owned effect executors remain unchanged. The main
attack button still performs physical attacks; item casts spend no Magicka/XP.

`test_weapon_self_casting.lua` exercises the actual controller, timeline,
registry and GLOBAL charge owner with mocked native APIs/effect executor for
12 types. It reproduces the one-handed overlap before the fix and passes after;
also covers rejected unreviewed/shared-ENCH items, hold/release, empty charge,
interruption/refund and unchanged ordinary attack input. Existing Healing,
Demon, source guard, Hasedoki and Llothis models pass. No balance, localization,
external dependency or save-format change. [Pending checks](../KNOWN_ISSUES.md).

## Steel bows: Heavy classification — 2026-10-14

DECIDED / IMPLEMENTED / focused models TESTED / native gameplay UNTESTED.
Steel longbow and its enchanted variants (Demon, Devil, Fiend) now use Heavy
classification and the existing Steel launcher base48. The source-to-bound
Demon transition is therefore48→65 before other modifiers/ammunition.
Enchantments and binding behavior are unchanged; steel crossbows stay Light.
See [Combat](COMBAT.md#2026-10-14--steel-bows-are-heavy) for handling/economy values.

## Demon Longbow: dedicated-button binding — 2026-10-14

DECIDED / IMPLEMENTED / focused models TESTED / native gameplay UNTESTED.
`demon longbow` keeps its original record, appearance and distribution, and
`bound longbow_en` becomes an inert charged selector for the existing shared
weapon-casting controller. It is not CastOnStrike. Hold the same remappable
staff action (default middle mouse) for0.6s, retain READY for as long as held,
then release. The unchanged Healing Staff `boundWeapon`/`eqcastr` timeline
reaches its release marker before GLOBAL pays for one fixed60s binding.
Preparation still shows the original bow. Requiem's existing Bound Heavy Bow
and ammunition are created/equipped by the existing bound lifecycle.
This exact source-to-bound replacement bypasses ordinary weapon sheathing/drawing
and stays in hand during cast recovery. The swap controller uses the existing
bound owner's exact-instance check; other weapon changes keep normal presentation.
The extra draw reported by the user is fixed in code and covered by a real-owner
integration model. User subsequently confirms the replacement animation works
in game (TESTED for that transition; camera view unspecified). The subsequent
damage25→20 report persisted after the first fix: the common weapon resolver
also lowercased the case-sensitive native Generated ID. Preserving that ID
restores the existing tier without rebalance. The base Bound Heavy Bow tooltip
now visibly shows Attack65 / Bound / Heavy in OpenMW (TESTED after script reload);
Maelstrom75 remains model-tested only. See [Conjuration](CONJURATION.md).

Use central `staffTest.demonLongbow`: current ENCH capacity300/base cost20,
explicit non-autocalc charge, fixed60s item marker, shared preparation/cooldown,
`bowandarrow` attack exclusion and one temporary starter copy. No Magicka,
school XP, learned spell, Quick or Empowered cast. The fixed item lifetime does
not use Mystic Binding duration scaling; existing bound stats and traits stay
unchanged. Exact source record/ENCH guards apply. Only the intentional exact
bound replacement may continue the original animation recovery; arbitrary
equipment changes still interrupt it. Charge/recharge and payment receipts
reuse the staff path, including refunds when effect dispatch fails.

On expiry or normal bound cleanup, restore original carried bow/ammunition
only in slots still owned by that binding. Save the original object references
with current bound state; preserve manual slot changes and never equip an
original item dropped or transferred elsewhere. No old-save migration.
Native Use/Requiem Quick activation of the inert selector stays blocked by the
existing guards; independent external OSSC activation has the same known
pre-cast-veto limitation as staffs. Normal arrow attacks remain normal attacks.

RU/EN settings call the same action «Магия оружия» / “Weapon casting”; binding
identity is unchanged. Native item/tooltip descriptions include the60s summon.
Models cover paid release, held/early cancellation, exact equipment handoff,
current-save restoration and previous staff/bound consumers. Native bow pose
in first/third person, actual replacement timing and restored bow draw remain
UNTESTED. The [2026-10-17 family extension](#original-demondevilfiend-weapon-family--2026-10-17)
now converts the other original weapon imitations; no external assets edited.

## Bow CastOnStrike delivery — 2026-10-14

DECIDED / IMPLEMENTED; focused Lua models TESTED; OpenMW gameplay UNTESTED.
At the user's request, a bow's CastOnStrike enchantment activates when its arrow
successfully hits an actor, after Requiem physical Avoidance. Applies to authored,
player-enchanted and poison-coated bows by weapon type and ENCH, not an ID list.
Use the exact firing-weapon receipt carried by the shared ammo owner, including
after an equipment swap. Misses/avoided contacts spend charge on release;
insufficient charge leaves physical damage intact. A lethal physical hit can
still deliver an already-paid enchantment. Crossbows, CastOnUse,
constant effects and the arrow's own native enchantment retain their prior routes.

Existing Combat and Enchanting scripts host the new `bow_enchantments*` modules.
GLOBAL debits native ItemData once per confirmed released arrow, including
multi-effect and area payloads; impact never debits it again. Cost is the ENCH base cost, reduced once by the existing player Enchanting
Fundamentals charge-economy bonus, with minimum1; no additional raw-skill bonus.
NPCs without that player perk bridge pay base cost. Autocalc bows derive base cost
and maximum charge from effect records/current GMSTs using the OpenMW formula;
the same capacity is used by the existing recharge menu. Explicit ENCH values
remain unchanged. The old PLAYER refund observer excludes this already-paid route.

Self components affect the shooter; Touch/Target components affect the struck
actor. Area components include nearby active actors in the same interior or the
exterior world, excluding the shooter from secondary splash. Preserve native
magnitude ranges, duration and attribute/skill indices through activeSpells:add
using the ITEM record ID and actual item instance. Native resistance/absorption
remain enabled. Before that application, existing Requiem WardPower blocks,
breaks or Mirror returns the payload to the shooter, without a second charge.
Native Reflect is always disabled and Reflect components are never granted.
Existing Turn Undead/Banish weapon powers run through their shared resolver only
after payment; bound-weapon perk behavior remains separate. Hit VFX/audio are
added locally because the native active-spell API does not play them.

`balance.enchantingMvp.bowOnStrike.test` defines «Тестовый огненный лук» /
«Fire Test Bow»: steel longbow template, Fire Damage15 for1s on Touch, charge300,
base cost10. The existing starter requests one bow and100 ordinary iron arrows;
repeated developer issuance remains allowed. No new fixture full-charge, duplicate
or reissuance tests were added. Current saves retain native item charge/dynamic records,
shot receipts in the shared ammo ledger, and the cached fixture record ID in Enchanting state; no legacy migration. No XP
policy change, content-addon rebuild, third-party change or ZIP is part of this task.

Sources for the engine adapter: [OpenMW 0.51 native projectile handling](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/combat.cpp),
[autocalc cost/capacity](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/spellutil.cpp).
Pending native checks are in [KNOWN_ISSUES](../KNOWN_ISSUES.md).

## Enchanting selection compatibility — 2026-10-13

DECIDED / IMPLEMENTED; focused UI/transaction models TESTED; OpenMW UI UNTESTED.
Validate each item, soul gem and effect candidate against the already selected
slots, even before all three are filled. Keep incompatible candidates visible
but disabled, with the reason in the row and tooltip (item type, capacity,
minimum soul strength, perk soul cap or incompatible dual effects). RU/EN.
Shared `enchanting_rules.selectionStatus` supplies both partial UI gates and
the final creation plan; GLOBAL still validates the transaction.

Do not filter blank items by learned effects. A sword can be selected when only
staff forms are known; those forms then show «Эффект только для посохов».
An explicitly selected staff form blocks a sword until the form is deselected
or replaced. Clicking a disabled candidate leaves earlier selections intact;
clicking a selected row removes it. Evaluate the actual replacement/second-slot
action, retaining the existing single-effect staff and ordinary Master dual
rules. After successful creation, clear all creation slots. NPC service and
gem-shortcut selection use the same compatibility gates. Balance is unchanged.

## Disenchanting menu visibility — 2026-10-13

DECIDED / IMPLEMENTED; native UI confirmation UNTESTED. At the user's request,
omit items whose displayed status is `EnchantingStatusUnsupported` (RU: «Эффект
пока не добавлен в каталог Requiem») from the learning list. Use the shared
status key before selection/pagination, independent of RU/EN translation.
Known, special/unique, removed and ambiguous statuses retain their existing
visibility. This changes presentation only, not learning/destruction eligibility
or the effect catalogue.

## Staff disenchanting and creation — 2026-10-13

**DECIDED / IMPLEMENTED; focused automated models TESTED; OpenMW gameplay UNTESTED.**
User requests the full loop, extending the existing Enchanting menu and GLOBAL
transactions: destroy an eligible staff → learn its concrete effect form →
combine an eligible blank staff and a filled soul gem. Bases come from smithing
plus the explicitly approved found wooden staff. Learning a staff
form does not teach its ordinary spell or the weapon-on-hit archetype. A staff
has one effect even with Master Enchanter. Physical attack and the separate
Staff Casting action retain their current behavior.

Both minimum item capacity and minimum captured-creature soul strength must
pass independently; neither compensates for the other. Existing Enchanting
perk maximum soul caps remain60/120/180/600. No new magic-school skill gate.
Numbers below are **TEST / NOT FINAL**, centralized in
`balance_config.enchantingMvp.staffs`. Soultrap is provisionally Apprentice;
all other forms take the current rank from `spell_catalog`. Individual forms
may override either minimum through central `staffs.effectRequirements[spellId]`;
no overrides are needed for this baseline.

| Rank | Minimum capacity | Minimum soul strength | Current forms |
| --- | ---: | ---: | --- |
| Novice | 20 | 15 | Firesparks; Icewind; Calm Touch; Fear Touch; Ancestral Ghost |
| Apprentice | 40 | 30 | Lightning Jolt; Burden; Calm; Fear; Light; Sunfire; Soultrap |
| Adept | 80 | 90 | Fireball; Chain Lightning; Mass Calm; Mass Fear; Heal Self II; Healing Aura II; Levitation; Sleep; Dremora; Sunburst |
| Expert | 160 | 150 | Fire Shock; Ice Shock; Lightning Ray; Lightning Strike; Mass Sleep; Bonelord |
| Master | 240 | 300 | Reserved threshold; no current form |

| Enchanting base | Requiem capacity | Highest supported rank |
| --- | ---: | --- |
| Wooden (`wooden staff`, found-only) | 40 | Apprentice |
| Steel (`steel staff`) | 120 | Adept |
| Silver (`silver staff`) | 140 | Adept |
| Dreugh (`dreugh staff`) | 180 | Expert |
| Glass (`glass staff`) | 240 | Master |
| Ebony (`ebony staff`) | 280 | Master |
| Stalhrim (`t_nor_stalhrimstaff_01`) | 400 | Master |
| Daedric (`daedric staff`) | 340 | Master |

Only these eight blank record IDs are eligible. Seven are validated against
current smithing recipes/materials. The user's follow-up explicitly permits
found `wooden staff` as an enchanting base. The 2026-10-26 material pass makes
its capacity40, supporting Novice and Apprentice forms with their existing
independent soul gates15/30. It remains non-craftable/non-temperable in the
manifest; no recipe is added. `requiresSmithingRecipe=false` is the explicit
exception in the balance config, not permission for other unlisted bases.
Unknown or generated tempered bases are not inferred from their name.
The seven installed resolved craftable WEAP records
were inspected read-only: staff type5, no script/ENCH. This is not an in-game
playtest. Requiem's shared capacity accessor exposes these capacities in the
enchanting menu; the later compact-card UI decision hides them from ordinary
item tooltips. External masters remain read-only; the
2026-10-26 correction applies capacity in Lua, leaving original native fields
unchanged. Newly created staff WEAP drafts carry the configured native capacity
on their own new records, with the winning source appearance preserved.

Learning sources are explicitly allowlisted: the15 wooden/steel/silver War,
Chastening, Peace, Shaming and Divine Judgement family items; Light Staff,
Silver Staff of Hunger, Silver Staff of Reckoning and Steel Staff of the
Ancestors; plus the three current test prototypes and our own created staffs.
Any script blocks learning. All other artifacts, named special/quest and
unreviewed staffs remain protected by default. GLOBAL recomputes the source
policy and learned key before removal. A weak wooden Sunfire teaches the
ordinary Sunfire form, not its0.5 multiplier. No doubled power/duration,
animal-only restriction, Trebonius combination, Magnus drain or Hasedoki Ward
is copied into the learned catalogue.

Paid enchanters collectively offer all 27 transferable staff forms. Each
form has a provider whose perk admits its minimum soul. The Light Staff
remains found-only. [Artisan repertoires](CRAFTING.md#paid-enchanters--2026-11-12).
Eight transferable forms currently have only
protected authored sources: Lightning Jolt, Dremora, Healing Aura II, Ice Shock,
Levitation, Lightning Ray, Bonelord and Fire Shock. Their player-learning route
is to commission an ordinary staff and disenchant that result; future generic
loot sources can be authored separately. The protected original is preserved.

A stronger soul increases the created staff's charge reserve, not its spell
power: charge=`soul strength ×10`. Recharging a created staff restores
`soul strength ×10`, capped by the native reserve. Authored-staff recharge and
existing one-shot/per-second costs remain unchanged. Normal spell/perk power
and all existing staff executors/animations are reused; no Magicka, school XP,
empowerment, native active payload or parallel charge pool is introduced.

GLOBAL owns generated-record/profile metadata and staff knowledge in current
save state. PLAYER requests the registry after init/load; all consumers resolve
it through the existing staff profile module and the context's Enchanting
interface. Knowledge sync covers saving before a learning reply reaches UI.
Current charge remains native ItemData. No legacy save migration. Creation
consumes one base and one filled gem, keeps condition, and rolls back provisional
output/payment on consumption failure. RU/EN show requirements, single-effect
policy and failures. Ordinary weapon dual/strike and apparel constant formulas
are unchanged.

Creation thresholds do not rebalance the pre-authored roster: for example,
Steel Staff of War still casts Fireball, while a newly enchanted Fireball staff
requires at least Silver/Dreugh capacity. Native gameplay/visual confirmation,
final economy and possible new generic loot sources remain pending in
[Known Issues](../KNOWN_ISSUES.md#staff-enchanting-loop--2026-10-13).

## Original enchanted staff roster — 2026-10-13

Later approved Bloodmoon additions use the same system; see the
[final two casting staves](#final-ten-melee-weapons-and-two-casting-staves--2026-10-18).
The original32-entry roster itself remains unchanged.

2026-11-13. Elemental staff channels use the wielder's Destruction skill for
damage. The staff still supplies its charge and the channel retains the item
as its source. TESTED in RU OpenMW 0.51 with Felen's Ebony Staff. Holding the
staff action on a target reduced Health from 350 to 262 and Fatigue from
98.75 to 16.86. Charge fell from 2400 to about 2268 and damage stopped on release.
The same skill lookup is covered by models for the travelling and hitscan staff streams.

**DECIDED / IMPLEMENTED; focused automated models TESTED; OpenMW gameplay UNTESTED.**
User approves converting all remaining32 Morrowind.esm staffs in one iteration.
Together with Magnus and Hasedoki, all34 originals now use dedicated Staff
Casting. Three prototype fixtures remain available. No expansion/dependency
items are included. The archived enchanted-item catalog is a source snapshot,
not the current staff-effect specification.

Attack remains physical melee. Hold the remappable Staff Casting action
(default middle mouse/wheel click) to prepare; release casts a one-shot effect.
Concentration starts after preparation while held and ends on button-up.
Self effects and summons use the same unmodified OSSC `eqcastr` profile as the
Healing Staff. Target effects retain the existing staff thrust/stream pose.
Wizard's Staff retains that preparation, then shares ordinary Levitation's
Flight Animated adapter. With the attached/enabled mod, supported race/assets
and third-person camera, suspend only the staff pose and refresh any existing
land locomotion after the mod's poll. Paid Levitation stays active. First-person
or unavailable/disabled Flight restores the right-hand `eqcastr` hold at its
release key, without another cast/preparation. Delegated button-up skips our
recovery overlay and never cancels Flight's groups. IMPLEMENTED / focused
models TESTED (including the unmodified Flight0.71 handler); in-game appearance
UNTESTED. No Flight files, settings, movement speed or charge values change.

| Family | Wooden | Steel | Silver |
| --- | --- | --- | --- |
| War | Icewind stream | Fireball | Chain Lightning |
| Chastening | Burden | Sleep on Target | Mass Sleep |
| Peace | Calm on Touch | Calm on Target | Mass Calm |
| Shaming | Fear on Touch | Fear on Target | Mass Fear |
| Divine Judgement | Sunfire ×0.5 damage | Sunfire | Sunburst |

| Original staff | Assigned effect |
| --- | --- |
| Boethiah's Walking Stick | Summon Dremora |
| Crosier of St. Llothis | Healing Aura II on self |
| Felen's Ebony Staff | Ice Shock stream |
| Wizard's Staff | Maintained Levitation |
| Marion's Staff | Lightning Ray stream |
| Trebonius' Staff | Fireball + Chain Lightning per one activation/payment |
| Herder's Crook | Mass Calm, animals only |
| Light Staff | Light; recast retains the ordinary toggle-off rule |
| Peacemaker | Mass Sleep ×2 control power |
| Silver Staff of Hunger | Soultrap,60s |
| Silver Staff of Reckoning | Lightning Strike |
| Silver Staff (`silver_staff_dawn_uniq`) | Sunburst ×2 damage |
| Staff of the Forefathers | Ancestral Ghost ×2 duration |
| Llevule's Staff | Lightning Jolt |
| Steel Staff of the Ancestors | Ancestral Ghost |
| Staff of Ancestral Wisdom | Bonelord |
| Hellfire Staff | Fire Shock stream |
| Staff of Magnus | Existing strong Magicka-transfer stream |
| Staff of Hasedoki | Existing strong maintained Ward |

Llothis deliberately replaces the old harmful Self enchantment. Herder's Crook
accepts living creatures of native `Creature.TYPE.Creatures` only, after common
eligibility/LOS rules; NPCs, humanoid creatures, undead, Daedra and constructs
are excluded. Sleep retains its existing out-of-combat and level/power rules.
Sun effects retain their undead/Daedra restriction. Summons retain the common
placement, limit, duration/perk and current-save owners; Forefathers multiplies
normal duration, not the number of summons.

Extend the existing release/channel executors, native ENCH charge ledger and
IE/MWE presentation. Staff activations spend no Magicka, award no school XP
(including Illusion effect-time XP), and cannot be empowered. Existing spell
skill/perk formulas are reused as in the prototypes; final staff-specific
scaling/Enchanting discounts are not decided. These are not skill25 scrolls.
A launched/queued hostile effect stays paid on a miss or resisted impact.
Failure before accepted dispatch refunds the pending charge receipt; GLOBAL
carrier/target failure after dispatch is spent, like other external releases.

Soultrap uses the shared owned bolt and victim-local Ward/Mirror, absorption
and MR outcome, then applies one native Soultrap source with defenses explicitly
skipped on that final add. Native soul/gem capture remains the engine's job.
It causes no Health/Magicka/Fatigue damage and never consults native Reflect.
TEST20 is its Ward hit power; partial MR does not shorten the60s mark, full MR
rejects it. The private payload is not a learnable spell.

All new numbers are **TEST / NOT FINAL** in `balance_config.staffTest`:
charge reserve600/1200/1800 for wooden/steel/silver families,2400 for named staffs;
one-shot cost60,120 for Trebonius/Peacemaker/Dawn; channels30charge/s,
60charge/s for Ice Shock/Lightning Ray/Fire Shock, paid in0.10s intervals.
Wizard's Staff uses0.50s intervals (15charge each, still30charge/s), with the
existing one-interval prefetch. Its former0.10s interval could exhaust between
PLAYER/GLOBAL replies or on uneven frames and drop Levitation (`staff-unpaid`).
The provider still keeps at most two paid intervals; consumed intervals are
spent, pending unconsumed receipts are refunded by the existing cancellation.
This timing fix is IMPLEMENTED / delayed-payment models TESTED; confirmation
in OpenMW after a full restart remains UNTESTED.
Common preparation0.60s/cooldown0.80s unchanged. Stronger variants use×2,
wooden Sunfire×0.5. Magnus/Hasedoki and prototype numbers are unchanged.
Levitation maintains a bounded paid-time buffer; exhaustion removes only its
own Levitate contribution. Stream tip offsets inherit the TEST silver-staff
calibration and need visual review on the other staff models.

Each of32 converted WEAP records links to a dedicated Requiem ENCH, preventing
shared vanilla ENCH changes from altering other items. Original IDs, scripts,
models, physical stats and world placement are preserved. OpenMW's installed
LOAD API lacks a weapons collection, so `tools/build_staff_records.py` writes
only these overrides into Requiem/base/RU/EN addons; all unrelated records are
byte-preserved. EN names are localized; LOAD creates inert RU/EN effect rows.
Third-party files and Morrowind.esm are read-only. Restart OpenMW to load the
records; no legacy-save migration. Existing current effect/save owners remain
in use. Original-staff fixtures are issued again by the existing start/load handshake
for this combined playtest; duplicates are explicitly allowed. No grant checks
were run, and old carried items are not migrated.

Automated coverage: all roster release routes, combined dispatch, Sun scale,
mental power and animal-only area relay, self-buff/aura marker and summon
placement/duration, all new streams and paid Levitation at30/60/144FPS,
Soultrap defense/native-add/no-damage, ordinary spell/scroll consumers,
localization and narrow native record preservation. Full gameplay, actual
soul capture, native save/load, animation and tooltip appearance remain
[UNTESTED](../KNOWN_ISSUES.md#original-staff-roster--2026-10-13).

## Staff of Hasedoki — 2026-10-13

DECIDED / IMPLEMENTED; focused model tests TESTED; OpenMW gameplay/visuals UNTESTED.
User chooses a very strong Ward. This replaces the original temporary Resist
Magicka enchantment. Preserve `staff_hasedoki_unique`, its native physical
stats/model/value and `hasedoki's hand` ENCH identity. LOAD replaces that ENCH's
payload with one inert localized Self marker; protection belongs entirely to
Requiem's existing Ward owner. It blocks spells without reflection.

TEST / NOT FINAL: `staffTest.hasedoki.ward` sets400WP,400WP/s charging/recovery,
80% multiplicative physical damage reduction. Uses the common empty start,
0.75s regeneration pause after a hit, break/stagger/lockout, HUD and VFX.
`staffTest.hasedoki` retains native capacity525 and sets3charge per0.10s
(30charge/s); central staff preparation remains0.60s. Hold the remappable Staff
Casting button (default middle mouse) to maintain; release stops. Ordinary
attack remains melee outside casting. By explicit user correction, Hasedoki uses
exactly Healing Staff's shared unmodified OSSC `boundWeapon` / `eqcastr` profile.
After preparation/release marker, hold that same animation state throughout the
Ward; button-up stops protection and resumes its recovery. No melee thrust or
follow-through for this profile, no asset/dependency edit or balance change.

The shared staff owner authenticates the original record/ENCH and sends its
GLOBAL-paid time to `RequiemReflectChannel`. One interval is prefetched to cover
asynchronous payment; missing paid time stops protection. No Magicka payment,
Improved Wards scaling/refund, empowerment or school XP. Silence does not block
item casting; source loss, menus, release and Ward break use normal cleanup.
No native Reflect or second native Shield/Resist Magicka effect. The original
artifact is already included in the developer staff inventory. No new grant
checks, migration, public spell or NPC staff controller are added.

Focused tests execute the real Ward owner and shared WP/hit functions, the
staff payment/provider bridge at30/60/144FPS, source/release/break cleanup,
ordinary-Ward isolation and inert Self ENCH/RU/EN parameters. The actual input
and prepared timeline also cover early cancel, six-second OSSC hold with paid
continuation, same-state recovery and interruption/reset cleanup; Healing
retains its button-up release. Appearance and
full-load-order combat remain pending in [Known Issues](../KNOWN_ISSUES.md#staff-of-hasedoki--2026-10-13).

## Developer staff inventory — 2026-10-13

The user also requests varied filled gems for enchanting tests. The same
startup/load grant supplies five copies of each entry in
`staffTest.filledSoulGemGrants` (`enabled=true,count=5`):

| Gem | Captured creature | Current soul strength |
| --- | --- | ---: |
| Petty | Mudcrab | 5 |
| Petty | Kwama Forager | 15 |
| Lesser | Skeleton | 30 |
| Common | Scamp | 100 |
| Greater | Storm Atronach | 150 |
| Grand | Golden Saint | 400 |

Strength is read from the actual creature record by existing enchanting rules;
these source values were inspected read-only in the current content order.
Set native ItemData.soul before moving each stack into inventory; no synthetic
creature, changed soul value, perk grant or extra save/grant ledger. This covers
an insufficient soul and Novice/Apprentice/Adept/Expert/Master minima. Perk
maximum-soul caps remain active. IMPLEMENTED / Lua syntax checked / native
issuance UNTESTED. Repeated test issuance remains allowed without grant tests.

Same-day user addition: the existing startup/load handshake also grants three
blank copies of every current enchanting base: wooden, steel, silver, dreugh,
glass, ebony, stalhrim and daedric. `staffTest.blankStaffGrants` controls
`enabled=true,count=3`; IDs come directly from `staff_enchanting.bases`. Use the
original unenchanted records, without charge initialization or a new grant
ledger. IMPLEMENTED / Lua syntax checked / native issuance UNTESTED. No grant
amount, charge, duplicate or reissuance tests were added or run.

DECIDED / IMPLEMENTED; focused models and isolated native issuance TESTED.
Full-load-order UI and actual engine save/load remain UNTESTED.
At the user's request, the existing developer staff grant now adds one of each
of the 34 enchanted staff records originating in Morrowind.esm, including Magnus,
plus the existing three prototype staffs. `staffTest.originalStaffGrants`
controls enabled/count/explicit record IDs; no Tribunal/Bloodmoon/TD/OAAB records.
Original items use their active native records and ENCH charge capacities; no
new record clones or changes to physical stats/world distribution from issuance.
All34 originals now use the approved staff roster above. Disenchanting design
is separate from these casting assignments.

The three prototype fixtures retain their existing grant ledger. The34 originals
are issued again through the existing startup/load registry handshake, so the
combined playtest receives current charged ENCH records without migrating old
carried copies. PLAYER retries only until the registry is acknowledged. Duplicate
temporary copies are explicitly acceptable; there is no new duplicate guard.
The RU/EN notification describes the full converted roster and shared controls.
User scope decision: temporary item grants do not require full-charge, duplicate
or save/load issuance checks; repeated grants are acceptable during development.
Do not add or repeat those checks without an explicit request.

## Staff of Magnus — 2026-10-13

**DECIDED / IMPLEMENTED; isolated native transfer/payment TESTED;
full gameplay and visuals UNTESTED.** User replaces the artifact's old defensive
Spell Absorption + Restore Health enchantment with a very strong held Magicka
transfer stream, sharing the new Expert [Mysticism spell](MYSTICISM.md#absorb-magicka-stream--2026-10-13).
The old catalog JSON remains a historical runtime snapshot, not the updated
artifact specification.

Keep `staff_magnus_unique`, its model, physical stats/value and world distribution.
Requiem LOAD replaces only its existing `wrath of magnus` ENCH with an inert
localized display marker; the audited Morrowind catalog has exactly one owner
of that ENCH. No cloned artifact record; the developer inventory grant above
now includes one original Magnus at the user's request. The shared staff registry
requires both the original record and ENCH identity; another weapon carrying
that ENCH is not recognized as Magnus. The three prototypes remain separate fixtures.

TEST / NOT FINAL config: `mysticismAbsorbMagicka.staffMagickaPerSecond=150`,
range100ft, shared staff preparation0.60s,0.10s intervals. `staffTest.magnus`
preserves capacity5700; base6charge/tick =60charge/s, using the existing charged
staff source and GLOBAL exact-item reserve/finalize/refund. Default middle mouse
held after preparation sustains, release stops; ordinary attack remains melee.
No player Magicka, school XP, empowerment or new staff skill scaling. The internal
`requiem_magnus_absorb_magicka` provider is not a learnable spell. Shared staff
first/third-person offsets are copied into its own central profile for later
visual tuning; the original artifact model has not yet been visually calibrated.
RU/EN inventory/magic descriptions read transfer rate from the same config.

Uses the shared Mysticism resource-transfer/defense outcome. Target depletion
returns nothing; no Health fallback, regeneration or defensive absorption remains
on this ENCH. Spent intervals are not refunded on misses/defenses. NPC staff
casting is not added by this player-controller extension; independent external
OSSC activation still has the previously documented inert-ENCH bypass limitation.

Isolated OpenMW0.51.0 loads the original artifact/one-marker ENCH and Expert
spell, verifies real target7→0/player10→17 transfer, charge5700→5694.00098
(native fractional recharge), and cancellation refund. Models verify source
identity, no cloned artifact record, no Magicka/school-XP expenditure, ordinary staff
regressions and current receipt persistence. Full native hold/release/aim/UI,
recharge and current save/load remain pending in
[Known Issues](../KNOWN_ISSUES.md#absorb-magicka-and-staff-of-magnus--2026-10-13).

## Staff casting controls — provisional decision, 2026-10-12

Status: **DECIDED (temporary); isolated Fireball, Firesparks and Healing test staffs IMPLEMENTED / full gameplay UNTESTED**.
All34 original enchanted staffs are converted under the approved roster above.

Latest user decision supersedes attack-button casting: normal attack performs
physical staff melee; a separate remappable Staff Casting action prepares/casts
magic. Default is holding/releasing the middle mouse button (wheel click, not
wheel scrolling). No mode switch. Current implementation covers the
three isolated Fireball/Firesparks/Healing test staffs and all34 originals.

Spell assignments are approved above. Final charge balancing and staff-specific
scaling/Enchanting perks remain undecided. Blank-staff creation now follows the
Staff disenchanting and creation section above. The Fireball prototype below
has explicit TEST charge values. The previous proposals are superseded by the approved roster above.

## Fireball test staff — 2026-10-12

IMPLEMENTED / focused mocked-engine tests TESTED / OpenMW gameplay UNTESTED.
One dynamic, localized silver-staff-template item is granted once per current
save. Only its exact generated record uses dedicated-button casting in weapon
stance. Hold Staff Casting for TEST0.6s preparation to `thrust max attack`, then remain
at READY indefinitely while held. Button-up after preparation starts the thrust
to `thrust min hit` and one projectile, then small follow-through. Early button-up
cancels without a queued shot. Preparation completion never auto-releases. Skip
the native physical HIT key; no repeated shots while held.
Segment transitions explicitly remove the previous retained native animation
before playing the next segment at its boundary pose. OpenMW otherwise keeps
an existing group's frozen speed and old stop key; a second play call alone
cannot resume/replace it. This fixes the reproduced model freeze after READY;
corrected native gameplay remains UNTESTED.
Unenchanted staffs and unrelated weapons retain current behavior. New prototype records inherit the
ordinary silver staff's physical damage; value remains zero and no MWScript.
A real CastOnUse ENCH stores charge and an inert custom Fireball display marker;
there is no second native damage payload. Do not start a cast during held melee input or an active native
weapon animation. Suppress physical attack only during staff preparation/READY/
release/recovery, not while merely equipped. Settings → Requiem → Casting exposes
Staff Casting. Until assigned, middle mouse is read directly; a built-in custom
binding replaces that default, clearing restores it. OMWInputBindings is read-only.
Existing old generated records are not migrated; use a fresh test
session/character to receive the newly enchanted template-inheriting fixture. Attack tempo ignores its
explicit cosmetic animation tag.

Release delegates to `RequiemTargetedSpells.releaseStaffTest`, sharing normal
Fireball aim, projectile owner/receipt sequence, explosion, victim-local
Ward/Mirror/absorption/resistance and caster perk profile. No second native/SFP
spell, learned-spell requirement, empowerment, Magicka payment or school XP.
The prototype's charge capacity600/base cost60 are TEST, not final staff balance.
Charge is the native Item.itemData.enchantmentCharge field, initialized explicitly
full for native/IE display and saved by the engine. Shared enchanting_rules reads
nil as full; existing Requiem recharge uses the same field. No duplicate charge pool or independent recharge implementation.

Charge preflight blocks empty preparation. At the release marker, PLAYER asks
GLOBAL to validate the exact equipped item and debit charge; only its paid reply
permits the shared Fireball enqueue. PLAYER inventory handles cannot write
ItemData. Failed dispatch/interruption sends Cancel; successful enqueue sends
Finalize. Token receipts make duplicates harmless. Saves preserve the GLOBAL
ledger and PLAYER release outcome: loading a waiting cast cancels payment,
loading a launched cast finalizes it. Cell identifiers, not Cell userdata, cross
events and enter saved receipts. Early cancel/READY/melee do not spend.
The native payment/refund round-trip is TESTED on OpenMW0.51.0; full input,
animation/projectile and native save/load remain separate pending checks.
Existing Enchanting weapon-efficiency observation also attempts a PLAYER write;
its silent failure is a separate KNOWN ISSUE, so no perk refund is promised for
this test. No new staff scaling or discount is introduced.
Native enchanted-item Use and Requiem QuickCast must not activate the inert
selector: use Staff Casting while wielding the staff. IE/MWE public tooltip
adapters show Fireball, current/max charge and BASE cost instead of applying
vanilla Enchant skill reduction to the displayed cost. No dependency edits.
The MWE magic-item list composes its original builder and shows the same base
cost/current charge, retaining selection, tooltip and hidden-charge settings.
Independent direct OSSC hotkey/API activation has no general public pre-cast
veto; that external bypass is not covered by these Requiem input guards and
must not be used for this prototype's inert ENCH.
The ordinary Fireball's existing skill/perk scaling is retained for this test;
no virtual skill25 rule is assigned to staffs. Origin uses existing first-person
reticle / third-person actor aim, not a tracked staff-tip bone.

`balance_config.staffTest`: enabled, template silver staff, spell requiem_fireball,
value0, maxCharge600, chargeCost60, no physical-damage override, prepareSeconds0.6, release/recovery animation speed1,
post-release cooldown0.8s, animation watchdog4s (excludes READY hold), record-request
retry2s. Preparation speed fits the native start→max-attack segment to0.6s. Equipment/cell changes, menus, death,
incapacity, hit recovery, guard or another casting mode cancel pending release.
Obstructed muzzle does not launch. Global record/grant and player record identity
are saved; transient animation/projectiles are not replayed. No legacy migration.
Animation keys exist in the original first/third-person KF resources; this is
not proof of live appearance or input. See [pending checks](../KNOWN_ISSUES.md).

## Firesparks stream test staff — 2026-10-12

DECIDED for this prototype / IMPLEMENTED / model TESTED / full gameplay UNTESTED.
Add a second once-granted silver-staff-template item, «Тестовый посох огненных
искр» / “Firesparks Test Staff”, with its own real charged ENCH and inert marker.
Both fixtures use shared staff profiles, native content, input, GLOBAL payment
and IE/MWE presentation; there is no parallel spell-delivery implementation.

Hold Staff Casting (middle mouse by default). After the common0.6s preparation,
play max-attack→min-hit and hold that staff pose while the stream runs. Unlike
the single Fireball release, this concentration source starts while held and
stops on button-up, playing the existing small follow-through. Native physical
HIT is never played for magic; ordinary attacks remain melee. Early release,
menus, switching equipment/cells, death, incapacity or another cast cancel.

Use the existing `requiem_firesparks` channel through `RequiemDetectChannel` and
`stream_channel`, sharing stream collision/VFX, caster skill/perks, canonical
Burning and victim-local Ward/Mirror/absorption/resistance. Existing base20 Fire
DPS,25ft range and0.10s stream ticks are unchanged. No Magicka, learned-spell
requirement, empowerment or school XP. Like the Fireball item source, Silence
does not block this authenticated staff. Staff owns the weapon pose and melee
suppression; the provider does not replace it with spell/scroll hand animation.
The stream has a separate calibrated staff-tip origin in the shared aim module.
User screenshot050 (2026-10-12,23:07:48) shows the previous hand origin visibly
right/below the silver staff's tip. First-person emission now uses the rendered
inverse-view transform with forward55/right-7.5/down-4 world-unit offsets,
matching the tip's approximate viewport position at3456×2168 and vertical FOV60°.
It converges toward the reticle hit/range; a blocked camera-to-tip segment or a
target behind/on the muzzle plane suppresses emission without refunding paid time.
Third person uses actor-relative forward65/right0/down0 from shoulder height;
the orbit camera cannot steer it. All offsets live in
`staffTest.stream.emissionOrigin` and remain TEST calibration. OpenMW0.51's public
animation API exposes bone existence and attached VFX, but no bone-position
getter; this is an approximation for the frozen silver-staff pose, not exact
attachment. Visual alignment after this change, other FOV/races/scales and third
person remain UNTESTED. Ordinary spell and Fireball-staff origins are unchanged.

`staffTest.stream` TEST balance: charge600, chargeCost3 per tickSeconds0.10,
chargePerSecond30. GLOBAL validates the exact equipped instance and confirms each
payment; only then is0.10s emission credit available. One credit is consumed once,
then its receipt is finalized. Pending/unconsumed credit is refunded on stop/load;
consumed channel time remains spent, including obstructed aim or a miss. While a
payment is pending there are no free segments or catch-up bursts; low frame rate
or delayed acknowledgements may reduce actual stream throughput. Physical flight
advances by real frame time, independently of paid emission time. Empty charge
stops the channel and requires a new button press after recharge.

The GLOBAL ledger retains only pending receipts and a terminal-token watermark
per actor, avoiding growth on continuous casts. Current saves persist both fixture
maps and payment state; held input/active stream never resumes automatically.
Use a fresh test character/session after this fixture-schema change; no legacy
migration. Native isolated OpenMW0.51.0 verifies both new records and the stream
600→597 debit/refund round-trip. The user's screenshot confirms a rendered held
staff and stream before the origin adjustment. Full held-cast lifecycle,
post-adjustment alignment, damage/defenses, charge depletion/recharge and native
current save/load remain pending.

Item database является общей основой для:

- material classification;
- crafting;
- upgrading;
- pricing;
- weapon/armor balancing;
- UI information.

## Healing self-cast test staff — 2026-10-13

DECIDED / IMPLEMENTED / focused models TESTED; the replacement animation's
installed-game appearance and complete input lifecycle remain UNTESTED.

The third once-granted fixture is «Тестовый посох исцеления» / Healing Test Staff,
using the silver staff template and ordinary physical damage. After reviewing
the mirrored quickbuff, the user rejected that result and requested the existing
aimed OSSC animation. `staffTest.healing.animation` now explicitly uses
`boundWeapon` / `eqcastr`, the same unmodified group and start/release/stop keys
as ordinary aimed spells (including Fireball). Mechanical delivery remains Self.
The four Requiem `requiem_staff_self` KF files, their builder/hash manifest and
derivative notice are removed. No replacement asset or external edit is needed;
original OSSC files and ordinary spell profiles remain unchanged.

Hold the existing dedicated Staff Casting action (middle mouse by default) for
0.6 s, then release. Shared `cast_animation` owns one continuous preparation →
READY freeze → resume → release-marker → recovery. READY never releases on its
own. Early release cancels. At the release marker the pose freezes while GLOBAL
reserves charge on the exact equipped staff; only a valid paid reply applies one
heal. Interrupted, missing-animation or rejected casts cancel/refund through the
existing receipt protocol. No second animation is started at READY or release.
Fireball/Firesparks retain their existing weapon-thrust routes.

Reuse `RequiemRestorationHealing.canRelease/applied` for existing Heal Self II:
base40 Health, living-only classification, Health cap, existing Improved Healing
using actual base Restoration and Respite, plus existing impact VFX. No new
healing formula, native Restore Health payload, Magicka cost, cast XP, learned
spell requirement, empowerment or virtual scroll skill25. Ordinary Restoration
spell/scroll behavior and formulas remain unchanged. A full-Health cast can
still be accepted (including existing Respite behavior).

`staffTest.healing` contains TEST capacity600/base charge cost40, marker/ENCH IDs,
self range, Restoration school, RU/EN presentation and the explicit animation
route (ready lead0.05s). Shared Enchanting efficiency/recharge rules still apply.
Native ENCH contains only an inert display marker; use the dedicated staff action.
These are prototype choices, not final staff balance/scaling. The full roster is implemented above;
direct OSSC bypass and Enchanting refund issues remain open.

The focused staff preparation/payment model also checks that the selected
animation matches ordinary Fireball's aimed group and keys. Staff and shared
prepared-animation regressions pass. Earlier isolated OpenMW0.51.0 checks of
the unchanged healing/payment path confirmed Health1→35 (that actor's maximum)
and charge600→approximately560; they do not establish the new eqcastr pose.
Native first/third-person appearance with a held staff, complete middle-button
lifecycle, UI/perk combinations and current-version save/load need in-game review.
No old-save migration. Restart OpenMW to discard cached removed KF resources.
The fixture record is unchanged; a fresh character is needed only if the save
predates the Healing Test Staff itself.

## Canonical equipment sources — FINAL

Допустимые источники:

- Morrowind
- Tribunal
- Bloodmoon
- OAAB Data
- Tamriel Data

WEP полностью исключён.

Не использовать:

- WEP models;
- WEP items.

Community Equipment Integration не используется.

## Material tagging — FINAL architecture

Каждый поддерживаемый weapon/armor должен иметь
явный physical material tag там, где это возможно.

Не определять material через ненадёжный substring fallback,
если item уже может быть внесён в canonical database явно.

## Craftability and material are independent

Каждый item может отдельно иметь:

- material;
- craftability;
- upgradeability;
- perk requirements;
- material requirements.

Material tag сам по себе не означает,
что предмет можно craft/upgrade.

## Unknown material audit — CURRENT WORK

Ранее оставалось:

74 equipment items без окончательно определённого physical material:

- 31 weapons;
- 43 armor.

Также были отдельные model ambiguities,
которые требуют visual/model inspection.

Не присваивать material наугад только ради закрытия списка.

## Model inspection

Если material неочевиден из record/data,
разрешается проверять actual model/texture used in game.

Visual evidence можно использовать как дополнительный источник
для material classification.

## Gems

Precious gems относятся к Misc/resource classification,
а не к обычной алхимии.

## Testing / debug catalog

Requiem Test Chest используется как удобный testing tool
для supported equipment/consumables.

Debug distribution не является world distribution design.

Не путать выдачу предметов в test chest с их окончательным placement в мире.

## Morrowind enchanted equipment catalog — 2026-10-11

DECIDED / IMPLEMENTED / source extraction and actual OpenMW startup export TESTED.
Extend the existing equipment export → openmw.log → static Lua/JSON/CSV workflow.
The existing equipment_catalog already contains all 315 enchanted WEAP and 83
ARMO originating in the supplied Morrowind.esm; retain their material/smithing
metadata. Add the missing 309 CLOT (including rings, amulets, robes, belts and
other clothing), and 129 BOOK scrolls in a separate category. This catalog's
scope is Morrowind.esm only; the broader equipment catalog's supported sources
are unchanged. Do not use sourceGroup=base to exclude expansions: that group
also contains Tribunal/Bloodmoon records. Use the exact ESM-derived ID index.

Preserve original ESM/ENCH evidence separately from final active-load-order
OpenMW records and existing Requiem classification. Current mod overrides are
visible in the runtime snapshot, never presented as original Morrowind values.
This catalog does not drive gameplay. No rebalance or enchanting-system change.
2026-10-17 scoped follow-up now reviews111 simple elemental melee rows and
integrates their explicit policy; the other725 remain pending. The original
source/runtime exports keep their collection-date values. See the
[current review](#simple-elemental-melee-enchantments--2026-10-17).
The remaining manual review is unfinished: artifacts, quest, scripted and special
unique items are blocked by default; unreviewed rows are also blocked. Learn an
effect archetype rather than its found magnitude/duration/charge. Smithing
support/upgradeability does not imply disenchant permission.

See [catalog and collection instructions](../data/morrowind_enchanted_items/README.md).

After collection, the user requested removal of runtime log recording. The ENCH
startup collector, registration, helper/index and config switches were removed;
the offline source extractor, saved log parser, all catalogs and manual fields
remain. The historical manual weapon audit is unregistered. No startup/update
export runs. Removal is statically verified; native restart after cleanup UNTESTED.
