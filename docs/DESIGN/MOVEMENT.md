# Movement and Armor Weight

During a player jump, the physical attack button becomes available again
after landing and releasing any press held in the air.
[Airborne weapon input](COMBAT.md#airborne-weapon-input-and-alternating-one-hand-chops--2026-11-29).

## Стойка при низком запасе сил

IMPLEMENTED · 2026-12-06. Когда запас сил ниже 10% текущего максимума, персонаж в третьем лице на земле с убранным оружием за секунду сгибает колени, отводит таз назад и опирается ладонями на бёдра чуть выше коленей. Вдох длится 0,9 с, выдох — 1,5 с. На первом шаге руки и ноги освобождаются, наклон и дыхание на ходу задаёт корпус. Ранение и нехватка магии сохраняют старшинство. Порог задаётся в `movement.resourceGestures.fatigueFraction`.

На трёх скелетах бедренные кости отходят от `Bip01 Spine`. Сначала наклоняется таз, затем рассчитывается сгиб коленей с закреплёнными лодыжками и ориентацией подошв, в конце подгоняются кисти. TESTED офлайн на экспортированных KF: положение и ориентация обеих стоп от входа до выхода, удержание кистей и движение плеч на дыхании. На мужской и женской моделях Robert проверен зазор между кожей кистей и бёдер на всём удержании. UNTESTED в игровом окне после исправления. [Стойка спереди и сбоку](../assets/low_fatigue_20261206/braced.webp).

## Поза при критическом здоровье

DECIDED / IMPLEMENTED · 2026-12-06. Когда у персонажа меньше 10% от текущего максимума здоровья и стойка `Nothing`, он сгибается и прижимает левую ладонь к животу. Ладонь остаётся на животе весь дыхательный цикл. При восстановлении до 10% во время удержания персонаж заканчивает текущий выдох и плавно выпрямляется. Если лечение пришлось на подъём руки, она сразу меняет направление. Поза доступна в третьем лице у игрока и NPC на земле во время обычной стойки, поворота, шага и бега. При развороте на месте в обе стороны клип ранения продолжает вести левую руку, корпус и голову с текущей фазы дыхания. Таз, ноги и свободная правая рука выполняют разворот. Боевые и магические стойки прерывают жест. Если оба ресурса критически низкие, общий контроллер завершает жест у виска и показывает ранение. После лечения при всё ещё низкой магии возвращается рука у виска. После загрузки позу определяют текущие ресурсы.

Исходная поза взята из четырёхсекундного дубля Kimodo-SOMA-RP-v1.2 (seed 42). Левый локоть задаёт направление предплечья к противоположному бедру. Разворот ладони распределён через предплечье, кисть продолжает его линию. За 1,1 с вдоха грудная клетка раскрывается и плечи поднимаются, за 1,7 с выдоха корпус снова сгибается. В конце выдоха направление от таза к основанию шеи на человеческом скелете наклонено примерно на 16° вперёд. Для жеста у виска это около 3°. Порог здоровья задаётся в `movement.resourceGestures.healthFraction`.

TESTED офлайн. Проверены три KF, опора стоп, удержание, обратный переход, контакт кисти с животом на мужской и женской моделях Robert. Проверки Lua покрывают порог с модификатором максимума, приоритет ранения и восстановление после прерываний. Для разворотов на 180° влево и вправо проверено совмещение KF на женском скелете. Lua-тест покрывает начало ранения во время поворота и непрерывность при смене направления. Старая поза видна на игровом снимке. UNTESTED в OpenMW для обновлённого запястья и дыхания. [Анимация на Robert](../assets/low_health_20261206/abdomen-hold.webp).

## Жест при нехватке магии

DECIDED / IMPLEMENTED · 2026-12-06. Когда у персонажа меньше 10% от текущего максимума магии и стойка `Nothing`, он слегка наклоняет корпус, опускает голову и касается правого виска. При восстановлении до 10% персонаж начинает опускать руку. Максимум учитывает модификатор. Пятсекундный клип Kimodo `requiemlowmagicka` применяется у игрока в третьем лице и у NPC с подходящим скелетом. Он занимает корпус и правую руку поверх обычной стойки, шага, бега или поворота. Ноги и левая рука продолжают текущее движение.

Правая рука один раз поднимается к виску за две секунды и остаётся у головы всё время, пока магия ниже порога. Метки цикла ограничивают только удержание. После восстановления магии рука плавно опускается. Если магия пересекает порог во время подъёма или опускания, движение меняет направление из текущей позы. Оружейная и магическая стойки сразу прерывают жест. После загрузки показ определяется текущими магией и стойкой. Порог задаётся в `movement.resourceGestures.magickaFraction`.

TESTED офлайн. Для всех трёх KF проверены опора и положение пальцев у виска на всём участке удержания. Lua-тест проверяет удержание дольше полного клипа, начало опускания ровно на пороге, смену направления в обе стороны и приоритет боевой стойки. UNTESTED в игровом окне. [Анимация на Robert](../assets/low_magicka_20261206/temple-touch.webp) · [Исходный дубль Kimodo](../assets/low_magicka_20261206/kimodo.bvh).

## Стойка на месте с кулаками

IMPLEMENTED, 2026-12-06. Стойка с пустыми руками использует опору, поворот
корпуса, дыхание и левую руку из одноручной стойки без щита. Правый локоть
ближе к боку и согнут примерно на 36°, кисть немного впереди бедра. Обе кисти
сжаты в кулак. Цикл длится 2,67 с. Блок стоя поднимает руки из этой позы и
возвращает их обратно. [Стойка, бег вперёд и в сторону](../assets/boxing_idle_20261205/free-right-arm.webp).

IMPLEMENTED, 2026-12-06. Когда игрок готовит пустые руки от третьего лица,
отрезок `handtohand: equip start → equip stop` отсчитывает штатное время
готовности к удару с нулевой маской костей. Сразу видна выбранная стойка
`idlehh` или текущий шаг с кулаками. Lua-тест проверяет маску и параметры
воспроизведения стоя, на шаге, в беге и в приседе.

TESTED офлайн. Для трёх скелетов проверены сгиб правого локтя, положение кулака и стык с блоком. UNTESTED в графическом OpenMW. Пересборка — `python3 tools/build_boxing_idle.py EXTRACTED_MESHES`.

<a id="шаг-и-бег-с-поднятыми-кулаками"></a>

## Шаг и бег в рукопашной стойке

IMPLEMENTED, 2026-12-06. В боевой стойке с пустыми руками движения от третьего
лица повторяют анимации одноручного меча со свободной левой рукой. Для шага,
бега, поворотов и приседа сохраняются исходные шаги и движение корпуса. Обе кисти сжаты.
При прямом и обычном боковом движении работает собственный цикл OpenMW
для кулаков. На диагонали и при альтернативном приставном шаге контроллер
меча накладывает две синхронные дорожки для корпуса с левой рукой и для
правой руки. Движок продолжает отсчитывать исходный шаг и его звуки. На шаге, беге и спринте правая рука повторяет свободный мах левой через половину цикла. Плоскость маха следует повороту плеч. В приседе локтю оставлен запас для поднятого колена. Сохраняются варианты для платья.

Прыжки с места, с шага и разбега используют варианты одноручного оружия.
На отскоках с места и из бокового движения совпадают выбор опорной ноги и
фаза шага. При плавании с пустыми руками используется одноручный гребок
с поправкой положения пустой правой руки. В блоке руками по-прежнему
управляет рукопашная защита. Начало подъёма блока в приседе приподнято,
чтобы предплечье проходило выше бедра на беге назад.

TESTED офлайн. Для трёх скелетов сверена 71 группа на каждом, длительности,
звуки шагов и позы в 41 точке каждого клипа. Отдельно проверены переходы
блока на моделях Robert и выбор анимаций в Lua. UNTESTED в графическом
OpenMW. [Стойка и бег с новой правой рукой](../assets/boxing_idle_20261205/free-right-arm.webp).

Пересборка — `python3 tools/build_fist_gaits.py EXTRACTED_MESHES`.
Проверка с исходным прыжком — `python3 tools/test_fist_gaits.py --meshes EXTRACTED_MESHES`.

## One-handed sprint carry — 2026-12-02

DECIDED / IMPLEMENTED. In third-person forward Sprint the drawn one-handed
weapon stays low. The free left hand keeps the Fast Run swing. With a shield
the left elbow carries the plate slightly forward beside the hip, with room
for the rising knee. The existing carry presenter follows the Sprint loop and
its foot phase through acceleration and the return to Run. The standard and
dress strides share this upper-body motion. Guard retains its action priority.

TESTED in OpenMW 0.51 through Run → Sprint → Run with a steel longsword alone
and with a steel tower shield, from the side and behind. Across 65 samples of
the exported loop, front-to-back wrist travel relative to the pelvis fell from
45 to 23–27 units on the weapon side and from 51 to 13–14 on the shield side.
The free hand retained its 51-unit travel. The iron and steel tower shield
meshes cleared both bare human bodies' thighs and pelvis throughout the samples,
including the female dress stride. The beast skeleton passed the grip and motion
checks. [Before and after in OpenMW](../assets/shield_ground_20261201/armed-sprint.webp).

## One-handed footwork with a free left hand — 2026-12-02

DECIDED / IMPLEMENTED. The sword-side foot leads during both lateral walks.
The step to the left mirrors the shield walk to the right, and vice versa.
The hips, knee bearings, rolling soles and left/right footfalls follow the
mirrored capture on the character's own leg lengths. A full walking cycle
covers 109 units to the left and 111 to the right. Cadence follows ground speed.
The lowered sword arm has about 23° of elbow flexion at rest and at walking
speed, and 29° in Run. The forearm trails the shoulder as the swing reverses.
Both sidesteps use the standing root orientation through foot contact and release.
The forward and backward Run entrances start from the turned standing pose
and follow the engine clock through the first plant. The backward Jog can take
over that clock once the direction settles.
[Stopping after a sidestep in OpenMW](../assets/sword_strafe_20261130/one-hand-strafe-stop.webp).

Idle and longitudinal Walk and Run carry
the right shoulder forward by about 37°, between the two lateral Run headings.
The chest follows the gait and the head still looks ahead. Side jumps land at
the new walking footprints and the grounded cuts enter from the revised stance.

TESTED in OpenMW 0.51 on a bare-torso Dunmer with a steel longsword.
The player used the standing stance and all eight cardinal Walk and Run
cycles. The three exported body rigs passed mirrored-footprint, stride and
shoulder checks. The bare male and female meshes passed leg and arm clearance
checks through both sidesteps. [Walk and Run in OpenMW](../assets/sword_strafe_20261130/one-hand-footwork.webp).

## Sideways jump landings with a one-handed weapon — 2026-12-01

DECIDED / IMPLEMENTED. At walking and running speeds, a lateral jump lands on the foot
nearest the destination. On descent the lead ankle reaches the footprint of the
matching ground gait. Holding movement through contact continues that gait at its
left or right plant, at the current ground speed. Releasing the launch direction
in flight uses the armed touchdown and a 0.24 s planted recovery at floor height.
Both the lowered sword and the equipped shield keep their grips during recovery.

TESTED in OpenMW 0.51 on level ground with a bare-torso Dunmer. The sixteen cases
covered both directions and speeds, with and without a shield, holding or releasing
the movement key. All eight held cases started the ground loop at the expected foot
marker. The actor stayed at the same horizontal position during all eight planted
recoveries. The exported landing ankle matches its gait footprint within 0.15 units
on the common and beast sword rigs and all three shield rigs. Steep slopes are UNTESTED.
[Sideways landings in OpenMW](../assets/shield_ground_20261201/side-jump-landings.webp).

## Lowered shield carry

DECIDED / IMPLEMENTED. In third person, with a drawn one-handed weapon,
the player carries the shield beside the left thigh. The elbow hangs down
at rest and the hand swings slightly with the stride. This applies when
standing, walking and running, including backward and sideways. Guard
raises the shield in front of the chest, facing the crosshair. Releasing Guard
returns the arm to the current gait. Both transitions leave the leg cycle
running. Running with Guard held requires Defensive Stance.

The left hand holds the lower grip and the forearm passes between the upper
strap and the back of the shield. The wrist follows this opening during
ground movement, directional jumps and sword cuts. Guard keeps the same
fit through raise, hold, recoil, bash and release.

TESTED on the exported third-person rigs. The forearm crossed the opening on
all 21 ground gait clocks per rig. On the male and female body meshes its
surface cleared both the iron and steel tower shield fittings in the low
stance and all 51 sampled Guard poses. In OpenMW 0.51 a female Dunmer
carried the iron shield at rest and walking, raised it, struck with it and
returned it to her hip. The steel tower shield was checked at rest and in Guard.
[Forearm strap before and after in OpenMW](../assets/shield_ground_20261201/forearm-strap.jpg).

IMPLEMENTED / TESTED. In first person, the equipped shield uses the lower
grip and upper strap on the view skeleton. The left arm follows the native
movement or weapon clock, including held attacks. Guard and alternating
sword cuts carry the grip in their own clips. Both view rigs passed strap
checks in 26 movement and reaction groups, two cuts and four Guard clips.
OpenMW 0.51 confirmed the fit on a bare-armed female Dunmer at rest, walking,
holding Guard, bashing and starting a sword cut. Removing the shield restored
the native left-arm stance. The steel tower shield was also reviewed in Guard.
An Argonian kept the shield Guard through a first-to-third-to-first-person
camera switch and returned to the fitted carry on release.
[First-person block and bash before and after](../assets/shield_ground_20261201/forearm-strap-first-person.jpg).

With a drawn one-handed weapon the arm hangs beside the hip in both stances.
The elbow stays soft and follows the shoulder's reversal with a slight delay.
The fingers keep the native closed grip. The wrist keeps its resting angle
as the weapon swings with the hand. A sidestep turns the whole swing plane
with the chest. Raising Guard takes only the shield arm.
[Ground movement and two cuts in OpenMW](../assets/shield_ground_20261201/relaxed-carry-and-cuts.webp).

Forward and backward Walk and Run keep the chest and lead shoulder near
their standing angle. They retain a quarter of the original stride's
rotation about that angle, along with its lean and vertical movement.
Pure sidesteps keep their own shoulder turn. The upper body follows the
same gait clock with the shield at the hip or raised. Guard, recoil and
bash take the left arm while the torso, gaze and sword continue the gait.
[Shield facing and the crosshair](COMBAT.md#shield-facing-and-the-crosshair).

The 2026-12-01 bare-torso review found counter-bending at the base of the
neck and concentrated twists in the chest. On the 21 shield gait clocks the
lower back, rib cage, neck and head now turn progressively. The head keeps
a small natural tilt and the shoulders stay with the rib cage while Guard
raises or releases the arm. Neck and head pivots stay at their authored
local positions. A relaxed lateral crossover also clears the tower shield.

Armed Sneak selects 12 shield-specific variants. They retain the low hip
position and original foot contacts while distributing the lean along the
spine. The left arm uses the ordinary lowered shield carry, with the fingers
closed around the grip and the forearm inside the strap. The arm swing follows
the crouched gait's left footfall. The right arm uses the one-handed crouched
sword pose through the whole stride. TESTED in OpenMW 0.51 on a bare-shouldered
male Dunmer with a steel longsword and shield, walking and running on four axes
and four diagonals. [Shield grip](../assets/armed_sneak_20261130/shield-crouch-grip.jpg) ·
[Eight directions](../assets/armed_sneak_20261130/shield-crouch-directions.jpg) ·
[Sword grip from the side](../assets/armed_sneak_20261130/shield-crouch-sword.jpg).

During sword actions, jumps, landings, Sprint, hit reactions and
Dodges, a silent third-person torso clip follows the current action time,
including held frames and jumps between follow-throughs. During Sprint the carry above supplies the arms. Other actions use their
original arms. The source action owns contact, movement and sounds.

TESTED in exported assets on all three rigs. The 21 ground gait clips and the
34 additional action and Sneak groups were sampled through their ranges.
On a male Dunmer running backward in Sneak, the peak head rotation relative
to the neck dropped from 63.1° to 26.5° in anatomical rest axes.
In the action banks the native sword orientation stayed within 0.35° and
the wrist path within one model unit during the sword actions. The shield
and gait checks cover raised and lowered carry, including the loop entrance.
[Same phases in OpenMW with the torso uncovered](../assets/shield_ground_20261201/bare-torso-openmw.jpg).

The bare-torso OpenMW review also covered surface swimming in four directions
at both speeds, forward swimming at depth and an underwater sword thrust.
The forward surface stroke lifts the face to breathe and uses its own posture.

TESTED in OpenMW 0.51 with a sword and shield on male and female Dunmer
and a male Argonian. Checks covered standing, turns, cardinal and diagonal
walking/running, jumping, Sneak and an ordinary sword attack. The Argonian
also drew the sword and dodged in all four directions. The three exported
rigs passed joint-anchor, gaze, shoulder and shield-facing checks across
all 21 ground clips, including their entrances.
[Neck before and after in OpenMW](../assets/shield_ground_20261201/neck-openmw.jpg).

TESTED in OpenMW 0.51 on male and female Dunmer and a male Argonian.
At rest and in all four Walk and Run directions, raising Guard, holding
READY and releasing it returned the expected left-arm poses. The male
Dunmer also transitioned from Run to Walk under Guard and back to Run on
release in all four directions without Defensive Stance. Removing the
shield released the arm. The female Dunmer carried a steel tower shield,
the other two carried a steel shield. On both humanoid body meshes, the
two shield meshes cleared the torso and legs in 65 sampled poses per
ground cycle, including the native backward run and Requiem jog.
[Initial lowered-carry recording](../assets/shield_ground_20261201/lowered.webp).
[Current shield facing during a sidestep](../assets/shield_ground_20261201/facing.webp).
[Standing, walking and running through Guard in OpenMW](../assets/shield_ground_20261201/shoulders.webp).

<a id="straight-walk-and-trial-run-with-a-shield"></a>

## Shared straight sword, shield and bow strides — 2026-12-03

DECIDED / IMPLEMENTED. In third person, forward and backward Walk and Run
use the legs of a character carrying a one-handed weapon with a free left
hand. On each skeleton the shield groups name the same entrance, loop and
two foot plants in the sword KF. The native movement clock supplies speed
and footsteps. The bow bake takes the same leg trajectories and root travel
into its bow groups and emits one sound per plant. All three loadouts enter
the backward run on the native clock and switch to Jog on the same foot phase.

Forward Run, backward Run and the backward Jog carry the rib cage at the
turn and inclination sampled from the relaxed shield idle on the same rig.
The two chest joints share the turn above the moving hips. At a lateral walk
or run the chest and shoulders use the standing heading while the torso leans
over the supporting foot. The lowered shield and Guard use the same shoulder
frame. [Standing and all four running directions from behind](../assets/shield_ground_20261201/standing-run-facing.gif).

The lowered shield and Guard follow the shoulders on this gait clock. The
bow keeps its own standing grip and shoulder angle. Shield idle still uses
`idle (4)` from Sword and Shield Pack. Shield walking diagonals follow the
engine-selected forward or backward step. Pure strafes retain their lateral
captures and distance-based cadence. Sprint and crouch have their own groups.

TESTED in OpenMW 0.51 on the common player body with a steel longsword,
the same weapon with a steel shield, and a steel longbow. Each loadout walked
and ran forward and backward under player movement controls. All three
third-person rigs passed the stride, grip and shield Guard checks. At 101
samples per clip, the largest difference between the sword and bow hip, knee,
ankle or toe joint positions was 0.021 game units.
[Side-by-side playback](../assets/shield_ground_20261201/shared-straight-footwork.webp).

The December 1 shield Walk/Run capture trial is archived below.

TESTED in isolated OpenMW 0.51 with a steel longsword and steel shield on
male and female Dunmer and a male Argonian. The five clips played through
Walk/Run changes, straight/side transfers, reversal and stopping. Guard,
a diagonal, first person and removing the shield selected the expected
groups. On the male Dunmer, attacks from idle and Run, a jump and Sneak
also handed off and returned. With animation-driven movement on a flat
floor, the male Dunmer ran at approximately 269 units/s forward and 189
backward with either run setting. Export checks covered loop seams, the
two step cues, planted footprints and sole height on all three rigs,
and intersections of the arms with the bare torso and thighs on both
humanoid meshes. [Straight Run, previous and trial](../assets/shield_ground_20261201/run.webp).

TESTED in OpenMW 0.51 with a steel longsword and shield on a male Dunmer.
All four walking diagonals tracked the corresponding 45° path on a flat
floor with the shield raised and lowered, both with and without animation-driven
player movement. Checks covered straight-to-diagonal and strafe transitions,
reversals, stopping, and the change from a diagonal run to a walk under Guard
without Defensive Stance.

## Lateral walk and run with a shield

DECIDED / IMPLEMENTED. In third person, a drawn one-handed melee weapon
and an equipped shield select four distinct lateral gaits. The legs, torso
and weapon arm follow the corresponding sword-and-shield capture. The lateral root
travel sets the cadence at the actor's current speed. Each cycle has one
footfall per foot. Raising Guard takes over the shield arm. Returning from
a lateral Dodge picks up the corresponding walk or run.

| Supplied FBX suffix | Movement | Source cycle at 30 Hz | Travel in game units |
|---|---|---:|---:|
| (1) | Walk left | 39 intervals | 111 |
| (4) | Walk right | 34 intervals | 109 |
| (3) | Run left | 20 intervals | 182 |
| (2) | Run right | 21 intervals | 187 |

TESTED in OpenMW 0.51 with a steel longsword and steel shield on male
and female Dunmer and a male Argonian. Checks included Walk/Run changes,
Guard, lateral Dodge and its return, switching view, taking off the shield,
and leaving the strafe for a diagonal. The three exported skeletons were
checked for matching loop ends, foot plants and lateral travel. Both
humanoid meshes were checked for arm intersections with the torso and thighs.
[Four gaits in OpenMW](../assets/shield_strafe_20261130/strafe.webp).

## Footwork during one-handed Guard

DECIDED / IMPLEMENTED. In third person, raising, holding and lowering a
one-handed melee weapon with the left hand empty keeps the ordinary armed
footwork. At rest the right foot stays forward. On the move the existing
walk, turn or run continues from its current phase underneath the two-arm
Guard pose. Stopping while holding Guard settles into the same armed stance.
The normal Guard movement rule applies on the input frame as well as the
simulation update. A held Run key gives a walk until Defensive Stance is learned.

TESTED in OpenMW 0.51 with a longsword at rest, both standing turns, eight
walk and eight run directions, stopping with Guard up, armed sneak idle and
forward sneak, and switching from first person back to third person while
holding Guard. The dagger also retained its stance and lateral walk. The
shield case retained its separate stance. [In-game sidestep](../assets/ground_carry_20261128/guard-footwork.webp).

## Diagonal bow movement — 2026-12-03

DECIDED / IMPLEMENTED. The four diagonal jumps each have a walk and a run
take. The last grounded direction selects both the longitudinal and lateral
shield donors. Their start, apex, contact and recovery poses are matched by
phase. The tuck uses both donors and the final plant comes from the foot on
the side of travel. Holding the diagonal resumes the forward or backward gait
at that foot's plant. Releasing it plays the short grounded recovery.

During diagonal Run with the bow drawn, a torso-only clip follows the current
forward, backward or backward Jog clock. It spreads the turn between the waist,
ribs and neck. The head keeps its bearing and the arms follow the rib cage.
The posture yields when an action takes the arms or the character jumps.

TESTED in OpenMW 0.51 on a female Dunmer with a steel longbow. All eight
takeoffs, landings and returns to diagonal locomotion were recorded from the
front. Offline checks on three body rigs cover the timing, distinct knee tuck,
landing foot, bow clearance and distribution of the torso turn. Across 65 samples of forward Run on
the female rig, the peak twist from pelvis to lower ribs on the left diagonal
fell from 102.5° to 21.1° with OpenMW's settled 45° leg turn applied.
[Jump comparison](../assets/bow_20261202/diagonal-bow-jumps.webp) ·
[Waist during Run](../assets/bow_20261202/diagonal-run-waist.jpg).

## Standing bow jump — 2026-12-03

IMPLEMENTED / TESTED. A third-person player jumping in place with a drawn bow
takes off from the standing bow stance. Both knees tuck, with a slightly
higher rear foot. Both ankles return to the idle footprints at contact and
the legs absorb the landing. The shared jump controller follows the actual
ascent, descent and touchdown on the shield standing jump's phase markers.
Input held after takeoff resumes movement once the feet have settled.

OpenMW 0.51 playback on a female Dunmer covered a stationary jump with Run
released and held, and a forward input during flight. Three exported body
rigs passed the footprint, tuck, grip and knee clearance checks.
[Standing jumps before and after](../assets/bow_20261202/standing-bow-hop.webp).

## Backward and sideways bow jumps — 2026-12-03

DECIDED / IMPLEMENTED. With a drawn bow, a third-person player jumping
straight backward, left or right uses the matching shield leg
motion at the takeoff speed. Six bow clips retain the shield take's start,
apex, contact and recovery timing. The upper body carries the bow in the
left hand using the standing bow pose. The last grounded input chooses the
clip and native physics determines when the feet touch down. A held side
step resumes at its landing foot's plant. Releasing it plays the planted
end of the same jump. First person uses the native bow arms.

TESTED in OpenMW 0.51 on the common player body with a steel longbow. All
six takeoffs returned to the matching gait after touchdown. Rear diagonals,
releasing the lateral input in flight, switching to first person and back in
flight, and a forward walking jump were also exercised. Offline checks on
all three body banks compare both feet in world space with the shield take
and check that the bow clears the legs throughout the jump.
[Six jumps before and after](../assets/bow_20261202/directional-jumps.webp).

## One-handed jumps and running footwork — 2026-11-30

DECIDED / IMPLEMENTED. In third person a drawn one-handed melee weapon and
an empty left hand use the sheathed jump from a standstill, a walk or a run.
Forward and rearward running diagonals use their respective forward and
backward takes. The armed elbow bends in the plane of the grounded low
guard. The wrist stays straight as the arm swings. During running jumps the
upper arm opens to clear the ribs and the forearm keeps a small, fixed roll.
[Three jumps at half speed](../assets/armed_jump_20261130/sword-elbow.webp).
Pure left and right jumps use the corresponding armed walk or run as the
takeoff stance. The hips, knees and toes keep that stance's facing as the
legs tuck. The foot on the destination side makes the first landing contact.
The last grounded input selects the clip. Native physics sets the trajectory
and ground contact. First person uses the native arm animation.

With a shield, the same controller selects nine third-person clips per rig:
a standing jump and four directions at each movement speed. Diagonals use
the forward or backward take for that speed. Pure side jumps take off in
the shield strafe stance and land on the foot nearest the destination.
Forward and backward running launches use the normal one-handed run and
backward jog as their ground poses. The shield stays beside the left hip.
Both arms counterbalance the jump, with room for the bent knee beside the
sword during landing.
TESTED in OpenMW 0.51 on level ground with the torso uncovered. A male
Dunmer jumped from rest and in all eight directions at both speeds.
A female Dunmer and a male Argonian repeated seven launches, the latter
with a steel tower shield. The exported landing poses were checked against
the supporting foot and the actual steel sword and shield meshes.
[Four running directions in OpenMW](../assets/shield_ground_20261201/shield-jumps.webp).

DECIDED / IMPLEMENTED — 2026-12-02. A standing takeoff with a drawn one-handed
weapon, with or without a shield, uses the same planted recovery clock as a
sheathed standing jump. The last grounded input selects the jump. Pressing a
direction in flight keeps the standing clip through contact. Its own
`land`–`stop` segment plays over the shared 0.24 s recovery. Held input
starts the current Walk or Run afterwards. Releasing it leaves the actor in
the equipped idle. Both camera modes share the lock.

TESTED in OpenMW 0.51 on level ground with a steel longsword, alone and
with a steel shield. In all eight directions the lower-body Walk or Run clock
advanced after landing with the direction held. Releasing input in flight
returned to the equipped idle. Switching from first to third person during
flight also resumed the stride. Midair and recovery save/load were checked
in the Lua model.

The armed run keeps its diagonal pose until the native movement direction
changes to a sidestep. The return to a diagonal carries the supporting foot
and the fraction of the step into both the visible gait and the native
footstep clock. A moving weapon cut takes the arms and torso while the legs
continue the current stride, including a direction change or a reverse cut
during the swing.

TESTED in OpenMW 0.51. A female Dunmer and a male Argonian performed all
eight running launches, the standing jump and four walking directions.
The forward-right/right and back-left/left transitions were checked in both
orders. Moving attacks kept the same lower-body group and advancing playback
clock through the native hit. A camera switch during a lateral jump restored
the falling pose in third person. The KF checks compare the source joints,
landing foot and the toe and knee bearings throughout each lateral clip.
[In-game playback](../assets/armed_jump_20261130/footwork.webp).

## Directional physical Dodge — 2026-11-30

DECIDED / IMPLEMENTED. A physical Dodge commits to its direction at takeoff.
The clip plays at its original 30 Hz cadence and the collision body follows
the recorded hip displacement. The legs supply the visible lift while OpenMW
handles floor contact and obstacles. From the first planted foot onward,
holding Run and a movement direction hands control back to regular running
at the current input heading, with the ordinary run ramp already complete.
Walk or released movement lets the braking motion play to the end.
A diagonal uses its actual heading and the closest of the four clips. Equal
components select the forward or backward clip. Walking and running use
the same timing at 1×. The ordinary forward and backward steps keep the
right foot, knee and weapon hand ahead through takeoff, flight and landing.

With a drawn bow, the forward and backward third-person steps lead with the left
leg throughout. They use the shield step’s lower-body motion and timing and
the bow idle’s grip and upper-body stance on each rig.
[Forward and backward bow steps](../assets/standing_dodge_20261130/bow-left-lead.gif).

DECIDED / IMPLEMENTED — 2026-12-02. With a drawn one-handed melee weapon
and an equipped shield, the two straight third-person steps lead with the left
foot, including during retreat. The chest and shoulder line keep the heading
of the grounded shield idle. The legs use the original left-leading captures
and the arms follow the equipped stance with a reduced swing. Both variants
share the ordinary travel and first-contact clock. First person uses the
existing Dodge arms and shield grip.

TESTED in OpenMW 0.51 with a steel longsword and shield. Both body clips played
in the studio. Switching to first person during each step selected the ordinary
view arms and returning to third person resumed the shield pose. On the
common, female and beast KF banks sampled at 120 Hz,
the left ankle, toes and knee stayed at least 9.4 units ahead. Chest and shoulder
heading stayed within 2.8° of each rig’s equipped idle.
[Stance, flight and first support in OpenMW](../assets/standing_dodge_20261130/shield-straight.jpg).

| Direction | First planted foot / Run available | Full duration | Full travel at unit body width |
| --- | ---: | ---: | ---: |
| Forward | 0.733 s | 1.000 s | 169.30 units |
| Backward | 0.767 s | 1.633 s | 171.86 units |
| Left | 0.700 s | 0.967 s | 146.54 units |
| Right | 0.633 s | 0.967 s | 150.60 units |

The target scales with the character's horizontal model scale. The backward
clip spends its final part settling onto the feet. The existing contact
protection lasts 0.16 s from activation and the step costs 15 Fatigue.
The next physical Dodge becomes available on its original cooldown, even
when the player has already resumed running.
Loading a current save restores the remaining cooldown and ends the step.
Mystic Dodge uses its original teleport range reference of 0.18 s.

Third person uses the common or beast body bank. First person plays the
matching arms on the same clock. An accepted physical Dodge interrupts a
pending weapon attack and consumes attack input until the step ends.
A held button requires release and a fresh press. Returning to Run on the
first planted foot ends the restriction immediately. A rejected Dodge leaves
the current attack available. [Combat checks](COMBAT.md#physical-attacks-during-dodge).
TESTED in OpenMW 0.51 on level ground with a male and female humanoid and
an Argonian. Checks included a short direction tap, diagonal travel, a
stacked obstacle, first person, and both settings of
`player movement ignores animation` on the male humanoid. Native acceleration
and contact account for small differences from the target.

TESTED in OpenMW 0.51 with a drawn steel longsword in all four directions
from established Walk and Run. Both speeds selected the same Dodge groups.
Before the Run handoff was introduced, measured full-step travel in Balmora was 170.66 / 170.77 units
forward and 172.10 / 172.09 backward (Walk / Run). The right ankle, toes,
knee and wrist also stayed ahead of their left counterparts on the packed
common and beast tracks sampled at 120 Hz. [Walk and Run, all four directions](../assets/standing_dodge_20261130/standing-dodges.webp).

TESTED in OpenMW 0.51 on a level floor with a drawn longsword and both
settings of `player movement ignores animation`. Held Run took the lower body
on the landing update in all four directions. Tests also covered changing
direction during flight, releasing movement, starting Run from Walk,
pressing Run later during braking, and a backward exit in first person.

### Armed side run into Dodge

DECIDED / IMPLEMENTED. When a side run leads directly into a physical Dodge
in the same direction, the pelvis, knees and toes retain the outgoing
stride's bearing through push-off and landing. The sword crossover keeps the
right foot ahead, whichever foot is on the ground when Dodge is pressed.
The chest and head start in the running pose and follow the motion in the FBX
relative to that pose. The arms use the existing Dodge tracks.

The presenter reads the group and clock currently driving the lower body.
The two side clips fit either the Requiem armed crossover or the current
stock armed gait. A side walk uses the same takes. Between footfalls, the walk
clock maps to the running take with the corresponding supporting foot.
Each take starts on its first frame and uses the Run handoff above.
Shield Walk and Run each use the actual outgoing shield stride as their
pose source. Two-handed movement uses the stock gait fit.

TESTED in OpenMW 0.51. A drawn longsword entered each Dodge from established
sideways running on both halves of the stride. The check covered releasing
the movement key and keeping it held on female humanoid and Argonian runs.
The exported common and beast tracks also match the source pose at each
sampled entry. [Both transitions in OpenMW](../assets/standing_dodge_20261130/strafe-to-dodge.webp).

<a id="crouched-bow-travel"></a>

## Crouched bow travel — 2026-12-03

DECIDED / IMPLEMENTED. Third-person Sneak Walk and Run with a drawn bow
use the corresponding sheathed Sneak cycles, including their head, torso,
both arm swings, footfalls and entrances. This includes the slow forward
dress stride. The bow stays attached to the left hand with closed fingers.
The ordinary moving-shot spine split is preserved when exporting the shared
stride. Diagonal input uses the same forward/backward carriers as before.
A bow-specific arm pose during travel is deferred. TESTED in OpenMW 0.51 on
a bare-shouldered female Dunmer with a steel longbow at both speeds in eight
directions. [Four cardinal views at each speed](../assets/bow_20261202/sneak-unarmed-base.jpg).

## Armed Sneak walk and run — 2026-11-30

DECIDED / IMPLEMENTED. In third person the player uses the existing sheathed
Sneak walk and fast Sneak run with a drawn weapon. The feet, torso and free
arm follow the source gait. With a one-handed blade and an empty left hand,
the right arm uses the low guard. In the kneeling idle the elbow flexes 23°,
the wrist stays straight, and the blade points 9° outward from forward.
During a stride the hand clears the advancing knee; the blade lifts most on
the leftward run. [Shirtless rear and side views](../assets/armed_sneak_20261130/sword-crouch.jpg).
Two-handed melee weapons travel in the right hand.
The one-knee idle, short stationary turning steps and the existing forward
dress stride have matching grips. Diagonals follow the engine's forward or
backward gait selection. Timing, footfalls and travel speed follow the
corresponding sheathed cycle. Attacks can take over the upper body.

TESTED in OpenMW 0.51. Walk and run in eight directions, sheathing and
redrawing in motion, switching camera, an attack during the walk and
returning to the carry were checked on a female Dunmer and a male Argonian.
The equipment check included a longsword, claymore, spear, bow, crossbow,
dart and sword with shield. The exported tracks were compared with the
source for all twelve clips. The female Ahemmusa wrap was also checked
with a drawn sword during the two stationary turns and the slow forward
stride. [In-game comparison](../assets/armed_sneak_20261130/carry.webp).

## One-handed standing stance — 2026-11-29

DECIDED / IMPLEMENTED. When the player stops on land with a drawn one-handed
melee weapon and an empty left hand, the right hand settles beside the thigh.
The wrist follows the line from elbow to knuckles. The blade points forward
with its tip 5–7° above horizontal through the idle breathing cycle.
The same wrist alignment applies to turns, walking, running, sprinting,
sneaking, jumping, standing dodges and the one-handed swimming carry.
[In-game stance comparison](../assets/ground_carry_20261128/one-hand-grip-comparison.jpg).
The 2026-11-30 stance takes its ankle spacing and knee flexion from the last
source frame before the right foot lands in the rightward Run. The ankles
are about 26 game units apart laterally, with the right 18 ahead of the left.
The right toes and knee point straight ahead. The left toes and knee open
22° outward, with about 11° of pelvic turn. Knee flexion is 61° right and
56° left on the humanoid rigs, and 59°/56° on the beast rig. Both soles
stay planted through the breathing cycle at the rig's native heel height.
The lateral Walk and Run entrances start from this pose.

An upright standing opener advances the actor with the right foot. The left
foot follows to re-establish the stance at the new position. A reverse cut
uses the planted right foot; with one input the foot settles after the reverse
window closes. A walk, run or crouch during the swing takes over the legs.
[Standing right-foot step](COMBAT.md#standing-right-foot-step).

TESTED in OpenMW 0.51 on a male and female Dunmer and a male Argonian.
The pose returned after walking, attacking, and drawing the weapon again.
Checked the dagger, longsword, one-handed axe and mace, and the separate
poses for a shield, two-handed sword, sneak and first person. The asset
test checks the stance against the rightward stride, both knee and toe
headings, planted soles and low weapon through the idle on all three rigs.
Bare male and female arm and leg surfaces were checked in the planted pose
and through the lateral entrances.
[Front, three-quarter and side views](../assets/ground_carry_20261128/one-handed-stance.webp).

### Drawing into the one-handed stance

IMPLEMENTED / TESTED in OpenMW 0.51. When the standing player draws a
one-handed melee weapon in third person with an empty off hand, the right
foot steps forward during the reach. Both knees bend toward the toes.
The right palm turns toward the waist and the fingers close as they reach
the hilt. The scabbard pivots at a fixed suspension point on the hip. The left hand stays near the casing. At attachment the hilt transfers
to the same grip used in the one-handed idle. It stays fixed in the closed
hand for the entire pull and recovery. At contact the right shoulder is relaxed,
the upper arm hangs alongside the ribs and the forearm reaches almost horizontally
across the waist. The elbow then leads outward and upward. The shoulder stays
close to its resting height. Once the hand grasps the hilt, wrist bend stays
below 20° and eases to zero as the blade settles beside the thigh.
[Current draw at half speed](../assets/ground_carry_20261128/one-hand-grip-draw.webp).
The grounded lower spine retains
the foot placement as the sword settles into the existing guard beside the thigh.

`movement.oneHandedDrawSpeed` scales native equip playback to 0.315.
At normal action speed OpenMW attaches the weapon to the hand at 0.63 s and the draw
ends at 1.48 s. During movement the arms follow the equip clock. The belt
follows the same extraction while the legs retain the current gait phase.
Both draw KF banks use a zero-duration entry blend so the moving belt and
the hilt reach each sampled pose together.

In Sneak the same native equip clock drives a draw from the hip. The player
stays on one knee at rest and can start or stop a crouched step during the
pull. Drawing during an established stride keeps the outgoing supporting-foot
phase even if the native equip request removes the lower-body clip. The legs
continue on the Sneak gait clock through direction changes and recover into
armed Sneak when equip ends. The hilt meets the belt socket at attachment. The hand settles into
the blade or other one-handed crouch grip according to the equipped weapon.
[Stationary and stepping draws, shirtless in OpenMW](../assets/armed_sneak_20261130/one-hand-draw.webp).

OpenMW checks covered a steel longsword and iron dagger, a shield and first
person. Walking checks included forward and sideways movement, changing
direction, starting and stopping during the draw. Export checks on the male, female and
beast rigs cover both knees, wrist flexion, lateral travel, the grip transfer
and the final idle pose. Blade clearance was checked against the bare humanoid
meshes. The inward grip was checked on the shirtless player from the front
and back. The asset check also measures the palm direction at the belt and
the finger positions around the hilt. Earlier shoulder and scabbard reviews include
[in-game playback](../assets/ground_carry_20261128/one-hand-draw.webp),
[grip pose before and after at frame 19](../assets/ground_carry_20261128/one-hand-draw-shoulder.jpg),
[slow replay with the shoulders visible](../assets/ground_carry_20261128/one-hand-draw-slow.gif),
[all 49 wrist frames](../assets/ground_carry_20261128/one-hand-draw-wrist-frames.jpg)
and [the same full-extension frame before and after](../assets/ground_carry_20261128/one-hand-draw-posture.jpg).

### Returning a one-handed weapon to its sheath

IMPLEMENTED / TESTED in OpenMW 0.51. In third person, with an empty off hand,
the player guides the weapon from the low guard back along the draw path. The
left hand guides the casing at the hip. The native unequip clock transfers the
model when the hilt is seated, about 0.85 s into the 1.48 s action. The fingers
then release. Sneaking uses a separate upper-body pose fitted to the kneeling
stance. While walking, the feet follow the current stride even if the player
starts or stops partway through the action. [Standing and crouched playback](../assets/armed_sneak_20261130/sword-sheathing.webp).

When sheathing during a sideways Sneak step, the feet keep their stride phase
through the change to the unarmed gait. If OpenMW turns the player toward
travel, the hips, torso and head ease into the matching sheathed strafe.
With movement driven by animation, each sheath position also carries the
stride's root displacement. Checked in OpenMW 0.51 at both Sneak speeds
while holding right. [Rightward step before and after](../assets/armed_sneak_20261130/rightward-stow.webp).

### Right-hip axe and mace

DECIDED / IMPLEMENTED. The third-person player carries one-handed axes on the
front of the right hip with the head at belt height. The blade extends forward
and inward across the hip. From the front, the butt of the haft angles
slightly away from the thigh and ends above the knee on the iron model. The right hand
grasps the haft below the axe head and slides towards the wield grip on the lift. One-handed
maces hang head down and the hand takes the raised handle. Stowing reverses
the grip change. Both use the ground transfer owner's native attachment clock,
gait masks and sequential shield timing. The equipment change also restores
the other shared carry socket. Daggers retain their current transfer.

The axe anchor now sits five pelvis units further back and two further inward.
The favorite and equipped meshes use the same transform. During the weapon
phase the hand reaches the haft below the blade before the shoulders settle into the armed
stance. Standing shoulder rotation on the female draw peaked around 83° in the
previous export and now finishes around 38° without overshooting. All 36 axe
transfers passed the exported handoff and shoulder checks across the three rigs.
This revision has been reviewed on the Robert female mesh. In-game belt clearance
with clothing and larger axe heads still needs visual confirmation.
[Torso comparison before the hand was lowered](../assets/ground_carry_20261128/axe-hip-transfer-comparison.gif).

The belt grip sits nine mesh units lower along the haft than in the torso comparison.
The right shoulder follows the reaching hand when the lower grip requires more
extension. [Previous and revised hand contact on the iron axe](../assets/ground_carry_20261128/axe-haft-grip.png).

At belt contact the right elbow travels slightly behind the hip and the palm
tilts around the grasp on the haft. The standing female draw measures about
51° between the forearm and palm, down from 82°. The tilt eases out during
the lift and returns on stow. [Side view at contact, before and after](../assets/ground_carry_20261128/axe-wrist-contact.png).

The mace hangs nearly vertical against the right hip, with its head tilted 9°
back from vertical. The right hand takes the raised grip, draws it back and out
past the thigh, and brings the head forward in a low arc. Stowing follows the
arc back to the belt. The reference recording shows the draw. The favorite
uses the same belt socket orientation and position as the equipped mace.
[Previous and revised iron mace draw and stow](../assets/ground_carry_20261128/mace-hip-transfer-comparison.gif).

The previous placement was TESTED in OpenMW with the iron war axe and iron mace on a bare-shouldered
male Dunmer, standing and kneeling. Both completed a forward crouch-run
draw and stow with the iron shield. The exported hand and belt transforms
were checked at all 72 native handoffs across the male, female and beast
banks. Female and beast silhouettes, larger weapon models and side-running
clearance are UNTESTED in game.
[Previous axe placement in OpenMW, front and three-quarter views](../assets/ground_carry_20261128/axe-belt-front.jpg).
[Earlier axe and mace comparison](../assets/ground_carry_20261128/right-hip-axe-mace.jpg).

### Independent shield equipment and favorite carry

In third person, changing only the shield while the weapon stance stays active
plays the shield phase on the left arm. Taking, stowing and replacing a shield
use the existing shield timing. The committed equipment slots remain authoritative.
A removed shield is visible until it reaches the back. A replacement stows the
previous shield before drawing the new one. Changing stance, view or right-hand
equipment interrupts the independent transfer. Grounded standing and kneeling
have their own clips; walking and running keep control of the legs.
During a standing shield-only change, the left arm performs the transfer while
the grounded combat stance continues to pose the feet, torso and weapon hand.
The Lua regression covers taking, swapping, stowing and the final hand reset.
Visual confirmation of the standing pose is pending.

Favorite weapons and shields in the player's inventory use independent cosmetic
attachments. Each family shows one representative; an equipped member takes
precedence. Inventory and enchanted-item pins share the existing restack identity
when the Favorites interface is available. The cosmetic model uses the installed
sheathed mesh if present. First person hides the body display. The player retains
the original item's inventory count, slot state and combat properties.

TESTED in OpenMW on a male Dunmer: two pinned swords, a mace and a shield with
empty slots; equipping and removing a shield with a drawn sword; replacing the
iron shield with a steel shield. Automated checks also cover unpinning, losing a
stack, reversing a transfer, kneeling, view changes and state reconstruction.
[Empty hands, equipped shield and shield stowed with sword drawn](../assets/shield_ground_20261201/favorites-and-shield.jpg).

### One-handed weapon and shield transfer

DECIDED / IMPLEMENTED. The third-person player draws the weapon from the hip
while the shield stays on the back. After the sword hand settles, the left
hand takes the shield around the left side. Stowing reverses those actions.
Both directions follow the native equipment clock. The sword uses the same
tempo as the empty-offhand transfer on both sides of native attach/detach
(`movement.oneHandedDrawSpeed = .315`). Only the additional shield phase,
including the handoff pause, uses `movement.shieldDrawSpeed = .18`. At normal
speed the sword occupies about 1.48 s and the shield adds about 0.78 s.

Both shield attachments trace the visible plate through the complete clip,
including its first and last samples. After a completed transfer a short
release holds the outgoing arm pose while resetting the hidden attachment.
The ground carry prepares the receiving shield stance underneath the draw.
An interrupted transfer uses the existing socket reset.

The transfer keeps the left arm until the mount reset finishes. Starting it
releases an existing shield Guard, including its gait pose or lowering clip.
A held Guard input is sampled again after drawing. Releasing it during the
transfer discards the tap. Stowing ends with the shield on the back even if
Guard stays held. OpenMW 0.51 tests covered a tap during draw and stow,
holding through draw and stowing from READY, with a steel longsword and iron
shield. Standing and kneeling both reached Guard only after the mount reset.
[Guard after drawing and shield after stowing](../assets/shield_ground_20261201/shield-block-transfer.jpg).

A physical attack pressed during the third-person one-handed draw requires
a fresh press after the transfer. With a shield this includes the shield
pickup and mount reset. Attack Tempo and Combat Stamina consume the same
transfer state before starting their clocks, so the press cannot spend attack
Fatigue or trigger the forward burst of a running Power attack. OpenMW 0.51
confirmed all four combinations of standing/forward Run and steel longsword
with/without iron shield. Only the fresh hold after drawing started a Power
attack and incurred its cost.

Standing, walking, running, kneeling and crouched travel share the sequence.
In motion the arms follow the equipment clock and the sheath follows the
blade portion of that clock. The legs continue on the gait phase. Lateral
shield strides use their own displacement, and crouched lateral stow uses
the existing turn compensation. Jumping hands the body to the jump animation.

TESTED in OpenMW 0.51 with a steel longsword, iron shield and bare shoulders.
In the final slowed standing run the draw passed directly into its release and
shield stance; sheathing passed directly into its release and idle.
[Slowed in-game sequence](../assets/shield_ground_20261201/shield-transfer-handoff-openmw.webp).
The run covered both directions at rest, movement starting and stopping,
running, kneeling, crouched lateral travel and a jump interrupting a transfer.
Timed in OpenMW standing and kneeling. The empty-offhand transfer took
1.48 s, the shielded sword phase 1.47–1.50 s, and the complete shielded
transfer 2.26–2.28 s at the sampled frame rate.
Exported tests on the male, female and beast rigs cover both sockets, the
fixed grip, the order of the motions and the seven clips on each rig.
[In-game frames](../assets/shield_ground_20261201/shield-transfer-openmw.jpg) ·
[Front and rear model playback](../assets/shield_ground_20261201/shield-transfer-preview.webp).

### Standing one-handed turns

DECIDED / IMPLEMENTED. With a drawn one-handed melee weapon and an empty
left hand, turning on the spot in third person starts from the planted guard.
The foot on the turning side steps first, then the other foot catches up.
Each pair covers 60° of actor heading. The toes point forward again at the
front of the stance and the weapon stays low. Turning back mid-step retraces
the lifted foot's arc. Native heading and camera input remain immediate.

The ground carry owner follows the native armed turn group and its speed.
The animation adds no planar travel. When the turn stops, the ordinary
one-handed guard resumes. Walking, attacking and switching to first person keep their existing poses.
Equipping a shield selects the shield turn described below. Footstep sounds use the stock
turn markers; the extra short steps have no individual sound cues.

TESTED in OpenMW 0.51 on both humanoid rigs and the Argonian rig. Tests
covered both directions, a rapid reversal, stopping, an attack, walking,
a shield, a claymore and a first-person switch. The exported cycles were
also checked for world-space foot contact and continuity on reversal.
[Both directions in OpenMW](../assets/ground_carry_20261128/one-handed-turn.webp).

### Повороты на месте со щитом и луком

DECIDED / IMPLEMENTED, 2026-12-05. В третьем лице поворот с обнажённым
одноручным оружием и щитом начинается из стойки со щитом, с луком — из
конечной позы извлечения лука. За два коротких шага персонаж поворачивается
на 60°. Первой переступает нога со стороны поворота. Опорная стопа остаётся
на земле, а корпус сохраняет разворот своей стойки.

У игрока со щитом общий обработчик поворотов следует за направлением и
скоростью OpenMW. При смене направления он продолжает движение с той же
поднятой стопы. Блок использует отдельную анимацию левой руки на текущей
фазе шага. Для лука используются штатные группы `turnleftbow` и
`turnrightbow`, со звуками приземления каждой стопы.

TESTED офлайн на трёх скелетах. Проверены начало и конец цикла, положение
стопы и носка в опоре, хват и траектории в обе стороны. Проверки щита
охватывают также подъём, отдачу и удар из блока, у лука проверены натяжение
тетивы и расстояние до ног. UNTESTED в графическом OpenMW.
[Превью игровых анимаций на модели Robert](../assets/ground_carry_20261128/shield-bow-turns.gif).

## One-handed ground walk and run — 2026-11-28

DECIDED / IMPLEMENTED. In third person the player uses the sheathed ground
gait with drawn one-handed melee equipment and an empty left hand. The right
arm swings from the shoulder in time with the stride. The elbow follows the
change of direction with a slight delay, and the closed hand passes the hip
on each swing. At a run the swing is wider and the elbow bends further.
The point swings with the forearm while the wrist stays straight. The right
shoulder on forward and backward strides stays within the height range of
the two side runs, measured relative to the neck. The free arm
follows the corresponding sheathed gait.
[Shirtless walk and run in OpenMW](../assets/ground_carry_20261128/one-hand-grip-and-shoulder.webp).
[Side view of the walk and run in OpenMW](../assets/ground_carry_20261128/free-arm.webp).

Forward travel uses the existing forward gait. On the diagonals the fit
accounts for the smaller native armed torso turn. The three rear running
directions use Jog Backward. Those groups keep the engine movement clock
and footstep events. The carry releases the required lanes during an attack.

Earlier carry test in isolated OpenMW 0.51. A male Dunmer was filmed from the side.
A female Dunmer and a male Argonian played all eight directions at both speeds.
A dagger, longsword, one-handed
axe and mace selected the carry. A shield, claymore, sneak
and the attack used their own poses. On all three rigs the wrist travels
about 17 game units fore and aft relative to the shoulder during a forward
walk and about 24 during a forward run. The weapon stays within 6° of
horizontal across the cycles measured in that initial fit.

### Straight armed Run into Dodge — 2026-11-30

DECIDED / IMPLEMENTED. On a straight forward or backward Run with one-handed
melee equipment and a free left hand, the chest carries the right shoulder
ahead throughout the stride. The original November fit used 15°. The current
stance and longitudinal gaits share the lateral-run heading described above. Both chest joints share the rotation. The
head keeps the runner's gaze and the feet keep their original contacts.

During forward Run with a free left hand the neck keeps a quarter of its
previous lateral swing. The two shoulders retain their fore-and-aft lead
with 35% of the earlier height difference. On the female rig the neck angle
in rear view now ranges from 3° to 6° across the loop, previously 12–24°.
[Previous forward run, revised forward run and rightward run](../assets/ground_carry_20261128/forward-run-shoulders.gif).

The shoulder rhythm for longitudinal Run comes from the existing Kimodo
running take, aligned to the actual left and right foot contacts. The small
shoulder swing leads the elbow. Both backward clocks use this carry and
the blade follows the hand through the stride.

TESTED in OpenMW 0.51 with a drawn steel longsword on a bare-chested Dunmer.
Forward and backward runs entered Dodge from opposite halves of the stride
and resumed running on the first support. Across the three exported rigs the
right shoulder leads by 7–24°. On both humanoid meshes the arms and the steel
blade cleared the torso and thighs through each straight cycle.
[Before and after in OpenMW](../assets/ground_carry_20261128/run-to-dodge.webp).

### One-handed Mixamo strafe run — 2026-11-30

DECIDED / IMPLEMENTED. With a drawn one-handed melee weapon and an empty
left hand, pure lateral Run uses the 20-frame cycle from `Sword And Shield
Strafe.fbx` (21 samples including the repeated endpoint). The original moves
left with the left foot leading. The rig fit mirrors the motion once to put
the right foot in front. Leftward Run plays the 15° fit in reverse.
Rightward Run has its own shorter stride and arm swing. On reversal the
incoming loop starts at the corresponding leg-lift phase and blends to
the new pose.

The base pelvis, chest and feet turn 15° toward the actor's forward direction from
the previous mirrored fit. The knees bend in the same turned plane. The
right foot lands slightly farther forward and the left passes behind it as
the legs cross. Both soles keep their original lateral support intervals.
[Frontal comparison at matched stride phases](../assets/sword_strafe_20261130/forward-turn.webp).
The free arm follows the ordinary forward Run for the rig, phased to the two
footfalls. The armed shoulder swings with the chest. The elbow carries the
grip clear of the hip and the blade angles out from the chest's forward
direction with a variable downward pitch. The neck rises from the shoulders
and shares the turn with the head, which still looks mostly ahead. On a rightward
stride the chest faces more toward travel as the right foot reaches out. The
right elbow swings back and the grip passes the hip, then comes forward as
the hips move over the planted foot. A complete cycle covers 152 game units
to the right and 182 to the left. The movement owner fits cadence to the lateral
ground speed. Both directions emit their own footfall at each landing. The
mirrored shield capture supplies Walk. The compact crossover below describes
the earlier version. [Shirtless playback from three angles in OpenMW](../assets/sword_strafe_20261130/run.webp).

The original strafe and its transitions were TESTED in OpenMW 0.51 with
male and female Dunmer and a male Argonian. The 15° adjustment was TESTED
on all three exported rigs and filmed in OpenMW on a shirtless male Dunmer.
The right ankle stays 14–28 game units ahead of the left across the three rigs.
With a steel longsword the right ankle's maximum lateral reach from the hip
center measures 28.5 units, previously 37.4. At right touchdown the gap is
5.3 units, previously 12.2. The left clips match their previous exports on
all three rigs. The separate right cycle was filmed shirtless on a male
Dunmer at 208.96 units/s in both directions.
[Previous and current rightward Run](../assets/sword_strafe_20261130/right-run.webp).
Both support intervals, toe clearance, alternating footstep cues and the direct
right–left–right reversal were checked. Backward-to-side transitions, the
Walk variant, and the shield and claymore cases also passed with physical
movement driven by the animation.

The first fit compressed a full stride to 72 units and held the chest upright.
In a frontal view it put the midpoint of the knees about 15 game units to one
side of the shoulders on average. The source offset is 3. The first
full-length fit reduced the offset to 2–3 units. The current asset check
compares the lateral joint paths, turned shoulders, knee bend directions
and planted toe headings against the 20 source poses.
The revised human neck axis stays 12–13° from vertical, previously 38–43°.
The male and female bare hand, wrist, forearm and distal upper arm meshes
clear the chest, pelvis and thighs at 17 entrance and 97 loop samples per
direction. The male Dunmer was also filmed without a shirt from three angles
with a steel longsword. [Same phases before and after](../assets/sword_strafe_20261130/front-comparison.webp).

### Compact armed sidestep — 2026-11-29

Historical fit, superseded for both speeds. Pure left and right travel with a drawn one-handed
melee weapon and an empty left hand uses a crossover at both speeds. The
right foot passes in front and the left passes behind. The ankles remain
about 20 game units apart fore and aft. At maximum crossover their lateral
separation is 26–27 units when walking and about 29 when running. The chest
faces forward while the hips turn enough for the knees to clear. An entrance
connects the standing guard to the first footfall.

The shorter cycle advances 64 units at a walk and 72 at a run. The player
movement owner fits its cadence to the actor's ground speed. A single
full-body clip plays both footstep cues. Releasing the movement input
returns the player to the existing stance. Sideways Run uses the shared
[armed directional speed rule](#armed-sideways-running--2026-11-29). Asset tests cover both strafe
variants on all three skeletons, including support-foot drift, right-foot
lead and the loop's travel. The male and female Robert leg meshes are also
checked for intersections through the entrance and loop.

TESTED in isolated OpenMW 0.51 on a male and female Dunmer and a male
Argonian. Walking, running, reversal and stopping selected the expected
groups. The alternating footstep events followed the compact cycle.
An attack, shield, first-person camera and forward diagonal took over
during held side input, with armed carry returning afterward. Both speeds
also traversed the level in the correct direction with animation-driven
player movement enabled. At 241 sampled poses per entrance and loop,
the ordinary male and female leg meshes had zero opposite-leg intersections.
[Front and side comparison](../assets/ground_carry_20261128/crossover-comparison.webp) ·
[Walk and run in OpenMW](../assets/ground_carry_20261128/crossover.webp).

IMPLEMENTED / TESTED in OpenMW 0.51. On a direct change from straight back
to pure side input the armed Jog Backward continues until the engine selects
the strafe. A moving one-handed carry enters the crossover between the same
two foot plants, at the same fraction of the step. Starting from rest uses
the stance entrance. When the player briefly releases both keys, recovery
of the previous Run yields to the new sideways gait. A longsword, sword
and shield, and claymore were checked to the left and right, both directly
and after a pause. The longsword also passed with overlapping direction
keys and when changing from backward Run to sideways Walk.
[Before and after in Balmora](../assets/ground_carry_20261128/back-to-side.webp).

The compact crossover was originally fitted to the shallower drawn-weapon
stance. Its Walk cycle keeps that fit, an upright gaze and 2.5 units of
swing-foot clearance. The current standing pose and Mixamo Run are described
above.

TESTED on all three exported rigs and filmed in OpenMW 0.51. In that earlier
fit the humanoid knees bent 27–32° at rest. Across the two lateral directions
the median was 27–29° and peak flexion at a run was 49°, down from 90°.
The beast rig had 66° median knee flexion versus 67° at rest. With
animation-driven movement enabled, the female Dunmer and male
Argonian traversed the test floor in the requested direction through direct
changes, a pause, overlapping inputs and a transition to Walk. The male and
female Robert leg meshes cleared each other in 241 samples spanning each
entrance and loop. [Standing, walking and running from two angles](../assets/ground_carry_20261128/crossover.webp).

## Submerged arms during the surface stroke — 2026-11-27

DECIDED / IMPLEMENTED. The elbow and wrist of each stroking arm stay under
the waterline at level gaze. The hand dips during the forward pull and rises
for the next reach. The two-arm stroke and the free left arm when carrying a
weapon share the same movement.

During the forward glide both arms extend ahead of the head with the hands
slightly apart. The clavicles turn about their inner ends along the swimmer's
body axis so the outer shoulders follow the upper chest. The fingers
open, the wrists stay shallow, and the elbows bend again as the hands pull
toward the chest. With a drawn melee weapon the left arm reaches on the same
clock while the right hand holds the weapon.

TESTED on both rigs at both speeds. In the forward glide the elbows open to
about 169° (180° is straight) and the wrists are about 9 game units apart.
The previous clip pulled both clavicles down from the neck, giving the bare
back a peaked silhouette. The same rear view on a male Dunmer now shows a
gentle slope to the outer shoulders. In isolated OpenMW 0.51, male and female
Dunmer and a male Argonian swam at both speeds, unarmed and with a spear.
At level gaze the sampled elbow, wrist and finger surfaces remained at least
2.21 units below the cell water plane and the mouth at least 3.01 units above.
[Rear view before and after](../assets/surface_stroke_20261127/shoulder-glide.webp) ·
[Shoulder profile and immersion measurements](../assets/surface_stroke_20261127/shoulder-glide-check.json).

The earlier shallow reach was TESTED in isolated OpenMW 0.51 on both actors, at both
speeds, unarmed and with a spear. Across the four Dunmer runs the sampled wrist
mesh was 3.74–11.09 game units below the cell water plane. On the Argonian
it was 4.44–12.11 below. The sampled elbows and fingers stayed submerged and
the mouth stayed clear at level gaze.
[Shallow reach before the glide correction](../assets/surface_stroke_20261127/shallow-reach.webp) ·
[In-game wrist, elbow and finger measurements](../assets/surface_stroke_20261127/shallow-reach-check.json).

The preceding elbow correction was TESTED in isolated OpenMW 0.51 from behind a female Dunmer and a male Argonian
swimming forward at both speeds, bare-handed and with a spear. The highest
mesh sampled at the Dunmer's elbow went from 10.73 units above the cell water
plane to 3.17 below. The Argonian had at least 4.67 units of elbow clearance.
The mouth remained above water on both. The exported clips also passed elbow
and wrist depth checks for sideways and backward movement on both rigs.
[Rear-view comparison](../assets/surface_stroke_20261127/surface-stroke.webp) ·
[In-game measurements](../assets/surface_stroke_20261127/openmw-check.json).

## Glide after the surface breaststroke kick — 2026-11-27

DECIDED / IMPLEMENTED. During forward surface swimming, the player's hips rise as
the legs extend and close after the kick, then settle for the next pull. The
ordinary stroke has a small lift. The fast stroke brings the back closer to
horizontal. Drawing a melee weapon uses the same body and kick with the
existing right-hand carry.

DECIDED / IMPLEMENTED. The forward surface kick ends with the ankles close
behind the pelvis, toes pointing back and both knees nearly straight while
the hands are still extended. In the recovery the knees bend before the
feet turn out again. Ordinary swimming holds the closed position longer.

TESTED in OpenMW 0.51 on a Dunmer and an Argonian at both speeds, unarmed
and with a spear. Matched rear and side views show the feet coming together
after the outward sweep. In both rigs the knees reach 172° and the ankle
centres finish about 9 game units apart. The closed glide occupies 18–19%
of the ordinary cycle and 9–10% of the fast cycle. The male Robert bare
foot meshes have at least 3 units of lateral clearance through both loops.
[Before and after in OpenMW](../assets/surface_stroke_20261127/closed-kick.webp) ·
[Joint, skin and waterline measurements](../assets/surface_stroke_20261127/closed-kick-check.json).

The hip movement follows the hip-to-ankle extension in the captured stroke.
The back bends across the pelvis and spine around a fixed upper chest. This
preserves the previous mouth height, gaze and hand paths through the cycle.
The common skeleton has different native clocks for the two speeds. The
beast skeleton uses the same time interval for both, so its fast forward
surface groups live in a separate KF with the same native markers.

TESTED in the exported KFs. During the part of the kick when the extended
feet come together, the mean pelvis-to-neck angle above horizontal is 23°
at ordinary speed and 19° at fast speed on the common skeleton. The corresponding
angles are 41° and 34° on the beast skeleton. The mouth stays above water
and the feet stay submerged through the full loop on both rigs.

TESTED in isolated OpenMW 0.51 on a female Dunmer and a male Argonian
swimming at both speeds, bare-handed and with a spear. In level view the
mouth stayed at least 2.92 game units above the cell water plane. At the
peak of the fast glide, the Dunmer's waistband briefly shows through the
wave line. The top of the trousers at the nine sampled positions was at
least 1.11 units below the flat plane. The hip lift also raises the Argonian's
tail above the water during the glide, especially at fast speed. The
side-by-side recording aligns the phases for comparison.
[Ordinary and fast swimming before and after](../assets/surface_glide_20261127/surface-glide.webp)
· [In-game measurements](../assets/surface_glide_20261127/openmw-check.json).

## Swimming with a drawn melee weapon — 2026-11-26

DECIDED / IMPLEMENTED. In third person, the player carries a drawn melee weapon
in the right hand while swimming, including a two-handed weapon. The left arm
continues its usual stroke and the legs keep their usual kick. At the surface,
the head still rises clear of the water. Underwater the body follows the dive.
When treading water or turning in place, the right hand keeps its grip.

The movement presenter plays `requiemswimcarry` on the right arm. The elbow
hangs below the shoulder, the hand stays outside the flank, and the blade or
shaft points forward. Both skeletons use their own stock closed fingers, wrist
and weapon attachment. The left arm uses the existing stroke at the same
native phase as the body. A melee strike or block takes priority over the
carry. Swimming melee uses an ordinary thrust at both depths, including in
first person. When swimming forward in third person the right arm aims the
thrust along travel while the left stroke and kick continue. Sheathing
restores the two-arm stroke.
[Swimming melee rules](COMBAT.md#melee-while-swimming--2026-11-28).

TESTED in isolated OpenMW 0.51 on a female Dunmer and male Argonian with
a steel longsword and steel spear. Both rigs swam forward at both speeds and
depths, swam sideways, sheathed the weapon, drew the spear while treading
water, and returned to the carrying pose after a native thrust. Both rigs
also carried a steel warhammer, battle axe, claymore and mace with a shield.
An equipped shield follows the left forearm through the stroke. The exported
cycles keep the weapon pointing forward with the elbow lower than the
shoulder on both rigs. [Sword and spear in OpenMW](../assets/armed_swim_20261126/sword-and-spear.webp).

## Swimming at the surface — 2026-11-25

DECIDED / IMPLEMENTED. Unarmed forward swimming in third person uses the
Mixamo `Swimming.fbx` breaststroke on the common and beast skeletons, at both
ordinary and fast speeds. Both hands sweep out and back as the knees draw up,
then the feet push out and come together. The two recorded pulls are folded
onto a single seamless stroke on each native movement clock. Each arm and leg
retains its own captured motion. The native root supplies the trajectory.

The shoulder pivots follow the height of each captured upper arm relative to
the neck, measured along the torso and scaled to the target rig's shoulder
width. This preserves the rise and release during the stroke on both rigs.
The previous rotation-only fit placed the upper arms too close to the ears. TESTED
in OpenMW 0.51 on a female Dunmer and a male Argonian at both speeds and depths.
[In-game shoulder comparison](../assets/mixamo_swimming_20261125/shoulders.jpg) ·
[Before/after measurements](../assets/mixamo_swimming_20261125/shoulders.json).

Underwater, the native torso and head follow the dive. At the surface the
swimmer raises the face, the wrists sweep under the water plane, and the
common rig inclines the kick at the hips to keep the heels submerged. The
sideways and backward surface strokes keep their directional sweeps. Underwater
sideways and backward movement, floating idle and turns use their native poses.
Complementary body and arm masks follow the same underlying native phase and
speed in either depth band.

Looking down 14° during forward swimming yields to the underwater stroke.
Forward travel carries the swimmer down along the native trajectory. On returning
to the surface, a pitch under 8° re-engages the raised pose. The depth band
uses cell water level, instance scale, sex-specific race height and the native
swim-height GMST. Entry allows 2 units below the native surface cap and exit
allows 5. This hysteresis keeps a slight head movement or physics step from
switching strokes repeatedly. Thresholds live in
`movement.surfaceSwimAnimation`.

DECIDED / IMPLEMENTED — 2026-11-28. While swimming forward at the surface
in third person, the player can look straight up and continue travelling
along the waterline. The existing pose raises the face. Upward travel pitch
adds at most 0.25° to that pose at either speed. The remaining angle goes to
the coupled camera. The 360° movement camera already orbits independently.
The same heading applies while drawing or carrying a melee weapon. Stopping,
diving or switching to first person returns pitch control to OpenMW. A save
made while looking up retains the view elevation on load.

TESTED in isolated OpenMW 0.51. At 83° upward gaze a Dunmer and an Argonian
completed both forward strokes unarmed and with a steel spear. In 624 sampled
poses the highest rendering-ray hits on stroking wrists and fingers stayed
at least 1.85 world units below the cell water plane. The closest elbow came
within 0.24 units of it. Ordinary third person and 360° movement both allowed
a downward dive and a steep ascent back to the surface. Checks also covered
first person, stopping and resuming, drawing the spear, reloading an upward
view, and swimming with OpenMW's automatic upward correction disabled.
[The same forward reach before and after](../assets/surface_stroke_20261127/upward-look.webp).

The existing movement owner follows native group choice, phase and speed. The
stroke ends when the swimmer stops. Wading ashore, a full-body hit or switching
to first person releases the swim overlays. Drawing a melee weapon switches
the right arm to the carrying pose above. The cliff-dive entry finishes
before the moving swim stroke can take over. OpenMW controls world movement and
breathing. Requiem's existing swimming costs and armor rules apply. The current
save derives its surface pose from the active swim state on load.

The initial FBX fit was TESTED in OpenMW 0.51 on male and female Dunmer, a male Argonian and a
female Khajiit. All four switched into the captured stroke at both depths
and speeds, resurfaced, returned to floating idle and walked ashore. The
mouth stayed at least 4.48 world units above the cell water plane in 676
settled, level-gaze surface samples. The exported deep limb directions also
match the sampled FBX on both skeletons. [Both depths in OpenMW](../assets/mixamo_swimming_20261125/forward-swimming.webp)
· [Underwater comparison](../assets/mixamo_swimming_20261125/underwater.webp)
· [Surface comparison](../assets/mixamo_swimming_20261125/surface.webp)
· [OpenMW measurements](../assets/mixamo_swimming_20261125/openmw-check.json).

The preceding hand-authored surface stroke was TESTED in OpenMW 0.51 with water shaders and
refraction. Male and female Dunmer, a male Argonian and a female Khajiit
swam at both speeds in all four directions. In 678 settled level-view samples
the mouth stayed at least 4.4 world units above the water plane. Body and arm
clocks matched across 1,282 paired observations. Forward diving, resurfacing
and leaving the water on a bank passed. In the forward clips the wrists trace
a broad oval around 4–8 units below the waterline, and both feet stay submerged.
[In-game preview of both speeds](../assets/surface_swim_20261125/horizontal-stroke.webp) ·
[Updated native measurements](../assets/surface_swim_20261125/lower-stroke-check.json).

The initial November 25 pose used a higher waterline and the original arm motion. It was tested in isolated OpenMW 0.51 on male and female
Dunmer, a male Argonian and a female Khajiit with Robert bodies. All eight
moving strokes activated on each character. Across 717 settled samples, its
mouth landmark stayed at least 11.4 world units above the water plane. A horizontal rendering ray intersected
the face within 3 units of the landmark in 702 samples. Both forward dives,
resurfacing, idle, camera changes and walking up a bank passed. The slow
16° dive was also exercised in the exterior ocean. A frame-by-frame stop on a
male Dunmer and female Khajiit returned the torso to floating idle on the first
observed native idle frame. The two exported skeletons
passed independent geometry, native clock and planar root checks.
[Initial pose measurements](../assets/surface_swim_20261125/openmw-check.json).

## Straight-forward Sprint — 2026-11-24

DECIDED / IMPLEMENTED. PLAYER Sprint requires Run and forward input above the
existing movement dead zone (0.05), with lateral input inside that dead zone.
Either diagonal, pure strafe or backward travel immediately returns the player
to ordinary Run and clears the Sprint speed bonus. Holding Sprint and steering
straight forward again starts the normal acceleration. The native Run binding
and the dedicated Sprint binding use the same rule. Resolved movement actions
also veto sideways/backward input when the 360° camera rotates the actor.
This supersedes the earlier diagonal Sprint policy.

TESTED in isolated OpenMW 0.51 with the Sprint action held for 12 consecutive
direction stages per ordinary Robert body. Both lateral directions and all
four diagonals dropped Sprint and its acceleration from the first simulation
update while Run stayed active. Returning forward started a fresh acceleration.
Thirteen scoped Lua suites passed, including both input bindings, analog drift,
camera-remapped input, Fatigue, training, Charge, takeoff and Sprint pose.

## Running jumps by takeoff direction and unarmed movement audit — 2026-11-24

DECIDED / IMPLEMENTED. A confirmed sheathed running jump uses `requiemjumpforward`
when running straight forward, diagonally forward or directly left or right.
Straight Sprint takeoff also uses this clip. A rearward component beyond the
movement dead zone selects the supplied Mixamo Jump Backward. The last grounded
sample selects the body clip for the entire flight. A lateral takeoff carries
sideways momentum and flows back into Run on level ground while side input is
held. Releasing the launch movement control in flight selects a planted
landing for all eight running directions. A dive still requires straight forward input.
Dedicated diagonal Jog clips remain disabled.

The backward source is cut at zero-based frames 2–22 at 30 fps, with the
highest pelvis at 9 and the first landing toe contact at 14. Robert's soles
are fitted at push-off and through the recovery. Native physics owns all
horizontal travel. Both cameras share the existing drop recoveries.

TESTED in isolated OpenMW 0.51 on the ordinary female and male Robert bodies
with turn-to-movement enabled. Each passed 20 direction/landing cases and
18 additional movement/stance cases. The final sole fit passed six rearward
cases per body, including 96- and 448-unit drops and a midair camera change.
[Ground/air/landing observations](../assets/mixamo_backward_jump_20261124/openmw-check.json)
and [native frames](../assets/mixamo_backward_jump_20261124/openmw-backward.jpg).

The recorded jump audit above predates the rear-diagonal ground Run and
lateral running jump changes. A follow-up isolated OpenMW 0.51 run on each
Robert body verified left and right takeoffs against a forward control.
All three played `requiemjumpforward` and resumed Run on level ground.
Both lateral flights moved only along the side axis. Rear-diagonal Run,
sideways Walk and forward-diagonal release also passed.

DECIDED / IMPLEMENTED / TESTED on 2026-11-24. The sheathed third-person
presenter uses the existing straight Jog Backward profile across the rear arc
through both keyboard diagonals. A follow-up OpenMW 0.51 probe on each ordinary
Robert body observed one Jog start throughout back-left → straight → back-right.
Both diagonals played `requiemjumpback` in flight and resumed `requiemjogback`
after landing. Forward-diagonal Run, pure side Run and rear-diagonal Walk also
passed the ground/air/landing check.

| Action with weapons put away | Presentation in the active humanoid profile |
| --- | --- |
| Standing still or turning slowly in place | Drawn one-handed melee weapons and bows use alternating steps fitted to the equipped stance, including the shield stance. Sheathed turning keeps its native small turn and Requiem quick-turn thresholds. |
| Ground Walk | Forward, sideways and forward-diagonal input select the forward gait. Male forward Walk is deliberately stock, female forward Walk is Requiem. Straight/rear-diagonal backward Walk uses the fitted backward gait for both. |
| Ground Run | Straight forward, forward diagonals and pure sideways use the rotated Requiem Slow Run. Straight backward and both rear diagonals share Jog Backward. Steering between these three directions keeps the same stride. |
| Jump and fall | Standing, walking and all eight running jump directions have Requiem poses. Pure sideways Run shares the forward jump. Unconfirmed ledge falls use the native airborne pose. The landing is selected independently. |
| Sneak | Separate Requiem idle, slow and fast gaits. A stationary jump request while Sneak remained held did not leave the ground in the probe. |
| Swimming | Both speeds and all four directions have a head-up surface variant. Forward travel uses the captured breaststroke at both depths. Other underwater directions, floating idle and turns use native Swim. Drawn melee weapons use a right-hand carry in each case. The cliff dive and its entry into Swim are Requiem. |
| Raised fists | The earlier probe recorded native ready stance, Walk/Run, standing jump and punch. The current [unarmed combat gaits](#шаг-и-бег-в-рукопашной-стойке) replace ground travel. Requiem owns active unarmed Guard. |

Resource/routing audit of the configured data paths also found native hit
reactions, knockdown/knockout, deaths, storm/ambient idles and the native
pick/probe movement used by Requiem security. Levitation has a separate
active Flight Animated provider. Requiem's first-person bank supplies specific
actions such as casting and Guard. The locomotion clips above target the
third-person body. Special idles, injury/death and levitation were audited
by resource and routing. Beast bodies and full-profile save replay were not
part of the native tests.

## Standing up from Sneak

DECIDED / IMPLEMENTED — 2026-12-03. A stationary third-person rise uses the
kneeling entry's `settleBlendSeconds` (0.45 s, sineInOut). OpenMW reads the
rule from the destination KF. The crouch builder therefore writes scoped
rules beside the retail common/beast standing banks and the Requiem bow,
one-handed carry and shield standing banks. The female rig inherits the
ordinary standing idle from the common bank.

If the Sneak control clears while native `idlesneak` still plays under our
kneel, the presenter allows one update for the engine to select standing idle.
Movement, jumping, pausing and first-person view skip that wait. Lua handoff
and KF rule coverage passed automated checks. Visual timing in OpenMW is
UNTESTED.

## Sneak gait routing, reversal threshold and idle blends — 2026-11-24

IMPLEMENTED / TESTED. During a live sheathed Sneak run the controls reported
Run while the legs continued playing native `sneakforward` and `sneakback`.
The presenter required cached options from the native start event. Re-submitting
each active direction once through AnimationController in that session restored
both gait speeds and the fast side steps. The presenter now also accepts a
recognized native Sneak direction already active on the legs and takes its
phase at normal movement priority. Captured options take precedence when available.

A private OpenMW 0.51 probe withheld native Sneak start notifications while
letting those groups play. The old presenter reproduced the stock gait on the
female Robert body. Both Robert bodies passed all nine cases after the fix,
covering slow/fast forward and backward, both fast side steps, ordinary idle,
kneeling idle and raised-fist Run. Each body passed 569 settled leg samples.

DECIDED / IMPLEMENTED / scoped TESTED. The user asks to verify fast Sneak's
source, remove its small moving turns and smooth kneeling idle ↔ locomotion.
Current slow Sneak selects Crouched Walking / Crouch Walk Back / Right (left
mirrored); fast Sneak selects distinct Standing Run Forward / Back / Right
(left mirrored). Native OpenMW confirms `requiemcrouchforward` vs
`requiemcrouchrunforward`, each using observed speed divided by its own stride
velocity. It is not an accelerated slow clip. For both reference Robert bodies,
slow travel97.5 uses rate0.8726 and fast204.78 uses0.8453, with different source
cycles1.0333/0.8667s. No gait pose or travel-speed rebalance in this task.

Central `sourceTurn.sneakRunning.intentAngleDegrees=150` now matches ordinary
Run's near-half-turn policy in the retained0.30s window with400°/s instantaneous
rate gate. Fast45–90° turns keep their loop; rapid near180° still uses the
accepted ordinary Run pivot. Slow Sneak turns stay disabled. Ordinary Walk,
stationary turns and Sprint retain their current policies.

The existing presenter now submits the incoming loop while its outgoing owned
pose still exists, then cancels that old state only after successful playback.
Veto/missing-group paths retain native recovery. Stopping movement settles
straight from the live gait into `requiemcrouchidle`, without an intermediate
native-idle frame; idle breathing starts at phase0 at unit speed. Moving
Walk/Run toggles keep existing foot-contact offsets. Previously disabled
Mixamo crouch-start clips remain disabled.

Scoped owned YAML uses sineInOut0.40s into locomotion from idle/native Sneak
and0.45s into kneeling idle. Artist values are
`crouch_kneeling_trial.json/locomotionBlendSeconds,settleBlendSeconds`;
`build_crouch_walk.blending_rules()` regenerates this YAML without rebuilding
KF. Existing turn rules are retained unchanged. Native smooth animation
transitions must be enabled; the ordinary user profile and private test profile
already have that setting. No global engine setting was changed.

TESTED: two changed Lua files parse; six focused runtime suites cover new
partial/gradual fast-Sneak rejection, retained half-turns, distinct gait clocks,
outgoing-pose availability, direct stop, veto recovery and prior handoffs.
YAML/generator parity, retained turn rules, byte-identical KF banks/source
metadata pass. Both ordinary Robert0.3 bodies in private OpenMW0.51 pass
forward idle/slow/fast entries/stops, live gait switches, Run-held idle,90° non-turns,
left/right half-turns and actual inventory pause/resume. Native F12 transition
stills are inspected; exact live bone/blend-time telemetry is unavailable.
UNTESTED: user visual acceptance on regular terrain and native save replay.
No save schema/migration, localization, registration or dependency change.
[Native recordings, routing and receipts](../assets/sneak_transitions_20261123/README.md).

## Moving-turn selection — 2026-11-22

Historical policy: the fast-Sneak threshold is superseded by the newer section
above. Slow Sneak remains disabled and ordinary Run keeps150° entry.

DECIDED / IMPLEMENTED. The user rejects the slow moving-Sneak turn and asks
ordinary Run to keep only a near-half-turn reversal. Central
`sourceTurn.sneakWalking.enabled=false` disables all slow Sneak turn clips;
continue the existing Sneak Walk loop with normal steering and no turn plant.
The posture-derived KF remains a dormant resource. Do not change kneeling
idle/turns or the accepted moving Sneak Run turn.

`sourceTurn.running.intentAngleDegrees=150` overrides the common20° entry
intent for ordinary Run only. Accumulate signed heading over the existing
`fastTurn.windowSeconds=.30`; retain the common400°/s instantaneous-rate gate.
Thus fast45–90° arcs retain normal Run and a slow180° arc cannot accumulate
into a reversal. Keep the same Run clip, heading bins,0.85s authored tempo,
plant/recovery and existing release/rearm/handoff logic. Ordinary Walk and
fast Sneak keep their common entry policy; the borrowed `running` source in
Sneak Run does not inherit the ordinary Run recipient's new threshold.
Sprint retains its separate150°/0.24s policy.

Extend the same source-turn owner with per-mode enable/entry-angle settings.
Entering disabled Sneak Walk from a fast Sneak turn restores its advancing
recipient loop without waiting for a native gait refresh. No KF/YAML or
metadata regeneration, movement lock, new controller or dependency edit.

TESTED: two changed Lua files parse and six focused runtime/consumer suites
pass. The actual presenter model rejects both-direction45/90/135° Run arcs
and gradual180° Run, suppresses slow Sneak45/90/180/270° turns, preserves fast
Run half-turns and ordinary Walk/fast Sneak90° cases, and covers advancing
loops, phase/heading bins, alternating yaw, pause/side/gait/Sprint handoffs.
UNTESTED: these new entry gates in native OpenMW and user normal-play review.
Earlier native recordings below describe the previous trigger policy.
No save-schema/migration, localization or registration change.

## Sneak Walk turn torso and lumbar curve — 2026-11-22

Historical posture trial: the user subsequently rejects this slow-turn family.
Its resources remain available, but current slow Sneak turns are disabled by
the selection policy above; the following measurements are historical.

DECIDED / IMPLEMENTED / scoped TESTED. The user accepts the ordinary Run turn
in fast Sneak and requests a slow Walk-turn torso shape matching current
Sneak Walk. The initial total-lean-only fit was incomplete: it tilted the
pelvis while retaining ordinary walking's backwards inter-segment spine bends.
The lumbar follow-up now measures three sagittal bends between the native
Pelvis/Spine/Spine1/Spine2/Neck segments of `requiemcrouchforward` and fits their
cycle means (about4.068/14.016/17.392°). Then apply the existing overall lean
fit (mean34.995°) with pre-deformation source foot targets, knee poles and head
gaze. This matches spine shape rather than only the pelvis-to-neck angle.
Retain the1.00s Walk choreography, heading sequence, local arm gesture and unit
tempo. Ordinary Run authoring without that optional reference is bit-exact.

Central `sneakWalking.sourceMode='sneakWalkingBent'` selects `requiemlowwalkturn*`
in the same owner. `sneakRunning.sourceMode='running'` remains user-accepted.
A separate additional KF preserves all accepted shared-bank bytes. Keep the
existing0.08/0.18s entry/return blends and Sneak recipient-clock recovery.
Artist source/reference/spine-shape policy/sampling live in `full_turns.json`;
angles are measured from the accepted gait, not hardcoded gameplay values.
The standalone derivative builder and final full-crouch build step regenerate
the same bank and central metadata. No parallel controller.

TESTED: previous KF fails the new spine-curvature criterion;16 ordinary Robert
body/side/heading cases now differ from reference mean bends by less than0.063°
and hold34.95–35.00° total lean. Original foot XY error stays below0.152 units,
planted-window error below0.007; source gaze/local arm channels, sole clearance
and unclamped legs pass. These are KF/FK/skin measurements, not native bone
telemetry. Parser, deterministic rebuild, generated Lua syntax and six scoped
runtime suites pass. Both ordinary Robert bodies pass private OpenMW0.51
left/right/full/90°/alternating/side/gait returns and actual slow/fast inventory
pauses. Accepted Run metadata/config/shared bank are unchanged.

UNTESTED: user acceptance of the corrected slow shape and remaining source
hip-height/entry-exit fit; terrain, audio and native save replay. No gameplay
balance, save schema/migration, localization, registration or dependency change.
[Current lumbar comparison and native recordings](../assets/movement_transitions_20261122/walk_lumbar/README.md).

## Ordinary Walk/Run turns in moving Sneak — 2026-11-22

The fast source below is user-accepted and remains current. The later slow
derivative above is retained but disabled by the newest user selection policy.

DECIDED / IMPLEMENTED / scoped TESTED as an installed visual trial. The user
rejects the bespoke moving-Sneak turns and asks to try the current ordinary
Walk and ordinary Run turns before adapting them. Central
`sourceTurn.sneakWalking.sourceMode='walking'` selects `requiemwalkturn*`;
`sneakRunning.sourceMode='running'` selects `requiemjogturn*`. Reuse the exact
existing poses, heading bins, 1.00/0.85s durations and unit playback. No KF or
source metadata changed. The previous four-entry/travel-fit Sneak families
remain dormant resources; their travel clock is not used in this trial.

Extend the same owner: capture the incoming recipient Sneak phase and retain
its clock for recovery into the owned slow/fast Sneak loop. Keep logical Sneak,
its speed-plant numbers, native/higher-lane authority, pause and Sprint/direction
handoffs. Explicit existing-style return blends are0.18s Walk /0.14s Run,
mirrored in the YAML generator. No input lock or new controller. Kneeling idle
and its turns, ordinary Walk/Run/Sprint and all KF bytes remain unchanged.

TESTED: syntax, six focused runtime/consumer models, exact KF preservation and
YAML/generator parity. Both ordinary Robert bodies in private OpenMW0.51 use
only the borrowed groups at speed1, with both directions, full/90° turns,
alternating/side/toggle exits, advancing recipient loops and actual slow/fast
inventory pauses. The higher ordinary posture and its join back into low
Sneak intentionally await the user's visual comparison; terrain, audio and
native save replay remain UNTESTED. No balance-number, save-schema/migration,
localization, registration or dependency change.
[Current trial and recordings](../assets/movement_transitions_20261122/borrowed_sources/README.md).

## Travel-aware moving Sneak support — 2026-11-22

SUPERSEDED visual trial: the user rejected its choreography. Current moving
Sneak uses the ordinary-source trial above; evidence below is historical.

DECIDED / IMPLEMENTED / scoped TESTED as a trial. At the user's request,
address world-space sliding first, retaining free steering and the existing
owner. The existing heading bins now also fit backwards ankle travel during
support. Each plant is centered on its planned travel interval; the swing
places the next foot ahead. Export nominal travel/speed from the central
slow/fast plant profile, and drive the source clock by observed forward travel
divided by that authored speed. Project actor position delta into current
native heading: smooth movement retains off-axis momentum after yaw changes,
so API speed alone overcompensated. Opposite10° yaw releases moving Sneak to
its live gait and retains the existing rearm guard. No actor teleport,
input/yaw lock or new owner.

Central `sourceTurn.travelSupport` bounds playback to 0.10–4.00 and sets
`reversalDegrees=10`. Artist
`sneakWalking/sneakRunning.travelSampleFps=120` refines fitted leg keys while
retaining the previous 60 Hz torso/arm keys. Recheck both original Robert
soles after the anatomical travel fit. Preserve the prior nominal 1.15/0.80 s
clocks, speed plants, gait loops, upper-body motion and all unrelated turns;
real playback duration now follows travel speed. Full native-turn direction
is represented by the same existing bins. Changes in steering during support,
entry/exit blending, collision/slopes and partial-turn finishing remain
limitations to measure; this is baked support, not runtime bone IK.

TESTED: six focused runtime/consumer models, parser,128 phase/side/heading/
Robert-body support cases, full-clip joins and420 preserved prior groups.
Both ordinary Robert bodies pass private OpenMW0.51 full/90° turns, opposite-
yaw exits, side/gait toggles, live returns and actual slow/fast inventory
pauses. KF plus native actor-path reconstruction estimates at most0.412 slow /
0.738 fast world-ankle drift in inspected full-turn support windows, versus
15.69 /11.43 before. These are not native bone readbacks or a controlled
percentage comparison. Modelled world support is below0.184 units.

The separate90° finishing, height and arm proposals remain open. Quarter-turn
support still reaches about4 units reconstructed drift and exits mid-clip;
reach fitting can deepen the hips in some fast phase/heading variants.
Slopes/obstacles, arbitrary off-axis travel, audio, native save replay and user
visual acceptance remain UNTESTED. No top-speed, stamina/detection, save schema,
migration, dependency or registration change.
[Current recordings and limits](../assets/movement_transitions_20261122/ground_support/README.md).

## Flowing moving Sneak turns — 2026-11-22

DECIDED / IMPLEMENTED as a trial, superseding the moving-Sneak choreography
below. Keep the existing owner and 1.15 / 0.80 s durations. Select the nearest
of four gait-phase entries, continue live torso/arm motion and use three
connected support steps with continuous body yaw. Authored entry/exit poses
retain the gait's original clearance. Recovery carries that gait clock into
the owned loop, submitted before the turn is cancelled so bank blending has
an outgoing pose. Preserve current direction/native/higher-lane authority.
An inventory interruption retains a one-shot phase recovery in the same owner
until unpause, gated by same cell and free moving Sneak state.

Central `sourceTurn.sneakWalking.entrySeconds=0.12` and
`sneakRunning.entrySeconds=0.08` soften the temporary speed reduction. Existing
50% / 65% plants, recovery times, top speeds and stamina/detection remain.
Artist phases, stance, three-step paths, 60 Hz sampling and pose bridges are
in `full_turns.json`. Previous 420 non-moving-Sneak clips are preserved,
including kneeling idle/turns and ordinary Walk/Run/Sprint.

TESTED: scoped runtime/consumer models, parser, all 16 entry variants on both
ordinary Robert bodies, planted skin/support and carried-gait endpoints.
Private OpenMW 0.51 covers full/90° turns, alternating yaw, side/toggle
interruptions, live returns and actual slow-turn inventory pause on both
bodies. Fast-turn pause is model-covered. Authored mean boundary joint gap
is at most 0.021 units; planted middle-stance ankle drift is below 0.078 units.
These are offline KF measurements; arbitrary runtime entry uses blending.
Normal terrain, footstep audio, native save replay and user acceptance remain
UNTESTED. Separate concurrent Jump work has an unresolved adjacent model
assertion; no full-suite PASS is claimed.
[Recordings and exact scope](../assets/movement_transitions_20261122/sneak_turn_flow/README.md).

KNOWN ISSUE found in follow-up review: the prior planted-ankle test fixes
feet relative to the character origin; the moving actor still translates.
Reconstructing KF ankles with recorded native actor travel estimates about
16 units of drift in a slow-turn support window. This is not a direct native
sole readback. Partial 90° turns also exit around the middle of the 180°
source, bypassing its authored final pose bridge. At the fast quarter-turn
handoff the two unblended source/gait foot poses differ by about 42–47 units;
the native crossfade must absorb that gap. Previous scoped tests confirm
live playback/return and authored full-clip boundaries, not world-locked
support or partial-turn visual continuity. At that audit stage, travel-aware
support, contact-aware partial exits, quieter height changes and turn-specific
arm motion were proposals only; the newer support trial above now implements
the first. The review itself did not change runtime/assets.
[Diagnostic review](../assets/movement_transitions_20261122/sneak_turn_flow/review-audit.json).

## Alternating-turn recovery and moving Sneak turns — 2026-11-22

IMPLEMENTED / scoped TESTED. Continuous left/right yaw could keep a finite
Walk/Run turn alive until its natural stop. After OpenMW auto-disabled it, the
lower lane no longer qualified for the presenter and its captured gait was
not restored. The existing owner now resumes that same gait on natural
completion as well as direction-only cancellation. It preserves the unarmed
heading observer until a quiet interval, so alternating/spinning input cannot
rearm repeated full turns. Native replacement/higher lanes and lifecycle
gates remain authoritative. Sprint's existing completion path passed the
same native sequence and a natural-expiry model; its runtime is unchanged.

DECIDED / IMPLEMENTED as an installed trial: forward Sneak Walk and Sneak Run
now have distinct left/right full turns in the same owner/heading-bin bank.
The shared planted-turn authoring uses each accepted gait's upper-body pose,
a fitted low two-foot stance and sequential lifted steps. Slow turns last
1.15s; fast turns0.80s. Captured `sneakforward` hands back to the existing
slow/fast presenter at a fitted phase. Walk/Run toggles also restore that
unchanged native gait. Idle on one knee and all420 prior groups retain their
poses/timing. Camera/native direction remain free; no input lock or new owner.

Artist values live in `full_turns.json/sneakWalking,sneakRunning`. Central
`sourceTurn` plants target50% speed for0.22s, recovering by0.90s for slow
Sneak;65% for0.14s, recovering by0.62s for fast Sneak. Top speeds, stamina,
detection, existing turn profiles and standing/kneeling idle are unchanged.

TESTED: pre-fix model/native Walk/Run freeze, alternating and natural finite
completion regressions, rearm, both new directions/gaits, side interruption,
slow/fast toggle and prior consumers. Both ordinary Robert bodies pass private
OpenMW0.51 sequences for five gaits, returns and new moving-Sneak handoffs.
Full bank/KF checks,420 preserved groups and both bodies' low stance/skin/
planted soles pass; maximum supporting ankle XY drift0.0087 units offline.
Normal terrain, current-save replay, visual acceptance and footstep audio
remain UNTESTED. [Recordings and receipts](../assets/movement_transitions_20261122/sneak_turns/README.md).

## Leg direction during player jumps — 2026-11-22

DECIDED / IMPLEMENTED. With OpenMW's turn-to-movement option enabled, the
lower body reads lateral input even in midair. A confirmed player jump now
remembers its last grounded movement direction. During flight, horizontal
input retains its live strength and uses that direction. This covers forward,
backward, lateral, diagonal and vertical takeoffs. Mouse look stays free.
At actual ground contact the live direction takes over, subject to the existing
planted landing recovery. Swimming, levitation, hit and knockdown release the
jump direction. Current saves retain it during flight.

The existing movement owner applies the direction after input on render and
simulation updates. Launch velocity and airborne inertia still come from native
physics. A ledge fall without a confirmed jump retains its existing handling.

TESTED in OpenMW 0.51 with movement smoothing and turn-to-movement enabled.
Both ordinary Robert bodies passed 14 cases each, including opposing input
after diagonal and lateral takeoffs, walking, backward movement, sprinting,
input release, free look and a mid-flight camera switch. Native save replay
in midair remains UNTESTED. [Rendered comparison](../assets/walking_jump_20261122/airborne-leg-direction.jpg).

## Stationary hop recovery and jump from a walk — 2026-11-22

DECIDED / IMPLEMENTED for the sheathed player. A jump that begins at rest
holds horizontal movement until the feet settle on landing, including a
forward press made in the air. On level ground the recovery lasts 0.24 s of
simulation time after the feet settle onto the surface. Both cameras share
the same clock. Holding a direction starts the next step automatically.
Releasing it during recovery leaves the player standing. The light clip
follows the original stationary jump into left-foot contact, plants the right
foot and keeps the footprints fixed as the knees straighten.

2026-11-24 — DECIDED / IMPLEMENTED. Releasing the launch movement control in
the air after a sheathed running jump selects the same two-foot landing and
movement lock as a stationary hop. Straight and diagonal forward/backward
jumps track their forward/backward control. Pure side jumps track left or
right. Re-pressing movement in the air queues a return to movement after the
feet settle if the control is still held. Holding the launch control throughout
the jump keeps the moving touchdown on level ground, including when the Run
or Sprint modifier is released. The airborne trajectory follows the takeoff impulse.
Both cameras use the existing recovery clock and the drop thresholds below.

TESTED in isolated OpenMW 0.51 on both ordinary Robert bodies. Twenty cases
per body covered held and released input for all eight directions, releasing
backward while keeping a side key, late release, a midair re-press and a
first-person lateral jump. Horizontal displacement during the planted pose
was zero. The earlier eleven forward-jump cases also covered Sprint,
stationary control and camera switching. Lua tests cover bound movement
actions across camera-relative axis changes and restoring a current midair save.

Landing uses the height lost between the departure support and the landing
surface. Soft recovery lasts 0.80 s for drops from 66 up to but excluding
170 units. The 66-unit threshold is half the approximately 132-unit height
of the reference Robert character and applies to every player. At 170 units
the 58/30 s heavy recovery takes precedence. Both
apply with direction held. The minimum 0.15 s airtime filters small unwitnessed
steps. A confirmed vertical hop still plants if a low ceiling shortens it.

A confirmed walking takeoff selects `requiemjumpwalk` for forward, sideways
and backward input. The knees separate modestly and the
hands stay lower than in the running jump. Native ground contact restores
the actual walking direction when movement continues. Native trajectory,
air-control policy, camera look and sprint-jump tuning retain their owners.

TESTED in OpenMW 0.51 on both ordinary Robert bodies. Forward input held after
stationary takeoff previously gave 50.37 units of grounded travel under the
jump pose in the female baseline. The same test gave zero through unlock on
both bodies and in both views. The test also covered releasing input, switching
view during recovery, three walking directions, running and two ledge heights.
After raising the soft threshold, a separate OpenMW 0.51 check on female Robert
confirmed ordinary contact at 65 units, soft at 66 and 169, and heavy at 170.
The comparison accounts for the one-unit gap between the resting actor and
the collision surface.
Real slopes and native save replay mid-recovery remain UNTESTED.
[Native measurements](../assets/walking_jump_20261122/openmw-check.json) ·
[Walking jump in OpenMW](../assets/walking_jump_20261122/openmw-walking-jump.gif).

## Standing and running jump, planted landing in either view — 2026-11-21

DECIDED / IMPLEMENTED for the player. A confirmed sheathed stationary jump uses
the two-foot takeoff from `Female Basic Locomotion Pack/jump.fbx` on both ordinary
Robert bodies. The grounded anticipation is trimmed so the button responds on the
native takeoff. Straight forward Run/Sprint uses the existing running source
through the next stride (frames 16 / 24 / 31 / 43). During ascent the presenter
uses observed vertical speed to time the apex pose. A downward floor query at
the apex estimates how long to extend the legs. Actual ground contact chooses
the recovery. Native physics, air steering and sprint-jump balance keep their
existing owners.

The November 22 update above supersedes the original peak-height contact
selection. Both perspectives share the simulation-time movement and jump lock.
Looking around stays available.
Switching perspective reveals the body at its current recovery phase or hides
it. Pausing suspends the clock. Current saves retain its remaining duration.
A small forward running jump with continued movement flows through to Run.
Swimming, flight and higher-priority incapacitation keep their previous rules.

TESTED in OpenMW 0.51 on the ordinary male and female Robert bodies. Fourteen
cases covered flat standing/running jumps, a 448-unit drop, first-person-only
soft and heavy contacts, held movement, and both directions of perspective
change during heavy recovery. Horizontal displacement during the planted
clips was zero. Both assets rebuild identically and pass the original Robert
leg-surface check at 241 poses each. Native save replay, normal terrain/slopes
and subjective feel remain UNTESTED. [Native measurements](../assets/mixamo_standing_jump_20261121/openmw-check.json)
· [Standing jump](../assets/mixamo_standing_jump_20261121/openmw-standing.gif)
· [Running jump](../assets/mixamo_standing_jump_20261121/openmw-run.gif).

## Direction-only turn handoff and continuous kneeling torso — 2026-11-21

IMPLEMENTED / scoped TESTED. A side/diagonal input can cancel a forward
Walk/Run source turn without changing the engine's logical gait, so no native
movement refresh follows. The existing source-turn owner now restores its
captured same-gait loop when this direction-only interruption is free and
grounded. A newer native direction or higher action lane retains priority;
pause, Jump, view, cell, water and action gates remain authoritative. No
directional animation selector, parallel controller or movement-policy change.

At the user's additional request the kneeling torso follows one continuous
minimum-jerk half-turn over phases0.10–0.96, replacing separately eased body
segments at each step. The original sequential foot placements, lifts,
duration, one-knee idle and arm pose remain. This smooths the torso across
foot plants rather than making the feet turn as a single motion.

TESTED: pre-fix Lua/native reproduction (Walk/Run left held the idle lane),
56 no-refresh model handoffs and native left/right/forward-diagonal/back/
back-diagonal exits from standing, Walk, Run and kneeling on both original
Robert bodies in private OpenMW0.51 (40 cases). Live movement clocks and
rest return pass. Actual KF/body checks cover support skin, uninterrupted
middle-body rotation and original footstep paths. Normal-play feel, slopes
and current-save replay remain UNTESTED. All322 non-kneeling groups retain
their previous poses/timing, including both ordinary Run and Sprint turns.
[Current evidence](../assets/movement_transitions_20261121/direction_handoff_smooth_kneeling/README.md).

## Shared Sprint-source Run pivot and full kneeling turn — 2026-11-21

DECIDED / IMPLEMENTED as an installed trial. At the user's request ordinary
Run now uses the same imported pivot source as Sprint, replacing Walking
Turn180 as its source. Keep the existing 0.85 s Run duration, centered hips,
16° forward lean and phase-matched Run recovery. Scale foot reach/lift and
arm-swing variation to 0.78. Actual maximum ankle separation is67.04 units
versus82.64 in the unchanged Sprint pivot. The existing Run speed plant,
Sprint permissions and Run→Sprint handoff remain unchanged.

Fast stationary Sneak turns now use the same phase-preserving native-heading
owner as standing turns. A new1.50 s authored half-turn unloads the rear knee,
transfers weight, alternately places both feet, and settles into the exact
accepted one-knee idle. Both directions retain the same kneeling leg; the
accepted idle, relaxed hands, slow45° steps and moving Sneak loops are preserved.
Root-yaw bins keep the clock continuous while camera/native heading remain
free. These replace the earlier post-heading rapid kneeling recovery during
normal enabled source-turn operation. No input lock, collision-root travel,
parallel controller or additional animation registration. Artist settings are
in `full_turns.json`; common triggers remain in the central balance config.

TESTED: both ordinary Robert bodies in private OpenMW0.51, left/right Run and
kneeling turns, live clocks/bin changes, native gait/idle return, slow turns,
continued spin, movement/view interruptions, actual inventory pause and
Run→Sprint. Stationary actor XY travel was0; supporting ankle XY drift was
at most0.023 units in actual KF geometry. Original sole/knee skin clearance,
knee unloading, endpoint return, forward Run lean and224 preserved prior groups
pass. Normal terrain/current-save replay and subjective acceptance remain
UNTESTED. [Paired recordings and receipts](../assets/movement_transitions_20261121/run_kneeling_refinement/README.md).

## Turn → Sprint handoff and posture — 2026-11-21

IMPLEMENTED / scoped TESTED. Releasing a finite turn could leave an idle/empty
body lane while native logical Run stayed unchanged and emitted no Run refresh.
The existing Sprint presenter now adopts an already authorized request from
idle/empty/native-turn lanes and uses an explicitly infinite movement loop.
First person, higher actions and common permission/resource/Walk gates retain
authority. No input or gameplay-policy change.

At the user's request, Walk turns calibrate the real Robert sole basis and
softly cap supporting heel pitch at12° (57.79°→12.06° measured). Run turns
retain16° forward lean against Slow Run mean16.39°; the prior turn averaged
4.09° backward. Hip-axis tilt preserves foot targets via fixed-length IK and
retains head gaze. Artist values are `full_turns.json` / `walking.soleFit` and
`running.forwardLeanDegrees`. Centering, clip timing/plant and balance stay
unchanged.

TESTED: pre-fix native/model reproduction and both original Robert bodies in
private OpenMW0.51. Early/late right/left requests, standing/Walk/Run handoffs,
live clocks, FP return and inventory pause/resume pass. Posture/skin/heading
checks and126 unaffected-group preservation pass. Normal terrain, subjective
acceptance and current-save replay remain UNTESTED.
[Current evidence](../assets/movement_transitions_20261121/sprint_handoff_posture/README.md).

## Centered Walk and separate ordinary Run turn — 2026-11-21

Historical Run source: the shared Sprint-source refinement above supersedes
its Walking Turn180 source; centering, runtime gates and plant remain current.

DECIDED / IMPLEMENTED. Remove the residual planar hip arc from moving source
turns. The prior Walk clip retained26.412 units after linear endpoint removal;
visual-yaw compensation swept it sideways. Walk/Run now keep the hip center
over the native actor while retaining vertical weight transfer and footwork.
Native movement, camera and input authority are unchanged.

Ordinary Run gets `requiemjogturn*`: Walking Turn180/reflection at0.85s with
0.85 step and swing-height scales. Maximum ankle separation is41.70 units,
versus82.64 in the retained broad Sprint clip. `requiemrunpivot*` is now
Sprint-only. The existing movement owner injects its Sprint request/state/tail
query into the existing source presenter. Sprint interrupts ordinary Run
presentation; returning to Run releases the Sprint pivot. Recovery matches
the installed Slow Run phase. Central `sourceTurn.running` plant:65% speed
for0.18s, recovering by0.65s. Walk plant, top speeds/costs and the prohibition
of Sprint from Walk remain unchanged. Artist profile is `full_turns.json`.

TESTED on both original Robert bodies in private OpenMW0.51: both directions
of Walk/Run/Sprint, exclusive families, live phase/native gait return,
Sprint→Run, Run→Walk and inventory pause. Geometry/model checks pass, including
centered hips, foot surfaces and126 preserved previous groups. No new strings,
registration or save schema. User acceptance, normal terrain/manual steering
and current-save replay remain UNTESTED.
[Recordings and measurements](../assets/movement_transitions_20261121/turn_refinement/README.md).

## Full-source standing and walking turns — 2026-11-21

Standing/Walk baseline; the centered moving turn and added ordinary Run family
above are the current refinement.

DECIDED / IMPLEMENTED as an interruptible, sheathed PLAYER third-person trial.
Use Right Turn and its reflection for standing, preserving the source's
1.633 s full-turn timing. Use Walking Turn 180 and its reflection for the
1.00 s walking reversal. The supplied Left Turn remains a shorter reference.
This supersedes the earlier standing finishing-step trial below; accepted
kneeling presentation and moving Sneak loops remain unchanged.

The existing crouch presenter observes rapid native yaw: 20° at 400°/s starts
the source footwork while the camera/input retain immediate native authority.
Only the visible body follows the source turn. Phase-preserving 5° root-yaw
variants compensate native heading, up to 240°, with at most 2.5° quantization.
They add no collision-root travel, camera changes or input lock. Full yaw is
factored onto one root before endpoint blending to avoid duplicate rotation.
Partial fast arcs finish when the source reaches the observed heading within
3° after 0.05 s steady input. Steady 0.20 s rearms; after confirming 145°,
another 70° releases a continued spin. Slow arcs keep normal footwork.

The walking plant targets 40% walk speed for 0.30 s and recovers by 0.80 s.
Actual motion remains native, including smoothing/collision. Ending a walking
turn restores a foot-pose-matched phase of the male native/female installed
Walk. Run, stopping/starting, jump, mode/view/action, pause, cell, ground and
water changes release the clip. Runtime values are in
`movement.crouchWalkAnimation.sourceTurn` and existing `fastTurn`; authoring
is in `full_turns.json`, with generated phase/heading metadata. New KF/YAML/Lua
use the existing owner and package directories, with no new registration.

The user additionally forbids ordinary Sprint from Walk. The shared Sprint
request policy now requires `controls.run=true` for both custom and native
Run-action bindings. Existing explicit Charge authority, Sprint speeds/costs
and backward restrictions remain unchanged. No new UI strings or save schema.

TESTED on both original Robert bodies in private OpenMW 0.51: both turn
directions/gaits, clock-preserving variants, native gait return, slow/spin/
partial cases, Run interruption, first-person exclusion, actual inventory pause,
and held Sprint while Walk/Run/Walk. Bank tests verify monotonic full turns,
all variant clocks and both foot surfaces; previous accepted clips are preserved.
View/action/cell/ground cleanup and public-hook veto also have model coverage.
Normal terrain, current-save replay and manual foot/transition feel remain
UNTESTED. [Native recordings and evidence](../assets/movement_transitions_20261121/source_turns/README.md).

## Rapid stationary half-turn recovery — 2026-11-21

Earlier trial: its standing and kneeling variants are superseded by the
full-source sections above; retained only when source turns are disabled. Originally DECIDED /
IMPLEMENTED as a sheathed PLAYER third-person trial. The user
requests a distinct animation for a fast large turn, both standing and
waiting on one knee. The existing crouch presenter now observes native
stationary heading in both stances. A change of at least 145° in 0.30 s
selects the matching left/right recovery. Slow turns retain native standing
footwork or the accepted small kneeling steps.

The standing recovery has a wider weight transfer and two larger steps over
0.58 s. The kneeling recovery raises the pelvis by 14 units, unloads the knee,
repositions both feet and settles back over 0.72 s. The clips supply the
finishing footwork after the heading change. Their actor-root heading stays
fixed. Native heading, camera and movement input continue to own control.
New movement, Jump, view, stance, pause, water, loss of ground, cell and a
higher-priority action release presentation. Native standing turn refreshes
are deferred while the finite recovery owns the body.

The trigger requires 0.20 s of steady heading before rearming. Continued
turning by another 70° releases the active recovery. This prevents continuous
spinning from replaying full turn clips. Runtime parameters are in
`movement.crouchWalkAnimation.fastTurn`. The existing crouch authoring profile
contains the two rapid pose profiles. All 24 prior groups and their relative
markers pass the preservation comparison.

TESTED in a private OpenMW 0.51 level cell on both original Robert bodies.
Left/right half-turns in both stances each selected one matching clip; gradual
turns retained their normal presentation. Continuous spins played one rapid
clip, and stationary displacement stayed below 0.02 units. Movement and camera
interruptions passed. Opening native inventory actually paused the world and
left native idle active. Both actors resumed normally after closing it.
Focused models cover rearm, wrapping, jitter, action/cell cleanup and a public
hook veto. Visible-foot contact, endpoint and fixed-heading checks pass on
both raw body exports. Normal-terrain/current-save feel awaits manual review.
[Native recordings and measurements](../assets/movement_transitions_20261121/idle_reversal/README.md).

## Supplied full-turn source review — 2026-11-21

Initial AUDITED / PROPOSED review; now implemented by the full-source section
above. The user identifies `Right
Turn.fbx` as the intended style: the weight transfer and steps perform the
turn itself. It spans about 175° over 1.63 s. The supplied `Left Turn.fbx`
is shorter (0.93 s, about 123°), so it is not an exact half-turn partner;
mirroring Right Turn is a candidate for a matching left variant. The additionally
supplied `Walking Turn 180.fbx` spans 180° over 1.00 s and is a candidate for
walk reversals with fitted entry/exit foot phases and travel.

Full-source offline previews were reviewed on both original Robert bodies.
At the time of this initial review the rapid-recovery trial was unchanged. Adapting these
sources requires synchronizing their visible yaw with native heading, rather
than adding their rotation after the native turn. No movement/input lock is
decided here. The accepted one-knee idle remains separate. Source contact,
native synchronization and gameplay acceptance remain UNTESTED.
[Previews, provenance and measurements](../assets/movement_transitions_20261121/turn_source_review/README.md).

## Kneeling Sneak idle and planted turns — 2026-11-21

DECIDED / IMPLEMENTED as a sheathed PLAYER third-person trial. The user
requests an idle supported by one knee and visible footwork during stationary
heading changes, using Pretty Combat Animations SE Style 01 as the reference.
The final rear leg follows the reference's outward knee and inward/backward
shin. The raised heel and rearward toes replace the initially over-flexed ankle.
The Robert pose is authored at native limb lengths. PCA files were read for
reference in the downloaded copy. Its mod files remain read-only.

At the user's request, the current arm revision moves both elbows back,
places the left wrist beside the leading leg and the right wrist behind the
hip, and turns both palms toward the body. Forearm pronation retains the
native wrist alignment. Finger flexion is 55% of the ordinary idle curl.
Hand targets, elbow poles and finger curl are authoring settings in the same
pose profile. TESTED on both original Robert bodies in OpenMW, at rest and
during stationary turning. The existing lower-body and torso tracks, markers
and all 16 moving loops pass the preservation comparison.
[Arm comparison](../assets/crouch_walk_20261120/README.md#relaxed-arms-in-kneeling-idle).

The owned idle has a 3.6 s breathing cycle, 0.45° chest movement, a planted
front foot, rear toes and knee. The stationary turn first lifts/repositions the
rear leg and then the front foot. Its 0.70 s authored step spans 45°. The
existing crouch presenter observes native heading, starting after 10° of
accumulated rotation. It scales playback between 0.8 and 2.8, completes a
finite step after input stops, and returns to the kneeling idle. Heading,
position and movement input remain with the engine. Camera, stance, pause,
ground, water and cell changes release presentation through the existing owner.

Gameplay tuning lives in `movement.crouchWalkAnimation.turn`. Pose and contact
values live in `tools/animation_assets/crouch_kneeling_trial.json`. The eight
moving clips and their compensated lateral loop samples retain their accepted
poses and cadence. The optional crouch entrances remain disabled.

TESTED on both original Robert bodies in a private OpenMW 0.51 level cell.
Both 90° turns used two steps and a quick 180° turn used three. Each returned
to idle. Stationary world displacement remained under 0.02 units. Forward,
lateral and fast Sneak, standing, first-person and drawn-weapon changes were
exercised. The idle started once per stop. Visible skin contact and the rear
ankle direction pass on both original bodies. Inventory, interruptions and
cell-change lifecycle have focused model coverage. Current-save playback,
slopes and visual acceptance during normal play remain UNTESTED.
[In-game views, playback and measurements](../assets/crouch_walk_20261120/README.md#kneeling-idle-and-turns).

## Sprint braking, reversal and ground contact — 2026-11-21

DECIDED / IMPLEMENTED for the sheathed player in third person. During a fast
forward Sprint reversal the actor keeps steering. The movement owner targets
30% speed during the first 0.12 s of the plant and eases back to full speed
by 0.30 s. The authored root adds zero hip-heading change. Continued turning
another 65° releases the clip. A new reversal needs a steady heading for
0.22 s. The existing 150° / 0.24 s and observed ground travel gates still apply.

Sprint braking needs at least 90 units/s of observed forward sprint travel
(0.12 s smoothing). Releasing movement plays the 0.60 s stop. Releasing
Sprint first gives another 0.28 s to release forward. Continued movement
after that window returns to normal gait. New input interrupts braking.
The lateral and rear crouch entrances are disabled by
`movement.crouchWalkAnimation.playStarts`. All directions enter their
existing walk/run loops directly. The stationary crouch remains active.

The November 21 trial measured the descent from the apex. The current
[stationary and walking jump rules](#stationary-hop-recovery-and-jump-from-a-walk--2026-11-22)
select planted recovery using the departure and arrival support heights.
A low running jump with continued input keeps its moving recovery.

TESTED in OpenMW 0.51 on ordinary female and male Robert bodies. Both orders of
sprint release played a single brake. A continuous full mouse-equivalent turn
played one pivot and resumed Run. Crouch starts entered at the loop marker.
A stationary jump triggered the soft clip. A 448-unit descent triggered the
heavy clip, and continuing forward returned to Run. Slopes and visual feel in
the user's normal playthrough remain UNTESTED.
[Native measurements](../assets/movement_transitions_20261121/openmw-contact-check.json)
· [Gallery and controls](../assets/movement_transitions_20261121/index.html#game).

## Limited sprint jump — 2026-11-21

DECIDED / IMPLEMENTED as the current PLAYER trial. The ordinary moving jump
provides the base trajectory. A grounded sprint contributes 20% of the approach
speed above the ordinary horizontal launch speed. The jump owner rounds that
gain to the nearest whole native Jump point, then caps it at the largest whole
point within 1.65 times the ordinary calculated apex. A short approach may
therefore give a smaller bonus or none at all. OpenMW still supplies the launch
angle, inertia, gravity and collisions. The existing exclusions for magical
Jump, next-jump charges, mobility and other jump-height effects apply.

Settings are `movement.sprintJump.enabled`, `extraSpeedShare` and
`maxHeightMultiplier`. This replaces the full-speed trial, which reached
634–638 units of range and an apex of 163–164 on the test floor.

TESTED on an isolated level floor in OpenMW 0.51 with the ordinary male and
female Robert bodies and the project's GMSTs. Ordinary Run covered 141–144
units at an apex of 37. A 0.59 s sprint approach covered 172–173 at an apex
of 46. Full sprint covered 220–222 at an apex of 57 and spent 0.87 s in the
air. Slopes, uneven landing elevations and normal-profile feel await manual
review. [Previous and current trajectories](../assets/movement_transitions_20261121/openmw-sprint-jump-check.json).

## Sheathed crouch Walk, Run and stationary pose — 2026-11-21

DECIDED / IMPLEMENTED as a PLAYER third-person trial on the ordinary humanoid
skeleton. Both sexes use the kneeling idle described above, Crouched Walking forward,
Crouch Walk Back rearward and Crouch Walk Right laterally. Left mirrors right.
The idle applies with either Run toggle while stationary. Moving with Run
selects Standing Run Forward, Back or Right. Fast Sneak left uses the right
source reflected across the character's midline. Diagonals follow the native
forward/back choice.
For pure side inputs the presenter selects the lateral step, compensating the
engine's sheathed turn when its active group is forward/back.

IMPLEMENTED / TESTED as a lateral trial. Both fast side steps now have a
195-unit stride, matching torso lean, opposite shoulder turns and swapped
foot contacts. Original male and female Robert were checked with sheathed
auto-turn, and the male body was also checked with auto-turn disabled.
[Comparison in OpenMW](../assets/crouch_walk_20261120/README.md#mirrored-left-fast-sneak).

IMPLEMENTED / TESTED on both ordinary Robert bodies. During lateral fast
Sneak the planted foot holds its position on both ground axes while the toes
roll through push-off. The two footstep markers use the fitted sole contact.
Walk-to-run phase offsets are 0.044262 for right and 0.060248 for left.
The user reports that lateral fast Sneak looks better with this foot placement.
[Support measurements and playback](../assets/crouch_walk_20261120/README.md#lateral-foot-support).

DECIDED / IMPLEMENTED as a speed trial. Grounded PLAYER Sneak + Run scales the
existing movement target by `movement.sneakRunSpeedScale = 1.40` in all
directions. Camera and equipment affect presentation independently of speed.
For the reference character, OpenMW reports 97.5 for slow Sneak, 204.75
for fast Sneak (previously 146.25) and 245.5 for ordinary forward Run at
cruising speed. Each fast clip follows measured actor speed divided by its
own stride velocity. Switching gait carries the left-foot contact phase.
The forward clip uses a 15% shorter root stride. At the same forward speed,
successive steps are on average 0.51 s apart
(previously 0.60 s). Grounded PLAYER Sneak + Run shares the ordinary rearward
direction scale. Reference speeds are 143 straight back and 161 diagonally
back, compared with 172 for ordinary straight-back Run. TESTED in OpenMW
0.51 on both ordinary Robert bodies.

DECIDED / IMPLEMENTED as a landing trial for forward fast Sneak, including
forward diagonals. The lead sole comes down earlier, the hips sit four
native units lower and the loaded knee bends more. The feet still have a
brief flight interval. Maximum clearance under the lower sole is 9.6 units.
Footstep cues and the forward gait-switch phase follow the new contact.
TESTED on both ordinary Robert bodies on a flat OpenMW floor.
[In-game comparison and measurements](../assets/crouch_walk_20261120/README.md#softer-forward-landing).

DECIDED / IMPLEMENTED as a posture trial. Each fast Sneak clip lifts the
chest slightly above the hips and keeps the gaze close to its source angle.
The latest revision reduces mean torso lean by a further 2.7–2.9° across
the four directions. Forward travel now averages 37.1° from vertical.
TESTED in OpenMW 0.51 on both ordinary Robert bodies.
[Same-phase comparison](../assets/crouch_walk_20261120/README.md#fast-sneak-posture).

Earlier 2026-11-21 trial, superseded by the kneeling idle above. The stationary pose kept the source crouch
depth. Both arms hang with bent elbows and relaxed fingers. The left hand
rests beside the leading knee, the right beside the hip. The chest rises
slightly above the original pose. TESTED in OpenMW on both ordinary Robert
bodies. [Front and profile views](../assets/crouch_walk_20261120/README.md#relaxed-stationary-pose).

The movement owner follows the native lower-body group. Moving clips inherit
the native mask and priority. While stationary, the presenter layers the pose
over the live native `idlesneak` at `PRIORITY.SwimIdle`, below Jump and
Movement. A native idle already active when the presenter starts is sufficient.
The existing controls and detection rules apply to both gaits. The kneeling idle
is lower than the forward source. The transition follows the
user's OpenMW animation blending settings.
TESTED on both original Robert bodies in OpenMW 0.51, including one uninterrupted
idle per stop. A replay of the normal profile on a copied save also confirmed
the visible pose after a step and its return after switching camera.
[Scope and in-game frames](../assets/crouch_walk_20261120/README.md).

## Standard male forward Walk — 2026-11-20

DECIDED / IMPLEMENTED as a trial. Male humanoids use the original Morrowind
third-person `walkforward`. The Requiem forward Walking FBX with fitted arms
is installed only in the female bank. Both sexes use the existing Walking
Backward clip. Walk speed still comes from the same movement settings.
TESTED in OpenMW 0.51 on original Robert during forward Walk, return from Run,
backward Walk and Stop. Full-profile visual acceptance is pending.
[Male playback](../assets/walking_stock_male_20261120/native_male.json) · [Female playback](../assets/walking_stock_male_20261120/native_female.json).

## Earlier forward Walk arm swing and male step width trial — 2026-11-20

DECIDED / IMPLEMENTED / INSTALLED TRIAL. Keep the same Walking FBX, cadence,
sole fit and shoulder height. Both banks bring the forearms closer to the hips
and partially balance the two arm swings by sampling the opposite half-step.
The male bank additionally moves each ankle target two native units outward
with the existing fixed-length leg solver. The female bank keeps the previous
lower-body tracks. This supersedes the identical-bank requirement for forward
Walk only. [Comparison and verification](../assets/walking_arm_swing_20261120/README.md).

## Forward Walk foot direction after toe-off — 2026-11-20

IMPLEMENTED / INSTALLED TRIAL. During forward Walk, use the foot's horizontal
transverse axis for the authored heel/forefoot pitch fit. The previous fit
inferred that axis from the direction of the toes. When the lifted foot
pointed steeply down, that direction reversed in horizontal projection and
the fit bent the foot farther back. The new axis follows the width of the
foot throughout the cycle. The heel can still lift and the toes point down
as the trailing leg starts its swing. The authored stride and timing match
the previous clip. The backward Walk profile retains its own fit.

TESTED on original Robert male/female skin and in isolated OpenMW playback.
Full-profile visual acceptance and actual foot sliding on terrain are UNTESTED.
[Side comparison, measurements and native checks](../assets/walking_swing_20261120/README.md).

## Forward jumps from a bank into swimmable water — 2026-11-25

DECIDED / IMPLEMENTED / TESTED. A confirmed unarmed forward jump while
walking, running or sprinting can select Run To Dive from a bank at the
waterline, a partly submerged ledge or a high cliff. The former 128-unit
takeoff height, 192-unit depth and 0.60-second remaining-flight exclusions
are superseded. The projected entry must clear the bank and obstacles across
the existing footprint. Accidental falls, sideways jumps, drawn weapons,
Sneak, Slowfall and Water Walking keep their previous handling.

Dive and surface swimming share the feet-to-waterline threshold for the stock
player rigs: `movement.swimRigHeight` (133) times instance scale, race/sex
height and `fSwimHeightScale`. The bed must be strictly deeper than this
distance plus the engine's one-unit standing offset. For a scale-one Dunmer
with the default GMST the required bed depth is just over 120.7 units.
[OpenMW swimming test](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwworld/worldimp.cpp#L1932-L1963).

Short jumps enter the clip partway through its wind-up. The 0.60 seconds in
`dive.minimumPlaybackSeconds` now limit playback speed only. If the physics
solver reports ground for one tick over a swimmable bed, the existing jump
owner holds the entry pose for native Swim and plays the normal 0.45-second
bridge. True wading contact returns to ground movement.

TESTED in isolated OpenMW 0.51. Male and female Dunmer dived from a level
bank into 122 units of water, from an eight-unit bank into 121.5, and waded
at 119. At 122 units a male Altmer waded. At 136 he dived, including from
a bank four units below the surface. Walking and running entries, dry land,
accidental falls, high cliffs and the return to swimming were also exercised.
[Native observations for all 19 cases](../assets/water_dive_20261125/openmw-check.json).

## Lower cliff Dive, surface transition and native air control — 2026-11-20

DECIDED / IMPLEMENTED / INSTALLED TRIAL. After manually confirming the original
Dive works, the user requests half the required takeoff height, a smoother
Dive→Swim transition and no change of movement direction during a jump.

At this stage `movement.runningJumpAnimation.dive.minimumDrop` was 128 (previously 256).
The related minimum remaining air time is0.60s (previously0.80); the existing
owner may speed up the non-cyclic airborne clip to reach its entry pose within
the predicted remaining time. The 192-unit depth applied until the November 25 bank-entry revision.

On actual native Swim entry, the same presenter selects a0.45s authored bridge
from the held head-first endpoint to the matching native Swim cycle. Eleven
unique common-Robert bridge groups cover moving/idle/turn families; stock Swim
assets are not overridden. Native physics' Swimming flag can precede its
animation event; retain the entry pose briefly until that event. Preserve the
moving Swim's companion idle underneath. Resume the native cycle at the
bridge's exact end phase, including idle's start/stop fallback. Direction/stance,
hit, ground, cell, first-person and current-load/inactive transitions release
the owned presentation. No underwater steering, camera or physics lock.

Air steering is a native policy, compiled from `movement.nativeAirControl`
by `tools/build_movement_gmsts.py`: `fJumpMoveBase=0`, `fJumpMoveMult=0` in
Requiem's main addon. OpenMW's grounded takeoff still creates world-space
inertia and native gravity/collision remain authoritative; airborne control
input contributes no extra velocity. Turning/looking cannot steer the flight.
This affects native airborne ground actors, including ledge falls and NPCs;
ground/swimming/flying branches retain control. Requiem now filters airborne
player input for [leg direction](#leg-direction-during-player-jumps--2026-11-22).
Removing air steering also removes its former extra
horizontal contribution, so jump range follows launch inertia. No cost/height,
save schema or migration change; native current-save flight remains native.

TESTED bounded: central GMST build/idempotence and unrelated-record/RU/EN
preservation;11 actual bridge track sets with exact Dive entry/native phase
endpoints, normalized finite120Hz samples/fixed planar root; parser;
3 Lua syntax checks and11 focused movement/presenter/consumer models.
PARTIAL native TESTED: unmodified OpenMW0.51, both original Robert sexes,
eight private cases each:128-unit/high cliffs, moving/idle Swim, Swim direction,
FP→TP, shallow exclusion, standing and moving jumps with opposing input and
actual yaw rotation. Full-profile/current-save/equipment/natural-terrain and
new surface-animation user acceptance remain UNTESTED. Restart OpenMW fully.
[Current evidence and reproduction](../assets/dive_surface_air_control_20261120/README.md).

## Confirmed cliff jump into water: Run To Dive — 2026-11-20

DECIDED / IMPLEMENTED / INSTALLED TRIAL, NOT FINAL. User supplies
`Run To Dive.fbx` and requests a dive when PLAYER jumps from a height into
water. Extend the existing `running_jump_animation.lua` owner; no second
input/animation/physics controller or registration. A native Acrobatics_Jump
witness, forward input and unarmed stance may select the shared Robert dive
for Walk/Run/Sprint. Accidental ledge falls cannot arm it. Native Jump remains
alive beneath Movement5; first-person keeps native arms and can resume the
elapsed body phase on third-person return.

Read-only observed velocity predicts a ballistic water entry using existing
fall-damage gravity. Require takeoff height at least128units above water
(supersedes the original256-unit trial),
depth at least192 across a small footprint, sufficient remaining air time,
and an unobstructed sampled arc. Cell water flags alone do not qualify.
Retain the confirmed flight for up to30s, so very high cliffs can select Dive
later when water enters the four-second prediction horizon; the initial jump
witness must still be consumed within0.25s.
Shallow/dry/error/blocked cases keep ordinary presentation. Slowfall,
Levitate, Water Walking, combat stance and existing movement locks exclude
Dive. Recheck the target during flight; lost eligibility releases to native
Jump. Native Swim/ground/hit/death/cell/load/inactive cleanup releases the
owned pose. Existing exterior-cell changes also end this transient pose;
cross-cell dive continuity is not implemented by this trial.

Central settings: `movement.runningJumpAnimation.dive`. Accumulate observed
motion over at least0.02s instead of replacing every sub-window sample:
the initial sampler failed at high native FPS. Do not write controls,
velocity, jump height/distance, costs, XP, gravity or fall damage. No new save
state/migration; existing current-load pose reset remains.

Retarget source12–36 at30fps to unique `requiemdive`, common bank only.
Freeze authored root XYZ travel, align the takeoff sole once and use native
swimming finger curves. Native flight owns all world travel. Play start→land
once, hold its head-first endpoint, then yield to Swim. Original Robert
male/female share the clip; existing locomotion assets remain exact.

TESTED bounded: deterministic non-cyclic KF/source directions/constant root,
121 original-body leg poses per sex, parser;11 scoped Lua models including
30/60/144/1000FPS selection and legacy Jump/Sprint/ramp/fall consumers.
PARTIAL native TESTED: both original Robert PLAYER sexes in five private
cases, high/deep Jump→Dive→Swim, shallow/dry/fall exclusions and FP→TP recovery;
advancing clocks, no retained Dive in Swim, no engine/Lua errors. Native art,
full-profile/current-save/equipment, natural terrain and cell boundaries remain
UNTESTED. Restart OpenMW fully.
[Source, configuration, model/native evidence and limits](../assets/run_to_dive_20261120/README.md).

## Forward Walking arm/body clearance — 2026-11-20

DECIDED / IMPLEMENTED / INSTALLED TRIAL. User reports arms passing through
the body after shoulder lowering. Reproduced on original Robert male/female:
the12°clavicle correction also rotated the arm swing inward. Keep the lowered
clavicles and use the existing native-KF builder's opt-in18°upper-arm abduction
in the moving torso frame. Only the two UpperArm rotation tracks change from
the previous installed Walking; root/legs/feet, cues/cycle, clavicles and
local elbow/wrist/finger motion remain exact. Central art profile owns the
angle. Identical forward KFs replace common/female copies. Backward Walking,
Run/Sprint/jump, production Lua and gameplay balance remain unchanged.

TESTED bounded: expanded actual-skin checks include upper arms beyond their
proximal25%attachment seam, forearms/wrists/hands against chest/neck/pelvis
and thighs/knees. The prior chest-only test missed this region. Prior clip
has contacts in61/61 sampled poses per original sex; final clip has0/61.
Keep this failing control and require absolute zero sampled contacts rather
than only comparing newly intersecting frames. Exact18°rotation, unchanged
other channels,241-pose forward/backward leg/sole checks, installed identity,
Run/Sprint regressions and native parser pass. Original-body front comparisons
inspected. Native visual/equipment/continuous collision and user acceptance
remain UNTESTED; no new native run is implied. Restart OpenMW fully.
[Reproduction, corrected comparisons and coverage](../assets/walking_arm_clearance_20261120/README.md).

## Walking shoulders and backward step — 2026-11-20

DECIDED / IMPLEMENTED / INSTALLED TRIAL, NOT FINAL. User rejects raised
shoulders in forward Walking and supplies `Walking Backward.fbx` for backward
Walk. The existing clavicle-only authoring correction lowers forward shoulders
by12°; it preserves every leg/root/foot-fit track and relative arm swing.
Backward source shoulders are already near the corrected forward posture;
keep their source orientation rather than applying the same depression twice.

Add native `walkback` through the existing importer/KF builder and original
shared Robert rig, with37/30s source cycle, native backward finger grip and
negative-Y travel. Extend the common sole-support fit to use signed travel
so backward support selects the stationary foot, not its swing. Forward foot
fit remains byte-identical when the shoulder correction is disabled. Retain
the8°swing clearance/ground support recipe in both central Walking profiles.

Both sexes receive identical clips in common/female banks: update
`zz_requiem_walk.kf`, add `zz_requiem_walkback.kf`. No new Lua movement owner,
native direction override, diagonal clips, first-person replacement or balance
change. Backward KF velocity93.7892 scales to the existing Walk speed130;
the engine therefore plays it about1.386×source time (roughly0.890s cycle).
Do not claim exact source cadence at a different gameplay speed.

TESTED bounded: deterministic four installed resources; actual12°shoulder
change/only two clavicle tracks, unchanged forward foot/rhythm reference;
241 original-body leg/sole poses per sex and direction,12 sampled arm/chest
poses, signed travel/source/grip/loop checks, accepted Run/Sprint regression,
eight protected runtime/config hashes and native parser. Offline front
before/after and backward side inspected. PARTIAL native TESTED: both original
Robert PLAYER sexes pass forward/backward Walk, direction reversals, Run,
Stop→Idle and backward FP→TP with advancing correct clocks and no engine/Lua
errors. Native foot/shoulder visual capture, full profile/current save, NPCs,
gear/terrain and final user acceptance remain UNTESTED. Full restart required.
[Current comparisons, hashes and limits](../assets/walking_refinement_20261120/README.md).

## Walking FBX and full-sole support trial — 2026-11-20

Initial foot-support pass; current shoulder/backward additions are above.

DECIDED / IMPLEMENTED / INSTALLED TRIAL, NOT FINAL. Use the supplied
`Walking.fbx` for native third-person `walkforward`, shared between sexes on
the unchanged original Robert rig. Keep its29/30s cycle, horizontal stride,
leg width/knee/arm motion and native Walk finger grip. Existing neutral Walk
speed130, Run/Sprint/jump, disabled diagonal Jog policy and movement owners
are unchanged. The native clip velocity131.4984 gives about0.989 playback
rate at neutral Walk, close to source cadence without a gameplay-speed edit.

User reports toe walking. Actual weighted Robert sole patches confirm raised
heels in the initial transfer despite a grounded forefoot. The existing KF
builder now offers opt-in sole-basis pitch calibration, smooth heel/forefoot
levelling during midstance,8°swing dorsiflexion and per-frame visual root-Z
support. Preserve natural heel rise at toe-off. Only two Foot rotation tracks
and visual root Z differ from the unplanted transfer; other local pose tracks
and horizontal travel remain exact. Art parameters live in
`tools/animation_assets/mixamo_walking_trial.json`; no runtime IK/owner is added.

Install identical bytes in both `Animations/xbase_anim/zz_requiem_walk.kf`
and `Animations/xbase_anim_female/zz_requiem_walk.kf`: OpenMW's later female
source otherwise restores stock Walking. These are two delivery paths for
the same clip; the rejected separate female locomotion pack stays absent.
First-person, backward/side Walk and beast banks are not replaced.

TESTED bounded: deterministic dual-bank identity, finite/closed tracks,
source cadence/other-bone fidelity, native Walk grip/markers,241 skin poses
per original sex with no leg intersections, midstance heel/forefoot difference
below0.0016native units and sole minimum within0.0008 of the floor. The old
toe-only candidate fails the heel check. Shared shoulders, jump and furniture
authoring regressions and OpenMW parser pass. Before/after side and male-front
offline previews inspected; they are not gameplay captures.

PARTIAL native TESTED: private OpenMW0.51 PLAYER probes on each original sex
pass Walk→Run→Walk, Stop→Idle and FP→TP, correct source keys and advancing
clock with no engine/Lua errors. This is instrumented playback with private
resource boundaries; full-profile/current-save replay, NPCs, gear/terrain,
continuous foot sliding and final user appearance acceptance remain UNTESTED.
Full restart required. No balance, localization, dependency or save-schema
change. [Source, comparison, checks and rollback](../assets/mixamo_walking_20261120/README.md).

## Comparison without diagonal Jog clips — 2026-11-20

The 2026-11-24 ground Run update above supersedes the rear-diagonal result
of this comparison. The four dedicated diagonal groups remain disabled.

DECIDED / IMPLEMENTED / USER VISUALLY ACCEPTED: after disabling both forward
and both backward diagonal clips, user confirms “отлично мне так больше нравится”.
Keep this as the current presentation. Central
`movement.directionalRunAnimation.diagonalsEnabled=false` bypasses only those
four custom Jog groups. Keep the directional presenter enabled for straight
Jog Backward; native direction handling presents the existing Slow Run/native
backward Run on diagonals. Fast Sprint, including forward diagonals, remains;
rearward Sprint prohibition and stop/pause fixes remain. No speed/cost/input,
KF/body/registration/dependency/localization/save-schema changes. Retain the
assets and opt-in branch so re-enabling needs only the central flag.

TESTED two Lua syntax checks and four scoped presenter/Sprint/backward/jump
model suites. Current production config selects no custom diagonal groups;
straight backward Jog and forward-diagonal Fast remain. The full opt-in
directional lifecycle matrix uses a copied test config. User prefers the
disabled-diagonal appearance; exact directions/body/equipment/terrain coverage
is unspecified. No new instrumented native test or confirmation of the separate
inventory/standing issue is implied. Runtime/config remain unchanged.
[Check log](../assets/directional_jog_20261120/checks/no_diagonal_comparison.txt).

## Rearward Sprint restriction and directional lifecycle — 2026-11-20

DECIDED / IMPLEMENTED. User prohibits Sprint backward and on both rear
diagonals, then reports a retained running pose while standing/in inventory
and periodic arm-pose changes on diagonals. Any negative PLAYER forward axis
now rejects both custom Sprint input and native Run fallback. The final owner
permission after Power/Guard overrides feeds ordinary speed, Fatigue and
training; the existing Speed adapter also rejects rearward Sprint and drops
its braking tail immediately on reversal. Ordinary backward Run/penalty and
input axes remain unchanged. Forward/forward-diagonal and prior side Sprint
permissions, Dodge, NPC controls and all speed/cost constants are preserved.

MODEL REPRODUCED: a missing physics-position sample under unchanged diagonal
input discarded the custom clip and restored native Slow Run. The initial
motion witness now settles entry once; a live diagonal stays selected until
input direction/mode/stance changes. Companion native Idle events no longer
cancel an ongoing movement clip. Stop no longer restores the captured native
Run: release owned movement and provide native standing Idle at its own low
priority. Cache only standing `idle`, not swim/sneak/weather variants. Reject
stale Run callbacks when live axes are released. Existing PLAYER onFrame
performs this presentation cleanup while idle-throttled/paused; it does not
advance Speed, Fatigue or jump physics. Active presentation also keeps the
existing simulation fast path until released. Pause/current-version reset
clear transient selection; existing camera and forward-jump ownership remain.

TESTED: ten scoped Lua suites plus targeted standing/stop cases, including
sparse/jitter position samples, companion Idle, zero axes while Run mode stays
enabled, stale Run callback, pause/unpause, camera/zero-Fatigue recovery and
rearward bind/fallback/tail/final payment/training permission. PARTIAL native
TESTED: original female Robert fixture, all five groups/clocks, constant play
counts during steady diagonals, held rear Sprint denied with zero Sprint
momentum, forward diagonal Fast preserved, FP/TP and visible Stop→Idle. Clean
log and standing screenshot retained. No KF/body/config/registration change.

Native inventory was opened while moving and retained the paused world's last
rendered pose; after closing it and stopping, visible Idle returned. Do not
claim immediate bone-pose reevaluation in an already-paused menu. Final native
inventory-after-stop/full-profile visual check was interrupted when CUA became
unavailable; full-profile/gear/terrain/current-save replay and user confirmation
remain UNTESTED. [Reproduction, tests and limits](../assets/directional_jog_20261120/lifecycle_fix/README.md).

## Supplied backward/diagonal Jog trial — 2026-11-20

DECIDED / IMPLEMENTED / INSTALLED TRIAL, NOT FINAL. User supplies Jog Forward
Diagonal, Jog Backward and Jog Backward Diagonal FBX and requests an in-game
trial, including diagonal Run. Retarget to the unchanged original Robert rig;
share the same five PLAYER groups between sexes. Mirror each diagonal for
the opposite side. Keep accepted forward Slow Run, Fast Sprint, running jump,
speeds, backward penalty, acceleration and payment unchanged. Side-only Run
and NPC movement keep their existing presentation. No separate female pack.

Extend the existing `sprint_animation.lua` presenter under `movement.lua`;
do not add an input/physics owner or replace native direction groups. Backward
inherits the current native movement mask, including armed LowerBody playback.
For this trial, diagonals require ordinary Run, sheathed/unarmed stance,
near45-degree input (side/forward ratio0.85–1.18), matching observed local
movement and0.16s settled direction. Other angles/stances retain native Run.
Forward Sprint and its momentum tail retain Fast, including diagonals.

OpenMW0.51's enabled native turn-to-movement rotates Root, upper body and head
separately. Author the inverse steady unarmed yaw into the custom diagonal KF,
while retaining native-axis root travel; do not rotate controls or change the
engine/preference/dependencies. The central developer flag assumes that setting
is enabled, as verified in this profile. Armed diagonal compensation requires
separate work; it is deliberately not activated. Playback clock uses existing
Run speed divided by each clip's measured native stride velocity; source cycle
durations are0.8s backward,0.833333s forward diagonal and0.733333s back diagonal.
This preserves gameplay speeds rather than promising source cadence at every
speed. Preserve accepted4-degree clavicle relaxation; only forward diagonals
need the small central leg-lane0.5/knee-pole2.0 fit to prevent Robert shin
intersections reproduced in the initial candidate.

TESTED: deterministic installed bank, five custom groups, native-axis travel,
finite/closed tracks, independent engine-yaw FK round trip and wrong-yaw
negative control;241 leg-skin poses per direction on each original Robert sex.
Shared presenter and nine movement/action consumers pass, including prior
camera/zero-Fatigue Sprint recovery, jump, ramps, backward/ordinary Run,
power burst, levitation, Slowfall and alcohol falls. Shared Slow/Fast shoulders,
grounding, historical V4, jump and furniture authoring regressions pass.
OpenMW parser accepts the installed bank. Existing Run/Sprint/jump and script
registration hashes remain exact.

PARTIAL native TESTED: actual movement/presenter in a private OpenMW0.51 flat
floor fixture on unmodified female Robert PLAYER. All five groups and advancing
clocks/signed travel, Fast priority/tail, FP→TP backward recovery, armed diagonal
fallback and idle pass; no Lua errors in the final run. Native stills retained.
Private sprint input/resource boundaries mean this is not full-profile payment
proof. Male skin is offline-tested; full gear, terrain, continuous foot planting,
native current-save replay and user appearance acceptance remain UNTESTED.
Full OpenMW restart required. No localization/save-schema/dependency change or
legacy migration. [Assets, exact hashes, screenshots and limits](../assets/directional_jog_20261120/README.md).

## Relaxed Run/Sprint shoulders V1 — 2026-11-19

DECIDED / IMPLEMENTED / INSTALLED TRIAL, TEST / NOT FINAL. User approves a
small clavicle relaxation for both Slow Run and Fast Sprint. Lower each
clavicle4°relative to the torso frame; keep source asymmetry and every local
descendant arm track. The shoulder joint moves down about0.649 native units;
arm swing in its shoulder frame is unchanged. Existing entrance/exit periods
fade the correction with smoothstep to preserve native start/stop endpoints.

Extend the existing KF builder with an opt-in final clavicle-only pass, after
all grounding/timing/transition fitting. Only two clavicle rotation tracks
change: root/legs/accepted sole height, torso/neck, arm/finger local tracks,
marker/SoundGen text/timing and controller periods remain exact. No runtime
Lua/owner/mask/priority, balance/speed/cadence, body/source/dependency, RU/EN or
save change. Current art profiles are `mixamo_slow_run_relaxed_shoulders.json`
and `mixamo_fast_run_relaxed_shoulders.json`; each centralizes4°. The existing
active authoring selector records the pair, with `selected_trial('sprint')`
available to tools; default calls still choose ordinary Run.

TESTED offline: deterministic candidate and disabled-pass byte identity;
241 loop plus entrance/exit samples, measured depression within0.000081°of4°;
exact unrelated channels/text/controllers, fixed relative arm motion and feet;
12 original male/female poses per clip with no hand/forearm-chest triangle
intersections. General Run/Sprint checks retain strict source directions on
the unrelaxed reference; the new posture contract checks the intended change.
Original ground, V4, jump, Slow/Fast/furniture defaults and OpenMW parsing pass.
Before/after front/back views on raw male Robert reviewed. USER VISUAL FEEDBACK:
“по моему бег стал лучше”. This confirms a subjective improvement for ordinary
Run; Sprint and exact head/equipment/terrain/transition coverage are unspecified.
Instrumented native contacts and broader acceptance remain UNTESTED.
[Comparison, validation, exact installed hashes and rollback](../assets/run_shoulders_20261119/relaxed_v1/README.md).

## Run/Sprint shoulder posture baseline review — 2026-11-19

USER REPORT / READ-ONLY REVIEW: shoulders look raised in both running clips.
Measure241 loop phases on the unchanged original Robert rig, using the local
Spine2→Neck axis to exclude root height and forward torso lean. Compared with
native Idle, mean clavicle elevation is14.50°L/20.98°R higher in Slow Run and
17.46°L/21.82°R higher in Fast Run. The right side is higher on average;
Fast has stronger elevation peaks. Front/back original-male skin previews
also give a somewhat tense/shrugged impression. This is an art assessment,
not an anatomical defect established by comparison with Idle.

TESTED measurement: source-import clavicle angles match the written KF within
0.101°Run/0.147°Sprint; no meaningful added elevation from retargeting. Native
vanilla Run also has raised/asymmetric shoulders (right mean−2.07° versus
our−7.47°Run/−6.63°Sprint in the torso-horizontal frame). Different source/
Robert head pivots cannot certify anatomical neck length. Both original body
bind rigs match; front/back skin review uses raw male Robert without a head
or equipment. Current UI only showed the unrelated interior scene; no new
native running capture was made. This is the historical pre-correction
measurement; the later approved trial and current state are described above.
[Measurements, close-ups and limits](../assets/run_shoulders_20261119/README.md).

## Shared Run foot-support trial — 2026-11-19

DECIDED / IMPLEMENTED / INSTALLED TRIAL, TEST / NOT FINAL. After rejecting
the female pack, retain a common locomotion base and improve one aspect at a
time. User selects foot placement/leg movement first while keeping Slow Run's
stride and cadence. Compare the unchanged run on raw original male/female
Robert: identical bind rigs,16/17 visible meshes,482 loop leg-skin poses.
No separate female source or body edit is introduced.

This first small trial fixes height only: the old virtual toe helper extends
beyond the real mesh and leaves its lowest sole2.46432 native units above the
reference floor. The existing builder's opt-in `footSkinMinimum` uses actual
weighted foot geometry. Lower the visual root by that constant inside the
loop; limit the correction during native entrance/exit so their pre-existing
below-floor poses are not deepened. All other channels, root XY, marker/sound
times,22/30s cycle,180.035226-unit stride and245.502581 neutral Run speed remain.
No knee/foot rotation, foot roll or sliding correction is claimed.

Authoring profile: `mixamo_slow_run_ground_contact.json`; the active selector
and own shared Run KF use it. Sprint, forward jump, registration, runtime Lua,
gameplay balance, body dependencies and save schema remain unchanged. No
migration. TESTED: deterministic KF, real male/female sole traces, exact pose/
timing/XY preservation, transition non-regression, existing Run/Fast/V4/jump/
furniture consumers, Sprint/jump owner models and OpenMW parser. Offline
side previews reviewed on both original bodies. USER NATIVE VISUAL ACCEPTANCE:
user reports “в игре визуально выглядит норм”; retain this installed variant
as the accepted height baseline. Exact body/equipment/terrain/start-stop test
coverage is unspecified; instrumented native contacts remain UNTESTED.
Read-only follow-up samples both soles over241 phases per body. Nonzero
near-floor surface velocity is a diagnostic, not proof of visible sliding;
support-patch changes and foot rotation must be separated before a pose edit.
No further animation is installed by that review.
[Before/after and bounded evidence](../assets/run_foot_contact_20261119/README.md).

## Female Basic Locomotion Pack rollback — 2026-11-19

DECIDED / IMPLEMENTED: user rejects the female pack and explicitly requests
the previous animations. Remove its KF from the native female runtime bank;
retain the rejected candidate/source evidence offline only. Its builder now
writes that offline location, so a normal rebuild does not reinstall it.
Remove female-only jump eligibility/group and Sprint phase selection/config.

Current runtime: shared Slow Run; Fast Run Sprint with original−5/96 phase;
previous `requiemjumpforward` only for confirmed forward Run/Sprint takeoffs
for both sexes. Standing/walk/side/back jumps and other female movement/idle/
turns regain their pre-pack native sources. Retain prior Sprint camera/Fatigue
and running-jump lifecycle/landing safety fixes, all gameplay speeds/costs,
body files and current-save schema. No migration, commit or ZIP.

TESTED: four preserved KF/registration hashes, absence of the female runtime
KF/routing, four Lua syntax checks and nine scoped movement/jump/alcohol
suites. Restored shared eligibility is exercised through the actual movement
owner. Native post-rollback review remains UNTESTED; complete OpenMW restart
is required to discard cached trial resources.
[Rollback/source evidence](../assets/female_locomotion_pack_20261119/README.md).

## Forward running jump source trial — 2026-11-19

Historical initial cut and exclusions. Standing selection, running markers and
flight timing now follow the November 21 jump revision above.

DECIDED / IMPLEMENTED / INSTALLED TRIAL, TEST / NOT FINAL. Use the user-supplied
`Standing Jump Running To Run Forward.fbx` for PLAYER jumps confirmed by native
Acrobatics_Jump while already running straight forward, including Sprint.
Standing/walking/side/backward jumps and unconfirmed ledge falls keep native
presentation. First-person arms remain native. No jump height, distance,
Fatigue cost, Slowfall/fall damage, Run/Sprint speed or input changes.

Extend the existing Mixamo sampler/native retarget builder with a non-cyclic
jump branch: source16–38/30fps, apex23, contact30; no periodic closure or Run
entrance/exit. Keep original Robert directions/limb lengths; remove horizontal
root drift and authored flight lift so engine physics owns the trajectory.
Custom `requiemjumpforward` at Movement5 overlays the still-live native Jump4;
never skip/cancel native Jump or claim Scripted priority. Native ascent/descent
and actual contact select source rise/fall/landing segments; hold air endpoints
for longer flights. Native higher combat/death priorities remain authoritative.

The single existing movement owner calls `running_jump_animation.lua`; there
is no second controller/input/payment owner or added script registration.
Observe the native skill witness without consuming/changing it. Defer native
movement through the finite landing, retain it across native companion Idle,
and resume a live loop afterward. Recover phase/mask across camera rebuilds;
cache body marker duration before switching resource banks. Missing assets,
first-person-only flights, blocked landing, cell/load/inactive cleanup are
bounded. Runtime config is `movement.runningJumpAnimation` (enabled/group,
0.25s witness lifetime,0.001 native-unit descent epsilon); source marker and
pose tuning remain in `mixamo_running_jump_trial.json`.

TESTED: deterministic KF, exact original Robert leg-skin collision checks at
241 poses, unwrapped source directions, Slow/Fast/historical V4 regressions,
nine scoped Lua suites. Native original Robert female flat-floor probe3946
samples/zero Lua errors confirms selection, live Run/Sprint after landing,
two perspective scenarios and standing/walk/side exclusions. Final missing-key
and interruption safeguards have model confirmation; full-profile/equipped,
male/beast, uneven-ground/consecutive-jump and visual acceptance remain
UNTESTED. Existing KF and registration hashes unchanged; no save schema or
migration. [Source, evidence and reproduction](../assets/mixamo_running_jump_20261119/README.md).

## Sprint perspective recovery — 2026-11-19

IMPLEMENTED / INSTALLED / REPRODUCED AND NATIVE TESTED. Switching from Sprint
third person to first person and back rebuilds the animation object while
native logical Run can remain unchanged. Old helper then waited for a new
Run event that never arrived: native probe shows movement above400 units/s
with idle and neither movement clip.478 samples confirm this before the fix.

The existing adapter now retains native templates separately for first and
third person, and re-submits native movement once the third-person KF becomes
available. Resume permitted Fast from cached phase; leave first-person arms
to native animation. No first-person mask leaks to the body, per-frame loop
restart, new controller, input/payment/balance/KF or save change. Presentation
history remains transient and resets on load/inactivity.

Six scoped suites plus an expanded camera regression PASS; old helper fails
the exact idle-on-return negative control. Native original Robert fixture:
4688 samples, zero Lua errors, three first/third round trips with advancing
correct clips; Sprint release returns Run and stopping returns idle. Models
also cover delayed KF availability, starting in first person, release/zero
permission and stopping there. Full-profile equipped visual acceptance and
continuous foot planting remain UNTESTED.
[Before/after logs and validation](../assets/mixamo_fast_run_20261119/camera_fix/validation.json).

## Empty-Fatigue Sprint pose recovery — 2026-11-19

IMPLEMENTED / INSTALLED; scoped models and native clocks TESTED. User reports
a frozen pose when attempting Sprint while running with no Fatigue. Recheck
the existing minimum Fatigue threshold after this frame's movement payment
before entering/retaining Fast, including the braking tail. Restore ordinary
Run with a live speed1/indefinite loop instead of copying a paused speed or
finite loop count from captured transition options; native CharacterController
resumes its usual speed scaling. No input/payment, balance, KF or save changes.

Two negative controls reject old code (cached paused Run; stale pre-payment
Sprint permission); six scoped movement suites PASS. Private original-Robert
native fixture:3042 samples, zero Lua errors; held key at zero, depletion
during Sprint, near-threshold payment and release all retain an advancing
ordinary clock, with Fast absent while depleted. Refilled Sprint still plays
Fast. The first simple zero-only native run did not reproduce the full-profile
freeze, so exact user-profile reproduction/acceptance remains PENDING.
[Evidence and limits](../assets/mixamo_fast_run_20261119/empty_fatigue_fix/validation.json).

2026-12-04. Holding the custom Sprint or enabled Run binding across exhaustion
keeps ordinary Run active until 2 Fatigue recovers (or the reduced maximum).
Releasing the binding clears the retry threshold. The final payment clears the
Sprint state and acceleration tail together. Equipped Run yields its animation
only while the Sprint pose is actually playing.

## Fast Run Sprint source trial — 2026-11-19

DECIDED / IMPLEMENTED / INSTALLED TRIAL, TEST / NOT FINAL. User selects
`Fast Run.fbx` for Sprint and authorizes matching its gameplay speed to the
animation. Retain Slow Run for ordinary Run, its245.502581 baseline and all
source poses. Extend the existing KF builder with a named group; the new
`requiemsprintforward` has16/30=0.533333s per cycle and236.715495 native units
of travel, yielding443.841554 units/s at source cadence.

Central `movement.sprintSpeedMultiplier`1.35→1.4225690827822743 applies to the
retained neutral reference Walk130 ×2.40: Sprint421.2→443.841554 (+5.38%),
1.80789 times ordinary Run. `movement.sprintAnimation` owns the enabled/group,
native velocity and−5/96 phase offset aligning the left footfall with Slow
Run. Armor/Speed/equipment effects still scale actual gameplay speed; the
custom clip clock follows native Run speed / its own root velocity.

The existing PLAYER movement owner calls the presentation-only
`sprint_animation.lua` adapter after final permissions/Speed update. It uses
the public AnimationController handler chain and Movement priority/mask,
replacing the forward movement loop on accepted Sprint or its permitted
braking tail. No controls/stat/resource writes or input/persistent state in
the adapter. Restore the captured native forward group/options at matched
phase on release, with a live indefinite loop as corrected above. Native
walk/side/back/idle/jump transitions terminate it;
ordinary Run and Sprint never run simultaneous footfall loops. Full-body
source motion fills only the native movement mask; higher weapon/guard/hit/
casting/death lanes retain their priorities. First-person, NPC/creature,
swim/flight/sneak, air/immobility/knockout, Dodge, power locks/Charge and
ritual/concentration poses do not acquire this Sprint presentation. No new
script registration or external dependency edit.

2026-11-28 · IMPLEMENTED / TESTED. The existing third-person sprint and
crouch-walk presenters select a fitted stride when the female player wears
an Ahemmusa dress. Equipment changes within a forward gait carry over its
step phase. The sprint profile still owns speed, fatigue, takeoff and pivot
eligibility. Forward sneaking uses its original clock and speed scaling.
Both native groups are built from their ordinary counterparts with
`tools/build_ahemmusa_dress_gaits.py`. The moving player equip/remove
sequence passed in OpenMW 0.51 for both outfits.
[Fitting and motion comparison](CHARACTER_VISUALS.md#forward-sprint-and-sneak-in-a-dress).

Keep0.30/0.60/0.12s acceleration and braking, Fatigue costs, ordinary Run,
Walk, reference2.40 for Dodge/flight/bursts/species and NPC gameplay speeds.
RU/EN share animation/config. Transient presentation resets on current-load/
inactivity; no save format change/migration, commit or ZIP.

TESTED: deterministic installed KF/niftest, closed/normalized tracks, source
direction error≤0.56792°, fixed limbs,241 unmodified Robert skin poses (195
exact triangle SAT checks), Slow Run byte identity/regression and historical
v4 regression. Two90-frame/3s front/side offline Robert comparisons reviewed.
Six Lua suites cover adapter hook/phase/speed/cleanup/veto/first-person,
actual movement gates, native Speed consumer, ramp/tail, NPC exclusions,
flight, Power and Fatigue.

Native OpenMW0.51 private neutral PLAYER fixture with original Robert female
Dunmer and actual movement owner records2993 samples, zero Lua errors,
Run→Fast Sprint→Run→idle, no simultaneous Slow/Fast loops. Settled Sprint
mean443.862 units/s; five measured cycles average0.533306s (source0.533333).
Ordinary cycles average0.733316s (source0.733333). Private input/ready interfaces
and a fixed ordinary Fatigue-regeneration boundary isolate motion; this is
not native Fatigue or full-profile acceptance. Only idle/menu was captured
in native UI. Continuous native foot planting, visual blends/equipment,
other rigs/terrain and user acceptance remain UNTESTED.
[Source, comparison, checks and native measurements](../assets/mixamo_fast_run_20261119/README.md).

## Original Slow Run cadence and lower ordinary Run speed — 2026-11-19

DECIDED / IMPLEMENTED / INSTALLED TRIAL, TEST / NOT FINAL. The user wants
the downloaded Slow Run's existing stride and cadence, and explicitly chooses
slower ordinary Run to retain them instead of widening the source pose.
This supersedes the ordinary PLAYER Run speed2.85 below; its Fatigue rules
remain current. No new animation or Speed owner is introduced.

`mixamo_slow_run_trial.json` selects `timingMode=source`. Preserve every
original retargeted pose/root key value and the180.035226-unit cycle travel;
retime the loop to22/30=0.733333s. Emitted native root velocity becomes
245.502581 units/s. OpenMW scales movement animation by actual speed divided
by this velocity, so changing key times alone would not preserve cadence.
Central `movement.ordinaryRun.playerSpeedMultiplier` becomes
1.888481390891914: neutral Walk130 → Run245.502581, −33.74% from370.5.
At that neutral unarmored baseline, the predicted engine loop is0.733333s
instead of0.485925s. This is source calibration, not a fixed animation clock:
Speed/equipment/armor/backward modifiers and racial scaling still apply.

Keep Run0.30s, additional Sprint0.60s and Sprint→Run0.12s. Sprint target,
Dodge/flight/Power reference2.40, NPC/creature Speed rules and all Fatigue
costs are unchanged. Shared humanoid `runforward` art also affects NPCs using
that group; their gameplay speed targets are not recalibrated in this trial.
RU/EN share the animation/config; current saves load normally, no migration.

TESTED: installed deterministic KF/niftest, exact equality of all pose/root
key values versus the initial Slow Run transfer, source direction error
≤0.67157°, fixed native limbs,241 original Robert skin poses (184 exact
triangle checks), archived v4 regression, Python syntax and five Lua movement
models including the actual Speed adapter/Run→Sprint composition. A90-frame,
3s offline Robert comparison illustrates the expected neutral-speed cadence;
six phases reviewed. It is not recorded gameplay.

The initial test-app launch failed in CUA; the later Fast Run fixture above
now TESTS this neutral Run clock (0.733316s) and Run/Sprint restoration.
Native foot planting, visual transitions/full profile and user acceptance
remain UNTESTED. Restart OpenMW and review ordinary forward Run.
[Source-timing evidence and comparison](../assets/mixamo_slow_run_20261119/source_timing/README.md).

## Mixamo Slow Run source trial — 2026-11-19

Historical initial timing/installation; the source-cadence revision above is current.

DECIDED / IMPLEMENTED / INSTALLED TRIAL, TEST / NOT FINAL: user selected
`Slow Run.fbx`, reviewed the direct-Robert comparison and now explicitly asks
to try it in the game. The single existing `runforward` KF resource is replaced
by the exact previewed Slow Run bytes. V4 is archived for rollback; gameplay
ramp/speeds stay unchanged. This is not SOMA conversion or Kimodo inference;
no third-party body/model is installed.

The read-only Blender sampler emits source bind-relative global rotation
deltas and explicit native bone/direction maps. The existing native-run
builder accepts that source map and an art profile. Per-bone direction
alignment compensates different rest limb directions while retaining source
twist deltas; fixed Robert lengths/hip anchors remain. Shared KF markers,
native entrance/exit/root velocity and finger grip are reused. The source
trial profile disables the earlier Kimodo pose refinements and extra lean/yaw.

User FBX SHA2569cea3fd9c8567c207f9c000ba98aa5c3a0990bf4e770da6b8bcf51332a983d3a;
23 poses at30fps, frame1–23, source cycle0.733333s and2.294552m forward travel.
Native scale78.462052 gives180.035226 units/cycle; retime to existing root
velocity222.856898 units/s produces0.807851s. Source body meshes and FBX remain
read-only, outside the repository. Only sampled motion and candidate KF are
retained in authoring evidence.

TESTED: source directions within0.67157°, deterministic candidate, finite
normalized/closed tracks, native fixed lengths/root/entrance, and niftest.
The old X-plane separation certificate cannot certify this narrow run because
front projections overlap. The checker now uses triangle SAT after spatial
broad phase for those samples:241 full-clip Robert skin poses PASS, with188
requiring the exact triangle check. Separate coplanar/crossing/separated cases
and the installed v4 regression PASS; no threshold was relaxed.

Two90-frame/3s offline comparisons rendered on the raw Robert source mesh,
front and side, with the same real-time sample clock; six phases per view
reviewed. Archived v4 is left, Slow Run is right. UNTESTED native playback,
user acceptance, equipment/terrain/contacts and Mixamo→SOMA/Kimodo constraints.
Installed-file geometry/determinism and niftest PASS; active OpenMW profile
already includes the repository data path and is not modified. Restart OpenMW
for unarmed/sheathed forward-run review. `active_run_trial.json` selects the
same source/profile for default authoring build/check commands; it is not a
runtime script/controller. RU/EN share the KF. No save/migration, balance or
registration change.
[Candidate, comparisons and source provenance](../assets/mixamo_slow_run_20261119/README.md).

## Kimodo run pose v4: narrower ankle lanes — 2026-11-19

Historical v4, archived when the Slow Run trial above was installed.

DECIDED / IMPLEMENTED, TEST / NOT FINAL: user approves narrowing foot
trajectories and reducing the larger left outward bias after the width audit.
Extend the same builder's fixed-length two-bone solve; do not change the body,
native hip anchors, v3 recovery, root motion, cadence or PLAYER ramp.

Central art values: `lateralAnkleMeanOutwardUnits=0.8` per side and
`lateralAnkleExcursionScale=0.75`. Remove each ankle lane's mean outward bias,
retain75% of its lateral excursion and recenter on its own native hip. Forward
and vertical ankle targets and foot world orientation are retained; the knee
follows through fixed-length IK. No lateral sample hits the reach limit.

TESTED on written KF / original unmodified Robert reference: mean ankle
separation18.663→14.817 units (−20.61%); range13.480–15.723. Mean outward
offset L/R0.803/0.796 versus4.119/1.326. Knee maxima116.08°/116.51° and thigh
drive57.95°/56.43° retain v3's raised-leg character. Root and non-leg channels
are identical to archived v3; foot orientation/hip anchors match, with maximum
inter-key forward/vertical ankle drift0.016814 units. Full-clip241 sampled
original Robert leg-skin poses retain positive X separation (minimum0.172741
units). This is a sampled offline clearance check, not native certification.
Deterministic shipped KF, syntax and OpenMW0.51 niftest PASS.

The shared preview renderer now skins original Robert vertices/weights from
the explicit raw `source_body.json` and reconstructs written KF transforms.
48 paired loop frames rendered; a six-phase sheet reviewed. No Requiem Fit morph.
UNTESTED native v4: window-control tooling was unavailable, so no new OpenMW
run or screenshot is claimed. User feel, contacts/terrain/equipment/other
bodies remain pending. RU/EN share the same language-neutral animation.
[v4 comparison and evidence](../assets/kimodo_running_trial_20261118/native_robert/run_v4/README.md).

## Kimodo lateral run-width audit — 2026-11-19

Historical v3 measurements; the first narrowing trial is implemented above.

AUDITED / KNOWN ISSUE: user reports excessive leg separation. On the same
unmodified Robert bind,241 written-KF loop samples give mean ankle separation
18.663 native units in v3 versus14.261 original (+30.87%). Hip spacing stays
13.218 versus13.214; knees15.971 versus16.386. The broad appearance comes
mainly from the lower-leg/foot trajectories, with larger left outward offset
(mean4.119 units from its own hip versus right1.326). It already exists in v1;
v3 knee drive barely changes lateral width. This is joint-center separation,
not heel-strike step width or a universal human-running norm.

No animation/design tuning adopted in this audit. Recommended next trial:
narrow foot trajectories and review lateral bias while retaining native hip
spacing, limb lengths, v3 recovery and root speed. Exact amount and full native
front/back contact/clearance review remain pending.
[Reproducible measurements and research context](../assets/kimodo_running_trial_20261118/native_robert/width_audit_20261119/README.md).

## Kimodo run pose v3: knee drive and heel recovery — 2026-11-19

DECIDED / IMPLEMENTED, TEST / NOT FINAL: the user finds v2 too close to race
walking. Keep its longer stride, forward lean and straighter feet, but make
the recovering leg fold earlier and drive its knee higher. Retain the same
single native `runforward` asset and existing KF builder; no new controller,
speed/cadence change or upstream/body edit. The v2 PLAYER ramp below remains.

Central art config adds `swingThighDriveDegrees=24`,
`swingKneeFoldDegrees=38`, `swingThighPeak=0.65`, `swingKneePeak=0.38`.
Smooth envelopes act only between the ankle's rear/forward extrema; the knee
fold peaks before the thigh drive. These extrema approximate swing/stance;
they are not a measured contact solver. Written-KF maximum L/R knee flexion
is115.12°/116.39° versus about78°/79° in v2, and forward thigh swing is
57.88°/56.44° versus about34°/33°. Bone lengths, foot orientation and the
previous backward-moving stance arc are retained. Root velocity222.856898
units/s, cycle0.785669s and native entrance/exit durations stay unchanged.

TESTED: deterministic shipped KF, full-cycle independent FK/limb/loop/root
checks, comparison of stance-foot matrices against archived v2, Python syntax
and OpenMW0.51 niftest. Three held native side poses use the unmodified Robert
female body, not Requiem Fit. A two-second ordinary native-controller run
loads `runforward` and returns to idle after stopping. This confirms playback,
not speed parity or satisfactory continuous motion. UI capture timed out
during the attempted full-cycle review; no continuous native video was made.

UNTESTED: user's full-profile visual acceptance, continuous foot planting,
terrain/equipment/male/beast rigs and transitions. Native Sprint/tail from
the earlier movement trial remain UNTESTED.
[v3 evidence and native screenshot](../assets/kimodo_running_trial_20261118/native_robert/run_v3/README.md).

## Player acceleration and Kimodo run pose v2 — 2026-11-18

Current PLAYER acceleration; pose art is superseded by the installed trial above.

DECIDED / IMPLEMENTED, TEST / NOT FINAL: user approved real acceleration and
requested small forward lean, longer stride and straighter feet. The existing
PLAYER movement owner keeps all Speed writes. Pure `movement_ramp.step` only
advances its transient blends; no second controller or payment route.

Central `movement.motionRamp`: enabled, Run0.30s, additional Sprint0.60s from
settled Run (0.90s from standing), voluntary Sprint→Run0.12s. Smooth blends
retain existing final speeds, armor penalties and costs. Initial walking
target is subject to the existing native Run minimum (observed160). Releasing
movement retains engine stopping; no stale axes are replayed to add sliding.
Sprint tails require retained Fatigue/Guard permission. Small turns retain
progress. Air holds the blend rather than charging it. Power/Charge/Dodge,
sneak, swim, flight, concentration and locks keep their existing speed paths.
NPC/creature locomotion is unchanged in this initial PLAYER trial.

Blends reset on pause, activation/inactivity, current-save load, no movement
and ineligible modes. Existing saved Speed-adapter cleanup remains; no saved
momentum, old-save fallback or migration. Developer `getBreakdown` adds
runAccelerationProgress and sprintAccelerationProgress.

Own runforward art is centralized in `tools/animation_assets/kimodo_run_trial.json`.
Extra torso6° produces about3° net forward trunk lean; neck/head adjustments
retain forward gaze. Requested ankle excursion×1.12 uses fixed-length two-bone
IK with native reach limits. Effective stride gain1.11448; cycle0.785669s and
175.091755 units retain native root velocity222.856898 units/s. Bounded foot
yaw correction approaches4° outward. Independent written-KF reconstruction
reports projected L/R foot yaw4.35°/6.06° and unchanged leg lengths.

TESTED: five scoped Lua models (30/60/144fps timing, actual Speed consumer,
backward Run/NPC/creature ownership, Power burst, flight and Fatigue), syntax,
deterministic KF, closed-loop/root/entrance/limb checks and niftest. Original
Robert female front/side poses reviewed/captured. In a private current-save
copy, actual PLAYER Run progress reached0.9974 at0.2992s and1 at0.3527s;
native Run target rose from160 to about389 for that character. Position
samples confirm movement, but are too noisy for an exact acceleration curve.

UNTESTED: native Sprint/0.12s tail and user feel. The fixture did not activate
Sprint; do not count it as a native Sprint pass. Stock engine also lacks the
saved optional MWUI/HUD runtime, so that full-profile fixture is not visual
acceptance; clean Robert pose screenshots are separate. Combat/terrain,
equipment, other bodies, foot planting and NPC acceleration remain pending.
[Evidence and limits](../assets/kimodo_running_trial_20261118/native_robert/run_v2/README.md).

## Kimodo native forward-run trial — 2026-11-18

Historical v1; the acceleration/pose-v2 entry above is current.

DECIDED / IMPLEMENTED, experimental: the user authorized trying the generated
run in Morrowind. Use ordinary Robert Body for all subsequent visual checks,
not the Requiem Fit prototype. Extend the existing native KF workflow; no
Lua locomotion owner, balance change or upstream dependency edits.

`Animations/xbase_anim/zz_requiem_kimodo_run.kf` replaces only native
`runforward`, the sheathed/unarmed forward-run group. The current profile
already loads the repository and additional animation sources; restart
OpenMW to try it. Other movement group names retain their existing sources.
This is a reviewable first trial, not an accepted final animation set.

The builder retargets SOMA77 global rotations onto Robert's native bind axes,
preserves limb lengths, compensates the native Spine-parented hip branch and
keeps native finger grip. Frames81–102 supply a closed0.704966s stride, retimed
to vanilla root velocity222.856898 units/s. Native0.199997s entrance/exit forward
curves are retained; lateral hip sway stays visual rather than driving actor
translation. Toe helpers are used for grounding calculations only: native
actor skeletons have no Toe0 channels. The existing KF writer remains shared.

TESTED: deterministic build/native KF roundtrip; finite normalized rotations;
closed local loop; native forward velocity/entrance checks; OpenMW0.51 niftest.
Native review uses an **unmodified Robert Dunmer female NIF** with original
textures, no Requiem Fit body. Observed native controller running and return
to idle; front/side/back phases captured. Two-second ordinary-control trials:
vanilla712.073 units, new713.092 units (0.143% difference at different frame
timings); final stopped Y783.182 versus783.362. These are fixture observations,
not proof of exact equality in every scene.

UNTESTED: full installed Requiem load-order/gameplay review, male/beast rigs,
equipment/casting overlays, slopes/stairs and all directional transitions.
Foot planting still needs visual review/cleanup; no contact-lock solver or
special Sprint/swimming/Levitation clips. Native long runs must stay on the
review fixture's finite floor; a12s attempt left that floor and is excluded.
[Native screenshots, logs and reproducibility](../assets/kimodo_running_trial_20261118/native_robert/README.md).

## Kimodo offline motion trial — 2026-11-18

DECIDED / IMPLEMENTED: try motion generation locally on the user's Mac before
using their Windows/NVIDIA laptop. This is an offline authoring experiment;
existing locomotion, Sprint, swimming, Levitation and their FINAL mechanics
remain unchanged. New study tools call public APIs of read-only upstream
Kimodo and the published native text encoder from kimodo.cpp. No dependency
files are patched. Future game delivery must extend the existing KF workflow.

TESTED on Apple M4 Pro /24GiB /macOS26.2: a full text-conditioned four-second
running sample,120frames at30fps,77-joint SOMA,100denoising steps and seed42.
Official Kimodo-SOMA-RP-v1.2 runs through PyTorch MPS; the Q4_K_M native LLM2Vec
text encoder runs on CPU first, then exits. Observed timings: text1.439s,
motion7.128s, total9.031s including model load/export, excluding installation,
initial downloads and rendering. Native dependencies build on this Mac; text
weights match the publisher's SHA256. Generated channels are finite, rotations
are orthonormal and the exported BVH reads back120frames. The actual generated
motion is rendered on the upstream SOMA mannequin; ten poses were reviewed.

Historical offline result; native forward-run follow-up above supersedes
the earlier unimplemented retargeting status. The raw sample starts from a
standing pose before running and remains separate from the derived game loop.
Directional/equipment variants and foot-contact cleanup remain outstanding.
The historical environment/weights lived separately under
`/private/tmp/requiem-kimodo-mac-20261118`; that temporary root was later removed.
The2026-11-19 furniture study restores motion/constraints inference under a new
root; see [setup and limits](NPC_AI.md#furniture-motion-source-studies--2026-11-19).
Model dependencies are not packaged with Requiem.
[Receipt and pinned sources](../assets/kimodo_running_trial_20261118/receipt.json)
· [Generated motion](../assets/kimodo_running_trial_20261118/preview.gif)
· [Video](../assets/kimodo_running_trial_20261118/preview.mp4).

## Sprint Stamina comparison — 2026-11-14

Formula audit completed; native cross-game Sprint measurements UNTESTED.
After the ordinary-Run change, unarmored Sprint still uses base5×2=10/s
and retains natural Fatigue recovery. At100 Stamina/END30 outside combat,
net8.4/s and about11.9s to the existing absolute0.1-point threshold.
Official Requiem6.0.3 base Sprint drain3/s has native recovery suppression;
untrained heavy armor adds separate penalties. Thus the unarmored baseline is
more expensive here, without establishing the same ratio for every armored
build. No balance/permission/speed changes made in this comparison.
[Attack/Sprint audit](../audits/COMBAT_STAMINA_COMPARISON.md).

## Ordinary Run aligned with Skyrim Requiem — 2026-11-14

The2.85 speed below is historical, superseded by the explicit Slow Run choice
above on2026-11-19. The Fatigue/regeneration design in this section remains current.

DECIDED / IMPLEMENTED; ten focused models and seven Lua syntax targets TESTED /
PASS; native movement/regeneration order and feel UNTESTED. Player ordinary
land Run uses `movement.ordinaryRun.playerSpeedMultiplier=2.85` (neutral
Walk130 → Run370.5 instead of312). The existing Speed owner applies armor,
Speed/equipment bonuses and backward slowing. Existing2.40 reference remains
for Sprint/Dodge/flight/Power bursts and creature benchmarks; NPC movement is
not rebalanced by this Player travel change. Walk/sneak/swim retain their modes.

The movement owner's read-only `getOrdinaryRunState` supplies active ordinary
Run, weighted suppression and conditional exhaustion to the existing Fatigue
regeneration owner. No separate resource owner/timer. Suppression is an
**additive subtraction from the regeneration bonus pool**, before the retained
out-of-combat ×2 and final equipment/Skooma penalties:

`baseRate × max(0, 1 + (END/item/mutation bonus − Run suppression)/100)`.

Central suppression100% × existing land armor-Fatigue multiplier; the existing
ordinary-movement cost saving scales both suppression and exhaustion (Lady100%
exempts both). After all natural-rate penalties, exactly zero natural recovery
enables exhaustion0.25/s × armor-Fatigue multiplier × existing cost factors.
Any positive natural rate disables this exhaustion. Flat food/Restore Fatigue
remains separate. Existing Sprint/swim cost bases retain their values.

No suppression from idle, Walk, sneak, swimming, Sprint, physical Dodge,
Levitate, knockout/immobility, pause or explicit Wait/Rest context. In the100
Stamina/END30/unarmored baseline, natural Run regeneration0, drain0.25/s,
steady depletion400s; bread1/s yields net+0.75/s. END/item bonuses can preserve
positive regeneration while running. Higher armor load can suppress it again.
Guard reads the same natural-regeneration owner; Statistics exposes the running
subtraction as a named RU/EN source. Current Speed/resource ownership and
save/load remain; no migrations/engine/dependency edits.

Numerical values are the reviewed reference starting point; native acceptance
is pending. [Checks and one pre-existing statistics-test failure](../KNOWN_ISSUES.md#ordinary-run-aligned-with-requiem--2026-11-14).

## Skyrim Requiem comparison — 2026-11-14

Pre-tuning formula audit; superseded for current Player Run by the section
above. Cross-game native measurements UNTESTED. With100
starting/maximum Stamina and END30, unarmored out-of-combat Run loses3.4/s
here (5 drain−1.6 regen), versus0.25/s in the checked Skyrim Requiem6.0.3
baseline (running suppresses natural regeneration). Bread adds1/s in both,
covering the original drain but not ours. Idle recovery is not slower here:
1.6/s versus the original0.8/s default or1.6/s with its MCM option. Native
speed parameters also suggest slower Run here; engine units are an estimate,
not a cross-game timed measurement. No balance/design change was made; retain
existing FINAL decisions pending explicit tuning. [Assumptions, tables,
formulas and pinned sources](../audits/MOVEMENT_STAMINA_COMPARISON.md).

## Backward running — 2026-11-14

DECIDED / IMPLEMENTED; scoped movement/consumer models TESTED / PASS; native
gameplay UNTESTED. Replace the Player/NPC combat-stance force-Walk controllers
with a directional multiplier in the existing movement Speed adapter. Ordinary
land Run remains Run with weapons/magic ready or sheathed. Straight backward
Run retains70% speed; diagonal movement blends by the normalized backward
component (about78.8% at45 degrees). `movement.backwardRunSpeedMultiplier=0.70`
is TEST / NOT FINAL, not an exact copy of Skyrim's equipment-specific speeds.

Grounded PLAYER Sneak + Run also uses this directional multiplier as of
2026-11-21. Slow Sneak, NPC Sneak, swimming, native/maintained Levitate,
physical Dodge and creature locomotion keep their previous speeds. Existing Guard, bow draw, Power and other movement
permissions stay authoritative. The2026-11-20 user instruction now prohibits
PLAYER backward/rear-diagonal Sprint, including the braking tail; the earlier
backward Sprint composition is superseded. Do not write AI axes/Run.
NPC direction changes refresh on the existing0.25s tick; stable inputs do not
rewrite the adapter. Existing native minimum-Speed/Walk floors still apply,
so the realized NPC penalty may be smaller than30%. Use existing owned
Speed damage/modifier save/load and cleanup, with no new state owner/migration.

Source audit: official Requiem6.0.3 snapshot
[`fecf4b52`](https://github.com/ProbablyManuel/requiem/tree/fecf4b52d37c973968c94ef3f43fb729b1d5af1a)
has no humanoid MovementType overrides or backward force-Walk rule in its
scripts/records; its MovementTypes overrides are horse-only. This does not
establish equal forward/backward speed: Skyrim already has slower backward
Run, documented by the author inspecting/changing those records in
[Movement Speeds Fixed](https://www.nexusmods.com/skyrim/mods/71491?tab=docs).
After this distinction was explained, the user explicitly chose allowed but
slower backward Run. No external dependency or engine files changed.
[Checks and pending gameplay](../KNOWN_ISSUES.md#backward-running--2026-11-14).

### Armed sideways running — 2026-11-29

2026-11-30 — DECIDED / IMPLEMENTED. Pure sideways Run with a drawn weapon
uses ordinary OpenMW strafe speed. This supersedes the 2026-11-29 rule
matching it to backward Run. The Requiem directional modifier depends on the
backward share of the input for Player and NPC, including grounded fast Sneak.
The engine applies its own 0.75 factor to an actor-facing strafe. With
360° movement and a sheathed weapon the character can turn to run forward
along the same path.
[OpenMW 0.51 movement calculation](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwclass/actor.cpp#L63-L69).

TESTED in OpenMW 0.51 on level ground. A drawn longsword gave 208.96
units/s in both lateral directions, 195.03 backward and 278.61 forward.
A sword with a shield gave 202.06 lateral, 188.59 backward and 269.41
forward. The speed probe also exercised a claymore, bow, sheathed sword
and raised fists. NPC and grounded fast Sneak are covered by Lua models.

## Blinding Speed movement bonus — 2026-11-08

DECIDED / IMPLEMENTED; shared Player/NPC/biped movement model TESTED / PASS;
native gameplay UNTESTED. Both original/museum Boots of Blinding Speed give
pure movementSpeed100 instead of native Speed200. Add to the existing movement
bonus pool; no new multiplier owner or raw attribute adjustment. Keep Blind100,
other movement/slow/stamina rules and save lifecycle. [Artifact contract](ITEMS.md#blinding-speed-and-moon-and-star-without-attribute-boosts--2026-11-08).

## Gameplay readiness during the tutorial — 2026-10-31

DECIDED / IMPLEMENTED; focused input/dodge/charge/movement models TESTED / PASS;
native gameplay UNTESTED. Sprint, physical/Mystic Dodge, Guard/Ward and both
charge actions use the existing progression owner's saved starting-stat commit
at actual paper pickup instead of waiting for full native chargen completion.
Native completion remains sufficient for ordinary finished/debug play. The
stateless chargen_progress reader never writes stats or permissions. Existing
menu/pause/input-release, equipment/perk/state, cost and cooldown requirements
remain. Native walking/running/attacks keep their existing permissions; native
rest still waits for the engine's end of chargen. No movement balance changes.
[Shared boundary](UI.md#gameplay-begins-at-paper-pickup--2026-10-31).

## Lady ordinary movement saving — 2026-10-28

IMPLEMENTED / scoped models TESTED / native UNTESTED; numbers TEST / NOT FINAL.
Lady reduces only ordinary running/swimming Fatigue costs by100%. Sprint retains
its full base and multiplier; dodges/jumps/attacks/block and armor speed/cost
penalties remain separate. Uses the existing drain owner with a live pure source.
[Rules](BIRTHSIGNS.md#леди-ученик-и-атронах).

## Sanguine Leaping height — 2026-10-19

IMPLEMENTED / actual jump lifecycle/model TESTED / native feel UNTESTED.
[Item contract](ITEMS.md#sanguine-artifacts--2026-10-19).
Passive `jumpHeight` multiplies the existing native jump adapter's actual height
by `1 + magnitude/100` (boots50%), combined once with the pending Jump charge
and Feather/Burden mobility. Existing ground/movement/levitation/swimming/
encumbrance guards, foreign native Jump preservation and current-save ownership
remain. No cast, second charge/controller or XP source. Item removal/load clears
only the adapter's owned delta. Boots also use existing fall damage reduction25%.
## 2026-10-17 — Running Power burst

IMPLEMENTED / scoped models TESTED / gameplay UNTESTED. Forward-only ordinary-run Power uses
the existing player Speed adapter for a short forward ground burst; no Dodge
state/iframe/cooldown. Existing Recovery stop remains authoritative. Central
TEST duration0.18s and Run multiplier1.85; [combat rules](COMBAT.md#2026-10-17--ordinary-run-power-attack-forward-burst).

## Bonebreaker movement slow — 2026-10-14

IMPLEMENTED / focused models TESTED. The user confirms Bonebiter works in game
on2026-10-16; individual native movement scenarios were not separately specified.
The existing
Player/NPC/Creature movement target is multiplied by the strongest active
`requiem_slow_movement` source (Bonebiter TEST20%). It composes with ordinary
bonuses/load, preserves existing speed floors and uses the same owned Speed
adapter. NPC AI controls remain untouched. Source onset/expiry triggers refresh
on the existing0.25s NPC tick; native effects own duration/save/dispel. No new
timer or parallel stat owner. [Item rules and limitations](ITEMS.md#bonebiter-bow-bonebreaker--2026-10-14).

Текущий принятый baseline наземной мобильности соответствует v0.47l.

v0.47j:
NPC movement adapter / activation cache был добавлен и признан стабильным.

v0.47l:
принят как фиксированный land mobility balance baseline.

## Effective Armor Weight

Для movement penalties используется Effective Armor Weight (EAW).

Inventory weight полностью игнорируется.

Учитывается только worn armor.

## Land movement — FINAL

Штраф:

0.30% movement speed penalty за 1 EAW.

Maximum land penalty:
20%.

## Swimming — FINAL

Swimming сильнее зависит от worn armor weight.

Штраф:

0.875% за 1 EAW.

## Armor skill interaction — FINAL architecture

Само значение armor skill никогда не даёт Requiem bonus автоматически.
Skill может использоваться только как scaling input для явно полученного perk/effect.

Без соответствующего perk/effect высокий armor skill сам по себе:

- не уменьшает EAW;
- не уменьшает movement penalty;
- не уменьшает fatigue penalty.

Это правило действует и при skill 100. Текущая raw-skill neutralization является намеренной.

Точные числовые коэффициенты должны оставаться в balance config.

## Fatigue

Fatigue drain увеличивается с worn armor weight.

Снижение этого drain требует соответствующего perk/effect.
Armor skill может быть scaling input такого бонуса, но сам по себе его не даёт.

## Sprint

Sprint увеличивает:

- run speed;
- swim speed;
- Fatigue drain.

Sprint не должен использовать inventory weight.

Отдельная RUN animation не требуется только ради sprint system.

## 2026-09-27 — Jump charge and observed Slowfall descent

DECIDED / IMPLEMENTED; runtime UNTESTED. Jump spell provides a single native jump boost, consumed through the engine's actual Acrobatics_Jump event. It never forces jumping or replaces movement physics. Configured multipliers denote height (native impulse multiplied by sqrt(height)); explicit Alteration scaling is local to this spell. Charge itself gives no safe-distance credit, including while pending. Other sources' existing Jump credit remains unchanged.

Normal fall-damage behavior remains distance-based. During observed airborne native Slowfall descent, sample actual Z/time for0.10s and cap accumulated effective drop by v²/(2*g). Use the existing landing damage/perk/racial formula afterward. Never use the shortened landing frame as a safe-speed sample, never zero damage just for having an effect. Release resumes accumulation from the reduced hazard; fast/late descents can still hurt. No additional flight controls, speed writes, teleport, gravity override or duplicate damage resolver. Physics constants and sample window live in balance_config; window is TEST / NOT FINAL.

Details and manual pair test: [Jump/Slowfall handoff](../CHAT_HANDOFF_JUMP_SLOWFALL.md).

## 2026-09-27 — Feather / Burden mobility magic

- DECIDED / IMPLEMENTED; runtime UNTESTED. Two Apprentice Alteration one-shot spells, Quick/Empowered through existing prepared targeted-direct pipeline. Feather self-targets; Burden aims at actors. No second native/OSSC cast, no channel/upkeep, no extra perk or empowered spell record.
- Separate Mobility Load resolver: max(0,EAW*(1-FeatherReduction)+BurdenAmount). Original EAW, raw physical mass, charge/Impact Resistance, magic armor cost, AR and carry systems unchanged. Existing movement/swim/Fatigue caps consume Load; sheet reports EAW and Load separately.
- TEST config: Feather60s, EAW−40/60%, jump HEIGHT×1.20/1.35, residual fall×.70/.50, base cost25; Burden20s, load+40/60, jump HEIGHT×.75/.55, no extra fall damage, base cost30. Both preparation.30s, shared empowered Magicka×1.5. Native timed custom payloads index0/1 in one record each; strongest/equal-refresh/weaker-preserve policy, native expiry/dispel/save.
- Existing Jump owner combines charge and mobility height multipliers once, including signed suppression; existing Slowfall landing calculation precedes Feather residual reduction. NPC adapter reused; creatures retain native baseline and receive only mobility-induced changes. Starter now13Alteration spells; all current skills/Magicka/iron/perk fixtures retained.
- Automated actual runtime/mock tests cover formula/stacking/native payload confirmation, NPC/creature movement, Jump/fall/Slowfall, mass/IR/charge invariants, actual magic-cost EAW60 invariant,13spell LOAD/bootstrap, noise/XP/MWE. No game test performed. No potions/scrolls/items/ingredients/NPC lists changed.
- 2026-10-14 MR fix IMPLEMENTED: `mobility_load.strength` scales Burden by current aggregate MR minus Weakness; both load and jump use that result. Native durations and absorption remain, raw source strength still owns replacement. MR50 turns normal load+40 into+20 and jump×.75 into×.875. Feather is unaffected. Focused models TESTED; full in-game Burden/scroll, hostility, expiry/dispel and current-load checks remain pending. The native active-effect display still contains the original unscaled magnitude; gameplay and Mobility Load use the resisted value.
- Full changed files, formulas, tests, save notes and manual matrix: [Feather/Burden CHAT HANDOFF](../CHAT_HANDOFF_FEATHER_BURDEN.md). No new commit; base3c597cd, preserve pre-existing dirty work.

## Explicit Dodge mode — 2026-09-28

DECIDED / IMPLEMENTED / gameplay UNTESTED. Dodge input has one active mode selected by explicit player toggle. Never select another resource/profile automatically after failure. Physical and Mystic share movement, direction, native collision and physical iframe backend. Independent cooldowns survive toggles, menus, activation transitions and current-state save/load; transients do not survive load. Mystic ignores armor load only for its burst target and allows heavy armor, with fixed Magicka instead of Fatigue. Physical balance is unchanged; removal of pause/inactive cooldown reset closes an exploit. See MYSTICISM.md, Mystic Dodge. No new input binding, teleports or magical immunity.

### Mystic teleport revision — 2026-09-28

User explicitly replaces only the Mystic burst with a reachable short teleport. Existing Dodge controller still owns input, mode, restrictions, resource and independent cooldown; onFrame destination resolution and shared global teleport execute the movement. Physical burst unchanged. Mystic distance1.30× unarmored calculated physical burst distance; shared ordinary directed-teleport safety gate, no phasing. Accepted teleport grants existing physical iframe without a second speed burst. See MYSTICISM.md revision; previous no-teleport Mystic design is superseded.

## 2026-09-28 — Spatial Mastery и общая перезарядка телепортации

DECIDED / IMPLEMENTED / gameplay UNTESTED. Directed Teleport: базовый предел 5600units (~80м), округлённый из 5587.586units в сохранённой диагностике попыток 02:28:29/02:28:33 рядом со screenshot010 (02:28:36). Новый «Мастер пространства» / Spatial Mastery (`requiem.mysticism.spatial_mastery`) требует Мистицизм90 + «Усиленная телепортация», с graph-линией. Возвращает Directed предел40000units (~572м), умножает дистанцию Mystic Dodge на2 и сокращает общий cooldown с3 до0.6с. TEST / NOT FINAL, всё в balance_config; raw skill сам бонусов не даёт.

Один PLAYER interface RequiemSpatialTeleport обслуживает Directed/Random/Mystic Dodge: общий pending lock исключает одновременные запросы; cooldown начинается при успешном global result, отказ освобождает lock без cooldown. Значение фиксируется при запросе; смена режима/заклинания/перка не сбрасывает текущий таймер. Отсчёт dt при неприостановленном мире, сохранение остатка; сохранённый pending восстанавливается как cooldown без повторного перемещения. Prepared release preflight проверяет доступность до оплаты/возвращает reservation. Обычный физический dodge, Mark/Recall/Interventions не входят в этот cooldown. Mystic Dodge расход25Magicka сохранён. Посадка всё ещё ограничена safety/collision: Directed без route, Random normal/Mystic с route; удвоенная дистанция может быть обрезана препятствием. RU/EN perk и динамические MWE строки дальности/cooldown добавлены.

Проверки: spatial cooldown/rules, spatial safety/continuation, Mystic Dodge, Mysticism perks, Mark/Recall/Interventions, 63 spell tooltips RU/EN проходят; 345Lua parse и git diff --check проходят. Реального игрового теста нет. Старые сохранения не мигрируются. См. CHAT_HANDOFF_SPATIAL_MASTERY.md.
