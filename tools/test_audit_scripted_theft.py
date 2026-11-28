"""Audit actual TES3 winners, opaque sources and reference/inventory ownership."""
import hashlib
from pathlib import Path
import struct
import tempfile

from audit_scripted_theft import code_only, inspect, write_csv, TABLE_FIELDS
from build_ingredient_harvest_patch import Record, sub


def z(value):
    return value.encode('cp1251') + b'\0'


def record(kind, *fields):
    return Record(kind.encode(), b''.join(sub(tag, value) for tag, value in fields)).raw


def script(name, source=None):
    fields = [('SCHD', z(name).ljust(52, b'\0'))]
    if source is not None:
        fields.append(('SCTX', z(source)))
    return record('SCPT', *fields)


def item(kind, rid, sid='', **extra):
    return record(kind, ('NAME', z(rid)), ('FNAM', z(extra.pop('label', rid))),
                  ('SCRI', z(sid)), *[(tag, value) for tag, value in extra.items()])


masked = code_only('if OnPCEquip == 1 ; OnActivate\nMessageBox "Activate; OnActivate"\nendif')
assert 'OnPCEquip' in masked and 'OnActivate' not in masked and 'Activate' not in masked
with tempfile.TemporaryDirectory() as temporary:
    folder = Path(temporary)
    base, addon = folder / 'A.esm', folder / 'B.esp'
    reader = 'begin read\nif OnActivate == 1\nActivate\nendif\nend'
    old = 'begin equip\nOnActivate\nend'
    winner = 'begin equip\nshort OnPCEquip\nMessageBox "OnActivate" ; Activate\nend'
    book_data = struct.pack('<fiiii', 1, 10, 0, -1, 0)
    magic_data = struct.pack('<fiiii', 1, 10, 1, -1, 0)
    base.write_bytes(record('TES3') + script('read', reader) + script('equip', old) + script('opaque')
        + item('BOOK', 'note', 'read', BKDT=book_data)
        + item('MISC', 'gear', 'equip') + item('MISC', 'unknown', 'opaque')
        + item('BOOK', 'cast_scroll', BKDT=magic_data, ENAM=z('magic'))
        + item('MISC', 'retired', 'equip')
        + record('NPC_', ('NAME', z('keeper')), ('NPCO', struct.pack('<i', 1) + z('gear').ljust(32, b'\0')))
        + item('CONT', 'box', 'equip')
        + record('CELL', ('NAME', z('room')), ('DATA', struct.pack('<Iii', 1, 0, 0)),
                 ('FRMR', struct.pack('<I', 1)), ('NAME', z('note')), ('ANAM', z('keeper')), ('BNAM', z('permission')),
                 ('FRMR', struct.pack('<I', 2)), ('NAME', z('box')), ('ANAM', z('keeper'))))
    addon.write_bytes(record('TES3', ('MAST', z(base.name))) + script('equip', winner)
        + item('MISC', 'gear', 'equip', label='Winning name')
        + record('MISC', ('NAME', z('retired')), ('DELE', b'\0' * 4)))
    before = {p: p.read_bytes() for p in (base, addon)}
    summary, rows, scripts, protected, quests, containers, container_refs = inspect([base, addon], 'cp1251')
    assert summary['item_records'] == 4 and summary['scripted_item_records'] == 3
    assert summary['magic_scroll_records'] == 1
    assert summary['scripted_container_records'] == summary['protected_scripted_containers'] == 1
    assert containers[0]['record_id'] == 'box' and container_refs[0]['ref_id'] == 'a.esm:000002'
    rows = {r['record_id']: r for r in rows}
    gear = rows['gear']
    assert gear['name'] == 'Winning name' and gear['record_source'] == 'B.esp'
    assert gear['script_source'] == 'B.esp' and gear['script_sha256'] == hashlib.sha256(winner.encode()).hexdigest()
    assert gear['review_group'] == 'no_activation_candidate_untested' and gear['inventory_holders'] == 1
    assert rows['unknown']['review_group'] == 'source_unavailable'
    assert rows['note']['review_group'] == 'activation_adapter_required'
    assert len(protected) == len(quests) == 1 and protected[0]['npc_owner'] == 'keeper'
    assert quests[0]['quest_permission'] == 'permission' and quests[0]['ref_id'] == 'a.esm:000001'
    output = folder / 'empty.csv'
    write_csv(output, [], TABLE_FIELDS['quest_permissions'])
    assert output.read_text().startswith('record_id,type,name,ref_id,cell_id,quest_permission')
    assert all(p.read_bytes() == data for p, data in before.items()), 'audit rewrote a source plugin'
print('PASS: scripted-theft audit winners/deletions, lexical masking, opaque source, magic-scroll identity, refs/holders, empty tables and read-only source bytes')
