#!/usr/bin/env python3
"""Exact twenty-five shield ARMO links, including two reviewed museum aliases."""
import hashlib
import json
from pathlib import Path
import struct
import tempfile

from build_ingredient_harvest_patch import Record, header_count, one, records, sub
from build_staff_records import (ADDONS, EN_NAMES, ROOT, SOURCE, build,
                                build_shield_overrides, read_apparel_config,
                                read_shield_config, read_shield_source,
                                validate_shield_aliases)


# Independent reviewed source identities; they are not inferred from config.
SHIELDS = {
    'blessed_shield': ("veloth's benison_en", 'requiem_shield_blessed_en', 'Blessed Shield'),
    'blessed_tower_shield': ("veloth's benison_en", 'requiem_shield_blessed_tower_en', 'Blessed Tower Shield'),
    'feather_shield': ('feather_en', 'requiem_shield_feather_en', 'Feather Shield'),
    'holy_shield': ("veloth's benison_en", 'requiem_shield_holy_en', 'Holy Shield'),
    'holy_tower_shield': ("veloth's benison_en", 'requiem_shield_holy_tower_en', 'Holy Tower Shield'),
    'velothis_shield': ("veloth's benison_en", 'requiem_shield_velothi_en', "Velothi's Shield"),
    'veloths_tower_shield': ("veloth's benison_en", 'requiem_shield_veloth_tower_en', "Veloth's Tower Shield"),
    'velothian shield': ("veloth's benison_en", 'requiem_shield_velothian_en', 'Velothian Shield'),
    'veloths_shield': ("veloth's benison_en", 'requiem_shield_veloth_en', "Veloth's Shield"),
    'succour of indoril': ("veloth's benison_en", 'requiem_shield_indoril_en', 'Succour of Indoril'),
    'shield_of_light': ('light_en', 'requiem_shield_light_en', 'Shield of Light'),
    'shield of wounds': ('wound_enu', 'requiem_shield_wounds_en', 'Shield of Wounds'),
    'spirit of indoril': ('summon ancestral ghost_en', 'requiem_shield_spirit_en', 'Spirit of Indoril'),
    "saint's shield": ("saint's shield_en", 'requiem_shield_saint_en', "Saint's Shield"),
    "azura's servant": ("azura's servant_en", 'requiem_shield_azura_en', "Azura's Servant"),
    'shadow_shield': ('shadow_shield_en', 'requiem_shield_shadow_en', 'Shadow Shield'),
    'shield of the undaunted': ('stamina_en', 'requiem_shield_undaunted_en', 'Shield of the Undaunted'),
    'blood_feast_shield': ('blood feast_en', 'requiem_shield_bloodfeast_en', 'Blood Feast Shield'),
    'spell_breaker_unique': ('spell breaker', 'requiem_shield_spellbreaker_en', 'Spell Breaker'),
    'towershield_eleidon_unique': ("eleidon's grace", 'requiem_shield_eleidon_en', "Eleidon's Ward"),
    'darksun_shield_unique': ('darksun_en', 'requiem_shield_darksun_en', 'Darksun Shield'),
    'indoril_almalexia_shield': ('her shield_en', 'requiem_shield_hand_en', "Her Hand's Shield"),
    'goblin_shield_durgok_uni': ("durgok's shield", 'requiem_shield_goblin_en', 'Goblin Shield'),
}
ORIGINAL_SHIELDS = dict(SHIELDS)
MUSEUM_SHIELDS = {
    'towershield_eleidon_unique_x': ("eleidon's grace", 'requiem_shield_eleidon_en', "Eleidon's Ward"),
    'spell_breaker_unique_x': ('spell breaker', 'requiem_shield_spellbreaker_en', 'Spell Breaker'),
}
SHIELDS.update(MUSEUM_SHIELDS)
SOURCE_MASTERS = {rid: 'Morrowind.esm' for rid in SHIELDS}
SOURCE_MASTERS.update({"saint's shield": 'Bloodmoon.esm',
                      'towershield_eleidon_unique': 'Tribunal.esm',
                      'indoril_almalexia_shield': 'Tribunal.esm',
                      'goblin_shield_durgok_uni': 'Tribunal.esm',
                      'towershield_eleidon_unique_x': 'Tribunal.esm',
                      'spell_breaker_unique_x': 'Tribunal.esm'})
WINNING_MASTERS = {**SOURCE_MASTERS, 'blessed_shield': 'Bloodmoon.esm'}
ORIGINAL_COST_CHARGE = {
    "veloth's benison_en": (3, 15), 'feather_en': (10, 50),
    'light_en': (5, 25), 'wound_enu': (2, 10),
    'summon ancestral ghost_en': (21, 105), "saint's shield_en": (16, 80),
    "azura's servant_en": (52, 260), 'shadow_shield_en': (25, 125),
    'stamina_en': (1, 5), 'blood feast_en': (50, 250),
    'spell breaker': (360, 1800), "eleidon's grace": (19, 95),
    'darksun_en': (0, 0), 'her shield_en': (0, 0), "durgok's shield": (0, 0),
}
ORIGINAL_CONSTANTS = {'darksun_en', 'her shield_en', "durgok's shield"}
ENCHANTMENT_MASTERS = {original: 'Morrowind.esm' for original, _, _ in SHIELDS.values()}
ENCHANTMENT_MASTERS.update({'her shield_en': 'Tribunal.esm', "durgok's shield": 'Tribunal.esm'})


def script_id(record):
    return one(record.fields, 'SCHD')[:32].rstrip(b'\0').decode('ascii').lower()


def edited(record, fields=None, flags=None, kind=None):
    return Record(kind or record.kind,
                  b''.join(sub(tag, value) for tag, value in (record.fields if fields is None else fields)),
                  record.unknown, record.flags if flags is None else flags)


def changed_field(record, tag, value):
    return edited(record, [(key, value if key == tag else old) for key, old in record.fields])


def denied(callback):
    try:
        callback()
    except (ValueError, struct.error):
        return
    raise AssertionError('Expected native shield source/assignment rejection')


def assert_only_link(before, after, replacement, english_new=False):
    assert after.kind == before.kind == b'ARMO'
    assert after.rid == before.rid
    assert (after.flags, after.unknown) == (before.flags, before.unknown)
    expected = []
    found = False
    for tag, value in before.fields:
        if tag == 'ENAM':
            value = replacement.encode('ascii') + b'\0'
            found = True
        elif tag == 'FNAM' and english_new:
            value = SHIELDS[before.rid][2].encode('ascii') + b'\0'
        expected.append((tag, value))
    if not found:
        expected.append(('ENAM', replacement.encode('ascii') + b'\0'))
    assert after.fields == expected, before.rid
    assert one(after.fields, 'AODT', 24) == one(before.fields, 'AODT', 24)


def main():
    masters = [SOURCE.with_name(name) for name in ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm')]
    if not all(path.exists() for path in masters):
        raise SystemExit('Official read-only masters required for shield source authentication')
    before_masters = {p: hashlib.sha256(p.read_bytes()).digest() for p in masters}
    before_addons = {ROOT / name: hashlib.sha256((ROOT / name).read_bytes()).digest() for name in ADDONS}
    profiles = read_shield_config()
    assert set(profiles) == set(SHIELDS)
    assert len(profiles) == 25 and len(ORIGINAL_SHIELDS) == 23
    assert len({profiles[rid]['replacement'] for rid in ORIGINAL_SHIELDS}) == 23
    assert len({profile['replacement'] for profile in profiles.values()}) == 23
    # The armor family cannot leak into the previous exact CLOT enrollment.
    assert not set(profiles).intersection(read_apparel_config())
    for rid, (original, replacement, english) in SHIELDS.items():
        assert profiles[rid] == {'type': 8, 'enchantment': original, 'replacement': replacement,
                                 **({'sourceFile': SOURCE_MASTERS[rid]}
                                    if SOURCE_MASTERS[rid] != 'Morrowind.esm'
                                    or 'sourceFile' in profiles[rid] else {})}
        assert EN_NAMES[rid] == english
        assert len(replacement.encode('ascii')) <= 31
    source = read_shield_source(SOURCE, profiles)
    # Independent master load order proves DLC overrides are authenticated from
    # their actual winning source, including original physical/script fields.
    winning = {}
    for path in masters:
        for row in records(path):
            if row.kind == b'ARMO' and row.rid in SHIELDS:
                winning[row.rid] = (path.name, row)
    for rid, row in source.items():
        assert winning[rid][0] == WINNING_MASTERS[rid]
        assert row.raw == winning[rid][1].raw
    source_bytes = {rid: row.raw for rid, row in source.items()}
    assert source['darksun_shield_unique'].flags == source['goblin_shield_durgok_uni'].flags == 1024
    assert source['indoril_almalexia_shield'].flags == 0
    assert one(source['darksun_shield_unique'].fields, 'SCRI') == b'darksunScript\0'
    assert not any(tag == 'SCRI' for tag, _ in source['goblin_shield_durgok_uni'].fields)
    museum_scripts = {'towershield_eleidon_unique_x': 'MuseumEleidonsward',
                      'spell_breaker_unique_x': 'MuseumSpellBreaker'}
    for rid, script in museum_scripts.items():
        assert source[rid].flags == 1024
        assert one(source[rid].fields, 'SCRI') == script.encode('ascii') + b'\0'
    assignments = {rid: replacement for rid, (_, replacement, _) in SHIELDS.items()}
    validate_shield_aliases(assignments)
    for museum in MUSEUM_SHIELDS:
        assert assignments[museum] == assignments[museum[:-2]]
        denied(lambda: validate_shield_aliases({**assignments, 'holy_shield': assignments[museum]}))
        denied(lambda: validate_shield_aliases({'holy_shield': assignments[museum]}))
    denied(lambda: validate_shield_aliases({'holy_shield': 'requiem_shield_wrong_en',
                                          'feather_shield': 'requiem_shield_wrong_en'}))
    denied(lambda: validate_shield_aliases({'spell_breaker_unique': 'requiem_shield_wrong_en',
                                          'spell_breaker_unique_x': 'requiem_shield_wrong_en'}))
    original_enchants = {original for original, _, _ in SHIELDS.values()}
    shared = [row for path in masters for row in records(path)
              if row.kind == b'ENCH' and row.rid in original_enchants
              and ENCHANTMENT_MASTERS[row.rid] == path.name]
    assert {row.rid for row in shared} == original_enchants
    for row in shared:
        original_type, cost, charge, flags = struct.unpack('<4i', one(row.fields, 'ENDT', 16))
        assert original_type == (3 if row.rid in ORIGINAL_CONSTANTS else 2)
        assert (cost, charge) == ORIGINAL_COST_CHARGE[row.rid]
        if row.rid == 'darksun_en':
            assert flags == 65534
        if row.rid in ('spell breaker', "eleidon's grace"):
            assert [struct.unpack('<HbbIIIII', value) for tag, value in row.fields if tag == 'ENAM'] == (
                [(46, -1, -1, 2, 30, 30, 1, 1), (68, -1, -1, 0, 0, 30, 10, 20)]
                if row.rid == 'spell breaker' else [(75, -1, -1, 0, 0, 1, 50, 100)])
    darksun_script = next(row for row in records(SOURCE)
                          if row.kind == b'SCPT' and script_id(row) == 'darksunscript')
    script_source = one(darksun_script.fields, 'SCTX').decode('cp1251')
    assert 'PCVampire == 1' in script_source and 'set damage to -5' in script_source
    assert 'damage * GetSecondsPassed' in script_source and 'Player->ModCurrentHealth, Damage' in script_source
    assert 'MessageBox' in script_source and 'Порождение Тьмы!' in script_source
    museum_script_records = [row for row in records(SOURCE.with_name('Tribunal.esm'))
                             if row.kind == b'SCPT' and script_id(row) in
                             {name.lower() for name in museum_scripts.values()}]
    assert len(museum_script_records) == 2
    for row in museum_script_records:
        rid = next(rid for rid, name in museum_scripts.items() if name.lower() == script_id(row))
        script_text = one(row.fields, 'SCTX').decode('cp1251').lower()
        assert rid in script_text and rid[:-2] in script_text and 'onactivate' in script_text
    specimen = source['holy_shield']
    foreign = list(shared) + museum_script_records + [darksun_script,
        changed_field(specimen, 'NAME', b'foreign_shield_same_enchantment\0'),
        Record(b'CLOT', sub('NAME', b'holy_shield\0') + sub('CTDT', bytes(12)) + sub('ENAM', b"veloth's benison_en\0")),
        Record(b'WEAP', sub('NAME', b'holy_shield\0') + sub('WPDT', bytes(32)) + sub('ENAM', b"veloth's benison_en\0")),
        Record(b'BOOK', sub('NAME', b'untouched_shield_lore\0') + sub('TEXT', b'original artifact promises\0')),
    ]
    foreign_bytes = [row.raw for row in foreign]
    for mode in ('missing', 'native', 'cleared', 'private', 'requiem-fields'):
        current = []
        for rid, row in source.items():
            if mode == 'native':
                current.append(row)
            elif mode == 'cleared':
                current.append(edited(row, [(tag, value) for tag, value in row.fields if tag != 'ENAM']))
            elif mode == 'private':
                current.append(changed_field(row, 'ENAM', assignments[rid].encode() + b'\0'))
            elif mode == 'requiem-fields':
                data = one(row.fields, 'AODT', 24)
                # Preserve earlier weight/price/AR overrides and native script.
                modified = changed_field(row, 'AODT', data[:4] + struct.pack('<fiiii', 17.5, 9876, 543, 210, 123))
                current.append(edited(modified, modified.fields + [('SCRI', b'requiem_test_script\0')], flags=0x400))
        initial = foreign[:2] + current + foreign[2:]
        for english in (False, True):
            result = build_shield_overrides(initial, source, english, assignments)
            assert len(result) == len(initial) + (len(source) if mode == 'missing' else 0)
            assert [r.raw for r in result if not (r.kind == b'ARMO' and r.rid in source)] == foreign_bytes
            assert next(row.raw for row in result if row.kind == b'SCPT'
                        and script_id(row) == 'darksunscript') == darksun_script.raw
            for row in result:
                if row.kind == b'ARMO' and row.rid in source:
                    previous = source[row.rid] if mode == 'missing' else next(r for r in current if r.rid == row.rid)
                    assert_only_link(previous, row, assignments[row.rid], english_new=english and mode == 'missing')
            assert [r.raw for r in build_shield_overrides(result, source, english, assignments)] == [r.raw for r in result]
    assert {rid: row.raw for rid, row in source.items()} == source_bytes

    rid = 'holy_shield'
    one_source = {rid: source[rid]}
    one_assignment = {rid: assignments[rid]}
    denied(lambda: build_shield_overrides([], one_source))
    denied(lambda: build_shield_overrides([], {}, assignments=one_assignment))
    denied(lambda: build_shield_overrides([], one_source, assignments={rid: ''}))
    denied(lambda: build_shield_overrides([source[rid], source[rid]], one_source, assignments=one_assignment))
    denied(lambda: build_shield_overrides([], {rid: edited(source[rid], kind=b'CLOT')}, assignments=one_assignment))
    duplicate = edited(source[rid], source[rid].fields + [('ENAM', b'wrong_en\0')])
    denied(lambda: build_shield_overrides([duplicate], one_source, assignments=one_assignment))
    for deleted in (edited(source[rid], flags=0x20), edited(source[rid], source[rid].fields + [('DELE', bytes(4))])):
        denied(lambda: build_shield_overrides([deleted], one_source, assignments=one_assignment))
        denied(lambda: build_shield_overrides([], {rid: deleted}, assignments=one_assignment))
    for armor_type in (0, 1, 2, 3, 4, 5, 6, 7, 9, 10):
        wrong = changed_field(source[rid], 'AODT', struct.pack('<i', armor_type) + one(source[rid].fields, 'AODT', 24)[4:])
        denied(lambda: build_shield_overrides([wrong], one_source, assignments=one_assignment))
        denied(lambda: build_shield_overrides([], {rid: wrong}, assignments=one_assignment))
    denied(lambda: read_shield_source(SOURCE, {rid: {**profiles[rid], 'enchantment': 'wrong_en'}}))
    denied(lambda: read_shield_source(SOURCE, {rid: {**profiles[rid], 'type': 9}}))
    denied(lambda: read_shield_source(SOURCE, {rid: {**profiles[rid], 'sourceFile': 'Foreign.esm'}}))
    for museum in MUSEUM_SHIELDS:
        denied(lambda: read_shield_source(SOURCE, {museum: {**profiles[museum], 'sourceFile': 'Morrowind.esm'}}))
        denied(lambda: read_shield_source(SOURCE, {museum: {**profiles[museum], 'enchantment': 'wrong_en'}}))

    with tempfile.TemporaryDirectory(prefix='requiem-shield-native-') as directory:
        temp = Path(directory)
        config_path = temp / 'scripts/Requiem/balance_config.lua'
        config_path.parent.mkdir(parents=True)
        for mutation in ('p[1].enchantmentId="requiem_shield_eleidon_en"',
                         'p[#p].enchantmentId="native_ench"',
                         'p[#p].enchantmentId=p[1].enchantmentId'):
            config_path.write_text('local c=dofile(%s)\nlocal p=c.enchantingMvp.shieldPassives.profiles\n%s\nreturn c\n'
                                   % (json.dumps(str(ROOT / 'scripts/Requiem/balance_config.lua')), mutation))
            denied(lambda: read_shield_config(temp))
        header = Record(b'TES3', sub('HEDR', bytes(300)))
        synthetic = temp / 'Morrowind.esm'
        for bad_rows in ([], [duplicate], [source[rid], source[rid]],
                         [changed_field(source[rid], 'ENAM', b'wrong_en\0')],
                         [edited(source[rid], kind=b'CLOT')]):
            synthetic.write_bytes(header_count(header, len(bad_rows)).raw + b''.join(r.raw for r in bad_rows))
            denied(lambda: read_shield_source(synthetic, {rid: {k: v for k, v in profiles[rid].items() if k != 'sourceFile'}}))
        # Generate every real own addon in memory. Compare all unrelated record
        # bytes and positions; never write addons or third-party source masters.
        for name in ADDONS:
            path = ROOT / name
            initial = list(records(path))
            old = {r.rid: r for r in initial if r.kind == b'ARMO' and r.rid in SHIELDS}
            english = name == 'Requiem_EN.omwaddon'
            data = build(path, {}, {}, english, shields=source, shield_assignments=assignments)
            copy = temp / name
            copy.write_bytes(data)
            result = list(records(copy))
            assert one(result[0].fields, 'HEDR', 300)[:296] == one(initial[0].fields, 'HEDR', 300)[:296]
            assert struct.unpack_from('<I', one(result[0].fields, 'HEDR', 300), 296)[0] == len(result) - 1
            unaffected = lambda rows: [r.raw for r in rows[1:] if not (r.kind == b'ARMO' and r.rid in SHIELDS)]
            assert unaffected(result) == unaffected(initial)
            initial_scripts = [row.raw for row in initial if row.kind == b'SCPT'
                               and script_id(row) == 'darksunscript']
            assert [row.raw for row in result if row.kind == b'SCPT'
                    and script_id(row) == 'darksunscript'] == initial_scripts
            targets = [r for r in result if r.kind == b'ARMO' and r.rid in SHIELDS]
            assert len(targets) == len(SHIELDS)
            for row in targets:
                assert_only_link(old.get(row.rid, source[row.rid]), row, assignments[row.rid],
                                 english_new=english and row.rid not in old)
            assert build(copy, {}, {}, english, shields=source, shield_assignments=assignments) == data
    assert {p: hashlib.sha256(p.read_bytes()).digest() for p in masters} == before_masters
    assert {p: hashlib.sha256(p.read_bytes()).digest() for p in before_addons} == before_addons
    print('PASS: twenty-five exact official Shield8 ARMO/twenty-three private links with winning DLC master evidence, all3 own addon generations, '
          'unchanged CLOT enrollment/shared ENCH/foreign users/physical fields/flags/scripts, '
          'two exact museum aliases/scripts/raw1024 flags, borrowed/poisoned aliases denied, '
          'preserved Darksun vampire5HP/s script bytecode/source/message and raw1024 flags, '
          'explicit EN and preserved RU names, header counts/source/type/deletion/duplicate guards '
          'and idempotence; source masters and own addons remain read-only')


if __name__ == '__main__':
    main()
