# Construction QA negative controls

These are measured **failed authoring trials**, not the current V6 candidate or
proof of production collision clearance. The reports retain their original
checker/input SHA receipts. Working profile hashes are historical snapshots;
the physical scene and complete bindings were the measured inputs. Iterative
trial paths can later contain a newer snapshot: compare the recorded scene SHA
before treating a rerun as reproduction of a particular report.
The exact common profile input for these four reports is retained as
`inputs/trial_profile_d82c30b15be6.json` (check its full SHA against each
report). This preserves the tested configuration without rewriting receipts;
it is not the final V6 profile.

- `v5_heel_footprint_failed.json`: V5 source-foot coverage passes, but each
  heel has 60 evaluated projection samples outside its sole and two heel-cap
  points without sole overlap. This distinguishes physical construction from
  merely covering the hidden foot with leather.
- `hip_rigid_waist_trial_failed.json`: the single-bone trial retained inherited
  Pelvis weights on some baked meshes. Actual edges deform, and Hip crosses
  BODY/continuous cloth in stride/sit.
- `hip_dq_group_name_failed.json`: the DQ trial preserves edge lengths, but
  newly assigned `Bip01 Pelvis.001` groups do not name the intended bone.
  Complete declared-weight readback fails; posed crossings also remain.
- `hip_dq_clearance_failed.json`: after correcting group names, constant DQ
  weights and edge rigidity pass, but real BODY/cloth crossings remain.
  Rigidity alone does not establish fit.

The construction checker is `tools/check_dark_seducer_construction.py`; run it
with Blender and `--study-dir`, `--profile`, optionally `--groups footwear` or
`--groups hips`, and `--output`. A failed group exits nonzero after writing its
receipt. No thresholds or broad attachment exclusions were added to make these
controls pass. Mounting-strip contacts are logged separately, with finite
visibility witnesses; BODY and continuous-cloth ingress are not intentional.
The final V6 retains the V5 analytic hip field and records rigid metal as an
open production issue. These failed rigid/DQ branches are not shipped fixes.
