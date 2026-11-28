# Dark Seducer — concept fit V2 / примерка доспеха

2026-11-19 — historical / neck shape REJECTED by the user. Earlier bounded
source/UV/eye checks did not certify its S-shaped neck. The correction and
actual before/after views are tracked in [current V3](../frame_fit_v3/README.md).

IMPLEMENTED / authoring candidate. Actual Blender model and rendered views;
native OpenMW delivery and final user art acceptance are UNTESTED.

Открыть целиком: [armor_full_body_view.blend](armor_full_body_view.blend).
Отдельная голова без шлема: [head_review.blend](head_review.blend).
В файлах сохранён удобный вид с материалами и скрыты вспомогательные линии.
Вращайте модель средней кнопкой мыши; масштабируйте колёсиком.

- [Общий вид с четырёх сторон](armor_turnaround.png)
- [Круговой обзор — GIF, 6 секунд](armor_turntable.gif)
- [Голова без шлема](head_turnaround.png)
- [Шлем и лицо крупно](armor_helmet_details.png)
- [Кираса, спина, наплечники, перчатки, юбка и сапоги](armor_details.png)
- [Проверочные позы](armor_poses.png)
- [Сравнение с предыдущей 3D-версией](armor_before_after.png)
- [Рисованный концепт рядом с реальной моделью](armor_concept_comparison.png)

## Model and scope

The existing armor renderer consumes the frozen minimal Robert-frame body
`6158c3f53d06573b553e9cd43ef436eb8d1bc2f7c540f6c0cde895129dc61811`.
No further body sculpt, bone change, UV change or source-weight replacement.
Body provenance: Robert's Bodies 0.3 / Moranar adaptation, with the small
[shoulder/pelvis-width trial](../../bodies/female_fit_v1/robert_frame_study_v1/README.md).
Own armor, head and hair remain separate from that reusable BODY resource.

V2 replaces the first fit's broad plate shapes with leaf contours, compact
forward shoulders, collar ribs/crescent clasp, forward hip leaves, tapered
shin plates and smooth leather shoes. Covered chest, open abdomen/central
back, full leather gloves, wrist-ended forearm metal, opaque green skirt,
bare knees and leather feet retain the accepted Б4 rules. Palette remains
dark-grey metal, silver edging, black leather and dark-green cloth.
Material grain/weave is procedural authoring shading, not baked game maps.

The old oval head is rejected. The new facial foundation is **derived from
CC0 MakeHuman/MPFB graphical assets**, with own fitting, eye/brow/ear/mouth
adjustments and colors. It is not claimed as entirely original topology.
[Source, license and exact extraction inputs](../../../../tools/body_assets/seducer_head_v1/README.md).
Westly Master Headpack supplied a read-only visual reference; no Westly mesh,
texture or addon logic is copied into these files. The helmet is fitted to
the actual evaluated head. Hair uses35 separate authored groups.

## Verification and remaining work

[Build report](armor_study_report.json) records the exact input/profile/renderer
hashes and actual camera recipes. [Scene verification](scene_verification.json)
reads six final saved scenes, body topology/UV/full weights/rig, glove data,
active pose matrices and authoring materials. [Geometry probes](geometry_fit_review.json)
check evaluated coverage, intended openings, skirt and leather footwear in
their stated regions. These are bounded checks, not a complete collision or
native animation certificate.

TESTED / bounded authoring: six final scene readbacks, six rest-T groups,
[six posed-cloth regression cases](pose_cloth_fit_review.json) and the
[independent head audit](head_independent_audit.json) PASS. The same pose ROIs
first exposed the waist/posterior leaks in [the known-bad build](pose_cloth_baseline_failures.json).
Cloth anchor81, front follow76 and rear follow64.5 resolve them without changing
source BODY data or relaxing test tolerances. [Eight exact final hip crops](pose_regression_details/crop_receipt.json)
retain the actual front/profile/oblique/rear inspection evidence.
The cuirass sector is limited to88° so its metal side edge clears the A-pose
upper arms; [exact-camera before/after review](sidearm_regression_review.json)
records those visible fragments separately. Head/helmet and sampled crown fit
are recorded in [the visual review](head_helmet_visual_review.json) and
[crown clearance probes](crown_clearance_review.json).40 original model renders,
nine review sheets and a48-frame orbit are retained.

The views are actual unretouched renders. Sheet assembly only crops/resizes
and labels them; [comparison recipe](comparison_recipe.json) retains input
hashes. The drawn concept is an approximate design reference, not mesh evidence.
The [48-frame orbit recipe](turntable_recipe.json) pins its source saved model,
camera angles and original PNG hashes. GIF uses a fixed256-color palette.

KNOWN ISSUE / unfinished production work: the neck rings overlap rather than
being welded and retain a small profile transition; face and hair shading
need final art polish. Collar/shoulder/greave contours remain simpler than the
drawing. Wrist transition and plate/cloth binding are authoring solutions;
production skinning, complete motion clearance, final UV/baked textures,
facial animation and native lighting/attachment remain UNTESTED.
Diagnostic BODY self-shadows stay disabled for inherited source caps;
armor shadows are enabled. Pose samples do not replace a complete game test.

No new head/armor NIF, installed creature replacement, global NPC replacer,
gameplay/balance change or save migration is made by this authoring pass.
The installed body test remains native revision9; it does not show this V2.
Historical [V1](../frame_fit_v1/README.md) is preserved.

Rebuild/check commands: [Development guide](../../../DEVELOPMENT.md#dark-seducer-concept-fit-and-head-on-minimal-robert--2026-11-19).
