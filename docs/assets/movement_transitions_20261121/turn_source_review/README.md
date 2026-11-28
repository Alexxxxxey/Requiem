# Supplied turn sources — 2026-11-21

Subsequent approved implementation: [full standing/walking turns](../source_turns/README.md).
The notes below preserve the original offline-review scope and hashes.

AUDITED / OFFLINE PREVIEW. The user identifies `Right Turn.fbx` as closer to
the intended stationary turn, and additionally supplies `Left Turn.fbx` and
`Walking Turn 180.fbx`. This review does not replace the installed recovery
clips or change their trigger, movement, heading, camera or save state.

| Source | Duration | Pelvis heading change | Suggested use |
| --- | ---: | ---: | --- |
| Right Turn | 1.63 s | about 175° right | Full stationary half-turn, including the weight transfer and steps |
| Left Turn | 0.93 s | about 123° left | Shorter left turn; this supplied file is not an exact half-turn counterpart |
| Walking Turn 180 | 1.00 s | about 180° right | Moving walk reversal, entered and exited at a compatible foot phase |

Angles are unwrapped source Hips yaw, not a filename-based classification.
The left file has 29 frames, the right 50 and the walking turn 31, all at
30 fps. The walking source has about 0.40 m of fore-aft hip-path extent and
0.075 m of hip-height range; it should not be pasted onto stationary recovery
or ordinary forward travel without fitting its contacts and path.

The full turn is carried by the source pose itself. By contrast, the currently
installed rapid clips supply finishing steps after native heading has already
changed. A source-based revision needs visual heading compensation and timing
with the native turn; adding the source yaw after an already completed native
half-turn would duplicate rotation. No input lock or runtime revision is
decided by this source review. For matching 180° left/right turns, mirroring
the right source is a candidate; the shorter supplied left turn is retained
for comparison. The upright sources do not directly replace the accepted
one-knee idle or its turn.

## Preview

Both original Robert 0.3 bodies, male on the left and female on the right.
These are offline skinned KF previews with the source timing and full source
yaw, not native OpenMW footage. They use the existing direct Mixamo retargeter,
retain native limb lengths and show the raw imported motion before contact,
stance-endpoint and live-heading fitting. Head meshes are not part of these
body-only reference exports.

![Right Turn](right/preview.gif)

![Left Turn](left/preview.gif)

![Walking Turn 180](walking/preview.gif)

Each source folder retains the read-only import carrier, skeleton/provenance,
offline KF, build receipt and both body-preview receipts. The downloaded FBXs
were not modified. [Measurements](measurements.json) and
[review receipt](review_receipt.json) record scope and hashes. The installed
bank still matches the earlier native-turn game check.

TESTED: source hash preservation, import, KF round trip, finite sampled poses
and GIF cadence. Visually reviewed all three six-frame contact sheets on both
bodies. Native integration, planted-foot quality, matching walking phases,
interruptions and user acceptance are UNTESTED for these source candidates.

Next proposed implementation: adapt Right Turn and a matching left variant
for standing, then fit Walking Turn 180 through the existing movement owner.
Preserve the existing accepted crouch idle and ordinary movement loops.
