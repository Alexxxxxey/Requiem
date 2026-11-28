# Dark Seducer Б4 — offline blockout V1

2026-11-17. IMPLEMENTED rough 3D volumes; NOT GAME READY. Original approved
[Б4](../concept_b4_front_back.png) remains authoritative. This is an actual
Blender mesh and its rendered views, not image-generated projections.

- `dark_seducer_b4.blend`: editable source-body reference rig, separate armor
  meshes/edge curves, proxy head/hair and studio. Blender4.5.16 LTS.
- `dark_seducer_b4_review.glb`: evaluated static A-pose, no production skin or
  native animation.155 visible objects /88875 triangles; not optimized.
- `front.png`, `side.png`, `back.png`, `threequarter.png`: actual Cycles CPU
  renders of the scene at900×1100. Materials are placeholders.
- `scene_report.json`, `verification.json`, `provenance.json`: bounded checks,
  source and artifact hashes. Source files and installed game are unchanged.

Read-only source: Robert's Bodies0.3, `Meshes/bbr/de_f.nif`, SHA256
`d8245a982758795baf710f299f6a4e7fe6986d15a825604c65433efdd3887bcd`.
Preserve17 visible source meshes,10730 vertices,39 bone references, source UVs,
normals and weights in the Blender scene. Four tiny engine BODY-selection
placeholder shapes are excluded. The source has no head; the neutral head and
hair volume here are authored placeholders. Display scale0.0125m/game unit is
an authoring convention, not an edit to game/race scale. Source T-pose arms are
rotated75° for this review. Do not export this authoring rig as a native skeleton.

Credits: **Robert, Razorpony, Bahamut, Moranar**. Installed `ReadMeEng.txt`:
“All meshes, textures and esp-files from the mod can be used anywhere without
asking, but don't forget about credits.” No Oblivion/Fullrest mesh or textures
were used. Dependency files remain read-only.

TESTED: Python syntax, source hash and exact stored vertex/weight preservation,
finite evaluated vertices/no zero-area triangles,1074 source vertices in the
skirt's height inside its smooth ellipse envelope, metal ends before hands/
knees/feet, four static rendered views, GLB import/object counts and exact
bounding-box roundtrip. The GLB exporter removes one reversed duplicate native
pelvis triangle: scene88876, exported88875. The `.blend` retains it. These
checks do not establish full surface clearance or deformation quality.

UNTESTED / unfinished: final Б4 contour fidelity/attachments, plate layering,
body-segment cleanup for final assembly, production skinning/articulation,
topology/optimization, native NIF export, face/hair, final UV/material textures,
OpenMW movements and player acceptance. The current game creature is unchanged.

Body assessment: the unmodified base looks slim mainly because of a narrow
waist, slender arms and little shoulder volume; the pelvis has more depth than
its front silhouette suggests. This is an artistic assessment, not a population
or medical claim. Seven other non-beast female raw meshes match the Dark Elf
geometry exactly; in-game racial scaling/textures were not compared. No change
to body proportions has been approved or made.

Reproduce using [DEVELOPMENT](../../../DEVELOPMENT.md#dark-seducer-б4-offline-blockout--2026-11-17).
Review the rough volumes before final detail/skin work or any game replacement.
