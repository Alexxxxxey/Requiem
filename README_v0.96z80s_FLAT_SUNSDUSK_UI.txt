Morrowind Requiem v0.96z80s — FLAT SUN'S DUSK UI
Base: Requiem_v0.96z80r_CONTEXT_ACTIONS_UI_RU_DEBUG

UI-only pass based on the structure of the supplied Sun's Dusk bathing menu.

Changes:
- Added uiStyle.flatPanelTemplate(): borderless tinted image + external content slot.
- Context choice panel no longer uses MWUI boxSolid/boxSolidThick.
- Context choice panel now has wider internal breathing room and simple 0.5-alpha black backdrop.
- Lockpicking title panel and lockpick selector now use the same flat backdrop.
- Lockpick rows are borderless in both Standard and Reimagined UI modes.
- Selected lockpick uses a slim left accent + lighter text instead of a full rectangular frame.

Not changed:
- Lockpicking mechanics, input, tool selection rules, strain/damage, success handling.
- 3D lock scene, lock cylinder, pick/wrench positions, transforms or animations.
- Context-action gameplay logic and bindings.
- Alchemy/smithing mechanics.

Existing debug/test bootstrap settings from z80r are preserved.
