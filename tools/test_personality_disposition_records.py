"""Check the exact owned native formula switch and unrelated byte preservation."""
import struct

from build_personality_disposition import ADDONS, ROOT, SETTING, build, multiplier
from build_ingredient_harvest_patch import Record, records, sub


def main():
    value = multiplier()
    for name in ADDONS:
        original = list(records(ROOT / name))
        assert build(original, value) == (ROOT / name).read_bytes(), name
        owned = [r for r in original if r.kind == b'GMST' and r.rid == SETTING.lower()]
        assert len(owned) == 1
        assert struct.unpack('<f', dict(owned[0].fields)['FLTV']) == (0,)
        # Replace one stale GMST; preserve every other record and header metadata.
        stale = Record(b'GMST', sub('NAME', SETTING.encode() + b'\0') + sub('FLTV', struct.pack('<f', .5)))
        foreign = Record(b'GMST', sub('NAME', b'fDispRaceMod\0') + sub('FLTV', struct.pack('<f', 5)), 17, 0x400)
        sample = [original[0], stale, foreign, original[-2]]
        compiled = build(sample, value)
        assert foreign.raw in compiled and original[-2].raw in compiled
        assert stale.raw not in compiled and compiled.endswith(owned[0].raw)
    print('PASS: all3 native GMSTs, central config, idempotent switch and unrelated record preservation')


if __name__ == '__main__':
    main()
