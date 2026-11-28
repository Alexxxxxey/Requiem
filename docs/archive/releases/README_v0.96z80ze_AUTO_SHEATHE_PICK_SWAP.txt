Morrowind Requiem v0.96z80ze — Auto Sheathe + Lockpick Swap

Changes from v0.96z80zd:
- Added a native Requiem implementation of "sheathe old weapon before drawing the newly equipped weapon".
  Inspired by the behavior of Auto Sheathe Before Drawing (OpenMW) by Anaquias; no external mod code is bundled.
- Applies to ordinary drawn Weapon -> Weapon changes from inventory/hotkeys. Sheathed weapon changes remain immediate.
- Timing is centralized in balance_config.lua: combat.weaponSwapPresentation.sheathSeconds.
- Restored playerPickSwap for the lockpicking selector: old physical lockpick is lowered/sheathed, then the selected
  replacement is equipped and drawn.
- First-person PickProbe animation remains disabled; no camera-relative lock scene logic is restored.
- Third-person slow PickProbe loop remains unchanged.
- Lockpick swap timing uses playerLockpickSwapSheathSeconds / playerLockpickSwapDrawSeconds in balance_config.lua.

Compatibility:
- Disable the separate "Weapons Sheath When Equip Change Openmw / Auto Sheathe Before Drawing (OpenMW)" mod
  when testing this build, otherwise both mods will try to control the same ordinary weapon swap.
