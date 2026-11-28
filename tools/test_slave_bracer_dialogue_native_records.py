#!/usr/bin/env python3
"""Exact bilingual Silence lore uses the existing text-only INFO writer."""
import hashlib
from pathlib import Path
import re
import struct
import tempfile

from build_ingredient_harvest_patch import Record, header_count, one, records, sub
from build_staff_records import ADDONS, ROOT, SOURCE, build
from native_ring_dialogue import (APPAREL_NAME_SPECS, SPECS, SLAVE_BRACER_INFO,
                                 SLAVE_BRACER_TOPIC, SLAVE_BRACER_SOURCE_TEXT,
                                 SLAVE_BRACER_OLD, SLAVE_BRACER_NEW, SLAVE_BRACER_EN,
                                 read_slave_bracer_dialogue_source,
                                 read_slave_bracer_dialogue_overrides,
                                 read_ring_dialogue_overrides, build_dialogue_overrides,
                                 info_id, topic_id)
from test_boot_passives_native_records import changed_field, denied, edited


def assert_only_text(before, after, text):
    assert (after.kind, after.unknown, after.flags) == (before.kind, before.unknown, before.flags)
    expected = [(tag, text if tag == 'NAME' else value) for tag, value in before.fields]
    assert after.fields == expected
    assert info_id(after) == info_id(before) == SLAVE_BRACER_INFO


def serial_groups(groups):
    return [(dial.raw, [row.raw for row in rows]) for dial, rows in groups]


def main():
    masters = [SOURCE.with_name(name) for name in ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm')]
    before_masters = {p: hashlib.sha256(p.read_bytes()).digest() for p in masters}
    before_addons = {ROOT / name: hashlib.sha256((ROOT / name).read_bytes()).digest() for name in ADDONS}
    dial, original = read_slave_bracer_dialogue_source(SOURCE)
    assert info_id(original) == '3021613648919731009'
    assert topic_id(dial) == 'Мудрость Морроувинда'
    assert one(original.fields, 'NAME').decode('cp1251') == SLAVE_BRACER_SOURCE_TEXT
    assert one(original.fields, 'PNAM') == b'218317025157419911\0'
    assert one(original.fields, 'NNAM') == b'7872300952106818731\0'
    assert not any(tag == 'BNAM' for tag, _ in original.fields)
    assert not one(original.fields, 'NAME').endswith(b'\0')
    assert SLAVE_BRACER_OLD in SLAVE_BRACER_SOURCE_TEXT
    expected_ids = set(SPECS) | set(APPAREL_NAME_SPECS) | {SLAVE_BRACER_INFO}
    assert len(expected_ids) == 26
    variants = {}
    for english in (False, True):
        only_slave = read_slave_bracer_dialogue_overrides(SOURCE, english)
        assert len(only_slave) == 1 and only_slave[0][0].raw == dial.raw
        replacement = only_slave[0][1][0]
        text = one(replacement.fields, 'NAME')
        assert_only_text(original, replacement, text)
        if english:
            assert text.decode('cp1251') == SLAVE_BRACER_EN
            assert b'Silence' in text and b'while the shackles are worn' in text
            assert b'cannot be removed without a key' in text and b'drain' not in text.lower()
        else:
            rewritten = text.decode('cp1251')
            assert rewritten.replace(SLAVE_BRACER_NEW, SLAVE_BRACER_OLD) == SLAVE_BRACER_SOURCE_TEXT
            assert 'Кандалы снять без ключа невозможно.' in rewritten
            assert 'отнимают у них магическую энергию' not in rewritten
            assert re.findall(r'@[^#]+#', rewritten) == re.findall(r'@[^#]+#', SLAVE_BRACER_SOURCE_TEXT)
        old_groups = read_ring_dialogue_overrides(SOURCE, english, include_apparel=True)
        groups = read_ring_dialogue_overrides(SOURCE, english, include_apparel=True, include_slave_bracers=True)
        assert serial_groups(groups[:-1]) == serial_groups(old_groups)
        assert serial_groups(groups[-1:]) == serial_groups(only_slave)
        assert {info_id(row) for _, rows in groups for row in rows} == expected_ids
        # The optional extension does not alter earlier ring-only callers.
        ring_only = read_ring_dialogue_overrides(SOURCE, english)
        ring_and_slave = read_ring_dialogue_overrides(SOURCE, english, include_slave_bracers=True)
        assert serial_groups(ring_and_slave[:-1]) == serial_groups(ring_only)
        assert {info_id(row) for _, rows in ring_only for row in rows} == set(SPECS)
        variants[english] = groups, replacement

        # An existing own override owns its conditions/flags/links/result code;
        # the common writer merges only its visible NAME field.
        custom = changed_field(original, 'PNAM', b'custom_previous\0')
        custom = changed_field(custom, 'NNAM', b'custom_next\0')
        custom = changed_field(custom, 'DATA', bytes.fromhex('0000000032000000ffffff00'))
        custom = edited(custom, custom.fields + [('BNAM', b'Choice "Keep current logic" 7\r\nJournal test 30')], flags=0x400)
        foreign = Record(b'WEAP', sub('NAME', SLAVE_BRACER_INFO.encode() + b'\0') + sub('WPDT', bytes(32)))
        result = build_dialogue_overrides([foreign, dial, custom], groups)
        target = [row for row in result if info_id(row) == SLAVE_BRACER_INFO]
        assert len(target) == 1 and result[0].raw == foreign.raw and result[1].raw == dial.raw
        assert_only_text(custom, target[0], text)
        assert [row.raw for row in build_dialogue_overrides(result, groups)] == [row.raw for row in result]
        wrong_dial = changed_field(dial, 'NAME', b'wrong_topic\0')
        denied(lambda: build_dialogue_overrides([wrong_dial, custom], groups))
        denied(lambda: build_dialogue_overrides([dial, custom, custom], groups))
        for deleted in (edited(custom, flags=0x20), edited(custom, custom.fields + [('DELE', bytes(4))])):
            denied(lambda: build_dialogue_overrides([dial, deleted], groups))
        bad_groups = groups[:-1] + [(wrong_dial, [replacement])]
        denied(lambda: build_dialogue_overrides([], bad_groups))
        denied(lambda: build_dialogue_overrides([], groups + [(dial, [replacement])]))

    with tempfile.TemporaryDirectory(prefix='requiem-slave-lore-native-') as directory:
        temp = Path(directory)
        fake = temp / 'Morrowind.esm'
        header = Record(b'TES3', sub('HEDR', bytes(300)))
        bad_info = [changed_field(original, 'NAME', b'changed source text'),
                    changed_field(original, 'PNAM', b'changed_previous\0'),
                    changed_field(original, 'NNAM', b'changed_next\0'),
                    changed_field(original, 'DATA', bytes(12)),
                    changed_field(original, 'SCVR', b'changed_filter'),
                    changed_field(original, 'INTV', bytes(4)),
                    edited(original, original.fields + [('BNAM', b'Journal changed 10')]),
                    edited(original, flags=0x20),
                    edited(original, original.fields + [('DELE', bytes(4))])]
        for changed in bad_info:
            fake.write_bytes(header_count(header, 2).raw + dial.raw + changed.raw)
            denied(lambda: read_slave_bracer_dialogue_source(temp))
        for rows in ([], [dial], [dial, original, original],
                     [changed_field(dial, 'NAME', b'wrong_topic\0'), original],
                     [edited(dial, flags=0x400), original]):
            fake.write_bytes(header_count(header, len(rows)).raw + b''.join(row.raw for row in rows))
            denied(lambda: read_slave_bracer_dialogue_source(temp))
        for name in ADDONS:
            path = ROOT / name
            initial = list(records(path))
            english = name == 'Requiem_EN.omwaddon'
            groups, replacement = variants[english]
            old = [row for row in initial if info_id(row) == SLAVE_BRACER_INFO]
            assert len(old) <= 1
            data = build(path, {}, {}, english, dialogue_overrides=groups)
            copy = temp / name
            copy.write_bytes(data)
            result = list(records(copy))
            assert one(result[0].fields, 'HEDR', 300)[:296] == one(initial[0].fields, 'HEDR', 300)[:296]
            assert struct.unpack_from('<I', one(result[0].fields, 'HEDR', 300), 296)[0] == len(result) - 1
            targets = [row for row in result if info_id(row) == SLAVE_BRACER_INFO]
            assert len(targets) == 1
            assert_only_text(old[0] if old else original, targets[0], one(replacement.fields, 'NAME'))
            if not old:
                assert len(result) == len(initial) + 2
                assert result[-2].raw == dial.raw and result[-1].raw == replacement.raw
                assert [row.raw for row in result[1:-2]] == [row.raw for row in initial[1:]]
            else:
                unchanged = lambda rows: [row.raw for row in rows[1:] if info_id(row) != SLAVE_BRACER_INFO]
                assert unchanged(result) == unchanged(initial) and len(result) == len(initial)
            assert build(copy, {}, {}, english, dialogue_overrides=groups) == data
    assert {p: hashlib.sha256(p.read_bytes()).digest() for p in masters} == before_masters
    assert {p: hashlib.sha256(p.read_bytes()).digest() for p in before_addons} == before_addons
    print('PASS: exact Slave Bracer lore INFO/RU-only clause replacement/EN Silence description, '
          'unchanged key sentence/INFO links/filters/result logic and25 old ring/apparel responses, '
          'strict source auth/negative cases, all3 addon generations/idempotence; no master/addon writes')


if __name__ == '__main__':
    main()
