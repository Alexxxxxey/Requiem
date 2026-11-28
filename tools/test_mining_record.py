#!/usr/bin/env python3
import struct
import tempfile
import unittest
from pathlib import Path
from build_ingredient_harvest_patch import Record, records, sub
from build_mining_record import build, coal_record, RID


class MiningRecordTests(unittest.TestCase):
    def test_scoped_idempotent_localized_native_record(self):
        header = Record(b'TES3', sub('HEDR', struct.pack('<fI32s256sI', 1.3, 0, b'Author', b'Fixture', 1)))
        unrelated = Record(b'MISC', sub('NAME', b'fixture\0') + sub('FNAM', b'Keep me\0'), 7, 8)
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / 'fixture.omwaddon'
            original = header.raw + unrelated.raw
            path.write_bytes(original)
            result = build(path)
            self.assertEqual(path.read_bytes(), original, 'builder itself must not mutate inputs')
            path.write_bytes(result)
            self.assertEqual(build(path), result)
            output = list(records(path))
            self.assertEqual(output[1].raw, unrelated.raw)
            self.assertEqual(output[2].rid, RID)
            self.assertEqual(struct.unpack_from('<I', dict(output[0].fields)['HEDR'], 296)[0], 2)
            fields = dict(output[2].fields)
            flags = struct.unpack('<I', fields['FLAG'])[0]
            # Match OpenMW Container::load validation, not just the builder's literal.
            self.assertTrue(flags & 0x8, 'OpenMW requires container bit 8')
            self.assertEqual(flags & 0xf4, 0, 'OpenMW rejects unknown flag bits')
            self.assertTrue(flags & 0x1, 'organic container')
            self.assertEqual(flags & 0x2, 0, 'no native respawn')
            self.assertNotIn('NPCO', fields)
            self.assertNotIn('SCRI', fields)
            self.assertEqual(fields['FNAM'].rstrip(b'\0').decode('cp1251'), 'Угольная жила')
            self.assertEqual(dict(coal_record(True).fields)['FNAM'], b'Coal Vein\0')
            self.assertNotIn(b'SimplyMining', result)
            self.assertNotIn(b'CELL', result)


if __name__ == '__main__':
    unittest.main()
