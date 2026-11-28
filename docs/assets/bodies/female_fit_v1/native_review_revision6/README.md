# Native torso review — revision6, 2026-11-17

PARTIAL TESTED. Private female Dark Elf assembly uses current native NIF
`be0f01380216c610e8a70ef51a854a6d3579158183edb7f31f0fe124ff4b175d`.
Robert/Moranar source stays read-only/credited; source topology/UV/weights/bind,
bones, upper head ring and hands/feet are retained. The anterior chest and arm
fold intentionally change. Source underwear cut is retained and its geometry
follows the common field; no new linen clothing is modeled.

Actual F12 captures from isolated windowed OpenMW1500×1000, no shadows:

- [Front](shoulders_front.png), [profile](shoulders_side.png).
- [Raised-arm Self cast .55](shoulders_spellcast.png).
- [Frozen result after short walk playback](walk_frozen.png).
- [Frozen result after short Self-cast playback](cast_frozen.png).

No obvious new separation at the inspected shoulder/head joins. Coarse source
cap contours and tiny source underwear/cap overlap artifacts remain; this is
not final surface acceptance. Held poses do not prove a complete continuous
animation matrix. [Smoke receipt](harness_smoke.json), [events](harness_events.txt)
and [resource/capture hashes](review_receipt.json) record exact bounded scope.

Fixture correction: replaying a live loop at speed0 did not reliably replace
its active root-motion track. Cancel it first, then hold/recenter, and check
`BODY_STUDY_FROZEN_POSITION` plus the image. Both current walk and cast reach
(-65,0,1) after freeze. Fit views now follow actual actor position during motion.
Earlier2s receipts only proved the handler executed, not that the loop stopped.

Earlier [revision5](../native_review_revision5/README.md),
[revision4](../native_review_revision4/README.md), [revision3](../native_review_revision3/README.md)
and [revision2](../native_review_revision2/README.md) remain historical.
Final chest/art/skin/head/hair, cap/shadow/PBR behavior, all animations/races/
clothing/combat/furniture and armor clearance are UNTESTED. No installed game/
profile/global NPC replacement. [Instructions](../../../../DEVELOPMENT.md).
