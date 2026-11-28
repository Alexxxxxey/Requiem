# Supported edge entry — 2026-11-21

DECIDED / IMPLEMENTED / INSTALLED / TESTED bounded. The user approves the first
two priorities of the [previous review](../bed_motion_review_20261121/README.md):
a clearer edge sit and less concentrated recline. Improve the first3.1 seconds
inside the existing authoring fitter. Supine-rest acting/breathing and the
approach turn remain proposed; no runtime approach change is made here.

Hold the hips near the edge while the last foot stays on the floor. Add a12°
forward counter-lean, advance the supported upper-back reference and move the
free arm with it. Plant the bracing palm before the second foot lifts at2.15s.
Return to the accepted reference during2.7–3.1s. The accepted later movement,
roll/arm timing, rest loops and6.4/4.8s entry/reverse durations remain unchanged.
All new art values are in `sleep_variants_v1.json.edgeEntry`.

![Packed game motion, slowed1.5×](entry.gif)

[Female front](female_front.jpg) · [Female top](female_top.jpg) ·
[Male front](male_front.jpg) · [Male top](male_top.jpg).
These views use the actual packed common KF, original Robert geometry,
attached native Head and the actual integrated-pillow common02 bed. Each view
retains115 frames at30Hz under its corresponding directory. Representative
frames were inspected, not every frame manually at full resolution.
[Both choices share the edited portion](render_equivalence.json).

## Verification and limits

- [Regression](regression.json): both bodies, both sides and both choices;
  palm/last-floor-foot overlap is0.183s, versus zero in the previous bank.
  The existing bank presentation lowers by one unit during1.7–2.3s. The test
  records its actual packed floor gap and compensates that known presentation
  offset only when measuring authoring sole drift. This does not certify zero
  physical sole penetration, forces or biomechanical balance.
- [Prone entry](prone/audit.json), [supine entry](supine/audit.json):60Hz sampled
  FK through3.8s. [Prone](prone/contacts.json) and [supine](supine/contacts.json)
  triangle checks at30Hz find no tested opposing-leg or nonadjacent forearm
  versus head/neck/chest crossings on either Robert body. Adjacent seams,
  palms and clothing are outside those triangle checks.
- 388 ordinary entry/reverse groups per rig may change;1164 other groups and
  unrelated/rest knots remain exact. Late transitions from3.1s remain within
  float precision. Reverse error is below0.001 unit. [Bank checks](bank.json)
  cover1552 finite groups, endpoints/closed loops/root. [Tier checks](tiers.json)
  cover all80 support offsets per applicable group. Both KFs pass `niftest`.
- [Native receipt](native.json), [log](native.log), [fixture](native_fixture):
  four complete actual night-rest-owner NPC approach/entry/rest/rise cycles,
  normal speed, female/male × prone/supine, on one known accessible side of an
  unowned clone of the installed Shenk's Shovel bed. All four PASS. Disposable
  configuration/save only; camera and pose selection are test controls.
  [Case1](native_case_1.jpg), [case2](native_case_2.jpg),
  [case3](native_case_3.jpg), [case4](native_case_4.jpg).
- [Installed hashes](installed.json). [Preserved hashes](preserved.json) cover47
  bedding meshes and both original body references. The main/hammock banks
  remain byte-identical to the pre-task snapshot. Runtime owners, current-save
  fields, random choice, pillow shapes, gameplay balance and dependencies do
  not change. Both native rigs are built; beast appearance remains unverified.

Final user acting approval, regular PLAYER UI/save replay, every placed bed,
route, outfit and replacement body remain UNTESTED. Exhaustive route checking
stays deferred to the user's manual art review. No migration, commit or ZIP.
