#!/usr/bin/env python3
import copy
import json
from pathlib import Path
import struct
import tempfile
import unittest

import build_creature_balance as patch
from build_ingredient_harvest_patch import Record, records, sub
from build_property_catalog import config_files


# Independently reviewed continuation table: level, HP, Fatigue, natural AR,
# fixed physical damage. These assertions must not derive expected balance
# from the same Lua config that supplies the builder's values.
SPECIAL_ANIMAL_STATS = {
    'bm_bear_be_unique': (15, 900, 450, 20, 120),
    'bm_bear_spr_unique': (25, 1200, 600, 40, 150),
    'bm_bear_black_claw_uniq': (12, 650, 400, 20, 110),
    'bm_wolf_caenlorn1': (20, 800, 500, 0, 95),
    'bm_wolf_caenlorn2': (20, 800, 500, 0, 95),
    'bm_wolf_caenlorn3': (20, 800, 500, 0, 95),
    'bm_wolf_hroldar': (5, 175, 250, 0, 65),
    'bm_horker_swim_unique': (10, 900, 350, 0, 75),
    'guar_llovyn_unique': (4, 200, 250, 10, 40),
    'guar_rollie_unique': (6, 300, 350, 10, 50),
    'guar_pack_tarvyn_unique': (6, 300, 350, 10, 50),
    'guar_white_unique': (10, 400, 400, 10, 60),
    'netch_bull_ilgn': (25, 1500, 800, 40, 90),
    'netch_betty_ilgn': (30, 2000, 1000, 40, 110),
    'netch_giant_unique': (35, 2500, 1200, 60, 140),
    'rat_pack_rerlas': (3, 75, 150, 0, 15),
    'rat_rerlas': (3, 75, 150, 0, 15),
    'scrib_rerlas': (3, 80, 150, 10, 15),
    'rat_telvanni_unique': (2, 35, 75, 0, 10),
    'rat_telvanni_unique_2': (2, 35, 75, 0, 10),
    'scrib_vaba-amus': (1, 30, 75, 10, 10),
    'dreugh_koal': (25, 1000, 600, 120, 120),
    'slaughterfish_hr_sfavd': (8, 250, 200, 0, 45),
    'mudcrab_unique': (2, 100, 100, 80, 30),
    'kagouti_hrk': (16, 600, 450, 20, 105),
    'kagouti_mating': (12, 450, 350, 20, 90),
    'shalk_diseased_hram': (5, 48, 150, 30, 15),
    'durzog_wild_weaker': (5, 180, 200, 10, 50),
}
CORPSE_ANIMALS = {
    'bm_horker_dead', 'dead rat', 'dead_mudcrab', 'dead_scrib', 'guar_hrmudcrabnest',
    'netch_bull_dead', 'netch_bull_dead_2', 'rat_plague_hall2', 'scrib _0hp', 'scrib _dead',
}
SMALL_ANIMAL_AI = {
    'guar': (0, 100), 'guar_feral': (0, 100), 'guar_pack': (0, 100),
    'rat': (0, 100), 'rat_cave_fgrh': (0, 100), 'rat_cave_fgt': (0, 100), 'rat_cave_hhte1': (0, 100),
    'rat_diseased': (0, 0), 'rat_plague': (0, 0), 'rat_plague_hall1': (0, 0), 'rat_plague_hall1a': (0, 0),
    'rat_blighted': (0, 0), 'rat_cave_hhte2': (0, 0),
    'kwama forager': (0, 0), 'kwama forager_tb': (0, 0), 'kwama forager blighted': (0, 0), 'shalk': (0, 0),

}
KWAMA_QUEENS = {'kwama queen' + suffix for suffix in (
    '', '_abaesen', '_ahanibi', '_akimaes', '_eluba', '_eretammus', '_gnisis', '_hairat',
    '_hhem', '_madas', '_maesa', '_matus', '_mudan', '_mudan_c', '_panabanit',
    '_sarimisun', '_shurdan', '_shurdan_c', '_sinamusa', '_zalkin')}
SMALL_ANIMAL_AI.update({rid: (0, 0) for rid in KWAMA_QUEENS | {
    'kwama worker', 'kwama worker entrance', 'kwama worker diseased', 'kwama worker blighted',
    'kwama warrior', 'kwama warrior blighted', 'kwama warrior shurdan'}})
CLIFF_RACER_AI = {
    'cliff racer': (0, 0), 'cliff racer_diseased': (0, 0), 'cliff racer_blighted': (0, 0),
}
BLIGHTED_RAT_STRENGTH_MINIMUM = {'rat_blighted': 41, 'rat_cave_hhte2': 41}


def creature(rid, health=23):
    stats = list(range(24))
    stats[0], stats[10] = 0, health
    fields = [('NAME', rid.encode() + b'\0'), ('MODL', b'r\\NixHound.NIF\0'),
              ('FNAM', 'Никс-гончая'.encode('cp1251') + b'\0'),
              ('NPDT', struct.pack('<24i', *stats)), ('FLAG', struct.pack('<I', 0x48)),
              ('AIDT', bytes(range(12))), ('NPCO', b'keep inventory bytes'),
              ('AI_W', b'keep wander package')]
    if 'blighted' in rid:
        fields += [('SCRI', b'diseaseBlackHeart\0'), ('NPCS', b'black-heart blight\0')]
    return Record(b'CREA', b''.join(sub(k, v) for k, v in fields), 17, 0)


def write_plugin(path, entries):
    header = Record(b'TES3', sub('HEDR', struct.pack('<fI32s256sI', 1.3, 0, b'Fixture', b'Keep header', len(entries)))
                    + sub('MAST', b'Morrowind.esm\0') + sub('DATA', b'\0' * 8))
    path.write_bytes(header.raw + b''.join(r.raw for r in entries))


class CreatureBalanceTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.profiles, cls.delays = patch.read_balance(patch.ROOT)

    def test_native_stats_all_attack_slots_and_unrelated_source_bytes(self):
        for rid, profile in self.profiles.items():
            original = creature(rid)
            for english in (False, True):
                result = patch.creature_record(original, profile, english)
                self.assertEqual((result.unknown, result.flags), (original.unknown, original.flags))
                before, after = dict(original.fields), dict(result.fields)
                for tag in before.keys() - {'NPDT', 'AIDT', 'FNAM'}:
                    self.assertEqual(after[tag], before[tag], tag)
                old_stats, new_stats = struct.unpack('<24i', before['NPDT']), struct.unpack('<24i', after['NPDT'])
                for i in set(range(24)) - {6, 10, 12, 17, 18, 19, 20, 21, 22}:
                    self.assertEqual(old_stats[i], new_stats[i], f'unchanged NPDT index {i}')
                self.assertEqual(new_stats[6], profile['speed'])
                self.assertEqual(new_stats[10], profile['health'])
                self.assertEqual(new_stats[12], profile['fatigue'])
                self.assertEqual(new_stats[17:23], (profile['attackMin'], profile['attackMax']) * 3)
                self.assertEqual(after['AIDT'][:2] + after['AIDT'][4:], before['AIDT'][:2] + before['AIDT'][4:])
                self.assertEqual(after['AIDT'][2], profile['fight'])
                self.assertEqual(after['AIDT'][3], profile['flee'])
                expected = patch.EN_NAMES[rid].encode() + b'\0' if english else before['FNAM']
                self.assertEqual(after['FNAM'], expected)

    def test_native_scale_add_replace_and_repeat_without_cumulative_shrink(self):
        for rid, profile in self.profiles.items():
            for source_scale in (None, 1.25):
                source = creature(rid)
                if source_scale is not None:
                    source = Record(b'CREA', source.payload + sub('XSCL', struct.pack('<f', source_scale)))
                result = patch.creature_record(source, profile)
                scales = [value for tag, value in result.fields if tag == 'XSCL']
                self.assertEqual(len(scales), 1)
                self.assertAlmostEqual(struct.unpack('<f', scales[0])[0], profile['scale'])
                self.assertEqual(patch.creature_record(result, profile).raw, result.raw)
                self.assertEqual([field for field in result.fields if field[0] != 'XSCL'],
                                 patch.creature_record(creature(rid), profile).fields[:-1])

    def test_source_order_deletion_and_owned_override_exclusion(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            base, later, own = root/'Morrowind.esm', root/'patch.esp', root/'Requiem_RU.omwaddon'
            write_plugin(base, [creature(rid) for rid in self.profiles])
            write_plugin(later, [creature('nix-hound', 99)])
            write_plugin(own, [creature('nix-hound', 999)])
            before = {p: p.read_bytes() for p in (base, later, own)}
            chosen = patch.read_sources([base, later, own])
            self.assertEqual(struct.unpack('<24i', dict(chosen['nix-hound'].fields)['NPDT'])[10], 99)
            self.assertEqual(before, {p: p.read_bytes() for p in before})
            write_plugin(later, [Record(b'CREA', creature('nix-hound').payload, flags=0x20)])
            with self.assertRaisesRegex(ValueError, 'Missing approved'):
                patch.read_sources([base, later])

    def test_all_addons_idempotent_counts_and_unrelated_record_preservation(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            sources = {rid: creature(rid) for rid in self.profiles}
            untouched = [Record(b'GMST', sub('NAME', b'fOtherSetting\0') + sub('FLTV', struct.pack('<f', 0.1))),
                         Record(b'CELL', sub('NAME', b'unchanged cell\0') + sub('DATA', b'\0'*12)),
                         creature('t_mw_fau_nixhds_01')]
            for name in patch.ADDONS:
                path = root / name
                # Existing owned records must be replaced once, never duplicated.
                old_delay = Record(b'GMST', sub('NAME', b'fCombatDelayCreature\0') + sub('FLTV', struct.pack('<f', 0.1)))
                write_plugin(path, untouched + [sources['nix-hound'], old_delay])
                english = name == 'Requiem_EN.omwaddon'
                result = patch.append_patch(path, sources, self.profiles, self.delays, english)
                path.write_bytes(result)
                self.assertEqual(patch.append_patch(path, sources, self.profiles, self.delays, english), result)
                output = list(records(path))
                self.assertEqual([r.raw for r in output[1:4]], [r.raw for r in untouched])
                self.assertEqual(struct.unpack_from('<I', dict(output[0].fields)['HEDR'], 296)[0], len(output)-1)
                self.assertEqual(len(output)-1, len(untouched)+5)
                generated = {(r.kind, r.rid): r for r in output[4:]}
                for key, (_, field) in patch.COMBAT_GMSTS.items():
                    self.assertAlmostEqual(struct.unpack('<f', dict(generated[b'GMST', key].fields)['FLTV'])[0], self.delays[field])

    def test_invalid_values_and_unsupported_targets_fail(self):
        for key, value in [('health', 0), ('speed', 1.5), ('flee', 101), ('attackMin', float('nan')),
                           ('scale', 0), ('scale', -0.8), ('scale', float('nan')),
                           ('scale', float('inf')), ('scale', True), ('fight', 101)]:
            profiles = copy.deepcopy(self.profiles)
            profiles['nix-hound'][key] = value
            with self.assertRaises(ValueError):
                patch.validate(profiles, self.delays)
        profiles = copy.deepcopy(self.profiles)
        profiles['nix-hound']['attackMin'] = profiles['nix-hound']['attackMax'] + 1
        with self.assertRaises(ValueError):
            patch.validate(profiles, self.delays)
        profiles['mod creature'] = profiles['nix-hound']
        with self.assertRaises(ValueError):
            patch.validate(profiles, self.delays)
        for value in (-1, float('inf'), True):
            with self.assertRaises(ValueError):
                patch.validate(self.profiles, dict(self.delays, npcBase=value, creatureBase=0))

    def test_hand_to_hand_reach_is_required_positive_finite_native_float(self):
        self.assertEqual(self.delays['handToHandReach'], .40)
        self.assertEqual(set(self.delays), {'npcBase', 'creatureBase', 'handToHandReach'})
        for bad in (0, -0.4, float('nan'), float('inf'), -float('inf'), True, False,
                    None, '0.4', 1e39, 1e-50, 10**1000):
            with self.subTest(value=repr(bad)):
                with self.assertRaisesRegex(ValueError, 'handToHandReach'):
                    patch.validate(self.profiles, dict(self.delays, handToHandReach=bad))
        for values in ({key: value for key, value in self.delays.items() if key != 'handToHandReach'},
                       dict(self.delays, guessedFallback=.4)):
            with self.assertRaisesRegex(ValueError, 'Missing native combat values'):
                patch.validate(self.profiles, values)

    def test_hand_to_hand_only_delta_all_addons_preserves_every_other_record(self):
        sources = {rid: creature(rid) for rid in self.profiles}
        with tempfile.TemporaryDirectory() as directory:
            for name in patch.ADDONS:
                for existing in (False, True):
                    with self.subTest(addon=name, existing=existing):
                        path = Path(directory) / name
                        distance = Record(b'GMST', sub('NAME', b'fCombatDistance\0')
                                          + sub('FLTV', struct.pack('<f', 128.0)), 19, 0x400)
                        preserved = [distance, creature('cliff racer'),
                                     Record(b'NPC_', sub('NAME', b'unchanged humanoid\0') + sub('NPDT', b'keep NPC stats')),
                                     Record(b'WEAP', sub('NAME', b'unchanged dagger\0') + sub('WPDT', bytes(range(32)))),
                                     Record(b'CELL', sub('NAME', b'unchanged cell\0') + sub('DATA', bytes(12)))]
                        write_plugin(path, preserved)
                        english = name == 'Requiem_EN.omwaddon'
                        # First establish the previously supported creature/
                        # cadence bytes, then model the current narrow change.
                        path.write_bytes(patch.append_patch(path, sources, self.profiles, self.delays, english))
                        full = list(records(path))
                        old = [record for record in full[1:] if record.rid != 'fhandtohandreach']
                        if existing:
                            old.insert(2, Record(b'GMST', sub('NAME', b'fHandToHandReach\0')
                                                  + sub('FLTV', struct.pack('<f', 1.0))))
                        path.write_bytes(patch.header_count(full[0], len(old)).raw + b''.join(record.raw for record in old))
                        before_bytes, before = path.read_bytes(), list(records(path))
                        result = patch.append_patch(path, sources, self.profiles, self.delays, english)
                        self.assertEqual(path.read_bytes(), before_bytes, 'append_patch wrote its input addon')
                        path.write_bytes(result)
                        after = list(records(path))
                        reach = [record for record in after if record.kind == b'GMST' and record.rid == 'fhandtohandreach']
                        self.assertEqual(len(reach), 1)
                        self.assertEqual(reach[0].fields, [('NAME', b'fHandToHandReach\0'),
                                                         ('FLTV', struct.pack('<f', .40))])
                        value = struct.unpack('<f', dict(reach[0].fields)['FLTV'])[0]
                        self.assertAlmostEqual(value * 128, 51.2, places=5)
                        self.assertLess(value * 128, .5 * 128)
                        keep = lambda record: not (record.kind == b'GMST' and record.rid == 'fhandtohandreach')
                        self.assertEqual([record.raw for record in before[1:] if keep(record)],
                                         [record.raw for record in after[1:] if keep(record)],
                                         'the narrow reach change altered another record or its order')
                        self.assertEqual(len(after) - len(before), 0 if existing else 1)
                        before_gmst = {record.rid for record in before if record.kind == b'GMST'}
                        after_gmst = {record.rid for record in after if record.kind == b'GMST'}
                        self.assertEqual(after_gmst - before_gmst, set() if existing else {'fhandtohandreach'})
                        old_header, new_header = dict(before[0].fields), dict(after[0].fields)
                        self.assertEqual(old_header['HEDR'][:296], new_header['HEDR'][:296])
                        self.assertEqual([field for field in before[0].fields if field[0] != 'HEDR'],
                                         [field for field in after[0].fields if field[0] != 'HEDR'])
                        self.assertEqual(int.from_bytes(new_header['HEDR'][296:], 'little'), len(after) - 1)
                        self.assertEqual(patch.append_patch(path, sources, self.profiles, self.delays, english), result)

    def test_malformed_model_and_native_fields_fail(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory)/'source.esm'
            source = creature('nix-hound')
            for tag, bad in [('NPDT', b'bad'), ('AIDT', b'bad'), ('MODL', b'r\\other.nif\0')]:
                broken = Record(b'CREA', b''.join(sub(k, bad if k == tag else v) for k, v in source.fields))
                write_plugin(path, [broken, creature('nix-hound blighted')])
                with self.assertRaises(ValueError):
                    patch.read_sources([path])


class DaedraNativeBalanceTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.hounds, cls.delays = patch.read_balance(patch.ROOT)

    def test_record_changes_exactly_level_and_health_and_localizes_names(self):
        profile = {'family': 'scamp', 'tier': 'base', 'level': 10, 'health': 200}
        base = creature('scamp')
        stats = list(struct.unpack('<24i', dict(base.fields)['NPDT']))
        stats[0] = 1
        source = Record(b'CREA', b''.join(sub(k, struct.pack('<24i', *stats) if k == 'NPDT' else v)
                                         for k, v in base.fields) + sub('NPCS', b'existing_spell\0')
                        + sub('XSCL', struct.pack('<f', 1.25)))
        for english in (False, True):
            result = patch.daedra_record(source, profile, english)
            self.assertEqual((source.flags, source.unknown), (result.flags, result.unknown))
            self.assertEqual([k for k, _ in source.fields], [k for k, _ in result.fields])
            for (tag, before), (_, after) in zip(source.fields, result.fields):
                if tag == 'NPDT':
                    old, new = struct.unpack('<24i', before), struct.unpack('<24i', after)
                    self.assertEqual((new[1], new[10]), (10, 200))
                    self.assertEqual([v for i, v in enumerate(old) if i not in (1, 10)],
                                     [v for i, v in enumerate(new) if i not in (1, 10)])
                else:
                    self.assertEqual(after, b'Scamp\0' if english and tag == 'FNAM' else before)
            self.assertEqual(patch.daedra_record(result, profile, english).raw, result.raw)
        # English names already supplied by a winning content source stay exact.
        english_source = Record(source.kind, b''.join(sub(k, b'Cyrodiilic Scamp\0' if k == 'FNAM' else v)
                                                     for k, v in source.fields))
        self.assertEqual(dict(patch.daedra_record(english_source, profile, True).fields)['FNAM'],
                         b'Cyrodiilic Scamp\0')
        custom = dict(profile, englishName='Reviewed Scamp')
        self.assertEqual(dict(patch.daedra_record(english_source, custom, True).fields)['FNAM'], b'Reviewed Scamp\0')

    def test_config_selected_tier_runtime_alias_and_invalid_native_fraction(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            path = root / 'scripts/Requiem/balance_config.lua'
            path.parent.mkdir(parents=True)
            path.write_text("""return {creatures={daedraBalance={enabled=true,
 families={ogrim={base={level=25,health=1200},potent={level=30,health=1620}}},
 sourceProfiles={['ogrim titan']={family='ogrim',tier='potent'},
 ['runtime_only']={family='ogrim',tier='base',native=false}}}}}
""")
            actual = patch.read_daedra_balance(root)
            self.assertEqual(set(actual), {'ogrim titan'})
            self.assertEqual((actual['ogrim titan']['level'], actual['ogrim titan']['health']), (30, 1620))
            for field, bad in [('health', 472.5), ('health', 0), ('level', 1.5), ('level', float('inf'))]:
                broken = copy.deepcopy(actual)
                broken['ogrim titan'][field] = bad
                with self.assertRaises(ValueError):
                    patch.validate_daedra(broken)
            path.write_text('return {creatures={daedraBalance={enabled=false}}}')
            self.assertEqual(patch.read_daedra_balance(root), {})

    def test_insert_replace_preserves_unrelated_order_and_owned_daedra_fields(self):
        native = creature('scamp')
        fields = dict(native.fields)
        stats = list(struct.unpack('<24i', fields['NPDT'])); stats[0] = 1
        source = Record(b'CREA', b''.join(sub(k, struct.pack('<24i', *stats) if k == 'NPDT' else v)
                                         for k, v in native.fields))
        daedra = {'scamp': {'family': 'scamp', 'tier': 'base', 'level': 10, 'health': 200}}
        sources = {rid: creature(rid) for rid in self.hounds}; sources['scamp'] = source
        own = Record(source.kind, source.payload + sub('XTRA', b'keep owned Daedra data'))
        untouched = [Record(b'WEAP', sub('NAME', b'rq_cursed_daedric_longsword\0') + sub('WPDT', bytes(32))),
                     Record(b'CELL', sub('NAME', b'unchanged cell\0')),
                     creature('scamp_creeper'), creature('hunger_az_01')]
        with tempfile.TemporaryDirectory() as directory:
            for name in patch.ADDONS:
                path = Path(directory) / name
                for include_existing in (False, True):
                    stream = [untouched[0], *([own] if include_existing else []), *untouched[1:]]
                    write_plugin(path, stream)
                    before = list(records(path))
                    result = patch.append_patch(path, sources, self.hounds, self.delays,
                                                name == 'Requiem_EN.omwaddon', daedra)
                    path.write_bytes(result)
                    after = list(records(path))
                    kept = [r.raw for r in after[1:] if not (r.kind == b'CREA' and r.rid in set(self.hounds) | {'scamp'})
                            and not (r.kind == b'GMST' and r.rid in patch.COMBAT_GMSTS)]
                    self.assertEqual(kept, [r.raw for r in untouched])
                    if include_existing:
                        self.assertEqual(after[2].rid, 'scamp', 'existing target position changed')
                        self.assertEqual(dict(after[2].fields)['XTRA'], b'keep owned Daedra data')
                    self.assertEqual(patch.append_patch(path, sources, self.hounds, self.delays,
                                                       name == 'Requiem_EN.omwaddon', daedra), result)
                    old_header, new_header = dict(before[0].fields), dict(after[0].fields)
                    self.assertEqual(old_header['HEDR'][:296], new_header['HEDR'][:296])
                    self.assertEqual(new_header['MAST'], old_header['MAST'])
                    self.assertEqual(int.from_bytes(new_header['HEDR'][296:], 'little'), len(after) - 1)

    def test_installed_profile_sources_and_unselected_quest_records(self):
        profiles = patch.read_daedra_balance(patch.ROOT)
        if not profiles:
            self.skipTest('central Daedra config not enabled yet')
        paths = config_files(Path.home() / 'Library/Preferences/openmw/openmw.cfg')[0]
        sources = patch.read_sources(paths, profiles)
        self.assertEqual({p['family'] for p in profiles.values()}, set(patch.DAEDRA_EN_NAMES))
        self.assertIn('ogrim titan', profiles)
        self.assertEqual((profiles['ogrim titan']['level'], profiles['ogrim titan']['health']), (30, 1620))
        self.assertNotIn('scamp_creeper', profiles)
        self.assertNotIn('golden saint_staada', profiles)
        self.assertNotIn('dremora_gothren_guard1', profiles)
        self.assertNotIn('daedroth_baladas', profiles)
        self.assertNotIn('ab_dae_atronachiron', profiles)
        for rid, profile in profiles.items():
            source = sources[rid]
            after = patch.daedra_record(source, profile)
            # Every source spell, attack, stat, flag, model and loot byte except
            # the two approved int32 fields survives the actual installed data.
            old = source.raw
            expected = []
            for tag, value in source.fields:
                if tag == 'NPDT':
                    value = value[:4] + struct.pack('<i', int(profile['level'])) + value[8:40] \
                        + struct.pack('<i', int(profile['health'])) + value[44:]
                expected.append(sub(tag, value))
            self.assertEqual(after.raw, Record(source.kind, b''.join(expected), source.unknown, source.flags).raw)
            self.assertEqual(source.raw, old)

    def test_installed_addons_preserve_equipment_quests_hounds_and_order(self):
        profiles = patch.read_daedra_balance(patch.ROOT)
        if not profiles:
            self.skipTest('central Daedra config not enabled yet')
        paths = config_files(Path.home() / 'Library/Preferences/openmw/openmw.cfg')[0]
        sources = patch.read_sources(paths, profiles)
        targets = {(b'CREA', rid) for rid in profiles} | {(b'CREA', rid) for rid in self.hounds} \
            | {(b'GMST', rid) for rid in patch.COMBAT_GMSTS}
        with tempfile.TemporaryDirectory() as directory:
            for name in patch.ADDONS:
                actual = patch.ROOT / name
                before = list(records(actual))
                result = patch.append_patch(actual, sources, self.hounds, self.delays,
                                            name == 'Requiem_EN.omwaddon', profiles)
                temp = Path(directory) / name
                temp.write_bytes(result)
                after = list(records(temp))
                def key(record):
                    return (record.kind, record.rid) if record.kind in (b'CREA', b'GMST') else None
                self.assertEqual([r.raw for r in before[1:] if key(r) not in targets],
                                 [r.raw for r in after[1:] if key(r) not in targets],
                                 'unrelated records, equipment or quest copies changed')
                fixed = {(b'CREA', rid) for rid in self.hounds} | {(b'GMST', rid) for rid in patch.DELAYS}
                self.assertEqual({key(r): r.raw for r in before[1:] if key(r) in fixed},
                                 {key(r): r.raw for r in after[1:] if key(r) in fixed},
                                 'existing hound/cadence records changed')
                self.assertEqual(patch.append_patch(temp, sources, self.hounds, self.delays,
                                                   name == 'Requiem_EN.omwaddon', profiles), result)


class AnimalNativeBalanceTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.hounds, cls.delays = patch.read_balance(patch.ROOT)
        cls.animals = patch.read_animal_balance(patch.ROOT)

    def profile(self, **changes):
        return dict(family='rat', variant='', level=1, health=25, fatigue=50,
                    naturalArmor=0, damage=10, englishName='Rat') | changes

    def test_export_uses_shared_resolver_for_blight_and_disabled_scope(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            scripts = root / 'scripts/Requiem'
            scripts.mkdir(parents=True)
            (scripts / 'creature_balance_rules.lua').write_text(
                (patch.ROOT / 'scripts/Requiem/creature_balance_rules.lua').read_text())
            config = scripts / 'balance_config.lua'
            config.write_text("""return {creatures={animalBalance={enabled=true,
blighted={levelBonus=4,healthMultiplier=1.4,damageMultiplier=1.45},
families={rat={level=1,health=25,fatigue=50,naturalArmor=7,damage=10}},
sourceProfiles={rat={family='rat',englishName='Rat'},
['rat blighted']={family='rat',variant='blighted',englishName='Blighted Rat',nativeStrengthMinimum=41}},
excludedRecords={rat_dead=true}}}}
""")
            profiles = patch.read_animal_balance(root)
            self.assertEqual(set(profiles), {'rat', 'rat blighted'})
            self.assertEqual(profiles['rat'], self.profile(naturalArmor=7))
            self.assertEqual(profiles['rat blighted'], self.profile(variant='blighted', level=5,
                             health=35, naturalArmor=7, damage=15, englishName='Blighted Rat',nativeStrengthMinimum=41))
            config.write_text('return {creatures={animalBalance={enabled=false}}}')
            self.assertEqual(patch.read_animal_balance(root), {})
            config.write_text('return {creatures={}}')
            self.assertEqual(patch.read_animal_balance(root), {})

    def test_only_approved_integer_fields_change_and_armor_is_runtime_only(self):
        source = creature('rat')
        source = Record(b'CREA', source.payload + sub('XSCL', struct.pack('<f', 1.37))
                        + sub('NPCS', b'keep rat disease\0') + sub('SCRI', b'keep rat script\0'), 37, 0x400)
        profile = self.profile()
        profile['naturalArmor'] = 80
        for english in (False, True):
            after = patch.animal_record(source, profile, english)
            self.assertEqual((after.unknown, after.flags), (source.unknown, source.flags))
            self.assertEqual([tag for tag, _ in after.fields], [tag for tag, _ in source.fields])
            for (tag, old), (_, new) in zip(source.fields, after.fields):
                if tag == 'NPDT':
                    before_stats, after_stats = struct.unpack('<24i', old), struct.unpack('<24i', new)
                    self.assertEqual((after_stats[1], after_stats[10], after_stats[12]), (1, 25, 50))
                    self.assertEqual(after_stats[17:23], (10,) * 6)
                    for i in set(range(24)) - {1, 10, 12, 17, 18, 19, 20, 21, 22}:
                        self.assertEqual(before_stats[i], after_stats[i], f'unowned NPDT {i}')
                else:
                    self.assertEqual(new, b'Rat\0' if english and tag == 'FNAM' else old, tag)
            self.assertEqual(patch.animal_record(after, profile, english).raw, after.raw)
        # No native Shield ability or other magic record is introduced for AR.
        self.assertEqual([tag for tag, _ in source.fields], [tag for tag, _ in after.fields])

    def test_small_animal_ai_export_and_native_bytes_are_opt_in(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            scripts = root / 'scripts/Requiem'
            scripts.mkdir(parents=True)
            (scripts / 'creature_balance_rules.lua').write_text(
                (patch.ROOT / 'scripts/Requiem/creature_balance_rules.lua').read_text())
            config = scripts / 'balance_config.lua'
            config.write_text("""return {creatures={animalBalance={enabled=true,
families={rat={level=1,health=25,fatigue=50,naturalArmor=0,damage=10}},
sourceProfiles={rat={family='rat',englishName='Rat'},
['rat infected']={family='rat',englishName='Infected Rat'},
['quest rat']={family='rat',englishName='Quest Rat'}}},
smallAnimals={enabled=true,
profiles={healthyRat={nativeFight=0,nativeFlee=100},diseasedRat={nativeFight=0,nativeFlee=0}},
profilesByRecordId={rat='healthyRat',['rat infected']='diseasedRat'}}}}
""")
            profiles = patch.read_animal_balance(root)
            self.assertEqual((profiles['rat']['nativeFight'], profiles['rat']['nativeFlee']), (0, 100))
            self.assertEqual((profiles['rat infected']['nativeFight'], profiles['rat infected']['nativeFlee']), (0, 0))
            self.assertNotIn('nativeFight', profiles['quest rat'])
            self.assertNotIn('nativeFlee', profiles['quest rat'])
            for rid, profile in profiles.items():
                source = creature(rid)
                source = Record(source.kind, source.payload + sub('AI_E', b'keep authored escort')
                                + sub('SCRI', b'keep disease or quest script\0'))
                result = patch.animal_record(source, profile)
                before, after = dict(source.fields), dict(result.fields)
                if rid != 'quest rat':
                    self.assertEqual(after['AIDT'][2:4], bytes((int(profile['nativeFight']), int(profile['nativeFlee']))))
                    self.assertEqual(after['AIDT'][:2] + after['AIDT'][4:], before['AIDT'][:2] + before['AIDT'][4:])
                else:
                    self.assertEqual(after['AIDT'], before['AIDT'])
                self.assertEqual(after['SCRI'], before['SCRI'])
                self.assertEqual(after['AI_E'], before['AI_E'])
                self.assertEqual(patch.animal_record(result, profile).raw, result.raw)
            config.write_text(config.read_text().replace('smallAnimals={enabled=true', 'smallAnimals={enabled=false'))
            self.assertTrue(all('nativeFight' not in p and 'nativeFlee' not in p
                                for p in patch.read_animal_balance(root).values()))

    def test_behavior_ai_groups_export_independently_and_reject_unapproved_sources(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            scripts = root / 'scripts/Requiem'
            scripts.mkdir(parents=True)
            (scripts / 'creature_balance_rules.lua').write_text(
                (patch.ROOT / 'scripts/Requiem/creature_balance_rules.lua').read_text())
            config = scripts / 'balance_config.lua'
            text = """return {creatures={animalBalance={enabled=true,
families={rat={level=1,health=25,fatigue=50,naturalArmor=0,damage=10}},
sourceProfiles={rat={family='rat'},['cliff racer']={family='rat'},['quest rat']={family='rat'}}},
smallAnimals={enabled=true,profiles={normal={nativeFight=0,nativeFlee=100}},profilesByRecordId={rat='normal'}},
cliffRacers={enabled=true,profiles={normal={nativeFight=0,nativeFlee=0}},
profilesByRecordId={['cliff racer']='normal'}}}}
"""
            config.write_text(text)
            profiles = patch.read_animal_balance(root)
            self.assertEqual((profiles['rat']['nativeFight'], profiles['rat']['nativeFlee']), (0, 100))
            self.assertEqual((profiles['cliff racer']['nativeFight'], profiles['cliff racer']['nativeFlee']), (0, 0))
            self.assertNotIn('nativeFight', profiles['quest rat'])
            config.write_text(text.replace('smallAnimals={enabled=true', 'smallAnimals={enabled=false'))
            profiles = patch.read_animal_balance(root)
            self.assertNotIn('nativeFight', profiles['rat'])
            self.assertEqual(profiles['cliff racer']['nativeFight'], 0)
            config.write_text(text.replace('cliffRacers={enabled=true', 'cliffRacers={enabled=false'))
            profiles = patch.read_animal_balance(root)
            self.assertIn('nativeFight', profiles['rat'])
            self.assertNotIn('nativeFight', profiles['cliff racer'])
            config.write_text(text.replace("profilesByRecordId={['cliff racer']='normal'}",
                                           "profilesByRecordId={['unapproved racer']='normal'}"))
            with self.assertRaisesRegex(RuntimeError, 'outside the approved animal cohort'):
                patch.read_animal_balance(root)
            config.write_text(text.replace("profilesByRecordId={['cliff racer']='normal'}",
                                           "profilesByRecordId={rat='normal'}"))
            with self.assertRaisesRegex(RuntimeError, 'duplicate animal AI source'):
                patch.read_animal_balance(root)

    def test_exact_cohort_latest_source_owned_skip_deletion_and_corpse_rejection(self):
        animals = {'rat': self.profile()}
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            base, latest, owned = root/'Morrowind.esm', root/'visuals.esp', root/'Requiem.omwaddon'
            hounds = [creature(rid) for rid in self.hounds]
            write_plugin(base, [*hounds, creature('rat'), creature('rat_guards'), creature('ab_rat'), creature('rat_dead', 0)])
            winning = creature('rat', 99)
            winning = Record(winning.kind, b''.join(sub(tag, b'custom\\rat.nif\0' if tag == 'MODL' else value)
                                                     for tag, value in winning.fields))
            write_plugin(latest, [winning])
            write_plugin(owned, [creature('rat', 999)])
            before = {p: p.read_bytes() for p in (base, latest, owned)}
            sources = patch.read_sources([base, latest, owned], animal_profiles=animals)
            self.assertEqual(set(sources), set(self.hounds) | {'rat'})
            self.assertEqual(sources['rat'].raw, winning.raw)
            self.assertEqual(before, {p: p.read_bytes() for p in before})
            for invalid in (creature('rat', 0), Record(winning.kind, winning.payload, flags=0x20),
                            Record(winning.kind, winning.payload + sub('DELE', b'\0' * 4))):
                write_plugin(latest, [invalid])
                with self.assertRaises(ValueError):
                    patch.read_sources([base, latest], animal_profiles=animals)
            with self.assertRaisesRegex(ValueError, 'overlap'):
                patch.read_sources([base], {'rat': {}}, animals)

    def test_insert_existing_composition_header_and_hound_single_transport(self):
        animal_hound = self.profile()
        animal_hound.update(family='nixHound', level=7, health=321, fatigue=456, damage=78,
                            englishName='Nix-Hound')
        animals = {'rat': self.profile(), 'nix-hound': animal_hound}
        sources = {rid: creature(rid) for rid in self.hounds}
        sources['rat'] = creature('rat')
        owned_rat = Record(b'CREA', sources['rat'].payload + sub('XTRA', b'keep concurrent animal data')
                           + sub('SCRI', b'keep owned animal script\0'))
        untouched = [creature('rat_quest'), creature('ab_rat'), creature('t_mw_fau_rat_01'),
                     Record(b'CELL', sub('NAME', b'keep cell\0'))]
        with tempfile.TemporaryDirectory() as directory:
            for name in patch.ADDONS:
                path = Path(directory) / name
                english = name == 'Requiem_EN.omwaddon'
                for include_existing in (False, True):
                    write_plugin(path, [untouched[0], *([owned_rat] if include_existing else []),
                                        *untouched[1:], sources['nix-hound']])
                    old_header = list(records(path))[0]
                    result = patch.append_patch(path, sources, self.hounds, self.delays, english,
                                                animal_profiles=animals)
                    path.write_bytes(result)
                    output = list(records(path))
                    self.assertEqual(patch.append_patch(path, sources, self.hounds, self.delays, english,
                                                       animal_profiles=animals), result)
                    targets = {(b'CREA', rid) for rid in set(self.hounds) | set(animals)} \
                        | {(b'GMST', rid) for rid in patch.COMBAT_GMSTS}
                    self.assertEqual([r.raw for r in output[1:] if (r.kind, r.rid) not in targets],
                                     [r.raw for r in untouched])
                    for rid in set(animals) | set(self.hounds):
                        self.assertEqual(sum(r.kind == b'CREA' and r.rid == rid for r in output), 1)
                    rat = next(r for r in output[1:] if r.kind == b'CREA' and r.rid == 'rat')
                    if include_existing:
                        self.assertEqual(output[2].rid, 'rat')
                        self.assertEqual(dict(rat.fields)['XTRA'], b'keep concurrent animal data')
                        self.assertEqual(dict(rat.fields)['SCRI'], b'keep owned animal script\0')
                    hound = next(r for r in output[1:] if r.kind == b'CREA' and r.rid == 'nix-hound')
                    stats = struct.unpack('<24i', dict(hound.fields)['NPDT'])
                    self.assertEqual((stats[1], stats[10], stats[12]), (7, 321, 456))
                    self.assertEqual(stats[17:23], (78,) * 6)
                    self.assertEqual(stats[6], self.hounds['nix-hound']['speed'])
                    self.assertAlmostEqual(struct.unpack('<f', dict(hound.fields)['XSCL'])[0], .8)
                    old, new = dict(old_header.fields), dict(output[0].fields)
                    self.assertEqual(new['HEDR'][:296], old['HEDR'][:296])
                    self.assertEqual(new['MAST'], old['MAST'])
                    self.assertEqual(new['DATA'], old['DATA'])
                    self.assertEqual(int.from_bytes(new['HEDR'][296:], 'little'), len(output) - 1)

    def test_invalid_profile_numbers_and_source_identity_fail(self):
        for field, bad in [('health', 0), ('level', 1.5), ('fatigue', -1), ('damage', float('nan')),
                           ('naturalArmor', True), ('naturalArmor', -1), ('nativeFight', -1),
                           ('nativeFight', 101), ('nativeFlee', True), ('nativeFlee', float('nan')),
                           ('nativeStrengthMinimum', 0), ('nativeStrengthMinimum', 41.5),
                           ('nativeStrengthMinimum', True), ('scale', 0), ('scale', -1),
                           ('scale', True), ('scale', float('nan')), ('scale', float('inf'))]:
            profile = self.profile()
            profile[field] = bad
            with self.assertRaises(ValueError):
                patch.validate_animals({'rat': profile})
        for rid in ('Rat', '', 'rat\x00'):
            with self.assertRaises(ValueError):
                patch.validate_animals({rid: self.profile()})
        profile = self.profile(); profile['variant'] = 'guessed_blighted'
        with self.assertRaises(ValueError):
            patch.validate_animals({'rat': profile})

    def test_installed_config_cohort_native_payload_and_protected_records(self):
        if not self.animals:
            self.skipTest('central animal config not enabled yet')
        paths = config_files(Path.home() / 'Library/Preferences/openmw/openmw.cfg')[0]
        sources = patch.read_sources(paths, animal_profiles=self.animals)
        self.assertEqual(len(self.animals), 115)
        self.assertEqual(len({p['family'] for p in self.animals.values()}), 47)
        self.assertEqual(sum(p['variant'] == 'blighted' for p in self.animals.values()), 28)
        self.assertNotIn('rat_guards', self.animals)
        self.assertNotIn('rat_dead', self.animals)
        self.assertFalse(any(rid.startswith(('ab_', 't_')) for rid in self.animals))
        for rid, profile in self.animals.items():
            source = sources[rid]
            original = source.raw
            result = patch.animal_record(source, profile)
            expected = []
            for tag, value in source.fields:
                if tag == 'XSCL' and 'scale' in profile:
                    continue
                if tag == 'NPDT':
                    stats = list(struct.unpack('<24i', value))
                    stats[1], stats[10], stats[12] = map(int, (profile['level'], profile['health'], profile['fatigue']))
                    if 'nativeStrengthMinimum' in profile:
                        stats[2] = max(stats[2], int(profile['nativeStrengthMinimum']))
                    stats[17:23] = [int(profile['damage'])] * 6
                    value = struct.pack('<24i', *stats)
                elif tag == 'AIDT' and 'nativeFight' in profile:
                    value = value[:2] + bytes((int(profile['nativeFight']), int(profile['nativeFlee']))) + value[4:]
                expected.append(sub(tag, value))
            if 'scale' in profile:
                expected.append(sub('XSCL', struct.pack('<f', profile['scale'])))
            self.assertEqual(result.raw, Record(source.kind, b''.join(expected), source.unknown, source.flags).raw)
            self.assertEqual(source.raw, original)
            self.assertEqual(patch.animal_record(result, profile).raw, result.raw)
            if profile.get('englishName'):
                self.assertEqual(dict(patch.animal_record(source, profile, True).fields)['FNAM'],
                                 profile['englishName'].encode('ascii') + b'\0')

    def test_reviewed_animal_scale_is_idempotent_and_preserves_other_fields(self):
        expected = {rid: .85 for rid in ('alit', 'alit_diseased', 'alit_blighted')}
        expected.update({rid: .75 for rid in ('kagouti', 'kagouti_diseased', 'kagouti_blighted',
                                             'kagouti_mating', 'kagouti_hrk')})
        expected.update({rid: .85 for rid in ('guar', 'guar_feral', 'guar_pack')})
        expected.update({rid: .65 for rid in ('netch_bull', 'netch_bull_ranched', 'netch_bull_ilgn')})
        expected.update({rid: .85 for rid in ('netch_betty', 'netch_betty_ranched', 'netch_betty_ilgn')})
        self.assertEqual({rid: p['scale'] for rid, p in self.animals.items() if 'scale' in p}, expected)
        for rid, scale in expected.items():
            profile = self.animals[rid]
            for previous in (None, 1.0, .9):
                source = creature(rid)
                fields = [(tag, value) for tag, value in source.fields if tag != 'XSCL']
                if previous is not None:
                    fields.append(('XSCL', struct.pack('<f', previous)))
                source = Record(source.kind, b''.join(sub(tag, value) for tag, value in fields))
                baseline = patch.animal_record(source, {k: v for k, v in profile.items() if k != 'scale'})
                result = patch.animal_record(source, profile)
                self.assertEqual([(k, v) for k, v in result.fields if k != 'XSCL'],
                                 [(k, v) for k, v in baseline.fields if k != 'XSCL'])
                scales = [struct.unpack('<f', v)[0] for k, v in result.fields if k == 'XSCL']
                self.assertEqual(len(scales), 1)
                self.assertAlmostEqual(scales[0], scale)
                self.assertEqual(patch.animal_record(result, profile).raw, result.raw)

    def test_installed_behavior_ai_cohort_preserves_other_source_ai(self):
        expected_ai = SMALL_ANIMAL_AI | CLIFF_RACER_AI
        selected = {rid: (int(profile['nativeFight']), int(profile['nativeFlee']))
                    for rid, profile in self.animals.items() if 'nativeFight' in profile}
        self.assertEqual(selected, expected_ai)
        self.assertEqual({rid for rid, profile in self.animals.items() if profile.get('nativeAI')},
                         {'mudcrab', 'mudcrab-diseased', 'mudcrab_hrmudcrabnest',
                          'scrib', 'scrib diseased', 'scrib blighted',
                          'alit', 'alit_diseased', 'alit_blighted',
                          'kagouti', 'kagouti_diseased', 'kagouti_blighted', 'kagouti_mating', 'kagouti_hrk',
                          'shalk_diseased', 'shalk_blighted', 'shalk_diseased_hram',
                          'netch_bull', 'netch_bull_ranched', 'netch_bull_ilgn',
                          'netch_betty', 'netch_betty_ranched', 'netch_betty_ilgn'})
        paths = config_files(Path.home() / 'Library/Preferences/openmw/openmw.cfg')[0]
        sources = patch.read_sources(paths, animal_profiles=self.animals)
        self.assertEqual({rid: profile['nativeStrengthMinimum'] for rid, profile in self.animals.items()
                          if 'nativeStrengthMinimum' in profile}, BLIGHTED_RAT_STRENGTH_MINIMUM)
        for rid, profile in self.animals.items():
            source = sources[rid]
            result = patch.animal_record(source, profile)
            before, after = dict(source.fields)['AIDT'], dict(result.fields)['AIDT']
            if rid in expected_ai:
                self.assertEqual(after[2:4], bytes(expected_ai[rid]))
                self.assertEqual(after[:2] + after[4:], before[:2] + before[4:])
            else:
                self.assertEqual(after, before, rid)
            for tag in ('AI_W', 'AI_E', 'AI_F', 'AI_T', 'SCRI', 'NPCS', 'MODL', 'FLAG', 'XSCL'):
                if tag == 'XSCL' and 'scale' in profile:
                    self.assertAlmostEqual(struct.unpack('<f', dict(result.fields)['XSCL'])[0], profile['scale'])
                    continue
                self.assertEqual([value for field, value in result.fields if field == tag],
                                 [value for field, value in source.fields if field == tag], f'{rid} {tag}')
            if rid in BLIGHTED_RAT_STRENGTH_MINIMUM:
                old_stats = struct.unpack('<24i', dict(source.fields)['NPDT'])
                new_stats = struct.unpack('<24i', dict(result.fields)['NPDT'])
                self.assertEqual(new_stats[2], max(old_stats[2], 41))
                self.assertEqual((new_stats[10], new_stats[12], new_stats[17:23]), (35, 50, (15,) * 6))
                self.assertGreaterEqual((new_stats[2] - 40) * 5, 5,
                    'max native Black-Heart self-drain leaves capacity for the native random meat drop')
                # Rebuilding must preserve a higher native/replacer Strength;
                # the carrier fix is a minimum, not a forced balance downgrade.
                stronger = list(old_stats); stronger[2] = 75
                higher_source = Record(source.kind, b''.join(sub(tag, struct.pack('<24i', *stronger)
                    if tag == 'NPDT' else value) for tag, value in source.fields), source.unknown, source.flags)
                higher = patch.animal_record(higher_source, profile)
                self.assertEqual(struct.unpack('<24i', dict(higher.fields)['NPDT'])[2], 75)
                self.assertEqual(patch.animal_record(result, profile).raw, result.raw)

    def test_approved_special_table_and_exact_continuation_of_ordinary_cohort(self):
        previous = json.loads((patch.ROOT / 'docs/data/animal_balance/20261026.json').read_text())
        ordinary_ids = {record['recordId'] for record in previous['records']}
        self.assertEqual(len(SPECIAL_ANIMAL_STATS), 28)
        self.assertEqual(set(self.animals), ordinary_ids | set(SPECIAL_ANIMAL_STATS))
        self.assertFalse(set(self.animals) & CORPSE_ANIMALS)
        self.assertEqual(set(previous['excludedRecords']) - CORPSE_ANIMALS, set(SPECIAL_ANIMAL_STATS))
        for rid, expected in SPECIAL_ANIMAL_STATS.items():
            profile = self.animals[rid]
            self.assertEqual(tuple(profile[key] for key in ('level', 'health', 'fatigue', 'naturalArmor', 'damage')),
                             expected, rid)
            self.assertEqual(profile['variant'], '', f'{rid}: special profile was multiplied as blighted')
            self.assertTrue(profile['englishName'], f'{rid}: missing reviewed English name')

    def test_special_quest_abilities_cargo_services_and_source_attributes_survive_build(self):
        paths = config_files(Path.home() / 'Library/Preferences/openmw/openmw.cfg')[0]
        sources = patch.read_sources(paths, animal_profiles=self.animals)
        # Inspect real attached scripts/ability records, rather than fixture names
        # that could accidentally omit the actual native quest behavior.
        wanted_scripts = {b'beastbearscript', b'swimmerscript', b'caenscript', b'colonywolf_hroldar',
                          b'spiritbearscript', b'rollie', b'whiteguarscript', b'netch_breeding',
                          b'eb_pestscript', b'packrat', b'da_forkscript', b'da_bullnetchscript'}
        scripts, regen = {}, None
        for path in paths:
            if path.name.lower() in {name.lower() for name in patch.ADDONS}:
                continue
            for record in records(path):
                fields = dict(record.fields)
                if record.kind == b'SCPT':
                    name = fields['SCHD'][:32].rstrip(b'\0').lower()
                    if name in wanted_scripts:
                        scripts[name] = record
                elif record.kind == b'SPEL' and fields.get('NAME', b'').rstrip(b'\0').lower() == b'bm_bearregen_unique':
                    regen = record
        self.assertEqual(set(scripts), wanted_scripts)
        script_text = {name: dict(record.fields)['SCTX'].decode('cp1251').lower() for name, record in scripts.items()}
        self.assertIn('gethealth > 800', script_text[b'beastbearscript'])
        self.assertIn('journal bm_beasts 50', script_text[b'beastbearscript'])
        self.assertGreater(self.animals['bm_bear_be_unique']['health'], 800)
        self.assertIn('aiescort player 0 -219541.625 217412.188', script_text[b'swimmerscript'])
        self.assertIn('caenlorndead + 1', script_text[b'caenscript'])
        self.assertIn('startcombat "tirvel balen"', script_text[b'colonywolf_hroldar'])
        self.assertIn('netch_giant_unique', script_text[b'da_forkscript'])
        self.assertIn('onpcequip', script_text[b'da_forkscript'])
        self.assertIn('journal "da_sheogorath" 60', script_text[b'da_forkscript'])
        self.assertIsNotNone(regen)
        self.assertEqual(struct.unpack('<3i', dict(regen.fields)['SPDT'])[0], 1, 'native regeneration remains an Ability')
        self.assertEqual([struct.unpack('<Hbb5i', value) for tag, value in regen.fields if tag == 'ENAM'],
                         [(75, -1, -1, 0, 0, 1, 5, 5)], 'preserve native Restore Health 5/s')
        expected_scripts = {
            'bm_bear_be_unique': 'beastbearscript', 'bm_bear_spr_unique': 'spiritbearscript',
            'bm_horker_swim_unique': 'swimmerscript', 'bm_wolf_hroldar': 'colonywolf_hroldar',
            'bm_wolf_caenlorn1': 'caenscript', 'bm_wolf_caenlorn2': 'caenscript', 'bm_wolf_caenlorn3': 'caenscript',
            'guar_rollie_unique': 'rollie', 'guar_white_unique': 'whiteguarscript',
            'netch_bull_ilgn': 'netch_breeding', 'netch_betty_ilgn': 'netch_breeding',
            'rat_telvanni_unique': 'eb_pestscript', 'rat_pack_rerlas': 'packrat',
        }
        for rid, script in expected_scripts.items():
            self.assertEqual(dict(sources[rid].fields)['SCRI'].rstrip(b'\0').decode('ascii').lower(), script)
        bear = sources['bm_bear_be_unique']
        self.assertIn('bm_bearregen_unique', [value.rstrip(b'\0').decode('ascii').lower()
                                            for tag, value in bear.fields if tag == 'NPCS'])
        for rid in ('guar_llovyn_unique', 'guar_rollie_unique', 'guar_pack_tarvyn_unique', 'guar_white_unique'):
            self.assertEqual(struct.unpack('<24i', dict(sources[rid].fields)['NPDT'])[2], 255, f'{rid}: native cargo Strength')
        self.assertGreater(sum(tag == 'NPCO' for tag, _ in sources['guar_pack_tarvyn_unique'].fields), 1)
        merchant = dict(sources['mudcrab_unique'].fields)
        self.assertEqual(struct.unpack('<24i', merchant['NPDT'])[23], 10000)
        self.assertNotEqual(struct.unpack_from('<I', merchant['AIDT'], 8)[0], 0)
        self.assertNotIn('SCRI', dict(sources['netch_giant_unique'].fields), 'Fork quest is externally scripted')

        # Full builder output, without writing installed addons. This catches
        # accidental script/ability/quest overrides and per-language composition.
        output = patch.build(patch.ROOT, paths)
        targets = {(b'CREA', rid) for rid in self.animals} \
            | {(b'CREA', rid) for rid in patch.read_daedra_balance(patch.ROOT)} \
            | {(b'GMST', rid) for rid in patch.COMBAT_GMSTS}
        def key(record):
            return (record.kind, record.rid) if record.kind in (b'CREA', b'GMST') else None
        with tempfile.TemporaryDirectory() as directory:
            for path, data in output.items():
                before = list(records(path))
                fixture_path = Path(directory) / path.name
                fixture_path.write_bytes(data)
                after = list(records(fixture_path))
                self.assertEqual([r.raw for r in before[1:] if key(r) not in targets],
                                 [r.raw for r in after[1:] if key(r) not in targets])
                generated = {r.rid: r for r in after[1:] if r.kind == b'CREA' and r.rid in SPECIAL_ANIMAL_STATS}
                self.assertEqual(set(generated), set(SPECIAL_ANIMAL_STATS))
                for rid, record in generated.items():
                    source = sources[rid]
                    for tag in ('SCRI', 'NPCS', 'NPCO', 'AIDT', 'AI_W', 'AI_E', 'AI_F', 'AI_T',
                                'MODL', 'CNAM', 'FLAG', 'XSCL', 'DODT', 'DNAM'):
                        if tag == 'XSCL' and 'scale' in self.animals[rid]:
                            self.assertAlmostEqual(struct.unpack('<f', dict(record.fields)['XSCL'])[0], self.animals[rid]['scale'])
                            continue
                        self.assertEqual([value for field, value in record.fields if field == tag],
                                         [value for field, value in source.fields if field == tag], f'{path.name} {rid} {tag}')
                    old_stats = struct.unpack('<24i', dict(source.fields)['NPDT'])
                    new_stats = struct.unpack('<24i', dict(record.fields)['NPDT'])
                    for index in set(range(24)) - {1, 10, 12, 17, 18, 19, 20, 21, 22}:
                        self.assertEqual(new_stats[index], old_stats[index], f'{path.name} {rid} NPDT{index}')
                    self.assertEqual((new_stats[1], new_stats[10], new_stats[12]), SPECIAL_ANIMAL_STATS[rid][:3])
                    self.assertEqual(new_stats[17:23], (SPECIAL_ANIMAL_STATS[rid][4],) * 6)


if __name__ == '__main__':
    unittest.main()
