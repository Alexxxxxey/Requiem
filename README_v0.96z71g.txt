Morrowind Requiem v0.96z71g — LOW-COLLISION FRAME-COALESCED COLLADA

Security minigame renderer test build.

Changes from z71f:
- fixed Lua false/nil fallback bug: separate wrench is now actually disabled; rotor contains cylinder+wrench
- lock plate/rotor COLLADA use a tiny 0.02-unit custom collision proxy instead of visible render geometry
- selected native lockpick model is shown through a generated Static visual record, not a physical Lockpick item clone
- mouse input is coalesced to at most one pick world transform per simulation frame
- lock materials are mostly emissive/self-lit to make minigame lighting stable across interiors/PBR setups
- successful close follows Skyrim-Inspired Lockpicking timing: Interface removal delayed 0.25 simulation seconds
- added PLAYER PRE-CLOSE / PLAYER POST-CLOSE displacement diagnostics
- no camera.setMode/static-position/yaw/pitch restore and no player teleport API

Gameplay balance, Security perk gates, sweet spots, pressure durability and replacement timing are unchanged.
