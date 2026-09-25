Morrowind Requiem v0.96z73k

Lockpicking help width fix.

Root cause:
OpenMW Lua Text widgets auto-size to their text by default. The previous help
dialog assigned a fixed `size`, but omitted `autoSize=false`, so the long
localized body still reported a very large desired width and expanded the
parent panel beyond both sides of the screen.

Fix:
- help title/body/OK Text widgets now use autoSize=false;
- panel fixed at 420x330;
- localized help text uses explicit \n escapes in one YAML scalar;
- OK is a fixed-size clickable Text control, matching the known-working
  Requiem UI button pattern;
- no lock geometry or lockpicking balance changes.
