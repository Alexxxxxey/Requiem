Morrowind Requiem v0.96z80zd — Lockpicking player-script startup hotfix

Changes from v0.96z80zc:
- Fixed LuaJIT/OpenMW "function has more than 60 upvalues" startup failure in security_lockpicking_player.lua.
- The short lockpick equipment/sheathing guard now runs from onFrame instead of the already-large onUpdate function.
- onUpdate body is restored to the same structure as the working v0.96z80zb implementation.
- Keeps z80zc third-person tool geometry correction and sheathed-weapon -> lockpick startup guard.
- First-person lock scene behavior remains unchanged from z80zb/z80zc intent.
