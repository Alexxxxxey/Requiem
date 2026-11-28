Morrowind Requiem v0.96z80za — Stable first-person lockpicking rollback

Changes from v0.96z80z:
- Removed continuous PickProbe animation from first-person lockpicking.
- Removed first-person camera-follow/camera-relative lock scene updates; the lock is fixed in world space again.
- First-person lockpick selection now swaps the actual equipped Lockpick without toggling stance on every selection.
- A short 0.05 s equipment-only gap forces OpenMW to refresh the first-person hand model to the newly selected pick.
- Third-person slow PickProbe loop and repeated sheath/draw animation on every pick change are retained.
- Kept z80z startup/upvalue hotfix and later equipment-restore fixes.
