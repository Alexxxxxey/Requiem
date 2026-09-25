Morrowind Requiem v0.96z80v — Probe/lockpick equipment state + contextual lock UI

Base: v0.96z80u.

Changes:
- Alchemy Reimagined window now uses the same outer transparency as the lockpick selector; internal panels no longer stack opaque backdrops.
- Context-selected probes now preserve the player's previous right-hand item and combat stance, explicitly enter Weapon stance so the probe is visible during the PickProbe animation, then restore the previous item/stance after inspection.
- Probe inspection animation uses Block priority via AnimationController so a previously drawn weapon animation does not suppress PickProbe.
- Lock detail is displayed above the contextual action and uses a larger/brighter header treatment; native Lock label is also promoted to header colour.
- Known detected traps now offer "Disarm trap" rather than another inspection.
- Unknown trap inspection prompts are suppressed for doors in named exterior cells (settlement/city heuristic); already detected traps remain actionable.
- Lockpicks selected by the minigame remain real inventory items and are equipped on the player. The 3D keyway uses a disposable clone of the chosen lockpick model.
- Switching lockpicks in the selector equips the newly selected pick. Replacement picks after breakage are equipped as well.
- When the minigame ends/cancels, the right-hand item and stance from before the minigame are restored; if the hand was empty, the pick is unequipped.
- Context-action startup test fixture now ensures both probes and lockpicks are available.

Developer balance/config additions:
- security.overhaul.hiddenTraps.contextProbeRestoreDelaySeconds
- contextActions.probeEquipSettleSeconds
- contextActions.suppressNamedExteriorDoorTrapChecks
- contextActions.testBootstrap.lockpicks
