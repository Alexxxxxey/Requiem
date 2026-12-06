# Combat

## Выпад с одноручным оружием

DECIDED / IMPLEMENTED · 2026-12-06. Когда игрок на земле завершает подготовку силовой атаки при движении прямо вперёд шагом или бегом, во время удара он делает один выпад. Без щита вперёд выходит правая нога, со щитом — левая. С факелом заменяется только движение ног, руки продолжают штатную анимацию. Задняя стопа служит опорой до попадания, затем подтягивается при восстановлении. Спринтовая атака Charge сохраняет отдельное движение.

В клипе ноги и таз следуют за текущей длительностью удара оружия до штатной метки Hit. Физическое перемещение рассчитано на 28 игровых единиц за эту фазу и использует обычную коллизию игрока в обеих камерах. Повторный вызов той же фазы не запускает второй шаг.

TESTED офлайн. На общем, женском и зверином скелетах измерены опора обеих стоп и продвижение по экспортированным ключам. Проверены выбор по направлению и допуску силовой атаки, синхронизация фаз и возврат управления. Воспроизведение в игре — UNTESTED. [Замедленное сравнение на Robert](../assets/ground_chops_20261129/forward-power-lunge.webp).

## Удары кулаками

DECIDED / IMPLEMENTED · 2026-12-06. На земле игрок с обеими пустыми руками начинает серию правой. Следующее нажатие во время возврата продолжает серию левой, затем стороны чередуются. После полного возврата в стойку новый удар снова начинается правой. Правило общее для трёх направлений ввода и обеих камер. У короткого удара компактная подготовка. В пике силового замаха линия плеч в третьем лице разворачивается примерно на 44° от компактной позы обычного удара. Правый и левый удары разворачивают корпус в противоположные стороны. Дополнительный поворот распределён между двумя костями позвоночника и приходится на силовую фазу. При нехватке запаса сил проигрывается обычный удар из достигнутой позы.

Исходные движения рук получены из Kimodo-SOMA-RP-v1.2, 30 кадров/с, seed 42, 80 шагов. В `tools/animation_assets/fist_attacks/arms.npz` записаны плечо, локоть и запястье обеих рук в координатах для ретаргетинга. Левая атака использует кадры 5–12 исходного дубля, правая — 14–21, нумерация с нуля. `tools/build_fist_attacks.py` подгоняет обе дуги к скелетам Morrowind и связывает их с рукопашной стойкой. Три клипа для третьего лица управляют руками и верхней частью корпуса, два для первого лица — руками. Ноги продолжают текущую стойку или шаг.

Серия использует существующую очередь ввода одноручных атак. AttackTempo передаёт обычный или силовой режим в момент отпускания. Рука достигает крайней точки на штатной метке попадания `handtohand`. Расчёт урона, досягаемость, расход запаса сил и длительности фаз задают существующие рукопашные механики.

При подходе к попаданию бьющая рука разгибается до 175° в локте. Цель для запястья вычисляется по длине обеих костей каждого скелета. Вход в кулачную анимацию сглаживается за 25 мс, а совпадающие позы между её фазами соединяются напрямую. [Обе руки на кадре контакта, вид сбоку](../assets/boxing_idle_20261205/fist-contact-side.png).

TESTED офлайн. На пяти скелетах измерен угол локтя перед контактом, на каждой метке контакта и в начале возврата. Сверены стыки подготовки, попадания и возврата. При ударе правой свободная левая рука держит согнутую позу относительно поворачивающегося корпуса. При подготовке удара левой локоть обходит рёбра. На мужской и женской моделях Robert проверены треугольники обоих предплечий, запястий и кистей против корпуса с шагом в 1/48 секунды шкалы KF во всех игровых сегментах. [Левое предплечье до и после в одном кадре](../assets/boxing_idle_20261205/fist-forearm-clearance.png). Lua-тесты покрывают выбор руки, раннее нажатие, сброс серии и обычный удар при нехватке запаса сил. UNTESTED в игровом окне. [Условия игровой проверки](../KNOWN_ISSUES.md#2026-12-06--кулачная-серия-в-openmw).

[Сравнение обычной и силовой серии на модели Robert, вдвое медленнее игрового темпа](../assets/boxing_idle_20261205/fist-attacks.webp).

<a id="outdoor-combat-budget"></a>

## Производительность уличного боя — 2026-12-04

DECIDED. Цель для текущей машины разработки — укладываться в 16,67 мс на кадр на улице, включая удары персонажа в бою с несколькими противниками. При проверке фиксируются вид камеры, разрешение, место и состав боя. Отдельно измеряются доля кадров сверх бюджета и максимальное время кадра.

IMPLEMENTED. Обработчики бойцов освобождают состояние завершённой или прерванной атаки. Пустые циклы боя, движения, обнаружения и отображения полос здоровья пропускают работу с экипировкой и неподходящими целями. TESTED в OpenMW 0.51 в Пелагиаде с тремя никс-гончими и отдельно с тремя вооружёнными стражниками. KNOWN ISSUE — целевой минимум 60 FPS на исходной дальности 20 ячеек не достигнут. [Измерения и условия проверки](../audits/OUTDOOR_COMBAT_PERFORMANCE.md).

IMPLEMENTED / TESTED в моделях Lua. Уклонение хищника проверяет занятость при новом замахе. Обработчик контакта использует один снимок позы атакующего и один проход проверки доступности целей для выбора жертвы и отчёта F8. Лучи к физическим поверхностям остаются на момент попадания. Реакция на удар и защитный опыт используют один прогноз урона после блока. Обработчики ввода, шума экипировки и боевых полос также пропускают повторные чтения. [Проверка игровых кадров и разбор времени обработчиков](../audits/OUTDOOR_COMBAT_PERFORMANCE.md#combat-second-pass).

IMPLEMENTED. Для обычного незачарованного оружия при подтверждённом попадании игрока по существу обработчик цели может использовать запись оружия, уже найденную при проверке досягаемости. Область действия ограничена текущим синхронным ударом и точным идентификатором оружия. Броня, реакция, опыт и урон по-прежнему рассчитываются у цели. Особые предметы и контакты без подходящей записи проходят общий расчёт. Обработчик перков стрелка сократил повторные запросы навыка, стойки и записи экипированного оружия. [Изолированное сравнение при одной геометрии](../audits/OUTDOOR_COMBAT_PERFORMANCE.md#controlled-sword-hits).

<a id="attack-frame-cost"></a>

## Нагрузка при удержании атаки — 2026-12-04

IMPLEMENTED. Нажатие атаки проверяет источники невидимости и при промахе.
Пока кнопка удерживается, повторное снятие требуется при новом источнике
невидимости или после неудачной попытки очистки. У видимого персонажа
удержание больше не вызывает принудительную рассылку профиля скрытности.

Обработчик подготовки удара за один вызов получает профиль оружия и бонусы
скорости один раз для обоих порогов. Последующие обновления по-прежнему
видят смену оружия и эффектов. Опрос блокировки движения пропускает расчёт
порогов. В одноручной атаке известная фаза удара исключает поиск маркеров
извлечения и убирания оружия. Маркеры возврата используются повторно в рамках
текущей серии ударов и выбранного вида камеры.

TESTED в Lua с моделируемым вводом. За нажатие и 60 кадров удержания у видимого
персонажа с 16 посторонними активными заклинаниями число обходов списка для
снятия невидимости сократилось с 61 до 1, принудительных публикаций профиля
с 61 до 0. За 10 кадров подготовки удара длинным мечом число запросов профиля
оружия сократилось с 70 до 10. Последующая игровая проверка включает восемь коротких атак в доме Джунал-лея и два наружных боя. [Результаты](../audits/OUTDOOR_COMBAT_PERFORMANCE.md).

<a id="drawn-weapon-switch"></a>

## Смена оружия в руке — 2026-12-03

DECIDED / IMPLEMENTED. Если оружие обнажено, персонаж сначала полностью
убирает его в ножны или за спину. Затем OpenMW экипирует выбранный предмет
и начинает его извлечение. При выборе с уже убранным оружием сохраняется
обычная стойка. Превращение зачарованного оружия в его призванную форму
сохраняет отдельное правило материализации в руке.

Инвентарь и избранное используют общий обработчик `ItemUsage`. Пока старое
оружие убирается, следующий выбор заменяет предыдущий. При прямой записи
в `CarriedRight` контроллер видит изменение на следующем обновлении,
восстанавливает доступный прежний экземпляр и ждёт окончания его анимации.
Ключ `unequip stop` и часы исходной группы учитывают темп меча и лука.
При объединении предметов в стопку выбор переносится только при подтверждённом
изменении количества. Отклонённая движком экипировка не повторяется принудительно.

TESTED в моделях Lua для смены через запрос и прямую запись слота, повторного
выбора, разделения и объединения стопок, сохранения во время перехода и
призванного лука. Визуальная проверка этой редакции в OpenMW — UNTESTED.

<a id="left-hand-bow-animations--2026-12-01"></a>

## Left-hand bow animations — 2026-12-02

DECIDED / IMPLEMENTED. The archer carries the bow in the left hand and draws
the string with the right. Standing equip uses all 28 frames of
`Standing Equip Bow.fbx` at its original 0.90 s duration. The shared ranged
handler scales playback of the native 0.467 s equip segment by 14/27. The left hand meets the
worn grip at the equip-attach key. The last FBX pose supplies the standing idle
and the return from a shot. The view rig fits the same arm motion into the camera.
Putting the bow away uses the fitted equip motion in reverse. The native
`unequip detach` key moves the bow to the back at 19/30 s, when the palm reaches
the worn grip. The remaining 8/30 s lower the empty hand into unarmed idle.
This 0.90 s section is baked after the shot in all five banks.
In third person, forward and backward Walk and Run use the sword-only legs, root travel and
footfalls from the shared one-handed ground bank. Sideways movement, turns,
jumps use the shield gait's lower body and timing. Crouched travel follows the shield's footprints and contact timing. Backward, lateral
and all four diagonal jumps have separate walking and running takes.
[Takeoff and landing](MOVEMENT.md#backward-and-sideways-bow-jumps--2026-12-03).

The standing bow pose sets the chest rotation, left arm and grip during upright travel.
During diagonal Run, the waist and ribs share the turn toward travel and
the bow follows the shoulder. [Diagonal bow movement](MOVEMENT.md#diagonal-bow-movement--2026-12-03).
Small rotations follow the stride around that
pose, with a wider swing on the free right arm. In third-person Sneak the
left hand carries the grip in front of the ribs. Both bow tips stay ahead
of the torso as the lifted knee passes beneath it. The elbow keeps a bend
in idle, turning, walking and running. The view rig uses its own standing grip.
TESTED on a female Dunmer with a steel longbow in OpenMW 0.51. The grip was checked against the chest centreline on all three body rigs.
[Front and overhead comparison](../assets/bow_20261202/sneak-bow-in-front.jpg).
During crouched travel the ribs follow the shield stride’s lean and weight shift. The legs bend under the archer while the bow stays ahead of the knees. [Sneak walk and run](MOVEMENT.md#crouched-bow-travel).

Backward Run starts on the native bow group, then the directional movement
owner selects `requiemjogbackbow` on the same foot phase as the sword Jog.
Both groups use the bow stance and moving-shot spine basis. Forward Sprint
keeps the existing native bow run.

TESTED in OpenMW 0.51 on the common player body in both views: forward walk
and run, lateral run, backward walk, crouched walk and jump. Across the three
third-person rigs, 65 samples per standing walk/run clip placed the chest
within 3° and the bow within 4.1° of standing idle. That review preceded the December 3 change to straight footwork.
[Movement before and after](../assets/bow_20261202/standing-carry-in-motion.webp).

The shot uses the Mixamo captures `Standing Draw Arrow`,
`Standing Aim Idle 01` and `Standing Aim Recoil`. Their arm paths fit each rig's own limb lengths.
The arrow attaches during the reach. The native bow and animated string constrain
the two wrists through the draw and release. Recovery starts at the held pose
and ends in the standing bow pose. On the spot the feet remain planted. For a
moving shot OpenMW takes the lower body through `Bip01 Spine` from the gait and
the upper body from the shot. Each bow gait supplies the same orientation at
this joint. Its chest, legs and tail are expressed in that frame to preserve
their movement and keep the held arrow directed along the line of aim.

The third-person bow holster attaches to `Bip01 Spine2`. The quiver crosses the
back from the left waist to the right shoulder, both sheathed and drawn. OpenMW
shows the equipped ammunition in the worn sheath when weapon sheathing is enabled.
At pickup the right fingers meet the feathers and the arrow follows the quiver
axis. The transfer is fitted to the steel longbow's animated `ArrowBone` and
the iron arrow. OpenMW owns the attached arrow, its inventory count and release.

TESTED in OpenMW 0.51 on the common player body with the steel longbow and iron
arrows, from the front, back and in first person. All five KF banks passed the
asset checks. In the three third-person banks the maximum sampled distance
between the feather reference and the midpoint of the thumb and index pads was under
0.7 game units (160 samples per rig). Revised pickup on female and beast bodies
and other bow/arrow models awaits visual review.
OpenMW 0.51 playback reached bow idle after equip and unarmed idle after
holstering in 0.90 s in both player views.
[Holstering before and after](../assets/bow_20261202/standing-stow-tempo.webp) ·
[Equip tempo comparison](../assets/bow_20261202/standing-equip-tempo.webp) ·
[Earlier equip and right-hand pickup](../assets/bow_20261202/equip-and-quiver.webp).

The native `bowandarrow` keys drive equip, shot and unequip in both views.
OpenMW attaches the bow at `Weapon Bone Left` while the equipment record uses
`CarriedRight`. The female first-person skeleton reads its socket from
`Animations/base_anim_female.1st` and plays the shared first-person KF. Ordinary casting with a drawn bow uses the free right hand.
The Bound Heavy Bow and Demon, Devil and Fiend Longbow bindings cast left.
[Casting routes](CASTING_ANIMATIONS.md#bound-bow-casting-hand--2026-12-01).

Earlier gait and firing checks in OpenMW 0.51 used a steel longbow. Male, female and beast characters
fired standing, walking and in first person, then switched to a crossbow and
fired a bolt. An NPC fired a chitin short bow through native combat AI. In
Balmora the player also fired from a kneeling stance. The lower body kept its
crouch while the arms played the shot. The five KF banks passed marker, string
contact, stance transition and arm continuity checks. The third-person banks
also passed the mixed gait/shot orientation and crouched bow clearance checks.
In the common-body scene dump the full-draw arrow was 0.75° left of forward
both standing and walking. The first moving-shot build had pointed 42° left.
The female first-person scene placed `ArrowBone` under `Weapon Bone Left`
and `Bip01 L Hand` at full draw. Third-party replacement meshes are UNTESTED.
[Four shots in OpenMW](../assets/bow_20261202/shield-gait-and-shots.webp) ·
[Strafe, backward run, crouch and jump](../assets/bow_20261202/footwork.webp).

<a id="low-one-handed-guard-and-diagonal-shield-bash--2026-12-01"></a>

## One-handed Guard and diagonal shield bash

2026-12-02 — DECIDED / IMPLEMENTED. With a drawn one-handed weapon and
a free left hand, the right upper arm swings forward from a low shoulder.
The bent elbow and wrist are at the same height, with the forearm reaching
forward in front of the ribs. The blade rises about 73° above horizontal.
Seen from the front its point leans about 6° toward the center of the chest.
The wrist pitches as the elbow bends and the fingers keep their closed grip.
First person starts from the view rig's own weapon stance.

TESTED in OpenMW 0.51 with a steel longsword, side-on and in first person.
All five exported rigs passed the guard geometry and raise/return checks.
The two views use the same held forearm and blade directions.
[Front and side views of the held Guard](../assets/sword_strafe_20261130/one-hand-guard-level.jpg).

In third person the shield bash starts with a bend at the left elbow. The
shield moves back toward the chest and across toward the sword. At the end
of the windup (0.12 s) its face has turned about 24° to the character's
right. The shield sweeps forward toward the line of aim, with the elbow
opening to 175° at contact (0.28 s). At the end of the stroke (0.37 s) the
plate stays in front of the head and upper chest. The elbow starts to fold
as the face turns back toward the opponent. The return to held Guard ends
at 0.68 s. First person follows the same arc with a shorter windup on the
sword side and a heading fitted to the eye position. In both views the
forearm stays inside the upper strap.

In first person, raising a shield with a weapon drawn moves the right hand
out toward the edge of the view using the same pose as a left-hand throw.
The right hand holds that pose through Guard, recoil and bash. Lowering the
shield returns the weapon to its stance. The pose follows camera changes
while Guard is held and releases on interruption or removal of the weapon.

TESTED in OpenMW 0.51 on a bare-torso Dunmer in both camera modes. In the
December 1 third-person scene the earlier low guard pointed 11° right of forward. At full reach the
shield-side elbow measured 175°. The five Guard rigs and the fitted bash on all
21 ground gaits per third-person rig passed geometry checks.
[Guard and bash in OpenMW](../assets/shield_ground_20261201/diagonal-bash-and-low-guard.webp).

TESTED in OpenMW 0.51 with a bare-torso Dunmer. Overhead and side recordings
show the new windup with an iron shield. First-person playback with a steel
longsword shows the right hand moving aside, staying there through contact
and returning on release. Held Guard was also checked with a steel tower
shield. An Argonian switched views during bash and held Guard, then resumed
the normal weapon stance on release.
[Windup from above and from the side](../assets/shield_ground_20261201/sword-side-windup.webp)
· [First-person weapon during Guard](../assets/shield_ground_20261201/shield-weapon-aside-first-person.jpg).

2026-12-02 — TESTED in OpenMW 0.51 with a bare-torso Dunmer and iron shield.
Rear-view and first-person playback cover the windup, contact, finish and
return. From behind, the iron shield finishes about a third of its width
farther left than before. First-person playback on an Argonian with a steel
tower shield showed the same sweep with the sword held aside. Exported-pose
checks cover all five Guard rigs and 21 ground gaits on each third-person
rig. The gait overlays sample the authored windup, contact and recovery
keys so the fully extended pose survives playback.
[Before and after, both views at half speed](../assets/shield_ground_20261201/centered-shield-bash.webp).

## Physical attacks during Dodge

DECIDED / IMPLEMENTED. The player's physical Dodge interrupts a prepared
strike or draw and blocks further physical attacks while the step is active.
This covers Normal and Power melee, fists, bows, crossbows, native thrown
weapons, the left-hand throw and the shield bash. An attack button held
through the end of the step requires a fresh press. A projectile already
released continues its flight. The first-person and third-person views use
the same rule. Attack permission returns at the actual exit, including an
early return to Run, independently of the remaining Dodge cooldown.

TESTED in OpenMW 0.51. Simultaneous sword and Dodge input, an interrupted
claymore windup and a drawn bow produced no hit or projectile release during
the step. A held attack produced no strike at exit. Fresh presses succeeded
with sword, fists, bow, crossbow and throwing knife. Tests also covered an
early Run exit and an attempted Dodge from rest. Lua tests cover the
off-hand release marker, shield bash, cancelled Charge contact and the held
input across save/load.

## Airborne weapon input and alternating one-hand Chops — 2026-11-29

DECIDED / IMPLEMENTED. Physical attack input from the player is blocked on
takeoff and during an airborne fall. A jump interrupts a pending swing or draw.
Pressing attack in the air and holding through landing requires a fresh press.
The same rule applies to fists, ranged weapons and the off-hand throw.
Swimming retains its Normal Thrust. Magical levitation uses its usual rules.

On land in third person, a drawn one-handed melee weapon with the left hand
empty or holding a shield alternates Chop from the character’s right and left. The weapon remains
in the right hand. After crossing the body it rises on the side where it
finished. During phase 4 (`reach` to `poised`) one or more fresh presses
request exactly one reverse Chop. The arm completes that phase at its
original speed. At `poised` the next windup begins even if the button was
already released. During phase 5 (`relax` to `carry`) a fresh press interrupts
the return immediately and the reverse windup picks up the current arm pose.
These windows also apply after a miss or a Power Chop. An accepted reverse
ends any remaining Power recovery commitment and starts its own Normal/Power
clock. Holding through the previous swing alone does not request a reverse.
Once the hand reaches low carry,
the next Chop starts from the right. Direction is derived from the active
follow-through. Interrupting the sequence or loading into the neutral stance
clears the pending press and starts a fresh series.
The visual clips have silent pose markers. OpenMW’s original Chop supplies
the contact, damage direction, stamina and Normal/Power clocks.

TESTED in OpenMW 0.51 with the active mod list. A 46 ms tap released during
phase 4 and three separate taps during phase 4 both produced one reverse.
Phase 5 presses began the opposite windup within 17–33 ms of the test input,
including a press near low carry. Tests covered Power openers, a held reverse
that reached Power, and right–left–right with a separate press for each cut.
Sheathing after a buffered tap cancelled the reverse without a stamina charge.

TESTED in OpenMW 0.51. Two Normal and two Power Chops from alternating
sides each generated one contact on the same target. A Slash between two
Chops preserved their order. Airborne clicks, holding through landing, jumping
during preparation and an airborne bow shot produced no attack Hit or release.
An airborne punch was also blocked, and two consecutive underwater attacks
played as Normal Thrust. The next grounded bow shot fired. The standard shield and two-handed
attack groups remained available. Export checks measure the
hand and blade crossing and descending on both common and beast skeletons.
The active trial uses the first two cuts from Mixamo's `One Hand Sword Combo.fbx`.
In the raised right-hand pose the blade extends behind the opposite shoulder.
The recorded arm sweeps down across the body and stays on the left to start
the reverse cut. The [standing step](#standing-right-foot-step) uses the right
foot to advance the player on the opening cut.
Walk, run and sneak take the legs while the arms
continue the cut. Each cut requires its own input. The previous upper-body
Kimodo pair remains reproducible.

IMPLEMENTED / TESTED 2026-11-30. During a one-handed running attack with an
empty left hand, the lower body continues the same armed gait through the
windup, hit and return. In OpenMW a rightward run changed to a forward-right
diagonal during the first Slash and back to a sidestep during the reverse
cut. Both cuts kept their native combat keys. Control runs with a shield
and a claymore retained their normal lateral gait beneath the weapon swing.
[Running footwork](MOVEMENT.md#one-handed-jumps-and-running-footwork--2026-11-30).

TESTED in OpenMW 0.51 with the Mixamo assets. Three ordinary and two Power
cuts gave five separate health decreases on the target. Immediate follow-ups
and later inputs during the return selected the opposite clip.
On the female rig a single cut settled to idle and a step begun during a
subsequent Chop played the forward walk beneath the upper-body swing.
The export check compares the recorded elbow, forearm and grip directions to
both game rigs, and matches each bone across the two cuts and the idle return.
[Same-camera comparison in OpenMW](../assets/mixamo_sword_combo_20261129/chop-comparison.webp).

TESTED with the earlier footwork in OpenMW 0.51. Two standing cuts left the actor
at the same world position. Starting or stopping a walk or run during a cut
switched the active lower-body group; crouching selected the native sneak pose.
On the Argonian, three Normal and two Power inputs each damaged the target
once. The exported feet were checked on both rigs for support drift, toe
clearance, placement at contact and continuity into the opposite cut.
[Standing footwork in OpenMW](../assets/mixamo_sword_combo_20261129/chop-footwork.webp).

FIXED / TESTED. The foot-plant marker previously shortened every KF bone
controller to 7.0, the reverse windup. Its gameplay clock still reached Hit
while the rendered arm stayed raised. Both banks extend to their respective
final key. The Mixamo side pose flows straight into recovery. OpenMW playback
with a marker on the weapon hand confirmed the reverse cut on a short tap.
With the active mod list, a rapid pair alternated and two isolated cuts both
opened from the right. Loading a save made during the first follow restored
the low stance and the next press opened from the right.
[Rendered wrist before and after](../assets/mixamo_sword_combo_20261129/reverse-chop-fix.webp).

### One-handed attacks with a shield

DECIDED / IMPLEMENTED. The same right and reverse cuts serve Chop, Slash and
the current ground Thrust presentation. The shield drops beside the left hip
and follows part of the chest turn. During the link into the reverse cut the
sword passes outside its rim. An opener from rest takes the right-foot step
described below. An attack begun while walking or running keeps the current
leg cycle. Both first-person arms follow the strike. Attack from READY Guard
uses the existing shield bash.

TESTED in OpenMW 0.51 with the torso uncovered. A standing pair moved the
actor about 16 units and produced two distinct native contacts. During a
rightward run the shield gait continued under both cuts. The first-person
view played the shield attack on both arms. A female Dunmer with an iron
shield and a male Argonian with a steel tower shield also completed the
standing pair. Export tests check the low shield, foot plant, native grip
and blade clearance through both cuts with iron and steel tower shields.
[Movement and attack comparison](../assets/shield_ground_20261201/relaxed-carry-and-cuts.webp).

### Standing right-foot step

DECIDED / IMPLEMENTED. An upright one-handed opening swing from rest, with the
left hand empty or carrying a shield, takes a real step forward on land. The distance target is
16 game units. In both stances the right foot lifts 6.5 units and advances
12 relative to the body. With a shield the left foot stays in front through
both cuts. It supports the opening step and then lifts to catch up.
The actor keeps the ground gained. Actual travel
depends on native acceleration, available room and whether the player takes
over movement.

A single cut brings the right foot back to its ready stance after the reverse
input window closes. A buffered or late left cut uses the planted right foot
and returns it during its follow-through. With an empty left hand the
right knee and toes point forward at the start and end of the sequence in the
[standing stance](MOVEMENT.md#one-handed-standing-stance--2026-11-29).
The reverse cut adds no second advance. A fresh
right opener can retrace an unfinished return; only the remaining fraction
of that step can add distance. Manual movement takes over the legs and the
native collision system resolves the path. Both views use the standing
advance for Chop, Slash and Thrust. Power from rest keeps its standing
commitment.

TESTED in OpenMW 0.51 with the active mod list. Back-to-back inputs gave two
native hit keys and one forward advance in both views, with either value of
`player movement ignores animation`. A sideways attack retained its lateral
path. A strafe started during an opener took over the legs. The Argonian's
held opener registered as standing Power. A tall obstacle limited the same
advance to 5.1 units. In a three-cut series only the two right cuts advanced
the player. The skeleton checks cover extracted
root travel, the rear sole's world position during the authored advance, toe
clearance, and continuity into the reverse and the ready stance.
[Standing advance at game speed](../assets/mixamo_sword_combo_20261129/standing-advance.webp).
[Short step with a shield in OpenMW](../assets/shield_ground_20261201/relaxed-carry-and-cuts.webp).

### One-handed Slash

DECIDED / IMPLEMENTED. A grounded third-person Slash with the left hand
empty or carrying a shield uses the same two Mixamo cuts for the arms and chest as Chop. The
opening cut crosses from right to left. The next cut picks up the opposite
side during the same follow-through and return windows described above.
OpenMW selects the actual attack type for each swing. Slash keeps its native
windup, Hit key and follow timing. A running Slash keeps the current armed
gait. A Slash begun at rest uses the standing step.

TESTED in OpenMW 0.51. For a Slash begun in motion the legs kept the original weapon group after a
sidestep stopped and the original left/right walk groups during strafing.
The torso and both arms played the right then left cut. Two successive
Slash hits on one target each dealt damage and paid stamina once. Releasing
side movement between cuts let OpenMW select Chop, and moving forward
selected Thrust. The active mod list also passed the direction and bone-group checks.
[Two Slash attacks in OpenMW](../assets/mixamo_sword_combo_20261129/slash-arms.webp).

### Temporary one-handed Thrust presentation

DECIDED / IMPLEMENTED. A grounded player with a drawn one-handed melee
weapon and the left hand free or holding a shield uses the alternating Chop arm motion when OpenMW
selects Thrust, including attacks made while moving forward. Both camera
views use the existing phase 4 buffer and phase 5 interruption. Returning
to idle restores the right-side opener. A running Thrust keeps the current
armed gait. A Thrust begun at rest uses the standing step.

The underlying Thrust supplies its native Hit key, damage direction and
Normal/Power handling. Swimming retains its dedicated Normal Thrust.
A new player input for deliberate land thrusts is deferred.

TESTED in OpenMW 0.51 with the active mod list, walking forward with a
longsword in each view. Two taps during phase 4 produced one reverse cut.
Both swings damaged the target as Thrust and paid stamina once each. After
a Power opener, pressing during phase 5 started the reverse on the next
frame. Changing from forward to sideways movement between attacks produced
a right-hand opener with a Thrust hit and a reverse with a Slash hit.
An isolated press after the return opened from the right in both views.
Underwater, four inputs per view covered tapping at rest, holding while
moving sideways, and tapping or holding while swimming forward. Each
produced one Normal Thrust hit key and one stamina payment.

### First-person Chop and Slash

DECIDED / IMPLEMENTED. Grounded one-handed cuts with a free left hand use
the same five phases in both views. The first-person weapon arm takes its
windup, cut and follow-through from the corresponding third-person rig.
The shoulder includes the body's turn, and the wrist and blade follow the
recorded path in actor space, including the blade roll. Both can leave the
screen. The first cut opens from the right and the reverse starts on the
left. The active clip, native Hit and Requiem attack clock determine the
transition in both views.

During phase 4, a fresh press requests one reverse at `poised`. During
phase 5 it starts the reverse from the current pose. Reaching `carry`
restores the right-side opener. The common and beast first-person banks
use the stock first-person grip in idle and the third-person phase markers.
The attack animates only the weapon arm, fingers and weapon attachment.

TESTED in OpenMW 0.51. Ten input sequences in the active mod profile produced
the same 19 native Hit keys and stamina payments in each view. The set covered
rapid taps during phase 4, immediate phase 5 reversals, Normal/Power cuts and
sheathing with a reverse queued. The assigned windup and strike durations
matched across views. The largest observed difference in the full follow
duration was 13 ms. The exported wrist paths agree within 0.03 game units
relative to each rig's resting neck through the cut and follow-through.
Blade orientations agree within 0.05° in both directions. The two normal
Chops were recorded from both cameras on the Dunmer, and the reverse Power
Slash was played on the Argonian. [Both views at game speed](../assets/mixamo_sword_combo_20261129/first-person-cuts.webp).

## Melee while swimming — 2026-11-28

DECIDED / IMPLEMENTED. While the player or a humanoid NPC is swimming, every
melee strike uses the weapon's ordinary Thrust, including axes and blunt
weapons. Unarmed attacks use the forward punch. The rule applies while
treading water or moving in any direction, at the surface or submerged.
A held player input releases one Normal strike at the existing minimum windup.
Each weapon keeps its existing Thrust damage, stamina cost and recovery.
Wading uses the ordinary land rules.

The shared swimming rule keeps the engine's original preparation clock. When
OpenMW selects Chop or Slash, its windup is hidden and the actual release,
Hit key and Follow use Thrust. The existing player and NPC contact handlers
carry that direction and Normal mode through damage and payment.

TESTED in OpenMW 0.51 with a war axe, mace, spear, claymore and bare hands.
Tap and hold each landed one thrust on the same target with identical damage
for each weapon, including the spear during fast forward swimming, the mace
during submerged lateral movement and the claymore in first person. The rule
also passed with Always Use Best Attack enabled. A swimming NPC requesting
Slash and Chop emitted Normal Thrust hits and paid the Normal stamina cost.
On shore, the same axe again produced a Power Chop on hold and a Normal Chop
on tap. Unusual third-party animation groups remain UNTESTED.

DECIDED / IMPLEMENTED. During forward swimming in third person the player's
right hand draws back, extends along the current direction of travel, then
returns to the swimming grip. This follows the actual ascent or descent and
the level surface cap. For drawn weapons, the torso, left stroke and kick
continue through contact. Bare hands use the corresponding forward punch.
The right-arm overlay follows the three existing attack phases. Only the
original Hit key can commit the attack. The first-person view and the NPC,
stationary and lateral presentations use their existing swimming attacks.

The fitted motion uses the shoulder protraction, elbow arc and wrist timing of
a Kimodo take generated between four swimming poses. Both skeletons have a
separate fit. TESTED in OpenMW 0.51 with the spear, claymore, war axe and bare
hands, including slow descending, fast ascending and fast surface spear
attacks. With the elbow refit, the shaft was within 6° of measured travel near Hit
in the level-look, descending, ascending and surface spear cases on both rigs. The original level-look underwater spear
pointed about 45° down on the common rig. Seven attacks against a target
each produced one hit and one health decrease.
[In-game comparison](../assets/swim_thrust_20261128/forward-thrust.webp) ·
[Full thrust in motion](../assets/swim_thrust_20261128/forward-cycle.webp) ·
[Source take and settings](../assets/swim_thrust_20261128/kimodo.json).

IMPLEMENTED / TESTED. An early grip folded the weapon hand about 90°. Using
the stock spear grip removed the fold but introduced 110–117° of axial wrist
roll. Removing that roll exposed a separate elbow error. At reach on the
common rig the elbow bent 50.5° toward the back of its native hinge and 39.2°
out of plane. The beast rig had the same defect (45.9° and 46.5°).

The armed stroke now uses each rig’s native spear elbow plane. From ready
to reach the elbow opens from 72° to 22° of flexion. Forearm roll blends
back into the existing carry on recovery. The shoulder aims the fitted arm
along travel. The wrist swings with the extension and has zero axial roll
through release. At reach the forearm-to-first-knuckle angle measures 20.1°
on the common rig and 20.2° on the beast rig. The shaft stays outside the
right shoulder, and the narrowest of 728 transverse spans across Robert’s
male wrist retains 93.4% of its bind length (51.7% in the pinched pose).
The fist uses its own stock impact rotation. The exported arm banks passed
signed elbow flexion, lateral deviation, grip and travel checks at both
speeds. Side and overhead views were checked in OpenMW 0.51 on a Dunmer and
an Argonian.
[Elbow before and after](../assets/swim_thrust_20261128/impact-elbow.webp) ·
[Earlier wrist correction](../assets/swim_thrust_20261128/impact-wrist.webp).

## NPC weapon animation phases — 2026-11-16

DECIDED / IMPLEMENTED: shared NPC Hit-time contact and one Normal/Power mode
extend the earlier independent phases. Scoped models and native smoke TESTED;
visual acceptance, native mid-swing save/load and full encounter balance remain
UNTESTED. [Contact receipt](../data/npc_parity/20261116_contact.json),
[earlier phase receipt](../data/npc_parity/20261116_tempo.json).

`ranged_handling` retains native AI attack choice/pursuit and owns its per-attack
state through `npc_melee_attack`. Installed Windup-ended time, relative to actual
min/max-attack keys, determines requested mode using existing attackModes
threshold0.35/0.80. `combat_stamina` admits Power only with its full quoted cost;
otherwise latch Normal. That mode supplies synthetic strength0.5/1, explicit
Combat mode, Strike duration and medium/large Follow. No later regen or target
movement upgrades it. No NPC perks, stats, running Charge or movement lock added.

OpenMW0.51 calls the release hook before delivering Windup-ended. Keep that
original Strike playing at speed0 and central start fraction0.001, just past the
exact max-attack boundary; consume ended time and set its speed through public
animation API. Never skip/cancel/replay the native release: skipping makes C++
enter Follow early; parking exactly at max requests release again. No second
animation or hit is started. Full-windup-ended-before-release is supported too.

The common19 subtype profiles/nine family fallbacks still normalize real text-key
lengths instead of multiplying native WEAP Speed twice. NPC base selectors remain
powerWindup/normalStrike/normalRecovery; Power overrides Strike/Recovery with
existing powerStrikeSeconds/powerRecoverySeconds. All phase multipliers stay1.
A straight sword has full Windup0.30s, Normal Strike/Follow0.15/0.55s and Power
0.18/0.90s before haste/slow. AI may release a partial windup; these are not a
minimum windup or a new mechanical recovery lock. Owned Strike traverses almost
the full section for either mode. Unsupported timing keys keep native speed;
nonstandard missing charge keys request Normal. Replacer acceptance is separate.

`charge_contact_assist` is now PLAYER,NPC. Player camera/input/Charge stay local
to Player. NPC selects only live current AI Combat targets at the actual Hit key,
checking same space, forward arc, real physical surface gap, weapon reach and
line of sight. Non-player bodies supply sample heights (including low creatures);
first-person player victims use existing source-height surface rays, never camera
or arm-only rendering bounds. One swing has one contact opportunity, including a
miss. The same victim adapter, Avoidance/Guard/armor/Impact, owned enchantment
payment, poison and elemental-shield retaliation receive the same unique receipt.
Early native success and native victim delivery are suppressed for owned NPC
weapons. Ranged/unarmed/armed Creatures and unsupported foreign CastOnStrike keep
their original routes. No native records or external dependencies are modified.

Cost is committed once at release and settled on Hit even on a geometric miss.
The original native release offset encodes C++'s actual strength: forced native
miss0 differs from an empty early victim retaining charge. Credit the native fee
using current native WEAP weight/encumbrance, then debit the remaining committed
Requiem cost; the price itself uses logical weight and quoted racial/alcohol
modifiers. Do not refund a whole native fee after paying in full at release:
native zero-clamping would create free Fatigue. Interrupted committed attacks
pay once; pre-release cancellation is free. Current saves retain serials,
receiver receipts and an unsettled price; loading cancels the animation and
settles that price on the next update without replay. No legacy migration.

KNOWN ISSUE: if an unusually discounted Requiem price is lower than the native
fee AND native subtraction already clamped Fatigue to0, public Lua exposes no
pre-clamp amount. The conservative branch leaves0 rather than inventing a
refund; it can overcharge the small remaining balance. Default tested prices
and ordinary exhaustion use exact net settlement. Zero min-hit/max-attack ratio
in a nonstandard clip also cannot encode native strength; those replacers need
separate verification. [Remaining gaps](../KNOWN_ISSUES.md#npc-weapon-tempo-and-mechanic-parity--2026-11-16).
[Full actor-parity audit](../audits/NPC_MECHANIC_PARITY.md).

## Attack Stamina comparison — 2026-11-14

Formula audit completed; native cross-game attack measurements UNTESTED.
Current ordinary melee cost is3.5+0.02W per release, Power7+0.35W before
perks/common discounts/armor. Official Requiem6.0.3 instead drains4/s over
active IsAttacking before its skill/mass modifiers; Power has a separate
native cost component. Reconstructed standard native Power estimates are
substantially higher than our discrete cost, but are explicitly estimates,
not a measured complete Skyrim payment. Normal comparisons depend on active
animation time. No rules or balance values changed.
[Assumptions, perk cases, tables and sources](../audits/COMBAT_STAMINA_COMPARISON.md).

## Resistance composition and Statistics metadata — 2026-11-08

DECIDED / IMPLEMENTED; scoped models TESTED / PASS, native gameplay UNTESTED.
Ordinary MR and matching ER now have independent source pools/weakness/caps,
then multiply remaining elemental damage. The existing attribute-effect owner
represents that product in one native total; damage receivers must not multiply
MR again. [Full contract](ATTRIBUTES.md#independent-magic-and-elemental-resistance--2026-11-08).

The existing read-only defense/AP queries additionally expose actual AR source
contributions, AR-to-reduction coefficient, stable per-weapon-family perk/effect
AP terms, attack factors and ranged material/expertise/effect terms. Statistics
formats these instead of estimating sources from final values. The ordinary
getArmorRating call still returns exactly one number; breakdown is opt-in.
No attack, armor, AP or Impact formula/cap/balance changes.

## No immunity after physical recovery — 2026-11-06

DECIDED / IMPLEMENTED / scoped automated models TESTED / new native gameplay
UNTESTED. At the user's request, `combat.impact.controlImmunitySeconds=0`
replaces5. Physical STAGGER/KNOCKDOWN still blocks another physical reaction
until the native animation and knockout lease/recovery/get-up finish. The next
qualifying contact is eligible immediately afterward, including a different
attacker or source: melee/unarmed/creature, ranged/thrown, perks/artifacts,
Armor/Shield charge and Armor backfire. Existing contact cooldowns, force,
damage, source permissions and Fatigue safety floors remain.

Shock has its separate0.45s reaction followed by5s target protection. Its
existing receiver sets the admission timer to reaction duration plus cooldown;
the former5s-from-application rule is superseded by the user's quoted policy.
Freeze and Ward restart lockout retain their own rules. RU/EN Stability text
now describes only the active physical reaction; physical artifact tooltips
receive no post-recovery immunity parameter. The existing lifetime helper,
current-save fields and native-knockout owner are retained; no legacy migration.

Eleven Lua syntax checks and15 focused models pass. Actual Combat checks cover
same-frame/active rejection, immediate melee→Power/thrown/charge/backfire
readmission, native get-up, current save/load and pause/Sleep conservation;
elemental receiver checks cover Shock0.45s plus5s after reaction/current save
and retain Freeze2s/5s from application. Updated UI tests
also remove stale artifact-immunity expectations; the elemental animation
fixture supplies its existing animal-owner dependency. Native timing, pack/
rapid-weapon balance and RU/EN visual acceptance remain UNTESTED.
[Pending checks](../KNOWN_ISSUES.md#no-immunity-after-physical-recovery--2026-11-06).

## Both elbows below grip in two-hand Guard — 2026-11-06

DECIDED / IMPLEMENTED. The user reports a two-hand elbow beside the face.
The earlier correction constrained only the supporting left elbow; the armed
right elbow remained above the shoulder/grip in greatsword and axe/blunt.
Roll the right palm around the actual weapon shaft:90 degrees in FP and60
in TP, in the lowering direction. This rotates the wrist's position around
the shaft as well as its orientation, allowing the forearm to approach from
below. The initial lowered-elbow TP candidate still crossed the chest and was
explicitly rejected by the user; elbow height alone is not a clearance check.

TP now places the complete paired grip in the native turned chest frame:
27 units forward from the shoulder midpoint, a6-unit lift relative to the
prior template and15 degrees of yaw relative to the shoulder line. Both elbow
poles open outward along that line with a0.6 outward/downward ratio. The hands
and weapon move/turn together, retaining native palm-to-shaft contact; the
weapon stays horizontal across the actual chest rather than the world's X
axis. This supersedes the initial TP fixed-weapon-origin/axis and fixed-left-
pose requirements. The FP lowered-grip correction remains byte-identical to
that candidate during the TP clearance work and clears the view.

Screenshot153 exposes a separate FP supporting-hand issue on the iron battle
axe. The alignment-only correction at palm-local(4.5,2,0) was rejected: its
fingers no longer enclosed the handle. That candidate is superseded.

The subsequent raw reflected `idle2c` grip is rejected for index/haft skin
penetration. Its surface-only correction is then rejected because the index,
ring and little fingers hover rather than enclose the haft. Absence of an
intersection alone is insufficient evidence of a grip.

IMPLEMENTED: reauthor the coupled FP supporting palm and finger chains.
The shaft follows palm-local negative Z at radial offset(5.72,2.12,0), and the
complete left grasp rolls-35 degrees about the real shaft at its retained
native axial station. Redistribute curl between the three finger joints so
distal pads return toward the palm and down the front of the handle. The thin
greatsword grip has its own tighter finger curves within the existing family;
axe/blunt retains room for a thicker haft. Curves start from reflected native
right-finger rotations; exact corrections live in `support_finger_rotation`.
This supersedes the raw mirrored palm frame,0.3 Y-clearance correction and
uniformly opened fingers. Preserve native axial placement and right hand/
weapon. Only left-arm/finger raise/hold/lower curves in two FP KFs change; all
three TP KFs remain byte-identical. Native entry and TP/polearm contacts retain
their prior rules. No finger length/scale, body/weapon asset or gameplay edits.

Both elbows must be below their shoulders and grips in all three two-hand
families on five rigs. Staff/spear already satisfies the right-elbow constraint
and retains its curves. The preceding elbow pass changed the right arm in FP
and both arms in TP; the latest FP support refinement is described above.
One-hand/fist/shield/recoil/bash, other fingers, static transforms,
markers/timing, runtime and ownership remain. Art values
live in the existing generator; gameplay balance is unchanged.

TESTED: all-five asset/contact/wrist/both-elbow checks, deterministic build,
two modified native KF loads and scoped retention. The optional read-only
`test_guard_skin_contact.py` skins Robert's male dark-elf FP model using its
actual weights/inverse bind transforms and clips supporting-finger triangles
against the real iron axe/claymore convex grip. Both FP assets pass1728 checked
triangles per weapon, including mixed index/hand web triangles. It now also
requires each projected finger chain to enclose the shaft, its distal axis
to return toward the palm and its rendered distal skin to approach within0.4
game unit. Measured wraps are161/182/181/135 degrees on the wide iron axe and
201/208/201/173 on the thin iron claymore; the shorter little finger has its
own lower bound. Measured distal surface gaps are0.015–0.070, with no triangle
penetration beyond the unchanged0.01 numerical contact tolerance. The preceding
surface-only pose fails specifically at index enclosure(146.5 degrees);
the older raw reflected axe fails at122 intersecting index triangles.
These are held-pose regressions, not proof for every mesh or moving transition.
Earlier `twohand_closed_support_*` and `twohand_surface_support_*` captures
show rejected grips and are not current acceptance evidence.
Final full-resolution native OpenMW0.51 screenshots review iron axe/claymore
on Robert's male dark elf and axe on female Khajiit. Actor grounding, native
torso stance, actual camera, both arm owners and equipped item are verified.
Native F12 is sent only to each isolated QA PID; third-party assets and the
user's separate game are unchanged. Both modified KF native loads,
deterministic rebuild and scoped retention pass.

TP samples along
both upper arms and forearms must clear a conservative chest envelope. The
original resources fail the right-elbow regression; the intermediate lowered-
elbow candidate fails specifically on chest clearance. Reproducibility/native
KF parsing and track comparison retain fingers/unrelated clips, static
transforms/markers and both FP files during the chest refinement. The envelope
is a skeleton-based regression proxy, not proof for every replacement mesh.
Final grounded isolated OpenMW0.51 checks greatsword/axe TP front/both sides
and a frozen intermediate sword raise on Robert's male dark elf, Robert's
female high elf and female Khajiit. Those TP and unchanged polearm checks remain
applicable to retained resources; current FP evidence is above. Actual camera/
arm owners and native torso stance are verified. Full-profile
movement, extreme pitch, all bodies/equipment/races and user acceptance remain
UNTESTED. Fully restart OpenMW to reload KFs.

| Current two-hand capture | View |
|---|---|
| [Enclosing greatsword FP](../assets/guard/twohand_enclosing_support_greatsword_fp.png) / [axe FP](../assets/guard/twohand_enclosing_support_axe_fp.png) | Robert's male dark elf, native full-resolution captures |
| [Sword front](../assets/guard/twohand_chest_clear_tp.jpg) / [right](../assets/guard/twohand_chest_clear_right_tp.jpg) / [left](../assets/guard/twohand_chest_clear_left_tp.jpg) | Robert's male dark elf |
| [Axe front](../assets/guard/twohand_chest_clear_axe_tp.jpg) / [axe right](../assets/guard/twohand_chest_clear_axe_right_tp.jpg) / [intermediate sword raise](../assets/guard/twohand_chest_clear_raise_tp.jpg) | Robert's male dark elf |
| [Female front](../assets/guard/twohand_chest_clear_female_tp.jpg) / [right](../assets/guard/twohand_chest_clear_female_right_tp.jpg) / [left](../assets/guard/twohand_chest_clear_female_left_tp.jpg) | Robert's female high elf |
| [Enclosing beast FP](../assets/guard/twohand_enclosing_support_beast_fp.png) / [front TP](../assets/guard/twohand_chest_clear_beast_tp.jpg) / [right TP](../assets/guard/twohand_chest_clear_beast_right_tp.jpg) | Female Khajiit; claw geometry reviewed visually only |

## Outward armed elbow in one-hand Guard — 2026-11-06

The December [one-handed Guard](#one-handed-guard-and-diagonal-shield-bash)
supersedes the horizontal one-handed poses and wrist roll described below.

For the armed stance, turning steps and gait under the raised arms, see
[Footwork during one-handed Guard](MOVEMENT.md#footwork-during-one-handed-guard).

DECIDED / IMPLEMENTED. The user clarifies that the right elbow holding the
weapon, not the lowered free left arm, is pressed into the torso at an unnatural
angle. TP sword/supported Guard now opens that elbow outward along the native
shoulder line while keeping it below the shoulder. Roll the grip30 degrees
around the unchanged blade axis to limit wrist bend. The horizontal blade
direction remains; the left arm stays lowered.

The next user refinement lowers the armed hand in FP and raises it in TP.
Relative to the preceding outward-elbow pose, shift the wrist **5 units down
in FP / 5 units up in TP**, retaining horizontal position and world grip
orientation. The targets relative to the native shoulder become +5 / +3 units
in height, formerly +10 / -2. Slightly open the TP elbow pole's downward
component from1.2 to1.1 to retain outward clearance on the beast stance at the
new height; existing elbow/wrist safety bounds are not relaxed. These are art
values in the generator, not gameplay balance.

Only right-arm raise/hold/lower rotations in sword/supported groups of all
five resources change for this refinement. Fingers, other Guard families,
static transforms, markers/timing, runtime and ownership remain. This refines
the earlier right-arm poses/captures below and supersedes their FP byte-retention
and unchanged-hand-position requirements only for this height refinement.

TESTED: all-five asset checks, reproducible build and native parsing of changed
KFs; FP/TP height outcomes, TP outward elbow placement, height below the
shoulder and wrist swing below45 degrees. Previous assets fail the height
regression. Independent native-parent FK comparison verifies the exact
minus/plus5 height delta, unchanged horizontal hand position and world grip
orientation; retained tracks cover left arms, fingers, other families and all
markers/static transforms. Isolated grounded OpenMW0.51 checks sword/dagger
FP, TP front/right on Robert's male dark elf and female Khajiit; Robert's
female high elf covers sword TP front/right and dagger TP front. Actual arm
owners, camera and native torso stance are verified. Full-profile motion,
every body/equipment/race/extreme-pitch combination and user acceptance remain
UNTESTED. Fully restart OpenMW to reload KFs.

| Current height refinement | View |
|---|---|
| [Lower sword](../assets/guard/onehand_height_sword_fp.jpg) / [lower dagger](../assets/guard/onehand_height_dagger_fp.jpg) | FP, Robert's male dark elf |
| [Higher sword](../assets/guard/onehand_height_sword_tp.jpg) / [right side](../assets/guard/onehand_height_sword_side_tp.jpg) / [higher dagger](../assets/guard/onehand_height_dagger_tp.jpg) | TP, Robert's male dark elf |
| [Female](../assets/guard/onehand_height_female_tp.jpg) / [beast](../assets/guard/onehand_height_beast_tp.jpg) | TP, Robert's female high elf / female Khajiit |

Earlier outward-elbow validation also covered both sword TP sides and a frozen
intermediate raise. Those captures below precede the current height refinement.

| Previous right-elbow capture; height superseded above | View |
|---|---|
| [Sword front](../assets/guard/onehand_outward_right_sword_tp.jpg) / [right side](../assets/guard/onehand_outward_right_sword_side_tp.jpg) / [left side](../assets/guard/onehand_outward_right_sword_left_tp.jpg) | TP, Robert's male dark elf |
| [Intermediate raise](../assets/guard/onehand_outward_right_raise_tp.jpg) / [dagger front](../assets/guard/onehand_outward_right_dagger_tp.jpg) / [dagger side](../assets/guard/onehand_outward_right_dagger_side_tp.jpg) | TP, Robert's male dark elf |
| [Female front](../assets/guard/onehand_outward_right_female_tp.jpg) / [female side](../assets/guard/onehand_outward_right_female_side_tp.jpg) | TP, Robert's female high elf |
| [Beast front](../assets/guard/onehand_outward_right_beast_tp.jpg) / [beast side](../assets/guard/onehand_outward_right_beast_side_tp.jpg) | TP, female Khajiit |

## Lowered free hand in one-hand Guard — 2026-11-06

DECIDED / IMPLEMENTED. The user rejects raising the free left hand and reports
TP arm/chest intersection. For both sword and supported one-hand Guard
(dagger, one-hand axe/blunt), retain the native `idle1h` rotations of the entire
left clavicle/arm/hand/finger chain throughout raise, hold and lower. The arm
stays down beside the body; it neither raises a fist nor supports the right
wrist. Preserve each rig's native stance, including the beast's hunched idle.
Right weapon poses, other families, static translations, timing and existing
arm-lane ownership remain unchanged. No torso/camera or body-mesh edits.

Read-only reference inspection of original N'Garde1.4.3 confirms two styles:
the sword leaves the left hand down; supported one-hand raises an open palm
under the right wrist. The user's final choice is the lowered arm for both
own families. Only reference screenshots are retained here; no N'Garde
animations are imported and its disabled dependency remains disabled.

TESTED: all-five asset checks require unchanged native left-chain rotations
at every owned key; TP checks additionally require elbow/wrist below the
shoulder and outside its lateral plane. The pre-fix resources fail the new
regression. Deterministic generation, native KF parsing and comparison with
the pre-task snapshot retain all right-arm/other-family keys, markers and
static transforms. Isolated grounded OpenMW0.51 checks cover front/both sides,
a frozen intermediate raise and dagger side/FP on Robert's male dark elf,
Robert's female high elf and female Khajiit; stock male dark elf covers
sword/dagger FP and left TP. Actual camera, arm owners and native torso stance
are verified. The final view is still subject to user acceptance. Full-profile
motion/combat, every body/glove/equipment/race and extreme pitch remain
UNTESTED; skeletal clearance alone does not establish every mesh surface.
Fully restart OpenMW to reload the KFs.

| Previous free-hand correction capture; right-arm pose superseded above | View |
|---|---|
| [Sword front](../assets/guard/onehand_left_rest_sword_tp.jpg) / [left side](../assets/guard/onehand_left_rest_sword_left_tp.jpg) / [right side](../assets/guard/onehand_left_rest_sword_right_tp.jpg) | TP, Robert's male dark elf |
| [Intermediate raise](../assets/guard/onehand_left_rest_raise_tp.jpg) / [dagger side](../assets/guard/onehand_left_rest_dagger_tp.jpg) | TP, Robert's male dark elf |
| [Sword FP](../assets/guard/onehand_left_rest_sword_fp.jpg) / [dagger FP](../assets/guard/onehand_left_rest_dagger_fp.jpg) | FP, Robert's male dark elf |
| [Female side](../assets/guard/onehand_left_rest_female_tp.jpg) / [beast side](../assets/guard/onehand_left_rest_beast_tp.jpg) | Robert's female high elf / female Khajiit |
| [Original N'Garde sword](../assets/guard/ngarde_reference_sword_tp.jpg) / [original supported hand](../assets/guard/ngarde_reference_supported_fp.jpg) | Read-only N'Garde1.4.3 reference; superseded by own set |

## Closed unarmed Guard fingers — 2026-11-05

2026-12-06 DECIDED / IMPLEMENTED. В третьем лице блок с пустыми руками
использует положение локтей и кистей из первого кадра `Boxing.fbx`.
В одноручной стойке впереди правое плечо, поэтому поза зеркальна относительно
записи. Запястья привязаны к положению головы при сборке клипа, кулаки слегка
подняты до подбородка. При подъёме из стойки руки огибают бёдра. Варианты
для шага и приседа используют свои начальные положения с запасом для коленей.
Переходы занимают только дорожки рук. Подъём длится 0,18 с, опускание 0,24 с.
[Подъём, удержание и опускание](../assets/boxing_idle_20261205/boxing-block.webp).

TESTED офлайн. Для трёх скелетов проверены положение кистей относительно
головы, совпадение поз на границах подъёма и опускания и чтение KF в OpenMW.
На обеих моделях Robert проверены пересечения рук с ногами на выборке фаз
шага, поворотов и приседа. UNTESTED в игровом окне.

DECIDED / IMPLEMENTED. Unarmed Guard uses inward palms, lowered elbows and
closed fingers on five rigs. Screenshot148 then exposes the rear upper arm
crossing the turned chest. TP elbow poles now follow the native shoulder line
outward as well as downward, keeping that arm in front of the torso. FP fists
are slightly closer to the center at the user's request. Native torso, neck and camera remain
with their owners; no body mesh or third-party animation edits.

The user's next correction requires straight TP wrists. The fist's long axis
now follows its forearm, retaining axial palm turning in the forearm rather
than forcing a vertical hand through wrist flexion. Both TP Hand tracks stay
straight throughout owned raise/hold/lower keys, including the lower endpoint;
normal native entry/exit blending stays. Palms remain directed inward but may
tilt with the forearm. TP straightening changes only the unarmed Hand curves,
retaining arms/fingers. Earlier bounds permitting wrist bend do not satisfy
this requirement.

FP spacing refinement IMPLEMENTED: shift each wrist inward by 2.5 units,
reducing their horizontal separation by 5 units. The follow-up adds 1 unit per
hand to the first spacing adjustment. Height, depth, palm orientation,
finger shape and timing remain. Only the two FP unarmed arm curves change;
all three TP files are byte-identical to the straight-wrist version.

Digits curl/adduct without gaps. The outer digit/group has a gentler distal
curl to avoid the reported hooked pinky. The thumb stays folded against the
index/middle on the exterior, with extra palm-normal clearance so it does not
cut into the middle finger. This refines the earlier tucked/loose/pressed thumb
iterations; their captures are historical. Only unarmed raise/lower arm/finger
curves change; other families, timing/static transforms and runtime are retained.

TESTED: all-five palm/elbow/wrist, shoulder-plane arm clearance, compact finger,
outer-digit curl and exterior thumb invariants; deterministic build/native loads
and retained-track comparison. Previous assets fail the added chest/thumb
regressions. Grounded isolated OpenMW0.51 captures inspect held FP/front/both
TP sides and a frozen intermediate raise on selected stock/Robert's male,
Robert's female high elf and female Khajiit, with camera/arm/torso ownership
verified. User visual acceptance, full moving/combat/body/glove/race coverage
remain UNTESTED; skeletal bounds alone cannot establish surface contact on
arbitrary body meshes. Full restart is required to reload KFs.
The strict TP wrist-axis regression checks every raise/lower key and rejects
the preceding held pose. Current wrist captures supersede earlier TP fist
orientation captures; broader acceptance remains UNTESTED.

| Current unarmed capture | View |
|---|---|
| [Front](../assets/guard/straight_wrist_tp.jpg) / [right](../assets/guard/straight_wrist_right_tp.jpg) / [left](../assets/guard/straight_wrist_left_tp.jpg) | TP, Robert's male dark elf |
| [Closer FP fists](../assets/guard/fp_closer_fists_v2.jpg) / [previous FP spacing](../assets/guard/unarmed_clearance_fp.jpg) | FP, Robert's male dark elf |
| [Intermediate raise](../assets/guard/straight_wrist_raise_tp.jpg) | TP, Robert's male dark elf |
| [Female straight wrist](../assets/guard/straight_wrist_female_tp.jpg) / [side](../assets/guard/straight_wrist_female_left_tp.jpg) | TP, Robert's female high elf |
| [Stock](../assets/guard/fp_closer_fists_stock_v2.jpg) / [beast](../assets/guard/fp_closer_fists_beast_v2.jpg) | FP, stock male dark elf / female Khajiit |
| [Stock straight wrist](../assets/guard/straight_wrist_stock_tp.jpg) / [beast straight wrist](../assets/guard/straight_wrist_beast_tp.jpg) | TP, stock male dark elf / female Khajiit |

## Natural supporting elbow in two-hand Guard — 2026-11-05

The supporting left-arm correction remains. The right-arm pose and captures
here precede the [both-elbow correction](#both-elbows-below-grip-in-two-hand-guard--2026-11-06).

IMPLEMENTED after the user's rejection of the left elbow in the horizontal
two-hand poses below. The supporting elbow now stays below its shoulder and
grip for greatsword, axe/blunt and staff/spear on all five rigs. The left grip
can roll around the weapon's real attachment axis instead of retaining a rigid
orientation relative to the right hand. Its axial location, palm-to-shaft
offset and shaft direction in the palm remain native: fingers keep contact
while the forearm approaches from below. Polearm receives a small additional
weapon roll about that same axis; its horizontal direction is retained.

This supersedes the rigid relative-hand-orientation requirement for two-hand
Guard in the earlier section. Raise/lower endpoints and durations, arm-only
ownership and static skeleton transforms remain. Only the three two-hand
families change; fists, one-hand, shield/recoil/bash and runtime are retained.

TESTED: all-five asset geometry checks enforce supporting elbow below shoulder
and wrist, bounded wrist bend, horizontal weapon axes and native shaft contact
in place of raw hand-pair distance/orientation. The elbow regression fails on
the pre-fix polearm asset. Isolated grounded OpenMW0.51 captures cover all three
families on Robert's male dark elf, including FP/front/both side views; selected
greatsword/spear sets cover stock male dark elf and female Khajiit. Broader
native scope and pending user acceptance are in
[KNOWN_ISSUES](../KNOWN_ISSUES.md#two-hand-guard-supporting-elbow--2026-11-05).

| Corrected supporting-arm capture | View |
|---|---|
| [Greatsword](../assets/guard/support_greatsword_tp.jpg) / [left side](../assets/guard/support_greatsword_left_tp.jpg) / [FP](../assets/guard/support_greatsword_fp.jpg) | Robert's male dark elf |
| [Axe left side](../assets/guard/support_axe_left_tp.jpg) / [FP](../assets/guard/support_axe_fp.jpg) | Robert's male dark elf |
| [Spear](../assets/guard/support_polearm_tp.jpg) / [left side](../assets/guard/support_polearm_left_tp.jpg) / [FP](../assets/guard/support_polearm_fp.jpg) | Robert's male dark elf |
| [Beast spear](../assets/guard/support_beast_polearm_tp.jpg) / [left side](../assets/guard/support_beast_polearm_left_tp.jpg) | Female Khajiit |

## Clearer fist and weapon Guard poses — 2026-11-05

For current one-handed poses see [one-handed Guard](#one-handed-guard-and-diagonal-shield-bash).

The fist's finger shape and its captures here are superseded by the closed-fist
correction above; its arm/elbow placement is retained.

DECIDED / IMPLEMENTED. Following the user's visual review, unarmed Guard turns
the palm sides toward the actor and raises hands with curled fingers before
the face with elbows below shoulders and wrists. Weapon Guard brings the blade/shaft
across the chest, approximately horizontal, for supported one-hand, sword,
greatsword, axe/blunt and staff/spear. FP placement keeps the held weapon visible.
FP one-hand grips also roll around the unchanged weapon axis to put the armed
elbow below the wrist and clear the camera view, including short daggers.
This refines the own resources below; shield Guard, recoil/bash, gameplay,
raise/READY/Perfect/lower durations and animation ownership stay unchanged.

The two-hand elbow/grip constraint and two-hand captures in this section are
superseded by the correction above; other families retain these poses.
Targets are authored against each native stance's torso/neck frame, with
grip-aware elbow placement and forearm pronation. Both hands of two-hand grips
move as a rigid pair; beast clavicle reconstruction fits the pair together
before IK. Beast FP fists use the hash-checked native beast `idlehh` frame
instead of the human fallback; other beast FP weapon families retain their
existing source. The generator therefore needs four official KF inputs.
Affected raises/lowers use short-arc spherical rotation with symmetric eased
acceleration; shield curves retain their prior rotations.

TESTED: reproducible five-rig output, native KF loading, native-stance palm/
elbow/weapon-axis geometry, bounded wrist bend, full relative two-hand grips,
continuous keys and unchanged markers/static transforms/shield clips. Isolated
OpenMW0.51 verifies final held poses with actual camera/arm owners and grounded
native stances. The capture scope and remaining visual checks are recorded in
[KNOWN_ISSUES](../KNOWN_ISSUES.md#clearer-guard-poses--native-acceptance--2026-11-05).
User acceptance and the complete body/equipment/movement matrix remain UNTESTED.

| Refined native capture | View |
|---|---|
| [Inward fists](../assets/guard/fist_inward_fp.jpg) / [lowered elbows](../assets/guard/fist_lowered_elbows_tp.jpg) / [side](../assets/guard/fist_side_tp.jpg) | FP / TP, Robert's male dark elf |
| [Sword](../assets/guard/horizontal_sword_tp.jpg) / [greatsword](../assets/guard/horizontal_greatsword_tp.jpg) / [spear](../assets/guard/horizontal_polearm_tp.jpg) | TP, Robert's male dark elf |
| [Greatsword](../assets/guard/horizontal_greatsword_fp.jpg) / [spear](../assets/guard/horizontal_polearm_fp.jpg) | FP, Robert's male dark elf |
| [Sword](../assets/guard/horizontal_sword_fp.jpg) / [dagger](../assets/guard/horizontal_supported_fp.jpg) | FP, Robert's, corrected armed-elbow clearance |
| [Beast fists](../assets/guard/beast_fist_inward_fp.jpg) / [beast greatsword](../assets/guard/beast_horizontal_greatsword_tp.jpg) | FP / TP, female Khajiit |
| [Stock fists](../assets/guard/stock_fist_side_tp.jpg) / [female greatsword](../assets/guard/female_horizontal_greatsword_tp.jpg) | TP, stock male dark elf / Robert's female high elf |

## Shield facing and the crosshair

DECIDED / IMPLEMENTED. In first and third person, a player's readied shield
covers the horizontal sector centred on the aiming camera. Moving sideways or
backward keeps the threat in front of the crosshair covered. The existing
shield arc is 160° wide. A preview, vanity or static camera uses the actor's
facing for protection. NPCs use their own facing.

In third person with a drawn one-handed weapon, the shield stands upright
in front of the chest with a visible gap. The left elbow stays bent. The
ground gait sets the chest and shoulder angle independently of Guard.
Raising and lowering the shield moves the left arm while the torso and
sword continue the current stride. The face stays level through a step
or run. On raise and release the shoulder and elbow turn the plate together
while the forearm stays inside its strap. Letting go returns the
shield to the hip. The ground animation fits the shield arm to the current
shoulder at each phase of the step. The physical Guard still supplies the
gesture timing and hit markers. The neck and head follow the gait through
raise, bash, impact recoil and release.
[In-game comparison](../assets/shield_ground_20261201/neck-openmw.jpg).

TESTED. A male Dunmer with an iron shield, a female Dunmer with a steel
tower shield and a male Argonian with a steel shield kept their ground gait
through raise, hold and release in all four Walk and Run directions.
Controlled melee and ranged contacts in OpenMW 0.51 in first and third person reduced damage
from sources straight ahead and on either side inside the sector. Contacts
outside the sector and behind the player retained full damage. Lua regression
checks cover both edges at 79° and 81° and turning the preview camera. The
exported shield socket faced level and forward across all 21 source clips
on each third-person rig. Raise, release, hit recoil and bash were sampled
through each gait to check for a downward dip. On the two humanoid body
meshes the iron, steel and steel tower shield meshes cleared the front of
the chest through the sampled standing, walking and running cycles.
[Shield facing](../assets/shield_ground_20261201/facing.webp).
[Current spacing and tilt in OpenMW](../assets/shield_ground_20261201/upright.webp).

## Own Guard resources and shield bash — 2026-11-05

DECIDED / IMPLEMENTED. Requiem replaces the N'Garde resource dependency with
seven own Guard families on five humanoid rigs: shield, unarmed, supported
one-hand, sword, greatsword, axe/blunt and staff/spear. Each has an authored
raise and lower; shield also has a defensive recoil and a face-forward bash.
Only arm lanes are claimed, preserving native torso, camera, movement and
weapon attachments. Two-hand grips retain their native relative geometry;
beast clavicle offsets are reconstructed with IK on static translations.
Free-arm axial rotation stays in forearm pronation for smooth bodies.

The existing Guard owns all protection, costs, NPC decisions and item powers.
Raise durations remain **0.18 s** for one-hand/unarmed and **0.20 s** for
shield/two-hand; the terminal `stop` key still opens READY and Perfect.
View changes rebind a held pose or continue an in-flight shield movement at
its previous progress. Returning from recoil/bash does not reopen Perfect.
Native torch priority is respected, as are other authored animation owners.

At the user's request the new shield bash supersedes the rejected October25
reuse experiment. Hold shield Guard until READY, then press Attack. One press
plays one **0.68 s** movement: gather, drive the shield face forward, return
to Guard. Use remains consumed until its own release, even if Guard is released
first. Equipment/stance/menu/incapacitation/load/inactive cancel the movement.
A deliberate bash can replace a short defensive recoil; contact recoil cannot
restart or replace an in-flight bash.
This is **animation only**: bash damage, contact, stagger, XP and its own Fatigue
payment are NOT IMPLEMENTED and intentionally deferred. Existing Guard holding
costs/protection continue; NPCs do not acquire a new bash decision.

Contact audio uses five unmodified Kenney Impact Sounds under CC0, with source
hashes and the original notice in `THIRD_PARTY_LICENSES/KenneyImpactSounds*`.
Sparks and their supplementary skeleton nodes are removed for now. No external
mod code/data/assets are modified or copied. N'Garde can be removed completely;
[profile instructions](COMPATIBILITY.md#ngarde--removed-resource-dependency--2026-11-05).

TESTED:21 scoped Lua consumers, three runtime syntax targets, reproducible
five-rig assets/native KF loading and asset/grip/bash/audio invariants. Isolated
OpenMW0.51 runs without N'Garde exercise the actual Guard owner, READY, held/new
Use presses, return without Perfect reset, interruption, FP/TP rebuilding both
while holding and mid-bash, lowering and all five audio files. Input values in
that native fixture come from a deterministic test bridge. Static poses cover
stock/Robert's male dark elf, Robert's female high elf, female Khajiit and male
Argonian; both view mode and actual arm owners are checked. Full-profile native
input/combat, every equipment/body/custom-creature combination and subjective
visual/audio acceptance remain UNTESTED.

| Own native capture | View |
|---|---|
| [Held shield](../assets/guard/shield_held_fp.jpg) / [forward bash](../assets/guard/shield_bash_fp.jpg) | FP, stock body |
| [Held shield](../assets/guard/shield_held_side.jpg) / [forward bash](../assets/guard/shield_bash_side.jpg) | TP side view, Robert's |
| [Sword](../assets/guard/sword_guard_fp.jpg) / [polearm](../assets/guard/polearm_guard_fp.jpg) | FP, stock body |
| [Female greatsword](../assets/guard/female_greatsword_fp.jpg) / [Khajiit greatsword](../assets/guard/khajiit_greatsword_tp.jpg) | Robert's FP / beast TP |

## Guard feedback requires contact — 2026-11-01

Historical spark behavior is superseded by the own-resource implementation
above: sparks are now deferred, while real contact still owns sound/recoil.

IMPLEMENTED / actual Guard models TESTED / native presentation UNTESTED. Bare
hands never emit metal sparks for BLOCK, PERFECT or contact GuardBreak; contact
sound and physical protection remain. A held stance depleting Fatigue has no
contact, so it emits neither sparks nor a shield-hit animation. Normal lowering
to idle and the existing break/resource/recovery rules remain. Genuine weapon/
shield contact still emits sparks, including an impact that breaks Guard.
No external assets or mod changes.

## Distant ranged crime — 2026-10-31

DECIDED / IMPLEMENTED inside Requiem; focused models verified, OpenMW gameplay
UNTESTED. An ordinary or Ordinator guard who can see a peaceful NPC hit by an
exposed player's arrow or crossbow bolt may report it from the victim's side of
the city. The guard must be within native `fAlarmRadius` of the victim and outside
that radius around the shooter. The guard needs an unobstructed view of the
impact; an open attack does not require a second sightline to the distant player.
Sneaking or invisible shots stay on the ordinary native route. A miss, canceled
hit, nonpositive final Health damage, or an already hostile target cannot open
an incident. Eligibility is conservative for lawful combat and unavailable data.

The existing Combat chain captures the physical contact and the final damage
before stock HitAction. Requiem keeps the original peaceful opening during the
victim's retaliation. Losing that Combat, leaving the active area or dying ends
the local encounter. A settled peaceful hit cannot authorize a later independent
Combat. Only an eligible, live, mobile and independent reporting
guard counts; other combat, following, incapacitation and blocked sight exclude
a witness. Current guard checks use existing guard class IDs and blindness range.
The same standard alarm radius covers adjacent exterior cells in the same space.

The Marksman global bridge compares pre-hit and immediately post-native bounty
and conservatively checks for possible native Alarm >= 100 reporters in both
snapshots. It adds only missing `iCrimeAttack` and/or `iCrimeKilling` through
`Player.setCrimeLevel`. Each encounter owns one assault, and murder requires a
matching lethal player damage batch and confirmed death. If another damage
source makes the kill ambiguous, only assault can qualify. An Alarm=100 victim
may already have reported the assault before dying: the verified native assault
increase does not preclude an otherwise unwitnessed native murder being charged
by a guard at the victim. Overlap and unexplained bounty changes suppress the
supplement rather than risk a second charge. Several guards can pursue for one
report. No second `commitCrime`, fabricated victim or extra damage is issued.

Qualifying guards use native Pursue(player) without canceling their routines.
A cleared bounty ends pursuit; native UI displays its own localized crime notice
on bounty increase. The supplement does not set private Alarmed/crime IDs,
modify faction/disposition, or guarantee a forced-arrest greeting. Normal Guard
class dialogue also has voluntary surrender/pay/jail/resist branches at positive
bounty. Exact dialogue selection and Ordinators need a native check.

Developer config `combat.rangedCrime`: witness reply timeout **1 s**; a peaceful
non-retaliating victim can open a new encounter after **10 s** without a shot.
Both fines and all alarm distances retain the installed native GMSTs. Current
saves retain hit serials, encounter ownership, pending witness decisions and
supplemental accounting. No migration, registration, dependency or engine edits.
[Live evidence, limitations and retest](../KNOWN_ISSUES.md#distant-ranged-crime-misses-guards-near-the-victim--2026-10-31).

## Quest fist duel integration — 2026-10-29

IMPLEMENTED / scoped models TESTED / native gameplay UNTESTED. Opt-in Garding
session adds one earliest veto and one final post-armor/difficulty Health clamp
to the existing Combat chain. Only the exact active unarmed pair is eligible;
ordinary combat outside a session retains its previous formulas and owners.
Both participants surrender at20% and retain at least1HP; queued-hit reservation
and terminal admission prevent a second same-frame punch from killing them.
Quest outcome waits for native Health confirmation; no direct damage write,
parallel attack pipeline or generic knockdown-to-victory conversion.
[Full rules, native bridge, saves and limits](QUEST_DUELS.md).

## Full unarmed Guard — 2026-10-29

DECIDED / IMPLEMENTED;3 Lua syntax checks and6 focused/shared models PASS;
native gameplay UNTESTED. A READY bare-hand Guard fully
absorbs eligible unarmed melee while the existing contact Fatigue cost is
payable. Central combat.guard.absorption.handtohand base/cap are1.00/1.00
(previously0.10/0.60). Unlike weapon/shield ordinary absorption, hands do not
scale down with the current Fatigue ratio. Perfect hands use at least this
ordinary absorption, so timing cannot downgrade a full block to the shared75%.
Perfect keeps its existing cost discount, attacker recoil, XP and perk hooks.

Preserve the shared eligibility gate before ordinary AND Perfect: Melee, no
attacking weapon, and Player/NPC/native-biped Creature attacker. Hands do not
block armed hits, physical projectiles, magic or nonbiped animal bites/claws.
Same-actor Guard applies identically to Player/NPC/biped defenders; existing
NPC tactical decisions are unchanged. READY, front arc120 degrees, holding2FP/s,
contact cost4+0.30*absorbedRaw, insufficient-Fatigue partial absorption and
GuardBreak0.75s retain their current owners. Full protection is a paid successful
block, not invulnerability during exhaustion, raising or recovery. Weapon/shield
balance, damage and native contact/animation pipelines are unchanged.

RU/EN Guard settings explain the restriction. No new state, registration,
native addon, dependency changes or old-save migration. Current save/load uses
existing Guard lifecycle. [Pending native checks](../KNOWN_ISSUES.md#full-unarmed-guard--2026-10-29).

## Warrior and Thief birthsign bonuses — 2026-10-28

IMPLEMENTED / scoped models TESTED / native UNTESTED; numbers TEST / NOT FINAL.
Warrior weapon damage10 uses existing melee/shortBlade/ranged pure consumers,
excluding unarmed/poison/enchants; directional melee AP10/Thief5 retain Normal
half/Power full. New ranged AP10/5 adds independently of ammo expertise, scales
with bow draw, and shares the80% cap and tooltip/character-sheet values. Lord
uses ordinary Shield25 and MR15. [Rules](BIRTHSIGNS.md#воин-лорд-и-ресурсы).

## Physical contact outside rendering bounds — 2026-10-28

DECIDED / IMPLEMENTED; captured-pose regression TESTED with modeled physics;
native replay after correction UNTESTED. The user's two native F8 marks worked
and exposed a real false rejection, not only first-person perspective. Mark2,
strike24: visual `broadGap=201.705` exceeded Reach115.2, but diagnostic opposing
physics rays at that same Hit found the exact racer and Player surfaces at
86.774 and81.963. The racer's visual bottom was108.694 above an observed physical
surface. Rendering bounds therefore cannot safely exclude its collider.

Remove only the visual broad-distance admission gate from the existing player
selector; retain broadGap in evidence. Rendering height samples, front/pitch,
exact opposing physics witnesses, strict unchanged Reach and eye LOS remain.
No navmesh radius, permissive fallback, extra range or attack replay is added.
Physical candidates can cost up to two opposing ray pairs at ordinary Hit;
the existing Charge-window schedule is unchanged. Independent displaced visual/
physical boxes reproduce the observed sample plane and strict range boundary;
restoring the old gate makes the new regression fail. Rendering-height sampling
and irregular physical shapes remain separate limits requiring native checks.

The other marked strikes had sampled gaps123.686 and115.22254 against115.2;
these are measured sample-pair distances, not proof of the true closest body
points or visual weapon trajectory. Basic native F8 snapshot/report operation
is TESTED by the two marks; rebind, complex final outcomes and this repair's
native contact feel remain UNTESTED.

## Player-marked melee contact evidence — 2026-10-28

DECIDED / IMPLEMENTED; focused mocked-API models TESTED; basic native F8/report
TESTED by two user marks; broader input/result verification UNTESTED. The user
can press F8 shortly after an apparently missed
melee strike. Rebind it in Requiem / Debug; a custom binding replaces F8 and
clearing it restores the fallback. Rising edges only; menus/pause consume the
key without queuing a report, and a held key at load cannot mark an attack.

Extend the existing PLAYER `charge_contact_assist` owner; do not add another
attack/collision authority. Keep immutable, plain-data evidence for at most8
outcomes over the last8 real-time seconds. Record source/target identity and
pose, first observed released-strike pose (not a claim of the exact native
release instant), Hit-time pose, current Reach, bounds, selected/rejected actor,
reason, physical sample endpoints/colliders/gaps and LOS. Keep at most4 nearest
actors within1024. Optional extra samples for early bounds/arc/pitch rejects
are explicitly `diagnosticOnlySamples`: they never admit a hit, extend Reach,
replay an attack or modify controls. No per-frame physics logging and no physics
query on the mark key. Charge keeps its earlier swept witness separately.

An explicit mark prints `[Requiem:MeleeMark] MARK`, `SWING`, `CANDIDATE` and,
when needed, `RESULT` rows to openmw.log, with mark and exact contact/strike IDs.
This manual request alone bypasses the master automatic-debug-log switch; the
settings describe that exception in RU/EN. A small message confirms the mark.
If the current released strike has not reached Hit, follow only that exact
serial for at most1s, without forcing or delaying the attack. Repeat-key
cooldown0.35s limits manual report bursts.

`CONTACT` means geometry admitted, not damage guaranteed. The existing victim
adapter reports the same contact's Combat result, observed HP before/after and
pending-enchantment/cancelled/resolved/error stage. The existing paid-enchantment
resume uses that same read-only observer, so its initial suspension is not
reported as a final miss. Result collection adds no Hit call, HP write or roll.
An already requested mark receives its late result; otherwise result snapshots
are silent. No receipt validation result is inferred from a missing reply.

Current saves preserve only monotonically increasing mark numbering alongside
the existing contact serial. Evidence, key state and pending mark/result
subscriptions are transient and cleared on load; no old-save migration.
Central values: `combat.meleeContact.diagnostics`. Weapon handling and player
contact admission remain unchanged. Native key/rebinding, exact visually
disputed contacts and async result delivery still need user verification.
[Pending checks](../KNOWN_ISSUES.md#player-marked-melee-contacts--2026-10-28).

## Short creature bites share owned contact — 2026-10-28

IMPLEMENTED; focused contact/shared-consumer models PASS. The10 reviewed rats and
3 Kwama Foragers now use32/48 physical surface-gap reach at actual Hit, replacing
their previous native128-unit reach. Other creatures, global combat distance and
weapons retain their prior values. Existing creature attack/navigation and victim
Combat owners are extended; shared opposing-ray geometry preserves player weapon
contact. Native success is suppressed only for those exact unarmed sources, with
an early victim gate rejecting duplicate native events before observers.

Owned contacts restore permanent carrier disease by the native transfer chance
and matching resistance/weakness before Combat. The existing elemental-shield
snapshot/ACK owner restores retaliation for owned creature contacts; Creature
uses native magicSkill while NPC/Player use Destruction. Guard, Armor/AP,
Avoidance, Impact and resolved Magic remain shared. No native Reflect or external
code edits. Native acceptance TESTED: four aggressive variants approach and
cause Player HP loss; exact reach boundary, native disease/shield retaliation,
foreign/swim control and current-save transitions remain UNTESTED.
[Detailed contract/results](NPC_AI.md#short-physical-bites--2026-10-28),
[native evidence](../data/animal_balance/20261028_small_bites.json),
[pending checks](../KNOWN_ISSUES.md#short-bites--native-validation-2026-10-28).

## Poison-paralysis shared knockout consumer — 2026-10-27

IMPLEMENTED; basic native Player Scrib KO entry/release/recovery TESTED; other
native cases UNTESTED. Poison paralysis now leases the existing Combat singleton
as `poison-paralysis:<activeSpellId>`. Sleep/combat/poison share one reversible
Fatigue offset with independent leases; no ledger/physical Impact rule changed.
Poison's own PR50/Cure/source/10s immunity remains its admission authority, without
physical force, perk or shared physical-reaction immunity requirements. No native
Paralyze, fake hit, parallel animation/resource writer, interruption of another
owner or wake-on-hit. Current saves adopt existing keys; failed releases retry.
[Poison contract](ALCHEMY.md#poison-paralysis-causes-native-knockout--2026-10-27).

## Reviewed animal innate attack effects — 2026-10-27

IMPLEMENTED; numeric TEST / NOT FINAL; native gameplay UNTESTED. The common
Combat owner now reads approved exact animal profiles through `animal_combat`.
Specified natural AP is the final nominal25/15/10/15/20% contribution without
human weapon expertise/Normal half scaling; unspecified animals keep the existing
creature-unarmed fallback. Normalization, physical damage, hound attacks, common
armor/caps and other weapon/perk paths remain unchanged.

Designated actually playing native attack3/swimattack3 groups authorize heavy
or head Power control; native random strength alone cannot do so. Horker/Durzog
heavy stagger is multiplied by1.5. Bears/Kagouti/running Boars still require
existing force/size/exhaustion/Guard and shared control admission. Boar running
proof observes only its own motion/animation, with a bounded target witness and
query/reply fallback. No AI/movement takeover, reaction-immunity bypass or physical
damage replay. Running proof cannot upgrade a reaction already admitted.

Final successful-hit handling applies animal venom or Shalk Fire20 once after
physical defenses, rejecting avoidance/block/lethal/corpse/duplicate contacts.
Poison uses the existing receiver; fire uses native owned contact effects with
ordinary resistance/absorption and no projectile Ward/Mirror or native Reflect.
[Full scope/config/contract](NPC_AI.md#runtime-trait-assignment--2026-10-27),
[native checks](../KNOWN_ISSUES.md#animal-abilities-and-runtime-trait-packages--native-validation-2026-10-27).

## Final shield held-resource profiles — 2026-10-25

IMPLEMENTED; actual Player/NPC/biped Guard models PASS, native gameplay UNTESTED.
Generalize existing Eleidon held healing to configured fixed Health/Fatigue:
Goblin1HP/s and Darksun5FP/s, after unchanged hold cost and only valid READY
with the actual shield. Cap without revival, percentage/max-resource scaling,
restoring broken Guard or cancelling native knockout debt. Ordinary source
fast path avoids Smithing lookup; registered generated origins retain powers.
Eleidon/Blood Feast and rejected shield-bash removal remain unchanged.
[Item contract](ITEMS.md#final-three-worn-shields-official-enchanted-scope-complete--2026-10-25).

## Shield bash animation experiment — 2026-10-25

Historical reused-animation experiment; the own forward-bash preview above
supersedes its deferral. The rejected reuse itself is not restored.

DECIDED / IMPLEMENTED: removed at the user's request after their native visual
trial. The hand sits to the side during Guard and the original block reaction
does not read as an attack against the opponent. This experiment is rejected
for the current stage; shield bash is deferred.

Remove the Attack/Use gesture, its input latch, animation handover/restore and
transient lifecycle, developer config and dedicated prototype test. Ordinary
Guard and its actual incoming-hit feedback, protection, Fatigue, Perfect and
held/contact shield powers retain their pre-experiment implementation. No new
animation, dependency edits, save fields or migration. Focused removal checks
are recorded in the changelog; native gameplay after removal is UNTESTED.

## Held and successful-block shield powers — 2026-10-25

IMPLEMENTED; native gameplay UNTESTED. Existing Guard owns Eleidon's fixed5HP/s
only during valid READY with its exact shield; flat healing is separate from
percentage regeneration and capped without revival. Blood Feast successful
paid normal/perfect non-break melee blocks register one bounded claim and emit
the shared victim-local magical health-transfer hit. Existing MR/Weakness/
absorption/final damage/overkill/receipt owners apply; projectile Ward/Mirror
and Destruction XP do not. Current save/load preserves hit sequence and clears
pending claims. Registered Smithing origins retain powers on tempered shields;
actual instance/tool/private ENCH authentication remains. No separate controller
or new tactical AI. [Full item contract](ITEMS.md#second-ten-worn-shields--2026-10-25).

## Humanoid creature worn-item bonuses — 2026-10-25

IMPLEMENTED; actual Combat model PASS, native gameplay UNTESTED. Native biped
Creature successful unarmed contacts add explicit item H2H flat damage and
all-melee percentage to their existing positive Health/Fatigue damage. No human
reference-skill normalization, Strength replacement, artificial attack mode,
failed-hit rescue or natural nonbiped/werewolf changes; zero item bonus keeps
native damage. Armed item families use their existing shared readers.

KNOWN ISSUE: biped Creature attack stamina-cost reduction still lacks an exact
native-cost receipt. combat_stamina is Player/NPC only and replaces their whole
attack cost. Merely registering Creature would change unbuffed native balance;
refunding an estimated hold-time cost could exceed its actual attack payment.
Keep registration/native cost until accurate attacker charge/cost can be owned
through a supported API. Guard cost reduction already uses the common actor
reader. This limitation is independent of catalogue/source learning support.
[Apparel connection](ITEMS.md#ordinary-apparel-enchanting-connected--2026-10-25).

## Item reflection during physical block — 2026-10-24

Subsequent actor-parity extension: these mechanics also apply to NPC and native
biped creatures. Their explicit Guard uses the same physical owner; no new
creature tactical AI. Active ordinary spell/artifact Wards mechanically exclude
physical Guard, while blocking-item Ward keeps it. Existing victim-local Combat
physical Ward DR already reads the same-actor interface for all three classes.
[Contract](WARDS.md#actor-owned-wards-and-mirror--2026-10-24).

IMPLEMENTED; native gameplay UNTESTED. Guard exposes a fresh validated
`isWardReady` observation for the existing Ward/Mirror owner. Warlock's Ring
does not own/change Guard input, pose, physical reduction, Fatigue costs or
hit resolution. Magical break stops only its reflection for the shared lockout,
without forced channel stagger or lowering ordinary Guard. Future shield
sources must match the actual shield being used to block.
[Contract](WARDS.md#equipped-blocking-reflection--2026-10-24).

## Explicit all-melee item bonus — 2026-10-20

IMPLEMENTED / focused actual Combat models and syntax TESTED; native gameplay
UNTESTED. `allMeleeDamage` is a percentage of normalized base physical damage
for all9 melee weapon types, including Short Blade, plus unarmed Health/Fatigue
base routes. Current human fists use Health-only; biped CREA retain their
native resource route. Reuse shared attribute damage and Hand-to-Hand reference helpers
for real hits, prediction and converted/failed contacts. Preserve separate
Strength/H2H flat bonuses and the older Strength-only `meleeDamage` semantics.
Ranged/G, spell/enchantment payloads, shield charge and Werewolf damage do not
receive this stat. First source is Orc's Strength belt+10%; no new controller,
transport or save owner. [Item contract](ITEMS.md#first-ten-worn-belts--2026-10-20).

## Thrown current-stage acceptance — 2026-10-19

## Sanguine typed worn bonuses — 2026-10-19

IMPLEMENTED / actual Combat, prediction/display and tempo models TESTED / native
UNTESTED. [Item table and contract](ITEMS.md#sanguine-artifacts--2026-10-19).
Shared damage readers add Axe/Long Blade/Spear/Blunt pure percentages only to
matching physical weapon types; existing attribute/perk/Short Blade/ranged rules
remain. Player tempo and NPC animation apply Short Blade-only speed; bow,
crossbow, thrown, unarmed and casting routes do not receive it.
Total actor AR adds fixed2 per occupied matching raw armor-class slot after
ordinary weighted physical armor (nine possible including shield), not2 per
full set or a percentage multiplier. Fluid Evasion contributes15 only when the
existing strict no-ARMO/no-shield predicate passes. Magical armor is unaffected
by typed counts and does not disable the ring. Existing DR/AP caps remain.
The user accepts thrown weapons as complete for the current stage and moves to
enchanted apparel. Implementation/tuning below remain unchanged. Preserve actual
test status and deferred native limitations; do not interpret acceptance as a
full native test pass. [Accepted item scope](ITEMS.md#thrown-weapons-accepted-for-the-current-stage--2026-10-19).

## Tribunal dart nominal AP and comparison kit — 2026-10-19

DECIDED / IMPLEMENTED / focused automated models TESTED; native gameplay/UI
UNTESTED. The normal material AP consumer accepts four explicit nominal values
from `combat.thrownArmorPenetrationOverrides`: `spring dart`, `fine spring dart`,
`black dart`, `fine black dart` = 100%. User explicitly keeps the usual Marksman
root/Piercing/Penetrating progression and the common 80% FINAL cap. Without the
root AP is 0; a clean trained hit reaches 80%, not 100%. Quality multipliers
apply before the cap; thrown charge remains full and higher perks use the same
ordinary formula. No separate intrinsic final-AP path, cap exception or free AP.

The override applies only to the actual MarksmanThrown record ID, not its
display name/model or another ammo type. Shared `detectAmmoMaterial` resolves
WeaponRecord userdata by native ID when necessary and supplies the same nominal
value to hit/reconstruction diagnostics, armor prediction, Impact, item/IE/
crafting tooltips and selected-source summary. Physical material remains Steel,
base damage remains 24, and current elemental effects, Guard/Avoidance, special
physical defenses and shared control immunity keep their existing rules.

The active cumulative starter grants the [reviewed gameplay kit](ITEMS.md#thrown-comparison-starter--2026-10-19)
after profile completion: 51 types, including Steel and Daedric darts, 100 each.
No auto-equipment, new state owner, schema change, dependency edit or old-save
migration. New native grant/AP/tooltip balance is still UNTESTED.

## Thrown control and material penetration — 2026-10-19

DECIDED / IMPLEMENTED / focused automated models TESTED; new native gameplay/UI
UNTESTED. User explicitly keeps current physical damage24×material: developer
config `combat.thrownDamage.maxBase=24`, `minRatio=0.35` replaces the old literal
profile without changing damage. G still releases at full strength and does
not gain damage from holding longer. Existing enchantments remain separate.

Only ordinary ranged-thrown Impact replaces the maximum-Health fraction with
absolute POST-ARMOR physical damage. Central TEST values in `combat.impact`:
`staggerWeaponRatings.thrown=0.75`, `thrownReferenceImpactDamage=40`,
`thrownImpactMultiplierMin=0`, `thrownImpactMultiplierMax=1.5`. The damage term is
`clamp(survivingDamage/40,0,1.5)`. Thus weak/armor-reduced hits cannot borrow the
old0.5 floor, and increasing test-target maximum Health alone no longer changes
thrown control. Damage still matters: stronger material and improved AP can
cross the threshold against the same strong target when a weak dart cannot.
The existing Staggering Throw×3 scales only ordinary stagger. Other sources
retain Health-fraction scaling. No changes to shared thresholds, target size/
fatigue/Impact Resistance/Juggernaut, positive/nonlethal damage, Guard/Avoidance,
exhaustion or active-reaction protection. No additional knockdown permission; the
perk still does not increase Stunning Precision's separate knockdown force.
Impact logs now expose maxHealth, damage term, target Fatigue and size factors.

All thrown AP consumers now use the existing arrow material row from
`combat.rangedAmmo.materials` and canonical `equipment_stats.materialKey`.
With Ranged Combat Training: Chitin8%, Bonemold10%, Iron12%, Steel16%, Silver18%,
Dwemer22%, Orcish24%, Glass28%, Adamantium30%, Ebony34%, Daedric40%; unknown Basic10%.
Without the root perk AP is0; Piercing Shot multiplies by1.5, Penetrating Shot
by2, capped at80%. Raw skill/Agility do not add AP. The thrown profile's existing
`useCharge=false` preserves full AP for G/native charges; bow/crossbow charging,
Bound-specific effects and rescue/glance quality retain their rules.
The later Tribunal dart decision above overrides nominal AP for four exact
sources while preserving this same progression and final cap.

Success/failed reconstruction diagnostics, final armor/AP, item/IE/crafting
tooltips and character-sheet summary share this rule. Character sheet resolves
the exact virtual G selection through `I.RequiemOffhandThrowTest.getSelected`,
then native right-hand thrown, otherwise an explicitly marked neutral row. No
new selection cache/state; another held melee weapon or equipped arrow cannot
replace the selected source. RU/EN perk descriptions include thrown AP and the
absolute-damage stagger dependency. Current selection/receipts/saves persist
through existing owners, without migration or dependency edits.

Models demonstrate the same per-damage force at HP125/1000/100000, different
force for damage1/12/24/48, no chip stagger, and a resistance50% target where
trained Steel28.8 yields0.81/NONE but Daedric46.08 yields1.296/STAGGER with the
same×3 perk. These are controlled model inputs, not native damage measurements.
[Native checklist](../KNOWN_ISSUES.md#thrown-control-and-material-ap--native-checks-2026-10-19).

## Marksman Staggering Throw — 2026-10-19

DECIDED / IMPLEMENTED / focused automated models TESTED; one native G scenario
confirmed, full native coverage and tree layout UNTESTED. New `requiem.marksman.staggering_throw` is Сокрушительный
бросок / Staggering Throw. Requirements: base Marksman20, Ranged Combat Training
and the normal perk-point cost. It is an independent child of the root, with
`requirement.graph` metadata for a visible direct connection; Marksman now has
12 nodes. The new node uses(0.08,0.66); the previous11 node positions remain.
RU/EN descriptions read the configured multiplier.

Central developer tuning: `balance.perks.marksman.staggeringThrow` contains
`minimumBaseSkill=20` and TEST `staggerForceMultiplier=3.0`. This multiplies the
ordinary STAGGER force of ranged hits whose existing canonical Impact weapon
key is `thrown`. G's immutable-ammo/no-live-weapon route and native thrown
contacts share the same consumer. The actor-local Marksman owner publishes
`staggeringThrow` and `thrownStaggerForceMultiplier` through its existing
signature/snapshot/GLOBAL request-broadcast path. Missing ownership/snapshot is
neutral. Numeric profile input cannot override central balance. NPCs are not
granted this perk automatically; explicit profiles use the same resolver.

The bonus retains post-Avoidance/Guard surviving damage, lethal/zero-damage and
attacker-exhaustion gates, target resistance/size/fatigue and the common active
reaction protection, with no extra immunity after recovery. Physical damage/AP
do not increase.
There is no RNG or guaranteed stagger against every target. It grants no
knockdown and is applied only to the ordinary stagger comparison; existing
Stunning Precision uses its original separate knockdown force. Other physical
sources, bows/crossbows, Power Shot, artifacts and charges keep their rules.
Impact diagnostics expose `thrownStagger=x...` and the effective stagger force.
The subsequent [thrown balance follow-up](#thrown-control-and-material-penetration--2026-10-19)
replaces the original damage/maxHealth term and fixed2% AP; the perk requirements
and×3 ownership contract remain unchanged.

Current player ownership persists through framework funding and reload; the
actor owner saves sanitized explicit NPC flags and recomputes numeric values.
The GLOBAL snapshot cache is derived and clears on load/new game for actor
republishing. No older-save migration, new script registration, native record
or external dependency change.

2026-10-19 limited native log check: perk acquisition/publication confirms×3.
Of6 landed Dwemer Shock darts on the test hound,03:15:05.858 selects STAGGER
(force1.589), followed by actual hit1 interrupting its attack. The next contact
is immune; four later forces0.681–0.756 are below1. The user confirms increasing
the hound's maximum Health during this test: the same31.68 damage becomes a
smaller Health fraction in the existing bounded impact multiplier. This confirms
one real stagger and immunity rejection, not exact5s timing or fixed-stat balance.
[Pending native checks](../KNOWN_ISSUES.md#staggering-throw--native-checks-2026-10-19).

## Native elemental ammunition retains its collision timing — 2026-10-18

IMPLEMENTED / source audit and actual shared bow/poison/Ward Lua boundary models
TESTED / native gameplay UNTESTED. Reviewed ammo/thrown ENCH uses native
CastOnStrike once before Lua physical contact. Existing exact-shot carrier copies
the private ammo ENCH unchanged; it does not enqueue a second native payload.
Owned bow magic and applied launcher poison keep their own payments/target gates.
The inherited ordering gap remains: Requiem physical Avoidance can reject the
later physical/bow/poison contact after native ammo magic already applied. This
data conversion does not rewrite native scheduling, physical damage or defenses.
Ward/Mirror bypasses the weapon-hit magic; physical Ward DR stays. See
[Items](ITEMS.md#elemental-projectile-enchantments--2026-10-18) and
[known timing/native checks](../KNOWN_ISSUES.md#elemental-projectiles--native-validation-and-inherited-timing-gap-2026-10-18).

## Sixth-batch Soscean one-handed AP — 2026-10-18

DECIDED / IMPLEMENTED / actual pure-stat/Combat AP and origin models TESTED /
native gameplay UNTESTED. Soscean's Shortsword (`ebony shortsword_soscean`) equips nominal
One-Handed AP20 through the existing pure-stat/Combat consumers. Ordinary
short-blade Thrust, Normal0.5/Power1 and cap80 give an isolated10/20 percentage-point
contribution before other AP/cap. Slash/Chop, subtype/perks and registered
poison/temper provenance retain their rules. No new direction, damage bonus,
Impact permission, combat formula or controller.
[Sixth-batch effects](ITEMS.md#sixth-ten-reviewed-melee-weapons--2026-10-18).

## Fifth-batch Sunder Impact and native quest-hit identity — 2026-10-18

DECIDED / IMPLEMENTED / actual Impact/contact/native builtin Lua/identity/source
models TESTED / native gameplay and quest completion UNTESTED. Sunder combines
paid Shock40 with the existing Volendrung intrinsic1.5 stagger/1.5 knockdown
exception. Charge does not gate physical Impact. Common force thresholds/target
gates, Power-only artifact permission,1.5s native lease and active-reaction
protection remain; its native one-handed type and physical fields stay.

Existing public `I.Combat.onHit` passes the one successful owned physical contact
through installed builtin Combat to native `_onHit`, preserving exact weapon ID
for vanilla `HitOnMe`. Sunder/Keening/Fork already keep artifact/scripted identity
through existing poison/temper rules; Solvistapp now explicitly preserves only
record identity through shared equipment policy, without artifact stats/perks.
Native `HitOnMe` consumes its matching last-hit ID; repeated native Frost health
ticks have no new physical weapon ID. Solvistapp's new enchantment is therefore
excluded only for exact `draugr_valbrandr`, before charge/carrier/delivery; the
physical contact and original quest script are unchanged. This does not suppress
other poison/spell/companion damage or rewrite quest variables. Source evidence:
[OpenMW0.51 HitOnMe opcode](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwscript/miscextensions.cpp).
[Full fifth batch](ITEMS.md#fifth-ten-reviewed-unique-melee-weapons--2026-10-18).

## Fourth-batch Attack Speed and Hunter's battleaxe AP — 2026-10-18

DECIDED / IMPLEMENTED / actual pure-stat/AP/defense/current-save/UI models TESTED /
native gameplay UNTESTED. Fury equips only Attack
Speed10%; Dagger of Symmachus equips Attack Speed15% plus native MR10. Existing
pure-stat Attack Tempo consumers apply the speed once; both use ordinary native
constant equipped lifetime. Symmachus MR goes through the native aggregate,
humanoid elemental bridge and common90% cap without another equipped ledger
bonus; Creature's existing cap-only behavior is unchanged.

Exact Hunter's battleaxe `bm_hunter_battleaxe_unique` equips nominal Two-Handed
AP25. Ordinary battleaxe Chop, Normal0.5/Power1 and cap80 give an isolated
12.5/25 percentage-point contribution before other AP/cap; Thrust/Slash do not
gain ordinary directional AP. Native axe type/perks and registered poison/temper
origin rules remain. This adds no Impact/knockdown permission. It is distinct
from Hunter's Spear and Heart-Fang's axe. No combat formula or controller change.
[Fourth-batch effects](ITEMS.md#fourth-ten-reviewed-unique-melee-weapons--2026-10-18).

## Hunter's Spear shares Volendrung Impact — 2026-10-18

DECIDED / IMPLEMENTED / actual Impact/Combat/native-knockout/current-save models
TESTED / current-batch native smoke reported OK by the user (2026-10-18);
specific Impact/knockdown matrix UNTESTED. Exact `bm_hunterspear_unique` and registered
poison/temper origins reuse `combat.impact.artifactWeapons`: both force values
alias Volendrung1.5. Ordinary stagger force is multiplied once; Power obtains
the same artifact knockdown permission and its knockdown force multiplier once.
Ordinary attacks gain no artifact knockdown permission. Keep common thresholds
1/2, size/IR/Acrobatics/exhaustion/Guard/death gates, native1.5s knockdown lease
and active-reaction protection without extra recovery immunity. No guaranteed
reaction or probability roll.
Foreign/museum/ordinary spears retain their rules; spear subtype/Thrust AP stay.
An empty private constant selector removes the old magic without a paid hit
payload. No new combat controller, save owner or migration.
[Reviewed group](ITEMS.md#third-ten-reviewed-unique-melee-weapons--2026-10-18).

## Reviewed Crescent and Skull Crusher — 2026-10-18

IMPLEMENTED / actual pure-stat/Combat AP and logical-weight models TESTED / native
gameplay UNTESTED. The ten-weapon review uses existing combat consumers. Crescent
equips `requiem_fortify_two_handed_armor_penetration`25: its explicit penetrating
direction is Slash (user follow-up), with Normal0.5/Power1.0 multipliers and the
shared80% cap. Its isolated contribution is12.5/25 percentage points, not a flat
damage bonus. Skull Crusher equips `requiem_fortify_attack_speed`15 and has
native/logical weight1; its native BluntOneHand type and all base attack timing,
damage and Reach fields remain. Existing haste/perks/slow and weight-based costs
consume those values normally. No new combat formula/controller.
[All ten effects and transport](ITEMS.md#ten-reviewed-unique-melee-weapons--2026-10-18).

`weapon_specializations.penetratingAttack(record,item)` shares family defaults
and explicit reviewed record exceptions between actual `buildPenetrationInfo`
and `getMeleeTooltipAP`; crafting already consumes that AP descriptor. Only
exact Crescent identity and registered poison/temper origins with the same
native type receive Slash. Its family profile is never mutated: other
greatswords retain Thrust, and all greatsword/twohanded perks still apply.
The record-specific direction moves all ordinary directional AP sources together,
not just the item's25-point constant. Existing special AP sources retain their
rules. Current save/load uses existing provenance; no new state or migration.

## Bow and crossbow timing audit — 2026-10-18

IMPLEMENTED / focused actual-controller, creation, Fatigue and current-save
models TESTED / new native gameplay UNTESTED. Ranged retains its existing phase
owner; the melee AttackTempo rewrite does not alter ranged input, offsets or
SHOOT playback. The actual two consumers are tested together, in both callback
orders, with native draw (`shoot start`→`shoot max attack`), release
(`shoot max attack`→`shoot release`) and follow/reload keys.

| Kind | Light playback | Heavy playback | Heavy duration versus Light |
| --- | ---: | ---: | ---: |
| Bow SHOOT phases |1.10 |0.80 |1.375× |
| Crossbow SHOOT phases |1.00 |0.75 |1.333× |

Values remain in `combat.rangedHandling.animationSpeedMultiplier`. They multiply
the incoming native phase speed once. Read-only native record audit:20 official
and15 already-curated support launchers all have Speed1.0; existing authored
ranged overrides also retain1.0. This does not enroll additional TD/OAAB weapons.
The Heavy/Light comparison assumes equal perks, general bonuses and phase keys.
Quick Shot×1.50 affects bow draw only; Rapid Reload×1.50 affects crossbow follow
(reload) only. General Attack Speed and strongest physical slow affect all SHOOT
phases once. `bowDrawSpeedPercent` affects bow draw only; Sanguine25% multiplies
Heavy0.80 to1.00 at draw, retaining0.80 release/follow. It remains slower to draw
than an otherwise unmodified Light bow1.10. No numbers were rebalanced.

Corrected player-created ranged provenance: committed GLOBAL creation registers
bow/crossbow sources in the existing crafted save owner and read-only origins
projection. Authenticated same-type source + exact ENCH retains material,
Light/Heavy class and logical weight through poison/temper and current save/load.
Generated IDs, prices and native strike transport are preserved; no borrowed
name/ENCH or unregistered origin grants metadata. Previously a created Steel bow
could fall back to Basic/Light instead of Steel/Heavy, changing handling, Fatigue
and launcher damage. No retroactive import of earlier generated weapons.

The bow Fatigue consumer snapshots its calculated draw window at attack start,
like the initial playback multiplier, instead of recomputing partial payment
when haste/slow/draw bonuses change mid-draw. Completed draw cost and hold rate
are unchanged; the next draw uses current bonuses. Disabled ranged handling
leaves the reference window unscaled. This remains the existing input-based
reference timer (`attackStamina.rangedFullDrawSeconds=0.80`), not an engine
animation receipt or a promise of exact native phase duration. Reference-only
examples: Light draw0.727s, Heavy1.000s, Sanguine0.800s before other bonuses.
Native synchronization/cancel/equipment-change cases remain pending.
[Native checklist](../KNOWN_ISSUES.md#bow-and-crossbow-speed-audit--native-validation-pending-2026-10-18).

## Native melee release-time target selection — 2026-10-18

DECIDED / IMPLEMENTED / focused controller/transaction models TESTED / basic
player-contact gameplay smoke TESTED / native magic scheduling and soul capture
UNTESTED. The user selects the
Requiem-side repair and unifies melee on-hit enchantments. Existing Attack Tempo
freezes the released exact weapon, attack direction and Normal/Power mode. The
existing PLAYER Charge contact owner now selects ordinary contacts at the actual
animation Hit key using current Reach, actor physics surfaces, front arc,
same-space and line of sight. Charge keeps its swept witness in that same owner.

Contact geometry correction (2026-10-18): the first gameplay report found frequent
one-handed misses after this transport change. The initial selector incorrectly
used pathfinding-agent extents as actor radii (exterior actors share a navigation
mesh default), projected feet positions through full pitch/yaw rotation, and cast
LOS at fixed feet+45. These are not body contact measurements. The corrected
selector uses yaw for its horizontal arc and a separate native-GMST pitch/body
interval check. Target visual world bounds provide vertical body samples;
their initial far-target rejection was removed after the captured2026-10-28
false-negative described above. They never authorize contact or add Reach. Player height
uses feet plus the engine tracked head position, independent of first-person
arms/weapon bounds and third-person camera distance. A generous head-height XY
envelope remains for diagnostic broadGap only; exact physics witnesses decide
contact. Opposing physics rays
must identify the exact target and player; their hit points determine the
surface gap admitted by unchanged fCombatDistance*Reach. Limited body-height
samples and eye-to-body LOS retain wall/actor occlusion. The receipt carries the
observed physical target surface point. Ordinary swings still scan only at Hit;
Charge retains its existing swept opportunity, cancellation and one-contact rules.
The fixed `combat.meleeContact.eyeHeight=45` setting is removed; eye height
comes from the public engine tracked-head API.
Gated MISS diagnostics identify the nearest rejected actor and reason/gap/limit.
User confirms basic contact and timing now seem correct. Log review of the
2026-10-18 14:18:03–14:19:26 session: Bound Spear `Generated:0x1c`, NORMAL/Thrust,
17 released Strikes →9 HIT+8 MISS, exactly one result per serial before Recovery.
Each HIT has one normalized physical calculation/armor application and one
OWNED_CONTACT XP notification. All9 normalize to89.70; all8 misses exceed current
Reach115.20 (6 surface-range,2 broad-phase rejections). No Requiem Lua errors or
surface/pitch/ray failures are recorded. This confirms the basic gameplay route,
not measured release-vs-Hit displacement or every weapon/Power/Charge/terrain case.
Public visual bounds are not claimed to expose exact native collision extents.
Bodies with physical collision outside their visual bounds need native checking. One released
swing consumes at most one contact, including a miss; cancellation/load never
resumes a transient swing. No second attack controller or native swing replay.

Native failed rolls zero attack strength, which would skip part/all of Strike
and always select small follow. Existing Attack Tempo restores owned Strike
startPoint from released Normal0.5/Power1 and the native min-hit ratio, then
retimes the remaining segment to the same central target. Owned Normal selects
medium follow and Power large follow when those native keys exist. Mechanical
recovery/input and foreign/ranged/unarmed options retain their previous rules.
Audio remains native; the suppressed roll's low-strength swish is a presentation
limitation, not a change to owned damage strength.

For owned player weapon contacts, Accuracy forces the earlier native success
roll to miss and Combat rejects its native victim tail before other consumers.
This prevents stale-target native enchantment payment/effects and duplicate
physical/XP processing. The Hit-time receipt enters existing victim Combat;
Avoidance resolves once, then successful weapon contact XP is bridged once.
Normal/Power is explicit, independent of the synthetic raw-charge threshold.
Queued Cleave secondaries retain the primary exact item, including a swap to
another copy with the same record ID. Each successful secondary uses the same
contact-magic contract; persistent flags prevent recursive Cleave and extra XP.
Foreign unreviewed native CastOnStrike, unarmed, ranged and creature attacks keep
their existing physical owners. NPC melee keeps native geometry but uses the
same owned enchantment payment/ordering when its weapon is enrolled.

All231 static native melee strike sources plus the four previously owned
artifacts, authenticated created melee and generated Bound perk weapons share
existing `bow_enchantments` rules/actor/GLOBAL owners. Held generic CastOnUse ENCH
has empty effect rows, so native AI rates manual
item use at zero instead of repeatedly selecting it. Real rows live on a paired
private payload ENCH. The shared authenticated source returns a logical view
for learning, tooltips and recharge; manual use is rejected for player/NPC.
One post-Avoidance contact suspends the
same physical attack, obtains the attacker's charge-perk context and one exact
item/target/contact terminal payment receipt. Empty charge and failed Razor procs
are terminal; Guard reducing physical damage to zero still permits magic. Bound
perk payloads are free only through the existing generated-record registry.

GLOBAL lazily creates one saved generated WEAP carrier RECORD per payload ENCH;
no carrier object enters a world/inventory. Native magic reads that record while
`item` stays the exact real weapon and the displayed name stays its localized
name. This preserves native item-effect/absorption semantics without exposing the
real CastOnUse payload to NPC AI. Generic Self/Touch/area effects use one
`Actor.activeSpells:add` per recipient,
with all admitted native effect indices in one packet and Soultrap first.
Resistance/absorption resolve natively once; Reflect is ignored and Ward/Mirror
have no incoming projectile to intercept. Custom artifact packets reuse their
existing victim resolver and stable hit IDs. Native API adds effects to an
engine-owned saved queue, not synchronously. After Prepared acknowledgement the
victim waits two positive unpaused updates, then resumes the SAME Combat attack
before Guard/normalization/armor/Health. Poison observation also waits until this
point. No duplicate Avoidance, weapon XP, magic debit or physical commit.

Native elemental-shield retaliation suppressed with the old player success roll
is restored once by the existing actor owner: snapshot three native shields at
post-Avoidance contact, attacker-local native save/resistance formula, difficulty
once, then existing resolved Magic delivery. Requiem Cloaks keep their existing
ticks. Bounded outgoing/processed/ACK receipts survive save/load; native NPC and
ranged contacts do not receive a second reaction. Exact native synchronous
ordering versus queued weapon magic remains gameplay UNTESTED.

Current-version save stores payload-carrier record IDs, pending PAYMENT/EFFECTS,
terminal GLOBAL receipts
and victim physical-contact receipts. PAYMENT retries the same contact after
load/delayed reply; EFFECTS never requeues generic engine-owned magic. Custom
payload retries retain the deduplicated hit ID. Expired weapons receive an unpaid
terminal response. No previous-version generated-record or saved-state migration.
Central transport settings are `combat.meleeContact`; damage/charge/Reach/speed
balance is unchanged by this transport change. The67 newly enrolled official
weapons retain their current enchantments for a later balance pass.

Source audit: installed OpenMW0.51.0 revisionf4bec41444 selects/caches the native
victim in `prepareHit/evaluateHit` at WindUp→AttackRelease. Hit cannot find a new
victim if that selection was empty; it only rechecks an already selected target.
The owned Hit-time route bypasses this restriction through supported Lua APIs.
`magicbindings.cpp` queues native effect indices in supplied order;
`activespells.cpp` processes and saves that queue. Model tests explicitly
represent this queue but do not prove live engine scheduling or gem capture.
[Pending checks/evidence](../KNOWN_ISSUES.md#native-melee-target-is-selected-before-strike-contact--2026-10-18).

The earlier [engine proposal](../../tools/patches/openmw-0.51-player-melee-hit-selection.patch)
remains an unapplied alternative. No installed engine, third-party mod, asset or
public API implementation was modified; no external approval is pending.

## Human fist Health damage — 2026-10-29

DECIDED / IMPLEMENTED. Initial Health-only implementation:10 Lua syntax targets
and10 focused/shared models TESTED / PASS. Subsequent fivefold Strength tuning:
2 Lua syntax checks and2 focused models TESTED / PASS; native gameplay UNTESTED.
The user chooses Health-only
rather than simultaneous Health/Fatigue damage. Extend the existing
normalizeHumanUnarmedDamage in the SAME victim-local Combat attack. A successful
non-werewolf NPC fist hit (Player included) with a positive incoming native
Health OR Fatigue payload always produces normalized Health and Fatigue0.
Standing, exhausted, knocked-down and paralyzed targets use the same reference;
there is no requirement to empty their Fatigue before injuring them.

Keep the previously existing Health formula:
(referenceSkillEquivalent * full native H2H strike multiplier * explicit H2H
percentage * all-melee percentage * healthDamageScale + Strength/flat H2H bonus)
* the existing Normal/Power damage multiplier. Current centralized
combat.handToHand.referenceSkillEquivalent100 and healthDamageScale0.25 are the
old values moved from combat.lua, not a new damage increase. At ordinary native
max multiplier0.50, the neutral base is12.5 Normal /18.75 Power before flat
bonuses, armor, Guard and difficulty. Real H2H skill remains diagnostic and the
FINAL Strength-flat rule is preserved.

Subsequent approved balance tuning reduces only derived Strength H2H anchor50→10
at Strength80. Same threshold40/root curve; Strength100 adds12.24745 instead of
61.23724, giving24.74745 Normal /37.12117 Power with no other bonuses. This is
about55% of Steel Dagger's best-direction damage at matching Agility100. Explicit
item/spell/racial bonuses are independent and not divided by5.
[Current attribute tuning](ATTRIBUTES.md#human-fist-strength-tuning--2026-10-29).

Admission retains successful/source/weapon/human/werewolf/converted-contact
checks and now explicitly requires a positive original payload. Native block,
god-mode or zero-damage packets must not be turned into positive Health. Modify
only Health/Fatigue of that original attack; do not send another onHit, write
actor Health directly or replay native contact. Shared Avoidance, Guard, ordinary
zero-AP human fist armor, difficulty, hostility, attribution and one Actor._onHit
retain their existing owners. Guard costs and attacker swing costs may still
spend Fatigue; those are not direct fist damage to the victim.

Natural CREA damage, including biped item-bonus augmentation, and NPC werewolf
claw behavior remain separate. Existing unarmed damageInfo has no normalized
sneak baseline, so this change does not introduce an anatomical/deft multiplier
or a new sneak owner. Historical failed-unarmed Rescue/Glance converters remain
disabled; their old fatigue-only formula is not a current contact route.

Tests execute the actual normalizer/config declarations, mode/Strength/pure
owners, shared Sneak observer and installed stock Combat tail. They cover756
charge/Strength/percentage/native-payload combinations, Player/NPC, standing/
fallen equality, zero/failed gates, one callback/commit and unchanged direct
Fatigue. Armor/difficulty are counting/scaling boundaries in that tail model,
not a native collider/armor/gameplay proof.5 item-consumer aggregates and the
unchanged biped-unarmed model pass. The ring aggregate still fails at its
pre-task charged-source-count assertion before the edited H2H section; that
full consumer remains blocked by the same unrelated fixture baseline.

No native content/GMST update, script registration, external edit, new state or
old-save migration. Prior native fist reach0.40 stays generated/current. Full
restart and current save/load testing remain necessary. In game, check both
Player and NPC punches against healthy and downed targets, armor/block/Dodge,
Normal/Power, bonuses, audio/blood and kill attribution. Native H2H impact sound
may precede the stock Health Damage sound/blood on standing victims; presentation
is UNTESTED and no separate sound controller was added.

## Native fist reach — 2026-10-29

DECIDED / IMPLEMENTED; tuning TEST / NOT FINAL.24 builder tests,4 scoped Lua
models, Lua/Python syntax, generated-output validation and all3 native addon
record deltas TESTED / PASS; native gameplay UNTESTED.
The user's excessive-fist-distance report exposes the earlier experiment's
explicit exclusion: active content still supplies fHandToHandReach1.0 and
fCombatDistance128 from Morrowind.esm, whereas current dagger/tanto Reach0.50
allows64 and ordinary one-handed Reach0.60 allows76.8.

Central `combat.handToHand.reach=0.40` now generates native fHandToHandReach in
all three owned addons through the existing creature/native-combat builder.
At unchanged fCombatDistance128 the fist surface-reach budget is51.2. It is
shorter than a dagger and covers Player and native NPC unarmed attacks through
the SAME engine reach/AI rules, without a Lua damage-only rejection or second
contact/attack controller. Source balance remains in Lua; the native GMST is
generated output. RU/EN use the same non-localized setting.

This supersedes ONLY the earlier unarmed exclusion for the engine NPC branch.
OpenMW0.51 `getMeleeWeaponReach` returns weapon Reach for an equipped weapon,
fHandToHandReach for unarmed NPCs (Player included), and ordinary fCombatDistance
for unarmed CREA. Engine NPC werewolves share that same native unarmed branch.
CREA natural attacks, including humanoid CREA, do not automatically inherit the
human fist setting; their native/owned creature profiles retain their distinct
physical reach. Rat32, Forager48, Racer120 and hound contact are unchanged.
However, native ActionWeapon(empty)::getCombatRange does not distinguish NPC
from CREA: ordinary native creature AI also uses this GMST for closing and
starting a windup. Such creatures will seek a closer attack distance, although
their native physical ceiling remains128. Requiem-owned Player-target creature
controllers keep their own contact ranges. This is not a claim that all
unarmed Creature attacks now have51.2 reach or that native creature AI is unchanged.

Native release-time target selection and Hit-time recheck remain in OpenMW for
fists; the owned PLAYER weapon receipt route is not extended by this task.
This reach-only change preserves animation, Guard/Impact, avoidance, speed and
weapon Reach; subsequent damage routing follows the Health-only section above.
Existing current-version saves load the native setting from content;
no state/schema or old-save migration is added. Full restart is required.
Check standing/approaching/receding targets, NPC closing/attacks and different
body heights/slopes in game, plus representative creatures using native AI;
native visual calibration remains pending.
[OpenMW0.51 source](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/combat.cpp#L527-L544).
[Shared native AI range](https://github.com/OpenMW/openmw/blob/openmw-0.51.0/apps/openmw/mwmechanics/aicombataction.cpp#L109-L139).

## Half-Reach melee experiment — 2026-10-18

Current follow-up: all11 one-handed profiles gain0.10 Reach from the initial
half-Reach values (dagger/tanto0.50, shortsword/wakizashi0.55, other1H0.60).
All8 two-handed profiles stay at half baseline; native/generated records and
logical Reach agree. Focused native/metadata/generated/tempo models TESTED;
native contact/AI UNTESTED. Speed and all six player phases are unchanged.

DECIDED / IMPLEMENTED / focused native/generated/metadata/tempo models TESTED /
native gameplay UNTESTED. The initial experiment halved all19 managed melee Reach values from their
approved baseline through the existing shared config and native builder; all518
managed native identities and new generated forms use the reduced Reach. Keep
speed ratings, authored native Speed, all six player phases and the existing
haste/perk/slow composition unchanged. Scope exclusions, projectiles, creature/
unarmed attacks and fCombatDistance remain unchanged. This is an experiment,
pending wall/actor contact and AI engagement checks after a full restart.
[Current values](ITEMS.md#approved-subtype-values--2026-10-18).

## Melee subtype handling — 2026-10-18

DECIDED / IMPLEMENTED / scoped actual-controller/native/metadata models TESTED /
native gameplay UNTESTED. The accepted19 construction handling profiles refine
the existing player Attack Tempo and authored native NPC Speed. Central
`combat.meleeHandling` stores relative speed/Reach and9 native family anchors.
All six player phase durations scale by family rating/target rating, while
native Speed scales by target rating/family rating from its existing native
anchor. No promise of exactly rating*hits/second or cross-animation identity.

Managed timing keys are namespaced; unrelated weapons retain prior coarse
fallbacks. Perk/pure haste/physical slow compose once. Input release, snapshots,
Power minimum/auto-release, movement/Sprint gates and the decoupled native Power
follow/mechanical recovery remain with the existing controller. Damage, skills,
directions and Impact construction are independent of the handling-only map.
Native Reach and resolved logical Reach agree, including new generated Bound
and authenticated enchant/poison/temper/cursed derivatives. No extra NPC hook,
attack controller, periodic scan or saved timing state is added.
[Scope/values](ITEMS.md#melee-subtype-handling-applied--2026-10-18),
[native checks](../KNOWN_ISSUES.md#melee-subtype-handling--2026-10-18).

## Transferable weapon Attack Speed — 2026-10-17

IMPLEMENTED / focused actual pure/player timing/NPC animation models TESTED /
native gameplay UNTESTED. Six ordinary former skill weapons now supply fixed10%
through the existing pure `requiem_fortify_attack_speed`, with native equipped
ConstantEffect lifetime. The learnable weapon archetype uses the same stat and
ordinary soul/capacity scaling. No combat consumer, attack controller or saved
modifier ledger is added. Existing pure percentages (racial/general/enchantment)
sum once, then combine with existing perk multipliers and physical slow; player
Attack Tempo owns normal/Power phases, NPC animation hook owns native playback.
No duplicate player scaling, unarmed, spellcast or movement benefit. Native
same-frame equip/swap/unequip/sheathe and current save/load still need game checks.
[Item scope and creation rules](ITEMS.md#final-twelve-ordinary-melee-sources-and-attack-speed--2026-10-17).

## Native supernatural weapon contact receipts — 2026-10-17

IMPLEMENTED / focused real-hook/Bound/bow/banish/Combat-save models TESTED /
native gameplay UNTESTED. The new Spear of Light extends the existing native
Turn Undead/Banish ENCH resolver. Engine strike payment precedes victim Combat:
remaining charge0 can be a paid final hit and positive charge may be insufficient.
Require one actually applied custom marker with the exact source item/caster,
consume its activeSpellId once, and prune IDs absent from the current active set.
Nonstackable recasts receive new active instance IDs; queued contacts retain
one receipt each. No native ENCH is removed, so mixed effects remain intact.

Native-resolved marker magnitude determines Health damage and the fear level
ceiling. Fear adds its native creature/humanoid proc once with resistance,
absorption and Reflect ignored because admission already resolved those; this
does not grant native Reflect. Failed physical contacts retire their marker
receipt without a custom outcome; duplicates cannot reapply it. Existing Combat
save/load persists `supernaturalWeaponContacts` on the victim, with no legacy
migration or per-frame scan. Only this custom resolver is deferred by receipt;
other native strike effects can still precede Lua Avoidance. Paid bow custom
dispatch retains its owner; static Bound perk fallback runs only where the
source ENCH has no native custom marker.
[Item scope](ITEMS.md#approved-victim-only-on-hit-replacements--2026-10-17).

## 2026-10-17 — Full Fatigue required for player Power attacks

## Daedra natural armor and normal-weapon resistance — 2026-10-17

DECIDED / IMPLEMENTED / focused common Armor/AP/display model TESTED / native
UNTESTED. The Creature branch of common getArmorRating now adds configured
natural AR and actual equipped Daedric shield AR to native Shield magic once.
All consumers, including physical damage and defense display, use this total;
the ordinary80% cap before penetration remains unchanged. No extra Atronach
weapon-type multipliers or general creature worn-armor system.
[Approved values](NPC_AI.md#accepted-atronach-and-humanoid-armor).

The existing PLAYER/NPC/CREATURE attribute_effects defense owner neutralizes
positive ResistNormalWeapons on all canonical Daedra, including uniques outside
the generic level/HP profiles. It uses one saved owned offset and restores only
that offset if the policy/tag is removed. Other actors/resistances stay intact;
no native Reflect or dependency edits. Correction occurs on the usual defense
update, so immediate first-contact timing/native damage remains UNTESTED.

DECIDED / IMPLEMENTED / scoped automated models TESTED / native gameplay UNTESTED.
Player melee may become POWER only with current Fatigue >= its complete quoted
Power cost at the Power threshold (including exact equality). Insufficient funds
resolve the held attack as NORMAL at the existing auto-release threshold, with
Normal damage/cost/timing and no Power movement commitment or forward burst.
This supersedes the historical zero-Fatigue moving-Power allowance. All player
melee directions, standing attacks, Hand-to-Hand and perk-authorized Charge use
one authoritative classification. NPC native attack selection is unchanged.

Existing Combat Stamina publishes RequiemAttackStamina.canAffordPowerAttack,
using the payment's own profile and discrete cost calculation: weapon weight,
weight perk, Power perk, armor-training penalty, pure/racial weapon cost reduction
and alcohol multiplier. Quote is read-only; payment still happens once through
existing native-cost refund and discrete spend. Admission is latched once per
attack before release/payment, so spending the cost cannot retroactively change
Power into Normal. Missing provider and active owned knockout deny Power.
Admission clears for each attack and current load; no new persisted schema or
legacy migration. No numerical balance, localization, registration or external
changes. Five focused models and three Lua syntax checks pass: exact/insufficient/
zero funds, modifier composition, admission latch, forward burst, knockout,
slow/mobility and actual ranged draw-cost consumers. Native depletion during
windup, Normal fallback appearance, Charge, interruption and save/load remain
pending. No ZIP or commit.

## 2026-10-17 — Ordinary-run Power attack forward burst

2026-12-06: grounded forward one-handed cuts now use the [single lunge](#выпад-с-одноручным-оружием) for both Walk and Run.

DECIDED / IMPLEMENTED / scoped automated checks TESTED / native gameplay UNTESTED.
User requests only an added short forward ground burst for a Power attack begun
on ordinary Run, preserving the existing stop. Attack Tempo snapshots ordinary
Run with forward input and no lateral input at melee windup start (diagonals
excluded). The captured Power commitment must also remain forward-only;
turning to a side/backward commitment during windup cancels burst eligibility.
On Power release a grounded, mobile, non-swimming,
non-sprinting MOVING commitment starts the existing moving-step timer. No burst
for Normal, walking, standing or Sprint/Charge. Burst uses actor-forward input
and the existing Movement Speed adapter, without a jump, teleport, Dodge state,
iframes or extra resource payment. Ordinary captured WALK resumes after the burst;
the native Recovery boundary still stops movement and visual recovery still
releases locomotion independently from mechanical attack recovery.

Central TEST values: combat.powerAttackMovement.runningPowerBurst enabled=true,
durationSeconds=0.18 (capped by Strike duration), speedMultiplier=1.85 relative to
ordinary Run. No damage, attack timings, Charge permissions or third-party edits.
Current load resets transient attack/burst state using the existing lifecycle;
no new persisted schema or legacy migration. No player-facing text, RU/EN unchanged.
Five Lua syntax checks and five focused models pass, including actual final
controls, extracted release/speed branches and existing slow/mobility/Charge
consumers. Native first/third-person appearance, collision/walls/stairs, distance,
release timing and save/load interruption remain unverified. No ZIP or commit.


## 2026-10-16 — Canonical melee family reaches physical Impact

IMPLEMENTED / scoped automated regression checks TESTED / native Volendrung
classification and selected reaction outcomes TESTED by log inspection. The live Volendrung trace exposed a real classification
bug: normalized metadata lacked weaponSubtype, and the Impact fallback recognized
only staffs/ranged classes. Most melee families therefore used unknown rating1.0.
The artifact multiplier and native control/immunity were working, but hammer
family force1.4 was absent. Earlier live checks validate those control paths,
not the corrected family coefficient.

The existing melee normalizer now passes its already-resolved canonical subtype.
Reconstructed/custom metadata-free weapon contacts resolve Weapon.record.type
through existing weapon_specializations.forWeaponType. This covers all nine
melee families without another table or an artifact exception; truly unsupported
types retain unknown, with existing ranged/unarmed/creature handling. No damage,
resource, resistance, perk permission, animation, immunity or balance-config
values change. For identical Volendrung contact terms, effective ordinary and
special force gain the previously missing×1.4 family rating (40% over old output),
with its artifact multipliers still applied once. The23:38–23:42 restarted log
confirms weapon=warhammer_2h on every Volendrung Impact: ordinary force2.139
produces only STAGGER, Power special force6.480–7.314 produces KNOCKDOWN. Eight
sufficient-force contacts are blocked by physical protection, then Power
knockdown is admitted again; one further NONE correctly reflects5% attacker
Fatigue. Damage continues during protection. Exact5s after animation end,
other weapon families in-game and save/load remain unverified. No Requiem
Impact/knockout error appears in this run. Current saves require no new state;
no legacy migration, registration/addon/dependency edit or ZIP.

## 2026-10-16 — Deterministic physical control

DECIDED / IMPLEMENTED / focused automated models TESTED / native coverage
incomplete / UI UNTESTED. This user decision supersedes former ordinary/special/Volendrung/
charge probability rules. The existing `impact_model` compares normalized force
with central TEST thresholds: stagger1.0, knockdown2.0. No physical reaction RNG.
The existing Combat owner still handles post-Avoidance/Guard predicted surviving
Health damage before native damage, and native animations/knockout remain reused.
No second damage, movement or control system is introduced.

2026-10-16 limited native check: after the stagger/knockdown/immunity checklist,
the user reports “вроде ок”. The23:31 log on test Nix-Hound @0x2af confirms
Volendrung POWER KNOCKDOWN (special force4.608), a later sufficient-force POWER
suppressed with canReact=false/NONE, NORMAL STAGGER, repeated sufficient-force
NORMAL hits suppressed, then STAGGER allowed again. Native knockout/hit1 starts
are also observed. This establishes those selected outcomes and recovery of
control admission, not exact5s timing after native end, repeat successful
knockdown after expiry, multi-attacker/charge/ranged/save-load coverage or UI.
Animation-end times are absent and console pauses affect wall-clock intervals.

Ordinary force = weapon rating × Normal0.65/Power1.35 (Ranged1) × bounded actual
Health-impact modifier × victim Fatigue vulnerability × target-size modifier ×
authenticated artifact stagger multiplier. Impact Resistance and Juggernaut
then reduce it. Ordinary hits require force>=1 and can only STAGGER, regardless
of how high the force becomes. Exhausted attackers (Fatigue<=10%), no Health
damage, lethal hits and genuine existing negative-Fatigue knockout retain their
gates; damage is not replayed or suppressed by control immunity.

Explicit melee capstones use raw ordinary force×2, special relative size and
special Impact Resistance/Juggernaut, then Acrobatics×0.5 without Heavy Armor.
A result>=2 can KNOCKDOWN; a target/attacker body-volume ratio>2.5 forbids the
fall. Failure returns to the ordinary force>=1 comparison, not forced stagger.
Power Shot multiplies effective ranged force×2 only within its existing size
limit. Stunning Precision is explicit permission for a1s knockout when that
ranged force reaches2; it does not turn every stagger into a knockdown.

All physical sources share ONE victim state: STAGGER or KNOCKDOWN blocks new
physical control during the actual native reaction/recovery. The 2026-11-06
decision sets the subsequent protection interval to0: the next qualifying hit
is eligible immediately after recovery. This covers ordinary/perk/artifact
hits, both charges and backfire, including other wielders. Further hits still
deal damage. Only accepted control starts a reaction; failed thresholds do not.
`impact_reaction_state` is a small lifetime helper under the existing Combat
owner, not another hit controller.
It records accepted native reaction groups and polls isPlaying only while active;
knockdown also remains active throughout the native-knockout lease. Get-up is
part of the native knockout group's start/loop/stop sequence. An unobserved
animation has0.75s start grace. The current state, groups, zero immunity and knockout
lease are saved; paused time does not advance them. Sleep/natural exhaustion
retain their own ledger/lifecycle; magical Freeze/Shock use their separate
Destruction timers, with Shock's 2026-11-06 after-reaction rule described above.

Armor and Shield contacts resolve deterministic mass force on the victim:
`1.5 * (effectiveAttackerMass/targetMass)^1.5 * (1-ImpactResistance)`.
Force>=2 selects knockdown if size-permitted, otherwise force>=1 selects stagger,
otherwise NONE. Failed hard knockdown gate can still stagger if sufficient force.
Armor backfire requires a heavier target, no forward knockdown and inverse
charge force>=2; the attacker then checks its own immunity. The target's immunity
does not grant safety to the charger.
All non-knockdown charge outcomes, including immune/NONE, cap Fatigue damage so
it cannot underflow and bypass protection. Momentum/contact/resource costs stay.

Diagnostics report raw/effective force, thresholds, special source/size permission,
exhaustion, immunity admission and outcome. Current-save compatibility is supported;
legacy migration is deliberately absent. RU/EN perk, item, Stability and diagnostic
consumers use force terminology and config-driven values.
[Decision](../DECISIONS.md#2026-10-16--deterministic-physical-control--decided--implemented)
· [Native checks](../KNOWN_ISSUES.md#deterministic-physical-control--2026-10-16).

## 2026-10-16 — Volendrung physical Impact

DECIDED / IMPLEMENTED / focused math/Combat/UI/starter models TESTED / native
combat/UI UNTESTED. Exact-item lookup is shared by Combat and UI. The current
TEST profile has ordinary stagger force×1.5. Power grants explicit knockdown
permission, using raw ordinary force (already artifact-boosted once) ×1.5 and
the shared special size/resistance/Acrobatics rules against threshold2. Common
knockout lease1.5s; shared protection only during the physical reaction. Normal
has no artifact knockdown permission. A melee capstone uses its×2 special force instead
of a second artifact outcome. Failed force causes no per-attempt cooldown.
Physical158.5/mass27.5/value14000, no ENCH/charge; starter grant remains.
[Item/config/UI](ITEMS.md#volendrung--2026-10-16).

## 2026-10-16 — Molag Bal retains native contact timing

IMPLEMENTED / focused native-profile/owned-isolation models TESTED / gameplay
UNTESTED. Molag Bal adds Soultrap3s plus fixed25 Magicka/25 Fatigue over1s using
one native CastOnStrike ENCH. It bypasses the asynchronous paid melee relay so
Soultrap can precede lethal physical damage. There is no second physical-hit
continuation, new kill/capture owner or owned Health payload. Existing native
Avoidance, resource/defense and skill-cost semantics remain explicit limitations;
Ward/Mirror contact bypass stays common. Goldbrand/Eltonbrand/Razor retain their
existing owned path and balances. [Item/status](ITEMS.md#mace-of-molag-bal--2026-10-16).

## 2026-10-16 — Razor contact and general on-hit Ward exclusion

IMPLEMENTED / focused automated models TESTED / native combat UNTESTED.
Razor joins the existing exact-source post-Avoidance melee hook: one paid
contact rolls10% for500 fixed Health through the common victim/attribution owner,
with profile-authorized MR/absorption bypass. Failed procs spend charge and keep
terminal current-save receipts. No second contact system or direct-kill path.
All weapon on-hit powers now bypass Ward/Mirror, including crafted native melee
and enchanted bow impacts; existing Ward physical DR remains a separate layer.
Goldbrand/Eltonbrand preserve30/45 Fire and ordinary resistance/absorption.
[Item/config/save status](ITEMS.md#mehrunes-razor--2026-10-16).

## 2026-10-16 — Eltonbrand shares the owned melee contact

IMPLEMENTED / focused actual contact/payment, Ward/Mirror/victim and consumer
models TESTED / native combat UNTESTED. User requests only stronger Fire:
Eltonbrand45 versus Goldbrand30, with the same1000 reserve/base10 expense.
Extend the explicit profile lookups rather than introducing another contact,
payment or defense owner. Physical101.5/mass8.65/value15000 stay intact; remove
the old native Fortify Attack/Restore Fatigue payload from the equipped item.
[Item/config/native status](ITEMS.md#eltonbrand-stronger-fire-only--2026-10-16).

## 2026-10-16 — Goldbrand owned melee enchantment contact

IMPLEMENTED / focused actual Combat/contact/payment and common magic-defense
models TESTED / native gameplay UNTESTED. Extend the existing post-Avoidance
weapon hook only for authenticated reviewed melee profiles. One Goldbrand contact pays
for30 fixed Fire through Enchanting GLOBAL and the existing elemental victim
owner. Misses/Avoidance and recursive synthetic Magic hits cannot trigger it;
zero physical damage after Guard/armor still counts as a contact. Absorption
and Fire resistance separately resolve the magic; the later contact rule
excludes Ward/Mirror. No physical damage,
Guard, ordinary weapon, Destruction perk or native Reflect policy changes.
[Item/config/save details](ITEMS.md#goldbrand-fixed-fire-on-contact--2026-10-16).

## Controlled Nix-Hound attack prototype — 2026-10-15

Reactive side evasion is now IMPLEMENTED / scoped models TESTED / native game
UNTESTED for both hounds. A seen melee weapon windup may trigger one delayed,
Fatigue-paid side entry, then a return to the existing bite. Committed attack/
recovery wins. Movement never grants avoidance or immunity; actual outgoing and
incoming contacts/defenses stay with Combat. Ordinary55/85/75 and blighted native
80/disease are unchanged. [Rules/config/save status](NPC_AI.md#2026-10-15--reactive-side-evasion-from-visible-melee-windup).

Native checkpoint01:57–01:58 now confirms one running contact with final Armor
Applied75 at AR0, alongside5 normal/1 power contacts and fixture Speed55. This
supersedes the successful-running-contact UNTESTED notes below for that one case;
broader defenses/visual/save checks remain pending. This log predates the new
reactive side action and cannot verify its native behavior.

Latest refinement: both native hound Speed values60→55; valid pre-play range/run
cancellation now returns to owned pursuit without a native AI toggle. Damage
and attack playback are unchanged. The01:47–01:48 log has3 resolved normal hits,
no Requiem Lua errors/path failures and3 running misses near reach; successful
native running75 remains unverified. [Current movement/ownership status](NPC_AI.md#2026-10-15--slower-hounds-and-continuous-pursuit-after-canceled-windup).

The subsequent [forward-turn/chase pass](NPC_AI.md#2026-10-15--forward-turns-and-chaseside-running-bites)
allows earned running bites from side routing and inside normal start range,
with a continuous owned approach, shorter run gates/cooldown and a contact-range
forecast. Damage55/85/75 and the shared Combat adapter are unchanged. That pass
has scoped model coverage; native side-entry75 and visual locomotion need retest.

DECIDED / IMPLEMENTED / scoped models TESTED / partial native verification:
the post-fix01:28–01:30 run resolves all24 owned ray contacts through Combat,
with final Armor `Applied`55/85 at AR0 and no Requiem Lua errors. Both running
attempts miss; running75 damage, protection/save cases and visual flanking remain
UNTESTED. This is not a claim that all combat behavior is verified.
The first game run confirmed normal/power animation starts but all15 custom
contacts failed before Combat because the Cell-space query received a Cell
instead of the attacker object. This call is repaired with a strict API-contract
regression; the later run verifies normal/power applied damage as above. Debug
`ATTACK_RESOLVED` confirms entry through Combat, not guaranteed Health loss.
The ordinary hound's existing observer/tactic now deliberately selects `attack1`
normal55, `attack2` power85 and `attack3` running75. All raw values are fixed;
the blighted hound retains native80 bites/infection. The owned executor consumes
one real contact at Hit and the victim adapter enters the current `Combat.onHit`
owner once, retaining Avoidance/Guard/Armor/Impact and standard normal/power
synthetic strengths. Source serial and short saved receipts prevent replay.
Navigation and attack/recovery use one existing control lease, not concurrent
native/manual attacks or a second damage formula. Native pre-Lua contact effects
are outside this adapter; shield retaliation needs audit and native timing/visual
results remain unverified. [Action rules/config/save policy](NPC_AI.md#2026-10-15--controlled-ordinary-nix-hound-attacks)
and [pending checks](../KNOWN_ISSUES.md#controlled-nix-hound-attacks--2026-10-15).

## Nix-Hound damage target — 2026-10-15

DECIDED / IMPLEMENTED / scoped models and native records TESTED / gameplay
UNTESTED. Following the user's request to remove spread, all three native
fallback attacks use fixed55 for ordinary and80 for blighted Nix-Hounds
(`attackMin=attackMax`), replacing50–60/70–85. The user targets about two
successful bites against a100-Health starting character without armor. Native
random attack strength no longer varies this raw damage; existing
defenses/difficulty and other real modifiers still apply. The subsequent ordinary
controlled prototype above supersedes uniform damage during its owned attacks.
The common Combat pipeline remains the owner. Values are TEST / NOT FINAL;
see [NPC AI](NPC_AI.md#2026-10-15--fixed-bites-and-deliberate-attack-feasibility)
for the API audit and [pending Health-loss checks](../KNOWN_ISSUES.md#nix-hound-damage-target--2026-10-15).

## Native attack cadence and first predator — 2026-10-14

DECIDED / IMPLEMENTED / focused models and native addon parse TESTED /
gameplay UNTESTED. The user authorizes reducing extra native attack delays for
all NPCs/creatures: central `combat.nativeAttackDelay.npcBase/creatureBase=-0.65`
generates the two existing GMSTs. OpenMW0.51 adds its random0..0.9s component;
nonpositive cooldowns have no extra wait. Recovery/AI polling still bound the
real attack interval, and the native settings also cover ranged/spell attack
scheduling. This does not change native animation speed, managed casting
preparation/cost or player attacks.

Only the two official Nix-Hound records gain the wolf-inspired Health/Fatigue,
faster Speed60, authored natural attacks/Flee0 and×1.20 physical playback in
the existing animation adapter. Slows multiply that playback once; natural
hits/defenses still use the current Combat owner. Their latest observer response
is territorial (observe, attack within1200/on provocation), superseding the initial
attack-on-confirm pass. A scoped observer-owned tactic reuses shared exclusive
navmesh locomotion for short side/rear approaches and restores native Combat for
bites. The2026-10-15 correction starts wider pursuit legs earlier, predicts only
from confirmed observed motion and handles physical-ground path arrival.
Engaged pack slots differ; there is no parallel hit pipeline or general
NPC attack-selection controller. All numbers are TEST / NOT FINAL.
See [NPC AI](NPC_AI.md#2026-10-14--nix-hound-predator-profile-and-shared-attack-cadence)
for profiles, source scope, exact cooldown semantics and the future tactical
controller direction and scoped control ownership.

## Bonebreaker physical attack slow — 2026-10-14

IMPLEMENTED / focused models TESTED. The user confirms Bonebiter works in game
on2026-10-16; individual native tempo scenarios were not separately specified.
Bonebiter's
strongest active attack-slow source multiplies physical tempo by0.85 for5s.
Player melee/unarmed uses existing AttackTempo; ranged and NPC/creature melee
use the existing animation handler, now registered on creatures too. Racial
weapon-only bonuses remain weapon-only. Bow full-draw Fatigue timing matches
slower playback. Spellcast, cosmetic staff casting, locomotion, hit/death groups
and physical damage are unchanged. Current phases are not restarted; native
visual timing remains pending. [Item rules and limitations](ITEMS.md#bonebiter-bow-bonebreaker--2026-10-14).

## Physical NONE hit response — 2026-10-14

IMPLEMENTED / scoped model checks TESTED / native gameplay UNTESTED.
The shared physical Impact animation hook uses the stock AnimationController
`options.skip=true` for `NONE` on `hit*` / `swimhit*`. It no longer accelerates
those groups: acceleration preserves root displacement and can turn it into a
visible jump. Read-only inspection of vanilla `xcavemudcrab.kf` found that hit2
moves Root Bone by about (+68.20,-37.50) horizontally over0.4s; the previous×20
speed compressed that motion into0.02s. The reported symptom occurs with both
ordinary and enchanted bows, and the inspected hits all resolved to `NONE`.

This applies to the existing shared physical response, not a bow-specific
transport. Selected STAGGER retains configured speed; knockout/death/other
groups, damage, hostility and enchantment delivery are unchanged. No coordinate
correction or movement-control override. The stock
[animation controller](https://raw.githubusercontent.com/OpenMW/openmw/openmw-0.51.0/files/data/scripts/omw/mechanics/animationcontroller.lua)
supports skipping playback, and
[CharacterController](https://raw.githubusercontent.com/OpenMW/openmw/openmw-0.51.0/apps/openmw/mwmechanics/character.cpp)
clears HitRecovery after finding its hit group is no longer playing on the next
update. That brief internal recovery and the native visual result still require
gameplay confirmation. Rapid elemental streams keep their existing separate
contact/damage adapter and do not enter this physical suppression route.

## Bow enchantments on arrow impact — 2026-10-14

DECIDED / IMPLEMENTED; model tests TESTED; native gameplay UNTESTED.
The shared native-ammunition owner pays through Enchanting on confirmed arrow
release and forwards the exact paid contact after Avoidance. The receipt retains
the firing weapon; current equipment does not select the payload. Ammunition
enchantments remain engine-owned. Existing
Turn Undead/Banish ENCH powers defer to the paid bow payload, while bound perks
retain their existing handler. `RequiemWard.resolveEnchantmentHit` exposes the
existing WardPower/Mirror decision for this item delivery; native Reflect is
excluded. Details, cost and test fixture: [ITEMS](ITEMS.md).

## 2026-10-11 — Blind attacker contributes to the single Avoidance roll

IMPLEMENTED / focused consumer models TESTED with mocked engine APIs /
native gameplay UNTESTED. `physical_avoidance` reads the attacker's custom
Blind penalty only for Melee/Ranged contacts and adds one `illusion-blind`
source to the defender's existing composition. Blur/perks/active Dodge keep
one passive roll and existing75% cap. Defender Blind is not a defensive source;
metadata queries without an attack and elemental/sun Magic remain unaffected.
The public lifetime payload never applies builtin Blind or another accuracy roll.
Existing native successful-hit side-effect limitations of post-contact Avoidance
remain; no new engine/external patch or parallel contact system.
[Illusion](ILLUSION.md), [decision](../DECISIONS.md), [manual checks](../KNOWN_ISSUES.md).

## Shared native knockout ownership — IMPLEMENTED / native validation pending

Sleep and existing combat knockdowns share `native_knockout.lua`. Combat owns
the instance and exports `I.Combat.requiemNativeKnockout` across the separate Lua
script sandboxes; consumers never create their own ledger. A combat timer
owns `combat:knockdown`; Sleep owns its confirmed marker source. One temporary
negative-Fatigue offset is retained until the last lease ends, then returned
additively once at the current maximum. Genuine exhaustion and actual resource
deltas remain; no stat snapshot or fake Sleep impact. Existing knockdown reserve
min25/maxFatigue×1 and physical reaction balance remain. Current saves serialize
the ledger through Combat; paused timers do not run, inactivity releases only
that consumer's lease and orphan source cleanup preserves another owner.

Percentage regen and own capped refunds use the genuine resource (raw+offset)
while leased; knockout root motion/stale attack or Guard input must not erase the
negative raw with a zero clamp or pay movement. Ordinary paths remain unchanged.
Native capped Fatigue effects retain real-KO behavior. Stock animation phase is
not serialized. 15 changed Lua syntax targets and 16 unique focused models TESTED with mocked engine APIs; full native checks remain pending. See [Illusion](ILLUSION.md),
[known limitations](../KNOWN_ISSUES.md) and [decision](../DECISIONS.md).

## Blur and poison ordering — IMPLEMENTED / native gameplay UNTESTED

`physical_avoidance` now reads data-only `requiem_blur` as a max-only group and
combines it with existing explicit Evasion in one capped75% roll. Melee/unarmed
and Ranged weapon contacts qualify, all armor states and actor types; Magic does
not, including Icy Shard's physical component. Active Dodge remains deterministic.
See [Illusion](ILLUSION.md) for test strength/upkeep and current-save ownership.

The existing combat Avoidance callback calls local
`RequiemWeaponPoisonHit.observeHit` after the decision, before normalizers. The
former independent reverse-order poison callback is removed: canceled contacts
cannot spend melee coating charges or dispatch payload. Ranged shot release still
spends regardless of hit. Native successful-hit on-strike enchantment/disease
may already happen before Lua; this passive Avoidance limitation remains.
Focused verification pending; [poison](ALCHEMY.md), [checks](../KNOWN_ISSUES.md).

## Tagged elemental stream hit response — IMPLEMENTED / gameplay UNTESTED

The owned Icewind adapter splits nonlethal aggression contact from damage and
attributes the predicted lethal segment. Tagged `requiemResolvedElemental`
Magic hits do not queue physical Impact or consume unrelated hit animations.
The earlier stream animation-skip attempt was superseded because repeated
HitRecovery caused sliding; it is not the current stream implementation. Native
movement, AI hostility and kill credit remain pending checks in KNOWN_ISSUES.

Combat design должен работать совместно с:

- attributes;
- weapon skills;
- Armor Penetration;
- stamina;
- armor weight;
- perks;
- inventory/UI display.

## Melee attribute scaling — FINAL

Strength влияет на melee weapon damage,
кроме Short Blade.

Short Blade использует Agility.

Requiem scaling заменяет vanilla Strength damage scaling
для применимых melee weapons.

## Ranged attribute scaling — FINAL

Ranged weapon damage зависит от Agility.

Ammo damage является отдельной частью урона
и при подробном отображении в UI должно показываться отдельно.

## Armor Penetration — FINAL

Attributes НЕ увеличивают Armor Penetration.

Ни Strength, ни Agility, ни другие attributes
не должны напрямую давать AP.

Armor Penetration относится к weapon skill /
weapon systems / perks,
в зависимости от конкретного типа оружия.

## Hand-to-Hand — FINAL direction

Current resource routing: [Health-only human fists](#human-fist-health-damage--2026-10-29).
The following attribute direction is unchanged.

Strength даёт flat bonus к Hand-to-Hand damage.

Не возвращать vanilla STR scaling,
если Requiem system уже заменяет его.

## Melee perk structure — CURRENT DECISION

One-handed и Two-handed perk progression
должны быть раздельными ветками.

Ранее идея объединения рассматривалась,
но была отвергнута.

Не объединять их обратно без отдельного решения.

## Ranged perk philosophy — CURRENT DECISION

Damage bonuses от ranged perks
предпочтительно давать фиксированными ступенями.

Первый основной ranged perk также должен
уменьшать stamina cost в зависимости от weapon skill.

Точные коэффициенты должны быть вынесены в balance config.

## Bow / crossbow categories — CURRENT ITEM DECISIONS

### 2026-10-16 — Sanguine Sureflight is Steel/Heavy with faster draw

IMPLEMENTED / actual metadata, animation and full Fatigue-controller models
TESTED / native gameplay UNTESTED. Sanguine uses the existing Steel/Heavy base48
and Heavy cost multipliers. Its passive pure bowDrawSpeedPercent25 affects only
bow start→max-attack; reference draw1.00→0.80s, release/follow unchanged. Quick
Shot/racial speed/physical slow compose once, and Fatigue reaches the same total
at the earlier calculated full-draw boundary before normal hold drain begins. Native
weight4 is preserved, so its full draw costs4.25 before efficiency effects,
distinct from weight8 ordinary Steel's6.00. [Item profile](ITEMS.md#sanguine-sureflight-fast-steel-heavy-bow--2026-10-16).

### 2026-10-14 — Steel bows are Heavy

DECIDED / IMPLEMENTED / focused Lua models TESTED / native gameplay UNTESTED.
The user explicitly changes the ordinary steel longbow and its enchanted
variants, including Demon, Devil and Fiend, from Light to Heavy. Update the
canonical support row and the bow-only Steel material fallback together;
the latter also covers `steel longbow_carnius`. Steel crossbows remain Light.
Combat/tooltip and Marksman handling/stamina classification use the existing
shared metadata and config, including ordinary current-version derived items.

Existing Heavy/Steel values now apply: launcher base48 (previously25), animation
multiplier0.80 (previously1.10), Fatigue multiplier1.25 (previously0.80).
The ordinary steel bow also inherits the existing Heavy economy profile:
logical weight8 and objective value200, previously5/140. No new coefficients
or enchantment changes. Bound bow remains Heavy/Orcish65, Maelstrom/Ebony75.
Models cover record/item/ID inputs and both classification consumers for the
five steel records, plus unchanged crossbow/bound/fallback and melee/poison
identity regressions. Native tooltip/handling checks remain pending.

Следующие решения по классификации уже принимались:

- Steel Longbow и его зачарованные варианты → Heavy;
- Orcish Short Bow → Heavy;
- Bone Bow → Light;
- Bow of Shadows → Light.

Не менять эти категории без отдельного решения.

## Heavy / Light ranged weapons

Light и Heavy bows/crossbows должны иметь
ощутимо разные gameplay profiles.

При balance pass необходимо сравнивать:

- damage;
- stamina cost;
- speed / handling;
- perk interactions;

а также соотношение ranged damage и melee damage.

Skyrim Requiem используется как balance reference,
но не как обязательная точная таблица.

## Armor / Block charge mass and Stability — current 2026-10-16

DECIDED / IMPLEMENTED / focused model consumers TESTED / native combat UNTESTED.
The 2026-09-27 shared-mass work is retained; its probability curve is superseded
by [deterministic control](#2026-10-16--deterministic-physical-control).
Physical mass = body-bounds mass + RAW equipped non-shield armor; never EAW, AR,
capacity or inventory load. Shields are excluded from body rush and target mass.
Shield Charge adds actual CarriedLeft shield raw weight once, then multiplies
attacker mass by1.25 (TEST). Feather/Burden and EAW never change physical mass.
Both controllers retain0.35s momentum, movement, contact cooldowns and costs;
they send only contact/source/Fatigue damage. Victim Combat calculates force,
threshold result, shared immunity and Armor backfire; no guaranteed stagger.
Historical mass/activation details: [charge handoff](../CHAT_HANDOFF_CHARGE_MASS.md).

## 2026-09-27 — Equal short charge windup

- DECIDED / IMPLEMENTED by explicit user request: both Armor Bull Rush and Block Shield Charge require0.35s momentum. Armor minimumMomentumSeconds changes2.00→0.35; Shield remains0.35. Supersedes previous preservation of distinct windup times.
- Remove exact windup time from RU/EN Armor perk description and its unused localization parameter. Shield description already contains no exact time. Requirements/graph links and all contact/mass/resource rules unchanged. Armor controller reads developer config directly, including diagnostics.
- Files: balance_config.lua, armor_bull_rush.lua, perk_framework_integration.lua, ru.yaml, en.yaml and current/changelog/combat/handoff docs. No new commit, no save migration; restart OpenMW. Static Lua/YAML and diff checks passed; in-game timing UNTESTED. No known new issue or open design question; next step is test both charges with the short windup.

## 2026-10-08 — Melee material damage alignment — IMPLEMENTED / gameplay UNTESTED

Ordinary melee profiles now use literal per-material bases from official Skyrim Requiem 6.0.3 (plugin DATA damage after Reqtificator x6), in balance_config.combat.meleeDamage.maxByProfileMaterial. Iron, Steel, Dwemer, Orcish, Glass, Ebony, Silver, Stalhrim and Daedric are covered. Normal optimal-direction damage agrees with the reference; attributes, perks, tempering, direction and defenses still apply afterwards. Short swords, wakizashi and generic Short Blade fallback deliberately share the full one-handed sword base; daggers keep the reference dagger base. Tanto, club and Morrowind-only staff/spear or unmatched materials retain their construction/material fallback. Length/speed, skill and Agility scaling remain as authored.

The existing combat resolver (also used by item damage UI) and generated unique/artifact physical bases consume the same tier table. Explicit per-record damage overrides remain authoritative; existing artifact multipliers and rounding apply afterwards. Focused Lua tests cover tier resolution, damageMaterial override, fallback, record override, unique generation and ranged exclusion; gameplay requires checking inventory and hits after restarting OpenMW.

Reference: https://github.com/ProbablyManuel/requiem/blob/main/Requiem.esp and components/mutagen-reqtificator/Reqtificator/Transformers/Weapons/WeaponDamageScaling.cs.
## Short creature contacts — 2026-10-28

The13 reviewed Rat/Forager sources use the existing creature attack executor/
receiver with32/48 physical surface gaps. The player weapon contact owner now
calls the extracted shared `melee_contact_geometry.surfaceGap`; its original
two-ray geometry, reach, arc and timing remain unchanged. Native accuracy misses
prevent pre-Lua side effects for those exact unarmed creatures; one owned Hit
receipt restores shared Combat, native-style carrier disease and elemental
shield retaliation. This supersedes native-only contact for this cohort, not
for unrelated creatures or weapons. [Contract/status](NPC_AI.md#short-physical-bites--2026-10-28).
