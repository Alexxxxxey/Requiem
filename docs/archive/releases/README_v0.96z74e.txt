Morrowind Requiem v0.96z74e
VANILLA WOODEN KNIFE WRENCH RETRY + HELP MODAL REMOVED

Tension wrench visual
---------------------
The tension wrench now resolves the native Morrowind record:

    misc_com_wood_knife

and uses that record's model at runtime.

Important safety difference from the old failed z71q experiment:
- the native knife NIF is NOT wrapped in an Activator;
- its model is hosted by a generated Probe visual record;
- this avoids ordinary solid-Activator collision pushing the player/camera.

The existing custom tension_wrench.dae remains only as a fallback if the native
Wooden Knife record/model cannot be resolved.

Initial native-knife calibration:
- scale: 0.72
- local offset: (-2.10, -0.28, -0.82)
- yaw offset: -12 deg
- face rotation: -90 deg
- own-axis insertion: 0.90
- face-normal insertion: 0.00

This is intentionally a visual test pass. Lock plate/cylinder models are unchanged.

Lockpicking instructions
------------------------
The first-time instruction/help modal has been removed from runtime completely.
No saved hint/version state can cause it to appear.

The normal lockpicking UI and lockpick selector remain unchanged.

Mechanics
---------
No changes to:
- sweet spots;
- anti-bruteforce wear;
- durability;
- lockpick selection;
- probe/trap logic;
- Security XP;
- input rules.
