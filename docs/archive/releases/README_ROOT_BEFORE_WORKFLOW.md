# v0.96z81gs — Casting VFX static-record resolver fix

Fix for the huge white diamond / `marker_error` visuals introduced in v0.96z81gr.

Root cause: `animation.addVfx` expects a model resource path, while gr passed Morrowind STAT record IDs (`VFX_Hands`, `VFX_ConjureCast`) directly. OpenMW therefore attempted to load resources literally named `vfx_hands` / `vfx_conjurecast` and substituted `marker_error`.

This build resolves both STAT IDs through `types.Static.record(...).model` before calling `animation.addVfx`. If a static record cannot be resolved, the VFX component is skipped instead of ever passing the raw record ID, so the marker-error diamond cannot be spawned by this path.

The same shared VFX layer remains active for PLAYER and NPC casting.


## v0.96z81hp2 — Conjuration duration scaling
- Mystic Binding: Bound Weapon duration = base × (1 + Conjuration × 0.02), independent of spell-rank mastery.
- Stabilized Binding: Daedra duration scales by spell rank (+1/+2/+3/+4/+5% per Conjuration point for Novice..Master) and requires the matching mastery perk.
- Old fixed ×2 Mystic Binding and fixed ×1.5 Stabilized Binding are removed.
