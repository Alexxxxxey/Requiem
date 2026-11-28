# Shared original Robert Run baseline — 2026-11-19

OFFLINE BASELINE, before the sole-height trial. Both bodies use the same
unchanged Slow Run,22/30s per cycle. No sex-specific animation is selected.

- [Four-view preview](comparison.gif): original male/female, front/side,
  synchronized loop. This is offline KF skinning, not footage from OpenMW.
- [Audit](audit.json): identical bind rigs;16 male/17 female visible meshes;
  241 leg-skin poses per body with exact triangle SAT and no intersections.
- `male_body.json` is an unmodified read-only export of Robert0.3 `de_m.nif`.
  Female reference remains the existing raw `source_body.json`; no sculpted
  body or female-pack mesh is used. Original NIF SHA256s are in the audit.
- Per-view receipts identify the raw bodies and KF hashes. The audit captured
  the installed KF before the new candidate was installed; its8560edd7… hash
  now identifies [the retained pre-fix KF](../run_foot_contact_20261119/before_run.kf).

Reproduce with `tools/audit_run_robert_bodies.py --asset
docs/assets/run_foot_contact_20261119/before_run.kf`. The authoring Python
environment and source NIF paths are documented in the tool/reference data.
The exporter retains the strict female17-mesh default and opts explicitly
into16 male parts. Dependencies remain read-only.

This baseline certifies neither ground contacts/sliding, native transitions,
upper-body/equipment contact nor game behavior. Current installed trial and
its narrower height correction: [foot support](../run_foot_contact_20261119/README.md).
