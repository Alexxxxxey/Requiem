# Clearer linen windings V6 / Выраженные витки льняной ткани

2026-11-21. DECIDED / IMPLEMENTED / INSTALLED TRIAL. Bounded offline checks
TESTED; native OpenMW appearance and final art acceptance UNTESTED.

The user requests more visible windings, like the chest band. The lower
garment now has two broad diagonal lap edges with opposing front slopes,
small parallel creases and a soft waist roll. Local refinement smooths the
edges. V5's taut rear, compact closed cut and protected leg-edge fit remain.
The complete upper, body6158, all skin UV/weights/rig, DDS, FP and addon stay exact.

- [Front/back](front_back.png).
- [V5 → V6 close comparison](winding_comparison.png).
- [Editable textured Blender model](model_review/compact_linen_review.blend).
- [Matched standing and bed-pose review](model_review/visual_review.json).
- [Saved-scene readback](model_review/saved_scene_readback.json).
- [Checks](checks_status.json), [native parser](native_parser.json),
  [installation](installation_receipt.json).

These are actual native-mesh/KF Blender renders, not concept drawings or
in-game screenshots. Current V6 is visible in the saved scene; the previous
V5 assembly and two current bed snapshots are hidden, with textures packed.
Fully restart OpenMW to inspect the delivered model in game.

## Implementation

Use the existing `pelvic_wrap_relief` and `make_pelvic_linen_shell` helpers.
No new delivery or simulation system. [Art profile](../../../../../tools/body_assets/robert_compact_linen_v6.json):

- Lap heights78.7/80.6, front slopes+2.8/−2.5, rear−1.0/+0.8,
  transition widths0.45, raised heights0.32/0.30 native units.
- Parallel soft creases0.05 each and waist roll0.06. Keep V5 loft0.06,
  lower fadeZ77–78 and lateral fade absX9–10.5.
- Conforming refinement aboveZ77, edge0.35, three levels, absX≤10.5.
- Retain the95% rear bridge and original full binding/clearance rules.

The lower has12856 vertices/25108 triangles including reverse pairs; the
whole clothing assembly has35794 vertices in four pieces/two native slots.
It remains one continuous surface with coincident opposite-winding faces;
the layering is real surface relief, without displaced inner shells or
separate strips that could cross during skinning. The exact V2 linen DDS is
retained. Only8 TP models, credits and delivery metadata change.

The V5 native assembly is saved in `previous_v5_native_body.json` for art
comparison. The independent automated coverage and original rear-drape
negative control retain the V4 fixture in `before_native_body.json`, as
documented in [baseline provenance](baseline_provenance.json). Test labels
now follow the actual fixture version rather than assuming the prior art ID.

## Verification boundaries

TESTED:23 focused checks (11 garment,6 component,3 skin,3 FP),8 changed NIF
parses,44 actual-KF pose gates,54 front/rear/lateral depth-camera views and6
historical pixel witnesses. All defined coverage gates pass, with no collapsed
cloth or outside-bridge orientation flips across12554 outward faces. The
three rear sections retain96.65% mean depression reduction versus V4.
All24 before/after bed-camera pairs were inspected;61 renders are saved.
Strict Blender-scene readback passes for the exact installed model, including
17 current parts,39 bones, original UV/custom normals, paired-face proof,
two hidden current bed snapshots and packed textures.

The existing focused suites cover all native records outside the lower,
complete source weights, winding/area/pairing, actual current bed KF poses,
front/rear/lateral depth coverage and the historical side-speck witnesses.
Ten critical side facets retain their exact V4 shape and weights. The
renderer verifies native front/back pairing before representing it as one
two-sided sheet in Cycles; no body or cloth vertices are hidden to pass QA.

The whole-body check remains bounded.798 source-normal contact rays miss near
openings (maximum72 per pose) and do not establish global collision-free cloth.
Their earliest-child location changes with refinement; this is not a direct
same-point regression comparison to V5. The rear bridge
intentionally differs from skin-cleft facet normals; actual area/pairing,
outside-bridge orientation and visible coverage remain strict gates.

KNOWN ISSUE: inherited upper-band back intersections in bed entry/rise and
small overlap shadows remain, identical to V5. That upper is outside this
lower-only task. Source Robert joint/UV seams also remain. Full native
materials, continuous motion, races/gear, mattress contacts and final user
appearance acceptance require game review. No balance/gameplay/save-format
change or migration; third-party source files remain read-only.

Rebuild through the [usual Visuals owner](../../../../DEVELOPMENT.md), using
the V6 garment profile and the canonical delivery profile. Run
`test_robert_underwear.py --component /path/to/stage`, the resource/skin/FP
suites and `niftest -q` for8 changed TP NIFs. For matched review use
`review_robert_textures_blender.py --underwear --bed-poses --rear-bed-views`
with V5 as the before source. Preserve historical V5 evidence.
