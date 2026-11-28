"""Check preview boundaries, unchanged expressions, actual hair export and alpha."""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import unittest

import numpy as np
from PIL import Image

from build_ingredient_harvest_patch import records, one
from build_offhand_throw_animation import Reader
from build_requiem_cities_side_room import surfaces
from requiem_body import _native_surface_blocks

ROOT = Path(__file__).resolve().parents[1]
PROFILE = json.loads((ROOT/'tools/body_assets/breton_head_finish_v5.json').read_text())
ART = ROOT/PROFILE['output']


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


class HeadFinishChecks(unittest.TestCase):
    def test_head_changes_are_only_collar_normals_and_texture_path(self):
        before = _native_surface_blocks((ROOT/PROFILE['sourceHead']).read_bytes())
        after = _native_surface_blocks((COMPONENT/'meshes/Requiem/mpfb/br_fit_b5.nif').read_bytes())
        self.assertEqual(before['kinds'], after['kinds'])
        self.assertEqual(before['header'], after['header'])
        self.assertEqual(before['footer'], after['footer'])
        changed = {row['index'] for row in json.loads((ART/'head_shading.json').read_text())['overrides']}
        for kind, old, new in zip(before['kinds'], before['records'], after['records']):
            if kind == 'NiSourceTexture':
                self.assertEqual(old.replace(b'br_fit_b4.dds', b'br_fit_b5.dds'), new)
            elif kind == 'NiTriShapeData':
                reader = Reader(old)
                reader.string()
                count = reader.take('H')
                self.assertEqual(reader.take('I'), 1)
                reader.pos += count*12
                self.assertEqual(reader.take('I'), 1)
                offset = reader.pos
                self.assertEqual(old[:offset], new[:offset])
                self.assertEqual(old[offset+count*12:], new[offset+count*12:])
                normals = np.frombuffer(new, '<f4', count*3, offset).reshape(-1, 3)
                np.testing.assert_allclose(np.linalg.norm(normals[list(changed)], axis=1), 1, atol=1e-6)
                for i in set(range(count))-changed:
                    self.assertEqual(old[offset+i*12:offset+(i+1)*12], new[offset+i*12:offset+(i+1)*12])
                self.assertGreater(len(changed), 0)
            else:
                self.assertEqual(old, new, kind)

    def test_native_hair_matches_actual_authoring_coordinates_uv_and_faces(self):
        path = COMPONENT/'meshes/Requiem/mpfb/br_hair_b5.nif'
        decoded = list(surfaces(path))
        self.assertEqual(len(decoded), 1)
        texture, vertices, faces = decoded[0]
        self.assertTrue(texture.endswith('br_hair_b5.dds'))
        source = json.loads((ART/'hair_geometry.json').read_text())['meshes'][0]
        matrix = np.asarray(PROFILE['headNativeToBlend'])
        actual = vertices[:, :3]@matrix[:3]+matrix[3]
        np.testing.assert_allclose(actual, np.asarray(source['vertices'])[:, :3], atol=2e-7, rtol=0)
        np.testing.assert_array_equal(faces, source['faces'])
        np.testing.assert_allclose(vertices[:, 6:8], np.asarray(source['vertices'])[:, 6:8], atol=1e-7)
        np.testing.assert_allclose(np.linalg.norm(vertices[:, 3:6], axis=1), 1, atol=1e-6)
        layout = _native_surface_blocks(path.read_bytes())
        alpha = layout['records'][layout['kinds'].index('NiAlphaProperty')]
        self.assertEqual(alpha[-3:], struct.pack('<HB', 4845, 64))
        stencil = layout['records'][layout['kinds'].index('NiStencilProperty')]
        self.assertEqual(stencil[-4:], struct.pack('<I', 3))

    def test_dds_full_mips_and_hair_transparency(self):
        for name, fmt, block_size in [('br_fit_b5.dds', b'DXT1', 8), ('br_hair_b5.dds', b'DXT5', 16)]:
            path = COMPONENT/'textures/Requiem/mpfb'/name
            raw = path.read_bytes()
            self.assertEqual(raw[:4], b'DDS ')
            self.assertEqual(raw[84:88], fmt)
            self.assertEqual(struct.unpack_from('<II', raw, 12), (2048, 2048))
            self.assertEqual(struct.unpack_from('<I', raw, 28)[0], 12)
            self.assertEqual(len(raw), 128+sum(max(1, ((2048 >> i)+3)//4)**2*block_size for i in range(12)))
        alpha = np.asarray(Image.open(COMPONENT/'textures/Requiem/mpfb/br_hair_b5.dds').convert('RGBA'))[..., 3]
        original = np.asarray(Image.open(ROOT/PROFILE['makehumanHair']['diffuse']))[..., 3]
        self.assertLess(float(np.abs(alpha.astype(float)-original).mean()), 3)
        self.assertGreater(np.count_nonzero(alpha < 64), 1000)
        self.assertGreater(np.count_nonzero(alpha > 240), 1000)

    def test_only_existing_preview_heads_and_hair_records_change(self):
        before = list(records(ART/'preview_before.omwaddon'))
        after = list(records(COMPONENT/'RequiemBretonV4Preview.omwaddon'))
        old = {row.rid: row for row in before[1:]}
        new = {row.rid: row for row in after[1:]}
        self.assertEqual(set(new)-set(old), {'req_mpfb_br_f_hair_b5', 'req_br_frame_v1_hair'})
        self.assertTrue(set(old) <= set(new))
        for rid, row in old.items():
            allowed = 'MODL' if rid in ('req_mpfb_br_f_fit_b4', 'req_br_frame_v1_head') else 'KNAM' if rid in ('req_preview_breton_v4', 'req_breton_frame_v1') else None
            self.assertEqual([(k, v) for k, v in row.fields if k != allowed], [(k, v) for k, v in new[rid].fields if k != allowed], rid)
        for rid, race in [('req_mpfb_br_f_hair_b5', b'Breton\0'), ('req_br_frame_v1_hair', b'req_br_frame_v1\0')]:
            self.assertEqual(new[rid].kind, b'BODY')
            self.assertEqual(one(new[rid].fields, 'FNAM'), race)
            self.assertEqual(one(new[rid].fields, 'BYDT'), bytes((1, 0, 1, 0)))

    def test_original_body_resources_and_licensed_sources_are_exact(self):
        baseline = json.loads((ART/'production_before.json').read_text())
        production = ROOT/'optional/requiem_visuals'
        for name, expected in baseline.items():
            if name.startswith(('meshes/', 'textures/')) or name == 'RequiemVisuals.omwaddon':
                self.assertEqual(sha(production/name), expected, name)
        self.assertEqual(sha(ROOT/PROFILE['sourceBlend']), PROFILE['sourceBlendSha256'])
        self.assertEqual(sha(ROOT/PROFILE['sourceHead']), PROFILE['sourceHeadSha256'])
        provenance = json.loads((ROOT/'tools/body_assets/makehuman_bob01/provenance.json').read_text())
        for name, expected in provenance['sourceFiles'].items():
            self.assertEqual(sha(ROOT/'tools/body_assets/makehuman_bob01'/name), expected)
        self.assertEqual(provenance['license'], 'CC0-1.0')
        self.assertFalse(provenance['vanillaHairUsed'])


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--component', type=Path, default=ROOT/'optional/requiem_visuals')
    COMPONENT = parser.parse_args().component
    result = unittest.TextTestRunner(verbosity=2).run(unittest.defaultTestLoader.loadTestsFromTestCase(HeadFinishChecks))
    raise SystemExit(not result.wasSuccessful())
