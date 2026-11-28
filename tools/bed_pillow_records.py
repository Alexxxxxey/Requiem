"""Pure native-record application of the shared integrated-pillow plan.

Cities can reuse the authoring plan without importing mesh/NumPy tooling.
"""
from pathlib import Path
import struct
from build_ingredient_harvest_patch import Record, sub
from build_property_catalog import identity
from build_ore_placement import split_reference_fields
PROFILE=Path(__file__).resolve().parents[1]/'tools/animation_assets/furniture_study/bed_pillows_v1.json'


def patch_city_record(row, masters, cfg):
    """Apply only matching existing references; preserve the optional plugin's masters.

    Shared by the standalone pillow builder and Cities generator, so rebuilding
    Cities cannot restore the loose pillows on its moved/authored beds.
    """
    if row.kind != b'CELL':return row
    removed={p for bed in cfg['placements'] for p in bed['pillows']}
    moves=cfg.get('preservedStockRelocations',{})
    reversed_beds={p['ref']:p['record'] for p in cfg['placements'] if p.get('headYaw')}
    header,blocks=split_reference_fields(row.fields);out=[]
    for fields in blocks:
        if fields[0][0]!='FRMR':out.extend(fields);continue
        refid=identity(struct.unpack('<I',fields[0][1])[0],masters,'Requiem_Cities.omwaddon')
        if refid in removed:
            fields=[fields[0],('NAME',dict(fields)['NAME']),('DELE',bytes(4))]
        elif refid in moves:
            fields=[(k,struct.pack('<6f',*moves[refid]) if k=='DATA' else v)for k,v in fields]
        elif refid in reversed_beds:
            # Current Cities beds all use their source head end. Fail closed
            # if a future layout adds a reversed bed requiring an ACTI clone.
            raise ValueError('Cities reversed bed needs an explicit record: '+refid)
        out.extend(fields)
    return Record(row.kind,b''.join(sub(k,v)for k,v in header+out),row.unknown,row.flags)

