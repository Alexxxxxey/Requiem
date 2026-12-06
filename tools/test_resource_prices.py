#!/usr/bin/env python3
"""Focused native price/preservation invariants, using independent fixture values."""
from pathlib import Path
import struct
import subprocess
import tempfile
import unittest

import build_resource_prices as patch


MATERIALS = {
    'copperOre': 't_ingmine_orecopper_01', 'copperIngot': 'rq_ingot_copper_01',
    'ironOre': 't_ingmine_oreiron_01', 'coal': 't_ingmine_coal_01',
    'silverOre': 't_ingmine_oresilver_01', 'goldOre': 't_ingmine_oregold_01',
    'orichalcumOre': 't_ingmine_oreorichalcum_01',
    'adamantiumOre': 'ingred_adamantium_ore_01', 'rawEbony': 'ingred_raw_ebony_01',
    'rawGlass': 'ingred_raw_glass_01', 'rawStalhrim': 'ingred_raw_stalhrim_01',
    'ironIngot': 'rq_ingot_iron_01', 'steelIngot': 'rq_ingot_steel_01',
    'silverIngot': 'rq_ingot_silver_01', 'goldIngot': 'rq_ingot_gold_01',
    'orichalcumIngot': 'rq_ingot_orichalcum_01',
    'adamantiumIngot': 'rq_ingot_adamantium_01',
    'ebonyIngot': 'rq_ingot_ebony_01', 'dwarvenIngot': 'rq_ingot_dwarven_01',
}
VARIANTS = {
    'silverIngots': [f'rq_ingot_silver_{n:02}' for n in range(1, 5)],
    'goldIngots': [f'rq_ingot_gold_{n:02}' for n in range(1, 4)],
}
# Deliberately unrelated to the production balance: tests exercise field
# transformations without becoming another copy of the approved price table.
VALUES = {key: 101 + index * 13 for index, key in enumerate(MATERIALS)}


def lua(value):
    if isinstance(value, dict):
        return '{' + ','.join('[' + repr(key) + ']=' + lua(item) for key, item in value.items()) + '}'
    if isinstance(value, list):
        return '{' + ','.join(lua(item) for item in value) + '}'
    return repr(value)


def header(count, masters=()):
    fields = [('HEDR', struct.pack('<fI32s256sI', 1.3, 0, b'Price fixture author', b'Keep original description', count))]
    for name in masters:
        fields.extend([('MAST', name.encode('ascii') + b'\0'), ('DATA', struct.pack('<Q', 123456))])
    fields.append(('XXXX', b'preserve trailing header metadata'))
    return patch.Record(b'TES3', b''.join(patch.sub(tag, data) for tag, data in fields), 19, 0x10)


def resource(kind, rid, value=57):
    # Effect, skill and attribute arrays are meaningful and nonzero. Preserve
    # all of them, native weight, script, names/assets, header flags and unknown.
    data_tag = 'IRDT' if kind == b'INGR' else 'MCDT'
    data = struct.pack('<fi', 3.375, value)
    data += struct.pack('<12i', 14, 17, 75, 79, 0, 2, -1, 26, 1, 3, -1, 7) if kind == b'INGR' else struct.pack('<I', 1)
    fields = [('NAME', rid.encode('ascii') + b'\0'), ('MODL', b'n\\fixture_resource.nif\0'),
              ('FNAM', 'Ресурс теста'.encode('cp1251') + b'\0'), (data_tag, data),
              ('ITEX', b'n\\fixture_resource.dds\0'), ('SCRI', b'resource_fixture_script\0')]
    return patch.Record(kind, b''.join(patch.sub(tag, payload) for tag, payload in fields), 23, 0x10)


def cell():
    fields = [('NAME', b'Price Test Cell\0'), ('DATA', struct.pack('<Iii', 1, 0, 0)),
              ('AMBI', struct.pack('<IIIf', 0x123456, 0x654321, 0x112233, 0.75)),
              ('FRMR', struct.pack('<I', 0x03000021)), ('NAME', b't_ingmine_oregold_01\0'),
              ('DATA', struct.pack('<6f', 100, 200, 300, 0, 0, 1.2))]
    return patch.Record(b'CELL', b''.join(patch.sub(tag, payload) for tag, payload in fields), 29, 0x10)


def write(path, body, masters=()):
    path.write_bytes(header(len(body), masters).raw + b''.join(record.raw for record in body))


def replace_field(record, tag, payload):
    return patch.Record(record.kind, b''.join(patch.sub(name, payload if name == tag else value)
                                            for name, value in record.fields), record.unknown, record.flags)


class ResourcePriceTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix='requiem-resource-price-tests-')
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.cfg = self.root / 'scripts/Requiem/balance_config.lua'
        self.cfg.parent.mkdir(parents=True)
        self.cfg.write_text('return {crafting={resourceValues=' + lua(VALUES) + '}}\n')
        self.registry = self.cfg.with_name('crafting_records.lua')
        self.registry.write_text('return ' + lua({'materials': MATERIALS, 'variants': VARIANTS}) + '\n')
        groups = {name: [] for name in ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm', 'Tamriel_Data.esm')}
        for key, rid in MATERIALS.items():
            if key.endswith('Ingot'):
                continue
            source = ('Bloodmoon.esm' if key == 'rawStalhrim' else 'Tribunal.esm' if key == 'adamantiumOre'
                      else 'Morrowind.esm' if key in ('rawEbony', 'rawGlass') else 'Tamriel_Data.esm')
            groups[source].append(resource(b'INGR', rid))
        self.sources = []
        for name, body in groups.items():
            path = self.root / name
            write(path, body)
            self.sources.append(path)
        ingot_ids = {rid for key, rid in MATERIALS.items() if key.endswith('Ingot')}
        ingot_ids.update(rid for group in VARIANTS.values() for rid in group)
        self.ingots = [resource(b'MISC', rid) for rid in sorted(ingot_ids)]
        self.unrelated = resource(b'MISC', 'keep_unrelated_resource', 667)
        self.cell = cell()
        self.main = self.root / patch.ADDON
        self.masters = ('Morrowind.esm', 'Tribunal.esm', 'Tamriel_Data.esm')
        write(self.main, [self.unrelated, self.cell] + self.ingots, self.masters)
        for name in patch.LOCALIZATIONS:
            write(self.root / name, [resource(b'MISC', 'locale_unrelated', 777)])
        self.before = {path: path.read_bytes() for path in self.root.iterdir() if path.is_file()}

    def generate(self):
        return patch.build(self.root, self.sources + [self.main])

    def native_output(self):
        outputs, report = self.generate()
        self.main.write_bytes(outputs[self.main])
        return list(patch.records(self.main)), report

    def restore(self):
        for path, data in self.before.items():
            path.write_bytes(data)

    def test_only_the_four_value_bytes_change_for_both_native_types(self):
        for kind, tag in ((b'INGR', b'IRDT'), (b'MISC', b'MCDT')):
            with self.subTest(kind=kind):
                original = resource(kind, 'fixture_resource', 57)
                output = patch.patch_value(original, 98765)
                offset = original.raw.index(tag) + 8 + 4
                self.assertEqual(output.raw[:offset], original.raw[:offset])
                self.assertEqual(output.raw[offset + 4:], original.raw[offset + 4:])
                self.assertEqual(output.raw[offset:offset + 4], struct.pack('<i', 98765))
                self.assertEqual((output.unknown, output.flags), (23, 0x10))

    def test_central_fixture_values_expand_exact_silver_and_gold_variants(self):
        targets = patch.read_balance(self.root)
        expected = set(MATERIALS.values()) | {rid for group in VARIANTS.values() for rid in group}
        self.assertEqual(set(targets), expected)
        self.assertEqual(len(targets), 24)
        for key, rid in MATERIALS.items():
            self.assertEqual(targets[rid]['value'], VALUES[key])
            self.assertEqual(targets[rid]['kind'], b'MISC' if key.endswith('Ingot') else b'INGR')
        for key, group in (('silverIngot', 'silverIngots'), ('goldIngot', 'goldIngots')):
            self.assertEqual({targets[rid]['value'] for rid in VARIANTS[group]}, {VALUES[key]})

    def test_generation_is_main_only_and_preserves_sources_localizations_and_unrelated_records(self):
        outputs, report = self.generate()
        self.assertEqual(set(outputs), {self.main})
        for path, original in self.before.items():
            self.assertEqual(path.read_bytes(), original, 'build must not mutate any input')
        self.main.write_bytes(outputs[self.main])
        body = list(patch.records(self.main))[1:]
        self.assertEqual(body[0].raw, self.unrelated.raw)
        self.assertEqual(body[1].raw, self.cell.raw)
        targets = patch.read_balance(self.root)
        actual = {record.rid: record for record in body if record.kind in (b'INGR', b'MISC') and record.rid in targets}
        self.assertEqual(set(actual), set(targets))
        for rid, target in targets.items():
            self.assertEqual(patch.record_value(actual[rid]), target['value'])
        self.assertEqual(report['newOverrides'], 10)
        self.assertEqual(report['existingTargets'], 14)

    def test_header_count_master_prefix_and_existing_cell_indices_are_preserved(self):
        original = list(patch.records(self.main))
        output, _ = self.native_output()
        before_fields, after_fields = original[0].fields, output[0].fields
        old_masters = [value for tag, value in before_fields if tag == 'MAST']
        new_masters = [value for tag, value in after_fields if tag == 'MAST']
        self.assertEqual(new_masters, old_masters + [b'Bloodmoon.esm\0'])
        self.assertEqual(dict(after_fields)['HEDR'][:296], dict(before_fields)['HEDR'][:296])
        self.assertEqual(struct.unpack_from('<I', dict(after_fields)['HEDR'], 296)[0], len(output) - 1)
        self.assertEqual((output[0].unknown, output[0].flags), (original[0].unknown, original[0].flags))
        self.assertEqual(after_fields[1:len(before_fields) - 1], before_fields[1:len(before_fields) - 1])
        self.assertEqual(after_fields[len(before_fields) - 1][0], 'MAST')
        self.assertEqual(after_fields[len(before_fields)][0], 'DATA')
        self.assertEqual(after_fields[-1], before_fields[-1], 'new masters precede trailing metadata')
        self.assertEqual(output[2].raw, original[2].raw)
        self.assertEqual(output[3:3 + len(self.ingots)], [patch.patch_value(record, VALUES[next(key for key, rid in MATERIALS.items() if rid == record.rid)])
                         if record.rid in MATERIALS.values() else patch.patch_value(record, VALUES['silverIngot'] if 'silver' in record.rid else VALUES['goldIngot'])
                         for record in original[3:]])

    def test_repeating_a_generated_patch_is_byte_identical(self):
        first, _ = self.generate()
        self.main.write_bytes(first[self.main])
        second, report = self.generate()
        self.assertEqual(first, second)
        self.assertEqual(report['newOverrides'], 0)

    def test_missing_duplicate_or_wrong_sized_native_value_fields_fail(self):
        for kind, tag, size in ((b'INGR', 'IRDT', 56), (b'MISC', 'MCDT', 12)):
            original = resource(kind, 'fixture_resource')
            fields = original.fields
            for label, data in [('missing', [(key, value) for key, value in fields if key != tag]),
                                ('duplicate', fields + [(tag, dict(fields)[tag])]),
                                ('too_short', [(key, value[:-4] if key == tag else value) for key, value in fields]),
                                ('too_long', [(key, value + b'\0' * 4 if key == tag else value) for key, value in fields])]:
                with self.subTest(kind=kind, case=label), self.assertRaises(ValueError):
                    patch.patch_value(patch.Record(kind, b''.join(patch.sub(key, value) for key, value in data)), 123)
            self.assertEqual(len(dict(fields)[tag]), size)

    def test_missing_duplicate_deleted_and_wrong_kind_main_targets_fail(self):
        original = list(patch.records(self.main))
        target = self.ingots[0]
        for case in ('missing', 'duplicate', 'deleted', 'wrong_kind'):
            with self.subTest(case=case):
                body = original[1:]
                if case == 'missing':
                    body = [record for record in body if record.raw != target.raw]
                elif case == 'duplicate':
                    body = body + [target]
                else:
                    replacement = (patch.Record(target.kind, target.payload, target.unknown, target.flags | 0x20)
                                   if case == 'deleted' else patch.Record(b'WEAP', target.payload))
                    body = [replacement if record.raw == target.raw else record for record in body]
                write(self.main, body, self.masters)
                with self.assertRaises(ValueError):
                    self.generate()
                self.restore()

    def test_existing_ore_metadata_change_requires_review(self):
        for case in ('source_model', 'existing_wrong_kind'):
            with self.subTest(case=case):
                self.native_output()
                target = MATERIALS['rawEbony']
                if case == 'source_model':
                    source = next(path for path in self.sources if path.name == 'Morrowind.esm')
                    native = list(patch.records(source))[1:]
                    native = [replace_field(record, 'MODL', b'n\\changed_resource.nif\0') if record.rid == target else record for record in native]
                    write(source, native)
                else:
                    native = list(patch.records(self.main))
                    replaced = [resource(b'MISC', target) if patch.target_id(record, {target}) else record for record in native[1:]]
                    self.main.write_bytes(native[0].raw + b''.join(record.raw for record in replaced))
                with self.assertRaises(ValueError):
                    self.generate()
                self.restore()

    def test_localized_target_override_is_rejected_even_if_not_in_active_paths(self):
        for name in patch.LOCALIZATIONS:
            with self.subTest(locale=name):
                write(self.root / name, [resource(b'MISC', MATERIALS['goldIngot'])])
                with self.assertRaisesRegex(ValueError, 'resource override requiring review'):
                    self.generate()
                self.restore()

    def test_missing_deleted_or_unapproved_independent_source_is_rejected(self):
        source = next(path for path in self.sources if path.name == 'Bloodmoon.esm')
        native = list(patch.records(source))[1]
        for case in ('missing', 'deleted', 'wrong_kind', 'unapproved', 'duplicate_filename'):
            with self.subTest(case=case):
                if case == 'missing':
                    write(source, [])
                elif case == 'deleted':
                    write(source, [patch.Record(native.kind, native.payload, native.unknown, native.flags | 0x20)])
                elif case == 'wrong_kind':
                    write(source, [resource(b'MISC', native.rid)])
                else:
                    late = self.root / 'LateResourceOverride.esp'
                    write(late, [native])
                with self.assertRaises(ValueError):
                    extra = [late] if case == 'unapproved' else [source] if case == 'duplicate_filename' else []
                    patch.build(self.root, self.sources + extra)
                self.restore()

    def test_invalid_central_values_and_conflicting_registry_ids_fail(self):
        for case, value in [('negative', -1), ('fractional', 1.5), ('overflow', 2147483648), ('unapproved_key', 121)]:
            with self.subTest(case=case):
                values = dict(VALUES, ironOre=value)
                if case == 'unapproved_key':
                    values['unusedNewOre'] = value
                self.cfg.write_text('return {crafting={resourceValues=' + lua(values) + '}}\n')
                with self.assertRaises((ValueError, RuntimeError, subprocess.CalledProcessError)):
                    patch.read_balance(self.root)
        self.cfg.write_text('return {crafting={resourceValues=' + lua(VALUES) + '}}\n')
        materials = dict(MATERIALS, ironOre=MATERIALS['coal'])
        self.registry.write_text('return ' + lua({'materials': materials, 'variants': VARIANTS}) + '\n')
        with self.assertRaisesRegex(ValueError, 'Conflicting resource identity'):
            patch.read_balance(self.root)

    def test_wrong_record_count_and_duplicate_master_header_fail(self):
        original = list(patch.records(self.main))
        for case in ('wrong_count', 'duplicate_master', 'missing_master_data', 'extra_header'):
            with self.subTest(case=case):
                if case == 'wrong_count':
                    self.main.write_bytes(header(999, self.masters).raw + b''.join(record.raw for record in original[1:]))
                elif case == 'duplicate_master':
                    write(self.main, original[1:], self.masters + ('Morrowind.esm',))
                elif case == 'missing_master_data':
                    fields = original[0].fields
                    del fields[2]  # DATA immediately after the first MAST.
                    invalid = patch.Record(b'TES3', b''.join(patch.sub(tag, value) for tag, value in fields))
                    self.main.write_bytes(invalid.raw + b''.join(record.raw for record in original[1:]))
                else:
                    write(self.main, original[1:] + [header(0)], self.masters)
                with self.assertRaises(ValueError):
                    self.generate()
                self.restore()


if __name__ == '__main__':
    unittest.main()
