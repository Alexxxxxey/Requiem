# Lateral run width audit — 2026-11-19

AUDITED / KNOWN ISSUE. Read-only investigation of the user's wide-leg
impression. No KF, gameplay, body, rig or balance values changed.

Historical v3 audit. [The subsequent v4 trial](../run_v4/README.md) implements
the approved narrowing; these measurements remain unchanged evidence.

The existing KF reader reconstructs241 uniformly spaced loop samples on the
explicit unmodified Robert `source_body.json` bind reference. Same rig/scale
for original Morrowind and archived v1/v2/current v3. World X is lateral;
joint centers are compared after subtracting the pelvis position.

| Mean lateral joint-center distance, native units | Original | v1 | v2 | v3 |
| --- | ---: | ---: | ---: | ---: |
| Hip joints | 13.214 | 13.218 | 13.218 | 13.218 |
| Knees | 16.386 | 15.804 | 15.971 | 15.971 |
| Ankles | 14.261 | 18.668 | 18.661 | 18.663 |

Current average ankle separation is30.87% greater than original, while hip
spacing is effectively the same and knee separation is slightly smaller.
Current ankle separation ranges16.876–19.862; original10.220–17.775.
It is therefore a persistently wider lower-leg/foot trajectory, not evidence
of a widened Robert pelvis or generally over-separated knees.

There is also a persistent lateral bias. In current v3 the left ankle is on
average4.119 units outside its own hip; right1.326. The left stays outside
its own hip throughout the loop (1.891–6.611). The right range is−0.128–2.967.
The broader separation already exists in v1; v3 knee-drive corrections
changed mean width by only0.0023 units versus v2. Current foot-heading checks
from the separate v3 audit are about4°/6°, so toe splay alone does not explain
the joint-center separation.

These metrics are **simultaneous ankle-center spacing**, not measured heel
placement at successive ground contacts. No claim is made about exact human
step-width norms, physical skin clearance, anatomical symmetry requirements
or new native visual acceptance. Original game animation is a comparison,
not a biomechanical gold standard. Contact reconstruction and a fresh native
front/back review remain UNTESTED; the earlier screenshots are held poses.

Research context: [Arellano & Kram, 2011](https://doi.org/10.1016/j.jbiomech.2011.01.002)
found a relatively narrow self-selected running step width in their10-person
sample, with higher energetic cost both above and below that preference.
[Wang et al., 2025, Table2](https://pmc.ncbi.nlm.nih.gov/articles/PMC12084628/)
shows substantial variation in preferred widths among13 male participants.
Neither study supplies a single mandatory width for this fictional character;
their contact-based measures cannot be directly equated with our ankle metric.

Recommended next art trial: bring foot trajectories closer to the body center,
review the larger left offset, and retain native hip spacing, leg lengths,
v3 knee recovery and existing root speed. The amount of narrowing is not yet
chosen or implemented. Review fronts/backs over the whole cycle, including
passing-leg clearance and planted-foot behavior, before accepting a correction.

[Full numerical evidence](audit.json) includes all input hashes, metrics and
sampled joint positions. Reproduce with standard Python, without inference
dependencies:

```sh
python3 tools/audit_kimodo_run_width.py --vanilla /private/tmp/requiem-run-width-20261119/source/xbase_anim.kf --asset docs/assets/kimodo_running_trial_20261118/native_robert/run_v4/previous_run.kf --label v3 --output /private/tmp/kimodo-width-audit.json
```

Extract vanilla read-only with OpenMW `bsatool`; the tool asserts the canonical
source SHA256. Current KF remains
`dc7ee1b3f866392768a99ab31fce428c5a24e5b9341d998bec6fcdb730de2a3d`.
