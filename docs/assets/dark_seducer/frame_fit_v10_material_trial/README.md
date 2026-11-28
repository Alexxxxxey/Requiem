# V10 woven textile — same-geometry material control

IMPLEMENTED / TESTED bounded material-only comparison. The candidate extends
the existing armor material owner with opt-in `woven_textile_v1`; historical
V9 shaders are unchanged. Only the three skirt textile materials are affected.

[Paired actual views](fabric_before_after.png) · [editable control scene](material_trial.blend).

The cloth uses a physical rest-space `Garment weave` UV chart, rounded
interlaced warp/weft, restrained yarn irregularity, broad pigment variation,
matte roughness and a small soft fibre sheen. Dark-green base pigment and all
non-textile materials are retained. The first excessive sheen was reduced
before freezing these settings; superseded images are not final evidence.

[Settings](textile_sections.json), [full control profile](material_profile.json),
[read-only reproduction](reproduce_checks/material_trial.py),
[geometry/protected graph/image receipts](material_trial_review.json),
[legacy and active-graph negative checks](material_graph_review.json),
[manual visual inspection](material_visual_review.json) and
[sheet recipe](comparison_recipe.json).

Four camera/light pairs use the same actual V9 model. Positions, faces, full
weights and object matrices are equal; adding the physical cloth chart is the
only UV change. All non-textile graphs and the original V9 BLEND are unchanged.
Six historical shader graphs match the current legacy factory; eleven altered
active-graph controls are rejected, including five textile graph corruptions.

This is a material control, not final V10 geometry, cloth fit, motion or native
acceptance. The apparent V9 geometric stiffness is intentionally preserved in
these images. Root V10 owns the new cut/folds/hem/plates. No native export,
installed textures, external dependencies, gameplay or save state changes.
