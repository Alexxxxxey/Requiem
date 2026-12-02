"""Independent native compressed-pixel boundary checks for the local repaint."""
import argparse
import hashlib
import io
import json
from pathlib import Path
import struct
import unittest

import numpy as np
from PIL import Image, ImageDraw

from requiem_robert_texture_detail import encode_dds

ROOT = Path(__file__).resolve().parents[1]


def boundaries(before, after, regions):
    assert before[:128] == after[:128], 'DDS header changed'
    assert len(before) == len(after), 'DDS byte length changed'
    height, width = struct.unpack_from('<II', before, 12)
    offset = 128
    changed = []
    for level in range(struct.unpack_from('<I', before, 28)[0]):
        w, h = max(1, width >> level), max(1, height >> level)
        bw, bh = max(1, (w+3)//4), max(1, (h+3)//4)
        size = bw*bh*8
        a = np.frombuffer(before[offset:offset+size], np.uint8).reshape(bh, bw, 8)
        b = np.frombuffer(after[offset:offset+size], np.uint8).reshape(bh, bw, 8)
        actual = np.any(a != b, axis=2)
        coverage = np.asarray(regions.resize((w, h), Image.Resampling.LANCZOS)) > 0
        padded = np.zeros((bh*4, bw*4), bool)
        padded[:h, :w] = coverage
        allowed = padded.reshape(bh, 4, bw, 4).any(axis=(1, 3))
        assert not np.any(actual & ~allowed), ('Changed unrelated UV block', level)
        changed.append(actual)
        offset += size
    assert offset == len(before)
    return changed


class LocalTextureChecks(unittest.TestCase):
    def test_rectangular_atlas_mips(self):
        for size in [(16, 32), (32, 16)]:
            with self.subTest(size=size):
                pixels = np.arange(16 * 32 * 3, dtype=np.uint8).reshape(size[1], size[0], 3)
                image = Image.fromarray(pixels)
                raw = encode_dds(image)
                self.assertEqual(struct.unpack_from('<II', raw, 12), size[::-1])
                self.assertEqual(struct.unpack_from('<I', raw, 28)[0], 6)
                offset = 128
                for level in range(6):
                    w, h = (max(1, axis >> level) for axis in size)
                    reference = io.BytesIO()
                    image.resize((w, h), Image.Resampling.LANCZOS).save(reference, 'DDS', pixel_format='DXT1')
                    blocks = reference.getvalue()[128:]
                    self.assertEqual(raw[offset:offset + len(blocks)], blocks)
                    offset += len(blocks)
                self.assertEqual(offset, len(raw))

    def test_only_hand_and_foot_compression_blocks_change(self):
        body = json.loads((ROOT/CFG['bodyJson']).read_text())
        region, protected = (Image.new('L', (2048, 2048)) for _ in range(2))
        for mesh in body['meshes']:
            if 'loincloth' in mesh['sourceTexture'].lower():
                continue
            canvas = region if mesh['name'] in CFG['parts'] else protected
            draw = ImageDraw.Draw(canvas)
            xy = np.asarray(mesh['uv'])*2048
            for face in mesh['faces']:
                draw.polygon([tuple(xy[i]) for i in face], fill=255)
        protected_blocks = np.asarray(protected).reshape(512, 4, 512, 4).any(axis=(1, 3))
        for name in CFG['textures']:
            before = (SOURCE/DELIVERY['textures'][name]['source']).read_bytes()
            after = (COMPONENT/DELIVERY['textureRoot']/name).read_bytes()
            changed = boundaries(before, after, region)
            self.assertGreater(changed[0].sum(), 1000, name)
            self.assertFalse(np.any(changed[0] & protected_blocks), name)
            self.assertEqual(len(changed), 12)
        # This guard must reject a deliberately corrupted unrelated body block.
        wrong = bytearray(after)
        block = int(np.flatnonzero(~np.asarray(region).reshape(512, 4, 512, 4)
                                   .any(axis=(1, 3)).ravel())[0])
        wrong[128+8*block] ^= 1
        with self.assertRaisesRegex(AssertionError, 'Changed unrelated UV block'):
            boundaries(before, bytes(wrong), region)

    def test_original_sources_and_underwear_remain_exact(self):
        for name, row in DELIVERY['textures'].items():
            raw = (SOURCE/row['source']).read_bytes()
            self.assertEqual(hashlib.sha256(raw).hexdigest(), row['sha256'])
            if name not in CFG['textures']:
                self.assertEqual(raw, (COMPONENT/DELIVERY['textureRoot']/name).read_bytes())

    def test_first_person_uses_the_same_local_repaint(self):
        from build_dark_seducer_blockout import export_body
        for variant in DELIVERY['variants']:
            model = COMPONENT/DELIVERY['nativeRoot']/(variant['code']+'_f.1st.nif')
            hands = export_body(model, expected_mesh_count=None)['meshes']
            self.assertEqual(len(hands), 2)
            for hand in hands:
                name = hand['sourceTexture'].replace('\\', '/').split('/')[-1]
                fp_profile = DELIVERY.get('firstPersonTextureProfile')
                self.assertEqual(name, variant['code']+('_f_hands.dds' if fp_profile else '_f.dds'))
                with Image.open(COMPONENT/DELIVERY['textureRoot']/name) as im:
                    self.assertEqual(im.size, (4096, 4096) if fp_profile else (2048, 2048))


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--component', type=Path, default=ROOT/'optional/requiem_visuals')
    parser.add_argument('--robert-data', type=Path, required=True)
    args = parser.parse_args()
    COMPONENT, SOURCE = args.component, args.robert_data
    DELIVERY = json.loads((ROOT/'tools/body_assets/robert_frame_delivery_v1.json').read_text())
    CFG = json.loads((ROOT/DELIVERY['textureDetailProfile']).read_text())
    result = unittest.TextTestRunner(verbosity=2).run(unittest.defaultTestLoader.loadTestsFromTestCase(LocalTextureChecks))
    raise SystemExit(0 if result.wasSuccessful() else 1)
