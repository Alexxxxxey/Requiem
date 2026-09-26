# NPC AI

NPC AI будет постепенно адаптироваться к новым Requiem mechanics.

Не создавать отдельные конфликтующие AI frameworks для каждой системы.

## Shared systems

По возможности NPC должны использовать те же gameplay concepts,
что и player:

- movement;
- awareness;
- spell systems;
- continuous casting;
- quick casting;

но implementation может отличаться там,
где OpenMW AI требует adapter layer.

## Movement adapter — STABLE BASELINE

NPC movement adapter / activation cache:

v0.47j

был признан стабильным.

Не возвращаться к прямой записи NPC movement inputs,
которая ранее создавала feedback/conflict с OpenMW AI movement.

Recalculation должна выполняться только,
когда relevant inputs действительно изменились.

## Stealth awareness

Stealth/group search logic должна работать через единый awareness model.

Не запускать параллельно несколько независимых detection AI systems,
если их можно интегрировать через общий Awareness Core/API.

## Group alert

Nearby allies могут получать локальные awareness/search alerts.

Не делать бесконечный relay chain.

Не копировать автоматически COMBAT state всей группе.

## Continuous / quick casting — PLANNED

После интеграции continuous spell casting / quick cast
NPC AI в будущем должно уметь использовать эти механики.

Это нужно учитывать при дальнейшей переработке magic AI.

Не считать это уже реализованным только из-за поддержки player-side casting.

## NPC magicka regeneration

NPC не обязаны использовать ту же нормализацию Willpower,
что игрок.

Допустимо, что NPC имеют более высокий magicka regeneration,
если это требуется текущим combat design.
