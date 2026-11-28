# Native limb/body review — revision3, 2026-11-17

PARTIAL TESTED. Current private female Dark Elf BODY assembly uses native NIF
`20a5d38dfcbe431d1c64737eae14f211ae081a82bd3c4c60b037371e6d8643db`.
The original Robert/Moranar source, weights, skeleton, UV and part contract are
retained; only own resources/isolated test content change.

Actual native F12 captures, isolated windowed engine1500×1000, no shadows:

- [Idle front](front_idle.png): original left, revision3 Fit right.
- [Knees/calves close-up](knees_idle.png): only current Fit.
- [Sneak side .25](fit_sneak_side_quarter.png): hip/knee/elbow bends.
- [Run front .35](fit_run_035.png): raised knee and arm bends.

Fractions are normalized native animation times held for inspection. The
separate [current smoke receipt](harness_smoke.json) and [events](harness_events.txt)
confirm actual bounded2s native walk/root movement/freeze, with no Lua errors.
[Capture/resource receipt](review_receipt.json). Earlier revision2 front/back/
profile/pose evidence is [archived](../native_review_revision2/README.md).

Inspected no major visible separation at knee/calf/ankle and arm part boundaries
in these views. This does not certify every joint angle, native shadows/PBR,
all animations/races/clothing or casting/combat/furniture/armor clearance.
Surface/anatomical landmarks, final skin/head/hair remain unfinished. The
installed game profile/current NPCs are unchanged; no global replacer enabled.
[Build instructions](../../../../DEVELOPMENT.md).
