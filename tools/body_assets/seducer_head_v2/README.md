# Facial foundation V2 / Основа головы V2

IMPLEMENTED authoring input for the V4 Dark Seducer candidate. Final art
acceptance, native delivery and native animation checks remain UNTESTED.

This reuses the same pinned MakeHuman / MPFB **graphical assets**, adult
female-young additive macro at 1.0, source commit and CC0-1.0 license as
[V1](../seducer_head_v1/README.md). See the retained
[official license](../seducer_head_v1/MPFB_LICENSE.md), section C, and the
V2 [source receipt](head_provenance.json) for input URLs, hashes and credits.
The source header credits Data Collection AB, Joel Palmius and Jonas Hauquier.
No addon program logic is imported and no external assets are changed.

`female_head.json` uses a new planar neck cut at source Y
`5.720271444177964` (approximately `5.720271444178`), giving 4,233 vertices,
4,208 polygons and one open 48-node neck boundary. The extraction retains
per-corner UVs, source-face provenance and original/edge-interpolated vertex
provenance. Source coordinates remain X horizontal, Y up, Z front. This is a
re-cut of the same facial foundation, not a newly sculpted face or a new body.

Reproduce from the three read-only pinned inputs listed in the receipt:

```sh
python3 tools/extract_cc0_seducer_head.py \
  --source-dir /path/to/mpfb-source \
  --output-dir /path/to/owned-head-v2 \
  --neck-cut-y 5.720271444177964
```

The current consumer is
`tools/body_assets/dark_seducer_frame_fit_v4.json`. The renderer owns head
scale, placement, the fitted lower-neck transition and character presentation;
these are separate from this reusable source mesh. The minimal Robert BODY
resource and its skeleton remain frozen. This authoring input does not install
a native head, replace any race/NPC or certify game animation compatibility.
Helper meshes and joint markers remain placement guides.

RU: V2 сохраняет ту же свободную основу MakeHuman, макро и лицевую топологию,
что V1; изменена высота плоского среза шеи. UV и происхождение граней/вершин
сохранены. Westly Master Headpack служил только ориентиром внешнего вида:
его модели, текстуры и другие данные сюда не копировались. Подгонка собственной
шеи в кандидате V4 не изменяет зафиксированное тело Robert или скелет.
Игровой экспорт и результат в нативных анимациях ещё не проверены.
