Morrowind Requiem v0.96z81bm — Fireplace / large-static context fix

Изменения:
- Контекстные действия теперь проверяют дистанцию до точки попадания rendering ray (hitPos), а не только до origin reference.
- Исправляет крупные statics с удалённым origin, в частности in_nord_fireplace_01.
- Fallback на object.position сохранён, если hitPos недоступен.
- Sun's Dusk остаётся опциональным; его cooking-station classifier/fallback не менялись.
- Трактирщик и cooked-record fixes из z81bl сохранены.
