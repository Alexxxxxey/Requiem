Morrowind Requiem v0.96z81ge

Base: v0.96z81gd SUSTAINED READY HOLD AUDIO

Changes:
- READY hold sustain now uses openmw.ambient.playSoundFile (2D player-centric audio), not playSoundFile3d.
- READY hold volume raised to 0.65 and simulation-time pitch scaling disabled.
- Playback is verified with ambient.isSoundFilePlaying; debug log now reports callOk + playing.
- VFS slash-style fallback is attempted if the first path call does not become active.
- combat.lua Lua 5.1 top-level local count reduced below the 200-local chunk limit by removing the Player alias and moving the durability handler onto the Combat interface table.
- Preparation / Magicka reservation / release behavior unchanged.

Expected casting sequence:
PREP SOUND START -> READY -> PREP SOUND STOP -> HOLD SOUND START ... playing=true -> release -> HOLD SOUND STOP -> RELEASE SOUND
