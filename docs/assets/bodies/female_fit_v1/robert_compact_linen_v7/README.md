# Linen refinement V7 / Мягкая намотка и исправление верха

2026-11-21. DECIDED / IMPLEMENTED / INSTALLED TRIAL; offline checks TESTED, native standing
PARTIAL TESTED. Native bed gameplay and final user art acceptance UNTESTED.

Нижние витки стали широкими и мягкими, без острого V-образного залома.
Плетение направлено вдоль ткани, кромки слегка смягчены. Исправлена привязка
верхней повязки на спине: в проверенных позах укладывания и вставания кожа
больше не проходит сквозь неё. Тело и текстуры кожи сохранены.

- [Current front/back](front_back.png) and [lower before/after](lower_comparison.png).
- [Upper back before/after in bed](upper_bed_fix.png).
- [Editable packed Blender model](model_review/compact_linen_review.blend).
- [Native PLAYER front](native/player_front.png), [back](native/player_back.png),
  [exact native scope](native_review_receipt.json).
- [Checks](checks_status.json), [parser](native_parser.json),
  [saved-scene readback](model_review/saved_scene_readback.json),
  [visual review](model_review/visual_review.json), [installation](installation_receipt.json).

## Design and implementation

The user's approval supersedes V6's frozen upper only for the posterior
motion/rest-cut correction. Frozen Robert6158 skin/UV/full weights/rig,
all21 DDS,8 FP NIFs and96-record BODY addon stay exact. Anterior upper
positions/normals/full binding remain exact. Only both clothing slots change
through the existing garment/native owners; external sources remain read-only.

Lower: two parallel0.19/0.17-native-unit lap reliefs, widths0.8, front
slant1.6/rear−0.55; remove opposing crossing/narrow creases. The UV V coordinate
follows the same winding slope, fading overZ76–78 while the source skin UVs
remain unchanged. A soft0.045 waist roll and0.025 posterior leg-edge relief
remain in the same paired surface. The leg roll fades over rear cosine
0.15–0.7 and absX6–9, preserving the sensitive anterior and extreme lateral
fit. No displaced inner sheet or separate crossing strip is introduced.
The existing12856 lower vertices/25108 faces and35794 total clothing vertices
remain in four pieces/two native slots.

Upper: the former centre-back cloth redirected arm/clavicle mass to Spine2,
while the underlying skin retained that motion. Add optional posterior
source retention to the existing binding helper, with cosine fade0.3–0.7
and strength1. Regenerate the static rest cut through the existing neutral-A
fit, preserving the straight A boundary and ordinary arm-follow. All overlap
pieces share the same core field. Keep the original2.4 solve bracket to retain
the anterior geometry exactly. T/raised motion is naturally different from
neutral A; the rest boundary is not required to stay fixed to the torso.

[Art profile](../../../../../tools/body_assets/robert_compact_linen_v7.json)
contains every setting. `modifiedNativeSlots` explicitly permits the two
clothing data/instance/skin records; all other native records stay protected.
Standing previews now use native backface culling consistently with bed
previews. Verified coplanar lower pairs use one equivalent two-sided sheet
in Cycles, retaining the original native geometry/UV/normals/weight proof.

## Checks and limits

24 focused checks PASS:12 garment,6 component,3 skin,3 FP. Eight changed
NIFs parse.44 current-KF poses retain upper/anterior pelvic ROI coverage,
12554 actual outward faces retain area/outside-bridge orientation,54 lower
depth-camera views and6 historical side witnesses pass. Ten extreme side
facets retain exact V4 coordinates/full weights. The earlier V6 owner still
[reproduces byte-for-byte](v6_reproduction.json).

The new posterior upper gate uses66 fixed source-skin attachments in18
actual-bed camera views: V6 has72 exposed samples, V7 zero.144 inner-core
samples across six bed moments plus A/raised have no negative gap below−0.01;
minimum measured signed gap0.082. The neutral A rear edge remains level
within0.000045 native units. The before references and anatomical negative
controls are documented in [baseline provenance](baseline_provenance.json).

All24 before/after bed-camera pairs were visually inspected;61 renders are
saved. Strict Blender readback verifies17 current parts,15 unchanged skin
parts,39 bones, UVs, custom normals, paired faces, two hidden current bed
snapshots and packed textures against the exact current NIF/KF.

Native: unretouched F12 front/back views of an ordinary female Dark Elf PLAYER
use the production BODY registrations in a private fixture. The separate
test app exited normally. No normal profile/save was modified, and no test
race/NPC/player override is shipped. Native bed transitions, full continuous
motion, all races/gear/mattress placements and final appearance still need
game review. Restart OpenMW fully after installation.

KNOWN LIMIT:798 source-normal contact diagnostics still have up to61 misses
near openings; these are not global visible-coverage or collision gates.
The intentional rear bridge differs from body-cleft facet normals. Source
Robert joint/UV artifacts and small overlap shadows remain. No global
collision-free result is claimed. No balance, animation, gameplay, save-format
or migration changes.

`candidate_opening_roll_failed/` is explicitly rejected history. Its unrestricted
leg roll opened the front patch during bed folds, and an unnecessarily wide
neutral-fit solve bracket shifted anterior vertices by7.6e-6. Restricting
the roll to the rear and restoring the bracket fixes both without loosening
the depth or anterior-preservation gates. The updated centre-height assertion
checks neutral A rather than imposing an unchanged T rest cut after a refit.

Rebuild using [DEVELOPMENT](../../../../DEVELOPMENT.md) and the canonical
Visuals owner. The artwork and both clothing slots use the V7 profile; matched
art comparisons use V6 while original V4 pelvic controls remain historical.
