Morrowind Requiem v0.96z80x — Probe restore + stable slow lockpicking animation

Base: v0.96z80w.

Changes:
- Context probe visual is now explicitly attached to the player's Weapon Bone while the custom inspection animation runs, so the chosen probe remains visible even when OpenMW's hardcoded PickProbe tool visibility does not engage for a blended animation.
- Probe cleanup now cancels PickProbe first, removes the temporary visual, sends a specific-item Unequip event for the probe, returns to neutral stance, then restores the previous right-hand item after a short settle and verifies it twice. This addresses OpenMW 0.51 equipment changes being latched during an attack animation.
- Empty-hand probe use is forced back to Actor.STANCE.Nothing after cleanup, including delayed verification passes, preventing raised fists.
- Hidden-trap inspection explicitly ends the PickProbe animation before firing the contextual inspection-finished event.
- Removed the per-tension one-shot player PickProbe animation from the lock minigame.
- Third person now runs one slow continuous PickProbe upper-body loop for the entire active lockpicking scene (default speed 0.32).
- First person deliberately suppresses the player-body PickProbe loop, because first-person upper-body animation moves the camera relative to the world-space lock and caused the lock to jerk.
- Changing/replacing a selected lockpick no longer re-applies Weapon stance if it is already active, avoiding unnecessary first-person ready animation/camera motion.
- No additional Requiem lockpicking sound was added; existing lock/pick audio remains authoritative.

No lock difficulty, lock geometry, wrench/pick calibration, trap balance, or tool wear values were changed.
