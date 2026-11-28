# Fast stationary turns

2026-11-21 DECIDED / IMPLEMENTED / scoped TESTED. A sheathed third-person
player turning at least 145° within 0.30 s uses a distinct recovery in each
stance and direction. The standing version transfers weight and takes two
wide steps. The kneeling version rises enough to unload its knee and replaces
both feet before settling back. Slow turning retains its previous footwork.

![Rapid standing recovery in OpenMW](standing.gif)

![Rapid kneeling recovery in OpenMW](crouch.gif)

These are actual OpenMW 0.51 recordings on ordinary male and female Robert 0.3
in a common shirt and pants. The private level-floor fixture loads the current
repository animation bank and movement owner. It exercises both directions,
slow arcs, continuous spins, movement, first/third person and native inventory.
It leaves normal saves and the normal profile untouched.

[Measurements and asset hash](openmw-check.json), [male log](male.log.gz),
[female log](female.log.gz). Each half-turn selected one matching recovery.
Continuous spins selected one recovery and released it on further rotation.
Native heading supplied all turning. Stationary displacement remained under
0.02 units. New movement and first person released the clip. Native inventory
paused the world, removed the recovery and retained native idle, then closed
and resumed successfully.

The standing clip lasts 0.58 s. The kneeling clip lasts 0.72 s, with a 14-unit
pelvis rise and higher foot lift. The authored root has fixed heading and no
planar displacement. Twenty-four previous animation groups and all relative
markers retain their accepted poses. The 0.20 s steady rearm prevents repeated
rapid clips during a continuing turn; another 70° releases follow-through.

Tests cover public-hook veto, missing/competing lanes, movement, Jump, pause,
camera, stance, cell, water and ground cleanup. Offline checks cover actual
foot/knee skin clearance, finite normalized transforms and matching endpoints
on both raw Robert exports. Normal terrain, current-save playback and user
acceptance remain pending. An initial private menu check used simulation time
for its close timer and was corrected to real frame duration before this
passing run.

Runtime settings are in `movement.crouchWalkAnimation.fastTurn`. The original
`crouch_walk_animation.lua` owner handles both idle stances. The existing
`build_crouch_walk.py` consumes `rapidTurns` in the kneeling authoring profile.
