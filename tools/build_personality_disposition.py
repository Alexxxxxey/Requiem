"""Disable only native linear Personality disposition in the owned addons.

The existing derived attribute owner supplies the new root contribution through
the public actor API. Masters, other records and third-party mods stay untouched.
"""
import argparse
import json
from pathlib import Path
import struct
import tempfile

from build_ingredient_harvest_patch import Record, records, sub, header_count
from check_project import ROOT, library_runner

ADDONS = ('Requiem.omwaddon', 'Requiem_RU.omwaddon', 'Requiem_EN.omwaddon')
SETTING = 'fDispPersonalityMult'


def multiplier():
    with tempfile.TemporaryDirectory(prefix='requiem-personality-') as directory:
        target = Path(directory) / 'multiplier'
        script = Path(directory) / 'export.lua'
        script.write_text('local f=assert(io.open(%s,"w"))\n'
                          'f:write(require("scripts.Requiem.balance_config").derivedAttributes'
                          '.personality.nativeDispositionMultiplier)\nf:close()\n'
                          % json.dumps(str(target)))
        library_runner()(script, True)
        value = float(target.read_text())
        assert value == 0, 'The root term replaces, rather than adds to, native linear scaling'
        return value


def build(original, value):
    own = Record(b'GMST', sub('NAME', SETTING.encode('ascii') + b'\0')
                 + sub('FLTV', struct.pack('<f', value)))
    kept = [r for r in original[1:] if not (r.kind == b'GMST' and r.rid == SETTING.lower())]
    return header_count(original[0], len(kept) + 1).raw + b''.join(r.raw for r in kept + [own])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    value = multiplier()
    for name in ADDONS:
        path = ROOT / name
        compiled = build(list(records(path)), value)
        if args.check:
            assert compiled == path.read_bytes(), name
        else:
            path.write_bytes(compiled)
    print('PASS: owned Personality GMST ' + ('verified' if args.check else 'built') + ' in all3 addons')


if __name__ == '__main__':
    main()
