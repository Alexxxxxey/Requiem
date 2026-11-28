#!/usr/bin/env python3
"""Deliver the frozen Body3 surface study through the existing native body writer.

Only owned output resources are written. Authoring meshes/maps and third-party
sources remain byte-identical. The retained native BODY slots and playable
test-race registration need no new runtime or global race replacement.
"""
import argparse
import hashlib
import json
from pathlib import Path

from PIL import Image

from build_dark_seducer_blockout import export_body
from requiem_body import ROOT, native_copy, prepare_native_surface_meshes

DEFAULT_PROFILE = ROOT / 'tools/body_assets/body3_native_v1.json'


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def frozen(entry):
    path = ROOT / entry['path']
    assert sha(path) == entry['sha256'], ('Frozen input differs', path)
    return json.loads(path.read_text())


def build(source_nif, output, profile_path=DEFAULT_PROFILE):
    source_nif, output, profile_path = map(lambda p: Path(p).resolve(), (source_nif, output, profile_path))
    assert not source_nif.is_relative_to(output), 'Output may not contain the external source'
    profile = json.loads(profile_path.read_text())
    source_sha = sha(source_nif)
    assert source_sha == profile['sourceNifSha256'], 'Unreviewed source NIF'
    body, garments = frozen(profile['sourceBody']), frozen(profile['garments'])
    frozen(profile['authoringProfile'])
    model = output / profile['nativeModel']
    model.parent.mkdir(parents=True, exist_ok=True)
    textures = {}
    for key, item in profile['textures'].items():
        source = ROOT / item['sourcePath']
        assert sha(source) == item['sourceSha256'], ('Frozen texture differs', source)
        target = output / item['nativePath']
        assert target.resolve() != source.resolve()
        target.parent.mkdir(parents=True, exist_ok=True)
        with Image.open(source) as image:
            assert item['orientation'] == 'flipY'
            native = image.transpose(Image.Transpose.FLIP_TOP_BOTTOM)
            native.save(target, compress_level=9)
            pixel_sha = hashlib.sha256(native.convert('RGBA').tobytes()).hexdigest()
            textures[key] = dict(item, nativeSha256=sha(target),
                                 pixelSha256=pixel_sha, width=native.width, height=native.height)
        assert sha(source) == item['sourceSha256']
    paths = {key: item['nativePath'].replace('/', '\\') for key, item in textures.items()}
    model.write_bytes(native_copy(source_nif, body, profile, garments=garments, texture_paths=paths))
    decoded = export_body(model)
    assert decoded['bones'] == body['bones'], 'Native skeleton differs'
    _, merge = prepare_native_surface_meshes(body, garments)
    receipt = {
        'id': profile['id'], 'nativeRevision': profile['revision'],
        'dataRoot': str(output), 'sourceBody': profile['sourceBody'],
        'garments': profile['garments'], 'authoringProfile': profile['authoringProfile'],
        'nativeProfile': {'path': str(profile_path.relative_to(ROOT)), 'sha256': sha(profile_path)},
        'sourceNif': {'path': str(source_nif), 'sha256': source_sha},
        'nativeModel': {'path': profile['nativeModel'], 'sha256': sha(model), 'bytes': model.stat().st_size},
        'textures': textures, 'mergeMetadata': merge,
        'externalSources': [{'path': str(source_nif), 'sha256': source_sha}],
        'nativeMaterialScope': profile['nativeMaterialScope'],
        'status': 'IMPLEMENTED / native parsing roundtrip TESTED; independent tests and OpenMW review separate',
        'authoringInputsModified': False, 'externalSourcesModified': False,
        'globalNpcBodyReplacement': False,
    }
    metadata = output / 'metadata/female_fit_v1.json'
    metadata.parent.mkdir(parents=True, exist_ok=True)
    metadata.write_text(json.dumps(receipt, indent=2, ensure_ascii=False) + '\n')
    for entry in (profile['sourceBody'], profile['garments'], profile['authoringProfile']):
        frozen(entry)
    assert sha(source_nif) == source_sha
    print(json.dumps({'model': str(model), 'sha256': sha(model), 'bytes': model.stat().st_size,
                      'vertices': merge['vertexCount'], 'triangles': merge['triangleCount'],
                      'manifest': str(metadata)}, indent=2))
    return receipt


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source-nif', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--profile', type=Path, default=DEFAULT_PROFILE)
    args = parser.parse_args()
    build(args.source_nif, args.output, args.profile)
