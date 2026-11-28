"""Give the two reviewed Pelagiad beds their personal owners in each Requiem addon."""
import argparse
from pathlib import Path
import struct

from build_ingredient_harvest_patch import ADDONS, ROOT, Record, header_count, records, sub
from build_ore_placement import split_reference_fields
from build_property_catalog import config_files

CELL = 'pelagiad, fort pelagiad'
OWNERS = {0x00594d: 'angoril', 0x043928: 'ygfa'}


def cell_fields(master):
    for row in records(master):
        if row.kind!=b'CELL':continue
        fields=row.fields
        if fields[0][1].rstrip(b'\0').lower()!=CELL.encode():continue
        header,blocks=split_reference_fields(fields)
        wanted={}
        for block in blocks:
            number=struct.unpack('<I',block[0][1])[0]
            if number not in OWNERS:continue
            data=dict(block)
            assert data['CNAM'].rstrip(b'\0').lower()==b'imperial legion' and 'ANAM' not in data
            wanted[number]=block
        assert set(wanted)==set(OWNERS)
        return [(k,v) for k,v in header if k!='NAM0'],wanted
    raise ValueError('Missing Fort Pelagiad')


def patch(original,source):
    header,beds=source
    masters=[v.rstrip(b'\0').lower() for k,v in original[0].fields if k=='MAST']
    parent=(1+masters.index(b'morrowind.esm'))<<24
    wanted={}
    for i,block in beds.items():
        fields=[('FRMR',struct.pack('<I',parent+i))]
        for k,v in block[1:]:
            if k=='CNAM':fields.append(('ANAM',OWNERS[i].encode()+b'\0'))
            elif k not in ('INDX','NAM0'):fields.append((k,v))
        wanted[parent+i]=fields
    rows=list(original[1:])
    pos=next((i for i,r in enumerate(rows) if r.kind==b'CELL' and r.fields[0][1].rstrip(b'\0').lower()==CELL.encode()),None)
    prior=rows[pos] if pos is not None else Record(b'CELL',b'')
    blocks=[]
    if pos is not None:
        header,blocks=split_reference_fields(prior.fields)
    for i,block in enumerate(blocks):
        number=struct.unpack('<I',block[0][1])[0]
        if number in wanted:
            # Do not replace unrelated edits to an already-overridden placement.
            if block!=wanted.pop(number):raise ValueError(f'Conflicting existing bed override {number:x}')
    fields=header+[field for block in [*blocks,*wanted.values()] for field in block]
    cell=Record(b'CELL',b''.join(sub(k,v) for k,v in fields),prior.unknown,prior.flags)
    if pos is None:rows.insert(next((i for i,r in enumerate(rows) if r.kind==b'DIAL'),len(rows)),cell)
    else:rows[pos]=cell
    return header_count(original[0],len(rows)).raw+b''.join(r.raw for r in rows)


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check',action='store_true')
    parser.add_argument('--master',type=Path)
    args=parser.parse_args()
    master=args.master
    if master is None:
        paths,_=config_files(Path.home()/'Library/Preferences/openmw/openmw.cfg')
        master=next(p for p in paths if p.name.lower()=='morrowind.esm')
    if master.name.lower()!='morrowind.esm':parser.error('Expected Morrowind.esm')
    source=cell_fields(master)
    for name in ADDONS:
        path=ROOT/name
        before=path.read_bytes()
        result=patch(list(records(path)),source)
        if result!=before:
            if args.check or path.read_bytes()!=before:raise SystemExit('Stale or concurrently edited '+name)
            path.write_bytes(result)
    print('Verified both Pelagiad bed owners in all three addons.')
