# Unarmed stance trials

The earlier abdomen-height standing pose kept both fists in front of the abdomen, with the left fist leading. [Three-second trial loop, front and side](abdomen-stance.webp). The following thigh-height trials document the earlier pose.

[Earlier low stance and held block](soft_elbows.jpg). Both elbows are bent 22° from full extension on the female Robert body. The right fist sits within the marked area beside the outer upper thigh in the three-quarter view. The authored hand meshes clear the upper legs and groin at both low keys.

The SOMA targets use the project’s Kimodo motion study with `--duration 1.6 --constraints-only --constraints <path-to-constraints.json>` at 30 fps. Full-body keys specify the original held block at frame 0 and the revised low stance at frame 47. Frames 24 and 36 constrain both wrists and feet as the fists lower and lift slightly. Frame 47 holds the final pose and specifies both elbow positions.

At the time of this trial the endpoint was exported directly to the third-person OpenMW animation banks using the local arm rotations in `tools/animation_assets/boxing_idle/low_arms.json`. The installed endpoint was authored directly. In-game visual review is pending.

2026-12-06 · TESTED offline on CPU. The repaired constraint recipe generated a [48-frame transition](boxing-transition.bvh) in 11.75 seconds at 100 denoising steps and seed 42. The BVH reads back at 30 fps. This SOMA clip is a separate authoring sample.

## Lowered-fist standing loop

[Earlier thigh-height loop on Robert](low-fists-idle.webp). A new Kimodo SOMA-RP-v1.2 CPU take used the low full-body pose from frame 47 of `constraints.json` at both frames 0 and 90, 30 fps, seed 42 and 100 steps. The prompt was “A fighter stands calmly in a staggered stance, left foot forward. Their closed fists hang low beside the upper thighs, elbows softly bent. Both feet stay planted. They breathe steadily, their chest and shoulders rise and settle slightly, their hands follow gently, returning to the starting pose.”

This trial loop used the relative rotations of Spine2, Chest, Neck2 and Head. Smoothed angular deltas taper to zero at the loop boundary. The first 20 source frames were trimmed for right-hand clearance. The fitted 30 Hz curves are stored in `tools/animation_assets/boxing_idle/low_idle_deltas.npz` in SOMA bind axes. The current standing idle is the [one-handed stance with closed fists](../one-hand-empty.webp).
