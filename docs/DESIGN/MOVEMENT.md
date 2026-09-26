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

## Armor skill interaction — FINAL direction

Light Armor при skill 100:
вес Light Armor должен фактически игнорироваться для соответствующей weight penalty.

Heavy Armor:
высокий skill частично снижает effective weight / связанные penalties.

Точные числовые коэффициенты должны оставаться в balance config.

## Fatigue

Fatigue drain увеличивается с worn armor weight.

Armor skill уменьшает этот drain.

## Sprint

Sprint увеличивает:

- run speed;
- swim speed;
- Fatigue drain.

Sprint не должен использовать inventory weight.

Отдельная RUN animation не требуется только ради sprint system.
