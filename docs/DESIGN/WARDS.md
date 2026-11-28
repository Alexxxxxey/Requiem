# Mysticism: обереги

## Own spell gestures — 2026-11-04

DECIDED / IMPLEMENTED. Isolated OpenMW ordinary/empowered Ward activation,
sustain and release without OSSC TESTED; FP/TP palm poses inspected. The full
race/equipment/Mirror visual matrix remains UNTESTED.
Ordinary spell Ward I/II and Shalidor's Mirror extend a free left hand
with the palm facing forward and fingers spread throughout the held channel.
Empowered spell versions use both hands in the same open-palm pose.
The common casting hand selector chooses the right hand when the left is
occupied and adapts its gesture to a held weapon. Only empowered casting uses
both hands. Empowered casting already requires both hands free, so its two
open palms use those free hands.
Source-specific Guard and staff animation owners define equipment presentation.
[Casting gesture and hand-availability contract](CASTING_ANIMATIONS.md#own-ward-and-mirror-gestures--2026-11-04).

## Optional HUD power arc — 2026-11-03

DECIDED / IMPLEMENTED. Requiem HUD presents the shared power snapshot as a thin
curved meter. The 2026-11-06 user request removes current / maximum digits from
its center; charge remains visible through the arc fill. The same renderer covers Ward I/II,
Shalidor's Mirror, staff powers and enchanted blocking equipment. Styling
follows the optional HUD setting. The existing global power and source owners
remain authoritative. [Presentation and verification](UI.md#center-hud-presentation--2026-11-03).

## Museum Spell Breaker uses existing blocking Mirror — 2026-10-25

DECIDED / IMPLEMENTED; native gameplay UNTESTED. Explicit museum source
`spell_breaker_unique_x` joins canonical Spell Breaker through central recordIds,
same private CE ENCH, one blocking provider and fixed200WP/200WP per second.
Shared local/GLOBAL source checks retain actual object/slot and registered
Smithing origins; a borrowed private ENCH never grants the power. Ordinary
physical Guard, actor eligibility, spell/staff priority, one pool and existing
source-loss/current-load cleanup stay. No native Reflect, separate resolver,
charge/Magicka/XP or external edit. [Item parity](ITEMS.md#museum-shield-parity--2026-10-25),
[native acceptance](../KNOWN_ISSUES.md#museum-shield-parity--native-validation-2026-10-25).

## Actor-owned Wards and Mirror — 2026-10-24

DECIDED / IMPLEMENTED; native gameplay UNTESTED. User requires mechanical parity
for Player, NPC and humanoid creatures; tactical AI/automatic spell choice is
deferred. Native `CreatureRecord.isBiped` determines creature eligibility, not
the Daedra/Undead/Humanoid category or a list of IDs. Ordinary animals do not
acquire Ward activation. The shared `ward_actor_rules` helper owns this test.

One existing `reflect_channel_player` implementation now serves all three actor
contexts. The same public `RequiemReflectChannel.setExternalActive` start/stop
API activates ordinary Ward I/II/Mirror after the caller's preparation. Player
input/camera/UI stays Player-only; nonplayers run their mechanics on simulation
update and use actor position/rotation and the existing native spellcast pose.
Only the player registers the render-frame callback. Actor startup TESTED in
OpenMW 0.51 with a Dremora and without the unsupported-handler error.
Missing/skipped/lost poses fail closed; inactivity, load, death, incapacity,
Silence, resource/source loss and disable clean up the owned state. Spell Ward
lowers physical Guard and prevents overlapping raises; equipped blocking powers
keep their ordinary Guard. No tactical decisions were added.

GLOBAL instantiates the same existing resolver per actual defender: independent
WP, recharge delay, break lockout, refunds, hit dedup, VFX and SFP veto tokens.
One global target filter routes by victim. Supported SFP, owned elemental/Sun,
mental and targeted projectile defense checks work in either direction between
actors, preserving each effect's existing victim eligibility. Direct victim-local
elemental/Sun hits also ask the same owner for eligible NPC/creatures; synthetic
GLOBAL requests alone are not sufficient validation of that real entry path.
Returned SFP IDs use a bounded shared history to prevent reflection loops across
defenders/duplicate callbacks. Returned SFP copies remain blockable by another
Ward, with no second reflection. GLOBAL also rejects queued active heartbeats
during that actor's break lockout. Inactive owners retire after outstanding work
and lockout finish; no whole-world scan or second NPC defense pipeline.
Recent hit dedup must survive owner retirement, so a delayed copy of a blocked
hit cannot become an unprotected hit after that actor lowers its Ward.

Existing balance/payment rules remain: NPC Mysticism uses its real modified
skill; biped creatures use native `magicSkill`; shared ActorPerks, common costs,
Improved Wards snapshot/refund and Combat physical DR apply to each victim.
Humanoid creatures gain the existing flat runtime perk set/current-save contract,
without newly assigned perks. Paid Hasedoki/Chrysamere/Bitter Mercy use the shared
staff owner's explicit `startWard`/`stopWard` API, exact equipped source and
GLOBAL charge journal. No free artifact activation or Magicka substitute.
Warlock's Ring/future shields use the same actual Guard/equipment checks.

No native Reflect, external edit, new AI, native-engine projectile interception,
other spell executor or old-save migration. Central presentation fallback is
`reflectChannel.actorOriginHeight=105`; incoming/returned SFP history limits256.
Recent owned-hit history retains its existing configured256 limit. Existing
WP/upkeep/DR/charge values are unchanged. All active casts/pools reset on current
load; perk overrides retain their existing current-save serialization.
This section supersedes historical statements below that NPC-owned Ward/Mirror
is absent. The separate native-engine projectile gap remains open.
[Validation](../KNOWN_ISSUES.md#actor-owned-wards--native-validation-2026-10-24).

Focused actual anatomy/perk/physical-DR/local-owner/paid-owner/GLOBAL/victim
receiver models and shared Player/mental/projectile/charge regressions PASS,
with mocked engine services. Native multi-actor animations, VFX, current-load
ordering and gameplay remain UNTESTED; passing Lua models do not close them.

## Equipped blocking reflection — 2026-10-24

DECIDED / IMPLEMENTED; native gameplay UNTESTED. Warlock's Ring starts the
existing PLAYER Ward/Mirror provider only after ordinary Requiem Guard reaches
READY, while its actual guard request/tool remains valid. Lowering block,
equipment/source loss, menu, death, inactivity or current-load reset ends it.
Ordinary physical Guard retains its input, pose, Fatigue and hit rules; this
provider adds no physical DR, forced casting animation or magical-break stagger.

Central `blockingWards.profiles.warlockBlock` gives fixed100WP/100WP per second,
starting at0; shared recharge delay0.75s/break lockout1.25s remain. No Magicka,
item charge, school scaling/perks/refund/XP or empowerment. Explicit spell/staff
providers take priority; one existing WP pool is used, never summed. GLOBAL
authenticates the equipped object/slot/private ConstantEffect ENCH independently
and recomputes its fixed snapshot before incoming-hit consumption.

The shared source helper supports ring, shield and reviewed gauntlet profiles.
The second gauntlet batch adds both Wraithguard quest variants at fixed100WP/
100WP per second, with no extra physical DR or payment. Each authenticates its
own right/left native gauntlet type and actual equipped hand slot, preserving
quest scripts. Registered temper origins follow the existing armor policy.
Their private constant payload has no native Reflect; the Guard-triggered power
uses the same pool and fixed snapshot as other equipped providers.
[Gauntlet contract](ITEMS.md#second-ten-armored-hand-items--2026-10-25).
The second shield
batch configures Spellbreaker at fixed200WP/200WP per second with zero extra
physical DR/payment; its actual shield must supply Guard. One pool is chosen,
never added to Warlock's100. Registered Smithing variants retain their exact
source through the existing upgrade-origin ledger; borrowed private ENCHs fail.
The final batch adds scripted Darksun's fixed100/100 through the same exact
shield source and one pool, with no native Reflect or extra physical DR. Its
original vampire curse remains independent. [Current shield contract](ITEMS.md#final-three-worn-shields-official-enchanted-scope-complete--2026-10-25).
No new binding, separate defense resolver or third-party edit. Existing supported projectile return/no-repeat,
weapon-contact bypass and native-vanilla limitations remain. NPC ownership was
subsequently implemented by the actor-owned extension above.
Focused actual Guard/source/PLAYER/GLOBAL/four-projectile/UI models, shared
Chrysamere/Hasedoki/Wards/prepared-animation/tooltip regressions and syntax PASS.
These use mocked engine services and do not establish native gameplay acceptance.
[Item](ITEMS.md#warlocks-ring--2026-10-24),
[native checks](../KNOWN_ISSUES.md#warlocks-ring--native-validation-2026-10-24).

## Bitter Mercy held reflection — 2026-10-18

IMPLEMENTED / scoped actual paid-provider/payment/projectile models TESTED /
native gameplay UNTESTED. `staffTest.bitterMercy` joins the existing equipped
staff Ward provider path with fixed100WP/100WP per second and0 physical DR,
matching Chrysamere's reflection power. One authenticated held source consumes
confirmed3-charge/0.1s credit from the same1500 pool as its10-charge Shock30
contacts. It receives no healing, passive resistance, spell skill/perk scaling,
Magicka cost/refund or school XP. No native Reflect or second controller.

The same input/animation owner, WP recharge/break, supported projectile return,
release/menu/unequip/empty/inactivity and current-load reset rules apply. Hybrid
cancellation restores only the unused channel packet, preserving intervening
contact spending. Unsupported native projectile and NPC-owned reflection gaps
are inherited, not addressed by this item. [Item contract](ITEMS.md#second-ten-reviewed-unique-melee-weapons--2026-10-18).

## Chrysamere held reflection — 2026-10-17

IMPLEMENTED / actual PLAYER/GLOBAL/projectile models TESTED / basic Chrysamere
held-channel gameplay TESTED by user confirmation2026-10-17 ("вроде ок"). This
does not establish every projectile/empty/break/current-load edge case or UI.
User correction replaces the timed implementation with the existing paid held
staff channel, alongside Hasedoki. Chrysamere has100WP/100WP/s and returns
successful full blocks through the
same SFP/elemental/mental/targeted return paths, with no native Reflect or extra
hit resolver. Reflection capability belongs to the profile; returned elemental
hits cannot be reflected a second time. Held sources keep their previous rules.

There is one WP pool and one authenticated held source, using the existing
RequiemStaffCasting prepaid-time API. The staff owns its animation/control
lease and actual GLOBAL charge payment. PLAYER consumes confirmed paid time
before restoring5HP/s through the existing healing helper; no MP/XP/perk/refund
or physical DR is added. Release/source loss/unequip/menu/payment failure/break
ends both active effects. Passive25% Fire Resistance remains equipment-bound.

The former timed descriptor, marker/lifetime, source-priority fallback and timed
WP/save layer are removed. Current load uses the existing channel reset and
pending staff payment/cancellation rules, with no auto-resume/heal/charge refill.
This extends the existing owners;
no second shield, periodic world scan, new registration or dependency edit.
[Item/config](ITEMS.md#chrysamere--2026-10-17),
[pending checks](../KNOWN_ISSUES.md#chrysamere--2026-10-17). Existing unsupported
native-vanilla projectile and NPC-owned reflection limitations remain.

## 2026-10-17 — Targeted utility projectile interception

**2026-11-03 extension.** Light on Target sends one targeted check when its
lamp physically hits a live actor. Its fixed Light magnitude (30) supplies
Ward Power. Block extinguishes the lamp. A broken Ward allows tracking.
Mirror returns a real flying lamp from the defender with the original
duration and no additional cast charge or XP. A return may be blocked once
more and cannot reflect again. Scenery contacts place a light directly.
See [the spell](MAGIC.md#light-on-target).

DECIDED / IMPLEMENTED / focused actual Ward/flight/native consumers TESTED /
native gameplay UNTESTED. The existing reflect_channel_global owner now handles
RequiemTargetedProjectileWardCheck for Burden and Banish/Command Daedra. Actual
payload waits for its single authoritative result; the inert SFP carrier is
excluded from generic SFP Ward consumption just like typed mental carriers.
Native source effect0 contributes30WP; Burden explicitly contributes selected
40/60WP since its inert custom marker baseCost0 must not produce free blocking.
Existing pool, full-block/break/refund/recharge and provider snapshots are reused.

Block ends original cast without native effect. Break passes the full payload.
Mirror launches an actual outward return via existing projectile_delivery, not
an immediate native spell on the original caster. Return collision applies once
with reflector as actual caster, original potency/Stability and reflected=true;
it cannot earn cast XP, charge/refund another payment or reflect again. Another
Ward may block a returned copy. Native Reflect is bypassed after the owned check;
resistance/absorption remain a single native application. Invalid identity,
duplicate responses/collisions, pause, expiry and current-load ownership are
covered by focused models. No foreign dependency, native Reflect source or second
Ward pool is introduced. Existing native-vanilla/NPC-provider limits and separate
Touch/Cloak scope remain; weapon-contact bypass remains unchanged.
[Catalog/aim](MAGIC.md#2026-10-17--projectile-defense-and-flight-audit).

## 2026-10-16 — Weapon contact enchantments

DECIDED / IMPLEMENTED / focused automated models TESTED / gameplay UNTESTED.
User defines magical interception as applying only to incoming magical
projectiles; Mirror redirects such a projectile. Weapon on-hit enchantments
therefore pass Wards/Mirror without WP consumption, break, refund or reflection.
This includes native/player-created CastOnStrike melee, all ordinary enchanted
bows, private Goldbrand/Eltonbrand/Razor contacts and Auriel's contact explosion.
The earlier Goldbrand/Eltonbrand/bow assumption of Ward interception is superseded.

Requiem uses its existing owners: generic native bow delivery does not consult
Ward, SFP native CastOnStrike events pass early, private melee hit definitions
skip the owned Ward request, and the Auriel emitter carries weapon origin.
Private Razor profile flags alone authorize bypass of MR/absorption; an ordinary
hit cannot obtain that exception from caller-supplied flags. Real spell
projectiles retain WP/Mirror interception. Ordinary contact magic still uses
resistance/weakness and absorption. Ward physical DR is separate and unchanged.

This implementation closes weapon-contact routes. Other non-projectile spell
routes (Touch/Cloak/mental) were not changed or comprehensively audited here;
the design rule above must guide a separate review. Existing native-projectile,
SFP actor-pierce and NPC Ward limitations below remain. Native Reflect remains
forbidden and external dependencies stay read-only.
[Item behavior](ITEMS.md#all-weapon-on-hit-powers-bypass-wardmirror--2026-10-16).

## 2026-10-13 — Оберег посоха Хаседоки

DECIDED / IMPLEMENTED / focused models TESTED / gameplay UNTESTED.
По указанию пользователя оригинальный Хаседоки создаёт очень сильный
удерживаемый оберег без отражения. Добавлен профиль `hasedoki` в существующий
`ward_profiles` / `reflect_channel` owner:400WP,400WP/s и80% physical DR
(TEST / NOT FINAL, `balance.staffTest.hasedoki.ward`). Сохраняются общий старт
с0WP, пауза восстановления0.75s, правила полного блока/пробития, stagger/lockout,
HUD/VFX. Нет второго щита, нативного Reflect или параллельного hit pipeline.

Этот профиль доступен только через подтверждённый staff source: расходует
30заряда/с, не Magicka; сила фиксирована без empowerment, Improved Wards/refund
и школьного XP. Обычные три заклинания сохраняют свои значения и правила.
Staff owner сохраняет анимацию/контроль оружия; один предоплаченный интервал
покрывает задержку GLOBAL-оплаты. Нет оплаченного времени — защита прекращается.
Release, потеря источника, меню, break и текущий reset снимают защиту.
Полная спецификация и проверки: [Items](ITEMS.md#staff-of-hasedoki--2026-10-13).

## 2026-10-03 — отказ от native Reflect — DECIDED / IMPLEMENTED / gameplay UNTESTED

Mirror больше не создаёт скрытую Ability `requiem_reflect_channel_guard` с нативным `reflect=100`, а LOAD content не регистрирует её. Player-local lifecycle удаляет такую Ability при init/load/start/stop текущего скрипта и никогда не добавляет её обратно. Global native reflection probe и projectile observer удалены. SFP cancel/veto/return и Requiem-owned Icewind Ward check остаются владельцами отражения. В прототипе Icewind нативная величина `reflect` цели не читается как шанс отражения: только Requiem Mirror может вернуть удар.

`attribute_effects.lua` на PLAYER/NPC/CREATURE также сводит эффективный native Reflect от vanilla/third-party источников к нулю отслеживаемой локальной коррекцией (интервал update 0.1s); исходные records не переписываются. Это следует проверить в игре, включая момент сразу после получения эффекта, до первого update. `KNOWN ISSUE`: обычные engine/vanilla magic projectiles пока не получают Requiem Mirror reflection в OpenMW 0.51: доступный в этой версии путь не предоставляет отменяемый hit callback. Не применять native Reflect guard даже для временного теста. NPC-owned Mirror provider пока не реализован; до него Requiem не должен давать NPC нативное отражение. Сохранение текущего channel owner/Power/cleanup остаётся прежним. См. `docs/DECISIONS.md`.

## 2026-10-03 — Requiem-owned Icewind prototype hook — IMPLEMENTED / gameplay UNTESTED

The disabled Icewind owned-hit probe asks the existing `reflect_channel_global.lua` Ward state to decide a player-target hit before the Requiem elemental resolver rolls Reflect/Absorption. It reuses `consumeWardPowerForSpell` and normal/empowered Icewind record magnitude for WP cost; a successful Ward block stops both Health and Fatigue, Mirror returns one unreflectable actor event, and break forwards the hit. Hit-ID deduplication prevents multiple WP charges. This has model coverage in `tools/test_wards.lua`; no NPC Icewind emitter exists for an in-game incoming test, and the separate production SFP actor-pierce Ward gap is not fixed by this probe. Gameplay remains UNTESTED.

2026-09-28 — DECIDED / IMPLEMENTED; игровые проверки UNTESTED. Численный баланс TEST / NOT FINAL.

| Заклинание | Ранг | WP | Physical DR | Empowered WP без перка | Empowered DR | Base upkeep |
|---|---|---:|---:|---:|---:|---:|
| Оберег I / Ward I | Novice | 20 | 50% | 30 | 65% | 12/s |
| Оберег II / Ward II | Adept | 60 | 65% | 90 | 80% | 20/s |
| Зеркало Шалидора / Shalidor's Mirror | Master | 200 | 75% | 300 | 80% | 8/s |

Все три — Mysticism, существующий reflect_channel provider. Ward II использует общий Ward effect, protection, break, HUD и VFX. Нет нового щита/новой системы отражения. Base upkeep I/Mirror сохранён; II=20/s выбран для первого теста. Все числа — reflectChannel в balance_config.lua. Ward II включён в общую стартовую библиотеку (71 заклинание); другие тестовые наборы не менялись.

## Сила и отражение

Сохраняется canonical ward_power.sourcePower: сумма средних базовых magnitude подходящих non-Self effects (MagicEffect.baseCost>0), с фильтром SFP forcedEffects; существующий fallback для transient SFP sources сохранён. Это не nominal Magicka cost и не новая формула refund.

По указанию пользователя (2026-09-28, после первой реализации) восстановлена прежняя модель: START с0WP, зарядка и регенерация во время поддержания. Скорости I/II/Mirror=20/60/200WP/s; после успешного попадания пауза0.75s, затем восстановление. Время сверх паузы учитывается в том же dt, независимо от FPS. Бонусы maxWP не увеличивают абсолютную скорость зарядки. incomingPower <= currentWP: вычесть incomingPower, полностью BLOCK. Иначе BREAK без refund; оставшаяся сила не превращает это в частичный успешный блок. Физический урон WP не расходует.

Только Mirror после успешного блока отражает целую атаку: BLOCK + REFLECT. Ни перк, ни empowerment не изменяют процент/вероятность отражения. SFP cancel/veto/dedup/reflected-copy сохранены; прежний native reflection path удалён решением 2026-10-03 выше. Ward I/II наружную отражённую атаку не создают. Break по-прежнему останавливает channel, включает sound/stagger/lockout и очищает защиту/VFX/HUD.

## Усиленные обереги / Improved Wards

Требование: базовый Mysticism50, «Новичок мистицизма» и perk point. Parent и requirement graph показывают соединительную линию с Novice.

На START берётся effective NPC.stats.skills.mysticism.modified (base только если modified отсутствует), активность перка и canonical empowered state. ward_profiles.snapshot фиксирует их вместе с WP/refund/upkeep/DR до следующего channel. Изменение навыка или перка в середине не пополняет защиту.

`t=clamp((skill-50)/50,0,1)`

С перком: `powerBonus=.15+.20*t`, `refundFraction=.10+.15*t`, `upkeepReduction=.05+.10*t`; без перка все три равны нулю.

`maxWP=baseWP*(1+powerBonus)*(empowered ? 1.5 : 1)`

`upkeep=baseUpkeep*(1-upkeepReduction)*(empowered ? 1.5 : 1)`

Фактический расход `upkeep*dt` списывает единственный существующий player ward owner. 2026-09-30: по новому указанию пользователя результат дополнительно проходит canonical getChannelCost (Intelligence, matching mastery, explicit gear/potion/perk reductions и остальные общие модификаторы). Общие модификаторы пересчитываются каждый tick и в preview; ward-specific bonus/mode остаются snapshot. Upfront cost не добавлен. При невозможности оплатить следующий tick current Magicka обнуляется и вызывается no-magicka cleanup.

`refund=actuallySpentWP*refundFraction`, только successful full magical block, с ограничением base+modifier MaxMagicka. Empowered не умножает refundFraction. Break и физические удары не возвращают Magicka.

При skill50/75/100 обычный WP I=23/25/27, II=69/75/81, Mirror=230/250/270. При100 empowered=40.5/121.5/405; refund25%; upkeep I=15.3, II=25.5, Mirror=10.2/s. Внутренние значения float.

## Input, animation, physical protection, UI

Quick channel — normal. Стандартный Ready channel использует существующий empoweredForReady с перком «Усиленный мистицизм»; без него normal. Отдельного таймера выбора empowerment нет. После ненулевой подготовки channel начинает действовать до release. Профили всех трёх разрешают empowerment; прочие concentration spells сохраняют свои ограничения.

Empowered preparation использует native two-handed prepared timeline. На READY provider принимает тот же замороженный hold (channelEmpowered), не запускает вторую анимацию или native spell. Завершение возобновляет существующий timeline. Ошибка принятия анимации не оставляет активную защиту. Сохраняются единый owner и Attack Block.

Physical DR возвращается в существующий отдельный multiplicative combat layer, не Armor Rating; profile values capped80%. Improved Wards DR не увеличивает.

MWE/RU/EN показывают школу, ранг, concentration, реальные normal/empowered WP/DR/upkeep и refund. HUD использует текущий start snapshot. Список механик не заменяется простым «Reflect100%».

## Проверки и ограничения

Автоматические Lua model/actual-function проверки PASS: tools/test_wards.lua (все профили, skill clamps/50/75/100, empty start/charge/regen/delay, remaining WP/break/restart, refund40→10, MaxMagicka cap, no break refund, upkeep30/60/144FPS, zero Magicka, canonical Ready perk gate/Quick normal; реальная SFP dispatch-функция: cancel/veto/dedup, отражение только Mirror, отсутствие reflection на break); test_mysticism_perks.lua; test_prepared_animation.lua; test_spell_presentation.lua (71 RU/EN); test_levitation.lua (общие channel routes). Синтаксис357Lua и git diff --check PASS.

Это не игровой TESTED. В OpenMW вручную проверить все три normal/empowered: подготовка/hold/release, first/third person, HUD405, последовательность Mirror80/80/80, отражённый projectile попадает в caster ровно один раз, отсутствие incoming damage при успешном блоке, damage при break, SFP/native варианты, VFX/звук/stagger/lockout, нулевая Magicka, физический multiplicative DR и запрет атаки. Проверить дерево/tooltip/выдачу WardII. Старые подтверждения Mirror относятся к предыдущей версии и не заменяют этот regression pass.

Новых assets, WardIII, Reflect chance, absorption, NPC AI, potions/scrolls или миграций старых сохранений нет. Сохранение/загрузка текущего runtime следует прежнему reset/cleanup path.

## Текущий стартовый противник

IMPLEMENTED / gameplay UNTESTED: alteration_test_starter_global создаёт временную копию dremora перед игроком (850units) после chargen и выхода из paused меню, затем через1s запускает native Combat против игрока. Оружие удаляется, список заклинаний заменяется единственным существующим test bolt (5fire+10fatigue, canonical incomingPower15), HP500/Magicka1000. Используется обычный creature casting AI, не timer выстрелов. Вплотную AI может атаковать без оружия: для проверки снарядов держать дистанцию. Оригинальные мировые актёры не меняются; копия сохраняется вместе со ссылкой в starter onSave/onLoad, повторный запуск не создаёт дубликат. Настройки reflectChannel.enemyTest; старые NPC/Fargoth/Conjuration fixtures выключены. Test spawn/Combat mock PASS; фактические выстрелы/выбор позиции проверить в игре.

2026-09-28: исправлен подтверждённый логом SPAWN FAILED: отсутствующий actor:setSaveState. Этот вызов удалён, добавлено обычное сохранение ссылки на тестового актёра. Mock теперь не предоставляет несуществующий метод; проверены paused start и отсутствие дубля после load. Игровая проверка исправления UNTESTED.

2026-09-28 — аудит игрового лога: normal WardI блокирует15WP (20→5), Mirror запускает reflected projectile (200→185). После покупки Improved Wards обнаружена ошибка global stat write при refund; перенесён в player event RequiemWardMagickaRefund, cap применяется локально. Настройка stats тестового дреморы также перенесена в attached local ward_test_actor.lua. Исправления IMPLEMENTED / gameplay UNTESTED. KNOWN ISSUE: старый native health rollback пишет чужой stat из global, в логе restored=false (0.10–0.19HP); не утверждать идеальное отсутствие паразитного native damage.

2026-09-30: стартовый враг отключён (reflectChannel.enemyTest.enabled=false). Уже существующие актёры в сохранении этим переключателем не удаляются.

## 2026-10-01 — Piercing stream interception audit — KNOWN ISSUE / gameplay UNTESTED

Installed SFP sends `MagExp_OnProjectilePierce` for each actor passed by a piercing stream, without an actor-level `MagExp_ProjectileCollision` event. The current Requiem Ward/Mirror global handler listens to `MagExp_ProjectileCollision` and `MagExp_OnMagicHit`, not `MagExp_OnProjectilePierce`, and only those handled events arm its SFP target-filter veto token. Source tracing therefore finds no **SFP-specific Ward/Mirror interception** for ordinary actor pierces by Icewind/Lightning Sparks/Firesparks. This needs an in-game check and a separate Requiem-side correction; do not infer that the existing target filter successfully blocked a pierce. No Ward behavior was changed by the lifecycle audit.
