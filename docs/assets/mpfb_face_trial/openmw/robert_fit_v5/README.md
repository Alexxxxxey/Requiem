# Breton V5 — MakeHuman hairstyle trial / Примерка причёски

2026-11-22 — IMPLEMENTED in the existing optional Visuals head preview.
The exact user-selected [V4 scene](../robert_fit_v4/Breton_Robert_V4.blend)
is the geometric authority. [Current editable scene](Breton_Robert_V5.blend)
contains the whole original figure and packed textures; no MPFB installation
is needed to open it.

RU: Для первой пробы использовано асимметричное каре MakeHuman `bob01`.
Все18 исходных моделей, их вершины, полигоны, матрицы, UV, веса и ключи
`Basis`/`Talk`/`Blink` сохранены точно. Голова и шея не переформованы.
У стыка головы изменены только нормали и цвет материала. Переход оттенков,
особенно на затылке, ещё заметен и не считается исправленным окончательно.
Чёлка закрывает один глаз — так устроена выбранная исходная причёска.
Обычные NPC и тело Visuals не заменяются этой примеркой.

![Blender three-quarter view](portrait_oblique.png)

[Front](portrait_front.png) · [Profile](portrait_profile.png) ·
[Back](portrait_back.png) · [Actual OpenMW front screenshot](native/front_neutral.png).
The portraits are actual Blender renders, not generated concepts. The native
F12 screenshot is unretouched. Hair fringe placement/style is a trial, pending
the user's review; this is not a finished hairstyle roster.

## Source and construction

The graphical source is `bob01` from the official
[MakeHuman CC0 system-assets pack](https://static.makehumancommunity.org/assets/assetpacks/).
Original headers, mesh, UV, RGBA strand map and hashes are retained in
`tools/body_assets/makehuman_bob01`; see its `provenance.json` and the shipped
`THIRD_PARTY_LICENSES/MakeHumanHair.txt`. No vanilla hair was reused.
MHCLO barycentric anchors/dimensional offsets are evaluated on the original
MPFB trial. Corresponding source/V4 skin points fit the hair onto the exact
selected V4. The persisted NPZ contains graphical coordinates, not MPFB code.
Small scalp-clearance corrections affect the hair alone.

Native hair has5,432 UV-split vertices /8,474 triangles, double-sided strand
cards, alpha blending/testing and a2K DXT5 map with12 mip levels. The head
retains its original vertices, UV, triangles, morph/controller/text-key blocks;
only collar normals and the texture path change. Head albedo is baked to2K
DXT1. `headNativeToBlend` in the authoring profile maps native root-space to
the user-selected scene; never refit the head from a different body scene.

## Delivery and checks

Enable existing `RequiemBretonV4Preview.omwaddon` after Visuals and restart.
Use `PlaceAtPC "req_preview_breton_v4" 1 120 0`. The older comparison NPC ID
`req_breton_frame_v1` resolves to the same approved body/head/hair resources.
Existing IDs/file name remain stable; no save migration is supplied.
Exit without saving and disable the optional preview after review.

TESTED:5 focused native/export/source/alpha/record-scope checks;3 existing
hand/foot texture checks;3 existing first-person texture checks; saved Blender
readback of all18 original meshes/UVs/weights/expressions; both new NIFs parse
in OpenMW. The main96-BODY addon and all previous body/FP/DDS resources remain
byte-exact against `production_before.json`. The6 existing ordinary Visuals
record/body/FP/source/manifest checks also pass.

Native TESTED coverage is limited to a frontal neutral view in an isolated
OpenMW0.51 profile using original game data, Visuals and the staged preview.
Hair renders with strand transparency; automatic blink was observed in the
live view. `native/review.log` accompanies the raw F12 image. The fixture has
unrelated missing snow/blizzard meshes; no new head/hair resource errors were
reported. The game closed during the later view sequence, so no V5 native
back/turn/talking/warm/cool coverage is claimed. Previous V4 speech/turn tests
are historical; byte-exact morph retention does not replace native V5 review.

KNOWN ISSUE: visible skin/shading boundary at the neck/nape, occasional angular
strand silhouettes and source-map detail. UNTESTED: complete native speech,
head turns, other lighting, helmets/armor, normal-save replay, crowd performance
and final appearance acceptance. No ordinary NPC head replacement is enabled.

## Rebuild

Use the project's asset Python with NumPy/SciPy/Pillow, and Blender4.5 LTS:

```sh
python tools/prepare_makehuman_hair.py --asset tools/body_assets/makehuman_bob01/bob01.obj --controls tools/body_assets/breton_mh_hair_controls_v4.npz --output docs/assets/mpfb_face_trial/openmw/robert_fit_v5/makehuman_bob01_fit.json
blender --background --python tools/review_breton_head_blender.py -- --profile tools/body_assets/breton_head_finish_v5.json
blender --background --python tools/verify_breton_head_blender.py
python tools/build_breton_head_finish.py --output /tmp/requiem-breton-v5-stage
python tools/test_breton_head_finish.py --component /tmp/requiem-breton-v5-stage
```

The builder stages five preview files; it never edits the selected V4 or
installed third-party sources. Art settings live in
`tools/body_assets/breton_head_finish_v5.json`; no balance values changed.
