Morrowind Requiem v0.96z80zf — Weapon Swap Sheathe Detector Fix

Changes from v0.96z80ze:
- Fixed ordinary drawn-weapon switching: the detector now stores stable weapon record IDs instead of stale equipped GameObject wrappers.
- Detection moved to onFrame so inventory/hotkey equipment changes can be corrected immediately after input handling.
- When a drawn weapon changes directly to another drawn weapon, Requiem restores the old weapon, lowers/sheathes it, then equips and draws the requested weapon.
- Latest hotkey input wins if another weapon is requested during the lowering phase.
- Debug logging enabled temporarily under [Requiem:WeaponSwap] for verification.
- playerPickSwap for lockpicks remains enabled and unchanged.
