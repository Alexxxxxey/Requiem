# Грудная клетка без объёма груди / Ribcage-only study

2026-11-18 — IMPLEMENTED STUDY / bounded static checks TESTED.
The user rejected the previous chest and requests a clean ribcage first, then
new breast volume based on the selected concepts. This is that first stage,
not final anatomy or a game-ready body. **No final new breast volume yet.**

[Four actual 3D views](ribcage_study_four_views.png): front, oblique, profile and
back. Upper underwear is hidden only for inspection. In profile only the nearest
arm is hidden to expose the ribcage; the circular shoulder closure cap is a
source part surface, not a new hole. No image inpainting, redrawing or anatomy
cleanup: only uniform resize/layout. [Sheet recipe](ribcage_study_sheet_recipe.json).

RU: Старые выпуклости и нижняя складка груди удалены. Передняя поверхность
грудной клетки построена по новым симметричным сечениям. Плечевые/подмышечные
стыки и переход шеи остаются черновыми. Эти изображения — проверка основы,
а не утверждённая анатомия. В игре новая основа пока не установлена.

EN: Old breast mounds and underfold removed, anterior thorax reconstructed from
prescribed symmetric sections. Shoulder/armpit and neck transitions remain
rough. These views review the foundation; they do not accept final anatomy.
This study is not installed in the game.

- [Editable direct-mesh BLEND](ribcage_study.blend), [body data](body.json).
  No shape keys or armature deformation in these diagnostic renders. Target
  normals are supplied once, without deformation through the old Robert Basis.
- [Central art profile](../../../../../tools/body_assets/female_fit_ribcage_study_v1.json),
  [builder](../../../../../tools/build_requiem_ribcage_study.py). Reuses the common
  non-chest body morph, with old lowering/projection/RBF disabled. Source
  topology/UV/weights/bones retained; Robert/Moranar attribution still applies.
- [Static geometry receipt](geometry_review.json):642 full-core triangles have
  consistent orientation and zero strict chart overlaps (2122 broad-phase pairs);
  mirrored/seam error below0.00002 native units. No zero-area triangles produced.
  These bounded chart checks do not certify every outer transition or animation.
- [Render receipt](ribcage_study_report.json): all17 target meshes read back with
  position errors below0.000005 native units, no shape keys/modifiers. Chest0
  supplied-normal readback differs at most0.022 degrees. The inherited duplicate
  pelvis face gives a separate Groin0 normal exception; no blanket normal/PBR
  quality claim. Projection is a surface operation: the volume-field Jacobian
  constraint from the older body morph is not a final-study test.

UNTESTED: user anatomy acceptance, native export/weights/animation, final skin,
clothing/armor refit and complete shoulder/neck cleanup. No NIF/native files
are written by this builder. The optional test race still uses the rejected
[revision8 resource](../native_review/README.md). [Rebuild commands](../../../../DEVELOPMENT.md).
