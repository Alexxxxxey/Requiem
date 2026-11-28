"""Draw/check the proposed nonresidential Council Club. Never edits game data."""
import argparse
from collections import deque
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image,ImageDraw,ImageFont

from audit_balmora_building_fit import Audit,vertical


ROOT=Path(__file__).resolve().parents[1]
ASSETS=ROOT/'docs/assets/requiem_cities'
W,H=768,512
RADIUS=28

# Dimensions come from actual native meshes. Three64-unit bar segments
# form a192-unit counter; upstairs seats five patrons plus standing Banor.
UPPER=[
    ('extstair',0,0,256,256,'roof'),('stair',0,256,256,512,'stair'),
    ('table',361,147,539,237,'table'),
    ('chair',376,86,424,142,'chair'),('chair',476,86,524,142,'chair'),
    ('chair',376,242,424,298,'chair'),('chair',476,242,524,298,'chair'),
    ('sovor_table',352,378,424,450,'table'),('sovor_chair',458,386,506,442,'chair'),
    ('bar',624,224,688,416,'counter'),('brandy_reserve',690,224,754,288,'stock')]
LOWER=[
    ('stair',0,256,256,512,'stair'),
    ('table',327,157,505,247,'table'),
    ('chair',342,96,390,152,'chair'),('chair',442,96,490,152,'chair'),
    ('chair',342,252,390,308,'chair'),('chair',442,252,490,308,'chair'),
    ('brandy',528,264,592,328,'stock'),('chest',664,277,744,315,'stock'),
    ('barrel',528,432,592,496,'barrel'),('barrel',608,432,672,496,'barrel'),
    ('barrel',688,432,752,496,'barrel')]


def distance_rect(x,y,rect):
    _,x0,y0,x1,y1,_=rect
    return np.hypot(np.maximum(np.maximum(x0-x,x-x1),0),np.maximum(np.maximum(y0-y,y-y1),0))


def route_check(rects,walls,seed,goals):
    # A56-unit actor circle and four-unit raster, matching the earlier concept
    # check. Stairs are reserved, not certified as a walkable3D route here.
    xx,yy=np.meshgrid(np.arange(0,W+1,4),np.arange(0,H+1,4))
    ok=(xx>=40)&(xx<=W-40)&(yy>=40)&(yy<=H-40)
    for rect in rects+walls:ok&=distance_rect(xx,yy,rect)>=RADIUS
    def ix(p):return round(p[1]/4),round(p[0]/4)
    start=ix(seed);assert ok[start],('Blocked seed',seed)
    seen={start};q=deque([start])
    while q:
        i,j=q.popleft()
        for a,b in ((i-1,j),(i+1,j),(i,j-1),(i,j+1)):
            if 0<=a<ok.shape[0] and 0<=b<ok.shape[1] and ok[a,b] and (a,b) not in seen:
                seen.add((a,b));q.append((a,b))
    result={name:ix(p) in seen for name,p in goals.items()}
    assert all(result.values()),result
    return result


def walls_lower(opened):
    walls=[('wall',512,256,768,268,'wall'),('wall',506,256,518,318,'wall'),('wall',506,448,518,512,'wall')]
    if opened:walls.append(('leaf',382,445,512,451,'wall'))
    else:walls.append(('leaf',506,318,518,448,'wall'))
    return walls


def checks(audit):
    targets_up={'bar':(584,320),'Banor':(722,350),'Sovor':(546,414),'Sovor visitor':(304,400),
        'chair1':(400,50),'chair2':(500,50),'chair3':(400,334),'chair4':(500,334),
        'stair landing':(304,464),'staff approach':(722,420)}
    up=route_check(UPPER,[],(640,48),targets_up)
    targets_low={'meeting1':(366,60),'meeting2':(466,60),'meeting3':(366,344),'meeting4':(466,344),
        'store approach':(448,384),'brandy':(624,296),'chest':(624,336)}
    low=route_check(LOWER,walls_lower(True),(128,128),targets_low)
    # Validate all91 door poses against solid furniture, not an invented tiny leaf.
    # The native hinge at(512,448) belongs to the centred whole-bay doorway.
    collisions=[]
    for degrees in range(91):
        angle=math.radians(-90-degrees)
        for t in np.linspace(0,130,66):
            x,y=512+math.cos(angle)*t,448+math.sin(angle)*t
            for rect in LOWER:
                if rect[-1] in ('stair',):continue
                if distance_rect(x,y,rect)<8:collisions.append((degrees,rect[0]))
    assert not collisions,collisions[:5]
    for rid in ('in_hlaalu_hall_stairsl','active_de_p_bed_14','furn_de_p_table_04','furn_de_p_table_02','furn_de_p_chair_02','furn_de_bar_01','in_hlaalu_door','crate_brandy','com_chest_02_v_armor09'):
        audit.assets.model(audit.objects[rid]['model'])
    parts=audit.assets.model(audit.objects['ex_hlaalu_b_04']['model']);body=np.concatenate([v[f] for _,v,f in parts])
    xy=np.array([(x-384,y-256) for x in np.arange(16,256,16) for y in np.arange(272,512,16)])
    roof=vertical(body,xy,np.full(len(xy),-10000.),True)
    return {'status':'PROPOSED / NOT IMPLEMENTED','config':audit.config,'content':audit.content,
        'actorDiameter':56,'grid':4,'upperRoutes':up,'lowerRoutes':low,'doorPoses':91,
        'roofScreen':{'minimumExteriorRoofLocalZ':float(np.nanmin(roof)),
            'conservativeStairCeilingLocalZ':195,'coverageGap':float(np.nanmin(roof))-195,
            'missingProjectionSamples':int(np.isnan(roof).sum()),
            'status':'UNTESTED exact model fit; edge/roof junction needs local fitting'},
        'nativeGameplay':'UNTESTED','gameEdits':False,'assets':audit.assets.sources}


def render(path):
    image=Image.new('RGB',(1680,1110),'#f2eee4');d=ImageDraw.Draw(image)
    ff='/System/Library/Fonts/Supplemental/Arial.ttf'
    fonts={n:ImageFont.truetype(ff,n) for n in (16,18,20,24,32,40)}
    d.text((40,22),'Клуб Совета — бар Камонна Тонг',font=fonts[40],fill='#292d2b')
    d.text((40,78),'Предложение для обсуждения · без жилых комнат и аренды · в игре пока ничего не изменено',font=fonts[20],fill='#665e52')
    d.text((40,113),'Сохраняем габарит 3 × 2 модуля, уличный вход и наружную лестницу. Каждый этаж — 768 × 512 ед.',font=fonts[20],fill='#665e52')
    colors={'roof':'#d3d0c7','stair':'#d6c5a7','table':'#ae8559','chair':'#bb9973','counter':'#977047','stock':'#b89864','barrel':'#9f895f'}
    for panel,(name,rects) in enumerate((('Зал · уровень улицы',UPPER),('Подвал · на 256 ед. ниже',LOWER))):
        ox=42+panel*830;oy=224;scale=.96
        def p(x,y):return ox+x*scale,oy+(H-y)*scale
        def box(x0,y0,x1,y1,**kwargs):d.rectangle((*p(x0,y1),*p(x1,y0)),**kwargs)
        def label(x,y,text,size=18,color='#3f413a'):
            lines=text.split('\n');font=fonts[size]
            for j,line in enumerate(lines):
                w=d.textlength(line,font=font);d.text((p(x,y)[0]-w/2,p(x,y)[1]+j*(size+3)),line,font=font,fill=color)
        def line(points,fill='#61594a',width=4):d.line([p(x,y) for x,y in points],fill=fill,width=width)
        def arrow(points):
            line(points,'#4b7773',4);a,b=np.array(p(*points[-2])),np.array(p(*points[-1]));v=(a-b)/np.linalg.norm(a-b);n=np.array((-v[1],v[0]));
            d.polygon([tuple(b),tuple(b+v*13+n*6),tuple(b+v*13-n*6)],fill='#4b7773')
        d.text((ox,170),name,font=fonts[32],fill='#343b35')
        box(0,0,W,H,fill='#faf7ef',outline='#5c594e',width=5)
        for x in (256,512):line([(x,0),(x,H)],'#d8d1c3',1)
        line([(0,256),(768,256)],'#d8d1c3',1)
        for ident,x0,y0,x1,y1,kind in rects:
            box(x0,y0,x1,y1,fill=colors[kind],outline='#6f6653',width=2)
            if kind=='stair':
                for yy in range(280,449,20):line([(32,yy),(208,yy)],'#85785f',1)
                arrow([(128,280),(128,400),(176,464),(240,464)])
                label(128,350,'Штатный\nмарш 256 × 256',16)
            elif kind=='roof':
                for x in range(0,256,24):line([(x,0),(x,256)],'#b5b0a3',1)
                label(128,142,'Под наружной\nлестницей:\nзал не размещаем',16)
            elif kind=='chair':line([((x0+x1)/2,y0+7),((x0+x1)/2,y1-7)],'#7b644b',2)
            elif kind=='barrel':
                centre=p((x0+x1)/2,(y0+y1)/2);rr=(x1-x0)*scale*.38;d.ellipse((centre[0]-rr,centre[1]-rr,centre[0]+rr,centre[1]+rr),outline='#5f5948',width=2)
        if not panel:
            box(576,-3,704,5,fill='#f2eee4')
            arrow([(640,-35),(640,36)]);label(640,-43,'Вход с улицы',18)
            label(450,210,'Общий стол',16);label(388,440,'Совор',16)
            label(722,360,'Банор',16);label(720,282,'Запас',16)
            # Outline a usable56-unit standing place at the service side.
            cx,cy=p(584,320);rr=28*scale;d.ellipse((cx-rr,cy-rr,cx+rr,cy+rr),outline='#4b7773',width=2)
            arrow([(584,320),(584,340),(304,340),(304,464),(264,464)])
            d.text((ox,786),'Пять мест за столами + Банор за стойкой.',font=fonts[20],fill='#343b35')
            d.text((ox,817),'Совор в отдельном углу; проход к лестнице открыт.',font=fonts[18],fill='#665e52')
        else:
            for _,x0,y0,x1,y1,_ in walls_lower(False)[:-1]:box(x0,y0,x1,y1,fill='#5c594e')
            line([(512,448),(382,448)],'#5c594e',4)
            arc=[(512+130*math.cos(a),448+130*math.sin(a)) for a in np.linspace(-math.pi/2,-math.pi,31)]
            line(arc,'#aaa08e',1)
            label(492,210,'Стол для закрытых встреч',16)
            label(650,409,'Напитки\nи припасы',18)
            label(560,312,'Бренди',16);label(700,308,'Сундук',16)
            label(128,146,'Нижняя\nплощадка',18)
            arrow([(128,160),(128,248)])
            arrow([(160,128),(288,128),(288,344),(448,344),(448,384)])
            d.text((ox,786),'Склад с квестовым ящиком; дверь 130 ед.',font=fonts[20],fill='#343b35')
            d.text((ox,817),'Обычная дверь, без нового квестового замка.',font=fonts[18],fill='#665e52')
    d.line((40,867,1635,867),fill='#c9bda8',width=2)
    notes=[
        'Что меняется: убираем обе кровати, аренду и реплики о постояльцах; сохраняем владельцев вещей и квестовые объекты.',
        'Экстерьер: не расширяем назад — рядом соседний корпус. Допустима локальная подгонка крыши над лестницей.',
        'Проверено в 2D: круг 56 ед. достигает стойки, мест у столов и склада; дверь проверена в 91 положении.',
        'Не проверено в игре: лестница/потолок, оконные стыки, посадка, бой и одновременное движение NPC.'
    ]
    for i,t in enumerate(notes):d.text((40,894+i*42),t,font=fonts[18],fill='#554f44')
    image.save(path)


def stair_proposal(audit, stage, large_cellar=False):
    """Read-only alternative: two complete OWNED straight bays and a full2x1 return.

    Reuse the existing Eight Plates model unchanged, including its collision.
    This is a proposal fixture, not the live layout or a native acceptance test.
    """
    from study_balmora_council_club import Scene
    from test_requiem_cities_placements import crossings
    scene=Scene(audit,stage)
    poses=[
        ('upper-flight',('rqcity_eight_plates_stair',384,128,-5,180)),
        ('lower-flight',('rqcity_eight_plates_stair',384,384,-261,0)),
        ('landing',('in_hlaalu_room_corner',128,128,-133,0)),
        ('landing',('in_hlaalu_room_corner',128,384,-133,90)),
        ('upper',('in_hlaalu_room_door1',640,128,123,180)),
        ('upper',('in_hlaalu_room_corner',640,384,123,180)),
        ('upper',('in_hlaalu_room_side',384,384,123,0)),
        ('upper',('in_hlaalu_wall',256,384,123,0)),
    ]
    cellar=((128,128,'corner',0),(128,384,'corner',90),
            (384,128,'center',0),(640,128,'corner',270),
            (640,384,'corner',180),(384,-128,'corner',0))
    if large_cellar:
        cellar=((128,384,'corner',90),(640,384,'corner',180),
                (128,128,'side',270),(384,128,'center',0),(640,128,'side',90),
                (128,-128,'corner',0),(384,-128,'center',0),(640,-128,'corner',270),
                (384,-384,'corner',0))
        # Floor-level enclosures around the raised side/back of the lower flight.
        # These full-bay walls stay outside its axial walking corridor.
        poses.extend((
            ('cellar',('in_hlaalu_wall',256,384,-389,0)),
            ('cellar',('in_hlaalu_wall',384,256,-389,90)),
            ('upper',('in_hlaalu_wall',384,256,123,90)),
            ('cellar',('in_hlaalu_doorjamb',384,-256,-389,270)),
            ('door',('in_hlaalu_door',448,-256,-389,270)),
        ))
    for x,y,name,yaw in cellar:
        poses.append(('cellar',('in_hlaalu_room_'+name,x,y,-389,yaw)))
    poses.append(('cellar',('in_hlaalu_wall',512,-384 if large_cellar else -128,-389,0)))
    for z,group in ((-133,'landing'),(-389,'cellar')):
        for x,y in ((0,0),(0,256),(0,512),(256,0),(256,256),(256,512),
                    (512,0),(512,256),(512,512),(768,0),(768,256),(768,512)):
            if group=='landing' and x>256:continue
            poses.append((group,('in_hlaalu_room_post',x,y,z,0)))
    if large_cellar:
        for x,y in ((0,-256),(256,-256),(512,-256),(768,-256),(256,-512),(512,-512)):
            poses.append(('cellar',('in_hlaalu_room_post',x,y,-389,0)))
        bays={(int(x//256),int(y//256)) for x,y,_,_ in cellar}|{(1,1)}
        assert bays=={(x,y) for x in range(3) for y in (-1,0,1)}|{(1,-2)}, bays
    for group,pose in poses:scene.add(group,pose)
    groups={g for g,_ in poses}
    def leg(a,b):
        a,b=np.array(a,float),np.array(b,float)
        return np.linspace(a,b,int(np.linalg.norm(a-b)/4)+1)
    vertices=((544,128),(128,128),(128,384),(544,384))
    xy=np.concatenate([leg(a,b)[:-1] for a,b in zip(vertices,vertices[1:])]+[np.array((vertices[-1],),float)])
    expected=np.where(xy[:,0]>512,np.where(xy[:,1]<256,0,-512),
                      np.where(xy[:,0]<256,-256,np.where(xy[:,1]<256,xy[:,0]-512,-xy[:,0])))
    circle=np.array([(RADIUS*math.cos(a),RADIUS*math.sin(a))
                     for a in np.linspace(0,math.tau,32,endpoint=False)]+[(0.,0.)])
    # Avoid exact float32 shared edges. This numerical probe offset changes no mesh.
    disk=(xy[:,None,:]+circle).reshape(-1,2)+(.013,-.017)
    limits=np.repeat(expected+64,len(circle))
    def support(t):
        normals=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0])
        up=t[normals[:,2]>1e-5].copy();up[:,:,2]*=-1
        floor=-vertical(up,disk,-limits)
        ceiling=vertical(t[normals[:,2]<-1e-5],disk,floor+1)
        return floor.reshape(len(xy),-1),ceiling.reshape(len(xy),-1),normals
    results={}
    for physical in (False,True):
        t=scene.triangles(groups,collision=physical)
        floor,ceiling,normals=support(t)
        assert np.isfinite(floor).all() and np.isfinite(ceiling).all(), 'Unsupported body footprint'
        centre_error=abs(floor[:,-1]-expected)
        assert centre_error.max() < (1 if physical else 33), 'Wrong storey selected'
        clearance=ceiling.min(1)-floor.max(1)
        assert clearance.min()>=160, ('Body headroom',physical,float(clearance.min()))
        walls=t[abs(normals[:,2])<np.linalg.norm(normals,axis=1)*.2]
        for i,p in enumerate(xy):
            z=floor[i].max()
            near=walls[(walls[:,:,:2].max(1)>=p-29).all(1)&(walls[:,:,:2].min(1)<=p+29).all(1)
                       &(walls[:,:,2].max(1)>z+36)&(walls[:,:,2].min(1)<z+160)]
            if not len(near):continue
            rays=np.array([((*p,z+h),(*(p+c),z+h)) for h in (40,100,158) for c in circle[:-1]])
            assert not len(crossings(rays,near)), ('Wall through body footprint',physical,p.tolist())
        results['collision' if physical else 'render']={
            'routeCentres':len(xy),'footprintSamplesPerCentre':len(circle),
            'actorDiameter':2*RADIUS,'requiredHeight':160,
            'minimumConservativeHeadroom':round(float(clearance.min()),3),
            'maximumCentreFloorError':round(float(centre_error.max()),3),
            'missingFloor':0,'missingCeiling':0,'wallIntersections':0}
    # Negative control: without the return's floor, sampling must reject the lower storey.
    floor,_,_=support(scene.triangles(groups-{'landing'},collision=True))
    wrong=np.isnan(floor[:,-1])|(abs(floor[:,-1]-expected)>36)
    assert wrong.any(), 'Missing full landing no longer detected'
    results['missingLandingNegativeControl']={'rejectedCentres':int(wrong.sum())}
    shell=np.concatenate([v[f] for _,v,f in audit.assets.model(audit.objects['ex_hlaalu_b_04']['model'])])
    for group,(x0,y0,x1,y1) in (('landing',(0,0,256,512)),('upper-flight',(256,0,512,256)),('lower-flight',(256,256,512,512))):
        sample=np.array([(x,y) for x in range(x0+16,x1,8) for y in range(y0+16,y1,8)],float)
        ceil=vertical(scene.triangles({group}),sample,np.full(len(sample),-1000.),True)
        roof=vertical(shell,sample-(384,256),np.full(len(sample),-1000.),True)
        valid=np.isfinite(ceil)&np.isfinite(roof);cover=roof[valid]-(ceil[valid]-51)
        assert (cover>=0).all(), ('Proposed architecture outside roof',group)
        results[group+'Roof']={'samples':len(sample),'minimumCover':round(float(cover.min()),3),
            'overruns':int((cover<0).sum()),'missingRoofProjection':int(np.sum(np.isfinite(ceil)&~np.isfinite(roof)))}
    result={'status':'PROPOSED / NOT IMPLEMENTED / sampled geometry TESTED / native acceptance UNTESTED',
            'grid':256,'upperFloor':0,'returnFloor':-256,'cellarFloor':-512,
            'upperStair':'B1','lowerStair':'B2','returnBays':['A1','A2'],'stockroom':'B0',
            'poses':poses,'routeVertices':vertices,'checks':results,
            'furnishingProposal':{'bar':'A1, counter X160/Y64,128,192, yaw270; shelves on west wall',
                'Sovor':'upper B2; same table/chair moved +256Y',
                'mainTables':'retain current C1/C2 tables and four chairs on each public floor',
                'status':'UNTESTED furnished routes, seating, final stock/ref preservation'},
            'limits':['Empty architectural route only; furnished approaches and all visible seams not accepted',
                      'Roof registration is provisional;20 missing perimeter projections at return remain REVIEW',
                      'No native walk, current save/load or NPC route check; no game data changes'],
            'config':audit.config,'content':audit.content,'assets':audit.assets.sources}
    if large_cellar:
        result.update(footprintStatus='DECIDED3x3 cellar +1x1 stock / NOT IMPLEMENTED',
                      coreGrid=[3,3],coreBounds=[0,-256,768,512],stockroom='B-1',
                      stockBounds=[256,-512,512,-256],coreBays=9,stockBays=1,
                      publicBaysAfterLowerFlight=8,
                      footprintBays=sorted(bays),
                      cellarBurialEvidence='balmora_council_club_cellar_expansion_review.json')
    return result


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--config',type=Path,default=Path.home()/'Library/Preferences/openmw/openmw.cfg')
    p.add_argument('--cache',type=Path,default=Path('/private/tmp/requiem-council-plan-20261115'))
    p.add_argument('--stairs',action='store_true',help='Check the alternative full-bay straight stair proposal only')
    p.add_argument('--large-cellar',action='store_true',help='With --stairs, check the approved3x3 +1x1 footprint')
    args=p.parse_args()
    if args.large_cellar and not args.stairs:p.error('--large-cellar requires --stairs')
    if args.stairs:
        audit=Audit(args.config,args.cache);result=stair_proposal(audit,args.cache,args.large_cellar)
        ASSETS.mkdir(parents=True,exist_ok=True)
        target=ASSETS/('balmora_council_club_3x3_plan.json' if args.large_cellar else 'balmora_council_club_straight_stair_plan.json')
        target.write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n')
        print('Stair proposal geometry PASS; NOT IMPLEMENTED; native/furnished acceptance UNTESTED.',target)
        return
    audit=Audit(args.config,args.cache);result=checks(audit);ASSETS.mkdir(parents=True,exist_ok=True)
    (ASSETS/'balmora_council_club_bar_plan.json').write_text(json.dumps(result,ensure_ascii=False,indent=2))
    render(ASSETS/'balmora_council_club_bar_plan.png')
    print('Plan PASS',len(result['upperRoutes']),'upper /',len(result['lowerRoutes']),'lower goals;91 door poses. Native fit UNTESTED.')


if __name__=='__main__':main()
