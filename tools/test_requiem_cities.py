"""Check the shipped yard, stable native bindings and the exact extent of its landscape edit."""
import argparse
import math
from pathlib import Path
import struct

from build_ore_placement import split_reference_fields
from build_property_catalog import records, config_files, subs
from requiem_cities_bay import BAY_TILES, BAY_MESHES, WINDOW_ANGLE, window_pose
from requiem_cities_mages_furnishings import STOCK_JARS, COOKED_FOODS
from requiem_cities_mages_guild import (
    ENCHANTING_TABLE, GUILD, SIDE_DOOR, SIDE_JAMB, GUIDE_NAMES, NATIVE_GROUPS, RESIDENT_POSTS, QUEST_TRAVEL, REMOVED_LAB_SAMPLES, REMOVED_RECEPTION_STOCK, REPORT_CLUES, guild_report_dialogue,
    SHELL, SHELL_BASE, SHELL_MESH, GALLERY_DOOR, MAIN_DOOR, STREET_MAIN, OLD_STREET_DOOR, OLD_SHORT_STEPS,
    GUILD_STAIR_BASE, GUILD_STAIR_CEILING, GUILD_STAIR_FLOOR, GUILD_STAIR_FLIGHTS,
)
from build_requiem_cities import ROOT, PLUGIN, HOME, HOME_RU, GRID, KEEPER, GUAR, PACK, MASTERS, source_data, grade, pack_price


import requiem_cities_fighters_guild as fighters
import requiem_cities_bent_shop as bent_shop
import requiem_cities_lucky_study as lucky
import requiem_cities_outfitter as outfitter
import requiem_cities_eight_plates as plates
import requiem_cities_council_club as council


def check_sale(plugin, russian):
    topic = 'вьючный гуар' if russian else 'pack guar'
    rows = next(i for i,(kind,fields,_) in enumerate(plugin)
                if kind == 'DIAL' and dict(fields)['NAME'].rstrip(b'\0').decode('cp1251') == topic)
    infos = [fields for kind,fields,_ in plugin[rows+1:rows+7] if kind == 'INFO']
    assert len(infos) == 6
    price = pack_price()
    def select(choice=0, gold=price, sold=0, dead=0, lang=int(russian)):
        values = {'2sX0rqcity_guar_lang':lang,'2sX0rqcity_guar_sold':sold,
                  '6DX2'+PACK:dead,'1500':choice,'5IX3Gold_001':gold}
        for fields in infos:
            row = dict(fields)
            assert row['ONAM'].rstrip(b'\0').decode() == KEEPER
            for i,(tag,value) in enumerate(fields):
                if tag != 'SCVR':
                    continue
                key = value.rstrip(b'\0').decode()[1:]
                expected = struct.unpack('<i',fields[i+1][1])[0]
                if not {'0':values[key]==expected,'2':values[key]>expected,'3':values[key]>=expected}[key[3]]:
                    break
            else:
                return row
    def response(row):
        return row['INAM'].rstrip(b'\0').decode().split('_')[-1]
    assert select(lang=1-int(russian)) is None
    assert response(select()) == 'offer' and b'Choice "' in select()['BNAM']
    assert response(select(choice=2)) == 'later' and 'BNAM' not in select(choice=2)
    assert response(select(choice=1,gold=price-1)) == 'funds'
    payment = select(choice=1,gold=price)
    assert response(payment) == 'sale' and payment['BNAM'].rstrip(b'\0').decode().splitlines()==[
        f'Player->RemoveItem "Gold_001" {price}', 'set rqcity_guar_sold to 1']
    assert response(select(choice=1,sold=1)) == 'sold' and 'BNAM' not in select(choice=1,sold=1)
    assert response(select(choice=1,dead=1)) == 'dead' and 'BNAM' not in select(choice=1,dead=1)


def check_report_clues(base,ru):
    master=next(p for p in config_files(Path.home()/'Library/Preferences/openmw/openmw.cfg')[0]
                if p.name.lower()=='morrowind.esm')
    expected={dict(list(subs(raw[16:])))['INAM'].rstrip(b'\0').decode()
              for raw in guild_report_dialogue(master) if raw[:4]==b'INFO'}
    assert len(expected)==8
    sources={}
    for path in(master,ROOT/'Requiem_RU.omwaddon'):
        for kind,fields,_ in records(path):
            if kind=='INFO':
                iid=dict(fields)['INAM'].rstrip(b'\0').decode()
                if iid in expected:sources[iid]=fields
    assert set(sources)==expected
    for plugin in(base,ru):
        clues={dict(f)['INAM'].rstrip(b'\0').decode():f for k,f,_ in plugin if k=='INFO'
               and dict(f)['INAM'].rstrip(b'\0').decode()in expected}
        assert set(clues)==expected
        for iid,fields in clues.items():
            assert [(k,v)for k,v in fields if k!='NAME']==[(k,v)for k,v in sources[iid]if k!='NAME']
            text=dict(fields)['NAME'].decode('cp1251').lower()
            assert ('столовой'in text or'dining room'in text)and'игрок'not in text and'player'not in text
            assert 'мешк'not in text and'бочек'not in text and'barrel'not in text and'sack'not in text
    for lang,word in((False,'folded towels'),(True,'сложенными полотенцами')):
        for raw in guild_report_dialogue(master,lang):
            if raw[:4]==b'INFO':assert word in dict(list(subs(raw[16:])))['NAME'].decode('cp1251')


def inspect(directory):
    import json
    from bed_pillow_records import PROFILE
    pillow_plan=json.loads(PROFILE.read_text())
    own_pillows={int(p.split(':')[1],16) for bed in pillow_plan['placements']for p in bed['pillows']
                 if p.startswith('requiem_cities.omwaddon:')}
    base = list(records(directory/PLUGIN))
    ru = list(records(directory/'Requiem_Cities_RU.omwaddon'))
    check_sale(base,False)
    check_sale(ru,True)
    check_report_clues(base,ru)
    masters = lambda r: [v.rstrip(b'\0').decode() for k,v in r[0][1] if k=='MAST']
    assert masters(base)==list(MASTERS) and masters(ru)==[PLUGIN]
    assert [k for k,_,_ in ru]==['TES3','NPC_','CREA','CREA','GLOB','DIAL']+['INFO']*6+['NPC_']*5+['ACTI','DOOR']+['CONT']*4+['BOOK']+['NPC_']*6+['DIAL','INFO','DIAL','INFO','INFO']+['CONT']*len(STOCK_JARS)+['INGR']*len(COOKED_FOODS)+['DIAL']+['INFO']*8
    assert (directory/'Requiem_Cities_RU.cel').read_bytes().decode('cp1251').splitlines()==[
        HOME+'\t'+HOME_RU,bent_shop.CELL+'\t'+bent_shop.RU]
    defs,refs,sites={}, {}, {}
    overrides={};own_removed=set()
    for k,entries,_ in base[1:]:
        if k in ('CREA','NPC_'):
            row=dict(entries)
            defs[row['NAME'].rstrip(b'\0').decode()]=row
        if k=='CELL':
            header,blocks=split_reference_fields(entries)
            place=dict(header)['NAME'].rstrip(b'\0').decode()
            for block in blocks:
                fields=dict(block);idx=struct.unpack('<I',fields['FRMR'])[0]
                if idx >> 24:
                    assert (idx & 0xffffff) not in overrides
                    assert idx >> 24 == 1
                    overrides[idx & 0xffffff]=(place,fields)
                    continue
                assert idx and idx not in refs
                if 'DELE' in fields:
                    assert fields['NAME']==b'misc_uni_pillow_01\0'
                    own_removed.add(idx)
                    continue
                refs[idx]=fields;sites[idx]=place
    assert own_removed==own_pillows
    expected={
        SHELL:('Balmora',SHELL_BASE),
        OLD_STREET_DOOR:('Balmora','hlaalu_loaddoor_ 02'),
        OLD_SHORT_STEPS:('Balmora','ex_hlaalu_dsteps_03'),
    }
    expected.update({MAIN_DOOR:(GUILD,'in_hlaalu_loaddoor_01'),
                     STREET_MAIN:('Balmora','hlaalu_loaddoor_ 02')})
    for idx, pair in expected.items():
        place, fields=overrides[idx]
        assert (place,fields['NAME'].rstrip(b'\0').decode().lower())==pair
    removed = {idx for idx,(_,f) in overrides.items() if 'DELE' in f}
    assert {0xde2d,0xde6d} <= removed  # explicitly removed emerald/metal samples
    assert set(REMOVED_RECEPTION_STOCK) <= removed  # explicitly removed Balmora supply chest
    assert removed >= {
        SIDE_DOOR,SIDE_JAMB,GALLERY_DOOR,0xa3ae,OLD_STREET_DOOR,OLD_SHORT_STEPS,0x802b,0x84f6,0xa3af,0xa3b2,0xa3b3,0xa3b4,
        0xde00,0xa3a7,0xa3a8,0x5c5e5,0xde01}
    assert not set(range(0x300,0x370)).intersection(refs)
    assert {0xde81,0xde82}.isdisjoint(removed)  # original guild bunk beds
    for i,(name,x,y,z,yaw) in RESIDENT_POSTS.items():
        row=overrides[i][1]
        assert row['NAME'].rstrip(b'\0').decode().lower()==name
        assert struct.unpack('<6f',row['DATA'])[:3]==(x,y,z)
    assert not ({0x5f5d5,0x5f5d7,0x5f5d8,0x72f30,0x5f7d4,0x15317,0x51115,0x74983} & removed)
    assert struct.unpack('<6f',overrides[MAIN_DOOR][1]['DATA'])[:3]==(-512,-640,-128)
    assert 'DODT' in overrides[MAIN_DOOR][1] and 'DODT' in overrides[STREET_MAIN][1]
    from requiem_cities_mages_guild import RECEPTION_ARRIVAL_Z
    assert struct.unpack('<6f',overrides[STREET_MAIN][1]['DODT'])[2]==RECEPTION_ARRIVAL_Z
    for kind, entries, _ in base:
        if kind=='PGRD':
            d=dict(entries)
            pts=list(struct.iter_unpack('<iiiBBH',d.get('PGRP',b'')))
            edges=list(struct.iter_unpack('<I',d.get('PGRC',b'')))
            assert struct.unpack_from('<H',d['DATA'],10)[0]==len(pts)
            assert sum(pt[4] for pt in pts)==len(edges) and all(i<len(pts) for i, in edges)
            if d['NAME'].rstrip(b'\0').decode()==plates.CELL:
                x,y=plates.tile(3,2)
                midpoints={p[2] for p in pts if p[:2]==(x,y)}
                assert midpoints=={plates.GROUND_Z-128,plates.GROUND_Z+128}
            if d['NAME'].rstrip(b'\0').decode() in (GUILD,fighters.GUILD):
                stream=iter(index for index, in edges)
                adjacent=[[next(stream) for _ in range(pt[4])] for pt in pts]
                reached=set()
                remaining=[0]
                while remaining:
                    i=remaining.pop()
                    if i not in reached:
                        reached.add(i)
                        remaining.extend(adjacent[i])
                offset=128 if d['NAME'].rstrip(b'\0').decode()==fighters.GUILD else 0
                assert reached==set(range(len(pts)))
                assert {p[2]-offset for p in pts}>={-507,-251,5,261}
                assert not any(p[2]<-600 for p in pts)
    grid_names=[dict(fields)['NAME'].rstrip(bytes(1)).decode() for kind,fields,_ in base if kind=='PGRD']
    assert sorted(grid_names)==sorted(['Balmora','Balmora',GUILD,fighters.GUILD,outfitter.SHOP,plates.CELL,lucky.CELL,council.CELL])
    room_refs={i:f for i,f in refs.items() if sites[i]==GUILD}
    allowed={'room_corner','room_side','room_center','room_door1','hall_stairsl',
             'wall','room_post','room_rail','door','doorjamb'}
    occupied=set()
    names=[]
    for f in room_refs.values():
        rid=f['NAME'].rstrip(b'\0').decode()
        names.append(rid)
        if rid in BAY_TILES:
            rid,offset,_ = BAY_TILES[rid]
            x,y,z,rx,ry,rz = struct.unpack('<6f',f['DATA'])
            assert (x,y,rx,ry,rz)==(offset,-512,0,0,0) and z in (128,384)
        if rid==GUILD_STAIR_BASE:
            x,y,z,rx,ry,rz=struct.unpack('<6f',f['DATA'])
            assert 'XSCL'not in f and rx==ry==0
            for dz in (-128,128):
                assert (x,y,z+dz)not in occupied
                occupied.add((x,y,z+dz))
        if not rid.startswith('in_hlaalu_'):
            continue
        assert rid[10:] in allowed and 'XSCL' not in f
        pos=struct.unpack('<6f',f['DATA'])[:3]
        x,y,z=pos
        if rid=='in_hlaalu_hall_stairsl':
            for dz in (-128,128):
                assert (x,y,z+dz) not in occupied
                occupied.add((x,y,z+dz))
        elif rid[10:] in {'room_corner','room_side','room_center','room_door1'}:
            assert pos not in occupied
            occupied.add(pos)
        if rid=='in_hlaalu_door':
            assert 'DODT' not in f
    assert occupied=={(x,y,z) for x in (-512,-256,0,256) for y in (-512,-256,0)
                       for z in (-384,-128,128,384)}
    assert names.count(GUILD_STAIR_BASE)==names.count(GUILD_STAIR_CEILING)==names.count(GUILD_STAIR_FLOOR)==3
    assert 'in_hlaalu_hall_stairsl'not in names
    for i,(x,y,z,yaw)in enumerate(GUILD_STAIR_FLIGHTS):
        assert struct.unpack('<6f',room_refs[0x540+i]['DATA'])[:3]==(x,y,z)
        assert struct.unpack('<6f',room_refs[0x3590+i]['DATA'])[:3]==(x,y,z+128)
        assert struct.unpack('<6f',room_refs[0x3593+i]['DATA'])[:3]==(x,y,z-128)
        assert 'XSCL'not in room_refs[0x3590+i] and 'XSCL'not in room_refs[0x3593+i]
    assert names.count('in_hlaalu_door')==names.count('in_hlaalu_doorjamb')==3
    assert {0x55e,0x55f}.isdisjoint(room_refs)  # Full first-floor opening.
    assert {0x55d,0x560}.isdisjoint(room_refs)  # Public stair sides open into hall.
    assert room_refs[0x3596]['NAME']==b'in_hlaalu_room_rail\0'
    assert struct.unpack('<6f',room_refs[0x3596]['DATA'])==(-256,-128,-128,0,0,0)
    # Check usable room shapes from the shipped partitions, including the
    # privacy of Ranis's bedroom and the full width of the workshop.
    def positions(base):
        return {struct.unpack('<6f',f['DATA'])[:3] for f in room_refs.values()
                if f['NAME'].rstrip(b'\0').decode()==base}
    jambs=positions('in_hlaalu_doorjamb')
    assert jambs=={(-128,-256,-384),(-128,-256,128),(-128,-256,384)}
    partitions=positions('in_hlaalu_wall') | jambs
    rooms=set().union(*(positions('in_hlaalu_'+name) for name in
                        ('room_corner','room_side','room_center','room_door1')))
    for name,(_,x,_) in BAY_TILES.items():
        assert positions(name)=={(x,-512,128),(x,-512,384)}
        rooms.update(positions(name))
    def check_open_rectangle(xs,ys,z):
        for x in xs:
            for y in ys:
                assert (x,y,z) in rooms
                if x!=xs[-1]: assert (x+128,y,z) not in partitions
                if y!=ys[-1]: assert (x,y+128,z) not in partitions
    check_open_rectangle((0,256),(-512,-256,0),-384)      # dining room
    check_open_rectangle((-512,-256),(-512,-256),-384)    # alchemy laboratory
    check_open_rectangle((0,256),(-512,-256,0),-128)      # consultations
    check_open_rectangle((0,256),(-512,-256),128)         # teaching and enchanting
    check_open_rectangle((-512,-256),(-256,0),128)        # communal sleeping area
    check_open_rectangle((-512,-256),(-512,-256,0),384)   # library
    check_open_rectangle((0,256),(-512,-256),384)         # private quarters
    assert {(-128,-512,384),(128,0,384)} <= partitions
    furnished = list(room_refs.values()) + [f for cell,f in overrides.values() if cell==GUILD and 'DELE' not in f]
    def furniture(base):
        return [f for f in furnished if f['NAME'].rstrip(b'\0').decode().lower()==base]
    def pose(f):
        return struct.unpack('<6f',f['DATA'])
    bunks=furniture('active_de_p_bed_03')
    assert len(bunks)==3 and all(f.get('CNAM')==b'Mages Guild\0' and 60<pose(f)[2]<80 for f in bunks)
    private,=furniture('active_de_r_bed_01')
    assert private['ANAM']==b'ranis athrys\0' and pose(private)[2]>261
    # The shared integrated-pillow rollout deletes these seven loose refs;
    # their old parent-local pose assertions are superseded by its model audit.
    assert not furniture('misc_uni_pillow_01')
    bunk_poses=sorted(map(pose,bunks), key=lambda p:p[1])
    # Two west-head bunks and a third on the opposite wall. Their complete
    # mesh/wall/aisle checks live in test_cities_interior_refit.py.
    assert all(abs(p[2]-68.6)<1 for p in bunk_poses)
    assert sum(abs(p[5]-math.pi/2)<.01 for p in bunk_poses)==1
    west=[p for p in bunk_poses if abs(p[5]-math.pi)<.01]
    assert len(west)==2 and abs(west[1][1]-west[0][1])-116>=90
    trunks=[f for base in ('ab_o_comchestworncloth','ab_o_deplnchest02clothf','ab_o_demidchestcloth')
           for f in furniture(base)]
    assert not trunks  # Extra authored trunks no longer block the bunk aisles.
    assert len(furniture('ab_furn_lwbowlwater'))==4   # dormitory, scullery, laboratory and Ranis
    lab_cupboard=room_refs[0x3510]
    assert lab_cupboard['NAME']==b'furn_de_p_bookshelf_01\0' and pose(lab_cupboard)[2]<-384
    for rid, (_, _, en, russian) in STOCK_JARS.items():
        for plugin,label in ((base,en),(ru,russian)):
            fields,=[dict(f) for k,f,_ in plugin if k=='CONT' and dict(f)['NAME']==rid.encode()+b'\0']
            assert fields['FNAM'].rstrip(b'\0').decode('cp1251')==label
    assert len(furniture('t_bre_furnp_herbposter_01'))==1
    assert len(furniture('t_imp_furn_tapestrytamrmap_01'))==1
    assert len(furniture('furn_de_tapestry_07'))==6  # Ranis wall hanging replaced by her bookcase.
    assert not furniture('t_de_furn_rughanging_02')
    assert not any(f['NAME'].lower().startswith(b't_de_furn_tapestryhla_') for f in furnished)
    chair=room_refs[0x3540]
    assert chair['NAME']==b'furn_de_p_chair_01\0' and chair['CNAM']==b'Mages Guild\0'
    x,y,z,_,_,yaw=pose(chair);tx,ty=pose(overrides[0xde21][1])[:2]
    assert -508<z<-430 and (tx-x)*(-math.sin(yaw))+(ty-y)*(-math.cos(yaw))>0
    windows=furniture('ex_hlaalu_win_01')
    assert sorted(round((pose(f)[2]+127)/256) for f in windows)==[0,1,1,1,2,2,2,2,2]
    assert {x for x,y,z in positions('ex_hlaalu_win_01') if y==-618 and z==381}=={-485}
    curved=[pose(f) for f in windows if pose(f)[1]<-630]
    assert len(curved)==4
    for angle,z in ((0,125),(-WINDOW_ANGLE,381),(0,381),(WINDOW_ANGLE,381)):
        _,x,y,_,yaw=window_pose(angle,z)
        assert any(math.dist(p[:3],(x,y,z))<.01 and abs(p[5]-math.radians(yaw))<1e-5 for p in curved)
    lab=[f for f in furnished if f['NAME'].lower().startswith(b'apparatus_')]
    assert len(lab)==10 and all(pose(f)[0]<-128 and -508<=pose(f)[2]<-300 for f in lab)
    for name in ('apparatus_a_mortar_01','apparatus_a_retort_01','apparatus_a_alembic_01'):
        tools=furniture(name)
        assert len(tools)==2 and all(f['CNAM']==b'Mages Guild\0' for f in tools)
    assert pose(overrides[0x15317][1])[2]>261  # intact Sharn book chest in library
    assert len(furniture('furn_de_r_bench_01'))==4 and len(furniture('furn_de_lecturn'))==1
    assert not furniture('com_chest_02_mg_supply')
    assert not furniture('t_bre_furn_coatofarms_magesg')
    assert not furniture('ab_furn_demidscrollrack')
    # The rejected entrance desks, chairs and all their loose decoration are
    # removed together. Keep only the chair at Marayn's existing table.
    assert not {0x3500,*range(0x3501,0x3505),*range(0x3570,0x3574),*range(0x3575,0x3579)} & room_refs.keys()
    for chair_id, table_id in ((0x3574,0xde4c),):
        seat=room_refs[chair_id]
        desk=room_refs[table_id] if table_id in room_refs else overrides[table_id][1]
        x,y,z,_,_,yaw=pose(seat);tx,ty,tz=pose(desk)[:3]
        assert seat['NAME']==b'furn_de_p_chair_01\0' and -251<z<-200
        assert (tx-x)*(-math.sin(yaw))+(ty-y)*(-math.cos(yaw))>0
    assert furniture('bk_alchemistsformulary') and pose(furniture('bk_alchemistsformulary')[0])[3]>0
    table,=furniture('t_nor_furnm_table_02')
    tx,ty,tz=pose(table)[:3]
    assert tz<-384 and len(furniture('misc_com_redware_plate'))==len(furniture('misc_de_goblet_02'))==7
    seats=furniture('furn_com_rm_chair_03')
    assert len(seats)==7
    for seat in seats:
        x,y,z,_,_,yaw=pose(seat)
        # Each chair faces inward and lies within arm's reach of its own place setting.
        assert abs(z-tz)<10 and (tx-x)*(-math.sin(yaw))+(ty-y)*(-math.cos(yaw))>0
        assert min(math.dist((x,y),pose(f)[:2]) for f in furniture('misc_com_redware_plate'))<56
    for prop in ('ingred_bread_01','ingred_comberry_01'):
        assert any(pose(f)[0]>-128 and pose(f)[2]<-384 for f in furniture(prop))
    for prop in ('com_cupboard_01_wood_ut','com_cupboard_01_goblets'):
        unit,=furniture(prop)
        assert pose(unit)[0]>300 and -400<pose(unit)[2]<-320 and unit['CNAM']==b'Mages Guild\0'
    for prop,count in (('rq_food_hound_meat_cooked',2),('rq_food_crab_meat_cooked',2),
                       ('ingred_scrib_jerky_01',2),('ab_ingfood_scuttlepie',1)):
        food=furniture(prop)
        assert len(food)==count and all(f['CNAM']==b'Mages Guild\0' and pose(f)[2]<-384 for f in food)
    station_ref,=furniture(ENCHANTING_TABLE)
    support,=furniture('furn_de_r_table_08')
    assert pose(station_ref)[:3]==(151,-620,63) and pose(support)[:3]==(151,-620,34)
    for plugin,label in ((base,'Enchanting Table'),(ru,'Стол зачарования')):
        station,=[dict(f) for kind,f,_ in plugin if kind=='ACTI' and dict(f)['NAME'].rstrip(b'\0').decode()==ENCHANTING_TABLE]
        assert station['FNAM'].rstrip(b'\0').decode('cp1251')==label
        assert station['MODL'].rstrip(b'\0').lower()==br'oaab\u\enchantmat.nif' and 'SCRI' not in station
    books=[f for f in room_refs.values() if f['NAME'].startswith(b'bk_')
           and struct.unpack('<6f',f['DATA'])[2]>261]
    assert len(books)>=18
    shelf_books=[f for f in books if pose(f)[0]<-128 and abs(pose(f)[3]-math.pi/2)<.01]
    assert len({f['NAME'] for f in shelf_books})==17 and all(f['CNAM']==b'Mages Guild\0' for f in shelf_books)
    assert all(abs(pose(f)[5]-math.pi)<.01 for f in shelf_books) # spines face the room
    # Ranis's new east-wall case faces west, opposite the public library.
    private_upright=[f for f in books if pose(f)[0]>-128 and abs(pose(f)[3]-math.pi/2)<.01]
    assert private_upright and all(f['ANAM']==b'ranis athrys\0' and
                                  abs(math.sin(pose(f)[5]/2))<.01 for f in private_upright)
    # The open model is a flat reading copy on the library table, not upright.
    reading=room_refs[0xb63]
    assert reading['NAME']==b'bk_doorsofthespirit\0' and all(abs(a)<.01 for a in pose(reading)[3:5])
    galbedir=next(dict(fields) for kind,fields,_ in base if kind=='SCPT' and
                  dict(fields)['SCHD'].split(b'\0')[0].lower()==b'galbedirscript')
    for old,new in QUEST_TRAVEL:
        assert struct.pack('<H3f',0x10f8,*new) in galbedir['SCDT']
        assert struct.pack('<H3f',0x10f8,*old) not in galbedir['SCDT']
    statics={dict(entries)['NAME'].rstrip(b'\0').decode():dict(entries) for k,entries,_ in base if k=='STAT'}
    assert set(statics)=={SHELL_BASE,fighters.SHELL_BASE,fighters.ENTRY_CORNER,fighters.WALL_POST,*BAY_MESHES,lucky.SHELL,plates.BASE,plates.HALL,plates.FLIGHT,lucky.HALL,*lucky.TABLE_MESHES,*plates.TABLE_MESHES,*plates.COUNTER_MESHES}
    assert overrides[plates.SHELL][1]['NAME']==plates.BASE.encode()+bytes(1)
    assert overrides[0xa37c][1]['NAME']==plates.HALL.encode()+bytes(1)
    assert overrides[0x3b947][1]['NAME']==b'rent_balmora_eight_door\0'
    assert all(overrides[i][0]==plates.CELL and 'DELE' not in overrides[i][1]
               for i in {0xdd56,0xdd5b,0xdd55,0x3b947,*plates.INNER_DOORS})
    assert all(pose(overrides[i][1])[2]<-460 for i in (0xdd56,0xdd5b))
    assert pose(overrides[0x5c451][1])[:3]==plates.ITERMEREL
    assert pose(overrides[0x149dc][1])[:3]==plates.ALVIS
    assert sites[0x2060]=='Balmora' and refs[0x2060]['NAME']==b't_de_sethla_x_chimney_01\0'
    assert 0xa387 in removed
    for level in (0,1):
        flight=refs[0x2090+level]
        assert flight['NAME'].rstrip(b'\0').decode()==plates.FLIGHT
        assert pose(flight)[:3]==(*plates.tile(3,2),plates.GROUND_Z-5+256*level)
        assert math.isclose(pose(flight)[5],math.radians(270),abs_tol=1e-6)
    for ref,row,kit in ((0x2094,0,b'in_hlaalu_hallway_end'),(0x2095,1,b'in_hlaalu_hall_corner_01')):
        assert refs[ref]['NAME'].rstrip(b'\0')==kit
        assert pose(refs[ref])[:3]==(*plates.tile(3,row),plates.GROUND_Z+123)
    for col in range(3):
        ledge,rail=refs[0x2088+col],refs[0x208b+col]
        assert ledge['NAME']==b't_de_sethla_i_ledgeside_01\0'
        assert rail['NAME']==b't_de_sethla_i_ledgerailside_01\0'
        assert pose(ledge)==pose(rail)
        assert pose(ledge)[:3]==(*plates.tile(col,2),plates.GROUND_Z+123)
        assert math.isclose(pose(ledge)[5],math.pi,abs_tol=1e-6)
    assert all(sites[i]==plates.CELL for i in range(0x2040,0x2050))
    bath=refs[0x2043]
    assert bath['NAME']==plates.BATH_DOOR.encode()+b'\0' and not {'DODT','FLTV','BNAM'} & bath.keys()
    assert refs[0x2044]['NAME']==b't_com_furn_bath_01\0'
    assert refs[0x2045]['NAME']==b't_com_furn_basin_01\0'
    assert refs[0x204a]['NAME']==b'ab_misc_soap01\0'
    assert all(not {'ANAM','CNAM'} & refs[i].keys() for i in (0x2047,0x2048,0x204a,0x204b))
    for plugin,label in ((base,'Bathing Room'),(ru,'Купальня')):
        door,=[dict(f) for k,f,_ in plugin if k=='DOOR' and dict(f)['NAME']==bath['NAME']]
        assert door['FNAM'].rstrip(b'\0').decode('cp1251')==label
        assert door['MODL'].rstrip(b'\0').lower()==br'd\in_hlaalu_door.nif'
    assert all(sites[i]==plates.CELL for i in (0x2005,0x2006,0x2007,0x200c))
    for chair in (0x2015,0x2016,0x2018,0x2019,0x2024):
        assert sites[chair]==plates.CELL and refs[chair]['NAME']==b'furn_de_p_chair_01\0'
    assert not {0x1080f,0x10810,0x10811,0x5c554,0x4f78e}.intersection(removed)
    assert {0x7fbc,0x7fbd}<=removed
    for name,mesh in {**BAY_MESHES,plates.BASE:plates.MESH,plates.HALL:plates.HALL_MESH,plates.FLIGHT:plates.FLIGHT_MESH,lucky.HALL:lucky.MESH,lucky.SHELL:lucky.SHELL_MESH,**lucky.TABLE_MESHES,**plates.TABLE_MESHES,**plates.COUNTER_MESHES}.items():
        assert statics[name]['MODL'].rstrip(bytes(1)).decode()==mesh
        assert (directory/'meshes'/mesh.replace(chr(92),'/')).is_file()
    assert statics[fighters.SHELL_BASE]['MODL'].rstrip(b'\0').decode()==fighters.SHELL_MESH
    assert (directory/'meshes'/fighters.SHELL_MESH.replace(chr(92),'/')).is_file()
    assert statics[fighters.ENTRY_CORNER]['MODL'].rstrip(b'\0').decode()==fighters.ENTRY_CORNER_MESH
    assert {0x8033,0xa0ba,0x7fd6,0xdd8f,0xdd91}<=removed
    assert fighters.NATIVE_POSTS.intersection(overrides)==fighters.WORK_POSTS.keys()
    for i,post in fighters.WORK_POSTS.items():
        assert overrides[i][0]==fighters.GUILD and all(abs(a-b)<1e-4 for a,b in zip(pose(overrides[i][1]),post))
    assert fighters.REMOVED_HATCHES<=removed
    assert not {0xdd95,0xdd9c,0xdda0,0xdde2,0xddc7,0xddc8,0x76004}.intersection(removed)
    assert set(fighters.REMOVED_FURNISHINGS)<=removed
    assert pose(overrides[fighters.STREET_DOOR][1])[:3]!=pose(overrides[STREET_MAIN][1])[:3]
    assert overrides[fighters.STREET_DOOR][1]['DNAM'].rstrip(b'\0').decode()==fighters.GUILD
    assert struct.unpack('<6f',overrides[fighters.STREET_DOOR][1]['DODT'])[:3]==fighters.INSIDE[:3]
    assert struct.unpack('<6f',overrides[fighters.INNER_DOOR][1]['DODT'])[:3]==fighters.OUTSIDE[:3]
    assert max(abs(a-b)for a,b in zip(pose(overrides[fighters.INNER_DOOR][1]),fighters.ENTRY_POSE))<1e-6
    assert refs[0x80b]['NAME']==fighters.ENTRY_CORNER.encode()+b'\0'
    assert refs[0x80c]['NAME']==b'in_hlaalu_room_side\0'  # former opening is closed again
    assert refs[0x3a02]['NAME']==fighters.WALL_POST.encode()+b'\0'
    fighter_names=[f['NAME'].rstrip(b'\0').decode() for i,f in refs.items() if sites[i]==fighters.GUILD]
    assert fighter_names.count('in_hlaalu_hall_stairsl')==3 and fighter_names.count('in_hlaalu_door')==4
    assert fighter_names.count('t_com_furn_practicedummy')==2 and fighter_names.count('ab_furn_pracmarkstarget01')==3
    assert refs[0x914].get('ANAM')==b'eydis fire-eye\0' and refs[0x914]['NAME']==b'active_de_p_bed_10\0'
    # The retained dining chairs face their table after moving a chair to the
    # opposite side; a collision-free but backwards chair is not acceptance.
    mess = {i:r for i,r in refs.items() if sites[i]==fighters.GUILD}
    mess.update({i:r for i,(site,r) in overrides.items() if site==fighters.GUILD and 'DELE' not in r})
    assert all(pose(r)[2]>-460 for r in mess.values())
    for i,owner in fighters.ROOM_DOORS.items():
        assert mess[i]['NAME']==b'in_hlaalu_door\0' and mess[i]['ANAM'].rstrip(b'\0').decode()==owner
    # The upper private rooms are exactly two connected module squares each.
    assert sum(row.count('P')for row in fighters.FLOORS[3])==2
    assert sum(row.count('E')for row in fighters.FLOORS[3])==2
    assert not fighters.DOORS[2] and all(ch in 'Rbc'for row in fighters.FLOORS[2]for ch in row)
    tx,ty=pose(mess[0x919])[:2]
    assert not {0x908,0x910,0x913,0x924,0x925,0x936,0x937}&mess.keys()
    assert mess[0xdd95]['NAME']==b'active_de_p_bed_10\0' and mess[0xdd95]['ANAM']==b'hasphat antabolis\0'
    assert all(abs(struct.unpack('<f',mess[i]['XSCL'])[0]-.9)<1e-6 for i in (0xdd95,0x914))
    assert struct.unpack('<i',mess[fighters.ARMOURY_DOOR]['FLTV'])[0]==100
    assert 'FLTV' not in mess[fighters.SLEEPING_ENTRY_DOOR]
    assert pose(mess[0x3a00])[:2]==(680,-64) and pose(mess[fighters.SLEEPING_ENTRY_DOOR])[:2]==(680,-128)
    assert abs(pose(mess[fighters.SLEEPING_ENTRY_DOOR])[5])<.001
    assert mess[0xdd9c]['NAME']==b'de_p_chest_02_hasphat 1\0' and pose(mess[0xdd9c])[2]>389
    assert sum(r['NAME']==b'ab_furn_lwbowlwater\0' and pose(r)[2]>389 for r in mess.values())==1
    assert mess[0x3650]['NAME']==b'ab_furn_weprackstanding\0'
    assert mess[0x3651]['NAME']==b'furn_uni_spearholder_01\0'
    assert sum(r['NAME']==b'misc_com_bucket_01\0' and pose(r)[2]>389 for r in mess.values())==1
    for i in (0xddf1,0xddf2,0xddf5,0x922):
        x,y,_,_,_,yaw=pose(mess[i])
        assert mess[i]['NAME']==b'furn_de_p_chair_01\0'
        assert (tx-x)*(-math.sin(yaw))+(ty-y)*(-math.cos(yaw))>0
    live = {i:r for i,r in refs.items() if sites[i]==lucky.CELL}
    live.update({i:r for i,(site,r) in overrides.items() if site==lucky.CELL and 'DELE' not in r})
    names_inn=[r['NAME'].rstrip(bytes(1)).decode() for r in live.values()]
    for i,name in lucky.REMOVED_FOOD_CONTAINERS.items():
        assert i not in live and overrides[i][0]==lucky.CELL
        assert overrides[i][1]['NAME'].rstrip(b'\0').decode()==name and 'DELE' in overrides[i][1]
    street_window = refs[lucky.STREET_HALL_WINDOW]
    assert sites[lucky.STREET_HALL_WINDOW]=='Balmora'
    inside = live[0x2720]
    for row in (street_window, inside):
        assert row['NAME'].rstrip(bytes(1)).decode()==lucky.STOCK_WINDOW and 'XSCL' not in row
    a,b = lucky.shape_outline()[:2]
    dx,dy = b[0]-a[0],b[1]-a[1]
    length = math.hypot(dx,dy)
    facing_hall = []
    for row in live.values():
        if row['NAME']!=inside['NAME']:
            continue
        x,y,z,*_ = pose(row)
        along = ((x-a[0])*dx+(y-a[1])*dy)/length
        depth = ((y-a[1])*dx-(x-a[0])*dy)/length
        if z==103 and 0<along<length and abs(depth-8)<.01:
            facing_hall.append(along)
    assert len(facing_hall)==1 and 24+39.5 < facing_hall[0] < 240-39.5
    shell_pose = pose(overrides[0xa0d5][1])
    exterior = pose(street_window)
    interior = pose(inside)
    along = ((exterior[0]-shell_pose[0]-interior[0])*dx+(exterior[1]-shell_pose[1]-interior[1])*dy)/length
    assert abs(along)<.01 and abs(math.cos(exterior[5]-interior[5])+1)<.0001
    paired=list(lucky.window_layout())
    assert len(paired)==20 and names_inn.count(lucky.STOCK_WINDOW)==20
    for idx,row in enumerate(paired,0x2720):
        inside=pose(live[idx]);x,y,z,yaw=lucky.window_pose(row)
        assert math.dist(inside,(x,y,z,0,0,math.radians(yaw)))<.001
        outside=lucky.window_pose(row,True)
        assert abs(math.dist(outside[:2],inside[:2])-34)<.001
        assert abs(inside[2]-outside[2]-lucky.WINDOW_GRID_OFFSET)<.001
        assert abs(math.cos(math.radians(outside[3])-inside[5])+1)<.0001
        ref=row['exteriorRef']
        if ref is not None:
            placed=refs[ref]if ref==lucky.STREET_HALL_WINDOW else overrides[ref][1]
            expected=(outside[0]+shell_pose[0],outside[1]+shell_pose[1],outside[2]+shell_pose[2],0,0,math.radians(outside[3]))
            assert math.dist(pose(placed),expected)<.003
    for table,chairs in ((0x3706,(0x3707,0x3708)),(0x240a,(0x2417,0x2418))):
        tx,ty,tz,*_=pose(live[table]);assert 280<tz<300
        for chair in chairs:
            x,y,z,_,_,yaw=pose(live[chair]);assert 250<z<300
            assert (tx-x)*(-math.sin(yaw))+(ty-y)*(-math.cos(yaw))>0
    assert names_inn.count('furn_com_rm_chair_03')==9  # one extra seat at the relocated upstairs round table
    assert names_inn.count('furn_com_pm_chair_02')==1
    assert names_inn.count(lucky.ROUND)==3 and names_inn.count(lucky.SMALL)==3
    assert names_inn.count('ab_in_hlahallledgepost')==4
    assert pose(live[0x5c6ec])[2]>70  # original till is supported by the worktable, not the floor
    assert abs(pose(live[0x240b])[1]+140)<.01  # round group no longer traps the rear corner
    for level in (0,1):
        for side in (0,1):
            x,y=lucky.straight(side,2)
            assert math.dist(pose(live[0x2748+2*level+side]),(x,y+8,level*256+4,0,0,0))<.001
    assert names_inn.count(lucky.HALL)==1 and 'in_hlaalu_platform_01' in names_inn
    stair_id = 'in_hlaalu_hall_stairsl'
    assert names_inn.count(stair_id)==2
    for index, (piece, x, y, z, yaw) in enumerate(lucky.STAIR_PIECES, 0x24d0):
        row = live[index]
        assert row['NAME'].rstrip(b'\0').decode() == piece and 'XSCL' not in row
        assert math.dist(pose(row), (x,y,z,0,0,math.radians(yaw))) < .001
    assert overrides[0xa0d5][1]['NAME']==lucky.SHELL.encode()+bytes(1)
    for i,target in ((0xa0d7,lucky.GROUND),(0xa0d4,lucky.UPPER)):
        row=overrides[i][1]
        assert row['DNAM'].rstrip(bytes(1)).decode()==lucky.CELL
        assert math.dist(struct.unpack('<6f',row['DODT']),target)<.001
    for i,target in ((0xa44f,lucky.EXIT),(0xa456,lucky.UPPER_EXIT)):
        assert math.dist(struct.unpack('<6f',live[i]['DODT']),target)<.001
    for i,(name,x,y,z,angle) in lucky.POSTS.items():
        assert live[i]['NAME'].rstrip(bytes(1)).decode().lower()==name and pose(live[i])[:3]==(x,y,z)
    assert live[0xa451]['NAME']==b'rent_balmora_lucky_door\0' and 'FLTV' in live[0xa451]
    assert {i for i,r in live.items() if r.get('BNAM',b'').lower()==b'rent_balmora_lucky\0'}=={0xa451,0xa4a9,0x2490}
    for i,owner in ((0xa451,lucky.HOST),(0x2482,lucky.HOST),(0x2483,lucky.HOST),(0xa455,'todwendy')):
        assert live[i]['ANAM'].rstrip(bytes(1)).decode()==owner
    assert 0x2490 in live and 0x2498 not in live  # Retained bed, integrated former loose pillow.
    assert 0x2485 not in live and 0x2704 not in live  # Open second/third-floor stair port.
    assert 0x3710 not in live and 0x3711 not in live
    assert live[0x2424]['NAME']==live[0x2427]['NAME']==b'furn_de_bar_04\0'
    assert 0x24b0 not in live and live[0xa4a3]['ANAM'].rstrip(b'\0').decode()==lucky.HOST
    assert pose(live[0xa4a3])[:3]==(740,360,529.5)
    assert names_inn.count('in_hlaalu_doorjamb')==5
    for i,bed in zip((0xa4a9,0x2492,0x2493,0xa4a2),lucky.BEDS[1:]):
        assert live[i]['ANAM'].rstrip(bytes(1)).decode()==bed[5]
        assert live[i]['NAME'].rstrip(bytes(1)).decode()==bed[0]
        assert abs(pose(live[i])[2]-bed[3])<1
    assert names_inn.count('misc_uni_pillow_01')==0  # five former mattress refs are integrated
    assert sites[0xa06]==bent_shop.CELL and 'DODT' in refs[0xa06]
    assert refs[0xa00]['NAME']==b'ab_in_hlaroombuild26\0'
    assert sites[0x1c01]==outfitter.SHOP and refs[0x1c01]['NAME']==b'ab_in_hlaroombuild26\0'
    assert pose(refs[0x1c01])[:3]==(512,512,0) and 'XSCL' not in refs[0x1c01]
    assert "Balmora, Outfitter's Quarters" not in sites.values()
    for i,name,xyz in ((0x1c50,'hall_stairsl',(768,256,-128)),
                       (0x1c51,'room_corner',(1024,256,-256)),
                       (0x1c52,'room_side',(768,512,-256)),
                       (0x1c53,'room_corner',(1024,512,-256)),
                       (0x1c57,'hallway_end',(512,512,-256))):
        assert refs[i]['NAME'].decode().rstrip(chr(0))=='in_hlaalu_'+name
        assert sites[i]==outfitter.SHOP and pose(refs[i])[:3]==xyz and 'XSCL' not in refs[i]
    assert sites[0x1c00]=='Balmora' and refs[0x1c00]['NAME']==b't_rga_setrihad_x_awningb_01\0'
    assert all(overrides[i][0]==outfitter.SHOP for i in outfitter.FRONT_TILES)
    outfitter_pillows={int(p.split(':')[1],16) for bed in pillow_plan['placements']
                      if bed['cell']==outfitter.SHOP.lower() for p in bed['pillows']
                      if p.startswith('morrowind.esm:')}
    assert {i for i,(site,row) in overrides.items() if site==outfitter.SHOP and 'DELE' in row}==outfitter.FRONT_TILES | outfitter.REMOVED_FIXTURES.keys() | outfitter_pillows
    for i,goal in ((outfitter.GROUND_STREET,outfitter.GROUND_ARRIVAL),(outfitter.UPPER_STREET,outfitter.UPPER_ARRIVAL)):
        assert overrides[i][1]['DNAM'].rstrip(bytes(1)).decode()==outfitter.SHOP
        assert math.dist(struct.unpack('<6f',overrides[i][1]['DODT']),goal)<.001
    jamb,leaf = (overrides[i][1] for i in (0x8485,0x8486))
    assert jamb['NAME'].lower()==b'in_hlaalu_doorjamb_load\0' and pose(jamb)==pose(leaf)
    assert math.dist(pose(leaf),(*outfitter.JAMB,0,0,0,outfitter.DOOR_YAW))<.001
    for i,xy in ((0x1c08,(133.814,282.600)),(0x1c09,(-70.031,392.216))):
        assert refs[i]['NAME']==b'ab_in_hlahallledgepost\0'
        assert math.dist(pose(refs[i]),(*xy,-128,0,0,0))<.001
    for i,name in ((0x1c61,'t_com_furn_basin_01'),(0x1c65,'t_com_var_bucketwater_01')):
        assert sites[i]==outfitter.SHOP and refs[i]['NAME'].rstrip(bytes(1)).decode()==name
    # Test the whole roll against the two stationary tabletops, excluding the moving leaf.
    bar_tops = [pose(overrides[i][1]) for i in (0x8455,0x8458)]
    for i in (0x1c10,0x1c11):
        x,y,z,_,_,yaw = pose(refs[i])
        for dx in (-30.44,30.44):
            for dy in (-6.42,6.42):
                a,b = outfitter.turn(dx,dy,math.degrees(yaw))
                assert any(max(map(abs,outfitter.turn(x+a-bx,y+b-by,-math.degrees(byaw)))) < 32
                           for bx,by,_,_,_,byaw in bar_tops)
        assert abs(z-6.42-(bar_tops[0][2]+33.02))<.05
    assert math.dist(pose(overrides[0xa2b3][1])[:2],outfitter.shopfront(404,449))<1
    site,bed=overrides[outfitter.BED]
    assert site==outfitter.SHOP and bed['ANAM']==b'clagius clanler\0'
    assert bed['NAME']==b'active_de_p_bed_11\0' and pose(bed)[2]<-300
    assert math.dist(pose(bed)[:2],(550,540))<.01 and abs(pose(bed)[5]-math.pi)<1e-5
    door=refs[outfitter.PRIVATE_DOOR]
    assert sites[outfitter.PRIVATE_DOOR]==site and door['NAME']==b'in_hlaalu_door\0'
    assert pose(door)[:3]==(1088,384,-256) and abs(pose(door)[5]-math.radians(270))<1e-6
    assert 'DODT' not in door and 'DNAM' not in door and door['ANAM']==bed['ANAM']
    assert all(refs[i].get('ANAM')==b'clagius clanler\0' for i in range(0x1c10,0x1c15))
    assert all(name in names for name in ('t_com_astrolabe_01','ab_o_satchelingbasic'))
    assert {0x650,0xb18}.isdisjoint(room_refs)
    assert statics[SHELL_BASE]['MODL'].rstrip(b'\0').decode()==SHELL_MESH
    assert (directory/'meshes'/SHELL_MESH.replace(chr(92),'/')).is_file()
    guides={'erranil','iniel','flacassia fauseius','emelia duronia'}
    assert set(defs)=={KEEPER,GUAR,PACK,'estirdalin'}|guides|{row[0] for row in council.POSTS.values()} and defs[GUAR]['AIDT'][2]==0
    for russian,plugin in enumerate((base,ru)):
        for kind,fields,_ in plugin:
            if kind=='NPC_':
                id=dict(fields)['NAME'].rstrip(b'\0').decode()
                if id=='estirdalin':
                    tutor=dict(fields)
                    assert struct.unpack_from('<H',tutor['AI_W'])[0]==0
                    assert tutor['FNAM'].rstrip(b'\0').decode('cp1251')==('Эстирдалин' if russian else 'Estirdalin')
                if id in guides:
                    assert dict(fields)['FNAM'].rstrip(b'\0').decode('cp1251')==GUIDE_NAMES[id][russian]
    for kind,fields,_ in base:
        if kind=='NPC_' and dict(fields)['NAME'].rstrip(b'\0').decode() in guides:
            destinations=[fields[i-1][1] for i,(tag,value) in enumerate(fields)
                          if tag=='DNAM' and value.rstrip(b'\0').lower()==GUILD.lower().encode()]
            assert len(destinations)==1 and struct.unpack('<6f',destinations[0])[:3]==(-450,-495,-244)
    assert refs[0x101]['NAME'].rstrip(b'\0').decode()==KEEPER
    assert sum(r['NAME'].rstrip(b'\0').decode()==GUAR for r in refs.values())==1
    assert refs[0x160]['NAME']==defs[PACK]['NAME'] and defs[PACK]['MODL'].rstrip(b'\0').lower()==br'r\guar_withpack.nif'
    assert defs[PACK]['SCRI'].rstrip(b'\0') == b'rqcity_pack_gait'
    gait = next(dict(fields) for kind,fields,_ in base if kind=='SCPT')
    assert gait['SCVR'] == b'hurry\0applied\0' and b'ForceRun' in gait['SCTX'] and b'ClearForceRun' in gait['SCTX']
    assert 'NPCO' not in defs[PACK] and not (struct.unpack('<I',defs[PACK]['FLAG'])[0] & 2)
    assert refs[0x102]['DNAM'].rstrip(b'\0').decode()==sites[0x103]==sites[0x104]==HOME
    assert 'DNAM' not in refs[0x103] and 'DODT' in refs[0x103] and 'DODT' in refs[0x102]
    assert refs[0x104]['ANAM']==refs[0x102]['ANAM']==defs[KEEPER]['NAME']
    assert {r['NAME'].rstrip(b'\0').decode() for r in refs.values()} >= {
        'ab_ex_defencewattle01','t_imp_setfarm_fencegate_01','ab_furn_lwbowlwater',
        't_com_setfarm_haybale_01','t_com_setfarm_haypile_01','ex_de_shack_03','in_de_shack_03'}
    return dict(next(fields for k,fields,_ in base if k=='LAND'))


def check_installed_sources(config):
    directory=ROOT/'optional/requiem_cities'
    shipped=inspect(directory)
    paths={p.name.lower():p for p in config_files(config)[0]}
    native_defs,_,terrain,source,exterior=source_data([paths[n.lower()] for n in MASTERS])
    base_refs={struct.unpack('<I',row['FRMR'])[0]:row for row in map(dict,exterior)}
    for number in (0x802b,0xa0bb):
        assert base_refs[number]['DNAM'].rstrip(b'\0').decode().lower()==GUILD.lower()
    # Native ownership, scripts, teleport rotations and quest item identities
    # survive a move. Every master placement remains an override of its own ID.
    master=paths['morrowind.esm']
    def placed(path):
        result={}
        for kind,fields,_ in records(path):
            if kind!='CELL':
                continue
            header,blocks=split_reference_fields(fields)
            name=dict(header)['NAME'].rstrip(b'\0').lower()
            if name not in (GUILD.lower().encode(), fighters.GUILD.lower().encode(),outfitter.SHOP.lower().encode(),lucky.CELL.lower().encode(), plates.CELL.lower().encode(),council.CELL.lower().encode(), b'balmora'):
                continue
            for block in map(dict,blocks):
                idx,=struct.unpack('<I',block['FRMR'])
                result[idx]=block
        return result
    original,changed_refs=placed(master),placed(directory/PLUGIN)
    for i,name in lucky.REMOVED_FOOD_CONTAINERS.items():
        assert original[i]['NAME'].rstrip(b'\0').decode()==name
        assert not {'SCRI','FLTV','KNAM','TNAM'}&original[i].keys()
        kind,fields=native_defs[name]
        assert kind=='CONT' and 'SCRI' not in dict(fields)
        stock=[v for t,v in fields if t=='NPCO']
        assert len(stock)==1 and struct.unpack('<i',stock[0][:4])[0]==5
        expected_stock={'barrel_01_cheapfood5':b'random_de_cheapfood_01_nc',
                        'com_basket_01_chpfood5':b'random_de_cheapfood_01_ne'}
        assert stock[0][4:].rstrip(b'\0')==expected_stock[name]
        assert 'DELE' in changed_refs[0x01000000|i]
    for idx in (0x802c,0x802e,*plates.INNER_DOORS):
        field='DODT' if idx in plates.INNER_DOORS else 'DATA'
        old=list(struct.unpack('<6f',original[idx][field]))
        old[0]-=plates.ADVANCE
        updated=changed_refs[0x1000000|idx]
        assert updated[field]==struct.pack('<6f',*old)
        if idx in plates.ARRIVALS:
            assert struct.unpack('<6f',updated['DODT'])==plates.ARRIVALS[idx]
        else:
            assert struct.unpack('<6f',updated['DATA'])[:2]==(135,plates.FRONT_Y)
    assert changed_refs[0x1007fbb]['NAME']==b'ex_hlaalu_bridge_05\0'
    for i,row in changed_refs.items():
        if not i >> 24 or 'DELE' in row:
            continue
        source_row=original[i & 0xffffff]
        fixed=set(source_row)-{'NAME','FRMR','DATA','DODT','DNAM'}
        if i==0x0100a456:
            fixed.discard('NAM0')  # The original CELL reference-count marker follows this door.
        assert all(row[k]==source_row[k] for k in fixed), (hex(i), [k for k in fixed if row[k]!=source_row[k]])
    for group in (outfitter.SUPPER,outfitter.LOFT_SHELF,outfitter.COUNTER,outfitter.REAR_SHELF,outfitter.POTTERY):
        anchor,*rest=sorted(group)
        def delta(refs,i,j,prefix=0):
            a=struct.unpack('<6f',refs.get(i|prefix,original[i])['DATA'])
            b=struct.unpack('<6f',refs.get(j|prefix,original[j])['DATA'])
            return math.dist(a[:3],b[:3]),a[2]-b[2]
        for i in rest:
            assert math.dist(delta(original,anchor,i),delta(changed_refs,anchor,i,0x1000000))<.001
    for idx in (outfitter.GROUND_DOOR,outfitter.UPPER_DOOR):
        assert original[idx]['DODT']==changed_refs.get(idx|0x1000000,original[idx])['DODT']
    flight=changed_refs[0x01008482]
    assert flight['NAME'].lower()==b'in_hlaalu_room_stairsl\0'
    assert struct.unpack('<6f',flight['DATA'])[:3]==(768,512,128) and 'XSCL' not in flight
    assert changed_refs[0x0100a0bb]['DNAM']==original[0xa0bb]['DNAM']
    from requiem_cities_mages_guild import fitted_exit
    assert changed_refs[0x0100a3b6]['DODT']==fitted_exit(original[0xa3b6]['DODT'])
    for kind,fields,_ in records(directory/PLUGIN):
        if kind!='NPC_' or dict(fields)['NAME'].rstrip(b'\0').decode() not in {
                'erranil','iniel','flacassia fauseius','emelia duronia'}:
            continue
        source_fields=next(f for k,f,_ in records(master) if k=='NPC_' and dict(f)['NAME']==dict(fields)['NAME'])
        assert len(fields)==len(source_fields)
        for i,((tag,value),(source_tag,source_value)) in enumerate(zip(fields,source_fields)):
            assert tag==source_tag
            if tag=='FNAM':
                continue
            if value!=source_value:
                assert tag=='DODT' and fields[i+1][0]=='DNAM'
                assert fields[i+1][1].rstrip(b'\0').lower()==GUILD.lower().encode()
                assert value[12:]==source_value[12:]
    for kind,fields,_ in records(master):
        if kind=='CELL' and dict(fields[:1])['NAME'].rstrip(b'\0').decode('cp1251').lower()==GUILD.lower():
            _,blocks=split_reference_fields(fields)
            kept={MAIN_DOOR,0x5c5e2,0x46ea9,*RESIDENT_POSTS}
            for *_,group in NATIVE_GROUPS: kept.update(group)
            kept.difference_update(REMOVED_LAB_SAMPLES)
            kept.difference_update(REMOVED_RECEPTION_STOCK)
            import json
            from bed_pillow_records import PROFILE
            kept.difference_update(int(p.split(':')[1],16)
                                   for bed in json.loads(PROFILE.read_text())['placements']
                                   if bed['cell']==GUILD.lower() for p in bed['pillows']
                                   if p.startswith('morrowind.esm:'))
            for placement in map(dict,blocks):
                i,=struct.unpack('<I',placement['FRMR'])
                merged=changed_refs.get(0x01000000|i, placement)
                assert ('DELE' not in merged) == (i in kept)
            break
    updated,fields=grade(terrain,source)
    assert dict(fields)==shipped
    assert {k for k,v in source if shipped[k]!=v}=={'VNML','VHGT'}
    low,high=-80,80
    for j,row in enumerate(terrain):
        for i,z in enumerate(row):
            delta=updated[j][i]-z
            assert low<=delta<=high
            if not (2<=i<=62 and 2<=j<=62): assert delta==0
    assert struct.unpack('<ii',shipped['INTV'])==GRID


def test_shipped_yard():
    inspect(ROOT/'optional/requiem_cities')


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--config',type=Path)
    args=parser.parse_args()
    if args.config: check_installed_sources(args.config)
    else: inspect(ROOT/'optional/requiem_cities')
    print('PASS Requiem Cities native yard, guilds and localization')
