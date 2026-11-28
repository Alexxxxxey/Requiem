"""Build an uninstalled, minimal X-only shoulder/pelvis trial from raw Robert.

Original clothing, topology, UV, sparse weights and rig are retained. Source
texture names may be inspected by the NIF reader; no source texture pixels are
opened or copied. The NIF and own flat preview colours stay inside this study.
"""
import argparse
import copy
import hashlib
import json
from pathlib import Path

import numpy as np

from build_dark_seducer_blockout import export_body
from requiem_body import ROOT, deform, jacobian, morph_body, native_copy

DEFAULT_PROFILE = ROOT/'tools/body_assets/robert_frame_study_v1.json'
DEFAULT_OUTPUT = ROOT/'docs/assets/bodies/female_fit_v1/robert_frame_study_v1'


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def pin_installed(profile):
    return {name: digest(ROOT/name) if (ROOT/name).is_file() else None
            for name in profile['nativePreviewPins']}


def section_width(meshes, parts, height):
    """Measure actual triangle/plane intersections, not the field formula."""
    triangles = np.concatenate([np.asarray(row['vertices'])[np.asarray(row['faces'])]
                                for row in meshes if row['name'] in parts])
    intersections = []
    for a, b in ((0, 1), (1, 2), (2, 0)):
        start, end = triangles[:, a], triangles[:, b]
        dz = end[:, 2]-start[:, 2]
        valid = (abs(dz) > 1e-12) & ((start[:, 2]-height)*(end[:, 2]-height) <= 0)
        t = (height-start[valid, 2])/dz[valid]
        intersections.extend(start[valid]+t[:, None]*(end[valid]-start[valid]))
    assert len(intersections) >= 2, ('Missing measured source section', parts, height)
    points = np.asarray(intersections)
    return {'minimumX': float(points[:, 0].min()), 'maximumX': float(points[:, 0].max()),
            'widthNative': float(np.ptp(points[:, 0])), 'intersectionCount': len(points)}


def measured_sections(source, body, profile):
    config, output = profile['measurements'], []
    for name, parts, heights in (
            ('Chest0 shoulder region', config['shoulderParts'], config['shoulderSectionZ']),
            ('Pelvis and upper thighs', config['pelvisParts'], config['pelvisSectionZ'])):
        for height in heights:
            before = section_width(source['meshes'], parts, height)
            after = section_width(body['meshes'], parts, height)
            output.append({'region': name, 'parts': parts, 'heightNative': height,
                           'source': before, 'candidate': after,
                           'widthChangeNative': after['widthNative']-before['widthNative'],
                           'widthChangePercent': 100*(after['widthNative']/before['widthNative']-1)})
    return output


def check_frame(source, body, profile):
    assert source['bones'] == body['bones']
    rows, minimum_determinant = [], float('inf')
    for old, new in zip(source['meshes'], body['meshes']):
        assert old['name'] == new['name']
        for key in ('faces', 'uv', 'weights', 'renderState', 'nativeLayout'):
            assert old[key] == new[key], (old['name'], key)
        points, target = np.asarray(old['vertices']), np.asarray(new['vertices'])
        normals, target_normals = np.asarray(old['normals']), np.asarray(new['normals'])
        assert np.array_equal(points[:, 1:], target[:, 1:])
        moved = points[:, 0] != target[:, 0]
        assert np.array_equal(normals[~moved], target_normals[~moved])
        assert np.isfinite(target).all() and np.isfinite(target_normals).all()
        determinant = np.linalg.det(jacobian(points, profile))
        minimum_determinant = min(minimum_determinant, float(determinant.min()))
        reflected = points.copy()
        reflected[:, 0] *= -1
        reflected_target = deform(reflected, profile)
        assert np.array_equal(target[:, 0], -reflected_target[:, 0])
        rows.append({'mesh': old['name'], 'vertices': len(points), 'faces': len(new['faces']),
                     'movedVertices': int(moved.sum()),
                     'maximumAbsXDisplacementNative': float(abs(target[:, 0]-points[:, 0]).max()),
                     'unchangedYZExact': True, 'unmovedSourceNormalsExact': True,
                     'weightsUVTopologyRenderStateAndNativeLayoutExact': True})
    return {'status': 'PASS bounded static X-only/source invariants; visual and native motion pending',
            'minimumSampledFieldJacobianDeterminant': minimum_determinant, 'meshes': rows}


def build(source_path, profile_path=DEFAULT_PROFILE, output=DEFAULT_OUTPUT):
    source_path, profile_path, output = map(lambda value: Path(value).resolve(),
                                            (source_path, profile_path, output))
    assert not source_path.is_relative_to(output), 'Study output must not contain the source dependency'
    assert not output.is_relative_to(ROOT/'optional'), 'This study is not an installed replacement'
    profile_bytes = profile_path.read_bytes()
    profile = json.loads(profile_bytes)
    assert profile['frameOnly'] is True and profile['frame']['pelvis']['depthGain'] == 0
    pins_before = pin_installed(profile)
    source = export_body(source_path)
    assert source['sha256'] == profile['sourceSha256']
    body = morph_body(source, profile)
    static = check_frame(source, body, profile)
    reference = copy.deepcopy(source)
    reference['bodyAsset'] = {
        'id': profile['id']+'_raw_reference', 'frameOnly': True, 'isFrameReference': True,
        'derivativeOf': 'Unmodified Robert0.3 female source geometry, UV, weights and rig',
        'preview': copy.deepcopy(profile['preview']),
        'comparison': copy.deepcopy(profile['comparison']),
        'status': 'RAW REFERENCE / no frame morph applied'}
    output.mkdir(parents=True, exist_ok=True)
    (output/'source_body.json').write_text(json.dumps(reference, separators=(',', ':'))+'\n')
    (output/'body.json').write_text(json.dumps(body, separators=(',', ':'))+'\n')
    (output/'profile.json').write_bytes(profile_bytes)
    native = output/'native'
    model = native/'meshes/Requiem/bodies/robert_frame_study_v1.nif'
    model.parent.mkdir(parents=True, exist_ok=True)
    textures = {kind: 'textures\\Requiem\\bodies\\robert_frame_'+kind+'_preview.dds'
                for kind in ('skin', 'cloth')}
    model.write_bytes(native_copy(source_path, body, profile, texture_paths=textures))
    from PIL import Image
    for kind, filename in textures.items():
        path = native/filename.replace('\\', '/')
        path.parent.mkdir(parents=True, exist_ok=True)
        Image.new('RGBA', (32, 32), tuple(profile['preview'][kind+'RGBA'])).save(path)
    reread = export_body(model)
    assert reread['bones'] == source['bones']
    maximum_position_error, maximum_normal_error = 0., 0.
    for expected, actual in zip(body['meshes'], reread['meshes']):
        assert expected['name'] == actual['name']
        for key in ('faces', 'uv', 'weights', 'renderState'):
            assert expected[key] == actual[key], (expected['name'], key)
        maximum_position_error = max(maximum_position_error, float(abs(
            np.asarray(expected['vertices'])-actual['vertices']).max()))
        maximum_normal_error = max(maximum_normal_error, float(abs(
            np.asarray(expected['normals'])-actual['normals']).max()))
    assert maximum_position_error < 1e-4 and maximum_normal_error < 1e-6
    pins_after = pin_installed(profile)
    assert pins_after == pins_before, 'Installed optional preview changed during an authoring-only build'
    assert digest(source_path) == source['sha256']
    report = {'id': profile['id'], 'status': 'UNINSTALLED FIRST TRIAL / bounded checks only',
              'sourceNif': str(source_path), 'sourceNifSha256': source['sha256'],
              'profileSource': str(profile_path), 'profileSha256': hashlib.sha256(profile_bytes).hexdigest(),
              'sourceBodyJson': 'source_body.json', 'sourceBodyJsonSha256': digest(output/'source_body.json'),
              'bodyJson': 'body.json', 'bodyJsonSha256': digest(output/'body.json'),
              'nativeModel': str(model.relative_to(output)), 'nativeSha256': digest(model),
              'nativeRoundtripMaximumPositionErrorNative': maximum_position_error,
              'nativeRoundtripMaximumNormalVectorError': maximum_normal_error,
              'installedPreviewBefore': pins_before, 'installedPreviewAfter': pins_after,
              'installedPreviewUnchanged': True, 'sourceDependencyUnchanged': True,
              'sourceTexturePixelsReadOrCopied': False, 'newUnderwear': False,
              'measurements': measured_sections(source, body, profile), 'boundedStaticChecks': static,
              'limits': ['First art trial, not an anatomical conclusion',
                         'Source mesh closures/weights and their native limitations are retained',
                         'Actual authoring images, native assembly, motion/equipment and user approval pending'],
              'gameplayOrSaveChanges': False}
    (output/'build_report.json').write_text(json.dumps(report, indent=2)+'\n')
    print(json.dumps({'bodyJsonSha256': report['bodyJsonSha256'], 'nativeSha256': report['nativeSha256'],
                      'staticStatus': static['status'], 'installedPreviewUnchanged': True}, indent=2))
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--body', type=Path, required=True, help='Raw read-only Robert female NIF, not an earlier study')
    parser.add_argument('--profile', type=Path, default=DEFAULT_PROFILE)
    parser.add_argument('--output', type=Path, default=DEFAULT_OUTPUT)
    args = parser.parse_args()
    build(args.body, args.profile, args.output)


if __name__ == '__main__':
    main()
