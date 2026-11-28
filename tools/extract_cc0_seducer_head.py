#!/usr/bin/env python3
"""Extract the owned head derivative from explicitly supplied CC0 MPFB data.

No addon, network request or third-party program code is used. Inputs are
read-only. Example (the source directory must already contain all three files):

  python3 tools/extract_cc0_seducer_head.py --source-dir /path/to/mpfb-source \
      --output-dir /path/to/owned-head

Source coordinates remain X horizontal, Y up, Z front. Per-corner UVs and
original face/vertex provenance survive the planar neck cut. A renderer that
maps [X, Y, Z] to [X, Z, Y] must reverse faces and their UV corner order.
"""
import argparse
from collections import Counter
import gzip
import hashlib
import json
import math
from pathlib import Path


COMMIT = '9de0707fdc88438d7c53a1a2ac7937d9221e2431'
REPOSITORY = 'https://github.com/makehumancommunity/mpfb2'
RAW = f'https://raw.githubusercontent.com/makehumancommunity/mpfb2/{COMMIT}'
INPUTS = {
    'base.obj': (
        '8e761e6624b8f54536409135d1636da63b32486a90d4897f84e121d144f6fb4c',
        'src/mpfb/data/3dobjs/base.obj'),
    'caucasian-female-young.target.gz': (
        'e9d6212373ac5f1e2c596fa145e363385f4d169c3c6c88ede3bab93b681af041',
        'src/mpfb/data/targets/macrodetails/caucasian-female-young.target.gz'),
    'LICENSE.md': (
        '5cefb60680cb9efd4550a2e65d719021cfbec9dad3658481d11d48ae863ce04d',
        'LICENSE.md'),
}
REFERENCE_CUT = 5.4
REFERENCE_HEAD_SHA256 = 'c64fe01dec84ba480b38170ece21d37522360d4768e93bfaf55297f99de41166'
HELPERS = {
    'helper-l-eye', 'helper-r-eye', 'helper-upper-teeth', 'helper-lower-teeth',
    'helper-tongue', 'helper-l-eyelashes-1', 'helper-r-eyelashes-1',
}


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def read_obj(path):
    vertices, uv, faces, groups = [], [], [], {}
    current = ''
    for line in path.read_text().splitlines():
        words = line.split()
        if not words:
            continue
        if words[0] == 'v':
            vertices.append(list(map(float, words[1:4])))
        elif words[0] == 'vt':
            uv.append(list(map(float, words[1:3])))
        elif words[0] == 'g':
            current = ' '.join(words[1:])
            groups.setdefault(current, [])
        elif words[0] == 'f':
            corners = [tuple(int(index) - 1 if index else None for index in corner.split('/'))
                for corner in words[1:]]
            assert current in groups and len(corners) >= 3, 'Invalid source OBJ face/group'
            assert all(0 <= corner[0] < len(vertices) and 0 <= corner[1] < len(uv)
                for corner in corners), 'Invalid source OBJ vertex/UV reference'
            faces.append(corners)
            groups[current].append(len(faces) - 1)
    assert len(vertices) == 19158 and len(faces) == 18486 and 'body' in groups
    return vertices, uv, faces, groups


def apply_female_macro(vertices, path):
    seen = set()
    for line in gzip.decompress(path.read_bytes()).decode().splitlines():
        words = line.split()
        if not words or words[0].startswith('#'):
            continue
        assert len(words) == 4 and words[0].isdigit(), 'Malformed macro target row'
        index = int(words[0])
        assert index not in seen and 0 <= index < len(vertices), 'Duplicate/invalid target vertex'
        seen.add(index)
        delta = list(map(float, words[1:]))
        assert all(math.isfinite(value) for value in delta)
        vertices[index] = [value + offset for value, offset in zip(vertices[index], delta)]
    assert seen, 'Empty female macro target'


def neck_boundary(head):
    """Return the single directed open ring, following the original face winding."""
    counts = Counter(tuple(sorted((a, b))) for face in head['faces']
        for a, b in zip(face, face[1:] + face[:1]))
    assert all(count <= 2 for count in counts.values()), 'Nonmanifold derived head edge'
    boundary = {edge for edge, count in counts.items() if count == 1}
    assert boundary, 'No open neck boundary'
    following, incoming = {}, Counter()
    for face in head['faces']:
        for a, b in zip(face, face[1:] + face[:1]):
            if tuple(sorted((a, b))) not in boundary:
                continue
            assert a not in following, 'Branching boundary'
            following[a] = b
            incoming[b] += 1
    assert set(following) == set(incoming) and all(count == 1 for count in incoming.values())
    start = min(following)
    ring, current = [start], following[start]
    while current != start:
        assert current not in ring, 'Broken/cyclic neck boundary'
        ring.append(current)
        current = following[current]
    assert len(ring) == len(boundary), 'Unexpected extra boundary component'
    assert all(abs(head['vertices'][index][1] - head['neckCutY']) < 1e-8
        for index in ring), 'The open boundary is not the declared planar neck cut'
    if head['neckCutY'] == REFERENCE_CUT:
        assert len(ring) == 50, 'Reference neck-ring topology changed'
    return ring


def extract(vertices, uv, source_faces, groups, cut):
    output_vertices, output_faces, face_uv = [], [], []
    provenance, face_sources, mapping = [], [], {}

    def vertex(key, point, source):
        if key not in mapping:
            mapping[key] = len(output_vertices)
            output_vertices.append(point)
            provenance.append(source)
        return mapping[key]

    for source in groups['body']:
        poly = [(vertices[corner[0]], uv[corner[1]], ('v', corner[0]),
            dict(sourceVertex=corner[0])) for corner in source_faces[source]]
        clipped = []
        for current, following in zip(poly, poly[1:] + poly[:1]):
            point, tex, key, detail = current
            other, other_uv, other_key, _ = following
            inside, other_inside = point[1] >= cut, other[1] >= cut
            if inside:
                clipped.append(current)
            if inside != other_inside:
                fraction = (cut - point[1]) / (other[1] - point[1])
                crossing = [point[axis] + fraction * (other[axis] - point[axis]) for axis in range(3)]
                crossing[1] = cut
                crossing_uv = [tex[axis] + fraction * (other_uv[axis] - tex[axis]) for axis in range(2)]
                clipped.append((crossing, crossing_uv, ('e', *sorted((key[1], other_key[1]))),
                    dict(sourceEdge=[key[1], other_key[1]], edgeFraction=fraction)))
        if len(clipped) < 3:
            continue
        indices = [vertex(key, point, detail) for point, tex, key, detail in clipped]
        if len(set(indices)) < 3:
            continue
        output_faces.append(indices)
        face_uv.append([tex for point, tex, key, detail in clipped])
        face_sources.append(source)

    helpers, landmarks = [], {}
    for name, indices in groups.items():
        nodes = sorted({corner[0] for face in indices for corner in source_faces[face]})
        if name.startswith('joint-') and any(token in name for token in
                ('eye', 'mouth', 'head', 'neck', 'jaw', 'tongue', 'lid')):
            landmarks[name] = [sum(vertices[node][axis] for node in nodes) / len(nodes) for axis in range(3)]
        if name in HELPERS:
            local = {node: index for index, node in enumerate(nodes)}
            helpers.append(dict(name=name, vertices=[vertices[node] for node in nodes],
                faces=[[local[corner[0]] for corner in source_faces[face]] for face in indices],
                sourceVertexIds=nodes, faceUV=[[uv[corner[1]] for corner in source_faces[face]] for face in indices]))
    head = dict(name='CC0 MakeHuman female-young head extraction',
        sourceAxes=dict(X='left-right', Y='up', Z='front'), vertices=output_vertices,
        faces=output_faces, faceUV=face_uv, vertexProvenance=provenance,
        sourceFaceIds=face_sources, neckCutY=cut, helperMeshes=helpers, landmarks=landmarks)
    assert all(math.isfinite(value) for point in output_vertices for value in point)
    assert all(len(face) == len(tex) for face, tex in zip(output_faces, face_uv))
    head['neckBoundaryOrderedVertexIds'] = neck_boundary(head)
    return head


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source-dir', '--source', type=Path, required=True)
    parser.add_argument('--output-dir', '--output', type=Path, required=True)
    parser.add_argument('--neck-cut-y', type=float, default=REFERENCE_CUT)
    args = parser.parse_args()
    source, output = args.source_dir.resolve(), args.output_dir.resolve()
    assert source.is_dir(), 'Supply the already-downloaded official source directory'
    assert source != output and source not in output.parents, 'Keep owned outputs outside the read-only source directory'
    assert math.isfinite(args.neck_cut_y)
    hashes = {}
    for name, (expected, relative_url) in INPUTS.items():
        path = source / name
        assert path.is_file(), f'Required read-only input is missing: {path}'
        hashes[name] = digest(path)
        assert hashes[name] == expected, f'Unexpected official source revision: {name}'
    header = (source / 'base.obj').read_text().splitlines()[:15]
    assert any('explicitly released as CC0' in line for line in header), 'Missing explicit base-asset CC0 release'
    license_text = (source / 'LICENSE.md').read_text()
    assert 'CC0 1.0 Universal' in license_text and 'The base mesh and proxies' in license_text
    vertices, uv, faces, groups = read_obj(source / 'base.obj')
    apply_female_macro(vertices, source / 'caucasian-female-young.target.gz')
    head = extract(vertices, uv, faces, groups, args.neck_cut_y)
    encoded = (json.dumps(head, indent=2) + '\n').encode()
    head_sha = hashlib.sha256(encoded).hexdigest()
    if args.neck_cut_y == REFERENCE_CUT:
        assert head_sha == REFERENCE_HEAD_SHA256, 'Reference extraction is not byte-identical'
    output.mkdir(parents=True, exist_ok=True)
    (output / 'female_head.json').write_bytes(encoded)
    receipt = dict(sourceAssetLicense='CC0-1.0', repository=REPOSITORY, commit=COMMIT,
        licenseSource=f'{REPOSITORY}/blob/{COMMIT}/LICENSE.md',
        licensePath=str(source / 'LICENSE.md'), baseHeader=header,
        inputs={name:dict(path=str(source / name), sha256=hashes[name], url=f'{RAW}/{relative_url}')
            for name, (_, relative_url) in INPUTS.items()},
        derivedHead=dict(path='female_head.json', sha256=head_sha,
            vertices=len(head['vertices']), faces=len(head['faces'])),
        topology=dict(nonManifoldEdges=0, boundaryComponents=1,
            neckBoundaryNodes=len(head['neckBoundaryOrderedVertexIds']), neckCutY=args.neck_cut_y),
        sourceFilesUnchanged=all(digest(source / name) == value for name, value in hashes.items()),
        programLogicImported=False, addonInstalled=False,
        notes=['Only the explicitly supplied graphical assets are consumed; this tool never downloads or edits dependencies.',
            'Female-young macro is additive at1.0; body topology, per-corner UVs and source-face provenance are retained.',
            'Eye/tooth/tongue/eyelash helper meshes and joint markers are placement guides, not final character assets.',
            'Source axes are X horizontal, Y up, Z front; swap Y/Z with face/UV winding reversal if mapping to +Y-front native coordinates.',
            'This head extraction is not proof of native neck attachment, animation, shader or final appearance.'])
    assert receipt['sourceFilesUnchanged'], 'Source changed while extracting the head'
    (output / 'head_provenance.json').write_text(json.dumps(receipt, indent=2) + '\n')
    print(json.dumps(dict(status='PASS / deterministic CC0 graphical-data extraction',
        output=str(output), **receipt['derivedHead'], topology=receipt['topology']), indent=2))


if __name__ == '__main__':
    main()
