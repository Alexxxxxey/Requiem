# Б4 on shared female Fit V1 — previous body revision

2026-11-17. STALE FOR FIT: this scene still uses the earlier narrow body profile.
Body revisions2–3 broaden shoulders/pelvis and limbs; armor work is deferred until its
silhouette is reviewed. Old checks below apply only to this archived fit.

IMPLEMENTED separate offline armor consumer of selected build3.
Original [approved Б4](../concept_b4_front_back.png) and archived original-body
blockout are unchanged. This is a rough construction, not the finished armor.

Current palette follows the later explicit user choice: dark-grey metal,
dark-green skirt, silver trim and black leather. The authoring JSON owns these
placeholder shaders; archived original-body/violet renders remain historical.

- `dark_seducer_b4_fit_v1.blend`: shared body with source/Fit keys and separate
  armor objects, reference rig, proxy head/hair and studio.
- `dark_seducer_b4_fit_v1_review.glb`: static A-pose review copy.
- `front.png`, `side.png`, `back.png`, `threequarter.png`: actual Cycles views.
- `scene_report.json`: shared profile identity, bounded fit/geometry evidence.

The body is consumed from [the independent body resource](../../bodies/female_fit_v1/README.md),
not copied into a second morphology owner. Existing source-fitted cuirass,
bracers and greaves use the modified surface. Keep compact shoulders, covered
chest/open abdomen/back, leather hands/feet, skirt/no trousers and bare knees.
Source topology/UV/weights remain credited Robert/Moranar; armor geometry is
the existing separately authored Requiem blockout. No final body/armor texture,
native armor NIF or creature record replacement exists yet.

TESTED: same body profile/keys/UV/weights in both scenes, rest-pose skirt source
vertex envelope and wrist/shin limits, finite nonzero-area evaluated geometry,
static GLB reimport/bounds and four-view visual inspection. Body parts/plate
overlaps, definitive Б4 contours/fastenings, final head/hair and native motion/
skin/clearance remain unfinished / UNTESTED. This is not a game-ready model.
The current body receipt explicitly does not rerun this stale armor consumer.
