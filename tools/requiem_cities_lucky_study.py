"""Fitted hall, bedrooms and master references of the operating Lucky Lockup."""
import math
import struct

from build_ore_placement import cstring, record, split_reference_fields
from build_property_catalog import records
from requiem_cities_mages_guild import changed, deleted, master_ref, moved, placement_writer

CELL = 'Balmora, Lucky Lockup'
SHELL = 'rqcity_balmora_lucky_lockup'
SHELL_MESH = r'rqcity\balmora_lucky_guest_wing.nif'
HOST = 'benunius agrudilius'
# Identical ordinary-food duplicates, no script, lock or unique stock. Keep the
# other native containers and their inventories; leave the work aisle usable.
REMOVED_FOOD_CONTAINERS = {0xa4bf:'barrel_01_cheapfood5',0xa4c0:'barrel_01_cheapfood5',0xa4c2:'com_basket_01_chpfood5',0xa4c3:'com_basket_01_chpfood5'}
GROUND = (279,-259,4,0,0,0)
UPPER = (232,-217,260,0,0,0)
HALL = 'rqcity_lucky_lockup_hall_study'
MESH = r'rqcity\balmora_lucky_hall_study.nif'
SITE_SHIFT = (-704, -64, -40)

def to_site(pose):
    return tuple(pose[i]+SITE_SHIFT[i] for i in range(3))+pose[3:]


EXIT = to_site((-22174.18164, -16896.69141, 610.52802, 0, 0, 3.1834805))

UPPER_EXIT = to_site((-22164.42969, -16866.01172, 902.63898, 0, 0, 3.1834805))
FLOOR = 256
TURN = 25
ANGLED_BAYS = 1
FRONT = -342.22
DOOR_X = 278.5
WALL_ALLOWANCE = 24
STOCK_WINDOW = 'ex_hlaalu_win_01'
STREET_HALL_WINDOW = 0x2740
# The west side above the curved roof is solid. The other three walls face outdoors.
UPPER_WINDOW_BAYS = ((.5,1.5,2.5),(.5,2.5),(.5,2.5))
# The facade's native upper floor is 112 units below the matching interior grid.
WINDOW_GRID_OFFSET = 112


def straight(u, v):
    """Map a bay on the floor plan (street at v=2) into interior coordinates."""
    return DOOR_X + (u-.5)*FLOOR, FRONT+WALL_ALLOWANCE+(2-v)*FLOOR


def angled(u, v):
    a = math.radians(TURN)
    return straight(-1.15+math.cos(a)*u-math.sin(a)*(v-.5),
                    .5-.6*math.tan(a)+math.sin(a)*u+math.cos(a)*(v-.5))


def mitre(v):
    lx, ly = angled(0,v)
    y = straight(0,v)[1]
    return lx+(ly-y)/math.tan(math.radians(TURN)), y


def shape_outline():
    return (angled(-ANGLED_BAYS,2), mitre(2), straight(3,2), straight(3,-1), mitre(-1), angled(-ANGLED_BAYS,-1))


HALL_WINDOW_CENTER = GUEST_WINDOW_CENTER = (FLOOR/2) / math.dist(shape_outline()[0],shape_outline()[1])


def window_layout():
    """One paired window list, centred on native wall panels rather than posts."""
    outline=shape_outline()
    def fraction(edge,point):
        a,b=outline[edge],outline[(edge+1)%len(outline)]
        return ((point[0]-a[0])*(b[0]-a[0])+(point[1]-a[1])*(b[1]-a[1]))/math.dist(a,b)**2
    levels=(
        ((HALL_WINDOW_CENTER,0),(GUEST_WINDOW_CENTER,1)),
        ((fraction(1,straight(1.5,2)),0),(fraction(1,straight(2.5,2)),1)),
        ((5/6,0),(1/6,1),(5/6,1)),
        ((fraction(3,straight(2.5,-1)),0),(fraction(3,straight(.5,-1)),1)),
        ((fraction(4,angled(-.5,-1)),1),),
        ((.5,0),(1/6,1),(5/6,1)),
    )
    for edge,rows in enumerate(levels):
        a,b=outline[edge],outline[(edge+1)%len(outline)]
        for part,level in rows:
            native=STREET_HALL_WINDOW if (edge,level)==(0,0) else 0x853f if (edge,level)==(1,0) else 0x8535 if (edge,level)==(1,1) else None
            yield dict(a=a,b=b,part=part,level=level,exteriorRef=native)
    upper=(straight(0,2),straight(3,2),straight(3,-1),straight(0,-1))
    for edge,bays in enumerate(UPPER_WINDOW_BAYS):
        for bay in bays:
            yield dict(a=upper[edge],b=upper[(edge+1)%4],part=bay/3,level=2,exteriorRef=None)


def window_pose(row,exterior=False):
    a,b=row['a'],row['b'];dx,dy=b[0]-a[0],b[1]-a[1];length=math.hypot(dx,dy)
    offset=-(WALL_ALLOWANCE+2) if exterior else 8
    return (a[0]+dx*row['part']-offset*dy/length,
            a[1]+dy*row['part']+offset*dx/length,
            row['level']*FLOOR+103-(WINDOW_GRID_OFFSET if exterior else 0),
            ((0 if exterior else 180)-math.degrees(math.atan2(dy,dx)))%360)


def piece(base, wing, u, v, z, yaw=0):
    return base, *wing(u,v), z, yaw+(TURN if wing is angled else 0)


STAIR_PIECES = (piece('in_hlaalu_hall_stairsl',straight,2.5,.5,251,270),
                piece('in_hlaalu_hall_stairsl',straight,1.5,.5,507,90))

# Keep the original IDs of the native rental door and its bed. Other doors
# use whole-bay jambs. The stair port retains its index for reference allocation,
# but has no door/jamb; its structural end posts remain.
DOORS = (
    (angled,0,.5,1,0,HOST), (straight,1,1.5,1,0,HOST),
    (straight,2.5,0,2,270,HOST), (straight,.5,1,2,270,'todwendy'),
    (straight,1.5,0,1,270,HOST), (straight,2,-.5,0,180,HOST),
)
OPEN_STAIR_PORT = 4
BEDS = (
    (*piece('active_de_p_bed_11',angled,-.68,1.49,288,90), HOST),
    (*piece('active_de_p_bed_10',angled,-.68,.52,288,90), HOST),
    (*piece('active_de_p_bed_11',straight,2.36,1.54,288,180), HOST),
    (*piece('active_de_p_bed_10',straight,1.59,-.64,544,180), HOST),
    (*piece('active_de_p_bed_13',straight,.35,-.37,544,90), 'todwendy'),
)
WASH_STANDS = ((angled,-.25,1.77,1,HOST),(straight,1.35,1.21,1,HOST),
               (straight,2.72,-.73,2,HOST),(straight,.74,-.67,2,'todwendy'))
ROUND = 'rqcity_lucky_round_table'
SMALL = 'rqcity_lucky_small_table'
TABLE_MESHES = {base: rf'rqcity\{base}.nif' for base in (ROUND, SMALL)}
# Chair angles are design angles on paper, clockwise from the local right.
TABLES = ((ROUND,angled,-.42,.57,0,91,(0,120,240)),
          (ROUND,angled,-.43,1.56,0,91,(40,140,220,320)),
          (SMALL,straight,-.55,.51,0,71,(0,180)),
          (ROUND,angled,-.46,-.52,1,91,(0,180)))
STAGE = angled(-.30,-.43)
WORK = straight(1.58,-.69)
COUNTER = straight(.91,.695)


def room_tiles():
    for level in range(3):
        for wing, first, last in ((straight,0,2),(angled,-ANGLED_BAYS,-1)):
            if wing is angled and level==2:
                continue
            for c in range(first,last+1):
                for r in range(-1,2):
                    if wing is straight and r==0 and ((c==2 and level<2) or (c==1 and level>0)):
                        continue
                    west = c==first and (wing is angled or level==2)
                    east = c==last and wing is straight
                    rear, street = r==-1, r==1
                    if (east or west) and (rear or street):
                        name='corner'
                        yaw = (90 if west else 180) if rear else (0 if west else 270)
                    elif west or east or rear or street:
                        name='side'
                        yaw = 270 if west else 90 if east else 0 if rear else 180
                    else:
                        name,yaw='center',0
                    if wing is straight and (c,r)==(0,1) and level<2:
                        name,yaw='center',0  # full exterior doorjamb closes the street edge
                    yield piece('in_hlaalu_room_'+name,wing,c+.5,r+.5,level*FLOOR+123,yaw)


def partitions():
    # (wing, u, v, storey, yaw). Each wall/jamb spans exactly one bay.
    spans = [(straight,2,.5,level,0) for level in range(3)]
    spans += [(straight,3,.5,level,0) for level in (0,1)]
    spans += [(straight,1,.5,level,0) for level in (1,2)]
    spans += [(straight,2.5,0,0,90),(straight,2.5,1,1,90),
              (straight,1.5,1,1,90),(straight,1.5,0,2,90)]
    # Enclose all three angled bays as one guest room; open the old divider.
    spans += [(angled,0,-.5,1,0)]
    spans += [(angled,0,1.5,1,0)]
    spans += [(straight,1,-.5,2,0)]
    posts = set()
    for wing,u,v,level,yaw in spans:
        yield piece('in_hlaalu_wall',wing,u,v,level*FLOOR+123,yaw)
    for wing,u,v,level,yaw in spans+[d[:5] for d in DOORS]:
        for half in (-.5,.5):
            a,b=(u+half,v) if yaw%180 else (u,v+half)
            x,y=wing(a,b)
            posts.add((round(x,4),round(y,4),level*FLOOR+123,TURN if wing is angled else 0))
    for pos in sorted(posts):
        yield ('in_hlaalu_room_post',*pos)


def furnishings(bases):
    parts = []
    put = placement_writer(parts,bases)
    put(0x2400,(HALL,0,0,0,0))
    for level,frame,leaf,target in ((0,0x2401,0x2402,EXIT),(1,0x24cc,0x2480,UPPER_EXIT)):
        for index,base in ((frame,'in_hlaalu_doorjamb_load'),(leaf,'in_hlaalu_loaddoor_01')):
            put(index,piece(base,straight,.5,2,level*FLOOR+123,90),landing=target if index==leaf else None)
        # The load jamb tapers above the floor. Finish both outer joins with
        # the same full-height OAAB timber used at Clagius's entrance.
        for side in (0,1):
            x,y=straight(side,2)
            put(0x2748+2*level+side,('ab_in_hlahallledgepost',x,y+8,level*FLOOR+4,0))
    for index,item in enumerate(STAIR_PIECES,0x24d0):
        put(index,item)
    for index,item in enumerate((*room_tiles(),*partitions()),0x2600):
        put(index,item)
    for i,(wing,u,v,level,yaw,owner) in enumerate(DOORS):
        if i==OPEN_STAIR_PORT:continue
        _,x,y,z,angle = piece('in_hlaalu_doorjamb',wing,u,v,level*FLOOR+123,yaw)
        put(0x2700+i,('in_hlaalu_doorjamb',x,y,z,angle))
        heading = math.radians(angle)
        put(0x2481+i,('in_hlaalu_door',x-64*math.sin(heading),y-64*math.cos(heading),z,angle),owner)
    seat=0x2410
    for i,(base,wing,u,v,level,radius,angles) in enumerate(TABLES):
        z=level*FLOOR
        put(0x2408+i,piece(base,wing,u,v,z+(31 if base==SMALL else 29)))
        for degrees in angles:
            angle=math.radians(degrees)
            put(seat,piece('furn_com_rm_chair_03',wing,u+radius*math.cos(angle)/FLOOR,
                           v+radius*math.sin(angle)/FLOOR,z+36,90+degrees))
            seat+=1
    for i,(base,x,y,z,yaw,owner) in enumerate(BEDS):
        put(0x2490+i,(base,x,y,z,yaw),owner)
        if i==0:parts.insert(-1,('BNAM',cstring('rent_balmora_lucky')))
        angle=math.radians(yaw)
        put(0x2498+i,('misc_uni_pillow_01',x+71*math.cos(angle),y-71*math.sin(angle),z+25, yaw),owner)
    for i,(wing,u,v,level,owner) in enumerate(WASH_STANDS):
        x,y=wing(u,v);z=level*FLOOR
        put(0x24a0+i,piece('furn_de_p_table_02',wing,u,v,z+31),owner)
        put(0x24a4+i,('misc_de_bowl_redware_02',x-10,y-6,z+64,0),owner)
        put(0x24a8+i,('misc_de_pitcher_01',x+15,y+12,z+77,30),owner)
    items = [
        piece('in_hlaalu_platform_01',angled,-.30,-.43,16,90),
        piece('misc_de_lute_01',angled,-.65,-.60,38,34),
        piece('misc_de_drum_01',angled,.02,-.62,38,12),
        piece('misc_de_drum_02',angled,.11,-.43,44,5),
        *(piece('furn_de_bar_01',straight,.535+i*.25,.695,33) for i in range(4)),
        piece('t_de_sethla_i_fireplace_01',straight,.88,-.96,-5,90),
        piece('light_fire_nosmoke_128',straight,.88,-.66,65),
        piece('t_com_furn_grill_01',straight,.88,-.66,80,90),
        piece('t_com_copperkettle_01',straight,.88,-.66,84,15),
        piece('furn_de_p_table_04',straight,1.58,-.69,34),
        piece('t_com_cuttingboard_01',straight,1.50,-.70,68,12),
        piece('ingred_bread_01',straight,1.50,-.70,73,20),
        piece('barrel_01_cheapfood5',straight,2.74,-.72,33),
        piece('misc_de_tankard_01',straight,.57,.68,75),
        piece('misc_de_pitcher_01',straight,1.28,.68,79,25),
        piece('misc_de_tankard_01',angled,-.37,.51,65),
        piece('misc_de_tankard_01',angled,-.37,1.62,65),
        piece('misc_de_tankard_01',straight,-.55+24/FLOOR,.51+16/FLOOR,68.45),
    ]
    for i,item in enumerate(items,0x2420):
        put(i,item)
    for i,(wing,u,v,level,dx,dy,height) in enumerate(((angled,-.42,.57,0,4,30,60.81),(angled,-.43,1.56,0,0,42,60.89),
                            (straight,-.55,.51,0,12.8,15.36,65.98),(angled,-.46,-.52,1,12.8,15.36,60.77))):
        put(0x2440+i,piece('light_de_candle_03_64',wing,u+dx/FLOOR,v-dy/FLOOR,level*FLOOR+height))
    for i,(wing,u,v,level) in enumerate(((angled,-.5,-.5,0),(straight,.5,.5,0),(straight,2.5,-.5,0),
                (angled,-.5,-.5,1),(angled,-.5,1.5,1),(angled,-.5,.5,1),(straight,.5,.5,1),
                (straight,2.5,-.5,1),(straight,.5,.5,2),(straight,2.5,-.5,2),(straight,2.5,1.5,2))):
        put(0x2450+i,piece('light_de_lantern_03_200',wing,u,v,level*FLOOR+224))
    for i,(wing,u,v,level,yaw) in enumerate(((straight,.45,-.80,1,0),(straight,2.74,1.44,2,90))):
        put(0x24b4+i,piece('furn_de_r_bench_01',wing,u,v,level*FLOOR+23,yaw))
    put(0x24b0,piece('com_chest_01_misc05',straight,2.81,-.26,529,90),HOST)
    put(0x24b1,piece('com_chest_01_misc05',straight,.24,.31,529),'todwendy')
    for i,prop in enumerate((
        piece('furn_de_p_table_02',straight,2.39,1.49,543),
        piece('furn_com_rm_chair_03',straight,2.12,1.49,548,270),
        piece('misc_de_pitcher_01',straight,2.42,1.51,588,40),
        piece('misc_de_tankard_01',straight,2.30,1.45,580),
    ),0x24c0):
        put(i,prop,HOST)
    for i,pose in enumerate(interior_windows()):
        put(0x2720+i,(STOCK_WINDOW,*pose))
    furnish_details(put)
    return split_reference_fields(parts)[1]


def furnish_details(put):
    """Textiles, meals and wash linen; keep the existing seats and work routes."""
    index=0x2800
    def add(base,wing,u,v,z,yaw=0,owner=None,scale=1):
        nonlocal index
        put(index,piece(base,wing,u,v,z,yaw),owner,scale=scale)
        index+=1

    rugs=(
        ('furn_de_rug_big_06',angled,-.42,.57,.3,0,.82),
        ('furn_de_rug_big_06',angled,-.43,1.56,.3,0,.78),
        ('furn_de_rug_02',straight,-.55,.51,.8,0,.95),
        ('furn_de_rug_big_06',angled,-.46,-.52,FLOOR+.3,0,.76),
        ('furn_de_rug_01',angled,-.30,-.43,33.1,0,1.1),
        ('furn_de_rug_01',angled,-.22,.95,FLOOR+.8,90,.9),
        ('furn_de_rug_02',straight,1.75,1.65,FLOOR+.8,0,.85),
        ('furn_de_rug_02',straight,2.24,-.50,2*FLOOR+.8,90,.9),
        ('furn_de_rug_01',straight,.50,.35,2*FLOOR+.8,90,.75),
    )
    for base,wing,u,v,z,yaw,scale in rugs:
        add(base,wing,u,v,z,yaw,scale=scale)
    add('furn_de_tapestry_05',angled,-.42,-.92,220,scale=.85)

    # Table-relative coordinates use the furniture's own yaw. Vertical offsets
    # follow the actual carved tabletop, including its lower centre and bevels.
    def table(table_index,base,dx,dy,height,yaw=0,scale=1):
        _,wing,u,v,level,_,_=TABLES[table_index]
        top=level*FLOOR+(62.1 if table_index==2 else 58.2)
        add(base,wing,u+dx/FLOOR,v-dy/FLOOR,top+height,yaw,HOST,scale)
    for x,y,h in ((40,0,.55),(-20,-38,-.87),(-20,38,.14)):
        table(0,'misc_com_redware_plate',x,y,h)
    table(0,'ingred_bread_01',40,0,2.10,8,.7)
    table(0,'ingred_ash_yam_01',-20,-38,-1.56,20,.5)
    for x,y,h in ((17,3,-.77),(-43,-22,-2.13),(-42,25,-1.84)):
        table(0,'misc_com_wood_spoon_01',x,y,h)
    for x,y,h in ((30.6,-25.7,.21),(-30.6,-25.7,-.93),(-30.6,25.7,-.14),(30.6,25.7,.68)):
        table(1,'misc_com_redware_plate',x,y,h)
    table(1,'ingred_bread_01',30.6,-25.7,1.76,18,.7)
    table(1,'ingred_ash_yam_01',-30.6,25.7,-.83,35,.5)
    for x,h in ((-50,-1.69),(50,-.31)):
        table(1,'misc_com_wood_spoon_02',x,0,h)
    for x,plate,cup in ((-36,-.50,5.01),(36,.49,5.85)):
        table(3,'misc_com_redware_plate',x,0,plate)
        table(3,'misc_de_tankard_01',x*.61,-23,cup)
    table(3,'misc_de_pitcher_01',0,-4,14.1,15)
    table(3,'ingred_bread_01',-36,0,1.05,10,.7)
    for wing,u,v,level,owner in WASH_STANDS:
        add('ab_misc_comtowelwhite01' if level==1 else 'ab_misc_comtowelbrown01',
            wing,u-12/FLOOR,v-22/FLOOR,level*FLOOR+64.8,90,
            None if level==1 else owner,.5)
    add('light_de_candle_03_64',straight,2.39+18/FLOOR,1.49-16/FLOOR,2*FLOOR+66.23)


def interior_windows():
    yield from (window_pose(row) for row in window_layout())


def exterior_hall_window(shell):
    row=next(r for r in window_layout()if r['exteriorRef']==STREET_HALL_WINDOW)
    x,y,z,yaw=window_pose(row,True)
    return (STOCK_WINDOW,shell[0]+x,shell[1]+y,shell[2]+z,yaw)


def actor_post(base, wing, u,v,z,yaw):
    name,x,y,height,angle=piece(base,wing,u,v,z,yaw)
    return name,round(x),round(y),height,angle


POSTS = {
    0xa4cd: actor_post(HOST,straight,.95,.34,2,180),
    0xa4ce: actor_post('hickim',straight,.47,1.00,2,20),
    0xa4cf: actor_post('chuna',angled,-.35,-.37,34,135),
    0xa4d0: actor_post('culumaire',straight,-.60,1.20,2,340),
    0x75c3d: actor_post('todwendy',straight,.62,1.55,514,300),
}

def exterior(master):
    # Door origins straddle Balmora's southern cell boundary. Keep each
    # qualified reference in the CELL that actually defines it in the master.
    targets={0xa0d5:'ex_hlaalu_b_26',0xa0d7:'hlaalu_loaddoor_ 02',0xa0d4:'hlaalu_loaddoor_ 02',
             0x8535:'ex_hlaalu_win_01',0x853f:'ex_hlaalu_win_01'}
    # The stair, its sign and the two fixtures fixed to its landing travel with the doors.
    attached = {0x853a:'ex_hlaalu_bal_01',0x807f:'furn_banner_tavern_luckylock',
                0x8529:'furn_de_signpost_04',0xa22f:'light_de_streetlight_01_223',
                0xa230:'furn_de_lightpost_01'}
    # Relocate loose street objects in groups, preserving stacked crates and paired lamps.
    # Offsets are relative to their master placements, including the new ground level.
    loose = {
        0xa1a9:('crate_02_food',275,222,0),0xa1aa:('crate_02_food',302,247,0),
        0xa1ab:('crate_02_food',410,311,-2),0xa1ac:('crate_01_food_misc01',443,183,-8),
        0xa21c:('crate_01_food_misc01',-1011,42,0),
        0xa21d:('crate_01_food_misc01',-1011,42,0),
        0xa21e:('crate_01_eggs',-1011,42,0),
        0x8524:('misc_de_bowl_white_01',-1180,120,29),
        0x8526:('urn_04_food',-1180,120,22),0x8527:('urn_02_food',-1180,120,15),
        0x8528:('urn_01_food',-1180,120,17),0x8523:('furn_de_basket_01',-1180,120,8),
        0xa2aa:('hul',-525,6,0),
    }
    # The inner 16 units of each stock timber disappear into the plaster.
    # The lantern hangs 29 units along its bracket, at the original vertical offset.
    lamps = {}
    for post,light,x,y,yaw in ((0xa1ed,0xa1ee,775,519,-90),(0xa22d,0xa22e,-161,-363,115)):
        angle=math.radians(yaw)
        lamps[post]=('furn_de_lightpost_01',x,y,59,angle)
        lamps[light]=('light_de_streetlight_01_223',x+29*math.cos(angle),
                      y-29*math.sin(angle),86,angle-math.pi)
    targets.update({i:values[0] for i,values in lamps.items()})
    targets.update(attached)
    targets.update({i:values[0] for i,values in loose.items()})
    updates={}
    for kind,fields,_ in records(master):
        if kind!='CELL':
            continue
        header,refs=split_reference_fields(fields)
        flag,x,y=struct.unpack('<Iii',dict(header)['DATA'])
        if flag&1 or x!=-3 or y not in (-2,-3):
            continue
        parts=[]
        for block in refs:
            idx=int.from_bytes(dict(block).get('FRMR',b''),'little')
            if idx not in targets:
                continue
            native=master_ref(refs,idx,targets[idx])
            row=dict(native)
            dx,dy,dz = loose[idx][1:] if idx in loose else SITE_SHIFT
            fields={'DATA':moved(row['DATA'], dx,dy,dz)}
            if idx in lamps:
                _,lx,ly,lz,yaw=lamps[idx]
                fields['DATA']=struct.pack('<6f',*to_site((-22440.51367+lx,-16418.16992+ly,
                                                          672+lz,0,0,yaw)))
            elif idx==0xa0d5:
                fields['NAME']=cstring(SHELL)
                shell_pose = struct.unpack('<6f',fields['DATA'])
            elif idx in (0x8535,0x853f):
                pose=list(struct.unpack('<6f',fields['DATA']))
                pose[1],pose[5]=-16418.16992-342.22+2+dy,0
                fields['DATA']=struct.pack('<6f',*pose)
            elif idx in (0xa0d7,0xa0d4):
                fields['DODT']=struct.pack('<6f',*(GROUND if idx==0xa0d7 else UPPER))
            parts.extend(changed(native,**fields))
        if parts:
            updates[(x,y)]=([(k,v) for k,v in header if k!='NAM0'],parts)
    if sum(k=='FRMR' for _,p in updates.values() for k,_ in p)!=len(targets):
        raise ValueError('Missing Lucky Lockup street entrance or shell')
    # Keep the two native exterior reference identities, but place them at the
    # same panel centres/heights as their interior partners. The facade mesh
    # deliberately omits these three separately placed windows.
    paired={r['exteriorRef']:r for r in window_layout()if r['exteriorRef']in(0x8535,0x853f)}
    for cell,(header,parts)in list(updates.items()):
        _,blocks=split_reference_fields(parts);new=[]
        for block in blocks:
            idx=int.from_bytes(dict(block)['FRMR'],'little')&0xffffff
            if idx in paired:
                x,y,z,yaw=window_pose(paired[idx],True)
                block=changed(block,DATA=struct.pack('<6f',shell_pose[0]+x,shell_pose[1]+y,shell_pose[2]+z,0,0,math.radians(yaw)))
            new.extend(block)
        updates[cell]=(header,new)
    window = exterior_hall_window(shell_pose)
    cell = (math.floor(window[1]/8192),math.floor(window[2]/8192))
    placement_writer(updates[cell][1],{STOCK_WINDOW})(STREET_HALL_WINDOW,window)
    return updates


def update_street_grid(coords, nodes, edges):
    # Keep the stock local coordinates of the Balmora pathgrid. The street
    # stair and the path beneath it occupy different elevations in the south.
    if coords == (-3,-3):
        shifts = {15:(1186,7637,504),16:(1636,7652,755),56:(1709,7624,493),
                  17:(1021,7546,497),18:(536,8124,504),60:(531,7874,504)}
        # A ground approach along the outer stair foot now joins the southern lane.
        links = ((14,15),(14,17))
        waypoint = (1370,7360,476)
    else:
        shifts = {0:(561,97,504),1:(381,42,504),8:(1431,722,504),10:(2451,316,500)}
        # West-side shortcuts through the inn are served by the courtyard node 7.
        links = ((0,8),(0,229),(1,8),(1,229),(8,10))
        waypoint = (2455,475,502)
    for i, pos in shifts.items():
        nodes[i] = (*pos,*nodes[i][3:])
    for a,b in links:
        edges[a].remove(b)
        edges[b].remove(a)
    neighbors = [14,15,17] if coords == (-3,-3) else [8,10]
    for i in neighbors:
        edges[i].append(len(nodes))
    nodes.append((*waypoint,1,len(neighbors),0))
    edges.append(neighbors)


def interior(master,bases):
    fields=next(f for k,f,_ in records(master) if k=='CELL' and f[0][1].rstrip(b'\0')==CELL.encode())
    header,refs=split_reference_fields(fields)
    parts=changed([(k,v) for k,v in header if k!='NAM0'],
                  AMBI=struct.pack('<4B4B4Bf',130,118,106,0,120,108,94,0,47,41,36,0,1))
    old={int.from_bytes(dict(r)['FRMR'],'little'):[(k,v) for k,v in r if k!='NAM0'] for r in refs}
    layout={int.from_bytes(dict(r)['FRMR'],'little'):r for r in furnishings(bases)}
    # Move master references in place so rental, teleport, stock and ownership
    # continue to address the original objects. The second guest bed shares
    # the existing rental permission; private staff beds retain their owners.
    reuse={0x2401:0xa432,0x2402:0xa44f,0x2480:0xa456,0x2481:0xa451,0x2484:0xa455,
           0x2491:0xa4a9,0x2494:0xa4a2,0x2499:0x46eaa,0x249c:0x46eab,
           0x2420:0x5c6dc,0x2421:0x5c6de,0x2422:0x5c6df,0x2423:0x5c6e0,
           0x242f:0xa4bf,0x24a3:0xa4ab,0x24a7:0xa4a5,0x24ab:0xa4a6}
    for slot,block in layout.items():
        row=dict(block)
        if slot not in reuse:
            owned = row['NAME'].startswith((b'misc_',b'ingred_')) and 'ANAM' not in row
            if owned:
                block=block[:-1]+[('ANAM',cstring(HOST)),block[-1]]
            parts.extend(block)
            continue
        idx=reuse[slot]
        original=old.pop(idx)
        native=changed(original,FRMR=struct.pack('<I',0x01000000|idx))
        if idx in REMOVED_FOOD_CONTAINERS:
            source=dict(native)
            assert source['NAME'].rstrip(b'\0').decode().lower()==REMOVED_FOOD_CONTAINERS[idx]
            assert not {'SCRI','FLTV','KNAM','TNAM'}&source.keys()
            parts.extend(deleted(native))
            continue
        edit={'DATA':row['DATA'],'NAME':row['NAME'],'DODT':row.get('DODT')}
        if slot==0x2481:
            edit['NAME']=dict(native)['NAME']
        native=changed(native,**edit)
        if 'XSCL' in row:
            native=[(k,v) for k,v in native if k!='XSCL']
            native.insert(2,('XSCL',row['XSCL']))
        if 'ANAM' in row and 'ANAM' not in dict(native):
            native.insert(-1,('ANAM',row['ANAM']))
        parts.extend(native)
    # Supply baskets and sacks behind the kitchen and accessible from the bar.
    supplies = {0xa4c1:(2.73,-.40,33),
                0xa4c4:(2.73,-.20,31),
                0xa4c5:(1.70,-.15,31),0xa4c6:(2.49,-.78,5),0xa4c7:(2.50,-.78,18),
                0xa4c8:(2.49,-.79,28),0xa4c9:(1.87,-.17,22)}
    # The master bottle rack and all its stock share a rigid transform.
    rack={0xa47b,*range(0xa47c,0xa497),0x5c6ec}
    for idx,block in old.items():
        row=dict(block)
        native=changed(block,FRMR=struct.pack('<I',0x01000000|idx))
        if idx in REMOVED_FOOD_CONTAINERS:
            assert row['NAME'].rstrip(b'\0').decode().lower()==REMOVED_FOOD_CONTAINERS[idx]
            assert not {'SCRI','FLTV','KNAM','TNAM'}&row.keys()
            parts.extend(deleted(native))
            continue
        x,y,z,rx,ry,yaw=struct.unpack('<6f',row['DATA'])
        if idx in POSTS:
            name,x,y,z,angle=POSTS[idx]
            assert row['NAME'].rstrip(b'\0').decode().lower()==name
            yaw=math.radians(angle)
        elif idx in supplies:
            u,v,z=supplies[idx]
            x,y=straight(u,v)
        elif idx in rack:
            ox,oy=straight(-.08,-.82)
            x,y,z=ox-(y-1242),oy+(x-314),z+507
            yaw-=math.pi/2
        elif idx in (0x75c3e,0x75c3f):
            px,py=straight(.74,-.67)
            x,y,z=px+x+300,py+y-821,2*FLOOR+63
        elif idx==0xa4a3:
            x,y=straight(.26,1.60)
            z,yaw=2*FLOOR+17.5,math.pi/2
        elif idx==0x46eac:
            x,y,z,yaw=0,0,0,0
        elif idx in (0xa4af,0xa4b0):
            ox,oy=straight(1.35,1.21)
            x,y,z=ox+x-64,oy+y-323,FLOOR+63+(z+189)
        elif idx in (0xa49f,0xa4a0,0xa4a1):
            ox,oy=straight(-.55,.51)
            x,y,z=ox+(x+280)*.62,oy+(y-1333)*.62,z+510
        elif idx in (0xa468,0xa469,0xa46a,0xa46c,0xa471,0xa472,0xa473,
                     0xa476,0xa477,0xa478,0xa479,0xa47a):
            # Preserve the original owner's loose drinkware on the dining tables.
            ox,oy=((-132,863) if x< -70 else (134,837) if x>75 else (-1,1087))
            dx,dy=(angled(-.42,.57) if x< -70 else angled(-.43,1.56) if x>75 else WORK)
            x,y,z=dx+(x-ox)*.60,dy+(y-oy)*.50,z+(509 if ox!=-1 else 497)
        elif idx in (0xa46d,0xa46e,0xa46f):
            ox,oy=straight(1.70,-.36)
            x,y,z=ox+(idx-0xa46d)*18,oy,z+507
        elif 0x5c6d0<=idx<=0x5c6da:
            x,y,z=COUNTER[0]+y-1028,COUNTER[1]-(x-310),z+507
            yaw+=math.pi/2
        else:
            parts.extend(deleted(native))
            continue
        parts.extend(changed(native,DATA=struct.pack('<6f',x,y,z,rx,ry,yaw)))
    from requiem_cities_interior_refit import refine
    return record('CELL',refine(parts,bases,'lucky'))


def pathgrid(master):
    from requiem_cities_outfitter import grid
    fields=next(f for k,f,_ in records(master) if k=='PGRD' and dict(f)['NAME'].rstrip(b'\0')==CELL.encode())
    points=[]
    routes=[]
    def node(wing,u,v,z):
        value=(*wing(u,v),z)
        if value not in points:
            points.append(value)
        return points.index(value)
    def path(wing,level,coords):
        routes.append([node(wing,u,v,level*FLOOR+2) for u,v in coords])
    entry=(.5,1.68)
    rear=(.47,-.75)
    path(straight,0,[entry,(2.50,1.55)])
    path(straight,0,[entry,(.12,1.03),(.12,.24),(.88,.26),(1.71,.26),(1.76,-.5),(2.50,-.5)])
    path(straight,0,[(.12,1.03),(-.47,1.16)])
    path(straight,0,[(.12,1.03),(.12,.18),(-.16,-.08)])
    routes.append([node(straight,-.16,-.08,2),node(angled,.21,-.01,2),
                   node(angled,.02,.03,34),node(angled,-.17,-.16,34)])
    for u,level,sign in ((2.5,0,1),(1.5,1,-1)):
        approach=1.55 if sign==1 else -.75
        exit_v=-.75 if sign==1 else 1.55
        routes.append([node(straight,u,approach,2+level*FLOOR),
                       *(node(straight,u,.5+sign*(.5-t),level*FLOOR+t*FLOOR+2)
                         for t in (0,.25,.5,.75,1)),
                       node(straight,u,exit_v,(level+1)*FLOOR+2)])
    path(straight,1,[(2.5,-.75),(1.5,-.75),rear,(.47,.65),entry])
    twin_door=node(angled,.50,.5,258)
    inside=node(angled,-.30,.5,258)
    routes.append([node(straight,.47,.65,258),twin_door,node(angled,0,.5,258),inside])
    # Both guest-bed approaches use the door. The former shortcut would cross
    # the new boundary enclosing the rear third bay.
    routes.append([inside,node(angled,-.26,-.25,258)])
    routes.append([inside,node(angled,-.26,1.25,258)])
    routes.append([twin_door,node(angled,.22,-.22,258)])
    path(straight,1,[entry,(.72,1.53),(1.28,1.53),(1.72,1.38)])
    path(straight,2,[(1.5,1.55),(.5,1.55),(.5,.78)])
    path(straight,2,[(1.5,1.55),(2.50,1.15),(2.50,.50),(2.50,-.35)])
    return grid(fields,points,routes)
