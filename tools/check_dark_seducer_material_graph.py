"""Read-only armor material graph regression and active-link negative checks.

Run with Blender --background --python FILE -- --reference-scene V7_A.blend
--reference-profile V7.json --scene CANDIDATE.blend --profile CANDIDATE.json
--output material_graph_review.json. Only the report is written.
"""
import argparse
import hashlib
import json
from pathlib import Path
import sys

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
import blender_dark_seducer_blockout as renderer
from verify_requiem_body_scene import verify_owned_armor_material


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def value(data):
    try:
        return list(data)
    except TypeError:
        return data


def graph_signature(material):
    properties = ('operation', 'blend_type', 'interpolation_type', 'feature',
                  'distance', 'noise_dimensions', 'normalize', 'bands_direction',
                  'wave_profile', 'wave_type', 'uv_map')
    return dict(color=list(material.diffuse_color),
        nodes=[dict(name=node.name, type=node.bl_idname,
            properties={key: getattr(node, key) for key in properties if hasattr(node, key)},
            inputs=[(socket.name, value(socket.default_value) if hasattr(socket, 'default_value') else None)
                    for socket in node.inputs]) for node in material.node_tree.nodes],
        links=sorted((link.from_node.name, link.from_socket.name, link.to_node.name, link.to_socket.name)
                     for link in material.node_tree.links))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ('reference-scene', 'reference-profile', 'scene', 'profile', 'output'):
        parser.add_argument('--' + name, type=Path, required=True)
    args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
    paths = [args.reference_scene, args.reference_profile, args.scene, args.profile]
    before = {str(path.resolve()): digest(path) for path in paths}
    reference = json.loads(args.reference_profile.read_text())
    current = json.loads(args.profile.read_text())
    bpy.ops.wm.open_mainfile(filepath=str(args.reference_scene.resolve()))
    absent_reference=[name for name in reference['surfaceDetails'] if name not in bpy.data.materials]
    legacy = {name: graph_signature(bpy.data.materials[name]) for name in reference['surfaceDetails'] if name in bpy.data.materials}
    renderer.ARMOR_PROFILE = reference
    renderer.MATERIALS = {}
    for name in reference['surfaceDetails']:
        cfg = reference['materials'][name]
        probe = renderer.material('Legacy shader probe / ' + name, cfg['color'], cfg['metallic'], cfg['roughness'])
        renderer.MATERIALS[name] = probe
    renderer.armor_surface_details()
    legacy_equal = {name: graph_signature(renderer.MATERIALS[name]) == graph
                    for name, graph in legacy.items()}
    assert all(legacy_equal.values()), ('Legacy material graph changed', legacy_equal)

    bpy.ops.wm.open_mainfile(filepath=str(args.scene.resolve()))
    retained = {}
    for name, graph in legacy.items():
        if (current['materials'].get(name) == reference['materials'].get(name)
                and current['surfaceDetails'].get(name) == reference['surfaceDetails'].get(name)):
            retained[name] = name in bpy.data.materials and graph_signature(bpy.data.materials[name]) == graph
    assert all(retained.values()), ('Retained candidate material graph changed', retained)
    active = {};absent=[]
    for name, detail in current['surfaceDetails'].items():
        if detail.get('surfaceModel'):
            if name not in bpy.data.materials:
                absent.append(name)
                continue
            verify_owned_armor_material(bpy.data.materials[name], current['materials'][name], detail, renderer.S)
            active[name] = detail['surfaceModel']
    expected_active={name for name,detail in current['surfaceDetails'].items() if detail.get('surfaceModel') and name in bpy.data.materials}
    assert set(active)==expected_active
    assert {'Leather','Metal','Edge'}.issubset(active)
    if any(detail.get('surfaceModel')=='woven_textile_v1' for detail in current['surfaceDetails'].values()):
        assert {'Skirt cloth','Cloth facing'}.issubset(active)
    negatives = []

    def rejected(name, label, alter):
        material = bpy.data.materials[name].copy()
        alter(material, material.node_tree.nodes['Principled BSDF'])
        try:
            verify_owned_armor_material(material, current['materials'][name], current['surfaceDetails'][name], renderer.S)
        except AssertionError as error:
            negatives.append(dict(case=label, material=name, status='PASS rejected altered active graph', reason=str(error)))
        else:
            raise AssertionError(('Invalid active shader was accepted', name, label))
        finally:
            bpy.data.materials.remove(material)

    rejected('Leather', 'disconnected base pigment',
        lambda mat, shader: mat.node_tree.links.remove(shader.inputs['Base Color'].links[0]))
    rejected('Leather', 'wrong pigment anchor',
        lambda mat, shader: setattr(shader.inputs['Base Color'].links[0].from_node.inputs[1], 'default_value', (.5, .1, .1, 1.)))
    rejected('Metal', 'disconnected roughness',
        lambda mat, shader: mat.node_tree.links.remove(shader.inputs['Roughness'].links[0]))
    rejected('Metal', 'wrong brushing stretch',
        lambda mat, shader: setattr(mat.node_tree.nodes['Own metal brushing direction'].inputs[1], 'default_value', (1., 1., 1.)))
    rejected('Metal', 'oversized normal relief',
        lambda mat, shader: setattr(shader.inputs['Normal'].links[0].from_node.inputs['Distance'], 'default_value', .1))
    rejected('Leather', 'wrong pore model',
        lambda mat, shader: setattr(mat.node_tree.nodes['Own leather cell boundaries'], 'feature', 'F1'))
    textile=[name for name,model in active.items() if model=='woven_textile_v1']
    if textile:
        name=textile[0]
        rejected(name,'disconnected textile chart',
            lambda mat,shader: mat.node_tree.links.remove(mat.node_tree.nodes['Own subtle textile pigment variation'].inputs['Vector'].links[0]))
        rejected(name,'wrong textile chart',
            lambda mat,shader: setattr(mat.node_tree.nodes['Own sewn textile chart'],'uv_map','Unrelated UV'))
        rejected(name,'wrong physical yarn pitch',
            lambda mat,shader: setattr(mat.node_tree.nodes['Own textile physical yarn pitches'].inputs[1],'default_value',(1.,1.,1.)))
        rejected(name,'wrong fibre sheen',
            lambda mat,shader: setattr(shader.inputs['Sheen Weight'],'default_value',.95))
        rejected(name,'disconnected interlaced yarn relief',
            lambda mat,shader: mat.node_tree.links.remove(mat.node_tree.nodes['Own textile relief with fine fibres'].inputs[0].links[0]))
    for name in active:
        verify_owned_armor_material(bpy.data.materials[name], current['materials'][name], current['surfaceDetails'][name], renderer.S)
    unchanged = all(digest(Path(path)) == sha for path, sha in before.items())
    assert unchanged
    result = dict(status='PASS material graph regression and negative controls',
        inputSha256=before, checkerSha256=digest(Path(__file__)),
        legacyGraphEquality=legacy_equal, retainedCandidateGraphEquality=retained,
        activeModels=active, negativeControls=negatives,
        declaredReferenceModelsAbsentFromScene=absent_reference,
        declaredModelsAbsentFromScene=absent,
        inputFilesUnchanged=unchanged,
        scope=f'Actual serialized source shader graph versus fresh legacy factory, active candidate link/value checks and {len(negatives)} rejected graph mutations. Unused declared materials absent from the saved scene are recorded separately, not claimed as tested actual graphs. Visual contrast is separately inspected in paired real renders; native materials remain UNTESTED.')
    args.output.write_text(json.dumps(result, indent=2) + '\n')
    print('MATERIAL_GRAPH_REVIEW', args.output, flush=True)


if __name__ == '__main__':
    main()
