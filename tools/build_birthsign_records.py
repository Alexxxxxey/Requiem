#!/usr/bin/env python3
"""Own BSGN overrides and ability declarations; LOAD fills the actual effects.

OpenMW's LOAD API cannot write BSGN. Keep native IDs and textures, replace only
the thirteen sign records and our own ability declarations in Requiem addons.
All balance and localized descriptions come from the live Lua catalogue/YAML.
"""
import argparse
import json
from pathlib import Path
import re
import struct
import tempfile

from build_ingredient_harvest_patch import Record, records, sub, header_count
from check_project import library_runner

ROOT = Path(__file__).resolve().parents[1]
ADDONS = ('Requiem.omwaddon', 'Requiem_RU.omwaddon', 'Requiem_EN.omwaddon')


def catalogue():
    with tempfile.TemporaryDirectory(prefix='requiem-birthsigns-') as directory:
        output = Path(directory) / 'signs.tsv'
        script = Path(directory) / 'export.lua'
        script.write_text('local f=assert(io.open(%s,"w"))\n'
                          'for _,r in ipairs(require("scripts.Requiem.birthsign_catalog").all()) do\n'
                          ' local p={};for k,v in pairs(r.params) do p[#p+1]=k.."="..tostring(v) end;table.sort(p)\n'
                          ' f:write(r.id,"\\t",r.spellId,"\\t",r.texture,"\\t",r.nameKey,"\\t",r.descriptionKey,"\\t",table.concat(p,";"),"\\n")\n'
                          'end\nf:close()\n' % json.dumps(str(output)))
        library_runner()(script, True)
        rows = []
        for line in output.read_text().splitlines():
            rid, spell, texture, name, description, params = line.split('\t')
            rows.append(dict(id=rid, spell=spell, texture=texture, name=name,
                             description=description, params=dict(p.split('=') for p in params.split(';'))))
        assert len(rows) == 13 and len({r['id'] for r in rows}) == 13
        return rows


def localized(language, rows):
    text = (ROOT / 'l10n/Requiem' / (language + '.yaml')).read_text()
    values = {key: json.loads(value) for key, value in re.findall(r'^(Birthsign_\w+): (.+)$', text, re.M)}
    result = []
    for row in rows:
        description = re.sub(r'{(\w+)}', lambda m: row['params'][m[1]], values[row['description']])
        result.append(dict(row, title=values[row['name']], text=description))
    return result


def owned_records(rows):
    def z(text): return text.encode('cp1251') + b'\0'
    result = []
    for row in rows:
        assert len(row['spell'].encode('ascii')) < 32
        result.append(Record(b'BSGN', b''.join([
            sub('NAME', z(row['id'])), sub('FNAM', z(row['title'])),
            sub('TNAM', z(row['texture'])), sub('DESC', z(row['text'])),
            sub('NPCS', row['spell'].encode('ascii').ljust(32, b'\0')),
        ])))
        # Declared before LOAD; no native multiplier, daily power or stale payload.
        # Native Fortify Magicka zero is inert; content.lua replaces the whole list.
        result.append(Record(b'SPEL', b''.join([
            sub('NAME', z(row['spell'])), sub('FNAM', z(row['title'])),
            sub('SPDT', struct.pack('<3i', 1, 0, 0)),
            sub('ENAM', struct.pack('<Hbb5i', 81, -1, -1, 0, 0, 0, 0, 0)),
        ])))
    return result


def build(original, rows):
    assert original[0].kind == b'TES3'
    own = owned_records(rows)
    keys = {(r.kind, r.rid) for r in own}
    retained = [r for r in original[1:] if r.kind not in (b'BSGN', b'SPEL') or (r.kind, r.rid) not in keys]
    return header_count(original[0], len(retained) + len(own)).raw + b''.join(r.raw for r in retained + own)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    rows = catalogue()
    for name in ADDONS:
        path = ROOT / name
        before = path.read_bytes()
        result = build(list(records(path)), localized('en' if name == 'Requiem_EN.omwaddon' else 'ru', rows))
        if args.check:
            assert before == result, f'Stale birthsign records: {name}'
        else:
            # Read/transform/write each current file without retaining a stale
            # snapshot across unrelated work on the other language addons.
            assert path.read_bytes() == before, f'Concurrent edit: {name}'
            path.write_bytes(result)
    print('PASS: 13 native signs and ability declarations in all three addons' if args.check else 'Built 13 birthsigns in all three addons')


if __name__ == '__main__':
    main()
