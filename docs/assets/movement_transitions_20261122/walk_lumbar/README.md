Historical posture evidence: the user subsequently rejected slow moving-Sneak
turns. Current policy disables their playback; this KF remains a dormant
resource. See [current movement selection](../../../DESIGN/MOVEMENT.md).

# Slow Sneak turn lumbar correction — 2026-11-22

DECIDED / IMPLEMENTED / scoped TESTED. Checking the lower back exposed a defect
in the preceding torso fit: matching about35° total inclination tilted the
pelvis but kept ordinary Walk's backwards spine curvature. The correction
measures three sagittal inter-segment bends from the accepted Sneak Walk and
uses their cycle means, then fits the existing total inclination. No external
anatomical reference or third-party asset edit. Fast Sneak's accepted ordinary
Run turn remains byte-identical in the shared bank.

- [Native slow turn, male left/female right](slow.gif)
- [Native90° turn](slow-quarter.gif) · [Native contact sheet](slow-contact.png)
- [Offline back comparison: previous / gait / corrected](lumbar-comparison.png)
- [Accepted fast Run control](fast.gif)
- [Build receipt and measured curve](build.json)
- [Previous/reference/corrected curve measurements](curve-comparison.json)
- [16 body/side/heading geometry cases](geometry-check.json)
- [Native/hashes/negative control/default-fitter receipt](openmw-check.json)
- [Runtime result receipt](runtime-check.txt)
- [Female native log](female.log.gz) · [Male native log](male.log.gz)

The reference bends at native Spine/Spine1/Spine2 are about4.068/14.016/17.392°.
These describe projected bone-segment geometry, not medical joint angles.
The current KF differs by less than0.063° across two ordinary Robert bodies,
both directions and0/90/180/240° compensation bins. The previous KF fails this
criterion by more than10°. Overall inclination remains34.95–35.00°.
Original ordinary-Walk foot XY error is below0.152 units (below0.007 in planted
windows), foot Z error below0.104, gaze error below0.00043rad and foot/knee skin
minimum above0.0198 units. No leg reach is clamped; local arm channels retain
the original gesture. These are offline actual KF/body FK and skin checks;
live native bone telemetry is unavailable.

The optional source-world argument of the existing common lean fitter keeps
pre-deformation feet, knee poles and head gaze. Without that argument the
ordinary Walk/Run fitter is bit-exact against task entry in124 sampled poses.
The separate derived bank retains1.00s source timing, heading sequence,
unit playback,0.08/0.18s blends and the existing runtime owner. Artist policy
`full_turns.json/sneakWalkingBent.spineShape=referenceMeanSagittalCurve` selects
the measured curve. No new gameplay balance constants.

TESTED: deterministic rebuild, OpenMW KF parser, generated Lua syntax and six
focused runtime models. Private OpenMW0.51 passes on original Robert0.3 male
and female bodies: left/right/full/90° turns, alternating yaw, side/gait exits,
advancing gait recovery and actual slow/fast inventory pauses. The shared
bank SHA256 remains73e72fd4ec717a36b68ad03c90b2a4bdf58203b2a70d8e9ff7d2b7ea79c745be;
ordinary Walk/Run metadata and accepted fast-Sneak source selection are unchanged.

UNTESTED: user acceptance of the corrected slow back shape and remaining
source hip-height/entry-exit fit; uneven terrain, footstep audio and native
save replay. No gameplay/save-schema/migration, localization, registration,
third-party file, standard profile/save, commit or ZIP change.

Native GIFs pair F12 stills at about10Hz with measured timing and a350ms end
hold; they are not full-framerate video. Fixture sound is disabled. The
offline comparison uses original Robert vertices/weights, aligned pelvis
positions and removed turn yaw solely to compare torso shape; it is not a
game capture or a representation of root travel. It retains the source gaze
and arm pose, which differ from the gait. Original body fixtures are headless.
Retained [native scripts/configuration](fixture/) reuse the preceding private
fixture paths; rebase them to replay. Restart OpenMW for new KF/metadata.
