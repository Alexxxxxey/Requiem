"""Check the guild/Lucky Lockup refit against source metadata and actual meshes.

Requires the installed read-only masters and NumPy. Native furniture use and
walking remain separate acceptance checks. No game files are modified.
"""
import argparse
import json
from pathlib import Path
import struct
import tempfile
from unittest.mock import patch

import numpy as np

from build_property_catalog import config_files, records, subs
from build_ore_placement import split_reference_fields
import requiem_cities_mages_guild as mages
import requiem_cities_fighters_guild as fighters
import requiem_cities_lucky_study as lucky
import requiem_cities_interior_refit as refit
from test_requiem_cities_placements import Scene, crossings, edges, hull, overlap, ray_height

ROOT=Path(__file__).resolve().parents[1]
BUILDERS={'mages':mages.guild_cell,'fighters':fighters.cell,'lucky':lucky.interior}
TOKENS=('chair','bench','stool','table','desk','cupboard','closet','chest','crate',
        'sack','basket','barrel','anvil','dummy','target','weprack','spearholder',
        'bed_','wallscreen','de_bar_','kegstand','basin','fireplace','bookshelf','scrollrack')


def base_name(row):
    return row['NAME'].rstrip(b'\0').decode('cp1251').lower()


def fields_by_id(rows):
    return {int.from_bytes(dict(r)['FRMR'],'little')&0xffffff:dict(r) for r in rows}


def provenance(scene,key,master):
    layout=json.loads(refit.LAYOUT.read_text())[key]
    # Ask the same existing builder for its pre-refit cell, then merge the
    # native inherited refs. This guards objects intentionally left in place.
    with patch.object(refit,'refine',lambda parts,bases,key,inherited=():parts):
        raw=BUILDERS[key](master,scene.defs.keys())
    # The shared integrated-pillow pass is applied after each Cities builder.
    # Its explicit loose-pillow deletions are part of today's baseline too.
    from bed_pillow_records import PROFILE,patch_city_record
    from build_ingredient_harvest_patch import Record
    raw=patch_city_record(Record(raw[:4],raw[16:],*struct.unpack('<II',raw[8:16])),
                          __import__('build_requiem_cities').MASTERS,
                          json.loads(PROFILE.read_text())).raw
    header,refs=split_reference_fields(list(subs(raw[16:])))
    original=next(f for k,f,_ in records(master) if k=='CELL' and f[0][1].rstrip(b'\0').decode('cp1251')==layout['cell'])
    _,native=split_reference_fields(original)
    baseline=fields_by_id(native);baseline.update(fields_by_id(refs))
    baseline={i:r for i,r in baseline.items() if 'DELE' not in r}
    edits={int(r['ref'],16):r for r in layout['changes']}
    omitted={int(r['ref'],16):r for r in layout.get('omissions',[])}
    added={int(r['ref'],16) for r in layout['additions']}
    assert set(scene.live)==(baseline.keys()-omitted.keys())|added
    assert not added&baseline.keys()
    for i,before in baseline.items():
        if i in omitted:
            assert int.from_bytes(before['FRMR'],'little')>>24==0
            assert base_name(before)==omitted[i]['expected'] and omitted[i]['reason']
            allowed_arch = key=='mages' and ((i==0x55e and base_name(before)=='in_hlaalu_doorjamb') or (i in mages.OPEN_STAIR_SIDE_WALLS and base_name(before)=='in_hlaalu_wall'))
            assert scene.defs[base_name(before)][0]=='DOOR' or allowed_arch or not base_name(before).startswith(('in_hlaalu_','rqcity_mages_bay','rqcity_lucky_lockup_hall'))
            continue
        after=scene.live[i];edit=edits.get(i)
        ignored={'FRMR'}
        if edit:
            assert base_name(before)==edit['expected']
            assert scene.kind(i)!='NPC_'
            assert not base_name(before).startswith(('in_hlaalu_','rqcity_mages_bay','rqcity_lucky_lockup_hall')) or scene.kind(i)=='DOOR'
            ignored.add('DATA')
            assert after['DATA']==struct.pack('<6f',*edit['pose'])
            if 'base' in edit:
                ignored.add('NAME');assert base_name(after)==edit['base']
            if 'scale' in edit:
                ignored.add('XSCL');assert after['XSCL']==struct.pack('<f',edit['scale'])
        assert {t:v for t,v in before.items() if t not in ignored}=={t:v for t,v in after.items() if t not in ignored},(key,hex(i),'changed source metadata')
    if key=='mages':
        assert not {0xde2d,0xde6d,0x70562,0x3500,0xb29,0x644}&scene.live.keys()
        assert scene.pose(0x15317)[2]>261
        # The laboratory has one apparatus worktop and one adjacent heavy
        # floor apparatus; the service desk is no longer a second tool station.
        for i in (0xde8a,0xde8b,0xde8c):
            assert edits[i]['support']=='0xde21' and scene.kind(i)=='APPA'
        assert edits[0xde89]['floor']==-507 and 'support' not in edits[0xde89]
        # These are the existing containers, now rendered as shelf jars. Keep
        # every stock entry (including leveled/restocking counts), capacity,
        # flags and script from each original base, not only its label/model.
        for i in (0xde22,0xde23,0xde24,0xde25,0xde14):
            source=scene.defs[base_name(baseline[i])][1]
            current=scene.defs[scene.name(i)][1]
            art={'NAME','FNAM','MODL'}
            assert [(k,v) for k,v in source if k not in art]==[(k,v) for k,v in current if k not in art],(hex(i),'stock changed')
        # Nov20 explicitly moves the mushroom report to the dining rack and
        # exposes the flower report's tip under the common wardrobe. Original
        # parent-local offsets are superseded; identity/script metadata above
        # remains exact, and geometry checks the new hiding/activation sightlines.
        for i in (0x5f5d7,0x5f5d8):
            assert scene.defs[scene.name(i)][0]=='BOOK'
            assert dict(scene.defs[scene.name(i)][1])['SCRI'].rstrip(b'\0').lower()==b'ajirareports'
    return layout


def intersects(a,b):
    lo,hi=a.min((0,1)),a.max((0,1))
    b=b[(b.max(1)>=lo+.4).all(1)&(b.min(1)<=hi-.4).all(1)]
    return bool(len(b) and (len(crossings(edges(a),b)) or len(crossings(edges(b),a))))



def cradle_contacts(body,support):
    """A curved object rests on a rim, which may have no surface at its nadir."""
    points=np.unique(np.round(body.reshape(-1,3)[:,:2],5),axis=0)
    gaps=[]
    for x,y in points:
        bottom=ray_height(body,x,y,float(body[:,:,2].min())-1,True)
        rim=ray_height(support,x,y,float(body[:,:,2].max())+1,False)
        if bottom is not None and rim is not None:gaps.append((bottom-rim,x,y))
    if not gaps:return 0
    gaps=np.array(gaps);contacts=gaps[abs(gaps[:,0])<.5]
    # Reject both floating and interpenetrating candidates. Three separated
    # contacts distinguish a surrounding cradle from a single incidental edge.
    if gaps[:,0].min()<-.5 or len(contacts)<3:return 0
    if (np.ptp(contacts[:,1:],axis=0)<2).any():return 0
    return len(contacts)


def guard_contacts(scene, sword, rack, blade, stand):
    """Check the underside of each wing against a different upper rail."""
    _,_,z,_,_,yaw=scene.pose(rack)
    along=np.array([np.cos(yaw),-np.sin(yaw)])
    across=np.array([np.sin(yaw),np.cos(yaw)])
    centre=np.array(scene.pose(sword)[:2])
    # The clear slot in the OAAB rack is 5.7 units wide. Probe both sides
    # independently so a floor-standing or one-rail display cannot pass.
    contacts=0
    for side in (-1,1):
        gaps=[]
        for w in np.arange(2.8,5,.1):
            for t in (-.4,0,.4):
                xy=centre+across*w*side+along*t
                top=ray_height(stand,*xy,z+64,False)
                bottom=ray_height(blade,*xy,z-128,True)
                if top is not None and top>z+60 and bottom is not None:
                    gaps.append(bottom-top)
        assert gaps and -.12<=min(gaps)<.18,(hex(sword),'guard misses rail',side,min(gaps,default=None))
        contacts+=1
    assert blade[:,:,2].min()>stand[:,:,2].min()+3 and not intersects(blade,stand)
    grip_z=scene.pose(sword)[2]
    assert blade[:,:,2].max()<grip_z+12 and blade[:,:,2].min()<grip_z-32,(hex(sword),'blade must point down')
    return contacts


def report_hiding_places(scene,meshes):
    """Static hiding and normal-reach sightlines; not native quest acceptance."""
    flower,mushroom=0x5f5d8,0x5f5d7
    wardrobe,rack=meshes[0xde88],meshes[0xde7f]
    assert not intersects(meshes[flower],wardrobe)
    assert not intersects(meshes[mushroom],rack)
    fp=scene.pose(flower);fv=scene.verts(flower)
    underside=ray_height(wardrobe,*fp[:2],float(fv[:,2].min()),True)
    assert underside is not None and fv[:,2].max()+.2<underside<fv[:,2].max()+32
    # A small exposed end lies beyond the wardrobe's east-facing front.
    front=float(wardrobe[:,:,0].max())
    assert 2<fv[:,0].max()-front<14 and fv[:,0].min()<front-20
    mv=scene.verts(mushroom);rv=scene.verts(0xde7f)
    assert (mv[:,:2].min(0)>rv[:,:2].min(0)).all() and (mv[:,:2].max(0)<rv[:,:2].max(0)).all()
    assert rv[:,2].min()+20<mv[:,2].min()<rv[:,2].min()+40
    cloths=np.concatenate([scene.verts(i)for i in (0xdeba,0xdebb,0xdebc)])
    assert mv[:,1].max()+3<cloths[:,1].min() # rack opens north; scroll behind towels
    eyes={flower:np.array([front+64,fp[1],117.]),mushroom:np.array([45.,-500.,-395.])}
    out={}
    for i,eye in eyes.items():
        targets=meshes[i].mean(1);targets=targets[np.argsort(-targets[:,0])]
        for target in targets:
            if np.linalg.norm(target-eye)>160:continue
            lo,hi=np.minimum(eye,target),np.maximum(eye,target)
            blocked=False
            for j,tris in meshes.items():
                if j==i or (tris.max((0,1))<lo).any()or(tris.min((0,1))>hi).any():continue
                if len(crossings([(eye,target)],tris)):
                    blocked=True;break
            if not blocked:
                out[hex(i)]=dict(eye=eye.tolist(),target=target.tolist(),distance=float(np.linalg.norm(target-eye)));break
        assert hex(i)in out,(hex(i),'no exposed normal-reach target')
    return out


def fighters_assembly(scene):
    """Actual render/collision coverage; native movement is separate evidence."""
    from test_mages_open_stairs import mesh
    from build_requiem_cities_side_room import check_stair_views
    from requiem_cities_mages_guild import X,Y,Z
    ids=[i for i in scene.live if
         (scene.kind(i)=='STAT' and (scene.name(i).startswith('in_hlaalu_') or scene.name(i)in(fighters.ENTRY_CORNER,fighters.WALL_POST))) or
         (scene.kind(i)=='DOOR' and 'DODT' in scene.live[i])]
    visible=np.concatenate([mesh(scene,i)for i in ids])
    collision=np.concatenate([mesh(scene,i,True)for i in ids])
    sources={}
    for i in ids:
        model=dict(scene.defs[scene.name(i)][1])['MODL'].rstrip(b'\0').decode().replace('\\','/')
        sources[scene.name(i)]=next((r/'meshes'/model for r in reversed(scene.roots)
                                   if(r/'meshes'/model).is_file()),scene.cache/model.split('/')[-1])
    check_stair_views(scene.cache,scene.roots[-1],
                      [(scene.name(i),np.array(scene.pose(i)))for i in ids],extra_models=sources)
    samples=0
    for level,rows in enumerate(fighters.FLOORS):
        floor=-379+level*256
        for r,row in enumerate(rows):
            for col,code in enumerate(row):
                if code.islower():continue
                wx,wy,_=fighters.world_point(X[col],Y[r],Z[level])
                for dx in (-80,0,80):
                    for dy in (-80,0,80):
                        for tri in (visible,collision):
                            below=ray_height(tri,wx+dx,wy+dy,floor+32,False)
                            above=ray_height(tri,wx+dx,wy+dy,floor+150,True)
                            assert below is not None and -2<=below-floor<=32,('Fighters floor',level,col,r,dx,dy,below)
                            assert above is not None and 170<=above-floor<=270,('Fighters ceiling',level,col,r,dx,dy,above)
                            samples+=1
    # Removing the drawn office must remove its real obstruction as well.
    for tri in (visible,collision):
        assert not len(crossings([(np.array([552,240,213]),np.array([552,450,213]))],tri))
        # The old threshold opens onto the landing. The new perpendicular
        # framed bay admits a standing actor through its central opening.
        for z in (403,475,552):
            for offset in (-24,0,24):
                for a,b in (((808+offset,40,z),(808+offset,86,z)),
                            ((650,-64+offset,z),(710,-64+offset,z))):
                    assert not len(crossings([(np.array(a),np.array(b))],tri)),('landing opening',a,b)
    return dict(flights=3,frontFacingSightlines=5400,floorSamples=samples,
                ceilingSamples=samples,oldSecondFloorPartition='absent',
                nativeWalking='separate review required')


def geometry(scene,key,layout):
    from bed_pillow_records import PROFILE
    integrated_loose={int(p.split(':')[1],16) for bed in json.loads(PROFILE.read_text())['placements']
                      if bed['cell']==layout['cell'].lower() for p in bed['pillows']}
    supports={int(r['ref'],16):tuple(int(p,16)for p in (r['support']if isinstance(r['support'],list)else[r['support']])) for section in ('changes','additions') for r in layout[section] if 'support' in r}
    wall_mounted={int(r['ref'],16) for section in ('changes','additions') for r in layout[section] if r.get('wall')}
    meshes={}
    for i in scene.live:
        if scene.kind(i) not in ('STAT','ACTI','CONT','MISC','LIGH','INGR','BOOK','ALCH','DOOR','APPA','WEAP','CLOT','LOCK','PROB') or scene.name(i)=='northmarker':continue
        parts=scene.transformed(i)
        if parts:meshes[i]=np.concatenate([v[f] for v,f in parts])
    arches={i for i in meshes if scene.kind(i)=='STAT' and (scene.name(i).startswith(('in_hlaalu_','rqcity_mages_bay','rqcity_lucky_lockup_hall','ab_in_hlahallledgepost')) or scene.name(i)in(fighters.ENTRY_CORNER,fighters.WALL_POST) or (key=='mages' and scene.name(i)in mages.OPEN_STAIR_BASES))}
    architecture=np.concatenate([meshes[i] for i in arches])
    normals=np.cross(architecture[:,1]-architecture[:,0],architecture[:,2]-architecture[:,0])
    walls=architecture[abs(normals[:,2])<np.linalg.norm(normals,axis=1)*.85]
    furniture=[i for i in meshes if i not in arches and scene.kind(i) in ('STAT','ACTI','CONT') and (scene.kind(i)=='CONT' or any(w in scene.name(i) for w in TOKENS)) and not any(w in scene.name(i) for w in ('tapestry','rug','shelfwall','shelveswall'))]
    failures=[];door_samples=0
    for n,i in enumerate(furniture):
        if (key,i)!=('lucky',0x2428) and intersects(meshes[i],walls):failures.append(('wall',hex(i)))
        for j in furniture[n+1:]:
            if j in supports.get(i,()) or i in supports.get(j,()):continue
            a,b=meshes[i],meshes[j]
            if (a.max((0,1))<b.min((0,1))+.8).any() or (b.max((0,1))<a.min((0,1))+.8).any():continue
            if intersects(a,b):failures.append(('furniture',hex(i),hex(j)))
        # The enchanting mat and Hasphat's original small work chest sit on furniture. The
        # recessed hearth meets the native curved wall/floor, not a flat bay.
        if i in supports or i in wall_mounted or (key,i) in {('mages',0x63b),('fighters',0xdda0),('lucky',0x2428)}:continue
        low=scene.verts(i);low=low[low[:,2]<low[:,2].min()+.05]
        for p in low:
            z=ray_height(architecture,*p[:2],p[2]+8,False)
            if z is None or abs(p[2]-z)>3:
                failures.append(('floor',hex(i),p.tolist(),z));break
    if key=='fighters':
        cabinet=meshes[0x3641]
        x,y,z,*_=scene.pose(0x3641)
        bottom=cabinet[:,:,2].min()
        floor=ray_height(architecture,x,cabinet[:,:,1].max(),bottom-1,False)
        assert floor is not None and abs(bottom-floor-80)<1, 'reception cupboard mounting height'
        assert supports[0x3642]==(0x3641,), 'the guild charter belongs on the cupboard'
        # Plaster closes the cabinet's open back across its width and height.
        rear=cabinet[:,:,1].min()
        for dx in (-35,0,35):
            for dz in (-22,0,22):
                p=np.array([x+dx,rear+1,z+dz])
                assert len(crossings([(p,p-[0,2,0])],walls)), 'cabinet open back exposed'
        assert not intersects(meshes[0x5c595],walls), 'wash bucket intersects the wall'
        for bed,chest in ((0xddc7,0xddca),(0xddc8,0xddcb)):
            distance=meshes[chest][:,:,0].min()-meshes[bed][:,:,0].max()
            assert 0<distance<=4 and abs(scene.pose(bed)[1]-scene.pose(chest)[1])<1
        assert abs(scene.pose(0x3620)[5])<.001, 'drawers must face the room'
    # Wall shelves are supported by their mounts, not the floor. They still
    # need the same furniture intersection check as freestanding bookcases.
    if key=='mages':
        # Both consultation rows must leave a real central aisle between the
        # complete bench meshes; the reported south row had only 25 units.
        for left,right in ((0xde5d,0xde5c),(0xde5e,0xde5f)):
            gap=meshes[right][:,:,0].min()-meshes[left][:,:,0].max()
            if gap<90:failures.append(('consultation bench aisle',hex(left),hex(right),float(gap)))
        wall_shelves=[i for i in meshes if i not in furniture and i not in arches
                      and scene.kind(i)=='STAT' and 'shelf' in scene.name(i)]
        for i in wall_shelves:
            for j in furniture:
                if j in supports.get(i,()) or i in supports.get(j,()):continue
                if intersects(meshes[i],meshes[j]):failures.append(('wall shelf/furniture',hex(i),hex(j)))
        # Cloth clearance does not establish that the rope has a fixing.
        # Native tapestry 07's first textured surface is cloth; its highest
        # point is the top rope loop which meets the sloping timber face.
        for i in meshes:
            if scene.name(i)!='furn_de_tapestry_07':continue
            points,faces=scene.transformed(i)[0];cloth=points[faces]
            if intersects(cloth,architecture):failures.append(('tapestry cloth/architecture',hex(i)))
            for j in furniture+wall_shelves:
                if intersects(cloth,meshes[j]):failures.append(('tapestry cloth/furniture',hex(i),hex(j)))
            yaw=scene.pose(i)[5]
            import math
            normal=np.array([math.sin(yaw),math.cos(yaw),0])
            axis=0 if abs(normal[1])>.9 else 1
            centre=(points[:,axis].min()+points[:,axis].max())/2
            if abs(centre-round(centre/256)*256)>1:failures.append(('tapestry off bay centre',hex(i)))
            v=scene.verts(i);tip=v[v[:,2]>v[:,2].max()-.01].mean(0)
            if not len(crossings([(tip-normal*8,tip+normal*8)],architecture)):
                failures.append(('unsupported tapestry loop',hex(i)))
    # OpenMW 0.51 World::rotateDoor clamps the native swing to [base,base+90].
    # See the engine source link in the design/receipt. An imagined -90 swing
    # must not force furniture away from an area the native leaf never enters.
    import math
    for i in meshes:
        if scene.kind(i)!='DOOR' or 'DODT' in scene.live[i]:continue
        for degrees in range(0,91,3):
            v=np.concatenate([v for v,f in scene.transformed(i,math.radians(degrees))]);shape=hull(v[:,:2]);lo,hi=v.min(0),v.max(0)
            for j in furniture:
                a,b=meshes[j].min((0,1)),meshes[j].max((0,1))
                if a[2]>=hi[2]-2 or b[2]<=lo[2]+2:continue
                if overlap(shape,hull(scene.verts(j)[:,:2]),margin=.5):failures.append(('door',hex(i),degrees,hex(j)))
            door_samples+=1
    contacts=0
    supported=[r for r in layout['additions']+layout['changes']
               if int(r['ref'],16)not in integrated_loose and ('support'in r or 'floor'in r or r in layout['additions'])]
    for row in supported:
        i=int(row['ref'],16);v=scene.verts(i);low=v[v[:,2]<v[:,2].min()+.05]
        if row.get('wall'):
            normal=np.array(row['wallNormal'],dtype=float)
            assert abs(np.linalg.norm(normal)-1)<.001
            # The printed face must clear the wall; its rear fixing must meet
            # that wall. A hanging decoration must not pass a floor-only test.
            points,faces=scene.transformed(i)[0];face=points[faces]
            if intersects(face,architecture):failures.append(('wall display penetrates architecture',hex(i)))
            for p in points:
                reach=row.get('wallReach',32)
                # crossings omits segment ends. Extend the ray so a vertex
                # flush with plaster can see the backing at distance zero.
                pad=reach*.02
                hits=crossings([(p+normal*pad,p-normal*(reach+pad))],architecture)
                depths=(p-hits)@normal if len(hits) else np.empty(0)
                if not ((depths>=-.01)&(depths<=reach)).any():failures.append(('wall display lacks backing',hex(i)));break
                contacts+=1
            rear=v[v@normal<(v@normal).min()+.05]
            for p in rear:
                if not len(crossings([(p-normal*8,p+normal*8)],architecture)):
                    failures.append(('unsupported wall fixing',hex(i)));break
            continue
        support=np.concatenate([meshes[p]for p in supports[i]]) if 'support' in row else architecture
        if row.get('guardSupport'):
            rack,=supports[i]
            contacts+=guard_contacts(scene,i,rack,meshes[i],support)
            continue
        if row.get('cradleSupport'):
            touched=cradle_contacts(meshes[i],support)
            if not touched:failures.append(('unsupported cradle',hex(i)))
            contacts+=touched
            continue
        touched=0
        for p in low:
            z=ray_height(support,*p[:2],p[2]+2,False)
            if z is None and row.get('perforatedSupport'):continue
            if z is None or abs(p[2]-z)>2:failures.append(('new prop support',hex(i),p.tolist(),z))
            else:touched+=1
            contacts+=1
        if row.get('perforatedSupport')and touched<3:failures.append(('insufficient grate contacts',hex(i),touched))
    for row in layout['changes']:
        if not row.get('ceiling'):continue
        i=int(row['ref'],16);v=scene.verts(i);top=v[v[:,2]>v[:,2].max()-.05];x,y=top[:,:2].mean(0)
        # A sagging rope has two roof fixings, checked separately below.
        if key=='fighters' and scene.name(i)=='furn_de_rope_03':continue
        z=ray_height(architecture,x,y,float(v[:,2].max())-5,True)
        if z is None or abs(z-v[:,2].max())>1:failures.append(('ceiling mount',hex(i),z,float(v[:,2].max())))
    for row in layout['changes']+layout['additions']:
        if not row.get('clearClutter'):continue
        i=int(row['ref'],16)
        for j in meshes:
            if i!=j and scene.kind(j)in('MISC','INGR','ALCH','BOOK','LIGH')and intersects(meshes[i],meshes[j]):
                failures.append(('clutter inside container',hex(i),hex(j)))
    if key=='mages':
        # An island can clear the vertical walls while its apparatus clips the
        # open stair's underside. Check the complete worktop assembly against
        # every architectural surface, including horizontal decks and beams.
        group={0xde21}
        while True:
            expanded=group|{i for i,parents in supports.items() if any(p in group for p in parents)}
            if expanded==group:break
            group=expanded
        for i in group:
            if intersects(meshes[i],architecture):failures.append(('workbench architecture',hex(i)))
        props=sorted(group-{0xde21})
        for n,i in enumerate(props):
            for j in props[n+1:]:
                if i in supports.get(j,()) or j in supports.get(i,()):continue
                if intersects(meshes[i],meshes[j]):failures.append(('workbench props',hex(i),hex(j)))
    if key=='lucky':
        # The former audit covered added clutter but silently skipped inherited
        # bottles, towels and lamps left behind when their furniture moved.
        ceiling={int(r['ref'],16)for r in layout['changes']if r.get('ceiling')}
        exempt={0x46eaa,0x46eab,0x249a,0x249b,0x2429}  # mattress pillows; fire emitter
        for i in meshes:
            if scene.kind(i)in('MISC','INGR','BOOK','ALCH','LIGH')and i not in exempt:
                if i not in supports and i not in ceiling:failures.append(('unassigned loose prop',hex(i),scene.name(i)))
        # Frames must occupy plaster panels rather than structural timber.
        posts=[i for i in arches if 'post' in scene.name(i)]
        for i in meshes:
            if scene.name(i)!=lucky.STOCK_WINDOW:continue
            for p in posts:
                if intersects(meshes[i],meshes[p]):failures.append(('window through post',hex(i),hex(p)))
    covering_samples=0
    if key=='fighters':
        rows={int(r['ref'],16):r for section in ('changes','additions')for r in layout[section]}
        # Moving a supporting table must not strand inherited bottles, food,
        # books or lamps. Audit the complete visible census, not just additions.
        for i in meshes:
            if scene.kind(i) in ('MISC','INGR','BOOK','ALCH','LIGH','WEAP','CLOT','LOCK','PROB','APPA'):
                r=rows.get(i,{})
                if not any(k in r for k in ('support','floor','hangsFrom','wallBracket')):
                    failures.append(('unassigned loose prop',hex(i),scene.name(i)))
        children=[i for i in meshes if i in supports]
        for n,i in enumerate(children):
            for j in children[n+1:]:
                if set(supports[i])&set(supports[j]) and intersects(meshes[i],meshes[j]):
                    failures.append(('supported props intersect',hex(i),hex(j)))
        # Rugs and sparring mats were excluded from the furniture census.
        # Check their full meshes and sampled outlines, including stair walls.
        for i in meshes:
            if not any(t in scene.name(i)for t in ('rug','practice_mat')):continue
            if intersects(meshes[i],architecture):failures.append(('floor covering/architecture',hex(i)))
            v=scene.verts(i);bottom=float(v[:,2].min());outline=hull(v[:,:2])
            for a,b in zip(outline,np.roll(outline,-1,axis=0)):
                for t in np.linspace(0,1,max(2,int(np.linalg.norm(b-a)/8)+1)):
                    xy=a*(1-t)+b*t;z=ray_height(architecture,*xy,bottom+1,False)
                    covering_samples+=1
                    if z is None or abs(bottom-z)>1:failures.append(('floor covering support',hex(i),xy.tolist(),z))
        for i,r in rows.items():
            if i not in meshes:continue
            if 'hangsFrom' in r:
                parent=int(r['hangsFrom'],16)
                if not intersects(meshes[i],meshes[parent]):failures.append(('unattached hanging lamp',hex(i),hex(parent)))
            if r.get('ceiling'):
                v=scene.verts(i);top=v[v[:,2]>v[:,2].max()-.1]
                for p in top:
                    z=ray_height(architecture,*p[:2],p[2]-5,True)
                    if z is None or not -5<=z-p[2]<=.5:failures.append(('rope end not fixed',hex(i),z,float(p[2])))
        assert 0x908 not in scene.live,'The removed added anvil has returned'
    assert not failures,(key,failures[:30],len(failures))
    result=dict(live_refs=len(scene.live),furniture=len(furniture),door_samples=door_samples,new_prop_contacts=contacts)
    if key=='fighters':result['floorCoveringOutlineSamples']=covering_samples
    if key=='mages':result['ajiraReports']=report_hiding_places(scene,meshes)
    return result


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--config',type=Path,default=Path.home()/'Library/Preferences/openmw/openmw.cfg')
    parser.add_argument('--plugin',type=Path,default=ROOT/'optional/requiem_cities/Requiem_Cities.omwaddon')
    parser.add_argument('--receipt',type=Path)
    parser.add_argument('--only',nargs='+',choices=tuple(BUILDERS),
                        help='run only the selected refitted interiors')
    args=parser.parse_args();master=next(p for p in config_files(args.config)[0] if p.name.lower()=='morrowind.esm');result={}
    with tempfile.TemporaryDirectory(prefix='cities-interior-refit-') as cache:
        for key,row in json.loads(refit.LAYOUT.read_text()).items():
            if args.only and key not in args.only:continue
            scene=Scene(args.config,args.plugin,Path(cache),cell=row['cell'])
            layout=provenance(scene,key,master);result[key]=geometry(scene,key,layout)
            if key=='mages':
                from test_mages_open_stairs import inspect as inspect_stairs
                result[key]['stairs']=inspect_stairs(scene)
            if key=='fighters':result[key]['stairs']=fighters_assembly(scene)
            print('PASS',key,result[key])
    if args.receipt:args.receipt.write_text(json.dumps(result,indent=2)+'\n')


if __name__=='__main__':main()
