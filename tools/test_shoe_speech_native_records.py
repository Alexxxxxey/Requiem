#!/usr/bin/env python3
"""Three private shoe links, using the real native apparel builder."""
from pathlib import Path
import struct
import tempfile

from build_ingredient_harvest_patch import Record, header_count, records, sub
from build_staff_records import (EN_NAMES, build, build_apparel_overrides,
                                read_apparel_config, read_apparel_source)
from test_apparel_enchantment_removal import APPAREL, clothing, with_fields

SHOES = {
    'common_shoes_02_surefeet': ('surefeet_en_unique', 'requiem_shoes_surefeet_en'),
    'shoes of st. rilms': ('shoesstrilms_en', 'requiem_shoes_st_rilms_en'),
    'shoes_of_conviction': ('zenithar_gospel_en', 'requiem_shoes_conviction_en'),
}


def denied(fn):
    try:
        fn()
    except ValueError:
        return
    raise AssertionError('invalid shoe assignment/source accepted')


def assert_only_link(before, after, target, *, english_copy=False, expected_value=None,
                     expected_name=None):
    assert after.kind == before.kind == b'CLOT' and after.rid == before.rid
    assert (after.flags, after.unknown) == (before.flags, before.unknown)
    assert [value for tag, value in after.fields if tag == 'ENAM'] == [target.encode() + b'\0']
    ignored = {'ENAM'} | ({'FNAM'} if english_copy or expected_name is not None else set())
    expected = [(tag, value[:8] + struct.pack('<H', expected_value) + value[10:]
                 if tag == 'CTDT' and expected_value is not None else value)
                for tag, value in before.fields if tag not in ignored]
    assert [(tag, value) for tag, value in after.fields if tag not in ignored] == [
        (tag, value) for tag, value in expected]
    if expected_name is not None:
        assert isinstance(expected_name, bytes)
        assert [value for tag, value in after.fields if tag == 'FNAM'] == [expected_name], before.rid
    elif english_copy:
        assert dict(after.fields)['FNAM'] == EN_NAMES[before.rid].encode('ascii') + b'\0'


def approved_name(names, rid, english=False):
    """Return the exact localized FNAM only for explicitly approved renames."""
    if rid not in names:
        return None
    return names[rid]['en' if english else 'ru'].encode('ascii' if english else 'cp1251') + b'\0'


def main():
    profiles = read_apparel_config()
    assert len(profiles) == 283 and sum("replacement" in p for p in profiles.values()) == 272
    assert len(APPAREL) == 11 and not set(APPAREL).intersection(SHOES)
    assert {rid for rid, p in profiles.items() if 'replacement' not in p} == set(APPAREL)
    assignments = {rid: target for rid, (_, target) in SHOES.items()}
    source = {rid: clothing(rid, 1, enchant, localized=True)
              for rid, (enchant, _) in SHOES.items()}
    for rid, (enchant, target) in SHOES.items():
        assert profiles[rid] == {'type': 1, 'enchantment': enchant, 'replacement': target}
    # The original ENCHs may also belong to other items. This pass owns only
    # the three exact CLOT links, preserving ENCH payload and every foreign user.
    untouched = []
    for index, (enchant, _) in enumerate(SHOES.values()):
        untouched.extend([
            Record(b'ENCH', sub('NAME', enchant.encode() + b'\0')
                   + sub('ENDT', struct.pack('<4i', 2, 17, 85, 0)), 19, 0x400),
            clothing('foreign-shoe-' + str(index), 1, enchant, localized=True),
            clothing('foreign-ring-' + str(index), 8, enchant, localized=True),
        ])
    untouched.append(clothing('sarandas_shoes_2', 1, 'light_en', localized=True))
    untouched.append(Record(b'WEAP', sub('NAME', b'shoes_of_conviction\0')
                            + sub('WPDT', bytes(32)) + sub('ENAM', b'zenithar_gospel_en\0')))
    untouched_bytes = [row.raw for row in untouched]
    source_bytes = {rid: row.raw for rid, row in source.items()}
    # Current addons already contain the earlier cleared CLOT overrides;
    # source fallback and still-enchanted copies must work by the same rule.
    for mode in ('missing', 'native-link', 'cleared'):
        current = []
        for rid, row in source.items():
            if mode == 'native-link':
                current.append(row)
            elif mode == 'cleared':
                current.append(with_fields(row, [(t, v) for t, v in row.fields if t != 'ENAM']))
        original = untouched[:2] + current + untouched[2:]
        for english in (False, True):
            result = build_apparel_overrides(original, source, english, assignments)
            assert len(result) == len(original) + (len(SHOES) if mode == 'missing' else 0)
            assert [row.raw for row in result if not (row.kind == b'CLOT' and row.rid in SHOES)] == untouched_bytes
            for row in result:
                if row.kind == b'CLOT' and row.rid in SHOES:
                    before = (source[row.rid] if mode == 'missing' else
                              next(old for old in current if old.rid == row.rid))
                    assert_only_link(before, row, assignments[row.rid],
                                     english_copy=english and mode == 'missing')
            assert [row.raw for row in build_apparel_overrides(result, source, english, assignments)] == [
                row.raw for row in result]
    assert {rid: row.raw for rid, row in source.items()} == source_bytes
    rid = 'shoes of st. rilms'
    one_source, one_assignment = {rid: source[rid]}, {rid: assignments[rid]}
    denied(lambda: build_apparel_overrides([], {}, assignments=one_assignment))
    denied(lambda: build_apparel_overrides([], one_source, assignments={rid: ''}))
    denied(lambda: build_apparel_overrides([source[rid], source[rid]], one_source,
                                          assignments=one_assignment))
    duplicate = with_fields(source[rid], source[rid].fields + [('ENAM', b'wrong\0')])
    denied(lambda: build_apparel_overrides([duplicate], one_source, assignments=one_assignment))
    for kind in (0, 2, 7):
        denied(lambda: build_apparel_overrides([], {rid: clothing(rid, kind, 'shoesstrilms_en')},
                                              assignments=one_assignment))
    denied(lambda: build_apparel_overrides([clothing(rid, 2, 'shoesstrilms_en')], one_source,
                                          assignments=one_assignment))
    denied(lambda: build_apparel_overrides([clothing(rid, 3, 'shoesstrilms_en')], one_source,
                                          assignments=one_assignment))
    denied(lambda: build_apparel_overrides([clothing(rid, 4, 'shoesstrilms_en')], one_source,
                                          assignments=one_assignment))
    denied(lambda: build_apparel_overrides([], {rid: with_fields(source[rid], source[rid].fields,
                                                                flags=0x20)}, assignments=one_assignment))
    header = Record(b'TES3', sub('HEDR', bytes(300)))
    with tempfile.TemporaryDirectory(prefix='requiem-shoe-speech-native-') as directory:
        path = Path(directory) / 'fixture.omwaddon'
        def write(rows):
            path.write_bytes(header_count(header, len(rows)).raw + b''.join(row.raw for row in rows))
        write(list(source.values()))
        selected = {rid: profiles[rid] for rid in SHOES}
        assert {rid: row.raw for rid, row in read_apparel_source(path, selected).items()} == source_bytes
        for rows in ([source[rid], source[rid]], [clothing(rid, 1, 'wrong_en')],
                     [clothing(rid, 2, 'shoesstrilms_en')], [clothing(rid, 5, 'shoesstrilms_en')],
                     [clothing(rid, 6, 'shoesstrilms_en')]):
            write(rows)
            denied(lambda: read_apparel_source(path, {rid: profiles[rid]}))
        cleared = [with_fields(row, [(t, v) for t, v in row.fields if t != 'ENAM'])
                   for row in source.values()]
        write(untouched + cleared)
        before = path.read_bytes()
        assert build(path, {}, {}) == before
        data = build(path, {}, {}, apparel=source, apparel_assignments=assignments)
        path.write_bytes(data)
        parsed = list(records(path))
        assert len(parsed) == len(untouched) + len(SHOES) + 1
        assert struct.unpack_from('<I', dict(parsed[0].fields)['HEDR'], 296)[0] == len(parsed) - 1
        assert [row.raw for row in parsed[1:1 + len(untouched)]] == untouched_bytes
        assert build(path, {}, {}, apparel=source, apparel_assignments=assignments) == data
    print('PASS: Surefeet/Rilms/Conviction private links only; cleared/current/source fallback, native fields/quests/locales, original shared ENCH and foreign users, class/source/duplicate guards, header/default builder and idempotence')


if __name__ == '__main__':
    main()
