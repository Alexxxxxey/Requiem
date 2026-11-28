"""Apply the reviewed furniture placements to the existing Cities cell builders.

Only placed furnishings change. Source references, ownership, locks, scripts,
quest objects, residents and architecture retain their existing records.
Authored poses and explicit scale overrides live in
data/requiem_cities_interiors.json; no runtime Lua.
"""
import json
import struct
from pathlib import Path

from build_ore_placement import cstring, split_reference_fields
from requiem_cities_mages_guild import placement_writer, master_ref

LAYOUT = Path(__file__).with_name('data')/'requiem_cities_interiors.json'


def refine(parts, bases, key, inherited=()):
    layout=json.loads(LAYOUT.read_text())[key]
    header,refs=split_reference_fields(parts)
    changes={int(row['ref'],16):row for row in layout['changes']}
    assert len(changes)==len(layout['changes'])
    omissions={int(row['ref'],16):row for row in layout.get('omissions',[])}
    assert len(omissions)==len(layout.get('omissions',[])) and not omissions.keys()&changes.keys()
    present={int.from_bytes(dict(r)['FRMR'],'little')&0xffffff for r in refs}
    # Some native furnishings previously needed no override. Materialize only
    # those now moved, retaining the complete source reference metadata.
    for fields in inherited:
        row=dict(fields);index=int.from_bytes(row['FRMR'],'little')&0xffffff
        if index in changes and index not in present:
            name=row['NAME'].rstrip(b'\0').decode('cp1251').lower()
            refs.append(master_ref([fields],index,name));present.add(index)
    seen=set();out=list(header)
    for fields in refs:
        row=dict(fields);raw=int.from_bytes(row['FRMR'],'little');index=raw&0xffffff
        if index in omissions:
            # Explicitly remove only our own excess furnishings, never a master
            # reference or a quest/service container. No legacy-save migration.
            omission=omissions[index]
            assert raw>>24==0 and omission['reason'] and index not in seen
            assert row['NAME'].rstrip(b'\0').decode('cp1251').lower()==omission['expected']
            seen.add(index)
            continue
        edit=changes.get(index)
        if edit:
            assert 'DELE' not in row and index not in seen,(key,hex(index))
            assert row['NAME'].rstrip(b'\0').decode('cp1251').lower()==edit['expected'],(key,hex(index),row['NAME'])
            seen.add(index)
            values={'DATA':struct.pack('<6f',*edit['pose'])}
            if 'base' in edit:
                assert edit['base'] in bases
                values['NAME']=cstring(edit['base'])
            if 'scale' in edit:
                assert 0<edit['scale']<=2
                values['XSCL']=struct.pack('<f',edit['scale'])
            fields=[(t,values.get(t,v)) for t,v in fields]
            for t,v in values.items():
                if t not in row:
                    fields.insert(next(n for n,(tag,_) in enumerate(fields) if tag=='DATA'),(t,v))
        out.extend(fields)
    assert seen==changes.keys()|omissions.keys(),(key,'missing refit references',(changes.keys()|omissions.keys())-seen)
    put=placement_writer(out,bases)
    existing={int.from_bytes(dict(r)['FRMR'],'little') for r in refs}
    for row in layout['additions']:
        index=int(row['ref'],16)
        assert index not in existing,(key,'duplicate new reference',hex(index))
        existing.add(index)
        put(index,(row['base'],*row['position'],row.get('yaw',0)),row.get('owner'),
            pitch=row.get('pitch',0),roll=row.get('roll',0),scale=row.get('scale',1))
    return out
