#!/usr/bin/env python3
"""Focused native authored placement, identity and preservation fixtures."""
import copy
import csv
import hashlib
import json
import math
from pathlib import Path
import struct
import tempfile
import unittest
from unittest.mock import patch

import build_ore_placement as ore
from build_property_catalog import extract, records


def header(masters=(), count=0):
    fields = [('HEDR', struct.pack('<fI32s256sI', 1.3, 0, b'Fixture', b'Native fixture', count))]
    for master in masters:
        fields.extend([('MAST', ore.cstring(master.name)), ('DATA', struct.pack('<Q', master.stat().st_size))])
    return ore.record('TES3', fields)


def placed(index, rid, xyz):
    return [('FRMR', struct.pack('<I', index)), ('NAME', ore.cstring(rid)),
            ('DATA', struct.pack('<6f', *xyz, 0, 0, 0))]


def cell_prefix(name):
    return [('NAME', ore.cstring(name)), ('DATA', struct.pack('<Iii', 1, 0, 0)),
            ('WHGT', struct.pack('<f', -400)), ('AMBI', struct.pack('<IIIf', 0x112233, 0x223344, 0x334455, 0.75))]


def container(rid, model):
    return ore.record('CONT', [('NAME', ore.cstring(rid)), ('MODL', ore.cstring(model)),
                               ('FNAM', ore.cstring('Ore')), ('CNDT', struct.pack('<f', 0)),
                               ('FLAG', struct.pack('<I', 9))])


class NativeOreFixture(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix='requiem-ore-fixture-')
        self.root = Path(self.tmp.name)
        self.morrowind = self.root / 'Morrowind.esm'
        self.td = self.root / 'Tamriel_Data.esm'
        self.tribunal = self.root / 'Tribunal.esm'
        self.main = self.root / 'Requiem.omwaddon'
        self.model = 'TR\\o\\iron.nif'
        self.morrowind.write_bytes(header(count=4)
            + ore.record('STAT', [('NAME', b'wall\0'), ('MODL', b'wall.nif\0')])
            + ore.record('NPC_', [('NAME', b'guard\0'), ('FNAM', b'Guard\0'), ('AIDT', bytes([30, 0, 90, 0, 0, 0, 0, 0, 0, 0, 0, 0]))])
            + ore.record('CELL', cell_prefix('Cave A') + placed(5, 'wall', [0, 0, 0]) + placed(6, 'guard', [500, 500, 0]))
            + ore.record('CELL', cell_prefix('Cave B')))
        self.tribunal.write_bytes(header([self.morrowind]))
        raw = b''.join(ore.record('INGR', [('NAME', ore.cstring(rid)), ('MODL', b'ore.nif\0')])
                       for rid in ('iron', 'coal', 'ebony'))
        self.td.write_bytes(header([self.morrowind], 4) + container('iron_vein', self.model) + raw)
        unrelated = ore.record('GMST', [('NAME', b'fFixture\0'), ('FLTV', struct.pack('<f', 7))])
        # Include a nonzero unknown record-header field; rebuilding unrelated
        # records rather than retaining their bytes would destroy it.
        unrelated = unrelated[:8] + struct.pack('<I', 0x12345678) + unrelated[12:]
        self.main.write_bytes(header([self.morrowind, self.tribunal, self.td], 3) + unrelated
                             + container(ore.COAL, ore.COAL_MODEL)
                             + ore.record('CELL', cell_prefix('Cave A') + placed(0x01000005, 'wall', [10, 0, 0])
                                          + placed(20, 'wall', [20, 0, 0])))
        self.paths = [self.morrowind, self.tribunal, self.td, self.main]
        self.sources = ore.read_sources(self.paths, 'cp1251')
        self.metadata = {'iron_vein': {'id': 'iron_vein', 'material': 'ironOre', 'source': self.td.name, 'model': self.model},
                         ore.COAL: {'id': ore.COAL, 'material': 'coal', 'source': self.main.name, 'model': ore.COAL_MODEL}}
        self.raw_materials = {'ironOre': 'iron', 'coal': 'coal', 'rawEbony': 'ebony'}
        self.plans = {'A': ore.Plan('A', 'ironOre', 2, frozenset({'cave a'})),
                      'B': ore.Plan('B', 'coal', 1, frozenset({'cave b'}))}
        self.document = {'schemaVersion': 1, 'placements': [
            {'id': 'a_01', 'dungeon': 'A', 'cellId': 'cave a', 'recordId': 'iron_vein', 'position': [100, 200, 30], 'rotation': [0, 0, math.pi], 'scale': 0.5},
            {'id': 'a_02', 'dungeon': 'A', 'cellId': 'cave a', 'recordId': 'iron_vein', 'position': [300, 400, 30], 'rotation': [0, 0.5, 1], 'scale': 1},
            {'id': 'b_01', 'dungeon': 'B', 'cellId': 'cave b', 'recordId': ore.COAL, 'position': [500, 600, 30], 'rotation': [0, 0, 0], 'scale': 0.5},
        ]}

    def tearDown(self):
        self.tmp.cleanup()

    def validate(self, document=None, **kwargs):
        return ore.validate_placements(document or self.document, self.plans, self.metadata,
                                       self.raw_materials, kwargs.get('sources', self.sources))

    def add_gold_source(self):
        model = 'TR\\o\\gold.nif'
        body = [raw for kind, _, _, _, raw in ore.read_raw_records(self.td) if kind != 'TES3']
        body.extend([container('gold_vein', model),
                     ore.record('INGR', [('NAME', b'gold\0'), ('MODL', b'gold.nif\0')])])
        self.td.write_bytes(header([self.morrowind], len(body)) + b''.join(body))
        self.metadata['gold_vein'] = {'id': 'gold_vein', 'material': 'goldOre',
                                     'source': self.td.name, 'model': model}
        self.raw_materials['goldOre'] = 'gold'
        self.sources = ore.read_sources(self.paths, 'cp1251')

    def gold_document(self):
        self.plans['A'] = ore.Plan('A', 'goldOre', 2, frozenset({'cave a'}), frozenset({'cave a'}))
        doc = copy.deepcopy(self.document)
        for row in doc['placements'][:2]:
            row['recordId'] = 'gold_vein'
            row['evidence'] = {'guardRefId': 'morrowind.esm:000006'}
        return doc

    def test_additive_native_master_indices_and_original_preservation(self):
        before = {p.name: hashlib.sha256(p.read_bytes()).hexdigest() for p in self.paths}
        output, report = ore.build(self.document, self.plans, self.metadata, self.raw_materials, self.sources)
        plugin = self.root / ore.ADDON
        plugin.write_bytes(output)
        ore.validate_output(plugin, output, self.sources, report)
        self.assertEqual(report['masters'], ['Morrowind.esm', 'Tribunal.esm', 'Tamriel_Data.esm', 'Requiem.omwaddon'])
        self.assertEqual(report['veins'], 3)
        _, _, refs, _ = extract(self.paths + [plugin], 'cp1251')
        new = [r for group in refs.values() for r in group if r['source'] == ore.ADDON]
        self.assertEqual(len(new), 3)
        self.assertTrue(all(r['refId'].startswith(ore.ADDON.lower() + ':') for r in new))
        self.assertEqual(before, {p.name: hashlib.sha256(p.read_bytes()).hexdigest() for p in self.paths})

    def test_stable_ids_and_deterministic_row_order(self):
        first = ore.build(self.document, self.plans, self.metadata, self.raw_materials, self.sources)[0]
        reordered = copy.deepcopy(self.document)
        reordered['placements'].reverse()
        self.assertEqual(first, ore.build(reordered, self.plans, self.metadata, self.raw_materials, self.sources)[0])

    def test_malformed_vectors_scale_schema_and_boolean_numbers(self):
        cases = [('position', [float('nan'), 0, 0]), ('position', [1, 2]),
                 ('rotation', [0, 0, 90]), ('scale', 0.49), ('scale', 2.1), ('scale', True)]
        for key, bad in cases:
            with self.subTest(key=key, bad=bad):
                doc = copy.deepcopy(self.document)
                doc['placements'][0][key] = bad
                with self.assertRaises(ValueError):
                    self.validate(doc)
        with self.assertRaises(ValueError):
            self.validate({'schemaVersion': 2, 'placements': []})

    def test_duplicate_ids_float32_positions_and_hash_collision(self):
        doc = copy.deepcopy(self.document)
        doc['placements'][1]['id'] = doc['placements'][0]['id']
        with self.assertRaisesRegex(ValueError, 'duplicate'):
            self.validate(doc)
        doc = copy.deepcopy(self.document)
        doc['placements'][1]['position'] = [100 + 1e-9, 200, 30]
        with self.assertRaisesRegex(ValueError, 'Duplicate native placement'):
            self.validate(doc)
        with patch.object(ore, 'stable_ref_number', return_value=1):
            with self.assertRaisesRegex(ValueError, 'hash collision'):
                self.validate()

    def test_per_dungeon_count_cells_and_materials_fail_closed(self):
        for edit in ('count', 'cell', 'material'):
            doc = copy.deepcopy(self.document)
            if edit == 'count':
                doc['placements'].pop()
            elif edit == 'cell':
                doc['placements'][0]['cellId'] = 'cave b'
            else:
                doc['placements'][0]['recordId'] = ore.COAL
            with self.subTest(edit=edit), self.assertRaises(ValueError):
                self.validate(doc)
        for key, wrong in [('placementCount', 79), ('dungeonCount', 30)]:
            doc = copy.deepcopy(self.document)
            doc[key] = wrong
            with self.subTest(metadata=key), self.assertRaisesRegex(ValueError, 'metadata counts'):
                self.validate(doc)

    def test_source_model_script_and_raw_mapping(self):
        kind, fields, source = self.sources.definitions['iron_vein']
        for new_fields in (dict(fields, SCRI=b'unsafe\0'), dict(fields, MODL=b'changed.nif\0'), dict(fields, FLAG=struct.pack('<I', 1))):
            self.sources.definitions['iron_vein'] = (kind, new_fields, source)
            with self.assertRaises(ValueError):
                self.validate()
        self.sources.definitions['iron_vein'] = (kind, fields, source)
        del self.sources.definitions['iron']
        with self.assertRaisesRegex(ValueError, 'Unresolved raw'):
            self.validate()

    def test_existing_deposit_excludes_all_parts_of_group(self):
        self.plans['A'] = ore.Plan('A', 'ironOre', 2, frozenset({'cave a', 'cave b'}))
        self.sources.refs['cave b'].append({'recordId': ore.COAL, 'refId': 'morrowind.esm:abc123'})
        with self.assertRaisesRegex(ValueError, 'Existing natural'):
            self.validate()

    def test_guard_reference_is_fixed_actor_in_same_cell_and_nearby(self):
        self.plans['A'] = ore.Plan('A', 'rawEbony', 2, frozenset({'cave a'}))
        self.metadata['iron_vein']['material'] = 'rawEbony'
        with self.assertRaisesRegex(ValueError, 'explicit fixed native guard'):
            self.validate()
        doc = copy.deepcopy(self.document)
        for row in doc['placements'][:2]:
            row['evidence'] = {'guardRefId': 'morrowind.esm:000006'}
        self.validate(doc)
        doc['placements'][0]['evidence']['guardRefId'] = 'morrowind.esm:000005'
        with self.assertRaisesRegex(ValueError, 'not a native actor'):
            self.validate(doc)
        doc['placements'][0]['evidence']['guardRefId'] = 'morrowind.esm:000006'
        doc['placements'][0]['position'] = [3000, 3000, 0]
        with self.assertRaisesRegex(ValueError, 'too far'):
            self.validate(doc)
        doc['placements'][0]['position'] = [100, 200, 30]
        kind, fields, source = self.sources.definitions['guard']
        self.sources.definitions['guard'] = (kind, dict(fields, AIDT=bytes([30, 0, 30, 0, 0, 0, 0, 0, 0, 0, 0, 0])), source)
        with self.assertRaisesRegex(ValueError, 'peaceful/low-aggression'):
            self.validate(doc)

    def test_gold_guard_policy_rejects_missing_wrong_cell_peaceful_and_distant_guards(self):
        self.add_gold_source()
        doc = self.gold_document()
        self.validate(doc)
        for edit, message in [('missing', 'explicit fixed native guard'),
                              ('wrong cell', 'not a native actor'), ('distant', 'too far')]:
            bad = copy.deepcopy(doc)
            sources = self.sources
            if edit == 'missing':
                bad['placements'][0].pop('evidence')
            elif edit == 'wrong cell':
                sources = copy.deepcopy(self.sources)
                guard = next(r for r in sources.refs['cave a'] if r['refId'] == 'morrowind.esm:000006')
                sources.refs['cave a'].remove(guard)
                sources.refs['cave b'].append(guard)
            else:
                bad['placements'][0]['position'] = [3000, 3000, 0]
            with self.subTest(edit=edit), self.assertRaisesRegex(ValueError, message):
                self.validate(bad, sources=sources)
        kind, fields, source = self.sources.definitions['guard']
        self.sources.definitions['guard'] = (kind, dict(fields, AIDT=bytes([30, 0, 30, 0, 0, 0, 0, 0, 0, 0, 0, 0])), source)
        with self.assertRaisesRegex(ValueError, 'peaceful/low-aggression'):
            self.validate(doc)

    def test_gold_conversion_preserves_native_identity_geometry_and_unrelated_references(self):
        self.add_gold_source()
        before_sources = {p.name: hashlib.sha256(p.read_bytes()).hexdigest() for p in self.paths[:-1]}
        original, _, owned = ore.build_merged(self.main, self.document, self.plans,
                                              self.metadata, self.raw_materials, self.sources)
        self.main.write_bytes(original)
        owned_path = self.root / 'owned.json'
        owned_path.write_text(json.dumps(owned))
        self.sources = ore.read_sources(self.paths, 'cp1251', ore.read_owned_refs(owned_path))
        doc = self.gold_document()
        updated, report, converted = ore.build_merged(self.main, doc, self.plans,
                                                      self.metadata, self.raw_materials, self.sources)
        destination = self.root / 'gold' / 'Requiem.omwaddon'
        destination.parent.mkdir()
        destination.write_bytes(updated)
        ore.validate_merged_output(destination, updated, self.sources, report)

        def references(path):
            result = {}
            for kind, fields, _, _, _ in ore.read_raw_records(path):
                if kind != 'CELL':
                    continue
                prefix, blocks = ore.split_reference_fields(fields)
                cell_id = ore.text(dict(prefix)['NAME'], 'cp1251').lower()
                for block in blocks:
                    index = struct.unpack('<I', dict(block)['FRMR'])[0]
                    result[cell_id, index] = block
            return result

        before, after = references(self.main), references(destination)
        gold_keys = {(r['cellId'], r['nativeRefNumber']) for r in converted['references'] if r['dungeon'] == 'A'}
        self.assertEqual(set(before), set(after))
        for key, block in before.items():
            expected = [(tag, ore.cstring('gold_vein') if tag == 'NAME' else value) for tag, value in block] if key in gold_keys else block
            with self.subTest(native_reference=key):
                self.assertEqual(after[key], expected)
        before_other = [raw for kind, _, _, _, raw in ore.read_raw_records(self.main) if kind not in {'TES3', 'CELL'}]
        after_other = [raw for kind, _, _, _, raw in ore.read_raw_records(destination) if kind not in {'TES3', 'CELL'}]
        self.assertEqual(before_other, after_other)
        self.assertEqual(report['perMaterial'], {'coal': 1, 'goldOre': 2})
        self.assertEqual(before_sources, {p.name: hashlib.sha256(p.read_bytes()).hexdigest() for p in self.paths[:-1]})

    def test_native_euler_front_normal_contract(self):
        # This is the actual independent OpenMW ABI probe result, not a round
        # trip through the same authoring matrix decomposition implementation.
        doc = copy.deepcopy(self.document)
        doc['placements'][0]['rotation'] = [1.57079649, -0.476876736, 3.1415925]
        doc['placements'][0]['evidence'] = {'normal': [0.4590064933237785, 0.888432911978506, 0]}
        result = self.validate(doc)
        self.assertGreater(result[0]['nativeFrontDotWall'], 0.99999)
        # Original Lua-composed angles serialize into the wrong native basis.
        doc['placements'][0]['rotation'] = [-math.pi / 2, 0, -2.6647160471846525]
        with self.assertRaisesRegex(ValueError, 'Native TES3 Euler basis'):
            self.validate(doc)

    def test_main_merge_preserves_unrelated_bytes_and_refs_without_self_master(self):
        output, report, sidecar = ore.build_merged(self.main, self.document, self.plans, self.metadata, self.raw_materials, self.sources)
        destination = self.root / 'new' / 'Requiem.omwaddon'
        destination.parent.mkdir()
        destination.write_bytes(output)
        ore.validate_merged_output(destination, output, self.sources, report)
        old_gmst = next(raw for kind, _, _, _, raw in ore.read_raw_records(self.main) if kind == 'GMST')
        new_gmst = next(raw for kind, _, _, _, raw in ore.read_raw_records(destination) if kind == 'GMST')
        self.assertEqual(old_gmst, new_gmst)
        self.assertEqual(report['masters'], ['Morrowind.esm', 'Tribunal.esm', 'Tamriel_Data.esm'])
        self.assertEqual(sidecar['addon'], 'Requiem.omwaddon')
        self.assertEqual(report['originalReferencePreservation'], 'PASS')

    def test_main_merge_idempotence_updates_only_explicit_owned_refs(self):
        output, _, sidecar = ore.build_merged(self.main, self.document, self.plans, self.metadata, self.raw_materials, self.sources)
        self.main.write_bytes(output)
        owned_path = self.root / 'owned.json'
        owned_path.write_text(json.dumps(sidecar))
        owned = ore.read_owned_refs(owned_path)
        sources = ore.read_sources(self.paths, 'cp1251', owned)
        repeated, _, _ = ore.build_merged(self.main, self.document, self.plans, self.metadata, self.raw_materials, sources)
        self.assertEqual(output, repeated)
        doc = copy.deepcopy(self.document)
        doc['placements'][0]['position'][0] += 12
        updated, report, _ = ore.build_merged(self.main, doc, self.plans, self.metadata, self.raw_materials, sources)
        self.main.write_bytes(updated)
        ore.validate_merged_output(self.main, updated, sources, report)

    def test_main_merge_native_index_collision_and_absent_sidecar(self):
        with patch.object(ore, 'stable_ref_number', side_effect=[20, 21, 22]):
            with self.assertRaisesRegex(ValueError, 'collides with an unrelated'):
                ore.build_merged(self.main, self.document, self.plans, self.metadata, self.raw_materials, self.sources)
        output, _, _ = ore.build_merged(self.main, self.document, self.plans, self.metadata, self.raw_materials, self.sources)
        self.main.write_bytes(output)
        sources = ore.read_sources(self.paths, 'cp1251')
        with self.assertRaisesRegex(ValueError, 'Existing natural'):
            ore.build_merged(self.main, self.document, self.plans, self.metadata, self.raw_materials, sources)

    def test_owned_sidecar_cannot_claim_arbitrary_or_changed_reference(self):
        bad = {'schemaVersion': 1, 'addon': 'Requiem.omwaddon', 'references': [dict(self.document['placements'][0], nativeRefNumber=20)]}
        path = self.root / 'owned.json'
        path.write_text(json.dumps(bad))
        with self.assertRaisesRegex(ValueError, 'Invalid owned'):
            ore.read_owned_refs(path)

    def test_empty_main_masters_append_preserves_existing_header_and_body(self):
        body = [raw for kind, _, _, _, raw in ore.read_raw_records(self.main) if kind != 'TES3' and kind != 'CELL']
        self.main.write_bytes(header(count=len(body)) + b''.join(body))
        sources = ore.read_sources(self.paths, 'cp1251')
        before_header = list(records(self.main))[0][1]
        with self.assertRaisesRegex(ValueError, 'missing required existing masters'):
            ore.build_merged(self.main, self.document, self.plans, self.metadata, self.raw_materials, sources)
        output, report, sidecar = ore.build_merged(self.main, self.document, self.plans, self.metadata,
                                                 self.raw_materials, sources, append_masters=True)
        self.assertEqual(report['appendedMasters'], ['Morrowind.esm', 'Tribunal.esm', 'Tamriel_Data.esm'])
        self.main.write_bytes(output)
        new_records = list(ore.read_raw_records(self.main))
        self.assertEqual(body, [raw for kind, _, _, _, raw in new_records if kind != 'TES3' and kind != 'CELL'])
        after_header = new_records[0][1]
        self.assertEqual(dict(before_header)['HEDR'][:-4], dict(after_header)['HEDR'][:-4])
        ore.validate_merged_output(self.main, output, sources, report)
        owned_path = self.root / 'owned.json'
        owned_path.write_text(json.dumps(sidecar))
        repeat_sources = ore.read_sources(self.paths, 'cp1251', ore.read_owned_refs(owned_path))
        repeated, next_report, _ = ore.build_merged(self.main, self.document, self.plans, self.metadata,
                                                   self.raw_materials, repeat_sources, append_masters=True)
        self.assertEqual(output, repeated)
        self.assertEqual(next_report['appendedMasters'], [])

    def test_append_never_renumbers_existing_borrowed_references(self):
        # Start with only Morrowind as a dependency. Borrowed index1 must remain
        # index1 when Tribunal and TD dependencies are appended afterward.
        existing_body = [raw for kind, _, _, _, raw in ore.read_raw_records(self.main) if kind != 'TES3']
        self.main.write_bytes(header([self.morrowind], len(existing_body)) + b''.join(existing_body))
        sources = ore.read_sources(self.paths, 'cp1251')
        output, report, _ = ore.build_merged(self.main, self.document, self.plans, self.metadata,
                                            self.raw_materials, sources, append_masters=True)
        self.assertEqual(report['masters'], ['Morrowind.esm', 'Tribunal.esm', 'Tamriel_Data.esm'])
        self.main.write_bytes(output)
        ore.validate_merged_output(self.main, output, sources, report)

    def test_changed_guarded_plan_and_shared_cell_rejected(self):
        plan_path = self.root / 'plan.csv'
        fields = ['Подземелье', 'Основная руда', 'Всего жил', 'Части подземелья', 'Код локации', 'Размещение']
        def write(rows):
            with plan_path.open('w', encoding='utf-8-sig', newline='') as stream:
                writer = csv.DictWriter(stream, fieldnames=fields)
                writer.writeheader()
                writer.writerows(rows)
        row = {'Подземелье': 'A', 'Основная руда': 'Эбонит', 'Всего жил': 2, 'Части подземелья': 'cave a; cave b', 'Код локации': 'Cave A', 'Размещение': 'cave a'}
        write([row])
        result = ore.read_plan(plan_path, 1, 2)
        self.assertEqual(result['A'].placement_cells, frozenset({'cave a'}))
        with self.assertRaises(ValueError):
            ore.read_plan(plan_path, 2, 3)
        row['Размещение'] = 'After inspection'
        write([row])
        with self.assertRaisesRegex(ValueError, 'exact allowed'):
            ore.read_plan(plan_path)
        row['Основная руда'] = 'Железо'
        write([row, dict(row, Подземелье='B')])
        with self.assertRaisesRegex(ValueError, 'multiple planned'):
            ore.read_plan(plan_path)

    def test_gold_plan_requires_exact_placement_cells(self):
        self.add_gold_source()
        doc = self.gold_document()
        doc['placements'] = doc['placements'][:2]
        plan_path = self.root / 'gold_plan.csv'
        fields = ['Подземелье', 'Основная руда', 'Всего жил', 'Части подземелья', 'Код локации', 'Размещение']
        row = {'Подземелье': 'A', 'Основная руда': 'Золото', 'Всего жил': 2,
               'Части подземелья': 'cave a; cave b', 'Код локации': 'Cave A', 'Размещение': 'cave a'}
        def write():
            with plan_path.open('w', encoding='utf-8-sig', newline='') as stream:
                writer = csv.DictWriter(stream, fieldnames=fields)
                writer.writeheader()
                writer.writerow(row)
        write()
        self.plans = ore.read_plan(plan_path, 1, 2)
        self.validate(doc)
        bad = copy.deepcopy(doc)
        bad['placements'][0]['cellId'] = 'cave b'
        with self.assertRaisesRegex(ValueError, 'Unapproved cell'):
            self.validate(bad)
        for unspecified in ('', 'After inspection', 'cave c'):
            row['Размещение'] = unspecified
            write()
            with self.subTest(placement=unspecified), self.assertRaisesRegex(ValueError, 'exact allowed'):
                ore.read_plan(plan_path)


if __name__ == '__main__':
    unittest.main()
