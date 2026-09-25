Morrowind Requiem v0.96z74d

Lockpicking help-window fit fix
-------------------------------
The first-time lockpicking instructions no longer use the old fixed 420x420 box.

New behavior:
- help panel grows up to 560x520;
- width/height are clamped to the current UI viewport;
- the body text area is calculated from the actual panel height;
- font size and instruction content are unchanged.

This gives the Russian instructions enough width to wrap into fewer lines and
enough vertical room to stay above the OK button.

No lockpicking mechanics, trap mechanics, 3D scene assets, durability values,
sweet spots, or controls were changed.
