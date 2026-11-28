#!/usr/bin/env python3
"""Native sign identity/localization/ability links and narrow builder preservation."""
from pathlib import Path
import struct
import tempfile
from build_birthsign_records import ROOT, ADDONS, catalogue, localized, build
from build_ingredient_harvest_patch import Record, records, sub


def main():
    catalog = catalogue()
    keys = {(b'BSGN', r['id']) for r in catalog} | {(b'SPEL', r['spell']) for r in catalog}
    for name in ADDONS:
        current = list(records(ROOT / name))
        rows = localized('en' if name == 'Requiem_EN.omwaddon' else 'ru', catalog)
        assert build(current, rows) == (ROOT / name).read_bytes(), name
        owned = [r for r in current[1:] if r.kind in (b'BSGN', b'SPEL') and (r.kind, r.rid) in keys]
        assert len(owned) == 26
        for row in rows:
            record = next(r for r in owned if r.kind == b'BSGN' and r.rid == row['id'])
            fields = dict(record.fields)
            assert fields['TNAM'].rstrip(b'\0').decode() == row['texture']
            assert fields['DESC'].rstrip(b'\0').decode('cp1251') == row['text']
            assert '{' not in row['text'] and '}' not in row['text']
            assert [(t, v.rstrip(b'\0').decode()) for t, v in record.fields if t == 'NPCS'] == [('NPCS', row['spell'])]
            spell = next(r for r in owned if r.kind == b'SPEL' and r.rid == row['spell'])
            assert struct.unpack('<3i', dict(spell.fields)['SPDT']) == (1, 0, 0)
            assert [struct.unpack('<Hbb5i', value) for tag, value in spell.fields if tag == 'ENAM'] == [(81, -1, -1, 0, 0, 0, 0, 0)]
        # A foreign sign/spell and unrelated record must survive byte for byte,
        # including flags and field order. An old native spell is not deleted.
        foreign = [Record(kind, sub('NAME', rid) + sub('FNAM', b'preserve\0'), 17, 0x400)
                   for kind, rid in [(b'BSGN', b'foreign-sign\0'), (b'SPEL', b'wombburn\0'), (b'MISC', b'foreign-item\0')]]
        source = [current[0]] + foreign + owned
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / 'test.omwaddon'
            output.write_bytes(build(source, rows))
            result = list(records(output))
            assert [r.raw for r in result[1:4]] == [r.raw for r in foreign]
            assert len(result) == 30 and build(result, rows) == output.read_bytes()
    print('PASS: all native13/26 RU/EN identities, textures, descriptions, one ability each, inert placeholders and byte-preserving/idempotent builder')


if __name__ == '__main__':
    main()
