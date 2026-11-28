# Shorter outer wrap V11 / Ещё короче

**REJECTED / HISTORICAL — 2026-11-21.** The user requests returning to V9.
This exterior-wrap trial is not a pending delivery candidate. Keep it only
as historical evidence. [Current V9 model and status](../robert_compact_linen_v9/README.md).

**Отклонено:** вернулись к V9 без наружной юбки. Эта проба не используется.

2026-11-21. DECIDED / IMPLEMENTED TRIAL / KNOWN ISSUE / NOT ACTIVATED.
Current production Visuals stays V9. This is a separate length comparison.

Укорочены только два наружных полотнища предыдущей пробы: низ поднят на2.8
единицы, примерно на четверть прежней длины. Тело и все семь деталей белья
V9 под ними сохранены точно. Из-под нового края теперь видно основное бельё.
Стоя вариант компактнее, но при сидении и сгибании бёдер ткань всё ещё
проваливается в тело и заламывается. Укорочение не решило деформацию;
этот вариант не установлен вместо текущего мода.

- [V10 / shorter V11, identical cameras and light](length_comparison.png).
- [Current front and back](lower_front_back.png).
- [Motion problems](motion_issues.png); [sitting](model_review/after_sit_oblique.png),
  [wide stride](model_review/after_wide_stride_oblique.png),
  [prone-side rise](model_review/after_bed_prone_side_rise65_oblique.png).
- [Packed Blender model](model_review/compact_linen_review.blend).
  Current collection19 parts; previous V9 collection17 parts is hidden.
  Hide the two `Tri Groin 1 Requiem Short` objects to inspect exact V9 beneath.
- [Checks and limits](checks_status.json), [native preservation](trial_native_assembly.json),
  [closed geometry](panel_geometry.json), [motion diagnostics](panel_motion.json),
  [V10/V11 diagnostic comparison](motion_comparison.json),
  [exact saved-scene readback](model_review/saved_scene_readback.json),
  [visual review](model_review/visual_review.json), [production preservation](delivery_consistency.json).

## Scope and reproduction

[Art profile](../../../../../tools/body_assets/robert_short_wrap_v11.json):
front/back centre hems72.25/71.45, previously69.45/68.65; top80.6, side rise1.0.
Only those two hem values change. All clearances, thickness0.035, side laps,
UV tiling and the original continuous base/thigh binding remain identical.
This intentionally isolates length, and does not claim to solve cloth motion.
All seven V9 authoring meshes and all original17 native parts/records except
the scene-root child count/list remain exact. No body/rig/UV/skin/DDS/FP/BODY
addon, gameplay, balance, save format, migrations or dependency edits.
The shared focused checker now takes `--profile`, retaining V10 as default.

Build through `tools/body_study_wraps.py` with the frozen Robert frame6158
body and V11 profile. Append the two declared native pieces using the
existing `requiem_body.append_owned_cloth_shapes` owner to the unchanged V9
native files. Run `tools/test_robert_short_outer_wrap.py --component PATH
--profile tools/body_assets/robert_short_wrap_v11.json`.
[Native parser report](native_parser.json) covers Imperial/Dark Elf only.
`native_preview/` holds those two model resources, a partial experimental
overlay requiring current Visuals textures, not a standalone accepted mod.
Use the existing texture review renderer with the retained V9 native JSON,
`--underwear --bed-poses --rear-bed-views` and the unchanged V10 stress pose
profile to reproduce63 images; pelvis preview produces8 matched details.

## Actual verification and limitations

TESTED bounded:5 focused checks in13 poses, two native parser passes,63 model
renders plus8 hip details, exact19-part/39-bone saved Blender readback with
packed textures, and all41 production manifest assets preserved. Review the
contact sheets and raw images in `model_review/`. Closedness, positive volume,
finite triangles and parser validity do not prove moving-cloth clearance.

KNOWN ISSUE: front panel disappears/folds into thighs when sitting, ragged
front hem and side fold on wide stride, body/panel intersections during bed
entry/rise; these do not disappear with the shorter length. Orientation
counts are diagnostics only; some increase because the same binding field
is compressed into a shorter panel. Native V11 standing/continuous bed,
all races, gear/furniture and user art acceptance remain UNTESTED.
No commit or package. A future motion fix needs revised panel construction
and binding, followed by the same sitting/bed review, rather than further
length-only changes. Source-derived skin remains credited Robert/Moranar.
