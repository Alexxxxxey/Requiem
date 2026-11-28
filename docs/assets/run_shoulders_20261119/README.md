# Run/Sprint shoulders — 2026-11-19

Later, user approves the small correction: [installed relaxed-shoulder V1,
before/after and rollback](relaxed_v1/README.md). This page/audit retain the
historical pre-correction measurement; they do not describe the new KF angles.

USER REPORT / READ-ONLY REVIEW. User feels shoulders are held too high in
ordinary Run and Sprint and asks whether that impression is real. No pose,
runtime animation, gameplay or body changes are made by this review.

[Shoulder close-ups](shoulder_sheet.png): actual original-male Robert skin,
front/back at three loop phases. Original raw body has no head; this cannot
show full-head or equipped in-game neck/shoulder appearance. These are cropped
offline render frames, not game footage. [Front](front_preview.gif) and
[back](back_preview.gif) preserve the complete rendered loops. Loops are
phase-normalized independently; these media compare posture, not cadence.
Per-view receipts pin exact bodies, resources and camera/scene settings.

The shoulders are measurably higher than native Idle. The offline views also
read as somewhat tense/shrugged, especially at Sprint peaks. This supports
the user's impression, but does not make the Idle pose a running-quality or
anatomical standard. Native vanilla Run is also elevated/asymmetric.

| Mean clavicle angle to torso horizontal | Left | Right |
| --- | ---: | ---: |
| Native Idle | −28.45° | −28.45° |
| Installed Slow Run | −13.95° | −7.47° |
| Installed Fast Run | −10.99° | −6.63° |
| Native vanilla Run | −17.49° | −2.07° |

Angles use each pose's Spine2→Neck axis, excluding overall root height and
forward lean. They describe clavicle bones, not whole-arm elevation. The
right side is higher on average in the current clips. Source-import angles
match written KF angles within0.101°Run/0.147°Sprint: no substantial additional
clavicle lift was introduced by the retargeter. The previously accepted Run
sole-height correction does not change these relative angles.

Different Robert/Mixamo head and neck bone origins are not interchangeable
anatomical landmarks. This audit does not establish a short-neck body defect
or authorize changing original Robert. Male/female bind rigs match exactly;
both original body NIF hashes were preserved. Source data/dependencies are
read-only. The available native UI showed the separate interior-review scene;
there is no new captured Run/Sprint validation here.

`audit.json` holds241 samples' summaries, source-angle errors, exact resource
hashes and bounded interpretation. Reproduce with:

```sh
/private/tmp/requiem-run-v4-20261119/venv/bin/python tools/audit_run_shoulders.py --vanilla /private/tmp/requiem-run-width-20261119/source/xbase_anim.kf
```

At this review's capture, Run was4e88dd4b… and Sprint210b6526…; no correction
was installed by the audit itself. The later user-approved4°trial is linked
above and preserves arm swing in the shoulder frame, torso, stride/cadence,
accepted grounding and gameplay speeds. Full-head/equipped native acceptance
remains UNTESTED.
