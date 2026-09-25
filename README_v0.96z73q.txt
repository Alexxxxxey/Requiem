Morrowind Requiem v0.96z73q
LOCKPICK HARDER BALANCE + BROKEN PICK GHOST FIX

1. Broken native lockpick visual fix
Observed in the z73p log:
the drop animation completed, but OpenMW rejected removal with
"Can't remove 0 of 0 items".

Cause:
writing native Lockpick condition to exactly 0 while the item is temporarily
in the world can make OpenMW turn it into a zero-count ghost that is still
rendered but cannot be removed normally.

Fix:
- when a pick logically breaks, its temporary presentation object is kept at
  condition 0.01 rather than true zero;
- after the drop animation it is hidden immediately (scale 0.001);
- Requiem explicitly remove(1)s the real Lockpick;
- if OpenMW defers removal, it is retried by the existing deferred-removal loop.

2. Harder lock search
Base sweet spots:
  34/27/20/14/9 -> 32/24/17/11/7 degrees

Partial-feedback widths:
  34/30/25/20/16 -> 30/25/20/15/11 degrees

Security sweet-spot bonus at 100:
  +50% -> +30%

At test Security 90, full sweet-zone widths are now approximately:
  40.6 / 30.5 / 21.6 / 14.0 / 8.9 degrees

3. Failed-attempt wear
The 0.60 second continuous-pressure grace is retained.

However, every press that actually reaches a wrong mechanical end-stop now
causes one discrete durability chip when released:
raw by tier = 0.50 / 0.80 / 1.20 / 1.80 / 2.60
and then divided by native lockpick quality.

With the representative 25-condition picks this is about:
  damage per failed attempt = 0.50 / 0.73 / 0.92 / 1.29 / 1.73
  failed attempts to break  = 50 / 34 / 27 / 19 / 14

If the player keeps forcing the wrong angle beyond 0.60s, the existing strong
continuous strain damage is applied on top.

No RNG was added. No success wear was added. 3D lock visuals are unchanged.
Traps and probes remain deferred.
