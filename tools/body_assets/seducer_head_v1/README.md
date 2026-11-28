# Facial foundation / Основа головы

IMPLEMENTED authoring input; native character delivery and final art acceptance
UNTESTED. This is a derivative of the MakeHuman / MPFB core **graphical assets**
under CC0-1.0, not a mesh made entirely from scratch. No addon program logic is
imported. See [provenance](provenance.json) and [official license](MPFB_LICENSE.md),
section C. Base asset release credits Data Collection AB, Joel Palmius and
Jonas Hauquier; the source header is retained in provenance.

`female_head.json` retains original facial topology/UVs and per-face/vertex
provenance after applying the adult female macro and cutting a planar neck.
4354 vertices,4328 polygons, one open50-node neck boundary, no nonmanifold
edges. Eye/teeth/tongue/lash helper meshes and joint markers are guides only.
The character renderer owns scale, fitting to the untouched Robert neck,
ear-tip adjustment, mouth closure, eyebrows, eyes and initial face colors.
Those are separate from the frozen reusable BODY resource.

Rebuild with `tools/extract_cc0_seducer_head.py` from the three explicitly
supplied read-only pinned inputs named in provenance. The tool uses no network
or addon installation and verifies exact output hash. Art settings live in
`tools/body_assets/dark_seducer_frame_fit_v3.json`, not in the imported data.
V3 corrects the head assembly placement against the unchanged BODY cut;
the previous V2 placement and its crooked neck are historical references.

RU: лицевая сетка взята из свободных графических ресурсов MakeHuman, затем
отдельно подогнана для нашего персонажа. Это следует указывать как происхождение
основы. Westly Master Headpack использован только для сравнения внешнего вида;
его модели и текстуры сюда не скопированы. Исходники сторонних модов не менялись.
Игровой экспорт головы, анимация лица, окончательные карты материалов и стык
шеи в нативных анимациях ещё не проверены.
