#!/usr/bin/env python3
"""Compile the central native air-control settings into Requiem's own addon."""
import argparse
import json
from pathlib import Path
import struct
import tempfile

from build_ingredient_harvest_patch import Record, header_count, records, sub
from check_project import library_runner

ROOT = Path(__file__).resolve().parents[1]
IDS = {'fJumpMoveBase': 'base', 'fJumpMoveMult': 'acrobaticsMultiplier'}


def balance_values(root=ROOT):
    with tempfile.TemporaryDirectory(prefix='requiem-air-control-') as directory:
        output = Path(directory)/'values.txt'
        script = Path(directory)/'export.lua'
        script.write_text("local c=dofile(%s).movement.nativeAirControl\n"
                          "local f=assert(io.open(%s,'w'))\n"
                          "f:write(c.base,'\\n',c.acrobaticsMultiplier,'\\n');f:close()\n" % (
                              json.dumps(str(root/'scripts/Requiem/balance_config.lua')),
                              json.dumps(str(output))))
        library_runner()(script, True)
        values = dict(zip(IDS, map(float, output.read_text().splitlines())))
        assert len(values) == 2 and all(0 <= n <= 1 for n in values.values())
        return values


def compile_addon(path, values):
    original = list(records(path))
    remaining, found = [], set()
    for record in original[1:]:
        rid = record.rid.lower() if record.kind == b'GMST' else ''
        target = next((key for key in values if key.lower() == rid), None)
        if target:
            assert target not in found, target
            found.add(target)
            fields = record.fields
            assert sum(tag == 'FLTV' for tag, _ in fields) == 1
            record = Record(record.kind, b''.join(sub(tag, struct.pack('<f', values[target])
                if tag == 'FLTV' else value) for tag, value in fields), record.unknown, record.flags)
        remaining.append(record)
    for target, value in values.items():
        if target not in found:
            remaining.append(Record(b'GMST', sub('NAME', target.encode()+b'\0')+
                                    sub('FLTV', struct.pack('<f', value))))
    header = header_count(original[0], len(remaining))
    return header.raw+b''.join(record.raw for record in remaining)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    values = balance_values()
    # The localized addons contain no air-control overrides. Do not duplicate
    # numerical policy into the RU/EN display layers.
    for name in ('Requiem_RU.omwaddon', 'Requiem_EN.omwaddon'):
        assert not any(r.kind == b'GMST' and r.rid in {s.lower() for s in IDS}
                       for r in records(ROOT/name)), name
    path = ROOT/'Requiem.omwaddon'
    result = compile_addon(path, values)
    if args.check:
        assert path.read_bytes() == result, 'Native air-control records need rebuilding'
    else:
        path.write_bytes(result)
    print(json.dumps({'nativeAirControl': values, 'check': args.check}))


if __name__ == '__main__':
    main()
