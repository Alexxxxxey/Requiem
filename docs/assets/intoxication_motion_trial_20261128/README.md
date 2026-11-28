# Intoxication motion study • 28 November 2026

Offline visual trial on the project's Robert body reference with a neutral head.
The animated sheets play at the original tempo, sampled at 15 fps. Each
panel repeats independently. The lower right panel of the gait sheet shows the
end of the Mixamo idle, the Kimodo step, then the captured forward walk.

- [Stance, gait and first step](gaits.gif)
- [Turns, hiccup and loss of balance](turns.gif)
- [Fall and recovery, two angles](fall.gif)
- [Source and candidate hashes](clips.json)

The 12 captured motions come from the local Male Drunk Pack. The CPU sampler
read the FBX key times, used linear interpolation between stored Euler keys,
and composed pre-rotations and the bone hierarchy before native retargeting.
Cadence is 30 fps. The forward walk is 3.00 s, the backward walk 1.57 s and
forward/backward runs 1.83/1.10 s. The standing turn changes pelvis heading by
about 92 degrees. The running turn in the same direction measures about 88.
The in-place stumble is an idle variation. Full falls and get-up clips are
outside this capture pack.

Kimodo SOMA RP v1.2 generated 25 frames at 30 fps with four full-body pose
constraints from the idle and walk. The model ran locally on CPU for 50 steps
with seed 42. The uncorrected transition moved the supporting toe by up to
18.91 native units in the horizontal plane. The fitted KF eases to the
captured end poses over 0.12 s, holds the right toe horizontally and fits
root height to the lowest skinned foot vertex. Maximum horizontal toe error
at the fitted key times is below 0.001 native unit. The raw KF, generation
receipt, constraints, skeleton and motion are retained in first_step/.

The files in this directory are the original preview clips. The game banks add
mirrored turns, extract travel and adapt the poses for the beast skeleton.
[Stage mapping](../../DESIGN/FOOD_AND_ALCOHOL.md#player-intoxication-animations--2026-11-28) ·
[OpenMW playback checks](native_playback.json).

A second Kimodo study fills the missing fall. It starts and ends with the
captured idle and takes six intermediate pose constraints from stock KnockDown.
The generated 106 poses span 3.5 seconds at 30 fps. In the middle of the clip
the actor is on their knees, then gets up. The native fit adjusts vertical
pelvis position to ground the lowest skinned vertex, including the head proxy.
The two views use the same KF and clock. The integrated group now plays through the severe-stage fall owner.
