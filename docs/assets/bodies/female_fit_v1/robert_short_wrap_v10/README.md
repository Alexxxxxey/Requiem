# Short outer wrap V10 / Примерка короткой наружной намотки

**REJECTED / HISTORICAL — 2026-11-21.** The user requests returning to V9.
This exterior-wrap trial is not a pending delivery candidate. Keep it only
as historical evidence. [Current V9 model and status](../robert_compact_linen_v9/README.md).

**Отклонено:** вернулись к V9 без наружной юбки. Эта проба не используется.

2026-11-21. DECIDED / IMPLEMENTED TRIAL / KNOWN ISSUE. **Not activated in
production Visuals. V9 remains installed.** Geometry/preservation checks pass;
motion art acceptance fails. Do not describe this model as animation-safe.

Поверх нынешнего белья добавлены короткие переднее и заднее полотнища с
нахлёстом по бокам, примерно до отмеченной линии. Весь V9 сохранён под ними.
Стоя силуэт выглядит цельнее, но при сидении и подъёме с кровати наружная
ткань всё ещё пересекается с телом. Короткая длина сама по себе проблему
не устранила. Поэтому примерка сохранена отдельно, без замены текущего мода.

- [V9 versus trial](lower_comparison.png), [trial front/back](lower_front_back.png).
- [Visible motion problems](motion_issues.png), [sitting](model_review/after_sit_oblique.png),
  [wide stride](model_review/after_wide_stride_oblique.png),
  [bed rise](model_review/after_bed_prone_side_rise65_oblique.png).
- [Editable packed Blender model](model_review/compact_linen_review.blend).
  Current trial has19 native parts; hide the two `Tri Groin 1 Requiem Short`
  objects to see the exact retained V9 beneath them. The hidden previous
  collection contains the17-part V9 assembly. Two bed snapshots are also saved.
- [Native front](native/player_front.png), [back](native/player_back.png),
  [closeup](native/player_hip_front.png), [native scope](native_review_receipt.json).
- [Checks and limitations](checks_status.json), [native preservation](trial_native_assembly.json),
  [closed geometry](panel_geometry.json), [motion diagnostics](panel_motion.json),
  [source/native reproduction](native_reproduction.json),
  [scene readback](model_review/saved_scene_readback.json),
  [visual review](model_review/visual_review.json).

## Design and construction

The user's approval permits this short exterior trial, superseding the former
no-free-hem restriction for the trial only. Preserve all seven V9 pieces,
body6158 skin/UV/full weights/rig, DDS, FP and BODY registrations exactly.
Do not change Robert or other installed dependencies. The own new panels use
closed thickness0.035,64 angular ×20 vertical segments, about22° side laps.
Top Z80.6 is tucked under the existing windings; front/back centre hems
Z69.45/68.65 with1.0 side rise. Clearances blend0.10 at the top to0.32 at
the hem; front lap is0.04 outside the rear. All values are in the
[art profile](../../../../../tools/body_assets/robert_short_wrap_v10.json).

Use the existing shell/UV/normal/source-transfer owner. Anchor to the actual
V9 pelvic field, blending toward two thighs at the hem with power0.65 and
lateral tanh width2.4. Outer/inner/rim vertices share the same complete field.
The first base-only binding let the thighs pierce the front sheet. Thigh
follow and a higher tucked top were tried, but the current fixed linear
blend still folds into the hip/thigh region in deep flexion. This is a
known failed motion trial, not a completed clothing refit. The
[initial apron trial](initial_apron_trial/profile.json) and its problem
images are retained for comparison.

## Native support and scope

The existing Groin1 shape is already near its16-bit face limit. Preserve its
entire payload and append two own skinned NiTriShapes through the same native
owner, reusing the original Groin material, root, palette and inverse binds.
Only the scene-root child list and block count change among old records;
all other original records remain byte-exact. New shapes use the `Tri Groin 1
Requiem ...` prefix so they belong to the same Groin filter. OpenMW's
[CopyRigVisitor prefix matching](https://raw.githubusercontent.com/OpenMW/openmw/master/components/sceneutil/attach.cpp)
and [Groin attachment mapping](https://raw.githubusercontent.com/OpenMW/openmw/master/apps/openmw/mwrender/npcanimation.cpp)
support multiple matching pieces; the isolated native standing review also
confirms both panels attach. No engine/dependency source is modified.

The source body's strict17-part reader remains the default. The trial opts
explicitly into19 parts and handles the final NiSkinData block at EOF. The
existing native writer shares one complete skin/bind encoder for replaced
and appended cloth. V9 and the19-part trial reproduce byte-for-byte after
that refactor. The renderer now accepts declared own Groin additions and
optional [stress poses](../../../../../tools/body_assets/short_wrap_review_poses_v10.json).

Two candidate NIFs, Imperial/Dark Elf, are saved under `native_preview/` for
reproduction. This is a partial experimental resource overlay, **not a
standalone or accepted mod build**. It relies on current Visuals textures.
The active delivery profile and production resources remain V9. The normal
packaging builder's17-part delivery validation is not broadened or activated
for this rejected trial. Source-derived body/textures remain credited to
Robert/Moranar; the new panel topology is Requiem-owned. No gameplay, balance,
save-format/migration change, commit or ZIP.

## Checks, failed acceptance and remaining work

Five focused tests PASS: exact retention of all seven V9 pieces and original
17 native parts; closed positive-volume panels/full native weights; shared
normalized motion field; native bounds/material reuse; finite noncollapsed
triangles in13 sampled poses. Native parser passes both19-part trial NIFs.
These checks **do not** certify visible clearance or successful motion.
The diagnostic opposing-normal counts are retained, not suppressed.

63 final renders include24 before/after bed pairs, sitting and a wide stride.
Visual review finds front-sheet folding/body intersections during sitting,
prone-side entry/rise/fold and local jagged intersections in wide stride.
Small dark/piercing spots also remain at the rear hem in native idle.
Native front/back/closeup F12 captures use an ordinary female Dark Elf PLAYER
in a private fixture; no normal save/profile is modified. Continuous native
bed animation, gear masking, all races/furniture and final art acceptance
remain UNTESTED. No new RACE/NPC/player record is shipped.

The saved Blender readback checks exact19-part posed coordinates, original
normals/UVs,39 bones, packed textures and two hidden bed snapshots against
the actual trial NIF/KF. The entire17-part V9 remains exact underneath.
Production V9 is retained because the trial fails visible motion acceptance.
Any continuation must solve the garment's own pose deformation before
activation; do not change the body/animations to conceal these defects.
