# CHAT HANDOFF — Ward enemy spawn fix

- Commit: HEAD3c597cd, без нового commit.
- Goal: противник должен появляться перед игроком.
- Design decisions: обычное сохранение тестового actor reference вместо неподдерживаемого setSaveState(false); пауза меню останавливает starter.
- Implementation summary: лог22:27:40 подтвердил nil method setSaveState, из-за чего созданный объект удалялся обработчиком ошибки до teleport. Удалён вызов, добавлены onSave/onLoad actor/pending, защита от повторного spawn и лог позиции. Сохранено850units впереди по rotation игрока, onGround=true, Combat через1s.
- Important files changed: scripts/Requiem/alteration_test_starter_global.lua; tools/test_ward_enemy.lua; docs/CURRENT_WORK.md, CHANGELOG_DEV.md, DESIGN/WARDS.md, этот handoff.
- Balance/config values changed: нет.
- Migration/save compatibility notes: миграций нет; сохраняется текущий test actor/pending state. Предыдущая запись о несохраняемой копии больше не актуальна.
- Test status: mock startup/Combat/paused/save-load no-duplicate PASS; синтаксис PASS. Gameplay UNTESTED.
- Known issues: placement перед игроком без сложного поиска свободной точки — тестировать на открытом месте; native AI может перейти в melee вблизи.
- Open questions: нет.
- Recommended next step: перезапустить тестовый старт, закрыть стартовые окна; проверить появление дреморы впереди и выстрелы. В логе ожидаются WardTest SPAWN и READY.
