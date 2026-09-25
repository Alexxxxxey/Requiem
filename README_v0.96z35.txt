Morrowind Requiem v0.96z35 — MARKSMAN TEST CARRY CAPACITY

Changes on top of v0.96z34:

1. Marksman tree dependency cleanup
   - Rapid Reload no longer requires Quick Shot.
   - Eagle Eye (Marksman 25) branches from Ranged Combat Training.
   - Marksman's Focus (Marksman 50) requires Eagle Eye.
   - Quick Shot (Marksman 60) and Rapid Reload (Marksman 60) are parallel children of Marksman's Focus.
   - Ranger remains its own mobility branch from Ranged Combat Training.
   - Damage/AP branch remains Ranged Combat Training -> Precise Aim -> Piercing Shot -> Penetrating Shot.

2. Eagle Eye
   - Hold Right Mouse Button with a bow/crossbow readied.
   - Camera FOV is multiplied by 0.50 (~2x zoom).
   - The normal OpenMW RMB Inventory action is suppressed only while Eagle Eye is eligible and RMB is held.
   - Other Inventory bindings are untouched.

3. Marksman's Focus
   - While Eagle Eye zoom is active, simulation time is multiplied by 0.50.
   - Releasing RMB, opening UI, changing stance/weapon, or losing the perk restores the previous simulation scale.
   - FOV and simulation scale recovery are saved to prevent stuck zoom/slow-time after loading a save made while aiming.

4. Existing speed perks retained
   - Quick Shot: bow draw x1.50.
   - Rapid Reload: crossbow reload x1.50.
   - Neither modifies damage or Fatigue totals.

Expected debug:
  [Requiem:MarksmanAim] ZOOM ON | ... FOV 60.0 -> 30.0 deg (x0.500)
  [Requiem:MarksmanAim] FOCUS ON | simScale 1.000 -> 0.500 (x0.500)
  [Requiem:MarksmanAim] FOCUS OFF | ...
  [Requiem:MarksmanAim] ZOOM OFF | ...

All numeric tuning is in scripts/Requiem/balance_config.lua.

5. Marksman debug carry capacity
   - Marksman test bootstrap grants +5000 carry capacity while enabled.
   - This is a direct developer-only bonus; Strength and release balance are unchanged.
   - Disable the Marksman test bootstrap and the bonus disappears automatically.
