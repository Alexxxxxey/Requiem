# Built-in pillow pilot — 2026-11-21

Historical pilot. The user subsequently authorized the [full ordinary-bed rollout](rollout/README.md), now installed and independently checked. The scope and pending-rollout statements below describe only this earlier pilot.

DECIDED / IMPLEMENTED / INSTALLED TRIAL. Final appearance acceptance and the
whole-game rollout are UNTESTED/pending manual review. The early flat trial
was user-rejected; the installed version uses the original portable pillow
geometry with unchanged XY/UV/contour and80% Z. The user's limit is no more
than one-third compression. Source game/dependency files remain read-only.

## Native images

- [Current original-shape pillow, side view in OpenMW](original_shape_side.png).
- [Ordinary female Robert, native supine loop at Shenk's](original-shape-sleep.png).
- [Rejected excessively flat trial](rejected_flat_side.png).

These are actual OpenMW captures of the placed single bed, not Blender
renders. The live-loop capture proves startup/display of that group only;
it does not certify torso/leg bearing, natural acting or all head/body scales.
The additional `original-shape-side.png` is another loop frame, despite its
historical scratch filename; the clean empty-bed profile is `original_shape_side.png`.
The normal configuration/save files were not changed by the isolated viewer.

## Installed scope

| Native reference | Location | Model | Built-in pillows | Loose pillows removed |
|---|---|---|---:|---|
| Morrowind.esm:028371 | Caldera, Shenk's Shovel | Common single02 | 1 | 028372 |
| Morrowind.esm:028387 | Caldera, Shenk's Shovel | Common canopy double06 | 2 | None; old integrated pillow island removed |
| Morrowind.esm:03f7a8 | Ald-ruhn, Temple | Dunmer16, reversed head end | 2 | 03f791,03f792 |
| Morrowind.esm:02a3d1 | Caldera, Mining Bunkhouse | Common bunk01, both tiers | 2 | 04f52a,04f52d |

Four owned ACTI clones are delivered in all three core addons. Only NAME
changes on those four placed beds; their source reference, transforms,
ownership/faction/rental fields and existing direction binding stay intact.
Only the five explicit ordinary MISC references receive DELE. Portable,
quest, floor and hammock pillows elsewhere are unchanged. The canopy's
integrated pillow faces are removed without changing mattress/frame vertices,
UV, material or collision blocks. Original MISC pillow shape/texture is then
part of each owned bed model. Seven pillow meshes cover five actual berths.

The geometry builder measures the actual mattress surfaces. The bunk's old
upper anchor was about5 units above its mattress; only the owned alias now
uses the measured upper/lower surfaces. Original models/profiles remain.

`lowpillow` is the shared owner's support suffix, not a parallel furniture
system. Both imported sleep choices are fitted to a measured conservative
upper hull of the original pillow, including mirrored sides/double lanes.
The new `requiem_bed_lowpillow.kf` bank has1552 groups on each rig and matching
zero-blend sidecars. Existing bed banks/hammock curves are byte-identical;
the existing fine-height stride groups are reused. No gameplay script, saved
field, balance change or old-save migration is introduced.

## Checks and limits

- [Installed model/record receipt](installed.json): source/output hashes,
  exact references, measured pillow dimensions/berths and addon hashes.
- [Animation installation](animation_install.json): two additional banks,
  sidecars and unchanged original-bank proof.
- [Geometry and edit scope](geometry_and_records.json):40 original Robert
  male/female × entry side × pose × berth cases against actual pillow
  triangles, including face/edge samples; original XY extent and80% Z;
  all three addons retain unrelated record bytes/order and bed permissions.
- [Bank structure](bank_structure.json):1552 groups,3104 neutral endpoints
  and1552 closed rest loops per rig; no existing group is overridden.
- [Native parser](niftest.log): four owned NIFs/two new KFs.
- [Furniture owner checks](owners.log): five existing fixtures cover bunk
  capacity, sharing/reservations, admission, last approach and current-save
  owner/transfer state. This is not a native save-reload receipt.

Native evidence is limited to Shenk's single bed and ordinary female Robert
in the isolated viewer. Native PLAYER entry/rest/rise, remaining pilot berths,
both poses on all races/heads/outfits/scales, actual beast appearance and
native current-save reload remain UNTESTED. Back/leg bearing and neck/elbow
presentation still need manual assessment; earlier v5 offline passes do not
override the user's native visual rejection. Circulation is deliberately
deferred. The remaining placements across the35 base models have not been
converted by this pilot.

Reproduce through [the development workflow](../../DEVELOPMENT.md#sleep-anatomy-pillow-support-and-transfer-frames--2026-11-20).
The source recipe is `tools/animation_assets/furniture_study/bed_pillows_v1.json`;
the measured hull is `bed_pillow_support_v1.json` beside it. Rebuild the hull
and fitted source files before the additional bank. No commit or ZIP created.
