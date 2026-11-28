# Integrated bed pillows: full ordinary-bed rollout — 2026-11-21

DECIDED / IMPLEMENTED / INSTALLED. The user explicitly requested expanding the
pilot to the other beds and independent checking before their later game review.
All35 ordinary vanilla bed models used by the installed Morrowind/GOTY/Cities
world now have the original portable pillow geometry integrated into owned NIFs.
Original XY/UV/contour and80% Z are retained; maximum permitted flattening remains
one third. Wide beds get two normal-sized pillows; each bunk tier gets one.
Hammocks, bedrolls and decorative STAT bedding remain outside this rollout.

The survey covers698 references in357 cells,839 berths.47 owned NIF variants
include12 reversed-head alternatives. The source bed's ACTI ID normally remains;
101 opposite-head references select a reversed variant. Original reference IDs,
DATA transforms, ownership/rental fields and scripts remain. In particular,
Kolfinna's two overlapping, differently scripted bed records both retain their
own identities and scripts. The models retain frame/material/collision blocks;
only the old canopy01/06 pillow faces are removed before adding the new pillows.
Four-vertex decorative fabric flaps are excluded from mattress measurements.

876 exact generic loose pillow references on/in mattresses are removed, with
last-loaded Cities overrides handled explicitly. This includes one reviewed
pillow mostly sunk into Murberius Harmevus's mattress. Four collector pillows
at Drarayne Thelas's bed are instead moved onto her existing floor stacks;
collectible counts, unique quest pillows, inventory/CONT stocks and other
floor/decor pillows remain. [Survey exceptions](survey_exceptions.json).
No blanket MISC override or dependency edits.

The existing bed owner reads `fixedHead` model metadata to avoid applying the
old placed180° direction twice. Reversed aliases carry the corresponding
negative XY anchor and yaw180. Old loose/hammock profiles retain their placed
rules. The measured original-pillow upper hull now includes the full set of
wide-bed lane offsets. Only the two existing `lowpillow` extension banks were
refitted; original `requiem_bed.kf` and hammock curves remain unchanged. Current
save fields, random episode choices, permissions and reservations are retained.
No balance change or old-save migration.

## Native images

These are actual isolated OpenMW captures, with ordinary female/male Robert
and normal heads, without optional Requiem Visuals BODY overrides.

- [Common double bed](common_double.jpg), [Dunmer bunk tiers](dunmer_bunk.jpg),
  [canopy pillow close-up](canopy_detail.jpg).
- [Eight Plates, Robert supine loop](eight_plates_sleep.jpg),
  [originally tilted bed](tilted_bed.jpg), [preserved collector floor stock](collector_stock.jpg).
- Every source model/head-end/berth sample, empty: [1–20](models_1.jpg), [21–40](models_2.jpg).
- Female pose1: [41–60](models_3.jpg), [61–80](models_4.jpg).
- Male pose2: [81–100](models_5.jpg), [101–120](models_6.jpg).
- Placed follow-ups, including Cities/reversed Tribunal/canopy:
  [1–20](special_1.jpg), [21–30](special_2.jpg).
- Tilted Seryne Relas and buried-pillow Pelagiad cases: [six views](final_1.jpg).

Root visually inspected all156 captures. The first canopy view was obstructed
by its post; the Shenk's follow-up shows the pillows closely. The first two
native passes preceded the last embedded-pillow removal (875 deletions); the
final pass verifies698 beds /876 deletions. Captures show recognisable pillow
volume and the two selected resting groups, not a full entry/rise playback.

## TESTED evidence

- [Installed receipt](installed.json): all47 source/model hashes, exact reference
  whitelist, mattress/pillow geometry and addon hashes.
- [Actual geometry/head contacts](model_contacts.json):47 models,408 ordinary
  male/female Robert × side × pose × berth cases against the actual appended
  pillow triangles; original XY/UV and80% Z; original frame/collision materials.
- [Final installed native-record scope](installed_record_scope.json): all three
  core language layers, winning Cities references, unchanged unrelated records,
  original bed ownership/placement and collector fields, different Kolfinna
  scripts. Core has869 deletion overrides; Cities has21,14 overlapping core.
- [Native world resolution](final_captures.json): real OpenMW readback of all
  698 expected models and876 deleted loose references. [Native log](native-final.log).
- [Native model captures](models_captures.json) / [placed follow-ups](special_captures.json)
  include exact cases and ordinary-Robert settings. Corresponding full logs are
  `native.log` and `native-special.log`.
- [Bank structure](bank_structure.json):1552 groups,3104 neutral endpoints and
  1552 closed loops on each rig; no original group override.
- [Native parser](niftest.log):47 NIFs and2 extension KFs.
- [Existing furniture owners](owners.log):5 Lua syntax checks /5 owner fixtures,
  including current-format save/load, reservations, approach and the new
  reversed-head no-double-rotation regression.
- [Reproducibility](reproducibility.json): all5 addon binaries and model-profile
  output rebuild byte-identically from the installed authoring state. The
  standard Cities builder also reproduces its two patched addons exactly.

Native logs retain fixture/startup warnings about missing new-game video,
repeated probe-script attachment and a graphics-driver texture-unit message;
there were no missing/unsupported bed groups or failing world assertions.
Normal game configuration and saves were not edited; only owned fixture PIDs
were stopped. [Installed extension-bank hashes](animation_install.json).

## UNTESTED / remaining limits

This verifies the installed model/reference set and representative native
appearance, not a visual visit to every one of the698 beds. Full PLAYER/NPC
entry/rest/rise, native current-save reload, every race/head/outfit/scale and
beast appearance remain UNTESTED. Earlier user concerns about natural body
bearing, elbows/neck and transition acting are not declared resolved by these
pillow checks. Final art acceptance remains with the user's manual review.
Exhaustive circulation checks stay deferred at their request.

Rebuild with the existing [development workflow](../../../DEVELOPMENT.md#sleep-anatomy-pillow-support-and-transfer-frames--2026-11-20).
The explicit authoring plan retains surveyed pillow transforms so deleted
Cities local objects do not lose their build inputs. This is authoring data,
not runtime legacy-save handling. No new gameplay registration, archive or
commit was made.
