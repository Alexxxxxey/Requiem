# Ordinary Walk/Run turns in moving Sneak — 2026-11-22

The user accepts the fast Sneak Run turn. It remains current and unchanged.
The newer [slow torso derivative](../walk_bend/README.md) adapts this ordinary
Walk source to the requested Sneak Walk inclination.

DECIDED / IMPLEMENTED / scoped TESTED installed trial. At the user's request,
replace the rejected bespoke moving-Sneak choreography with the exact current
ordinary Walk and ordinary Run turns. Slow Sneak selects `requiemwalkturn*`
(1.00s); fast Sneak selects `requiemjogturn*` (0.85s). Both use their existing
poses, heading bins and speed1. There is no KF or source-metadata change.
The ordinary Run source is the accepted quieter Sprint-source pivot, not the
full-amplitude Sprint turn. Kneeling idle and its turns remain unchanged.

- [Slow Sneak with ordinary Walk turn](slow.gif)
- [Fast Sneak with ordinary Run turn](fast.gif)
- [Slow90° case](slow-quarter.gif) · [Fast90° case](fast-quarter.gif)
- [Slow contact sheet](slow-contact.png) · [Fast contact sheet](fast-contact.png)
- [Native cases, exact source groups, tempo and hashes](openmw-check.json)
- [Female native log](female.log.gz) · [Male native log](male.log.gz)

The existing owner captures the incoming recipient Sneak phase, carries that
clock through the borrowed turn and restores the owned slow/fast Sneak loop.
The source keeps its ordinary timing; the rejected travel-synchronized clock
and four Sneak pose variants are not selected. Logical Sneak and its speed
plants remain active. Explicit return blends use0.18s Walk /0.14s Run and are
also emitted by the existing YAML builder. No input lock or parallel owner.

TESTED: two Lua syntax files and six focused runtime/consumer models, including
source mapping/unit tempo across speed/entry changes, four recipient phases,
pause, directions/toggles, native/higher lanes and Sprint handoff. The current
KF SHA256 equals task entry and the YAML matches the builder's literal output.
Both ordinary Robert0.3 bodies in private OpenMW0.51 pass both sides, full/90°
turns, alternating yaw, side/gait changes, live gait return and two actual
inventory pauses each. All327 observed source samples per body use ordinary
turn groups at speed1; none use the retired `requiemsneak*turn` families.
Negative clock deltas in two female checks are normal loop wraps, verified
against the recipient period and recorded explicitly in the receipt.

UNTESTED: subjective appearance of the higher ordinary posture and its join
back to low Sneak, terrain/slopes, footstep audio and native current-save
replay. No posture/stride/arm adaptation has been applied yet, so this is the
requested source comparison. No speed/cost balance numbers, save schema,
migration, localization or omwscripts registration changed. Standard profile/
saves and third-party files were untouched. No commit or ZIP.

GIFs pair native F12 stills, male left/female right, at approximately10Hz with
measured intervals and a350ms end hold; not full-framerate video. The fixture
has sound disabled. Its [retained scripts/configuration](fixture/) use original
private paths and existing Male/FemaleWalkProbe records from
`walking_refinement_20261120/native/fixture`; rebase paths to replay. Launch
native OpenMW outside a shell sandbox that denies LaunchServices. Restart
OpenMW after the Lua/YAML change.
