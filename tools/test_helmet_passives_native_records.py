#!/usr/bin/env python3
"""Authenticate first ten helmet designs without changing any installed file."""
import hashlib
import json
from pathlib import Path
import struct
import tempfile

from build_ingredient_harvest_patch import Record, header_count, one, records, sub
from build_staff_records import (ADDONS, EN_NAMES, ROOT, SOURCE, build,
                                build_helmet_overrides, read_helmet_config, read_helmet_names,
                                read_helmet_source, read_boot_config, read_boot_source,
                                read_gauntlet_config, read_gauntlet_source,
                                read_greaves_config, read_greaves_source,
                                read_shield_config, read_shield_source,
                                read_unenchanted_armor_config, read_unenchanted_armor_source)
from test_boot_passives_native_records import changed_field, denied, edited


SPECS = {
    'helm of holy fire': ('fire shield_en', 'requiem_helm_holy_fire_en', 'Helm of Holy Fire'),
    'helm of wounding': ('wound_enu', 'requiem_helm_marksman_en', "Marksman's Helm"),
    'storm helm': ('lightning shield_en', 'requiem_helm_storm_en', 'Storm Helm'),
    'merisan helm': ('rest of st. merris_en', 'requiem_helm_merisan_en', 'Merisan Helm'),
    'velothian_helm': ("veloth's benison_en", 'requiem_helm_velothian_en', 'Velothian Helm'),
    'icecap_unique': ('icecap_en', 'requiem_helm_icecap_en', 'Icecap'),
    'imperial_helm_frald_uniq': ('fralds_helm_uniq', 'requiem_helm_frald_en', 'Helm of Graff the White'),
    'cephalopod_helm_htnk': ('cephalopod_htnk_en', 'requiem_helm_gotren_en', "Gothren's Cephalopod Helm"),
    'daedric_helm_clavicusvile': ('masque of clavicus', 'requiem_helm_clavicus_en', 'Masque of Clavicus Vile'),
    'bloodworm_helm_unique': ('grip of death', 'requiem_helm_bloodworm_en', 'Bloodworm Helm'),
    'bloodworm_helm_unique_x': ('grip of death', 'requiem_helm_bloodworm_en', 'Bloodworm Helm'),
}
ORIGINAL = 'bloodworm_helm_unique'
MUSEUM = 'bloodworm_helm_unique_x'
RENAMED = 'helm of wounding'
NAMES = {RENAMED: {'ru': 'Шлем стрелка', 'en': "Marksman's Helm"}}
EXPECTED = {rid: {'type': 0, 'enchantment': original, 'replacement': replacement,
                  'sourceFile': 'Tribunal.esm' if rid == MUSEUM else 'Morrowind.esm'}
            for rid, (original, replacement, _) in SPECS.items()}
SOURCE_ENDT = {
    'fire shield_en': (2, 2, 10, 1), 'wound_enu': (2, 2, 10, 1),
    'lightning shield_en': (2, 2, 10, 1), 'rest of st. merris_en': (2, 6, 30, 1),
    "veloth's benison_en": (2, 3, 15, 1), 'icecap_en': (3, 0, 0, 65534),
    'fralds_helm_uniq': (3, 0, 0, 65534), 'cephalopod_htnk_en': (2, 180, 900, 1),
    'masque of clavicus': (3, 0, 0, 65534), 'grip of death': (2, 31, 155, 1),
}
SOURCE_EFFECTS = {
    'fire shield_en': [(4, -1, -1, 0, 0, 5, 3, 3)],
    'wound_enu': [(18, -1, -1, 2, 0, 1, 1, 10)],
    'lightning shield_en': [(5, -1, -1, 0, 0, 5, 3, 3)],
    'rest of st. merris_en': [(77, -1, -1, 0, 0, 20, 1, 10)],
    "veloth's benison_en": [(75, -1, -1, 0, 0, 1, 10, 10)],
    'icecap_en': [(91, -1, -1, 0, 0, 0, 30, 30)],
    'fralds_helm_uniq': [(68, -1, -1, 0, 0, 1, 10, 10)],
    'cephalopod_htnk_en': [(128, -1, -1, 0, 0, 120, 1, 1), (105, -1, -1, 0, 0, 120, 1, 1)],
    'masque of clavicus': [(79, -1, 6, 0, 0, 1, 30, 30)],
    'grip of death': [(101, -1, -1, 2, 20, 30, 20, 30), (107, -1, -1, 0, 0, 30, 1, 1)],
}


def assert_only_reviewed_fields(before, after, english=False, english_new=False):
    assert after.kind == before.kind == b'ARMO' and after.rid == before.rid
    assert (after.flags, after.unknown) == (before.flags, before.unknown)
    expected = []
    found = False
    replacement = EXPECTED[before.rid]['replacement'].encode('ascii') + b'\0'
    for tag, value in before.fields:
        if tag == 'ENAM':
            value, found = replacement, True
        elif tag == 'FNAM' and before.rid == RENAMED:
            value = NAMES[RENAMED]['en' if english else 'ru'].encode('ascii' if english else 'cp1251') + b'\0'
        elif tag == 'FNAM' and english_new:
            value = SPECS[before.rid][2].encode('ascii') + b'\0'
        expected.append((tag, value))
    if not found:
        expected.append(('ENAM', replacement))
    assert after.fields == expected, before.rid
    assert one(after.fields, 'AODT', 24) == one(before.fields, 'AODT', 24)


def main():
    masters = [SOURCE.with_name(name) for name in ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm')]
    before_masters = {p: hashlib.sha256(p.read_bytes()).digest() for p in masters}
    before_addons = {ROOT / name: hashlib.sha256((ROOT / name).read_bytes()).digest() for name in ADDONS}
    all_profiles = read_helmet_config()
    # The shared native adapter also serves later selected-item helmets. This
    # regression retains the exact first-ten design scope and preserves all
    # other helmet records byte for byte in its temporary builds.
    profiles = {rid: all_profiles[rid] for rid in SPECS}
    normalized = {rid: {**profile, 'enchantment': profile['enchantment'].lower()}
                  for rid, profile in profiles.items()}
    assert normalized == EXPECTED and len(profiles) == 11
    assert read_helmet_names() == NAMES
    assert {rid: EN_NAMES[rid] for rid in profiles} == {rid: spec[2] for rid, spec in SPECS.items()}
    assignments = {rid: profile['replacement'] for rid, profile in profiles.items()}
    assert len(set(assignments.values())) == 10 and assignments[ORIGINAL] == assignments[MUSEUM]
    source = read_helmet_source(SOURCE, profiles)
    source_bytes = {rid: row.raw for rid, row in source.items()}
    winning, shared, other_helmets, museum_scripts = {}, [], {}, []
    for path in masters:
        for row in records(path):
            if row.kind == b'ARMO' and row.rid in profiles:
                # Bloodmoon repeats Storm Helm byte for byte; a pinned source
                # remains valid only while this winning override is identical.
                winning[row.rid] = row
            elif row.kind == b'ARMO' and struct.unpack_from('<i', one(row.fields, 'AODT', 24))[0] == 0:
                other_helmets[row.rid] = row
            elif row.kind == b'ENCH' and row.rid in SOURCE_ENDT:
                shared.append(row)
            elif row.kind == b'SCPT' and one(row.fields, 'SCHD', 52)[:32].split(b'\0', 1)[0].lower() == b'museumhelmbloodworm':
                museum_scripts.append(row)
    assert len(shared) == 10 and len(museum_scripts) == 1 and other_helmets
    for rid, row in source.items():
        assert row.raw == winning[rid].raw
        assert row.flags == (1024 if rid == MUSEUM else 0)
        if rid == MUSEUM:
            assert one(row.fields, 'SCRI') == b'MuseumHelmBloodworm\0'
        else:
            assert not any(tag == 'SCRI' for tag, _ in row.fields)
    museum_text = one(museum_scripts[0].fields, 'SCTX').decode('cp1251').lower()
    assert ORIGINAL in museum_text and MUSEUM in museum_text and 'onactivate' in museum_text
    for row in shared:
        assert struct.unpack('<4i', one(row.fields, 'ENDT', 16)) == SOURCE_ENDT[row.rid]
        assert [struct.unpack('<HbbIIIII', value) for tag, value in row.fields if tag == 'ENAM'] == SOURCE_EFFECTS[row.rid]
    previous = {}
    for read_config, read_source in ((read_boot_config, read_boot_source), (read_gauntlet_config, read_gauntlet_source),
                                     (read_greaves_config, read_greaves_source), (read_shield_config, read_shield_source),
                                     (read_unenchanted_armor_config, read_unenchanted_armor_source)):
        previous.update(read_source(SOURCE, read_config()))
    # Includes the two subsequently enrolled museum shield aliases.
    assert len(previous) == 75 and not set(source).intersection(previous)
    specimen_id = 'imperial_helm_frald_uniq'
    specimen = source[specimen_id]
    foreign = shared + museum_scripts + list(other_helmets.values()) + list(previous.values()) + [
        changed_field(specimen, 'NAME', b'foreign_helmet_same_frald_ench\0'),
        Record(b'CLOT', sub('NAME', specimen_id.encode() + b'\0') + sub('CTDT', bytes(12))),
        Record(b'WEAP', sub('NAME', specimen_id.encode() + b'\0') + sub('WPDT', bytes(32))),
    ]
    foreign_bytes = [row.raw for row in foreign]
    for mode in ('missing', 'native', 'cleared', 'private', 'requiem-fields'):
        current = []
        for row in source.values():
            if mode == 'native':
                current.append(row)
            elif mode == 'cleared':
                current.append(edited(row, [(tag, value) for tag, value in row.fields if tag != 'ENAM']))
            elif mode == 'private':
                current.append(changed_field(row, 'ENAM', assignments[row.rid].encode() + b'\0'))
            elif mode == 'requiem-fields':
                data = one(row.fields, 'AODT', 24)
                modified = changed_field(row, 'AODT', data[:4] + struct.pack('<fiiii', 17.5, 9876, 543, 210, 123))
                fields = modified.fields
                if not any(tag == 'SCRI' for tag, _ in fields):
                    fields += [('SCRI', b'requiem_test_script\0')]
                current.append(edited(modified, fields, flags=0x400))
        old = {row.rid: row for row in current}
        initial = foreign[:1] + current + foreign[1:]
        for english in (False, True):
            result = build_helmet_overrides(initial, source, english, assignments, NAMES)
            assert len(result) == len(initial) + (11 if mode == 'missing' else 0)
            assert [r.raw for r in result if not (r.kind == b'ARMO' and r.rid in source)] == foreign_bytes
            for row in result:
                if row.kind == b'ARMO' and row.rid in source:
                    assert_only_reviewed_fields(old.get(row.rid, source[row.rid]), row, english,
                                               english_new=english and mode == 'missing')
            assert [r.raw for r in build_helmet_overrides(result, source, english, assignments, NAMES)] == [r.raw for r in result]
    assert {rid: row.raw for rid, row in source.items()} == source_bytes
    single, single_assignment = {specimen_id: specimen}, {specimen_id: assignments[specimen_id]}
    denied(lambda: build_helmet_overrides([], single))
    denied(lambda: build_helmet_overrides([], {}, assignments=single_assignment))
    for value in ('', b'not-a-string', 'bad\0id', '非ASCII', 'native_ench'):
        denied(lambda: build_helmet_overrides([], single, assignments={specimen_id: value}))
    denied(lambda: build_helmet_overrides([], source, assignments={rid: assignments[specimen_id] for rid in source}))
    denied(lambda: build_helmet_overrides([], source, assignments={**assignments, specimen_id: assignments[ORIGINAL]}))
    denied(lambda: build_helmet_overrides([], single, assignments=single_assignment, names={specimen_id: NAMES[RENAMED]}))
    for malformed in ({'ru': 'Valid'}, {'ru': '', 'en': 'Valid'}, {'ru': 'Valid', 'en': 'Не ASCII'},
                      {'ru': 'Valid', 'en': 'Bad\0name'}, {'ru': 'Valid', 'en': 'Valid', 'extra': 'Bad'}):
        denied(lambda: build_helmet_overrides([], {RENAMED: source[RENAMED]},
               assignments={RENAMED: assignments[RENAMED]}, names={RENAMED: malformed}))
    denied(lambda: build_helmet_overrides([specimen, specimen], single, assignments=single_assignment))
    denied(lambda: build_helmet_overrides([], {specimen_id: edited(specimen, kind=b'CLOT')}, assignments=single_assignment))
    duplicate = edited(specimen, specimen.fields + [('ENAM', b'wrong_en\0')])
    denied(lambda: build_helmet_overrides([duplicate], single, assignments=single_assignment))
    denied(lambda: build_helmet_overrides([], {specimen_id: duplicate}, assignments=single_assignment))
    for deleted in (edited(specimen, flags=0x20), edited(specimen, specimen.fields + [('DELE', bytes(4))])):
        denied(lambda: build_helmet_overrides([deleted], single, assignments=single_assignment))
        denied(lambda: build_helmet_overrides([], {specimen_id: deleted}, assignments=single_assignment))
    for armor_type in range(1, 11):
        wrong = changed_field(specimen, 'AODT', struct.pack('<i', armor_type) + one(specimen.fields, 'AODT', 24)[4:])
        denied(lambda: build_helmet_overrides([wrong], single, assignments=single_assignment))
        denied(lambda: build_helmet_overrides([], {specimen_id: wrong}, assignments=single_assignment))
    for rid in profiles:
        denied(lambda: read_helmet_source(SOURCE, {rid: {**profiles[rid], 'enchantment': 'wrong_en'}}))
        denied(lambda: read_helmet_source(SOURCE, {rid: {**profiles[rid], 'type': 8}}))
        denied(lambda: read_helmet_source(SOURCE, {rid: {**profiles[rid], 'sourceFile': 'Foreign.esm'}}))
        denied(lambda: read_helmet_source(SOURCE, {rid: {**profiles[rid], 'sourceFile':
               'Morrowind.esm' if rid == MUSEUM else 'Tribunal.esm'}}))
    with tempfile.TemporaryDirectory(prefix='requiem-helmets-native-') as directory:
        temp = Path(directory)
        header = Record(b'TES3', sub('HEDR', bytes(300)))
        synthetic = temp / 'Morrowind.esm'
        for bad_rows in ([], [duplicate], [specimen, specimen], [changed_field(specimen, 'ENAM', b'wrong_en\0')],
                         [edited(specimen, kind=b'CLOT')], [edited(specimen, flags=0x20)]):
            synthetic.write_bytes(header_count(header, len(bad_rows)).raw + b''.join(r.raw for r in bad_rows))
            denied(lambda: read_helmet_source(synthetic, {specimen_id: profiles[specimen_id]}))
        config_path = temp / 'scripts' / 'Requiem' / 'balance_config.lua'
        config_path.parent.mkdir(parents=True)
        for mutation in ('p[2].enchantmentId=p[1].enchantmentId', 'p[1].enchantmentId=p[1].sourceEnchantmentId',
                         'p[1].sourceArmorType=8', 'p[1].sourceFile="Foreign.esm"'):
            config_path.write_text('local c=dofile(%s)\nlocal p=c.enchantingMvp.helmetPassives.profiles\n%s\nreturn c\n'
                                   % (json.dumps(str(ROOT / 'scripts/Requiem/balance_config.lua')), mutation))
            denied(lambda: read_helmet_config(temp))
        config_path.write_text('local c=dofile(%s)\nlocal p=c.enchantingMvp.helmetPassives.profiles\n'
                               'p[1].nativeDisplayNames={ru="Name",en="Name"}\nreturn c\n'
                               % json.dumps(str(ROOT / 'scripts/Requiem/balance_config.lua')))
        denied(lambda: read_helmet_names(temp))
        for name in ADDONS:
            path = ROOT / name
            initial = list(records(path))
            old = {r.rid: r for r in initial if r.kind == b'ARMO' and r.rid in source}
            english = name == 'Requiem_EN.omwaddon'
            data = build(path, {}, {}, english, helmets=source, helmet_assignments=assignments, helmet_names=NAMES)
            copy = temp / name
            copy.write_bytes(data)
            result = list(records(copy))
            assert one(result[0].fields, 'HEDR', 300)[:296] == one(initial[0].fields, 'HEDR', 300)[:296]
            assert struct.unpack_from('<I', one(result[0].fields, 'HEDR', 300), 296)[0] == len(result) - 1
            unaffected = lambda rows: [r.raw for r in rows[1:] if not (r.kind == b'ARMO' and r.rid in source)]
            assert unaffected(result) == unaffected(initial)
            targets = [r for r in result if r.kind == b'ARMO' and r.rid in source]
            assert len(targets) == 11
            for row in targets:
                assert_only_reviewed_fields(old.get(row.rid, source[row.rid]), row, english,
                                           english_new=english and row.rid not in old)
            assert build(copy, {}, {}, english, helmets=source, helmet_assignments=assignments, helmet_names=NAMES) == data
            denied(lambda: build(path, {}, {}, helmets=source, helmet_assignments=assignments,
                                  unenchanted_armor=source))
            denied(lambda: build(path, {}, {}, helmet_names=NAMES))
    assert {p: hashlib.sha256(p.read_bytes()).digest() for p in masters} == before_masters
    assert {p: hashlib.sha256(p.read_bytes()).digest() for p in before_addons} == before_addons
    print('PASS: first10 helmet designs/11 Armor0 identities/10 private links; exact official master/type/ENAM, '
          'original source payloads/native Reflect and MuseumHelmBloodworm preserved, explicit RU/EN Marksman rename, '
          '3-addon temporary builds/header/order/idempotence and all unrelated records preserved; no installed writes')


if __name__ == '__main__':
    main()
