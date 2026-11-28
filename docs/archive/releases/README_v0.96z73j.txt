Morrowind Requiem v0.96z73j

Lockpicking first-run help centering fix.

The previous build incorrectly made the help panel itself a root Container. OpenMW only honors the relativePosition/anchor centering pattern reliably when the centered Container is a child of a sized Widget.

z73j now matches the already-working Requiem class-profile UI structure exactly:
- root Widget sized to the actual Windows layer, not raw screen pixels;
- centered child Container using relativePosition=(0.5,0.5), anchor=(0.5,0.5);
- compact max panel size 440x340;
- explicit escaped newlines in localization;
- OK fixed inside the panel;
- help still appears only until acknowledged;
- lock visuals/mechanics unchanged.
