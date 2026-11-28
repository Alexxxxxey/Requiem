"""Record-boundary checks for the optional playable body-test addon."""
import argparse
import hashlib
from pathlib import Path
import struct
import unittest

from build_ingredient_harvest_patch import records, one
from build_requiem_visuals_test import RACE, NPC, MODEL, OUTPUT, TEXT, payload


class VisualTestChecks(unittest.TestCase):
    def test_only_new_race_body_and_npc_records(self):
        existing = {v.split(b'\0', 1)[0].decode('cp1251', errors='replace').lower()
                    for r in SOURCE for k, v in r.fields if k == 'NAME'}
        for language in TEXT:
            rows = list(records(OUTPUT / f'Requiem_Visuals_Test_{language}.omwaddon'))[1:]
            self.assertEqual({r.kind for r in rows}, {b'RACE', b'BODY', b'NPC_'})
            self.assertFalse(existing & {r.rid.lower() for r in rows})
            self.assertEqual(len({r.rid.lower() for r in rows}), len(rows))

    def test_playable_race_baseline_and_localization(self):
        original = next(r for r in SOURCE if r.kind == b'RACE' and r.rid.lower() == 'dark elf')
        for language in TEXT:
            race = next(r for r in payload(SOURCE, language) if r.kind == b'RACE')
            self.assertEqual(race.rid, RACE)
            self.assertEqual(one(race.fields, 'RADT'), one(original.fields, 'RADT'))
            self.assertTrue(struct.unpack_from('<I', one(race.fields, 'RADT'), 136)[0] & 1)
            self.assertEqual(one(race.fields, 'FNAM').rstrip(b'\0').decode('cp1251'), TEXT[language][0])
            self.assertTrue(one(race.fields, 'DESC').rstrip(b'\0').decode('cp1251'))
            self.assertFalse(any(k == 'NPCS' for k, _ in race.fields))

    def test_complete_female_body_and_first_person_hand(self):
        rows = [r for r in payload(SOURCE, 'EN') if r.kind == b'BODY']
        female = [r for r in rows if one(r.fields, 'BYDT')[2] & 1 and one(r.fields, 'BYDT')[0] >= 2]
        self.assertEqual({one(r.fields, 'BYDT')[0] for r in female}, set(range(2, 13)))
        hand = next(r for r in female if one(r.fields, 'BYDT')[0] == 5 and not r.rid.endswith('.1st'))
        self.assertIn(hand.rid + '.1st', {r.rid for r in female})
        for r in female:
            self.assertEqual(one(r.fields, 'MODL'), MODEL.encode() + b'\0')
        for r in rows:
            self.assertEqual(one(r.fields, 'FNAM'), RACE.encode() + b'\0')
            self.assertNotIn(b'bbr', one(r.fields, 'MODL').lower())

    def test_npc_is_female_and_uses_own_head_hair(self):
        rows = payload(SOURCE, 'EN')
        npc = next(r for r in rows if r.kind == b'NPC_')
        self.assertEqual(npc.rid, NPC)
        self.assertTrue(struct.unpack('<I', one(npc.fields, 'FLAG'))[0] & 1)
        self.assertEqual(one(npc.fields, 'RNAM'), RACE.encode() + b'\0')
        by_id = {r.rid: r for r in rows if r.kind == b'BODY'}
        for field, part in (('BNAM', 0), ('KNAM', 1)):
            body = by_id[one(npc.fields, field).rstrip(b'\0').decode()]
            self.assertEqual(one(body.fields, 'BYDT')[0], part)
            self.assertTrue(one(body.fields, 'BYDT')[2] & 1)
        self.assertFalse(any(k in ('NPCO', 'NPCS', 'SCRI', 'ANAM') or k.startswith('AI_') for k, _ in npc.fields))
        self.assertEqual(one(npc.fields, 'AIDT'), bytes(12))

    def test_master_header_and_determinism(self):
        for language in TEXT:
            rows = list(records(OUTPUT / f'Requiem_Visuals_Test_{language}.omwaddon'))
            self.assertEqual(one(rows[0].fields, 'MAST'), MASTER.name.encode() + b'\0')
            self.assertEqual(struct.unpack_from('<I', one(rows[0].fields, 'HEDR'), 296)[0], len(rows)-1)
            self.assertEqual(b''.join(r.raw for r in rows[1:]), b''.join(r.raw for r in payload(SOURCE, language)))
        self.assertEqual(hashlib.sha256(MASTER.read_bytes()).hexdigest(), SOURCE_HASH)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--master', type=Path, required=True)
    args = parser.parse_args()
    MASTER = args.master
    SOURCE_HASH = hashlib.sha256(MASTER.read_bytes()).hexdigest()
    SOURCE = list(records(MASTER))
    result = unittest.TextTestRunner(verbosity=2).run(unittest.defaultTestLoader.loadTestsFromTestCase(VisualTestChecks))
    raise SystemExit(0 if result.wasSuccessful() else 1)
