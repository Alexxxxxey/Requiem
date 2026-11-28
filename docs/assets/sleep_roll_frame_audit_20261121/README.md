# Supine → prone frame audit — 2026-11-21

AUDITED / KNOWN ISSUE. The user's report is confirmed. This task inspects the
installed animation and records defects; no animation fix has been installed.
No gameplay/bed model/pillow/balance/save/dependency changes were made.

**Primary evidence:** [female, side](female_front_contact.jpg),
[female, top](female_top_contact.jpg), [male, side](male_front_contact.jpg),
[male, top](male_top_contact.jpg). Slow playback, approximately4×:
[female](female_slow.gif), [male](male_slow.gif).
These are offline skinning/renderings of the actual installed KF on ordinary
Robert, with the correct native Head attachment and the actual integrated
pillow geometry. They are not new OpenMW screenshots. The mattress is a
simple bearing-plane fixture; full placed-bed/head/outfit coverage is not claimed.

## Confirmed findings

Times are seconds from the start of the6.4s ordinary-bed entry; frame numbers
assume30fps and are zero based.

| Interval | Observation | Evidence |
|---|---|---|
| About3.8–5.6s /114–168 | Hips rise into an exaggerated bridge before and during the turn. Minimum hip-skin gap reaches17.89 units for female Robert at5.367s and18.50 for male at5.300s. This is not an anatomical/force acceptance test. | [Bridge at4.4s](female_132.webp) |
| About4.4–5.9s /132–177 | The upper leg lifts while still almost straight, stays too far from the mattress and later folds/drops independently of the trunk. The lifted lower-leg patch reaches about37 units over the surface. | [Mid-roll](female_165.webp), [late settling](female_180.webp) |
| 4.933–5.400s /148–162 | Forearm surfaces intersect the chest. Both ordinary bodies reproduce it. Female right forearm:14 frames through5.367s; male right:15 through5.400s. Left forearm also intersects for3 female /6 male frames. | [Female5.267s](female_158.webp), [male5.267s](male_158.webp), [triangle receipts](contacts.json) |
| About5.4–5.6s /162–168 | The arm rapidly leaves its crossed position while the trunk continues rolling, giving the visible shoulder/elbow whip. Peak UpperArm world angular speed is438.7°/s near5.483s; this includes body rotation and is not a standalone anatomical threshold. | [Frame165](female_165.webp) |

The forearm/head and forearm/neck triangle pairs did not intersect at the
97 sampled30Hz poses. This does not certify all self-contact, hands, clothing
or the entire animation. The shoulder/elbow trajectory still looks wrong.
The report does not describe every raised limb as unsupported: chest/shoulder
and the other foot can still touch. The defect is the exaggerated bridge and
poorly coordinated transfer, not proof of a body floating with no contacts.

## Follow-up: thigh twisting and collapsed leg volume

KNOWN ISSUE / CONFIRMED / NOT FIXED. The [user's enlarged frame](reported_legs.png)
shows an additional deformation that the first audit under-described as a raised
straight leg. The actual thigh orientations twist around the length of the leg
while the knees approach straight. Skinning then visibly pinches/flattens the
thigh/groin/knee surface. The regular Robert source meshes were not modified.

[Measured native thigh swing/twist](leg_twist.json), relative to the pelvis/bind
thigh axis, confirms on the south entry at4.400s: left axial twist−103.84°,
right−161.64°, with both knees at2.75° flexion. At4.800s principal twists are
179.18°/167.73°; the temporally unwrapped sequence shows continued rotation,
not merely a±180° number wrap. North mirrors the same defect to the other side.
Thigh/calf segment lengths stay32.629/37.137 units in the measured roll, and hip
origins remain attached in this interval. This is a rotation/skin deformation
failure; endpoint and local knee-hinge checks did not rule it out.

The hinge fitter explicitly assigns axial turn to the upper limb. Near-straight
knees leave the bend plane weakly constrained; that is a concrete fitting area
to investigate, rather than a demonstrated complete root-cause isolation.
A correction must coordinate the knee bend plane and thigh axial orientation,
then inspect the visible skin, not only joint positions. No fix is installed.

## Every frame

All97 poses from3.2–6.4s were rendered from side and top on each body:388 images.
Root inspected all frames in the sheets and enlarged the problem poses.

| Frames / time | Female, side+top | Male, side+top |
|---|---|---|
| 96–120 /3.200–4.000s | [Sheet1](female_all_0.jpg) | [Sheet1](male_all_0.jpg) |
| 121–145 /4.033–4.833s | [Sheet2](female_all_1.jpg) | [Sheet2](male_all_1.jpg) |
| 146–170 /4.867–5.667s | [Sheet3](female_all_2.jpg) | [Sheet3](male_all_2.jpg) |
| 171–192 /5.700–6.400s | [Sheet4](female_all_3.jpg) | [Sheet4](male_all_3.jpg) |

Individual paired views are in `female_frames/096.webp`–`192.webp` and
`male_frames/096.webp`–`192.webp`. [Summary](summary.json) and
[full60Hz samples, body/Head/input hashes](audit.json) retain193 poses for each
sex/entry side:772 samples. South/north mirrored joint motion is measured;
triangle-crossing counts and rendered images here use the south group only.

## Why earlier passes did not establish this

The integrated-pillow check bounds head/pillow contact; local hinge and joint
continuity tests do not by themselves establish plausible weight transfer or
absence of forearm/chest crossings. The installed KF can pass those checks
while containing the defects above. Existing native loop images do not test
this3.2–6.4s entry interval.

Code inspection: `supported_bed_entry` releases its torso fit from3.8s, blends
legs back to the source from3.8s, and manages limb/head clearance separately.
This permits the minimum-contact fit to leave hips high while another trunk
point touches. The arm pole also returns toward the source as the body rolls.
These observations identify fitting areas to revise; their precise causal
contribution has not been isolated by a before/after animation experiment.

Recommended next work: reauthor the roll as coordinated back → side → stomach,
with hip/shoulder bearing, a bent upper leg and forearms routed clear of the
chest before the trunk crosses them. Recheck the reverse rise path too.
This is a recommendation; the roll has not been reauthored in this inspection task.

## Reproduction

Use the existing NumPy/SciPy/Pillow authoring Python environment. Source
references and installed KFs remain read-only.

```sh
python3 tools/audit_sleep_roll.py --output /private/tmp/requiem-roll-audit
python3 tools/audit_sleep_roll.py --output /private/tmp/requiem-roll-audit --contacts-only
```

The first command writes the measured poses and four renderer NPZs. For each
`female_front`, `female_top`, `male_front`, `male_top` subdirectory, reuse:

```sh
/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup --python tools/render_kimodo_study.py -- --blender-stage --output /private/tmp/requiem-roll-audit/female_front
```

No new native run, body replacement, animation installation, archive or commit.
The installed lowpillow KF hash is unchanged; see `summary.json`.
