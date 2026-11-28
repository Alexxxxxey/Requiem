# Native collar/shoulder review — revision5, 2026-11-17

PARTIAL TESTED. Private female Dark Elf BODY assembly uses native NIF
`6ab6723ab32ebd043cc50e996b850ccbf1f6d86545fa65d1d92bbb91e94e8597`.
Robert/Moranar source stays read-only/credited. Source topology/UV/weights,
skeleton, upper head-attachment ring and hand/foot coordinates are preserved;
lower Neck vertices intentionally change with the collar field.

Actual native F12 captures, isolated windowed OpenMW1500×1000, no shadows:

- [Shoulders front](shoulders_front.png), [shoulders back](shoulders_back.png).
- [Raised-arm Self cast .55](shoulders_spellcast.png).

Visual inspection finds no obvious upper neck/head gap in these views; small
anterior arm-cap indentations remain. Held clips are not proof of continuous
motion. [Smoke receipt](harness_smoke.json), [walk events](harness_events.txt)
and [bounded Self-cast events](cast_events.txt) separately confirm short native
playback/root/freeze and no Lua errors. The Self interval retains its own start/
stop keys when frozen. [Resource/capture receipt](review_receipt.json).

[Revision4 knee/calf/sneak evidence](../native_review_revision4/README.md) and
[revision3](../native_review_revision3/README.md)/[revision2](../native_review_revision2/README.md)
remain historical; no old screenshot is relabelled as a current capture.
Final anatomy/skin/head/hair, cap/shadow/PBR behavior, all animations/races/
clothing/combat/furniture and armor clearance remain UNTESTED. No installed
profile/global NPC changes. [Instructions](../../../../DEVELOPMENT.md).
