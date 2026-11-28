"""Source-preservation and live-cell regressions for the Council Club replacement."""
from pathlib import Path
import argparse
import json
import math
import struct

from build_property_catalog import config_files, records
from build_ore_placement import split_reference_fields
import requiem_cities_council_club as club

ROOT=Path(__file__).resolve().parents[1]


def test_live_club(directory=ROOT/'optional/requiem_cities'):
    files=config_files(Path.home()/'Library/Preferences/openmw/openmw.cfg')[0]
    master=next(p for p in files if p.name.lower()=='morrowind.esm')
    source=list(records(master))
    plugins=[list(records(directory/n)) for n in ('Requiem_Cities.omwaddon','Requiem_Cities_RU.omwaddon')]
    def cell(rows):
        fields=next(f for k,f,_ in rows if k=='CELL' and f[0][1].rstrip(b'\0')==club.CELL.encode())
        _,refs=split_reference_fields(fields)
        return {struct.unpack('<I',dict(r)['FRMR'])[0]:dict(r) for r in refs}
    native,edited=cell(source),cell(plugins[0])
    merged={i:edited.get(i|0x1000000,r) for i,r in native.items()}
    merged.update({i:r for i,r in edited.items() if not i>>24})
    live={i:r for i,r in merged.items() if 'DELE' not in r}
    source_defs={dict(f)['NAME'].rstrip(b'\0').decode('cp1251').lower():(k,f)
                 for k,f,_ in source if k in ('NPC_','CONT')}
    # The retained containers preserve their base, contents, lock, trap, owner
    # and refnum. The user explicitly permits removal of ordinary/empty stock.
    stock={i for i,r in native.items() if r['NAME'].rstrip(b'\0').decode('cp1251').lower() in source_defs
           and source_defs[r['NAME'].rstrip(b'\0').decode('cp1251').lower()][0]=='CONT'}
    assert stock==club.STOCK.keys()|club.REMOVED_STOCK and len(stock)==14
    assert (club.REMOVED_STOCK|club.REMOVED_UPPER_TABLE|club.REMOVED_SEATING|club.REMOVED_WATER_CORNER).isdisjoint(live)
    stock-=club.REMOVED_STOCK
    for i in stock|club.POSTS.keys():
        row=live[i]
        assert row['FRMR']==struct.pack('<I',i|0x1000000)
        ignored={'DATA','FRMR'}|({'NAME'} if i in club.BASE_OVERRIDES else set())
        assert [(t,v) for t,v in native[i].items() if t not in ignored]==[(t,v) for t,v in row.items() if t not in ignored]
        if i in club.BASE_OVERRIDES:assert row['NAME'].rstrip(b'\0').decode()==club.BASE_OVERRIDES[i]
    assert live[0xdf30]['NAME']==b'crate_brandy\0'
    crate=dict(source_defs['crate_brandy'][1])
    assert crate['NPCO'][:4]==struct.pack('<i',5) and b'potion_cyro_brandy_01' in crate['NPCO']
    assert {0xdeeb,0xdef6,0x3b948,0xdec9}.isdisjoint(live)
    assert not any(b'rent_balmora_council' in v.lower() for r in live.values() for t,v in r.items() if t in ('NAME','BNAM'))
    assert sum(r['NAME']==b'in_hlaalu_room_stairsl\0' for r in live.values())==1
    assert not any(r['NAME']==b'in_hlaalu_hall_stairsl\0' for r in live.values())
    assert set(live)-set(native)==set(club.FURNISHINGS), 'Only the approved office/service/seating/water props are added'
    for i,(group,pose) in club.FURNISHINGS.items():
        assert live[i]['NAME'].rstrip(b'\0').decode()==pose[0]
        assert (live[i].get('ANAM')==b'banor seran\0') if group!='seat' else 'ANAM' not in live[i]
        assert abs(struct.unpack('<f',live[i].get('XSCL',struct.pack('<f',1)))[0]-club.FURNISHING_SCALES.get(i,1))<1e-6
    # All unchanged source references retain their exact full pose, scale and
    # metadata. In particular the complete stair, upper rail and load portal
    # cannot acquire an added beam, wall or landing from the withdrawn study.
    moved={i for i,p in (club.STOCK|club.POSTS).items() if len(p)>1}
    moved|={club.STOCK_SHELL,club.STOCK_DOOR,0xdf14,0x76423,0xdf26,*club.SOURCE_OFFSETS,*club.MAIN_TABLE_GROUP}
    for i,r in live.items():
        if i in moved or i in club.FURNISHINGS:continue
        assert {t:v for t,v in r.items() if t!='FRMR'}=={t:v for t,v in native[i].items() if t!='FRMR'},hex(i)
    assert live[0xa4d6]['DATA']==native[0xa4d6]['DATA']
    assert live[club.INNER_DOOR]['DATA']==native[club.INNER_DOOR]['DATA']
    for i in club.MAIN_TABLE_GROUP:
        x,y,z,rx,ry,rz=struct.unpack('<6f',native[i]['DATA'])
        tx,ty=club.MAIN_TABLE_TARGET;sx,sy=club.MAIN_TABLE_SOURCE
        actual=struct.unpack('<6f',live[i]['DATA'])
        assert all(abs(a-b)<.0001 for a,b in zip(actual,(tx+y-sy,ty-x+sx,z+club.MAIN_TABLE_LIFT,rx,ry,rz+math.pi/2))),hex(i)
        assert {k:v for k,v in live[i].items() if k not in ('DATA','FRMR')}=={k:v for k,v in native[i].items() if k not in ('DATA','FRMR')}
    # Reuse the exact existing Eight Plates water source, without a new base
    # record, alias or a parallel refill script.
    eight=next(f for k,f,_ in plugins[0] if k=='CELL' and f[0][1].rstrip(b'\0')==b'Balmora, Eight Plates')
    _,eight_refs=split_reference_fields(eight)
    existing_keg=next(dict(r) for r in eight_refs if int.from_bytes(dict(r)['FRMR'],'little')==0x100dd22)
    assert live[0x3214]['NAME'].lower()==existing_keg['NAME'].lower()==b'furn_de_kegstand\0'
    assert not any(dict(f).get('NAME',b'').lower()==b'furn_de_kegstand\0' for k,f,_ in plugins[0] if k=='STAT')
    assert struct.unpack('<6f',live[club.STOCK_SHELL]['DATA'])[:3]==(0,0,-128)
    assert struct.unpack('<6f',live[club.STOCK_DOOR]['DATA'])[:3]==(64,128,-128)
    # No orphan side ramps / bedroom floors or separate D0 stock bay survive.
    for i,r in live.items():
        if r['NAME'].startswith(b'in_hlaalu_') and i not in (club.STOCK_DOOR,club.INNER_DOOR):
            x,y,z,*_=struct.unpack('<6f',r['DATA'])
            assert x>=-0.001 and y>=-0.001 and y<=512 and z>=-128,(hex(i),x,y,z)
    for k in ('DODT','DNAM'):
        assert live[club.INNER_DOOR].get(k)==native[club.INNER_DOOR].get(k)
    exterior=[];original_exterior=[]
    for rows,out,want in ((plugins[0],exterior,club.STREET_DOOR|0x1000000),(source,original_exterior,club.STREET_DOOR)):
        for k,f,_ in rows:
            if k=='CELL':
                _,rs=split_reference_fields(f)
                out.extend(dict(r) for r in rs if dict(r)['FRMR']==struct.pack('<I',want))
    assert len(exterior)==len(original_exterior)==1
    assert {t:v for t,v in exterior[0].items() if t!='FRMR'}=={t:v for t,v in original_exterior[0].items() if t!='FRMR'}
    source_npcs={rid:f for rid,(k,f) in source_defs.items() if k=='NPC_'}
    for russian,rows in enumerate(plugins):
        crate=next(f for k,f,_ in rows if k=='CONT' and dict(f)['NAME'].rstrip(b'\0').decode()==club.DRINK_CRATE)
        assert [(t,v) for t,v in crate if t=='NPCO']==[(t,v) for t,v in source_defs['barrel_01_drinks'][1] if t=='NPCO']
        assert dict(crate)['MODL']==dict(source_defs['crate_01_food_misc01'][1])['MODL']
        assert dict(crate)['FNAM'].rstrip(b'\0').decode('cp1251')==('Ящик с выпивкой' if russian else 'Crate of drinks')
        for rid,(item,en,ru) in club.FOOD_SACKS.items():
            bag=next(f for k,f,_ in rows if k=='CONT' and dict(f)['NAME'].rstrip(b'\0').decode()==rid)
            src=source_defs['com_sack_02_chpfood3'][1]
            assert dict(bag)['MODL']==dict(src)['MODL']
            assert [v for t,v in bag if t=='NPCO']==[dict(src)['NPCO'][:4]+item.encode().ljust(32,b'\0')]
            assert dict(bag)['FNAM'].rstrip(b'\0').decode('cp1251')==(ru if russian else en)
        cupboard=next(f for k,f,_ in rows if k=='CONT' and dict(f)['NAME'].rstrip(b'\0').decode()==club.DISH_CUPBOARD)
        assert [v for t,v in cupboard if t=='NPCO']==[v for t,v in source_defs['com_cupboard_goblets'][1] if t=='NPCO']
        book=next(dict(f) for k,f,_ in rows if k=='BOOK' and dict(f)['NAME'].rstrip(b'\0').decode()==club.LEDGER)
        assert not any(t in book for t in ('SCRI','ENAM'))
        weight,value,scroll,skill,enchant=struct.unpack('<f4i',book['BKDT'])
        assert value==0 and scroll==0 and skill==-1
        text=book['TEXT'].rstrip(b'\0').decode('cp1251')
        assert ('Банор Серан' if russian else 'Banor Seran') in text
        assert 'requiem' not in text.lower() and 'player' not in text.lower()
        npcs={dict(f)['NAME'].rstrip(b'\0').decode():f for k,f,_ in rows if k=='NPC_'}
        for n,(rid,*_) in enumerate(club.POSTS.values()):
            old=[(t,v) for t,v in source_npcs[rid] if not t.startswith('AI_') and t not in ('FNAM','SCRI')]
            now=[(t,v) for t,v in npcs[rid] if not t.startswith('AI_') and t not in ('FNAM','SCRI')]
            assert old==now # includes inventory/key, faction, class, stats and services
            assert struct.unpack_from('<H',dict(npcs[rid])['AI_W'])[0]==0
            assert dict(npcs[rid])['FNAM'].rstrip(b'\0').decode('cp1251')==(club.NAMES if russian else club.EN_NAMES)[n]
        assert 'SCRI' not in dict(npcs['banor seran'])
        infos={dict(f)['INAM'].rstrip(b'\0').decode():dict(f) for k,f,_ in rows if k=='INFO'}
        assert 'DELE' in infos['1271813945413015993']
        refusal=infos['rqcity_council_no_rooms']
        assert not any(k in refusal for k in ('SCVR','BNAM')) and refusal['PNAM']==b'\0'
        assert refusal['ONAM']==b'banor seran\0'
        assert 'player' not in refusal['NAME'].decode('cp1251').lower()
    grid=next(dict(f) for k,f,_ in plugins[0] if k=='PGRD' and dict(f)['NAME'].rstrip(b'\0')==club.CELL.encode())
    assert grid['DATA'][-2:]==bytes(2) and not grid.get('PGRP') and not grid.get('PGRC')
    print('PASS Council Club: original cell/portal, six identities/services/key, seven retained stock refs/locks/owners; no equipment chest; native drink supply and bread/jerky bags, no rental, deferred NPC paths and RU/EN')


def test_stock_geometry(plugin=ROOT/'optional/requiem_cities/Requiem_Cities.omwaddon'):
    import numpy as np
    from test_requiem_cities_placements import Scene,edges,crossings
    cache=Path('/private/tmp/requiem-council-live-20261115/geometry')
    cache.mkdir(parents=True,exist_ok=True)
    scene=Scene(Path.home()/'Library/Preferences/openmw/openmw.cfg',
                plugin,cache,cell=club.CELL)
    architecture=[i for i in scene.live if scene.name(i).startswith('in_hlaalu_') and scene.kind(i)=='STAT']
    walls=np.concatenate([v[f] for i in architecture for v,f in scene.transformed(i)])
    normals=np.cross(walls[:,1]-walls[:,0],walls[:,2]-walls[:,0])
    walls=walls[abs(normals[:,2])<np.linalg.norm(normals,axis=1)*.85]
    meshes={i:np.concatenate([v[f] for v,f in scene.transformed(i)]) for i in club.STOCK}
    failures=[]
    for i,tris in meshes.items():
        lo,hi=tris.min((0,1)),tris.max((0,1))
        near=walls[(walls.max(1)>=lo+.5).all(1)&(walls.min(1)<=hi-.5).all(1)]
        if len(crossings(edges(tris),near)):failures.append(('wall',hex(i),scene.name(i)))
        for j,other in meshes.items():
            if j<=i:continue
            a,b=other.min((0,1)),other.max((0,1))
            if (hi<a+.5).any() or (b<lo+.5).any():continue
            hits=np.concatenate((crossings(edges(tris),other).reshape(-1,3),crossings(edges(other),tris).reshape(-1,3)))
            if len(hits):failures.append(('stock',hex(i),hex(j)))
    # Repositioned supplies and personal basket must also clear existing bar,
    # shelf, table and seat meshes. Source cash chest remains unedited.
    furniture=[j for j in scene.live if scene.kind(j) in ('STAT','ACTI') and scene.name(j).startswith('furn_de_') and not any(w in scene.name(j) for w in ('rug','tapestry','rope'))]
    for i,tris in meshes.items():
        if len(club.STOCK[i])==1:continue
        lo,hi=tris.min((0,1)),tris.max((0,1))
        for j in furniture:
            other=np.concatenate([v[f] for v,f in scene.transformed(j)])
            a,b=other.min((0,1)),other.max((0,1))
            if (hi<a+.5).any() or (b<lo+.5).any():continue
            if len(crossings(edges(tris),other)) or len(crossings(edges(other),tris)):
                failures.append(('furniture',hex(i),hex(j),scene.name(j)))
    assert not failures,failures
    print('PASS Council Club: seven retained stock meshes clear walls and one another at preserved native scales')
    test_access_geometry(scene,architecture)
    test_furnishings_geometry(scene,architecture)
    test_dining_passage(scene,architecture)


def test_access_geometry(scene,architecture):
    """New stock access and floor/ceiling joins; native walking is separate."""
    import math
    import numpy as np
    from test_requiem_cities_placements import hull,overlap,ray_height
    tris=np.concatenate([v[f] for i in architecture for v,f in scene.transformed(i)])
    # Interior floor samples at both restored levels, both ends of the stair
    # and either side of the existing D2-to-D1 doorway.
    for x,y,z in ((0,256,-251),(0,512,-251),(256,256,-251),(256,512,-251),
                  (512,0,-251),(512,256,-251),(512,512,-251),(0,70,-251),
                  (0,145,-251),(320,80,-251),(0,0,5),(0,256,5),(256,256,5),(160,104,5)):
        height=ray_height(tris,x,y,z+2,False)
        assert height is not None and abs(height-z)<.1,(x,y,z,height)
    # New user rule: lids and bags remain accessible. No stacked containers,
    # and every moved warehouse container stands on the native floor.
    stock_ids=[i for i,p in club.STOCK.items() if len(p)>1]
    for i in stock_ids:
        v=scene.verts(i)
        assert abs(v[:,2].min()+251)<.1,('unsupported stock',hex(i),v[:,2].min())
        for j in stock_ids:
            if j<=i:continue
            assert not overlap(hull(v[:,:2]),hull(scene.verts(j)[:,:2])),('stacked stock',hex(i),hex(j))
    # A 52-wide standing area inside the warehouse, without claiming that a
    # player must walk between every rear container to activate it.
    for x,y in ((0,78),(0,106),(0,150)):
        for i in club.STOCK:
            v=scene.verts(i);lo,hi=v.min(0),v.max(0)
            if lo[2]>=-251+128 or hi[2]<=-251+2:continue
            nearest=np.maximum(lo[:2],np.minimum(hi[:2],[x,y]))
            assert np.linalg.norm(nearest-[x,y])>=26,(x,y,hex(i))
    # Sweep the expected native positive opening arc. Native activation and
    # traversal are separate acceptance checks, not implied by these samples. All containers
    # and the original bar/table/seat cluster must stay outside its full arc.
    solids=[i for i in scene.live if scene.kind(i)=='CONT' or scene.kind(i) in ('STAT','ACTI') and scene.name(i).startswith('furn_de_') and not any(w in scene.name(i) for w in ('rug','tapestry','rope'))]
    samples=0
    for deg in range(0,91,3):
        v=np.concatenate([v for v,f in scene.transformed(club.STOCK_DOOR,math.radians(deg))])
        shape=hull(v[:,:2]);lo,hi=v.min(0),v.max(0)
        for i in solids:
            other=scene.verts(i);a,b=other.min(0),other.max(0)
            if a[2]>=hi[2]-2 or b[2]<=lo[2]+2:continue
            assert not overlap(shape,hull(other[:,:2]),margin=.5),('stock door',deg,hex(i),scene.name(i))
        samples+=1
    print(f'PASS Council Club: native floor/threshold samples, 52-wide stock entrance and {samples} stock door poses')


def test_furnishings_geometry(scene,architecture):
    import numpy as np
    from test_requiem_cities_placements import edges,crossings,ray_height
    ids=set(club.FURNISHINGS)
    def mesh(i):return np.concatenate([v[f] for v,f in scene.transformed(i)])
    arches=np.concatenate([mesh(i) for i in architecture])
    normals=np.cross(arches[:,1]-arches[:,0],arches[:,2]-arches[:,0])
    walls=arches[abs(normals[:,2])<np.linalg.norm(normals,axis=1)*.85]
    objects={}
    for i in scene.live:
        if i in architecture or scene.kind(i) not in ('STAT','ACTI','CONT','MISC','INGR','BOOK','ALCH','LIGH') or scene.name(i)=='northmarker':continue
        if scene.transformed(i):objects[i]=mesh(i)
    failures=[]
    for i in ids:
        t=objects[i];lo,hi=t.min((0,1)),t.max((0,1))
        near=walls[(walls.max(1)>=lo+.2).all(1)&(walls.min(1)<=hi-.2).all(1)]
        if len(crossings(edges(t),near)):failures.append(('wall',hex(i)))
        for j,other in objects.items():
            if j==i or j in ids and j<i:continue
            a,b=other.min((0,1)),other.max((0,1))
            if (hi<a+.2).any() or (b<lo+.2).any():continue
            if len(crossings(edges(t),other)) or len(crossings(edges(other),t)):
                failures.append(('object',hex(i),hex(j),scene.name(j)))
        v=scene.verts(i);floor=5 if club.FURNISHINGS[i][1][3]>0 else -251
        if i not in club.SUPPORTS:
            assert abs(lo[2]-floor)<.05,('floor support',hex(i),lo[2],floor)
        else:
            low=v[v[:,2]<v[:,2].min()+.02];under=objects[club.SUPPORTS[i]]
            gaps=[point[2]-h for point in low if (h:=ray_height(under,*point[:2],10000,False)) is not None]
            # On a carved/sloped tabletop, actual contact may be above the
            # prop's globally lowest vertex (especially the curved quill).
            all_gaps=[point[2]-h for point in v if (h:=ray_height(under,*point[:2],10000,False)) is not None]
            assert len(gaps)==len(low),(hex(i),'unsupported feet')
            assert all_gaps and min(all_gaps)>=-.1 and min(all_gaps)<.15 and max(gaps)<1,(hex(i),gaps)
    assert not failures,failures
    # Explicit standing/approach corridors clear all newly placed furniture.
    routes=[(x,y,z) for z,pts in ((5,((0,240),(0,180),(0,104),(80,104),(160,104),(0,190),(80,190),(140,190),(253,190),(253,240))),
                                   (-251,((400,0),(470,0),(470,80),(470,140),(510,140),(510,80)))) for x,y in pts]
    for x,y,z in routes:
        assert abs(ray_height(arches,x,y,z+2,False)-z)<.1
        for i in ids:
            a,b=objects[i].min((0,1)),objects[i].max((0,1))
            if a[2]>=z+128 or b[2]<=z+2:continue
            nearest=np.maximum(a[:2],np.minimum(b[:2],[x,y]))
            assert np.linalg.norm(nearest-[x,y])>=26,('approach',x,y,hex(i))
    print(f'PASS Council Club:{len(ids)} fixtures clear existing geometry, measured supports and{len(routes)} standing/approach targets')


def test_dining_passage(scene,architecture):
    """The screenshot's front aisle fits a full actor, separately from seating."""
    import numpy as np
    from test_requiem_cities_placements import hull,overlap,ray_height
    from test_cities_interior_refit import intersects
    arches=np.concatenate([v[f]for i in architecture for v,f in scene.transformed(i)])
    normals=np.cross(arches[:,1]-arches[:,0],arches[:,2]-arches[:,0])
    walls=arches[abs(normals[:,2])<np.linalg.norm(normals,axis=1)*.85]
    table=np.concatenate([v[f]for v,f in scene.transformed(0xdeca)])
    assert not intersects(table,walls),'table pushed into rear wall'
    low=scene.verts(0xdeca);low=low[low[:,2]<low[:,2].min()+.02]
    rug=np.concatenate([v[f]for v,f in scene.transformed(0xdf26)])
    for point in low:assert abs(point[2]-ray_height(rug,*point[:2],point[2]+2,False))<.05
    solids=[i for i in scene.live if scene.kind(i)in('STAT','ACTI','CONT')and
            any(w in scene.name(i)for w in('table','chair','stool','bar_','cupboard','chest','basket','kegstand'))]
    rings=np.array([(np.cos(a),np.sin(a))for a in np.linspace(0,np.pi*2,32,endpoint=False)])*32
    for x in np.linspace(120,470,36):
        p=np.array([x,365]);assert abs(ray_height(arches,*p,-249,False)+251)<.1
        for i in solids:
            v=scene.verts(i)
            if v[:,2].min()>=-115 or v[:,2].max()<=-249:continue
            assert not overlap(p+rings,hull(v[:,:2])),('front aisle',x,hex(i))
    print('PASS Council Club: table clears wall/support; continuous64-unit front passage')


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--geometry',action='store_true')
    args=parser.parse_args()
    test_live_club()
    if args.geometry:test_stock_geometry()
