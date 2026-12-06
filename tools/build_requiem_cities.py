"""Build Requiem Cities as native, additive TES3 content from installed read-only masters."""
import argparse
import math
import json
import shutil
import tempfile
from pathlib import Path
import struct

from build_ore_placement import cstring, record, split_reference_fields
from build_property_catalog import config_files, records
from requiem_cities_bay import BAY_MESHES
from requiem_cities_mages_guild import ENCHANTING_TABLE, SHELL_BASE, SHELL_MESH, enchanting_station, guild_cell, guild_exterior, guild_guide_arrivals, guild_pathgrids, guild_quest_destination, guild_report_dialogue, stationary_tutor

import requiem_cities_fighters_guild as fighters
import requiem_cities_bent_shop as bent_shop
import requiem_cities_lucky_study as lucky
import requiem_cities_outfitter as outfitter
import requiem_cities_eight_plates as plates
import requiem_cities_council_club as council

ROOT = Path(__file__).resolve().parents[1]
PLUGIN = 'Requiem_Cities.omwaddon'
MASTERS = ('Morrowind.esm', 'Tamriel_Data.esm', 'OAAB_Data.esm')
HOME = "Balmora, Guar Keeper's Cottage"
HOME_RU = 'Балмора, дом смотрителя гуаров'
KEEPER = 'rqcity_balmora_guar_keeper'
GUAR = 'rqcity_balmora_herd_guar'
PACK = 'rqcity_balmora_pack_guar'
GRID = (-3, -2)
# The pen follows the contour. U points up the valley, V towards the mountain.
CENTER = (-20245, -8760)
ANGLE = math.atan2(3, 2)
C, S = math.cos(ANGLE), math.sin(ANGLE)


def yard(u, v):
    return CENTER[0]+C*u-S*v, CENTER[1]+S*u+C*v


WORK = yard(0, -261)
INNER_LANDING = (105, -2, -80, 0, 0, -math.pi/2)
HOUSE = yard(-618, 0)
HOUSE_YAW = -ANGLE
OUTER_DOOR = (HOUSE[0]+185*math.cos(HOUSE_YAW)-47*math.sin(HOUSE_YAW),
              HOUSE[1]-185*math.sin(HOUSE_YAW)-47*math.cos(HOUSE_YAW))
OUTER_LANDING = (OUTER_DOOR[0]+75*math.cos(HOUSE_YAW), OUTER_DOOR[1]-75*math.sin(HOUSE_YAW))


def source_data(paths):
    defs = {}
    header = terrain = landscape = exterior_refs = None
    for path in paths:
        for kind, entries, _ in records(path):
            if kind in ('STAT', 'ACTI', 'CONT', 'DOOR', 'MISC', 'INGR', 'LIGH', 'BOOK', 'CREA', 'NPC_', 'ALCH', 'APPA', 'WEAP'):
                rid = dict(entries)['NAME'].rstrip(b'\0').decode('cp1251').lower()
                defs[rid] = (kind, entries)
            elif path.name.lower() == 'morrowind.esm':
                if kind == 'CELL':
                    prefix, refs = split_reference_fields(entries)
                    flag, x, y = struct.unpack('<Iii', dict(prefix)['DATA'])
                    if not flag & 1 and (x, y) == GRID:
                        header = [(t,v) for t,v in prefix if t != 'NAM0']
                        exterior_refs = refs
                elif kind == 'LAND' and struct.unpack('<ii', dict(entries)['INTV']) == GRID:
                    landscape = entries
                    data = dict(entries)['VHGT']
                    row_start = struct.unpack_from('<f', data)[0]
                    deltas = struct.unpack_from('<4225b', data, 4)
                    terrain = []
                    for start in range(0, len(deltas), 65):
                        row_start += deltas[start]
                        row = [row_start * 8]
                        for delta in deltas[start+1:start+65]:
                            row.append(row[-1]+delta*8)
                        terrain.append(row)
    if not header or not terrain:
        raise ValueError('Missing north Balmora CELL or landscape')
    return defs, header, terrain, landscape, exterior_refs


def height(terrain, x, y):
    col, row = x/128 - GRID[0]*64, y/128 - GRID[1]*64
    i, j = math.floor(col), math.floor(row)
    if not (0 <= i < 64 and 0 <= j < 64):
        raise ValueError(f'Placement outside Balmora: {x}, {y}')
    # Interpolate within a triangle of the native alternating terrain mesh.
    u, v = col-i, row-j
    sw, se = terrain[j][i:i+2]
    nw, ne = terrain[j+1][i:i+2]
    if (i+j)%2 == 0:
        if u >= v:
            return sw+(se-sw)*u+(ne-se)*v
        return sw+(ne-nw)*u+(nw-sw)*v
    if u+v < 1:
        return sw+(se-sw)*u+(nw-sw)*v
    return ne+(nw-ne)*(1-u)+(se-ne)*(1-v)


def grade(terrain, source):
    """Feather two small working surfaces into the hill, preserving cell seams."""
    result = [row.copy() for row in terrain]
    changed = set()
    pen_z = height(terrain,*CENTER)
    hut_z = height(terrain,*HOUSE)
    for j in range(2,63):
        for i in range(2,63):
            x = GRID[0]*8192 + i*128 - CENTER[0]
            y = GRID[1]*8192 + j*128 - CENTER[1]
            u, v = x*C+y*S, -x*S+y*C
            existing = terrain[j][i]
            # A draining yard, and a smaller level foundation under the cottage.
            for du, width, depth, top in ((u,327,207,pen_z+.075*v),
                                          (u+618,236,176,hut_z)):
                outside = math.hypot(max(abs(du)-width,0),max(abs(v)-depth,0))
                if outside >= 172:
                    continue
                weight = 1-outside/172
                weight *= weight*(3-2*weight)
                correction = max(-80,min(80,top-existing))*weight
                result[j][i] = round((existing+correction)/8)*8
                if result[j][i] != existing:
                    changed.add((i,j))
                break
    fields = dict(source)
    old = fields['VHGT']
    packed = bytearray(old)
    row_start = struct.unpack_from('<f',old)[0]*8
    for j,row in enumerate(result):
        left = row_start
        for i,value in enumerate(row):
            struct.pack_into('<b',packed,4+j*65+i,round((value-left)/8))
            left = value
        row_start = row[0]
    normals = bytearray(fields['VNML'])
    for i,j in {(i+dx,j+dy) for i,j in changed for dx,dy in ((0,0),(1,0),(-1,0),(0,1),(0,-1))}:
        if not (0<i<64 and 0<j<64):
            raise ValueError('Earthwork touches cell boundary')
        dx=(result[j][i-1]-result[j][i+1])/256
        dy=(result[j-1][i]-result[j+1][i])/256
        scale=127/math.sqrt(1+dx*dx+dy*dy)
        struct.pack_into('<bbb',normals,3*(65*j+i),round(dx*scale),round(dy*scale),round(scale))
    updates = {'VHGT':bytes(packed),'VNML':bytes(normals)}
    return result, [(tag,updates.get(tag,val)) for tag,val in source]


def native_header(paths, count, description=b'Requiem Cities - Balmora'):
    meta = struct.pack('<fI32s256sI', 1.3, 0, b'Requiem', description, count)
    fields = [('HEDR', meta)]
    for path in paths:
        fields.extend([('MAST', cstring(path.name)), ('DATA', struct.pack('<Q', path.stat().st_size))])
    return record('TES3', fields)


def actors(defs, russian):
    names = ('Велас Оран', 'Домашний гуар') if russian else ('Velas Oran', 'Herd Guar')
    rows = []
    for template, rid, name, wander in [
        ('llovyn andus', KEEPER, names[0], 0), ('guar_pack', GUAR, names[1], 96),
        ('guar_pack', PACK, 'Вьючный гуар' if russian else 'Pack Guar', 96)
    ]:
        kind, source = defs[template]
        fields = []
        for tag, val in source:
            if rid == PACK and tag == 'NPCO':
                continue
            if tag in ('SCRI', 'DODT', 'DNAM', 'CNDT') or tag.startswith('AI_'):
                continue
            if tag == 'NAME':
                val = cstring(rid)
            elif tag == 'FNAM':
                val = cstring(name, 'cp1251' if russian else 'ascii')
            elif tag == 'MODL' and rid == GUAR:
                val = dict(defs['guar'][1])['MODL']
            fields.append((tag, val))
            if rid == PACK and tag == 'FNAM':
                fields.append(('SCRI',cstring('rqcity_pack_gait')))
        # Use the peaceful pack animal's native AI settings, without its cargo.
        fields.append(('AI_W', struct.pack('<hhB8sB', wander, 0, 0, b'\x00\x28\x14\x0a\x00\x00\x00\x00', 1)))
        rows.append(record(kind, fields))
    return rows


def gait_script():
    # AI Travel supplies path steering. The native flag changes just its gait.
    name = 'rqcity_pack_gait'
    variables = b'hurry\0applied\0'
    source = f"""Begin {name}
short hurry
short applied
if ( hurry != applied )
    if ( hurry == 1 )
        ForceRun
    else
        ClearForceRun
    endif
    set applied to hurry
endif
End
"""
    header = struct.pack('<32sIIIII',name.encode(),2,0,0,0,len(variables))
    return record('SCPT',[('SCHD',header),('SCVR',variables),('SCDT',b''),
                          ('SCTX',source.replace('\n','\r\n').encode())])


def pack_price():
    from check_project import library_runner
    with tempfile.TemporaryDirectory(prefix='rqcity-price-') as directory:
        lua = Path(directory)/'price.lua'
        out = Path(directory)/'price.txt'
        balance = ROOT/'scripts/Requiem/balance_config.lua'
        lua.write_text(f'local price=dofile({json.dumps(str(balance))}).packGuar.price\n'
                       'assert(price>0 and price==math.floor(price))\n'
                       f'local f=assert(io.open({json.dumps(str(out))},"w")); f:write(price); f:close()')
        library_runner()(lua,True)
        return int(out.read_text())


def sale_dialogue(russian, price):
    # The localized topic has its own display name. The language condition keeps
    # each version exclusive even when both Cities files are enabled.
    from build_guild_fences import dial, response
    language = int(russian)
    topic = 'вьючный гуар' if russian else 'pack guar'
    names = ('Беру.', 'В другой раз.') if russian else ("I'll take him.", "Another time.")
    text = [
        ('Я своего уже продал. Другого объезженного гуара у меня нет.',
         "I've already sold my pack guar. The other one isn't trained for the road."),
        ('Нет у меня больше вьючного гуара, путник.', "I have no pack guar left to sell, traveler."),
        ('Сделка честная. Твой гуар с сумами. Подойди к нему, когда захочешь уложить вещи. '
         'Если отстанет, свистни. А захочешь оставить его на месте — подойди и вели ему ждать.',
         "A fair trade. Yours is the one with the packs. Walk up to him to stow your things. "
         "Whistle if he falls behind. If you want him to stay put, walk up and tell him to wait."),
        (f'Пересчитай монеты, путник. Мне нужно {price} дрейков.', f'Count your coin, traveler. I need {price} drakes.'),
        ('Что ж, заходи, как соберёшься в дорогу.', "Come back when you're ready to travel."),
        (f'Видишь того, что с сумами? Спокойный, к дороге приучен. Отдам за {price} дрейков. Берёшь?',
         f'The one with the packs is mine to sell. Steady on the road, too. Yours for {price} drakes. Interested?'),
    ]
    choose = f'Choice "{names[0]}" 1 "{names[1]}" 2'
    filters = [[('2sX0rqcity_guar_sold',1)], [('6DX2'+PACK,0)],
               [('1500',1),('5IX3Gold_001',price)], [('1500',1)], [('1500',2)], []]
    results = [None,None,f'Player->RemoveItem "Gold_001" {price}\r\nset rqcity_guar_sold to 1',None,None,choose]
    ids = [f'rqcity_guar_{language}_{key}' for key in ('sold','dead','sale','funds','later','offer')]
    rows = [dial(topic)]
    for i,rid in enumerate(ids):
        rows.append(response(rid,text[i][0 if russian else 1],speaker=KEEPER,
            filters=[('2sX0rqcity_guar_lang',language)]+filters[i],result=results[i],
            previous=ids[i-1] if i else '',next_id=ids[i+1] if i+1<len(ids) else ''))
    return [r.raw for r in rows]


def short_global(name, value):
    return record('GLOB',[('NAME',cstring(name)),('FNAM',b's'),('FLTV',struct.pack('<f',value))])


def layout(defs, terrain):
    exterior, interior, ids = [], [], set()
    def put(cell, index, rid, pos, yaw=0, scale=1, owner=None, dest=None):
        if index in ids or rid not in defs and rid not in (PACK, GUAR, KEEPER):
            raise ValueError(f'Duplicate reference or missing base: {index}, {rid}')
        ids.add(index)
        fields = [('FRMR', struct.pack('<I',index)), ('NAME',cstring(rid))]
        if scale != 1:
            fields.append(('XSCL', struct.pack('<f',scale)))
        if owner:
            fields.append(('ANAM',cstring(owner)))
        if dest:
            dest_cell, landing = dest
            fields.append(('DODT',struct.pack('<6f',*landing)))
            if dest_cell:
                fields.append(('DNAM',cstring(dest_cell)))
        fields.append(('DATA',struct.pack('<6f',*pos,0,0,yaw)))
        cell.extend(fields)
    def outside(index, rid, x, y, dz=0, **options):
        put(exterior,index,rid,(x,y,height(terrain,x,y)+dz),**options)
    def inside(index,rid,x,y,z,**options):
        put(interior,index,rid,(x,y,z),**options)

    def in_yard(index,rid,u,v,dz=0,yaw=0,scale=1):
        outside(index,rid,*yard(u,v),dz,yaw=yaw-ANGLE,scale=scale)

    fence = 'ab_ex_defencewattle01'
    for i in range(5):
        u = -256+i*128
        in_yard(0x110+i,fence,u,192,38)
        if i != 2:
            in_yard(0x120+i,fence,u,-192,38)
    for i in range(3):
        v = -128+i*128
        in_yard(0x130+i,fence,-320,v,38,yaw=math.pi/2)
        in_yard(0x140+i,fence,320,v,38,yaw=math.pi/2)
    in_yard(0x150,'t_imp_setfarm_fencegate_01',-64,-192,38,scale=.657)
    in_yard(0x151,'ab_furn_lwbowlwater',186,-109,13,scale=2.15,yaw=.18)
    in_yard(0x152,'t_com_var_bucketwater_01',244,-113,17,yaw=-.5)
    in_yard(0x153,'t_com_setfarm_haypile_03',-184,89,1,scale=.94,yaw=.3)
    for i,(u,v,yaw) in enumerate([(-223,148,.2),(-166,146,-.15)]):
        in_yard(0x154+i,'t_com_setfarm_haybale_01',u,v,28,scale=.8,yaw=yaw)
    in_yard(0x156,'t_com_setfarm_box_01',-380,80,0,yaw=.13)
    in_yard(0x157,'ab_furn_wheelbarrow',182,-272,1,yaw=1.48)
    in_yard(0x158,'t_com_setfarm_haybale_01',-199,146,72,scale=.64,yaw=.1)
    in_yard(0x159,'t_com_setfarm_haypile_01',-195,284,0,scale=.51,yaw=-.15)
    in_yard(0x15a,'t_com_setfarm_strawheap_02',-89,109,1,scale=.64,yaw=.42)
    in_yard(0x160,PACK,-150,3,4,yaw=-.7,scale=.96)
    in_yard(0x161,GUAR,108,28,4,yaw=1.12,scale=.83)
    outside(0x101,KEEPER,*WORK,4,yaw=-ANGLE)

    door_height = height(terrain,*OUTER_DOOR)
    put(exterior,0x170,'ex_de_shack_03',(*HOUSE,door_height+7),HOUSE_YAW)
    put(exterior,0x102,'ex_de_shack_door',(*OUTER_DOOR,door_height+1.5),HOUSE_YAW+4.782,
        owner=KEEPER,dest=(HOME,INNER_LANDING))
    landing = (*OUTER_LANDING,height(terrain,*OUTER_LANDING)+3,0,0,HOUSE_YAW+math.pi/2)
    inside(0x200,'in_de_shack_03',0,0,0)
    inside(0x103,'in_de_shack_door',189.74,-48.9,-3.38,yaw=1.5*math.pi,dest=(None,landing))
    inside(0x104,'active_de_bedroll',-82,85,-84,yaw=3.28,owner=KEEPER)
    inside(0x201,'furn_de_ex_table_03',18,-125,-61.5,yaw=.10)
    inside(0x202,'furn_de_ex_stool_02',10,-66,-73.8,yaw=.27)
    inside(0x203,'misc_com_wood_cup_01',35,-121,-21.5,owner=KEEPER)
    inside(0x204,'misc_com_wood_bowl_02',-7,-132,-26.4,owner=KEEPER)
    inside(0x205,'light_de_candle_01_64',18,-141,-11.7)
    inside(0x206,'light_de_lantern_08',-9,75,104,yaw=4.71)
    inside(0x207,'com_sack_01_saltrice_10',-124,-56,-84.7,owner=KEEPER)
    inside(0x208,'t_com_setfarm_haybale_01',-117,-89,-56,scale=.72,yaw=.2)
    inside(0x209,'t_com_setfarm_bucket_01',-46,-116,-81,yaw=.3)
    inside(0x20a,'furn_de_rope_03',-10,82,123,yaw=4.71)
    return exterior, interior


def cottage_header():
    return [('NAME',cstring(HOME)),('DATA',struct.pack('<Iii',1,0,0)),
            ('AMBI',struct.pack('<4B4B4Bf',83,77,67,0,119,99,76,0,42,39,36,0,1.0))]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--config',type=Path,default=Path.home()/'Library/Preferences/openmw/openmw.cfg')
    parser.add_argument('--output',type=Path,default=ROOT/'optional/requiem_cities')
    args=parser.parse_args()
    available = {p.name.lower():p for p in config_files(args.config)[0]}
    paths = [available[n.lower()] for n in MASTERS]
    defs, header, terrain, landscape, exterior_refs = source_data(paths)
    terrain, landscape = grade(terrain,landscape)
    outside, inside = layout(defs,terrain)
    mage_outside=guild_exterior(exterior_refs)
    outside.extend(mage_outside)
    _,mage_blocks=split_reference_fields(mage_outside)
    mage_origin=next(struct.unpack('<6f',r['DATA'])for r in map(dict,mage_blocks)
                     if r.get('NAME')==cstring(SHELL_BASE))
    fighter_outside=fighters.exterior(exterior_refs)
    outside.extend(fighter_outside)
    _,fighter_blocks=split_reference_fields(fighter_outside)
    fighter_origin=next(struct.unpack('<6f',r['DATA'])for r in map(dict,fighter_blocks)
                        if r.get('NAME')==cstring(fighters.SHELL_BASE))
    outside.extend(outfitter.exterior(exterior_refs,defs))
    outside.extend(plates.exterior(exterior_refs,defs))
    room = cottage_header()
    tavern_street=lucky.exterior(paths[0])
    for kind,fields,_ in records(paths[0]):
        if kind!='CELL':continue
        cell_header,refs=split_reference_fields(fields)
        flags,x,y=struct.unpack('<Iii',dict(cell_header)['DATA'])
        if flags&1 or not any(dict(r)['FRMR']==struct.pack('<I',council.STREET_DOOR) for r in refs):continue
        key=(x,y)
        if key not in tavern_street:tavern_street[key]=([(t,v) for t,v in cell_header if t!='NAM0'],[])
        tavern_street[key][1].extend(council.exterior(refs))
        break
    else:raise ValueError('Missing Council Club exterior portal')
    if GRID in tavern_street:
        outside.extend(tavern_street.pop(GRID)[1])
    price=pack_price()
    content = actors(defs,False)+[gait_script(),short_global('rqcity_guar_sold',0),short_global('rqcity_guar_lang',0)]+sale_dialogue(False,price)+[record('LAND',landscape),record('CELL',header+outside),record('CELL',room+inside)]
    content.extend(record('CELL',h+p) for h,p in tavern_street.values())
    architecture = {lucky.SHELL:lucky.SHELL_MESH,SHELL_BASE:SHELL_MESH, fighters.SHELL_BASE:fighters.SHELL_MESH,
                    fighters.ENTRY_CORNER:fighters.ENTRY_CORNER_MESH,
                    fighters.WALL_POST:fighters.WALL_POST_MESH, **BAY_MESHES,
                    plates.BASE:plates.MESH,
                    plates.HALL:plates.HALL_MESH,plates.FLIGHT:plates.FLIGHT_MESH,lucky.HALL:lucky.MESH,**lucky.TABLE_MESHES,**plates.TABLE_MESHES,**plates.COUNTER_MESHES}
    from requiem_cities_mages_furnishings import STOCK_JARS, COOKED_FOODS, cooked_records, stock_records as guild_stock_records
    content.extend(guild_stock_records(defs))
    content.extend(cooked_records(defs))
    content.append(guild_cell(paths[0], defs.keys() | architecture.keys() | {ENCHANTING_TABLE} | STOCK_JARS.keys() | COOKED_FOODS.keys()))
    content.extend((fighters.cell(paths[0],defs.keys() | architecture.keys()),bent_shop.cell(defs),lucky.interior(paths[0],defs.keys() | architecture.keys()),lucky.pathgrid(paths[0])))
    content.extend((plates.bath_door(defs),plates.interior(paths[0],defs),plates.pathgrid(paths[0])))
    content.append(outfitter.cell(paths[0],defs.keys() | architecture.keys()))
    content.append(outfitter.pathgrid(paths[0]))
    content.extend((council.interior(paths[0],defs.keys() | architecture.keys()),council.pathgrid(paths[0])))
    content.extend(council.stock_records(defs)+council.furnishing_records(defs))
    content.extend(council.residents(defs))
    content.extend(council.dialogue(paths[0]))
    content.extend(guild_guide_arrivals(defs))
    content.extend((enchanting_station(defs),stationary_tutor(defs),guild_quest_destination(paths[0])))
    content.extend(guild_report_dialogue(paths[0]))
    content.extend(guild_pathgrids(paths[0], fighters, plates.street_grid, lucky.update_street_grid,
                                  fighter_origin,mage_origin,lambda x,y:height(terrain,x,y)))
    content[:0] = [record('STAT', [('NAME',cstring(rid)), ('MODL',cstring(model))])
                   for rid,model in architecture.items()]
    base = args.output/PLUGIN
    args.output.mkdir(parents=True,exist_ok=True)
    resources = [Path('meshes')/model.replace(chr(92), '/') for model in architecture.values()]
    for resource in resources:
        source = ROOT/'optional/requiem_cities'/resource
        if not source.is_file():
            raise FileNotFoundError(source)
        dest = args.output/resource
        if dest.resolve() != source:
            dest.parent.mkdir(parents=True,exist_ok=True)
            shutil.copyfile(source,dest)
    from bed_pillow_records import PROFILE as PILLOW_PROFILE, patch_city_record
    from build_ingredient_harvest_patch import Record as NativeRecord
    pillow_plan=json.loads(PILLOW_PROFILE.read_text())
    content=[patch_city_record(NativeRecord(raw[:4],raw[16:],*struct.unpack('<II',raw[8:16])),MASTERS,pillow_plan).raw for raw in content]
    base.write_bytes(native_header(paths,len(content))+b''.join(content))
    ru = actors(defs,True)+[short_global('rqcity_guar_lang',1)]+sale_dialogue(True,price)+guild_guide_arrivals(defs,True)+[stationary_tutor(defs,True),enchanting_station(defs,True),plates.bath_door(defs,True)]
    ru.extend(council.stock_records(defs,True)+council.furnishing_records(defs,True)+council.residents(defs,True)+council.dialogue(paths[0],True))
    ru.extend(guild_stock_records(defs,True))
    ru.extend(cooked_records(defs,True))
    ru.extend(guild_report_dialogue(paths[0],True))
    (args.output/'Requiem_Cities_RU.omwaddon').write_bytes(native_header([base],len(ru))+b''.join(ru))
    cell_names = ((HOME,HOME_RU),(bent_shop.CELL,bent_shop.RU))
    (args.output/'Requiem_Cities_RU.cel').write_bytes(''.join(
        name+'\t'+translation+'\r\n' for name,translation in cell_names).encode('cp1251'))


if __name__ == '__main__':
    main()
