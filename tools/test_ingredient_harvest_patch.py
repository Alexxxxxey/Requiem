#!/usr/bin/env python3
"""Native harvest generation invariants; no simulated gameplay/save acceptance."""
from collections import Counter
from fractions import Fraction
import json
from pathlib import Path
import struct
import tempfile
import unittest

import build_ingredient_harvest_patch as patch


def lua(value):
    if isinstance(value, dict):
        return '{' + ','.join('[' + json.dumps(key) + ']=' + lua(item) for key, item in value.items()) + '}'
    return str(value)


def make_balance(root, values):
    cfg = {'maxCount': values['maxCount'],
           'plantChances': {key: values[f'plant.{key}'] for key in patch.FAMILIES},
           'pearls': {'ordinaryChance': values['pearl.ordinary'], 'blackChance': values['pearl.black']}}
    path = root / 'scripts/Requiem/balance_config.lua'
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text('return {crafting={gemstoneQuality={flawlessPercent=' + str(values['flawlessPercent']) + '}},alchemyMvp={harvesting=' + lua(cfg) + '}}\n')


def header(count):
    # Deliberate extra field and record-header values test exact preservation.
    fields = [('HEDR', struct.pack('<fI32s256sI', 1.3, 0, b'Fixture author', b'Preserve these bytes', count)),
              ('XXXX', b'unchanged extra header field')]
    return patch.Record(b'TES3', b''.join(patch.sub(tag, value) for tag, value in fields), 19, 0x10)


def container(rid, original, count=1, label=b'Plant', flags=11, script=b'', capacity=100.0):
    fields = [('NAME', patch.zstring(rid)), ('MODL', b'f\\test_model.nif\0'),
              ('FNAM', label + b'\0'), ('CNDT', struct.pack('<f', capacity)),
              ('FLAG', struct.pack('<I', flags))]
    if script:
        fields.append(('SCRI', script + b'\0'))
    fields += [('NPCO', struct.pack('<i32s', count, original.encode('ascii'))),
               ('XXXX', b'preserve unrelated container field')]
    return patch.Record(b'CONT', b''.join(patch.sub(tag, value) for tag, value in fields), 23, 0x10)


def write_records(path, records):
    path.write_bytes(header(len(records)).raw + b''.join(rec.raw for rec in records))


def fixture(root):
    source_records = [container(rid, original, count=3 if key == 'trama' else 2 if key == 'heather' else 1)
                      for rid, (key, original) in patch.TARGETS.items()]
    for _, (ingredient, original, _) in patch.FAMILIES.items():
        source_records.append(patch.list_record(original, 10, [ingredient]))
    source_records.append(patch.list_record('random_pearl', 50, [patch.PEARL]))
    # These must never get copied/changed as part of the approved harvest scope.
    source_records += [container('flora_gold_kanet_01_uni', 'ingred_gold_kanet_unique', 3),
                       container('kollop_01', 'ingred_pearl_01'),
                       container('flora_black_lichen_01', 'random_black_lichen'),
                       container('rock_ebony_01', 'random_ebony', 8),
                       container('organic_supply_chest', 'ingred_wickwheat_01', 20)]
    source = root / 'Morrowind.esm'
    write_records(source, source_records)
    unrelated = [patch.Record(b'GMST', patch.sub('NAME', b'test_gmst\0') + patch.sub('INTV', struct.pack('<i', 123)), 31, 0x10),
                 container('flora_gold_kanet_01_uni', 'ingred_gold_kanet_unique', 3)]
    for name in patch.ADDONS:
        write_records(root / name, unrelated)
    return source


def inventory(rec):
    return [struct.unpack('<i32s', value) for tag, value in rec.fields if tag == 'NPCO']


def by_id(records, kind):
    return {rec.rid: rec for rec in records if rec.kind == kind}


def distribution(rec):
    chance = patch.one(rec.fields, 'NNAM', 1)[0]
    entries = [value.rstrip(b'\0').decode('ascii') for tag, value in rec.fields if tag == 'INAM']
    result = {'empty': Fraction(chance, 100)}
    for item, count in Counter(entries).items():
        result[item] = Fraction(100 - chance, 100) * Fraction(count, len(entries))
    return result


class HarvestPatchTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.values = patch.read_balance(patch.ROOT)

    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix='requiem-harvest-test-')
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        make_balance(self.root, self.values)
        self.source = fixture(self.root)
        self.before = {path: path.read_bytes() for path in [self.source] + [self.root / name for name in patch.ADDONS]}

    def generate(self, sources=None):
        outputs = patch.build(self.root, sources or [self.source])
        for path, data in outputs.items():
            path.write_bytes(data)
        return outputs

    def test_41_sources_13_dedicated_lists_and_one_maximum(self):
        self.generate()
        native = list(patch.records(self.root / patch.ADDONS[0]))
        containers = by_id(native, b'CONT')
        lists = by_id(native, b'LEVI')
        self.assertEqual(set(lists), patch.OWN_LISTS)
        self.assertEqual(len(lists), 13)
        generated = {rid for rid in containers if rid in patch.TARGETS}
        self.assertEqual(generated, set(patch.TARGETS))
        self.assertEqual(len(generated), 41)
        for rid in generated:
            contents = inventory(containers[rid])
            self.assertEqual(len(contents), 1)
            count, item = contents[0]
            self.assertEqual(count, 1)
            list_id = item.rstrip(b'\0').decode('ascii')
            self.assertIn(list_id, patch.OWN_LISTS)
            self.assertLessEqual(len(list_id.encode('ascii')), 31)
        for key, (ingredient, _, _) in patch.FAMILIES.items():
            self.assertEqual(distribution(lists[f'req_harvest_{key}']),
                             {'empty': Fraction(100 - self.values[f'plant.{key}'], 100),
                              ingredient: Fraction(self.values[f'plant.{key}'], 100)})

    def test_original_addon_records_and_header_fields_stay_identical(self):
        self.generate()
        for name in patch.ADDONS:
            before_path = self.root / ('original_' + name)
            before_path.write_bytes(self.before[self.root / name])
            before = list(patch.records(before_path))
            after = list(patch.records(self.root / name))
            self.assertEqual([rec.raw for rec in before[1:]], [rec.raw for rec in after[1:len(before)]])
            self.assertEqual(before[0].unknown, after[0].unknown)
            self.assertEqual(before[0].flags, after[0].flags)
            self.assertEqual([(tag, value if tag != 'HEDR' else value[:296]) for tag, value in before[0].fields],
                             [(tag, value if tag != 'HEDR' else value[:296]) for tag, value in after[0].fields[:-2]])
            self.assertEqual(after[0].fields[-2:], [('MAST', b'OAAB_Data.esm\0'), ('DATA', struct.pack('<Q', 0))])
            self.assertEqual(struct.unpack_from('<I', patch.one(after[0].fields, 'HEDR'), 296)[0], len(after) - 1)
            self.assertEqual(len(after), len(before) + 54)

    def test_winning_source_container_defaults_are_preserved(self):
        rid = 'flora_wickwheat_01'
        override = container(rid, 'random_wickwheat', 4, label=b'Winning name', flags=9, capacity=77.5)
        later = self.root / 'later.esp'
        write_records(later, [override])
        self.generate([self.source, later])
        generated = by_id(patch.records(self.root / patch.ADDONS[0]), b'CONT')[rid]
        self.assertEqual(generated.unknown, override.unknown)
        self.assertEqual(generated.flags, override.flags)
        self.assertEqual([(tag, value) for tag, value in generated.fields if tag != 'NPCO'],
                         [(tag, value) for tag, value in override.fields if tag != 'NPCO'])
        self.assertEqual(inventory(generated)[0][0], 1)

    def test_generator_is_idempotent_and_skips_own_source_overrides(self):
        first = self.generate()
        second = patch.build(self.root, [self.source] + [self.root / name for name in patch.ADDONS])
        self.assertEqual(first, second)
        self.assertEqual(set(first), {self.root / name for name in patch.ADDONS})
        self.assertEqual(self.source.read_bytes(), self.before[self.source])

    def test_english_names_only_replace_fnam_and_preserve_russian_source(self):
        # Actual localized bytes expose the former EN regression, unlike ASCII
        # fixture names. Vary all names so preserving source labels is meaningful.
        source = list(patch.records(self.source))
        localized = []
        source_containers = {}
        for rec in source[1:]:
            if rec.kind == b'CONT' and rec.rid in patch.TARGETS:
                label = ('Русское название ' + rec.rid).encode('cp1251') + b'\0'
                rec = patch.Record(rec.kind, b''.join(patch.sub(tag, label if tag == 'FNAM' else value)
                                                    for tag, value in rec.fields), rec.unknown, rec.flags)
                source_containers[rec.rid] = rec
            localized.append(rec)
        write_records(self.source, localized)
        source_bytes = self.source.read_bytes()
        outputs = self.generate()
        expected_families = {
            'wickwheat': 'Wickwheat', 'marshmerrow': 'Marshmerrow', 'kresh': 'Kreshweed',
            'coprinus': 'Violet Coprinus', 'scathecraw': 'Scathecraw Plant',
            'russula': 'Luminous Russula', 'chokeweed': 'Chokeweed', 'saltrice': 'Saltrice',
            'stoneflower': 'Stoneflower', 'heather': 'Heather', 'roobrush': 'Roobrush',
        }
        for name in patch.ADDONS:
            records = list(patch.records(self.root / name))
            actual = [rec for rec in records if rec.kind == b'CONT' and rec.rid in patch.TARGETS]
            self.assertEqual(len(actual), 41)
            self.assertEqual(len({rec.rid for rec in actual}), 41)
            for generated in actual:
                original = source_containers[generated.rid]
                english = name == 'Requiem_EN.omwaddon'
                ignored = {'NPCO', 'FNAM'} if english else {'NPCO'}
                self.assertEqual([(tag, value) for tag, value in generated.fields if tag not in ignored],
                                 [(tag, value) for tag, value in original.fields if tag not in ignored])
                self.assertEqual((generated.unknown, generated.flags), (original.unknown, original.flags))
                label = patch.one(generated.fields, 'FNAM')
                if english:
                    rid = generated.rid
                    if rid in patch.SHELLS:
                        expected = {'kollop_01_pearl': 'Large Kollop', 'kollop_02_pearl': 'Kollop',
                                    'kollop_03_pearl': 'Small Kollop'}[rid]
                    elif rid.startswith('tramaroot_'):
                        expected = 'Trama Root'
                    elif rid.startswith('contain_trama_shrub_'):
                        expected = 'Trama Shrub'
                    else:
                        expected = expected_families[patch.TARGETS[rid][0]]
                    self.assertEqual(label, expected.encode('ascii') + b'\0')
                else:
                    self.assertEqual(label, patch.one(original.fields, 'FNAM'))
        self.assertEqual(self.source.read_bytes(), source_bytes)
        self.assertEqual(patch.build(self.root, [self.source] + [self.root / name for name in patch.ADDONS]), outputs)

    def test_all_language_orders_keep_one_exact_pearl_roll(self):
        self.generate()
        for name in patch.ADDONS:
            records = list(patch.records(self.root / name))
            pearls = [rec for rec in records if rec.kind == b'LEVI' and rec.rid == patch.PEARL_LIST]
            self.assertEqual(len(pearls), 1)
            self.assertEqual(distribution(pearls[0]), {'empty': Fraction(13, 20), patch.PEARL: Fraction(27, 100), 'requiem_gem_pearl_flawless': Fraction(3, 100), patch.BLACK_PEARL: Fraction(9, 200), 'requiem_gem_blackpearl_flawless': Fraction(1, 200)})
            entries = [value for tag, value in pearls[0].fields if tag == 'INAM']
            self.assertEqual(len(entries), 70)
            self.assertEqual([value for tag, value in records[0].fields if tag == 'MAST'], [b'OAAB_Data.esm\0'])

    def test_master_append_preserves_indices_sizes_and_existing_oaab(self):
        original = header(54)
        for name, size in [('Morrowind.esm', 123), ('Tamriel_Data.esm', 456)]:
            original = patch.Record(original.kind, original.payload + patch.sub('MAST', patch.zstring(name))
                                    + patch.sub('DATA', struct.pack('<Q', size)), original.unknown, original.flags)
        updated = patch.require_oaab(original)
        self.assertEqual(updated.fields[:-2], original.fields)
        self.assertEqual(updated.fields[-2:], [('MAST', b'OAAB_Data.esm\0'), ('DATA', struct.pack('<Q', 0))])
        self.assertEqual(patch.require_oaab(updated), updated)
        existing = patch.Record(original.kind, original.payload + patch.sub('MAST', b'oaab_data.esm\0')
                                + patch.sub('DATA', struct.pack('<Q', 789)), original.unknown, original.flags)
        self.assertEqual(patch.require_oaab(existing), existing)

    def test_balance_file_drives_generated_probabilities(self):
        changed = dict(self.values, **{'plant.wickwheat': 17, 'pearl.ordinary': 18, 'pearl.black': 2})
        make_balance(self.root, changed)
        self.generate()
        native = by_id(patch.records(self.root / patch.ADDONS[0]), b'LEVI')
        self.assertEqual(distribution(native['req_harvest_wickwheat'])['ingred_wickwheat_01'], Fraction(17, 100))
        for name in patch.ADDONS:
            pearls = by_id(patch.records(self.root / name), b'LEVI')[patch.PEARL_LIST]
            self.assertEqual(distribution(pearls), {'empty': Fraction(4, 5), patch.PEARL: Fraction(81, 500), 'requiem_gem_pearl_flawless': Fraction(9, 500), patch.BLACK_PEARL: Fraction(9, 500), 'requiem_gem_blackpearl_flawless': Fraction(1, 500)})

    def test_quest_empty_rare_ore_supply_and_original_lists_are_excluded(self):
        self.generate()
        native = list(patch.records(self.root / patch.ADDONS[0]))
        ids = {rec.rid for rec in native if rec.kind in (b'CONT', b'LEVI')}
        self.assertNotIn('kollop_01', ids)
        self.assertNotIn('flora_black_lichen_01', ids)
        self.assertNotIn('rock_ebony_01', ids)
        self.assertNotIn('organic_supply_chest', ids)
        self.assertFalse(any(rid.startswith('random_') for rid in ids))
        quest = by_id(native, b'CONT')['flora_gold_kanet_01_uni']
        self.assertEqual(inventory(quest)[0][0], 3)
        self.assertEqual(self.source.read_bytes(), self.before[self.source])

    def test_deleted_scripted_nonorganic_wrong_contents_sources_fail_without_writes(self):
        rid = 'flora_wickwheat_01'
        bad = [container(rid, 'random_wickwheat', flags=8),
               container(rid, 'random_wickwheat', script=b'quest_script'),
               container(rid, 'random_pearl'),
               container(rid, 'random_wickwheat', count=-1),
               patch.Record(b'CONT', patch.sub('NAME', patch.zstring(rid)) + patch.sub('DELE', b'\0' * 4)),
               patch.Record(b'CONT', container(rid, 'random_wickwheat').payload, flags=0x20)]
        for rec in bad:
            with self.subTest(record=rec):
                later = self.root / 'bad.esp'
                write_records(later, [rec])
                with self.assertRaises(ValueError):
                    patch.build(self.root, [self.source, later])
                for name in patch.ADDONS:
                    self.assertEqual((self.root / name).read_bytes(), self.before[self.root / name])
        later = self.root / 'bad_list.esp'
        write_records(later, [patch.list_record('random_wickwheat', 10, ['ingred_wickwheat_01', patch.PEARL])])
        with self.assertRaises(ValueError):
            patch.build(self.root, [self.source, later])

    def test_invalid_balance_and_broken_binary_rejected(self):
        for key, value in [('maxCount', 2), ('plant.wickwheat', -1), ('plant.wickwheat', 20.5), ('pearl.black', 80)]:
            with self.subTest(key=key, value=value):
                make_balance(self.root, dict(self.values, **{key: value}))
                with self.assertRaises(ValueError):
                    patch.build(self.root, [self.source])
        make_balance(self.root, self.values)
        corrupt = self.root / 'truncated.esp'
        corrupt.write_bytes(b'CONT')
        with self.assertRaises(ValueError):
            patch.build(self.root, [corrupt])
        first = self.root / patch.ADDONS[0]
        first.write_bytes(first.read_bytes()[:-1])
        with self.assertRaises(ValueError):
            patch.build(self.root, [self.source])


if __name__ == '__main__':
    unittest.main(verbosity=2)
