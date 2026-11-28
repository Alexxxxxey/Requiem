"""The operating Balmora outfitter, fitted to Hlaalu exterior 27."""
import math
import struct

from build_ore_placement import cstring, record, split_reference_fields
from build_property_catalog import records
from requiem_cities_mages_guild import changed, deleted, master_ref, moved, placement_writer

SHOP = 'Balmora, Clagius Clanler: Outfitter'
OWNER = 'clagius clanler'
PRIVATE_DOOR, BED = 0x1c20, 0x8489
GROUND_STREET, UPPER_STREET = 0x1f06, 0x7ff8
GROUND_DOOR, UPPER_DOOR = 0x8486, 0x844c
TURN = 26.36
JAMB = (32.095,337.303)
FLOOR = -122
LOFT = 134


def turn(x,y,angle):
    a = math.radians(angle)
    return x*math.cos(a)+y*math.sin(a), y*math.cos(a)-x*math.sin(a)


def shopfront(x,y):
    dx,dy = turn(x-256,y-128,TURN)
    return JAMB[0]+dx,JAMB[1]+dy


# Measured normal of the OAAB plaster. The furnishing grid is 1.36° off it.
def on_wall(origin, angle, along=0, inward=0):
    dx,dy=turn(along,inward,angle)
    return origin[0]+dx,origin[1]+dy


DOOR_YAW = 2.03079605  # Native jamb and load door in BCOM’s placement of OAAB room 26.


GROUND_ARRIVAL = (*shopfront(258,215),FLOOR,0,0,math.radians(TURN))
UPPER_ARRIVAL = (768,225,LOFT,0,0,0)


def exterior(refs, bases):
    parts = []
    for index,arrival in ((GROUND_STREET,GROUND_ARRIVAL),(UPPER_STREET,UPPER_ARRIVAL)):
        door = master_ref(refs,index,'hlaalu_loaddoor_ 02')
        assert dict(door)['DNAM'].rstrip(bytes(1)).decode() == SHOP
        parts.extend(changed(door,DODT=struct.pack('<6f',*arrival)))
    # Wall-mounted Tamriel Data textile shade. Its projecting side is local +X.
    # The fixing is in the plaster over the original steps and shop window.
    x,y,z,_,_,yaw = struct.unpack('<6f',dict(master_ref(refs,GROUND_STREET,'hlaalu_loaddoor_ 02'))['DATA'])
    dx,dy = turn(63,-72,math.degrees(yaw))
    put = placement_writer(parts,bases)
    put(0x1c00,('t_rga_setrihad_x_awningb_01',x+dx,y+dy,z+70,math.degrees(yaw)+88),scale=2.10)
    window = master_ref(refs,0x8519,'ex_hlaalu_win_01')
    wx,wy,wz,rx,ry,rz = struct.unpack('<6f',dict(window)['DATA'])
    # Original b_27 plaster faces (0.250,-0.968) here. Seat both rims
    # at the same depth on that face.
    rz=math.radians(-14.48)
    dx,dy = turn(-12,-.26,math.degrees(rz))
    parts.extend(changed(window,DATA=struct.pack('<6f',wx+dx,wy+dy,wz,rx,ry,rz)))
    dx,dy = turn(79,-.26,math.degrees(rz))
    put(0x1c04,('ex_hlaalu_win_01',wx+dx,wy+dy,wz,math.degrees(rz)))
    dx,dy = turn(33,-8,math.degrees(rz))
    put(0x1c05,('ab_furn_deexshelfwall01',wx+dx,wy+dy,wz-56,math.degrees(rz)+180),scale=1.33)
    # Move the freestanding sign as one assembly beyond the paired lights.
    dx,dy = turn(60,0,math.degrees(rz))
    for index,base in ((0x7f9c,'furn_de_signpost_02'),(0x7faa,'furn_bannerd_goods_balmoraoutf')):
        sign = master_ref(refs,index,base)
        parts.extend(changed(sign,DATA=moved(dict(sign)['DATA'],dx,dy,-2)))
    return parts


# The angled OAAB shell replaces the front modules, including both full landing bays.
FRONT_TILES = {0x8444,0x8445,0x8446,0x8447,0x8448,0x8449,0x8487}
REMOVED_FIXTURES = {0x8450:'light_de_lantern_04_157',0x844f:'furn_de_rope_03',
                    0x8467:'light_de_lantern_04_157',0x8468:'furn_de_rope_03'}
SUPPER = {0x84a7,0x84a8,0x84a9,0x84ae,0x84af,0x84b0,0x84b1,
          0x84b2,0x84b3,0x84b4}
LOFT_SHELF = {0x84b9,0x84b6,0x84b7,0x59c66}
POTTERY = {0x845c,0x8474,0x847a,0x847c,*range(0x848e,0x84a0)}
COUNTER = {*range(0x8452,0x845b),0x59c67,0x59c6a,0xbe4d,0xa2b3,
           *range(0x8475,0x8479),*range(0x84a3,0x84a6)}
REAR_SHELF = {0x845f,*range(0x846c,0x8474),0x8479,0x847b,
              *range(0x847e,0x8482),0x84a0,0x84a1}
STOCK_SACKS = {0x8460:(320,656),0x8461:(357,635),0x846a:(359,590),
               0x8463:(560,605),0x8464:(598,608),0x8465:(634,605)}


def installed_pose(number,pose,native_bed):
    x,y,z,rx,ry,yaw = pose
    angle = math.degrees(yaw)
    if number in (BED,0x848a):
        # Turn the original bed and pillow as one assembly, headboard to the west.
        square_to_wall = 180 - math.degrees(native_bed[5])
        dx,dy = turn(x-native_bed[0],y-native_bed[1],square_to_wall)
        x,y,z,angle = 550+dx,540+dy,z-512,angle+square_to_wall
    elif number in (0x844b,UPPER_DOOR):
        x -= 512
    elif number == 0x844a:
        x,angle = 768,0
    elif number == 0x8488:
        x,angle = 1024,270
    elif number in (0x8482,0x8484):
        x -= 256
    elif number == 0x845b or 0x84ba<=number<=0x84c8:
        # Store the wine shelf and its original contents against the cellar wall.
        dx,dy = turn(x-1069,y-278,90)
        x,y,z,angle = 977+dx,174+dy,z-256,angle+90
    elif number in (0x4bdb5,0x4bdb6,0x4bdb7):
        x,y = {0x4bdb5:(1092,188),0x4bdb6:(1092,243),0x4bdb7:(1091,298)}[number]
        z -= 256
    elif number in (0x848b,0x848c,0x84a6):
        x,y=x-256,y+9
    elif number == 0x4bdb8:
        x,y,z=1075,557,z-512
    elif number == 0xa244:
        x = 1008
    elif z >= 130 and number != 0x46e9c:
        x -= 256
    elif number in STOCK_SACKS:
        # Stock stays on the rear wall, outside the two stair approaches.
        x,y=STOCK_SACKS[number]
    elif number == 0x51110:                # The original merchant chest.
        x,y,z,angle = 825,557,z-256,angle+90
    elif number == 0x4bdb9:                # Street window above the textile display.
        x,y = on_wall(JAMB,25,163,-27)
        angle = 205
    elif number in POTTERY:
        # Pottery and shelf rotate together onto the short end wall.
        dx,dy = turn(x-269,y-561,-90)
        x,y = shopfront(177+dx,469+dy)
        angle += TURN-90
    elif number==0x848d:
        x,y = shopfront(190,275)
        angle += TURN
    elif number in COUNTER or number in REAR_SHELF:
        # Bring the two counter returns and their supported goods away from the stair aisle.
        x,y = shopfront(x-100,y)
        angle += TURN
    elif number in (0x8485,GROUND_DOOR):
        return (*JAMB,z,rx,ry,DOOR_YAW)
    elif number in (0x59c68,0x59c69):      # Planter and its plant in the display corner.
        x,y = shopfront(x-331,y+68)
        angle += TURN
    elif x >= 900:
        return pose
    else:
        x,y = shopfront(x,y)
        angle += TURN
    return x,y,z,rx,ry,math.radians(angle)


def cell(master,bases):
    for kind,fields,_ in records(master):
        if kind == 'CELL' and fields[0][1].rstrip(bytes(1)) == SHOP.encode():
            header,refs = split_reference_fields(fields)
            break
    else:
        raise ValueError('Missing outfitter in Morrowind.esm')
    ambient = dict(header)['AMBI']
    parts = changed([(k,v) for k,v in header if k!='NAM0'],
                    AMBI=bytes((99,89,79,0))+ambient[4:])
    native_bed = struct.unpack('<6f',dict(master_ref(refs,BED,'active_de_p_bed_11'))['DATA'])
    for ref in refs:
        row = dict(ref)
        number, = struct.unpack('<I',row['FRMR'])
        native = changed(ref,FRMR=struct.pack('<I',0x1000000|number))
        if number in (0x844a,0x8488):
            name = 'in_hlaalu_room_door1' if number==0x844a else 'in_hlaalu_room_corner'
            native = changed(native,NAME=cstring(name))
        if number in REMOVED_FIXTURES:
            assert row['NAME'].rstrip(bytes(1)).decode().lower()==REMOVED_FIXTURES[number]
            parts.extend(deleted(native))
            continue
        if number in FRONT_TILES:
            assert row['NAME'].lower().startswith(b'in_hlaalu_room_')
            parts.extend(deleted(native))
            continue
        old = struct.unpack('<6f',row['DATA'])
        pose = installed_pose(number,old,native_bed)
        if pose != old:
            parts.extend(changed(native,DATA=struct.pack('<6f',*pose)))

    put = placement_writer(parts,bases)
    put(0x1c01,('ab_in_hlaroombuild26',512,512,0,0))
    # BCOM seats the vanilla jamb between two OAAB posts in this same shell.
    put(0x1c08,('ab_in_hlahallledgepost',133.814,282.600,-128,0))
    put(0x1c09,('ab_in_hlahallledgepost',-70.031,392.216,-128,0))
    put(0x1c06,('ex_hlaalu_win_01',*on_wall(JAMB,25,248,-27),-16.53,205))
    put(0x1c07,('ab_furn_deexshelfwall01',*on_wall(JAMB,25,205,-18),-73,25),scale=1.33)
    # Stock on the counter shares the original counter's orientation and height.
    for index,(base,ox,oy,z,angle) in enumerate((
        ('t_imp_clothbolt_01',524,357,-51.64,0),
        ('t_imp_clothbolt_02',524,385,-51.64,3),
        ('t_com_clothgreenfolded_01',466,374,-58,0),
        ('t_com_clothgreenfolded_01',466,374,-56,4),
        ('t_com_clothpurplefolded_01',701,374,-58,-4),
    ),0x1c10):
        put(index,(base,*shopfront(ox-100,oy),z,angle+TURN),'clagius clanler')
    # The upper entrance opens directly onto the work floor. Keep the
    # crossing to the stair clear and put the cutting surface under the window.
    put(0x1c40,('furn_de_p_table_04',1027,207,168.2,0))
    # These two TD pieces use the same woven pattern. The sheet meets the roll
    # across its full width and stays on the worktop when the bolt is picked up.
    put(0x1c41,('t_imp_furn_rug_06',1004,216,202.7,0),scale=.36)
    put(0x1c42,('t_imp_clothbolt_02',1004,234,209,0),OWNER)
    put(0x1c43,('misc_shears_01',1048,208,203,32),OWNER)
    put(0x1c44,('t_com_clothgreenfolded_01',1089,216,202.5,0),OWNER)
    put(0x1c45,('furn_de_p_bench_03',984,582,149.5,0),scale=.68)
    put(0x1c46,('t_imp_clothbolt_02',984,583,170.2,0),OWNER,scale=.82)
    put(0x1c47,('light_de_lantern_03_200',1022,213,342,0))
    put(0x1c48,('furn_de_rope_03',1020,208,362,90))

    # The OAAB room already includes two full 256-unit landing bays. Its open
    # edge at x=640 feeds the original upper flight and the new lower flight.
    # The two cellar rooms lie directly under the straight upstairs workshop.
    for index,piece in enumerate((
        ('in_hlaalu_hall_stairsl',768,256,-128,180),
        ('in_hlaalu_room_corner',1024,256,-256,270),
        ('in_hlaalu_room_side',768,512,-256,0),
        ('in_hlaalu_room_corner',1024,512,-256,180),
        ('in_hlaalu_doorjamb',1024,384,-256,90),
        ('in_hlaalu_wall',640,256,-256,0),
        ('in_hlaalu_wall',896,256,0,0),
        ('in_hlaalu_hallway_end',512,512,-256,270),
    ),0x1c50):
        put(index,piece)
    for index,z in enumerate((-256,0)):
        put(0x1c58+3*index,('in_hlaalu_wall',768,384,z,90))
        for offset,x in enumerate((640,896),1):
            put(0x1c58+3*index+offset,('in_hlaalu_room_post',x,384,z,0))
    put(0x1c60,('in_hlaalu_room_post',1152,384,-256,0))
    put(PRIVATE_DOOR,('in_hlaalu_door',1088,384,-256,270),OWNER)
    put(0x1c36,('de_p_table_01',764,557,-348,0),OWNER)
    put(0x1c38,('misc_com_wood_bowl_02',749,550,-314.8,0),OWNER)
    put(0x1c39,('furn_de_p_stool_02',705,562,-359,90))
    put(0x1c3a,('light_de_lantern_03_200',877,501,-156,0))
    put(0x1c3b,('furn_de_rope_03',879,503,-136,0))
    # Private washstand. The adjacent table supports the towel, soap and pitcher.
    put(0x1c61,('t_com_furn_basin_01',930,565,-379,0))
    put(0x1c62,('de_p_table_01',1004,564,-348.38,0),OWNER)
    put(0x1c63,('ab_misc_comtowelblue01',990,572,-312.95,0),OWNER)
    put(0x1c64,('ab_misc_soap01',1020,549,-318.13,12),OWNER)
    put(0x1c37,('misc_de_pitcher_01',1020,574,-303.9,15),OWNER)
    put(0x1c65,('t_com_var_bucketwater_01',883,549,-361.21,0))
    put(0x1c66,('light_de_candle_03',986,541,-314.2,0))
    return record('CELL',parts)


def pathgrid(master):
    for kind,fields,_ in records(master):
        if kind == 'PGRD' and dict(fields)['NAME'].rstrip(bytes(1)) == SHOP.encode():
            break
    else:
        raise ValueError('Missing native outfitter pathgrid')
    # Street door, counter aisle and the landing use the observed walking line.
    # The branch through the hinged counter door leads to the merchant's post.
    points = [(73,414,FLOOR),(196,444,FLOOR),(363,306,FLOOR),(458,245,FLOOR),
              (545,330,FLOOR),(570,421,FLOOR),(600,510,FLOOR),(634,512,FLOOR),
              (704,512,-59),(768,512,5),(832,512,69),(904,512,LOFT),
              (950,512,LOFT),(956,330,LOFT),(768,225,LOFT),
              (*shopfront(520,318),FLOOR),(*shopfront(520,438),FLOOR),
              (*shopfront(404,449),FLOOR),(620,253,FLOOR),(640,256,FLOOR),
              (704,256,-186),(768,256,-250),(832,256,-314),(909,256,-378),
              (1024,290,-378),(1024,355,-378),(1024,416,-378),(1009,470,-378),
              (905,466,-378),(794,465,-378),
              (393,540,FLOOR),(467,504,FLOOR),(538,490,FLOOR),
              (706,469,-378),(633,452,-378),(692,507,-378),
              (937,504,-378),(890,494,-378)]
    routes = (range(15),(2,15,16,17,30,31,32,5),(3,18,*range(19,30)),(29,33,34),(33,35),(28,36,37))
    return grid(fields,points,routes)


def grid(fields,points,routes):
    edges = [set() for _ in points]
    for route in routes:
        for a,b in zip(route,route[1:]):
            edges[a].add(b)
            edges[b].add(a)
    data = dict(fields)['DATA'][:-2]+struct.pack('<H',len(points))
    nodes = b''.join(struct.pack('<iiiBBH',round(x),round(y),round(z),1,len(edges[i]),0)
                     for i,(x,y,z) in enumerate(points))
    links = b''.join(struct.pack('<I',i) for row in edges for i in sorted(row))
    return record('PGRD',changed(fields,DATA=data,PGRP=nodes,PGRC=links))
