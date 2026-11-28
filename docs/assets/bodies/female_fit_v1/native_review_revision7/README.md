# Native shoulder-surface review — revision7, 2026-11-17

PARTIAL TESTED. Delivered optional test race uses native body NIF
`533c8e405057009ffef19edc61eed19282ab937bbc3f02352d60bcfe89da6308`.
Existing private reviewer loads the delivered RACE/BODY registration and copies
only the probe NPC ID. Robert/Moranar source remains credited/read-only. All
coordinates, source UV/topology/weights/bones/bind and underwear design match
revision6; only shoulder-region normal bytes differ.

Native F12, isolated OpenMW1500×1000, no shadows:

- [Front idle](shoulders_front.png).
- [Back idle](shoulders_back.png).
- [Raised-arm Self cast .55](shoulders_spellcast.png).

No obvious new shading breaks were observed in these selected views. Tiny
source underwear/cap overlaps and coarse geometric joint contours remain.
[Resource/capture receipt](review_receipt.json), [events](harness_events.txt),
[native normal-only comparison](../revision7_reference/surface_review.json).

[Revision6 walk/cast/root-freeze evidence](../native_review_revision6/README.md)
remains historical, not a new motion test of these normals. Full animation/
combat/furniture/armor/race/clothing and final skin/head/anatomy acceptance stay
UNTESTED. The user's existing optional test-race configuration needs no new
entry; fully restart OpenMW to clear the cached model. [Setup](../../../../../optional/requiem_visuals/README.md).
