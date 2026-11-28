"""Export the read-only Robert bind mesh for owned offline art studies.

Uses the existing Cities NIF surface reader, plus the source's skin weights and
bone hierarchy. Does not write to dependencies or the installed game. Run the
companion Blender script on the resulting JSON; this is not a game NIF exporter.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import struct

import numpy as np

from build_offhand_throw_animation import Reader
from build_requiem_cities_side_room import surfaces

ROOT = Path(__file__).resolve().parents[1]


def export_body(source, expected_mesh_count=17):
    # Existing female studies retain the strict17-mesh default. The raw male
    # reference opts into its own16-mesh contract; neither body is modified.
    data = source.read_bytes()
    assert data.startswith(b'NetImmerse File Format, Version 4.0.0.2\n')
    matches = list(re.finditer(rb'[\x06-\x40]\x00\x00\x00(?:Ni[A-Z][A-Za-z0-9]+|RootCollisionNode)', data))
    header = data.index(b'\n') + 1
    assert struct.unpack_from('<I', data, header + 4)[0] == len(matches)
    reader = Reader(data)
    nodes, parents, shapes, shape_properties, stencil_modes = {}, {}, [], {}, {}
    for index, match in enumerate(matches):
        reader.pos = match.start()
        kind = reader.string()
        if kind == 'NiStencilProperty':
            end = matches[index + 1].start()
            stencil_modes[index] = struct.unpack_from('<I', data, end - 4)[0]
            continue
        if kind not in ('NiNode', 'NiTriShape'):
            continue
        name = reader.string()
        reader.take('iiH')
        values = reader.take('13f')
        matrix = np.eye(4)
        matrix[:3, :3] = np.reshape(values[3:12], (3, 3)) * values[12]
        matrix[:3, 3] = values[:3]
        nodes[index] = (name, matrix)
        reader.take('3f')
        properties = [reader.take('i') for _ in range(reader.take('I'))]
        has_bounds = reader.take('I')
        assert has_bounds == 0, (name, 'bounding box')
        if kind == 'NiNode':
            for _ in range(reader.take('I')):
                parents[reader.take('i')] = index
        else:
            shapes.append((index, name, reader.take('i'), reader.take('i')))
            shape_properties[index] = properties

    def world(index):
        matrix = nodes[index][1]
        return world(parents[index]) @ matrix if index in parents else matrix

    bones = {}
    for index, (name, _) in nodes.items():
        if not name.startswith('Bip01'):
            continue
        parent = parents.get(index)
        while parent is not None and not nodes[parent][0].startswith('Bip01'):
            parent = parents.get(parent)
        bones[name] = {'parent': nodes[parent][0] if parent is not None else None,
                       'world': world(index).tolist()}

    meshes = []
    geometry = list(surfaces(source, allow_untextured=True))
    assert len(geometry) == len(shapes)
    for (shape_index, name, geometry_index, skin), (texture, vertices, faces) in zip(shapes, geometry):
        # Robert's combined leg meshes have tiny dummy left BODY parts. They
        # are engine-selection placeholders, not pieces of the visible body.
        if len(vertices) <= 3 or not texture:
            continue
        assert skin >= 0, (name, 'visible body shape without weights')
        reader.pos = matches[skin].start()
        assert reader.string() == 'NiSkinInstance'
        skin_data, _, count = reader.take('iii')
        links = [reader.take('i') for _ in range(count)]
        reader.pos = matches[skin_data].start()
        assert reader.string() == 'NiSkinData'
        reader.take('13f')
        assert reader.take('I') == count
        reader.take('i')  # NiSkinPartition link, present in this 4.0.0.2 body
        weights, sums, native_spheres = {}, np.zeros(len(vertices)), []
        for link in links:
            inverse_bind = reader.take('13f')
            sphere_offset = reader.pos
            reader.take('4f')
            rows = [reader.take('Hf') for _ in range(reader.take('H'))]
            bone = nodes[link][0]
            assert bone in bones
            if rows:
                weights[bone] = rows
                native_spheres.append({'offset': sphere_offset, 'inverseBind': inverse_bind,
                                       'vertexIndices': [index for index, _ in rows]})
            for index, weight in rows:
                assert 0 <= index < len(vertices) and 0 <= weight <= 1.001
                sums[index] += weight
        assert reader.pos == (matches[skin_data + 1].start() if skin_data+1<len(matches) else len(data)-8)
        assert np.max(abs(sums - 1)) < .001, (name, sums.min(), sums.max())
        reader.pos = matches[geometry_index].start()
        assert reader.string() == 'NiTriShapeData'
        assert reader.take('H') == len(vertices) and reader.take('I') == 1
        vertex_offset = reader.pos
        reader.pos += 12 * len(vertices)
        assert reader.take('I') == 1
        normal_offset = reader.pos
        reader.pos += 12 * len(vertices)
        bounds_offset = reader.pos
        modes = [stencil_modes[p] for p in shape_properties[shape_index] if p in stencil_modes]
        meshes.append({'name': name, 'sourceTexture': texture,
                       'renderState': {'oneSided': 3 not in modes,
                           'faceDrawMode': modes[-1] if modes else 1,
                           'origin': 'NIF NiStencilProperty; default CCW backface culling'},
                       'vertices': vertices[:, :3].tolist(),
                       'normals': vertices[:, 3:6].tolist(),
                       'uv': vertices[:, 6:8].tolist(),
                       'faces': faces.tolist(), 'weights': weights,
                       'nativeLayout': {'world': world(shape_index).tolist(),
                           'vertexOffset': vertex_offset, 'normalOffset': normal_offset,
                           'boundsOffset': bounds_offset, 'boneSpheres': native_spheres}})
    assert len(bones) > 30 and meshes
    if expected_mesh_count is not None:
        assert len(meshes) == expected_mesh_count
    xyz = np.concatenate([m['vertices'] for m in meshes])
    return {'source': str(source.resolve()), 'sha256': hashlib.sha256(data).hexdigest(),
            'sourceBounds': [xyz.min(0).tolist(), xyz.max(0).tolist()],
            'coordinateConvention': 'Native game units; +Y front, +Z up; source T pose',
            'credits': ['Robert', 'Razorpony', 'Bahamut', 'Moranar'],
            'bones': bones, 'meshes': meshes}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--body', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    payload = export_body(args.body)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(payload, separators=(',', ':')) + '\n')
    print('Exported actual Robert body:', len(payload['meshes']), 'meshes,',
          len(payload['bones']), 'bones;', sum(len(m['vertices']) for m in payload['meshes']), 'vertices')


if __name__ == '__main__':
    main()
