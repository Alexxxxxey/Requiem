"""The Balmora guild facade and the four stacked levels of its interior."""
import json
import math
from pathlib import Path
import struct

from requiem_cities_bay import BAY_TILES, STREET_TILE_Y
from requiem_cities_mages_furnishings import decorate_guild
from build_ore_placement import cstring, record, split_reference_fields
from build_property_catalog import records

GUILD = 'Balmora, Guild of Mages'
ENCHANTING_TABLE = 'rqcity_guild_enchanting_table'
SIDE_DOOR, SIDE_JAMB = 0xde0f, 0x5c5e3
OLD_STREET_DOOR, OLD_SHORT_STEPS, SHELL = 0x8027, 0x4aa4, 0x4a5a
SHELL_BASE = 'rqcity_balmora_mages_closed_wing'
SHELL_MESH = r'rqcity\balmora_mages_closed_wing.nif'
FRONT_DEPTH = 256
# Match the existing four-level envelope and keep full standing clearance in
# the shared lane. The entrance leaf comes forward within its native reveal.
FIT_SIDE_SHIFT = 64
FIT_ENTRY_ADVANCE = 64
RECEPTION_ARRIVAL_Z = -244
GALLERY_DOOR, GALLERY_JAMB, GALLERY = 0xa3b8, 0x5c5e4, 0x84f6
MAIN_DOOR, MAIN_JAMB, STREET_MAIN, STREET_GALLERY = 0xa3b6, 0x5c5e2, 0xa0bb, 0x802b
STOREY_RISE = 256


def master_ref(refs, index, original):
    """Validate a source placement and qualify its refnum for the first master."""
    for block in refs:
        row = dict(block)
        if row.get('FRMR') == struct.pack('<I', index):
            if row['NAME'].rstrip(b'\0').decode().lower() != original:
                raise ValueError(f'Unexpected base for Balmora guild reference {index:#x}')
            return [(tag, struct.pack('<I', 0x01000000 | index) if tag == 'FRMR' else val)
                    for tag, val in block]
    raise ValueError(f'Missing Balmora guild reference {index:#x}')


def changed(block, **fields):
    return [(tag,fields.get(tag,val)) for tag,val in block if fields.get(tag,val) is not None]


def moved(pose, dx=0, dy=0, dz=0):
    x,y,z,rx,ry,rz = struct.unpack('<6f',pose)
    return struct.pack('<6f',x+dx,y+dy,z+dz,rx,ry,rz)


def deleted(block):
    row = dict(block)
    return [('FRMR', row['FRMR']), ('NAME', row['NAME']), ('DELE', bytes(4))]


def front_offset(distance):
    # Local -Y of the placed shell advances towards the street.
    yaw = 1.54995
    return -distance*math.sin(yaw), -distance*math.cos(yaw)


def fitted_exit(pose):
    dx,dy=front_offset(FRONT_DEPTH+FIT_ENTRY_ADVANCE)
    sx,sy=front_offset(FIT_SIDE_SHIFT)
    return moved(pose,dx-sy,dy+sx)


def guild_exterior(refs):
    def source(n, rid):
        return master_ref(refs,n,rid)
    shell = source(SHELL,'ex_hlaalu_b_11')
    angle = struct.unpack('<6f',dict(shell)['DATA'])[5]
    parts = changed(shell, NAME=cstring(SHELL_BASE))
    for index, base in [(OLD_STREET_DOOR, 'hlaalu_loaddoor_ 02'), (OLD_SHORT_STEPS, 'ex_hlaalu_dsteps_03'),
                        (STREET_GALLERY, 'hlaalu_loaddoor_ 02'), (GALLERY, 'ex_hlaalu_bal_02')]:
        parts.extend(deleted(source(index,base)))
    door = source(STREET_MAIN,'hlaalu_loaddoor_ 02')
    row = dict(door)
    arrival=struct.unpack('<6f',row['DODT'])
    arrival=struct.pack('<6f',arrival[0],arrival[1]-FRONT_DEPTH,RECEPTION_ARRIVAL_Z,*arrival[3:])
    parts.extend(changed(door, DATA=moved(row['DATA'],*front_offset(FRONT_DEPTH+FIT_ENTRY_ADVANCE)),
                         DODT=arrival))
    # Move the roof beams with the facade; mount the sign and light on its
    # street elevation. Keep the existing crates together, clear of the plinth.
    for index,base,depth in ((0xa1e5,'ex_hlaalu_pole_01',256),(0xa1e8,'ex_hlaalu_pole_01',256),
                             (0x5a963,'furn_imp_signbase_02',-13),(0x5b659,'active_sign_c_guildm_01',-13),
                             (0xa1bc,'crate_01_random_pos',20),(0xa1bd,'crate_02_random_pos',20),
                             (0xa1be,'crate_01_random_pos',20),(0xa1bf,'crate_02_random_pos',20)):
        block = source(index,base)
        rise = STOREY_RISE if base == 'ex_hlaalu_pole_01' else 0
        dx,dy=front_offset(depth)
        if index==0xa1e5:
            # Shift the projecting beam clear of the curved parapet.
            dx-=126*math.cos(angle)
            dy+=126*math.sin(angle)
        parts.extend(changed(block,DATA=moved(dict(block)['DATA'],dx,dy,dz=rise)))
    light = source(0x753d7,'light_de_lantern_08_177_01')
    bracket = dict(source(0x5a963,'furn_imp_signbase_02'))
    x,y,z = struct.unpack('<6f',bracket['DATA'])[:3]
    rx,ry,rz = struct.unpack('<6f',dict(light)['DATA'])[3:]
    dx,dy = front_offset(-32)
    parts.extend(changed(light,DATA=struct.pack('<6f',x+dx,y+dy,z+40,rx,ry,rz)))
    # Local +X moves away from the Fighters facade, leaving space for the
    # corrected upper shoulder instead of pinching the pedestrian lane.
    sx,sy=FIT_SIDE_SHIFT*math.cos(angle),-FIT_SIDE_SHIFT*math.sin(angle)
    return [(tag,moved(value,sx,sy)if tag=='DATA'else value)for tag,value in parts]


# Idle posts are original Morrowind references. Yaw is clockwise from north.
RESIDENT_POSTS = {
    0x1081f: ('masalinie merian', -386, -60, 262, 140),
    0x10820: ('marayn dren', 220, -438, -250, 310),
    0x10821: ('sharn gra-muzgob', -455, -294, 262, 325),
    0x10822: ('ajira', -438, -420, -506, 30),
    0x10823: ('estirdalin', -255, -207, 262, 220),
    0x10824: ('ranis athrys', 123, 36, -250, 180),
    0x10825: ('galbedir', 137, -452, 6, 335),
}

# Each group moves around its original support's pivot, so books, soul gems,
# tools and hidden reports retain their positions relative to the furniture.
# (source XY, destination XY, rise, rotation, native reference numbers)
NATIVE_GROUPS = (
    # Consultation room: lectern, audience, and Marayn's desk at the back.
    ((376,-432), (124,-36), 512, 0, (0xfac1,)),
    ((529,-534), (230,-169), 512, 0, (0xde5c,)),
    ((217,-541), (14,-169), 512, 0, (0xde5d,)),
    ((217,-653), (14,-305), 512, 0, (0xde5e,)),
    ((529,-644), (230,-305), 512, 0, (0xde5f,)),
    ((-173,-742), (205,-548), 512, 0, (0xde4c,0xde4f,0x76006,0x76007,0x76008)),
    ((-16,-672), (166,-405), 512, 0, (0x72f30,)),
    ((-254,-103), (-56,-542), 0, 0, (0x70562,)),
    # Ajira and her original tools occupy the west basement laboratory.
    ((-490,-849), (-458,-550), 256, 0, (0xde1e,*range(0xde6c,0xde70),0xde8a,0x5c5d3)),
    ((-770,-726), (-551,-285), 256, 90, (*range(0xde21,0xde30),0xde8b,0xde8c,0x5c5d4)),
    ((-656,-705), (-530,-164), 256, 0, (0xde89,)),
    ((-444,-719), (-318,-549), 256, 0, (0x51115,)),
    ((-532,56), (44,-551), 0, 180, (0x5f5d5,0xa3bd,0xa3bf,0xa3c0,*range(0x71cfd,0x71d08),0x72974)),
    ((-415,66), (304,-370), 0, 0, (0x74983,)),
    # Move the rack of bottles and crockery to the dining room. The
    # potion stock and Sharn's original quest chest belong in the laboratory.
    ((572,-1640), (8,-561), 256, 90, (0xde7f,*range(0xde99,0xdebd))),
    ((608,-1408), (-182,-514), 256, 0, (0xde80,0xdebd,0xdebe,0x51116,0x15317)),
    # Move the hidden reports together with their disguises into storage recesses.
    ((316,-187), (-489,18), -256, 0, (0xde12,0xde14,0x5f5d7)),
    ((-305,-1404), (-532,-496), 768, 0, (0xde88,0x5f5d8)),
    # Two of the dormitory bunks are the guild's own beds and pillows.
    ((39,-1635), (-508,46), 768, 90, (0xde81,0x46ea6,0x46ea8)),
    ((39,-1405), (-508,-133), 768, 90, (0xde82,0x46ea5,0x46ea7)),
    # Library: travelling desk, guild histories and the reading table.
    ((-821,-859), (-261,39), 1024, 90, (0xde1d,)),
    ((-130,-1036), (-255,-207), 1024, 0, (0x5f7d4,)),
    ((256,-288), (-512,56), 1024, 0, (0xde61,*range(0xde62,0xde68))),
    ((-167,-470), (-332,-432), 1024, 0, (0xde51,0xde54,0x76005)),
    ((-166,-538), (-332,-542), 1024, 0, (0xde52,)),
    ((-174,-405), (-332,-322), 1024, 0, (0xde53,)),
)


# Explicitly removed loose laboratory samples; ingredient records/recipes and
# container stock remain intact. Requested during the visual room review.
REMOVED_LAB_SAMPLES = {0xde2d: 'ingred_emerald_01', 0xde6d: 'ingred_scrap_metal_01'}

# Explicit user request: remove this Balmora supply chest, not its shared base
# or the supply chests in other guild halls. Merchant/quest stock stays intact.
REMOVED_RECEPTION_STOCK = {0x70562: 'com_chest_02_mg_supply'}


def interior_overrides(refs):
    moves = {i:(anchor,dest,dz,turn) for anchor,dest,dz,turn,items in NATIVE_GROUPS for i in items}
    removed = {**REMOVED_LAB_SAMPLES, **REMOVED_RECEPTION_STOCK}
    parts = []
    found = set()
    for raw in refs:
        row = dict(raw)
        index, = struct.unpack('<I',row['FRMR'])
        if index in (MAIN_DOOR,MAIN_JAMB,0x46ea9):
            continue
        name = row['NAME'].rstrip(b'\0').decode().lower()
        block = master_ref([raw],index,name)
        if index in removed:
            assert name == removed[index] and index in moves
            parts.extend(deleted(block))
            found.add(index)
            continue
        if index in RESIDENT_POSTS:
            expected,x,y,z,yaw = RESIDENT_POSTS[index]
            if name != expected:
                raise ValueError(f'Wrong resident for {index:#x}: {name}')
            pose = (x,y,z,0,0,math.radians(yaw))
        elif index in moves:
            (ax,ay),(tx,ty),dz,turn = moves[index]
            x,y,z,rx,ry,rz = struct.unpack('<6f',row['DATA'])
            angle = math.radians(turn)
            c,s = math.cos(angle),math.sin(angle)
            pose = (tx+c*(x-ax)+s*(y-ay),ty-s*(x-ax)+c*(y-ay),z+dz,rx,ry,rz+angle)
        else:
            parts.extend(deleted(block))
            continue
        parts.extend(changed(block,DATA=struct.pack('<6f',*pose)))
        found.add(index)
    if found != moves.keys() | RESIDENT_POSTS.keys():
        raise ValueError('Missing native guild reference')
    return parts


def stationary_tutor(defs, russian=False):
    # The other six native residents already have a zero-radius idle package.
    kind,fields = defs['estirdalin']
    idle, = [value for tag,value in fields if tag == 'AI_W']
    name = 'Эстирдалин' if russian else 'Estirdalin'
    return record(kind,changed(fields,FNAM=cstring(name,'cp1251'),AI_W=bytes(2)+idle[2:]))


GUIDE_NAMES = {
    'erranil': ('Erranil','Эрраниль'), 'iniel': ('Iniel','Иниэль'),
    'flacassia fauseius': ('Flacassia Fauseius','Флакассия Фаузейус'),
    'emelia duronia': ('Emelia Duronia','Эмелия Дурония'),
}


def enchanting_station(defs, russian=False):
    kind,fields = defs['ab_furn_enchantmat']
    name = 'Стол зачарования' if russian else 'Enchanting Table'
    return record(kind,changed(fields,NAME=cstring(ENCHANTING_TABLE),
                               FNAM=cstring(name,'cp1251'),SCRI=None))


def guild_guide_arrivals(defs, russian=False):
    # Vanilla guide destinations are absolute interior coordinates. The former
    # arrival platform was in a side cell of the old floor plan.
    result = []
    for guide,names in GUIDE_NAMES.items():
        kind, fields = defs[guide]
        fields = list(fields)
        matches = [i-1 for i,(tag,value) in enumerate(fields) if tag=='DNAM'
                   and value.rstrip(b'\0').lower()==GUILD.lower().encode() and i and fields[i-1][0]=='DODT']
        if kind != 'NPC_' or len(matches) != 1:
            raise ValueError(f'Missing Balmora transport on {guide}')
        i, = matches
        rotation = struct.unpack('<6f',fields[i][1])[3:]
        fields[i] = ('DODT',struct.pack('<6f',-450,-495,-244,*rotation))
        result.append(record(kind,changed(fields,FNAM=cstring(names[int(russian)],'cp1251'))))
    return result


def guild_quest_destination(master):
    """Move Galbedir's lower-floor visit with Marayn and his quest marker."""
    for kind,fields,_ in records(master):
        if kind != 'SCPT' or dict(fields)['SCHD'].split(b'\0')[0].lower() != b'galbedirscript':
            continue
        row = dict(fields)
        text, code = row['SCTX'], row['SCDT']
        for source, target in QUEST_TRAVEL:
            def instruction(p):
                return ('AiTravel %d %d %d 0' % p).encode()
            before = struct.pack('<H3f',0x10f8,*source)
            if text.count(instruction(source)) != 1 or code.count(before) != 1:
                raise ValueError('Unexpected native Galbedir travel instruction')
            text = text.replace(instruction(source),instruction(target))
            code = code.replace(before,struct.pack('<H3f',0x10f8,*target))
        return record(kind,changed(fields,SCTX=text,SCDT=code))
    raise ValueError('Missing native Galbedir script')


QUEST_TRAVEL = (((-26,-660,-750),(166,-405,-250)), ((-545,-75,15),(137,-452,6)))


REPORT_CLUES = {
    '1356145981950525701': (
        'galbedir',
        "Yes, I stole the reports, and I'm proud of it. I hid one under the wardrobe "
        "in the common sleeping quarters, and the other in the dining room downstairs, "
        "on the bottom shelf of the crockery rack, behind the folded towels. "
        "Ajira is so busy with her ingredients that she'll never think to look there.",
        'Да, я украла отчеты. И горжусь этим. Один я спрятала под шкафом в общей спальне, '
        'а второй — в столовой внизу, на нижней полке стеллажа с посудой, за сложенными '
        'полотенцами. Ажира так занята своими @ингредиентами#, что ей и в голову не придет искать там.'),
    '26897324471604913765': (
        'ranis athrys',
        'Unpleasant business. When I was an Associate here, we had to write reports, '
        "too, and jealous rivals sometimes stole them. As for Ajira's scroll, someone "
        'saw Galbedir at the crockery rack in the dining room downstairs. '
        'Check the bottom shelf, behind the folded towels.',
        'Это очень неприятная ситуация. Когда я была здесь Начинающей, мы тоже составляли '
        'отчеты, и завистливые соперники порой их крали. Что до @свитка# Ажиры — кто-то '
        'видел, как Гальбедир возилась у стеллажа с посудой в столовой внизу. '
        'Осмотрите нижнюю полку, за сложенными полотенцами.'),
}


def guild_report_dialogue(master, russian=None):
    """Change clue text only, including Requiem's existing social successes.

    INFO IDs are textual overrides, not new social branches. Keep every source
    filter/link/result byte. The base follows the native topic's language;
    explicit False/True supply English/Russian for localized builds and checks.
    """
    root=Path(__file__).resolve().parents[1]
    found={};topic=None
    for kind,fields,_ in records(master):
        if kind=='DIAL':topic=fields
        elif kind=='INFO':
            iid=dict(fields)['INAM'].rstrip(b'\0').decode()
            if iid in REPORT_CLUES:found[iid]=(topic,fields)
    assert set(found)==set(REPORT_CLUES)
    topics={dict(d)['NAME'] for d,f in found.values()};assert len(topics)==1
    dial=next(iter(found.values()))[0]
    if russian is None:russian=next(iter(topics)).rstrip(b'\0').decode('cp1251').lower()=='украденные отчеты'
    out=[record('DIAL',dial)]
    for iid,(d,fields) in found.items():
        assert dict(fields)['ONAM'].rstrip(b'\0').decode().lower()==REPORT_CLUES[iid][0]
        out.append(record('INFO',changed(fields,NAME=cstring(REPORT_CLUES[iid][2 if russian else 1],'cp1251'))))
    # Match the canonical RU source text, not generated ordinal IDs. Rebuilding
    # the mass speechcraft table may renumber its successes without changing
    # the quest's original INFO IDs or the native filters/result scripts.
    source=json.loads((root/'tools/speechcraft_source_ru.json').read_text())['topics']
    originals={row['target']['id']:row['target']['text'] for row in source
               if row['target']['id'] in REPORT_CLUES}
    successes={iid:0 for iid in REPORT_CLUES}
    for kind,fields,_ in records(root/'Requiem_RU.omwaddon'):
        if kind!='INFO':continue
        f=dict(fields)
        for iid,clue in REPORT_CLUES.items():
            if (f.get('ONAM',b'').rstrip(b'\0').decode().lower()==clue[0]
                    and f.get('NAME',b'')==cstring(originals[iid],'cp1251')):
                assert f['INAM'].startswith(b'rq')
                out.append(record('INFO',changed(fields,NAME=cstring(clue[2 if russian else 1],'cp1251'))))
                successes[iid]+=1
    assert all(n==3 for n in successes.values()),successes
    return out


# Rows run from the rear wall to the street. Each square is a full Hlaalu module.
# Lowercase letters reserve the two-storey spaces occupied by native flights.
X = (-512, -256, 0, 256)
Y = (0, -256, -512)
Z = (-384, -128, 128, 384)
# The front flight lies diagonally across from the rear flight. Each main
# room can keep a two-by-two working area beside its stair landing.
FLOORS = (
    ('LaDD', 'LLDD', 'LLDD'),  # alchemy laboratory and dining room
    ('HaMM', 'HHMM', 'HbMM'),  # vestibule and consultations
    ('BBaT', 'BBTT', 'BbTT'),  # communal sleeping room and workshop
    ('IIaR', 'IIRR', 'IIRR'),  # library and Ranis's combined study and bedroom
)
# Edges are addressed at the left (v) or rear (h) side of a square.
DOOR_EDGES = (
    {('v',2,1)}, {('v',2,1)}, {('v',2,1)}, {('v',2,1)},
)
OPEN_EDGES = (
    {('v',2,0)}, {('v',1,0), ('v',1,2)},
    {('v',3,0), ('v',2,2)}, {('v',2,0)},
)
GUILD_STAIR_FLIGHTS = ((-256,0,-256,180), (-256,-512,0,0), (0,0,256,180))
# Full native-size TD flight/landing bays. Their upper room enclosure is open;
# the separate stock ceiling closes each upper bay without covering its hole.
GUILD_STAIR_BASE = 't_de_sethla_i_stairs_m_01'
GUILD_STAIR_CEILING = 't_de_sethla_i_ceiling_01'
GUILD_STAIR_FLOOR = 't_de_sethla_i_floor_01'
GUILD_STAIR_RAIL = 'in_hlaalu_room_rail'
OPEN_STAIR_BASES = frozenset((GUILD_STAIR_BASE, GUILD_STAIR_CEILING, GUILD_STAIR_FLOOR, GUILD_STAIR_RAIL))
# Public hall-facing panels that otherwise recreate the removed stair box.
# Keep the exterior closures, private partitions and all corner posts.
OPEN_STAIR_SIDE_WALLS = frozenset((0x55d, 0x560))


def floor_edges(level, floors=FLOORS, openings=OPEN_EDGES, doors=DOOR_EDGES):
    rows = floors[level]
    for r, row in enumerate(rows):
        for c, room in enumerate(row):
            for axis, dc, dr in (('v',1,0), ('h',0,1)):
                if c < dc or r < dr:
                    continue
                key = (axis,c,r)
                if room == rows[r-dr][c-dc] or key in openings[level]:
                    kind = 'open'
                elif key in doors[level]:
                    kind = 'door'
                else:
                    kind = 'wall'
                yield axis,c,r,kind


def guild_room_tiles(floors=FLOORS, entrance=(1,0,2), open_side=None):
    corners = {(0,0):90, (3,0):180, (0,2):0, (3,2):270}
    for level, rows in enumerate(floors):
        for r, row in enumerate(rows):
            for c, room in enumerate(row):
                if room.islower():
                    continue
                if (c,r) in corners:
                    piece = 'room_door1' if (level,c,r) == entrance else 'room_corner'
                    yaw = corners[c,r]
                elif r in (0,2):
                    piece,yaw = 'room_side', (0 if r == 0 else 180)
                elif c in (0,3):
                    piece,yaw = 'room_side', (270 if c == 0 else 90)
                else:
                    piece,yaw = 'room_center',0
                if (level,c,r) == open_side:
                    piece = 'room_center'  # The exterior doorjamb fills this edge.
                yield 'in_hlaalu_' + piece, X[c], Y[r], Z[level], yaw


def partitions(floors=FLOORS, openings=OPEN_EDGES, doors=DOOR_EDGES):
    for level, z in enumerate(Z):
        posts = set()

        def wall(x, y, yaw, door=False):
            for d in (-128,128):
                posts.add((x + (d if yaw else 0), y + (0 if yaw else d)))
            if door:
                yield 'in_hlaalu_doorjamb', x,y,z,yaw
                yield 'in_hlaalu_door', x-(64 if yaw else 0), y-(0 if yaw else 64), z,yaw
            else:
                yield 'in_hlaalu_wall', x,y,z,yaw

        for axis,c,r,kind in floor_edges(level,floors,openings,doors):
            if kind != 'open':
                east_west = axis == 'h'
                yield from wall(X[c]-(0 if east_west else 128),
                                Y[r]+(128 if east_west else 0),
                                90 if east_west else 0, kind == 'door')
        # A flight on an exterior edge replaces the room tile and its outer wall.
        for r in (0,2):
            for c,room in enumerate(floors[level][r]):
                if room.islower():
                    yield from wall(X[c], Y[r] + (128 if r == 0 else -128), 90)
        for x,y in sorted(posts):
            yield 'in_hlaalu_room_post', x,y,z,0


def furnishings():
    """Furniture coordinates use the measured pivots of the native meshes."""
    guild = 'Mages Guild'
    # The third bunk matches the two native bunks in NATIVE_GROUPS.
    yield 'active_de_p_bed_03',-508,-312,68.6,180,guild
    for z in (57,137):
        yield 'misc_uni_pillow_01',-576,-312,z,180,guild
    yield 'active_de_r_bed_01',223,-511,293,0,'ranis athrys'
    yield 'misc_uni_pillow_01',298,-511,320,0,'ranis athrys'

    # The length follows the room. Each chair has a side aisle, with its
    # knees clear of the three trestles and the plate directly ahead.
    yield 't_nor_furnm_table_02',102,-237,-472,90,None
    for side,offsets in ((1,(-102,0,102)),(-1,(-57,57))):
        for dy in offsets:
            yield 'furn_com_rm_chair_03',102+side*85,-237+dy,-471,90 if side==1 else 270,None
            yield 'misc_com_redware_plate',102+side*34,-237+dy,-435,0,guild
            yield 'misc_de_goblet_02',102+side*15,-222+dy,-431,0,guild
    for side in (-1,1):
        yield 'furn_com_rm_chair_03',102,-237+side*158,-471,0 if side==1 else 180,None
        yield 'misc_com_redware_plate',102,-237+side*106,-435,0,guild
        yield 'misc_de_goblet_02',121,-237+side*101,-431,0,guild

    # Food is served at the sideboard; the crockery cupboard is beside it.
    yield 'furn_de_p_table_04',219,-548,-473,0,None
    yield 'misc_lw_platter',200,-546,-437,0,guild
    for x,y,angle in ((169,-548,9),(194,-537,12),(219,-553,-17)):
        yield 'ingred_bread_01',x,y,-432,angle,guild
    for x,y in ((245,-540),(253,-547),(261,-538)):
        yield 'ingred_comberry_01',x,y,-439,0,guild
    yield 'misc_de_pitcher_01',282,-558,-425,20,guild
    yield 'com_cupboard_01_goblets',305,-428,-480,90,guild
    yield 'com_cupboard_01_wood_ut',305,-342,-480,90,guild

    # Reading shelves face into the library from its west wall. Flat books
    # sit on both shelf boards, with the original four-volume set nearby.
    titles = ('bk_galerionthemystic','bk_mysticism','bk_originofthemagesguild',
              'bk_onoblivion','bk_vagariesofmagica','bk_mysteriousakavir',
              'bk_watersofoblivion','bk_wherewereyoudragonbroke')
    for bay,y in enumerate((-155,-416)):
        yield 'furn_de_r_bookshelf_02',-562,y,341,270,None
        for row,surface in enumerate((289,337,387)):
            for slot,dy in enumerate((-61,0,61)):
                yield titles[(bay*3+row*3+slot)%len(titles)],-561,y+dy,surface+3,270,guild

    # The Cities station uses OAAB's mat mesh with the Requiem menu.
    yield 'furn_de_r_table_08',280,-565,34,0,None
    yield ENCHANTING_TABLE,280,-565,63,180,None

    # Ranis's writing desk occupies the small recess; her bed is in the
    # main room. Keep the approach to the private door free.
    yield 'furn_de_r_table_07',235,38,290,0,None
    yield 'furn_de_p_chair_01',234,-70,298,180,None
    yield 'bk_chartermg',197,46,322,10,'ranis athrys'
    yield 'misc_inkwell',274,30,325,0,'ranis athrys'
    yield 'misc_quill',258,46,320,5,'ranis athrys'
    yield 'furn_de_rug_big_09',122,-325,261,0,None
    yield 'furn_de_rug_big_09',123,-34,-251,0,None
    yield 'furn_de_rug_02',-392,-311,261,0,None

    # Clusters have a purpose and leave the paths to each seat and bed open.
    # Reception / consultations: writing supplies and a rack of pending scrolls.
    yield 'ab_furn_demidscrollrack',-548,-285,-174,270,None
    yield 'ab_o_satchelwriting',149,-559,-188,18,guild
    yield 'ab_misc_deblueinkwell_01',277,-535,-187,0,guild
    yield 'misc_quill',261,-530,-191,26,guild
    # Library: reading instruments beside the books and a small writing stand.
    yield 't_com_astrolabe_01',-391,-435,321,22,guild
    yield 'ab_furn_demidtable04',-487,-514,292,0,None
    yield 'ab_misc_deblueinkwell_01',-493,-520,329,0,guild
    yield 'misc_quill',-481,-504,324,28,guild
    yield 'ab_o_satchelwriting',-246,40,336,12,guild
    # Ajira's materials and the serving table use distinct vessels.
    yield 'ab_o_satchelingbasic',-429,-555,-432,30,guild
    yield 'ab_misc_degreenbowl',-486,-554,-434,0,guild
    yield 't_de_greenglasspitcher_01',161,-565,-438,26,guild
    # A floor-standing instrument and specimen stand fill the former teaching
    # corner on the second floor, keeping the central stair approach clear.
    yield 't_imp_furn_starchart_01',290,-188,6,90,None
    yield 'ab_furn_demidtable04',251,48,36,0,None
    yield 't_com_astrolabe_01',251,48,69,50,guild
    yield 'ab_furn_comincense01',36,-560,262,0,None
    yield 'ab_o_satchelwriting',151,25,324,25,'ranis athrys'

    # Hang lamps from the beams, above head height and clear of the flights.
    for floor,points in ((-507,((-480,-270),(125,-17),(84,-450))),
                         (-251,((-501,-259),(100,-154),(217,-421))),
                         (5,((-470,-217),(161,-235))),
                         (261,((-406,-238),(181,-289)))):
        for x,y in points:
            yield 'light_de_lantern_03_200',x,y,floor+201,0,None
            yield 'furn_de_rope_03',x+2,y+2,floor+221,0,None


def placement_writer(parts,bases):
    def put(index, placement, owner=None, pitch=0, landing=None, scale=1, destination_cell=None, roll=0):
        base,x,y,z,yaw = placement
        if base not in bases:
            raise ValueError(f'Missing guild placement base: {base}')
        parts.extend([('FRMR', struct.pack('<I', index)), ('NAME', cstring(base))])
        if scale!=1:
            parts.append(('XSCL', struct.pack('<f',scale)))
        if owner:
            parts.append(('CNAM' if owner in ('Mages Guild','Fighters Guild') else 'ANAM',cstring(owner)))
        if landing is not None:
            parts.append(('DODT',struct.pack('<6f',*landing)))
        if destination_cell is not None:
            parts.append(('DNAM',cstring(destination_cell)))
        parts.append(('DATA', struct.pack('<6f', x,y,z,math.radians(pitch),math.radians(roll),math.radians(yaw))))
    return put


def guild_cell(master, bases):
    for kind, fields, _ in records(master):
        if kind == 'CELL' and dict(fields[:1]).get('NAME', b'').rstrip(b'\0').lower() == GUILD.lower().encode():
            header, refs = split_reference_fields(fields)
            break
    else:
        raise ValueError(f'Missing {GUILD} in {master}')
    ambient = dict(header)['AMBI']
    parts = changed([field for field in header if field[0] != 'NAM0'],
                    AMBI=bytes((109,104,95,0,82,70,58,0))+ambient[8:])
    main = master_ref(refs,MAIN_DOOR,'in_hlaalu_loaddoor_01')
    row = dict(main)
    parts.extend(changed(main,DATA=moved(row['DATA'],dy=-FRONT_DEPTH),
                         DODT=fitted_exit(row['DODT'])))
    main_jamb = master_ref(refs,MAIN_JAMB,'in_hlaalu_doorjamb_load')
    parts.extend(changed(main_jamb,DATA=moved(dict(main_jamb)['DATA'],dy=-FRONT_DEPTH)))
    parts.extend(interior_overrides(refs))

    put = placement_writer(parts,bases)
    bay_at = {offset:(name, source, yaw) for name,(source,offset,yaw) in BAY_TILES.items()}
    for i, tile in enumerate(guild_room_tiles(),0x500):
        source,x,y,z,yaw = tile
        if y == STREET_TILE_Y and z in (128,384) and x in bay_at:
            name, donor, rotation = bay_at[x]
            assert (source,yaw) == (donor,rotation)
            tile = (name,x,y,z,0)
        put(i,tile)
    for i, flight in enumerate(GUILD_STAIR_FLIGHTS,0x540):
        put(i,(GUILD_STAIR_BASE,*flight))
    for i, (x,y,z,yaw) in enumerate(GUILD_STAIR_FLIGHTS,0x3590):
        put(i,(GUILD_STAIR_CEILING,x,y,z+128,yaw))
    for i, (x,y,z,yaw) in enumerate(GUILD_STAIR_FLIGHTS,0x3593):
        put(i,(GUILD_STAIR_FLOOR,x,y,z-128,yaw))
    # The public side of the basement opening is guarded between its existing
    # posts. The western landing/entrance remains open at its original width.
    put(0x3596,(GUILD_STAIR_RAIL,-256,-128,-128,0))
    for i, partition in enumerate(partitions(),0x550):
        put(i,partition)
    for i, (*placement,owner) in enumerate(furnishings(),0x600):
        put(i,placement,owner)
    decorate_guild(put)
    # This open octavo shares the Homilies mesh from the vanilla Andrano
    # lectern. Match its sloping support, turned with the lectern by 180°.
    put(0x700,('bk_alchemistsformulary',124,-36,-144.4,270),'Mages Guild',pitch=17.5)
    from requiem_cities_interior_refit import refine
    return record('CELL',refine(parts,bases,'mages'))


def interior_graph(floors,openings,doors,flights):
    nodes, edges = [], []

    def point(x,y,z):
        nodes.append((x,y,z,1,0,0))
        edges.append([])
        return len(nodes)-1

    def connect(a,b):
        edges[a].append(b)
        edges[b].append(a)

    centers = {}
    for level,rows in enumerate(floors):
        for r,rooms in enumerate(rows):
            for c,room in enumerate(rooms):
                if room.isupper():
                    centers[level,c,r] = point(X[c],Y[r],Z[level]-123)
        for axis,c,r,kind in floor_edges(level,floors,openings,doors):
            a = centers.get((level,c,r))
            b = centers.get((level,c-(axis=='v'),r-(axis=='h')))
            if kind != 'wall' and a is not None and b is not None:
                connect(a,b)
    for level,(x,y,_,yaw) in enumerate(flights):
        sign = 1 if yaw == 0 else -1
        col, r = X.index(x), Y.index(y)
        start = centers[level,col-sign,r]
        for dx in range(-128,129,64):
            nxt = point(x+sign*dx,y,Z[level]-123+dx+128)
            connect(start,nxt)
            start = nxt
        connect(start,centers[level+1,col+sign,r])
    return nodes,edges


def fit_street_graph(nodes,edges,origin,ground):
    """Take the east-side street around the fitted body and both corners."""
    c,s=math.cos(origin[5]),math.sin(origin[5])
    def local(n):
        dx=n[0]-3*8192-origin[0];dy=n[1]-2*8192-origin[1]
        return c*dx-s*dy,s*dx+c*dy
    def point(x,y,tail=(1,0,0)):
        wx=origin[0]+c*x+s*y;wy=origin[1]-s*x+c*y
        return(round(wx+3*8192),round(wy+2*8192),round(ground(wx,wy)),*tail)
    sides=set()
    for i,n in enumerate(nodes):
        x,y=local(n)
        if 500<x<700 and -600<y<320:
            nodes[i]=point(716,y,n[3:]);sides.add(i)
        elif 500<x<700 and 320<=y<416:
            nodes[i]=point(x,416,n[3:])
        elif -350<x<-250 and -620<y<-540:
            nodes[i]=point(-271,-660,n[3:])
    front=len(nodes);nodes.append(point(716,-660));edges.append([])
    rear=len(nodes);nodes.append(point(716,416));edges.append([])
    def connect(i,j):
        if j not in edges[i]:edges[i].append(j)
        if i not in edges[j]:edges[j].append(i)
    for i in sorted(sides):
        for j in list(edges[i]):
            x,y=local(nodes[j]);via=front if y<-600 else rear if y>=320 else None
            if via is not None:
                edges[i].remove(j);edges[j].remove(i);connect(i,via);connect(via,j)


def guild_pathgrids(master, fighters, update_tavern_street, update_lockup_street,
                    fighter_origin,mage_origin,ground):
    """Connect the rooms and three flights, and update the street entrance."""
    result = []
    for kind,fields,_ in records(master):
        row = dict(fields) if kind == 'PGRD' else {}
        name = row.get('NAME',b'').rstrip(b'\0').lower()
        inside = name == GUILD.lower().encode()
        street = struct.unpack_from('<ii',row['DATA']) if name == b'balmora' else None
        fighters_inside = name == fighters.GUILD.lower().encode()
        if not (inside or street in ((-3,-2),(-3,-3)) or fighters_inside):
            continue
        nodes = list(struct.iter_unpack('<iiiBBH',row['PGRP']))
        stream = iter(n for n, in struct.iter_unpack('<I',row['PGRC']))
        edges = [[next(stream) for _ in range(n[4])] for n in nodes]
        if inside:
            nodes,edges = interior_graph(FLOORS,OPEN_EDGES,DOOR_EDGES,GUILD_STAIR_FLIGHTS)
        elif fighters_inside:
            nodes,edges=interior_graph(fighters.FLOORS,fighters.OPEN,fighters.DOORS,fighters.FLIGHTS)
            nodes=[(*fighters.world_point(*n[:3]),*n[3:]) for n in nodes]
            fighters.fit_entry_graph(nodes,edges)
            # No detached cellar circuit after the approved Fighters replan.
        elif street == (-3,-3):
            update_lockup_street(street,nodes,edges)
        else:
            # In the master these three connected nodes climb the two removed
            # exterior stairs. All of their ground neighbours already interconnect.
            removed = {20,31,32}
            assert [nodes[i][:3] for i in sorted(removed)] == [(2494,1739,493),(2483,2282,788),(2977,1738,837)]
            dx,dy=front_offset(160)
            x,y,z,*tail=nodes[34]
            nodes[34]=(round(x+dx),round(y+dy),z,*tail)
            removed.add(36)  # Fighters Guild upper landing
            x,y,z,*tail=nodes[35]
            nodes[35]=(round(x+dx),round(y+dy),z,*tail)
            update_tavern_street(nodes,edges,removed)
            update_lockup_street(street,nodes,edges)
            keep = [i for i in range(len(nodes)) if i not in removed]
            indices = {old:new for new,old in enumerate(keep)}
            nodes = [nodes[i] for i in keep]
            edges = [[indices[j] for j in edges[i] if j in indices] for i in keep]
            fighters.fit_street_graph(nodes,edges,street,fighter_origin,ground)
            fit_street_graph(nodes,edges,mage_origin,ground)
        data = row['DATA'][:-2] + struct.pack('<H',len(nodes))
        points = b''.join(struct.pack('<iiiBBH',*p[:4],len(e),p[5]) for p,e in zip(nodes,edges))
        links = b''.join(struct.pack('<I',i) for e in edges for i in e)
        result.append(record('PGRD',changed(fields,DATA=data,PGRP=points,PGRC=links)))
    if len(result) != 4:
        raise ValueError('Missing Balmora guild pathgrid')
    return result
