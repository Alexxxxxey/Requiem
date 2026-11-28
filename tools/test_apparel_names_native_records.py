#!/usr/bin/env python3
"""Reviewed bilingual apparel names through the shared native CLOT writer.

Names-only transformations must preserve all prices, links, effects, scripts,
flags, body groups and unrelated records. Real addon checks use temporary
outputs unless --check-installed is explicitly requested.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import tempfile

from build_ingredient_harvest_patch import Record, header_count, one, records, sub
from build_staff_records import (ADDONS, ROOT, SOURCE, build, build_apparel_overrides,
                                read_apparel_names, read_apparel_price_sources,
                                read_apparel_values, validate_apparel_names)
from test_apparel_enchantment_removal import clothing, with_fields


# Independently reviewed scope; adding other records requires a new decision.
APPROVED_IDS = {
    "amulet of balyna's antidote", 'amulet of divine intervention',
    'amulet of far silence', 'amulet of frost', 'amulet of infectious charm',
    'amulet of levitating', 'amulet of locking', 'amulet of opening',
    'amulet of shades', 'amulet of silence', 'amulet of slowfalling',
    'amulet_gem_feeding', 'artifact_amulet of heartfire',
    'artifact_amulet of heartheal', 'artifact_amulet of heartrime',
    'artifact_amulet of heartthrum', 'clench charm', 'doze charm',
    'fuddle charm', 'ghost charm', 'graveward amulet', 'gripes charm',
    'hex charm', 'light amulet', 'sanguineamuletenterprise', 'silence charm',
    'sleep amulet', 'soulpinch charm', 'stumble charm', 'woe charm',
    'belt of feet of notorgo', 'belt of free action', 'black_blindfold_glove',
    "adusamsi's_ring", 'blind ring', 'cruel flamebolt ring',
    'cruel shardbolt ring', 'cruel sparkbolt ring', 'cruel viperbolt ring',
    'detect_enchantment_ring', 'dire flamebolt ring', 'dire shardbolt ring',
    'dire sparkbolt ring', 'dire viperbolt ring', "fenrick's doorjam ring",
    'flamebolt ring', 'ring of exhaustion', 'ring of fire storm',
    'ring of fireball', 'ring of fireballs', 'ring of firefist',
    'ring of fleabite', 'ring of ice bolts', 'ring of ice storm',
    'ring of icegrip', 'ring of lightning bolt', 'ring of lightning storm',
    "ring of medusa's gaze", 'ring of night-eye', 'ring of nullification',
    'ring of poisonblooms', 'ring of shockballs', 'ring of shocking touch',
    'ring of stormhand', 'ring of toxic cloud', "ring of wizard's fire",
    'ring of wounds', 'ring_keley', 'shardbolt ring', 'sparkbolt ring',
    'spiritstrike ring', 'viperbolt ring', 'wild sty ring', 'flamemirror robe',
    'frostmirror robe', 'poisonmirror robe', 'robe of burdens',
    'shockmirror robe', 'restoration_shirt',
}


def denied(fn):
    try:
        fn()
    except ValueError:
        return
    raise AssertionError('invalid apparel name/source accepted')


def encoded(name, english):
    return name['en' if english else 'ru'].encode('ascii' if english else 'cp1251') + b'\0'


def only_name(before, after, name, english):
    assert (before.kind, before.rid, before.unknown, before.flags) == (
        after.kind, after.rid, after.unknown, after.flags)
    assert [(t, v) for t, v in before.fields if t != 'FNAM'] == [
        (t, v) for t, v in after.fields if t != 'FNAM'], before.rid
    assert one(after.fields, 'FNAM') == encoded(name, english), before.rid
    assert [t for t, _ in before.fields] == [t for t, _ in after.fields], before.rid


def synthetic_guards():
    rid = 'restoration_shirt'
    name = {'ru': 'Простая рубашка', 'en': 'Plain Shirt'}
    source = clothing(rid, 2, 'vigor_en', localized=True)
    own = clothing(rid, 2, 'private_own_en', localized=True, unknown=91, flags=0x2000)
    unrelated = clothing('other_shirt', 2, 'vigor_en', localized=True)
    same_id_weapon = Record(b'WEAP', sub('NAME', rid.encode() + b'\0') + sub('WPDT', bytes(32)))
    # No explicit names preserves the previous strict contract and own FNAM.
    assert build_apparel_overrides([own], {})[0].raw == own.raw
    for english in (False, True):
        options = dict(english=english, names={rid: name}, name_sources={rid: source})
        result = build_apparel_overrides([unrelated, own, same_id_weapon], {}, **options)
        assert result[0].raw == unrelated.raw and result[2].raw == same_id_weapon.raw
        only_name(own, result[1], name, english)
        assert [r.raw for r in build_apparel_overrides(result, {}, **options)] == [r.raw for r in result]
        added = build_apparel_overrides([unrelated], {}, **options)
        assert added[0].raw == unrelated.raw and len(added) == 2
        only_name(source, added[1], name, english)
        # The same shared writer may change an explicitly enrolled ENAM/value
        # together with FNAM, while every other field still remains intact.
        combined = build_apparel_overrides([own], {rid: source}, english,
                    values={rid: 321}, value_sources={rid: source}, names={rid: name})[0]
        expected = with_fields(own, [(t, (v[:8] + struct.pack('<H', 321) + v[10:])
                    if t == 'CTDT' else v) for t, v in own.fields if t != 'ENAM'])
        only_name(expected, combined, name, english)
    for bad in ([], None, 1, True):
        denied(lambda b=bad: validate_apparel_names(b))
    for bad_id in ('', 'Restoration_shirt', ' restoration_shirt', 'restoration_shirt ', 'a\nb', 5):
        denied(lambda r=bad_id: validate_apparel_names({r: name}))
    for bad_name in ({'ru': 'Рубашка'}, {'en': 'Shirt'}, {'ru': 'Рубашка', 'en': 'Shirt', 'other': ''},
                     {'ru': '', 'en': 'Shirt'}, {'ru': ' Рубашка', 'en': 'Shirt'},
                     {'ru': 'Рубашка\0', 'en': 'Shirt'}, {'ru': 'Рубашка', 'en': 'Shirt\n'},
                     {'ru': 'Рубашка', 'en': 'Рубашка'}, {'ru': '\U0001f31f', 'en': 'Shirt'},
                     {'ru': 1, 'en': 'Shirt'}):
        denied(lambda n=bad_name: validate_apparel_names({rid: n}))
    denied(lambda: validate_apparel_names({rid: name}, {'other'}))
    denied(lambda: build_apparel_overrides([], {}, names={rid: name}))
    denied(lambda: build_apparel_overrides([], {}, names={}, name_sources={rid: source}))
    denied(lambda: build_apparel_overrides([own, own], {}, names={rid: name}, name_sources={rid: source}))
    for bad in (with_fields(source, source.fields, kind=b'WEAP'),
                with_fields(source, source.fields, flags=0x20),
                with_fields(source, source.fields + [('DELE', bytes(4))]),
                clothing(rid, 10, 'vigor_en')):
        denied(lambda s=bad: build_apparel_overrides([], {}, names={rid: name}, name_sources={rid: s}))
    for bad in (with_fields(own, [(t, v) for t, v in own.fields if t != 'FNAM']),
                with_fields(own, own.fields + [('FNAM', b'duplicate\0')])):
        denied(lambda s=bad: build_apparel_overrides([s], {}, names={rid: name}, name_sources={rid: source}))
    with tempfile.TemporaryDirectory(prefix='requiem-name-schema-') as directory:
        root = Path(directory)
        (root / 'tools').mkdir()
        path = root / 'tools/apparel_names.json'
        for payload in ('{}', '{"schemaVersion":true,"names":{}}',
                        '{"schemaVersion":1,"names":{},"unexpected":1}',
                        '{"schemaVersion":1,"names":{},"names":{}}',
                        '{"schemaVersion":1,"names":{"a":{"ru":"x","en":"x","en":"y"}}}'):
            path.write_text(payload)
            denied(lambda: read_apparel_names(root))
        path.write_text(json.dumps({'schemaVersion': 1, 'names': {rid: name}}))
        assert read_apparel_names(root) == {rid: name}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check-installed', action='store_true')
    args = parser.parse_args()
    synthetic_guards()
    names = read_apparel_names()
    assert len(APPROVED_IDS) == 79 and set(names) == APPROVED_IDS
    assert 'amulet of domination' not in names, 'user explicitly retained Amulet of Domination'
    assert 'sanguinebeltstolidarmor' not in names, 'quest/topic name must remain intact'
    assert names['ring of night-eye'] == {'ru': 'Кольцо иллюзиониста', 'en': "Illusionist's Ring"}
    assert names['restoration_shirt'] == {'ru': 'Простая рубашка', 'en': 'Plain Shirt'}
    prices = read_apparel_values()
    source = read_apparel_price_sources(SOURCE, prices)
    validate_apparel_names(names, source)
    name_source = {rid: source[rid] for rid in names}
    protected = [SOURCE, SOURCE.with_name('Tribunal.esm'), SOURCE.with_name('Bloodmoon.esm')]
    protected += [ROOT / n for n in ADDONS] + [ROOT / 'scripts/Requiem/balance_config.lua']
    hashes = {p: hashlib.sha256(p.read_bytes()).digest() for p in protected}
    with tempfile.TemporaryDirectory(prefix='requiem-apparel-names-') as directory:
        for name in ADDONS:
            path = ROOT / name
            original = list(records(path))
            old = {r.rid: r for r in original if r.kind == b'CLOT' and r.rid in names}
            assert set(old) == set(names), name + ': missing reviewed CLOT override'
            english = name == 'Requiem_EN.omwaddon'
            if args.check_installed:
                for rid, row in old.items():
                    assert one(row.fields, 'FNAM') == encoded(names[rid], english), (name, rid)
            options = dict(english=english, apparel_names=names, apparel_name_sources=name_source)
            result = build(path, {}, {}, **options)
            temporary = Path(directory) / name
            temporary.write_bytes(result)
            parsed = list(records(temporary))
            assert len(parsed) == len(original)
            assert struct.unpack_from('<I', one(parsed[0].fields, 'HEDR'), 296)[0] == len(parsed) - 1
            for before, after in zip(original[1:], parsed[1:]):
                if before.kind == b'CLOT' and before.rid in names:
                    only_name(before, after, names[before.rid], english)
                else:
                    assert before.raw == after.raw, 'unapproved record changed'
            preserved = next(r for r in parsed if r.kind == b'CLOT' and r.rid == 'amulet of domination')
            expected = 'Amulet of Domination' if english else 'Амулет господства'
            assert one(preserved.fields, 'FNAM') == expected.encode('ascii' if english else 'cp1251') + b'\0'
            assert build(temporary, {}, {}, **options) == result
    assert {p: hashlib.sha256(p.read_bytes()).digest() for p in protected} == hashes
    print('PASS: exact79 reviewed RU/EN apparel names; Amulet of Domination preserved; '
          'names-only non-FNAM/native value/ENAM/script/model/body/flags/order preservation, '
          'strict schema/scope/encoding/source/duplicate guards, shared writer and idempotence; '
          'masters/config/addons untouched'
          + ('; installed names verified' if args.check_installed else '; temporary outputs only'))


if __name__ == '__main__':
    main()
