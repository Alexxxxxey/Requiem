# CHAT HANDOFF — 2026-09-30

- Commit: base HEAD3c597cd, новый commit не создавался.
- Goal: все поддерживаемые spells учитывают общие cost modifiers; отключить enemy starter; привязать новые ветки к mastery.
- Design decisions: устранены прежние flat-cost исключения Ward/Telekinesis/старыхDetect. Общие эффекты работают как у остальных spells. MR I25→Apprentice; Thesis75→Expert. MRII→I/MRIII→II/Absorption→Thesis сохранены; ImprovedWards→Novice сохранён.
- Implementation summary: detect legacy drain и telekinesis используют getChannelCost; ward snapshot хранит baseUpkeep после wardperk/empowered, на каждом tick общий resolver даёт реальный расход. Preview считает тем же resolver. MWE former legacy lines/fallback ward preview тоже показывают расчёт. Shared Intelligence/mastery/explicit-source caps/armor rules сохранены. Нового upfront cost/округления нет. Mystic Dodge fixed cost не менялся.
- Important files changed: scripts/Requiem/{balance_config,perk_framework_integration,detect_channel_player,telekinesis_player,reflect_channel_player,magic_window_extender_integration}.lua; tools/{test_mysticism_perks,test_wards,test_spell_presentation,test_ward_enemy}.lua; docs/CURRENT_WORK,CHANGELOG_DEV,DESIGN/WARDS,DESIGN/MYSTICISM_METAMAGIC и этот handoff.
- Balance/config values changed: reflectChannel.enemyTest.enabled=false; base drain не менялся. Новые graph prerequisites как выше. Итоговый channel drain теперь включает общий resolver.
- Migration/save compatibility notes: миграций нет; существующий сохранённый enemy не удаляется отключением стартера. Ward WP/refund/mode snapshot сохранён, общий cost multiplier live.
- Test status: perk graph, ward drain при изменении multiplier/30/60/144FPS, UI71спелл RUEN, detection, telekinesis, levitation/shared channels, knock/cost/starter regressions PASS; syntax/diff check PASS. Gameplay UNTESTED.
- Known issues: старый native health rollback отдельный; не изменялся. Absorption pipeline не менялся.
- Open questions: нет.
- Recommended next step: проверить MWE и Magicka/s до/после Thesis/INT/potion на Ward, Detect, Telekinesis и Levitation; проверить линии Apprentice→MRI и Expert→Thesis; новый старт без дреморы.
