## 2026-10-14 — Owned absorption resource return restored

IMPLEMENTED: elemental/Sun/Magicka-transfer and Illusion hits now restore the
victim's Magicka after successful absorption. The earlier native-resource-return
wording below did not cover these later owned transports. They now use a shared
base-cost/charge snapshot with per-interval allocation and capped local credit;
see [Magic](MAGIC.md#owned-absorption-resource-return--2026-10-14).
Existing native return, pooled80% chance cap and Ward-before-absorption order
remain unchanged. Focused models and native stat API probe TESTED; full combat
validation UNTESTED. Improved Wards refund remains a separate mechanic.

# Mysticism defense / metamagic — 2026-09-30

DECIDED: MR I25 requiresApprentice (+10percentage points), II50 requiresI (+10), III75 requiresII (+10). Thesis75 requiresExpert (+10% global spell-cost reduction). Absorption100 requiresThesis (+30% pooled absorption). Improved Wards remains separate. Parent edges registered in requirement.graph as well as tree.parent; new branch roots connect to the corresponding mastery. No NPC grants.

IMPLEMENTED / gameplay UNTESTED: five perk nodes, config values, RU/EN. Player attribute_effects owns three additional additive contributions through modifyEffectTo: ResistMagicka; pureBonuses.effects.spellCostReduction; pureBonuses.effects.spellAbsorption. Applied deltas saved/loaded with existing applied table, no duplicate additions or replacement of gear/potions. Perk removal reverses owned delta. Attribute formulas unchanged. Existing resistance cap/weakness/element bridge and Character Sheet use aggregate effects. Cost uses existing magic_cost_rules: Intelligence multiplier multiplied by (1-min(explicit reduction,80)/100); explicit sources add before existing80cap. Applies across schools and canonical upkeep resolver. All spell channels now use canonical getChannelCost, including former flat Ward/Telekinesis/legacy Detect. Mystic Dodge fixed ability cost remains unchanged.

Absorption sources pool additively, existing cap80. Existing attribute_effects.applyPooledSpellAbsorption forwards aggregate to native SpellAbsorption. По уточнению пользователя это и есть полный scope перка: +30 percentage points к requiem_spell_absorption. Новая incoming-механика не нужна.

## Canonical order and separation — DECIDED

Уточнение пользователя от2026-09-30 отменяет прежнее требование Absorption-before-Ward. Существующий порядок обработки сохраняется. Не создавать новый incoming-magic interceptor, второй absorption roll/resolver или менять SFP/движок ради этого перка. Magical Absorption — дополнительный источник существующего pooled absorption (+30pp до общего cap80), с текущей native resource-return semantics.

Improved Wards полностью отдельный: успешный полный магический блок расходует incomingPower из currentWP, затем возвращает реально потраченную WP × refundFraction. refundFraction=.10+.15*clamp((Mysticism-50)/50,0,1), snapshot на START. Break/physical дают0refund; local player event ограничивает Magicka максимумом. Поглощение не добавляет отдельный ward refund, а Improved Wards не увеличивает absorption chance. Существующие SFP cancel/veto/reflection и native порядок не менялись.

IMPLEMENTED / gameplay UNTESTED. Tests PASS: test_mysticism_perks (пять узлов/пороги/graph/ownership), test_mysticism_sources (MR10/20/30, source stacking, cap80, идемпотентность/удаление), test_wards (refund/cap/no-break-refund, snapshot/профили/регрессия dispatch). Приоритет absorption-before-ward больше не является тестовым требованием. Реальные absorption procs и внешний native pipeline не сертифицированы этими mock tests; ранее отмеченная проблема native health rollback остаётся отдельной.
