Morrowind Requiem v0.96z73h

Lockpicking first-run help layout fix.

The previous z73g build was loaded correctly, but OpenMW emitted a LuaContainer
layout warning while the help dialog was being built. The dialog used relative
layout properties inside a fullscreen Widget whose own size was also relative,
so OpenMW 0.51 could ignore/clamp parts of the requested geometry.

z73h:
- uses an explicit fullscreen Widget size from ui.screenSize();
- positions the help panel in absolute UI coordinates;
- help panel is 520x360 max and centered exactly;
- OK button is fixed inside the bottom of the panel;
- added a CONTROLS HELP LAYOUT debug line with actual screen/panel coordinates;
- keeps one-time acknowledgement and save persistence;
- does not change lock geometry or lockpicking mechanics.
