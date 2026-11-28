Morrowind Requiem v0.96z81gf — READY HOLD SILENT

Base: v0.96z81ge.

Changes:
- Removed the custom sustained READY/hold sound entirely.
- Removed Sound/Requiem/casting/conjuration_hold_loop.wav from the build.
- Preparation still uses the school cast loop and stops it exactly when READY is reached.
- Holding a prepared spell is silent.
- Release still plays the separate school "... hit" one-shot.
- Retains the v0.96z81ge combat.lua fix for Lua's 200-local-variable limit.

Test:
1. Hold Golden Saint until READY: preparation sound should stop at READY.
2. Keep holding: no sound should loop.
3. Release: conjuration hit should play once and the summon should appear immediately.
4. Confirm spawned actors do not log "main function has more than 200 local variables".
