"""Restore the original Council Club upper/main floors, with stock inside D1.

NPC paths/schedules are deliberately deferred for the user's first review.
Resident identities, retained ownership and quest links stay. Stock is
explicitly repurposed for bought ready-to-eat food and drinks.
"""
import math
import struct

from build_ore_placement import cstring, record, split_reference_fields
from build_property_catalog import records
from requiem_cities_mages_guild import changed, deleted, master_ref, placement_writer

CELL='Balmora, Council Club'
STREET_DOOR=0xa0d6
INNER_DOOR=0xdec1
STOCK_DOOR=0x7641f
STOCK_SHELL=0x76420
# Retain original posts except Madrale, whose bedroom wing is removed.
POSTS={
    0x10826:('banor seran',),
    0x10827:('vadusa sathryon',),
    0x10828:('marasa aren',),
    0x10829:('madrale thirith',520,360,-250,270),
    0x1082a:('sovor trandel',),
    0x596fa:('thanelen velas',),
}
NAMES=('Банор Серан','Вадуза Сатрион','Мараса Арен','Мадраль Тирит','Совор Трандел','Танелен Велас')
EN_NAMES=('Banor Seran','Vadusa Sathryon','Marasa Aren','Madrale Thirith','Sovor Trandel','Thanelen Velas')
# Supplies are separate floor containers: quest/ordinary drink crates at the
# back, two ready-food bags and a drink barrel in front. Personal special loot
# moves behind the counter; the cash chest stays on its original bar shelf.
DRINK_CRATE='rqcity_council_drinks_crate'
FOOD_SACKS={
    'rqcity_council_bread_sack':('ingred_bread_01','Sack of bread','Мешок с хлебом'),
    'rqcity_council_jerky_sack':('ingred_scrib_jerky_01','Sack of scrib jerky','Мешок с вяленой скрибятиной'),
}
BASE_OVERRIDES={0xdf31:DRINK_CRATE,0xdf29:'barrel_01_drinks',
                0xdf2c:'rqcity_council_bread_sack',0xdf2d:'rqcity_council_jerky_sack'}
STOCK={
    0xdf30:('crate_brandy',-40,-54,-219,0),
    0xdf31:('crate_01_food_misc01',40,-54,-219,0),
    0xdf2c:('com_sack_02_chpfood3',-54,22,-224.845,0),
    0xdf2d:('com_sack_02_chpfood3',0,22,-224.845,0),
    0xdf29:('barrel_01_ingredients',54,20,-217.6291982234,0),
    0xdf2b:('com_basket_01_pos',165,190,-215.749,0),
    0x5c477:('chest_small_02_rndgold',), # original bar shelf
}
REMOVED_UPPER_TABLE={0xdee0,*range(0xdf02,0xdf0e)} # table, chairs and supported tableware
REMOVED_STOCK={0x51117,0xdf28,0xdf2a,0xdf2e,0xdf2f,0x4bdf6,0xdef4}
REMOVED_SEATING={0xdecd,0xdee2} # benches partly tucked into the large table
REMOVED_WATER_CORNER={0x5c458,0x5c459} # planter and its grass, replaced together
MAIN_TABLE_GROUP={0xdeca,*range(0xded1,0xdedd),0x5c45a}
MAIN_TABLE_SOURCE=(283.81988525390625,508.1217956542969)
MAIN_TABLE_TARGET=(300,518) # rotate the whole dining group clockwise90 degrees
MAIN_TABLE_LIFT=.23246383666992188 # measured top of the relocated native rug


def stock_records(bases,russian=False):
    """Own crate model/content adapter; reuse source drink counts/list unchanged."""
    kind,crate=bases['crate_01_food_misc01']
    assert kind=='CONT'
    drinks=[(t,v) for t,v in bases['barrel_01_drinks'][1] if t=='NPCO']
    assert drinks
    fields=changed([(t,v) for t,v in crate if t!='NPCO'],
                   NAME=cstring(DRINK_CRATE),
                   FNAM=cstring('Ящик с выпивкой' if russian else 'Crate of drinks','cp1251'))
    out=[record('CONT',fields+drinks)]
    _,bag=bases['com_sack_02_chpfood3']
    original=[v for t,v in bag if t=='NPCO'];assert len(original)==1
    for rid,(item,en,ru) in FOOD_SACKS.items():
        assert item in bases,item
        fields=changed([(t,v) for t,v in bag if t!='NPCO'],NAME=cstring(rid),
                       FNAM=cstring(ru if russian else en,'cp1251'))
        # Keep the original food bag's quantity. Change only its generic raw
        # food list to an existing ready-to-eat food recognised by Requiem.
        fields.append(('NPCO',original[0][:4]+item.encode().ljust(32,b'\0')))
        out.append(record('CONT',fields))
    return out


LEDGER='rqcity_council_accounts'
DISH_CUPBOARD='rqcity_council_tableware'


def furnishing_records(bases,russian=False):
    fields=changed(bases['com_cupboard_goblets'][1],NAME=cstring(DISH_CUPBOARD),
                   FNAM=cstring('Буфет с посудой' if russian else 'Tableware cupboard','cp1251'))
    out=[record('CONT',fields)]
    text=('<FONT COLOR="000000">Клуб Совета — книга счетов<BR><BR>'
          'Принято: мазтэ, шеин, хлеб и вяленая скрибятина.<BR>'
          'С поставщиком рассчитаться после следующего привоза.<BR>'
          'Заказать глиняные кружки и блюда взамен разбитых.<BR><BR>Банор Серан</FONT>' if russian else
          '<FONT COLOR="000000">Council Club accounts<BR><BR>'
          'Received: mazte, shein, bread and scrib jerky.<BR>'
          'Settle with the supplier after the next delivery.<BR>'
          'Order clay cups and dishes to replace the broken ones.<BR><BR>Banor Seran</FONT>')
    # Own non-quest book. Preserve native weight/zero value/no skill teaching;
    # do not copy a quest script, enchanted payload or another ledger's text.
    fields=changed([(t,v) for t,v in bases['bk_gnisiseggmineledger'][1] if t not in ('SCRI','ENAM')],
                   NAME=cstring(LEDGER),FNAM=cstring('Книга счетов Клуба Совета' if russian else 'Council Club accounts','cp1251'),
                   TEXT=cstring(text,'cp1251'))
    out.append(record('BOOK',fields))
    return out


# New placements use the former upper table corner, lower dining group and
# east service/water wall. Origins are measured at source floors5/-251. Furniture keeps
# native scale; only the account book is85% to fit the writing leaf.
FURNISHINGS={
    0x3200:('office',('de_p_desk_01',312,240,57.6826706,90)),
    0x3201:('seat',('furn_de_p_chair_01',198,240,42.3227577,270)),
    0x3202:('office',('com_cupboard_01',181,315,32.1096842,0)),
    0x3203:('service',(DISH_CUPBOARD,568,140,-223.8903158,90)),
    0x3204:('wash',('ab_furn_lwbowlwater',568,126,-189.4505164,90)),
    0x3205:('wash',('misc_de_pitcher_01',568,171,-182.8445782,0)),
    0x3206:('wash',('misc_de_foldedcloth00',587,170,-196.7606358,0)),
    0x3207:('wash',('misc_com_bucket_01',568,210,-233.2081642,0)),
    0x3208:('office',(LEDGER,296,246,77.3404105,180)),
    0x3209:('office',('misc_inkwell',305,204,80.6327183,90)),
    0x320a:('office',('misc_quill',293,201,75.8808309,180)),
    0x320b:('office',('light_de_candle_04_64',297,290,93.9823732,90)),
    0x320c:('serve',('misc_com_redware_plate',222,250,-183.2870161,0)),
    0x320d:('serve',('misc_de_goblet_05',225,280,-178.3725182,0)),
    0x320e:('serve',('misc_com_redware_plate',304,280,-183.2869834,0)),
    0x320f:('serve',('misc_de_goblet_05',307,250,-178.372488,0)),
    0x3210:('seat',('furn_de_p_chair_01',207,503,-213.4447785,270)),
    0x3211:('seat',('furn_de_p_chair_01',207,573,-213.4447785,270)),
    0x3212:('seat',('furn_de_p_chair_01',393,503,-213.4447785,90)),
    0x3213:('seat',('furn_de_p_chair_01',393,573,-213.4447785,90)),
    # Exact native base used in Eight Plates (0xdd22), already recognised by
    # Sun's Dusk's well provider. No alias, refill handler or dependency edit.
    0x3214:('water',('furn_de_kegstand',550,-18,-188.0644226,180)),
}
# Display props rest on these actual furniture meshes, rather than arbitrary Z.
FURNISHING_SCALES={0x3208:.85} # account book fits the native writing leaf
SOURCE_OFFSETS={0x5c468:(-96,0,0),0x5c469:(-96,0,0)}
SUPPORTS={0x3204:0x3203,0x3205:0x3203,0x3206:0x3203,
          0x3208:0x3200,0x3209:0x3200,0x320a:0x3200,0x320b:0x3200,
          0x320c:0xdee5,0x320d:0xdee5,0x320e:0xdee4,0x320f:0xdee4}
SUPPORTS.update({i:0xdf26 for i in range(0x3210,0x3214)})


def exterior(refs):
    # Original inside arrival now matches the restored entrance floor again.
    return master_ref(refs,STREET_DOOR,'hlaalu_loaddoor_ 02')


def removed(index,pose):
    """Retire D0, side approach C1-C4 and bedrooms, not the original stair."""
    x,y,z=pose[:3]
    return index in REMOVED_STOCK|REMOVED_UPPER_TABLE|REMOVED_SEATING|REMOVED_WATER_CORNER or index in (0x59c75,0xa4ed) or x < -128.1 or y > 640 or z < -300 or y < -128.1


def residents(bases,russian=False):
    out=[]
    for n,(rid,*_) in enumerate(POSTS.values()):
        kind,fields=bases[rid]
        # Keep identity/stats/services/inventory. Follow packages referenced old
        # posts; use native stationary idle until a reviewed schedule is authored.
        fields=[(t,v) for t,v in fields if not t.startswith('AI_') and not (rid=='banor seran' and t=='SCRI')]
        fields=changed(fields,FNAM=cstring((NAMES if russian else EN_NAMES)[n],'cp1251'))
        fields.append(('AI_W',struct.pack('<HHB8BB',0,5,0,60,20,10,10,0,0,0,0,1)))
        out.append(record(kind,fields))
    return out


def interior(master,bases):
    fields=next(f for k,f,_ in records(master) if k=='CELL' and f[0][1].rstrip(b'\0')==CELL.encode())
    header,refs=split_reference_fields(fields)
    parts=[(t,v) for t,v in header if t!='NAM0']
    for raw in refs:
        row=dict(raw);idx=struct.unpack('<I',row['FRMR'])[0]
        rid=row['NAME'].rstrip(b'\0').decode('cp1251').lower()
        native=master_ref(refs,idx,rid)
        pose=struct.unpack('<6f',row['DATA']);edits={}
        target=POSTS.get(idx) or STOCK.get(idx)
        if target:
            expected,*target_pose=target
            assert expected==rid,(idx,rid,expected)
            if target_pose:
                x,y,z,yaw=target_pose
                edits['DATA']=struct.pack('<6f',x,y,z,0,0,math.radians(yaw))
            if idx in BASE_OVERRIDES:edits['NAME']=cstring(BASE_OVERRIDES[idx])
        elif idx in (STOCK_SHELL,STOCK_DOOR):
            x,y,z,rx,ry,rz=pose
            edits['DATA']=struct.pack('<6f',x,y+256,z,rx,ry,rz)
            if idx==STOCK_DOOR:
                edits['NAME']=cstring('in_hlaalu_door') # no rental script
        elif idx in (0xdf14,0x76423):
            # Move the original stock lantern and its suspension together,
            # above the clear front strip, away from the stored supplies.
            x,y,z,rx,ry,rz=pose
            edits['DATA']=struct.pack('<6f',x-40,y+384,z,rx,ry,rz)
        elif idx in SOURCE_OFFSETS:
            dx,dy,dz=SOURCE_OFFSETS[idx];x,y,z,rx,ry,rz=pose
            edits['DATA']=struct.pack('<6f',x+dx,y+dy,z+dz,rx,ry,rz)
        elif idx in MAIN_TABLE_GROUP:
            x,y,z,rx,ry,rz=pose;sx,sy=MAIN_TABLE_SOURCE;tx,ty=MAIN_TABLE_TARGET
            edits['DATA']=struct.pack('<6f',tx+y-sy,ty-x+sx,z+MAIN_TABLE_LIFT,rx,ry,rz+math.pi/2)
        elif idx==0xdf26:
            # Dining group now fits wholly on the same rug, clear of the
            # service corner. Match its native rotation and actual top.
            x,y,z,rx,ry,rz=pose
            edits['DATA']=struct.pack('<6f',*MAIN_TABLE_TARGET,z,rx,ry,rz+math.pi/2)
        elif idx!=0x46ead and removed(idx,pose):
            parts.extend(deleted(native));continue
        # Unchanged original refs keep exact DATA, including seat rotations,
        # original lights, loose bar clutter, portal and rail/beam joints.
        parts.extend(changed(native,**edits))
    put=placement_writer(parts,bases|{LEDGER,DISH_CUPBOARD})
    for idx,(group,pose) in FURNISHINGS.items():put(idx,pose,None if group=='seat' else 'banor seran',scale=FURNISHING_SCALES.get(idx,1))
    return record('CELL',parts)


def pathgrid(master):
    # Retire the old room graph; new NPC navigation is explicitly deferred.
    fields=next(f for k,f,_ in records(master) if k=='PGRD' and dict(f)['NAME'].rstrip(b'\0')==CELL.encode())
    return record('PGRD',[(t,dict(fields)['DATA'][:-2]+bytes(2) if t=='DATA' else v)
                          for t,v in fields if t not in ('PGRP','PGRC')])


def dialogue(master,russian=False):
    """No offer/payment or stale bedroom directions. Preserve other quest INFOs."""
    greeting='6803319322889519433';purchase='1271813945413015993'
    groups={};topic=None
    for k,f,_ in records(master):
        if k=='DIAL':topic=f
        elif k=='INFO' and dict(f)['INAM'].rstrip(b'\0').decode() in (greeting,purchase):
            groups[dict(f)['INAM'].rstrip(b'\0').decode()]=(topic,f)
    assert len(groups)==2
    out=[]
    d,info=groups[greeting]
    text=('Добрый день. Я Банор Серан, содержу Клуб Совета здесь, в Балморе. '
          'Выпивка и товары — у стойки внизу. Если ищешь кого-то или какое-то место, спрашивай.' if russian else
          "Good day. I'm Banor Seran. I keep the Council Club here in Balmora. "
          "Drinks and goods are at the bar downstairs. If you're looking for someone or somewhere, ask.")
    out.extend((record('DIAL',d),record('INFO',changed(info,NAME=cstring(text,'cp1251')))))
    d,info=groups[purchase]
    out.extend((record('DIAL',d),record('INFO',[(t,v) for t,v in info if t in ('INAM','PNAM','NNAM')]+[('DELE',bytes(4))])))
    first=None;in_beds=False
    for k,f,_ in records(master):
        if k=='DIAL':in_beds=dict(f)['NAME']==dict(d)['NAME']
        elif k=='INFO' and in_beds:first=dict(f)['INAM'];break
    assert first
    text='Комнат не сдаю. Здесь можно выпить и посидеть.' if russian else "I don't rent rooms. You can have a drink and a seat."
    # First actor-specific INFO prevents all generic Publican choices, even if
    # the bed topic was learned elsewhere. No rental local/global or gold edits.
    out.append(record('INFO',[('INAM',cstring('rqcity_council_no_rooms')),('PNAM',b'\0'),('NNAM',first),
                              ('DATA',struct.pack('<ii4b',0,0,-1,-1,-1,0)),
                              ('ONAM',cstring('banor seran')),('NAME',cstring(text,'cp1251'))]))
    return out
