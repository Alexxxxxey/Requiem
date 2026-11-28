# Dark Seducer V20 — direction of the three marked curves

2026-11-21. **IMPLEMENTED / TESTED bounded authoring revision.**
The user correctly identified a gap in V19's local review: backing and overlap
were present, but the exposed margins bent in the wrong direction. V19's
structural artistic PASS is superseded for these contours; its numerical
receipts remain historical evidence for their original scope.

![Actual final comparison](plate_root_concept_review.png)

[Complete Blender model](armor_full_body_view.blend) ·
[Three marked edges: concept / V19 / V20](plate_curvature_review.png) ·
[Whole armor](armor_turnaround.png) · [Stored poses](armor_pose_gallery.png)

## Intended correction

| Marked margin | Required direction |
| --- | --- |
| Front exposed neck | The middle bows toward the central cloth, rather than hollowing into the metal |
| Rear upper root | A broad cloth-facing arc descends toward the tooth without turning back into a hook |
| Long rear edge | A continuous S-curve: steep at the top, more diagonal in the middle, steep again near the bottom |

Lower cut controls, their pinned interior chart and the rear return relief's
first two controls change relative to V19. Whole-cut first/last endpoints and
raised teeth, the common body-following surface, normal offsets, core wall
0.40 native, rims, upper ornament, materials, cloth configuration, BODY, head,
Belt and rig retain their existing settings. The internal rear
neck knot moves toward the cloth to expose the shoulder without a returning
hook; it is not one of the frozen whole-cut endpoints. Front/rear notch
tangents are geometrically continuous (G1); equal parameter speed (C1) is not
claimed. The cloth can refit through its existing SOURCE owner as the cut
footprint changes.

The rear return relief starts at `[1.2195,79.45]`, with its next control at
`[1.22,78.4]`, so it stays inside the new throat. Its other controls, widths,
layers and materials are unchanged. All other lower motifs remain V19-exact.
The original strict outside-cut guard is retained; it rejected the old path.

The lower cut remains101×81 with16,000 positive triangles and exact boundary
error0.0. It is warm-started from the pinned V19 chart, then processed by the
existing offline untangle/quality functions. No second runtime mesh owner or
new Blender dependency is introduced.

## Review and verification

The final actual direct/oblique views and close-ups were inspected again after
rebuilding. The front bows toward the cloth with a rounded lower join; the
rear exposes one broad shoulder without a returning ear; the long rear edge
retains its S. The direction-only and hooked candidates were discarded after
image review despite passing numerical checks. See the explicitly inspected
image hashes in [the visual receipt](fabric_visual_review.json).

**All 11 current-input positive receipts PASS.**
[The final manifest](qa_receipts_manifest.json) separates these bounded checks
from whole-garment motion and art acceptance. Exact five-pose BODY/head/Belt/
other armor/39-bone rig and upper-plate preservation have coordinate error0.0.
Full SOURCE maps/weights and negative controls, actual paired walls/finishes/
nesting and finite readback pass. Four closed cores contain21,948 measured
pairs: nominal0.40 native /5 mm, actual0.399996607–0.400003068 after rest-bake.
The original shell factor1.1, thresholds and V12/V14 negative fixtures remain.

T/A/cast have zero BODY, every cloth layer and arm contacts. All five metal
stacks, four stride attachment seats, all twenty rivet-axis gates and actual
Belt T/stride contacts pass. Seven saved scenes contain4,428,088 evaluated
vertices with zero nonfinite scalars.39 top-level PNG comprise25 main renders,
5 current matched views,8 sheets and1 analytical diagnostic;5 baseline views
are stored separately. Generated counts do not imply every image was inspected.

**Full garment motion remains TESTED FAIL**, with actual current triangle pairs:

| Pose | Hip/BODY | Hip/primary cloth | Hip/all cloth | Other unresolved checks |
| --- | ---: | ---: | ---: | --- |
| T / A / cast | 0 | 0 | 0 | None in bounded construction |
| Stride | 0 | 3,312 | 7,876 | Waist; attachment/lining12 |
| Sit | 1,213 | 7,301 | 15,724 | New garment/BODY1,545; lining/BODY678; attachment/lining12,040; laps1,741; waist and four seated attachment distances |

These are measured V20 counts, not unchanged V19 data. Minimum rivet-axis
dot~0.94071 remains above0.85, without being perfectly perpendicular. Minor
front-return highlight segmentation and broader ornament/drape/proportion
differences remain. Native export/game and user artistic acceptance are
**UNTESTED**; local direction review is not whole-armor or exact-copy approval.

The separate [projection diagnostic](curvature_projection_review.png) verifies
the three directions, both G1 notches and clothward screen-X monotonicity of
the root and root-through-tooth in both back cameras. Its negative fixture
detects the discarded hook. It includes hidden curves and endpoint-normalized
traces; the drawing's wider endpoint aspect is not a calibrated 3D measurement.
It does not replace actual image or contact review.

## Sources and reproduction

[Profile](../../../../tools/body_assets/dark_seducer_frame_fit_v20.json) ·
[Build arguments](reproduce_checks/build_arguments.json) ·
[Shared QA workflow](reproduce_checks/README.md) ·
[Chart reproduction through the existing baker](reproduce_checks/bake_from_v19.py)

Final profile SHA256: `2c0fd6609ad4bdf6ec0ff852873e1cac9046404a7dacd23024ae98d8c7790de6`.
The runtime is byte-exact V19 after normalizing its single V20 default-profile
path. The inlay waiver is limited by this task to rear curve6 controls0/1;
the recorded actual profile delta enumerates all changes.

The numeric protected-geometry baseline remains [V17](../frame_fit_v17/README.md).
The visual before/after baseline is [V19](../frame_fit_v19/README.md). The reused
QA additionally requires the exact narrow V19→V20 profile/source delta.
No installed resource, third-party dependency, balance or save format changes.
