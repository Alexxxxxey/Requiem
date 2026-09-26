# Stealth

Stealth перерабатывается в сторону более осмысленной awareness/search system,
частично вдохновлённой Skyrim Requiem.

Не использовать глобальный "вся локация знает о игроке" подход.

## Awareness model — CURRENT DIRECTION

Основные состояния прототипа включали:

UNAWARE
→ SUSPICIOUS
→ SEARCHING
→ DETECTED
→ COMBAT

Не считать конкретные старые numeric thresholds окончательными,
если они не закреплены актуальным balance config.

## Suspicion inputs

Базовая модель detection должна учитывать такие вещи, как:

- line of sight;
- view angle;
- distance;
- movement;
- noise;
- armor / Effective Armor Weight;
- Sneak-related modifiers;
- last known / heard position.

Более сложные lighting/surface systems могут внедряться отдельными проходами.

## Heard reaction — CURRENT DECISION

Когда NPC слышит подозрительный звук:

- он должен повернуться в сторону источника звука;
- если после этого видит игрока → WARNING / дальнейшая visual reaction;
- если игрок не обнаружен визуально → SEARCHING.

Это направление было принято для тестирования.

## Search behavior

SEARCHING должен использовать информацию о последнем известном
или услышанном положении игрока.

NPC не должен просто "магически знать" текущее положение скрытого игрока.

## Group search — CURRENT DESIGN DIRECTION

Если один NPC обнаруживает подозрительную активность,
ближайшие союзники могут подключаться к поиску.

Но:

- им не копируется полноценное индивидуальное detection state;
- не должно быть бесконечной chain relay;
- распространение ограничивается радиусом / локальным контекстом;
- передаётся приблизительная last known position / awareness information;
- SEARCH alert не должен автоматически превращать всю группу в COMBAT.

Цель — локальный групповой поиск,
а не dungeon-wide aggro.

## Invisibility / Muffle

Invisibility должен блокировать обычное visual detection,
пока соответствующая механика не нарушена другим правилом.

Muffle / `requiem_muffle` снижает movement noise.

Khajiit racial noise bonus использует эту же общую систему,
а не отдельный параллельный effect.

## Current balance status

Некоторые hearing-memory и slow-creep параметры старых v0.96x prototypes
оставались UNTESTED.

Не считать их финальным balance point только потому,
что соответствующий код существует.
