## Muffle in every stance — requested direction, 2026-11-15

DECIDED direction / UNIMPLEMENTED. User wants Muffle to reduce movement noise
regardless of Sneak stance, while100% Muffle plus Invisibility must not by
itself replace close-range stealth skill. Current Sneak-only implementation
below remains shipped behavior until the safeguard is selected. No magnitude,
upkeep, empowerment, reveal, source ownership or save changes were made.
[Stealth direction and constraints](STEALTH.md#all-stance-muffle-direction-and-invisible-close-presence--2026-11-15).
[Original spell/enchantment audit](../audits/STEALTH_COMPARISON.md#уточнение-полное-приглушение-и-невидимость--2026-11-15)
distinguishes run restrictions/exclusive spell sources from100% equipment Muffle;
it does not claim a verified universal anti-Invisibility detection radius.

## Nightmare during natural sleep — 2026-11-04

DECIDED / IMPLEMENTED. Nightmare also accepts the exact ongoing natural
bed-sleep episode of Teruise Girvayne. The victim checks it before Ward, on
Ward return and at each damage tick. No spell source, knockout debt or spell XP
is created by going to bed. The existing Nightmare damage, defenses, XP, crime,
Dispel, save and exact-hit exception stay shared with magical Sleep. Ordinary
successful hostile contact, even at zero damage, wakes her. A miss preserves
sleep. A new night cannot inherit an old Nightmare. Magical Sleep continues
to require its confirmed marker and real knockout lease. This extends the
older scope in the Mass Sleep/Nightmare section.
[Night routine](NPC_AI.md#teruise-girvaynes-night-routine--2026-11-04).

## Player as a mental spell recipient — 2026-11-03

IMPLEMENTED. The player is immune to Calm, Fear and Frenzy in all eight spell variants. Eligibility is checked per recipient before Ward, absorption or application. The other nine mental spell entries can affect the player under their usual conditions. The existing victim owns Ward/Mirror, absorption, resistance, level gate where applicable, refresh, dispel and expiry. The player threat state supplies the existing outside-combat condition. Confirmed Sleep uses the native knockout lease. Nightmare still requires that exact Sleep. Silence blocks ordinary casting and Sound slows preparation. The player sees the confirmed duration including MR shortening, with the public spell name in Magic and its neutral icon on the HUD.

Calm, Fear and Frenzy use their existing AI behavior on eligible NPCs and creatures. An area cast can affect these actors even when the player is inside its radius. Charm applies its native modifier, whose ordinary disposition use is on NPCs. [Verification](../KNOWN_ISSUES.md#actor-to-actor-magic--2026-11-03).

# Иллюзия — согласованный каталог и дерево перков

## 2026-10-25 — Shared Blind player darkening

2026-11-08 presentation refinement: Active Effects explains the source's
isolated miss chance with the shared75% combined cap and source-only nonlinear
veil darkening (Blind100 currently75%/60%). Read effective committed power from
the existing control owner for scripted Blind/Sound/Charm and level-limited
controls; never display the private lifetime carrier's1 as mechanical strength.
The boots' nonharmful custom CE remains MR-independent, while hostile spell
Blind is weakened once before its accepted snapshot. No caster/recipient,
resistance, crime/XP, visual or save policy changes.
[UI status and checks](../KNOWN_ISSUES.md#numeric-active-effect-consequences--2026-11-08).

DECIDED / IMPLEMENTED; automated visual/content/source/consumer models TESTED;
actual OpenMW rendering and worn gameplay UNTESTED. The existing aggregate
`illusion.blindPenalty.effectId` now has a Player-only visual consumer in
`scripts/Requiem/blindness_player.lua`. Spell-owned additive deltas, worn items
and other sources with that exact custom effect share one read-only aggregate.
The visual does not use or modify native Blind, engine fades or gameplay state.

Central `illusion.blindPenalty.playerVisual` values are TEST / NOT FINAL:
`maxOpacity=.60`, `powerExponent=.5`, `fadeInSeconds=.2`, `fadeOutSeconds=.2`.
Target opacity is `.60 * sqrt(clamp(power / maxPower, 0, 1))`: strength20/40/100
means26.83%/37.95%/60% world darkening. Maximum remains partial, independently
of full mechanical Blind100. A noninteractive Requiem layer before native HUD
uses the existing white texture tinted black and relative viewport size; HUD/
menus stay readable. Menus/pause hide the veil; expiry/removal fades it out.
Death, load, inactive, failed queries or invalid/disabled config clear only our
visual. No UI/texture allocation before a positive effect and no steady-state
UI updates. Current opacity/handles are derived, never serialized; after load
the restored aggregate supplies the new visual without adding/removing sources.

The existing weapon Avoidance and NPC observer consumers stay authoritative:
Blind100 contributes to the same75% total passive miss cap and removes visual
NPC confirmation at100, while hearing/current Combat remain. No change to the
spell's20/40 power, one defense outcome, duration, costs, perks or target rules.
Player reception/NPC casting of the mental spell is still unsupported; this
change enables the Player visual for an actual custom aggregate, including the
new worn boots source, without silently enabling other mental spell transport.
[Boots source](ITEMS.md#boots-of-blinding-speed-use-shared-blind--2026-10-25).
[Native checks](../KNOWN_ISSUES.md#shared-blind-visual-and-blinding-boots--native-validation-2026-10-25).

## 2026-10-18 — Suldreni contact reuses Frenzy

DECIDED / IMPLEMENTED / actual paid GLOBAL→Prepared→victim-local owner and
Bipolar/Frenzy/control regression models TESTED / native gameplay UNTESTED.
Suldreni's Mace (`dwarven mace_salandas`) adds fixed Frenzy power30/5s
through the same paid receipt and victim-local `onWeaponContact` authority used
by Bipolar. Its central `mentalControl` profile is re-authenticated, with no
caller-controlled values or native generic mental payload. The common dispatcher
recognizes both mental profile forms without adding another controller.

Use the existing Frenzy definition, eligible living NPC/Creature targets,
strongest-control slot, one absorption/MR-adjusted level decision, nearest-target
combat behavior and exact native-source cleanup. Ward/Mirror remain projectile
defenses and are bypassed for contact. No skill/empower scaling, Magicka payment,
school XP or additional Illusion crime; weapon assault stays. Existing `fromWeapon`
queued/deferred current-load owners continue without payment/defense replay.
Frenzy retains its ordinary interaction with damage and Courage; this adds no
new cure or immunity. Bipolar's immediate Fear/Courage sequence is unchanged.
[Sixth-batch balance](ITEMS.md#sixth-ten-reviewed-melee-weapons--2026-10-18).

## 2026-10-18 — Fork equipped Silence uses the native aggregate

DECIDED / IMPLEMENTED / actual equipped-ledger/casting/controller/provider/UI
models TESTED / native gameplay UNTESTED. Fork's private constant effect
is Self Silence1, with no old Magicka drain or contact damage. Native equipment
Silence is resistible; the existing equipped-effect ledger also owns a binary
native Silence contribution while the authenticated Fork is held, so wearer MR
does not bypass the curse. The same native aggregate cast gate handles it;
there is no new Fork-only gate, public spell, mental victim owner or timer.
Only the own saved offset is removed on unequip; foreign Silence stays.
The existing attribute-owner0.1s update interval/processing eligibility applies;
no synchronous equip callback or faster polling was introduced. Native first
frame/equipment timing remains pending. The resistance reason is verified in
[OpenMW0.51 spell resistance](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/spellresistance.cpp)
and its equipment effect path; native CE alone would not guarantee this curse.

Ordinary Player/NPC spells/preparation/channels retain the existing Silence
rules. Scrolls/item casting and already maintained buffs keep their existing
exceptions. A canceled cast now preserves physically held Quick/Use edges:
one-frame Silence followed by its removal cannot rearm a cast without a fresh
press. Animation profiles, preparation, READY and button-up release stay.
[Fifth-batch contract](ITEMS.md#fifth-ten-reviewed-unique-melee-weapons--2026-10-18).

## 2026-10-18 — Bipolar paid contact uses existing Fear/Courage owner

DECIDED / IMPLEMENTED / asynchronous owner/paid receipt/defense/UI and ordinary
Fear/Courage regressions TESTED / current-batch native smoke reported OK by the
user (2026-10-18); specific mental-effect edge-case matrix UNTESTED. Exact reviewed
Bipolar contact calls `RequiemIllusionControl.onWeaponContact(attack,contactId)`
only after the common paid receipt. Re-authenticate the source and central
profile; callers do not supply power/timing/spell IDs/recipient. Fixed Fear30
(fallback15s) then Courage15s apply to the struck eligible living NPC/Creature
in that order, without intentional delay. Existing Player/self/dead/nonliving
exclusions, strongest-control slot and Courage refresh/protection rules remain.

Fear checks absorption/MR/level once; both stages bypass projectile-only
Ward/Mirror, and beneficial Courage is attempted even if Fear fails. Absorbed
Fear restores the authored10 cost through the common absorption-return factor
once. Confirmed Courage alone removes owned active/queued Fear; preserve foreign
sources and do not fake removal before confirmation or after failure. No school
XP, Magicka casting payment, skill/empower scaling or extra Illusion crime;
normal weapon crime is unchanged. Empty native weapon ENCH rows prevent a second
native mental transport. Paired `weaponFearSourceId` preserves queue order while
retiring an older control. Current load resumes accepted `fromWeapon` deferred
owners and existing queued owners without payment/defense/effect replay; ordinary
spell deferred-load cancellation remains. No new public spell, perk, controller,
registration or old-save migration.
[Item balance and native checklist](ITEMS.md#third-ten-reviewed-unique-melee-weapons--2026-10-18).

## 2026-10-15 — One live scan for maintained orphans

IMPLEMENTED / maintained spell/scroll/potion/weapon models TESTED / native idle
comparison TESTED / full live-buff gameplay UNTESTED. Existing maintained-owner
orphan reconciliation enumerates current native active spells once, selects only
its configured ordinary/weapon/lifetime namespaces, then removes collected
instance IDs. Concealment still requires this actor as caster and no item;
foreign same-name sources survive. Existing active states retain their markers,
including the current scroll lifetime. Failed independent removals continue and
retry on the next reconciliation; scan failures are logged and retried.

Cleanup runs at the same update/disabled/death points with no timer/cache. A
queued source appearing after failure is still seen on the next update. Current
load restores ownership without reinjection/payment/XP replay; no schema change
or migration. This reduces idle iterator userdata, while periodic Lua pauses
remain a [known issue with measured partial improvement](../KNOWN_ISSUES.md#periodic-gameplay-freeze--2026-10-15).

## 2026-10-14 — Bow of Shadows shares maintained concealment

IMPLEMENTED / focused models TESTED / native gameplay UNTESTED. The bow's
charge-paid held channel uses an independent private marker in the existing
maintained owner. It shares spell/scroll/potion concealment, hearing and reveal;
release removes only its own concealment and +10% movement contribution.
It never uses the ordinary spell's Magicka/skill/perk/XP route or becomes a
learnable spell. Ordinary Invisibility remains hands-free and unchanged.
[Item behavior and config](ITEMS.md#bow-of-shadows-held-self-channel--2026-10-14).

## 2026-10-11 — Ten Illusion scrolls — IMPLEMENTED / native validation pending

**DECIDED / IMPLEMENTED / 17 changed Lua syntax targets and
34 unique focused models TESTED with mocked APIs / native gameplay UNTESTED.**

| Scroll | Existing executor / condition |
|---|---|
| Courage | Touch; independent Courage source |
| Charm | Touch; living NPC outside Combat, current disposition rules |
| Calm | Aimed projectile; damage breaks Calm |
| Fear | Aimed projectile; existing combat/crime policy |
| Frenzy | Aimed projectile; existing target/combat rules |
| Sound | Aimed projectile; original audio and managed preparation penalty |
| Blind | Aimed projectile; fixed normal20%, shared Avoidance/vision |
| Invisibility | Self; one-shot60s, hearing and reveal rules preserved |
| Sleep | Aimed projectile; eligible target outside Combat, real knockout |
| Silence | Aimed projectile; ordinary spells blocked, items remain available |

User explicitly excludes Mass Sleep/Nightmare/Mass Calm/Mass Fear/Mass Frenzy/
Blur/Night Eye/Muffle scrolls. No duplicate Calm/Fear/Sleep Touch, additional
spell, mastery spell or original-world replacement is created.

The shared approved catalog/release controller authenticates one exact copy;
early cancellation and unavailable preflight refund, accepted Touch dispatch
or launched projectile/miss/resistance/late native failure remains spent.
Normal/Quick preparation inherits existing profiles. No learned spell, Magicka,
XP or empowerment. Family skill terms use common virtual Illusion25, never
actual0/25/100/175; flat perks and category eligibility retain their rules.
GLOBAL discards supplied numeric power and reconstructs the authenticated
profile from central config and family-perk availability. Ward's victim-owned
pending state preserves scroll origin even if reply omits it. All control
owners persist origin and skip effect-time XP; ordinary spell XP is unchanged.
There is one resistance/Ward/absorption result, same crime policy and exact
foreign-preserving cleanup. Current load does not replay payment/source/XP.

Invisibility extends the existing maintained owner with a timed private marker,
record/token identity and remaining60s. Free states never read/debit Magicka,
award XP or renew indefinitely. Only paid ordinary states end from Magicka
exhaustion. A new scroll refreshes rather than toggles; the ordinary spell can
still toggle it off. Spell/potion rendering uses the same strongest74-cap union,
not another native Invisibility or duplicate Chameleon. Dispel/expiry/reveal/
death/inactive/disabled cleanup retains failed deltas for retry. Feature-off
load restores cleanup metadata before removing saved ownership.

88 canonical scrolls: 74 release/14 channel, plus 124 original-ID aliases
(212 selectable identities). Starter grants three of each canonical ID,
each of the 124 aliases and the four retained native movement scrolls once
(216 distinct IDs/648 fresh-game copies total); Icarian Flight is already
canonical and is granted only once. It keeps 131 public spells, the current
hostile mage fixture and +50,000 carry. Original BOOK names/appearance/economics retain the current
[replacement policy](MAGIC.md); compact RU/EN descriptions reuse IE/MWE
paragraph hooks. Removing the Adept Knock scroll changes no Illusion profile.
[Decision](../DECISIONS.md), [shared magic](MAGIC.md), [native checklist](../KNOWN_ISSUES.md).

## 2026-10-11 — Слепота ученика — IMPLEMENTED / basic gameplay TESTED by user

**DECIDED / IMPLEMENTED / 21 unique Lua syntax targets and 30 unique focused
models TESTED with mocked engine APIs / basic gameplay TESTED by user.**
Пользователь подтвердил «работает» после установки Слепоты. Это подтверждает
успешный игровой сценарий; отдельные взаимодействия с сопротивлениями,
зрением свидетелей, другими эффектами и current save/load остаются в ручной
матрице, без отдельного подтверждения. Новые логи в этой проверке не читались.
`requiem_illusion_blind_target` / Слепота — Apprentice, Обман зрения, existing
reticle projectile/mental delivery. Fixed20% normal и40% Prepared Empowered
через `requiem.illusion.visual_manipulation`; сила и fixed20s не растут от
actual skill, Intelligence или Willpower. TESTcost/Ward35, prep0.5s, XP0.1raw/s;
mastery/shared cost rules продолжают действовать. Один Ward/Mirror/absorption/
MR-minus-Weakness outcome разрешает процент, не duration; no target level cap,
cap100 и однократное integer rounding после MR. Zero не даёт effect/XP/crime.

Отдельный strongest blind slot не заменяет Calm/Fear/Sleep/Courage/Charm/Sound/
Silence. Повторное равное/сильное наложение обновляет срок; слабое сохраняет
прежний источник. Inert lifetime source подтверждает own additive custom
`requiem_illusion_blind_penalty`. Native Blind никогда не накладывается.
Подтверждённый процент атакующего добавляется к existing single physical
Avoidance roll для Melee/Ranged, с Blur/perks/multiplicative groups/cap75%;
это вероятность отменённого physical contact, а не снижение урона. Слепота
защищающегося сама не даёт ему Avoidance. Magic damage исключён.

Shared observer/witness sight distances сокращаются тем же процентом:
normal20%→range×0.8, Empowered40%→×0.6 до MR; close visual floor и auto-confirm
ranges тоже сокращены.100% исключает визуальное подтверждение даже вблизи.
Hearing/Muffle/cast/weapon noise, memory/search, existing Combat, geometry/FOV
и concealment сохраняются. Blind не снимает уже начавшийся бой и не подавляет AI.

XP идёт только при confirmed source и accepted additive penalty. Exact source/
remaining/elapsed/appliedMagnitude/cleanup debt сохраняются без native add,
повторной оплаты, XP или crime. Cleanup вычитает own magnitude, сохраняет foreign
и повторяет неудачные удаления. Dispel/expiry/death/inactive/disabled снимают
свой эффект; queued sources/current save не создают двойной штраф.
Peaceful NPC witnessed Assault следует общей политике, ANY Combat exemption
сохранён. PLAYER casts по живым допустимым NPC/Creature; NPC Blind casting,
PLAYER mental reception и scroll отсутствуют.

RU/EN/MWE/starter:131 public (102release/29channel),21of27 Illusion/9of14 perks,
+50,000 carry. Missing Blind template fails before mutation; cast descriptions
не обещают skill scaling или снижение урона. Шесть deferred/masterOPEN остаются.
Автомодели покрывают projectile/defenses/frozen power, rounding/priority, foreign
modifier/debt/current save, FPS XP, crime, physical single roll/Magic exclusion,
observer/close/witness/zero-range/hearing, UI/131 catalog и прежние controls.
[Решение](../DECISIONS.md), [бой](COMBAT.md), [зрение](STEALTH.md),
[ручная проверка](../KNOWN_ISSUES.md).

## 2026-10-11 — Шум замедляет managed призыв; убрать второй native summon

**Native READY/managed Scamp/preparation penalty PARTIALLY TESTED;
spellless fixture fix IMPLEMENTED / 3 unique Lua syntax targets and 1 focused
model TESTED with mocked engine APIs / отсутствие второго призыва TESTED by user.**
В логе15:15 тестовый маг прошёл READY, призывал managed Scamp с обычным cap1,
и новые casts сменили подготовку0.450s→0.675s при Sound50%. Это подтверждает
ожидаемый×1.5 на этой NPC Quick-ветке, не остальные player/empowered/channel routes
или фактическую слышимость audio loop.

Ранее обычный skeleton появился до managed каста; пользователь подтвердил
одного мага. Унаследованный Arrille `father's hand` / «Отеческая рука» содержит native Summon
Skeleton/effect42; exact cache/selection route source-derived, без полной
native трассировки. Private starter теперь клонирует проверенного Falanaamo
(NPDT52/Health67/flags8/no NPCS), чтобы не наследовать learned summon до delayed
clear. Модель раннего чтения списка при object creation и cumulative fixture проходит;
обычные NPC, Шум, Conjuration, 130 public spells и +50,000 carry не меняются.

Новая тестовая игра создаст новую основу. Saved dynamic Arrille не мигрирует
и не auto-respawn; current-version load сохраняет exact actor без refill/
cast/payment/Combat replay. Отсутствие второго призыва после замены TESTED by user:
пользователь сообщил «отлично щас было ок». Остальные native проверки Шума
и save/load этим подтверждением не закрываются.
[NPC fixture](NPC_AI.md), [проверки](../KNOWN_ISSUES.md).

## 2026-10-11 — Частичная игровая проверка Шума

**Native application/refresh/expiry PARTIALLY TESTED; readiness fix IMPLEMENTED / 2 unique Lua syntax targets and 1 unique focused model TESTED with mocked engine APIs;
последующий native READY/managed timing описан выше; audible playback UNTESTED.**
`requiem_illusion_sound_target` успешно наложен на `@0xe6 / Generated:0x15`:
15:03:32.828, source `requiem:illusion:1`, APPLIED/penalty50. В15:03:36.593
равный эффект обновился новым `requiem:illusion:2`; в 15:04:05.217 завершился
по expiry. Первый выстрел в 15:03:27.861 попал в `skeleton_summon` и был отвергнут
как INVALID_CATEGORY. Ошибок Sound/audio/Lua в этой проверке нет.

Тестовый NPC появился, получил два перка и начал бой, но не дал READY/managed
cast start. Source-derived readiness diagnosis: native пересчёт derived bases после
изменения Willpower не обязан сохранять первоначальные Fatigue/Magicka значения.
Исправление оставляет Health-base setup witness, positive текущие ресурсы и
точные skill/Willpower/perks/MR; pending load не refill ресурсы. Последующий READY/
NPC Quick delay×1.5 подтверждён логом15:15 (см. выше). Actual audio слышимость,
Empowered/Acoustic/MR и остальные native routes остаются непроверенными;
application/refresh/expiry не объявляются полной проверкой Шума. Каталог,
баланс, 130 public spells и +50,000 carry сохраняются.
[Readiness fixture](NPC_AI.md), [проверки](../KNOWN_ISSUES.md).

## 2026-10-11 — Стартовая проверка Шума на одном враждебном кастере

**DECIDED / IMPLEMENTED / 12 unique Lua syntax targets and 9 unique focused models TESTED with mocked engine APIs / позднейшая partial native проверка описана выше.**
Для проверки подготовки под Шумом cumulative starter создаёт одного собственного
hostile NPC с managed Summon Scamp и возможной native атакой без оружия. Это
private NPC: изначальный Arrille теперь заменён на spellless Falanaamo (см. выше).
Обычные NPC и Combat Brain не меняются.
Призванный Scamp использует обычную Conjuration, не отдельный test fixture.

Пять прежних poison/Illusion мишеней снимаются только по точным сохранённым
handles с retry cleanup и retirement hooks. `alchemyPoison.testFixture.enabled`
остаётся true для kit, `autoSpawn=false` отделяет retired actors от выдачи предметов.
Новый NPC сохраняет exact handle/spawn receipt/local target/configured/recast remaining;
current load не replay ресурсы/оплату/cast/Combat. Unconfirmed configure/missing
queued perk setup retry идемпотентен; dead actor не auto-respawn.
NPC Sound casting и PLAYER reception не добавлены. Механика Шума и её баланс,
20 of 27 Illusion/9 of 14 perks/130 public spells, scrolls/poison kit и +50,000 carry
сохраняются. [NPC fixture](NPC_AI.md), [игровая проверка](../KNOWN_ISSUES.md).

## 2026-10-11 — Шум ученика: замедление подготовки с оригинальным звуком

**DECIDED / IMPLEMENTED / 21 unique Lua syntax targets and 25 unique focused models TESTED with mocked engine APIs / partial native evidence описано выше.**
`requiem_illusion_sound_target` / Шум — Apprentice Target в семействе Обман
слуха. Это следующая реализация после Безмолвия; прежний план Шума ниже
уточняется этим разделом. Слепота остаётся DECIDED / NOT IMPLEMENTED, её ранг
OPEN, семейство Обман зрения пока предложение.

- Только PLAYER casting по живой допустимой NPC/Creature цели; Player/dead/
  ineligible exclusions общих mental spells сохраняются, level ceiling нет.
  Timing policy общих managed PLAYER/NPC controllers поддерживает owned/foreign
  Sound; NPC casting самого Шума и Player reception не добавлены. Общий aimed
  projectile/mental victim owner и отдельный `sound` slot сохраняют прежние
  Calm/Fear/Frenzy/Sleep/Courage/Charm/Nightmare/Silence источники.
- TEST: дополнительные50% времени подготовки на фиксированные20s,
  baseCost/Ward35, preparation0.5s, rawXP0.1s за подтверждённое время эффекта.
  Без Acoustic фактический навык не усиливает силу. Обман слуха открывает
  `50 × (1 + min(baseIllusion,100)/100)`; Prepared Empowered×2/cost×1.5.
  При base100: normal+100%/empowered+200%, то есть подготовка×2/×3.
  Modified skill, предыдущие перки и Willpower не дают второй силы.
- Один общий Ward/Mirror/absorption/MR-minus-Weakness исход разрешает процент:
  MR ослабляет величину замедления, Weakness усиливает; duration20s фиксирована,
  zero отвергается. Нет level ceiling или второго native сопротивления.
  Равный/сильный разрешённый процент обновляет источник и20s; слабый остаётся
  spent, даже если у сильного источника осталось мало времени. Шум не складывается
  сам с собой и не снимается от обычного попадания или начала Combat.
- Только managed profiled casts: коэффициент `1 + penalty/100` фиксируется
  при начале новой Quick/Prepared Normal/Empowered/channel подготовки.
  Уже начатая подготовка не
  ускоряется после Dispel и не замедляется после нового Шума. Release/recovery,
  READY и уже активный channel сохраняют обычные правила; scrolls/enchantments
  освобождены. Общие controllers берут максимум нашего процента и foreign native
  Sound, без сложения. Оригинальный Sound сохраняет своё нативное поведение.
- Свой inert custom lifetime marker использует Sound как visual template,
  но не builtin `sound` aggregate: нативного штрафа к вероятности успешного
  каста нет. По [OpenMW0.51 spell success](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/spellutil.cpp)
  native penalty читает точный builtin Sound; template сам по себе этого не даёт.
- Оригинальный sample копируется из SOUND record `magic sound` в собственный
  `requiem_illusion_sound_loop`. Подтверждённый victim-local owner запускает
  attached3D loop с volume0.6/pitch1 через публичный `core.sound.playSound3d`.
  Остановка затрагивает только этот alias; чужой `magic sound` не прекращается.
  [OpenMW0.51 Sound audio](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/spelleffects.cpp)
  подтверждает оригинальный sample; собственный loop играет у NPC/Creature,
  тогда как native Sound playback предназначен для Player. Audio API failure
  прекращает свой источник с диагностикой; начальная ошибка не подтверждает crime/XP,
  cleanup ошибочного alias сохраняется для повторной попытки.
- Подтверждённый Шум по мирному NPC сообщает Assault при отдельном замечающем
  свидетеле по общей Fear policy. Любая цель в Combat сохраняет исключение;
  Creature/reflected/failed/resisted/missed sources не сообщают Assault.
  Стандартное раскрытие concealment при hostile mental release сохраняется.
- XP только за подтверждённое активное время, без cast/queue/resist/pause/load XP.
  Current save/load сохраняет exact owned source, remaining duration и elapsed XP;
  loop перезапускается после подтверждения source. Payment/native add/crime/XP
  не replay; expiry/Dispel/death/inactive чистят только собственный source/audio.
  Старые saves не мигрируют.
- RU/EN/MWE/starter:130 public spells (101 release/29 channel),20 implemented
  Illusion из27 planned,9 perks из14. +50,000 carry сохраняется. Свитка Шума нет;
  Слепота, шесть ранее отложенных заклинаний и мастерская концепция OPEN остаются
  за пределами реализации. Native legacy/unprofiled и third-party executors
  не получают новый preparation modifier; NPC-owned Ward/Mirror не добавлен.

**TESTED (mocked APIs):** Sound owner/eligibility/projectile/defenses/priority,
reflected source без XP/crime, audio alias isolation и fail-closed cleanup,
current save/lifetime/XP, crime witnesses/Combat и прежние mental consumers.
Managed PLAYER/NPC Quick/Prepared preparation и real animation timeline
проверены при30/60/144FPS: frozen timing, READY/release, cancel/refund, новые
channels и item/scroll exemptions. Content/RU/EN/MWE/starter130 и прежние
Acoustic потребители прошли focused models. Native application/refresh/expiry и
NPC Quick×1.5 частично подтверждены выше; остальные gameplay routes UNTESTED.

[Решение](../DECISIONS.md), [ожидающие игровые проверки](../KNOWN_ISSUES.md).

## 2026-10-11 — Безмолвие эксперта; Шум и Слепота согласованы для следующих шагов

**Безмолвие: DECIDED / IMPLEMENTED / 21 unique Lua syntax targets and 25 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.**
**Шум и Слепота: DECIDED / NOT IMPLEMENTED.** Пользователь принимает три
новых направления и отдельно повышает Безмолвие до Expert. В этой реализации
добавляется только `requiem_illusion_silence_target` / Безмолвие; план Sound
обязательно использует оригинальный звук Morrowind, а не новый аудиоэффект.

- Expert Target, shared aimed projectile и mental victim owner, одна живая
  допустимая NPC/Creature цель. Player/dead/ineligible exclusions сохраняются;
  уровень цели не ограничивает эффект. Независимый `silence` slot не заменяет
  Calm/Fear/Frenzy/Sleep/Courage/Charm/Nightmare и не запрещает атаки оружием.
- TEST: duration5s без Обмана слуха, baseCost/Ward75, prepare0.5s и rawXP0.1s
  за подтверждённое время эффекта. Acoustic perk даёт
  `5 × (1 + min(baseIllusion,100)/100)`; Prepared Empowered×2/cost×1.5,
  максимум20s. При base100: normal10s/empowered20s. Modified skill, перки
  предшественников и Willpower не добавляют второго усиления.
- Один shared Ward/Mirror/absorption/MR-minus-Weakness исход. MR сокращает
  длительность, Weakness увеличивает её; это один исход при наложении без level
  ceiling или повторных rolls. Zero duration отвергается; итог ограничен native/source верхним20s.
  Strongest priority сравнивает исходную разрешённую длительность, а не остаток:
  равное/сильное заменяет источник и обновляет срок, слабое остаётся spent.
- Точный private native Silence payload имеет верхнюю lifetime20s; owner
  снимает свой activeSpellId при окончании разрешённой длительности. Чужой
  Silence остаётся. Нативный Silence не заменяется параллельным custom запретом:
  общий gate PLAYER/NPC читает aggregate native Silence независимо от источника.
- Silence запрещает новые обычные spells, обрывает подготовку и активный channel,
  включая чужой native Silence. Свитки и зачарованные предметы остаются доступны.
  Ранее наложенные timed buffs и поддерживаемая toggle-Иллюзия продолжаются;
  upkeep/длительности не сбрасываются из-за запрета произнесения нового заклинания.
- Подтверждённое наложение на мирного NPC считается Assault при независимом
  замечающем свидетеле, по shared Fear crime policy. Любая цель уже в Combat
  сохраняет исключение; Creature/reflected/failed/resisted/missed sources не
  сообщают Assault. Crime/XP не повторяются при refresh-duplicate или load.
- XP только во время подтверждённого native source, без cast/queue/resist/pause/
  load XP. Current save/load сохраняет exact source, remaining duration и elapsed
  XP, не повторяет payment/native add/crime/XP. Старые saves не мигрируют.
- PLAYER cast only; NPC/Creature получают эффект, но NPC casting самого Silence,
  PLAYER mental reception и NPC-owned Ward/Mirror не добавляются. Свитка Silence
  нет. RU/EN/MWE/starter расширяют общий каталог;129 public spells
  (100 release/29 channel),19 implemented Illusion из27 planned,9 perks из14.
  +50,000 carry остаётся, шесть ранее отложенных заклинаний остаются отложенными,
  мастерская концепция OPEN не меняется.

Следующие **планируемые**, ещё не реализованные эффекты:

- Шум: обычный +50% к времени каста, усиленный +100%, duration20s. Требуется
  оригинальный sample Morrowind на всё время эффекта, без нового/заменённого звука.
  [OpenMW0.51 Sound audio](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/spelleffects.cpp)
  использует player-only loop; точные volume/player/NPC scope и
  публичный audio owner будущей реализации ещё не выбраны. Ранг OPEN,
  предлагаемое семейство — Обман слуха.
- Слепота: обычный20%/усиленный40% затруднения попаданий оружием через общий
  weapon Avoidance и уменьшение визуальной дистанции обнаружения; источник и
  очистка должны быть собственными, без второй параллельной проверки уклонения.
  Ранг OPEN, предлагаемое семейство — Обман зрения.

**TESTED (mocked APIs):** фактические Silence owner/projectile/defenses/strongest
priority/XP/current-save/crime routes, managed NPC и PLAYER controllers,
читающие native Silence aggregate,
Ready/Quick/empowered/cancel/refund, multi-frame enchanted item и scroll exemptions.
Providers проверены с foreign Silence: обычные channels прекращаются, paid
scroll channels продолжаются; timed и toggle-maintained Illusion сохраняются.
Content/RU/EN/MWE всех129 public spells, animation metadata и regression models
прошли. Native gameplay остаётся UNTESTED.

[Решение](../DECISIONS.md), [ожидающие игровые проверки](../KNOWN_ISSUES.md).

## 2026-10-11 — Очарование: временный бонус отношения вне боя

**DECIDED / IMPLEMENTED / 11 unique Lua syntax targets and 18 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.**

Пользователь отдельно возобновляет работу над Иллюзией для одного нового
заклинания: `requiem_illusion_charm_touch` / Очарование. Это Apprentice Touch
по живому NPC вне Combat; игрок, существа, мёртвые и нелегальные категории
исключены. Расширяется общая доставка ментальных эффектов, семейство Emotions,
стоимость/Quick/Ready/Prepared Empowered и actor-local owner; отдельной системы
социальных проверок или нативного Reflect нет.

- TEST: бонус отношения20, длительность60s, baseCost30, preparation0.5s,
  Ward30 и rawXP0.1s во время подтверждённого эффекта. Без Влияния на эмоции
  сила20 при любом навыке. С перком сила `20 × (1 + min(baseIllusion,100)/100)`;
  обычный каст25/30/40 при навыке25/50/100, Prepared Empowered50/60/80,
  empowered cost×1.5. Длительность фиксирована; модифицированный навык,
  предшествующие перки и Willpower не дают второго слоя силы.
- Один shared Ward/absorption/MR-minus-Weakness исход при наложении. MR уменьшает
  бонус, а не длительность; once-resolved bonus округляется один раз до native
  integer Charm перед zero/strongest-source проверкой; нулевой результат
  отвергается. Отдельного потолка уровня
  NPC нет. Существующий Ward/Mirror owner остаётся PLAYER-only и передаёт NPC
  дальше; NPC-owned Ward/Mirror, NPC casting и Player mental reception не добавлены.
- Независимый strongest `charm` slot: повторное равное/сильное наложение заменяет
  источник и обновляет60s, слабое его не вытесняет. Charm не снимает Calm/Fear/
  Frenzy/Sleep/Courage/Nightmare и не становится Успокоением. Начало Combat или
  принятое враждебное попадание снимает только собственный Charm.
- Native API basis: [OpenMW0.51 derived disposition and trade](https://raw.githubusercontent.com/OpenMW/openmw/openmw-0.51.0/apps/openmw/mwmechanics/mechanicsmanagerimp.cpp)
  читают Charm magnitude перед обычным cap100. Это подтверждение интерфейса,
  а не игровая проверка нашей реализации.
- Private inert marker подтверждает native lifetime. Owner добавляет только свой
  вклад в агрегат Charm и при окончании снимает именно этот вклад; foreign Charm
  и реальные изменения base disposition сохраняются. Базовое отношение не
  перезаписывается и не восстанавливается по старому снимку. Итоговое отношение
  ограничено обычным пределом100 в существующих native/социальных чтениях.
- Эффект улучшает цены, обычные reply thresholds и Requiem persuade/intimidate/
  bribe через существующее отношение и disposition gap. Доступные методы,
  требования Красноречия/перков, ранга, фракции и квестов сохраняются. Очарование
  само по себе не преступление, как Calm; NPC продолжает замечать кражи/нападения.
  Release снимает поддерживаемую невидимость по существующему mental-cast правилу
  Calm: непреступность не создаёт исключения скрытого каста.
- Иллюзия получает XP только за время подтверждённого активного источника;
  miss/resist/queue/cast/pause/load не дают XP. Текущие сохранения удерживают
  оставшуюся native lifetime, точный источник, собственный delta и elapsed XP
  без повторной оплаты, marker/delta/lifetime/XP replay; старые saves не мигрируют.
- RU/EN spell/perk/MWE описания и стартовый grant обновлены. Теперь18 реализованных
  заклинаний Иллюзии из24 планируемых,9 перков из14,128 публичных заклинаний
  (99 release/29 channel). +50,000 переносимости сохраняются. Шесть отложенных
  заклинаний и мастерская концепция OPEN остаются; свиток Charm пока не добавлен.
  [Решение](../DECISIONS.md), [игровые проверки](../KNOWN_ISSUES.md).

**TESTED (mocked APIs):** actual Charm owner/Touch/defenses/rounding/strongest priority,
real Sleep+Nightmare overlap, native immediate additive-modifier ownership,
queued nil-return add/exact iteration, source-time XP, current-save cleanup,
foreign Charm/base changes and failure retries. Content, RU/EN presentation of
all128 public spells, prepared animation metadata, perks and thirteen existing
mental-control regression models passed. Это не подтверждение native gameplay.

## 2026-10-11 — Невидимость зелий использует общий concealment owner

IMPLEMENTED / 7 unique Lua syntax targets and 9 focused models TESTED with mocked engine APIs / native gameplay UNTESTED.
Пользователь просит выровнять обычные зелья невидимости с уже существующим
заклинанием: общие sight/hearing/Combat и reveal hooks; native marker сохраняет
10/15/20/30/45s зелья, без Magicka/upkeep/XP/Illusion perks. Одновременные spell+
potion владеют одним capped rendering delta; окончание одного не снимает другой.
Current save/cleanup/foreign effects сохраняются. Это исправление shared owner,
не возобновление отложенных заклинаний/перков: каталог17/9 и мастерская концепция
OPEN остаются прежними. [Alchemy](ALCHEMY.md), [Stealth](STEALTH.md).

## 2026-10-11 — Текущий этап Иллюзии завершён; мастерская концепция OPEN

**DECIDED:** пользователь завершает работу над Иллюзией на текущем этапе.
Реализовано 17 заклинаний и 9 перков. Новые эффекты и оставшиеся перки
не добавляются без отдельного продолжения работы над школой.

Фантомная боль, Вуаль тишины и Массовое воодушевление остаются отложенными.
Мастерские Покров теней, Массовый кошмар и Фантомный убийца также отложены,
но их концепция теперь **OPEN / требует повторного обсуждения**. Их строки
в каталоге ниже сохраняют предыдущие предложения, а не окончательно выбранный
состав мастерских заклинаний. Не начинать их реализацию автоматически.

Численный баланс и ожидающие проверки непосредственно в OpenMW сохраняют
свои прежние статусы. Завершение этапа разработки не является подтверждением
игровых тестов. Стартовая переносимость +50,000 сохраняется до завершения
тестирования всего мода. Код, записи, перки и сохранения здесь не меняются.
[Решение](../DECISIONS.md), [ожидающие игровые проверки](../KNOWN_ISSUES.md).

## Массовый сон и Кошмар; остальные шесть заклинаний отложены

**DECIDED / IMPLEMENTED / 17 unique changed Lua syntax targets and 23 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.**

The user selects only Mass Sleep and Nightmare from the eight remaining spells.
Phantom Pain, Veil of Silence, Mass Courage, Shroud of Shadows, Mass Nightmare
and Phantom Killer are deferred until a separate request; their catalog rows
remain planned, not implemented.

- `requiem_illusion_sleep_mass` / Массовый сон: Expert, shared projectile impact
  area20ft, one launch payment/result and independent living recipients outside
  Combat. Existing solid LOS/same-space/caster/Player/dead exclusions and Sleep's
  pre-Ward/returned-Ward/deferred-add/final-marker Combat guards remain.
  TEST power30/duration30s/cost100/Ward100/prepare0.5s/speed1.5/rawXP0.1s per
  confirmed victim. Mind alone gives normal60/Prepared Empowered120 at base100;
  duration/radius remain fixed, empowered cost×1.5. Real native KO, strongest
  control slot, source-confirmed crime and effect-time XP reuse existing owners.
- `requiem_illusion_nightmare` / Кошмар: Expert, aimed single-target projectile.
  Only a confirmed current Requiem Sleep source with its active native KO lease
  admits the effect. Independent `nightmare` slot preserves Sleep and Courage;
  the exact Sleep source is bound, so wake/expiry/Dispel/refresh/replacement stops
  Nightmare before another damage tick. An unrelated exhaustion KO is not Sleep.
- TEST base5 Health/s for15s, cost75/Ward75/prepare0.5s/speed1.5/rawXP0.1s.
  Pain and Suffering (base50, parent Mind) alone grants +100% DPS at base100:
  normal10/Prepared Empowered20 Health/s, empowered cost×1.5. Duration is fixed;
  modified skill and prerequisite Emotion/Mind grant no second damage bonus.
  One typed Ward/Mirror handshake and absorption outcome; MR/weakness scale DPS
  once, with no target-level roll. Zero effective damage is resisted.
- Nightmare's exact inert private source is owned alongside Sleep; real damage
  uses shared resolved Combat delivery, with no nonlethal aggression contact and
  caster attribution for lethal bookkeeping. The narrow owned attack exception
  cannot be selected by arbitrary Nightmare IDs/event flags. Ordinary accepted
  hostile contact, including zero damage, continues to wake Sleep.
- Source lifetime, elapsed effect-time XP and unspent tick accumulator retain
  current-save semantics without damage/payment/XP/crime/source replay.
  A bounded Health reservation keeps only metadata while queued native writes
  are not visible; load adopts it only if the actual current Health still matches.
  It never restores Health or replays damage; native save/write ordering is
  UNTESTED. Pause adds no time; failure/source loss stops the effect. Exact cleanup preserves
  foreign native effects and actual damage. Native lethal/KO behavior remains
  pending in-game validation; no old-save migration or third-party patch.
- Add Expert mastery (base75, parent Adept), matching Expert cost×0.45, and Pain
  with explicit graph edges. Starter127 (98 release/29 channel), Illusion17/23,
  perks9/14, +50,000 carry retained. RU/EN and MWE describe actual DPS/power,
  Sleep requirement, family scaling and effect-time XP. NPC casting, Player
  reception, NPC-owned Ward/Mirror and scrolls are not implemented in this slice.
  [Decision](../DECISIONS.md), [native checks](../KNOWN_ISSUES.md).

## Пятнадцатая реализация: Массовая ярость в месте попадания

**DECIDED / IMPLEMENTED / 8 changed Lua syntax targets and 12 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.**

- `requiem_illusion_frenzy_mass` / Массовая ярость: Adept, the shared impact-area
  projectile. Fixed20ft around ground/static/actor collision; solid geometry and
  other spaces exclude recipients, as do caster/Player/dead/ineligible actors.
  Eligible neutral/allied living actors remain; native carrier/payload area stays0.
- TEST power30/duration30s/cost75/Ward75/prepare0.5s/speed1.5/rawXP0.1s per victim.
  Mind alone scales base Illusion to normal60/Prepared Empowered120 at100;
  Emotion is its prerequisite with no second bonus. Fixed radius/duration,
  empowered cost×1.5, matching Adept/common costs once. Normal Ready/Quick retain
  aimed casting; Prepared Empowered uses the existing native prepared animation.
- One collision/query owner consumes before fan-out and sends one final cast result.
  Each recipient gets a frozen caster snapshot and unique saved mental source with
  nil payment token; one typed Ward/absorption/MR/level route, strongest Calm/Fear/
  Frenzy/Sleep slot and exact typed native Frenzy Fight1000. The latter is a
  technical Fight modifier, separate from the level ceiling. Damage persists and
  Courage neither blocks nor cures Frenzy, retaining its own beneficial slot.
- After exact native confirmation preserve existing Combat. Otherwise make one
  attempt to select the nearest eligible visible nearby actor in existing1000 units;
  player/caster/followers/other affected actors can be selected. Same-space/alive/
  enabled/processed/movable/visible/solid LOS rules and ray heights remain unchanged.
  Native Combat starts with cancelOther=false, preserving routines. Save the
  initialization flag even for empty scans; no periodic target search or load replay.
  Native target/path choice and eventual Combat completion remain engine-owned;
  expiry never deletes another system's packages or promises instant peace.
- First-hit innocence freezes before Ward/Fight/Combat. Active hostile-control
  refresh preserves that origin. Each confirmed successful peaceful NPC source needs
  its own independent visible witness for at most one Assault; existing Combat/
  Pursue/Creature/follower/victim-alone/reflected/failed exceptions and source-keyed
  bounded evidence remain. Other affected recipients use ordinary testimony rules.
  No launch/miss crime or direct bounty. Hostile release reveals maintained
  Invisibility even with quiet/disabled pronunciation.
- Confirmed source-time XP accrues per victim, with no cast/pause/load reward.
  Exact source retirement/Dispel/death/inactive/expiry and current-save remaining
  lifetime/XP/crime/Combat-seed flags preserve foreign effects without reapplication.
  Launched misses/empty/resisted/query failure/load remain spent; preflight refunds.
- Starter125 (96 release/29 channel), Illusion15/23/perks7/14/+50,000 retained.
  NPC casting/Player control/NPC Ward-Mirror/scrolls remain outside this slice;
  typed NPC/Creature Ward queries forward through the existing PLAYER owner.
  [Decision](../DECISIONS.md), [native checks](../KNOWN_ISSUES.md).

## Четырнадцатая реализация: Массовый страх в месте попадания

**DECIDED / IMPLEMENTED / 8 changed Lua syntax targets and 12 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.**

- `requiem_illusion_fear_mass` / Массовый страх: Adept, shared impact-area projectile
  with fixed20ft radius. Ground/static/actor impacts reuse the Mass Calm geometry;
  World/Door/HeightMap obstruction and other spaces exclude recipients, as do
  caster/Player/dead/ineligible targets. Eligible neutral/allied living actors remain.
- TEST power30/duration30s/cost75/Ward75/prepare0.5s/speed1.5/rawXP0.1s per victim.
  Emotion alone scales base Illusion to normal60/Prepared Empowered120 at100;
  empowered cost×1.5, fixed radius/duration, unchanged common Adept costs. Normal/
  Quick use the aimed route; Prepared Empowered retains the native prepared route.
- The shared collision/query owner freezes power/caster/space and consumes one
  response before fan-out. One launch payment/final delivery result, individual
  unique saved mental source IDs and nil victim payment tokens. Launched misses,
  empty/resisted areas/query failure/load remain spent; preflight refunds remain.
- Each victim owns Ward/Mirror/absorption/MR/level, Courage rejection, strongest
  Calm/Fear/Frenzy/Sleep slot and exact typed native Demoralize1000. This technical
  Flee magnitude is separate from the level ceiling. Damage does not break Fear.
  Native AI drives fleeing; one confirmed source seeds neutral Combat against
  caster with cancelOther=false, preserving previous routines and existing limits.
- Each actual recipient retains existing witnessed Assault rules: innocent status
  freezes before Ward/native confirmation/Combat seed; active hostile-control
  refresh preserves that origin. Any existing Combat/Pursue remains exempt.
  A confirmed successful peaceful NPC source needs an independent visible NPC
  witness for one native Assault per source. Other affected NPCs retain ordinary
  testimony eligibility; victim/follower/Creature/reflected/failed exclusions,
  original witness set/Follow graph and bounded window remain. No launch/miss crime,
  direct bounty or harmful carrier payload. Hostile release reveals maintained
  Invisibility even when pronunciation is quiet/disabled.
- Source-confirmed effect-time XP accrues independently per victim, with no cast/
  pause/load XP. Exact removal/expiry/Dispel/death/inactive cleanup and current-save
  source/remaining time/XP/crime/one-time Combat seed do not reapply or replay.
- Starter124 public spells (95 release/29 channel), Illusion14/23 and perks7/14;
  +50,000 carry retained. No new perk, old-save migration, external edit or scroll.
  NPC casting/Player reception and an NPC-owned Ward/Mirror are not added; the
  existing typed Ward handshake forwards non-player recipients unchanged.
  [Decision](../DECISIONS.md), [native checks](../KNOWN_ISSUES.md).

## Тринадцатая реализация: Массовое успокоение в месте попадания

**DECIDED / IMPLEMENTED / 14 changed Lua syntax targets and 14 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.**

- `requiem_illusion_calm_mass` / Массовое успокоение: Adept projectile with a fixed
  impact-centered20ft area. The user chooses projectile delivery; ground/static/
  actor impacts may seed the area. Existing aimed Normal/Quick and Emotion-gated
  Prepared Empowered animations, reticle flight and one launch payment are reused.
- TEST power30/duration30s/cost75/Ward75/preparation0.5s/XP0.1s per confirmed victim;
  Emotion alone scales base Illusion up to×2 at100, then empowerment×2 gives120
  versus normal60. Modified skill and Mind do not add another layer. Empowered
  cost×1.5; radius is fixed. Adept mastery/Intelligence/armor use common costs.
- The existing projectile owner moves from flight to one collision-authorized
  local area query. Its immutable impact/caster/profile/power and current space
  gate a single response and global fan-out. Shared actor geometry/solid rays
  retain existing elemental explosion/nova selection: radius, bounding points,
  visible point, World/Door/HeightMap obstruction and incident-side surface origin.
  Walls/other spaces/caster/Player/dead/ineligible/duplicate recipients are excluded;
  eligible neutral/allied living actors remain. Native carrier/payload area stays0.
- Each recipient receives a unique existing mental source and independently owns
  Ward/Mirror/absorption/Magic Resistance/level, strongest Calm/Fear/Frenzy/Sleep
  slot, exact native Calm source, damage/expiry/Dispel/death/inactive cleanup and
  confirmed effect-time XP. Courage stays independent. Per-victim payment tokens
  are absent; one final delivery result closes the cast, with no successful-cast XP.
- Launched misses/empty/all-resisted areas/query failure/timeout/load stay spent.
  Preflight failures/early cancellation retain existing refunds. Queries are
  transient across current loads; stale/duplicate replies cannot reapply. Active
  victim sources/remaining lifetime/XP resume without native add/reward replay.
- Mass Calm has no witnessed Assault route, like single-target Calm. Its committed
  mental-control release reveals maintained Invisibility under the existing
  rule, including quiet/disabled-noise casts. Successful Courage and friendly cures also reveal under the November 2 rule.
- Starter123 public spells (94 release/29 channel), Illusion13/23 and7/14 perks;
  previous spells, user-confirmed ranged Sleep and +50,000 carry remain. No new
  perk, old-save migration, external mod/asset edit, mass Fear/Frenzy/Sleep or scroll.
  [Decision](../DECISIONS.md), [native checks](../KNOWN_ISSUES.md).

## Двенадцатая реализация: Сон адепта на расстоянии

2026-10-11: пользователь подтвердил «работает». Базовое игровое применение
дальнего Сна подтверждено; отдельные проверки крайних случаев остаются UNTESTED.

**DECIDED / IMPLEMENTED / 9 changed Lua syntax targets and 10 unique focused models TESTED with mocked engine APIs / basic native gameplay confirmed by user; edge gameplay UNTESTED.**

- `requiem_illusion_sleep_target` / Сон: Adept Target, one living eligible target
  outside Combat. Uses the same reticle projectile control route as ranged Fear/
  Calm/Frenzy and Sleep Touch's victim owner; no second delivery or knockout system.
  Harmless visual carrier cannot apply native Paralyze or another mental effect.
- TEST power30, fixed30s, cost50/Ward50/preparation0.5s, raw effect-time XP0.1/s,
  projectile speed multiplier1.5. Mind Distortion alone adds base-skill scaling up
  to×2 at100 and allows Prepared Empowered×2 power/cost×1.5: normal60/empowered120.
  Quick stays normal; modified skill and Emotion add no second power bonus.
  Adept mastery/Intelligence/armor use common costs exactly once.
- Payment commits on launch, without a release-time recipient claim. The actual
  collision target gets one owned Ward/Mirror/absorption/Magic Resistance/level
  result. Misses, wrong category and late Combat rejection stay spent; unavailable
  executor/carrier/launch preflight preserves the existing refund boundary.
  Outside Combat is rechecked at incoming collision, Ward return, delayed add and
  first native-marker confirmation before a fresh knockout. The final queue guard
  also fixes Touch Sleep; accepted/restored/transferred leases keep their lifetime,
  with no second reply/payment. Raw resource loss without an accepted hostile Actor
  contact keeps the existing Sleep behavior; it is not a separate wake trigger.
- Same harmless private lifetime marker/native knockout lease as Touch Sleep:
  confirmation starts real fall/lying/getup and paid effect-time XP. Accepted
  hostile contact wakes even with zero damage; canceled/missed/blocked/absorbed
  contact does not. Shared Calm/Fear/Frenzy/Sleep strength replacement, Touch↔ranged
  Sleep lease transfer, independent Courage, cleanup and retry preserve ownership.
- Witnessed Assault follows the existing independent-witness rule once after
  source confirmation; victim alone remains exempt. Hostile release removes the
  caster's maintained Invisibility before projectile dispatch, including silenced
  or disabled-noise casts. Early canceled preparation does not reveal.
- Current saves retain marker, remaining lifetime, source sequence, accumulated XP/
  crime and shared native KO debt without reapplication/payment/reward replay.
  Existing native giant-refill/capped-resource and animation-phase limits remain.
  No old-save migration or external edits.
- Starter122 public spells (93 release/29 channel), Illusion12/23 and7/14 perks;
  previous testing spells, Sleep Touch and +50,000 carry remain. No new perk,
  mass Sleep, scroll, Nightmare exemption, NPC casting or Player mental reception.
  [Decision](../DECISIONS.md), [native checks](../KNOWN_ISSUES.md).

## Одиннадцатая реализация: поддерживаемая Невидимость адепта

**DECIDED / IMPLEMENTED / 15 changed Lua syntax targets and 12 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.**

- `requiem_illusion_invisibility` / Невидимость: Adept Self, hands-free Normal/Quick
  toggle through the same maintained provider as Night Eye/Muffle/Blur. A cast
  enables it and another disables it; weapon/spell selection changes alone do not
  end it. Fixed full concealment; no separate empowered strength variant.
- Existing Vision family ownership reduces upkeep by up to25% at base Illusion100;
  modified skill does not help. TEST activation0, preparation0.35s, upkeep3/s,
  raw paid active-effect XP0.1/s. Shared rank/Intelligence/armor costs apply once.
  No XP on activation, toggle, pause, source grace, cleanup or load; partial final
  Magicka frames retain proportional effect-time XP.
- The confirmed paid marker participates in the existing player stealth profile.
  It blocks ordinary sight while hearing, sound-started pursuit and last-known
  search retain their prior rules. Owned Chameleon is a rendering delta, capped
  at74 together with foreign contributions below that threshold. The provider
  tracks the actual inserted amount (including zero) and dynamically reconciles
  only that share; foreign bonuses/curses and legacy test sources are preserved.
  After a foreign source expires, the owned visual share can return to74.
- Weapon/unarmed/ranged attempts reveal before contact, including misses. Successful casting of any other spell or scroll reveals, including friendly spells and sustained channels at startup. Canceled preparation and failed casts preserve concealment. Recasting the source follows its own toggle rules. Interaction
  input removes own concealment before the attempted activation; failed actions
  still reveal. Menus/pause must not count. No manufacture of hits/noise/crimes,
  no new attack, activation or payment system.
- Toggle, Dispel, death/inactive/disable, failed marker/cleanup and empty Magicka
  reuse shared exact owned cleanup. Current saves retain the actual additive
  native contribution/source confirmation/paid state; no reinjection, payment or
  XP replay. No old-save migration.
- New `requiem.illusion.adept`: base50, requires Apprentice, matching Adept cost×0.45,
  existing funding/current-save/respec and visible graph edge. Independent Vision
  branch requirements remain. UI displays concealment/hearing/break/upkeep/XP;
  internal rendering magnitude and unavailable empowerment are omitted.
- Starter121 public spells (92 release/29 channel), Illusion11/23,7/14 perks;
  the old test Invisibility utility and +50,000 carry remain. No Illusion scroll
  counterpart, NPC AI selection or new ally/group concealment is introduced.
- Foreign native hidden effects (native Invisibility or aggregate Chameleon>=75)
  retain the pre-existing engine hearing-combat compatibility limit. Native visual
  timing, input/activation dispatch and hearing/search edge behavior remain UNTESTED.
  [Stealth](STEALTH.md), [decision](../DECISIONS.md), [checks](../KNOWN_ISSUES.md).

## Историческая сводка перед добавлением Массового сна и Кошмара

Актуальное завершение этапа и статус мастерских предложений указаны выше.

Статус: **PARTIALLY IMPLEMENTED / model TESTED / native validation PARTIAL**, 2026-10-11.

Согласованы 23 заклинания и 14 перков. Реализованы Ночное зрение,
Приглушение шагов, Успокаивающее касание, Пугающее касание, Воодушевление, Размытие, Успокоение на расстоянии, Страх на расстоянии, Ярость, Усыпляющее касание, Невидимость, Сон, Массовое успокоение, Массовый страх и Массовая ярость. Семь узлов дерева:
Новичок → Ученик → Адепт; от Ученика — параллельные
Обман зрения / Обман слуха / Влияние на эмоции;
Влияние на эмоции → Искажение разума (50).
Остальные 8 заклинаний и 7 перков пока план. Числа — **TEST / NOT FINAL**.

## Десятая реализация: Усыпляющее касание вне боя

2026-10-11: пользователь сообщил «вроде норм» о настоящем нокауте. Свежий лог
02:08–02:09 подтверждает четыре применения и полный30s expiry с offset0; ранние
снятия связаны со сбросом тестовой цели ядов при активации. Базовое ощущение
подтверждено пользователем; отдельные крайние случаи остаются UNTESTED.

**DECIDED / IMPLEMENTED / 15 changed Lua syntax targets and 16 unique focused models TESTED with mocked engine APIs / native knockout gameplay UNTESTED.**

- `requiem_illusion_sleep_touch`: apprentice Mind-family Touch, shared range320,
  power20, fixed30s, cost35/Ward35/preparation0.5s, raw effect XP0.1/s.
  Existing Mind perk alone scales base Illusion to normal40/empowered80 at100;
  empowered cost×1.5. Emotion remains a prerequisite, without a second bonus.
  Balance is TEST / NOT FINAL; no new perk or parallel owner/delivery is added.
- User restriction: only a living target outside Combat can receive Sleep.
  Victim-local `AI.getTargets('Combat')` checks the incoming attempt before Ward
  and rechecks the returned Ward result before defenses/application. Remote
  interfaces are not used to infer the target's AI. Existing Combat rejects with
  `target-in-combat`; an unavailable query fails closed. Recheck before any delayed
  native add after queued cleanup. Rejecting an attempted Touch spends its reserved
  cost once, without a native source, absorption roll, XP or confirmed crime.
  Initial Combat rejects before Ward; a later race preserves any completed Ward
  expenditure. Delayed cleanup rejection stops the already committed owner without
  opening a second payment/UI transaction.
- Shared one initial typed Ward/Mirror, absorption and Magic Resistance/level
  threshold apply. Undead/daedra/constructs/vampires remain excluded; Player
  reception and NPC casting are not implemented. Poison Resistance and Resist
  Paralysis do not add another check. Courage neither blocks nor cures Sleep.
  Calm/Fear/Frenzy/Sleep share one strongest source; Courage remains independent.
- Sleep now uses one exact harmless custom native lifetime marker, with the
  victim as backend caster and the original attacker owning XP/replies/crime.
  There is no private native Paralyze: it would freeze the real knockout clock.
  After marker confirmation, `illusion_sleep_pose.lua` (historical module path)
  acquires `sleep:<sourceId>` in shared actor-local `native_knockout.lua`.
  Temporary negative raw Fatigue makes OpenMW enter its real knockout state.
  The engine owns stock fall/lying/getup, physical root motion, sounds and ordinary
  KO consequences. Requiem does not play/sample/cancel animation, write controls,
  disable AI, touch its packages, clear a queue or manufacture an impact.
  [Native knockout](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/character.cpp#L358-L459).
- Combat owns the ledger and exports it through `I.Combat.requiemNativeKnockout`;
  separate Lua script sandboxes delegate to that exact instance.
  Shared Sleep/combat leases own one reversible resource offset. Genuine Fatigue
  is raw plus that offset. The existing central combat reserve (max of25 points
  and1×maximum Fatigue) holds raw negative; any extra holding borrow is tracked.
  Expiring one lease cannot return another owner's offset; the last release adds
  back only the tracked amount, caps at current maximum and preserves genuine
  negative exhaustion. This is additive ownership, not an old-stat snapshot.
  Native/external changes which actually alter raw remain visible. Engine effects
  which cannot drain an already negative Fatigue retain real-KO semantics.
  A native instant refill larger than the reserve can temporarily interrupt KO
  before the next Lua hold; public API supplies no post-magic pre-animation hook.
  See [known limitations](../KNOWN_ISSUES.md).
- Existing percentage-regeneration correction uses the virtual resource during
  an owned borrow, including the full/near-full/equal-native-rate cap. Target
  regeneration and independent native flat restores remain separate. Movement,
  attack and Guard drains cannot floor our negative raw to zero; knockout root
  motion/stale input is not charged as paid movement. Own refunds apply the
  genuine resource cap. Ordinary paths with no borrow retain their prior rules.
- Successful hostile Actor contact wakes Sleep even at zero damage. Physical
  notifications use the existing final Combat tail after cancellation/armor;
  missed/avoided/canceled hits do not wake. Owned magical impacts use the accepted
  post-defense route, including damage reduced to zero by resistance; absorbed or
  Ward-blocked hits do not wake. No new hit/roll/damage is generated by wake logic.
  Future Nightmare's planned exception is not active; arbitrary flags/spell IDs
  cannot exempt an attack before its authenticated owned delivery is implemented.
- Successful native confirmation uses existing independent-witness Assault rules,
  preserving pre-effect innocence. Victim alone, companions, concealed casts and
  existing legality exceptions retain common behavior. The harmless private marker
  creates no stock assault or immediate self-wake.
- Current-version saves preserve exact marker identity, lifetime, max-only XP,
  crime and the shared offset/leases (saved by Combat). Load adopts the already
  persisted lease only after its exact marker is confirmed, without reinjection,
  a source add or renewed reward. Namespace reconciliation releases orphaned
  Sleep leases while preserving combat ownership. Failed resource releases remain
  retryable and saved; death/inactivity/disable/expiry/accepted hit remove only
  owned state. Genuine exhaustion can keep the actor knocked out after Sleep ends.
  Ordinary native hit-animation phase is not serialized by OpenMW: load may replay
  the fall while Sleep is active, or choose ordinary knockdown recovery after wake.
  Sleep lifetime/resources remain saved; no manual phase replay or old-save migration.
- 2026-10-11 real native KO supersedes the previous frozen-pose implementation.
  The user's observation that slowing it did not improve visible movement is
  recorded: live helper clocks were1.52–1.54s/2.13s, but smooth transitions plus
  per-frame cancel/play repeatedly restarted blending. Native KO removes that
  sampling path. `illusion.sleepKnockout.enabled=true`; previous fall/getup speeds,
  movement hold and pose tolerances are retired. Stock native timing is used.
  Spell power20/30s/cost35/XP0.1s, Mind scaling and common defenses are unchanged.
  Shared starter remains120 spells (91 release/29 channel), Illusion10/23;
  +50,000 carry remains until mod testing ends.
  **IMPLEMENTED / focused verification pending / native knockout feel UNTESTED.**

## Девятая реализация: Ярость и Искажение разума

**DECIDED / IMPLEMENTED / 16 changed Lua syntax targets and 18 unique focused models TESTED with mocked engine APIs / native basic Frenzy gameplay confirmed by user; edge checks UNTESTED.**

2026-10-11: пользователь подтвердил «отлично работает» после установки Ярости.
Это подтверждение базовой работы в игре; отдельные случаи выбора противника,
свидетелей, сопротивления, перка и save/load этим сообщением не подтверждены.

- `requiem_illusion_frenzy_target` / Ярость: apprentice Target projectile, shared
  inert SFP carrier, release-frozen strength, launch-committed cost, impact recipient,
  typed Ward/Mirror/Absorption/MR/level and living-only eligibility. Existing control
  owner now accepts Frenzy in the same strongest Calm/Fear/Frenzy slot; no second
  transport, native hostile carrier, native Reflect or cast XP.
- TEST power20, fixed30s, cost35/Ward35, preparation0.5s, speed×1.5, raw effect
  Illusion XP0.1/s. Mind Manipulation alone scales base-skill power up to×2 at100
  and unlocks Prepared Empowered×2/cost×1.5: normal40/empowered80. Emotion is only
  its prerequisite, with no second bonus. Modified skill is ignored. Common
  apprentice costs apply once. Damage does not stop Frenzy; Courage neither blocks
  nor cures it and retains its independent beneficial slot.
- Sixth perk `requiem.illusion.mind_manipulation` / Искажение разума: minimum base
  Illusion50, requires Влияние на эмоции, visible graph line and distinct position
  without moving the five existing nodes. Shared funding/current-save/respec rules
  own activation. At this step Sleep remained planned; its later implementation is recorded above.
- One private native FrenzyHumanoid/Creature source adds technical Fight1000;
  exact source retirement removes only that native delta, never restores a whole
  stat/AI snapshot. The technical value is independent of the target-level power.
  Native Frenzy is not flagged Harmful, so it does not add a second native
  attack/crime path. Existing observer/manual decisions and NPC casts are suppressed
  by shared control.
- After native confirmation, keep any existing Combat. If none exists, make one
  attempt per source to seed Combat against the nearest eligible nearby actor in
  radius1000: same space, alive, movable, valid/enabled/processed, no Invisibility
  or full Chameleon, and an unobstructed world/door/heightmap ray. Player, caster
  and followers are candidates. TEST ray heights120 NPC/70 Creature/75 target.
  Use supported `AI.startPackage(...cancelOther=false)`; preserve routines and
  other Combat packages. No forced movement, repeating scan or target reset.
  Persist `frenzyCombatInitialized`, even with no candidate, without replay on load.
  A save before the first native confirmation still receives its one initial
  attempt when the source confirms; an already attempted source never repeats it.
- Native combat still selects its own target among Combat packages, may add native
  hostilities and may continue after magic expires. Public AI packages have no
  ownership identity, so cleanup does not delete arbitrary same-target Combat.
  No continuous nearest-target guarantee, reachability override or later acquisition
  after an empty initial scan. Refresh grants a new source/attempt. This is the
  bounded first implementation; ongoing battle behavior needs native validation.
- Shared witnessed Assault extends to confirmed Frenzy: impact-time actor/evidence,
  innocence before Fight/Combat changes, fixed bounded witness set and original
  active hostile-control innocence across Fear/Frenzy refresh. No crime on miss,
  failed defenses/native behavior or reflected copy. Any pre-existing Combat/Pursue,
  victim-alone, followers and concealment rules remain; Creature is not a crime victim.
- Current source/remaining time/XP/behavior flags survive saves without native re-add,
  Combat replay or XP replay. In-flight ownership remains transient. Starter119
  public spells once; +50,000 carry stays. RU/EN and MWE distinguish Mind strength
  from Emotion. No old-save migration, NPC caster, Player control, scroll/mass spell.

Primary implementation constraints: [native Fight modifier](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/spelleffects.cpp),
[native aggression](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/actors.cpp#L654-L663),
[native Combat target selection](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/aisequence.cpp),
[public nearby API](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/files/lua_api/openmw/nearby.lua),
[native effect flags](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/components/esm3/loadmgef.cpp).
See [decision](../DECISIONS.md), [casting](MAGIC.md) and [native checks](../KNOWN_ISSUES.md).

## Восьмая реализация: Страх на расстоянии

**DECIDED / IMPLEMENTED / 9 changed Lua syntax targets and 14 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.**

- `requiem_illusion_fear_target` / Страх: apprentice, one Target projectile. A
  data-only profile extends the existing inert SFP carrier → GLOBAL mental hit →
  typed Ward/Mirror → victim Fear owner. Reticle/third-person aim, actual collision
  recipient, launch-committed payment and current-save cleanup reuse ranged Calm.
  No new runtime, native hostile carrier, Reflect, cast XP or external edits.
- TEST power20, duration30s, cost35/Ward35, preparation0.5s, speed×1.5, raw active
  Illusion XP0.1/s. Emotion scales power up to×2 at base100 and unlocks Prepared
  Empowered×2/cost×1.5: normal40/empowered80 at100. Modified skill and other family
  perks do not scale it; common apprentice cost rules apply once.
- Shared living NPC/Creature eligibility and one impact-time MR-minus-Weakness,
  level/Absorption/owned Ward outcome. Technical private native Demoralize1000
  drives Flee without being the level ceiling. Damage does not end Fear. Combat
  seed, native AI limitations and exact cleanup follow Fear Touch; Courage blocks
  new Fear, and all Calm/Fear IDs share one strongest-source control slot and XP.
- Crime begins at the actual recipient hit, before Ward/native Combat changes,
  through the unchanged witness window below. No query on release/miss/wall;
  only successful confirmed Fear on an innocent NPC with an independent visible
  witness can create one native Assault. Target alone, existing Combat/Pursue,
  hostile/werewolf gates, follower witnesses and concealment retain existing rules.
  Combat started during flight is evaluated at impact. Failed/resisted/blocked/
  reflected/unconfirmed effects do not confirm crime. No native Assault on Creature.
- Launch acceptance spends cost once even on miss/resistance/load; pre-launch
  failure refunds. Frozen release strength, existing8s flight/1s grace and9.5s
  feedback timeout are unchanged. Save/load retains active Fear/XP/source identity
  without replay; in-flight ownership is transient. No old-save migration.
- Public/private/carrier IDs are distinct from Touch Fear and Calm. RU/EN and MWE
  use shared Fear descriptions, including witnessed Assault and damage persistence.
  Starter118 public spells once; +50,000 carry remains. NPC Fear caster, Player
  reception, scrolls and mass Fear remain future work; numbers are TEST / NOT FINAL.

See [decision](../DECISIONS.md), [casting](MAGIC.md) and
[native checks](../KNOWN_ISSUES.md). Native flight/AI/appearance/crime/save checks
remain pending; the prior user-confirmed city case applies to Fear Touch only.

## Седьмая реализация: Успокоение на расстоянии

**DECIDED / IMPLEMENTED / 15 changed Lua syntax targets and 19 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.**

- `requiem_illusion_calm_target` / Успокоение: apprentice, one targeted projectile,
  same directed Normal/Quick and native Prepared Empowered release. Existing SFP
  flight/collision owns one harmless/unreflectable inert visual carrier; real
  mental payload uses the existing GLOBAL → typed Ward → victim control owner.
  No native Calm hit, second defense/cost/cast XP or new state/XP pipeline.
- Existing shared bolt aim follows rendered reticle in first person, actor centre
  in third person, with near-wall safety. Aim freezes at release, no target lock
  or homing. Actual collision chooses the eligible living NPC/Creature; Touch320
  check applies only to Touch controls. Projectile lifetime8s with completion
  grace1s is shared; speed multiplier1.5 relative to native Calm visual template.
- TEST base power20, cost35, Ward power35, preparation0.5s, fixed30s, Empowered
  power×2/cost×1.5, native Calm100, raw active-effect XP0.1/s. Emotion alone scales
  power by `1+clamp(baseIllusion,0,100)/100` and permits empowerment; at base100
  normal40/empowered80, modified skill and other families ignored. Common
  apprentice/mastery/Intelligence/armor cost rules apply once.
- Power/duration/Ward snapshot freezes at release; target eligibility, MR-minus-
  Weakness, level and one absorption outcome resolve on actual hit. Living-only,
  Player/self exclusions, no Calm crime, damage break, Combat suppression and
  original routines/memory follow Calm Touch. Both Calm IDs/Fear share strongest
  control slot and target:control XP dedup; Courage remains independent. Private
  typed source IDs differ, exact old/queued source cleanup preserves foreign ones.
- New projectile profile alone defers its direct reservation to launch ACK. One
  accepted carrier commits cost once; request remains for final feedback and a
  derived9.5s timeout. Miss/wall/expiry/resistance/load/reset after launch cannot
  refund that cost. Missing/failed launch or invalid aim before accepted carrier
  refunds the reservation. Existing Touch and other projectile payment policies
  remain unchanged. No effect/XP is granted for launch or miss.
- Ordinary SFP Ward handling bypasses only registered inert mental projectile
  carriers, avoiding a zero-power block/veto before the real owned mental hit.
  Other SFP spells/carriers retain their previous behavior. Player mental
  reception and NPC ranged caster are still unsupported; this does not expand
  their eligibility or expose native Reflect.
- Current save preserves timed owner/XP/source sequence without replay/extension.
  Transient in-flight ownership resets on load; restored visual carrier is inert
  and already committed cost remains spent. No old-save migration, scroll or mass
  version. Starter117 public spells once, +50,000 carry retained. RU/EN public and
  magic menu use shared Calm strength/duration/resistance/active-XP descriptions.

See [decision](../DECISIONS.md), [casting](MAGIC.md) and
[native checks](../KNOWN_ISSUES.md).

## Шестая реализация: Размытие

**DECIDED / IMPLEMENTED / 14 changed Lua syntax targets and16 unique focused models TESTED with mocked engine APIs / native gameplay UNTESTED.**

- `requiem_illusion_blur`: apprentice, maintained Self, same hands-free
  Normal/Quick/Prepared Empowered release, toggle, marker and upkeep owner as
  Night Eye/Muffle. It remains through weapon/spell selection changes and damage.
  No new channel, native Sanctuary roll, concealment or reflect effect.
- TEST fixed20% weapon Avoidance, Vision Empowered40%; base/modified Illusion,
  Intelligence and hearing/emotion perks do not increase strength. Обман зрения
  alone unlocks empowerment and reduces live family upkeep by up to25% at base100.
  Activation0, preparation0.35s, base upkeep2 Magicka/s, empowered×1.5, raw paid
  active-effect XP0.1/s; shared apprentice mastery/Intelligence/armor costs apply
  once. Strength freezes at enable; upkeep follows current perks/attributes.
- Data-only `requiem_blur` aggregate enters `physical_avoidance` for Player/NPC/
  Creature successful Melee (including unarmed) and Ranged weapon contacts,
  regardless of armor. Its own max-only group composes with existing Evasion in
  one roll: `min(.75, 1-(1-Evasion)*(1-Blur))`. Dodge10% + Blur20%=28%;
  Meteoric50% + empowered40%=70%. Deterministic active Dodge remains outside
  the passive cap. Magic, including Icy Shard's physical component, is excluded.
- Canceled contacts never reach Requiem damage normalization, Guard/Armor/Impact
  or the poison observer. The existing combat Avoidance callback now invokes the
  local `RequiemWeaponPoisonHit.observeHit` only after the one avoidance decision;
  the independent reverse-order poison hook is removed. Avoided melee does not
  spend/apply poison; ranged release still spends even on misses and avoided
  contacts do not deliver its payload. Global coating authority/charges unchanged.
- Reuses independent per-spell integer delta ownership, concurrent buffs, marker
  confirmation, exact owned cleanup, Dispel/death/inactive/empty Magicka and
  current save/load without add/payment/XP replay. Foreign aggregate remains.
  No old-save migration, scroll or NPC AI selection; NPC release can use the
  existing provider. Starter116 public spells once, +50,000 carry retained.
- RU/EN and MWE show strength, upkeep, combination/cap, toggle and effect-time XP.
  Engine successful-hit side effects may precede Lua Avoidance: native on-strike
  enchantments/disease cannot be undone by this callback. This inherited passive
  avoidance limit remains; no external/native rollback is introduced.

See [combat](COMBAT.md), [poison](ALCHEMY.md), [decision](../DECISIONS.md)
and [native checks](../KNOWN_ISSUES.md).

## Пятая реализация: Воодушевление

**DECIDED / IMPLEMENTED / 12 changed Lua syntax targets and 17 focused models TESTED with mocked engine APIs / native gameplay UNTESTED.**

- `requiem_illusion_courage_touch`: novice, beneficial Touch320, aimed
  Normal/Quick `boundWeapon`/`eqcastr`, Prepared Empowered native target cast.
  Only chosen living NPC/Creature, non-self/non-Player; no ally faction predicate
  or change of allegiance. A player can help any eligible recipient.
- A separate Courage slot extends the existing `illusion_control_actor`, source
  lifetime/cleanup and effect-XP pipeline. Calm/Fear retain their shared strongest
  control slot. Courage coexists with Calm and is not `isControlled`: it does not
  suppress observer/AI, cancel NPC spells, seed/remove Combat or cause crime.
  Damage does not break it. Helpful application bypasses hostile Ward/Mirror,
  MR/Absorption and target-level checks.
- Confirmed positive private RallyHumanoid/Creature cures only our exact active
  or queued Fear source. Pending/failed Courage cannot cure it. `isEncouraged`
  rejects later Requiem Fear with SPENT/courage-protected before its defenses;
  a rejected cast never confirms crime or trains at cast. Calm remains independent.
  Foreign Demoralize sources remain; native Rally reduces their Flee contribution
  rather than deleting them. No blanket foreign-Fear immunity is promised.
- TEST fixed native Rally2000 reduces Flee and restores only its delta on removal.
  Keep all Combat/routines and the Fear-created Combat context. The engine chooses
  whether to continue attacking; forced flee for impossible attacks/unreachable
  targets is not overridden by unsafe movement or AI package replacement.
- TEST cost20/preparation0.35s/normal30s/empowered cost×1.5/raw effect XP0.1/s.
  Without Emotional Manipulation, duration30s at every skill; the family perk
  adds up100% duration at baseIllusion100, and Prepared Empowered doubles duration.
  At base25:37.5/75s; at100:60/120s. Modified skill and other family perks do not
  scale this. Calm/Fear retain their own power scaling and fixed30s duration.
- Public inert Touch selector has30s metadata. Private harmless/unreflectable
  native Rally has the technical120s maximum; victim ownership removes that exact
  source at the granted duration. Stronger original granted duration rejects a
  shorter refresh, equal/longer replaces without stacking. Exact queued IDs,
  cleanup/deferred adds, native failure/dispel/expiry/death/inactive, pause and
  current saves are covered by the existing owner; no reapplication on load.
- Cumulative XP dedup is now per target and owner slot (control/courage), so
  concurrent Calm+Courage both train during active time. Final interval is owed
  once, including native expiry at120s; current load neither replays time nor
  extends it. No old-save migration. NPC choice/casting, Player/self variant,
  mass Courage and scrolls remain future work. Starter has115 public spells once;
  +50,000 testing carry remains. RU/EN and MWE show duration and fixed protection.

Native game behavior remains **UNTESTED**. See [pending checks](../KNOWN_ISSUES.md)
and [decision](../DECISIONS.md). Primary behavior:
[OpenMW Rally modifiers](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/spelleffects.cpp),
[native Combat decisions](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/aicombat.cpp).

## Четвёртая реализация: Пугающее касание

**DECIDED / IMPLEMENTED / focused models TESTED / native gameplay UNTESTED.**

- `requiem_illusion_fear_touch`: novice, Touch320, Normal/Quick/Empowered release,
  направленный `boundWeapon`/`eqcastr`; Empowered — native `spellcast` target.
  TEST base cost20, preparation0.35s, duration30s, power10, Empowered ×2 / cost×1.5.
- Только живые NPC/Creature, как Calm; одна общая категория и одна первоначальная
  Ward/Mirror/Absorption/MR-minus-Weakness проверка. Влияние на эмоции открывает
  усиление и добавляет до100% силы при baseIllusion100: Normal20/Empowered40.
  Modified skill не влияет; Willpower уже входит в MR, повторного native defense нет.
- Victim владеет одним точным приватным DemoralizeHumanoid или DemoralizeCreature
  source. Движок временно увеличивает Flee и сам снимает delta при expiry/Dispel.
  TEST technical native magnitude1000 относится к поведению AI, а не к допустимому
  уровню цели; Calm сохраняет native magnitude100. Public selector инертен.
- Fear не снимается от Health/Fatigue/Magicka damage или native Health loss.
  Calm сохраняет прежнее прекращение от вреда. Оба делят один текущий control slot:
  сильнейший отклоняет более слабый, равный/сильнее заменяет предыдущий exact source
  без stacking. Queued cross-kind replacement/load сохраняют прежние safeguards.
- Native бегство работает внутри Combat. Существующие Combat/routine/Pursue цели
  сохраняются; если Combat отсутствует, после подтверждения native источника один
  раз создаётся Combat против caster с `cancelOther=false`. Этот контекст может
  оставаться после Fear до обычного прекращения движком. Удаление по target/type
  не используется: у AI package нет доступного ownership ID. Сам seed не
  добавляет crime/disposition/provocation; замеченное нападение учитывается
  отдельно через стандартный Crimes API по правилу ниже.
- Requiem observer сохраняет восприятие и память, освобождает собственные manual
  controls и временно приостанавливает боевые/search/warning решения. NPC prepared
  cast отменяется через общий refund; новые касты не начинаются при Calm или Fear.
  Combat/Flee остаются у движка; AI и управление движением не отключаются.
- XP только за подтверждённое активное время: TEST0.1 raw Illusion XP/s, общий
  cumulative source/target receiver и class multipliers. Нет cast/apply/pause/load
  XP, повторной оплаты, native re-add или Combat seed при текущей загрузке.
  `fearCombatInitialized` сохраняет одноразовое решение; исчезнувший Combat не
  восстанавливается каждый кадр. NPC Fear casting/Player control/scroll не добавлены.
- RU/EN меню использует общие config metadata и правильные living-target сообщения.
  Каталог теперь115 публичных spell; стартовый скрипт выдаёт Fear один раз в новой
  тестовой игре, +50,000 carry остаётся. Старые сохранения не мигрируются.

Модели проверяют native delta ownership, existing/neutral Combat, отсутствие
повреждающего break, Calm↔Fear matrix и queued replacements, foreign sources,
current save до/после подтверждения/seed, expiry30/60/144FPS/fractional dt, actual
observer/NPC gates и полный Touch→Ward→victim→XP маршрут. Всего14 изменённых Lua
syntax targets и14 профильных моделей. Внешние моды и ресурсы не редактировались.

**Native limitation / UNTESTED:** это стандартное решение OpenMW AI о бегстве,
а не Lua forceFlee. Heal potion/enchantment actions могут подавлять решение;
werewolf AI имеет исключение. Невидимая/недостижимая/мёртвая Combat цель, отсутствие
пути, вода/суша и безопасная дистанция могут остановить бег. Уже сражающаяся цель
может бежать от своего текущего противника. Значение1000 — TEST, не обещание
безусловного непрерывного бега; реальную реакцию необходимо проверить в игре.
Основание: [native Demoralize](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/spelleffects.cpp),
[Combat flee policy](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/aicombataction.cpp),
[AI stack](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/aisequence.cpp).

## Преступление при Страхе и Ярости

**DECIDED / IMPLEMENTED / 8 unique focused models TESTED with mocked engine APIs /
native city Assault TESTED in the user's reported scenario; native concealment/edge checks UNTESTED.**
По прямому указанию пользователя сама цель не считается свидетелем. Успешное
наложение Fear/Frenzy на мирного NPC регистрируется как Assault только если игрока
видел и распознал независимый посторонний NPC. Восприятие caster берётся из
общего Requiem observer через `getWitnessVisualEvidence(player)`: свежая геометрия
кастера, current-profile, положительный visual rate/lighting, world LoS и отсутствие
Invisibility. Открытый non-Sneak каст использует read-only `openActionVisualRate`
внутри native alarm range независимо от обычного forward cone: нападение может
заметить и стоящий спиной NPC. Idle awareness75 и обычный exposed auto-confirm
radius1600 не задерживают эту проверку. При Sneak остаются текущий FOV, shared
auto-confirm либо уже накопленные awareness ≥ warningThreshold, cached visual
contact и age ≤ pulseTtlSeconds. Обе ветки требуют свежей незагороженной видимости;
старое обнаружение не позволяет видеть через новую преграду. Обычный observer,
его awareness/AI и combat/sneak-attack contact не меняются.
Это согласованная игровая проверка «заметил каст»; отдельного sight-ray к жертве
и второго собственного расчёта скрытности нет.

- Перед применением эффекта собирается фиксированный набор active same-space Actors
  (для снаряда — при actual collision, для касания — при ray hit); только
  живой способный двигаться NPC в native fAlarmRadius может свидетельствовать.
  Player, victim, недееспособные NPC, враги victim и рекурсивные Follow-спутники
  player исключены. Creature участвует только в Follow graph; неизвестная или
  циклическая цепочка не даёт независимого свидетельства. Несколько свидетелей
  дают один crime. Нет отдельного требования Alarm100 для самого свидетеля:
  обычные native Alarm/bounty/guard/faction последствия решает Crimes.
- Innocence замораживается victim-local до Ward/Combat изменений. Любой Combat
  или Pursue, werewolf и idle modified Fight ≥ существующего Requiem
  minimumHostileFight освобождают от нового Assault. Категория живых исключает
  vampires. Активный Fear/Frenzy сохраняет исходную innocence при refresh: собственный
  Combat seed не превращает исходную мирную цель в законную цель для повторного
  Fear/Frenzy. После expiry существующий Combat опять оценивается обычным способом.
- Проверяется именно успешный, подтверждённый private native source с положительным
  сроком и рабочим Fear behavior. MR/level rejection, Absorption, Ward block,
  weaker-source rejection, invalid/failed/expired application и reflected copy
  crime не подтверждают. Это правило успешного наложения, не копия native harmful
  spell-attempt semantics. Calm и другие заклинания этой правкой не изменяются.
- TEST config: `illusion.controlCrimeWitnessTimeoutSeconds=1.0` (было0.5)
  ограничивает наблюдение того же первоначального набора. Initial Follow snapshot
  собирается сразу, первая visual query выполняется при начале; отрицательный
  ответ не закрывает актёра, а перепроверяется на общем stealth poll0.20s до конца
  окна. Положительный ответ сохраняется без отката. Новые актёры и находившиеся
  вне первоначального alarm-radius набора не добавляются. После разрешения Follow
  graph и подтверждения успешного Fear один независимый положительный свидетель
  позволяет ранний единственный Assault. Без него решение ждёт конца окна.
  Каждый положительный local sample и его GLOBAL receipt повторно проверяют
  текущий fAlarmRadius; наблюдение снаружи не принимается, даже если актёр позже
  вернётся в радиус. Initial Follow graph при отрицательном ответе сохраняется.
  Время active simulation, pause замораживает окно. Native confirmation использует
  существующий `magicCasting.targeted.resultTimeout=2`.
  Источник резервируется общим saved illusionSourceSequence. Pending подтверждение
  и уже собранные snapshots/Follow graph/остаток времени сохраняются, без новых
  запросов на load; open local queries очищаются при load/inactive. Consumed source
  удаляется до одного native call. Ошибка или
  wasCrimeSeen=false не повторяются. Запрос, не получивший нужного ответа в срок,
  отбрасывается; потерянный ответ не восстанавливается новыми доказательствами.
- Без третьего свидетеля `I.Crimes.commitCrime` вообще не вызывается, включая
  жертву-стражника. При свидетеле вызывается обычный Assault с реальным victim.
  Движок владеет bounty/disposition/Fight/Pursue/crime-ID/faction consequences;
  нет прямой записи штрафа, fake damage или harmful native payload. RU/EN
  описание предупреждает о замеченном посторонними нападении.

**API limitations:** native Assault принудительно считает victim aware; параметр
victimAware=false его не исключает. Поэтому внешний gate обязателен. Native
canCommitCrimeAgainst и его distance/disposition aggression biases публично
не доступны; текущий gate намеренно использует существующую Requiem hostility
границу и консервативно исключает любой Combat. Native исключение Combat только
против NPC и точные bias формулы здесь не обещаются. `Actor.canMove` исключает
также парализованного свидетеля. Creature victim не является crime victim в API.
Городские последствия идут через обычный native Assault. Полное совпадение с
оружейным нападением не обещается: native reporting может пройти через стены,
а Fear сохраняет обязательные LoS/видимость и отдельное независимое свидетельство.
Сторонние файлы не менялись. Основание: [OpenMW crime](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/mechanicsmanagerimp.cpp),
[AI engagement](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/aisequence.cpp).

**2026-10-10 bounded-window follow-up / DECIDED / IMPLEMENTED / 9 Lua
syntax targets and 8 unique focused models TESTED with mocked engine APIs /
native city case confirmed by user; broader checks UNTESTED:** live22:59 still misses an independent guard after
successful peaceful Fear. The bounded observation and open-action rules above
replace the earlier single-query behavior. An immediate positive still finishes
early once graph/effect are confirmed; native calls never retry. Spell balance,
Fear behavior, post-expiry Combat exemption and +50,000 carry are preserved.
[Decision](../DECISIONS.md), [native checks](../KNOWN_ISSUES.md).

**Historical first fresh-witness correction / IMPLEMENTED at that stage:**
live22:43:31 shows successful eligible Fear on Kunthar. Dralas Gilu has raw visual
contact but score35.79 and is rejected by the generic awareness75 gate, despite
an openly standing caster. The crime also reads a previous0.088s-old poll and
finishes before the next observer update. New action-time vision calculates
current geometry without a full update or idle acquisition delay. The regular
observer and query share the extracted exact visualPerception calculation.

The bridge accepts current open visual contact even outside ordinary exposed1600
radius, still within native fAlarmRadius. Sneak retains existing recognition and
auto-confirm; fresh geometry always remains necessary. Evidence collection stays
one pass over captured actors; its0.5s reply deadline and mandatory open-cast FOV
have since been superseded by the bounded-window rule above. Debug WITNESS records
fresh/stance/distance/front/LoS/
visualRate as well as cached awareness. No ordinary perception, hostility, AI,
crime retries, balance or save schema change. New real-observer models cover
low-score exposed casting, old-negative/current-positive and inverse geometry,
concealment/Sneak and read-only query state. Native registration after this
correction still requires an in-game retest. [Decision](../DECISIONS.md).

**2026-10-10 correction / IMPLEMENTED / native retest UNTESTED:** live22:18:07
Fear на Кунтаре прошёл, сторонние guards ранее распознали игрока, но Assault не
зарегистрировался. Первоначальный crime bridge ошибочно читал snapshot.visualContact:
этот признак описывает боевой/victim контакт и намеренно false у мирного NPC,
даже при awarenessScore100 и положительном civilian perception pulse.
Добавлено отдельное read-only snapshot.awarenessVisualContact из уже вычисленного
raw visualContact; боевой признак и формула восприятия сохранены. Raw field очищается
при death/no player/other space/summon ownership/load/inactive; disabled observer
не даёт свидетельства. Crime bridge теперь читает этот признак.

Первоначальная модель соединяет реальные observer update/snapshot, local crime bridge и
GLOBAL coordinator с native Crimes stub: до исправления positive civilian case
падает, после — даёт один Assault при combatContact=false. Проверены реальные
LoS/FOV/light/invisibility/Sneak, Follow/Combat и lifecycle ограничения. В полном
Fear fixture больше не подменяется civilian vision боевым contact. Debug-only,
одноразовые BEGIN/WITNESS/CONFIRMED/END/ASSAULT записи показывают source, eligibility,
raw visual vs combat contact, awareness/profile/age, число ответов, API fault и
причину no-independent-witness/unconfirmed/ineligible. Нет frame logging или нового
crime retry. Исправление:5 changed Lua syntax targets и7 focused models TESTED;
новые native guard/bounty реакции после restart остаются UNTESTED. Баланс не менялся.

**2026-10-10 follow-up / live evidence / IMPLEMENTED diagnostics:** fresh22:32–22:33
log confirms positive independent witness candidates on sources2/3/6/8, so the
civilian snapshot bridge now works in OpenMW. No native Crimes call was reached:
source1 succeeds on peaceful Kunthar but all independent witness snapshots are
negative; guard/source2 and Dralas Gilu/source3 never confirm their effect;
Kunthar sources4–8 succeed but are exempt because his first Fear expired and its
Combat context remains. Installed content supports insufficient power: guard
level20 exceeds raw10, and Dralas level10/Willpower87 has MR reducing raw10 below
his level. Exact live effective power was not recorded in that session.

The user explicitly preserves the post-expiry Combat exemption. No persistent
provocation history, AI deletion, spell-power or witness relaxation is added.
Victim-local debug-only CRIME_ELIGIBILITY now names peaceful/existing-combat/
existing-pursue/werewolf/hostile-fight/unavailable-ai/invalid-victim and identifies
active-fear-origin refreshes. RESULT records actual APPLIED/SPENT/ERROR reason;
resisted adds rawPower/effectivePower/targetLevel. Existing response events, native
sources, saves and crime calls are unchanged. Focused diagnostics and shared
models verify the reported sequences; corrected end-to-end native Assault and
new diagnostic output still require a restart and a peaceful susceptible target
with an already seeing independent NPC. [Decision](../DECISIONS.md).

Модель полного Touch→Ward→source→witness→Crimes маршрута проверяет жертву одну,
несколько/невидящих/устаревших/неподготовленных/invisible/dead/incapacitated NPC,
range/cell, Creature, recursive/cyclic/unresolved Follow, self-defense/arrest,
защиты, native source/behavior failure, refresh, previous reply deadline, pause/current-save
и отсутствие повторов при false/exception. Остальные11 профильных моделей
и10 изменённых Lua syntax targets проходят. Native restart и реальные bounty,
guard/faction/tooltip реакции остаются **UNTESTED**.

## Третья реализация: Успокаивающее касание

- `requiem_illusion_calm_touch`: новичок, Touch 320 world units, общий
  Normal/Quick/Empowered release. Базовый расход 20 магии, подготовка 0.35 с,
  усиленный расход ×1.5; общий matching-rank/Intelligence/броня/оборудование
  учитываются существующим caster. Поддержания магией после release нет.
  Normal/Quick явно используют направленный `boundWeapon`/`eqcastr`, как лечение
  касанием; Empowered сохраняет native `spellcast` target. Общая дальность
  касания увеличена 192 → 256 → 320 (TEST), также для Восстановления.
  При INVALID_TARGET используется «Наведитесь на живую цель» из общего RU/EN
  actor hint; подсказка про замки предназначена только для Стука.
- Только живые NPC/существа: не сам caster, не Player, не мёртвые, нежить,
  даэдра, механизмы и вампиры. Категория берётся из общей классификации.
  Master of Mind ещё не реализован и не меняет эту начальную выборку.
- Сила — допустимый уровень цели: без семейного перка 10; с Влиянием на эмоции
  `10 × (1 + clamp(baseIllusion,0,100)/100)`. Временный modified skill
  игнорируется. Перку нужны базовая Иллюзия 25 и Ученик, с отдельной линией.
  Он открывает дополнительный усиленный ×2. При base 100: normal 20,
  empowered 40. Сила фиксируется при release; срок всегда 30 секунд.
- Общий owned-hit Ward/Mirror маршрут принимает типизированный mental hit.
  Текущий Ward owner защищает Player; у NPC своего Ward/Mirror owner пока нет.
  Для живого NPC он пересылает касание без фиктивной защиты. Затем victim
  один раз проверяет поглощение и умножает силу на
  `max(0,1 − (resistmagicka − weaknesstomagicka)/100)`.
  Если итоговая сила меньше уровня цели, эффект не применяется. Willpower
  уже включён в MR; повторного native resistance/cast chance/Reflect нет.
  Валидное поглощённое/устойчивое/слишком слабое касание расходует магию,
  не даёт cast XP. Невалидный recipient/range следует общему preflight refund.
- После принятия victim добавляет один собственный приватный native Calm:
  Humanoid для настоящего NPC, Creature для настоящего Creature. Движок владеет
  временным Fight modifier, native Dispel и сроком. Публичный selector инертен;
  оба источника безвредны и не создают нулевую Combat-провокацию.
  Удаляется только точный owned activeSpellId; чужие источники сохраняются.
- Пока Calm действует, Combat пакеты снимаются, Requiem observer не запускает
  бой/warning/search и освобождает собственные controls; восприятие продолжает
  обновляться. Подготовленный NPC каст отменяется с обычным возвратом резерва.
  Отношение, память о преступлениях и провокации не сбрасываются. По окончании
  возвращается обычная AI-политика; старый NPC-против-NPC Combat не воспроизводится.
- Эффект прекращается при реальном положительном Health/Fatigue/Magicka damage
  от 0.001 после cancellation/Guard/Armor/difficulty. Нулевой контакт,
  промах/уклонение/полное блокирование не прекращают его. Дополнительное
  сравнение Health обнаруживает их итоговую потерю от native poison/magic
  и прямого script damage. Одновременное лечение может скрыть такой урон;
  native Fatigue/Magicka без Combat hook этим Health-поллингом не охвачены.
  Сильнейший активный собственный Calm отклоняет более слабый; равный/сильнее
  заменяет его без stacking. Это не сбрасывает чужой Calm или базовый Fight.
- Опыт только за подтверждённое активное время: TEST 0.1 raw Illusion XP/с,
  через существующие class multipliers. Caster получает cumulative victim
  reports; global saved sequence и latest sequence/elapsed per target предотвращают
  replay/старые queued reports после замены и current load. Нет cast/apply/pause/load
  XP или missing-leveling backlog. Reflected payload не обучает исходного caster.
  Смерть/Dispel/inactive/отключение завершают ownership; queued native failure
  убирает orphan source. Текущий save/load не readd и не продлевает native срок.
- Это только player casting; NPC targeted adapter, Player mental control,
  NPC Ward/Mirror owner и свиток Calm пока не добавлены. Shared typed Ward
  handler уже сохраняет block/break/Mirror семантику для дальнейшего расширения.
- RU/EN меню показывает силу/срок/семейный бонус/начальный MR и обучение во
  время эффекта, скрывает инертный native selector. Существующий cumulative
  catalog starter выдаёт spell в новой тестовой игре; +50,000 carry остаётся.
  Миграции старых сохранений отсутствуют.

**IMPLEMENTED / focused actual-module models TESTED with mocked engine APIs /
native gameplay UNTESTED.** Проверки моделей покрывают eligibility, исходы
защиты, effect-time XP, damage break, exact native ownership, current save/load,
перки, содержание и меню. Профиль Normal/Quick/Empowered, границы 300/320/321,
shared Restoration acquisition/retention, Calm/Knock invalid-target messages и
RU/EN проходят 10 профильных моделей; 7 изменённых Lua проходят syntax. Настоящие AI/каст/Dispel/UI остаются на игровой
проверке; направленную позу нужно проверить от первого и третьего лица.

### GLOBAL dependency correction, 2026-10-10

Native log confirmed14 failed Calm attempts, including mudcrab, with
`module not found: openmw.self` before dispatch. The shared rules eagerly
loaded actor-local `magic_cost_rules` through `illusion_rules`. Cost loading
now occurs only inside maintained local upkeep preview; GLOBAL Touch/Ward
need only shared definition/eligibility math and the frozen caster snapshot.
`test_illusion_global_context.lua` uses a cold independent module cache with
no `openmw.self`, real mudcrab classification and both exact delivery handlers.
It failed with the native error before the patch and passes after it; local
upkeep still calls common costs once. **IMPLEMENTED / 11 focused models TESTED /
native retest UNTESTED.** Full restart is required; this code-only fix can be
checked using the existing spell/save, with unchanged balance and ownership.

## Первая реализация: Ночное зрение

- Уровень новичка, на себя; общий Normal/Quick/Empowered release caster.
  Каст включает эффект, повторный каст выключает. После release руки свободны;
  смена выбранного заклинания или оружия не прекращает поддержание.
- Сила фиксирована: 50 обычно, 100 в усиленном варианте с Обманом зрения.
  Навык и Intelligence не увеличивают яркость. Нативная визуальная сила
  Night Eye в OpenMW насыщается при 100; чужие источники суммируются движком.
- Включение/выключение стоит 0 магии; базовое поддержание 1 магии/с,
  усиленное ×1.5. Обычные общий ранг/Intelligence/броня/оборудование применяются
  через `magic_cost_rules.getChannelCost`, без округления каждого кадра.
- Только Обман зрения снижает семейное поддержание с ростом **базовой** Иллюзии:
  `1 − 0.25 × clamp(baseIllusion, 0, 100)/100`. При навыке 25 снижение 6.25%,
  при 100 — 25%. Без этого перка семейного scaling нет. Временное повышение
  навыка игнорируется; снижение относится к обычному и усиленному вариантам.
- Первый перк Новичка даёт общий matching-rank ×0.45 расход. Ученик нужен
  для линии к Обману зрения, но не удешевляет заклинание уровня новичка.
- Опыт начисляется **только за время реально действующего оплаченного эффекта**:
  `paidSeconds × xpPerSecond`, пока тестовые 0.1 raw XP/с. Используется текущий
  `RequiemLeveling.addSkillUseXp`, включая множители обучения класса.
  Включение/выключение/пауза/прекращение/загрузка опыта не дают. Последний
  неполностью оплаченный кадр учитывается пропорционально. Нет отложенного
  XP при отсутствии API. Каждая будущая поддерживаемая способность может
  иметь собственную скорость в общем balance config.
- Общий provider `maintained_self_buff` зарегистрирован для PLAYER и NPC;
  эффекты держатся независимо. В текущем NPC release executor есть вызов
  того же provider; выбор заклинания AI и выдача его NPC здесь не добавляются.
- Публичный custom selector — снимаемый Dispel маркер. Provider владеет
  только своим целочисленным native Night Eye delta; удаление маркера,
  смерть, нехватка магии, disabled или inactive прекращают действие.
  Маркер 86400 с обновляется каждые 3600 с, с 0.5 с grace на очередь движка;
  эти служебные значения не показываются как длительность заклинания.
- Сила фиксируется при включении; снятие Обмана зрения во время действия
  оставляет текущие 100 до выключения, а скидка upkeep пропадает сразу.
- Текущее сохранение хранит режим, владение delta и таймер обновления;
  загрузка не добавляет яркость второй раз и не повторяет каст/оплату/XP.
  Миграций предыдущих версий нет. Ошибочное применение/очередь маркера
  очищаются, резерв release возвращается.
- RU/EN описание и MWE показывают силу, фактический расход, переключение
  и опыт за действие; нативная служебная строка эффекта скрывается.
  Общий стартовый список `spell_catalog.implemented()` выдаёт заклинание
  в новой тестовой игре; +50,000 переносимости сохраняются. При уже выданном
  стартовом наборе новой выдачи после load нет. Стартовые навыки 100 уже
  достигли капа: для проверки роста нужно снизить базовую Иллюзию.

**TESTED (mocked API):** module upkeep/XP при 30/60/144 FPS, последний кадр,
пауза, Dispel/смерть/inactive, toggle, save/load, foreign Night Eye, queued
failure/cleanup/renewal; реальные release/content/perks/UI и общие cost/rules.
**UNTESTED:** яркость, native Dispel и очереди, save/load в движке, анимации,
меню RU/EN и заметный игровой рост навыка. См. [ожидающие проверки](../KNOWN_ISSUES.md).

## Вторая реализация: Приглушение шагов

- Прежний public ID `requiem_illusion_muffle` теперь входит в curated каталог
  как novice maintained Self. Старые 50%/60 с/30 магии и legacy tooltip удалены.
  Применяется тот же Normal/Quick/Empowered release и общий provider.
- Тестовые Normal 50%, Empowered 100% через Обман слуха; величина фиксируется
  при включении, без скрытого роста от навыка или Intelligence. Базовое
  поддержание 1 магии/с, усиленное ×1.5; активация/выключение 0.
- Обман слуха: базовая Иллюзия 25 и Ученик, отдельная видимая линия дерева
  параллельно Обману зрения. Только семейство Hearing получает снижение
  upkeep `1 − .25 × clamp(baseIllusion, 0, 100)/100` (6.25% при25, 25% при100).
  Vision не открывает усиление/скидку Hearing и наоборот; общие расходы
  мастерства/Intelligence/брони/оборудования считаются один раз.
- Сохранено действующее правило stealth: Muffle снижает **movement noise
  в режиме скрытности**, включая шум надетой брони. Работает при sneak-walk
  и sneak-run; вне Sneak снижение hearing noise не применяется. Обычная
  ходьба/бег не снимают поддерживаемое заклинание. Независимый шум оружия и
  каста не подавляется. Сам Muffle не включает бесшумное колдовство.
- Provider владеет только собственным integer delta custom `requiem_muffle`.
  Существующий `stealth_player` читает общий aggregate и ограничивает итог
  0..100. Сохранены Khajiit50%, Ten Pace Boots100% и другие источники;
  снятие/ошибка/load не вычитают чужой вклад. Native Chameleon не выдаётся.
- Как у Ночного зрения, XP идёт только за оплаченные секунды подтверждённого
  активного эффекта: TEST0.1 raw/s через текущие learning multipliers. Нет
  cast/toggle/pause/load XP. XP не требует текущего движения или Sneak:
  учитывается поддерживаемый платный эффект, даже когда он пока не нужен.
- Ночное зрение и Приглушение поддерживаются одновременно с отдельными
  расходами/XP и состояниями. Одиночный Dispel/source loss/recast снимает
  только свой эффект. Если последний buff расходует общую магию, все
  поддерживаемые состояния очищаются в этом же update, без добавочного XP.
- Save/load текущей версии сохраняет оба native delta без удвоения и нового
  каста/оплаты/XP. Старые timed сохранения не мигрируются. Общий starter
  выдаёт curated Muffle по каталогу; дополнительный legacy ID убран из списка,
  +50,000 переносимости сохраняются. NPC release использует тот же provider;
  новая NPC hearing/detection/AI система здесь не реализована.
- RU/EN MWE показывают Normal/Empowered noise%, фактический upkeep, Hearing
  scaling, scope, toggle и effect-time XP; старые60с и служебные86400с скрыты.

**TESTED (mocked API):** реальный provider → custom aggregate → полный stealth
profile (Sneak/обычная стойка, броня, Khajiit/boots, отдельные weapon/spell cues),
контент/legacy removal, release/gates/perks/UI и обе маски при30/60/144FPS,
частичном расходе, pause/current-save/load/Dispel/очередях ошибок.
**UNTESTED:** реальная custom-effect запись в OpenMW, слышимость NPC, native
Dispel/save/load и UI при пользовательском масштабе; баланс расходов/XP открыт.

## Концепция

Иллюзия объединяет обман зрения и слуха, управление эмоциями, сон и фантомное
воздействие. Поддерживаемая маскировка после завершения каста оставляет руки
свободными и расходует магию до прекращения эффекта. Кнопку каста держать не
требуется.

Враждебное воздействие проходит одну проверку сопротивления при наложении.
Повторных случайных проверок каждые две секунды нет. Массовое заклинание
проверяет каждую цель отдельно. Явные действия могут затем прекратить уже
наложенный эффект по его правилам. Формула первоначальной проверки OPEN.

Сопротивление магии цели участвует в защите от ментального воздействия.
Willpower уже даёт это сопротивление через действующую систему характеристик;
повторный независимый бонус от Willpower не добавляется. Intelligence сохраняет
свою FINAL-роль в стоимости магии. Развитие силы от навыка должно явно
открываться семейным перком, без скрытого усиления всей школы.

## Каталог: 27 заклинаний

Ранги соответствуют общей системе. Пороги 0/25/50/75/100 относятся к перкам
мастерства, а не к новому жёсткому запрету изучения или применения заклинаний.
Каждое заклинание принадлежит одному семейству усиления. Названия ниже —
согласованные рабочие RU-названия. Мастерские строки — прежние кандидаты:
их состав и поведение требуют повторного обсуждения (OPEN). Record IDs и
EN-локализация остальных отложенных эффектов будут определены при реализации.

| Ранг | Заклинание | Поведение | Семейство |
|---|---|---|---|
| Новичок | Ночное зрение | Поддерживаемое улучшение зрения в темноте | Обман зрения |
| Новичок | Приглушение шагов | Поддерживаемое уменьшение шума движения | Обман слуха |
| Новичок | Успокаивающее касание | Временное прекращение нападения одной цели | Влияние на эмоции |
| Новичок | Пугающее касание | Отступление или бегство одной цели | Влияние на эмоции |
| Новичок | Воодушевление | Касание союзника: устойчивость к страху и продолжение боя | Влияние на эмоции |
| Ученик | Размытие | Поддерживаемое искажение образа, затрудняющее попадания оружием | Обман зрения |
| Ученик | Очарование | Временный бонус отношения живого NPC вне боя | Влияние на эмоции |
| Ученик | Слепота | 20%/40% weapon Avoidance и сокращение зрительной дистанции на20%/40% на20s | Обман зрения |
| Ученик | Шум | +50% времени новой подготовки на20s; Acoustic normal+100%/Empowered+200% при base100; оригинальный sample | Обман слуха |
| Ученик | Успокоение | Успокоение одной цели на расстоянии | Влияние на эмоции |
| Ученик | Страх | Страх одной цели на расстоянии | Влияние на эмоции |
| Ученик | Ярость | Одна цель нападает на окружающих | Искажение разума |
| Ученик | Усыпляющее касание | Магический сон одной цели вне боя; попадание будит | Искажение разума |
| Адепт | Невидимость | Поддерживаемое скрытие от зрения | Обман зрения |
| Адепт | Массовое успокоение | Успокоение целей в области | Влияние на эмоции |
| Адепт | Массовый страх | Страх целей в области | Влияние на эмоции |
| Адепт | Массовая ярость | Ярость целей в области | Искажение разума |
| Адепт | Сон | Сон одной цели на расстоянии | Искажение разума |
| Адепт | Фантомная боль | Временное снижение здоровья одной цели | Боль и страдание |
| Эксперт | Безмолвие | Временный запрет обычных заклинаний одной цели; scrolls/enchantments доступны | Обман слуха |
| Эксперт | Вуаль тишины | Поддерживаемое приглушение движений персонажа и ближайших союзников | Обман окружения |
| Эксперт | Массовый сон | Сон целей в области | Искажение разума |
| Эксперт | Кошмар | Настоящий урон спящей цели с сохранением её сна | Боль и страдание |
| Эксперт | Массовое воодушевление | Воодушевление союзников в области | Влияние на эмоции |
| Мастер | Покров теней | Поддерживаемая невидимость персонажа и ближайших союзников | Обман окружения |
| Мастер | Массовый кошмар | Кошмар для спящих целей в области | Разрушение сознания |
| Мастер | Фантомный убийца | Дорогая попытка убить спящую живую цель через собственную первоначальную проверку сопротивления | Разрушение сознания |


Теневые двойники и самостоятельные теневые существа отложены для следующего
расширения. Равное число заклинаний на каждом ранге и пять версий каждого
эффекта не требуются.

## Правила эффектов

- Шум замедляет новую подготовку Quick/Prepared/channel; коэффициент фиксируется
  при её начале. Не меняет active channel/release/recovery, scrolls/enchantments
  освобождены; MR разрешает величину один раз, duration20s фиксирована.
- Безмолвие запрещает новые обычные заклинания, подготовку и active channel;
  scrolls/enchantments и ранее наложенные timed/toggle-maintained buffs сохраняются.
  Сопротивление магии сокращает duration один раз, отдельного level ceiling нет.
- Очарование временно повышает отношение живого NPC вне боя; Combat или принятое
  враждебное попадание прекращают эффект. Собственный бонус не складывается с
  повторным Charm, не стирает изменения base disposition и не обходит социальные,
  квестовые, фракционные, ранговые или перковые требования.
- Успокоение снимается при причинении вреда цели. Отношение к персонажу и
  память о преступлении сохраняются.
- Сон можно наложить только на цель вне боя; это правило сохраняется для
  одиночного и массового Сна. Сон прерывается от враждебного попадания, кроме
  предназначенных для него кошмаров. Исключение реализовано для одиночного
  Кошмара через собственный источник урона; массовые кошмары отложены.
  Кошмар прекращается, если цель проснулась.
- Фантомная боль сама по себе не убивает и не складывается с повторными
  наложениями. После окончания возвращается временно снятая часть здоровья;
  настоящий урон сохраняется.
- Невидимость скрывает от обычного зрения, но сохраняет обнаружение по звуку,
  поиск по последнему известному или услышанному месту. Нападение или
  взаимодействие раскрывает персонажа.
- Приглушение шагов снижает шум движения, а не автоматически шум оружия или
  заклинаний. Для звука каста предназначен отдельный перк.
- Нарушение условий групповой маскировки одним участником снимает его
  собственный эффект.
- Предыдущее предложение (OPEN): после попытки Фантомного убийцы выжившая
  цель просыпается. Состав и поведение мастерских заклинаний требуют повторного
  обсуждения; ограничения целей и числовой баланс также OPEN.
- Размытие использует общий оружейный Avoidance и один roll с уклонением;
  формула и предел описаны в реализации выше, численный баланс остаётся TEST.

## Дерево: 14 перков

Центральный ствол: **Новичок (0) → Ученик (25) → Адепт (50) → Эксперт (75)
→ Мастер (100)**. Каждое мастерство уменьшает стоимость только своего ранга
на существующие 55% (множитель 0.45), без суммирования скидок разных рангов.

**Единого перка «Усиленная Иллюзия» нет.** Пользователь явно отклонил его:
усиление открывается отдельно для различных направлений, как в оригинальном
Requiem. Уточнённое дерево заменяет предыдущие предложения общего усиления,
единого «Обмана чувств», «Покрова иллюзий» и «Властителя кошмаров».

| Перк | Минимальный базовый навык | Требуемый перк / перки | Функция |
|---|---:|---|---|
| Обман слуха | 25 | Ученик | Усиление Приглушения шагов, длительности Безмолвия и величины замедления Шума |
| Обман зрения | 25 | Ученик | Усиление разрешённых заклинаний своего семейства и его развитие |
| Влияние на эмоции | 25 | Ученик | Усиление Очарования и одиночного/массового Успокоения, Страха, Воодушевления |
| Искажение разума | 50 | Влияние на эмоции | Усиление одиночной и массовой Ярости и Сна |
| Боль и страдание | 50 | Искажение разума | Усиление Фантомной боли и Кошмара |
| Обман окружения | 75 | Обман слуха **и** Обман зрения | Усиление Вуали тишины и Покрова теней |
| Разрушение сознания | 100 | Боль и страдание | Усиление разрешённых заклинаний своего семейства |
| Бесшумное колдовство | 50 | Обман слуха | Убирает шум каста только Иллюзии |
| Владыка разума | 75 | Искажение разума | Расширяет допустимые категории целей подходящих ментальных эффектов при сохранении сопротивления магии |

Итого: пять мастерств, семь семейных перков и два дополнительных перка.
При реализации все зависимости должны показываться соединительными линиями;
у Обмана окружения обязательны обе связи, от слуха и от зрения.

Семейный перк открывает Prepared Empowered только для разрешённых заклинаний
своего семейства и явно описанное развитие этого семейства от навыка. Quick
сохраняет обычную силу. Сон и Ярость относятся только к Искажению разума;
бонус Влияния на эмоции повторно к ним не применяется. Одиночный Кошмар
относится к Боли и страданию. Семейство Массового кошмара, как и его концепция,
требует повторного обсуждения (OPEN).
Предшественники открывают ветку, но не добавляют повторные слои силы.

Владыка разума может расширять общую допустимость ментальных целей, включая
подходящие эффекты против нежити и даэдра. Он не даёт второго усиления и не
обходит сопротивление магии. Точная таблица «эффект × категория» OPEN;
предыдущее предложение Фантомного убийцы ограничивалось спящей живой целью
и теперь требует повторного обсуждения (OPEN).

## Открытые вопросы и реализация

- Первоначальная формула сопротивления, семейные формулы силы и все новые
  стоимости, расходы поддержания, длительности, области и величины.
- Конкретные отличия усиленных вариантов каждого заклинания; ограничения
  усиления и совместимость будущих свитков с общей системой.
- Полная таблица категорий целей, поведение контроля при воздействии на
  игрока, определение союзников для групповой маскировки.
- Особые правила прекращения остальных поддерживаемых эффектов и групповой
  маскировки; базовый жизненный цикл реализован для Ночного зрения.
- Баланс Размытия и ограничение нативных on-strike эффектов; исключения и баланс Фантомного
  убийцы; безопасное применение и прекращение временного снижения здоровья.

При реализации расширять общий каталог, стоимость, каст, доставку, защиту
цели, шум и XP. Не создавать параллельные системы и не применять native
Reflect. Все новые настраиваемые числа должны находиться в центральном
balance config; поддерживать RU/EN. Свитки, если будут добавлены, используют
общие правила, включая виртуальный навык 25 и отсутствие усиления. Политика
сохранений остаётся прежней: текущее состояние сохранять, миграции старых
версий не добавлять. Переносимость тестового персонажа +50,000 сохраняется.

## Сверка с оригинальным Requiem

Источник сравнения — официальный Skyrim Requiem v6.0.2, commit
`b008a27aefb2b57ed4bd9738b6f91c17622f00c2`, без Magic Redone и других дополнений.

- [Официальная версия](https://github.com/ProbablyManuel/requiem/tree/v6.0.2).
- [SPEL/MGEF/PERK в официальном Requiem.esp](https://github.com/ProbablyManuel/requiem/blob/v6.0.2/Requiem.esp): отдельные Acoustic/Visual/Environmental Manipulation,
  Delusive/Otherwordly Phantasms, Pain and Agony, Obliterate the Mind и другие
  семейные перки открывают усиление соответствующих заклинаний.
- [Поддерживаемое переключение](https://github.com/ProbablyManuel/requiem/blob/v6.0.2/components/papyrus-scripts/src/magic/REQ_Magic_Toggle.psc).
- [Оригинальное сопротивление](https://github.com/ProbablyManuel/requiem/blob/v6.0.2/components/papyrus-scripts/src/magic/illusion/REQ_IllusionBreak.psc): многие эффекты
  повторно проверяют сопротивление. Наша согласованная одна проверка —
  намеренное отличие.

Наши 23 заклинания, 14 перков, пороги, связи и ограничения — дизайн Morrowind
Requiem. Их нельзя выдавать за точную копию оригинального каталога или формул.

Связанные правила: [Magic](MAGIC.md), [Stealth](STEALTH.md),
[Attributes](ATTRIBUTES.md), [Casting animations](CASTING_ANIMATIONS.md),
[Canonical decisions](../DECISIONS.md).
