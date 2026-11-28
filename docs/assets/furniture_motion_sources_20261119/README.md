# Furniture motion source studies — 2026-11-19

INITIAL SOURCES: IMPLEMENTED / GENERATED / OFFLINE REVIEW. The later
[human tier35 side V3 contact correction](kimodo_side_table_v3/README.md) is installed;
the other source studies remain offline. User supplies
`Sit To Stand.fbx`, asks to improve lateral seating with Kimodo and proposes
stepping over a bench from behind before sitting; then supplies `Sitting
Idle.fbx` for floor cushions. This task produces inspectable source studies,
not a replacement of the installed13-height/three-route furniture set.

## Latest user direction — V3 contact correction

2026-11-20: table/chair clipping supersedes V2. The existing human tier35
bank now uses fitted V3 contacts and a matched reverse rise; other tiers and
beasts are unchanged. See the installed correction linked above.

## Historical user direction — side V2

The rear bench overstep is **REJECTED / SHELVED** as unnatural. Side V1 is
rejected as too cautious. [Side V2](kimodo_side_v2/README.md) keeps the torso
higher during the lead/follow approach, then lowers back onto the chair in
one shorter movement. Its raw source remains offline; the approved fitted human tier35 trial is
historical; the current bank uses the later V3 contact correction (link above).
The studies and measurements below describe the earlier source work and
are retained as provenance, not current approval for integration.

## Delivered studies

- `sit_to_stand`: unchanged Mixamo input69 poses/30fps/2.266667s, retargeted
  onto original Robert. `reversed_sit.kf` and `reversed_preview/preview.gif`
  provide reversed playback as a lowering reference. Reversal does not
  establish correct weight transfer or a production sit transition.
- `sitting_idle`: unchanged Mixamo input327 poses/30fps/10.866667s. It is an
  asymmetric floor pose: one raised knee, the other folded leg and an arm
  resting on the knee. It needs a larger forward footprint than our existing
  crossed-leg cushion pose. Preview is on the floor; fitting raised pads,
  entering/leaving that asymmetric pose and a runtime idle loop remain open.
- `kimodo_side`: six full-body keyframes derived from the existing right-side
  chair choreography and mapped onto fixed-length SOMA77. Kimodo generates
  120frames/30fps on MPS in10.880s. Native KF carries the result on Robert.
- `kimodo_bench`: seven-key first attempt, then ten-key refinement,150frames/
  30fps. The second diffusion pass takes9.750s. Explicit lift/cross/plant goals
  reduce the raw contact errors. Requiem-side offline leg IK then fixes planted
  foot poses and adds smooth lift envelopes. It preserves native limb lengths;
  eight samples reach the existing reach limit. `raw_v1` retains the first
  failed generation and its native contact evidence.

All previews are offline original Robert skin/weights, with a cropped-head
body reference. Brown/grey boxes are illustrative test furniture, not game
meshes. They are not native OpenMW captures or player-control tests.

## Measured checks and remaining defect

The two imported source clips rebuild deterministically, contain finite
tracks and keep Bip01 translation zero.61 sampled original Robert leg-skin
poses per clip have no cross-leg triangle intersections. Kimodo side and
polished bench each pass121 original Robert leg-skin samples without cross-leg
intersections. These checks do not cover every body/body intersection.

Kimodo's raw constraint error is approximate: side key joint (hips/hands/feet) mean/max2.32/
4.48cm; bench4.08/11.26cm. These are raw SOMA key measurements, not guarantees
of contact on Robert. Official model post-processing is disabled; its optional
motion_correction package was not installed or tested. We use public APIs and
Requiem-owned offline contact polish without patching the SDK.

KNOWN ISSUE: the polished bench has one sampled left-calf intrusion at about
2.152s (eleven ankle-part vertices, a skinned part that contains BOTH legs).
The first raw pass had20 intrusion records; the second had6. Simply advancing
the trailing foot worsened leg intersections, so that experiment was discarded.
Changing furniture to hide the contact was also discarded. Final boxes retain
height35/depth18/width150 and table inner edge44, with no seat offset. The
remaining defect needs a revised pelvis/knee trajectory. Bench admission and
full triangle/mesh/table clearance are NOT CERTIFIED; do not install this clip
as a generally usable rear approach. Real benches are wider/deeper and use
several heights, so the test prop is not a universal furniture fit.

At the initial source-study stage, installed chair/cushion, Run/Sprint/Jump
resources and script registration were unchanged; `installed_resource_hashes.json` records their hashes. Slow, Fast,
historical Kimodo V4 and current running-jump regressions PASS after adding the
shared builder's furniture branch. No gameplay, input, cost, reservation,
camera, NPC routing, RU/EN or current-save behavior changes.

## Reproduction and provenance

Imported FBX hashes/frames are pinned in each `import_receipt.json`; original
FBXs remain read-only in Downloads. Source NPZ contains skeleton motion only,
not the downloaded character mesh. Model/source revisions, original body hash
and local setup are in `receipt.json` and `environment.txt`. The removed
2026-11-18 temporary Kimodo setup was recreated in a new2026-11-19 directory;
full text-model inference was not restored or retested. Constraints-only
in-betweening needs the1.13GB official motion checkpoint, not the large LLM.
The pinned SDK and optional native encoder source stay outside the repository.

Use `tools/prepare_furniture_motion_study.py` with the central
`tools/animation_assets/furniture_study/*.json` recipes, then the existing
`tools/kimodo_motion_study.py --constraints-only --constraints ...` wrapper.
SOMA77→30 constraints are resolved on CPU before public float32/MPS conversion.
No monkey-patching or upstream edits. `tools/review_furniture_motion_study.py`
rebuilds the native source, applies optional `bake_furniture_contacts.py`
polish and writes its bounded checks/scene. Render with the existing
`render_kimodo_study.py --full-clip --scene ...` pipeline. Runtime integration
must extend chair_motion/chair_actor, keep existing side fallbacks and require
clear rear/front support, bench sweep and table clearance before selection.

Primary API references: [Kimodo constraints](https://research.nvidia.com/labs/sil/projects/kimodo/docs/user_guide/constraints.html),
[limitations/contact post-processing](https://research.nvidia.com/labs/sil/projects/kimodo/docs/key_concepts/limitations.html).
