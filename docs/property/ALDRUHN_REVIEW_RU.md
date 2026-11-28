# Альд’рун — целые ячейки, первая ручная разметка

IMPLEMENTED / новый каталог в игре UNTESTED. Это дизайнерская разметка по выгруженному контенту, а не подтверждённые движком права доступа.
PRIVATE не реализует запрет входа; MIXED требует дальнейших границ зон. Квесты и приглашения остаются отдельной работой.

| Cell ID | Тип | Доступ | Хозяин / организация |
|---|---|---|---|
| ald-ruhn, ald skar inn | TAVERN | Смешанная | boderi farano |
| ald-ruhn, arobar guard quarters | MANOR | Частная | miner arobar |
| ald-ruhn, arobar manor bedrooms | MANOR | Частная | miner arobar |
| ald-ruhn, arobar manor entrance | MANOR | Частная | miner arobar |
| ald-ruhn, arobar private quarters | MANOR | Частная | miner arobar |
| ald-ruhn, aryni orethi's house | RESIDENCE | Частная | aryni orethi |
| ald-ruhn, bevene releth: clothier | SHOP | Смешанная | bevene releth |
| ald-ruhn, bivale teneran: clothier | SHOP | Смешанная | bivale teneran |
| ald-ruhn, boldrisa andrano's house | RESIDENCE | Частная | boldrisa andrano |
| ald-ruhn, braynas hlervu's house | RESIDENCE | Частная | braynas hlervu |
| ald-ruhn, cienne sintieve: alchemist | SHOP | Смешанная | cienne sintieve |
| ald-ruhn, codus callonus: bookseller | SHOP | Смешанная | codus callonus |
| ald-ruhn, council club | TAVERN | Смешанная | darvam hlaren |
| ald-ruhn, council hostel | TAVERN | Смешанная | — |
| ald-ruhn, dandera selaro: smith | SHOP | Смешанная | dandera selaro |
| ald-ruhn, daynes redothril: pawnbroker | SHOP | Смешанная | daynes redothril |
| ald-ruhn, dravasa andrethi's house | RESIDENCE | Частная | dravasa andrethi |
| ald-ruhn, drinar varyon's house | RESIDENCE | Частная | drinar varyon |
| ald-ruhn, galsa gindu's house | RESIDENCE | Частная | galsa gindu |
| ald-ruhn, galthragoth's house | RESIDENCE | Частная | galthragoth |
| ald-ruhn, gildan's house | RESIDENCE | Частная | gildan |
| ald-ruhn, gindrala hleran's house | RESIDENCE | Частная | gindrala hleran |
| ald-ruhn, goras andrelo's house | RESIDENCE | Частная | goras andrelo |
| ald-ruhn, guard tower 1 | SERVICE | Фракционная | redoran |
| ald-ruhn, guard tower 2 | SERVICE | Фракционная | redoran |
| ald-ruhn, guild of fighters | FACTION_HALL | Смешанная | fighters guild |
| ald-ruhn, guild of mages | FACTION_HALL | Смешанная | mages guild |
| ald-ruhn, guls llervu's house | RESIDENCE | Частная | guls llervu |
| ald-ruhn, hanarai assutlanipal's house | RESIDENCE | Частная | hanarai assutlanipal |
| ald-ruhn, ienas sarandas's house | RESIDENCE | Частная | ienas sarandas |
| ald-ruhn, ilmiril's house | RESIDENCE | Частная | ilmiril |
| ald-ruhn, llether vari: enchanter | SHOP | Смешанная | llether vari |
| ald-ruhn, llethri guard quarters | MANOR | Частная | garisa llethri |
| ald-ruhn, llethri manor bedrooms | MANOR | Частная | garisa llethri |
| ald-ruhn, llethri manor entrance | MANOR | Частная | garisa llethri |
| ald-ruhn, llethri private quarters | MANOR | Частная | garisa llethri |
| ald-ruhn, malpenix blonia: trader | SHOP | Смешанная | malpenix blonia |
| ald-ruhn, manor district | OTHER | Публичная | — |
| ald-ruhn, morag tong guildhall | FACTION_HALL | Смешанная | morag tong |
| ald-ruhn, morvayn quarters | RESIDENCE | Частная | brara morvayn |
| ald-ruhn, pellecia aurrus's house | RESIDENCE | Частная | pellecia aurrus |
| ald-ruhn, practice room | SERVICE | Фракционная | redoran |
| ald-ruhn, ramoran manor | MANOR | Частная | hlaren ramoran |
| ald-ruhn, ramoran private quarters | MANOR | Частная | hlaren ramoran |
| ald-ruhn, redoran council entrance | FACTION_HALL | Публичная | redoran |
| ald-ruhn, redoran council hall | FACTION_HALL | Смешанная | redoran |
| ald-ruhn, sarethi guard quarters | MANOR | Частная | athyn sarethi |
| ald-ruhn, sarethi manor | MANOR | Смешанная | athyn sarethi |
| ald-ruhn, tauryon's house | RESIDENCE | Частная | tauryon |
| ald-ruhn, temple | FACTION_HALL | Смешанная | temple |
| ald-ruhn, the rat in the pot | TAVERN | Смешанная | lirielle stoine |
| ald-ruhn, tiras sadus: general merchandise | SHOP | Смешанная | tiras sadus |
| ald-ruhn, tuveso beleth: smith | SHOP | Смешанная | tuveso beleth |
| ald-ruhn, venim manor bedrooms | MANOR | Частная | bolvyn venim |
| ald-ruhn, venim manor entrance | MANOR | Частная | bolvyn venim |
| ald-ruhn, venim manor guard quarters | MANOR | Частная | bolvyn venim |
| ald-ruhn, venim manor private quarters | MANOR | Частная | bolvyn venim |
| ald-ruhn, venim manor right wing | MANOR | Частная | bolvyn venim |

Для поместий хозяин задаётся как хозяин семьи/поместья, а не как каждый владелец чашки. Служебные помещения семьи PRIVATE; принадлежность к Redoran не даёт автоматического допуска.
Сарети MIXED: семейные комнаты и встречи находятся в одной ячейке. Поместья Venim/Arobar/Llethri/Ramoran получают PRIVATE с будущими исключениями для приглашений и квестов.
Веним: отдельно проверить маршрут спасения Варвура Сарети до любого применения trespassing. Не включать запреты по текущей разметке.
