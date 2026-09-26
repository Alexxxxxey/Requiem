# Items and Equipment Database

Item database является общей основой для:

- material classification;
- crafting;
- upgrading;
- pricing;
- weapon/armor balancing;
- UI information.

## Canonical equipment sources — FINAL

Допустимые источники:

- Morrowind
- Tribunal
- Bloodmoon
- OAAB Data
- Tamriel Data

WEP полностью исключён.

Не использовать:

- WEP models;
- WEP items.

Community Equipment Integration не используется.

## Material tagging — FINAL architecture

Каждый поддерживаемый weapon/armor должен иметь
явный physical material tag там, где это возможно.

Не определять material через ненадёжный substring fallback,
если item уже может быть внесён в canonical database явно.

## Craftability and material are independent

Каждый item может отдельно иметь:

- material;
- craftability;
- upgradeability;
- perk requirements;
- material requirements.

Material tag сам по себе не означает,
что предмет можно craft/upgrade.

## Unknown material audit — CURRENT WORK

Ранее оставалось:

74 equipment items без окончательно определённого physical material:

- 31 weapons;
- 43 armor.

Также были отдельные model ambiguities,
которые требуют visual/model inspection.

Не присваивать material наугад только ради закрытия списка.

## Model inspection

Если material неочевиден из record/data,
разрешается проверять actual model/texture used in game.

Visual evidence можно использовать как дополнительный источник
для material classification.

## Gems

Precious gems относятся к Misc/resource classification,
а не к обычной алхимии.

## Testing / debug catalog

Requiem Test Chest используется как удобный testing tool
для supported equipment/consumables.

Debug distribution не является world distribution design.

Не путать выдачу предметов в test chest с их окончательным placement в мире.
