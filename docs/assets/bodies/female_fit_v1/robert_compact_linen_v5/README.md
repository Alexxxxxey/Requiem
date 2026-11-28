# Wrapped linen lower garment V5 / Намотанная льняная ткань

2026-11-21. DECIDED / IMPLEMENTED / INSTALLED TRIAL; bounded offline checks TESTED.
Native OpenMW appearance and user art acceptance remain UNTESTED.

The lower garment now reads as wound linen: a raised diagonal lap, a soft
secondary fold and a small waist roll. Its rear bridges the buttock cleft
instead of copying the skin depression. The broad sides, full coverage and
two leg openings from V4 remain. Body6158 and the complete accepted upper
garment are unchanged, including their native records.

## Current model and comparison

- [Current front/back](front_back.png).
- [Rear before/after](rear_comparison.png).
- [Editable textured Blender assembly](model_review/compact_linen_review.blend).
- [All standing and actual-bed-pose renders](model_review/).
- [Exact render recipe](model_review/recipe.json).
- [Installation receipt](installation_receipt.json).

These are renders of the actual native mesh with matched cameras/light,
not new2D concepts or native game screenshots. The Blender file opens on
the current A pose with packed textures; the V4 comparison is hidden.
Current bed poses use the shared KF bank pinned in the receipts, without
changing its animations. Full game review requires a complete OpenMW restart.

## Construction and preservation

Extend the existing `make_pelvic_linen_shell` owner rather than introducing a
second garment system. The V5 profile adds:

- A95% rear convex-section bridge with0.10 native-unit loft, smoothly gated
  away from the waist, crotch and sides.
- Continuous cylindrical cloth UVs with the join on the left flank. The
  original skin UVs and the exact V2 linen DDS remain untouched.
- A0.28-unit raised diagonal lap,0.10 secondary fold,0.06 upper loft and0.08
  waist roll, all in one continuous surface. Relief fades over lateral
  absX9–10.5 to retain the proven extreme leg-edge fit.
- Conforming adaptive refinement aboveZ77, edge0.65, two levels, restricted
  to absX≤10.5. Source barycentric lineage and full skin weights are retained.

The lower has4132 vertices/7848 triangles including its coincident reverse
faces. Total clothing is27070 vertices in four pieces merged into the same
two native slots. Opposite faces share coordinates/UV/weights, with opposite
normals/winding. There is no offset inner sheet or separate overlap strip
to invert under skinning. The apparent volume comes from surface relief.

All15 skin record sets per race, all records outside the lower cloth,
entire upper records1–8, rig,21 DDS,8 first-person NIFs and96-record BODY addon
are byte-exact to V4. Only8 third-person models, owned credits and delivery
metadata change. Robert/Moranar derivation remains credited; external source
packages are read-only. No balance, gameplay or save-format changes.

## Verification and limits

[23 focused checks and exact hashes](checks_status.json) PASS:
11 garment,6 component,3 skin-texture and3 first-person checks.
[Eight changed NIFs parse](native_parser.json). The
[full owner reproduces the garment byte-for-byte](full_owner_reproduction.json);
[V4 still reproduces exactly](v4_reproduction.json).
All61 renders and all24 before/after bed-camera pairs were inspected; strict
[readback of the saved Blender scene](model_review/saved_scene_readback.json)
passes for the exact installed NIF/KF.

The current-KF checks cover44 poses,38 upper and33 pelvic-interior samples
per pose, all3924 outward lower faces for area/orientation,12 front views,
24 central-rear views,18 lateral-seam views and6 exact historical pixel
witnesses. Defined visible-coverage gates have zero exposure; removed-cloth
and rejected earlier-candidate negative controls fail as expected. All ten
critical lateral source facets preserve exact V4 coordinates/full weights.
Rear depression is0.058/0.054/0.037 native units at the three measured
sections:96.76% mean reduction versus V4.

These are bounded gates. The intentional rear bridge differs from local
skin-facet normals in24 pose/facet occurrences; agreement remains strict
outside that region, and no cloth faces collapse. The798 source-normal-ray
contact diagnostics still miss near openings (up to45 per pose), so this is
not a global collision-free result. The rendered native coincident pairs
are verified first, then represented as one two-sided sheet in Cycles to
avoid false coplanar backface mottling; no posed coordinates are hidden or
changed by that representation.

KNOWN ISSUE: the additional rear bed cameras reveal inherited upper-band
skin intersections during entry/rise in both V4 and V5. That upper is frozen
by the underwear-lower request and has not been changed. Original Robert
joint/UV artifacts and small cloth fold shadows also remain. Full continuous
motion, all races/equipment, mattress placements and native materials still
need in-game review. See [visual review](model_review/visual_review.json) for the final
render/readback scope. Earlier V3 native captures do not certify V5.

`candidate_initial/` and `candidate_refined_sides_failed/` are historical
rejected versions, not current assets. The latter retains the c971 candidate
and its actual rear-underhem skin specks; the final seam2 file fixes them
without changing the camera or relaxing the coverage gates.

## Rebuild

Use the normal commands in [DEVELOPMENT](../../../../DEVELOPMENT.md).
Authoring profile: [V5](../../../../../tools/body_assets/robert_compact_linen_v5.json).
Delivery profile: [shared Visuals owner](../../../../../tools/body_assets/robert_frame_delivery_v1.json).

```sh
python3 tools/body_study_wraps.py --body docs/assets/bodies/female_fit_v1/robert_frame_study_v1/body.json --profile tools/body_assets/robert_compact_linen_v5.json --output docs/assets/bodies/female_fit_v1/robert_compact_linen_v5/garments.json
python3 tools/build_requiem_visuals.py --robert-data "/path/to/Robert/Data Files" --master "/path/to/Morrowind.esm" --output /private/tmp/requiem-visuals-stage
python3 tools/test_robert_underwear.py --component /private/tmp/requiem-visuals-stage
```

The garment SHA pin must match the full owner output before delivery. For
matched motion renders use `review_robert_textures_blender.py --underwear
--bed-poses --rear-bed-views` with the V4 `before_native_body.json`, the current
stage, read-only Robert source and asset Python via `--bed-pose-python`.
`--pelvis-preview` is an optional closer eight-image art view; it does not
replace the full bed review. Preserve historical receipts when rebuilding.
