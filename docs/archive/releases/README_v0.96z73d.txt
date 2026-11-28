Morrowind Requiem v0.96z73d

Lockpicking UI/input hotfix based on the accepted z72h visual geometry.

Fixed:
- OpenMW 0.51 error "Key not found: Top" in makeOverlay.
- ui.ALIGNMENT.Top replaced with supported ui.ALIGNMENT.Start.
- makeOverlay is now isolated with pcall so a UI-layout error can no longer abort RequiemSecurityMinigameStart.
- Added a minimal full-screen input fallback overlay: if the decorative UI fails, mouse move/press/release still reach the lockpicking minigame, so the pick remains controllable.

Retained:
- exact z72h lock_plate.dae, lock_rotor.dae and tension_wrench.dae visuals;
- stealth Threat debug HUD disabled;
- lockLevel > 100 treated as Master;
- Skeleton Key normal quality-based pressure wear;
- no camera ownership/teleport changes.
