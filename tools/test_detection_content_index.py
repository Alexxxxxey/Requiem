"""Active-order overrides/deletions, organic-only, nested lists and chance-none."""
import struct
import tempfile
from pathlib import Path
from build_detection_content_index import build


def sub(tag, value):
    return tag + struct.pack('<I', len(value)) + value


def record(kind, rid, *fields):
    data = sub(b'NAME', rid.encode() + b'\0') + b''.join(sub(k, v) for k, v in fields)
    return kind + struct.pack('<III', len(data), 0, 0) + data


def container(rid, item, organic=True):
    return record(b'CONT', rid, (b'FLAG', struct.pack('<I', 9 if organic else 8)),
                  (b'NPCO', struct.pack('<i', 1) + item.encode().ljust(32, b'\0')))


with tempfile.TemporaryDirectory() as d:
    d = Path(d)
    (d/'base.esm').write_bytes(container('vein', 'outer') + container('chest', 'ore', False)
        + container('deleted', 'ore') + container('changed', 'ingredient')
        + record(b'LEVI', 'outer', (b'INAM', b'inner\0'))
        + record(b'LEVI', 'inner', (b'INAM', b'ore\0'))
        + container('empty_list_source', 'nothing')
        + record(b'LEVI', 'nothing', (b'NNAM', b'\x64'), (b'INAM', b'ore\0')))
    (d/'patch.esp').write_bytes(record(b'CONT', 'deleted', (b'DELE', b'\0'*4))
        + container('changed', 'ore') + container('vein', 'inner'))
    (d/'openmw.cfg').write_text(f'data="{d}"\ncontent=base.esm\ncontent=patch.esp\n')
    containers, lists, _ = build(d/'openmw.cfg')
    assert containers['vein'] == ['inner'] and containers['changed'] == ['ore']
    assert 'chest' not in containers and 'deleted' not in containers
    assert lists['inner'] == ['ore'] and lists['nothing'] == [] and 'outer' not in lists
print('PASS: active load order, deleted overrides, organic-only index, nested list pruning, 100% chance-none')
