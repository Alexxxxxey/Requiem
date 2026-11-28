"""The Balmora Fighters Guild: its reflected facade, native rooms and drill floor."""
import math
import struct

from build_ore_placement import cstring, record, split_reference_fields
from build_property_catalog import records
from requiem_cities_mages_guild import (
    FRONT_DEPTH, STOREY_RISE, changed, deleted, front_offset, guild_room_tiles,
    master_ref, moved, partitions, placement_writer,
)

GUILD = 'Balmora, Guild of Fighters'
SHELL_BASE = 'rqcity_balmora_fighters_mirrored'
SHELL_MESH = r'rqcity\balmora_fighters_mirrored.nif'
STREET_DOOR, INNER_DOOR = 0x8029, 0xdd8d
INSIDE = (253,-64,-117,0,0,math.pi/2)
OUTSIDE = (-22322,-13732,509,0,0,3*math.pi/2)
ENTRY_CORNER = 'rqcity_fighters_entry_corner'
ENTRY_CORNER_MESH = r'rqcity\fighters_entry_corner.nif'
WALL_POST = 'rqcity_fighters_wall_post'
WALL_POST_MESH = r'rqcity\fighters_wall_post.nif'
# The street door is in the end bay. A mirrored stock corner keeps the other
# outside wall closed; replacing a corner with room_center would leave a hole.
ENTRY_TILE = (-512,0,-128)
ENTRY_POSE = (168,-64,0,0,0,math.pi)
FLOORS = (('TTTT','TTTT','TTaT'), ('HHbO','HHHO','HHaO'),
          ('RRbR','RRRR','RcRR'), ('SSSE','SSSE','LcPP'))
OPEN = ({('v',3,2)}, {('v',2,2),('v',2,0)}, {('v',3,0),('v',2,2)}, {('v',1,2)})
DOORS = (set(),{('v',3,1)},set(),{('v',3,1),('h',2,2),('h',0,2)})
FLIGHTS = ((0,-512,-256,180),(0,0,0,0),(-256,-512,256,180))
REMOVED_HATCHES = frozenset((0x4bdd9,0x4bdda))
WORK_POSTS = {0x1081a:(480,-15,-117,0,0,math.pi)}
ROOM_DOORS = {0x877:'eydis fire-eye',0x87b:'hasphat antabolis'}
# User-directed removals, scoped to these placements in this cell only.
# No base records or external dependency files are edited.
REMOVED_FURNISHINGS = {
    0x70561:'com_chest_02_fg_supply',
    0x5c58b:'torch_157',0x5c58c:'flame light_64',
    0x5c58d:'furn_com_torch_ring_01',
    0xddc6:'furn_crate_open_01',0xddc9:'furn_crate_open_01',
    0x4bde7:'urn_01',
    0x4bde9:'com_sack_02_pos',0x4bdea:'com_sack_02_pos',
    0xddbf:'com_sack_01_ingred',
}
ARMOURY_DOOR = 0x85a
ARMOURY_LOCK_LEVEL = 100  # Native world difficulty; existing Security config resolves Master.
SLEEPING_ENTRY_DOOR = 0x3a01


def world_point(x,y,z):
    # The native residents' posts define our origin and storey heights.
    return 296-y,448+x,z+128


def world_piece(piece):
    name,x,y,z,yaw = piece
    return name,*world_point(x,y,z),yaw-90


def fit_entry_graph(nodes,edges):
    """Route the old door-bay node around the relocated writing group."""
    entry=next(i for i,n in enumerate(nodes)if n[:3]==(296,-64,-123))
    desk=next(i for i,n in enumerate(nodes)if n[:3]==(296,192,-123))
    assert desk in edges[entry]and entry in edges[desk]
    nodes[desk]=(520,192,-123,*nodes[desk][3:])
    bypass=len(nodes);nodes.append((520,-64,-123,0,0,0))
    edges.append([entry,desk])
    edges[entry]=[bypass if i==desk else i for i in edges[entry]]
    edges[desk]=[bypass if i==entry else i for i in edges[desk]]


def fit_street_graph(nodes,edges,street,origin,ground):
    """Keep the nearby street graph outside the expanded front/side walls."""
    if street!=(-3,-2):return
    c,s=math.cos(origin[5]),math.sin(origin[5])
    def local(n):
        dx=n[0]+street[0]*8192-origin[0];dy=n[1]+street[1]*8192-origin[1]
        return c*dx-s*dy,s*dx+c*dy
    def point(x,y,tail=(1,0,0)):
        wx=origin[0]+c*x+s*y;wy=origin[1]-s*x+c*y
        return (round(wx-street[0]*8192),round(wy-street[1]*8192),round(ground(wx,wy)),*tail)
    sides=set();fronts=set()
    for i,n in enumerate(nodes):
        x,y=local(n)
        if -800<x<-500 and -540<y<405:
            nodes[i]=point(-836,y,n[3:]);sides.add(i)
        elif -500<x<100 and -600<y<405:
            nodes[i]=point(x,-650,n[3:]);fronts.add(i)
        elif 200<x<350 and -600<y<-540:
            nodes[i]=point(271,-620,n[3:])
    corner=len(nodes);nodes.append(point(-836,-650));edges.append([])
    right=len(nodes);nodes.append(point(432,-650));edges.append([])
    original=[(i,j)for i,row in enumerate(edges[:-2])for j in row if i<j]
    def connect(i,j):
        if j not in edges[i]:edges[i].append(j)
        if i not in edges[j]:edges[j].append(i)
    for i,j in original:
        a,b=local(nodes[i]),local(nodes[j]);via=None
        if(i in sides and b[1]<-540)or(j in sides and a[1]<-540):via=corner
        elif(i in fronts and b[0]>400 and b[1]>-540)or(j in fronts and a[0]>400 and a[1]>-540):via=right
        if via is not None:
            edges[i].remove(j);edges[j].remove(i);connect(i,via);connect(via,j)
    connect(corner,right)


def exterior(refs):
    parts = []
    by_id = {struct.unpack('<I',dict(block)['FRMR'])[0]:block for block in refs}

    def source(i):
        rid=dict(by_id[i])['NAME'].rstrip(b'\0').decode().lower()
        return master_ref(refs,i,rid)

    def pose(i):
        return struct.unpack('<6f',dict(source(i))['DATA'])

    mage, fighter = pose(0xa0bb),pose(STREET_DOOR)
    angle = pose(0x4a5a)[5]
    c,s = math.cos(2*angle),math.sin(2*angle)

    def mirror(i, distance=0, rise=0):
        x,y,z,*_ = pose(i)
        ox,oy = front_offset(distance)
        dx,dy = x-mage[0]+ox,y-mage[1]+oy
        return fighter[0]-c*dx+s*dy, fighter[1]+s*dx+c*dy, fighter[2]+z-mage[2]+rise

    shell=master_ref(refs,0x1ae3,'ex_hlaalu_b_21')
    parts.extend(changed(shell,NAME=cstring(SHELL_BASE),DATA=struct.pack('<6f',*mirror(0x4a5a),0,0,angle)))
    door=source(STREET_DOOR)
    parts.extend(changed(door,DATA=moved(dict(door)['DATA'],*front_offset(FRONT_DEPTH)),
                         DODT=struct.pack('<6f',*INSIDE)))
    for i in (0x8033,0xa0ba,0x7fd6):
        parts.extend(deleted(source(i)))
    for i,other,depth,rise in ((0xa1e6,0xa1e5,256,STOREY_RISE),(0xa1e7,0xa1e8,256,STOREY_RISE),
                               (0x5b658,0x5a963,-13,0),(0x5a962,0x5b659,-13,0),
                               (0x74d59,0x5a963,-32,40)):
        block=source(i)
        x,y,z=mirror(other,depth,rise)
        if i==0xa1e7:  # Clear the raised entrance surround.
            x-=100*math.cos(angle)
            y+=100*math.sin(angle)
        parts.extend(changed(block,DATA=struct.pack('<6f',x,y,z,*pose(i)[3:])))
    for i in range(0xa1c2,0xa1c6):
        block=source(i)
        parts.extend(changed(block,DATA=moved(dict(block)['DATA'],*front_offset(20))))
    return parts


# Move native stock, furnishings and loose items as groups. Retain the original
# form IDs and ownership, including Hasphat's named chests.
# The explicit REMOVED_FURNISHINGS map supersedes preservation for those props.
GROUPS = (
    ((1312,742),(342,697),768,(0xdd95,0x4bddb)),
    ((1226,796),(469,726),768,tuple(range(0xdd97,0xdd9c))),
    ((1318,611),(315,494),768,(0xdd9c,)),
    ((1022,610),(682,750),768,tuple(range(0xdd9e,0xdda2))),
    ((1072,510),(583,552),768,(0xdd9d,)),
    ((243,-489),(357,38),768,(0xddc7,0x4bddf,0x4bde2,0xddcb)),
    ((206,-202),(277,214),768,(0xddc6,)),
    ((444,-489),(626,38),768,(0xddc8,0x4bde0,0x4bde1,0xddca,0xddc9)),
    ((1025,0),(808,691),0,(*range(0xddb9,0xddc0),0x511c5,0x511c6)),
    ((197,-58),(290,-102),0,(0xddaf,0xddb0,0xddb4,0xddb5)),
    ((202,201),(653,-88),0,(0xdde8,0xdde9,0x5c582)),
    ((-50,-59),(302,700),512,(0xddf4,0xddee,0xddef,0xddf0,0xddf3)),
    ((1327,-56),(815,720),512,(0xdded,0xddf7,0xddf9,0xddfa)),
    ((1341,-15),(478,592),512,(0xddf1,)),
    ((1282,-63),(574,592),512,(0xddf2,)),
    ((3,-67),(478,443),512,(0xddf5,)),
    ((-65,-19),(574,443),512,(0xddf6,)),
    ((186,757),(235,696),0,(0xddb1,)),
    ((186,313),(235,311),0,(0xddb2,)),
    ((769,819),(302,-96),512,(0x76004,)),
)
NATIVE_POSTS = frozenset(range(0x1081a,0x1081f))
IN_PLACE = (NATIVE_POSTS-WORK_POSTS.keys()) | {0x46ea4,0x70561,0x5c566,0x5c567,0x5c569,0x5c576,
                           0xdde5,0xdde6,*range(0xdda2,0xdda8),0xddab,0xddac}


def furnishings():
    guild='Fighters Guild'
    # Training floor: sparring mats in the middle, range along the far wall.
    for x,y,yaw in ((291,-84,200),(472,-93,170)):
        yield 't_com_furn_practicedummy',x,y,-274,yaw,None
    yield 'ab_furn_pracmarkstarget01',640,-95,-378,180,None
    yield 'ab_furn_weprackstanding',867,624,-370,270,None
    yield 'furn_de_tapestry_06',528,809,-151,180,None
    yield 't_de_furn_tapestryhla_03',394,-163,-154,0,None
    yield 't_bre_furn_coatofarms_fightersg',582,-179,-222,180,None
    yield 'ab_o_crate01wepdunmer',852,62,-347,6,guild
    # Ground floor: repair station, issue desk, records, and a public bench.
    yield 't_com_var_anvil_01',846,-79,-122,10,None
    yield 'ab_furn_weprackstanding',616,-136,-115,0,None
    yield 'ab_furn_demidtable04',794,-109,-92,0,None
    yield 't_com_hammer_04',790,-107,-54,55,guild
    yield 'furn_de_r_table_07',352,665,-94,0,None
    yield 'ab_o_satchelwriting',317,669,-58,14,guild
    yield 'ab_misc_deblueinkwell_01',393,667,-55,0,guild
    yield 'misc_quill',382,680,-62,10,guild
    yield 'furn_de_p_bench_03',519,733,-99,0,None
    yield 'furn_de_rug_big_05',460,385,-123,0,None
    yield 't_bre_furn_coatofarms_fightersg',354,819,24,0,None
    yield 'ab_o_crate01wepimperial',729,696,-91,0,guild
    # Stable own reference identities; the reviewed final poses below put the
    # working group in reception and the bed on the residential floor.
    yield 'active_de_r_bed_01',660,-92,165,0,'eydis fire-eye'
    yield 'misc_uni_pillow_01',735,-92,192,0,'eydis fire-eye'
    yield 'furn_de_p_chair_01',292,10,170,0,None
    yield 'furn_de_rug_big_09',450,97,133,0,None
    yield 'ab_furn_demidscrollrack',378,-136,210,0,None
    # Dining floor: a common table with the original four stools and two chairs.
    yield 't_nor_furnm_table_02',530,517,168,0,None
    for x in (478,574):
        for y in (483,551):
            yield 't_com_woodplate_b01',x,y,205,0,guild
            yield 'misc_de_tankard_01',x+19,y,209,12,guild
    for x,yaw in ((372,270),(688,90)):
        yield 'furn_com_rm_chair_03',x,517,169,yaw,None
        yield 't_com_woodplate_b01',530+(106 if x>530 else -106),517,205,0,guild
    yield 'com_cupboard_01_wood_ut',848,623,160,90,guild
    yield 'ingred_bread_01',813,714,200,13,guild
    yield 'ab_misc_degreenbowl',300,693,198,0,guild
    # Dormitory: a shared gear stand, personal storage and Hasphat's reading nook.
    yield 'ab_furn_weprackstanding',536,-132,397,0,None
    yield 'ab_furn_demidtable04',766,-64,420,0,None
    yield 'ab_o_satchelwriting',764,-61,456,4,guild
    yield 'furn_de_p_chair_01',468,632,426,180,None
    yield 'bk_mysteriousakavir',452,723,459,20,'hasphat antabolis'
    for floor,points in ((-379,((381,230),(604,650),(690,50))),
                         (-123,((448,162),(514,610),(784,29))),
                         (133,((524,-12),(532,517),(838,610))),
                         (389,((461,25),(491,617),(802,674)))):
        for x,y in points:
            yield 'light_de_lantern_03_200',x,y,floor+201,0,None
            yield 'furn_de_rope_03',x+2,y+2,floor+221,0,None


def cell(master,bases):
    for kind,fields,_ in records(master):
        if kind=='CELL' and fields[0][1].rstrip(b'\0').lower()==GUILD.lower().encode():
            header,refs=split_reference_fields(fields)
            break
    else:
        raise ValueError(f'Missing {GUILD}')
    parts=changed([e for e in header if e[0]!='NAM0'],
                  AMBI=bytes((102,96,84,0,88,74,59,0))+dict(header)['AMBI'][8:])
    translations={i:(bx-ax,by-ay,dz) for (ax,ay),(bx,by),dz,ids in GROUPS for i in ids}
    for raw in refs:
        row=dict(raw)
        i,=struct.unpack('<I',row['FRMR'])
        if i in IN_PLACE and i not in REMOVED_FURNISHINGS:
            continue
        name=row['NAME'].rstrip(b'\0').decode().lower()
        block=master_ref([raw],i,name)
        z=struct.unpack('<6f',row['DATA'])[2]
        if i in REMOVED_FURNISHINGS:
            assert name==REMOVED_FURNISHINGS[i]
            parts.extend(deleted(block))
        elif i in (INNER_DOOR,0x5c57c):
            pose=struct.pack('<6f',*ENTRY_POSE)
            if i==INNER_DOOR:
                block=changed(block,NAME=cstring('in_hlaalu_loaddoor_01'),DODT=struct.pack('<6f',*OUTSIDE))
            parts.extend(changed(block,DATA=pose))
        elif i in WORK_POSTS:
            parts.extend(changed(block,DATA=struct.pack('<6f',*WORK_POSTS[i])))
        elif i in REMOVED_HATCHES or (z < -460 and name.startswith('in_hlaalu_')):
            # Remove both teleport endpoints and the whole hidden room shell.
            # Surviving furnishings/stock are rehomed below; explicit removals above win.
            parts.extend(deleted(block))
        elif z < -460 or i in (0x5c58b,0x5c58c,0x5c58d):
            parts.extend(changed(block,DATA=moved(row['DATA'],-512,-512,512)))
        elif i in translations:
            parts.extend(changed(block,DATA=moved(row['DATA'],*translations[i])))
        else:
            parts.extend(deleted(block))
    put=placement_writer(parts,bases)
    for i,p in enumerate(guild_room_tiles(FLOORS,None),0x800):
        if p[1:4] == ENTRY_TILE:
            p=(ENTRY_CORNER,*ENTRY_TILE,0)
        put(i,world_piece(p))
    for i,p in enumerate(FLIGHTS,0x840):
        put(i,world_piece(('in_hlaalu_hall_stairsl',*p)))
    # The barracks entry and its outer end post use dedicated references.
    # The opposite end shares the stair-side post with the adjacent wall.
    entry_parts={
        ('in_hlaalu_doorjamb',-512,-384,384,90):0x3a00,
        ('in_hlaalu_door',-576,-384,384,90):SLEEPING_ENTRY_DOOR,
        ('in_hlaalu_room_post',-640,-384,384,0):0x3a02,
    }
    regular=iter(range(0x850,0x900))
    for p in partitions(FLOORS,OPEN,DOORS):
        i=entry_parts[p] if p in entry_parts else next(regular)
        if i==0x3a02:
            p=(WALL_POST,*p[1:])
        if i in (0x85a,0x877):
            # Open into the common hall, clearing both the shallow store's
            # stock row and Eydis's bedside aisle. Hasphat opens inward so
            # the two upper leaves cannot close off their shared landing.
            p=('in_hlaalu_door',128,-192,p[3],180)
        put(i,world_piece(p),ROOM_DOORS.get(i))
        if i==ARMOURY_DOOR:
            parts.insert(len(parts)-1,('FLTV',struct.pack('<i',ARMOURY_LOCK_LEVEL)))
    for i,(*p,owner) in enumerate(furnishings(),0x900):
        put(i,p,owner)
    from requiem_cities_interior_refit import refine
    return record('CELL',refine(parts,bases,'fighters',refs))
