# Movement and Armor Weight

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
