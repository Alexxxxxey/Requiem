Morrowind Requiem v0.96z74j
LIVE WRENCH TUNER UI TYPE FIX

Root cause found in the OpenMW log:
  Error in DelayedAction Create UI:
  Template layout type LuaText doesn't match template type LuaContainer

The tuner tried to use MWUI's boxSolidThick CONTAINER template directly on
ui.TYPE.Text widgets for the +/- / Reset / Log buttons.

Fix:
- every boxed button is now ui.TYPE.Container + boxSolidThick;
- the visible label is a child ui.TYPE.Text + textNormal;
- click events remain on the container.

Expected result:
- left panel "Натяжитель DEBUG" is visible;
- +/- buttons immediately move/rotate the knife;
- every click writes a WRENCH TUNE line;
- "В лог" writes the final transform explicitly.

No lock/trap mechanics or 3D assets changed.
