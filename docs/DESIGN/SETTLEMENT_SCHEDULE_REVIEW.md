# Вварденфелл — расписания и случаи для ручного разбора

Источник — размещения базового Morrowind.esm с двумя личными кроватями Requiem в форте Пелагиад, четырьмя явно назначенными супружескими двуспальными кроватями и выбранной личной кроватью Брары Морвейн. Числа относятся к экземплярам NPC. «Своя служба» означает исходный пост перевозчика или другой службы с круглосуточным доступом. «Исходный AI» означает, что расписание уступает управление оригиналу. У таких NPC не резервируется мебель и не меняется замок.

| Поселение / территория | Назначено расписание, включая службу | Исходный AI |
|---|---:|---:|
| Seyda Neen | 27 | 2 |
| abaelun mine | 6 | 0 |
| abebaal egg mine | 0 | 6 |
| ahallaraddon egg mine | 2 | 0 |
| ahemmusa camp | 16 | 0 |
| ald velothi | 17 | 0 |
| ald-ruhn | 170 | 6 |
| andasreth | 0 | 19 |
| arano plantation | 3 | 0 |
| arvel plantation | 7 | 5 |
| asha-ahhe egg mine | 2 | 5 |
| bal isra | 0 | 16 |
| balmora | 106 | 3 |
| berandas | 0 | 6 |
| buckmoth legion fort | 19 | 7 |
| caldera | 38 | 0 |
| caldera mining settlement | 9 | 6 |
| dagon fel | 22 | 4 |
| dissapla mine | 9 | 0 |
| dren plantation | 21 | 5 |
| ebonheart | 80 | 7 |
| elith-pal mine | 9 | 0 |
| erabenimsun camp | 20 | 0 |
| falasmaryon | 0 | 5 |
| falensarano | 0 | 5 |
| ghostgate | 31 | 0 |
| gnaar mok | 19 | 1 |
| gnisis | 62 | 3 |
| gro-bagrat plantation | 4 | 2 |
| halit mine | 11 | 1 |
| hla oad | 17 | 2 |
| hlormaren | 0 | 34 |
| holamayan | 9 | 0 |
| indoranyon | 0 | 7 |
| khuul | 14 | 0 |
| kogoruhn | 0 | 6 |
| maar gan | 31 | 0 |
| marandus | 0 | 20 |
| molag mar | 43 | 8 |
| moonmoth legion fort | 15 | 1 |
| odai plateau | 0 | 9 |
| omani manor | 6 | 0 |
| panud egg mine | 2 | 1 |
| pelagiad | 31 | 2 |
| rotheran | 0 | 21 |
| sadrith mora | 107 | 9 |
| shulk egg mine | 6 | 2 |
| sudanit mine | 11 | 0 |
| suran | 33 | 7 |
| tel aruhn | 24 | 7 |
| tel branora | 33 | 2 |
| tel fyr | 5 | 2 |
| tel mora | 29 | 0 |
| tel vos | 26 | 2 |
| telasero | 0 | 9 |
| ules manor | 5 | 6 |
| urshilaku camp | 17 | 0 |
| uvirith's grave | 0 | 7 |
| valenvaryon | 0 | 14 |
| vivec | 353 | 83 |
| vos | 18 | 2 |
| yanemus mine | 3 | 0 |
| yassu mine | 7 | 1 |
| zainab camp | 10 | 0 |

## Как разбирать

- **Ночлег.** Житель вне дежурства спит в своей кровати. Члены фракции без личной кровати могут занять свободную койку своей фракции с учётом ранга. Жители без дома и доступной койки ищут ближайший общественный зал. Если такого зала нет, сохраняют местное ночное занятие. Сарети, Веним, Ллетри и Дралор имеют четыре явно назначенные двуспальные кровати с отдельной половиной для каждого супруга. Андрело и Сарен пока не разрешены; прочее совместное проживание и сдаваемые места требуют отдельного разбора.
- **Двери и услуги.** Неоднозначный вход остаётся под исходными правилами. Для непроверенного прилавка или зала сначала определить публичное место для посетителя.
- **Квестовые жители.** Упоминание в квесте, исходный скрипт или AI не запрещают ночлег. Днём остаётся исходный AI. Ночью выбирается личная кровать, фракционная койка или общественный зал. Активное перемещение, бой и явно описанная сцена имеют приоритет. В закрытых зонах и заключении сохраняется исходное управление.
- **Строящиеся поместья и древние крепости.** Жильцов, пленников и противников разбираем отдельно. Запись территории в каталоге не включает там гражданские обходы автоматически.
- **Граница.** Четыре крупных племенных лагеря включены. Мелкие кочевые стоянки, случайные путники и пустые/заброшенные шахты не считаются городами. Wolverine Hall входит в Sadrith Mora, Fort Darius в Gnisis, Fort Pelagiad в Pelagiad, Hawkmoth в Ebonheart.

## Seyda Neen

Вступительная сцена управляет chargen boat guard 1 [0x02a330] и chargen dock guard [0x02a334]. Сохранены её исходные пакеты. Два служащих канцелярии могут уходить в общий зал Аррилла после оформления. Склад: для Адрарии Вандации [0x062391] маршрут с возвращением через запертый служебный вход не подтверждён. [Расписание Сейда Нин](NPC_AI.md#seyda-neen-daily-routines).

## abaelun mine

### Не подтверждено общественное здание для ночлега

- abaelun mine · сохраняется местное ночное занятие

### Нет подтверждённого маршрута в общественный зал

- alvor andas [0x044d72] · abaelun mine
- davas aralas [0x044d71] · abaelun mine
- mervis [0x0362d2] · abaelun mine
- rernel arano [0x044d73] · abaelun mine

### Ночлег без однозначной личной кровати

- alvor andas [0x044d72] · abaelun mine
- davas aralas [0x044d71] · abaelun mine
- mervis [0x0362d2] · abaelun mine
- rernel arano [0x044d73] · abaelun mine

## abebaal egg mine

### Рабство, освобождение или заключение

- ahnarra [0x00c627] · abebaal egg mine · abebaalslaves · AbebaalAttack · eleedalScript
- dan_ru [0x00c62a] · abebaal egg mine · abebaalslaves · исходный пакет движения · AbebaalAttack · eleedalScript
- dro'zah [0x00c626] · abebaal egg mine · abebaalslaves · AbebaalAttack · eleedalScript
- eleedal_lei [0x00c629] · abebaal egg mine · eleedalscript · AbebaalAttack
- j'dato [0x00c625] · abebaal egg mine · abebaalslaves · AbebaalAttack · eleedalScript
- seen-rei [0x00c628] · abebaal egg mine · abebaalslaves · исходный пакет движения · AbebaalAttack · eleedalScript

## ahallaraddon egg mine

### Не подтверждено общественное здание для ночлега

- ahallaraddon egg mine · сохраняется местное ночное занятие

### Нет подтверждённого маршрута в общественный зал

- miner_01 [0x041af6] · ahallaraddon egg mine
- miner_02 [0x041af5] · ahallaraddon egg mine

### Ночлег без однозначной личной кровати

- miner_01 [0x041af6] · ahallaraddon egg mine
- miner_02 [0x041af5] · ahallaraddon egg mine

## ahemmusa camp

### Исходный дневной AI, обычный ночлег

- sinnammu mirpal [0x01ffdb] · ahemmusa camp, wise woman's yurt · mirpalfollow

### Не подтверждено общественное здание для ночлега

- ahemmusa camp · сохраняется местное ночное занятие

### Нет подтверждённого маршрута в общественный зал

- kammu [0x01fb63] · @exterior:11,16
- sen [0x01fb62] · @exterior:11,16
- urshamusa rapli [0x0468af] · @exterior:11,16
- zallit [0x01fb61] · @exterior:11,16

### Ночлег без однозначной личной кровати

- addammus [0x01ff50] · ahemmusa camp, addammus's yurt
- assamma-idan [0x02002e] · ahemmusa camp, assamma-idan's yurt
- dutadalk [0x02008d] · ahemmusa camp, dutadalk's yurt
- kammu [0x01fb63] · @exterior:11,16
- kausi [0x0200ba] · ahemmusa camp, kausi's yurt
- lanabi [0x02000a] · ahemmusa camp, lanabi's yurt
- mabarrabael [0x01ffa0] · ahemmusa camp, mamaea's yurt
- mamaea [0x01ff9f] · ahemmusa camp, mamaea's yurt
- mausur [0x01ff7c] · ahemmusa camp, nummu's yurt
- nummu [0x01ff7b] · ahemmusa camp, nummu's yurt
- sen [0x01fb62] · @exterior:11,16
- sinnammu mirpal [0x01ffdb] · ahemmusa camp, wise woman's yurt
- ulabael [0x01ff51] · ahemmusa camp, addammus's yurt
- urshamusa rapli [0x0468af] · @exterior:11,16
- yenammu [0x02008e] · ahemmusa camp, dutadalk's yurt
- zallit [0x01fb61] · @exterior:11,16

### Общее или неоднозначное жильё

- ahemmusa camp, addammus's yurt · addammus, ulabael
- ahemmusa camp, dutadalk's yurt · dutadalk, yenammu
- ahemmusa camp, mamaea's yurt · mabarrabael, mamaea
- ahemmusa camp, nummu's yurt · mausur, nummu
- ahemmusa camp, wise woman's yurt · sinnammu mirpal

### Полог юрты — исходный доступ до разбора

- ahemmusa camp, ashkhan's yurt · sinnammu mirpal
- ahemmusa camp, assamma-idan's yurt · assamma-idan
- ahemmusa camp, kausi's yurt · kausi
- ahemmusa camp, lanabi's yurt · lanabi

## ald velothi

### Доступна только исходная точка

- anes hlaren [0x0464b7] · street
- garyn girith [0x0464b9] · street

### Исходный дневной AI, обычный ночлег

- anes hlaren [0x0464b7] · @exterior:-11,15 · avslavehunter
- galyn arvel [0x0464ba] · @exterior:-11,15 · nolore
- garyn girith [0x0464b9] · @exterior:-11,15 · avslavehunter
- sadal doren [0x0464b8] · @exterior:-11,15 · avslavehunter
- vireveri darethran [0x0464b4] · @exterior:-11,15 · sleeperscript

### Не подтверждено общественное здание для ночлега

- ald velothi · сохраняется местное ночное занятие

### Нет подтверждённого маршрута в общественный зал

- anes hlaren [0x0464b7] · @exterior:-11,15
- galyn arvel [0x0464ba] · @exterior:-11,15
- garyn girith [0x0464b9] · @exterior:-11,15
- lauravenya [0x067d14] · ald velothi, outpost
- orero omothan [0x0464b2] · @exterior:-11,15
- sadal doren [0x0464b8] · @exterior:-11,15
- theldyn virith [0x067d11] · ald velothi, outpost
- trivura arenim [0x067d12] · ald velothi, outpost

### Ночлег без однозначной личной кровати

- anes hlaren [0x0464b7] · @exterior:-11,15
- galyn arvel [0x0464ba] · @exterior:-11,15
- garyn girith [0x0464b9] · @exterior:-11,15
- lauravenya [0x067d14] · ald velothi, outpost
- orero omothan [0x0464b2] · @exterior:-11,15
- sadal doren [0x0464b8] · @exterior:-11,15
- sedam omalen [0x067d13] · ald velothi, outpost
- serila arvel [0x0464c1] · ald velothi, ienas arvel's shack
- theldyn virith [0x067d11] · ald velothi, outpost
- trivura arenim [0x067d12] · ald velothi, outpost

### Частный вход требует проверки

- ald velothi, ienas arvel's shack · serila arvel

## ald-ruhn

### Враждебное поведение

- arsyn salas [0x044c2d] · ald-ruhn, sarethi manor · INFO 20542384186359985 · INFO 26083136888685713 · Startup
- dreamer_talker02 [0x048b76] · ald-ruhn, gindrala hleran's house · dreamer_talkerenable · Startup
- gragus lleran [0x044c2e] · ald-ruhn, sarethi manor · INFO 20542384186359985 · INFO 26083136888685713 · Startup

### Дом без безопасного маршрута

- aryni orethi · ald-ruhn, aryni orethi's house

### Исходный дневной AI, обычный ночлег

- anarenen [0x00200f] · ald-ruhn, guild of mages
- ano vando [0x06b797] · @exterior:-2,6 · anoscript
- aryni orethi [0x0072a1] · @exterior:-2,6 · strongholdwives
- athyn sarethi [0x0076e3] · ald-ruhn, sarethi manor · athynsarethiscript
- bevadar bels [0x03d053] · ald-ruhn, venim manor private quarters · venimguardscript
- boderi farano [0x013427] · ald-ruhn, ald skar inn · pub_aldruhn_skar
- bolvyn venim [0x03d056] · ald-ruhn, venim manor private quarters · bolvynscript
- codus callonus [0x00368d] · ald-ruhn, codus callonus: bookseller · codusscript
- deval beleth [0x0204fe] · ald-ruhn, tuveso beleth: smith · devalfollow
- domesea sarethi [0x0076e4] · ald-ruhn, sarethi manor · regularsarethiguard
- dravasa andrethi [0x00299a] · ald-ruhn, dravasa andrethi's house · sleeperscript
- drinar varyon [0x002a57] · ald-ruhn, drinar varyon's house · nolore
- edwinna elbert [0x0149db] · ald-ruhn, guild of mages · edwinnascript
- erranil [0x00200e] · ald-ruhn, guild of mages
- fathusa girethi [0x013429] · ald-ruhn, ald skar inn · strongholdwives
- heem_la [0x002010] · ald-ruhn, guild of mages
- idros givyn [0x03d054] · ald-ruhn, venim manor private quarters · venimguardscript
- malsa ules [0x03cfc8] · ald-ruhn, venim manor right wing · venimguardscript
- manis virmaulese [0x04322e] · ald-ruhn, guild of mages · manisvirmscript
- movis darys [0x0071ec] · ald-ruhn, guild of mages · nolore
- nathyne uvelas [0x03d055] · ald-ruhn, venim manor private quarters · venimguardscript
- neminda [0x01358d] · ald-ruhn, redoran council entrance · nemindascript
- nidryne redas [0x03d052] · ald-ruhn, venim manor private quarters · venimguardscript
- novor gorvas [0x03cf19] · ald-ruhn, venim manor guard quarters · venimguardscript
- orrent geontene [0x002011] · ald-ruhn, guild of mages
- redoran guard sarethi3 [0x01a9a6] · ald-ruhn, sarethi manor · regularsarethiguard
- redoran guard sarethi4 [0x01a9a7] · ald-ruhn, sarethi manor · regularsarethiguard
- sanvyn llethri [0x062eae] · ald-ruhn, llethri manor bedrooms · sanvynscript
- tanar llervi [0x002012] · ald-ruhn, guild of mages
- tereri irethi [0x03cf1a] · ald-ruhn, venim manor guard quarters · venimguardscript
- tidras deltis [0x03cfc6] · ald-ruhn, venim manor right wing · venimguardscript
- tongue_toad [0x062390] · ald-ruhn, the rat in the pot
- tremona maren [0x0071ed] · ald-ruhn, guild of mages
- vala catraso [0x0071a9] · ald-ruhn, guild of mages
- varvur sarethi [0x03cfc7] · ald-ruhn, venim manor right wing · varvursarethiscript
- velsa orethi [0x03cf8f] · ald-ruhn, venim manor entrance · venimguardscript
- vevul alver [0x03cf90] · ald-ruhn, venim manor entrance · venimguardscript

### Лавка с жильцами или другими пользователями входа

- ald-ruhn, llether vari: enchanter · lledsa vari
- ald-ruhn, tuveso beleth: smith · deval beleth

### Не определён единственный торговец лавки

- ald-ruhn, dandera selaro: smith

### Нет подтверждённого маршрута в общественный зал

- bevadar bels [0x03d053] · ald-ruhn, venim manor private quarters
- deval beleth [0x0204fe] · ald-ruhn, tuveso beleth: smith
- favilea sathendas [0x013b02] · ald-ruhn, ramoran private quarters
- idros givyn [0x03d054] · ald-ruhn, venim manor private quarters
- llavane hlas [0x04b319] · ald-ruhn, arobar manor bedrooms
- malsa ules [0x03cfc8] · ald-ruhn, venim manor right wing
- mondros balur [0x0204c9] · ald-ruhn, morvayn quarters
- nalvyna sarinith [0x013b05] · ald-ruhn, ramoran private quarters
- nathyne uvelas [0x03d055] · ald-ruhn, venim manor private quarters
- nidryne redas [0x03d052] · ald-ruhn, venim manor private quarters
- nilos talds [0x0204ca] · ald-ruhn, morvayn quarters
- novor gorvas [0x03cf19] · ald-ruhn, venim manor guard quarters
- raryn daren [0x013b04] · ald-ruhn, ramoran private quarters
- sanvyn llethri [0x062eae] · ald-ruhn, llethri manor bedrooms
- tens nolar [0x0139a3] · ald-ruhn, llethri private quarters
- tereri irethi [0x03cf1a] · ald-ruhn, venim manor guard quarters
- tidras deltis [0x03cfc6] · ald-ruhn, venim manor right wing
- ureval dralayn [0x0139a2] · ald-ruhn, llethri private quarters
- varvur sarethi [0x03cfc7] · ald-ruhn, venim manor right wing
- vendrela aravel [0x03d050] · ald-ruhn, venim manor private quarters
- veresa salvani [0x03d051] · ald-ruhn, venim manor private quarters
- vonden mano [0x0204e1] · ald-ruhn, practice room

### Ночлег без однозначной личной кровати

- aengoth [0x0024e2] · ald-ruhn, the rat in the pot
- allding [0x0024e3] · ald-ruhn, the rat in the pot
- anarenen [0x00200f] · ald-ruhn, guild of mages
- ano vando [0x06b797] · @exterior:-2,6
- baradras [0x002410] · ald-ruhn, guild of fighters
- bevadar bels [0x03d053] · ald-ruhn, venim manor private quarters
- boderi farano [0x013427] · ald-ruhn, ald skar inn
- bolyn elval [0x0136f9] · ald-ruhn, arobar guard quarters
- bralas mels [0x009fa5] · ald-ruhn, council club
- dandera selaro [0x007069] · @exterior:-2,6
- danoso andrano [0x03f706] · ald-ruhn, temple
- dather manel [0x009fa4] · ald-ruhn, council club
- deval beleth [0x0204fe] · ald-ruhn, tuveso beleth: smith
- dinara othrelas [0x0135e7] · ald-ruhn, llethri manor entrance
- dro'tasarr [0x009ee7] · ald-ruhn, the rat in the pot
- dular gro-buzga [0x009ee6] · ald-ruhn, the rat in the pot
- edwinna elbert [0x0149db] · ald-ruhn, guild of mages
- eindel [0x0135f3] · ald-ruhn, llethri manor entrance
- ergnir [0x002404] · ald-ruhn, guild of fighters
- estoril [0x0029df] · ald-ruhn, the rat in the pot
- ethes evos [0x01363f] · ald-ruhn, arobar manor entrance
- fathusa girethi [0x013429] · ald-ruhn, ald skar inn
- favilea sathendas [0x013b02] · ald-ruhn, ramoran private quarters
- folvys andalor [0x03f707] · ald-ruhn, temple
- galtis guvron [0x0024e5] · ald-ruhn, the rat in the pot
- garvs ramarys [0x0076b0] · ald-ruhn, ramoran manor
- gildan [0x002963] · ald-ruhn, gildan's house
- gindrala hleran [0x009cbe] · @exterior:-2,6
- goren andarys [0x04c0e6] · ald-ruhn, morag tong guildhall
- hassour zainsubani [0x047ffd] · ald-ruhn, ald skar inn
- hlaren ramoran [0x013b03] · ald-ruhn, ramoran private quarters
- hoki [0x04c0e7] · ald-ruhn, morag tong guildhall
- idros givyn [0x03d054] · ald-ruhn, venim manor private quarters
- irver fevur [0x03cf91] · ald-ruhn, venim manor entrance
- lassour zenammu [0x04c0e8] · ald-ruhn, morag tong guildhall
- lirielle stoine [0x0024e1] · ald-ruhn, the rat in the pot
- llanel brenos [0x0135f0] · ald-ruhn, llethri manor entrance
- llavane hlas [0x04b319] · ald-ruhn, arobar manor bedrooms
- lloros sarano [0x03f709] · ald-ruhn, temple
- malsa ules [0x03cfc8] · ald-ruhn, venim manor right wing
- manis virmaulese [0x04322e] · ald-ruhn, guild of mages
- merthierry laelippe [0x009dc6] · ald-ruhn, ald skar inn
- methal seran [0x03f708] · ald-ruhn, temple
- mivanu andrelo [0x020436] · ald-ruhn, goras andrelo's house
- mivanu retheran [0x05e177] · ald-ruhn, redoran council hall
- mondros balur [0x0204c9] · ald-ruhn, morvayn quarters
- movis darys [0x0071ec] · ald-ruhn, guild of mages
- nalvyna sarinith [0x013b05] · ald-ruhn, ramoran private quarters
- narile sadoro [0x009ee5] · ald-ruhn, the rat in the pot
- nathyne uvelas [0x03d055] · ald-ruhn, venim manor private quarters
- neminda [0x01358d] · ald-ruhn, redoran council entrance
- nidryne redas [0x03d052] · ald-ruhn, venim manor private quarters
- nilos talds [0x0204ca] · ald-ruhn, morvayn quarters
- novor gorvas [0x03cf19] · ald-ruhn, venim manor guard quarters
- orrent geontene [0x002011] · ald-ruhn, guild of mages
- persius mercius [0x002411] · ald-ruhn, guild of fighters
- ralam vilas [0x03cf8e] · ald-ruhn, venim manor entrance
- raryn daren [0x013b04] · ald-ruhn, ramoran private quarters
- sadryn volos [0x013428] · ald-ruhn, ald skar inn
- salyni nelvayn [0x04c0e9] · ald-ruhn, morag tong guildhall
- sanvyn llethri [0x062eae] · ald-ruhn, llethri manor bedrooms
- shashev [0x0754c8] · ald-ruhn, ald skar inn
- skeetul [0x01342a] · ald-ruhn, ald skar inn
- tee_lan [0x009ee8] · ald-ruhn, the rat in the pot
- tens nolar [0x0139a3] · ald-ruhn, llethri private quarters
- tereri irethi [0x03cf1a] · ald-ruhn, venim manor guard quarters
- thadar ertis [0x009ee4] · ald-ruhn, the rat in the pot
- thengil [0x01352a] · ald-ruhn, council club
- tidras deltis [0x03cfc6] · ald-ruhn, venim manor right wing
- tongue_toad [0x062390] · ald-ruhn, the rat in the pot
- tralan [0x00240f] · ald-ruhn, guild of fighters
- tremona maren [0x0071ed] · ald-ruhn, guild of mages
- tuls valen [0x03f70a] · ald-ruhn, temple
- tuundir [0x009dc5] · ald-ruhn, ald skar inn
- ureso drath [0x03f705] · ald-ruhn, temple
- ureval dralayn [0x0139a2] · ald-ruhn, llethri private quarters
- vala catraso [0x0071a9] · ald-ruhn, guild of mages
- varvur sarethi [0x03cfc7] · ald-ruhn, venim manor right wing
- velsa orethi [0x03cf8f] · ald-ruhn, venim manor entrance
- vendrela aravel [0x03d050] · ald-ruhn, venim manor private quarters
- veresa salvani [0x03d051] · ald-ruhn, venim manor private quarters
- vevul alver [0x03cf90] · ald-ruhn, venim manor entrance
- vindyne belvani [0x01380a] · ald-ruhn, arobar private quarters
- volene llervu [0x0033fc] · ald-ruhn, council club
- vonden mano [0x0204e1] · ald-ruhn, practice room
- yak gro-skandar [0x03fe4a] · ald-ruhn, the rat in the pot

### Общее или неоднозначное жильё

- ald-ruhn, gindrala hleran's house · dreamer_talker02, gindrala hleran
- ald-ruhn, goras andrelo's house · goras andrelo, mivanu andrelo

### Прилавок требует разметки

- ald-ruhn, bevene releth: clothier
- ald-ruhn, bivale teneran: clothier
- ald-ruhn, cienne sintieve: alchemist
- ald-ruhn, codus callonus: bookseller
- ald-ruhn, daynes redothril: pawnbroker
- ald-ruhn, llether vari: enchanter
- ald-ruhn, malpenix blonia: trader
- ald-ruhn, tuveso beleth: smith

### Тело или изначально мёртвый NPC

- redoran guard sarethi1 [0x01a9a9] · ald-ruhn, sarethi manor · deadsarethiguard · Startup
- redoran guard sarethi2 [0x01a9aa] · ald-ruhn, sarethi manor · deadsarethiguard · Startup
- remas morvayn [0x041837] · morvayn manor

### Частный вход требует проверки

- ald-ruhn, aryni orethi's house · aryni orethi
- ald-ruhn, boldrisa andrano's house · boldrisa andrano
- ald-ruhn, galsa gindu's house · galsa gindu
- ald-ruhn, guls llervu's house · guls llervu
- ald-ruhn, pellecia aurrus's house · pellecia aurrus

## andasreth

### Особая, закрытая или боевая зона

- aloie indaram [0x017f2e] · @exterior:-9,5
- andril othran [0x01b377] · andasreth, lower level
- athesie andas [0x01b4b6] · andasreth, upper level
- beleru hledri [0x01b4bb] · andasreth, upper level
- brelar andas [0x01b4b5] · andasreth, upper level
- dareru omalas [0x01b37a] · andasreth, lower level
- dinor thilandas [0x01b37b] · andasreth, lower level
- folvalie omalor [0x01b4b7] · andasreth, upper level
- gilas llervu [0x01b4b8] · andasreth, upper level
- giryn nirith [0x017f2f] · @exterior:-9,5
- ildos rothren [0x01b378] · andasreth, lower level
- lleran andoril [0x01b4ba] · andasreth, upper level
- nalsie radas [0x01b379] · andasreth, lower level
- raynilie andromo [0x01b4b9] · andasreth, upper level
- sulis rendas [0x017f30] · @exterior:-9,5

### Тело или изначально мёртвый NPC

- redoran guard_andasreth [0x05f201] · andasreth, lower level
- redoran guard_andasreth [0x05f202] · andasreth, lower level
- redoran guard_andasreth [0x05f203] · andasreth, lower level
- redoran guard_andasreth [0x05f204] · andasreth, lower level

## arano plantation

### Исходный дневной AI, обычный ночлег

- daynasa telandas [0x02f46d] · @exterior:4,-7 · sleeperscript

### Не подтверждено общественное здание для ночлега

- arano plantation · сохраняется местное ночное занятие

### Нет подтверждённого маршрута в общественный зал

- daynasa telandas [0x02f46d] · @exterior:4,-7
- llerusa hlaalu [0x02f46e] · @exterior:4,-7

### Ночлег без однозначной личной кровати

- daynasa telandas [0x02f46d] · @exterior:4,-7
- llerusa hlaalu [0x02f46e] · @exterior:4,-7

## arvel plantation

### Доступна только исходная точка

- breyns randas [0x02f4af] · street
- rovone arvel [0x02d4e0] · street
- sedrane arvel [0x02d4df] · street

### Исходный дневной AI, обычный ночлег

- rovone arvel [0x02d4e0] · @exterior:2,-6 · rovonearvelscript

### Не подтверждено общественное здание для ночлега

- arvel plantation · сохраняется местное ночное занятие

### Несколько возможных домов

- ma'dara · arvel manor, slave shack, arvel manor, slavemaster's shack

### Нет подтверждённого маршрута в общественный зал

- breyns randas [0x02f4af] · @exterior:2,-6
- dredase arvel [0x02d592] · arvel manor
- relyn sarano [0x02f4ae] · @exterior:2,-6
- rovone arvel [0x02d4e0] · @exterior:2,-6
- sedrane arvel [0x02d4df] · @exterior:2,-6
- urene arvel [0x02d597] · arvel manor

### Ночлег без однозначной личной кровати

- breyns randas [0x02f4af] · @exterior:2,-6
- dredase arvel [0x02d592] · arvel manor
- relyn sarano [0x02f4ae] · @exterior:2,-6
- rovone arvel [0x02d4e0] · @exterior:2,-6
- sedrane arvel [0x02d4df] · @exterior:2,-6
- talare arvel [0x02d58e] · arvel manor
- urene arvel [0x02d597] · arvel manor

### Общее или неоднозначное жильё

- arvel manor, storage shack · владелец не указан

### Рабство, освобождение или заключение

- affri [0x02f4ab] · @exterior:2,-6 · slavescript
- j'kara [0x02f4aa] · @exterior:2,-6 · slavescript
- kal_ma [0x02f4ad] · @exterior:2,-6 · slavescript
- kasa [0x02f4ac] · @exterior:2,-6 · slavescript
- ma'dara [0x02f4a9] · @exterior:2,-6 · slavescript

## asha-ahhe egg mine

### Враждебное поведение

- gulena girith [0x073304] · asha-ahhe egg mine · исходный пакет движения
- haakon [0x073303] · asha-ahhe egg mine · исходный пакет движения
- minisun ulirbabi [0x043108] · @exterior:-9,15
- thelsa dral [0x0714a0] · asha-ahhe egg mine
- zalabelk saladnius [0x043109] · @exterior:-9,15

### Не подтверждено общественное здание для ночлега

- asha-ahhe egg mine · сохраняется местное ночное занятие

### Нет подтверждённого маршрута в общественный зал

- miner_02 [0x041a6d] · asha-ahhe egg mine
- miner_03 [0x041a6e] · asha-ahhe egg mine

### Ночлег без однозначной личной кровати

- miner_02 [0x041a6d] · asha-ahhe egg mine
- miner_03 [0x041a6e] · asha-ahhe egg mine

## bal isra

### Общее или неоднозначное жильё

- indarys manor, berendas' house · heniele milielle, uvele berendas
- indarys manor, raram's house · arvs raram

### Постройка Великого дома зависит от квеста

- arvs raram [0x0441d0] · indarys manor, raram's house · strongholdservices
- assimusa samsi [0x06e18b] · @exterior:-5,9 · INFO 2807467109238591 · INFO 30192316601831029850 · INFO 327662066245632418 · Startup
- banden indarys [0x06e192] · indarys manor · bandenindarysscript
- broder garil [0x044197] · @exterior:-5,9 · brodergarilscript
- bugdul gro-kharbush [0x06c7eb] · @exterior:-5,9 · strong_foreman
- gaden folvyn [0x044198] · @exterior:-5,9 · strongholdservices
- galvene othrobar [0x0441d7] · indarys manor · strongholdservices
- garila vedas [0x0441d3] · indarys manor · strongholdservices
- gilyne omoren [0x0441e4] · indarys manor, manor services · strongholdservices
- heniele milielle [0x06e193] · indarys manor, berendas' house · strongholdservices · INFO 2807467109238591 · INFO 30192316601831029850 · INFO 327662066245632418 · Startup
- ienas nadus [0x0441d6] · indarys manor · strongholdservices
- lliros tures [0x0441e5] · indarys manor, manor services · strongholdservices
- mavis nadram [0x0441d4] · indarys manor · strongholdservices
- treram milar [0x0441d5] · indarys manor · strongholdservices
- uvele berendas [0x0441e2] · indarys manor, berendas' house · strongholdservices
- viras guls [0x044196] · @exterior:-5,9 · virasgulsscript

## balmora

### Вход лавки сохраняет исходный доступ

- balmora, nalcarya of white haven: fine alchemist · 0x0080da
- balmora, the razor hole · 0x008030

### Дом без безопасного маршрута

- dralcea arethi · balmora, dralcea arethi's house

### Исходный дневной AI, обычный ночлег

- ajira [0x010822] · balmora, guild of mages · ajirascript
- alvis teri [0x0149dc] · balmora, eight plates · alvisteriscript
- bacola closcius [0x059c77] · balmora, south wall cornerclub · pub_balmora_south
- balyn omavel [0x00a289] · @exterior:-3,-2 · balynscript
- banor seran [0x010826] · balmora, council club · pub_balmora_council
- benunius agrudilius [0x00a4cd] · balmora, lucky lockup · pub_balmora_lucky
- caius cosades [0x01083f] · balmora, caius cosades' house · spymasterscript
- dulnea ralaal [0x01080f] · balmora, eight plates · pub_balmora_eight
- edd theman [0x0108c7] · balmora, fast eddie's house · fasteddiescript
- eydis fire-eye [0x01081a] · balmora, guild of fighters · eydisscript
- galbedir [0x010825] · balmora, guild of mages · galbedirscript
- itermerel [0x05c451] · balmora, eight plates · itermerelscript
- llandras belaal [0x04843b] · @exterior:-3,-2 · sleeperscript
- marasa aren [0x010828] · balmora, council club
- ondres nerano [0x010830] · balmora, nerano manor · ondresneranoscript
- ranis athrys [0x010824] · balmora, guild of mages · nolore
- rararyn radarys [0x00a28a] · @exterior:-3,-2 · sleeperscript
- sharn gra-muzgob [0x010821] · balmora, guild of mages · nolore
- sovor trandel [0x01082a] · balmora, council club
- vorar helas [0x03fecf] · balmora, vorar helas' house · attack_slave

### Нет подтверждённого маршрута в общественный зал

- uryne nirith [0x04be29] · balmora, hlaalo manor

### Ночлег без однозначной личной кровати

- ajira [0x010822] · balmora, guild of mages
- alvis teri [0x0149dc] · balmora, eight plates
- angahran [0x07642d] · balmora, morag tong guild
- arathor [0x059c7b] · balmora, south wall cornerclub
- aurnie vanne [0x010834] · balmora, hlaalu council manor
- balyn omavel [0x00a289] · @exterior:-3,-2
- banor seran [0x010826] · balmora, council club
- bolnor andrani [0x010837] · balmora, hlaalu council manor
- caius cosades [0x01083f] · balmora, caius cosades' house
- chirranirr [0x059c7a] · balmora, south wall cornerclub
- chuna [0x00a4cf] · balmora, lucky lockup
- culumaire [0x00a4d0] · balmora, lucky lockup
- danar dalomo [0x010832] · balmora, hlaalu council manor
- dondos driler [0x0596fb] · balmora, hlaalu council manor
- dralasa nithryon [0x00a544] · balmora, dralasa nithryon: pawnbroker
- dralval andrano [0x03b609] · balmora, temple
- dranas dradas [0x01080d] · @exterior:-3,-3
- dulnea ralaal [0x01080f] · balmora, eight plates
- estirdalin [0x010823] · balmora, guild of mages
- ethasi rilvayn [0x01083c] · balmora, morag tong guild
- eydis fire-eye [0x01081a] · balmora, guild of fighters
- falvel arenim [0x010835] · balmora, hlaalu council manor
- fasile charascel [0x01081c] · balmora, guild of fighters
- feldrelo sadri [0x03b608] · balmora, temple
- flaenia amiulusus [0x01081d] · balmora, guild of fighters
- galbedir [0x010825] · balmora, guild of mages
- gilyan sedas [0x01083b] · balmora, morag tong guild
- habasi [0x059c7e] · balmora, south wall cornerclub
- heddvild [0x00a293] · @exterior:-3,-2
- hickim [0x00a4ce] · balmora, lucky lockup
- hul [0x00a2aa] · @exterior:-3,-3
- ilen faveran [0x03f6fd] · balmora, temple
- imare [0x010838] · balmora, hlaalu council manor
- itermerel [0x05c451] · balmora, eight plates
- llandras belaal [0x04843b] · @exterior:-3,-2
- llarara omayn [0x03f6fe] · balmora, temple
- llathyno hlaalu [0x03f6ff] · balmora, temple
- madrale thirith [0x010829] · balmora, council club
- marasa aren [0x010828] · balmora, council club
- marayn dren [0x010820] · balmora, guild of mages
- meril hlaano [0x010811] · balmora, eight plates
- mervs uvayn [0x010836] · balmora, hlaalu council manor
- nachael [0x01083a] · balmora, morag tong guild
- nileno dorvayn [0x010831] · balmora, hlaalu council manor
- nine_toes [0x010844] · balmora, nine toes' house
- onlyhestandsthere [0x059c79] · balmora, south wall cornerclub
- phane rielle [0x059c7d] · balmora, south wall cornerclub
- ranis athrys [0x010824] · balmora, guild of mages
- rithleen [0x010841] · balmora, rithleen's house
- shannat pansamsi [0x010839] · balmora, morag tong guild
- shargam gro-shagdulg [0x00a292] · @exterior:-3,-2
- sharn gra-muzgob [0x010821] · balmora, guild of mages
- sottilde [0x059c7c] · balmora, south wall cornerclub
- sovor trandel [0x01082a] · balmora, council club
- stargel [0x00a2ab] · @exterior:-4,-2
- tappius esdrecus [0x059c78] · balmora, south wall cornerclub
- tedryn brenur [0x01080c] · @exterior:-3,-3
- telis salvani [0x03b60a] · balmora, temple
- thanelen velas [0x0596fa] · balmora, council club
- traven marvos [0x010810] · balmora, eight plates
- tyermaillin [0x010842] · balmora, tyermaillin's house
- uryne nirith [0x04be29] · balmora, hlaalo manor
- vadusa sathryon [0x010827] · balmora, council club
- wayn [0x01081b] · balmora, guild of fighters

### Общее или неоднозначное жильё

- balmora, balyn omarel's house · balyn omavel, balyn omavel-dead
- balmora, nine toes' house · nine_toes

### Тело или изначально мёртвый NPC

- balyn omavel-dead [0x05f5bb] · balmora, balyn omarel's house · balynscript · DaedraMephala · Startup
- methas hlaalu [0x046eb4] · balmora, morag tong guild
- ralen hlaalo [0x04be28] · balmora, hlaalo manor · ralenhlaaloscript

### Частный вход требует проверки

- balmora, astius hanotepelus' house · astius hanotepelus
- balmora, dralcea arethi's house · dralcea arethi
- balmora, dura gra-bol's house · dura gra-bol
- balmora, itan's house · itan
- balmora, karlirah's house · karlirah
- balmora, tsiya's house · tsiya
- balmora, vorar helas' house · vorar helas

## berandas

### Особая, закрытая или боевая зона

- ama nin_disguisemara [0x05f21e] · berandas, underground · nolore
- elitlaya assonirishpal [0x04310e] · @exterior:-10,9
- hansi saharnatturapli [0x04310f] · @exterior:-10,9
- hinummu siddurnanit [0x04310d] · @exterior:-10,9

### Тело или изначально мёртвый NPC

- dead de male_berandas [0x03d2f9] · berandas, underground · sound_flies
- warrior dead 01 [0x07241b] · berandas, underground · sound_flies

## buckmoth legion fort

### Враждебное поведение

- dreamer_talker03 [0x048b6e] · @exterior:-2,5 · dreamer_talkerenable · Startup

### Ночлег без однозначной личной кровати

- aldaril [0x05626c] · buckmoth legion fort, interior
- arnand liric [0x05626a] · buckmoth legion fort, interior
- attelivupis catius [0x056269] · buckmoth legion fort, interior
- cocistian quaspus [0x056266] · buckmoth legion fort, interior
- dulian [0x05626d] · buckmoth legion fort, interior
- hingor [0x05626e] · buckmoth legion fort, interior
- imsin the dreamer [0x056268] · buckmoth legion fort, interior
- olquar [0x056265] · buckmoth legion fort, interior
- raesa pullia [0x05626f] · buckmoth legion fort, interior
- segunivus mantedius [0x056264] · buckmoth legion fort, interior
- shardie [0x05df5b] · @exterior:-2,5
- syloria siruliulus [0x056267] · buckmoth legion fort, interior
- yambagorn gor-shulor [0x05626b] · buckmoth legion fort, interior

### Особая, закрытая или боевая зона

- eldil bradyn [0x056365] · buckmoth legion fort, prison · prisonerscript
- imperial guard [0x056367] · buckmoth legion fort, prison
- imperial guard [0x056368] · buckmoth legion fort, prison
- imperial guard captain [0x056369] · buckmoth legion fort, prison
- rulfim gra-ogdub [0x056364] · buckmoth legion fort, prison · prisonerscript
- thetrard phirrienele [0x056366] · buckmoth legion fort, prison

## caldera

### Дом без безопасного маршрута

- keel_raniur · caldera, keel-raniur's house
- nedhelas · caldera, nedhelas' house

### Исходный дневной AI, обычный ночлег

- cunius pelelius [0x02aec3] · caldera, governor's hall · corrudusscript
- duma gro-lag [0x0468e0] · caldera, ghorak manor · nolore
- elmussa damori [0x02a3bc] · caldera, elmussa damori's house · nolore
- odral helvi [0x02aec2] · caldera, governor's hall · odralhelviscript
- shenk [0x02a357] · caldera, shenk's shovel · pub_caldera_shenk

### Ночлег без однозначной личной кровати

- cunius pelelius [0x02aec3] · caldera, governor's hall
- duma gro-lag [0x0468e0] · caldera, ghorak manor
- eraamion [0x02aede] · caldera, guild of mages
- ernand thierry [0x02aedc] · caldera, guild of mages
- folms mirel [0x02aedf] · caldera, guild of mages
- foves arenim [0x02aec4] · caldera, governor's hall
- ghoragdush gro-kashug [0x02af49] · caldera, ghorak manor
- gulfim gra-borbul [0x02af4a] · caldera, ghorak manor
- iratian albarnian [0x02a358] · caldera, shenk's shovel
- llaros uvayn [0x02aec5] · caldera, governor's hall
- lorzub gro-bogla [0x02af48] · caldera, ghorak manor
- medila indaren [0x02aedd] · caldera, guild of mages
- odral helvi [0x02aec2] · caldera, governor's hall
- olumba gro-boglar [0x02aec6] · caldera, governor's hall
- ri'shajirr [0x02a359] · caldera, shenk's shovel
- shenk [0x02a357] · caldera, shenk's shovel
- surane leoriane [0x02a3c2] · caldera, surane leoriane's house
- urul gro-ghorak [0x02af47] · caldera, ghorak manor

### Частный вход требует проверки

- caldera, keel-raniur's house · keel_raniur
- caldera, nedhelas' house · nedhelas

## caldera mining settlement

### Доступна только исходная точка

- ahanabi assullinbanud [0x03f34d] · caldera mine
- dun-ilu assurnumausur [0x03f34f] · caldera mine

### Не подтверждено общественное здание для ночлега

- caldera mining settlement · сохраняется местное ночное занятие

### Нет подтверждённого маршрута в общественный зал

- ahanabi assullinbanud [0x03f34d] · caldera mine
- dun-ilu assurnumausur [0x03f34f] · caldera mine
- elnyea norvayn [0x02b21c] · caldera, mining company office
- meanen [0x02b21d] · caldera, mining company office
- ohibaal assintashiran [0x03f34e] · caldera mine

### Ночлег без однозначной личной кровати

- ahanabi assullinbanud [0x03f34d] · caldera mine
- dun-ilu assurnumausur [0x03f34f] · caldera mine
- elnyea norvayn [0x02b21c] · caldera, mining company office
- meanen [0x02b21d] · caldera, mining company office
- ohibaal assintashiran [0x03f34e] · caldera mine
- stlennius vibato [0x02b21b] · caldera, mining company office

### Рабство, освобождение или заключение

- dahleena [0x02a444] · caldera, slave shack two · slavescript
- gilm [0x03f353] · caldera mine · slavescript
- inorra [0x03f352] · caldera mine · slavescript
- khazura [0x03f351] · caldera mine · slavescript
- kiseena [0x02a42d] · caldera, slave shack one · slavescript
- neesha [0x03f350] · caldera mine · slavescript

### Частный вход требует проверки

- caldera, mining bunkhouse · stlennius vibato

## dagon fel

### Дом без безопасного маршрута

- itar the gentle · dagon fel, itar the gentle's house
- mette · dagon fel, mette's house

### Ночлег без однозначной личной кровати

- fryfnhild [0x040030] · dagon fel, the end of the world
- hjoldir [0x040022] · @exterior:7,22
- hjotra the peacock [0x034249] · dagon fel, end of the world renter rooms
- hreirek the lean [0x040033] · dagon fel, end of the world renter rooms
- khargol gro-boguk [0x075c40] · dagon fel, vacant tower
- sarnir the clerk [0x04002f] · dagon fel, the end of the world
- sold fine-hair [0x040031] · dagon fel, the end of the world
- vongvild [0x040032] · dagon fel, the end of the world

### Особая, закрытая или боевая зона

- gilse darethi [0x0342af] · dagon fel, sorkvild's tower
- hlora long-leg [0x0342ad] · dagon fel, sorkvild's tower
- minedhel [0x0342ae] · dagon fel, sorkvild's tower
- sorkvild the raven [0x0342ac] · dagon fel, sorkvild's tower · nolore

### Частный вход требует проверки

- dagon fel, greidil half-troll's house · greidil half-troll
- dagon fel, itar the gentle's house · itar the gentle
- dagon fel, mette's house · mette
- dagon fel, onmi hard-mouth's house · onmi hard-mouth

## dissapla mine

### Доступна только исходная точка

- rervam farethi [0x041a52] · dissapla mine
- teres arothan [0x041a4c] · dissapla mine

### Исходный дневной AI, обычный ночлег

- novor drethan [0x041a50] · dissapla mine
- teres arothan [0x041a4c] · dissapla mine · teresarothanscript

### Не подтверждено общественное здание для ночлега

- dissapla mine · сохраняется местное ночное занятие

### Нет подтверждённого маршрута в общественный зал

- dalami hlaalu [0x041a4e] · dissapla mine
- novor drethan [0x041a50] · dissapla mine
- ralmyn othren [0x041a4f] · dissapla mine
- rervam farethi [0x041a52] · dissapla mine
- riraynea reladren [0x041a4d] · dissapla mine
- tarar doran [0x041a53] · dissapla mine
- teres arothan [0x041a4c] · dissapla mine
- traynili senim [0x041a51] · dissapla mine

### Ночлег без однозначной личной кровати

- dalami hlaalu [0x041a4e] · dissapla mine
- novor drethan [0x041a50] · dissapla mine
- ralmyn othren [0x041a4f] · dissapla mine
- rervam farethi [0x041a52] · dissapla mine
- riraynea reladren [0x041a4d] · dissapla mine
- tarar doran [0x041a53] · dissapla mine
- teres arothan [0x041a4c] · dissapla mine
- traynili senim [0x041a51] · dissapla mine

## dren plantation

### Враждебное поведение

- navil ienith [0x041b96] · dren plantation, dren's villa · bill_mt_writnavil · исходный пакет движения

### Доступна только исходная точка

- aebondeius jucanis [0x02bb66] · street
- gathal llethri [0x02bc93] · dren plantation, guardhouse
- mavus ules [0x02bba3] · street
- ushamph gro-shamub [0x02bce1] · dren plantation, shipping house
- vaval orethi [0x02bb80] · street

### Исходный дневной AI, обычный ночлег

- aebondeius jucanis [0x02bb66] · @exterior:2,-7 · drenslaveowners
- frinnius posuceius [0x02bb67] · @exterior:2,-7 · drenslaveowners
- hrargal the crow [0x02bb68] · @exterior:2,-7 · drenslaveowners
- manos othreleth [0x02bb69] · @exterior:2,-7 · drenslaveowners
- mavus ules [0x02bba3] · @exterior:2,-7 · drenslaveowners
- vaval orethi [0x02bb80] · @exterior:2,-7

### Не подтверждено общественное здание для ночлега

- dren plantation · сохраняется местное ночное занятие

### Нет подтверждённого маршрута в общественный зал

- aebondeius jucanis [0x02bb66] · @exterior:2,-7
- arver rethul [0x02bb65] · @exterior:2,-7
- frinnius posuceius [0x02bb67] · @exterior:2,-7
- galos farethi [0x02bd73] · dren plantation, dren's villa
- guldrise dralor [0x02bc1c] · dren plantation, verethi and dralor
- hrargal the crow [0x02bb68] · @exterior:2,-7
- manos othreleth [0x02bb69] · @exterior:2,-7
- mavus ules [0x02bba3] · @exterior:2,-7
- vaval orethi [0x02bb80] · @exterior:2,-7

### Ночлег без однозначной личной кровати

- aebondeius jucanis [0x02bb66] · @exterior:2,-7
- arver rethul [0x02bb65] · @exterior:2,-7
- avus belvilo [0x02bbe4] · dren plantation, storage shack
- frinnius posuceius [0x02bb67] · @exterior:2,-7
- galos farethi [0x02bd73] · dren plantation, dren's villa
- gathal llethri [0x02bc93] · dren plantation, guardhouse
- guldrise dralor [0x02bc1c] · dren plantation, verethi and dralor
- hrargal the crow [0x02bb68] · @exterior:2,-7
- ivrosa verethi [0x02bc1d] · dren plantation, verethi and dralor
- llaro llethri [0x02bc4e] · dren plantation, tower shack
- manos othreleth [0x02bb69] · @exterior:2,-7
- mash gro-burol [0x02bcdf] · dren plantation, shipping house
- mavus ules [0x02bba3] · @exterior:2,-7
- suvryn doves [0x02bbd3] · dren plantation, doves' shack
- ushamph gro-shamub [0x02bce1] · dren plantation, shipping house
- vaval orethi [0x02bb80] · @exterior:2,-7
- virene mene [0x02bc83] · dren plantation, guardhouse

### Общее или неоднозначное жильё

- dren plantation, doves' shack · arabhi, suvryn doves
- dren plantation, guardhouse · gathal llethri, virene mene
- dren plantation, shipping house · mash gro-burol, ushamph gro-shamub
- dren plantation, storage shack · avus belvilo
- dren plantation, tower shack · llaro llethri

### Рабство, освобождение или заключение

- ahzini [0x02bb64] · @exterior:2,-7 · slavescript
- arabhi [0x02bbd4] · dren plantation, doves' shack · slavescript
- hides_his_foot [0x02bb62] · @exterior:2,-7 · hidesfootscript
- neetinei [0x02bb63] · @exterior:2,-7 · slavescript

## ebonheart

### Исходный дневной AI, обычный ночлег

- agning [0x0241cc] · ebonheart, six fishes · pub_ebon_six
- frald the white [0x06aa6d] · ebonheart, hawkmoth legion garrison · fraldscript
- im_kilaya [0x0241d0] · ebonheart, argonian mission · nolore
- iulus truptor [0x04397c] · ebonheart, imperial chapels · waitoneday
- kaye [0x04397b] · ebonheart, imperial chapels · waitoneday
- synnolian tunifus [0x043977] · ebonheart, imperial chapels · waitoneday
- varus vatinius [0x0240c7] · ebonheart, grand council chambers · varusvantiniusscript
- vedam dren [0x0240c5] · ebonheart, grand council chambers · vedamdrenscript

### Нет подтверждённого маршрута в общественный зал

- birard adrognese [0x024168] · ebonheart, imperial guard garrison
- cavortius albuttian [0x024161] · ebonheart, imperial guard garrison
- duke's guard_tomb [0x06aa6f] · ebonheart, imperial commission
- duke's guard_tomb2 [0x06aa70] · ebonheart, imperial commission
- ekkhi [0x024165] · ebonheart, imperial guard garrison
- frostien ephine [0x024169] · ebonheart, imperial guard garrison
- jelin [0x024167] · ebonheart, imperial guard garrison
- sader [0x024166] · ebonheart, imperial guard garrison
- tuvene arethan [0x06aa6e] · ebonheart, imperial commission
- viccia claevius [0x024164] · ebonheart, imperial guard garrison

### Ночлег без однозначной личной кровати

- agning [0x0241cc] · ebonheart, six fishes
- an_deesei [0x0241d4] · ebonheart, argonian mission
- aumsi [0x0241a8] · ebonheart, hawkmoth legion garrison
- bedraflod [0x0241dc] · ebonheart, skyrim mission
- birard adrognese [0x024168] · ebonheart, imperial guard garrison
- bolrin [0x0241b8] · ebonheart, east empire company hall
- briring [0x0241de] · ebonheart, skyrim mission
- canctunian ponius [0x0241b5] · ebonheart, east empire company hall
- cavortius albuttian [0x024161] · ebonheart, imperial guard garrison
- chanil_lee [0x0241cd] · ebonheart, six fishes
- duke's guard_tomb [0x06aa6f] · ebonheart, imperial commission
- duke's guard_tomb2 [0x06aa70] · ebonheart, imperial commission
- eiruki hearth-healer [0x0241dd] · ebonheart, skyrim mission
- ekkhi [0x024165] · ebonheart, imperial guard garrison
- ervona barys [0x0241ad] · ebonheart, hawkmoth legion garrison
- fainertil [0x02406e] · @exterior:2,-13
- fanildil [0x0241a7] · ebonheart, hawkmoth legion garrison
- fiiriel [0x0241bb] · ebonheart, east empire north warehouse
- frald the white [0x06aa6d] · ebonheart, hawkmoth legion garrison
- frik [0x04397a] · ebonheart, imperial chapels
- frostien ephine [0x024169] · ebonheart, imperial guard garrison
- gaeldol [0x02406f] · @exterior:2,-13
- galas drenim [0x0240c0] · ebonheart, grand council chambers
- geel_lah [0x0241d3] · ebonheart, argonian mission
- glallian maraennius [0x024163] · ebonheart, imperial guard garrison
- haening [0x0241ba] · ebonheart, east empire north warehouse
- heidmir [0x0241d6] · ebonheart, skyrim mission
- ian [0x02406d] · @exterior:2,-13
- im_kilaya [0x0241d0] · ebonheart, argonian mission
- ingokning [0x0241db] · ebonheart, skyrim mission
- iulus truptor [0x04397c] · ebonheart, imperial chapels
- j'zhirr [0x0241b6] · ebonheart, east empire company hall
- jelin [0x024167] · ebonheart, imperial guard garrison
- joslin [0x07642f] · ebonheart, six fishes
- kaye [0x04397b] · ebonheart, imperial chapels
- lalatia varian [0x043976] · ebonheart, imperial chapels
- landorume [0x0241ab] · ebonheart, hawkmoth legion garrison
- lassinia mussillius [0x074e54] · ebonheart, six fishes
- llaalam dredil [0x0240c6] · ebonheart, grand council chambers
- llerar mandas [0x0240bf] · ebonheart, grand council chambers
- llivas othravel [0x0240c2] · ebonheart, grand council chambers
- maline masolaude [0x05ef4d] · @exterior:1,-13
- matus mido [0x074e3c] · ebonheart, grand council chambers tower
- nebia amphia [0x0241ac] · ebonheart, hawkmoth legion garrison
- nedhelorn [0x0241aa] · ebonheart, hawkmoth legion garrison
- okan_shei [0x0241b7] · ebonheart, east empire company hall
- olfin gro-logrob [0x02406c] · @exterior:2,-13
- pilus amatius [0x05ef4c] · @exterior:1,-13
- relen hlaalu [0x0240c1] · ebonheart, grand council chambers
- ruccia conician [0x0240c3] · ebonheart, grand council chambers
- rufinus alleius [0x06aa71] · ebonheart, imperial commission
- sader [0x024166] · ebonheart, imperial guard garrison
- sarmosia vant [0x043978] · ebonheart, imperial chapels
- sauleius cullian [0x043979] · ebonheart, imperial chapels
- shazgob gra-luzgan [0x0241b9] · ebonheart, east empire company hall
- siltalaure [0x0241bc] · ebonheart, east empire south warehouse
- sirollus saccus [0x0241a1] · ebonheart, hawkmoth legion garrison
- synnolian tunifus [0x043977] · ebonheart, imperial chapels
- thoromlallor [0x0241bd] · ebonheart, east empire south warehouse
- tuvene arethan [0x06aa6e] · ebonheart, imperial commission
- ukawei [0x0241d1] · ebonheart, argonian mission
- varus vatinius [0x0240c7] · ebonheart, grand council chambers
- vedam dren [0x0240c5] · ebonheart, grand council chambers
- viccia claevius [0x024164] · ebonheart, imperial guard garrison
- vilamon [0x05ef4e] · @exterior:1,-13
- vinnus laecinnius [0x0241ce] · ebonheart, six fishes

### Общее или неоднозначное жильё

- ebonheart, east empire north warehouse · fiiriel, haening
- ebonheart, east empire south warehouse · siltalaure, thoromlallor

### Особая, закрытая или боевая зона

- furius acilius [0x051d16] · ebonheart, underground caves · furiusscript
- imperial guard_company [0x06b7c0] · chun-ook, upper level
- imperial guard_company [0x06b7c1] · chun-ook, upper level

### Рабство, освобождение или заключение

- alodie jes [0x0241b2] · ebonheart, hawkmoth legion garrison
- joshur [0x0241b4] · ebonheart, hawkmoth legion garrison
- norring [0x0241b3] · ebonheart, hawkmoth legion garrison
- on_wan [0x0241d5] · ebonheart, argonian mission · slavescript

## elith-pal mine

### Доступна только исходная точка

- nalmen athren [0x041a3a] · elith-pal mine

### Не подтверждено общественное здание для ночлега

- elith-pal mine · сохраняется местное ночное занятие

### Нет подтверждённого маршрута в общественный зал

- alanil llaram [0x041a3c] · elith-pal mine
- astien masoriane [0x041a37] · elith-pal mine
- dangor [0x041a36] · elith-pal mine
- fothas thirandus [0x041a3d] · elith-pal mine
- lleras andalen [0x041a3b] · elith-pal mine
- nalmen athren [0x041a3a] · elith-pal mine

### Ночлег без однозначной личной кровати

- alanil llaram [0x041a3c] · elith-pal mine
- astien masoriane [0x041a37] · elith-pal mine
- dangor [0x041a36] · elith-pal mine
- fothas thirandus [0x041a3d] · elith-pal mine
- lleras andalen [0x041a3b] · elith-pal mine
- nalmen athren [0x041a3a] · elith-pal mine

## erabenimsun camp

### Исходный дневной AI, обычный ночлег

- ahaz [0x01fedc] · erabenimsun camp, ashkhan's yurt · warloverkill
- assaba-bentus [0x01fb4b] · @exterior:13,-1 · assabascript
- hairan [0x03fec1] · @exterior:13,-1 · nolore
- han-ammu [0x01ff06] · erabenimsun camp, han-ammu's yurt · hanammunolore
- manirai [0x01fe50] · erabenimsun camp, wise woman's yurt · manirainolore
- tinti [0x03fec0] · @exterior:13,-1 · nolore
- ulath-pal [0x01feda] · erabenimsun camp, ashkhan's yurt · warloverkill

### Не подтверждено общественное здание для ночлега

- erabenimsun camp · сохраняется местное ночное занятие

### Нет подтверждённого маршрута в общественный зал

- assaba-bentus [0x01fb4b] · @exterior:13,-1
- hairan [0x03fec1] · @exterior:13,-1
- hirarend [0x01fb48] · @exterior:13,-1
- kummu [0x01fb4a] · @exterior:13,-1
- kushishi [0x01fb49] · @exterior:13,-1
- tinti [0x03fec0] · @exterior:13,-1

### Ночлег без однозначной личной кровати

- addut-lamanu [0x01fe16] · erabenimsun camp, addut-lamanu's yurt
- ahaz [0x01fedc] · erabenimsun camp, ashkhan's yurt
- assaba-bentus [0x01fb4b] · @exterior:13,-1
- assemmus [0x04a44d] · erabenimsun camp, assemmus' yurt
- hairan [0x03fec1] · @exterior:13,-1
- han-ammu [0x01ff06] · erabenimsun camp, han-ammu's yurt
- hirarend [0x01fb48] · @exterior:13,-1
- kummu [0x01fb4a] · @exterior:13,-1
- kushishi [0x01fb49] · @exterior:13,-1
- manirai [0x01fe50] · erabenimsun camp, wise woman's yurt
- tinti [0x03fec0] · @exterior:13,-1
- ulath-pal [0x01feda] · erabenimsun camp, ashkhan's yurt
- ulibabi [0x01ff2b] · erabenimsun camp, massarapal's yurt
- yantus [0x01ff07] · erabenimsun camp, han-ammu's yurt
- zebba [0x04a44e] · erabenimsun camp, assemmus' yurt

### Общее или неоднозначное жильё

- erabenimsun camp, ashkhan's yurt · ahaz, ulath-pal
- erabenimsun camp, assemmus' yurt · assemmus, zebba
- erabenimsun camp, han-ammu's yurt · han-ammu, yantus
- erabenimsun camp, massarapal's yurt · massarapal, ulibabi
- erabenimsun camp, wise woman's yurt · manirai

### Полог юрты — исходный доступ до разбора

- erabenimsun camp, addut-lamanu's yurt · addut-lamanu
- erabenimsun camp, ainab's yurt · ainab
- erabenimsun camp, ashu-ahhe's yurt · ashu-ahhe
- erabenimsun camp, ranabi's yurt · ranabi
- erabenimsun camp, salattanat's yurt · salattanat

## falasmaryon

### Особая, закрытая или боевая зона

- dreamer [0x01f282] · falasmaryon, lower level · diseasewither
- dreamer_02 [0x01f283] · falasmaryon, lower level
- dreamer_f_01 [0x01f284] · falasmaryon, lower level
- missun akin [0x01b5ea] · falasmaryon, missun akin's hut

### Тело или изначально мёртвый NPC

- irer nervion [0x06a108] · falasmaryon, lower level

## falensarano

### Особая, закрытая или боевая зона

- alfhedil elf-hewer [0x01f4e2] · falensarano, upper level
- ardhil [0x03d341] · falensarano, upper level
- camandil [0x01f636] · falensarano, lower level
- viraninde [0x01f635] · falensarano, lower level
- ylbert meric [0x01f638] · falensarano, lower level

## ghostgate

### Исходный дневной AI, обычный ночлег

- assantushansar [0x05a1d8] · @exterior:2,4 · assantusscript
- galore salvi [0x042210] · ghostgate, tower of dusk · pub_ghost_dusk
- wulf [0x072804] · ghostgate, tower of dusk · disablewulf

### Нет подтверждённого маршрута в общественный зал

- assantushansar [0x05a1d8] · @exterior:2,4
- berela andrano [0x04245e] · ghostgate, tower of dusk lower level
- dronos llervu [0x04245b] · ghostgate, tower of dusk lower level
- elvasea thalas [0x0738d4] · ghostgate, tower of dusk lower level
- mandran indrano [0x042461] · ghostgate, tower of dusk lower level
- mertis falandas [0x04245f] · ghostgate, tower of dusk lower level
- tunipu shamirbasour [0x043895] · @exterior:2,4
- ulmiso maloren [0x042338] · ghostgate, tower of dawn lower level
- zallit assattadaishah [0x043894] · @exterior:2,4

### Ночлег без однозначной личной кровати

- assantushansar [0x05a1d8] · @exterior:2,4
- berela andrano [0x04245e] · ghostgate, tower of dusk lower level
- dronos llervu [0x04245b] · ghostgate, tower of dusk lower level
- elvasea thalas [0x0738d4] · ghostgate, tower of dusk lower level
- faras thirano [0x042337] · ghostgate, tower of dawn lower level
- fonas retheran [0x042215] · ghostgate, tower of dusk
- galore salvi [0x042210] · ghostgate, tower of dusk
- mandran indrano [0x042461] · ghostgate, tower of dusk lower level
- mertis falandas [0x04245f] · ghostgate, tower of dusk lower level
- nilvyn drothan [0x042308] · ghostgate, temple
- ralyn othravel [0x04219f] · ghostgate, tower of dawn
- rilvase avani [0x0421a1] · ghostgate, tower of dawn
- taluro athren [0x04245c] · ghostgate, tower of dusk lower level
- teril savani [0x0421a2] · ghostgate, tower of dawn
- tunipu shamirbasour [0x043895] · @exterior:2,4
- ulmiso maloren [0x042338] · ghostgate, tower of dawn lower level
- uvoo llaren [0x042307] · ghostgate, temple
- wulf [0x072804] · ghostgate, tower of dusk
- zallit assattadaishah [0x043894] · @exterior:2,4

## gnaar mok

### Враждебное поведение

- dreamer_talker06 [0x048b74] · @exterior:-8,3 · dreamer_talkerenable · Startup

### Дом без безопасного маршрута

- caryarel · gnaar mok, caryarel's shack

### Исходный дневной AI, обычный ночлег

- anas ulven [0x01bb20] · gnaar mok, nadene rotheran's shack
- daren adryn [0x01bb22] · gnaar mok, nadene rotheran's shack
- selvura andrano [0x01bb1f] · gnaar mok, nadene rotheran's shack
- sodrara andalas [0x01bb21] · gnaar mok, nadene rotheran's shack

### Ночлег без однозначной личной кровати

- almse arenim [0x01baee] · gnaar mok, arenim manor
- anas ulven [0x01bb20] · gnaar mok, nadene rotheran's shack
- andilo thelas [0x01b9d6] · @exterior:-8,3
- balan [0x01ba1c] · gnaar mok, druegh-jigger's rest
- daren adryn [0x01bb22] · gnaar mok, nadene rotheran's shack
- drarus berano [0x01baef] · gnaar mok, arenim manor
- dridas salvani [0x01baf0] · gnaar mok, arenim manor
- hinald [0x01ba1d] · gnaar mok, druegh-jigger's rest
- nadene rotheran [0x01b9d7] · @exterior:-8,3
- selvura andrano [0x01bb1f] · gnaar mok, nadene rotheran's shack
- sodrara andalas [0x01bb21] · gnaar mok, nadene rotheran's shack
- wadarkhu [0x01ba1e] · gnaar mok, druegh-jigger's rest

### Общее или неоднозначное жильё

- gnaar mok, nadene rotheran's shack · anas ulven, daren adryn, nadene rotheran, selvura andrano, sodrara andalas

### Частный вход требует проверки

- gnaar mok, caryarel's shack · caryarel

## gnisis

### Враждебное поведение

- dreamer_talker09 [0x048b75] · @exterior:-12,11 · dreamer_talkerenable · Startup

### Дом без безопасного маршрута

- hainab lasamsi · gnisis, lasamsi cave dwelling

### Доступна только исходная точка

- hentus yansurnummu [0x002e9b] · street
- mausur ababael [0x0033f7] · gnisis, eggmine
- shanud ududnabia [0x0033f8] · gnisis, eggmine

### Исходный дневной AI, обычный ночлег

- arius rulician [0x002ea4] · gnisis, barracks · talostraitorscript
- baladas demnevanni [0x002eb3] · gnisis, arvs-drelen · bill_mt_writbaladas
- general darius [0x008235] · gnisis, madach tradehouse · dariusscript
- hentus yansurnummu [0x002e9b] · @exterior:-11,10 · nolore
- ilasour tansumiran [0x0083dc] · gnisis, tansumiran cave dwelling · unemployedminers
- lugrub gro-ogdum [0x064de2] · gnisis, lower eggmine · lugrubscript
- mehra drora [0x002e9e] · gnisis, temple
- oritius maro [0x002ea3] · gnisis, barracks · talostraitorscript
- ragash gra-shuzgub [0x002eb4] · gnisis, arvs-drelen · ragashscript
- vatollia apo [0x002e90] · @exterior:-10,11 · npc_state

### Нет подтверждённого маршрута в общественный зал

- kummi-namus almu [0x0033f6] · gnisis, eggmine
- mausur ababael [0x0033f7] · gnisis, eggmine
- shanud ududnabia [0x0033f8] · gnisis, eggmine
- zebdusipal mantiti [0x0033f9] · gnisis, eggmine

### Ночлег без однозначной личной кровати

- allian carbo [0x002ea7] · gnisis, barracks
- arius rulician [0x002ea4] · gnisis, barracks
- asha-ammu kutebani [0x008234] · gnisis, madach tradehouse
- ashuma-nud matluberib [0x002e95] · @exterior:-11,11
- assumanu mantiti [0x002ef1] · gnisis, mantiti cave dwelling
- athal nerano [0x008237] · gnisis, madach tradehouse
- chaplain ogrul [0x002fa4] · gnisis, fort darius
- dul gro-dush [0x0093c9] · @exterior:-10,11
- dumbuk gro-bolak [0x002ea2] · gnisis, barracks
- ertius fulbenus [0x008231] · gnisis, madach tradehouse
- esib-nummu assunudadnud [0x002e9f] · gnisis, temple
- fenas madach [0x008230] · gnisis, madach tradehouse
- general darius [0x008235] · gnisis, madach tradehouse
- hannabi zabynatus [0x002e96] · @exterior:-11,11
- hentus yansurnummu [0x002e9b] · @exterior:-11,10
- hinammu shishara [0x008392] · gnisis, shishara hut
- kummi-namus almu [0x0033f6] · gnisis, eggmine
- maeonius man-llu [0x00a554] · @exterior:-11,11
- mausur ababael [0x0033f7] · gnisis, eggmine
- mug gro-dulob [0x002fa6] · gnisis, fort darius
- optio bologra [0x002ea1] · gnisis, barracks
- oritius maro [0x002ea3] · gnisis, barracks
- ragash gra-shuzgub [0x002eb4] · gnisis, arvs-drelen
- shanud ududnabia [0x0033f8] · gnisis, eggmine
- sharkub gro-khashnar [0x002fa5] · gnisis, fort darius
- shulki ashunbabi [0x002e97] · @exterior:-11,11
- shullay vabdas [0x00222d] · gnisis, vabdas hut
- snakha gro-marob [0x008233] · gnisis, madach tradehouse
- strillian macro [0x002ea6] · gnisis, barracks
- talms dralor [0x008238] · gnisis, madach tradehouse
- ulumpha gra-sharob [0x002fa7] · gnisis, fort darius
- vantustius pundus [0x002ea9] · gnisis, barracks
- varian angius [0x002ea5] · gnisis, barracks
- vertilvius cines [0x002ea8] · gnisis, barracks
- widow vabdas [0x00222c] · gnisis, vabdas hut
- zanmulk sammalamus [0x002ea0] · gnisis, temple
- zebba benamamat [0x002e98] · @exterior:-11,11
- zebdusipal mantiti [0x0033f9] · gnisis, eggmine

### Общее или неоднозначное жильё

- gnisis, madach tradehouse · asha-ammu kutebani, athal nerano, clilias pullia, ertius fulbenus, fenas madach, general darius, nash gro-khazor, servant arg male, snakha gro-marob, talms dralor
- gnisis, vabdas hut · shullay vabdas, widow vabdas

### Рабство, освобождение или заключение

- servant arg male [0x00833e] · gnisis, madach tradehouse · slavescript

### Тело или изначально мёртвый NPC

- mansilamat vabdas [0x044e7d] · gnisis, underground stream

### Частный вход требует проверки

- gnisis, lasamsi cave dwelling · hainab lasamsi

## gro-bagrat plantation

### Враждебное поведение

- gurak gro-bagrat [0x06bb40] · gro-bagrat plantation
- velsa salaron [0x06bb41] · gro-bagrat plantation

### Доступна только исходная точка

- irvama othrelas [0x02f4a3] · street

### Не подтверждено общественное здание для ночлега

- gro-bagrat plantation · сохраняется местное ночное занятие

### Нет подтверждённого маршрута в общественный зал

- dreggs [0x06bb3e] · gro-bagrat plantation
- gakkenfeld [0x06bb3f] · gro-bagrat plantation
- irvama othrelas [0x02f4a3] · @exterior:3,-8
- llaynasa othran [0x06bb42] · gro-bagrat plantation

### Ночлег без однозначной личной кровати

- dreggs [0x06bb3e] · gro-bagrat plantation
- gakkenfeld [0x06bb3f] · gro-bagrat plantation
- irvama othrelas [0x02f4a3] · @exterior:3,-8
- llaynasa othran [0x06bb42] · gro-bagrat plantation

## halit mine

### Враждебное поведение

- dolmesa sarano [0x03f4b0] · halit mine

### Не подтверждено общественное здание для ночлега

- halit mine · сохраняется местное ночное занятие

### Нет подтверждённого маршрута в общественный зал

- bredasu gilaram [0x041a5d] · halit mine
- dartis dreleth [0x03f4b3] · halit mine
- falam hlaalu [0x03f4b4] · halit mine
- feralea ramori [0x03f4b1] · halit mine
- llevel seri [0x03f4b2] · halit mine
- mevrenea aryon [0x03f4b5] · halit mine
- velyn farethan [0x041a5c] · halit mine

### Ночлег без однозначной личной кровати

- bredasu gilaram [0x041a5d] · halit mine
- dartis dreleth [0x03f4b3] · halit mine
- falam hlaalu [0x03f4b4] · halit mine
- feralea ramori [0x03f4b1] · halit mine
- llevel seri [0x03f4b2] · halit mine
- mevrenea aryon [0x03f4b5] · halit mine
- velyn farethan [0x041a5c] · halit mine

## hla oad

### Враждебное поведение

- dreamer_talker07 [0x048b72] · @exterior:-6,-5 · dreamer_talkerenable · Startup

### Дом без безопасного маршрута

- relien rirne · hla oad, relien rirne's house

### Доступна только исходная точка

- falvis tunel [0x01d061] · hla oad, fatleg's drop off
- relam arinith [0x03fed0] · hla oad, fatleg's drop off

### Не подтверждено общественное здание для ночлега

- hla oad · сохраняется местное ночное занятие

### Нет подтверждённого маршрута в общественный зал

- dalam gavyn [0x01d04f] · hla oad, fatleg's drop off
- falvis tunel [0x01d061] · hla oad, fatleg's drop off
- glonagoth [0x01cfad] · @exterior:-6,-5
- llemisa marys [0x01d04e] · hla oad, fatleg's drop off
- pallia ceno [0x01cfae] · @exterior:-6,-5
- perien aurelie [0x01d05f] · hla oad, fatleg's drop off
- ra'zhid [0x01d05a] · hla oad, fatleg's drop off
- relam arinith [0x03fed0] · hla oad, fatleg's drop off
- trasteve [0x01d060] · hla oad, fatleg's drop off

### Ночлег без однозначной личной кровати

- dalam gavyn [0x01d04f] · hla oad, fatleg's drop off
- fadila balvel [0x01cfb0] · @exterior:-6,-5
- falvis tunel [0x01d061] · hla oad, fatleg's drop off
- glonagoth [0x01cfad] · @exterior:-6,-5
- hrondar highlander [0x01d123] · hla oad, fadila balvel's house
- llemisa marys [0x01d04e] · hla oad, fatleg's drop off
- pallia ceno [0x01cfae] · @exterior:-6,-5
- perien aurelie [0x01d05f] · hla oad, fatleg's drop off
- ra'zhid [0x01d05a] · hla oad, fatleg's drop off
- relam arinith [0x03fed0] · hla oad, fatleg's drop off
- trasteve [0x01d060] · hla oad, fatleg's drop off

### Общее или неоднозначное жильё

- hla oad, fadila balvel's house · fadila balvel, hrondar highlander

### Рабство, освобождение или заключение

- rabinna [0x03fed1] · hla oad, fatleg's drop off · rabinna_death · INFO 17615179553088222918 · INFO 23051347573027433 · INFO 3052727299694730518 · INFO 398516357382115214 · INFO 87311827950332871 · rabinna_death

### Частный вход требует проверки

- hla oad, relien rirne's house · relien rirne

## hlormaren

### Особая, закрытая или боевая зона

- arkming the flayer [0x007dc8] · hlormaren, underground
- arnskar [0x00746d] · hlormaren, keep, bottom level
- avon ravel [0x007462] · hlormaren, keep, bottom level
- bauril [0x007464] · hlormaren, keep, bottom level
- bilos andrethi [0x00746b] · hlormaren, keep, bottom level
- brilnosu llarys [0x02f177] · @exterior:-6,-1 · bill_mt_writbrilnosu
- dahnara [0x0074b0] · hlormaren, dome · slavescript
- dothruviel [0x007465] · hlormaren, keep, bottom level
- dreaded_water [0x007dcd] · hlormaren, underground · slavescript
- durzum gro-shagrak [0x007dc7] · hlormaren, underground
- felsu telas [0x00737f] · hlormaren, keep, top level
- fillin [0x007383] · hlormaren, keep, top level
- girynu gilnith [0x007381] · hlormaren, keep, top level
- lorod [0x00746c] · hlormaren, keep, bottom level
- meer [0x007dd2] · hlormaren, underground · slavescript
- melsu indalas [0x00737d] · hlormaren, keep, top level
- meven uvaren [0x007469] · hlormaren, keep, bottom level
- milbereth [0x007380] · hlormaren, keep, top level
- miluru andus [0x007382] · hlormaren, keep, top level
- nag gro-shumba [0x007466] · hlormaren, keep, bottom level
- nevon verilnith [0x0072a4] · @exterior:-6,-1 · исходный пакет движения
- nisaba [0x007dd9] · hlormaren, underground · slavescript
- ondar sarendas [0x00746a] · hlormaren, keep, bottom level
- orakh gro-badbu [0x007467] · hlormaren, keep, bottom level
- rarusu berethi [0x00737e] · hlormaren, keep, top level
- reemukeeus [0x007dcb] · hlormaren, underground · slavescript
- s'renji [0x007dd6] · hlormaren, underground · slavescript
- s'vandra [0x0074b1] · hlormaren, dome · slavescript
- sharog gra-ulfish [0x007dc6] · hlormaren, underground
- shivani [0x007dda] · hlormaren, underground · slavescript
- smart_snake [0x007dcc] · hlormaren, underground · slavescript
- thelama indalas [0x007463] · hlormaren, keep, bottom level
- thelvamu sarano [0x00737c] · hlormaren, keep, top level
- ushat gra-gulfim [0x007468] · hlormaren, keep, bottom level

## holamayan

### Не подтверждено общественное здание для ночлега

- holamayan · сохраняется местное ночное занятие

### Нет подтверждённого маршрута в общественный зал

- beraren sadri [0x0736e2] · holamayan monastery
- daynillo lleran [0x0736e1] · holamayan monastery
- evesa omalas [0x0736e3] · holamayan monastery
- felayn andral [0x0736e5] · holamayan monastery
- fraki [0x0736e9] · holamayan monastery
- gilvas barelo [0x0736e6] · holamayan monastery
- mibdinahaz addunipu [0x0736e8] · holamayan monastery
- taren omothan [0x0736e7] · holamayan monastery
- tivam sadri [0x0736e4] · holamayan monastery

### Ночлег без однозначной личной кровати

- beraren sadri [0x0736e2] · holamayan monastery
- daynillo lleran [0x0736e1] · holamayan monastery
- evesa omalas [0x0736e3] · holamayan monastery
- felayn andral [0x0736e5] · holamayan monastery
- fraki [0x0736e9] · holamayan monastery
- gilvas barelo [0x0736e6] · holamayan monastery
- mibdinahaz addunipu [0x0736e8] · holamayan monastery
- taren omothan [0x0736e7] · holamayan monastery
- tivam sadri [0x0736e4] · holamayan monastery

## indoranyon

### Особая, закрытая или боевая зона

- erundil [0x01bf0c] · indoranyon
- mehrunesworshipper_f01 [0x01bee9] · indoranyon
- mehrunesworshipper_f01 [0x01bf0d] · indoranyon
- mehrunesworshipper_m01 [0x01bdab] · @exterior:14,9
- mehrunesworshipper_m01 [0x01bee8] · indoranyon
- mehrunesworshipper_m02 [0x01beea] · indoranyon
- qorwynn [0x01bee0] · indoranyon

## khuul

### Исходный дневной AI, обычный ночлег

- endris dilmyn [0x01b9df] · khuul, endris dilmyn's shack · sleeperscript

### Ночлег без однозначной личной кровати

- brurid [0x01b9dd] · khuul, brurid's shack
- ondi [0x01b9e4] · khuul, thongar's tradehouse
- shotherra [0x01b9e2] · khuul, thongar's tradehouse

### Общее или неоднозначное жильё

- khuul, thongar's tradehouse · ondi, shotherra, thongar

### Частный вход требует проверки

- khuul, brurid's shack · brurid

## kogoruhn

### Особая, закрытая или боевая зона

- dreamer [0x0237b0] · @exterior:0,14 · diseasewither
- dreamer [0x0237b1] · @exterior:0,14 · diseasewither

### Тело или изначально мёртвый NPC

- feril salmyn [0x0212ff] · @exterior:0,14 · sound_flies
- thief dead 00 [0x05d315] · kogoruhn, hall of maki · sound_flies
- warrior dead 00 [0x05d314] · kogoruhn, hall of maki · sound_flies
- wizard dead 00 [0x05d313] · kogoruhn, hall of maki · sound_flies

## maar gan

### Дом без безопасного маршрута

- assi serimilk · maar gan, assi serimilk's hut
- kind erushara · maar gan, kind erushara's hut

### Исходный дневной AI, обычный ночлег

- assi serimilk [0x038d19] · @exterior:-3,12 · sleeperscript
- listien bierles [0x0149e8] · maar gan, huleen's hut · nolore
- manse andus [0x05345d] · maar gan, andus tradehouse · pub_maargan_andus
- tashpi ashibael [0x038d55] · maar gan, tashpi ashibael's hut

### Ночлег без однозначной личной кровати

- aerin [0x075c49] · maar gan, andus tradehouse
- arvso tharen [0x053591] · maar gan, outpost
- breyns othravel [0x039053] · maar gan, shrine
- bugdurash gra-gashel [0x05345c] · maar gan, andus tradehouse
- listien bierles [0x0149e8] · maar gan, huleen's hut
- manse andus [0x05345d] · maar gan, andus tradehouse
- miles gloriosus [0x054389] · maar gan, andus tradehouse
- salen ravel [0x039050] · maar gan, shrine
- sedris omalen [0x038ee4] · maar gan, outpost
- sinia [0x039051] · maar gan, shrine
- tralas rendas [0x03904f] · maar gan, shrine
- uram gro-glorzuf [0x05345b] · maar gan, andus tradehouse

### Общее или неоднозначное жильё

- maar gan, andus tradehouse · aerin, bugdurash gra-gashel, manse andus, miles gloriosus, uram gro-glorzuf
- maar gan, huleen's hut · huleeya, listien bierles

### Частный вход требует проверки

- maar gan, assi serimilk's hut · assi serimilk
- maar gan, kind erushara's hut · kind erushara

## marandus

### Особая, закрытая или боевая зона

- balynu teran [0x0186ae] · marandus, upper level
- dathus selvilo [0x017f0c] · @exterior:4,-3
- dorynu verendas [0x0186b3] · marandus, upper level
- driloru uvaram [0x0186b8] · marandus, upper level
- ferynu indrano [0x0184e5] · marandus, lower level
- golven hleran [0x0186b1] · marandus, upper level
- milvonu terandas [0x0184eb] · marandus, lower level
- nathyn ilnith [0x0184e6] · marandus, lower level
- nethyn valno [0x0186b6] · marandus, upper level
- norus marvel [0x0186bc] · marandus, upper level
- raldenu ieneth [0x0184e4] · marandus, lower level
- relamu ulom [0x0184e8] · marandus, lower level
- ruthrisu andoril [0x0184e7] · marandus, lower level
- sodres nerethi [0x0186bb] · marandus, upper level
- tanel faren [0x017f0d] · @exterior:4,-3
- tavilu moren [0x0186b7] · marandus, upper level
- tevyn athin [0x017f0e] · @exterior:4,-3
- trivon llaren [0x0184e2] · marandus, lower level
- virvyn athren [0x017f0b] · @exterior:4,-3
- vuldronu girith [0x0184e9] · marandus, lower level

## molag mar

### Исходный дневной AI, обычный ночлег

- giras indaram [0x040038] · molag mar, armigers stronghold · girasscript
- vanjirra [0x03fe34] · @exterior:13,-8 · nolore

### Лавка с жильцами или другими пользователями входа

- molag mar, saetring the nord: smith · masque

### Ночлег без однозначной личной кровати

- ales julalanie [0x03ca74] · molag mar, the pilgrim's rest
- bervaso thenim [0x03ca5d] · molag mar, temple
- dethresa saren [0x03ca60] · molag mar, temple
- dunel saryon [0x03ca70] · molag mar, the pilgrim's rest
- elvas savel [0x03ca4c] · molag mar, redoran stronghold
- farvam faram [0x03ca5f] · molag mar, temple
- geor matreinace [0x03ca46] · molag mar, st. veloth's hostel
- goron lleran [0x03ca44] · molag mar, st. veloth's hostel
- gudling the rascal [0x03ca47] · molag mar, st. veloth's hostel
- hakar the candle [0x03ca4b] · molag mar, redoran stronghold
- llevana salaren [0x03ca61] · molag mar, temple
- mandur omalen [0x03ca4d] · molag mar, redoran stronghold
- masque [0x076430] · molag mar, saetring the nord: smith
- menelin [0x03ca49] · molag mar, st. veloth's hostel
- miniel [0x03ca73] · molag mar, the pilgrim's rest
- mundrila ienith [0x03ca71] · molag mar, the pilgrim's rest
- nande [0x03ca11] · @exterior:13,-8
- nilioniel [0x03ca72] · molag mar, the pilgrim's rest
- orns omaren [0x03ca43] · molag mar, st. veloth's hostel
- raviso andalas [0x03ca4e] · molag mar, redoran stronghold
- rumare [0x03ca12] · @exterior:13,-8
- saras orelu [0x03ca5c] · molag mar, temple
- selkirnemus [0x03ca6f] · molag mar, the pilgrim's rest
- sortis rathryon [0x03ca5e] · molag mar, temple
- stenet [0x03ca48] · molag mar, st. veloth's hostel
- tadara indaram [0x03ca45] · molag mar, st. veloth's hostel
- tharer rotheloth [0x03ca5b] · molag mar, temple
- ulms drathen [0x040035] · molag mar, armigers stronghold
- vanjirra [0x03fe34] · @exterior:13,-8
- zabarbael [0x03ca10] · @exterior:13,-8

### Рабство, освобождение или заключение

- abanji [0x03ca0f] · @exterior:13,-8 · slavescript
- breech-star [0x03ca0a] · @exterior:13,-8 · slavescript
- high-heart [0x03ca0d] · @exterior:13,-8 · slavescript
- khamuzi [0x03ca0e] · @exterior:13,-8 · slavescript
- stream-murk [0x03ca0c] · @exterior:13,-8 · slavescript
- tern-feather [0x03ca0b] · @exterior:13,-8 · slavescript
- vuvil senim [0x040034] · molag mar, armigers stronghold

### Тело или изначально мёртвый NPC

- dead random female [0x06bfde] · molag mar, underworks · sound_flies

## moonmoth legion fort

### Исходный дневной AI, обычный ночлег

- larrius varro [0x056409] · moonmoth legion fort, interior · bill_mt_writvarro

### Ночлег без однозначной личной кровати

- amarie charien [0x056402] · moonmoth legion fort, interior
- crulius pontanian [0x056406] · moonmoth legion fort, interior
- erla [0x056401] · moonmoth legion fort, interior
- larrius varro [0x056409] · moonmoth legion fort, interior
- naspis apinia [0x056407] · moonmoth legion fort, interior
- peragon [0x056405] · moonmoth legion fort, interior
- radd hard-heart [0x056403] · moonmoth legion fort, interior
- somutis vunnis [0x056408] · moonmoth legion fort, interior
- urfing [0x056404] · moonmoth legion fort, interior

### Особая, закрытая или боевая зона

- solea nuccusius [0x07247f] · moonmoth legion fort, prison towers

## odai plateau

### Постройка Великого дома зависит от квеста

- avron gols [0x059ffc] · rethan manor, gols' house · strongholdservices
- durbul gro-rush [0x06c7ec] · @exterior:-5,-5 · strong_foreman
- fjorgeir [0x063d91] · @exterior:-5,-5 · fjolgeirscript · INFO 14712204241993116163 · Startup
- hlodala savel [0x0441ad] · rethan manor · strongholdservices
- lliryn fendyn [0x0441ac] · rethan manor · strongholdservices
- raynasa rethan [0x06e194] · rethan manor · raynasarethanscript
- sernsi drelas [0x059f7e] · rethan manor, drelas' house · strongholdservices
- unila berendas [0x0441c7] · rethan manor, berendas' house · strongholdservices
- uvren tures [0x0441c4] · rethan manor, tures' house · strongholdservices

### Частный вход требует проверки

- rethan manor, berendas' house · unila berendas
- rethan manor, drelas' house · sernsi drelas
- rethan manor, gols' house · avron gols
- rethan manor, tures' house · uvren tures

## omani manor

### Не подтверждено общественное здание для ночлега

- omani manor · сохраняется местное ночное занятие

### Нет подтверждённого маршрута в общественный зал

- melvona marvayn [0x043311] · omani manor
- ranor dralas [0x043312] · omani manor
- tredyn venim [0x043313] · omani manor

### Ночлег без однозначной личной кровати

- melvona marvayn [0x043311] · omani manor
- ranor dralas [0x043312] · omani manor
- tredyn venim [0x043313] · omani manor
- velanda omani [0x043310] · omani manor

## panud egg mine

### Враждебное поведение

- dreamer_talker10 [0x048b73] · @exterior:-8,16 · dreamer_talkerenable · Startup

### Не подтверждено общественное здание для ночлега

- panud egg mine · сохраняется местное ночное занятие

### Нет подтверждённого маршрута в общественный зал

- miner_02 [0x041b12] · panud egg mine
- miner_03 [0x041b13] · panud egg mine

### Ночлег без однозначной личной кровати

- miner_02 [0x041b12] · panud egg mine
- miner_03 [0x041b13] · panud egg mine

## pelagiad

### Дом без безопасного маршрута

- junal_lei · pelagiad, junal-lei's house

### Исходный дневной AI, обычный ночлег

- dralas gilu [0x01915d] · @exterior:0,-7 · sleeperscript
- drelasa ramothran [0x00be72] · pelagiad, halfway tavern · pub_pelagiad_halfway
- nelos onmar [0x03fe48] · pelagiad, halfway tavern

### Ночлег без однозначной личной кровати

- drelasa ramothran [0x00be72] · pelagiad, halfway tavern
- hrordis [0x00be74] · pelagiad, halfway tavern
- kunthar [0x00be6d] · @exterior:0,-7
- ladia flarugrius [0x00be76] · pelagiad, halfway tavern
- nelos onmar [0x03fe48] · pelagiad, halfway tavern
- samia [0x076431] · pelagiad, halfway tavern
- shadbak gra-burbug [0x005953] · pelagiad, fort pelagiad
- yakum hairshashishi [0x00be75] · pelagiad, halfway tavern

### Рабство, освобождение или заключение

- morbash gro-shagdub [0x005989] · pelagiad, south wall · prisonerscript
- new_shoes bragor [0x00a2b2] · pelagiad, south wall · prisonerscript · INFO 2691820839186609562

### Частный вход требует проверки

- pelagiad, adanja's house · adanja
- pelagiad, junal-lei's house · junal_lei
- pelagiad, madres navur's house · madres navur
- pelagiad, murberius harmevus' house · murberius harmevus

## rotheran

### Общее или неоднозначное жильё

- rotheran, communal hut · rols ienith

### Особая, закрытая или боевая зона

- adusamsi assurnarairan [0x052a5c] · rotheran, arena
- chiwish [0x01f467] · rotheran, arena · slavescript
- daynil farandas [0x01f472] · rotheran, arena
- dolvasie veloren [0x01f1ff] · @exterior:6,18
- ereven velas [0x01f476] · rotheran, arena
- fevus aryon [0x01f475] · rotheran, arena
- idhassi [0x01f462] · rotheran, arena · slavescript
- irvsie othran [0x01f471] · rotheran, arena
- j'raksa [0x01f466] · rotheran, arena · slavescript
- kisisa [0x01f463] · rotheran, arena · slavescript
- llaren terano [0x01f470] · rotheran, arena
- m'shan [0x01f464] · rotheran, arena · slavescript
- ma'khar [0x01f465] · rotheran, arena · slavescript
- maralie ares [0x01f474] · rotheran, arena
- nakuma [0x01f46a] · rotheran, arena · slavescript
- nam-la [0x01f469] · rotheran, arena · slavescript
- rols ienith [0x01f434] · rotheran, communal hut
- tanan [0x01f468] · rotheran, arena · slavescript
- tirasie andalen [0x01f1fe] · @exterior:6,18
- wih-eius [0x01f473] · rotheran, arena · slavescript

### Тело или изначально мёртвый NPC

- asum [0x01f46b] · rotheran, arena · slavescript

## sadrith mora

### Доступна только исходная точка

- llunela hleran [0x0688ab] · sadrith mora, telvanni council house, hermitage
- manicky [0x06ac81] · street

### Исходный дневной AI, обычный ночлег

- arara uvulas [0x0688a0] · sadrith mora, telvanni council house · ararauvulasscript
- brallion [0x057e0a] · @exterior:17,4 · brallionscript
- drodos galen [0x042e30] · sadrith mora, tel naga great hall · nartiseguards
- enar releth [0x071c13] · sadrith mora, telvanni council house · enarrelethscript
- ery [0x00bb44] · sadrith mora, gateway inn · pub_smora_gateway
- fara [0x01308f] · sadrith mora, fara's hole in the wall · pub_smora_faras
- felisa ulessen [0x0688a2] · sadrith mora, telvanni council house · felisaulessenscript
- galmir [0x042e32] · sadrith mora, tel naga great hall · nartiseguards
- galos mathendis [0x0688a1] · sadrith mora, telvanni council house · galosmathendisscript
- gals arethi [0x04001c] · @exterior:17,4
- llunela hleran [0x0688ab] · sadrith mora, telvanni council house, hermitage · llunelahleranscript
- mallam ryon [0x06889f] · sadrith mora, telvanni council house · mallamryonscript
- nartise arobar [0x072f31] · sadrith mora, tel naga great hall · nartisearobarscript
- natalinus flavonius [0x046640] · sadrith mora, dirty muriel's cornerclub
- neloth [0x042dcb] · sadrith mora, tel naga upper tower · telvannicouncilor
- raven omayn [0x0688a3] · sadrith mora, telvanni council house · ravenomaynscript
- rerynea salas [0x042e31] · sadrith mora, tel naga great hall · nartiseguards
- skinkintreesshade [0x05a18d] · sadrith mora, wolverine hall: mage's guild · skinkscript
- tenyeminwe [0x05c455] · sadrith mora, dirty muriel's cornerclub · tenyeminwefollow
- uleni heleran [0x05a18a] · sadrith mora, wolverine hall: mage's guild · ulenidead

### Нет подтверждённого маршрута в общественный зал

- ardarume [0x075c4a] · sadrith mora, gateway inn: west wing
- berengeval [0x042e85] · sadrith mora, tel naga general quarters
- faldan [0x042e81] · sadrith mora, tel naga general quarters
- galero andaram [0x0688a5] · sadrith mora, telvanni council house, chambers
- hloris farano [0x0688a6] · sadrith mora, telvanni council house, chambers
- llunela hleran [0x0688ab] · sadrith mora, telvanni council house, hermitage
- niras farys [0x0688a4] · sadrith mora, telvanni council house, chambers
- savesea mothryon [0x042e84] · sadrith mora, tel naga general quarters

### Ночлег без однозначной личной кровати

- alven salas [0x014ecd] · sadrith mora, morag tong guild
- ancola [0x06ac84] · @exterior:17,4
- angaredhel [0x00bb40] · sadrith mora, gateway inn
- anruin [0x06ac80] · @exterior:17,4
- arangaer [0x06ac82] · @exterior:17,4
- arara uvulas [0x0688a0] · sadrith mora, telvanni council house
- ardarume [0x075c4a] · sadrith mora, gateway inn: west wing
- arielle phiencel [0x05a18b] · sadrith mora, wolverine hall: mage's guild
- aunius autrus [0x075147] · sadrith mora, wolverine hall: imperial shrine
- berengeval [0x042e85] · sadrith mora, tel naga general quarters
- big helende [0x04211b] · sadrith mora, dirty muriel's cornerclub
- both gro-durug [0x04211c] · sadrith mora, dirty muriel's cornerclub
- brallion [0x057e0a] · @exterior:17,4
- celegorn [0x042119] · sadrith mora, dirty muriel's cornerclub
- clibergus urgelian [0x00bb42] · sadrith mora, gateway inn
- dabienne mornardl [0x05a18c] · sadrith mora, wolverine hall: mage's guild
- dalyne arvel [0x052c12] · sadrith mora, telvanni council house, entry
- drodos galen [0x042e30] · sadrith mora, tel naga great hall
- dumbuk gro-bolak [0x00c618] · @exterior:18,3
- elegal [0x06ac83] · @exterior:17,4
- enar releth [0x071c13] · sadrith mora, telvanni council house
- endar drenim [0x042dcc] · sadrith mora, tel naga upper tower
- engaer [0x042dce] · sadrith mora, tel naga upper tower
- erer darothril [0x04211a] · sadrith mora, dirty muriel's cornerclub
- ery [0x00bb44] · sadrith mora, gateway inn
- faldan [0x042e81] · sadrith mora, tel naga general quarters
- falena hlaren [0x013092] · sadrith mora, fara's hole in the wall
- fandus puruseius [0x04211e] · sadrith mora, dirty muriel's cornerclub
- felisa ulessen [0x0688a2] · sadrith mora, telvanni council house
- galar rothan [0x052c14] · sadrith mora, telvanni council house, entry
- galero andaram [0x0688a5] · sadrith mora, telvanni council house, chambers
- galmir [0x042e32] · sadrith mora, tel naga great hall
- galos mathendis [0x0688a1] · sadrith mora, telvanni council house
- gluronk gra-shula [0x050e22] · sadrith mora, gateway inn: north wing
- hasell [0x0750dd] · sadrith mora, wolverine hall: fighter's guild
- hloris farano [0x0688a6] · sadrith mora, telvanni council house, chambers
- hrundi [0x0750dc] · sadrith mora, wolverine hall: fighter's guild
- ivramie sarandas [0x042dd0] · sadrith mora, tel naga upper tower
- llevas fels [0x015057] · sadrith mora, nevrila areloth's house
- llunela hleran [0x0688ab] · sadrith mora, telvanni council house, hermitage
- mallam ryon [0x06889f] · sadrith mora, telvanni council house
- manicky [0x06ac81] · @exterior:18,4
- minasi bavani [0x015056] · sadrith mora, nevrila areloth's house
- miraso seran [0x0688a7] · sadrith mora, telvanni council house, entry
- mossanon [0x06b73d] · sadrith mora, volmyni dral's house
- muriel sette [0x042118] · sadrith mora, dirty muriel's cornerclub
- nalion [0x00bb60] · sadrith mora, gateway inn
- namanian facian [0x014ed1] · sadrith mora, morag tong guild
- nartise arobar [0x072f31] · sadrith mora, tel naga great hall
- natalinus flavonius [0x046640] · sadrith mora, dirty muriel's cornerclub
- neloth [0x042dcb] · sadrith mora, tel naga upper tower
- nelso salenim [0x052c13] · sadrith mora, telvanni council house, entry
- nevrila areloth [0x015054] · sadrith mora, nevrila areloth's house
- niras farys [0x0688a4] · sadrith mora, telvanni council house, chambers
- procyon nigilius [0x063e21] · sadrith mora, wolverine hall: mage's guild
- raven omayn [0x0688a3] · sadrith mora, telvanni council house
- rerynea salas [0x042e31] · sadrith mora, tel naga great hall
- ridena othren [0x013090] · sadrith mora, fara's hole in the wall
- rissinia [0x04211d] · sadrith mora, dirty muriel's cornerclub
- savesea mothryon [0x042e84] · sadrith mora, tel naga general quarters
- scelian plebo [0x075148] · sadrith mora, wolverine hall: imperial shrine
- sinyaramen [0x00bb41] · sadrith mora, gateway inn
- skinkintreesshade [0x05a18d] · sadrith mora, wolverine hall: mage's guild
- sondryn irathi [0x0750de] · sadrith mora, wolverine hall: fighter's guild
- tedril vandram [0x013091] · sadrith mora, fara's hole in the wall
- tendris vedran [0x0688a8] · sadrith mora, telvanni council house, entry
- tenyeminwe [0x05c455] · sadrith mora, dirty muriel's cornerclub
- tolvone sarendas [0x013093] · sadrith mora, fara's hole in the wall
- tusamircil [0x05a189] · sadrith mora, wolverine hall: mage's guild
- uleni heleran [0x05a18a] · sadrith mora, wolverine hall: mage's guild
- vanel serven [0x042e82] · sadrith mora, tel naga general quarters
- vares reram [0x042dcd] · sadrith mora, tel naga upper tower
- vaveli dralas [0x014ed0] · sadrith mora, morag tong guild
- vori [0x00c61a] · @exterior:18,3

### Общее или неоднозначное жильё

- sadrith mora, nevrila areloth's house · llevas fels, meder nulen, minasi bavani, nevrila areloth
- sadrith mora, telvanni council house · arara uvulas, enar releth, felisa ulessen, galos mathendis, mallam ryon, raven omayn
- sadrith mora, volmyni dral's house · mossanon, volmyni dral

### Рабство, освобождение или заключение

- ahdahni [0x00bb46] · sadrith mora, gateway inn · slavescript
- argonian slave female [0x00c61e] · @exterior:17,4 · slavescript
- argonian slave male [0x00c61d] · @exterior:17,4 · slavescript
- inee [0x050d81] · sadrith mora, gateway inn: south wing · slavescript
- j'jazha [0x050e23] · sadrith mora, gateway inn: north wing · slavescript
- khajit slave male [0x00c61f] · @exterior:17,4 · slavescript
- reesa [0x00bb4a] · sadrith mora, gateway inn · slavescript
- s'rava [0x00bb45] · sadrith mora, gateway inn · slavescript
- wanan_dum [0x050dd3] · sadrith mora, gateway inn: west wing · slavescript

## shulk egg mine

### Враждебное поведение

- daynila valas [0x05bf33] · shulk egg mine, queen's lair · исходный пакет движения
- sevilo othan [0x05bf32] · shulk egg mine, queen's lair · исходный пакет движения

### Исходный дневной AI, обычный ночлег

- miner juillen [0x04204c] · shulk egg mine, mining camp
- miner lisaa [0x04204b] · shulk egg mine, mining camp

### Не подтверждено общественное здание для ночлега

- shulk egg mine · сохраняется местное ночное занятие

### Нет подтверждённого маршрута в общественный зал

- dinok [0x041a6a] · @exterior:-4,-4
- findulain [0x041a6b] · @exterior:-4,-4
- miner gor [0x042049] · shulk egg mine, mining camp
- miner juillen [0x04204c] · shulk egg mine, mining camp
- miner kati [0x04204a] · shulk egg mine, mining camp
- miner lisaa [0x04204b] · shulk egg mine, mining camp

### Ночлег без однозначной личной кровати

- dinok [0x041a6a] · @exterior:-4,-4
- findulain [0x041a6b] · @exterior:-4,-4
- miner gor [0x042049] · shulk egg mine, mining camp
- miner juillen [0x04204c] · shulk egg mine, mining camp
- miner kati [0x04204a] · shulk egg mine, mining camp
- miner lisaa [0x04204b] · shulk egg mine, mining camp

## sudanit mine

### Не подтверждено общественное здание для ночлега

- sudanit mine · сохраняется местное ночное занятие

### Нет подтверждённого маршрута в общественный зал

- belvis sedri [0x03f0f6] · sudanit mine
- bralyn androthi [0x03f0f7] · sudanit mine
- danel indaren [0x03f0f5] · sudanit mine
- darns tedalen [0x03f0f4] · sudanit mine
- galeri uveleth [0x03f0f8] · sudanit mine
- golana giralvel [0x041a34] · sudanit mine
- mils andrethi [0x041a35] · sudanit mine

### Ночлег без однозначной личной кровати

- belvis sedri [0x03f0f6] · sudanit mine
- bralyn androthi [0x03f0f7] · sudanit mine
- danel indaren [0x03f0f5] · sudanit mine
- darns tedalen [0x03f0f4] · sudanit mine
- galeri uveleth [0x03f0f8] · sudanit mine
- golana giralvel [0x041a34] · sudanit mine
- mils andrethi [0x041a35] · sudanit mine

## suran

### Враждебное поведение

- dreamer_talker12 [0x048b6b] · @exterior:6,-7 · dreamer_talkerenable · исходный пакет движения · Startup

### Исходный дневной AI, обычный ночлег

- breton dancer girl [0x0587b3] · suran, desele's house of earthly delights · dancinggirlscript
- elvil vidron [0x040025] · @exterior:6,-7 · bill_tt_elvil_vidron
- neldris llervu [0x040027] · @exterior:6,-7 · sleeperscript

### Ночлег без однозначной личной кровати

- an-zaw [0x040138] · suran, suran tradehouse
- ashumanu eraishah [0x040139] · suran, suran tradehouse
- avon oran [0x04003f] · suran, oran manor
- breton dancer girl [0x0587b3] · suran, desele's house of earthly delights
- bula gra-muk [0x040026] · @exterior:6,-7
- daric bielle [0x0468ed] · suran, desele's house of earthly delights
- elvil vidron [0x040025] · @exterior:6,-7
- elynu saren [0x04003d] · suran, suran temple
- hides_his_eyes [0x0468ec] · suran, suran tradehouse
- jamie [0x04013a] · suran, suran tradehouse
- movisa andas [0x04013c] · suran, suran tradehouse
- muvis moran [0x04023d] · suran, desele's house of earthly delights
- neldris llervu [0x040027] · @exterior:6,-7
- nord dancer girl [0x040242] · suran, desele's house of earthly delights
- ravoso aryon [0x04003e] · suran, oran manor
- redguard dancer girl [0x0587b4] · suran, desele's house of earthly delights
- sakin sanammasour [0x04013b] · suran, suran tradehouse
- snorri [0x04023c] · suran, desele's house of earthly delights
- tirnur thirano [0x04023e] · suran, desele's house of earthly delights

### Общее или неоднозначное жильё

- suran, suran tradehouse · an-zaw, ashumanu eraishah, hides_his_eyes, jamie, movisa andas, sakin sanammasour

### Особая, закрытая или боевая зона

- dranas sarathram [0x0405d2] · suran, suran slave market · nolore
- jeelus-tei [0x0405cf] · suran, suran slave market · slavescript
- seewul [0x0405d1] · suran, suran slave market · slavescript
- tim-jush [0x0405d0] · suran, suran slave market · slavescript
- yakov [0x0468ee] · suran, suran slave market

### Рабство, освобождение или заключение

- khinjarsi [0x04023f] · suran, desele's house of earthly delights · nolore

## tel aruhn

### Исходный дневной AI, обычный ночлег

- gothren [0x04cf12] · tel aruhn, upper tower · telvannicouncilor
- llaals ores [0x02b36b] · tel aruhn, underground · unemployedminers
- savile imayn [0x02ae1f] · @exterior:15,5 · savileslavetrader

### Ночлег без однозначной личной кровати

- anora [0x04cf5b] · tel aruhn, tower entry
- aryne telnim [0x02b2d7] · tel aruhn, aryne telnim: smith
- barusi venim [0x04cfd0] · tel aruhn, tower living quarters
- bildren areleth [0x02b23c] · tel aruhn, bildren areleth: apothecary
- brarayni sarys [0x04cf5c] · tel aruhn, tower entry
- brolmir [0x04cf14] · tel aruhn, upper tower
- drarayne girith [0x02b348] · tel aruhn, plot and plaster
- emusette bracques [0x02b349] · tel aruhn, plot and plaster
- endase avel [0x04cf13] · tel aruhn, upper tower
- felara andrethi [0x04cfcf] · tel aruhn, tower living quarters
- irna maryon [0x04cf5d] · tel aruhn, tower entry
- llaals ores [0x02b36b] · tel aruhn, underground
- mogak gra-ugruma [0x02b377] · tel aruhn, underground
- rinina [0x04cfd1] · tel aruhn, tower living quarters
- savile imayn [0x02ae1f] · @exterior:15,5
- senise thindo [0x07241e] · tel aruhn, tower living quarters
- shagdub gra-murz [0x02ae20] · @exterior:15,5
- shuzug gro-bug [0x02ae21] · @exterior:15,5
- stentus tullius [0x0480c0] · @exterior:15,5
- urzoth gra-bargamph [0x02b364] · tel aruhn, underground

### Прилавок требует разметки

- tel aruhn, bildren areleth: apothecary
- tel aruhn, ferele athram: trader
- tel aruhn, maren uvaren: enchanter

### Рабство, освобождение или заключение

- ciralinde [0x02b368] · tel aruhn, underground · slavescript · INFO 100781054114564566
- davina [0x02b366] · tel aruhn, underground · slavescript · INFO 100781054114564566
- falura llervu [0x02f171] · @exterior:15,5 · falurascript · INFO 3117512738144743548 · Startup
- jadier mannick [0x02b367] · tel aruhn, underground · slavescript · INFO 100781054114564566
- manilian scerius [0x02b36a] · tel aruhn, underground · slavescript · INFO 100781054114564566
- menelras [0x02b369] · tel aruhn, underground · slavescript · INFO 100781054114564566
- s'bakha [0x02ae1d] · @exterior:15,5 · slavescript · INFO 100781054114564566

## tel branora

### Зал таверны требует разметки

- tel branora, sethan's tradehouse

### Исходный дневной AI, обычный ночлег

- cun [0x0302c1] · @exterior:15,-13
- endring [0x0302c5] · @exterior:15,-13
- estinan [0x0302c4] · @exterior:15,-13
- foronir [0x0302c2] · @exterior:15,-13
- irwaen [0x0302c3] · @exterior:15,-13
- llorayna sethan [0x02e737] · tel branora, sethan's tradehouse · pub_telbran_sethan
- therana [0x0575a5] · tel branora, upper tower: therana's chamber · bill_mt_writtherana

### Нет подтверждённого маршрута в общественный зал

- felen maryon [0x0575a4] · tel branora, upper tower: therana's chamber
- therana [0x0575a5] · tel branora, upper tower: therana's chamber

### Ночлег без однозначной личной кровати

- aredhel [0x02ec66] · tel branora, lower tower
- balis favani [0x0302c8] · @exterior:15,-13
- barnand erelie [0x02e738] · tel branora, sethan's tradehouse
- cun [0x0302c1] · @exterior:15,-13
- darvasa vedas [0x02ecb8] · tel branora, tower guardpost
- dreyns telmon [0x02ec65] · tel branora, lower tower
- endring [0x0302c5] · @exterior:15,-13
- ennah [0x0302c7] · @exterior:15,-13
- estinan [0x0302c4] · @exterior:15,-13
- felen maryon [0x0575a4] · tel branora, upper tower: therana's chamber
- foronir [0x0302c2] · @exterior:15,-13
- gaelion [0x02edc3] · tel branora, upper tower
- galen berer [0x02e75d] · tel branora, galen berer: armorer
- gils drelas [0x0575a6] · tel branora, upper tower: therana's chamber
- gorchalas [0x02edc0] · tel branora, upper tower
- irwaen [0x0302c3] · @exterior:15,-13
- llorayna sethan [0x02e737] · tel branora, sethan's tradehouse
- mertisi andavel [0x063e23] · tel branora, upper tower
- mollimo of cloudrest [0x0302c6] · @exterior:15,-13
- monthadan [0x02ecba] · tel branora, tower guardpost
- muldroni rendas [0x02edc1] · tel branora, upper tower
- seras gavos [0x02ec67] · tel branora, lower tower
- therana [0x0575a5] · tel branora, upper tower: therana's chamber
- trerayna dalen [0x0302c0] · @exterior:15,-13

### Общее или неоднозначное жильё

- tel branora, sethan's tradehouse · barnand erelie, llorayna sethan

### Прилавок требует разметки

- tel branora, galen berer: armorer

### Рабство, освобождение или заключение

- ra'zahr [0x0575a3] · tel branora, upper tower: therana's chamber · slavescript

### Тело или изначально мёртвый NPC

- dead de male [0x0455e5] · tel branora, tower dungeon · sound_flies

## tel fyr

### Исходный дневной AI, обычный ночлег

- alfe fyr [0x05a79c] · tower of tel fyr, hall of fyr · nolore
- delte fyr [0x05a887] · tower of tel fyr, onyx hall · nolore
- delyna mandas [0x071c38] · tower of tel fyr, onyx hall · delynascript
- divayth fyr [0x05a79d] · tower of tel fyr, hall of fyr · nolore

### Не подтверждено общественное здание для ночлега

- tel fyr · сохраняется местное ночное занятие

### Нет подтверждённого маршрута в общественный зал

- alfe fyr [0x05a79c] · tower of tel fyr, hall of fyr
- beyte fyr [0x05a886] · tower of tel fyr, onyx hall
- delte fyr [0x05a887] · tower of tel fyr, onyx hall
- delyna mandas [0x071c38] · tower of tel fyr, onyx hall

### Ночлег без однозначной личной кровати

- alfe fyr [0x05a79c] · tower of tel fyr, hall of fyr
- beyte fyr [0x05a886] · tower of tel fyr, onyx hall
- delte fyr [0x05a887] · tower of tel fyr, onyx hall
- delyna mandas [0x071c38] · tower of tel fyr, onyx hall
- divayth fyr [0x05a79d] · tower of tel fyr, hall of fyr

### Особая, закрытая или боевая зона

- uupse fyr [0x0393c7] · corprusarium bowels · nolore · исходный пакет движения
- vistha_kai [0x019309] · corprusarium

## tel mora

### Зал таверны требует разметки

- tel mora, the covenant

### Исходный дневной AI, обычный ночлег

- dratha [0x058731] · tel mora, upper tower · telvannicouncilor
- lette [0x050923] · @exterior:13,14 · bill_tt_lette
- thaeril [0x05860c] · tel mora, the covenant · pub_telmora_covenant

### Лавка с жильцами или другими пользователями входа

- tel mora, elegnan: clothier · celria

### Нет подтверждённого маршрута в общественный зал

- diren vendu [0x0586d6] · tel mora, tower services
- tinaso alan [0x0586d5] · tel mora, tower services

### Ночлег без однозначной личной кровати

- berwen [0x058318] · tel mora, berwen: trader
- borwen [0x05860e] · tel mora, the covenant
- celria [0x076432] · tel mora, elegnan: clothier
- diren vendu [0x0586d6] · tel mora, tower services
- dratha [0x058731] · tel mora, upper tower
- elphiron [0x05872f] · tel mora, upper tower
- emelin [0x0302ca] · @exterior:13,14
- gelduin [0x0584e4] · tel mora, lower tower
- katie [0x0584e3] · tel mora, lower tower
- lette [0x050923] · @exterior:13,14
- margonet [0x0584e2] · tel mora, lower tower
- nanine [0x058730] · tel mora, upper tower
- natesse [0x05860d] · tel mora, the covenant
- nathien [0x05872e] · tel mora, upper tower
- nina [0x0302c9] · @exterior:13,14
- sadela areth [0x05872d] · tel mora, upper tower
- salam andrethi [0x0586d7] · tel mora, tower services
- tinaso alan [0x0586d5] · tel mora, tower services

### Прилавок требует разметки

- tel mora, elegnan: clothier

## tel vos

### Исходный дневной AI, обычный ночлег

- aryon [0x044b00] · tel vos, aryon's chambers · aryonscript

### Ночлег без однозначной личной кровати

- alenus vendu [0x04c641] · tel vos, services tower
- andil [0x04c645] · tel vos, services tower
- aryon [0x044b00] · tel vos, aryon's chambers
- cania mico [0x04c490] · tel vos, barracks and armory
- cidius caro [0x04c491] · tel vos, barracks and armory
- esar-don dunsamsi [0x033965] · @exterior:10,14
- goler andrethi [0x04c1fb] · tel vos, jail
- luspinian hertarian [0x04c492] · tel vos, barracks and armory
- milar maryon [0x04c644] · tel vos, services tower
- mirvon andrethi [0x04c640] · tel vos, services tower
- ra'kothre [0x04c41d] · tel vos, southern tower
- rimintil [0x04c2e1] · tel vos, central tower
- ronerelie philulanie [0x04c2e2] · tel vos, central tower
- smokeskin_killer [0x04c2e0] · tel vos, central tower
- turedus talanian [0x044aff] · tel vos, aryon's chambers

### Рабство, освобождение или заключение

- dro'zharim [0x04c1f8] · tel vos, jail · prisonerscript
- imperial guard_prisoner [0x04c2e5] · tel vos, central tower

## telasero

### Особая, закрытая или боевая зона

- dreamer [0x01b745] · telasero, lower level · diseasewither
- dreamer [0x01b748] · telasero, lower level · diseasewither
- dreamer_02 [0x01b746] · telasero, lower level
- dreamer_02 [0x01b749] · telasero, lower level
- dreamer_f_01 [0x01b747] · telasero, lower level
- dreamer_f_01 [0x01b74a] · telasero, lower level
- dreamer_ranged [0x01b9c5] · telasero, upper level
- dreamer_ranged [0x01b9c6] · telasero, upper level
- sondaale of shimmerene [0x01f2a7] · telasero, lower level · sondaalefollow · INFO 130541660653534768 · Startup

## ules manor

### Доступна только исходная точка

- tul [0x0480c3] · street

### Исходный дневной AI, обычный ночлег

- tul [0x0480c3] · @exterior:5,-6 · tulscript

### Не подтверждено общественное здание для ночлега

- ules manor · сохраняется местное ночное занятие

### Несколько возможных домов

- areas · ules manor, slave shack, ules manor, slavemaster's shack

### Нет подтверждённого маршрута в общественный зал

- drolora salen [0x02f3f8] · @exterior:5,-6
- fruscia abitius [0x02f6c7] · ules manor
- serer andrano [0x02f3f1] · @exterior:5,-6
- tul [0x0480c3] · @exterior:5,-6

### Ночлег без однозначной личной кровати

- drolora salen [0x02f3f8] · @exterior:5,-6
- fruscia abitius [0x02f6c7] · ules manor
- nevena ules [0x0596fe] · ules manor
- serer andrano [0x02f3f1] · @exterior:5,-6
- tul [0x0480c3] · @exterior:5,-6

### Рабство, освобождение или заключение

- grey_throat [0x02f3f6] · @exterior:5,-6 · slavescript
- morning_clouds [0x02f3f5] · @exterior:5,-6 · slavescript
- ri'zaadha [0x02f3f2] · @exterior:5,-6 · slavescript
- tsalani [0x02f3f3] · @exterior:5,-6 · slavescript
- twice_bitten [0x02f3f7] · @exterior:5,-6 · slavescript
- unjara [0x02f3f4] · @exterior:5,-6 · slavescript

## urshilaku camp

### Исходный дневной AI, обычный ночлег

- nibani maesa [0x01fc17] · urshilaku camp, wise woman's yurt · nibanimaesa
- sul-matuul [0x023caf] · urshilaku camp, ashkhan's yurt · sulmatuulnolore
- zabamund [0x01fcdc] · urshilaku camp, zabamund's yurt · zabamundnolore

### Не подтверждено общественное здание для ночлега

- urshilaku camp · сохраняется местное ночное занятие

### Нет подтверждённого маршрута в общественный зал

- hainab [0x01fb75] · @exterior:-4,18
- shabinbael [0x01fb74] · @exterior:-4,18
- shallath-piremus [0x01fb72] · @exterior:-4,18
- tussurradad [0x01fb73] · @exterior:-4,18

### Ночлег без однозначной личной кровати

- ahasour [0x01fc8b] · urshilaku camp, ahasour's yurt
- hainab [0x01fb75] · @exterior:-4,18
- kurapli [0x01fd75] · urshilaku camp, kurapli's yurt
- maeli [0x01fcaf] · urshilaku camp, maeli's yurt
- nibani maesa [0x01fc17] · urshilaku camp, wise woman's yurt
- ninirrasour [0x01fc47] · urshilaku camp, shara's yurt
- sakiran [0x01fc68] · urshilaku camp, sakiran's yurt
- senipu [0x01fc8c] · urshilaku camp, ahasour's yurt
- shabinbael [0x01fb74] · @exterior:-4,18
- shallath-piremus [0x01fb72] · @exterior:-4,18
- shara [0x01fc46] · urshilaku camp, shara's yurt
- shimsun [0x01fbe9] · urshilaku camp, shimsun's yurt
- sul-matuul [0x023caf] · urshilaku camp, ashkhan's yurt
- tussurradad [0x01fb73] · @exterior:-4,18
- yen [0x01fc69] · urshilaku camp, sakiran's yurt
- zabamund [0x01fcdc] · urshilaku camp, zabamund's yurt

### Общее или неоднозначное жильё

- urshilaku camp, ahasour's yurt · ahasour, senipu
- urshilaku camp, ashkhan's yurt · sul-matuul
- urshilaku camp, sakiran's yurt · sakiran, yen
- urshilaku camp, shara's yurt · ninirrasour, shara
- urshilaku camp, wise woman's yurt · nibani maesa

### Полог юрты — исходный доступ до разбора

- urshilaku camp, kurapli's yurt · kurapli
- urshilaku camp, maeli's yurt · maeli
- urshilaku camp, shimsun's yurt · shimsun
- urshilaku camp, zabamund's yurt · zabamund
- urshilaku camp, zanummu's yurt · zanummu

## uvirith's grave

### Общее или неоднозначное жильё

- tel uvirith, arelas' house · farena arelas
- tel uvirith, menas' house · gorven menas
- tel uvirith, omavel's house · tunila omavel
- tel uvirith, seleth's house · hlendrisa seleth

### Постройка Великого дома зависит от квеста

- farena arelas [0x076113] · tel uvirith, arelas' house · strongholdservices
- gashnakh gra-mughol [0x06c7ea] · @exterior:10,1 · strong_foreman
- gorven menas [0x076189] · tel uvirith, menas' house · strongholdservices
- hlendrisa seleth [0x043721] · tel uvirith, seleth's house · strongholdservices
- reynel uvirith [0x076110] · tel uvirith, tower lower · reyneluvirithscript
- tunila omavel [0x07620a] · tel uvirith, omavel's house · strongholdservices

### Тело или изначально мёртвый NPC

- dead de female [0x06c36a] · tel uvirith, tower dungeon

## valenvaryon

### Общее или неоднозначное жильё

- valenvaryon, durz's hut · durz gro-olor, ogrumbu gro-bugarn
- valenvaryon, gashna's hut · gashna gro-mogduk
- valenvaryon, lambug's hut · lambug gra-lurn
- valenvaryon, lurog's hut · grat gra-sharolg, lurog gro-khagdum
- valenvaryon, umug's hut · snaglak gro-yak, umug gro-mashnar

### Особая, закрытая или боевая зона

- abelle chriditte [0x063315] · valenvaryon, propylon chamber
- bumbub gro-murgol [0x01ceab] · @exterior:-1,18
- durz gro-olor [0x01cf40] · valenvaryon, durz's hut
- gashna gro-mogduk [0x01cf7d] · valenvaryon, gashna's hut
- grat gra-sharolg [0x01ced3] · valenvaryon, lurog's hut
- kharzug gra-gat [0x01cea9] · @exterior:-1,18
- lambug gra-lurn [0x01cf8e] · valenvaryon, lambug's hut
- lurog gro-khagdum [0x01cf0d] · valenvaryon, lurog's hut
- ogrumbu gro-bugarn [0x01cf41] · valenvaryon, durz's hut
- snaglak gro-yak [0x01cf17] · valenvaryon, umug's hut
- umug gro-mashnar [0x01cf16] · valenvaryon, umug's hut
- urzul gra-agum [0x01ceac] · @exterior:-1,18
- yadba gro-khash [0x01cead] · @exterior:-1,18
- yam gro-muzgur [0x01ceaa] · @exterior:-1,18

## vivec

### Враждебное поведение

- drarel andus [0x063d92] · vivec, ralen tilvur: smith · drarelandusscript · INFO 15281212124376277 · INFO 2972026294916613493 · Startup
- dreamer_f_01 [0x026d7c] · vivec, st. delyn canal north-two
- dreamer_talker [0x048b77] · vivec, st. delyn canal north-two
- ordinator wander_ilpe_1 [0x075d35] · vivec, arena storage · sapriusattack · INFO 10909327311897330757
- ordinator wander_ilpe_2 [0x075d36] · vivec, arena storage · sapriusattack · INFO 10909327311897330757

### Доступна только исходная точка

- tarvyn faren [0x061737] · street

### Исходный дневной AI, обычный ночлег

- alvura othrenim [0x04649e] · vivec, arena waistworks · sleeperscript
- arvela falas [0x03afd9] · vivec, st. olms haunted manor
- brethas deras [0x0314e9] · vivec, elven nations cornerclub · brerasscript
- cassius olcinius [0x075e7b] · vivec, st. delyn plaza · cassiusscript
- crassius curio [0x03115f] · vivec, curio manor · crassiusscript
- dals sadri [0x03f626] · vivec, telvanni tower
- dram bero [0x03afd7] · vivec, st. olms haunted manor · bill_mt_writbero
- duvianus platorius [0x04800a] · vivec, st. olms waistworks
- edryno arethi [0x06b742] · vivec, hlaalu edryno arethi's house · edrynoarethiscript
- ennbjof [0x031bf0] · vivec, the lizard's head · disableennbjof
- eno hlaalu [0x03b286] · vivec, arena hidden area · enohlaaluscript
- eralane hledas [0x027017] · vivec, st. olms canal north-one · sleeperscript
- eraldil [0x06b8a3] · vivec, hlaalu waistworks · nolore
- ethal seloth [0x031d3a] · vivec, temporary telvanni housing · bill_mt_writvendu2
- ethys savil [0x0352fd] · vivec, black shalk cornerclub · racistsafe
- favel gobor [0x0352fe] · vivec, black shalk cornerclub · racistsafe
- feruren oran [0x041ba1] · vivec, elven nations cornerclub · bill_mt_writoran
- gadayn andarys [0x031680] · vivec, hlaalu general goods · gadaynscript
- garding [0x03afda] · vivec, st. olms haunted manor · gardingscript
- glathel [0x06b8a2] · vivec, elven nations cornerclub · nolore
- guril retheran [0x02e0cc] · vivec, the flowers of gold · bill_mt_writguril
- huleeya [0x035300] · vivec, black shalk cornerclub · huleeyafollow
- idroso vendu [0x031d3b] · vivec, temporary telvanni housing · bill_mt_writvendu
- j'dhannar [0x0437b2] · vivec, st. olms canalworks · nolore
- jobasha [0x03541a] · vivec, jobasha's rare books · jobashascript
- lorbumol gro-aglakh [0x0348f0] · vivec, guild of fighters · lorbumolscript
- manara othan [0x031bee] · vivec, the lizard's head · pub_vivec_lizard
- marcel maurard [0x070572] · vivec, foreign quarter lower waistworks · nolore
- mavon drenim [0x041ba2] · vivec, telvanni tower · bill_mt_writmavon
- mehra milo [0x04800b] · vivec, library of vivec · mehramiloscript
- nelmil hler [0x046455] · vivec, redoran waistworks · sleeperscript
- omesu hlarys [0x03afd8] · vivec, st. olms haunted manor
- ralen tilvur [0x0616d3] · vivec, ralen tilvur: smith · ralentilvurscript
- raril giral [0x0352fb] · vivec, black shalk cornerclub · pub_vivec_black
- relur faryon [0x046485] · vivec, hlaalu canalworks · sleeperscript
- rothis nethan [0x02e0ce] · vivec, the flowers of gold · rothisscript
- salora salobar [0x03f627] · vivec, telvanni tower
- saprius entius [0x048bc1] · vivec, arena storage · sapriusscript
- sjoring hard-heart [0x0348ef] · vivec, guild of fighters · sjoringscript
- sorosi radobar [0x02e0cb] · vivec, the flowers of gold · pub_vivec_flower
- stacey [0x04190f] · vivec, simine fralinie: bookseller · staceyscript
- tarvyn faren [0x061737] · @exterior:3,-9 · tarvynfollow
- tiram gadar [0x0347be] · vivec, guild of mages
- toris saren [0x02df9d] · vivec, saren manor · bill_mt_writsaren
- trebonius artorius [0x046438] · vivec, guild of mages · treboniusscript
- tsrazami [0x071d53] · vivec, foreign quarter plaza
- urven davor [0x0352fc] · vivec, black shalk cornerclub · racistsafe
- vivyne andrano [0x03f5dd] · vivec, st. delyn waistworks · sleeperscript
- yngling half-troll [0x057e0d] · vivec, st. olms yngling manor · ynglingscript

### Лавка с жильцами или другими пользователями входа

- vivec, ralen tilvur: smith · drarel andus

### Не определён единственный торговец лавки

- vivec, simine fralinie: bookseller

### Нет подтверждённого маршрута в общественный зал

- adrusu rothrano [0x034fc8] · vivec, canon offices
- balver sarethan [0x034e41] · vivec, library of vivec
- elam andas [0x035117] · vivec, office of the watch
- mehra milo [0x04800b] · vivec, library of vivec
- nalmila thelas [0x03505d] · vivec, ordinator barracks
- nedeni tenim [0x03505e] · vivec, ordinator barracks
- nervana verelas [0x03505a] · vivec, ordinator barracks
- nevil malvayn [0x034ffe] · vivec, canon quarters
- rogdul gro-bularz [0x03b28a] · vivec, arena hidden area
- serul dathren [0x03b289] · vivec, arena hidden area
- tarer braryn [0x035118] · vivec, office of the watch
- taros dral [0x050cb6] · vivec, arena hidden area
- ulmesi baryon [0x03b288] · vivec, arena hidden area
- urandile selandas [0x044cae] · vivec, hlaalu records
- valvosa maryon [0x044caf] · vivec, hlaalu records
- velms sadryon [0x034e42] · vivec, library of vivec

### Ночлег без однозначной личной кровати

- adaves therayn [0x048008] · vivec, st. olms waistworks
- adrusu rothrano [0x034fc8] · vivec, canon offices
- alarvyne indalas [0x02c2b1] · vivec, st. delyn glassworker's hall
- aldyne arenim [0x048009] · vivec, st. olms waistworks
- alvela saram [0x04843a] · @exterior:3,-13
- alvura othrenim [0x04649e] · vivec, arena waistworks
- arantamo [0x041910] · vivec, simine fralinie: bookseller
- arns saren [0x02df7b] · vivec, saren manor
- aron andaren [0x03f57a] · @exterior:5,-11
- artisa arelas [0x02c368] · vivec, the abbey of st. delyn the wise
- arvama rathri [0x0314e8] · vivec, elven nations cornerclub
- arvela falas [0x03afd9] · vivec, st. olms haunted manor
- arvyn llerayn [0x031bef] · vivec, the lizard's head
- audenian valius [0x031e14] · vivec, telvanni enchanter
- avoni dren [0x07211e] · vivec, telvanni plaza
- badbog gra-shug [0x02c1cb] · vivec, st. delyn potter's hall
- baissa [0x034b68] · vivec, foreign quarter upper waistworks
- balen andrano [0x02e202] · vivec, redoran trader
- balen sedrethi [0x031160] · vivec, curio manor
- balver sarethan [0x034e41] · vivec, library of vivec
- bashag gro-snagdu [0x0348f3] · vivec, guild of fighters
- baurin [0x0348f2] · vivec, guild of fighters
- belos falos [0x031395] · vivec, no name club
- bervyn lleryn [0x03f6df] · vivec, st. olms waistworks
- bradil elarven [0x02c2f8] · vivec, st. delyn glassworker's hall
- brathus dals [0x031394] · vivec, no name club
- brethas deras [0x0314e9] · vivec, elven nations cornerclub
- brevosi indalen [0x071ed9] · vivec, redoran plaza
- brildraso nethan [0x02e368] · vivec, redoran scout & drillmaster
- bronosa nedalor [0x031163] · vivec, curio manor
- busheeus [0x072050] · vivec, st. olms plaza
- cassius olcinius [0x075e7b] · vivec, st. delyn plaza
- chalone [0x071d54] · vivec, foreign quarter plaza
- ciel nestal [0x03f62b] · vivec, telvanni tower
- cirges adrard [0x03f629] · vivec, telvanni tower
- cirwedh [0x03f62a] · vivec, telvanni tower
- craeita jullalian [0x0347ba] · vivec, guild of mages
- crassius curio [0x03115f] · vivec, curio manor
- dals sadri [0x03f626] · vivec, telvanni tower
- danasi ralen [0x02dfb0] · vivec, saren manor
- danso indules [0x0420e5] · @exterior:4,-13
- daroso sethri [0x03afcc] · @exterior:3,-11
- dedaenc [0x076433] · vivec, st. delyn plaza
- deldasa thirandus [0x072120] · vivec, telvanni plaza
- delmene helas [0x075d47] · vivec, hall of wisdom
- delmus rurvyn [0x075e7d] · vivec, st. delyn plaza
- deras girando [0x046948] · vivec, st. delyn waistworks
- dileno lloran [0x034aeb] · vivec, high fane
- dolsa gilvani [0x02c1c9] · vivec, st. delyn potter's hall
- dolyn rols [0x02c1cd] · vivec, st. delyn potter's hall
- domalen [0x071d52] · vivec, foreign quarter plaza
- dram bero [0x03afd7] · vivec, st. olms haunted manor
- drelayn dredayn [0x02c362] · vivec, the abbey of st. delyn the wise
- drelis ondyn [0x02c1c8] · vivec, st. delyn potter's hall
- dro'barri [0x075e79] · vivec, st. delyn plaza
- drulvan rindo [0x071df3] · vivec, hlaalu plaza
- drurile valaai [0x02c2f7] · vivec, st. delyn glassworker's hall
- duvianus platorius [0x04800a] · vivec, st. olms waistworks
- edryno arethi [0x06b742] · vivec, hlaalu edryno arethi's house
- elam andas [0x035117] · vivec, office of the watch
- eldrar fathyron [0x03f68a] · vivec, telvanni canalworks
- elethus tobor [0x02c1ca] · vivec, st. delyn potter's hall
- elmera verethi [0x02c2b3] · vivec, st. delyn glassworker's hall
- elms llervu [0x063e83] · vivec, redoran waistworks
- elo arethan [0x0312ab] · vivec, hlaalu waistworks
- eloroth [0x0312ac] · vivec, hlaalu waistworks
- endryn llethan [0x034aea] · vivec, high fane
- endul rothandus [0x04694e] · vivec, telvanni waistworks
- ennbjof [0x031bf0] · vivec, the lizard's head
- eno hlaalu [0x03b286] · vivec, arena hidden area
- eraldil [0x06b8a3] · vivec, hlaalu waistworks
- erirvase drinith [0x03b179] · vivec, hlaalu temple
- eris telas [0x034aee] · vivec, high fane
- ethal seloth [0x031d3a] · vivec, temporary telvanni housing
- ethys savil [0x0352fd] · vivec, black shalk cornerclub
- falso sadrys [0x07204c] · vivec, st. olms plaza
- faralenu henim [0x02c359] · vivec, the abbey of st. delyn the wise
- farmin [0x04649b] · vivec, arena waistworks
- fasele viralaine [0x071df5] · vivec, hlaalu plaza
- faulgor [0x03f598] · vivec, st. olms yngling manor
- favani faryon [0x04694d] · vivec, telvanni waistworks
- favel gobor [0x0352fe] · vivec, black shalk cornerclub
- faven arns [0x075e78] · vivec, st. delyn plaza
- favise selaren [0x071d51] · vivec, foreign quarter plaza
- fedura sethan [0x03b040] · vivec, st. olms farmers and laborers hall
- felvos droryn [0x0352ff] · vivec, black shalk cornerclub
- fendel hlaren [0x031ce7] · vivec, hlaren residence
- ferarilie riscel [0x03f62d] · vivec, telvanni tower
- feruren oran [0x041ba1] · vivec, elven nations cornerclub
- fevasa saryon [0x02f4a8] · @exterior:3,-9
- forvse nerethi [0x031161] · vivec, curio manor
- galviso heran [0x02dea8] · vivec, dralor manor
- garding [0x03afda] · vivec, st. olms haunted manor
- garyne uvenim [0x034ffd] · vivec, canon quarters
- gilan daynes [0x031391] · vivec, no name club
- ginadura andrethi [0x07204e] · vivec, st. olms plaza
- gindas ildram [0x03b03f] · vivec, st. olms farmers and laborers hall
- girvani sedas [0x07204f] · vivec, st. olms plaza
- glathel [0x06b8a2] · vivec, elven nations cornerclub
- gols nilvon [0x02c363] · vivec, the abbey of st. delyn the wise
- golveso senim [0x063e87] · vivec, telvanni waistworks
- golvyni faryon [0x02706e] · vivec, st. olms canal north-two
- gomeso sarano [0x02c1cc] · vivec, st. delyn potter's hall
- gonk gra-gurub [0x031d38] · vivec, temporary telvanni housing
- gurag gro-yarzol [0x053440] · vivec, hlaalu temple
- guril retheran [0x02e0cc] · vivec, the flowers of gold
- hlaroi faryon [0x02706d] · vivec, st. olms canal north-two
- hlavora sadas [0x03b0d1] · vivec, redoran records
- hlenil neladren [0x031162] · vivec, curio manor
- huleeya [0x035300] · vivec, black shalk cornerclub
- hylf the harrier [0x035301] · vivec, black shalk cornerclub
- idonea munia [0x034b67] · vivec, foreign quarter upper waistworks
- idroso vendu [0x031d3b] · vivec, temporary telvanni housing
- ienase relnim [0x02c872] · vivec, st. olms upper north-two
- inera faryon [0x02706a] · vivec, st. olms canal north-two
- j'dhannar [0x0437b2] · vivec, st. olms canalworks
- janand maulinie [0x0347bd] · vivec, guild of mages
- kalorter [0x031ce8] · vivec, hlaren residence
- landa [0x07211d] · vivec, telvanni plaza
- letreius muco [0x075477] · vivec, foreign quarter canalworks
- llaalamu sathren [0x03b178] · vivec, hlaalu temple
- llandris thirandus [0x065156] · vivec, high fane
- llavesa drom [0x031397] · vivec, no name club
- lliram alvor [0x031393] · vivec, no name club
- llonas felder [0x02c367] · vivec, the abbey of st. delyn the wise
- lorbumol gro-aglakh [0x0348f0] · vivec, guild of fighters
- maesa gabinia [0x031bf1] · vivec, the lizard's head
- malven romori [0x0347bc] · vivec, guild of mages
- marcel maurard [0x070572] · vivec, foreign quarter lower waistworks
- mavon drenim [0x041ba2] · vivec, telvanni tower
- mehra milo [0x04800b] · vivec, library of vivec
- melie frenck [0x03b51c] · vivec, telvanni temple
- melvure rindu [0x034dea] · vivec, hall of justice
- mevil molor [0x03b335] · vivec, arena fighters training
- mevure hlen [0x02c8e3] · vivec, st. olms tailors and dyers hall
- midar aravel [0x075d46] · vivec, hall of wisdom
- miner_01 [0x041a73] · hawia egg mine
- miner_03 [0x041a74] · hawia egg mine
- minglos [0x02e366] · vivec, redoran scout & drillmaster
- moroni uvelas [0x03afed] · vivec, st. olms brewers and fishmongers hall
- nalami veleth [0x046437] · @exterior:2,-11
- nalasa sarothren [0x0314e7] · vivec, elven nations cornerclub
- nalis gals [0x03f6e0] · vivec, st. olms waistworks
- nalmila thelas [0x03505d] · vivec, ordinator barracks
- nannithon [0x031d39] · vivec, temporary telvanni housing
- nar gro-shagramph [0x072424] · vivec, hlaalu plaza
- nedeni tenim [0x03505e] · vivec, ordinator barracks
- nelmil hler [0x046455] · vivec, redoran waistworks
- nervana verelas [0x03505a] · vivec, ordinator barracks
- nevil malvayn [0x034ffe] · vivec, canon quarters
- nevos urns [0x031398] · vivec, no name club
- nivos drivam [0x03f59a] · vivec, st. olms tanners and miners hall
- noldrasi bedas [0x03f59b] · vivec, st. olms tanners and miners hall
- omesu hlarys [0x03afd8] · vivec, st. olms haunted manor
- orvona vadryon [0x02c361] · vivec, the abbey of st. delyn the wise
- raig [0x0348f1] · vivec, guild of fighters
- ralen tilvur [0x0616d3] · vivec, ralen tilvur: smith
- rarvela teran [0x031392] · vivec, no name club
- rathal barus [0x02c2b2] · vivec, st. delyn glassworker's hall
- rathyne thirano [0x03b0d2] · vivec, redoran records
- relms gilvilo [0x03b096] · vivec, redoran temple shrine
- relur faryon [0x046485] · vivec, hlaalu canalworks
- relvese velni [0x03afee] · vivec, st. olms brewers and fishmongers hall
- rilos delms [0x02c1ce] · vivec, st. delyn potter's hall
- rirnas athren [0x03b177] · vivec, hlaalu temple
- rogdul gro-bularz [0x03b28a] · vivec, arena hidden area
- rolasa oren [0x034b66] · vivec, foreign quarter upper waistworks
- rothis nethan [0x02e0ce] · vivec, the flowers of gold
- salora salobar [0x03f627] · vivec, telvanni tower
- saprius entius [0x048bc1] · vivec, arena storage
- saruse hloran [0x071ed7] · vivec, redoran plaza
- satheri rothandus [0x02c2f6] · vivec, st. delyn glassworker's hall
- savard [0x02e249] · vivec, redoran smith
- seanwen [0x03b334] · vivec, arena fighters training
- senyndie [0x03b3c1] · vivec, arena fighters quarters
- serul dathren [0x03b289] · vivec, arena hidden area
- seryn othralen [0x046498] · vivec, foreign quarter lower waistworks
- sevisa teran [0x048007] · vivec, st. olms canalworks
- sevyni saryon [0x063e2d] · vivec, foreign quarter lower waistworks
- shagar gra-snagarz [0x03f597] · vivec, st. olms yngling manor
- silius fulcinius [0x03f62c] · vivec, telvanni tower
- simine fralinie [0x041911] · vivec, simine fralinie: bookseller
- sirilonwe [0x0347bb] · vivec, guild of mages
- sovali uvayn [0x0314e6] · vivec, elven nations cornerclub
- stacey [0x04190f] · vivec, simine fralinie: bookseller
- star [0x03f596] · vivec, st. olms yngling manor
- tadas llendu [0x031da8] · vivec, telvanni upper storage
- talis drurel [0x02e0cd] · vivec, the flowers of gold
- tarani dralno [0x075e7c] · vivec, st. delyn plaza
- tarer braryn [0x035118] · vivec, office of the watch
- taros dral [0x050cb6] · vivec, arena hidden area
- tarvyn faren [0x061737] · @exterior:3,-9
- tedur hlarar [0x071eda] · vivec, redoran plaza
- tenaru romoren [0x071ed6] · vivec, redoran plaza
- tendren hlervu [0x072121] · vivec, telvanni plaza
- tholer saryoni [0x034ae9] · vivec, high fane
- thoryn samori [0x02dfaf] · vivec, saren manor
- tiram gadar [0x0347be] · vivec, guild of mages
- tirele aralas [0x02c8e5] · vivec, st. olms tailors and dyers hall
- tolmera relenim [0x03f628] · vivec, telvanni tower
- toris saren [0x02df9d] · vivec, saren manor
- traldrisa tervayn [0x031396] · vivec, no name club
- trebonius artorius [0x046438] · vivec, guild of mages
- tsrazami [0x071d53] · vivec, foreign quarter plaza
- tumsa darethi [0x071df4] · vivec, hlaalu plaza
- ulmesi baryon [0x03b288] · vivec, arena hidden area
- ultis salam [0x03b3c2] · vivec, arena fighters quarters
- ulveni daram [0x046452] · vivec, redoran waistworks
- ulyno uvirith [0x02e367] · vivec, redoran scout & drillmaster
- urandile selandas [0x044cae] · vivec, hlaalu records
- urven davor [0x0352fc] · vivec, black shalk cornerclub
- uthrel sarys [0x02dea9] · vivec, dralor manor
- valvosa maryon [0x044caf] · vivec, hlaalu records
- vaval selas [0x03afdc] · vivec, st. olms temple
- vedran balen [0x063e16] · @exterior:2,-11
- velms sadryon [0x034e42] · vivec, library of vivec
- vivyne andrano [0x03f5dd] · vivec, st. delyn waistworks

### Общее или неоднозначное жильё

- vivec, hlaalu edryno arethi's house · bratheru oran, edryno arethi

### Особая, закрытая или боевая зона

- addhiranirr [0x048006] · vivec, st. olms underworks · nolore
- andalin hardil [0x05d981] · ministry of truth, hall of processing · исходный пакет движения
- arven nalyn [0x03b55d] · vivec, hlaalu ancestral vaults
- baren alen [0x0317fd] · vivec, hlaalu vaults · barenalenscript
- brelo athelvis [0x05d980] · ministry of truth, hall of processing · исходный пакет движения
- brerayne raloran [0x035166] · vivec, hall of justice secret library
- broris fals [0x03b55c] · vivec, hlaalu ancestral vaults · исходный пакет движения
- daglin selarar [0x05da6f] · ministry of truth, prison keep · prisonerscript
- dreamer prophet [0x045227] · vivec, foreign quarter underworks · INFO 949528503156242800 · Startup
- dreamer_talker [0x048b78] · vivec, arena underworks
- dreamer_talker [0x048b79] · vivec, hlaalu underworks
- drelse dralor [0x0450aa] · vivec, redoran vaults
- duldrar saren [0x05da71] · ministry of truth, prison keep
- ervas aradil [0x05da73] · ministry of truth, prison keep · исходный пакет движения
- fadren dalis [0x05da70] · ministry of truth, prison keep · исходный пакет движения
- faral retheran [0x02dffe] · vivec, redoran treasury · nolore
- favas nilem [0x05da72] · ministry of truth, prison keep
- femer veralor [0x031944] · vivec, telvanni prison cells · prisonerscript
- frelene acques [0x05343f] · vivec, hlaalu prison cells · freleneacquesscript · INFO 2190347582885856 · Startup
- frizkav brutya [0x05da36] · ministry of truth, holding cells · prisonerscript
- galasa uvayn [0x03173e] · vivec, hlaalu treasury · bill_mt_writgalasa
- garer danoran [0x03173d] · vivec, hlaalu treasury
- grand inquisitor [0x05d97f] · ministry of truth, hall of processing
- gulvilie arinith [0x02be6c] · vivec, st. olms underworks · nolore
- haki [0x02beca] · vivec, st. delyn underworks · nolore
- hyna dorn'ke [0x05da6e] · ministry of truth, prison keep · prisonerscript
- ilden mirel [0x05da37] · ministry of truth, holding cells · prisonerscript
- ilet tistar [0x05d983] · ministry of truth, hall of processing · исходный пакет движения
- mathyn bemis [0x03b55a] · vivec, hlaalu ancestral vaults · bill_mt_writbemis · исходный пакет движения
- miara viake [0x05d984] · ministry of truth, hall of processing · исходный пакет движения
- morusu varen [0x071d0d] · vivec, arena pit
- murkub gro-ushul [0x02be0b] · vivec, foreign quarter underworks
- nurisea selarys [0x03b55b] · vivec, hlaalu ancestral vaults · исходный пакет движения
- ordinator stationary [0x02dff6] · vivec, redoran treasury
- ordinator stationary [0x02dff7] · vivec, redoran treasury
- ordinator stationary [0x02e282] · vivec, redoran prison cells
- ordinator stationary [0x02e284] · vivec, redoran prison cells
- ordinator stationary [0x0317fa] · vivec, hlaalu vaults
- ordinator stationary [0x0317fb] · vivec, hlaalu vaults
- ordinator stationary [0x031942] · vivec, telvanni prison cells
- ordinator stationary [0x031943] · vivec, telvanni prison cells
- ordinator stationary [0x031981] · vivec, telvanni vault
- ordinator stationary [0x07255c] · vivec, hall of justice secret library
- ordinator wander [0x02dff8] · vivec, redoran treasury
- ordinator wander [0x02e283] · vivec, redoran prison cells
- ordinator wander [0x0317fe] · vivec, hlaalu vaults
- ordinator wander [0x031800] · vivec, hlaalu vaults
- ordinator wander [0x031941] · vivec, telvanni prison cells
- ordinator wander [0x031982] · vivec, telvanni vault
- ordinator wander [0x031983] · vivec, telvanni vault
- ordinator wander [0x031984] · vivec, telvanni vault
- ordinator wander [0x03b38f] · vivec, arena holding cells
- ordinator wander [0x03b390] · vivec, arena holding cells
- ordinator wander [0x03f5fd] · vivec, redoran vaults
- ordinator wander [0x03f5fe] · vivec, redoran vaults
- ordinator wander [0x03f5ff] · vivec, redoran vaults
- ordinator wander [0x03f600] · vivec, redoran vaults
- ordinator wander [0x0450ab] · vivec, redoran vaults
- ordinator wander_hp [0x072f32] · vivec, hlaalu prison cells · hlaaluprisonguard
- ordinator_wander_hvault [0x0317ff] · vivec, hlaalu vaults
- ordinator_wander_tvault [0x03f630] · vivec, telvanni vault
- ralyn farothran [0x031782] · vivec, hlaalu prison cells · prisonerscript
- snat gro-ushug [0x071d09] · vivec, arena pit
- tamira vian [0x05d982] · ministry of truth, hall of processing
- tanusea veloth [0x071d0c] · vivec, arena pit · bill_tt_tanusea_veloth · исходный пакет движения
- tenisi lladri [0x0317fc] · vivec, hlaalu vaults · tenisiscript
- trevyn fedos [0x05d985] · ministry of truth, hall of processing · исходный пакет движения
- vilyn rervam [0x071d0a] · vivec, arena pit
- vobend dulfass [0x05da6d] · ministry of truth, prison keep · prisonerscript

### Прилавок требует разметки

- vivec, agrippina herennia: clothier
- vivec, alusaron: smith
- vivec, andilu drothan: alchemist
- vivec, aurane frernis: apothecary
- vivec, jeanne: trader
- vivec, miun-gei: enchanter
- vivec, ralen tilvur: smith

### Рабство, освобождение или заключение

- dro'qanar [0x03f68c] · vivec, telvanni canalworks · slavescript
- el-lurasha [0x03f689] · vivec, telvanni canalworks · slavescript
- inerri [0x03f68d] · vivec, telvanni canalworks · slavescript
- mim-jeen [0x03f68b] · vivec, telvanni canalworks · slavescript
- teegla [0x031bf2] · vivec, the lizard's head · slavescript
- wud-neeus [0x03f68e] · vivec, telvanni canalworks · slavescript

### Тело или изначально мёртвый NPC

- dead imp male_02 [0x06342e] · vivec, arena underworks
- dead orc male_02 [0x0635b4] · vivec, foreign quarter underworks
- nads tharen [0x026e8e] · vivec, st. delyn canal south-two

## vos

### Враждебное поведение

- sur surishpi [0x0430c2] · @exterior:12,13
- yan assinabi [0x0430c1] · @exterior:12,13

### Дом без безопасного маршрута

- dreynos elvul · vos, dreynos elvul's farmhouse
- ienasa radas · vos, ienasa radas's farmhouse
- ulvil llothas · vos, ulvil llothas's farmhouse

### Исходный дневной AI, обычный ночлег

- burcanius varo [0x030dfb] · vos, varo tradehouse · pub_vos_varo

### Ночлег без однозначной личной кровати

- burcanius varo [0x030dfb] · vos, varo tradehouse
- ferise varo [0x0561b4] · vos, varo tradehouse entrance
- hairan mannanalit [0x030dfe] · vos, varo tradehouse
- smokey morth [0x030dfc] · vos, varo tradehouse
- yakin bael [0x075ce4] · vos, vos chapel

### Общее или неоднозначное жильё

- vos, varo tradehouse · burcanius varo, hairan mannanalit, smokey morth

### Частный вход требует проверки

- vos, dreynos elvul's farmhouse · dreynos elvul
- vos, ienasa radas's farmhouse · ienasa radas
- vos, ulvil llothas's farmhouse · ulvil llothas

## yanemus mine

### Доступна только исходная точка

- assallit assunbahanammu [0x03f10b] · yanemus mine
- tubilalk mirathrernenum [0x03f10d] · yanemus mine
- yan-ahhe darirnaddunumm [0x03f10c] · yanemus mine

### Не подтверждено общественное здание для ночлега

- yanemus mine · сохраняется местное ночное занятие

### Нет подтверждённого маршрута в общественный зал

- assallit assunbahanammu [0x03f10b] · yanemus mine
- tubilalk mirathrernenum [0x03f10d] · yanemus mine
- yan-ahhe darirnaddunumm [0x03f10c] · yanemus mine

### Ночлег без однозначной личной кровати

- assallit assunbahanammu [0x03f10b] · yanemus mine
- tubilalk mirathrernenum [0x03f10d] · yanemus mine
- yan-ahhe darirnaddunumm [0x03f10c] · yanemus mine

## yassu mine

### Враждебное поведение

- sorcalin [0x04eb43] · yassu mine

### Не подтверждено общественное здание для ночлега

- yassu mine · сохраняется местное ночное занятие

### Нет подтверждённого маршрута в общественный зал

- brelyna andoril [0x04eb45] · yassu mine
- dolmyn thirelas [0x04eb47] · yassu mine
- gadyni rethan [0x04eb46] · yassu mine
- taluri rothalor [0x04eb44] · yassu mine
- umbacano [0x04eb42] · yassu mine

### Ночлег без однозначной личной кровати

- brelyna andoril [0x04eb45] · yassu mine
- dolmyn thirelas [0x04eb47] · yassu mine
- gadyni rethan [0x04eb46] · yassu mine
- taluri rothalor [0x04eb44] · yassu mine
- umbacano [0x04eb42] · yassu mine

## zainab camp

### Исходный дневной AI, обычный ночлег

- kaushad [0x023cb0] · zainab camp, ashkhan's yurt · kaushadnolore
- sonummu zabamat [0x02f172] · zainab camp, wise woman's yurt · sonummunolore

### Не подтверждено общественное здание для ночлега

- zainab camp · сохраняется местное ночное занятие

### Нет подтверждённого маршрута в общественный зал

- sakulerib [0x063a73] · @exterior:9,10
- zaba [0x063a74] · @exterior:9,10

### Ночлег без однозначной личной кровати

- ababael timsar-dadisun [0x020117] · zainab camp, ababael timsar-dadisun's yurt
- ashibaal [0x0201c1] · zainab camp, ashibaal's yurt
- ashur-dan [0x020251] · zainab camp, ashur-dan's yurt
- kaushad [0x023cb0] · zainab camp, ashkhan's yurt
- minassour [0x0201ea] · zainab camp, minassour's yurt
- patababi [0x02027e] · zainab camp, patababi's yurt
- sakulerib [0x063a73] · @exterior:9,10
- sonummu zabamat [0x02f172] · zainab camp, wise woman's yurt
- tussi [0x020163] · zainab camp, tussi's yurt
- zaba [0x063a74] · @exterior:9,10

### Общее или неоднозначное жильё

- zainab camp, kuda's yurt · владелец не указан
- zainab camp, wise woman's yurt · sonummu zabamat

### Полог юрты — исходный доступ до разбора

- zainab camp, ababael timsar-dadisun's yurt · ababael timsar-dadisun
- zainab camp, ashibaal's yurt · ashibaal
- zainab camp, ashkhan's yurt · kaushad
- zainab camp, ashur-dan's yurt · ashur-dan
- zainab camp, kummu's yurt · kummu
- zainab camp, minassour's yurt · minassour
- zainab camp, patababi's yurt · patababi
- zainab camp, tussi's yurt · tussi

