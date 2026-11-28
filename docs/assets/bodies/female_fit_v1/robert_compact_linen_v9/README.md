# Softer linen strips V9 / Более мягкая намотка

2026-11-21 — **CURRENT SELECTED VERSION / Текущий выбранный вариант**.
По просьбе пользователя возвращаемся к V9 без наружных полотнищ V10/V11.
Обе пробы отклонены; эта версия всё время оставалась в игровом Visuals.
[Проверка точного состава и подключения](rollback_verification.json).
[Открыть выбранную модель Blender](model_review/compact_linen_review.blend).
Тело и прежние текстуры сохранены. Это не новая проверка всех анимаций:
описанные ниже ограничения V9 остаются в силе.

The user selects V9 again and rejects V10/V11. All41 production resources
and10 installation receipt files match; active OpenMW loads this component.
The model/resources were not regenerated. Prior test limits below remain.

2026-11-21. DECIDED / IMPLEMENTED / INSTALLED TRIAL. Bounded offline TESTED;
native standing PARTIAL TESTED. Final user appearance acceptance and native
continuous motion remain UNTESTED.

Сохранены три настоящие полосы. Кромки стали тоньше и мягче, промежутки
между слоями уменьшены, ширина и наклон витков слегка различаются.
Закрытая основа, весь верх, тело и все текстуры остались прежними.
Полностью перезапустите OpenMW после установки.

- [Before/after V8 → V9](lower_comparison.png), [current front/back](lower_front_back.png).
- [Editable packed Blender model](model_review/compact_linen_review.blend).
- [Standing/sitting](model_review/contact_standing.jpg),
  [bed entry](model_review/contact_prone_side_entry65.jpg),
  [bed loop](model_review/contact_prone_side_loop_mid.jpg),
  [bed rise](model_review/contact_prone_side_rise65.jpg).
- [Native PLAYER front](native/player_front.png), [back](native/player_back.png),
  [hip closeup](native/player_hip_front.png), [native scope](native_review_receipt.json).
- [Checks](checks_status.json), [closed strip geometry/binding](actual_strip_geometry.json),
  [12-pose strip orientation](actual_strip_pose_orientation.json),
  [native parsing](native_parser.json), [scene readback](model_review/saved_scene_readback.json),
  [visual review](model_review/visual_review.json), [installation](installation_receipt.json).

## Art and implementation

Extend the existing actual-strip owner with optional tapered thickness and
smooth edge clearance, keeping all real inner/outer/rim faces. Crown/rim
thickness0.040/0.020 blends across0.12 native units. Bulk/contact clearances
are0.030/0.026,0.085/0.076,0.140/0.131. Measured rest offsets stay ordered
with positive radial separation between layers. This is a bounded material-
coordinate offset check, not global continuous collision certification.

Centres78.65/80.42/82.28, widths2.45/2.70/2.05, front slopes1.45/1.62/1.25,
rear−0.32/+0.12/−0.18; small two-turn path waves0.08/0.11/0.07. Preserve
Z77 above the sensitive hip fold. Snap clipping intersections within0.0003
native units to the corresponding endpoint and prune unused vertices. This
removes microscopic near-coincident cut slivers; the independent1e−4 welded
closed-shell audit tolerance is unchanged.

The [first very thin trial](art_trial_too_flat/profile.json) lost the winding's
readability and is rejected. The final rims retain more volume. [V8 authoring reproduces byte-for-byte](v8_reproduction.json), confirming
the optional new shape settings do not alter that earlier profile. All parameters
are in the [V9 profile](../../../../../tools/body_assets/robert_compact_linen_v9.json).
No texture/opacity trick is used to soften shadows.

All four V7 authoring pieces remain exact: complete approved upper plus opaque
paired pelvic base. Every strip uses the base's full barycentric bone field,
shared by both lanes and edge walls. Only Groin1 geometry/instance/weight
records change in8 owned TP models. Entire upper,15 skin sets/UV/full weights/
rig/shared properties,21 DDS,8 FP and96-record BODY addon remain exact.
No external Robert/Moranar resource is edited; credits remain. Native lower
44456 vertices/65352 faces stays within16-bit limits but has little spare face
budget. Extra layers or substantially wider cuts need simplification first.
No gameplay, balance, save-format or migration change; no commit or ZIP.

## Verification and limits

26 focused checks PASS:14 garment,6 component,3 skin,3 FP. Eight changed NIFs
parse. Preserve exact native non-lower records and30 DDS/FP/addon resources.
Retain44 current-KF pose coverage checks,54 lower depth views/6 old side
witnesses and18 posterior upper views. Every new outer strip facet passes
orientation/area in12 poses, including7 actual KF bed/fold moments and5
standard poses; no faces skipped. The minimum normal cosine is0.04536.

61 final renders include24 before/after bed pairs, visually inspected through
seven contact sheets. Strict saved Blender readback verifies17 current parts,
16 unchanged skin/upper parts,39 bones, exact float32 posed coordinates,
UVs/original custom-normal encoding, packed textures and two hidden bed
snapshots. The verified paired base alone uses its equivalent two-sided
Cycles display; all solid strip faces and native culling remain active.
Full native topology/proof is retained in the editable file.

Native unretouched F12 images use an ordinary female Dark Elf PLAYER and
production BODY records in a private fixture. Standing front/back and hip
closeup are PARTIAL TESTED. The test app exited peacefully; no normal profile/
save changed, no test RACE/NPC/player data shipped. Native continuous bed,
all races/gear/mattress contacts, crowd performance and final art acceptance
remain UNTESTED. Source Robert seams, small overlap shadows and near-opening
contact diagnostics remain; no global collision-free claim.

The direct art reference is [V8 native assembly](previous_v8_native_body.json).
V4 remains the historical lower/coverage negative control and V6 the old
upper-back failure control. V7 remains the frozen four-piece authoring base.
They are not relabelled as V9's immediate predecessor.
