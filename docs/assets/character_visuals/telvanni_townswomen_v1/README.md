# Telvanni townswomen — ordinary civilian clothes

2026-11-17. DECIDED scope: explore Telvanni clothing for ordinary townspeople,
continuing the female Body3 studies; mage robes are outside this task.
IMPLEMENTED / 2D DRAFT: three full-color front/rear sheets, built-in image_gen.
No garment, palette, occupation assignment or distribution is approved.

- [Т1 — Повседневная одежда / Everyday clothes](telvanni_everyday.png): short
  clay-brown jacket, offset oval fasteners, rounded hems, narrow belt, moss-grey
  calf-length skirt and simple closed leather shoes.
- [Т2 — Ремесленница / Craftswoman](telvanni_artisan.png): pale work shirt,
  curved offset closure, rolled sleeves, loose dark trousers, washable rounded
  apron with a pocket and closed shoes.
- [Т3 — Выходное платье / Modest best dress](telvanni_good_dress.png): dusty
  blue-green calf-length dress, short umber waistcoat/jacket, petal-like cloth
  overlaps, restrained seam stitching/resin-clasp proposal and flat shoes.
- [Exact prompts, caption edit and source/output provenance](prompts.json).
- [Image hashes and dimensions](manifest.json).

Direction under review: shaped/sewn urban tailoring, slightly offset fastenings,
curved seams/panels, narrow belts and understated edging. Ordinary fabric,
practical movement allowance and modest decoration; the third outfit is a
townswoman's tidier best clothes, not noble regalia. No mage costume or robe,
armor, glowing symbols, mushroom hats or Ashlander-style geometric sashes.

The [original game book](https://resdayn.sevenseacat.net/books/bk_great_houses)
mentions Telvanni craftsmen/commoners and organic mushroom settlements. Curved
urban garment construction is an artistic inference from that setting, not an
established canonical dress code or proof that every inhabitant belongs to the
House. The exact cuts and fabric colors remain proposals.

TESTED / visual QA only: six complete front/rear figures, Russian titles/view
captions, distinct everyday/work/best-dress silhouettes, opaque coverage,
closed flat footwear and no mage equipment. Corrected malformed T1 material
labels through a text-only image_gen edit; the earlier T1 source/prompt is
preserved in provenance. Exact seam/fastener/pocket construction, cloth ease
and sitting/walking/native fit remain UNTESTED. No existing body/underwear/armor
or Ashlander/prisoner art, native models, NPC wardrobes, equipment distribution,
installed game, balance, dependency or save changes.

## Ракурсы для моделирования

| Комплект | Дополнительные ракурсы | Детали для моделирования |
|---|---|---|
| [Т1 · анфас и спинка](telvanni_everyday.png) | [Профиль и детали](telvanni_everyday_construction.png) | Криволинейный борт куртки, край укороченного рукава и закрытый нижний слой юбки под запахом. |
| [Т2 · анфас и спинка](telvanni_artisan.png) | [Профиль и детали](telvanni_artisan_construction.png) | Смещённая застёжка рубахи, подкат рукава, закруглённый край фартука над брюками. |
| [Т3 · анфас и спинка](telvanni_good_dress.png) | [Профиль и детали](telvanni_good_dress_construction.png) | Стык жилета с рукавом платья, нижние края жилета и перекрытие лепестковых полотнищ юбки. |

Исходный лист задаёт силуэт, положение застёжек и рисунок отделки. На дополнительных листах показан предлагаемый способ завернуть кромку и соединить слои в местах, скрытых на исходнике.
