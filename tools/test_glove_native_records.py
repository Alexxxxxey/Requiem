#!/usr/bin/env python3
"""Approved private glove ENCH link, preserving its shared source and all other records."""
from pathlib import Path
import struct
import tempfile

from build_ingredient_harvest_patch import Record, header_count, records, sub
from build_staff_records import build, build_apparel_overrides, read_apparel_config, read_apparel_source
from test_apparel_enchantment_removal import clothing, with_fields
from test_belt_passives_native_records import BELTS
from test_robe_passives_native_records import ROBES
from test_amulet_passives_native_records import AMULETS
from test_selected_item_native_records import EXPECTED as SELECTED_AMULETS
from test_ring_passives_native_records import RINGS

RID = "zenithar's_wiles"
TARGET = 'requiem_glove_zenithars_wiles_en'


def denied(fn):
    try:
        fn()
    except ValueError:
        return
    raise AssertionError('invalid glove assignment accepted')


def main():
    profiles = read_apparel_config()
    all_assigned = {rid: p['replacement'] for rid, p in profiles.items() if 'replacement' in p}
    assert all_assigned == {RID: TARGET,
                            **{rid: facts[1] for rid, facts in SELECTED_AMULETS.items()},
                            'shoes of st. rilms': 'requiem_shoes_st_rilms_en',
                            'shoes_of_conviction': 'requiem_shoes_conviction_en',
                            'common_shoes_02_surefeet': 'requiem_shoes_surefeet_en',
                            **{rid: target for rid, (_, target) in BELTS.items()},
                            **{rid: target for rid, (_, target) in ROBES.items()},
                            **{rid: target for rid, (_, target) in AMULETS.items()},
                            **{rid: target for rid, (_, target) in RINGS.items()}}
    assigned = {RID: all_assigned[RID]}
    assert profiles[RID] == {'type': 5, 'enchantment': 'love_en', 'replacement': TARGET}
    assert len(profiles) == 283  # Eleven removals and272 private apparel links, including71 passive/seven charged amulets and113 passive/seven charged rings.
    source = clothing(RID, 5, 'love_en', localized=True)
    other = [clothing("variner's ring", 8, 'love_en', localized=True),
             clothing('unreviewed-right-glove', 5, 'love_en', localized=True),
             clothing('unreviewed-left-glove', 6, 'love_en', localized=True),
             Record(b'ENCH', sub('NAME', b'love_en\0') + sub('ENDT', struct.pack('<4i', 2, 7, 30, 0)))]
    for existing in (False, True):
        for english in (False, True):
            original = other[:1] + ([source] if existing else []) + other[1:]
            result = build_apparel_overrides(original, {RID: source}, english, assigned)
            assert len(result) == len(original) + (not existing)
            assert [r.raw for r in result if r.rid != RID] == [r.raw for r in other]
            target = next(r for r in result if r.rid == RID)
            assert dict(target.fields)['ENAM'] == TARGET.encode() + b'\0'
            ignored = {'ENAM'} | ({'FNAM'} if english and not existing else set())
            assert [(k, v) for k, v in target.fields if k not in ignored] == [
                (k, v) for k, v in source.fields if k not in ignored]
            if english and not existing:
                assert dict(target.fields)['FNAM'] == b"Zenithar's Wiles\0"
            assert (target.flags, target.unknown) == (source.flags, source.unknown)
            assert [r.raw for r in build_apparel_overrides(result, {RID: source}, english, assigned)] == [
                r.raw for r in result]
    denied(lambda: build_apparel_overrides([], {RID: source}))  # Never remove glove magic implicitly.
    denied(lambda: build_apparel_overrides([], {}, assignments=assigned))
    denied(lambda: build_apparel_overrides([], {RID: source}, assignments={RID: ''}))
    denied(lambda: build_apparel_overrides([source, source], {RID: source}, assignments=assigned))
    denied(lambda: build_apparel_overrides([clothing(RID, 6, 'love_en')], {RID: source}, assignments=assigned))
    denied(lambda: build_apparel_overrides([], {RID: clothing(RID, 2, 'love_en')}, assignments=assigned))
    denied(lambda: build_apparel_overrides([clothing(RID, 4, 'love_en')], {RID: source}, assignments=assigned))
    duplicate = with_fields(source, source.fields + [('ENAM', b'other\0')])
    denied(lambda: build_apparel_overrides([duplicate], {RID: source}, assignments=assigned))
    header = Record(b'TES3', sub('HEDR', bytes(300)))
    with tempfile.TemporaryDirectory(prefix='requiem-glove-native-') as directory:
        path = Path(directory) / 'fixture.omwaddon'
        def write(rows):
            path.write_bytes(header_count(header, len(rows)).raw + b''.join(r.raw for r in rows))
        write([source])
        assert read_apparel_source(path, {RID: profiles[RID]})[RID].raw == source.raw
        for bad in (clothing(RID, 6, 'love_en'), clothing(RID, 5, 'wrong_en')):
            write([bad]); denied(lambda: read_apparel_source(path, {RID: profiles[RID]}))
        write(other)
        before = path.read_bytes()
        assert build(path, {}, {}) == before
        data = build(path, {}, {}, apparel={RID: source}, apparel_assignments=assigned)
        path.write_bytes(data)
        parsed = list(records(path))
        assert struct.unpack_from('<I', dict(parsed[0].fields)['HEDR'], 296)[0] == len(parsed) - 1
        assert [r.raw for r in parsed[1:-1]] == [r.raw for r in other]
        assert parsed[-1].rid == RID
        assert build(path, {}, {}, apparel={RID: source}, apparel_assignments=assigned) == data
    print('PASS: private Wiles link only; shared love_en/Variner ring, native fields/order, RU/EN names, source authentication, scope/class/duplicate guards, header and idempotence')


if __name__ == '__main__':
    main()
