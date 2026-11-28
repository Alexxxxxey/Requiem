#!/usr/bin/env python3
"""Narrow native CLOT enchantment removal; synthetic records, no installed masters."""
from pathlib import Path
import struct
import tempfile

from build_ingredient_harvest_patch import Record, header_count, records, sub
from build_staff_records import EN_NAMES, build, build_apparel_overrides


# Independent approved source identities/classes and original shared ENCH links.
APPAREL = {
    'caius_pants': (0, "caius' chameleon"),
    'caius_shirt': (2, "caius' subtlety"),
    'expensive_shirt_hair': (2, 'hair shirt '),
    'maras_blouse': (2, 'will_en'),
    'maras_skirt': (7, 'health_en'),
    'mazed_band_end': (8, 'mazedband'),
    'peakstar_pants_unique': (0, 'levitate_peakstar_en'),
    'restoration_shirt': (2, 'vigor_en'),
    'sarandas_shoes_2': (1, 'light_en'),
    'tailored_trousers': (0, 'tailored_trousers_en'),
    'zenithar_frock': (2, 'zenithar_blessing_en'),
}


def clothing(rid, kind, enchant, *, localized=False, flags=0x400, unknown=73):
    name = ('Сохранить имя ' + rid).encode('cp1251') if localized else (rid + ' native name').encode('ascii')
    fields = [('NAME', rid.encode('ascii') + b'\0'), ('FNAM', name + b'\0'),
              ('MODL', b'c\\original-body-model.nif\0'), ('ITEX', b'c\\original-icon.dds\0'),
              ('CTDT', struct.pack('<ifHH', kind, 2.75, 157, 190)),
              ('SCRI', b'preserve_quest_script\0')]
    # Repeated body-part groups must remain in order, including female meshes.
    for part in (0, 1, 2, 4, 8, 9, 10):
        fields.extend([('INDX', bytes([part])), ('BNAM', f'male_part_{part}\0'.encode('ascii')),
                       ('CNAM', f'female_part_{part}\0'.encode('ascii'))])
    if enchant is not None:
        fields.append(('ENAM', enchant.encode('ascii') + b'\0'))
    fields.append(('ZZZZ', b'opaque unknown bytes\x01\x02'))
    return Record(b'CLOT', b''.join(sub(tag, value) for tag, value in fields), unknown, flags)


def with_fields(record, fields, **changes):
    return Record(changes.get('kind', record.kind), b''.join(sub(tag, value) for tag, value in fields),
                  changes.get('unknown', record.unknown), changes.get('flags', record.flags))


def expect_denied(original, source):
    try:
        build_apparel_overrides(original, source)
    except (ValueError, AssertionError):
        pass
    else:
        raise AssertionError('invalid apparel source/override accepted')


def assert_clear_only(before, after, *, english_copy=False, expected_value=None, expected_name=None):
    assert after.kind == before.kind == b'CLOT' and after.rid == before.rid
    assert after.flags == before.flags and after.unknown == before.unknown
    assert all(tag != 'ENAM' for tag, _ in after.fields), 'empty link kept instead of removing ENAM'
    ignored = {'ENAM'} | ({'FNAM'} if english_copy or expected_name is not None else set())
    expected = [(t, v[:8] + struct.pack('<H', expected_value) + v[10:]
                 if t == 'CTDT' and expected_value is not None else v)
                for t, v in before.fields if t not in ignored]
    assert [(t, v) for t, v in after.fields if t not in ignored] == [
        (t, v) for t, v in expected
    ], before.rid + ': changed non-ENAM bytes/body groups/script/physical fields'
    if expected_name is not None:
        assert isinstance(expected_name, bytes)
        assert [value for tag, value in after.fields if tag == 'FNAM'] == [expected_name], before.rid
    elif english_copy:
        assert dict(after.fields)['FNAM'] == EN_NAMES[before.rid].encode('ascii') + b'\0'


def main():
    source = {rid: clothing(rid, kind, enchant, localized=True)
              for rid, (kind, enchant) in APPAREL.items()}
    existing = {rid: clothing(rid, kind, enchant, localized=True, flags=0x800, unknown=91)
                for rid, (kind, enchant) in APPAREL.items()}
    untouched = [Record(b'ENCH', sub('NAME', enchant.encode('ascii') + b'\0')
                        + sub('ENDT', struct.pack('<4i', 3, 0, 0, 0))
                        + sub('ENAM', struct.pack('<Hbb5i', 80, -1, -1, 0, 0, 0, 5, 5)), 12, 0x400)
                 for enchant in ('health_en', 'light_en', 'shoesstrilms_en', 'zenithar_gospel_en')]
    for kind in (0, 1, 2, 3, 4, 5, 6, 7, 8, 9):
        untouched.append(clothing('unreviewed-clothing-' + str(kind), kind, 'health_en', localized=True))
    # The two speech shoes now have their own private passive assignments.
    # The removal pass must leave them and all shared native ENCH users alone.
    for rid, enchant in (
            ('common_shoes_02_surefeet', 'surefeet_en_unique'),
            ('sanguineshoesleaping', 'sanguine leaping_en'),
            ('sanguineshoesstalking', 'sanguine stalking_en'),
            ('slippers_of_doom', 'suicide_en'),
            ('shoes of st. rilms', 'shoesstrilms_en'),
            ('shoes_of_conviction', 'zenithar_gospel_en'),
            ('unreviewed-light-shoes', 'light_en'),
            ('unreviewed-rilms-shoes', 'shoesstrilms_en'),
            ('unreviewed-conviction-shoes', 'zenithar_gospel_en')):
        untouched.append(clothing(rid, 1, enchant, localized=True))
    # Identical NAME in a different record type does not enroll that record.
    untouched.append(Record(b'WEAP', sub('NAME', b'caius_shirt\0') + sub('WPDT', bytes(32))
                            + sub('ENAM', b'health_en\0'), 51, 0x400))
    original = []
    for index, row in enumerate(existing.values()):
        original.extend([untouched[index], row])
    original.extend(untouched[len(existing):])
    original_bytes = [row.raw for row in original]
    source_bytes = {rid: row.raw for rid, row in source.items()}

    # Existing localized records preserve every byte except their enchant link.
    for english in (False, True):
        result = build_apparel_overrides(original, source, english)
        assert len(result) == len(original)
        for before, after in zip(original, result):
            if before.kind == b'CLOT' and before.rid in APPAREL:
                assert_clear_only(before, after)
            else:
                assert after.raw == before.raw, 'shared ENCH/other clothes/jewelry/robe/weapon changed'
        assert [row.raw for row in build_apparel_overrides(result, source, english)] == [row.raw for row in result]
    assert [row.raw for row in original] == original_bytes, 'input records mutated'
    assert {rid: row.raw for rid, row in source.items()} == source_bytes, 'source records mutated'

    # Missing addon overrides are added from source, without shifting old stream
    # positions. Only a NEW English copy receives the existing EN-name policy.
    for english in (False, True):
        result = build_apparel_overrides(untouched, source, english)
        assert [row.raw for row in result[:len(untouched)]] == [row.raw for row in untouched]
        added = result[len(untouched):]
        assert len(added) == len(APPAREL) and {row.rid for row in added} == set(APPAREL)
        for row in added:
            assert_clear_only(source[row.rid], row, english_copy=english)
        assert [row.raw for row in build_apparel_overrides(result, source, english)] == [row.raw for row in result]

    # Already unenchanted data is accepted without any other native mutation.
    rid = 'caius_shirt'
    clear = with_fields(existing[rid], [(tag, value) for tag, value in existing[rid].fields if tag != 'ENAM'])
    result = build_apparel_overrides([clear], {rid: source[rid]})
    assert result[0].raw == clear.raw

    duplicate_link = with_fields(existing[rid], existing[rid].fields + [('ENAM', b'other_shared_en\0')])
    expect_denied([duplicate_link], {rid: source[rid]})
    expect_denied([existing[rid], existing[rid]], {rid: source[rid]})
    expect_denied([], {rid: with_fields(source[rid], source[rid].fields, kind=b'WEAP')})
    expect_denied([], {rid: clothing(rid, 4, 'health_en')})
    expect_denied([clothing(rid, 0, 'health_en')], {rid: source[rid]})
    expect_denied([], {rid: with_fields(source[rid], source[rid].fields, flags=0x20)})
    expect_denied([], {rid: with_fields(source[rid], source[rid].fields + [('DELE', bytes(4))])})

    # Explicitly enrolled shoes and Ring8 are supported. The supplied source and
    # override must still agree; robes/amulets/gloves stay outside removal scope.
    shoe = 'sarandas_shoes_2'
    expect_denied([clothing(shoe, 2, 'light_en')], {shoe: source[shoe]})
    for kind in (3, 4, 5, 6, 9):
        expect_denied([], {shoe: clothing(shoe, kind, 'light_en')})
    expect_denied([existing[shoe], existing[shoe]], {shoe: source[shoe]})
    expect_denied([with_fields(existing[shoe], existing[shoe].fields + [('ENAM', b'other_en\0')])],
                  {shoe: source[shoe]})

    # Exercise the existing builder's optional apparel integration and header
    # count too; ordinary WEAP assignments remain untouched/default-compatible.
    header = Record(b'TES3', sub('HEDR', bytes(300)))
    with tempfile.TemporaryDirectory(prefix='requiem-apparel-removal-test-') as directory:
        for english in (False, True):
            path = Path(directory) / ('fixture-en.omwaddon' if english else 'fixture-ru.omwaddon')
            path.write_bytes(header_count(header, len(original)).raw + b''.join(row.raw for row in original))
            before = path.read_bytes()
            assert build(path, {}, {}, english) == before, 'default builder changed non-enrolled apparel'
            result = build(path, {}, {}, english, apparel=source)
            path.write_bytes(result)
            parsed = list(records(path))
            assert struct.unpack_from('<I', dict(parsed[0].fields)['HEDR'], 296)[0] == len(parsed) - 1
            expected = build_apparel_overrides(original, source, english)
            assert [row.raw for row in parsed[1:]] == [row.raw for row in expected]
            assert build(path, {}, {}, english, apparel=source) == result
    print(f'PASS: {len(APPAREL)} CLOT ENAM removals only; native/quest/localized/body-part bytes, shared ENCH and unreviewed shoes/other clothing preserved; RU/EN source fallback, class/deletion/duplicate guards, header/default builder and idempotence')


if __name__ == '__main__':
    main()
