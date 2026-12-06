"""Place personal enchanting workstations in the native paid enchanters' shops."""
import struct

from build_ore_placement import cstring, record, split_reference_fields
from build_property_catalog import records
from requiem_cities_mages_guild import ENCHANTING_TABLE, deleted, enchanting_station, master_ref

# Local reference, mat centre (world XYZ), yaw in radians, scale, existing table reference.
# A missing support reference adds an activatable piece of furniture.
STATIONS = {
    'tanar llervi': (0x300, 2816.0, 38.0, -581.53, 1.57080, 0.90, None),
    'llether vari': (0x302, 923.64, -32.46, -453.71, 5.37561, 0.44, 0x7c1a),
    'galbedir': (0x304, -563.60, -157.19, 67.25, 0.00000, 0.68, None),
    'folms mirel': (0x306, 733.90, 795.77, 455.35, 0.00000, 0.64, None),
    'faras thirano': (0x308, -416.22, -806.99, -65.75, 0.00000, 0.68, None),
    'galar rothan': (0x30a, 3129.95, 5440.11, 377.70, 3.08319, 0.66, 0x68af2),
    'dabienne mornardl': (0x30c, 448.73, 574.96, 126.25, 0.00000, 0.68, None),
    'maren uvaren': (0x30e, -45.46, -53.50, 190.85, 0.00000, 0.68, None),
    'barusi venim': (0x310, 4888.75, 4436.46, 14399.63, 0.00000, 0.68, None),
    'hlendrisa seleth': (0x312, 13.66, 38.48, 56.37, 0.00000, 0.68, None),
    'alenus vendu': (0x314, 4503.25, 4101.29, 15854.60, 1.60000, 0.44, 0x4c6db),
    'janand maulinie': (0x316, 152.91, 51.47, -195.77, 4.71239, 0.44, 0x348e8),
    'miun_gei': (0x318, -20.11, -285.13, -64.96, 0.00000, 0.68, None),
    'audenian valius': (0x31a, 59.36, -202.75, -69.78, 0.00000, 0.54, 0x31e24),
    'elbert nermarc': (0x31c, 53.17, 222.64, 204.90, 0.00000, 0.54, 0xb05),
}

REDORAN_TABLE = 'rqcl_enchant_redoran_table'
COMMON_TABLE = 'rqcl_enchant_common_table'
SIDE_TABLE = 'rqcl_enchant_side_table'
SELETH_MAT = 'rqcl_seleth_enchant_mat'
SELETH_TABLE = 'rqcl_seleth_enchant_table'
# Model origin to working surface of Furn_De_P_Table_02, plus clearance for the mat.
TABLETOP_OFFSET = 31.19


# Only the original smithing corner in Ald-ruhn's Mages Guild.
TANAR_FORGE = {
    0x711D: 'furn_de_forge_01', 0x7114: 'furn_anvil00', 0x7115: 'hammer_repair',
    0x7116: 'repair_prongs', 0x7117: 'misc_de_bellows10', 0x7150: 'misc_com_bucket_01',
    0x5E9C2: 'light_fire_nosmoke_128', 0x74DF8: 'flame light_64',
    0x5E9C3: 'flame light_64', 0x5E9C5: 'furn_log_01', 0x5E9C6: 'furn_log_02',
    0x5E9C7: 'furn_log_03', 0x5E9C8: 'furn_log_04', 0x7194: 'light_de_candle_07_64',
}


def tanar_workshop(refs):
    fields = []
    for index, base in TANAR_FORGE.items():
        fields.extend(deleted(master_ref(refs, index, base)))
    # Both ends of the worktop are clear of the enchanting mat.
    fields.extend(placed(0x340, 'light_com_candle_07', 2816, 105, -560.33, 0))
    fields.extend(placed(0x341, 'misc_inkwell', 2820, -32, -576.14, 0, owner='tanar llervi'))
    fields.extend(placed(0x342, 'misc_quill', 2801, -24, -581.45, .72, owner='tanar llervi'))
    return fields


def station_objects(defs, russian):
    objects = [enchanting_station(defs, russian)]
    name = cstring('Стол зачарования' if russian else 'Enchanting Table', 'cp1251')
    for base, model, gated in (
        (SIDE_TABLE, 'furn_de_p_table_02', False),
        (REDORAN_TABLE, 'furn_de_r_table_07', False),
        (COMMON_TABLE, 'furn_com_rm_table_05', False),
        (SELETH_TABLE, 'furn_de_p_table_02', True),
        (SELETH_MAT, 'ab_furn_enchantmat', True),
    ):
        fields = [('NAME', cstring(base)), ('MODL', dict(defs[model][1])['MODL']), ('FNAM', name)]
        if gated:
            # Uses the same Stronghold >= 2 condition as the resident's strongholdServices.
            fields.append(('SCRI', cstring('Strong1_Complete')))
        objects.append(record('ACTI', fields))
    return objects


def placed(index, base, x, y, z, yaw, scale=1, owner=None):
    fields = [('FRMR', struct.pack('<I', index)), ('NAME', cstring(base))]
    if scale != 1:
        fields.append(('XSCL', struct.pack('<f', scale)))
    if owner:
        fields.append(('ANAM', cstring(owner)))
    fields.append(('DATA', struct.pack('<6f', x, y, z, 0, 0, yaw)))
    return fields


def station_cells(source_masters):
    found = set()
    result = []
    for path in source_masters:
        for kind, fields, _ in records(path):
            if kind != 'CELL':
                continue
            header, refs = split_reference_fields(fields)
            if not struct.unpack('<Iii', dict(header)['DATA'])[0] & 1:
                continue
            placed_bases = {int.from_bytes(r['FRMR'], 'little'): r['NAME'].rstrip(b'\0').decode('cp1251').lower()
                            for r in map(dict, refs) if 'FRMR' in r and 'NAME' in r}
            residents = STATIONS.keys() & set(placed_bases.values())
            additions = []
            for resident in sorted(residents):
                if resident in found:
                    raise ValueError(f'Ambiguous workstation for {resident}')
                found.add(resident)
                index, x, y, z, yaw, scale, support = STATIONS[resident]
                if resident == 'tanar llervi':
                    additions.extend(tanar_workshop(refs))
                gated = resident == 'hlendrisa seleth'
                if support is None:
                    base, offset = {
                        'tanar llervi': (REDORAN_TABLE, 29.30),
                        'folms mirel': (COMMON_TABLE, 27.60),
                        'hlendrisa seleth': (SELETH_TABLE, TABLETOP_OFFSET),
                    }.get(resident, (SIDE_TABLE, TABLETOP_OFFSET))
                    additions.extend(placed(index + 1, base, x, y, z - offset, yaw))
                elif 'table' not in placed_bases.get(support, ''):
                    raise ValueError(f'Missing original work surface for {resident}')
                additions.extend(placed(index, SELETH_MAT if gated else ENCHANTING_TABLE, x, y, z, yaw, scale))
            if additions:
                result.append(record('CELL', [(k, v) for k, v in header if k != 'NAM0'] + additions))
    if found != STATIONS.keys():
        raise ValueError(f'Missing enchanters: {sorted(STATIONS.keys() - found)}')
    return result
