# Current bed motion: next improvements — 2026-11-21

AUDITED / PROPOSED / NOT IMPLEMENTED. The user provisionally likes the latest
roll and asks what else could improve. Gameplay, animation banks, pillows,
body meshes and balance remain unchanged during this review.

## Findings and suggested order

1. **Edge sitting and pacing.** The torso stays nearly upright through much of
   the preparation, then leg transfer/recline is concentrated around2.0–3.2s.
   The body is moving, not frozen: Pelvis travels toward the edge. Visually,
   a clearer hip/knee bend and a small forward counter-lean would make the
   sit read better. Put the supporting palm down deliberately and establish
   the seated bearing before bringing the legs onto the mattress. Redistribute
   the existing time rather than simply speeding the whole clip.
2. **Reclining.** Let the supporting arm, shoulders and head settle in sequence,
   with less uniform backward movement. This is an acting proposal; sampled
   support/contact checks do not simulate weight or certify naturalness.
3. **Supine rest.** Feet are38.11 units apart versus13.24 between hip joints.
   This is not an anatomical pass/fail threshold; the visible pose looks spread
   and held. Bring the legs closer, soften knee/ankle/wrist poses and consider
   less formal hand placement. The1.7s loop also moves Head vertically0.67 units
   versus Chest0.26; try a longer/quieter cycle with steadier pillow contact.
   Prone rest already has a6.87s subtle loop and fixed hand contacts; lower priority.
4. **Final approach.** The existing physical slow-down and directional final
   steps are present. In the two successful native cases the final turn lasts
   1.47/1.65s, followed by a separate placement/final step before lying.
   Explore anticipating the facing change during the last walking steps,
   preserving existing reservations, admission, floor support and transfer rules.
   Native turn groups do play: this is not evidence of an idle rigid-foot spin.

![Current edge-sit and recline](supine.gif)

[Early mount contact sheet](mount_female_front.jpg) ·
[Current supine rest](rest_supine_female_top.jpg) ·
[Actual owner phases](native_case_1.jpg)

## Evidence and limits

[Receipt](receipt.json): current packed lowpillow bank, original Robert male/
female and correctly attached native Head. Sample both directions at60Hz for
early prone entry0–3.2s, supine entry0–4.8s and both complete rest loops. Render
at12Hz from side/top against the actual common02 bed and measured floor height;
inspect representative frames for both bodies. This is not a claim of manually
reviewing every rendered frame. All sampled nonadjacent forearm versus head/
neck/chest and opposing-leg triangle pairs show zero crossings. Adjacent skin,
palms, clothes, forces and every body/head/model are outside this check.

[Native phases](native_phases.json), [log](native.log): both ordinary Robert
NPCs complete approach, final alignment, entry, short rest and rise through the
actual existing night-rest owner, in an isolated Shenk's Shovel scene. The bed
record/model/transform is cloned without ownership solely in that disposable
world; female uses the prone choice, male the supine choice. No gameplay code
or normal configuration/save is edited. Two starts from the known accessible
side pass. The initial opposite start was blocked (female FAIL, male PASS),
and its camera was obstructed. Retain that [first log](native-first-pass.log);
it is excluded from visual/approach acceptance. No route repair or exhaustive
circulation audit was performed. A little of the initial actor silhouette is
cropped in the corrected camera; the edge/turn/lying views are unobstructed.

The read-only `audit_sleep_roll.py` helper now also accepts `--variant 2`,
`--phase rest` / `rise`, and `--full-bed`. Its original default sampled joints
match the previous accepted audit exactly; installed bank hashes are unchanged
([compatibility receipt](compatibility.json)). Render inputs/logs remain under
`/private/tmp/requiem-bed-opportunities-20261121`; representative images and
receipts are retained here. These are candidates for the next task, not new
DECIDED animation behavior.
