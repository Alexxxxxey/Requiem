"""Read-only, same-camera V14/V15 outer hip-plate inspection.

Run with Blender --background --python THIS_FILE. Only diagnostic PNG/JSON files
beside this script are written. Neither input BLEND is saved or modified.
"""

import hashlib
import json
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector


HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[4]
SCALE = 0.0125
PROFILE = ROOT / "tools/body_assets/dark_seducer_frame_fit_v14.json"
CFG = json.loads(PROFILE.read_text())["geometry"]["skirt"]
ROWS = CFG["sculptedPlates"]["rows"]
COLS = CFG["sculptedPlates"]["columns"]
COUNT = ROWS * COLS
SCENES = {
    "v14": ROOT / "docs/assets/dark_seducer/frame_fit_v14/armor_t_pose.blend",
    "v15": HERE.parent / "armor_t_pose.blend",
}
PROFILES = {
    "v14": PROFILE,
    "v15": ROOT / "tools/body_assets/dark_seducer_frame_fit_v15.json",
}


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def lower_shape_metrics():
    records = {}
    for side in (-1, 1):
        obj = bpy.data.objects[f"Hip {side} / curved leaf 1"]
        points = np.asarray([v.co[:] for v in obj.data.vertices[:COUNT]]) / SCALE
        obj.data.calc_loop_triangles()
        faces = np.asarray([
            tuple(t.vertices) for t in obj.data.loop_triangles
            if max(t.vertices) < COUNT
        ])
        triangles = points[faces]
        normals = np.cross(triangles[:, 1] - triangles[:, 0],
                           triangles[:, 2] - triangles[:, 0])
        lengths = np.linalg.norm(normals, axis=1)
        normals /= np.maximum(lengths[:, None], 1e-15)
        by_edge = {}
        for face_index, face in enumerate(faces):
            for a, b in zip(face, np.roll(face, -1)):
                by_edge.setdefault(tuple(sorted((int(a), int(b)))), []).append(face_index)
        bends = []
        for edge, adjacent in by_edge.items():
            if len(adjacent) != 2:
                continue
            if any(i // COLS < 2 or i // COLS > ROWS - 3 or
                   i % COLS < 2 or i % COLS > COLS - 3 for i in edge):
                continue
            dot = np.clip(np.dot(normals[adjacent[0]], normals[adjacent[1]]), -1, 1)
            bends.append({
                "edge": list(edge),
                "rows": [i // COLS for i in edge],
                "columns": [i % COLS for i in edge],
                "centerNative": points[list(edge)].mean(axis=0).tolist(),
                "angleDegrees": float(np.degrees(np.arccos(dot))),
            })
        angles = [item["angleDegrees"] for item in bends]
        records[str(side)] = {
            "sourceFrontVertices": COUNT,
            "sampledInteriorEdges": len(bends),
            "anglePercentilesDegrees": {
                str(p): float(np.percentile(angles, p)) for p in (50, 90, 95, 99, 100)
            },
            "largestInteriorBends": sorted(
                bends, key=lambda item: item["angleDegrees"], reverse=True)[:20],
        }
    return records


def material_normal():
    material = bpy.data.materials.new("Read-only normal-direction diagnostic")
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    nodes.clear()
    geometry = nodes.new("ShaderNodeNewGeometry")
    multiply = nodes.new("ShaderNodeVectorMath")
    multiply.operation = "MULTIPLY"
    multiply.inputs[1].default_value = (.5, .5, .5)
    add = nodes.new("ShaderNodeVectorMath")
    add.operation = "ADD"
    add.inputs[1].default_value = (.5, .5, .5)
    emission = nodes.new("ShaderNodeEmission")
    output = nodes.new("ShaderNodeOutputMaterial")
    links.new(geometry.outputs["Normal"], multiply.inputs[0])
    links.new(multiply.outputs["Vector"], add.inputs[0])
    links.new(add.outputs["Vector"], emission.inputs["Color"])
    links.new(emission.outputs["Emission"], output.inputs["Surface"])
    return material


def views(label):
    scene = bpy.context.scene
    clay = bpy.data.materials.new("Read-only diagnostic neutral clay")
    clay.use_nodes = True
    shader = clay.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (.18, .18, .18, 1)
    shader.inputs["Metallic"].default_value = 0
    shader.inputs["Roughness"].default_value = .52
    scene.view_layers[0].material_override = clay
    camera = scene.camera
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = 18 * SCALE
    eye = Vector((120, -180, 91)) * SCALE
    target = Vector((12.3, -4.8, 74.2)) * SCALE
    camera.location = eye
    camera.rotation_euler = (target - eye).to_track_quat("-Z", "Y").to_euler()
    scene.render.resolution_x = scene.render.resolution_y = 1100
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.exposure = -.5
    scene.world.use_nodes = True
    background = scene.world.node_tree.nodes.get("Background")
    background.inputs["Color"].default_value = (.04, .04, .04, 1)
    background.inputs["Strength"].default_value = .3
    if scene.render.engine == "CYCLES":
        scene.cycles.samples = 48
    for obj in bpy.data.objects:
        if obj.type == "LIGHT":
            obj.hide_render = True
        elif obj.type in ("MESH", "CURVE"):
            obj.hide_render = not obj.name.startswith((
                "Hip 1 / curved leaf 0", "Hip 1 / curved leaf 1"))
    for name, location, energy, size in (
        ("Diagnostic broad grazing key", (48, -80, 92), 25, 38),
        ("Diagnostic gentle fill", (-30, -50, 65), 3, 50),
    ):
        data = bpy.data.lights.new(name, "AREA")
        lamp = bpy.data.objects.new(name, data)
        scene.collection.objects.link(lamp)
        lamp.location = Vector(location) * SCALE
        lamp.rotation_euler = (target - lamp.location).to_track_quat("-Z", "Y").to_euler()
        data.energy, data.size = energy, size * SCALE
        if "key" in name:
            data.shape = "DISK"
    upper = bpy.data.objects["Hip 1 / curved leaf 0"]

    def render(name):
        scene.render.filepath = str(HERE / f"{label}_{name}.png")
        bpy.ops.render.render(write_still=True)

    render("rear_oblique_clay")
    upper.hide_render = True
    render("lower_only_clay")
    scene.view_layers[0].material_override = material_normal()
    scene.view_settings.exposure = 0
    render("lower_only_normals")
    upper.hide_render = False
    render("rear_oblique_normals")
    if label == "v15":
        scene.view_layers[0].material_override = clay
        scene.view_settings.exposure = -.5
        upper.hide_render = True
        lower = bpy.data.objects["Hip 1 / curved leaf 1"]
        points = [lower.matrix_world @ v.co for v in lower.data.vertices]
        mins = Vector(tuple(min(v[i] for v in points) for i in range(3)))
        maxs = Vector(tuple(max(v[i] for v in points) for i in range(3)))
        target = (mins + maxs) / 2
        camera.data.ortho_scale = 28 * SCALE
        for view_name, location in (
            ("front_oblique", (120, 180, 91)),
            ("lateral", (210, -10, 90)),
        ):
            eye = Vector(location) * SCALE
            camera.location = eye
            camera.rotation_euler = (target - eye).to_track_quat("-Z", "Y").to_euler()
            render(f"lower_full_{view_name}_clay")


receipt = {
    "status": "MEASURED; bounded actual-mesh shape diagnostics, no acceptance threshold",
    "scope": "Saved T-pose lower-leaf outer/front triangles, both sides. Dihedral statistics exclude the outer two source-grid rows and columns, closed inner shell, rim and trim. Render inspection isolates positive-X upper/lower cores; hidden wrists, body, cloth and trim do not mask the surface. This does not establish contact, full-art, animation or native acceptance.",
    "sourceGrid": {"rows": ROWS, "columns": COLS},
    "inputSha256": {str(p): sha(p) for p in (*SCENES.values(), *PROFILES.values())},
    "checkerSha256": sha(Path(__file__).resolve()),
    "rearCameraNative": {"eye": [120, -180, 91], "target": [12.3, -4.8, 74.2], "orthoScale": 18},
    "models": {},
}
for label, scene_path in SCENES.items():
    bpy.ops.wm.open_mainfile(filepath=str(scene_path))
    receipt["models"][label] = lower_shape_metrics()
    views(label)
receipt["artifacts"] = {path.name: sha(path) for path in sorted(HERE.glob("v1[45]_*.png"))}
(HERE / "plate_outer_surface_shape_review.json").write_text(json.dumps(receipt, indent=2) + "\n")
print("PLATE_SURFACE_VISUAL_AUDIT_DONE", flush=True)
