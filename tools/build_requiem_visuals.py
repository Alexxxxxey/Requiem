#!/usr/bin/env python3
"""Build the optional ordinary-character Robert frame replacer, sources read-only."""
import argparse
import copy
import hashlib
import json
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

import numpy as np

from build_dark_seducer_blockout import export_body
from build_ingredient_harvest_patch import Record, records, one, sub, header_count
from requiem_body import ROOT, append_owned_cloth_shapes, native_copy, native_texture_copy
from vanilla_skirt_binding import build_wrap_panels, load_wrap_profile
from requiem_robert_texture_detail import build_textures, build_first_person_textures, load_profile
from requiem_robert_texture_detail import encode_dds
from PIL import Image

PROFILE = ROOT/'tools/body_assets/robert_frame_delivery_v1.json'
OUTPUT = ROOT/'optional/requiem_visuals'


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def production_wrap(settings, delivery, underwear, body, master, skirt_nif):
    path = ROOT / settings['profile']
    assert sha(path) == settings['profileSha256']
    pattern = load_wrap_profile(path)
    assert pattern['baseProfile'] == delivery['underwearProfile']
    assert pattern['baseGarmentsSha256'] == delivery['underwearGarmentsSha256']
    assert underwear['sourceBodySha256'] == delivery['bodyJsonSha256']
    binding = pattern['skirtBinding']
    with tempfile.TemporaryDirectory() as temporary:
        if skirt_nif is None:
            bsatool = shutil.which('bsatool') or '/Applications/OpenMW.app/Contents/MacOS/bsatool'
            if not Path(bsatool).is_file():
                raise ValueError('Provide --skirt-nif or make OpenMW bsatool available')
            archive = master.parent / binding['archive']
            subprocess.run([bsatool, 'extract', archive, binding['archivePath'], temporary], check=True)
            skirt_nif = Path(temporary) / binding['archivePath'].replace('\\', '/').split('/')[-1]
        panels = build_wrap_panels(pattern, underwear, body, Path(skirt_nif))
    shapes = [dict(panel, name=panel['panel']['nativeName']) for panel in panels]
    return shapes, {'id': pattern['id'], 'profile': settings['profile'], 'profileSha256': sha(path),
                    'geometryProfile': pattern['geometryProfile'], 'geometrySha256': pattern['geometrySha256'],
                    'baseProfile': pattern['baseProfile'], 'baseGarmentsSha256': pattern['baseGarmentsSha256'],
                    'donorArchive': binding['archive'], 'donorPath': binding['archivePath'],
                    'donorSha256': binding['sourceSha256'], 'nativeParts': [row['name'] for row in shapes]}


def build(source_root, master, output=OUTPUT, *, skirt_nif=None):
    source_root, master, output = (Path(p).resolve() for p in (source_root, master, output))
    assert not source_root.is_relative_to(output) and not master.is_relative_to(output)
    profile = json.loads(PROFILE.read_text())
    body_path, shape_path = ROOT/profile['bodyJson'], ROOT/profile['shapeProfile']
    assert sha(body_path) == profile['bodyJsonSha256']
    assert sha(shape_path) == profile['shapeProfileSha256']
    approved = json.loads(body_path.read_text())
    shape = json.loads(shape_path.read_text())
    addon_source = source_root/profile['bodyAddonSource']
    assert sha(addon_source) == profile['bodyAddonSha256']
    source_hashes = {str(addon_source): sha(addon_source), str(master): sha(master),
                     str(body_path): sha(body_path), str(shape_path): sha(shape_path)}
    models, mapping, files = [], {}, []
    fp_cfg = load_profile(profile['firstPersonTextureProfile']) if profile.get('firstPersonTextureProfile') else None
    underwear = garments = None
    if profile.get('underwearProfile'):
        underwear = json.loads((ROOT/profile['underwearProfile']).read_text())
        fit = underwear['compactFit']
        assert sha(ROOT/fit['garmentsJson']) == profile['underwearGarmentsSha256']
        assert sha(ROOT/fit['linenSource']) == fit['linenSourceSha256']
        garments = json.loads((ROOT/fit['garmentsJson']).read_text())
        assert garments['sourceBodySha256'] == profile['bodyJsonSha256']
        source_hashes.update({str(ROOT/fit['garmentsJson']):profile['underwearGarmentsSha256'],
                              str(ROOT/fit['linenSource']):fit['linenSourceSha256']})
    wrap = profile.get('outerWrap')
    shapes, wrap_receipt = production_wrap(wrap, profile, underwear, approved, master, skirt_nif) if wrap else ([], None)
    if wrap:
        source_hashes.update({str(ROOT / wrap['profile']): wrap_receipt['profileSha256'],
                              str(ROOT / wrap_receipt['geometryProfile']): wrap_receipt['geometrySha256']})
    for variant in profile['variants']:
        source = source_root/variant['bodySource']
        first = source_root/variant['firstPersonSource']
        assert sha(source) == variant['bodySha256'] and sha(first) == variant['firstPersonSha256']
        source_hashes.update({str(source): sha(source), str(first): sha(first)})
        original = json.loads(json.dumps(export_body(source)))
        assert original['bones'] == approved['bones']
        body = copy.deepcopy(original)
        for row, frozen in zip(body['meshes'], approved['meshes']):
            assert row['name'] == frozen['name']
            assert row['vertices'] == frozen['sourceVertices']
            for key in ('normals',):
                # Source normals differ from fitted normals only inside the field.
                assert len(row[key]) == len(frozen[key])
            for key in ('faces', 'uv', 'weights', 'renderState'):
                assert row[key] == frozen[key], (variant['code'], row['name'], key)
            row['sourceVertices'] = row['vertices']
            row['vertices'], row['normals'] = frozen['vertices'], frozen['normals']
        paths = {}
        for texture in variant['texturePaths']:
            name = texture.replace('\\', '/').split('/')[-1]
            role = 'cloth' if 'loincloth' in name.lower() else 'skin'
            paths[role] = (profile['textureRoot']+'/'+name).replace('/', '\\')
        model_name = f"{variant['code']}_f.nif"
        target = output/profile['nativeRoot']/model_name
        target.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(dir=target.parent) as temporary:
            staged = Path(temporary) / model_name
            payload = native_copy(source, body, shape, texture_paths=paths)
            if garments:
                paths['cloth'] = fit['nativeTexture'].replace('/', '\\')
                staged.write_bytes(payload)
                staged_body = json.loads(json.dumps(export_body(staged)))
                payload = native_copy(staged, staged_body, underwear, garments=garments, texture_paths=paths)
            if shapes:
                assert hashlib.sha256(payload).hexdigest() == wrap['underwrapSha256'][variant['code']]
                payload = append_owned_cloth_shapes(payload, shapes, bind_bones=approved['bones'])
                assert hashlib.sha256(payload).hexdigest() == wrap['nativeSha256'][variant['code']]
            staged.write_bytes(payload)
            staged.replace(target)
        first_name = f"{variant['code']}_f.1st.nif"
        target_first = target.with_name(first_name)
        fp_paths = dict(paths)
        if fp_cfg:
            fp_paths['skin'] = (profile['textureRoot']+'/'+variant['code']+fp_cfg['filenameSuffix']).replace('/', '\\')
        target_first.write_bytes(native_texture_copy(first, fp_paths))
        decoded = json.loads(json.dumps(export_body(target, expected_mesh_count=len(approved['meshes']) + len(shapes))))
        for row, expected in zip(decoded['meshes'], approved['meshes']):
            if garments and row['name'] in ('Tri Chest 1','Tri Groin 1'):
                continue
            for key in ('vertices', 'normals'):
                np.testing.assert_array_equal(np.asarray(row[key]), np.asarray(expected[key], dtype=np.float32))
            for key in ('weights', 'faces', 'uv'):
                assert row[key] == expected[key]
        for name, destination in ((model_name, target), (first_name, target_first)):
            mapping[('bbr\\'+name).lower()] = str(destination.relative_to(output/'meshes')).replace('/', '\\')
            files.append(str(destination.relative_to(output)))
        models.append({'raceCode': variant['code'], 'sourceSha256': sha(source),
                       'model': str(target.relative_to(output)), 'sha256': sha(target),
                       'firstPersonModel': str(target_first.relative_to(output)),
                       'firstPersonSha256': sha(target_first), 'textures': paths, 'firstPersonTextures': fp_paths})
        if shapes:
            models[-1]['underwrapSha256'] = wrap['underwrapSha256'][variant['code']]
    for name, entry in profile['textures'].items():
        source = source_root/entry['source']
        assert sha(source) == entry['sha256']
        destination = output/profile['textureRoot']/name
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(source, destination)
        source_hashes[str(source)] = sha(source)
        files.append(str(destination.relative_to(output)))
    texture_detail = (build_textures(source_root, output, profile, profile['textureDetailProfile'])
                      if profile.get('textureDetailProfile') else None)
    fp_detail = (build_first_person_textures(output, profile, profile['firstPersonTextureProfile'])
                 if fp_cfg else None)
    if fp_detail:
        files.extend(row['file'] for row in fp_detail['textures'])
    if underwear:
        with Image.open(ROOT/fit['linenSource']) as image:
            cloth=image.convert('RGB').transpose(Image.Transpose.FLIP_TOP_BOTTOM)
            cloth=cloth.resize((fit['nativeTextureResolution'],)*2,Image.Resampling.LANCZOS)
        destination=output/fit['nativeTexture']
        destination.write_bytes(encode_dds(cloth))
        files.append(fit['nativeTexture'])
    body_records = []
    for record in records(addon_source):
        if record.kind != b'BODY':
            continue
        data = one(record.fields, 'BYDT')
        model = one(record.fields, 'MODL').decode('ascii').rstrip('\0').lower()
        if not (data[2]&1 and data[0]>=2 and data[3]==0 and model in mapping):
            continue
        fields = [(key, mapping[model].encode('ascii')+b'\0' if key=='MODL' else value)
                  for key, value in record.fields]
        body_records.append(Record(b'BODY', b''.join(sub(k, v) for k, v in fields), record.unknown, record.flags))
    assert len(body_records) == 96
    source_header = next(records(master))
    hedr = one(source_header.fields, 'HEDR', 300)
    fields = [('HEDR', hedr[:4]+struct.pack('<I', 0)+b'Requiem Visuals'.ljust(32, b'\0')
               +b'Optional female Robert shoulder and pelvis frame replacer'.ljust(256, b'\0')+bytes(4)),
              ('MAST', master.name.encode('ascii')+b'\0'), ('DATA', struct.pack('<Q', master.stat().st_size))]
    header = Record(b'TES3', b''.join(sub(k,v) for k,v in fields))
    addon = output/profile['addon']
    addon.write_bytes(header_count(header, len(body_records)).raw+b''.join(r.raw for r in body_records))
    files.append(addon.name)
    notice = output/'THIRD_PARTY_LICENSES/RobertBodyDerived.txt'
    notice.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(ROOT/'THIRD_PARTY_LICENSES/RobertBodyDerived.txt', notice)
    files.append(str(notice.relative_to(output)))
    for path, expected in source_hashes.items():
        assert sha(Path(path)) == expected
    receipt = {'id': profile['id'], 'status': 'IMPLEMENTED / parser and static checks separate from game acceptance',
               'profile': str(PROFILE.relative_to(ROOT)), 'profileSha256': sha(PROFILE),
               'approvedBodyJsonSha256': sha(body_path), 'addon': addon.name, 'bodyRecordOverrides': 96,
               'models': models, 'files': {name: {'sha256': sha(output/name), 'bytes': (output/name).stat().st_size}
                                         for name in files},
               'readOnlySources': source_hashes, 'sourceFilesModified': False,
               'masters': ['Morrowind.esm'], 'requiresRobertEsp': False, 'scope': profile['scope'],
               'textureDetail': texture_detail,
               'firstPersonTextureDetail': fp_detail,
               'underwear': {'id':underwear['id'],'profile':profile['underwearProfile'],
                   'profileSha256':sha(ROOT/profile['underwearProfile']),
                   'garmentsSha256':profile['underwearGarmentsSha256'],'nativeTexture':fit['nativeTexture'],
                   'skinGeometryUVWeightsAndRig':'UNCHANGED','nativeArtAcceptance':'UNTESTED'} if underwear else None,
               'nativeMotionEquipmentAndFinalArtAcceptance': 'UNTESTED'}
    if wrap_receipt:
        receipt['outerWrap'] = wrap_receipt
    (output/'metadata').mkdir(exist_ok=True)
    (output/'metadata/robert_frame_replacer.json').write_text(json.dumps(receipt, indent=2)+'\n')
    manifest_path = output/'resource_manifest.json'
    if manifest_path.is_file():
        manifest = json.loads(manifest_path.read_text())
        manifest['textureDetailProfile'] = profile.get('textureDetailProfile')
        manifest['firstPersonTextureProfile'] = profile.get('firstPersonTextureProfile')
        manifest['underwearProfile'] = profile.get('underwearProfile')
        if wrap_receipt:
            manifest['outerWrap'] = wrap_receipt
        if underwear:
            manifest['files'].setdefault(fit['nativeTexture'],{})
        if fp_detail:
            for row in fp_detail['textures']:
                manifest['files'].setdefault(row['file'], {})
        manifest['files'] = {name: {'sha256': sha(output/name), 'bytes': (output/name).stat().st_size}
                             for name in manifest['files']}
        manifest_path.write_text(json.dumps(manifest, indent=2)+'\n')
    print(json.dumps({'addon': str(addon), 'bodyOverrides': len(body_records),
                      'bodyVariants': len(models), 'approvedBodySha256': sha(body_path)}, indent=2))
    return receipt


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--robert-data', type=Path, required=True)
    parser.add_argument('--master', type=Path, required=True)
    parser.add_argument('--output', type=Path, default=OUTPUT)
    parser.add_argument('--skirt-nif', type=Path, help='Retail worn common skirt, otherwise extracted from Morrowind.bsa')
    args = parser.parse_args()
    build(args.robert_data, args.master, args.output, skirt_nif=args.skirt_nif)
