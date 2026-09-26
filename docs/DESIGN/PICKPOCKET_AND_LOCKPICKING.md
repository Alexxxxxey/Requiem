# Pickpocket, Lockpicking and Traps

## Pickpocket

Рабочая база:

v0.96z77a

Pickpocket branch был признан закрытым для текущего прохода.

### Activation — FINAL

Активация NPC в Sneak открывает pickpocket inventory
через Inventory Extender-based flow.

### Detection — FINAL

Detection при попытке кражи проверяется прежде всего по самой жертве.

Если жертва обнаруживает игрока:

- кража блокируется;
- создаётся соответствующее crime consequence.

После прохождения требуемых skill/perk checks
незамеченная кража считается успешной.

Обычные сторонние witnesses в этой системе не участвуют.

### XP — CURRENT ACCEPTED SYSTEM

Используются базовые значения XP:

- 1
- 3.5
- 8

с дополнительным бонусом:

+5% за requirement step,
до cap +50%.

Точные условия выбора базовой ступени брать из текущей реализации.

## Traps

### When to offer trap inspection — CURRENT DECISION

Предлагать проверить объект на trap следует тогда,
когда:

- у игрока есть первый необходимый trap-related perk;
- в инвентаре есть хотя бы один probe любого качества.

Исключения могут существовать для специальных settlement doors.

### Already handled objects — CURRENT DECISION

Не предлагать trap inspection повторно,
если игрок:

- уже обезвредил trap;
или
- хотя бы один раз успешно открыл этот container/door.

Эту информацию желательно сохранять достаточно долго,
чтобы не раздражать повторными предложениями.

### Probe handling — CURRENT DECISION

После использования / снятия probe
не экипировать игроку автоматически кулаки.

### Animation — PLANNED / requested

Во время lock/trap interaction желательно проигрывать
подходящую tool-use / attack-like animation,
если это технически совместимо с OpenMW.

### Trap convenience settings

Convenience options для trap interaction должны быть вынесены в settings.

Default direction:
удобные автоматизации включены по умолчанию,
если конкретная setting не была позже изменена.

## Lockpicking

Lockpicking имеет собственный Requiem interaction / minigame work.

Не менять зафиксированное визуальное положение lockpick/knife
из рабочего checkpoint:

Requiem_v0.96z74j_LIVE_WRENCH_TUNER_UI_FIX_RU_DEBUG.zip

без явной причины.

Пользователь подтвердил,
что положение knife/lockpick в этой версии правильное.
