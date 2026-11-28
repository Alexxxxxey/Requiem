# Ordinary forward Walk on Robert

The male clip from this trial is archived in [male_trial.kf](male_trial.kf).
The current male bank uses the standard Morrowind forward Walk. The female
clip from this comparison is still installed.

IMPLEMENTED / INSTALLED TRIAL, 2026-11-20. Review of the reported runway-like
male walk showed that one ankle briefly passed the pelvis centreline and that
both wrists travelled far to the sides. A comparison with the imported FBX
also showed unequal left/right elbow flexion in the source.

Both finished clips retain the same Walking FBX. For the upper arm and
forearm the authoring pass mixes 18% of the mirrored opposite half-step
into the direction of each segment, preserving the original twist. An
8° inward adjustment of the forearm brings the wrists closer to the hips.
The lowered shoulders, local hand and finger tracks, horizontal root travel
and 29/30-second cycle are retained. Male ankle targets are two native units
farther outward per leg. The fixed-length solve reaches all of them and the
existing sole fit runs afterward. Female lower-body tracks stay byte-identical
to the foot-corrected reference.

[Original male Robert, front view](front.gif) · [Side view](side.gif).
Left is the previous version, right is the installed trial. These offline
views use the written KF and original mesh weights at the authored cadence.

### Verification

TESTED. Rebuilt both installed banks, checked native parsing, both body meshes
at 241 phases, positive forefoot direction and level midstance, zero sampled
arm/body or leg intersections, and unchanged cue times and horizontal travel.
Mean ankle-centre spacing grows from about 7.8 to 11.8 native units for the
male body. Mean wrist offset from the pelvis drops from about 20.6/20.4 to
18.2/18.6 units. [Geometry report and bank hashes](validation.json).

Both original player sexes completed the isolated OpenMW 0.51 walking probe,
including forward/backward Walk, Run, stopping and camera changes.
[Male playback](native_male.json) · [Female playback](native_female.json).
These logs cover animation clocks and travel. The clipped-body and sole
measurements are offline. Clothing, slopes and subjective full-profile
appearance remain UNTESTED.

The authoring profile is `tools/animation_assets/mixamo_walking_trial.json`.
Build the pair with `tools/build_walking_pair.py` and verify via
`tools/test_walking_animation.py --installed` using the commands in
[DEVELOPMENT](../../DEVELOPMENT.md#shared-native-walking-authoring-trial--2026-11-20).
The [previous shared KF](../mixamo_walking_20261120/walkforward.kf) restores
the pre-trial forward Walk when copied to both installed banks.
