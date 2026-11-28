"""Hand Ahnassi's invitation move to the settlement schedule in the three owned addons."""
import argparse
from pathlib import Path
import struct

from build_guild_fences import dial, response
from build_ingredient_harvest_patch import ADDONS, ROOT, Record, header_count, records, sub
from build_property_catalog import config_files
from native_ring_dialogue import info_id, topic_id
from native_ring_scripts import script_id

HOME = "Pelagiad, Ahnassi's House"
MOVER = 'moveahnassi'
GIFT_START = '7985093320464820'
ON_ROAD = 'req_ahnassi_gift_at_home'
GIFT_TOPICS = {'ru': 'поделиться подарком', 'en': 'share a gift'}
LINES = {'ru': 'Об этом Анасси расскажет дома, дорогой друг. Пойдём.',
         'en': 'Ahnassi will tell you about that at home, dear friend. Come along.'}


def invitation_records(master):
    topic = first = gift = mover = None
    for row in records(master):
        if row.kind == b'DIAL':
            topic, first = row, None
        elif row.kind == b'INFO':
            rid = info_id(row)
            first = first or rid
            if rid == GIFT_START:
                gift = topic, first
        elif row.kind == b'SCPT' and script_id(row) == MOVER:
            fields = dict(row.fields)
            # Reuse the original StopScript instruction and End opcode in SCDT too.
            stop = b'\x1c\x10\x0bMoveAhnassi'
            bytecode = fields['SCDT']
            if not bytecode.endswith(stop + b'\x09\x01\x09\x01\x01\x01'):
                raise ValueError('Unrecognized original MoveAhnassi bytecode')
            code = stop + bytecode[-2:]
            header = fields['SCHD'][:32] + struct.pack('<5I', 0, 0, 0, len(code), 0)
            source = b'Begin MoveAhnassi\r\nStopScript MoveAhnassi\r\nEnd MoveAhnassi\r\n'
            mover = Record(b'SCPT', sub('SCHD', header) + sub('SCDT', code) + sub('SCTX', source))
    if not (gift and mover) or topic_id(gift[0]).lower() not in GIFT_TOPICS.values():
        raise ValueError('Missing original invitation mover or gift topic')
    return mover, gift[1]


def patch(original, mover, first, language):
    # An outside response ahead of the original tree also prevents falling
    # through to gifts/rewards from earlier quest stages during this walk.
    road = response(ON_ROAD, LINES[language], speaker='ahnassi', next_id=first,
                    filters=[('4JX0Romance_Ahnassi', 80), ('BLX0' + HOME, 0)])
    topic = GIFT_TOPICS[language]
    rows = []
    have_mover = have_road = False
    for row in original[1:]:
        if script_id(row) == MOVER:
            if not have_mover:
                rows.append(mover)
                have_mover = True
            continue
        if info_id(row) == ON_ROAD:
            continue
        rows.append(row)
        if not have_road and row.kind == b'DIAL' and topic_id(row).lower() == topic:
            rows.append(road)
            have_road = True
    if not have_road:
        rows.extend([dial(topic), road])
    if not have_mover:
        rows.insert(next(i for i, r in enumerate(rows) if r.kind == b'DIAL'), mover)
    return header_count(original[0], len(rows)).raw + b''.join(r.raw for r in rows)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    parser.add_argument('--master', type=Path)
    args = parser.parse_args()
    master = args.master
    if master is None:
        paths, _ = config_files(Path.home()/'Library/Preferences/openmw/openmw.cfg')
        master = next(p for p in paths if p.name.lower() == 'morrowind.esm')
    sources = invitation_records(master)
    for name in ADDONS:
        path = ROOT/name
        before = path.read_bytes()
        output = patch(list(records(path)), *sources, 'en' if '_EN.' in name else 'ru')
        if before != output:
            if args.check or path.read_bytes() != before:
                raise SystemExit('Stale or concurrently edited ' + name)
            path.write_bytes(output)
    print('Verified Ahnassi invitation mover and home dialogue in all three addons.')
