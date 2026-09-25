Morrowind Requiem v0.96z74a
MINIMAL 2D PROBE/TRAP MINIGAME PROTOTYPE

This build starts the trap/probe branch without any new 3D assets.

Flow:
1. Equip a Probe and aim at a door/container.
2. First Use is still inspection. Safe objects report clear; hidden traps are
   revealed. Release Use.
3. Second fresh Use on the detected trap opens the 2D disarm minigame.
4. Move the mouse horizontally to choose how deep the probe enters the channel.
5. Click in/around the channel to test that depth.
6. Wrong checks report both proximity and direction:
   - mechanism deeper
   - mechanism closer to the entrance
7. Wrong checks damage the equipped Probe and raise Danger.
8. Danger 100 triggers the object's ORIGINAL trap spell on the player.
9. Hit the hidden target zone to disarm the trap permanently.
10. Esc cancels the attempt safely; the detected trap remains armed.

Prototype difficulty:
- one hidden mechanism point only
- target position: 12%-88% of the channel
- half-width: 3.5% + up to 2.0% from Security 100
- wrong Danger: 8 + up to 32 from distance, reduced up to 20% by Security 100
- wrong Probe wear: (0.75 + up to 1.50 from distance) / native Probe quality
- no spell-cost/trap-tier scaling yet
- no multi-stage triggers yet
- no new models or world-space scene

Test harness:
- five-tier lockpick crate row disabled
- Security remains 90 with 8 perk points
- 5 representative Probes per native quality tier are granted
- buy Cheap Tricks to enable Probe use
- one temporary crate is spawned ahead with vanilla trap_fire00
- the test crate is unlocked; after disarming it can be opened normally

The global failure path applies the original trap spell directly through
Actor.activeSpells and then consumes/clears the trap. This prototype does not
yet reproduce the native trap VFX/sound; gameplay effects are the important
part of this pass.
