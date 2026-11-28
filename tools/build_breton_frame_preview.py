"""Restore the optional Breton V4 trial NPC to the shared Robert body, retaining its record IDs."""
import argparse
import struct
from pathlib import Path
from tempfile import TemporaryDirectory

from build_ingredient_harvest_patch import Record, header_count, records, sub, zstring

ROOT = Path(__file__).resolve().parents[1]

DATA = ROOT / 'optional/requiem_visuals'
ADDON = DATA / 'RequiemBretonV4Preview.omwaddon'
RACE = 'req_br_frame_v1'


def replace_fields(record, changes):
    payload = b''.join(sub(k, changes.get(k, v)) for k, v in record.fields)
    return Record(record.kind, payload, record.unknown, record.flags)


def build(master):
    header, *existing = records(ADDON)
    head = next(r for r in existing if r.rid == 'req_mpfb_br_f_fit_b4')
    baseline = next(r for r in existing if r.rid == 'req_preview_breton_v4')
    race = next(r for r in records(master) if r.kind == b'RACE' and r.rid == 'breton')
    race_data = bytearray(dict(race.fields)['RADT'])
    flags, = struct.unpack_from('<I', race_data, 136)
    struct.pack_into('<I', race_data, 136, flags & ~1)
    # Use the Breton appearance and skeleton. The comparison race is NPC-only.
    extra = [replace_fields(race, {'NAME': zstring(RACE), 'RADT': race_data})]
    for part in records(DATA / 'RequiemVisuals.omwaddon'):
        if part.kind != b'BODY' or not part.rid.startswith('b_n_breton_f_'):
            continue
        changes = {'NAME': zstring(part.rid.replace('b_n_breton_', 'b_n_' + RACE + '_')),
                   'FNAM': zstring(RACE)}
        extra.append(replace_fields(part, changes))
    head_id = 'req_br_frame_v1_head'
    extra.append(replace_fields(head, {'NAME': zstring(head_id), 'FNAM': zstring(RACE)}))
    extra.append(replace_fields(baseline, {
        'NAME': zstring('req_breton_frame_v1'),
        'RNAM': zstring(RACE), 'BNAM': zstring(head_id)}))
    generated_ids = {(r.kind, r.rid) for r in extra}
    assert len(generated_ids) == len(extra) == 15
    retained = [r for r in existing if (r.kind, r.rid) not in generated_ids]
    content = retained + extra
    addon_bytes = header_count(header, len(content)).raw + b''.join(r.raw for r in content)
    with TemporaryDirectory(dir=DATA) as tmp:
        plugin = Path(tmp) / ADDON.name
        plugin.write_bytes(addon_bytes)
        assert len(list(records(plugin))) == len(content) + 1
        plugin.replace(ADDON)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('master', type=Path, help='Original Morrowind.esm')
    build(parser.parse_args().master)
