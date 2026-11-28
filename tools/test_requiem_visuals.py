"""Validate the deployed ordinary-character replacer and its removal boundary."""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import unittest

import numpy as np

from build_dark_seducer_blockout import export_body
from build_ingredient_harvest_patch import records, one
from requiem_body import underwrap_base
from vanilla_skirt_binding import load_wrap_profile, wrap_native_names

ROOT = Path(__file__).resolve().parents[1]


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


class VisualsChecks(unittest.TestCase):
    def test_only_expected_ordinary_female_body_records(self):
        rows = list(records(COMPONENT/PROFILE['addon']))
        self.assertEqual(one(rows[0].fields,'MAST'),b'Morrowind.esm\0')
        self.assertEqual(len(rows)-1,96)
        self.assertEqual({r.kind for r in rows[1:]},{b'BODY'})
        self.assertEqual(len({r.rid for r in rows[1:]}),96)
        for row in rows[1:]:
            old = SOURCE_RECORDS[row.rid]
            self.assertEqual([(k,v) for k,v in row.fields if k!='MODL'],
                             [(k,v) for k,v in old.fields if k!='MODL'])
            data = one(row.fields,'BYDT')
            self.assertTrue(data[2]&1)
            self.assertGreaterEqual(data[0],2)
            self.assertEqual(data[3],0)
            self.assertIn(one(row.fields,'FNAM').decode().strip('\0'),PROFILE['scope']['races'])
            model = one(row.fields,'MODL').decode().strip('\0').replace('\\','/')
            self.assertTrue(model.startswith('Requiem/bodies/robert_frame/'))
            self.assertTrue((COMPONENT/'meshes'/model).is_file())

    def test_all_races_use_exact_approved_body_and_native_skeleton(self):
        wrap = PROFILE.get('outerWrap')
        panels = []
        if wrap:
            profile_path = ROOT / wrap['profile']
            self.assertEqual(sha(profile_path), wrap['profileSha256'])
            panels = wrap_native_names(load_wrap_profile(profile_path))
            self.assertEqual(RECEIPT['outerWrap']['nativeParts'], panels)
            self.assertEqual(RECEIPT['outerWrap']['profileSha256'], wrap['profileSha256'])
            self.assertEqual({row['raceCode'] for row in RECEIPT['models']}, set(wrap['nativeSha256']))
        for variant in RECEIPT['models']:
            path = COMPONENT / variant['model']
            native = json.loads(json.dumps(export_body(path, expected_mesh_count=len(APPROVED['meshes']) + len(panels))))
            self.assertEqual(native['bones'],APPROVED['bones'])
            if wrap:
                code = variant['raceCode']
                self.assertEqual(sha(path), wrap['nativeSha256'][code])
                self.assertEqual(variant['underwrapSha256'], wrap['underwrapSha256'][code])
                underwrap_base(path.read_bytes(), variant['underwrapSha256'], panels)
                self.assertEqual([mesh['name'] for mesh in native['meshes'][-len(panels):]], panels)
            for row, expected in zip(native['meshes'],APPROVED['meshes']):
                self.assertEqual(row['name'],expected['name'])
                if PROFILE.get('underwearProfile') and row['name'] in ('Tri Chest 1','Tri Groin 1'):
                    self.assertGreater(len(row['vertices']),100)
                    continue
                for key in ('vertices','normals'):
                    np.testing.assert_array_equal(row[key],np.asarray(expected[key],dtype=np.float32))
                for key in ('weights','uv','faces','renderState'):
                    self.assertEqual(row[key],expected[key])
                self.assertTrue(row['sourceTexture'].replace('\\','/').startswith(PROFILE['textureRoot']+'/'))

    def test_first_person_hands_retain_original_geometry_and_binding(self):
        for variant, entry in zip(PROFILE['variants'],RECEIPT['models']):
            original = export_body(SOURCE_ROOT/variant['firstPersonSource'],expected_mesh_count=None)
            native = export_body(COMPONENT/entry['firstPersonModel'],expected_mesh_count=None)
            self.assertEqual(original['bones'],native['bones'])
            self.assertEqual(len(native['meshes']),2)
            for before, after in zip(original['meshes'],native['meshes']):
                for key in ('name','vertices','normals','faces','uv','weights','renderState'):
                    self.assertEqual(before[key],after[key])
                texture = COMPONENT/after['sourceTexture'].replace('\\','/')
                self.assertTrue(texture.is_file())

    def test_texture_pixels_and_readonly_sources_retained(self):
        detail = {row['file']: row for row in (RECEIPT.get('textureDetail') or {}).get('textures', [])}
        for name, entry in PROFILE['textures'].items():
            expected = detail[name]['sha256'] if name in detail else entry['sha256']
            self.assertEqual(sha(COMPONENT/PROFILE['textureRoot']/name),expected)
        for name, expected in RECEIPT['readOnlySources'].items():
            self.assertEqual(sha(Path(name)),expected)
        self.assertEqual(sha(ROOT/PROFILE['bodyJson']),PROFILE['bodyJsonSha256'])
        self.assertEqual(sha(ROOT/PROFILE['shapeProfile']),PROFILE['shapeProfileSha256'])

    def test_native_bounds_enclose_actual_weighted_vertices(self):
        for variant in RECEIPT['models']:
            path = COMPONENT/variant['model'];raw=path.read_bytes()
            for row in export_body(path, expected_mesh_count=None)['meshes']:
                points=np.asarray(row['vertices']);layout=row['nativeLayout']
                for sphere in [dict(offset=layout['boundsOffset'])]+layout['boneSpheres']:
                    target=points
                    if 'inverseBind' in sphere:
                        bind=sphere['inverseBind']
                        target=points[sphere['vertexIndices']]@(np.reshape(bind[:9],(3,3))*bind[12]).T+bind[9:12]
                    *center,radius=struct.unpack_from('<4f',raw,sphere['offset'])
                    self.assertLessEqual(float(np.linalg.norm(target-center,axis=1).max()),radius+1e-3)

    def test_owned_manifest_and_failed_runtime_removed(self):
        for name, entry in RECEIPT['files'].items():
            self.assertEqual(sha(COMPONENT/name),entry['sha256'])
        manifest = COMPONENT/'resource_manifest.json'
        if manifest.is_file():
            contents = json.loads(manifest.read_text())
            if PROFILE.get('outerWrap'):
                self.assertEqual(contents['outerWrap'], RECEIPT['outerWrap'])
            for name, entry in contents['files'].items():
                self.assertEqual(sha(COMPONENT/name),entry['sha256'])
        self.assertFalse(list(COMPONENT.glob('Requiem_Visuals_Test_*.omwaddon')))
        self.assertFalse((COMPONENT/'meshes/Requiem/bodies/female_fit_v1.nif').exists())
        self.assertFalse((COMPONENT/'metadata/test_race.json').exists())


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--component',type=Path,default=ROOT/'optional/requiem_visuals')
    parser.add_argument('--robert-data',type=Path,required=True)
    args=parser.parse_args()
    COMPONENT=args.component;SOURCE_ROOT=args.robert_data
    PROFILE=json.loads((ROOT/'tools/body_assets/robert_frame_delivery_v1.json').read_text())
    APPROVED=json.loads((ROOT/PROFILE['bodyJson']).read_text())
    RECEIPT=json.loads((COMPONENT/'metadata/robert_frame_replacer.json').read_text())
    SOURCE_RECORDS={r.rid:r for r in records(SOURCE_ROOT/PROFILE['bodyAddonSource']) if r.kind==b'BODY'}
    result=unittest.TextTestRunner(verbosity=2).run(unittest.defaultTestLoader.loadTestsFromTestCase(VisualsChecks))
    raise SystemExit(0 if result.wasSuccessful() else 1)
