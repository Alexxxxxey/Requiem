## Анимации еды, выпивки и духов

DECIDED / IMPLEMENTED. Персонаж игрока использует общий обработчик употребления зелий, выбор свободной руки и крепление предмета на кисти. В инвентаре Requiem и в «Избранном» (включая его горячие клавиши) первый запрос сразу занимает общий обработчик до конца жеста. Повторный выбор того же или другого расходника отбрасывается до списания и применения эффекта. Успешное нативное употребление подтверждает `onConsume`, а пробу алхимического ингредиента — `RequiemAlchemyIngredientTasted`. Состав и длительность эффектов определяют существующие системы еды, алкоголя и алхимии.

Масштаб предмета в руке равен базовому масштабу его мировой модели (1:1). Обработчик берёт путь из записи употреблённого предмета. Поворот и сдвиг задают хват. Для известных ванильных сосудов есть открытые варианты с исходными размерами корпуса и этикетки. При замене файла моделью другого мода отображается установленная мировая модель. У предметов с незнакомой геометрией используется общий хват.

| Предмет | Движение | Длительность |
| --- | --- | --- |
| Твёрдая и мягкая еда | Рука подводит сам предмет к губам. После укуса пальцы раскрываются. Все три записи ванильного хлеба используют ту же буханку, что и при выкладывании в мир. Малое и большое яйца квама сохраняют разницу в размере. | 1,90 с |
| Алхимический ингредиент | Кисть поднимает образец к губам, ненадолго задерживается и опускается пустой. | 1,76 с |
| Выпивка в бутылке | Два глотка непосредственно из бутылки напитка. | 2,76 с |
| Мёд нордов | Рука держит кружку Bloodmoon за ручку. Два глотка с наклоном вокруг ближнего края. | 2,76 с |
| Телваннийский мускус | Кисть поднимается перед плечом. Флакон дважды подводится сбоку к шее, второй раз чуть ниже. Обработчик останавливает звук питья. | 2,38 с |

TESTED вне игры. Сверены единичный масштаб креплений, исходная геометрия открытых бутылок, выбор моделей в Lua и прохождение кисти, предплечья и корпуса флакона мимо торса при нанесении духов. Для духов проверены обе руки на мужской и женской моделях Robert с шагом 1/60 с. UNTESTED в OpenMW после изменения. [Предпросмотр шести предметов](../assets/potion_drink/consumables.webp).

## Skooma remains separate — 2026-11-08

DECIDED / IMPLEMENTED; automated models TESTED / PASS; native gameplay UNTESTED.
Exact potion_skooma_01 now has5simulation minutes of fixed euphoria bonuses then
30 ordinary gameplay minutes of natural Magicka/Fatigue-regeneration lethargy.
Pauses freeze it; Wait/sleep count like normal effect timers. Its bottle has no
inventory effect overlays, like alcohol; the five euphoria bonuses appear
separately in HUD/Active Effects. There is
no alcohol-level, food-category or per-drink negative-attribute route. Existing
special potion-priority owns refresh/save and shared pure/resource owners apply
bonuses and penalties. [Full contract](ALCHEMY.md#skooma-euphoria-and-finite-withdrawal--2026-11-08).

# Food and Alcohol

Food и Alcohol являются отдельными gameplay systems.

Не смешивать их с обычной Alchemy.

Базовый основной food/drink pool строится прежде всего на:

- Morrowind;
- Tribunal;
- Bloodmoon.

OAAB / Tamriel Data использовать для этой системы только умеренно,
если конкретный item действительно нужен.

## Developer starter stock — 2026-10-17

IMPLEMENTED / helper model TESTED / in-game inventory UNTESTED. The existing
cumulative consumable helper grants3 of each of the9 alcohol.drinks IDs, plus
original-game special bottles/Telvanni Bug Musk. OAAB/TD items are excluded by
explicit central selection. Separate alcohol-only starter remains disabled;
no alcohol effects, level/severity, food routing or Skooma rules change.
[Selection/status](ALCHEMY.md#original-special-consumable-starter-kit--2026-10-17).

## Food — FINAL system rule

Food effects разделяются на эксклюзивные категории.

Одновременно может действовать только один источник каждой категории.

Если игрок ест новый предмет той же категории:

- предыдущий эффект этой категории полностью заменяется;
- duration запускается заново от нового food item.

Эффекты разных food categories могут действовать одновременно.

Это не обычный potion stacking.

## Food tooltip — IMPLEMENTED direction

Food должен показывать свои Requiem effects в обычном inventory tooltip.

Игрок не должен видеть бессмысленное "???" вместо известных
Requiem food effects.

## Known accepted food examples

Зафиксированные примеры текущего design:

Meat:
- +15 Carry Weight.

Некоторые food/resource categories используются для resource regeneration,
например отдельные категории для Magicka/Fatigue restoration.

Точные списки категорий и числовые значения брать из актуальной
food database / более специализированной документации.

Не придумывать новые food categories в этом файле.

## Alcohol — FINAL architecture

Alcohol механически отделён от Food.

Отрицательные последствия алкоголя зависят от общего:

Alcohol Level

а не от уникального набора отрицательных эффектов каждого напитка.

Обычный алкогольный напиток может иметь собственный положительный эффект,
вдохновлённый его vanilla identity.

Но обычные alcohol bonuses не должны напрямую менять базовые attributes
без отдельного специального решения.

## Alcohol severity — CURRENT ACCEPTED BALANCE

DECIDED / IMPLEMENTED / TESTED in OpenMW 0.51 on 2026-11-28.

Порог тяжёлого опьянения `T = 45 + базовая Выносливость`. Учитываются стартовая
характеристика и постоянные очки, вложенные при повышении уровня. Временные
магические эффекты, повреждение характеристики и текущий запас сил пороги не меняют.
При изменении базовой Выносливости стадия, штрафы и анимации пересчитываются
для оставшегося количества алкоголя.

| Стадия | Накоплено алкоголя | При Выносливости 30 |
| --- | --- | --- |
| Трезвость | Меньше 1 | Меньше 1 |
| Лёгкая | От 1 | От 1 |
| Средняя | От T/3 | От 25 |
| Сильная | От 2T/3 | От 50 |
| Тяжёлая | От T | От 75 |

Личный максимум равен `4T/3`. Обычные напитки добавляют фиксированную дозу.
Древний бренди Дагота заполняет личный максимум. Опьянение спадает на 0,10 единицы
в секунду симуляции при любой Выносливости. В сохранение записывается остаток
в единицах алкоголя. После загрузки стадия определяется по этому остатку.
Подсказка Выносливости в окне характеристик показывает личный порог тяжёлой стадии.
Окно активных эффектов Requiem показывает полный остаток времени. Запас
нативных таймеров рассчитан до 4000 секунд (максимальная доза при базовой
Выносливости 255). При превышении этого времени сторонним модом нативный
маркер возобновляется до полного протрезвления.

В OpenMW одна суджамма (60) дала сильную стадию при Выносливости 30 и среднюю
при 50. Временное усиление на 100 не изменило стадию. При базовых 100 две
суджаммы дали сильное опьянение, третья — тяжёлое. Бренди заполнил запас до
193⅓. После продвижения игрового времени на один и два часа осталось около
157 и 121 единицы соответственно. Через шесть часов эффект исчез.

## Sobering during Wait and Rest

IMPLEMENTED / TESTED in OpenMW 0.51. Alcohol Level decays during ordinary play
and during completed hours of waiting or sleeping. A pause or cancelled wait
consumes no extra time. At the configured time scale of 10, one skipped hour
counts as 360 effect seconds and removes 36 Alcohol Level. Each stage uses one
native countdown. The stage and its penalties clear together when sober.

In the original fixed-threshold test (equivalent to 30 base Endurance), one Sujamma gave
strong intoxication. After one hour of waiting, the level was 23.8 with one
light effect. After the second hour the level was zero and the effect list
contained no intoxication. A separate one-hour sleep also reached light.
The Lua regression covers saving between the time skip and the next update,
loading the remaining level, and drinking again immediately after a skip.

## Intoxication penalties in Active Effects — 2026-11-11

DECIDED / IMPLEMENTED. Each existing timed intoxication effect describes only
its own current stage, using balance.alcohol.stages when LOAD registers it.
Light: no penalties. Moderate: spell cost+3%,noise+5%,bow/crossbow sway0.15deg.
Strong: spell cost+7%,attack/block Stamina+5%,noise+15%,movement−2%,additional
Sprint−3%,sway0.30deg. Severe: spell cost+30%,attack/block Stamina+25%,noise+50%,
movement−10%,additional Sprint−15%,sway1.20deg. The movement/Sprint multipliers
compound; do not describe the extra Sprint penalty as the complete speed loss.
Only nonzero penalties appear. This describes authored stage bonuses rather
than claiming an unrelated skill/hit-chance or general Stamina drain penalty.

For the configured fall stage include actual Sprint check probability/window,
per-jump landing probability, recovery and minimum cooldown. Current values:
50%/0.25s moving Sprint,50% per confirmed jump landing,3.5s recovery and at least
5s between falls. Keep existing conditional eligibility and cooldown from the
runtime owner; descriptions do not execute gameplay or add another timer.
Existing timed effect records are refreshed too. Names, source labels, native
lifetimes and stage switching stay with their existing owners. Shared effect
formatting already appends record descriptions to Active Effects detail cards,
so no new pane/formatter or optional dependency is introduced. RU/EN included.

Five scoped models (actual LOAD→formatter→active rows, current fall owner,
effect formatting, Magic owner and native source identity) plus two Lua syntax
targets TESTED / PASS. Actual native typography/scrolling remains UNTESTED;
[acceptance](../KNOWN_ISSUES.md#intoxication-penalty-descriptions--2026-11-11).
No balance, registration or save-format/migration changes.

## Alcohol falls: sprint and jump only — 2026-11-11

DECIDED / IMPLEMENTED; actual alcohol owner, existing Jump/Slowfall, native
knockout and impact-state models TESTED / PASS. Native gameplay UNTESTED.
With the thresholds in use on that date, only the severe stage (75+) could cause intoxication falls. Idle, walking
and ordinary running never roll a fall, even with Run/Jump input held. Grounded
moving Sprint retains2.00/s risk,0.25s check windows,3.50s recovery and5.00s
cooldown. Replace obsolete fallRunChancePerSecond with fallJumpChance=0.50:
one50% check on landing after each executed native jump, including standing
jumps. This is a per-jump probability, not a rate per airborne second.

The existing alcohol owner observes the public SkillProgression
Acrobatics_Jump event without changing parameters or returning false. Its
registration follows leveling and jump_charge_player so the observer precedes
the retired Acrobatics XP veto in reverse handler order. No new jump controller,
XP grant, damage, Fatigue manipulation or knockdown transport. Confirmed jump
and observed-airborne flags wait for grounded landing, then consume one check;
ledge falls, levitation and blocked Jump input alone never qualify. Pause waits;
swimming, immobility, disabling alcohol or leaving the severe stage clears the
pending witness. A successful fall clears it and uses the existing
RequiemAlcoholFall/Combat animation and cooldown. Current saves preserve the
pending/airborne witness alongside alcohol level; load cannot invent a jump.
No old-save migration. RU/EN stage captions remain generic and applicable.

[Checks and native acceptance](../KNOWN_ISSUES.md#alcohol-falls-only-on-sprint-or-jump--2026-11-11).

## Deterministic severe intoxication falls — 2026-11-28

DECIDED / IMPLEMENTED; scoped Lua models TESTED / PASS. At the personal severe threshold or above,
every grounded moving Sprint check and every confirmed jump landing causes the
existing fall. Ordinary running remains safe. The fall lasts3.5 seconds and
cancels the current action through the existing fall owner. A new fall can only
occur after recovery and a new Sprint check or confirmed jump; there is no
probability roll or extra post-recovery cooldown. Swimming, immobility, pause,
unconfirmed jumps and airborne time retain their existing gates. Other stages
and penalties are unchanged. Native trigger coverage follows in the animation section.

## Player intoxication animations — 2026-11-28

DECIDED / IMPLEMENTED. Only the final intoxication stage changes third-person
animations. Leaving that stage releases the current clip even during a stride.

| Alcohol Level | On foot |
| --- | --- |
| Below the personal severe threshold | Usual standing, walking, running and turning animations, including prolonged idle. |
| At or above the personal severe threshold | Swaying idle, a first step into a forward walk, walk and run in all eight directions with weapons sheathed, and turns at rest or in motion. After 15 seconds standing with hands free, the stumble and hiccup variations alternate. Moving Sprint and landing from a confirmed jump trigger the 3.5-second fall and recovery. |

The captured gaits and idle variations come from Mixamo's Male Drunk Pack.
Kimodo supplies the 0.8-second idle-to-walk transition and the kneeling fall.
With weapons sheathed, OpenMW turns the body into a side step when turn-to-movement
is enabled. Forward and side travel then share the captured forward cycle, and
rear diagonals continue the backward cycle. When the engine selects a fixed-facing
strafe, dedicated left/right loops fit the captured hip sway to the skeleton's
lateral foot contacts. Walk and run have separate loops on each skeleton.
Sneaking, swimming and first-person movement retain their own animations.
A readied weapon or spell keeps the existing lower-body presentation for forward
and backward travel.
The fall runs through the existing exclusive combat queue. An actor whose
skeleton lacks its group uses the stock knockdown. Current saves record the
remaining recovery time and whether the held Sprint already caused a fall.

TESTED the stage change in OpenMW 0.51 with diagonal movement held continuously.
The usual walk played through light, moderate and strong intoxication. The
drunken walk in the original 75-point threshold test played at 75.03 and the usual walk had resumed at 74.97.

The clips were also tested in an isolated OpenMW 0.51 profile on a human and an Argonian.
Coverage includes drinking, both standing turns, moving turns, dagger stance,
a real Sprint fall, a confirmed jump landing, and returning to a held
movement input. The scope and remaining checks are in the playback receipt.
[Native playback](../assets/intoxication_motion_trial_20261128/native_playback.json) ·
[Motion sources and offline previews](../assets/intoxication_motion_trial_20261128/README.md).

### Argonian and Khajiit arms

The beast retarget previously added the bent arms of its reference idle to
each captured gesture. This drew the elbows into the torso and sent the wrists
across the body. Both rigs share the clavicle-to-finger joint axes and segment
lengths. The beast bank now plays the finished arm tracks relative to its own
animated neck, including the correct handedness of mirrored turns.

TESTED in OpenMW 0.51. Matched Argonian and Khajiit pairs showed the original
and corrected poses at the same phase of idle, forward walk and forward run.
The exported-bank regression checks both elbows, wrists and fingers at 17
phases in each of the 19 main groups and four strafes.
[Standing comparison, before and after within each pair](../assets/intoxication_motion_trial_20261128/beast-arms.webp).

## Skooma / drugs

Skooma и аналогичные drugs не являются обычной Food/Alcohol системой.

Не маршрутизировать их автоматически как обычный алкоголь.

## Status

Основной food/alcohol branch ранее был признан закрытым для текущего прохода.

Не начинать его крупную переработку без отдельного нового решения.
