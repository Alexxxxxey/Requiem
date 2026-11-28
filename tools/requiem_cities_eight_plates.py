"""Eight Plates street frontage, furnished hall, guest rooms and pathgrid."""
import math
import struct

from build_ore_placement import cstring, record, split_reference_fields
from build_property_catalog import records
from requiem_cities_mages_guild import changed, deleted, master_ref, moved, placement_writer

from requiem_cities_tables import TABLE_MESHES,ROUND_TABLE,ROUND_TABLE_RISE,COUNTER_CAP,COUNTER_MESHES
from requiem_cities_lucky_study import ROUND,SMALL

TABLE_REPLACEMENTS={'furn_de_p_table_02':'rqcity_dining_table_02',
                    'furn_de_p_table_04':'rqcity_dining_table_04',
                    'furn_de_p_table_05':SMALL,'furn_de_p_table_06':ROUND_TABLE}
HEARTH=(80,1311,-268,270)
STORE_CENTRE=(391,1300)
STORE_CONTENTS={0xdd74,0xdd75,0xdd76,0xdd78,0xdd79,*range(0xdd7a,0xdd82),0x5c544,0x5c545}


CELL = 'Balmora, Eight Plates'
SHELL = 0x7f87
BASE = 'rqcity_balmora_eight_plates'
MESH = r'rqcity\balmora_eight_plates.nif'
# Local -Y of this shell lies on the world's -X axis. Each bridge span is 256.
ADVANCE = 512
FRONT = {
    0x802c:'hlaalu_loaddoor_ 02', 0x802e:'hlaalu_loaddoor_ 02',
    0x7fbb:'ex_hlaalu_bridge_06', 0x8508:'furn_de_signpost_04',
    0x7f9d:'furn_banner_tavern_eightplates',
    0xa1f3:'furn_de_lightpost_01', 0xa1f4:'light_de_streetlight_01_223',
    0xa1fb:'furn_de_lightpost_01', 0xa1fc:'light_de_streetlight_01_223',
    0xa1b3:'crate_02_random_pos', 0xa1bb:'crate_01_food',
    0xa1d5:'crate_01_eggs', 0xa1da:'crate_02_random_pos',
    0xa1db:'crate_02_random_pos', 0xa1df:'crate_02_random_pos',
}
INNER_DOORS = (0x10818, 0xdd71)


HALL = 'rqcity_eight_plates_hall'
HALL_MESH = r'rqcity\eight_plates_hall.nif'
FLIGHT = 'rqcity_eight_plates_stair'
FLIGHT_MESH = r'rqcity\eight_plates_stair.nif'
BATH_DOOR = 'rqcity_eight_plates_bath_door'
WEST, FRONT_Y, GROUND_Z = -505, 404, -263
# Shell-local coordinates of the interior origin, with the bridge and cellar
# entrances on the same facade axis. Window poses are shared by both models.
SHELL_OFFSET = (144, -1119, 85)
HALL_WINDOWS = ((-626,1014,-70,270), (-370,1415,-70,0), (497,1290,-160,90))
GROUND, UPPER = (135,441,-249,0,0,0), (135,435,7,0,0,0)
ARRIVALS = {0x802c:GROUND,0x802e:UPPER}


def exterior(refs,bases):
    parts = changed(master_ref(refs,SHELL,'ex_hlaalu_b_26'),NAME=cstring(BASE))
    for index,base in FRONT.items():
        obj = master_ref(refs,index,base)
        pose=moved(dict(obj)['DATA'],dx=-ADVANCE)
        fields={'DATA':pose}
        if index in ARRIVALS:
            fields['DODT']=struct.pack('<6f',*ARRIVALS[index])
        if index in (0x7fbb,0xa1f3,0xa1f4):
            x,y,z,rx,ry,yaw=struct.unpack('<6f',pose)
            # Stock bridge 05, turned around, is the opposite-handed 06.
            # The two stairs now serve the lanes on opposite sides of the deck.
            if index==0x7fbb:
                fields['NAME']=cstring('ex_hlaalu_bridge_05')
            else:
                bridge_y=struct.unpack('<6f',dict(master_ref(refs,0x7fbb,FRONT[0x7fbb]))['DATA'])[1]
                y=2*bridge_y-y
            fields['DATA']=struct.pack('<6f',x,y,z,rx,ry,(yaw+math.pi)%math.tau)
        parts.extend(changed(obj,**fields))
    for index in (0x7fbc,0x7fbd):
        parts.extend(deleted(master_ref(refs,index,'ex_hlaalu_bridge_07')))
    # Move the civilian's placement into the lane next to his old street post.
    obj = master_ref(refs,0xa292,'shargam gro-shagdulg')
    parts.extend(changed(obj,DATA=moved(dict(obj)['DATA'],dy=-146)))
    # The rear kitchen flue is directly above the hood behind the counter.
    placement_writer(parts,bases)(0x2060,('t_de_sethla_x_chimney_01',-21023.31,-12026.02,1038,90))
    return parts


# Old vestibule, stockroom partitions and the short stair outside the tavern.
# Furnishings in those rooms are moved individually below.
OLD_BUILDING = {0xa377,0xa378,0xa37d,0xa37e,0xa37f,0xa382,0xa384,0xa386,0xdce9,
                0xdd72,0xdd73,0x10813,0x10814,0x10815,0x5c53a,0x5c53b,
                0x5c53c,0x5c53d,0x5c543}
# The original chest, key, beds and the scripted rented door keep their identity.
PROVISIONS = {*range(0xdd74,0xdd82),0x5c544,0x5c545}
GALLERY_TABLE = {0xdd82,0xdd83,0xdd84}
# The west serving shelves and their contents follow the curve of the new wall.
FRONT_COUNTER = set(range(0xdcea,0xdcf8)) | {0xdcf8,0xdcfa,0xdcfc,0xdcfd,0x4f78e,0x4ba40,
    0xdd41,0xdd43,0xdd45,0xdd46,0xdd47,0xdd48,0xdd49,0xdd4b,0xdd4d}
# Centre the hanging rod on one complete wall bay. The angled west bay uses
# its wall midpoint and normal, rather than the rectangular bay's floor centre.
# The three bedroom hangings are shorter so their hems clear desks/beds.
TAPESTRIES = {
    0x7631e:(-18,1300,-290,270,.9),
    0x7631f:(391,1396,-295,180,.9),
    0x76320:(22,788,-290,90,.9),
    0x76321:(-121,425,220,0,.99),
    0x76322:(-534.5,1292,-25,114.8,1.08),
    0x76323:(490,1044,-25,270,1.08),
    0x76324:(391,425,220,0,.99),
}
BOTTLE_SHELF = {0xdcc8,*range(0xdcc9,0xdce4)}
ALVIS = (196,735,-261)
ITERMEREL = (-232,790,-261)


def bath_door(bases,russian=False):
    _,native=bases['in_hlaalu_door']
    label='Купальня' if russian else 'Bathing Room'
    return record('DOOR',changed(native,NAME=cstring(BATH_DOOR),
                                 FNAM=cstring(label,'cp1251' if russian else 'ascii')))


def tile(column, row):
    """Block centres in the paper plan. Row zero is nearest the kitchen."""
    return WEST+(column+.5)*256, FRONT_Y+(3.5-row)*256


def architecture(put):
    # The centred entrance and two corners recreate the upper-door assembly
    # in Desele's. Both exterior references still arrive on their original axis.
    for level in (0,1):
        z=GROUND_Z+123+level*256
        for col,(name,yaw) in enumerate((('corner',0),('side',180),('entry',270),('corner',270))):
            put(0x2080+level*4+col,('in_hlaalu_room_'+name,*tile(col,3),z,yaw))
    # The ledge and its matching rail share the kit origin one cell into the hall.
    for col in range(3):
        joint=(*tile(col,2),GROUND_Z+123,180)
        put(0x2088+col,('t_de_sethla_i_ledgeside_01',*joint))
        put(0x208b+col,('t_de_sethla_i_ledgerailside_01',*joint))

    # Both flights rise towards the street. Each mouth meets its own full landing.
    for level in (0,1):
        put(0x2090+level,(FLIGHT,*tile(3,2),GROUND_Z-5+256*level,270))
    put(0x2094,('in_hlaalu_hallway_end',*tile(3,0),GROUND_Z+123,90))
    put(0x2095,('in_hlaalu_hall_corner_01',*tile(3,1),GROUND_Z+123,180))


def guest_floor(put):
    # Native room exteriors. Internal partitions and their jambs are separate
    # whole-bay records so doors always have a centre and a full swing.
    rooms = {
        (0,0):'desk',(1,0):'desk',(2,0):'rented',(3,0):'rented',
        (-1,1):'bath',(0,1):'bath',(1,1):'hall',(2,1):'hall',(3,1):'hall',
        (0,2):'twin',(1,2):'twin',(2,2):'private',
        (0,3):'twin',(1,3):'twin',(2,3):'private',
    }
    z=GROUND_Z-133
    outside={'N':(0,-1),'S':(0,1),'E':(1,0),'W':(-1,0)}
    side={'N':0,'E':90,'S':180,'W':270}
    corners=(('WS',0),('WN',90),('EN',180),('ES',270))
    walls=set()
    for i,((c,r),room) in enumerate(rooms.items()):
        edges={d for d,(dc,dr) in outside.items() if (c+dc,r+dr) not in rooms}
        if (c,r)==(3,1): edges.discard('S')  # lower stair landing
        x,y=tile(c,r)
        for pair,yaw in corners:
            if set(pair)<=edges:
                edges-=set(pair); name='corner'
                break
        else:
            name='side' if edges else 'center'
            yaw=side[edges.pop()] if edges else 0
        # Two opposite exterior faces, e.g. the projecting bath end.
        for d in edges:
            dc,dr=outside[d];walls.add((x+128*dc,y-128*dr,90 if dr else 0))
        idx=0x2040 if (c,r)==(0,1) else 0x2041 if (c,r)==(-1,1) else 0x20b0+i
        put(idx,('in_hlaalu_room_'+name,x,y,z,yaw))
        for dc,dr in ((1,0),(0,1)):
            other=rooms.get((c+dc,r+dr))
            if other and other!=room: walls.add((x+128*dc,y-128*dr,90 if dr else 0))
    door_edges={
        (-249,tile(0,1)[1],0), (tile(1,0)[0],FRONT_Y+768,90),
        (135,FRONT_Y+768,90),(tile(1,0)[0],FRONT_Y+512,90),(135,FRONT_Y+512,90)}
    posts=set()
    for i,(x,y,yaw) in enumerate(sorted(walls)):
        if (x,y,yaw) not in door_edges:
            put(0x20c0+i,('in_hlaalu_wall',x,y,z,yaw))
        for delta in (-128,128):
            posts.add((x+delta if yaw else x,y if yaw else y+delta))
    for i,(x,y) in enumerate(sorted(posts)):
        put(0x20e0+i,('in_hlaalu_room_post',x,y,z,0))
    for i,(r,yaw) in enumerate(((0,270),(2,90))):
        # The west guest rooms take ordinary hinged doors. The two original
        # eastern room jambs and the rental script keep their master references.
        x=tile(1,0)[0];y=FRONT_Y+(768 if r==0 else 512)
        put(0x2110+2*i,('in_hlaalu_doorjamb',x,y,z,yaw))
        put(0x2111+2*i,('in_hlaalu_door',x-64*round(math.sin(math.radians(yaw))),y,z,yaw))


def furnish_bath(put):
    for i,(base,x,y,z,yaw,scale) in enumerate((
        ('in_hlaalu_doorjamb',-249,1044,-396,0,1),
        (BATH_DOOR,-249,1108,-396,180,1),
        ('t_com_furn_bath_01',-658,1044,-519,90,.82),
        ('t_com_furn_basin_01',-423,1109,-519,0,1),
        ('furn_de_p_bench_03',-407,967,-500.4,0,.82),
        ('ab_misc_comtowelblue01',-371,966,-478.3,88,1),
        ('ab_misc_comtowelwhite01',-372,967,-469,92,1),
        ('furn_de_p_table_05',-567,1003,-494.2,0,.8),
        ('ab_misc_soap01',-552.0,997.0,-470.129,18.0,1),
        ('t_com_sponge_01',-571.0,1013.0,-465.239,42.0,1),
        ('misc_de_pitcher_01',-579.0,994.0,-457.044,54.0,1),
        ('misc_com_bucket_01',-478,1119,-501.3,15,1),
        ('furn_de_rug_01',-467,1037,-518.4,90,.60),
        ('light_de_lantern_03_200',-628,1048,-315.2,0,1)),0x2042):
        put(i,(base,x,y,z,yaw),'dulnea ralaal' if i==0x204c else None,scale=scale)


def rearrange(x,y,yaw,old,new,turn=0):
    a=math.radians(turn)
    dx,dy=x-old[0],y-old[1]
    return new[0]+dx*math.cos(a)+dy*math.sin(a),new[1]-dx*math.sin(a)+dy*math.cos(a),yaw+a


def interior(master,bases):
    for kind,fields,_ in records(master):
        if kind=='CELL' and fields[0][1].rstrip(b'\0')==CELL.encode():
            header,refs=split_reference_fields(fields)
            break
    else:
        raise ValueError('Eight Plates interior missing')
    ambient=dict(header)['AMBI']
    parts=changed([(k,v) for k,v in header if k!='NAM0'],AMBI=bytes((105,96,84,0))+ambient[4:])
    cellar_z=GROUND_Z-256
    native={
        0x1080f:(30,1224,-261,170),0x10810:(60,540,-261,75),
        0x10811:(24,654,-261,275),0x149dc:(*ALVIS,270),0x5c451:(*ITERMEREL,285),
        0xa389:(135,1172,-396,270),0x3b947:(199,1172,-396,270),
        0xa38b:(135,916,-396,90),0xdd55:(71,916,-396,90),
        0xdd56:(363,1314,cellar_z+32,0),0x46ea2:(435,1314,cellar_z+57,0),
        0xdd5b:(150,558,cellar_z+32,90),0x46ea1:(150,486,cellar_z+57,90),
        0xdd59:(75,755,-501,0),0xdd57:(202,1300,-518.5,270),
        0xdd5c:(148,718,-518.5,0),0xdd5a:(193,806,-481,180),
        0xdd5e:(134,1350,-488,0),0xdd62:(64,1350,-481,270),
        0xdd5f:(145.0,1348.0,-452.565,0.0),0xdd60:(118,1363,-450,0),0xdd61:(128,1335,-443,0),
        0xdd58:(370,1289,-263,0),0xdd5d:(149,682,-263,0),0xdd8c:(-287,589,-263,0),
        0x5c552:(125,1044,-295,0),0x5c553:(125,1044,-274,0),
        0xdd88:(-383,543,194.99,0),
        0x4bdd7:(46,743,-262.5,90),0x5c541:(-376,1006,-265.8,0),
        0xdca9:(-344,616,16,0),0xdca7:(-375,626,-226,0),0xdcaa:(-286,538,-226,90),
        0xdcae:(-471.45,857.64,-226,282),0xdcaf:(-458.97,916.33,-226,282),0xdcb0:(-446.50,975.02,-226,282),
        0xdcb1:(-289.51,818.98,-226,102),0xdcb2:(-277.03,877.67,-226,102),0xdcb3:(-264.56,936.35,-226,102),
        0xdcb4:(-160,828,-226,270),0xdcb5:(51,828,-226,90),
        0xdcf8:(-223,1106,-240,0),0xdcfa:(-120,1104,-240,0),
        0xdcfc:(-10,1104,-240,0),0xdcfd:(104,1104,-240,0),
        0xdcfe:(-113,465,-240,0),0xdcff:(-113,605,-240,180),
    }
    # All loose objects on a moved piece of furniture follow its rigid pose.
    furnishings=(
        (BOTTLE_SHELF,(-300,529),(190,870),180,-12),
        ({0xdd01,*range(0xdd02,0xdd12),*range(0xdd23,0xdd2f),0x5c542,0x5c554},(-292,1010),(-515,1204),20.8,-12),
        ({0xdd1d,*range(0xdd12,0xdd1d),*range(0xdd1e,0xdd22),*range(0xdd2f,0xdd40)},(-234,1219),(-360,1348),-119,-12),
        (PROVISIONS,(69,260),(-350,1312),90,-268),
        (GALLERY_TABLE,(178,-198),(-148,541),0,-12),
    )
    # Remove the redundant rear counter that crossed the hearth. Its loose
    # stock uses the prep table; keep the complete front serving counter.
    obsolete=OLD_BUILDING | {0xa387,0xa388,0xa38a,0xa38c,0xa38d,0x76325,0x76326,
                             0xdceb,0xdcf2,0xdcf3,0xdcf4,0xdcf5,0xdcf7}
    native.update({
        0xdd84:(-161.416,530.426,60.733,0.0),
        0xdd4d:(-51.626,1175.833,-178.855,0.0),
        0xdd4b:(125.236,1168.46,-188.956,40.107),
        0xdd49:(-209.244,1166.34,-192.005,282.383),
        0xdd48:(-227.065,1181.411,-180.695,107.899),
        0xdd47:(-91.379,1156.945,-189.78,80.214),
        0xdd46:(-2.512,1160.141,-178.489,337.082),
        0xdd45:(-110.149,1166.194,-178.489,279.786),
        0xdd43:(161.071,1181.16,-178.489,103.132),
        0xdd41:(39.52,1169.121,-196.365,337.082),
        0xdcbc:(-83.559,847.477,-181.246,11.459),
        0xdce7:(-391.224,875.865,-176.426,192.0),
        0xdcc2:(-342.0,890.0,-190.149,249.296),
        0xdcc1:(-388.0,866.0,-189.621,226.377),
        0xdcba:(-353.0,958.0,-180.988,146.163),
        0xdd74:(340,1284,-229.6,0),0xdd75:(340,1352,-198.8,0),0xdd76:(340,1352,-114.1,0),
        0xdd78:(444,1352,-64.73,0),0xdd79:(444,1268,-128.7,0),
        0xdd7a:(332,1208,-194.45,90),0xdd7b:(340,1284,-170.15,0),
        0xdd7c:(332,1208,-256,90),0xdd7d:(332,1208,-241.9,90),0xdd7e:(332,1208,-227.8,90),
        0xdd7f:(444,1352,-231,0),0xdd80:(444,1352,-167,0),0xdd81:(444,1268,-231,0),
        0x5c544:(444,1352,-117.5,90),0x5c545:(444,1268,-181.5,90),
        0x4f78e:(72.0,1167.0,-196.286,304.0),
        0xdd40:(-200,1325,-196.99,0),0xdd42:(-64,1346,-178.64,0),
        0xdd44:(-50.0,1323.0,-190.258,0.0),0xdd4a:(-76,1298,-187.96,0),
        0xdd4c:(-195,1350,-178.24,0),0xdd51:(-196,1297,-181.27,0),
        0xdd52:(-172,1320,-197.13,0),0xdd53:(-90.0,1350.0,-190.73,0.0),
        0xdd22:(-375,1250,-199.8,0),0x5c540:(-400,1185,-243.2,0),
        0xdd58:(370,1289,-315.2,0),0xdd5d:(149,682,-315.2,0),0xdd8c:(-287,581,-315.2,0),
    })
    for ref in refs:
        d=dict(ref)
        n,=struct.unpack('<I',d['FRMR'])
        obj=changed(ref,FRMR=struct.pack('<I',0x1000000|n))
        if n in obsolete:
            parts.extend(deleted(obj));continue
        x,y,z,rx,ry,rz=struct.unpack('<6f',d['DATA'])
        edits={}
        if d['NAME'].rstrip(b'\0')==b'furn_de_p_chair_02':edits['NAME']=cstring('furn_de_p_chair_01')
        if n in (0xdca7,0xdcaa):edits['NAME']=cstring('furn_de_p_chair_01')
        if n==0xa37c:
            x=y=z=rx=ry=rz=0
            edits['NAME']=cstring(HALL)
        elif n in INNER_DOORS or n in (0x5c53e,0x5c53f):
            x,y=135,FRONT_Y;z-=12;rz=math.pi/2
            if n in INNER_DOORS:
                edits['NAME']=cstring('in_hlaalu_loaddoor_01')
                edits['DODT']=moved(d['DODT'],dx=-ADVANCE)
        elif n in native:
            x,y,z,degrees=native[n];rz=math.radians(degrees)
            # This vanilla chair was deliberately lying on its side. Its new
            # dining placement needs all three rotation axes, not just yaw.
            if n==0xdcb4:rx=ry=0
            if n in (0xdd58,0xdd5d,0xdd88,0xdd8c):
                edits['NAME']=cstring('light_de_lantern_03_200')
        else:
            for group,old,new,turn,dz in furnishings:
                if n in group:
                    x,y,rz=rearrange(x,y,rz,old,new,turn);z+=dz
                    break
            else:
                if n in (0xdcab,0xdcac,0xdcad) or 0xdcb6<=n<=0xdcc7 or n in (0xdce6,0xdce7,0xdce8):
                    if x<0: old,new,turn=(-111,620),(-368,897),12
                    elif y>1000: old,new,turn=(358,1162),(-375,538),0
                    else: old,new,turn=(351,896),(-54,828),0
                    x,y,rz=rearrange(x,y,rz,old,new,turn);z-=12
                    if old[0]>0 and n not in (0xdcac,0xdcad,0xdcc0,0xdce8):z+=ROUND_TABLE_RISE
                    if n==0xdcc0:z+=.5  # fallen goblet remains on the floor
                    if n==0xdcbf:z-=1.3  # goblet foot rests on the raised tabletop
                elif n in (0x4f78e,0x4ba40) or 0xdcea<=n<=0xdcf7 or 0xdd40<=n<=0xdd53:
                    if y>915 and x>95 and n!=0x4f78e:
                        x,y,rz=rearrange(x,y,rz,(136,937),(-34,1377),90)
                    else:
                        x+=86;y+=294
                    z-=14
                elif n==0xdd22 or n==0x5c540:
                    x-=76;y+=43;z-=12
                elif 0xdd63<=n<=0xdd70 or n in (0x5c54e,0x5c54f,0x5c550,0x5c551,0x753f2,0x753f3):
                    # Replace the old hanging assemblies with lights at actual new mounts.
                    parts.extend(deleted(obj));continue
                elif n in (0x5c54a,0x5c54b,0x5c54c,0x5c54d):
                    x,y=220+(y+347),FRONT_Y+12+(x+236);rz-=math.pi/2;z-=12
                elif n in TAPESTRIES:
                    x,y,z,deg,scale=TAPESTRIES[n];rx=ry=0;rz=math.radians(deg)
                    edits['XSCL']=struct.pack('<f',scale)
                else:continue
        if d['NAME'].rstrip(b'\0').decode().lower() in TABLE_REPLACEMENTS:
            edits['NAME']=cstring(TABLE_REPLACEMENTS[d['NAME'].rstrip(b'\0').decode().lower()])
        if n in STORE_CONTENTS:
            # Rotate stock with its native end bay: clear entry now faces the bar.
            x,y,rz=rearrange(x,y,rz,STORE_CENTRE,STORE_CENTRE,90)
            if n in (0xdd7c,0xdd7d,0xdd7e):x+=14 # clear the new jamb footing
            if n in (0xdd74,0xdd7b):x+=8 # barrel and supported bag clear that stack
        if n in FRONT_COUNTER:y-=20
        # Native04 has a closed local -Y end; keep its open socket inward.
        if n in (0x4ba40,0xdcee):
            edits['NAME']=cstring('furn_de_bar_04')
            rz=math.pi/2 if n==0x4ba40 else 3*math.pi/2
        if n==0x5c542:x+=8;y+=16
        parts.extend(changed(obj,DATA=struct.pack('<6f',x,y,z,rx,ry,rz),**edits))

    put=placement_writer(parts,bases.keys() | {BATH_DOOR,FLIGHT,*TABLE_MESHES,*COUNTER_MESHES,ROUND,SMALL})
    raw_put=put
    def put(index,place,*args,**kwargs):
        raw_put(index,(TABLE_REPLACEMENTS.get(place[0],place[0]),*place[1:]),*args,**kwargs)
    architecture(put)
    guest_floor(put)
    furnish_bath(put)
    furnish(put)
    return record('CELL',parts)


def furnish(put):
    host='dulnea ralaal'
    for i,(base,x,y,z,yaw) in enumerate((
        *(('ex_hlaalu_win_01',*pose) for pose in HALL_WINDOWS),
        ('t_de_sethla_i_fireplace_01',*HEARTH),('light_fire_nosmoke_128',79,1364,-197,0),
        ('t_com_furn_grill_01',80,1362,-182,90),('t_com_copperkettle_01',81,1365,-178,12),
        ('furn_de_p_table_04',-130,1325,-229,0),
        ('t_com_cuttingboard_01',-145,1335,-196.25,0),('ingred_bread_01',-146,1335,-190.09,12),
        ('misc_de_bowl_redware_02',-110,1323,-195.46,0),('misc_de_pitcher_01',-65.0,1310.0,-182.05,15.0)
    ),0x2005):
        put(i,(base,x,y,z,yaw),host if i>=0x200d else None,scale={0x2009:.40,0x200a:.46,0x200b:.7}.get(i,1))
    for i,place in (
        (0x2015,('furn_de_p_chair_01',-337,543,30,90)),
        (0x2016,('furn_de_p_chair_01',-227,541,30,270)),
        (0x2018,('furn_de_p_chair_01',-70,541,30,90)),
        (0x2019,('furn_de_p_chair_01',-189,536,-226,270)),
        (0x2024,('furn_de_p_chair_01',-38,535,-226,90)),
        (0x2120,('furn_de_p_table_05',-113,535,-232,0)),
        (0x2122,('furn_de_p_table_02',-420,543,24,0)),
        (0x2123,('bk_guide_to_balmora',-420.0,531.0,55.164,90.0)),
        (0x2124,('misc_inkwell',-436.0,557.0,60.664,0.0)),(0x2125,('misc_quill',-420.0,546.0,55.33,90.0)),
        (0x2126,('light_de_candle_12_64',-403.0,560.0,59.435,0.0)),
        (0x2128,('misc_com_redware_platter',-367.0,914.0,-193.023,102.0)),
        (0x2129,('ingred_bread_01',-366.0,914.0,-192.14,5.0)),
        (0x212a,('furn_de_p_table_02',-65,1359,-488,0)),
        (0x212b,('furn_de_p_chair_01',-140,1359,-482,270)),
        (0x212c,('misc_inkwell',-79.0,1374.0,-451.336,0.0)),(0x212d,('misc_quill',-65.0,1363,-456.67,90.0)),
        (0x212e,('bk_guide_to_balmora',-65.0,1351.0,-456.836,90.0)),
        (0x212f,('light_de_candle_12_64',-48.0,1377.0,-452.565,0.0)),
        (0x2130,('active_de_p_bed_14',-351,1313,-487,0)),
        (0x2131,('active_de_p_bed_14',-391,556,-487,90)),
        (0x2132,('active_de_p_bed_14',-107,556,-487,90)),
        (0x2133,('de_p_chest_02_empty',-252,467,-501,0)),
        (0x2134,('light_de_lantern_03_200',-303,1310,196.8,0)),
        (0x2135,('light_de_lantern_03_200',-141,1045,196.8,0)),
        (0x2136,('light_de_candle_03_64',-379.0,970.0,-193.204,0.0)),
        (0x2137,('light_de_candle_03_64',-109.0,514.0,-199.392,0.0)),
    ):
        put(i,place,host if i in (0x2123,0x2124,0x2125,0x2128,0x2129) else None)
    # Each plate rests on the rear display shelf, leaning into its back stop.
    for i,z in enumerate((-111.64,-111.67,-110.13,-110.13,-111.17,-110.45,-111.64,-110.52)):
        put(0x2140+i,(f'misc_com_plate_{i+1:02d}',-206+26*i,1406.5,z,0),host,pitch=-73)
    furnish_details(put)
    # The stock draped rope has high end fixings and a low lantern hook.
    for i,(x,y,z,yaw) in enumerate(((370,1289,-294.69,90),(149,682,-294.69,0),(-287,581,-294.69,0),
                                   (-383,543,215.5,90),(-303,1310,217.31,90),(-141,1045,217.31,0),
                                   (-628,1048,-294.69,0)),0x21a0):
        put(i,('furn_de_rope_03',x,y,z,yaw))


def furnish_details(put):
    """Small dining, gallery and guest-room details on the existing furniture."""
    host='dulnea ralaal'
    items=(
        ('misc_com_redware_plate', -128.0, 528.0, -201.526, 0.0, 1),
        ('misc_com_redware_plate', -95.0, 527.0, -200.312, 6.0, 1),
        ('misc_com_wood_spoon_01', -131.0, 543.0, -202.574, 0.0, 1),
        ('misc_com_wood_spoon_02', -113.0, 537.0, -201.815, 90.0, 1),
        ('misc_de_pitcher_01', -113.0, 555.0, -187.342, 10.0, 1),
        ('ingred_bread_01', -95.0, 527.0, -198.913, 8.0, 0.7),
        ('ingred_ash_yam_01', -128.0, 528.0, -202.368, 20.0, 0.5),
        ('misc_de_tankard_01', -132.0, 550.0, -195.421, 0.0, 1),
        ('misc_de_tankard_01', -94.0, 552.0, -194.037, 17.0, 1),
        ('misc_de_tankard_01', -128, 527, 61.35, 15, 1),
        ('misc_com_wood_spoon_01', -153.0, 515.0, 53.317, 0.0, 1),
        ('misc_de_pitcher_01', -148, 556, 68.5, 10, 1),
        ('ingred_ash_yam_01', -112, 1322, -194.09, 10, 0.5),
        ('ingred_ash_yam_01', -105, 1326, -193.3, 65, 0.5),
        ('misc_de_tankard_01', 116.0, 1348.0, -449.428, 10.0, 1),
        ('furn_de_rug_02', -420, 543, -6.2, 0, 0.9),
        ('furn_de_rug_01', -240, 1270, -518.2, 0, 1.05),
        ('furn_de_rug_02', -247, 670, -518.2, 0, 1),
    )
    for i,(base,x,y,z,yaw,scale) in enumerate(items,0x2180):
        put(i,(base,x,y,z,yaw),host if base.startswith(('misc_','ingred_')) else None,scale=scale)


def pathgrid(master):
    from requiem_cities_outfitter import grid
    fields=next(f for k,f,_ in records(master) if k=='PGRD' and dict(f)['NAME'].rstrip(b'\0')==CELL.encode())
    points=[GROUND[:3],(135,580,-263),(110,745,-263),(110,914,-263),(150,1010,-263),
            (248,1044,-263),(332,1044,-263),(391,950,-263),
            (391,868,-215),(391,788,-135),(391,708,-55),(391,622,-7),
            (306,545,-7),UPPER[:3],(-22,552,-7),(-287,552,-7),
            (391,575,-263),(391,708,-311),(391,788,-391),(391,868,-471),
            (391,949,-519),(391,1044,-519),(135,1044,-519),(-122,1044,-519),
            (-213,1044,-519),(-349,1044,-519),(-553,1044,-519),
            (135,1137,-519),(135,1220,-519),(220,1283,-519),
            (-121,1137,-519),(-121,1220,-519),(-221,1292,-519),
            (-121,952,-519),(-121,866,-519),(-242,688,-519),
            (135,952,-519),(135,866,-519),(127,702,-519),
            (-130,720,-263),(-251,815,-263),(-233,990,-263),(0,1010,-263),
            (-290,1010,-263),(-290,1224,-263),(30,1224,-263),(200,1224,-263),(200,1300,-263),(300,1300,-263)]
    routes=(range(8),(7,8,9,10,11,12,13,14,15),(1,16,17,18,19,20,21,22,23,24,25,26),
            (22,27,28,29),(23,30,31,32),(23,33,34,35),(22,36,37,38),(2,39,40,41,42,4),(42,43,44,45),(44,46,47,48))
    return grid(fields,points,routes)


def street_grid(nodes,edges,removed):
    # Node numbers are from the original Balmora grid, before guild renumbering.
    # Move the two approaches and their stair to the new street line.
    for i in (71,96):
        x,y,z,*tail = nodes[i]
        nodes[i]=(x-ADVANCE,y,z,*tail)
    # Ground lane from the front porch around the right flank. Keep both
    # cross-street connections on the outside of the new corner.
    # X/Y below follow the building axes, Z is the street or stair height.
    for i,x,y,z in ((72,880,-983,504),(97,582,-976,649),(98,930,-253,482),
                    (100,914,420,270),(107,171,420,252)):
        nodes[i]=(round(3255.586+y),round(4581.978-x),z,*nodes[i][3:])
    # The midpoint of the old bridge and the buried length of its approaches.
    removed.update((69,70,74,77,78,95))
    edges[71].remove(72)
    edges[72].remove(71)
    for a,b in ((94,96),(72,97),(71,73)):
        edges[a].append(b)
        edges[b].append(a)
