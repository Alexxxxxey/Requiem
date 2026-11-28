# Native anatomical body review — revision4, 2026-11-17

PARTIAL TESTED. Current private female Dark Elf BODY assembly uses native NIF
`e0b65d0df699a969f019cb5f04c942b135648dcf6d10c4c6b2774e6fef560da0`.
Source Robert/Moranar geometry remains credited/read-only; topology/UV/weights,
skeleton and the fixed neck/hand/foot parts are retained.

Actual native F12 captures, isolated windowed engine1500×1000, no shadows:

- [Knee front](knees_front.png), [knee profile](knees_side.png).
- [Posterior calves/Achilles](calves_back.png).
- [Sneak side .25](fit_sneak_side_quarter.png): hip/knee/elbow bends.

Held clip fraction is not proof of continuous motion. [Current smoke receipt](harness_smoke.json)
and [events](harness_events.txt) separately confirm bounded2s native walk/root/
freeze and no Lua errors. [Capture/resource receipt](review_receipt.json).
Earlier [revision3](../native_review_revision3/README.md) and
[revision2](../native_review_revision2/README.md) captures remain historical.

No major visible separation was observed in these selected views. Final
anatomical accuracy, source cap/self-shadow/PBR behavior, all animations/races/
clothing and combat/casting/furniture/armor clearance remain UNTESTED. Skin,
head/hair and fine surface detail are unfinished. No installed profile/current
NPC/global replacer changes. [Build instructions](../../../../DEVELOPMENT.md).
