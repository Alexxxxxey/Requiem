# Скрытность: сравнение со Skyrim Requiem

2026-11-14. Аудит текущего Morrowind Requiem и официального Skyrim Requiem
6.0.3, снимок `fecf4b52d37c973968c94ef3f43fb729b1d5af1a`.
Механики, баланс, зависимости и сохранения не изменены. Предложения ниже
**не являются принятыми решениями**. Сравнение в двух запущенных играх — UNTESTED.

## Трассировка нативной функции — 2026-11-15

Пользователь запросил проверку реализации, включая скомпилированный файл.
Проверены опубликованные C++ перехваты и reverse-engineering headers, а не
только пересказ формулы. **Полное тело нативной функции не получено.**
Пользователь подтвердил, что копии Skyrim сейчас нет. Состояние задачи:
AUDITED boundary / native branches UNVERIFIED; никаких игровых изменений.

DEFERRED by user2026-11-15: вернуться к нативному разбору, когда будет доступен
SkyrimSE.exe. До этого не считать community formula доказанным телом функции
и не переносить предполагаемые Run/Sneak правила в нашу механику.

- В Stealth Fixes, снимок `06c7fb28ef834d8129a24ceded82e4c57d2da43f`,
  `InstallFormula` перехватывает native routine с Address Library ID25812
  (SE) /26365 (AE), VR offset0x3CC260. `CallGame` передаёт управление
  сохранённому адресу игры; исходное тело формулы в этом проекте отсутствует.
- Сигнатура перехвата отдельно передаёт observer/target skill, distance,
  invisibility, equipped weight, moving, sneaking, movement-noise multiplier,
  running, sleeping, combat и action noise. Возвращаемые sound/visual/skill
  contributions выделены отдельно. Обёртка проверяет согласованность суммы
  base+sound+visual+skill перед собственными исправлениями. Это подтверждает
  устройство интерфейса и разделение компонентов, **не конкретную ветку**
  «не Sneak + Run + Invisibility + noise0» внутри native routine.
- В частности, из опубликованной обёртки нельзя доказать, обнуляет ли отсутствие
  Sneak пользу target skill, как running влияет на оставшийся skill term и
  всегда ли такой персонаж обнаруживается. Ранее приведённую схему сообщества
  нельзя выдавать за непосредственно прочитанный код Skyrim.
- Есть конкретный дополнительный канал: contact hook вызывает native setter
  action loudness. Документация автора и ветка без исправления описывают
  касание как отдельный слышимый окружающими сигнал; исправление локализует
  его к затронутому NPC и держит5s. Это не movement-noise multiplier и
  не доказательство обнаружения просто на расстоянии без касания.
- Проверенный Detection Meter snapshot `943cf80e8b9a756ffa0396e881f23bc63434a92e`
  читает `RequestDetectionLevel`, а не содержит полную формулу. Classic RE
  snapshot `d217bef50272d50bf37b1b9f9a41ab0eb2f787d3` описывает
  DetectionState/ActorKnowledge и адреса вызовов, но просмотренные определения
  также не раскрывают нужную арифметику.

Статический анализ подходящего SkyrimSE.exe технически возможен: сопоставить
версию и адрес функции, разобрать машинный код, проследить четыре комбинации
Sneak/standing × Walk/Run при active Invisibility и noise multiplier0,
отделить action/contact noise и последующую обработку stealth points.
Это **план проверки**, не уже выполненная декомпиляция. Плагин Requiem.esp
и его Papyrus-скрипты не заменяют отсутствующий машинный код движка.
Ни компиляция/запуск стороннего кода, ни контрольный прогон Skyrim не выполнялись.

Первичные исходники:
[native call и установка перехвата](https://github.com/Zzyxz/Stealth-Fixes/blob/06c7fb28ef834d8129a24ceded82e4c57d2da43f/src/Fixes.cpp#L581-L720),
[contact hook](https://github.com/Zzyxz/Stealth-Fixes/blob/06c7fb28ef834d8129a24ceded82e4c57d2da43f/src/Fixes.cpp#L143-L232),
[описание contact/Run исправлений автором](https://github.com/Zzyxz/Stealth-Fixes/blob/06c7fb28ef834d8129a24ceded82e4c57d2da43f/src/Menu.cpp#L61-L100),
[Detection Meter getter](https://github.com/DeadOnKeyboard1/DetectionMeter-v1.11-AE-1.7.104.0-Update/blob/943cf80e8b9a756ffa0396e881f23bc63434a92e/src/Hook.cpp),
[Classic native structures](https://github.com/DavidJCobb/skyrim-classic-re/blob/d217bef50272d50bf37b1b9f9a41ab0eb2f787d3/ReverseEngineered/Forms/Actor.h#L268-L310).

## Уточнение: полное приглушение и невидимость — 2026-11-15

Дополнительная проверка исходников того же снимка. Пользователь хочет Muffle
в любой стойке, но без автоматической неуязвимости к обнаружению вблизи при
сочетании с невидимостью. Это принятое направление; защитная механика ещё
не выбрана и изменения в игровой код не внесены. Ниже исправлена неполнота
сравнения от14ноября: отсутствие IsSneaking у MGEF не означает, что само
заклинание разрешает любой режим движения.

**Подтверждено исходниками Skyrim Requiem:**

- Обычное Muffle имеет базовую Magnitude30, а не гарантированные100%; итог
  может меняться перками. На spell effect стоят условия IsRunning/IsSprinting
  вместе с NotEmpowered marker. Неусиленный вариант прекращается при беге/
  спринте; усиление снимает эти ограничения. Стоять или идти обычным шагом
  можно без обязательного Sneak.
- Обычная Invisibility аналогично имеет running/sprinting ограничения для
  неусиленного варианта и требует оставшейся Magicka. Это не запрет на любую
  стойку и не универсальный запрет на бег с любой невидимостью.
- Оба основных MGEF имеют общий `REQ_Illusion_Hiding` keyword и
  `REQ_Magic_FinishSpell.Exclusive`. Скрипт снимает текущий spell при новом
  эффекте с этим keyword: два отдельных поддерживаемых заклинания Muffle и
  Invisibility не дают свободную независимую пару. Их upkeep также отдельное
  ограничение, не механизм обнаружения.
- Shadow Stride специально совмещает невидимость и Muffle (база40);
  усиление разрешает Run, но IsSprinting остаётся самостоятельным запретом.
  Master Veil of Shadows тоже совмещает эффекты. Поэтому утверждать, что
  Requiem вообще не допускает такого сочетания, неверно.
- Зачарование Nightingale Boots даёт100 Muffle через `REQ_AbShow_Muffle`.
  У этого MGEF нет общего Hiding keyword, условий стойки/движения или
  FinishSpell, так что несовместимость двух spell не устраняет случай
  «зачарование100 + невидимость». Нативный MovementNoiseMult получает
  соответствующее снижение через SecondActorValueWeight=-.01.
- Каст Muffle/Invisibility имеет Normal casting sound; Muffle не равен
  бесшумному колдовству. Attack/interaction break и поиск по прошлой подсказке
  не являются доказательством пассивного обнаружения тихо идущей цели.

В просмотренных данных Requiem **не подтверждён универсальный фиксированный
радиус, в котором любой NPC обязательно обнаруживает невидимую бесшумную
цель**. Нативный detector Skyrim и его остаточные skill/perception компоненты
нельзя воспроизвести одним отсутствием шумов в нашей формуле. Точная матрица
«100% enchantment + native Invisibility, низкий/высокий Sneak, разные NPC,
Walk/Run/Sneak, малая дистанция» в Skyrim не запущена — UNTESTED. Не выдавать
ограничения spell за доказательство результата этой матрицы.

**Подтверждено у нас:** выполнены24 временных расчётных сценария реальных
player profile, shared visualPerception/auto-confirm и pure movementRate:
Muffle0/50/100 × обычная/Sneak стойка × дистанции50/150/300/1500, невидимость,
ясная геометрическая LoS, Walk, без новых weapon/cast cues и прежней памяти.
Все visual rates равны0 и auto-confirm отсутствует. При Muffle100 + Sneak
movement noise тоже0, в том числе внутри нашего point-blank радиуса160.
При обычной стойке Muffle сейчас не уменьшает шаги. Таким образом,
обсуждаемый пробел **уже существует в Sneak**; расширение Muffle лишь
распространит его на другие режимы. Временная fixture использовала реальную
movementRate вместо устаревшего пустого mock; репозиторные тесты не изменены.

**Предложение, PROPOSED / UNIMPLEMENTED:** сохранить настоящий100% Muffle
как нулевой movement noise и разрешить его в любой стойке. В существующем
observer отдельно оценивать присутствие на очень близкой дистанции с учётом
разрешённой пользы Sneak, движения и внимательности NPC. Такая проверка
требует общего пространства и незакрытой геометрии, не работает сквозь стены
и не является визуальным свидетельством кражи. Она может дать подозрение/
последнюю близкую подсказку и поиск; не должна автоматически снимать
невидимость, запускать Combat у мирного NPC или сообщать группе живые
координаты. Сильный Sneak должен помогать, а100 Muffle сам по себе не должен
заменять весь навык. Бег/спринт могут повышать риск. Конкретные коэффициенты,
порог и исход обнаружения ещё не утверждены; не добавлять их в обход общего
balance config. Это наше предлагаемое решение, не подтверждённая копия
Skyrim. Простое ограничение Muffle до95/99% и мгновенное «зрение сквозь
невидимость» всем NPC не предлагаются как замена проверки.

Дополнительные первичные источники:
[Muffle spell](https://github.com/ProbablyManuel/requiem/blob/fecf4b52d37c973968c94ef3f43fb729b1d5af1a/components/plugins/Requiem.esp/Spells/REQ_Illusion2_Muffle%20-%2008F3EB_Skyrim.esm.yaml),
[Invisibility spell](https://github.com/ProbablyManuel/requiem/blob/fecf4b52d37c973968c94ef3f43fb729b1d5af1a/components/plugins/Requiem.esp/Spells/REQ_Illusion2_Invisibility%20-%20027EB6_Skyrim.esm.yaml),
[FinishSpell](https://github.com/ProbablyManuel/requiem/blob/fecf4b52d37c973968c94ef3f43fb729b1d5af1a/components/papyrus-scripts/src/magic/REQ_Magic_FinishSpell.psc),
[Shadow Stride](https://github.com/ProbablyManuel/requiem/blob/fecf4b52d37c973968c94ef3f43fb729b1d5af1a/components/plugins/Requiem.esp/Spells/REQ_Illusion3_ShadowStride%20-%2042936F_Requiem.esp.yaml),
[Nightingale Boots](https://github.com/ProbablyManuel/requiem/blob/fecf4b52d37c973968c94ef3f43fb729b1d5af1a/components/plugins/Requiem.esp/ObjectEffects/REQ_Ench_NightingaleBoots%20-%200FCC07_Skyrim.esm.yaml),
[Muffle ability effect](https://github.com/ProbablyManuel/requiem/blob/fecf4b52d37c973968c94ef3f43fb729b1d5af1a/components/plugins/Requiem.esp/MagicEffects/REQ_AbShow_Muffle%20-%2000085C_Requiem.esp.yaml).

## Вывод

Общие факторы похожи: направление взгляда, геометрическая видимость, свет,
движение, шум брони, навык и перки. Однако наша система не воспроизводит
нативную формулу Skyrim: она отдельно накапливает зрительное и слуховое
подозрение, управляет поиском и передаёт свидетельства потребителям.
Процент «сходства» и прямое отношение дистанций двух движков здесь недостоверны.

Наиболее существенные расхождения: мгновенное распознавание без требования
достаточного света; полное выключение пользы навыка без первого перка и
при тяжёлой броне; отсутствие прямого влияния навыка на шум шагов; приглушение
только в Sneak. Урон скрытых атак также существенно отличается, но его нужно
настраивать отдельно от обнаружения.

## Обнаружение и движение

| Область | Текущий Morrowind Requiem | Skyrim Requiem / граница вывода |
|---|---|---|
| Модель | Свои показатели зрительного/слухового подозрения и состояния UNAWARE / SUSPICIOUS / SEARCHING / COMBAT | Нативное обнаружение Skyrim с изменёнными параметрами и перками; численно это другая модель |
| Скрытность без Stealth I | Навык не даёт уменьшения обнаружения; приседание получает штраф ×3; нативная польза навыка также подавлена нашим адаптером | `fSneakSkillMult=.425`; Stealth I добавляет15 к detection Sneak. Аналогичного полного обнуления навыка в просмотренных detection entries не найдено |
| Stealth I / II | Меняют коэффициент зрительного уменьшения на `.0036` / `.0045` за единицу навыка | Дают соответственно +15 / +35 effective detection Sneak, без сложения рангов |
| Шаги | Отдельная модель; сам навык Sneak их не уменьшает. Sneak ×.50, Muffled Movement ×.85, Shadowrunner ×.90 | Muffled Movement добавляет15 к detection Sneak, а не буквально уменьшает излучаемый звук на15%. Это другая семантика бонуса |
| Тяжёлая броня | Любая соответствующая часть, кроме щита, выключает пользу навыка и положительные movement-перки. Купленный Stealth I всё же снимает штраф ×3 | Heavy Armor выключает перечисленные бонусы перков; сам ненулевой базовый skill component не обнуляется этими условиями |
| Приглушение | Снижает шаги только в Sneak. Стоя/при обычной ходьбе и беге активный Muffle не уменьшает излучение | Эффект меняет MovementNoiseMult, условия IsSneaking у просмотренного Muffle нет |
| Движение и броня | Walk .50 / Run1 / Sprint1.35; масса экипированной брони даёт от ×1 до ×1.75 при весе60. Используется rawWeight, не EAW | Есть отдельные native sound/weight/light-movement coefficients; нельзя переносить их как множители нашей формулы |
| Зрение | Общий угол150°, центр/край ×1.70/.60; Blind уменьшает дальность; есть видовые профили | Параметр `fDetectionViewCone=165`; равенство итоговой геометрии движков не проверено |
| Открытое положение | При положительном зрительном контакте внутри1600: стоящий или Sneak без mastery распознаётся сразу. Внутри160 — также обученный Sneak | Прямого эквивалента нашего отдельного правила1600 в изученных данных не установлено; нативный результат нужно измерять |

Сведения о нативном skill component — вывод из данных Requiem и отсутствия
аналогичного нашего адаптера среди просмотренных detection entries, не замер
Skyrim. Нельзя из `fSneakSkillMult` получить точный процент уменьшения шума
в нашей модели.

### Проверенные расчётные сценарии

Реальная функция `stealth_player.buildProfile`, без эффектов, прочих расовых
бонусов и визуального сокрытия. Меньший visual multiplier означает меньший
обычный зрительный gain **до** proximity floor / instant confirmation.
Noise multiplier не включает Walk/Run/Sprint, массу брони и геометрию звука.

| Профиль в Sneak | Зрительный множитель | Множитель излучения шагов |
|---|---:|---:|
| Навык5, без перков | 1.05 | .50 |
| Навык100, без перков | 1.05 | .50 |
| Навык100, Stealth I | .224 | .50 |
| Навык100, Stealth II | .1925 | .50 |
| Навык100, Stealth II, тяжёлая броня | .35 | .50 до штрафа массы |
| Навык100, Stealth II + Acrobatics + Shadowrunner + Muffled Movement, без тяжёлой брони | .1449 | .3825 |

Проверены ещё18 комбинаций реальных shared vision/confirmation функций:
три первых соответствующих профиля (untrained / I100 / II100), дистанции500
и1500, visibility .18 / .30 /1, неподвижный персонаж перед NPC, чистая LoS.
Без mastery **все шесть** комбинаций дают `untrained-sneak` instant confirmation.
При visibility .18 на1500 обычные visual gains равны5.262894 /1.12275072
/ .9648639 в секунду соответственно. У двух обученных профилей мгновенного
распознавания в этих точках нет. Это не измерение времени обнаружения в игре.

Следствие: важный разрыв находится не только в коэффициентах перков.
Без первого перка широкий instant-confirm путь обходит пользу слабого света.
Обнулённый свет и закрытая геометрия блокируют его, но минимальная обычная
видимость .18 — уже положительная. Proximity floor внутри300 также ограничивает
пользу навыка и использует минимум visibility .35.

### Освещение

Текущий Lua lighting owner оценивает время суток, погоду, локальные динамические
источники и их геометрическое перекрытие. Во всех интерьерах базовый ambient .30,
минимум visibility .18, переносимый свет даёт минимум .92. Это приближение:
финальная яркость изображения, статическое освещение и графические тени
не равны этой оценке. API финальной освещённости персонажа в просмотренной
установленной документации OpenMW Lua не найдено.

Не обещать точное распознавание темноты без дополнительного API движка.
Уже существующий Cliff Racer profile имеет `exposedMinimumVisibility=.35`;
общий подход можно расширить внутри текущего vision owner.

### Слух, поиск и свидетели

Наш gain слуха использует дистанцию, режим движения, сырую массу брони,
Sneak/perk/Muffle emission и перекрытие звука. Weapon/cast pulses независимы.
Численная скорость движения используется для зрительного движения, но не
для громкости шагов: недавнее ускорение обычного Run само по себе шаги не усилило.

Подозрительный звук оставляет ограниченную во времени точку, NPC поворачивается
и ищет; союзникам передаётся локальная подсказка, не постоянная позиция персонажа.
Это полезные собственные правила, оснований переписывать их в этом аудите нет.
Нативные Skyrim expire/search timers и наши state timers нельзя сравнивать
как одно и то же время «забывания».

Обычная кража предметов/контейнеров/книг уже использует shared owned witness
vision согласно разделу STEALTH от2026-11-08. Более старые тексты от2026-10-06
о полностью нативном crime detection описывают прежнее состояние. Частичные
исключения квестов/скриптов остаются; услышать звук само по себе не означает
увидеть кражу. Не создавать отдельную формулу для свидетелей при настройке света.

## Скрытые атаки — отдельный вопрос баланса

| Изолированный множитель | У нас | Нативная база / расчёт по данным оригинала |
|---|---:|---:|
| Ближняя атака без Anatomy | ×1.5 | ×3 |
| Дальняя атака без Anatomy | ×1.25 | ×2 |
| Ближняя, подходящий humanoid + Anatomical Lore | ×5 итоговый | База3 × perk5 = ×15, Estimate |
| Дальняя, подходящий humanoid + Anatomical Lore | ×2 итоговый | База2 × perk2 = ×4, Estimate |

Наши Anatomy значения **заменяют** базовый multiplier; они не умножают1.5/1.25.
Combat integration старается предварительно убрать известный нативный unaware
critical, поэтому нельзя объявлять собственные ×5 дополнительными поверх
Morrowind critical. При неизвестном baseline применяется консервативный AP-only путь.

Расчёт оригинала предполагает бодрствующую подходящую цель, одиночную обычную
атаку, отсутствие дополнительных dagger/enchantment/book modifiers и попадание
в допустимый диапазон. Это сравнение множителей, не фактического урона/TTK;
применение native entry points в игре не замерено. У оригинала также есть
отдельные правила sleeping targets и archery-range cutoffs по навыку
(1280 при Archery<10 до5888 при Archery<100). У нашего sneak-attack eligibility
нет аналогичного skill-dependent общего ranged cutoff;512 ограничивает
Deft Strike AP, а не все скрытые попадания. Переносить дистанции между движками
без проверки масштаба нельзя.

## Предлагаемый порядок доработок — PROPOSED, не DECIDED

1. **Свет и мгновенное узнавание.** Сохранить быстрое распознавание стоящего
   перед лицом/на свету персонажа; добавить условие освещённости в широкое
   правило1600 через общий helper. Проверить также близкий visual floor.
   Выбор порога — после сцены тёмный коридор / комната / факел, а не копированием
   коэффициента Skyrim. Это уточнение ранее принятого instant-recognition правила.
2. **Навык и слух.** В существующем player/noise profile дать разрешённой
   части навыка влиять на шаги; проверить, что movement-перки и Muffle не
   учитываются дважды. Для первого прохода можно сохранить принятую perk gate.
   Отмена полного skill-zero без перка — отдельное изменение нашего дизайна.
3. **Тяжёлая броня.** Если нужна более близкая оригиналу модель, сохранять
   собственный вклад навыка, отключать бонусы stealth-перков и учитывать массу
   в шуме. Это пересматривает принятое подавление skill scaling; автоматически
   считать текущую реализацию ошибкой нельзя.
4. **Приглушение вне Sneak.** Рассмотреть единое уменьшение movement noise
   во всех режимах. Звуки оружия/каста оставить отдельными. Это меняет ранее
   принятое Sneak-only правило и требует решения, а не незаметной правки.
5. **Урон и дальность скрытой атаки.** После настройки обнаружения отдельно
   решить желаемую силу первого удара. Ориентиры ×3/×2 базово и данные Anatomy
   показывают разницу, но не обосновывают немедленный тройной buff урона.
6. **Второй проход.** Проверить угол зрения165 против150, освещение интерьеров
   и различия уже существующих species profiles. Расширять общие модули,
   не вводить второй detector или собственные независимые crime rolls.

## Проверка и ограничения

TESTED / PASS существующие scoped models: `test_stealth_native_gate`,
`test_illusion_muffle_integration`, `test_container_theft_observer`,
`test_sneak_eye`, `test_cliff_racer_vision`. Это модели, не native gameplay.

Три дополнительных существующих теста не проходят в исходном виде:
`test_visual_confirmation` и `test_small_animal_observer` подменяют
`stealth_noise` пустой таблицей, хотя observer теперь вызывает `movementRate`;
`test_illusion_blind_vision` допускает только `fAlarmRadius` в GMST stub,
но observer запрашивает также greeting GMST. Во временных копиях восстановлены
настоящая pure `movementRate` и forwarding прочих GMST исходной fixture.
После этого все три проверки PASS. Репозиторные fixtures не изменены.
Найденные падения не доказывают runtime-регрессию; обновление fixtures остаётся
открытой задачей. Ещё выполнены24 расчётных сценария выше реальными Lua closures.

Native acceptance UNTESTED: тёмное/светлое помещение, стоя/Sneak, Stealth0/I/II,
лёгкая/тяжёлая броня, Muffle стоя/в Sneak, NPC спереди/сзади/за стеной,
слуховой поиск и группа, кража с видящим свидетелем, скрытые melee/ranged hits.
Сначала записывать source skill, light, visual/noise gain, instant reason и
фактическую реакцию, затем выбирать новые значения централизованного config.

## Исходники

Текущие: [профиль](../../scripts/Requiem/stealth_player.lua),
[зрение/свидетельства](../../scripts/Requiem/stealth_observer.lua),
[шум](../../scripts/Requiem/stealth_noise.lua),
[skill gate](../../scripts/Requiem/native_sneak_gate.lua),
[скрытые атаки](../../scripts/Requiem/sneak_attack.lua),
[combat integration](../../scripts/Requiem/sneak_attack_combat.lua),
[balance](../../scripts/Requiem/balance_config.lua).

Официальный снимок Requiem:
[Stealth I](https://github.com/ProbablyManuel/requiem/blob/fecf4b52d37c973968c94ef3f43fb729b1d5af1a/components/plugins/Requiem.esp/Perks/REQ_Sneak_Stealth1%20-%200BE126_Skyrim.esm.yaml),
[Stealth II](https://github.com/ProbablyManuel/requiem/blob/fecf4b52d37c973968c94ef3f43fb729b1d5af1a/components/plugins/Requiem.esp/Perks/REQ_Sneak_Stealth2%20-%200C07C6_Skyrim.esm.yaml),
[Muffled Movement](https://github.com/ProbablyManuel/requiem/blob/fecf4b52d37c973968c94ef3f43fb729b1d5af1a/components/plugins/Requiem.esp/Perks/REQ_Sneak_MuffledMovement%20-%20058213_Skyrim.esm.yaml),
[Muffle](https://github.com/ProbablyManuel/requiem/blob/fecf4b52d37c973968c94ef3f43fb729b1d5af1a/components/plugins/Requiem.esp/MagicEffects/REQ_Illusion2_Muffle_Muffle%20-%203FA2B0_Requiem.esp.yaml),
[GameSettings](https://github.com/ProbablyManuel/requiem/tree/fecf4b52d37c973968c94ef3f43fb729b1d5af1a/components/plugins/Requiem.esp/GameSettings),
[Anatomical Lore](https://github.com/ProbablyManuel/requiem/blob/fecf4b52d37c973968c94ef3f43fb729b1d5af1a/components/plugins/Requiem.esp/Perks/REQ_Sneak_AnatomicalLore%20-%201036F0_Skyrim.esm.yaml),
[shared sneak-attack rules](https://github.com/ProbablyManuel/requiem/blob/fecf4b52d37c973968c94ef3f43fb729b1d5af1a/components/plugins/Requiem.esp/Perks/RFTI_Player_SneakAttack%20-%20AD3A2E_Requiem.esp.yaml),
[archery cutoffs](https://github.com/ProbablyManuel/requiem/blob/fecf4b52d37c973968c94ef3f43fb729b1d5af1a/components/plugins/Requiem.esp/Perks/RFTI_Player_SneakAttack_RangedDistance%20-%20050EED_Requiem.esp.yaml).
