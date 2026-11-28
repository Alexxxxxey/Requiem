# Forward Walk after toe-off

The [newer forward walking trial](../walking_arm_swing_20261120/README.md)
retains this sole correction and updates the arm swings and male step width.
The hash and rollback instructions below describe the foot-only stage.

IMPLEMENTED / INSTALLED TRIAL, 2026-11-20. The forward Walk on both original
Robert bodies briefly pointed the trailing toes backward after push-off. The
source swings the ankle behind the body and pitches the foot down. During
transfer the old sole correction used the horizontal projection of the foot's
forward vector to choose the pitch axis. As this projection reversed, it
applied the approximately 31° correction toward the rear.

The forward profile now projects the anatomical transverse axis instead.
The two Foot rotation tracks and the vertical root floor fit change. The
horizontal stride, cycle (29/30 s), text keys, leg and upper-body tracks
match the previous clip. The backward profile still reproduces its existing
file byte for byte. Both installed forward banks have SHA256
`54efe83d463c6a1f77b528248b67ee8454b04c3ad3cfbe7818f8bb1e90d28de1`.

![Comparison at lift-off, previous on the left](toe_off.png)

[Side view at half speed](comparison.gif). Both panels show the same phase
on the original female Robert mesh, skinned offline from the two actual KFs.

### Verification

TESTED across 241 poses per sex in the installed asset. Forward separation
is the forefoot patch's Y position minus the heel patch's Y position in
native units. Heading is the angle of that same vector projected onto the
floor, relative to forward. It does not measure anatomical ankle twist.

| Across the cycle | Previous, left / right | Corrected, left / right |
|---|---:|---:|
| Minimum forward separation, female Robert | −7.48 / −7.43 | +5.59 / +5.09 |
| Maximum absolute projected heading, female Robert | 177.7° / 178.1° | 19.9° / 18.3° |

Both sexes pass positive forward separation, level midstance sole, heel rise,
leg clearance, cycle closure and native parser checks. Expanded upper-body
tests also pass in all 61 sampled poses per sex. The previous clip is retained
as a failing control. [Asset validation](../mixamo_walking_20261120/validation.json).

TESTED playback on both original PLAYER bodies in the existing isolated
OpenMW 0.51 walking fixture. Forward/backward Walk, transitions to Run,
Stop and camera changes completed. [Female result](native_female.json) and
[log](female.log.gz). [Male result](native_male.json) and [log](male.log.gz).
Full-profile visual acceptance, clothing, slopes and continuous world-space
planting remain UNTESTED.

For comparison or rollback the [previous installed KF](before.kf) has
SHA256 `3d10fc6454177da8cfe493c148f18a8da5adcbb8183171b1c5a86d85363f2d8a`.
Disabling `footPlant.useFootLateralAxis` in the forward authoring profile
selects the prior fit. Rebuild and install in both animation banks.
