"""Approved apparel names in native prose; quest and topic authority stay intact."""
import argparse
import hashlib
import re
from build_ingredient_harvest_patch import Record, records, sub
from build_staff_records import ROOT, SOURCE, ADDONS
from native_ring_dialogue import (
    APPAREL_NAME_SPECS, SPECS, read_apparel_name_dialogue_sources,
    read_ring_dialogue_overrides, build_dialogue_overrides, info_id, topic_id,
)

parser = argparse.ArgumentParser()
parser.add_argument('--check-installed', action='store_true')
args = parser.parse_args()
masters = [SOURCE.with_name(n) for n in ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm')]
hashes = {p: hashlib.sha256(p.read_bytes()).digest() for p in masters}
dials, originals = read_apparel_name_dialogue_sources(SOURCE)
assert len(originals) == len(APPAREL_NAME_SPECS) == 21
assert len(dials) == 11
assert APPAREL_NAME_SPECS['28408258022762328016']['topic'] == 'MS_FargothRing'
assert APPAREL_NAME_SPECS['156171272864323892']['topic'] == 'кольцо'
assert APPAREL_NAME_SPECS['2535447501761520275']['source'] == 'Bloodmoon.esm'

# Exact source script/filter/index preservation applies to all new prose,
# including both Kaye reward branches and Ahnassi's dialogue Choices.
for english in (False, True):
    old_groups = read_ring_dialogue_overrides(SOURCE, english)
    groups = read_ring_dialogue_overrides(SOURCE, english, include_apparel=True)
    assert [(d.raw, [r.raw for r in rows]) for d, rows in groups[:3]] == [
        (d.raw, [r.raw for r in rows]) for d, rows in old_groups]
    expected = {info_id(row): row for _, rows in groups for row in rows}
    assert set(expected) == set(SPECS) | set(APPAREL_NAME_SPECS)
    for dial, rows in groups[3:]:
        topic = topic_id(dial)
        assert dial.raw == dials[topic].raw
        for row in rows:
            rid = info_id(row)
            source = originals[rid]
            spec = APPAREL_NAME_SPECS[rid]
            assert topic == spec['topic']
            assert (row.kind, row.unknown, row.flags) == (source.kind, source.unknown, source.flags)
            assert [(t, v) for t, v in row.fields if t != 'NAME'] == [
                (t, v) for t, v in source.fields if t != 'NAME']
            text = dict(row.fields)['NAME'].rstrip(b'\0').decode('cp1251')
            assert text == spec['en' if english else 'ru']
            old_links = set(re.findall('@[^#]*#', spec['originalRu']))
            new_links = set(re.findall('@[^#]*#', text))
            obsolete = {'@Восстановления#', '@зачарованного#'}
            assert old_links - obsolete == new_links, (rid, old_links, new_links)
            assert 'Отражения Пламени' not in text and 'Отражения пламени' not in text
            if rid in ('28857183391689929682', '240190322844227464'):
                assert b'additem Restoration_shirt 1' in dict(row.fields)['BNAM']
                assert 'поддержит твои силы' not in text
            if rid == '144732820620126011':
                assert 'ослепляет' not in text and 'blinds' not in text
            if rid in ('156171272864323892', '28408258022762328016'):
                assert '@Кольцо#' in text and 'Исцеления' not in text
    sentinel = Record(b'BOOK', sub('NAME', b'unrelated\0'))
    built = build_dialogue_overrides([sentinel], groups)
    assert len(built) == 40 and built[0].raw == sentinel.raw
    assert [r.raw for r in build_dialogue_overrides(built, groups)] == [r.raw for r in built]

    # Preserve a pre-existing own override's non-text fields rather than
    # replacing it with master data. This covers future edited quest conditions.
    rid = '28857183391689929682'
    source = originals[rid]
    fields = [(t, b'Own quest logic\r\nGoodbye' if t == 'BNAM' else
               b'\x09\x08\x07\x06' if t == 'DATA' else v) for t, v in source.fields]
    own = Record(source.kind, b''.join(sub(t, v) for t, v in fields), 17, 0x400)
    original_rows = [sentinel, dials['Greeting 5'], own]
    rewritten = build_dialogue_overrides(original_rows, groups)
    actual = [r for r in rewritten if info_id(r) == rid]
    assert len(actual) == 1
    actual = actual[0]
    assert (actual.unknown, actual.flags) == (own.unknown, own.flags)
    assert [(t, v) for t, v in actual.fields if t != 'NAME'] == [
        (t, v) for t, v in own.fields if t != 'NAME']
    assert dict(actual.fields)['NAME'] == dict(expected[rid].fields)['NAME']
    assert rewritten[0].raw == sentinel.raw and rewritten[1].raw == dials['Greeting 5'].raw
    for malformed in (groups[:-1], groups + [groups[-1]]):
        try:
            build_dialogue_overrides([sentinel], malformed)
        except ValueError:
            pass
        else:
            raise AssertionError('Incomplete/duplicate approved scope accepted')

    if args.check_installed:
        for name in ADDONS:
            if (name == 'Requiem_EN.omwaddon') != english:
                continue
            found = {}; topic = None
            for row in records(ROOT / name):
                if row.kind == b'DIAL': topic = topic_id(row)
                rid = info_id(row)
                if rid in APPAREL_NAME_SPECS:
                    assert rid not in found and topic == APPAREL_NAME_SPECS[rid]['topic']
                    assert row.raw == expected[rid].raw
                    found[rid] = row
            assert set(found) == set(APPAREL_NAME_SPECS)
assert hashes == {p: hashlib.sha256(p.read_bytes()).digest() for p in masters}
print('PASS: exact21 apparel name INFO / 11 untouched DIAL identities; RU/EN prose, hyperlinks, source precedence, non-NAME/quest/reward/Choice preservation, existing own-record merge, scoped enrollment and idempotence' + ('; all3 addons' if args.check_installed else ''))
