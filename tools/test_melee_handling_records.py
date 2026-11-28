#!/usr/bin/env python3
"""Check exact scope, native floats, localization and native-builder composition.

All generated addons stay in temporary directories. Installed content and the
three production addons must remain byte-identical throughout these checks.
"""
import csv
import hashlib
import json
import math
from pathlib import Path
import shutil
import struct
import subprocess
import sys
import tempfile

import build_melee_handling as handling
import build_staff_records as staff
import build_daedra_equipment as daedra
from build_ingredient_harvest_patch import Record, header_count, one, records, sub
from build_property_catalog import config_files

ROOT = handling.ROOT
PROFILE_VALUES = {
    'dagger1H': (2.5, .5), 'tanto1H': (2.403846153846154, .5),
    'shortsword1H': (2.2115384615384617, .55), 'wakizashi1H': (2.3076923076923075, .55),
    'straightSword1H': (1.35, .6), 'broadsword1H': (1.2825, .6),
    'sabre1H': (1.4175, .6), 'katana1H': (1.485, .6),
    'club1H': (1.4625, .6), 'mace1H': (1.3, .6), 'axe1H': (1.25, .6),
    'claymore2H': (1.25, .75), 'daiKatana2H': (1.3333333333333333, .75),
    'axe2H': (1, .75), 'warhammer2H': (1, .75), 'staff2H': (1.75, .9),
    'spear2H': (1, .9), 'halberd2H': (.9411764705882354, .9),
    'longSpear2H': (.9411764705882354, 1),
}
LONG_SPEARS = {'ab_w_chitinlongspear', 'ab_w_daelongpear', 'ab_w_dwrvlongspear'}


def changed(record, tag, value, flags=None):
    return Record(record.kind, b''.join(sub(key, value if key == tag else old)
                  for key, old in record.fields), record.unknown,
                  record.flags if flags is None else flags)


def rejects(function, *args, **kwargs):
    try:
        function(*args, **kwargs)
    except (ValueError, AssertionError):
        return
    raise AssertionError('Invalid native handling input was accepted')


def scope_and_values(targets, definitions):
    audit = ROOT / 'docs/data/melee_speed_reach_audit_20261018/included_weapons.csv'
    with audit.open(encoding='utf-8-sig', newline='') as stream:
        rows = list(csv.DictReader(stream))
    ordinary = {row['id'] for row in rows if row['reference_speed']}
    bespoke = {row['id'] for row in rows if not row['reference_speed']}
    curses = {row['cursedId'] for row in definitions if row['kind'] == 'weapon'}
    assert len(ordinary) == 510 and len(bespoke) == 20 and len(curses) == 8
    assert len(targets) == 518 and set(targets) == ordinary | curses
    assert not (set(targets) & bespoke)
    assert {row['handlingProfile'] for row in targets.values()} == set(PROFILE_VALUES)
    for rid, target in targets.items():
        speed, reach = PROFILE_VALUES[target['handlingProfile']]
        assert math.isclose(target['nativeSpeed'], speed, abs_tol=1e-12), rid
        assert target['reach'] == reach, rid
    assert {rid for rid, row in targets.items() if row['handlingProfile'] == 'longSpear2H'} == LONG_SPEARS
    for row in definitions:
        if row['kind'] == 'weapon':
            assert targets[row['sourceId']] == targets[row['cursedId']], row['cursedId']


def assert_preserved(before, after, target, new_name=None):
    expected = bytearray(one(before.fields, 'WPDT', 32))
    struct.pack_into('<ff', expected, 12, target['nativeSpeed'], target['reach'])
    assert one(after.fields, 'WPDT', 32) == bytes(expected), before.rid
    assert after.unknown == before.unknown and after.flags == before.flags, before.rid
    original_fields = [(tag, new_name if tag == 'FNAM' and new_name is not None else value)
                       for tag, value in before.fields if tag != 'WPDT']
    assert [(tag, value) for tag, value in after.fields if tag != 'WPDT'] == original_fields, before.rid


def check_patch(path, sources, targets, english, names):
    initial = list(records(path))
    old = {row.rid: row for row in initial[1:] if row.kind == b'WEAP' and row.rid in targets}
    result = handling.patch(path, sources, targets, english, names)
    path.write_bytes(result)
    actual = list(records(path))
    new = {row.rid: row for row in actual[1:] if row.kind == b'WEAP' and row.rid in targets}
    assert len(new) == len(targets) and set(new) == set(targets)
    assert len(actual) == len(initial) + len(targets) - len(old)
    assert struct.unpack_from('<I', one(actual[0].fields, 'HEDR', 300), 296)[0] == len(actual) - 1
    assert [(tag, value) for tag, value in initial[0].fields if tag != 'HEDR'] == [
        (tag, value) for tag, value in actual[0].fields if tag != 'HEDR'
    ], 'master/header fields changed'
    a, b = bytearray(one(initial[0].fields, 'HEDR')), bytearray(one(actual[0].fields, 'HEDR'))
    a[296:300] = b'\0' * 4;b[296:300] = b'\0' * 4
    assert a == b and initial[0].unknown == actual[0].unknown and initial[0].flags == actual[0].flags
    def token(row):
        return ('managed', row.rid) if row.kind == b'WEAP' and row.rid in targets else row.raw
    expected = [token(row) for row in initial[1:]]
    expected.extend(('managed', rid) for rid in sorted(targets) if rid not in old)
    assert [token(row) for row in actual[1:]] == expected, 'unrelated bytes or stream positions changed'
    for rid in targets:
        before = old.get(rid, sources.get(rid))
        name = handling.english_name(before, names) if english and rid not in old else None
        assert_preserved(before, new[rid], targets[rid], name)
    assert handling.patch(path, sources, targets, english, names) == result, 'handling rebuild is not idempotent'
    return result, new


def source_and_rejection_fixtures(directory, header, source):
    rid = source.rid
    target = {rid: {'nativeSpeed': 1.4175, 'reach': .9}}
    name = one(source.fields, 'FNAM')
    local = changed(source, 'FNAM', b'Existing authored localized name\0', flags=0x400)
    local = Record(local.kind, local.payload + sub('SCRI', b'preserve_quest_script\0'), 7, local.flags)
    other = changed(source, 'NAME', b'foreign_same_enchantment\0')
    marker = Record(b'GMST', sub('NAME', b'preserve_marker\0') + sub('FLTV', struct.pack('<f', 31)))
    path = directory / 'existing-override.omwaddon'
    stream = [marker, local, other]
    path.write_bytes(header_count(header, len(stream)).raw + b''.join(row.raw for row in stream))
    check_patch(path, {rid: source}, target, True, {rid: 'Must not replace existing name'})
    assert one(next(row for row in records(path) if row.kind == b'WEAP' and row.rid == rid).fields, 'FNAM') == b'Existing authored localized name\0'
    path.write_bytes(header_count(header, 2).raw + source.raw + source.raw)
    rejects(handling.patch, path, {rid: source}, target)
    path.write_bytes(header_count(header, 1).raw + marker.raw)
    rejects(handling.patch, path, {}, target)
    rejects(handling.patch, path, {rid: source}, target, True, {})
    check_patch(path, {rid: source}, target, True, {rid: 'Reviewed English Weapon'})
    assert one(next(row for row in records(path) if row.kind == b'WEAP').fields, 'FNAM') == b'Reviewed English Weapon\0'
    ascii_source = changed(source, 'FNAM', b'Original External English\0')
    path.write_bytes(header_count(header, 1).raw + marker.raw)
    check_patch(path, {rid: ascii_source}, target, True, {rid: 'Should not rename external source'})
    assert one(next(row for row in records(path) if row.kind == b'WEAP').fields, 'FNAM') == b'Original External English\0'
    for field, value in (('nativeSpeed', 0), ('reach', -1), ('nativeSpeed', float('nan')),
                         ('reach', float('inf')), ('nativeSpeed', 1e100)):
        rejects(handling.handled_record, source, {**target[rid], field: value})
    wpdt = bytearray(one(source.fields, 'WPDT'))
    struct.pack_into('<H', wpdt, 8, 9)
    rejects(handling.handled_record, changed(source, 'WPDT', bytes(wpdt)), target[rid])
    rejects(handling.handled_record, changed(source, 'WPDT', b'bad'), target[rid])
    rejects(handling.handled_record, Record(source.kind, source.payload, flags=0x20), target[rid])
    # Explicit native content order, source immutability and deletion handling.
    first, last = directory / 'source-first.esm', directory / 'source-last.esp'
    first.write_bytes(header_count(header, 1).raw + source.raw)
    last_source = changed(source, 'FNAM', b'Winning source name\0')
    last.write_bytes(header_count(header, 1).raw + last_source.raw)
    first.chmod(0o444);last.chmod(0o444)
    try:
        before = (first.read_bytes(), last.read_bytes())
        assert handling.read_sources([first, last], target)[rid].raw == last_source.raw
        assert handling.read_sources([last, first], target)[rid].raw == source.raw
        assert (first.read_bytes(), last.read_bytes()) == before
    finally:
        first.chmod(0o644);last.chmod(0o644)
    deleted = Record(source.kind, sub('NAME', rid.encode() + b'\0') + sub('DELE', b'\0' * 4))
    last.write_bytes(header_count(header, 1).raw + deleted.raw)
    assert not handling.read_sources([first, last], target)
    last.write_bytes(header_count(header, 2).raw + source.raw + source.raw)
    rejects(handling.read_sources, [last], target)
    bad_names = directory / 'invalid-names.json'
    for content in ([], {rid: ''}, {rid: 'Bad\0name'}, {rid.upper(): 'Wrong ID'}, {rid: 'Не English'}):
        bad_names.write_text(json.dumps(content))
        rejects(handling.read_english_names, bad_names)
    assert one(source.fields, 'FNAM') == name


def cli_root_source_check_fixture(directory, paths, config):
    project = directory / 'separate-root'
    for relative in ('scripts/Requiem/balance_config.lua', 'scripts/Requiem/melee_handling_rules.lua',
                     'scripts/Requiem/equipment_weapon_handling.lua', handling.NAMES_FILE,
                     *handling.ADDONS):
        destination = project / relative
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / relative, destination)
    command = [sys.executable, str(ROOT / 'tools/build_melee_handling.py'), '--root', str(project),
               '--english-names', handling.NAMES_FILE]
    # Deliberately stale even after production has been built: the check tests
    # refusal semantics, rather than relying on the checkout's current state.
    stale_path = project / handling.ADDONS[0]
    rows = list(records(stale_path))
    for index, row in enumerate(rows):
        if row.kind == b'WEAP' and row.rid == 'katana_goldbrand_unique':
            data = bytearray(one(row.fields, 'WPDT'));struct.pack_into('<f', data, 12, .123)
            rows[index] = changed(row, 'WPDT', bytes(data))
            break
    else:
        raise AssertionError('Expected an existing reviewed Goldbrand override')
    stale_path.write_bytes(b''.join(row.raw for row in rows))
    original = {project / name: (project / name).read_bytes() for name in handling.ADDONS}
    stale = subprocess.run(command + ['--config', str(config), '--check'], capture_output=True, text=True)
    assert stale.returncode != 0 and 'Stale melee handling records' in stale.stderr
    assert all(path.read_bytes() == data for path, data in original.items()), '--check wrote a stale addon'
    sources = [argument for path in paths for argument in ('--source', str(path))]
    subprocess.run(command + sources, check=True, capture_output=True, text=True)
    built = {project / name: (project / name).read_bytes() for name in handling.ADDONS}
    subprocess.run(command + ['--config', str(config), '--check'], check=True, capture_output=True, text=True)
    assert all(path.read_bytes() == data for path, data in built.items()), '--check modified fresh addons'


def complete_new_english_coverage_fixture(directory, header, sources, targets, names):
    # Recheck clean insertion even when production is already fully built.
    # Otherwise an accidentally removed translation could hide behind an old
    # correctly localized override during an incremental --check.
    assert len(names) == 235 and set(names) <= set(targets)
    path = directory / 'new-official-english.omwaddon'
    path.write_bytes(header_count(header, 0).raw)
    subset = {rid: targets[rid] for rid in names}
    _, translated = check_patch(path, sources, subset, True, names)
    for rid, row in translated.items():
        assert one(row.fields, 'FNAM') == names[rid].encode('ascii') + b'\0', rid
    audit = ROOT / 'docs/data/melee_speed_reach_audit_20261018/included_weapons.csv'
    with audit.open(encoding='utf-8-sig', newline='') as stream:
        external = {row['id'] for row in csv.DictReader(stream)
                    if row['origin_mod'] in ('Tamriel_Data.esm', 'OAAB_Data.esm')}
    assert len(external) == 55
    path = directory / 'new-external-english.omwaddon'
    path.write_bytes(header_count(header, 0).raw)
    subset = {rid: targets[rid] for rid in external}
    _, english = check_patch(path, sources, subset, True,
                             {rid: 'Must preserve external English' for rid in external})
    for rid, row in english.items():
        assert one(row.fields, 'FNAM') == one(sources[rid].fields, 'FNAM'), rid


def main():
    targets = handling.read_targets(ROOT)
    definitions = daedra.read_definitions(ROOT)
    scope_and_values(targets, definitions)
    config = Path.home() / 'Library/Preferences/openmw/openmw.cfg'
    paths = config_files(config)[0]
    before = {path: hashlib.sha256(path.read_bytes()).hexdigest() for path in paths}
    before.update({ROOT / name: hashlib.sha256((ROOT / name).read_bytes()).hexdigest() for name in handling.ADDONS})
    sources = handling.read_sources(paths, targets)
    assert set(sources) == set(targets)
    names = handling.read_english_names(ROOT / handling.NAMES_FILE)
    staff_assignments, visuals, elemental, standard = staff.read_config(ROOT)
    staff_sources = staff.read_source(staff.SOURCE, staff_assignments, visuals, elemental, standard)
    daedra_sources = daedra.read_sources(paths, definitions)
    with tempfile.TemporaryDirectory(prefix='requiem-melee-records-test-') as directory:
        directory = Path(directory)
        for name in handling.ADDONS:
            path = directory / name
            path.write_bytes((ROOT / name).read_bytes())
            result, managed = check_patch(path, sources, targets, name == 'Requiem_EN.omwaddon', names)
            # Existing staff/Bound ENAM+visual builder may run after handling.
            assert staff.build(path, staff_sources, staff_assignments,
                               name == 'Requiem_EN.omwaddon', visuals) == result, name + ': staff/Bound builder undid handling'
            # Daedra clones now copy the normalized ordinary source already in
            # this addon. Neither the eight copies nor their originals drift.
            assert daedra.patch(path, daedra_sources, definitions,
                                name == 'Requiem_EN.omwaddon') == result, name + ': Daedra cloning undid handling'
            for original, bound in (('daedric dagger', 'bound_dagger'), ('daedric longsword', 'bound_longsword'),
                                    ('daedric mace', 'bound_mace'), ('daedric battle axe', 'bound_battle_axe'),
                                    ('daedric spear', 'bound_spear')):
                assert one(managed[original].fields, 'WPDT')[12:20] == one(managed[bound].fields, 'WPDT')[12:20]
        header = next(records(ROOT / handling.ADDONS[0]))
        source_and_rejection_fixtures(directory, header, sources['steel longsword'])
        complete_new_english_coverage_fixture(directory, header, sources, targets, names)
        cli_root_source_check_fixture(directory, paths, config)
    assert all(hashlib.sha256(path.read_bytes()).hexdigest() == digest for path, digest in before.items()), 'Production addon or installed source modified'
    print('PASS: 518 exact native melee identities/19 shared profiles; 510 reviewed +8 cursed; '
          'source winners, narrow WPDT8bytes, header/master/order/all-other-byte preservation, '
          'RU/EN235 explicit names/55 source English/existing names, float bounds/deletions/duplicates, '
          'native Bound templates, staff/Bound and Daedra builder composition, idempotence; '
          'separate --root/relative names/repeated --source/config/strict read-only --check; '
          'all installed sources and production addons read-only')


if __name__ == '__main__':
    main()
